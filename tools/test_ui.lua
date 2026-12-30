local function obj() local o={scripts={},shown=false} return setmetatable(o,{__index=function(t,k)
 if k=="popoutButton" and rawget(t,"id") then return nil end
 if type(k)=="string" and k:match("^[A-Z]") then return function() return nil end end end}) end
local function frame(p) local f=obj(); f.parent=p
 function f:SetScript(k,v) self.scripts[k]=v end function f:HookScript(k,v) self.scripts[k]=v end
 function f:Show() self.shown=true end function f:Hide() self.shown=false if self.onhide then self.onhide() end end function f:IsShown() return self.shown end
 function f:GetParent() return self.parent end function f:IsMouseOver() return self.over end
 function f:CreateTexture() local t=obj() function t:SetTexture(x) self.tex=x end function t:SetShown(v) self.vis=v end return t end
 function f:CreateMaskTexture() return obj() end function f:CreateFontString() local t=obj() function t:SetText(x) self.txt=x end return t end return f end
local made={} function CreateFrame(_,_,p) local f=frame(p) made[#made+1]=f return f end
GameTooltip=frame() SlashCmdList={} ITEM_INVENTORY_LOCATION_PLAYER=0x100000
local pane=frame() pane.shown=false local row=frame() row.setID=1 row.text=obj()
pane.ScrollBox={ForEachFrame=function(_,f) f(row) end} PaperDollFrame={EquipmentManagerPane=pane}
local fl=frame() fl.buttonFrame=frame() fl.NavigationFrame=frame() EquipmentFlyoutFrame=fl
fl.onhide=function() if fl.button then fl.button.popoutButton.flyoutLocked=false end fl.button=nil end
function EquipmentFlyout_Show(s) if fl.shown and fl.button~=s then fl:Hide() end fl.button=s fl:Show() end
function EquipmentFlyoutPopoutButton_RefreshVisualState() end
function GetCursorInfo() end local combat=false function InCombatLockdown() return combat end INVSLOTS_EQUIPABLE_IN_COMBAT={[16]=true}
local bag={[1]=true,[16]=true} function GetInventoryItemsForSlot(id,t) t[0x100000+id]=5 if bag[id] then t[0x300001]=6 end end
local function slot(n,id) local s=frame() local a=frame() a.shown=true function a:SetShown(v) if v then self:Show() if self.scripts.OnShow then self.scripts.OnShow(self) end else self:Hide() end end rawset(s,"popoutButton",a) function s:GetID() return id end _G["Character"..n.."Slot"]=s return s end
EQUIPMENTFLYOUT_PLACEINBAGS_LOCATION=99 PaperDollItemsFrame={flyoutSettings={postGetItemsFunc=function(_,t,n) table.insert(t,1,98) table.insert(t,1,99) return n+2 end}}
local head,feet,mh=slot("Head",1),slot("Feet",8),slot("MainHand",16)
local hook function hooksecurefunc(_,f) hook=f end
local menu MenuUtil={CreateContextMenu=function(_,g) menu={} local r=setmetatable({},{__index=function(_,k) return function(_,l,s,t) menu[#menu+1]={k,l,s,t} end end}) g(nil,r) end}
local db={weapons={shown=true,hidden={}},sets={shown=true},trinkets={shown=false},minimap={shown=true},assign={mount=0},enabled=true,hover=true} local names={[0]="Tank",[1]="Mounted"}
local ns={say=print,schedule=function() end,db=function() return db end,setInfo=function(i) return i and names[i] end,
 situations={{key="mount",label="Mounted",icon="M"},{key="city",label="City",icon="C"}}}
ns.hasDualSpec=function() return true end ns.missingItems=function() return {"[x]"} end ns.specs={{key="spec1",label="Talents: Primary",icon="S"}} ns.openSettings=function() OPENED=true end ns.refreshSettings=function() end ns.situationsOf=function(id) local r={} for _,s in ipairs(ns.situations) do if db.assign[s.key]==id then r[#r+1]=s end end return r end
ns.toggle=function(id,k) db.assign[k]=db.assign[k]~=id and id or nil end ns.manualOnly=function(id) for k,v in pairs(db.assign) do if v==id then db.assign[k]=nil end end end
assert(loadfile("UI.lua"))("SmartGearSets",ns)
local w=made[1] local function tick(n) for i=1,n do if w.shown then w.scripts.OnUpdate(w,0.1) end end end
head.scripts.OnEnter(head) assert(fl.shown and fl.button==head) head.over=true tick(10) assert(fl.shown)
head.over=false tick(2) assert(fl.shown) fl.buttonFrame.over=true tick(9) assert(fl.shown) fl.buttonFrame.over=false tick(5) assert(not fl.shown) tick(1) assert(not w.shown)
feet.scripts.OnEnter(feet) assert(not fl.shown,"no choices") pane.shown=true pane.selectedSetID=1 feet.scripts.OnEnter(feet) assert(fl.shown,"ignore option") fl:Hide() tick(1)
mh.scripts.OnEnter(mh) head.scripts.OnEnter(head) assert(fl.button==head and not mh.popoutButton.flyoutLocked) fl:Hide() tick(1)
combat=true head.scripts.OnEnter(head) assert(not fl.shown) mh.scripts.OnEnter(mh) assert(fl.shown) fl:Hide() combat=false db.hover=false head.scripts.OnEnter(head) assert(not fl.shown)
hook(row) hook(row) local b=row.smartGearButton assert(b.plus.vis and not b.icon.vis) b.scripts.OnClick(b) assert(menu[2][2]:find("now Tank")) menu[2][4]() assert(b.icon.vis and b.ring.vis and not b.plus.vis and b.icon.tex=="M" and db.assign.mount==1) assert(menu[2][3]())
menu[3][4]() assert(b.count.txt==2) menu[7][4]() assert(menu[7][1]=="CreateRadio" and menu[7][3]() and next(db.assign)==nil) assert(b.plus.vis) b.scripts.OnEnter(b) b.scripts.OnLeave(b)
SlashCmdList.SMARTGEARSETS("auto") assert(db.enabled==false) local L={5,6} assert(PaperDollItemsFrame.flyoutSettings.postGetItemsFunc(head,L,2)==3 and #L==3 and L[1]==98)
local A=head.popoutButton pane.shown=true db.hover=true A:SetShown(true) assert(not A.shown,"arrow hidden") SlashCmdList.SMARTGEARSETS("hover") assert(A.shown,"arrow back") SlashCmdList.SMARTGEARSETS("hover") assert(not A.shown)
SlashCmdList.SMARTGEARSETS("") assert(OPENED) print("UI OK")
