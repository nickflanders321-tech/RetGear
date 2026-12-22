# Learning from players

Goal: the guides get better over time from how people actually level, without anyone pasting data to GitHub.
Every copy of Waypath+ keeps a short log of the character's quests (the **play log**). Copies pass the logs to
each other in game, without anything in chat. The owner's own characters collect them. A tool here turns the
collected logs into suggested route changes, with numbers to back each one.

Status: released in v1.67.0 (2026-11-29). `PlayLog.lua` records, `PlayShare.lua` passes logs on
(the harness check `playshare` runs it with three simulated copies), and `ingest.py` and `report.py` read them back,
from a player's own runs or from the chunks a collector kept. The owner's account collects (`/wp learn collect on`,
since 2026-11-29). Still not tested in game: whether the hidden channel reaches every Waypath+ player, and whether
the game throttles about 12 messages a visit (see "Open questions").

```sh
python3 tools/learn/ingest.py WTF/Account/<ACCOUNT>/SavedVariables/Waypath.lua --out runs/
python3 tools/learn/report.py runs/ [--min-runs 20] [--out report.md]
# test data from the bot:
lua5.1 tools/harness/run.lua --play --until-level 20 --race Orc --class MAGE --save-sv sv.lua
```

## What we already have to build on

- `ArcadeBoard.lua`: the arena leaderboard already spreads data between players with no server. It uses a
  hidden channel (`WaypathLB`) that every copy visits for 85 seconds every 15 minutes, on the clock, so players
  online at the same time overlap. Its chat filter hides the join and leave notices. `ChatFrame_RemoveChannel`
  keeps the channel out of the chat windows. It doesn't join until the game's own channels are in, so General
  and Trade keep /1 and /2. It skips combat and instances. It caps entries and limits how often one sender's
  messages are accepted. The play-log sharing reuses all of this, with its own prefix and channel.
- `DropRecord.lua`: already counts, account-wide, what players see (drop rates). It shows that recording from
  quest and loot events is fine on this client. It also notes that **the combat log is closed to add-ons**, so
  kills are read from corpses.

## 1. Recording (`PlayLog.lua`, inside a GateOn/GateOff block)

One log per character, account-wide in `WaypathDB.learn.runs[runId]`. `runId` is 8 random base-36 characters
made the first time the character logs in with this feature. It carries no name, realm or GUID.

Each entry is one event:

| Field | Encoding | Notes |
|---|---|---|
| kind | 1 char | `A` accepted, `C` objectives complete, `T` turned in, `X` abandoned (or failed), `L` level up, `D` died, `H` hearth, `F` took a flight, `Z` entered a zone, `V` add-on updated (the new version in the quest field) |
| quest ID | base 36 | `A C T X` only |
| seconds since last event | base 36 | in-game seconds, from `GetTime()` while logged in, summed across sessions |
| level, XP % | 2 digits + 2 digits | `UnitLevel`, `UnitXP / UnitXPMax` |
| map, x, y | UiMap ID, 0-99, 0-99 | rounded to 1 % of the map. Left empty in instances |
| guide | 1 char | `R` route, `Q` zone quests, `L` quest log, `-` tracker hidden |

The run header holds race, class, faction, start level and the add-on version. The version matters because
step numbers change between releases. Quest IDs don't, so the analysis rebuilds the step the player was on from
that version's route.

Rules:

- **Never call `RequestTimePlayed`.** It prints "Total time played" in chat. Count our own seconds instead.
- Don't record time AFK (`PLAYER_FLAGS_CHANGED`, `UnitIsAFK`): stop the counter while away.
- No player names, chat, gold, bags or friends. Only the fields above.
- Events: `QUEST_ACCEPTED`, `QUEST_TURNED_IN`, `QUEST_REMOVED` (abandon if not turned in),
  `QUEST_LOG_UPDATE` (objectives complete), `PLAYER_LEVEL_UP`, `PLAYER_DEAD`, `ZONE_CHANGED_NEW_AREA`, and the
  taxi and hearth events. No `OnUpdate`. Wrap the handlers in `RG.PerfWrap`.

Saved as one text line per event, e.g. `T,lw,4p,1,97,137,42,68,R`: about 25 bytes each. The bot's Orc Mage logged
164 events (4 KB) from level 1 to 12, so a full 1-60 run is likely 1,000-1,500 events and 25-40 KB in saved
variables. Packed for sending it will be smaller. A run stops at the level cap, and at 6,000 events in case of a bug.
The header also has `day` (days since 1970 when the run started) so the report can tell data from different days apart.

`/wp learn` shows your own log (events, time per zone). `/wp learn off` stops recording and sharing.

