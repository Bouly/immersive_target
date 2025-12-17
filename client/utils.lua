--[[
    Utilities
    Fonctions utilitaires
]]

Utils = {}

-- Lerp simple
function Utils.lerp(a, b, t)
    return a + (b - a) * t
end

-- Lerp vector3
function Utils.lerpVector3(from, to, t)
    return vector3(
        Utils.lerp(from.x, to.x, t),
        Utils.lerp(from.y, to.y, t),
        Utils.lerp(from.z, to.z, t)
    )
end

-- Charger un dictionnaire d'animation
function Utils.loadAnimDict(dict)
    if not HasAnimDictLoaded(dict) then
        RequestAnimDict(dict)
        local timeout = 0
        while not HasAnimDictLoaded(dict) and timeout < 1000 do
            Wait(10)
            timeout = timeout + 10
        end
    end
    return HasAnimDictLoaded(dict)
end

-- Charger un modele
function Utils.loadModel(model)
    local hash = type(model) == 'number' and model or GetHashKey(model)
    if not IsModelValid(hash) then return nil end

    RequestModel(hash)
    local timeout = 0
    while not HasModelLoaded(hash) and timeout < 5000 do
        Wait(10)
        timeout = timeout + 10
    end

    return HasModelLoaded(hash) and hash or nil
end

-- Raycast depuis la camera
function Utils.raycastFromCamera(distance, flags)
    local camCoords = GetGameplayCamCoord()
    local camRot = GetGameplayCamRot(2)

    local forwardX = -math.sin(math.rad(camRot.z)) * math.cos(math.rad(camRot.x))
    local forwardY = math.cos(math.rad(camRot.z)) * math.cos(math.rad(camRot.x))
    local forwardZ = math.sin(math.rad(camRot.x))

    local endCoords = vector3(
        camCoords.x + forwardX * distance,
        camCoords.y + forwardY * distance,
        camCoords.z + forwardZ * distance
    )

    local ray = StartShapeTestRay(
        camCoords.x, camCoords.y, camCoords.z,
        endCoords.x, endCoords.y, endCoords.z,
        flags or 511,
        PlayerPedId(),
        0
    )

    local _, hit, hitCoords, hitNormal, entityHit = GetShapeTestResult(ray)
    return hit == 1, hitCoords, hitNormal, entityHit
end

-- Obtenir le type d'entite
function Utils.getEntityType(entity)
    if not entity or entity == 0 then return nil end
    local entityType = GetEntityType(entity)
    if entityType == 1 then return 'ped'
    elseif entityType == 2 then return 'vehicle'
    elseif entityType == 3 then return 'object'
    end
    return nil
end

-- Verifier si c'est un joueur
function Utils.isPlayer(ped)
    if not ped or ped == 0 then return false end
    return IsPedAPlayer(ped)
end

-- Obtenir l'angle relatif vers une position
function Utils.getRelativeAngle(ped, targetPos)
    local pedPos = GetEntityCoords(ped)
    local pedHeading = GetEntityHeading(ped)

    local dx = targetPos.x - pedPos.x
    local dy = targetPos.y - pedPos.y

    local angleToTarget = math.deg(math.atan2(-dx, dy))
    if angleToTarget < 0 then angleToTarget = angleToTarget + 360 end

    local relativeAngle = angleToTarget - pedHeading
    if relativeAngle > 180 then relativeAngle = relativeAngle - 360 end
    if relativeAngle < -180 then relativeAngle = relativeAngle + 360 end

    return relativeAngle
end

-- Verifier si une position est atteignable (devant le joueur)
function Utils.isReachable(ped, targetPos, maxAngle)
    local relativeAngle = math.abs(Utils.getRelativeAngle(ped, targetPos))
    return relativeAngle <= (maxAngle or Config.maxAngle)
end

-- Choisir le meilleur bras selon la position
function Utils.getBestArm(ped, targetPos)
    local relativeAngle = Utils.getRelativeAngle(ped, targetPos)
    -- Angle positif = cible a droite -> bras gauche (3)
    -- Angle negatif = cible a gauche -> bras droit (4)
    return relativeAngle >= 0 and 3 or 4
end

-- Jouer un son de feedback
function Utils.playSound(soundType)
    if not Config.sounds.enabled then return end

    local sound = Config.sounds[soundType]
    if sound then
        PlaySoundFrontend(-1, sound.name, sound.set, true)
    end
end

-- Gerer l'outline sur une entite
local outlinedEntity = nil

function Utils.setEntityOutline(entity, enabled, r, g, b, a)
    if not Config.outline.enabled then return end

    if enabled then
        if outlinedEntity and outlinedEntity ~= entity and DoesEntityExist(outlinedEntity) then
            SetEntityDrawOutline(outlinedEntity, false)
        end
        if entity and DoesEntityExist(entity) then
            SetEntityDrawOutline(entity, true)
            SetEntityDrawOutlineColor(r or 100, g or 220, b or 255, a or 200)
            SetEntityDrawOutlineShader(1)
            outlinedEntity = entity
        end
    else
        if outlinedEntity and DoesEntityExist(outlinedEntity) then
            SetEntityDrawOutline(outlinedEntity, false)
        end
        outlinedEntity = nil
    end
end

-- Dessiner du texte 3D
function Utils.drawText3D(coords, text, scale, color)
    local onScreen, screenX, screenY = World3dToScreen2d(coords.x, coords.y, coords.z)
    if onScreen then
        SetTextFont(4)
        SetTextScale(0.0, scale or 0.35)
        SetTextColour(color and color[1] or 255, color and color[2] or 255, color and color[3] or 255, color and color[4] or 255)
        SetTextDropshadow(2, 0, 0, 0, 200)
        SetTextOutline()
        SetTextCentre(true)
        BeginTextCommandDisplayText("STRING")
        AddTextComponentSubstringPlayerName(text)
        EndTextCommandDisplayText(screenX, screenY)
    end
