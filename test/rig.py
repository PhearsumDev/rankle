"""A small stand-in for the game: runs the addon's real code against mock.lua and draws its windows."""
import os,sys,re,math,subprocess
from lupa.lua51 import LuaRuntime
from PIL import Image,ImageDraw,ImageFont
T=os.path.dirname(os.path.abspath(__file__))+'/'; D=T+'../Rankle/'; W=T+'out/'
os.makedirs(W,exist_ok=True)
FP=subprocess.run(['fc-match','-f','%{file}','DejaVu Sans:condensed'],capture_output=True,text=True).stdout
if 'Condensed' not in FP: sys.exit('The layout tests need DejaVu Sans Condensed (fonts-dejavu-extra on Ubuntu)')
fonts={}
def font(s,k=1):
    s=max(6,int(round(s*k)))
    return fonts.setdefault(s,ImageFont.truetype(FP,s))
def plain(t):
    t=re.sub(r'\|T.*?\|t','@@',t); t=re.sub(r'\|c[0-9a-fA-F]{8}','',t); t=re.sub(r'\|H.*?\|h(.*?)\|h',r'\1',t); return t.replace('|r','')
def dec(b): return b if isinstance(b,str) else b.decode()
SC=0.94
def measure(t,size): return max([font(size,4).getlength(l)/4*SC for l in plain(dec(t)).split('\n')] or [0])
def lines(t,size,w):
    out=[]
    for para in plain(dec(t)).split('\n'):
        cur=''
        for word in para.split(' '):
            n=(cur+' '+word) if cur else word
            if w and measure(n,size)>w and cur: out.append(cur); cur=word
            else: cur=n
        out.append(cur)
    return out
def texth(t,size,w): return len(lines(t,size,w))*size*1.2
def new(files=('Settings','Rankle','Data','Places','UI','Planner','Skills','Trainer','Pages','Options','Window'),setup='',settings=True):
    L=LuaRuntime(unpack_returned_tuples=True); g=L.globals(); g.MEASURE=measure; g.TEXTH=texth
    L.execute(open(T+'mock.lua',encoding='utf-8').read()); L.execute(setup)
    L.execute('R={}')
    for f in files:
        L.eval('function(s,n,r) local f=assert(loadstring(s,"@"..n)); f("Rankle",r) end')(open(D+f+'.lua',encoding='utf-8').read(),f+'.lua',g.R)
        if f=='Data': L.execute(REG)
    return L
REG='''
LOC=LOC or function(n) return n end
for c,rows in pairs(R.TRAINING) do if c==P.class then for _,row in ipairs(rows) do local multi=row[3]:find(" ") or row[3]:sub(1,2)~="1:"
  for tok in row[3]:gmatch("%S+") do local r,l,p,id=tok:match("^(%d+):(%d+):?(%d*):?(%d*)$") id=tonumber(id)
    if id then SPELLS[id]={name=LOC(row[1]),rank=multi and (RANKWORD.." "..r) or nil,id=id}; IDS[LOC(row[1]).."|"..(multi and r or "")]=id end end end end end
'''
HUNTER='''
local function L(n,r,p) learn(n,r,p) end
'''
def mkbook(level,cls,extra=''):
    return '''
    -- learn everything sold up to (level-6) for the class, add the rest as future spells
    function stock(upto) local seen={}
      for _,row in ipairs(R.TRAINING[P.class]) do local best for r,l in (" "..row[3]):gmatch(" (%d+):(%d+)") do r=tonumber(r) l=tonumber(l) if l<=upto and not (row[3]:sub(1,2)~="1:") then best=r end end
        local single=not row[3]:find(" ") and row[3]:sub(1,2)=="1:"
        if best then learn(LOC(row[1]),not single and best or nil) end end end
    '''
def trainer():
    return '''
    function stockTrainer() TR.list={} for _,row in ipairs(R.TRAINING[P.class]) do local prev local single=not row[3]:find(" ") and row[3]:sub(1,2)=="1:"
      local q=false for _,n in ipairs(R.QUEST_SPELLS[P.class] or {}) do if n==row[1] then q=true end end
      for r,l in (" "..row[3]):gmatch(" (%d+):(%d+)") do r=tonumber(r) l=tonumber(l) local rr=(not single) and r or nil
        local book=false for _,b in ipairs((R.BOOK_RANKS[P.class] or {})[row[1]] or {}) do if b==r then book=true end end
        if not book and not (q and r==1) then local name=LOC(row[1])
          local function has(n) for _,b in ipairs(BOOK) do local s=SPELLS[b.id]; if s.name==name and not b.future then return (tonumber((s.rank or "1"):match("%d+")) or 1)>=n end end return false end
          table.insert(TR.list,{name=name,rank=rr,level=l,cost=l*l*8+100,known=function() return has(r) end,req=function() return r==1 or has(r-1) end}) end end end end
    '''
