-- Simulated client: worn gear, bags, sets, timers.
local T, timers = 0, {}
local W, B, sets, cur = {}, {}, {}, nil  -- worn, bag, sets, cursor{from,...}
local env = {combat=false, mounted=false, swim=false, rest=false, inst=nil, taxi=false}
function GetTime() return T end
C_Timer = {After=function(d,f) timers[#timers+1]={t=T+d,f=f} end}
C_Timer.NewTicker=function(d,f) local function g() f() C_Timer.After(d,g) end C_Timer.After(d,g) end
local function run(sec) local stop=T+sec
  while true do local bi; for i,x in ipairs(timers) do if x.t<=stop and (not bi or x.t<timers[bi].t) then bi=i end end
    if not bi then break end local x=table.remove(timers,bi); T=math.max(T,x.t); x.f() end T=stop end
local out={}; function print(s) out[#out+1]=s end
function IsMounted() return env.mounted end function IsSwimming() return env.swim end function IsResting() return env.rest end
function IsInInstance() return env.inst~=nil, env.inst or "none" end
function InCombatLockdown() return env.combat end function UnitIsDeadOrGhost() return false end function UnitOnTaxi() return env.taxi end
function UnitCastingInfo() end function UnitChannelInfo() end
function GetCursorInfo() return cur and "item" end function CursorHasItem() return cur~=nil end
function IsInventoryItemLocked() return false end
function GetInventoryItemID(_,s) return W[s] and 1 end
ItemLocation={CreateFromEquipmentSlot=function(_,s) return {g=W[s],IsValid=function() return W[s]~=nil end} end,
 CreateFromBagAndSlot=function(_,b,i) return {g=B[i]} end}
C_Item={GetItemGUID=function(l) return l.g end}
NUM_BAG_SLOTS=0; local SIZE=16
C_Container={GetContainerNumSlots=function() return SIZE end,GetContainerItemInfo=function(b,i) return B[i] and {isLocked=false} end,
 GetContainerNumFreeSlots=function() local n=0 for i=1,SIZE do if not B[i] then n=n+1 end end return n,0 end,
 PickupContainerItem=function(b,i) if cur then local t,k=cur[1],cur[2]; local x=t[k]; t[k]=B[i]; B[i]=x; cur=nil elseif B[i] then cur={B,i} end end}
local function twoH(x) return x and x:sub(1,2)=="2H" end
local function place(slot) local t,k=cur[1],cur[2]; local x=t[k]; t[k]=W[slot]; W[slot]=x; cur=nil
  local function stow(s) for i=1,SIZE do if W[s] and not B[i] then B[i]=W[s] W[s]=nil end end end
  if slot==16 and twoH(x) then stow(17) end if slot==17 and twoH(W[16]) then stow(16) end end
function PickupInventoryItem(s) if W[s] then cur={W,s} end end
function EquipCursorItem(s) assert(not env.combat); place(s) end function ClearCursor() cur=nil end
local fire
C_EquipmentSet={GetEquipmentSetInfo=function(id) local s=sets[id]; if not s then return end
   local eq=true for k,v in pairs(s.items) do if (W[k] or false)~=v then eq=false end end return s.name,1,id,eq end,
 GetEquipmentSetIDs=function() local r={} for k in pairs(sets) do r[#r+1]=k end return r end,
 EquipmentSetContainsLockedItems=function() return false end}
local uses=0
C_EquipmentSet.UseEquipmentSet=function(id) uses=uses+1; local ok=not env.combat
  C_Timer.After(0.1,function() for k=1,19 do local v=sets[id].items[k]
    if v and W[k]~=v then for i=1,SIZE do if B[i]==v then cur={B,i} place(k) break end end
      if W[k]~=v then for o=1,19 do if W[o]==v then cur={W,o} place(k) break end end end end end
    fire("EQUIPMENT_SWAP_FINISHED",ok,id) end) end
local handler
function CreateFrame() return {SetScript=function(_,_,f) handler=f end,RegisterEvent=function() end} end
fire=function(e,...) handler(nil,e,...) end
function UnitClass() return "Paladin","PALADIN" end
local ns={}
local function load() assert(loadfile("Swap.lua"))("SmartGearSets",ns); fire("ADDON_LOADED","SmartGearSets"); fire("PLAYER_ENTERING_WORLD"); run(3) end
local n=0
local function show() local s="" for k=1,19 do s=s..k.."="..tostring(W[k]).." " end return s end
local function eq(want,label) n=n+1 for k=1,19 do if W[k]~=want[k] then error(label..": slot "..k.." want "..tostring(want[k]).."\n"..show().."\n"..table.concat(out,"\n"),2) end end end
local function copy(t) local r={} for k,v in pairs(t) do r[k]=v end return r end
local tank={[1]="helm",[8]="boots",[10]="gloves",[11]="ringA",[12]="ringB",[13]="trA",[14]="trB",[16]="sword",[17]="shield"}
W=copy(tank); B={"spurs","rgloves","carrot","2Hstaff","hat","fins"}
sets[0]={name="Tank",items=copy(tank)}
sets[1]={name="Mounted",items={[8]="spurs",[10]="rgloves",[14]="carrot"}}
sets[2]={name="City",items={[1]="hat",[16]="2Hstaff"}}
sets[3]={name="Swim",items={[8]="fins",[13]="trB"}} -- forces trinket swap between slots
load()
run(5); eq(tank,"nothing assigned"); assert(uses==0)
ns.toggle(1,"mount"); ns.toggle(2,"city"); ns.toggle(3,"swim")
local mounted=copy(tank); mounted[8]="spurs" mounted[10]="rgloves" mounted[14]="carrot"
local function mount(v) env.mounted=v fire("PLAYER_MOUNT_DISPLAY_CHANGED") end
mount(true) run(4) eq(mounted,"mount"); mount(false) run(4) eq(tank,"dismount")
-- quick mount/dismount
mount(true) run(0.25) mount(false) run(6) eq(tank,"instant dismount")
-- dismount in combat
mount(true) run(4) env.combat=true mount(false) run(5) eq(mounted,"combat holds"); env.combat=false fire("PLAYER_REGEN_ENABLED") run(4) eq(tank,"after combat")
-- 2H set displaces shield, comes back
env.rest=true run(5) local city=copy(tank) city[1]="hat" city[16]="2Hstaff" city[17]=nil eq(city,"city")
mount(true) run(5) eq(mounted,"mount in city uses base gear") mount(false) run(5) eq(city,"back to city") env.rest=false run(5) eq(tank,"leave city")
-- trinket moved between worn slots
env.swim=true run(5) assert(W[8]=="fins" and W[13]=="trB") env.swim=false run(1) assert(W[8]=="fins") run(6) eq(tank,"leave water")
-- manual item change while mounted is kept
mount(true) run(4) PickupInventoryItem(10) for i=1,SIZE do if B[i]=="gloves" then C_Container.PickupContainerItem(0,i) break end end
cur=nil; mount(false) run(4) eq(tank,"manual piece")
-- manual full set while in city sticks
env.rest=true run(5) C_EquipmentSet.UseEquipmentSet(0) run(3) eq(tank,"manual set stays in city") env.rest=false run(4) eq(tank,"and after city")
-- reload while mounted
mount(true) run(4) timers={} ns={} load() eq(mounted,"reload mounted") mount(false) run(4) eq(tank,"restore after reload")
-- logout mid swap
mount(true) run(0.32) timers={} for k,v in pairs(mounted) do if W[k]~=v then for i=1,SIZE do if B[i]==v then cur={B,i} place(k) end end end end
env.mounted=false ns={} load() run(5) eq(tank,"reload mid swap")
-- empty slot restored
W[14]=nil B[SIZE]="trB" mount(true) run(4) mount(false) run(4) assert(W[14]==nil,"empty slot") W[14]="trB" B[SIZE]=nil
-- missing item: warns once, no loop
for i=1,SIZE do if B[i]=="carrot" then B[i]=nil end end uses=0 out={} mount(true) run(20) assert(uses==1 and #out==1,"warn once "..uses.." "..#out) mount(false) run(4) eq(tank,"after partial")
-- instances, manual only, off, deletion
ns.toggle(1,"dungeon") env.inst="party" run(4) assert(W[8]=="spurs") ns.manualOnly(1) run(4) eq(tank,"manual only") env.inst=nil
ns.toggle(2,"city") ns.toggle(2,"city") env.rest=true run(5) assert(W[1]=="hat") ns.db().enabled=false ns.schedule() run(4) eq(tank,"disabled") ns.db().enabled=true run(5) assert(W[1]=="hat")
sets[2]=nil fire("EQUIPMENT_SETS_CHANGED") run(5) eq(tank,"deleted set") assert(ns.db().assign.city==nil)
-- taxi ignored
ns.toggle(1,"mount") env.rest=false env.taxi=true mount(true) run(5) eq(tank,"taxi")
io.write("OK ",n," gear checks\n")
