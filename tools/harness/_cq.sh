cd /mnt/c/Users/nickf/Documents/RetGear
COMBATSIM=1 COMBATSIM_QUIET=1 STUTTER=1 STUTTER_GARBAGE=1 timeout 580 lua5.1 tools/harness/run.lua --check-one tools/harness/checks/combatsim.lua --name combatsim-$1 --phase run > /tmp/cq-$1.txt 2>&1
grep -a -n 'most garbage' /tmp/cq-$1.txt | head -2
awk '/most garbage/{f=1} f' /tmp/cq-$1.txt | cut -c1-200 | head -${2:-40}
