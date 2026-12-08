cd /mnt/c/Users/nickf/Documents/RetGear
M=$HOME/shots/media/fish
python3 tools/render/lakebg.py $M/lake.png
n=0
for j in $M/film-fish-*.json; do
  python3 tools/render/render.py $j -o ${j%.json}.png --scale 2 --crop 760,90,1160,390 --bg $M/lake.png >/dev/null 2>&1
  n=$((n+1))
done
echo rendered $n
python3 - <<PY
from PIL import Image
im=Image.open("$M/film-fish-060.png"); print(im.size)
im.convert("RGB").save("/mnt/c/Users/nickf/Documents/RetGear/tools/harness/.cache/cf/fh60.png")
PY
