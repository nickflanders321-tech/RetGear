#!/bin/sh
# Rebuilds CityWalk.lua (the arrow's routes in the cities built in layers) from an installed Shortest Path Forever.
# Usage, from the repo root: sh tools/nav/cities.sh <ShortestPathForever folder> <its commit or version>
set -e
[ -n "$2" ] || { echo "usage: sh tools/nav/cities.sh <ShortestPathForever folder> <commit or version>"; exit 1; }
python3 tools/nav/cities.py "$1"
lua5.1 tools/nav/cities.lua "$1" "$2" CityWalk.lua
