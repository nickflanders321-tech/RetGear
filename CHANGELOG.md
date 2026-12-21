# Changelog

<!-- charset-ok: no WoW client font ever renders this file -- nothing loads
     a .md, and the packager publishes it verbatim as the GitHub release
     body, which is read in a browser. The stronger reason is that released
     entries MUST NEVER BE EDITED (repo law), and the em dashes are spread
     through every shipped version back to v0.1.0, so transliterating them
     would mean rewriting release history to satisfy a rule about in-game
     glyphs. New text here is written ASCII anyway; this declaration exists
     so the linter's report stays about the current entry instead of being
     permanently non-empty, which is how a report stops being read. -->

## [v1.18.0] - 2026-12-17

### WoW Forever: the reworked tier 0.5 sets take the Classic chain's places

- Forever reissued the nine tier 0.5 sets under new ids with the same set names (Sets.lua 515
  Beastmaster Armor 22010-22017 vs 1669 Beastmaster Armor 226897-226904). The Classic world DB,
  QuestDB's Forever Rewards and AllTheThings still name the Classic ids, so the 72 reworked pieces
  had no source and Dibs showed "Other" (Beastmaster's Legs 226900; AllTheThings' own tooltip
  says "Item Source not found"). The operator: "our questDB has a quest for it, it's the 0.5
  quest chain".
- `itemdb_common.set_twins` pairs the pieces of same-named sets by equip slot and class
  (Classes.lua), for `SET_TWIN_VERSIONS` (Forever only). `fill_from_twins` gives a piece no other
  source places its twin's row, last, in `build-item-sources` (ItemLocationsWorld),
  `build-item-places` (ItemPlaces) and `build-availability` (release gates). 226900 now ships
  22017's Anthion's Parting Words quest giver, Ironforge / Orgrimmar quest rows and Ahn'Qiraj
  (3428) gate.
- Four same-class Champion's PvP sets also pair (192 twinned ids); their Forever pieces already
  have places, so they take nothing. A slot held twice in one set pairs nothing.
- `Tests/set_twins_check.py`, declared as suite set-twins.

### WoW Forever: the new raid items (Barrow Deeps, Hyjal Summit) ship

- Full `itemdb-rebuild-forever` from the 2026-12-12 Ultimate Tools walk (25,210 items; the core
  was last built from the walk of 2026-12-03). 468 new Forever items, Blackmaw Chopper 278669
  among them (Dibs thread d697c60b). Forever wago pin 1.60.1.71346 -> 1.60.1.71427.
- wowsims/forever's refreshed `db.json` now carries The Barrow Deeps (16871, 5 bosses) and Hyjal
  Summit (16597, 12 bosses), so `build-sources-att.py` no longer writes them under the slug keys
  `BarrowDeeps` / `HyjalSummit`. A raid another Sources file partly keys now EXTENDS that
  instance in `SourcesATT.lua` (its bosses first, then the achievement's missing ones): Barrow
  Deeps gains Del'lynar Songwood, Ravus and Darlissa and Sonya Darkhallow; Hyjal gains Time-Lost
  Battalion and Council of Thorns (23 items). Raid keys are written as numbers, not strings.
- `build-sources-att.py`'s "nothing to write" refusal ran before the achievement raids and fired
  when every instance was already covered; it now runs after them and allows an all-covered result.
- `build-availability.py` `RELEASED_RAIDS` / `RAID_RELEASE_ORDER` name 16871 and 16597.
- A dungeon Sources.lua keys whose AllTheThings encounters it lacks is extended the same way
  (`extend_covered`): The Shaper's Terrace 16667 gets Ravasaur Hunters 253214 back and Krol'dok
  Stronghold 16842 Handler Ashka 259281, with their drops (280012-14, 275001-3). Sunken Temple's
  Hazzas 221943 left with the wowsims refresh and ATT has no encounter for it, so it stays gone;
  Bjork's drops (271209...) now come from wowsims' 256097 (Dibs d697c60b finding 3).
- `build-encounter-kinds.py` classifies Forever creatures the world DB does not know (Dibs
  d697c60b finding 1): an AllTheThings encounter creature or a DungeonEncounter name is a boss, a
  creature ATT lists in an instance (`crs={}`, `{"n",id}`, `n(id`) is trash, anything else is rare
  -- so Blackmaw Thrall/Headhunter, Strashaz Enchantress and Risen Sentry are trash and open-world
  named mobs like Kargra the Blind are rare; 607 of 607 Forever keys now have a kind. A key another
  Sources file also ships is classified by the rules, not as a boss just for being listed in
  SourcesATT.
- Scarlet Abbot 4303 (Cathedral, warcraft.wiki.gg/wiki/Scarlet_Monastery_mobs) and Rage Talon
  Dragon Guard 10366 (Upper Blackrock Spire, warcraft.wiki.gg/wiki/Rage_Talon_Dragon_Guard) are in
  `WING_EXTRA`, so no Forever boss stays on the split zones 796 / 1583 and Blackrock Spire and
  Scarlet Monastery are no longer listed beside their wings (Dibs d697c60b finding 2).
- Pawn's refreshed ClassicHawsJon.lua added Death Knight and Monk scales to its Classic branch;
  `build-bis-weights.py` keeps only the nine Classic classes for Vanilla, TBC and Forever (Forever's
  client has no class 6 or 10 talent tree). All three were rebuilt from the refreshed file and gain
  the druid `guardian` scale, which joins `lib._noThreatSpecs[11]`.
- Peer Review 76798d1c: `build-encounter-kinds.py` `boss_source_keys` keeps every Encounter
  Journal key a boss and drops only the att keys another Sources file also lists (the first cut
  stripped Journal bosses AtlasLoot also lists, which would have mis-kinded Cata/Mists bosses on
  their next rebuild); `encounter_kinds_check` pins it. `extend_covered` skips an ATT encounter
  whose creatures any Sources file already lists. Handler Ashka 259281 is its own fight
  (DungeonEncounter 3453, map 3039), so Krol'dok Stronghold lists no fight twice.
  `forever_release_check` now requires every instance SourcesATT shares with Sources.lua to start
  with Sources.lua's list exactly, so a Sources.lua rebuild cannot be silently undone. Known cost:
  those four instances (16597, 16667, 16842, 16871) take SourcesATT's provenance, because
  `LoadSources` replaces an instance's list rather than appending to it.
- The AH scan button now sets `SetMotionScriptsWhileDisabled(true)`: it disables itself while a
  scan runs, and the client sends a disabled button no OnEnter, so its tooltip never showed during
  a scan. `pricescan_spec` builds its AuctionFrame stand-ins with `CreateFrame`, which is how the
  harness found it. Its legacy-frame anchor test sets `TitleContainer = false` on that stand-in:
  run before `pricewindow_spec` installs `env.frames`, the hollow frame answers every key, so the
  button took the modern title-bar anchor and the test failed in alphabetical order only.
- `Tests/libitemdb_spec.lua` evicts LibItemDB-1.0 from the shared LibStub before loading it, so a
  spec run after the where-to-get specs no longer inherits their items and Alt+click setting.
- The same wowsims refresh dropped the `Sources.lua` drop row of 19 Forever items (data_pairs:
  41 pairs in rows now empty), mostly open-world trash in zones 11 Wetlands, 16 Azshara and 36
  Alterac Mountains (Mana Echo, Saturated Remnant, Swarming Imp, ...). The ones checked
  (286983, 286987, 287034) keep a zone in ItemLocationsWorld; 287034 also keeps a learned drop.
- Tool fixes found on the way: `fetch-pawn.py` still read `build-gems.GEM_FILE`, removed when gems
  left Pawn, and stopped every Forever rebuild at the fetch step; `rebuild-forever.py` refused the
  empty argument the desk passes for a full run; `tarball-read.py` crashed printing non-cp1252
  text; the `itemdb-tarball` desk tool's `repo` field (which collided with the desk's own routing
  field) is now `sims`.

### Relicensed from MIT to GPL v3

- `LICENSE` is now the verbatim GNU GPL v3 text (the same file as LibProfessionDB's, which made
  the same change today, inbox 8f1a4497); releases up to v1.17.0 stay MIT. Operator's decision,
  2026-12-17, because LibItemDB ships data extracted from GPL server databases: CMaNGOS
  classic/tbc/wotlk-db and SkyFire_548 are GPL-3.0 (GitHub licence API), and TrinityCore's source
  headers say "GPL version 2 ... or (at your option) any later version" (`Main.cpp`). MIT inputs
  (AllTheThings, every wowsims repo) fit inside GPL v3. Not verified: AtlasLootClassic and
  BestInSlotClassic ship only the GPL-2.0 text with no "or later" in their README or .toc.
  Pawn/HawsJon's CC BY-NC-ND stat weights cannot be included in a GPL work and are still to be
  replaced. README gains a License section; its gem line no longer credits Pawn.
- QuestieDB stays a build-time zone tie-breaker in `build-item-places.py` (operator's choice over
  an AllTheThings-coordinate replacement that moved 672 of 5,245 Vanilla places, measured and
  reverted); none of its data ships.
- New `docs/DATA_SOURCES.md`: every upstream with its licence as verified 2026-12-17, what is
  taken, by which builder, and the rule for what may ship under GPL v3.

### Imenso dropped as a Forever source (licence)

- Imenso/AtlasLootForeverImenso has no licence, so nothing may be taken from it. Removed
  `build-sources-imenso.py`, `fetch-imenso.py`, `Tests/imenso_reference_check.py` (and its
  `.writ-suites.json` entry), `Data/Forever/_core/SourcesImenso.lua` + `SourceNamesImenso.lua` and
  their `ItemDB_Camelot.toc` lines; `rebuild-forever.py` no longer fetches or runs it.
  `build-encounter-kinds.py` loses the synthetic-id-by-name rule (`synthetic_kind`, "imenso name"),
  which nothing else reached; `build-instance-levels.py` and `report-unplaced-reagents.py` stop
  reading the files.
- `build-sources-att.py` now covers every instance `Sources.lua` lacks. City of Dalaran (16544),
  which only Imenso's file marked covered, then produced five bosses Sources.lua already keys under
  Alterac Mountains (36), and the builder refused the merge. `instance_lists` takes the shipped
  encounter keys and treats an area whose bosses are keyed elsewhere as covered; pinned in
  `att_places_check`. SourcesATT.lua is byte-identical.
- Rebuilt Forever `--from=sources-att` at the 1.60.1.71346 pin. Accepted data-pairs loss: every
  Imenso trash / plans / chest grouping in the classic dungeons (38 EncounterKinds keys), the Bjork
  boss (271209, 271210 and 271217 keep "World Drop"), City of Dalaran's instance and its 28-35
  level range. 277507 (a Dalaran key) now has no source. 273088, 274286, 275989 and 275996 keep a
  place from another file.

### Gem data from the client, not Pawn (licence)

- Pawn's gem files are CC BY-NC-ND 3.0 (their own headers; our Gems.lua headers had said CC
  BY-NC). NoDerivs does not allow re-expressing them. `build-gems.py` now reads the client's own
  DB2: `ItemSparse.Gem_properties` -> `GemProperties` (Type: 1 meta, 2 red, 4 yellow, 8 blue;
  `Enchant_ID`) -> `SpellItemEnchantment` (effect 5 = stat id + amount, effect 4 school 0 = armour,
  effect 3 = an equip spell decoded through `itemdb_common.aura_rows_by_spell`, split out of
  `equip_aura_rows`). Melee + ranged rating pairs fold to one value; a ranged-only rating keeps a
  ranged name and is not priced; a damage + healing aura pair of one amount is spell damage only,
  as the TBC walk reports gear.
- Against the Pawn-built files: TBC and Wrath agree on every Pawn gem but 23120, which the client
  names "+8 Spell Penetration" (Pawn: 6). Cata and Mists differ where the client changed the gem
  (spell-power gems to intellect, spell penetration raised in Cata and turned into PvP power in
  Mists, cogwheels 567 -> 600, Mists scaling amounts on old gems), and the client lists more gems
  than Pawn did: TBC 246 (Pawn 132), Wrath 597 (368), Cata 868 (445), Mists 1204 (605). Mists
  amounts on scaling enchants are the client's stored EffectPointsMin; not checked in game.
- `gems_socket_check` pins the decode on synthetic rows and that no shipped Gems.lua names Pawn.

### AllTheThings pin moved to 5.5.8 (Vanilla and Forever)

- ATT auto-updated 5.5.6 -> 5.5.7 -> 5.5.8 during the session; `FROZEN_ATT_RELEASE` Vanilla and
  Forever now pin 5.5.8. Rebuilt Vanilla `hidden`, `item-sources`, `item-places` and split-seasonal,
  then `rebuild-forever.py --from=hidden`. Vanilla's data is unchanged by the move (12,315 era ids
  either side).
- ATT 5.5.8 compiles repeated values into a per-file shared table (`local a={...}`, used as
  `c=a[2787]`, `minReputation=a[10]`). The regex readers saw none of them: Forever's Classes.lua fell
  from 243 ATT class rows to 8 (totems, librams and class-quest rewards became all-class) and RepLoot
  lost 245 faction rewards. New `itemdb_common.att_inline_shared` / `att_category_texts` expand
  `a[n]` before any regex reads the text; `build-classes`, `build-rep-loot`, `build-sources-att` and
  `build-hidden`'s `att_content_ids` use them. Classes is back to 3,232 rows (243 from ATT) and
  RepLoot loses nothing. Pinned in `att_classes_check`.
- Accepted data-pairs loss: Forever 15882/15883 (the druid Half Pendants) lose `Moonglade|quest`
  because ATT now files them under the shrine objects that drop them, and the quest giver Tajarri
  (11799) drops out of ItemPlaces / PlaceNames as no row names him.

### Season of Discovery items hidden on Forever (Dibs f8181de2)

- `build-hidden.py` hides a Forever item at or above id 25000 that ATT lists only in its
  `db/VanillaSOD` tree, neither in `db/Camelot` nor `db/Vanilla` (`ATT_SEASON_TREE`,
  `season_only`). 829 items, Wolfshead Trophy 212568 among them; `att_served_check` asserts none
  has a learned Forever place.
- `att_extract.lua` read nothing from the SoD tree: every file there opens with
  `if not (C_Seasons and C_Seasons.GetActiveSeason() == 2) then return end`, and the extractor's
  permissive stub answered a table. It now defines `C_Seasons.GetActiveSeason` (2 for a
  `VanillaSOD` path, 0 otherwise), reads `SeasonOfDiscovery.lua`, and reports a file that fails to
  compile instead of skipping it silently. Pinned in `att_extract_check`.

