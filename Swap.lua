-- Swap.lua: decides which set the current situation needs, puts it on, and
-- afterwards puts back exactly the items that were replaced.
local ADDON, ns = ...
local Sets = C_EquipmentSet

local FIRST_SLOT, LAST_SLOT = 1, 19
local SWIM_HOLD = 2        -- seconds out of water before it counts as leaving
local SWAP_TIMEOUT = 2.5   -- seconds to wait for the game to confirm a swap
local MAX_RESTORE_STEPS = 40

local db, loading, applying, manualDuringApply
local lastSwim = -100
local restoreSteps = 0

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

local function setInfo(id)
    if id == nil then return end
    local name, _, _, isEquipped = Sets.GetEquipmentSetInfo(id)
    return name, isEquipped
end
ns.setInfo = setInfo

local function wantedSet()
    if not db.enabled then return nil end
    for _, s in ipairs(ns.situations) do
        local id = db.assign[s.key]
        if id ~= nil and s.test() and setInfo(id) then return id end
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

local function forget()
    db.state.base, db.state.diff, db.state.plan = nil, nil, nil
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

local function finishApply(token)
    if applying ~= token then return end
    if manualDuringApply then
        forget()
    elseif not recordDiff() then
        C_Timer.After(0.3, function() finishApply(token) end)
        return
    end
    applying, manualDuringApply = nil, nil
    local name, isEquipped = setInfo(token.id)
    if name and not isEquipped and not InCombatLockdown() and db.state.diff then
        say("could not put on all of \"" .. name .. "\". Check that its items are in your bags.")
    end
    schedule()
end

local function apply(id)
    if Sets.EquipmentSetContainsLockedItems(id) then schedule(0.3) return end
    local _, isEquipped = setInfo(id)
    if isEquipped then
        forget()
        db.state.current = id
        return
    end
    local gear = snapshot()
    if not gear then schedule(0.5) return end
    db.state.base, db.state.diff, db.state.current = gear, nil, id
    local token = { id = id }
    applying = token
    Sets.UseEquipmentSet(id)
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
    local waiting, problem
    restoreSteps = restoreSteps + 1
    for slot = FIRST_SLOT, LAST_SLOT do
        if plan[slot] ~= nil then
            local result, why = restoreSlot(slot, plan[slot])
            if result == "done" then
                plan[slot] = nil
            elseif result == "moved" then
                waiting = true
                break
            elseif result == "wait" then
                waiting = true
            else
                problem = why
            end
        end
    end
    if waiting and restoreSteps < MAX_RESTORE_STEPS then
        schedule(0.12)
        return
    end
    if next(plan) then
        say("could not put all your previous gear back" .. (problem and (": " .. problem) or "") .. ".")
    end
    restoreSteps = 0
    forget()
    schedule()
end

local function beginRestore()
    local state, plan = db.state, {}
    for slot, change in pairs(state.diff or {}) do
        -- A slot you changed yourself in the meantime is left alone.
        if worn(slot) == change.to then plan[slot] = change.from end
    end
    state.diff, state.current = nil, nil
    restoreSteps = 0
    if next(plan) then state.plan = plan end
end

update = function()
    if not db or applying then return end
    local state = db.state
    local wanted = wantedSet()
    if not (state.plan or state.base) and wanted == state.current then return end
    if not canSwap() then schedule(0.5) return end
    -- Interrupted by a reload or logout in the middle of a swap.
    if state.base and not recordDiff() then schedule(0.5) return end
    if state.plan then restoreStep() return end
    if wanted == state.current then return end
    if state.current ~= nil then beginRestore() end
    if state.plan then restoreStep() return end
    if wanted ~= nil then apply(wanted) end
end

-- Assignments -------------------------------------------------------------

function ns.situationsOf(id)
    local list = {}
    for _, s in ipairs(ns.situations) do
        if db and id ~= nil and db.assign[s.key] == id then list[#list + 1] = s end
    end
    return list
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
    if loading or #(Sets.GetEquipmentSetIDs() or {}) == 0 then return end
    for key, id in pairs(db.assign) do
        if not setInfo(id) then db.assign[key] = nil end
    end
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
    if db.tiles == nil then db.tiles = true end
    db.folded = db.folded or {}
    if not db.schools then
        local _, class = UnitClass("player")
        db.schools = class == "PALADIN" and { [2] = true } or {} -- Holy
    end
    db.weapons = db.weapons or { shown = true }
    db.weapons.hidden = db.weapons.hidden or {}
    db.minimap = db.minimap or { shown = true, angle = 200, shape = "auto" }
    db.assign = db.assign or {}
    db.state = db.state or {}
    loading = true
end

function handlers.PLAYER_LEAVING_WORLD() loading = true end

function handlers.PLAYER_ENTERING_WORLD()
    C_Timer.After(1.5, function()
        loading = false
        schedule()
    end)
end

function handlers.EQUIPMENT_SWAP_FINISHED(success, id)
    if applying then
        if id == applying.id then
            local token = applying
            C_Timer.After(0.3, function() finishApply(token) end)
        elseif success then
            manualDuringApply = true
        end
    elseif success and db then
        -- You put a set on yourself: keep it, there is nothing to undo later.
        forget()
    end
end

function handlers.EQUIPMENT_SETS_CHANGED()
    if db then dropDeletedSets() schedule() end
end

for _, event in ipairs({ "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_UPDATE_RESTING",
    "ZONE_CHANGED_NEW_AREA", "PLAYER_CONTROL_GAINED", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do
    handlers[event] = function() schedule() end
end

frame:SetScript("OnEvent", function(_, event, ...) handlers[event](...) end)
for event in pairs(handlers) do frame:RegisterEvent(event) end

-- Swimming has no event of its own, and this also catches anything missed.
C_Timer.NewTicker(1, function() if not queued then update() end end)
