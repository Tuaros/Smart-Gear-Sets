local function obj(p) local o={sh=true,p=p,s={}} return setmetatable(o,{__index=function(t,k) if type(k)=="string" and k:match("^[A-Z]") and k~="Label" and k~="Value" and k~="Background" then return function() end end end}) end
local function frame(p,t) local f=obj(p) function f:Show() self.sh=true end function f:Hide() self.sh=false end function f:SetShown(v) assert(type(v)=="boolean") self.sh=v end
 function f:IsShown() return self.sh end function f:IsVisible() return self.sh end function f:SetScript(k,v) self.s[k]=v end f.HookScript=f.SetScript
 function f:SetHeight(h) self.h=h end function f:SetPoint(a,x,y) if type(y)=="number" then self.y=y end end
 function f:CreateTexture() local t=obj() function t:SetShown() end return t end function f:CreateFontString() local t=obj() function t:SetText(x) self.t=x end return t end
 if t=="CharacterStatFrameTemplate" then f.Label=f:CreateFontString() f.Value=f:CreateFontString() f.Background=f:CreateTexture() end return f end
local all={} function CreateFrame(_,_,p,t) local f=frame(p,t) f.t=t all[#all+1]=f return f end
CharacterStatsPaneScrollBox=frame() CharacterStatsPaneScrollBox.ScrollBox=frame() CharacterStatsPaneScrollBox.ScrollBar=frame()
ScrollUtil={InitScrollFrameWithScrollBar=function() end} GameTooltip=frame() SOUNDKIT={} function PlaySound() end HEALTH="Health" MANA="Mana" function UnitPowerType() return 0,"MANA" end
for i,n in ipairs{"Strength","Agility","Stamina","Intellect","Spirit"} do _G["SPELL_STAT"..i.."_NAME"]=n end
Enum={Damageclass={Arcane=6,Fire=2,Frost=4,Nature=3,Shadow=5}}
local val,secret={},false local function up(n) return {updateFunc=function(f) if secret then error("secret") end local v=val[n] or 5 f.Value:SetText(v) if f.Label then f.Label:SetText(n) end f:Show() return v end} end
PAPERDOLL_STATINFO=setmetatable({},{__index=function(_,k) return up(k) end}) function PaperDollFrame_SetResistance(f,_,c) if secret then error("s") end f.Value:SetText(c) return 0 end
local shield=true
PAPERDOLL_STATCATEGORIES={{categoryName="General",unit="player",stats={{stat="HEALTH"},{stat="POWER"},{stat="MOVESPEED"}}},{categoryName="Prim",unit="player",stats={{stat="STRENGTH"}}},
 {categoryName="Weapons",unit="player",stats={{stat="MH"},{stat="OH",hideAt=0}}},{categoryName="Def",unit="player",stats={{stat="BLOCK",hideAt=0,showFunc=function() return shield end},{stat="ARMOR"}}},{categoryName="Pet",unit="pet",stats={{stat="ARMOR"}}}}
local hook function hooksecurefunc(_,_,f) hook=f end val.OH=0
local db={tiles=true,folded={}} local ns={db=function() return db end}
assert(loadfile("Stats.lua"))("x",ns)
local content for _,f in ipairs(all) do if f.h then content=f end end
CharacterStatsPaneScrollBox.s.OnShow() local content for _,f in ipairs(all) do if f.h and not f.t then content=f end end
local H=function() return content.h end
-- weapons 22+18, defense 22+36, resist 22+48, gaps 12
assert(H()==40+58+70+12,H()) assert(not CharacterStatsPaneScrollBox.ScrollBox.sh)
local heads={} for _,f in ipairs(all) do if f.s.OnClick then heads[#heads+1]=f end end assert(#heads==3)
heads[1].s.OnClick() assert(H()==180-18) heads[3].s.OnClick() assert(H()==180-18-48) heads[1].s.OnClick() heads[3].s.OnClick() assert(H()==180 and next(db.folded)==nil)
shield=false hook() assert(H()==162) shield=true val.OH=7 hook() assert(H()==198)
secret=true val.OH=0 hook() assert(H()==198,"keeps last values") secret=false hook() assert(H()==180)
all[1].s.OnUpdate(all[1],1)
db.tiles=false ns.applyStats() assert(CharacterStatsPaneScrollBox.ScrollBox.sh and not all[1].sh) print("STATS OK")
