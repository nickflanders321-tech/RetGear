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
K=['sec','sectrim','alt','old','oldtrim','hero','vil','viltrim','mur']; S=Image.new('RGB',(5*230,2*325),(70,110,90))
for i,k in enumerate(K): f=Image.open(O+'frame-%s.png'%k).resize((224,314),Image.LANCZOS); S.paste(f,(i%5*230+3,i//5*325+5),f)
S.save(O+'sheet-frames.png')
