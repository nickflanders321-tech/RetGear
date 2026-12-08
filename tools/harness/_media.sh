cd /mnt/c/Users/nickf/Documents/RetGear
M=~/shots/media; mkdir -p $M
mkdir -p $M/anim; lua5.1 tools/harness/run.lua --shoot tools/render/scenes/anim.lua --out $M/anim --dt 0.1 > $M/anim.log 2>&1 && python3 tools/render/render.py $M/anim >> $M/anim.log 2>&1
mkdir -p $M/finishes; lua5.1 tools/harness/run.lua --shoot tools/render/scenes/finishes.lua --out $M/finishes > $M/fin.log 2>&1 && python3 tools/render/render.py $M/finishes >> $M/fin.log 2>&1
mkdir -p $M/stage; lua5.1 tools/harness/run.lua --shoot tools/render/scenes/stage.lua --out $M/stage > $M/stage.log 2>&1 && python3 tools/render/render.py $M/stage >> $M/stage.log 2>&1
mkdir -p $M/vault; lua5.1 tools/harness/run.lua --shoot tools/render/scenes/vault.lua --out $M/vault > $M/vault.log 2>&1 && python3 tools/render/render.py $M/vault >> $M/vault.log 2>&1
echo done > $M/ALLDONE
