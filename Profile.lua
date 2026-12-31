-- Waypath+ profile: picks the class, race, route and profession data for the
-- character you're playing and merges it into the tables the rest of the
-- add-on reads (RG.GUIDE, RG.ROUTE, RG.STEPS, RG.TRAVEL, ...).
--
-- Classes and races without their own data yet fall back to the Paladin and
-- Undead data, so nothing breaks while the rest are being written.
local _, RG = ...

local FALLBACK_CLASS, FALLBACK_RACE = "PALADIN", "Scourge"
local HORDE_RACES = { Orc = true, Scourge = true, Undead = true, Tauren = true, Troll = true, Skyborne = true }

local function token(fn)
  if not fn then return nil end
  local ok, _, t = pcall(fn, "player")
  if ok and type(t) == "string" and not (RG.IsSecret and RG.IsSecret(t)) then return t end
end

local classToken = token(UnitClass)
local raceToken = token(UnitRace)
local skyborne = raceToken and raceToken:find("Sky") and true or false
if skyborne then raceToken = "Skyborne" end
local factionNow = UnitFactionGroup and select(1, pcall(UnitFactionGroup, "player")) and UnitFactionGroup("player")
local faction = (factionNow == "Alliance" or factionNow == "Horde") and factionNow
  or ((raceToken and not HORDE_RACES[raceToken]) and "Alliance" or "Horde")

local C = RG.CLASSES[classToken or ""] or RG.CLASSES[FALLBACK_CLASS]
if raceToken == "Undead" then raceToken = "Scourge" end
-- Skyborne exist on both sides: the Alliance ones have their own race entry
if skyborne and faction == "Alliance" then raceToken = "SkyborneA" end
local R = RG.RACES[raceToken or ""] or RG.RACES[faction == "Alliance" and "Human" or FALLBACK_RACE]
local H = RG.ROUTES[faction] or RG.ROUTES.Horde

RG.PLAYER_CLASS = classToken or FALLBACK_CLASS
RG.PLAYER_RACE = raceToken or FALLBACK_RACE
RG.PLAYER_FACTION = faction
RG.ActiveClass, RG.ActiveRace, RG.ActiveRoute = C, R, H
-- true when this class or race has data of its own (not the fallback)
RG.ClassSupported = classToken ~= nil and RG.CLASSES[classToken] ~= nil
RG.RaceSupported = raceToken ~= nil and RG.RACES[raceToken] ~= nil

function RG.IsClass(t) return RG.PLAYER_CLASS == t end

-- Quest data (Objectives.lua) marks race- and class-only quests with letters.
local RACE_LETTER = { Orc = "O", Scourge = "U", Tauren = "T", Troll = "R", Skyborne = "S",
  Human = "H", Dwarf = "D", NightElf = "N", Gnome = "G", SkyborneA = "A" }
local CLASS_LETTER = { WARRIOR = "W", PALADIN = "P", HUNTER = "H", ROGUE = "R", PRIEST = "I", SHAMAN = "S", MAGE = "M", WARLOCK = "L", DRUID = "D" }
RG.RACE_LETTER = RACE_LETTER[RG.PLAYER_RACE] or ((RG.PLAYER_RACE or ""):find("Sky") and "S") or (faction == "Alliance" and "H") or "?"
RG.CLASS_LETTER = CLASS_LETTER[RG.PLAYER_CLASS] or "?"
-- Can this character take the quest? (race and class only; level and prerequisites are checked elsewhere)
-- A PvP quest (battlegrounds, capturing the Eastern Plaguelands' towers) is nobody's: Waypath+ is a leveling guide, and
-- these can't be done alone or at a time of your choosing. They're in no plan, route or list.
function RG.QuestForMe(d)
  if not d then return false end
  if d.pvp then return false end
  if d.ra and not d.ra:find(RG.RACE_LETTER, 1, true) then return false end
  if d.cl and not d.cl:find(RG.CLASS_LETTER, 1, true) then return false end
  return true
end

-- Why the giver won't offer you this quest yet, or nil when it will (race and class are QuestForMe's; done and
-- in-your-log are the caller's). The second value is true when it never will (a later step or the other branch
-- is taken, you're past its level, it needs a profession you don't have).
--   isDone(id), inLog(id): optional; the callers that already know pass their own
local SKILL_NAME = { [129] = "First Aid", [164] = "Blacksmithing", [165] = "Leatherworking", [171] = "Alchemy", [182] = "Herbalism",
  [185] = "Cooking", [186] = "Mining", [197] = "Tailoring", [202] = "Engineering", [333] = "Enchanting", [356] = "Fishing", [393] = "Skinning" }
local function qname(id) local d = RG.QDATA and RG.QDATA[id]; return (d and d.n) or "an earlier quest" end
local function repOf(faction)
  if C_Reputation and C_Reputation.GetFactionDataByID then
    local ok, f = pcall(C_Reputation.GetFactionDataByID, faction)
    if ok and type(f) == "table" and f.currentStanding then return f.currentStanding end
  end
  if GetFactionInfoByID then
    local ok, name, _, _, _, _, value = pcall(GetFactionInfoByID, faction)
    if ok and name and type(value) == "number" then return value, name end
  end
end
-- A faction's standing by its name (WoW Forever's new factions have no ID in the quest data: Barkskin Burrow). The game
-- only lists the factions under expanded headers of the reputation panel, so one found once is remembered by its ID and
-- read by that afterwards. nil when it can't be read (not met yet, or under a collapsed header the first time).
local repMemo, repMemoT = {}, nil
local repByNameNow
local function repByName(name)
  -- (asked for each such quest on every refresh: one answer per frame)
  local now = GetTime and GetTime() or 0
  if now ~= repMemoT then repMemo, repMemoT = {}, now end
  local m = repMemo[name]
  if m == nil then m = repByNameNow(name) or false; repMemo[name] = m end
  return m or nil
end
repByNameNow = function(name)
  local ids = RG.db and RG.db.factionIds
  local id = ids and ids[name]
  if id then
    local v = repOf(id)
    if v then return v end
  end
  local get = C_Reputation and C_Reputation.GetFactionDataByIndex
  local num = (C_Reputation and C_Reputation.GetNumFactions) or GetNumFactions
  if not num then return nil end
  local okN, n = pcall(num)
  if not okN or type(n) ~= "number" then return nil end
  for i = 1, n do
    local fname, value, fid
    if get then
      local ok, f = pcall(get, i)
      if ok and type(f) == "table" then fname, value, fid = f.name, f.currentStanding, f.factionID end
    elseif GetFactionInfo then
      local ok, a, _, _, _, _, v, _, _, _, _, _, _, fi = pcall(GetFactionInfo, i)
      if ok then fname, value, fid = a, v, fi end
    end
    if fname == name and type(value) == "number" then
      if fid and RG.db then RG.db.factionIds = RG.db.factionIds or {}; RG.db.factionIds[name] = fid end
      return value
    end
  end
  return nil
end
local function knows(spell)
  if IsPlayerSpell then local ok, v = pcall(IsPlayerSpell, spell); if ok and v ~= nil then return v end end
  if IsSpellKnown then local ok, v = pcall(IsSpellKnown, spell); if ok and v ~= nil then return v end end
end
-- profession names are English here: only judge them on an English client that lists its skills
local function skillsReadable()
  local loc = GetLocale and GetLocale() or "enUS"
  if loc ~= "enUS" and loc ~= "enGB" then return false end
  return RG.Professions and next(RG.Professions()) ~= nil
