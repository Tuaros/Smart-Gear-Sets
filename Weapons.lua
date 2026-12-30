-- Weapons.lua: movable buttons on the screen that open your weapons.
-- One for the main hand and relic, and a second for the off hand that shows
-- up by itself while you do not hold a two-hander.
-- Weapons may be swapped in combat, but only by secure buttons, and those can't
-- be rebuilt there. So each list always holds the worn items too: whatever you
-- swap in a fight, everything you need already has its button.
local ADDON, ns = ...

local ICON, PITCH, PER_ROW = 37, 46, 6
local MAIN_HAND, OFF_HAND, RANGED = 16, 17, 18
local QUESTION_MARK = 134400

local function settings() return ns.db().weapons end

local function dress(button)
    button.frame = button:CreateTexture(nil, "BACKGROUND")
    button.frame:SetAtlas("UI-Character-Info-GearSlot", true)
    button.frame:SetPoint("CENTER")
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
end

-- Buttons on the screen and their lists ----------------------------------------------

local launchers = {}

local function newLauncher(suffix, icon, slots)
    local list = CreateFrame("Frame", "SmartGearSets" .. suffix .. "List", UIParent, "SecureHandlerBaseTemplate")
    list:SetFrameStrata("DIALOG")
    list:EnableMouse(true)
    list:SetClampedToScreen(true)
    list:Hide()

    local button = CreateFrame("Button", "SmartGearSets" .. suffix .. "Button", UIParent, "SecureHandlerEnterLeaveTemplate")
    button:SetSize(ICON, ICON)
    button:SetFrameStrata("MEDIUM")
    button:RegisterForDrag("LeftButton")
    button:Hide()
    dress(button)
    SecureHandlerSetFrameRef(button, "list", list)
    button:SetAttribute("_onenter", [[
        local list = self:GetFrameRef("list")
        if (self:GetAttribute("choices") or 0) > 0 and not self:GetAttribute("editing") then
            list:Show()
            list:RegisterAutoHide(0.3)
            list:AddToAutoHide(self)
        end
    ]])
    local launcher = { button = button, list = list, slots = slots, emptyIcon = icon, choices = {} }
    launchers[#launchers + 1] = launcher
    return launcher
end

local main = newLauncher("Weapon", "Interface\\PaperDoll\\UI-PaperDoll-Slot-MainHand", { MAIN_HAND, RANGED })
local off = newLauncher("OffHand", "Interface\\PaperDoll\\UI-PaperDoll-Slot-SecondaryHand", { OFF_HAND })
main.button:SetClampedToScreen(true)
main.button:SetMovable(true)
off.button:SetPoint("LEFT", main.button, "RIGHT", PITCH - ICON, 0)

-- The game itself checks this, so the off-hand button also comes and goes in combat.
local OFF_HAND_RULE = ("[equipped:%s] hide; show"):format(INVTYPE_2HWEAPON or "Two-Hand")
local offHandRuleOn

local function setOffHandRule(on)
    if on == offHandRuleOn then return end
    offHandRuleOn = on
    if on then
        RegisterStateDriver(off.button, "visibility", OFF_HAND_RULE)
    else
        UnregisterStateDriver(off.button, "visibility")
        off.button:Hide()
    end
end

-- Weapons --------------------------------------------------------------------------------

-- What you wear or carry for these slots, from the same source as the character window.
local function findWeapons(slots)
    local seen, list = {}, {}
    for _, slot in ipairs(slots) do
        local items = {}
        GetInventoryItemsForSlot(slot, items)
        for location, item in pairs(items) do
            local id = tonumber(item) or C_Item.GetItemInfoInstant(item)
            if id and not seen[id] and not EquipmentManager_GetLocationData(location).isBank then
                seen[id] = true
                list[#list + 1] = { id = id, slot = slot }
            end
        end
    end
    -- A fixed order, so each weapon keeps its place.
    table.sort(list, function(a, b)
        if a.slot ~= b.slot then return a.slot < b.slot end
        return a.id < b.id
    end)
    return list
end

local choosing = false -- Shift is held: show everything, a click shows or hides
local pending = false
local refresh

local function onChoiceClick(self)
    if not IsShiftKeyDown() then return end
    if InCombatLockdown() then
        ns.say("choose your weapons after combat.")
        return
    end
    local hidden = settings().hidden
    hidden[self.id] = not hidden[self.id] or nil
    refresh()
end

local function newChoice(launcher)
    local button = CreateFrame("Button", nil, launcher.list, "SecureActionButtonTemplate")
    button:SetSize(ICON, ICON)
    button:RegisterForClicks("AnyUp")
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("type", "macro")
    button:SetAttribute("shift-type1", "") -- with Shift the click never equips
    button:SetAttribute("shift-type2", "")
    button:SetScript("PostClick", onChoiceClick)
    dress(button)
    button.worn = button:CreateTexture(nil, "OVERLAY")
    button.worn:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    button.worn:SetBlendMode("ADD")
    button.worn:SetSize(ICON * 1.75, ICON * 1.75)
    button.worn:SetPoint("CENTER")
    button:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(self.id)
        GameTooltip:AddLine(choosing and "Click to show or hide this item" or "Hold Shift to choose what is shown", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    button:HookScript("OnLeave", function() GameTooltip:Hide() end)
    return button
end

-- Icons and the "worn" glow are not protected, so this also runs in combat.
local function refreshLook()
    for _, launcher in ipairs(launchers) do
        launcher.button.icon:SetTexture(GetInventoryItemTexture("player", launcher.slots[1]) or launcher.emptyIcon)
        for _, choice in ipairs(launcher.choices) do
            if choice.id then
                choice.worn:SetShown(GetInventoryItemID("player", choice.slot) == choice.id)
            end
        end
    end
end

local function placeList(launcher)
    local count = launcher.count or 0
    local columns = math.max(1, math.min(count, PER_ROW))
    local rows = math.max(1, math.ceil(count / PER_ROW))
    local list, button = launcher.list, main.button
    list:SetSize(columns * PITCH, rows * PITCH)
    list:ClearAllPoints()
    -- Open away from the nearest screen edge.
    local _, y = button:GetCenter()
    if y and y * button:GetEffectiveScale() > UIParent:GetHeight() * UIParent:GetEffectiveScale() / 2 then
        list:SetPoint("TOP", launcher.button, "BOTTOM", 0, -4)
    else
        list:SetPoint("BOTTOM", launcher.button, "TOP", 0, 4)
    end
end

local function fillLauncher(launcher)
    local weapons, count = findWeapons(launcher.slots), 0
    for _, weapon in ipairs(weapons) do
        local hidden = settings().hidden[weapon.id]
        if choosing or not hidden then
            count = count + 1
            local choice = launcher.choices[count] or newChoice(launcher)
            launcher.choices[count] = choice
            choice.id, choice.slot = weapon.id, weapon.slot
            choice.icon:SetTexture(C_Item.GetItemIconByID(weapon.id) or QUESTION_MARK)
            choice.icon:SetDesaturated(hidden and true or false)
            choice.icon:SetAlpha(hidden and 0.35 or 1)
            choice:SetAttribute("macrotext", ("/equipslot %d item:%d"):format(weapon.slot, weapon.id))
            choice:ClearAllPoints()
            choice:SetPoint("TOPLEFT", ((count - 1) % PER_ROW) * PITCH + (PITCH - ICON) / 2,
                -math.floor((count - 1) / PER_ROW) * PITCH - (PITCH - ICON) / 2)
            choice:Show()
        end
    end
    for i = count + 1, #launcher.choices do
        launcher.choices[i].id = nil
        launcher.choices[i]:Hide()
    end
    launcher.count = count
    -- Counts hidden ones too: with all hidden, the list must still open for Shift.
    launcher.button:SetAttribute("choices", #weapons)
    placeList(launcher)
    return #weapons
end

refresh = function()
    if not ns.db() then return end
    if InCombatLockdown() then
        pending = true
        refreshLook()
        return
    end
    pending = false
    fillLauncher(main)
    local offHandItems = fillLauncher(off)
    local shown = settings().shown
    main.button:SetShown(shown)
    setOffHandRule(shown and offHandItems > 0)
    if not shown then
        main.list:Hide()
        off.list:Hide()
    end
    refreshLook()
end

-- Holding Shift ----------------------------------------------------------------------------

local function updateChoosing()
    local open = main.list:IsShown() or off.list:IsShown()
    local want = open and IsShiftKeyDown() and not InCombatLockdown() or false
    if want ~= choosing then
        choosing = want
        refresh()
    end
end

for _, launcher in ipairs(launchers) do
    launcher.list:HookScript("OnShow", updateChoosing)
    launcher.list:HookScript("OnHide", updateChoosing)
end

-- Moving, only in Edit Mode -------------------------------------------------------------------

local editing = false

local glow = main.button:CreateTexture(nil, "OVERLAY")
glow:SetPoint("TOPLEFT", -8, 8)
glow:SetPoint("BOTTOMRIGHT", 8, -8)
glow:SetColorTexture(0.2, 0.6, 1, 0.35)
glow:Hide()
local hint = main.button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
hint:SetPoint("TOP", main.button, "BOTTOM", 0, -10)
hint:SetText("Weapons: drag to move")
hint:Hide()

local function applyPosition()
    local at = settings().position
    main.button:ClearAllPoints()
    if at then
        main.button:SetPoint(at[1], UIParent, at[2], at[3], at[4])
    else
        main.button:SetPoint("CENTER", UIParent, "CENTER", 0, -180)
    end
end

local moving = false

local function startMoving()
    if not editing or InCombatLockdown() then return end
    moving = true
    main.button:StartMoving()
end

local function stopMoving()
    if not moving then return end
    moving = false
    main.button:StopMovingOrSizing()
    main.button:SetUserPlaced(false)
    local point, _, relative, x, y = main.button:GetPoint(1)
    settings().position = { point, relative, x, y }
    for _, launcher in ipairs(launchers) do placeList(launcher) end
end

local function setEditing(on)
    if not on then stopMoving() end
    editing = on
    glow:SetShown(on)
    hint:SetShown(on)
    if InCombatLockdown() then return end
    for _, launcher in ipairs(launchers) do
        launcher.button:SetAttribute("editing", on)
        launcher.button:SetFrameStrata(on and "HIGH" or "MEDIUM")
        if on then launcher.list:Hide() end
    end
end

EventRegistry:RegisterCallback("EditMode.Enter", function() setEditing(true) end, main)
EventRegistry:RegisterCallback("EditMode.Exit", function() setEditing(false) end, main)

for _, launcher in ipairs(launchers) do
    launcher.button:SetScript("OnDragStart", startMoving)
    launcher.button:SetScript("OnDragStop", stopMoving)
    launcher.button:HookScript("OnMouseUp", function(self, mouseButton)
        if mouseButton == "RightButton" then ns.openSettings(self) end
    end)
end

-- For the settings menu ------------------------------------------------------------------------

function ns.toggleWeaponButton()
    if InCombatLockdown() then
        ns.say("the weapon button can be shown or hidden after combat.")
        return
    end
    settings().shown = not settings().shown
    refresh()
end

function ns.resetWeaponPosition()
    if InCombatLockdown() then return end
    settings().position = nil
    applyPosition()
    refresh()
end

-- Events ------------------------------------------------------------------------------------------

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED",
    "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "MODIFIER_STATE_CHANGED" }) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event)
    if not ns.db() then return end
    if event == "MODIFIER_STATE_CHANGED" then
        updateChoosing()
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- Fires just before the lockdown: last chance to tidy up.
        stopMoving()
        if choosing then
            choosing = false
            refresh()
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pending then refresh() end
        setEditing(editing)
        updateChoosing()
    else
        if event == "PLAYER_LOGIN" then applyPosition() end
        refresh()
    end
end)
