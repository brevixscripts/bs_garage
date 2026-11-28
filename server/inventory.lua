Inv = {}

local system, imagePath

local function started(res) return GetResourceState(res) == 'started' end

function Inv.System()
    if system then return system end
    local cfg = Config.Inventory
    if cfg ~= 'auto' then
        system = cfg
    elseif started('ox_inventory') then
        system = 'ox_inventory'
    elseif started('qb-inventory') or started('ps-inventory') or started('lj-inventory') then
        system = 'qb-inventory'
    else
        system = 'none'
    end

    if system == 'ox_inventory' then
        imagePath = 'nui://ox_inventory/web/images/'
    elseif system == 'qb-inventory' then
        local res = started('ps-inventory') and 'ps-inventory' or (started('lj-inventory') and 'lj-inventory' or 'qb-inventory')
        imagePath = ('nui://%s/html/images/'):format(res)
    else
        imagePath = ''
    end
    return system
end

function Inv.ImagePath()
    Inv.System()
    return imagePath
end

local function normalize(items)
    local list = {}
    if type(items) ~= 'table' then return list end
    for _, it in pairs(items) do
        if type(it) == 'table' and it.name then
            list[#list + 1] = {
                name = it.name,
                label = it.label or it.name,
                count = tonumber(it.count or it.amount) or 1,
                metadata = it.metadata or it.info,
                slot = it.slot
            }
        end
    end
    table.sort(list, function(a, b) return (a.slot or 0) < (b.slot or 0) end)
    return list
end

local function decode(str)
    if not str or str == '' then return nil end
    local ok, res = pcall(json.decode, str)
    return ok and res or nil
end

function Inv.Snapshot(plate)
    local sys = Inv.System()

    if sys == 'ox_inventory' then
        local ox = exports.ox_inventory
        local okT, trunk = pcall(ox.GetInventoryItems, ox, 'trunk' .. plate)
        local okG, glove = pcall(ox.GetInventoryItems, ox, 'glove' .. plate)
        if not okT or not okG or trunk == nil or glove == nil then
            return nil, nil, 0
        end
        local t, g = normalize(trunk), normalize(glove)
        pcall(ox.ClearInventory, ox, 'trunk' .. plate)
        pcall(ox.ClearInventory, ox, 'glove' .. plate)
        return t, g, 1
    end

    if sys == 'qb-inventory' then
        local trunk, glove
        if DB.Tables.inventories then
            trunk = decode(MySQL.scalar.await('SELECT items FROM inventories WHERE identifier = ?', { 'trunk-' .. plate }))
            glove = decode(MySQL.scalar.await('SELECT items FROM inventories WHERE identifier = ?', { 'glovebox-' .. plate }))
        else
            if DB.Tables.trunkitems then trunk = decode(MySQL.scalar.await('SELECT items FROM trunkitems WHERE plate = ?', { plate })) end
            if DB.Tables.gloveboxitems then glove = decode(MySQL.scalar.await('SELECT items FROM gloveboxitems WHERE plate = ?', { plate })) end
        end
        return normalize(trunk), normalize(glove), 0
    end

    return nil, nil, 0
end

function Inv.Restore(plate, data)
    if Inv.System() ~= 'ox_inventory' or not data then return false end
    local ox = exports.ox_inventory

    local function fill(invId, items)
        if not items or #items == 0 then return true end
        local ok, current = pcall(ox.GetInventoryItems, ox, invId)
        if not ok or current == nil then return false end
        if next(current) ~= nil then return true end
        for _, it in ipairs(items) do
            pcall(ox.AddItem, ox, invId, it.name, it.count, it.metadata, it.slot)
        end
        return true
    end

    local a = fill('trunk' .. plate, data.trunk)
    local b = fill('glove' .. plate, data.glovebox)
    return a and b
end
