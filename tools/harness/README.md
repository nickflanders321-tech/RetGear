# tools/harness: run the add-on without the game

`run.lua` loads every file in `Waypath.toc`, in order, against a fake WoW client (`wow.lua`) and logs a
character in. It then drives everything it can reach (`drive.lua`):

1. Every event the add-on listens for, with plausible arguments. That includes addon-channel messages on every
   prefix the add-on registers (empty, nonsense and very long ones), the game's load-on-demand windows loading,
   and a combat start and end.
2. Every `/wp` command. They are found in the source and the docs on each run, so a new command is covered without
   a list to update. It reads the `/wp ...` phrases in help text, `README.md` and `FEATURES.md`, plus every word
   the slash handlers compare against. A word that isn't a command just prints the help.
3. After each command, every handler on whatever is on screen, once each. That covers left, right and
   shift-clicks, mouse-over, the mouse wheel, dragging, typing in edit boxes, sliders and hyperlinks. It then
   does the same for the windows those open, and so on.
4. The add-on's hooks on the game: its windows shown and hidden, tooltips, tooltip post-calls, and hooked
   functions.
5. Per-frame updates (`OnUpdate`) and timers, run continuously between all of these at 10 fps of game time.
6. The events again (now with windows open), then logout.

It reports:

- **Lua errors:** the file and line, and what was running (which event and frame, which timer and where it was
  started, which button), plus the `/wp` command or phase it happened in.
- **Errors the add-on caught itself:** anything new in `WaypathDB.errors`, the list behind `/wp errors`.
- **Taint risks:** a write to something the game owns. That means a game global (`CreateFrame = ...`), an API table
  (`C_Timer.After = ...`) or a field on a game frame (`GameTooltip.x = ...`). It also covers `SetScript` replacing a
  handler on a game frame, where `HookScript` should be used.
- **Errors swallowed by `pcall`:** listed, but not a failure. Some are deliberate, such as trying an API that
  may not exist. Others are a feature failing silently.

It exits 1 when it finds a Lua error, a caught error or a taint write, and 0 otherwise. A full run takes about
25 seconds.

## Running it

It needs Lua 5.1. On Windows, use WSL (`sudo apt install lua5.1` in Ubuntu). Run it from the repo root:

```sh
lua5.1 tools/harness/run.lua                                 # Undead Paladin, level 1, fresh install, everything
lua5.1 tools/harness/run.lua --race Human --class MAGE --level 12
lua5.1 tools/harness/run.lua --cmd "next,plan,arcade"        # just these commands (and what they open)
lua5.1 tools/harness/run.lua --login-only                    # just load and log in (a few seconds)
lua5.1 tools/harness/run.lua --coverage /tmp/cov.txt         # also: which lines never ran (slow, ~10 minutes)
```

| Option | Default | |
|---|---|---|
| `--class` | `PALADIN` | `WARRIOR PALADIN HUNTER ROGUE PRIEST SHAMAN MAGE WARLOCK DRUID` |
| `--race` | `Scourge` | `Orc Scourge Tauren Troll Human Dwarf NightElf Gnome Skyborne` (`Undead` also works) |
| `--faction` | the race's | Needed only for Skyborne, which exist on both sides |
| `--level` | `1` | |
| `--login-only` | | Skip the drive (steps 1 to 6) |
| `--cmd LIST` | | Run only these `/wp` commands (comma-separated), with no event sweep |
| `--coverage FILE` | | Write, for each file, the share of its lines of code that ran and the line numbers that never did |
| `--seconds` | `15` | How long after login to run timers before the drive starts |
| `--sv FILE` | none (fresh install) | Saved variables to log in with |
| `--save-sv FILE` | | Write `WaypathDB` out after the run |
| `--chat` | | Print what the add-on wrote to chat |
| `--verbose` | | Tracebacks, plus the globals and widget methods the harness doesn't model |
| `--questie` | | With a stand-in for Questie (below). With `--checks`, every check runs with it |

**A second login.** `--save-sv a.lua`, then `--sv a.lua`, is the next session with the first one's data.
`--sv` also reads a real `WTF/Account/<ACCOUNT>/SavedVariables/Waypath.lua`, so you can log in with a player's
actual saved data.

**Checking a change.** Run the commands that reach the code you changed (`--cmd`), or the whole thing. A
`--coverage` run shows whether the changed lines ran at all.

**Beside Questie (`--questie`).** Nearly every player runs Questie, and Waypath+ behaves differently beside it: it
lets go of its own objective spots for quests away from your level and asks Questie's database instead, steps back
from what Questie already shows, and keeps its tracker off Questie's. `questie.lua` is a stand-in that answers what
Waypath+ asks of Questie (`QuestieLoader:ImportModule("QuestieDB"/"ZoneDB")`, `Questie.db.profile`,
`Questie_BaseFrame`), from its own copy of `Objectives.lua`. Like the real one, its database answers nothing until
5 seconds after login. It isn't Questie: it doesn't catch Questie's own quirks, only Waypath+'s code beside it.
Run the checks both ways after a change to anything that reads Questie or objective spots:
`--checks` and `--checks --questie`. A check that needs Questie whatever the flag says has `questie = true`
(`checks/questie.lua`).

## Seeing it: scenes and pictures

`look.lua` gives every widget real layout (anchors, scale, text measured with the real fonts) and records how it's
drawn. `--shoot SCRIPT --out DIR` runs a scene script and writes what is on screen as a draw list, and
`tools/render/render.py` turns that into a PNG: the windows, the cards and the 3D models, from the local game
install. See `tools/render/README.md`.

## What a clean run means, and what it doesn't

A clean run means nothing the harness can reach throws a Lua error or writes to the game's things. It does
**not** mean the add-on works:

- The character is empty. Bags, quest log, gear, professions, auctions and mail are all empty, and `GetItemInfo`
  returns nothing. Code that only runs with real data isn't reached: the quest tracker, the Auction House, bags
  and mail are around 30 to 50% covered. The harness also checks that nothing crashes, not that the output is
  right.
- Positions are fake. Every map position is the middle of the map, so distances come out as 0 yd.
- Nothing is drawn unless you ask for it (`--shoot`, `tools/render`), so a plain run doesn't see layout bugs.
- An API the harness doesn't model answers generically: 0 for counts (`GetNum...`, `...Num...`, `...Count`,
  money and cost), false for `Is.../Can.../Has...`, nil otherwise. `--verbose` lists these. If the add-on starts
  using a new game function, add it to `wow.lua`. Either give it a real stub, or put its name in the `GENERIC` list
  if the generic answer is right. Names that are nil in the game at login (other add-ons, load-on-demand windows)
  go in the `ABSENT` list. Event arguments live in `PAYLOAD` in `drive.lua`.
- When a reported error comes from the harness answering wrongly (a `nil` where the game gives a number, an event
  missing an argument), fix `wow.lua` or `drive.lua`, not the add-on.
- The taint check sees writes made with `=` and `SetScript`. It can't see the game's own secure-code rules, so
  something it doesn't flag can still be blocked in combat.

## The bot: playing the route (`--play`)

```sh
lua5.1 tools/harness/run.lua --play                          # Undead Paladin, level 1 to 20 (a few seconds)
lua5.1 tools/harness/run.lua --play --until-level 60 --race Human --class MAGE    # the whole route (~3 minutes)
lua5.1 tools/harness/run.lua --play --verbose                # also: every quest it took, did and handed in
lua5.1 tools/harness/run.lua --play --card --levels --until-level 60 --race Orc --class MAGE   # by the step card, with each level's time
```

`--play` replaces the drive with a bot that levels a fresh character by doing only what Waypath+ says. It runs in a
simulated world (`world.lua`) that knows where the player is, the quest log, the quests done, XP and levels.

Each turn, the bot asks the guide for the zone (`RG.CurrentRouteEntry`), the step (`RG.NextStep`), and what to do
with each of the step's quests (`RG.StepQuestLines`). It then walks to the guide's waypoint and does what the guide
says: hand in, pick up, or work on the objectives. A step with no quests (a flight path, the hearthstone...) it
walks to and ticks, as a player would. At NPCs it goes through the real quest-dialog events, so the add-on's own
auto-accept and auto hand-in do the clicking.

The world keeps the game's rules, using the add-on's quest data (`Objectives.lua`). You have to be at the giver to
accept, near an objective to make progress, and at the finisher to hand in. Required level, earlier quests in a
chain, race and class, and a full quest log stop an accept.

It reports:

- **Guide problems** (a failure), grouped by cause:
  - a quest the guide says to pick up that the game won't give;
  - a waypoint that isn't where the objective is;
  - the guide pointing at the same thing with nothing changing;
  - a step that isn't done but has nothing left to do;
  - a step whose quests are all blocked by an earlier quest. Each of these says why that earlier quest never got
    done: it isn't in the route, it comes later in the route, the guide skipped it as grey, the guide hides it, or
    its step counted as done without it.
- **Knock-on effects:** quests blocked only because the bot had to skip something earlier. These are listed with
  `--verbose` and not counted.
- **Levels ground:** where the route ran out of quests for the character's level.

