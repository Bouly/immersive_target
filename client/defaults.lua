--[[
    Defaults - Vehicle Doors & Custom Points
    Charge les configs JSON et enregistre les options par defaut
]]

local vehicleDoorsConfig = {
    doors = {},
    dynamicMovement = { heightOffset = 0.8, depthOffset = 0.3 }
}
local vehicleOverrides = {}
local customPoints = {}

----------------------------------------
-- Load Configs
----------------------------------------

local function LoadConfigs()
    -- Vehicle doors config
    local doorsFile = LoadResourceFile(GetCurrentResourceName(), 'configs/vehicle_doors.json')
    if doorsFile then
        local config = json.decode(doorsFile)
        if config then
            vehicleDoorsConfig = config
            print('^2[Immersive Target]^0 Loaded ' .. #config.doors .. ' door configs')
        end
    end

    -- Vehicle overrides
    local overridesFile = LoadResourceFile(GetCurrentResourceName(), 'configs/vehicle_overrides.json')
    if overridesFile then
        local data = json.decode(overridesFile)
        if data and data.overrides then
            vehicleOverrides = data.overrides
            local count = 0
            for _ in pairs(vehicleOverrides) do count = count + 1 end
            print('^2[Immersive Target]^0 Loaded ' .. count .. ' vehicle overrides')
        end
    end

    -- Custom points
    local pointsFile = LoadResourceFile(GetCurrentResourceName(), 'configs/custom_points.json')
    if pointsFile then
        local points = json.decode(pointsFile)
        if points then
            customPoints = points
            print('^2[Immersive Target]^0 Loaded ' .. #points .. ' custom points')
        end
    end
end

----------------------------------------
-- Get Vehicle Door Config
----------------------------------------

local function GetVehicleDoorsForModel(vehicleModel)
    local modelStr = tostring(vehicleModel)
    local dynMove = vehicleDoorsConfig.dynamicMovement

    if not vehicleOverrides[modelStr] then
        return vehicleDoorsConfig.doors, dynMove
    end

    local overrideData = vehicleOverrides[modelStr]
    local mergedDoors = {}

    -- Copier les portes generiques
    for _, door in ipairs(vehicleDoorsConfig.doors) do
        local overrideDoor = nil
        if overrideData.doors then
            for _, oDoor in ipairs(overrideData.doors) do
                if oDoor.doorIndex == door.doorIndex then
                    overrideDoor = oDoor
                    break
                end
            end
        end

        if overrideDoor then
            table.insert(mergedDoors, overrideDoor)
        else
            table.insert(mergedDoors, door)
        end
    end

    -- Ajouter les portes override qui n'existent pas dans generique
    if overrideData.doors then
        for _, oDoor in ipairs(overrideData.doors) do
            local exists = false
            for _, door in ipairs(vehicleDoorsConfig.doors) do
                if door.doorIndex == oDoor.doorIndex then
                    exists = true
                    break
                end
            end
            if not exists then
                table.insert(mergedDoors, oDoor)
            end
        end
    end

    local dynMoveOverride = overrideData.dynamicMovement or dynMove
    return mergedDoors, dynMoveOverride
end

----------------------------------------
-- Toggle Door Action
----------------------------------------

local function ToggleVehicleDoor(data)
    local vehicle = data.vehicle
    local doorIndex = data.doorIndex

    if not vehicle or not DoesEntityExist(vehicle) then return end

    local isOpen = GetVehicleDoorAngleRatio(vehicle, doorIndex) > 0.1

    if isOpen then
        SetVehicleDoorShut(vehicle, doorIndex, false)
    else
        SetVehicleDoorOpen(vehicle, doorIndex, false, false)
    end

    -- Sync avec le serveur si networked
    if NetworkGetEntityIsNetworked(vehicle) then
        local netId = NetworkGetNetworkIdFromEntity(vehicle)
        TriggerServerEvent('immersive_target:toggleEntityDoor', netId, doorIndex)
    end
end

-- Event du serveur pour sync
RegisterNetEvent('immersive_target:toggleDoor', function(netId, doorIndex)
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if vehicle and DoesEntityExist(vehicle) then
        local isOpen = GetVehicleDoorAngleRatio(vehicle, doorIndex) > 0.1
        if isOpen then
            SetVehicleDoorShut(vehicle, doorIndex, false)
        else
            SetVehicleDoorOpen(vehicle, doorIndex, false, false)
        end
    end
end)

----------------------------------------
-- Find Closest Vehicle Door
----------------------------------------

function Defaults_GetClosestVehicleDoor(ped, maxDist)
    local playerCoords = GetEntityCoords(ped)
    local vehicle = GetClosestVehicle(playerCoords.x, playerCoords.y, playerCoords.z, maxDist + 3.0, 0, 71)

    if vehicle == 0 then return nil end

    local vehicleModel = GetEntityModel(vehicle)
    local doors, dynMove = GetVehicleDoorsForModel(vehicleModel)

    if not doors or #doors == 0 then return nil end

    local closestDoor = nil
    local closestDist = maxDist

    for _, door in ipairs(doors) do
        local boneIndex = GetEntityBoneIndexByName(vehicle, door.bone)
        if boneIndex ~= -1 then
            local bonePos = GetWorldPositionOfEntityBone(vehicle, boneIndex)
            local vehHeading = GetEntityHeading(vehicle)
            local headingRad = math.rad(vehHeading)

            -- Appliquer l'offset
            local offset = door.offset or { x = 0, y = 0, z = 0 }
            if offset.x ~= 0 or offset.y ~= 0 or offset.z ~= 0 then
                local worldOffsetX = offset.x * math.cos(headingRad) - offset.y * math.sin(headingRad)
                local worldOffsetY = offset.x * math.sin(headingRad) + offset.y * math.cos(headingRad)
                bonePos = vector3(bonePos.x + worldOffsetX, bonePos.y + worldOffsetY, bonePos.z + offset.z)
            end

            -- Mouvement dynamique capot/coffre
            if door.isHood or door.isTrunk then
                local doorAngle = GetVehicleDoorAngleRatio(vehicle, door.doorIndex)
                if doorAngle > 0 then
                    local heightOffset = doorAngle * dynMove.heightOffset
                    local depthOffset = doorAngle * dynMove.depthOffset

                    if door.isHood then
                        local backX = math.sin(headingRad) * depthOffset
                        local backY = -math.cos(headingRad) * depthOffset
                        bonePos = vector3(bonePos.x + backX, bonePos.y + backY, bonePos.z + heightOffset)
                    else
                        local forwardX = -math.sin(headingRad) * depthOffset
                        local forwardY = math.cos(headingRad) * depthOffset
                        bonePos = vector3(bonePos.x + forwardX, bonePos.y + forwardY, bonePos.z + heightOffset)
                    end
                end
            end

            local dist = #(playerCoords - bonePos)
            if dist < closestDist then
                closestDist = dist
                closestDoor = {
                    vehicle = vehicle,
                    position = bonePos,
                    distance = dist,
                    name = door.name,
                    doorIndex = door.doorIndex,
                    bone = door.bone,
                    isHood = door.isHood,
                    isTrunk = door.isTrunk,
                    options = {
                        {
                            name = 'door_' .. door.doorIndex,
                            label = door.name,
                            icon = door.isHood and 'fa-solid fa-car' or (door.isTrunk and 'fa-solid fa-box' or 'fa-solid fa-door-open'),
                            distance = Config.maxDistance,
                            onSelect = ToggleVehicleDoor,
                            vehicle = vehicle,
                            doorIndex = door.doorIndex,
                        }
                    }
                }
            end
        end
    end

    return closestDoor
end

----------------------------------------
-- Find Closest Custom Point
----------------------------------------

function Defaults_GetClosestCustomPoint(ped, maxDist)
    local playerCoords = GetEntityCoords(ped)
    local closestPoint = nil
    local closestDist = maxDist

    for _, point in ipairs(customPoints) do
        if point.type == 'world' and point.position then
            local pointPos = vector3(point.position.x, point.position.y, point.position.z)
            local dist = #(playerCoords - pointPos)

            if dist < closestDist then
                closestDist = dist
                closestPoint = {
                    position = pointPos,
                    distance = dist,
                    name = point.name or 'Point',
                    options = {
                        {
                            name = 'point_' .. point.id,
                            label = point.name or 'Interagir',
                            icon = 'fa-solid fa-hand-pointer',
                            distance = Config.maxDistance,
                        }
                    }
                }
            end
        end
    end

    return closestPoint
end

----------------------------------------
-- Update Overrides (from server)
----------------------------------------

local function UpdateOverrides(newOverrides)
    if newOverrides then
        vehicleOverrides = newOverrides
        local count = 0
        for _ in pairs(vehicleOverrides) do count = count + 1 end
        print('^2[Immersive Target]^0 Overrides reloaded: ' .. count .. ' models')
    end
end

----------------------------------------
-- Init
----------------------------------------

CreateThread(function()
    Wait(100)
    LoadConfigs()
end)

-- Export pour targeting.lua et debug.lua
Defaults = {
    getClosestVehicleDoor = Defaults_GetClosestVehicleDoor,
    getClosestCustomPoint = Defaults_GetClosestCustomPoint,
    updateOverrides = UpdateOverrides,
}
