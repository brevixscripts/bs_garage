DB = {
    Ready = false,
    Tables = {},
    Columns = {}
}

local VEH_TABLE = 'bs_garage_vehicles'
local LOG_TABLE = 'bs_garage_logs'

local vehicleSchema = {
    { 'id',          'INT(11) NOT NULL AUTO_INCREMENT' },
    { 'owner',       'VARCHAR(64) NOT NULL' },
    { 'plate',       'VARCHAR(12) NOT NULL' },
    { 'model',       'VARCHAR(64) NOT NULL' },
    { 'nickname',    'VARCHAR(32) NULL DEFAULT NULL' },
    { 'vtype',       "VARCHAR(16) NOT NULL DEFAULT 'car'" },
    { 'garage',      'VARCHAR(64) NULL DEFAULT NULL' },
    { 'state',       'TINYINT(4) NOT NULL DEFAULT 1' },
    { 'props',       'LONGTEXT NULL' },
    { 'fuel',        'FLOAT NOT NULL DEFAULT 100' },
    { 'engine',      'FLOAT NOT NULL DEFAULT 1000' },
    { 'body',        'FLOAT NOT NULL DEFAULT 1000' },
    { 'trunk',       'LONGTEXT NULL' },
    { 'glovebox',    'LONGTEXT NULL' },
    { 'inv_restore', 'TINYINT(4) NOT NULL DEFAULT 0' },
    { 'impounds',    'INT(11) NOT NULL DEFAULT 0' },
    { 'created_at',  'TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP' },
    { 'updated_at',  'TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP' }
}

local function log(msg, ...)
    print(('^5[BS Garage]^7 ' .. msg):format(...))
end
DB.Log = log

