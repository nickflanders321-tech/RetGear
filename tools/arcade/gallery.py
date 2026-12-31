"""The gallery cards, put together from gallery_cards.py (the list), gallery_art.py (the pictures) and gallery_frames.py (the frames).
    python3 tools/arcade/gallery.py bake     Media/Arcade/Gallery*.blp, then as `lua`
    python3 tools/arcade/gallery.py lua      ArcadeGalleryCards.lua only (names, rules and stories; the pictures as last baked)
Their sheets are their own, so that the road cards' (road.py) stay as they are."""
import sys,os,re,json
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE); os.chdir(os.path.join(HERE,'..','..'))
import numpy as np
from PIL import Image,ImageFilter
import road as RD
from road import f32,small
from gallery_cards import CARDS,SETS,ALTSET,SECSET
R='tools/harness/.cache/gallery/'; MED='Media/Arcade/'; RD.R=R; RD.LEGS=RD.LEGS+('sec','alt','hero','vil','ride','drg','rel')
def printed(n):          # an old print: few inks, set in dots, a little yellow
    b=Image.open(R+n+'-bg.png').convert('RGBA'); f=Image.open(R+n+'-fig.png').convert('RGBA'); x=f32(Image.open(R+n+'-fx.png').convert('RGB')); C=Image.new('RGBA',(b.width+120,b.height+120)); C.paste(b,(60,60)); C.alpha_composite(f)
    im=C.crop((60,84,732,84+545)).convert('RGB').resize((552,448),Image.LANCZOS); p=f32(im); L=f32(Image.fromarray((x*255).astype(np.uint8)).crop((0,24,672,569)).resize((552,448))); p=1-(1-p)*(1-L)
    g=p.mean(-1,keepdims=True); p=(g+(p-g)*1.15)*np.array((1.06,.98,.82))+np.array((.05,.03,.01)); p=np.round(p*9)/9*.45+p*.55; yy,xx=np.mgrid[:448,:552]; dot=(np.sin((xx+yy)*1.45)*np.sin((xx-yy)*1.45))[...,None]; p=(p*(1+dot*.10)).clip(0,1)
    return Image.fromarray((p*255+.5).astype(np.uint8)).resize((408,332),Image.LANCZOS)
def ready(x):
    n=x['id']
    if x['style']=='old': return n,'print',printed(n),(60,112,612,560),None
    return RD.ready(x)
MURALS=dict((p,'mural'+re.sub('[^a-z]','',p.lower())) for p in dict.fromkeys(x['line'].split(' \u00b7 ')[0] for x in CARDS if x['style']=='mur'))
def pieces():            # the grand paintings, cut in nine
    o=[]
    for p,f in MURALS.items():
        b=Image.open(R+f+'-bg.png').convert('RGBA'); g=Image.open(R+f+'-fig.png').convert('RGBA'); b.alpha_composite(g.crop((60,60,60+b.width,60+b.height))); q=1-(1-f32(b.convert('RGB')))*(1-f32(Image.open(R+f+'-fx.png').convert('RGB'))*.8); q=Image.fromarray((q.clip(0,1)*255+.5).astype(np.uint8)); w,h=q.width/3,q.height/3
        for x in CARDS:
            if x['style']=='mur' and x['line'].startswith(p): i=x['cell']; c,r=i%3,i//3; o.append((x['id'],q.resize((408,572),Image.LANCZOS,box=(c*w,r*h,(c+1)*w,(r+1)*h))))
    return o
def packer(p,m):
    import importlib.util; sp=importlib.util.spec_from_file_location(m,os.path.join(HERE,'..',p,'pack.py')); M=importlib.util.module_from_spec(sp); sp.loader.exec_module(M); return M
