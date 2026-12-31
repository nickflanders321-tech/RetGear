"""The older bosses' and Legendaries' pictures in the road cards' look: each boss, posed, in front of its own home, with its own light.
Painted as layers with road_art.py's tools (NAME-bg.png, NAME-fig.png, NAME-fx.png) into tools/harness/.cache/look/art/. Who is painted:
look_roster.json (look_roster.py); how each one stands: look_poses.py; packed and written to the add-on by look.py.
    python3 tools/arcade/look_art.py 0 4 [names]     paints a quarter of them (run four at once)"""
import sys,os,json,re,io,zlib,hashlib
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..'))
import numpy as np
from PIL import Image,ImageFilter
import art_packfronts as P, art_fullscenes as FS, road_art as RA
from road_cards import slug
import look_poses as LP
M=RA.M; OUT='tools/harness/.cache/look/art/'; HOME='tools/harness/.cache/look/home/'
for d in (OUT,HOME): os.makedirs(d,exist_ok=True)
RA.OUT=OUT
X=json.load(open('tools/arcade/look_roster.json',encoding='utf-8')); FILES=X['files']
FX=dict(fire='fire',frost='cyan',shadow='violet',holy='gold',nature='green',arcane='pink',storm='cyan',blood='red',dust='gold',steel='moon',sea='cyan',fel='green')
wslug=lambda n: re.sub(r'[^a-z0-9]+','-',n.lower()).strip('-')
# the part of a loading screen that is clear of the creature painted in it (as ArcadeSetMythics.lua SIDE)
SIDE={"Blackrock Spire":.77,"Onyxia's Lair":.2,"Naxxramas":.75,"Ruins of Ahn'Qiraj":.72,"Temple of Ahn'Qiraj":.68}
def home(n):
    """a place's tall picture: its painting, its pack's, or a part of its loading screen"""
    f=HOME+wslug(n)+'.png'
    if os.path.exists(f): return f
    t=RA.FIN+wslug(n)+'-t.png'
    if n in P.PACKS: im=Image.open(P.background(n,P.PACKS[n])).convert('RGB')
    elif os.path.exists(t): im=Image.open(t).convert('RGB')
    else:
        import model as R
        fid,wide=FILES[n]; im=Image.open(io.BytesIO(R.casc().read(fid))).convert('RGB'); w,h=im.size
        im=im.crop((0,int(h*.17),w,int(h*.83))) if wide else im.crop((0,int(h*.232),w,int(h*.79))).resize((int(w*1.333*700/h),700),Image.LANCZOS)
        cw=int(im.height*672/942); x=int((im.width-cw)*SIDE.get(n,.5)); im=im.crop((x,0,x+cw,im.height))
    w,h=im.size; r=672/942; cw,ch=min(w,h*r),min(h,w/r); x,y=(w-cw)/2,(h-ch)*.3
    im.crop((int(x),int(y),int(x+cw),int(y+ch))).resize((1008,1413),Image.LANCZOS).save(f); return f
# a dungeon's own card: the part of its loading screen worth a card (its middle, how far down it starts, brightness, contrast)
CARD={"Uldaman":(.6,.24,1.5,.95),"The Temple of Atal'Hakkar":(.555,.24,1.25,1.1),"Onyxia's Lair":(.6,.24,1.25,1.1),"Shadowfang Keep":(.47,.262,1.25,1.05),"Maraudon":(.4,.255,1.1,1.05)}
def card(n):
    f=HOME+'card-'+wslug(n)+'.png'
    if n not in CARD: return home(n)
    if not os.path.exists(f):
        import model as R
        im=Image.open(io.BytesIO(R.casc().read(FILES[n][0]))).convert('RGB'); w,h=im.size; m,top,g,c=CARD[n]; im=im.crop((0,int(h*top),w,int(h*.785))); im=im.resize((int(1.3333*942/(.785-top)),942),Image.LANCZOS)
        x=int(im.width*m-336); im=im.crop((x,0,x+672,942)).filter(ImageFilter.UnsharpMask(3,80,2)); a=(RA.f32(im)*g-.4)*c+.4; Image.fromarray((a.clip(0,1)*255).astype(np.uint8)).resize((1008,1413),Image.LANCZOS).save(f)
    return f
def disp(b): return b['disp'] if isinstance(b['disp'],int) else M.tables()['npc'][b['disp']]
def recipe(b):
    """how it stands: the rules, then what look_poses.py says of it"""
    n=b['key']; who=n.replace('Witness: ',''); c=dict(anim=0,at=.3,yaw=.35,w=None,x=.5,y=None,fx=None,fx2=None,flip=False,big=1.0,sat=1.06,gain=1.16)
    s=FS.SCENES.get(n)
    if s: c.update(fx=FX[s['fx']],fx2=s['fx2'] and FX[s['fx2']])
    if not c['fx']: c['fx']=LP.TRIBE.get(b['tribe'],'gold')
    c.update(LP.POSE.get(who,{})); c.update(LP.POSE.get(n,{})); return c
