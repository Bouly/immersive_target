--[[
    Immersive Target - Main
    Boucle principale avec systeme IK
    Base sur le code de hand-interaction
]]

local isPointing = false
local currentTarget = nil
local selectedOptionIndex = 1
local wasPointing = false

----------------------------------------
-- Input Handling
----------------------------------------

local function canUseTargeting(ped, isHoldingAlt)
    return not IsPedInAnyVehicle(ped, false)
           and not IsPedRagdoll(ped)
           and not IsPedFalling(ped)
           and not IsPedInMeleeCombat(ped)
           and GetSelectedPedWeapon(ped) == `WEAPON_UNARMED`
           and isHoldingAlt
end

----------------------------------------
-- Draw Debug Cone (zone verte/rouge)
----------------------------------------

local function drawDebugCone(ped, playerPos)
    local heading = GetEntityHeading(ped)
    local headingRad = math.rad(heading)
    local coneLength = Config.maxDistance
    local angleRad = math.rad(Config.maxAngle)

    -- Direction devant le joueur
    local forwardX = -math.sin(headingRad) * coneLength
    local forwardY = math.cos(headingRad) * coneLength

    -- Limites gauche et droite du cone
    local leftAngle = headingRad + angleRad
    local rightAngle = headingRad - angleRad
    local leftX = -math.sin(leftAngle) * coneLength
    local leftY = math.cos(leftAngle) * coneLength
    local rightX = -math.sin(rightAngle) * coneLength
    local rightY = math.cos(rightAngle) * coneLength

    -- Zone VERTE = reachable (devant)
    DrawLine(playerPos.x, playerPos.y, playerPos.z + 0.1,
             playerPos.x + leftX, playerPos.y + leftY, playerPos.z + 0.1,
             0, 255, 0, 200)
    DrawLine(playerPos.x, playerPos.y, playerPos.z + 0.1,
             playerPos.x + rightX, playerPos.y + rightY, playerPos.z + 0.1,
             0, 255, 0, 200)

    -- Arc du cone (plusieurs segments)
    local segments = 16
    for i = 0, segments - 1 do
        local a1 = rightAngle + (leftAngle - rightAngle) * (i / segments)
        local a2 = rightAngle + (leftAngle - rightAngle) * ((i + 1) / segments)
        local x1 = playerPos.x + (-math.sin(a1) * coneLength)
        local y1 = playerPos.y + (math.cos(a1) * coneLength)
        local x2 = playerPos.x + (-math.sin(a2) * coneLength)
        local y2 = playerPos.y + (math.cos(a2) * coneLength)
        DrawLine(x1, y1, playerPos.z + 0.1, x2, y2, playerPos.z + 0.1, 0, 255, 0, 150)
    end

    -- Zone ROUGE = pas reachable (derriere)
    local backLeftAngle = headingRad + math.pi - angleRad
    local backRightAngle = headingRad + math.pi + angleRad
    DrawLine(playerPos.x, playerPos.y, playerPos.z + 0.1,
             playerPos.x + (-math.sin(backLeftAngle) * coneLength * 0.5), playerPos.y + (math.cos(backLeftAngle) * coneLength * 0.5), playerPos.z + 0.1,
             255, 0, 0, 100)
    DrawLine(playerPos.x, playerPos.y, playerPos.z + 0.1,
             playerPos.x + (-math.sin(backRightAngle) * coneLength * 0.5), playerPos.y + (math.cos(backRightAngle) * coneLength * 0.5), playerPos.z + 0.1,
             255, 0, 0, 100)

    -- Fleche de direction (ou regarde le joueur)
    DrawLine(playerPos.x, playerPos.y, playerPos.z + 0.1,
             playerPos.x + forwardX * 0.3, playerPos.y + forwardY * 0.3, playerPos.z + 0.1,
             255, 255, 0, 255)
end

----------------------------------------
-- Draw Debug Fingers
----------------------------------------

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

local fingerColors = {
    {255, 0, 0},     -- Pouce = Rouge
    {0, 255, 0},     -- Index = Vert
    {0, 0, 255},     -- Majeur = Bleu
    {255, 255, 0},   -- Annulaire = Jaune
    {255, 0, 255},   -- Auriculaire = Magenta
}

