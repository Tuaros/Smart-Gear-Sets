-- Mock client that refuses protected calls in combat, like the game does.
local combat=false local prot={SetAttribute=1,Show=1,Hide=1,SetShown=1,SetPoint=1,SetFrameStrata=1,ClearAllPoints=1,SetSize=1,StartMoving=1}
local function frame(secure) local raw={at={},s={},sh=true} local m={}
 function m:SetAttribute(k,v) self.at[k]=v end function m:GetAttribute(k) return self.at[k] end function m:Show() self.sh=true end function m:Hide() self.sh=false end function m:SetShown(v) assert(type(v)=="boolean") self.sh=v end function m:IsShown() return self.sh end
 function m:SetScript(k,f) self.s[k]=f end m.HookScript=m.SetScript function m:CreateFontString() return self:CreateTexture() end function m:GetCenter() return 100,self.cy or 100 end function m:GetTop() return (self.cy or 100)+18 end function m:GetEffectiveScale() return 1 end function m:GetHeight() return 1000 end
 function m:SetPoint(...) self.pt={...} end function m:GetPoint() return "CENTER",nil,"CENTER",5,6 end function m:GetFrameLevel() return 1 end function m:CreateAnimationGroup() local g=frame(false) function g:CreateAnimation() return frame(false) end return g end function m:SetText(x) self.txt=x end function m:SetCooldown(a,b) self.cd={a,b} end function m:SetSize(w,h) self.w,self.h=w,h end
 function m:CreateTexture() local t=frame(false) function t:SetTexture(x) self.tex=x end return t end
 return setmetatable(raw,{__index=function(_,k) if m[k] then if secure and prot[k] then return function(...) assert(not combat,"BLOCKED "..k) return m[k](...) end end return m[k] end if type(k)=="string" and k:match("^[A-Z]") then return function() end end end}) end
