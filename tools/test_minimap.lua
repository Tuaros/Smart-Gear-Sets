-- Mock minimap: button placement for each shape, and the settings menu.
math.atan2=math.atan2 or math.atan
local function frame() local f={s={}} function f:SetScript(k,v) self.s[k]=v end f.HookScript=f.SetScript function f:GetWidth() return 190 end function f:GetHeight() return 190 end function f:GetFrameLevel() return 1 end function f:GetCenter() return 500,500 end function f:GetEffectiveScale() return 1 end
 function f:SetPoint(_,_,_,x,y) self.x,self.y=x,y end function f:SetShown(v) assert(type(v)=="boolean") self.sh=v end function f:SetMaskTexture() end function f:CreateTexture() return frame() end f.CreateMaskTexture=f.CreateTexture
 return setmetatable(f,{__index=function(_,k) if type(k)=="string" and k:match("^[A-Z]") then return function() end end end}) end
local all={} function CreateFrame() all[#all+1]=frame() return all[#all] end Minimap=frame() GameTooltip=frame() C_Timer={After=function(_,f) f() end}
local hook function hooksecurefunc(_,_,f) hook=f end local cx,cy=0,0 function GetCursorPosition() return cx,cy end
local db={weapons={shown=true},minimap={shown=true,angle=45,shape="auto"}} local ns={db=function() return db end,say=function() end,schedule=function() end,toggleHover=function() end,addSchools=function() end,applyStats=function() end,toggleWeaponButton=function() end}
assert(loadfile("Minimap.lua"))("x",ns) local B,ev=all[1],all[2] ev.s.OnEvent() local function at(x,y,m) assert(math.abs(B.x-x)<.01 and math.abs(B.y-y)<.01,(m or "").." "..B.x.." "..B.y) end
local d=100*math.cos(math.rad(45)) at(d,d,"round") hook(nil,"Interface/Buttons/WHITE8X8") at(100,100,"mask square") hook(nil,"ui-hud-minimap-frame-generic-mask") at(d,d,"round again")
function GetMinimapShape() return "SQUARE" end ns.placeMinimapButton() at(100,100,"told square") function GetMinimapShape() return "CORNER-TOPRIGHT" end ns.placeMinimapButton() at(d,d) GetMinimapShape=nil
db.minimap.shape="square" B.s.OnDragStart(B) cx,cy=300,450 B.s.OnUpdate() at(-100,-25,"left edge") cx,cy=500,900 B.s.OnUpdate() at(0,100,"top") db.minimap.shape="round" cx,cy=100,500 B.s.OnUpdate() at(-100,0) B.s.OnDragStop(B) assert(B.s.OnUpdate==nil)
local items={} local root root=setmetatable({},{__index=function(_,k) return function(_,l,a,b) items[#items+1]={l,a,b} return root end end}) MenuUtil={CreateContextMenu=function(_,g) g(nil,root) end}
B.s.OnClick(B) for _,i in ipairs(items) do if i[3] then i[2]() i[3]() i[2]() end end assert(db.enabled and db.tiles and db.minimap.shape=="square") ns.toggleMinimapButton() assert(B.sh==false) print("MINIMAP OK")
