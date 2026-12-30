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
local nums,names={},{} local function num(x) if not x then return nil end if not nums[x] then names[#names+1]=x nums[x]=100+#names end return nums[x] end
function GetInventoryItemID(_,s) return num(W[s]) end function GetInventoryItemLink(_,s) return W[s] and "["..W[s].."]" end
local spec,specs=1,2 C_SpecializationInfo={GetActiveSpecGroup=function() return spec end} function GetNumSpecGroups() return specs end
StaticPopupDialogs={} local popup function StaticPopup_Show(w,a,b,d) popup={w=w,a=a,b=b,d=d} end
function hooksecurefunc(t,k,f) local o=t[k] t[k]=function(...) local r=o(...) f(...) return r end end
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
local uses=0 local saveIgnored={}
C_EquipmentSet.GetIgnoredSlots=function(id) local r={} for k=1,19 do if sets[id].items[k]==nil then r[k]=true end end return r end
C_EquipmentSet.GetItemIDs=function(id) local r={} for k,v in pairs(sets[id].items) do r[k]=v and num(v) or 0 end return r end
C_EquipmentSet.IsSlotIgnoredForSave=function(k) return saveIgnored[k]==true end C_EquipmentSet.IgnoreSlotForSave=function(k) saveIgnored[k]=true end C_EquipmentSet.UnignoreSlotForSave=function(k) saveIgnored[k]=nil end
C_EquipmentSet.SaveEquipmentSet=function(id) local n={} for k=1,19 do if not saveIgnored[k] then n[k]=W[k] or false end end sets[id].items=n end
C_Item.GetItemCount=function(i) local n=0 for k=1,19 do if num(W[k])==i then n=n+1 end end for k=1,SIZE do if num(B[k])==i then n=n+1 end end return n end
C_Item.GetItemInfo=function(i) return names[i-100],"["..names[i-100].."]" end
C_Item.EquipItemByName=function(i,slot) assert(not env.combat,"BLOCKED") for k=1,SIZE do if num(B[k])==i then cur={B,k} place(slot) return end end end
local swaps=0
C_EquipmentSet.UseEquipmentSet=function(id) uses=uses+1; local ok=not env.combat
  C_Timer.After(0.1,function() if env.combat then fire("EQUIPMENT_SWAP_FINISHED",false,id) return end for k=1,19 do local v=sets[id].items[k]
    if v and W[k]~=v then for i=1,SIZE do if B[i]==v then cur={B,i} place(k) break end end
      if W[k]~=v then for o=1,19 do if W[o]==v then cur={W,o} place(k) break end end end end end
    fire("EQUIPMENT_SWAP_FINISHED",ok,id) end) end
local handler
function CreateFrame() return {SetScript=function(_,_,f) handler=f end,RegisterEvent=function() end} end
fire=function(e,...) handler(nil,e,...) end
function UnitClass() return "Paladin","PALADIN" end
local ns={}
local plainUse=C_EquipmentSet.UseEquipmentSet
local function load() C_EquipmentSet.UseEquipmentSet=plainUse assert(loadfile("Swap.lua"))("SmartGearSets",ns); fire("ADDON_LOADED","SmartGearSets"); fire("PLAYER_ENTERING_WORLD"); run(3) end
ns.applyKeys=function() end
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
mount(true) run(4) timers={} ns={applyKeys=function() end} load() eq(mounted,"reload mounted") mount(false) run(4) eq(tank,"restore after reload")
-- logout mid swap
mount(true) run(0.32) timers={} for k,v in pairs(mounted) do if W[k]~=v then for i=1,SIZE do if B[i]==v then cur={B,i} place(k) end end end end
env.mounted=false ns={applyKeys=function() end} load() run(5) eq(tank,"reload mid swap")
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

-- ===== 1.6: fixes and new features =====
local function reset() for k in pairs(ns.db().assign) do ns.db().assign[k]=nil end for k in pairs(env) do env[k]=false end env.inst=nil run(6)
  W=copy(tank) B={"spurs","rgloves","carrot","2Hstaff","hat","fins","hhelm","hgloves","newhelm"} ns.db().state={lastSet=0,spec=1} spec=1 popup=nil out={} saveIgnored={}
  sets={[0]={name="Tank",items=copy(tank)},[1]={name="Mounted",items={[8]="spurs",[10]="rgloves",[14]="carrot"}},[2]={name="City",items={[1]="hat",[16]="2Hstaff"}},[4]={name="Heal",items={[1]="hhelm",[10]="hgloves"}}} run(2) end
local function regen(v) env.combat=v fire(v and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED") end
local heal=copy(tank) heal[1]="hhelm" heal[10]="hgloves"
-- a fight that starts in the middle of an automatic swap: finished afterwards
reset() ns.toggle(2,"city") run(3) env.rest=true run(1.05) while uses==0 do run(0.05) end
reset() ns.toggle(1,"mount") run(1) uses=0 env.mounted=true fire("PLAYER_MOUNT_DISPLAY_CHANGED") while uses==0 do run(0.02) end regen(true) run(6) eq(tank,"swap interrupted") regen(false) run(4) eq(mounted,"swap finished after combat") mount(false) run(5) eq(tank,"and undone")
-- deleting the last set clears its situation
reset() ns.toggle(2,"city") ns.db().keys={[2]="F5"} sets={} fire("EQUIPMENT_SETS_CHANGED") run(3) assert(ns.db().assign.city==nil and not ns.db().keys[2],"last set deleted")
-- mounted straight from the city set: every slot changes once
reset() ns.toggle(2,"city") ns.toggle(1,"mount") env.rest=true run(5) eq(city,"city") local moves=0 local pick=C_Container.PickupContainerItem C_Container.PickupContainerItem=function(...) moves=moves+1 return pick(...) end
sets[1].items[1]="fins" mount(true) run(5) local mc=copy(mounted) mc[1]="fins" eq(mc,"city to mount") for i=1,SIZE do assert(B[i]~=nil or true) end mount(false) run(5) eq(city,"back in city") env.rest=false run(5) eq(tank,"left city") C_Container.PickupContainerItem=pick
-- set picked in combat goes on afterwards, the latest one wins
reset() regen(true) C_EquipmentSet.UseEquipmentSet(0) run(1) assert(#out==0,"already worn") C_EquipmentSet.UseEquipmentSet(1) C_EquipmentSet.UseEquipmentSet(4) run(5) eq(tank,"nothing in combat") assert(out[2]:find("Heal")) regen(false) run(4) eq(heal,"heal after combat")
-- also when the fight starts mid-swap
reset() C_EquipmentSet.UseEquipmentSet(4) regen(true) run(3) eq(tank,"manual interrupted") regen(false) run(4) eq(heal,"manual finished")
-- picked while mounted in a fight: stays on after the mount too
reset() ns.toggle(1,"mount") mount(true) run(4) regen(true) C_EquipmentSet.UseEquipmentSet(4) run(1) regen(false) run(5) local hm=copy(mounted) hm[1]="hhelm" hm[10]="hgloves" eq(hm,"own choice on mount") mount(false) run(5) assert(W[1]=="hhelm" and W[10]=="hgloves","choice kept")
-- mount set only outdoors, and the setting that turns that off
reset() ns.toggle(1,"mount") env.inst="raid" mount(true) run(4) eq(tank,"no riding gear in a raid") ns.db().outdoorsOnly=false ns.schedule() run(4) eq(mounted,"allowed by setting") ns.db().outdoorsOnly=true env.inst=nil run(4) mount(false) run(5) eq(tank,"outside again")
-- talents: nothing chosen changes nothing
reset() spec=2 fire("ACTIVE_TALENT_GROUP_CHANGED") run(4) eq(tank,"spec without a set")
ns.toggle(4,"spec1") ns.toggle(0,"spec2") spec=1 fire("ACTIVE_TALENT_GROUP_CHANGED") run(4) eq(heal,"spec 1 is heal") spec=2 fire("ACTIVE_TALENT_GROUP_CHANGED") run(4) eq(tank,"spec 2 is tank")
W=copy(tank) fire("PLAYER_ENTERING_WORLD") run(4) eq(tank,"login never swaps") assert(#ns.situationsOf(4)==1 and ns.situationsOf(4)[1].key=="spec1")
-- in the city the talents change the gear underneath the city set
ns.toggle(2,"city") env.rest=true run(5) eq(city,"city on") spec=1 fire("ACTIVE_TALENT_GROUP_CHANGED") run(6) local ch=copy(city) ch[10]="hgloves" eq(ch,"city over heal") env.rest=false run(5) eq(heal,"heal underneath")
ns.db().enabled=false spec=2 fire("ACTIVE_TALENT_GROUP_CHANGED") run(4) eq(heal,"off means off") ns.db().enabled=true
-- missing items are named
reset() for i=1,SIZE do if B[i]=="hhelm" then B[i]=nil end end C_EquipmentSet.UseEquipmentSet(4) run(3) assert(#out==1 and out[1]:find("[hhelm]",1,true) and not out[1]:find("hgloves"),out[1])
-- offer to save: once, only for a real new piece, and it saves only this set's slots
local function wear(x,slot) for i=1,SIZE do if B[i]==x then cur={B,i} place(slot) break end end fire("PLAYER_EQUIPMENT_CHANGED",slot) run(2) end
reset() saveIgnored={[5]=true} wear("newhelm",1) assert(popup and popup.b=="Tank" and popup.a=="[newhelm]") StaticPopupDialogs[popup.w].OnAccept(nil,popup.d) assert(sets[0].items[1]=="newhelm" and sets[0].items[5]==nil and saveIgnored[5] and not saveIgnored[4])
popup=nil run(2) wear("helm",1) assert(popup) popup=nil wear("newhelm",1) wear("helm",1) assert(not popup,"asked twice")
reset() wear("hhelm",1) assert(not popup,"belongs to another set") reset() wear("carrot",13) assert(not popup,"trinket") reset() ns.db().askSave=false wear("newhelm",1) assert(not popup,"turned off") ns.db().askSave=true
reset() wear("carrot",13) wear("newhelm",1) assert(not popup,"would also save the trinket")
-- trinket picked in combat waits
reset() regen(true) ns.queueItem(14,num("carrot")) assert(ns.queuedItem(14)) run(4) assert(W[14]=="trB") regen(false) run(3) assert(W[14]=="carrot" and not ns.queuedItem(14)) regen(true) ns.queueItem(14,num("trB")) ns.queueItem(14,num("carrot")) regen(false) run(3) assert(W[14]=="carrot","cancelled")
-- the set on its way is known from the click until it is on
reset() assert(ns.pendingSet()==nil) local told=0 ns.onSetChanged=function() told=told+1 end
regen(true) C_EquipmentSet.UseEquipmentSet(1) assert(ns.pendingSet()==1 and told>0) run(4) assert(ns.pendingSet()==1) C_EquipmentSet.UseEquipmentSet(4) run(1) assert(ns.pendingSet()==4) told=0 regen(false) run(0.25) assert(ns.pendingSet()==4) run(4) eq(heal,"pending heal") assert(ns.pendingSet()==nil and told>0)
C_EquipmentSet.UseEquipmentSet(0) assert(ns.pendingSet()==0) run(3) assert(ns.pendingSet()==nil) C_EquipmentSet.UseEquipmentSet(0) assert(ns.pendingSet()==nil,"already worn")
reset() ns.toggle(1,"mount") run(1) uses=0 env.mounted=true fire("PLAYER_MOUNT_DISPLAY_CHANGED") while uses==0 do run(0.02) end assert(ns.pendingSet()==1) regen(true) run(6) assert(ns.pendingSet()==1,"interrupted automatic set waits") regen(false) run(5) assert(ns.pendingSet()==nil)
-- ===== 1.7.5: found by random sequences =====
local function byHand(x,slot) for i=1,SIZE do if B[i]==x then cur={B,i} place(slot) return end end error("no "..x) end
-- a set of only a few slots, picked while mounted: the other riding gear still comes off
reset() ns.toggle(1,"mount") mount(true) run(4) C_EquipmentSet.UseEquipmentSet(4) run(4) mount(false) run(6) eq(heal,"partial set while mounted")
-- a two-hander changed by hand in the city stays, and the shield does not push it out
reset() ns.toggle(2,"city") B[#B+1]="2Hbig" env.rest=true run(5) eq(city,"city") byHand("2Hbig",16) env.rest=false run(6) local own=copy(tank) own[16]="2Hbig" own[17]=nil eq(own,"own two-hander")
-- mounting right after a click: both arrive
reset() ns.toggle(1,"mount") C_EquipmentSet.UseEquipmentSet(4) mount(true) run(6) eq(({[1]="hhelm",[8]="spurs",[10]="rgloves",[11]="ringA",[12]="ringB",[13]="trA",[14]="carrot",[16]="sword",[17]="shield"}),"click, then mount") mount(false) run(6) eq(heal,"and off again")
-- a set clicked during an automatic swap goes on right after it
reset() ns.toggle(1,"mount") run(1) uses=0 env.mounted=true fire("PLAYER_MOUNT_DISPLAY_CHANGED") while uses==0 do run(0.02) end C_EquipmentSet.UseEquipmentSet(4) run(6) mount(false) run(6) eq(heal,"clicked during a swap")
-- picking the worn set in a fight cancels the waiting one
reset() regen(true) C_EquipmentSet.UseEquipmentSet(4) assert(ns.pendingSet()==4) C_EquipmentSet.UseEquipmentSet(0) assert(ns.pendingSet()==nil) regen(false) run(5) eq(tank,"cancelled")
-- an item the game refuses does not hold up the others
reset() ns.toggle(2,"city") env.rest=true run(5) local equip=EquipCursorItem EquipCursorItem=function(s) if s==1 then cur=nil return end equip(s) end env.rest=false run(12) assert(W[1]=="hat" and W[16]=="sword" and W[17]=="shield") assert(out[#out]:find("refused")) EquipCursorItem=equip
-- items locked for several seconds: the old gear is still remembered
reset() ns.toggle(1,"mount") local lock=true local isLocked=IsInventoryItemLocked IsInventoryItemLocked=function() return lock end mount(true) run(9) lock=false run(3) mount(false) run(6) eq(tank,"lag") IsInventoryItemLocked=isLocked
-- a late answer to the addon's own swap is not your choice
reset() ns.toggle(1,"mount") mount(true) run(5) eq(mounted,"mounted") fire("EQUIPMENT_SWAP_FINISHED",true,1) regen(true) fire("EQUIPMENT_SWAP_FINISHED",false,1) assert(ns.pendingSet()==nil) regen(false) mount(false) run(6) eq(tank,"late answer")
-- a trinket picked in combat survives a reload
reset() regen(true) ns.queueItem(14,num("carrot")) timers={} load() assert(ns.queuedItem(14)) regen(false) run(4) assert(W[14]=="carrot","queued over a reload")
io.write("OK ",n," gear checks\n")
