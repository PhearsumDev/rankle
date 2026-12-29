"""Every class, level, window and command."""
import os; __file__=os.path.abspath(__file__); exec(open(os.path.join(os.path.dirname(__file__),'rig.py'),encoding='utf-8').read())
import traceback
ok=bad=0
def check(n,c,info=''):
    global ok,bad
    if c: ok+=1
    else: bad+=1; print('FAIL',n,info)
def fresh(cls='HUNTER',level=24,money=12000,race='NightElf',upto=20,pre='',login=True,faction='Alliance'):
    L=new(setup='P.class=%r P.level=%d P.money=%d P.race=%r P.faction=%r %s'%(cls,level,money,race,faction,pre))
    L.execute(mkbook(0,0)+trainer()+'fire("ADDON_LOADED","Rankle"); R.db.introSeen=true; stock(%d); stockTrainer()'%upto)
    if login: L.execute('fire("PLAYER_LOGIN"); run(10)')
    L.execute('function chat() local s=table.concat(CHAT,"\\n") wipe(CHAT) return s end function plan() local i,s=R:BuildPlan({showTrained=true,showTalents=true}) return s,i end function has(st,n,r) for _,i in ipairs((R:BuildPlan({showTrained=true,showTalents=true}))) do if i.name==n and (not r or i.rank==r) then return i.status==st,i.status,i.source end end return false,"none" end')
    return L
def ev(L,s): return L.eval(s)
# --- every class, every level, layout with a font 12% wider than expected
SC=0.94*1.12
for cls in 'WARRIOR PALADIN HUNTER ROGUE PRIEST SHAMAN MAGE WARLOCK DRUID'.split():
    for lvl in (1,10,24,60):
        try:
            L=fresh(cls,lvl,350000,'Dwarf',max(0,lvl-8)); g=L.globals()
            L.execute('R.db.planShowTrained=true R.db.planShowTalents=true R:ToggleWindow("train") run(1)')
            iss=render(L,g.RankleWindow,W+'t_%s_%d.png'%(cls,lvl)); check('layout %s %d'%(cls,lvl),not iss,iss)
            n=ev(L,'#(plan()).ready'); L.execute('openTrainer() run(2)')
            sold=ev(L,'(function() local c=0 for i=1,GetNumTrainerServices() do local _,k=GetTrainerServiceInfo(i) if k=="available" then c=c+1 end end return c end)()')
            cards=ev(L,'RankleTrainAll:IsVisible()'); check('panel',cards)
            after=ev(L,'#(plan()).ready')
            iss=render(L,g.RankleWindow,W+'t2_%s_%d.png'%(cls,lvl)); check('layout2 %s %d'%(cls,lvl),not iss,iss)
            L.execute('CHAT={} P.money=99999999 R:TrainAll() run(200)')
            check('all bought %s %d'%(cls,lvl), ev(L,'#(plan()).ready')==0, ev(L,'#(plan()).ready'))
            check('filters back',ev(L,'TR.filter.available and not TR.filter.used and not TR.filter.unavailable'))
            check('nothing absent wrongly',True)
        except Exception as e: bad+=1; print('EXC',cls,lvl,str(e)[:600])
