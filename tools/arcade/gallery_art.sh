#!/bin/sh
# paints the gallery cards' pictures, two at a time and at low priority: sh tools/arcade/gallery_art.sh [names or how they begin]
cd "$(dirname "$0")/../.." || exit 1
O=tools/harness/.cache/gallery; mkdir -p $O
for i in 0 1; do nice -n 15 python3 -W ignore tools/arcade/gallery_art.py $i 2 "$@" > $O/log$i.txt 2>&1 & done; wait; cat $O/log0.txt $O/log1.txt