### Smaller fixes

- `build-learned-places.py` already ignores TOGTools' new `Skinning` source kind (TOGTools
  96d246a1); `learned_places_check` now pins that a skinning record is not a creature drop.
- `data_pairs_check.py` crashed printing non-Latin place names to a cp1252 console; it now writes
  UTF-8.
- `build-sources-att.py` prints, per achievement raid, the ATT drops it leaves out because the
  Forever core does not have them. Today: 51 Barrow Deeps and 169 Hyjal Summit drops (Blackmaw
  Chopper 278669 among them). Shipped by the full rebuild above; one Barrow Deeps drop (278940) is
  still not in the walk.

### GetEncounterDisplayID (MINOR 57)

- Dibs (thread de5f13c0) wants a portrait beside each boss. New `tools/build-encounter-displays.py`
  writes `_core/EncounterDisplays.lua` (Vanilla, TBC, Forever; loaded after EncounterGameIDs in each
  TOC): for every Sources key EncounterKinds calls a boss or a rare, the CMaNGOS creature's most
  probable display id that the client has in CreatureDisplayInfo. Covered: Vanilla 292 of 293, TBC
  413 of 414, Forever 393 of 450; the rest are creatures absent from the CMaNGOS database it reads.
- Two Forever rows whose label differs from the creature drawn are kept: 14324 "Tribute" draws
  Cho'Rush the Observer (Vanilla's name for that key, and the client's DungeonEncounter 367), and
  11058 "Ezra Grimm" draws the npc CMaNGOS still calls Fras Siabi (TrinityCore: Ezra Grimm).
- Trigger creatures have an invisible body, which would draw an empty portrait: display 1126 is
  excluded by id (its model has real users) and display 11686 with every display on its model.
  `CURATED_CREATURES` draws Balnazzar (10812) as himself instead of Grand Crusader Dathrohan, and
  the Illidari Council (23426, an invisible controller) as Gathios the Shatterer.
- The builder lists displays with no texture of their own for review (4 Vanilla, 27 TBC, 4 Forever:
  C'Thun, Thaddius, Nightbane and the like). They are kept as real bosses' displays; how each
  portrait looks has not been checked in game.
- `lib:LoadEncounterDisplays` / `lib:GetEncounterDisplayID` return a number or nil.
  `Tests/encounter_displays_check.py` and libitemdb_spec pin it, and `rebuild-forever.py` runs the
  builder after encounter-kinds.
- The loop that reads a version's Sources and SourceNames files was in both encounter builders; it
  is now `itemdb_common.shipped_encounters`. Their identical `norm` is now `itemdb_common.norm`.

### GetEncounterByGameID (MINOR 56)

- Dibs (thread 138ff980) matched `ENCOUNTER_END` to ItemDB's bosses by name, which fails on other
  client languages. New `tools/build-encounter-game-ids.py` writes `_core/EncounterGameIDs.lua`
  (Vanilla, TBC, Forever; loaded after EncounterKinds in each TOC) from the client's
  DungeonEncounter table: each Sources instance is placed on its client map (`build-instance-levels`'
  map matching, else the one map whose encounter names match its bosses), then a DungeonEncounter row
  takes the encounter keys with its normalised English name on that map, or the world DB's kill
  credit on that map, plus `CURATED` group fights (Ring of Law, The Seven, The Lost Dwarves,
  Silithid Royalty, Edge of Madness, Atal'ai Defenders, the Sunken Temple dragon pairs, Reliquary of
  Souls, Opera Hall, Vazruden). Matched game encounters: Vanilla 251, TBC 307, Forever 321; the
  builder prints every unmatched boss. Forever's 3495, which the client names "Infurnus", is curated
  to Magmatus (261316) in The Hall of Thanes (Dibs thread 908a24af): map 3065 has four
  DungeonEncounter rows, the other three match our other three bosses there by name, and Infurnus
  and Magmatus are what is left. Not checked against a live kill. Season of Discovery rows on Vanilla maps are left unmatched on
  purpose (different loot). Ring of Law and Opera Hall membership rest on game knowledge, not data.
  `lib:GetEncounterByGameID` returns a number, a table copy, or nil. `encounter_game_ids_check`
  (red-checked by dropping the same-map rule), libitemdb_spec, toc / provenance specs and
  verify-manifest pass. `rebuild-forever.py` runs the builder after encounter-kinds.

### Learned places keep their lifetime loot counts (TOGTools 2c628bc7)

- Ultimate Tools' profCapture now counts corpses, moving each existing total once to `oldCount` and
  restarting `count` at 0. `build-learned-places.py` read `count` alone, so every old record would
  have ranked as seen once, and that rank orders an item's learned places and picks a creature's name
  and spot. `capture_from_sv` now sums `count` and `oldCount`; two assertions in
  `learned_places_check` pin it. No data was rebuilt for this.

### Wrong translated place names (Dibs peer review 58b95d89)

- CMaNGOS TBC's `locales_creature` names Ragnaros (11502) 'Lavaexplosion' in German, and every
  flavour's deDE PlaceNames.lua copied it. `build-item-places.py` now applies `PLACE_NAME_FIXES`
  after either locale reader (`apply_place_name_fixes`; an override equal to the English name drops
  the row so the English fallback shows). A sweep in `item_places_check`, now a standing assertion,
  compares every CMaNGOS translation that shares no word with the English name against
  TrinityCore's own locale table (`retailtrinity.sqlite`) and found four more: Vi'el (16015, a
  vendor named 'Vicious Gladiator's Gavel' in all eight languages), and frFR Bale (2806, 'Balle'),
  Brine (5899, 'Eau salée') and Apex (19940, 'Sommet'). 108 other flagged names match TrinityCore
  and are real localizations (Hogger -> Lardeur, Loatheb -> Horreb). Rebuilt for Vanilla, TBC,
  Wrath, Cata, Mists and Forever at their stamped builds; Retail's names come from TrinityCore,
  which every override agrees with, so it was not rebuilt.
  TrinityCore is a Retail snapshot, so a Classic client could differ; not checked in game.
- The TBC rebuild picked up a replaced `tbcmangos.sqlite` cache (f888b9102b68 -> 4173b390b503):
  Akubar the Seer (8298) went from 8 spawns to 3. Wrath, Cata and Mists read that same cache for
  their place names; nothing but the fixed rows changed there.
- The Wrath rebuild picked up a replaced `wotlkmangos.sqlite` (3aaca37381c6 -> efcefba3700b).
  Oloraak (19045, Shattrath) lost his own `npc_vendor` rows (Sunspring Carp 27858, Zangar Trout
  29452) and now sells vendor template 442's six fish foods; every one of those already lists
  eight lower-id vendors, the per-item cap, so he is no longer named in Wrath. Stormforged
  Artificer (29376) and Mechagnome Laborer (29389) gained spawns. Cata and Mists ItemPlaces did
  not change. The losses are recorded in `Tests/data_pairs_accepted.json`.
- `tools/world-db-query.py` (the itemdb-worlddb desk tool) crashed on any Korean, Chinese or
  Russian row (cp1252 stdout); it writes UTF-8 now.

### AllTheThings 5.5.6

- ATT auto-updated 5.5.5 -> 5.5.6 on 2026-12-14, and every ATT reader refused (the gate's
  att-places, forever-release and rebuild-determinism checks). `FROZEN_ATT_RELEASE` Vanilla and
  Forever moved to 5.5.6. Rebuilt: Vanilla `hidden` (pinned 1.15.9.69722) then `split-seasonal`
  (27 Hidden rows to the overlay), and Forever from `hidden` through `rep-loot` with
  `itemdb-rebuild-forever --from=hidden`. What 5.5.6 changed on Forever: Nightscape Cloak 8195 is
  no longer hidden (data-shrink: Forever Hidden.lua 2019 -> 2018, NOT recorded -- the floor is the
  operator's to move); Pattern: Runed Stygian Leggings / Boots / Belt (20546-20548) lost their
  Blackwing Lair gate, following the release table forever_release_check recomputes; 72 more
  ItemLocationsWorld rows, 38 more ItemPlaces rows. ATT's own entries for 8195 and 20546-20548 were
  not read by hand. data-pairs losses recorded at HEAD cf6972876ff3, Bristleback Skullcrusher
  c253526 among them, which ItemPlaces.lua now defines so ItemPlacesLearned reuses it.
- `rebuild-forever.py`'s first run found two defects in it. Printing a builder's output to the
  Windows console crashed on a character cp1252 cannot encode (stdout now UTF-8). And a `--from`
  run moved `FROZEN_BUILD["Forever"]` (the installed client is 1.60.1.71427), restamping five
  Forever files while the rest kept 1.60.1.71346; a `--from` run now keeps the pin, the pin was put
  back to 71346, and the rerun restamped those files. The Forever client being on 71427 means a
  full `itemdb-rebuild-forever` will move the pin and regenerate everything at that build.

### Item level on gear tooltips

- `AddReagentLines` adds an "Item Level:" line, before Item ID, on any item whose core equip slot
  is gear (not empty, a bag, quiver, shirt, tabard, ammo or `INVTYPE_NON_EQUIP*`) and whose item
  level is above 0. The label is the client's `ITEM_LEVEL` without its `%d` when that global
  exists, else English; whether the Era client defines it was not checked (the local Classic Era
  source tree has no GlobalStrings file). New setting `itemLevel`, on by default,
  with an "Item level on gear" checkbox in the /itemdb Tooltip tab (operator: "add it please, and
  also add the corresponding setting to shut it off for folks that don't want to use it").
  `libitemdb_spec` pins a helm (shown), a bag and a trade good (not shown), and the switch.

### Forever release gates follow release order, not key spelling (Peer Review efb7c1b8)

- `prereq_gates` keeps each quest's raid set instead of one union, and `merge_gates` reads them
  as AND within a quest (it opens when its last raid opens) and OR across quests (the item is out
  when its first quest opens). A quest already fully open releases the item. Raids are ranked by
  the new `RAID_RELEASE_ORDER` (Molten Core and Onyxia 1, Blackwing Lair 3, Zul'Gurub 4, both
  Ahn'Qiraj 5, Naxxramas 6), not `min(key=str)`; `pick_raid` (quest gates) takes the later pending
  raid by the same rank. On Forever 21 item gates moved to a later raid with the totals unchanged
  (1,423 item gates, 579 quest gates): Atiesh 22589 waits on Naxxramas, not AQ40, and the Blessed
  Qiraji weapons (21242...) on AQ40, not Blackwing Lair. Every raid involved is still unreleased,
  so no player-visible answer changed today. `forever_release_check` pins an AND, an OR and an
  already-open case, red-checked by taking the latest quest instead of the earliest, and that
  `RAID_RELEASE_ORDER` agrees with `PHASE_RAIDS`' phase order and ranks every numeric raid
  Availability.lua answers for.
- `forever_release_check` also fails when an item gated on a raid not yet out has a vendor row in
  ItemLocationsWorld that no world-DB vendor sells; those rows name a zone, not a creature, so the
  item is the finest grain it can test. The shipped file has none.
- `att_places_check` compares the installed AllTheThings release with `FROZEN_ATT_RELEASE`
  before listing unread categories, so an auto-update fails as "ATT moved off the pin" rather than
  as a missing category (Peer Review efb7c1b8 F4).

### IsQuestReleased (MINOR 55)

- `build-availability.py` writes a `quests` table into `LoadReleaseGates`: `quest_release_gates`
  ties a quest to a raid when it or its PrevQuestId chain requires an item that drops only in one
  raid, or when it rewards an item gated on one; two raids pick the one not out. The library's
  `IsQuestReleased(questID)` answers false / true from that table and nil for an untied quest.
  Questbook asked (thread 9fb7094b) for its Current release filter, which until now could only see
  quests whose reward items are gated. `forever_release_check` pins the rule on synthetic quests
  and that the shipped table equals a fresh computation.
- Kill / use objectives tie a quest too: `ReqCreatureOrGOId1..4` (positive a creature, negative a
  game object) ties the quest to a raid when every spawn of that creature or object is on that
  raid's map. `raid_maps` maps a raid key to its client map through `Map.AreaTableID` or the area's
  `ContinentID`, raid maps only (`InstanceType` 2) -- without that filter Onyxia's Lair, whose area
  sits on continent 1, claimed all of Kalimdor and the gates went to 829. Quest gates 576 -> 579:
  6822 The Molten Core and 6823 Agent of Hydraxis (Molten Core), 9033 Echoes of War
  (Naxxramas). Creatures with no spawn row (kill-credit dummies, summoned bosses) and the slug raids
  (no map) still tie nothing. Not checked in game.
- A gated reward ties a quest only when the player is sure to get it: a fixed reward
  (`RewItemId`), or every one of its `RewChoiceItemId` choices gated. A quest offering a gated item
  as one choice of several stays untied, because the player can take another (self-audit 8f7884ab
  F2). Measured on Forever: no quest was tied only that way, so the 579 gates are unchanged; the
  builder prints the count on every run. A reward known only from ItemPlaces or AllTheThings is
  treated as fixed. Questbook's own fallback still uses any-choice for a quest ItemDB leaves nil.

### GetEncounterName / GetInstanceName (MINOR 55)

- `lib:GetEncounterName(encounterID)` and `lib:GetInstanceName(instanceKey)` return one name from
  `srcEncName` / `srcInstName`, or nil for an unknown key (never `GetInstances`' `"Instance <id>"`
  placeholder). Dibs asked (thread 682f07b3) so its EPGP audit lines stop walking
  `GetInstanceEncounters` / `GetInstances` for one name. `libitemdb_spec` pins number, string and
  slug keys and the nil cases.

### Ultimate Tools' recipe vendors and recipe drops feed Forever's learned places

- `build-learned-places.py`'s `capture_from_sv` reads three of Ultimate Tools' `profCapture` tables
  from each account's `TOGTools.lua`: `stock`, `vendors` (every recipe a recipe vendor sells, a
  `v<npc>` entry on the vendor's map) and `drops` (recipe drops: a creature is a `d<id>` drop, a
  game object a `g<id>` object, with the drop count; the map when one was recorded, else the zone
  as the instance, which is how the capture records a dungeon). The operator: "this data has scroll
  locations and vendor info you need". The rebuild read 470 items from the Forever capture and
  Forever's ItemPlacesLearned.lua went from 228 to 501 items. A recipe drop names no creature, so
  its entity carries no name unless ItemPlaces.lua or Learned.lua already names it. Trainers teach
  spells, not items, so they give no item a place and are not read.

### One command rebuilds WoW Forever's data

- `tools/rebuild-forever.py`, run by the repo desk tool `itemdb-rebuild-forever` (operator
  2026-12-14: "when i say rebuild the forever data, you run all the external pipeliens, and pull
  all the data you need to from UTools"). Preflight stops before anything is written when the
  installed AllTheThings is not the Forever or Vanilla pin, or no Ultimate Tools walk is found
  under the Forever client. It then refreshes wowsims, atlasloot, pawn, imenso, cmangos and questie
  (`--update`). Only a full run (no `--from`) then moves `FROZEN_BUILD["Forever"]` to the installed
  `_forever_` client when that is newer, following the two earlier re-walks (2026-11-12,
  2026-11-21) where the whole tree was regenerated at the walked build. The move comes after the
  fetches and immediately before the first builder, because each builder is a subprocess that
  reads the pin from disk: a failed fetch leaves the pin where it was, and a failed builder says
  the pin moved and that `--from=<builder>` resumes at the new build (Peer Review bc140daf). It
  runs the 31 Forever builders in dependency order, runs data-shrink, data-pairs, forever-release
  and rebuild-determinism, and lists every Data/Forever file that changed with its line delta.
  `--from=<builder>` resumes after a failure (with `=`, because the desk passes `args` as one
  word) without fetching or moving the pin; `--skip-fetch` keeps the caches.
- AllTheThings' own cache (`fetch-att.py`) is not refreshed: Forever reads the installed addon's
  `db/Camelot` and `db/Vanilla`, which the preflight checks against `FROZEN_ATT_RELEASE`.
- `Tests/rebuild_forever_check.py` reads the generator every shipped Data/Forever file names in
  its header and fails while one is missing from the script's builder list, and pins the orders
  the builders depend on (effects before consumable-groups; every Sources builder before
  encounter-kinds, instance-levels, item-sources and availability; item-places before
  learned-places and availability). It also drives `main()` with the subprocess runner replaced:
  a full run moves the pin after the last fetch and before the first builder, a failed fetch
  leaves it, a failed builder names `--from=<builder>`, and a `--from` run leaves
  `tools/itemdb_common.py` byte-identical. Red-checked by moving the pin back before the fetches.
- `build-learned-places.py` also reads Ultimate Tools' per-vendor stock (`profCapture.stock` in
  every account's `TOGTools.lua` on the version's client; `--stock-sv` names files instead). Each
  stocked item becomes a learned vendor entry keyed `v<npc>`, the key Learned.lua uses, so a vendor
  seen both ways merges into one entry, and the same rules apply: only places a shipped ItemPlaces
  row lacks, names only from an English client (`locale`). A stock record carries the vendor's map
  but no coordinates, so the place is the map alone. `learned_places_check` pins the reader (red on
  the first key spelling, `vendor:<npc>`, which left the two captures of one vendor unmerged). The
  Forever client holds no stock yet; the rebuild added three rows from newer Learned.lua captures
  (15428, 226883, 226888) and the header now counts both kinds of SavedVariables. Recipe vendors and
  recipe drops followed in the next entry.

### build-sources-att takes --wago-build

- `itemdb-build-pinned` refused `build-sources-att.py` (exit 2, unrecognized `--wago-build`), so it
  could only run at `FROZEN_BUILD`. It now takes the flag like the other builders; a pinned Forever
  run at 1.60.1.71346 writes the same 112 items and 54 bosses.

### build-availability: one gate computation, checked against the shipped file

- `raid_tied_items` and `rep_rewards` are gone. No builder called them once the place builders took
  the classic-tree fallback for every item Camelot does not place; only `forever_release_check`
  did, as a second copy of `main`'s gate setup that already differed from it (it left out
  ItemPlaces quest givers; Peer Review 5508d5a7 sideways 2).
- `main`'s gate computation is now `release_gates(version, raids, released)`, and
  `forever_release_check` asserts the shipped `Availability.lua` gates equal a fresh
  `release_gates` over today's shipped data. That catches a stale Availability after any Sources,
  ItemPlaces or ATT rebuild, and an item the fallback restores with an unreleased raid's ATT phase
  but no gate. The Onyxia (18705) and world-vendor (159) cases now read the shipped gates.
  Red-checked by deleting the shipped `[22523]` gate: three checks failed, and the Korfax/Dosantos
  check, which crashed sorting `None` beside a string, now reports instead.
- The rebuilt `Availability.lua` differs only in the builder's fingerprint.

### Forever release gates: item-level ATT phases, client-listed items, earliest phase (Peer Review 5508d5a7)

- `att_places.lua` wrote an item's line with its PARENT's context, so column 11 carried only an
  ancestor's phase and every phase AllTheThings puts on the item itself was lost (22528 sits as
  `i(22528,{phase=15})` under an unphased `h(-63)`). `emit` now takes the item's own context's
  phase (the item's, else the inherited one); the rest of the line still reads the parent
  context, because `child` sets `src="item"` for an `i()`, which `kindOf` reads as a container.
  `att_places_check` pins it with a fixture (own phase under an unphased parent, inherited, own
  over the parent's) and went red on the old call.
- Tried and reverted: leaving out of `phase_ties` every item the Forever client's
  CollectableSource vendor table lists (Peer Review F2). Joined through the appearance, as
  build-item-places does, that table "lists" 134 phase-tied items, among them C'Thun's 21126,
  Jin'do's 19884 and Faerlina's 22940. Their CollectableSourceInfo rows describe them as raid boss
  loot ("Ahn'Qiraj Temple C'thun"), and the vendor rows name creature 185791 (Searing Gorge /
  Silithus / Eastern Plaguelands) with VendorItemIDs 192306 / 181351 / 192173, none of which
  Forever's ItemSparse has. A row in that table is not evidence an item is sold now, so the rule
  would have served 134 unreleased raid items as out. `forever_release_check` now pins all three as
  still tied. The note in `curated_hidden.py` that this table "holds no item id below 25000" is
  about the VendorItemID column; the appearance join reaches classic ids.

### build-item-places' client vendor pass: VendorItemID tried and reverted

- Tried crediting a client vendor row to its VendorItemID instead of the item its appearance
  names, whenever the VendorItemID is a shipped item. VendorItemID is unreliable on both clients.
  On Retail it moved 30,839 rows to nonsense: Dirty Leather Vest's vendors became sellers of
  "Titan-Forged Pendant of Victory", and Rugged Trapper's Boots' became sellers of Warcraft Rumble
  toys. On Forever, 12792's row for Premier Kodohide Armguards 272461 names Drained Crystal
  Fragment 271771. Reverted. The appearance join stays, as the builder's own note about
  trade-supplier rows already said, and Retail and Forever item-places rebuild identical to the
  pre-change files. The concern that raised it stays open as a todo: a NAMED creature whose rows
  are appearance-only would be listed as selling raid gear. 185791 is unnamed in the world DB,
  so no such row ships today.
- That risk is now a check rather than a todo (Peer Review 2fdd9566). `forever_release_check`
  fails when an item gated on a raid not yet out has a vendor place in the shipped ItemPlaces that
  the world DB does not list (`cmangos_vendor_rows`). A plain "gated items have no vendor" rule
  was measured first and is wrong: 49 gated items have world-DB vendors by design, such as the
  Zandalar Tribe recipes 19764-19781 waiting on Zul'Gurub. The check is clean today, and it went
  red with `v185791` added to C'Thun's 21126.
- `phase_ties` names the raid of an item's EARLIEST phase (`phase_order`: 13-16, then 15xx / 16xx
  as their major phase), not the smallest raid key as a string, which put a phase 3+4 item on
  Zul'Gurub instead of Blackwing Lair. `merge_gates` still picks among prerequisite raids by key
  spelling; it has no phase to order by.
- Rebuilt Forever Availability: 1,231 -> 1,358 gates, 964 -> 1,091 of them from a phase (1,329
  items phase-tagged, was 1,188). `data_pairs_check` lost 4 pairs, all moves to the item's own
  tag: recipes 20554 / 20555 BWL -> ZG (`r(24914,{itemID=20554,phase=14})` under a phase-13
  parent) and 20756 / 20757 ZG -> AQ40; recorded. Peer Review's example 19268 stays ungated,
  correctly: Forever's own tree places it. So does 21987, a quest objective in db/Camelot.
- Docstrings removed from the regions touched (no-comments directive): build-availability's
  module docstring described two gate kinds while the builder writes four -- quest rewards of a
  raid-only item, prerequisite-quest chains, `RAID_FACTIONS` reputation rewards, and ATT content
  phases (`PHASE_RAIDS`: 13 BWL, 14 ZG, 15 / 15xx AQ40, 16 / 1601 Naxxramas, for items whose every
  db/Vanilla entry is tagged and which neither db/Camelot nor the client lists). Also
  `read_base_places`, `phase_ties`, `base_phase_ties`, `parse_att_phases`, `att_base_phases`, and
  `att_places.lua`'s header. Its column layout, for the record: item, kind (drop / vendor / quest /
  object / container / crafted / other / objective), npcs, object, quest, map, inst, root, area
  (instance zoneTextAreaID), enc (enclosing `e()` id), phase. Skips (`u`, `rwp` at or below the
  client patch, `awp` above it) are inherited down the tree.

### att_places reads AllTheThings' WorldEvents

- `att_places.lua` read a hard-coded list of twelve category files with no `WorldEvents`, and the
  installed db/Vanilla ships `Categories/WorldEvents.lua` (db/Camelot does not). Every item ATT files
  under a world event was invisible to Forever's classic-tree fallback. `att_extract.lua`, which
  build-hidden uses, already read it.
- The category list now lives once, in `itemdb_common.ATT_PLACES_CATEGORIES`, passed to the
  extractor as arguments. `ATT_PLACES_SKIPPED` names the files left out on purpose
  (HiddenAchievementTriggers, HiddenQuestTriggers, NeverImplemented). `att_unread_categories`
  reports any other file, at every extract run, and `att_places_check` fails when an installed
  Vanilla or Forever tree has one. So a category ATT adds later goes red instead of going unread.
  The fixture went red with WorldEvents taken out of the list.
- Rebuilt Forever (item-sources, item-places, learned-places, availability, factions). The
  db/Vanilla extract grew from 23,777 to 24,233 entries; ItemLocationsWorld 18,093 -> 18,112 items;
  ItemPlaces 10,156 -> 10,195; Availability gates 1,358 -> 1,441 (Naxxramas 260 -> 308, AQ40
  485 -> 514). `data_pairs_check` lost no pairs. Vanilla's own data does not change: no Vanilla
  builder reads `att_places.lua`.

## [v1.17.0] - 2026-12-13

### Forever on wago 1.60.1.71346 (ProfessionDB 013ab7ec)

- `FROZEN_BUILD` Forever 1.60.1.71037 -> 1.60.1.71346 and every Forever file stamped with the old
  build rebuilt (37 files: the item-scoped builders, locales, the ATT readers, the place chain).
  274490 Centaur Hoofwarmers now reads Leatherworking (its recipe first appears in this build's
  SkillLineAbility). The 756 bare `{"Crafted","crafted"}` rows ProfessionDB listed stay: they come
  from create-item spells no profession teaches, and dropping them would delete true data.
- Client changes the rebuild carried, reviewed in `data_pairs_check` and accepted at the
  operator's prep: 19 SellPrices rows and Linen Cloth 2570's Engineering reagent row are gone from
  the client data; three druid talents renamed; three food stat values changed; a few item names
  changed in translation.
- Sayge's Dark Fortune (23735-23738, 23766-23769) is a dummy aura plus a trigger at 71346 (aura 80,
  +10% stat, at 71037), so Forever's AuraBuffs.lua no longer carries the eight fortunes. Whether
  the server still applies the stat waits on the operator's in-game test (todo
  tb8bed8e91d1e17a2); `aura_buffs_check` pins their absence until then.

