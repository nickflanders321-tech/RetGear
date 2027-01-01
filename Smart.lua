-- Waypath+ smart leveling: from where you are, your level, your quest log and what you said
-- matters in setup, pick the best questing zone to work on now and list the next best ones.
-- It only chooses between route entries that already exist, so every pick has full steps.
local _, RG = ...

-- Zones next to each other (a hop is a walk, run or ride of a few minutes). Both factions.
local LINKS = {
  { "Tirisfal Glades", "Silverpine Forest" }, { "Tirisfal Glades", "Western Plaguelands" }, { "Silverpine Forest", "Hillsbrad Foothills" },
  { "Hillsbrad Foothills", "Alterac Mountains" }, { "Hillsbrad Foothills", "Arathi Highlands" }, { "Hillsbrad Foothills", "The Hinterlands" },
  { "Alterac Mountains", "Western Plaguelands" }, { "Western Plaguelands", "Eastern Plaguelands" }, { "Arathi Highlands", "Wetlands" },
  { "Wetlands", "Loch Modan" }, { "Wetlands", "Dun Morogh" }, { "Dun Morogh", "Loch Modan" }, { "Loch Modan", "Badlands" },
  { "Badlands", "Searing Gorge" }, { "Searing Gorge", "Burning Steppes" }, { "Burning Steppes", "Redridge Mountains" },
  { "Redridge Mountains", "Duskwood" }, { "Redridge Mountains", "Elwynn Forest" }, { "Redridge Mountains", "Swamp of Sorrows" },
  { "Duskwood", "Stranglethorn Vale" }, { "Duskwood", "Westfall" }, { "Duskwood", "Elwynn Forest" }, { "Elwynn Forest", "Westfall" },
  { "Swamp of Sorrows", "Blasted Lands" }, { "Duskwood", "Deadwind Pass" }, { "Deadwind Pass", "Swamp of Sorrows" },
  { "Durotar", "The Barrens" }, { "The Barrens", "Mulgore" }, { "The Barrens", "Stonetalon Mountains" }, { "The Barrens", "Ashenvale" },
  { "The Barrens", "Thousand Needles" }, { "The Barrens", "Dustwallow Marsh" }, { "Stonetalon Mountains", "Ashenvale" },
  { "Stonetalon Mountains", "Desolace" }, { "Desolace", "Feralas" }, { "Feralas", "Thousand Needles" }, { "Thousand Needles", "Tanaris" },
  { "Tanaris", "Un'Goro Crater" }, { "Un'Goro Crater", "Silithus" }, { "Ashenvale", "Felwood" }, { "Ashenvale", "Azshara" },
  { "Ashenvale", "Darkshore" }, { "Darkshore", "Teldrassil", 2 }, { "Felwood", "Winterspring" }, { "Felwood", "Moonglade" },
  { "Dustwallow Marsh", "Wetlands", 3 }, { "The Barrens", "Stranglethorn Vale", 3 }, { "Tirisfal Glades", "Durotar", 3 },
  { "Westfall", "Stranglethorn Vale", 2 },
}
local ADJ = {}
for _, l in ipairs(LINKS) do
  local a, b, w = l[1], l[2], l[3] or 1
  ADJ[a] = ADJ[a] or {}; ADJ[b] = ADJ[b] or {}
  ADJ[a][b] = w; ADJ[b][a] = w
end

