-- Swap.lua: decides which set the current situation needs, puts it on, and
-- afterwards puts back exactly the items that were replaced.
local ADDON, ns = ...
local Sets = C_EquipmentSet

local FIRST_SLOT, LAST_SLOT = 1, 19
local SWIM_HOLD = 2        -- seconds out of water before it counts as leaving
local SWAP_TIMEOUT = 2.5   -- seconds to wait for the game to confirm a swap
local LAG_LIMIT = 15       -- seconds more while the server still holds items
local MAX_TRIES = 4        -- moves of one slot before going on without it

local db, loading, applying
local lastSwim = -100
local tries, waitedSince = {}, nil

local function say(text)
    print("|cff66ccffSmart Gear Sets:|r " .. text)
end
ns.say = say

local function instanceIs(...)
    local inside, kind = IsInInstance()
    if not inside then return false end
    for i = 1, select("#", ...) do
        if kind == select(i, ...) then return true end
    end
    return false
end

-- Highest priority first.
ns.situations = {
    { key = "swim", label = "Swimming", icon = "Interface\\Icons\\Ability_Druid_AquaticForm",
      test = function()
          if IsSwimming() then lastSwim = GetTime() end
          return GetTime() - lastSwim < SWIM_HOLD
      end },
    { key = "mount", label = "Mounted", icon = "Interface\\Icons\\Ability_Mount_RidingHorse",
      test = function() return IsMounted() end },
    { key = "pvp", label = "Battleground / arena", icon = "Interface\\Icons\\INV_BannerPVP_01",
      test = function() return instanceIs("pvp", "arena") end },
    { key = "raid", label = "Raid", icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
      test = function() return instanceIs("raid") end },
    { key = "dungeon", label = "Dungeon", icon = "Interface\\Icons\\INV_Misc_Key_03",
      test = function() return instanceIs("party") end },
    { key = "city", label = "City / inn", icon = "Interface\\Icons\\Spell_Nature_Sleep",
      test = function() return IsResting() end },
}

-- Talent specs are assigned like situations, but they change your normal gear
-- once, when you switch, instead of being put on and taken off again.
ns.specs = {
    { key = "spec1", label = "Talents: " .. (DUAL_SPEC_PRIMARY or "Primary"), icon = "Interface\\Icons\\INV_Misc_Book_09" },
    { key = "spec2", label = "Talents: " .. (DUAL_SPEC_SECONDARY or "Secondary"), icon = "Interface\\Icons\\INV_Misc_Book_11" },
}

function ns.hasDualSpec()
    return GetNumSpecGroups ~= nil and GetNumSpecGroups() > 1
end

local function activeSpec()
    return C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup and C_SpecializationInfo.GetActiveSpecGroup()
end

local function setInfo(id)
    if id == nil then return end
    local name, _, _, isEquipped = Sets.GetEquipmentSetInfo(id)
    return name, isEquipped
end
ns.setInfo = setInfo

local function wantedSet()
    if not db.enabled then return nil end
    -- Riding and swimming gear is no good where you can be attacked at any moment.
    local inside = db.outdoorsOnly and IsInInstance()
    for _, s in ipairs(ns.situations) do
        local id = db.assign[s.key]
        local skip = inside and (s.key == "mount" or s.key == "swim")
        if id ~= nil and not skip and s.test() and setInfo(id) then return id end
    end
    return nil
end

-- GUID of the worn item, false for an empty slot, nil if not known yet.
local function worn(slot)
    if not GetInventoryItemID("player", slot) then return false end
    local where = ItemLocation:CreateFromEquipmentSlot(slot)
    if not where:IsValid() then return nil end
    return C_Item.GetItemGUID(where)
end

local function snapshot()
    local gear = {}
    for slot = FIRST_SLOT, LAST_SLOT do
        local guid = worn(slot)
        if guid == nil then return nil end
        gear[slot] = guid
    end
    return gear
end

local function canSwap()
    return not (loading or InCombatLockdown() or UnitIsDeadOrGhost("player") or UnitOnTaxi("player")
        or UnitCastingInfo("player") or UnitChannelInfo("player") or GetCursorInfo())
end

local update
local queued
local function schedule(delay)
    if queued then return end
    queued = true
    C_Timer.After(delay or 0.2, function()
        queued = false
        update()
    end)
end
ns.schedule = schedule

