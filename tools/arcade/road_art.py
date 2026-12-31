"""The road cards' pictures. Each card is painted as layers: NAME-bg.png (the place), NAME-fig.png (who steps out of the frame,
with 60 px of room all round) and NAME-fx.png (light on black). The creatures are the game's own models (art_packmodels2.py), the
places are this repo's world pictures (tools/world). `sh tools/arcade/road_art.sh [names]` paints them, four at a time.
Working files are in tools/harness/.cache/road/ (not tracked)."""
import sys,os,zlib,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image,ImageFilter,ImageDraw
import art_packmodels2 as M
D='tools/harness/.cache/t/mock/'; FIN='tools/harness/.cache/world/final/'; OUT='tools/harness/.cache/road/'; os.makedirs(OUT,exist_ok=True)
col=dict(fire=(1,.5,.14),gold=(1.1,.82,.4),cyan=(.35,.85,1.2),blue=(.35,.55,1.2),violet=(.7,.35,1.15),green=(.45,1.05,.4),red=(1.1,.22,.15),moon=(.7,.85,1.2),pink=(1.1,.45,.7),white=(1,1,1))
def f32(im): return np.asarray(im,np.float32)/255
class Sc:
    def __init__(s,name,bg,W=672,H=942,blur=0,gain=1,at=.5,zoom=1,yat=.3,tint=None,sat=1):
        s.n,s.W,s.H=name,W,H; s.rng=np.random.default_rng(zlib.crc32(name.encode())); s.Y,s.X=np.mgrid[:H,:W].astype(np.float32)
        if isinstance(bg,tuple): s.B=np.ones((H,W,3),np.float32)*np.array(bg,np.float32)
        else:
            im=Image.open(D+'pl-'+bg[1:]+'.png' if bg[0]=='@' else FIN+bg+'-t.png').convert('RGB'); w,h=im.size; r=W/H; ch=min(h,w/r)/zoom; cw=ch*r; x,y=(w-cw)*at,(h-ch)*yat
            im=im.crop((int(x),int(y),int(x+cw),int(y+ch))).resize((W,H),Image.LANCZOS); im=im.filter(ImageFilter.GaussianBlur(blur)) if blur else im; s.B=f32(im)*gain
        g=s.B.mean(-1,keepdims=True); s.B=g+(s.B-g)*sat
        if tint: s.B=s.B*(1-tint[1])+g*np.array(col[tint[0]],np.float32)*tint[1]*1.3
        s.F=np.zeros((H+120,W+120,4),np.float32); s.L=np.zeros((H,W,3),np.float32)
    def noise(s,cell,oct=4,sx=1):
        out,amp=np.zeros((s.H,s.W),np.float32),1.
        for _ in range(oct):
            g=s.rng.random((int(s.H/cell)+3,int(s.W/cell/sx)+3)).astype(np.float32); out+=amp*np.asarray(Image.fromarray(g).resize((int(g.shape[1]*cell*sx)+1,int(g.shape[0]*cell)+1),Image.BICUBIC))[:s.H,:s.W]; amp*=.55; cell=max(3,cell/2)
        return (out-out.min())/(np.ptp(out)+1e-6)
    def light(s,x,y,r,c,k=1,where='B',p=2,sy=1):
        d=np.hypot(s.X-x*s.W,(s.Y-y*s.H)*sy)/(r*s.W); v=np.exp(-d**p)[...,None]*np.array(col[c],np.float32)*k
        if where=='B': s.B=s.B+v*(1-.4*np.clip(s.B,0,1))
        else: s.L+=v
    def fog(s,y,h,c,k=.5,cell=130):
        n=s.noise(cell,4,2.4); m=np.exp(-((s.Y/s.H-y)/h)**2)*np.clip(n*1.6-.35,0,1)*k; m=m[...,None]; s.B=s.B*(1-m)+np.array(col[c],np.float32)*m*.75
    def dark(s,y0,y1,k): s.B*=1-k*np.clip((s.Y/s.H-y0)/(y1-y0),0,1)[...,None]
    def fig(s,q,x=.5,y=None,foot=None,w=None,h=None,to='F',flip=False,rim='gold',dim=1,sil=None,blur=0,haze=0,shadow=.55,size=900,amb=.4,key=None,fill=None,rk=1.5,rot=0,sat=1.06,gain=1.16,persp=None,fxk=1,bottom=0):
        n,o=M.parse(q); o=dict(o); o.setdefault('persp',.55); c=np.array(col[rim])*rk
        if key: o['key']=tuple(np.array(col[key])*1.25)
        if fill: o['fill']=tuple(np.array(col[fill]))
        im=M.draw(n,size=size if (w or h or 1)>.45 else 520,rim=tuple(c),amb=amb,sat=sat,gain=gain,fx=fxk,**o)
        if flip: im=im.transpose(Image.FLIP_LEFT_RIGHT)
        if rot: im=im.rotate(rot,Image.BICUBIC,expand=True)
        x0,y0,x1,y1=im.getchannel('A').point(lambda a:255 if a>150 else 0).getbbox(); k=w*s.W/(x1-x0) if w else h*s.H/(y1-y0)
        top=y*s.H if y is not None else foot*s.H-(y1-y0)*k; im=im.resize((max(1,int(im.width*k)),max(1,int(im.height*k))),Image.LANCZOS); im=im.filter(ImageFilter.GaussianBlur(blur)) if blur else im
        L=Image.new('RGBA',(s.W+120,s.H+120)); L.paste(im,(int(60+x*s.W-(x0+x1)/2*k),int(60+top-y0*k))); a=f32(L); al=a[...,3:].copy(); rgb=a[...,:3]*dim
        if sil: rgb=np.ones_like(rgb)*np.array(sil,np.float32)*.9+rgb*.18
        if haze: c2=s.B.mean((0,1)); rgb=rgb*(1-haze)+c2*haze
        if bottom: yy=(np.mgrid[:s.H+120,:1][0]-60)/s.H; al*=1-np.clip((yy-bottom)/.14,0,1)[...,None]
        if foot and shadow:
            wd=(x1-x0)*k; e=np.exp(-(((s.X-x*s.W)/(wd*.55))**2+((s.Y-foot*s.H)/(wd*.13))**2)); s.B*=1-shadow*e[...,None]
        elif shadow and to=='F':
            sh=f32(L.getchannel('A').filter(ImageFilter.GaussianBlur(26)))[60:-60,60:-60,None]; s.B*=1-.45*shadow*np.roll(sh,14,0)
        if to=='B': A=al[60:-60,60:-60]; s.B=s.B*(1-A)+rgb[60:-60,60:-60]*A
        else: s.F=np.dstack([s.F[...,:3]*(1-al)+rgb*al,s.F[...,3:]*(1-al)+al])
    def bits(s,n,c,lo=1,hi=4,streak=3,slant=0,y0=0,y1=1,k=1):
        im=Image.new('L',(s.W,s.H)); d=ImageDraw.Draw(im)
        for _ in range(n):
            x,y,z=s.rng.uniform(0,s.W),s.H*s.rng.uniform(y0,y1),s.rng.uniform(lo,hi); t=slant+s.rng.normal()*.35; q=streak*z; d.line((x,y,x+math.sin(t)*q,y-math.cos(t)*q),fill=int(s.rng.uniform(110,255)),width=max(1,int(z)))
        v=sum(a*f32(im.filter(ImageFilter.GaussianBlur(b))) for a,b in ((1,.6),(.9,5))); s.L+=v[...,None]*np.array(col[c],np.float32)*k
    def bokeh(s,n,c,r0=14,r1=34,k=.35):
        im=Image.new('L',(s.W,s.H))
        for _ in range(n):
            t=Image.new('L',(s.W,s.H)); r=s.rng.uniform(r0,r1); x=s.rng.choice([s.rng.uniform(0,.22),s.rng.uniform(.78,1)])*s.W; y=s.rng.uniform(.05,.75)*s.H; ImageDraw.Draw(t).ellipse((x-r,y-r,x+r,y+r),fill=int(s.rng.uniform(90,200))); im=Image.fromarray(np.maximum(np.asarray(im),np.asarray(t)))
        s.L+=f32(im.filter(ImageFilter.GaussianBlur(5)))[...,None]*np.array(col[c],np.float32)*k
    def bolt(s,pts,c='cyan',wd=5,rough=.16,where='L',k=1):
        P=[]
        for a,b in zip(pts,pts[1:]):
            q=[np.array((a[0]*s.W,a[1]*s.H)),np.array((b[0]*s.W,b[1]*s.H))]
            for _ in range(5):
                r=[]
                for u,v in zip(q,q[1:]): dd=v-u; r+=[u,(u+v)/2+np.array([-dd[1],dd[0]])*s.rng.normal()*rough]
                q=r+[q[-1]]
            P+=q
        im=Image.new('L',(s.W,s.H)); ImageDraw.Draw(im).line([tuple(p) for p in P],fill=255,width=wd); v=sum(a*f32(im.filter(ImageFilter.GaussianBlur(b))) for a,b in ((1.1,.7),(1,5),(1.3,18)))[...,None]
        core=f32(im)[...,None]*.7; L=(v*np.array(col[c],np.float32)+core)*k
        if where=='L': s.L+=L
        else: s.B+=L
    def ball(s,x,y,r,c1='fire',where='B'):     # a ball of fire with a torn edge
        d=np.hypot(s.X-x*s.W,s.Y-y*s.H)/(r*s.W); n=s.noise(60,5); a=np.arctan2(s.Y-y*s.H,s.X-x*s.W); e=d+ (n-.5)*.55; core=np.clip(1.15-e*1.25,0,1); m=np.clip(1.25-e,0,1)
        v=(m**1.2)[...,None]*np.array((1.3,.42,.07),np.float32)+(core**1.2)[...,None]*np.array((.9,.75,.32),np.float32)+(np.clip(.6-e,0,1)**1.3)[...,None]*np.array((.6,.8,.9),np.float32); v+=np.exp(-(d/2.1)**2)[...,None]*np.array((.75,.25,.05),np.float32)*.8
        if where=='B': s.B=s.B*(1-np.clip(m*1.4,0,1)[...,None]*.8)+v
        else: s.L+=v
    def save(s,vig=.4,L=1,flat=False,gainF=1):
        v=1-vig*np.clip(np.hypot((s.X-s.W/2)/(s.W*.66),(s.Y-s.H*.42)/(s.H*.66))-.5,0,1); knee=lambda a:np.where(a>.8,.8+(1-np.exp(-(a-.8)*2))*.2,a).clip(0,1); u=lambda a:(knee(a)*255+.5).astype(np.uint8)
        Image.fromarray(u(s.B*v[...,None])).save(OUT+s.n+'-bg.png'); a=s.F[...,3:]; rgb=np.where(a>1e-3,s.F[...,:3]/np.maximum(a,1e-3),0)*gainF; Image.fromarray(np.dstack([u(rgb),(a[...,0]*255).clip(0,255).astype(np.uint8)]),'RGBA').save(OUT+s.n+'-fig.png')
        Image.fromarray(u(s.L*L)).save(OUT+s.n+'-fx.png')
C={}
def card(f): C[f.__name__]=f; return f
G='Stormwind City Guard'; W_='Night Watch Guard'
# 1 legends
@card
def hogger():
    s=Sc('hogger','@v_field',blur=4,gain=1.05,zoom=1.15); s.light(.5,.28,.55,'gold',.75); s.fig('Hogger|anim=16|at=.5|yaw=.3|pitch=-.2|persp=1.0',x=.5,y=.05,w=1.22,rim='gold',size=1100); s.bits(55,'gold',1,4,2); s.bokeh(4,'gold'); s.save()
@card
def stitches():
    s=Sc('stitches','@v_road',blur=1.5,gain=1.25); s.light(.6,.17,.3,'moon',1.1); s.light(.6,.17,.7,'green',.35); s.fog(.62,.12,'green',.6); s.fig('Stitches|anim=17|at=.45|yaw=.35|pitch=-.28|persp=.8',x=.54,y=.07,w=1.12,rim='green',rk=1.8,amb=.3,size=1100)
    s.fig(W_+'|anim=26|yaw=2.7',x=.16,foot=.9,h=.27,sil=(.04,.05,.05),rim='fire',rk=3,dim=1.6); s.fig('Watcher Callahan|anim=26|yaw=3.6',x=.86,foot=.93,h=.29,sil=(.04,.05,.05),rim='fire',rk=3,dim=1.6); s.light(.05,.7,.07,'fire',1.0,'L'); s.light(.96,.7,.07,'fire',1.0,'L'); s.bits(30,'green',1,3,1.5,k=.8); s.save()
@card
def morladim():
    s=Sc('morladim','morgan-s-plot',blur=1.5,gain=1.5,sat=.7,tint=('violet',.35)); s.light(.5,.25,.4,'violet',.85); s.fog(.5,.18,'moon',.75); s.fig("Mor'Ladim|anim=17|at=.42|yaw=.4|pitch=.02|persp=.5",x=.5,y=.06,w=1.0,dim=.72,rim='cyan',rk=2.8,amb=.26,sat=.75,size=1100); s.fog(.8,.1,'moon',.6); s.bits(40,'cyan',1,3,1.2,k=.8); s.save(.55)
