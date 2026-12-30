-- Settings.lua: the settings window. Built the first time it is opened.
local ADDON, ns = ...
local Sets = C_EquipmentSet

local WIDTH, HEIGHT = 610, 520
local LEFT = 24
local window
local refreshers = {} -- brings every control in line with the saved settings

local function refresh()
    if not window or not window:IsShown() then return end
    for _, update in ipairs(refreshers) do update() end
end
ns.refreshSettings = refresh

-- Building blocks ------------------------------------------------------------------------

local function addText(page, x, y, text, font, width)
    local line = page:CreateFontString(nil, "ARTWORK", font or "GameFontHighlight")
    line:SetPoint("TOPLEFT", x, y)
    line:SetJustifyH("LEFT")
    if width then line:SetWidth(width) end
    line:SetText(text)
    return line
end

local function addHeading(page, y, text)
    addText(page, LEFT, y, text, "GameFontNormalLarge")
    local line = page:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(0.42, 0.33, 0.15, 0.9)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", LEFT, y - 20)
    line:SetPoint("TOPRIGHT", -LEFT, y - 20)
end

local function addCheck(page, x, y, label, get, toggle, note)
    local check = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    check:SetSize(26, 26)
    check:SetPoint("TOPLEFT", x, y)
    local text = check:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("LEFT", check, "RIGHT", 3, 0)
    text:SetText(label)
    check:SetHitRectInsets(0, -text:GetStringWidth() - 6, 0, 0)
    check:SetScript("OnClick", function()
        toggle()
        refresh()
    end)
    if note then addText(page, x + 29, y - 24, note, "GameFontDisableSmall", WIDTH - x - 29 - LEFT) end
    refreshers[#refreshers + 1] = function() check:SetChecked(get() and true or false) end
    return check
end

-- A checkbox for one of the plain on/off settings.
local function addOption(page, x, y, label, key, changed, note)
    return addCheck(page, x, y, label, function() return ns.db()[key] end, function()
        ns.db()[key] = not ns.db()[key]
        if changed then changed() end
    end, note)
end

local function addDropdown(parent, width, defaultText, generator)
    local dropdown = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    dropdown:SetWidth(width)
    dropdown:SetDefaultText(defaultText)
    dropdown:SetupMenu(function(_, root) generator(root) end)
    return dropdown
end

-- Page: General -----------------------------------------------------------------------------

local function buildGeneral(page)
    addHeading(page, -14, "Automatic sets")
    addOption(page, LEFT, -40, "Swap sets automatically", "enabled", ns.schedule)
    addOption(page, LEFT, -66, "Mount and swim sets only in the open world", "outdoorsOnly", ns.schedule)
    addOption(page, LEFT, -92, "Offer to save new gear to the set", "askSave", nil,
        "Asks when you replace a piece of the set you wear. Weapons and trinkets never ask.")

    addHeading(page, -144, "Character window")
    addCheck(page, LEFT, -170, "Show items when pointing at a slot",
        function() return ns.db().hover end, ns.toggleHover)
    addOption(page, LEFT, -196, "Tiles on the stats page", "tiles", ns.applyStats)
    addText(page, LEFT + 4, -230, "Spell damage to show on the stats page:")
    for i, school in ipairs(ns.schools) do
        addCheck(page, LEFT + ((i - 1) % 3) * 150, -250 - math.floor((i - 1) / 3) * 26, ns.schoolLabel(school),
            function() return ns.db().schools[school] end,
            function() ns.toggleSchool(school) end)
    end

    addHeading(page, -322, "Minimap")
    addCheck(page, LEFT, -348, "Minimap button",
        function() return ns.db().minimap.shown end, ns.toggleMinimapButton)
    addText(page, LEFT + 4, -386, "Shape of your minimap")
    local shape = addDropdown(page, 180, "", function(root)
        for _, choice in ipairs({ { "auto", "Detect automatically" }, { "round", "Round" }, { "square", "Square" } }) do
            root:CreateRadio(choice[2],
                function() return ns.db().minimap.shape == choice[1] end,
                function()
                    ns.db().minimap.shape = choice[1]
                    ns.placeMinimapButton()
                end)
        end
    end)
    shape:SetPoint("TOPLEFT", LEFT + 170, -380)
    refreshers[#refreshers + 1] = function() shape:GenerateMenu() end
end

-- Choosing a key --------------------------------------------------------------------------------

local capture

local function buildCapture()
    capture = CreateFrame("Frame", nil, window)
    capture:SetAllPoints()
    capture:SetFrameLevel(window:GetFrameLevel() + 100)
    capture:EnableKeyboard(true)
    capture:EnableMouse(true)
    capture:EnableMouseWheel(true)
    capture:Hide()
    local shade = capture:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints()
    shade:SetColorTexture(0, 0, 0, 0.85)
    capture.title = capture:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
    capture.title:SetPoint("CENTER", 0, 20)
    local help = capture:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    help:SetPoint("TOP", capture.title, "BOTTOM", 0, -12)
    help:SetText("You can add Shift, Ctrl or Alt. Esc cancels.")

    local function take(input)
        local key = GetConvertedKeyOrButton(input)
        if key == "ESCAPE" or key == "BUTTON1" or key == "BUTTON2" then
            capture:Hide()
            return
        end
        -- Shift, Ctrl and Alt alone only prepare the real key.
        if IsKeyPressIgnoredForBinding(key) then return end
        key = CreateKeyChordStringUsingMetaKeyState(key)
        local conflict = ns.keyConflict(key)
        ns.setKey(capture.set, key)
        if conflict then
            ns.say(("%s now puts on \"%s\" instead of: %s."):format(ns.keyText(key), ns.setInfo(capture.set) or "?", conflict))
        end
        capture:Hide()
        refresh()
    end
    capture:SetScript("OnKeyDown", function(_, key) take(key) end)
    capture:SetScript("OnMouseDown", function(_, button) take(button) end)
    capture:SetScript("OnMouseWheel", function(_, direction) take(direction > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end)
    capture:RegisterEvent("PLAYER_REGEN_DISABLED")
    capture:SetScript("OnEvent", capture.Hide)
end

local function chooseKey(id)
    if InCombatLockdown() then
        ns.say("keys can be changed after combat.")
        return
    end
    if not capture then buildCapture() end
    capture.set = id
    capture.title:SetText("Press a key for \"" .. (ns.setInfo(id) or "?") .. "\"")
    capture:Show()
end

-- Page: Sets ---------------------------------------------------------------------------------------

local function buildSets(page)
    local top = -14
    if ns.hasDualSpec() then
        addHeading(page, top, "When you switch talents, wear")
        for i, spec in ipairs(ns.specs) do
            local x = LEFT + (i - 1) * 285
            addText(page, x + 2, top - 32, spec.label, "GameFontNormalSmall")
            local dropdown = addDropdown(page, 250, "", function(root)
                root:CreateRadio("Don't change anything",
                    function() return ns.db().assign[spec.key] == nil end,
                    function()
                        ns.assign(spec.key, nil)
                        refresh()
                    end)
                for _, id in ipairs(Sets.GetEquipmentSetIDs() or {}) do
                    root:CreateRadio(ns.setInfo(id) or "?",
                        function() return ns.db().assign[spec.key] == id end,
                        function()
                            ns.assign(spec.key, id)
                            refresh()
                        end)
                end
            end)
            dropdown:SetPoint("TOPLEFT", x, top - 46)
            refreshers[#refreshers + 1] = function() dropdown:GenerateMenu() end
        end
        top = top - 92
    end

    addHeading(page, top, "Your sets")
    addText(page, LEFT + 222, top - 28, "Key", "GameFontNormalSmall")
    addText(page, LEFT + 362, top - 28, "Wear it when", "GameFontNormalSmall")
    local empty = addText(page, LEFT, top - 48, "You have no sets yet. Make one in the Equipment Manager first.", "GameFontDisable")

    local rows = {}
    local function newRow(index)
        local row = CreateFrame("Frame", nil, page)
        row:SetSize(WIDTH - 2 * LEFT, 30)
        row:SetPoint("TOPLEFT", LEFT, top - 42 - (index - 1) * 31)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(24, 24)
        row.icon:SetPoint("LEFT")
        row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        row.name:SetPoint("LEFT", 32, 0)
        row.name:SetWidth(182)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)

        row.key = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        row.key:SetSize(130, 24)
        row.key:SetPoint("LEFT", 220, 0)
        row.key:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row.key:SetScript("OnClick", function(_, button)
            if button == "LeftButton" then
                chooseKey(row.id)
            elseif InCombatLockdown() then
                ns.say("keys can be changed after combat.")
            else
                ns.setKey(row.id, nil)
                refresh()
            end
        end)
        row.key:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Key for this set")
            GameTooltip:AddLine("Click: choose a key", 1, 1, 1)
            GameTooltip:AddLine("Right-click: remove it", 1, 1, 1)
            GameTooltip:AddLine("Pressed in combat, the set goes on afterwards.", 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end)
        row.key:SetScript("OnLeave", function() GameTooltip:Hide() end)

        row.when = addDropdown(row, 200, "Manual only", function(root)
            local function add(list)
                for _, s in ipairs(list) do
                    root:CreateCheckbox(s.label,
                        function() return row.id ~= nil and ns.db().assign[s.key] == row.id end,
                        function()
                            ns.toggle(row.id, s.key)
                            ns.refreshSetRows()
                            refresh()
                        end)
                end
            end
            add(ns.situations)
            if ns.hasDualSpec() then add(ns.specs) end
        end)
        row.when:SetPoint("LEFT", 360, 0)
        return row
    end

    refreshers[#refreshers + 1] = function()
        local count = 0
        for _, id in ipairs(Sets.GetEquipmentSetIDs() or {}) do
            local name, icon = Sets.GetEquipmentSetInfo(id)
            if name then
                count = count + 1
                rows[count] = rows[count] or newRow(count)
                local row = rows[count]
                row.id = id
                row.icon:SetTexture(icon or 134400)
                row.name:SetText(name)
                row.key:SetText(ns.keyText(ns.keyOf(id)) or "Not set")
                row.when:GenerateMenu()
                row:Show()
            end
        end
        for i = count + 1, #rows do rows[i]:Hide() end
        empty:SetShown(count == 0)
    end
end

-- Page: Buttons -----------------------------------------------------------------------------------------

local function buildButtons(page)
    addHeading(page, -14, "Buttons on the screen")
    local groups = {
        { "weapons", "Weapons and off hand", "Swap weapons, also in combat. The off-hand button hides while you hold a two-hander." },
        { "sets", "Sets", "All your sets in one list. One picked in combat goes on when the fight ends." },
        { "trinkets", "Trinkets", "Click to use a trinket, point at it to swap it. Shows the cooldown." },
    }
    for i, group in ipairs(groups) do
        addCheck(page, LEFT, -40 - (i - 1) * 50, group[2],
            function() return ns.db()[group[1]].shown end,
            function() ns.toggleGroup(group[1]) end, group[3])
    end

    addHeading(page, -204, "Good to know")
    addText(page, LEFT, -234, "Move the buttons: open the game's Edit Mode and drag the first button of a group.", nil, WIDTH - 2 * LEFT)
    addText(page, LEFT, -270, "Choose what a weapon or trinket list shows: open the list, hold Shift and click an item.", nil, WIDTH - 2 * LEFT)
    local reset = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    reset:SetSize(180, 26)
    reset:SetPoint("TOPLEFT", LEFT, -312)
    reset:SetText("Reset positions")
    reset:SetScript("OnClick", ns.resetPositions)
end

-- Window ----------------------------------------------------------------------------------------------------

local PAGES = { { "General", buildGeneral }, { "Sets", buildSets }, { "Buttons", buildButtons } }

local function showPage(index)
    PanelTemplates_SetTab(window, index)
    for i, page in ipairs(window.pages) do page:SetShown(i == index) end
    PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
end

local function build()
    window = CreateFrame("Frame", "SmartGearSetsSettings", UIParent, "PortraitFrameTemplate")
    window:Hide()
    window:SetSize(WIDTH, HEIGHT)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetToplevel(true)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window:SetTitle("Smart Gear Sets")
    window:SetPortraitToAsset("Interface\\AddOns\\SmartGearSets\\Icon")
    tinsert(UISpecialFrames, "SmartGearSetsSettings") -- Esc closes it

    window.pages = {}
    for i, info in ipairs(PAGES) do
        local page = CreateFrame("Frame", nil, window)
        page:SetPoint("TOPLEFT", 0, -56)
        page:SetPoint("BOTTOMRIGHT")
        page:Hide()
        window.pages[i] = page
        info[2](page)
        local tab = CreateFrame("Button", "SmartGearSetsSettingsTab" .. i, window, "PanelTabButtonTemplate")
        tab:SetID(i)
        tab:SetText(info[1])
        tab:SetScript("OnClick", function() showPage(i) end)
        if i == 1 then tab:SetPoint("TOPLEFT", window, "BOTTOMLEFT", 11, 2) end
    end
    PanelTemplates_SetNumTabs(window, #PAGES)

    window:SetScript("OnShow", refresh)
    window:SetScript("OnHide", function() if capture then capture:Hide() end end)
    window:RegisterEvent("EQUIPMENT_SETS_CHANGED")
    window:SetScript("OnEvent", refresh)
end

function ns.openSettings()
    if window and window:IsShown() then
        window:Hide()
        return
    end
    if not window then
        build()
        showPage(1)
    end
    window:Show()
end

-- An entry in the game's own Options, under AddOns, that leads here.
if Settings and Settings.RegisterCanvasLayoutCategory then
    local entry = CreateFrame("Frame")
    entry:Hide()
    local open = CreateFrame("Button", nil, entry, "UIPanelButtonTemplate")
    open:SetSize(220, 28)
    open:SetPoint("TOPLEFT", 16, -16)
    open:SetText("Open Smart Gear Sets")
    open:SetScript("OnClick", function()
        if not (window and window:IsShown()) then ns.openSettings() end
        window:Raise()
    end)
    Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(entry, "Smart Gear Sets"))
end
