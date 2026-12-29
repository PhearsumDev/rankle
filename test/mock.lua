-- Mock client. Unknown methods error, like the real one.
NOW=1000; TIMERS={}; CHAT={}; COMBAT=false; ALL={}
unpack=unpack or table.unpack
function wipe(t) for k in pairs(t) do t[k]=nil end return t end
function GetTime() return NOW end
function date() return "12:00" end
C_Timer={After=function(s,f) table.insert(TIMERS,{NOW+s,f}) end}
function run(sec) local stop=NOW+sec; while true do local bi for i,t in ipairs(TIMERS) do if t[1]<=stop and (not bi or t[1]<TIMERS[bi][1]) then bi=i end end
  if not bi then break end local t=table.remove(TIMERS,bi); NOW=math.max(NOW,t[1]); t[2]() end NOW=stop end
function InCombatLockdown() return COMBAT end
DEFAULT_CHAT_FRAME={AddMessage=function(_,m) table.insert(CHAT,m) end}
UISpecialFrames={}; SlashCmdList={}
local M={} -- methods
local function region(kind,parent) local r={kind=kind,parent=parent,points={},shown=true,alpha=1,scripts={},order=#ALL+1,children={}}
  setmetatable(r,{__index=function(t,k) local f=M[kind][k] or M.Region[k]; if f then return f end
    if type(k)=="string" and k:match("^[A-Z]%w+$") and not rawget(t,"_custom") then if PROBE and PROBE[k] then return nil end end return nil end})
  table.insert(ALL,r); if parent then table.insert(parent.children,r) end return r end
M.Region={}; local G=M.Region
function G:SetPoint(p,a,b,c,d) assert(type(p)=="string"); local rel,rp,x,y
  if type(a)=="table" then rel=a; if type(b)=="string" then rp=b;x=c;y=d else rp=p;x=b;y=c end
  elseif type(a)=="number" then rel=self.parent;rp=p;x=a;y=b elseif type(a)=="string" then rel=self.parent;rp=a;x=b;y=c else rel=self.parent;rp=p end
  for i,q in ipairs(self.points) do if q[1]==p then table.remove(self.points,i) break end end
  table.insert(self.points,{p,rel or UIParent,rp,x or 0,y or 0}) end
function G:GetPoint(i) local q=self.points[i or 1]; if q then return q[1],q[2],q[3],q[4],q[5] end end
function G:ClearAllPoints() self.points={} end
function G:SetAllPoints(o) self.points={}; self:SetPoint("TOPLEFT",o or self.parent); self:SetPoint("BOTTOMRIGHT",o or self.parent) end
function G:SetSize(w,h) self.w=w;self.h=h end
function G:SetWidth(w) assert(type(w)=="number"); self.w=w end
function G:SetHeight(h) assert(type(h)=="number"); self.h=h; if self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self) end end
function G:Show() if not self.shown then self.shown=true; if self.scripts.OnShow and self:IsVisible() then self.scripts.OnShow(self) end end end
function G:Hide() if self.shown then self.shown=false; if self.scripts.OnHide then self.scripts.OnHide(self) end for _,h in ipairs(self.hooks or {}) do h(self) end end end
function G:SetShown(v) if v then self:Show() else self:Hide() end end
function G:IsShown() return self.shown end
function G:IsVisible() local r=self while r do if not r.shown then return false end r=r.parent end return true end
function G:SetAlpha(a) self.alpha=a end
function G:SetParent(p) for i,c in ipairs(self.parent.children) do if c==self then table.remove(self.parent.children,i) break end end self.parent=p; table.insert(p.children,self) end
function G:GetWidth() local a=rect(self); return a and (a.r-a.l) or self.w or 0 end
function G:GetHeight() local a=rect(self); return a and (a.t-a.b) or self.h or 0 end
function G:GetRight() return rect(self).r end
function G:GetEffectiveScale() return 1 end
local FX={TOPLEFT=0,LEFT=0,BOTTOMLEFT=0,TOP=.5,CENTER=.5,BOTTOM=.5,TOPRIGHT=1,RIGHT=1,BOTTOMRIGHT=1}
local FY={TOPLEFT=1,TOP=1,TOPRIGHT=1,LEFT=.5,CENTER=.5,RIGHT=.5,BOTTOMLEFT=0,BOTTOM=0,BOTTOMRIGHT=0}
local depth=0
function rect(o) if o==UIParent then return {l=0,r=1400,b=0,t=900} end
  depth=depth+1; if depth>200 then depth=0 error("anchor loop") end
  local xs,ys={}, {}
  if o.isScrollChild then local p=rect(o.parent); depth=depth-1; if not p then return nil end local s=o.parent.scrollV or 0 return {l=p.l,r=p.l+(o.w or 0),t=p.t+s,b=p.t+s-(o.h or 0)} end
  for _,q in ipairs(o.points) do local a=rect(q[2]); if a then local fx,fy=FX[q[3]],FY[q[3]]
    xs[FX[q[1]]]=a.l+(a.r-a.l)*fx+q[4]; ys[FY[q[1]]]=a.b+(a.t-a.b)*fy+q[5] end end
  depth=depth-1
  local w,h=o.w,o.h
  if o.kind=="FontString" then w=w or MEASURE(o.txt or "",o.size); h=h or TEXTH(o.txt or "",o.size,o.wrap and o.w or nil) end
  local l,r,t,b
  if xs[0] and xs[1] then l,r=xs[0],xs[1] elseif xs[0] then l=xs[0];r=l+(w or 0) elseif xs[1] then r=xs[1];l=r-(w or 0) elseif xs[.5] then l=xs[.5]-(w or 0)/2;r=l+(w or 0) else return nil end
  if ys[0] and ys[1] then b,t=ys[0],ys[1] elseif ys[1] then t=ys[1];b=t-(h or 0) elseif ys[0] then b=ys[0];t=b+(h or 0) elseif ys[.5] then b=ys[.5]-(h or 0)/2;t=b+(h or 0) else return nil end
  return {l=l,r=r,t=t,b=b} end
