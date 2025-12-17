--[[
    Targeting System
    Detection et selection des cibles
]]

Targeting = {
    lastHoverSound = 0,
    wasPointing = false,
}

----------------------------------------
-- Option Visibility Check
----------------------------------------

-- Verifier si une option doit etre cachee
function Targeting.shouldHideOption(option, entity, distance, coords, bone)
    -- Distance check
    local maxDist = option.distance or Config.maxDistance
    if distance > maxDist then
        return true
    end

    -- Bones check
    if option.bones then
        local bones = type(option.bones) == 'table' and option.bones or {option.bones}

        -- Si on a un bone specifique, verifier s'il match
        if bone then
            local boneMatch = false
            for _, b in ipairs(bones) do
                if b == bone then
                    boneMatch = true
                    break
                end
            end
            if not boneMatch then
                return true
            end
        else
            -- Si l'option requiert un bone mais on n'en a pas, verifier via entity
            if entity and DoesEntityExist(entity) then
                local boneMatch = false
                for _, boneName in ipairs(bones) do
                    local boneIndex = GetEntityBoneIndexByName(entity, boneName)
                    if boneIndex ~= -1 then
                        -- Verifier si le point est proche de ce bone
                        local bonePos = GetWorldPositionOfEntityBone(entity, boneIndex)
                        local distToBone = coords and #(coords - bonePos) or 999
                        if distToBone < 0.5 then
                            boneMatch = true
                            break
                        end
                    end
                end
                if not boneMatch then
                    return true
                end
            end
        end
    end

    -- Groups/Jobs check (ESX, QBCore, ox_core)
    if option.groups then
        if not Utils.hasPlayerGotGroup(option.groups) then
            return true
        end
    end

    -- Items check (ox_inventory)
    if option.items then
        local anyItem = option.anyItem or false
        if not Utils.hasPlayerGotItems(option.items, anyItem) then
            return true
        end
    end

    -- canInteract callback
    if option.canInteract and type(option.canInteract) == 'function' then
        local success, result = pcall(option.canInteract, entity, distance, coords, option.name, bone)
        if not success or not result then
            return true
        end
    end

    return false
end

----------------------------------------
-- Find Target
----------------------------------------

-- Trouver la meilleure cible
function Targeting.findTarget(ped)
    local playerPos = GetEntityCoords(ped)
    local result = {
        entity = nil,
        coords = nil,
        distance = Config.maxDistance,
        type = nil,
        options = {},
        zone = nil,
        vehicle = nil,
    }

    -- 1. Chercher les portes de vehicule (defaults)
    if Config.enableDefaults and Defaults then
        local vehicleDoor = Defaults.getClosestVehicleDoor(ped, Config.maxDistance)
        if vehicleDoor and Utils.isReachable(ped, vehicleDoor.position, Config.maxAngle) then
            result.entity = vehicleDoor.vehicle
            result.vehicle = vehicleDoor.vehicle
            result.coords = vehicleDoor.position
            result.distance = vehicleDoor.distance
            result.type = 'vehicle'
            result.options = vehicleDoor.options
            result.doorIndex = vehicleDoor.doorIndex
            result.bone = vehicleDoor.bone
        end

        -- Custom points
        local customPoint = Defaults.getClosestCustomPoint(ped, Config.maxDistance)
        if customPoint and Utils.isReachable(ped, customPoint.position, Config.maxAngle) then
            -- Prendre le plus proche entre porte et point custom
            if not result.coords or customPoint.distance < result.distance then
                result.entity = nil
                result.coords = customPoint.position
                result.distance = customPoint.distance
                result.type = 'point'
                result.options = customPoint.options
            end
        end
    end

    -- 2. Raycast depuis la camera (pour entites avec options enregistrees)
    local hit, hitCoords, hitNormal, entityHit = Utils.raycastFromCamera(Config.maxDistance + 2, 511)

    if hit then
        local distToHit = #(playerPos - hitCoords)

        -- Verifier si dans l'angle atteignable
        if distToHit <= Config.maxDistance and Utils.isReachable(ped, hitCoords, Config.maxAngle) then

            -- Entite touchee avec options enregistrees?
            if entityHit and entityHit ~= 0 and DoesEntityExist(entityHit) then
                local entityOptions = Entities.getOptionsForEntity(entityHit)

                if #entityOptions > 0 then
                    -- Prendre si plus proche ou si pas de resultat
                    if not result.coords or distToHit < result.distance then
                        result.entity = entityHit
                        result.coords = hitCoords
                        result.distance = distToHit
                        result.type = Utils.getEntityType(entityHit)
                        result.options = entityOptions
                    end
                end
            end

            -- Zones a cette position?
            local zones = Zones.getZonesAtPoint(hitCoords)
            if #zones > 0 then
                local closestZone = nil
                local closestDist = Config.maxDistance

                for _, zone in ipairs(zones) do
                    local zoneDist = #(playerPos - zone.coords)
                    if zoneDist < closestDist then
                        closestDist = zoneDist
                        closestZone = zone
                    end
                end

                if closestZone then
                    if not result.coords or closestDist < result.distance then
                        result.zone = closestZone
                        result.coords = closestZone.coords
                        result.distance = closestDist
                        result.options = closestZone.options
                    end
                end
            end
        end
    end

    -- Filtrer les options selon visibilite
    local visibleOptions = {}
    for _, opt in ipairs(result.options) do
        if not Targeting.shouldHideOption(opt, result.entity, result.distance, result.coords) then
            table.insert(visibleOptions, opt)
        end
    end
    result.options = visibleOptions

    return result