local function createTables()
    local cols = {}
    for i = 1, #vehicleSchema do
        cols[#cols + 1] = ('`%s` %s'):format(vehicleSchema[i][1], vehicleSchema[i][2])
    end
    cols[#cols + 1] = 'PRIMARY KEY (`id`)'
    cols[#cols + 1] = 'UNIQUE KEY `uniq_plate` (`plate`)'
    cols[#cols + 1] = 'KEY `idx_owner` (`owner`)'

    MySQL.query.await(('CREATE TABLE IF NOT EXISTS `%s` (%s) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci'):format(VEH_TABLE, table.concat(cols, ', ')))

    MySQL.query.await(([[CREATE TABLE IF NOT EXISTS `%s` (
        `id` INT(11) NOT NULL AUTO_INCREMENT,
        `owner` VARCHAR(64) NOT NULL,
        `plate` VARCHAR(12) NOT NULL,
        `action` VARCHAR(32) NOT NULL,
        `location` VARCHAR(64) NULL DEFAULT NULL,
        `price` INT(11) NOT NULL DEFAULT 0,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (`id`),
        KEY `idx_plate` (`plate`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]]):format(LOG_TABLE))
end

local function loadSchemaInfo()
    local rows = MySQL.query.await([[
        SELECT TABLE_NAME, COLUMN_NAME FROM information_schema.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE()
        AND TABLE_NAME IN ('bs_garage_vehicles','owned_vehicles','player_vehicles','inventories','trunkitems','gloveboxitems')
    ]]) or {}
    DB.Tables, DB.Columns = {}, {}
    for _, r in ipairs(rows) do
        local t = r.TABLE_NAME
        DB.Tables[t] = true
        DB.Columns[t] = DB.Columns[t] or {}
        DB.Columns[t][r.COLUMN_NAME] = true
    end
end

local function migrate()
    local existing = DB.Columns[VEH_TABLE] or {}
    local added = 0
    for i = 1, #vehicleSchema do
        local name, def = vehicleSchema[i][1], vehicleSchema[i][2]
        if not existing[name] then
            local after = i > 1 and (' AFTER `%s`'):format(vehicleSchema[i - 1][1]) or ''
            MySQL.query.await(('ALTER TABLE `%s` ADD COLUMN `%s` %s%s'):format(VEH_TABLE, name, def, after))
            added = added + 1
        end
    end
    if added > 0 then
        log('^3Added %d new column(s) to %s.^7', added, VEH_TABLE)
        loadSchemaInfo()
    end
    MySQL.query.await(('ALTER TABLE `%s` MODIFY COLUMN `state` TINYINT(4) NOT NULL DEFAULT 1, MODIFY COLUMN `inv_restore` TINYINT(4) NOT NULL DEFAULT 0'):format(VEH_TABLE))
end

local function handleRestart()
    if GetGameTimer() > 10 * 60 * 1000 then return end
    if Config.OnRestart == 'impound' then
        local n = MySQL.update.await(('UPDATE `%s` SET state = 2, impounds = impounds + 1 WHERE state = 0'):format(VEH_TABLE))
        if n and n > 0 then log('%d out vehicle(s) moved to impound.', n) end
    elseif Config.OnRestart == 'garage' then
        local n = MySQL.update.await(('UPDATE `%s` SET state = 1 WHERE state = 0'):format(VEH_TABLE))
        if n and n > 0 then log('%d out vehicle(s) returned to garage.', n) end
    end
end

MySQL.ready(function()
    CreateThread(function()
        local ok, err = pcall(function()
            createTables()
            loadSchemaInfo()
            migrate()
            handleRestart()
        end)
        if not ok then
            log('^1Database error: %s^7', tostring(err))
            return
        end
        DB.Ready = true
        local count = MySQL.scalar.await(('SELECT COUNT(*) FROM `%s`'):format(VEH_TABLE)) or 0
        log('^2Database ready^7 | Framework: ^5%s^7 | Vehicles: ^5%d^7 | Mode: ^5%s^7', Bridge.Framework, count, Config.Interaction)
    end)
end)

function DB.AwaitReady()
    local t = GetGameTimer() + 15000
    while not DB.Ready and GetGameTimer() < t do Wait(100) end
    return DB.Ready
end

function DB.AddLog(owner, plate, action, location, price)
    MySQL.insert(('INSERT INTO `%s` (owner, plate, action, location, price) VALUES (?, ?, ?, ?, ?)'):format(LOG_TABLE),
        { owner, plate, action, location, price or 0 })
end

local function trim(s)
    return (tostring(s or ''):gsub('^%s*(.-)%s*$', '%1'))
end
DB.Trim = trim

local function hasCol(t, c) return DB.Columns[t] and DB.Columns[t][c] end

function DB.SyncPlayer(identifier)
    if not Config.SyncFrameworkVehicles or not identifier then return end
    local fw = Bridge.Framework
    local inserts = {}

    if fw == 'esx' and DB.Tables.owned_vehicles then
        local rows = MySQL.query.await('SELECT * FROM owned_vehicles WHERE owner = ?', { identifier }) or {}
        for _, r in ipairs(rows) do
            local props = r.vehicle and json.decode(r.vehicle) or {}
            local model = props and props.model
            if model then
                local t = r.type or 'car'
                local cat = (t == 'boat') and 'boat' or ((t == 'airplane' or t == 'helicopter' or t == 'aircraft' or t == 'plane' or t == 'heli') and 'air' or 'car')
                local stored = r.stored
                local state = (stored == 1 or stored == true) and 1 or 0
                local garage = (r.parking and Config.Garages[r.parking]) and r.parking or Config.DefaultGarage[cat]
                inserts[#inserts + 1] = { identifier, trim(r.plate), tostring(model), r.vehicle, garage, state, cat }
            end
        end
    elseif (fw == 'qb' or fw == 'qbx') and DB.Tables.player_vehicles then
        local rows = MySQL.query.await('SELECT * FROM player_vehicles WHERE citizenid = ?', { identifier }) or {}
        for _, r in ipairs(rows) do
            local model = r.vehicle or r.hash
            if model then
                local garage = (r.garage and Config.Garages[r.garage]) and r.garage or Config.DefaultGarage.car
                local state = tonumber(r.state) or 1
                inserts[#inserts + 1] = { identifier, trim(r.plate), tostring(model), r.mods, garage, state, 'car', r.fuel or 100, r.engine or 1000, r.body or 1000 }
            end
        end
    end

    for _, v in ipairs(inserts) do
        MySQL.insert.await(([[INSERT INTO `%s` (owner, plate, model, props, garage, state, vtype, fuel, engine, body)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE owner = VALUES(owner)]]):format(VEH_TABLE),
            { v[1], v[2], v[3], v[4], v[5], v[6], v[7], v[8] or 100, v[9] or 1000, v[10] or 1000 })
    end
end

function DB.UpdateFramework(plate, data)
    if not Config.UpdateFrameworkTable then return end
    local fw = Bridge.Framework
    local ok, err = pcall(function()
        if fw == 'esx' and DB.Tables.owned_vehicles then
            local sets, params = {}, {}
            if data.props then sets[#sets + 1] = 'vehicle = ?'; params[#params + 1] = data.props end
            if data.state ~= nil and hasCol('owned_vehicles', 'stored') then sets[#sets + 1] = 'stored = ?'; params[#params + 1] = data.state == 1 and 1 or 0 end
            if data.garage and hasCol('owned_vehicles', 'parking') then sets[#sets + 1] = 'parking = ?'; params[#params + 1] = data.garage end
            if #sets == 0 then return end
            params[#params + 1] = plate
            params[#params + 1] = plate
            MySQL.update.await(('UPDATE owned_vehicles SET %s WHERE plate = ? OR TRIM(plate) = ?'):format(table.concat(sets, ', ')), params)
        elseif (fw == 'qb' or fw == 'qbx') and DB.Tables.player_vehicles then
            local sets, params = {}, {}
            if data.props then sets[#sets + 1] = 'mods = ?'; params[#params + 1] = data.props end
            if data.state ~= nil and hasCol('player_vehicles', 'state') then sets[#sets + 1] = 'state = ?'; params[#params + 1] = data.state end
            if data.garage and hasCol('player_vehicles', 'garage') then sets[#sets + 1] = 'garage = ?'; params[#params + 1] = data.garage end
            if data.fuel and hasCol('player_vehicles', 'fuel') then sets[#sets + 1] = 'fuel = ?'; params[#params + 1] = math.floor(data.fuel) end
            if data.engine and hasCol('player_vehicles', 'engine') then sets[#sets + 1] = 'engine = ?'; params[#params + 1] = data.engine end
            if data.body and hasCol('player_vehicles', 'body') then sets[#sets + 1] = 'body = ?'; params[#params + 1] = data.body end
            if #sets == 0 then return end
            params[#params + 1] = plate
            MySQL.update.await(('UPDATE player_vehicles SET %s WHERE plate = ?'):format(table.concat(sets, ', ')), params)
        end
    end)
    if not ok and Config.Debug then log('^3Framework table update error: %s^7', tostring(err)) end
end

function DB.InsertFramework(src, identifier, model, plate, propsJson, category, garage)
    local fw = Bridge.Framework
    pcall(function()
        if fw == 'esx' and DB.Tables.owned_vehicles then
            local cols, vals, params = { 'owner', 'plate', 'vehicle' }, { '?', '?', '?' }, { identifier, plate, propsJson }
            if hasCol('owned_vehicles', 'type') then cols[#cols + 1] = 'type'; vals[#vals + 1] = '?'; params[#params + 1] = category == 'air' and 'airplane' or category end
            if hasCol('owned_vehicles', 'stored') then cols[#cols + 1] = 'stored'; vals[#vals + 1] = '?'; params[#params + 1] = 1 end
            MySQL.insert.await(('INSERT IGNORE INTO owned_vehicles (%s) VALUES (%s)'):format(table.concat(cols, ','), table.concat(vals, ',')), params)
        elseif (fw == 'qb' or fw == 'qbx') and DB.Tables.player_vehicles then
            MySQL.insert.await('INSERT IGNORE INTO player_vehicles (license, citizenid, vehicle, hash, mods, plate, garage, state) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
                { src and Bridge.GetLicense(src) or '', identifier, model, tostring(joaat(model)), propsJson, plate, garage, 1 })
        end
    end)
end

DB.VEH_TABLE = VEH_TABLE