### AllTheThings 5.5.4: Vanilla and Forever pins moved, ATT readers rebuilt

- AllTheThings auto-updated to 5.5.4 in `_classic_era_`, the install that serves both `db/Vanilla`
  and `db/Camelot`, so `att_categories_dir` refused every Vanilla and Forever ATT reader.
  `FROZEN_ATT_RELEASE` Vanilla and Forever 5.5.3 -> 5.5.4. Rebuilt Vanilla hidden, item-sources,
  item-places (pinned 1.15.9.69722) and split-seasonal; Forever sources-att, hidden, item-sources,
  item-places, learned-places, classes, rep-loot, availability, factions, encounter-kinds and
  instance-levels (pinned 1.60.1.71037 where the builder takes it).
- Vanilla: only the ATT stamps changed; no row moved.
- Forever, from 5.5.4's own data: about fifty Mount Hyjal and two Winterspring items ATT filed as
  quest rewards are now mob drops, and a dozen more items gained a Mount Hyjal quest row; 287992's
  Feralas drop is gone; Wormwing Windwitch's learned row is gone because item-places now places
  those items itself. Quest-reward gates stay at 266. `data_pairs_check` listed all 60 lost pairs;
  they were reviewed and recorded.

### Hyjal Summit encounter keys no longer follow ATT's creature order (Dibs 1f2f5e63)

- `build-sources-att.py` keyed an achievement raid's encounter criterion by the first creature
  ATT's `e()` lists. 5.5.4 reordered two of them (`e(3339,{crs={250081,263564}})`,
  `e(3347,{crs={250080,250082,250084,263142,263143}})`), so the first rebuild re-keyed Time-Lost
  Battalion 263564 -> 250081 and Council of Thorns 250084 -> 250080 and Dibs' strategy specs went
  red. New `ENCOUNTER_KEYS` pins each ATT encounter to its released npc;
  `pinned_encounter_keys` refuses the build when ATT stops listing a pinned npc for its encounter
  (`att_encounter_creatures` reads npcID plus every crs). The encounter's drops are now taken by
  its `e()` id (`att_encounter_drops`), so they follow the fight whichever creature keys it. Both
  fights are back on 263564 / 250084, the ids v1.16.1 shipped. `forever_release_check` pins all
  three helpers, the `raid_lists` drop path, and both shipped keys.

### build-availability refuses an unread AllTheThings base (self-audit d6177f8e F1)

