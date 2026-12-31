"""Media/Arcade/GalleryBurn.tga: the burning edge of a painting (ArcadeGalleryReveal.lua): char above, embers under it. Repeats from side to side."""
import os
import numpy as np
from PIL import Image
W,H=512,128; r=np.random.default_rng(11); x=np.arange(W)/W*2*np.pi*2      # (two of the same half: half of it is shown, sliding)
def wave(a,n): return sum(a/k**.8*np.sin(k*x+r.uniform(0,6.28)) for k in n)
top,mid,low=40+wave(4.5,(2,3,5,7,11,17,23)),62+wave(4,(1,3,4,7,9,15,21,33)),76+wave(6,(2,3,5,8,13,19,29))
y=np.mgrid[:H,:W][0].astype(np.float32); s=lambda v,w:np.clip(v/w+.5,0,1)
char=s(y-top,3)*s(mid-y,3); ember=np.exp(-((y-mid)/5)**2); flame=s(y-mid,3)*np.clip((low-y)/np.maximum(low-mid,4),0,1)
brown=np.exp(-((y-top)/12)**2)*(y<top)*.75
a=np.clip(char+ember+flame*.9+brown,0,1); C=lambda *c:np.array(c,np.float32)
p=char[...,None]*C(.07,.035,.02)+brown[...,None]*C(.22,.1,.03)*(1-char[...,None])+ember[...,None]*C(1,.78,.32)+flame[...,None]*C(1,.38,.06)
n=np.asarray(Image.fromarray(r.random((8,W//2)).astype(np.float32)).resize((W//2,H),Image.BILINEAR)); n=np.concatenate([n,n],1); p+=(char*(n>.72))[...,None]*C(.8,.25,.03)
im=np.dstack([np.clip(p/np.maximum(a,.05)[...,None],0,1),a]); im[:3]=0; im[-3:]=0
Image.fromarray((im*255+.5).astype(np.uint8),'RGBA').save(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','Media','Arcade','GalleryBurn.tga'),compression=None)