-- What the addon remembers between steps (saved, so a reload loses nothing):
--   current  the situation set that is on
--   base     gear before a swap that is still running
--   diff     slots the situation set changed: from what, to what
--   carry    gear still owed to you while going from one set straight to another
--   plan     slots being put back right now
--   request  a set you or your talents asked for, waiting to go on
--   retry    a fight interrupted the situation set
--   items    single items picked in a fight, slot by slot

-- You chose a set yourself: nothing is owed for the slots it covers. The rest is
-- still put back, so riding boots do not stay on under a set without boots.
-- Main and off hand count as one, because a two-hander uses both.
local function dropCovered(id)
    local state, ignored = db.state, Sets.GetIgnoredSlots(id) or {}
    local hands = not ignored[16] or not ignored[17]
    for _, name in ipairs({ "diff", "carry", "plan" }) do
        local list = state[name]
        if list then
            for slot = FIRST_SLOT, LAST_SLOT do
                if not ignored[slot] or (hands and (slot == 16 or slot == 17)) then list[slot] = nil end
            end
            if not next(list) then state[name] = nil end
        end
    end
end

-- The server still holds an item that is being moved.
local function anythingLocked()
    for slot = FIRST_SLOT, LAST_SLOT do
        if IsInventoryItemLocked(slot) then return true end
    end
    return false
end

-- Remember which slots the swap changed.
local function recordDiff()
    local base, now = db.state.base, snapshot()
    if not now then return false end
    local diff = {}
    for slot = FIRST_SLOT, LAST_SLOT do
        if base[slot] ~= now[slot] then
            diff[slot] = { from = base[slot], to = now[slot] }
        end
    end
    db.state.base, db.state.diff = nil, diff
    return true
end

-- Names of the set's items you do not have with you.
local function missingItems(id)
    local names, ignored = {}, Sets.GetIgnoredSlots(id) or {}
    for slot, item in pairs(Sets.GetItemIDs(id) or {}) do
        if item and item > 1 and not ignored[slot] and C_Item.GetItemCount(item) == 0 then
            local name, link = C_Item.GetItemInfo(item)
            names[#names + 1] = link or name or ("item " .. item)
        end
    end
    return names
end
ns.missingItems = missingItems

local function reportMissing(id, always)
    local name = setInfo(id)
    if not name then return end
    if #missingItems(id) > 0 then
        -- Asking once more a moment later gives the game time to load the names.
        C_Timer.After(0.5, function()
            local list = missingItems(id)
            if #list > 0 then say("\"" .. name .. "\" is missing " .. table.concat(list, ", ") .. ".") end
        end)
    elseif always then
        say("could not put on all of \"" .. name .. "\".")
    end
end

-- The set that is going on, or waiting for the end of a fight. For the small icon
-- on the set button.
local playerSwap -- { id } of a set you put on yourself, until the game is done with it

local function tellSetButton()
    if ns.onSetChanged then ns.onSetChanged() end
end

function ns.pendingSet()
    if applying then return applying.id end
    if playerSwap then return playerSwap.id end
    local state = db.state
    if state.request then return state.request.id end
    if state.retry then return state.current end
    return nil
end

local ownCall = false
local function useSet(id)
    ownCall = true
    Sets.UseEquipmentSet(id)
    ownCall = false
end

local function finishApply(token)
    if applying ~= token then return end
    local state = db.state
    -- Look at the result only when everything has arrived.
    if anythingLocked() and GetTime() - token.started < LAG_LIMIT or not token.request and not recordDiff() then
        C_Timer.After(0.3, function() finishApply(token) end)
        return
    end
    applying = nil
    local name, isEquipped = setInfo(token.id)
    if name and not isEquipped then
        if token.combat or InCombatLockdown() then
            -- A fight got in the way: finish the job afterwards.
            if not token.request then state.retry = true end
            tellSetButton()
            schedule()
            return
        end
        reportMissing(token.id, true)
    end
    if token.request and state.request == token.request then state.request = nil end
    tellSetButton()
    schedule()
end

local function apply(id, request)
    if Sets.EquipmentSetContainsLockedItems(id) then schedule(0.3) return end
    local state = db.state
    local _, isEquipped = setInfo(id)
    if request then
        if isEquipped then
            state.request = nil
            tellSetButton()
            schedule()
            return
        end
    else
        local gear = snapshot()
        if not gear then schedule(0.5) return end
        for slot, guid in pairs(state.carry or {}) do gear[slot] = guid end
        state.base, state.diff, state.carry, state.current = gear, nil, nil, id
        if isEquipped then
            if not recordDiff() then schedule(0.5) end
            return
        end
    end
    local token = { id = id, request = request, started = GetTime() }
    applying = token
    tellSetButton()
    useSet(id)
    C_Timer.After(SWAP_TIMEOUT, function() finishApply(token) end)
end

local function findInBags(guid)
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for index = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, index)
            if info and C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(bag, index)) == guid then
                return bag, index, info.isLocked
            end
        end
    end