- `main()` read `att_base_places` and dropped its reason, so a rebuild on a machine without
  AllTheThings `db/Vanilla` or Lua silently lost the gates only those quest rows set (the hunter
  chain's demon heads 18952-18955, Elementium Bar 17771). New `read_base_places` exits with the
  reason when the version has an `ATT_BASE` and nothing was read or the extract exited non-zero.
  `build-item-sources.py` and `build-item-places.py` had the same gap (`if base_src:` is true for
  a "not read (...)" reason, so they stamped it and shipped without the raid-tied fallback rows);
  all three builders now go through `read_base_places`, the two place builders passing their
  pinned build. `forever_release_check` pins the refusals and the build pass-through.

### Forever data repaired: every classic-tree place restored; AllTheThings 5.5.5

- Asked whether the data removed on 2026-12-10 was repaired: it was only partly. The phase work
  below restored raid- and phase-tied items, but 93 classic-tree items with no raid or phase tie
  stayed dropped (consumables ATT files as quest rewards, e.g. Elixir of Lion's Strength 2454,
  and the old PvP rank gear, e.g. Blood Guard's Silk Footwraps 16485). `build-item-places.py`
  and `build-item-sources.py` now take the db/Vanilla fallback for every item db/Camelot does not
  place; the raid / phase gates in Availability.lua remain the flag for what is not out yet.
  ItemPlaces 16,229 -> 16,329 rows (the 2026-12-10 wide build had 16,250), ItemLocationsWorld
  18,055 -> 18,093 (had 18,073). item-places now prints the classic-tree items it still cannot
  place (`withheld_base_items`): 2 today, 190179 and 190180, whose creatures the world DB does not
  name.
- AllTheThings auto-updated to 5.5.5; `FROZEN_ATT_RELEASE` Vanilla and Forever 5.5.4 -> 5.5.5 and
  every ATT reader of both rebuilt. Vanilla changed only its stamps.
- Regression caught in this rebuild: the 11th extractor column (phase) made
  `build-sources-att.py`'s `att_npc_drops` / `att_encounter_drops` skip every line (they took
  exactly 10 columns), so The Barrow Deeps and Hyjal Summit were written with 0 drops. Both read
  10 or 11 columns now; `forever_release_check` checks the 11-column reading and that both raids'
  bosses drop items in the shipped file (red on the broken build, green after).

### Forever: not-yet-released content stays in the DB, flagged by content phase

- The operator checked Light's Hope Chapel on WoW Forever (2026-12-12): Quartermaster Miranda
  Breechlock is there; Korfax and Archmage Angela Dosantos are not. Then, on hearing that the
  2026-12-10 narrowing had dropped the Scourge Invasion places: _"you can leave them in the DB,
  they just need the flag for naxx ... i'd be happier with metadata so that we can enable 'stuff'
  when it's ready"_.
- `tools/att_places.lua` carries ATT's `phase` down the tree like `rwp` and prints it as an 11th
  column; `itemdb_common.parse_att_phases` / `att_base_phases` read it (the 9-tuple
  `parse_att_places` rows are unchanged), and `att_places_text` caches one extractor run per
  tree and patch. ATT's own NameDB names the phases: 13 Phase 3 (Blackwing Lair), 14 Phase 4
  (Zul'Gurub), 15 / 1501-1504 Phase 5 (Ahn'Qiraj), 16 Phase 6 (Naxxramas) and 1601 the Scourge
  Invasion.
- `build-availability.py`: `PHASE_RAIDS` maps those to Forever's raid keys; `phase_ties` ties an
  item whose every classic-tree entry carries an unreleased raid's phase, leaving out any item
  Forever's own tree places; `base_phase_ties` feeds `raid_tied_items`, so item-places and
  item-sources restore those places from the classic tree, and availability gates them. A phase
  gate never replaces an existing, more precise gate (the first run moved 36 Ruins of Ahn'Qiraj
  rewards from AQ20 to AQ40 and Thunderfury from Molten Core to Blackwing Lair; fixed before
  shipping). Forever gates 266 -> 1,233 (967 by phase); the classic-tree pass restores 475 items in
  ItemPlaces (was 308) and 40 in ItemLocationsWorld (was 9), the Scourge Invasion insignia among
  them. Not verified in game that every phase-gated item is absent on Forever today.
- Korfax (16112) / Dosantos (16116) now offer 18 items, all gated to Naxxramas (3456): the 16
  tier 3 turn-ins, Insignia of the Dawn 22523 and Ramaladni's Icy Grasp 22707. Miranda (11536) is
  placed with her 20 Argent Dawn wares, none gated. `forever_release_check` pins `phase_ties`,
  `parse_att_phases`, the phase table and all of the above; README's `IsItemReleased` row says
  phase-gated items stay in the DB and turn `true` when the raid is released.

### Forever rebuilds are byte-identical (self-audit d6177f8e F4, Peer Review 9679ca3b LOW 2)

- The 2026-12-10 claim that two Forever item-places / item-sources builds agree compared size and
  line count only. New `Tests/rebuild_determinism_check.py` runs each builder twice at the build
  its shipped file stamps and compares every `Data/Forever` file by sha256; both builders pass.
  Red-checked by injecting a hash-ordered source line into `build-item-sources.py`. Declared in
  `.writ-suites.json` and listed in CLAUDE.md.

## [v1.16.1] - 2026-12-11

### WoW Forever: three bosses no longer listed twice (Dibs 7bc5f6d7)

- `build-sources-imenso.py` gave every Imenso boss a synthetic encounter id, so a boss
  `Sources.lua` already lists in a covered instance appeared twice in `GetInstanceEncounters`:
  Lady Anacondra (Wailing Caverns, 3671 and 91459529), Sergeant Bly (Zul'Farrak, 7604 and
  92939836) and Durgen Dirgehammer (The Hall of Thanes, 261319 and 92538219), splitting their
  loot across two rows. New `covered_bosses` / `shipped_enc_names`: in a covered instance, a boss
  whose normalised name matches one `Sources.lua` lists keeps that encounter's id, and only its
  extra items are added under it. Forever: 41 -> 38 Imenso bosses; EncounterKinds 582 -> 579 keys.
  Rebuilt sources-imenso, sources-att, encounter-kinds (pinned 1.60.1.71037), item-sources,
  availability, factions. `Tests/imenso_reference_check.py` pins `covered_bosses` and that no
  shipped Imenso encounter repeats a covered boss (red-checked by disabling the match: it listed
  exactly those three); `encounter_kinds_check` now asserts 3671 / 7604 are bosses and the
  synthetic ids are gone.
- Bjork (90277119, Ruins of Lordaeron) is a real boss: the Forever client's DungeonEncounter 3412
  names it on map 2999, Ruins of Lordaeron (tool: itemdb-schema Forever at 1.60.1.71037).

## [v1.16.0] - 2026-12-11

### WoW Forever: which raids are out in the current release (MINOR 53)

- Dibs thread e9a34533: Dibs' Planner gains a "Current release" toggle, and which items are out is
  item data. New `lib:LoadAvailability(t)` / `lib:IsInstanceReleased(key)` /
  `lib:IsItemReleased(id)` / `lib:HasReleaseData()`, `lib:LoadReleaseGates(t)`, and a `released`
  field on `GetInstances()` rows. `nil` means unknown and consumers treat it as released, so a
  gap never hides anything. `HasReleaseData` replaces Dibs reading the internal `srcInstAvail`
  (thread 87189b35, Peer Review 07018b1a).
- `tools/build-availability.py` writes `Data/Forever/_core/Availability.lua` from `RELEASED_RAIDS`
  (the operator's table, 2026-12-09): Onyxia's Lair, The Barrow Deeps and Hyjal Summit are out;
  Molten Core, Blackwing Lair, Zul'Gurub, both Ahn'Qiraj raids and Naxxramas are not. Dungeons and
  every other flavour carry no answer. Move `RELEASED_RAIDS` with each Forever content release.
- `IsItemReleased` is `true` when any boss drop or `GetSources` location row names an instance
  that is out, `false` only when every such place is an instance that is not, and `nil` otherwise
  (no data, or another source such as a vendor, quest, world drop or reputation reward).
- Release gates (Dibs threads 87189b35, ee86786d): an item behind a gate whose raid is not out is
  `false` whatever its other places say. `build-availability.py` writes two kinds into
  `Availability.lua` via `LoadReleaseGates`: 266 quest rewards whose required item, or a
  prerequisite quest's, drops only in one raid (`build-tokens.quest_pairs` over the classic world DB, the required item's raid from
  the shipped Sources and ItemLocations; Master Dragonslayer's Ring 19384 waits on Blackwing
  Lair), and `RAID_FACTIONS` (Zandalar Tribe -> Zul'Gurub, Brood of Nozdormu -> AQ40) for their
  RepLoot rewards, which also list an outdoor quest-giver.
- `build-item-sources.py` on Forever (`CLIENT_CONTENT_VERSIONS`) names an instance location by the
  name Forever's own SourceNames ships for the map's area key ("Ahn'Qiraj", not AtlasLoot's
  "Temple of Ahn'Qiraj"; "The Temple of Atal'Hakkar", not "Sunken Temple"), so location rows match
  `GetInstances` names. Loot of a creature with no spawn row (Nefarian, summoned) now takes the
  instance whose Sources lists that creature as a boss, not "World Drop": Prestor's Talisman of
  Connivery 19377 and Head of Nefarian 19002/19003 read Blackwing Lair. 494 Forever
  `ItemLocationsWorld.lua` rows renamed, none added or lost. New `itemdb_common` readers:
  `source_names_table`, `shipped_instances`, `item_locations`, `source_items`, `shipped_places`.
- The fallback requires every spawnless loot owner to be a boss of one same instance (self-audit
  F1); the first cut took the first boss among them. Sickly Looking Fish 6299, 6458 and 13874 keep
  a "Zul'Gurub" drop row beside Fishing under the stricter rule, and it is correct: their only
  loot owner in the classic world DB is Gahz'ranka 15114 (rank 3, no spawn row), the Zul'Gurub
  boss summoned by fishing.

### Encounter kinds: which boss-list rows are bosses (MINOR 54)

- Dibs thread 6fbcaeb7: the Strategy tab listed every `GetInstanceEncounters` row as a boss, so
  Blackfathom Deeps showed Fallenroot Shadowstalker. New `lib:LoadEncounterKinds(t)` /
  `lib:GetEncounterKind(id)` and a `kind` field on each `GetInstanceEncounters` row: `"boss"`,
  `"rare"`, `"trash"`, `"object"` or `"npc"`, `nil` for unknown. A value outside the five is
  dropped on load.
- New `tools/build-encounter-kinds.py` writes `Data/<Version>/_core/EncounterKinds.lua` for every
  flavour (each TOC loads it after SourceNames). Journal and AllTheThings-encounter keys are
  bosses. Imenso's synthetic ids (>= 90,000,000) go by name: its "Trash", "Plans" and
  "Unassigned" groupings are trash, a creature's name takes that creature's kind, a gameobject's or
  item's name (Doan's Strongbox, Defias Gunpowder, The Book of Ur) is an object, any other name
  (Bjork, Lady Anacondra) a boss -- the first cut called every Imenso row a boss, which Dibs
  caught (thread 6fbcaeb7, reply 4cf5d798). Otherwise a world DB `instance_encounters` kill credit, rank 3, a client
  DungeonEncounter name (creature or shipped, which catches councils), or an elite with no world
  spawn (summoned) makes a boss; an AtlasLoot name that is a gameobject's and not the creature's
  makes an object (Chest of The Seven 9034, Dark Coffer 9438, Knot Thimblejack's Cache 14338 are
  all filed under npc ids); vendor/trainer flags (0x4 on classicmangos, 0x80 later) or a rank-0
  creature with gossip/quest flags make an npc; rank 2/4 a rare; anything else trash.
  `CURATED_KINDS` settles 38 keys the rules get wrong (council members such as Eric and Olaf,
  Scourge Invasion, holiday and elemental-invasion bosses, the event bosses Sneed's Shredder,
  Sergeant Bly and Ruuzlu, and rank differences between the world DBs) and wins over every rule.
- Rank alone was rejected as the boss signal: classicmangos rates Edwin VanCleef and Lord Roccor
  rank 2 and most dungeon bosses rank 1. Exact DungeonEncounter name matching alone was rejected
  too: the Era client spells Kirtonos the Herald "Kirtonos" and Ras Frostwhisper "Ras
  Frostwhisperer".
- Boss-side review (self-audit F4): new `classify_why` names the rule behind each kind, and the
  builder prints every boss made by a weak rule (rank 3, an unspawned elite, an unmatched Imenso
  name). Read for every flavour: the Ring of Law challengers, Theldren, the Maraudon Khans, Gyth,
  Darkreaver, Mor Grayhoof, the Edge of Madness, Karazhan and world bosses are real bosses. Cata
  and Mists' world DB (SkyFire) has no spawn rows for eleven classic dungeon rares and two adds,
  so the unspawned-elite rule called them bosses where Vanilla, TBC and Wrath call them rare or
  trash; `CURATED_KINDS` now holds them (Deathsworn Captain, Earthcaller Halmgar, Dark Iron
  Ambassador, Fallen Champion, Ironspine, Azshir, Panzor, Ghok Bashguud, Dustwraith, Zerillis,
  Skul rare; The Nameless Prophet, Blood Steward of Kirtonos trash), plus Burning Felguard rare
  (AtlasLoot tags it `specialType = "rare"`; it was a boss everywhere), and on Forever Deviate
  Moccasin trash and Spiteflayer rare. Plaguemaw the Rotting stays a boss: AtlasLoot gives it no
  rare tag. `encounter_kinds_check` pins `classify_why`'s rule names and four curated keys in
  every non-Retail flavour (red-checked by removing Deathsworn Captain and rebuilding Cata).
- AtlasLoot's own `specialType` tag now decides a key's kind after the strong boss rules and before
  rank 3 / unspawned elite / npc flags: `rare` -> rare, `scourgeInvasion` -> boss, `vendor` -> npc
  (`quest`, `elite` and `summon` fall through: they tag summoned bosses, The Nameless Prophet and
  Cookie, which the other rules already settle). `atlas_tags` reuses `build-sources.py`'s own
  AtlasLoot parse (46 tags on Vanilla, 53 on TBC through Mists; Forever reads Vanilla's; Retail
  none). It replaced 17 `CURATED_KINDS` rows (eleven classic rares, six Scourge Invasion bosses);
  every flavour rebuilt with the same kinds as before, except Karazhan's Servants' Quarters spawns
  Hyakiss the Lurker, Shadikith the Glider and Rokad the Ravager, boss -> rare on TBC through
  Mists (random rare spawns that do not lock the raid; they were bosses only by the
  unspawned-elite rule). The earlier note that AtlasLoot carries no kind tag was wrong.
- Counts: Vanilla 267 boss / 26 rare / 9 trash / 3 object / 1 npc of 306; TBC 383/31/9/3/2 of
  428; Wrath 463/31/9/3/2 of 508; Cata 553/31/8/3/2 of 597; Mists 463/31/8/3/2 of 507; Retail all
  1,138 journal bosses; Forever 332/121/68/12/2 with 47 of its 582 keys unknown (Forever-only
  creatures with no server data). Forever's wowsims lists carry many outdoor rares, which is why
  its rare count is high.
- `Tests/encounter_kinds_check.py` (declared) pins `source_calls`, every `classify` rule and
  CURATED_KINDS precedence, and the shipped kinds for Dibs' sample ids; red-checked by disabling
  the gameobject-name rule. `Tests/libitemdb_spec.lua` covers the loader, accessor and field.

### WoW Forever: The Barrow Deeps and Hyjal Summit listed as raids

- Neither raid has a Map row in the Forever client's DB2, at the pinned build 1.60.1.71037 or at
  the live 1.60.1.71309. `build-sources-att.py` lists them from the client's own raid achievements
  (`ACHIEVEMENT_RAIDS`, now keyed by Achievement id: 62035 Conqueror of the Deeps, 62034 Conqueror
  of the Wilds): `Achievement.Criteria_tree` -> its `CriteriaTree` children in `OrderIndex` order
  -> `Criteria`. A kill criterion (type 0) names the npc; an encounter criterion (type 165) names a
  DungeonEncounter id the pinned client lacks, keyed by the npc AllTheThings gives that `e()`
  (`npcID`, else its first `crs`, read from the encounter header so an encounter whose loot is all
  unobtainable still keys). Slug keys `BarrowDeeps` and `HyjalSummit`, boss names from
  CriteriaTree, kind `"raid"`.
- The Barrow Deeps has its 8 bosses in the same order as before; Hyjal Summit grows from 7 to all
  13 (Council of Thorns keyed by 250084). AllTheThings 5.5.3 moved Hyjal Summit to `inst(2981)`
  with real encounters and gave five Barrow Deeps bosses `n()` loot groups, which broke the old
  achievement-only parser; drops under those npcs now ship: 5 Barrow Deeps and 8 Hyjal Summit
  items (the rest are not in Forever's pinned core). `Tests/forever_release_check.py` pins
  `achievement_bosses`, `att_encounter_npcs`, `att_npc_drops` and `raid_lists` (red-checked by
  dropping the OrderIndex sort).

### itemdb-schema: filter values with spaces

- `tools/wago-schema.py` split its one `tables` argument on every space, so
  `DungeonEncounter:Name_lang=Kam Deepfury` was fetched as tables `DungeonEncounter:...=Kam` and
  `Deepfury` (HTTP 400). New `split_specs` splits on commas, and on spaces only inside a plain
  table list. New `Tests/wago_schema_check.py` (declared).

### One switch for the Forever-only builder rules (self-audit F3-F5, no data change)

- `itemdb_common.CLIENT_CONTENT_VERSIONS` replaces three per-builder sets that each said
  `{"Forever"}` (`build-classes` `ATT_CLASS_VERSIONS`, `build-rep-loot` `CLIENT_FACTION_VERSIONS`,
  `build-item-sources` `SHIPPED_NAME_VERSIONS`), and `itemdb_common.ATT_NOT_REAL` the two copies of
  the ATT files that are not real content. `build-availability` uses `itemdb_common.lua_key`
  instead of its own copy. `build-factions` `QUEST_SIDE_VERSIONS` and `ATT_BASE` stay maps: each
  maps the version to a value (its world DB, its base ATT tree), not just a yes. `ATT_BASE` moved
  from `build-hidden` to `itemdb_common` when the place builders started reading it too. Rebuilding Forever's classes, rep-loot, item-sources, availability and factions afterwards
  gave the same counts.

### AllTheThings pins moved to 5.5.3 for Forever and Vanilla (data only)

- AllTheThings auto-updated to 5.5.3. `FROZEN_ATT_RELEASE` moves for Forever (5.5.2 -> 5.5.3) and
  Vanilla (5.4.14 -> 5.5.3), and each version's ATT readers were rebuilt together: Forever
  `hidden`, `item-sources`, `item-places`, `learned-places`, `sources-att`, `classes`, then
  `instance-levels`, `rep-loot`, `availability`, `factions`; Vanilla `hidden`, `item-sources`,
  `item-places`, `factions`, then `split-seasonal`. Forever `Hidden.lua` 2,018 -> 2,019; Vanilla
  `Hidden.lua` 2,110 -> 2,137 rows before the seasonal split.

### WoW Forever: where-to-get for content not released yet, from AllTheThings' classic tree

- The 5.5.3 pin move deleted the Rhok'delar hunter chain's places: AllTheThings 5.5.3's
  `db/Camelot` no longer mentions Vartrus, Stoma and Hastat the Ancient (14524-14526), quests
  7634-7636 or their rewards, so Forever `ItemPlaces.lua` lost the quest-giver rows of 18707,
  18714, 18715 and 18724 and every PlaceNames file lost the three names. The content is coming to
  Forever; it starts from Molten Core's Ancient Petrified Leaf 18703, and MC is not out (the
  operator, 2026-12-10). ATT's Forever tree leaves out what is not released yet.
- `build-item-places.py` and `build-item-sources.py` on Forever now read the same install's
  `db/Vanilla` (`itemdb_common.ATT_BASE`, new `att_base_places`, filtered by Forever's own client
  patch) after `db/Camelot`, for items nothing else placed. Forever ItemPlaces: 9,465 -> 10,083
  items; 566 gained a creature row from the classic tree (the hunter chain, Molten Core and
  Blackwing Lair boss rows, the Zandalar and Cenarion quest givers, the Ahn'Qiraj gate NPCs, the
  Scourge Invasion vendors at Light's Hope, the old officer-rank vendor). ItemLocationsWorld gained
  rows for 71 items.
- `build-availability.py` gates a quest reward on a raid-only item any quest up its `PrevQuestId`
  chain requires (`prereq_gates`), taking each item's quests from the world DB's rewards and from
  the shipped ItemPlaces quest rows (the bows 18713/18715 have no world-DB reward row). Where an
  item has several gate raids, one not out yet wins (`merge_gates`), so 18724, the reward of
  quest 7635 (which also needs Onyxia's 18705), waits on Molten Core rather than Onyxia. 25 items gated this way; all four chain
  rewards wait on Molten Core. A gate still covers raids only: event content such as the Scourge
  Invasion answers as released. `Tests/forever_release_check.py` pins the four new functions and
  the shipped chain gates (red-checked by letting a released raid win).
- The classic-tree fallback above was too wide (self-audit 9679ca3b F1, Peer Review agreed): the
  operator's answer covered the hunter chain, and ATT's Forever tree leaving out non-raid content
  (the Scourge Invasion vendors, the Ahn'Qiraj gate NPCs) is evidence it is not live, while the
  release gates cover raids only, so that content read as available now. Both builders now take a
  classic-tree place only for an item `build-availability.raid_tied_items` ties to a raid: a drop
  on a raid's boss list, a quest reward a raid gates directly or up its `PrevQuestId` chain (the
  quests are the world DB's rewards plus those the classic-tree rows name, so 18715, whose only
  quest link is its ATT row, still counts and ItemPlaces is not read back), or a `RAID_FACTIONS`
  reputation reward. `main()` shares its new `shipped_kinds` / `open_world` / `load_tokens`.
  Forever ItemPlaces: 566 -> 335 fallback items (no vendor rows now; 9,853 items in all);
  ItemLocationsWorld: 71 -> 9. Gates: 248 (25 by a prerequisite). The Light's Hope Scourge
  Invasion rewards 22523/22524/22568 have no ItemPlaces row again. Twelve ItemLocationsWorld rows
  that HEAD placed under "Decoded True Believer Clippings" (20518-20544) from ATT 5.5.2's Forever
  tree are gone: 5.5.3's Forever tree drops the container 20469 and its contents, and they are
  not raid-tied (accepted in `Tests/data_pairs_accepted.json`). `Tests/forever_release_check.py`
  pins `rep_rewards`, `att_row_quests`, `raid_tied_items` and the shipped Light's Hope rows
  (red-checked by removing the filter: the three rewards came back). Not verified in game.
- Peer Review 6ad48c47 found two gaps in that filter, both fixed. It tied items to ANY raid, so an
  item of a raid already out (Onyxia, The Barrow Deeps, Hyjal Summit) that ATT's Forever tree
  omits came back and read as available; `raid_tied_items` now counts only raids not in
  `RELEASED_RAIDS` (and only `RAID_FACTIONS` of those). And it read `ItemLocations*.lua` through
  `shipped_places`, a file `build-item-sources.py` itself writes, so the answer depended on which
  build ran last; it now reads raid ties from the Sources files alone. Fallback: 335 -> 308
  ItemPlaces items (9,826 in all), ItemLocationsWorld unchanged at 9. Two filtered builds in a row
  wrote files of identical size and line count (byte hashes not compared).
  `forever_release_check` pins both: Onyxia's 18705 is not tied, and replacing the shipped
  locations changes nothing (red-checked by reading the locations again: it failed).
- Peer Review ad02f0e0: the filter and the gates must agree, or a restored item reads as out.
  New `forever_release_check` assertion: every raid-tied item is an unreleased raid's boss-list
  drop, a release-gated quest reward, or a pending raid faction's reward. It found five that were
  not: the hunter chain's demon heads 18952-18955 (Simone's, Klinfran's, Solenor's, Artorius's)
  and Elementium Bar 17771, tied through quests the classic-tree rows name that `main()` never
  read. `main()` now adds `att_row_quests` of the same `att_base_places` rows to each item's
  quests. Gates 248 -> 266 (43 by a prerequisite; Molten Core 9 -> 21).
- A learned place for an entity the shipped row already names is dropped whole by
  `LoadLearnedPlaces`, so a learned sighting never overrides a shipped drop rate: the shipped
  rate comes from the world DB's loot table, one player's sighting carries none.

### One reader for every LoadSources / LoadSourceNames call (self-audit F2/F3)

- `itemdb_common.sources_instances`, `source_names_table`, `source_items` and
  `source_inst_names` stopped after a file's FIRST call, and Cata's Sources.lua has three: Cata
  read 80 instances and 507 encounter names where it ships 96 and 597. Six parsers of the same
  shape existed (those four, `build-availability.sources_kinds`, `build-encounter-kinds`'s own
  `source_calls` plus a split-on-`LoadSourceNames` workaround, `build-sources-imenso`
  `shipped_sources`, `build-droprates` `encounters_of` and `build-item-sources`
  `journal_boss_items`). New `itemdb_common.source_calls(text, loader)` reads every call in file
  order (a `nil` argument kept as `None`, later calls winning as the library's loaders do) and
  `call_table`; every one of them now uses it.
- No shipped data changed. Forever `availability`, `encounter-kinds`, `sources-wowsims`,
  `sources-imenso`, `sources-att`, `instance-levels` and `factions` rebuilt byte-identical
  (Availability's header hashes its own builder). DropRates rebuilt for Vanilla, TBC, Wrath and
  Mists with identical rows; Vanilla, TBC and Wrath now stamp the current world-DB cache hash.
  Vanilla and TBC InstanceLevels (the other non-Forever callers) rebuilt identical to HEAD at
  their pinned builds. Callers listed by search: `build-factions` and `build-availability` read
  them on Forever only, and no Cata file is built by any of them today.
- `Tests/itemdb_common_check.py` pins two- and three-call Sources text (with the nil-items call),
  two-call SourceNames text and the real Cata counts; `forever_release_check` the multi-call
  `sources_kinds` and `source_items`. Red-checked by stopping the reader after one call.

### data-pairs: a check for places lost inside a row that keeps others

- `data-shrink` compares row counts, so a row that loses one place and keeps another passes it
  (Peer Review 2035ab43). New `Tests/data_pairs_check.py` (declared as `data-pairs`) lists every
  (row, place) pair HEAD has and the working tree lacks, for every changed Data file: ItemPlaces
  tokens reduced to the place (a changed chance is not a loss), entity rows by name, side and map,
  ItemLocations by `{place, kind}`, other files by value. Losses are split into rows now empty and
  rows that still hold a place, with a count per lost token; `--record` accepts the reviewed ones
  at the current HEAD (`Tests/data_pairs_accepted.json`).
- First run, against v1.15.1: 553 pairs, all in Forever `ItemLocationsWorld.lua` and all in rows
  that still hold a place. 294 "World Drop" rows now name a place (the spawnless-boss fallback
  above, which also names a zone for an outdoor rare Forever's wowsims Sources files under it),
  and 248 are the recorded renames (Temple of Ahn'Qiraj, Sunken Temple, Ruins of Lordaeron).
  The other 11 are quest rows (8 "Quest", 2 The Hinterlands, 1 Blackmaw Hold) whose new values
  were not checked one by one. Recorded as accepted.

### Learned places survive a new place from another source

- `build-learned-places.py` skipped every item `ItemPlaces.lua` lists, so a learned drop vanished
  once AllTheThings 5.5.3 gave the same item a vendor: 256036 lost `d254567` when ItemPlaces gained
  `v256629` (Peer Review 2035ab43). `LoadItemPlaces` replaces an item's row, so the learned file
  now writes such an item as the shipped row plus the learned places it lacks (a drop or object
  counts as held whatever its chance), and skips it only when it lacks none. Forever
  `ItemPlacesLearned.lua`: 206 -> 210 items; 256036 is `v256629,d254567`.
  `Tests/learned_places_check.py` pins both cases (red-checked by restoring the whole-item skip).
- That first fix wrote a full copy of the shipped row into the learned file, which loads after
  `ItemPlaces.lua`, so an `item-places` rebuild without a `learned-places` rebuild would have been
  overridden in game by the stale copy (self-audit 9679ca3b F3, Peer Review agreed). New
  `lib:LoadLearnedPlaces(entities, items)` (MINOR 54, data-file loader, not consumer API) APPENDS
  each learned token to the row already loaded, skipping a place the row holds (same kind letter
  and id; a quest token is compared whole, since one giver can reward from several quests), and
  never replaces an entity `ItemPlaces.lua` defined. `build-learned-places.py` now writes only the
  learned tokens (`place_identity` matches the library's rule) through it; 256036 ships as `d254567`.
  Pinned by `Tests/libitemdb_spec.lua` ("appends learned places...") and
  `Tests/learned_places_check.py`.

### Two checks made louder (self-audit 9679ca3b F7, F8)

- `Tests/att_release_check.py` compared every `AllTheThings X (installed db/<tree>)` stamp with the
  FILE's version pin, so Forever's `db/Vanilla` stamps (the `ATT_BASE` fallback in `ItemPlaces.lua`
  and `ItemLocationsWorld.lua`) passed against Forever's pin: moving only the Vanilla pin left them
  green. A `db/Vanilla` stamp now answers to `FROZEN_ATT_RELEASE["Vanilla"]`, and the check asserts
  it found Forever's base stamps. Red-checked by moving the Vanilla pin to 5.5.4: both Forever
  files went red.
- `Tests/data_pairs_check.py` skipped any file `git show HEAD:` could not read. A file HEAD lacks
  now prints "new file, nothing to compare"; any other failure to read a file HEAD has stops the
  check.

### WoW Forever: the new reputation factions in the loot browser

- Dibs thread ced0c0e4: AtlasLoot Classic knows only the classic factions. `build-rep-loot.py`
  now adds, on Forever (`CLIENT_CONTENT_VERSIONS`), every faction AtlasLoot does not list, with
  each reward at the standing the client requires (`ItemSparse.MinFactionID` / `MinReputation`),
  else the standing its vendor requires in AllTheThings (`s()` / `i()` / `r()` `minReputation`).
  Forever `RepLoot.lua`: 451 -> 868 reward items, 15 new factions (Azeroth Commerce Authority,
  Barkskin Burrow, Booty Bay, Darkspear Raiders, Durotar Supply and Logistics, Earthen Ring,
  Everlook, Gadgetzan, Guardians of Hyjal, Kirin Tor, Nightclaw Druids, Powderfuse, Ratchet, The
  Watchers, Theramore Expeditionary Force). Centaur factions, Windshapers, High Order and Cenarion
  Scouts gate no item in either source, so they stay absent.

### Faction side tags: race masks with a negative high half

- `build-factions.py` `race_mask` returned "every race" whenever either 32-bit half of
  `AllowableRace` read negative, so items whose high half is negative were left untagged. Only a
  low half of -1 means every race now, and both halves are masked to 32 bits.
- Quest-only rewards (Dibs thread c6a35280): Rune of the Guard Captain 19120, a Horde quest
  reward, carried no side. On Forever (`QUEST_SIDE_VERSIONS`) an item whose every shipped place is
  a quest takes the side of the quests that reward it (classic world DB
  `quest_template.RequiredRaces`), when every such quest is limited to that one side.
- Forever `Factions.lua`: 467 -> 1,723 restricted items (878 Alliance / 845 Horde): about 300 from
  the race-mask fix (PvP mounts and the like) and 956 quest-only rewards.
- Vanilla `Factions.lua` (race-mask fix only; the quest-side rule is Forever's): 1,205 restricted
  items (602 Alliance / 603 Horde), 519 of them moved to the seasonal overlay by `split-seasonal.py
  Vanilla`, which needed the Vanilla ATT pin moved first. The fix changed no Classic Era row: the
  686 base rows are identical to v1.15.1, and the only new rows are two seasonal-realm items,
  211498 (Alliance) and 211499 (Horde).

### WoW Forever: classic test items AllTheThings' Forever data omits are hidden (data only, no MINOR)

- Dibs thread dc9b381b: Forever's Planner offered Ring of Critical Testing 18968/18970/18971/18982
  and Alex's Ring of Audacity 12947. Every other version hides them through AllTheThings'
  NeverImplemented list; db/Camelot has no entry for them at all, and no JUNK pattern matches
  "Testing" or a developer's name.
- `build-hidden.py` gains `ATT_BASE = {"Forever": "Vanilla"}`. On Forever it also hides the ids
  AllTheThings' db/Vanilla lists as never implemented (and places in no Vanilla content) that
  db/Camelot never mentions, neither in its own NeverImplemented nor in any content; an id Camelot
  does mention keeps Camelot's verdict, and `ATT_SERVED` still applies. Same install, so the
  Forever ATT pin covers it.
- Forever `Hidden.lua`: 1,716 -> 2,018 items (302 from the Vanilla list), all classic
  never-implemented items: the five rings, Cerulean/Vermilion/Onyx jewellery, Thorium Greatsword,
  the Lotteryboxes, Savage Mail and similar. `Tests/att_served_check.py` pins `base_only_ni` and
  the five rings (red-checked by dropping the version's own never-implemented exclusion).

### WoW Forever: class-quest rewards carry their class (data only, no MINOR)

- Dibs thread 8d5ca94f: a hunter's Planner offered Feralheart Tunic 226795. Forever re-issues the
  tier 0.5 class-quest rewards (2267xx) with `ItemSparse.AllowableClass` all-class and in no
  `ItemSet`, so neither `build-classes.py` rule reached them and `ClassUsable` answered true for
  every class.
- `build-classes.py` now reads the installed AllTheThings db/Camelot on Forever
  (`CLIENT_CONTENT_VERSIONS`). An item left unrestricted by the flag and curated-set rules takes the
  union of the classes of the class-restricted quests (`q(...,{c={...}})`) that reward it, only
  when every ATT entry for the item sits inside such a quest. `att_class_masks` walks ATT's call
  nesting rather than reading an item's own `c=`: the first cut did read it, and gave Don
  Rodrigo's Band 21563 and the Ironweave cloth set 22301-22313 a priest/mage/warlock mask, because
  ATT puts `c=` on gear it only recommends.
- Forever `Classes.lua`: 2,989 -> 3,231 items (242 from AllTheThings class quests), among them the
  tier 0.5 quest pieces for all nine classes, the Royal Seals of Eldre'Thalas 18465-18473 and the
  Silithus class rewards 20699-20717. Vanilla and the other flavours are unchanged.
- `classes` is now a Forever ATT reader, so it is rebuilt with the others when
  `FROZEN_ATT_RELEASE["Forever"]` moves. New check `Tests/att_classes_check.py` (declared in
  `.writ-suites.json`), red-checked by taking the class from any enclosing frame (1 of 10 failed).

## [v1.15.1] - 2026-12-08

### WoW Forever: new in-game captures and AllTheThings 5.5.2 (data only, no MINOR)

- The operator ran a fresh in-game scan on Forever (2026-12-08). The TOG Tools item walk in it
  rebuilds `Data/Forever/_core` byte for byte (24,742 items, build 16001), so it carries no new
  item or stat data. The new data is in the `LibItemDB_PriceDB.learned` captures (`Learned.lua`):
  473 learned items (captures digest `33f11b55230c` -> `c5a656979206` before the ATT rebuild).
- AllTheThings auto-updated to 5.5.2 and `build-item-places.py Forever` refused against the 5.5.0a
  pin, as designed. `itemdb_common.FROZEN_ATT_RELEASE["Forever"]` moved 5.5.0a -> 5.5.2, and every
  Forever ATT reader was rebuilt together, in the documented order: `hidden`, `item-sources`,
  `item-places`, `learned-places`, `sources-att`, then `instance-levels`. `Hidden.lua` is unchanged
  apart from its ATT stamp (the same 1,720 items, 33 of them from ATT; 333 `ATT_SERVED` ids still
  served).
- Net result on Forever: items with a where-to-get row 17,957 -> 18,036 (unplaced 5,065 -> 4,986;
  Forever-only unplaced 1,602 -> 1,524), from `itemdb-unplaced-items Forever` before and after.
- New desk tool `itemdb-dry-run` (repo scope): `build-<builder>.py <Version> --dry-run`, the
  read-only per-class report of a walk against what ships. No earlier tool could pass the flag.

### Buffs-tab EP audit: PCT_DAMAGE and PCT_HEALING count as priced

- `Tests/buffs_ep_audit.lua` failed `buffs-ep-vanilla` and `buffs-ep-tbc` on Sayge's Dark Fortune
  of Damage (`PCT_DAMAGE`), reporting that Dibs drops the key. It does not: Dibs prices
  `PCT_DAMAGE` and `PCT_HEALING` as a share of the character's offensive EP
  (`Dibs/Modules/Buffs.lua` `DamagePctOf` / `OffensiveEP`). The audit's `DIBS_PCT` mirrored only
  `Items.PCT_MAP`; it now carries both keys and both audits pass (0 rows with no EP).

## [v1.15.0] - 2026-12-03

### WoW Forever talent trees from the trait tree the game draws (MINOR 52)

- Dibs' contract 3a7959079dbe (operator on a Forever hunter: _"you say i used 22 talents, when
  the game says i've used 37"_). I built Forever's `Talents.lua` from the classic `Talent` /
  `TalentTab` tables, which the 1.60 client still carries but its talent window does not draw:
  that window draws the `C_Traits` tree (`Blizzard_PlayerSpells/Camelot/ClassTalents`). So every
  Forever class's tree had the wrong layout, wrong talents and wrong rank counts.
- `tools/build-talents.py`: new `load_trait_trees` for `TRAIT_VERSIONS` (Forever). Panels come
  from `TraitNodeGroupDisplayInfo` (the rows `C_Traits.GetGroupDisplayInfoByTreeID` returns: group,
  skill line, OrderIndex), a node's panel from `TraitNodeGroupXTraitNode`, the class from the panel
  skill line's `SkillRaceClassInfo`, tab names from `SkillLine`. `tier`/`column` are the node's
  cell on the 600-unit grid (origins shared by all class trees: row 0 at y=2120, panels at
  x=1020 / 5020 / 9080); the three nodes off the grid are left out, as the game does (hunter
  Survival 104982 at x=102800, Marksmanship 105003 at y=39300, priest 105865). Prerequisites from
  `TraitEdge` via the new pure `pick_prereq`: a source in a row above, nearest first, then same
  column; the copy of an edge stored both ways (Bestial Wrath <-> Intimidation) never makes the
  higher talent a prerequisite of the lower. Names from `TraitDefinition.OverrideName_lang`, else
  `SpellName`; all 467 Forever talents now have a name (17 were empty). New per-talent fields on
  Forever only: `nodeID` (the trait node) and `choice=true` on a node with several entries.
  Result: Warrior 17/18/18, Paladin 17/17/17, Hunter 16/16/18 (what the game shows), Rogue
  17/19/18, Priest 18/17/17, Shaman 16/18/16, Mage 18/17/18, Warlock 17/19/16, Druid 16/20/16.
- Forever talent EFFECTS rebuilt on the same keys. A trait talent is one spell at every rank; the
  per-rank amount is a curve named by `TraitDefinitionEffectPoints` (`CurvePoint` at x = rank;
  OperationType 0 Set / 1 Multiply, `Enum.TraitPointsOperationType`). The old file had ranks 2+
  empty on most talents. 39 talents with stat effects (was 41, most of them rank 1 only).
- **Fixed: Forever percent-stat talents all shipped as `PCT_STRENGTH`.** Forever writes aura
  137's stat as a bit mask in `EffectMiscValue_1` and leaves `MiscValue_0` at 0, which
  `add_effect` read as strength. Lightning Reflexes is now agility, Arcane Mind / Divine
  Intellect / Heart of the Wild intellect, Demonic Embrace stamina. The mask is read only when
  set, and Classic Era / TBC never set it: their Talents.lua and TalentEffects.lua rebuild
  byte-identical at their pinned builds.
- Wrath and Cata TalentEffects rebuilt at their pins and changed, which were corrections: I had
  not rebuilt them since adding the aura-290 all-crit branch, so Wrath Combat Expertise lacked its
  crit and Cata Acuity was missing, and Cata Heart of the Wild was strength (the mask, above).
- New `Tests/talent_traits_check.py` (declared in `.writ-suites.json`): grid reading, off-grid
  exclusion, `pick_prereq`, the stat mask, the shipped hunter 16/16/18, `nodeID` on every Forever
  talent, Vanilla/TBC without it. Red-checked by ignoring the stat mask.
- NOT VERIFIED IN A CLIENT: the other eight classes' counts against their game windows (only the
  hunter's was observed), and that `choice` occurs (no Forever class node has two entries at
  1.60.1.71037).

### WoW Forever rescan and AllTheThings 5.4.20 -> 5.5.0a

- The operator re-walked Forever with TOG Tools (2026-12-03). `build-core.py Forever` read 24,742
  items, one more than before: 11603 Vilerend Slicer (a world-drop main-hand). Every item-scoped
  side builder was rerun (hidden, factions, req-levels, vendor-prices, effects, equip-stats, sets,
  use-effects, reagents, rep-loot, consumable-groups, mounts, sources-wowsims, sources-imenso,
  sources-att, item-sources, item-places, learned-places, instance-levels, locales).
- **Forever's AllTheThings pin moved 5.4.20 -> 5.5.0a** (`FROZEN_ATT_RELEASE`): ATT auto-updated
  and `build-hidden` refused on the pin. All ATT readers rebuilt together. What 5.5.0a changed:
  ItemPlaces 9,309 -> 9,349 items (vendor rows 6,334 -> 6,406; a new tailoring vendor, Daniel
  Stitchsong, sells 90+ patterns), ItemLocationsWorld 17,855 items. It REMOVED three groups of
  sources: the old Tier 0.5 class quests from Mokvar, Deliana and Anthion Harmon (21994-22113),
  while adding Anthion Harmon's new quests 84179-84192 for Forever's own pieces (226931-227382);
  the Scourge Invasion rewards from the Light's Hope Argent Dawn NPCs (22523, 22524, 22568, 22636,
  22638, 22656-22690); and Nataka Longhorn's quest source on 3858. Those NPCs leave PlaceNames
  (8-11 names per locale).

## [v1.14.0] - 2026-11-30

### Trainers placed by npc id: `GetNpcPlaces`, `BuildNpcWhereRows`, `OpenNpcWhereWindow` (MINOR 51)

- TOGProfessionMaster's contract 201a2fa5 (operator report on WoW Forever, 2026-11-30): on its
  Missing Recipes tab a trainer-taught recipe (Nightscape Pants 10548) said Sources "Trainer" with
  no [Where] and no [Guide], because the Where API only took an item id and such a recipe has no
  scroll item. `placeEntity` only held creatures some item's drop / vendor / quest place named, so
  the trainers ProfessionDB lists (Brawn 1385 and eleven more for that recipe) were absent.
- `tools/build-item-places.py`: new `trainer_ids(con)` reads every `creature_template` row with
  the trainer bit `0x10` (`NpcFlags` on CMaNGOS, `npcflag` on SkyFire / TrinityCore; not the 0x40
  profession bit, which TrinityCore master leaves off real profession trainers such as "Kobold"
  Kerik and CMaNGOS never sets). Every named trainer with a place ships as an entity row no item
  names, with its PlaceNames translations. Item rows are unchanged on every flavour (0 places moved
  zone against HEAD). Trainers shipped: Vanilla 493, TBC 633, Wrath 801, Cata 1,038, Mists 1,083,
  Retail 616, Forever 493. Pinned in `Tests/item_places_check.py` on both column spellings.
- `LibItemDB-1.0.lua`: the entity decode moved out of `GetItemPlaces` into local
  `placeEntityRow`, shared with the new public `lib:GetNpcPlaces(npcID)`. `Where.lua`: new
  `lib:BuildNpcWhereRows(npcIDs, faction, kind)` (rows in `BuildWhereRows`' shape plus `npcID`,
  so `WhereTrack` takes them unchanged) and `lib:OpenNpcWhereWindow(npcIDs, title, kind)`, which
  paints the same window in an npc mode (`win.npcIDs`); the faction button, a blank search and
  `_PaintWhereWindow` all handle that mode, and `OpenWhereWindow` leaves it. Specs in
  `Tests/where_spec.lua`.
- **Forever's AllTheThings pin moved 5.4.17 -> 5.4.20** (`FROZEN_ATT_RELEASE`): ATT auto-updated,
  and the Forever item-places rebuild refused on the pin. Rebuilt Forever's ATT readers together
  -- hidden, item-sources, item-places, learned-places, sources-att, then instance-levels. What
  5.4.20 changed: 53 more items placed (9,256 -> 9,309 in ItemPlaces.lua), ItemLocationsWorld,
  ItemPlacesLearned and SourcesATT rows moved, Hidden.lua only its stamp. Vanilla's pin (5.4.14)
  was not moved; `split-seasonal.py Vanilla` refuses on it, so the rebuilt
  `Data/Vanilla/_core/ItemPlaces.lua` lacks the "partitioned by" first line. Its item rows are
  HEAD's, already partitioned, and that split moved no ItemPlaces row to `_seasonal/`.

## [v1.13.0] - 2026-11-28

### Price scanner: random-suffix variants, and `GetLastFullScan` (MINOR 50)

- Dibs' contract 0c5ba237, for its "upgrades on the auction house" panel. (1) `fullSee` keyed
  `S.fullSeen` by item id alone, so every suffix of one base item ("Archer's Gloves of the Owl",
  "... of Agility") collapsed into one record at the cheapest listing, and a consumer scoring by
  stats could only score the base item. Each full-scan row now also reads its link
  (`GetAuctionItemLink("list", i)` legacy, `C_AuctionHouse.GetReplicateItemLink(i - 1)` modern,
  both feature-detected; both are in the Blizzard trees, the legacy one called by Blizzard's own
  Browse rows) and a suffixed listing is folded into `rec.variants[key] = { link, lowestBuyout,
  count }`, `link` from that suffix's cheapest listing. New local `variantKey` reads the same two
  spellings as Dibs' `Items.LinkVariant`: a nonzero field 7 (`"s<id>"`) or the bonus-ID list the
  live Era client writes, field 13 the count (`"b<id>.<id>"`). The per-item `lowestBuyout` /
  `count` are unchanged and still cover every listing, so existing readers see what they saw.
  The variants reach `LibItemDB_ScanComplete("full")` and are persisted compactly in the store
  (`ah[id].v = { [key] = { l, p, n } }`) by `_PriceStoreScanned`'s new optional argument; a
  targeted store replaces the record without them. (2) New `lib:GetLastFullScan()` in
  `Price/Sources.lua`: every store record the last full scan (or a later scan) wrote, by
  `GetScanRecord`'s rule, as `{ [itemID] = { lowestBuyout, count, variants? } }`, nil before any
  full scan here -- so a consumer that reopens the AH inside the `getAll` cooldown can still list
  it. Rides MINOR 50 with `clickHint`, unreleased until now. `.luacheckrc` / `.luarc.json` gain
  `GetAuctionItemLink`. `Tests/pricescan_spec.lua` adds 9 cases (both link spellings, cheapest
  link kept, no link API, the modern zero index, the callback payload, `GetLastFullScan` across
  a reset, earlier-scan exclusion, damaged records). Lua suite 1048/1048; `Price/*.lua` and
  `Tooltip.lua` 100% line coverage. Not checked in game: that the live Era client's listing
  links carry the bonus-ID spelling Dibs observed.

### Tooltip: the "where to get it" click reminder has its own switch (MINOR 50)

- Asked for on Discord, 2026-11-25: a player wanted the Alt+Click feature without the grey
  "(Alt+Click: where to get it)" on every tooltip, because their tooltips were already long. The
  only ways to remove it were turning the click off (`altClick`) or the whole "ItemDB" heading
  (`header`). New tooltip option `clickHint`, default true, in `Tooltip.lua`'s `OPTION_DEFAULTS`;
  `AddReagentLines` draws the hint only while both `altClick` and `clickHint` are on. The
  `/itemdb` Tooltip tab gains "Remind me of that click on the heading", greyed out while the
  click is off. MINOR 49 -> 50 so a consumer can gate on the new key, as `altClick` (36) and
  `whereClick` (38) did. `Tests/where_spec.lua` and `Tests/pricewindow_spec.lua` cover it. The
  tab gains a sixth row of checkboxes; checked in game 2026-11-28, every control stays inside the
  window.

### Learned places: the client language is recorded for a nameless dungeon drop too

- Found in the v1.12.0 self-audit. `Learned.lua`'s `LearnSource` wrote `loc` only when it wrote
  a `name` or `giverName`. But `inst` and `zone` (`GetInstanceInfo`, `GetRealZoneText`) are
  localized too, and inside a Forever dungeon the creature name is secret, so it is nil. A German
  player's dungeon drop stored `inst = "Burg Schattenfang"` with no `loc`.
  `build-learned-places.merge` reads a missing `loc` as a legacy English entry, so it would have
  shipped the German instance name in the enUS `@<instance>` place. `loc` is now written whenever
  the entry holds any of `name`, `giverName`, `inst` or `zone`. `Tests/where_learned_spec.lua`
  gains a nameless-dungeon-drop case. The no-locale case
  now clears the map and zone stubs, since a plain fishing catch has a zone. Red-checked: with the
  old condition put back, exactly that case failed (1037 passed, 1 failed).

### `GetSources`: a wing's boss row covers its dungeon's location row (all flavours)

- Self-audit b81aa0aa F2, confirmed by Peer Review (reply 8f408cd8). The location data names a
  dungeon ("Dire Maul"), while the boss graph names its wing ("Dire Maul - East", "Lower Blackrock
  Spire"). `GetSources` collapses a location only when its exact name is already shown, so a wing
  drop showed a second, bare dungeon row. This was on Vanilla and TBC all along, since both split
  wings, and on Forever since v1.12.0 (`ItemLocationsWorld.lua` has
  `[18301]={{"Dire Maul","drop"}}`). New local `shownPlaces` marks each shown instance plus its
  parent: the text before " - ", or the name after a leading "Lower " / "Upper ". Both the
  location pass and the reputation pass use it. `Tests/libitemdb_spec.lua` adds 2 cases.
  Red-checked: with the parent mark taken out, exactly the wing case failed (1037 passed, 1
  failed; it got `{"Dire Maul - East", "Dire Maul"}`).
- F3: `build-instance-levels.norm` now drops the WORD "the" before squashing, where it dropped
  the letters "the" after ("Theramore" read "ramore"). Pinned in `instance_levels_check`
  (24/24). All three level files rebuild unchanged: 32, 57 and 41 instances.
- F4: new `itemdb_common.WING_KIND = "dungeon"`, read by `build-sources-wowsims` and
  `build-sources-imenso`, replaces the two literals.
- Lua suite 1038/1038.

## [v1.12.0] - 2026-11-23

### Instance level ranges from the client, and Forever's dungeon wings (MINOR 49)

- Dibs threads 680a3d79 and 9fc72e63. Dibs showed hand-kept level ranges, and on WoW Forever
  Dire Maul read 36-52. The client's Looking For Group data says 54-60 (East) and 56-60 (West,
  North). Forever also listed Scarlet Monastery, Dire Maul and Blackrock Spire as one instance
  each, so a player could not tell which wing an item drops in. The operator: "SM is actually 4
  dungeons with different level ranges, DM is 3 dungeons ... the loot drops from which of the
  instances is important".
- New `DB:GetInstanceLevels(key)` returns `min, max`, or nil when unknown, beside a
  `LoadInstanceLevels` loader. The data is the new `Data/<Version>/_core/InstanceLevels.lua` for
  Vanilla (32 of 33 instances), TBC (57 of 59) and Forever (41 of 72), listed in each TOC. The
  only misses are World Bosses and Forever's outdoor zones and cities.
- New `tools/build-instance-levels.py` reads the client's `GroupFinderActivity`. A numeric key
  goes to its map: the Map whose `AreaTableID` it is, else its `ContinentID`. A slug key goes by
  its name, normalised, against the activity's `FullName_lang`, else a map of that name.
  `NAME_ALIASES` covers The Stockade ("Stormwind Stockades") and Temple of Ahn'Qiraj ("Ahn'Qiraj
  Temple"). Three rules came from the first runs:
  - Only dungeon and raid maps count. An outdoor zone's `ContinentID` is a whole continent, and
    the first Forever build gave every Kalimdor zone "1:63".
  - When a map has a normal activity (`DifficultyID` 1), only normal activities count, so a TBC
    heroic (70:70) is left out. The client's own normal Hellfire Ramparts row reads 59-70, and
    that is what ships.
  - TBC 2.5.6 leaves both level columns unnamed (`Field_11_0_7_57361_015` / `_016`), so they
    are read by position.
  Vanilla and TBC were built at their stamped builds, 1.15.9.69722 and 2.5.6.68941.
- **Forever's wings.** New `itemdb_common.FOREVER_WINGS` maps 796, 2557 and 1583 to Vanilla's own
  slugs, so Dibs' slug-keyed tables work unchanged.
  - `build-sources-wowsims` splits each boss list with `split_wings`, using Vanilla's shipped
    Sources.lua (`vanilla_wing_bosses`). Three bosses Vanilla does not list come from
    `WING_EXTRA`, each with its source: Headless Horseman in Graveyard, Pimgib in East, and
    Shen'dralar Provisioner in West.
  - `build-sources-imenso` files its bosses by its own wing field. It still settles an ambiguous
    name through a wing's zone: without that, "Blackrock Spire" resolved to area 17804.
  - `build-sources-att` counts a split zone as covered, and the readers now take slug keys
    (`sources_instances`, `source_inst_names`, `lua_key`).
  - Forever `Sources.lua` lists 66 instances, up from 60: three combined keys out, nine wings
    in. Every Imenso boss of the three dungeons lands in its wing. `SourcesATT.lua` is
    unchanged.
- `split-seasonal` adds `InstanceLevels` to `SKIP`, and `seasonal_ids_check` lists the builder
  as exempt. `imenso_reference_check` accepts wing slug keys, and requires every wing to be
  present and no split zone key to remain.
- New `Tests/instance_levels_check.py` (23 cases) goes red with the instance-map filter removed.
  `libitemdb_spec` adds 3 `GetInstanceLevels` specs.

### Learned places: the client language, and which captures a file was built from

- Peer Review 8d1e2685 I3. `Learned.lua` stored names in the client's language with no record of
  which language, and `build-learned-places` ships them into enUS data: entity names in
  `ItemPlacesLearned.lua`, and creature names that `build-item-places` adds to `ItemPlaces.lua`. A
  capture made on a German client would have shipped German names to English players.
- `LearnSource` now writes `loc = GetLocale()` (secret-safe, through `plain`) whenever it writes a
  name or a quest giver's name. `build-learned-places.merge` takes `name`, `giverName`, `inst` and
  `zone` (`LOCALIZED_FIELDS`) only from an entry that `english_named` accepts: enUS, enGB, or no
  `loc` at all. Entries with no `loc` were written before the field existed, and today every one of
  them is the operator's, captured on an enUS client. A non-English entry still adds its count, map
  and points.
- New `learned_digest`: a sha256 of the merged learned table. It is stamped as a `source` line in
  `ItemPlacesLearned.lua` and in Forever's `ItemPlaces.lua`, so a rebuild from other captures shows
  a different digest. The SavedVariables are not in the repo. Both files were rebuilt and carry
  `learned sha256:b0714e7bb8fc`; their rows are unchanged.
- README's `GetLearnedStore` row lists `giver`, `giverName` and `loc`. The MINOR is unchanged:
  `loc` is an extra field in a table that is not a public API, and no consumer reads it.
- `Tests/learned_places_check.py` adds 9 cases (30 in all), which go red (4 of 30) with the filter
  removed. `Tests/where_learned_spec.lua` adds 4 for the stored `loc`.

### Tools: the AllTheThings release is pinned per version

- Peer Review 8d1e2685 I2. ATT auto-updates through the CurseForge app (5.4.14 -> 5.4.16 ->
  5.4.17 between 2026-11-21 and 2026-11-23). Every reader took whatever was installed, so a
  rebuild could change which items are hidden or placed with nothing saying why. The readers are
  `build-hidden`, `build-item-sources`, `build-item-places`, `build-sources-att` and
  `split-seasonal`'s era membership.
- New `itemdb_common.FROZEN_ATT_RELEASE`: Forever 5.4.17, every other version 5.4.14, each the
  release its shipped `Hidden.lua` header records. `att_categories_dir`, the one lookup every
  reader uses, now exits unless the installed release matches. `pinned=False` turns the check off
  for a caller that only wants the path. The lookup takes the first install it finds, so every
  version reads `_classic_era_`'s AllTheThings, which is 5.4.17 today (the `_forever_` copy is
  5.4.16). **So a Vanilla, TBC, Wrath, Cata, Mists or Retail rebuild of an ATT reader now
  refuses until that version's pin moves to 5.4.17 and its ATT readers are rebuilt together.**
  That is the intended behaviour, not a fault.
- `att_installed_release` replaces two copies of the `.toc` reader: `build-hidden`'s
  `_att_installed_version` and the inline one in `att_places_text`.
- `ItemPlaces.lua` now stamps the ATT release in its header when it reads ATT (Forever), like
  `Hidden.lua`, `ItemLocationsWorld.lua` and `SourcesATT.lua` already did. Forever item-places
  and learned-places were rebuilt: 9,256 items, 5,589 places and 110 learned items, all unchanged.
- New `Tests/att_release_check.py` (21 cases) checks the refusal on a synthetic install tree and
  that every shipped ATT stamp names its version's pin. It goes red (1 of 20, before ItemPlaces
  was stamped) with the enforcement removed.
- `att_era_ids` takes the same `pinned` switch. `Tests/seasonal_ids_check.py` passes
  `pinned=False`, because it tests the era reader against whatever ATT is installed and builds
  nothing. The first full gate after the pin stopped it at the refusal (Vanilla pinned 5.4.14,
  installed 5.4.17). It is 80/80 again.

### WoW Forever: a Lua error on every loot inside a dungeon

- Reported by the operator from The Stockade on Forever, 2026-11-20 (49 times in one run):
  `Learned.lua:177: attempt to compare a secret string value (execution tainted by 'ItemDB')`.
  Forever, like Retail 12.0, hands addons unit identity as a SECRET inside instances:
  `UnitGUID("target")` came back secret while `GetLootSourceInfo`'s GUID stayed plain, and tainted
  code may not compare a secret. New local `plain(v)` in `Learned.lua` (exposed as
  `lib._LearnPlain` for the spec) turns a secret into nil through the client's `issecretvalue`
  (`FrameScriptDocumentation.lua`, wow-ui-source-forever). A client without that function has no
  secrets, and `pcall` makes a refused test count as secret. Every unit, map and instance value the
  capture reads goes through it, and so do `LearnSource`'s `name` and `giverName`. So a dungeon
  drop is still recorded, with its creature id and instance but no name, and no secret can reach
  SavedVariables. `.luacheckrc` gains `issecretvalue`.
  `Tests/where_learned_spec.lua` adds three cases. A stand-in marker plays the secret, since plain
  Lua cannot raise the compare error. The no-secret-stored case goes red with the `LearnSource`
  guard removed. Checked in game on 2026-11-21: the operator ran another Forever dungeon and got no
  errors.

### WoW Forever: creatures named by players' own loot captures

- AllTheThings files many Forever-only items under creatures no world DB carries, so
  `build-item-places.py`'s `att_creature_rows` skipped them, 505 of them on 2026-11-21: a place
  with no name is no answer. Learned.lua's captures name those creatures. New
  `build-learned-places.learned_creatures` gives `{creature: (name, place)}` from the merged
  SavedVariables (drop and vendor creatures, quest givers, the most-seen entry each).
  `build-item-places.py` (ATT versions only) names every creature the world DB does not name
  (`learned_names`) and places one with no spawn where it was seen (`entity_places`). Real spawns
  always win over a sighting.
- From the operator's play through 2026-11-23 (226 learned items, 115 creatures), 53 creatures
  were newly named. With AllTheThings 5.4.17 (installed overnight; `Hidden.lua`,
  `ItemLocationsWorld.lua`, `ItemPlaces.lua` and `SourcesATT.lua` rebuilt against it), Forever
  `ItemPlaces.lua` goes from 9,170 items to 9,256 (5,544 places to 5,589), and ATT creatures
  skipped fall from 505 to 467. `ItemPlacesLearned.lua` ships 110 items, and learned-places skips
  the 99 that now have an `ItemPlaces.lua` row.
- `tools/att_places.lua` stops the enclosing `e()` id at an `n()`: an NPC inside an encounter is
  its own source, so `build-sources-att.py` no longer names it after the boss. That dropped 31
  encounter rows, all in instances other Sources files cover. The five dungeons' output is
  unchanged. Pinned in `Tests/att_places_check.py` (not red-checked).
  Run order on Forever: `item-places`, then `learned-places`. Both read the installed client's
  SavedVariables, so a rebuild on another machine without them names fewer creatures.
- `Tests/learned_places_check.py` adds 7 cases (21 in all). The spawns-win case goes red with the
  order swapped.

### WoW Forever: instance kinds for City of Dalaran and Old Hillsbrad

- Dibs thread 307256ea. Dibs lists a key as a dungeon only when `GetInstanceKind` says so.
- City of Dalaran (16544) shipped with no kind, because `tools/build-sources-imenso.py` wrote
  instances and expansions but never the 5th `LoadSources` argument. New `instance_kind` takes
  each new instance's kind from the client's `Map.InstanceType` (1 dungeon, 2 raid), the same
  source `build-sources-wowsims.py` uses. It never takes the kind from the upstream's wording, and
  an area on no instance map ships none. `SourcesImenso.lua` now tags 16544 `dungeon`.
- Old Hillsbrad Foothills (2367) shipped as a Forever `dungeon`. Its area IS in Forever's
  AreaTable, so the AreaTable filter let it through. But its ContinentID is map 269, a 1.x
  "Caverns of Time" placeholder, and the playable map 560 is absent from Forever's Map table at
  1.60.1.71037. Its one row, item 21524 under Captain Skarloc, is the same id-collision leak as the
  nine zones already refused. New `NOT_CONTENT_ZONES` and `zone_in_client` in
  `build-sources-wowsims.py` refuse it, and it joins `EXPECTED_LEAK_ZONES`. Forever `Sources.lua`
  goes from 61 instances to 60, and `SourceNames.lua` loses Old Hillsbrad and Captain Skarloc.
  `data_shrink_check` listed that shrink (4 + 2 rows) until the Forever wing split (above) added
  more rows to both files than it removed; it passes now.
- `Tests/imenso_reference_check.py` adds 12 cases (45 in all). Old Hillsbrad's cases go red with
  2367 taken out of `NOT_CONTENT_ZONES`.
- The five Forever dungeons Blizzard lists were absent from `GetInstances`, because neither
  wowsims nor Imenso names them. Their maps are in the client (The Drowned City 2970, Blackmaw
  Hold 2974, Alcaz Prison 2994, The Shaper's Terrace 3001, Krol'dok Stronghold 3039). New
  `tools/build-sources-att.py` writes `SourcesATT.lua` + `SourceNamesATT.lua` (source `"att"`,
  listed in `ItemDB_Camelot.toc` after the Imenso pair) from the installed AllTheThings
  `db/Camelot`. `tools/att_places.lua` gains a 10th output column, the enclosing `e()` id. On
  Camelot a Forever boss's `e()` id is the client's `DungeonEncounter.ID` (e(3315) is Withermaw),
  so each boss is named and ordered from `DungeonEncounter` and keyed by its npc id, the key space
  `Sources.lua` uses. A key already used elsewhere halts the build. The instance key is ATT's
  `zoneTextAreaID`, kept only when that area sits on the encounter's map. The kind comes from
  `Map.InstanceType`, and only instances no other Sources file ships are written. Result: 73 items
  under 24 bosses in the five dungeons, all `dungeon` (16550, 16554, 16620, 16667, 16842). The
  Shaper's Terrace has 2 bosses with loot, because ATT files loot under only 2 of its 13
  encounters.
- `itemdb_common.parse_att_places` accepts the 10-column lines and still returns the same 9-tuple,
  so its callers are unchanged. New `parse_att_encounters` and `att_places_text` (the raw
  extract) sit beside it. `Tests/att_places_check.py` adds the `e()` column and the join on a
  synthetic Camelot tree. It goes red with the area-on-map guard removed. `seasonal_ids_check`
  lists the new builder as EXEMPT (Forever has no `_seasonal`). Rebuild order on Forever:
  `sources-wowsims`, then `sources-imenso`, then `sources-att`.

### WoW Forever: data rebuilt from a fresh item walk at client 1.60.1.71037

- The operator re-walked the installed Forever client (product `wowf`, 1.60.1.71037), so
  `itemdb_common.FROZEN_BUILD["Forever"]` moved from 1.60.1.70888 to 1.60.1.71037. The whole
  stamped `Data/Forever` tree was rebuilt against it through the desk. That was `core`, then
  `hidden`, `factions`, `races`, `classes`, `req-levels`, `vendor-prices`, `reputation`,
  `effects`, `equip-stats`, `sets`, `use-effects`, `reagents`, `rep-loot`, `mounts`, `talents`,
  `aura-buffs`, `consumable-groups`, `item-sources`, `item-places`, `learned-places` and
  `locales`. The walk carries 24,741 items, 3 more than before. `ItemPlacesLearned.lua` now ships
  87 items learned from the operator's play (of 125 recorded).
- `Hidden.lua`'s AllTheThings rows went from 31 to 364, because the installed ATT moved from
  5.4.14 to 5.4.16. Its `db/Camelot` NeverImplemented list now carries the original honour-rank
  rewards: the Marshal's/General's sets (16437-16580), Legionnaire's/Champion's,
  Grand Marshal's/High Warlord's weapons (18825-18877) and the Lieutenant Commander's/Champion's
  sets (23243-23319). No ATT category places those ids anywhere else. That matches Forever's own
  rank system: Rank 14 gives new "Premier" Grand Marshal's/High Warlord's items, and Ranks 12-13
  give upgrade seals (Icy Veins' WoW Forever PvP rank guide; not checked in game).
- **Those rank rewards stay served on Forever**, because nothing first-hand confirms them (Peer
  Review 8d1e2685 I1). Forever's client at 1.60.1.71037 does not settle it either way:
  `CollectableSourceVendorSparse` holds no item id below 25000, so it is silent on these ids. The
  rank vendors 12781, 12793 and 14581 sell only new 27xxxx items there. Forever's enUS names
  carry no new-id copy of the Marshal's/General's items and no "Premier" item. New
  `curated_hidden.ATT_SERVED` (Forever only) lists the seven spans, and `build-hidden.merge_att`
  skips the ATT signal for them. It never un-hides a name-hidden id: `[PH] Everburning Elixir`
  23245 and `QATest Darkmoon Faire Tickets` 23271 stay hidden. The same ATT update hid 12 more
  ids outside the spans. `build-hidden` now prints every ATT-only id with its name, which is how
  they were found. Ten of them are rank items (Grand Marshal's Longsword 12584, the rank tabards
  and insignia 15196-15198, 15200 and 16335, the Sergeant's cloaks 16341-16342, High Warlord's
  Blade 16345, A Treatise on Military Ranks 18664), and they join `ATT_SERVED`. Two are Forever's
  own items and stay hidden: 260704 Polished Bronze Safety Goggles and 281693 Restored Leather
  Hood. `CollectableSourceVendorSparse` does cover Forever's own ids and has no row for either,
  and no source places them. Forever `Hidden.lua` serves 333 ids, the audit's count, and ships
  1,720 rows (1,663 by name, 18 by level, 33 ATT, 6 hand-curated). Its 33 ATT rows are the 31 it
  had at HEAD plus those two. The header counts the served ids. Those vendors' other ids are not
  new rank gear either: 270229 is Treads of the Protector Golem, 270299 is a quest item, and most
  have no Forever `ItemSparse` row at all. New `Tests/att_served_check.py` (8 cases) goes red
  with the `merge_att` skip removed. Delete the Forever entry once a Rank 12-14 vendor shows these
  ids are gone.
- `ItemPlaces.lua` went from 9,177 items to 9,170. The builder does not read `Hidden.lua`, so the
  drift most likely comes from the ATT update; I did not trace each item. `data_shrink_check`
  passes against both the floor and HEAD.
- `EquipStats.lua` gained Bloody Claws of Attack 280068, a fist weapon with an on-equip
  `WEAPON_SKILL_UNARMED=1`. That makes 23 weapon-skill stats on Forever. `forever_scoring_spec`,
  which pins that population exactly, went red as designed. It was re-decided on the same grounds
  as the earlier additions and now also pins both EquipStats rows, Devilsaur Claws 20005 and
  280068, by row.

### WoW Forever: AllTheThings places honour a removed or not-yet-added parent

- Peer Review 633eb31a (A1, A2, F2, F4). `tools/att_places.lua` inherited ATT's unobtainable `u`
  flag down the tree but tested `rwp` only on the entry itself, and never tested `awp`: an item
  under a boss, NPC or header marked removed still got a where-to-get row. `rwp` at or below the
  client patch and `awp` above it are now inherited exactly like `u`, and stderr reports how many
  entries each rule skipped. The client patch is a new second argument, from the new
  `itemdb_common.att_client_patch(version, build)`, which replaces `build-hidden.py`'s
  `_client_patch` so the two ATT cutoffs cannot disagree. On the installed Forever tree (patch
  16001) the new rules skip nothing (u=78 rwp=0 awp=0); they guard later Forever patches.
- Each category root is now walked with its own `seen`: a table ATT lists under two roots is
  reported under each, where the first root in sorted name order used to decide it alone. Inside one
  root, the first path still wins (said in the comment). Rebuilt `ItemLocationsWorld.lua` (ATT rows
  for 4,113 unplaced items) and `ItemPlaces.lua` (2,733 items gained a creature row).
- New `build-item-sources.att_container_names`, the one "a player opens it" rule both ATT readers
  now call. `Tests/att_places_check.py` adds the inheritance, per-root and client-patch cases and one
  shared fixture of three kind rules (vendor header, quest objective, container) run through both
  Retail's `att_source_rows` and Forever's `att_places.lua`, which must end in the same row. The
  inheritance cases go red with the defect put back.
- The fixture found one disagreement, now fixed: Forever's `att_places_rows` named an ATT vendor
  after its zone, where every world-DB vendor row and Retail's ATT pass use the instance or
  "Vendor". It now follows that rule (the vendor's zone stays in `ItemPlaces.lua` with the
  creature). Forever vendor rows from ATT: 1,121 -> 783, same items. Red with the old rule. The check
  also pins that an entry reported under two roots collapses to one row (Peer Review's close).
- Correction to v1.11.0's entry (F3): ATT rows went to items "no other source placed" **in that
  builder**. An item with a crafted row in `ItemLocations.lua` could still gain an ATT row in
  `ItemLocationsWorld.lua`.

### WoW Forever: Imenso boss drops kept for instances Sources.lua also covers

- `tools/build-sources-imenso.py` skipped every instance `Sources.lua` already covered. Once the
  refreshed wowsims/forever covered Hall of Thanes and Ruins of Lordaeron, a rebuild dropped
  `SourcesImenso.lua` from 33 items to 3, leaving 274286 in neither file (found in the 2026-11-20
  self-audit, Peer Review thread 633eb31a; v1.11.0 shipped the older file). It now skips per ITEM:
  a covered instance contributes the items `Sources.lua` does not place. Because `LoadSources`
  REPLACES an instance's boss list and this file loads after `Sources.lua`, a covered instance is
  written with `Sources.lua`'s bosses first, then Imenso's; its name and expansion are left to
  `Sources.lua`. New `shipped_sources` reads both tables. Result: 271 items across 20 instances
  (Imenso's trash, plans and chest rows in the classic dungeons, which `Sources.lua` lacked), and
  274286 is back. Pinned in `Tests/imenso_reference_check.py` (33/33). Also: the Block Rating line
  in `docs/Curseforge_Description.html`'s v1.11.0 notes reworded for players.

Older versions (v0.0.1 to v1.11.0) are in [CHANGELOG_ARCHIVE.md](CHANGELOG_ARCHIVE.md).
