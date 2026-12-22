# Gear guide generator

Builds `Classes/<Class>Gear.lua` for every class: leveling upgrades for every slot it uses
(two-hander or one-handers, off-hand, ranged or wand, head to feet, rings, trinkets), levels
5-60, that a Horde character of that class can actually get in WoW Forever:

- **Quest rewards** from quests open to that class (Horde quest givers), not raid quests.
- **Dungeon boss drops** from 5-player dungeons (no raids, no Stockade).
- **Horde vendors** (no PvP quartermasters), reputation quartermasters (neutral ones like the Timbermaw too) and a few named rare mobs.
- **Bind on Equip drops**, green or better and not random-enchant: listed as an Auction House source (a world drop, or named after the few mobs that drop it).

In game, GearSources.lua adds what the generator can't know: gear in your bags and bank, every piece of gear the
last full Auction House scan saw (random enchants included, with prices), and what your own and your other
characters' recipes make.

Each class's stat weights, weapon model (`2H`, `DW` dual wield, `ranged`, `caster`, `feral`),
weapon skills and armor types come from `Classes/<Class>.lua`, the same table the add-on scores
items with in game, so the list and the tooltips agree. Stats and equip effects (Attack Power,
spell damage by school, crit, hit, mp5) come from the cMaNGOS classic database; whether an item
exists in Forever and where it comes from comes from QuestieDB's merged Forever data. Per slot
the generator keeps the upgrade path (anything 5% better than everything at or below its
level), plus the best quest reward and the best dungeon drop in each 5-level window. Armor and
jewelry that only carry Stamina for that class are skipped.

```sh
git clone --depth 1 https://github.com/cmangos/classic-db.git /tmp/cdb
zcat /tmp/cdb/Full_DB/*.sql.gz > /tmp/classic.sql
sh tools/qdb/export.sh /tmp/qdb
lua5.1 tools/gear/dump.lua /tmp/qdb/src/corrections/Forever/combined /tmp/forever_gear.json
lua5.1 tools/gear/specs_dump.lua . /tmp/specs.json
python3 tools/gear/gen.py /tmp/classic.sql /tmp/forever_gear.json /tmp/qdb . [Class ...] --specs /tmp/specs.json
```

With `--specs` it also writes `Classes/SpecGear.lua`: for every spec in `Classes/Specs.lua` that
isn't the class's leveling spec, the gear to start collecting from level 30 (the Gear Guide's 2nd spec switch),
scored with that spec's weights and weapon model. Tanks (`model = "tank"`) get one-handers and
shields and value Stamina, armor, Defense, dodge, parry and block; healers value +healing, mp5
and Intellect; specs can narrow the class's weapons (daggers for Assassination and Subtlety).

Without a class filter it also writes `Classes/RaidGear.lua`: WoW Forever's raids (`FOREVER_RAIDS`: The Barrow Deeps,
Hyjal Summit and Onyxia's Lair, opening December 9, 2026; `RAIDS_LATER`: the Scarlet Enclave, no date yet), each raid's
bosses from the game client's own "Conqueror" achievement for it (`--wago`: Achievement, Criteria, CriteriaTree), what
every boss drops (`RAID_DROPS`, gear or not) from QuestieDB, LibItemDB and, with `--foreverdb <forever-db checkout>`,
ForeverDB's drop table (WoW Forever players' loot counts and AllTheThings: most raid loot is server-only, so those rows have
an id and a drop chance but no name, which the add-on gets from the game; a Classic item LibItemDB lacks, or one a
creature outside the raid also drops, is left out), what
those bosses drop once WoW Forever's own data says so (a piece in LibItemDB's client data that QuestieDB or LibItemDB has
one of them drop: none yet, and none of Classic Onyxia's pieces is in the client), and each class's tier sets: Tier 0 and
0.5 only (Tiers 1 to 3 come from Molten Core, Blackwing Lair, Ahn'Qiraj and Naxxramas, which WoW Forever doesn't have; a
raid's own sets join when its data does). The raid lists union all of the class's specs from `--specs`.
Raid armor below the class's best type is dropped for damage and tank specs (kept, flagged `low = true`, for healer and caster
specs, which the add-on shows only to a caster main spec; a piece a non-caster sim set wears is exempt). The class gear files are unchanged by this.

Hand-written entries in each class's `guide` table (Forever-only items, crafts) take
priority over generated ones.

