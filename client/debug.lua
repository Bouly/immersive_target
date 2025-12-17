--[[
    Debug & Dev Mode
    Commandes de debug et mode developpeur complet pour configurer les points

    Controles Dev Mode:
    - E = Selectionner entite/prop
    - R = Placer point monde fixe
    - X = Cycler entre les portes du vehicule
    - G = Toggle appliquer a tous les modeles identiques (mode entity)
    - B = Toggle affichage des bones
    - TAB = Changer axe (X/Y/Z)
    - Molette = Ajuster offset
    - CTRL + Molette = Changer precision du step
    - ENTER = Sauvegarder
    - BACKSPACE/DELETE = Annuler selection
]]

-- Bones des doigts pour debug visuel
local fingerBoneIDs = {
    [3] = { -- Bras gauche
        {26610, 4089, 4090},   -- Pouce
        {26611, 4169, 4170},   -- Index
        {26612, 4185, 4186},   -- Majeur
        {26613, 4137, 4138},   -- Annulaire
        {26614, 4153, 4154},   -- Auriculaire
    },
    [4] = { -- Bras droit
        {58866, 64016, 64017}, -- Pouce
        {58867, 64096, 64097}, -- Index
        {58868, 64112, 64113}, -- Majeur
        {58869, 64064, 64065}, -- Annulaire
        {58870, 64080, 64081}, -- Auriculaire
    }
}

local handBones = {
    [3] = 18905, -- SKEL_L_Hand
    [4] = 57005, -- SKEL_R_Hand
}

-- Bones vehicules pour debug
local vehicleBones = {
    "chassis", "bonnet", "boot", "exhaust", "engine",
    "handle_dside_f", "handle_pside_f", "handle_dside_r", "handle_pside_r",
    "door_dside_f", "door_pside_f", "door_dside_r", "door_pside_r",
    "wheel_lf", "wheel_rf", "wheel_lr", "wheel_rr",
    "headlight_l", "headlight_r", "taillight_l", "taillight_r",
    "window_lf", "window_rf", "window_lr", "window_rr",
    "windscreen", "windscreen_r",
    "bumper_f", "bumper_r",
    "wing_lf", "wing_rf", "wing_lr", "wing_rr",
    "seat_dside_f", "seat_pside_f", "seat_dside_r", "seat_pside_r",
    "overheat", "petrolcap", "petroltank",
}

-- Variables debug
local showAllBones = false
local showFingers = false

-- Points custom charges
local customInteractionPoints = {}

----------------------------------------
-- Dev Mode State
----------------------------------------

DevMode = {
    enabled = false,
    mode = "vehicleDoor", -- vehicleDoor, entity, world
    selectedEntity = nil,
    selectedBone = nil,
    selectedVehicle = nil,
    selectedDoor = nil,
    vehicleModel = nil,
    worldPos = nil,
    offset = vector3(0, 0, 0),
    step = 0.05,
    axis = 'y',
    showBones = false,
    applyToAllModels = true,
}

-- Pour cycler les portes
local currentDoorCycleIndex = 0
local lastCycledVehicle = nil

-- Cache raycast pour le mode dev
local raycastCache = {
    entity = nil,
    hitPos = nil,
    surfaceNormal = nil,
}

----------------------------------------
-- Commandes Debug
----------------------------------------

RegisterCommand("target_debug", function()
    Config.debug = not Config.debug
    print("^3[Immersive Target]^0 Debug: " .. (Config.debug and "ON" or "OFF"))
end, false)

RegisterCommand("target_bones", function()
    showAllBones = not showAllBones
    print("^3[Immersive Target]^0 Show Bones: " .. (showAllBones and "ON" or "OFF"))
end, false)

RegisterCommand("target_fingers", function()
    showFingers = not showFingers
    print("^3[Immersive Target]^0 Show Fingers: " .. (showFingers and "ON" or "OFF"))
end, false)

RegisterCommand("target_distance", function(source, args)
    local dist = tonumber(args[1])
    if dist then
        Config.maxDistance = dist
        print("^3[Immersive Target]^0 Max Distance: " .. dist)
    else
        print("Usage: /target_distance [distance]")
        print("Actuel: " .. Config.maxDistance)
    end
end, false)

