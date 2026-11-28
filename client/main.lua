local isOpen = false
local current = { id = nil, mode = nil }
local storing = false

function IsGarageOpen()
    return isOpen
end

local function getLocation()
    if current.mode == 'impound' then return Config.Impounds[current.id] end
    return Config.Garages[current.id]
end

local function openUI(payload)
    isOpen = true
    Utils.HidePrompt()
    SetNuiFocus(true, true)
    TriggerScreenblurFadeIn(350)
    SendNUIMessage({ action = 'open', data = payload })
end

local function closeUI()
    if not isOpen then return end
    isOpen = false
    SetNuiFocus(false, false)
    TriggerScreenblurFadeOut(350)
    SendNUIMessage({ action = 'close' })
end

local function enrich(vehicles, category)
    local list = {}
    for _, v in ipairs(vehicles or {}) do
        local info = Utils.GetVehicleInfo(v.model)
        if info.category == category then
            v.label = info.label
            v.brand = info.brand
            v.image = info.image
            v.className = info.className
            v.category = info.category
            v.valid = info.valid
            list[#list + 1] = v
        end
    end
    return list
end

function OpenGarage(garageId)
    if isOpen then return end
    local garage = Config.Garages[garageId]
    if not garage then return end
    local res = lib.callback.await('bs_garage:getVehicles', false, garageId)
    if not res or res.error then return Utils.Notify(res and res.error or L('error'), 'error') end
    current.id, current.mode = garageId, 'garage'
    res.vehicles = enrich(res.vehicles, garage.type)
    openUI(res)
end

function OpenImpound(impoundId)
    if isOpen then return end
    local impound = Config.Impounds[impoundId]
    if not impound then return end
    local res = lib.callback.await('bs_garage:getImpound', false, impoundId)
    if not res or res.error then return Utils.Notify(res and res.error or L('error'), 'error') end
    current.id, current.mode = impoundId, 'impound'
    res.vehicles = enrich(res.vehicles, impound.type)
    openUI(res)
end

local function setupVehicle(res, label)
    local timeout = GetGameTimer() + 10000
    while not NetworkDoesNetworkIdExist(res.netId) do
        Wait(10)
        if GetGameTimer() > timeout then return Utils.Notify(L('spawn_failed'), 'error') end
    end

    local veh = NetToVeh(res.netId)
    while not DoesEntityExist(veh) do
        Wait(10)
        veh = NetToVeh(res.netId)
        if GetGameTimer() > timeout then return Utils.Notify(L('spawn_failed'), 'error') end
    end

    local ctrl = GetGameTimer() + 3000
    NetworkRequestControlOfEntity(veh)
    while not NetworkHasControlOfEntity(veh) and GetGameTimer() < ctrl do
        Wait(10)
        NetworkRequestControlOfEntity(veh)
    end

    if res.props and next(res.props) then
        lib.setVehicleProperties(veh, res.props)
    end
    SetVehicleNumberPlateText(veh, res.plate)
    SetVehicleEngineHealth(veh, (tonumber(res.engine) or 1000) + 0.0)
    SetVehicleBodyHealth(veh, (tonumber(res.body) or 1000) + 0.0)
    SetVehiclePetrolTankHealth(veh, 1000.0)
    Utils.SetFuel(veh, res.fuel)
    SetVehicleOnGroundProperly(veh)
    SetVehRadioStation(veh, 'OFF')
    SetVehicleHasBeenOwnedByPlayer(veh, true)
    SetVehicleNeedsToBeHotwired(veh, false)

    if Config.SpawnInVehicle then
        TaskWarpPedIntoVehicle(cache.ped, veh, -1)
    end

    Config.GiveKeys(veh, res.plate)
    TriggerServerEvent('bs_garage:vehicleReady', res.netId, res.plate)
    Utils.Notify(L('vehicle_out', label or res.plate), 'success')
end

function StoreVehicle(veh, garageId)
    if storing then return end
    local garage = Config.Garages[garageId]
    if not garage or not veh or veh == 0 or not DoesEntityExist(veh) then
        return Utils.Notify(L('no_vehicle'), 'error')
    end

    if Utils.GetCategory(GetEntityModel(veh)) ~= garage.type then
        return Utils.Notify(L('wrong_type'), 'error')
    end

    local ped = cache.ped
    local inside = GetVehiclePedIsIn(ped, false) == veh
    if inside and GetPedInVehicleSeat(veh, -1) ~= ped then
        return Utils.Notify(L('not_driver'), 'error')
    end

    storing = true
    Utils.HidePrompt()

    local props = lib.getVehicleProperties(veh)
    local data = {
        fuel = Utils.GetFuel(veh),
        engine = GetVehicleEngineHealth(veh),
        body = GetVehicleBodyHealth(veh)
    }

    if inside then
        SetVehicleEngineOn(veh, false, false, true)
        TaskLeaveVehicle(ped, veh, 0)
        local t = GetGameTimer() + 3500
        while IsPedInVehicle(ped, veh, false) and GetGameTimer() < t do Wait(50) end
        Wait(350)
    end

    local res = lib.callback.await('bs_garage:store', false, garageId, VehToNet(veh), props, data)
    storing = false

    if not res or res.error then
        return Utils.Notify(res and res.error or L('error'), 'error')
    end
    Utils.Notify(L('vehicle_stored'), 'success')
end

RegisterNUICallback('close', function(_, cb)
    closeUI()
    cb('ok')
end)

RegisterNUICallback('takeOut', function(data, cb)
    local loc = getLocation()
    if not loc or type(data) ~= 'table' or not data.plate then return cb({ error = L('error') }) end

    local hash = Utils.ModelHash(data.model)
    if not IsModelInCdimage(hash) then return cb({ error = L('invalid_model') }) end

    local idx = Utils.GetFreeSpawn(loc.spawnPoints)
    if not idx then return cb({ error = L('no_spawn') }) end

    local name = current.mode == 'impound' and 'bs_garage:impoundTakeOut' or 'bs_garage:takeOut'
    local res = lib.callback.await(name, false, current.id, data.plate, idx, Utils.GetSpawnType(hash))
    if not res or res.error then return cb({ error = res and res.error or L('error') }) end

    cb({ success = true })
    closeUI()
    if res.paid then Utils.Notify(L('impound_paid', res.paid), 'info') end
    setupVehicle(res, data.label)
end)

RegisterNUICallback('transfer', function(data, cb)
    if current.mode ~= 'garage' then return cb({ error = L('error') }) end
    local res = lib.callback.await('bs_garage:transfer', false, current.id, data.plate)
    cb(res or { error = L('error') })
end)

RegisterNUICallback('rename', function(data, cb)
    local res = lib.callback.await('bs_garage:rename', false, data.plate, data.name or '')
    cb(res or { error = L('error') })
end)

RegisterNUICallback('locate', function(data, cb)
    local res = lib.callback.await('bs_garage:locate', false, data.plate)
    if res and res.success then SetNewWaypoint(res.x, res.y) end
    cb(res or { error = L('error') })
end)

RegisterNUICallback('markImpound', function(data, cb)
    local category = data.category or 'car'
    local pos = GetEntityCoords(cache.ped)
    local best, bestDist
    for _, imp in pairs(Config.Impounds) do
        if imp.type == category then
            local d = #(pos - imp.coords.xyz)
            if not bestDist or d < bestDist then best, bestDist = imp, d end
        end
    end
    if not best then return cb({ error = L('not_found') }) end
    SetNewWaypoint(best.coords.x, best.coords.y)
    cb({ success = true, message = L('impound_marked') })
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if isOpen then
        SetNuiFocus(false, false)
        TriggerScreenblurFadeOut(0)
    end
end)

exports('OpenGarage', OpenGarage)
exports('OpenImpound', OpenImpound)
exports('IsOpen', function() return isOpen end)