local handBones = {
    [3] = 18905, -- SKEL_L_Hand
    [4] = 57005, -- SKEL_R_Hand
}

local function drawDebugFingers(ped, armToUse)
    local fingerIds = fingerBoneIDs[armToUse] or fingerBoneIDs[4]
    for fingerIdx, phalanges in ipairs(fingerIds) do
        local color = fingerColors[fingerIdx] or {255, 255, 255}
        for phalIdx, boneId in ipairs(phalanges) do
            local fingerPos = GetPedBoneCoords(ped, boneId, 0.0, 0.0, 0.0)
            local size = 0.014 - (phalIdx * 0.003)
            DrawMarker(28, fingerPos.x, fingerPos.y, fingerPos.z, 0,0,0, 0,0,0, size, size, size, color[1], color[2], color[3], 255, false, false, 2, false)
        end
    end

    -- Main (cyan)
    local handBone = handBones[armToUse] or handBones[4]
    local handPos = GetPedBoneCoords(ped, handBone, 0.0, 0.0, 0.0)
    DrawMarker(28, handPos.x, handPos.y, handPos.z, 0,0,0, 0,0,0, 0.04,0.04,0.04, 0,255,255,255, false, false, 2, false)
end

----------------------------------------
-- Stop Targeting
----------------------------------------

local lastOptions = nil

local function stopTargeting()
    -- Arreter l'animation si on change de bras ou si on arrete
    IK.stopAnimation()
    IK.resetSmoothPosition()
    Utils.setEntityOutline(nil, false)

    wasPointing = false
    isPointing = false
    currentTarget = nil
    IK.currentArm = nil
    IK.armTransitionTime = 0
    selectedOptionIndex = 1
    lastOptions = nil

    -- Cacher le NUI
    if Config.useNui and NUI then
        NUI.hide()
    end

    State.setActive(false)
    State.clearTarget()
end

----------------------------------------
-- Main Thread
----------------------------------------