end

----------------------------------------
-- Items Check (ox_inventory compatible)
----------------------------------------

local playerItems = {}

-- Verifier si un export existe
function Utils.hasExport(export)
    local resource, exportName = string.strsplit('.', export)
    if not resource or not exportName then return false end

    local success = pcall(function()
        return exports[resource][exportName]
    end)
    return success
end

-- Obtenir les items du joueur
function Utils.getItems()
    return playerItems
end

-- Verifier si le joueur a les items requis
function Utils.hasPlayerGotItems(filter, hasAny)
    if not filter then return true end
    if not playerItems then return true end

    local filterType = type(filter)

    if filterType == 'string' then
        return (playerItems[filter] or 0) > 0
    elseif filterType == 'table' then
        -- Determiner si c'est un array ou un hash
        local isArray = #filter > 0

        if isArray then
            -- Array de noms d'items
            for i = 1, #filter do
                local hasItem = (playerItems[filter[i]] or 0) > 0
                if hasAny then
                    if hasItem then return true end
                elseif not hasItem then
                    return false
                end
            end
        else
            -- Hash {item = count}
            for name, amount in pairs(filter) do
                local hasItem = (playerItems[name] or 0) >= amount
                if hasAny then
                    if hasItem then return true end
                elseif not hasItem then
                    return false
                end
            end
        end
    end

    return not hasAny
end

----------------------------------------
-- Groups/Jobs Check (framework compatible)
----------------------------------------

local playerGroups = {}

-- Obtenir les groupes du joueur
function Utils.getGroups()
    return playerGroups
end

-- Verifier si le joueur a les groupes requis
function Utils.hasPlayerGotGroup(filter)
    if not filter then return true end

    local filterType = type(filter)

    if filterType == 'string' then
        return playerGroups[filter] ~= nil
    elseif filterType == 'table' then
        -- Determiner si c'est un array ou un hash
        local isArray = #filter > 0

        if isArray then
            -- Array de noms de groupes (any match)
            for i = 1, #filter do
                if playerGroups[filter[i]] then
                    return true
                end
            end
            return false
        else
            -- Hash {group = minGrade}
            for group, minGrade in pairs(filter) do
                local playerGrade = playerGroups[group]
                if playerGrade and playerGrade >= minGrade then
                    return true
                end
            end
            return false
        end
    end

    return true
end

----------------------------------------
-- Framework Integration
----------------------------------------

-- Initialisation des items et groupes selon le framework
CreateThread(function()
    Wait(1000)

    -- ox_inventory integration
    if Utils.hasExport('ox_inventory.Items') then
        setmetatable(playerItems, {
            __index = function(self, index)
                self[index] = exports.ox_inventory:Search('count', index) or 0
                return self[index]
            end
        })

        AddEventHandler('ox_inventory:itemCount', function(name, count)
            playerItems[name] = count
        end)

        print('^2[Immersive Target]^0 ox_inventory integration loaded')
    end

    -- ESX integration
    if Utils.hasExport('es_extended.getSharedObject') then
        local ESX = exports['es_extended']:getSharedObject()

        local function updateJob()
            local playerData = ESX.GetPlayerData()
            if playerData and playerData.job then
                playerGroups = {}
                playerGroups[playerData.job.name] = playerData.job.grade
            end
        end

        RegisterNetEvent('esx:setJob', function(job)
            playerGroups = {}
            playerGroups[job.name] = job.grade
        end)

        -- Initial load
        while not ESX.GetPlayerData().job do Wait(100) end
        updateJob()

        print('^2[Immersive Target]^0 ESX integration loaded')

    -- QBCore/QBX integration
    elseif Utils.hasExport('qbx_core.HasGroup') or Utils.hasExport('qb-core.GetCoreObject') then
        local QBCore = nil

        if Utils.hasExport('qbx_core.HasGroup') then
            -- QBX
            Utils.hasPlayerGotGroup = function(filter)
                if not filter then return true end
                return exports.qbx_core:HasGroup(filter)
            end
        else
            -- QB-Core legacy
            QBCore = exports['qb-core']:GetCoreObject()

            local function updateJob()
                local PlayerData = QBCore.Functions.GetPlayerData()
                if PlayerData and PlayerData.job then
                    playerGroups = {}
                    playerGroups[PlayerData.job.name] = PlayerData.job.grade.level
                end
                if PlayerData and PlayerData.gang then
                    playerGroups[PlayerData.gang.name] = PlayerData.gang.grade.level
                end
            end

            RegisterNetEvent('QBCore:Client:OnJobUpdate', function(job)
                playerGroups[job.name] = job.grade.level
            end)

            RegisterNetEvent('QBCore:Client:OnGangUpdate', function(gang)
                playerGroups[gang.name] = gang.grade.level
            end)

            updateJob()
        end

        print('^2[Immersive Target]^0 QBCore integration loaded')

    -- ox_core integration
    elseif Utils.hasExport('ox_core.GetPlayer') then
        local Ox = require '@ox_core.lib.init'

        if Ox then
            local player = Ox.GetPlayer()
            if player then
                for group, grade in pairs(player.getGroups()) do
                    playerGroups[group] = grade
                end
            end

            AddEventHandler('ox:setGroup', function(group, grade)
                playerGroups[group] = grade
            end)

            print('^2[Immersive Target]^0 ox_core integration loaded')
        end
    end
end)
