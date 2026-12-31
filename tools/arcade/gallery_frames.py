"""The gallery cards' frames (gallery_cards.py), drawn at 672 x 942: gallery/frame-STYLE.png. What ends in 'trim' is white and takes a
card's own colour in the game: a secret card's runes, an old print's stone, a hero's class, a villain's light."""
import os,math
import numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter
HERE=os.path.dirname(os.path.abspath(__file__)); os.chdir(os.path.join(HERE,'..','..'))
O='tools/harness/.cache/gallery/'; R='tools/harness/.cache/road/'; os.makedirs(O,exist_ok=True); W,H=672,942; Y,X=np.mgrid[:H,:W].astype(np.float32)
F=lambda n,s: ImageFont.truetype('Media/Fonts/%s.ttf'%n,s)
def rr(box,r): m=Image.new('L',(W*2,H*2)); ImageDraw.Draw(m).rounded_rectangle([v*2 for v in box],r*2,fill=255); return np.asarray(m.resize((W,H),Image.LANCZOS),np.float32)/255
def im(rgb,a): return Image.fromarray((np.dstack([np.broadcast_to(np.asarray(rgb,np.float32),(H,W,3)),a]).clip(0,1)*255+.5).astype(np.uint8),'RGBA')
new=lambda: Image.new('RGBA',(W,H))
CARD=rr((0,0,W,H),30); ring=lambda i,w,r=30: rr((i,i,W-i,H-i),max(2,r-i*.6))*(1-rr((i+w,i+w,W-i-w,H-i-w),max(2,r-(i+w)*.6)))
def soft(a,r): return np.asarray(Image.fromarray((a.clip(0,1)*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)),np.float32)/255
def words(y0,y1,k): return np.interp(Y/H,(y0,y1,1),(0,k,k*1.05)).astype(np.float32)      # the dark the words stand on
def noise(seed,cell): q=np.random.default_rng(seed).random((H//cell+3,W//cell+3)); return np.asarray(Image.fromarray((q*255).astype(np.uint8)).resize((W,H),Image.BICUBIC),np.float32)/255
def save(n,f): f.save(O+'frame-%s.png'%n)
# secret: black, with runes round the edge
save('sec',im((.03,.028,.04),np.maximum(ring(0,18),0)))
t=np.zeros((H,W),np.float32); L=Image.new('L',(W,H)); d=ImageDraw.Draw(L); rng=np.random.default_rng(5)
for i in range(64):
    p=i/64*2*(W+H); x,y=(p,9) if p<W else (W-9,p-W) if p<W+H else (2*W+H-p,H-9) if p<2*W+H else (9,2*(W+H)-p); q=[(x+rng.integers(-6,7),y+rng.integers(-6,7)) for _ in range(4)]; d.line(q,fill=255,width=2)
t=np.maximum(np.asarray(L,np.float32)/255,ring(18,3)); g=np.maximum(t,soft(t,7)*1.1); save('sectrim',im((1,1,1),np.clip(g,0,1)*CARD))
# alternate art: a Legendary's frame and a ribbon that says so
f=Image.open(R+'frame-leg.png').convert('RGBA'); d=ImageDraw.Draw(f); d.rounded_rectangle([196,2,476,40],19,fill=(24,15,8,250),outline=(242,192,99,255),width=3); d.text((336,21),'ALTERNATE ART',font=F('Cinzel-ExtraBold',25),fill=(255,226,150,255),anchor='mm'); save('alt',f)
# old school: a yellow border, a stone frame in the card's colour, paper for the words; worn at the edges
ART,TXT=(60,112,612,560),(60,624,612,850)
hole=rr(ART,3); inn=rr((34,34,W-34,H-34),10); g1,g2=np.random.default_rng(1).random((H,W)),noise(3,14)
a=CARD*(1-hole); col=np.ones((H,W,3),np.float32)*np.array((236,196,74),np.float32)/255*(.95+.05*g1)[...,None]
pap=np.array((238,224,188),np.float32)/255*(.92+.05*g1+.05*noise(8,60))[...,None]; tx=rr(TXT,3); col=col*(1-inn[...,None])+np.array((.5,.5,.5))*inn[...,None]; col=col*(1-tx[...,None])+pap*tx[...,None]
e=np.minimum.reduce([X,W-1-X,Y,H-1-Y]); co=np.minimum.reduce([np.hypot(X-x,Y-y) for x in (8,W-8) for y in (8,H-8)]); wr=np.clip((noise(4,5)-.56-.035*e+np.clip(1-co/60,0,1)*.33)*6,0,1)*.85
wr+=np.exp(-((X-(W-70)+(Y-60)*.9)/1.4)**2)*(Y<140)*(X>W-150)*.5+np.exp(-((X+(Y-H)*.8-70)/1.4)**2)*(Y>H-90)*.4; wr=np.clip(wr,0,1)[...,None]; col=col*(1-wr)+np.array((244,238,222),np.float32)/255*wr
B=im(col,a)
def bev(b,up,k=4):
    global B; hi,lo=((255,250,225,190),(20,12,4,200)) if up else ((20,12,4,220),(255,250,225,170)); L=new(); q=ImageDraw.Draw(L); x0,y0,x1,y1=b
    for i in range(k): q.line([(x0+i,y1-i),(x0+i,y0+i),(x1-i,y0+i)],fill=hi); q.line([(x0+i,y1-i),(x1-i,y1-i),(x1-i,y0+i)],fill=lo)
    return L
OV=new()
for b,u in ((( 34,34,W-35,H-35),True),((ART[0]-5,ART[1]-5,ART[2]+4,ART[3]+4),False),((TXT[0]-5,TXT[1]-5,TXT[2]+4,TXT[3]+4),False)): OV.alpha_composite(bev(b,u))
save('old',B); st=(.62+.5*g2)[...,None]*np.ones(3); T=im(st,inn*(1-hole)*(1-tx)); o=np.asarray(OV,np.float32)/255; ta=np.asarray(T,np.float32)/255; al=o[...,3:]+ta[...,3:]*(1-o[...,3:]); rgb=(o[...,:3]*.0+np.where(o[...,:1]>.5,1.5,.18))*o[...,3:]+ta[...,:3]*ta[...,3:]*(1-o[...,3:]); rgb/=np.maximum(al,1e-3); save('oldtrim',im(rgb,al[...,0]))
# a hero: grey metal that takes the class's colour
s=(.62+.38*np.sin((X+Y)*.012+1)+.18*np.sin((X-Y)*.05)).clip(.2,1.15)/1.15; m=ring(0,20); E=np.clip(ring(0,3)+ring(17,4),0,1); save('hero',im((s*(1-E)+.06*E)[...,None]*np.ones(3),m)); 
# a villain: black steel, and the lines and corners that light up
def corners(fill,line):
    L=new(); d=ImageDraw.Draw(L)
    for cx,sx in ((6,1),(W-6,-1)):
        for cy,sy in ((6,1),(H-6,-1)): d.polygon([(cx-sx*4,cy-sy*4),(cx+sx*84,cy),(cx+sx*30,cy+sy*30),(cx,cy+sy*84)],fill=fill,outline=line,width=3)
    return L
v=im((.035,.035,.043),np.maximum(ring(0,26),0)); v.alpha_composite(im((.27,.27,.30),np.maximum(ring(0,2),ring(25,2)))); v.alpha_composite(corners((14,14,17,255),(74,74,82,255))); al=np.asarray(v.getchannel('A'),np.float32)/255*CARD; v.putalpha(Image.fromarray((al*255).astype(np.uint8)))
save('vil',v)
t=np.maximum(np.asarray(corners((0,0,0,0),(255,255,255,255)).getchannel('A'),np.float32)/255,ring(25,2)); save('viltrim',im((1,1,1),(np.maximum(t,soft(t,9)*1.3)*CARD).clip(0,1)))
# a piece of a painting: a thin gold line, so that nine of them side by side are one picture
g=im((0,0,0),words(.60,.75,.84)); g.alpha_composite(im((.89,.68,.30),ring(0,8,22))); g.alpha_composite(im((.22,.13,.04),ring(8,2,22))); al=np.asarray(g.getchannel('A'),np.float32)/255*CARD; g.putalpha(Image.fromarray((al*255).astype(np.uint8))); save('mur',g)
# the starry foil of an old print: it repeats, 256 by 256
n=256; yy,xx=np.mgrid[:n,:n].astype(np.float32); st=np.zeros((n,n),np.float32); q=np.random.default_rng(11)
for _ in range(34):
    dx=(xx-q.uniform(0,n)+n/2)%n-n/2; dy=(yy-q.uniform(0,n)+n/2)%n-n/2; r=q.uniform(9,24); st+=np.exp(-np.abs(dx*dy)/9)*np.exp(-(dx*dx+dy*dy)/(r*r))
hue=np.stack([.5+.5*np.sin((xx+yy)*2*math.pi/n*2+o) for o in (0,2.1,4.2)],-1); Image.fromarray(((st.clip(0,1)[...,None]*.95+.16)*hue*255).clip(0,255).astype(np.uint8)).save(O+'stars.png')
# mounts and beasts: saddle leather, stitched, with brass corners; the trim is a dyed strap inside the stitches
def lit(m,r=3):          # light from the upper left over a shape
    q=soft(m,r); gy,gx=np.gradient(q); return np.clip((gx+gy)*r*1.6,-1,1)
g3,g4=noise(21,5),noise(22,38); B0=ring(0,30); l=lit(B0,4); co=np.array((.36,.215,.115),np.float32)*(.72+.30*g3+.34*g4)[...,None]*(1+.55*l)[...,None]
st=np.zeros((H,W),np.float32); L=Image.new('L',(W,H)); d=ImageDraw.Draw(L)
for e in (6,24):
    for x in range(e+22,W-e-22,17): d.line([(x,e),(x+9,e)],fill=255,width=3); d.line([(x,H-1-e),(x+9,H-1-e)],fill=255,width=3)
    for y in range(e+22,H-e-22,17): d.line([(e,y),(e,y+9)],fill=255,width=3); d.line([(W-1-e,y),(W-1-e,y+9)],fill=255,width=3)
st=np.asarray(L,np.float32)/255; sh=np.roll(st,(2,2),(0,1)); co=co*(1-.6*sh[...,None]); co=co*(1-st[...,None])+np.array((.88,.76,.52))*st[...,None]; f=im(co,B0)
def plates(draw,base,dark):
    L=Image.new('L',(W*2,H*2)); d=ImageDraw.Draw(L)
    for sx in (0,1):
        for sy in (0,1): draw(d,lambda x,y:((W-x if sx else x)*2,(H-y if sy else y)*2))
    m=np.asarray(L.resize((W,H),Image.LANCZOS),np.float32)/255*CARD; k=lit(m,3); c=np.array(base,np.float32)*(.86+.2*g3)[...,None]*(1+.75*k)[...,None]; e=np.clip(soft(m,1.5)*2-1,0,1); c=c*(.35+.65*e)[...,None]; return im(c,m),m
def brass(d,p):
    d.polygon([p(0,0),p(92,0),p(80,30),p(38,38),p(30,80),p(0,92)],fill=255)
bq,bm=plates(brass,(.86,.62,.26),None); f.alpha_composite(bq); d=ImageDraw.Draw(f)
for x,y in ((17,17),(66,14),(14,66)):
    for X0,Y0 in ((x,y),(W-x,y),(x,H-y),(W-x,H-y)): d.ellipse([X0-6,Y0-6,X0+6,Y0+6],fill=(74,46,16,255)); d.ellipse([X0-5,Y0-6,X0+3,Y0+2],fill=(255,232,168,255))
al=np.asarray(f.getchannel('A'),np.float32)/255*CARD; f.putalpha(Image.fromarray((al*255).astype(np.uint8))); save('ride',f)
save('ridetrim',im((.72+.4*lit(ring(10,10),2))[...,None]*np.ones(3)*(.8+.25*g3)[...,None],ring(10,10)*(1-bm)))
# dragonflights: rows of scales that take the flight's colour, dark claws at the corners
sc_=Image.new('RGBA',(W*2,H*2)); d=ImageDraw.Draw(sc_); S0=26; rows=[]
for j,y in enumerate(range(-S0,H*2+S0*2,int(S0*.9))):
    for i in range(-1,W*2//S0//2+2): rows.append((i*S0*2+(j%2)*S0,y))
for x,y in rows[::-1]:      # (from the foot up, so each scale lies on the one below it)
    for q,v in ((0,52),(3,150),(8,190),(13,226)): d.ellipse([x-S0+q,y-S0+q,x+S0-q,y+S0*1.5-q*1.6],fill=(v,v,v,255))
sm=np.asarray(sc_.convert('L').resize((W,H),Image.LANCZOS),np.float32)/255; R0=ring(0,30); rd=1+.5*lit(R0,6); E=np.clip(ring(0,3)+ring(27,3),0,1)
save('drg',im((.05,.045,.05),np.maximum(R0,0)))
def claws(d,p):
    d.polygon([p(0,0),p(118,0),p(96,14),p(58,24),p(40,40),p(24,58),p(14,96),p(0,118)],fill=255)
    for a in ((58,20,92,66),(20,58,66,92),(36,36,86,86)): d.polygon([p(a[0]-9,a[1]+5),p(a[0]+9,a[1]-9),p(a[2],a[3])],fill=255)
cq,cm=plates(claws,(.30,.27,.27),None); F0=Image.open(O+'frame-drg.png'); T0=im((sm*rd*(1-E*.75))[...,None]*np.ones(3),R0*(1-cm)); F0.alpha_composite(cq); save('drg',F0); save('drgtrim',T0)
# relics: carved gold, a dark channel in it, and runes in the channel that glow in the relic's colour
G0=ring(0,30); ch=ring(9,13); gold=np.array((.80,.58,.24),np.float32)*(.8+.22*g3+.16*g4)[...,None]*(1+.8*(lit(G0,3)-.9*lit(ch,2)))[...,None]; gold=gold*(1-ch[...,None])+np.array((.07,.05,.07))*ch[...,None]
f=im(gold,G0)
def crest(d,p): d.polygon([p(0,0),p(72,0),p(60,20),p(44,26),p(52,44),p(44,52),p(26,44),p(20,60),p(0,72)],fill=255)
kq,km=plates(crest,(.95,.70,.30),None); f.alpha_composite(kq); al=np.asarray(f.getchannel('A'),np.float32)/255*CARD; f.putalpha(Image.fromarray((al*255).astype(np.uint8))); save('rel',f)
L=Image.new('L',(W,H)); d=ImageDraw.Draw(L); rng=np.random.default_rng(17)
def rune(x,y):
    q=[(x-3,y-5),(x+3,y-5),(x-3,y),(x+3,y),(x-3,y+5),(x+3,y+5)]; o=rng.permutation(6)[:4]; d.line([q[i] for i in o],fill=255,width=2)
for x in range(90,W-80,24): rune(x,15); rune(x,H-16)
for y in range(90,H-80,24): rune(15,y); rune(W-16,y)
t=np.asarray(L,np.float32)/255*(1-km); g=np.maximum(np.maximum(t,ring(29,2)*.55),soft(t,5)*1.4); save('reltrim',im((1,1,1),np.clip(g,0,1)*CARD))
# what drifts up over a dragon: sparks, 256 by 256, repeating
n=256; yy,xx=np.mgrid[:n,:n].astype(np.float32); e=np.zeros((n,n),np.float32); q=np.random.default_rng(23)
for _ in range(46):
    x0,y0,r,s_=q.uniform(0,n),q.uniform(0,n),q.uniform(.9,2.6),q.uniform(1,2.4); dx=(xx-x0+n/2)%n-n/2; dy=(yy-y0+n/2)%n-n/2; dd=np.hypot(dx,dy/s_); e+=(np.exp(-(dd/r)**2)+.22*np.exp(-(dd/(r*4))**2))*q.uniform(.4,1)
Image.fromarray((np.repeat(e.clip(0,1)[...,None],3,-1)*255).astype(np.uint8)).save(O+'embers.png')
K=['sec','sectrim','alt','old','oldtrim','hero','vil','viltrim','mur','ride','ridetrim','drg','drgtrim','rel','reltrim']; S=Image.new('RGB',(5*230,3*325),(70,110,90))
for i,k in enumerate(K): f=Image.open(O+'frame-%s.png'%k).resize((224,314),Image.LANCZOS); S.paste(f,(i%5*230+3,i//5*325+5),f)
S.save(O+'sheet-frames.png')
