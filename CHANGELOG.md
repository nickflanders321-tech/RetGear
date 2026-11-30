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

## [v1.11.0] - 2026-11-20

### WoW Forever: where to get Forever's own items, learned in game (MINOR 48)

- Reported by the operator: Worgenbane Talisman (273643) opened "No known source". Measured with
  `tools/report-unplaced-reagents.py Forever --all` (new `--all` mode: every served item, not only
  materials; desk tool `itemdb-unplaced-items`, awaiting approval): Forever serves 22,783 items,
  11,144 with no where-to-get row, and **4,585 of those are items Vanilla does not ship** -- every
  one of Forever's own new items. No offline source has them: the classic world DB predates them,
  QuestieDB's `foreverItemDB.lua` stops at id ~25,818, Wowhead's Forever page for 273643 carries no
  source tabs, and Forever's client has no `QuestPackageItem`, `JournalEncounterItem`,
  `CollectableSourceEncounterSparse`, `CollectableSourceQuest` or `CollectableSourceDrop` (wago HTTP
  400 at 1.60.1.70888; the trinket has no `ItemModifiedAppearance` row, so the vendor tables cannot
  reach it either).
- New `Learned.lua` (every TOC, after `Where.lua`): records where the player actually gets an item
  the shipped data has no place for -- the creature or object looted (`GetLootSourceInfo`, falling
  back to a dead target where the client lacks it), the container opened just before the loot
  window (hooked `C_Container.UseContainerItem` / `UseContainerItem`), fishing, a quest's reward and
  choice items (`QUEST_DETAIL` / `QUEST_COMPLETE`) and a vendor's stock (`MERCHANT_SHOW`), with the
  zone and up to three map points. Stored in `LibItemDB_PriceDB.learned`; at most 10 sources per
  item. New API `GetLearnedPlaces`, `LearnSource`, `GetLearnedStore`, `ParseSourceGUID`.
- `Where.lua` `BuildWhereRows` appends those rows (Chance column "seen" / "seen 3x"), skipping a
  source the shipped places already list; the window's help text explains them.
- On `QUEST_DETAIL` the capture also records the quest GIVER (`UnitGUID("npc")`), so a harvested
  quest can ship as a `q<giver>:<quest>` place.
- New `tools/build-learned-places.py <Version>` (desk `itemdb-build`, builder `learned-places`):
  reads `LibItemDB_PriceDB.learned` from every account's `WTF/Account/*/SavedVariables/ItemDB.lua`
  on the version's client (the client names the file after the addon, not the variable), merges
  them, and writes `Data/Forever/_core/ItemPlacesLearned.lua` -- drops, vendors, objects and quest
  givers for core items `ItemPlaces.lua` lacks, reusing that file's creatures. Listed in
  `ItemDB_Camelot.toc` after `ItemPlaces.lua`. Built today from one SavedVariables file with no
  learned rows yet, so it ships empty until play fills it. Pinned by `Tests/learned_places_check.py`.
- `LibItemDB-1.0.lua` `unpackPlace`: a place's spawn count may be empty (`1429::40,60`,
  `@Deadmines:`), read as `count = nil` -- a sighting says where, not how many.
- `Tests/where_learned_spec.lua` (21 examples); `Tests/env_price.lua` loads `Learned.lua`.

### WoW Forever: where to get Forever's own items, from AllTheThings

- The installed AllTheThings carries Forever's own content in its compiled `db/Camelot` tree: Worgenbane
  Talisman 273643 sits under `e(98,{npcID=4278,...})`, Commander Springvale in Shadowfang Keep. New
  `tools/att_places.lua` evaluates that tree with stubbed constructors (as `att_extract.lua` does) and
  prints, per item entry, its nearest boss / NPC / quest giver / object, its map, and the enclosing
  instance's `zoneTextAreaID`. Kinds: an NPC under ATT's VENDORS / COMMON_VENDOR_ITEMS header (or an
  item with a `cost`) sells, any other NPC or encounter drops, a quest's own item is its reward, a
  quest objective's `{"i",id}` provider is got during that quest (a drop when the objective names its
  `crs`, an object row when it names an object), and an item inside another item is its contents.
  Entries under ATT's `u` flag (inherited down the tree) or carrying `rwp` are skipped.
- **Children sit in two places**: an options table's `g` AND its array part (`h(-318,{h(-12,{...})})`).
  The first cut followed `g` only and reached 7,600 of 29,108 entries; the extractor now prints
  `not reached from categories:` on stderr after every run, which is how that was found -- it reads
  `none` today.