M.Texture={}; local T=M.Texture
function T:SetColorTexture(r,g,b,a) assert(type(r)=="number" and type(b)=="number"); self.color={r,g,b,a or 1}; self.tex=nil end
function T:SetTexture(x) self.tex=x; self.color=nil end
function T:SetTexCoord() end  function T:SetDesaturated(v) self.desat=v end
M.FontString={}; local F=M.FontString
function F:SetFont(f,s,fl) assert(f and s and fl) self.size=s end
function F:SetText(s) assert(self.size,"font not set") self.txt=s==nil and "" or tostring(s) end
function F:GetText() return self.txt end
function F:SetTextColor(r,g,b,a) assert(type(r)=="number" and type(b)=="number"); self.tc={r,g,b} end
function F:SetShadowColor() end function F:SetShadowOffset() end
function F:SetJustifyH(j) self.just=j end function F:SetWordWrap(w) self.wrap=w end
function F:GetStringWidth() return MEASURE(self.txt or "",self.size) end
function F:GetStringHeight() return TEXTH(self.txt or "",self.size,self.wrap and self.w or nil) end
M.Frame={}; local R=M.Frame
function R:CreateTexture(n,layer,t,sub) local x=region("Texture",self); x.layer=layer or "ARTWORK"; x.sub=sub or 0 return x end
function R:CreateFontString(n,layer) local x=region("FontString",self); x.layer=layer or "ARTWORK"; x.sub=0 return x end
local OKS={Frame={OnShow=1,OnHide=1,OnEvent=1,OnUpdate=1,OnEnter=1,OnLeave=1,OnMouseDown=1,OnMouseUp=1,OnMouseWheel=1,OnDragStart=1,OnDragStop=1,OnSizeChanged=1},Button={OnClick=1},EditBox={OnTextChanged=1,OnEscapePressed=1,OnEnterPressed=1,OnTabPressed=1}}
function R:SetScript(s,f) assert(OKS.Frame[s] or (OKS[self.ftype] and OKS[self.ftype][s]),self.ftype.." has no "..s); self.scripts[s]=f; if f and s:match("^OnMouse[UD]") or s=="OnEnter" or s=="OnClick" then self.mouse=true end end
function R:GetScript(s) return self.scripts[s] end
function R:HookScript(s,f) assert(s=="OnHide") self.hooks=self.hooks or {} table.insert(self.hooks,f) end
KNOWN_EVENTS={ADDON_LOADED=1,PLAYER_LOGIN=1,UNIT_SPELLCAST_SUCCEEDED=1,SPELLS_CHANGED=1,SPELL_DATA_LOAD_RESULT=1,PLAYER_REGEN_ENABLED=1,PLAYER_LEVEL_UP=1,PLAYER_UPDATE_RESTING=1,ZONE_CHANGED_NEW_AREA=1,TRAINER_SHOW=1,TRAINER_CLOSED=1,TRAINER_UPDATE=1,PLAYER_MONEY=1,ACTIONBAR_SLOT_CHANGED=1,SKILL_LINES_CHANGED=1,CHAT_MSG_SYSTEM=1}
EVENTS={}
function R:RegisterEvent(e) assert(KNOWN_EVENTS[e],"unknown event "..e); EVENTS[e]=EVENTS[e] or {}; table.insert(EVENTS[e],self) end
function fire(e,...) for _,f in ipairs(EVENTS[e] or {}) do f.scripts.OnEvent(f,e,...) end end
for _,n in ipairs{"SetFrameStrata","SetToplevel","SetClampedToScreen","SetMovable","RegisterForDrag","StartMoving","StopMovingOrSizing","SetResizable","SetResizeBounds","StartSizing","Raise","EnableMouseWheel"} do R[n]=function(self) if n=="StopMovingOrSizing" then end end end
function R:EnableMouse(v) self.mouse=v end
M.Button=setmetatable({},{__index=R}); local B=M.Button
function B:SetEnabled(v) self.disabled=not v end function B:RegisterForClicks(...) self.clicks={...} end
function B:SetNormalTexture(t) self.ntex=t end function B:SetHighlightTexture() end
function B:Click(btn) assert(not self.disabled,"disabled click"); assert(self:IsVisible(),"click on hidden"); self.scripts.OnClick(self,btn or "LeftButton") end
M.EditBox=setmetatable({},{__index=R}); local E=M.EditBox
E.SetFont=F.SetFont E.SetTextColor=F.SetTextColor
function E:SetText(s) self.txt=tostring(s); if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self,false) end end
function E:GetText() return self.txt or "" end
for _,n in ipairs{"SetAutoFocus","SetTextInsets","ClearFocus","SetFocus","HighlightText","SetMultiLine","SetNumeric"} do E[n]=function() end end
M.ScrollFrame=setmetatable({},{__index=R}); local S=M.ScrollFrame
function S:SetScrollChild(c) c.isScrollChild=true end function S:SetVerticalScroll(v) self.scrollV=v end function S:GetVerticalScroll() return self.scrollV or 0 end
function CreateFrame(t,name,parent,tpl) assert(M[t],"frame type "..t); assert(not tpl); local f=region(t,parent); f.ftype=t; f.name=name; if name then _G[name]=f end return f end
UIParent=region("Frame",nil); UIParent.ftype="Frame"
function GetCursorPosition() return 0,0 end
TIP={}
GameTooltip={SetOwner=function() TIP={} end,ClearLines=function() TIP={} end,AddLine=function(_,l,r,g,b) assert(l) table.insert(TIP,l) end,AddDoubleLine=function(_,a,b) assert(a and b) table.insert(TIP,a.." || "..b) end,Show=function() end,Hide=function() end,NumLines=function() return #TIP end,
 SetSpellByID=function(self,id) if SPELLS[id] then table.insert(TIP,SPELLS[id].name.." (game tooltip)") for _,h in ipairs(TIPHOOK) do h(self,{id=id}) end end end}
