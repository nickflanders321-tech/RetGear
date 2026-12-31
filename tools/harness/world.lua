-- A simulated game world for the harness (run.lua --play): where the player stands, their quest log, the quests
-- they've done, XP and levels. It answers the game's quest, map and quest-dialog functions, and keeps the game's
-- rules: you must stand at the quest giver to accept, near an objective to make progress, and at the finisher to
-- hand in; required level, earlier quests in a chain, race and class, and a full quest log all stop an accept.
--
-- Quests come from the add-on's own data (RG.QDATA, Objectives.lua). That data has no objective counts and no XP. The
-- bots get them from the facts cache (Wd.facts: facts.py, from Polestar's forever-db): each quest's XP, how many of
-- each thing it asks for, each mob's level, rank and spawns. Without it (the hand-written checks, or no cache) they're
-- made up (KILLS/ITEMS below and questXP), and the levels reached are approximate.
--
-- The clock (Wd.MODEL): how long a kill, a flight or a hand-in takes. A kill counts for every quest in the log that
-- wants that mob, and a quest item drops at its rate (the expected number, not dice: every run comes out the same).
local Wd = {}
local Tr = require("travel")
Wd.travel = Tr

local KILLS, ITEMS, OBJECTS = 6, 4, 1   -- how many of each an objective asks for, when the facts don't say
local EPS = 1e-6
local MAX_COUNT = 100   -- an objective that asks for more than this is the data's mistake (426 Gently Cursed Bones): not known
local MAX_KILLS = 150   -- kills at one objective before it's called done (a 0.4% drop that only falls while you have the quest)

-- How long things take and what a fight costs. Round numbers for someone who knows the game, not measurements: they're
-- for comparing one route with another, and README.md ("The clock") says what they leave out.
Wd.MODEL = {
  -- getting around (travel.lua)
  run = 7, mount = 11.2, mountLevel = 40,   -- yards per second on foot, and on the mount from level 40
  path = 1.15,                               -- the ground is never a straight line
  fly = 28, flyFixed = 25,                   -- a flight: yards per second as the crow flies; the flight master, taking off and landing
  ride = 240,                                -- a zeppelin or a boat: waiting for it, and the crossing
  portal = 60,                               -- a teleport from one of your capitals to another (travel.lua T.HUBS; --model "portal=0":
                                             -- without them, the route as it was planned before 2026-12-20)
  far = 600,                                 -- somewhere no known way leads to (and any other zone, without the maps cache)
  -- fighting
  kill = 12, killPerLevel = 0.5,             -- seconds for a mob of your level, at level 0, and more per level of yours (17 at 10, 27 at 30, 42 at 60):
                                             -- the fight, the loot, getting to the next one, food and drink in between
  above = { 1.15, 1.35, 1.7, 2.2, 3, 4.5, 7, 10 },   -- times that for a mob 1, 2, ... levels above you (8 and more: the last)
  below = 0.07, belowMin = 0.6,              -- a mob below you: this much quicker a level, down to this share
  elite = 3.5,                               -- an elite takes this many times as long alone, and gives twice the XP
  respawn = 300,                             -- seconds until a mob is back: killing more than the camp has spawns waits on this
  tooHigh = 5,                               -- a mob this many levels above you isn't fought (the add-on calls its quest "Too hard"), nor
  eliteUnder = 1,                            -- an elite unless you're this many levels above it: not alone (with the world buffs of the
                                             -- capitals, which make no kill quicker here; --model "eliteUnder=3": without them)
  giveUp = 180,                              -- seconds lost finding that out, the first time the guide sends you to one
  hopeless = 45,                             -- minutes at one objective, for less than a third of what grinding would give: not done
  drop = 35,                                 -- percent, for a quest item whose drop rate isn't known (100 from a mob there's only one of)
  -- everything else
  object = 15,                               -- seconds for each thing to click or pick up, and getting to it
  event = 45, escort = 240,                  -- an objective that's a place to be or something to see through; an escort
  talk = 6,                                  -- taking a quest, handing one in, or an objective that's a word with someone
  xpScale = 1,                               -- every XP gain times this (--model "xpScale=0.9": the guide plays a tenth more quests on
                                             -- the way to 60, for a tape with quests to spare; tools/harness/weave/zones.py)
}
local M = Wd.MODEL
local NEAR_NPC, NEAR_OBJ = 0.03, 0.06   -- how close (in map fractions) counts as "at" an NPC / an objective spot
local MAX_LOG = 40   -- (WoW Forever's quest log holds 40)
local ZONE_YARDS = { 3500, 2333 }       -- a zone's size, for distances (the real sizes aren't in the repo's data)

-- XP to go from each level to the next (the classic table)
local XPMAX = { 400, 900, 1400, 2100, 2800, 3600, 4500, 5400, 6500, 7600, 8800, 10100, 11400, 12900, 14400, 16000,
  17700, 19400, 21300, 23200, 25200, 27300, 29400, 31700, 34000, 36400, 38900, 41400, 44300, 47400, 50800, 54500,
  58600, 62800, 67100, 71600, 76100, 80800, 85700, 90700, 95800, 101000, 106300, 111800, 117500, 123200, 129100,
  135100, 141200, 147500, 153900, 160400, 167100, 173900, 180800, 187900, 195000, 202300, 209800 }
Wd.XPMAX = XPMAX

local W, G, me, Q, RG
local S = { log = {}, done = {}, killed = {}, xp = 0, map = nil, x = 0.5, y = 0.5, money = 0, dialog = nil, waypoint = nil,
  stats = { accepted = 0, handedIn = 0, autoAccepted = 0, autoHandedIn = 0, kills = 0, questXP = 0, killXP = 0, seconds = 0,
    time = {}, levelAt = {} } }
Wd.state = S
local zoneName = {}     -- uiMapID -> zone name

local function fire(ev, ...) W.fire(ev, ...) end
local camp   -- (the mobs of a camp, further down)
-- Where this world had each mob killed (name -> { {uiMapID, x, y}, ... }): a mob lives where one was killed. The add-on
-- learns an objective's spot from a kill made for another quest, and the card sends you there next (kill, mobNear)
local seenAt = {}

-- The bots' clock: what the seconds went on (walk, travel, kill, gather, talk, other), for the report.
function Wd.spend(kind, secs)
  local t = S.stats.time
  t[kind] = (t[kind] or 0) + secs
end

-- ---------------------------------------------------------------------------
-- XP and levels
-- ---------------------------------------------------------------------------
-- A quest's XP at hand-in: what the facts say it gives at its own level (else the median of that level's quests, else a
-- made-up line), less when you've outgrown it: the game's own rule, full up to 5 levels over, then 80, 60, 40, 20, 10%.
local function questXP(id, q, plvl)
  local F = Wd.facts
  local f = F and F.quests[id]
  local base = f and f[1] or -1
  if base < 0 then base = (F and q and F.xpByLevel[q]) or math.max(40, 95 * (q or plvl) - 150) end
  local diff = plvl - (q or plvl)
  if diff <= 5 then return base end
  local share = ({ [6] = 0.8, [7] = 0.6, [8] = 0.4, [9] = 0.2 })[diff] or 0.1
  return math.floor(base * share / 5 + 0.5) * 5
end
Wd.questXP = questXP
-- A kill's XP (the original game's rule): your level's base, 5% more per level the mob is above you (up to 4), less
-- per level below, nothing once it's grey. An elite gives twice.
local function greyLevel(pl)
  if pl <= 5 then return 0 end
  if pl <= 39 then return pl - 5 - math.floor(pl / 10) end
  return pl - 1 - math.floor(pl / 5)
