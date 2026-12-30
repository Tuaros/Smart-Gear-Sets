-- Mock client: the settings window and the keys, with combat refusing protected calls.
local combat=false local all,named={},{}
local function frame(t,p) local f={s={},at={},sh=true,t=t,p=p}
 function f:SetScript(k,v) self.s[k]=v end f.HookScript=f.SetScript function f:Show() local was=self.sh self.sh=true if not was and self.s.OnShow then self.s.OnShow(self) end end function f:Hide() local was=self.sh self.sh=false if was and self.s.OnHide then self.s.OnHide(self) end end
 function f:SetShown(v) assert(type(v)=="boolean") if v then self:Show() else self:Hide() end end function f:IsShown() return self.sh end function f:SetText(x) self.txt=x end function f:GetName() return self.n end
 function f:SetChecked(v) assert(type(v)=="boolean") self.c=v end function f:GetStringWidth() return 50 end function f:GetFrameLevel() return 1 end function f:SetPoint(...) self.pt={...} end
 function f:SetAttribute(k,v) assert(not combat,"BLOCKED") self.at[k]=v end function f:CreateTexture() return frame("tex",self) end function f:CreateFontString() local x=frame("text",self) all[#all+1]=x return x end
 function f:SetupMenu(g) self.gen=g self:GenerateMenu() end function f:GenerateMenu() self.m={} self.gen(self,setmetatable({},{__index=function(_,k) return function(_,l,a,b) self.m[#self.m+1]={l,a,b,k} end end})) end
 function f:SetDefaultText(x) self.def=x end
 return setmetatable(f,{__index=function(_,k) if type(k)=="string" and k:match("^[A-Z]") then return function() end end end}) end
function CreateFrame(_,n,p,t) local f=frame(t,p) f.n=n all[#all+1]=f if n then named[n]=f end return f end
UIParent=frame() GameTooltip=frame() UISpecialFrames={} tinsert=table.insert SOUNDKIT={} function PlaySound() end function PanelTemplates_SetNumTabs() end function PanelTemplates_SetTab(w,i) w.tab=i end
function InCombatLockdown() return combat end local binds={} function ClearOverrideBindings() assert(not combat) binds={} end function SetOverrideBindingClick(_,_,k,b) assert(not combat) binds[k]=b end
function GetBindingAction(k) return k=="SPACE" and "JUMP" or "" end function GetBindingName(a) return "Jump" end function GetBindingText(k) return "<"..k..">" end
function GetConvertedKeyOrButton(k) return ({LeftButton="BUTTON1",RightButton="BUTTON2",Button4="BUTTON4"})[k] or k end function IsKeyPressIgnoredForBinding(k) return k=="LSHIFT" end local shift=false function CreateKeyChordStringUsingMetaKeyState(k) return (shift and "SHIFT-" or "")..k end
local category Settings={RegisterCanvasLayoutCategory=function(f,n) return n end,RegisterAddOnCategory=function(c) category=c end}
local names={[0]="Tank",[2]="Heal"} C_EquipmentSet={GetEquipmentSetIDs=function() local r={} for k in pairs(names) do r[#r+1]=k end table.sort(r) return r end,GetEquipmentSetInfo=function(i) return names[i],900+i end}
local db={enabled=true,outdoorsOnly=true,askSave=true,hover=true,tiles=true,schools={[2]=true},keys={},assign={mount=0},weapons={shown=true},sets={shown=true},trinkets={shown=false},minimap={shown=true,shape="auto"}}
local said={} local ns={db=function() return db end,say=function(x) said[#said+1]=x end,setInfo=function(i) return i and names[i] end,hasDualSpec=function() return true end,schools={2,3,4,5,6,7},schoolLabel=function(s) return "School"..s end,
 situations={{key="mount",label="Mounted"},{key="city",label="City"}},specs={{key="spec1",label="Talents: Primary"},{key="spec2",label="Talents: Secondary"}},toggleSchool=function(s) db.schools[s]=not db.schools[s] or nil end,toggleGroup=function(k) db[k].shown=not db[k].shown end,
 toggle=function(id,k) db.assign[k]=db.assign[k]~=id and id or nil end,assign=function(k,v) db.assign[k]=v end,toggleHover=function() db.hover=not db.hover end,toggleMinimapButton=function() db.minimap.shown=not db.minimap.shown end}
for _,k in ipairs{"schedule","applyStats","placeMinimapButton","resetPositions","refreshSetRows"} do ns[k]=function() end end
assert(loadfile("Keys.lua"))("x",ns) local keys=all[1] assert(loadfile("Settings.lua"))("x",ns) assert(category=="Smart Gear Sets") ns.refreshSettings() keys.s.OnEvent(nil,"PLAYER_LOGIN")
for k,v in pairs{["SHIFT-NUMPADMULTIPLY"]="s-N*",["ALT-CTRL-SHIFT-F5"]="a-c-s-F5",["CTRL-BUTTON4"]="c-M4",NUMPAD7="N7",["SHIFT-NUMPADMINUS"]="s-N-",["-"]="-",["SHIFT--"]="s--",Q="Q"} do assert(ns.shortKeyText(k)==v,k.." "..tostring(ns.shortKeyText(k))) end assert(ns.shortKeyText(nil)==nil)
ns.openSettings() local W=named.SmartGearSetsSettings assert(W.sh and W.tab==1 and W.pages[1].sh and not W.pages[2].sh)
-- every checkbox shows and changes its setting
local checks={} for _,f in ipairs(all) do if f.t=="UICheckButtonTemplate" then checks[#checks+1]=f end end assert(#checks==15,#checks) local before={} for i,c in ipairs(checks) do before[i]=c.c c.s.OnClick(c) assert(c.c==not before[i],"check "..i) c.s.OnClick(c) assert(c.c==before[i]) end
-- set rows
local rows={} for _,f in ipairs(all) do if f.key and f.when then rows[#rows+1]=f end end assert(#rows==2 and rows[1].name.txt=="Tank" and rows[1].key.txt=="Not set" and rows[1].when.def=="Manual only")
assert(rows[1].when.m[1][2]() and not rows[2].when.m[1][2]()) rows[2].when.m[1][3]() assert(db.assign.mount==2 and rows[2].when.m[1][2]())
named.SmartGearSetsSettingsTab2.s.OnClick() assert(W.tab==2 and W.pages[2].sh and not W.pages[1].sh)
-- talents
local spec for _,f in ipairs(all) do if f.m and f.m[1] and f.m[1][1]=="Don't change anything" and not spec then spec=f end end assert(spec.m[1][2]()) spec.m[3][3]() assert(db.assign.spec1==2 and spec.m[3][2]() and not spec.m[1][2]()) spec.m[1][3]() assert(db.assign.spec1==nil)
-- keys: choose, modifier alone waits, conflict is told, same key moves, right-click removes
local function click(r,b) r.key.s.OnClick(r.key,b or "LeftButton") end click(rows[1]) local C for _,f in ipairs(all) do if f.title and f.s.OnKeyDown then C=f end end assert(C.sh)
shift=true C.s.OnKeyDown(C,"LSHIFT") assert(C.sh) C.s.OnKeyDown(C,"F5") shift=false assert(not C.sh and db.keys[0]=="SHIFT-F5" and binds["SHIFT-F5"]=="SmartGearSetsKey0" and named.SmartGearSetsKey0.at.equipmentset=="Tank" and rows[1].key.txt=="<SHIFT-F5>" and #said==0)
click(rows[2]) C.s.OnKeyDown(C,"SPACE") assert(db.keys[2]=="SPACE" and said[1]:find("instead of: Jump")) click(rows[1]) C.s.OnMouseDown(C,"Button4") assert(db.keys[0]=="BUTTON4" and not binds["SHIFT-F5"])
click(rows[1]) C.s.OnKeyDown(C,"SPACE") assert(db.keys[0]=="SPACE" and db.keys[2]==nil and binds.SPACE=="SmartGearSetsKey0") click(rows[1]) C.s.OnKeyDown(C,"ESCAPE") assert(not C.sh and db.keys[0]=="SPACE") click(rows[1],"RightButton") assert(not db.keys[0] and not next(binds))
click(rows[1]) C.s.OnKeyDown(C,"F1") names[0]="Tank 2" keys.s.OnEvent(nil,"EQUIPMENT_SETS_CHANGED") W.s.OnEvent(W) assert(named.SmartGearSetsKey0.at.equipmentset=="Tank 2" and rows[1].name.txt=="Tank 2")
combat=true click(rows[1]) assert(not C.sh) click(rows[1],"RightButton") assert(db.keys[0]=="F1") names[2]=nil keys.s.OnEvent(nil,"EQUIPMENT_SETS_CHANGED") combat=false keys.s.OnEvent(nil,"PLAYER_REGEN_ENABLED") W.s.OnEvent(W) assert(not rows[2].sh and binds.F1)
ns.openSettings() assert(not W.sh) print("SETTINGS OK")