@card
def kingbangalash():
    s=Sc('kingbangalash','@v_jungle',blur=4,gain=.95,zoom=1.1); s.light(.62,.15,.5,'gold',.6); s.fig('Shadowmaw Panther|yaw=.3',x=.12,y=.3,w=.4,to='B',dim=.3,rim='green',blur=1.5); s.fig('Shadowmaw Panther|yaw=-.3',x=.9,y=.27,w=.4,to='B',dim=.3,rim='green',blur=1.5); s.fig('King Bangalash|anim=16|at=.5|yaw=.55|pitch=-.06|persp=.4',x=.56,y=.15,w=1.32,rim='gold',size=1100)
    im=Image.new('L',(s.W,s.H)); d=ImageDraw.Draw(im)
    for bx,by,a0,ln in ((-20,960,-1.1,430),(20,980,-1.4,380),(90,990,-1.2,300),(700,970,-2.05,430),(660,985,-1.75,350),(590,995,-1.95,280),(-30,820,-.5,260),(700,800,-2.7,240)):
        for t in np.linspace(0,1,26):
            x=bx+math.cos(a0+t*.35)*ln*t; y=by+math.sin(a0+t*.35)*ln*t
            for sd in (-1,1): L=95*math.sin(math.pi*min(1,t+.12))*.9; q=a0+sd*(1.0-.3*t); d.line((x,y,x+math.cos(q)*L,y+math.sin(q)*L),fill=255,width=7)
    a=f32(im.filter(ImageFilter.GaussianBlur(3)).resize((s.W,s.H)))[...,None]; A=np.zeros((s.H+120,s.W+120,1),np.float32); A[60:-60,60:-60]=a; s.F=np.dstack([s.F[...,:3]*(1-A)+np.array((.03,.1,.05),np.float32)*A,s.F[...,3:]*(1-A)+A]); s.bits(30,'gold',1,3,1,k=.7); s.save()
@card
def mankrik():
    s=Sc('mankrik','@v_camp',blur=2.5,gain=.85); s.light(.5,.85,.7,'fire',.55); s.fig('Mankrik|anim=0|yaw=.75|pitch=.02|persp=.7',x=.56,y=.08,w=1.0,rim='fire',rk=2.2,amb=.32,key='fire',fill='blue',size=1100,bottom=.72); s.bits(60,'fire',1,3,3,y0=.35,k=.9); s.save(.5)
# 4 companions
@card
def blacktabby():
    s=Sc('blacktabby','@v_gnight',gain=1.05); s.fig('Black Tabby|yaw=.95|pitch=.05',x=.34,foot=.71,w=.42,dim=.85,rim='gold',rk=2.4); s.light(.68,.33,.3,'gold',.25,'L'); s.save(.35)
@card
def mechanicalsquirrel():
    s=Sc('mechanicalsquirrel','gnomeregan',blur=2,gain=1.1,yat=.6); s.light(.5,.3,.4,'gold',.5); s.fig('Mechanical Squirrel|yaw=.55|pitch=-.05',x=.52,foot=.68,w=.5,rim='gold',rk=1.8); s.bits(24,'gold',1,3,3,y0=.3,y1=.7); s.save()
@card
def spritedarterhatchling():
    s=Sc('spritedarterhatchling','moonglade',blur=2.5,gain=1.05,sat=.8,tint=('blue',.3)); s.light(.5,.24,.3,'moon',1.0); s.light(.5,.3,.55,'violet',.5); s.fig('Sprite Darter Hatchling|yaw=.6|pitch=-.12',x=.5,foot=.7,w=.52,rim='cyan',rk=2.2,sat=1.25); s.bits(50,'cyan',1,4,.6,k=1); s.bokeh(4,'violet'); s.save()
@card
def crimsonwhelpling():
    s=Sc('crimsonwhelpling','wetlands',blur=2,gain=1.0); s.light(.42,.3,.4,'gold',.7); s.fig('Crimson Whelpling|yaw=.65|pitch=-.12',x=.56,foot=.7,w=.56,rim='gold',rk=2); s.ball(.2,.555,.055); s.light(.2,.555,.16,'fire',.6,'L'); s.bits(20,'fire',1,3,3,y0=.4,y1=.65); s.save()
@card
def prairiedog():
    s=Sc('prairiedog','mulgore',gain=1.1); s.light(.3,.12,.5,'gold',.5); s.fig('Prairie Dog|yaw=.7',x=.6,foot=.72,h=.2,rim='gold',rk=2); s.save(.3)
# 5 spells: the effect, on a wide picture
@card
def pyroblast():
    s=Sc('pyroblast','blackrock-mountain',660,470,blur=3,gain=.55,yat=.3); s.fig('Khelden Bremen|anim=53|at=.5|yaw=1.2',x=.1,foot=.93,h=.42,to='B',rim='fire',rk=3,dim=.8); im=np.zeros((470,660),np.float32)
    for k in range(9): s.light(.26+.03*k,.6-.013*k,.06+.012*k,'fire',.28)
    s.ball(.6,.43,.25); s.fig(G+'|anim=26|yaw=-1.3',x=.95,foot=1.02,h=.5,to='B',sil=(.05,.03,.04),rim='fire',rk=4,dim=.8); s.bits(110,'fire',1,4,5,slant=-1.2); s.save(.45)
@card
def blessingofprotection():
    s=Sc('blessingofprotection','westfall',660,470,blur=3,gain=.75,yat=.4,tint=('gold',.25)); s.fig('Dreadmaul Ogre|anim=17|at=.45|yaw=1.2',x=.12,foot=1.0,h=.82,to='B',dim=.42,rim='gold',rk=3); s.fig('Splinter Fist Ogre|anim=17|at=.4|yaw=1.2',x=.88,foot=1.0,h=.82,to='B',dim=.42,rim='gold',rk=3,flip=True)
    s.light(.5,.6,.3,'gold',.8); s.fig('Farmer Saldean|anim=26|yaw=.2',x=.5,foot=.9,h=.42,to='B',rim='gold',rk=2)
    d=np.hypot((s.X-.5*s.W),(s.Y-.62*s.H)*1.0)/190; ring=np.exp(-((d-1)/.03)**2)*1.2+np.clip(d,0,1)**5*(d<1)*.55+np.exp(-((d-1)/.12)**2)*.4; hx=np.abs(np.sin(s.X/26)*np.sin(s.Y/26+s.X/52))**12*(d<1)*d*.5; s.B+=(ring+hx)[...,None]*np.array((1.05,.8,.36),np.float32)
    for x,y in ((.23,.52),(.77,.5)): s.light(x,y,.06,'white',1.2,'L')
    s.bits(40,'gold',1,4,1); s.save(.4)
@card
def vanish():
    s=Sc('vanish','@v_road',660,470,blur=2,gain=1.05,yat=.55); s.fig(G+'|anim=26|yaw=1.3',x=.13,foot=.96,h=.66,to='B',dim=.75,rim='violet',rk=2.4); s.fig(G+'|anim=26|yaw=1.2',x=.87,foot=.96,h=.66,to='B',dim=.75,rim='violet',rk=2.4,flip=True); s.fig(W_+'|anim=26|yaw=.3',x=.68,foot=.78,h=.42,to='B',dim=.55,rim='violet',rk=2)
    n=s.noise(90,5); d=np.hypot((s.X-.48*s.W)/1.0,(s.Y-.55*s.H)*.85)/175; m=np.clip(1.25-d-(n-.5)*1.3,0,1); a=np.clip(m*1.7,0,.96)[...,None]; shade=(.28+.85*n)[...,None]; s.B=s.B*(1-a)+shade*np.array((.78,.62,1.0),np.float32)*a
    s.light(.48,.5,.1,'violet',.5)
    im=Image.new('RGBA',(200,44)); q=ImageDraw.Draw(im); q.polygon([(0,22),(26,10),(128,10),(128,34),(26,34)],fill=(225,232,245,255)); q.polygon([(0,22),(26,22),(128,22),(128,34),(26,34)],fill=(150,160,185,255)); q.rectangle((128,2,138,42),fill=(190,140,60,255)); q.rectangle((138,14,186,30),fill=(90,40,40,255)); q.ellipse((180,10,200,34),fill=(200,150,70,255)); im=im.resize((110,24),Image.LANCZOS).rotate(63,Image.BICUBIC,expand=True)
    L=Image.new('RGBA',(s.W,s.H)); L.paste(im,(int(.455*s.W),int(.66*s.H))); a=f32(L); s.B=s.B*(1-a[...,3:])+a[...,:3]*a[...,3:]; s.light(.485,.86,.03,'white',.9,'L'); s.save(.45)
@card
def polymorph():
    s=Sc('polymorph','un-goro-crater',660,470,blur=3,gain=.7,yat=.4,tint=('violet',.3)); s.fig('Dreadmaul Ogre|yaw=.9',x=.13,foot=.98,h=.86,to='B',dim=.55,rim='violet',rk=2.6); s.fig('Splinter Fist Ogre|yaw=.9',x=.88,foot=.98,h=.86,to='B',dim=.55,rim='violet',rk=2.6,flip=True); s.light(.5,.55,.3,'violet',1.0); s.fig('Sheep|yaw=.75',x=.5,foot=.93,w=.4,to='B',rim='violet',rk=2)
    n=np.arctan2(s.Y-.6*s.H,s.X-.5*s.W); r=np.hypot(s.X-.5*s.W,s.Y-.6*s.H); s.B+=(np.clip(np.sin(n*3+r/22),0,1)**4*np.exp(-((r-165)/40)**2)*.7)[...,None]*np.array(col['violet'],np.float32); s.bits(70,'violet',1,4,1); s.save(.45)
@card
def chainlightning():
    s=Sc('chainlightning','redridge-mountains',660,470,blur=3,gain=.45,yat=.4,tint=('blue',.35))
    for x,f,h,dm in ((.86,.74,.36,1.25),(.6,.84,.5,1.15),(.27,1.0,.72,1.05)): s.light(x,f-h*.5,.16,'cyan',.55); s.fig('Riverpaw Gnoll|anim=%d|at=.5|yaw=.5'%(17 if x<.3 else 26),x=x,foot=f,h=h,to='B',rim='cyan',rk=3.2,dim=dm,amb=.3)
    s.bolt([(-.02,.05),(.27,.6),(.6,.56),(.86,.55)],wd=5); s.bolt([(-.02,.05),(.27,.6),(.6,.56),(.86,.55)],wd=2,rough=.3,k=.6); s.bits(60,'cyan',1,3,3); s.save(.5)
# 6 common folk (the arched window; heads may step out of it)
@card
def murloc():
    s=Sc('murloc','western-strand',blur=2.5,gain=1.05); s.fig('Murloc|anim=17|at=.4|yaw=.4|pitch=-.12|persp=.9',x=.5,y=.03,w=1.0,rim='cyan'); s.save(.3)
@card
def koboldminer():
    s=Sc('koboldminer',(.05,.035,.03)); n=s.noise(70,5); s.B+=(n[...,None]**2)*np.array((.2,.13,.08),np.float32); s.light(.5,.12,.5,'fire',.9)
    for x,y in ((.1,.2),(.16,.34),(.86,.16),(.93,.32),(.8,.4),(.05,.42)): s.light(x-.018,y,.009,'gold',1.3); s.light(x+.018,y,.009,'gold',1.3)
    s.fig('Kobold Miner|anim=0|yaw=.35|pitch=-.05|persp=.8',x=.5,y=.0,w=.98,rim='fire',rk=2,amb=.25,key='fire',size=1100); s.light(.41,.02,.1,'gold',1.1,'L'); s.save(.5)
@card
def riverpawgnoll():
    s=Sc('riverpawgnoll','redridge-mountains',blur=3,gain=1.0); s.fig('Riverpaw Runt|yaw=.5',x=.13,y=.18,w=.42,to='B',dim=.65); s.fig('Riverpaw Runt|yaw=.5',x=.88,y=.16,w=.42,to='B',dim=.65,flip=True); s.fig('Riverpaw Gnoll|anim=17|at=.42|yaw=.4|pitch=-.12|persp=.9',x=.5,y=.02,w=1.0); s.save(.3)
@card
def defiasbandit():
    s=Sc('defiasbandit','moonbrook',blur=3,gain=.95); s.light(.6,.15,.4,'gold',.5); s.fig('Defias Bandit|anim=26|yaw=.4|pitch=-.05|persp=.7',x=.45,y=.0,w=1.02,size=1100); s.save(.3)
@card
def spirithealer():
    s=Sc('spirithealer','raven-hill-cemetery',blur=2,gain=1.1,sat=.08,tint=('moon',.25)); s.light(.5,.16,.35,'cyan',.9); s.fig('Spirit Healer|yaw=.12|pitch=-.18',x=.5,y=.05,w=1.12,rim='cyan',rk=1.6); s.fog(.42,.1,'moon',.6); s.bits(40,'cyan',1,3,.8); s.save(.4)
# 7 battlegrounds
@card
def warsonggulch():
    s=Sc('warsonggulch','@warsong',gain=1.25); s.fig('Silverwing Sentinel|anim=26|yaw=1.1|pitch=-.05',x=.2,foot=.68,h=.42,rim='blue',rk=2.4); s.fig('Warsong Outrider|anim=26|yaw=1.1|pitch=-.05',x=.82,foot=.69,h=.44,rim='red',rk=2.4,flip=True); s.save(.35)
@card
def drekthar():
    s=Sc('drekthar','@frostwolf',blur=2.5,gain=.95,zoom=1.1,tint=('red',.25)); s.light(.5,.2,.45,'fire',.8); s.fig("Drek'Thar|anim=0|yaw=.45|pitch=-.15|persp=.7",x=.5,y=.04,w=.94,rim='red',rk=2.2,size=1100); s.fig('Frostwolf|yaw=.75|pitch=-.05',x=.16,foot=.74,w=.56,rim='fire',rk=1.8); s.fig('Frostwolf|yaw=.75|pitch=-.05',x=.86,foot=.76,w=.56,rim='fire',rk=1.8,flip=True); s.bits(50,'fire',1,4,3); s.save()
