# Quest objective generator

Builds `Objectives.lua` from QuestieDB's WoW Forever data: for every quest an Undead paladin
can take, who gives it (and its prerequisites), where to turn it in, and where each objective
is: mobs to kill, mobs/objects that drop quest items, objects to use.

```sh
git clone --depth 1 https://github.com/Questie/QuestieDB.git /tmp/qdb
lua5.1 dump.lua /tmp/qdb/data/Forever /tmp/forever.json
python3 gen.py /tmp/qdb /tmp/forever.json ../..
```

Places (kind `e`): an event or somewhere to reach that the objectives above can't show. They come from
QuestieDB's `extraObjectives` (what to do first, only for a quest with no other spot) and `triggerEnd`
(where the quest's event ends), in that order; the add-on shows the next one once you've been to the one
before. `places.json` holds hand-checked places for quests QuestieDB has none for, each with the page that
confirms it (Wowhead or warcraft.wiki.gg); an entry there replaces QuestieDB's places for that quest. With
`"replace": true` it replaces the quest's other objectives too: Corrupted Sabers' only objective became a cat to
click at Winna Hazzard's own spot, which sent you to her before the moonwell.

Items to loot first: an object you use with an item the quest log doesn't count (QuestieDB's `requiredSourceItems`,
quest field 21): Samuel's Remains from Samuel Fipps, then buried at Marla's Grave. Only for a quest whose objectives are
all objects and that needs one such item that drops (not the one its giver hands you): each object objective gets a
10th value `{item, name, mobs, spots, mob IDs, drop %}`, and the add-on sends you for the item while it isn't in your
bags. Today: Marla's Last Wish, Saving Sharpbeak, The Angry Scytheclaws, The Demon Seed.

Creatures you don't kill: QuestieDB marks a creature you use, cast or do something on with Questie's interact icon (17),
and it is still a kill objective (the quest log counts it as a creature). The objective gets `v`, what you do before the
creatures ("Use Executor's Motivator on": "Use Executor's Motivator on 5 Deathguards"), or `w`, the whole line. From, in
order: `interact.json` (hand-checked, each with its source), the item the quest gives you (Polestar's guide line
`use ITEM quest Q`, else cMaNGOS `SrcItemId`), a talk (kind `t`) when a forever-db fix or Polestar's guide talks to it,
else "Interact with" (the run lists those at the end). A kill credit with no words gets what its creatures' names share
("Deathguard") or its one creature's name.

Skills to raise: a forever-db fix whose only objectives are "Raise your <profession> skill to 20" (Camping 101) replaces
the data's creature objective (the trainer you hand it in to, which read "Kill Nurse Neela") with an event with no spot.

Drop rates of a quest's item, by creature, first match: `rates.json` (seen in play, by hand, each with who saw it),
`counted.json` (Waypath+ players' own counts while on the quest, from the play logs: `tools/learn/drops.py`, used from
30 kills in 3 runs), Polestar's forever-db item sources, the cMaNGOS loot tables (mostly Classic's rates), ForeverDB.
ForeverDB's median of the server databases also lowers a placeholder 100% of the two before it; its players' counts
never do (they count corpses looted without the quest too).

Made items: `made.json` holds hand-checked quest items nothing drops that you make from one that does (Coagulated
Rot: 7 Living Rot ground with the Mortar and Pestle). The objective keeps the quest's item name, so it matches the
quest log, but its mobs, spots and drop rates are the looted item's, and an 8th value
`{looted item, how many, item used, their names}` lets the add-on count the looted item in your bags.