RegisterCommand("target_info", function()
    print("^2=== Immersive Target Config ===^0")
    print("Debug: " .. (Config.debug and "ON" or "OFF"))
    print("Max Distance: " .. Config.maxDistance)
    print("Max Angle: " .. Config.maxAngle)
    print("IK Smooth Speed: " .. Config.ik.smoothSpeed)
    print("Wall Offset: " .. Config.ik.wallOffset)
    print("Outline: " .. (Config.outline.enabled and "ON" or "OFF"))
    print("Sounds: " .. (Config.sounds.enabled and "ON" or "OFF"))
    print("Defaults: " .. (Config.enableDefaults and "ON" or "OFF"))
    print("Custom Points: " .. #customInteractionPoints)
    print("^2================================^0")
end, false)

RegisterCommand("target_toggle", function()
    if State.isDisabled() then
        State.setDisabled(false)
        print("^2[Immersive Target]^0 Enabled")
    else
        State.setDisabled(true)
        print("^1[Immersive Target]^0 Disabled")
    end
end, false)

----------------------------------------
-- Thread Affichage Bones Vehicule
----------------------------------------

CreateThread(function()
    while true do
        if showAllBones then
            local ped = PlayerPedId()
            local playerCoords = GetEntityCoords(ped)
            local vehicle = GetClosestVehicle(playerCoords.x, playerCoords.y, playerCoords.z, 5.0, 0, 71)

            if vehicle ~= 0 then
                for _, boneName in ipairs(vehicleBones) do
                    local boneIndex = GetEntityBoneIndexByName(vehicle, boneName)
                    if boneIndex ~= -1 then
                        local bonePos = GetWorldPositionOfEntityBone(vehicle, boneIndex)
                        local dist = #(playerCoords - bonePos)

                        local r, g, b = 255, 255, 255
                        if dist < 1.0 then
                            r, g, b = 0, 255, 0
                        elseif dist < 2.0 then
                            r, g, b = 255, 255, 0
                        else
                            r, g, b = 255, 100, 100
                        end

                        DrawMarker(28, bonePos.x, bonePos.y, bonePos.z, 0,0,0, 0,0,0, 0.03,0.03,0.03, r,g,b,200, false, false, 2, false)

                        local onScreen, screenX, screenY = World3dToScreen2d(bonePos.x, bonePos.y, bonePos.z)
                        if onScreen then
                            SetTextScale(0.0, 0.25)
                            SetTextFont(4)
                            SetTextColour(r, g, b, 255)
                            SetTextDropshadow(0, 0, 0, 0, 255)
                            SetTextOutline()
                            SetTextCentre(true)
                            BeginTextCommandDisplayText("STRING")
                            AddTextComponentSubstringPlayerName(boneName)
                            EndTextCommandDisplayText(screenX, screenY)
                        end
                    end
                end
            end
            Wait(0)
        else
            Wait(500)
        end
    end
end)

----------------------------------------
-- Thread Affichage Doigts
----------------------------------------

CreateThread(function()
    while true do
        if showFingers or Config.debug then
            local ped = PlayerPedId()
            local fingerColors = {
                {255, 0, 0},     -- Pouce = Rouge
                {0, 255, 0},     -- Index = Vert
                {0, 0, 255},     -- Majeur = Bleu
                {255, 255, 0},   -- Annulaire = Jaune
                {255, 0, 255},   -- Auriculaire = Magenta
            }

            -- Afficher pour les deux bras
            for armIndex = 3, 4 do
                local fingerIds = fingerBoneIDs[armIndex]
                if fingerIds then
                    for fingerIdx, phalanges in ipairs(fingerIds) do
                        local color = fingerColors[fingerIdx] or {255, 255, 255}
                        for phalIdx, boneId in ipairs(phalanges) do
                            local fingerPos = GetPedBoneCoords(ped, boneId, 0.0, 0.0, 0.0)
                            local size = 0.012 - (phalIdx * 0.002)
                            DrawMarker(28, fingerPos.x, fingerPos.y, fingerPos.z, 0,0,0, 0,0,0, size, size, size, color[1], color[2], color[3], 200, false, false, 2, false)
                        end
                    end
                end

                -- Main (cyan pour droite, orange pour gauche)
                local handBone = handBones[armIndex]
                if handBone then
                    local handPos = GetPedBoneCoords(ped, handBone, 0.0, 0.0, 0.0)
                    local hr, hg, hb = 0, 255, 255
                    if armIndex == 3 then hr, hg, hb = 255, 165, 0 end
                    DrawMarker(28, handPos.x, handPos.y, handPos.z, 0,0,0, 0,0,0, 0.03,0.03,0.03, hr,hg,hb,200, false, false, 2, false)
                end
            end
            Wait(0)
        else
            Wait(500)
        end
    end
end)

----------------------------------------
-- Helpers Mode Dev
----------------------------------------

-- Obtenir le nom du type d'entite
local function GetEntityTypeName(entity)
    local entityType = GetEntityType(entity)
    if entityType == 1 then return "Ped"
    elseif entityType == 2 then return "Vehicle"
    elseif entityType == 3 then return "Object"
    else return "Unknown" end
end

-- Obtenir le nom du modele
local function GetEntityModelName(entity)
    local model = GetEntityModel(entity)
    return tostring(model)
end

-- Obtenir tous les bones d'une entite
local function GetEntityBones(entity)
    local entityType = GetEntityType(entity)
    local bones = {}

    if entityType == 2 then -- Vehicule
        for _, boneName in ipairs(vehicleBones) do
            local boneIndex = GetEntityBoneIndexByName(entity, boneName)
            if boneIndex ~= -1 then
                table.insert(bones, {name = boneName, index = boneIndex})
            end
        end
    else
        -- Pour les objets, on utilise les bones standards
        local objectBones = {"root", "chassis", "bodyshell"}
        for _, boneName in ipairs(objectBones) do
            local boneIndex = GetEntityBoneIndexByName(entity, boneName)
            if boneIndex ~= -1 then
                table.insert(bones, {name = boneName, index = boneIndex})
            end
        end
        -- Ajouter le bone 0 par defaut
        if #bones == 0 then
            table.insert(bones, {name = "root", index = 0})
        end
    end

    return bones
end

-- Trouver le bone le plus proche du point de hit
local function GetClosestBone(entity, hitPos, bones)
    local closestBone = bones[1]
    local closestDist = 999

    for _, bone in ipairs(bones) do
        local bonePos = GetWorldPositionOfEntityBone(entity, bone.index)
        local dist = #(hitPos - bonePos)
        if dist < closestDist then
            closestDist = dist
            closestBone = bone
        end
    end

    return closestBone
end

-- Configuration des portes
local doorConfigs = {
    {bone = "handle_dside_f", boneName = "handle_dside_f", name = "Conducteur", doorIndex = 0, action = "toggleDoor"},
    {bone = "handle_pside_f", boneName = "handle_pside_f", name = "Passager", doorIndex = 1, action = "toggleDoor"},
    {bone = "handle_dside_r", boneName = "handle_dside_r", name = "Arriere G", doorIndex = 2, action = "toggleDoor"},
    {bone = "handle_pside_r", boneName = "handle_pside_r", name = "Arriere D", doorIndex = 3, action = "toggleDoor"},
    {bone = "bonnet", boneName = "bonnet", name = "Capot", doorIndex = 4, isHood = true, action = "toggleDoor"},
    {bone = "boot", boneName = "boot", name = "Coffre", doorIndex = 5, isTrunk = true, action = "toggleDoor"},
}

-- Obtenir toutes les portes d'un vehicule
local function GetAllVehicleDoors(vehicle)
    local validDoors = {}
    for _, door in ipairs(doorConfigs) do
        local boneIndex = GetEntityBoneIndexByName(vehicle, door.bone)
        if boneIndex ~= -1 then
            table.insert(validDoors, {
                boneName = door.boneName,
                doorIndex = door.doorIndex,
                name = door.name,
                isHood = door.isHood,
                isTrunk = door.isTrunk,
                action = door.action or "toggleDoor",
                currentOffset = door.offset or { x = 0, y = 0, z = 0 }
            })
        end
    end
    return validDoors
end

-- Cycler vers la porte suivante
local function CycleToNextDoor(vehicle)
    local allDoors = GetAllVehicleDoors(vehicle)

    if #allDoors == 0 then
        return nil
    end

    -- Reset si on change de vehicule
    if lastCycledVehicle ~= vehicle then
        currentDoorCycleIndex = 0
        lastCycledVehicle = vehicle
    end

    -- Passer a la porte suivante
    currentDoorCycleIndex = currentDoorCycleIndex + 1
    if currentDoorCycleIndex > #allDoors then
        currentDoorCycleIndex = 1
    end

    return allDoors[currentDoorCycleIndex], currentDoorCycleIndex, #allDoors
end

-- Trouver la porte la plus proche du raycast
local function FindClosestDoor(vehicle, hitPos)
    local closestDoor = nil
    local closestDist = 999

    for _, door in ipairs(doorConfigs) do
        local boneIndex = GetEntityBoneIndexByName(vehicle, door.bone)
        if boneIndex ~= -1 then
            local bonePos = GetWorldPositionOfEntityBone(vehicle, boneIndex)
            local dist = #(hitPos - bonePos)
            if dist < closestDist then
                closestDist = dist
                closestDoor = {
                    boneName = door.boneName,
                    doorIndex = door.doorIndex,
                    name = door.name,
                    isHood = door.isHood,
                    isTrunk = door.isTrunk,
                    action = door.action,
                    bonePos = bonePos
                }
            end
        end
    end

    return closestDoor
end

-- Reset la selection dev mode
local function ResetDevModeSelection()
    DevMode.selectedEntity = nil
    DevMode.selectedBone = nil
    DevMode.worldPos = nil
    DevMode.selectedVehicle = nil
    DevMode.selectedDoor = nil
    DevMode.vehicleModel = nil
    DevMode.offset = vector3(0, 0, 0)
    DevMode.showBones = false
end

----------------------------------------
-- Thread Raycast pour Mode Dev
----------------------------------------

CreateThread(function()
    while true do
        if DevMode.enabled then
            local ped = PlayerPedId()
            local camCoords = GetGameplayCamCoord()
            local camRot = GetGameplayCamRot(2)

            local forwardX = -math.sin(math.rad(camRot.z)) * math.cos(math.rad(camRot.x))
            local forwardY = math.cos(math.rad(camRot.z)) * math.cos(math.rad(camRot.x))
            local forwardZ = math.sin(math.rad(camRot.x))

            local endCoords = vector3(
                camCoords.x + forwardX * 50.0,
                camCoords.y + forwardY * 50.0,
                camCoords.z + forwardZ * 50.0
            )

            local ray = StartShapeTestRay(camCoords.x, camCoords.y, camCoords.z, endCoords.x, endCoords.y, endCoords.z, 31, ped, 0)
            local retval, hit, hitCoords, surfaceNormal, entityHit = GetShapeTestResult(ray)

            while retval == 1 do
                Wait(0)
                retval, hit, hitCoords, surfaceNormal, entityHit = GetShapeTestResult(ray)
            end

            if hit == 1 then
                if entityHit and entityHit ~= 0 and DoesEntityExist(entityHit) then
                    raycastCache.entity = entityHit
                else
                    raycastCache.entity = nil
                end
                raycastCache.hitPos = hitCoords
                raycastCache.surfaceNormal = surfaceNormal
            else
                raycastCache.entity = nil
                raycastCache.hitPos = nil
                raycastCache.surfaceNormal = nil
            end

            Wait(0)
        else
            raycastCache.entity = nil
            raycastCache.hitPos = nil
            Wait(500)
        end
    end
end)

----------------------------------------
-- Draw Dev Mode UI
----------------------------------------

local function DrawDevModeUI()
    if not DevMode.enabled then return end

    local ped = PlayerPedId()
    local playerPos = GetEntityCoords(ped)

    -- Crosshair au centre de l'ecran
    DrawRect(0.5, 0.5, 0.002, 0.003, 255, 255, 255, 200)
    DrawRect(0.5, 0.5, 0.003, 0.002, 255, 255, 255, 200)

    -- Helper pour dessiner du texte 2D
    local y = 0.02
    local function DrawText2D(text, x, yPos)
        SetTextFont(4)
        SetTextScale(0.0, 0.35)
        SetTextColour(255, 255, 255, 255)
        SetTextDropshadow(0, 0, 0, 0, 255)
        SetTextOutline()
        BeginTextCommandDisplayText("STRING")
        AddTextComponentSubstringPlayerName(text)
        EndTextCommandDisplayText(x, yPos)
    end

    -- Panel d'infos en haut a gauche
    DrawText2D("~y~[DEV MODE]~w~ Immersive Target", 0.01, y); y = y + 0.025
    DrawText2D("~b~E~w~ = Select Prop | ~b~R~w~ = Point Monde | ~c~X~w~ = Porte Vehicule", 0.01, y); y = y + 0.025
    DrawText2D("~b~TAB~w~ = Axe | ~b~Molette~w~ = Offset | ~b~ENTER~w~ = Save | ~b~CTRL+Molette~w~ = Step", 0.01, y); y = y + 0.03

    -- Info sur ce qu'on regarde
    local hitPos = raycastCache.hitPos
    local entity = raycastCache.entity

    if hitPos then
        DrawText2D("~b~Position:~w~ " .. string.format("%.2f, %.2f, %.2f", hitPos.x, hitPos.y, hitPos.z), 0.01, y); y = y + 0.025

        -- Marker sur le point vise
        DrawMarker(28, hitPos.x, hitPos.y, hitPos.z, 0,0,0, 0,0,0, 0.05, 0.05, 0.05, 0, 150, 255, 200, false, false, 2, false)
    else
        DrawText2D("~r~Aucune surface detectee~w~", 0.01, y); y = y + 0.025
    end

    -- Info sur la selection actuelle
    local hasSelection = (DevMode.mode == "entity" and DevMode.selectedEntity and DoesEntityExist(DevMode.selectedEntity)) or
                         (DevMode.mode == "world" and DevMode.worldPos) or
                         (DevMode.mode == "vehicleDoor" and DevMode.selectedVehicle and DoesEntityExist(DevMode.selectedVehicle) and DevMode.selectedDoor)

    if hasSelection then
        y = y + 0.01
        if DevMode.mode == "entity" then
            DrawText2D("~g~Mode:~w~ Attache a Prop", 0.01, y); y = y + 0.025
            DrawText2D("~g~Appliquer a:~w~ " .. (DevMode.applyToAllModels and "~y~TOUS les props identiques" or "~o~CE prop uniquement") .. " ~w~(G)", 0.01, y); y = y + 0.025

            if DevMode.selectedBone then
                DrawText2D("~g~Bone:~w~ " .. DevMode.selectedBone.name, 0.01, y); y = y + 0.025
            end
        elseif DevMode.mode == "vehicleDoor" then
            DrawText2D("~c~Mode:~w~ Porte Vehicule (Override) | ~y~X = Changer porte~w~", 0.01, y); y = y + 0.025
            DrawText2D("~c~Vehicule:~w~ " .. tostring(DevMode.vehicleModel), 0.01, y); y = y + 0.025
            local totalDoors = #GetAllVehicleDoors(DevMode.selectedVehicle)
            DrawText2D("~c~Porte:~w~ " .. DevMode.selectedDoor.name .. " ~y~(" .. currentDoorCycleIndex .. "/" .. totalDoors .. ")~w~ - " .. DevMode.selectedDoor.boneName, 0.01, y); y = y + 0.025
        else
            DrawText2D("~g~Mode:~w~ Position Monde Fixe", 0.01, y); y = y + 0.025
            DrawText2D("~g~Position:~w~ " .. string.format("%.2f, %.2f, %.2f", DevMode.worldPos.x, DevMode.worldPos.y, DevMode.worldPos.z), 0.01, y); y = y + 0.025
        end

        DrawText2D("~g~Offset:~w~ X=" .. string.format("%.2f", DevMode.offset.x) ..
                   " Y=" .. string.format("%.2f", DevMode.offset.y) ..
                   " Z=" .. string.format("%.2f", DevMode.offset.z), 0.01, y); y = y + 0.025
        DrawText2D("~g~Axe:~w~ " .. string.upper(DevMode.axis) .. " | ~g~Step:~w~ " .. DevMode.step, 0.01, y)

        -- Calculer la position finale du point
        local pointPos

        if DevMode.mode == "entity" then
            local boneIndex = DevMode.selectedBone and DevMode.selectedBone.index or 0
            local bonePos = GetWorldPositionOfEntityBone(DevMode.selectedEntity, boneIndex)

            local entityHeading = GetEntityHeading(DevMode.selectedEntity)
            local headingRad = math.rad(entityHeading)
            local worldOffsetX = DevMode.offset.x * math.cos(headingRad) - DevMode.offset.y * math.sin(headingRad)
            local worldOffsetY = DevMode.offset.x * math.sin(headingRad) + DevMode.offset.y * math.cos(headingRad)

            pointPos = vector3(
                bonePos.x + worldOffsetX,
                bonePos.y + worldOffsetY,
                bonePos.z + DevMode.offset.z
            )

            -- Marker sur le bone (bleu)
            DrawMarker(28, bonePos.x, bonePos.y, bonePos.z, 0,0,0, 0,0,0, 0.05, 0.05, 0.05, 0, 100, 255, 200, false, false, 2, false)

            -- Ligne du bone au point
            DrawLine(bonePos.x, bonePos.y, bonePos.z, pointPos.x, pointPos.y, pointPos.z, 0, 255, 0, 255)

            -- Highlight
            SetEntityDrawOutline(DevMode.selectedEntity, true)
            SetEntityDrawOutlineColor(0, 255, 0, 255)
            SetEntityDrawOutlineShader(1)

        elseif DevMode.mode == "vehicleDoor" then
            local boneIndex = GetEntityBoneIndexByName(DevMode.selectedVehicle, DevMode.selectedDoor.boneName)
            local bonePos = GetWorldPositionOfEntityBone(DevMode.selectedVehicle, boneIndex)

            local vehHeading = GetEntityHeading(DevMode.selectedVehicle)
            local headingRad = math.rad(vehHeading)
            local worldOffsetX = DevMode.offset.x * math.cos(headingRad) - DevMode.offset.y * math.sin(headingRad)
            local worldOffsetY = DevMode.offset.x * math.sin(headingRad) + DevMode.offset.y * math.cos(headingRad)

            pointPos = vector3(
                bonePos.x + worldOffsetX,
                bonePos.y + worldOffsetY,
                bonePos.z + DevMode.offset.z
            )

            -- Marker sur le bone (cyan)
            DrawMarker(28, bonePos.x, bonePos.y, bonePos.z, 0,0,0, 0,0,0, 0.05, 0.05, 0.05, 0, 200, 255, 200, false, false, 2, false)

            -- Ligne du bone au point
            DrawLine(bonePos.x, bonePos.y, bonePos.z, pointPos.x, pointPos.y, pointPos.z, 0, 255, 255, 255)

            -- Highlight vehicule
            SetEntityDrawOutline(DevMode.selectedVehicle, true)
            SetEntityDrawOutlineColor(0, 200, 255, 255)
            SetEntityDrawOutlineShader(1)

        else -- world
            pointPos = vector3(
                DevMode.worldPos.x + DevMode.offset.x,
                DevMode.worldPos.y + DevMode.offset.y,
                DevMode.worldPos.z + DevMode.offset.z
            )

            -- Ligne de la position de base au point
            DrawLine(DevMode.worldPos.x, DevMode.worldPos.y, DevMode.worldPos.z, pointPos.x, pointPos.y, pointPos.z, 255, 255, 0, 255)
        end

        -- Marker sur le point d'interaction (vert)
        DrawMarker(28, pointPos.x, pointPos.y, pointPos.z, 0,0,0, 0,0,0, 0.08, 0.08, 0.08, 0, 255, 0, 255, false, false, 2, false)

        -- Test IK en temps reel
        if #(playerPos - pointPos) < 2.0 then
            local armToUse = IK and IK.getBestArm and IK.getBestArm(ped, pointPos) or 4
            SetIkTarget(ped, armToUse, 0, 0, pointPos.x, pointPos.y, pointPos.z, 0, 300, 300)
        end
    end

    -- Afficher tous les bones de l'entite selectionnee si active
    if DevMode.showBones and DevMode.selectedEntity and DoesEntityExist(DevMode.selectedEntity) then
        local bones = GetEntityBones(DevMode.selectedEntity)
        for _, bone in ipairs(bones) do
            local bonePos = GetWorldPositionOfEntityBone(DevMode.selectedEntity, bone.index)

            local r, g, b = 255, 255, 0
            if DevMode.selectedBone and DevMode.selectedBone.name == bone.name then
                r, g, b = 0, 255, 0
            end

            DrawMarker(28, bonePos.x, bonePos.y, bonePos.z, 0,0,0, 0,0,0, 0.03, 0.03, 0.03, r, g, b, 200, false, false, 2, false)

            local onScreen, screenX, screenY = World3dToScreen2d(bonePos.x, bonePos.y, bonePos.z)
            if onScreen then
                SetTextScale(0.0, 0.2)
                SetTextFont(4)
                SetTextColour(r, g, b, 255)
                SetTextDropshadow(0, 0, 0, 0, 255)
                SetTextOutline()
                SetTextCentre(true)
                BeginTextCommandDisplayText("STRING")
                AddTextComponentSubstringPlayerName(bone.name)
                EndTextCommandDisplayText(screenX, screenY)
            end
        end
    end

    -- Afficher les points custom deja configures
    for _, point in ipairs(customInteractionPoints) do
        local pointPos = nil

        if point.type == "world" then
            -- Point monde fixe
            if point.position then
                pointPos = vector3(
                    point.position.x + (point.offset and point.offset.x or 0),
                    point.position.y + (point.offset and point.offset.y or 0),
                    point.position.z + (point.offset and point.offset.z or 0)
                )
            end
        else
            -- Point attache a un prop
            local object = GetClosestObjectOfType(playerPos.x, playerPos.y, playerPos.z, 20.0, point.model, false, false, false)
            if object ~= 0 then
                local boneIndex = GetEntityBoneIndexByName(object, point.bone or "root")
                if boneIndex == -1 then boneIndex = 0 end

                local bonePos = GetWorldPositionOfEntityBone(object, boneIndex)
                local entityHeading = GetEntityHeading(object)
                local headingRad = math.rad(entityHeading)

                local offset = point.offset or {x = 0, y = 0, z = 0}
                local worldOffsetX = offset.x * math.cos(headingRad) - offset.y * math.sin(headingRad)
                local worldOffsetY = offset.x * math.sin(headingRad) + offset.y * math.cos(headingRad)

                pointPos = vector3(
                    bonePos.x + worldOffsetX,
                    bonePos.y + worldOffsetY,
                    bonePos.z + (offset.z or 0)
                )
            end
        end

        if pointPos then
            -- Marker violet pour les points existants
            DrawMarker(28, pointPos.x, pointPos.y, pointPos.z, 0,0,0, 0,0,0, 0.06, 0.06, 0.06, 150, 0, 255, 150, false, false, 2, false)
        end
    end

    -- Afficher les portes du vehicule le plus proche
    local nearestVehicle = GetClosestVehicle(playerPos.x, playerPos.y, playerPos.z, 10.0, 0, 71)
    if nearestVehicle and nearestVehicle ~= 0 and DoesEntityExist(nearestVehicle) then
        local vehHeading = GetEntityHeading(nearestVehicle)
        local headingRad = math.rad(vehHeading)

        for _, door in ipairs(doorConfigs) do
            local boneIndex = GetEntityBoneIndexByName(nearestVehicle, door.bone)
            if boneIndex ~= -1 then
                local bonePos = GetWorldPositionOfEntityBone(nearestVehicle, boneIndex)
                local offset = door.offset or { x = 0, y = 0, z = 0 }

                -- Appliquer l'offset en coordonnees monde
                local worldOffsetX = offset.x * math.cos(headingRad) - offset.y * math.sin(headingRad)
                local worldOffsetY = offset.x * math.sin(headingRad) + offset.y * math.cos(headingRad)

                local doorPos = vector3(
                    bonePos.x + worldOffsetX,
                    bonePos.y + worldOffsetY,
                    bonePos.z + (offset.z or 0)
                )

                -- Couleur selon si c'est la porte selectionnee ou non
                local r, g, b, a = 255, 165, 0, 180 -- Orange par defaut
                if DevMode.mode == "vehicleDoor" and DevMode.selectedDoor and DevMode.selectedDoor.doorIndex == door.doorIndex then
                    r, g, b, a = 0, 255, 255, 255 -- Cyan si selectionnee
                end

                -- Marker sur la porte
                DrawMarker(28, doorPos.x, doorPos.y, doorPos.z, 0,0,0, 0,0,0, 0.06, 0.06, 0.06, r, g, b, a, false, false, 2, false)

                -- Nom de la porte
                local onScreen, screenX, screenY = World3dToScreen2d(doorPos.x, doorPos.y, doorPos.z)
                if onScreen then
                    SetTextScale(0.0, 0.25)
                    SetTextFont(4)
                    SetTextColour(r, g, b, 255)
                    SetTextDropshadow(0, 0, 0, 0, 255)
                    SetTextOutline()
                    SetTextCentre(true)
                    BeginTextCommandDisplayText("STRING")
                    AddTextComponentSubstringPlayerName(door.name)
                    EndTextCommandDisplayText(screenX, screenY)
                end
            end
        end
    end
end

----------------------------------------
-- Thread Principal Mode Dev
----------------------------------------

CreateThread(function()
    while true do
        if DevMode.enabled then
            DrawDevModeUI()

            -- Desactiver certains controles
            DisableControlAction(0, 24, true)  -- Attack
            DisableControlAction(0, 25, true)  -- Aim
            DisableControlAction(0, 44, true)  -- Cover
            DisableControlAction(0, 37, true)  -- Weapon Select (TAB)
            DisableControlAction(0, 45, true)  -- Reload (R)
            DisableControlAction(0, 73, true)  -- X (Duck)
            DisableControlAction(0, 38, true)  -- E (Enter Vehicle/Pickup)

            local entity = raycastCache.entity
            local hitPos = raycastCache.hitPos

            -- E = Selectionner un prop/entite
            if IsDisabledControlJustPressed(0, 38) then -- E
                if entity and entity ~= 0 and DoesEntityExist(entity) then
                    DevMode.mode = "entity"
                    DevMode.selectedEntity = entity
                    DevMode.worldPos = nil
                    DevMode.selectedVehicle = nil
                    DevMode.selectedDoor = nil
                    DevMode.offset = vector3(0, 0, 0)

                    local bones = GetEntityBones(entity)
                    if hitPos then
                        DevMode.selectedBone = GetClosestBone(entity, hitPos, bones)
                    else
                        DevMode.selectedBone = bones[1]
                    end
                    DevMode.showBones = true

                    print('^2[Dev Mode]^0 Prop selectionne: ' .. GetEntityTypeName(entity) .. ' | Model: ' .. GetEntityModelName(entity))
                else
                    print('^1[Dev Mode]^0 Aucun prop vise! Utilisez R pour un point monde.')
                end
            end

            -- R = Placer un point monde (position fixe)
            if IsDisabledControlJustPressed(0, 45) then -- R
                if hitPos then
                    DevMode.mode = "world"
                    DevMode.worldPos = hitPos
                    DevMode.selectedEntity = nil
                    DevMode.selectedBone = nil
                    DevMode.selectedVehicle = nil
                    DevMode.selectedDoor = nil
                    DevMode.offset = vector3(0, 0, 0)
                    DevMode.showBones = false

                    print('^2[Dev Mode]^0 Point monde place a: ' .. string.format("%.2f, %.2f, %.2f", hitPos.x, hitPos.y, hitPos.z))
                else
                    print('^1[Dev Mode]^0 Aucune surface detectee! Visez un endroit valide.')
                end
            end

            -- X = Cycler entre les portes du vehicule
            if IsDisabledControlJustPressed(0, 73) then -- X
                local ped = PlayerPedId()
                local playerCoords = GetEntityCoords(ped)
                local nearestVehicle = GetClosestVehicle(playerCoords.x, playerCoords.y, playerCoords.z, 10.0, 0, 71)

                if nearestVehicle and nearestVehicle ~= 0 and DoesEntityExist(nearestVehicle) then
                    local vehicleModel = GetEntityModel(nearestVehicle)
                    local nextDoor, doorIndex, totalDoors = CycleToNextDoor(nearestVehicle)

                    if nextDoor then
                        DevMode.mode = "vehicleDoor"
                        DevMode.selectedVehicle = nearestVehicle
                        DevMode.vehicleModel = vehicleModel
                        DevMode.selectedDoor = nextDoor
                        DevMode.selectedEntity = nil
                        DevMode.selectedBone = nil
                        DevMode.worldPos = nil
                        -- Charger l'offset actuel de cette porte
                        DevMode.offset = vector3(
                            nextDoor.currentOffset.x or 0,
                            nextDoor.currentOffset.y or 0,
                            nextDoor.currentOffset.z or 0
                        )
                        DevMode.showBones = false

                        print('^6[Dev Mode]^0 Porte ' .. doorIndex .. '/' .. totalDoors .. ': ~c~' .. nextDoor.name .. '^0 (X = suivante)')
                    else
                        print('^1[Dev Mode]^0 Aucune porte trouvee sur ce vehicule!')
                    end
                else
                    print('^1[Dev Mode]^0 Aucun vehicule proche! Approchez-vous d\'un vehicule.')
                end
            end

            -- TAB = Changer d'axe
            if IsDisabledControlJustPressed(0, 37) then
                if DevMode.axis == 'x' then
                    DevMode.axis = 'y'
                elseif DevMode.axis == 'y' then
                    DevMode.axis = 'z'
                else
                    DevMode.axis = 'x'
                end
                print('^3[Dev Mode]^0 Axe: ' .. string.upper(DevMode.axis))
            end

            -- G = Toggle All/Unique (seulement en mode entity)
            if IsControlJustPressed(0, 47) then -- G
                if DevMode.mode == "entity" and DevMode.selectedEntity then
                    DevMode.applyToAllModels = not DevMode.applyToAllModels
                    print('^3[Dev Mode]^0 Appliquer a: ' .. (DevMode.applyToAllModels and "TOUS les props identiques" or "CE prop uniquement"))
                end
            end

            -- B = Toggle affichage bones
            if IsControlJustPressed(0, 29) then -- B
                DevMode.showBones = not DevMode.showBones
            end

            -- Verifier qu'on a une selection
            local hasSelection = (DevMode.mode == "entity" and DevMode.selectedEntity and DoesEntityExist(DevMode.selectedEntity)) or
                                 (DevMode.mode == "world" and DevMode.worldPos) or
                                 (DevMode.mode == "vehicleDoor" and DevMode.selectedVehicle and DoesEntityExist(DevMode.selectedVehicle) and DevMode.selectedDoor)

            if hasSelection then
                local scrollUp = IsControlPressed(0, 241)    -- Scroll Up
                local scrollDown = IsControlPressed(0, 242)  -- Scroll Down
                local ctrl = IsControlPressed(0, 36)         -- CTRL

                if ctrl then
                    -- CTRL + Molette = Changer le step
                    if scrollUp then
                        DevMode.step = math.min(DevMode.step + 0.01, 1.0)
                        Wait(100)
                    elseif scrollDown then
                        DevMode.step = math.max(DevMode.step - 0.01, 0.01)
                        Wait(100)
                    end
                else
                    -- Molette seule = Ajuster l'offset
                    if scrollUp then
                        if DevMode.axis == 'x' then
                            DevMode.offset = vector3(DevMode.offset.x + DevMode.step, DevMode.offset.y, DevMode.offset.z)
                        elseif DevMode.axis == 'y' then
                            DevMode.offset = vector3(DevMode.offset.x, DevMode.offset.y + DevMode.step, DevMode.offset.z)
                        else
                            DevMode.offset = vector3(DevMode.offset.x, DevMode.offset.y, DevMode.offset.z + DevMode.step)
                        end
                        Wait(50)
                    elseif scrollDown then
                        if DevMode.axis == 'x' then
                            DevMode.offset = vector3(DevMode.offset.x - DevMode.step, DevMode.offset.y, DevMode.offset.z)
                        elseif DevMode.axis == 'y' then
                            DevMode.offset = vector3(DevMode.offset.x, DevMode.offset.y - DevMode.step, DevMode.offset.z)
                        else
                            DevMode.offset = vector3(DevMode.offset.x, DevMode.offset.y, DevMode.offset.z - DevMode.step)
                        end
                        Wait(50)
                    end
                end

                -- ENTER = Sauvegarder
                if IsControlJustPressed(0, 191) then -- ENTER
                    if DevMode.mode == "vehicleDoor" then
                        -- Sauvegarder l'override de porte vehicule
                        local overrideData = {
                            vehicleModel = DevMode.vehicleModel,
                            door = {
                                bone = DevMode.selectedDoor.boneName,
                                name = DevMode.selectedDoor.name,
                                doorIndex = DevMode.selectedDoor.doorIndex,
                                offset = {
                                    x = DevMode.offset.x,
                                    y = DevMode.offset.y,
                                    z = DevMode.offset.z
                                },
                                action = DevMode.selectedDoor.action,
                                isHood = DevMode.selectedDoor.isHood,
                                isTrunk = DevMode.selectedDoor.isTrunk
                            }
                        }

                        TriggerServerEvent('immersive_target:saveDoorOverride', overrideData)
                        print('^6[Dev Mode]^0 Override vehicule sauvegarde!')
                    else
                        -- Sauvegarder un point custom (entity ou world)
                        local pointData = {
                            type = DevMode.mode,
                            offset = {
                                x = DevMode.offset.x,
                                y = DevMode.offset.y,
                                z = DevMode.offset.z
                            },
                            name = "Custom Point"
                        }

                        if DevMode.mode == "entity" then
                            pointData.model = GetEntityModel(DevMode.selectedEntity)
                            pointData.entityType = GetEntityTypeName(DevMode.selectedEntity)
                            pointData.bone = DevMode.selectedBone and DevMode.selectedBone.name or "root"
                            pointData.applyToAll = DevMode.applyToAllModels

                            if not DevMode.applyToAllModels then
                                -- Sauvegarder la position de ce prop specifique
                                local entityCoords = GetEntityCoords(DevMode.selectedEntity)
                                pointData.entityPosition = {
                                    x = entityCoords.x,
                                    y = entityCoords.y,
                                    z = entityCoords.z
                                }
                            end
                        else
                            pointData.position = {
                                x = DevMode.worldPos.x,
                                y = DevMode.worldPos.y,
                                z = DevMode.worldPos.z
                            }
                        end

                        TriggerServerEvent('immersive_target:savePoint', pointData)
                        print('^2[Dev Mode]^0 Point sauvegarde!')
                    end

                    ResetDevModeSelection()
                end

                -- DELETE/BACKSPACE = Annuler
                if IsControlJustPressed(0, 178) or IsControlJustPressed(0, 194) or IsControlJustPressed(0, 177) then
                    ResetDevModeSelection()
                    print('^3[Dev Mode]^0 Selection annulee')
                end
            end

            Wait(0)
        else
            Wait(500)
        end
    end
end)

----------------------------------------
-- Commandes Mode Dev
----------------------------------------

RegisterCommand("target_dev", function()
    DevMode.enabled = not DevMode.enabled
    if DevMode.enabled then
        print("^2[Dev Mode]^0 ACTIVE")
        print("^3Controles:^0")
        print("  E = Selectionner entite/prop")
        print("  R = Placer point monde")
        print("  X = Cycler portes vehicule")
        print("  Molette = Ajuster offset")
        print("  TAB = Changer axe (X/Y/Z)")
        print("  CTRL+Molette = Changer precision")
        print("  G = Toggle All/Unique (mode entity)")
        print("  B = Toggle bones")
        print("  ENTER = Sauvegarder")
        print("  BACKSPACE = Annuler")
    else
        print("^1[Dev Mode]^0 DESACTIVE")
        ResetDevModeSelection()
    end
end, false)

RegisterCommand("target_list", function()
    print("^2=== Points d'interaction custom ===^0")
    if #customInteractionPoints == 0 then
        print("Aucun point configure")
    else
        for i, point in ipairs(customInteractionPoints) do
            if point.type == "world" then
                print(string.format("#%d: [WORLD] Pos: (%.2f, %.2f, %.2f) | Offset: (%.2f, %.2f, %.2f)",
                    point.id or i,
                    point.position and point.position.x or 0,
                    point.position and point.position.y or 0,
                    point.position and point.position.z or 0,
                    point.offset and point.offset.x or 0,
                    point.offset and point.offset.y or 0,
                    point.offset and point.offset.z or 0
                ))
            else
                print(string.format("#%d: [ENTITY] Model: %s | Bone: %s | Offset: (%.2f, %.2f, %.2f)",
                    point.id or i,
                    tostring(point.model),
                    point.bone or "root",
                    point.offset and point.offset.x or 0,
                    point.offset and point.offset.y or 0,
                    point.offset and point.offset.z or 0
                ))
            end
        end
    end
end, false)

RegisterCommand("target_delete", function(source, args)
    local id = tonumber(args[1])
    if id then
        TriggerServerEvent('immersive_target:deletePoint', id)
    else
        print("Usage: /target_delete [id]")
        print("Utilisez /target_list pour voir les IDs")
    end
end, false)

----------------------------------------
-- Events Serveur
----------------------------------------

-- Recevoir les points custom au demarrage
RegisterNetEvent('immersive_target:receiveConfigs', function(points)
    customInteractionPoints = points or {}
    print("^2[Immersive Target]^0 Loaded " .. #customInteractionPoints .. " custom points")
end)

-- Recevoir mise a jour des overrides
RegisterNetEvent('immersive_target:overridesUpdated', function(newOverrides)
    if Defaults and Defaults.updateOverrides then
        Defaults.updateOverrides(newOverrides)
    end
    print("^2[Immersive Target]^0 Overrides updated")
end)

-- Notification
RegisterNetEvent('immersive_target:notify', function(message, type)
    local color = "^0"
    if type == 'success' then color = "^2"
    elseif type == 'error' then color = "^1"
    elseif type == 'warning' then color = "^3"
    end
    print(color .. '[Immersive Target] ' .. message .. '^0')

    BeginTextCommandThefeedPost("STRING")
    AddTextComponentSubstringPlayerName(message)
    EndTextCommandThefeedPostTicker(false, true)
end)

-- Demander les configs au serveur au chargement
CreateThread(function()
    Wait(1000)
    TriggerServerEvent('immersive_target:requestConfigs')
end)

print("^3[Immersive Target]^0 Debug commands loaded")
print("^3Commandes:^0 /target_debug, /target_bones, /target_fingers, /target_dev, /target_list, /target_delete, /target_info")