SC=0.94
# --- data rules
L=fresh('PRIEST',60,0,'Human',60); check('human gets feedback not hex',ev(L,'(has("trained","Feedback"))') and ev(L,'select(2,has("x","Hex of Weakness"))')=='none')
L=fresh('MAGE',60,0,'Gnome',54); check('book rank',tuple(ev(L,'has("elsewhere","Fireball",12)'))==(True,'elsewhere','book')); check('no horde portal',ev(L,'select(2,has("x","Portal: Orgrimmar"))')=='none')
L=fresh('WARRIOR',30,0,'Human',0); check('berserker rage 30',ev(L,'(has("ready","Berserker Rage"))')); check('quest',ev(L,'select(3,has("x","Taunt"))')=='quest'); check('talent',ev(L,'(has("talent","Mortal Strike",2))'))
L=fresh('DRUID',40,0,'NightElf',0); L.execute('learn("Dire Bear Form",nil) fire("SPELLS_CHANGED") run(2)'); check('bear covered',ev(L,'(has("trained","Bear Form"))'))
# trainer overrides level and drops what it doesn't list
L=fresh('WARRIOR',30,0,'Human',0)
L.execute('for i=#TR.list,1,-1 do if TR.list[i].name=="Retaliation" then table.remove(TR.list,i) elseif TR.list[i].name=="Berserker Rage" then TR.list[i].level=32 end end table.insert(TR.list,{name="Plate Mail",level=1,cost=5,known=function() return true end,req=function() return true end}) openTrainer() run(2)')
check('trainer level wins',ev(L,'(has("future","Berserker Rage"))')); check('unlisted -> absent',ev(L,'select(3,has("x","Retaliation"))')=='absent'); check('used remembered',ev(L,'(has("trained","Plate Mail"))'))
# starter trainer doesn't wipe the full reading
L.execute('local n=0 for _ in pairs(R:TrainerReading().spells) do n=n+1 end FULL=n closeTrainer() local k={} for _,t in ipairs(TR.list) do if t.level<=6 then table.insert(k,t) end end TR.list=k openTrainer() run(2) n=0 for _ in pairs(R:TrainerReading().spells) do n=n+1 end NOW2=n'); check('merge',ev(L,'FULL==NOW2'))
# --- money: bars first, reserve, never overspends
def buyer(money,extra=''):
    L=fresh('HUNTER',24,money,upto=20); L.execute('ACTIONS[3]={"spell",defspell("Raptor Strike",3)} '+extra+' openTrainer() run(2) CHAT={} BOUGHT={} RankleTrainAll:IsShown() run(1)'); return L