end
-- quick: only whether it is blocked (true), without building the reason (the nearby-quests search asks this of hundreds of quests)
local function why(quick, a, b) if quick then return true end return b ~= nil and (a .. b) or a end
local function takenBy(q, isDone, inLog) return isDone(q) or inLog(q) end
local function alwaysNo() return false end
local function onQuest(q) return C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(q) or false end
-- Has this quest been handed in? The game's flag, and the ones you handed in this session: the flag can lag a moment
-- behind QUEST_TURNED_IN, and the quest that follows (offered by the same NPC straight away) must count as open by then
local turnedIn = {}
local flagged   -- (the game's own check, looked up once: this is asked thousands of times a refresh)
function RG.QuestDone(id)
  if turnedIn[id] then return true end
  if flagged == nil then flagged = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted or false end
  return flagged and flagged(id) and true or false
end
-- When you handed a quest in this session (GetTime), or nil: the guide follows a storyline you're in (Guide.lua)
function RG.TurnedInAt(id) local t = turnedIn[id]; return type(t) == "number" and t or nil end
if CreateFrame then   -- (the offline audit loads this file without the game's frames)
  local f = CreateFrame("Frame")
  pcall(f.RegisterEvent, f, "QUEST_TURNED_IN")
  -- (and the kept answers are asked again from here on: one worked out earlier in this same event, by a handler that
  -- ran before this one, didn't count the quest as done yet)
  f:SetScript("OnEvent", function(_, _, qid)
    if qid then turnedIn[qid] = GetTime and GetTime() or true; if RG.Touch then RG.Touch() end end
  end)
end
-- Are a bring-items quest's items (d.bi = {{item, how many}, ...}) all in your bags?
function RG.HasBringItems(d)
  local count = (C_Item and C_Item.GetItemCount) or GetItemCount
  if not (d and d.bi and count) then return false end
  for _, b in ipairs(d.bi) do
    local ok, n = pcall(count, b[1])
    if not ok or (n or 0) < (b[2] or 1) then return false end
  end
  return true
end
-- Do a bring-items quest's items drop somewhere the data knows (Salve via Hunting: Corrupted Soul Shards from Felwood's
-- oozes and owls)? Then the guide has you collect them, and the quest waits for that like any other.
-- Returns the item objectives (d.o entries), one per item, or nil.
function RG.BringFarmable(d)
  if not (d and d.bi and d.o) then return nil end
  local out = {}
  for _, b in ipairs(d.bi) do
    local found
    for _, o in ipairs(d.o) do if o[1] == "i" and o[6] == b[1] and o[4] and #o[4] > 0 then found = o break end end
    if not found then return nil end
    out[#out + 1] = { o = found, item = b[1], need = b[2] or 1 }
  end
  return out
end
-- A world event's quest (Objectives.lua's ho: the Lunar Festival's Elders, Midsummer, the Darkmoon Faire...): is its
-- event on now? The card game knows each holiday's dates and quests; the game's calendar names the rest.
local evOf
local function eventOn(id, d)
  if not evOf then
    evOf = {}
    for _, h in ipairs(RG.ARCADE_HOLIDAYS or {}) do
      for _, q in ipairs(h.holiday and h.holiday.quests or {}) do evOf[q] = h end
    end
  end
  local h = evOf[id]
  if not h then
    for _, x in ipairs(RG.ARCADE_HOLIDAYS or {}) do if x[1]:find(d.ho, 1, true) then h = x break end end
  end
  if h and RG.ArcadeHolidayActive then
    local ok, on = pcall(RG.ArcadeHolidayActive, h)
    if ok and on then return true end
  end
  return RG.CalendarHas and RG.CalendarHas(h and h[1] or d.ho) or false
end
RG.QuestEventOn = eventOn
-- The Ordered Guide's own rules. Each was measured with the route bot before it went in (tools/harness/README.md,
-- "Trying a route idea"; the numbers are in tools/sources/BACKLOG.md): together they took its eight characters from
-- 178 hours to 60 to 143 on the bot's clock (2026-12-03), with the zone windows that fit, 137 (2026-12-04), and with
-- Mount Hyjal first from 57, 136 (2026-12-06). With the dungeons, the slowest zones left out, the quests not worth
-- their time judged again and never a level of killing for XP, sixteen characters went from 136.6 hours to 129.0
-- (2026-12-07; all sixteen faster). /wp try changes one for a character (Guide.lua), a harness flag for a run.
--   wide           the guide plans the whole zone of its route entry at once, as Zone Quests does
--   sameMob        an objective waits for a quest to pick up close by that wants the same mob
--   stay = N       the zone you're working on stays in the running N levels past its range while its quests are in
--                  your log
--   gate = N       a quest more than N levels above you waits
--   soloElite = N  an elite quest waits until you're N levels above it. On at 1 (the user, 2026-12-30; 3 before): with
--                  raids out, Rallying Cry of the Dragonslayer and Warchief's Blessing / Might of Stormwind reach
--                  every capital, for any level as far as known. The bot's sixteen characters are 60 in 0.5 hours less
--                  of about 115, and in 0.4 more when nobody has the buffs (tools/harness/README.md, "World buffs")
--   leave          the quests of Routes/NotWorth.lua are left out: they cost the route more time than they give
--   fit            the guide goes to a zone at the levels its own quests suit (Smart.lua RG.FIT_WINDOWS), not its
--                  route window's (true: every zone there; a set of zone names: those)
--   focus          the guide makes for Riverglades from level 38 and Mount Hyjal from 57, and stays while they have
--                  something to do now, whatever the zone ranking says (Smart.lua RG.FOCUS): the best zones of
--                  their levels (the user), and with Mount Hyjal a run no longer ends hours apart for a little XP
--                  more or less on the way
--   reach          with nothing to do now in any zone of your level, the guide goes to a zone outside its levels
--                  that has quests you can take, never to "kill for XP until the next level": the route has more
--                  quests than a character needs (the user, 2026-12-07; Smart.lua RG.SmartEntry)
--   slow           the slowest zones of the route are left out (Smart.lua RG.ZONES_LEFT: a level there takes far
--                  longer than in the other zones of its levels, most of it on the road)
--   early = N      a quest held for later (gate, soloElite) is picked up at a giver the plan goes to anyway when it
--                  opens within N levels; doing it still waits
--   dungeons       the dungeons worth running for your side (DungeonWeave.lua, RG.WEAVE): their quests are collected
--                  on the way and the guide sends you to run each at its level. On (the user, 2026-12-07): with it
--                  the bot's sixteen characters are 60 in 1.6 hours less (Alliance) and 3.6 less (Horde) of about
--                  137, a group found in ten minutes every time. A dungeon is skipped for good on its Run step, or
--                  all of them in Settings (Guide, "Dungeons in the guide": it warns what that costs,
--                  RG.SetGuideDungeons in DungeonWeave.lua) or with /wp try dungeons off
--   visit          a trip out of the zone waits for the visit (Smart.lua RG.TripWaits): a hand-in or an objective in
--                  another zone that the guide is going to anyway (a zone of the route in its levels, with work of
--                  its own now) isn't a trip of its own, it's done when the guide is there. The step's line says
--                  "on your visit to ...". visit = N: also a zone whose levels begin within N levels. Off: being
--                  measured (the user, 2026-12-07: weave a quest's steps in where the guide goes anyway, don't leave
--                  the quest out; tools/harness/README.md, "Weaving trips in")
--   errand = N     what your log has in a capital is done when you pass it (Smart.lua RG.ErrandWaits): a hand-in in
--                  Orgrimmar, Undercity or Thunder Bluff, of any quest in your log, goes to the front of the plan
--                  when you're in the city or the way to the guide's zone leaves from its flight master or zeppelin
--                  tower; one of the zone's own waits for that for N levels before it is a trip of its own (0: it
--                  doesn't wait). And your class quests that the route's steps don't carry are the plan's too:
--                  picked up where it goes, their steps done like the zone's own, not a line beside the route. Off:
--                  being measured, with visit
--   list           the guide's zones come from a list planned beforehand for your race and class (Routes/ZoneLists.lua,
--                  Smart.lua RG.ListZone; tools/harness/weave/zones.py plans one from a bot's run), not from the zone
--                  ranking: the plan is the list's zone, with the plan's quests you can take there and every quest of
--                  your log that has something there, and nothing takes you out of it but a class quest or a full
--                  log: a hand-in or an objective elsewhere is done when the list comes to that zone. The ranking
--                  still picks while the list waits for a level, past its end, for a character who has outgrown it
--                  (rested XP) and for one with no list. On (the user, 2026-12-08): the bot's sixteen characters are
--                  60 in 12 to 14 hours less of about 129 (tools/harness/README.md, "Zone by zone"). Not followed
--                  with the dungeons off: the ranking is faster then (Smart.lua listUsed)
--   ripe           a quest of the list's plan at or below your level isn't held back for the level the plan took
--                  it or worked on it at (RG.ZONE_LIST.at / .work, Guide.lua): waiting only makes it greyer. The
--                  Undead's plan held Proving Allegiance (level 12) and The Prodigal Lich Returns until 30, though
--                  Gunther gives them where the guide goes at 13 to 15 (the user, 2026-12-18)
--   here = N       on the list, such a quest whose giver, objective or hand-in is within N yards of you is planned
--                  though the list's zone is another (Guide.lua buildTasks): you're there. Gunther's island in
--                  Tirisfal: Return the Book handed in, Proving Allegiance taken and done, The Prodigal Lich Returns
--                  taken (the user, 2026-12-18). With ripe's rule. On at 200 (the user's call, 2026-12-19): the bot's
--                  sixteen characters are 60 in 0.24 hours more of about 115, each within the runs' own noise
--   danger         a quest ready in your log whose hand-in is among mobs well above you waits for the level written
--                  for it (RG.HAND_IN_LATER, RG.HandInWaits): The Hidden Niche, handed in in Fenris Keep beside Thule
--                  Ravenclaw (elite, 24), waits until 21. On (the user, 2026-12-19)
--   extra = N      a quest you took that the guide leaves out (RG.QuestOffPlan: on the list, not one of its plan's;
--                  off it, one not worth it) is done only where each of its steps is within N yards of a stop the plan
--                  makes anyway, and marked "extra" there; one with a step farther off is left out, "not worth it"
--                  under Also in your log (Guide.lua buildTasks). One ready to hand in is handed in. On at 200 (the
--                  user's pick, 2026-12-20). The bot takes only the guide's quests, so its runs don't measure it
--   jump           the list, moving on to a zone its plan came to RG.LIST_DROP levels or more below you, goes on to
--                  the place its plan was at your level (Smart.lua listOn) instead of being given up for good. Left
--                  on the Barrens (planned for 15) until 22, an Undead Priest's list moved on to Undercity (18) and
--                  was dropped: the ranking sent it back to the Barrens (the user, 2026-12-20). Off: given up, as before
--   catchup = N    on the list, N levels or more past the level its plan came to the stop you're on, the guide catches
--                  up there by itself (PlanView.lua): what later stops, dungeons and class quests need stays, the rest
--                  goes, once a stop, with Undo. An Undead Priest at 26 on the Barrens stop planned for 20, three
--                  dungeons later and the offer closed, was still sent across it for a cloak (the user's pick,
--                  2026-12-22). The bot follows its plan's levels, so its runs seldom come to it
--   rare = N, late = N, early = N   tried and not worth having on (off)
RG.TRY_DEFAULT = { wide = true, sameMob = true, stay = 3, gate = 4, soloElite = 1, leave = true, fit = true, focus = true, dungeons = true,
  reach = true, slow = true, list = true, here = 200, danger = true, extra = 200, jump = true, catchup = 4 }
RG.TRY = RG.TRY or {}
for k, v in pairs(RG.TRY_DEFAULT) do if RG.TRY[k] == nil then RG.TRY[k] = v end end
-- Leaving a quest for later, or out, is the Ordered Guide's alone: it's the quickest route to 60 and needn't do
-- everything. Zone Quests, your quest log and a dungeon's own lists go for every quest (the user's call, 2026-12-03).
-- A quest that is only in a dungeon's list isn't the guide's to hold back either (one of the guide's own steps or a
-- class quest is, even when a dungeon lists it too).
local stepQuest
local function forGuide(id)
  if RG.TrackerView and RG.TrackerView() ~= "guide" then return false end
  if not (RG.IsDungeonQuest and RG.IsDungeonQuest(id)) then return true end
  local d = RG.QDATA and RG.QDATA[id]
  if d and d.cq then return true end
  if not stepQuest then
    local t = {}
    for _, steps in pairs(RG.STEP_QUESTS or {}) do
      for _, ids in pairs(steps) do for _, q in ipairs(ids) do t[q] = true end end
    end
    if next(t) == nil then return false end   -- (asked before the route is built: not kept)
    stepQuest = t
  end
  return stepQuest[id] == true
