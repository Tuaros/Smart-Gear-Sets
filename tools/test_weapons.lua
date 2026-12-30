-- Mock client that refuses protected calls in combat, like the game does.
local combat=false local prot={SetAttribute=1,Show=1,Hide=1,SetShown=1,SetPoint=1,SetFrameStrata=1,ClearAllPoints=1,SetSize=1,StartMoving=1}
local function frame(secure) local raw={at={},s={},sh=true} local m={}
 function m:SetAttribute(k,v) self.at[k]=v end function m:GetAttribute(k) return self.at[k] end function m:Show() self.sh=true end function m:Hide() self.sh=false end function m:SetShown(v) assert(type(v)=="boolean") self.sh=v end function m:IsShown() return self.sh end
 function m:SetScript(k,f) self.s[k]=f end m.HookScript=m.SetScript function m:CreateFontString() return self:CreateTexture() end function m:GetCenter() return 100,self.cy or 100 end function m:GetEffectiveScale() return 1 end function m:GetHeight() return 1000 end
 function m:SetPoint(...) self.pt={...} end function m:GetPoint() return "CENTER",nil,"CENTER",5,6 end function m:SetSize(w,h) self.w,self.h=w,h end
 function m:CreateTexture() local t=frame(false) function t:SetTexture(x) self.tex=x end return t end
 return setmetatable(raw,{__index=function(_,k) if m[k] then if secure and prot[k] then return function(...) assert(not combat,"BLOCKED "..k) return m[k](...) end end return m[k] end if type(k)=="string" and k:match("^[A-Z]") then return function() end end end}) end
local all={} function CreateFrame(_,n,_,t) local f=frame(t~=nil) f.t=t all[#all+1]=f if n then _G[n]=f end return f end
UIParent=frame(false) GameTooltip=frame(false) function InCombatLockdown() return combat end function SecureHandlerSetFrameRef() end
local worn={[16]=10,[17]=20} local bags={11,12,21,30} local fits={[16]={10,11,12},[17]={20,21,12},[18]={30}} bags.bank=99
function GetInventoryItemsForSlot(s,t) local n=0 for _,id in ipairs(fits[s]) do n=n+1 t[s*100+n]=id end if s==16 then t[9999]=99 end end
function EquipmentManager_GetLocationData(l) return {isBank=l==9999} end function GetInventoryItemID(_,s) return worn[s] end function GetInventoryItemTexture(_,s) return worn[s] and "tex"..worn[s] end
C_Item={GetItemInfoInstant=function(x) return x end,GetItemIconByID=function(i) return i end,GetItemInfo=function(i) return "n"..i,"[n"..i.."]" end}
local menu MenuUtil={CreateContextMenu=function(_,g) menu={} g(nil,setmetatable({},{__index=function(_,k) return function(_,l,a,b) menu[#menu+1]={k,l,a,b} end end})) end}
local db={weapons={shown=true,locked=false,hidden={}}} local ns={db=function() return db end,say=function() end}

local shift=false function IsShiftKeyDown() return shift end local cb={} EventRegistry={RegisterCallback=function(_,e,f) cb[e]=f end}
local rule function RegisterStateDriver(f,_,r) assert(not combat) rule=r f.sh=true end function UnregisterStateDriver() assert(not combat) rule=nil end
local opened ns.openSettings=function() opened=true end
assert(loadfile("Weapons.lua"))("x",ns) local ev=all[#all]
local M,ML,O,OL=SmartGearSetsWeaponButton,SmartGearSetsWeaponList,SmartGearSetsOffHandButton,SmartGearSetsOffHandList
local fire=function(e) ev.s.OnEvent(nil,e) end fire("PLAYER_LOGIN")
local parents={} local function list(slots) local r={} for _,f in ipairs(all) do if f.t=="SecureActionButtonTemplate" and f.sh and slots[f.slot] then r[#r+1]=f end end return r end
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
worn[16]=12 fire("PLAYER_EQUIPMENT_CHANGED") assert(M.icon.tex=="tex12") ns.toggleWeaponButton() assert(db.weapons.shown) cb["EditMode.Enter"]() cb["EditMode.Exit"]()
combat=false fire("PLAYER_REGEN_ENABLED") assert(#mains()==4,"shift still held") c=mains() c[2].s.PostClick(c[2]) shift=false ML:Hide() ML.s.OnHide() assert(#mains()==4 and next(db.weapons.hidden)==nil)
-- moving only in Edit Mode
M.s.OnDragStart() M.s.OnDragStop() assert(not db.weapons.position) cb["EditMode.Enter"]() assert(M.at.editing==true) M.cy=900 M.s.OnDragStart() M.s.OnDragStop() assert(db.weapons.position[3]==5 and ML.pt[1]=="TOP") cb["EditMode.Exit"]() assert(M.at.editing==false)
M.s.OnMouseUp(M,"RightButton") assert(opened) ns.toggleWeaponButton() assert(not M.sh and not O.sh and not rule) ns.toggleWeaponButton() assert(M.sh and rule)
ns.resetWeaponPosition() assert(not db.weapons.position) fits[17]={} worn[17]=nil fire("BAG_UPDATE_DELAYED") assert(not rule and not O.sh) print("WEAPONS OK")
