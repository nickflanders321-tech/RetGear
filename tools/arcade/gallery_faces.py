"""Two faces the models do not give: a high elf with her eyes open, and a prince with long fair hair. Drawn over the finished figures of
gallery_art.py, in the measure of a piece of 200 x 200 pixels round the head, 3.7 times as large."""
import numpy as np
from PIL import Image,ImageDraw,ImageFilter
def over(im,draw,z,ox,oy,s=3.7,blur=0,mask=None):   # draw in the magnified crop's own measure (740 for 200 px)
    L=Image.new('RGBA',(int(200*s*2),int(200*s*2))); draw(ImageDraw.Draw(L)); 
    if blur: L=L.filter(ImageFilter.GaussianBlur(blur*2))
    L=L.resize((200,200),Image.LANCZOS); F=Image.new('RGBA',im.size); F.paste(L,(ox,oy)); return F
P=lambda pts:[(x*2,y*2) for x,y in pts]
def eyes(im):
    def d(q):
        M=Image.new('RGBA',(1480,1480)); 
        for pts,ir,lash in (([(300,376),(308,362),(326,355),(344,360),(356,373),(338,383),(316,385)],(327,366),[(296,374),(307,359),(326,352),(345,357),(358,373)]),
                            ([(434,357),(452,343),(476,333),(504,331),(523,335),(506,354),(476,365),(450,364)],(478,347),[(430,357),(451,340),(475,330),(505,328),(528,333)])):
            m=Image.new('L',(1480,1480)); ImageDraw.Draw(m).polygon(P(pts),fill=255); E=Image.new('RGBA',(1480,1480),(196,218,232,255)); e=ImageDraw.Draw(E); x,y=ir
            e.ellipse([2*x-32,2*y-36,2*x+32,2*y+36],fill=(52,132,196,255)); e.ellipse([2*x-20,2*y-20,2*x+20,2*y+24],fill=(140,216,250,255)); e.ellipse([2*x-9,2*y-11,2*x+9,2*y+11],fill=(16,40,72,255)); e.ellipse([2*x-18,2*y-18,2*x-7,2*y-7],fill=(255,255,255,255)); q._image.paste(E,(0,0),m)
            q.line(P(lash),fill=(50,28,34,255),width=15,joint='curve')
    out=im.copy(); L=over(im,d,0,250,90); g=L.filter(ImageFilter.GaussianBlur(4)); a=np.asarray(g,np.float32).copy(); a[...,:3]=(120,205,255); a[...,3]*=.35; out.alpha_composite(Image.fromarray(a.astype(np.uint8),'RGBA')); out.alpha_composite(L); return out
def prince(im):
    A=np.asarray(im,np.float32)/255; yy,xx=np.mgrid[:im.height,:im.width]; cx=(xx-390)*3.7; cy=(yy-80)*3.7   # the head, in the crop's measure
    r,g,b=A[...,0],A[...,1],A[...,2]; hair=np.clip((r-b-.22)/.18,0,1)*(cy>80)*(cy<430)*(cx>340)*(cx<715)*np.clip((250-cy)/20+ (cx>600)*9+(cx<395)*9,0,1)*(~((cy>255)&(cx>400)&(cx<600)))
    v=A[...,:3].max(-1); fair=np.stack([v*1.12+.10,v*.98+.07,v*.70+.02],-1).clip(0,1); A=A.copy(); A[...,:3]=A[...,:3]*(1-hair[...,None]*.85)+fair*hair[...,None]*.85
    im=Image.fromarray((A*255).astype(np.uint8),'RGBA')
    A=np.asarray(im,np.float32)/255; A=A.copy(); r,b=A[...,0],A[...,2]; z=((cx>415)&(cx<585)&(cy>352)&(cy<505)); m=z*np.clip((r-b-.36)/.10,0,1); m=np.asarray(Image.fromarray((m*255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(.9)),np.float32)/255*z; lum=np.asarray(Image.fromarray((A[...,:3].mean(-1)*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(5)),np.float32)/255
    sk=np.array((.90,.66,.53))*(.62+.62*lum[...,None]); A[...,:3]=A[...,:3]*(1-m[...,None]*.92)+sk.clip(0,1)*m[...,None]*.92; im=Image.fromarray((A.clip(0,1)*255).astype(np.uint8),'RGBA')
    def mouth(q): q.line(P([(446,401),(484,395),(520,394),(546,399)]),fill=(124,66,54,255),width=9)
    im.alpha_composite(over(im,mouth,0,390,80,blur=1.2))
    rng=np.random.default_rng(4)
    def locks(side):
        def d(q):
            for i in range(26):
                t=i/25; 
                if side<0: x0,y0=372+t*22,190+t*30; x1,y1=330+t*62,520+rng.uniform(-30,40); mx=348+t*30
                else: x0,y0=640+t*62,170+t*50; x1,y1=632+t*104,560+rng.uniform(-40,40); mx=660+t*70
                k=rng.uniform(.62,1.0); c=(int(250*k),int(212*k),int(130*k),255); pts=[]
                for s in np.linspace(0,1,14): pts.append((2*((1-s)**2*x0+2*s*(1-s)*mx+s*s*x1),2*(y0+(y1-y0)*s)))
                wd=rng.uniform(10,18); [q.line(pts[i:i+2],fill=c,width=max(2,int(wd*(1 if i<8 else (13-i)/6))),joint='curve') for i in range(13)]
        return d
    back=over(im,locks(-1),0,390,80); back2=over(im,locks(1),0,390,80); o=Image.new('RGBA',im.size); o.alpha_composite(back); o.alpha_composite(im); 
    m=np.asarray(back2,np.float32).copy(); o.alpha_composite(Image.fromarray(m.astype(np.uint8),'RGBA')); return o
