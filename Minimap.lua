-- Minimap.lua: the settings menu and the minimap button that opens it.
local ADDON, ns = ...

-- Settings menu -----------------------------------------------------------------------

-- A checkbox for one of the plain on/off settings.
local function option(root, label, key, changed)
    root:CreateCheckbox(label,
        function() return ns.db()[key] end,
        function()
            ns.db()[key] = not ns.db()[key]
            if changed then changed() end
        end)
end

local function addSpecs(root)
    for _, spec in ipairs(ns.specs) do
        local menu = root:CreateButton(spec.label)
        menu:CreateRadio("Don't change anything",
            function() return ns.db().assign[spec.key] == nil end,
            function() ns.assign(spec.key, nil) end)
        for _, id in ipairs(C_EquipmentSet.GetEquipmentSetIDs() or {}) do
            menu:CreateRadio(ns.setInfo(id) or "?",
                function() return ns.db().assign[spec.key] == id end,
                function() ns.assign(spec.key, id) end)
        end
    end
end

function ns.addSettings(root)
    local db = ns.db()
    option(root, "Swap sets automatically", "enabled", ns.schedule)
    option(root, "Mount and swim sets only in the open world", "outdoorsOnly", ns.schedule)
    option(root, "Offer to save new gear to the set", "askSave")
    if ns.hasDualSpec() then addSpecs(root:CreateButton("Set for each talent spec")) end
    root:CreateDivider()
    root:CreateCheckbox("Show items when pointing at a slot",
        function() return db.hover end,
        function() ns.toggleHover() end)
    option(root, "Tiles on the stats page", "tiles", ns.applyStats)
    ns.addSchools(root:CreateButton("Spell damage by school"))
    root:CreateDivider()
    local buttons = root:CreateButton("Buttons on the screen")
    for _, group in ipairs({ { "weapons", "Weapons" }, { "sets", "Sets" }, { "trinkets", "Trinkets" } }) do
        buttons:CreateCheckbox(group[2],
            function() return db[group[1]].shown end,
            function() ns.toggleGroup(group[1]) end)
    end
    buttons:CreateButton("Reset positions", ns.resetPositions)
    local shape = root:CreateButton("Minimap shape")
    for _, choice in ipairs({ { "auto", "Detect automatically" }, { "round", "Round" }, { "square", "Square" } }) do
        shape:CreateRadio(choice[2],
            function() return db.minimap.shape == choice[1] end,
            function() db.minimap.shape = choice[1] ns.placeMinimapButton() end)
    end
    root:CreateButton("Hide minimap button", function()
        ns.toggleMinimapButton()
        ns.say("minimap button hidden. Bring it back with  /sgs minimap")
    end)
end

function ns.openSettings(owner)
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle("Smart Gear Sets")
        ns.addSettings(root)
    end)
end

-- Shape of the minimap ----------------------------------------------------------------------

-- Addons that make the minimap square announce it through GetMinimapShape, or at
-- least swap its mask for a plain square texture.
local SQUARE_MASKS = { ["130871"] = true, ["130937"] = true } -- WHITE8X8, ChatFrameBackground
local squareMask = false

local function isSquareMask(mask)
    local name = tostring(mask):lower()
    return SQUARE_MASKS[name] or name:find("white8x8", 1, true) ~= nil
        or name:find("chatframebackground", 1, true) ~= nil or name:find("square", 1, true) ~= nil
end

-- Which corners are round, in the order top right, top left, bottom left, bottom right.
local CORNERS = {
    ["ROUND"] = { true, true, true, true },
    ["SQUARE"] = { false, false, false, false },
    ["CORNER-TOPRIGHT"] = { true, false, false, false },
    ["CORNER-TOPLEFT"] = { false, true, false, false },
    ["CORNER-BOTTOMLEFT"] = { false, false, true, false },
    ["CORNER-BOTTOMRIGHT"] = { false, false, false, true },
    ["SIDE-RIGHT"] = { true, false, false, true },
    ["SIDE-LEFT"] = { false, true, true, false },
    ["SIDE-TOP"] = { true, true, false, false },
    ["SIDE-BOTTOM"] = { false, false, true, true },
    ["TRICORNER-TOPRIGHT"] = { true, true, false, true },
    ["TRICORNER-TOPLEFT"] = { true, true, true, false },
    ["TRICORNER-BOTTOMLEFT"] = { false, true, true, true },
    ["TRICORNER-BOTTOMRIGHT"] = { true, false, true, true },
}

