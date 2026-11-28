local VEH = 'bs_garage_vehicles'
local Spawned = {}
local Busy = {}

local trim = DB.Trim

local function toInt(v)
    if v == true then return 1 end
    if v == false then return 0 end
    return tonumber(v) or 0
end

local function decode(str)
    if not str or str == '' then return nil end
    local ok, res = pcall(json.decode, str)
    return ok and res or nil
end

local function uhash(h)
    h = tonumber(h) or 0
    if h < 0 then h = h + 4294967296 end
    return h
end

local function modelHash(model)
    return uhash(tonumber(model) or joaat(model))
end

local function categoryAllows(category, vtype)
    if not vtype then return true end
    if category == 'boat' then return vtype == 'boat' or vtype == 'submarine' end
    if category == 'air' then return vtype == 'heli' or vtype == 'plane' end
    return vtype == 'automobile' or vtype == 'bike' or vtype == 'trailer' or vtype == 'quadbike' or vtype == 'amphibious_automobile' or vtype == 'amphibious_quadbike'
end

local validSpawnTypes = { automobile = true, bike = true, boat = true, heli = true, plane = true, submarine = true, trailer = true, train = true }

local function canAccess(src, location)
    if not location.job then return true end
    local job = Bridge.GetJob(src)
    if type(location.job) == 'table' then
        for _, j in ipairs(location.job) do if j == job then return true end end
        return false
    end
    return job == location.job
end

local function isNear(src, coords, dist)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false end
    return #(GetEntityCoords(ped) - vec3(coords.x, coords.y, coords.z)) <= dist
end

local function worldPlates()
    local map = {}
    for _, veh in ipairs(GetAllVehicles()) do
        if DoesEntityExist(veh) then
            map[trim(GetVehicleNumberPlateText(veh))] = veh
        end
    end
    return map
end

local function findVehicle(plate, plates)
    local s = Spawned[plate]
    if s and DoesEntityExist(s.entity) then return s.entity end
    Spawned[plate] = nil
    plates = plates or worldPlates()
    return plates[plate]
end

local function formatVehicle(row, plates)
    local loc = Config.Garages[row.garage]
    return {
        plate = row.plate,
        model = row.model,
        nickname = row.nickname,
        props = decode(row.props) or {},
        garage = row.garage,
        garageLabel = loc and loc.label or L('unknown'),
        state = toInt(row.state),
        fuel = row.fuel,
        engine = row.engine,
        body = row.body,
        trunk = decode(row.trunk) or {},
        glovebox = decode(row.glovebox) or {},
        impounds = row.impounds or 0,
        inWorld = findVehicle(row.plate, plates) ~= nil
    }
end

local function spawnVehicle(model, vtype, coords)
    local hash = tonumber(model) or joaat(model)
    local veh = CreateVehicleServerSetter(hash, vtype, coords.x, coords.y, coords.z, coords.w)
    local timeout = GetGameTimer() + 5000
    while not DoesEntityExist(veh) do
        Wait(0)
        if GetGameTimer() > timeout then return nil end
    end
    if SetEntityOrphanMode then SetEntityOrphanMode(veh, 2) end
    return veh
end

local function getOwnedRow(plate, identifier)
    return MySQL.single.await(('SELECT * FROM `%s` WHERE plate = ? AND owner = ?'):format(VEH), { plate, identifier })
end

local function moneyOf(src)
    return Bridge.GetMoney(src, Config.PayAccount) + (Config.PayFallbackCash and Config.PayAccount ~= 'cash' and Bridge.GetMoney(src, 'cash') or 0)
end

local function doSpawn(src, identifier, row, location, spawnIndex, vtype)
    local sp = location.spawnPoints[tonumber(spawnIndex) or 0]
    if not sp then return { error = L('no_spawn') } end
    if not validSpawnTypes[vtype] then vtype = 'automobile' end

    local veh = spawnVehicle(row.model, vtype, sp)
    if not veh then return { error = L('spawn_failed') } end

    SetVehicleNumberPlateText(veh, row.plate)
    Entity(veh).state:set('bsGarage', { plate = row.plate, owner = identifier }, true)

    local restore
    if toInt(row.inv_restore) == 1 and Inv.System() == 'ox_inventory' then
        restore = { trunk = decode(row.trunk), glovebox = decode(row.glovebox) }
    end
    Spawned[row.plate] = { entity = veh, owner = identifier, restore = restore }

    return {
        netId = NetworkGetNetworkIdFromEntity(veh),
        props = decode(row.props) or {},
        fuel = row.fuel,
        engine = row.engine,
        body = row.body,
        plate = row.plate
    }
end