TIPHOOK={}
Enum={SpellBookSpellBank={Player=0},SpellBookItemType={Spell=1,FutureSpell=2},TrainerType={General=0,Talents=1,Tradeskills=2,Pet=3},TooltipDataType={Spell=1}}
TooltipDataProcessor={AddTooltipPostCall=function(t,f) table.insert(TIPHOOK,f) end}
CLASSNAMES={WARRIOR="Warrior",PALADIN="Paladin",HUNTER="Hunter",ROGUE="Rogue",PRIEST="Priest",SHAMAN="Shaman",MAGE="Mage",WARLOCK="Warlock",DRUID="Druid"}
RAID_CLASS_COLORS={HUNTER={r=.67,g=.83,b=.45},MAGE={r=.25,g=.78,b=.92},DRUID={r=1,g=.49,b=.04},WARRIOR={r=.78,g=.61,b=.43},PRIEST={r=1,g=1,b=1}}
P={class="HUNTER",level=24,money=12000,race="NightElf",faction="Alliance",guid="Player-1"}
function UnitClass() return CLASSNAMES[P.class],P.class end function UnitLevel() return P.level end function UnitRace() return P.race,P.race end
function UnitFactionGroup() return P.faction,P.faction end function UnitGUID() return P.guid end function GetMoney() return P.money end
LOCALE="enUS" function GetLocale() return LOCALE end RESTING=false function IsResting() return RESTING end
function GetBuildInfo() return "1.60.1","71619","Dec 23 2026",16001 end
-- spells
SPELLS={}; IDS={}; KNOWNID={}
RANKWORD="Rank"
function defspell(name,rank,passive) local k=name.."|"..(rank or ""); if IDS[k] then return IDS[k] end local id=10000+#SPELLSEQ; table.insert(SPELLSEQ,id); SPELLS[id]={name=name,rank=rank and (RANKWORD.." "..rank) or nil,id=id,passive=passive}; IDS[k]=id return id end
SPELLSEQ={}
C_Spell={GetSpellSubtext=function(id) return SPELLS[id] and SPELLS[id].rank or "" end,GetSpellInfo=function(id) if type(id)=="string" then return nil end local s=SPELLS[id] return s and {name=s.name,iconID=id} end,IsSpellDataCached=function() return true end,RequestLoadSpellData=function() end,PickupSpell=function(id) CURSOR=id end}
C_SpellBook={}
BOOK={}
function C_SpellBook.GetNumSpellBookSkillLines() return 1 end
function C_SpellBook.GetSpellBookSkillLineInfo() return {name="General",iconID=1,itemIndexOffset=0,numSpellBookItems=#BOOK} end
function C_SpellBook.GetSpellBookItemInfo(i) local b=BOOK[i]; if not b then return nil end local s=SPELLS[b.id] return {name=s.name,subName=s.rank,spellID=b.id,itemType=b.future and 2 or 1,isPassive=s.passive} end
function C_SpellBook.IsSpellBookItemKnown(i) return not BOOK[i].future end
function C_SpellBook.PickupSpellBookItem(i) CURSOR=BOOK[i].id end
function C_SpellBook.IsSpellKnown(id) return KNOWNID[id] or false end
function learn(name,rank,passive) local id=defspell(name,rank,passive); KNOWNID[id]=true
  for i,b in ipairs(BOOK) do if SPELLS[b.id].name==name then b.id=id; b.future=nil return id end end table.insert(BOOK,{id=id}) return id end
ACTIONS={}; CURSOR=nil
function GetActionInfo(s) local a=ACTIONS[s]; if a then return a[1],a[2] end end
function GetCursorInfo() if CURSOR then return "spell" end end function ClearCursor() CURSOR=nil end
function PlaceAction(s) if CURSOR then local old=ACTIONS[s]; ACTIONS[s]={"spell",CURSOR}; CURSOR=old and old[2] or nil end end
MACROS={}; MAX_ACCOUNT_MACROS=120
function GetNumMacros() return #MACROS,0 end function GetMacroInfo(i) local m=MACROS[i]; if m then return m[1],1,m[2] end end
function EditMacro(i,n,ic,b) MACROS[i][2]=b end function GetMacroSpell(i) return nil end
SOUNDKIT={RAID_WARNING=8959}; function PlaySound(id) SOUND=id return true end
LINKHOOK={}; function SetItemRef(l) for _,h in ipairs(LINKHOOK) do h(l) end end function hooksecurefunc(n,f) assert(n=="SetItemRef") table.insert(LINKHOOK,f) end
Settings={RegisterCanvasLayoutCategory=function(p,n) OPTPAGE=p return {} end,RegisterAddOnCategory=function() end}
-- trainer
TR={list={},filter={available=true,unavailable=false,used=false},type=0,trade=false,refuse=false}
ClassTrainerFrame=CreateFrame("Frame","ClassTrainerFrame",UIParent); ClassTrainerFrame:SetSize(340,440); ClassTrainerFrame:SetPoint("TOPLEFT",20,-100); ClassTrainerFrame:Hide()
local function vis() local o={} for _,s in ipairs(TR.list) do local k=s.known() and "used" or (P.level>=s.level and s.req() and "available" or "unavailable"); if TR.filter[k] then table.insert(o,{s,k}) end end return o end
function GetNumTrainerServices() return #vis() end
function GetTrainerServiceInfo(i) local v=vis()[i]; if not v then return nil end return v[1].name,v[2],1,v[1].level,v[1].rank and ("Rank "..v[1].rank) or "","" end
function GetTrainerServiceLevelReq(i) local v=vis()[i]; if v[2]=='used' and NOLEVEL then return 0 end return v[1].level end function GetTrainerServiceCost(i) local v=vis()[i] return v[1].cost,v[1].prof or false end
function GetTrainerServiceIcon(i) return 132121 end
function GetTrainerServiceTypeFilter(t) return TR.filter[t] end
function SetTrainerServiceTypeFilter(t,v) assert(type(v)=="boolean"); TR.filter[t]=v; FILTERS=(FILTERS or 0)+1; if FILTERS>4000 then error("filter loop") end fire("TRAINER_UPDATE") end
function IsTradeskillTrainer() return TR.trade end
C_Trainer={GetTrainerType=function() return TR.type end}
C_TooltipInfo={GetTrainerService=function(i) local v=vis()[i] return {type=1,id=defspell(v[1].name,v[1].rank)} end}
BOUGHT={}
function BuyTrainerService(i) local v=vis()[i]; assert(v[2]=="available","bought unavailable"); if TR.refuse then return end assert(P.money>=v[1].cost,"overspent")
  P.money=P.money-v[1].cost; table.insert(BOUGHT,v[1].name.." "..(v[1].rank or "")); learn(v[1].name,v[1].rank); fire("SPELLS_CHANGED"); fire("PLAYER_MONEY"); fire("TRAINER_UPDATE") end
function openTrainer() ClassTrainerFrame:Show(); fire("TRAINER_SHOW") end
function closeTrainer() ClassTrainerFrame:Hide(); fire("TRAINER_CLOSED") end

-- maps: each map is a 1000x1000 yard square; map IDs 1411-1429,1438,1445.. laid out side by side per continent
function CreateVector2D(x,y) return {x=x,y=y,GetXY=function(v) return v.x,v.y end} end
MAPNAMES={}; CONT=function(m) return (m==1411 or m==1412 or m==1438 or m==1454 or m==1456 or m==1457 or m==1445 or m==1448 or m==1450 or m==1444 or m==1440) and 1 or 0 end
PMAP=1453; PX,PY=.5,.5
C_Map={GetBestMapForUnit=function() return PMAP end,GetPlayerMapPosition=function(m,u) if NOPOS then return nil end return CreateVector2D(PX,PY) end,
 GetWorldPosFromMapPos=function(m,p) assert(type(m)=="number" and p.x<=1 and p.y<=1); return CONT(m),CreateVector2D((m%60)*3000+p.x*1000,p.y*1000) end,
 GetMapInfo=function(m) return R.MAPS[m] and {name=R.MAPS[m]} end,CanSetUserWaypointOnMap=function(m) return not NOPIN end,SetUserWaypoint=function(p) PINNED=p end}
UiMapPoint={CreateFromCoordinates=function(m,x,y) assert(x<=1 and y<=1) return {m,x,y} end}
C_SuperTrack={SetSuperTrackedUserWaypoint=function(v) TRACK=v end}
SKILLS={} C_SkillInfo={GetSkillLineInfoByID=function(id) return SKILLS[id] end}
PROFS={} function GetProfessions() return PROFS[1] and 1,PROFS[2] and 2,nil,PROFS[4] and 4,PROFS[5] and 5 end
function GetProfessionInfo(i) local p=PROFS[i] return p[1],p[2],p[3],p[4],1,0,p[5],0 end
NPC=true function UnitExists(u) return u=="npc" and NPC end

WorldMapFrame=CreateFrame("Frame","WorldMapFrame",UIParent); WorldMapFrame:SetSize(700,500); WorldMapFrame:SetPoint("CENTER"); WorldMapFrame:Hide()
rawset(WorldMapFrame,"SetMapID",function(f,id) f.map=id end)
function OpenWorldMap(id) assert(not COMBAT,"map in combat") WorldMapFrame:Show() WorldMapFrame.map=id end
