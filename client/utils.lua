Utils = {}

local promptId

function Utils.ShowPrompt(id, text, key)
    if IsGarageOpen and IsGarageOpen() then
        Utils.HidePrompt()
        return
    end
    if promptId == id then return end
    promptId = id
    SendNUIMessage({ action = 'prompt', show = true, key = key or Config.InteractKeyLabel, text = text })
end

function Utils.HidePrompt(id)
    if not promptId then return end
    if id and promptId ~= id then return end
    promptId = nil
    SendNUIMessage({ action = 'prompt', show = false })
end

function Utils.Notify(text, ntype, title)
    SendNUIMessage({ action = 'notify', text = text, type = ntype or 'info', title = title })
end
RegisterNetEvent('bs_garage:notify', function(text, ntype) Utils.Notify(text, ntype) end)

local fuelSystem
local function getFuelSystem()
    if fuelSystem then return fuelSystem end
    if Config.FuelSystem ~= 'auto' then
        fuelSystem = Config.FuelSystem
    else
        for _, res in ipairs({ 'ox_fuel', 'LegacyFuel', 'cdn-fuel', 'ps-fuel', 'lj-fuel' }) do
            if GetResourceState(res) == 'started' then fuelSystem = res break end
        end
        fuelSystem = fuelSystem or 'native'
    end
    return fuelSystem
end

function Utils.GetFuel(veh)
    local sys = getFuelSystem()
    if sys == 'ox_fuel' then
        return Entity(veh).state.fuel or GetVehicleFuelLevel(veh)
    elseif sys ~= 'native' then
        local ok, val = pcall(function() return exports[sys]:GetFuel(veh) end)
        if ok and val then return val end
    end
    return GetVehicleFuelLevel(veh)
end

function Utils.SetFuel(veh, fuel)
    fuel = (tonumber(fuel) or 100) + 0.0
    local sys = getFuelSystem()
    if sys == 'ox_fuel' then
        Entity(veh).state:set('fuel', fuel, true)
    elseif sys ~= 'native' then
        pcall(function() exports[sys]:SetFuel(veh, fuel) end)
    end
    SetVehicleFuelLevel(veh, fuel)
end

local classNames = {
    [0] = 'Compact', 'Sedan', 'SUV', 'Coupe', 'Muscle', 'Sports Classic', 'Sports', 'Super',
    'Motorcycle', 'Off-Road', 'Industrial', 'Utility', 'Van', 'Cycle', 'Boat', 'Helicopter',
    'Plane', 'Service', 'Emergency', 'Military', 'Commercial', 'Train', 'Open Wheel'
}

function Utils.ModelHash(model)
    return tonumber(model) or joaat(model)
end

function Utils.GetCategory(hash)
    local class = GetVehicleClassFromName(hash)
    if class == 14 then return 'boat' end
    if class == 15 or class == 16 then return 'air' end
    return 'car'
end

function Utils.GetSpawnType(hash)
    local class = GetVehicleClassFromName(hash)
    if class == 15 then return 'heli' end
    if class == 16 then return 'plane' end
    if class == 14 then
        if IsThisModelABoat(hash) or IsThisModelAJetski(hash) then return 'boat' end
        return 'submarine'
    end
    if class == 21 then return 'train' end
    if IsThisModelAQuadbike(hash) then return 'automobile' end
    if IsThisModelABike(hash) or IsThisModelABicycle(hash) then return 'bike' end
    return 'automobile'
end

local function labelText(str)
    if not str or str == '' then return '' end
    local t = GetLabelText(str)
    if t == 'NULL' then return str end
    return t
end

function Utils.GetVehicleInfo(model)
    local hash = Utils.ModelHash(model)
    local valid = IsModelInCdimage(hash) and IsModelAVehicle(hash)
    local display = GetDisplayNameFromVehicleModel(hash)
    local label = (valid and display ~= 'CARNOTFOUND') and labelText(display) or L('unknown')
    local make = GetMakeNameFromVehicleModel(hash)
    local brand = make and make ~= '' and labelText(make) or ''
    local class = valid and GetVehicleClassFromName(hash) or 0
    local image = (not tonumber(model)) and tostring(model):lower() or display:lower()

    return {
        hash = hash,
        valid = valid,
        label = label,
        brand = brand,
        image = image,
        className = classNames[class] or '-',
        category = valid and Utils.GetCategory(hash) or 'car'
    }
end

function Utils.GetFreeSpawn(points)
    for i, p in ipairs(points) do
        if not IsAnyVehicleNearPoint(p.x, p.y, p.z, 2.75) then return i end
    end
end

function Utils.CreateBlip(coords, data, label)
    local blip = AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipSprite(blip, data.sprite)
    SetBlipColour(blip, data.color)
    SetBlipScale(blip, data.scale)
    SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(label)
    EndTextCommandSetBlipName(blip)
    return blip
end

function Utils.Debug(...)
    if Config.Debug then print('^5[BS Garage]^7', ...) end
end
