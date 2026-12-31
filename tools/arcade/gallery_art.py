"""The gallery cards' pictures (gallery_cards.py), painted with road_art.py's painter: NAME-bg.png, NAME-fig.png and NAME-fx.png in
tools/harness/.cache/gallery/ (not tracked). `sh tools/arcade/gallery_art.sh [names]` paints them, two at a time.
A grand painting is one picture of 1344 x 1884 (mural-*.png); gallery.py cuts its nine cards out of it."""
import sys,os,shutil,traceback
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE); os.chdir(os.path.join(HERE,'..','..')); ARGS=sys.argv[1:]; sys.argv=['x','none']
import numpy as np
from PIL import Image
import road_art as RA
import gallery_faces as FACE
from road_art import Sc,f32,rays,swirl,pillar
OUT='tools/harness/.cache/gallery/'; HOME='tools/harness/.cache/look/home/'; os.makedirs(OUT,exist_ok=True); RA.OUT=OUT
def bg(n):      # one of the older cards' places, under a name Sc can open
    p=RA.D+'pl-h_%s.png'%n
    if not os.path.exists(p): shutil.copy(HOME+n+'.png',p)
    return '@h_'+n
def sc(n,b,**k): return Sc(n,bg(b[1:]) if b[0]=='@' else b,**k)
def lum(s,t): s.B*=min(2.2,max(.5,t/max(float(s.B.mean()),.03)))
C={}
def card(f): C[f.__name__]=f; return f
def pic(n,q,b,rim,w=1.05,y=.05,x=.5,lk=.8,t=.32,blur=2.5,vig=.45,fx=None,bits=55,before=None,after=None,rk=1.9,sat=1,**k):
    def f():
        s=sc(n,b,blur=blur,sat=sat); lum(s,t); s.light(.5,.26,.5,rim,lk)
        if before: before(s)
        if q: s.fig(q,x=x,y=y,w=w,rim=rim,size=1000,rk=rk,**k)
        if after: after(s)
        if bits: s.bits(bits,fx or rim,1,4,2.5)
        s.save(vig)
    C[n]=f
def item(name,h,rot=None,k=1.0):      # a weapon on its own, upright
    sys.path[:0]=['tools/items']; import draw as DR
    T=RA.M.tables(); it=T['item'][T['iname'][name]]; im=DR.draw(it[0],it[1],'weapon'); im=(im if isinstance(im,Image.Image) else Image.fromarray(np.asarray(im))).convert('RGBA')
    if rot: im=im.rotate(rot,Image.BICUBIC,expand=True)
    im=im.crop(im.getchannel('A').point(lambda a:255 if a>40 else 0).getbbox()); im=im.resize((int(im.width*h/im.height),h),Image.LANCZOS); return im
def redo(n,f):      # a finished figure, touched up
    p=OUT+n+'-fig.png'; f(Image.open(p)).save(p)
def lay(im,x,y):  # -> a figure layer with that picture on it
    L=Image.new('RGBA',(792,1062)); L.paste(im,(x,y)); a=f32(L).copy(); a[...,:3]*=a[...,3:]; return a