- **Instances are named by their area**, not their map: neither Forever's (1.60.1) nor Classic Era's
  UiMap has dungeon maps (Shadowfang Keep's 310 is absent), so every instance drop first read "World
  Drop". ATT's `inst()` carries `zoneTextAreaID`, resolved through `AreaTable`.
- `build-item-sources.py Forever` (`ATT_PLACES_VERSIONS`): last pass, rows only for items no other
  source placed -- the instance's or zone's name with drop / vendor / quest, a container's contents
  named after the container (consumable / misc classes only, Retail's rule), quest objectives as a
  quest row in their zone (Retail's `add_objective_rows` answer), and items ATT files only under its
  PvP category as PvP. 3,951 items gained a row; the run prints what ATT says about the items still
  unplaced (384 entries: starting gear, holiday items, crafts).
- `build-item-places.py Forever`: `att_creature_rows` adds the boss / NPC / quest giver for items the
  world DB gave no creature. 2,634 items gained one (drops carry no chance -- ATT records none); 474
  Forever-only creatures are skipped because the classic world DB does not name or spawn them.
- Result (`itemdb-unplaced-items Forever`): Forever-only items with no where-to-get row **4,238 ->
  1,832**; all served items without one 8,113 -> 5,304. Not checked in game.
- `itemdb_common`: `att_places` / `parse_att_places`, `lua_exe` (one interpreter lookup, now also used
  by `build-hidden.py` and `att_era_ids`, which each had their own), `ATT_DB_FOLDER` and
  `att_categories_dir` mapping Forever -> `db/Camelot` and Retail -> `db/Standard` (moved from
  `build-hidden.py`'s copy) and searching `_forever_` too.
- `Tests/att_places_check.py` (declared in `.writ-suites.json`) runs the extractor on a synthetic
  compiled tree and pins both builders' use of it; red-checked by restoring the `g`-only walk.

### WoW Forever: rebuilt from the operator's 2026-11-20 walk and gap fill

- `build-core.py Forever`: 24,473 -> **24,738** items (served 22,755 -> 23,020). Every item-scoped
  side file was rebuilt on top (hidden, factions, races, classes, req-levels, vendor/sell prices,
  reputation, effects, equip-stats, sets 180 -> 189, use-effects, reagents, rep-loot,
  sources-wowsims, consumable-groups, mounts), then locales, item-sources, item-places and
  learned-places -- the last now ships **45 items** from 77 the play session captured (the other 32
  already had a place). Forever-only items with no where-to-get row: 1,852.
- **The core build first refused**: wowsims/forever merged melee and spell ratings in 2026-11 -- its
  Stat enum is now `StatHitRating` / `StatCritRating` / `StatHasteRating` and the constants
  `HitRatingPerHitPercent` (10), `CritRatingPerCritPercent` (14), `HasteRatingPerHastePercent` (10),
  where `rating_divisors` looked only for the `Physical*` / `Spell*` pairs and correctly failed
  closed. `itemdb_common.RATING_CONST` now lists every spelling per stat (first found wins); the
  direction is still a division (`unit.go`: `stats[HasteRating]/(HasteRatingPerHastePercent*100)`).
  The text parsing moved into `rating_divisors_from_source`, pinned in
  `Tests/itemdb_common_check.py` for both spellings, a no-rating game and the fail-closed refusal.
- The same rename in `build-core-wowsims.py`: `STAT_KEY` knew only the old enum names and dropped any
  other one silently, so a Forever item read there would have lost hit, crit and haste.
  `StatHitRating` / `StatCritRating` now fill both melee and spell keys (a `STAT_KEY` value may be a
  tuple), `StatHasteRating` is melee haste, their divisor comes through
  `itemdb_common.RATING_STAT_ALIAS`, and `StatArmorNoMods` ("adds to Armor", per the proto) is flat
  armor. An enum name `STAT_KEY` does not map is now counted and `main()` refuses to write, naming
  it -- `StatPhysicalDamage` is deliberately left unmapped until an item carries it. No version
  reaches that loop today (every core is walk- or wago-built and the builder refuses before it), so
  nothing shipped wrong. Pinned by `Tests/wowsims_stats_check.py`, red-checked by removing the
  merged names.
- `Tests/data_baseline.json` re-recorded (472 files) to adopt `ItemPlacesLearned.lua`'s first rows;
  no new shrinks.
- `Tests/forever_scoring_spec.lua` went red as designed: the walk added a 22nd weapon-skill stat,
  Cannibal's Cleaver 286641 (two-handed axe, `WEAPON_SKILL_AXE=1`). Re-decided and accepted on the
  spec's stated grounds (one gated function, one declared attack type); the pin now also asserts the
  file count, the exact total and the Cleaver's own row, so a swap at the same count goes red too.

### Every online source refreshable from the desk; the caches refreshed 2026-11-19

- The builders download each upstream once and never again, so every cache was as old as its first
  download. New `tools/fetch-wowsims.py`, `fetch-atlasloot.py`, `fetch-pawn.py`, `fetch-imenso.py`,
  `fetch-cmangos.py` and `fetch-skyfire.py` (desk `itemdb-fetch`, by source) re-download and report
  per file whether the bytes changed, reading every URL from the builder that uses it
  (`itemdb_common.refresh_cached`). New desk tool `itemdb-fetch-update` runs `fetch-questie.py` /
  `fetch-att.py` with `--update`, the only way to move those pins.
- Refreshed today. QuestieDB cd4ac42 -> 4f628e8 (the NPC / object files we read are byte-identical).
  AllTheThings c84276b -> 57d960d (1,816 of 1,864 files changed). WoWSims classic, forever, mop and
  tbc-new changed (cata, wotlk unchanged). Pawn GemsBurningCrusade and ClassicHawsJon changed.
  AtlasLoot and Imenso unchanged. CMaNGOS classic / tbc / wotlk re-downloaded; the classic and TBC
  databases differ from the ones the shipped headers record (classic 0c908c740286 -> fd055b91b70e,
  tbc f76a4e173ce5 -> f888b9102b68). SkyFire sf_db_26 -> sf_db_27 (2026-11-02, 102 world-DB
  updates). TrinityCore is already on its newest release (TDB1210.26091).
- `tools/mysqldump-to-sqlite.py`: SkyFire's sf_db_27 is a SQLyog-style dump (lower-case "insert into" with a
  column list, one row per line), and the converter read only mysqldump's one-line upper-case
  `INSERT INTO`, so sf_db_27 converted with every table empty; `fetch-skyfire.py` refused it (no
  `creature_loot_template` rows). Both styles now read, statements joined once rather than by
  repeated concatenation (that first fix took 26 minutes). Pinned by `Tests/mysqldump_check.py`.

### Data rebuilt from the refreshed sources; three readers fixed for upstream format changes

- **CMaNGOS random-entry spawns were never read.** A CMaNGOS spawn whose creature is picked from a
  list is written `id = 0`, its candidates in `creature_spawn_entry` / `gameobject_spawn_entry`.
  `build-item-places.py` and `build-item-sources.py` read `creature.id` / `gameobject.id` alone, so
  every such spawn was dropped -- 7,808 creature and 3,938 object spawns in the 2026-11 classic
  dump, which moved Teldrassil's Gnarlpine and Bloodfeather camps to that form (90 Forever places
  lost their zone on the first rebuild). New `itemdb_common.world_spawns` reads both and gives an
  id-0 spawn to each candidate; a non-zero id keeps its id. It was a gap before this dump too: the
  rebuild places creatures the shipped files had none for (Murloc Forager, Riverpaw Runt), and
  instance drops that read "World Drop" now name the instance (Scarlet Monastery, Stratholme,
  Zul'Farrak ...). Places: Vanilla 4,725 -> 4,757, TBC 6,510 -> 6,563, Wrath 8,559 -> 8,589,
  Forever 4,716 -> 4,748. Pinned in `Tests/itemdb_common_check.py`.
- **AllTheThings' new `maproot` zone files.** ATT now opens a zone file with
  `maproot(EASTERN_KINGDOMS, WESTFALL, { ... })` instead of `root(ROOTS.Zones, m(...,{ m(...) }))`.
  `att_source_rows` did not know it, so Retail's zone drops fell back to "World Drop" (Okra 732:
  Westfall) and their quests lost the zone. `maproot` now sets the map from its last map argument.
  Pinned in `Tests/att_drops_check.py` (red-checked by disabling the branch).
- **wowsims/tbc-new moved its specs under `ui/specs/`.** `build-bis.py TBC` parsed no gear set and
  refused to write. The path matcher allows the `specs/` segment, and the new class-wide
  `priest/healer` folder fans out to the healer specs (discipline, holy) through `FOLDER_ROLE`
  rather than shipping a `healer` key no weight table has. TBC BiS: 91 -> 103 sets (new holy,
  restoration and priest healer lists). New `Tests/bis_layout_check.py`.
- Rebuilt at each version's pinned build: item places (Vanilla, TBC, Wrath, Cata, Mists, Forever,
  with every PlaceNames.lua), item sources (all seven), drop rates (Vanilla, TBC, Wrath, Mists),
  token rewards (Vanilla, TBC, Wrath, Mists), proc rates + use effects + sets (Vanilla, TBC,
  Forever; use effects also Mists and Cata; sets also Wrath), consumable groups (Vanilla, TBC,
  Wrath, Mists, Forever), BiS (Vanilla, TBC, Mists), stat weights (Vanilla, TBC, Mists, Forever),
  aura buffs (Vanilla, TBC, Mists, Forever), TBC gems, Forever's WoWSims sources, and Hidden for
  Vanilla, TBC and Wrath (AllTheThings 5.4.14). Vanilla re-partitioned by `split-seasonal.py`.
- **World drops in shared loot tables were never placed.** `build-item-sources.py`'s drop pass
  read `creature_loot_template` raw on CMaNGOS / SkyFire, and a reference row's `item` column is
  the reference table's id, not an item. So an item reachable only through
  `reference_loot_template` -- most world-drop greens -- got no drop row, and a reference id that
  equalled some item id gave that item a false one. Found through Ebonhold Boots 8269: its old
  shipped row was "Skinning" (wrong), the new CMaNGOS dropped that row, and it was left with
  nothing although 484 creature rows reach it through references 60187-60197. New
  `creature_drop_pairs` expands references (`loot_items`) for every schema. Items located:
  Vanilla 10,032 -> 13,955, TBC 15,073 -> 21,059, Wrath 23,279 -> 30,441, Cata 32,125 -> 38,070,
  Mists 37,399 -> 43,329, Forever world 9,815 -> 13,381, Retail 121,347 -> 123,913. Pinned in
  `Tests/item_places_check.py` (red-checked by restoring the raw read).
- **AllTheThings' removed-with-patch read the wrong way round.** `tools/att_extract.lua` marked an
  item removed as soon as ANY of its entries carried `rwp`. AllTheThings 5.4.14 lists Major Mana
  Potion 13444 and Major Healing Potion 13446 under Craftables and also under a retired world-event
  quest (`rwp=30003`), so Wrath, Cata, Mists and Retail hid both. An item is now removed only when
  none of its entries is live (no `rwp`, no `u`, not ATT's Unsorted list), at its latest `rwp`.
  Hidden rebuilt for all seven versions. Retail serves 2,524 more (race and class starting gear
  such as 37-59, 2504, 6098: one entry removed, still listed live under Character). New
  `Tests/att_extract_check.py` (red-checked by printing every `rwp`).
- Remaining shrinks, each read: Forever's WoWSims `ItemLocations.lua` 2,121 -> 2,028
  (wowsims/forever dropped 100 Forever crafts; 99 keep their crafted row in
  `ItemLocationsWorld.lua`, and Moonsight Rifle 217314 has no source in either); 2 PlaceNames per
  Mists / Cata locale (the names follow the creatures that have places; Mists places rose 10,216
  -> 10,258); Hidden Wrath 6,320 -> 6,297, Mists 13,459 -> 13,402, Retail 13,927 -> 11,403 (the
  bullet above, plus Communal Shield 186063, next bullet).
- **Cata / Mists scorers skip Block Rating.** AllTheThings 5.4.14 un-hid Communal Shield (186063),
  TBC Classic level-58 boost gear, the only Cata / Mists core item carrying `ITEM_MOD_BLOCK_RATING`,
  and `gear-ep-cata` / `gear-ep-mists` failed on a key no spec prices. Block rating left
  itemization in 4.0.1 (warcraft.wiki.gg/wiki/Block_Rating), so `Scoring/Cata.lua` and
  `Scoring/Mists.lua` add it to `SKIP_KEYS` with the other 4.0.1 removals and drop it from
  `WEIGHT_STATS`, where it was a weight that could never apply. Not hidden: the item is
  obtainable through the boost.
- `Tests/seasonal_ids_check.py`: `build-learned-places.py` joins the EXEMPT builders (it ships
  only Forever, which has no `_seasonal/`), and its "writes nothing in a split version" reason is
  checked against the files on disk like the other Forever-only builders.

### Placeholder items hidden: the transmog "Hidden" slots, "Transmog UI" items and Forever's [TMP] items

- The `--all` unplaced report listed them as served Forever items, and they appeared in search:
  "Hidden Helm" (134110) through "Hidden Pants" (216696), Forever's "Hidden Belt (DNT)" set
  (223173-223183), "Transmog UI Chest Item" (135522) and its siblings, and "[TMP] Satyrbane" and
  the other [TMP] items (236755-236760). `tools/build-hidden.py` gains three `JUNK` patterns: the
  EXACT slot names (so "Hidden Stash", "Hidden Treasure", "Hidden Bundle" and "Hidden Pass Barbs"
  stay served), a "Transmog UI " prefix and `^\[TMP\]`. `Tests/hidden_patterns_check.py` pins both sides.
- `Hidden.lua` rebuilt for Cata, Forever, Mists and Retail at their pinned builds. Forever 1,690 ->
  1,718 items. Cata, Mists and Retail moved more rows than the placeholders: the installed
  AllTheThings is now 5.4.14 (the headers read 5.4.3 before), and its never-implemented and removed
  lists changed with it -- Cata 10,070 -> 10,289 items.

## [v1.10.0] - 2026-11-15

### WoW Forever and Season of Discovery: where to get crafting materials

- Pristine Leather, Pristine Hide and Pristine Scale (249427-249429) had no where-to-get row on
  Forever: they are Forever-only server loot, and no world DB we read carries them (classicmangos
  and TrinityCore `skinning_loot_template` both return no row; wowsims, AllTheThings, QuestieDB
  and AtlasLoot have nothing either). `tools/build-sources-wowsims.py` gains `CURATED_PLACES`, a
  per-version table of places with the evidence for each entry, merged into `ItemLocations.lua`.
  Forever now lists all three as Skinning (gathered) and as sold in Riverglades: skinning from the
  operator's own in-game loot and warcraft.wiki.gg, the vendor from Wowhead's Forever item pages.
- The creatures, from the web: `tools/build-item-places.py` gains `CURATED_SKINNED`, so
  `Data/Forever/_core/ItemPlaces.lua` lists the beasts that yield them as drop rows with no chance
  and the Skinning condition (`d<creature>::s393`, map points from the classic world's spawns).
  Pristine Leather: the eight creatures with counts in mmonster.co's beta loot tally (Sunscale
  Scytheclaw, Great Goretusk, Rabid Dire Wolf, Zhevra Runner, Greater Plainstrider, Oasis Snapjaw,
  Sunscale Screecher, Fleeting Plainstrider). Pristine Hide: Aku'mai Snapjaw, Kraul Bat and Scarlet
  Tracking Hound (Maddened Rotclaw is not in the classic world DB, and Kraul Bat has no spawn
  there, so it shows no zone). Pristine Scale: no source names a creature yet. One-player sightings
  from the guide sites are left out.
- `Where.lua` `chanceText`: a drop with no chance but a condition now reads as the condition alone,
  "(Skinning)"; it read blank, which hid the only fact the row has. Pinned in `Tests/where_spec.lua`.
- Forever had no gathered, vendor, quest or reputation places at all: its only locations file was
  `build-sources-wowsims.py`'s crafted / object-drop rows, so 79 classic crafting materials (Light
  and Medium Hide, every enchanting dust, essence and shard, the raw fish, whelp scales, Devilsaur
  Leather) had no where-to-get row. `build-item-sources.py` now runs Forever against the classic
  world DB (`DB_FILE`) and writes `Data/Forever/_core/ItemLocationsWorld.lua` (`LOC_FILE`; 8,649
  items), listed in `ItemDB_Camelot.toc` after `ItemLocations.lua`. 60 of the 79 gained a row; the
  other 19 have none in the classic world DB either (Morrowgrain, Golden Pearl, the Season of
  Discovery Gnomeregan parts).
- `lib:LoadItemLocations` merges an item's rows across files, skipping a `{location, kind}` pair
  already held. Its comment said "Merges" while the code replaced the item's whole list, which
  with two files kept only the last one loaded. Pinned in `Tests/libitemdb_spec.lua`.
- New `tools/report-unplaced-reagents.py` (desk tool `itemdb-unplaced-reagents`, read-only): every
  crafting material a version ships with no where-to-get row, NEW-marked against another version
  (Forever against Vanilla by default), reading `_core` and the `_seasonal` overlay.
- Forever's crafted rows also come from the client's own `SpellEffect` (`CLIENT_CRAFT_VERSIONS`):
  the classic world DB's `spell_template` has none of the spells Forever added, so its new bars,
  dyes, Sulfuric Acid, Sandpaper and SAF-T / EZ-Thro parts read as having no source. Crafted rows
  1,656 -> 2,836.
- Forever's new gathered / vendor / looted materials, researched on the web and curated with the
  evidence for each entry in the builder: `CURATED_PLACES` (`build-sources-wowsims.py`) gains the
  Riverglades Black Market vendor rows Wowhead states (Fel Crystal, Torbernite, Pyrite, Bauxite,
  Pitchblende, Death Lotus, Stranglevine, Frilled Lichen, Rosecap), the gathering profession of
  each scarce ore / herb (Mining / Herbalism, from warcraft.wiki.gg and wow-professions.com --
  which nodes is left out, the guides disagree), Heavy Thorium Ore (Mining), Whimsyfin (Fishing),
  Malleable Essence of Nature (Enchanting, disenchant -- its own item text) and a generic Vendor
  for Simple Flour and Thick Logs. `build-item-places.py`'s `CURATED_SKINNED` became
  `CURATED_DROPS` (creature, chance or none, condition) and gains Golem Isospring from Harvest
  Golem, Harvest Watcher and Rusty Harvest Golem at bindonforever.com's live-client kill counts
  (7/16, 7/23, 3/7). Forever's materials with no row: 126 before this work, 29 after. The 14 of
  those Forever added (Demonsage, Marefoil, Fel Hide, Fel Leather, Hyjal Berries, Cleansed
  Felbloom, Swollen Venom Sac, the lich / golem / anarchy parts, Seasonal Fish Steaks) are
  documented by no source we could reach; Swollen Venom Sac's only drop rows are QuestieDB's,
  unchecked on Forever, and are left out.
- Vanilla: 34 crafting materials had no where-to-get row, 30 of them Season of Discovery items the
  classic world DB has never heard of. `CLIENT_CRAFT_VERSIONS` now holds Vanilla too, so the Era
  client's own `SpellEffect` gives SoD's crafted materials their profession (Faintly Glowing
  Leather, Insulating Gniodine, Polished Truesilver Gears, Bolt of Qiraji Silk, the obsidian
  materials, Tinkerbox). New `CURATED_EXTRA` in `build-item-sources.py` adds, never overrides,
  researched places for the rest -- the Gnomeregan salvage box, the Sunken Temple and Silithus
  drops, the skinned silithid chitin, Hive Thistle, New Avalon's Holy Salts and Exquisite Spices,
  Morrowgrain and Golden Pearl (also on Forever) -- each noted with its AllTheThings /
  warcraft.wiki.gg evidence. Rebuilt at the pinned 1.15.9.69722 and re-split: the seasonal
  overlay's `ItemLocations.lua` went from 676 to 1,220 items. Vanilla's materials with no row:
  34 -> 2 (Rugged Trapper's Boots, starting gear; the deprecated `[PH] Silithus PvP Dust`).
  Forever keeps nine SoD ids its client lists as reagents without a row: whether SoD's content
  (the salvage quest, New Avalon) exists on Forever is not verified, so its answer is not copied.
- `Tests/data_baseline.json` re-recorded: v1.9.0 shipped four Forever shrinks (Sets 261 -> 180,
  Reagent 63 -> 46, ConsumableGroups 159 -> 154, Reagents 592 -> 587, from rebuilding Forever on
  the released game) without moving the floor, so every later `data_shrink_check` run failed on
  them. 28 files built since the last record are adopted too.

## [v1.9.0] - 2026-11-12

### WoW Forever: where-to-get places (`GetItemPlaces`, `BuildWhereRows`)

- `tools/build-item-places.py` maps Forever to the CMaNGOS classic world DB
  (`classicmangos.sqlite`). No server project publishes a Forever world, and Forever's open world
  is Classic's. Rows are filtered to Forever's own `_core` and placed with the Forever pin's
  (1.60.1.70888 after the rebuild below) `UiMap` / `UiMapAssignment`, with QuestieDB's Forever spawns as the zone hint.
  Asked for by TOGProfessionMaster (inbox 105983f2): Missing Recipes showed Forever recipes as
  vendor-sold but never said where.
- Forever's own client vendor positions from wago (`CollectableSourceVendorSparse` at
  1.60.1.69913, 3,557 rows) are merged on top, the way Retail's are: `CLIENT_VENDOR_VERSIONS` now
  holds Forever, and `client_creature_spawns` no longer drops the vendor table when the build has
  no `CollectableSourceQuestSparse` (Forever's does not: wago HTTP 400). 318 items gained a vendor.
  That table is keyed by item appearance, so it covers gear, not recipes, and a vendor with no
  name in the world DB is skipped (Forever's client `Creature` table has 178 rows, pets only).
- New `Data/Forever/_core/ItemPlaces.lua` (6,443 items, 4,716 places: drop 10,971, vendor 6,226,
  object 4,242, as rebuilt at 1.60.1.70888) and eight `Data/Forever/<locale>/PlaceNames.lua`, all listed in
  `ItemDB_Camelot.toc`. Recipe: Free Action Potion (5642) lists Kor'geld (Orgrimmar 56.1, 34.1)
  and Ulthir (Darnassus 55.8, 24.5); Recipe: Holy Protection Potion (6053) lists Xandar Goodbeard
  (Loch Modan 82.5, 63.4).
- Known limits: a vendor or drop Forever itself changed ships as the Classic answer, and Forever's
  three new dungeons have no places (their items keep their `GetSources` rows). Not checked in a
  Forever client.

### WoW Forever: rebuilt from the operator's walk of the release client

- `Data/Forever` regenerated against the release client. The operator walked `_forever_`
  (product `wowf`, 1.60.1.70888) with Ultimate Tools: 24,473 items, `complete = true`, against
  23,596 before. `FROZEN_BUILD["Forever"]` moved 1.60.1.69913 -> 1.60.1.70888 in the same change,
  and every Forever builder was rerun at it.
- New decode, `itemdb_common.ARMOR_AURA_ALIAS`: the release client moved armour effects from
  EffectAura 22 (misc 1) to a new EffectAura 674 with the same misc and points (0 rows of 674 at
  1.60.1.69913 and at Retail 12.1.0.69933, 287 at 70888). `wago_csv("SpellEffect")` reads that
  row as aura 22 and keeps the client's value in `EffectAuraRaw`. Genesis Raiment's 3-piece
  armour and Devotion Aura's ranks came back (AuraBuffs Devotion Aura 2 -> 7 ranks; Effects 378 ->
  390). Pinned in `Tests/itemdb_common_check.py`.
- `build-aura-buffs.py` Classic path accepts Effect 65 (APPLY_AREA_AURA_RAID): the release client
  moved Strength of Earth, Grace of Air and Trueshot Aura from Effect 35 to 65. Forever AuraBuffs
  100 -> 110 ranks; Vanilla and TBC rebuilt identical to HEAD.
- `build-core.py` `FOREVER_KEYS` maps the walk's `ITEM_MOD_AXES_SHORT`, `_MACES_SHORT` and
  `_BOWS_SHORT` onto `WEAPON_SKILL_AXE` / `_MACE` / `_BOW` (gear-ep-forever listed them unpriced);
  pinned in `Tests/forever_vocab_check.py`.
- Rows that left, each traced: Sets.lua 261 -> 180 (season-range sets 1618-1963 whose pieces,
  e.g. 220803 and 231535, are not in the release client; Black Dragon Mail lost 16984 in wago's own
  ItemSet row); Reagent.lua 63 -> 46 (the client moved 17 items to Trade Goods; still named and
  still in Reagents.lua); ConsumableGroups 159 -> 154 (fish foods 4593, 4594, 5476, 6316, 8957,
  13930 now trigger a different aura); Reagents.lua 592 -> 587 (season-range ids 238737-238788
  gone, 4321 no longer a profession-165 reagent in the 70888 recipe data -- not checked spell by
  spell). TalentEffects.lua no longer shrinks: `build-talents.py` now reads aura 290 (all crit) as
  CRIT_PCT + SPELL_CRIT_PCT, because the release client moved Conviction 20117 from aura 52 onto
  it (Vanilla and TBC rebuilt identical); Holy Power 5923 (now aura 50, 0 points) and Dual Wield
  Specialization's +10% hit (aura 54 removed) are Forever's own talent changes.
- `build-locales.py` carries a shipped translation forward where the new build gives only the
  English name for an item it still ships. wago's Forever 1.60.1.70888 itIT export is the English
  text byte for byte (5,354,490 bytes, the same as enUS), so the rebuild had either written English
  over every Italian name or been refused. Forever itIT keeps its 11,968 Italian names (11,967
  carried) and enGB its 120; the file header names the carried count. Known limit: an item renamed
  in English keeps its older translation.

### Tools: WoW Forever's release install

- `itemdb_common`: Forever's release install (`.build.info` product `wowf`, build 1.60.1.70888, in
  `_forever_`) is mapped to Forever beside the beta `wow_classic_beta`. `client_for_version`
  takes the newest build when two clients share a version, compared as numbers (new
  `build_key`); before, the first `.build.info` row won, which is the older beta. Pinned in
  `Tests/itemdb_common_check.py` (red-checked against the first-match rule).
- New `itemdb-schema-pinned` desk tool reads a DB2 table's columns at any build. At 1.60.1.70888
  the client tables have the same shape as at 1.60.1.69913 (3,568 vendor rows, 11 more; still no
  `CollectableSourceQuestSparse`; `Creature` 189 rows, pets). The pin was first left at 69913 on
  that evidence, then moved to 70888 with the walk-built rebuild above.

### Dev sync and docs

- `wow-version-replication.ps1` replicates into the new `_forever_` install (TOGTools inbox
  fd8f9c44) and keeps a destination when its version folder exists, not its `Interface\AddOns`,
  so a fresh install is no longer skipped silently.
- CurseForge page: the v1.8.0 notes name the addon by its current title, Ultimate Profession
  Master (Peer Review 3b632358).

## [v1.8.0] - 2026-10-26

### `GetScanRecord`: what the last full scan saw, after the AH closes (MINOR 47)

- New `lib:GetScanRecord(itemID)` -> `copper, count, ageSeconds` for an item the most recent full
  scan for this realm + faction saw listed (or a scan stored after it), else `nil`. Asked for by
  TOGProfessionMaster (inbox a583dabb): its Missing Recipes `[AH]` button read `GetScanListings`,
  which answers only while the Auction House is open, so a player who scanned and closed the AH
  saw nothing for a pattern with five listings.
- `Price/Scanner.lua` `fullStore` now stores every item under the scan's own timestamp through the
  new private `lib:_PriceStoreScanned(itemID, copper, count, at)`, and `_PriceRecordScan(count, at)`
  stamps the scan with the same value. Before, `StoreScannedPrice` stamped each item with `now()`
  while the scan was stamped afterwards, so "seen by the last scan" needed a time window; TOGPM's
  stand-in used 60 seconds of slack. Now it is an equality, pinned by a spec whose clock moves a
  second on every read. `StoreScannedPrice` keeps its signature and its `now()` stamp.
- Records stored before this change are not re-stamped: until the next full scan, an item stored
  in a slow store loop can read as older than the scan and answer `nil`.

### `GetRequiredReputation`: the faction and standing an item needs (MINOR 47)

- New `lib:GetRequiredReputation(itemID)` -> `factionID, minStanding` (client 1-8 index), else
  `nil`; `lib:LoadReputation` loads it. Asked for by TOGProfessionMaster (inbox e1313d35) for a
  "can I buy this" vendor filter on Missing Recipes.
- New `tools/build-reputation.py` reads wago `ItemSparse.MinFactionID` / `MinReputation`. DB2's
  standing is 0 Hated .. 7 Exalted and the client's is 1-8 (`MAX_REPUTATION_REACTION = 8` in
  Classic Era's `ReputationFrame.lua`), so it ships `MinReputation + 1`, checked against Cenarion
  Circle's Spitfire Bracers / Gauntlets / Breastplate (4 / 5 / 6) and Dreamscale Breastplate (7).
  It refuses a standing outside 0-7 and refuses to write when the columns are missing.
- `Data/<Version>/_core/Reputation.lua` for Vanilla (418 items, 158 of them moved to the seasonal
  overlay by `split-seasonal.py`), TBC (707), Wrath (938), Cata (1,146), Mists (1,581) and Forever
  (468), each at the build its sibling files carry, listed in every flavour's TOC after
  `Factions.lua`. Not Retail: renown and friendship factions do not use the 1-8 scale.

Older versions (v0.0.1 to v1.7.0) are in [CHANGELOG_ARCHIVE.md](CHANGELOG_ARCHIVE.md).
