--[[
    IK System
    Gestion de l'Inverse Kinematics pour la main
    Code identique a hand-interaction
]]

IK = {
    smoothPos = nil,            -- Position IK interpolee
    lastFrameTime = 0,          -- Pour delta time
    animPlaying = false,        -- Animation en cours
    currentArm = nil,           -- Bras actif (pour selection)
    currentPlayingArm = nil,    -- Bras qui joue l'anim actuellement
    armTransitionTime = 0,      -- Timer transition bras
    wallHitPos = nil,           -- Position du mur detecte
}

-- Animations par bras (identique a hand-interaction)
local armAnims = {
    [3] = {dict = "gestures@m@car@low@casual@ps", anim = "gesture_hand_left_two"},      -- Gauche
    [4] = {dict = "gestures@m@car@truck@casual@ds", anim = "gesture_hand_left_three"},  -- Droit
}

-- Bones
local shoulderBones = {
    [3] = 0xB1C5, -- SKEL_L_UpperArm
    [4] = 0x9D4D, -- SKEL_R_UpperArm
}

local handBones = {
    [3] = 18905,  -- SKEL_L_Hand
    [4] = 57005,  -- SKEL_R_Hand
}

-- Bouts des doigts pour collision
local fingerTipBones = {
    [3] = {4090, 4170, 4186, 4138, 4154},      -- Gauche
    [4] = {64017, 64097, 64113, 64065, 64081}, -- Droit
}

----------------------------------------
-- Delta Time
----------------------------------------

local function getDeltaTime()
    local currentTime = GetGameTimer()
    local delta = (currentTime - IK.lastFrameTime) / 1000.0
    IK.lastFrameTime = currentTime
    return math.min(delta, 0.1)
end

----------------------------------------
-- Smooth IK Position
----------------------------------------

function IK.updateSmoothPosition(targetPos)
    local deltaTime = getDeltaTime()

    if IK.smoothPos == nil then
        IK.smoothPos = targetPos
        return targetPos
    end

    local t = math.min(1.0, Config.ik.smoothSpeed * deltaTime)
    IK.smoothPos = Utils.lerpVector3(IK.smoothPos, targetPos, t)

    return IK.smoothPos
end

function IK.resetSmoothPosition()
    IK.smoothPos = nil
end

----------------------------------------
-- Arm Selection with Transition
----------------------------------------

function IK.getArmWithTransition(ped, targetPos)
    local desiredArm = Utils.getBestArm(ped, targetPos)
    local currentTime = GetGameTimer()

    -- Premier pointage ou pas de bras actuel -> activation immediate
    if IK.currentArm == nil then
        IK.currentArm = desiredArm
        IK.armTransitionTime = 0
        return desiredArm
    end

    -- Si le bras desire est different du bras actuel
    if desiredArm ~= IK.currentArm then
        -- Demarrer le timer de transition si pas deja en cours
        if IK.armTransitionTime == 0 then
            IK.armTransitionTime = currentTime
        end

        -- Changer de bras apres 200ms de stabilite
        if currentTime - IK.armTransitionTime > 200 then
            IK.currentArm = desiredArm
            IK.armTransitionTime = 0
        end
    else
        -- Reset le timer si on reste sur le meme bras
        IK.armTransitionTime = 0
    end

    return IK.currentArm
end

----------------------------------------
-- Animation (identique a hand-interaction)
----------------------------------------

function IK.startAnimation(armToUse)
    local ped = PlayerPedId()
    local animData = armAnims[armToUse]

    if not animData then return end

    -- Changer d'anim si le bras change (exactement comme hand-interaction)
    if animData and (not IK.animPlaying or IK.currentPlayingArm ~= armToUse) then
        -- Arreter l'ancienne anim si on change de bras
        if IK.animPlaying and IK.currentPlayingArm and armAnims[IK.currentPlayingArm] then
            local oldAnim = armAnims[IK.currentPlayingArm]
            StopAnimTask(ped, oldAnim.dict, oldAnim.anim, 1.0)
        end

        if Utils.loadAnimDict(animData.dict) then
            -- Flag 50 = HOLD_LAST_FRAME (2) + UPPERBODY (16) + SECONDARY (32)
            TaskPlayAnim(ped, animData.dict, animData.anim, 8.0, 8.0, -1, 50, 0, false, false, false)
            IK.animPlaying = true
            IK.currentPlayingArm = armToUse
        end
    end
end

function IK.stopAnimation()
    if not IK.animPlaying then return end

    local ped = PlayerPedId()

    -- Utiliser currentPlayingArm, pas currentArm
    if IK.currentPlayingArm and armAnims[IK.currentPlayingArm] then
        local animData = armAnims[IK.currentPlayingArm]
        StopAnimTask(ped, animData.dict, animData.anim, 1.0)
    end

    IK.animPlaying = false
    IK.currentPlayingArm = nil
