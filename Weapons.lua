-- Weapons.lua: one button for the main hand and relic, and a second for the off
-- hand that shows up by itself while you do not hold a two-hander.
local ADDON, ns = ...

local MAIN_HAND, OFF_HAND, RANGED = 16, 17, 18

local weapons = ns.newGroup({ key = "weapons", label = "Weapons", x = 0, y = -180, choosable = true })

local function newWeaponButton(name, emptyIcon, slots, setShown)
    return weapons:addLauncher(name, {
        find = function() return ns.findItems(slots) end,
        setup = function(choice, entry)
            choice:SetAttribute("type", "macro")
            choice:SetAttribute("macrotext", ("/equipslot %d item:%d"):format(entry.slot, entry.id))
        end,
        isWorn = function(entry) return GetInventoryItemID("player", entry.slot) == entry.id end,
        icon = function() return GetInventoryItemTexture("player", slots[1]) or emptyIcon end,
        tooltip = function(entry) GameTooltip:SetItemByID(entry.id) end,
        setShown = setShown,
    })
end

newWeaponButton("Weapon", "Interface\\PaperDoll\\UI-PaperDoll-Slot-MainHand", { MAIN_HAND, RANGED },
    function() weapons.launchers[1].button:SetShown(weapons:settings().shown) end)

-- The game itself checks this, so the off-hand button also comes and goes in combat.
local OFF_HAND_RULE = ("[equipped:%s] hide; show"):format(INVTYPE_2HWEAPON or "Two-Hand")
local ruleOn
local offHand
offHand = newWeaponButton("OffHand", "Interface\\PaperDoll\\UI-PaperDoll-Slot-SecondaryHand", { OFF_HAND }, function(on)
    if on == ruleOn then return end
    ruleOn = on
    if on then
        RegisterStateDriver(offHand.button, "visibility", OFF_HAND_RULE)
    else
        UnregisterStateDriver(offHand.button, "visibility")
        offHand.button:Hide()
    end
end)