def bake():
    from multiprocessing import get_context
    W,I=packer('world','packfronts'),packer('items','itempack'); ATL=[]; at={}; sheets=[]; S={}; figs=[]
    def sheet(name,mode,h=2048): ATL.append((name,2048,h)); im=Image.new(mode,(2048,h)); sheets.append(im); return len(ATL),im
    with get_context('fork').Pool(2) as pool:
        for n,k,im,box,f in pool.imap(ready,[x for x in CARDS if x['style']!='mur']): at[n]=dict(box=box); S.setdefault(k,[]).append((n,im)); figs+=[f] if f else []
    big=S.pop('big',[])
    for n,im in big: S.setdefault('mid',[]).append((n,im.resize((292,408),Image.LANCZOS)))
    P=pieces(); S['mur']=P
    for n,_ in P: at[n]=dict(box=None)
    def grid(name,items,cw,ch):
        c,r=2048//cw,2048//ch
        for p in range(0,len(items),c*r):
            q=items[p:p+c*r]; i,T=sheet('%s%d'%(name,p//(c*r)+1),'RGB',2048 if ((len(q)+c-1)//c)*ch>1024 else 1024)
            for j,(n,im) in enumerate(q): X,Y=j%c*cw,j//c*ch; T.paste(im,(X,Y)); at[n]['bg']=(i,X+1,X+cw-1,Y+1,Y+ch-1)
    grid('GalleryScenes',S['mid'],292,408); grid('GalleryPrints',S['print'],408,332); grid('GalleryPaintings',S['mur'],408,572)
    figs.sort(key=lambda f:-f[1].height); rows=[]
    for n,im,b in figs:
        for r in rows:
            if r['x']+im.width+4<=2048 and im.height<=r['h']: break
        else:
            s=next(s for s in range(99) if not [r for r in rows if r['s']==s] or max(r['y']+r['h'] for r in rows if r['s']==s)+4+im.height<=2048); y=max([r['y']+r['h']+4 for r in rows if r['s']==s] or [0]); r=dict(s=s,y=y,h=im.height,x=0); rows.append(r)
        r.setdefault('it',[]).append((n,im,b,r['x'])); r['x']+=im.width+4
    for s in range(max(r['s'] for r in rows)+1):
        i,T=sheet('GalleryFigures%d'%(s+1),'RGBA')
        for r in rows:
            if r['s']==s:
                for n,im,b,X in r['it']:
                    T.paste(im,(X,r['y'])); at[n]['fig']=(i,X,X+im.width,r['y'],r['y']+im.height)+b
                    a=np.asarray(im.getchannel('A'),np.float32); sd=int(min(im.width,im.height)*.72); top=a[:int(im.height*.5)]; cx=int((top.sum(0)*np.arange(im.width)).sum()/max(1,top.sum())); l=min(max(0,cx-sd//2),im.width-sd); at[n]['po']=(i,X+l,X+l+sd,r['y'],r['y']+sd)
    i,T=sheet('GalleryFrames','RGBA'); frames={}
    for j,k in enumerate(sorted(f[6:-4] for f in os.listdir(R) if f[:6]=='frame-')): X,Y=j%5*408,j//5*572; c=small(f32(Image.open(R+'frame-%s.png'%k)),408,572); T.paste(Image.fromarray((c*255+.5).astype(np.uint8),'RGBA'),(X,Y)); frames[k]=(i,X+1,X+407,Y+1,Y+571)
    for old in os.listdir(MED):
        if re.match(r'Gallery(Scenes|Prints|Paintings|Figures)\d+\.blp$|Gallery(Frames|Stars)\.blp$',old): os.remove(MED+old)
    W.blp(Image.open(R+'stars.png').convert('RGB'),MED+'GalleryStars.blp'); W.blp(Image.open(R+'embers.png').convert('RGB'),MED+'GalleryEmbers.blp')
    for (n,_,_),im in zip(ATL,sheets): im.save(R+'sheet-%s.png'%n); (I.blp if im.mode=='RGBA' else W.blp)(im,MED+n+'.blp'); print(n,im.size,im.mode,os.path.getsize(MED+n+'.blp')//1024,'KB',flush=True)
    json.dump(dict(atl=ATL,at=at,frames=frames),open('tools/arcade/gallery_cells.json','w'),separators=(',',':'),default=int)
HEAD="""-- GENERATED by tools/arcade/gallery.py from tools/arcade/gallery_cards.py: do not edit by hand.
-- The gallery: %d cards. Six sets with packs of their own, alternate paintings of
-- famous cards, and the secret rares, which are not in RG.ARCADE_DATA: no list, total or search knows of one until you own it
-- (ArcadeGallery.lua). Loaded right after the road cards, whose tables these go into; painted by ArcadeRoad.lua.
local _, RG = ...
"""
def lua():
    J=json.load(open('tools/arcade/gallery_cells.json')); q=lambda t:'"'+t.replace('\\','\\\\').replace('"','\\"')+'"'; nums=lambda v:'{ '+', '.join(str(int(a)) for a in v)+' }'; o=[HEAD%len(CARDS)]
    o.append('-- the art sheets, after the road cards\' own: every cell below counts from the first of these\nlocal FIRST = #RG.ARCADE_ROAD_ATLAS\nfor _, s in ipairs({ '+', '.join('{ %s, %d, %d }'%(q(a),w,h) for a,w,h in J['atl'])+' }) do RG.ARCADE_ROAD_ATLAS[#RG.ARCADE_ROAD_ATLAS + 1] = s end')
    o.append('for k, c in pairs({'); o+=['  %s = %s,'%(k,nums(v)) for k,v in sorted(J['frames'].items())]; o.append('}) do c[1] = c[1] + FIRST; RG.ARCADE_ROAD_FRAME[k] = c end')
    o.append('for _, s in ipairs({ '+', '.join(q(n) for n,_ in SETS)+' }) do RG.ARCADE_ROAD_SETS[#RG.ARCADE_ROAD_SETS + 1] = s end')
    o.append('-- how a card looks (as in ArcadeRoadCards.lua); k its colour, cell its place in its painting\nfor k, e in pairs({')
    for x in CARDS:
        a=J['at'][x['id']]; p=['st = '+q(x['style']),'line = '+q(x['line']),'bg = '+nums(a['bg'])]
        if x['name']!=x['key']: p.insert(1,'title = '+q(x['name']))
        if a.get('fig'): p+=['fig = '+nums(a['fig']),'po = '+nums(a['po'])]
        if a.get('box'): p.append('box = '+nums(a['box']))
        if x['cls']: p.append('cls = '+q(x['cls']))
        if x['k']: p.append('k = '+q(x['k']))
        if x['cell'] is not None: p+=['cell = %d'%(x['cell']+1),'mural = '+q(x['line'].split(' \u00b7 ')[0])]
        if x['name'] in ('Fireball','Polymorph'): p.append('icon = '+q({'Fireball':'Spell_Fire_FlameBolt','Polymorph':'Spell_Nature_Polymorph'}[x['name']]))
        o.append('  [%s] = { %s },'%(q(x['key']),', '.join(p)))
    o.append('}) do\n  e.bg[1] = e.bg[1] + FIRST; if e.fig then e.fig[1] = e.fig[1] + FIRST; e.po[1] = e.po[1] + FIRST end\n  RG.ARCADE_ROAD[k] = e\nend')
    TY=dict(beast=1,dragonkin=2,demon=3,elemental=4,giant=5,undead=6,humanoid=7,murloc=7)
    def row(x):
        mn=x['rule'].startswith('M('); tr=re.match(r'M\(\d+, \d+, \d+, "(\w+)"',x['rule']); kind=x['kind'] or (2 if mn or x['style']=='alt' else 1 if x['style']=='sec' else 3)
        return '  { %d, %s, %d, %d, %s, %s, nil, %s, %s },'%(kind,q(x['name']),x['tier'],TY[tr[1]] if mn else 7 if kind==2 else 0,q(x['line'].replace(' \u00b7 ',', ')+'.'),q(x['set']),'true' if x['style']=='sec' else 'nil',q(x['key']))
    o.append('\n-- { kind, name, tier, creature type, text, set, -, bound, key }\nfor _, r in ipairs({'); o+=[row(x) for x in CARDS if x['style']!='sec']; o.append('}) do RG.ARCADE_DATA[#RG.ARCADE_DATA + 1] = r end')
    o.append('RG.ARCADE_SECRETS = {'); o+=[row(x) for x in CARDS if x['style']=='sec']; o.append('}')
    o.append('-- an alternate painting plays as the card it was painted from\nRG.ARCADE_ALT_OF = {'); o+=['  [%s] = %s,'%(q(x['key']),q(x['base'])) for x in CARDS if x['base']]; o.append('}')
    o.append('for _, s in ipairs({')
    for i,(n,_) in enumerate(SETS): o.append('  { %s, %d, 1, 60, { %s }, road = true },'%(q(n),90101+i,', '.join(q(x['key']) for x in CARDS if x['set']==n)))
    o.append('}) do RG.ARCADE_DUNGEONS[#RG.ARCADE_DUNGEONS + 1] = s end')
    o.append('\nfor k, v in pairs({'); o+=['  [%s] = %s,'%(q(x['key']),q(x['story'])) for x in CARDS]; o.append('}) do RG.ARCADE_LORE[k] = v end')
    o.append(RD.RULES.rstrip('\n').replace('as for ArcadeSignatures.lua','as for ArcadeRoadCards.lua')); o+=['  X[%s] = %s'%(q(x['key']),x['rule']) for x in CARDS if x['rule']]; o.append('  return X\nend\n')
    open('ArcadeGalleryCards.lua','w',encoding='utf-8',newline='\n').write('\n'.join(o)); print('ArcadeGalleryCards.lua',os.path.getsize('ArcadeGalleryCards.lua')//1024,'KB')
if __name__=='__main__':
    if sys.argv[1]=='bake': bake()
    lua()
