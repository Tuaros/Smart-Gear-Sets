-- Trinkets.lua: two buttons that use your trinkets, show their cooldown and open
-- a list of the others. Trinkets cannot be changed in combat, so one picked in a
-- fight waits, with its icon in the corner, and goes on afterwards.
local ADDON, ns = ...

local trinkets = ns.newGroup({ key = "trinkets", label = "Trinkets", x = 0, y = -240, choosable = true })

trinkets.onPick = function(entry)
    if InCombatLockdown() then ns.queueItem(entry.slot, entry.id) end
end

local function newTrinketButton(name, slot)
    local use = "/use " .. slot
    local launcher = trinkets:addLauncher(name, {
        template = "SecureActionButtonTemplate",
        find = function() return ns.findItems({ slot }) end,
        setup = function(choice, entry)
            choice:SetAttribute("type", "macro")
            choice:SetAttribute("macrotext", ("/equipslot [nocombat] %d item:%d"):format(slot, entry.id))
        end,
        isWorn = function(entry) return GetInventoryItemID("player", slot) == entry.id end,
        icon = function()
            return GetInventoryItemTexture("player", slot) or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket"
        end,
        tooltip = function(entry) GameTooltip:SetItemByID(entry.id) end,
        onLook = function(self)
            local queued = ns.queuedItem(slot)
            self.waiting:SetShown(queued ~= nil)
            if queued then self.waiting:SetTexture(C_Item.GetItemIconByID(queued)) end
            -- The game may keep cooldowns to itself in a fight; the clock then just runs on.
            pcall(function()
                local start, duration = GetInventoryItemCooldown("player", slot)
                self.cooldown:SetCooldown(start or 0, duration or 0)
            end)
        end,
        -- A click in Edit Mode must not fire the trinket.
        onEditing = function(self, on) self.button:SetAttribute("macrotext1", on and "" or use) end,
    })
    local button = launcher.button
    button:RegisterForClicks("AnyUp")
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("type1", "macro")
    button:SetAttribute("macrotext1", use)
    launcher.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    launcher.cooldown:SetAllPoints(button.icon)
    launcher.cooldown:EnableMouse(false)
    launcher.waiting = launcher.cooldown:CreateTexture(nil, "OVERLAY")
    launcher.waiting:SetSize(18, 18)
    launcher.waiting:SetPoint("TOPRIGHT", button, "TOPRIGHT", 5, 5)
    launcher.waiting:Hide()
end

newTrinketButton("Trinket1", 13)
newTrinketButton("Trinket2", 14)

function ns.onQueueChanged() trinkets:refreshLook() end

local events = CreateFrame("Frame")
events:RegisterEvent("BAG_UPDATE_COOLDOWN")
events:RegisterEvent("SPELL_UPDATE_COOLDOWN")
events:SetScript("OnEvent", function()
    if ns.db() and trinkets:settings().shown then trinkets:refreshLook() end
end)