-- travel cost in hops from one zone to another (small Dijkstra; unknown zones count as far)
local cache = {}
local function hops(from, to)
  if from == to then return 0 end
  if not (ADJ[from] and ADJ[to]) then return 6 end
  cache[from] = cache[from] or (function()
    local dist, todo = { [from] = 0 }, { from }
    while #todo > 0 do
      table.sort(todo, function(a, b) return dist[a] < dist[b] end)
      local z = table.remove(todo, 1)
      for n, w in pairs(ADJ[z]) do
        if not dist[n] or dist[z] + w < dist[n] then dist[n] = dist[z] + w; todo[#todo + 1] = n end
      end
    end
    return dist
  end)()
  return cache[from][to] or 6
end
RG.ZoneHops = hops

-- How you weigh things, from the setup answers: work left, fit with your level, travel.
local PROFILES = {
  fast     = { work = 3.0, fit = 2.0, travel = 0.8, log = 2.5, label = "Fastest XP" },
  balanced = { work = 2.0, fit = 2.0, travel = 1.4, log = 3.0, label = "Balanced" },
  scenic   = { work = 1.5, fit = 2.0, travel = 2.2, log = 3.0, label = "Low travel" },
}
local function profile()
  local p = PROFILES[(RG.db and RG.db.goal) or "balanced"] or PROFILES.balanced
  local t = RG.db and RG.db.travel
  if t == "walk" then return { work = p.work, fit = p.fit, travel = p.travel * 1.6, log = p.log, label = p.label } end
  return p
end

local function hereZone()
  local z = RG.ZoneName()
  return z
end

-- Open steps of an entry that you can actually work on now, and how many of its quests are already in your log.
-- A step only counts when one of its quests is in your log or can be picked up right now: not grey, not waiting on
-- an earlier quest, a level, a profession or reputation. (Hand-written steps without a quest list always count.)
local function workOf(r, logIds)
  local key = r.zone .. "|" .. r.from
  local steps = RG.STEPS[key] or {}
  local sq = (RG.STEP_QUESTS or {})[key] or {}
  -- (done and in your log as the step check asks them, Quests.lua: the two ask about the same quests one after the
  -- other, and asked the same way the second gets the first's answer, RG.QuestHeld)
  local isDone = RG.QuestDone or (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or function() return false end
  local open, inLog = 0, 0
  for i = 1, #steps do
    if not RG.StepIsDone(r, i) then
      local ids = sq[i]
      local doable = not ids or #ids == 0
      for _, id in ipairs(ids or {}) do
        if logIds[id] then inLog = inLog + 1; doable = true
        elseif not doable and not isDone(id) then
          local d = RG.QDATA and RG.QDATA[id]
          if d and not d.rep and (not RG.QuestForMe or RG.QuestForMe(d)) and not (RG.HideProfQuest and RG.HideProfQuest(id)) and not (RG.QuestIsGrey and RG.QuestIsGrey(d.l) and not (RG.GreyButNeeded and RG.GreyButNeeded(id, isDone))) and not (RG.QuestHeld and RG.QuestHeld(id, d, isDone, nil, true)) then doable = true end
        end
      end
      if doable then open = open + 1 end
    end
  end
  return open, #steps, inLog
end

RG.SmartWorkOf = workOf   -- (the harness's bot asks it why a zone still counts)
-- Ranked options for right now: { { r = entry, score, why }, ... } best first.
local rankCache, rankAt, rankT, rk1, rk2, rk3, rk4, rk5, rk6, rk7, rk8
function RG.SmartRank()
  -- (asked several times per tracker refresh, and it walks every step of every zone for your level. Within one frame
  -- the answer is the same; from one frame to the next it is kept until something it depends on changes: RG.Epoch
  -- (Core.lua), and here your level, the zone you're in, how you weigh travel, the zone you're working on and whether
  -- the guide makes for a zone, RG.FOCUS. Callers only read it.)
  local now = GetTime and GetTime()
  if rankCache and now and rankAt == now then return rankCache end
  local epoch = RG.Epoch and RG.Epoch() or nil
  local db, T = RG.db or {}, RG.TRY or {}
  local lvl, zone, goal, travel, keep, late, focus, slow = UnitLevel and UnitLevel("player"), RG.ZoneName and RG.ZoneName(), db.goal, db.travel, T.stay and db.smartKey, T.late, T.focus, T.slow
  if rankCache and epoch and rankT == epoch and rk1 == lvl and rk2 == zone and rk3 == goal and rk4 == travel and rk5 == keep and rk6 == late and rk7 == focus and rk8 == slow then
    rankAt = now
    return rankCache
  end
  rankCache, rankAt, rankT = RG.SmartRankNow(), now, epoch
  rk1, rk2, rk3, rk4, rk5, rk6, rk7, rk8 = lvl, zone, goal, travel, keep, late, focus, slow
  return rankCache
end
-- The levels each zone's own quests suit, where they're far from the route's window (each zone alone, no travel: the
-- levels at which 60% of its quests can be done and they give within 10% of their best XP an hour, at the mobs' own
-- levels; the bot's facts, 2026-12-03). RG.TRY.fit (Profile.lua): the guide goes to a zone in these levels instead of
-- its route window's (true: every zone here; a set of zone names: those). Only when the guide goes there: the zone's
-- steps, its quests and saved progress stay the route entry's. Only the zones whose fit made the bot's four
-- characters of that side faster, each tried alone (tools/sources/BACKLOG.md has every zone's number): the others'
-- fits were slower (Stranglethorn by 5 hours for the Horde) or made no difference.
RG.FIT_WINDOWS = {
  Horde = { ["Thousand Needles"] = { 31, 36 }, ["Tanaris"] = { 46, 51 } },
  Alliance = { ["Feralas"] = { 44, 51 }, ["Tanaris"] = { 46, 51 }, ["Searing Gorge"] = { 47, 53 }, ["Winterspring"] = { 56, 60 } },
}
-- When the guide goes to a route entry: its levels { from, to }, or the fit's (RG.TRY.fit)
function RG.GuideWindow(r)
  local f = RG.TRY and RG.TRY.fit
  local w = f and r.kind == "zone" and RG.FIT_WINDOWS[(UnitFactionGroup and UnitFactionGroup("player")) or "Horde"]
  w = w and w[r.zone]
  if w and (f == true or (type(f) == "table" and f[r.zone])) then return w[1], w[2] end
  return r.from, r.to
end
-- The zones the guide makes for once you're the level, and stays in while they have something to do now, whatever the
-- ranking says: RG.FOCUS = { [zone] = level } (RG.TRY.focus, Profile.lua: true for these; a table of its own for a
-- bot run, the harness's --focus). Mount Hyjal from 57: more quests close together, and easy ones, than any other
-- zone of the last levels (the user, 2026-12-06). By the bot's clock a level there takes about 3.6 hours with hardly a
-- trip out, against 5.5 to 7.5 in Winterspring, Silithus and the Burning Steppes, and its quests last nearly to 60:
-- sixteen characters were 1.3 hours sooner at 60 (tools/harness/README.md, "Measuring the zones"). From 56 it was
-- 0.3 hours slower again with the dungeons on (2026-12-07).
-- Riverglades from 38: the best zone of the middle levels (the user, 2026-12-07). By the bot's clock a level there
-- takes 2.6 hours against 3 to 5 in the other zones of 36 to 44, and with the focus the guide gets about half a level
-- more out of it; the hours to 60 came out the same within the noise (from 36, 37 and 39 they were 0.4 to 0.6
-- hours worse than from 38: at 36 most of its quests are still 4 levels above you).
RG.FOCUS = { ["Riverglades"] = 38, ["Mount Hyjal"] = 57 }
local function focusAt(r)
  local f = RG.TRY and RG.TRY.focus
  if not f or r.kind ~= "zone" then return nil end
  return (type(f) == "table" and f or RG.FOCUS)[r.zone]
end
-- The zones the Ordered Guide leaves out (RG.TRY.slow, Profile.lua: true for these; a set of zone names of its own
-- for a bot run, the harness's --drop): the route has more quests than a character needs (a character is 60 with
-- about a million XP of quests untouched in the zones of 50 to 60), and by the bot's clock a level in these takes
-- far longer than in the other zones of the same levels, most of it on the road. Each zone was left out alone for the
-- eight characters of its side, then together with the others (2026-12-07; tools/harness/README.md, "Measuring the
-- zones"):
--   Alliance, the Burning Steppes: 6.8 hours a level against 3.6 to 5.5 in the zones around it. Without it all eight
--     were faster, by 2.1 hours. (Silithus, the Hinterlands and Thousand Needles made no difference or cost time;
--     Felwood, the Eastern Plaguelands or Silithus left out on top of it added nothing.)
--   Horde, Desolace: 3.9 hours a level, a third of it on the road, against 2.6 in Riverglades and 3.0 in
--     Stranglethorn. Without it the guide is in Riverglades two levels sooner and gets half a level more out of it; with
--     the two dungeons of 28 to 30 run at those levels (DungeonWeave.lua) all eight were faster, by 2.6 hours. (Felwood,
--     Un'Goro Crater and Winterspring were each about an hour faster left out alone, and no faster on top of it.)
-- The guide's own choice only: Zone Quests still does them, their quests in your log are still yours, a dungeon's
-- quests there are still collected for its run, and with nothing else left to do the guide goes there after all
-- (reach, below).
RG.ZONES_LEFT = {
  Alliance = { ["Burning Steppes"] = true },
  Horde = { ["Desolace"] = true },
}
local function leftOut(r)
  local s = RG.TRY and RG.TRY.slow
  if not s then return false end
  if type(s) == "table" then return s[r.zone] == true end
  local t = RG.ZONES_LEFT[(UnitFactionGroup and UnitFactionGroup("player")) or "Horde"]
  return (t and t[r.zone]) == true
end
RG.ZoneLeftOut = leftOut
-- reach: every questing zone of the route, whatever its levels (RG.TRY.reach, RG.SmartEntry below: asked only when
-- no zone of your level has anything to do now). A zone outside its levels ranks by how near its levels are, and
-- one the guide leaves out comes after every other.
function RG.SmartRankNow(reach)
  local lvl = UnitLevel and UnitLevel("player") or 1
  local p, here = profile(), hereZone()
  local logIds = {}
  for _, q in ipairs(RG.MyQuests and RG.MyQuests() or {}) do if q.id then logIds[q.id] = true end end
  local out = {}
  -- (RG.TRY, Profile.lua. stay = N: the zone you're working on stays in the running N levels past its range while
  -- quests of it are in your log: you aren't sent away with a log full of its quests, which then sit there until the
  -- log is full. late = N: every zone does, N levels past its range)
  local T = RG.TRY or {}
  local keep = T.stay and RG.db and RG.db.smartKey
  for _, r in ipairs(RG.ROUTE or {}) do
    -- (questing zones only: dungeons are the tracker's "Recommended dungeons", never a step of the guide)
    local from, rto = RG.GuideWindow(r)
    local fa = focusAt(r)
    if fa and fa < from then from = fa end
    local to = rto + (T.late or 0)
    local kept = keep and lvl > to and lvl <= to + T.stay and keep == r.zone .. "|" .. r.from
    local inside = lvl >= from - 1 and (lvl <= to or kept)
    local slow = r.kind == "zone" and leftOut(r)
    if r.kind == "zone" and (reach or (inside and not slow)) then
      local open, total, inLog = workOf(r, logIds)
      if open > 0 and (not kept or inLog > 0) then
        local mid = (from + rto) / 2
        local fit = 1 - math.min(1, math.abs(lvl - mid) / math.max(4, (rto - from)))
        if lvl < from then fit = fit - 0.3 end
        if not inside then fit = -0.15 * ((lvl < from and (from - lvl)) or (lvl - to)) end
        local work = total > 0 and (open / total) or 0.5
        local d = hops(here, r.zone)
        if RG.db and RG.db.travel ~= "walk" and r.fp and RG.KnowsFP and RG.KnowsFP(r.fp) then d = math.min(d, 1) end
        local score = p.work * work + p.fit * fit + p.log * math.min(1, inLog / 3) - p.travel * d * 0.35
        if slow then score = score - 100 end
        local why = {}
        if inLog > 0 then why[#why + 1] = inLog .. " quest" .. (inLog > 1 and "s" or "") .. " already in your log" end
        if d == 0 then why[#why + 1] = "you're here" elseif d <= 1 then why[#why + 1] = "next door" elseif d >= 6 then why[#why + 1] = "a long way from here" else why[#why + 1] = d .. " zones away" end
        why[#why + 1] = open .. " step" .. (open == 1 and "" or "s") .. " you can do now"
        if not inside or slow then why[#why + 1] = "the zones of your level have nothing to do now" end
        out[#out + 1] = { r = r, score = score, why = table.concat(why, ", "), hops = d, focus = (fa and lvl >= fa) or nil, slow = slow or nil }
      end
    end
  end
  table.sort(out, function(a, b)
    if math.abs(a.score - b.score) > 0.001 then return a.score > b.score end
    return (a.r._i or 0) < (b.r._i or 0)
  end)
  return out
end

-- Does the tracker have something to do in this entry now: a quest line of an open step that isn't waiting ("later")?
-- (One in another zone counts: a quest in your log to finish there still belongs to this zone's work, and leaving the
-- zone for it filled the bot's quest log with every zone's quests.) The ranking above counts work more loosely (any quest of a step in your log), so a zone
-- could rank as having work while the tracker could only show a dead end there (in Felwood, Salve via Hunting that
-- Maybess Riverbreeze didn't offer): the pick asks this too. (Asked of a few entries per refresh; kept for the frame.)
local nowMemo, nowT = {}, nil
local function workNow(r)
  if not (RG.StepQuestLines and RG.STEPS) then return true end
  -- (kept while nothing a quest can wait on has changed: RG.Epoch, Core.lua)
  local t = RG.Epoch and RG.Epoch() or (GetTime and GetTime())
  if t ~= nowT then nowMemo, nowT = {}, t end
  local key = r.zone .. "|" .. r.from
  if nowMemo[key] ~= nil then return nowMemo[key] end
  local mine = RG.MyQuests and RG.MyQuests()
  local yes = false
  for i = 1, #(RG.STEPS[key] or {}) do
    if not RG.StepIsDone(r, i) then
      local ql = RG.StepQuestLines(r, i, mine)
      if not ql then yes = true break end   -- (a hand-written step: it always counts)
      for _, l in ipairs(ql) do if l.act ~= "later" then yes = true break end end
      if yes then break end
    end
  end
  nowMemo[key] = yes
  return yes
end
RG.SmartWorkNow = workNow

-- (RG.TRY.visit, Profile.lua) A trip out of the zone waits for the visit. A hand-in or an objective of the zone you're
-- working on that is in another zone is a trip there and back, and the guide makes it as soon as the zone has nothing
-- nearer. When that other zone is one the guide is going to anyway (a zone of the route, in its levels now, with
-- something of its own to do there now), the trip waits: the hand-in is done on that visit, where the plan takes in
-- every quest of your log that ends or has an objective in the zone it's in. The step's line says so ("later"), so the
-- plan (Guide.lua buildTasks), the step's lines (Tracker.lua RG.StepQuestLines) and the zone pick (workNow, above) all
-- ask the same question here and agree. Not while you stand in that zone: then it's done now.
-- A zone only counts as "going there anyway" for work of its own, in the zone itself: two zones that each wait on a
-- trip to the other would otherwise both have nothing to do now.
-- Nothing waits once your quest log is this full (it holds 40): what waits sits in the log, and with 37 in it the
-- bot's Orc Mage was refused Mount Hyjal's pick-ups at 57 in one run of fifteen.
local LOG_FULL = 30
local function logFull() return #(RG.MyQuests and RG.MyQuests() or {}) >= LOG_FULL end
local visitMemo, visitKey = {}, nil
local function homeWork(r)
  local key = r.zone .. "|" .. r.from
  local mine = RG.MyQuests and RG.MyQuests()
  for i = 1, #(RG.STEPS[key] or {}) do
    if not RG.StepIsDone(r, i) then
      local ql = RG.StepQuestLines(r, i, mine, nil, true)
      if not ql then return true end   -- (a hand-written step: it always counts)
      for _, l in ipairs(ql) do
        if l.act ~= "later" and (not l.wp or RG.ZoneIs(RG.MapZone(l.wp[1]), r.zone)) then return true end
      end
    end
  end
  return false
end
function RG.VisitSoon(zone, entry)
  if not (zone and RG.STEPS and RG.StepQuestLines) then return false end
  local lvl = UnitLevel and UnitLevel("player") or 1
  local k = tostring(RG.Epoch and RG.Epoch() or (GetTime and GetTime())) .. ":" .. lvl
  if k ~= visitKey then visitMemo, visitKey = {}, k end
  local mk = zone .. "\0" .. (entry and (entry.zone .. "|" .. entry.from) or "")
  local hit = visitMemo[mk]
  if hit ~= nil then return hit end
  local ahead = type(RG.TRY.visit) == "number" and RG.TRY.visit or 0
  local yes = false
  visitMemo[mk] = false   -- (asked again while it's being worked out: no)
  for _, r in ipairs(RG.ROUTE or {}) do
    if r ~= entry and r.kind == "zone" and RG.ZoneIs(zone, r.zone) and not leftOut(r) then
      local from, to = RG.GuideWindow(r)
      if lvl >= from - 1 - ahead and lvl <= to and homeWork(r) then yes = true break end
    end
  end
  visitMemo[mk] = yes
  return yes
end
-- The zone a trip for something of this route entry waits for a visit to; nil when the trip is made now. By the zone,
-- or by a place in it.
function RG.ZoneWaits(entry, z)
  if not (RG.TRY and RG.TRY.visit and entry and z) then return nil end
  if RG.TrackerView and RG.TrackerView() ~= "guide" then return nil end
  if not RG.db or RG.db.smart == false then return nil end   -- (the route's own order doesn't go where the work is)
  if RG.ZoneIs(z, entry.zone) then return nil end
  local ez = RG.GuideEntryZone and RG.GuideEntryZone(entry)
  if ez and RG.ZoneIs(z, ez) then return nil end
  if z == (RG.ZoneName and RG.ZoneName()) or logFull() then return nil end
  return RG.VisitSoon(z, entry) and z or nil
end
function RG.TripWaits(entry, wp)
  if not (RG.TRY and RG.TRY.visit and entry and wp and RG.MapZone) then return nil end
  return RG.ZoneWaits(entry, RG.MapZone(wp[1]))
end
-- A quest of your log with objectives still to do: the zone it waits for a visit to, when none of its spots is in this
-- route entry's zone and one of the zones they are in is a zone the guide is going to anyway (the first by name).
local awayOf, awaySpots
function RG.QuestWaits(entry, title)
  if not (RG.TRY and RG.TRY.visit and entry and title and RG.MapZone) then return nil end
  local spots = RG.QuestSpots and RG.QuestSpots() or {}
  if awaySpots ~= spots then
    awayOf, awaySpots = {}, spots
    for _, sp in ipairs(spots) do
      local z = not sp.turnin and sp.wp and RG.MapZone(sp.wp[1])
      if z then
        local t = awayOf[sp.quest]
        if not t then t = {}; awayOf[sp.quest] = t end
        if not t[z] then t[z] = true; t[#t + 1] = z end
      end
    end
    for _, t in pairs(awayOf) do table.sort(t) end
  end
  local zs = awayOf[title]
  if not zs then return nil end
  local ez = RG.GuideEntryZone and RG.GuideEntryZone(entry)
  for _, z in ipairs(zs) do if RG.ZoneIs(z, entry.zone) or (ez and RG.ZoneIs(z, ez)) then return nil end end
  for _, z in ipairs(zs) do
    local w = RG.ZoneWaits(entry, z)
    if w then return w end
  end
  return nil
end

-- (RG.TRY.errand, Profile.lua) An errand in a capital waits for you to pass it. A hand-in in Orgrimmar, Undercity or
-- Thunder Bluff is a trip of its own from wherever the guide is working, and a class quest's steps were only ever a
-- line beside the route. Every zeppelin lands beside a capital and most flights across a continent start in one, so:
-- such an errand is done when you're in the city, or when the way to the zone the guide is working on takes you
-- through it or past it (you leave from its flight master, or its zeppelin tower); until then it waits, for at most
-- RG.TRY.errand levels (2), after which it is a trip of its own as before. The plan (Guide.lua), the step's line
-- (Tracker.lua) and the zone pick ask RG.ErrandWaits and agree.
local CITY = { ["Orgrimmar"] = true, ["Undercity"] = true, ["Thunder Bluff"] = true, ["Stormwind City"] = true, ["Ironforge"] = true, ["Darnassus"] = true }
local CITY_OF = { ["Orgrimmar"] = "Orgrimmar", ["Durotar"] = "Orgrimmar", ["Undercity"] = "Undercity", ["Tirisfal Glades"] = "Undercity",
  ["Thunder Bluff"] = "Thunder Bluff", ["Mulgore"] = "Thunder Bluff", ["Stormwind City"] = "Stormwind City", ["Elwynn Forest"] = "Stormwind City",
  ["Ironforge"] = "Ironforge", ["Dun Morogh"] = "Ironforge", ["Darnassus"] = "Darnassus", ["Teldrassil"] = "Darnassus" }
function RG.ErrandCity(wp)
  local z = wp and RG.MapZone and RG.MapZone(wp[1])
  return z and CITY[z] and z or nil
end
-- The capitals you're in or pass on the way from where you are to the zone the guide is working on: { [city] = true }.
local wayMemo, wayKey
function RG.CitiesOnWay()
  local here = RG.ZoneName and RG.ZoneName() or ""
  -- (the zone the guide picked last, not RG.CurrentRouteEntry: the pick itself asks this, through the steps' lines)
  local sk, r = RG.db and RG.db.smartKey, nil
  for _, e in ipairs(sk and RG.ROUTE or {}) do if e.zone .. "|" .. e.from == sk then r = e break end end
  local to = r and ((RG.GuideEntryZone and RG.GuideEntryZone(r)) or r.zone)
  local key = here .. ">" .. tostring(to) .. ">" .. tostring(RG.Epoch and RG.Epoch() or (GetTime and GetTime()))
  if wayKey == key and wayMemo then return wayMemo end
  local set = {}
  if CITY[here] then set[here] = true end
  if to and here ~= "" and not RG.ZoneIs(here, to) and RG.TravelPath then
    local zones = RG.TravelPath(to)
    -- (a zone whose flight master or zeppelin tower is its capital's: when you come into it or leave it by one of those)
    local prev = here
    for i, n in ipairs(zones or {}) do
      local by = n.how == "fly" or n.how == "ride" or n.how == "hearth"
      if by and CITY_OF[prev] then set[CITY_OF[prev]] = true end
      if by and CITY_OF[n.zone] then set[CITY_OF[n.zone]] = true end
      if CITY[n.zone] then set[n.zone] = true end
      prev = n.zone
    end
  end
  wayMemo, wayKey = set, key
  return set
end
-- The city an errand (a quest's hand-in or pick-up at wp) waits to be passed; nil when it's done now: you're there, it's
-- on your way, it has waited its levels, or it isn't in a capital at all.
function RG.ErrandWaits(id, wp)
  local n = RG.TRY and RG.TRY.errand
  if not (n and id and wp and RG.db) then return nil end
  if RG.TrackerView and RG.TrackerView() ~= "guide" then return nil end
  if RG.db.smart == false then return nil end
  local city = RG.ErrandCity(wp)
  if not city or RG.CitiesOnWay()[city] or logFull() then return nil end
  local lvl = UnitLevel and UnitLevel("player") or 1
  local at = RG.db.errandAt
  if not at then at = {}; RG.db.errandAt = at end
  if not at[id] then at[id] = lvl end
  if lvl - at[id] >= (type(n) == "number" and n or 2) then return nil end
  return city
end

-- (RG.TRY.reach) The same of every zone of the route, for when no zone of your level has anything to do now: kept
-- as the ranking is, while nothing a quest can wait on changes and you're the same level in the same zone.
local reachCache, reachKey
local function reachRank()
  local key = tostring(RG.Epoch and RG.Epoch() or (GetTime and GetTime())) .. ":" .. tostring(UnitLevel and UnitLevel("player")) .. ":" .. tostring(RG.ZoneName and RG.ZoneName()) ..
    ":" .. tostring(RG.TRY and RG.TRY.slow)
  if not reachCache or reachKey ~= key then reachCache, reachKey = RG.SmartRankNow(true), key end
  return reachCache
end
-- (RG.TRY.list, Profile.lua) The Ordered Guide's zones in an order planned beforehand for your race and class
-- (Routes/ZoneLists.lua, made by tools/harness/weave/lists.sh from the bot's own runs; tools/harness/README.md, "Zone
-- by zone"). The bot's run with the zone ranking is 213 visits to 34 zones, 29 of its 129 hours getting from one to
-- the next; the same quests planned zone by zone outside the game (in a zone everything that can be done there, then
-- the next zone of a list found by search) come to 114 visits and 105 hours on the bot's own clock, and the guide
-- itself on such a list is 12 to 14 hours sooner at 60 for every one of the bot's sixteen characters.
--   RG.ZONE_LIST = { zone names in order (the game's), level = { [i] = the level the plan came to zone i at },
--     keep = { [quest id] = true: the plan's own quests, the only ones picked up on the list },
--     at / work = { [quest id] = the level the plan took the quest at / first worked on it }, early = 1 }
--   RG.db.listAt: the place in it; RG.db.listHold: the level it waits at; RG.db.listOff: why it was given up.
-- The plan the card comes from (Guide.lua buildTasks) is the list's zone, whatever the route entry, with every route
-- quest that can be picked up there, and it leaves the zone for nothing but a class quest or a full quest log. When
-- the card has nothing left there the list moves on (RG.ListTick, asked by RG.Objective each time it's worked out):
--   - to the next zone, once the card has had nothing for LIST_WAIT seconds (not at login, in a dungeon, on a flight
--     or dead: the card is empty then for other reasons);
--   - not to a zone the plan came to more than LIST_AHEAD levels above you: the list waits (RG.db.listHold) and the
--     zone ranking picks, until the list's own zone has something again or your next level;
--   - and when you come to a zone LIST_DROP levels or more above the level the plan came to it at, the list goes on to
--     the place its plan was at your level (RG.TRY.jump, listOn). A character who stays in a zone while it has work
--     falls behind its plan: an Undead Priest's list was still on the Barrens (planned for 15) at 22, moved on to
--     Undercity (18) and was given up, and the ranking sent the Priest back to the Barrens (the user, 2026-12-20).
--     With jump off, the list is given up for good there (RG.db.listOff = "ahead"): a character with rested XP
--     outgrows its plan, and played in the list's order it was slower than the ranking from a quarter more XP (the
--     user, 2026-12-08: dropping back to the ranking was fine then).
-- Past the list's end the ranking picks too. Zone Quests and My Quest Log never ask the list.
local LIST_WAIT, LIST_AHEAD, LIST_DROP = 3, 2, 4
RG.LIST_DROP = LIST_DROP
RG.ZONE_LIST = RG.ZONE_LIST or nil
local listFor   -- (the character's list was looked for: once)
local listSync   -- (below)
-- (a list's signature, kept with the character's place in it: RG.db.listSig)
local function listSig(z)
  local h = #z
  for i = 1, #z do h = (h * 31 + z:byte(i)) % 16777213 end
  return h
end
local function listInstall()
  if listFor then
    if RG.ZONE_LIST and RG.db then listSync(RG.ZONE_LIST, RG.db) end
    return
  end
  listFor = true
  local all = RG.ZONE_LISTS
  RG.ZONE_LISTS = nil   -- (the other characters' lists: not kept)
  if RG.ZONE_LIST or not all then return end
  local src = all[tostring(RG.PLAYER_RACE) .. "|" .. tostring(RG.PLAYER_CLASS)] or all[tostring(RG.PLAYER_RACE)]
  if type(src) == "string" then src = all[src] end   -- (the same list as another character's)
  if not src then return end
  local L = { level = {}, keep = {}, at = {}, work = {}, early = 1 }
  for zone, lv in tostring(src.z or ""):gmatch("([^;=]+)=(%d+)") do L[#L + 1] = zone; L.level[#L] = tonumber(lv) end
  for id, a, w in tostring(src.q or ""):gmatch("(%d+):(%d+):(%d+)") do
    id = tonumber(id)
    L.keep[id], L.at[id], L.work[id] = true, tonumber(a), tonumber(w)
  end
  if #L > 0 then
    L.sig = listSig(tostring(src.z or ""))
    RG.ZONE_LIST = L
    if RG.db then listSync(L, RG.db) end
  end
end
-- (a class quest is the list's whatever its plan took: its trainer's quests aren't the plan's to leave out)
local keepOf = setmetatable({}, { __mode = "k" })
function RG.ListKeep()
  local L = RG.ZONE_LIST
  local raw = L and L.keep
  if not raw then return nil end
  local k = keepOf[raw]
  if not k then
    k = setmetatable({}, { __index = function(_, id) local d = RG.QDATA and RG.QDATA[id]; return (raw[id] or (d and d.cq)) and true or nil end })
    keepOf[raw] = k
  end
  return k
end
-- the place for a character who comes to the list at this level: the visit the plan was on then
local function listStart(L, lvl)
  for i = 1, #L do
    local nxt = L.level[i + 1]
    if not nxt or nxt > lvl then return i end
  end
  return #L
end
-- A list planned again (Routes/ZoneLists.lua: the Horde's for Razorfen Kraul at 30, 2026-12-22) has other zones at each
-- place, so RG.db.listAt is a place in the list its signature (RG.db.listSig) says. When the list isn't that one, the
-- place is found again for your level, as for a character new to the list (a wait and a list given up as outgrown are
-- forgotten; one finished stays so past the new list's last level). A place kept before there were signatures stays
-- where it is unless it's no place for your level: a zone the plan came to more than LIST_AHEAD levels above you, or
-- LIST_DROP or more below. (A list the bot gives, --zone-list, has no signature: nothing is moved.)
function listSync(L, db)
  if not L.sig or db.listSig == L.sig then return end
  local had = db.listSig
  db.listSig = L.sig
  if not db.listAt then return end
  local lvl = UnitLevel and UnitLevel("player") or 1
  local pl = L.level[db.listAt]
  if had == nil and pl and pl <= lvl + LIST_AHEAD and lvl - pl < LIST_DROP then return end
  db.listAt, db.listHold = listStart(L, lvl), nil
  if db.listOff and not (db.listOff == "over" and lvl >= (L.level[#L] or 0)) then db.listOff = nil end
  if RG.Touch then RG.Touch() end
end
-- (RG.TRY.jump: a list given up as outgrown, by a version without the rule or with it off, is taken up again at the
-- place its plan was at your level)
local function listRevive(L, db)
  if db.listOff == "ahead" and RG.TRY.jump then
    db.listOff, db.listHold = nil, nil
    db.listAt = math.max(db.listAt or 1, listStart(L, UnitLevel and UnitLevel("player") or 1))
  end
end
-- The character's list when the guide goes by it at all. Not with the guide's dungeons switched off (RG.TRY.dungeons):
-- the lists are planned with the dungeons in them, and without those the zone ranking is faster (138.4 and 137.0 h, 7 h
-- better for both sides than on the lists before 2026-12-30; on the new ones the Horde would take 144.9).
-- Its place in the list is forgotten then: switched on again, it's found for the level of that day. (A list without a
-- signature is one the bot gives, --zone-list: that is followed whatever the dungeons.)
local function listUsed()
  if not (RG.TRY and RG.TRY.list and RG.db and RG.db.smart ~= false) then return nil end
  listInstall()
  local L = RG.ZONE_LIST
  if L and L.sig and not RG.TRY.dungeons then RG.db.listAt, RG.db.listHold = nil, nil return nil end
  return L
end
function RG.ListZone()
  local L, db = listUsed(), RG.db
  if L then listRevive(L, db) end
  if not L or db.listOff or db.listHold then return nil end
  if not db.listAt then db.listAt = listStart(L, UnitLevel and UnitLevel("player") or 1) end
  return L[db.listAt]
end
-- Is this quest one the list was planned with? (Profile.lua RG.QuestLeftOut: it isn't left out as not worth it then)
function RG.ListHas(id)
  local L = listUsed()
  return (L and L.keep and L.keep[id] and not RG.db.listOff) and true or false
end
-- Does the list come to this zone within its next n zones (any of them, without n)?
function RG.ListComes(zone, n)
  local list, at = RG.ZONE_LIST, RG.db and RG.db.listAt or 1
  if not (zone and list) then return false end
  for k = at + 1, math.min(#list, n and (at + n) or #list) do
    if list[k] == zone or RG.ZoneIs(list[k], zone) or RG.ZoneIs(zone, list[k]) then return true end
  end
  return false
end
-- The level the list comes to this zone at next (past its place now), and that place; nil when it isn't followed now
-- or doesn't come back there. (The tracker's "Also in your log": a quest handed in in Undercity is the plan's stop
-- there at 15, not left out.)
function RG.ListVisit(zone)
  if not (zone and RG.ListZone and RG.ListZone()) then return nil end
  local L, at = RG.ZONE_LIST, RG.db.listAt or 1
  for k = at + 1, #L do
    if L[k] == zone or RG.ZoneIs(L[k], zone) or RG.ZoneIs(zone, L[k]) then return L.level[k], k end
  end
  return nil
end
-- The level the list's plan first works on a quest in your log at, when the guide holds it back until then (nil: it
-- doesn't). The same rule as Guide.lua's listEarly(id, listWork): within ZONE_LIST.early levels it's done, and with
-- RG.TRY.ripe / here not one at or below your level either. (The tracker's "Also in your log": "at 17", not "left out")
function RG.ListLater(id)
  if not (id and RG.ListZone and RG.ListZone()) then return nil end
  local L = RG.ZONE_LIST
  local w = L.work and L.work[id]
  local lvl = UnitLevel and UnitLevel("player") or 1
  if not w or w <= lvl + (L.early or 1) then return nil end
  if RG.TRY.ripe or RG.TRY.here then
    local d = RG.QDATA and RG.QDATA[id]
    if d and d.l and d.l <= lvl then return nil end
  end
  return w
end
-- The next n stops of the planned order after the one it's on, each with what the guide will do there, as Journey >
-- Quests shows them: { { zone, level, at (its place in the list), items = { { act = "turnin" | "pickup" | "doing",
-- id, title, level, mine (in your log), wp, why } } } }. nil: the list isn't followed now.
-- The list keeps the zones and, for each of its quests, the level it was taken at and first worked on; not the stop
-- each was handed in at. That is worked out here the way the guide plays a zone (everything that can be done there):
--   - a quest in your log is handed in at the first stop in the zone of the one who takes it, once its objectives are
--     done: it's ready, or its objectives are in the zone the list is on now (done before the list moves on), or in a
--     zone of an earlier stop here (done there: "doing");
--   - a quest of the plan that isn't done or in your log is picked up at the first stop in its giver's zone from the
--     level the plan took it at (less ZONE_LIST.early), once what comes before it is done, in your log or picked up at
--     an earlier stop; it's handed in at the first stop in its finisher's zone from there on (the same stop, when the
--     finisher is in the giver's zone: one line, "Pick up").
-- Kept until your quest log, level or place in the list changes (RG.StateGen).
local stopsMemo, stopsKey
function RG.ListStops(n)
  if not (RG.ListZone and RG.ListZone()) then return nil end
  local L, db = RG.ZONE_LIST, RG.db
  local at = db.listAt or 1
  n = n or 5
  local key = tostring(RG.StateGen and RG.StateGen() or 0) .. ":" .. at .. ":" .. n
  if stopsMemo and stopsKey == key then return stopsMemo end
  local Q = RG.QDATA or {}
  local function zoneOf(p) return p and p[1] and RG.MapZone and RG.MapZone(p[1]) or nil end
  local function same(a, b) return a and b and (a == b or RG.ZoneIs(a, b) or RG.ZoneIs(b, a)) end
  local stops = {}
  for k = at + 1, math.min(#L, at + n) do stops[#stops + 1] = { zone = L[k], level = L.level[k], at = k, items = {} } end
  if #stops == 0 then stopsMemo, stopsKey = stops, key return stops end
  -- the first stop from index `from` on in zone z (and, with lvl, at that level or later)
  local function stopIn(z, from, lvl)
    if not z then return nil end
    for i = from or 1, #stops do
      local s = stops[i]
      if same(s.zone, z) and (not lvl or (s.level or 0) + (L.early or 1) >= lvl) then return i end
    end
  end
  local function add(i, it) local s = stops[i]; s.items[#s.items + 1] = it end
  local function isDone(id) return RG.QuestDone and RG.QuestDone(id) or false end
  local here = L[at]
  local inLog, has = {}, {}
  -- where each quest in your log is done: the objectives' zone (the first spot of each that isn't its hand-in)
  local spotZone = {}
  for _, sp in ipairs(RG.QuestSpots and RG.QuestSpots() or {}) do
    if not sp.turnin and sp.quest and spotZone[sp.quest] == nil and sp.wp then spotZone[sp.quest] = zoneOf(sp.wp) or false end
  end
  for _, q in ipairs(RG.MyQuests and RG.MyQuests() or {}) do
    if q.id then
      inLog[q.id], has[q.id] = true, true
      local d = Q[q.id]
      local ez = d and zoneOf(d.e)
      if not q.failed and ez and not same(ez, here) then
        local doneBy = 0   -- (the stop its objectives are done by: 0, before the list moves on)
        if not q.complete then
          local z = spotZone[q.title]
          if z and not same(z, here) then
            local i = stopIn(z, 1)
            if i then add(i, { act = "doing", id = q.id, title = q.title, level = q.level, mine = true }); doneBy = i
            else doneBy = nil end
          elseif not z then doneBy = nil end
        end
        local i = doneBy and stopIn(ez, math.max(1, doneBy))
        if i then add(i, { act = "turnin", id = q.id, title = q.title, level = q.level, mine = true }) end
      end
    end
  end
  -- the plan's own quests, in the order of the level it took them at
  local plan = {}
  -- (not one you abandoned for good: Profile.lua RG.QuestAbandoned. One dropped as too hard comes back in a level or two)
  local function dropped(id)
    if RG.CaughtUp and RG.CaughtUp(id) then return true end   -- (left out by a catch up: PlanView.lua)
    if not RG.QuestAbandoned then return false end
    local ab, back = RG.QuestAbandoned(id)
    return ab and not back
  end
  for id, lv in pairs(L.at or {}) do
    local d = Q[id]
    if not inLog[id] and d and not isDone(id) and RG.QuestForMe(d) and not dropped(id) then
      -- (not one you can never take now: the other branch taken, past its last level)
      local never = false
      if RG.QuestBlocked then never = select(2, RG.QuestBlocked(id, d, isDone, function(q) return inLog[q] or false end, true)) end
      if not never then plan[#plan + 1] = { id = id, lv = lv } end
    end
  end
  table.sort(plan, function(a, b) if a.lv ~= b.lv then return a.lv < b.lv end return a.id < b.id end)
  local gotAt = {}   -- (picked up at a stop here: quest id -> its stop)
  local function ready(d, i)
    local function ok(p) return isDone(p) or has[p] or (gotAt[p] and gotAt[p] <= i) end
    for _, p in ipairs(d.pg or {}) do if not ok(p) then return false end end
    if d.ps and #d.ps > 0 then
      local any = false
      for _, p in ipairs(d.ps) do if ok(p) then any = true break end end
      if not any then return false end
    end
    return true
  end
  for _ = 1, 2 do   -- (twice: a quest whose earlier one is picked up at a later stop is found the second time round)
    for _, p in ipairs(plan) do
      local d = Q[p.id]
      if not gotAt[p.id] then
        local sz = zoneOf(d.s)
        local i = stopIn(sz, 1, math.max(p.lv, d.r or 0))
        if i and ready(d, i) then
          gotAt[p.id] = i
          local ez = zoneOf(d.e)
          add(i, { act = "pickup", id = p.id, title = d.n, level = d.l, wp = d.s, why = (ez and not same(ez, sz)) and ez or nil })
          local j = ez and not same(ez, sz) and stopIn(ez, i + 1)
          if j then add(j, { act = "turnin", id = p.id, title = d.n, level = d.l, wp = d.e }) end
        end
      end
    end
  end
  -- hand-ins first, then what's picked up, then what's done there
  local ORDER = { turnin = 1, pickup = 2, doing = 3 }
  for _, s in ipairs(stops) do
    for i, it in ipairs(s.items) do it.n = i end
    table.sort(s.items, function(a, b)
      if ORDER[a.act] ~= ORDER[b.act] then return ORDER[a.act] < ORDER[b.act] end
      return a.n < b.n
    end)
  end
  stopsMemo, stopsKey = stops, key
  return stops
end
-- The list as the tracker says it: the zone, its place, how many; or why it isn't followed now ("hold": until your
-- next level, "ahead": you've outgrown the plan, "over": it's finished). nil: no list for this character, or the rule off.
function RG.ListState()
  local L, db = listUsed(), RG.db
  if not L then return nil end
  local zone = RG.ListZone()   -- (which finds the character's place the first time)
  if db.listOff then return nil, db.listOff end
  if db.listHold then return nil, "hold", L[(db.listAt or 1) + 1] end
  return zone, db.listAt or 1, #L
end
-- A place in the list, by hand (/wp list next, back; the bot's --zone-list): n places on (back: negative), the wait
-- and a list given up forgotten.
function RG.ListMove(n)
  listInstall()
  local L, db = RG.ZONE_LIST, RG.db
  if not (L and db) then return nil end
  db.listOff, db.listHold = nil, nil
  db.listAt = math.max(1, math.min(#L, (db.listAt or 1) + (n or 0)))
  if RG.TryChanged then RG.TryChanged() end
  return L[db.listAt]
end
-- The card was worked out: work = it has something for the list's zone. Moves the list on when it hasn't for a
-- while; true when the list changed (the card is then worked out again).
local emptySince, probeGen, probeAt
-- (the list moves on from the zone it's on: to the next, or it waits for a level when the next is too far above you)
local function listOn(L, db, lvl)
  if db.listAt >= #L then db.listOff = "over"
  else
    local nl = L.level[db.listAt + 1]
    if nl and nl > lvl + LIST_AHEAD then db.listHold = lvl
    else
      db.listAt = db.listAt + 1
      if nl and lvl - nl >= (RG.LIST_DROP or LIST_DROP) then
        -- (outgrown: on to where the plan was at your level, or given up with RG.TRY.jump off)
        if RG.TRY.jump then db.listAt = math.max(db.listAt, listStart(L, lvl))
        else db.listOff = "ahead" end
      end
    end
  end
  if RG.Touch then RG.Touch() end
end
-- Skip on the zone's last stop (StepView.lua): the list moves on now, as it would once the card is empty. Returns where
-- it was ({ at, hold, off }, for RG.ListBack: Unskip), or nil when the list isn't followed now.
function RG.ListLeave()
  if not (RG.ListZone and RG.ListZone()) then return nil end
  local L, db = RG.ZONE_LIST, RG.db
  local was = { at = db.listAt, hold = db.listHold, off = db.listOff }
  emptySince = nil
  listOn(L, db, UnitLevel and UnitLevel("player") or 1)
  return was
end
function RG.ListBack(was)
  local db = RG.db
  if not (was and db) then return end
  db.listAt, db.listHold, db.listOff = was.at, was.hold, was.off
  emptySince = nil
  if RG.Touch then RG.Touch() end
end
local LIST_PROBE = 15
function RG.ListTick(work, now)
  local L, db = listUsed(), RG.db
  if not L or db.listOff then return false end
  if RG.TrackerView and RG.TrackerView() ~= "guide" then emptySince = nil return false end
  local lvl = UnitLevel and UnitLevel("player") or 1
  if db.listHold then
    -- (it waits for a level: asked again at the next one, and before that whenever your quests have changed, at most
    -- every LIST_PROBE seconds: the zone it's on may have something again, a quest that opened or one handed in
    -- elsewhere. Asked without the card changing: RG.ListProbe, Guide.lua. Waiting the whole level cost the bot's
    -- Tauren Druid nine hours: the ranking's zone is a trip, and the list's own zone had work again long before.)
    local again = lvl > db.listHold
    if not again and RG.ListProbe then
      now = now or (GetTime and GetTime()) or 0
      local gen = RG.StateGen and RG.StateGen() or nil
      if gen ~= probeGen and (not probeAt or now < probeAt or now - probeAt >= LIST_PROBE) then
        probeGen, probeAt = gen, now
        again = RG.ListProbe() and true or false
      end
    end
    if not again then return false end
    db.listHold, emptySince = nil, nil
    if RG.Touch then RG.Touch() end
    return true
  end
  if not db.listAt then db.listAt = listStart(L, lvl) end
  if work then emptySince = nil return false end
  -- (the card is empty for other reasons in a dungeon, on a flight, dead, in a fight, and just after a loading screen)
  if (IsInInstance and IsInInstance()) or (RG.SafeCall and (RG.SafeCall(UnitOnTaxi, "player") or RG.SafeCall(UnitIsDeadOrGhost, "player")))
    or (InCombatLockdown and InCombatLockdown()) then emptySince = nil return false end
  now = now or (GetTime and GetTime()) or 0
  if not emptySince or now < emptySince then
    emptySince = now
    -- (asked again once the wait is up: standing still the card isn't worked out for minutes, and the tracker said "All
    -- done here" with nothing to do and nowhere to go until a click made it again. Tirisfal Glades, all done, after
    -- Silverpine at 16; the user, 2026-12-19)
    if C_Timer and C_Timer.After then
      C_Timer.After(LIST_WAIT + 0.2, function()
        if emptySince and RG.MarkObjectiveDirty and not (RG.CardsOnly and RG.CardsOnly()) then RG.MarkObjectiveDirty(); if RG.RefreshTracker then RG.RefreshTracker() end end
      end)
    end
    return false
  end
  if now - emptySince < LIST_WAIT then return false end
  emptySince = nil
  listOn(L, db, lvl)
  return true
end
-- The pick for the tracker; nil when the smart zone order is off or nothing fits (the route's order then decides).
local STAY = 1.5   -- how much better another zone must score before you're sent away from the one you're working on
function RG.SmartEntry()
  if not RG.db or RG.db.smart == false then return nil end
  -- (RG.TRY.list: the route entry of the list's zone, one with a step still open first; a zone with none, a capital,
  -- keeps the entry it was on: the plan is the zone's all the same)
  local lz = RG.ListZone()
  if lz then
    local pick, any
    for _, r in ipairs(RG.ROUTE or {}) do
      if r.kind == "zone" and (RG.ZoneIs(lz, r.zone) or (RG.GuideEntryZone and RG.GuideEntryZone(r) == lz)) then
        any = any or r
        if not pick then
          for i = 1, #(RG.STEPS[r.zone .. "|" .. r.from] or {}) do if not RG.StepIsDone(r, i) then pick = r break end end
        end
      end
    end
    pick = pick or any
    if pick then RG.db.smartKey = pick.zone .. "|" .. pick.from return pick end
    for _, r in ipairs(RG.db.smartKey and RG.ROUTE or {}) do if r.zone .. "|" .. r.from == RG.db.smartKey then return r end end
  end
  local list = RG.SmartRank()
  -- (a zone the guide makes for at its level, RG.FOCUS, comes before everything while it has something to do now)
  for _, o in ipairs(list) do
    if o.focus and workNow(o.r) then RG.db.smartKey = o.r.zone .. "|" .. o.r.from return o.r end
  end
  -- finish the zone you're working on while it still has something you can do now, unless another zone is much
  -- better for you (a wide zone like Stranglethorn mustn't hold you while the zones of your level go grey): no
  -- flip-flopping between zones
  local keep = RG.db.smartKey
  if keep then
    for _, o in ipairs(list) do
      if o.r.zone .. "|" .. o.r.from == keep and list[1] and list[1].score - o.score < STAY and workNow(o.r) then return o.r end
    end
  end
  -- the best zone where the tracker has something to do now (the best by score if none of the first few has)
  local best
  -- (with quests waiting for a level, RG.TRY, a zone can rank well with nothing to do now; then every zone is
  -- asked, not only the first few)
  local few = (RG.TRY and (RG.TRY.gate or RG.TRY.soloElite)) and 99 or 5
  for k, o in ipairs(list) do
    if k > few then break end
    if workNow(o.r) then best = o break end
  end
  -- (RG.TRY.reach) no zone of your level has anything to do now, but the route has more quests than a character
  -- needs: the guide reaches for a zone outside its levels with quests you can take (the one it reached for last
  -- while it has something; else the nearest in level), before it leaves you with nothing but killing for XP. The
  -- quests are still held to the guide's other rules: none too far above you, none gone grey, none left out.
  if RG.TRY and RG.TRY.reach and not (best and workNow(best.r)) then
    local rl, pick = reachRank(), nil
    for _, o in ipairs(rl) do if keep and not o.slow and o.r.zone .. "|" .. o.r.from == keep and workNow(o.r) then pick = o break end end
    if not pick then for _, o in ipairs(rl) do if workNow(o.r) then pick = o break end end end
    best = pick or best
  end
  best = best or list[1]
  if not best then RG.db.smartKey = nil return nil end
  RG.db.smartKey = best.r.zone .. "|" .. best.r.from
  return best.r
end

-- a line of other good options for the tracker
function RG.SmartAlternatives(skip)
  if RG.ListZone() then return {} end   -- (on its planned order the guide has no other zone as good: RG.TRY.list)
  local list, out = RG.SmartRank(), {}
  for _, o in ipairs(list) do
    if o.r ~= skip and #out < 2 then out[#out + 1] = o end
  end
  return out
end

-- ---------------------------------------------------------------------------------------------------------------------
-- What the tracker follows (the menu at its top, Settings > Tracker, /wp route):
--   "guide"  the ordered guide: the route, zone by zone (RG.db.smart: the smart zone order picks the zone)
--   "zone"   zone quests: one zone's route, the zone you're in or one you picked (RG.db.zonePick, until you log out)
--   "log"    my quest log: only the quests you have
-- With the leveling route switched off (an old setting), it's your quest log. The tracker can also show your
-- professions, preobtain a dungeon's quests, prepare for a raid or follow your gear upgrades instead (RG.db.trackerView =
-- "prof" / "dungeon", DungeonPrep.lua / "raid", Attunement.lua / "gear", GearTrack.lua / "misc", Library.lua);
-- picking one of the three goes back to it.
-- ---------------------------------------------------------------------------------------------------------------------
function RG.RouteMode()
  local db = RG.db
  if not db then return "log" end
  local s = db.routeStyle
  if s == "smart" or s == "guided" then   -- (saved by an older version: Smart and Guided are the ordered guide now)
    if s == "guided" then db.smart = false end
    db.routeStyle, s = "guide", "guide"
  end
  if not (RG.Opt and RG.Opt("routeGuide")) then return "log" end
  if s == "zone" or s == "log" then return s end
  return "guide"
end
function RG.TrackerView()
  local v = RG.db and RG.db.trackerView
  if v == "prof" or v == "dungeon" or v == "raid" or v == "gear" or v == "misc" then return v end
  return RG.RouteMode()
end
local MODE_NAME = { guide = "Ordered Guide", zone = "Zone Quests", log = "My Quest Log", prof = "Professions", dungeon = "Dungeons", raid = "Raids",
  gear = "Gear Guide", misc = "Misc" }
function RG.ModeName(m) return MODE_NAME[m or RG.TrackerView()] or "Waypath+" end

local function changed()
  -- (what you can pick up is asked as the Ordered Guide asks, or not: RG.QuestHeld)
  if RG.MarkQuestsDirty then RG.MarkQuestsDirty() end
  if RG.ForgetNextStep then RG.ForgetNextStep() end
  if RG.MarkObjectiveDirty then RG.MarkObjectiveDirty() end
  if RG.RefreshTracker then RG.RefreshTracker() end
  if RG.RefreshStepView then pcall(RG.RefreshStepView) end
  if RG.RefreshUI then RG.RefreshUI() end
end
RG.RouteChanged = changed

function RG.SetRouteMode(mode, quiet)
  if mode ~= "zone" and mode ~= "log" then mode = "guide" end
  RG.db.routeStyle = mode
  RG.db.smartKey, RG.db.trackerView, RG.db.prepBack = nil, nil, nil
  -- the guide and zone quests need the leveling route: picking one turns it on
  if mode ~= "log" and not RG.Opt("routeGuide") then RG.db.routeGuide = true end
  if not quiet then
    RG.Print(({ guide = "Ordered Guide: the tracker follows the route, zone by zone" .. (RG.db.smart == false and ", in its order." or " (the smart zone order picks the zone that suits you best)."),
      zone = "Zone Quests: the tracker follows one zone's route (" .. (RG.FollowZone() or "the zone you're in") .. "). Pick another zone at the top of the tracker.",
      log = "My Quest Log: the tracker follows only the quests you have." })[mode])
  end
  changed()
end
-- (older name) "smart" and "guided" are the ordered guide with the smart zone order on or off
function RG.SetRouteStyle(style, quiet)
  if style == "smart" or style == "guided" then RG.db.smart = style == "smart"; style = "guide" end
  RG.SetRouteMode(style, quiet)
end
-- back: the dungeon view was opened from the ordered guide's recommended dungeons, so it gets a line that goes back
function RG.SetTrackerView(view, back)
  if view == "prof" or view == "dungeon" or view == "raid" or view == "gear" or view == "misc" then
    RG.db.trackerView = view
    RG.db.prepBack = (view == "dungeon" and back) and true or nil
    if RG.PrepForget then RG.PrepForget() end
    changed()
  else RG.SetRouteMode(view, true) end
end

-- The smart zone order (the ordered guide picks the zone that suits your level, where you are and your quest log)
function RG.SmartToggle(on, quiet)
  RG.db.smart = on and true or false
  RG.db.smartKey = nil
  if not quiet then RG.Print(on and "Smart zone order on: the guide picks the zone that suits you best." or "Smart zone order off: the guide follows the route in its order.") end
  changed()
end

-- Zone Quests: the zone it follows. The one you picked (until you log out), else the one you're in. Second value:
-- true when you picked it.
-- Route entries that take in more than one of the game's zones (the Horde route's Western & Eastern Plaguelands)
RG.ZONE_PARTS = { ["Western & Eastern Plaguelands"] = { "Western Plaguelands", "Eastern Plaguelands" } }
-- Is z (a zone name, the game's) the zone f, or part of it?
function RG.ZoneIs(z, f)
  if z == nil or f == nil then return false end
  if z == f then return true end
  for _, n in ipairs(RG.ZONE_PARTS[f] or {}) do if n == z then return true end end
  return false
end
-- (one of a route entry's zones, yours or picked: that entry's, so it plans both)
local function wholeZone(z)
  for whole, parts in pairs(RG.ZONE_PARTS) do
    for _, n in ipairs(parts) do
      if n == z then
        for _, r in ipairs(RG.ROUTE or {}) do if r.zone == whole then return whole end end
      end
    end
  end
  return z
end
function RG.FollowZone()
  local p = RG.db and RG.db.zonePick
  if p and p ~= "" then return wholeZone(p), true end
  return wholeZone(RG.ZoneName and RG.ZoneName() or nil), false
end
function RG.SetZonePick(zone)
  if zone == "" then zone = nil end
  RG.db.zonePick = zone
  if zone and RG.RouteMode() ~= "zone" then RG.SetRouteMode("zone", true) else changed() end
end
do   -- a picked zone lasts until you log out (a /reload keeps it)
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_ENTERING_WORLD")
  f:SetScript("OnEvent", function(_, _, isLogin) if isLogin and RG.db then RG.db.zonePick = nil end end)
end

-- Dungeon quests: ones you can only finish inside a dungeon (the quests of each dungeon's list, picked up outside or
-- inside, and any your quest log files under a dungeon). The ordered guide and zone quests never show them: the guide
-- only quests, and recommends the dungeons for your level in a section of their own; a click there opens Preobtain
-- Dungeon Quests for that dungeon (DungeonPrep.lua), which does show them. My Quest Log shows the ones you've taken.
local dqIds, dqZones
function RG.IsDungeonQuest(id, zone)
  if not dqIds then
    dqIds, dqZones = {}, {}
    -- (the quest log files a dungeon's quests under the dungeon: these names, plus the route's own)
    for _, name in ipairs({ "Ragefire Chasm", "Wailing Caverns", "The Deadmines", "Deadmines", "Shadowfang Keep", "The Stockade",
      "Stormwind Stockade", "Blackfathom Deeps", "Gnomeregan", "Razorfen Kraul", "Scarlet Monastery", "Razorfen Downs", "Uldaman",
      "Zul'Farrak", "Maraudon", "The Temple of Atal'Hakkar", "Sunken Temple", "Blackrock Depths", "Blackrock Spire",
      "Lower Blackrock Spire", "Upper Blackrock Spire", "Stratholme", "Scholomance", "Dire Maul", "Molten Core", "Onyxia's Lair",
      "Blackwing Lair", "Zul'Gurub", "Ruins of Ahn'Qiraj", "Temple of Ahn'Qiraj", "Ahn'Qiraj", "Naxxramas" }) do dqZones[name] = true end
    for name, dq in pairs(RG.DUNGEON_QUESTS or {}) do
      dqZones[name] = true
      for _, list in ipairs({ dq.quests or {}, dq.extra or {} }) do
        for _, q in ipairs(list) do if q.id then dqIds[q.id] = true end end
      end
    end
    for _, r in ipairs(RG.ROUTE or {}) do if r.kind == "dungeon" then dqZones[r.zone] = true end end
    -- (the ones done inside that only lead to a quest of a list: The Horn of Xelthos)
    for q in pairs(RG.DUNGEON_INSIDE or {}) do dqIds[q] = true end
  end
  return (id and dqIds[id]) or (zone and dqZones[zone]) or false
end
-- left out: true for a dungeon quest the tracker's view shouldn't show (the ordered guide and zone quests)
function RG.DungeonQuestHidden(id, zone)
  if not RG.IsDungeonQuest(id, zone) then return false end
  local view = RG.TrackerView and RG.TrackerView() or "guide"
  return view == "guide" or view == "zone"   -- (not your quest log, nor a dungeon's own prep view)
end
-- Quests with a place of their own outside the route: a dungeon's (the dungeon views) and an off-route Misc line's
-- (Journey > Misc: the sleeping bag, Misc.lua; the bags' lines there stay in the guides). The ordered guide and zone
-- quests leave both out; a step doesn't wait for them.
function RG.QuestHiddenFromRoute(id, zone)
  if RG.DungeonQuestHidden(id, zone) then return true end
  local line = id and RG.MiscQuest and RG.MiscQuest(id)
  if line and line.offRoute then
    local view = RG.TrackerView and RG.TrackerView() or "guide"
    return view == "guide" or view == "zone"
  end
  return false
end
-- A dungeon you skipped (right-click on it under the guide's recommended dungeons): it isn't recommended again. The
-- dungeon menu of Preobtain Dungeon Quests still lists it, and picking it there brings it back.
function RG.DungeonSkipped(name) return RG.db and RG.db.dungeonSkip and RG.db.dungeonSkip[name] and true or false end
function RG.SkipDungeon(name, undo)
  RG.db.dungeonSkip = RG.db.dungeonSkip or {}
  RG.db.dungeonSkip[name] = (not undo) or nil
  if next(RG.db.dungeonSkip) == nil then RG.db.dungeonSkip = nil end
  changed()
end
-- The dungeons the ordered guide recommends now: the route's dungeons you're the level for (from the level to start
-- collecting their quests up to their last level) that still have quests for you. { list = { { name, from, to, dq,
-- left (quests not done yet), have (of those, in your log), pickup (of those, ones you can take now) }, ... },
-- skipped = { name, ... } (ones that would be here, skipped) }
function RG.RecommendedDungeons()
  local lvl = UnitLevel and UnitLevel("player") or 1
  local out, skipped, seen = {}, {}, {}
  for _, r in ipairs(RG.ROUTE or {}) do
    local dq = r.kind == "dungeon" and not seen[r.zone] and RG.DUNGEON_QUESTS and RG.DUNGEON_QUESTS[r.zone]
    if dq and #(dq.quests or {}) > 0 and lvl >= (dq.prep or r.from) and lvl <= r.to and not (RG.DungeonQuestsDone and RG.DungeonQuestsDone(dq)) then
      seen[r.zone] = true
      if RG.DungeonSkipped(r.zone) then skipped[#skipped + 1] = r.zone
      else
        local e = { name = r.zone, from = r.from, to = r.to, dq = dq, left = 0, have = 0, pickup = 0 }
        for _, q in ipairs(dq.quests) do
          local st = RG.QuestState and RG.QuestState((q[1]:gsub("%s*%(.-%)$", "")))
          if st ~= "done" then
            e.left = e.left + 1
            if st then e.have = e.have + 1
            elseif not q.id or not RG.QuestPrereqsMet or RG.QuestPrereqsMet(q.id) then e.pickup = e.pickup + 1 end
          end
        end
        out[#out + 1] = e
      end
    end
  end
  return { list = out, skipped = skipped }
end
