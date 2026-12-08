cd /mnt/c/Users/nickf/Documents/RetGear
M=$HOME/shots/media/fish; rm -rf $M; mkdir -p $M
lua5.1 tools/harness/run.lua --shoot tools/render/scenes/fishhud.lua --out $M --play --race Orc --class WARRIOR --level 30 --dt 0.2 2>&1 | grep -a -E "^fishhud|rror|stack|\.lua:[0-9]+:" | head -8
cat $M/hudpos.txt
