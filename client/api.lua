--[[
    Public API
    Exports compatibles avec ox_target
]]

local api = {}

----------------------------------------
-- Zone API
----------------------------------------

function api.addBoxZone(data)
    return Zones.addBox(data)
end

function api.addSphereZone(data)
    return Zones.addSphere(data)
end

function api.addPolyZone(data)
    return Zones.addPoly(data)
end

function api.removeZone(id, suppressWarning)
    return Zones.remove(id, suppressWarning)
end

function api.zoneExists(id)
    return Zones.exists(id)
end

----------------------------------------
-- Global Entity Type API
----------------------------------------

function api.addGlobalPed(options)
    Entities.addGlobalPed(options)
end

function api.removeGlobalPed(names)
    Entities.removeGlobalPed(names)
end

function api.addGlobalVehicle(options)
    Entities.addGlobalVehicle(options)
end

function api.removeGlobalVehicle(names)
    Entities.removeGlobalVehicle(names)
end

function api.addGlobalObject(options)
    Entities.addGlobalObject(options)
end

function api.removeGlobalObject(names)
    Entities.removeGlobalObject(names)
end

function api.addGlobalPlayer(options)
    Entities.addGlobalPlayer(options)
end

function api.removeGlobalPlayer(names)
    Entities.removeGlobalPlayer(names)
end

----------------------------------------
-- Model API
----------------------------------------

function api.addModel(models, options)
    Entities.addModel(models, options)
end

function api.removeModel(models, names)
    Entities.removeModel(models, names)
end

----------------------------------------
-- Entity API
----------------------------------------

function api.addEntity(netIds, options)
    Entities.addEntity(netIds, options)
end

function api.removeEntity(netIds, names)
    Entities.removeEntity(netIds, names)
end

function api.addLocalEntity(handles, options)
    Entities.addLocalEntity(handles, options)
end

function api.removeLocalEntity(handles, names)
    Entities.removeLocalEntity(handles, names)
end

----------------------------------------
-- Global Options API
----------------------------------------

function api.addGlobalOption(options)
    Entities.addGlobalOption(options)
end

function api.removeGlobalOption(names)
    Entities.removeGlobalOption(names)
end

----------------------------------------
-- State API
----------------------------------------

function api.disableTargeting(value)
    State.setDisabled(value)
end

function api.isActive()
    return State.isActive()
end

function api.isDisabled()
    return State.isDisabled()
end

----------------------------------------
-- Utility API
----------------------------------------

function api.getTargetOptions(entity, entityType, model)
    return Entities.getOptionsForEntity(entity)
end

----------------------------------------
-- Menu API (ox_target compatible)
----------------------------------------

function api.openMenu(options, data)
    if NUI then
        NUI.openMenu(options, data)
    end
end

function api.closeMenu()
    if NUI then
        NUI.closeMenu()
    end
end

function api.isMenuOpen()
    return NUI and NUI.visible or false
end

----------------------------------------
-- Raycast API (ox_target compatible)
----------------------------------------

function api.raycast(flag, maxDistance)
    maxDistance = maxDistance or Config.maxDistance
    flag = flag or 511
    return Utils.raycastFromCamera(maxDistance, flag)
end

function api.getCurrentTarget()
    return State.getTarget()
end

----------------------------------------
-- Register Exports
----------------------------------------

for name, fn in pairs(api) do
    exports(name, fn)
end

-- Retourner l'API pour usage interne
API = api