KEY=lambda b: hashlib.md5(json.dumps([b,recipe(b),VER],sort_keys=True).encode()).hexdigest()[:12]
VER=2
class Scene(RA.Sc):
    def __init__(s,name,im,blur):
        s.n,s.W,s.H=name,672,942; s.rng=np.random.default_rng(zlib.crc32(name.encode())); s.Y,s.X=np.mgrid[:942,:672].astype(np.float32)
        s.B=RA.f32(im.resize((672,942),Image.LANCZOS).filter(ImageFilter.GaussianBlur(blur))).copy(); s.F=np.zeros((1062,792,4),np.float32); s.L=np.zeros((942,672,3),np.float32)
def paint(b):
    n=b['key']; c=recipe(b); q=zlib.crc32(n.encode()); T=M.tables(); who=n.replace('Witness: ','')
    # its home: each boss of a place in a part of it of its own, every other one seen from the other side
    im=Image.open(home(c.get('home') or b['home'])); z=1.0+.28*((q>>4)%8)/7; w,h=im.width/z,im.height/z; x,y=(im.width-w)*((q>>8)%11)/10,(im.height-h)*((q>>12)%5)/8; im=im.crop((int(x),int(y),int(x+w),int(y+h)))
    if q&1: im=im.transpose(Image.FLIP_LEFT_RIGHT)
    s=Scene(slug(n),im,2.6); m=float(s.B.mean()); s.B*=min(1.8,max(.75,.32/max(m,.03))); f=c['fx']
    s.B*=c.get('dark',1); s.light(.5,.26,.5,f,.7*c.get('dark',1))
    wp=T['weapon'].get(who) or []; hold=c['hold'] if 'hold' in c else [((0 if T['item'][i][2]==14 else hd),i) for hd,i in zip((1,2),wp) if i in T['item']]
    o=dict(anim=c['anim'],at=c['at'],yaw=c['yaw'],pitch=c.get('pitch',-.08),persp=c.get('persp',.75),rim=tuple(np.array(RA.col[f])*1.8),amb=c.get('amb',.42),sat=c['sat'],gain=c['gain'],hold=hold)
    for k in ('hide','add','fx_','roll'):
        if k in c: o[k.strip('_')]=c[k]
    fig=M.draw(disp(b),size=c.get('size',640),**o)
    if c['flip']: fig=fig.transpose(Image.FLIP_LEFT_RIGHT)
    # (measured by its bulk: a sword held out or a staff held up may reach past, and doesn't push its owner aside)
    al=(np.asarray(fig.getchannel('A'),np.float32)>150).astype(np.float32); ends=lambda v,p: (int(np.searchsorted(np.cumsum(v)/v.sum(),p)),int(np.searchsorted(np.cumsum(v)/v.sum(),1-p)))
    x0,x1=ends(al.sum(0),.025); y0,y1=ends(al.sum(1),.006); fw,fh=max(1,x1-x0),max(1,y1-y0)
    # as large as it can be: a tall one is cut at the words, a wide one reaches over the frame on both sides
    wd=c['w'] or min(1.16,1.22*942/672*fw/fh)*c['big']; k=wd*672/fw; fhs=fh*k/942; top=c['y'] if c['y'] is not None else max(.05,.37-fhs/2)
    fig=fig.resize((max(1,int(fig.width*k)),max(1,int(fig.height*k))),Image.LANCZOS); L=Image.new('RGBA',(792,1062)); L.paste(fig,(int(60+c['x']*672-(x0+x1)/2*k),int(60+top*942-y0*k))); a=RA.f32(L)
    sh=RA.f32(L.getchannel('A').filter(ImageFilter.GaussianBlur(26)))[60:-60,60:-60,None]; s.B*=1-.25*np.roll(sh,14,0); s.F=a.copy()
    s.bits(50,f,1,4,2.5,k=.8)
    if c['fx2']: s.bits(24,c['fx2'],1,3,3,k=.6)
    s.save(.45); open(OUT+s.n+'.key','w').write(KEY(b))
def main():
    k,n=int(sys.argv[1]),int(sys.argv[2]); only=set(sys.argv[3:]); B=[b for b in X['bosses'] if not only or b['key'] in only or slug(b['key']) in only]
    B=[b for b in B if only or not (os.path.exists(OUT+slug(b['key'])+'.key') and open(OUT+slug(b['key'])+'.key').read()==KEY(b))]
    for b in B[k::n]:
        try: paint(b); print('ok',b['key'],flush=True)
        except Exception as e: import traceback; traceback.print_exc(limit=-3); print('FAILED',b['key'],repr(e)[:200],flush=True)
if __name__=='__main__': main()