end

local function findFreeBagSlot()
    for bag = 0, NUM_BAG_SLOTS or 4 do
        local free, family = C_Container.GetContainerNumFreeSlots(bag)
        if free and free > 0 and (family or 0) == 0 then
            for index = 1, C_Container.GetContainerNumSlots(bag) do
                if not C_Container.GetContainerItemInfo(bag, index) then return bag, index end
            end
        end
    end
end

-- Try to put one slot back. Returns "done", "moved", "wait" or "stuck".
local function restoreSlot(slot, guid)
    local current = worn(slot)
    if current == guid then return "done" end
    if current == nil or IsInventoryItemLocked(slot) then return "wait" end
    if guid == false then
        local bag, index = findFreeBagSlot()
        if not bag then return "stuck", "your bags are full" end
        PickupInventoryItem(slot)
        if CursorHasItem() then C_Container.PickupContainerItem(bag, index) end
    else
        local bag, index, locked = findInBags(guid)
        if locked then return "wait" end
        if bag then
            C_Container.PickupContainerItem(bag, index)
        else
            local from
            for other = FIRST_SLOT, LAST_SLOT do
                if other ~= slot and worn(other) == guid then from = other break end
            end
            if not from then return "stuck", "an item is no longer in your bags" end
            if IsInventoryItemLocked(from) then return "wait" end
            PickupInventoryItem(from)
        end
        if CursorHasItem() then EquipCursorItem(slot) end
    end
    if CursorHasItem() then ClearCursor() end
    return "moved"
end

-- One move per step, so every lookup sees where the items really are.
local function restoreStep()
    local plan = db.state.plan
    local moved, waiting, problem
    for slot = FIRST_SLOT, LAST_SLOT do
        if plan[slot] ~= nil then
            if (tries[slot] or 0) >= MAX_TRIES and worn(slot) ~= plan[slot] then
                -- The game keeps refusing this one. It must not hold up the others.
                problem = problem or "the game refused an item"
            elseif slot == 17 and plan[16] ~= nil and (tries[16] or 0) < MAX_TRIES then
                waiting = true -- the weapon first: there is no off hand next to a two-hander
            else
                local result, why = restoreSlot(slot, plan[slot])
                if result == "done" then
                    plan[slot] = nil
                elseif result == "moved" then
                    tries[slot] = (tries[slot] or 0) + 1
                    moved = true
                    break
                elseif result == "wait" then
                    waiting = true
                else
                    problem = why
                end
            end
        end
    end
    if moved then waitedSince = nil end
    if waiting and not moved then
        waitedSince = waitedSince or GetTime()
        waiting = GetTime() - waitedSince < LAG_LIMIT
    end
    if moved or waiting then
        schedule(0.12)
        return
    end
    if next(plan) then
        say("could not put all your previous gear back" .. (problem and (": " .. problem) or "") .. ".")
    end
    db.state.plan = nil
    schedule()
end

-- The situation set is done: its slots are owed their old items.
local function takeOff()
    local state, carry = db.state, {}
    for slot, change in pairs(state.diff or {}) do
        -- A slot you changed yourself in the meantime is left alone.
        if worn(slot) == change.to then carry[slot] = change.from end
    end
    -- One hand changed by you means both: a shield put back would push your new
    -- two-hander into the bags.
    local diff = state.diff or {}
    if (diff[16] and carry[16] == nil) or (diff[17] and carry[17] == nil) then
        carry[16], carry[17] = nil, nil
    end
    state.diff, state.current = nil, nil
    state.carry = next(carry) and carry or nil
end

