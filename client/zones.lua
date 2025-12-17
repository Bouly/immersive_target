--[[
    Zone Management
    Gestion des zones d'interaction (box, sphere, poly)
]]

Zones = {
    list = {},          -- Toutes les zones {id = zoneData}
    nextId = 1,         -- Prochain ID auto-increment
}

--[[
    Zone Structure:
    {
        id = number,
        type = 'box' | 'sphere' | 'poly',
        coords = vector3,
        size = vector3 (box) | nil,
        radius = number (sphere) | nil,
        points = table (poly) | nil,
        thickness = number (poly) | nil,
        rotation = number,
        options = {OxTargetOption, ...},
        debug = boolean,
        drawSprite = boolean,
        resource = string,
        name = string (optional)
    }
]]

-- Generer un ID unique
local function generateId(name)
    if name and type(name) == 'string' then
        return name
    end
    local id = Zones.nextId
    Zones.nextId = Zones.nextId + 1
    return id
end

-- Verifier si un point est dans une box zone
local function isPointInBox(point, zone)
    local coords = zone.coords
    local size = zone.size
    local rotation = math.rad(zone.rotation or 0)

    -- Transformer le point en coordonnees locales de la box
    local dx = point.x - coords.x
    local dy = point.y - coords.y
    local dz = point.z - coords.z

    -- Rotation inverse
    local cosR = math.cos(-rotation)
    local sinR = math.sin(-rotation)
    local localX = dx * cosR - dy * sinR
    local localY = dx * sinR + dy * cosR

    -- Verifier si dans la box
    local halfX = size.x / 2
    local halfY = size.y / 2
    local halfZ = size.z / 2

    return math.abs(localX) <= halfX and
           math.abs(localY) <= halfY and
           math.abs(dz) <= halfZ
end

-- Verifier si un point est dans une sphere zone
local function isPointInSphere(point, zone)
    local distance = #(point - zone.coords)
    return distance <= zone.radius
end

-- Verifier si un point est dans une poly zone (2D + hauteur)
local function isPointInPoly(point, zone)
    local points = zone.points
    local thickness = zone.thickness or 4.0

    -- Verifier la hauteur d'abord
    local minZ = points[1].z - thickness / 2
    local maxZ = points[1].z + thickness / 2
    if point.z < minZ or point.z > maxZ then
        return false
    end

    -- Ray casting algorithm pour poly 2D
    local inside = false
    local j = #points
    for i = 1, #points do
        local pi = points[i]
        local pj = points[j]

        if ((pi.y > point.y) ~= (pj.y > point.y)) and
           (point.x < (pj.x - pi.x) * (point.y - pi.y) / (pj.y - pi.y) + pi.x) then
            inside = not inside
        end
        j = i
    end

    return inside
end

-- Verifier si un point est dans une zone
function Zones.isPointInZone(point, zone)
    if zone.type == 'box' then
        return isPointInBox(point, zone)
    elseif zone.type == 'sphere' then
        return isPointInSphere(point, zone)
    elseif zone.type == 'poly' then
        return isPointInPoly(point, zone)
    end
    return false
end

-- Trouver toutes les zones contenant un point
function Zones.getZonesAtPoint(point)
    local result = {}
    for id, zone in pairs(Zones.list) do
        if Zones.isPointInZone(point, zone) then
            table.insert(result, zone)
        end
    end
    return result
end

-- Trouver la zone la plus proche d'un point
function Zones.getClosestZone(point, maxDist)
    local closest = nil
    local closestDist = maxDist or Config.maxDistance

    for id, zone in pairs(Zones.list) do
        local dist = #(point - zone.coords)
        if dist < closestDist and Zones.isPointInZone(point, zone) then
            closestDist = dist
            closest = zone
        end
    end

    return closest, closestDist
end

-- Ajouter une Box Zone
function Zones.addBox(data)
    local id = generateId(data.name)

    local zone = {
        id = id,
        type = 'box',
        coords = data.coords,
        size = data.size or vector3(1, 1, 1),
        rotation = data.rotation or 0,
        options = data.options or {},
        debug = data.debug or false,
        drawSprite = data.drawSprite or false,
        resource = data.resource or GetInvokingResource() or 'immersive_target',
        name = data.name
    }

    Zones.list[id] = zone
    return id
end

-- Ajouter une Sphere Zone
function Zones.addSphere(data)
    local id = generateId(data.name)

    local zone = {
        id = id,
        type = 'sphere',
        coords = data.coords,
        radius = data.radius or 1.0,
        options = data.options or {},
        debug = data.debug or false,
        drawSprite = data.drawSprite or false,
        resource = data.resource or GetInvokingResource() or 'immersive_target',
        name = data.name
    }

    Zones.list[id] = zone
    return id
end

-- Ajouter une Poly Zone
function Zones.addPoly(data)
    local id = generateId(data.name)

    -- Calculer le centre du poly
    local sumX, sumY, sumZ = 0, 0, 0
    for _, point in ipairs(data.points) do
        sumX = sumX + point.x
        sumY = sumY + point.y
        sumZ = sumZ + (point.z or 0)
    end
    local center = vector3(sumX / #data.points, sumY / #data.points, sumZ / #data.points)

    local zone = {
        id = id,
        type = 'poly',
        coords = center,
        points = data.points,
        thickness = data.thickness or 4.0,
        options = data.options or {},
        debug = data.debug or false,
        drawSprite = data.drawSprite or false,
        resource = data.resource or GetInvokingResource() or 'immersive_target',
        name = data.name
    }

    Zones.list[id] = zone
    return id
end

-- Verifier si une zone existe
function Zones.exists(id)
    return Zones.list[id] ~= nil
end

-- Supprimer une zone
function Zones.remove(id, suppressWarning)
    if Zones.list[id] then
        Zones.list[id] = nil
        return true
    elseif not suppressWarning then
        print('^3[Immersive Target]^0 Zone not found: ' .. tostring(id))
    end
    return false
end

-- Supprimer toutes les zones d'une resource
function Zones.removeByResource(resource)
    local removed = 0
    for id, zone in pairs(Zones.list) do
        if zone.resource == resource then
            Zones.list[id] = nil
            removed = removed + 1
        end
    end
    return removed
end

-- Debug: Dessiner les zones
function Zones.drawDebug()
    for id, zone in pairs(Zones.list) do
        if zone.debug or Config.debug then
            if zone.type == 'box' then
                -- DrawMarker pour la box
                DrawMarker(
                    43, -- Box marker
                    zone.coords.x, zone.coords.y, zone.coords.z,
                    0, 0, 0,
                    0, 0, zone.rotation or 0,
                    zone.size.x, zone.size.y, zone.size.z,
                    0, 255, 0, 50,
                    false, false, 2, false, nil, nil, false
                )
            elseif zone.type == 'sphere' then
                DrawMarker(
                    28, -- Sphere marker
                    zone.coords.x, zone.coords.y, zone.coords.z,
                    0, 0, 0,
                    0, 0, 0,
                    zone.radius * 2, zone.radius * 2, zone.radius * 2,
                    0, 255, 0, 50,
                    false, false, 2, false, nil, nil, false
                )
            elseif zone.type == 'poly' then
                -- Dessiner les lignes du poly
                for i = 1, #zone.points do
                    local p1 = zone.points[i]
                    local p2 = zone.points[i % #zone.points + 1]
                    DrawLine(p1.x, p1.y, p1.z, p2.x, p2.y, p2.z, 0, 255, 0, 200)
                end
            end
        end
    end
end
