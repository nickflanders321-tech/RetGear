# Waypath+ improvement backlog

Known gaps, in rough priority order. Every twice-weekly update works on this list even
when no guide changed: it fixes at least one item (more when they're small), moves it to
"Done" with the version, and adds anything new it notices (from guides, from the audit and
cross-check warnings, or from players' bug reports). Keep entries short and concrete.

## To do

- Library Books (Library.lua, 2027-01-01; the tracker's Misc mode, the user's pick: by trip, five awkward books a side
  left out). To check in the game: that the mage trainer's eight level 60 books count toward parts 1 to 3 (the add-on
  counts every book; Skip gets past a part the game doesn't offer yet), and where Magma or Lava?, Scourge: Undead
  Menace and Secrets of the Dreamers are (Wowhead and QuestieDB disagree; the first two's cards give both spots).
- Possible option, not decided (the user, 2026-12-30: wait for their go-ahead): each player's talent spec on the
  Guild and Everyone player panel, both dual specs, such as "Frost 10/0/41 (active)" and "Arcane 31/0/20".
  - Reading it: `C_SpecializationInfo.GetCombatConfigIDForSpecGroup(1 or 2)` gives either spec's talents, the inactive
    one too, and `GetActiveSpecGroup()` which is active (in Forever's client code: Blizzard_ClassTalentsFrame.lua uses
    it for the tab you aren't in). SimExport.lua's `talentRanks` reads the active one only; give it the config, then
    count each tree's points by RG.SIM_TALENTS (`SE.mainTree`). Add the call to Compat.lua's NEEDS. To check in the
    game first, on a character with dual spec; if the inactive one comes back nil, keep each spec from when it was active.
  - Sharing it: only a player's own copy can send it. It needs a new message kind in CompletionBoard.lua: older copies
    refuse a D| or X| with anything added. Under "Share my completion", with talents added to the switch's label;
    "Not shared yet" for older versions.
  - Showing it: the points beside the name (a hybrid's main tree says little), no name with no points or a tie, and
    druids as Feral (bear and cat share a tree).
- Reputation section (Reputation.lua, RepPage.lua; the user's ask of 2026-12-29, canvas "Waypath+ Reputation page"):
  built are All Reputations, Writs and Waylaid Crates, and what each standing gives for every faction (RepRewards.lua,
  tools/reps/gen.py, 2026-12-30; the cities by hand in Reputation.lua). Still open: how to earn it for the factions
  other than the supply one (the quest data's `rp` still lists Classic's Naxxramas quests, so it wasn't used; needs a
  source for WoW Forever), and what the Skyborne's own factions give (Windshapers, High Order). To check in the game:
  that Revered and Exalted add nothing to Honored's 10% (guides disagree), a few quartermasters' lists against
  RepRewards.lua, that a city sells its mounts to other races at Exalted (games.gg), the supply factions' IDs
  (2587 Horde, 2586 Alliance, from Sign Me Up!'s `rp`), that Merchant's Favor is in the currency list under that name,
  that a writ done as a daily before December 8 counts as done, that a crate with a Forged Delivery Receipt gives 50
  reputation (sources disagree), and what the Alliance's pack mount is called. A stop's order is its cost per
  reputation with a tenth off for each further writ there (my rule, the user hasn't seen it spelled out).
- Ordered Guide: the planned order of zones (`RG.TRY.list`, on since 2026-12-08; the user: the Ordered Guide can be
  planned lists, Zone Quests stays as it is, a character who outgrows its list drops back to the ranking;
  tools/harness/README.md, "Zone by zone", has the method and every number). A list of zones found by search
  (`tools/harness/weave/zones.py`: in a zone everything that can be done there, the nearest first, then the next zone
  of the list; nothing is a trip) takes each of the bot's sixteen characters to 60 in 20 to 27 h less than the zone
  ranking does, on the bot's own replay. The add-on has a list a race (Routes/ZoneLists.lua) and follows it by
  itself: the guide by its own step card is 13.7 h (Alliance) and 16.1 h (Horde) sooner at 60 than by the ranking, all
  sixteen (114.8 and 114.5 h for 128.4 and 130.7). Not released yet: nobody has played it in the game. Left to do:
  - in the game: the tracker's line ("Stonetalon Mountains  ·  zone 6 of 131", "planned order"), its tooltip and
    `/wp list` are unread, and Journey > Questing shows the route by its levels, not the planned order. (In a capital
    the steps and the way there are named as the capital's since 2026-12-09: they said the route entry's, "Steps ·
    The Barrens" and "Run from Durotar into The Barrens" over a card for Orgrimmar. The route has no hand-written
    steps for the bot to miss on a list: it ticked none in sixteen runs.)
  - the lists go stale: they were planned on the quest data of 2026-12-07, and the watcher changes that data every
    few days. A zone of a list with nothing to do is passed over and a quest that is no more is never asked for, but
    a new quest isn't picked up while the guide is on its list (only the plan's own quests and class quests are).
    `sh tools/harness/weave/lists.sh DIR` plans them again (two or three characters a race, then the better plan of
    each race by the guide's own runs, `lists.py --races`): hours of bot time, by hand, like Routes/NotWorth.lua.
    How often, and whether a plan should be judged by more than the race's two characters, isn't settled.
  - which plan a race gets matters more than anything else in it (the Tauren Druid's plan: 124 h for both Tauren;
    the Tauren Warrior's: 115). A plan the guide falls behind on waits for a level again and again; the search judges
    by the model ("the nearest thing first"), not by the guide. A list searched with the guide itself as the judge
    (ten minutes a try, 32 at once), or several plans a race and the best kept, would be the next gain.
  - rested XP: the list is given up for a character 4 levels above its plan (Smart.lua `LIST_DROP`): at 110% XP it
    keeps its 4 to 8 h, at 125% and 150% the run ends within 2.4 h of the ranking's (measured on two characters).
    Lists planned for more than one rate (`zones.py --world-xp`) would give a rested character its own: the guide
    on a list planned for 125% was 93 to 95 h for the ranking's 98 to 100.
  - class quests on a list: fetched on a trip when the list isn't about to come to their zone (Guide.lua
    `LIST_SOON`, `LIST_SOON_CQ`); 1.7 a character of the guide's fifteen or so still aren't finished, and the trips
    cost warriors most (the Human Warrior gains 7.7 h, the least of the sixteen).
  - the 9 h between the guide on its list and the plan itself: walking in the zone (the guide's order of a zone's
    stops against the nearest thing first), the class quests' trips, and the last level or two: the lists end at 55
    to 59 and the ranking plays the rest, with a log of finished quests from zones the list never came back to
    (the full-log rule hands them in on trips from 33 quests; better would be not to take a quest whose hand-in the
    list never comes to).
  - the bot takes 27 quests it finds too hard and drops (2.2 h): a plan's own quests leave them out, the ranking's
    guide still takes them (the add-on doesn't know a mob's level, only the quest's).
- Ordered Guide: weaving trips in, not leaving quests out (the user, 2026-12-07: "do different steps when it makes
  sense because you go to that area for a different quest"; class quests stay in the guide; one Horde character
  first). Two rules built, both off (`RG.TRY.visit`, `RG.TRY.errand`; tools/harness/README.md, "Weaving trips in",
  has the map and every number): a hand-in or objective in a zone the guide is going to anyway waits for that visit,
  and what your log has in a capital is done when you pass it, with the class quests no step carries planned like the
  zone's own. `--try visit=2,errand=0`: the Orc Mage 129.1 h to 123.8, the Horde's eight all faster by 4.3 h; the
  Alliance's eight 2.5 h slower. Waiting on the user: whether they go on for the Horde alone. Left to do:
  - the Alliance: its hours are lost from 15 to 30 and its quest log fills at Mount Hyjal with both rules on. Map the
    Human Warrior's two runs (`tools/harness/zones/routemap.py`) before changing a rule.
  - the words: a waiting line reads "on your visit to Thousand Needles" / "when you pass Orgrimmar", an errand's card
    "On your way". Nobody has read them in the game.
  - what the Orc Mage's map still shows: a dungeon's quests collected across the sea (seven crossings at 29 and 30 for
    Razorfen Kraul and Scarlet Monastery; 38 errands, 4.9 h), Thunder Bluff (17 trips, no zeppelin passes it),
    pick-ups in another zone (they don't wait yet), and a quest handed in where it's picked up in a city (Mirrorscale,
    Deadmire: two round trips each).
  - `RG.db.errandAt` (the level an errand began to wait at) is never emptied.
- Ordered Guide: trips out of the zone are where the hours go (measured 2026-12-06, tools/harness/zones/zones.py;
  tools/harness/README.md "Measuring the zones" has the numbers and everything tried). From 30 to 60 a character is
  away from the zone the guide is working on for 24 to 28 hours, for a chain's next hand-in or objective somewhere
  else, and levels there at 8 hours a level against 2.5 to 3.4 at home. Mount Hyjal first from 57 (`RG.TRY.focus`, on)
  took 1.3 h off and steadied the end of the route; the trips are still there. Leaving the far quests out doesn't
  work (the 50s run out of quests and the bot grinds), and the zone ranking isn't the lever (a zone is left when it
  has nothing to do now, not for a better one). 2026-12-07 (the user: dungeons on, no killing for XP, the best quests
  only): the dungeons are on, the guide reaches for a quest outside its zones' levels before it has nothing
  (`RG.TRY.reach`), the slowest zone of each side is left out (`RG.TRY.slow`: the Alliance's Burning Steppes, the
  Horde's Desolace), the Horde's Razorfen Kraul and Scarlet Monastery are run at 28 and 30, Riverglades is a focus
  from 38 and Routes/NotWorth.lua was judged again: sixteen characters 7.7 h sooner at 60 (Alliance 139.4 to 128.3 h,
  Horde 133.9 to 129.6), none grinding. The trips are still 21 to 26 hours of a run at 6 to 7.5 hours a level.
  What's left to try:
  - more zones to leave out, each on eight characters with the guide as it is now: the Horde's Felwood, Un'Goro Crater
    and Winterspring were each about an hour faster left out alone (before Desolace went), but Felwood with
    Winterspring and Felwood with Desolace were no faster than one of them, so they have to be tried again one at a
    time on top of what is in; the Alliance's Silithus, Hinterlands and Thousand Needles made no difference.
  - the Riverglades focus measured the same or slightly slower (0.2 to 1.0 h over four starting levels; inside the
    noise at 38): it is on because the user knows the zone. If its hours ever matter, `--focus "Mount Hyjal=57"`
    against no flag is the run.
  - the guide doesn't know a full quest log (40): with seven dungeon quests left in it the bot's Mount Hyjal pick-ups
    were refused at 57 (the bot hands in inside a dungeon now, and its log tops out at 31). A player who keeps quests
    gets "pick up" for a quest the game can't give; the card could say the log is full and which finished quests to
    hand in first.
  - the Horde's levels 15 to 16 (Undead) and 27 to 30 are thin: the guide reaches for the Barrens and Thousand
    Needles there. Any Horde quests of those levels that aren't on the route would be worth more than most.
  - a trip to a zone the guide goes to anyway waits until it's there (Felnok Steelspring from the Burning Steppes to
    Winterspring at 51, Demon Hunter's Hunter to Mount Hyjal, The Everlook Report to the Plaguelands). The first build
    lost 2 to 7 h: the step's lines still called the waiting hand-in something to do now, so the bot made the trip by
    the line, and a zone was left and come back to for each one. It needs the lines, the plan and the zone pick to
    agree (the line says "when you're in Winterspring"), and the hand-in done on the way in, not as a visit of its own.
  - the worst chains by name, with the zones tool's `--trips` list as the start (Alliance: The New Frontier fetched
    from Stormwind while in Silithus, 34 minutes for nothing; Favored of Elune? and its Darnassus errands; both sides:
    Linken's chain from The Videre Elixir on, Chasing A-Me 01, whose Mithril Casing sends the bot to the Badlands,
    Winterspring's Poacher's Den and Bookin' it Back, Binding the Dreadnaught). One chain at a time, sixteen
    characters each: `worth.py`'s lists moved whole sides by hours.
  - (done 2026-12-07: the dungeons are on. They fill the 50s with XP that needs no trip: with Mount Hyjal first they
    took another 4.7 h off the Alliance's four characters and 2.0 h off the Horde's, eight characters, 2026-12-06.)
  - Smart.lua's table of neighbouring zones has no Mount Hyjal, Riverglades, Shen'dralas, capitals or "Western &
    Eastern Plaguelands": the ranking and the tracker's "Next:" lines call them "a long way from here", the zone you
    stand in included. Adding them made the Alliance 1.8 h slower on four characters without the Hyjal focus and no
    difference with it, so it waits for a measurement on sixteen.
- Ordered Guide's dungeons (RG.TRY.dungeons, on since 2026-12-07, the user's call; DungeonWeave.lua). A player who
  never runs dungeons skips each one for good on its Run step, or all of them with the switch in Settings > Guide
  ("Dungeons in the guide", 2026-12-07, the user's go-ahead "with plenty of disclaimer": the panel, the question
  before it goes off, a chat line and the tracker's line all say what it costs, `RG.WEAVE_WORTH`). With it off the
  bot is 24 h slower for the Alliance and 20 h for the Horde (2026-12-30: by the zone ranking, the lists are planned
  with the dungeons), and the Horde's eight kill mobs for levels 28 and
  29 (the route has nothing left there but quests that open at 30 and elites; tools/harness/README.md, "The dungeons
  switched off"). To do for that guide: Horde quests of 26 to 30 that aren't on the route (Ashenvale, Thousand
  Needles, Hillsbrad, the Shimmering Flats) so no level is left empty; and a list of quests not worth their time of
  its own, from runs without dungeons (the list of before 2026-12-07 was 1.2 h faster there, a fresh one may do
  more: `--no-dungeons --no-leave --play-dump`, tools/routes/worth.py, then a second table beside `RG.NOT_WORTH`
  that `RG.QuestLeftOut` asks while the dungeons are off). What's left to try (2026-12-06): the dungeons that
  are switched off lose for want of quests near the route, so they come back only if the route changes; a dungeon's
  level (`at`) was never moved but for the Horde's Razorfen Kraul (28) and Scarlet Monastery's first half (30),
  2026-12-07; a quest handed in inside a dungeon gave the bot no XP until 2026-12-07 (it handed nothing in inside), so
  Deathstalkers in Shadowfang, In Search of Thaelrid and Legends of Maraudon are worth more than the bot says; the
  minutes to find a group (10) are a guess: the gain (1.6 h over six runs for the Alliance, 3.6 h over seven for the
  Horde) is gone when a group takes about 25 minutes to find for the Alliance, 40 for the Horde.
  Tried and not kept: no leaving the route to collect (most dungeons lost half their quests), pick-ups and hand-ins
  only where you happen to be, a minimum of quests for a run, waiting to be on the dungeon's continent, and leaving
  out every quest that cost more than it gave (tools/harness/README.md, "Measuring the dungeons").
- Alliance route: Stonetalon Mountains' Retrieval for Mauren sends the bot riding Feralas -> Stormwind -> Stonetalon ->
  Stormwind -> Ashenvale at level 25 (found 2026-12-06 measuring the Ordered Guide's dungeons: a Human Mage that ran
  the Deadmines reached Stonetalon at another level and lost almost 3 hours in that one level, 5 long rides). The
  pick-up is in Stormwind, the work in Stonetalon, the hand-in back in Stormwind. Look at whether the route should
  take it on a Stormwind visit it makes anyway, or leave it out (tools/routes/worth.py).
- Objectives.lua still leaves out Magister's Mantle (16689) from Anthion's Parting Words (84189 and its class versions):
  QuestieDB's WoW Forever data has the item but no drop for it, so neither `o` nor `br` can say where it comes from.
  GearChain.lua's HAND_IN covers it for the Tier Sets chain. Fill in when the data has its drop. GearChain.lua's COUNT
  table (objective counts for a quest not in your log) could come from Polestar's forever-db. (The other three, the
  Flask of Supreme Power, Hallowed Brazier and Fel Elemental Rod, are done: see Done, v1.105.0.)
- crosscheck.py warns (seen 2026-12-28, the watcher's 06:24 run too): 42 Horde quests of QuestieDB's Forever data aren't
  in Objectives.lua, among them the Hydraxian Waterlords' Poisoned Water (6804), Stormers and Rumblers (6805), Eye of the
  Emberseer (6821), The Molten Core (6822) and Agent of Hydraxis (6823) from Duke Hydraxis (13278, Azshara, 'AH', 60).
  Find which filter of tools/objectives/gen.py drops them (none of the race, level, class or giver-faction ones should)
  and whether the rest of the 42 are left out on purpose.
- Random enchants ("of the Bear") aren't read on this client (found 2026-12-05, from a player's saved data). An item
  link here is the retail kind, `item:15250::::::::29:1482:::1:12718::::::`: the suffix field (the 8th) is always empty
  and the random enchant is a bonus number near the end. `suffixOf` (Auction.lua) reads the 8th field and
  `RG.GearItemString` (GearSources.lua) keeps the first 8, so:
  - a full scan records no variant price. The 960 variant prices on that account all came from Browse results
    (`itemKey.itemSuffix`, 14299 to 14473), the newest on 2026-11-26, and none is ever read back: no link gives that
    number;
  - every random-enchant piece on the Auction House goes into `RG.db.ahGear` as its plain item (1,144 pieces after a
    scan of 327,605 auctions, none with a variant): judged without its random stats, priced as the cheapest of any
    variant;
  - `RG.SellPrice(id, link)` prices a variant in your bags as the plain item.
  To fix: read the bonus numbers from the link (after the item context field: a count, then the numbers), key variants
  by them and keep them in the gear item string. It needs one look in game first: what
  `C_AuctionHouse.GetReplicateItemLink` gives for such a piece, and how `itemKey.itemSuffix` maps to the link's bonus
  number. Then the sharing can carry variants (PriceShare.lua and GearShare.lua send item ids only).
- Ordered Guide, what's left of the hours (2026-12-03, again 2026-12-04; what made it faster is under Done). On the bot's
  clock the guide takes eight characters to 60 in 137.0 h on average (143.2 on 2026-12-03, 178.1 before its rules).
  Anything new goes in as a switch in `RG.TRY` that is off, measured on several characters of both sides before it's a
  default (tools/harness/README.md, "Trying a route idea"). What the runs point at:
  - Kills on mobs above you: in the whole-zone run of an Orc, 31 of 76 kill hours were on mobs 3 to 5 levels above
    (72 s a kill against 41 s at your level). The gate holds a quest by its own level; a zone's plan could take its
    low quests first.
  - Travel: an Orc's run to 48 (2026-12-04, `--verbose`, `TRIP` lines) spent 18.4 h on 121 trips to other zones. The
    single quests that cost most: A Conqueror's Crown (58 min of trips), Ongeku (53), A Lesson in Literacy (a class
    quest, 38), Warsong Supplies (33), The Swarm Grows (33), Testing the Vessel (31), Dream Dust in the Swamp (29). The
    leave-out list judges them with their chains and didn't list these (tools/routes/README.md: a rebuilt list was
    slower); a rule for a trip that serves one quest is the next thing to try. One kind is known: with the whole zone
    planned, a hand-in outside the zone is a trip, and what its giver has next isn't in the plan until the hand-in is
    done (Seeking Spiritual Aid at Islen Waterseer in the Barrens, then Cleansed Water Returns to Felwood from her).
  - Level windows: every zone's fit was tried alone (2026-12-04, its side's four characters, the same tree; Horde
    baseline 139.45 h, Alliance 142.65). Taken: Horde Thousand Needles 31-36 (-2.7 h), Tanaris 46-51 (-1.5); Alliance
    Winterspring 56-60 (-1.1), Tanaris 46-51 (-0.95), Feralas 44-51 (-0.9), Searing Gorge 47-53 (-0.7). Not: Horde
    Shen'dralas (-0.1), Feralas (0), Azshara (+0.1), The Hinterlands (+0.35), Stonetalon (+0.8), Stranglethorn (+5.2);
    Alliance Darkshore (+0.3), Ashenvale (+0.9), Stranglethorn (+0.9), Wetlands (+1.6), Duskwood (+2.9), Redridge (+3.1),
    Hillsbrad (+3.3). Every fit at once: +0.9. The route pages still show the route windows (26-35 for Thousand
    Needles); only when the guide goes there follows the fit.
  - Routes/NotWorth.lua wants a look from someone who plays (the user: "we will have to check the Not Worth quests over
    time"): the clock counts XP, the add-on keeps gear-guide rewards, and nothing knows a reward that is neither
    (tools/routes/worth_keep.json is for those, and empty). The chains to look at first: Highway Robbery (79229),
    Grant's Shield (79362), Silvia's Sword (79363), The Forgotten Pools (870, new).
- Trips back (2026-11-27): the bot lists every time it comes back to a quest giver for a quest it could have taken on
  the visit before (`--play`, "Trips back"). Steps of up to 14 quests (was 8) took a Human Mage's run to 60 from 87 to 83 and
  an Orc Warrior's from 89 to 76, with more quests done. Tried and dropped: taking quests up to 5 levels above you at a stop
  (more trips and stuck steps: the guide won't send you for them that early) and keeping each giver's quests in one step
  when a stop is split (no better than bigger steps; stuck steps at 8). What's left is mostly quests 4+ levels above you on
  the first visit and follow-ups the route puts in a later step: the in-game guide's "while you're there" pick-up (Guide.lua)
  is the place to look next. Count trips back as guide problems once they're down. Tried 2026-12-04: `RG.TRY.early`
  (a quest the gate holds back is picked up where the plan stops anyway when it opens within N levels; doing it still
  waits): 1 level 1.2 h slower, 2 levels 2.25 h slower on eight characters. Off. About 10 trips back a run remain.
- Dungeon quests, a run mode (2026-11-29, the user's idea): inside the dungeon (GetInstanceInfo) the tracker becomes the
  run's checklist (quests to pick up inside, then each objective in boss order, ticked from the quest log, then what to
  hand in inside and after), maybe a line on a boss's tooltip (GameTooltip:HookScript, never replace it). Build it on the
  dungeon pages' boss lists and maps (DungeonLoot.lua, RG.DungeonBosses), not a second hand-kept boss order. Check in
  game whether Forever hides the player's position in instances (Classic does: no arrow there). Prototype on Dire Maul
  West first. (The quest card idea is the dungeon page's Quests pane; the tracker's "in the run" quests open it.)
- Dungeon quests with rules of their own (tribute runs, quests that go between dungeons, items to bring in) are hand-kept
  in RG.DUNGEON_NOTES (DungeonPrep.lua): the tracker and the dungeon page both read it, and word a quest's objectives
  the same way (RG.QuestObjectiveWords). Free Knot!, A Shred of Hope and Jail Break! are in since 2026-12-04. Add more as
  they turn up: Dire Maul's other tribute-run quests (The Gordok Taste Test, 5528, has nothing in the quest data to go
  by: needs a source). The Scholomance key's chain is outside any dungeon: Keys.lua has it.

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
   2026-12-07 (v1.86.0): **Ravaged Fishing Pole done:** QuestieDB's Forever item data now has it dropping from Lord Angler
   (14236, level 44 rare, Dustwallow Marsh 57.8, 61.6), and outof.games' item page agrees; Fish.lua says so. Still no source
   for the Wide-Brimmed Fishing Hat (259846) or the lure 268880 (not in QuestieDB's Forever item data at all).
   2026-12-21 (v1.98.0): **Wide-Brimmed Fishing Hat done:** outof.games and RankedBoost (December 18) both name it the reward of Summer
   Frontier Fishery (Horde, Azshara, level 48); QuestieDB's Forever data only has the Winter version (91610, Kurll), whose reward is the
   Deep-Sea Waders (ForeverDB). Fish.lua says so. Still open: the lure 268880, and the Summer quest's ID once a data source has it.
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

11. ~~Dungeon quests not in QuestieDB yet~~ **Done (2026-12-03, found while checking the Storylines add-on):** QuestieDB's
   Forever data has them all now, and the generated dungeon lists (RG.GEN_DUNGEONS / _A) carry them: Ancient Gurubashi
   Idol (96774) and Ancient Gurubashi Secrets (97130), A Token of Vengeance (94975), Tome of Twilight (94972 / 94984), Eye
   of Mugg (94968 / 94982), The Dragon's Journal (96772), Blackmaw Magic (97173 / 97198), Claws That Rend, Tusks that Gore
   (92069). Left: Blackmaw Reclamation (92065, Head of Varrox Bleakhoof, level 60) and In Demand - Titan Relics (96088,
   Pix Xizzix: Sunken Temple, Blackmaw Hold and The Shaper's Terrace) are in the data but in no dungeon list (the lists
   follow Dungeon Journal's); Stone Heart of the Watcher is in no source yet.
12. **Blackmaw Hold's portal:** the pin is the tunnel mouth (38.7, 33.4 Azshara, both guides); the portal itself is at the
   top of the tunnel (Mmonster 34.9, 23.8 on the Azshara map, Warcraft Tavern 66.6, 84.4 on the Winterspring map). Check in
   game which map the game shows there before adding a second pin.

- **Gear sim in the game: options (the user, 2026-12-04; waiting on the user's pick).** Built so far: the "Sim me" chip on
  Gear > What I Wear (SimExport.lua) copies your character into wowsims/forever's Import > Addon box. The game can't run
  the sim itself (wowsims is a Go program, compiled for the web), so the rest are estimates:
  - A **Sim tab** on the Gear page, like wowsims' gear tab: your gear against the sim's pre-raid set, and "what if I wear
    this?". wowsims' tests publish a real DPS for each spec's pre-raid set (`sim/<class>/.../Test<Spec>.results`, key
    `Test<Spec>-Average-Default`: Frost Mage 854.9), so the figure could be "N% of pre-raid best in slot", with "about
    N DPS" under it at level 60 only. The other choices were an estimated DPS first (below 60 that's a guess the sim
    never made) or score and % only (never claims a DPS).
  - **Items with a proc or on-use effect**, which stat weights miss (RG.UnscoredEffect): the same results files have
    `Test<Spec>-AllItems-<Name>-<id>` (the sim's DPS with that one piece swapped into the pre-raid set, about 200 a
    spec), and whole sets by name. Turning those into a score needs the sim's DPS per stat point, which the repo
    doesn't publish (its EP presets are relative to one stat).
  - **Ways to try a piece:** pick from your bags for a slot, shift-click any item link, or one click for the sim's
    pre-raid piece in that slot.
- PlayShare.lua `env.me()` (found 2026-12-07 by the UPDATE.md pitfall check): `local n, r = UnitFullName and
  UnitFullName("player")` keeps only the name, so the realm is never added and a player is always keyed by name alone.
  Left as it is on purpose: fixing it changes the key every saved share record and every guildmate's copy uses (the
  leaderboard had the same kind of double listing in v1.83.1). Decide with the owner whether to key by name-realm, and
  if so move old records over. (The same pitfall in ArcadeBattle.lua's class pick and ArcadeEarn.lua's battleground
  check was fixed in v1.86.0.)
- Harness checks failing on main (found 2026-12-07, `lua5.1 tools/harness/run.lua --checks`: 315 pass, 8 fail, the same on
  the untouched v1.85.0 checkout, so not from v1.86.0): zone-name-is-the-zone (map 1439 named Auberdine, not Darkshore),
  gearchain-walk-horde / -alliance (steps 12 and 15 of the Tier 0.5 chain), gearchain-strange-request-prices (arrow to
  Elwynn, not an Auction House), gearchain-ghost-revealer (no Anthion Harmon picture), misc-tab-sleeping-bag (Orc's line
  start), item-start-sometimes-drops (Lua error, checks.lua:27, wp nil), route-stays-in-zone. Look at each: a stale
  check or a real regression from the 1.84-1.85 work.
  2026-12-14 (v1.91.0): 341 pass, 14 fail on main as it was, the same 14 with v1.91.0's changes: bake (ArcadeCreatures),
  arrow-follows-after-reload, arrow-beside-shortest-path, route-flights-gear, card-pictures, stop-quests-own-rows and
  raidprep-emberstrife-amulet have joined the list since 2026-12-07.
  2026-12-21 (v1.98.0): 381 pass, 10 fail: bake, gearchain-walk-horde / -alliance, gearchain-strange-request-prices,
  gearchain-ghost-revealer, misc-tab-sleeping-bag, route-flights-gear, raidprep-emberstrife-amulet, route-stays-in-zone and
  list-in-a-capital (the card's stop is Durotar, not Orgrimmar). item-start-sometimes-drops only fails without
  tools/harness/.cache/starters.lua (`python3 tools/harness/starters.py /tmp/qdb /tmp/forever.json tools/harness/.cache/starters.lua`
  after regenerate.sh builds it); arrow-follows-after-reload, arrow-beside-shortest-path, card-pictures and stop-quests-own-rows pass.
  2026-12-28 (v1.105.0): 405 pass, 12 fail. New since 2026-12-21 and failing on the untouched v1.104.1 too: drop-rate-counted
  (the notes' quest data now has a rate), obj-described-kills (Dead Man's Plea's objective in the data) and
  portal-leg-has-no-path (the bank leg from the Magic Quarter says "another continent"); list-in-a-capital, bake and the
  rest as before. gearchain-walk-horde / -alliance now also list step 25, Final Preparations' Flask of Supreme Power (in
  the quest data since v1.105.0), with the same missing Auction House arrow as steps 12 and 15: one fix for all three.
  gearchain-three-kings-card was updated for the Brazier now being in the data.

## Open questions

- PTR 1.60.2.71567 (December 19, ForeverChanges): Dark Iron Brazier takes 8 Arcanite Bars (was 12), Wisplight Lantern 8
  Nexus Crystals (12), Moongazer's Lens 6 Delicate Arcanite Converters (12), Drums of Glory 8 Cured Rugged Hides (12),
  Shroud of Stars 8 Mooncloth (12). PTR only on 2026-12-28; tools/profs/check.py reads the live client's tables, so the
  plans follow once 1.60.2 goes live. Check that run.
- The watcher's game build (2026-12-28): tools/watch/check.py keeps the highest Forever build of every product, so with
  PTR 1.60.2.71567 out it records that and never sees the live 1.60.1 builds (71427 on December 14, 71542 on December 18, 71619 on
  December 22; both diffed by hand this run against wow-ui-source: nothing Waypath+ uses). A live build won't trigger
  the compatibility step until 1.60.2 ships. Changing the watcher is the owner's call: it could compare the `wowf`
  product alone, or keep live and PTR builds apart in watch.json.
- Nibbled-On Book (2026-12-11): since the v1.89.4 data update, Objectives.lua says Kobold Vermin always drop it (rates
  {100, 0, 0}, si[5] = 1), so its quest 91741 and the chain after it (Rascally Rodents, Follow That Kobold!, Rare Books)
  are no longer left out as a chance drop. 100% may be the "always while on the quest" placeholder (gen.py's note on
  Symbol of Ragnaros), not a real start-item rate. Check in game or on Wowhead; the guide check now forces the flag.
- Raid tier tokens (2026-12-11): LibItemDB v1.16.0 lists the raid bosses' Corrupted Helm/Pauldrons/Boots of the
  Warden/Sentinel/Harbinger and the Barrow Deeps' Corrupted Shards, but not what they turn into. The raid tier sets join
  Gear > Tier Sets once a verified token -> piece list exists (Wowhead or a later LibItemDB).
  2026-12-21: ConquestCapped (updated December 20) has the whole token list: Onyxia the helms, Kathris the Haunted the
  pauldrons, The Wild King the chests, Ravus the gloves, the Cache of the Warden after Sonya Darkhallow the leggings, Tracker
  Stillwind the boots (the Raids page's drops agree), each turned in to Loren Ravenlock (Mount Hyjal 68.6, 47.6) with a quest
  that also wants dungeon items: The Eyes of the Spire (98969), The Weight of the World (98979), Heart of Flesh, Heart of Stone
  (99025), Blood Pact (99010), The Path of Frost (99036), all in QuestieDB's Forever data with no rewards, and A Kingly
  Tribute (not in the data). Only one reward ID is published (Demonheart Skullcap, 280887, the warlock helm), and the
  pieces aren't in the game client's tables (the server sends them), so still no verified token -> piece list.
  2026-12-22: resolved. wowsims/forever's db.json gives each raid piece its set id and classes, LibItemDB (data/itemdb
  10395913) has the 18 sets (2098-2115) with their bonuses, and each quest's objective names the token: gen.py matches a
  piece to its token by the token's slot and the classes it is for (Warden: Druid, Hunter, Mage; Sentinel: Rogue,
  Paladin, Priest; Harbinger: Shaman, Warlock, Warrior). The sets are "Tier 1" on Gear > Tier Sets.
- Loren Ravenlock (2026-12-22): QuestieDB's NPC data says he is friendly to the Horde only (friendlyToFaction "H"), so
  Objectives.lua gives his 18 token quests Horde races and an Alliance character has no arrow or item list for the
  turn-in (Tier Sets still names the token and its boss). Is there an Alliance quartermaster for the tokens, or does he
  talk to both sides? Check in game or on Wowhead.
- Raid loot gaps: done 2026-12-28 (the user: "add them all, Umbrinoth shouldn't be required for clear"). Umbrinoth (259913,
  the Barrow Deeps' secret ninth boss: kill Sonya Darkhallow, then resurrect her; the achievement has the other eight) is
  tools/gear/gen.py's F_RAID_OPTIONAL, RAID_ORDER's `optional`; the Council of Thorns' 13 missing pieces and the raids' trash
  drops ("Raid trash") come from wowsims/forever and agree with ForeverDB's drop table. Still open: LibItemDB has no stats for
  Umbrinoth's pieces, so gen.py's own Raid BiS (the 8 specs wowsims has no raid set for) can't
  weigh them; the game compares them on the Raids page once it has sent them.
- Mount Hyjal raids (2026-11-30): expcarry's Hyjal guide (updated November 26) says Hyjal Summit and the Barrow Deeps open on
  December 9, 2026. **Confirmed (Blizzard, 2026-12-04):** The Barrow Deeps (10 players, 8 bosses), Hyjal Summit (20, 13
  bosses) and Onyxia's Lair (40, Drakefire Amulet) open December 9, 2026, 3:00 PM PST, weekly lockouts; the Scarlet Enclave
  later, no date. No Molten Core, Blackwing Lair, Zul'Gurub, Ahn'Qiraj or Naxxramas. Journey > Raids and Tier Sets follow
  that (tools/gear/gen.py FOREVER_RAIDS, the user's picks of 2026-12-04). Still open: **their loot** (none in any data yet,
  and none of Classic Onyxia's pieces is in WoW Forever's client): after December 9, regenerate and check that QuestieDB or
  LibItemDB has their bosses' drops; any raid tier sets of WoW Forever's own then join Tier Sets (FOREVER_TIERS).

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
- ~~Ruins of Lordaeron~~ **Settled 2026-12-21:** QuestieDB's Forever data now gives level 15 for The New Plague, Crest of
  Lordaeron and every Unending Torment, and the route entry is at 15 already (MOVED_STEPS has "Ruins of Lordaeron|16").
  Before: Blizzard's November 2 launch notes say every dungeon quest needs level 15; QuestieDB's Forever data still has 16 for The New Plague, Crest of Lordaeron and Unending Torment (2026-11-05). The route note says 15, the route entry stays at 16; drop the entry to 15 (with MOVED_STEPS) once the quest data agrees. 2026-11-07: Blizzard's November 6 hotfix had to lower Unending Torment (Horde) from 16 to 15 on the live realms, so the launch notes' "15" wasn't live for every quest; QuestieDB still says 16 for all three. The Paladin step says 15 for Unending Torment; the entry stays at 16.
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
- wowsims/forever's best-in-slot sets, two pieces the gear lists don't have (2026-12-03; tools/gear/gen.py reports them):
  Onyxia Tooth Pendant (18404) is in the Warrior phase 1 sets, a reward of For All To See / Celebrating Good Times after the
  Head of Onyxia, which the lists leave out as raid quests (the raid list has no quest rewards yet). Mighty Cloak (10148) has
  random bonus stats, which the add-on finds on the Auction House itself. (Settled the same day, the user: WoW Forever
  Rogues can learn one-handed axes, so Flurry Axe is on their lists now; Band of Piety (22681) and its Argent Dawn
  quests, Superior Armaments of Battle, are in the game.)
- Add guide disagreements here (what each source says, and the date).

## Done

- 2026-12-28 (v1.105.0): **Tier 0.5's chain: three things to bring are back in the quest data** (backlog item "Objectives.lua
  leaves out some of Tier 0.5's chain objectives"). tools/objectives/gen.py left out a quest's whole `br` list when its
  text began "Gather", "Search" and the like, so Final Preparations (8994) lost its Flask of Supreme Power, Three Kings of
  Flame (8961) its Hallowed Brazier and A Shifty Merchant (8928) its Fel Elemental Rod. An item the same text has you
  "acquire", "purchase", "buy" or bring "along with" now still counts: the Flask at the Auction House, the Brazier at the
  Argent Quartermaster in Brill, the Rod from Vi'el in Winterspring (the imp's real spot, so the arrow leads there).
  Exactly those three quests changed. GearChain.lua keeps EXTRA for their price, reputation and wording and reads it
  first, and no longer lists an item twice. Left: Magister's Mantle (no drop in the data).
  Also this run: a Gold.lua tip for Damaged Undermine Supply Crates (Blizzard's December 11 notes), MetaBot's Horde ranges
  in evidence.json, five new sources.

- 2026-12-21 (v1.98.0): **Hyjal Summit's Time-Lost Battalion lost its whole loot list on the Raids page** (found this run, in
  the regenerated data): ForeverDB's December 21 counts credit the battalion's pieces to Vaelorian, one of the creatures inside
  Hyjal Summit, as well, and tools/gear/gen.py dropped any item a creature outside the raid's bosses drops. A creature whose
  zone is the raid's now counts as inside it (it isn't listed itself): the battalion's 16 pieces are back, and Ravus and
  Darlissa list their Corrupted Gloves of the Harbinger. The Wide-Brimmed Fishing Hat's source (item 4) is in Fish.lua;
  the Ruins of Lordaeron's level question is settled.

- 2026-12-14 (v1.91.0): **Gear scoring flip-flop fixed** (the Dwarf Hunter's Craftsman's Dagger, found 2026-12-06). It
  wasn't the score: the Thelsamar Axe took the dagger's main hand and the add-on then offered the dagger for the off
  hand, which a level 14 hunter can't use. Hunters (and warriors) only get the off hand for one-handers once they
  know Dual Wield (spell 674; WoW Forever's SkillLineAbility gives it to warriors, hunters, rogues and, by talent,
  shamans): RG.CanDualWield in Data.lua, asked by Profile.lua, GearPlus.lua and SecondSpec.lua, and again on
  SPELLS_CHANGED and PLAYER_LEVEL_UP. The bot's Dwarf Hunter run to 16 passes. Also: tools/arcade/field.py put the
  Emerald dragons' Witness cards at Duskwood or Feralas depending on the run (the NPC dump's zone order isn't fixed,
  ArcadeField.lua flipped in nine releases); it now takes the first point of the lowest zone id (Twilight Grove).

- 2026-12-07 (v1.86.0): **Magister's Mantle is in the Mage gear lists** (Ras Frostwhisper, Scholomance). The cause wasn't
  the rank: QuestieDB's WoW Forever data now gives Ras rank 1, but has no drop data for the Mantle at all, so nothing
  named a source. tools/gear/boss_loot.json now has it (cMaNGOS 17%; guildorder.com's WoW Forever item page agrees),
  and the Gear Guide, Best in Slot, ItemIndex and the tracker know its boss. tools/gear/gen.py also gained
  `boss_rank()`: a dungeon NPC QuestieDB gives rank 0 still counts as a boss when cMaNGOS ranks it or the client's
  DungeonEncounter table names it (no list changed with today's data; a safety net for the case the item described).
  Every other class's lists are unchanged by it.

- 2026-12-05 (the user's calls; nothing built):
  - Tracker, a view per gear set: closed. The tracker's "Going for:" picker (v1.78.0) already follows Pre-raid, Tier 0,
    the Tier 0.5 chain and your own sets. Trip order (pieces grouped by dungeon, with drop chances and the dungeon's
    quests and key) was offered and turned down for now. WoW Forever's raid sets join the picker when their data
    appears (Open questions, "Mount Hyjal raids").
  - Player request #10 (a WeakAuras-style buff and consumable reminder; working as a companion to OpenXP): cancelled,
    both parts. Don't build either. (The reminder's code from v1.41.0 is commit 34452fa, Buffs.lua, should it ever be
    wanted again.) The GitHub issue is still open.
- 2026-12-05 (on brad/dev): someone a quest has you talk to reads "Talk to Kharan Mighthammer", not "Kill". The
  objectives generator marks QuestieDB's creature objectives with its talk icon (5) as a kind of their own, `t`
  (108 objectives in 93 quests: the Camping 101 cooks, Lady Katrana Prestor, Ragged John), and keeps Polestar's
  talk fixes that were dropped beside a kill or an item (5 quests on Zephras Isle). Its guide folders are read in
  name order (Pamela's Doll's spots came out in a different order on CI and in WSL). Checks `obj-talk-to`.
- 2026-12-04 (on brad/dev, overnight from the user's list; not pushed, VERSION not bumped):
  - The step card at a hand-in says what the quest took (the user's request): kills, XP, time from the first kill until
    the objectives were done, items a kill (XP an hour for kills alone), coin looted and what the rest of the loot
    sells for, beside the picture of who takes it; kills by mob in its tooltip. DropRecord.lua keeps it per character
    (RG.db.runs) until the quest leaves your log; XP from the game's "X dies, you gain N experience" line. Check
    `what-it-took`. Not seen in the game yet: whether this client hands add-ons that XP line and the coin by corpse
    (GetLootSourceInfo); without them the card shows "–" there and still counts the kills.
  - Wormwing Pinfeathers (the user's report): tools/objectives/rates.json, drop rates seen in play, read before every
    source (100%, 1.5 a drop: Objectives.lua's objectives take a 9th value, how many one drop gives); the drop record
    counts items per corpse (r[3]), the card's DROPS column shows them and "About N kills to go" divides by what a kill
    gives; the bot's clock takes the same. A rate of your own shows from 5 kills (was 10), marked rough.
  - Beads for Brerufa: `"repeatable": true` in requires.json (both generators set QuestieDB's flag); handed in twice in
    the user's play log. Others of its kind in the new zones, starting and ending at one NPC with no objective in the
    data, none handed in more than once in that log, so not marked: Summit Sentries (93127), Phantasmal Problems
    (93450), A Thorny Solution (93547), Herbs of the Hollow (93828), Water of Hyjal (93830), A Sacrifice in Vain
    (94493), Barkskin Beginnings (94504), Pay to Play (94669), The Experimental Method (95316), Threading a Solution
    (95769), Burrow Bonding (96666).
  - CLUCK! (3861, the Riverglades one: the user's ID) and CLUCK! CLUCK! (96601): quest notes on how a chicken starts
    them, CLUCK! CLUCK! waits in both guides until it's in your log (requires.json "unknown"; CLUCK! is repeatable in
    the data, so it never was in them), and targeting a chicken whose quest you haven't done says so in chat (Misc.lua).
  - Rootwork at Marn Euhorn (the user's report): not seen again in the simulated world (a clean character, and the zone
    bot at 59, pick it up right after Cleansing Winds; the user's saved data had no tick, skip or not-offered mark for
    it). What a giver you're talking to offers is now a pick-up where you stand when the plan has none for it
    (RG.TalkOffers, Speed.lua; check `talk-offers-pickup`). One way it could have happened, for the next report: Zone
    Quests' own "new quests nearby" adds 3 at most.
  - Wrong places: The Great Outdoors' campfire spots beside another version's giver are dropped (the Durotar, Mulgore,
    Tirisfal, Teldrassil and Zephras versions have no place now); Memory Mist's Darnassus wisps (a kill objective only
    in capitals, for a quest given and handed in elsewhere); an item's mobs ordered by rate times how many there are, up
    to what the quest asks for (Raptor Thieves starts at the Sunscale raptors; about 260 quests' first mob moved); the
    giver's map first (Investigate the Blue Recluse: Stormwind). The Alliance dungeon givers fix is in the file.
  - Data rebuilt on QuestieDB of 2026-12-02 23:30 (with the same-mob grouping). On the bot's clock, eight characters:
    143.15 h before, 141.05 h after (seven of eight faster).
  - The main window's Zone Quests view lists every quest (RG.StepQuestLines(entry, i, quests, every)). Left: a step whose
    quests are all ones the Ordered Guide leaves out still ticks itself there while the tracker is on the guide (step
    ticking, Quests.lua, asks the guide's rules).
  - Sleeping Bag reminder on the tracker (Misc.lua, a row at the top): Well-Rested (spell 429959, the Cozy Sleeping Bag
    item 211527: the client's tables) with 10 minutes or less left, or run out; under 60, with the bag, not in an
    instance. Settings > Reminders.
  - The Atal'ai Exile: a quest of the zone that waits on one from another zone ending in this one is a trip in the
    zone's plan (Guide.lua; check `prereq-trip-atalai-exile`).
  - The five "waypoint isn't near its objective" problems were the bot's world: the add-on learns where an objective
    moved on from kills made for another quest, and the world only had the mob at that objective's own spots. A mob is
    now wherever any quest's data puts it, and wherever the world had one killed (its camps also hold an objective's
    mobs past the fourth, which have no spots: Natural Materials' Zapped Land Walkers at the Sprite Darters' camp, then
    Frayfeather Hippogryphs, which count for Resilient Sinew; tools/harness/world.lua). The test tier's Horde bot, which
    runs without facts.sh's cache, met the second kind after the data rebuild's new mob order.
  - Dungeon notes: Free Knot!, A Shred of Hope, Jail Break!; one wording for objectives (RG.QuestObjectiveWords).
  - The Ordered Guide's rules, measured (the user: keep only what's faster): `fit` on with six zones' windows (Smart.lua
    RG.FIT_WINDOWS; every zone's number is in To do) and the leave-out list with the Horde's new chains. Eight
    characters: 141.19 h before both on the same tree, 137.43 with the windows, 140.86 with the list, 137.03 with both
    (Horde 132.9, -6.7; Alliance 141.1, -1.65); 137.18 once the bot's world knew where it had killed what, with no
    guide problem on any of the eight. From 143.15 at the start of the night to 137.03: every character faster
    or level (Orc 142.0 -> 132.2, Undead 140.3 -> 131.4, Tauren 144.3 -> 135.1, Troll 138.5 -> 133.0, Human 142.5 ->
    142.4, Night Elf 148.1 -> 140.5, Dwarf 144.0 -> 139.5, Gnome 145.5 -> 142.1). Not taken: `early` (slower, To do).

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