end

----------------------------------------
-- Wall Collision Detection
----------------------------------------

-- Detecter penetration des doigts dans un mur
local function checkFingerCollisions(ped, armIndex, wallPos, wallNormal)
    if not wallPos or not wallNormal then return 0 end

    local tips = fingerTipBones[armIndex] or fingerTipBones[4]
    local maxPenetration = 0

    for _, tipBone in ipairs(tips) do
        local tipPos = GetPedBoneCoords(ped, tipBone, 0.0, 0.0, 0.0)

        -- Calculer la distance du bout du doigt au plan du mur
        -- Distance = (tipPos - wallPos) . wallNormal
        local toTip = tipPos - wallPos
        local distanceToWall = toTip.x * wallNormal.x + toTip.y * wallNormal.y + toTip.z * wallNormal.z

        -- Si distance negative, le doigt est DANS le mur
        if distanceToWall < 0 then
            local penetration = math.abs(distanceToWall)
            if penetration > maxPenetration then
                maxPenetration = penetration
            end
        end
    end

    return maxPenetration
end

-- Verifier obstacle et ajuster position IK
function IK.checkObstacle(ped, targetPos, armIndex)
    local shoulderBone = shoulderBones[armIndex] or shoulderBones[4]
    local shoulderPos = GetPedBoneCoords(ped, shoulderBone, 0.0, 0.0, 0.0)

    -- Direction de l'epaule vers le point cible
    local direction = targetPos - shoulderPos
    local armLength = #direction

    if armLength < 0.01 then
        IK.wallHitPos = nil
        return targetPos, false
    end

    local dirNorm = direction / armLength

    -- Raycast de l'epaule vers le point cible (+ extension pour detecter mur derriere)
    local rayEnd = targetPos + dirNorm * 0.3

    local ray = StartShapeTestRay(
        shoulderPos.x, shoulderPos.y, shoulderPos.z,
        rayEnd.x, rayEnd.y, rayEnd.z,
        1, -- world geometry seulement
        ped,
        0
    )
    local _, hit, hitCoords, hitNormal, _ = GetShapeTestResult(ray)

    if hit then
        local hitDistance = #(hitCoords - shoulderPos)

        -- Verifier que le mur est proche du point cible
        if hitDistance < armLength + 0.2 then
            IK.wallHitPos = hitCoords

            -- Calculer penetration des doigts dans le mur
            local fingerPenetration = checkFingerCollisions(ped, armIndex, hitCoords, hitNormal)

            -- Offset total = base + penetration des doigts + marge de securite
            local totalOffset = Config.ik.wallOffset + fingerPenetration + 0.02

            -- Limiter l'offset max pour eviter des mouvements brusques
            totalOffset = math.min(totalOffset, 0.25)

            -- Calculer position ajustee
            local adjustedPos = vector3(
                hitCoords.x + hitNormal.x * totalOffset,
                hitCoords.y + hitNormal.y * totalOffset,
                hitCoords.z + hitNormal.z * totalOffset
            )

            -- Securite: pas trop proche de l'epaule
            local adjustedDist = #(adjustedPos - shoulderPos)
            if adjustedDist < 0.2 then
                adjustedPos = shoulderPos + dirNorm * 0.25
            end

            return adjustedPos, true
        end
    end

    -- Pas de mur detecte
    IK.wallHitPos = nil
    return targetPos, false
end

----------------------------------------
-- Apply IK
----------------------------------------

function IK.apply(ped, targetPos, arm)
    -- Verifier obstacles
    local finalPos, hasObstacle = IK.checkObstacle(ped, targetPos, arm)

    -- Smooth la position
    local smoothedPos = IK.updateSmoothPosition(finalPos)

    -- Appliquer l'IK
    SetIkTarget(
        ped,
        arm,
        0, 0,
        smoothedPos.x,
        smoothedPos.y,
        smoothedPos.z,
        Config.ik.flags,
        Config.ik.blendIn,
        Config.ik.blendOut
    )

    return smoothedPos, hasObstacle
end

----------------------------------------
-- Reset
----------------------------------------

function IK.reset()
    IK.stopAnimation()
    IK.resetSmoothPosition()
    IK.currentArm = nil
    IK.currentPlayingArm = nil
    IK.armTransitionTime = 0
    IK.wallHitPos = nil
end

----------------------------------------
-- Get Hand Position
----------------------------------------

function IK.getHandPosition(arm)
    local ped = PlayerPedId()
    local bone = handBones[arm or 4]
    return GetPedBoneCoords(ped, bone, 0.0, 0.0, 0.0)
end

----------------------------------------
-- Get Best Arm (wrapper pour debug.lua)
----------------------------------------

function IK.getBestArm(ped, targetPos)
    return Utils.getBestArm(ped, targetPos)
end
