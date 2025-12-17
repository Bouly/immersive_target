--[[
    Immersive Target - Configuration
    Memes parametres que hand-interaction
]]

Config = {
    -- Activation
    enabled = true,
    hotkey = 'LMENU',           -- Touche d'activation (ALT)
    holdMode = true,            -- true = maintenir, false = toggle
    activateKey = 19,           -- LEFT ALT
    actionKey = 24,             -- LEFT CLICK / ATTACK

    -- Distance et angles
    maxDistance = 1.0,          -- Distance max d'interaction (comme hand-interaction)
    maxAngle = 90,              -- Angle max (demi-cercle devant)

    -- IK Settings (identique a hand-interaction)
    ik = {
        ikArm = 4,              -- 3 = gauche, 4 = droite (par defaut)
        blendIn = 300,          -- Temps blend in IK (ms)
        blendOut = 300,         -- Temps blend out IK (ms)
        smoothSpeed = 12.0,     -- Vitesse interpolation
        wallOffset = 0.05,      -- Offset minimum du mur (BASE_WALL_OFFSET)
        zOffset = 0.0,          -- Decalage vertical
        pullOffset = 0.0,       -- Decalage vers le joueur
        flags = 0,              -- Flags IK
        useAnim = true,         -- Utiliser animation upper body
    },

    -- Feedback visuel
    outline = {
        enabled = false,             -- Surbrillance vehicule desactivee
        color = {100, 220, 255, 200}, -- RGBA
    },

    -- Sons
    sounds = {
        enabled = true,
        hover = {name = "NAV_UP_DOWN", set = "HUD_FRONTEND_DEFAULT_SOUNDSET"},
        select = {name = "SELECT", set = "HUD_FRONTEND_DEFAULT_SOUNDSET"},
        success = {name = "PICK_UP", set = "HUD_FRONTEND_DEFAULT_SOUNDSET"},
    },

    -- Debug
    debug = false,

    -- Defaults (portes vehicules auto)
    enableDefaults = true,

    -- NUI (menu HTML)
    useNui = true,              -- Utiliser le menu NUI (style ox_target)
}

----------------------------------------
-- Convar Loading (ox_target compatible)
----------------------------------------

-- Charger les convars si on est cote client
if IsDuplicityVersion then
    -- Server-side: pas de convars a lire
else
    CreateThread(function()
        Wait(0)
        -- Debug
        local debugConvar = GetConvar('immersive_target:debug', 'false')
        if debugConvar == 'true' or debugConvar == '1' then
            Config.debug = true
        end

        -- Max distance
        local maxDistConvar = GetConvarInt('immersive_target:maxDistance', 0)
        if maxDistConvar > 0 then
            Config.maxDistance = maxDistConvar / 10.0 -- Convar en decimetres pour precision
        end

        -- Use NUI
        local useNuiConvar = GetConvar('immersive_target:useNui', 'false')
        if useNuiConvar == 'true' or useNuiConvar == '1' then
            Config.useNui = true
        end
    end)
end