LAY={'BACKGROUND':0,'BORDER':1,'ARTWORK':2,'OVERLAY':3,'HIGHLIGHT':4}
def render(L,frame,path,k=1,pad=0,extra=()):
    g=L.globals(); rect=g.rect
    fs=[frame]+list(extra); rs=[rect(f) for f in fs]
    x0=min(r.l for r in rs)-pad; x1=max(r.r for r in rs)+pad; y0=min(r.b for r in rs)-pad; y1=max(r.t for r in rs)+pad
    img=Image.new('RGB',(int((x1-x0)*k),int((y1-y0)*k)),(38,42,40))
    issues=[]
    def draw(o,clip,alpha):
        if not o.shown: return
        a=alpha*(o.alpha or 1)
        kids=[c for _,c in o.children.items()]
        if o.kind=='ScrollFrame': 
            r=rect(o); clip2=(max(clip[0],r.l),max(clip[1],r.b),min(clip[2],r.r),min(clip[3],r.t)) if r else clip
        else: clip2=clip
        regs=sorted([c for c in kids if c.kind in('Texture','FontString')],key=lambda c:(LAY[c.layer],c.sub or 0,c.order))
        for c in regs:
            if not c.shown: continue
            r=rect(c)
            if not r: 
                if c.kind=='FontString' and c.txt: issues.append(('unanchored',dec(c.txt)))
                continue
            l,b,rr,t=max(r.l,clip[0]),max(r.b,clip[1]),min(r.r,clip[2]),min(r.t,clip[3])
            if rr<=l or t<=b: continue
            box=[(l-x0)*k,(y1-t)*k,(rr-x0)*k,(y1-b)*k]
            if c.kind=='Texture':
                if c.color is not None: col=[int(255*c.color[i]) for i in(1,2,3)]; al=c.color[4]
                else:
                    import zlib; h=zlib.crc32(str(c.tex).encode()); col=[70+(h&127),70+((h>>8)&127),70+((h>>16)&127)]; al=1
                    if c.desat: m=sum(col)//3; col=[m,m,m]
                al*=a*(c.alpha or 1)
                ov=Image.new('RGB',(max(1,int(box[2])-int(box[0])),max(1,int(box[3])-int(box[1]))),tuple(col))
                reg=img.crop((int(box[0]),int(box[1]),int(box[0])+ov.width,int(box[1])+ov.height))
                img.paste(Image.blend(reg,ov,min(1,al)),(int(box[0]),int(box[1])))
            else:
                txt=dec(c.txt or '')
                if not txt: continue
                tw=measure(txt,c.size)
                if not c.wrap and c.w and tw>c.w+1: issues.append(('clipped',plain(txt),round(tw),c.w))
                if r.t<=clip[1] or r.b>=clip[3]: continue
                if not c.wrap and (r.l<clip[0]-1 or r.l+tw>clip[2]+1): issues.append(('outside',plain(txt)))
                tmp=Image.new('RGBA',img.size,(0,0,0,0)); d=ImageDraw.Draw(tmp)
                base=tuple(int(255*x) for x in (c.tc[1],c.tc[2],c.tc[3])) if c.tc else (255,255,255)
                if c.wrap:
                    yy=r.t
                    for ln in lines(txt,c.size,c.w): 
                        xx=r.l if c.just!='CENTER' else r.l+((r.r-r.l)-measure(ln,c.size))/2
                        d.text(((xx-x0)*k,(y1-yy)*k),ln,font=font(c.size,k*SC),fill=base); yy-=c.size*1.2
                else:
                    xx={'RIGHT':r.r-tw,'CENTER':(r.l+r.r)/2-tw/2}.get(c.just,r.l)
                    if c.w is None: xx=r.l
                    yy=(y1-(r.t+r.b)/2)*k; cur=base
                    for tok in re.split(r'(\|c[0-9a-fA-F]{8}|\|r|\|T.*?\|t)',txt):
                        if not tok: continue
                        if tok.startswith('|c'): cur=tuple(int(tok[i:i+2],16) for i in(4,6,8))
                        elif tok=='|r': cur=base
                        elif tok.startswith('|T'):
                            w=measure('@@',c.size); cc=(230,190,70) if 'Gold' in tok else (190,195,200) if 'Silver' in tok else (185,110,65)
                            q=c.size*.42*k; cx=(xx+w/2-x0)*k; d.ellipse([cx-q,yy-q,cx+q,yy+q],fill=cc); xx+=w
                        else: d.text(((xx-x0)*k,yy),tok,font=font(c.size,k*SC),fill=cur,anchor='lm'); xx+=measure(tok,c.size)
                m=Image.new('L',img.size,0); ImageDraw.Draw(m).rectangle([(clip[0]-x0)*k,(y1-clip[3])*k,(clip[2]-x0)*k,(y1-clip[1])*k],fill=255)
                img.paste(tmp.convert('RGB'),(0,0),Image.composite(tmp.split()[3],Image.new('L',img.size,0),m))
        for c in sorted([c for c in kids if c.kind not in('Texture','FontString')],key=lambda c:c.order): draw(c,clip2,a)
    for f,r in zip(fs,rs): draw(f,(r.l,r.b,r.r,r.t) if f is frame and not extra else (x0,y0,x1,y1),1)
    img.save(path); return issues
