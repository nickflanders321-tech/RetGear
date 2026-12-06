#!/bin/sh
# Build tools/harness/.cache/facts.lua (facts.py): each quest's XP and how many of each thing it asks for, each mob's
# level, rank and spawns, for the simulated world's clock. Downloads Polestar's forever-db the first time (as
# tools/watch/regenerate.sh does) and reads the cMaNGOS classic database when it's already there. Run from the repo root:
#   sh tools/harness/facts.sh [forever-db folder] [classic.sql]
set -e
C=tools/harness/.cache
mkdir -p "$C"
F="${1:-$C/ps/forever-db}"
if [ ! -s "$F/data/quest.jsonl" ]; then
  rm -rf "$C/ps"
  git clone -q --depth 1 --filter=blob:none --sparse https://github.com/fitzforge/polestar "$C/ps"
  git -C "$C/ps" sparse-checkout set forever-db
fi
S="${2:-$C/classic.sql}"
SQL=""; [ -s "$S" ] && SQL="--sql $S"
python3 tools/harness/facts.py "$F" "$C/facts.lua" $SQL
# the mobs inside each dungeon, for the bot's dungeon runs (the classic database only: the data keeps none inside)
if [ -s "$S" ]; then python3 tools/harness/dungeons.py "$S" "$C/dungeons.lua"; fi
