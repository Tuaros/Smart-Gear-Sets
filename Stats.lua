-- Stats.lua: the Character Stats page as tiles plus categories you can fold.
-- Values and tooltips come from Blizzard's own stat functions. Their list is
-- only hidden, so switching back needs no reload.
local ADDON, ns = ...

local pane = CharacterStatsPaneScrollBox
local WIDTH, GAP, ROW, HEADER = 193, 4, 18, 22

local panel = CreateFrame("Frame", nil, pane)
panel:SetAllPoints()
panel:Hide()

-- Live numbers in combat --------------------------------------------------------

-- During a fight the game hands out many stats as "secret values": an addon may not
-- calculate with them or compare them, so Blizzard's functions fail when we call
-- them. It may still pass such a value on for the game to print, as it is.
local GREEN, RED = "|cff20ff20", "|cffff2020"
local best = {} -- which of several sources was the highest (or lowest) outside combat

local function big(value)
    local ok, text = pcall(BreakUpLargeNumbers, value)
    if ok then return text end
    return value
end

-- Adding up is not allowed, so base and bonus stand next to each other: 900 +150
local function withBonus(value, base, plus, minus, rest)
    local util = C_StringUtil
    value:SetFormattedText("%s%s%s%s", big(base),
        plus and util.WrapString(util.TruncateWhenZero(plus), " " .. GREEN .. "+", "|r") or "",
        minus and util.WrapString(util.TruncateWhenZero(minus), " " .. RED, "|r") or "", rest or "")
end

local critSources = {
    function() return GetCritChance() end,
    function() return GetRangedCritChance() end,
    function() return GetSpellCritChance() end,
}
local hasteSources = {
    function() return (GetMeleeHaste()) end,
    function() return (GetRangedHaste()) end,
    function() return (UnitSpellHaste("player")) end,
}
local hitSources = {
    { function() return GetHitModifier() end, function() return GetCombatRatingBonus(CR_HIT_MELEE) end },
    { function() return GetRangedHitModifier() end, function() return GetCombatRatingBonus(CR_HIT_RANGED) end },
    { function() return GetSpellHitModifier() end, function() return GetCombatRatingBonus(CR_HIT_SPELL) end },
}

local function highest(sources, read)
    local index, top
    for i, source in ipairs(sources) do
        local value = read(source)
        if not top or value > top then index, top = i, value end
    end
    return index
end

-- Called while everything can still be read.
local function rememberSources()
    pcall(function()
        best.crit = highest(critSources, function(f) return f() end)
        best.haste = highest(hasteSources, function(f) return f() end)
        best.hit = highest(hitSources, function(f) return f[1]() + f[2]() end)
        best.hitRating = hitSources[best.hit][2]() > 0
        local school, low
        for i = 2, 7 do
            local bonus = GetSpellBonusDamage(i)
            if not low or bonus < low then school, low = i, bonus end
        end
        best.school = school
    end)
end

local function attribute(index)
    return function(value) value:SetText(big((select(2, UnitStat("player", index))))) end
end

local function percent(source)
    return function(value) value:SetFormattedText("%.1f%%", (source())) end
end

local liveStats = {
    STRENGTH = attribute(1), AGILITY = attribute(2), STAMINA = attribute(3),
    INTELLECT = attribute(4), SPIRIT = attribute(5),
    MOVESPEED = function(value)
        local _, run, _, swim = GetUnitSpeed("player")
        if IsSwimming() then run = swim end
        value:SetFormattedText("%.1f yd", run) -- per second; 7.0 is 100%
    end,
    MAINHAND_DAMAGE = function(value)
        local low, high = UnitDamage("player")
        value:SetFormattedText("%.0f-%.0f", low, high)
    end,
    OFFHAND_DAMAGE = function(value)
        local _, _, low, high = UnitDamage("player")
        value:SetFormattedText("%.0f-%.0f", low, high)
    end,
    RANGED_DAMAGE = function(value)
        local _, low, high = UnitRangedDamage("player")
        value:SetFormattedText("%.0f-%.0f", low, high)
    end,
    ATTACK_AP = function(value) withBonus(value, UnitAttackPower("player")) end,
    RANGED_ATTACK_AP = function(value) withBonus(value, UnitRangedAttackPower("player")) end,
    HITCHANCE = function(value)
        local source = hitSources[best.hit or 1]
        if best.hitRating then
            value:SetFormattedText("%.1f%% + %.1f%%", source[2](), source[1]())
        else
            value:SetFormattedText("%.1f%%", (source[1]()))
        end
    end,
    CRITCHANCE = function(value) value:SetFormattedText("%.1f%%", (critSources[best.crit or 1]())) end,
    HASTE = function(value) value:SetFormattedText("%.1f%%", (hasteSources[best.haste or 1]())) end,
    EXPERTISE = percent(function() return GetExpertise() end),
    ARMORPEN = function(value) value:SetFormattedText("%d", (GetArmorPenetration())) end,
    SPELLPOWER = function(value) value:SetText(big((GetSpellBonusDamage(best.school or 2)))) end,
    SPELLHEALING = function(value) value:SetText(big((GetSpellBonusHealing()))) end,
    SPELLPENETRATION = function(value) value:SetFormattedText("%d", (GetSpellPenetration())) end,
    DEFENSE = function(value)
        local base, bonus = UnitDefenseSkill("player")
        withBonus(value, base, bonus, nil, " / " .. UnitLevel("player") * 5)
    end,
    DODGE = percent(function() return GetDodgeChance() end),
    PARRY = percent(function() return GetParryChance() end),
    BLOCK = function(value) value:SetFormattedText("%.0f%%", (GetBlockChance())) end,
    ARMOR = function(value) value:SetText(big((select(2, UnitArmor("player"))))) end,
}

