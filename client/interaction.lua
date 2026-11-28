local useTarget = Config.Interaction == 'target'
local peds = {}
local blips = {}
local storeZone = nil

if useTarget and GetResourceState('ox_target') ~= 'started' then
    print('^1[BS Garage] Config.Interaction is set to target, but ox_target is not running! Falling back to [E] mode.^7')
    useTarget = false
end

local function spawnPed(key, model, coords, label, onSelect, icon)
    if not model then return end
    local hash = joaat(model)
    if not lib.requestModel(hash, 10000) then return end

    local ped = CreatePed(4, hash, coords.x, coords.y, coords.z - 1.0, coords.w, false, true)
    SetEntityAsMissionEntity(ped, true, true)
    FreezeEntityPosition(ped, true)
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedCanRagdoll(ped, false)
    SetPedDiesWhenInjured(ped, false)
    TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_CLIPBOARD', 0, true)
    SetModelAsNoLongerNeeded(hash)
    peds[key] = ped

    if useTarget then
        exports.ox_target:addLocalEntity(ped, {
            {
                name = 'bs_garage_' .. key,
                icon = icon,
                label = label,
                distance = Config.TargetDistance,
                onSelect = onSelect
            }
        })
    end
end

local function removePed(key)
    local ped = peds[key]
    if not ped then return end
    if useTarget and DoesEntityExist(ped) then
        exports.ox_target:removeLocalEntity(ped)
    end
    if DoesEntityExist(ped) then DeleteEntity(ped) end
    peds[key] = nil
end

local function registerLocation(key, loc, label, onSelect, icon)
    local point = lib.points.new({ coords = loc.coords.xyz, distance = 45.0 })

    function point:onEnter()
        spawnPed(key, loc.ped, loc.coords, label, onSelect, icon)
    end

    function point:onExit()
        removePed(key)
        Utils.HidePrompt(key)
    end

    if not useTarget or not loc.ped then
        function point:nearby()
            if not loc.ped and self.currentDistance < 10.0 then
                DrawMarker(2, self.coords.x, self.coords.y, self.coords.z, 0, 0, 0, 0, 180.0, 0, 0.3, 0.3, 0.3, 140, 70, 255, 200, true, true, 2, false, nil, nil, false)
            end
            if not IsGarageOpen() and self.currentDistance <= Config.InteractDistance and not cache.vehicle then
                Utils.ShowPrompt(key, label)
                if IsControlJustReleased(0, Config.InteractKey) then
                    Utils.HidePrompt(key)
                    onSelect()
                end
            else
                Utils.HidePrompt(key)
            end
        end
    end
end

local function registerStoreZone(id, garage)
    local radius = garage.storeRadius or 8.0
    local point = lib.points.new({ coords = garage.storePoint, distance = math.max(radius, 25.0) })
    local promptKey = 'store_' .. id
    local m = Config.StoreMarker

    function point:nearby()
        local inZone = self.currentDistance <= radius
        if inZone then storeZone = id elseif storeZone == id then storeZone = nil end

        local veh = cache.vehicle
        local driveIn = veh and (not useTarget or Config.TargetAllowDriveInStore) and cache.seat == -1

        if driveIn then
            DrawMarker(m.type, self.coords.x, self.coords.y, self.coords.z + 0.4, 0, 0, 0, 0, 0, 0,
                m.size.x, m.size.y, m.size.z, m.color.r, m.color.g, m.color.b, m.color.a, m.bob, true, 2, m.rotate, nil, nil, false)
            DrawMarker(25, self.coords.x, self.coords.y, self.coords.z - 0.95, 0, 0, 0, 0, 0, 0,
                radius * 0.6, radius * 0.6, 1.0, m.color.r, m.color.g, m.color.b, 70, false, false, 2, false, nil, nil, false)
        end

        if inZone and driveIn and not IsGarageOpen() then
            Utils.ShowPrompt(promptKey, L('store_vehicle'))
            if IsControlJustReleased(0, Config.InteractKey) then
                StoreVehicle(veh, id)
            end
        else
            Utils.HidePrompt(promptKey)
        end
    end

    function point:onExit()
        if storeZone == id then storeZone = nil end
        Utils.HidePrompt(promptKey)
    end
end

CreateThread(function()
    for id, garage in pairs(Config.Garages) do
        registerLocation('garage_' .. id, garage, L('open_garage'), function() OpenGarage(id) end, 'fa-solid fa-warehouse')
        if garage.storePoint then registerStoreZone(id, garage) end
        if garage.blip then
            blips[#blips + 1] = Utils.CreateBlip(garage.coords, Config.Blips[garage.type] or Config.Blips.car, garage.label)
        end
    end

    for id, impound in pairs(Config.Impounds) do
        registerLocation('impound_' .. id, impound, L('open_impound'), function() OpenImpound(id) end, 'fa-solid fa-truck-pickup')
        if impound.blip then
            blips[#blips + 1] = Utils.CreateBlip(impound.coords, Config.Blips.impound, impound.label)
        end
    end

    if useTarget then
        exports.ox_target:addGlobalVehicle({
            {
                name = 'bs_garage_store',
                icon = 'fa-solid fa-square-parking',
                label = L('store_vehicle'),
                distance = Config.TargetDistance + 1.0,
                canInteract = function()
                    return storeZone ~= nil and not cache.vehicle
                end,
                onSelect = function(data)
                    if storeZone then StoreVehicle(data.entity, storeZone) end
                end
            }
        })
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for key in pairs(peds) do removePed(key) end
    for _, b in ipairs(blips) do RemoveBlip(b) end
    if useTarget then exports.ox_target:removeGlobalVehicle('bs_garage_store') end
end)
