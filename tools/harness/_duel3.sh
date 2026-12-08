cd /mnt/c/Users/nickf/Documents/RetGear
M=$HOME/shots/media/duel; rm -rf $M; mkdir -p $M
lua5.1 tools/harness/run.lua --shoot tools/render/scenes/duel.lua --out $M --dt 0.25 --turns 10 --seed 7 2>&1 | grep -a "^duel:"
python3 tools/render/render.py $M --crop 370,190,1550,890 2>&1 | tail -1
ls $M/*.png | wc -l
