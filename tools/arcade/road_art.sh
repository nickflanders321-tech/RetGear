#!/bin/sh
# paints the road cards' pictures (all, or the names given), four at a time, and a sheet of them to look at: road/sheet-N.png
cd "$(dirname "$0")/../.." || exit 1
for k in 0 1 2 3; do nice -n 15 python3 -W ignore tools/arcade/road_art.py $k 4 "$@" 2>&1 | grep -vi "warn\|machar\|dtype" & done; wait
python3 -W ignore tools/arcade/road.py sheet "$@"