# 8 story
def ink(s,poly,q,x,y,w,tint,**k):
    t=Sc('tmp%s'%len(q),(.93,.9,.84),s.W,s.H); t.rng=s.rng; t.fig(q,x=x,y=y,w=w,to='B',shadow=0,**k); g=t.B.mean(-1); e=np.abs(np.gradient(np.asarray(Image.fromarray((g*255).clip(0,255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.4)),np.float32)/255)).sum(0) if 0 else sum(np.abs(v) for v in np.gradient(f32(Image.fromarray((g*255).clip(0,255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.4)))))
    dots=(np.sin((s.X+s.Y)*.62)*np.sin((s.X-s.Y)*.62)>.1); v=np.where(g>.6,.95,np.where(g>.3,np.where(dots,.45,.93),np.where(g>.16,.35,.08))); v=np.where(e>.055,.06,v)
    a=math.atan2(.42*s.H-0,1); lines=(np.sin(np.arctan2(s.Y-y*s.H-180,s.X-x*s.W)*46)>.86)&(g>.86); v=np.where(lines,.62,v); im=Image.new('L',(s.W,s.H)); d=ImageDraw.Draw(im); P=[(a*s.W,b*s.H) for a,b in poly]; d.polygon(P,fill=255); m=f32(im)[...,None]; s.B=s.B*(1-m)+v[...,None]*np.array(tint,np.float32)*m
    im=Image.new('L',(s.W,s.H)); ImageDraw.Draw(im).line(P+[P[0]],fill=255,width=9); m=f32(im)[...,None]; s.B=s.B*(1-m)+np.array((.05,.04,.04),np.float32)*m
@card
def hoggerslaststand():
    s=Sc('hoggerslaststand',(.05,.04,.04)); ink(s,[(-.02,-.02),(.6,-.02),(.5,.3),(-.02,.37)],G+'|anim=17|at=.4|yaw=.9|pitch=-.1',.24,.0,.62,(1,.93,.78)); ink(s,[(.62,-.02),(1.02,-.02),(1.02,.33),(.52,.29)],W_+'|anim=26|yaw=.6',.8,.03,.42,(1,.86,.7)); ink(s,[(-.02,.385),(.5,.315),(1.02,.345),(1.02,.72),(-.02,.66)],'Stormwind Royal Guard|anim=26|yaw=-.9',.9,.33,.5,(1,.8,.62)); ink(s,[(-.02,.675),(1.02,.735),(1.02,1.02),(-.02,1.02)],G+'|anim=1|yaw=1.4',.1,.7,.9,(1,.72,.52))
    s.fig('Hogger|anim=17|at=.42|yaw=.4|pitch=-.15|persp=.95',x=.45,y=.2,w=.92,rim='fire',rk=1.8,size=1100,sat=1.25,shadow=1.2); s.bits(30,'fire',1,4,3,k=.8); s.save(.2)
@card
def themarchondarkshire():
    s=Sc('themarchondarkshire','@v_road',blur=1.2,gain=1.1,tint=('green',.12)); s.light(.52,.2,.42,'green',1.0); s.light(.52,.16,.2,'moon',.8); s.fog(.5,.14,'green',.8); s.fig('Stitches|anim=17|at=.45|yaw=.25|pitch=-.12|persp=.4',x=.52,foot=.69,h=.62,to='B',dim=.42,rim='green',rk=3.6,amb=.25,size=1000); s.fog(.62,.07,'green',.7)
    for x,h in ((.12,.4),(.5,.36),(.88,.42)): s.fig(W_+'|anim=26|yaw=%.2f'%(3.14+(x-.5)*.7),x=x,foot=.93,h=h,sil=(.03,.03,.04),rim='fire',rk=3.5,dim=1.5)
    for x,y in ((.255,.62),(.36,.66),(.76,.61)): s.light(x,y,.035,'gold',1.4,'L'); s.light(x,y,.18,'fire',.6,'L')
    s.bits(40,'fire',1,3,3,y0=.4,y1=.75); s.save(.5)
@card
def mankrikssearch():
    s=Sc('mankrikssearch','the-barrens',gain=1.08); s.light(.3,.3,.4,'gold',.9)
    x,f=.5,.6; t=np.clip((s.Y/s.H-f)/.3,0,1); m=((s.Y/s.H>f)&(t<1))*np.exp(-(((s.X/s.W-x)-t*.13)/(.03+.02*t))**2)*(1-t*.6); s.B*=1-.55*m[...,None]
    s.fig('Mankrik|anim=0|yaw=2.8',x=x,foot=f,h=.17,dim=.62,rim='gold',rk=3); r=np.hypot((s.X-.25*s.W),(s.Y-.79*s.H)*2.2); s.B+=np.exp(-((r-15)/3.2)**2)[...,None]*np.array((1.2,.85,.3),np.float32)*.95; s.light(.262,.785,.014,'white',1.2,'L'); s.save(.3)
# 11
@card
def mythiclunarfestival():
    s=Sc('mythiclunarfestival','lake-elune-ara',blur=1.5,gain=.75,sat=.7,tint=('blue',.4)); s.light(.55,.18,.3,'moon',1.1); s.fig('Omen|anim=16|at=.5|yaw=.3|pitch=-.12|persp=1.0',x=.5,y=.1,w=1.22,rim='moon',rk=1.8,size=1100,bottom=.66)
    for x,y,c in ((.13,.1,'pink'),(.87,.07,'gold'),(.8,.2,'cyan')):
        for a in np.linspace(0,6.28,22): s.bolt([(x,y),(x+math.cos(a)*.085,y+math.sin(a)*.06)],c,1,.03,'B',.35)
    s.fog(.66,.07,'moon',.7); s.save(.45)
@card
def mythicfeastofwinterveil():
    s=Sc('mythicfeastofwinterveil','ironforge',blur=2.5,gain=1.0,tint=('gold',.15)); s.light(.5,.25,.5,'gold',.7); s.fig('Greatfather Winter|anim=0|yaw=.25|pitch=.02|persp=.8',x=.5,y=.05,w=.98,rim='gold',rk=1.8,size=1100); s.fig('Human Orphan|yaw=2.7',x=.17,foot=.8,h=.32,dim=.55,rim='gold',rk=2.8); s.fig('Orcish Orphan|yaw=3.6',x=.85,foot=.81,h=.3,dim=.55,rim='gold',rk=2.8); s.bits(70,'white',2,5,.2,k=.7); s.save()
@card
def mythicloveisintheair():
    s=Sc('mythicloveisintheair','the-temple-gardens',blur=3,gain=1.0,tint=('pink',.3)); s.light(.5,.22,.45,'pink',.8); s.fig('Kwee Q. Peddlefeet|anim=17|at=.4|yaw=.4|pitch=.2|persp=1.0',x=.5,y=.05,w=1.12,rim='pink',rk=1.8,size=1100,rot=14)
    im=Image.new('L',(s.W,s.H)); d=ImageDraw.Draw(im)
    for _ in range(26):
        x,y,r=s.rng.uniform(0,s.W),s.rng.uniform(0,s.H*.95),s.rng.uniform(6,15); d.ellipse((x-r,y-r*.55,x+r,y+r*.55),fill=int(s.rng.uniform(120,230)))
    s.L+=f32(im.filter(ImageFilter.GaussianBlur(1.6)))[...,None]*np.array((1,.4,.55),np.float32)*.7; s.save()
# ------------------------------------------------------------------ helpers for the many
def hero(n,q,bg,w=1.05,y=.05,x=.5,rim='gold',lc=None,blur=3,gain=1.0,fx=None,n_=45,ly=.24,lk=.75,vig=.4,after=None,before=None,zoom=1.05,tint=None,sat=1,fl=False,**k):
    s=Sc(n,bg,blur=blur,gain=gain,zoom=zoom,tint=tint,sat=sat); s.light(.5,ly,.5,lc or rim,lk)
    if before: before(s)
    s.fig(q,x=x,y=y,w=w,rim=rim,size=1100,flip=fl,**k)
    if after: after(s)
    if n_: s.bits(n_,fx or rim,1,4,2)
    s.save(vig)
def H(n,q,bg,**k): C[n]=lambda: hero(n,q,bg,**k)
def ring(s,x,y,r,c,w=.03,k=1,sy=1,where='B'):
    d=np.hypot(s.X-x*s.W,(s.Y-y*s.H)*sy)/(r*s.W); v=(np.exp(-((d-1)/w)**2)*1.2+np.exp(-((d-1)/(w*4))**2)*.45)[...,None]*np.array(col[c],np.float32)*k
    if where=='B': s.B+=v
    else: s.L+=v
def dome(s,x,y,r,c,k=1):
    d=np.hypot(s.X-x*s.W,s.Y-y*s.H)/(r*s.W); s.B+=((np.exp(-((d-1)/.03)**2)*1.2+np.clip(d,0,1)**5*(d<1)*.55+np.exp(-((d-1)/.12)**2)*.4)*k)[...,None]*np.array(col[c],np.float32)
def rays(s,x,y,c,n=14,k=.5,r=1.2,y1=2):
    a=np.arctan2(s.Y-y*s.H,s.X-x*s.W); d=np.hypot(s.X-x*s.W,s.Y-y*s.H)/(r*s.W); s.B+=(np.clip(np.sin(a*n+np.sin(a*3)*2),0,1)**3*np.exp(-d**1.5)*k*(s.Y<y1*s.H))[...,None]*np.array(col[c],np.float32)
def swirl(s,x,y,r,c,k=.7,arms=3,w=.25,tight=22):
    n=np.arctan2(s.Y-y*s.H,s.X-x*s.W); d=np.hypot(s.X-x*s.W,s.Y-y*s.H); s.B+=(np.clip(np.sin(n*arms+d/tight),0,1)**4*np.exp(-((d/(r*s.W)-1)/w)**2)*k)[...,None]*np.array(col[c],np.float32)
def pillar(s,x,c,wd=.12,k=.9,y1=.9):
    s.B+=(np.exp(-((s.X/s.W-x)/wd)**2)*np.clip((y1-s.Y/s.H)*8,0,1)*k)[...,None]*np.array(col[c],np.float32)
def shards(s,pts,c=(.75,.93,1.0),to='B'):       # ice: spikes with a lit and a dark side
    im=Image.new('RGBA',(s.W*2,s.H*2)); d=ImageDraw.Draw(im); q=lambda *v:tuple(int(min(1,a)*255) for a in v)
    for x,y,h,w,l in pts:
        X,Y,h,w=x*s.W*2,y*s.H*2,h*s.H*2,w*s.W*2; t=(X+l*h,Y-h); d.polygon([(X-w,Y),t,(X,Y+w*.3)],fill=q(*c)+(235,)); d.polygon([(X,Y+w*.3),t,(X+w,Y)],fill=q(c[0]*.5,c[1]*.66,c[2]*.85)+(235,)); d.line([(X-w*.4,Y-4),t],fill=(255,255,255,200),width=3)
    a=f32(im.resize((s.W,s.H),Image.LANCZOS)); s.B=s.B*(1-a[...,3:])+a[...,:3]*a[...,3:]
def vines(s,x,y,h,n=7,c=(.16,.34,.1),sp=.16):    # roots that climb out of the ground
    im=Image.new('RGBA',(s.W*2,s.H*2)); d=ImageDraw.Draw(im)
    for i in range(n):
        bx=x+(i/(n-1)-.5)*sp*2; ph=s.rng.uniform(0,6); hh=h*s.rng.uniform(.6,1.05); P=[]
        for t in np.linspace(0,1,30): P.append(((bx+(x-bx)*t*.8+math.sin(t*7+ph)*.03*(1-t*.3))*s.W*2,(y-hh*t)*s.H*2,(1-t)*17+3))
        for (a,b,w),(e,f,_) in zip(P,P[1:]):
            d.line((a,b+3,e,f+3),fill=(20,28,10,255),width=int(w+5)); 
        for (a,b,w),(e,f,_) in zip(P,P[1:]): d.line((a,b,e,f),fill=tuple(int(v*255) for v in c)+(255,),width=int(w)); d.line((a-w*.2,b,e-w*.2,f),fill=tuple(int(min(1,v*1.9)*255) for v in c)+(255,),width=max(1,int(w*.3)))
        for a,b,w in P[4::5]: r=11; d.ellipse((a-r-8,b-r*.6,a+r-8,b+r*.6),fill=(70,140,46,255)); d.ellipse((a-r+10,b-r*.6-8,a+r+10,b+r*.6-8),fill=(96,170,60,255))
    a=f32(im.resize((s.W,s.H),Image.LANCZOS)); s.B=s.B*(1-a[...,3:])+a[...,:3]*a[...,3:]
def ghost(s,q,x,foot,h,c='cyan',k=.6,**kw):     # someone you can see through
    t=s.B.copy(); s.fig(q,x=x,foot=foot,h=h,to='B',shadow=0,rim=c,rk=2.6,sat=.3,**kw); m=np.abs(s.B-t).sum(-1,keepdims=True)>.02; g=s.B.mean(-1,keepdims=True); s.B=np.where(m,t*(1-k)+(g*1.3+.12)*np.array(col[c],np.float32)*k,t)
def eyes(s,pts,c='gold',r=.007,k=1.4,gap=.016):
    for x,y in pts: s.light(x-gap,y,r,c,k); s.light(x+gap,y,r,c,k)
def pic(n,bg,g=1.0,sat=1,k=0,**kw):
    def f(): s=Sc(n,bg,gain=g,sat=sat,**kw); s.save(k)
    C[n]=f