local function corners()
    local chosen = ns.db().minimap.shape
    if chosen == "round" then return CORNERS.ROUND end
    if chosen == "square" then return CORNERS.SQUARE end
    local told = type(GetMinimapShape) == "function" and GetMinimapShape()
    if told and told ~= "ROUND" and CORNERS[told] then return CORNERS[told] end
    return squareMask and CORNERS.SQUARE or CORNERS.ROUND
end

-- Button ------------------------------------------------------------------------------------------

local button = CreateFrame("Button", "SmartGearSetsMinimapButton", Minimap)
button:SetSize(31, 31)
button:SetFrameStrata("MEDIUM")
button:SetFrameLevel(Minimap:GetFrameLevel() + 8)
button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
button:RegisterForDrag("LeftButton")
button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
button:Hide()
local icon = button:CreateTexture(nil, "ARTWORK")
icon:SetTexture("Interface\\AddOns\\SmartGearSets\\Icon")
icon:SetSize(21, 21)
icon:SetPoint("CENTER")
local mask = button:CreateMaskTexture()
mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
mask:SetAllPoints(icon)
icon:AddMaskTexture(mask)
local rim = button:CreateTexture(nil, "OVERLAY")
rim:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
rim:SetSize(53, 53)
rim:SetPoint("TOPLEFT")

function ns.placeMinimapButton()
    if not ns.db() then return end
    local angle = math.rad(ns.db().minimap.angle)
    local x, y = math.cos(angle), math.sin(angle)
    local quarter = y >= 0 and (x >= 0 and 1 or 2) or (x < 0 and 3 or 4)
    local halfWidth, halfHeight = Minimap:GetWidth() / 2 + 5, Minimap:GetHeight() / 2 + 5
    if not corners()[quarter] then
        -- Follow the straight edge right into the corner.
        local stretch = math.max(math.abs(x), math.abs(y))
        x, y = x / stretch, y / stretch
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x * halfWidth, y * halfHeight)
end

local function followCursor()
    local centerX, centerY = Minimap:GetCenter()
    if not centerX then return end
    local cursorX, cursorY = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    ns.db().minimap.angle = math.deg(math.atan2(cursorY / scale - centerY, cursorX / scale - centerX)) % 360
    ns.placeMinimapButton()
end

local function showTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Smart Gear Sets")
    GameTooltip:AddLine("Click: settings", 1, 1, 1)
    GameTooltip:AddLine("Drag: move around the minimap", 1, 1, 1)
    GameTooltip:Show()
end

button:SetScript("OnDragStart", function(self)
    GameTooltip:Hide()
    self:SetScript("OnUpdate", followCursor)
end)
button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
button:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
button:SetScript("OnClick", function(self)
    GameTooltip:Hide()
    ns.openSettings(self)
end)
button:SetScript("OnEnter", showTooltip)
button:SetScript("OnLeave", function() GameTooltip:Hide() end)

function ns.toggleMinimapButton()
    local minimap = ns.db().minimap
    minimap.shown = not minimap.shown
    button:SetShown(minimap.shown)
    ns.placeMinimapButton()
end

hooksecurefunc(Minimap, "SetMaskTexture", function(_, texture)
    squareMask = isSquareMask(texture)
    ns.placeMinimapButton()
end)
Minimap:HookScript("OnSizeChanged", ns.placeMinimapButton)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function()
    button:SetShown(ns.db().minimap.shown)
    ns.placeMinimapButton()
    -- Other addons may reshape the minimap a moment later.
    C_Timer.After(2, ns.placeMinimapButton)
end)