lib.callback.register('bs_garage:getVehicles', function(src, garageId)
    if not DB.AwaitReady() then return { error = L('error') } end
    local garage = Config.Garages[garageId]
    if not garage then return { error = L('error') } end
    if not canAccess(src, garage) then return { error = L('no_access') } end
    if not isNear(src, garage.coords, 15.0) then return { error = L('too_far') } end

    local identifier = Bridge.GetIdentifier(src)
    if not identifier then return { error = L('error') } end

    DB.SyncPlayer(identifier)
    local rows = MySQL.query.await(('SELECT * FROM `%s` WHERE owner = ? ORDER BY id ASC'):format(VEH), { identifier }) or {}
    local plates = worldPlates()
    local list = {}
    for _, row in ipairs(rows) do list[#list + 1] = formatVehicle(row, plates) end

    return {
        mode = 'garage',
        location = { id = garageId, label = garage.label, type = garage.type },
        vehicles = list,
        money = moneyOf(src),
        transferPrice = Config.TransferPrice,
        shared = Config.SharedGarages,
        imagePath = Inv.ImagePath(),
        playerName = GetPlayerName(src)
    }
end)

lib.callback.register('bs_garage:getImpound', function(src, impoundId)
    if not DB.AwaitReady() then return { error = L('error') } end
    local impound = Config.Impounds[impoundId]
    if not impound then return { error = L('error') } end
    if not canAccess(src, impound) then return { error = L('no_access') } end
    if not isNear(src, impound.coords, 15.0) then return { error = L('too_far') } end

    local identifier = Bridge.GetIdentifier(src)
    if not identifier then return { error = L('error') } end

    DB.SyncPlayer(identifier)
    local rows = MySQL.query.await(('SELECT * FROM `%s` WHERE owner = ? AND state <> 1 ORDER BY id ASC'):format(VEH), { identifier }) or {}
    local plates = worldPlates()
    local list = {}
    for _, row in ipairs(rows) do list[#list + 1] = formatVehicle(row, plates) end

    return {
        mode = 'impound',
        location = { id = impoundId, label = impound.label, type = impound.type },
        vehicles = list,
        money = moneyOf(src),
        impoundPrice = impound.price or Config.ImpoundPrice,
        imagePath = Inv.ImagePath(),
        playerName = GetPlayerName(src)
    }
end)

lib.callback.register('bs_garage:takeOut', function(src, garageId, plate, spawnIndex, vtype)
    local garage = Config.Garages[garageId]
    if not garage or type(plate) ~= 'string' then return { error = L('error') } end
    if not canAccess(src, garage) then return { error = L('no_access') } end
    if not isNear(src, garage.coords, 20.0) then return { error = L('too_far') } end
    if Busy[plate] then return { error = L('busy') } end

    local identifier = Bridge.GetIdentifier(src)
    local row = identifier and getOwnedRow(plate, identifier)
    if not row then return { error = L('not_owner') } end
    if toInt(row.state) ~= 1 then return { error = L('not_in_garage') } end
    if row.garage ~= garageId and not Config.SharedGarages then return { error = L('wrong_garage') } end
    if findVehicle(plate) then return { error = L('already_out') } end

    Busy[plate] = true
    local res = doSpawn(src, identifier, row, garage, spawnIndex, vtype)
    if res.netId then
        MySQL.update.await(('UPDATE `%s` SET state = 0 WHERE plate = ?'):format(VEH), { plate })
        DB.UpdateFramework(plate, { state = 0 })
        DB.AddLog(identifier, plate, 'takeout', garageId, 0)
    end
    Busy[plate] = nil
    return res
end)

lib.callback.register('bs_garage:impoundTakeOut', function(src, impoundId, plate, spawnIndex, vtype)
    local impound = Config.Impounds[impoundId]
    if not impound or type(plate) ~= 'string' then return { error = L('error') } end
    if not canAccess(src, impound) then return { error = L('no_access') } end
    if not isNear(src, impound.coords, 20.0) then return { error = L('too_far') } end
    if Busy[plate] then return { error = L('busy') } end

    local identifier = Bridge.GetIdentifier(src)
    local row = identifier and getOwnedRow(plate, identifier)
    if not row then return { error = L('not_owner') } end
    if toInt(row.state) == 1 then return { error = L('not_impounded') } end
    if findVehicle(plate) then return { error = L('already_out') } end

    Busy[plate] = true
    local price = impound.price or Config.ImpoundPrice
    if not Bridge.RemoveMoney(src, price) then
        Busy[plate] = nil
        return { error = L('no_money', price) }
    end

    local res = doSpawn(src, identifier, row, impound, spawnIndex, vtype)
    if res.netId then
        MySQL.update.await(('UPDATE `%s` SET state = 0 WHERE plate = ?'):format(VEH), { plate })
        DB.UpdateFramework(plate, { state = 0 })
        DB.AddLog(identifier, plate, 'impound_release', impoundId, price)
        res.paid = price
    else
        local p = Bridge.GetPlayer(src)
        if p then
            if Bridge.Framework == 'esx' then p.addAccountMoney(Config.PayAccount, price)
            else p.Functions.AddMoney(Config.PayAccount, price, 'bs_garage_refund') end
        end
    end
    Busy[plate] = nil
    return res
end)

lib.callback.register('bs_garage:store', function(src, garageId, netId, props, data)
    local garage = Config.Garages[garageId]
    if not garage then return { error = L('error') } end
    if not canAccess(src, garage) then return { error = L('no_access') } end
    if not isNear(src, garage.storePoint, (garage.storeRadius or 8.0) + 10.0) then return { error = L('too_far') } end

    local veh = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if not veh or veh == 0 or not DoesEntityExist(veh) then return { error = L('no_vehicle') } end

    local plate = trim(GetVehicleNumberPlateText(veh))
    if Busy[plate] then return { error = L('busy') } end

    local identifier = Bridge.GetIdentifier(src)
    if not identifier then return { error = L('error') } end

    local row = getOwnedRow(plate, identifier)
    if not row then
        DB.SyncPlayer(identifier)
        row = getOwnedRow(plate, identifier)
    end
    if not row then return { error = L('not_owner') } end

    if modelHash(row.model) ~= uhash(GetEntityModel(veh)) then return { error = L('not_owner') } end

    local vtype = GetVehicleType and GetVehicleType(veh) or nil
    if not categoryAllows(garage.type, vtype) then return { error = L('wrong_type') } end

    Busy[plate] = true

    if type(props) ~= 'table' then props = decode(row.props) or {} end
    props.plate = row.plate
    local encoded = json.encode(props)
    if #encoded > 100000 then encoded = row.props end

    data = type(data) == 'table' and data or {}
    local fuel = math.max(0.0, math.min(100.0, tonumber(data.fuel) or row.fuel))
    local engine = math.max(0.0, math.min(1000.0, tonumber(data.engine) or row.engine))
    local body = math.max(0.0, math.min(1000.0, tonumber(data.body) or row.body))

    local trunk, glove, restore = Inv.Snapshot(plate)
    local trunkJson = trunk and json.encode(trunk) or nil
    local gloveJson = glove and json.encode(glove) or nil

    MySQL.update.await(([[UPDATE `%s` SET state = 1, garage = ?, props = ?, fuel = ?, engine = ?, body = ?, vtype = ?,
        trunk = ?, glovebox = ?, inv_restore = ? WHERE plate = ?]]):format(VEH),
        { garageId, encoded, fuel, engine, body, garage.type, trunkJson, gloveJson, restore, plate })

    DB.UpdateFramework(plate, { props = encoded, state = 1, garage = garageId, fuel = fuel, engine = engine, body = body })
    DB.AddLog(identifier, plate, 'store', garageId, 0)

    Spawned[plate] = nil
    DeleteEntity(veh)
    Busy[plate] = nil

    return { success = true }
end)

lib.callback.register('bs_garage:transfer', function(src, garageId, plate)
    local garage = Config.Garages[garageId]
    if not garage or type(plate) ~= 'string' then return { error = L('error') } end
    if not canAccess(src, garage) then return { error = L('no_access') } end
    if not isNear(src, garage.coords, 20.0) then return { error = L('too_far') } end

    local identifier = Bridge.GetIdentifier(src)
    local row = identifier and getOwnedRow(plate, identifier)
    if not row then return { error = L('not_owner') } end
    if toInt(row.state) ~= 1 then return { error = L('not_in_garage') } end
    if row.garage == garageId then return { error = L('already_here') } end

    local price = Config.TransferPrice
    if not Bridge.RemoveMoney(src, price) then return { error = L('no_money', price) } end

    MySQL.update.await(('UPDATE `%s` SET garage = ? WHERE plate = ?'):format(VEH), { garageId, plate })
    DB.UpdateFramework(plate, { garage = garageId })
    DB.AddLog(identifier, plate, 'transfer', garageId, price)

    return { success = true, garage = garageId, garageLabel = garage.label, money = moneyOf(src), message = L('transferred', price) }
end)

lib.callback.register('bs_garage:rename', function(src, plate, name)
    if type(plate) ~= 'string' or type(name) ~= 'string' then return { error = L('error') } end
    local identifier = Bridge.GetIdentifier(src)
    local row = identifier and getOwnedRow(plate, identifier)
    if not row then return { error = L('not_owner') } end

    name = trim(name:gsub('[<>"\'`\\]', ''))
    if #name > 32 then name = name:sub(1, 32) end
    local value = name ~= '' and name or nil

    MySQL.update.await(('UPDATE `%s` SET nickname = ? WHERE plate = ?'):format(VEH), { value, plate })
    return { success = true, nickname = value, message = L('renamed') }
end)

lib.callback.register('bs_garage:locate', function(src, plate)
    if type(plate) ~= 'string' then return { error = L('error') } end
    local identifier = Bridge.GetIdentifier(src)
    local row = identifier and getOwnedRow(plate, identifier)
    if not row then return { error = L('not_owner') } end
    local veh = findVehicle(plate)
    if not veh then return { error = L('not_found') } end
    local c = GetEntityCoords(veh)
    return { success = true, x = c.x, y = c.y, message = L('located') }
end)

RegisterNetEvent('bs_garage:vehicleReady', function(netId, plate)
    local src = source
    local s = Spawned[plate]
    if not s or not s.restore then return end
    if s.owner ~= Bridge.GetIdentifier(src) then return end
    local veh = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if veh ~= s.entity then return end

    local data = s.restore
    s.restore = nil

    CreateThread(function()
        local timeout = GetGameTimer() + 5000
        while trim(GetVehicleNumberPlateText(veh)) ~= plate and GetGameTimer() < timeout do Wait(100) end
        if Inv.Restore(plate, data) then
            MySQL.update(('UPDATE `%s` SET inv_restore = 0 WHERE plate = ?'):format(VEH), { plate })
        end
    end)
end)

local function generatePlate()
    local chars = 'ABCDEFGHJKLMNPRSTUVWXYZ0123456789'
    for _ = 1, 50 do
        local plate = Config.PlatePrefix
        while #plate < 8 do
            local i = math.random(1, #chars)
            plate = plate .. chars:sub(i, i)
        end
        local exists = MySQL.scalar.await(('SELECT 1 FROM `%s` WHERE plate = ?'):format(VEH), { plate })
        if not exists then return plate end
    end
end

local function addVehicle(identifier, model, plate, props, garage, category, src)
    category = category or 'car'
    plate = plate and trim(plate):upper() or generatePlate()
    props = props or {}
    props.model = props.model or (tonumber(model) or joaat(model))
    props.plate = plate
    garage = garage or Config.DefaultGarage[category]
    local encoded = json.encode(props)

    MySQL.insert.await(('INSERT INTO `%s` (owner, plate, model, props, garage, state, vtype) VALUES (?, ?, ?, ?, ?, 1, ?)'):format(VEH),
        { identifier, plate, tostring(model), encoded, garage, category })
    DB.InsertFramework(src, identifier, tostring(model), plate, encoded, category, garage)
    DB.AddLog(identifier, plate, 'added', garage, 0)
    return plate
end

exports('AddVehicle', function(identifierOrSource, model, plate, props, garage, category)
    local src = type(identifierOrSource) == 'number' and identifierOrSource or nil
    local identifier = src and Bridge.GetIdentifier(src) or identifierOrSource
    if not identifier then return false end
    return addVehicle(identifier, model, plate, props, garage, category, src)
end)

exports('ImpoundVehicle', function(plate)
    plate = trim(plate)
    local veh = findVehicle(plate)
    if veh then DeleteEntity(veh) end
    Spawned[plate] = nil
    return MySQL.update.await(('UPDATE `%s` SET state = 2, impounds = impounds + 1 WHERE plate = ?'):format(VEH), { plate }) > 0
end)

exports('GetVehicle', function(plate)
    local row = MySQL.single.await(('SELECT * FROM `%s` WHERE plate = ?'):format(VEH), { trim(plate) })
    if row then row.props = decode(row.props) end
    return row
end)

exports('GetPlayerVehicles', function(identifier)
    return MySQL.query.await(('SELECT * FROM `%s` WHERE owner = ?'):format(VEH), { identifier }) or {}
end)

if Config.AdminCommand.enabled then
    lib.addCommand(Config.AdminCommand.name, {
        help = 'Give a vehicle to a player (BS Garage)',
        params = {
            { name = 'target', type = 'playerId', help = 'Player ID' },
            { name = 'model', type = 'string', help = 'Vehicle model (e.g. adder)' },
            { name = 'category', type = 'string', help = 'car / boat / air', optional = true }
        },
        restricted = Config.AdminCommand.restricted
    }, function(source, args)
        local identifier = Bridge.GetIdentifier(args.target)
        if not identifier then return end
        local cat = (args.category == 'boat' or args.category == 'air') and args.category or 'car'
        local plate = addVehicle(identifier, args.model:lower(), nil, nil, nil, cat, args.target)
        if source > 0 then Bridge.Notify(source, L('admin_given', args.model, plate), 'success') end
        Bridge.Notify(args.target, L('admin_received', args.model), 'success')
    end)
end
