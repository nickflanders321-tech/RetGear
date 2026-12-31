#!/bin/sh
# Waypath+ tests in two tiers. Run in WSL (or any Linux) with lua5.1 and python3:
#
#   sh tools/test.sh quick   after each change (~1 min): syntax, the TOCs, the harness and every check, run side by
#                            side (the checks themselves run one per processor: ~10 s for all of them).
#   sh tools/test.sh full    before merging to main or releasing (~10 min, the route bots are the long part): quick,
#                            plus every check beside Questie, the harness self-test, the audits, and the route bot to
#                            level 60 by the step card for a Horde and an Alliance character, each on its planned
#                            order of zones and by the zone ranking.
#
# From Windows: wsl -d Ubuntu --cd /mnt/c/Users/brad-/RetGear -- sh tools/test.sh quick
#
# The parts run at the same time, each with its output in a log (.test-logs/ in the folder they ran in; the summary
# says where). A repo on a Windows drive (/mnt/...) is tested from a copy on WSL's own disk (~/.cache/waypath-test,
# or $WAYPATH_TEST_DIR): reading through /mnt makes every check about 2.5 times slower. Only what changed is copied,
# and never .git or the renderer's game files. Exits 1 when any part fails.
# Not in either tier: the guide comparison (tools/audit/compare_guides.sh, ~45 min) and the zone-by-zone bots
# (run.lua --play-zone), which you run for the zones you're working on.
set -u
TIER=${1:-quick}
case "$TIER" in quick|full) ;; *) echo "usage: sh tools/test.sh quick|full"; exit 2 ;; esac
SRC=$(cd "$(dirname "$0")/.." && pwd)
START=$(date +%s)

case "$SRC" in
  /mnt/*)
    DIR=${WAYPATH_TEST_DIR:-$HOME/.cache/waypath-test}
    mkdir -p "$DIR"
    rsync -a --delete --exclude .git --exclude tools/harness/.cache/game --exclude tools/harness/.cache/world --exclude tools/harness/.cache/testcopy --exclude tools/harness/.cache/t --exclude .test-logs "$SRC/" "$DIR/" || exit 2
    ;;
  *) DIR=$SRC ;;
esac
cd "$DIR" || exit 2
LOGS=$DIR/.test-logs
rm -rf "$LOGS"; mkdir -p "$LOGS"

# a part: its command in the background, its output in a log and its exit code beside it
PARTS=""
part() {
  name=$1; shift
  PARTS="$PARTS $name"
  ( "$@" > "$LOGS/$name.log" 2>&1; echo $? > "$LOGS/$name.rc" ) &
}
syntax() {
  bad=0
  for f in *.lua Classes/*.lua Races/*.lua Routes/*.lua Professions/*.lua; do
    lua5.1 -e "local f = assert(io.open('$f')):read('*a'); assert(loadstring(f, '$f'))" || bad=1
  done
  for t in *.toc; do
    grep -v '^#' "$t" | tr -d '\r' | sed 's#\\#/#g' | while read -r f; do
      [ -z "$f" ] || [ -f "$f" ] || { echo "missing $f (listed in $t)"; exit 1; }
    done || bad=1
  done
  cmp -s Waypath.toc Waypath_Forever.toc || { echo "Waypath.toc and Waypath_Forever.toc differ"; bad=1; }
  [ $bad = 0 ] && echo "PASS: every Lua file parses, every TOC file exists"
  return $bad
}
selftest() {
  # (it must fail: 3 Lua errors and 5 taint writes, the planted bugs in tools/harness/selftest/Bad.lua)
  lua5.1 tools/harness/run.lua --toc tools/harness/selftest/SelfTest.toc
  grep -q "^FAIL: 3 Lua error(s), .* 5 taint write(s)" "$LOGS/selftest.log" && echo "PASS: the planted bugs are all found" && return 0
  echo "the self-test should fail with 3 Lua errors and 5 taint writes"; return 1
}
art() { lua5.1 tools/arcade/audit_art.lua && python3 tools/arcade/audit_places_img.py; }

part syntax syntax
part harness lua5.1 tools/harness/run.lua
part checks lua5.1 tools/harness/run.lua --checks
if [ "$TIER" = full ]; then
  # (the route bots go by the step card, as a player follows the guide: on the planned order of zones, RG.TRY.list, and
  # by the zone ranking, which a character past its list or with none still gets. By the steps' own lines, as these
  # ran until 2026-12-09, the bot runs no dungeon, and the Horde's guide without them has nothing at 28 and 29.)
  part bot-horde lua5.1 tools/harness/run.lua --play --card --until-level 60 --race Orc --class MAGE
  part checks-questie lua5.1 tools/harness/run.lua --checks --questie
  part selftest selftest
  part audit lua5.1 tools/audit/audit.lua
  part art art
  part bot-alliance lua5.1 tools/harness/run.lua --play --card --until-level 60 --race Human --class MAGE
  part bot-horde-ranking lua5.1 tools/harness/run.lua --play --card --until-level 60 --race Orc --class MAGE --try list=off
  part bot-alliance-ranking lua5.1 tools/harness/run.lua --play --card --until-level 60 --race Human --class MAGE --try list=off
fi
wait

FAILED=0
echo "Waypath+ $TIER tests ($(($(date +%s) - START)) s, logs in $LOGS)"
for name in $PARTS; do
  rc=$(cat "$LOGS/$name.rc" 2>/dev/null || echo 1)
  # (the last line that says how it went: the harness's PASS/FAIL, the checks' count, the audit's total)
  last=$(grep -E "^(PASS|FAIL)|passed, .* failed|problems|missing|differ|error" "$LOGS/$name.log" | tail -1)
  if [ "$rc" = 0 ]; then printf '  ok    %-15s %s\n' "$name" "$last"
  else
    FAILED=1
    printf '  FAIL  %-15s %s\n' "$name" "$last"
    grep -E "^(FAIL|BROKEN)|^ +- " "$LOGS/$name.log" | head -20 | sed 's/^/          /'
  fi
done
[ "$TIER" = quick ] && echo "  (quick: no route bots, Questie checks or audits; run full before merging to main)"
exit $FAILED
