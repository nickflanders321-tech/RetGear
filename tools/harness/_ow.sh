cd /mnt/c/Users/nickf/Documents/RetGear
HITCHSIM=1 STUTTER=1 STUTTER_K=${K:-60} timeout 580 lua5.1 tools/harness/run.lua --check-one tools/harness/checks/hitchsim.lua --name hitchsim-OW --phase run > /tmp/ow.txt 2>&1
grep -a -n 'frames over' /tmp/ow.txt
awk '/worst frames/{f=1} /frames over/{f=0} f' /tmp/ow.txt | grep -a -A3 '\[fight\|\[kill' | cut -c1-170 | head -${1:-60}
