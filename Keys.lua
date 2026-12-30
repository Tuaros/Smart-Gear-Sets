-- Keys.lua: a key for each Equipment Manager set. The key clicks a secure button,
-- so it works in combat too: the set then goes on when the fight ends.
-- The keys belong to the character and live next to the game's own bindings,
-- which stay as they are and come back as soon as a key is removed.
local ADDON, ns = ...

local owner = CreateFrame("Frame")
local buttons = {}
local pending = false

local function buttonFor(id)
    if not buttons[id] then
        local button = CreateFrame("Button", "SmartGearSetsKey" .. id, UIParent, "SecureActionButtonTemplate")
        button:RegisterForClicks("AnyDown")
        button:SetAttribute("useOnKeyDown", true)
        button:SetAttribute("type", "equipmentset")
        buttons[id] = button
    end
    return buttons[id]
end

function ns.applyKeys()
    if not ns.db() then return end
    if InCombatLockdown() then
        pending = true
        return
    end
    pending = false
    ClearOverrideBindings(owner)
    for id, key in pairs(ns.db().keys) do
        local name = ns.setInfo(id)
        if name then
            local button = buttonFor(id)
            button:SetAttribute("equipmentset", name)
            SetOverrideBindingClick(owner, true, key, button:GetName())
        end
    end
end

-- key nil removes it. A key already used by another set moves over.
function ns.setKey(id, key)
    local keys = ns.db().keys
    for other, used in pairs(keys) do
        if used == key then keys[other] = nil end
    end
    keys[id] = key
    ns.applyKeys()
end

function ns.keyOf(id)
    return ns.db().keys[id]
end

function ns.keyText(key)
    return key and (GetBindingText and GetBindingText(key) or key)
end

-- What the key does in the game when no set uses it, or nil.
function ns.keyConflict(key)
    local action = GetBindingAction(key)
    if not action or action == "" then return nil end
    return GetBindingName and GetBindingName(action) or action
end

for _, event in ipairs({ "PLAYER_LOGIN", "EQUIPMENT_SETS_CHANGED", "PLAYER_REGEN_ENABLED" }) do
    owner:RegisterEvent(event)
end
owner:SetScript("OnEvent", function(_, event)
    if event ~= "PLAYER_REGEN_ENABLED" or pending then ns.applyKeys() end
end)
