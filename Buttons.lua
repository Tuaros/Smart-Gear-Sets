-- Buttons.lua: the shared part of all buttons on the screen. Each group (weapons,
-- sets, trinkets) has one or two buttons that open a list, can be moved in Edit
-- Mode and is refreshed when your gear changes.
-- Secure buttons can't be rebuilt in combat, so each list always holds the worn
-- items too: whatever you swap in a fight, everything already has its button.
local ADDON, ns = ...

local ICON, PITCH, PER_ROW = 37, 46, 4
local QUESTION_MARK = 134400

local groups = {}
local editing = false

local Group = {}
Group.__index = Group

function Group:settings() return ns.db()[self.key] end

local function dress(button)
    button.frame = button:CreateTexture(nil, "BACKGROUND")
    button.frame:SetAtlas("UI-Character-Info-GearSlot", true)
    button.frame:SetPoint("CENTER")
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
end

local allLaunchers = {}

local function knowOther(launcher, list)
    launcher.others = launcher.others + 1
    SecureHandlerSetFrameRef(launcher.button, "other" .. launcher.others, list)
    launcher.button:SetAttribute("others", launcher.others)
end

-- options: key (its settings), label, x and y (where it starts), choosable (Shift
-- picks what the list shows)
function ns.newGroup(options)
    local group = setmetatable(options, Group)
    group.launchers, group.choosing, group.pending, group.moving = {}, false, false, false
    groups[#groups + 1] = group
    return group
end

-- A button on the screen with its list. What a group provides:
--   find()            the entries: { id, icon, ... }
--   setup(choice)     secure attributes of one entry (choice.entry)
--   isWorn(entry)     whether to highlight it
--   icon()            what the button itself shows
--   tooltip(entry)    fills GameTooltip
--   template          more secure templates for the button, optional
function Group:addLauncher(name, launcher)
    local list = CreateFrame("Frame", "SmartGearSets" .. name .. "List", UIParent, "SecureHandlerBaseTemplate")
    list:SetFrameStrata("DIALOG")
    list:EnableMouse(true)
    list:SetClampedToScreen(true)
    list:Hide()

    local template = "SecureHandlerEnterLeaveTemplate"
    if launcher.template then template = launcher.template .. "," .. template end
    local button = CreateFrame("Button", "SmartGearSets" .. name .. "Button", UIParent, template)
    button:SetSize(ICON, ICON)
    button:SetFrameStrata("MEDIUM")
    button:RegisterForDrag("LeftButton")
    button:Hide()
    dress(button)
    SecureHandlerSetFrameRef(button, "list", list)
    -- Every button knows the lists of all the others, so that only one is open.
    allLaunchers[#allLaunchers + 1] = { button = button, list = list, others = 0 }
    local mine = allLaunchers[#allLaunchers]
    for i = 1, #allLaunchers - 1 do
        knowOther(allLaunchers[i], list)
        knowOther(mine, allLaunchers[i].list)
    end
    button:SetAttribute("_onenter", [[
        -- A list stays open for a moment after the mouse leaves. Going to the next
        -- button must not show both on top of each other.
        for i = 1, self:GetAttribute("others") or 0 do
            self:GetFrameRef("other" .. i):Hide()
        end
        local list = self:GetFrameRef("list")
        if (self:GetAttribute("choices") or 0) > 0 and not self:GetAttribute("editing") then
            list:Show()
            list:RegisterAutoHide(0.3)
            list:AddToAutoHide(self)
        end
    ]])

    local first = self.launchers[1]
    if first then
        button:SetPoint("LEFT", self.launchers[#self.launchers].button, "RIGHT", PITCH - ICON, 0)
    else
        button:SetClampedToScreen(true)
        button:SetMovable(true)
        self.glow = button:CreateTexture(nil, "OVERLAY")
        self.glow:SetPoint("TOPLEFT", -8, 8)
        self.glow:SetPoint("BOTTOMRIGHT", 8, -8)
        self.glow:SetColorTexture(0.2, 0.6, 1, 0.35)
        self.glow:Hide()
        self.hint = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        self.hint:SetPoint("TOP", button, "BOTTOM", 0, -10)
        self.hint:SetText(self.label)
        self.hint:Hide()
    end

    button:SetScript("OnDragStart", function() self:startMoving() end)
    button:SetScript("OnDragStop", function() self:stopMoving() end)
    button:HookScript("OnMouseUp", function(_, mouseButton)
        if mouseButton == "RightButton" then ns.openSettings() end
    end)
    list:HookScript("OnShow", function() self:updateChoosing() end)
    list:HookScript("OnHide", function() self:updateChoosing() end)

    launcher.button, launcher.list, launcher.choices = button, list, {}
    self.launchers[#self.launchers + 1] = launcher
    return launcher
end

-- List -----------------------------------------------------------------------------------

function Group:onChoiceClick(choice, mouseButton)
    if self.choosable and IsShiftKeyDown() then
        if InCombatLockdown() then
            ns.say("choose what the list shows after combat.")
            return
        end
        local hidden = self:settings().hidden
        hidden[choice.id] = not hidden[choice.id] or nil
        self:refresh()
    elseif self.onPick then
        self.onPick(choice.entry, mouseButton)
    end
end

function Group:newChoice(launcher)
    local choice = CreateFrame("Button", nil, launcher.list, "SecureActionButtonTemplate")
    choice:SetSize(ICON, ICON)
    choice:RegisterForClicks("AnyUp")
    choice:SetAttribute("useOnKeyDown", false)
    if self.choosable then
        choice:SetAttribute("shift-type1", "") -- with Shift the click never equips
        choice:SetAttribute("shift-type2", "")
    end
    choice:SetScript("PostClick", function(clicked, mouseButton) self:onChoiceClick(clicked, mouseButton) end)
    dress(choice)
    choice.worn = choice:CreateTexture(nil, "OVERLAY")
    choice.worn:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    choice.worn:SetBlendMode("ADD")
    choice.worn:SetSize(ICON * 1.75, ICON * 1.75)
    choice.worn:SetPoint("CENTER")
    choice:HookScript("OnEnter", function(hovered)
        GameTooltip:SetOwner(hovered, "ANCHOR_RIGHT")
        launcher.tooltip(hovered.entry)
        if self.choosable then
            GameTooltip:AddLine(self.choosing and "Click to show or hide this item"
                or "Hold Shift to choose what is shown", 0.6, 0.6, 0.6)
        end
        GameTooltip:Show()
    end)
    choice:HookScript("OnLeave", function() GameTooltip:Hide() end)
    return choice
end

-- Icons and the "worn" glow are not protected, so this also runs in combat.
function Group:refreshLook()
    for _, launcher in ipairs(self.launchers) do
        launcher.button.icon:SetTexture(launcher.icon())
        for _, choice in ipairs(launcher.choices) do
            if choice.id ~= nil then choice.worn:SetShown(launcher.isWorn(choice.entry) and true or false) end
        end
        if launcher.onLook then launcher.onLook(launcher) end
    end
end

-- The list grows upwards: the first row sits right above the button. Only when
-- there is no room above it does it open below and grow downwards.
function Group:placeList(launcher)
    local count = launcher.count or 0
    local columns = math.max(1, math.min(count, PER_ROW))
    local rows = math.max(1, math.ceil(count / PER_ROW))
    local list, anchor = launcher.list, self.launchers[1].button
    local height = rows * PITCH
    list:SetSize(columns * PITCH, height)
    list:ClearAllPoints()
    local top = anchor:GetTop()
    local room = top and UIParent:GetHeight() * UIParent:GetEffectiveScale() / anchor:GetEffectiveScale() - top
    local up = not room or room >= height + 4
    if up then
        list:SetPoint("BOTTOM", launcher.button, "TOP", 0, 4)
    else
        list:SetPoint("TOP", launcher.button, "BOTTOM", 0, -4)
    end
    local corner, direction = up and "BOTTOMLEFT" or "TOPLEFT", up and 1 or -1
    for i = 1, count do
        local choice = launcher.choices[i]
        choice:ClearAllPoints()
        choice:SetPoint(corner, ((i - 1) % PER_ROW) * PITCH + (PITCH - ICON) / 2,
            direction * (math.floor((i - 1) / PER_ROW) * PITCH + (PITCH - ICON) / 2))
    end
end

function Group:fill(launcher)
    local entries, count = launcher.find(), 0
    for _, entry in ipairs(entries) do
        local hidden = self.choosable and self:settings().hidden[entry.id]
        if self.choosing or not hidden then
            count = count + 1
            local choice = launcher.choices[count] or self:newChoice(launcher)
            launcher.choices[count] = choice
            choice.id, choice.entry = entry.id, entry
            choice.icon:SetTexture(entry.icon or QUESTION_MARK)
            choice.icon:SetDesaturated(hidden and true or false)
            choice.icon:SetAlpha(hidden and 0.35 or 1)
            launcher.setup(choice, entry)
            choice:Show()
        end
    end
    for i = count + 1, #launcher.choices do
        launcher.choices[i].id = nil
        launcher.choices[i]:Hide()
    end
    launcher.count, launcher.total = count, #entries
    -- Counts hidden ones too: with all hidden, the list must still open for Shift.
    launcher.button:SetAttribute("choices", #entries)
    self:placeList(launcher)
end

function Group:refresh()
    if not ns.db() then return end
    if InCombatLockdown() then
        self.pending = true
        self:refreshLook()
        return
    end
    self.pending = false
    local shown = self:settings().shown
    for _, launcher in ipairs(self.launchers) do
        self:fill(launcher)
        if launcher.setShown then
            launcher.setShown(shown and launcher.total > 0)
        else
            launcher.button:SetShown(shown)
        end
        if not shown then launcher.list:Hide() end
    end
    self:refreshLook()
end

-- Holding Shift ------------------------------------------------------------------------------

function Group:updateChoosing()
    if not self.choosable then return end
    local open = false
    for _, launcher in ipairs(self.launchers) do open = open or launcher.list:IsShown() end
    local want = open and IsShiftKeyDown() and not InCombatLockdown() or false
    if want ~= self.choosing then
        self.choosing = want
        self:refresh()
    end
end

-- Moving, only in Edit Mode ---------------------------------------------------------------------

function Group:applyPosition()
    -- After a reload in the middle of a fight this has to wait.
    self.unplaced = InCombatLockdown()
    if self.unplaced then return end
    local at, button = self:settings().position, self.launchers[1].button
    button:ClearAllPoints()
    if at then
        button:SetPoint(at[1], UIParent, at[2], at[3], at[4])
    else
        button:SetPoint("CENTER", UIParent, "CENTER", self.x, self.y)
    end
end

function Group:startMoving()
    if not editing or InCombatLockdown() then return end
    self.moving = true
    self.launchers[1].button:StartMoving()
end

function Group:stopMoving()
    if not self.moving then return end
    self.moving = false
    local button = self.launchers[1].button
    button:StopMovingOrSizing()
    button:SetUserPlaced(false)
    local point, _, relative, x, y = button:GetPoint(1)
    self:settings().position = { point, relative, x, y }
    for _, launcher in ipairs(self.launchers) do self:placeList(launcher) end
end

local function setEditing(on)
    editing = on
    for _, group in ipairs(groups) do
        if not on then group:stopMoving() end
        group.glow:SetShown(on)
        group.hint:SetShown(on)
        if not InCombatLockdown() then
            for _, launcher in ipairs(group.launchers) do
                launcher.button:SetAttribute("editing", on)
                launcher.button:SetFrameStrata(on and "HIGH" or "MEDIUM")
                if launcher.onEditing then launcher.onEditing(launcher, on) end
                if on then launcher.list:Hide() end
            end
        end
    end
end

EventRegistry:RegisterCallback("EditMode.Enter", function() setEditing(true) end, groups)
EventRegistry:RegisterCallback("EditMode.Exit", function() setEditing(false) end, groups)

-- For the settings menu --------------------------------------------------------------------------

function ns.toggleGroup(key)
    if InCombatLockdown() then
        ns.say("buttons can be shown or hidden after combat.")
        return
    end
    for _, group in ipairs(groups) do
        if group.key == key then
            group:settings().shown = not group:settings().shown
            group:refresh()
        end
    end
end

function ns.resetPositions()
    if InCombatLockdown() then return end
    for _, group in ipairs(groups) do
        group:settings().position = nil
        group:applyPosition()
        group:refresh()
    end
end

-- A small pulsing icon in the top right corner: this is on its way.
function ns.addWaitingIcon(button, parent)
    local waiting = CreateFrame("Frame", nil, parent or button)
    waiting:SetSize(20, 20)
    waiting:SetPoint("TOPRIGHT", button, "TOPRIGHT", 6, 6)
    waiting:SetFrameLevel(button:GetFrameLevel() + 5)
    local edge = waiting:CreateTexture(nil, "BACKGROUND")
    edge:SetPoint("TOPLEFT", -1, 1)
    edge:SetPoint("BOTTOMRIGHT", 1, -1)
    edge:SetColorTexture(1, 0.82, 0.2, 1)
    waiting.icon = waiting:CreateTexture(nil, "ARTWORK")
    waiting.icon:SetAllPoints()
    waiting.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local pulse = waiting:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.35)
    fade:SetDuration(0.6)
    waiting:SetScript("OnShow", function() pulse:Play() end)
    waiting:SetScript("OnHide", function() pulse:Stop() end)
    waiting:Hide()
    return waiting
end

-- Shared by the weapon and trinket lists: what you wear or carry for these slots,
-- from the same source as the character window.
function ns.findItems(slots)
    local seen, list = {}, {}
    for _, slot in ipairs(slots) do
        local items = {}
        GetInventoryItemsForSlot(slot, items)
        for location, item in pairs(items) do
            local id = tonumber(item) or C_Item.GetItemInfoInstant(item)
            if id and not seen[id] and not EquipmentManager_GetLocationData(location).isBank then
                seen[id] = true
                list[#list + 1] = { id = id, slot = slot, icon = C_Item.GetItemIconByID(id) }
            end
        end
    end
    -- A fixed order, so each item keeps its place.
    table.sort(list, function(a, b)
        if a.slot ~= b.slot then return a.slot < b.slot end
        return a.id < b.id
    end)
    return list
end

-- Events --------------------------------------------------------------------------------------------

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED",
    "EQUIPMENT_SETS_CHANGED", "EQUIPMENT_SWAP_FINISHED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
    "MODIFIER_STATE_CHANGED" }) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event)
    if not ns.db() then return end
    if event == "PLAYER_REGEN_ENABLED" then setEditing(editing) end
    for _, group in ipairs(groups) do
        if event == "MODIFIER_STATE_CHANGED" then
            group:updateChoosing()
        elseif event == "PLAYER_REGEN_DISABLED" then
            -- Fires just before the lockdown: last chance to tidy up.
            group:stopMoving()
            if group.choosing then
                group.choosing = false
                group:refresh()
            end
        elseif event == "PLAYER_REGEN_ENABLED" then
            if group.unplaced then group:applyPosition() end
            if group.pending then group:refresh() end
            group:updateChoosing()
        else
            if event == "PLAYER_LOGIN" then group:applyPosition() end
            group:refresh()
        end
    end
end)
