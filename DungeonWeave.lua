local _, RG = ...
-- Waypath+ dungeons in the Ordered Guide (RG.TRY.dungeons, Profile.lua; off until the bot's runs say it's faster).
-- The dungeons worth running on the way to 60 (RG.WEAVE): while you're near the level of one, the guide collects its
-- quests where it goes anyway (and the quests that lead to them), each pick-up saying it's only for that dungeon; once
-- you're the level, it sends you to fetch what's left of them and then to run it; after the run, to hand them in.
--   * Not now (the card's Skip on the "Run" step): it comes back 3 levels later.
--   * Skip for good (right-click Skip, on the run or on any of its pick-ups): the dungeon and its quests are left out
--     from then on, and the quests of it in your log are listed, to abandon if you like (never done for you). The
--     tracker's dungeon menu brings it back (RG.SkipDungeon, Smart.lua).
--   * A dungeon that needs a key to get in says so: someone in the group must have it.
-- Which dungeons and at what level: a first estimate (2026-12-06) with each dungeon's quests, the XP of a group's run
-- (cMaNGOS spawns, the original game's group XP), the average time of a run (Warcraft Logs' "Dungeon Durations" for
-- WoW Forever, 19 Nov 2026), 10 minutes to find a group, and the route's own XP an hour at that level (the bot's runs).
-- A dungeon is here when its first run saves time over questing for that side; one run each: a second never did.
-- Forever's own dungeons aren't here (nothing is known of their insides yet).
-- RG.WEAVE[faction] = { { dungeon (the route's name), more dungeons run in the same visit..., name = the visit's name,
--   at = the level to run it, mins = minutes inside }, ... }
RG.WEAVE = {
  Alliance = {
    { "Wailing Caverns", at = 17, mins = 71 },
    { "The Deadmines", at = 20, mins = 44 },
    { "Blackfathom Deeps", at = 24, mins = 58 },
    { "The Stockade", at = 27, mins = 21 },
    { "Gnomeregan", at = 32, mins = 59 },
    { "Scarlet Monastery Graveyard", "Scarlet Monastery Library", name = "Scarlet Monastery: Graveyard and Library", at = 32, mins = 31 },
    { "Scarlet Monastery Armory", "Scarlet Monastery Cathedral", name = "Scarlet Monastery: Armory and Cathedral", at = 37, mins = 41 },
    { "Razorfen Downs", at = 39, mins = 40 },
    { "Zul'Farrak", at = 45, mins = 42 },
    { "Maraudon", at = 46, mins = 70 },
    { "The Temple of Atal'Hakkar", at = 52, mins = 65 },
    { "Blackrock Depths", at = 52, mins = 89 },
    { "Lower Blackrock Spire", at = 55, mins = 51 },
    { "Stratholme Living", at = 58, mins = 43 },
  },
  Horde = {
    { "Ragefire Chasm", at = 18, mins = 32 },
    { "Wailing Caverns", at = 20, mins = 71 },
    { "Shadowfang Keep", at = 20, mins = 39 },
    { "Blackfathom Deeps", at = 24, mins = 58 },
    { "Razorfen Kraul", at = 31, mins = 35 },
    { "Scarlet Monastery Graveyard", "Scarlet Monastery Library", name = "Scarlet Monastery: Graveyard and Library", at = 31, mins = 31 },
    { "Scarlet Monastery Armory", "Scarlet Monastery Cathedral", name = "Scarlet Monastery: Armory and Cathedral", at = 36, mins = 41 },
    { "Zul'Farrak", at = 44, mins = 42 },
    { "Maraudon", at = 46, mins = 70 },
    { "The Temple of Atal'Hakkar", at = 51, mins = 65 },
    { "Blackrock Depths", at = 52, mins = 89 },
    { "Dire Maul East", at = 54, mins = 29 },
    { "Lower Blackrock Spire", at = 55, mins = 51 },
    { "Stratholme Living", at = 58, mins = 43 },
    { "Stratholme Undead", at = 58, mins = 43 },
  },
}
local EARLY = 8   -- levels before a dungeon's level that its quests are collected on the way
local OUT = 5     -- levels past it that it's still recommended
local LATER = 3   -- levels "Not now" puts it off
RG.WEAVE_GROUP_WAIT = 10   -- minutes to find a group (the estimate's, and the bot's)

local GOLD, GREY = RG.COLORS.GOLD, RG.COLORS.GREY
local function level() return UnitLevel and UnitLevel("player") or 1 end
local function faction() return (UnitFactionGroup and UnitFactionGroup("player")) or "Horde" end
function RG.WeaveName(v) return v and (v.name or v[1]) end
-- (RG.TRY.dungeons true: every dungeon of the list; a set of visit names: those only, the harness's --dungeon-only)
function RG.WeaveVisits()
  local all, only = RG.WEAVE[faction()] or {}, RG.TRY and RG.TRY.dungeons
  if type(only) ~= "table" then return all end
  local out = {}
  for _, v in ipairs(all) do if only[RG.WeaveName(v)] then out[#out + 1] = v end end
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
local function skipped(v)
  if RG.DungeonSkipped and RG.DungeonSkipped(RG.WeaveName(v)) then return true end
  for _, n in ipairs(v) do if RG.DungeonSkipped and RG.DungeonSkipped(n) then return true end end
  return false
end
local function ran(v)
  for _, n in ipairs(v) do if not (RG.DungeonRan and RG.DungeonRan(n)) then return false end end
  return true
end
local function laterAt(v) local l = RG.db and RG.db.weaveLater; return l and l[RG.WeaveName(v)] or 0 end
-- collecting its quests on the way
local function collecting(v)
  local L = level()
  return L >= v.at - EARLY and L <= v.at + OUT and not skipped(v) and not ran(v)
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
        local ok, pw = pcall(function() return RG.PrepWork(RG.PrepPlan(name)) end)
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
local listed
local function listedOf(id)
  if not listed then
    listed = {}
    for _, fac in pairs(RG.WEAVE) do
      for _, v in ipairs(fac) do
        for _, n in ipairs(v) do
          local dq = RG.DUNGEON_QUESTS and RG.DUNGEON_QUESTS[n]
          for _, list in ipairs({ dq and dq.quests or {}, dq and dq.extra or {} }) do
            for _, q in ipairs(list) do if q.id and not listed[q.id] then listed[q.id] = RG.WeaveName(v) end end
          end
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
local LEADS_WAIT = 2   -- levels the guide spends collecting a dungeon's quests, once you're its level
-- Where a visit stands now: "collect" (you're its level, or past "Not now"; quests of it are still to pick up or lead to
-- one of its quests: the guide collects them, anywhere, for up to LEADS_WAIT levels), "run" (quests of it are in your
-- log and nothing is left to collect, or the levels for it are up), or nil (not now: not its level, run, skipped, or
-- nothing of it to do)
local function phase(v)
  local L = level()
  local from = math.max(v.at, laterAt(v))
  if L < from or L > v.at + OUT or skipped(v) or ran(v) then return nil end
  local picks, leads = pending(v)
  local left = #inLog(v).left
  if (picks > 0 or leads > 0) and L < from + LEADS_WAIT then return "collect" end
  if left > 0 then return "run" end
end
-- The visit to run now
function RG.WeaveDue()
  if not RG.WeaveOn() then return nil end
  for _, v in ipairs(RG.WeaveVisits()) do if phase(v) == "run" then return v end end
end
-- The visit whose quests the guide collects now, as Dungeon Quest Prep does (Guide.lua plans it in its place):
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
        local ok, plan = pcall(RG.PrepPlan, name)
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