end
local function zeroDiff(pl)
  if pl <= 7 then return 5 elseif pl <= 9 then return 6 elseif pl <= 11 then return 7 elseif pl <= 15 then return 8
  elseif pl <= 19 then return 9 elseif pl <= 29 then return 11 elseif pl <= 39 then return 12 elseif pl <= 44 then return 13
  elseif pl <= 49 then return 14 elseif pl <= 54 then return 15 elseif pl <= 59 then return 16 end
  return 17
end
local function killXP(mlvl, plvl, rank)
  local base = 45 + 5 * plvl
  local xp
  if mlvl >= plvl then xp = base * (1 + 0.05 * math.min(mlvl - plvl, 4))
  elseif mlvl > greyLevel(plvl) then xp = base * (1 - (plvl - mlvl) / zeroDiff(plvl))
  else xp = 0 end
  if rank == 1 or rank == 2 or rank == 3 then xp = xp * 2 end
  return math.max(0, math.floor(xp + 0.5))
end
-- How long one kill takes (Wd.MODEL): longer for a mob above you, a little quicker below, much longer for an elite.
local function killSeconds(mlvl, plvl, rank)
  local d = math.floor(mlvl - plvl + 0.5)
  local t = M.kill + M.killPerLevel * plvl
  if d > 0 then t = t * (M.above[d] or M.above[#M.above])
  elseif d < 0 then t = t * math.max(M.belowMin, 1 + M.below * d) end
  if rank == 1 or rank == 2 or rank == 3 then t = t * M.elite end
  return t
end
Wd.killSeconds = killSeconds
-- a mob by its NPC ID: its level (the middle of its range), rank and number of spawns; the quest's level when the facts
-- don't know it
local function mobFacts(npc, qlevel)
  local n = npc and Wd.facts and Wd.facts.npcs[npc]
  if n and n[1] > 0 then return (n[1] + n[2]) / 2, n[3], n[4] > 0 and n[4] or nil end
  return qlevel or me.level, 0, nil
end
Wd.mobFacts = mobFacts
function Wd.giveXP(n, from)
  if me.level >= 60 then return end
  if M.xpScale ~= 1 then n = math.floor(n * M.xpScale + 0.5) end
  S.xp = S.xp + n
  if from == "quest" then S.stats.questXP = S.stats.questXP + n else S.stats.killXP = S.stats.killXP + n end
  while me.level < 60 and S.xp >= XPMAX[me.level] do
    S.xp = S.xp - XPMAX[me.level]
    me.level = me.level + 1
    -- (when each level was reached, and what its XP came from so far: how fast the route levels)
    local spent = {}
    for k, v in pairs(S.stats.time) do spent[k] = v end
    S.stats.levelAt[me.level] = { t = S.stats.seconds, quest = S.stats.questXP, kill = S.stats.killXP, quests = S.stats.handedIn, kills = S.stats.kills, time = spent }
    W.context = "PLAYER_LEVEL_UP (" .. me.level .. ")"
    fire("PLAYER_LEVEL_UP", me.level, 10, 1, 0, 1, 1, 1, 1, 1)
  end
  if me.level >= 60 then S.xp = 0 end
  fire("PLAYER_XP_UPDATE", "player")
end
Wd.killXP = killXP

-- ---------------------------------------------------------------------------
-- Places and moving
-- ---------------------------------------------------------------------------
-- The game's maps (maps.lua from the client's UiMap tables, loaded by run.lua when tools/harness/.cache/maps.lua
-- exists): real names, parents and world positions. Without them every zone is ZONE_YARDS big and on its own.
Wd.mapsData = nil
local function mapName(m)
  local md = Wd.mapsData and Wd.mapsData.maps[m]
  if md then return md[1] end
  if zoneName[m] then return zoneName[m] end
  return "Map " .. tostring(m)
end
Wd.mapName = mapName
-- where a map point (x, y 0-1) is in the world: continent, world x, world y (nil without map data)
local function worldPos(m, x, y)
  local a = Wd.mapsData and Wd.mapsData.at[m]
  if not a then return nil end
  local fu, fv = (x - a[2]) / (a[4] - a[2]), (y - a[3]) / (a[5] - a[3])
  return a[1], a[8] - fv * (a[8] - a[6]), a[9] - fu * (a[9] - a[7])
end
Wd.worldPos = worldPos
-- yards between two points (nil on different continents, or different maps without map data)
function Wd.yards(m1, x1, y1, m2, x2, y2)
  local c1, ax, ay = worldPos(m1, x1, y1)
  local c2, bx, by = worldPos(m2, x2, y2)
  if c1 and c2 then
    if c1 ~= c2 then return nil end
    return math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
  end
  if m1 ~= m2 then return nil end
  local dx, dy = (x2 - x1) * ZONE_YARDS[1], (y2 - y1) * ZONE_YARDS[2]
  return math.sqrt(dx * dx + dy * dy)
end
-- Teleport (the bot walks by calling this a bit at a time). x and y are 0-1.
function Wd.setPos(m, x, y)
  local changed = m ~= S.map
  S.map, S.x, S.y = m, x, y
  if changed then
    W.context = "ZONE_CHANGED_NEW_AREA (" .. mapName(m) .. ")"
    fire("ZONE_CHANGED_NEW_AREA"); fire("ZONE_CHANGED")
  end
  -- a flight master right here: the flight path is learned, and the add-on sees the taxi map as you would
  if Wd.flightsOn then
    local new = Tr.learnAt({ m, x * 100, y * 100 })
    if new then
      S.stats.flightPaths = (S.stats.flightPaths or 0) + #new
      W.context = "TAXIMAP_OPENED (" .. new[1] .. ")"
      fire("TAXIMAP_OPENED"); fire("TAXIMAP_CLOSED")
    end
  end
end
-- How long it takes to get to a waypoint { uiMapID, x 0-100, y 0-100 } from where the player stands, and how: "walk",
-- "fly" (between flight paths learned), "ride" (a zeppelin or boat) or "far"; and the yards walked on the way.
function Wd.tripTo(wp)
  return Tr.seconds({ S.map, S.x * 100, S.y * 100 }, wp)
end
function Wd.speed() return Tr.speed() end
local function near(spot, dist)
  -- spot = { uiMapID, x 0-100, y 0-100 }
  return spot and spot[1] == S.map and math.abs(spot[2] / 100 - S.x) <= dist and math.abs(spot[3] / 100 - S.y) <= dist
end
Wd.near = near

-- ---------------------------------------------------------------------------
-- Quests
-- ---------------------------------------------------------------------------
local RACE = { Orc = "O", Scourge = "U", Tauren = "T", Troll = "R", Human = "H", Dwarf = "D", NightElf = "N", Gnome = "G" }
local CLASS = { WARRIOR = "W", PALADIN = "P", HUNTER = "H", ROGUE = "R", PRIEST = "I", SHAMAN = "S", MAGE = "M", WARLOCK = "L", DRUID = "D" }
local function raceLetter()
  if me.race == "Skyborne" then return me.faction == "Alliance" and "A" or "S" end
  return RACE[me.race]
end
local function logIndex(id) for i, e in ipairs(S.log) do if e.id == id then return i end end end
local function entry(id) local i = logIndex(id); return i and S.log[i] end
local function complete(e)
  for _, o in ipairs(e.objs) do if o.have < o.need then return false end end
  return true
end
Wd.entry = entry

-- Can this character take quest `id` now? true, or false and why.
function Wd.canAccept(id)
  local d = Q[id]
  if not d then return false, "the game has no quest " .. tostring(id) end
  if S.done[id] then return false, "already done" end
  if entry(id) then return false, "already in the log" end
  if #S.log >= MAX_LOG then return false, "the quest log is full (" .. MAX_LOG .. ")" end
  if d.r and me.level < d.r then return false, "needs level " .. d.r .. " (you are " .. me.level .. ")" end
  if d.mx and me.level > d.mx then return false, "only up to level " .. d.mx end
  if d.ra and not d.ra:find(raceLetter() or "?", 1, true) then return false, "not for this race" end
  if d.cl and not d.cl:find(CLASS[me.class] or "?", 1, true) then return false, "not for this class" end
  for _, p in ipairs(d.pg or {}) do if not S.done[p] then return false, "needs quest " .. p .. (Q[p] and (" (" .. tostring(Q[p].n) .. ")") or "") .. " done first" end end
  if d.ps and #d.ps > 0 then
    local any = false
    for _, p in ipairs(d.ps) do if S.done[p] then any = true end end
    if not any then return false, "needs one of quests " .. table.concat(d.ps, ", ") .. " done first" end
  end
  for _, x in ipairs(d.x or {}) do if S.done[x] or entry(x) then return false, "gone: quest " .. x .. " was taken instead" end end
  if d.nx and (S.done[d.nx] or entry(d.nx)) then return false, "gone: the next quest in the chain is taken" end
  return true
end

-- How many of each thing a quest's objectives ask for (the facts), matched to the add-on's own objectives: a kill by
-- one of its mobs, an item or an object by its ID; failing that by its place among the objectives of its kind, when
-- both list as many. [objective's index] = { need, talk = someone to talk to (the add-on's data calls that a creature) }
local function factsFor(id, d)
  local out = {}
  local f = Wd.facts and Wd.facts.quests[id]
  if not f then return out end
  local byKind = { k = {}, i = {}, o = {} }
  for _, fo in ipairs(f[2]) do
    local kind = fo[1] == "t" and "k" or fo[1]
    if byKind[kind] then table.insert(byKind[kind], fo) end
  end
  local nth, ours = { k = 0, i = 0, o = 0 }, { k = 0, i = 0, o = 0 }
  -- (someone to talk to, the add-on's "t", is a creature to the facts as to the game)
  local function kindOf(o) return o[1] == "t" and "k" or o[1] end
  for _, o in ipairs(d.o or {}) do local kd = kindOf(o); if ours[kd] then ours[kd] = ours[kd] + 1 end end
  for j, o in ipairs(d.o or {}) do
    local kind = kindOf(o)
    if byKind[kind] then
      nth[kind] = nth[kind] + 1
      local hit
      for _, fo in ipairs(byKind[kind]) do
        if kind == "k" then for _, npc in ipairs(o[5] or {}) do if npc == fo[2] then hit = fo end end
        elseif fo[2] == o[6] then hit = fo end
        if hit then break end
      end
      if not hit and #byKind[kind] == ours[kind] then hit = byKind[kind][nth[kind]] end
      if hit then out[j] = { need = hit[3] > 0 and hit[3] <= MAX_COUNT and hit[3] or nil, talk = hit[1] == "t" } end
    end
  end
  return out
end

local function addToLog(id)
  local d = Q[id]
  local e = { id = id, title = d.n, level = d.l or d.r or me.level, objs = {} }
  local facts = factsFor(id, d)
  local note = RG and RG.QNOTE and RG.QNOTE[id]
  e.escort = note and note.g and note.g:find("s", 1, true) and true or false
  for j, o in ipairs(d.o or {}) do
    local kind = o[1]
    local f = facts[j]
    local need = f and f.need
    -- (an item made from another, o[8] = { item looted, how many, ... }: that many of the looted one for each)
    if kind == "i" and o[8] then need = (need or 1) * (o[8][2] or 1) end
    if not need then
      if not Wd.facts then need = kind == "k" and KILLS or kind == "i" and ITEMS or OBJECTS
      elseif kind == "k" then
        -- (no count known: one, for someone there is only one of; else a camp's worth)
        local _, rank, spawns = mobFacts(o[5] and o[5][1])
        need = (f and f.talk or #(o[3] or {}) == 1 and ((spawns or 9) <= 1 or rank >= 2)) and 1 or 8
      else need = kind == "i" and 6 or 1 end
    end
    -- (the add-on's "t": someone to talk to, as the facts' own talk)
    -- (an object used with an item looted first, o[10]: Samuel's Remains from Samuel Fipps, then Marla's Grave. The
    -- object does nothing until the item is in the bags, Wd.work)
    local fx = kind == "o" and o[10]
    e.objs[#e.objs + 1] = { kind = kind, label = o[2] or "?", mobs = o[3] or {}, ids = o[5] or {}, spots = o[4] or {}, chances = o[7],
      each = o[9], thing = o[6], need = need, have = 0, talk = (kind == "t" or (f and f.talk)) or nil,
      row = o, fetch = fx and { item = fx[1], label = fx[2], mobs = fx[3] or {}, spots = fx[4] or {}, ids = fx[5] or {} } or nil }
  end
  -- (a dungeon's quest the add-on's data has no objective for, while the facts have one: an item from inside, Knowledge
  -- in the Deeps' Lorgalis Manuscript. Without it the quest was done the moment it was taken; only a run does it now,
  -- Wd.runDungeon)
  local fq = #e.objs == 0 and Wd.facts and Wd.facts.quests[id]
  if fq and RG and RG.IsDungeonQuest and RG.IsDungeonQuest(id) then
    for _, fo in ipairs(fq[2] or {}) do
      if fo[1] == "i" or fo[1] == "k" then
        e.objs[#e.objs + 1] = { kind = fo[1], label = "inside the dungeon", mobs = {}, ids = {}, spots = {}, need = math.max(1, math.min(fo[3], MAX_COUNT)), have = 0, inside = true }
      end
    end
  end
  S.log[#S.log + 1] = e
  S.stats.accepted = S.stats.accepted + 1
  local idx = #S.log
  fire("QUEST_ACCEPTED", idx, id)
  fire("QUEST_LOG_UPDATE"); fire("UNIT_QUEST_LOG_CHANGED", "player")
  return e
end

local function removeFromLog(id)
  local i = logIndex(id)
  if i then table.remove(S.log, i) end
end

-- hooks for inventory.lua (items): a reward chosen at hand-in, an objective done, the reward window opening
Wd.hooks = {}
local function turnIn(id, choice)
  local e = entry(id)
  local d = Q[id]
  if Wd.hooks.turnIn then Wd.hooks.turnIn(id, choice, e) end
  local xp = questXP(id, e and e.level or (d and d.l), me.level)
  local money = math.max(0, (d and d.l or 1) * 25)
  removeFromLog(id)
  S.done[id] = true
  S.money = S.money + money
  S.stats.handedIn = S.stats.handedIn + 1
  fire("QUEST_TURNED_IN", id, xp, money)
  fire("QUEST_REMOVED", id)
  fire("QUEST_LOG_UPDATE"); fire("UNIT_QUEST_LOG_CHANGED", "player")
  fire("PLAYER_MONEY")
  Wd.giveXP(xp, "quest")
end

-- Talk to the giver: the quest window opens (QUEST_DETAIL); the add-on may accept on its own (auto-accept),
-- otherwise the player presses Accept. Returns true, or false and why.
-- Quests that start from an object or an item (no NPC giver): where they begin (starters.lua, from QuestieDB), loaded
-- by run.lua when tools/harness/.cache/starters.lua exists. One with no known place is "found on the way" anywhere.
Wd.starters = {}
function Wd.starterSpot(id)
  local st = Wd.starters[id]
  return st and st.s and st.s[1] or nil
end
-- (fromBag: a quest started from an item in your bags, looted earlier: it can be taken anywhere)
function Wd.accept(id, fromBag)
  local d = Q[id]
  if not d then return false, "the game has no quest " .. tostring(id) end
  if d.s and not near(d.s, NEAR_NPC) then return false, "not at the quest giver" end
  if not d.s and not fromBag then
    local st = Wd.starters[id]
    if st and st.s and #st.s > 0 then
      local here = false
      for _, sp in ipairs(st.s) do if near(sp, NEAR_OBJ) then here = true end end
      if not here then return false, "not where it starts (" .. (st.k == "o" and "an object" or "a dropped item") .. ")" end
    end
  end
  local ok, why = Wd.canAccept(id)
  if not ok then return false, why end
  S.dialog = { id = id, stage = "detail" }
  W.context = "QUEST_DETAIL (" .. tostring(d.n) .. ")"
  fire("QUEST_DETAIL")
  if S.dialog and not S.dialog.accepted then G.AcceptQuest() else S.stats.autoAccepted = S.stats.autoAccepted + 1 end
  S.dialog = nil
  fire("QUEST_FINISHED")
  return entry(id) ~= nil or S.done[id] == true, "the quest window didn't accept it"
end

-- An objective moves on by `by` (a whole kill or thing, or a drop's share of one item): the bags get the items, and
-- `touched` notes it for the game's messages once the work is done.
local function progress(e, o, by, touched)
  local before = math.floor(o.have + EPS)
  o.have = o.have + by
  if o.need - o.have < EPS then o.have = o.need end
  local after = math.floor(o.have + EPS)
  if after > before then
    if Wd.hooks.objective then Wd.hooks.objective(e, o, after - before) end
    if not touched[o] then touched[o] = e; touched[#touched + 1] = o end
  end
end
-- How often (percent) an item objective's k-th mob drops it: the add-on's own rate; when it has none, M.drop, or
-- every time from a mob there's only one of (a named mob's quest item: Kor'ghan's, the Bloodtalon Matriarch's). Times
-- how many one drop gives (o.each, Objectives.lua's 9th value: Wormwing Pinfeathers come one or two at a time), so it's
-- the items a kill gives on average, in hundredths: 150 is one and a half.
local function dropRate(o, k)
  local pct = o.chances and tonumber(o.chances[k]) or 0
  if pct > 0 then return math.min(100, pct) * (tonumber(o.each) or 1) end
  if not Wd.facts then return 50 end
  local _, rank, spawns = mobFacts(o.ids[k])
  if (spawns or 9) <= 2 or (rank or 0) >= 2 then return 100 end
  return M.drop
end
Wd.dropRate = dropRate
-- One mob dies: its XP, and every quest in the log that wants it moves on, whichever one the player came for. A kill
-- counts for each "kill these" that names it; an item it drops for a quest comes at its rate (the expected share, so a
-- 40% drop is one item every two and a half kills).
local function kill(name, lvl, rank, touched)
  S.stats.kills = S.stats.kills + 1
  S.killed[name] = (S.killed[name] or 0) + 1
  if S.map then
    local l = seenAt[name] or {}; seenAt[name] = l
    local x, y, new = S.x * 100, S.y * 100, true
    for _, p in ipairs(l) do if p[1] == S.map and math.abs(p[2] - x) < 1 and math.abs(p[3] - y) < 1 then new = false break end end
    if new then l[#l + 1] = { S.map, x, y } end
  end
  Wd.giveXP(killXP(lvl, me.level, rank), "kill")
  for _, e in ipairs(S.log) do
    for _, o in ipairs(e.objs) do
      if o.have < o.need and not o.talk and (o.kind == "k" or o.kind == "i") then
        for k, m in ipairs(o.mobs) do
          if m == name then
            if o.kind == "k" then progress(e, o, 1, touched) else progress(e, o, dropRate(o, k) / 100, touched) end
            break
          end
        end
      end
    end
  end
end
-- The mobs to kill for objective o of log entry e, standing at a spot of its k-th mob: every mob of the objective that
-- lives around here (one with a spot of its own close by, and the ones past the fourth, which have no spots of their
-- own in the add-on's data but are the quest zone's too). { { name, lvl, rank, spawns, killed = 0 }, ..., spawns = the
-- camp's }, or nil and why not: what a player alone wouldn't take on (Wd.MODEL: mobs far above them, elites that
-- aren't well below them), or an objective that would take hours for a fraction of what grinding gives.
local CAMP = 0.08   -- map fractions: the objective's other spots this close are the same camp
-- Where each mob lives, from every quest's objectives in the add-on's data: a mob's spots for one quest are its spots
-- for all. A kill counts for every quest that wants that mob, so the add-on learns where an objective moved on from a
-- kill made for another quest (RG.db.objLearn: Bloodfury Ambushers killed for Bloodfury Trinkets, at the Slayers'
-- camp), and the card sends you there next: the mob has to be there in this world too.
local mobSpots
local function mobNear(name, test)
  if not mobSpots then
    mobSpots = {}
    for _, d in pairs(Q) do
      for _, ob in ipairs(d.o or {}) do
        if (ob[1] == "k" or ob[1] == "i") and ob[4] and ob[3] then
          for _, sp in ipairs(ob[4]) do
            local nm = sp[4] and sp[4] > 0 and ob[3][sp[4]]
            if nm then local l = mobSpots[nm] or {}; mobSpots[nm] = l; l[#l + 1] = sp end
            -- (and the mobs past its fourth, which have no spots of their own: a camp has them wherever the objective's
            -- spots are, camp() below, so a kill of one is learned there: Natural Materials' Zapped Land Walkers, at the
            -- Sprite Darters' camp, for Metallic Fragments)
            for i = 5, #ob[3] do local l = mobSpots[ob[3][i]] or {}; mobSpots[ob[3][i]] = l; l[#l + 1] = sp end
          end
        end
      end
    end
  end
  for _, list in ipairs({ mobSpots[name] or {}, seenAt[name] or {} }) do
    for _, sp in ipairs(list) do
      if test then if test(sp) then return true end
      elseif sp[1] == S.map and math.abs(sp[2] / 100 - S.x) <= CAMP and math.abs(sp[3] / 100 - S.y) <= CAMP then return true end
    end
  end
  return false
end
function camp(e, o, k)
  local here = {}
  for _, sp in ipairs(o.spots) do
    if sp[4] and sp[4] > 0 and sp[1] == S.map and math.abs(sp[2] / 100 - S.x) <= CAMP and math.abs(sp[3] / 100 - S.y) <= CAMP then here[sp[4]] = true end
  end
  here[k] = true
  for i, name in ipairs(o.mobs) do if not here[i] and mobNear(name) then here[i] = true end end
  local pool, hard, need = { spawns = 0 }, nil, nil
  for i, name in ipairs(o.mobs) do
    if here[i] or i > 4 then
      local lvl, rank, spawns = mobFacts(o.ids[i], e.level)
      local elite = rank == 1 or rank == 2 or rank == 3
      if Wd.facts and (lvl - me.level >= M.tooHigh or (elite and me.level - lvl < M.eliteUnder)) then
        hard = hard or string.format("%s is level %.0f%s", name, lvl, elite and " elite" or "")
        -- (the level it can be taken on at)
        local at = elite and math.ceil(lvl + M.eliteUnder) or math.floor(lvl - M.tooHigh) + 1
        if not need or at < need then need = at end
      else
        pool[#pool + 1] = { name = name, lvl = lvl, rank = rank, spawns = spawns or 8, killed = 0, k = i }
        pool.spawns = pool.spawns + (spawns or 8)
      end
    end
  end
  if #pool == 0 then return nil, (hard or "nothing to fight") .. " (you're " .. me.level .. ")", need or 99 end
  if Wd.facts and o.kind == "i" then
    -- how long it would take, and what it would give, against grinding mobs of your own level for as long
    local kills, secs, xp, total = 0, 0, 0, 0
    for _, m in ipairs(pool) do total = total + m.spawns end
    local rate = 0
    for _, m in ipairs(pool) do rate = rate + dropRate(o, m.k) / 100 * m.spawns / total end
    kills = math.min(MAX_KILLS, (o.need - o.have) / math.max(rate, 0.001))
    for _, m in ipairs(pool) do
      local share = kills * m.spawns / total
      secs = secs + share * killSeconds(m.lvl, me.level, m.rank)
      xp = xp + share * killXP(m.lvl, me.level, m.rank)
    end
    if kills > pool.spawns then secs = math.max(secs, pool.spawns * M.kill + (kills - pool.spawns) * M.respawn / pool.spawns) end
    xp = xp + questXP(e.id, e.level, me.level) / math.max(1, #e.objs)
    local grind = killXP(me.level, me.level, 0) / killSeconds(me.level, me.level, 0)
    if secs > M.hopeless * 60 and xp / secs < grind / 3 then
      return nil, string.format("%s would take about %d kills and %.0f minutes for %d XP (grinding gives that in %.0f)", o.label, kills, secs / 60, xp, xp / grind / 60), 99
    end
  end
  return pool
end

-- the game's messages for the objectives that moved (each once, with where it stands now)
local function announce(touched)
  if #touched == 0 then return end
  for _, o in ipairs(touched) do
    local e = touched[o]
    W.context = "UI_INFO_MESSAGE (" .. o.label .. ")"
    fire("UI_INFO_MESSAGE", 0, string.format("%s: %d/%d", o.label, math.floor(o.have + EPS), o.need))
    fire("QUEST_WATCH_UPDATE", logIndex(e.id))
  end
  fire("QUEST_LOG_UPDATE"); fire("UNIT_QUEST_LOG_CHANGED", "player")
end

-- Work on a quest's objectives here: every objective of it with a spot near the player is seen through. The mob that
-- lives at that spot is killed until the objective is done (each kill also counting for the other quests in the log
-- that want that mob); things to click or pick up are picked up. Returns how many objectives moved, and the seconds
-- it took (Wd.MODEL: kills by the mob's level and rank, slower once there are more to kill than it has spawns).
function Wd.work(id)
  local e = entry(id)
  if not e then return 0, 0 end
  local moved, secs = 0, 0
  local touched = {}
  local kinds = { kill = 0, gather = 0, talk = 0 }
  local gaveUp, notBefore   -- (what the player wouldn't take on here, and the level they would at)
  Wd.lastWork = {}   -- (what it came to, in words, for the bots' notes)
  -- (and in numbers, for the tape: each camp fought, { spawns, kills, mobs = { { lvl, rank, killed }, ... } }; the
  -- seconds that weren't kills are Wd.lastOther; what the player wouldn't fight here, Wd.lastHard = { lvl, elite })
  Wd.lastPools, Wd.lastOther, Wd.lastHard = {}, 0, nil
  -- an object used with an item looted first (Samuel's Remains): while it isn't in the bags, the item where it drops
  -- (its mob killed, or picked up), and the object does nothing. true while it's still to get. (Only with the bags
  -- modelled, inventory.lua: the add-on counts the item there)
  local function fetchFirst(o)
    local fx = o.fetch
    if not (fx and not fx.got and Wd.hooks.fetch) then return false end
    for _, sp in ipairs(fx.spots) do
      if near(sp, NEAR_OBJ) then
        local mob = sp[4] and sp[4] > 0 and fx.mobs[sp[4]]
        if mob then
          local lvl, rank = mobFacts(fx.ids[sp[4]], e.level)
          kinds.kill = kinds.kill + killSeconds(lvl, me.level, rank)
          kill(mob, lvl, rank, touched)
        else kinds.gather = kinds.gather + M.object end
        fx.got = true
        Wd.hooks.fetch(fx.item)
        moved = moved + 1
        Wd.lastWork[#Wd.lastWork + 1] = "looted " .. tostring(fx.label) .. (mob and (" from " .. mob) or "")
        break
      end
    end
    return true
  end
  -- the items an objective needs first (GetFirst.lua): the one the add-on says is next, where it says it is. true while
  -- one's still to get (the objective does nothing until then)
  local function getFirst(o)
    local e1 = o.row and o.row.first
    if not (e1 and RG and RG.MadeObjective and Wd.hooks.fetch) then return false end
    local made = RG.MadeObjective(o.row, { numFulfilled = o.have, numRequired = o.need })
    local fx = made and made.fetch
    if not fx then return false end
    for _, sp in ipairs(fx[4]) do
      if near(sp, NEAR_OBJ) then
        local k = type(sp[4]) == "number" and sp[4] > 0 and sp[4]
        if fx.who then
          kinds.talk = kinds.talk + M.talk
          for _, it in ipairs(e1.items) do
            if it.who == fx.who and (tonumber(G.GetItemCount(it[1])) or 0) < 1 then Wd.hooks.fetch(it[1]) end
          end
        else
          local n = made.need - made.have
          if k then
            local lvl, rank = mobFacts(fx[5][k], e.level)
            for _ = 1, math.min(MAX_KILLS, math.ceil(n * 100 / math.max(5, fx[6][k] or 50))) do
              kinds.kill = kinds.kill + killSeconds(lvl, me.level, rank)
              kill(fx[3][k], lvl, rank, touched)
            end
          else kinds.gather = kinds.gather + n * M.object end
          for _ = 1, n do Wd.hooks.fetch(fx[1]) end
        end
        moved = moved + 1
        Wd.lastWork[#Wd.lastWork + 1] = "got first: " .. made.label
        break
      end
    end
    return true
  end
  -- (an item somebody trades you for another, Guide.lua's RG.TRADES: handed over beside them with the other one in the
  -- bags, else nothing to do: they're no mob to fight)
  local function trade(o)
    local t = RG and RG.TRADES and RG.TRADES[id]
    if not (t and t.label == o.label) then return false end
    if (G.GetItemCount(t.item) or 0) < 1 then return true end
    for _, sp in ipairs(o.spots) do
      if near(sp, NEAR_OBJ) then
        if Wd.hooks.fetchUsed then Wd.hooks.fetchUsed(t.item) end
        kinds.talk = kinds.talk + M.talk
        progress(e, o, o.need - o.have, touched)
        moved = moved + 1
        Wd.lastWork[#Wd.lastWork + 1] = "traded " .. t.name .. " to " .. t.who
        break
      end
    end
    return true
  end
  for _, o in ipairs(e.objs) do
    if o.have < o.need and not o.inside and not trade(o) and not fetchFirst(o) and not getFirst(o) then
      local here, mobAt = #o.spots == 0, nil
      for _, sp in ipairs(o.spots) do if near(sp, NEAR_OBJ) then here, mobAt = true, sp[4] break end end
      -- (one of its mobs lives here by another objective's spots, of this quest or another in the log: The Flawless
      -- Flame's Magma Elementals drop its Heart of Flame where the data lists them for its Golem Oil, and the guide
      -- sends you to the nearest place the mob is. The world used to call that a waypoint away from the objective)
      if not here and not o.talk and (o.kind == "k" or o.kind == "i") then
        for _, e2 in ipairs(S.log) do
          for _, o2 in ipairs(e2.objs) do
            if o2 ~= o and not here then
              for _, sp in ipairs(o2.spots) do
                local name = sp[4] and sp[4] > 0 and o2.mobs and o2.mobs[sp[4]]
                if name and near(sp, NEAR_OBJ) then
                  for k, m in ipairs(o.mobs or {}) do if m == name then here, mobAt = true, k break end end
                  if here then break end
                end
              end
            end
          end
        end
        -- (or by any quest's, handed in already: the card's spot can be one the add-on learned from such a kill)
        if not here then
          local function close(sp) return near(sp, NEAR_OBJ) end
          for k, m in ipairs(o.mobs or {}) do if mobNear(m, close) then here, mobAt = true, k break end end
        end
      end
      if here then
        local k = mobAt and mobAt > 0 and o.mobs[mobAt] and mobAt or (mobAt == nil and #o.mobs > 0 and 1) or nil
        if o.talk then
          kinds.talk = kinds.talk + M.talk
          progress(e, o, o.need - o.have, touched)
        elseif k and o.kind ~= "o" and o.kind ~= "e" then
          local pool, why, at = camp(e, o, k)
          if not pool then
            -- (nothing here a player alone would fight, or not worth the hours: left, and said)
            gaveUp = gaveUp or why
            if not notBefore or (at or 99) > notBefore then notBefore = at or 99 end
          else
            local n, spent, at = 0, 0, me.level
            local names = {}
            while o.have < o.need and n < MAX_KILLS do
              n = n + 1
              -- (the camp's mobs in turn, each as often as there are of it)
              local m = pool[1]
              for _, x in ipairs(pool) do if x.killed / x.spawns < m.killed / m.spawns then m = x end end
              m.killed = m.killed + 1
              local t = killSeconds(m.lvl, me.level, m.rank)
              if n > pool.spawns then t = math.max(t, M.respawn / pool.spawns) end
              kinds.kill = kinds.kill + t; spent = spent + t
              kill(m.name, m.lvl, m.rank, touched)
            end
            if o.have < o.need then progress(e, o, o.need - o.have, touched) end   -- (MAX_KILLS in: call it done)
            for _, x in ipairs(pool) do
              if x.killed > 0 then names[#names + 1] = string.format("%d %s (level %.0f%s)", x.killed, x.name, x.lvl, (x.rank or 0) > 0 and " elite" or "") end
            end
            Wd.lastWork[#Wd.lastWork + 1] = string.format("%s, at %d%s, in %.1f min", table.concat(names, " + "), at,
              n > pool.spawns and (", " .. pool.spawns .. " spawns") or "", spent / 60)
            local pl = { spawns = pool.spawns, n = n, mobs = {} }
            for _, x in ipairs(pool) do if x.killed > 0 then pl.mobs[#pl.mobs + 1] = { x.lvl, x.rank or 0, x.killed } end end
            Wd.lastPools[#Wd.lastPools + 1] = pl
          end
        else
          local n = math.ceil(o.need - o.have - EPS)
          kinds.gather = kinds.gather + (o.kind == "e" and (e.escort and M.escort or M.event) or n * M.object)
          progress(e, o, o.need - o.have, touched)
          -- (the item looted first is used up: Samuel's Remains, buried)
          if o.fetch and o.fetch.got and Wd.hooks.fetchUsed then Wd.hooks.fetchUsed(o.fetch.item) end
        end
        if not (gaveUp and o.have < o.need) then moved = moved + 1 end
      end
    end
  end
  -- (the items got first are used up once every objective is done)
  local open = false
  for _, o in ipairs(e.objs) do if o.have < o.need then open = true end end
  for _, o in ipairs((not open and Wd.hooks.fetchUsed) and e.objs or {}) do
    for _, it in ipairs(o.row and o.row.first and o.row.first.items or {}) do
      for _ = 1, tonumber(G.GetItemCount(it[1])) or 0 do Wd.hooks.fetchUsed(it[1]) end
    end
  end
  announce(touched)
  for kind, t in pairs(kinds) do if t > 0 then Wd.spend(kind, t); secs = secs + t end end
  Wd.lastOther = kinds.gather + kinds.talk
  return moved, secs, gaveUp, notBefore
end
-- A dungeon run with a group (the Ordered Guide's dungeons, DungeonWeave.lua). names: the dungeons run (a visit can take
-- in two wings), mins: the minutes inside, ids: { [quest id] = true } the quests of it in the log, which are all done.
-- The kills (Wd.dungeons, dungeons.py: the mobs inside each dungeon): every boss and named mob (one spawn, or a boss's
-- XP multiplier) and three quarters of the rest, at most 150 an hour; their XP is the original game's for a group of
-- five of your level (140%, shared five ways), and a tenth more: what makes the run's XP an hour that of the runs the
-- add-on recorded in WoW Forever (RG.db.runs: nine of them at levels 36-41 in Uldaman, Razorfen Kraul and Scarlet
-- Monastery, 2026-12, gave 1.06 to 1.4 times this without the tenth). WoW Forever's own numbers for a kill aren't
-- published (less a kill than the original game, 50% more since 8 November 2026, and groups kill faster than 150 an
-- hour), so the hour is what's matched, not the kill. Returns the XP. (The time is the caller's: the bot waits it.)
local GROUP_SHARE, DUNGEON_TRASH, DUNGEON_CAP = 1.4 / 5 * 1.1, 0.75, 150
-- WoW Forever's own dungeons aren't in the classic database: a run's kill XP { xp, at the level, the mobs' level }, moved
-- to another level as a kill's XP moves. From the add-on's own run log (RG.db.runs, read 2026-12-30) where there is a
-- run; est: nobody's yet, a cautious guess (the runs we do have gave 0.65 to 1.6 times the formula above).
Wd.recorded = {
  ["Ruins of Lordaeron"] = { 10400, 18, 19 },     -- 11544 at 16 in 31 min, 9292 at 20 in 37
  ["City of Dalaran"] = { 16300, 32, 31 },        -- 16329 at 32 in 33 min (one run)
  ["The Drowned City"] = { 14500, 39, 37 },       -- 15936 at 39 in 66 min, 11197 at 41 in 53
  ["Excavation Site"] = { 9000, 26, 26, est = true },
  ["Krol'dok Stronghold"] = { 14000, 41, 40, est = true },
  ["Blackmaw Hold"] = { 18000, 53, 53, est = true },
}
function Wd.runDungeon(names, mins, ids)
  local list, trash = {}, 0
  for _, n in ipairs(names) do
    for _, m in ipairs((Wd.dungeons or {})[n] or {}) do
      local boss = m[3] > 1 or m[2] == 3 or m[4] <= 1
      list[#list + 1] = { lvl = m[1], rank = m[2], xpm = m[3], n = m[4], boss = boss }
      if not boss then trash = trash + m[4] * DUNGEON_TRASH end
    end
  end
  local scale = trash > 0 and math.min(1, DUNGEON_CAP * mins / 60 / trash) or 1
  local xp = 0
  for _, n in ipairs(names) do
    local r = not (Wd.dungeons or {})[n] and Wd.recorded[n]
    if r then
      local x = math.floor(r[1] * killXP(r[3], me.level, 1) / killXP(r[3], r[2], 1) + 0.5)
      if x > 0 then xp = xp + x; Wd.giveXP(x, "kill") end
    end
  end
  for _, m in ipairs(list) do
    local kills = m.boss and m.n or m.n * DUNGEON_TRASH * scale
    local x = math.floor(killXP(math.floor(m.lvl + 0.5), me.level, m.rank) * m.xpm * GROUP_SHARE * kills + 0.5)
    if x > 0 then xp = xp + x; Wd.giveXP(x, "kill") end
  end
  local touched = {}
  for _, e in ipairs(S.log) do
    if ids[e.id] then
      for _, o in ipairs(e.objs) do if o.have < o.need then progress(e, o, o.need - o.have, touched) end end
    end
  end
  announce(touched)
  return xp
end
-- Abandon a quest (the quest log's Abandon button).
function Wd.abandon(id)
  if not entry(id) then return false end
  removeFromLog(id)
  fire("QUEST_REMOVED", id)
  fire("QUEST_LOG_UPDATE"); fire("UNIT_QUEST_LOG_CHANGED", "player")
  return true
end

-- Collect `need` of an item that isn't a quest in the log yet (a quest taken by handing its items in: Salve via
-- Hunting), from the mobs of the add-on's own objective entry `o` ({kind, label, mobs, spots, mob IDs, item, drop %}):
-- the kills it takes at the drop rate, each counting for the quests in the log as any kill does. Returns the seconds.
function Wd.farm(o, need, qlevel)
  local name, npc = o[3] and o[3][1], o[5] and o[5][1]
  if not name then Wd.spend("gather", need * M.object); return need * M.object end
  local lvl, rank, spawns = mobFacts(npc, qlevel)
  local pct = dropRate({ chances = o[7], ids = o[5] or {}, each = o[9] }, 1)
  local touched, secs = {}, 0
  for n = 1, math.min(MAX_KILLS, math.ceil(need * 100 / pct - EPS)) do
    local t = killSeconds(lvl, me.level, rank)
    if spawns and n > spawns then t = math.max(t, M.respawn / spawns) end
    secs = secs + t
    kill(name, lvl, rank, touched)
  end
  announce(touched)
  Wd.spend("kill", secs)
  return secs
end

-- Buy what a quest asks you to bring (the card's "Buy 10 Zesty Clam Meat at the auction house", "Buy Soothing Spices
-- from Christoph Jeffcoat"), where the card says: the item objectives named in `what` are done. Returns how many moved.
function Wd.buy(id, what)
  local e = entry(id)
  if not e or not what then return 0 end
  local moved = 0
  -- (what somebody trades you a quest's item for: into the bags, the objective comes with the trade)
  local t = RG and RG.TRADES and RG.TRADES[id]
  if t and what:find(t.name, 1, true) and Wd.hooks.fetch then Wd.hooks.fetch(t.item); fire("BAG_UPDATE_DELAYED"); return 1 end
  for _, o in ipairs(e.objs) do
    if o.kind == "i" and o.have < o.need and what:find(o.label, 1, true) then
      if Wd.hooks.objective then Wd.hooks.objective(e, o, o.need - o.have) end
      o.have = o.need
      moved = moved + 1
      W.context = "UI_INFO_MESSAGE (" .. o.label .. ")"
      fire("UI_INFO_MESSAGE", 0, string.format("%s: %d/%d", o.label, o.have, o.need))
      fire("QUEST_WATCH_UPDATE", logIndex(id))
      fire("QUEST_LOG_UPDATE"); fire("UNIT_QUEST_LOG_CHANGED", "player")
    end
  end
  return moved
end

-- Hand in at the finisher: QUEST_PROGRESS, then QUEST_COMPLETE (the add-on may click through on its own).
function Wd.handIn(id)
  local e, d = entry(id), Q[id]
  if not e then return false, "not in the quest log" end
  if not complete(e) then return false, "not complete" end
  if d and d.e and not near(d.e, NEAR_NPC) then return false, "not at the finisher" end
  S.dialog = { id = id, stage = "progress" }
  W.context = "QUEST_PROGRESS (" .. tostring(e.title) .. ")"
  fire("QUEST_PROGRESS")
  if S.dialog and S.dialog.stage == "progress" then G.CompleteQuest() end
  -- the reward window is open: give the add-on a moment (it may be waiting for the rewards' item data)
  if S.dialog and S.dialog.stage == "complete" and not S.dialog.rewarded then W.step(1.5, 10) end
  if S.dialog and S.dialog.stage == "complete" and not S.dialog.rewarded then
    S.dialog.botPicked = true
    G.GetQuestReward(Wd.hooks.pickReward and Wd.hooks.pickReward(id) or 1)
  elseif S.dialog and S.dialog.rewarded then S.stats.autoHandedIn = S.stats.autoHandedIn + 1 end
  S.dialog = nil
  fire("QUEST_FINISHED")
  return S.done[id] == true, "the quest window didn't hand it in"
end

-- the spot of a quest's first unfinished objective (the world's own knowledge, for when the guide gives none)
function Wd.objectiveSpot(id)
  local e = entry(id)
  if not e then return nil end
  for _, o in ipairs(e.objs) do
    if o.have < o.need and o.spots[1] then return o.spots[1] end
  end
end

-- ---------------------------------------------------------------------------
-- The game's functions, answered from the world
-- ---------------------------------------------------------------------------
function Wd.install(w)
  W, G, me = w, w.G, w.me
  S.map = me.map
  Tr.install(Wd, M, me)
  local A = W.apis
  -- the taxi map: the flight paths learned so far (travel.lua), by the game's names for them
  local function taxiNodes()
    local out = {}
    for i, name in ipairs(Tr.knownNames()) do out[i] = { name = name, state = 1, nodeID = i } end
    return out
  end
  if A.C_TaxiMap then A.C_TaxiMap.GetAllTaxiNodes = function() return taxiNodes() end end
  G.NumTaxiNodes = function() return #Tr.knownNames() end
  G.TaxiNodeName = function(i) return Tr.knownNames()[i] end
  G.TaxiNodeGetType = function(i) return Tr.knownNames()[i] and "REACHABLE" or "NONE" end
  local QL = A.C_QuestLog
  local function info(i)
    local e = S.log[i]
    if not e then return nil end
    return { title = e.title, questID = e.id, level = e.level, isHeader = false, suggestedGroup = 0, isComplete = complete(e) and 1 or nil,
      frequency = 0, isTask = false, isHidden = false, isOnMap = true, hasLocalPOI = false, isCollapsed = false, startEvent = false }
  end
  local function objectives(id)
    local e = entry(id)
    if not e then return {} end
    local out = {}
    for _, o in ipairs(e.objs) do
      local t = o.kind == "k" and (o.label .. " slain") or o.label
      local have = math.floor(o.have + EPS)   -- (a drop's share of an item isn't an item yet)
      -- (someone to talk to, "t", is a creature to the game)
      out[#out + 1] = { text = string.format("%s: %d/%d", t, have, o.need), type = (o.kind == "k" or o.kind == "t") and "monster" or o.kind == "i" and "item" or o.kind == "e" and "event" or "object",
        finished = o.have >= o.need, numFulfilled = have, numRequired = o.need }
    end
    return out
  end
  -- S.collapsed: the whole log under one zone header you've collapsed (the game then lists only the header)
  QL.GetNumQuestLogEntries = function() if S.collapsed then return 1, #S.log end return #S.log, #S.log end
  QL.GetInfo = function(i)
    if S.collapsed then return i == 1 and { title = "Winterspring", isHeader = true, isCollapsed = true } or nil end
    return info(i)
  end
  QL.IsComplete = function(id) local e = entry(id); return e and complete(e) or false end
  QL.IsOnQuest = function(id) return entry(id) ~= nil end
  QL.GetQuestObjectives = objectives
  -- the quest log's selected entry, and its text (the objectives summary: made up from the objectives here)
  G.SelectQuestLogEntry = function(i) S.selected = i end
  G.GetQuestLogSelection = function() return S.selected or 0 end
  G.GetQuestLogQuestText = function(i)
    local e = S.log[i or S.selected or 0]
    if not e then return "", "" end
    local what = {}
    for _, o in ipairs(e.objs) do what[#what + 1] = o.need .. " " .. o.label end
    return "The story of " .. e.title .. ".", "Bring back " .. table.concat(what, " and ") .. " for " .. e.title .. "."
  end
  QL.IsQuestFlaggedCompleted = function(id) return S.done[id] == true end
  QL.GetAllCompletedQuestIDs = function() local t = {}; for id in pairs(S.done) do t[#t + 1] = id end table.sort(t) return t end
  QL.GetTitleForQuestID = function(id) local d = Q and Q[id]; return d and d.n end
  QL.GetLogIndexForQuestID = function(id) return logIndex(id) end
  QL.GetQuestIDForLogIndex = function(i) return S.log[i] and S.log[i].id end
  QL.RequestLoadQuestByID = function(id) G.C_Timer.After(0, function() fire("QUEST_DATA_LOAD_RESULT", id, true) end) end
  QL.IsRepeatableQuest = function() return false end
  QL.GetMaxNumQuestsCanAccept = function() return MAX_LOG end
  QL.GetQuestTagInfo = function() return nil end
  QL.GetNextWaypoint = function() return nil end
  -- the older quest log functions
  G.GetNumQuestLogEntries = function() return #S.log, #S.log end
  G.GetQuestLogTitle = function(i)
    local e = S.log[i]
    if not e then return nil end
    return e.title, e.level, 0, false, false, complete(e) and 1 or nil, 0, e.id
  end
  G.GetQuestLogIndexByID = logIndex
  G.IsQuestComplete = function(id) local e = entry(id); return e and complete(e) or false end
  G.IsUnitOnQuest = function() return false end
  G.GetQuestsCompleted = function(t) t = t or {}; for id in pairs(S.done) do t[id] = true end return t end
  G.GetNumQuestLeaderBoards = function(i) local e = S.log[i or 0]; return e and #e.objs or 0 end
  G.GetQuestLogLeaderBoard = function(j, i)
    local e = S.log[i or 0]
    local o = e and e.objs[j]
    if not o then return nil end
    return string.format("%s: %d/%d", o.label, math.floor(o.have + EPS), o.need), (o.kind == "k" or o.kind == "t") and "monster" or o.kind == "i" and "item" or o.kind == "e" and "event" or "object", o.have >= o.need
  end
  -- the quest window (talking to a giver or finisher)
  G.GetQuestID = function() return S.dialog and S.dialog.id or 0 end
  G.GetTitleText = function() local d = S.dialog and Q[S.dialog.id]; return d and d.n or "" end
  G.AcceptQuest = function()
    local dlg = S.dialog
    if not (dlg and dlg.stage == "detail") then return end
    dlg.accepted = true
    if Wd.canAccept(dlg.id) then addToLog(dlg.id) end
  end
  G.DeclineQuest = function() S.dialog = nil end
  G.IsQuestCompletable = function() local e = S.dialog and entry(S.dialog.id); return e and complete(e) or false end
  G.CompleteQuest = function()
    local dlg = S.dialog
    if not (dlg and dlg.stage == "progress") then return end
    dlg.stage = "complete"
    if Wd.hooks.rewardWindow then Wd.hooks.rewardWindow(dlg.id) end
    W.context = "QUEST_COMPLETE"
    fire("QUEST_COMPLETE")
  end
  G.GetQuestReward = function(choice)
    local dlg = S.dialog
    if not (dlg and dlg.stage == "complete") or dlg.rewarded then return end
    -- with reward choices, the game won't hand in until one is picked
    local n = G.GetNumQuestChoices()
    if n > 1 and not (tonumber(choice) and choice >= 1 and choice <= n) then return end
    dlg.rewarded = true
    dlg.pickedBy = dlg.botPicked and "bot" or "add-on"
    turnIn(dlg.id, tonumber(choice))
  end
  G.GetNumQuestChoices = function() return 0 end
  G.GetNumQuestRewards = function() return 0 end
  G.GetQuestMoneyToGet = function() return 0 end
  G.QuestGetAutoAccept = function() return false end
  G.CloseQuest = function() S.dialog = nil end
  -- the character
  G.UnitXP = function(u) return (u == "player") and S.xp or 0 end
  G.UnitXPMax = function(u) return (u == "player") and (XPMAX[me.level] or 0) or 0 end
  G.GetMoney = function() return S.money end
  G.GetZoneText = function() return mapName(S.map) end
  G.GetRealZoneText = G.GetZoneText
  G.GetMinimapZoneText = G.GetZoneText
  -- maps: every zone is ZONE_YARDS big and its own "continent" (the real layout isn't in the repo)
  local CM = A.C_Map
  CM.GetBestMapForUnit = function(u) if u == "player" then return S.map end end
  CM.GetPlayerMapPosition = function(m, u) if u == "player" and m == S.map then return G.CreateVector2D(S.x, S.y) end end
  CM.GetWorldPosFromMapPos = function(m, pos)
    if not (m and pos) then return nil end
    local c, wx, wy = worldPos(m, pos.x, pos.y)
    if c then return c, G.CreateVector2D(wx, wy) end
    return m, G.CreateVector2D(pos.x * ZONE_YARDS[1], pos.y * ZONE_YARDS[2])
  end
  CM.GetMapInfo = function(m)
    if not m then return nil end
    local md = Wd.mapsData and Wd.mapsData.maps[m]
    if md then return { mapID = m, name = md[1], parentMapID = md[2], mapType = md[3] } end
    if m == 1414 or m == 1415 or m == 947 then return { mapID = m, name = m == 1415 and "Eastern Kingdoms" or "Kalimdor", mapType = 2, parentMapID = 947 } end
    return { mapID = m, name = mapName(m), mapType = 3, parentMapID = 1414 }
  end
  CM.SetUserWaypoint = function(p) S.waypoint = p end
  CM.GetUserWaypoint = function() return S.waypoint end
  CM.HasUserWaypoint = function() return S.waypoint ~= nil end
  CM.ClearUserWaypoint = function() S.waypoint = nil end
end

-- Once the add-on has loaded: its quest data and zone names.
function Wd.attach(rg)
  RG = rg
  Q = RG.QDATA or {}
  for z, m in pairs(RG.ZONE_MAPS or {}) do zoneName[m] = z end
  for m, z in pairs({ [1454] = "Orgrimmar", [1456] = "Thunder Bluff", [1458] = "Undercity", [1453] = "Stormwind City", [1455] = "Ironforge", [1457] = "Darnassus" }) do zoneName[m] = z end
  Tr.attach(RG.FLIGHTS)
end
function Wd.quest(id) return Q[id] end

-- What the game's servers keep across a /reload (quests done, the log, level, place, money, the map pin).
function Wd.snapshot()
  local done = {}
  for id in pairs(S.done) do done[#done + 1] = id end
  local wp = S.waypoint and { m = S.waypoint.uiMapID, x = S.waypoint.position and S.waypoint.position.x, y = S.waypoint.position and S.waypoint.position.y }
  return { done = done, log = S.log, xp = S.xp, level = me.level, map = S.map, x = S.x, y = S.y, money = S.money, waypoint = wp }
end
function Wd.restore(t)
  if not t then return end
  S.done = {}
  for _, id in ipairs(t.done or {}) do S.done[id] = true end
  S.log = t.log or {}
  for _, e in ipairs(S.log) do for _, o in ipairs(e.objs or {}) do o.mobs, o.spots, o.ids = o.mobs or {}, o.spots or {}, o.ids or {} end end
  S.xp, me.level, S.money = t.xp or 0, t.level or me.level, t.money or 0
  S.map, S.x, S.y = t.map or S.map, t.x or S.x, t.y or S.y
  if t.waypoint and t.waypoint.m then S.waypoint = G.UiMapPoint.CreateFromCoordinates(t.waypoint.m, t.waypoint.x, t.waypoint.y) end
end

return Wd