# ------------------------------------------------------------------ legends of the road
@card
def natpagle():
    s=Sc('natpagle','@v_pier',gain=1.35,blur=1); s.light(.62,.2,.3,'gold',.9); s.fig('Nat Pagle|anim=0|yaw=.7|pitch=-.05|persp=.7',x=.56,y=.07,w=1.22,rim='gold',rk=2.2,size=1100,bottom=.72)
    im=Image.new('L',(s.W,s.H)); P=[(.02+.1*t,.4+.4*t) for t in np.linspace(0,1,24)]; ImageDraw.Draw(im).line([(a*s.W,b*s.H) for a,b in P],fill=200,width=2); s.B+=f32(im)[...,None]*.6
    s.bits(30,'gold',1,3,1,k=.7); s.bokeh(4,'gold'); s.save(.3)
H('princess','Princess|yaw=.55|pitch=-.06|persp=.6','brackwell-pumpkin-patch',w=1.12,y=.2,gain=1.05)
H('bellygrub','Bellygrub|anim=17|at=.4|yaw=.5|pitch=-.1|persp=.7','redridge-mountains',w=1.2,y=.14,rim='fire',lk=.4)
H('oldblanchy','Old Blanchy|yaw=.6|pitch=-.03|persp=.5','the-jansen-stead',w=1.0,y=.06,gain=1.05)
H('farmersaldean','Farmer Saldean|yaw=.35|pitch=0|persp=.6','westfall',w=.8,y=.08,x=.5)
H('gryanstoutmantle','Gryan Stoutmantle|anim=26|yaw=.4|pitch=-.05|persp=.6','@sentinel',w=1.0,y=.06)
H('marshaldughan','Marshal Dughan|yaw=.35|pitch=-.03|persp=.6','@goldday',w=.92,y=.07,blur=4)
H('abercrombie','Abercrombie|yaw=.4|pitch=.02|persp=.7','raven-hill-cemetery',w=.9,y=.09,rim='green',tint=('green',.2),lk=.6,fx='green')
H('toppermcnabb','Topper McNabb|yaw=.3|pitch=.05|persp=.7','stormwind-city',w=.82,y=.1,blur=4)
H('innkeeperfarley','Innkeeper Farley|yaw=.35|pitch=0|persp=.6','@goldnight',w=.86,y=.08,rim='fire',blur=5)
H('olsooty',"Ol' Sooty|anim=0|yaw=.6|pitch=-.04|persp=.5",'the-loch',w=1.18,y=.15)
H('vagash','Vagash|anim=16|at=.5|yaw=.35|pitch=-.1|persp=.9','amberstill-ranch',w=1.15,y=.06,rim='moon',fx='white')
H('sarkoth','Sarkoth|anim=0|yaw=.5|pitch=.2|persp=.5','valley-of-trials',w=1.25,y=.12,rim='fire',lk=.5)
def imp(s): s.fig('Imp|yaw=.5',x=.84,foot=.72,h=.26,rim='fire',rk=2.2)
H('fizzledarkstorm','Fizzle Darkstorm|anim=53|at=.5|yaw=.4|pitch=.05|persp=.7','thunder-ridge',w=.95,y=.12,x=.44,rim='violet',lk=.9,after=imp)
H('thedefiastraitor','The Defias Traitor|anim=26|yaw=.4|pitch=-.03|persp=.6','moonbrook',w=.95,y=.06,rim='gold')
def pals(s):
    for x,f in ((.1,.62),(.9,.6)): s.fig('Murloc|anim=26|yaw=%.1f'%(.6 if x<.5 else -.4),x=x,foot=f,h=.3,to='B',dim=.5,rim='cyan')
H('oldmurkeye','Old Murk-Eye|anim=17|at=.4|yaw=.4|pitch=-.12|persp=.9','western-strand',w=1.4,y=.04,rim='cyan',before=pals,lk=.4)
H('larkorwi',"Lar'korwi|anim=16|at=.5|yaw=.45|pitch=-.05|persp=.8",'un-goro-crater',w=1.6,y=.08,x=.62,rim='green',lc='gold',lk=.5)
H('kingmukla','King Mukla|anim=26|yaw=.4|pitch=.0|persp=.6','the-savage-coast',w=1.12,y=.08)
H('sindall',"Sin'Dall|anim=0|yaw=.6|pitch=-.05|persp=.6",'@v_jungle',w=1.15,y=.17,lk=.5)
H('bhagthera',"Bhag'thera|anim=16|at=.5|yaw=.5|pitch=-.05|persp=.7",'@v_jungle',w=1.2,y=.14,rim='green',gain=.55,lk=.5,before=lambda s:eyes(s,((.12,.2),(.88,.3)),'green'))
def ns(s):
    s.fig("Shadowmaw Panther|yaw=.5",x=.12,y=.42,w=.42,to='B',dim=.35,rim='green',blur=1); s.fig("Sin'Dall|yaw=.4",x=.9,y=.4,w=.42,to='B',dim=.5,rim='gold',blur=1,flip=True)
H('hemetnesingwary','Hemet Nesingwary|yaw=.35|pitch=.02|persp=.7','nesingwary-s-expedition',w=.98,y=.08,before=ns)
H('baronrevilgaz','Baron Revilgaz|yaw=.35|pitch=.04|persp=.8','@booty',w=.92,y=.1,blur=4)
H('fleetmasterseahorn','Fleet Master Seahorn|yaw=.4|pitch=0|persp=.6','@p_ratchet',w=.88,y=.08,blur=4)
H('linken','Linken|anim=26|yaw=.4|pitch=-.05|persp=.7','fire-plume-ridge',w=1.0,y=.06,rim='green',lc='gold',lk=.9,fx='gold')
H('tirionfordring','Tirion Fordring|anim=0|yaw=.3|pitch=-.08|persp=.6','thondroril-river',w=1.0,y=.06,before=lambda s:rays(s,.5,.16,'gold',9,.6),lk=1.0)
H('pamelaredpath','Pamela Redpath|yaw=.25|pitch=.06|persp=.7','eastern-plaguelands',w=.72,y=.16,rim='cyan',lc='moon',sat=.5,gain=.8,fx='cyan',lk=.9)
def dr(s): s.fig('Bronze Dragonspawn|anim=0|yaw=.9|pitch=-.1',x=.85,y=.05,w=.8,to='B',dim=.28,rim='gold',rk=2.4,blur=2)
H('chromie','Chromie|anim=0|yaw=.25|pitch=.08|persp=.7','western-plaguelands',w=1.3,y=.13,x=.38,before=lambda s:(swirl(s,.5,.35,.5,'gold',.9,2,.4,40),rays(s,.5,.3,'gold',12,.4)),lk=1.0,gain=.7)
H('highlordtaelanfordring','Highlord Taelan Fordring|anim=26|yaw=.35|pitch=-.06|persp=.6','hearthglen',w=1.45,y=.05,x=.38,rim='gold',lk=.9)
def march2(s):
    for x in (.1,.9): s.fig('Stormwind City Guard|yaw=%.1f'%(.6 if x<.5 else -.3),x=x,foot=.72,h=.44,to='B',dim=.55,rim='gold',rk=2)
H('reginaldwindsor','Reginald Windsor|anim=0|yaw=.2|pitch=-.05|persp=.6','stormwind-city',w=.95,y=.06,before=march2,blur=2)
def mi(s): s.fig('Misha|anim=0|yaw=.9|pitch=-.03',x=.84,foot=.78,w=.72,rim='gold',rk=1.8)
H('rexxar','Rexxar|anim=0|yaw=.35|pitch=-.08|persp=.6','desolace',w=1.05,y=.03,x=.42,after=mi,lk=.9)
H('deathstalkervincent','Deathstalker Vincent|yaw=.35|pitch=.02|persp=.6','silverpine-forest',w=.92,y=.07,rim='green',gain=.8,tint=('green',.15),lk=.5)
H('tyrantdevilsaur','Tyrant Devilsaur|anim=16|at=.5|yaw=.55|pitch=-.15|persp=1.0','un-goro-crater',w=1.65,y=.05,x=.64,rim='gold',lk=.6)
H('echeyakee','Echeyakee|anim=16|at=.5|yaw=.5|pitch=-.08|persp=.8','the-barrens',w=1.2,y=.1,lk=.8)
H('lakotamani',"Lakota'mani|yaw=.6|pitch=-.12|persp=.8",'the-dust-plains',w=1.2,y=.12)
H('highoverlordsaurfang','High Overlord Saurfang|anim=26|yaw=.35|pitch=-.1|persp=.7','orgrimmar',w=1.12,y=.04,rim='fire',lk=.8,fx='fire',n_=80)
# ------------------------------------------------------------------ all aboard: the riders (the posters' own colours are made in road.py)
def rider(n,q,bg,**k):
    def f():
        s=Sc(n,bg,gain=1.05); s.fig(q,x=k.get('x',.5),y=k.get('y',.1),w=k.get('w',1.1),rim='gold',size=1100); s.save(.2)
    C[n]=f
rider('gryphontostormwind','Riding Gryphon|yaw=.8|pitch=-.15|persp=.9','stormwind-city')
rider('battotheundercity','Riding Bat|yaw=.7|pitch=-.12|persp=.9','undercity',y=.07)
rider('windridertothunderbluff','Wind Rider|yaw=.8|pitch=-.12|persp=.9','thunder-bluff',y=.08)
rider('hippogryphtomoonglade','Riding Hippogryph|yaw=.8|pitch=-.12|persp=.9','moonglade',y=.09)
for n,b in (('zeppelintotirisfal','@zep'),('thedeeprunline','@tram'),('boattomenethil','@v_boat'),('zeppelintogromgol','@p_grom'),('boattoteldrassil','@p_teld'),('boattoratchet','@p_ratchet')): pic(n,b)
# ------------------------------------------------------------------ story moments
@card
def therookeryrun():
    s=Sc('therookeryrun','blackrock-mountain',blur=2,gain=.75,tint=('fire',.3)); s.light(.5,.5,.6,'fire',.7)
    for x,y,w,yw in ((.12,.12,.34,.7),(.4,.03,.3,.3),(.72,.08,.36,-.3),(.93,.26,.34,-.7),(.05,.36,.3,.9),(.27,.25,.26,.6),(.62,.27,.26,-.4)): s.fig('Rookery Whelp|anim=16|at=%.2f|yaw=%.2f|pitch=-.1'%(s.rng.uniform(.2,.8),yw),x=x,y=y,w=w,to='B',dim=.8,rim='fire',rk=2)
    s.fig('Arthur the Faithful|anim=17|at=.4|yaw=3.0|pitch=-.05',x=.5,foot=.72,h=.36,rim='fire',rk=3,dim=.75)
    for x,y,w,yw in ((.16,.5,.44,.8),(.86,.5,.46,-.8)): s.fig('Rookery Whelp|anim=16|at=.5|yaw=%.2f|pitch=-.15|persp=.8'%yw,x=x,y=y,w=w,rim='fire',rk=2)
    s.bits(110,'fire',1,4,4); s.save(.5)
@card
def thegreatmasquerade():
    s=Sc('thegreatmasquerade','stormwind-city',blur=5,gain=.35,tint=('violet',.3)); s.light(.5,.3,.6,'violet',.9); s.fig('Onyxia|anim=0|yaw=.5|pitch=-.12|persp=.9',x=.55,y=.0,w=1.45,to='B',dim=.55,rim='fire',rk=2.4,size=1100,shadow=0); s.light(.42,.45,.3,'fire',.35)
    s.fig('Lady Katrana Prestor|anim=54|at=.5|yaw=.25|pitch=.0',x=.5,foot=.72,h=.42,rim='violet',rk=2.4); s.fig('Reginald Windsor|anim=26|yaw=2.6',x=.14,foot=.78,h=.36,rim='gold',rk=2.6,dim=.6); s.fig('Highlord Bolvar Fordragon|anim=26|yaw=3.7',x=.87,foot=.79,h=.38,rim='gold',rk=2.6,dim=.6); s.bits(60,'fire',1,4,2); s.save(.45)
@card
def pamelasdoll():
    s=Sc('pamelasdoll','corin-s-crossing',blur=1,gain=.9,sat=.35,tint=('moon',.25)); s.light(.5,.4,.3,'gold',.8); ghost(s,'Darrowshire Spirit|yaw=.5',.2,.62,.34); ghost(s,'Darrowshire Spirit|yaw=-.3',.82,.61,.34); s.fig('Pamela Redpath|yaw=.1|pitch=.02',x=.5,foot=.7,h=.32,rim='gold',rk=2.4); s.fog(.66,.06,'moon',.5); s.bits(40,'cyan',1,3,.8); s.save(.5)
@card
def waitforme():
    s=Sc('waitforme','westfall',gain=1.05); s.light(.6,.25,.4,'gold',.6); s.fig('Riverpaw Gnoll|anim=5|at=.4|yaw=.6',x=.1,foot=.58,h=.17,to='B',dim=.7); s.fig('Riverpaw Gnoll|anim=5|at=.7|yaw=.6',x=.24,foot=.56,h=.15,to='B',dim=.7)
    s.fig('The Defias Traitor|anim=5|at=.3|yaw=.75|pitch=-.05|persp=.7',x=.66,foot=.74,h=.46,rim='gold',rk=2); s.fig('Stormwind Citizen|anim=5|at=.7|yaw=.8',x=.3,foot=.69,h=.28,rim='gold',rk=2); s.bits(25,'gold',1,3,1,k=.7); s.save(.3)