end
-- A quest to leave for later: more than TRY.gate levels above you (its mobs are slow to kill and quick to kill you), or
-- an elite one while you're less than TRY.soloElite levels above it (alone, that's a group's fight). Returns the level
-- to come back at, or nil.
function RG.QuestForLater(id, level)
  local t = RG.TRY
  if not (t.gate or t.soloElite) or not forGuide(id) then return nil end
  local lvl = UnitLevel("player") or 1
  level = level or (RG.QDATA and RG.QDATA[id] and RG.QDATA[id].l) or 0
  if level <= 0 then return nil end
  if t.gate and level > lvl + t.gate then return level - t.gate end
  if t.soloElite then
    local n = RG.QNOTE and RG.QNOTE[id]
    if n and n.g and n.g:find("e", 1, true) and lvl < level + t.soloElite then return level + t.soloElite end
  end
  return nil
end
-- A quest ready in your log whose hand-in is among mobs well above you: the level to hand it in at, checked against the
-- mobs there (Polestar's forever-db levels). Written by hand: worked out from the levels of other quests' kill spots
-- near each hand-in, 450 of 2648 quests waited at a level above their own (towns hold kill spots too), and of the 101
-- handed in at an object 6 did, 5 of them wrongly (Myzrael, there only once summoned; an event's summon; a rare; a drop
-- quest's level above its mobs'). The add-on has no mob levels of its own.
--   461 The Hidden Niche: a Dusty Shelf in Fenris Keep, beside Thule Ravenclaw (elite, 24), among Rot Hide gnolls of
--       18-19; the guide sent a 16 there (the user, 2026-12-19). At 21, with Assault on Fenris Isle's quests near.
RG.HAND_IN_LATER = { [461] = 21 }
-- The level to come back at, or nil (TRY.danger; the Ordered Guide's alone).
function RG.HandInWaits(id)
  local at = RG.TRY.danger and id and RG.HAND_IN_LATER[id]
  if not at or not forGuide(id) then return nil end
  return (UnitLevel("player") or 1) < at and at or nil
end
-- A quest the Ordered Guide leaves out, and with it what follows it. TRY.leave is true for the measured list
-- (Routes/NotWorth.lua, RG.NOT_WORTH: the quests that cost its route more time than their XP is worth by the bot's own
-- runs, tools/routes/worth.py), or a list of the harness's own ({ [quest id] = true }). A quest of the measured list
-- that rewards something in your gear guide is kept, with its chain (the bot only counts XP), and so is one of your
-- race's planned order of zones. One you took yourself
-- isn't left out by this: TRY.extra decides about it (RG.QuestOffPlan).
local keepRoot, keepAt
local gearQ, gearAt
-- A quest the Ordered Guide wouldn't have had you take, for TRY.extra (Guide.lua buildTasks): following the planned
-- order of zones, one that isn't the list's plan's (RG.ListKeep, with every class quest); without the list, one left
-- out as not worth it (RG.QuestLeftOut). Not one that rewards something in your gear guide, nor one the plan's quests
-- need: one a quest of the plan follows on from (however far down its chain), or one that gives what a quest of the
-- plan in your log asks for (Finding the Antidote's antidote, for Need for a Cure: the Orc's plan has only the latter).
local before = setmetatable({}, { __mode = "k" })   -- (a list's plan -> every quest that comes before one of it)
local function beforeOf(raw)
  local b = before[raw]
  if b then return b end
  b = {}
  local todo = {}
  for k in pairs(raw) do todo[#todo + 1] = k end
  while #todo > 0 do
    local d = RG.QDATA and RG.QDATA[table.remove(todo)]
    for _, list in ipairs(d and { d.pg or {}, d.ps or {} } or {}) do
      for _, p in ipairs(list) do if not b[p] and not raw[p] then b[p] = true; todo[#todo + 1] = p end end
    end
  end
  before[raw] = b
  return b
end
function RG.QuestOffPlan(id)
  if not (id and RG.TRY.extra) or not forGuide(id) then return false end
  if not gearQ or gearAt ~= RG.guideBuilt then
    gearQ, gearAt = {}, RG.guideBuilt
    for _, g in ipairs(RG.GUIDE or {}) do if g.q then gearQ[g.q] = true end end
  end
  if gearQ[id] then return false end
  local keep = RG.ListZone and RG.ListZone() and RG.ListKeep and RG.ListKeep()
  local off
  if keep then off = not keep[id] and not beforeOf(RG.ZONE_LIST.keep)[id]
  else off = RG.QuestLeftOut(id) end
  if not off then return false end
  for _, q in ipairs(RG.QuestFeeds and RG.MyQuests and RG.MyQuests() or {}) do
    if q.id and q.id ~= id and not q.complete and RG.QuestFeeds(id, q.id) and (keep and keep[q.id] or not (keep or RG.QuestLeftOut(q.id))) then return false end
  end
  return true
end
-- A quest you abandoned (RG.db.abandoned = { [quest id] = your level then }, recorded in Guide.lua): the Ordered Guide
-- doesn't offer it, and the zone ranking doesn't count it. Dropped while it was green or grey to you, it wasn't worth it:
-- not again, until you take it again yourself. Dropped while yellow, orange or red, it was too hard then: again once
-- you're ABANDON_BACK levels higher. Never again for every drop cost the bot's Horde characters 2 to 3 hours of about
-- 115: it drops a quest whose mobs are too much for it, as a player does, and the guide used to offer it a level
-- later; without it the chains after those were lost too, and the guide reached for more elites (the user's call,
-- 2026-12-20). Back 2 levels later still cost the Orc Mage and Troll Hunter 4 hours each; 1, as the guide did before,
-- is every one of the sixteen characters to the minute. Zone Quests still lists it. Returns whether it's left out, and
-- the level it comes back at (nil: never).
local ABANDON_BACK = 1
function RG.QuestAbandoned(id)
  local a = id and RG.db and RG.db.abandoned
  local at = a and a[id]
  if not at or not forGuide(id) then return false end
  local d = RG.QDATA and RG.QDATA[id]
  local ql = d and d.l
  -- (yellow or harder when you dropped it: the game's own colours, RG.QuestColor)
  if type(at) == "number" and ql and ql > 0 and ql - at >= -2 then
    local back = at + ABANDON_BACK
    if (UnitLevel("player") or 1) >= back then return false end
    return true, back
  end
  return true
end
function RG.QuestLeftOut(id)
  local t = RG.TRY.leave
  if not t then return false end
  if type(t) == "table" then return (t[id] and forGuide(id)) and true or false end
  local root = RG.NOT_WORTH and RG.NOT_WORTH[id]
  if not root or not forGuide(id) then return false end
  -- (a quest your race's planned order of zones is built on, Routes/ZoneLists.lua, stays: the plan was measured with
  -- it. The Night Elves' was planned with every quest allowed: 13.7 h faster than the list before, 8.2 with these
  -- quests left out of it all the same, 2026-12-30)
  if RG.ListHas and RG.ListHas(id) then return false end
  if not keepRoot or keepAt ~= RG.guideBuilt then
    keepRoot, keepAt = {}, RG.guideBuilt
    local mine = {}
    for _, g in ipairs(RG.GUIDE or {}) do if g.q then mine[g.q] = true end end
    for q, r in pairs(RG.NOT_WORTH) do if mine[q] then keepRoot[r] = true end end
  end
  return not keepRoot[root]
end
-- A quest the guide doesn't lead you to: it asks for something that hardly ever drops (under TRY.rare percent from
-- everything known to drop it: The Green Hills of Stranglethorn's pages), which you collect on the way or not at all.
local rareMemo = {}
function RG.QuestRareDrop(id)
  local t = RG.TRY
  if not t.rare or not forGuide(id) then return false end
  local v = rareMemo[id]
  if v == nil then
    v = false
    local d = RG.QDATA and RG.QDATA[id]
    for _, o in ipairs(d and d.o or {}) do
      if o[1] == "i" and type(o[7]) == "table" and #(o[3] or {}) > 0 then
        local best = 0
        for _, c in ipairs(o[7]) do if (tonumber(c) or 0) > best then best = tonumber(c) end end
        if best > 0 and best < t.rare then v = true end
      end
    end
    rareMemo[id] = v
  end
  return v
end
-- (a rule changed, /wp try: what was worked out with the old ones is forgotten)
function RG.TryChanged()
  rareMemo = {}
  if RG.MarkQuestsDirty then RG.MarkQuestsDirty() end
  if RG.GuideReset then RG.GuideReset() end
  if RG.QueueTracker then RG.QueueTracker() end
end
-- Why you can't take a quest now (nil: you can), and whether that's for good on this character. guide: asked as the
-- Ordered Guide asks, with its own rules on top (RG.QuestHeld below).
local goneAt, goneMemo, heldMemo = nil, { {}, {} }, { {}, {} }
local blocked
-- An earlier quest you can never take now (it starts from an item that only sometimes drops, you took the other
-- branch, it needs a profession you don't have): neither can the one that asks, until that one is in your log or done
-- (Rescue From Jaedenar waits on A Strange Red Key, which starts from a Blood Red Key that rarely drops)
local function gone(guide, p, isDone, inLog, depth)
  -- (asked only about a quest that isn't done: both places below have just looked)
  if inLog(p) then return false end
  local pd = RG.QDATA and RG.QDATA[p]
  if not pd then return false end
  -- (asked of hundreds of quests per refresh: the answer is kept, per way of asking. The chain is followed to its
  -- end: it used to stop four quests down, and the shorter answer was kept for whoever asked next, so Follow That
  -- Kobold!, five quests after the Nibbled-On Book, showed or hid by which quest had been asked about before it)
  local memo = goneMemo[guide and 1 or 2]
  local m = memo[isDone]; if not m then m = {}; memo[isDone] = m end
  local key = inLog == onQuest and p or -p
  local v = m[key]
  if v == nil then
    if (depth or 0) >= 40 then return false end   -- (a runaway chain: given up on, and not kept)
    m[key] = false   -- (a chain that comes back round to this quest stops here)
    local _, never = blocked(guide, p, pd, isDone, inLog, true, (depth or 0) + 1)
    v = never and true or false
    m[key] = v
  end
  return v
end
local function blockedNow(guide, id, d, isDone, inLog, quick, depth)
  -- a world event's quest: only while the event is on (Dawnstrider the Elder isn't there outside the Lunar Festival)
  if d.ho and not inLog(id) and not isDone(id) and not eventOn(id, d) then return why(quick, "only during the " .. d.ho), false end
  local lvl = UnitLevel("player") or 1
  -- never again
  if d.x then for _, p in ipairs(d.x) do if takenBy(p, isDone, inLog) then return why(quick, "you took the other branch"), true end end end
  if d.nx and takenBy(d.nx, isDone, inLog) then return why(quick, "you're past this step"), true end
  if d.bc and takenBy(d.bc, isDone, inLog) then return why(quick, "you already have the quest it leads to"), true end
  if d.uc and isDone(d.uc) then return why(quick, "no longer offered"), true end
  if d.mx and lvl > d.mx then return why(quick, "only up to level ", d.mx), true end
  -- it starts from an item that only sometimes drops: nothing to go and get (it shows once it's in your log)
  -- what opens it isn't known (tools/objectives/requires.json "unknown"): left out until it's in your log
  if d.uk then return why(quick, d.uk), true end
  -- (the Ordered Guide's own: a quest it leaves out, with what follows it; one you took yourself is seen through)
  if guide and not inLog(id) then
    local dropped, back = RG.QuestAbandoned(id)
    if dropped and back then return why(quick, "you abandoned it: again at level ", back) end
    if dropped then return why(quick, "you abandoned it: take it again yourself to have it back"), true end
    if RG.QuestRareDrop(id) then return why(quick, "its items hardly ever drop: collect them on the way"), true end
    if RG.QuestLeftOut(id) then return why(quick, "left out of the Ordered Guide: more time than it's worth"), true end
  end
  if not d.s and d.si and d.si[5] ~= 1 then
    -- (a giver who only turns up now and then, after you kill something: Anywhere But Here's Veteran of the Third War)
    if d.si[1] == "n" then return why(quick, d.si[2] .. " appears now and then after killing ", table.concat(d.si[3] or {}, " or ")), true end
    return why(quick, "starts from ", d.si[2] .. " (it may drop)"), true
  end
  if d.sk and skillsReadable() then
    local name = SKILL_NAME[d.sk[1]]
    local have = name and RG.Skill and RG.Skill(name)
    if name and not have then return why(quick, "needs ", name), true end
    if have and have < (d.sk[2] or 0) then return why(quick, "needs ", name .. " " .. d.sk[2]) end
  end
  if d.sp then
    local k = knows(math.abs(d.sp))
    if k ~= nil and k ~= (d.sp > 0) then return d.sp > 0 and "needs a spell or specialization you don't have" or "not for your specialization", true end
  end
  -- taken only with its items in your bags (Salve via Hunting: 6 Corrupted Soul Shards; talking to the giver hands them
  -- in): without them there's nothing to pick up, and the route doesn't wait for it
  if d.bi and not RG.HasBringItems(d) and not RG.BringFarmable(d) then
    if quick then return true, true end
    local need = {}
    for _, b in ipairs(d.bi) do
      local name = RG.ItemName(b[1])
      need[#need + 1] = (b[2] > 1 and (b[2] .. " ") or "") .. (name or "its items")
    end
    return "bring " .. table.concat(need, ", ") .. " first", true
  end
  -- not yet (or never, behind a quest you can't take)
  if d.pg then
    for _, p in ipairs(d.pg) do
      if not isDone(p) then
        if gone(guide, p, isDone, inLog, depth) then return why(quick, "after ", qname(p) .. ", which you can't take now"), true end
        return why(quick, "after ", qname(p))
      end
    end
  end
  if d.ps then
    local any, open = false, nil
    for _, p in ipairs(d.ps) do
      if isDone(p) then any = true break end
      if not open and not gone(guide, p, isDone, inLog, depth) then open = p end
    end
    if not any then
      if not open then return why(quick, "after ", qname(d.ps[1]) .. ", which you can't take now"), true end
      return why(quick, "after ", qname(open))
    end
  end
  if d.pa and not inLog(d.pa) then return why(quick, "only while you have ", qname(d.pa)) end
  if d.sw and not takenBy(d.sw, isDone, inLog) then return why(quick, "after ", qname(d.sw)) end
  if d.dq then for _, p in ipairs(d.dq) do if inLog(p) then return why(quick, "after you finish ", qname(p)) end end end
  if (d.r or 1) > lvl then return why(quick, "at level ", d.r) end
  -- (the Ordered Guide's own: a quest well above you, or an elite one alone, waits. Not when asked about as another
  -- quest's earlier quest: one that only waits for your level isn't one you can never take)
  if guide and not depth then
    local later = RG.QuestForLater(id, d.l)
    if later then return why(quick, "at level ", later) end
  end
  if d.rp then local v = repOf(d.rp[1]); if v and v < d.rp[2] then return why(quick, "needs more reputation") end end
  if d.rn then local v = repByName(d.rn[1]); if v and v < d.rn[2] then return why(quick, "needs more reputation with ", d.rn[1]) end end
  if d.rx then local v = repOf(d.rx[1]); if v and v >= d.rx[2] then return why(quick, "your reputation is too high"), true end end
  -- the giver didn't offer it when you were there (data can't know everything): until you level or hand something in there
  local no = RG.db and RG.db.notOffered and RG.db.notOffered[id]
  if no and no == lvl then return why(quick, "not offered yet (you checked)") end
  return nil
end
-- (the way the route's steps and the zone order ask, of every quest of every zone for your level: only whether it is
-- held, by the game's own done flags and quest log. Each asks about the same quests, so the answer is kept until
-- something a quest can wait on changes: RG.Epoch, Core.lua. Any other way of asking is worked out as asked.)
blocked = function(guide, id, d, isDone, inLog, quick, depth)
  d = d or (RG.QDATA and RG.QDATA[id])
  if not d then return nil end
  isDone = isDone or RG.QuestDone or alwaysNo
  inLog = inLog or onQuest
  if not depth then
    local now = RG.Epoch and RG.Epoch() or (GetTime and GetTime() or 0)
    if goneAt ~= now then goneAt = now; goneMemo = { {}, {} }; heldMemo = { {}, {} } end
    if quick and inLog == onQuest and isDone == RG.QuestDone and RG.QDATA and d == RG.QDATA[id] then
      local m = heldMemo[guide and 1 or 2]
      local v = m[id]
      if v == nil then
        local held, never = blockedNow(guide, id, d, isDone, inLog, true)
        v = (not held and 0) or (never and 2) or 1
        m[id] = v
      end
      if v == 0 then return nil end
      return true, v == 2
    end
  end
  return blockedNow(guide, id, d, isDone, inLog, quick, depth)
end
-- The game's own rules, whoever asks: a tooltip, a dungeon's list, a key's page, what a quest still needs.
function RG.QuestBlocked(id, d, isDone, inLog, quick, depth) return blocked(false, id, d, isDone, inLog, quick, depth) end
-- As the Ordered Guide asks: its own rules on top (a quest it holds back for later, or leaves out). The route's quest
-- lines, the ticking of its steps, the zone order, the planner and the list of quests to pick up ask this. Outside the
-- Ordered Guide (Zone Quests, My Quest Log) the answer is RG.QuestBlocked's: they go for every quest.
function RG.QuestHeld(id, d, isDone, inLog, quick, depth) return blocked(true, id, d, isDone, inLog, quick, depth) end

-- ---------------------------------------------------------------------------
-- Class: stat weights, gear guide, talents, rotation, class quests
-- ---------------------------------------------------------------------------
if faction == "Alliance" then   -- the generated gear lists come in a Horde and an Alliance version
  RG.CLASS_GEAR, RG.SPEC_GEAR = RG.CLASS_GEAR_A or RG.CLASS_GEAR, RG.SPEC_GEAR_A or RG.SPEC_GEAR
end
RG.CLASS_GEAR_A, RG.SPEC_GEAR_A = nil, nil
RG.DEFAULT_WEIGHTS = C.weights or {}
RG.WEAPON_MODEL = C.model or "2H"
-- Dual wielders put one-handers in either hand; every class has a ranged slot.
RG.EQUIP_SLOTS.INVTYPE_RANGEDRIGHT = { 18 }
RG.EQUIP_SLOTS.INVTYPE_THROWN = { 18 }
if (C.model == "DW" or C.token == "HUNTER") and RG.CanDualWield() then RG.EQUIP_SLOTS.INVTYPE_WEAPON = { 16, 17 } end
RG.DEFAULT_HIT_CAP = C.hitCap or 9
-- Class quests and class milestones only come from your own class: another
-- class's would be wrong. Weights and the gear guide do fall back (a rough
-- melee guide is better than none until your class has its own).
local own = RG.ClassSupported and C or {}
RG.CLASS_QUESTS = own.classQuests or {}
-- What item scores are called on tooltips and toasts ("Ret score").
RG.SCORE_NAME = own.scoreName and (own.scoreName .. " score") or "Upgrade score"

-- Weapon setups the Gear tab offers besides the class's own: two weapons (DW) or a one-hander and a shield (SB).
-- The generated lists carry their weapons (ws = "DW" / "SB"); a setup scores weapons its own way.
RG.WEAPON_SETUPS = { WARRIOR = { "DW", "SB" }, PALADIN = { "SB" }, SHAMAN = { "SB" }, HUNTER = { "DW" } }
RG.SETUP_MODEL = { DW = "DW", SB = "tank" }
RG.SETUP_LABEL = { ["2H"] = "Two-hander", DW = "Two weapons", SB = "One-hander and shield", ranged = "Two-hander", caster = "Staff, or one-hander and off-hand", feral = "Staff or two-hander" }
-- the setup you picked for this class (nil = the class's own)
function RG.WeaponSetup()
  local by = RG.db and RG.db.weaponSetupByClass
  local s = by and by[C.token]
  for _, v in ipairs(RG.WEAPON_SETUPS[C.token] or {}) do if v == s then return s end end
  return nil
end
local WEAPON_SLOT = { ["2H"] = true, ["Main Hand"] = true, ["Off Hand"] = true }
-- The best piece from each kind of source, beyond the guide's own picks (the Gear tab's by-source view)
RG.GUIDE_ALT = RG.GUIDE_ALT or {}

-- Gear guide: hand-written entries, then the generated list (hand-written
-- entries win when both list an item).
-- specKey: build the guide for a leveling spec other than the class's default (generated gear lists only)
local function buildGuide(specKey)
  local guide, have = {}, {}
  -- The hand-written Paladin guide is written for an Undead paladin: on the Alliance side it keeps
  -- only the entries that work for everyone (crafting, dungeons, neutral zones).
  local HORDE_TEXT = { "Camp Taurajo", "Tok'Kar", "Camp Mojache", "Undercity", "Tirisfal", "Brill", "Horde", "Deathknell", "Silverpine", "Bandarion", "Forsaken" }
  local function hordeOnly(g)
    local t = (g.src or "") .. " " .. (g.zone or "") .. " " .. (g.text or "")
    for _, w in ipairs(HORDE_TEXT) do if t:find(w, 1, true) then return true end end
    return false
  end
  -- a weapon setup of your own (leveling spec only): its weapons replace the class's
  local setup = not specKey and RG.WeaponSetup and RG.WeaponSetup() or nil
  local function setupSkip(g) return setup and WEAPON_SLOT[g.slot] and g.ws ~= setup end
  for _, g in ipairs(specKey and (((RG.SPEC_HAND or {})[C.token] or {})[specKey] or {}) or (C.guide or {})) do
    if not (faction == "Alliance" and hordeOnly(g)) and not setupSkip(g) then guide[#guide + 1] = g; if g.id then have[g.id] = true end end
  end
  local alt = RG.GUIDE_ALT
  for i = #alt, 1, -1 do alt[i] = nil end
  -- Before level 13 you're still in or near your own starting zone: skip early
  -- items from the other races' starting zones (an Orc won't walk to Tirisfal at 8).
  local HOME = { O = { Durotar = true }, R = { Durotar = true }, T = { Mulgore = true }, U = { ["Tirisfal Glades"] = true }, S = { ["Zephras Isle"] = true, Mulgore = true },
    H = { ["Elwynn Forest"] = true }, D = { ["Dun Morogh"] = true }, G = { ["Dun Morogh"] = true }, N = { Teldrassil = true }, A = { ["Zephras Isle"] = true, Westfall = true } }
  local START = { Durotar = true, Mulgore = true, ["Tirisfal Glades"] = true, ["Zephras Isle"] = true, ["Elwynn Forest"] = true, ["Dun Morogh"] = true, Teldrassil = true }
  local home = HOME[RG.RACE_LETTER] or {}
  for _, g in ipairs(specKey and (((RG.SPEC_GEAR or {})[C.token] or {})[specKey] or {}) or ((RG.CLASS_GEAR or {})[C.token] or {})) do
    local farStart = (g.lvl or 0) < 13 and START[g.zone] and not home[g.zone]
    if g.ws and g.ws ~= setup then farStart = true end   -- (another setup's weapons)
    if setupSkip(g) then farStart = true end
    if g.alt then
      if not farStart then alt[#alt + 1] = g end
    elseif not have[g.id] and not farStart then guide[#guide + 1] = g; have[g.id] = true end
  end
  table.sort(guide, function(a, b)
    if a.lvl ~= b.lvl then return a.lvl < b.lvl end
    return (a.tip and 0 or 1) < (b.tip and 0 or 1)
  end)
  if RG.GUIDE then   -- rebuilt in place so everything holding the table sees the new guide
    for i = #RG.GUIDE, 1, -1 do RG.GUIDE[i] = nil end
    for i, g in ipairs(guide) do RG.GUIDE[i] = g end
  else RG.GUIDE = guide end
  RG.guideBuilt = (RG.guideBuilt or 0) + 1   -- (what's worked out from the guide is worked out again: RG.QuestLeftOut)
end
RG.BuildGuide = buildGuide
buildGuide(nil)

-- ---------------------------------------------------------------------------
-- Route: faction zones + race starting zones + class milestones
-- ---------------------------------------------------------------------------
local route, travel, steps = {}, {}, {}
-- Zones found in WoW Forever's quest data that no hand-written entry lists yet (Routes/Generated.lua, RG.GEN_AUTO):
-- a zone that arrives with new content is in the route, with its generated steps, before anyone writes it up.
do
  local auto = RG.GEN_AUTO and RG.GEN_AUTO[faction == "Alliance" and "F" or "X"]
  if auto and H.route then
    local have = {}
    for _, r in ipairs(H.route) do have[r.zone] = true end
    for _, z in ipairs(auto) do
      if not have[z.zone] then
        have[z.zone] = true
        H.route[#H.route + 1] = { from = z.from, to = z.to, kind = "zone", zone = z.zone, hub = z.hub or z.zone, auto = true,
          notes = "New zone, found in WoW Forever's quest data (" .. (z.n or 0) .. " quests, levels " .. z.from .. "-" .. z.to .. "). The steps are built from that data; travel tips follow in an update." }
      end
    end
  end
end
if faction == "Alliance" and own.token == "PALADIN" then   -- Forsaken paladin quests, not yours
  own = { weights = own.weights }
  RG.CLASS_QUESTS = {}
end
for _, src in ipairs({ H, R, own }) do
  for _, r in ipairs(src.route or {}) do route[#route + 1] = r end
  for _, t in ipairs(src.travel or {}) do travel[#travel + 1] = t end
  for k, v in pairs(src.steps or {}) do steps[k] = v end
end
-- A race can move shared entries (its home dungeons come first: R.prefer = { zone = o }).
for _, r in ipairs(route) do
  if R.prefer and R.prefer[r.zone] then r.o = R.prefer[r.zone] end
end
-- o = position the entry was written at; entries without one go by level.
for i, r in ipairs(route) do r._i = i end
table.sort(route, function(a, b)
  local oa, ob = a.o or (a.from + 0.5), b.o or (b.from + 0.5)
  if oa ~= ob then return oa < ob end
  return a._i < b._i
end)
for i, t in ipairs(travel) do t._i = i end
table.sort(travel, function(a, b) if a.lvl ~= b.lvl then return a.lvl < b.lvl end return a._i < b._i end)
-- Starting zones with generated quest steps (Routes/Generated.lua): text, the
-- quests each step covers (so it ticks itself off) and the hub's waypoint.
local stepQuests, stepWp = {}, {}
local function mergeGen(src, letter)
  local gen = src.gen and RG.GEN_STEPS and RG.GEN_STEPS[letter]
  if not gen then return end
  for _, r in ipairs(src.route or {}) do
    local key = r.zone .. "|" .. r.from
    local g = gen[key]
    if g and not (src.steps and src.steps[key]) then
      local texts, qs, ws = {}, {}, {}
      for i, s in ipairs(g) do texts[i], qs[i], ws[i] = s.t, s.q, s.w end
      steps[key], stepQuests[key], stepWp[key] = texts, qs, ws
    end
  end
end
mergeGen(R, RG.RACE_LETTER)
mergeGen(H, faction == "Alliance" and "F" or "X")      -- the zones every race of your faction shares
-- Lines for one class ("Paladins: ...") only show for that class.
local CLASS_PLURAL = { Warriors = "WARRIOR", Paladins = "PALADIN", Hunters = "HUNTER", Rogues = "ROGUE", Priests = "PRIEST",
  Shamans = "SHAMAN", Mages = "MAGE", Warlocks = "WARLOCK", Druids = "DRUID" }
-- Map pins (Waypoints.lua) are numbered by a step's place in the data file, so
-- RG.STEP_ORIG remembers where each kept line sat before the others were removed.
local stepOrig = {}
for key, list in pairs(steps) do
  local keep, orig, changed = {}, {}, false
  for i, text in ipairs(list) do
    local who = type(text) == "string" and text:match("^(%a+): ")
    if who and CLASS_PLURAL[who] and CLASS_PLURAL[who] ~= RG.PLAYER_CLASS then changed = true
    else keep[#keep + 1] = text; orig[#keep] = i end
  end
  if changed and not stepQuests[key] then steps[key] = keep; stepOrig[key] = orig end
end
RG.STEP_ORIG = stepOrig
RG.ROUTE, RG.TRAVEL, RG.STEPS = route, travel, steps
RG.STEP_QUESTS, RG.STEP_WP = stepQuests, stepWp
-- Dungeon quests: the hand-written list for each dungeon plus every other quest
-- for it in the quest data (Routes/Generated.lua), only the ones this race and
-- class can take.
local function forMe(g)
  if g.ra and not g.ra:find(RG.RACE_LETTER, 1, true) then return false end
  if g.cl and not g.cl:find(RG.CLASS_LETTER, 1, true) then return false end
  return true
end
local dungeons = {}
for name, dq in pairs(H.dungeons or {}) do
  local copy = {}
  for k, v in pairs(dq) do copy[k] = v end
  local list, seen, extra = {}, {}, {}
  local gen = ((faction == "Alliance" and RG.GEN_DUNGEONS_A) or RG.GEN_DUNGEONS or {})[name] or {}
  -- a hand-written quest the quest data gives only to other races or classes (Power in Uldaman is a Mage quest) is left out
  local mine, known = {}, {}
  for _, g in ipairs(gen) do known[g.n] = true; if forMe(g) then mine[g.n] = true end end
  for _, q in ipairs(dq.quests or {}) do
    local qn = q[1]:gsub("%s*%(.-%)$", "")
    if mine[qn] or not known[qn] then list[#list + 1] = q end
    seen[qn] = true
  end
  for _, g in ipairs(gen) do
    -- (the lists in tools/routes/dungeon_lists.py decide what belongs to a dungeon: no level cut here)
    if not seen[g.n] and forMe(g) then
      if g.g ~= "" then
        seen[g.n] = true
        list[#list + 1] = { g.n, g.g, g.at, wp = g.w, id = g.id }
      else
        -- no one outside gives it (it starts inside the dungeon, or from an item or a poster): only the preobtain
        -- plan lists these (DungeonPrep.lua), so the leveling guide's dungeon lists don't change
        extra[#extra + 1] = { g.n, "", g.at, id = g.id }
      end
    end
  end
  copy.quests, copy.extra = list, extra
  dungeons[name] = copy
end
RG.DUNGEON_QUESTS = dungeons

-- ---------------------------------------------------------------------------
-- Professions (all of them for now; the tabs check your skills)
-- ---------------------------------------------------------------------------
local P = RG.PROFESSIONS
if faction == "Alliance" then   -- trainers for the Alliance towns
  for _, pd in pairs(P) do
    if pd.trainA then pd.train = pd.trainA end
    if pd.suppliesA then pd.supplies = pd.suppliesA end
  end
end
RG.MINING = P.Mining and ((faction == "Alliance" and P.Mining.zonesA) or P.Mining.zones) or {}
RG.SMELT = P.Mining and P.Mining.smelt or {}
RG.STONES = P.Blacksmithing and P.Blacksmithing.stones or { sharp = {}, blunt = {} }
RG.BS_PLAN = P.Blacksmithing and P.Blacksmithing.plan or {}
local mats, seenMat = {}, {}
for _, name in ipairs({ "Mining", "Blacksmithing" }) do
  for _, id in ipairs(P[name] and P[name].mats or {}) do
    if not seenMat[id] then mats[#mats + 1] = id; seenMat[id] = true end
  end
end
for name, p in pairs(P) do
  if name ~= "Mining" and name ~= "Blacksmithing" then
    for _, id in ipairs(p.mats or {}) do if not seenMat[id] then mats[#mats + 1] = id; seenMat[id] = true end end
  end
end
RG.MATS = mats

-- Only this character's class and race data is ever used: let the rest go so
-- the other eight classes' gear lists and other races' starting routes don't
-- sit in memory. (The data audit keeps everything.)
if not RG.KEEP_ALL_DATA then
  for _, t in ipairs({ RG.CLASS_GEAR, RG.SPEC_GEAR, RG.SPEC_HAND }) do
    for cls in pairs(t or {}) do if cls ~= RG.PLAYER_CLASS then t[cls] = nil end end
  end
  for letter in pairs(RG.GEN_STEPS or {}) do if letter ~= RG.RACE_LETTER and letter ~= (faction == "Alliance" and "F" or "X") then RG.GEN_STEPS[letter] = nil end end
  if faction == "Alliance" then RG.GEN_DUNGEONS = nil else RG.GEN_DUNGEONS_A = nil end
  -- (Objectives.lua loads after this file and calls RG.PruneQuests when it is done)
  -- the other faction's route and the other races' definitions
  for f in pairs(RG.ROUTES) do if f ~= faction then RG.ROUTES[f] = nil end end
  for tok in pairs(RG.RACES) do if RG.RACES[tok] ~= R then RG.RACES[tok] = nil end end
  collectgarbage("collect")
end

-- A creature that only turns up when a repeatable quest is handed in at an object where it stands, with an item in
-- your bags: Proving Allegiance's Lillith Nefara. Click the Crate of Candles beside Gunther (Candles of Beckoning, 431:
-- a Candle of Beckoning), then Lillith's Dinner Table (The Dormant Shade, 410: she's summoned). The quest log counts
-- only the kill, and the data says only where she stands. This gives that kill objective a 10th value, as an object's
-- item to loot first has (RG.MadeObjective, Core.lua): { item ID, its name, {}, {{uiMapID, x, y, where}, ...}, {},
-- summon = the summoning quest, at = the object it's handed in at, from = the quest that gives the item, if one does }.
-- RG.SUMMON_OF[quest ID] = { parent = quest ID, f = that value, role = "summon" / "item" }: those two quests, which
-- the add-on takes and hands in for you while they're needed (Speed.lua), though the game lets you repeat them.
function RG.LinkSummons()
  local Q = RG.QDATA
  if not Q then return end
  RG.SUMMON_OF = RG.SUMMON_OF or {}
  local function near(a, m, x, y, r) return a and a[1] == m and math.abs(a[2] - x) < r and math.abs(a[3] - y) < r end
  for sid, s in pairs(Q) do
    local p = s.pa and Q[s.pa]
    if p and s.eo and s.e and s.bi and #s.bi == 1 then
      local item = s.bi[1][1]
      for _, d in ipairs(p.o or {}) do
        local here = false
        for _, sp in ipairs(d[1] == "k" and not d[10] and d[4] or {}) do if near(s.e, sp[1], sp[2], sp[3], 2) then here = true break end end
        if here then
          -- (where the item comes from: the summoning quest's own row for it, each spot named for the object there that
          -- hands it out: another quest of the same parent handed in there, the Crate of Candles)
          local pts, name, from = {}, nil, nil
          for _, o in ipairs(s.o or {}) do
            if o[1] == "i" and o[6] == item then
              name = o[2]
              for _, sp in ipairs(o[4] or {}) do
                local where = nil
                for gid, g in pairs(Q) do
                  if gid ~= sid and g.pa == s.pa and g.eo and near(g.e, sp[1], sp[2], sp[3], 1) then where, from = g.e[4], gid break end
                end
                pts[#pts + 1] = { sp[1], sp[2], sp[3], where or 0 }
              end
            end
          end
          if #pts > 0 then
            local f = { item, name or "?", {}, pts, {}, summon = sid, at = s.e[4] or "?", from = from }
            d[10] = f
            RG.SUMMON_OF[sid] = { parent = s.pa, f = f, role = "summon" }
            if from then RG.SUMMON_OF[from] = { parent = s.pa, f = f, role = "item" } end
          end
        end
      end
    end
  end
end
-- Items a quest needs before an item objective can be done, which the quest log never lists (QuestieDB's
-- requiredSourceItems; the generator only sees to quests whose objectives are objects). Hand-kept:
-- RG.GET_FIRST[quest ID] = { label = the objective they're for, npc, who = who hands them out, wp = where,
--   items = { { item ID, name }, ... }, card = the step card's note }. That objective gets a 10th value like an object's item to loot
-- first (RG.MadeObjective, Core.lua), with all = the items and npc = who.
RG.GET_FIRST = {
  -- Plundering the Plunderers (the user's report, 2026-12-31): the step sent you straight to the ship. Places: QuestieDB's
  -- Forever data; the chest, its deck and the lockpicking: the quest's text and RestedXP's Barrens guide
  [2381] = { label = "Southsea Treasure", npc = 7166, who = "Wrenix's Gizmotronic Apparatus", wp = { 1413, 63.1, 36.3 },
    items = { { 7970, "E.C.A.C." }, { 5060, "Thieves' Tools" } },
    card = "Wrenix's Gizmotronic Apparatus, beside Wrenix, gives you the E.C.A.C. and Thieves' Tools. Then open The Jewel of the Southsea on the ship's bottom deck (lockpicking 70). Polly attacks: use the E.C.A.C. on her, kill her and loot the treasure." },
}
function RG.LinkGetFirst()
  for id, g in pairs(RG.GET_FIRST) do
    for _, d in ipairs(RG.QDATA and RG.QDATA[id] and RG.QDATA[id].o or {}) do
      if d[1] == "i" and d[2] == g.label and not d[10] then
        local names = {}
        for _, it in ipairs(g.items) do names[#names + 1] = it[2] end
        d[10] = { g.items[1][1], table.concat(names, " and "), {}, { { g.wp[1], g.wp[2], g.wp[3], g.who } }, {}, all = g.items, npc = g.npc, who = g.who }
      end
    end
  end
end
-- Quests another race or class can never take (about a third of the quest table).
function RG.PruneQuests()
  if not RG.QDATA then return end
  -- a quest both sides' NPCs give (Theldurin the Lost: Gerrig Bonegrip in Ironforge, Zaruk in Hammerfall): yours gives it
  local side = (RG.PLAYER_FACTION or ""):sub(1, 1)
  for _, d in pairs(RG.QDATA) do
    if d.sf then
      for _, f in ipairs(d.sf) do if f[1] == side then d.s = { f[2], f[3], f[4], f[5], f[6] } end end
    end
  end
  RG.LinkSummons()
  RG.LinkGetFirst()
  if RG.KEEP_ALL_DATA then return end
  for id, d in pairs(RG.QDATA) do
    if (d.ra and not d.ra:find(RG.RACE_LETTER, 1, true)) or (d.cl and not d.cl:find(RG.CLASS_LETTER, 1, true)) then RG.QDATA[id] = nil end
  end
  collectgarbage("collect")
end
