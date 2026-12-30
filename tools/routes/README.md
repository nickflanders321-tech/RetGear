# Route generator

Builds `Routes/Generated.lua` from QuestieDB's merged WoW Forever data (see `tools/qdb`):

- **Starting-zone steps for every Horde race** (Orc and Troll: Valley of Trials, Durotar, The
  Barrens; Tauren: Camp Narache, Mulgore, The Barrens; Undead: Deathknell, Brill, Silverpine;
  Skyborne: Zephras Isle, Mulgore, The Barrens). The generator walks each zone like a player:
  it goes to the stop with the most quests you can take at your level, takes everything there
  (and the follow-ups handed out on the spot), and moves on, picking up any quests that fall
  behind your level first. Each step lists its quest IDs, so it ticks itself off when they're
  all turned in, and has a waypoint for the stop.
- **Whole quest chains.** Every quest in a step must have what it needs first on the way. Suppose a quest's earlier
  quest isn't on that race's route yet. For example, an Undead skips the Barrens at 12-20, so Serena Bloodfeather in
  the shared Barrens leg needs Harpy Lieutenants, which only the other races met. Then the earlier quest (and its own
  earlier quests) joins the leg. If the earlier quest can't be done on a questing route at all (a dungeon or raid
  quest, or one the data doesn't have), the quest is left out instead. The run lists every quest it left out, and
  why, as `left out: ...` lines. A quest whose earlier quest the data marks for other races only is kept and listed as
  `check the data: ...`: those race marks have been wrong before (see BACKLOG.md, Open questions).
- **Quests nobody can take now** are left out: `unavailable.json`, hand-kept in groups with the reason (Season of
  Discovery's, Classic's that WoW Forever replaced, a later phase's). When a phase opens, take its groups out and
  rebuild.
- **Dungeon quests** for every dungeon, from the hand-kept lists in `dungeon_lists.py` (quest IDs by faction, and
  each dungeon's level range; they follow the Dungeon Journal add-on, checked in game). The giver, where it starts
  and the waypoint come from the quest data; an ID it doesn't have is printed as `check the data: dungeon list: ...`
  and left out. Race- and class-only quests keep their letters so each character only sees its own. A dungeon a
  faction has quests in but no route entry for (Hall of Thanes for the Horde) is in `Routes/<Faction>.lua`'s
  `dungeons` with `from`/`to`: the tracker's dungeon menu, not the leveling guide.

```sh
sh tools/qdb/export.sh /tmp/qdb
lua5.1 tools/objectives/dump.lua /tmp/qdb/src/corrections/Forever/combined /tmp/forever.json
python3 tools/routes/gen.py /tmp/qdb /tmp/forever.json .
lua5.1 tools/audit/audit.lua        # every race/class still passes?
```

Legs and hub anchors (an NPC who stands at each town) are the `LEGS` and `ANCHORS` tables at
the top of `gen.py`. The route entries themselves (zone order, notes, travel tips) are in
`Races/<Race>.lua`.

A quest also moves to an earlier step of its zone when that step has a quest for the same mob (kill ten of them for
one, collect eight drops from them for the other), as long as it can be taken there; the run prints each as a
`same mob: ...` line.

## Quests not worth their time (`worth.py`)

Builds `Routes/NotWorth.lua` (`RG.NOT_WORTH`): the quests the Ordered Guide may leave out, because by the route bot's
own runs they cost its route more time than their XP is worth. The Ordered Guide is the fastest route and may leave
quests out; Zone Quests goes for every quest, so only the Ordered Guide asks the list (`RG.QuestLeftOut`,
Profile.lua), and it keeps a quest whose chain rewards something in your gear guide (the bot only counts XP).

It isn't part of `tools/watch/regenerate.sh`: it needs the bot's runs (about fifteen minutes for eight characters),
with the guide's own rules except this one (`--no-leave`: a quest that's left out is never done, so it can't be
judged) and `tools/harness/facts.sh`'s cache in place. After a change to the route:

```sh
for c in Orc:MAGE Scourge:WARRIOR Troll:HUNTER Tauren:SHAMAN Human:MAGE NightElf:HUNTER Dwarf:PALADIN Gnome:WARLOCK; do
  lua5.1 tools/harness/run.lua --play --card --until-level 60 --max-actions 30000 --race ${c%%:*} --class ${c##*:} \
    --no-leave --play-dump /tmp/worth-${c%%:*}.json &
done; wait
python3 tools/routes/worth.py --lua Routes/NotWorth.lua /tmp/worth-*.json
```

The header of `worth.py` says how a quest is judged (with the quests that need it, against the run's own XP an hour).

The list as it stands (2026-12-07): built again from sixteen runs (the weave's characters, two classes a race), with
the guide as it was by then: the dungeons on, Mount Hyjal first, and the reach rule in place of grinding
(`--no-leave --try reach=on --play-dump`). 104 quests for 124. Measured on the same sixteen: 2.0 h faster than the
list before it (Alliance 2.7 h, Horde 1.4 h; 14 of 16 characters), and 1.7 h with the old list kept beside it
(`--keep`), so the new one stands alone. It lists a few dungeon quests the bot ran errands for (Serpentbloom, Hurley
Blackbreath): the Ordered Guide doesn't ask about those (a dungeon's quests are DungeonWeave.lua's to collect or not).

The list before it (2026-12-04): the 2026-12-03 list, plus the chains the Horde's four runs without it judged not
worth their time (`worth.py --keep Routes/NotWorth.lua` on the Horde's dumps alone): The Forgotten Pools' chain, Catch
of the Day, Remote Contact. Built again from all eight runs it was 1.9 h slower on the bot's clock (the Alliance's
characters lost up to 11 h), and with the old list kept 0.9 h slower; the Horde's new chains alone took 0.65 h off the
Horde's runs and changed nothing for the Alliance. Measure a rebuilt list before taking it.
Then run the same characters with the list (no flag) and compare the hours with the `--no-leave` runs: a list is only
worth having if the runs say so. `worth_keep.json` names quests it must never list.