end

----------------------------------------
-- Execute Option
----------------------------------------

function Targeting.executeOption(option, target)
    if not option then return end

    local data = {
        entity = target.entity,
        coords = target.coords,
        distance = target.distance,
        zone = target.zone and target.zone.id or nil,
        name = option.name,
    }

    -- Merge all option fields
    for k, v in pairs(option) do
        if data[k] == nil then
            data[k] = v
        end
    end

    -- Priority: onSelect > export > event > serverEvent > command
    if option.onSelect and type(option.onSelect) == 'function' then
        local success, err = pcall(option.onSelect, data)
        if not success then
            print('^1[Immersive Target]^0 onSelect error: ' .. tostring(err))
        end
    elseif option.export then
        local resource, func = option.export:match("([^%.]+)%.(.+)")
        if resource and func then
            local success, err = pcall(function()
                exports[resource][func](nil, data)
            end)
            if not success then
                print('^1[Immersive Target]^0 export error: ' .. tostring(err))
            end
        end
    elseif option.event then
        TriggerEvent(option.event, data)
    elseif option.serverEvent then
        -- Convertir entity en netId pour le serveur
        if data.entity and DoesEntityExist(data.entity) and NetworkGetEntityIsNetworked(data.entity) then
            data.netId = NetworkGetNetworkIdFromEntity(data.entity)
        end
        TriggerServerEvent(option.serverEvent, data)
    elseif option.command then
        ExecuteCommand(option.command)
    end
end

----------------------------------------
-- Visual Feedback
----------------------------------------

function Targeting.drawFeedback(target, armToUse)
    if not target or not target.coords then return end

    local playerPos = GetEntityCoords(PlayerPedId())
    local proximity = 1.0 - (target.distance / Config.maxDistance)
    local canInteract = #target.options > 0

    -- Marker au point cible (seulement si pas de NUI ou si Config.useNui = false)
    if not Config.useNui then
        local alpha = math.floor(proximity * 180)
        local pulse = math.sin(GetGameTimer() / 150.0) * 0.2 + 0.8
        alpha = math.floor(alpha * pulse)

        local r, g, b = 100, 200, 255
        if canInteract then
            r, g, b = 100, 255, 150
        end

        local size = 0.025 + (proximity * 0.015)
        DrawMarker(
            25,
            target.coords.x, target.coords.y, target.coords.z + 0.02,
            0, 0, 0, 0, 0, 0,
            size, size, size,
            r, g, b, alpha,
            false, false, 2, false, nil, nil, false
        )
    end

    -- Outline sur l'entite
    if canInteract and target.entity then
        local c = Config.outline.color
        Utils.setEntityOutline(target.entity, true, c[1], c[2], c[3], c[4])
    else
        Utils.setEntityOutline(nil, false)
    end

    -- Afficher les options via NUI ou en 3D selon config
    if proximity > 0.5 and #target.options > 0 then
        if not Config.useNui then
            -- Affichage 3D (ancien systeme)
            for i, opt in ipairs(target.options) do
                if i <= 5 then -- Max 5 options affichees
                    local textCoords = vector3(
                        target.coords.x,
                        target.coords.y,
                        target.coords.z + 0.08 + (i - 1) * 0.05
                    )

                    local textAlpha = math.floor(proximity * 200)
                    local label = opt.label or opt.name or "Action"

                    -- Highlight la premiere option
                    local color = i == 1 and {255, 255, 255, textAlpha} or {180, 180, 180, math.floor(textAlpha * 0.7)}

                    Utils.drawText3D(textCoords, (i == 1 and "> " or "  ") .. label, 0.28, color)
                end
            end

            -- Indicateur de clic
            if proximity > 0.7 then
                Utils.drawText3D(
                    vector3(target.coords.x, target.coords.y, target.coords.z - 0.02),
                    "[CLIC]",
                    0.22,
                    {150, 150, 150, math.floor(proximity * 150)}
                )
            end
        end
    end
end

----------------------------------------
-- Sound Feedback
----------------------------------------

function Targeting.playHoverSound()
    local currentTime = GetGameTimer()
    if currentTime - Targeting.lastHoverSound > 500 then
        Utils.playSound("hover")
        Targeting.lastHoverSound = currentTime
    end
end

function Targeting.playSelectSound()
    Utils.playSound("select")
end

----------------------------------------
-- Reset
----------------------------------------

function Targeting.reset()
    Targeting.wasPointing = false
    Utils.setEntityOutline(nil, false)
end