**Best in slot (`--sims`, `--wowsims-bis`).** wowsims/forever's gear presets (MIT) are each spec's best in slot: its JSON
presets (`ui/specs/<class>/<spec>/gear_sets/**/*.gear.json`, items by id), its SIML ones (`*.gear.siml`, rows of
`<slot> <item> [<suffix>] [+ <enchant>]`, the item by name, turned into its id by the checkout's `sim/siml/names.json`) and
the `gear:` section of a spec's `defaults.siml` (its sim's starting gear: counted only when it's a raid set). With
`--sims <checkout>` every piece of them is on the class's lists, marked
`bis = "<spec keys>"` (`SIM_SPEC` in gen.py says which of our specs each preset is for, by file name or, where two spec
folders share one, `<spec folder>/<name>`; `SIM_SKIP` names the presets left out on purpose: cheap stand-ins, the Druids'
hybrid set; a preset in neither is reported and left out until it has one). The add-on's pre-raid best in slot
(Gear > Gear Sets) follows your main spec's set, a slot none of the set's listed pieces fills taking the lists' best, and every list says
"(best in slot)" on its pieces. A piece the lists' rules find no source for still gets one: `--wowsims-bis <db.json>` adds
the simulator's item database's sources for these pieces only (a summoned boss's dungeon too); crafted pieces whose plans
are a rare drop or a reputation reward, Bind on Equip pieces, a battleground's reputation rewards and drops from many
mobs in one place are listed as such. The other side's twin of a piece (the same stats: Eye of Orgrimmar for Songstone
of Ironforge) counts too. A Warrior's or Rogue's bow or gun is listed only from these sets, as an alternative, never on the
upgrade path. The run ends with the pieces still without a source. There are presets for Warriors, Rogues, Mages, Priests,
Warlocks and Holy Paladins; none for Hunters, Shamans, Druids or the other Paladin specs. `regenerate.sh` passes both.

**Tier 0.5.** The chain's four reward quests (An Earnest Proposition, Just Compensation, Anthion's Parting Words, Saving the
Best for Last) give the class's set: `TIER_SETS` in RaidGear.lua has it as `chain = true`. Mokvar, Deliana, the Kor'kron
Elite and the Ironforge Guards sell WoW Forever's versions of every class's set (one per spec for the hybrids). The game's
tooltip says each is for one class, but the item data doesn't, so the set's name decides whose a piece is, and only that
class's lists have it.

A quest giver with no faction in QuestieDB's data (Highlord Taelan Fordring, Princess Moira) gives to both sides: the
quest's own races decide.

`boss_loot.json` (read automatically): boss drops QuestieDB and wowsims have no source for (mostly the newest dungeons; also Magister's Mantle from Ras Frostwhisper, which QuestieDB's WoW Forever data has no drop for); `{dungeon: {boss: [item names]}}`. Every name must match exactly one game item.

**WoW Forever's own data (`--itemdb <LibItemDB>`, `--wago <wago.tools export>`).** LibItemDB's item data (a scan of the
game client) gives WoW Forever's stats and its own items. Its place data (`ItemPlaces.lua`) adds, for a piece neither
QuestieDB nor wowsims has a source for, the quests that reward it (WoW Forever's new rewards for old quests: Bad Hat from
Deadliest Catch), its vendors and, for WoW Forever's own items, the NPCs that drop it, through the same checks as
QuestieDB's sources (a Classic item's drops stay QuestieDB's: LibItemDB counts the world-drop tables in, every Colossus in
Silithus "dropping" a choker). The client's tables (wago) add WoW Forever's own crafts and their recipes; a recipe that
drops from the bosses of several dungeons (the Filigreed and Frothing tailoring patterns) is named by those dungeons
("Dungeon: bosses of Blackfathom Deeps, Razorfen Kraul and 2 more"). With `--itemdb`, a piece LibItemDB doesn't have is
left off every list: the game never loads it ("Loading item 23126" for Waistband of Balzaphon). That's Classic content
WoW Forever doesn't have, like the Scourge Invasion bosses' and the Silithus Templars' drops; raid loot was already held
to it.

**`ItemIndex.lua`** (with `--itemdb` and no class filter): every piece a character can wear in WoW Forever (green or
better, level 60 or lower: the game's own item data, and every raid piece), one line an item: id, inventory type, item
level, quality, the classes that can wear it (`Classes/<Class>.lua`'s weapons, armor types, shield and relic; empty when
every class that wears its kind can) and where it comes from for each side: the lists' own sources, else a raid boss, a
piece made by using an item on another (the client's spells: a Scroll of Wit on a Witchblade makes Wit's Edge), else
LibItemDB's short label (`ItemLocationsWorld.lua`). A source only one side has is told to the other as "Horde: ..." or
"Alliance: ...". The Best in Slot picker searches it by name (`ItemFind.lua`), and the add-on says where a piece off the
lists comes from with it.
