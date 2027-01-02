local _, RG = ...
-- Waypath+ dungeons in the Ordered Guide (RG.TRY.dungeons, Profile.lua: on; off for a character with the switch in
-- Settings > Guide, which warns what that costs, or /wp try dungeons off).
-- The dungeons worth running on the way to 60 (RG.WEAVE): while you're near the level of one, the guide collects its
-- quests where it goes anyway (and the quests that lead to them), each pick-up saying it's only for that dungeon; once
-- you're the level, it sends you to fetch what's left of them and then to run it; after the run, to hand them in.
--   * Not now (the card's Skip on the "Run" step): it comes back 3 levels later.
--   * Skip for good (right-click Skip, on the run or on any of its pick-ups): the dungeon and its quests are left out
--     from then on, and the quests of it in your log are listed, to abandon if you like (never done for you). The
--     tracker's dungeon menu brings it back (RG.SkipDungeon, Smart.lua).
--   * A dungeon that needs a key to get in says so: someone in the group must have it.
-- Which dungeons, and at what level: the route bot's (tools/harness/README.md, "Measuring the dungeons"; 2026-12-06,
-- sixteen characters). Each dungeon of the first estimate was run once at its level and given a ledger: the hours
-- everything for it took (collecting its quests, the way to the door, 10 minutes to find a group, the average time of
-- a run by Warcraft Logs' "Dungeon Durations" for WoW Forever, 19 Nov 2026, handing in, the way back) against the
-- hours its XP takes on the route at that level. A dungeon's mobs alone never pay for the run; its quests do, when
-- there are enough of them near the route. The ones that came out ahead for a side are on for it; the rest are kept
-- here switched off (off = true), with the hours a run cost, for the day their quests or the route change. With these
-- the bot is 60 in 1.6 hours less for the Alliance and 3.6 less for the Horde (of about 137; 15 of 16 characters
-- faster). One run each: a second never paid. On by default since 2026-12-07 (the user's call).
-- Measured again 2026-12-30, with WoW Forever's own dungeons and Uldaman (a run's XP from players' own runs: one of the
-- City of Dalaran, two of the Ruins of Lordaeron; the Excavation Site's, Krol'dok's and Blackmaw Hold's are guesses,
-- tools/harness/world.lua Wd.recorded): the City of Dalaran is on for both sides, the Ruins of Lordaeron for the Horde,
-- seven dungeons for the Alliance and nine for the Horde, and the zone lists were planned again with them. The hours
-- beside each are that day's or 2026-12-06's, by the zone ranking. On the lists the ledger says most of the old ones lose
-- an hour each, but don't switch them off for that: planned again without Wailing Caverns, Blackfathom Deeps,
-- Zul'Farrak and Maraudon the Horde was 9 h slower, and the Alliance about the same without its four.
-- RG.WEAVE[faction] = { { dungeon (the route's name), more dungeons run in the same visit..., name = the visit's name,
--   at = the level to run it, mins = minutes inside, off = true: not run (the harness's --dungeon-only can) }, ... }
RG.WEAVE = {
  Alliance = {
    { "Ruins of Lordaeron", at = 18, mins = 34, off = true },   -- its quests all start from drops inside: none to collect (2026-12-30)
    { "Wailing Caverns", at = 17, mins = 71, off = true },   -- 0.9 h lost: a long way, and a level takes an hour at 17
    { "The Deadmines", at = 20, mins = 44, off = true },   -- 0.3 h lost
    { "Blackfathom Deeps", at = 24, mins = 58, off = true },   -- 1.2 h lost
    { "Excavation Site", at = 27, mins = 35, off = true },   -- 0.5 h lost (2026-12-30)
    { "The Stockade", at = 27, mins = 21 },   -- even
    { "Gnomeregan", at = 32, mins = 59 },   -- 0.2 h saved
    { "Scarlet Monastery Graveyard", "Scarlet Monastery Library", name = "Scarlet Monastery: Graveyard and Library", at = 32, mins = 31, off = true },   -- 0.1 h lost
    { "Scarlet Monastery Armory", "Scarlet Monastery Cathedral", name = "Scarlet Monastery: Armory and Cathedral", at = 37, mins = 41, off = true },   -- 0.9 h lost
    { "City of Dalaran", at = 31, mins = 33 },   -- 0.3 h saved (2026-12-30)
    { "The Drowned City", at = 38, mins = 60, off = true },   -- 0.8 h lost (2026-12-30)
    { "Razorfen Downs", at = 39, mins = 40, off = true },   -- 0.5 h lost
    { "Krol'dok Stronghold", at = 41, mins = 45, off = true },   -- 0.3 h lost (2026-12-30)
    { "Uldaman", at = 41, mins = 60, off = true },   -- 0.2 h lost (2026-12-30)
    { "Zul'Farrak", at = 45, mins = 42 },   -- 0.9 h saved
    { "Maraudon", at = 46, mins = 70 },   -- 0.4 h saved
    { "The Temple of Atal'Hakkar", at = 52, mins = 65, off = true },   -- 1.0 h lost: its quests are long chains all over
    { "Blackrock Depths", at = 52, mins = 89 },   -- 0.3 h saved
    { "Blackmaw Hold", at = 53, mins = 45, off = true },   -- 0.8 h lost (2026-12-30)
    { "Lower Blackrock Spire", at = 55, mins = 51 },   -- 0.4 h saved
    { "Stratholme Living", at = 58, mins = 43, off = true },   -- 0.5 h lost
  },
  Horde = {
    { "Ruins of Lordaeron", at = 18, mins = 34 },   -- 0.9 h saved (2026-12-30)
    { "Ragefire Chasm", at = 18, mins = 32, off = true },   -- 0.9 h lost: a quest in each capital
    { "Wailing Caverns", at = 20, mins = 71 },   -- even
    { "Shadowfang Keep", at = 20, mins = 39, off = true },   -- even, and across the sea for three races of four
    { "Blackfathom Deeps", at = 24, mins = 58 },   -- 0.5 h saved
    { "Excavation Site", at = 27, mins = 35, off = true },   -- 0.6 h lost (2026-12-30)
    -- (these two at 30, not 31: the Horde's route is thin from 27 to 30. Razorfen Kraul was at 28 (2026-12-07: 2.6 h
    -- faster than both at 31, with Desolace left out of the guide, Smart.lua RG.ZONES_LEFT), but then A Vengeful Fate
    -- (29) and Going, Going, Guano! (30) can't be taken yet and the run is two quests short: at 30 since 2026-12-22,
    -- the user's call, with the Horde's zone lists planned again for it. Scarlet Monastery at 31 or 32 was slower)
    { "Razorfen Kraul", at = 30, mins = 35 },   -- 0.2 h saved (at 31)
    { "Scarlet Monastery Graveyard", "Scarlet Monastery Library", name = "Scarlet Monastery: Graveyard and Library", at = 30, mins = 31 },   -- 0.3 h saved (at 31)
    { "Scarlet Monastery Armory", "Scarlet Monastery Cathedral", name = "Scarlet Monastery: Armory and Cathedral", at = 36, mins = 41, off = true },   -- 0.4 h lost
    { "City of Dalaran", at = 31, mins = 33 },   -- 1.7 h saved (2026-12-30)
    { "The Drowned City", at = 38, mins = 60, off = true },   -- 0.2 h lost (2026-12-30)
    { "Krol'dok Stronghold", at = 41, mins = 45, off = true },   -- not reached: its quests wait on Bring Me His Head, a level 46 elite alone (2026-12-30)
    { "Uldaman", at = 41, mins = 60, off = true },   -- 0.8 h lost (2026-12-30)
    { "Zul'Farrak", at = 44, mins = 42 },   -- 0.6 h saved
    { "Maraudon", at = 46, mins = 70 },   -- 0.6 h saved
    { "The Temple of Atal'Hakkar", at = 51, mins = 65, off = true },   -- 1.3 h lost
    { "Blackrock Depths", at = 52, mins = 89, off = true },   -- 0.5 h lost
    { "Dire Maul East", at = 54, mins = 29, off = true },   -- 0.1 h lost
    { "Blackmaw Hold", at = 53, mins = 45, off = true },   -- 0.1 h lost (2026-12-30)
    { "Lower Blackrock Spire", at = 55, mins = 51 },   -- 0.9 h saved
    { "Stratholme Living", at = 58, mins = 43, off = true },   -- 0.2 h lost
    { "Stratholme Undead", at = 58, mins = 43, off = true },   -- 0.9 h lost
  },
}
local OUT = 5     -- levels past it that it's still recommended
local LATER = 3   -- levels "Not now" puts it off
RG.WEAVE_LATER = LATER
-- How they're woven in: the bot's runs settled each number (tools/harness/README.md, "Measuring the dungeons"; the
-- harness's --weave "collect=1" changes one for a run).
--   early    levels before a dungeon's level that its quests are collected where the guide's zone has them
--   collect  levels the guide leaves its route to collect a dungeon's quests wherever they are, once you're its level
--            (0: never: most dungeons were then run with half their quests and lost time. One level is enough:
--            the bot's runs with 1, 2 and 3 were the same to the minute)
RG.WEAVE_TUNE = { early = 8, collect = 2 }
local T = RG.WEAVE_TUNE
RG.WEAVE_GROUP_WAIT = 10   -- minutes to find a group (the estimate's, and the bot's)

local GOLD, GREY = RG.COLORS.GOLD, RG.COLORS.GREY
local function level() return UnitLevel and UnitLevel("player") or 1 end
local function faction() return (UnitFactionGroup and UnitFactionGroup("player")) or "Horde" end
function RG.WeaveName(v) return v and (v.name or v[1]) end
-- (RG.TRY.dungeons true: the dungeons of the list that are on; a set of visit names: those only, on or off, the
-- harness's --dungeon-only)
local visits, visitsKey
function RG.WeaveVisits()
  local only = RG.TRY and RG.TRY.dungeons
  local key = faction() .. ":" .. tostring(only)
  if visits and visitsKey == key then return visits end
  local out = {}
  for _, v in ipairs(RG.WEAVE[faction()] or {}) do
    if type(only) == "table" then
      if only[RG.WeaveName(v)] then out[#out + 1] = v end
    elseif not v.off then out[#out + 1] = v end
  end
  visits, visitsKey = out, key
  return out
end
-- (the visit a dungeon of it belongs to)
function RG.WeaveVisit(name)
  for _, v in ipairs(RG.WeaveVisits()) do
    if RG.WeaveName(v) == name then return v end
    for _, n in ipairs(v) do if n == name then return v end end
  end
end
-- Is the rule on, and is the tracker following the Ordered Guide?
function RG.WeaveOn()
  return (RG.TRY and RG.TRY.dungeons and RG.TrackerView and RG.TrackerView() == "guide") and true or false
end
-- The switch in Settings (Guide, "Dungeons in the guide"; the user's go-ahead, 2026-12-07): this character's own
-- choice, kept where /wp try keeps its (RG.db.try: only what differs from the guide's own).
function RG.GuideDungeons() return (RG.TRY and RG.TRY.dungeons) and true or false end
function RG.SetGuideDungeons(on)
  if not RG.db then return end
  on = on and true or false
  RG.TRY.dungeons = on or nil
  local def = (RG.TRY_DEFAULT and RG.TRY_DEFAULT.dungeons) and true or false
  RG.db.try = RG.db.try or {}
  if on == def then RG.db.try.dungeons = nil else RG.db.try.dungeons = on end
  if next(RG.db.try) == nil then RG.db.try = nil end
  if RG.TryChanged then RG.TryChanged() end
  if RG.RefreshTracker then RG.RefreshTracker() end
end
-- What switching them off costs, for the warnings (Settings, the question before it goes off, the tracker's line):
-- the hours the bot's eight characters of each side took longer to 60 without the dungeons, by the zone ranking, than
-- with them on the planned order of zones, which is planned with them and not followed without (Smart.lua listUsed;
-- tools/harness/README.md, "Measuring the dungeons"; 2026-12-30: 138.4 h for 114.3, 137.0 for 117.3).
-- Far more than the dungeons won when they went on (1.6 and 3.6 h): the zones left out, the Horde's dungeons at 28
-- and 30, the list of quests not worth their time and the zone lists were all chosen with them on. And without Razorfen Kraul and
-- Scarlet Monastery the Horde's route has nothing for levels 28 and 29 (what is left opens at 30 or is an elite's):
-- all eight killed mobs for those two levels, also with no zone left out, no quest left out, or the older list.
RG.WEAVE_WORTH = { Alliance = 24, Horde = 20 }
function RG.WeaveOffCost()
  local f = faction()
  return "Without them, slower quests and longer trips take their place: on the guide's test runs, " .. f .. " characters took about " ..
    (RG.WEAVE_WORTH[f] or 0) .. " hours longer to reach 60" .. (f == "Horde" and ", and had no quests left at levels 28 and 29." or ".")
end
local function skipped(v)
  if RG.DungeonSkipped and RG.DungeonSkipped(RG.WeaveName(v)) then return true end
  for _, n in ipairs(v) do if RG.DungeonSkipped and RG.DungeonSkipped(n) then return true end end
  return false
end
-- Run: its last boss killed (RG.DungeonRan), or a real run inside at about its level with nothing of its quests left
-- to do inside (RG.DungeonRanInside: a group that stopped at Twilight Lord Kelris, every quest done, still had
-- Blackfathom Deeps coming up, and the plan kept collecting for it; the user's pick, 2026-12-22). One run each, as
-- the estimate's: once run so, kept (RG.db.weaveRan), and what's in your log of it is handed in (RG.WeaveStops).
local listedOf   -- (below)
local function leftInside(v)
  local vname = RG.WeaveName(v)
  for _, q in ipairs(RG.MyQuests and RG.MyQuests() or {}) do
    if q.id and not q.complete and listedOf(q.id) == vname and not (RG.DUNGEON_OUTSIDE and RG.DUNGEON_OUTSIDE[q.id])
      and (not RG.PrepNeedsInside or RG.PrepNeedsInside(q.id)) then return true end
  end
  return false
end
local function ran(v)
  local vname = RG.WeaveName(v)
  local kept = RG.db and RG.db.weaveRan
  if kept and kept[vname] then return true end
  local all = true
  for _, n in ipairs(v) do if not (RG.DungeonRan and RG.DungeonRan(n)) then all = false break end end
  if all then return true end
  if not RG.DungeonRanInside then return false end
  for _, n in ipairs(v) do if not RG.DungeonRanInside(n, v.at - 4) then return false end end
  if leftInside(v) then return false end
  if RG.db then RG.db.weaveRan = RG.db.weaveRan or {}; RG.db.weaveRan[vname] = true end
  return true
end
local function laterAt(v) local l = RG.db and RG.db.weaveLater; return l and l[RG.WeaveName(v)] or 0 end
-- collecting its quests on the way
local function collecting(v)
  local L = level()
  return L >= v.at - T.early and L <= v.at + OUT and not skipped(v) and not ran(v)
end

-- What the planner may pick for the dungeons you're collecting for (Guide.lua): RG.PrepWork's sets for each of them,
-- together: { full = { [id] = true } (do and hand in: what leads to a dungeon's quest), keep = { [id] = true } (pick
-- up and keep for the run), pickups = { { id, name, level, wp, label, visit } }, visitOf = { [id] = visit name } }.
-- Kept until something it depends on changes (RG.StateGen: the quest log, your level...; a skip or "Not now" touches it).
-- (the route's own quests: one of them that leads to a dungeon's quest is done anyway, so it isn't the dungeon's; unless
-- the guide leaves it out as not worth its time alone, Routes/NotWorth.lua: then it's done for the dungeon. The Defias
-- Brotherhood's chain in Westfall leads to the Deadmines' two biggest quests)
local routeQ
local function onRoute(id)
  if not routeQ then
    routeQ = {}
    for _, steps in pairs(RG.STEP_QUESTS or {}) do
      for _, ids in pairs(steps) do for _, q in ipairs(ids) do routeQ[q] = true end end
    end
  end
  return routeQ[id] == true and not (RG.QuestLeftOut and RG.QuestLeftOut(id))
end
-- A dungeon's quests the guide doesn't collect for the run: RG.WEAVE_LEAVE[faction] = { [quest id] = true } (the
-- dungeon's own quest: what leads to it is left with it). Only the ones whose trips can't pay in that run; a quest
-- that merely costs a little more than its XP is worth stays: without those the bot's Horde characters were all
-- slower (tools/harness/README.md, "Measuring the dungeons"). One of them in your log is still done in the run and
-- handed in; the dungeon's own page and Dungeons list every quest, as before.
RG.WEAVE_LEAVE = {
  Alliance = {
    [4788] = true,    -- The Final Tablets (Lower Blackrock Spire): its chain goes through the Sunken Temple, which isn't run
    [4263] = true,    -- Incendius! (Blackrock Depths): Overmaster Pyron first, an elite, and back to the Burning Steppes for it
    [4322] = true,    -- Jail Break! (Blackrock Depths): opens after the run, at the end of The True Masters
    [4362] = true,    -- The Fate of the Kingdom (Blackrock Depths): opens after the run
    [378] = true,     -- The Fury Runs Deep (The Stockade): The Dark Iron War in the Wetlands first
    [82084] = true,   -- A Lesson in Literacy (Zul'Farrak): a trip of its own for one quest
  },
  Horde = {
    [4788] = true,    -- The Final Tablets (Lower Blackrock Spire): its chain goes through the Sunken Temple, which isn't run
    [82084] = true,   -- A Lesson in Literacy (Zul'Farrak): a trip of its own for one quest
  },
}
-- a dungeon's plan (RG.PrepPlan) without them, nor one whose starting item you'd have to kill for first (the Damp
-- Note: the Dungeons view goes for it, the Ordered Guide doesn't)
local function toLoot(t)
  for _, s in ipairs(t.chain or {}) do if s.drops then return true end end
  return false
end
local function planOf(name)
  local plan = RG.PrepPlan(name)
  local leave = RG.WEAVE_LEAVE[faction()]
  if not (plan and plan.quests) then return plan end
  local out = {}
  for k, v in pairs(plan) do out[k] = v end
  out.quests = {}
  for _, t in ipairs(plan.quests) do if not (leave and leave[t.id]) and not toLoot(t) then out.quests[#out.quests + 1] = t end end
  return out
end
local work, workKey
local coll, collKey   -- (RG.WeaveCollect's)
function RG.WeaveWork()
  if not RG.WeaveOn() then return nil end
  local key = tostring(RG.StateGen and RG.StateGen() or 0) .. ":" .. level() .. ":" .. tostring(RG.BagGen and RG.BagGen() or 0)
  if work and workKey == key then return work end
  local w = { full = {}, keep = {}, pickups = {}, visitOf = {}, active = {} }
  for _, v in ipairs(RG.WeaveVisits()) do
    if collecting(v) then
      local vname = RG.WeaveName(v)
      w.active[#w.active + 1] = v
      for _, name in ipairs(v) do
        local ok, pw = pcall(function() return RG.PrepWork(planOf(name)) end)
        if ok and pw then
          for id in pairs(pw.full) do
            if not onRoute(id) then w.full[id] = true; w.visitOf[id] = w.visitOf[id] or vname end
          end
          for id in pairs(pw.keep) do w.keep[id] = true; w.visitOf[id] = w.visitOf[id] or vname end
          for _, p in ipairs(pw.pickups) do
            if (w.keep[p.id] or w.full[p.id]) and (not w.visitOf[p.id] or w.visitOf[p.id] == vname) then
              p.visit = vname
              w.pickups[#w.pickups + 1] = p
            end
          end
        end
      end
    end
  end
  if RG.PrepForget then RG.PrepForget() end   -- (its one-dungeon memo now holds another dungeon than the prep view's)
  work, workKey = w, key
  return w
end
function RG.WeaveForget() work, collKey = nil, nil end

-- The quests of a visit's dungeons (their lists), for the hand-ins after the run: { [id] = visit name }
local listed, listedFor
function listedOf(id)
  local vs = RG.WeaveVisits()
  if listedFor ~= vs then
    listed, listedFor = {}, vs
    for _, v in ipairs(vs) do
      for _, n in ipairs(v) do
        local dq = RG.DUNGEON_QUESTS and RG.DUNGEON_QUESTS[n]
        for _, list in ipairs({ dq and dq.quests or {}, dq and dq.extra or {} }) do
          for _, q in ipairs(list) do if q.id and not listed[q.id] then listed[q.id] = RG.WeaveName(v) end end
        end
      end
    end
  end
  return listed[id]
end
-- The visit a quest is collected for (nil: none)
function RG.WeaveQuestVisit(id)
  if not id then return nil end
  local w = RG.WeaveWork()
  return (w and w.visitOf[id]) or nil
end

-- The quests of a visit in your log: { done = { q, ... } (ready to hand in), left = { q, ... } (to finish inside) }
local function inLog(v)
  local w = RG.WeaveWork()
  local vname = RG.WeaveName(v)
  local out = { done = {}, left = {} }
  for _, q in ipairs(RG.MyQuests and RG.MyQuests() or {}) do
    if q.id and ((w and w.visitOf[q.id] == vname and w.keep[q.id]) or (not (w and w.full[q.id]) and listedOf(q.id) == vname)) then
      if q.complete then out.done[#out.done + 1] = q else out.left[#out.left + 1] = q end
    end
  end
  return out
end
RG.WeaveInLog = inLog

-- What's still to do before a visit's run: its quests to pick up, and the quests in your log that lead to one of its
-- quests (not finished yet)
local function pending(v)
  local w = RG.WeaveWork()
  if not w then return 0, 0 end
  local vname = RG.WeaveName(v)
  local picks, leads = 0, 0
  for _, p in ipairs(w.pickups) do if p.visit == vname then picks = picks + 1 end end
  for _, q in ipairs(RG.MyQuests and RG.MyQuests() or {}) do
    if q.id and not q.complete and w.full[q.id] and w.visitOf[q.id] == vname then leads = leads + 1 end
  end
  return picks, leads
end
-- Where a visit stands now: "collect" (you're its level, or past "Not now"; quests of it are still to pick up or lead to
-- one of its quests: the guide collects them, anywhere, for up to T.collect levels), "run" (quests of it are in your
-- log and nothing is left to collect, or the levels for it are up), or nil (not now: not its level, run, skipped, or
-- nothing of it to do)
local function phase(v)
  local L = level()
  local from = math.max(v.at, laterAt(v))
  if L < from or L > v.at + OUT or skipped(v) or ran(v) then return nil end
  local picks, leads = pending(v)
  local left = #inLog(v).left
  if (picks > 0 or leads > 0) and L < from + T.collect then return "collect" end
  if left > 0 then return "run" end
end
-- Where a visit stands, for the tracker's milestone and Journey > Quests (PlanView.lua): { phase ("collect", "run" or
-- nil), picks (its quests still to pick up), leads (quests in your log that lead to one), have (its quests in your
-- log), ready (of them, ready to hand in), skipped, ran, from (the level it's for, or "Not now"'s) }
function RG.WeaveStanding(v)
  if type(v) == "string" then v = RG.WeaveVisit(v) end
  if not v then return nil end
  local picks, leads = pending(v)
  local mine = inLog(v)
  return { phase = phase(v), picks = picks, leads = leads, have = #mine.left + #mine.done, ready = #mine.done,
    skipped = skipped(v), ran = ran(v), from = math.max(v.at, laterAt(v)), out = v.at + OUT }
end
-- The visit to run now
function RG.WeaveDue()
  if not RG.WeaveOn() then return nil end
  for _, v in ipairs(RG.WeaveVisits()) do if phase(v) == "run" then return v end end
end
-- The visit whose quests the guide collects now, as Dungeons does (Guide.lua plans it in its place):
-- RG.PrepWork's sets for its dungeons together, with visit = its name and order = each quest's place in its chains
-- (the planner orders the stops on another continent by it). nil: none.
function RG.WeaveCollect()
  if not RG.WeaveOn() then return nil end
  local key = tostring(RG.StateGen and RG.StateGen() or 0) .. ":" .. level() .. ":" .. tostring(RG.BagGen and RG.BagGen() or 0)
  if collKey == key then return coll or nil end
  coll, collKey = false, key
  for _, v in ipairs(RG.WeaveVisits()) do
    if phase(v) == "collect" then
      local w = { full = {}, keep = {}, pickups = {}, order = {}, visit = RG.WeaveName(v) }
      local n = 0
      for _, name in ipairs(v) do
        local ok, plan = pcall(planOf, name)
        local pw = ok and plan and RG.PrepWork(plan)
        if pw then
          for id in pairs(pw.full) do w.full[id] = true end
          for id in pairs(pw.keep) do w.keep[id] = true end
          for _, p in ipairs(pw.pickups) do w.pickups[#w.pickups + 1] = p end
          for id, i in pairs(RG.PrepOrder(plan)) do if not w.order[id] then w.order[id] = n + i end end
          n = n + 1000
        end
      end
      if RG.PrepForget then RG.PrepForget() end
      coll = w
      break
    end
  end
  return coll or nil
end

-- What the guide puts before its own plan (Guide.lua): the hand-ins of a dungeon's quests after the run, wherever
-- they are. { task, ... } (the planner's task shape, with wp and dungeon = the visit's name). The planner leaves out
-- any it already has. (Before the run, what's left to collect is RG.WeaveCollect's.)
function RG.WeaveStops()
  if not RG.WeaveOn() then return nil end
  local out = {}
  for _, q in ipairs(RG.MyQuests and RG.MyQuests() or {}) do
    local vname = q.complete and q.id and listedOf(q.id)
    local d = vname and RG.QDATA and RG.QDATA[q.id]
    if d and d.e and d.e[1] then
      out[#out + 1] = { act = "turnin", title = q.title, id = q.id, label = d.e[4], wp = { d.e[1], d.e[2], d.e[3], d.e[4] ~= "" and d.e[4] or q.title }, level = q.level, dungeon = vname }
    end
  end
  return out
end

-- The keys a visit needs to get in, in words ("Someone in the group needs The Scarlet Key (you have it)")
local function keyWords(v)
  local out, seen = {}, {}
  for _, n in ipairs(v) do
    for _, k in ipairs(RG.KeysFor and RG.KeysFor(n) or {}) do
      if k.need == "enter" and not seen[k.id] then
        seen[k.id] = true
        local st = RG.KeyState and RG.KeyState(k.id)
        out[#out + 1] = "Someone in the group needs " .. k.name .. ((st and st.have) and " (you have it)" or "")
      end
    end
  end
  return out
end
RG.WeaveKeyWords = keyWords

-- The "Run" step (Guide.lua's objective, when nothing of the dungeon's is left to pick up first): fills obj, true.
function RG.WeaveRun(obj)
  local v = RG.WeaveDue()
  if not v then return false end
  local vname = RG.WeaveName(v)
  local mine = inLog(v)
  obj.kind, obj.key, obj.visit = "run", "run:" .. vname, v
  obj.qtitle = vname
  obj.text = "Run " .. vname
  obj.qline = #mine.left .. " quest" .. (#mine.left == 1 and "" or "s") .. " to finish inside"
  local lines = {}
  for _, q in ipairs(mine.left) do lines[#lines + 1] = { text = q.title } end
  obj.lines = lines
  obj.wp = RG.WAYPOINTS and RG.WAYPOINTS.dungeons and RG.WAYPOINTS.dungeons[v[1]]
  local why = { "With a group: about " .. v.mins .. " minutes inside" }
  for _, k in ipairs(keyWords(v)) do why[#why + 1] = k end
  obj.why = table.concat(why, ". ") .. ". Skip: not now (back at level " .. (level() + LATER) .. "); right-click Skip: skip " .. vname .. " for good."
  obj.reqs, obj.count, obj.index = {}, 1, 1
  return true
end

-- Not now: back LATER levels from now
function RG.WeaveLater(v)
  if type(v) == "string" then v = RG.WeaveVisit(v) end
  if not v then return end
  RG.db.weaveLater = RG.db.weaveLater or {}
  RG.db.weaveLater[RG.WeaveName(v)] = level() + LATER
  RG.WeaveForget()
  if RG.Touch then RG.Touch() end
  if RG.Notify then RG.Notify(RG.WeaveName(v) .. ": not now, back at level " .. (level() + LATER)) end
end
-- Skip for good: the dungeon (each of the visit's) isn't recommended again, nor its quests collected. Lists the quests of
-- it in your log, to abandon if you like.
function RG.WeaveSkip(v)
  if type(v) == "string" then v = RG.WeaveVisit(v) or { v } end
  if not v then return end
  local vname = RG.WeaveName(v)
  local mine = inLog(v)
  for _, n in ipairs(v) do if RG.SkipDungeon then RG.SkipDungeon(n) end end
  RG.WeaveForget()
  if RG.Touch then RG.Touch() end
  local names = {}
  for _, q in ipairs(mine.left) do names[#names + 1] = q.title end
  RG.Print("Skipped " .. GOLD .. vname .. "|r: the guide won't send you there or collect its quests. " ..
    GREY .. "(Journey > Dungeons, or the tracker's dungeon menu, brings it back.)|r")
  if #names > 0 then RG.Print("Quests of it in your log you can abandon: " .. table.concat(names, ", ") .. ".") end
  if RG.Notify then RG.Notify("Skipped: " .. vname) end
end
