--[[
    ox_target Compatibility Layer
    Permet aux scripts utilisant ox_target de fonctionner avec immersive_target
]]

-- Re-exporter sous le nom ox_target
local ox_target = {}

-- Zone API
ox_target.addBoxZone = API.addBoxZone
ox_target.addSphereZone = API.addSphereZone
ox_target.addPolyZone = API.addPolyZone
ox_target.removeZone = API.removeZone
ox_target.zoneExists = API.zoneExists

-- Global Types
ox_target.addGlobalPed = API.addGlobalPed
ox_target.removeGlobalPed = API.removeGlobalPed
ox_target.addGlobalVehicle = API.addGlobalVehicle
ox_target.removeGlobalVehicle = API.removeGlobalVehicle
ox_target.addGlobalObject = API.addGlobalObject
ox_target.removeGlobalObject = API.removeGlobalObject
ox_target.addGlobalPlayer = API.addGlobalPlayer
ox_target.removeGlobalPlayer = API.removeGlobalPlayer

-- Models
ox_target.addModel = API.addModel
ox_target.removeModel = API.removeModel

-- Entities
ox_target.addEntity = API.addEntity
ox_target.removeEntity = API.removeEntity
ox_target.addLocalEntity = API.addLocalEntity
ox_target.removeLocalEntity = API.removeLocalEntity

-- Global Options
ox_target.addGlobalOption = API.addGlobalOption
ox_target.removeGlobalOption = API.removeGlobalOption

-- State
ox_target.disableTargeting = API.disableTargeting
ox_target.isActive = API.isActive
ox_target.isDisabled = API.isDisabled

-- Menu
ox_target.openMenu = API.openMenu
ox_target.closeMenu = API.closeMenu
ox_target.isMenuOpen = API.isMenuOpen

-- Raycast
ox_target.raycast = API.raycast
ox_target.getCurrentTarget = API.getCurrentTarget

-- Register all as ox_target exports
for name, fn in pairs(ox_target) do
    exports(name, fn)
end

----------------------------------------
-- qtarget Compatibility
----------------------------------------

-- Conversion des options qtarget vers ox_target format
local function convertQtargetOptions(options)
    local result = {}

    for _, opt in ipairs(options) do
        local converted = {
            name = opt.name or opt.label,
            label = opt.label,
            icon = opt.icon,
            distance = opt.targetDistance or opt.distance,
            canInteract = opt.canInteract,
            resource = GetInvokingResource()
        }

        -- action -> onSelect
        if opt.action then
            converted.onSelect = opt.action
        end

        -- job -> groups
        if opt.job then
            converted.groups = opt.job
        end

        -- item/required_item -> items
        if opt.item then
            converted.items = type(opt.item) == 'table' and opt.item or {opt.item}
        elseif opt.required_item then
            converted.items = type(opt.required_item) == 'table' and opt.required_item or {opt.required_item}
        end

        -- event handling
        if opt.event and opt.type then
            if opt.type == 'server' then
                converted.serverEvent = opt.event
            elseif opt.type == 'command' then
                converted.command = opt.event
            else
                converted.event = opt.event
            end
        elseif opt.event then
            converted.event = opt.event
        end

        table.insert(result, converted)
    end

    return result
end

-- qtarget Zone API
local function AddBoxZone(name, center, width, length, options, targetoptions)
    local rotation = options.heading or 0
    local minZ = options.minZ or (center.z - 1)
    local maxZ = options.maxZ or (center.z + 1)
    local height = maxZ - minZ

    return API.addBoxZone({
        name = name,
        coords = vector3(center.x, center.y, minZ + height / 2),
        size = vector3(width, length, height),
        rotation = rotation,
        debug = options.debugPoly,
        options = convertQtargetOptions(targetoptions.options or {})
    })
end

local function AddCircleZone(name, center, radius, options, targetoptions)
    return API.addSphereZone({
        name = name,
        coords = center,
        radius = radius,
        debug = options.debugPoly,
        options = convertQtargetOptions(targetoptions.options or {})
    })
end

local function AddPolyZone(name, points, options, targetoptions)
    return API.addPolyZone({
        name = name,
        points = points,
        thickness = (options.maxZ or 4) - (options.minZ or 0),
        debug = options.debugPoly,
        options = convertQtargetOptions(targetoptions.options or {})
    })
end

local function RemoveZone(id)
    return API.removeZone(id)
end

local function AddTargetEntity(entities, options)
    if type(entities) ~= 'table' then entities = {entities} end
    local opts = convertQtargetOptions(options.options or {})

    for _, entity in ipairs(entities) do
        if NetworkGetEntityIsNetworked(entity) then
            local netId = NetworkGetNetworkIdFromEntity(entity)
            API.addEntity(netId, opts)
        else
            API.addLocalEntity(entity, opts)
        end
    end
end

local function RemoveTargetEntity(entities, labels)
    if type(entities) ~= 'table' then entities = {entities} end

    for _, entity in ipairs(entities) do
        if NetworkGetEntityIsNetworked(entity) then
            local netId = NetworkGetNetworkIdFromEntity(entity)
            API.removeEntity(netId, labels)
        else
            API.removeLocalEntity(entity, labels)
        end
    end
end

local function AddTargetModel(models, options)
    API.addModel(models, convertQtargetOptions(options.options or {}))
end

local function RemoveTargetModel(models, labels)
    API.removeModel(models, labels)
end

-- Entity Type functions
local function Ped(options)
    API.addGlobalPed(convertQtargetOptions(options.options or {}))
end

local function Vehicle(options)
    API.addGlobalVehicle(convertQtargetOptions(options.options or {}))
end

local function Object(options)
    API.addGlobalObject(convertQtargetOptions(options.options or {}))
end

local function Player(options)
    API.addGlobalPlayer(convertQtargetOptions(options.options or {}))
end

-- Register qtarget exports
exports('AddBoxZone', AddBoxZone)
exports('AddCircleZone', AddCircleZone)
exports('AddPolyZone', AddPolyZone)
exports('RemoveZone', RemoveZone)
exports('AddTargetEntity', AddTargetEntity)
exports('RemoveTargetEntity', RemoveTargetEntity)
exports('AddTargetModel', AddTargetModel)
exports('RemoveTargetModel', RemoveTargetModel)
exports('Ped', Ped)
exports('Vehicle', Vehicle)
exports('Object', Object)
exports('Player', Player)
exports('RemovePed', API.removeGlobalPed)
exports('RemoveVehicle', API.removeGlobalVehicle)
exports('RemoveObject', API.removeGlobalObject)
exports('RemovePlayer', API.removeGlobalPlayer)

print('^5[Immersive Target]^0 ox_target/qtarget compatibility loaded')
