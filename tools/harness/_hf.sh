cd /mnt/c/Users/nickf/Documents/RetGear
C=${1:-HUNTER}
HITCHSIM=1 STUTTER=1 STUTTER_K=60 timeout 580 lua5.1 tools/harness/run.lua --check-one tools/harness/checks/hitchsim.lua --name hitchsim-$C --phase run > /tmp/hf-$C.txt 2>&1
grep -a 'frames over' /tmp/hf-$C.txt
awk '/worst frames/{f=1} /frames over/{f=0} f' /tmp/hf-$C.txt | grep -a -A3 '\[pull [0-9]* fight\]$' | cut -c1-170 | head -30
