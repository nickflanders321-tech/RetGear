cd /mnt/c/Users/nickf/Documents/RetGear
TOOLTIPSIM=1 timeout 580 lua5.1 tools/harness/run.lua --check-one tools/harness/checks/tooltipsim.lua --name tooltipsim --phase run 2>&1 | grep -a -E "TOOLTIP|rror|FAIL" | head -30
