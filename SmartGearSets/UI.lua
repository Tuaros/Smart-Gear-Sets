-- UI.lua: the hover list on gear slots and the situation button on each set.
local ADDON, ns = ...

-- Hover list ------------------------------------------------------------------
-- Opens Blizzard's own flyout, the one behind the small arrow, so it looks and
-- behaves the same on Character Stats, Titles and Equipment Manager.

local CLOSE_DELAY = 0.3
local openSlot
local away = 0
local watcher = CreateFrame("Frame")
watcher:Hide()

local function overFlyout()
    local flyout = EquipmentFlyoutFrame
    -- The margin bridges the gap where the arrow sits (or would sit).
    return openSlot:IsMouseOver(4, -4, -4, 4)
        or flyout.buttonFrame:IsMouseOver(32, -32, -32, 32)
        or (flyout.NavigationFrame:IsShown() and flyout.NavigationFrame:IsMouseOver(4, -4, -4, 4))
end

watcher:SetScript("OnUpdate", function(self, elapsed)
    local flyout = EquipmentFlyoutFrame
    if not flyout:IsShown() or flyout.button ~= openSlot then
        openSlot = nil
        self:Hide()
        return
    end
    away = overFlyout() and 0 or away + elapsed
    if away >= CLOSE_DELAY then flyout:Hide() end
end)

local function hasChoices(slotID)
    local items = {}
    GetInventoryItemsForSlot(slotID, items)
    for location in pairs(items) do
        if location - slotID ~= ITEM_INVENTORY_LOCATION_PLAYER then return true end
    end
    -- While you edit a set the list also holds "ignore this slot".
    local pane = PaperDollFrame.EquipmentManagerPane
    return pane:IsShown() and pane.selectedSetID ~= nil
end

local function onSlotEnter(slot)
    local db = ns.db()
    if not (db and db.hover) or GetCursorInfo() then return end
    if InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() then return end
    local slotID = slot:GetID()
    if InCombatLockdown() and not (INVSLOTS_EQUIPABLE_IN_COMBAT and INVSLOTS_EQUIPABLE_IN_COMBAT[slotID]) then
        return
    end
    local flyout = EquipmentFlyoutFrame
    if flyout:IsShown() and flyout.button == slot and slot.popoutButton.flyoutLocked then return end
    if not hasChoices(slotID) then
        if openSlot then flyout:Hide() end
        return
    end
    slot.popoutButton.flyoutLocked = true
    EquipmentFlyout_Show(slot)
    if not flyout:IsShown() then return end
    EquipmentFlyoutPopoutButton_RefreshVisualState(slot.popoutButton)
    -- Same place Blizzard moves the tooltip to, so it does not cover the list.
    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint("BOTTOMLEFT", flyout.buttonFrame, "BOTTOMRIGHT", 6, -6)
    openSlot, away = slot, 0
    watcher:Show()
end

