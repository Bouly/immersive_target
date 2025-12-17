--[[
    Entity Management
    Gestion des options par entites, modeles, types
]]

Entities = {
    -- Options globales par type
    globalPed = {},
    globalVehicle = {},
    globalObject = {},
    globalPlayer = {},

    -- Options par modele
    models = {},            -- models[hash] = {options}

    -- Options par entite (network ID)
    entities = {},          -- entities[netId] = {options}

    -- Options par entite locale (entity handle)
    localEntities = {},     -- localEntities[handle] = {options}

    -- Options globales (toujours visibles)
    global = {},
}

--[[
    Option Structure (compatible ox_target):
    {
        name = string,              -- Identifiant unique
        label = string,             -- Texte affiche
        icon = string,              -- Icone Font Awesome
        iconColor = string,         -- Couleur hex de l'icone
        distance = number,          -- Distance max (default: Config.maxDistance)
        bones = string|table,       -- Bones a verifier
        offset = vector3,           -- Offset sur l'entite
        offsetSize = number,        -- Rayon autour de l'offset
        groups = table,             -- Jobs/groups requis
        items = table,              -- Items requis
        canInteract = function,     -- Callback de visibilite
        onSelect = function,        -- Callback d'action
        event = string,             -- Event client
        serverEvent = string,       -- Event serveur
        command = string,           -- Commande
        resource = string,          -- Resource source
    }
]]

-- Normaliser les options (s'assurer que c'est un array)
local function normalizeOptions(options, resource)
    if not options then return {} end

    local result = {}
    if options.name or options.label then
        -- Single option
        options.resource = options.resource or resource or GetInvokingResource() or 'immersive_target'
        table.insert(result, options)
    else
        -- Array of options
        for _, opt in ipairs(options) do
            opt.resource = opt.resource or resource or GetInvokingResource() or 'immersive_target'
            table.insert(result, opt)
        end
    end
    return result
end

-- Fusionner des options (ajouter sans dupliquer)
local function mergeOptions(existing, new)
    for _, newOpt in ipairs(new) do
        local found = false
        for i, existOpt in ipairs(existing) do
            if existOpt.name and existOpt.name == newOpt.name then
                existing[i] = newOpt -- Remplacer
                found = true
                break
            end
        end
        if not found then
            table.insert(existing, newOpt)
        end
    end
    return existing
end

-- Supprimer des options par nom
local function removeOptionsByName(options, names)
    if type(names) == 'string' then names = {names} end
    if not names then return options end

    local result = {}
    for _, opt in ipairs(options) do
        local keep = true
        for _, name in ipairs(names) do
            if opt.name == name then
                keep = false
                break
            end
        end
        if keep then
            table.insert(result, opt)
        end
    end
    return result
end

-- Supprimer les options d'une resource
local function removeOptionsByResource(options, resource)
    local result = {}
    for _, opt in ipairs(options) do
        if opt.resource ~= resource then
            table.insert(result, opt)
        end
    end
    return result
end

----------------------------------------
-- Global Entity Types
----------------------------------------

function Entities.addGlobalPed(options)
    local opts = normalizeOptions(options)
    Entities.globalPed = mergeOptions(Entities.globalPed, opts)
end

function Entities.removeGlobalPed(names)
    Entities.globalPed = removeOptionsByName(Entities.globalPed, names)
end

function Entities.addGlobalVehicle(options)
    local opts = normalizeOptions(options)
    Entities.globalVehicle = mergeOptions(Entities.globalVehicle, opts)
end

function Entities.removeGlobalVehicle(names)
    Entities.globalVehicle = removeOptionsByName(Entities.globalVehicle, names)
end

function Entities.addGlobalObject(options)
    local opts = normalizeOptions(options)
    Entities.globalObject = mergeOptions(Entities.globalObject, opts)
end

function Entities.removeGlobalObject(names)
    Entities.globalObject = removeOptionsByName(Entities.globalObject, names)
end

function Entities.addGlobalPlayer(options)
    local opts = normalizeOptions(options)
    Entities.globalPlayer = mergeOptions(Entities.globalPlayer, opts)
end

function Entities.removeGlobalPlayer(names)
    Entities.globalPlayer = removeOptionsByName(Entities.globalPlayer, names)
end

----------------------------------------
-- Model-based
----------------------------------------

function Entities.addModel(models, options)
    if type(models) ~= 'table' then models = {models} end
    local opts = normalizeOptions(options)

    for _, model in ipairs(models) do
        local hash = type(model) == 'number' and model or GetHashKey(model)
        Entities.models[hash] = Entities.models[hash] or {}
        Entities.models[hash] = mergeOptions(Entities.models[hash], opts)
    end
end

function Entities.removeModel(models, names)
    if type(models) ~= 'table' then models = {models} end

    for _, model in ipairs(models) do
        local hash = type(model) == 'number' and model or GetHashKey(model)
        if Entities.models[hash] then
            if names then
                Entities.models[hash] = removeOptionsByName(Entities.models[hash], names)
            else
                Entities.models[hash] = nil
            end
        end
    end
