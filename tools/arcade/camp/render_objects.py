import sys,os,numpy as np
sys.path.insert(0,'/home/claude/retgear/tools/render')
import model
class C:
    def read(self,fid):
        p='/tmp/cf/%d.bin'%fid
        return open(p,'rb').read() if os.path.exists(p) else None
model._casc=C()
model._data={'texfile':{}, 'extra':{}, 'display':{}}
model.CACHE='/tmp/cf/cache'
r=dict(model.camera_rules());r.update({'fit':'sphere','body':'bbox','camera_fixed_at_fit_size':False,'body_margin':1.0,'fov_mode':'vertical'});model._cam=r
import json;FAC=float(sys.argv[1]) if len(sys.argv)>1 else 0.6
from PIL import Image
objs={'Fishing Hut':529195,'Iron Oven':7455229,'Alchemy Laboratory':7455227,'Master Forge':7455228,'Arcane Forge':7455230,'Sewing Machine':7455234,'Loom':198338,'Molten Foundry':985150,'Trapper Workbench':7455225,'Plague Doctor':7455232,'Anarchists Workbench':7455231}
os.makedirs('/tmp/cf/out',exist_ok=True)
for n,f in objs.items():
    try:
        it={"zoom":0,"cam":1,"facing":FAC,"pos":[0,0,0],"scale":1,"r":[0,0,768,768],"log":[]}
        img=model.render(f,None,it,768,768,1.0)
        bg=np.zeros((768,768,3),np.float32)+0.15
        rgb=img[...,:3]*img[...,3:4]+bg*(1-img[...,3:4])
        rgba=np.dstack([np.clip(img[...,:3],0,1),np.clip(img[...,3:4],0,1)]);im=Image.fromarray((rgba*255).astype(np.uint8),'RGBA');bb=im.getchannel('A').point(lambda a:255 if a>40 else 0).getbbox()
        if bb: im=im.crop(bb)
        os.makedirs('/home/claude/retgear/tools/arcade/camp/models',exist_ok=True)
        im.save('/home/claude/retgear/tools/arcade/camp/models/%s.png'%n.replace(' ','_').replace("'",'').replace('?','').lower())
        print('ok',n, float(img[...,3].mean()))
    except Exception as e:
        print('ERR',n,repr(e)[:200])