local LABELS = { MAINHAND_DAMAGE = "INVTYPE_WEAPONMAINHAND", DEFENSE = "DEFENSE", ARMOR = "STAT_ARMOR" }

-- Fill a tile or row from Blizzard's function; says whether to show the stat.
-- In a fight fall back to the live number, and to the last known one if even that fails.
local function fill(frame, update, hideAt)
    local value
    local ok = pcall(function()
        frame:Show()
        value = update(frame, "player")
    end)
    if ok then
        local shown = frame:IsShown()
        local readable, visible = pcall(function() return shown and not (hideAt ~= nil and value == hideAt) end)
        if readable then
            frame.known = visible
        elseif frame.known == nil then
            frame.known = shown
        end
    end
    local write = not ok and liveStats[frame.statName]
    frame.live = write and pcall(write, frame.Value) or false
    frame.stale = not ok and not frame.live
    if frame.live and frame.known == nil and hideAt == nil then
        -- First seen in a fight, after a reload: Blizzard's function never got to the label.
        frame.known = true
        local label = _G[LABELS[frame.statName] or ""]
        if frame.Label and label then frame.Label:SetFormattedText(STAT_FORMAT, label) end
    end
    frame:SetShown(frame.known or false)
    return frame.known
end

local function addCombatHint(frame)
    if not frame.live or not GameTooltip:IsShown() then return end
    GameTooltip:AddLine("The number in the list is live. These details are from before the fight.", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
end

local function statUpdater(name)
    local info = PAPERDOLL_STATINFO[name]
    return info and info.updateFunc
end

-- Tiles -----------------------------------------------------------------------

local function newTile(parent, width, height)
    local tile = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    tile:SetSize(width, height)
    tile:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    tile:SetBackdropColor(0.09, 0.07, 0.04, 0.8)
    tile:SetBackdropBorderColor(0.42, 0.33, 0.15, 0.9)
    tile.caption = tile:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    tile.caption:SetPoint("TOP", 0, -5)
    tile.Value = tile:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    tile.Value:SetPoint("BOTTOM", 0, 5)
    tile:EnableMouse(true)
    tile:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(1, 0.82, 0.2, 1)
        if self.onEnterFunc then self:onEnterFunc() else PaperDollStatTooltip(self) end
        addCombatHint(self)
    end)
    tile:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(0.42, 0.33, 0.15, 0.9)
        GameTooltip:Hide()
    end)
    return tile
end

local function powerName()
    local _, token = UnitPowerType("player")
    return token and _G[token] or ""
end