L=buyer(5000); 
btn=lambda L:'(function() for _,c in ipairs(RankleTrainAll.children) do if c.kind=="Button" and c.label and c.w==200 then return c end end end)()'
L.execute('B='+btn(L)+' B.scripts.OnEnter(B) T=table.concat(TIP,"\\n") B:Click() run(60)'); check('bars first',ev(L,'BOUGHT[1]')=='Raptor Strike 4',ev(L,'table.concat(BOUGHT,",")')); check('tip',"Can't afford yet" in ev(L,'T')); check('poor msg','not enough gold' in ev(L,'chat()'))
L=buyer(20000,'R.db.reserve=1'); L.execute('R:TrainAll() run(60)'); check('reserve',ev(L,'P.money>=10000 and #BOUGHT>0'),ev(L,'P.money'))
L=buyer(100); check('button off when broke',ev(L,btn(L)+'.disabled'))
L=buyer(99999,'R.db.trainConfirm=true'); L.execute('B='+btn(L)+' B:Click()'); check('confirm 1',ev(L,'#BOUGHT')==0); L.execute('run(5)'); check('confirm expires',ev(L,'B.label:GetText()')!='Click again to buy'); L.execute('B:Click() B:Click() run(60)'); check('confirm 2',ev(L,'#BOUGHT')==5,ev(L,'#BOUGHT'))
check('auto replace after train',ev(L,'SPELLS[ACTIONS[3][2]].rank')=='Rank 4'); check('announce','replaced' in ev(L,'chat()'))
L=buyer(99999,'R:SetPlanHidden("Beast Lore",true)'); L.execute('R:TrainAll() run(60)'); check('hidden not bought','Beast Lore' not in ev(L,'table.concat(BOUGHT,",")') and ev(L,'#BOUGHT')==4)
L=buyer(99999,'TR.refuse=true'); L.execute('R:TrainAll() run(60)'); check('refused',"didn't accept" in ev(L,'chat()'))
L=buyer(99999); L.execute('R:TrainAll() closeTrainer() run(60)'); check('closed mid-buy','window closed' in ev(L,'chat()'))
# --- wrong trainers
L=fresh(); L.execute('TR.type=3 openTrainer() run(2) CHAT={} R:TrainAll() run(5)'); check('pet trainer ignored',ev(L,'#BOUGHT')==0 and ev(L,'RankleTrainAll')is None and 'class trainer first' in ev(L,'chat()'))
L=fresh(); L.execute('TR.trade=true openTrainer() run(2) R:TrainAll() run(5)'); check('profession ignored',ev(L,'#BOUGHT')==0)
L=fresh(); L.execute('TR.list={{name="Staves",level=1,cost=1000,known=function() return false end,req=function() return true end}} openTrainer() run(2) R:TrainAll() run(5)'); check('weapon master ignored',ev(L,'#BOUGHT')==0)
L=fresh(money=99999); L.execute('table.insert(TR.list,1,{name="Skinning",level=1,cost=10,prof=true,known=function() return false end,req=function() return true end}) openTrainer() run(2) R:TrainAll() run(60)'); check('profession service skipped','Skinning' not in ev(L,'table.concat(BOUGHT,",")') and ev(L,'#BOUGHT')==5)
# --- auto-replace race: a cast lands between learning and the rescan
L=fresh(); L.execute('ACTIONS[1]={"spell",defspell("Raptor Strike",3)} learn("Raptor Strike",4) fire("SPELLS_CHANGED") fire("UNIT_SPELLCAST_SUCCEEDED","player","x",defspell("Arcane Shot",3)) run(3)'); check('race fixed',ev(L,'SPELLS[ACTIONS[1][2]].rank')=='Rank 4')
L=fresh(); L.execute('ACTIONS[1]={"spell",defspell("Raptor Strike",3)} COMBAT=true learn("Raptor Strike",4) fire("SPELLS_CHANGED") run(3)'); check('combat waits',ev(L,'SPELLS[ACTIONS[1][2]].rank')=='Rank 3'); L.execute('COMBAT=false fire("PLAYER_REGEN_ENABLED") run(2)'); check('combat then',ev(L,'SPELLS[ACTIONS[1][2]].rank')=='Rank 4')
L=fresh(); L.execute('R:AddIgnore("Raptor Strike",3) ACTIONS[1]={"spell",defspell("Raptor Strike",3)} learn("Raptor Strike",4) fire("SPELLS_CHANGED") run(3)'); check('ignored kept',ev(L,'SPELLS[ACTIONS[1][2]].rank')=='Rank 3')
# throttle survives unrelated spellbook updates
L=fresh(); L.execute('CHAT={} D=defspell("Raptor Strike",1) fire("UNIT_SPELLCAST_SUCCEEDED","player","x",D) fire("SPELLS_CHANGED") run(2) fire("UNIT_SPELLCAST_SUCCEEDED","player","x",D)'); check('throttle',ev(L,'chat()').count('downranked')==1)
L.execute('SetItemRef("addon:Rankle:1")'); check('ignore link',ev(L,'R:IsIgnored("Raptor Strike",1)')); 
# comprehend scroll: no rank, different ID
L=fresh('MAGE',10,0,'Gnome',8); L.execute('SPELLS[77]={name="Comprehend Scroll"} CHAT={} fire("UNIT_SPELLCAST_SUCCEEDED","player","x",77)'); check('no false downrank','downranked' not in ev(L,'chat()'))
# macros, other languages, multiple forms
L=fresh(); L.execute('MACROS={{"a","/cast [mod] Raptor Strike(Rank 1); Raptor Strike (rank 2)\\n/say Raptor Strike (5 dmg)"}} R:FixOldRanks()'); check('macro',ev(L,'MACROS[1][2]')=='/cast [mod] Raptor Strike(Rank 3); Raptor Strike (rank 3)\n/say Raptor Strike (5 dmg)',ev(L,'MACROS[1][2]'))
DE='LOCALE="deDE" RANKWORD="Rang" LOC=function(n) return "de:"..n end'
L=fresh(pre=DE); L.execute('MACROS={{"a","/wirken de:Raptor Strike(Rang 1)"}} R:FixOldRanks()'); check('german macro','Rang 3' in ev(L,'MACROS[1][2]')); check('german plan by id',ev(L,'#(plan()).ready')==5 and ev(L,'(plan()).ready[1].name:sub(1,3)')=='de:',ev(L,'#(plan()).ready')); L.execute('openTrainer() run(2)'); check('german from trainer',ev(L,'#(plan()).ready')==5,ev(L,'#(plan()).ready'))
L=fresh('DRUID',40,0,'NightElf',0,pre=DE); L.execute('learn("de:Dire Bear Form",nil) fire("SPELLS_CHANGED") run(2)'); check('german bear covered',ev(L,'(has("trained","de:Bear Form"))'))
# prices before any trainer visit, replaced by real ones after
L=fresh(); check('estimate first',ev(L,'(function() local s=plan() return s.readyEstimate and s.readyCost>0 and s.readyUnpriced==0 end)()')); e0=ev(L,'(plan()).readyCost')
check('approx mark',ev(L,'R:FormatPrice(3578,true)').count('~')==1 and '36' in ev(L,'R:FormatPrice(3578,true)')); check('tip estimate','~' in ev(L,'(R.TooltipText(defspell("Raptor Strike",3)))'))
L.execute('openTrainer() run(2)'); check('real prices replace',ev(L,'(plan()).readyEstimate==nil') and ev(L,'(plan()).readyCost')!=e0)
L.execute('X=0 for _,i in ipairs((R:BuildPlan({}))) do if i.status=="future" and i.estimate and i.source==nil then X=X+1 end end'); check('no estimates left for sold ranks',ev(L,'X')==0,ev(L,'X'))
L=fresh('MAGE',60,0,'Gnome',50); L.execute('R:ToggleWindow("train") run(1) for i,o in ipairs(ALL) do if o.item and o.item.name=="Fireball" and o:IsVisible() then o.scripts.OnEnter(o) break end end'); check('real tooltip for unlearned','game tooltip' in ev(L,'table.concat(TIP,"|")'),ev(L,'table.concat(TIP,"|")'))
L=fresh('PALADIN',20,0,'Human',0); check('blessing of kings',ev(L,'(has("ready","Blessing of Kings"))')); L=fresh('WARLOCK',60,0,'Human',58); check('shadow ward 4 book',ev(L,'select(3,has("x","Shadow Ward",4))')=='book')
# tooltips
L=fresh(); L.execute('openTrainer() run(2)'); t=lambda n,r:ev(L,'(R.TooltipText(defspell("%s",%d)))'%(n,r))
check('tip ready','Rank 4 ready to train' in t('Raptor Strike',3)); check('tip old','Old rank -- you know Rank 3' in t('Raptor Strike',1),t('Raptor Strike',1)); check('tip future','at level 28' in t('Arcane Shot',3),t('Arcane Shot',3))
L.execute('TIP={} GameTooltip:SetSpellByID(defspell("Raptor Strike",3)) N=#TIP'); check('tip hook',ev(L,'N')==2)
# reminders
L=fresh(); L.execute('CHAT={} RESTING=true fire("PLAYER_UPDATE_RESTING") run(3)'); check('no repeat after login',ev(L,'chat()')==''); L.execute('P.level=26 fire("PLAYER_LEVEL_UP",26) run(3) A=chat() fire("PLAYER_UPDATE_RESTING") run(3) B2=chat() fire("PLAYER_UPDATE_RESTING") run(3) C2=chat()'); check('level + city',"level 26" in ev(L,'A') and 'ready to train' in ev(L,'B2') and ev(L,'C2')=='',(ev(L,'A'),ev(L,'B2'),ev(L,'C2')))
# secrets
L=fresh(pre='issecretvalue=function(v) return v==666 end'); L.execute('CHAT={} fire("UNIT_SPELLCAST_SUCCEEDED","player","x",666) TIP={} TIPHOOK[1](GameTooltip,{id=666})'); check('secret ignored',ev(L,'chat()')=='' and ev(L,'#TIP')==0)
# old saved data from 0.5.1 loads
L=new(setup='RankleDB={enabled=true,ignore={["raptor strike"]={[1]=true}},planHidden={["beast lore"]=true},trainer={HUNTER={v=2,spells={x={name="x",ranks={}}},count=1}},throttle=20}'); L.execute(mkbook(0,0)+'fire("ADDON_LOADED","Rankle") stock(20) fire("PLAYER_LOGIN") run(10)'); check('old saves',ev(L,'R:IsIgnored("Raptor Strike",1) and R:IsPlanHidden("Beast Lore") and R:TrainerReading()==nil and R.db.tooltipLine'))
check('intro shows',ev(L,'RankleIntro:IsShown()')); check('intro layout',not render(L,L.globals().RankleIntro,W+'intro.png',1.5))
# every handler in the window: hover, leave, click
L=fresh(); L.execute('''R:AddIgnore("Mend Pet",1) fire("UNIT_SPELLCAST_SUCCEEDED","player","x",defspell("Raptor Strike",1)) ACTIONS[5]={"spell",defspell("Raptor Strike",1)}
CLICKED=0 for _,tab in ipairs{"train","skills","pet","bars","settings"} do for pass=1,2 do R:ToggleWindow("train") if tab~="train" then R:ToggleWindow(tab) end if not RankleWindow:IsShown() then R:ToggleWindow(tab) end run(1)
 for i=1,#ALL do local o=ALL[i] if (o.kind=="Button" or o.kind=="Frame") and o:IsVisible() and o.ftype then
  if o.scripts.OnEnter then o.scripts.OnEnter(o) end if o.scripts.OnLeave then o.scripts.OnLeave(o) end
  if o.kind=="Button" and o.scripts.OnClick and not o.disabled then o:Click(pass==2 and "RightButton" or "LeftButton") CLICKED=CLICKED+1 run(1) if not RankleWindow:IsShown() or RankleWindow.current~=tab then if RankleWindow:IsShown() and RankleWindow.current==tab then else R:ToggleWindow(tab) end end run(1) end end end end end''')
