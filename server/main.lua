--[[
    Immersive Target - Server
    Synchronisation des entites et events
    Gestion de la sauvegarde/chargement des points d'interaction custom
]]

-- Entites avec options (pour sync)
local entityOptions = {}

-- Points d'interaction custom
local interactionPoints = {}
local vehicleOverrides = { overrides = {} }

----------------------------------------
-- Helpers JSON
----------------------------------------

local configPath = GetResourcePath(GetCurrentResourceName()) .. '/configs/'

-- Charger un fichier JSON
local function LoadJSON(filename)
    local file = io.open(configPath .. filename, 'r')
    if file then
        local content = file:read('*a')
        file:close()
        if content and content ~= '' then
            return json.decode(content)
        end
    end
    return nil
end

-- Sauvegarder un fichier JSON
local function SaveJSON(filename, data)
    local file = io.open(configPath .. filename, 'w')
    if file then
        file:write(json.encode(data, {indent = true}))
        file:close()
        return true
    end
    return false
end

----------------------------------------
-- Charger les configs au demarrage
----------------------------------------

local function LoadAllConfigs()
    -- Charger les points custom
    local customPoints = LoadJSON('custom_points.json')
    if customPoints then
        interactionPoints = customPoints
        print('^2[Immersive Target]^0 Loaded ' .. #interactionPoints .. ' custom interaction points')
    else
        interactionPoints = {}
        print('^3[Immersive Target]^0 No custom points found, starting fresh')
    end

    -- Charger les overrides vehicules
    local overrides = LoadJSON('vehicle_overrides.json')
    if overrides and overrides.overrides then
        vehicleOverrides = overrides
        local count = 0
        for _ in pairs(vehicleOverrides.overrides) do count = count + 1 end
        print('^2[Immersive Target]^0 Loaded ' .. count .. ' vehicle overrides')
    else
        vehicleOverrides = { description = "Overrides par modele de vehicule", overrides = {} }
    end
end

-- Charger au demarrage
CreateThread(function()
    Wait(100)
    LoadAllConfigs()
end)

----------------------------------------
-- Entity Sync
----------------------------------------

RegisterNetEvent('immersive_target:setEntityHasOptions', function(netId, hasOptions)
    local source = source
    if hasOptions then
        entityOptions[netId] = true
    else
        entityOptions[netId] = nil
    end
end)

-- Cleanup des entites qui n'existent plus
CreateThread(function()
    while true do
        Wait(10000) -- Toutes les 10 secondes

        for netId, _ in pairs(entityOptions) do
            local entity = NetworkGetEntityFromNetworkId(netId)
            if not entity or entity == 0 or not DoesEntityExist(entity) then
                entityOptions[netId] = nil
                TriggerClientEvent('immersive_target:entityRemoved', -1, netId)
            end
        end
    end
end)

----------------------------------------
-- Vehicle Door Toggle (from ox_target)
----------------------------------------

RegisterNetEvent('immersive_target:toggleEntityDoor', function(netId, doorIndex)
    local source = source
    local entity = NetworkGetEntityFromNetworkId(netId)

    if entity and entity ~= 0 and DoesEntityExist(entity) then
        local owner = NetworkGetEntityOwner(entity)
        if owner and owner ~= -1 then
            TriggerClientEvent('immersive_target:toggleDoor', owner, netId, doorIndex)
        end
    end
end)

----------------------------------------
-- Custom Points Management
----------------------------------------

-- Event: Client demande les configs
RegisterNetEvent('immersive_target:requestConfigs', function()
    local source = source
    TriggerClientEvent('immersive_target:receiveConfigs', source, interactionPoints)
end)

-- Event: Client sauvegarde un nouveau point
RegisterNetEvent('immersive_target:savePoint', function(pointData)
    local source = source

    -- Verifier que le point a les donnees necessaires
    if not pointData then
        TriggerClientEvent('immersive_target:notify', source, 'Erreur: donnees invalides', 'error')
        return
    end

    if pointData.type == "entity" and not pointData.model then
        TriggerClientEvent('immersive_target:notify', source, 'Erreur: model manquant pour point entity', 'error')
        return
    end

    if pointData.type == "world" and not pointData.position then
        TriggerClientEvent('immersive_target:notify', source, 'Erreur: position manquante pour point monde', 'error')
        return
    end

    -- Ajouter un ID unique
    pointData.id = #interactionPoints + 1
    pointData.createdBy = GetPlayerName(source)
    pointData.createdAt = os.date('%Y-%m-%d %H:%M:%S')

    table.insert(interactionPoints, pointData)

    -- Sauvegarder dans le fichier
    if SaveJSON('custom_points.json', interactionPoints) then
        TriggerClientEvent('immersive_target:notify', source, 'Point sauvegarde! (ID: ' .. pointData.id .. ')', 'success')
        -- Notifier tous les clients de la mise a jour
        TriggerClientEvent('immersive_target:receiveConfigs', -1, interactionPoints)
        local pointInfo = pointData.type == "world" and "position monde" or ("model " .. tostring(pointData.model))
        print('^2[Immersive Target]^0 New point saved by ' .. GetPlayerName(source) .. ' - ' .. pointInfo)
    else
        TriggerClientEvent('immersive_target:notify', source, 'Erreur lors de la sauvegarde!', 'error')
    end
end)

-- Event: Client supprime un point
RegisterNetEvent('immersive_target:deletePoint', function(pointId)
    local source = source

    for i, point in ipairs(interactionPoints) do
        if point.id == pointId then
            table.remove(interactionPoints, i)

            -- Re-indexer les IDs
            for j, p in ipairs(interactionPoints) do
                p.id = j
            end

            if SaveJSON('custom_points.json', interactionPoints) then
                TriggerClientEvent('immersive_target:notify', source, 'Point supprime!', 'success')
                TriggerClientEvent('immersive_target:receiveConfigs', -1, interactionPoints)
                print('^3[Immersive Target]^0 Point ' .. pointId .. ' deleted by ' .. GetPlayerName(source))
            end
            return
        end
    end

    TriggerClientEvent('immersive_target:notify', source, 'Point non trouve!', 'error')
end)

-- Event: Client modifie un point
RegisterNetEvent('immersive_target:updatePoint', function(pointId, newData)
    local source = source

    for i, point in ipairs(interactionPoints) do
        if point.id == pointId then
            -- Mettre a jour les donnees
            for key, value in pairs(newData) do
                interactionPoints[i][key] = value
            end
            interactionPoints[i].updatedBy = GetPlayerName(source)
            interactionPoints[i].updatedAt = os.date('%Y-%m-%d %H:%M:%S')

            if SaveJSON('custom_points.json', interactionPoints) then
                TriggerClientEvent('immersive_target:notify', source, 'Point mis a jour!', 'success')
                TriggerClientEvent('immersive_target:receiveConfigs', -1, interactionPoints)
            end
            return
        end
    end

    TriggerClientEvent('immersive_target:notify', source, 'Point non trouve!', 'error')
end)

----------------------------------------
-- Save Door Override (from Dev Mode)
----------------------------------------

RegisterNetEvent('immersive_target:saveDoorOverride', function(data)
    local source = source
    local playerName = GetPlayerName(source)

    if not data or not data.vehicleModel or not data.door then
        TriggerClientEvent('immersive_target:notify', source, 'Donnees invalides', 'error')
        return
    end

    -- Charger le fichier overrides actuel
    local overridesFile = LoadResourceFile(GetCurrentResourceName(), 'configs/vehicle_overrides.json')
    local overrides = {overrides = {}}

    if overridesFile then
        local decoded = json.decode(overridesFile)
        if decoded then
            overrides = decoded
        end
    end

    -- Creer/mettre a jour l'override pour ce modele
    local modelKey = tostring(data.vehicleModel)
    if not overrides.overrides[modelKey] then
        overrides.overrides[modelKey] = {
            dynamicMovement = {heightOffset = 0.8, depthOffset = 0.3},
            doors = {}
        }
    end

    -- Chercher si cette porte existe deja
    local found = false
    for i, door in ipairs(overrides.overrides[modelKey].doors) do
        if door.doorIndex == data.door.doorIndex then
            overrides.overrides[modelKey].doors[i] = data.door
            found = true
            break
        end
    end

    if not found then
        table.insert(overrides.overrides[modelKey].doors, data.door)
    end

    -- Sauvegarder
    local jsonStr = json.encode(overrides, {indent = true})
    SaveResourceFile(GetCurrentResourceName(), 'configs/vehicle_overrides.json', jsonStr, -1)

    -- Mettre a jour la cache locale
    vehicleOverrides = overrides

    -- Notifier tous les clients
    TriggerClientEvent('immersive_target:overridesUpdated', -1, overrides.overrides)
    TriggerClientEvent('immersive_target:notify', source, 'Override sauvegarde pour ' .. data.door.name, 'success')

    print('^2[Immersive Target]^0 Door override saved by ' .. playerName .. ' for model ' .. modelKey)
end)

----------------------------------------
-- Commandes Admin
----------------------------------------

-- Recharger les configs
RegisterCommand('target_reload', function(source)
    if source == 0 then -- Console seulement
        LoadAllConfigs()
        TriggerClientEvent('immersive_target:receiveConfigs', -1, interactionPoints)
        TriggerClientEvent('immersive_target:overridesUpdated', -1, vehicleOverrides.overrides)
        print('^2[Immersive Target]^0 Configs reloaded from console')
    end
end, true)

----------------------------------------
-- Debug
----------------------------------------

RegisterCommand('immersive_target_debug', function(source, args)
    print('^3[Immersive Target Server]^0 Active entities: ' .. (function()
        local count = 0
        for _ in pairs(entityOptions) do count = count + 1 end
        return count
    end)())
    print('^3[Immersive Target Server]^0 Custom points: ' .. #interactionPoints)
    print('^3[Immersive Target Server]^0 Vehicle overrides: ' .. (function()
        local count = 0
        for _ in pairs(vehicleOverrides.overrides) do count = count + 1 end
        return count
    end)())
end, true)

print('^2[Immersive Target]^0 Server loaded')