local function statName(index)
    return function()
        -- Three letters, not three bytes: "Stärke" must not be cut inside the "ä".
        local letters = {}
        for letter in (_G["SPELL_STAT" .. index .. "_NAME"] or ""):gmatch("[\1-\127\194-\244][\128-\191]*") do
            letters[#letters + 1] = letter
            if #letters == 3 then break end
        end
        return table.concat(letters)
    end
end

local mainTiles = {
    { "HEALTH", function() return HEALTH end },
    { "POWER", powerName },
    { "MOVESPEED", function() return "Speed" end },
}
local attributeTiles = {
    { "STRENGTH", statName(1) },
    { "AGILITY", statName(2) },
    { "STAMINA", statName(3) },
    { "INTELLECT", statName(4) },
    { "SPIRIT", statName(5) },
}
local TILE_HEIGHT = 36
local tiles = {}

local function placeTiles(list, top)
    local width = (WIDTH - GAP * (#list - 1)) / #list
    for i, entry in ipairs(list) do
        local tile = newTile(panel, width, TILE_HEIGHT)
        tile:SetPoint("TOPLEFT", 10 + (i - 1) * (width + GAP), top)
        tile.update, tile.name, tile.statName = statUpdater(entry[1]), entry[2], entry[1]
        tiles[#tiles + 1] = tile
        if entry[1] == "MOVESPEED" then panel.speed = tile end
    end
end
placeTiles(mainTiles, -10)
placeTiles(attributeTiles, -10 - TILE_HEIGHT - GAP)

local function refreshTile(tile)
    if not tile.update then return end
    if fill(tile, tile.update) then
        tile.caption:SetText(tile.name())
    elseif tile.stale and tile.known == nil then
        -- Never seen outside a fight, for example after a reload in the middle of one.
        tile.caption:SetText(tile.name())
        tile.Value:SetText("-")
        tile:Show()
    end
end

-- Categories --------------------------------------------------------------------

-- The list is a plain frame inside a clipped window. The scroll bar only says
-- how far down we are; the list is moved here, straight from the bar's position.
local window = CreateFrame("Frame", nil, panel)
window:SetPoint("TOPLEFT", 10, -10 - 2 * (TILE_HEIGHT + GAP) - 2)
window:SetPoint("BOTTOMRIGHT", -30, 32)
window:SetClipsChildren(true)
window:EnableMouseWheel(true)
local content = CreateFrame("Frame", nil, window)
content:SetSize(WIDTH, 1)
content:SetPoint("TOPLEFT")
local bar = CreateFrame("EventFrame", nil, panel, "MinimalScrollBar")
bar:SetPoint("TOPLEFT", window, "TOPRIGHT", 5, -2)
bar:SetPoint("BOTTOMLEFT", window, "BOTTOMRIGHT", 5, 2)
bar:SetHideIfUnscrollable(true)
window:SetScript("OnMouseWheel", function(_, direction) bar:ScrollStepInDirection(-direction) end)

local listHeight, seenList, seenWindow, offset = 1, nil, nil, 0

local function syncScroll()
    local windowHeight = window:GetHeight()
    if windowHeight <= 0 then return end
    local range = math.max(listHeight - windowHeight, 0)
    if listHeight ~= seenList or windowHeight ~= seenWindow then
        -- A category was folded or a row came or went: stay where we were.
        seenList, seenWindow = listHeight, windowHeight
        bar:SetVisibleExtentPercentage(range > 0 and windowHeight / listHeight or 1)
        bar:SetPanExtentPercentage(range > 0 and math.min(2 * ROW / range, 1) or 0)
        bar:SetScrollPercentage(range > 0 and math.min(offset / range, 1) or 0, true)
    end
    local wanted = range * (bar:GetScrollPercentage() or 0)
    if wanted ~= offset then
        offset = wanted
        content:ClearAllPoints()
        content:SetPoint("TOPLEFT", 0, offset)
    end
end

-- Mounting changes speed without telling the stats page.
local sinceSpeed = 0
panel:SetScript("OnUpdate", function(_, elapsed)
    syncScroll()
    sinceSpeed = sinceSpeed + elapsed
    if sinceSpeed < 0.5 then return end
    sinceSpeed = 0
    refreshTile(panel.speed)
end)

local layout

local function newCategory(key, title)
    local category = { key = key, rows = {} }
    local header = CreateFrame("Button", nil, content)
    header:SetSize(WIDTH, HEADER)
    header.sign = header:CreateTexture(nil, "ARTWORK")
    header.sign:SetSize(14, 14)
    header.sign:SetPoint("LEFT", 2, 0)
    header.title = header:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    header.title:SetPoint("LEFT", header.sign, "RIGHT", 5, 0)
    header.title:SetText(title)
    local line = header:CreateTexture(nil, "BACKGROUND")
    line:SetColorTexture(0.42, 0.33, 0.15, 0.9)
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT", 0, 1)
    line:SetPoint("BOTTOMRIGHT", 0, 1)
    local glow = header:CreateTexture(nil, "HIGHLIGHT")
    glow:SetAllPoints()
    glow:SetColorTexture(1, 0.82, 0.2, 0.12)
    header:SetScript("OnClick", function()
        local folded = ns.db().folded
        folded[key] = not folded[key] or nil
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        layout()
    end)
    category.header = header
    return category
end

-- Spell damage per school: optional rows under Blizzard's Spell Damage, which
-- itself only shows the lowest school and keeps the rest in its tooltip.
local SCHOOLS = { 2, 3, 4, 5, 6, 7 } -- the game's numbers, Holy to Arcane

local function schoolName(school)
    return _G["DAMAGE_SCHOOL" .. school] or ("School " .. school)
end

local function schoolLabel(school)
    return ("|TInterface\\PaperDollInfoFrame\\SpellSchoolIcon%d:12|t %s"):format(school, schoolName(school))
end

ns.schools, ns.schoolLabel = SCHOOLS, schoolLabel

function ns.toggleSchool(school)
    ns.db().schools[school] = not ns.db().schools[school] or nil
    ns.refreshStats()
end

local function addSchools(root)
    for _, school in ipairs(SCHOOLS) do
        root:CreateCheckbox(schoolLabel(school),
            function() return ns.db().schools[school] end,
            function()
                ns.toggleSchool(school)
                ns.refreshSettings()
            end)
    end
end

local function openSchools(row)
    GameTooltip:Hide()
    MenuUtil.CreateContextMenu(row, function(_, root)
        root:CreateTitle("Spell damage to show")
        addSchools(root)
    end)
end

local function addSchoolHint()
    GameTooltip:AddLine("Click to choose which schools are shown", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function schoolStat(school)
    local stat = { stat = "SCHOOL" .. school, showFunc = function() return ns.db().schools[school] end }
    return stat, function(row)
        local bonus = BreakUpLargeNumbers(GetSpellBonusDamage(school))
        row.Label:SetText("   " .. schoolLabel(school) .. ":")
        row.Value:SetText(bonus)
        row.tooltip = HIGHLIGHT_FONT_COLOR_CODE .. schoolName(school) .. " spell damage " .. bonus .. FONT_COLOR_CODE_CLOSE
        row:Show()
    end
end

local function newRow(category, stat, update)
    local row = CreateFrame("Frame", nil, content, "CharacterStatFrameTemplate")
    row:SetSize(WIDTH, ROW)
    row.Background:ClearAllPoints()
    row.Background:SetAllPoints()
    row.stat, row.update, row.statName = stat, update, stat.stat
    row:HookScript("OnEnter", addCombatHint)
    category.rows[#category.rows + 1] = row
    return row
end

local function openSchoolsOnClick(row)
    row:HookScript("OnEnter", addSchoolHint)
    row:HookScript("OnMouseUp", openSchools)
end

local categories = {}
for index, data in ipairs(PAPERDOLL_STATCATEGORIES) do
    local rows = {}
    for _, stat in ipairs(data.stats) do
        local isTile = false
        for _, list in ipairs({ mainTiles, attributeTiles }) do
            for _, entry in ipairs(list) do isTile = isTile or entry[1] == stat.stat end
        end
        if not isTile and statUpdater(stat.stat) then rows[#rows + 1] = stat end
    end
    if (data.unit or "player") == "player" and #rows > 0 then
        local category = newCategory("category" .. index, data.categoryName)
        for _, stat in ipairs(rows) do
            local row = newRow(category, stat, statUpdater(stat.stat))
            if stat.stat == "SPELLPOWER" then
                openSchoolsOnClick(row)
                for _, school in ipairs(SCHOOLS) do openSchoolsOnClick(newRow(category, schoolStat(school))) end
            end
        end
        categories[#categories + 1] = category
    end
end

-- Resistances: one line of five small tiles with Blizzard's icons.
do
    local category = newCategory("resistance", STAT_CATEGORY_RESISTANCE or "Resistances")
    category.strip = CreateFrame("Frame", nil, content)
    category.strip:SetSize(WIDTH, 48)
    category.tiles = {}
    local width = (WIDTH - GAP * 4) / 5
    for i, school in ipairs({ "Arcane", "Fire", "Frost", "Nature", "Shadow" }) do
        local tile = newTile(category.strip, width, 44)
        tile:SetPoint("TOPLEFT", (i - 1) * (width + GAP), -3)
        local icon = tile:CreateTexture(nil, "ARTWORK")
        icon:SetAtlas("UI-Character-Info-Resistance-" .. school)
        icon:SetSize(24, 22)
        icon:SetPoint("TOP", 0, -3)
        local class = Enum.Damageclass[school]
        tile.update = function(frame, unit) return PaperDollFrame_SetResistance(frame, unit, class) end
        category.tiles[i] = tile
    end
    categories[#categories + 1] = category
end

layout = function()
    local folded, y = ns.db().folded, 0
    local function place(frame, height)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", 0, -y)
        frame:Show()
        y = y + height
    end
    for _, category in ipairs(categories) do
        local open = not folded[category.key]
        local any = category.strip ~= nil
        for _, row in ipairs(category.rows) do any = any or row.known end
        category.header:SetShown(any or false)
        if any then
            category.header.sign:SetTexture(open and "Interface\\Buttons\\UI-MinusButton-Up"
                or "Interface\\Buttons\\UI-PlusButton-Up")
            place(category.header, HEADER)
        end
        local shown = 0
        for _, row in ipairs(category.rows) do
            if open and row.known then
                shown = shown + 1
                row.Background:SetShown(shown % 2 == 1)
                place(row, ROW)
            else
                row:Hide()
            end
        end
        if category.strip then
            if open then place(category.strip, 48) else category.strip:Hide() end
        end
        if any then y = y + 4 end
    end
    listHeight = math.max(y, 1)
    content:SetHeight(listHeight)
    syncScroll()
end

-- If a stat cannot even be printed in a fight, Blizzard's own page still can. It keeps
-- running under the tiles, so this button simply shows it until the fight ends.
local live = false
local liveButton = CreateFrame("Button", nil, pane, "BackdropTemplate")
liveButton:SetSize(WIDTH, 20)
liveButton:SetPoint("BOTTOM", -8, 8)
liveButton:SetFrameLevel(pane:GetFrameLevel() + 50)
liveButton:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
liveButton:SetBackdropColor(0.09, 0.07, 0.04, 0.95)
liveButton:SetBackdropBorderColor(0.42, 0.33, 0.15, 0.9)
liveButton.text = liveButton:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
liveButton.text:SetPoint("CENTER")
liveButton:SetScript("OnEnter", function(self)
    self:SetBackdropBorderColor(1, 0.82, 0.2, 1)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Stats in combat")
    GameTooltip:AddLine("Some stats could not be read during this fight and show their last known values. "
        .. "Blizzard's own page shows them live. The tiles return when the fight ends.", 1, 1, 1, true)
    GameTooltip:Show()
end)
liveButton:SetScript("OnLeave", function(self)
    self:SetBackdropBorderColor(0.42, 0.33, 0.15, 0.9)
    GameTooltip:Hide()
end)
liveButton:Hide()

local function updateLiveButton(stale)
    liveButton.text:SetText(live and "Back to tiles" or "Show live stats")
    liveButton:SetShown((live or stale) and InCombatLockdown() or false)
end

local function readAll()
    local stale = false
    if not InCombatLockdown() then rememberSources() end
    for _, tile in ipairs(tiles) do
        refreshTile(tile)
        stale = stale or tile.stale
    end
    for _, category in ipairs(categories) do
        for _, row in ipairs(category.rows) do
            if row.stat.showFunc and not row.stat.showFunc() then
                row.known = false
            else
                fill(row, row.update, row.stat.hideAt)
                stale = stale or row.stale
            end
        end
        for _, tile in ipairs(category.tiles or {}) do
            fill(tile, tile.update)
            stale = stale or tile.stale
        end
    end
    updateLiveButton(stale)
    layout()
end

local function refresh()
    if panel:IsVisible() then readAll() end
end

ns.refreshStats = refresh

-- Switching between this view and Blizzard's ---------------------------------------

local function active()
    local db = ns.db()
    return db and db.tiles and not (InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled())
end

function ns.applyStats()
    if not InCombatLockdown() then live = false end
    local on = active() and not live and true or false
    pane.ScrollBox:SetShown(not on)
    pane.ScrollBar:SetShown(not on)
    panel:SetShown(on)
    updateLiveButton(false)
    refresh()
end

liveButton:SetScript("OnClick", function()
    live = not live
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    ns.applyStats()
end)

pane:HookScript("OnShow", ns.applyStats)
hooksecurefunc(pane, "UpdateStats", refresh)

-- Read the stats while the game still tells them, also with the window closed, so
-- opening it in a fight has something to show.
local queued = false
local reader = CreateFrame("Frame")
reader:RegisterEvent("PLAYER_ENTERING_WORLD")
reader:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
reader:RegisterEvent("PLAYER_REGEN_ENABLED")
reader:RegisterEvent("PLAYER_REGEN_DISABLED")
reader:RegisterUnitEvent("UNIT_AURA", "player")
reader:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" and ns.db() then
        live = false
        ns.applyStats()
    end
    if queued then return end
    queued = true
    C_Timer.After(1, function()
        queued = false
        if InCombatLockdown() then
            refresh()
        elseif active() then
            readAll()
        end
    end)
end)