@card
def onemoremurloc():
    s=Sc('onemoremurloc','longshore' if os.path.exists(FIN+'longshore-t.png') else 'western-strand',gain=.45,tint=('blue',.5),sat=.8); s.light(.5,.12,.3,'moon',.7)
    for i,(x,f,h) in enumerate(((.08,.44,.16),(.27,.41,.14),(.47,.4,.13),(.67,.41,.14),(.9,.44,.16),(.16,.53,.21),(.84,.53,.21),(.37,.5,.18),(.63,.5,.18))): s.fig('Murloc|anim=26|at=%.2f|yaw=%.2f'%(i*.11,(.5-x)*1.2),x=x,foot=f,h=h,to='B',dim=.4,rim='cyan',rk=2.4); s.light(x-.012,f-h*.72,.005,'gold',1.6); s.light(x+.014,f-h*.72,.005,'gold',1.6)
    s.fig('Murloc|anim=17|at=.4|yaw=.5|persp=.8',x=.2,foot=.74,h=.33,rim='cyan',rk=2.4); s.fig('Murloc|anim=17|at=.6|yaw=-.4|persp=.8',x=.82,foot=.75,h=.33,rim='cyan',rk=2.4); s.fig('Farmer Saldean|anim=26|yaw=3.1',x=.5,foot=.76,h=.33,rim='fire',rk=3,dim=.5); s.light(.5,.64,.14,'fire',.45); s.save(.5)
@card
def somethingbehindyou():
    s=Sc('somethingbehindyou','un-goro-crater',blur=1.5,gain=.9); s.light(.55,.2,.5,'gold',.7); s.fig('Tyrant Devilsaur|anim=0|yaw=.45|pitch=-.2|persp=.7',x=.62,y=.0,w=1.5,to='B',dim=.62,rim='gold',rk=2.2,size=1100,shadow=0); s.fog(.55,.08,'green',.4); s.fig('Hemet Nesingwary|anim=0|yaw=.2',x=.36,foot=.74,h=.25,rim='gold',rk=2.4); s.bits(20,'gold',1,3,1,k=.6); s.save(.45)
@card
def thelongwalkback():
    s=Sc('thelongwalkback','the-barrens',gain=1.0,sat=.06,tint=('moon',.3)); s.light(.55,.3,.18,'white',1.0); rays(s,.55,.3,'moon',16,.6,.9); s.fog(.42,.07,'moon',.8); ghost(s,'Spirit Healer|yaw=.1',.55,.44,.17,'moon',.8); ghost(s,'Wandering Spirit|anim=4|at=.3|yaw=2.8',.42,.72,.34,'cyan',.85); s.fog(.62,.05,'moon',.6); s.bits(40,'white',1,3,.6,k=.7); s.save(.55)
@card
def thelastmoknathal():
    s=Sc('thelastmoknathal','dustwallow-marsh',gain=1.15,tint=('fire',.15)); s.light(.5,.26,.5,'fire',.8); s.light(.5,.26,.12,'gold',1.0); s.fig('Rexxar|anim=4|at=.3|yaw=2.9|pitch=-.05',x=.42,foot=.72,h=.4,dim=.5,rim='gold',rk=3); s.fig('Misha|anim=4|at=.4|yaw=2.8',x=.75,foot=.73,h=.21,dim=.5,rim='gold',rk=3); s.fig('Elder Mottled Boar|anim=4|yaw=2.7',x=.15,foot=.73,h=.14,dim=.5,rim='gold',rk=3); s.bits(40,'gold',1,3,1); s.save(.45)
@card
def thefathersoath():
    s=Sc('thefathersoath','hearthglen',blur=2,gain=.8,tint=('gold',.15)); s.light(.5,.2,.5,'gold',1.1); rays(s,.5,.14,'gold',10,.7,1.3); s.fig('Tirion Fordring|anim=54|at=.5|yaw=.2|pitch=-.12|persp=.7',x=.5,foot=.72,h=.6,rim='gold',rk=2.2,size=1000)
    for x,y in ((.12,.8),(.88,.81)): s.fig('Scarlet Warrior|anim=26|yaw=%.1f'%(2.4 if x<.5 else 3.9),x=x,foot=y,h=.42,rim='red',rk=2.6,dim=.4)
    s.bits(70,'gold',1,4,1.5); s.save(.45)
# ------------------------------------------------------------------ places, prints and panoramas
for n,b,g in (('bootybay','booty',1.12),('everlook','everlook',1),('menethilharbor','menethil',1),('darkshire','darkshire',1.35),('auberdine','auberdine',1.3),('lakeshire','lakeshire',1.12),('thelsamar','thelsamar',1.05),('sentinelhill','sentinel',1.05),('tarrenmill','tarren',1.25),('hammerfall','hammerfall',1.1),('kargath','kargath',1.05),('stonard','stonard',1),('gromgolbasecamp','gromgol',1),('astranaar','astranaar',1.2),('splintertreepost','splinter',1.25),('sunrockretreat','sunrock',1.2),('stonetalonpeak','stpeak',1.2),('campmojache','mojache',1.05),('feathermoonstronghold','feathermoon',1.25),('bloodhoofvillage','bloodhoof',1),('razorhill','razorhill',1),('brill','brill',1.4),('dolanaar','dolanaar',1.2),('northshireabbey','abbey',1.05),('cenarionhold','cenarion',1)): pic(n,'@'+b,g)
WHO=dict(gold=('Stormwind Citizen|anim=0|yaw=2.4','Osborne the Night Man|yaw=2.6',.49,.6,.13),sw=('Stormwind City Guard|yaw=.3','Night Watch Guard|yaw=2.9',.53,.66,.11),og=('Orgrimmar Grunt|yaw=.4','Orgrimmar Grunt|yaw=2.8',.56,.72,.1),tb=None,dn=('Darnassus Sentinel|yaw=.4','Darnassus Sentinel|yaw=2.7',.63,.69,.13),xr=('Barrens Kodo|yaw=.8','Savannah Huntress|yaw=.9',.4,.62,.14))
def dayn(n,k):
    q=WHO[k]
    def d():
        s=Sc(n+'byday','@v_gday' if k=='gold' else '@%sday'%k,gain=1.05 if k not in('xr','tb','sw') else .92)
        if q: s.fig(q[0],x=q[2],foot=q[3],h=q[4],dim=.9,rim='gold',rk=2.5)
        s.save(.2)
    def m():
        s=Sc(n+'bynight','@v_gnight' if k=='gold' else '@%snight'%k,gain=1.0 if k=='gold' else 1.25)
        if q: s.fig(q[1],x=q[2],foot=q[3],h=q[4],dim=.32,rim='gold',rk=2.5)
        g=s.B.mean(-1,keepdims=True); warm=np.clip((s.B[...,:1]-s.B[...,2:]*1.05)*3.2,0,1)
        if k=='gold': warm=warm*np.clip(1.25-np.hypot((s.X/s.W-.62)/.36,(s.Y/s.H-.36)/.3),0,1)[...,None]
        mono=g*np.array((.42,.62,1.25),np.float32)*.95; s.B=s.B*warm+mono*(1-warm); mx=.17 if k!='dn' else .86; s.light(mx,.1,.055,'white',1.4,p=8); s.light(mx,.1,.2,'moon',.45); s.save(.4)
    C[n+'byday']=d; C[n+'bynight']=m
for n,k in (('goldshire','gold'),('stormwind','sw'),('orgrimmar','og'),('thunderbluff','tb'),('darnassus','dn'),('thecrossroads','xr')): dayn(n,k)
PAN={'thebaybruiser':('pano0','Booty Bay Bruiser|anim=26|yaw=.5|pitch=-.05',.32,1.12,.82,False),'theharboratdusk':('pano1',),'thebloodsailbuccaneer':('pano2','Bloodsail Swashbuckler|anim=26|yaw=.5|pitch=-.05',.68,1.14,.84,True),
 'thegatewatch':('sw0','Stormwind City Guard|anim=26|yaw=.5|pitch=-.05',.34,1.14,.86,False),'thebridgeofheroes':('sw1',),'theroyalguard':('sw2','Stormwind Royal Guard|anim=26|yaw=.5|pitch=-.05',.66,1.14,.86,True),
 'thegategrunt':('og0','Orgrimmar Grunt|anim=26|yaw=.5|pitch=-.05',.34,1.14,.86,False),'thegatesofdurotar':('og1',),'thewolfrider':('og2','Warsong Outrider|anim=26|yaw=.6|pitch=-.05',.62,1.02,.72,True)}
def panf(n,v):
    def f():
        s=Sc(n,'@'+v[0],gain=1.4 if v[0][0]=='p' else 1.05)
        if len(v)>1: s.fig(v[1],x=v[2],foot=v[3],h=v[4],rim='gold',rk=2,flip=v[5],size=1100)
        if n=='thewolfrider': s.fig('Black War Wolf|yaw=.6|pitch=-.03',x=.2,foot=.71,w=.62,rim='gold',rk=2)
        s.save(0)
    C[n]=f
for n,v in PAN.items(): panf(n,v)
# ------------------------------------------------------------------ companions: small animals in a big world
def comp(n,q,bg,foot=.7,w=.5,x=.5,rim='gold',lc=None,blur=2,gain=1.05,fx=None,n_=22,rk=2,sat=1.06,tint=None,after=None,before=None,vig=.35,h=None,**k):
    def f():
        s=Sc(n,bg,blur=blur,gain=gain,tint=tint); s.light(.5,.3,.42,lc or rim,.55)
        if before: before(s)
        s.fig(q,x=x,foot=foot,w=None if h else w,h=h,rim=rim,rk=rk,sat=sat,**k)
        if after: after(s)
        s.bits(n_,fx or rim,1,3,1,k=.8); s.save(vig)
    C[n]=f
def cold(s): s.light(.22,.5,.1,'cyan',.8,'L'); s.bits(40,'cyan',1,4,1.5,y0=.35,y1=.65)
comp('azurewhelpling','Azure Whelpling|yaw=.65|pitch=-.12','winterspring',w=.56,x=.55,rim='cyan',after=cold)
comp('darkwhelpling','Dark Whelpling|yaw=.65|pitch=-.12','wyrmbog',w=.56,rim='fire',lc='gold',fx='fire',n_=40)
comp('hyacinthmacaw','Hyacinth Macaw|yaw=.6|pitch=-.05','the-savage-coast',w=.46,sat=1.15,foot=.66)
comp('cockatiel','Cockatiel|yaw=.6|pitch=-.05','stranglethorn-vale',w=.44,foot=.66)
comp('greathornedowl','Great Horned Owl|yaw=.35|pitch=-.05','darnassus',w=.44,rim='moon',lc='moon',gain=.8,fx='cyan',foot=.66)
comp('snowshoerabbit','Snowshoe Rabbit|yaw=.7','amberstill-ranch',w=.42,rim='gold',fx='white',foot=.71)
comp('worgpup','Worg Pup|yaw=.6','silverpine-forest',w=.5,rim='moon',lc='moon',foot=.71)
comp('smolderwebhatchling','Smolderweb Hatchling|yaw=.5|pitch=.12','burning-steppes',w=.66,rim='fire',fx='fire',foot=.69)
comp('disgustingoozeling','Disgusting Oozeling|yaw=.3','the-sludge-fen',w=.48,rim='green',lc='green',fx='green',n_=40,rk=2.6,gain=.8)
comp('lilsmoky',"Lil' Smoky|yaw=.5",'gnomeregan',w=.42,rim='gold',lc='fire',fx='fire',foot=.69,n_=40)
comp('anconachicken','Ancona Chicken|yaw=.6','thousand-needles',w=.42,foot=.7)
comp('treefrog','Tree Frog|yaw=.6|pitch=.06','swamp-of-sorrows',w=.46,rim='green',lc='gold',foot=.69)
comp('siamese','Siamese|yaw=.8','the-temple-gardens',w=.46,rim='moon',lc='pink',foot=.7)
comp('cornishrex','Cornish Rex|yaw=-.7','elwynn-forest',w=.46,foot=.7)
comp('undercitycockroach','Undercity Cockroach|yaw=.6|pitch=.34','undercity',w=.86,rim='green',lc='green',foot=.77,gain=1.2)
comp('blackkingsnake','Black Kingsnake|yaw=.5|pitch=.05','durotar',w=.78,foot=.7)
comp('minidiablo','Mini Diablo|yaw=.4|pitch=-.12','blackrock-mountain',w=.5,rim='fire',lc='fire',fx='fire',n_=60,gain=.8)
comp('pandacub','Panda Cub|yaw=.4','shadowglen',w=.48,rim='gold',foot=.7)
comp('zergling','Zergling|yaw=.5|pitch=-.05','badlands',w=.54,rim='violet',lc='violet',fx='violet',foot=.7)
def bub(s): 
    for x,y,r in ((.18,.3,.035),(.82,.24,.045),(.86,.48,.028),(.14,.52,.03)): ring(s,x,y,r,'cyan',.09,.7)
comp('murky','Murky|anim=26|yaw=.35|pitch=-.05','westfall',w=.56,rim='cyan',lc='gold',fx='gold',after=bub,foot=.71)
# ------------------------------------------------------------------ common folk: from the waist up, heads out of the window
def folk(n,q,bg,w=1.0,y=.02,x=.5,rim='gold',blur=2.5,gain=1.0,tint=None,fl=False,lk=.45,lc=None,before=None,vig=.3,**k):
    def f():
        s=Sc(n,bg,blur=blur,gain=gain,tint=tint); s.light(.5,.16,.42,lc or rim,lk)
        if before: before(s)
        s.fig(q,x=x,y=y,w=w,rim=rim,size=1100,flip=fl,**k); s.save(vig)
    C[n]=f