-- Put back what the next set will not cover anyway. The rest waits, so going
-- from one set to another changes each slot only once.
local function planRestore(nextSet)
    local state = db.state
    if not state.carry then return false end
    local ignored = nextSet ~= nil and (Sets.GetIgnoredSlots(nextSet) or {})
    local plan = {}
    for slot, guid in pairs(state.carry) do
        if not ignored or ignored[slot] then plan[slot] = guid end
    end
    for slot in pairs(plan) do state.carry[slot] = nil end
    if not next(state.carry) then state.carry = nil end
    if not next(plan) then return false end
    tries, waitedSince = {}, nil
    state.plan = plan
    return true
end

update = function()
    if not db or applying or playerSwap then return end
    local state = db.state
    local wanted = wantedSet()
    local unfinished = state.plan or state.base or state.carry or state.request or state.retry
    if not unfinished and wanted == state.current and not state.items then return end
    if not canSwap() then schedule(0.5) return end
    -- Interrupted by a reload or logout in the middle of a swap.
    if state.base and not recordDiff() then schedule(0.5) return end

    local request = state.request
    if request and not setInfo(request.id) then
        state.request, request = nil, nil
        tellSetButton()
    end
    if request and not request.normalGear then
        -- Your own choice beats everything until the situation changes.
        dropCovered(request.id)
        if state.plan then restoreStep() return end
        if state.current ~= nil and state.current ~= wanted then
            takeOff()
            dropCovered(request.id)
        end
        if planRestore(nil) then restoreStep() return end
        state.retry, state.current = nil, wanted
        apply(request.id, request)
        return
    end
    if state.plan then restoreStep() return end
    if request or state.retry or state.carry or wanted ~= state.current then
        state.retry = nil
        if state.current ~= nil then takeOff() end
        if planRestore(not request and wanted or nil) then restoreStep() return end
        if request then apply(request.id, request) return end
        if wanted ~= nil then apply(wanted) return end
    end
    for slot, item in pairs(state.items or {}) do
        state.items[slot] = nil
        if GetInventoryItemID("player", slot) ~= item and C_Item.GetItemCount(item) > 0 then
            C_Item.EquipItemByName(item, slot)
            schedule(0.3)
            break
        end
    end
    if state.items and not next(state.items) then state.items = nil end
    if ns.onQueueChanged then ns.onQueueChanged() end
end

-- An item for a slot that cannot be changed in combat. Picking the worn item cancels.
function ns.queueItem(slot, item)
    local items = db.state.items or {}
    items[slot] = GetInventoryItemID("player", slot) ~= item and item or nil
    db.state.items = next(items) and items or nil
    if ns.onQueueChanged then ns.onQueueChanged() end
    schedule()
end

function ns.queuedItem(slot)
    return db.state.items and db.state.items[slot]
end

-- Offer to save new gear -----------------------------------------------------------

-- Weapons and trinkets are swapped back and forth all the time, so they never ask.
local NEVER_ASK = { [4] = true, [13] = true, [14] = true, [16] = true, [17] = true, [18] = true, [19] = true }
local asked = {}

local function usedByAnotherSet(item, id)
    for _, other in ipairs(Sets.GetEquipmentSetIDs() or {}) do
        if other ~= id then
            for _, theirs in pairs(Sets.GetItemIDs(other) or {}) do
                if theirs == item then return true end
            end
        end
    end
    return false
end