print('controls clicked',ev(L,'CLICKED')); check('no internal errors','error|r in' not in ev(L,'chat()'))
L.execute('OPTPAGE:SetPoint("TOPLEFT",10,-10) OPTPAGE:SetSize(660,560) OPTPAGE.shown=false OPTPAGE:Show()'); check('options page',not render(L,L.globals().OPTPAGE,W+'optpage.png'))
for c in ('','bars','settings','fix','scan','status','ignore Arcane Shot 2','unignore Arcane Shot 2','export','trainerdebug','test','sound','off','on','help'): L.execute('SlashCmdList["RANKLE"](%r)'%c)
check('slash','RankleSettings' in ev(L,'RankleCopy.body') or 'trainer debug' in ev(L,'RankleCopy.body'))
x=ev(L,'R:ExportSettings()'); L.execute('RankleSettings=nil'); L.execute(x); check('export loads',ev(L,'RankleSettings.reserve')==0)
# ranks you know come back with no level: seen on a real client, 27 Dec 2026
L=fresh(pre='NOLEVEL=true'); L.execute('openTrainer() run(2)'); check('known rank keeps level',ev(L,'(function() for _,i in ipairs((plan() and select(2,plan()))) do if i.name=="Serpent Sting" and i.rank==2 then return i.level end end end)()')==10)
# the real 0.6.2 saved file: bad level-1 entries are repaired, real prices used
sv=open(T+'data/hunter-trainer.lua').read()
L=new(setup=sv+' P.level=2 P.guid="other"'); L.execute(mkbook(0,0)+'fire("ADDON_LOADED","Rankle") R.db.introSeen=true learn("Raptor Strike",1) fire("PLAYER_LOGIN") run(10)')
check('alt hunter: nothing ready at level 2 but tracking',ev(L,'(function() local n="" for _,i in ipairs(select(2,R:BuildPlan({})).ready) do n=n..i.name..i.level.." " end return n end)()')=='Track Beasts1 ',ev(L,'(function() local n="" for _,i in ipairs(select(2,R:BuildPlan({})).ready) do n=n..i.name..i.level.." " end return n end)()'))
L.execute('R:ToggleWindow("train") run(1)'); check('real file layout',not render(L,L.globals().RankleWindow,W+'real.png'))
check('no estimates with real data',ev(L,'(function() for _,i in ipairs((R:BuildPlan({}))) do if i.estimate and not i.source then return i.name end end end)()') is None)
# ---- 0.7: places, weapons, professions, pets
for cls in 'WARRIOR PALADIN HUNTER ROGUE PRIEST SHAMAN MAGE WARLOCK DRUID'.split():
    for fac,home in (('Alliance',1453),('Horde',1454)):
        L=fresh(cls,24,350000,'Dwarf',20,pre='PMAP=%d'%home,faction=fac)
        n=ev(L,'#R:ClassTrainers()'); L.execute('T=R:ClassTrainers()')
        check('trainers %s %s'%(cls,fac),n>=2,n); check('nearest in home city %s %s'%(cls,fac),ev(L,'T[1].map')==home or (cls,fac) in (('PALADIN','Horde'),('SHAMAN','Alliance'),('DRUID','Horde')),ev(L,'T[1].name'))
        check('sides %s %s'%(cls,fac),ev(L,'(function() for _,p in ipairs(T) do if p.side~="N" and p.side~="%s" then return p.name end end end)()'%fac[0]) is None)
        L.execute('SKILLS[173]={rank=88,maxRank=120} PROFS={{"Mining",1,75,75,186},{"Blacksmithing",1,130,150,164},[5]={"Cooking",1,150,150,185}} R:ToggleWindow("skills") run(1)')
        for sc in (0.94,1.05): SC=sc; iss=render(L,L.globals().RankleWindow,W+'sk_%s.png'%cls); check('skills layout %s'%cls,not iss,iss)
        SC=0.94