end

----------------------------------------
-- Networked Entities
----------------------------------------

function Entities.addEntity(netIds, options)
    if type(netIds) ~= 'table' then netIds = {netIds} end
    local opts = normalizeOptions(options)

    for _, netId in ipairs(netIds) do
        Entities.entities[netId] = Entities.entities[netId] or {}
        Entities.entities[netId] = mergeOptions(Entities.entities[netId], opts)
    end
end

function Entities.removeEntity(netIds, names)
    if type(netIds) ~= 'table' then netIds = {netIds} end

    for _, netId in ipairs(netIds) do
        if Entities.entities[netId] then
            if names then
                Entities.entities[netId] = removeOptionsByName(Entities.entities[netId], names)
            else
                Entities.entities[netId] = nil
            end
        end
    end
end

----------------------------------------
-- Local Entities
----------------------------------------

function Entities.addLocalEntity(handles, options)
    if type(handles) ~= 'table' then handles = {handles} end
    local opts = normalizeOptions(options)

    for _, handle in ipairs(handles) do
        Entities.localEntities[handle] = Entities.localEntities[handle] or {}
        Entities.localEntities[handle] = mergeOptions(Entities.localEntities[handle], opts)
    end
end

function Entities.removeLocalEntity(handles, names)
    if type(handles) ~= 'table' then handles = {handles} end

    for _, handle in ipairs(handles) do
        if Entities.localEntities[handle] then
            if names then
                Entities.localEntities[handle] = removeOptionsByName(Entities.localEntities[handle], names)
            else
                Entities.localEntities[handle] = nil
            end
        end
    end
end

----------------------------------------
-- Global Options
----------------------------------------

function Entities.addGlobalOption(options)
    local opts = normalizeOptions(options)
    Entities.global = mergeOptions(Entities.global, opts)
end

function Entities.removeGlobalOption(names)
    Entities.global = removeOptionsByName(Entities.global, names)
end

----------------------------------------
-- Get Options for Target
----------------------------------------

-- Obtenir toutes les options pour une entite
function Entities.getOptionsForEntity(entity)
    if not entity or entity == 0 or not DoesEntityExist(entity) then
        return {}
    end

    local result = {}
    local entityType = Utils.getEntityType(entity)
    local model = GetEntityModel(entity)
    local netId = NetworkGetEntityIsNetworked(entity) and NetworkGetNetworkIdFromEntity(entity) or nil

    -- 1. Options globales
    for _, opt in ipairs(Entities.global) do
        table.insert(result, opt)
    end

    -- 2. Options par type
    if entityType == 'ped' then
        if Utils.isPlayer(entity) then
            for _, opt in ipairs(Entities.globalPlayer) do
                table.insert(result, opt)
            end
        else
            for _, opt in ipairs(Entities.globalPed) do
                table.insert(result, opt)
            end
        end
    elseif entityType == 'vehicle' then
        for _, opt in ipairs(Entities.globalVehicle) do
            table.insert(result, opt)
        end
    elseif entityType == 'object' then
        for _, opt in ipairs(Entities.globalObject) do
            table.insert(result, opt)
        end
    end

    -- 3. Options par modele
    if Entities.models[model] then
        for _, opt in ipairs(Entities.models[model]) do
            table.insert(result, opt)
        end
    end

    -- 4. Options par netId
    if netId and Entities.entities[netId] then
        for _, opt in ipairs(Entities.entities[netId]) do
            table.insert(result, opt)
        end
    end

    -- 5. Options par handle local
    if Entities.localEntities[entity] then
        for _, opt in ipairs(Entities.localEntities[entity]) do
            table.insert(result, opt)
        end
    end

    return result
end

----------------------------------------
-- Cleanup
----------------------------------------

-- Supprimer tout d'une resource
function Entities.removeByResource(resource)
    Entities.globalPed = removeOptionsByResource(Entities.globalPed, resource)
    Entities.globalVehicle = removeOptionsByResource(Entities.globalVehicle, resource)
    Entities.globalObject = removeOptionsByResource(Entities.globalObject, resource)
    Entities.globalPlayer = removeOptionsByResource(Entities.globalPlayer, resource)
    Entities.global = removeOptionsByResource(Entities.global, resource)

    for hash, opts in pairs(Entities.models) do
        Entities.models[hash] = removeOptionsByResource(opts, resource)
        if #Entities.models[hash] == 0 then
            Entities.models[hash] = nil
        end
    end

    for netId, opts in pairs(Entities.entities) do
        Entities.entities[netId] = removeOptionsByResource(opts, resource)
        if #Entities.entities[netId] == 0 then
            Entities.entities[netId] = nil
        end
    end

    for handle, opts in pairs(Entities.localEntities) do
        Entities.localEntities[handle] = removeOptionsByResource(opts, resource)
        if #Entities.localEntities[handle] == 0 then
            Entities.localEntities[handle] = nil
        end
    end
end
