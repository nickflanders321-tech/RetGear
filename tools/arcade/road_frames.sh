#!/bin/sh
# the road cards' frames (run from Git Bash: Chrome is a Windows program): tools/harness/.cache/road/frame-*.png
cd "$(dirname "$0")/../.." || exit 1
R=tools/harness/.cache/road
wsl python3 tools/arcade/road_frames.py html
for n in b w t; do "/c/Program Files/Google/Chrome/Application/chrome.exe" --headless=new --disable-gpu --allow-file-access-from-files --user-data-dir="$TEMP/waypath-shot2" --window-size=4844,3848 --hide-scrollbars --screenshot="$(cygpath -w "$PWD/$R/frames-$n.png")" "file:///$(cygpath -m "$PWD")/$R/frames-$n.html" >/dev/null 2>&1; done
wsl python3 tools/arcade/road_frames.py cut