## 2. Sharing (`PlayShare.lua`, inside a GateOn/GateOff block)

Prefix `WPPL`, hidden channel `WaypathPL`, on the same 15-minute visit schedule as the leaderboard (offset by a
few minutes so the two don't share a visit). (Guild and group are not used yet: the channel is assumed to reach
everyone.)

A run is cut into **chunks** of about 20 events, numbered in order. A chunk never changes once it's full, so
any copy can carry it and duplicates are easy to spot (`runId` + chunk number).

Messages (each 254 bytes or less):

```
H|role|unsent                         "here": role c = collector, p = player; unsent = chunks still waiting
W|runId,runId,...                     "what do you have of these runs?" (asked of the collector)
K|runId.chunks,runId.chunks,...       "the collector has these" (chunks as ranges, e.g. 0-14,16)
P|runId|n|total|header-or-events      a chunk (a long chunk splits over several messages, n of total)
```

**Nothing is lost while it waits.** A player's own chunks stay in saved variables until a `K|` from the
collector names them. Sending a chunk doesn't delete it. A whole 1-60 log is only 15-20 KB, so a player's own
chunks have no cap and are never dropped. Only chunks carried for others have a size limit.

**No sending to an empty channel.** Every visit:

1. On joining, a copy sends one `H|` and listens for a few seconds. If no other copy answers, it sends nothing
   else. A visit with nobody there costs one message.
2. **Collector present:** the collector's `H|c`. A copy that hears it whispers `W|` with its unconfirmed runs
   straight to the collector (add-on whispers are invisible too). The collector answers `K|` with what it holds,
   and the copy whispers only the missing chunks. Confirmations missed while the player was offline are caught
   here, and nothing is sent twice. Its own chunks go first, then ones it carries for others.
3. **Only players present:** copies swap chunks the other doesn't have yet (an `H|` with unsent > 0 asks for
   them), about 10 messages a visit. Whichever of them next meets the collector passes the chunks on. The
   `K|` confirmations spread back the same way, so carriers stop sending what has arrived.

So a player doesn't need to be online at the same time as the collector. Their data comes through whoever the
collector does meet. A player online at the same time as the collector is fully sent within one visit. Even
then the rate is low: a 20 KB run takes a few hours of play to send in full, and a run takes days to play.

- Each copy carries up to about 300 KB of other players' chunks. Chunks the collector already has are dropped
  first, then the oldest.
- **Collector:** `/wp learn collect` (only turned on by hand, for the owner's characters) keeps every chunk it
  hears, says `H|c`, and answers `W|`. Anyone could turn collecting on, but that only gets them data every copy
  shares anyway. A player's own log is never deleted, so a fake `K|` can only stop carriers passing a run on;
  the player's own copy asks the real collector (`W|`) when it meets it and sends whatever is missing. Run the
  collector on the owner's characters: `/wp learn collect on`, then `ingest.py` on that account's saved variables.
- Data that hasn't reached the collector yet waits on the player's
  disk. It costs nothing there.
- Receiving: drop anything malformed, over 254 bytes, or from a sender who sent the same kind of message less
  than 5 seconds ago (as the leaderboard does). The sender's name is only used for that limit. It is never
  stored.

**Who a channel reaches (unknown):** WoW Forever has no realm list, and in game `GetRealmName()` returns "" (the
second part of a full name, as in "Plucky-Recks", is the character's surname, not a realm). A beta forum post
("Custom Chat Channels not working cross/realm", October 2 2026) said custom channels were split between internal
realms in the beta; nothing shows that is still so at launch. The play log records the server number from the player's
GUID (`/wp learn` shows it) in case it turns out to matter. Before building sharing, test it: two players with Waypath+,
not grouped or in a guild together, online at once, check that their copies hear each other on the hidden channel.

## 3. Collecting into the repo (`tools/learn/ingest.py`)

1. Read `WTF/Account/<account>/SavedVariables/Waypath.lua` (lua5.1 dumps `WaypathDB.learn` to JSON).
2. Rebuild each run from its chunks. Keep only full runs and runs with at least one complete zone.
3. Write them to a `data/learn` branch, the same way `data/wago` and `data/itemdb` work, so main doesn't grow
   with raw data. One file per run, named by `runId`. Running it again only adds new chunks.

A script can run this after the game closes and push the branch. Nobody pastes anything.

## Drop rates from the logs (`tools/learn/drops.py`)

No open database has a quest item's rate while you're on the quest on WoW Forever: cMaNGOS has Classic's (many quest
items at a placeholder 80%), and ForeverDB's player counts take every corpse looted, with the quest or without (Head
of Rend Blackhand at 4%). `DropRecord.lua` counts the right thing: kills of a quest's mobs only while that quest still
needs the item, the kills that dropped it and the items looted. Each quest keeps its own counts
(`RG.db.runs[quest].d`); when it leaves the log (handed in or abandoned) they go into the play log as one `I` event
per item and creature: the 9 usual fields, then item, creature, kills, kills that dropped it, items looted (base 36).
They travel with the rest of the log.

