cd /mnt/c/Users/nickf/Documents/RetGear
M=$HOME/shots/media/rank; rm -rf $M; mkdir -p $M
lua5.1 tools/harness/run.lua --shoot tools/render/scenes/rankings.lua --out $M --play --race Human --class PALADIN --level 60 2>&1 | tail -5
python3 tools/render/render.py $M --scale 2 2>&1 | tail -2
python3 -c "
from PIL import Image
import os
M=os.path.expanduser('~/shots/media/rank')
for n in ('rank-chareveryone','rank-charguild'):
    Image.open(M+'/%s.png'%n).convert('RGB').resize((1280,720)).save('/mnt/c/Users/nickf/Documents/RetGear/tools/harness/.cache/cf/%s.png'%n)
"