local all={} function CreateFrame(_,n,_,t) local f=frame(t~=nil) f.t=t all[#all+1]=f if n then _G[n]=f end return f end
UIParent=frame(false) GameTooltip=frame(false) function InCombatLockdown() return combat end function SecureHandlerSetFrameRef(b,k,f) b.refs=b.refs or {} b.refs[k]=f end
local worn={[16]=10,[17]=20} local bags={11,12,21,30} local fits={[16]={10,11,12},[17]={20,21,12},[18]={30}} bags.bank=99
function GetInventoryItemsForSlot(s,t) local n=0 for _,id in ipairs(fits[s]) do n=n+1 t[s*100+n]=id end if s==16 then t[9999]=99 end end
function EquipmentManager_GetLocationData(l) return {isBank=l==9999} end function GetInventoryItemID(_,s) return worn[s] end function GetInventoryItemTexture(_,s) return worn[s] and "tex"..worn[s] end
C_Item={GetItemInfoInstant=function(x) return x end,GetItemIconByID=function(i) return i end,GetItemInfo=function(i) return "n"..i,"[n"..i.."]" end}
local menu MenuUtil={CreateContextMenu=function(_,g) menu={} g(nil,setmetatable({},{__index=function(_,k) return function(_,l,a,b) menu[#menu+1]={k,l,a,b} end end})) end}
local db={weapons={shown=true,locked=false,hidden={}}} local ns={db=function() return db end,say=function() end}

local shift=false function IsShiftKeyDown() return shift end local cb={} EventRegistry={RegisterCallback=function(_,e,f) cb[e]=f end}
local rule function RegisterStateDriver(f,_,r) assert(not combat) rule=r f.sh=true end function UnregisterStateDriver() assert(not combat) rule=nil end
local opened ns.openSettings=function() opened=true end
assert(loadfile("Buttons.lua"))("x",ns) local ev=all[#all] assert(loadfile("Weapons.lua"))("x",ns)
local M,ML,O,OL=SmartGearSetsWeaponButton,SmartGearSetsWeaponList,SmartGearSetsOffHandButton,SmartGearSetsOffHandList
local fire=function(e) ev.s.OnEvent(nil,e) end fire("PLAYER_LOGIN")
local parents={} local function list(slots) local r={} for _,f in ipairs(all) do if f.t=="SecureActionButtonTemplate" and f.sh and f.entry and slots[f.entry.slot] then r[#r+1]=f end end return r end
local function mains() return list{[16]=1,[18]=1} end local function offs() return list{[17]=1} end
assert(#mains()==4 and #offs()==3 and M.at.choices==4 and O.at.choices==3 and M.sh and rule=="[equipped:Two-Hand] hide; show")
assert(mains()[1].at.macrotext=="/equipslot 16 item:10" and offs()[1].at.macrotext=="/equipslot 17 item:12" and mains()[4].at.macrotext=="/equipslot 18 item:30")
assert(mains()[1].worn.sh and not mains()[2].worn.sh and M.icon.tex=="tex10" and O.icon.tex=="tex17" or O.icon.tex=="tex20")
-- shift: nothing while closed, all items while open, click hides
shift=true fire("MODIFIER_STATE_CHANGED") assert(#mains()==4) ML:Show() ML.s.OnShow() local c=mains() assert(c[1].at["shift-type1"]=="")
c[2].s.PostClick(c[2]) assert(db.weapons.hidden[11] and #mains()==4) shift=false fire("MODIFIER_STATE_CHANGED") assert(#mains()==3)
mains()[2].s.PostClick(mains()[2]) assert(not db.weapons.hidden[12],"plain click never hides")
shift=true fire("MODIFIER_STATE_CHANGED") assert(#mains()==4) fire("PLAYER_REGEN_DISABLED") combat=true assert(#mains()==3)
fire("MODIFIER_STATE_CHANGED") mains()[1].s.PostClick(mains()[1]) assert(not db.weapons.hidden[10])
worn[16]=12 fire("PLAYER_EQUIPMENT_CHANGED") assert(M.icon.tex=="tex12") ns.toggleGroup("weapons") assert(db.weapons.shown) cb["EditMode.Enter"]() cb["EditMode.Exit"]()
combat=false fire("PLAYER_REGEN_ENABLED") assert(#mains()==4,"shift still held") c=mains() c[2].s.PostClick(c[2]) shift=false ML:Hide() ML.s.OnHide() assert(#mains()==4 and next(db.weapons.hidden)==nil)
-- four in a row, first row right above the button, the next one on top of it
fits[16]={10,11,12,13,14} fire("BAG_UPDATE_DELAYED") local c=mains() assert(#c==6 and ML.w==4*46 and ML.h==2*46 and ML.pt[1]=="BOTTOM") assert(c[1].pt[1]=="BOTTOMLEFT" and c[4].pt[2]==c[1].pt[2]+3*46 and c[4].pt[3]==c[1].pt[3] and c[5].pt[2]==c[1].pt[2] and c[5].pt[3]==c[1].pt[3]+46)
M.cy=900 fire("BAG_UPDATE_DELAYED") assert(ML.pt[1]=="TOP" and mains()[5].pt[3]==mains()[1].pt[3]-46 and mains()[1].pt[1]=="TOPLEFT","no room above") M.cy=nil fits[16]={10,11,12} fire("BAG_UPDATE_DELAYED") assert(ML.pt[1]=="BOTTOM")
-- moving only in Edit Mode
M.s.OnDragStart() M.s.OnDragStop() assert(not db.weapons.position) cb["EditMode.Enter"]() assert(M.at.editing==true) M.cy=970 M.s.OnDragStart() M.s.OnDragStop() assert(db.weapons.position[3]==5 and ML.pt[1]=="TOP") cb["EditMode.Exit"]() assert(M.at.editing==false)
M.s.OnMouseUp(M,"RightButton") assert(opened) ns.toggleGroup("weapons") assert(not M.sh and not O.sh and not rule) ns.toggleGroup("weapons") assert(M.sh and rule)
ns.resetPositions() assert(not db.weapons.position) fits[17]={} worn[17]=nil fire("BAG_UPDATE_DELAYED") assert(not rule and not O.sh) print("WEAPONS OK")
-- sets and trinkets on the same base
db.sets={shown=true} db.trinkets={shown=true,hidden={}} db.state={lastSet=2} local wornSet=2
C_EquipmentSet={GetEquipmentSetIDs=function() return {0,2} end,GetEquipmentSetInfo=function(id) return ({[0]="Tank",[2]="Heal"})[id],900+id,id,id==wornSet end}
ns.setInfo=function(id) local a,_,_,b=C_EquipmentSet.GetEquipmentSetInfo(id) return a,b end ns.missingItems=function() return {"[x]"} end
ns.keyOf=function(id) return id==0 and "F5" or nil end ns.shortKeyText=function(k) return k end ns.keyText=function(k) return k end local pend ns.pendingSet=function() return pend end local queue={} ns.queueItem=function(s,i) queue[s]=i ns.onQueueChanged() end ns.queuedItem=function(s) return queue[s] end
fits[13]={40,41} fits[14]={40,41} worn[13]=40 worn[14]=41 function GetInventoryItemCooldown() return 5,120 end
assert(loadfile("SetButton.lua"))("x",ns) assert(loadfile("Trinkets.lua"))("x",ns) fire("PLAYER_LOGIN")
local function of(l) local r={} for _,f in ipairs(all) do if f.t=="SecureActionButtonTemplate" and f.sh and f.entry and l(f) then r[#r+1]=f end end return r end
local S,T1=SmartGearSetsSetButton,SmartGearSetsTrinket1Button local sb=of(function(f) return f.entry.name end)
assert(#sb==2 and sb[1].at.type=="equipmentset" and sb[1].at.equipmentset=="Tank" and sb[2].worn.sh and not sb[1].worn.sh and S.icon.tex==902 and S.at.choices==2)
assert(sb[1].key.txt=="F5" and sb[2].key.txt=="") sb[1].s.OnEnter(sb[1]) sb[1].s.PostClick(sb[1]) assert(#of(function(f) return f.entry.name end)==2)
local tb=of(function(f) return f.entry.slot==13 end) assert(#tb==2 and tb[2].at.macrotext=="/equipslot [nocombat] 13 item:41" and T1.at.macrotext1=="/use 13" and T1.at.type1=="macro")
tb[2].s.PostClick(tb[2]) assert(not queue[13],"out of combat the game equips it") combat=true tb[2].s.PostClick(tb[2]) assert(queue[13]==41) wornSet=0 fire("EQUIPMENT_SETS_CHANGED") assert(sb[1].worn.sh) combat=false queue={} fire("PLAYER_REGEN_ENABLED")
cb["EditMode.Enter"]() assert(T1.at.macrotext1=="" and S.at.editing) cb["EditMode.Exit"]() assert(T1.at.macrotext1=="/use 13")
local function shownIcon() local r for _,f in ipairs(all) do if f.icon and not f.entry and f.s.OnShow and not f.t and f.sh and f.icon.tex and f.icon.tex>=900 then r=f.icon.tex end end return r end
assert(not shownIcon()) combat=true pend=0 ns.onSetChanged() assert(shownIcon()==900) pend=2 ns.onSetChanged() assert(shownIcon()==902) pend=nil ns.onSetChanged() assert(not shownIcon()) combat=false
S.s.OnDragStart() assert(not db.sets.position) cb["EditMode.Enter"]() S.s.OnDragStart() S.s.OnDragStop() assert(db.sets.position and not db.trinkets.position) cb["EditMode.Exit"]()
ns.toggleGroup("trinkets") assert(not T1.sh and S.sh and M.sh)
-- run the real secure snippet: entering one button closes every other list, also in combat
local names={"Weapon","OffHand","Set","Trinket1","Trinket2"} local L={} for _,n in ipairs(names) do L[n]=_G["SmartGearSets"..n.."List"] end
local function enter(n) local b=_G["SmartGearSets"..n.."Button"] local function wrap(f) return {Show=function() f.sh=true end,Hide=function() f.sh=false end,RegisterAutoHide=function() end,AddToAutoHide=function() end} end
 local env={self={GetFrameRef=function(_,k) return wrap(assert(b.refs[k],k)) end,GetAttribute=function(_,k) return b.at[k] end}} assert(load(b.at._onenter,"snippet","t",env))() end
combat=true for _,n in ipairs(names) do for _,l in pairs(L) do l.sh=true end enter(n) for m,l in pairs(L) do assert(l.sh==(m==n),n.." "..m) end end combat=false print("SETS AND TRINKETS OK")
-- a reload in the middle of a fight: placed when it ends
combat=true M.pt=nil fire("PLAYER_LOGIN") assert(M.pt==nil) combat=false fire("PLAYER_REGEN_ENABLED") assert(M.pt) print("PLACED AFTER COMBAT OK")
