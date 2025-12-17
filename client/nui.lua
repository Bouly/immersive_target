--[[
    NUI Management
    Communication avec l'interface HTML (style ox_target)
]]

NUI = {
    visible = false,
    currentOptions = {},
    selectedIndex = 1,
    menuStack = {},          -- Stack pour sous-menus
    menuData = nil,          -- Donnees du menu actuel
}

----------------------------------------
-- Sanitize options (remove functions for JSON)
----------------------------------------

local function sanitizeForJson(tbl)
    if type(tbl) ~= 'table' then return tbl end

    local result = {}
    for k, v in pairs(tbl) do
        if type(v) == 'function' then
            -- Skip functions, they can't be serialized
        elseif type(v) == 'table' then
            result[k] = sanitizeForJson(v)
        else
            result[k] = v
        end
    end
    return result
end

local function sanitizeOptions(options)
    if not options then return nil end

    local sanitized = {}
    for i, opt in ipairs(options) do
        sanitized[i] = {
            label = opt.label or opt.name or 'Option',
            icon = opt.icon,
            name = opt.name,
            event = opt.event,
            serverEvent = opt.serverEvent,
            -- Don't include: onSelect, action, canInteract (functions)
        }
    end
    return sanitized
end

----------------------------------------
-- Send to NUI (format ox_target)
----------------------------------------

function NUI.send(event, data)
    SendNUIMessage({
        event = event,
        state = data and data.state,
        options = data and sanitizeOptions(data.options) or nil,
    })
end

----------------------------------------
-- Show/Hide
----------------------------------------

function NUI.show()
    if NUI.visible then return end
    NUI.visible = true
    NUI.send('visible', {state = true})
end

function NUI.hide()
    if not NUI.visible then return end
    NUI.visible = false
    NUI.selectedIndex = 1
    NUI.currentOptions = {}
    NUI.menuStack = {}
    NUI.menuData = nil
    NUI.send('visible', {state = false})
    State.setNuiFocus(false)
end

----------------------------------------
-- Target Management (ox_target style)
----------------------------------------

function NUI.setTarget(options)
    NUI.currentOptions = options or {}
    NUI.selectedIndex = 1
    if #NUI.currentOptions > 0 then
        NUI.send('setTarget', {options = NUI.currentOptions})
    else
        NUI.send('leftTarget')
    end
end

function NUI.leftTarget()
    NUI.currentOptions = {}
    NUI.selectedIndex = 1
    NUI.send('leftTarget')
end

----------------------------------------
-- Options Management (compat)
----------------------------------------

function NUI.setOptions(options)
    NUI.currentOptions = options or {}
    NUI.selectedIndex = 1
    NUI.send('setOptions', {options = NUI.currentOptions})
end

function NUI.clearOptions()
    NUI.currentOptions = {}
    NUI.selectedIndex = 1
    NUI.send('clear')
end

----------------------------------------
-- Open Menu (ox_target compatible)
----------------------------------------

function NUI.openMenu(options, data)
    if not options or #options == 0 then return end

    -- Sauvegarder le contexte dans le stack si on a un menu actif
    if NUI.menuData then
        table.insert(NUI.menuStack, {
            options = NUI.currentOptions,
            data = NUI.menuData,
        })
    end

    NUI.menuData = data
    NUI.show()
    NUI.setTarget(options)

    -- Focus NUI pour navigation souris
    if data and data.canClose ~= false then
        State.setNuiFocus(true, true)
    end
end

function NUI.closeMenu()
    -- Revenir au menu precedent si stack non vide
    if #NUI.menuStack > 0 then
        local prev = table.remove(NUI.menuStack)
        NUI.currentOptions = prev.options
        NUI.menuData = prev.data
        NUI.selectedIndex = 1
        NUI.setTarget(NUI.currentOptions)
        return true
    end

    NUI.hide()
    return false
end

----------------------------------------
-- NUI Callbacks
----------------------------------------

RegisterNUICallback('select', function(data, cb)
    local index = (data.index or 0) + 1 -- Lua est 1-indexed
    local option = NUI.currentOptions[index]

    if option then
        -- Fermer le menu
        NUI.hide()

        -- Executer l'option
        Targeting.executeOption(option, {
            entity = NUI.menuData and NUI.menuData.entity or nil,
            coords = NUI.menuData and NUI.menuData.coords or nil,
            distance = NUI.menuData and NUI.menuData.distance or nil,
            zone = NUI.menuData and NUI.menuData.zone or nil,
        })
    end

    cb('ok')
end)

RegisterNUICallback('close', function(data, cb)
    NUI.closeMenu()
    cb('ok')
end)

----------------------------------------
-- Exports pour ouverture de menu manuel
----------------------------------------

-- Compatible ox_target openMenu
exports('openMenu', function(options, data)
    NUI.openMenu(options, data)
end)

exports('closeMenu', function()
    NUI.closeMenu()
end)

exports('isMenuOpen', function()
    return NUI.visible
end)
