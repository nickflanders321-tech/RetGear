cd /mnt/c/Users/nickf/Documents/RetGear
U=$HOME/shots/ui/horde20; H=$HOME/shots/hi; mkdir -p $H
for n in main-route main-plan main-dungeons main-flights main-prof main-cards main-fish main-gold main-raid main-attune main-guide main-spec tracker-guide tracker-log tracker-prof tracker-dungeon tracker-gear; do
  [ -f $U/$n.json ] && python3 tools/render/render.py $U/$n.json -o $H/$n.png --scale 2 >/dev/null 2>&1
done
python3 - <<PY
from PIL import Image
import glob,os
H=os.path.expanduser("~/shots/hi")
D="/mnt/c/Users/nickf/Documents/RetGear/tools/harness/.cache/cf"
fs=sorted(glob.glob(H+"/main-*.png"))
print([os.path.basename(f) for f in fs])
ims=[]
for f in fs:
    i=Image.open(f).convert("RGB").crop((760,200,3800,2060)); i.thumbnail((640,400)); ims.append(i)
cols=4; rows=(len(ims)+cols-1)//cols
s=Image.new("RGB",(640*cols,400*rows))
for k,i in enumerate(ims): s.paste(i,((k%cols)*640,(k//cols)*400))
s.save(D+"/hi.png")
PY