back=lambda q,x=.5,y=.0,w=1.25,sil=(.05,.05,.08),rim='violet',rk=2.8,blur=3,**k:(lambda s:s.fig(q,x=x,y=y,w=w,to='B',sil=sil,rim=rim,shadow=0,blur=blur,rk=rk,**k))
def seq(*f): return lambda s:[g(s) for g in f]
def bolts(c,*P,wd=4): return lambda s:[s.bolt(p,c,wd) for p in P]
SIDES=([(.1,-.02),(.18,.25),(.06,.5)],[(.92,-.02),(.84,.22),(.95,.46)])
P='|anim=0|yaw=.35|pitch=-.12|persp=.8'
# ---------------------------------------------------------------- secret rares
@card
def secrettheashbringer():
    s=sc('secrettheashbringer','light-s-hope-chapel',blur=4,sat=.5); lum(s,.13); rays(s,.5,-.05,'gold',11,.9,1.5); pillar(s,.5,'gold',.13,.75,.8); s.light(.5,.68,.42,'gold',1.0)
    im=item('Ashbringer',660,180+49); a=lay(im,396-im.width//2,100); a[...,:3]=np.clip(a[...,:3]*1.25*np.array((1.08,1.0,.86)),0,1); yy=(np.mgrid[:1062,:1][0]-60)/942; m=1-np.clip((yy-.665)/.03,0,1); s.F=(a*m[...,None]).astype(np.float32)
    s.light(.5,.4,.35,'gold',.35,'L'); s.bits(120,'gold',1,4,3); s.save(.75)
@card
def secretthedefiler():
    s=sc('secretthedefiler','@hyjal-summit',blur=3); lum(s,.16); s.light(.5,.22,.55,'green',1.1); swirl(s,.5,.18,.5,'green',.5)
    s.fig('Echo of Archimonde|anim=0|yaw=.3|pitch=-.12|persp=.85',y=.03,w=1.25,rim='green',size=1000,rk=2.6,amb=.3)
    bolts('green',[(.08,-.02),(.02,.3),(.1,.55)],[(.93,-.02),(.98,.3),(.9,.5)])(s); s.bits(90,'green',1,4,3); s.save(.6)
@card
def secrettheprince():
    s=sc('secrettheprince','@stratholme',blur=2.5); lum(s,.24); s.light(.5,.3,.6,'fire',1.0); s.light(.85,.6,.3,'cyan',.5)
    s.fig('Arthur the Faithful|anim=0|at=.4|yaw=.35|pitch=-.1|persp=.8|hold=1:Might of Menethil',y=.05,w=1.12,rim='fire',size=1000,rk=2.3)
    s.bits(110,'fire',1,5,3); s.save(.5); redo(s.n,FACE.prince)
pic('secrettheguardian','Archmage Ansirem Runeweaver|anim=0|yaw=.3|pitch=-.1|persp=.8|hold=1:Atiesh, Greatstaff of the Guardian','@karazhan','violet',w=1.28,x=.42,t=.17,lk=.9,sat=.5,fx='violet',rk=2.4,before=lambda s:swirl(s,.5,.22,.45,'violet',.6))
pic('secrettheearthwarder','[NOT USED] Neltharion|anim=0|yaw=.5|pitch=-.12|persp=.85','searing-gorge','fire',w=1.3,y=.07,t=.15,sat=.6,rk=2.6,amb=.3,bits=140,after=lambda s:[s.light(.5,.95,.6,'fire',.5,'L',sy=2)])
pic('secretthehalforc','Garona|anim=0|yaw=.4|pitch=-.08|persp=.75|hold=1:Kingsfall','@stormwind-city','red',w=.95,t=.13,sat=.3,rk=2.8,amb=.3,lk=.7,bits=35)
pic('secretthelostking','Varian Wrynn|anim=0|yaw=.35|pitch=-.1|persp=.8|hold=1:Quel\'Serrar','@alcaz-prison','blue',w=1.42,x=.36,t=.16,sat=.5,rk=2.6,fx='cyan',bits=80,lk=.8)
pic('secretthesleeper','Shade of Eranikus|anim=0|yaw=.6|pitch=-.1|persp=.8','@the-barrow-deeps','green',w=1.3,y=.08,t=.16,rk=2.4,amb=.32,bits=90,before=lambda s:swirl(s,.5,.25,.5,'green',.7),after=lambda s:s.fog(.78,.1,'green',.6))
pic('secretthewhisperer','Dreadlord|anim=0|yaw=.25|pitch=-.12|persp=.85','the-ruins-of-ordil-aran','violet',w=1.3,y=.03,t=.12,sat=.35,rk=2.8,amb=.28,after=lambda s:s.fog(.72,.1,'violet',.7))
pic('secrettheunbeaten','Gamon|anim=0|yaw=.35|pitch=-.12|persp=.85','@orgrimmar','fire',w=1.15,t=.2,rk=2.4,bits=110,before=lambda s:rays(s,.5,.1,'gold',12,.7))
def blade(n,what,h,rot,bg,c,t,k,y=100):      # a famous weapon, alone in its light
    def f():
        s=sc(n,bg,blur=4,sat=.4); lum(s,t); rays(s,.5,-.05,c,11,.8,1.5); swirl(s,.5,.34,.5,c,.7); s.light(.5,.6,.45,c,.9)
        im=item(what,h,rot); a=lay(im,396-im.width//2,y); a[...,:3]=np.clip(a[...,:3]*1.2*np.array(k),0,1); yy=(np.mgrid[:1062,:1][0]-60)/942; m=1-np.clip((yy-.665)/.03,0,1); s.F=(a*m[...,None]).astype(np.float32)
        s.light(.5,.38,.35,c,.35,'L')
        if c=='cyan': bolts(c,*SIDES)(s)
        s.bits(120,c,1,4,3); s.save(.7)
    C[n]=f
blade('secretthewindseeker','Thunderfury, Blessed Blade of the Windseeker',730,180+45,'skywall','cyan',.13,(.95,1.02,1.12),y=70); blade('secretthehand','Sulfuras, Hand of Ragnaros',640,45,'@molten-core','fire',.11,(1.1,1,.9))
pic('secrettheblightcaller','Nathanos Blightcaller|anim=0|yaw=.35|pitch=-.08|persp=.8','eastern-plaguelands','green',w=1.1,t=.14,sat=.45,rk=2.8,amb=.3,bits=60,after=lambda s:s.fog(.75,.1,'green',.6))
pic('secretthekeeper','Keeper Remulos|anim=0|yaw=.3|pitch=-.1|persp=.8','@moonglade','green',w=1.0,t=.2,rk=2.4,bits=120,before=lambda s:swirl(s,.5,.22,.5,'green',.7))
pic('secrettheveteran','Eitrigg|anim=0|yaw=.35|pitch=-.1|persp=.8','durotar','fire',w=1.12,t=.18,sat=.6,rk=2.5,bits=70,before=lambda s:rays(s,.5,.08,'gold',12,.55))
pic('secretthechicken','Chicken|anim=0|yaw=.6|pitch=-.05|persp=.7','westfall','gold',w=.8,y=.16,t=.28,sat=.7,rk=2.0,bits=90,before=lambda s:rays(s,.5,.0,'gold',14,1.0,1.4))
# ---------------------------------------------------------------- alternate paintings
@card
def altragnaros():
    s=sc('altragnaros','@molten-core',blur=3,zoom=1.2); lum(s,.12); s.light(.5,.85,.75,'fire',.9,sy=1.5); s.light(.45,.2,.45,'red',.6)
    s.fig('Ragnaros|anim=16|at=.4|yaw=-.4|pitch=-.22|persp=.9',x=.47,y=.03,w=1.1,rim='fire',size=1100,rk=1.4,gain=1.0,fxk=.55)
    for x in (.1,.9): s.ball(x,.93,.2,'fire','L')
    s.bits(200,'fire',1,6,4); s.save(.55)
@card
def altladysylvanaswindrunner():
    s=sc('altladysylvanaswindrunner','quel-danil-lodge',blur=2.5); lum(s,.34); s.light(.5,.26,.5,'gold',.9)
    im=item("Rhok'delar, Longbow of the Ancient Keepers",620); bow=lay(im,60+336-im.width//2+40,70); bow[...,:3]=np.clip(bow[...,:3]*1.1,0,1)
    s.fig('Vyrin Swiftwind|anim=0|at=.3|yaw=.45|pitch=-.08|persp=.75',y=.05,w=.95,rim='gold',size=1100,rk=2.0); s.F=s.F+bow*(1-s.F[...,3:]); s.bits(60,'gold',1,4,2.5); s.save(.45); redo(s.n,FACE.eyes)
def shadowdragon(s): s.fig('Onyxia|anim=0|yaw=.7|pitch=-.1|persp=.7',x=.55,y=.0,w=1.35,to='B',sil=(.10,.02,.13),rim='violet',shadow=0,blur=2,rk=2.6); s.light(.5,.2,.45,'violet',.5)
pic('altonyxia','Lady Katrana Prestor|anim=0|at=.3|yaw=.35|pitch=-.07|persp=.7|hold=','stormwind-city','violet',w=.82,t=.25,before=shadowdragon,lk=.9)
pic('altnefarian','Nefarian|anim=0|yaw=-.55|pitch=-.25|persp=.95','blackrock-mountain','red',w=1.3,y=.05,t=.2,sat=.7,rk=2.4,fx='fire',bits=150,after=lambda s:s.light(.5,1,.55,'fire',.6,'L',sy=2))
pic('altthrall','Thrall|anim=0|yaw=.3|pitch=-.2|persp=.95','thunder-ridge','cyan',w=1.15,t=.18,rk=2.4,before=back("Drek'Thar",y=.0,w=1.2,sil=(.03,.08,.14),rim='cyan'),after=bolts('cyan',*SIDES,wd=5))
pic('altkelthuzad','Dalaran Mage|anim=0|yaw=.35|pitch=-.08|persp=.75|hold=1:Neretzek, The Blood Drinker','@city-of-dalaran','pink',w=.86,x=.44,t=.24,rk=2,before=back("Kel'Thuzad",y=.0,w=1.3,sil=(.09,.05,.15),rim='cyan',rk=2.4),after=lambda s:s.fig('Mr. Bigglesworth|anim=0|yaw=.5',x=.80,y=.47,w=.6,rim='pink',size=700,rk=1.6))
pic('althighlordbolvarfordragon','Highlord Bolvar Fordragon|anim=0|yaw=.35|pitch=-.14|persp=.85','@stormwind-city','gold',w=1.1,t=.24,sat=.7,rk=2.4,before=lambda s:rays(s,.5,.02,'gold',12,.8),after=lambda s:s.fig('Anduin Wrynn|anim=0|yaw=-.3',x=.84,y=.44,w=.3,rim='gold',size=700,rk=2))
pic('altladyjainaproudmoore','Lady Jaina Proudmoore|anim=0|yaw=.35|pitch=-.08|persp=.75','@theramore-isle','cyan',w=.88,t=.22,sat=.6,rk=2.4,before=back('Water Elemental',x=.6,y=.02,w=1.15,sil=(.08,.2,.32),rim='cyan',rk=2,blur=1.5),after=bolts('cyan',[(.95,-.02),(.86,.2),(.97,.4)]),bits=150)
pic('altcairnebloodhoof','Cairne Bloodhoof|anim=0|yaw=-.4|pitch=-.12|persp=.85','mulgore','fire',w=1.15,t=.34,rk=2.4,before=lambda s:(s.light(.3,.3,.35,'gold',1.0),s.light(.5,.35,.9,'fire',.5)),fx='gold')
pic('altvoljin',"Vol'jin|anim=0|yaw=.35|pitch=-.1|persp=.8",'echo-isles','violet',w=1.0,t=.16,sat=.6,rk=2.5,before=back('Hakkar',y=-.02,w=1.4,sil=(.16,.05,.26),rim='pink',rk=2.2),after=lambda s:[(s.light(x,y,.012,'gold',1.6,'L'),s.light(x,y,.07,'fire',.7,'L')) for x,y in ((.07,.62),(.13,.56),(.9,.6),(.95,.53),(.2,.64),(.82,.66))])
pic('altmalfurionstormrage','Malfurion Stormrage|anim=0|yaw=.35|pitch=-.12|persp=.85','@moonglade','green',w=1.12,t=.22,rk=2.2,before=lambda s:(swirl(s,.5,.24,.5,'green',.6),s.fig('Emerald Dragon Whelp|anim=0|yaw=.5',x=.88,y=.1,w=.3,to='B',rim='green',dim=.7,shadow=0,blur=1.5,rk=2.4)),after=lambda s:s.fog(.7,.1,'green',.7),bits=110)
pic('alttyrandewhisperwind','Tyrande Whisperwind|anim=0|yaw=.35|pitch=-.08|persp=.75','@the-temple-gardens','moon',w=.92,t=.2,rk=2.4,before=lambda s:(s.light(.5,.2,.2,'moon',1.5,p=6),s.light(.5,.2,.5,'moon',.6)),after=lambda s:s.fig('Nightsaber|anim=0|yaw=.6',x=.86,y=.42,w=.72,rim='moon',size=700,rk=2.4,dim=.9),bits=90)
def stone(s):
    a=s.F; g=a[...,:3].mean(-1,keepdims=True); s.F=np.dstack([g*np.array((.62,.95,1.3))*1.15+a[...,:3]*.12,a[...,3:]]).astype(np.float32)
pic('altkingmagnibronzebeard','King Magni Bronzebeard|anim=0|yaw=.35|pitch=-.14|persp=.85','ironforge','cyan',w=1.12,t=.2,sat=.5,rk=2.4,after=stone,bits=90,fx='cyan')
pic('althightinkermekkatorque','High Tinker Mekkatorque|anim=0|yaw=.35|pitch=-.12|persp=.85','@gnomeregan','green',w=1.12,t=.17,rk=2.2,after=lambda s:(s.fog(.68,.14,'green',.9),[s.light(x,.12,.05,'red',1.2,'L') for x in (.08,.92)]),bits=70)
pic('altazuregos','Azuregos|anim=0|yaw=.55|pitch=-.1|persp=.85','raven-hill-cemetery','cyan',w=1.2,x=.44,y=.12,t=.2,sat=.35,rk=2.2,before=lambda s:s.fig('Spirit Healer|anim=0|yaw=-.25',x=.72,y=.0,w=.85,to='B',rim='white',shadow=0,rk=1.6,dim=1.1),after=lambda s:s.fog(.72,.09,'moon',.6))
pic('althakkar','Hakkar|anim=16|at=.45|yaw=.25|pitch=-.18|persp=.9','@zul-gurub','red',w=1.75,t=.14,rk=2.6,before=lambda s:(s.light(.5,.22,.27,'red',1.5,p=8),s.light(.5,.22,.6,'red',.4)),bits=80)
pic('altprincethunderaan','Prince Thunderaan|anim=0|yaw=.2|pitch=-.14|persp=.85','skywall','blue',w=1.05,t=.17,rk=1.8,fxk=.6,before=lambda s:swirl(s,.5,.28,.55,'cyan',.8),after=bolts('cyan',*SIDES,[(.3,-.02),(.24,.14),(.33,.26)]),fx='cyan')
pic('altcthun',None,'@temple-of-ahn-qiraj','violet',t=.09,lk=.5,vig=.7,before=lambda s:s.fig("Eye of C'Thun|anim=0|yaw=.02|pitch=.0|persp=.7",y=.06,w=.98,rim='violet',size=1000,rk=1.6,amb=.45),after=lambda s:(s.light(.5,.33,.4,'violet',.3,'L'),bolts('violet',[(.02,.7),(.12,.5),(.02,.3)],[(.98,.72),(.9,.5),(.99,.28)])(s)),bits=70)
pic('altwarchiefrendblackhand','Warchief Rend Blackhand|anim=0|yaw=.35|pitch=-.12|persp=.85','@blackrock-spire','fire',w=1.05,t=.17,rk=2.4,before=lambda s:s.fig('Gyth|anim=0|yaw=.15|pitch=-.05|persp=.8',x=.5,y=.0,w=1.5,to='B',rim='fire',shadow=0,rk=2.2,dim=.6,blur=1),bits=110)
pic('altarchbishopbenedictus','Archbishop Benedictus|anim=0|yaw=.35|pitch=-.1|persp=.8','stormwind-city','violet',w=1.3,x=.38,t=.11,sat=.2,rk=2.6,amb=.3,before=lambda s:s.light(.5,.2,.45,'violet',.7),after=lambda s:(s.fog(.6,.2,'violet',.7),[(s.light(x,y,.01,'gold',1.5,'L'),s.light(x,y,.06,'fire',.5,'L')) for x,y in ((.06,.4),(.94,.44))]),fx='violet')
AP='|anim=0|yaw=.35|pitch=-.12|persp=.85'
pic('althogger','Hogger'+AP,'@the-stockade','gold',w=1.12,t=.15,sat=.5,rk=2.6,before=lambda s:rays(s,.62,-.02,'gold',7,.9),bits=70)
pic('altstitches','Stitches'+AP,'@duskwood','green',w=1.12,t=.11,sat=.35,rk=2.8,amb=.32,before=lambda s:s.light(.5,.2,.22,'moon',1.2,p=5),after=lambda s:s.fog(.72,.1,'green',.8),bits=50)
pic('altedwinvancleef','Edwin VanCleef|anim=0|yaw=-.35|pitch=-.12|persp=.85','menethil-harbor','red',w=1.02,t=.2,sat=.55,rk=2.5,before=lambda s:s.light(.7,.25,.5,'fire',.9),bits=130,fx='fire')
pic('altmankrik','Mankrik|anim=0|yaw=.35|pitch=-.08|persp=.8','the-barrens','fire',w=1.1,t=.22,rk=2.5,before=lambda s:(s.light(.5,.3,.3,'gold',1.0),s.light(.5,.3,.8,'red',.5)),fx='gold',bits=60)
pic('altchromie','Chromie|anim=0|yaw=.35|pitch=-.05|persp=.75','western-plaguelands','gold',w=1.16,x=.5,y=.2,t=.3,rk=2.2,before=back('Anachronos Dragon Form|yaw=.5',y=-.03,w=1.6,sil=(.16,.1,.02),rim='gold',rk=3,blur=1.2),bits=120)
pic('althighinquisitorwhitemane','High Inquisitor Whitemane|anim=0|yaw=.35|pitch=-.06|persp=.95','@scarlet-monastery','gold',w=1.5,x=.36,y=.05,t=.17,rk=2.4,bottom=.56,before=lambda s:(pillar(s,.5,'gold',.2,.6),back('Scarlet Commander Mograine|yaw=.2',x=.7,y=.02,w=1.1,sil=(.2,.05,.04),rim='gold',rk=2)(s)),bits=100)
pic('altbaronrivendare','Baron Rivendare|anim=0|yaw=-.4|pitch=-.05|persp=.8','@stratholme','fire',w=1.0,t=.2,rk=2.6,fxk=0,before=lambda s:s.light(.4,.3,.6,'fire',.9),bits=150)
pic('altlordkazzak','Lord Kazzak|anim=0|yaw=.15|pitch=-.25|persp=.95','stormwind-city','green',w=1.7,t=.15,sat=.45,rk=2.4,before=lambda s:s.light(.5,.25,.6,'green',.9),bits=130)
pic('althighlordmograine','Highlord Mograine|anim=0|yaw=.35|pitch=-.05|persp=.8|hold=1:Corrupted Ashbringer','light-s-hope-chapel','red',w=.95,t=.15,sat=.35,rk=2.6,fxk=0,before=lambda s:s.light(.5,.25,.55,'red',.8),bits=110)
def bones(s): s.fig('Sapphiron|anim=0|yaw=.5|pitch=-.1|persp=.8',x=.5,y=-.05,w=1.5,to='B',rim='cyan',shadow=0,rk=1.4,dim=.4,blur=2.2)
pic('altsapphiron','Arygos Dragon Form|anim=0|yaw=.5|pitch=-.12|persp=.85','winterspring','cyan',w=1.2,x=.5,y=.2,t=.24,sat=.6,rk=2.4,before=bones,bits=130)
pic('altemperordagranthaurissan','Emperor Dagran Thaurissan'+AP,'@blackrock-depths','fire',w=1.1,t=.15,rk=2.5,before=lambda s:(back('War Golem|yaw=.5',x=.12,y=.1,w=.75,sil=(.34,.16,.05),rim='fire',rk=2.6)(s),back('War Golem|yaw=-.4',x=.9,y=.1,w=.75,sil=(.34,.16,.05),rim='fire',rk=2.6)(s)),bits=120)
pic('altvaelastraszthecorrupt','Vaelastrasz the Red|anim=0|yaw=.35|pitch=-.08|persp=.75','@blackwing-lair','red',w=1.0,t=.16,rk=2.4,before=back('Vaelastrasz the Corrupt|yaw=.5',y=-.02,w=1.45,sil=(.28,.05,.03),rim='fire',rk=2.2,blur=2),bits=130,fx='fire')
pic('altmajordomoexecutus','Majordomo Executus|anim=0|yaw=.3|pitch=-.12|persp=.85','@molten-core','fire',w=.9,y=.2,t=.07,rk=2.4,before=lambda s:s.fig('Ragnaros|anim=0|yaw=.1|persp=.8',x=.5,y=-.06,w=1.25,to='B',rim='fire',shadow=0,rk=1.2,dim=.5,blur=2,fxk=.4),bits=170)
def bomb(s): s.light(.5,.3,.45,'fire',.55,'L'); [s.ball(x,y,.09,'fire','L') for x,y in ((.1,.15),(.92,.2),(.08,.55),(.93,.56))]
pic('altbarongeddon','Baron Geddon|anim=0|yaw=.2|pitch=-.12|persp=.9','fire-plume-ridge','fire',w=1.12,y=.08,t=.09,rk=1.5,fxk=.45,gain=1.0,sat=1.15,after=bomb,bits=240)
pic('altbloodlordmandokir','Bloodlord Mandokir|anim=0|yaw=.35|pitch=-.1|persp=.8','@zul-gurub','red',w=1.0,x=.4,y=.12,t=.26,rk=2.4,before=lambda s:s.fig('Ohgan|anim=0|yaw=-.5|persp=.8',x=.74,y=.0,w=1.05,to='B',rim='fire',shadow=0,rk=2.4,dim=.85,blur=.6),bits=80)
pic('altjindothehexxer',"Jin'do the Hexxer|anim=0|yaw=.35|pitch=-.1|persp=.8",'@zul-gurub','violet',w=1.3,x=.36,t=.13,sat=.4,rk=2.7,before=lambda s:swirl(s,.5,.25,.5,'violet',.7),after=lambda s:(s.fog(.7,.1,'green',.7),[(s.light(x,y,.012,'green',1.6,'L'),s.light(x,y,.07,'green',.6,'L')) for x,y in ((.07,.5),(.92,.3),(.94,.56))]),fx='green',bits=90)
pic('altysondre','Ysondre|anim=0|yaw=-.6|pitch=-.12|persp=.85','dream-bough','green',w=1.3,y=.08,t=.22,rk=2.3,before=lambda s:(swirl(s,.5,.2,.55,'green',.9),s.light(.5,.2,.3,'moon',.7)),after=lambda s:s.fog(.72,.1,'green',.7),bits=130)
pic('alttheprophetskeram','The Prophet Skeram|anim=0|yaw=.1|pitch=-.12|persp=.85','@temple-of-ahn-qiraj','violet',w=.72,y=.12,t=.2,rk=2.3,before=lambda s:[s.fig('The Prophet Skeram|anim=0|yaw=%s|persp=.8'%y,x=x,y=.02,w=.52,to='B',rim='violet',shadow=0,rk=2.6,dim=.62,blur=.9) for x,y in ((.12,.5),(.88,-.4))],bits=90)
pic('altemperorveklor',"Emperor Vek'lor|anim=0|yaw=.35|pitch=-.1|persp=.8",'@temple-of-ahn-qiraj','violet',w=.82,x=.3,t=.15,rk=2.4,before=lambda s:s.light(.75,.3,.5,'fire',.7),after=lambda s:s.fig("Emperor Vek'nilash|anim=0|yaw=-.4|pitch=-.1|persp=.8|hold=",x=.76,y=.06,w=.62,rim='fire',size=900,rk=2.4),bits=90)
pic('alttirionfordring','Tirion Fordring|anim=0|yaw=.35|pitch=-.1|persp=.8','light-s-hope-chapel','gold',w=1.15,t=.24,rk=2.4,before=lambda s:(rays(s,.5,.0,'gold',13,1.0,1.3),s.light(.5,.25,.4,'gold',.7)),bits=130)
# ---------------------------------------------------------------- old school: plain daylight, printed on paper by gallery.py
def old(n,q,b,rim='gold',w=.95,t=.42,**k): k.setdefault('lk',.35); pic('firstprint'+n,q,b,rim,w=w,t=t,bits=0,vig=.2,**k)
Q='|anim=0|yaw=.35|pitch=-.06'
old('ragnaros','Ragnaros'+Q,'@molten-core','fire',w=.85,rk=1.4,fxk=.6); old('onyxia','Onyxia|anim=0|yaw=.6|pitch=-.06','@onyxia-s-lair','violet',w=1.1,y=.1,t=.36,lk=.5); old('thrall','Thrall'+Q,'@orgrimmar','fire')
old('ladysylvanaswindrunner','Lady Sylvanas Windrunner'+Q,'@undercity','violet',w=.78); old('ladyjainaproudmoore','Lady Jaina Proudmoore'+Q,'@theramore-isle','cyan',w=.78); old('edwinvancleef','Edwin VanCleef'+Q,'@the-deadmines','red'); old('cairnebloodhoof','Cairne Bloodhoof'+Q,'thunder-bluff')
old('highlordbolvarfordragon','Highlord Bolvar Fordragon'+Q,'@stormwind-city'); old('tyrandewhisperwind','Tyrande Whisperwind'+Q,'@darnassus','moon',w=.78); old('kingmagnibronzebeard','King Magni Bronzebeard'+Q,'ironforge','fire'); old('archmagearugal','Archmage Arugal'+Q,'@shadowfang-keep','violet',w=.85)
old('hogger','Hogger|anim=0|yaw=.5|pitch=-.06','the-hinterlands'); old('stitches','Stitches'+Q,'@duskwood','green',w=1.0); old('infernal','Infernal|anim=0|yaw=.3|pitch=-.1','blasted-lands','green',w=1.05); old('doomguard','Doomguard'+Q,'the-tainted-scar','fire',w=1.05); old('corehound','Core Hound|anim=0|yaw=.6','@molten-core','fire',w=1.05,y=.12)
old('gryphon','Riding Gryphon|anim=0|yaw=.7','aerie-peak',w=1.05,y=.1); old('windrider','Wind Rider|anim=0|yaw=.5','thousand-needles','fire',w=1.35,y=.1); old('kodo','Great White Kodo|anim=0|yaw=.7','the-barrens',w=1.05,y=.12); old('murloc','Murloc|anim=0|yaw=.4','western-strand','cyan'); old('koboldminer','Kobold Miner|anim=0|yaw=.35','jasperlode' if 0 else 'fargodeep-mine')
old('defiasbandit','Defias Bandit'+Q,'westfall','red',w=.8); old('skeleton','Skeletal Warrior'+Q,'raven-hill-cemetery','moon',w=.95); old('voidwalker','Voidwalker'+Q,'the-tainted-scar','violet',w=1.0,gain=1.7,fxk=0); old('raptor','Mottled Raptor|anim=0|yaw=.8','stranglethorn-vale' if 0 else 'wetlands',w=1.1,y=.1); old('nightelfsentinel','Darnassus Sentinel'+Q,'ashenvale','moon',w=.8); old('orcgrunt','Orgrimmar Grunt'+Q,'durotar','fire')
@card
def firstprintfireball():
    s=sc('firstprintfireball','burning-steppes',blur=2); lum(s,.26); s.fig('Khelden Bremen|anim=53|at=.5|yaw=.9',x=.25,y=.2,w=.6,rim='fire',rk=2.6); s.ball(.68,.27,.2); s.light(.68,.27,.4,'fire',.6); s.save(.3)
old('polymorph','Sheep|anim=0|yaw=.7','un-goro-crater','violet',w=.85,y=.2,before=lambda s:swirl(s,.5,.3,.45,'violet',.7)); old('travelersrest',None,'goldshire')
# ---------------------------------------------------------------- the nine classes
P2='|anim=0|yaw=.35|pitch=-.12|persp=.8'; H=lambda n,*a,**k: pic('hero'+n,*a,**k)
H('warrior','14732|anim=0|yaw=.35|pitch=-.12|persp=.85|hold=1:Bonereaver\'s Edge','burning-steppes','red',w=1.12,t=.28)
H('paladin','15843'+P2+'|hold=1:Might of Menethil','tyr-s-hand','gold',w=1.1,t=.34,before=lambda s:rays(s,.5,.1,'gold',12,.6))
H('hunter','15844'+P2+'|hold=2:Rhok\'delar, Longbow of the Ancient Keepers','un-goro-crater','green',w=1.12,t=.3)
H('rogue','15320|anim=0|yaw=.35|pitch=-.1|persp=.8|hold=1:Perdition\'s Blade+2:Kingsfall','@duskwood','red',w=1.0,t=.2,lk=.6)
H('priest','16013|anim=0|yaw=.3|pitch=-.12|persp=.8|hold=1:Benediction','light-s-hope-chapel','gold',w=1.02,t=.26,lk=.5,before=lambda s:pillar(s,.5,'gold',.2,.18))
H('shaman','13573'+P2+'|hold=1:Neretzek, The Blood Drinker','thunder-ridge','cyan',w=1.12,t=.26,after=bolts('cyan',*SIDES))
H('mage','15833'+P2+'|hold=1:Staff of Dominance','@city-of-dalaran','pink',w=1.02,t=.3,before=lambda s:swirl(s,.5,.25,.4,'violet',.6))
H('warlock','Warlock 40'+P2+'|hold=1:Azuresong Mageblade','the-tainted-scar','green',w=.98,t=.22,before=back('Lord Kazzak|yaw=.2',sil=(.05,.16,.03),rim='green',rk=1.5))
H('druid','15399'+P2,'@moonglade','green',w=1.02,t=.3,before=lambda s:s.fig('Moonkin (Druid - Night Elf)|yaw=-.4',x=.8,y=.2,w=.7,to='B',dim=.3,rim='cyan',shadow=0,blur=2))
H('dwarfwarrior','15845'+P2+'|hold=1:Sulfuron Hammer','dun-morogh','cyan',w=1.12,t=.3)
H('undeadpaladin','146964'+P2+'|hold=1:Might of Menethil','tirisfal-glades','gold',w=1.16,x=.5,t=.2,before=lambda s:rays(s,.5,.1,'gold',12,.5))
H('nightelfhunter',"15311"+P2+"|hold=2:Rhok'delar, Longbow of the Ancient Keepers",'ashenvale','green',w=.86,x=.6,y=.07,t=.26,before=lambda s:s.fig('Nightsaber|anim=0|yaw=-.5',x=.2,y=.34,w=.8,to='B',dim=.75,rim='moon',shadow=0,blur=1.0,rk=2.2))
H('trollrogue','146971|anim=0|yaw=.35|pitch=-.1|persp=.8|hold=1:Gressil, Dawn of Ruin+2:Perdition\'s Blade','echo-isles','red',w=1.16,x=.5,t=.17,lk=.6)
H('undeadpriest','16239|anim=0|yaw=.3|pitch=-.08|persp=.8|hold=1:Anathema','@undercity','violet',w=1.16,x=.5,t=.2,rk=2.4,before=lambda s:swirl(s,.5,.25,.45,'violet',.7))
H('trollshaman','15840'+P2+'|hold=1:Neretzek, The Blood Drinker','durotar','cyan',w=1.05,t=.24,after=bolts('cyan',*SIDES))
H('orcmage','146953'+P2+'|hold=1:Staff of Dominance','burning-steppes','fire',w=1.14,x=.5,t=.24,after=lambda s:[s.ball(x,y,.07,'fire','L') for x,y in ((.09,.2),(.93,.16))])
H('undeadwarlock','146976'+P2+'|hold=1:Azuresong Mageblade','the-tainted-scar','violet',w=.95,t=.17,rk=2.5,before=back('Voidwalker|yaw=.2',y=.0,w=1.2,sil=(.07,.04,.2),rim='violet',rk=2,fxk=0))
H('taurendruid','15319'+P2,'thunder-bluff','green',w=1.02,y=-.05,t=.3,before=lambda s:s.light(.5,.25,.5,'gold',.6))
# ---------------------------------------------------------------- villains: lit from behind only
def vil(n,q,b,c,w=1.1,y=.04,**k):
    def f():
        s=sc(n,b,blur=4,sat=.25); lum(s,.09); s.light(.5,.25,.4,c,.45); s.fig(q,y=y,w=w,rim=c,size=1000,rk=3.4,amb=.13,sat=.8,gain=1.0,**k); s.bits(35,c,1,3,2,k=.6); s.save(.8)
    n='villain'+n; C[n]=f
V='|anim=0|yaw=.3|pitch=-.1|persp=.8'
vil('kelthuzad',"Kel'Thuzad"+V,'@naxxramas','cyan'); vil('nefarian','Nefarian|anim=0|yaw=.6|pitch=-.1|persp=.8','@blackwing-lair','red',w=1.25,y=.08); vil('lordkazzak','Lord Kazzak|anim=0|yaw=.25|pitch=-.12|persp=.8','the-tainted-scar','green',w=1.75,x=.42); vil('varimathras','Varimathras'+V,'@undercity','violet',w=1.3)
vil('edwinvancleef','Edwin VanCleef'+V,'@the-deadmines','red',w=1.05); vil('baronrivendare','Baron Rivendare|anim=0|yaw=.45|pitch=-.05|persp=.8','@stratholme','green',w=1.0,fxk=0); vil('hakkar','Hakkar'+V,'@zul-gurub','red',w=1.15); vil('warchiefrendblackhand','Warchief Rend Blackhand'+V,'@blackrock-spire','fire',w=1.1)
vil('archmagearugal','Archmage Arugal'+V,'@shadowfang-keep','violet',w=.98); vil('darkmastergandling','Darkmaster Gandling'+V,'@scholomance','green',w=1.0); vil('highinquisitorwhitemane','High Inquisitor Whitemane|anim=0|yaw=.3|pitch=-.06|persp=.95','@scarlet-monastery','gold',w=1.75,x=.22,y=.03,bottom=.5); vil('emperordagranthaurissan','Emperor Dagran Thaurissan'+V,'@blackrock-depths','fire',w=1.1)
vil('balnazzar','Balnazzar|anim=0|yaw=-.3|pitch=-.12|persp=.8','@stratholme','violet',w=1.3); vil('generaldrakkisath','General Drakkisath|anim=0|yaw=.35|pitch=-.06|persp=.8','@blackrock-spire','fire',w=1.14,y=-.055); vil('archaedas','Archaedas'+V,'@uldaman','gold',w=1.05); vil('mekgineerthermaplugg','Mekgineer Thermaplugg'+V,'@gnomeregan','green',w=1.12,y=.07,fxk=0)
vil('princetortheldrin','Prince Tortheldrin'+V,'@dire-maul','cyan',w=1.0); vil('herod','Herod'+V,'@scarlet-monastery','red',w=1.2,x=.42); vil('amnennarthecoldbringer','Amnennar the Coldbringer'+V,'@razorfen-downs','cyan',w=1.0); vil('immolthar',"Immol'thar|anim=0|yaw=.25|pitch=-.05|persp=.8",'@dire-maul','violet',w=1.15,y=.06,fxk=0)
vil('nerubenkan',"Nerub'enkan|anim=0|yaw=.35|pitch=-.05|persp=.8",'@stratholme','blue',w=1.2,y=.1); vil('charlgarazorflank','Charlga Razorflank'+V,'@razorfen-kraul','fire',w=1.05); vil('twilightlordkelris','Twilight Lord Kelris'+V,'@blackfathom-deeps','violet',w=1.15); vil('mutanusthedevourer','Mutanus the Devourer|anim=0|yaw=.35|pitch=-.05|persp=.8','@wailing-caverns','cyan',w=1.12,y=.05)
# ---------------------------------------------------------------- the grand paintings: (who, across, down, width, colour, extras) over one place
def mural(n,b,c,centre,rest,t=.11,lk=.7,before=None):
    def f():
        s=Sc(n,bg(b),1344,1884,blur=5); lum(s,t); s.light(.5,.45,.42,c,lk); s.light(.5,1.0,.6,c,lk,sy=1.6)
        F=lambda q,x,y,w,rim=c,**k: s.fig(q,x=x,y=y,w=w,rim=rim,size=k.pop('size',820),to='F',rk=k.pop('rk',2),**k)
        if before: before(s)
        q,x,y,w,k=centre; F(q,x,y,w,size=1100,**k); yy=((np.mgrid[:s.H+120,:1][0]-60)/s.H)[...,None]; s.F*=np.clip((yy-y)/.06,0,1)
        for q,x,y,w,k in rest: F(q,x,y,w,**k)
        if 'blackwing' in n: s.F[1366:1414,690:780]=0      # (a small gem that hangs in the air over Lord Victor Nefarius)
        s.bits(420,c,1,5,4); s.save(.5)
    C[n]=f
mural('muralmoltencore','molten-core','fire',('Ragnaros|anim=0|yaw=.12|pitch=-.2|persp=.8',.5,.295,.54,dict(rk=1.4,fxk=.7)),(
 ('Lucifron|anim=0|yaw=.05',.5,.035,.27,dict(rim='violet',bottom=.27)),('Garr|anim=0|yaw=.4',.17,.05,.29,{}),('Baron Geddon|anim=0|yaw=-.35',.83,.05,.29,dict(fxk=.6)),('Magmadar|anim=0|yaw=.75|pitch=-.06',.17,.42,.34,{}),('Golemagg the Incinerator|anim=0|yaw=-.45|pitch=-.05',.835,.37,.31,{}),
 ('Sulfuron Harbinger|anim=0|yaw=.5',.155,.70,.38,{}),('Majordomo Executus|anim=0|yaw=.05|pitch=-.05',.5,.71,.31,{}),('Shazzrah|anim=0|yaw=-.5',.83,.70,.3,dict(rim='violet'))))
mural('muralblackwinglair','blackwing-lair','red',('Nefarian|anim=0|yaw=.35|pitch=-.12|persp=.8',.5,.33,.6,dict(rk=2.2)),(
 ('Razorgore the Untamed|anim=0|yaw=.3',.165,.235,.36,{}),('Firemaw|anim=0|yaw=.6',.17,.05,.62,{}),('Ebonroc|anim=0|yaw=.1|pitch=-.05',.5,.045,.56,dict(rim='violet',bottom=.27)),('Flamegor|anim=0|yaw=-.6',.83,.05,.62,dict(rim='fire')),('Vaelastrasz the Corrupt|anim=0|yaw=-.12|pitch=-.05',.835,.375,.42,dict(rim='fire')),
 ('Broodlord Lashlayer|anim=0|yaw=.45',.15,.70,.42,{}),('Lord Victor Nefarius|anim=0|yaw=.1|pitch=-.05',.5,.70,.24,dict(rim='violet')),('Chromaggus|anim=0|yaw=-.6',.83,.71,.34,dict(rim='green'))))
mural('muralnaxxramas','naxxramas','cyan',("Kel'Thuzad|anim=0|yaw=.1|pitch=-.15|persp=.8",.5,.31,.46,dict(rk=1.9)),(
 ("Anub'Rekhan|anim=0|yaw=.4",.17,.07,.33,dict(rim='violet')),('Sapphiron|anim=0|yaw=.15|pitch=-.05',.5,.04,.42,dict(bottom=.27)),('Maexxna|anim=0|yaw=-.4',.83,.07,.34,dict(rim='green')),('Patchwerk|anim=0|yaw=.4',.165,.37,.31,dict(rim='green')),('Thaddius|anim=0|yaw=-.35',.835,.37,.31,dict(rim='blue')),
 ('Loatheb|anim=0|yaw=.45',.17,.71,.31,dict(rim='green')),('Highlord Mograine|anim=0|yaw=.3',.5,.69,.29,dict(rim='violet')),('Instructor Razuvious|anim=0|yaw=-.45',.83,.69,.29,{})))
mural('muralzulgurub','zul-gurub','green',('Hakkar|anim=0|yaw=.1|pitch=-.18|persp=.85',.5,.30,.62,dict(rk=2,rim='red')),(
 ('High Priestess Jeklik|anim=0|yaw=.4',.165,.05,.2,dict(rim='cyan',bottom=.27)),('High Priest Venoxis|anim=0|yaw=.05',.5,.045,.31,dict(rim='green',bottom=.27)),("High Priestess Mar'li|anim=0|yaw=-.35",.83,.05,.17,dict(rim='violet',bottom=.27)),('High Priest Thekal|anim=0|yaw=.4',.165,.37,.31,dict(rim='fire',bottom=.62)),('High Priestess Arlokk|anim=0|yaw=-.4',.835,.37,.2,dict(rim='violet',bottom=.62)),
 ('Bloodlord Mandokir|anim=0|yaw=.4',.15,.705,.33,dict(rim='red')),("Gahz'ranka|anim=0|yaw=.35",.5,.735,.42,{}),("Jin'do the Hexxer|anim=0|yaw=-.4",.84,.705,.29,dict(rim='violet'))),t=.08,lk=.4)
mural('muralruinsofahnqiraj','ruins-of-ahn-qiraj','gold',('Ossirian the Unscarred|anim=0|yaw=.15|pitch=-.15|persp=.8',.5,.315,.42,dict(rk=2,rim='cyan')),(
 ('Kurinnaxx|anim=0|yaw=.35|pitch=.15',.17,.09,.34,{}),('Moam|anim=0|yaw=.35|pitch=-.05',.5,.045,.36,dict(rim='violet')),('Ayamiss the Hunter|anim=0|yaw=-.35',.83,.07,.34,dict(rim='fire')),('General Rajaxx|anim=0|yaw=.35|pitch=-.05',.165,.38,.34,dict(rim='violet')),('Anubisath Guardian|anim=0|yaw=-.4',.835,.36,.28,{}),
 ('Buru the Gorger|anim=0|yaw=.4|pitch=.05',.17,.72,.34,dict(rim='red')),('Captain Qeez|anim=0|yaw=.1|pitch=-.05',.5,.715,.32,dict(rim='cyan')),('Obsidian Destroyer|anim=0|yaw=-.5|pitch=-.05',.83,.71,.35,dict(rim='violet'))),t=.12,lk=.5)
def eyes(s):      # the tentacles that stand round C'Thun
    for x,y,h,q,yw in ((.33,.34,.27,'Giant Claw Tentacle',.5),(.67,.34,.27,'Giant Claw Tentacle',-.5),(.41,.52,.15,'Eye Tentacle',.3),(.59,.52,.15,'Eye Tentacle',-.3)): s.fig(q+'|anim=0|yaw=%s'%yw,x=x,y=y,h=h,rim='red',size=700,rk=2.2,shadow=.3)
    s.light(.5,.44,.2,'red',.9)
mural('muraltempleofahnqiraj','temple-of-ahn-qiraj','violet',("Eye of C'Thun|anim=0|yaw=.02|pitch=.0|persp=.7",.5,.35,.36,dict(rk=2.6,rim='red')),(
 ('The Prophet Skeram|anim=0|yaw=.35',.165,.05,.26,dict(bottom=.28)),("Emperor Vek'lor|anim=0|yaw=.05",.5,.04,.22,dict(rim='violet',bottom=.28)),('Battleguard Sartura|anim=0|yaw=-.3',.835,.05,.27,dict(rim='cyan')),('Fankriss the Unyielding|anim=0|yaw=.95|pitch=.1',.17,.42,.34,dict(rim='fire')),('Viscidus|anim=0|yaw=-.35',.835,.40,.33,dict(rim='green')),
 ('Princess Huhuran|anim=0|yaw=.35',.17,.73,.33,dict(rim='green')),("Emperor Vek'nilash|anim=0|yaw=.05|hold=",.5,.70,.22,dict(rim='fire')),('Ouro|anim=0|yaw=-.4',.83,.70,.19,dict(rim='gold'))),t=.09,lk=.45,before=eyes)
if __name__=='__main__':
    from gallery_cards import CARDS
    miss=[x['id'] for x in CARDS if x['style']!='mur' and x['id'] not in C]; print('no painting:',miss) if miss else None
    k,n=int(ARGS[0]),int(ARGS[1]); L=[x for x in C if len(ARGS)<3 or any(x.startswith(a) for a in ARGS[2:])]
    for x in L[k::n]:
        try: C[x](); print('ok',x,flush=True)
        except Exception as e: traceback.print_exc(limit=-3,file=sys.stdout); print('FAILED',x,repr(e)[:200],flush=True)