folk('youngwolf','Young Wolf|anim=17|at=.4|yaw=.5|pitch=-.05|persp=.7','shadowthread-cave' if 0 else 'elwynn-forest',w=1.0,y=.08)
folk('harvestwatcher','Harvest Watcher|anim=26|yaw=.4|pitch=-.12|persp=.8','westfall',w=1.0,y=.0)
folk('stormwindcityguard','Stormwind City Guard|anim=26|yaw=.4|pitch=-.05|persp=.6','stormwind-city',w=1.0,y=.02,rim='gold',gain=.85)
folk('ironforgeguard','Ironforge Guard|anim=26|yaw=.4|pitch=-.05|persp=.6','ironforge',w=1.0,y=.03,rim='fire')
folk('undercityguardian','Undercity Guardian|anim=26|yaw=.35|pitch=-.15|persp=.8','undercity',w=1.05,y=.02,rim='green',gain=1.1)
folk('bluffwatcher','Bluffwatcher|anim=26|yaw=.4|pitch=-.1|persp=.7','thunder-bluff',w=1.0,y=.02)
folk('darnassussentinel','Darnassus Sentinel|anim=26|yaw=.4|pitch=-.05|persp=.6','darnassus',w=.95,y=.02,rim='moon',lc='violet')
folk('razormanequilboar','Razormane Quilboar|anim=26|yaw=.4|pitch=-.05|persp=.6','razormane-grounds',w=.98,y=.04,rim='fire')
folk('splinterfistogre','Splinter Fist Ogre|anim=17|at=.4|yaw=.35|pitch=-.12|persp=.8','duskwood',w=1.05,y=.01,rim='moon',lc='moon')
folk('bloodscalpwarrior','Bloodscalp Warrior|anim=26|yaw=.4|pitch=-.05|persp=.7','ruins-of-jubuwal',w=1.0,y=.02,rim='gold')
folk('wastewanderbandit','Wastewander Bandit|anim=26|yaw=.4|pitch=-.03|persp=.7','tanaris',w=1.0,y=.02)
folk('scarletwarrior','Scarlet Warrior|anim=26|yaw=.4|pitch=-.05|persp=.7','tyr-s-hand',w=1.0,y=.02,rim='red',lc='gold')
folk('darkirondwarf','Dark Iron Dwarf|anim=26|yaw=.4|pitch=-.03|persp=.7','thandol-span',w=1.0,y=.05,rim='fire')
folk('dragonmawgrunt','Dragonmaw Grunt|anim=26|yaw=.4|pitch=-.08|persp=.7','dragonmaw-gates',w=1.02,y=.02,rim='fire')
folk('syndicaterogue','Syndicate Rogue|anim=26|yaw=.4|pitch=-.03|persp=.7','durnholde-keep',w=.98,y=.02,rim='gold')
folk('slitherbladenaga','Slitherblade Naga|anim=26|yaw=.4|pitch=-.1|persp=.7','ranazjar-isle',w=1.0,y=.02,rim='cyan')
folk('witchwingharpy','Witchwing Harpy|anim=17|at=.4|yaw=.35|pitch=-.1|persp=.7','the-dry-hills',w=1.05,y=.03)
folk('kolkarwrangler','Kolkar Wrangler|anim=26|yaw=.45|pitch=-.1|persp=.7','the-barrens',w=1.0,y=.02)
folk('felmusksatyr','Felmusk Satyr|anim=26|yaw=.4|pitch=-.05|persp=.7','fire-scar-shrine',w=1.0,y=.02,rim='violet',lc='green')
folk('icethistleyeti','Ice Thistle Yeti|anim=0|yaw=.35|pitch=-.05|persp=.6','ice-thistle-hills',w=1.05,y=.03,rim='moon')
folk('zhevrarunner','Zhevra Runner|yaw=.6|pitch=-.05|persp=.6','the-barrens',w=1.0,y=.05)
folk('savannahhuntress','Savannah Huntress|anim=17|at=.4|yaw=.5|pitch=-.03|persp=.7','the-barrens',w=1.05,y=.08,lk=.8,gain=.9)
folk('lepergnome','Leper Gnome|anim=26|yaw=.4|pitch=.04|persp=.8','gnomeregan',w=.95,y=.06,rim='green',lc='green')
folk('frostmanetroll','Frostmane Troll|anim=26|yaw=.4|pitch=-.05|persp=.7','coldridge-valley',w=1.0,y=.02,rim='moon')
folk('lazypeon','Lazy Peon|anim=0|yaw=.35|pitch=-.02|persp=.7','valley-of-trials',w=1.0,y=.03)
# ------------------------------------------------------------------ battlegrounds
pic('arathibasin','@arathi',1.0); pic('alteracvalley','@alterac',1.25)
def bgl(n,q,bg,al,**k):
    k.setdefault('w',1.05); H(n,q,bg,rim='blue' if al else 'red',lc='blue' if al else 'fire',fx='moon' if al else 'fire',rk=2.2,**k)
bgl('vanndarstormpike','Vanndar Stormpike|anim=26|yaw=.4|pitch=-.05|persp=.6','@alterac',1,w=1.08,y=.07,after=lambda s:s.bolt([(.95,-.02),(.82,.2),(.97,.42)],'blue',4),blur=2.5)
def wel(s): s.fig('Water Elemental|anim=26|yaw=-.3|pitch=-.05',x=.8,foot=.7,w=.62,rim='cyan',rk=1.8,to='B')
bgl('captainbalindastonehearth','Captain Balinda Stonehearth|anim=26|yaw=.35|pitch=-.03|persp=.5','stonehearth-outpost',1,x=.42,y=.05,w=.98,before=wel)
bgl('captaingalvangar','Captain Galvangar|anim=26|yaw=.4|pitch=-.05|persp=.6','@frostwolf',0,x=.52,y=.03,w=1.12)
bgl('korrakthebloodrager','Korrak the Bloodrager|anim=26|yaw=.4|pitch=-.1|persp=.8','alterac-mountains',0,y=.05,w=1.1)
bgl('silverwingsentinel','Silverwing Sentinel|anim=26|yaw=.45|pitch=-.05|persp=.6','silverwing-outpost',1,y=.06,w=.95)
bgl('warsongoutrider','Warsong Outrider|anim=26|yaw=.5|pitch=-.05|persp=.6','warsong-labor-camp',0,y=.06,w=1.1)
bgl('stormpikedefender','Stormpike Defender|anim=0|yaw=.4|pitch=-.05|persp=.6','icewing-bunker',1,x=.5,y=.05,w=1.12)
bgl('frostwolflegionnaire','Frostwolf Legionnaire|anim=26|yaw=.4|pitch=-.08|persp=.7','@frostwolf',0,y=.05,w=1.08)
bgl('stormpikeramridercommander','Stormpike Ram Rider Commander|yaw=.5|pitch=-.05|persp=.6','dun-baldar',1,y=.06,w=1.0)
bgl('frostwolfwolfridercommander','Frostwolf Wolf Rider Commander|yaw=.5|pitch=-.05|persp=.6','@frostwolf',0,y=.05,w=1.05)
def gry(s): s.fig('Riding Gryphon|yaw=.6|pitch=-.1',x=.8,y=.1,w=.8,to='B',dim=.55,rim='blue',blur=1)
def wbat(s): s.fig('Riding Bat|yaw=.6|pitch=-.1',x=.8,y=.08,w=.8,to='B',dim=.5,rim='red',blur=1)
bgl('wingcommanderslidore','Wing Commander Slidore|anim=0|yaw=.35|pitch=-.05|persp=.6','dun-baldar-pass',1,y=.06,w=1.12,x=.42,before=gry)
bgl('wingcommanderguse','Wing Commander Guse|anim=26|yaw=.35|pitch=-.05|persp=.7','@frostwolf',0,y=.07,w=1.0,x=.45,before=wbat)
# ------------------------------------------------------------------ the holidays' Mythics
def orph(s): s.fig('Human Orphan|yaw=.4',x=.16,foot=.78,h=.34,rim='gold',rk=2.2); s.fig('Orcish Orphan|yaw=-.4',x=.85,foot=.78,h=.33,rim='gold',rk=2.2); bub(s)
H('mythicchildrensweek','Orphan Matron Nightingale|yaw=.2|pitch=0|persp=.6','stormwind-city',w=.88,y=.06,rim='gold',lc='gold',after=orph,blur=4,lk=1.0)
def fires(s):
    for x in (.1,.9): s.ball(x,.62,.09); s.light(x,.6,.25,'fire',.7,'L')
H('mythicmidsummerfirefestival','Festival Flamekeeper|anim=54|at=.5|yaw=.25|pitch=-.05|persp=.7','thunder-bluff',w=.98,y=.06,rim='fire',lc='fire',fx='fire',n_=110,before=fires,gain=.55,lk=1.1)
H('mythichallowsend','Wickerman Guardian|anim=26|yaw=.35|pitch=-.18|persp=.9','tirisfal-glades',w=1.12,y=.04,rim='fire',lc='fire',fx='fire',n_=130,gain=.6,tint=('violet',.25),lk=.9)
# ------------------------------------------------------------------ the spell book: the effect, on a wide picture
W=lambda n,bg,**k: Sc(n,bg,660,470,**dict(dict(blur=3,gain=.6,yat=.4),**k))
def two(s,a,b,ax=.2,bx=.8,ah=.7,bh=.7,rim='gold',**k):
    s.fig(a,x=ax,foot=.98,h=ah,to='B',rim=rim,rk=2.4); s.fig(b,x=bx,foot=.98,h=bh,to='B',rim=rim,rk=2.4,flip=True)
WAR='Wu Shen|anim=17|at=.45|yaw=1.0'; PAL='Arthur the Faithful|anim=%d|at=.5|yaw=%s'; HUN='Einris Brightspear|anim=%d|at=.4|yaw=%s|hold=2:Reinforced Bow'; ROG='Osborne the Night Man|anim=%d|at=.5|yaw=%s'; PRI='Aelthalyste|anim=%d|at=.5|yaw=%s'; SHA='Kardris Dreamseeker|anim=%d|at=.5|yaw=%s'; MAG='Khelden Bremen|anim=%d|at=.5|yaw=%s'; LOC='Zevrost|anim=%d|at=.5|yaw=%s'; DRU='Sheldras Moontree|anim=%d|at=.5|yaw=%s'; OGR='Dreadmaul Ogre|anim=26|yaw=%s'; GNO='Riverpaw Gnoll|anim=26|yaw=%s'
@card
def battleshout():
    s=W('battleshout','redridge-mountains'); s.light(.5,.4,.4,'fire',.8)
    for r in (.16,.25,.34,.43): ring(s,.5,.4,r,'fire',.03,.55)
    for x,h in ((.12,.6),(.88,.6),(.27,.68),(.73,.68)): s.fig('Gryan Stoutmantle|anim=26|yaw=%.1f'%(.5 if x<.5 else -.5),x=x,foot=1.0,h=h,to='B',dim=.45,rim='fire',rk=2.4)
    s.fig('Ilsa Corbin|anim=55|at=.4|yaw=.15|pitch=-.08',x=.5,foot=1.08,h=.92,to='B',rim='fire',rk=2.2); s.bits(60,'fire',1,4,2); s.save(.45)
@card
def whirlwind():
    s=W('whirlwind','westfall',gain=.7); 
    for x,h in ((.08,.56),(.92,.56),(.24,.44),(.77,.44)): s.fig(GNO%('.9' if x<.5 else '-.9'),x=x,foot=.98 if h>.5 else .86,h=h,to='B',dim=.6,rim='white')
    s.fig('Wu Shen|anim=18|at=.4|yaw=.6',x=.5,foot=.95,h=.74,to='B',rim='fire',rk=2)
    a=np.arctan2((s.Y-.62*s.H)*2.6,s.X-.5*s.W); d=np.hypot(s.X-.5*s.W,(s.Y-.62*s.H)*2.6)
    for r,ph in ((210,0),(175,2),(240,4)): s.B+=(np.exp(-((d-r)/9)**2)*np.clip(np.cos((a-ph)*.5),0,1)**2*1.2)[...,None]*np.array((1,.95,.85),np.float32)
    s.bits(40,'white',1,3,5,slant=1.4,k=.7); s.save(.4)
@card
def mortalstrike():
    s=W('mortalstrike','burning-steppes',gain=.55); two(s,'Wu Shen|anim=17|at=.5|yaw=1.0',OGR%'.8',.24,.77,.8,.95,'fire')
    im=Image.new('L',(s.W,s.H)); d=ImageDraw.Draw(im); P=[(.44+.36*t,.1+.72*t+.10*math.sin(t*3.1)) for t in np.linspace(0,1,30)]
    for i,((a,b),(c_,e)) in enumerate(zip(P,P[1:])): d.line((a*s.W,b*s.H,c_*s.W,e*s.H),fill=255,width=int(2+16*math.sin(i/29*math.pi)))
    v=f32(im.filter(ImageFilter.GaussianBlur(1)))[...,None]; g=f32(im.filter(ImageFilter.GaussianBlur(14)))[...,None]; s.L+=v*np.array((1.2,.85,.8),np.float32)+g*np.array((1.6,.12,.08),np.float32); s.bits(50,'red',1,4,4,slant=.8); s.save(.45)
@card
def shieldwall():
    s=W('shieldwall','stonewatch-keep',gain=.6); s.light(.5,.4,.4,'gold',.6)
    for x,h in ((.1,.7),(.9,.7),(.3,.8),(.7,.8)): s.fig('Stormwind City Guard|anim=26|yaw=.1',x=x,foot=1.06,h=h,to='B',dim=.6,rim='gold',rk=2)
    s.fig('Highlord Bolvar Fordragon|anim=26|yaw=.05',x=.5,foot=1.12,h=.98,to='B',rim='gold',rk=2); dome(s,.5,.62,.34,'gold',.8); s.bits(60,'gold',1,3,5,slant=1.2,y1=.5); s.save(.45)
