#!/bin/sh
# The Ordered Guide's dungeons, measured: the route bot to 60 by the step card for 16 characters (8 of each side, two
# classes a race), one run for each config, side by side. A run takes about ten minutes, as many at once as there are
# processors. tools/harness/README.md, "Measuring the dungeons", says how to read what comes out.
#
#   sh tools/harness/weave/measure.sh OUTDIR "name|flags|side" ...
#
#   name   the config's name: its logs are OUTDIR/<name>.<Race>-<CLASS>.log
#   flags  what run.lua gets on top of --play --card --levels --until-level 60 --verbose
#   side   A or H: the config is for that side's characters only (give a config once a side when its flags differ:
#          the dungeons of --dungeon-only do); empty: all sixteen
#
#   sh tools/harness/weave/measure.sh ~/weave "base|--no-dungeons|" "on|--dungeons|"
#   python3 tools/harness/weave/summary.py ~/weave base on        # hours to 60, each config against the first
#   python3 tools/harness/weave/ledger.py ~/weave base on         # each dungeon: what it took and gave
#   python3 tools/harness/weave/errands.py ~/weave base on        # each dungeon quest: its trips and its XP
#
# A run whose log is already there is kept (REDO=1 runs it again), so a base run is made once. From a repo on a Windows
# drive (/mnt/...) the bots run from a copy on WSL's own disk (~/.cache/waypath-weave, or $WAYPATH_WEAVE_DIR), as
# tools/test.sh does: reading through /mnt is much slower. ALLY / HORDE: other characters ("Race:CLASS ...").
set -u
SRC=$(cd "$(dirname "$0")/../../.." && pwd)
case "$SRC" in
  /mnt/*)
    DIR=${WAYPATH_WEAVE_DIR:-$HOME/.cache/waypath-weave}
    mkdir -p "$DIR"
    rsync -a --delete --exclude .git --exclude tools/harness/.cache/game --exclude .test-logs "$SRC/" "$DIR/" || exit 2
    ;;
  *) DIR=$SRC ;;
esac
cd "$DIR" || exit 2
[ $# -ge 2 ] || { echo "usage: sh tools/harness/weave/measure.sh OUTDIR \"name|flags|side\" ..."; exit 2; }
OUT=$1; shift
mkdir -p "$OUT"
ALLY=${ALLY:-"Human:MAGE Human:WARRIOR Dwarf:WARRIOR Dwarf:HUNTER NightElf:HUNTER NightElf:DRUID Gnome:WARLOCK Gnome:MAGE"}
HORDE=${HORDE:-"Orc:MAGE Orc:WARRIOR Undead:PRIEST Undead:WARLOCK Tauren:WARRIOR Tauren:DRUID Troll:HUNTER Troll:SHAMAN"}
MAXJ=${MAXJ:-$(nproc 2>/dev/null || echo 8)}
# (the day every run begins on: holiday quests and the Darkmoon Faire go by the date, and a run begun another day came
# out an hour or two apart. A day with no holiday; DATE=... for another)
DATE=${DATE:-2027-03-20}
n=0
for cfg in "$@"; do
  name=$(echo "$cfg" | cut -d'|' -f1); flags=$(echo "$cfg" | cut -d'|' -f2); side=$(echo "$cfg" | cut -d'|' -f3)
  case "$side" in A) chars=$ALLY ;; H) chars=$HORDE ;; *) chars="$ALLY $HORDE" ;; esac
  for ch in $chars; do
    race=${ch%%:*}; class=${ch#*:}
    f="$OUT/$name.$race-$class.log"
    if [ -s "$f" ] && grep -q "^Played from" "$f" && [ -z "${REDO:-}" ]; then continue; fi
    # (eval: the flags may hold a quoted list, --dungeon-only "Zul'Farrak,Maraudon")
    ( eval lua5.1 tools/harness/run.lua --play --card --levels --until-level 60 --race $race --class $class --verbose --date $DATE $flags > "$f" 2>&1 ) &
    n=$((n + 1))
    if [ $((n % MAXJ)) = 0 ]; then wait; fi
  done
done
wait
echo "$n runs, logs in $OUT"
