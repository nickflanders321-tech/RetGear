"""The road cards, put together from road_cards.py (the list), road_art.py (the pictures) and road_frames.py (the frames).
    python3 tools/arcade/road.py sheet [names]   the painted pictures on sheets to look at
    python3 tools/arcade/road.py bake            Media/Arcade/Road*.blp and ArcadeRoadCards.lua
    python3 tools/arcade/road.py lua             ArcadeRoadCards.lua only (names, rules and stories; the pictures as last baked)"""
import sys,os,re,math
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE); os.chdir(os.path.join(HERE,'..','..'))
import numpy as np
from PIL import Image,ImageDraw,ImageChops,ImageFilter
from road_cards import CARDS,SETS,HOL,slug
R='tools/harness/.cache/road/'
for x in CARDS: x['id']=slug(x['key'])
def comp(n):
    b=Image.open(R+n+'-bg.png').convert('RGB'); c=Image.new('RGB',(b.width+120,b.height+120),(40,40,40)); c.paste(b,(60,60)); f=Image.open(R+n+'-fig.png'); c.paste(f,(0,0),f); x=Image.new('RGB',c.size); x.paste(Image.open(R+n+'-fx.png'),(60,60)); return ImageChops.screen(c,x)
def sheet(sel):
    ks=[x['id'] for x in CARDS if os.path.exists(R+x['id']+'-bg.png') and (not sel or x['id'] in sel)]
    wide=[k for k in ks if Image.open(R+k+'-bg.png').width<Image.open(R+k+'-bg.png').height*1 or 0]; tall=wide; wide=[k for k in ks if k not in tall]
    def make(ks,w,h,c,tag):
        per=c*(5 if h>w else 6)
        for p in range(0,len(ks),per):
            q=ks[p:p+per]; S=Image.new('RGB',(c*w,(len(q)+c-1)//c*h),(60,60,60)); d=ImageDraw.Draw(S)
            for i,k in enumerate(q): m=comp(k); m.thumbnail((w-4,h-4)); S.paste(m,(i%c*w,i//c*h)); d.text((i%c*w+4,i//c*h+2),k,fill=(255,255,0))
            S.save(R+'sheet-%s%d.png'%(tag,p//per)); print('sheet-%s%d.png'%(tag,p//per),len(q))
    make(tall,210,292,9,'t'); make(wide,390,300,5,'w')

# ---------------------------------------------------------------- the sheets
INK={'zeppelintotirisfal':(('#24123a','#4a2360','#8a3a6c','#d8695c','#f3a564','#fbdc9c'),'5b2c6e'),'thedeeprunline':(('#06283c','#0c4a63','#17788a','#4fb0a5','#f0b65a','#fbeec2'),'0f5a78'),
 'boattomenethil':(('#20233f','#51304f','#a34436','#de7440','#f4ae63','#fce6b4'),'a8432a'),'gryphontostormwind':(('#1b2f57','#2f5488','#5b86b4','#96b9d2','#d3e2e2','#fbf3d8'),'2f4f86'),
 'zeppelintogromgol':(('#0f2f2a','#1f5a42','#4c8a4a','#a5b356','#f2c569','#fdeebc'),'1f5a42'),'boattoteldrassil':(('#150f3a','#2f2170','#5a3a9c','#9a63b8','#e39ab8','#fbdfd0'),'3d2a80'),
 'battotheundercity':(('#0c1f22','#1c3f3d','#3a6b56','#7f9c63','#c9c27a','#f2ebb8'),'234b45'),'windridertothunderbluff':(('#3a1d1a','#7a3524','#bd6233','#e59b52','#f5cd86','#fdf0cf'),'8c4526'),
 'hippogryphtomoonglade':(('#0a1838','#17346b','#2b6596','#57a3a8','#a9d6b0','#f2f3cf'),'17406e'),'boattoratchet':(('#2a2440','#5c4452','#a5644a','#d9934d','#f3c572','#fdedc0'),'8a5a2c')}
KCOL=dict(WARRIOR='8a3b1c',PALADIN='a8741a',HUNTER='3f6b22',ROGUE='2c2830',PRIEST='6b6256',SHAMAN='0e7480',MAGE='3b5fc0',WARLOCK='6a3a94',DRUID='b0560f')
ICON=dict(battleshout='Ability_Warrior_BattleShout',whirlwind='Ability_Whirlwind',mortalstrike='Ability_Warrior_SavageBlow',shieldwall='Ability_Warrior_ShieldWall',recklessness='Ability_CriticalStrike',holywrath='Spell_Holy_Excorcism',exorcism='Spell_Holy_Excorcism_02',blessingofprotection='Spell_Holy_SealOfProtection',layonhands='Spell_Holy_LayOnHands',divineintervention='Spell_Nature_TimeStop',multishot='Ability_UpgradeMoonGlaive',freezingtrap='Spell_Frost_ChainsOfIce',tamebeast='Ability_Hunter_BeastTaming',aimedshot='INV_Spear_07',feigndeath='Ability_Rogue_FeignDeath',eviscerate='Ability_Rogue_Eviscerate',sap='Ability_Sap',ambush='Ability_Rogue_Ambush',sprint='Ability_Rogue_Sprint',vanish='Ability_Vanish',powerwordshield='Spell_Holy_PowerWordShield',shadowwordpain='Spell_Shadow_ShadowWordPain',psychicscream='Spell_Shadow_PsychicScream',resurrection='Spell_Holy_Resurrection',mindcontrol='Spell_Shadow_ShadowWordDominate',earthshock='Spell_Nature_EarthShock',ghostwolf='Spell_Nature_SpiritWolf',chainlightning='Spell_Nature_ChainLightning',windfurytotem='Spell_Nature_Windfury',reincarnation='Spell_Nature_Reincarnation',frostnova='Spell_Frost_FrostNova',blink='Spell_Arcane_Blink',polymorph='Spell_Nature_Polymorph',blizzard='Spell_Frost_IceStorm',pyroblast='Spell_Fire_Fireball02',deathcoil='Spell_Shadow_DeathCoil',fear='Spell_Shadow_Possession',hellfire='Spell_Fire_Incinerate',ritualofsummoning='Spell_Shadow_Twilight',inferno='Spell_Shadow_SummonInfernal',entanglingroots='Spell_Nature_StrangleVines',starfire='Spell_Arcane_StarFire',innervate='Spell_Nature_Lightning',rebirth='Spell_Nature_Reincarnation',tranquility='Spell_Nature_Tranquility')
TINT=dict(lun='0a1436',lov='4a1029',egg='3d2a12',sun='4a1408',hal='1c1024',win='12331f')
HOLS=tuple(TINT); LEGS=('leg','ep','ra','story','ink')
f32=lambda im: np.asarray(im,np.float32)/255
def poster(im,pal,eq=.55):   # light and dark only, in six steps, each step one chosen ink
    im=im.resize((1344,1884),Image.LANCZOS)
    for _ in range(3): im=im.filter(ImageFilter.MedianFilter(7))
    g=f32(im.filter(ImageFilter.GaussianBlur(2.2))).mean(-1); r=np.interp(g,np.quantile(g,np.linspace(0,1,65)),np.linspace(0,1,65)); lo,hi=np.percentile(g,1),np.percentile(g,99); v=(1-eq)*np.clip((g-lo)/(hi-lo),0,1)+eq*r
    P=np.array([[int(c[k:k+2],16) for k in (1,3,5)] for c in pal],np.float32); n=len(P); x=np.clip(v*n-.5,0,n-1); b=np.floor(x); f=np.clip((x-b-.5)*14+.5,0,1); b=b.astype(int); a=P[b]*(1-f[...,None])+P[np.minimum(b+1,n-1)]*f[...,None]
    yy,xx=np.mgrid[:1884,:1344]; t=np.arctan2(yy-1356,xx-672); ray=(np.floor(t/np.pi*180/7)%2)*np.clip((900-yy)/700,0,1)*.07; a=a*(1-ray[...,None])+255*ray[...,None]
    return Image.fromarray(a.clip(0,255).astype(np.uint8)).resize((672,942),Image.LANCZOS)
def shade(a,st,y):          # the dark the words stand on (y: each row's place on the card, 0 to 1)
    if st in LEGS: k=np.interp(y,(.58,.72,1),(0,.5,.87)) if st!='ink' else np.interp(y,(.62,.74,1),(0,.6,.93)); c=np.zeros(3,np.float32)
    elif st in HOLS: k=np.interp(y,(.56,.74),(0,.93)); h=TINT[st]; c=np.array([int(h[i:i+2],16)/255 for i in (0,2,4)],np.float32)
    else: return a
    k=k.astype(np.float32)[:,None,None]; return a*(1-k)+c*k
from art_packmodels2 import gaussian_filter
def small(rgba,w,h):        # smaller, with the colour carried out under the see-through part (no dark rim)
    al=rgba[...,3:]; p=np.dstack([rgba[...,:3]*al,al]); L=[np.asarray(Image.fromarray(p[...,i]).resize((w,h),Image.BOX if rgba.shape[1]>w*3 else Image.LANCZOS)) for i in range(4)]; a=np.clip(L[3],0,1)
    rgb=np.stack([x/np.maximum(a,.004) for x in L[:3]],-1).clip(0,1); m=(a>.03).astype(np.float32); acc,ww=rgb*m[...,None],m
    out=rgb.copy(); hole=m<.5
    for r in (2,6,16,40):
        B=lambda v:gaussian_filter(v,r); q=B(ww); c=np.stack([B(acc[...,i]) for i in range(3)],-1)/np.maximum(q,1e-5)[...,None]; ok=hole&(q>1e-3); out[ok]=c[ok]; hole=hole&~ok
        if not hole.any(): break
    return np.dstack([out,a]).clip(0,1)
def layers(x):
    """a card's two pictures as they go in the game: its place (with its light), and who steps out of it, or None"""
    st,n=x['style'],x['id']; bg,fx,fg=(Image.open(R+n+e) for e in ('-bg.png','-fx.png','-fig.png')); bg=bg.convert('RGB')
    if n in INK: bg=poster(bg,INK[n][0])
    B,F=f32(bg),f32(fx.convert('RGB')); B=1-(1-B)*(1-F); H=B.shape[0]; G=f32(fg.convert('RGBA')).copy() if fg.getchannel('A').getextrema()[1]>8 else None
    if G is not None:
        X=np.zeros(G.shape[:2]+(3,),np.float32); X[60:-60,60:-60]=F; G[...,:3]=1-(1-G[...,:3])*(1-X)
        yy=(np.arange(G.shape[0])-60)
        xx=np.arange(G.shape[1]); G[...,3]*=np.clip(np.minimum(xx,G.shape[1]-1-xx)/16,0,1)[None,:]*np.clip(np.arange(G.shape[0])/16,0,1)[:,None]      # (what reaches past the picture's edge fades instead of ending in a straight cut)
        cut={'com':548,'two':640,'al':640,'ho':640,'post':700}.get(st) or (870 if st in LEGS+HOLS else None)
        if cut: G[...,3]*=np.clip((cut-yy)/(1.5 if st=='com' else 26),0,1)[:,None]
        G[...,:3]=shade(G[...,:3],st,np.clip(yy/942,0,1))
        if st[:3]=='pan':   # (a panorama's own hero stays inside: the picture runs on to the next card)
            a=G[60:-60,60:-60]; B=B*(1-a[...,3:])+a[...,:3]*a[...,3:]; G=None
    return shade(B,st,np.arange(H)/H),G
CELL=dict(big=(408,572),mid=(292,408),wide=(408,288))
def ready(x):               # one card, cut and made small: which sheet, its picture, its figure and where that goes
    B,G=layers(x); st=x['style']; box=(0,26,672,968) if st=='com' else (48,120,624,530) if st=='page' else None; k='wide' if st=='page' else 'big' if G is None else 'mid'
    im=Image.fromarray((B*255+.5).astype(np.uint8)).resize(CELL[k],Image.LANCZOS); f=None
    if G is not None:
        a=G[...,3]>.02; ys,xs=np.where(a.any(1))[0],np.where(a.any(0))[0]; x0,x1,y0,y1=max(0,xs[0]-3),min(G.shape[1],xs[-1]+4),max(0,ys[0]-3),min(G.shape[0],ys[-1]+4); k2=.52; w,h=int(np.ceil((x1-x0)*k2/4)*4),int(np.ceil((y1-y0)*k2/4)*4)
        c=small(G[y0:y1,x0:x1],w,h); dy=-34 if st=='com' else -60; f=(x['id'],Image.fromarray((c*255+.5).astype(np.uint8),'RGBA'),tuple(int(v) for v in (x0-60,y0+dy,x1-60,y1+dy)))
    return x['id'],k,im,box,f
def bake():
    import importlib.util
    from multiprocessing import get_context
    sp=importlib.util.spec_from_file_location('packfronts',os.path.join(HERE,'..','world','pack.py')); W=importlib.util.module_from_spec(sp); sp.loader.exec_module(W)
    sp=importlib.util.spec_from_file_location('itempack',os.path.join(HERE,'..','items','pack.py')); I=importlib.util.module_from_spec(sp); sp.loader.exec_module(I)
    ATL=[]; at={}; sheets=[]; MED='Media/Arcade/'
    def sheet(name,mode,w=2048,h=2048): ATL.append((name,w,h)); im=Image.new(mode,(w,h)); sheets.append(im); return len(ATL),im
    S={'big':[],'mid':[],'wide':[]}; figs=[]
    with get_context('fork').Pool(4) as pool:
        for n,k,im,box,f in pool.imap(ready,CARDS): at[n]=dict(box=box); S[k].append((n,im)); figs+=[f] if f else []
    big,mid,wide=S['big'],S['mid'],S['wide']
    def grid(name,items,cw,ch,key='bg'):
        c,r=2048//cw,2048//ch
        for p in range(0,len(items),c*r):
            q=items[p:p+c*r]; hh=2048 if ((len(q)+c-1)//c)*ch>1024 else 1024; i,S=sheet('%s%d'%(name,p//(c*r)+1),'RGB',2048,hh)
            for j,(n,im) in enumerate(q): X,Y=j%c*cw,j//c*ch; S.paste(im,(X,Y)); at[n][key]=(i,X+1,X+cw-1,Y+1,Y+ch-1)
    grid('RoadPlaces',big,408,572); grid('RoadScenes',mid,292,408); grid('RoadPages',wide,408,288)
    # the figures: tallest first, side by side in rows
    figs.sort(key=lambda f:-f[1].height); rows=[]
    for n,im,b in figs:
        for r in rows:
            if r['x']+im.width+4<=2048 and im.height<=r['h']: break
        else:
            s=next((s for s in range(99) if not [r for r in rows if r['s']==s] or max(r['y']+r['h'] for r in rows if r['s']==s)+4+im.height<=2048),0); y=max([r['y']+r['h']+4 for r in rows if r['s']==s] or [0]); r=dict(s=s,y=y,h=im.height,x=0); rows.append(r)
        r.setdefault('it',[]).append((n,im,b,r['x'])); r['x']+=im.width+4
    for s in range(max(r['s'] for r in rows)+1):
        i,S=sheet('RoadFigures%d'%(s+1),'RGBA'); 
        for r in rows:
            if r['s']==s:
                for n,im,b,X in r['it']:
                    S.paste(im,(X,r['y'])); at[n]['fig']=(i,X,X+im.width,r['y'],r['y']+im.height)+b
                    a=np.asarray(im.getchannel('A'),np.float32); sd=int(min(im.width,im.height)*.72); top=a[:int(im.height*.5)]; cx=int((top.sum(0)*np.arange(im.width)).sum()/max(1,top.sum())); l=min(max(0,cx-sd//2),im.width-sd); at[n]['po']=(i,X+l,X+l+sd,r['y'],r['y']+sd)
    STY=[f[6:-4] for f in sorted(os.listdir(R)) if f[:6]=='frame-']; frames={}
    for p in range(0,len(STY),15):
        i,S=sheet('RoadFrames%d'%(p//15+1),'RGBA')
        for j,k in enumerate(STY[p:p+15]): X,Y=j%5*408,j//5*572; c=small(f32(Image.open(R+'frame-%s.png'%k)),408,572); S.paste(Image.fromarray((c*255+.5).astype(np.uint8),'RGBA'),(X,Y)); frames[k]=(i,X+1,X+407,Y+1,Y+571)
    # the rainbow a Holo wears behind its figure: soft slanting bands that meet at every edge
    yy,xx=np.mgrid[:256,:256]/256.; t=(xx+yy); f=np.stack([.5+.5*np.cos(2*np.pi*(t*2+o)) for o in (0,.33,.66)],-1); v=(.35+.65*(.5+.5*np.cos(2*np.pi*(t*3)))**2)[...,None]; q=np.random.default_rng(5); d=np.zeros((256,256),np.float32); d[q.integers(0,256,260),q.integers(0,256,260)]=1; d=np.roll(d,1,0)+d; foil=(f*v*.8+d[...,None]*.6).clip(0,1); fo=Image.fromarray((foil*255).astype(np.uint8)); fo.save(R+'foil.png')
    for old in os.listdir(MED):
        if re.match(r'Road(Places|Scenes|Pages|Figures|Frames)\d+\.blp$|RoadFoil\.blp$',old): os.remove(MED+old)
    W.blp(fo,MED+'RoadFoil.blp')
    jobs=[(n,sheets[i]) for i,(n,_,_) in enumerate(ATL)]
    for n,im in jobs: im.save(R+n+'.png'); (I.blp if im.mode=='RGBA' and im.width==im.height else W.blp)(im,MED+n+'.blp'); print(n,im.size,im.mode,os.path.getsize(MED+n+'.blp')//1024,'KB',flush=True)
    import json; json.dump(dict(atl=ATL,at=at,frames=frames),open('tools/arcade/road_cells.json','w'),separators=(',',':'),default=int)
# ---------------------------------------------------------------- the data
HEAD="""-- GENERATED by tools/arcade/road.py from tools/arcade/road_cards.py: do not edit by hand.
-- The road cards: %d cards in five sets of their own (packs, Album pages) and a Mythic for each holiday. Loaded after every other
-- card, so no card's number in a saved deck changes. How they are painted: ArcadeRoad.lua.
local _, RG = ...
"""
RULES="""
-- ---------------------------------------------------------------------------
-- What they do in the Arena (Battle.lua passes in its helpers, as for ArcadeSignatures.lua)
-- ---------------------------------------------------------------------------
local before = RG.ARCADE_SIGNATURES
function RG.ARCADE_SIGNATURES(h)
  local X = before and before(h) or {}
  local dmg, heal, buff, kw, draw, armor, summon, freeze, T, IF, txt, hide = h.dmg, h.heal, h.buff, h.kw, h.draw, h.armor, h.summon, h.freeze, h.T, h.IF, h.txt, h.hide
  local function K(s) if not s or s == "" then return nil end local t = {}; for k in s:gmatch("%a+") do t[k] = true end return t end
  local function M(c, a, hp, tribe, k, e) return { "m", c, a, hp, tribe, K(k), e } end
  local function S(c, ops, tgt, e) return { "s", c, ops, tgt, e } end
  local function tk(name, a, hp, icon, tribe, k) return T(name, a, hp, icon, tribe, K(k)) end
  local function op(n, at, e) local o = { op = n, at = at }; for x, v in pairs(e or {}) do o[x] = v end return o end
  local function wp(name, a, d) return { op = "weapon", name = name, a = a, d = d } end
  local function on(ev, ops, e) local t = { ev = ev, ops = ops }; for x, v in pairs(e or {}) do t[x] = v end return t end
  local function disc(p) return { op = "discover", pool = p } end
  local function less(n) return { op = "discount", n = n } end
  local function tutor(p) return { op = "tutor", pool = p } end
  local function split(n) return { op = "split", n = n } end
  local function revive(n) return { op = "revive", n = n } end
  local function tax(n) return { op = "tax", n = n } end
  local function hero(a) return { op = "hero", a = a } end
  local function mana(n) return { op = "mana", n = n } end
  local function wup(a, d) return { op = "wbuff", a = a, d = d } end
  local function tbuff(a, hp, tribe) return { op = "buff", a = a, h = hp, at = "ftribe", tribe = tribe } end
  local function nop() return { op = "nop" } end
  local function oneof(a, b, text) return { op = "oneof", list = { a, b }, text = text } end
  local coin = { op = "give", key = "coin", n = 1, text = "Add a Coin to your hand" }
  local oppcoin = { op = "givefoe", key = "coin", n = 1, text = "Your opponent gets a Coin" }
"""
def lua():
    import json; J=json.load(open('tools/arcade/road_cells.json')); q=lambda t:'"'+t.replace('\\','\\\\').replace('"','\\"')+'"'; nums=lambda v:'{ '+', '.join(str(int(a)) for a in v)+' }'
    o=[HEAD%len(CARDS)]
    o.append('-- the art sheets: { file, width, height }'); o.append('RG.ARCADE_ROAD_ATLAS = { '+', '.join('{ %s, %d, %d }'%(q(a),w,h) for a,w,h in J['atl'])+' }')
    o.append('RG.ARCADE_ROAD_FRAME = {'); o+=['  %s = %s,'%(k,nums(v)) for k,v in sorted(J['frames'].items())]; o.append('}')
    o.append('-- the five sets, in the order the Shop shows them'); o.append('RG.ARCADE_ROAD_SETS = { '+', '.join(q(n) for n,_ in SETS)+' }')
    o.append("-- how a card looks: st style, title and line (its words), bg its place's cell { sheet, left, right, top, bottom }, fig who steps out\n-- (the same, then where on the card: left, top, right, bottom), po the square the Arena's board shows, box where the place goes\nRG.ARCADE_ROAD = {")
    for x in CARDS:
        a=J['at'][x['id']]; p=['st = '+q(x['style']),'line = '+q(x['line'])]
        if x['title']!=x['name']: p.append('title = '+q(x['title']))
        p.append('bg = '+nums(a['bg']))
        if a.get('fig'): p+=['fig = '+nums(a['fig']),'po = '+nums(a['po'])]
        if a.get('box'): p.append('box = '+nums(a['box']))
        if x['id'] in INK: p.append('slab = '+q(INK[x['id']][1]))
        if x['cls']: p+=['cls = '+q(x['cls']),'k = '+q(KCOL[x['cls']]),'icon = '+q(ICON[x['id']])]
        o.append('  [%s] = { %s },'%(q(x['key']),', '.join(p)))
    o.append('}')
    TY=dict(beast=1,dragonkin=2,demon=3,elemental=4,giant=5,undead=6,humanoid=7,creature=7,murloc=7,pirate=7,mechanical=9)
    o.append('\n-- { kind, name, tier, item id or creature type, text, set, -, -, key }\nlocal D = {')
    byset={n:[] for n,_ in SETS}; hol=dict((k,h) for k,h,_ in HOL)
    for x in CARDS:
        mn=x['rule'].startswith('M('); kind=2 if mn else 1 if x['style']=='page' else 3; tr=re.match(r'M\(\d+, \d+, \d+, "(\w+)"',x['rule']); s=x['set'] or hol[x['style']]
        if x['set']: byset[s].append(x['key'])
        o.append('  { %d, %s, %d, %d, %s, %s%s },'%(kind,q(x['name']),x['tier'],TY[tr[1]] if mn else 0,q(x['line'].replace(' \u00b7 ',', ')+('.' if x['tier']<7 else '')),q(s),', nil, true, '+q(x['key']) if x['key']!=x['name'] else ''))
    o.append('}\nfor _, r in ipairs(D) do RG.ARCADE_DATA[#RG.ARCADE_DATA + 1] = r end')
    o.append('for _, s in ipairs({')
    for i,(n,_) in enumerate(SETS): o.append('  { %s, %d, 1, 60, { %s }, road = true },'%(q(n),90001+i,', '.join(q(k) for k in byset[n])))
    o.append('}) do RG.ARCADE_DUNGEONS[#RG.ARCADE_DUNGEONS + 1] = s end')
    o.append("-- each holiday's own Mythic: from that holiday's packs only, as a dungeon's Mythic is from its dungeon's (ArcadeSetMythics.lua)\nRG.ARCADE_SET_MYTHIC, RG.ARCADE_SET_MYTHIC_OF = RG.ARCADE_SET_MYTHIC or {}, RG.ARCADE_SET_MYTHIC_OF or {}")
    o.append('for _, h in ipairs({ %s }) do RG.ARCADE_SET_MYTHIC[h] = "Mythic: " .. h; RG.ARCADE_SET_MYTHIC_OF["Mythic: " .. h] = h end'%', '.join(q(h) for _,h,_ in HOL))
    o.append('\nRG.ARCADE_LORE = RG.ARCADE_LORE or {}\nfor k, v in pairs({'); o+=['  [%s] = %s,'%(q(x['key']),q(x['story'])) for x in CARDS]; o.append('}) do RG.ARCADE_LORE[k] = v end')
    o.append(RULES.rstrip('\n')); o+=['  X[%s] = %s'%(q(x['key']),x['rule']) for x in CARDS]; o.append('  return X\nend\n')
    open('ArcadeRoadCards.lua','w',encoding='utf-8',newline='\n').write('\n'.join(o)); print('ArcadeRoadCards.lua',os.path.getsize('ArcadeRoadCards.lua')//1024,'KB')
if __name__=='__main__':
    a=sys.argv[1]
    if a=='sheet': sheet(sys.argv[2:])
    if a=='check': print('no picture:',[x['id'] for x in CARDS if not os.path.exists(R+x['id']+'-bg.png')])
    if a=='bake': bake(); lua()
    if a=='lua': lua()