@card
def recklessness():
    s=W('recklessness','blackrock-mountain',gain=.5,tint=('red',.4)); s.light(.45,.4,.45,'red',1.0); rays(s,.45,.45,'red',14,.7)
    for x in (.8,.93): s.fig(OGR%'-.8',x=x,foot=1.0,h=.72,to='B',dim=.35,rim='red')
    s.fig('Grezz Ragefist|anim=18|at=.4|yaw=.8|pitch=-.1|persp=.9',x=.42,foot=1.1,h=1.0,to='B',rim='red',rk=2.6,size=1000); s.bits(110,'red',1,4,6,slant=-1.2); s.save(.5)
@card
def holywrath():
    s=W('holywrath','western-plaguelands',gain=.55); pillar(s,.5,'gold',.09,1.1)
    for x,q in ((.12,'Skeletal Warrior'),(.88,'Skeletal Warrior'),(.27,'Ghoul'),(.74,'Ghoul')): s.fig(q+'|anim=26|yaw=%.1f'%(.8 if x<.5 else -.8),x=x,foot=1.0,h=.55,to='B',dim=.55,rim='gold',rk=3)
    s.fig(PAL%(54,'.1'),x=.5,foot=.95,h=.68,to='B',rim='gold',rk=2.4); 
    for r in (.2,.33): ring(s,.5,.9,r,'gold',.04,.9,3)
    s.bits(80,'gold',1,4,4); s.save(.4)
@card
def exorcism():
    s=W('exorcism','raven-hill-cemetery',gain=.6); s.light(.72,.5,.3,'gold',.9); two(s,PAL%(53,'1.0'),'Wailing Banshee|anim=26|yaw=.6',.17,.75,.72,.78,'gold'); s.bolt([(.3,.5),(.5,.42),(.72,.5)],'gold',7,.08); rays(s,.72,.5,'gold',12,.7,.4); s.bits(60,'gold',1,4,3); s.save(.45)
@card
def layonhands():
    s=W('layonhands','light-s-hope-chapel',gain=.65); pillar(s,.52,'gold',.14,1.0); s.light(.52,.5,.3,'gold',.8); s.fig('Stormwind City Guard|anim=68|at=.5|yaw=.6',x=.6,foot=.95,h=.42,to='B',rim='gold',rk=2.4,dim=.85); s.fig('Arthur the Faithful|anim=54|at=.4|yaw=1.0',x=.36,foot=.95,h=.76,to='B',rim='gold',rk=2.4); s.light(.52,.55,.09,'white',1.1,'L'); s.bits(70,'gold',1,4,4); s.save(.4)
@card
def divineintervention():
    s=W('divineintervention','eastern-plaguelands',gain=.5); pillar(s,.5,'gold',.2,1.0); rays(s,.5,.05,'gold',12,.6,1.0); s.fig('Tirion Fordring|anim=0|yaw=.2|pitch=-.05',x=.5,foot=.92,h=.74,to='B',dim=.8,rim='gold',rk=3); dome(s,.5,.52,.3,'gold',.9)
    for x in (.1,.9): s.fig('Ghoul|anim=17|at=.4|yaw=%.1f'%(.9 if x<.5 else -.9),x=x,foot=1.0,h=.5,to='B',dim=.4,rim='gold',rk=3)
    s.bits(60,'gold',1,4,3); s.save(.45)
def arrow(s,x0,y0,x1,y1,c='gold',w=4,k=1.0,head=True):
    im=Image.new('L',(s.W,s.H)); d=ImageDraw.Draw(im); d.line((x0*s.W,y0*s.H,x1*s.W,y1*s.H),fill=255,width=w); v=f32(im.filter(ImageFilter.GaussianBlur(1)))[...,None]; g=f32(im.filter(ImageFilter.GaussianBlur(8)))[...,None]; fade=np.clip(((s.X/s.W-x0)/(x1-x0+1e-6)),0,1)[...,None]; s.L+=(v*np.array((1,.95,.85),np.float32)+g*2*np.array(col[c],np.float32))*fade*k
    if head: s.light(x1,y1,.02,'white',1.2,'L'); s.light(x1,y1,.06,c,.8,'L')
@card
def multishot():
    s=W('multishot','silverpine-forest',gain=.65); s.light(.25,.45,.3,'gold',.6)
    for x,f,h in ((.68,.72,.38),(.83,.86,.48),(.94,1.0,.62)): s.fig(GNO%'-1.0',x=x,foot=f,h=h,to='B',dim=.75,rim='gold')
    s.fig(HUN%(46,'.95'),x=.22,foot=1.02,h=.84,to='B',flip=True,rim='gold',rk=2.2)
    for x,y in ((.66,.5),(.8,.58),(.9,.66)): arrow(s,.3,.45,x,y)
    s.save(.45)
@card
def freezingtrap():
    s=W('freezingtrap','winterspring',gain=.7); s.light(.5,.6,.35,'cyan',.7); s.fig('Riverpaw Gnoll|anim=17|at=.4|yaw=.4',x=.5,foot=.92,h=.68,to='B',rim='cyan',rk=2.6,sat=.5); s.light(.5,.6,.2,'cyan',.35)
    shards(s,[(.3,.96,.42,.05,-.12),(.38,.98,.56,.055,-.06),(.62,.98,.58,.055,.07),(.71,.96,.4,.05,.15),(.22,.97,.25,.04,-.2),(.79,.97,.24,.04,.22),(.46,1.0,.26,.05,-.03),(.55,1.0,.24,.05,.04)]); ring(s,.5,.93,.33,'cyan',.04,1,3.4); s.bits(60,'cyan',1,4,1); s.save(.4)
@card
def tamebeast():
    s=W('tamebeast','stranglethorn-vale',gain=.8); s.light(.5,.5,.35,'green',.7); two(s,'Thotar|anim=54|at=.5|yaw=1.0','Ashenvale Bear|anim=0|yaw=.8',.22,.72,.78,.66,'green'); swirl(s,.5,.5,.2,'green',.7,2,.4,30)
    s.bits(60,'green',1,4,1.5); s.save(.4)
@card
def aimedshot():
    s=W('aimedshot','ashenvale',gain=.6); s.light(.28,.42,.3,'gold',.9); s.fig(HUN%(46,'.8')+'|pitch=-.05|persp=.8',x=.3,foot=1.35,h=1.28,to='B',flip=True,rim='gold',rk=2.2,size=1000); s.fig('Bloodscalp Warrior|anim=26|yaw=-1.0',x=.9,foot=.8,h=.34,to='B',dim=.55,rim='gold'); ring(s,.9,.6,.07,'red',.05,.9); ring(s,.9,.6,.035,'red',.08,.9); arrow(s,.42,.38,.87,.59,'gold',5,1.2); s.save(.5)
@card
def feigndeath():
    s=W('feigndeath','westfall',gain=.75); s.light(.5,.3,.4,'gold',.5); s.fig(OGR%'.5',x=.24,foot=.86,h=.78,to='B',dim=.7); s.fig('Splinter Fist Ogre|anim=0|yaw=-.4',x=.76,foot=.86,h=.78,to='B',dim=.7); s.fig('Thotar|anim=6|at=0|yaw=1.4|pitch=.25',x=.5,foot=.97,w=.52,to='B',rim='gold',rk=2); s.light(.5,.2,.05,'white',.0); s.save(.4)
@card
def eviscerate():
    s=W('eviscerate','undercity',gain=.8); two(s,ROG%(17,'1.0'),'Scarlet Warrior|anim=26|yaw=.8',.28,.72,.82,.84,'violet')
    for dx,sl in ((0,0),(.05,.03),(.1,.06),(-.05,-.03),(.15,.09)): arrow(s,.42+dx,.2+sl,.62+dx,.78+sl,'red',4,.9,False)
    s.light(.64,.5,.12,'red',.8,'L'); s.bits(40,'red',1,4,3); s.save(.5)
@card
def sap():
    s=W('sap','moonbrook',gain=.55,tint=('blue',.2)); s.light(.6,.3,.25,'gold',.7); s.fig('Stormwind City Guard|anim=26|yaw=.1',x=.62,foot=1.0,h=.8,to='B',rim='gold',rk=2,rot=-9); s.fig(ROG%(17,'1.1'),x=.3,foot=1.0,h=.74,to='B',dim=.65,rim='violet',rk=2.4)
    a=np.linspace(0,6.28,8)[:-1]
    for t in a: s.light(.60+math.cos(t)*.1,.16+math.sin(t)*.05,.012,'gold',1.8,'L'); s.light(.60+math.cos(t)*.1,.16+math.sin(t)*.05,.03,'gold',.7,'L')
    ring(s,.6,.16,.1,'gold',.05,.5,2); s.save(.5)
@card
def ambush():
    s=W('ambush','duskwood',gain=.45,tint=('violet',.25)); s.light(.66,.4,.2,'fire',.5); s.fig(ROG%(17,'.5')+'|persp=.9',x=.36,foot=1.12,h=1.0,to='B',dim=.5,rim='violet',rk=3.4,size=1000); s.fig('Night Watch Guard|anim=0|yaw=.5',x=.68,foot=1.0,h=.76,to='B',rim='fire',rk=2.4); eyes(s,((.355,.27),),'red',.006,1.6,.014); s.fog(.95,.12,'violet',.8); arrow(s,.42,.3,.62,.5,'violet',4,.8,False); s.save(.55)
@card
def sprint():
    s=W('sprint','elwynn-forest',gain=.8,blur=1)
    b=s.B.copy(); s.B=sum(np.roll(b,i*7,1) for i in range(12))/12
    for i,k in ((3,.2),(2,.3),(1,.45)): ghost(s,'Osborne the Night Man|anim=5|at=%.1f|yaw=1.3'%(.3+i*.12),.58-i*.13,.95,.76,'violet',k)
    s.fig(ROG%(5,'1.3').replace('at=.5','at=.3') if 0 else 'Osborne the Night Man|anim=5|at=.3|yaw=1.3',x=.62,foot=.95,h=.78,to='B',rim='gold',rk=2.2); s.bits(60,'gold',1,3,16,slant=1.55,k=.7); s.save(.4)
@card
def powerwordshield():
    s=W('powerwordshield','stratholme',gain=.6); two(s,PRI%(54,'1.0'),'Stormwind City Guard|anim=26|yaw=.3',.2,.62,.68,.72,'gold'); s.B=s.B; dome(s,.62,.6,.3,'gold',1.0); s.light(.62,.55,.25,'gold',.3); s.bits(40,'fire',1,4,6,slant=-1.3,k=.7); s.save(.45)
@card
def shadowwordpain():
    s=W('shadowwordpain','raven-hill-cemetery',gain=.45,tint=('violet',.4)); two(s,PRI%(53,'1.0'),'Defias Bandit|anim=26|yaw=.5',.2,.74,.74,.76,'violet'); s.light(.74,.5,.2,'violet',.8); s.bolt([(.3,.48),(.5,.6),(.72,.5)],'violet',5,.2)
    for r in (.13,.18): swirl(s,.74,.55,r,'violet',.9,2,.3,16)
    s.bits(50,'violet',1,4,2); s.save(.5)
@card
def psychicscream():
    s=W('psychicscream','scourgehold',gain=.5,tint=('violet',.35)); s.light(.5,.45,.35,'violet',1.0)
    for r in (.17,.26,.36,.47): ring(s,.5,.42,r,'violet',.035,.6)
    s.fig('Aelthalyste|anim=54|at=.5|yaw=.1',x=.5,foot=.98,h=.76,to='B',rim='violet',rk=2.8)
    for x,yw in ((.1,-1.5),(.24,-1.4),(.78,1.4),(.92,1.5)): s.fig('Scarlet Warrior|anim=5|at=.4|yaw=%.1f'%yw,x=x,foot=1.0,h=.5,to='B',dim=.6,rim='violet',rk=2.6)
    s.save(.45)
@card
def resurrection():
    s=W('resurrection','the-cemetary',gain=.55); pillar(s,.62,'gold',.13,1.0); s.light(.62,.7,.25,'gold',.7); s.fig('Brother Joshua|anim=54|at=.5|yaw=1.0',x=.22,foot=1.0,h=.8,to='B',rim='gold',rk=2.4); ghost(s,'Stormwind City Guard|anim=0|yaw=.2',.62,.72,.56,'gold',.8); ring(s,.62,.9,.2,'gold',.05,1,3.4); s.bits(70,'gold',1,4,5); s.save(.45)
@card
def mindcontrol():
    s=W('mindcontrol','blackrock-mountain',gain=.45,tint=('violet',.3)); two(s,PRI%(53,'1.0'),OGR%'.35',.18,.72,.68,1.0,'violet'); s.light(.72,.26,.13,'violet',1.2); 
    for r in (.07,.11): ring(s,.72,.24,r,'violet',.07,1.0)
    for i in range(3): s.bolt([(.28,.42),(.5,.2+.08*i),(.7,.24)],'violet',3,.12,k=.8)
    s.bits(50,'violet',1,4,1.5); s.save(.5)
