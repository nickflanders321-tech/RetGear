cd /mnt/c/Users/nickf/Documents/RetGear
HITCHSIM=1 STUTTER=1 STUTTER_K=60 STUTTER_LABEL="$1" timeout 580 lua5.1 tools/harness/run.lua --check-one tools/harness/checks/hitchsim.lua --name hitchsim-OW --phase run > /tmp/ow2.txt 2>&1
awk '/hottest lines of the calls/{f=1} /most instructions in all/{f=0} f' /tmp/ow2.txt | cut -c1-170 | head -${2:-30}
