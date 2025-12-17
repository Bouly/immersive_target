--[[
    State Management
    Gestion de l'etat global du targeting
]]

State = {
    active = false,             -- Targeting actif
    disabled = false,           -- Targeting desactive (par script externe)
    nuiFocused = false,         -- NUI focus actif
    currentTarget = nil,        -- Cible actuelle {entity, coords, distance, type, options}
    currentArm = nil,           -- Bras actif (3=gauche, 4=droit)
    isPointing = false,         -- Main en train de pointer
}

function State.isActive()
    return State.active and not State.disabled
end

function State.setActive(value)
    State.active = value
    if not value then
        State.currentTarget = nil
        State.isPointing = false
    end
end

function State.isDisabled()
    return State.disabled
end

function State.setDisabled(value)
    State.disabled = value
    if value and State.active then
        State.setActive(false)
    end
end

function State.setNuiFocus(focus, cursor)
    State.nuiFocused = focus
    SetNuiFocus(focus, cursor or focus)
end

function State.isNuiFocused()
    return State.nuiFocused
end

function State.setTarget(target)
    State.currentTarget = target
end

function State.getTarget()
    return State.currentTarget
end

function State.clearTarget()
    State.currentTarget = nil
end