@card
def earthshock():
    s=W('earthshock','durotar',gain=.65); two(s,SHA%(53,'1.0'),'Dark Iron Dwarf|anim=54|at=.4|yaw=.7',.22,.74,.8,.62,'green'); s.light(.72,.6,.2,'green',.7); s.bolt([(.33,.5),(.52,.62),(.72,.6)],'green',6,.16)
    im=Image.new('RGBA',(s.W*2,s.H*2)); d=ImageDraw.Draw(im)
    for _ in range(26):
        a=s.rng.uniform(0,6.28); r=s.rng.uniform(.1,.3); x,y=(.72+math.cos(a)*r)*s.W*2,(.66+math.sin(a)*r*.9)*s.H*2; z=s.rng.uniform(8,30); P=[(x+math.cos(t)*z*s.rng.uniform(.6,1),y+math.sin(t)*z*s.rng.uniform(.6,1)) for t in np.linspace(0,6.28,7)[:-1]]; d.polygon(P,fill=(116,86,58,255)); d.line(P[:4],fill=(196,160,110,255),width=4)
    a=f32(im.resize((s.W,s.H),Image.LANCZOS)); s.B=s.B*(1-a[...,3:])+a[...,:3]*a[...,3:]; s.save(.45)
@card
def ghostwolf():
    s=W('ghostwolf','mulgore',gain=.55,tint=('blue',.45),blur=2); s.light(.8,.18,.08,'white',1.0,p=6); s.light(.8,.18,.25,'moon',.5); ghost(s,'Young Wolf|anim=5|at=.3|yaw=.95|persp=.6',.47,.92,.62,'cyan',.82); ghost(s,'Young Wolf|anim=5|at=.6|yaw=.95',.12,.82,.3,'cyan',.4); s.fog(.95,.1,'moon',.6); s.bits(50,'cyan',1,3,8,slant=1.5); s.save(.45)
@card
def windfurytotem():
    s=W('windfurytotem','thunder-bluff',gain=.7); s.light(.5,.5,.3,'cyan',.6); s.fig('Windfury Totem|yaw=.3',x=.5,foot=.97,h=.72,to='B',rim='cyan',rk=2.2)
    for x in (.17,.84): s.fig('Ormok|anim=17|at=.4|yaw=%.1f'%(.9 if x<.5 else -.9) if 0 else 'Grezz Ragefist|anim=17|at=.4|yaw=%.1f'%(.8 if x<.5 else -.8),x=x,foot=1.03,h=.76,to='B',dim=.75,rim='cyan')
    for r,k in ((.17,1),(.25,.8),(.34,.6)): swirl(s,.5,.45,r,'cyan',k*.8,2,.18,26)
    s.bits(50,'cyan',1,3,8,slant=1.4); s.save(.4)
@card
def reincarnation():
    s=W('reincarnation','thousand-needles',gain=.6,tint=('gold',.2)); s.light(.5,.45,.4,'gold',1.0); rays(s,.5,.42,'gold',12,.6)
    im=Image.new('L',(s.W,s.H)); d=ImageDraw.Draw(im); d.ellipse((.5*s.W-52,.07*s.H,.5*s.W+52,.35*s.H),outline=255,width=20); d.rectangle((.5*s.W-11,.34*s.H,.5*s.W+11,.8*s.H),fill=255); d.rectangle((.5*s.W-95,.4*s.H,.5*s.W+95,.4*s.H+22),fill=255); s.B+=f32(im.filter(ImageFilter.GaussianBlur(2)))[...,None]*np.array((.9,.65,.25),np.float32)+f32(im.filter(ImageFilter.GaussianBlur(16)))[...,None]*np.array((1.1,.7,.2),np.float32)
    s.fig(SHA%(54,'.15'),x=.5,foot=1.04,h=.8,to='B',rim='gold',rk=2.8,dim=.8); s.bits(70,'gold',1,4,5); s.save(.45)
@card
def frostnova():
    s=W('frostnova','dun-morogh',gain=.7); s.light(.5,.75,.4,'cyan',.8)
    for x in (.1,.9): s.fig(GNO%('.8' if x<.5 else '-.8'),x=x,foot=.96,h=.56,to='B',rim='cyan',rk=3,sat=.4)
    P=[(.5+math.cos(a)*r,.93+math.sin(a)*r*.12,.16+.14*r,.025,math.cos(a)*.6) for r in (.24,.36) for a in np.linspace(.2,6.1,11)]; back=[p for p in P if p[1]<.93]; fr=[p for p in P if p[1]>=.93]; shards(s,back); s.fig('Jennea Cannon|anim=54|at=.5|yaw=.15',x=.5,foot=.95,h=.72,to='B',rim='cyan',rk=2.4); shards(s,fr)
    for r in (.2,.32,.45): ring(s,.5,.92,r,'cyan',.03,.9,3.6)
    s.bits(70,'white',1,4,2,k=.8); s.save(.4)
@card
def blink():
    s=W('blink','dalaran' if os.path.exists(FIN+'dalaran-t.png') else 'stormwind-city',gain=.6,tint=('violet',.3)); ghost(s,'Jennea Cannon|anim=5|at=.4|yaw=1.2',.2,.96,.7,'violet',.45); s.fig('Jennea Cannon|anim=5|at=.4|yaw=1.2',x=.76,foot=.96,h=.76,to='B',rim='violet',rk=2.6)
    for x,r in ((.2,.12),(.76,.17)): swirl(s,x,.6,r,'violet',.9,3,.35,14); s.light(x,.6,.2,'violet',.5)
    for y in (.45,.55,.65,.75): arrow(s,.24,y,.7,y,'violet',2,.7,False)
    s.bits(60,'violet',1,4,3,slant=1.4); s.save(.4)
@card
def blizzard():
    s=W('blizzard','winterspring',gain=.55,tint=('blue',.35)); s.light(.5,.1,.6,'cyan',.4)
    for x,h in ((.2,.5),(.42,.44),(.65,.46),(.86,.52)): s.fig(GNO%'.4',x=x,foot=.98,h=h,to='B',dim=.55,rim='cyan',rk=2.6,sat=.4)
    im=Image.new('RGBA',(s.W*2,s.H*2)); d=ImageDraw.Draw(im)
    for _ in range(34):
        x,y,z=s.rng.uniform(-.1,1.1)*s.W*2,s.rng.uniform(-.1,.85)*s.H*2,s.rng.uniform(26,84); d.polygon([(x,y),(x+z*.42,y+z),(x+z*.14,y+z*.1)],fill=(210,240,255,225)); d.polygon([(x,y),(x+z*.42,y+z),(x-z*.04,y+z*.2)],fill=(110,165,215,225))
    a=f32(im.resize((s.W,s.H),Image.LANCZOS)); s.B=s.B*(1-a[...,3:])+a[...,:3]*a[...,3:]; s.bits(150,'white',1,3,8,slant=-.45,k=.8); s.save(.4)
@card
def deathcoil():
    s=W('deathcoil','the-bulwark',gain=.45,tint=('green',.25)); two(s,LOC%(53,'1.0'),'Scarlet Warrior|anim=26|yaw=.7',.2,.78,.78,.78,'green'); s.light(.52,.45,.13,'green',1.2)
    try: s.fig('Skeletal Mage|yaw=1.0',x=.53,y=.3,h=.0001,to='B')
    except Exception: pass
    for r in (.06,.1,.14): swirl(s,.52,.45,r,'green',1.0,2,.3,10)
    s.bolt([(.3,.47),(.5,.45)],'green',4,.2); s.bits(70,'green',1,4,4,slant=-1.2); s.save(.5)
@card
def fear():
    s=W('fear','duskwood',gain=.45,tint=('violet',.35)); s.fig('Voidwalker|anim=16|at=.4|yaw=.1|pitch=-.2|persp=1.0',x=.5,foot=1.0,h=1.05,to='B',dim=.4,rim='violet',rk=2.8,blur=1.5,shadow=0); eyes(s,((.5,.3),),'red',.012,1.8,.05)
    s.fig('Defias Bandit|anim=5|at=.4|yaw=.2|pitch=.05',x=.5,foot=1.0,h=.52,to='B',rim='violet',rk=2.2); s.fog(.92,.12,'violet',.8); s.save(.55)
@card
def hellfire():
    s=W('hellfire','blasted-lands',gain=.5); 
    for x in (.12,.88): s.fig(GNO%('.9' if x<.5 else '-.9'),x=x,foot=.98,h=.55,to='B',dim=.6,rim='fire',rk=3.4)
    s.fig(LOC%(54,'.15'),x=.5,foot=.94,h=.74,to='B',rim='fire',rk=3)
    n=s.noise(46,5); y=(s.Y/s.H-.5)/.5; m=np.clip(y*1.3-n*.95+.12,0,1)[...,None]; s.B=s.B*(1-m*.75)+m**1.1*np.array((1.5,.5,.08),np.float32)+m**2.6*np.array((.4,.8,.35),np.float32); s.bits(140,'fire',1,4,6); s.save(.4)
@card
def ritualofsummoning():
    s=W('ritualofsummoning','deadwind-pass',gain=.45,tint=('violet',.3)); s.light(.5,.4,.28,'violet',1.2); swirl(s,.5,.42,.13,'violet',1.3,3,.7,12); ring(s,.5,.42,.2,'violet',.06,1.1,.8); ghost(s,'Farmer Saldean|yaw=.1',.5,.68,.42,'white',.75)
    for x,yw,h in ((.14,1.0,.7),(.86,-1.0,.7)): s.fig('Zevrost|anim=54|at=.5|yaw=%.1f'%yw,x=x,foot=1.0,h=h,to='B',dim=.8,rim='violet',rk=2.8)
    s.fig('Zevrost|anim=54|at=.5|yaw=3.1',x=.5,foot=1.12,h=.46,to='B',dim=.4,rim='violet',rk=3); ring(s,.5,.93,.36,'violet',.03,.9,3.8); s.bits(50,'violet',1,4,2); s.save(.5)
@card
def inferno():
    s=W('inferno','felwood',gain=.45,tint=('green',.3)); s.light(.5,.45,.45,'green',.8)
    for x,y in ((.86,.1),(.12,.06)): s.ball(x,y,.04); arrow(s,x-.16,y-.2,x,y,'green',9,.8,False)
    s.fig('Infernal|anim=16|at=.4|yaw=.3|pitch=-.15|persp=.9',x=.5,foot=1.02,h=1.0,to='B',rim='green',rk=2.6,size=1000)
    for r in (.24,.36,.48): ring(s,.5,.97,r,'green',.03,.8,4)
    s.bits(130,'green',1,4,5); s.save(.45)
@card
def entanglingroots():
    s=W('entanglingroots','feralas',gain=.75); s.light(.5,.4,.3,'green',.5); s.fig(OGR%'.35',x=.5,foot=1.0,h=.9,to='B',rim='green'); vines(s,.5,1.02,.72,9,sp=.22); s.bits(30,'green',1,3,1); s.save(.4)
@card
def starfire():
    s=W('starfire','moonglade',gain=.55); s.light(.14,.12,.05,'white',1.2,p=6); s.light(.14,.12,.2,'moon',.6); two(s,DRU%(53,'1.0'),'Felmusk Satyr|anim=26|yaw=.7',.2,.76,.74,.72,'cyan'); arrow(s,.3,-.05,.74,.5,'cyan',16,1.2); arrow(s,.36,-.05,.74,.5,'cyan',5,1.2); s.light(.74,.52,.16,'cyan',1.0,'L'); rays(s,.74,.52,'cyan',16,.8,.4); s.bits(80,'cyan',1,4,3,slant=-.7); s.save(.45)
@card
def innervate():
    s=W('innervate','the-temple-gardens',gain=.6); s.light(.5,.5,.35,'blue',1.0); s.fig(DRU%(54,'.15'),x=.5,foot=1.04,h=.9,to='B',rim='cyan',rk=2.6)
    for r in (.14,.2,.27): swirl(s,.5,.55,r,'cyan',.9,1,.2,30)
    ring(s,.5,.95,.26,'blue',.05,1.1,3.6); s.bits(110,'cyan',1,4,5); s.save(.4)
@card
def rebirth():
    s=W('rebirth','grove-of-the-ancients',gain=.6); pillar(s,.6,'green',.13,.9); s.light(.6,.6,.25,'gold',.6); s.fig('Turak Runetotem|anim=54|at=.5|yaw=1.0',x=.2,foot=1.04,h=.9,to='B',rim='green',rk=2.2); ghost(s,'Bluffwatcher|anim=0|yaw=.2',.62,.8,.6,'green',.75); vines(s,.62,1.0,.3,8,sp=.2); s.bits(80,'green',1,4,4); s.save(.4)
@card
def tranquility():
    s=W('tranquility','emerald-sanctuary',gain=.75); s.light(.5,.3,.45,'green',.8); rays(s,.5,-.1,'green',16,.6,1.4)
    for x,q in ((.12,'Stormwind City Guard|yaw=.4'),(.3,'Ironforge Guard|yaw=.2'),(.72,'Jennea Cannon|yaw=-.2'),(.89,'Osborne the Night Man|yaw=-.4')): s.fig(q,x=x,foot=1.0,h=.52,to='B',dim=.9,rim='green')
    s.fig(DRU%(54,'.1'),x=.51,foot=1.0,h=.78,to='B',rim='green',rk=2.6)
    im=Image.new('L',(s.W,s.H)); d=ImageDraw.Draw(im)
    for _ in range(46): x,y,r=s.rng.uniform(0,s.W),s.rng.uniform(0,s.H),s.rng.uniform(4,9); d.ellipse((x-r,y-r*.45,x+r,y+r*.45),fill=int(s.rng.uniform(140,255)))
    s.L+=f32(im.filter(ImageFilter.GaussianBlur(1)))[...,None]*np.array((.4,1,.35),np.float32)*.8; s.save(.35)
if __name__=='__main__':
    k,n=int(sys.argv[1]),int(sys.argv[2]); ks=sys.argv[3:] or list(C)
    for x in ks[k::n]:
        try: C[x]()
        except Exception as e:
            import traceback; print('FAIL',x,repr(e)[:200]); traceback.print_exc(limit=-2)
