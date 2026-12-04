#!/bin/sh
# Waypath+ performance and layout tools (README.md beside this file). Run in WSL (or any Linux) with lua5.1:
#
#   sh tools/perf/run.sh scene OUT.txt [LEVEL]                     who costs time and garbage, scene by scene
#   sh tools/perf/run.sh load OUT.txt                              each file's load time and memory, and the login
#   sh tools/perf/run.sh overflow OUT.txt [LEVEL] [CLASS] [TEXT SIZE] [RACE]   text outside its box, page by page
#
# Options for scene, as environment variables: PERF_SAMPLE=1 (which functions the time goes to), PERF_CALLS=1 (every
# RG function counted and timed), PERF_ONLY="looting" (only the scenes whose name has this in it).
#
# From Windows: wsl -d Ubuntu --cd /mnt/c/Users/<you>/RetGear -- sh tools/perf/run.sh scene /mnt/c/.../perf.txt
# A repo on a Windows drive (/mnt/...) is run from a copy on WSL's own disk (~/.cache/waypath-perf), as tools/test.sh
# does: reading through /mnt is several times slower. OUT is written where you say (give a full path).
set -u
MODE=${1:-}
OUT=${2:-}
case "$MODE" in scene|load|overflow) ;; *) echo "usage: sh tools/perf/run.sh scene|load|overflow OUT.txt [...]"; exit 2 ;; esac
[ -n "$OUT" ] || { echo "say where to write the report: sh tools/perf/run.sh $MODE OUT.txt"; exit 2; }
case "$OUT" in /*) ;; *) OUT=$(pwd)/$OUT ;; esac
SRC=$(cd "$(dirname "$0")/../.." && pwd)
case "$SRC" in
  /mnt/*)
    DIR=${WAYPATH_PERF_DIR:-$HOME/.cache/waypath-perf}
    mkdir -p "$DIR"
    rsync -a --delete --exclude .git --exclude tools/harness/.cache/game --exclude .test-logs "$SRC/" "$DIR/" || exit 2
    ;;
  *) DIR=$SRC ;;
esac
cd "$DIR" || exit 2
case "$MODE" in
  scene)
    # The bot levels the character once; the game is saved there (its saved variables and the simulated world) and
    # every later run starts from it, so a measurement takes half a minute, not the bot's minutes. PERF_FRESH=1
    # levels it again (after a change to the route or to what is saved).
    LEVEL=${3:-24}
    STATE=${WAYPATH_PERF_STATE:-$HOME/.cache/waypath-perf-state}
    mkdir -p "$STATE"
    KEY="$STATE/${PERF_RACE:-Orc}-${PERF_CLASS:-MAGE}-$LEVEL"
    if [ -n "${PERF_FRESH:-}" ] || [ ! -f "$KEY-sv.lua" ] || [ ! -f "$KEY-world.lua" ]; then
      PERF_SAVE=1 PERF_OUT="$OUT" PERF_LEVEL=$LEVEL lua5.1 tools/harness/run.lua --check-one tools/perf/scene.lua --name perf --phase run \
        --save-sv "$KEY-sv.lua" --save-world "$KEY-world.lua" 2>&1 | grep -v "^CHECK" | tail -4
    fi
    PERF_OUT="$OUT" PERF_LEVEL=$LEVEL lua5.1 tools/harness/run.lua --check-one tools/perf/scene.lua --name perf --phase reload \
      --sv "$KEY-sv.lua" --world "$KEY-world.lua" 2>&1 | tail -6
    ;;
  load)
    lua5.1 tools/perf/load.lua "$OUT" --login-only --race Orc --class MAGE --level 30 2>&1 | tail -3
    ;;
  overflow)
    OVERFLOW_OUT="$OUT" OVERFLOW_LEVEL=${3:-24} OVERFLOW_CLASS=${4:-MAGE} OVERFLOW_TS=${5:-} OVERFLOW_RACE=${6:-Orc} \
      lua5.1 tools/harness/run.lua --check-one tools/perf/overflow.lua --name overflow --phase run --screen 2560x1440 --ui-scale 0.64 2>&1 | tail -6
    ;;
esac
echo "report: $OUT"
