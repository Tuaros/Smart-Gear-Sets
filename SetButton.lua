-- SetButton.lua: one button on the screen for your Equipment Manager sets.
-- A set picked in combat goes on when the fight ends (see Swap.lua).
local ADDON, ns = ...
local Sets = C_EquipmentSet

local DEFAULT_ICON = "Interface\\Icons\\INV_Chest_Plate04"

local sets = ns.newGroup({ key = "sets", label = "Sets", x = -60, y = -180 })

local function findSets()
    local list = {}
    for _, id in ipairs(Sets.GetEquipmentSetIDs() or {}) do
        local name, icon = Sets.GetEquipmentSetInfo(id)
        if name then list[#list + 1] = { id = id, name = name, icon = icon } end
    end
    return list
end

local launcher = sets:addLauncher("Set", {
    find = findSets,
    setup = function(choice, entry)
        choice:SetAttribute("type", "equipmentset")
        choice:SetAttribute("equipmentset", entry.name)
        if not choice.key then
            choice.key = choice:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
            choice.key:SetPoint("TOPRIGHT", -1, -2)
            choice.key:SetPoint("TOPLEFT", 1, -2) -- both sides: a long key is cut off, not spilled
            choice.key:SetJustifyH("RIGHT")
            choice.key:SetWordWrap(false)
        end
    end,
    isWorn = function(entry)
        local _, isEquipped = ns.setInfo(entry.id)
        return isEquipped
    end,
    -- The set you wear, or the one you wore last.
    icon = function()
        local _, icon
        if ns.db().state.lastSet ~= nil then _, icon = Sets.GetEquipmentSetInfo(ns.db().state.lastSet) end
        return icon or DEFAULT_ICON
    end,
    tooltip = function(entry)
        GameTooltip:SetEquipmentSet(entry.id)
        local key = ns.keyText(ns.keyOf(entry.id))
        if key then GameTooltip:AddLine("Key: " .. key, 1, 1, 1) end
        for _, item in ipairs(ns.missingItems(entry.id)) do
            GameTooltip:AddLine("Missing: " .. item, 1, 0.3, 0.3)
        end
        if ns.pendingSet() == entry.id then
            GameTooltip:AddLine(InCombatLockdown() and "Waiting for the end of combat" or "Going on now", 0.3, 1, 0.3)
        elseif InCombatLockdown() then
            GameTooltip:AddLine("Goes on after combat", 0.6, 0.6, 0.6)
        end
    end,
    -- The set that is on its way, in the corner.
    onLook = function(self)
        for _, choice in ipairs(self.choices) do
            if choice.id ~= nil then choice.key:SetText(ns.shortKeyText(ns.keyOf(choice.id)) or "") end
        end
        local id = ns.pendingSet()
        local name, icon
        if id ~= nil then name, icon = Sets.GetEquipmentSetInfo(id) end
        self.waiting:SetShown(name ~= nil)
        if name then self.waiting.icon:SetTexture(icon or DEFAULT_ICON) end
    end,
})
launcher.waiting = ns.addWaitingIcon(launcher.button)

function ns.onSetChanged() sets:refreshLook() end