local slots = {}
for _, name in ipairs({ "Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist", "Hands",
    "Waist", "Legs", "Feet", "Finger0", "Finger1", "Trinket0", "Trinket1", "MainHand", "SecondaryHand", "Ranged" }) do
    local slot = _G["Character" .. name .. "Slot"]
    if slot and slot.popoutButton then
        slots[#slots + 1] = slot
        slot:HookScript("OnEnter", onSlotEnter)
    end
end

-- The list opens by itself, so the arrows are only shown while hover is off.
local function arrowsHidden()
    local db = ns.db()
    return db and db.hover and not (InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled())
end

local arrows = {}
local function refreshArrows()
    local show = PaperDollFrame.EquipmentManagerPane:IsShown() and not arrowsHidden()
    for _, arrow in ipairs(arrows) do arrow:SetShown(show) end
end

for _, slot in ipairs(slots) do
    local arrow = slot.popoutButton
    arrows[#arrows + 1] = arrow
    arrow:HookScript("OnShow", function(self) if arrowsHidden() then self:Hide() end end)
end

-- Leave "Place In Bags" out of the list.
local settings = PaperDollItemsFrame.flyoutSettings
local addSpecialEntries = settings.postGetItemsFunc
settings.postGetItemsFunc = function(slot, locations, count)
    count = addSpecialEntries(slot, locations, count)
    for i = #locations, 1, -1 do
        if locations[i] == EQUIPMENTFLYOUT_PLACEINBAGS_LOCATION then
            table.remove(locations, i)
            count = count - 1
        end
    end
    return count
end

-- Situation button --------------------------------------------------------------

local function refreshButton(button)
    local list = ns.situationsOf(button:GetParent().setID)
    local first = list[1]
    if first then button.icon:SetTexture(first.icon) end
    button.icon:SetShown(first ~= nil)
    button.ring:SetShown(first ~= nil)
    button.plus:SetShown(first == nil)
    button.count:SetText(#list > 1 and #list or "")
end

local function refreshAll()
    PaperDollFrame.EquipmentManagerPane.ScrollBox:ForEachFrame(function(row)
        if row.smartGearButton then refreshButton(row.smartGearButton) end
    end)
end

local function openMenu(button)
    local id = button:GetParent().setID
    local setName = ns.setInfo(id)
    if not setName then return end
    MenuUtil.CreateContextMenu(button, function(_, root)
        root:CreateTitle("Wear \"" .. setName .. "\" when:")
        for _, s in ipairs(ns.situations) do
            local owner = ns.db().assign[s.key]
            local ownerName = owner ~= nil and owner ~= id and ns.setInfo(owner)
            local label = "|T" .. s.icon .. ":16|t " .. s.label
            if ownerName then label = label .. " |cff999999(now " .. ownerName .. ")|r" end
            root:CreateCheckbox(label,
                function() return ns.db().assign[s.key] == id end,
                function() ns.toggle(id, s.key) refreshAll() end)
        end
        root:CreateRadio("Manual only",
            function() return #ns.situationsOf(id) == 0 end,
            function() ns.manualOnly(id) refreshAll() end)
        root:CreateDivider()
        root:CreateCheckbox("Automatic swapping (all sets)",
            function() return ns.db().enabled end,
            function() ns.db().enabled = not ns.db().enabled ns.schedule() end)
        root:CreateCheckbox("Show items on hover",
            function() return ns.db().hover end,
            function() ns.db().hover = not ns.db().hover refreshArrows() end)
        root:CreateCheckbox("Tiles on the stats page",
            function() return ns.db().tiles end,
            function() ns.db().tiles = not ns.db().tiles ns.applyStats() end)
    end)
end

local function showTooltip(button)
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetText("Smart Gear Sets")
    local list = ns.situationsOf(button:GetParent().setID)
    if #list == 0 then GameTooltip:AddLine("Manual only", 1, 1, 1) end
    for _, s in ipairs(list) do GameTooltip:AddLine("Automatic: " .. s.label, 0.3, 1, 0.3) end
    if not ns.db().enabled then GameTooltip:AddLine("Automatic swapping is off", 1, 0.3, 0.3) end
    GameTooltip:AddLine("Click to choose", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function addButton(row)
    local button = CreateFrame("Button", nil, row)
    button:SetSize(18, 18)
    -- Level with the tick, between the set name and the tick.
    button:SetPoint("CENTER", row, "LEFT", 136, 0)
    -- Assigned: round icon in the same gold ring Blizzard uses on this row.
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local mask = button:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(button.icon)
    button.icon:AddMaskTexture(mask)
    button.ring = button:CreateTexture(nil, "OVERLAY")
    button.ring:SetAtlas("equipmentmanager-spec-border", true)
    button.ring:SetPoint("CENTER")
    -- Manual only: a faint plus, which lights up under the mouse.
    button.plus = button:CreateTexture(nil, "ARTWORK")
    button.plus:SetAtlas("UI-Character-Info-Icon-Add")
    button.plus:SetSize(12, 12)
    button.plus:SetPoint("CENTER")
    button.plus:SetDesaturated(true)
    button.plus:SetAlpha(0.4)
    button.count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    button.count:SetPoint("BOTTOMRIGHT", 4, -4)
    button:SetScript("OnClick", openMenu)
    button:SetScript("OnEnter", function(self)
        self.plus:SetDesaturated(false)
        self.plus:SetAlpha(1)
        showTooltip(self)
    end)
    button:SetScript("OnLeave", function(self)
        self.plus:SetDesaturated(true)
        self.plus:SetAlpha(0.4)
        GameTooltip:Hide()
    end)
    row.text:SetWidth(68) -- keep long set names clear of the button
    row.smartGearButton = button
end

hooksecurefunc("PaperDollEquipmentManagerPane_InitButton", function(row)
    if not row.smartGearButton then addButton(row) end
    refreshButton(row.smartGearButton)
end)

-- Slash command -----------------------------------------------------------------

SLASH_SMARTGEARSETS1 = "/sgs"
SLASH_SMARTGEARSETS2 = "/smartgearsets"
SlashCmdList.SMARTGEARSETS = function(text)
    local db = ns.db()
    local command = (text or ""):lower():match("^%s*(%S*)")
    if command == "auto" then
        db.enabled = not db.enabled
        ns.schedule()
    elseif command == "hover" then
        db.hover = not db.hover
        refreshArrows()
    elseif command == "stats" then
        db.tiles = not db.tiles
        ns.applyStats()
    end
    ns.say("automatic swapping is " .. (db.enabled and "ON" or "OFF") .. ", hover list is "
        .. (db.hover and "ON" or "OFF") .. ", stat tiles are " .. (db.tiles and "ON" or "OFF")
        .. ".  Switch them with  /sgs auto,  /sgs hover  and  /sgs stats.")
    for _, s in ipairs(ns.situations) do
        local name = ns.setInfo(db.assign[s.key])
        if name then print("   " .. s.label .. ": " .. name) end
    end
end
