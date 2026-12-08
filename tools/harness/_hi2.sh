cd /mnt/c/Users/nickf/Documents/RetGear
M=$HOME/shots/media; H=$HOME/shots/hi2; mkdir -p $H
for t in 3 2 7 4; do for f in 1 2 3 4; do python3 tools/render/render.py $M/finishes/tier$t-fin$f.json -o $H/t$t-f$f.png --scale 2 >/dev/null 2>&1; done; done
python3 tools/render/render.py $M/stage/mythic-prismatic.json -o $H/mythic-big.png --scale 2 >/dev/null 2>&1
python3 tools/render/render.py $M/stage/reserve.json -o $H/reserve.png --scale 2 >/dev/null 2>&1
python3 tools/render/render.py $M/stage/pack-turned.json -o $H/pack-turned.png --scale 2 >/dev/null 2>&1
python3 tools/render/render.py $M/stage/today-meter.json -o $H/meter.png --scale 2 >/dev/null 2>&1
ls $H
python3 -c "
from PIL import Image
for n in ['reserve','pack-turned','meter']:
    i=Image.open('$H/%s.png'%n).convert('RGB'); i.thumbnail((900,520)); i.save('/mnt/c/Users/nickf/Documents/RetGear/tools/harness/.cache/cf/s_%s.png'%n)
"