CreateThread(function()
    -- Attendre que tout soit charge
    Wait(1000)
    print('^2[Immersive Target]^0 System loaded')

    while true do
        local sleep = 500

        if not State.isDisabled() then
            local ped = PlayerPedId()
            local playerPos = GetEntityCoords(ped)
            local isHoldingAlt = IsControlPressed(0, 19) -- LMENU (ALT)

            -- Desactiver le combat quand ALT est maintenu
            if isHoldingAlt then
                DisableControlAction(0, 24, true)   -- Attack
                DisableControlAction(0, 25, true)   -- Aim
                DisableControlAction(0, 140, true)  -- Melee attack light
                DisableControlAction(0, 141, true)  -- Melee attack heavy
                DisableControlAction(0, 142, true)  -- Melee attack alternate
                DisableControlAction(0, 143, true)  -- Melee block
            end

            local canUse = canUseTargeting(ped, isHoldingAlt)

            if canUse then
                State.setActive(true)
                sleep = 0

                -- Chercher les cibles (portiere ou point custom)
                local door = nil
                local customPoint = nil

                if Config.enableDefaults and Defaults then
                    door = Defaults.getClosestVehicleDoor(ped, Config.maxDistance)
                    customPoint = Defaults.getClosestCustomPoint(ped, Config.maxDistance)
                end

                -- Debug: dessiner le cone de vision
                if Config.debug then
                    drawDebugCone(ped, playerPos)

                    -- Info sur la porte si presente
                    if door then
                        local angle = Utils.getRelativeAngle(ped, door.position)
                        local reachable = Utils.isReachable(ped, door.position, Config.maxAngle)

                        -- Ligne vers la porte (verte si reachable, rouge sinon)
                        local lineR, lineG = 255, 0
                        if reachable then lineR, lineG = 0, 255 end
                        DrawLine(playerPos.x, playerPos.y, playerPos.z + 0.5,
                                 door.position.x, door.position.y, door.position.z,
                                 lineR, lineG, 0, 255)

                        -- Texte 3D sur la porte
                        local text = string.format("%.0f", angle) .. "deg"
                        Utils.drawText3D(door.position + vector3(0,0,0.15), text, 0.3)
                    end
                end

                -- Determiner la cible (point custom prioritaire sur portiere)
                local target = nil
                local targetPos = nil

                if customPoint and Utils.isReachable(ped, customPoint.position, Config.maxAngle) then
                    target = {
                        position = customPoint.position,
                        distance = customPoint.distance,
                        options = customPoint.options or {},
                        name = customPoint.name or "Point",
                        vehicle = nil,
                        doorIndex = nil,
                    }
                    targetPos = customPoint.position
                elseif door and Utils.isReachable(ped, door.position, Config.maxAngle) then
                    target = {
                        position = door.position,
                        distance = door.distance,
                        options = door.options or {},
                        name = door.name or "Porte",
                        vehicle = door.vehicle,
                        doorIndex = door.doorIndex,
                        bone = door.bone,
                    }
                    -- Calculer direction vers le joueur pour le pullOffset
                    local dirToPlayer = vector3(
                        playerPos.x - door.position.x,
                        playerPos.y - door.position.y,
                        0
                    )
                    local dirLength = #dirToPlayer
                    if dirLength > 0 then
                        dirToPlayer = dirToPlayer / dirLength
                    end
                    targetPos = vector3(
                        door.position.x + (dirToPlayer.x * Config.ik.pullOffset),
                        door.position.y + (dirToPlayer.y * Config.ik.pullOffset),
                        door.position.z + Config.ik.zOffset
                    )
                end

                if target and targetPos then
                    -- Choisir automatiquement le bon bras avec transition smooth
                    local armToUse = IK.getArmWithTransition(ped, target.position)

                    -- Calculer la proximite pour le feedback
                    local proximity = 1.0 - (target.distance / Config.maxDistance)
                    local canInteract = proximity > 0.5 and #target.options > 0

                    -- Feedback visuel
                    Targeting.drawFeedback({
                        coords = target.position,
                        distance = target.distance,
                        options = target.options,
                        entity = target.vehicle,
                    }, armToUse)

                    -- Outline sur le vehicule/objet cible (seulement si assez proche)
                    if canInteract and target.vehicle then
                        local c = Config.outline.color
                        Utils.setEntityOutline(target.vehicle, true, c[1], c[2], c[3], c[4])
                    else
                        Utils.setEntityOutline(nil, false)
                    end

                    -- Jouer animation upper body selon le bras utilise
                    if Config.ik.useAnim then
                        IK.startAnimation(armToUse)
                    end

                    -- Verifier obstacles avec raycast et ajuster la position
                    local finalPos, hasObstacle = IK.checkObstacle(ped, targetPos, armToUse)

                    -- Appliquer smooth interpolation sur la position IK
                    local smoothedPos = IK.updateSmoothPosition(finalPos)

                    -- Appliquer IK avec le bras approprie
                    SetIkTarget(
                        ped,
                        armToUse,
                        0,              -- entityLookAt (0 = utiliser coordonnees)
                        0,              -- boneLookAt
                        smoothedPos.x,
                        smoothedPos.y,
                        smoothedPos.z,
                        Config.ik.flags,
                        Config.ik.blendIn,
                        Config.ik.blendOut
                    )

                    -- Son de feedback quand on commence a pointer
                    if not wasPointing then
                        Utils.playSound("hover")
                        wasPointing = true

                        -- Afficher le NUI (sans focus pour garder le controle du perso)
                        if Config.useNui and NUI then
                            NUI.show()
                        end
                    end

                    isPointing = true
                    currentTarget = target
                    State.setTarget(target)

                    -- Mettre a jour les options NUI si elles ont change
                    if Config.useNui and NUI then
                        local optionsChanged = lastOptions ~= target.options
                        if not lastOptions or #lastOptions ~= #target.options then
                            optionsChanged = true
                        end

                        if optionsChanged then
                            lastOptions = target.options
                            if #target.options > 0 then
                                NUI.setTarget(target.options)
                                NUI.menuData = {
                                    entity = target.vehicle,
                                    coords = target.position,
                                    distance = target.distance,
                                }
                            else
                                NUI.leftTarget()
                            end
                        end
                    end

                    -- Navigation dans les options (molette)
                    if #target.options > 1 then
                        if IsControlJustPressed(0, 241) then -- Scroll Up
                            selectedOptionIndex = selectedOptionIndex - 1
                            if selectedOptionIndex < 1 then
                                selectedOptionIndex = #target.options
                            end
                            Utils.playSound("hover")
                        elseif IsControlJustPressed(0, 242) then -- Scroll Down
                            selectedOptionIndex = selectedOptionIndex + 1
                            if selectedOptionIndex > #target.options then
                                selectedOptionIndex = 1
                            end
                            Utils.playSound("hover")
                        end
                    end

                    -- Clamp l'index
                    selectedOptionIndex = math.max(1, math.min(selectedOptionIndex, #target.options))

                    -- Mettre a jour la selection dans le NUI
                    if Config.useNui and NUI and #target.options > 0 then
                        NUI.selectedIndex = selectedOptionIndex
                        -- Envoyer la selection au NUI pour highlight
                        NUI.send('setSelected', {state = selectedOptionIndex - 1})
                    end

                    -- Executer l'option selectionnee sur clic gauche
                    if IsDisabledControlJustPressed(0, 24) and #target.options > 0 then -- Left Click
                        Utils.playSound("select")
                        local selectedOption = target.options[selectedOptionIndex]
                        if selectedOption then
                            -- Cacher le NUI
                            if Config.useNui and NUI then
                                NUI.hide()
                            end
                            -- Executer l'action
                            Targeting.executeOption(selectedOption, {
                                entity = target.vehicle,
                                coords = target.position,
                                distance = target.distance,
                                zone = nil,
                                doorIndex = target.doorIndex,
                            })
                        end
                    end

                    -- Debug: afficher les positions
                    if Config.debug then
                        -- Position de la main et doigts
                        drawDebugFingers(ped, armToUse)

                        -- Position cible originale (rouge)
                        DrawMarker(28, target.position.x, target.position.y, target.position.z,
                            0,0,0, 0,0,0, 0.08,0.08,0.08, 255,0,0,255, false, false, 2, false)

                        -- Position IK smoothed (vert)
                        DrawMarker(28, smoothedPos.x, smoothedPos.y, smoothedPos.z,
                            0,0,0, 0,0,0, 0.08,0.08,0.08, 0,255,0,255, false, false, 2, false)

                        -- Ligne de la main vers la cible IK (verte)
                        local handBone = handBones[armToUse] or handBones[4]
                        local handPos = GetPedBoneCoords(ped, handBone, 0.0, 0.0, 0.0)
                        DrawLine(handPos.x, handPos.y, handPos.z,
                                 smoothedPos.x, smoothedPos.y, smoothedPos.z,
                                 0, 255, 0, 255)

                        if hasObstacle then
                            -- Point IK ajuste (orange)
                            DrawMarker(28, finalPos.x, finalPos.y, finalPos.z,
                                0,0,0, 0,0,0, 0.06,0.06,0.06, 255,165,0,255, false, false, 2, false)
                        end

                        if IK.wallHitPos then
                            -- Mur detecte (rouge fonce)
                            DrawMarker(28, IK.wallHitPos.x, IK.wallHitPos.y, IK.wallHitPos.z,
                                0,0,0, 0,0,0, 0.04,0.04,0.04, 200,0,0,255, false, false, 2, false)
                        end
                    end
                else
                    -- Pas de cible valide
                    stopTargeting()
                end

                -- Afficher les doigts en debug meme sans cible
                if Config.debug then
                    -- Bras droit par defaut
                    drawDebugFingers(ped, 4)
                end
            else
                -- Ne peut pas utiliser le targeting
                if isPointing then
                    stopTargeting()
                end
            end
        else
            -- Systeme desactive
            if isPointing then
                stopTargeting()
            end
        end

        Wait(sleep)
    end
end)

----------------------------------------
-- Resource Cleanup
----------------------------------------

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        stopTargeting()
    else
        -- Nettoyer les options de la resource qui s'arrete
        Zones.removeByResource(resource)
        Entities.removeByResource(resource)
    end
end)

----------------------------------------
-- Commands
----------------------------------------

RegisterCommand('immersive_debug', function()
    Config.debug = not Config.debug
    print('^3[Immersive Target]^0 Debug: ' .. (Config.debug and 'ON' or 'OFF'))
end, false)

RegisterCommand('immersive_toggle', function()
    if State.isDisabled() then
        State.setDisabled(false)
        print('^2[Immersive Target]^0 Enabled')
    else
        State.setDisabled(true)
        print('^1[Immersive Target]^0 Disabled')
    end
end, false)
