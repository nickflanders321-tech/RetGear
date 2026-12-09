#!/bin/sh
# Routes/ZoneLists.lua: the Ordered Guide's planned order of zones for each race and class (RG.TRY.list, Smart.lua;
# tools/harness/README.md, "Zone by zone"). For each character:
#   1. the guide plays to 60 by the zone ranking (--try list=off) with every XP gain at 90%, so its tape has a tenth
#      more quests than 60 takes (~8 min)
#   2. zones.py searches for the list of zones that is 60 soonest on that tape and has the bot replay it; what the
#      world refuses is learned and it's planned again (10 to 40 min, by how many are planned at once)
#   3. visits.py writes the plan's zones (with the level it came to each at) and its quests (with the levels it took
#      and first worked on each at) from the replay's own tape
# then lists.py writes them all into Routes/ZoneLists.lua.
#
#   sh tools/harness/weave/lists.sh OUTDIR                       # every race and class (90 characters: hours)
#   CHARS="Orc:MAGE Human:WARRIOR" sh tools/harness/weave/lists.sh OUTDIR    # these (Race:CLASS, or Race:CLASS:Side)
#   WRITE=0 ...                                                  # plans only, Routes/ZoneLists.lua left as it is
#
# A character whose plan is already in OUTDIR (its .zones and .quests) is kept: REDO=1 plans it again. ROUNDS (50):
# the search's rounds. From a repo on a Windows drive (/mnt/...) it all runs from a copy on WSL's own disk, as
# measure.sh does, and Routes/ZoneLists.lua is written back to the repo.
# To check the result: `sh tools/harness/weave/measure.sh DIR "ranking|--try list=off|" "list||"` and summary.py.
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
[ $# -ge 1 ] || { echo "usage: sh tools/harness/weave/lists.sh OUTDIR"; exit 2; }
OUT=$1
mkdir -p "$OUT"
CLASSES="WARRIOR PALADIN HUNTER ROGUE PRIEST SHAMAN MAGE WARLOCK DRUID"
if [ -z "${CHARS:-}" ]; then
  CHARS=""
  for r in Human Dwarf NightElf Gnome Skyborne:Alliance Orc Troll Tauren Undead Skyborne:Horde; do
    for c in $CLASSES; do
      case "$r" in *:*) CHARS="$CHARS ${r%%:*}:$c:${r#*:}" ;; *) CHARS="$CHARS $r:$c" ;; esac
    done
  done
fi
MAXJ=${MAXJ:-$(nproc 2>/dev/null || echo 8)}
ROUNDS=${ROUNDS:-50}
DATE=${DATE:-2027-03-20}   # (the day the runs begin on: one with no holiday, so a plan has no holiday's quests; measure.sh's too)
# how many characters there are to plan, and so how many processes each search gets
todo=""
for ch in $CHARS; do
  race=$(echo "$ch" | cut -d: -f1); class=$(echo "$ch" | cut -d: -f2); side=$(echo "$ch" | cut -d: -f3)
  name="$race$side-$class"
  if [ -s "$OUT/$name.zones" ] && [ -s "$OUT/$name.quests" ] && [ -z "${REDO:-}" ]; then continue; fi
  todo="$todo $ch"
done
n=$(echo $todo | wc -w)
if [ "$n" -gt 0 ]; then
  jobs=$((MAXJ / n)); [ "$jobs" -lt 1 ] && jobs=1
  atonce=$((MAXJ / jobs))
  echo "$n characters to plan, $atonce at once, $jobs processes a search"
  k=0
  for ch in $todo; do
    race=$(echo "$ch" | cut -d: -f1); class=$(echo "$ch" | cut -d: -f2); side=$(echo "$ch" | cut -d: -f3)
    name="$race$side-$class"
    (
      lua5.1 tools/harness/run.lua --play --card --levels --until-level 60 --race $race --class $class ${side:+--faction $side} --verbose \
        --date $DATE --try list=off --model xpScale=0.9 --tape "$OUT/$name.s90.tape" > "$OUT/$name.s90.log" 2>&1
      rm -f "$OUT/$name.learn"
      python3 tools/harness/weave/zones.py "$OUT/$name.s90.tape" --learn "$OUT/$name.learn" --search $ROUNDS --kicks 1 --repair 3 --jobs $jobs \
        --report 0 --compare 0 --out "$OUT/$name.plan.tape" --verify 1 > "$OUT/$name.plan.out" 2>&1
      if grep -q "level 60 at the end" "$OUT/$name.plan.out"; then
        python3 tools/harness/weave/visits.py "$OUT/$name.plan.tape.re" --zones-out "$OUT/$name.zones" --quests-out "$OUT/$name.quests" > /dev/null
      else echo "$name: no plan that reaches 60 (see $OUT/$name.plan.out)"; fi
    ) &
    k=$((k + 1))
    if [ $((k % atonce)) = 0 ]; then wait; fi
  done
  wait
fi
for f in "$OUT"/*.plan.out; do
  [ -e "$f" ] || continue
  echo "$(basename "$f" .plan.out): $(grep "bot's replay" "$f" | tail -1 | cut -c1-110)"
done
if [ "${WRITE:-1}" != 0 ]; then
  python3 tools/harness/weave/lists.py "$OUT" --out Routes/ZoneLists.lua ${SAME:+--same "$SAME"} || exit 1
  [ "$DIR" != "$SRC" ] && cp Routes/ZoneLists.lua "$SRC/Routes/ZoneLists.lua"
fi
