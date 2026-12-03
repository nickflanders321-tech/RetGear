# Waypath+ improvement backlog

Known gaps, in rough priority order. Every twice-weekly update works on this list even
when no guide changed: it fixes at least one item (more when they're small), moves it to
"Done" with the version, and adds anything new it notices (from guides, from the audit and
cross-check warnings, or from players' bug reports). Keep entries short and concrete.

## To do

- Ordered Guide, what's left of the hours (2026-12-03; what made it the fastest route is under Done). On the bot's
  clock the guide takes eight characters to 60 in 143.2 h on average, where it took 178.1. Anything new goes in as a
  switch in `RG.TRY` that is off, measured on several characters of both sides before it's a default
  (tools/harness/README.md, "Trying a route idea"). What the runs point at:
  - Kills on mobs above you: in the whole-zone run of an Orc, 31 of 76 kill hours were on mobs 3 to 5 levels above
    (72 s a kill against 41 s at your level). The gate holds a quest by its own level; a zone's plan could take its
    low quests first.
  - Travel, about 37 h still: more trips than the zones need. `--verbose` prints each as a `TRIP` line with the step
    it was for. One kind is known: with the whole zone planned, a hand-in outside the zone is a trip, and what its
    giver has next isn't in the plan until the hand-in is done (Seeking Spiritual Aid at Islen Waterseer in the
    Barrens, then Cleansed Water Returns to Felwood from her: the card does say to pick it up once you've handed in,
    check `guide-follow-up-pickup`; the plan made before can't count on it).
  - A zone entered too early: Thousand Needles from 25 gives 12k XP an hour beside Hillsbrad's 20k at the same
    levels. The level windows below, moved to the fit, are the thing to try.
  - Routes/NotWorth.lua wants a look from someone who plays: the clock counts XP, the add-on keeps gear-guide
    rewards, and nothing knows a reward that is neither (tools/routes/worth_keep.json is for those, and empty). The
    chains to look at first: Highway Robbery (79229), Grant's Shield (79362), Silvia's Sword (79363). Build the list
    again after the route changes (tools/routes/README.md). A second pass over runs made with the list (169 quests)
    gained 1.4 h with three characters slower: not taken.
  - The rules hold wherever the tracker follows the Ordered Guide: the main window's Route page lists a zone's steps
    with RG.StepQuestLines, so its Zone Quests view shows the guide's waits too while the tracker is on the guide.
    Give StepQuestLines a way to be asked for every quest.
  - The same-mob grouping in tools/routes/gen.py reaches Routes/Generated.lua at the next rebuild (86 to 99 quests
    move; under an hour either way).
  - The sleeping bag (Journey > Misc): a line on the tracker when its 2 hours are about to run out would be worth more
    than the page (1 minute asleep starts them over, 3 once they've run out). It's the buff reminder of player request
    #10 in small: not built.
  - Seen only on the clock's real XP (the test tiers' bots run without `facts.sh`'s cache and pass): an Orc reaches
    The Hinterlands' step 4 "Atal'ai Exile: Return to Fel'Zerul" (1444) at 48 with The Atal'ai Exile (1429, Swamp of
    Sorrows|38 step 6) never done, because the Swamp's entry ended at 45 first; and the guide's waypoint isn't at the
    world's objective for Natural Materials (3128), Battle of Hillsbrad (528), Harpies Threaten (6282), The Trogg
    Threat (267) and Prowlers of the Barrens (903), about one a run (the bot walks to its own spot and says so).
  - Level windows against what the zones' quests suit (each zone alone, no travel: the levels at which 60% of its
    quests can be done and they give within 10% of their best XP an hour, at the mobs' own levels). Horde: Stonetalon
    25-26 (written 18-27), Thousand Needles 31-36 (26-35), Stranglethorn 40-45 (32-45), Shen'dralas 40-48 (38-43),
    Tanaris 46-51 (41-50), Feralas 44-50 (42-50), The Hinterlands 49-52 (44-52), Azshara 47-58 (50-58). Alliance:
    Darkshore 18-21 (12-21), Redridge 20-22 (15-24), Ashenvale 28-32 (20-30), Wetlands 28-32 (21-31), Duskwood 25-33
    (22-30), Hillsbrad 31-37 (22-35), Stranglethorn 40-45 (32-48), Feralas 44-51 (41-48), Tanaris 46-51 (41-50),
    Searing Gorge 47-53 (45-50), Winterspring 56-60 (53-59). The rest agree within two levels.
- Zone quests doesn't offer a quest you're standing at (2026-12-02, the user's report, level 59 Orc Mage in Mount
  Hyjal): Marn Euhorn (68.3, 46.7) offered Rootwork (92016) in his quest window, but the tracker in Zone quests had
  no step to pick it up: its first step was "Pick up Highfeather Helper" 626 yd away, and the six steps shown had no
  Marn Euhorn line. The quest is in the route: Routes/Generated.lua's step "Marn Euhorn (levels 59-60): Cleansing
  Winds, Power Wash, Rootwork, Arch Absolution" (92017, 96301, 92016, 96302), and Rootwork needs Cleansing Winds
  (ps = 92017), so the user had met that. Not looked into yet. To check: is that step among the "+15 more steps" and
  only ordered late (the step's level, or the smart step order not counting "you're standing at its giver"), or is it
  held back; and whether a quest whose giver you're talking to should always get a pick-up line. Reproduce with
  `--play-zone "Mount Hyjal" --race Orc --class MAGE --level 59` before changing anything.
- Wrong places the route bot's trips showed (2026-12-02; `--play --card --verbose` prints a `TRIP` line for every trip
  to another zone, and a Horde character in Dun Morogh stands out). None fixed yet except the last:
  - The Great Outdoors (the camping quest, one version for each starting zone: 96604 Durotar, 96605 Mulgore, 96607
    Tirisfal, 96606 Teldrassil, 96101 Raan Wildwind's; right only for 95998 Elwynn and 96608 Dun Morogh): its two
    Basic Campfire objectives (object 460003) have spots only in Dun Morogh (46.7, 53.8) and Elwynn (44.9, 63.2),
    beside those two givers, in every version. With the whole zone planned (Zone Quests) an Orc is sent from Durotar to
    Dun Morogh: 25 minutes each way for a level 6 quest. Each version's campfire is surely beside its own giver, but
    no source says so: until one does, drop a spot that sits at another version's giver (the versions exclude each
    other, `x`), so the objective has no place.
  - Memory Mist (96303, Mount Hyjal): its objective "Wisp" got the spots of Darnassus's wisps (NPC 3681), so a Horde
    character is walked from Moonglade to Darnassus. It's one of the quests with no place in any source (Open
    questions): a kill-credit name that matches a creature somewhere else entirely shouldn't take its spots.
  - Item objectives lead to the mob with the highest drop chance, even when there's only one of it: Raptor Thieves
    (869, level 13) lists Ishamuhale first (100%, one spawn, level 19), then the Sunscale raptors (80%, everywhere), so
    the first spot is Ishamuhale's. In `tools/objectives/gen.py` order an item's mobs by chance times spawns (or put a
    mob with one or two spawns after any with five or more), and check the diff of Objectives.lua before taking it.
  - Investigate the Blue Recluse (1920, Alliance mages): its items' first spot is the Undercity one (85.6, 9.9; the
    Horde version's), the Stormwind one second. The bot's class quests go by the first spot and walked a Human to
    Undercity; check what the arrow picks in the game, and put the spot on the giver's map first.
  - **Fixed in the generator, in the file at the next rebuild:** the Alliance dungeon lists named the Horde giver of a
    quest with one on each side (Tabetha's Task "Anastasia Hartwell, Undercity", A Lesson in Literacy "Owen Thadd,
    Undercity"; `RG.GEN_DUNGEONS_A`). `tools/routes/gen.py` `dungeon_entry` now takes your side's giver first.
  - Real, but a poor trade: "... and that note you found" (79007) starts at the Burned-Out Remains in the Barrens and
    ends at the ones in Westfall for the Horde (QuestieDB and Polestar's forever-db agree; the Alliance's 79008 is the
    mirror image). The route did it at level 20 from The Barrens' step 8: 35 minutes there and back for 1,750 XP.
    **Settled 2026-12-03:** it's the first quest of the sleeping bag's line, which has its own page now (Journey >
    Misc) and is left out of the guides.
- Beads for Brerufa (93925, Mount Hyjal) is a repeatable quest and shouldn't be in the guides (2026-12-02, the user's
  report with a screenshot: Zone Quests' current step was "Pick up Beads for Brerufa" at 0 yd, standing at Brerufa
  under the blue repeatable-quest mark). QuestieDB's Forever data doesn't flag it (no `rep=true` in Objectives.lua: the
  generator only reads the special flag, `tools/objectives/gen.py` `sflags & 1`), so the route has it for both sides:
  Routes/Generated.lua "Brerufa (level 54): Beads for Brerufa." and "Brerufa (levels 54-57): Balance Through Strength,
  Beads for Brerufa." To do: a hand-checked mark for it (a "repeatable" key on its entry in
  `tools/objectives/requires.json`, read where the flag is), so the data says `rep=true` and the route generator and
  the trackers leave it out as they do other repeatables; then look for its kind: other "Beads for ..." and
  reputation hand-ins in the new zones that start and end at one NPC with no objective in the data.
- Wormwing Pinfeathers drop every time, one or two a kill (2026-12-02, the user's report from play, with a screenshot of
  the step card: Highfeather Helper, 92147, Mount Hyjal, 14 of 18 feathers after 10 kills). They drop from all five
  Wormwing harpies the card lists (Wormwing Harpy, Windwitch, Ambusher, Fledgling, Zarrat Wormwing; item 268997). The
  data has no rate for the item (no chances on the objective in Objectives.lua: none of the three rate sources knows
  it), so the card's table shows no rate and the bot's clock takes 35% (52 kills where about 12 do). To do: (1) a
  hand-kept file of rates seen in play, read before the sources' (`tools/objectives/gen.py` `CHANCE`; say who saw it
  and when), with this as its first entry: 100%, 1 to 2 each; (2) the card counts one drop a kill ("Kills 10, Drops
  10" beside 14 feathers) and its "About 4 kills to go" is feathers left, not kills: count what a kill gave
  (DropRecord.lua keeps kills and drops, `RG.db.drops`; StepView.lua draws the table) and divide by it; the bot's `dropRate` (tools/harness/world.lua) should take the same number; (3)
  "Your %" stayed "-" on every row with 4 kills and 4 drops: check how many kills it waits for, and whether 100% after
  a handful is worth showing.
- The CLUCK! quests start from an emote, not from talking to a giver (2026-12-02, the user's report): Cluck! (Riverglades)
  and Cluck! Cluck! (Mount Hyjal) are started by targeting a wild chicken and typing /chicken at it over and over until
  it offers the quest. To do: (1) a note on each that says so (hand-checked notes go in `tools/questnotes/notes.json`;
  the tracker shows them in the quest's tooltip); (2) keep both out of the Ordered Guide and Zone Quests until they're
  in your log (as `tools/objectives/requires.json`'s "unknown" does: `d.uk` in RG.QuestBlocked), unless the add-on can
  tell you're beside a wild chicken and offers it only then (the user's idea: your target's name, UnitName("target"),
  being "Wild Chicken" is the simplest sign; check it reads without taint). What the data has today: CLUCK! CLUCK! is
  96601 (starts and ends at Wild Chicken, NPC 265796, Mount Hyjal 14.4, 47.3; level 54; 1 Especially Delicious Berries,
  item 274958, at 13.5, 44.3). It's in no step of Routes/Generated.lua, so neither guide offers it now, but only by the
  generator's filters (not looked into which): make that deliberate. The Riverglades one isn't in Objectives.lua under
  that name; the only other is Classic's CLUCK! (3861, Westfall's Chicken, NPC 620, marked repeatable and "Children's
  Week"). Find the Riverglades quest's ID (QuestieDB's Forever data, or in game with its quest window open) before
  writing its note: only verified IDs.
- Trips back (2026-11-27): the bot lists every time it comes back to a quest giver for a quest it could have taken on
  the visit before (`--play`, "Trips back"). Steps of up to 14 quests (was 8) took a Human Mage's run to 60 from 87 to 83 and
  an Orc Warrior's from 89 to 76, with more quests done. Tried and dropped: taking quests up to 5 levels above you at a stop
  (more trips and stuck steps: the guide won't send you for them that early) and keeping each giver's quests in one step
  when a stop is split (no better than bigger steps; stuck steps at 8). What's left is mostly quests 4+ levels above you on
  the first visit and follow-ups the route puts in a later step: the in-game guide's "while you're there" pick-up (Guide.lua)
  is the place to look next. Count trips back as guide problems once they're down.
- Dungeon quests, a run mode (2026-11-29, the user's idea): inside the dungeon (GetInstanceInfo) the tracker becomes the
  run's checklist (quests to pick up inside, then each objective in boss order, ticked from the quest log, then what to
  hand in inside and after), maybe a line on a boss's tooltip (GameTooltip:HookScript, never replace it). Build it on the
  dungeon pages' boss lists and maps (DungeonLoot.lua, RG.DungeonBosses), not a second hand-kept boss order. Check in
  game whether Forever hides the player's position in instances (Classic does: no arrow there). Prototype on Dire Maul
  West first. (The quest card idea is the dungeon page's Quests pane; the tracker's "in the run" quests open it.)
- Dungeon quests with rules of their own (tribute runs, quests that go between dungeons, items to bring in) are hand-kept
  in RG.DUNGEON_NOTES (DungeonPrep.lua): the tracker and the dungeon page both read it. Add more there as they turn up
  (Dire Maul's other tribute-run quests, Jail Break, the Scholomance key quests...). The tracker's tooltip
  (RG.PrepQuestDetail) and the page's pane (DungeonPage.lua `objective`) still word a quest's objectives separately:
  make them one when either is next changed.
- Player request #10 (feature, waiting on the owner's decision): a WeakAuras-style reminder for missing buffs and
  consumables, and working as a companion to the OpenXP leveling add-on. Don't build either without the owner's go-ahead.

1. **Mount Hyjal still has no quests (Riverglades done in v1.31.0, Shen'dralas in v1.32.0):** QuestieDB's Forever data has only one
   Alliance quest there and no guide lists Horde hubs yet. Known so far: Steamwheedle ship
   from Tanaris to Powderfuse Port (or the new fork off the Redridge road), Horde flight point
   Rog'mar (links to Kargath, Flame Crest, Hammerfall, Stonard), Krol'dok Stronghold is a
   40-45 dungeon. Still no Horde hubs or quests anywhere on 2026-10-19 (the beta stops at 30).
   Add steps as soon as Horde quest data or a guide names the hubs. (Since 2026-10-23 the generator
   builds Riverglades, Mount Hyjal and Shen'dralas steps by itself as soon as their quests are in
   QuestieDB's Forever data, and adds any other unlisted zone with 12+ quests: check the result and
   write travel notes once launch data is in.)
   Since v1.9.0 the travel tips route into Riverglades (Steamwheedle ship, walk-ins from Redridge and the
   Burning Steppes, Rog'mar flights); since v1.12.0 also from the Badlands (north of Twilight's Shroud) and the
   Swamp of Sorrows (Redridge Pass), confirmed by Warcraft Wiki on top of Mmonster. Rog'mar's wind rider master
   is Grakna (59.6, 45.2; NPC 255993 in QuestieDB's Forever data).
   2026-11-05 (launch day +1): QuestieDB's Forever data unchanged since November 2, so still no Horde quests;
   Overgear and LFCarry (launch-updated) name only Rog'mar (59.6, 45.1) and the Redridge / Blackrock Pass walk-in.
   2026-11-06: QuestieDB's Forever data still unchanged (tree 010e05f); Warcraft Wiki lists Bolder'ok as a second
   Horde settlement (unconfirmed elsewhere, so not in the notes yet). Still no Horde quest names anywhere.
   2026-11-07: QuestieDB's Forever data still unchanged (tree f59c42a); Timesaver's new Riverglades guide confirms
   Bolder'ok (ogres, north), so the Horde route note names it since v1.19.0. Blizzard's November 6 hotfix fixes
   Riverglades quest items and Krek the Noxious, but still no Horde quest names published.
   2026-11-08: QuestieDB's Forever data unchanged since the November 8 01:25 UTC update (tree 394e044): still no
   Riverglades or Mount Hyjal quests (coverage.py: no steps), Shen'dralas still only 4 Horde quests. wowforeverleveling.com
   (updated November 7) names the same two Horde hubs and no quests.
   2026-11-09: QuestieDB's Forever data unchanged (tree a32e1fd, its November 8 update): still no Riverglades or Mount
   Hyjal steps, Shen'dralas 4 Horde quests. Krol'dok Stronghold's entrance (cave west of the fortress gates, 37.5, 37.5)
   and its Horde turn-in Krom'rosh (Rog'mar, in QuestieDB's NPC data) are in the route since v1.26.0; Rog'mar now gets a pin.
   2026-11-10: QuestieDB's Forever data unchanged (tree f9a90a1): still no Riverglades or Mount Hyjal steps, Shen'dralas 4
   Horde quests. Bind on Forever (client files of 1.60.1.70862) confirms Rog'mar (flight node 3203, subzone level 38) and
   lists a retired "zzOLD Bolder'ok" flight node: Bolder'ok stays in the note as the ogres' settlement, but has no flight path.
   2026-11-11 (v1.31.0): **Riverglades done.** QuestieDB's November 10 data brought its quests (Horde 11 steps / 17 quests
   from Rog'mar, Powderfuse Port and Bolder'ok; Alliance 16 steps / 26 quests from Farholde Keep and around); the route notes
   for both factions name the hubs and givers, the Horde breadcrumb Report to Rog'mar (Commander Aggro'gosh, Grom'gol) and the
   Alliance walk-in are travel tips, and the Rog'mar, Farholde Keep and Mount Hyjal (Bluebell) flight masters are in
   FlightPaths.lua. Still open here: **Mount Hyjal** (no steps: no quests in the data yet) and **Shen'dralas** (Horde 5 quests,
   thin); about a third of the Riverglades quests (Jom-jom's Escape, The Rog'mar Situation, Hunting the Hunters, WANTED:
   Blademaster Kaijo...) have no giver in the data yet, so they appear once it does. Powderfuse Port's flight master (neutral
   nodes 3274/3275 in the client) isn't in the data: add it when it is.
   2026-11-12 (v1.32.0): **Shen'dralas done.** QuestieDB's Forever data (tree 2b2c509) has its 18 quests (Horde 7 steps / 16 quests,
   Alliance 8 / 18): Uthek the Wise (Gelkis Village, Desolace; both factions) and Warug (Magram Village; Alliance only) give Valley of
   Bones; Nerlokh and Rokren (Gelkis side) and Orgrul and Hagiak (Magram side) give the rest; Checking Things Out is Horde only. Route
   notes and a level 38 travel tip for both factions; no flight point inside (Shadowprey Village / Nijel's Point). Riverglades grew to
   Horde 28 steps / 64 quests and Alliance 31 / 75. Still open: **Mount Hyjal** (no quests in the data yet; coverage.py: no steps).
   2026-11-16 (v1.45.0): **Mount Hyjal started.** QuestieDB's Forever data has had Hyjal quests since November 10 (Horde 7 steps / 13
   quests, Alliance 9 / 16), but the game has 102 (ForeverChanges, levels 56-60). Route notes for both factions now name Elderwild,
   the shared camp in the far west (Horde: Zet'gan, Kal'tinzan, Ortak Lomgok, breadcrumb Grain of Memory from Abigail Sawyer in
   Undercity; Alliance: Sefira Everbright, Daythor Brellan, Hnaz Blunderflame, Johun "Punchy" Dillas, breadcrumb Unsealing Blackthorne
   Pact from Mathias Shaw). Still open: the other ~85 Hyjal quests (they appear as QuestieDB adds them; check the hubs then: the
   night elf village by the World Tree and the Shrine of Aviana), and whether Elderwild has a flight master or inn.
   2026-11-23 (v1.60.0): QuestieDB's Forever data (tree 9f55c12) plus Polestar's fixes now give Horde 37 steps / 70 quests and Alliance
   41 / 77 (of about 100). The window starts at 57 (was 58; all six guides start at 55-57 and many Horde quests are level 57; MOVED_STEPS
   keeps progress). The Horde note names Thark Gorax (80, 71; Farsight Guided) and Ketharas (73, 82) on the road in; both notes name the
   Summit of Eternity's inn (Sebelia) and flight master (Fayran Elthas) and the group elites. Still open: the remaining ~30 quests, and
   Polestar's level for Final Death (Horde, 57) vs Bind on Forever's 59.
2. **Dungeon steps need an in-game check:** Excavation Site, City of Dalaran, Gnomeregan,
   Razorfen Downs and the Temple of Atal'Hakkar got steps in v0.55.0 from Forever beta
   guides (entrances, bosses, quest order). Confirm the Dalaran Horde key chain
   (Prison Break In ... Heart of Disruption) and the Atal'Hakkar statue order in game.
3. **Professions 225-300 use the Classic route** (Alchemy, Blacksmithing, Enchanting,
   Engineering, First Aid, Leatherworking, Tailoring). Replace with WoW Forever's route as
   soon as wow-professions.com or wowtbc.gg publish it (2026-10-19: wow-professions.com still
   calls its 225-300 untested and adapted from Classic; the beta stops at 225).
4. **Fishing: a few WoW Forever items still lack a source.** Pole and lure bonuses are
   confirmed as the Classic values on build 1.60.1.70532 (Endgame Tools: Big Iron +20; Warcraft
   Tavern's list), so the bigger beta numbers wofwforever.com reported are dropped (2026-10-26).
   The Ravaged Fishing Pole (+15, Fishing 50, level 20; foreverchanges.pro) is in the list since
   v1.6.0 but where it drops isn't published. Same for the new lures and the Wide-Brimmed Fishing
   Hat. Fill in the "how" texts in Fish.lua RG.FISH_GEAR when a source names them.
   2026-11-07: Warcraft Wiki (patch 1.60.1, Fishing 50, level 20), ForeverChanges and QuestieDB's Forever item data
   (no drop, vendor or quest) still give no source for the Ravaged Fishing Pole (285094) or the Wide-Brimmed
   Fishing Hat (259846, level 48).
5. **Route steps without a map pin:** 46 of 82 hand-written steps have one (v1.4.0). Most
   of the rest are steps inside a dungeon, where a pin wouldn't help; still open: Old Fire Eye
   (Paladin Wolf's Bane finale, not in the Forever NPC data) and Olric Frostvale.
6. **Gear guide gaps at level 20:** most classes have no Head piece listed before 20, and
   some no Shoulder (see the audit's "gaps"). Add quest or dungeon pieces where guides
   name them.
7. **Pre-raid gear for 2nd specs:** only Holy Paladin has hand-picked items
   (SecondSpec.lua `RG.SPEC_HAND`). Add named pre-raid items for the other specs as
   Forever guides publish them.
8. **Dungeon drops are Classic-era** for several dungeons until Forever loot tables are
   confirmed (wowtbc.gg loot tables).
9. ~~WoW Forever's new crafting recipes are not in the gear guide~~ **Done (2026-11-10):** the game client's own tables
   (wago.tools DB2 export of the `wowf` build, .github/workflows/fetch-wago.yml -> data/wago branch) give each craft's item,
   the recipe item that teaches it and the skill it needs; QuestieDB gives where the recipe comes from, including the
   Merchant's Favor vendors (Waylaid Crates). tools/gear/gen.py --wago. Still open: relics (idols, librams, totems) have
   no slot in the gear guide.

10. **Camp blueprints without a source** (Camp.lua "Blueprint source not found yet"): the Expert Campfire and every
   skill-300 object except the Trapper's Workbench. QuestieDB's Forever item data has the blueprint items for the
   Anarchist's Workbench (273117) and Plague Doctor's Laboratory (273118) but no drop yet; Mmonster and
   wow-professions.com (2026-11-08) list them all as unknown. Fill in as soon as QuestieDB or a guide names a drop.
   2026-11-16 (v1.45.0): QuestieDB's Forever item data now names four: Expert Campfire (Slavecrusher Grox, Krol'dok Stronghold; Warcraft
   Wiki agrees), Iron Oven (Quartermaster Zigris, LBRS), Fishing Hut (Jammal'an the Prophet, Sunken Temple), Molten Foundry (Ambassador
   Flamelash, BRD). Still unknown: Alchemy Laboratory, Master Forge, Arcane Forge, Anarchist's Workbench, Sewing Machine, Loom, Seed
   Hybridizer, Plague Doctor's Laboratory.
   **Done (v1.60.0):** QuestieDB's Forever item data now names every one: Alchemy Laboratory (Ras Frostwhisper, Scholomance), Master Forge
   (Golem Lord Argelmach, BRD), Arcane Forge (Nanaya, The Shaper's Terrace per Warcraft Wiki; no spawn in the data), Anarchist's Workbench
   (Ezra Grimm, Stratholme), Sewing Machine (Vectus, Scholomance), Loom (Baroness Anastari, Stratholme), Seed Hybridizer (Tendris Warpwood,
   Dire Maul West), Plague Doctor's Laboratory (Doctor Theolen Krastinov, Scholomance). Give Nanaya a pin once the data has her spawn.

11. **Dungeon quests not in QuestieDB yet:** Ancient Gurubashi Idol (Mazu'kon, Mulgore), A Token of Vengeance, Tome of
   Twilight and Eye of Mugg (Krom'rosh) are in Mmonster's guides but not in the Forever quest data, so they're only named
   in the step text. Add them to H.dungeons (and their Alliance versions) once the data has them (2026-11-09).
   Same for Alcaz Prison (Mmonster: The Dragon's Journal, Alliance, from Blazeroar's drop), Blackmaw Hold (quest items
   Claws of the Great Bear, Blackmaw Ritual Totem, Tusks of the Unbroken, Head of Varrox Bleakhoof) and The Shaper's
   Terrace (Freya's Sigil, Stone Heart of the Watcher): their quests and givers haven't been found yet (2026-11-09).
12. **Blackmaw Hold's portal:** the pin is the tunnel mouth (38.7, 33.4 Azshara, both guides); the portal itself is at the
   top of the tunnel (Mmonster 34.9, 23.8 on the Azshara map, Warcraft Tavern 66.6, 84.4 on the Winterspring map). Check in
   game which map the game shows there before adding a second pin.

## Open questions

- Mount Hyjal raids (2026-11-30): expcarry's Hyjal guide (updated November 26) says Hyjal Summit and the Barrow Deeps open on
  December 9, 2026. Not confirmed by Blizzard yet; when they open, check the raid menu (RaidGear.lua) and the Molten Core
  questions below.

- Attunement to the Core (7848, Lothos Riftwaker, Blackrock Mountain) (2026-11-29): Dungeon Journal lists it under
  Blackrock Depths, but Polestar's corrections remove it (live quest scans 19-22 November, two in-game checks: not
  offered while the Molten Core isn't open on Forever). Left out of `tools/routes/dungeon_lists.py`'s effect for now (the
  generator drops it). Revisit when the Molten Core opens.
  A Binding Contract (7604, Lokhtos Darkbargainer inside Blackrock Depths, level 60) is out of the list too (2026-11-30, the
  user's call): it needs a Sulfuron Ingot from Golemagg in the Molten Core. Put `(7604, 'B')` back in Blackrock Depths' list
  when the Molten Core opens.

- Rapid Escape (8152, Western & Eastern Plaguelands, after River Ends): it starts at the Argent Wayfinder, but QuestieDB's Forever data has no finisher, so the guide can't send you to hand it in (the zone bot ends with it "done, not handed in"). Its follow-up Argent Arbiter (97986) starts from the Argent Medic at Light's Hope, so it probably ends there: check in game and add it to tools/objectives (2026-11-28).
- Quests with an event or a place as their objective and no place in any source (2026-11-26): about 70 of the route's quests (the Duskwood missions, Water of Hyjal, Memory Mist, Bait the Beast, Dutiful Steps, A Dark Threat Looms, A Plague Upon Thee...). QuestieDB has no triggerEnd or extraObjectives for them, Wowhead's Forever pages give no coordinates, their credit NPCs have no spawns, and Polestar's guides skip them (tools/objectives/gen.py --guides reads Polestar's guides, GPL-3.0, for the rest). Until a source turns up, the add-on learns these spots from play and `/wp share`; a place a source confirms goes in `tools/objectives/places.json` with its URL. Warcraft Tavern's guides were ruled out: their terms forbid copying.

- Blackrock Depths: Attunement to the Core (7848, Lothos Riftwaker in Blackrock Mountain; its Core Fragment is inside BRD) isn't in our quest data (Objectives.lua comes from QuestieDB's Forever data), so Preobtain Dungeon Quests can't list it. Check whether QuestieDB's Forever data has it under another ID before adding it (2026-11-26). (The two hand-written dungeon quests that matched nothing are fixed in v1.68.0.)

- Guides disagree on Thousand Needles (Forever Era 25-35, Decarebia 20-30, Endgame Tools 23-40) and Arathi Highlands (all say 30-40, but Forever's own quest data starts at 33). Our windows: Horde TN 26-35, Arathi 33-40 (2026-10-16).
- Blizzard's October 8 beta notes raise the Desolace Valley of Bones Gelkis and Magram quests to level 35 (was 30); QuestieDB's Forever data still says 30 (2026-10-19). The Desolace route note mentions it; follow the quest data until it changes.
- Searing Gorge (guides 43-53, ours 48-54) and Horde Azshara (guides 45-55, ours 50-58): Forever's own quest data backs our windows (Searing Gorge quests: a quarter below 48, median 50; Azshara median 57), so they stay (2026-10-19).
- Shen'dralas: Leprestore 40-50 (2026-10-14), Skycoach 40-45 (2026-09-30, "40+, not confirmed"), Eternadex's route window 41-43 (2026-10-18), Mmonster no range yet (2026-10-21); ours is 38-43. Guides agree it starts around 40, so it may move up 2 levels; wait for launch quest data before moving it (2026-11-02).
- Ruins of Lordaeron: Blizzard's November 2 launch notes say every dungeon quest needs level 15; QuestieDB's Forever data still has 16 for The New Plague, Crest of Lordaeron and Unending Torment (2026-11-05). The route note says 15, the route entry stays at 16; drop the entry to 15 (with MOVED_STEPS) once the quest data agrees. 2026-11-07: Blizzard's November 6 hotfix had to lower Unending Torment (Horde) from 16 to 15 on the live realms, so the launch notes' "15" wasn't live for every quest; QuestieDB still says 16 for all three. The Paladin step says 15 for Unending Torment; the entry stays at 16.
- Shen'dralas, 2026-11-06: eXputer (2026-10-28) reports guides split between 40-45 and 45-53. Ours stays 38-43
  until launch quest data is in QuestieDB.
- Mount Hyjal: guides 55-60 (Mmonster, wowforeverleveling.com), 56-60 (ForeverChanges quest levels, minimum 54), 60 (Skycoach); ours
  58-60. The Horde quests in the data are levels 57-60, so 58 stays for now; consider 57 once more Hyjal quests are in the data (2026-11-16). **Settled 2026-11-23:** Polestar (56-58, November 21) and Bind on Forever (55-60) agree, the data has 70 Horde quests from level 57: the window is 57-60 since v1.60.0.
- Zephras Isle (Horde Skyborne start), 2026-11-25: QuestieDB's Forever data gives The Grand Skyseer (92700) and Confront
  Lorthuna (92646) to Tauren only (races 32, `ra="T"` in Objectives.lua), yet Skyborne quests in the same zone need them
  first: A Grand Adventure (92708), The Broken Construct (93735), Unwelcome Spirits (93736), The Fate of Zephras (93836).
  Either the race mark is wrong (Skyborne should have them) or those four can never be taken by a Skyborne character. The
  route generator keeps them and lists them under "check the data" when it runs. Check in game whether a Horde Skyborne
  is offered The Grand Skyseer. The same list (14 lines on the 2026-11-23 data) also has: Theldurin the Lost (687,
  Horde) needs Myzrael's Allies (653), and The Stone Circle (3444) needs The Sunken Temple (3445), both marked for the
  other faction; and the Alliance Desolace and Shen'dralas steps' Facing the Truth (93041), Checking Things Out (93122),
  Long-Term Solutions (93072) and Threat of Starvation (93129) need Nerlokh's and Bristleback Retreat quests (93035,
  93037, 93062, 93066) that the data gives only to the Horde.
- Add guide disagreements here (what each source says, and the date).

## Done

- 2026-12-03 (on brad/dev): the Ordered Guide is the fastest route to 60 (the user's request: "shortest ordered
  playtime to lvl 60"). Measured with the route bot following the step card on a clock (`--play --card --levels
  --until-level 60`; tools/harness/README.md), eight characters, four a side: Orc, Undead, Troll, Tauren; Human, Night
  Elf, Dwarf, Gnome. The hours are the bot's, for comparing routes, not a real /played. Before: 178.1 h on average
  (Horde 169.0, Alliance 187.2). Now: 143.2 h (Horde 141.3, Alliance 145.0), 19.6% less, 23 to 46 h off every character.
  The guide's rules are `RG.TRY_DEFAULT` (Profile.lua), each measured before it went in:
  - `wide` with `stay 3` (the guide plans the whole zone of its route entry, as Zone Quests does, and the zone stays
    while its quests are in your log): 154.1 h. Travel between zones 58 h -> 39.5 h, trips back to a giver 385 -> 165
    over the eight runs. The tracker lists the plan's stops, as it does in Zone Quests.
  - `gate 4` and `elite 3` (a quest more than 4 levels above you waits; an elite one until you're 3 above it):
    148.4 h. A gate of 3 was better for the Horde and worse for the Alliance.
  - `leave` (the quests not worth their time are left out: Routes/NotWorth.lua, 117 quests in 61 chains that gave
    under half the run's XP an hour and took 8 minutes or more, built by tools/routes/worth.py; one whose chain rewards
    something in your gear guide stays): 143.5 h.
  - The user's same-NPC idea, `sameMob` (an objective waits for a quest to pick up close by that wants the same mob)
    and a grouping in tools/routes/gen.py: under an hour either way, because a kill already counts for every quest in
    your log and most such pairs are in it together.
  - Tried and dropped: `defer` (what's in a zone the route still goes to waits: 2 to 14 h slower, taken out again),
    `rare` and `late` (within 2 h either way; still switches, off), and a gate without `stay` (the guide left the
    Riverglades at 45 with 16 of its quests just picked up, the log stayed full to 60 and 42 pick-ups were refused).
  - The user's calls (2026-12-03): the Ordered Guide may leave out quests that aren't worth it; the Zone Quests
    guides should try to hit everything; the sleeping bag's quest line is for a Misc section after Flight Paths. So
    the rules are the Ordered Guide's alone (RG.QuestHeld; RG.QuestBlocked is what the game allows, for everything
    else), never Zone Quests' or My Quest Log's, and Journey has a Misc tab (Misc.lua): the Sleeping Bag, what it
    gives (3% more XP for 2 hours after 3 minutes asleep; 1 minute before they run out starts them over) and its six
    quests in order. The guides leave a Misc line's quests out, as they do a dungeon's (RG.QuestHiddenFromRoute).
  - Fixed on the way: Skip on a stop that lay on the way to the others left it the current step, in Zone Quests too
    (every order of the trip pays for a skipped stop once, so the look-ahead brought it straight back); `/wp try`
    changes a rule for one character (hidden).
- v1.68.0 (open question from 2026-11-26): hand-written dungeon quests now follow the quest data. "Into the Scarlet Monastery"
  is spelled "Into The Scarlet Monastery" in WoW Forever's data, so the three Scarlet Monastery wings listed it twice (the
  hand-written row never matched the generated one); fixed, and tools/audit/crosscheck.py now fails on a name whose
  capitals differ from the data (the add-on matches exactly). "Power in Uldaman" (Tabetha) is a Mage quest: Profile.lua now
  leaves a hand-written dungeon quest out when the quest data gives it only to other races or classes, so only Mages see it.
  Blizzard's November 23 and 25 hotfixes applied: Journeyman Riding from Justice and Retribution (Paladin) and Dreadsteed of
  Xoroth (Warlock), with the free catch-up trainers. wow.gg's Horde guide added to evidence.json (no window moves).

- 2026-11-27 (on brad/dev): the Sunken Temple chain (The Sunken Temple 3380/3445, The Stone Circle 3444, Into the Depths,
  Secret of the Circle) is in The Temple of Atal'Hakkar's dungeon list for both factions, not in Tanaris's questing steps:
  tools/routes/gen.py `DUNGEON_LEADS`, and area 1417 (SUNKEN_TEMPLE, where most of its quests are filed) added to the
  dungeon. The guide gets them only with the dungeon picked (user's decision). Mining: the plan smelts like
  wow-professions.com's guide (Copper, Tin, Bronze, Silver, Iron, Gold; mining 120-125, 138-155 and from 175).
- 2026-11-25 (v1.61.0, on brad/dev): the step view (StepView.lua, /wp stepview: the current step explained, with a 3D model
  of the mob or giver, or the item's icon) and item drop rates on the tracker's tooltips (Objectives.lua's item objectives
  carry mob IDs, item IDs and drop %), both approved by the owner on 2026-11-25. Route fixes: missing quests (item- and
  object-started, Camping, starting areas, capitals), class quests in the steps, less zone bouncing.
- v1.60.0: item 10 (camp blueprints) done: all eight missing sources from QuestieDB's Forever item data; item 1 (Mount Hyjal) moved on:
  window 57-60, 70 Horde quests, Horde road-in givers, Summit inn and flight master. Blizzard's November 16-20 hotfixes applied to
  Camp.lua (Fishing Rack lures for everyone, Seed Hybridizer failure chance). New: Agamaggan's Blood (93604) is no longer a dungeon quest
  (November 17 hotfix) but the quest data still files it under Razorfen Downs, so it stays in that list until QuestieDB moves it.

- v1.56.0: issues #39, #41, #42: the updated Blacksmithing, Tailoring and First Aid routes (branch claude/prof-guides-39-42)
  merged onto main, Professions/Generated.lua regenerated, audit, cross-check and tools/profs/check.py pass.

- v1.45.0: Mount Hyjal route notes and Elderwild hub for both factions (item 1, Hyjal part); four camp blueprint sources from QuestieDB
  (item 10, partial); Blizzard's November 13-14 hotfixes applied (dungeon XP 12-level rule on the dungeon cards, Wild Growth for
  Restoration Druids).

- v1.41.0: player report #10: the fishing HUD's duplicate "Go fishing" button. (A buff reminder shipped in v1.41.0 too,
  without the owner's go-ahead, and was removed in v1.41.1.)
- v1.32.0: Shen'dralas route notes, givers and travel tips for both factions (item 1, Shen'dralas part); Blizzard's November 10
  hotfixes applied (Journeyman Campfire at Cooking 90, Coarse Grinding Stone skill-ups to 90, gold from level 48+ quests); the
  two cross-check warnings fixed (Vambraces of the Sadist 55, Jumanza Grips 43 in WoW Forever's item data). Item 13 done: the
  November 10 class tuning is live and the 2nd Spec tab says so (pets 115% health, Stormstrike 100%/8 sec, Wrack and Soul Siphon,
  demons +15% health); Enhancement's leveling weights already put Strength first, so they stay.

- v1.31.0: Riverglades hubs, givers, flight points and travel tips for both factions (item 1, Riverglades part); WoW Forever's
  own flight masters in FlightPaths.lua; Blizzard's November 9 hotfixes applied (Drowned City, Alcaz Prison, Waylaid Crates,
  Felsteed riding).

- v1.29.0: Blizzard's November 8 hotfix (dungeon kill XP +50%) on the route's dungeon cards for both factions, with the
  guides' advice that follows from it (quests first; a second run pays off with a quick group).

- v1.27.0: Alcaz Prison, Blackmaw Hold and The Shaper's Terrace entrances (Warcraft Tavern and Mmonster agree): route notes for
  both factions, Horde steps, entrance pins via tools/waypoints/gen.py (item 11 done); the five new dungeons now get travel
  directions (Travel.lua DESTINATION; The Drowned City had none).

- v1.26.0: The Drowned City and Krol'dok Stronghold entrances (route notes for both factions, Horde steps,
  entrance pins via tools/waypoints/gen.py), the two Drowned City quests QuestieDB has as Horde dungeon quests, and a
  Rog'mar pin (item 1, partial).

- v1.22.0: Trapper's Workbench blueprint source from QuestieDB's Forever data (Houndmaster Loksey, Scarlet
  Monastery Library), in the Camping tab (item 10, partial; the guides still list it
  as unknown).

- v1.19.0: Blizzard's November 5-6 hotfixes applied: Tanning Rack at Leatherworking 125 (was 140), Zaetar's Spirit and
  Seed of Life after Princess Theradras (Maraudon, both factions), Unending Torment at 15, Lotheluum Starbreeze as
  the Zephras Isle Druid trainer; Bolder'ok named in the Horde Riverglades note (item 1, partial).

- v1.12.0: travel tips walk into Riverglades from the Badlands and the Swamp of Sorrows too (Warcraft Wiki +
  Mmonster); route notes for both factions name every way in and Rog'mar's wind rider master Grakna (item 1, partial).

- v1.10.0: the October 23-31 server hotfixes on the 2nd Spec tab (Righteous Fury at 10, Shadow Word: Death
  30% backlash) are confirmed by Blizzard's November 2 launch notes (open question closed); launch-build changes
  added (Bear Form 115% and Defensive Stance 80% threat, Totemic Call, Lava Burst and Frost Blast removed, shared
  trap cooldown, Mutilate moved to 31 points, Riptide, Stormstrike, Ice Lance); Ruins of Lordaeron quests at 15;
  training-cost gold tip. v1.9.3: the watcher reads the live `wowf` product (it was stuck on the beta's build).

- v1.9.0: travel tips know the new zones (Riverglades on the Eastern Kingdoms with the Steamwheedle
  ship and walk-ins, Shen'dralas from Desolace, Mount Hyjal from Winterspring with the Tainted
  Foothills flight path, the Zephras Isle skyship, the Valanaar inn); before, Riverglades was treated as
  Kalimdor and travel only sent you to Tanaris. 2nd Spec notes from the October 30-31 server hotfixes.
  Six new sources (SOURCES.md), evidence.json gains Mount Hyjal and second opinions on Shen'dralas.

- v1.7.0 (launch prep): new zones without quest data show "steps coming" (not "Done") and the
  tracker stays with one you're standing in; card packs cost coins from the launch on (were
  free forever); launch time fixed to 3 p.m. PST; the leaderboard channel waits for the default
  channels and spreads check-ins; CurseForge uploads go out as Release and always include the
  newest WoW Forever game version; CURSEFORGE.md rewritten to lead with leveling.

- v1.6.0: Fishing tab: the Blump Family Fishing Pole is marked as an Alliance quest reward for
  the Horde (it pointed Horde players at a quest they can't take), the new Ravaged Fishing Pole
  is listed, and the pole/lure bonuses were checked against the launch build (Classic values
  hold). New sources: ForeverChanges, Leprestore, Warcraft Tavern fishing, Endgame Tools items.

- 2026-10-23 (launch prep): new-zone generation (Riverglades, Mount Hyjal, Shen'dralas, plus any
  unlisted zone, RG.GEN_AUTO), Alliance Azshara moved to 54-60 from the quest data, route coverage
  report in CI (tools/audit/coverage.py), the watcher accepts any product name for the live build.

- v1.4.0: the last 4 "Horde quests not in Objectives.lua" were Alliance quests (only Alliance
  NPCs give them); the cross-check now skips them like the generator, so the list is clean.
  Paladin class steps got map pins (Bandarion Keep, the Frightened Paladin, and the SFK,
  Blackfathom and Deadmines entrances for Wolf's Bane); pins no longer shift after a step was
  removed. Fishing zones: Thousand Needles, Zephras Isle, Alcaz Island, Jaguero Isle and the
  fishable dungeons added from Wowhead's Forever table. Three giver-name warnings fixed.

- v0.55.0: route steps for Excavation Site, City of Dalaran, Gnomeregan, Razorfen Downs and
  the Temple of Atal'Hakkar (with entrance pins); fishing tab flags Classic-based zone skills
  and lists WoW Forever's new lures and hat.
- v0.54.0: Fishing tab lists everything fishing can bring up (tools/fishloot).
- v0.51.0: quest data keeps names, levels and prerequisites for every quest; the tracker
  follows the next unfinished zone; map pins stay aligned after class-only steps.
- v0.50.0: weapon lists read correctly for every class (no staves or fishing poles for
  Paladins); Alliance quests removed from Horde dungeon lists.