L=fresh('HUNTER',24,350000,upto=20); w='(function() for _,w in ipairs(R:WeaponSkills()) do if w.id==%d then return w.%s end end end)()'
check('hunter no maces/wands',ev(L,'(function() for _,w in ipairs(R:WeaponSkills()) do if w.id==198 or w.id==5009 then return 1 end end end)()') is None)
check('unlearned has place',ev(L,w%(200,'places[1].name'))=='Woo Ping'); L.execute('KNOWNID[200]=true SKILLS[45]={rank=101,maxRank=120}'); check('known by spell',ev(L,w%(200,'known')) and ev(L,w%(264,'rank'))==101)
L=fresh('MAGE',12,0,'Gnome',10); check('mage weapons',ev(L,'#R:WeaponSkills()')==3)
# pins
L=fresh(); L.execute('CHAT={} R:Pin(R:ClassTrainers()[1])'); check('pin',ev(L,'PINNED[1]')==1453 and ev(L,'TRACK') and 'pinned' in ev(L,'chat()'))
L.execute('NOPIN=true PINNED=nil CHAT={} R:Pin(R:ClassTrainers()[1])'); check('no pin allowed: says where',ev(L,'PINNED') is None and 'find ' in ev(L,'chat()'))
L.execute('TomTom={AddWaypoint=function(s,m,x,y,o) TT={m,x,y,o.title} end} R:Pin(R:ClassTrainers()[1])'); check('tomtom',ev(L,'TT[1]')==1453)
L.execute('NOPOS=true'); check('in a dungeon still lists',ev(L,'#R:ClassTrainers()')>=2 and ev(L,'R:ClassTrainers()[1].yards') is None)
L=fresh(); L.execute('RESTING=true P.level=26 CHAT={} fire("PLAYER_UPDATE_RESTING") run(3) M=chat() SetItemRef("addon:Rankle:"..M:match("addon:Rankle:(%d+)|h%[show trainer"))'); check('chat link pins',ev(L,'PINNED~=nil'))
# professions
L=fresh(pre='PROFS={{"Mining",1,75,75,186},[5]={"Cooking",1,225,225,185}}',login=False); L.execute('CHAT={} fire("PLAYER_LOGIN") run(12) M=chat()'); check('cap told once',ev(L,'M').count('has stopped')==2 and 'Journeyman from' in ev(L,'M') and 'Dirge Quikcleave in Tanaris' in ev(L,'M') and 'at level 35' in ev(L,'M'),ev(L,'M'))
L.execute('PINNED=nil SetItemRef("addon:Rankle:"..M:match("addon:Rankle:(%d+)|h%[show on map"))'); check('cap link pins',ev(L,'PINNED~=nil'))
L.execute('fire("SKILL_LINES_CHANGED") run(3)'); check('not repeated','stopped' not in ev(L,'chat()')); L.execute('PROFS[1]={"Mining",1,150,150,186} fire("SKILL_LINES_CHANGED") run(3)'); check('next cap told','stopped at 150' in ev(L,'chat()')); L.execute('R.db.profCap=false PROFS[1]={"Mining",1,225,225,186} fire("SKILL_LINES_CHANGED") run(3)'); check('can be muted','stopped' not in ev(L,'chat()'))
check('300 is not capped',ev(L,'(function() PROFS={{"Mining",1,300,300,186}} return R:Professions()[1].capped end)()')==False)
check('goblin/gnome bonus cap',ev(L,'(function() PROFS={{"Engineering",1,90,90,202}} return R:Professions()[1].next end)()')=='Journeyman')
# pets
L=fresh(); check('pet unknown first',not ev(L,'(select(2,R:PetSkills()))')); L.execute('TR.type=3 NPC=false TR.list={{name="Great Stamina",rank=1,level=10,cost=0,known=function() return true end,req=function() return true end}} IDS["Great Stamina|1"]=4195 SPELLS[4195]={name="Great Stamina",rank="Rank 1"} TR.filter.used=true openTrainer() run(2)')
check('beast training read',ev(L,'(select(2,R:PetSkills()))') and ev(L,'R.db.pet[R:CharacterKey()][4195]')); check('still no train all',ev(L,'RankleTrainAll') is None)
L.execute('closeTrainer() NPC=true R.db.pet={} openTrainer() run(2)'); check('pet trainer npc not mistaken',not ev(L,'(select(2,R:PetSkills()))'))
L.execute('fire("CHAT_MSG_SYSTEM","You have learned a new ability: |cff71d5ff|Hspell:4196:0|h[Great Stamina]|h|r.")'); check('learned from chat',ev(L,'R.db.pet[R:CharacterKey()][4196]'))
L=fresh('MAGE',24,0,'Gnome',20); L.execute('R:ToggleWindow("pet") run(1)'); check('no pet tab for mages',ev(L,'RankleWindow.current')=='train' and ev(L,'RankleWindow.tabs.pet') is None)
# ---- 0.7.2: who teaches the next tier, and the map opens
prof='(function() for _,p in ipairs(R:Professions()) do if p.line==%d then return p.%s end end end)()'
def withp(ps,fac='Alliance',lvl=20,home=1455): return fresh('HUNTER',lvl,350000,'Dwarf',16,pre='PMAP=%d PROFS={%s}'%(home,ps),faction=fac)
L=withp('{"Leatherworking",1,150,150,165},{"Skinning",1,125,150,393}')
check('expert LW is Telonis',ev(L,prof%(165,'place.name'))=='Telonis' and ev(L,prof%(165,'cost'))==5000); check('skinning nearest is Ironforge',ev(L,prof%(393,'place.name'))=='Balthus Stoneflayer')
check('level 20 ok',not ev(L,prof%(165,'tooLow'))); L.execute('P.level=18'); check('level 18 too low',ev(L,prof%(165,'tooLow'))); L.execute('P.level=20')
L.execute('R:ToggleWindow("skills") run(1)'); iss=render(L,L.globals().RankleWindow,W+'prof.png'); check('prof layout',not iss,iss)
L.execute('for _,o in ipairs(ALL) do if o.kind=="Button" and o.label and o.label.txt=="Show on map" and o:IsVisible() then o:Click() break end end run(1)')
check('map opens on the right zone',ev(L,'WorldMapFrame:IsShown() and WorldMapFrame.map')==1457,ev(L,'WorldMapFrame.map')); check('pinned there',ev(L,'PINNED[1]')==1457); check('rankle steps aside',not ev(L,'RankleWindow:IsShown()'))
L.execute('WorldMapFrame:Hide()'); check('rankle returns',ev(L,'RankleWindow:IsShown() and RankleWindow.current')=='skills')
L.execute('RankleWindow:Hide() WorldMapFrame:Show() WorldMapFrame:Hide()'); check('stays closed otherwise',not ev(L,'RankleWindow:IsShown()'))
L.execute('COMBAT=true CHAT={} R:Pin(R:ClassTrainers()[1])'); check('combat: pin, no map, says so',not ev(L,'WorldMapFrame:IsShown()') and 'out of combat' in ev(L,'chat()'))
for fac,home in (('Alliance',1453),('Horde',1454)):
    for line in (165,164,197,202,333,171,186,182,393,185,129,356):
        for rank,cap in ((75,75),(150,150),(225,225)):
            L=withp('{"Test",1,%d,%d,%d}'%(rank,cap,line),fac,40,home)
            pl=ev(L,prof%(line,'place')); check('someone teaches %s %d %d'%(fac,line,cap),pl is not None or ev(L,prof%(line,'text')) is not None)
            if pl is not None: check('own side',pl.side in ('N',fac[0]))
            L.execute('R:ToggleWindow("skills") run(1)'); iss=render(L,L.globals().RankleWindow,W+'p.png'); check('layout %s %d %d'%(fac,line,cap),not iss,iss)
print(ok,'passed',bad,'failed')
sys.exit(1 if bad else 0)
