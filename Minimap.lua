-- Minimap.lua: the settings menu and the minimap button that opens it.
local ADDON, ns = ...

-- Settings menu -----------------------------------------------------------------------

function ns.addSettings(root)
    local db = ns.db()
    root:CreateCheckbox("Swap sets automatically",
        function() return db.enabled end,
        function() db.enabled = not db.enabled ns.schedule() end)
    root:CreateCheckbox("Show items when pointing at a slot",
        function() return db.hover end,
        function() ns.toggleHover() end)
    root:CreateCheckbox("Tiles on the stats page",
        function() return db.tiles end,
        function() db.tiles = not db.tiles ns.applyStats() end)
    ns.addSchools(root:CreateButton("Spell damage by school"))
    root:CreateCheckbox("Weapon buttons on the screen",
        function() return db.weapons.shown end,
        function() ns.toggleWeaponButton() end)
    root:CreateButton("Reset weapon button position", ns.resetWeaponPosition)
    root:CreateDivider()
    local shape = root:CreateButton("Minimap shape")
    for _, option in ipairs({ { "auto", "Detect automatically" }, { "round", "Round" }, { "square", "Square" } }) do
        shape:CreateRadio(option[2],
            function() return db.minimap.shape == option[1] end,
            function() db.minimap.shape = option[1] ns.placeMinimapButton() end)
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
