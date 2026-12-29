"""Draws each window to test/out/:  python3 test/pictures.py"""
import os; __file__=os.path.abspath(__file__); exec(open(os.path.join(os.path.dirname(__file__),'rig.py'),encoding='utf-8').read())
L=new(); L.execute(mkbook(0,0)+trainer())
L.execute('''
fire("ADDON_LOADED","Rankle"); R.db.introSeen=true
stock(20); learn("Summon Hawk",1); stockTrainer()
for i,n in ipairs{"Raptor Strike","Arcane Shot","Serpent Sting","Wing Clip"} do for _,b in ipairs(BOOK) do if SPELLS[b.id].name==n then ACTIONS[i]={"spell",b.id} end end end
fire("PLAYER_LOGIN"); run(10)
R:ToggleWindow("train"); run(1)
''')
g=L.globals(); print(render(L,g.RankleWindow,W+'train_noprice.png'))
L.execute('''openTrainer(); run(2)''')
print(render(L,g.RankleWindow,W+'train.png'))
print(render(L,g.ClassTrainerFrame,W+'panel.png',2,8,[g.RankleTrainAll]))
L.execute('''closeTrainer(); ACTIONS[13]={"spell",defspell("Raptor Strike",2)}; ACTIONS[62]={"spell",defspell("Arcane Shot",1)}; MACROS={{"pull","/cast Serpent Sting(Rank 1)"}}
fire("UNIT_SPELLCAST_SUCCEEDED","player","x",defspell("Raptor Strike",2)); run(1); fire("UNIT_SPELLCAST_SUCCEEDED","player","x",defspell("Arcane Shot",1)); R:AddIgnore("Concussive Shot"); R:AddIgnore("Mend Pet",1)
R:ToggleWindow("bars"); run(1)''')
print(render(L,g.RankleWindow,W+'bars.png'))
L.execute('SKILLS[45]={rank=101,maxRank=120} SKILLS[173]={rank=88,maxRank=120} KNOWNID[1180]=true PROFS={{"Mining",1,75,75,186},{"Leatherworking",1,60,75,165},[5]={"Cooking",1,92,150,185}} R:ToggleWindow("skills"); run(1)'); print(render(L,g.RankleWindow,W+'skills.png'))
L.execute('R:ToggleWindow("pet"); run(1)'); print(render(L,g.RankleWindow,W+'pet.png'))
L.execute('R:ToggleWindow("settings"); run(1)'); print(render(L,g.RankleWindow,W+'settings.png'))
for i,m in g.CHAT.items(): print(plain(m))