-- The slots where you wear something else than the set, or nil if saving now
-- would also store something you did not mean to.
local function newPieces(id)
    local items, ignored, slots = Sets.GetItemIDs(id) or {}, Sets.GetIgnoredSlots(id) or {}, {}
    for slot = FIRST_SLOT, LAST_SLOT do
        local item = GetInventoryItemID("player", slot)
        local theirs = items[slot]
        if theirs and theirs <= 1 then theirs = nil end
        if not ignored[slot] and item ~= theirs then
            if NEVER_ASK[slot] or not item or usedByAnotherSet(item, id) then return nil end
            slots[#slots + 1] = slot
        end
    end
    return #slots > 0 and #slots <= 3 and slots or nil
end

local function saveSet(id)
    if InCombatLockdown() or not newPieces(id) then return end
    -- Saving uses the slots marked in the Equipment Manager, so mark this set's
    -- own ones and put your marks back afterwards.
    local marks, ignored = {}, Sets.GetIgnoredSlots(id) or {}
    for slot = FIRST_SLOT, LAST_SLOT do marks[slot] = Sets.IsSlotIgnoredForSave(slot) end
    local function mark(list)
        for slot = FIRST_SLOT, LAST_SLOT do
            if list[slot] then Sets.IgnoreSlotForSave(slot) else Sets.UnignoreSlotForSave(slot) end
        end
    end
    mark(ignored)
    Sets.SaveEquipmentSet(id)
    mark(marks)
    say("saved to \"" .. (setInfo(id) or "") .. "\".")
end

StaticPopupDialogs["SMARTGEARSETS_SAVE"] = {
    text = "Save %s to your set \"%s\"?",
    button1 = "Save",
    button2 = "Not now",
    OnAccept = function(_, id) saveSet(id) end,
    timeout = 30,
    whileDead = false,
    hideOnEscape = true,
    preferredIndex = 3,
}

local function checkNewGear()
    local state = db and db.state
    if not state or loading or applying or InCombatLockdown() then return end
    if state.current ~= nil or state.plan or state.base or state.carry or state.request then return end
    local best, bestIgnored
    for _, id in ipairs(Sets.GetEquipmentSetIDs() or {}) do
        local _, _, _, isEquipped, _, _, _, _, ignored = Sets.GetEquipmentSetInfo(id)
        if isEquipped then
            if id == state.lastSet then return end
            if not best or (ignored or 0) < bestIgnored then best, bestIgnored = id, ignored or 0 end
        end
    end
    if best then
        state.lastSet = best
        if ns.onSetChanged then ns.onSetChanged() end
        return
    end
    local id = state.lastSet
    local name = setInfo(id)
    if not name or not db.askSave then return end
    local slots = newPieces(id)
    if not slots then return end
    local links, key = {}, tostring(id)
    for _, slot in ipairs(slots) do
        links[#links + 1] = GetInventoryItemLink("player", slot) or "this item"
        key = key .. ":" .. GetInventoryItemID("player", slot)
    end
    if asked[key] then return end
    asked[key] = true
    StaticPopup_Show("SMARTGEARSETS_SAVE", table.concat(links, ", "), name, id)
end

local checkQueued
local function scheduleGearCheck()
    if checkQueued then return end
    checkQueued = true
    C_Timer.After(1, function()
        checkQueued = false
        checkNewGear()
    end)
end

-- Assignments -------------------------------------------------------------

function ns.situationsOf(id)
    local list = {}
    for _, group in ipairs({ ns.situations, ns.specs }) do
        for _, s in ipairs(group) do
            if db and id ~= nil and db.assign[s.key] == id then list[#list + 1] = s end
        end
    end
    return list
end

function ns.assign(key, id)
    db.assign[key] = id
    schedule()
    if ns.refreshSetRows then ns.refreshSetRows() end
end

function ns.toggle(id, key)
    if db.assign[key] == id then db.assign[key] = nil else db.assign[key] = id end
    schedule()
end

function ns.manualOnly(id)
    for key, assigned in pairs(db.assign) do
        if assigned == id then db.assign[key] = nil end
    end
    schedule()
end

function ns.db() return db end

-- A deleted set must not hand its situations to a new set with the same number.
local function dropDeletedSets()
    if loading then return end
    for key, id in pairs(db.assign) do
        if not setInfo(id) then db.assign[key] = nil end
    end
    for id in pairs(db.keys) do
        if not setInfo(id) then db.keys[id] = nil end
    end
    if db.state.lastSet and not setInfo(db.state.lastSet) then db.state.lastSet = nil end
end

-- Events --------------------------------------------------------------------

local frame = CreateFrame("Frame")
local handlers = {}

function handlers.ADDON_LOADED(name)
    if name ~= ADDON then return end
    SmartGearSetsDB = SmartGearSetsDB or {}
    db = SmartGearSetsDB
    if db.enabled == nil then db.enabled = true end
    if db.hover == nil then db.hover = true end
    if db.outdoorsOnly == nil then db.outdoorsOnly = true end
    if db.askSave == nil then db.askSave = true end
    if db.tiles == nil then db.tiles = true end
    db.folded = db.folded or {}
    if not db.schools then
        local _, class = UnitClass("player")
        db.schools = class == "PALADIN" and { [2] = true } or {} -- Holy
    end
    db.weapons = db.weapons or { shown = true }
    db.weapons.hidden = db.weapons.hidden or {}
    db.sets = db.sets or { shown = true }
    db.trinkets = db.trinkets or { shown = false }
    db.trinkets.hidden = db.trinkets.hidden or {}
    db.minimap = db.minimap or { shown = true, angle = 200, shape = "auto" }
    db.assign = db.assign or {}
    db.keys = db.keys or {}
    db.state = db.state or {}
    loading = true
end

function handlers.PLAYER_LEAVING_WORLD() loading = true end

function handlers.PLAYER_ENTERING_WORLD()
    C_Timer.After(1.5, function()
        loading = false
        if db then db.state.spec = activeSpec() end
        schedule()
        scheduleGearCheck()
    end)
end

function handlers.EQUIPMENT_SWAP_FINISHED(success, id)
    -- A late answer to one of the addon's own swaps must not count as your choice.
    local yours = playerSwap and playerSwap.id == id
    if playerSwap then ns.playerSwapDone(playerSwap, 0.3) end
    if applying then
        if id == applying.id then
            local token = applying
            C_Timer.After(0.3, function() finishApply(token) end)
        end
    elseif success and db and yours then
        dropCovered(id)
        db.state.retry = nil
        scheduleGearCheck()
    elseif db and yours and InCombatLockdown() and not db.state.request then
        ns.wearAfterCombat(id)
    end
end

function handlers.EQUIPMENT_SETS_CHANGED()
    if not db then return end
    if #(Sets.GetEquipmentSetIDs() or {}) > 0 then
        dropDeletedSets()
    else
        -- Either the last set is gone or the list is not loaded yet: look again.
        C_Timer.After(1, function()
            dropDeletedSets()
            ns.applyKeys()
        end)
    end
    schedule()
end

function handlers.PLAYER_REGEN_DISABLED()
    if applying then applying.combat = true end
end

function handlers.PLAYER_EQUIPMENT_CHANGED() scheduleGearCheck() end

function handlers.ACTIVE_TALENT_GROUP_CHANGED()
    if not db or loading then return end
    local spec = activeSpec()
    if not spec or spec == db.state.spec then return end
    db.state.spec = spec
    local id = db.assign["spec" .. spec]
    if db.enabled and id ~= nil and setInfo(id) then
        db.state.request = { id = id, normalGear = true }
        tellSetButton()
        schedule()
    end
end

function ns.wearAfterCombat(id)
    local name, isEquipped = setInfo(id)
    if not name then return end
    if isEquipped then
        -- Back to what you wear: whatever was waiting is off.
        db.state.request = nil
        tellSetButton()
        return
    end
    db.state.request = { id = id }
    tellSetButton()
    say("\"" .. name .. "\" goes on after combat.")
    schedule()
end

-- Automatic swaps wait until your own one has really arrived.
function ns.playerSwapDone(swap, delay)
    C_Timer.After(delay, function()
        if playerSwap ~= swap then return end
        if anythingLocked() and GetTime() - swap.started < LAG_LIMIT then
            ns.playerSwapDone(swap, 0.3)
            return
        end
        playerSwap = nil
        local name, isEquipped = setInfo(swap.id)
        if name and not isEquipped and not db.state.request and #missingItems(swap.id) == 0 then
            -- Some slots were still busy with another swap: once more, now that they are free.
            db.state.request = { id = swap.id }
        end
        tellSetButton()
        schedule()
    end)
end

-- Every way to put on a set, Blizzard's own buttons and macros included, ends here.
hooksecurefunc(Sets, "UseEquipmentSet", function(id)
    if ownCall or not db then return end
    if InCombatLockdown() then
        ns.wearAfterCombat(id)
    elseif applying then
        -- An automatic swap is still running: yours goes on right after it.
        db.state.request = { id = id }
        tellSetButton()
    else
        db.state.request = nil -- the latest choice wins
        local _, isEquipped = setInfo(id)
        if not isEquipped then
            playerSwap = { id = id, started = GetTime() }
            ns.playerSwapDone(playerSwap, SWAP_TIMEOUT)
        end
        tellSetButton()
        reportMissing(id)
    end
end)

for _, event in ipairs({ "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_UPDATE_RESTING",
    "ZONE_CHANGED_NEW_AREA", "PLAYER_CONTROL_GAINED", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do
    handlers[event] = function() schedule() end
end

frame:SetScript("OnEvent", function(_, event, ...) handlers[event](...) end)
for event in pairs(handlers) do frame:RegisterEvent(event) end

-- Swimming has no event of its own, and this also catches anything missed.
C_Timer.NewTicker(1, function() if not queued then update() end end)
