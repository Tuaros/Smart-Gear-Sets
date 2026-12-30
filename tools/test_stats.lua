local function obj(p) local o={sh=true,p=p,s={}} return setmetatable(o,{__index=function(t,k) if type(k)=="string" and k:match("^[A-Z]") and k~="Label" and k~="Value" and k~="Background" then return function() end end end}) end
local function frame(p,t) local f=obj(p) function f:Show() self.sh=true end function f:Hide() self.sh=false end function f:SetShown(v) assert(type(v)=="boolean") self.sh=v end
 function f:IsShown() return self.sh end function f:IsVisible() return self.sh end function f:SetScript(k,v) self.s[k]=v end f.HookScript=f.SetScript
 function f:GetFrameLevel() return 1 end function f:SetHeight(h) self.h=h end function f:SetPoint(a,x,y) if type(y)=="number" then self.y=y end end
 function f:CreateTexture() local t=obj() function t:SetShown() end return t end function f:CreateFontString() local t=obj() function t:SetText(x) self.t=x end return t end
 if t=="CharacterStatFrameTemplate" then f.Label=f:CreateFontString() f.Value=f:CreateFontString() f.Background=f:CreateTexture() end return f end
local all={} local BAR function CreateFrame(_,_,p,t) local f=frame(p,t) f.t=t function f:GetHeight() return 100 end if t=="MinimalScrollBar" then BAR=f f.pct=0 function f:SetScrollPercentage(v) self.pct=v end function f:GetScrollPercentage() return self.pct end function f:SetVisibleExtentPercentage(v) self.vis=v end end all[#all+1]=f return f end
CharacterStatsPaneScrollBox=frame() CharacterStatsPaneScrollBox.ScrollBox=frame() CharacterStatsPaneScrollBox.ScrollBar=frame()
GameTooltip=frame() SOUNDKIT={} function PlaySound() end HEALTH="Health" MANA="Mana" function UnitPowerType() return 0,"MANA" end
for i,n in ipairs{"Strength","Agility","Stamina","Intellect","Spirit"} do _G["SPELL_STAT"..i.."_NAME"]=n end SPELL_STAT1_NAME="Stärke" SPELL_STAT2_NAME="Сила"
Enum={Damageclass={Arcane=6,Fire=2,Frost=4,Nature=3,Shadow=5}}
local val,secret={},false local function up(n) return {updateFunc=function(f) if secret then error("secret") end local v=val[n] or 5 f.Value:SetText(v) if f.Label then f.Label:SetText(n) end f:Show() return v end} end
PAPERDOLL_STATINFO=setmetatable({},{__index=function(_,k) return up(k) end}) function PaperDollFrame_SetResistance(f,_,c) if secret then error("s") end f.Value:SetText(c) return 0 end
local shield=true
PAPERDOLL_STATCATEGORIES={{categoryName="General",unit="player",stats={{stat="HEALTH"},{stat="POWER"},{stat="MOVESPEED"}}},{categoryName="Prim",unit="player",stats={{stat="STRENGTH"}}},
 {categoryName="Weapons",unit="player",stats={{stat="MH"},{stat="OH",hideAt=0}}},{categoryName="Def",unit="player",stats={{stat="BLOCK",hideAt=0,showFunc=function() return shield end},{stat="ARMOR"}}},{categoryName="Mod",unit="player",stats={{stat="SPELLPOWER",hideAt=0}}},{categoryName="Pet",unit="pet",stats={{stat="ARMOR"}}}}
local hook function hooksecurefunc(_,_,f) hook=f end val.OH=0
val.SPELLPOWER=0 HIGHLIGHT_FONT_COLOR_CODE,FONT_COLOR_CODE_CLOSE="","" DAMAGE_SCHOOL2="Holy" function BreakUpLargeNumbers(x) return tostring(x) end function GetSpellBonusDamage(s) if secret then error("s") end return 360+s end
local db={tiles=true,folded={},schools={}} local ns={db=function() return db end,refreshSettings=function() end}
local combat,later=false,nil function InCombatLockdown() return combat end C_Timer={After=function(_,f) later=f end}
assert(loadfile("Stats.lua"))("x",ns)
local content for _,f in ipairs(all) do if f.h then content=f end end
CharacterStatsPaneScrollBox.s.OnShow() local content for _,f in ipairs(all) do if f.h and not f.t then content=f end end
local H=function() return content.h end
-- weapons 22+18, defense 22+36, resist 22+48, gaps 12
assert(H()==40+58+70+12,H()) assert(not CharacterStatsPaneScrollBox.ScrollBox.sh)
local heads={} for _,f in ipairs(all) do if f.s.OnClick and not f.text then heads[#heads+1]=f end end assert(#heads==4)
heads[1].s.OnClick() assert(H()==180-18) heads[4].s.OnClick() assert(H()==180-18-48) heads[1].s.OnClick() heads[4].s.OnClick() assert(H()==180 and next(db.folded)==nil)
shield=false hook() assert(H()==162) shield=true val.OH=7 hook() assert(H()==198)
secret=true val.OH=0 hook() assert(H()==198,"keeps last values") secret=false hook() assert(H()==180)
all[1].s.OnUpdate(all[1],1)
-- scrolling moves the list, folding keeps the place, short lists can't scroll
local tick=function() all[1].s.OnUpdate(all[1],.01) end BAR.pct=.5 tick() assert(content.y==40,content.y) BAR.pct=1 tick() assert(content.y==80 and BAR.vis==100/180)
BAR.pct=.5 tick() heads[1].s.OnClick() assert(H()==162 and math.abs(content.y-40)<1e-6) heads[1].s.OnClick() assert(math.abs(content.y-40)<1e-6) hook() tick() assert(math.abs(content.y-40)<1e-6,"refresh keeps place")
for i=1,4 do heads[i].s.OnClick() end assert(H()<=100 and content.y==0 and BAR.vis==1) for i=1,4 do heads[i].s.OnClick() end assert(H()==180)
-- schools: header appears even when the general value is 0 and hidden
local menu MenuUtil={CreateContextMenu=function(_,g) menu={} g(nil,setmetatable({},{__index=function(_,k) return function(_,l,a,b) menu[#menu+1]={l,a,b} end end})) end}
local row for _,f in ipairs(all) do if f.s.OnMouseUp and not row then row=f end end row.s.OnMouseUp(row) assert(#menu==7 and not menu[2][2]())
menu[2][3]() assert(db.schools[2] and H()==180+26+18,H()) local holy for _,f in ipairs(all) do if f.stat and f.stat.stat=="SCHOOL2" then holy=f end end assert(holy.Value.t=="362" and holy.Label.t:find("Holy") and holy.tooltip=="Holy spell damage 362")
secret=true hook() assert(holy.sh and holy.Value.t=="362") secret=false val.SPELLPOWER=339 hook() assert(H()==180+26+36) menu[2][3]() assert(not holy.sh and H()==180+26+18)
db.tiles=false ns.applyStats() assert(CharacterStatsPaneScrollBox.ScrollBox.sh and not all[1].sh) local ok1,ok2 for _,f in ipairs(all) do if f.caption then ok1=ok1 or f.caption.t=="Stä" ok2=ok2 or f.caption.t=="Сил" end end assert(ok1 and ok2,"labels") print("STATS OK")
-- window opened for the first time in a fight
local function fresh(login) all={} later=nil CharacterStatsPaneScrollBox=frame() CharacterStatsPaneScrollBox.ScrollBox=frame() CharacterStatsPaneScrollBox.ScrollBar=frame() db={tiles=true,folded={},schools={}}
 secret,combat=false,false val.STRENGTH=51 assert(loadfile("Stats.lua"))("x",ns) local reader for _,f in ipairs(all) do if f.s.OnEvent then reader=f end end
 if login then reader.s.OnEvent() later() assert(not all[1].sh,"stays closed") end secret,combat=true,true reader.s.OnEvent() if later then later() end CharacterStatsPaneScrollBox.s.OnShow()
 local t={} for _,f in ipairs(all) do if f.caption then t[f.caption.t or "?"]=f end end local rows=0 for _,f in ipairs(all) do if f.stat and f.known then rows=rows+1 end end return t,rows,reader end
local t,rows,reader=fresh(true) assert(t["Stä"].sh and t["Stä"].Value.t==51 and rows>=4,"read before the fight")
t,rows,reader=fresh(false) assert(t["Stä"].sh and t["Stä"].Value.t=="-" and rows==0) secret,combat=false,false reader.s.OnEvent() later() assert(t["Stä"].Value.t==51) print("STATS IN COMBAT OK")
-- live stats: Blizzard's page until the fight ends
local function liveBtn() for _,f in ipairs(all) do if f.text then return f end end end
t,rows,reader=fresh(true) local b,box=liveBtn(),CharacterStatsPaneScrollBox.ScrollBox assert(b.sh and b.text.t=="Show live stats" and not box.sh)
b.s.OnClick() assert(box.sh and not all[1].sh and b.sh and b.text.t=="Back to tiles") b.s.OnClick() assert(not box.sh and all[1].sh and b.sh) b.s.OnClick()
secret,combat=false,false reader.s.OnEvent(reader,"PLAYER_REGEN_ENABLED") assert(not box.sh and all[1].sh and not b.sh)
secret,combat=true,true reader.s.OnEvent(reader,"PLAYER_REGEN_DISABLED") later() assert(b.sh,"fight starts with the window open")
db.tiles=false ns.applyStats() assert(box.sh and not b.sh) print("LIVE STATS OK")