- **Not for now** (listed, not counted): what the guide sent the bot to that a player alone wouldn't fight at that
  level (a mob 5 or more levels above them, an elite they aren't well above), or that would take hours for a fraction
  of what grinding gives. The bot finds out when it gets there, drops the quest and leaves it until it has the level.
- **Time**: how long it all took by the world's clock (below), and what the time went on: walking, travel to other
  zones (flights, on foot, zeppelins and boats), kills, gathering, talking, grinding. `--levels` adds a line for each
  level: its minutes, the share of its XP that came from quests, quests handed in, kills.

`--until-level` (default 20) and `--max-actions` (default 4000) set when it stops.

**By the step card (`--card`).** Without it the bot takes the step's quest lines in the order the tracker lists them.
With it, it does what the step card says (`RG.Objective`: the plan's first stop), as a player following the arrow
does, and falls back to the step's lines only where the card has no stop for them (said, and counted). It's the truer
measure of the Ordered Guide: the plan's order, the "right beside you" grab and the storyline rule all take part.
Without `--card` the bot also drops the planned order of zones (it plays the zone ranking's guide by its lines), so
its guide problems aren't the guide players see: the Orc Mage grinds 28 and 29 there (a Stranglethorn trip at 28 and
back, 36.8 h to 30), and none by the card, with the list (25.9 h) or `--try list=off` (27.0 h) (2026-12-22). Judge a
guide problem by a `--card` run.

### The clock: how long things take, and what they give

`sh tools/harness/facts.sh` builds `.cache/facts.lua` (`facts.py`) from Polestar's forever-db, the checkout
`tools/watch/regenerate.sh` uses: each quest's XP, how many of each thing its objectives ask for, each mob's level,
rank and number of spawns. With it the bots' world (`world.lua`) is no longer made up:

- A quest gives its own XP (less when you've outgrown it, by the game's rule), and an objective asks for its own
  count. A quest item drops at the rate the add-on's own data has for it (the expected number, not dice, so every run
  comes out the same); with no rate known, 35%, or every time from a mob there's only one of.
- **A kill counts for every quest in the log that wants that mob**, whichever one the bot came for: ten kills for
  one quest are ten rolls for another's drop. So an order that has both quests in the log before the first kill is
  measurably quicker than one that doesn't.
- A camp is all of an objective's mobs that live around the spot, killed in turn. A kill takes 12 seconds plus half
  a second per level of yours (the fight, the loot, getting to the next one, food and drink), more for a mob above
  you, a little less below, 3.5 times as long for an elite. More kills than the camp has spawns wait on respawns.
- Getting around (`travel.lua`): on foot at 7 yards a second (11.2 from level 40), by flight between flight
  masters the bot has walked up to, by zeppelin or boat between continents (4 minutes for the wait and the crossing),
  and by teleport between your side's capitals (1 minute: on WoW Forever one is easy to find in any capital, the
  user's word of 2026-12-20; `travel.lua` T.HUBS, `--model "portal=0"` for the world without them).
  So what a trip costs depends on where the route has already been.

The numbers are `Wd.MODEL` in `world.lua`: round figures for a player who knows the game, not measurements. They are
for comparing one route with another; the total is about what an average player's /played is, and a real one also
dies, sells, trains and waits for other players' kills.

**Dungeon runs** (`--dungeons`): the card's "Run" step is a run with a group (`Wd.runDungeon`): 10 minutes to find the
group, the dungeon's minutes inside (`RG.WEAVE`: Warcraft Logs' averages for WoW Forever), the XP of its kills for a
group of five of your level (the original game's 140%, shared five ways, and a tenth more; every boss and three
quarters of the rest, at most 150 an hour), and every quest of it in the log done. The tenth more makes a run's XP an
hour that of real ones: the add-on keeps your last runs (`RG.db.runs`, Group.lua), and nine of them at levels 36-41
(Uldaman, Razorfen Kraul, Scarlet Monastery) gave 1.06 to 1.4 times the original game's numbers at this pace. WoW
Forever's own XP for a dungeon kill isn't published, so it's the hour that is matched, not the kill. The mobs inside
come from the cMaNGOS classic database (`dungeons.py` builds `.cache/dungeons.lua`; `facts.sh` runs it when
`classic.sql` is there): the data keeps no spawns inside instances. A dungeon quest whose objective the add-on's data doesn't have (Knowledge in the Deeps' manuscript)
gets the facts' one, which only a run does. `--model "kill=15,run=6"` runs with other numbers.

The dungeons that are on for the character's side (`RG.WEAVE` in DungeonWeave.lua) are run by default, as in the game
since 2026-12-07 (`--no-dungeons`: none); `--dungeon-only "Zul'Farrak,Ragefire Chasm"` runs those by name, on or off,
and `--weave-at "Razorfen Kraul=28"` runs one at another level. A quest of the run that is handed in inside the
dungeon, with no one outside to take it, is handed in there.

#### Measuring the dungeons

Which dungeons are on, and which of their quests aren't collected, comes from the bot (`tools/harness/weave/`):

```sh
sh tools/harness/weave/measure.sh ~/weave "base|--no-dungeons|" "on||"   # 16 characters a config, ~10 min a wave
python3 tools/harness/weave/summary.py ~/weave base on    # hours to 60, each config against the first
python3 tools/harness/weave/ledger.py ~/weave base on     # each dungeon: what it took and what it gave
python3 tools/harness/weave/errands.py ~/weave base on    # each dungeon quest: its trips against its XP
python3 tools/harness/weave/levels.py ~/weave base on Orc-MAGE   # where two runs part ways, level by level
```

- **The ledger** (a `Ledger:` line a dungeon in the report): the hours everything for the dungeon took (collecting its
  quests and what leads to them, the way to the door, the group and the run, handing in, and the trip of the first
  thing done after it) and the XP all of that gave, as parts of a level. `ledger.py` holds it against the hours the
  same levels take in the run without dungeons: what one dungeon saved or cost on its own. It comes out the same
  within a few tenths of an hour for every character of a side, so it is what a dungeon is judged on.
- **The errands** (`Errand:` lines with `--verbose`): each thing done for a dungeon, with the quest, the place, the
  time (and how much of it was getting there) and the XP. `errands.py` shares each trip among the quests done on it and
  gives every dungeon quest, with the quests that lead to it, its cost and its worth; the dungeon's first line is the
  run alone (the door, the group, the run against its mobs' XP), which never pays: the quests have to.
- **The totals** (`summary.py`) are the truth, but a rough one: a few thousand XP more or less changes which zone the
  guide picks at some level in the 50s, and a run ends hours apart. The characters of a side share most of their
  route, so they move together: all eight Horde runs were 2.6 h slower with four quests left out that each cost
  slightly more than it gave, though every dungeon's ledger was better. Read the totals as "the sign is right", over
  both classes of every race, and over more than one config when it matters.

What the runs of 2026-12-06 said (sixteen characters; the base is 139.4 h for the Alliance, 134.4 h for the Horde):

| what | Alliance | Horde |
|---|---|---|
| every dungeon of the first estimate | -0.1 h | +0.8 h |
| only the dungeons whose ledger is ahead | -1.6 h | -3.5 h |
| ...with the quests that can't pay left out (`RG.WEAVE_LEAVE`): **as it is now** | -1.6 h | -3.6 h |
| ...with every quest left out that cost more than it gave | -1.6 h | -0.9 h |
| every dungeon, without leaving the route to collect: pick-ups and hand-ins only where you happen to be (8 characters, on which every dungeon with collecting was -1.3 h and -0.2 h) | +0.2 h | -0.7 h |

- A dungeon's quests are its worth: a run at the bot's pace gives about 60 to 85% of the route's XP an hour from its
  mobs. Leaving the route to collect them for up to two levels (`RG.WEAVE_TUNE.collect`) costs 0.2 to 1 h a dungeon
  and brings twice the quests; without it nearly every dungeon lost time.
- Under level 30 a level takes an hour or two, and a run with its trips takes as long, so the early dungeons only pay
  where their quests are on the route (the Horde's Wailing Caverns and Blackfathom Deeps).
- The Temple of Atal'Hakkar, both Stratholmes, Scarlet Monastery's Armory and Cathedral and Ragefire Chasm lose most:
  few quests that can be had before the run, or quests in every capital.

`--weave "collect=1,early=5"` changes a number of `RG.WEAVE_TUNE` for a run, `--weave-leave FILE` tries a list of
quests not to collect (an id a line; `none`: no quest left out) before it's the add-on's.
`lua5.1 tools/harness/run.lua --check-one tools/harness/weave/chains.lua --name chains-horde --phase run 2>&1 | grep ^CHAIN`
lists every dungeon's quests with their chains, to name the right one.

Without the cache, and in the hand-written checks (whose words are written for them), counts and XP are made up as
before: 6 kills, 4 items, XP by a formula.

#### Measuring the zones

Where a stretch of levels spends its hours, zone by zone (`tools/harness/zones/zones.py`, from the same logs:
`--verbose` writes a `Turn:` line for everything the bot did, with the route entry it was for, where it ended up, the
seconds, of them to another zone, and the XP):

```sh
sh tools/harness/weave/measure.sh ~/zones "base|--try focus=off|" "on||"       # 16 characters a config
python3 tools/harness/weave/summary.py ~/zones base on                          # hours to 60
python3 tools/harness/zones/zones.py ~/zones base on --from 48 --to 59 --trips 30
python3 tools/harness/zones/zones.py ~/zones on --side H --path Orc-MAGE        # one character's zones in order
```

It says how many hours went by in the zone the guide was working on, away on trips out of it (a hand-in, a pick-up
or an objective in another zone, and the way back) and getting to the next zone, each with the levels its XP was worth;
then each route entry's hours, levels, hours a level and how many separate times the guide came to it; with
`--trips N`, the quests that kept a character away longest.

`--nudge "45=30000"` gives a run that much XP out of nowhere on reaching that level: two runs that differ by a nudge
show how much of a difference in hours is the route's own unsteadiness.

What the runs of 2026-12-06 said (sixteen characters, the guide as it was: 139.4 h for the Alliance, 134.4 h for the
Horde):

| levels 48 to 60 | Alliance | Horde |
|---|---|---|
| all of it | 53.7 h, 4.5 h a level | 47.2 h, 3.9 h a level |
| in the zone the guide was working on | 34.2 h for 10.0 levels: 3.4 h a level | 32.0 h for 10.2 levels: 3.1 h a level |
| away on trips out of it | 15.4 h for 1.9 levels: 8.1 h a level | 12.9 h for 1.7 levels: 7.4 h a level |
| getting to the next zone (33 and 25 changes of zone) | 3.4 h | 1.7 h |

- The hours of the 50s aren't lost choosing zones, they're lost on trips out of the zone for a chain's next hand-in
  or objective: over a quarter of the time, for about a sixth of the XP. Levels 30 to 48 are the same (12.9 h and 11.1 h away,
  8.5 and 8.3 h a level against 2.5 and 2.7 at home).
- Mount Hyjal is the quickest zone of the last levels: 3.5 h a level with half an hour of travel in all, against 5.5 to
  7.5 h a level in Winterspring, Silithus and the Burning Steppes, and it has about 2.8 levels of quests a character
  alone can do. By its zone ranking the guide got there late (the Horde at 58) and did about two levels of it.
  **`RG.TRY.focus` (on): the guide makes for it from 57 and stays** (Smart.lua `RG.FOCUS`): 1.3 h sooner at 60 over
  sixteen characters (Alliance 1.1 h, Horde 1.4 h; thirteen faster by 0.7 h or more, three within 0.2 h). From 56
  measured 1.6 h (the last level is then done elsewhere); the user's 57 stands.
- It also steadies the route: 30,000 XP out of nowhere at 45 (about a dungeon's worth) made eight characters between
  0.9 h slower and 2.3 h faster at 60 before, and between 1.0 and 1.8 h faster with Mount Hyjal first: whatever
  happens on the way, the last three levels are the same. (4,000 XP at 49 never moved a run by more than 0.7 h: the
  swings of hours seen with the dungeons came from what changed with them, not from a few thousand XP.)

Tried on eight characters and not kept (each is hours of bot time to try again; the totals are against the guide as it
was, and the Hyjal focus alone was -1.3 h):

| idea | Alliance | Horde | why not |
|---|---|---|---|
| the zone you're on is left only for a zone that scores 3 better (or never), with the focus and the neighbours below | -1.5 h | -0.7 h | 3 and never came out the same, and no better than without (-2.3 h and -0.7 h): the guide doesn't leave a zone for a better one, it leaves when the zone has nothing to do now |
| Forever's zones and the capitals in the table of neighbours (Smart.lua `LINKS` has no Mount Hyjal, Riverglades, Shen'dralas, nor the Horde's Plaguelands entry: "a long way" from everywhere) | +1.8 h | -0.4 h | alone it reshuffles the Alliance's 50s for the worse; with the focus it made no difference |
| a zone across the sea counts 2 zones further, with the focus from 56 | +2.5 h | -1.0 h | the same in the 50s, worse before |
| the zone with the most to do now, not the largest share left, with the focus from 56 | +2.5 h | -0.8 h | the same |
| quests that take you more than 0, 1 or 2 zones from their zone left out, with what follows them (180 to 402 quests), with the focus from 56 | -2.5 to -0.1 h | 0 to -0.9 h | the travel on trips falls from 10 h to 1 or 2 in the 50s, but they run out of quests: 10 to 25 h of grinding in place of 3 to 5, and levels 48 to 60 take longer |
| a courier's errand with nothing after it left out when it ends more than 2 zones away (36 and 42 quests), with the focus | -0.2 h | +3.1 h | two Horde characters 6 h slower |
| a trip to a zone the guide goes to later anyway waits until then, with the focus | +2.4 h | +6.7 h | as built: the guide changed zone 33 to 47 times from 48 to 60 and the trips were made anyway. The idea deserves a better build (tools/sources/BACKLOG.md) |

#### No grinding, zones left out, Riverglades (2026-12-07)

The user: dungeons on, no killing mobs for XP ("everything should be quest related"), and with more quests in the
game than a character needs, the best ones; Mount Hyjal from 56 or 57 and Riverglades in the middle levels. Sixteen
characters a config, each against the guide with the dungeons on and the reach rule (134.1 h for the Alliance,
133.5 h for the Horde). One character's hours move by up to 4 either way between configs that ought to be the same, so
a mean of eight is good to about an hour: what counts is how many of the eight went the same way.

- **No level of killing for XP** (`RG.TRY.reach`, on). The bot ground a level whenever no zone of its level had a quest
  to do now: the Horde at 15 to 16 and 27 to 29, both sides at 48 without the dungeons. The route still had 10 to 20
  quests the game would give, in zones outside their levels (Thousand Needles, held to 31 by its fit; the Barrens and
  Stonetalon from 18; the Blasted Lands and Un'Goro from 50). The guide reaches for the nearest of them now, and a
  ground level is a guide problem in the bot's report: with `--verbose` it lists what each zone still had (`had:`).
  The bot's grinding is too kind (a kill every 12 + level/2 seconds, no walking, no rest), and a level ground spares
  the route's worst level of quests, not an average one: the Horde's eight were 3.7 h slower without it at first.
  With the rest of this list the difference is 0.2 h, and the Alliance never ground with the dungeons on.
- **Zones left out** (`RG.TRY.slow`, on; Smart.lua `RG.ZONES_LEFT`; `--drop "Zone,Zone"` for a run). At 60 a character
  has about a million XP of quests untouched in the zones of 50 to 60 (`left at the end:` lines with `--verbose`), so
  the slowest zones can go. Each alone for the eight characters of its side, then together:

  | left out | hours | |
  |---|---|---|
  | Alliance: Burning Steppes (6.8 h a level) | -2.1 | all eight faster: **left out** |
  | Alliance: Silithus, The Hinterlands, Thousand Needles | +0.1, +0.3, +0.9 | |
  | Alliance: Burning Steppes with Felwood, the Eastern Plaguelands, Silithus | -1.7, -1.8, -2.2 | nothing on top of the Burning Steppes alone |
  | Horde: Desolace (3.9 h a level, a third of it on the road) | -2.7 | six of eight by 2.6 h or more; the guide is in Riverglades two levels sooner: **left out**, with the dungeons below |
  | Horde: Felwood, Un'Goro Crater, Winterspring | -1.1, -1.0, -0.8 | |
  | Horde: Felwood with Winterspring, Felwood with Desolace | -0.5, +0.2 | they don't add up |
- **The Horde's dungeons of 28 to 30** (DungeonWeave.lua; `--weave-at "Visit=N"` for a run). The Horde's route is thin
  from 27 to 30, and Razorfen Kraul and Scarlet Monastery's Graveyard and Library, both of those levels, were run at
  31. At 28 and 30: 1.8 h faster alone, and with Desolace left out 2.6 h, all eight faster (both at 29: 0.8 h slower).
  2026-12-22: Razorfen Kraul at 30 (the user's call: at 28, A Vengeful Fate (29) and Going, Going, Guano! (30) can't be
  taken yet). On the zone lists planned with it at 28 that was 3.0 h slower (Undead Warlock +9.2, Skyborne +8 to +10),
  none grinding; Scarlet Monastery at 31 or 32 beside it was slower still (+4.1, +3.3). With the Horde's lists planned
  again for it (`lists.sh`, two classes a race, each race's list the one best for both: Orc and Skyborne the Mage's,
  Troll and Tauren the Hunter's, Undead the Priest's; the Alliance's left as they were): the eight -0.1 h against
  the guide before, Skyborne +0.2 and +4.6, none grinding, every run with RFK's four quests from outside.
- **Focus zones.** Mount Hyjal from 56 was 0.3 h slower than from 57 with the dungeons on: 57 stays. Riverglades from
  36, 37, 38, 39 came out 1.0, 0.9, 0.4 and 0.9 h slower (0.2 h at 38 on the second tree): the ranking already takes
  the guide there at 38 to 39 for 3.2 to 3.5 levels at 2.6 h a level, the best of the middle levels. From 38 it gets
  3.9 levels out of it and levels 34 to 47 take 0.2 to 0.5 h less; what is lost comes after, from the rest of the
  route falling differently. It is on from 38: the user knows the zone, the hours are inside the noise, and with
  Desolace left out the Horde is there at 36 by itself.
- **The quests not worth their time, judged again** with the guide as it is now (Routes/NotWorth.lua, 104 quests for
  124; tools/routes/README.md): 2.0 h faster, 14 of 16 characters. With the old list kept beside it, 1.7 h.
- Not kept: the zone the guide reached for held until it has nothing left (the same hours); the Horde's Thousand
  Needles at its route window, not its fit (the same but for one character).
- The bot hands in inside a dungeon now (The Sparklematic 5200!, Legends of Maraudon, The Love Potion: no one
  outside takes them). Left in the log, seven of them had it full at 40 by level 57 for one character of sixteen, and
  Mount Hyjal's pick-ups were refused; the report's `Quests:` line says how full the log got (31 at most now).

- **The dungeons switched off** (Settings > Guide, "Dungeons in the guide"; `--no-dungeons`), the guide otherwise as
  it is: the Alliance's eight are 13.1 h slower (8.9 to 19.5), the Horde's 10.6 h (8.4 to 12.4), all sixteen. That is
  far more than the dungeons won when they went on (1.6 and 3.6 h): the zones left out, the Horde's dungeons at 28
  and 30 and the list of quests not worth their time were all chosen with the dungeons on. And the Horde's eight kill
  mobs for levels 28 and 29: what the route has left there opens at 30 or is an elite's. Tried for the guide without
  dungeons, each against it: no zone left out, 0.9 h slower; no quest left out, 5.4 h slower; the list of before
  2026-12-07 (made from runs without dungeons), 1.2 h faster (Alliance 0.9, Horde 1.6; two characters 2 h or more
  slower); the Horde ground 29, and but for one character 28, in every one. So the switch changes nothing but the dungeons, and the warning
  beside it says the hours (DungeonWeave.lua `RG.WEAVE_WORTH`) and, to the Horde, the two levels.

- **World buffs, 2026-12-30** (the user: with raids out, the buffs of Onyxia's and Rend's heads are quick to get in any
  capital, so an elite needn't wait three levels). `soloElite` and the world's `eliteUnder` (how far above an elite a
  player alone must be) moved together; no kill is made quicker for the buffs, to stay on the safe side. Sixteen
  characters against the wait of 3 (115.8 h on average), on the lists as they are:

  | an elite waits until you're | Alliance | Horde | all |
  |---|---|---|---|
  | 2 levels above it | -0.30 | -0.04 | -0.17 |
  | **1 above** | -0.61 | -0.35 | **-0.48** |
  | its level | -0.95 | 0.00 (Tauren Druid +6.5) | -0.48 |
  | 1 above, a player without the buffs (`--model "eliteUnder=3"`) | -0.26 | +0.99 | +0.36 |

  One character moves by up to 3 h either way, so half an hour is within the noise. **The lists planned again for a
  wait of 1 lost**: Human and Orc Mage, Dwarf Warrior, Undead Priest planned, each tried on a second class too: +0.91 h
  on the eight, and +5.29 without the buffs. The lists stay as they were planned, with the wait of 3.
- **Measured again, 2026-12-30** (quicker trips between capitals by a mage's portal, 74 quests out, Forever's own
  dungeons). The lists had gone stale: about 115 h when planned, 123 to 125 h on that day's guide.
  - Seven dungeons were tried: the City of Dalaran is worth it for both sides (0.3 h, 1.7 h), the Ruins of Lordaeron
    for the Horde (0.9 h); the Excavation Site, the Drowned City, Krol'dok Stronghold, Uldaman and Blackmaw Hold
    aren't. Their mobs aren't in the classic database: `Wd.recorded` (world.lua) has a run's XP, from players' runs.
  - Every race's list planned again (two classes a race, the better of its two plans): with that day's dungeons 5.6 h
    faster for the Alliance and none for the Horde, with the new ones 6.2 and 4.9 h. Those hours are one plan a race.
  - Planned without the dungeons the ledger says lose on a list (Wailing Caverns, Blackfathom Deeps, Zul'Farrak,
    Maraudon; Gnomeregan, Zul'Farrak, Maraudon, Blackrock Depths): the Horde 9 h slower, the Alliance the same. The
    ledger prices a level at the guide's average hour, and what takes the dungeon's place is worse than average.
  - Planned with no quest left out as not worth it: the same overall, but the Night Elves' plan is 13.7 h faster than
    their old one (8.2 with `Routes/NotWorth.lua` still leaving its quests out). So a quest of your race's list is
    never left out (Smart.lua `RG.ListHas`), and the Night Elves have that plan.
  - The dungeons switched off: the new lists were 7.2 h faster than the old for the Alliance and 1.3 h slower for the
    Horde, the zone ranking 7.2 and 6.6 h faster, all sixteen. So without dungeons the list isn't followed
    (Smart.lua `listUsed`).
  - The whole, against the guide before, on 32 characters, 16 of them of classes no plan was made for or picked by:
    the Alliance 114.2 h for 122.9, the Horde 117.9 for 125.2; 30 of 32 faster (the Dwarf Paladin 3.0 h and Warrior
    1.5 h slower), none grinding. Skyborne: Alliance (Warrior, Mage, Hunter) 114.2 h for 125.0, Horde (Warrior, Hunter) 118.7 for 128.0; a Horde
    Mage was run too, but Skyborne Mages are Alliance only (Shamans Horde only). The plans are
    in `~/zr-out/final3`. Not in the bot: the hearthstone, and a mage's own teleport from anywhere.

**All of it together**, the tree as committed, against the guide of the day before (no dungeons, Mount Hyjal first,
the old list): the Alliance 128.3 h for 139.4, the Horde 129.6 h for 133.9. Fifteen of the sixteen runs pass (the Dwarf Hunter's
is the gear flip-flop in tools/sources/BACKLOG.md), none grinds a level.

#### Weaving trips in: one character, mapped first (2026-12-07)

The user: don't leave a slow quest out, do its steps where the guide goes anyway; class quests stay in the guide; one
Horde character first. `tools/harness/zones/routemap.py LOG` maps one run from its log (what the header of the file
says): each level's hours, each quest against the pace of its levels, the trips by what they were for, and the
**errands**: short stays in a zone the run went to and left again, with what getting there cost and when the run is
next in that zone anyway. It names what to try before anything is run.

```sh
HORDE="Orc:MAGE" sh tools/harness/weave/measure.sh ~/map "now||H" "v2|--try visit=2|H"   # one character, ~6 min a wave
python3 tools/harness/zones/routemap.py ~/map/now.Orc-MAGE.log --top 40
```

- **One character is a steady measure now.** The Orc Mage with 500 to 3,000 XP out of nowhere at one of twelve levels
  (`--nudge`): eleven runs within 0.1 h of the plain one (129.1 h), one 0.6 h faster. So on one character a difference
  of half an hour is the change's own. Whether another character gains as much is a second question, asked after.
- **Where its 129.1 h go:** 62 h killing, 29 h between zones, 22 h walking in a zone. 163 errands cost 23.5 h of
  getting there, 115 of them (17.5 h) to a zone the run is in again within four levels. The capitals come first
  (Thunder Bluff 17 trips, Orgrimmar 13, Undercity 9), then two dungeons' quests at 29 and 30 (seven crossings of the
  sea in two levels), then chains that go back and forth between two zones.
- **A trip waits for the visit** (`RG.TRY.visit`, off; Smart.lua `RG.TripWaits`): a hand-in or an objective in a zone
  the guide is going to anyway isn't a trip of its own. The plan, the step's lines and the zone pick ask one function,
  so they agree: the build of 2026-12-06 lost 2 to 7 h because the step's line still said "hand in" and the bot went by
  it. One more of those turned up here: a quest whose every spot is across the sea has no waypoint on its line, so the
  line is judged by the zones of its spots (`RG.QuestWaits`). The Orc Mage, five runs each (plain and four nudges):
  129.0 h without, 126.6 h with it, 125.4 h with zones up to two levels ahead of their window (`visit=2`; 4 and 8 the
  same within the spread). With it a run moves about an hour either way for a nudge (124.3 to 126.3).
- **Errands in a capital when you pass it, and class quests in the plan** (`RG.TRY.errand`, off; Smart.lua
  `RG.ErrandWaits`, Guide.lua): any hand-in of your log in Orgrimmar, Undercity or Thunder Bluff goes to the front of
  the plan when the way to the guide's zone leaves from that city's flight master or zeppelin tower
  (`RG.TravelPath`, Travel.lua), and the class quests that no step carries are picked up and done by the plan
  (the bot did each start to finish the moment its giver was in reach: Thunder Bluff, Undercity, Orgrimmar, the
  Barrens, Thunder Bluff, Undercity for one of the mage's at 29). On top of `visit=2`: **123.8 h** with `errand=0`
  (five runs, 123.7 to 124.1: steadier than without it), 124.8 h when a city hand-in also waits a level for a pass
  (`errand=1`), 127 h and a level ground at 59 when it waits two or three. Alone, without `visit`, 128.5 h.
- Together 5.3 h of the Orc Mage's 129.1 (4%), no quest left out, every class quest done. What is left on its map:
  dungeon quests collected across the sea (38 errands, 4.9 h), Thunder Bluff (no zeppelin goes there), pick-ups (not
  waited for yet).
- **The sixteen characters** (`--try visit=2,errand=0` against no flag, one run each): **the Horde's eight are all
  faster, by 4.3 h** (1.5 to 7.8; 129.6 h to 125.3; `visit=2` alone 4.1 h, all eight). **The Alliance's eight are 2.5 h
  slower** (five of eight; the two Warriors and the Night Elf Druid by 6 to 7.5 h), and three fail: the time is lost
  from 15 to 30 (four to five more hours between zones by 30), and two fill the quest log at Mount Hyjal. So both
  rules stay off: the Horde's result stands, the Alliance's low levels have to be mapped (routemap.py on the Human
  Warrior's two logs) before either is a default for anyone.

#### The tape: a run put in another order without the guide (2026-12-08)

The user: with every quest's giver, objectives and hand-in known, work out the best way to weave them outside the
bot's runs, then use the bot to check it. Three pieces:

```sh
# 1. the guide plays once and everything it did to the world goes on a tape (~6 min)
lua5.1 tools/harness/run.lua --play --card --until-level 60 --race Orc --class MAGE --tape run.tape
# 2. the tape is put in a better order, by a model of getting around, under the game's rules (seconds to a minute)
python3 tools/harness/weave/tape.py run.tape --out woven.tape [--errands 60 --seg 40] [--report 30]
python3 tools/harness/weave/tape.py run.tape --floor 1       # how little getting there its places need at the least
# 3. the world plays the new tape and keeps its own clock (~4 s); --tape again writes it out with its Turn lines
lua5.1 tools/harness/run.lua --play --until-level 60 --race Orc --class MAGE --verbose --replay woven.tape
```

- **The tape** (`--tape FILE`, play.lua): one line for each thing done to the world (`go`, `accept`, `work`, `handin`,
  a dungeon's run, a wait...), a `T` line at the end of each turn with what the turn was, where it ended and what it
  took and gave, `prog` and `done` lines for the quests a turn moved on or finished (a kill counts for every quest in
  the log that wants the mob), and a head with the clock's numbers, the flight masters, the zeppelins and boats and
  each quest's level and what it needs first.
- **The replay** (`--replay FILE`): the world does what the tape says, the guide isn't asked anything. The same tape
  gives the same clock to the tenth of an hour (129.1 h, 123.8 h), in 4 seconds for 6 minutes. What the game refuses in
  another order is counted, not made up for (`Replay:` line: an accept or a hand-in that didn't go through); a quest
  that comes to its hand-in a few kills short is gone back for, and that is counted too.
- **tape.py**: the bot's travel model on the tape's own numbers. For the order as played it says 129.0 h for the
  tape's 129.1, and for every order it called valid the replay gave the hours it said, to the tenth (126.5, 126.0,
  121.3). Its header has the rules an order must keep; the ones it took a failed replay to find: a quest dropped and
  taken again keeps each taking in its place, a quest is in the log for every turn that moved it on, and a turn that
  comes with less XP than on the tape must still be inside the level it was done at (a level short is a mob the
  player gives up on, or a giver who won't give).

What it says of the Orc Mage (2026-12-08):

| order | hours | checked by replay |
|---|---|---|
| the guide's own | 129.1 | the same |
| ...its hand-ins and pick-ups moved to where the run is anyway (94 stops), the kill turns in the guide's order | 126.0 | 126.0, nothing refused |
| the guide with `visit=2,errand=0` | 123.8 | the same |
| ...and its stops moved the same way (83) | 121.3 | 121.3, nothing refused |
| built from nothing: always the nearest thing the game allows (`--build 2`) | 126.5 | 125.4 but level 59 at the end, 3 things refused |
| built from nothing: always the square of the world with the most XP for the time (`--build 1`) | 171.8 | no: it crosses the sea 127 times |

- The same quests, every one done, in **121.3 h for 129.1**: what the two rules of "Weaving trips in" find and what
  the tape finds add up.
- **The floor** (`--floor 1`): the run's 901 places can be joined once by 6.8 h of legs; the run spends 51 h getting
  there. The other 44 h are coming back: to a giver for the next quest of a chain, to a zone again at a later level.
  Moving stops within the guide's order of kill turns gets 3 of them. The rest needs another order of the kill
  turns themselves, and the two ways tried of building one from nothing don't beat the guide: that search is the
  work still to do (below).
- Not done yet: a search over the order of the kill turns (whole zone visits moved, with the model's rules and the
  replay as the judge: four seconds a try, thousands an hour on this machine); the quests the guide doesn't do (a tape
  only has what the run did: a quest left out or never reached needs a run that does it, Zone Quests' bot or a tape
  of its own, before the two can be weighed against each other); and turning what a better tape does into a rule the
  guide can follow (`--report N` lists the moves that gave most).

#### Zone by zone: the order of the zones, planned (2026-12-08)

The search the tape was waiting for. A plan is a **list of zones**. Playing it: in the zone you're in, the nearest
thing the game allows is done (a quest taken, an objective worked on, a quest handed in), again and again until
nothing there is allowed; then on to the next zone of the list that has something allowed. Nothing is ever a trip:
a hand-in in Thunder Bluff is done when the list comes to Thunder Bluff. `tools/harness/weave/zones.py` plays a list
on a tape's turns in a hundredth of a second, searches for the list that is 60 soonest, and has the bot replay the
result:

```sh
# 1. a tape with quests to spare: the guide plays with every XP gain at 90%, so it does a tenth more on the way to 60
lua5.1 tools/harness/run.lua --play --card --until-level 60 --race Orc --class MAGE --model xpScale=0.9 --tape s90.tape
# 2. the search (minutes), the bot's replay of what it found, and what the world refused learned and planned again
python3 tools/harness/weave/zones.py s90.tape --search 80 --out plan.tape --verify 1 --learn plan.learn --tokens-out plan.zones
# 3. two tapes side by side, zone by zone (plan.tape.re: the replay's own tape of the plan)
python3 tools/harness/weave/visits.py run.tape plan.tape.re [--list 1] [--zones-out FILE]
# 4. the guide itself on the planned list (RG.TRY.list, below): the bot by the step card, as ever. The list and the
#    plan's quests come from the replay's own tape of the plan
python3 tools/harness/weave/visits.py plan.tape.re --zones-out plan.zones --quests-out plan.quests
lua5.1 tools/harness/run.lua --play --card --until-level 60 --race Orc --class MAGE --verbose --zone-list plan.zones [--zone-quests plan.quests]
```

- **What the tape needed first.** A plain tape ends on the turn that reaches 60, so any other order of it lands a
  few thousand XP short: `--model "xpScale=0.9"` (world.lua) makes the guide play a tenth more quests, and the plan
  stops when the world's own XP says 60 (what it leaves for after that isn't done). The tape now says what each fight
  was (`k` lines: a camp's spawns, kills, and each mob's level, rank and kills; `o`: the seconds that weren't kills)
  and each quest's XP, so `tapelib.py` (the tape, the travel model and the clock's formulas in Python) can say what a
  turn takes and gives at another level, and from what level the world lets you do it (a mob 5 levels above you, an
  elite). What the world still refuses in a replay (a camp fought beside one it wouldn't take on) comes back with its
  turn and level (`[turn N, again at L]`), is kept for that level (`--learn FILE`) and the plan is made again; three
  to five such turns a character, then none. A replayed work that moves nothing goes to the quest's own spot (the
  place on the tape was one the add-on had learned from a kill that now comes later).
- **The model is the world's to half an hour**: for every plan replayed so far the bot's clock was within 0.1 to
  0.7 h of zones.py's, with nothing refused.
- **The search**: every list one change away (a visit taken out, two swapped, a visit moved up to twelve places, a
  visit put in) is played, about 6,000 a round at 2,500 a second on 24 cores; the best is kept with the others that
  still gain beside it; with none left, a few changes at random from the best list (`--kicks`). 20 to 80 rounds.

The Orc Mage (2026-12-08; the bot's clock, every plan replayed by the bot: level 60, nothing refused):

| | hours | visits to a zone | getting somewhere, of it between zones |
|---|---|---|---|
| the guide as it is | 129.1 | 213 | 51.0 h, 28.8 h |
| ...its own visits, everything doable in each zone, nearest first (no search; by the model) | about 121 | 172 | 46 h |
| the planned list, from the tape with 5% to spare | 106.7 | | |
| ...10% to spare | **104.9** | 114 | 32.1 h, 12.3 h |
| ...15% to spare | 107.0 | | |
| ...10% to spare, the guide run with `visit=2,errand=0` | 104.2 | | |
| no list: always the nearest zone with something allowed / the zone with the most XP for the time | 148 / 191 | | by the model |

- **24 hours of 129** (19%), the same quest data, the same world, the same clock. 19 of them are getting somewhere:
  the plan comes to Stranglethorn 5 times for the guide's 12, to the Barrens 8 times for 19, to Thunder Bluff 7 times
  for 17, to Feralas, Felwood, Un'Goro Crater and Mount Hyjal once each for 6, 6, 6 and 4. Two more are the 55 turns
  of quests the bot takes, finds too hard and drops (a plan knows not to take them then), and the rest is the choice
  of what to leave for after 60 (about 180 of 2,500 turns).
- **The order has to be searched.** With no list, the two obvious rules for "where next" are far worse than the guide
  (148 and 191 h). And the list alone isn't it either: the guide with its zone pick replaced by the list and its
  trips as they are (a harness override of `RG.SmartEntry`, 2026-12-08) took 131 h, and 136.9 h without `visit`.
  What makes the plan is staying in the zone.

**The guide on a planned list** (`RG.TRY.list`, off; Smart.lua `RG.ListZone`, Guide.lua `buildTasks`; the bot's
`--zone-list FILE`). The plan the card comes from is the list's zone, whatever the route entry: every quest of the
route that can be picked up there (of every entry: Stonetalon's quest from a giver at the Crossroads while you're in
the Barrens), every quest of the log with something there, and a dungeon's quests whose givers are there; no trip,
no errand, no collecting for a dungeon ahead of its run (the Run step and the shopping stop come as before). A
capital is a zone of the list like any other. Three things are trips after all, made when the zone has nothing else:

- **class quests** (they stay in the guide: the user). The ones no step carries are picked up where the list is, and
  a class quest is fetched, done or handed in on a trip when the list isn't about to come to that zone (within 6
  zones; 12 for its giver). Left to the list alone the sixteen characters finished two in three of the class quests
  the guide does (a trainer's quest opens at a level and the list passes the capital at another): 3.5 a character
  missing, an hour of the guide's time on average and three for the Orc Mage, so the first numbers were that much
  too good. With the trips: 1.6 a character missing (0.3 h). The bot's own way with class quests (each done start to
  finish the moment its giver is on the way) doesn't work on a list: the guide's step often has no place of its own
  there, everything counts as on the way, and the Human Warrior's class quests cost ten hours.
- **a quest log that fills**: from 33 quests a finished one is handed in on a trip when the list isn't about to come
  to its zone, and from 38 nothing more is picked up (Guide.lua `LIST_FULL`). Without that, two of the Orc Mage's four
  lists filled the log (40) with finished quests of zones the list never comes back to, and one stopped at 55.
- what the list's zone has across the sea is a stop like any other: the way there.

What the bot does around the rule (play.lua `zlPick`; nothing in the add-on does yet):

- it moves the place in the list on when the card has no stop left, and past the list's end the rule goes off and
  the zone ranking picks again;
- a line of the list can say the level the plan came to the zone at (`Zone<tab>level`, as `visits.py --zones-out`
  writes it): the list isn't moved on to a zone meant for more than two levels above the character's
  (`--zone-ahead N`); with nothing to do where it is, the ranking picks until the level is there. Without the levels a
  character a little behind its plan ran through the rest of the list in a few turns (the Undead Priest fell behind
  at 29, was past the list's end at 35 and no faster than without it), and a list planned for another race was used
  up at level 1;
- `--zone-quests FILE` (`visits.py --quests-out`): the plan's own quests; the guide on the list picks up no other
  (`RG.ZONE_LIST.keep`). The plan leaves the slowest tenth of the route for after 60 and never takes a quest it will
  drop; without this the guide took every quest a zone has (5.7 h in Desolace for the plan's 2.0), and the Orc Mage's
  four lists came to 119.8 h for 116.2;
- `--zone-early N`: the quests file also says the level the plan took each quest at and the level it first worked
  on it (`RG.ZONE_LIST.at`, `.work`); the guide leaves a quest until it's within N levels of that. The plan comes to
  a zone several times and leaves what is above it for the next visit; the guide, holding a quest back by the
  quest's level alone (`gate`), did some fifty of the Orc Mage's quests four and five levels sooner than its plan
  (Pirate Hats Ahoy! at 43 for 47, Hungry! at 32 for 37): the same 5,900 kills, 62.5 h of them for the plan's 58.
  With `--zone-early 1` four characters on their own lists were 0.5 to 4.9 h faster again (the Human Warrior 123.4 h
  to 118.5, the Orc Mage 117.2 to 113.6, the Troll Shaman 116.8 to 115.6, the Night Elf Druid 115.2 to 114.7); 2 and
  3 gave less;
- `--zone-behind N`: a zone of the list meant for more than N levels under the character's is passed over (for a
  character with more XP than the plan had; it didn't help, below).

**Sixteen characters** (2026-12-08; one run each; the plan from each character's own tape with 10% to spare,
50 rounds of search, class quests kept; the guide by its step card on its own list with the plan's quests, each left
until a level under its plan's (`--zone-early 1`); "one list of its side": the Human Mage's list for the Alliance's
eight and the Orc Mage's for the Horde's, with its levels and without the plan's quests):

| | the guide as it is | its plan, replayed | the guide on its own list | the guide on one list of its side |
|---|---|---|---|---|
| Human Mage | 128.7 | 108.3 | 119.2 | 119.2 |
| Human Warrior | 126.2 | 105.3 | 118.3 | 124.4 |
| Dwarf Warrior | 126.9 | 105.1 | 114.4 | 125.0 |
| Dwarf Hunter | 124.6 | 103.6 | 112.6 | 117.2 |
| Night Elf Hunter | 129.0 | 102.7 | 114.8 | 122.1 |
| Night Elf Druid | 129.3 | 103.7 | 116.4 | 128.8 |
| Gnome Warlock | 133.0 | 106.2 | 114.4 | 124.0 |
| Gnome Mage | 128.5 | 105.8 | 119.2 | 121.1 |
| **Alliance** | **128.3** | **105.1** | **116.2** | **122.7** |
| Orc Mage | 129.1 | 105.9 | 114.8 | 114.8 |
| Orc Warrior | 126.9 | 107.2 | 116.6 | 121.6 |
| Undead Priest | 130.8 | 108.2 | 117.9 | 121.9 |
| Undead Warlock | 132.3 | 107.9 | 116.4 | 125.7 |
| Tauren Warrior | 130.1 | 105.9 | 114.1 | 124.3 |
| Tauren Druid | 130.3 | 107.0 | 114.8 | 122.3 |
| Troll Hunter | 125.5 | 105.2 | 110.1 | 117.5 |
| Troll Shaman | 131.6 | 110.0 | 118.1 | 123.1 |
| **Horde** | **129.6** | **107.2** | **115.3** | **121.4** |

- **Every plan is 20 to 27 h under its character's guide** (18%), replayed by the bot: level 60, nothing refused
  (the Human Warrior's and the Tauren Druid's: two things), with as many class quests handed in as the guide's own
  run. `zones.py` charges a plan half an hour for a class quest of the tape left for after 60 (`--class-quests
  SECONDS`); the first sixteen plans, made without that, left one or two a character out (the Troll Shaman's: eight)
  and were 0.3 h quicker.
- **The guide on its own planned list is faster for all sixteen**: by 12.1 h for the Alliance (7.9 to 18.6) and
  14.3 h for the Horde (10.3 to 16.0), a tenth of the run, with the guide's own plan in the zone, its own rules, its
  dungeons and its class quests (1.7 a character of the guide's fifteen or so still not handed in, 0.4 h of the
  guide's time). The hours between zones are near the plan's (15 to 22 h with the class quests' trips, for the guide's 26 to 31). Without `--zone-early` the same lists
  gave 11.0 and 10.4 h. `visit=2,errand=0` gave the Horde 4.3 h and cost the Alliance 2.5 h.
- **One list a side still gives every character something** (Alliance 5.6 h, Horde 8.2 h; 0.5 to 9.0 h for the fourteen that aren't the list's own character), another
  race's start zone and another class's quests in it and all: the ranking plays the levels the list has nothing for
  (a Dwarf's first eleven), then the list takes over. A list of its own is worth another 6 h.
- **What is left between the guide on its list and the plan** (8 to 11 h): walking in the zone (the guide's order of
  a zone's stops against "the nearest thing first"), the class quests' trips (the plan has each as one turn where
  the bot's own run ended it), what `--zone-early` doesn't catch of the plan's levels, and the end of the run: the
  lists end at 58 to 59 and the ranking plays the last level, where a log full of finished quests from zones the
  list never came back to can refuse Mount Hyjal's pick-ups. It isn't the gate: a plan made with the guide's own
  gate in the model (`zones.py --wgate 9`) is as quick as one that fights nothing more than two levels up (105.6
  and 108.2 h for 106.7 and 104.9), and a tighter `--gate 2` or `3` on a list made the zones run dry before the
  plan's visits were through (123 to 134 h).

**A character who isn't where its plan expects** (the Orc Mage and the Human Warrior, each on its own list with the
plan's quests; hours to 60, the guide as it is and on the list):

| | Orc Mage | Human Warrior |
|---|---|---|
| every XP gain at 90% | 145.7, 143.1 | 146.9, 140.6 |
| as planned | 129.1, 115.7 | 126.2, 115.1 |
| 30,000 XP out of nowhere at 30 | 127.1, 114.8 | 127.9, 114.1 |
| 100,000 XP out of nowhere at 45 | 124.6, 113.2 | 123.5, 112.1 |
| every XP gain at 110% | 114.4, 106.4 | 113.5, 105.6 |
| ...at 125% | 100.0, 98.4 | 98.2, 100.2 |
| ...at 150% | 82.0, 86.9 | 79.9, 88.8 |

(These were run before the class quests' trips and `--zone-early` went in, with the first plans: what counts is how
the difference moves.)

- A lump of XP (a dungeon more, a holiday) leaves the list what it is. **A character who gains a tenth more or less
  than the plan had keeps 3 to 8 h of the 11 to 13; one who gains a quarter more keeps nothing, and with half as much
  again the list is 5 to 9 h slower than the guide's own ranking**: the list takes the character through zones it
  has outgrown, in the plan's order, where the ranking goes by its level. Passing over the list's zones meant for
  2, 3 or 5 levels under the character (`--zone-behind`) made no real difference (the Orc Mage at 125%: 96.2 to
  98.4 h; at 150%: 84.1 to 86.5 for the ranking's 82.0).
- So a list is for the XP it was planned with. Rested XP doubles a kill's XP, a third of a character's XP: a player
  rested half the time gains about 110 to 115%. `zones.py --world-xp F` plans for a world where every gain is times
  F (the tape made with `--model xpScale=` nine tenths of F, the replay with F). For 125%: the plans come to 83.2 h
  (Orc Mage) and 83.1 h (Human Warrior) on the bot's replay for the guide's 100.0 and 98.2 at that rate, and the
  guide on those lists to 93.2 and 94.8 h, where the lists planned for plain XP gave 98.4 and 100.2: a list for the
  character's rate works, one for another rate doesn't.
- Not tried yet: a list searched with the guide itself as the judge (ten minutes a try, 32 at once); a list a race.
  And everything the game needs before the rule is more than a bot's: lists in the add-on (for which XP?), the place
  in the list moved on by the add-on, the words on the tracker (tools/sources/BACKLOG.md).

**In the add-on** (2026-12-08, evening; the user: the Ordered Guide can be planned lists, Zone Quests stays as it
is, a character who outgrows its list drops back to the ranking). `RG.TRY.list` is on, and the add-on has its lists
and follows them by itself:

- **`Routes/ZoneLists.lua`**: a list a race (generated; `tools/harness/weave/lists.sh DIR` plans characters and
  `lists.py` writes the file: `--races "Orc=Orc-WARRIOR,..."` names the plan each race gets). Each list is two strings,
  its zones with the level the plan came to each at and its quests with the levels the plan took and first worked on
  each at; only the player's own race's is read (Smart.lua `listInstall`), the others are dropped at the first look.
- **A list a race, not a race and class.** Each race's two characters on each of the two plans made for them (the
  guide by its card, 32 runs): a character on the other class's plan was 115.3 h on average for 116.6 on its own, and
  which plan it was mattered far more than whose: the Tauren Druid's took both Tauren 124 h and the Tauren Warrior's
  115, the Gnome Mage's 122 h and the Gnome Warlock's 114. A class quest is the list's whatever its plan took
  (Smart.lua `RG.ListKeep`), and a plan the guide falls behind on (it waits for a level again and again: 18 to 20
  waits on the Gnome Mage's, none on any plan kept) is the one to throw out. So the better of each race's two plans is
  in the file, picked from those runs.
- **The add-on moves its list on** (Smart.lua `RG.ListTick`, asked by `RG.Objective` each time the card is worked
  out): to the next zone once the card has had nothing for the list's zone for 3 seconds (never in the half minute
  after a loading screen, in a dungeon, on a flight, dead or in a fight: the card is empty then for other reasons);
  not to a zone the plan came to more than 2 levels above you: the list waits, the zone ranking picks, and the list
  is asked again at your next level and, without the card changing, whenever your quests have changed
  (`RG.ListProbe`, at most every 15 seconds; waiting the whole level cost the Tauren Druid five hours). A character who
  comes to the list at level 30 starts at the zone its plan was on at 30. `/wp list` says where the list is and
  `/wp list on` / `back` steps it by hand.
- **Outgrown, it's given up**: a character who comes to a zone of the list LIST_DROP levels or more above the level
  the plan came to it at leaves the list for good and the ranking picks (`RG.db.listOff`). In the bot's own runs a
  character is never more than two levels from its plan.
- **The tracker** names the list's zone and its place ("Stonetalon Mountains  ·  zone 6 of 131", "planned order"),
  lists the list's next zones under Coming up, and has no "Also good" line; the step list under it is still the route
  entry's (in a capital, the entry the guide was on before).
- **A full quest log is the whole Ordered Guide's to mind now**, on a list or off it: from 33 quests a finished one is
  handed in on a trip, from 38 nothing more is picked up. A list that ends at 55 to 59 leaves finished quests of
  zones it never came back to, and the ranking brought the Undead Warlock to Mount Hyjal with 40 in its log.
- **The bot** (`play.lua`) follows the add-on's own list now, as a player's add-on does: when the card has nothing it
  waits a second and looks again. `--try list=off` is the zone ranking's guide (what `lists.sh` records its tapes
  with), `--zone-list` / `--zone-quests` give a run another list, `--list-drop N` another LIST_DROP. Nine older checks
  are of the ranking's own guide (`ranking = true`: run.lua switches the list off for them); `checks/zonelist.lua`
  has the list's.
- `--date 2027-03-20` (run.lua; `measure.sh` and `lists.sh` give it): the day a run begins on, in place of today.
  Holiday quests go by the date, so a plan made in Winter Veil would have its quests. (What moved the ranking's own
  hours by about one between the morning's runs and the evening's was not the date: `main` was merged into the
  branch in between, with three days of new quest data.)

Sixteen characters, the add-on as it is against `--try list=off` (`measure.sh`, one wave, 2026-12-08 23:00, the tree
with v1.86.12's quest data; the lists were planned on the data of the day before):

| | the zone ranking | the planned list | |
|---|---|---|---|
| Human Mage | 129.1 | 116.1 | -13.0 |
| Human Warrior | 126.0 | 118.3 | -7.7 |
| Dwarf Warrior | 126.8 | 115.6 | -11.2 |
| Dwarf Hunter | 125.1 | 110.2 | -14.9 |
| Night Elf Hunter | 129.2 | 112.6 | -16.6 |
| Night Elf Druid | 129.8 | 116.7 | -13.1 |
| Gnome Warlock | 132.6 | 114.0 | -18.6 |
| Gnome Mage | 128.8 | 114.6 | -14.2 |
| **Alliance** | **128.4** | **114.8** | **-13.7** |
| Orc Mage | 130.6 | 113.5 | -17.1 |
| Orc Warrior | 128.3 | 115.0 | -13.3 |
| Undead Priest | 130.6 | 116.0 | -14.6 |
| Undead Warlock | 132.8 | 118.7 | -14.1 |
| Tauren Warrior | 131.0 | 112.7 | -18.3 |
| Tauren Druid | 132.0 | 116.9 | -15.1 |
| Troll Hunter | 126.7 | 110.7 | -16.0 |
| Troll Shaman | 133.4 | 112.8 | -20.6 |
| **Horde** | **130.7** | **114.5** | **-16.1** |

All sixteen pass but the Dwarf Hunter (its gear flip-flop, on a list or off it).

**When the list is given up** (`LIST_DROP`; the Orc Mage and the Human Warrior on their race's list, every XP gain
times a number, as rested XP does; hours to 60 by the ranking, and on the list given up at 3 levels above its plan,
at 4, and never):

| XP | Orc Mage: ranking, 3, 4, never | Human Warrior: ranking, 3, 4, never |
|---|---|---|
| as planned | 130.6, 113.5, 113.5, 113.5 | 126.0, 118.3, 118.3, 118.3 |
| 110% | 113.6, 105.5, 105.5, 105.5 | 114.3, 114.2, 110.0, 110.0 |
| 125% | 99.9, 95.2, 94.5, 94.3 | 98.8, 99.7, 101.2, 103.1 |
| 150% | 81.9, 83.4, 83.4, 87.5 | 79.9, 81.5, 81.6, 92.0 |

- **4 it is.** At the plan's own XP the list is never given up; with a tenth more (a player rested half the time) it
  keeps its 4 to 8 h, where 3 threw the Human Warrior's away at 48; with a quarter or half as much again the list is
  given up between 25 and 48 and the run ends within 2.4 h of the ranking's, where never giving it up cost up to 12.
- The Skyborne's lists and what is still to do are in tools/sources/BACKLOG.md.

### Trying a route idea (`RG.TRY`)

The Ordered Guide's own rules are switches in `RG.TRY` (Profile.lua). An idea goes in as a switch that is off, is
measured by playing the same characters to 60 with and without it, and becomes a default (`RG.TRY_DEFAULT`) when the
hours say so. The bot runs with the defaults, as the game does; a flag changes one for a run, and in the game the
hidden `/wp try` does for one character (`/wp try` lists them, `/wp try <name> [N|on|off|default]` changes one,
`/wp try off` is the guide with no rule at all, `/wp try default` the guide's own again).

| rule (`RG.TRY`) | default | flags | what it does |
|---|---|---|---|
| `wide` | on | `--narrow`, `--wide` | the guide plans the whole zone of its route entry at once, as Zone Quests does (the tracker lists the plan's stops) |
| `sameMob` | on | `--no-same-mob`, `--same-mob` | an objective waits for a quest to pick up close by that wants the same mob |
| `stay` | 3 | `--stay N` | the zone you're working on stays in the running N levels past its range while its quests are in your log |
| `gate` | 4 | `--gate N` | a quest more than N levels above you waits |
| `soloElite` | 1 | `--solo-elite N` | an elite quest waits until you're N levels above it |
| `leave` | on | `--no-leave`, `--leave` | the quests of `Routes/NotWorth.lua` are left out, with what follows them (tools/routes/README.md); `--leave-out FILE` tries a list of ids before it's the add-on's |
| `late` | off | `--late N` | every zone stays in the running N levels past its range |
| `rare` | off | `--rare N` | a quest for an item that drops under N% of the time isn't offered |
| `fit` | on | `--fit off`, `--fit all`, `--fit "Zone,Zone"` | the guide goes to a zone at the levels its own quests suit (Smart.lua `RG.FIT_WINDOWS`: the six zones whose fit measured faster), not its route window's |
| `focus` | on | `--try focus=off`, `--focus "Zone=N,Zone=N"` | the guide makes for Riverglades from level 38 and Mount Hyjal from 57, and stays while they have something to do now, whatever the zone ranking says (Smart.lua `RG.FOCUS`; "Measuring the zones", above) |
| `reach` | on | `--try reach=off` | with nothing to do now in any zone of your level, the guide goes to a zone outside its levels that has quests you can take (the nearest in level; one it leaves out comes last). Off, the bot kills mobs for the level and reports it as a guide problem |
| `slow` | on | `--try slow=off`, `--drop "Zone,Zone"` | the slowest zones are left out of the guide's zone ranking (Smart.lua `RG.ZONES_LEFT`: the Alliance's Burning Steppes, the Horde's Desolace); Zone Quests still does them |
| `visit` | off | `--try visit=on`, `--try visit=N` | a hand-in or an objective in another zone waits when the guide is going to that zone anyway (a zone of the route in its levels, N levels ahead of them with a number, that has work of its own now): it's done on that visit, and the step's line says "on your visit to ..." (Smart.lua `RG.TripWaits`; "Weaving trips in", above). Nothing waits once the quest log holds 30 |
| `errand` | off | `--try errand=N` | what your log has in a capital is done when you're in it or pass it on the way to the guide's zone (its flight master, its zeppelin tower), before the rest of the plan; a hand-in of the zone's own waits for that for N levels (0: it doesn't wait). Your class quests that no step carries are the plan's: picked up where it goes, then done like the zone's own (the bot no longer does them start to finish by itself) |
| `list` | on | `--try list=off`, `--zone-list FILE`, `--zone-quests FILE`, `--zone-early N`, `--list-drop N` | the guide's zones come in the order planned for the character's race (Routes/ZoneLists.lua; `tools/harness/weave/zones.py` plans them), not from the zone ranking: the plan is the list's zone with the plan's quests that can be taken there, and nothing takes you out of it but a class quest or a full log; the add-on moves the list on when the card has nothing left there, waits when the next zone is for a later level and for a character 4 levels above its plan (rested XP) goes on to where the plan was at its level (`jump`); the ranking picks for a character with no list. Sixteen characters: 13.7 h (Alliance) and 16.1 h (Horde) sooner at 60 than by the ranking, all sixteen ("Zone by zone", above) |
| `jump` | on | `--try jump=off`, `--list-drop N` | the planned order of zones, moving on to a zone its plan came to 4 or more levels below the character, goes on to the place its plan was at the character's level (Smart.lua `listOn`); off, the list is given up and the zone ranking picks. At the planned XP it never comes up; at 125% XP (`--model xpScale=1.25`) sixteen characters were 3.4 h sooner at 60 than with the list given up, 4.0 h sooner than before (2026-12-20, `~/abj`). A character who stays in a zone while it has work falls behind its plan the same way: an Undead Priest still on the Barrens (planned for 15) at 22 |
| `early` | off | `--early N` | a quest held for later is picked up at a giver the plan goes to anyway when it opens within N levels; doing it still waits |
| `dungeons` | on | `--no-dungeons`, `--dungeons`, `--dungeon-only "A,B"`, `--weave-at "Visit=N"` | the dungeons worth running for your side (DungeonWeave.lua `RG.WEAVE`: seven for the Alliance, nine for the Horde): their quests are collected on the way, the guide sends you to run each at its level, then to hand them in. 1.6 h and 3.6 h faster on the bot's clock ("Measuring the dungeons", above) |

`--plain` switches every rule off (the guide step by step, as it was before them), and "off" for N switches a number
rule off. `--try "name=on|off|N,..."` sets any rule by its name, also one that has no flag of its own yet. The rules are the Ordered Guide's alone: Zone Quests and My Quest Log go for every quest, and what the game
itself allows (`RG.QuestBlocked`) doesn't know them; the guide's planning asks `RG.QuestHeld`. It also leaves out
a quest the player abandoned (not a rule, always on: Profile.lua `RG.QuestAbandoned`): dropped green or grey, until
it's taken again; dropped as too hard, until the next level, which is what the bot does when it gives up on one (with
that, all sixteen characters come out to the minute as without the rule).

`--goal fast|balanced|scenic` sets the setup answer the smart zone order weighs travel by. A run is the same every
time (no dice), so one run a character is enough, but one character isn't: a switch that saves an Orc five hours can
cost a Human eight, and one quest chain kept or cut can move a run by hours. Compare on several characters of both
sides before believing a number (the numbers so far are in tools/sources/BACKLOG.md).

### One zone in "Zone quests" mode (`--play-zone`)

```sh
lua5.1 tools/harness/run.lua --race Orc --class MAGE --level 56 --play-zone "Mount Hyjal" [--prereqs 1] [--verbose]
```

`--prereqs 1` counts the quests from other zones that the zone's chains need first as done, as for a player who
comes in on the route: Shen'dralas opens only after Desolace's chains, so without it the bot has nothing to do there.
The bot also collects the items for quests you take by handing them in (Salve via Hunting) and buys what the card
says to buy (a vendor's or the auction house's goods).

The route bot never uses the plan (`RG.Objective`) that "Zone quests" and the step card follow. This bot
(`zoneplay.lua`) picks the zone, starts at its first step's waypoint and does what the card says, one thing at a time:
the card's first item (pick up, hand in, or the objective to work on), at the card's waypoint. Then it looks at the card
again. It reports as guide problems: a card that heads with something you can't do yet (a hand-in whose objectives
aren't done), pickups and hand-ins the game refuses, a spot that isn't where the objective is, the card stuck on one
thing, trips back to a quest giver for something it could have done on the visit before, a quest in the log with no
place, and a card that sends you somewhere with nothing to do. When all the card has left is what the bot already gave up
on at this level (an elite, alone), that isn't a fault: the run ends there, "done for now", with each quest and the level
it could be done at. At the end it lists what the zone has left: quests still
in the log, and the zone's quests it never took, with the game's reason and what the guide's step says about them.

**Maps.** `sh tools/harness/maps.sh` builds `.cache/maps.lua` from the client's UiMap and UiMapAssignment tables
(wago.tools, for the build the `data/wago` branch has). It gives each map its real name and parent, so `RG.ZoneName`
and the guide's zone checks behave as in game. Map points become world positions, so distances are real yards, also
between zones, and travel between zones takes the walking time (capped at 10 minutes, standing in for flights).
Without the cache, every zone is 3,500 yards wide and unconnected.

**Class quests.** The tracker lists class quests beside the route ("Class quests: pick up now", `RG.ClassQuests`).
The bot does each one when the tracker says so and the quest is within 3 levels of its own. The world can't make a
quest harder for being above you, so this is the bot standing in for a player's judgement. It notes:

- when each class quest was listed and when it was done;
- which ones the tracker called "pick up now" 4 or more levels before the quest's level.

**The zone path.** The bot records the zones it goes through, with levels (`--play-dump FILE` writes the path and
the class quests as JSON). The report counts how often it goes back to a zone it had left, which shows how much the
guide mixes zones.

**Trips back.** At every quest giver the bot visits, it notes which of the route's quests that giver could hand it
right then. Coming back later, after walking away, to take one of those is listed under "Trips back": a visit the
guide could have saved (Gryan Stoutmantle's next People's Militia, offered the moment you hand in the one before).
They're listed but not counted as guide problems yet.

**Quests that start from an object or item.** The route only lists quests handed out by an NPC. Some quests start
from an object instead (a crate, a corpse, a letter) or from an item that drops. When a step's quests all wait on
one of those, the bot goes where it starts, takes it, does it and hands it in, as a player who came across it would.
`sh tools/harness/starters.sh` builds where they start (`.cache/starters.lua`, from QuestieDB: a few minutes the first
time). Without it, the bot finds them wherever it stands.

**Items and gear.** The world has bags (a backpack and four 10-slot bags), equipped gear, and the client's item
cache: as in the game, `GetItemInfo` answers a moment after an item is first asked about. Item facts come from
LibItemDB's WoW Forever tables (`items.lua`), copied out of the `data/itemdb` branch into
`tools/harness/.cache/itemdb` on the first `--play` run. Run `git fetch origin data/itemdb` if that fails; without
them the bot plays with no items.

- **Quest rewards:** there is no reward table in the repo, so a quest offers the items the class gear lists
  (`RG.CLASS_GEAR`, `RG.CLASS_GEAR_A`, every class) name as its reward. The add-on's own auto-reward picks; if it
  doesn't, the bot takes the choice `RG.Compare` scores best.
- **Quest items:** an item objective puts the items in the bags, and they go at hand-in.
- **Equipping:** after each hand-in and level-up, the bot equips whatever `RG.Compare` calls an upgrade.
- **Selling:** every 10 hand-ins (or with full bags) it visits a vendor. The add-on gets its turn first, then the
  bot sells grey items and gear that isn't an upgrade.
- **Tooltips:** item tooltips (`SetHyperlink`, `SetBagItem`, `C_TooltipInfo`) carry the item's lines, so the
  add-on's tooltip hooks and stat parsing run on real items.

Gear adds two guide problems:

- **downgrade:** an item the add-on called an upgrade made the whole outfit worse by the add-on's own scoring,
  for example a shield that takes off a two-hander;
- **flip-flop:** an item and the one it replaced are both called upgrades.

The report also gives the add-on's score for everything worn at levels 10, 20, ... (`--verbose` lists the
gear worn at the end).

What it can't judge: the clock is a model (above), so hours are for comparing routes, not a promise. Without the
facts cache the counts and XP are made up, and without the maps cache zones are a guess and unconnected. There are
no deaths, other players or Auction House, a dungeon run is a fixed time and XP (above), and quest rewards are only the ones the gear lists know.

Note: the bot follows the leveling route (`RG.CurrentRouteEntry`, `RG.NextStep`...), which in game is the
"Leveling route (WIP)" setting, `routeGuide`. That setting is off by default, so its problems reach the players
who switch it on.

## Hand-written checks (`--checks`)

```sh
lua5.1 tools/harness/run.lua --checks                        # all of them (~15 seconds)
lua5.1 tools/harness/run.lua --checks --only reload          # those whose name contains "reload"
lua5.1 tools/harness/run.lua --checks --verbose              # also why each known bug fails
lua5.1 tools/harness/run.lua --checks --questie              # all of them beside Questie (the stand-in)
lua5.1 tools/harness/run.lua --checks --jobs 4               # 4 at a time (default: one per processor)
```

Small, exact tests in the simulated world, for what the bot can't judge. They live in `checks/*.lua`, and
`checks.lua` describes the format. Each check runs in a fresh game of its own. A check with a `reload` part runs a
second time, as a `/reload`: it uses the first run's saved data (`WaypathDB`) and the same world (quests done,
level, bags).

- `checks/tracker.lua`:
  - an accepted quest is on the tracker with its progress;
  - progress and "hand in" show on the tracker;
  - the arrow goes to the objective, then to the hand-in;
  - walking closer lowers the distance shown.
- `checks/reload.lua`:
  - hand-ticked steps, settings and quest progress survive a `/reload`;
  - an old RetGear install's data moves into `WaypathDB`, once.
- `checks/bugs.lua`: one check per bug the bot found, each marked `known` with the reason. A known bug that fails
  shows as `KNOWN`, not a failure. Once it passes, it shows as `FIXED?`: remove its `known` line, and from then on
  it guards against the bug coming back.

A check gets a `T` with:

- **Quests:** `T.accept(id)`, `T.work(id)`, `T.handIn(id)`, `T.complete(id)`.
- **The character:** `T.setLevel(n)`, `T.go({map, x, y})`.
- **Items:** `T.give(itemID)`, `T.equip(itemID)`.
- **Reading the screen:** `T.tracker()` and `T.trackerFind(pattern)` (the tracker's text), `T.arrow()` (where the
  map pin is).
- **Commands:** `T.slash("/wp ...")`.
- **Time:** `T.step(seconds)`. The game's clock is the real time plus the time played. A check that plays a while
  through something counted by the day (once a day, today's runs) sets `noon = true`, which starts it at noon today.
  Otherwise, run after about 23:30, it crosses midnight partway through.
- **Assertions:** `T.ok(cond, msg)`, `T.eq(got, want, msg)`.
- **The internals:** `T.RG`, `T.Wd` (the world) and `T.Inv` (bags and gear), for anything else.

The runner exits 1 when a check fails (not for known bugs).

## Checking the harness itself

`selftest/` is a tiny fake add-on with planted bugs. Each one is marked `EXPECT` in `Bad.lua`.

```sh
lua5.1 tools/harness/run.lua --toc tools/harness/selftest/SelfTest.toc
```

It must fail with 3 Lua errors and 5 taint writes, each at the line marked in `Bad.lua`. Run it after changing
`wow.lua` or `drive.lua`.

## Measuring: time, garbage and text that leaves its box

`tools/perf` builds on the harness: who costs time and garbage scene by scene (killing and looting, walking, a fight,
each page of the main window), each file's cost at login, and every piece of text that reaches outside its box on
every page at several window and text sizes. See `tools/perf/README.md`.