```sh
python3 tools/learn/ingest.py <collector's Waypath.lua> --out runs/
python3 tools/learn/drops.py runs/            # -> tools/objectives/counted.json, then rebuild Objectives.lua
```

`drops.py` adds the counts up by item and creature: runs `report.py` calls insane are left out, an event whose
numbers don't add up is left out, and one run counts for at most 100 kills of an item from a creature (past that, its
own rate scaled down to 100). `tools/objectives/gen.py` uses a rate from 30 kills in 3 runs or more before Polestar's
and cMaNGOS's (only `rates.json`, by hand, goes before it), and how many items one drop gives when that's 1.2 or more.

Known limits: a kill is read from the corpse (no combat log), so a corpse you kill but never loot counts as a kill
without a drop (a quest item's sparkle makes that rare); a run stops at the level cap, so quests done at 60 aren't
counted; the counts reach the shipped data only when someone runs the two commands above and commits counted.json.

## 4. Turning logs into route changes (`tools/learn/report.py`)

People following the guide only repeat our order, so the order alone teaches little. The report looks at:

- **Leaving the guide:** for each step, how many runs did its quests in a different order, skipped it, or came
  back for it later. Many players moving the same step means it's badly placed.
- **Time:** median seconds per step and XP per hour for each zone and level band, by guide version. A route
  change should show up as faster in the next version's numbers.
- **Players not following the guide:** runs with the guide off are free experiments. If they keep beating our
  XP per hour through a zone, their most common order is a candidate.
- **Trouble:** abandons, deaths, long stalls on one quest. These point to stuck steps, quests that are too
  hard, and bad waypoints.

Output is a markdown list of suggestions with their numbers, for example:
"Durotar: move step 41 (Vile Familiars) after 44. 63 % of 48 runs did, median 4 min faster."
Each suggestion is checked with the bot (`--play`, `--play-zone`) and then made by hand in `Routes/Horde.lua` /
`Routes/Alliance.lua`. Copies in game **never change their own guide** from data they heard: one bad sender
could break everyone's route.

Minimum before a suggestion is shown: 20 runs through that zone, from at least 2 add-on versions if it's about time.

## Bad data

Anyone can send made-up chunks. Defences:

- Sanity checks per run: no turn-in before accept, no quest above its level range, levels in order, no
  impossible speed (more than about 2 levels an hour after level 10).
- Use medians and count runs, never one run's number.
- Show a suggestion only when it holds in data from several days.

This won't stop a determined faker, but they'd need many believable runs to move a median, and every suggestion
goes through the bot and a person before it ships.

## Telling players

Nothing shows in chat, but it isn't secret:

- `README.md`, `FEATURES.md` and the CurseForge description get one line:
  "Waypath+ shares your quest order and timing (no names) with other Waypath+ players so the guide can improve.
  `/wp learn off` turns it off."
- An options checkbox, "Help improve the guide", on by default.
- Off means nothing recorded leaves this computer, and no carrying for others.

## Order to build it

1. Recorder plus `/wp learn`. Useful at once with only the owner's own characters, through `ingest.py`.
2. `report.py` on that data, to see which numbers turn out useful before any sharing exists.
3. Sharing and collector.
4. Docs, option, CHANGELOG. Release as a minor version.

Harness work: fake `CHAT_MSG_ADDON` between two simulated copies (the leaderboard's `RG.__newBoard` already
takes a fake `env`, so do the same here). Add a check that recording survives `/reload` and never calls
`RequestTimePlayed`. Make the `--play` bot write a play log, so `report.py` has data to test on before any
player sends one.

## Open questions

- Does a hidden channel reach every player on the ruleset? (See "Who a channel reaches" above.)
- How hard does Forever throttle add-on messages on a custom channel? The leaderboard sends a handful a visit;
  this would send about 10. Measure in game before settling the rate.
- Should the channel be shared with the leaderboard's to save one of the player's 10 channel slots? It would need
  one visit schedule for both.
- Is 1 % of the map precise enough for quest giver and objective spots? It's about 10-40 yards depending on
  the zone. 0.5 % doubles the coordinate size.
