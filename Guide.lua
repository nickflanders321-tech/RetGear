-- Waypath+ guide brain: one "current objective" that the arrow, tracker and window all read,
-- a route planner over your quest log, a requirements checklist, worth-it ratings,
-- "what's near me", your own goals, party sharing and a play-test log.
local _, RG = ...
local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY
local R_NEAR = 70        -- yards: tasks this close to each other share one stop
local CHAIN_GO = 400     -- yards: a stop of a quest chain you're in this close comes before quests on their own
local CHAIN_RECENT = 1200   -- seconds: a quest whose earlier part you handed in this recently is a chain you're in
local CHAIN_MAX = 24     -- tasks a quest chain's next quests may add to a plan (see buildTasks)
local SAME_MOB_YD = 1500 -- yards: an objective waits for a quest to pick up that wants the same mob, when its giver is this close to the mob
local chainNear, chainWps, inChain   -- (defined further down, used by buildTasks and the planner)
local RUN = 7            -- yards per second on foot
local ACT_RANK = { turnin = 1, pickup = 2, doing = 3 }

local function opt(k) return RG.Opt and RG.Opt(k) end
local function dist(ax, ay, bx, by) local dx, dy = ax - bx, ay - by; return math.sqrt(dx * dx + dy * dy) end
local function isDone(id) return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id) end
-- Is a point within 40 yards (or r) of one of the plan's spots? The spots are filed in cells that size, so a point is
-- only compared with the spots in its own cell and the ones around it. Returns the question as a function of a point.
local function nearPlanOf(tasks, r)
  r = r or 40
  local cells = {}
  for _, t in ipairs(tasks) do
    for _, u in ipairs(t.pts) do
      local k = math.floor(u.x / r) * 65536 + math.floor(u.y / r)
      local c = cells[k]; if not c then c = {}; cells[k] = c end
      c[#c + 1] = u
    end
  end
  return function(p)
    local cx, cy = math.floor(p.x / r), math.floor(p.y / r)
    for dx = -1, 1 do
      for dy = -1, 1 do
        for _, u in ipairs(cells[(cx + dx) * 65536 + (cy + dy)] or {}) do if dist(p.x, p.y, u.x, u.y) <= r then return true end end
      end
    end
  end
end
local function inCombat() return InCombatLockdown and InCombatLockdown() end

-- ===========================================================================
-- Play-test log: a short ring buffer of what the guide did and what you did about it
-- ===========================================================================
function RG.Log(ev, a, b)
  if not RG.db then return end
  local l = RG.db.ptlog
  if not l then l = {}; RG.db.ptlog = l end
  l[#l + 1] = { t = time and time() or 0, ev = ev, a = a, b = b, lvl = UnitLevel and UnitLevel("player") or 0,
    z = RG.ZoneName() }
  while #l > 200 do table.remove(l, 1) end
end

local function fmtAgo(t)
  local d = (time and time() or 0) - (t or 0)
  if d < 90 then return d .. "s" elseif d < 5400 then return math.floor(d / 60) .. "m" end
  return string.format("%.1fh", d / 3600)
end
function RG.LogSummary()
  local l = (RG.db and RG.db.ptlog) or {}
  if #l == 0 then return "The play-test log is empty. It fills as you play: arrivals, skips, pins you set yourself, hand-ins." end
  local cnt, arriveSum, arriveN, skips, zones = {}, 0, 0, {}, {}
  for _, e in ipairs(l) do
    cnt[e.ev] = (cnt[e.ev] or 0) + 1
    if e.ev == "arrive" and type(e.b) == "number" then arriveSum = arriveSum + e.b; arriveN = arriveN + 1 end
    if e.ev == "skip" or e.ev == "stepskip" or e.ev == "override" then
      local k = tostring(e.a or "?")
      skips[k] = (skips[k] or 0) + 1
      zones[e.z or "?"] = (zones[e.z or "?"] or 0) + 1
    end
  end
  local out = { string.format("Play-test log  ·  %d entries  ·  v%s", #l, tostring(RG.VERSION or "?")) }
  out[#out + 1] = string.format("Arrivals %d%s  ·  stops skipped %d  ·  steps skipped by hand %d  ·  pins you set yourself %d  ·  hand-ins %d",
    cnt.arrive or 0, arriveN > 0 and string.format(" (average %.0fs from pin to arrival)", arriveSum / arriveN) or "",
    cnt.skip or 0, cnt.stepskip or 0, cnt.override or 0, cnt.turnin or 0)
  local top = {}
  for k, v in pairs(skips) do top[#top + 1] = { k = k, v = v } end
  table.sort(top, function(a, b) if a.v ~= b.v then return a.v > b.v end return a.k < b.k end)
  if #top > 0 then
    out[#out + 1] = "Most skipped or overridden:"
    for i = 1, math.min(5, #top) do out[#out + 1] = string.format("  %dx  %s", top[i].v, top[i].k) end
  end
  local zt = {}
  for k, v in pairs(zones) do zt[#zt + 1] = { k = k, v = v } end
  table.sort(zt, function(a, b) if a.v ~= b.v then return a.v > b.v end return a.k < b.k end)
  if #zt > 0 then
    local p = {}
    for i = 1, math.min(4, #zt) do p[#p + 1] = zt[i].k .. " " .. zt[i].v end
    out[#out + 1] = "Where it went wrong most: " .. table.concat(p, ", ")
  end
  out[#out + 1] = ""
  out[#out + 1] = "Latest:"
  for i = math.max(1, #l - 11), #l do
    local e = l[i]
    out[#out + 1] = string.format("  %s ago  L%d  %s  %s%s%s", fmtAgo(e.t), e.lvl or 0, e.ev, tostring(e.a or ""), e.b and (" · " .. tostring(e.b)) or "", (e.z and e.z ~= "") and ("  [" .. e.z .. "]") or "")
  end
  return table.concat(out, "\n")
end

-- ===========================================================================
-- Worth it: how good a quest is for you right now
-- ===========================================================================
local followers
local function chainAfter(id)
  if not (id and RG.QDATA) then return 0 end
  if not followers then
    followers = {}
    for qid, d in pairs(RG.QDATA) do
      if d.ps then for _, p in ipairs(d.ps) do followers[p] = (followers[p] or 0) + 1 end end
      if d.pg then for _, p in ipairs(d.pg) do followers[p] = (followers[p] or 0) + 1 end end
    end
  end
  return followers[id] or 0
end
-- tag, color, note, rank (4 best .. 0 skip)
function RG.QuestWorth(level, group, id)
  local lvl = UnitLevel("player") or 1
  if not level or level <= 0 then return nil end
  local col = RG.QuestColor(level)
  local tag, c, note, rank
  if col == "|cffff1a1a" then tag, c, rank, note = "Too hard", col, 0, "5 or more levels above you: come back later"
  elseif col == "|cffff8040" then tag, c, rank, note = "Tough", col, 3, "Good XP, but a hard fight"
  elseif col == "|cffffff00" then tag, c, rank, note = "Great", col, 4, "Full XP for your level"
  elseif col == "|cff40c040" then tag, c, rank, note = "Okay", col, 2, "Less XP: fine when it's on your way"
  else tag, c, rank, note = "Skip", col, 0, "Grey: no XP; only worth it for its reward or the chain" end
  local extra = {}
  if group then extra[#extra + 1] = "a group is recommended"; rank = math.max(0, rank - 1) end
  local ch = chainAfter(id)
  if ch > 0 and rank > 0 then extra[#extra + 1] = "opens " .. ch .. " more quest" .. (ch > 1 and "s" or "") end
  if #extra > 0 then note = note .. "; " .. table.concat(extra, "; ") end
  return tag, c, note, rank
end

-- ===========================================================================
-- Requirements: what a quest needs, ticked live
-- ===========================================================================
-- { { text, ok = true|false|nil, kind = "req"|"obj" }, ... }
function RG.QuestRequirements(id)
  local d = id and RG.QDATA and RG.QDATA[id]
  local out = {}
  if not d then return out end
  local lvl = UnitLevel("player") or 1
  local inLog = C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id)
  -- once a quest is in your log its level and earlier quests no longer matter
  if not inLog and (d.r or 1) > 1 then out[#out + 1] = { text = "Level " .. d.r, ok = lvl >= d.r, kind = "req" } end
  if d.pg and not inLog then
    for _, p in ipairs(d.pg) do
      local pd = RG.QDATA[p]
      out[#out + 1] = { text = "Finish " .. ((pd and pd.n) or ("quest " .. p)), ok = isDone(p) and true or false, kind = "req" }
    end
  end
  if d.ps and not inLog then
    local any = false
    for _, p in ipairs(d.ps) do if isDone(p) then any = true end end
    local names = {}
    for i, p in ipairs(d.ps) do local pd = RG.QDATA[p]; if i <= 2 then names[#names + 1] = (pd and pd.n) or tostring(p) end end
    out[#out + 1] = { text = "Finish " .. table.concat(names, " or ") .. (#d.ps > 2 and " or another" or ""), ok = any, kind = "req" }
  end
  -- anything else that keeps the giver from offering it (profession, reputation, a branch you didn't take...)
  if not inLog and not isDone(id) and RG.QuestBlocked then
    local why = RG.QuestBlocked(id, d)
    if why and not why:find("^after ") and not why:find("^at level") then
      out[#out + 1] = { text = (why:gsub("^%l", string.upper)), ok = false, kind = "req" }
    end
  end
  -- objectives: live from the quest log when you have it, else from the database
  if inLog and C_QuestLog.GetQuestObjectives then
    for _, o in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
      if o.text and o.text ~= "" then out[#out + 1] = { text = o.text, ok = o.finished and true or false, kind = "obj" } end
    end
  elseif d.o then
    for _, o in ipairs(d.o) do
      local verb = (o[1] == "k" and "Kill ") or (o[1] == "t" and "Talk to ") or (o[1] == "i" and "Collect ") or "Find "
      local text = verb .. (o[2] or "?")
      -- (a creature you do something else to, "Use Executor's Motivator on Deathguard", and an event, whose words say
      -- what to do: "Raise your first aid skill to 20", not "Find Raise...")
      if (o[1] == "k" and (o.v or o.w)) or o[1] == "e" then text = RG.ObjectiveLine(o[1], o[2], nil, nil, o[3], o) end
      out[#out + 1] = { text = text, ok = nil, kind = "obj" }
    end
  end
  return out
end

-- Creatures a quest has you do something else to than kill, though the database counts them as kills (hand-written):
-- the verb for them. Lazy Peons: smack the sleeping peons with the Foreman's Blackjack to wake them ("Peons Awoken").
-- (Someone to talk to is a kind of its own, "t": tools/objectives marks them from QuestieDB's talk icon. They read "Kill
-- Kharan Mighthammer", "Kill Lady Katrana Prestor" before, 108 of them.)
RG.OBJ_VERB = { ["Lazy Peon"] = "Wake" }
-- is a kill objective's label the game's own description of what you do, not a creature's name? ("Elder Pinespeaker
-- met" in Meet the Elders: it ends in a lower-case word; "Ysida Freed" in Dead Man's Plea, "Theldren's Team Defeated":
-- a past tense that isn't the name of any creature it counts, unlike a Swift Brown Steed)
local function described(label, mobs)
  if label:match("^Find %u") then return true end   -- ("Find Veenix (Optional)", The Horn of Xelthos)
  if label:match("%s%l[%l%-']*$") then return true end
  if not (mobs and label:match("%s%u%a*ed$")) then return false end
  for _, m in ipairs(mobs) do if m == label then return false end end
  return true
end
-- An object to use, as what you do with it. The quest log's words are often the deed done ("Samuel's Remains Buried",
-- "Egg of Onyxia destroyed") or already what to do ("Open Sharpbeak's Cage", "Burn the Highvale Notes"), and "Use" went
-- in front of either: "Use Samuel's Remains Buried". The deed is said as what to do ("Bury Samuel's Remains"), words
-- that start with what to do stay as they are, and only an object's own name gets "Use". nil: an object's name.
local OBJ_DEED = { buried = "Bury", destroyed = "Destroy", planted = "Plant", charged = "Charge", fired = "Fire",
  recovered = "Recover", extinguished = "Extinguish", opened = "Open", burned = "Burn", placed = "Place", freed = "Free" }
local OBJ_DO = { burn = 1, check = 1, destroy = 1, extinguish = 1, find = 1, free = 1, gather = 1, open = 1, read = 1,
  rescue = 1, shut = 1, test = 1, view = 1, visit = 1, bury = 1, place = 1, plant = 1, search = 1 }
function RG.ObjectDeed(label)
  label = tostring(label or "")
  local thing, last = label:match("^(.-)%s+(%a+)$")
  if thing and thing ~= "" then
    local verb = OBJ_DEED[last:lower()]
    if verb then return verb .. " " .. thing end
    if last:lower() == "ablaze" then return "Set " .. thing .. " ablaze" end
  end
  local first = label:match("^(%a+)%s")
  if first and OBJ_DO[first:lower()] then return label end
  return nil
end
-- A quest's objective in our data (Objectives.lua) by its label (and kind): what its creatures are to you, when it
-- isn't killing them, is on it (v, w: RG.ObjectiveLine). nil when the quest or the label isn't known.
function RG.ObjectiveRow(qid, label, okind)
  local d = qid and RG.QDATA and RG.QDATA[qid]
  for _, o in ipairs((d and d.o) or {}) do
    if o[2] == label and (not okind or o[1] == okind) then return o end
  end
end
-- One objective as the current step says it: "Kill 15 Hillsbrad Farmers", "9/15" (the progress nil when there's none).
-- mobs: the creatures a kill objective counts (Objectives.lua), when known. row: the objective's row there, for a
-- creature you do something else to (its v, "Use Executor's Motivator on": "Use Executor's Motivator on 5
-- Deathguards"; its w, the whole line: "Heal the injured druids in the Nightfang Den"). The database counts them as
-- kills, and the step said "Kill 5 ?s" (tools/objectives/interact.json)
function RG.ObjectiveLine(okind, label, have, need, mobs, row)
  -- (an event or a place: the label already says what to do, "Release Winna's kitten at the corrupted moonwell")
  if okind == "e" then return tostring(label or "?"), (have and need and need > 0) and (have .. "/" .. need) or nil end
  label = tostring(label or "?")
  -- (someone to talk to: "Talk to Kharan Mighthammer", whatever the count)
  if okind == "t" then return "Talk to " .. label, (have and need and need > 0) and (have .. "/" .. need) or nil end
  local deed = okind == "o" and RG.ObjectDeed(label)
  if deed then return deed, (have and need and need > 0) and (have .. "/" .. need) or nil end
  -- (the game's own words as the deed done, Valuable Vantages' "Western vial placed": "Place Western vial")
  if okind == "k" and row and row.w and not RG.OBJ_VERB[label] then return RG.ObjectDeed(row.w) or row.w, (have and need and need > 0) and (have .. "/" .. need) or nil end
  local verb = (okind == "k" and (RG.OBJ_VERB[label] or (row and row.v))) or ({ k = "Kill", i = "Collect", o = "Use" })[okind or ""] or "Get"
  -- (the game counts meeting or freeing someone as a creature: its own description is shown as it is)
  if okind == "k" and described(label, mobs) then return label, (have and need and need > 0) and (have .. "/" .. need) or nil end
  local many = need and need > 1
  if many and okind == "k" and not label:find("s$") then label = label .. "s" end
  return verb .. " " .. (many and (need .. " ") or "") .. label, (have and need and need > 0) and (have .. "/" .. need) or nil
end
-- A quest's item somebody trades you for another one, through a small quest of their own. Warsong Supplies' Warsong Saw
-- Blades: Pixel, in Splintertree Post, wants a Deadly Blunderbuss for them (his quest 6581, QuestieDB's Forever data:
-- repeatable, only while you have 6571, asks for item 4369). The data has him as the blades' source like any mob that
-- drops them, so the card said "Collect" and never named the gun (found by the bot, 2026-12-30).
-- RG.TRADES[quest id] = { label (the objective), item, name, npc, who }
RG.TRADES = {
  [6571] = { label = "Warsong Saw Blades", item = 4369, name = "Deadly Blunderbuss", npc = 12724, who = "Pixel" },
}
-- For an objective got that way: the trade, whether you have the item, and what to do now; else nil
function RG.TradeStep(id, label)
  local t = id and RG.TRADES[id]
  if not t or t.label ~= label then return nil end
  local have = RG.ItemCount(t.item) > 0
  return t, have, have and ("Trade a " .. t.name .. " to " .. t.who) or ("Buy a " .. t.name .. " at the auction house")
end
-- Every objective of a quest in your log, in the quest log's order, each with its own progress:
-- { { text = "Collect 8 Putrescent Bear Organs", prog = "4/8", done, label, okind, item, have, need }, ... } (item: an
-- item objective's item ID, when the quest data knows it; the database's name for the
-- thing when it has one; an objective of another kind, a reputation say, keeps the game's words)
function RG.QuestObjectiveLines(id)
  local out = {}
  if not (id and C_QuestLog and C_QuestLog.GetQuestObjectives) then return out end
  local objs = C_QuestLog.GetQuestObjectives(id) or {}
  local qd = RG.QDATA and RG.QDATA[id]
  local join = RG.CombineStep and RG.CombineStep(id)   -- (pieces to put together: DungeonPrep.lua)
  local firstSaid = {}   -- (items to get first that several objectives share, the runestones: said once)
  for _, o in ipairs(objs) do
    if join and not o.finished and o.text and o.text:find(join.whole, 1, true) then
      out[#out + 1] = { text = join.text, prog = join.ready and "0/1" or nil, done = false, label = join.text, okind = "e", have = 0, need = 1 }
    elseif o.text and o.text ~= "" then
      local okind, label, made, mobs, item, row
      for k, d in ipairs((qd and qd.o) or {}) do
        if RG.MatchObjective(objs, qd.o, k) == o then okind, label, made, mobs, item, row = d[1], d[2], RG.MadeObjective(d, o), d[3], d[1] == "i" and d[6] or nil, d break end
      end
      if made and row.first then
        if firstSaid[row.first] then made = nil else firstSaid[row.first] = true end
      end
      if not label then
        -- (an event the quest data has no objective for, Jail Break!'s escort: its words and its count apart, as others)
        okind = (o.type == "monster" and "k") or (o.type == "item" and "i") or (o.type == "object" and "o") or (o.type == "event" and "e") or nil
        label = RG.ObjKey and RG.ObjKey(o.text) or o.text
        if okind == "k" then label = label:gsub("%s+slain$", "") end
        -- (something to bring that nothing drops, The Ectoplasmic Distiller's Stonescale Oil: the quest data's br, by name)
        if okind == "i" and qd then
          for _, b in ipairs(qd.br or {}) do
            local name = RG.ItemInfo(b[1])
            if name == label then item = b[1] break end
            if not name and RG.RequestItem then RG.RequestItem(b[1]) end
          end
        end
      end
      local text, prog
      local tr, trHave, trText = nil, nil, nil
      if not o.finished and RG.TRADES[id] then tr, trHave, trText = RG.TradeStep(id, label) end
      -- (an item made from another, Coagulated Rot: "Collect 7 Living Rot 3/7", then "Use the Mortar and Pestle...")
      if made then text, prog = RG.ObjectiveLine(made.okind, made.label, made.have, made.need)
      elseif okind then text, prog = RG.ObjectiveLine(okind, label, o.numFulfilled, o.numRequired, mobs, row) else text = o.text end
      if tr then
        out[#out + 1] = { text = trText, prog = prog, done = false, label = trText, okind = "e", item = (not trHave) and tr.item or nil, have = 0, need = 1 }
      else out[#out + 1] = { text = text, prog = prog, done = o.finished and true or false, label = made and made.label or label, okind = made and made.okind or okind,
        item = (not made) and item or nil, have = o.numFulfilled, need = o.numRequired } end
    end
  end
  return out
end

-- ===========================================================================
-- The planner: your quest log (and the route's next pick-ups) as an ordered trip
-- ===========================================================================
local skipUntil, skipQuest = {}, {}
function RG.SkipQuest(title) skipQuest[title] = (GetTime and GetTime() or 0) + 600; if RG.MarkObjectiveDirty then RG.MarkObjectiveDirty() end end
local function taskKey(t) return t.act .. ":" .. tostring(t.id or t.title) .. ":" .. tostring(t.label or "") end

-- the quests that come after a quest in its chain (they need it, or it names them as next): made once
local followers
local function questFollowers(id)
  if not followers then
    followers = {}
    for qid, d in pairs(RG.QDATA or {}) do
      for _, key in ipairs({ "ps", "pg" }) do
        for _, p in ipairs(d[key] or {}) do followers[p] = followers[p] or {}; table.insert(followers[p], qid) end
      end
      if d.nx then followers[qid] = followers[qid] or {}; table.insert(followers[qid], d.nx) end
    end
  end
  return followers[id] or {}
end
RG.QuestFollowers = questFollowers   -- (Catch up, PlanView.lua: a quest that leads on to the plan's later stops stays)

-- quests handed in this session, for a couple of minutes (buildTasks: what they open on the spot)
local recentTurnIns = {}
if CreateFrame then
  local f = CreateFrame("Frame")
  pcall(f.RegisterEvent, f, "QUEST_TURNED_IN")
  f:SetScript("OnEvent", function(_, _, qid) local d = qid and RG.QDATA and RG.QDATA[qid]; if d then recentTurnIns[qid] = d end end)
end
local objGroups   -- (see buildTasks)
-- The ordered guide plans a whole zone at a time, as zone quests does: the zone of the route entry it's on. Every quest
-- of the zone you can take is in the plan at once, so a camp is visited once for all the quests that want it and the
-- trips out of the zone come together, after what's in it. (Step by step, a step's quests were planned alone: its
-- hand-in across the sea was a trip of its own, and the next step sent you back to the camp you'd just left.)
-- The zone an entry's plan covers: the entry's own, or for an area with no map of its own (the Valley of Trials) the
-- zone its first step is in. nil: no such plan (no steps, a zone the maps don't know).
-- (the Ordered Guide's rules, RG.TRY in Profile.lua: on unless /wp try or a harness flag switches one off)
function RG.GuideWide() return RG.TRY.wide == true end
local function entryZone(r)
  if not r then return nil end
  if RG.ZONE_MAPS and RG.ZONE_MAPS[r.zone] then return r.zone end
  for _, part in ipairs(RG.ZONE_PARTS and RG.ZONE_PARTS[r.zone] or {}) do if RG.ZONE_MAPS and RG.ZONE_MAPS[part] then return r.zone end end
  if r._planZone == nil then
    local wp = RG.StepWaypoint and RG.StepWaypoint(r, 1)
    r._planZone = (wp and RG.MapZone and RG.MapZone(wp[1])) or false
  end
  return r._planZone or nil
end
RG.GuideEntryZone = entryZone
-- The mobs a quest's objectives want (to kill, or for what they drop), by name: every objective's, or one objective's
-- by its label. From the quest data, made once per quest. nil when it wants none.
local mobsMemo = {}
local function questMobs(id, label)
  local key = label and (id .. "\0" .. label) or id
  local m = mobsMemo[key]
  if m ~= nil then return m or nil end
  local d = RG.QDATA and RG.QDATA[id]
  local set, any = {}, false
  for _, o in ipairs(d and d.o or {}) do
    -- (an item made from another, o[8]: the plan's task is named for the one you loot)
    if (o[1] == "k" or o[1] == "i") and (not label or o[2] == label or (o[8] and o[8][4] == label)) then
      for _, name in ipairs(o[3] or {}) do set[name] = true; any = true end
    end
    local fi = RG.FirstAsItem(o, label)   -- (an item to get first)
    for _, name in ipairs(fi and fi[3] or {}) do set[name] = true; any = true end
  end
  mobsMemo[key] = any and set or false
  return any and set or nil
end
local weaveOrder   -- (the Ordered Guide's dungeon being collected for: each quest's place in its chains, for offStops)
local ptCache, ptN = {}, 0   -- spot -> its point in world coordinates (a spot never moves); emptied now and then (the game's Lua can't drop entries whose value points back at the key)
-- narrow: the ordered guide's plan for the step it's on alone (what its plan of the whole zone leaves over)
local LIST_FULL, LIST_SOON = 33, 6   -- (RG.TRY.list: the quest log this full hands in on a trip, unless the list comes to that zone within this many zones)
local LIST_SOON_CQ = 12              -- (...a class quest is fetched on a trip unless the list comes to its giver's zone within this many)
local function buildTasks(narrow)
  local c, px, py = RG.PlayerWorld()
  if not c then return nil end
  local tasks, elsewhere = {}, 0
  local off = {}   -- (preobtaining dungeon quests: the tasks on another continent, { act, title, id, label, wp, ... })
  local quests = RG.MyQuests and RG.MyQuests() or {}
  local byTitle = {}
  for _, q in ipairs(quests) do byTitle[q.title] = q end
  -- (that quest in your log: by its ID when both have one, as two quests can share a title — Valley of Bones is
  -- Uthek the Wise's for the Gelkis and Warug's for the Magram)
  local logIds = {}
  for _, q in ipairs(quests) do if q.id then logIds[q.id] = true end end
  local function logged(id, title)
    if id and logIds[id] then return true end
    local q = byTitle[title]
    return q ~= nil and (not (q.id and id) or q.id == id)
  end
  -- what the tracker follows decides what the plan may pick (Smart.lua):
  --   zone quests: only what's in that zone (the arrow never leaves it); the guide: only the quests of the step the
  --   tracker shows you're on, so the current step and the route agree (a zone of hand-written steps, with no quest
  --   list: all of yours); your quest log: only your quests
  local mode = RG.RouteMode and RG.RouteMode() or "log"
  local zoneName = mode == "zone" and RG.FollowZone and RG.FollowZone() or nil
  -- (quests of your log you clicked to do, RG.ChooseQuest: planned whatever the rules below say, wherever on the
  -- continent they are; gone from the set once they leave your log)
  local chosen = RG.db and RG.db.chosenQuests
  if chosen and #quests > 0 then
    for id in pairs(chosen) do if not logIds[id] then chosen[id] = nil end end
    if next(chosen) == nil then RG.db.chosenQuests, chosen = nil, nil end
  end
  local function isChosen(id) return chosen and id and chosen[id] and (mode == "guide" or mode == "zone") or false end
  -- (the ordered guide, a zone at a time: planned like zone quests for the zone of its route entry)
  local wide = false
  if mode == "guide" and not narrow and RG.GuideWide() then
    zoneName = entryZone(RG.CurrentRouteEntry and RG.CurrentRouteEntry())
    wide = zoneName ~= nil
  end
  -- (RG.TRY.list, Smart.lua RG.ListZone: the zone is the list's, whatever the route entry: every route quest you can
  -- take there and every quest of your log with something there, and nothing out of it: no trip, no errand, no
  -- collecting for a dungeon. What isn't in the zone is done when the list comes to its zone. But for your class
  -- quests: the ones no step carries are picked up where the list is, like the zone's own, and a class quest is a
  -- trip after all, when the zone has nothing else, if the list isn't about to come to where it's given, done or
  -- handed in. Left to the list alone the bot's characters finished two in three of them: a trainer's quest opens at
  -- a level, and the list passes the capital at another.)
  -- (not in the dungeon quests view: the dungeon you picked says what's done. The list held back a quest of your log it
  -- has at a later level there too: A Recipe For Death, 18, before The New Plague for Ruins of Lordaeron, said "to do"
  -- at 16 with no step, and a click opened the quest log: the user's screenshot, 2026-12-30)
  local dungeonView = RG.TrackerView and RG.TrackerView() == "dungeon" or false
  local listZone = mode == "guide" and not narrow and not dungeonView and RG.ListZone and RG.ListZone() or nil
  if listZone then zoneName, wide = listZone, true end
  -- (...but a quest log that is filling up: what waits sits in the log, and with 40 in it the next zone's quests are
  -- refused. From LIST_FULL quests on, a finished quest whose zone the list isn't about to come to is handed in on a
  -- trip after all, when the zone has nothing else; and with the log all but full nothing more is picked up.)
  -- (and a list can say which quests are its plan's, RG.ZONE_LIST.keep = { [quest id] = true }: no other is picked up
  -- while the guide is on it. The plan leaves the slowest tenth of the route for after 60; without this the guide
  -- took every quest a zone has, and spent 5.7 h in Desolace for the plan's 2.0.)
  local listKeep = listZone and RG.ListKeep and RG.ListKeep() or nil   -- (with every class quest: Smart.lua)
  -- (...and the level its plan takes each quest at, and first works on it: RG.ZONE_LIST.at / .work = { [quest id] =
  -- level }. A quest waits until you're within RG.ZONE_LIST.early levels (1) of that. The plan comes to a zone several
  -- times and leaves what is above it for the next visit; the guide, holding a quest back by the quest's level alone,
  -- did some fifty of the Orc Mage's quests four and five levels sooner than its plan: the same kills, 62.5 h of them
  -- for the plan's 58.)
  local listAt = listZone and RG.ZONE_LIST and RG.ZONE_LIST.at or nil
  local listWork = listZone and RG.ZONE_LIST and RG.ZONE_LIST.work or nil
  local listLvl = (listAt or listWork) and ((UnitLevel and UnitLevel("player") or 1) + (RG.ZONE_LIST.early or 1)) or nil
  -- (RG.TRY.ripe: not a quest at or below your level, which waiting only makes greyer; RG.TRY.here, below, too)
  local listRipe = listLvl and (RG.TRY.ripe or RG.TRY.here) and (UnitLevel and UnitLevel("player") or 1) or nil
  local function listEarly(id, t)
    local L = t and id and t[id]
    if not (L and listLvl < L) then return false end
    local d = listRipe and RG.QDATA and RG.QDATA[id]
    return not (d and d.l and d.l <= listRipe)
  end
  -- (and off the list: the Ordered Guide with a log this full hands a finished quest in on a trip whichever zone's it
  -- is, and takes nothing more at five from full. A list that ends, or is given up, leaves finished quests of zones it
  -- never came back to: the Undead Warlock's log was at 40 when the ranking brought it to Mount Hyjal at 57.)
  local guideFull = mode == "guide" and not narrow and #quests >= LIST_FULL
  local listFull = listZone and guideFull
  local listNoRoom = mode == "guide" and not narrow and #quests >= LIST_FULL + 5
  local zoneLike = mode == "zone" or wide
  local function inZone(wp) return not zoneName or (wp and RG.MapZone and RG.ZoneIs(RG.MapZone(wp[1]), zoneName)) end
  local routeIds
  if mode == "guide" and not wide then
    local r0 = RG.CurrentRouteEntry and RG.CurrentRouteEntry()
    local sq = r0 and RG.STEP_QUESTS and RG.STEP_QUESTS[r0.zone .. "|" .. r0.from]
    if sq then
      routeIds = {}
      local cur = RG.NextStep and RG.NextStep(r0)
      -- (the step's quest lines, not just its list: they add a quest you've finished that one of the step's waits on)
      for _, l in ipairs(cur and RG.StepQuestLines and RG.StepQuestLines(r0, cur, quests) or {}) do routeIds[l.id] = true end
      for _, id in ipairs(cur and sq[cur] or {}) do routeIds[id] = true end
    end
  end
  -- preobtaining a dungeon's quests (DungeonPrep.lua): only its chains, and its own quests are picked up and kept
  local prep = dungeonView and RG.PrepWork and RG.PrepWork() or nil
  -- (the Ordered Guide's dungeon you're the level for, its quests still to collect: planned the same way, wherever
  -- they are, for a level or two: DungeonWeave.lua)
  local weaveCollect = not prep and mode == "guide" and not listZone and RG.WeaveCollect and RG.WeaveCollect() or nil
  if weaveCollect then prep = weaveCollect end
  weaveOrder = weaveCollect and weaveCollect.order or nil
  if prep then mode, zoneName, routeIds = "prep", nil, nil end
  -- the Ordered Guide's dungeons (RG.TRY.dungeons, DungeonWeave.lua): the quests of the ones you're near the level of,
  -- and the quests that lead to them, as the dungeon view has them (full: done; keep: picked up and kept for the run)
  local weave = mode == "guide" and RG.WeaveWork and RG.WeaveWork() or nil
  local function woven(id) return weave and id and (weave.full[id] or weave.keep[id]) and true or false end
  -- zone quests: the zone's own quests that need a trip out (Premiere Parts, from Kaylaena in Mount Hyjal, is handed in
  -- to Nami in Everlook, who gives Crate Expectations, which opens four more Hyjal quests). Their hand-ins and pick-ups
  -- outside the zone are trips, after what's in the zone (tripStops). Quest ID -> its step in the zone's route.
  local tripIds
  -- (the Ordered Guide, RG.TRY.visit: a trip to a zone the guide is going to anyway waits for that visit, as the step's
  -- line says; Smart.lua RG.TripWaits)
  local visitEntry = mode == "guide" and not listZone and RG.TRY.visit and RG.TripWaits and RG.CurrentRouteEntry and RG.CurrentRouteEntry() or nil
  -- (and RG.TRY.errand: one in a capital waits until you pass the city, RG.ErrandWaits)
  local errandOn = mode == "guide" and not listZone and RG.TRY.errand and RG.ErrandWaits and true or false
  local function waits(wp, id)
    if visitEntry and wp and RG.TripWaits(visitEntry, wp) then return true end
    return errandOn and id and wp and RG.ErrandWaits(id, wp) and true or false
  end
  local errands = {}   -- (what your log has in a capital you're in or passing: before everything else, buildObjective)
  if zoneLike and zoneName then
    local r0 = RG.CurrentRouteEntry and RG.CurrentRouteEntry()
    local sq = r0 and r0.zone == zoneName and RG.STEP_QUESTS and RG.STEP_QUESTS[r0.zone .. "|" .. r0.from]
    if sq then
      tripIds = {}
      for i, ids in pairs(sq) do for _, id in ipairs(ids) do if not tripIds[id] or i < tripIds[id] then tripIds[id] = i end end end
    end
  end
  -- (the list's zone: no quest's trip out of it; what the zone has on another continent is still a stop, the way there)
  if listZone and mode == "guide" then tripIds = {} end
  if guideFull and not tripIds and zoneLike and zoneName then tripIds = {} end   -- (a full log's hand-ins: trips, above)
  -- does a quest start, have an objective or end in the zone, or lead on to one of the zone's route that does (Aid from
  -- Moonglade's chain is in Moonglade until The Pact, handed in in Mount Hyjal)?
  local touchMemo = {}
  local function touchesZone(id, seen)
    if touchMemo[id] ~= nil then return touchMemo[id] end
    local d = RG.QDATA and RG.QDATA[id]
    if not d then return false end
    local yes = (d.s and inZone(d.s)) or (d.e and d.e[1] and inZone(d.e)) or false
    for _, sp in ipairs(not yes and d.si and d.si[4] or {}) do if inZone(sp) then yes = true break end end
    for _, o in ipairs(not yes and d.o or {}) do for _, sp in ipairs(o[4] or {}) do if inZone(sp) then yes = true break end end end
    if not yes then
      seen = seen or {}
      seen[id] = true
      for _, f in ipairs(questFollowers(id)) do
        if tripIds[f] and not seen[f] and touchesZone(f, seen) then yes = true break end
      end
    end
    -- (or ends a storyline of the zone: Mission Accomplished! at the Bulwark, on Tirisfal's map, after Western
    -- Plaguelands' Scourge Cauldrons. Not one with nothing before it here: Notarized Claim, in Undercity)
    if not yes then
      seen = seen or {}
      seen[id] = true
      local before = {}
      for _, p in ipairs(d.pg or {}) do before[#before + 1] = p end
      for _, p in ipairs(d.ps or {}) do before[#before + 1] = p end
      for _, p in ipairs(before) do
        local pd = RG.QDATA[p]
        if pd and not seen[p] then
          seen[p] = true
          local here = (pd.s and inZone(pd.s)) or (pd.e and pd.e[1] and inZone(pd.e)) or false
          for _, sp in ipairs(not here and pd.si and pd.si[4] or {}) do if inZone(sp) then here = true break end end
          for _, o in ipairs(not here and pd.o or {}) do for _, sp in ipairs(o[4] or {}) do if inZone(sp) then here = true break end end end
          if here then yes = true break end
        end
      end
    end
    touchMemo[id] = yes
    return yes
  end
  local dropped = mode ~= "log" and RG.db and RG.db.caughtUp or nil
  local ignored = RG.db and RG.db.ignoredQuests or nil
  local function wanted(q, id, title)
    id = id or (q and q.id)
    -- (one you chose to do now, RG.ChooseQuest: before every rule, the list's "at a later level" too. Bloody Bone
    -- Necklaces, "at 34" on the Undead's list, clicked at 32: still under Also in your log and a bare "Go" card)
    if q and isChosen(id) then return true end
    if listKeep and not q and id and (not listKeep[id] or listEarly(id, listAt)) then return false end   -- (not one of the list's own plan, or not yet: not taken)
    if listWork and q and not q.complete and id and listEarly(id, listWork) then return false end           -- (in your log, for a later visit)
    if listNoRoom and not q and id then return false end                                                    -- (the log is all but full: nothing more is taken)
    -- (left out by a catch up or a chain skip, PlanView.lua; one ready to hand in still is; and "Never suggest it again",
    -- the card's Skip menu, which only the nearby new quests heeded)
    if id and dropped and dropped[id] and not (q and q.complete) then return false end
    if id and not q and ignored and ignored[id] then return false end
    if prep then return (id and (prep.full[id] or prep.keep[id])) and true or false end
    if routeIds and not (id and routeIds[id]) then return false end
    -- a dungeon quest: the guide and zone quests leave them out (one that's finished can still be handed in)
    if not (q and q.complete) and not woven(id) and RG.QuestHiddenFromRoute and RG.QuestHiddenFromRoute(id, q and q.zone) then return false end
    -- (the Ordered Guide's own, RG.TRY: a quest in your log that's for later, well above you or an elite one alone,
    -- isn't planned yet; nor one whose items hardly ever drop)
    if mode ~= "log" and not (q and q.complete) and id and ((RG.QuestForLater and RG.QuestForLater(id, q and q.level)) or (RG.QuestRareDrop and RG.QuestRareDrop(id))) then return false end
    -- (and one ready to hand in among mobs well above you: The Hidden Niche in Fenris Keep, RG.HandInWaits)
    if mode == "guide" and q and q.complete and id and RG.HandInWaits and RG.HandInWaits(id) then return false end
    return true
  end
  local function pt(wp)
    local e = ptCache[wp]
    if e and e.c == c then return e.p end
    local c2, x, y
    if RG.WpWorld then c2, x, y = RG.WpWorld(wp) else c2, x, y = RG.ToWorld(wp[1], wp[2], wp[3]) end
    if c2 == c and x then
      local p = { x = x, y = y, wp = wp }
      if ptN > 4000 then ptCache, ptN = {}, 0 end
      ptN = ptN + 1; ptCache[wp] = { c = c, p = p }
      return p
    end
  end
  -- (RG.TRY.here = yards: on the list, a quest at or below your level whose giver, objective or hand-in is this close to
  -- you is planned though the list's zone is another: you're there. Gunther Arcanus's island in Tirisfal: Return the
  -- Book handed in, then Proving Allegiance taken, done and handed in, and The Prodigal Lich Returns taken, all within
  -- a hundred yards; the Undead's list does them at 30, when it next comes to Tirisfal. The user, 2026-12-18)
  local hereR = listZone and tonumber(RG.TRY.here) or nil
  local function hereP(p, id)
    if not (hereR and listRipe and p and id and px) then return false end
    local d = RG.QDATA and RG.QDATA[id]
    if not (d and d.l and d.l <= listRipe) then return false end
    local dx, dy = p.x - px, p.y - py
    return dx * dx + dy * dy <= hereR * hereR
  end
  local function here(wp, id) return hereR and wp and hereP(pt(wp), id) or false end
  -- (...but not an objective another quest of your log still has to give you: beside Questie, Need for a Cure's
  -- Venomtail Antidote has a spot at Kor'ghan, who gives it for Finding the Antidote's sacs; standing there, the
  -- antidote came before the scorpids)
  local function hereObj(p, id)
    if not hereP(p, id) then return false end
    if RG.QuestFeeds and RG.LogQuestInfos then
      for _, o in ipairs(RG.LogQuestInfos()) do
        if o.questID ~= id and RG.QuestFeeds(o.questID, id)
          and not (C_QuestLog and C_QuestLog.IsComplete and C_QuestLog.IsComplete(o.questID)) then return false end
      end
    end
    return true
  end
  -- objectives still to do (kill, collect, use): one task per objective, any of its spots will do
  -- (grouping every known quest spot and turning each into world coordinates made most of this function's garbage and none of it
  -- depends on where you stand: it is kept for as long as the list of spots is the same one, on the same continent)
  local spots = RG.QuestSpots and RG.QuestSpots() or {}
  local order
  if objGroups and objGroups.spots == spots and objGroups.c == c then order = objGroups.order
  else
    local groups = {}
    order = {}
    for _, sp in ipairs(spots) do
      if not sp.turnin then
        local k = sp.quest .. "\0" .. tostring(sp.label)
        local g = groups[k]
        if not g then
          g = { quest = sp.quest, label = sp.label, pts = {}, have = sp.have, need = sp.need, okind = sp.okind, wp0 = sp.wp }
          groups[k] = g; order[#order + 1] = g
        end
        local p = pt(sp.wp)
        if p then
          -- one spot per 6-yard square is enough (a mob camp lists dozens a few steps apart, and every one of them was weighed
          -- against every other in each round of the plan; 6 yards is well inside the arrival distance)
          local ck = math.floor(p.x / 6) * 65536 + math.floor(p.y / 6)
          local seen = g.seen
          if not seen then seen = {}; g.seen = seen end
          if not seen[ck] then seen[ck] = true; g.pts[#g.pts + 1] = p end
        else g.off = true end
      end
    end
    objGroups = { spots = spots, c = c, order = order }
  end
  local objOf, offOf = {}, {}
  -- (the Dungeons view: done in the cave before the dungeon's portal, so after everything else; RG.DUNGEON_DOOR)
  local function atDoor(id) return dungeonView and id and RG.DUNGEON_DOOR[id] or nil end
  for _, g in ipairs(order) do
    local q = byTitle[g.quest]
    local pts = g.pts
    if isChosen(q and q.id) then
      -- (one you chose: every spot of it on this continent)
    elseif zoneName and #pts > 0 then
      pts = {}
      for _, p in ipairs(g.pts) do if inZone(p.wp) or hereObj(p, q and q.id) then pts[#pts + 1] = p end end
    elseif visitEntry and #pts > 0 then
      -- (the step planned alone, anywhere on the continent: not the spots that wait for a visit)
      pts = {}
      for _, p in ipairs(g.pts) do if not waits(p.wp) then pts[#pts + 1] = p end end
    end
    -- (an item somebody trades you: the auction house first, the nearest one a trip when the plan's zone has none, then
    -- them; RG.TRADES)
    local label, okind, wp0 = g.label, g.okind, g.wp0
    local tr, trHave, trText = nil, nil, nil
    if q and RG.TRADES[q.id] then tr, trHave, trText = RG.TradeStep(q.id, g.label) end
    if tr then
      label, okind = trText, "e"
      if not trHave then
        pts = {}
        local fac = ((UnitFactionGroup and UnitFactionGroup("player")) or ""):sub(1, 1)
        for _, a in ipairs(RG.AUCTIONEERS or {}) do
          local p = fac ~= "" and tostring(a[5]):find(fac, 1, true) and inZone(a) and pt(a)
          if p then pts[#pts + 1] = p end
        end
        wp0 = RG.GearNearestAH and RG.GearNearestAH() or nil
      end
    end
    local keep = q and ((prep and prep.keep[q.id]) or (weave and weave.keep[q.id]))
    if not wanted(q, nil, g.quest) or (keep and not (RG.PrepObjectiveBefore and RG.PrepObjectiveBefore(q.id, g.label))) then
      -- (left out on purpose: not counted as somewhere else; a dungeon's own quest waits for the run, except an
      -- objective that has nothing to do with its mobs)
    elseif #pts > 0 then
      local t = { act = "doing", title = g.quest, id = q and q.id, label = label, pts = pts, level = q and q.level, group = q and q.group, have = g.have, need = g.need, okind = okind,
        door = atDoor(q and q.id) }
      tasks[#tasks + 1] = t
      objOf[g.quest] = objOf[g.quest] or {}
      table.insert(objOf[g.quest], t)
    else
      elsewhere = elsewhere + 1
      -- (zone quests, away on a trip to another continent: the zone's objectives are still to do, back there)
      -- (and the zone's own quest whose objectives are all out of it: a trip, whether it's handed in out there or back
      -- here. Wake Memories, from Mount Hyjal, at Lake Everstill; Wild Guardians, from Felwood, its owlbeasts in
      -- Winterspring, which the route only lists in Felwood)
      local away = q and q.id and tripIds and (tripIds[q.id] or (errandOn and RG.QDATA[q.id] and RG.QDATA[q.id].cq)
        or (listZone and wp0 and RG.QDATA[q.id] and RG.QDATA[q.id].cq and not RG.ListComes(RG.MapZone and RG.MapZone(wp0[1]), LIST_SOON)))
      if wp0 and (prep or (tripIds and (inZone(wp0) or away))) and (prep or not waits(wp0)) then
        offOf[g.quest] = true
        off[#off + 1] = { act = "doing", title = g.quest, id = q and q.id, label = label, wp = wp0, level = q and q.level, group = q and q.group, have = g.have, need = g.need, okind = okind,
          door = atDoor(q and q.id) }
      end
    end
  end
  -- hand-ins: ready quests now, the rest after their objectives
  for _, q in ipairs(quests) do
    local qd = q.id and RG.QDATA and RG.QDATA[q.id]
    local ewp
    if qd and qd.e and qd.e[1] then ewp = { qd.e[1], qd.e[2], qd.e[3], (qd.e[4] and qd.e[4] ~= "") and qd.e[4] or q.title }
    elseif q.complete and q.wp then ewp = q.wp end   -- not in our data: where the game says to hand it in
    if ewp and wanted(q) and (inZone(ewp) or here(ewp, q.id) or isChosen(q.id)) and not (prep and q.id and prep.keep[q.id]) and not (weave and q.id and weave.keep[q.id]) and (isChosen(q.id) or not waits(ewp, q.id)) then
      local p = pt(ewp)
      if p and (q.complete or objOf[q.title]) then
        tasks[#tasks + 1] = { act = "turnin", title = q.title, id = q.id, label = ewp[4], pts = { p }, level = q.level, group = q.group,
          deps = objOf[q.title] }   -- (complete, someone still to talk to first: after them, RG.QuestTalksLeft)
      elseif not p and q.complete then elsewhere = elsewhere + 1 end
      if not p and tripIds and q.complete then off[#off + 1] = { act = "turnin", title = q.title, id = q.id, label = ewp[4], wp = ewp, level = q.level, group = q.group, step = tripIds[q.id] } end
      if not p and prep and (q.complete or objOf[q.title] or offOf[q.title]) then off[#off + 1] = { act = "turnin", title = q.title, id = q.id, label = ewp[4], wp = ewp, level = q.level, group = q.group } end
    elseif errandOn and not prep and ewp and q.complete and q.id and wanted(q) and not inZone(ewp) and not (weave and weave.keep[q.id])
      and RG.ErrandCity(ewp) and RG.CitiesOnWay()[RG.ErrandCity(ewp)] then
      -- (RG.TRY.errand: any quest of your log that ends in a capital you're in or passing: before everything else)
      errands[#errands + 1] = { act = "turnin", title = q.title, id = q.id, label = ewp[4], wp = ewp, level = q.level, group = q.group }
    elseif ewp and tripIds and q.complete and q.id and (tripIds[q.id] or (errandOn and qd and qd.cq)
        or (listZone and (listFull or (qd and qd.cq)) and not RG.ListComes(RG.MapZone and RG.MapZone(ewp[1]), LIST_SOON))
        or (guideFull and not listZone))
      and wanted(q) and not inZone(ewp) and (prep or not waits(ewp, q.id)) then
      off[#off + 1] = { act = "turnin", title = q.title, id = q.id, label = ewp[4], wp = ewp, level = q.level, group = q.group, step = tripIds[q.id] }
    end
  end
  -- what a quest in your log asks you to bring and you don't have: from the vendor that sells it (a Flagon of Mead for
  -- The Third Fleet), or the auction house (crafted goods: Frost Oil for Coolant Heads Prevail)
  do
    local count = (C_Item and C_Item.GetItemCount) or GetItemCount
    local fac = ((UnitFactionGroup and UnitFactionGroup("player")) or ""):sub(1, 1)
    for _, q in ipairs(count and quests or {}) do
      local d = q.id and RG.QDATA and RG.QDATA[q.id]
      if d and d.br and not q.complete and wanted(q) then
        local done = {}
        for _, b in ipairs(d.br) do
          local miss = b[2] - (count(b[1]) or 0)
          if miss > 0 and not done[b[1]] then
            local name = RG.ItemName(b[1]) or "the item"
            local what = (miss > 1 and (miss .. " ") or "") .. name
            local pts = {}
            if b[3] == "v" and fac ~= "" and tostring(b[8] or "AH"):find(fac, 1, true) then
              b.wp = b.wp or { b[4], b[5], b[6], b[7] }
              local p = inZone(b.wp) and pt(b.wp)
              if p then pts[1] = p; what = "Buy " .. what .. " from " .. tostring(b[7]) end
            elseif b[3] == "a" then
              for _, a in ipairs(RG.AUCTIONEERS or {}) do
                if fac ~= "" and tostring(a[5]):find(fac, 1, true) then
                  local p = inZone(a) and pt(a)
                  if p then pts[#pts + 1] = p end
                end
              end
              what = "Buy " .. what .. " at the auction house"
            end
            if #pts > 0 then
              done[b[1]] = true
              tasks[#tasks + 1] = { act = "doing", title = q.title, id = q.id, label = what, okind = "e", pts = pts, level = q.level, group = q.group }
            end
          end
        end
      end
    end
  end
  -- the route's pick-ups, so a giver on your way gets bundled with the rest: the guide, those of the step the tracker
  -- shows you're on; zone quests, those of every step of the zone still open (it plans the whole zone, so walking
  -- into a town with quests to pick up has you pick them up)
  local r = mode ~= "log" and mode ~= "prep" and opt("routeGuide") and RG.CurrentRouteEntry and RG.CurrentRouteEntry()
  local cur = r and RG.STEPS and RG.StepQuestLines and RG.NextStep and RG.NextStep(r)
  if listZone and mode == "guide" and RG.STEPS and RG.StepQuestLines then
    -- (the list's zone: the pick-ups of every route entry's open steps whose giver is in it, not only the entry's own:
    -- Stonetalon's quest from a giver at the Crossroads is taken while you're in the Barrens. An entry well above you
    -- has nothing to give yet.)
    local lvl = UnitLevel and UnitLevel("player") or 1
    local picked = {}
    for _, r2 in ipairs(RG.ROUTE or {}) do
      if r2.kind == "zone" and r2.from <= lvl + 6 then
        local key2 = r2.zone .. "|" .. r2.from
        for i = 1, #(RG.STEPS[key2] or {}) do
          if not RG.StepIsDone(r2, i) then
            for _, l in ipairs(RG.StepQuestLines(r2, i, quests) or {}) do
              if (l.act == "pickup" or l.bi) and l.wp and not picked[l.id] and not logged(l.id, l.name) and (inZone(l.wp) or here(l.wp, l.id))
                and (l.bi or not listNoRoom) and (not listKeep or (listKeep[l.id] and not listEarly(l.id, listAt))) then
                picked[l.id] = true
                local p = pt(l.wp)
                if p then tasks[#tasks + 1] = { act = l.bi and "turnin" or "pickup", title = l.name, id = l.id, label = l.npc, pts = { p }, level = l.level }
                else off[#off + 1] = { act = l.bi and "turnin" or "pickup", title = l.name, id = l.id, label = l.npc, wp = l.wp, level = l.level, step = i } end
              end
            end
          end
        end
      end
    end
  elseif cur then
    local nSteps = #(RG.STEPS[r.zone .. "|" .. r.from] or {})
    local picked = {}
    for i = (zoneLike and 1 or cur), (zoneLike and nSteps or cur) do
      if i == cur or not RG.StepIsDone(r, i) then
        for _, l in ipairs(RG.StepQuestLines(r, i, quests) or {}) do
          -- (and a quest you hand in as you take it, its items in your bags: Salve via Hunting)
          if (l.act == "pickup" or l.bi) and l.wp and not picked[l.id] and not logged(l.id, l.name) and inZone(l.wp) and (l.bi or not listNoRoom) then
            local p = pt(l.wp)
            if p then picked[l.id] = true; tasks[#tasks + 1] = { act = l.bi and "turnin" or "pickup", title = l.name, id = l.id, label = l.npc, pts = { p }, level = l.level }
            elseif tripIds then
              -- (away on another continent: still the zone's, for when you're back)
              picked[l.id] = true
              off[#off + 1] = { act = l.bi and "turnin" or "pickup", title = l.name, id = l.id, label = l.npc, wp = l.wp, level = l.level, step = i }
            end
          elseif (l.act == "pickup" or l.bi) and l.wp and tripIds and not picked[l.id] and not logged(l.id, l.name) and touchesZone(l.id) then
            -- (the zone's quest from a giver outside it: a trip. Not one done wholly outside it, which the route only
            -- lists here because it passes by: Halt the Hail, from Umaron Stragarelm in Everlook, is Winterspring's)
            picked[l.id] = true
            off[#off + 1] = { act = l.bi and "turnin" or "pickup", title = l.name, id = l.id, label = l.npc, wp = l.wp, level = l.level, step = i }
          elseif l.farm and not picked[l.id] then
            -- its items to collect before you can take it: wherever they drop (any of the spots will do)
            local d = RG.QDATA[l.id]
            local count = (C_Item and C_Item.GetItemCount) or GetItemCount
            for _, f in ipairs(RG.BringFarmable(d) or {}) do
              local have = count and count(f.item) or 0
              if have < f.need then
                local pts = {}
                for _, sp in ipairs(f.o[4]) do
                  local p = inZone(sp) and pt(sp)
                  if p then pts[#pts + 1] = p end
                end
                if #pts > 0 then
                  picked[l.id] = true
                  tasks[#tasks + 1] = { act = "doing", title = l.name, id = l.id, label = f.o[2], okind = "i", pts = pts, level = l.level, have = have, need = f.need }
                end
              end
            end
          end
        end
      end
    end
  end
  -- (RG.TRY.errand) your class quests that the route's steps don't carry (the tracker's "Class quests" lines): the one to
  -- take now is picked up where the plan goes: in the zone it's planning, or in a capital you're in or passing; after
  -- its levels of waiting, as a trip of its own. Once it's in your log its steps are planned like the zone's own.
  if (errandOn or listZone) and not prep and RG.ClassQuests then
    local lvl = UnitLevel("player") or 1
    for _, cq in ipairs(RG.ClassQuests(5)) do
      -- (the list counts the quest before it as done while it's in your log: the giver doesn't)
      if cq.now and cq.wp and (not cq.lvl or cq.lvl <= lvl + 3) and not logged(cq.id, cq.name) and not (RG.QuestForLater and RG.QuestForLater(cq.id, cq.lvl))
        and not RG.QuestBlocked(cq.id, RG.QDATA[cq.id], isDone) then
        local t = { act = "pickup", title = cq.name, id = cq.id, label = cq.giver, wp = cq.wp, level = cq.lvl }
        local p = inZone(cq.wp) and zoneName and pt(cq.wp)
        if p then t.pts = { p }; tasks[#tasks + 1] = t
        elseif listZone then
          -- (the list's zone across the sea: the way there; or a giver the list isn't about to come to: a trip)
          if inZone(cq.wp) or not RG.ListComes(RG.MapZone and RG.MapZone(cq.wp[1]), LIST_SOON_CQ) then off[#off + 1] = t end
        elseif RG.ErrandCity(cq.wp) then
          if RG.CitiesOnWay()[RG.ErrandCity(cq.wp)] then errands[#errands + 1] = t
          elseif tripIds and not RG.ErrandWaits(cq.id, cq.wp) then off[#off + 1] = t end
        elseif tripIds and not waits(cq.wp) then off[#off + 1] = t end
      end
    end
  end
  -- the Ordered Guide's dungeons: their quests to pick up where the plan goes (the rest, for the dungeon to run now, is
  -- fetched before the run: RG.WeaveStops in buildObjective)
  if weave and #weave.pickups > 0 then
    local have = {}
    for _, t in ipairs(tasks) do if t.id and t.act == "pickup" then have[t.id] = true end end
    for _, p in ipairs(weave.pickups) do
      if not have[p.id] and not logged(p.id, p.name) and inZone(p.wp) and (not listKeep or (listKeep[p.id] and not listEarly(p.id, listAt))) then
        local pp = pt(p.wp)
        if pp then have[p.id] = true; tasks[#tasks + 1] = { act = "pickup", title = p.name, id = p.id, label = p.label, pts = { pp }, level = p.level } end
      end
    end
  end
  -- (RG.TRY.early = N, the Ordered Guide's: a quest it holds for later, more than its gate above you, is picked up at a
  -- giver the plan goes to anyway when it opens within N levels; doing it still waits. Picking up costs nothing, and
  -- coming back a level later for it was most of the bot's trips back: Minshina's Skull at Master Gadrin, at 5)
  local early = mode == "guide" and RG.TRY and tonumber(RG.TRY.early)
  if early and cur and zoneLike then
    local lvl = UnitLevel and UnitLevel("player") or 1
    local isDone = RG.QuestDone or function() return false end
    local nearPlan = nearPlanOf(tasks)
    local have = {}
    for _, t in ipairs(tasks) do if t.id then have[t.id] = true end end
    for i = 1, #(RG.STEPS[r.zone .. "|" .. r.from] or {}) do
      if i == cur or not RG.StepIsDone(r, i) then
        for _, id in ipairs(RG.STEP_QUESTS[r.zone .. "|" .. r.from][i] or {}) do
          local d = RG.QDATA and RG.QDATA[id]
          local at = d and d.s and not have[id] and not logged(id, d.n) and not isDone(id) and RG.QuestForLater and RG.QuestForLater(id, d.l)
          if at and at <= lvl + early and not RG.QuestBlocked(id, d, isDone) and not (RG.QuestLeftOut and RG.QuestLeftOut(id)) then
            local swp = { d.s[1], d.s[2], d.s[3], d.s[4] ~= "" and d.s[4] or d.n }
            local p = inZone(swp) and pt(swp)
            if p and nearPlan(p) then
              have[id] = true
              tasks[#tasks + 1] = { act = "pickup", title = d.n, id = id, label = d.s[4], pts = { p }, level = d.l }
            end
          end
        end
      end
    end
  end
  -- what a quest of the zone waits on that starts in another zone and ends in this one, not done on your way there: a
  -- trip, as the zone's other quests out of it. The Atal'ai Exile (from Fel'zerul in Stonard to the exile in the
  -- Hinterlands) comes before the Hinterlands' Return to Fel'Zerul; with the Swamp of Sorrows passed by, the step waited
  -- on it for good. The guide's own rules still decide (a quest it leaves out, or for later, isn't one).
  if tripIds and cur then
    local isDone = RG.QuestDone or function() return false end
    local have = {}
    for _, t in ipairs(tasks) do if t.id then have[t.id] = true end end
    for _, t in ipairs(off) do if t.id then have[t.id] = true end end
    local ask = mode == "guide" and RG.QuestHeld or RG.QuestBlocked
    for id, i in pairs(tripIds) do
      local d = RG.QDATA and RG.QDATA[id]
      if d and not isDone(id) and not logged(id, d.n) and not (i ~= cur and RG.StepIsDone(r, i)) then
        local before = {}
        for _, p in ipairs(d.pg or {}) do before[#before + 1] = p end
        if d.ps and #d.ps == 1 then before[#before + 1] = d.ps[1] end
        for _, p in ipairs(before) do
          local pd = RG.QDATA[p]
          if pd and not tripIds[p] and not have[p] and pd.s and pd.e and pd.e[1] and inZone(pd.e) and not inZone(pd.s)
            and not pd.rep and not isDone(p) and not logged(p, pd.n) and (not RG.QuestForMe or RG.QuestForMe(pd))
            and not (RG.QuestHiddenFromRoute and RG.QuestHiddenFromRoute(p)) and not ask(p, pd, isDone) then
            have[p] = true
            off[#off + 1] = { act = "pickup", title = pd.n, id = p, label = pd.s[4], wp = { pd.s[1], pd.s[2], pd.s[3], pd.s[4] ~= "" and pd.s[4] or pd.n }, level = pd.l, step = i }
          end
        end
      end
    end
  end
  -- what the giver you're talking to offers (RG.TalkOffers, Speed.lua): a quest of the route entry the plan has no
  -- pick-up for gets one here, where you stand, whatever kept it out. Rootwork was in Marn Euhorn's quest window and on
  -- no line of the card (the user's report, 2026-12-02; not seen again in the simulated world). The guide's own rules
  -- still hold (RG.QuestHeld): a quest it leaves out or for later isn't offered back.
  local talk = mode ~= "log" and mode ~= "prep" and RG.TalkOffers and RG.TalkOffers()
  if talk and px then
    local have = {}
    for _, t in ipairs(tasks) do if t.id and t.act == "pickup" then have[t.id] = true end end
    local rr = RG.CurrentRouteEntry and RG.CurrentRouteEntry()
    local inRoute = {}
    for _, ids in pairs(rr and RG.STEP_QUESTS and RG.STEP_QUESTS[rr.zone .. "|" .. rr.from] or {}) do for _, id in ipairs(ids) do inRoute[id] = true end end
    local isDone = RG.QuestDone or function() return false end
    for id in pairs(talk.ids) do
      local d = RG.QDATA and RG.QDATA[id]
      if d and inRoute[id] and not have[id] and not d.rep and not logged(id, d.n) and not isDone(id) and (not listKeep or (listKeep[id] and not listEarly(id, listAt)))
        and not (RG.QuestHiddenFromRoute and RG.QuestHiddenFromRoute(id))
        and not (mode == "guide" and RG.QuestHeld(id, d, isDone)) then
        have[id] = true
        tasks[#tasks + 1] = { act = "pickup", title = d.n, id = id, label = talk.npc, pts = { { x = px, y = py, wp = talk.wp } }, level = d.l }
      end
    end
  end
  -- while you're there (the guide): a quest of this step or a later one of the zone whose giver stands where the plan
  -- already goes is picked up then, not on a trip back; one that waits on a quest handed in there comes right after
  -- that hand-in (Seeking Spiritual Aid, then Cleansed Water Returns to Felwood from Islen Waterseer in the Barrens)
  if cur and mode == "guide" and not wide then
    local key = r.zone .. "|" .. r.from
    local sq = RG.STEP_QUESTS and RG.STEP_QUESTS[key] or {}
    local turnins, have = {}, {}
    for _, t in ipairs(tasks) do
      if t.act == "turnin" and t.id then turnins[t.id] = t end
      if t.id then have[t.id] = true end
    end
    local nearPlan = nearPlanOf(tasks)
    local isDone = RG.QuestDone or function() return false end
    for i = cur, #(RG.STEPS[key] or {}) do
      if i == cur or not RG.StepIsDone(r, i) then
        for _, id in ipairs(sq[i] or {}) do
          local d = RG.QDATA and RG.QDATA[id]
          if d and d.s and not d.rep and not have[id] and not logged(id, d.n) and not isDone(id)
            and (not RG.QuestForMe or RG.QuestForMe(d)) and not (RG.HideProfQuest and RG.HideProfQuest(id))
            and not (RG.QuestIsGrey and RG.QuestIsGrey(d.l)) then
            local swp = { d.s[1], d.s[2], d.s[3], d.s[4] ~= "" and d.s[4] or d.n }
            local p = inZone(swp) and pt(swp)
            if p and nearPlan(p) then
              local after
              local why = RG.QuestHeld(id, d, function(q)
                if turnins[q] then after = after or turnins[q]; return true end
                return isDone(q)
              end)
              if not why then
                have[id] = true
                tasks[#tasks + 1] = { act = "pickup", title = d.n, id = id, label = d.s[4], pts = { p }, level = d.l, deps = after and { after } or nil }
              end
            end
          end
        end
      end
    end
  end
  -- the dungeon's chains: their quests to pick up
  if prep then
    for _, pk in ipairs(prep.pickups) do
      if not logged(pk.id, pk.name) then
        local p = pt(pk.wp)
        if p then tasks[#tasks + 1] = { act = "pickup", title = pk.name, id = pk.id, label = pk.label, pts = { p }, level = pk.level, door = pk.drops and atDoor(pk.id) or nil }
        else off[#off + 1] = { act = "pickup", title = pk.name, id = pk.id, label = pk.label, wp = pk.wp, level = pk.level, door = pk.drops and atDoor(pk.id) or nil } end
      end
    end
  end
  -- worthwhile quests just around you, even when the route has not reached them yet (not for the guide, which keeps to
  -- its route, nor for your quest log, which keeps to what you have)
  if mode ~= "prep" and (mode == "zone" or not opt("routeGuide")) then
  if not (RG.db and RG.db.newQuests == false) and RG.NearbyNewQuests then
    local have = {}
    for _, t in ipairs(tasks) do have[t.title] = true end
    local added = 0
    for _, q in ipairs(RG.NearbyNewQuests(6, true)) do
      if added >= 3 then break end
      if not have[q.name] and not logged(q.id, q.name) and (q.dist or 99999) <= 900 then
        local p = pt(q.wp)
        if p and inZone(q.wp) and not (RG.QuestHiddenFromRoute and RG.QuestHiddenFromRoute(q.id)) then tasks[#tasks + 1] = { act = "pickup", title = q.name, id = q.id, label = q.giver, pts = { p }, level = q.lvl }; have[q.name] = true; added = added + 1 end
      end
    end
  end
  end
  -- one whose starting item is in your bags is started from there (the tracker's "Start from your bags"): no trip to the
  -- mob that drops it
  if RG.HeldStarter and next(RG.HeldStarters()) then
    for _, list in ipairs({ tasks, off, errands }) do
      for i = #list, 1, -1 do
        if list[i].act == "pickup" and RG.HeldStarter(list[i].id) then table.remove(list, i) end
      end
    end
  end
  -- (RG.TRY.extra = yards, the Ordered Guide's: a quest you took that its plan leaves out, RG.QuestOffPlan, is done only
  -- on the way: each of its steps within that many yards of a stop the plan makes anyway, the spots farther off dropped.
  -- One with a step nowhere near is left out, "not worth it" under Also in your log. Picking it up is behind you, but
  -- going out of the way for the rest is what the plan left it out for. One ready to hand in is still handed in: only
  -- the walk is left. The user's pick, 2026-12-20)
  local extraR = mode == "guide" and tonumber(RG.TRY.extra)
  if extraR and RG.QuestOffPlan then
    local isExtra, anyExtra = {}, false
    for _, q in ipairs(quests) do
      if q.id and not q.complete and not (weave and (weave.keep[q.id] or weave.visitOf[q.id])) and not isChosen(q.id) and RG.QuestOffPlan(q.id) then
        isExtra[q.id] = true; anyExtra = true
      end
    end
    if anyExtra then
      local planned = {}
      for _, t in ipairs(tasks) do if not (t.id and isExtra[t.id]) then planned[#planned + 1] = t end end
      local near = nearPlanOf(planned, extraR)
      local drop = {}
      for _, t in ipairs(tasks) do
        if t.id and isExtra[t.id] and not drop[t.id] then
          local pts = {}
          for _, p in ipairs(t.pts) do if near(p) then pts[#pts + 1] = p end end
          if #pts == 0 then drop[t.id] = true else t.pts = pts; t.extra = true end
        end
      end
      if next(drop) then
        local kept = {}
        for _, t in ipairs(tasks) do if not (t.id and drop[t.id]) then kept[#kept + 1] = t end end
        tasks = kept
      end
    end
  end
  -- (...and one ready to hand in that it leaves out says so too)
  if mode == "guide" and RG.QuestOffPlan then
    for _, t in ipairs(tasks) do
      if t.act == "turnin" and not t.extra and t.id and logIds[t.id] and not (weave and (weave.keep[t.id] or weave.visitOf[t.id])) and not isChosen(t.id) and RG.QuestOffPlan(t.id) then t.extra = true end
    end
  end
  -- What a quest you're finishing opens on the spot (A Fitting End: Amalgamated Marrow from the Bone Pile where you
  -- hand it in, then A Revenge Now Bitter from Felflick): its next quests are in the plan too, each waiting on the one
  -- before (picked up after the hand-in, done after the pickup, handed in after that). The plan can then see that
  -- finishing a chain here keeps you busy here, instead of leaving for another camp and coming back for the rest. Two
  -- quests deep, from hand-ins in the plan; quests in your log, done, not for you or blocked by something else stay out.
  if mode ~= "prep" and RG.QDATA then
    local have = {}
    for _, t in ipairs(tasks) do if t.id then have[t.id] = true end end
    local isDone = RG.QuestDone or function() return false end
    local added = 0
    -- (a grey quest is left out, unless what it leads to isn't: RG.GreyChain)
    local greyChain = RG.GreyChain or function() return false end
    local function chainFrom(t, depth, opened)
      local _, _, list = chainNear(t.id)
      for _, f in ipairs(list) do
        local d = RG.QDATA[f]
        if added < CHAIN_MAX and d and not have[f] and not logged(f, d.n) and not isDone(f) and not d.rep and wanted(nil, f, d.n) and not (RG.HeldStarter and RG.HeldStarter(f))
          and not (RG.HideProfQuest and RG.HideProfQuest(f)) and not greyChain(f) then
          -- (it may wait only on quests of this chain: the one handed in here, and the ones before it in the plan)
          opened[t.id] = true
          local why = RG.QuestHeld and RG.QuestHeld(f, d, function(q) return opened[q] or isDone(q) end, nil, true)
          local cw = chainWps(f)
          local p0 = cw and cw.s and inZone(cw.s) and pt(cw.s)
          if p0 and t.pts[1] and dist(p0.x, p0.y, t.pts[1].x, t.pts[1].y) > CHAIN_GO then p0 = nil end
          if not why and p0 then
            have[f] = true
            local level = d.l
            local up = { act = "pickup", title = d.n, id = f, label = cw.s[4], pts = { p0 }, level = level, deps = { t }, chain = true }
            tasks[#tasks + 1] = up; added = added + 1
            -- (only what's done around where the quest before it ends: the storyline going on here, not its parts across
            -- the zone, which would only change how the rest of the trip is planned)
            local base = t.pts[1]
            local function close(p) return p and base and dist(p.x, p.y, base.x, base.y) <= CHAIN_GO end
            local doing = {}
            for _, o in ipairs(cw.o) do
              local pts = {}
              for _, w in ipairs(o.wps) do if inZone(w) then local p = pt(w); if close(p) then pts[#pts + 1] = p end end end
              if #pts > 0 then
                local dt = { act = "doing", title = d.n, id = f, label = o.label, okind = o.kind, pts = pts, level = level, deps = { up }, chain = true }
                tasks[#tasks + 1] = dt; doing[#doing + 1] = dt; added = added + 1
              end
            end
            local pe = cw.e and inZone(cw.e) and pt(cw.e)
            if close(pe) and #doing == #cw.o then
              local tin = { act = "turnin", title = d.n, id = f, label = cw.e[4], pts = { pe }, level = level, deps = (#doing > 0) and doing or { up }, chain = true }
              tasks[#tasks + 1] = tin; added = added + 1
              if depth < 2 then chainFrom(tin, depth + 1, opened) end
            end
          end
        end
      end
    end
    local hand = {}
    for _, t in ipairs(tasks) do if t.act == "turnin" and t.id and not t.chain then hand[#hand + 1] = t end end
    for _, t in ipairs(hand) do chainFrom(t, 1, {}) end
    -- (and what one you've just handed in opens there: once Samophlange is handed in to Sputtervalve, his Wenikee
    -- Boltbucket is no hand-in's next quest any more, and too low for the quests-nearby list, so it was left for a trip back)
    if RG.TurnedInAt and GetTime then
      local now = GetTime()
      for id, d in pairs(recentTurnIns) do
        local at = RG.TurnedInAt(id)
        if not at or now - at > 120 then recentTurnIns[id] = nil
        elseif d.e and d.e[1] then
          local p = pt({ d.e[1], d.e[2], d.e[3] })
          if p then chainFrom({ act = "turnin", id = id, pts = { p }, done = true }, 1, {}) end
        end
      end
    end
  end
  -- Same mob, one trip: an objective isn't started while a quest still to pick up close by wants the same mob (kill
  -- ten of them for one quest, loot eight of their hides for another). Picked up first, both are done with the same
  -- kills. Only a pickup you can make now, whose giver isn't a long way from where the mob lives (SAME_MOB_YD); one
  -- you skipped holds nothing up (planFromTasks).
  if RG.QDATA and mode ~= "prep" and RG.TRY.sameMob then
    local picks
    for _, t in ipairs(tasks) do
      if t.act == "pickup" and t.id and not t.deps and t.pts[1] then
        local mobs = questMobs(t.id)
        if mobs then picks = picks or {}; picks[#picks + 1] = t; t.mobs = mobs end
      end
    end
    for _, t in ipairs(picks and tasks or {}) do
      if t.act == "doing" and t.id and not t.chain and not t.deps then
        local mine = questMobs(t.id, t.label)
        for _, p in ipairs(mine and picks or {}) do
          if p.id ~= t.id then
            local shared = false
            for name in pairs(mine) do if p.mobs[name] then shared = true break end end
            if shared then
              local g = p.pts[1]
              for _, sp in ipairs(t.pts) do
                if dist(g.x, g.y, sp.x, sp.y) <= SAME_MOB_YD then t.wait = t.wait or {}; t.wait[#t.wait + 1] = p break end
              end
            end
          end
        end
      end
    end
  end
  -- (each task of a dungeon's quest says which: the card says it's only for that dungeon, and Skip offers to leave it out)
  if weave then
    for _, t in ipairs(tasks) do if t.id and weave.visitOf[t.id] then t.dungeon = weave.visitOf[t.id] end end
    for _, t in ipairs(off) do if t.id and weave.visitOf[t.id] then t.dungeon = weave.visitOf[t.id] end end
  elseif weaveCollect then
    for _, t in ipairs(tasks) do if t.id then t.dungeon = weaveCollect.visit end end
    for _, t in ipairs(off) do if t.id then t.dungeon = weaveCollect.visit end end
  end
  -- (what a catch up or a chain skip left out, and "Never suggest it again", whichever way it came in: the route's
  -- pick-ups don't ask wanted(). A hand-in of one in your log, ready, still stays)
  if dropped or ignored then
    local function keep(t)
      if not t.id then return true end
      if dropped and dropped[t.id] and t.act ~= "turnin" then return false end
      if ignored and ignored[t.id] and t.act == "pickup" then return false end
      return true
    end
    for _, list in ipairs({ tasks, off, errands }) do
      for i = #list, 1, -1 do if not keep(list[i]) then table.remove(list, i) end end
    end
  end
  return tasks, elsewhere, c, px, py, (prep or tripIds) and off or nil, tripIds ~= nil, zoneName, errands
end

-- Preobtaining a dungeon's quests: its steps on another continent come after the ones on yours, in the order of the
-- dungeon's chains (each quest picked up, done, then handed in), so there's always a step to go and do (the arrow shows
-- the way across). Steps at the same spot are one stop.
local OFF_ACT = { pickup = 1, doing = 2, turnin = 3 }
local function offStops(off)
  if not off or #off == 0 then return {} end
  local order = weaveOrder or (RG.PrepOrder and RG.PrepOrder()) or {}
  for i, t in ipairs(off) do t._i = i end
  table.sort(off, function(a, b)
    local oa, ob = order[a.id] or 9999, order[b.id] or 9999
    if oa ~= ob then return oa < ob end
    if a.act ~= b.act then return OFF_ACT[a.act] < OFF_ACT[b.act] end
    return a._i < b._i
  end)
  -- (the same spot: within R_NEAR yards, as a stop on your continent takes in)
  local function same(a, b)
    if not (a and b and a[1] == b[1]) then return false end
    if math.abs(a[2] - b[2]) < 1 and math.abs(a[3] - b[3]) < 1 then return true end
    if not RG.ToWorld then return false end
    local c1, x1, y1 = RG.ToWorld(a[1], a[2], a[3])
    local c2, x2, y2 = RG.ToWorld(b[1], b[2], b[3])
    return c1 ~= nil and c1 == c2 and x1 and x2 and dist(x1, y1, x2, y2) <= R_NEAR
  end
  local stops = {}
  for _, t in ipairs(off) do
    t.pts = {}
    local at = stops[#stops]
    if not (at and at.wp and same(at.wp, t.wp)) then at = nil end
    -- a pick-up joins any stop already at its spot: Kargath's four givers are one stop, not four with Searing Gorge
    -- in between (a hand-in or an objective only joins the stop before it, so it stays after what it needs)
    if not at and t.act == "pickup" and t.wp then
      for _, s in ipairs(stops) do if s.wp and same(s.wp, t.wp) then at = s break end end
    end
    if at then
      at.items[#at.items + 1] = t
    else
      stops[#stops + 1] = { items = { t }, wp = t.wp, act = t.act, key = taskKey(t), off = true }
    end
  end
  return stops
end

-- Zone Quests: the zone's trips out (see buildTasks), after the stops in the zone. What's at one spot is one stop (Nami
-- and Umaron Stragarelm in Everlook); the nearest first on your continent, then the rest in the route's order; a stop
-- you skipped goes last.
local function tripStops(off, c, px, py)
  if not off or #off == 0 then return {} end
  local now = GetTime and GetTime() or 0
  for i, t in ipairs(off) do t._i = i end
  table.sort(off, function(a, b)
    if (a.step or 999) ~= (b.step or 999) then return (a.step or 999) < (b.step or 999) end
    return a._i < b._i
  end)
  local stops = {}
  for _, t in ipairs(off) do
    t.pts = {}
    local at
    for _, s in ipairs(stops) do
      if s.wp[1] == t.wp[1] and math.abs(s.wp[2] - t.wp[2]) < 1 and math.abs(s.wp[3] - t.wp[3]) < 1 then at = s break end
    end
    if at then at.items[#at.items + 1] = t
    else
      local st = { items = { t }, wp = t.wp, off = true, _n = #stops + 1 }
      local c2, x, y = RG.ToWorld(t.wp[1], t.wp[2], t.wp[3])
      if c and c2 == c and x then st.x, st.y, st.pd = x, y, dist(px, py, x, y) end
      stops[#stops + 1] = st
    end
  end
  for _, s in ipairs(stops) do
    table.sort(s.items, function(a, b)
      if a.act ~= b.act then return ACT_RANK[a.act] < ACT_RANK[b.act] end
      return (a.title or "") < (b.title or "")
    end)
    s.act, s.key = s.items[1].act, taskKey(s.items[1])
    s._sk = false
    for _, t in ipairs(s.items) do
      t._sk = (skipUntil[taskKey(t)] or 0) > now or (skipQuest[t.title] or 0) > now
      if t._sk then s._sk = true end
    end
  end
  table.sort(stops, function(a, b)
    if a._sk ~= b._sk then return not a._sk end
    if (a.pd ~= nil) ~= (b.pd ~= nil) then return a.pd ~= nil end
    if a.pd and b.pd and a.pd ~= b.pd then return a.pd < b.pd end
    return a._n < b._n
  end)
  return stops
end

-- how much a task is worth to you: XP-giving quests of your level first, grey ones last
local WORTH_W = { [0] = 0.2, [1] = 0.45, [2] = 0.7, [3] = 0.95, [4] = 1.15 }
-- Quests that start where this one is finished (A Fitting End at the Bone Pile opens Amalgamated Marrow there; The
-- Experimental Method, handed in to the Curious Crow, opens The Western Post from the Crow): finishing it there means
-- more to do on the spot, so the guide follows a chain through instead of leaving for another quest's camp. How many
-- (by name: one per faction counts once), worked out once per quest.
local CHAIN_NEAR = 100   -- yards between where a quest ends and where the next one starts
local chainHere, chainList, chainPrev = {}, nil, nil
-- (who follows each quest, and what comes before each, from the quest data: made once)
local function chainIndex()
  if chainList then return end
  chainList, chainPrev = {}, {}
  local function link(p, q)
    chainList[p] = chainList[p] or {}; table.insert(chainList[p], q)
    chainPrev[q] = chainPrev[q] or {}; table.insert(chainPrev[q], p)
  end
  for qid, d in pairs(RG.QDATA) do
    for _, key in ipairs({ "ps", "pg" }) do for _, p in ipairs(d[key] or {}) do link(p, qid) end end
  end
  for qid, d in pairs(RG.QDATA) do if d.nx then link(qid, d.nx) end end
end
-- Is the quest before this one in its chain one you handed in a little while ago (A Revenge Now Bitter, right after
-- Amalgamated Marrow)? Then it's the storyline you're in. (Most quests have an earlier part somewhere: only a recent
-- one says you're following it now.)
local function chainJustBefore(id)
  if not RG.TurnedInAt then return false end
  chainIndex()
  local now = GetTime and GetTime() or 0
  for _, p in ipairs(chainPrev[id] or {}) do
    local t = RG.TurnedInAt(p)
    if t and now - t <= CHAIN_RECENT then return true end
  end
  return false
end
-- Is this task part of a storyline that goes on: a quest of the chain still to come (t.chain), a hand-in (or an
-- objective where it's handed in) whose next quest starts right there, or a quest whose earlier part you've just done?
inChain = function(t)
  if t.chain then return true end
  if not (t.id and RG.QDATA) then return false end
  if chainJustBefore(t.id) then return true end
  if t.act ~= "turnin" and t.act ~= "doing" then return false end
  local n, e = chainNear(t.id)
  if n == 0 then return false end
  if t.act == "turnin" then return true end
  -- (an objective: only its spots where the quest is handed in, as a set; a camp elsewhere isn't the storyline's)
  local here
  for _, p in ipairs(t.pts or {}) do
    if e and dist(p.x, p.y, e.x, e.y) <= CHAIN_NEAR then here = here or {}; here[p] = true end
  end
  return here or false
end
chainNear = function(id)
  if not (id and RG.QDATA) then return 0, nil, {} end
  local c = chainHere[id]
  if c then return c[1], c[2], c[3] end
  chainIndex()
  local d, n, ec, ex, ey = RG.QDATA[id], 0, nil, nil, nil
  local list = {}
  if d and d.e and d.e[1] and RG.ToWorld then
    ec, ex, ey = RG.ToWorld(d.e[1], d.e[2], d.e[3])
    local names = {}
    for _, f in ipairs(chainList[id] or {}) do
      local fd = RG.QDATA[f]
      local s = fd and (fd.s or (fd.si and fd.si[4] and fd.si[4][1]))
      if s and ec and not names[fd.n] and (not RG.QuestForMe or RG.QuestForMe(fd)) then
        local c2, x, y = RG.ToWorld(s[1], s[2], s[3])
        if c2 == ec and dist(ex, ey, x, y) <= CHAIN_NEAR then names[fd.n] = true; n = n + 1; list[#list + 1] = f end
      end
    end
  end
  local endPt = ec and { x = ex, y = ey } or nil
  chainHere[id] = { n, endPt, list }
  return n, endPt, list
end

-- A quest's places as waypoints (where it starts, its objectives' spots, where it ends), made once per quest so the
-- plan's world points for them are kept too (see buildTasks: the next quests of a chain).
local chainWpCache = {}
chainWps = function(id)
  local c = chainWpCache[id]
  if c ~= nil then return c or nil end
  local d = RG.QDATA and RG.QDATA[id]
  if not d then chainWpCache[id] = false return nil end
  local s = d.s or (d.si and d.si[4] and d.si[4][1])
  local label = d.s and (d.s[4] ~= "" and d.s[4] or d.n) or (d.si and d.si[2]) or d.n
  c = { o = {} }
  if s then c.s = { s[1], s[2], s[3], label } end
  if d.e and d.e[1] then c.e = { d.e[1], d.e[2], d.e[3], (d.e[4] and d.e[4] ~= "") and d.e[4] or d.n } end
  for _, o in ipairs(d.o or {}) do
    local wps = {}
    for i, sp in ipairs(o[4] or {}) do if i > 12 then break end; wps[#wps + 1] = { sp[1], sp[2], sp[3], o[2] } end
    if #wps > 0 then c.o[#c.o + 1] = { label = o[2], kind = o[1], wps = wps } end
  end
  chainWpCache[id] = c
  return c
end

local function taskWeight(t)
  local w = 1
  if t.level and RG.QuestWorth then
    local _, _, _, rank = RG.QuestWorth(t.level, t.group, t.id)
    w = WORTH_W[rank or 2] or 1
  end
  if t.act == "turnin" then return math.max(0.8, w * 1.5) end   -- hand-ins bank the XP and open the next quest
  if t.act == "pickup" then return w * 0.85 end
  return w
end

local function planFromTasks(tasks, px, py)
  local stops, total = {}, 0
  local pending = {}
  local now = GetTime and GetTime() or 0
  -- (what a task is worth and whether you skipped it do not change while planning: worked out once, not per spot and per round)
  for _, t in ipairs(tasks) do
    t.done = false; pending[#pending + 1] = t
    t._w = taskWeight(t)
    t._sk = (skipUntil[taskKey(t)] or 0) > now or (skipQuest[t.title] or 0) > now
    t._chainy = inChain(t)
  end
  local R2 = R_NEAR * R_NEAR
  -- is (ax,ay) within R_NEAR of (bx,by)? Squared, and only the borderline cases take the square root, so the answers are the same
  local function near(ax, ay, bx, by)
    local dx, dy = ax - bx, ay - by
    local d2 = dx * dx + dy * dy
    if d2 < R2 * 0.999999999 then return true end
    if d2 > R2 * 1.000000001 then return false end
    return math.sqrt(d2) <= R_NEAR
  end
  -- which tasks have a spot close to each spot, in task order: found once, since only "is that task still ready" changes between rounds
  -- (spots are filed in a grid of R_NEAR-yard cells so only the neighbouring cells are compared)
  local cells, nearTasks = {}, {}
  for i, t in ipairs(tasks) do
    t._i = i
    for _, p in ipairs(t.pts) do
      local k = math.floor(p.x / R_NEAR) * 65536 + math.floor(p.y / R_NEAR)
      local c = cells[k]; if not c then c = {}; cells[k] = c end
      c[#c + 1] = { p, t }
    end
  end
  local stamp, mark = 0, {}
  for _, t in ipairs(tasks) do
    for _, p in ipairs(t.pts) do
      stamp = stamp + 1
      local list = {}
      local gx, gy = math.floor(p.x / R_NEAR), math.floor(p.y / R_NEAR)
      for ix = gx - 1, gx + 1 do
        for iy = gy - 1, gy + 1 do
          local c = cells[ix * 65536 + iy]
          if c then
            for _, e in ipairs(c) do
              local u = e[2]
              if mark[u] ~= stamp and near(p.x, p.y, e[1].x, e[1].y) then mark[u] = stamp; list[#list + 1] = u end
            end
          end
        end
      end
      if #list > 1 then table.sort(list, function(a, b) return a._i < b._i end) end
      nearTasks[p] = list
    end
  end
  -- (what's done at a dungeon's door, t.door, waits until nothing else can be done; what you skipped doesn't hold it up)
  local doorShut = false
  local function ready(t)
    if t.done or (doorShut and t.door) then return false end
    if t.deps then for _, d in ipairs(t.deps) do if not d.done then return false end end end
    -- (a quest to pick up first, for the same mob: buildTasks. One you skipped doesn't hold this up)
    if t.wait then for _, d in ipairs(t.wait) do if not d.done and not d._sk then return false end end end
    return true
  end
  local function lookAtDoor()
    doorShut = false
    local door = false
    for _, t in ipairs(pending) do if t.door then door = true break end end
    if not door then return end
    for _, t in ipairs(pending) do
      if not t.door and not t._sk and #t.pts > 0 and ready(t) then doorShut = true return end
    end
  end
  -- The rule of thumb: from (cx, cy), the spot that's cheapest for what's done there (a spot where several tasks wait
  -- counts for each of them; a quest worth more XP counts for more; a skipped one goes last). With k: also the k
  -- cheapest different spots in cand[1..n] (cand[1] the cheapest), plus the nearest spot not skipped.
  local function cheapest(cx, cy, k, cand, candC)
    local n, nearest, nearD, best, bestCost = 0, nil, nil, nil, nil
    for _, t in ipairs(pending) do
      if ready(t) then
        local w, extra = t._w, t._sk and 20000 or 0
        for _, p in ipairs(t.pts) do
          local d = dist(cx, cy, p.x, p.y)
          local cover = 0
          for _, u in ipairs(nearTasks[p]) do if ready(u) then cover = cover + 1 end end
          local cost = (d + 40) / math.max(1, cover) / w + extra
          if not bestCost or cost < bestCost then best, bestCost = p, cost end
          if k then
            if not t._sk and (not nearD or d < nearD) then nearest, nearD = p, d end
            -- (kept sorted, k at most; a spot at the same place as one already kept is the same stop)
            local same, moved = false, false
            for i = 1, n do if math.abs(cand[i].x - p.x) < 1 and math.abs(cand[i].y - p.y) < 1 then same = i break end end
            if same then
              if cost < candC[same] then cand[same], candC[same] = p, cost; moved = true end
            elseif n < k or cost < candC[n] then
              if n < k then n = n + 1 end
              cand[n], candC[n] = p, cost; moved = true
            end
            -- (kept in order only when something changed: it was sorted again after every spot of every task)
            if moved then
              for i = 2, n do
                local j = i
                while j > 1 and candC[j] < candC[j - 1] do
                  cand[j], cand[j - 1], candC[j], candC[j - 1] = cand[j - 1], cand[j], candC[j - 1], candC[j]
                  j = j - 1
                end
              end
            end
          end
        end
      end
    end
    if k and nearest then
      local have = false
      for i = 1, n do if cand[i] == nearest then have = true end end
      if not have then n = n + 1; cand[n], candC[n] = nearest, math.huge end
    end
    return best, n
  end
  -- everything ready at spot p is done there: the tasks (added to marked), and 20000 yards' worth when one was skipped
  local function visit(p, marked)
    local first, pen = #marked + 1, 0
    for _, u in ipairs(nearTasks[p]) do if ready(u) then marked[#marked + 1] = u end end
    for i = first, #marked do marked[i].done = true; if marked[i]._sk then pen = 20000 end end
    return pen
  end
  -- the walk that's left from (cx, cy) following the rule of thumb to the end (then everything is put back as it was)
  local function rollout(cx, cy)
    local marked, walk = {}, 0
    for _ = 1, 60 do
      local p = cheapest(cx, cy)
      if not p then break end
      walk = walk + dist(cx, cy, p.x, p.y) + visit(p, marked)
      cx, cy = p.x, p.y
    end
    for _, u in ipairs(marked) do u.done = false end
    return walk
  end
  -- The first few stops (the current step and the next ones the tracker lists) look at the whole trip: each of the
  -- best few next spots is tried, the rest of the trip finished from it by the rule of thumb, and the spot with the
  -- least walking in all is taken. So a camp of four objectives a long way off doesn't come before a quick one close
  -- by, and a hand-in on the way is done on the way. (Further stops: the rule of thumb alone, as the list moves on.)
  -- Storylines first: while a stop of a quest chain you're in (a quest with an earlier or a later part: A Fitting End,
  -- then Amalgamated Marrow at the same altar, then A Revenge Now Bitter at Felflick, handed in to the Curious Crow)
  -- is within CHAIN_GO yards, the next stop is the best of those by the rule of thumb; quests on their own (a camp of
  -- shrubs to kill for three of them) wait until it's done. Walking alone can't see this: the plan does everything in
  -- the end either way, and leaving a chain half done for a camp a little further on came out a few yards shorter.
  local function chainFirst(cx0, cy0)
    local best, bestCost
    for _, t in ipairs(pending) do
      if t._chainy and not t._sk and ready(t) then
        for _, p in ipairs(t.pts) do
          local d = dist(cx0, cy0, p.x, p.y)
          if d <= CHAIN_GO and (t._chainy == true or t._chainy[p]) then
            local cover = 0
            for _, u in ipairs(nearTasks[p]) do if ready(u) then cover = cover + 1 end end
            local cost = (d + 40) / math.max(1, cover) / t._w
            if not bestCost or cost < bestCost then best, bestCost = p, cost end
          end
        end
      end
    end
    return best
  end
  local LOOK, K = 3, (#tasks > 40 and 3 or 4)
  local cand, candC = {}, {}
  local cx, cy = px, py
  for round = 1, 60 do
    local bestPt, n
    lookAtDoor()
    -- a quest chain you're in, close by, is finished first (see chainFirst)
    bestPt = chainFirst(cx, cy)
    if bestPt then
    elseif round <= LOOK then
      bestPt, n = cheapest(cx, cy, K, cand, candC)
      if n > 1 then
        local bestTotal, bestFresh
        for i = 1, n do
          local p, marked = cand[i], {}
          -- (a spot where all that waits is what you skipped isn't gone to while there's anything else. Every order
          -- of the trip pays for a skipped stop once, so the whole trip's length alone brought it straight back
          -- whenever it was on the way: Skip on the first of two stops left the same stop the current step)
          local fresh = false
          for _, u in ipairs(nearTasks[p]) do if not u._sk and ready(u) then fresh = true break end end
          local tot = dist(cx, cy, p.x, p.y) + visit(p, marked)
          tot = tot + rollout(p.x, p.y)
          for _, u in ipairs(marked) do u.done = false end
          -- (the rule of thumb's own pick, tried first, keeps a tie)
          if bestTotal == nil or (fresh and not bestFresh) or (fresh == bestFresh and tot < bestTotal - 1) then bestTotal, bestPt, bestFresh = tot, p, fresh end
        end
      end
    else bestPt = cheapest(cx, cy) end
    if not bestPt then break end
    local items = {}
    visit(bestPt, items)
    table.sort(items, function(a, b)
      if a.act ~= b.act then return ACT_RANK[a.act] < ACT_RANK[b.act] end
      return (a.title or "") < (b.title or "")
    end)
    -- (the hand-ins and pick-ups of a stop in walking order, each quest giver's together: a stop takes in everyone within
    -- R_NEAR yards, and Gadgetzan's givers in the order of their quests' titles had you leave Chief Engineer Bilgewhizzle
    -- with Wastewander Justice still on offer, to come back for it)
    if #items > 2 then
      local spots, order2, rest = {}, {}, {}
      for _, it in ipairs(items) do
        if it.act == "doing" then rest[#rest + 1] = it
        else
          local best, bd
          for _, p in ipairs(it.pts) do
            local pd = dist(bestPt.x, bestPt.y, p.x, p.y)
            if not bd or pd < bd then best, bd = p, pd end
          end
          local sp
          for _, s in ipairs(spots) do if best and dist(s.x, s.y, best.x, best.y) <= 5 then sp = s break end end
          if not sp then sp = { x = best and best.x or bestPt.x, y = best and best.y or bestPt.y, items = {} }; spots[#spots + 1] = sp end
          sp.items[#sp.items + 1] = it
        end
      end
      if #spots > 1 then
        local x0, y0 = cx, cy
        while #spots > 0 do
          local bi, bd
          for i, s in ipairs(spots) do
            local sd = dist(x0, y0, s.x, s.y)
            if not bd or sd < bd then bi, bd = i, sd end
          end
          local s = table.remove(spots, bi)
          for _, it in ipairs(s.items) do order2[#order2 + 1] = it end
          x0, y0 = s.x, s.y
        end
        for _, it in ipairs(rest) do order2[#order2 + 1] = it end
        items = order2
      end
    end
    local d = dist(cx, cy, bestPt.x, bestPt.y)
    total = total + d
    stops[#stops + 1] = { items = items, x = bestPt.x, y = bestPt.y, wp = bestPt.wp, dist = d, pd = dist(px, py, bestPt.x, bestPt.y), act = items[1].act, key = taskKey(items[1]) }
    cx, cy = bestPt.x, bestPt.y
    local rest = {}
    for _, t in ipairs(pending) do if not t.done then rest[#rest + 1] = t end end
    pending = rest
    if #pending == 0 then break end
  end
  return stops, total
end

-- ---------------------------------------------------------------------------
-- Describing a stop
-- ---------------------------------------------------------------------------
-- How a quest with no giver starts (Objectives.lua's si): "loot" from a mob's drop (Shadumbra's Head, from Shadumbra),
-- "click" on an object (Fetid Corruption, from a Corrupted Growth); kind, the mob or object, the item. nil for a giver,
-- or an item lying about, which "Pick up" says right. ("Pick up Shadumbra's Head from Shadumbra" read as a quest from
-- an NPC: the user, 2026-12-23.) label: the mob the plan goes to, when it's one of those that drop it.
function RG.PickupStart(id, label)
  local d = id and RG.QDATA and RG.QDATA[id]
  local si = d and not d.s and d.si
  if not si then return nil end
  if si[1] == "i" and si[3] and si[3][1] then
    for _, m in ipairs(si[3]) do if m == label then return "loot", m, si[2] end end
    return "loot", si[3][1], si[2]
  elseif si[1] == "o" and si[2] then
    return "click", si[2]
  end
end
-- (an object's name after "Click": "the Corrupted Growth", not "the Rolf's corpse" or "the A half-eaten body")
local function theObject(name)
  name = tostring(name)
  if name:match("^[Tt]he ") or name:match("^[Aa]n? ") or name:find("'s ", 1, true) then return name end
  return "the " .. name
end
-- The words for a quest to pick up: "Loot Shadumbra's Head from Shadumbra", "Click Corrupted Growth for Fetid
-- Corruption", else nil (a giver: "Pick up X" as before)
function RG.PickupText(it)
  local kind, who = RG.PickupStart(it.id, it.label)
  if kind == "loot" then return "Loot " .. tostring(it.title) .. " from " .. who end
  if kind == "click" then return "Click " .. who .. " for " .. tostring(it.title) end
end
-- The card's line for one: "Kill Shadumbra and loot it: it starts the quest", "Click the Corrupted Growth: it starts
-- the quest"
function RG.PickupLine(id, label, title)
  local kind, who, item = RG.PickupStart(id, label)
  if kind == "loot" then
    return "Kill " .. who .. " and loot " .. ((item and item ~= title) and item or "it") .. ": it starts the quest"
  elseif kind == "click" then
    return "Click " .. theObject(who) .. ": it starts the quest"
  end
end

local function itemText(it, short)
  if it.act == "turnin" then return "Hand in " .. it.title .. ((not short and it.label and it.label ~= "") and (" to " .. it.label) or "") end
  if it.act == "pickup" then
    local own = RG.PickupText(it)
    if own then return own end
    return "Pick up " .. it.title .. ((not short and it.label and it.label ~= "") and (" from " .. it.label) or "")
  end
  local prog = (it.have and it.need and it.need > 0) and (" (" .. it.have .. "/" .. it.need .. ")") or ""
  return tostring(it.label or it.title) .. prog .. (short and "" or (" for " .. it.title))
end
local function stopText(stop, short)
  local t = itemText(stop.items[1], short)
  if #stop.items > 1 then t = t .. (short and "" or ("  +" .. (#stop.items - 1) .. " more here")) end
  return t
end

RG.StopText = stopText
local function stopWhy(stop, prev)
  local it = stop.items[1]
  local bits = {}
  if it.act == "turnin" then bits[#bits + 1] = "Quest complete: hand it in" .. ((it.label and it.label ~= "") and (" to " .. it.label) or "")
  elseif it.act == "pickup" then
    local kind, who = RG.PickupStart(it.id, it.label)
    bits[#bits + 1] = "Next quest on your route" .. ((kind == "loot" and (": it drops from " .. who)) or (kind == "click" and (": click " .. theObject(who)))
      or ((it.label and it.label ~= "") and (", from " .. it.label)) or "")
  else bits[#bits + 1] = "Closest spot to finish an objective in your log" end
  if #stop.items > 1 then
    local names = {}
    for i = 2, math.min(#stop.items, 4) do names[#names + 1] = itemText(stop.items[i], true) end
    bits[#bits + 1] = "also here: " .. table.concat(names, ", ") .. (#stop.items > 4 and ", ..." or "")
  end
  if stop.pd then bits[#bits + 1] = RG.FormatYards(math.floor(stop.pd)) .. " away"
  elseif stop.off then
    local z = stop.wp and RG.MapZone and RG.MapZone(stop.wp[1])
    bits[#bits + 1] = (z and (z .. ", ") or "") .. "on another continent: the arrow shows the way"
  end
  return table.concat(bits, "  ·  ")
end

-- ---------------------------------------------------------------------------
-- The shared objective
-- ---------------------------------------------------------------------------
local cache = { dirty = true, t = -99 }
local lastObjKey, objSince

-- A stop you picked yourself (a quest or step clicked on the tracker): it's the current step for 3 minutes whatever the
-- plan says; then only while you're on your way (closer than a minute ago) or there (working on it). Done, or
-- turned off: back to the plan.
-- The pick is the thing you clicked, not the place it's at: the quests to pick up there, the objective, the hand-in
-- (manual.keys: the tasks of the plan's stop at that spot when you picked; with a quest named, that quest's). Once
-- none of them is left in the plan (the quest is in your log, the objective done, the quest handed in) the pick is
-- over and the plan leads again. What else is at that spot, or turns up there afterwards, was never the pick: a
-- click on "Pick up Bone Sweet Bone" had the step say "Hand in Bone Sweet Bone" the moment it was picked up (its
-- hand-in is at the same NPC), and a pick of some stags stayed on a stop near them once they were dead.
local MANUAL_HOLD, MANUAL_IDLE, MANUAL_THERE = 180, 60, 100
local GRAB_YD = 60   -- yards: a pickup or hand-in this close is done before going on (see below)
local manual
-- task (optional): { id, act } of the quest you clicked at that stop, which then heads it (a stop of several quests
-- shows the first; clicking another one of them on the tracker makes it the one the step is about)
function RG.PickManually(wp, task)
  manual = wp and { wp = wp, t = GetTime and GetTime() or 0, task = task } or nil
  -- (and the plan doesn't hold on to the stop you were heading to: a new pick, or back to what the plan says)
  cache.obj = nil; cache.dirty = true
end
-- A quest of your log the plan leaves out (Also in your log: for a later level, not worth it, a rare drop, in another
-- zone), clicked to do now: planned whatever the guide's rules say until it's handed in or abandoned (or skipped:
-- PlanView.lua's drop), and the current step. A click on Humbert's Sword, "at 33", opened Journey > Quests and left
-- a bare "Head to Daggerspine Point" card (the user's screenshot and pick, 2026-12-22).
function RG.ChooseQuest(id, wp)
  if not (id and RG.db) then return end
  RG.db.chosenQuests = RG.db.chosenQuests or {}
  RG.db.chosenQuests[id] = true
  if RG.db.caughtUp then RG.db.caughtUp[id] = nil end
  if RG.Touch then RG.Touch() end
  cache.dirty = true
  -- (its first step in the plan: what you clicked is the card)
  local plan = RG.GuidePlan and RG.GuidePlan()
  local best, bestIt
  for _, st in ipairs(plan and plan.stops or {}) do
    for _, it in ipairs(st.items) do
      if it.id == id and not it.deps and (not bestIt or (it.act == "doing" and bestIt.act ~= "doing")) then best, bestIt = st, it end
    end
    if bestIt and bestIt.act == "doing" then break end
  end
  if best and best.wp then RG.Follow(best.wp, { id = id, act = bestIt.act })
  elseif wp then RG.Follow(wp, { id = id })
  elseif RG.RefreshTracker then RG.RefreshTracker() end
end
function RG.QuestChosen(id) return (id and RG.db and RG.db.chosenQuests and RG.db.chosenQuests[id]) and true or false end
function RG.UnchooseQuest(id)
  if not (id and RG.db and RG.db.chosenQuests) then return end
  RG.db.chosenQuests[id] = nil
  if next(RG.db.chosenQuests) == nil then RG.db.chosenQuests = nil end
  if RG.Touch then RG.Touch() end
  cache.dirty = true
end
local function sameSpot(a, b) return a and b and a[1] == b[1] and math.abs((a[2] or 0) - (b[2] or 0)) < 0.15 and math.abs((a[3] or 0) - (b[3] or 0)) < 0.15 end
-- the plan's stop you picked (its index), or nil and how far away it is (nil when there's no pick, or it has run out);
-- false for a place that isn't a stop of the plan
local function manualStop(stops, c, px, py)
  local m = manual
  if not m then return nil end
  local now = GetTime and GetTime() or 0
  local c2, mx, my = RG.ToWorld(m.wp[1], m.wp[2], m.wp[3])
  local d = (c2 and c and c2 == c and px) and dist(px, py, mx, my) or nil
  if d then
    if not m.best or d < m.best - 25 then m.best, m.bestT = d, now end
    if d <= MANUAL_THERE then m.bestT = now end
  elseif c2 and c and c2 ~= c then
    m.bestT = now   -- (on another continent: held until you get to that continent, where how close you get counts)
  end
  if now - m.t > MANUAL_HOLD and now - (m.bestT or m.t) > MANUAL_IDLE then manual = nil; cache.obj = nil return nil end
  if not m.keys then
    -- what you picked: what the plan's first stop at that spot has (a stop there, or one with a task that has a spot
    -- there), else the stop nearest it; a quest you clicked by name, only that quest's. (The first: a later stop at
    -- the same NPC is something else, the hand-in of the quest this one gives.)
    local keys, any = {}, false
    local function take(st)
      for _, it in ipairs(st.items) do
        if not m.task or (it.id == m.task.id and (not m.task.act or it.act == m.task.act)) then keys[taskKey(it)] = true; any = true end
      end
    end
    local nearS, nearD
    for _, st in ipairs(stops) do
      local here = sameSpot(st.wp, m.wp)
      for _, it in ipairs(not here and st.items or {}) do
        for _, p in ipairs(it.pts or {}) do if sameSpot(p.wp, m.wp) then here = true break end end
        if here then break end
      end
      if here then
        take(st)
        if any then break end
      elseif mx and c2 == c and st.x then
        local sd = dist(st.x, st.y, mx, my)
        if sd <= 120 and (not nearD or sd < nearD) then nearS, nearD = st, sd end
      end
    end
    if not any and nearS then take(nearS) end
    -- (a quest clicked by name with nothing of it near that spot: wherever the plan has it)
    if not any and m.task then for _, st in ipairs(stops) do take(st) end end
    if any then m.keys = keys end
  end
  if m.keys then
    -- the stop that has it now, the nearest when several do (an objective's spot moves as the plan does)
    local best, bestD
    for i, st in ipairs(stops) do
      for _, it in ipairs(st.items) do
        if m.keys[taskKey(it)] then
          local sd = st.pd or 1e9
          if not bestD or sd < bestD then best, bestD = i, sd end
          break
        end
      end
    end
    if best then return best, d end
    -- it's done (picked up, finished, handed in), or gone from the plan: the pick is over
    manual = nil; cache.obj = nil
    return nil
  end
  -- a place, not a stop of the plan (a step's town, a flight master): until you get there
  if d and d <= 25 then manual = nil; cache.obj = nil return nil end
  return false, d
end
-- What you're working on: the quest whose objective count went up last (a kill, an item looted, a thing used). The
-- plan's order alone can't tell, and it kept the arrow on the objective before while you were already on the next one.
-- It's the current step while you keep at it: let go after 2 minutes without progress, once you're 250 yards from
-- where it last counted, or when that objective is done. (A pickup or hand-in right beside you still comes first.)
local WORK_IDLE, WORK_YD = 120, 250
local working
local progSeen = {}   -- [questID] = { [objective's words] = count done }, as last seen
local tradeHad = {}   -- [questID] = whether the item somebody trades you for (RG.TRADES) was in your bags, as last seen
local madeInLog = false   -- (a quest in your log asks for an item made from another: bag changes are watched too)
local function scanProgress()
  if not (RG.db and RG.LogQuestInfos and C_QuestLog and C_QuestLog.GetQuestObjectives) then return false end
  local live, up = {}, nil
  local key = RG.ObjKey or function(t) return t end
  local madeNow, madeMoved = false, false
  for _, info in ipairs(RG.LogQuestInfos()) do
    local qid = info.questID
    local tr = qid and RG.TRADES[qid]
    if tr then
      madeNow = true
      local has = RG.ItemCount(tr.item) > 0
      if tradeHad[qid] ~= nil and tradeHad[qid] ~= has then madeMoved = true; cache.dirty = true end
      tradeHad[qid] = has
    end
    if qid then
      live[qid] = true
      local old = progSeen[qid]
      local cur = {}
      local objs = C_QuestLog.GetQuestObjectives(qid) or {}
      -- (by the objective's words, not its place in the list: the game drops a finished line from some quests' lists,
      -- Violence Into Verdure's wrecks, and the lines after it move up)
      for _, o in ipairs(objs) do
        if o.text and o.text ~= "" then
          local k, n = key(o.text), tonumber(o.numFulfilled) or 0
          -- (a quest seen for the first time, at login or just accepted with the items already in your bags, only
          -- sets where it stands: that's not you working on it)
          if old and old[k] and n > old[k] then up = qid end
          cur[k] = n
        end
      end
      -- an item made from another (Coagulated Rot): the game's count only moves once it's made, so a Living Rot looted
      -- is you working on it too
      local qd = RG.QDATA and RG.QDATA[qid]
      -- (and an item to loot before an object is used, Samuel's Remains: its looting moves the step on)
      for k, d in ipairs(qd and qd.o or {}) do
        if d[8] or d[10] or d.first then
          madeNow = true
          local made = RG.MadeObjective(d, RG.MatchObjective(objs, qd.o, k))
          -- (which item it's on as well as how many: the Samophlange Manual's cover got, 0 of its pages is the next step)
          local on = "\1on" .. k
          cur[on] = made and (made.fetch and made.fetch[1] or made.label) or false
          if d.first and old and old[on] ~= nil and old[on] ~= cur[on] then
            madeMoved = true
            if cur[on] then up = qid end
          end
          if made and made.have then
            local mk = "\1made" .. k
            if old and old[mk] and made.have > old[mk] then up = qid end
            if not (old and old[mk] == made.have) then madeMoved = true end
            cur[mk] = made.have
          elseif old and old["\1made" .. k] then madeMoved = true end
        end
      end
      -- a line that was there and isn't any more, with the quest still in your log: done (and dropped from the list)
      if old then for k in pairs(old) do if cur[k] == nil then up = qid end end end
      progSeen[qid] = cur
    end
  end
  for qid in pairs(progSeen) do if not live[qid] then progSeen[qid] = nil end end
  if working and not live[working.id] then working = nil end
  madeInLog = madeNow
  -- (what's in your bags changed what the step says, "Collect 7 Living Rot 4/7": the spots and the plan are made again)
  if madeMoved and RG.ForgetQuestSpots then RG.ForgetQuestSpots() end
  if up then
    local c, x, y = RG.PlayerWorld()
    working = { id = up, t = GetTime and GetTime() or 0, c = c, x = x, y = y }
    cache.dirty = true
    return true
  end
  if madeMoved then cache.dirty = true; return true end
  return false
end
-- the plan's stop for the quest you're working on (the nearest one, with its task moved to the front), or nil
local function workingStop(stops, c, px, py)
  local w = working
  if not w then return nil end
  local now = GetTime and GetTime() or 0
  if now - w.t > WORK_IDLE then working = nil return nil end
  if w.c and c and (w.c ~= c or (px and w.x and dist(px, py, w.x, w.y) > WORK_YD)) then working = nil return nil end
  local best, bestJ, bestD
  for i, s in ipairs(stops) do
    for j, it in ipairs(s.items) do
      if it.id == w.id and it.act == "doing" and not it._sk then
        if not bestD or (s.pd or 1e9) < bestD then best, bestJ, bestD = i, j, s.pd or 1e9 end
        break
      end
    end
  end
  -- (nothing left to do for it here: the objective is done, or the quest is ready to hand in)
  if not best then working = nil return nil end
  if bestJ > 1 then local items = stops[best].items; table.insert(items, 1, table.remove(items, bestJ)) end
  return best
end
function RG.WorkingOn() return working and working.id or nil end
do
  local f = CreateFrame("Frame")
  -- (bags too, only while a quest in your log asks for an item made from another: a Living Rot looted)
  for _, e in ipairs({ "QUEST_LOG_UPDATE", "UNIT_QUEST_LOG_CHANGED", "PLAYER_LOGIN", "BAG_UPDATE_DELAYED", "PLAYER_REGEN_ENABLED" }) do pcall(f.RegisterEvent, f, e) end
  local queued
  local afterFight = false   -- (something moved during a fight: the arrow follows once it's over)
  local run = RG.PerfWrap("guide.working", function()
    queued = false
    if RG.CardsOnly and RG.CardsOnly() then return end
    local ok, moved = pcall(scanProgress)
    -- (out of combat the arrow turns at once; in combat, the moment the fight is over: the last kill of a quest is
    -- counted while you're still in the fight, and the arrow stayed on its mobs until the next heartbeat)
    if ok and moved and RG.SyncObjective then
      if inCombat() then afterFight = true
      else
        RG.SyncObjective(RG.Objective(true))
        if RG.QueueTracker then RG.QueueTracker() end
      end
    end
  end)
  f:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_REGEN_ENABLED" then
      if afterFight and C_Timer and C_Timer.After then
        afterFight = false
        C_Timer.After(0, RG.PerfWrap("guide.afterFight", function()
          if (RG.CardsOnly and RG.CardsOnly()) or inCombat() or not RG.db then return end
          RG.SyncObjective(RG.Objective(true))
          if RG.QueueTracker then RG.QueueTracker() end
        end))
      end
      return
    end
    if event == "UNIT_QUEST_LOG_CHANGED" and unit ~= "player" then return end
    if event == "BAG_UPDATE_DELAYED" and not madeInLog then return end
    if queued or not (C_Timer and C_Timer.After) then return end
    queued = true
    C_Timer.After(0.3, run)
  end)
end
local function goals() RG.db.goals = RG.db.goals or {}; return RG.db.goals end

-- What a route entry's quests ask you to bring from the auction house and you don't have yet (Frost Oil for Coolant
-- Heads Prevail, a Lesser Nether Essence for Salve via Disenchanting, if you're an enchanter):
-- { { item, need, name, quests = { quest names } }, ... }. Quests you can't take are left out; one you take by handing
-- the items in counts.
function RG.BringList(r)
  local list = {}
  local count = (C_Item and C_Item.GetItemCount) or GetItemCount
  if not (r and count and RG.STEP_QUESTS and RG.QDATA) then return list end
  local key = r.zone .. "|" .. r.from
  local isDone = RG.QuestDone or function() return false end
  local byItem, order = {}, {}
  for i, ids in pairs(RG.STEP_QUESTS[key] or {}) do
    if not RG.StepIsDone(r, i) then
      for _, id in ipairs(ids) do
        local d = RG.QDATA[id]
        if d and d.br and not isDone(id) and (not RG.QuestForMe or RG.QuestForMe(d)) and not (RG.HideProfQuest and RG.HideProfQuest(id))
          and not (RG.QuestIsGrey and RG.QuestIsGrey(d.l)) then
          -- (in your log, or one you can take now: not one that waits on a chain or a reputation you may never get to)
          local ok = C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id)
          if not ok then
            local why = RG.QuestHeld(id, d)
            ok = not why or (d.bi and tostring(why):find("^bring ")) and true or false
          end
          if ok then
            for _, b in ipairs(d.br) do
              if b[3] == "a" then
                local e = byItem[b[1]]
                if not e then e = { item = b[1], want = 0, quests = {} }; byItem[b[1]] = e; order[#order + 1] = e end
                e.want = e.want + (b[2] or 1)
                e.quests[#e.quests + 1] = d.n
              end
            end
          end
        end
      end
    end
  end
  for _, e in ipairs(order) do
    e.need = e.want - (count(e.item) or 0)
    if e.need > 0 then e.name = RG.ItemName(e.item); list[#list + 1] = e end
  end
  return list
end

-- The ordered guide's shopping stop: when it moves on to a zone you haven't been to yet and that zone's quests need
-- auction house goods you don't have, the nearest auction house first. Done once you have them, skip it, or get there.
local function shoppingStop()
  if not (RG.RouteMode and RG.RouteMode() == "guide" and opt("routeGuide") and RG.db) then return nil end
  -- (not while the tracker follows a dungeon's or a raid's quests: the route's next zone isn't where you're going)
  local view = RG.TrackerView and RG.TrackerView()
  if view == "dungeon" or view == "raid" or view == "misc" then return nil end
  local r = RG.CurrentRouteEntry and RG.CurrentRouteEntry()
  if not r then return nil end
  local key = r.zone .. "|" .. r.from
  RG.db.shopDone = RG.db.shopDone or {}
  if RG.db.shopDone[key] then return nil end
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  if map and RG.MapZone and RG.ZoneIs(RG.MapZone(map), r.zone) then RG.db.shopDone[key] = true; return nil end
  local list = RG.BringList(r)
  if #list == 0 then return nil end
  local fac = ((UnitFactionGroup and UnitFactionGroup("player")) or ""):sub(1, 1)
  local c, px, py = RG.PlayerWorld()
  local best, bestD
  for _, a in ipairs(RG.AUCTIONEERS or {}) do
    if fac ~= "" and tostring(a[5]):find(fac, 1, true) then
      local c2, x, y = RG.ToWorld(a[1], a[2], a[3])
      local d = (c and c2 == c) and dist(px, py, x, y) or nil
      if d and (not bestD or d < bestD) then best, bestD = a, d end
    end
  end
  return { key = key, zone = r.zone, list = list, wp = best and { best[1], best[2], best[3], best[4] } or nil, dist = bestD }
end

-- A quest with a clock running (Need for a Cure's 45 minutes) can't wait its turn: its stops, and those of the quest
-- that gets its item (Finding the Antidote), go to the front of the plan.
function RG.QuestClockRunning(id)
  if not (C_QuestLog and C_QuestLog.GetTimeAllowed) then return false end
  local ok, total, elapsed = pcall(C_QuestLog.GetTimeAllowed, id)
  return ok and type(total) == "number" and type(elapsed) == "number" and not (RG.IsSecret and (RG.IsSecret(total) or RG.IsSecret(elapsed)))
    and total > 0 and elapsed < total
end
local function timedFirst(stops)
  if not RG.LogQuestInfos then return end
  local log, urgent = RG.LogQuestInfos(), nil
  for _, q in ipairs(log) do
    if RG.QuestClockRunning(q.questID) then
      urgent = urgent or {}
      urgent[q.questID] = true
      for _, o in ipairs(log) do if RG.QuestFeeds and RG.QuestFeeds(o.questID, q.questID) then urgent[o.questID] = true end end
    end
  end
  if not urgent then return end
  local first, rest = {}, {}
  for _, st in ipairs(stops) do
    local hit
    for _, it in ipairs(st.items or {}) do if it.id and urgent[it.id] then hit = true end end
    st.urgent = hit and not st._sk or nil
    if st.urgent then first[#first + 1] = st else rest[#rest + 1] = st end
  end
  for i, st in ipairs(first) do stops[i] = st end
  for i, st in ipairs(rest) do stops[#first + i] = st end
end
local function buildObjective()
  local obj = { }
  local plan = { stops = {}, total = 0, elsewhere = 0 }
  -- your own goals come first
  local g = RG.db and RG.db.goals and RG.db.goals[1]
  -- planner
  local tasks, elsewhere, c, px, py, off, trips, planZone, errands = buildTasks()
  -- (the ordered guide: its plan of the whole zone has nothing to do now, so the step it's on, planned alone)
  if tasks and #tasks == 0 and not (off and #off > 0) and not (errands and #errands > 0) and RG.RouteMode and RG.RouteMode() == "guide" and RG.GuideWide()
    and not (RG.ListZone and RG.ListZone()) then
    tasks, elsewhere, c, px, py, off, trips, planZone, errands = buildTasks(true)
  end
  if tasks then
    plan.stops, plan.total = planFromTasks(tasks, px, py)
    plan.elsewhere = elsewhere or 0
    plan.eta = plan.total / RUN
    -- (the Dungeons view: another continent's steps come before what's done at the dungeon's door, and the door's own
    -- there, with the hand-ins that wait on it, last)
    local doorOff, doorAt
    if not trips then
      local ids = {}
      for _, t in ipairs(tasks) do if t.door then ids[t.id] = true end end
      for _, t in ipairs(off or {}) do if t.door then ids[t.id] = true end end
      if next(ids) then
        local rest = {}
        doorOff = {}
        for _, t in ipairs(off or {}) do
          if ids[t.id] then doorOff[#doorOff + 1] = t else rest[#rest + 1] = t end
        end
        off = rest
        for i, st in ipairs(plan.stops) do if st.items[1].door then doorAt = i break end end
      end
    end
    for _, st in ipairs(trips and tripStops(off, c, px, py) or offStops(off)) do
      if doorAt then
        table.insert(plan.stops, doorAt, st); doorAt = doorAt + 1
      else plan.stops[#plan.stops + 1] = st end
    end
    for _, st in ipairs(offStops(doorOff)) do plan.stops[#plan.stops + 1] = st end
    -- zone quests, away on a trip: what the trips have in the zone you're in comes first, before going back (Praise, picked
    -- up in Thousand Needles, then Lifted by Legacy at the same carving, not a flight to Mount Hyjal and back)
    local here = trips and RG.ZoneName and RG.ZoneName()
    if here and planZone and not RG.ZoneIs(here, planZone) and RG.MapZone then
      -- (and when all the zone has waiting is hand-ins, the other trips too, so you go back once: Thousand Needles, then
      -- Undercity and Redridge, then Mount Hyjal for Praise and Grain of Memory together. Something to do there, such as
      -- Crate Expectations' shipment that expires, takes you back first.)
      local zoneWork = false
      for _, st in ipairs(plan.stops) do
        -- (what a hand-in there opens, waiting on it, isn't: Ends Meet, after Praise)
        if not st.off then for _, it in ipairs(st.items) do if it.act ~= "turnin" and not it.deps then zoneWork = true end end end
      end
      local first, rest, other = {}, {}, {}
      for _, st in ipairs(plan.stops) do
        if st.off and not st._sk and st.wp and RG.MapZone(st.wp[1]) == here then first[#first + 1] = st
        elseif st.off and not st._sk and not zoneWork then other[#other + 1] = st
        else rest[#rest + 1] = st end
      end
      for _, st in ipairs(other) do first[#first + 1] = st end
      if #first > 0 then
        for _, st in ipairs(rest) do first[#first + 1] = st end
        plan.stops = first
      end
    end
  end
  -- zone quests: everything left in the zone skipped, or waiting on what is: the trips out of it come first (Warsong
  -- Supplies' axes in Booty Bay: the skipped steps came back on the card, and Skip did nothing)
  if tasks and trips and RG.RouteMode and RG.RouteMode() == "zone" then
    local skipped, open = false, false
    for _, st in ipairs(plan.stops) do
      if not st.off then
        for _, it in ipairs(st.items) do
          if it._sk then skipped = true elseif not it.deps then open = true end
        end
      end
    end
    if skipped and not open then
      local first, rest = {}, {}
      for _, st in ipairs(plan.stops) do
        if st.off and not st._sk then first[#first + 1] = st else rest[#rest + 1] = st end
      end
      for _, st in ipairs(rest) do first[#first + 1] = st end
      plan.stops = first
    end
  end
  -- (RG.TRY.errand) what your log has in a capital you're in or passing on the way to the guide's zone: before the rest
  -- of the plan, the nearest first, what's at one spot as one stop (one the plan already has stays where it is)
  if errands and #errands > 0 then
    local now = GetTime and GetTime() or 0
    local have = {}
    for _, s in ipairs(plan.stops) do for _, it in ipairs(s.items) do have[taskKey(it)] = true end end
    local front = {}
    for _, t in ipairs(errands) do
      local k = taskKey(t)
      if not have[k] and (skipUntil[k] or 0) <= now and (skipQuest[t.title] or 0) <= now then
        have[k] = true
        local at
        for _, s in ipairs(front) do
          if s.wp[1] == t.wp[1] and math.abs(s.wp[2] - t.wp[2]) < 1 and math.abs(s.wp[3] - t.wp[3]) < 1 then at = s break end
        end
        if at then at.items[#at.items + 1] = t
        else
          local s = { items = { t }, wp = t.wp, act = t.act, key = k, off = true, errand = true }
          local c2, x2, y2 = RG.ToWorld(t.wp[1], t.wp[2], t.wp[3])
          if c2 and c and c2 == c and px then s.x, s.y, s.pd = x2, y2, dist(px, py, x2, y2) end
          front[#front + 1] = s
        end
        t.pts = t.pts or {}
      end
    end
    for i, s in ipairs(front) do s._n = i end
    table.sort(front, function(a, b)
      if (a.pd or math.huge) ~= (b.pd or math.huge) then return (a.pd or math.huge) < (b.pd or math.huge) end
      return a._n < b._n
    end)
    for i = #front, 1, -1 do table.insert(plan.stops, 1, front[i]) end
  end
  -- the Ordered Guide's dungeons (DungeonWeave.lua): a dungeon's quests to hand in after its run, and, for the dungeon to
  -- run now, its quests still to pick up, before the rest of the plan (nearest first; one the plan has already stays
  -- where it is; a skipped one waits its hour like any stop)
  local weaveFirst = 0
  -- (not with RG.TRY.list: a dungeon's quests are picked up and handed in where the list goes)
  local wx = not (RG.ListZone and RG.ListZone()) and RG.WeaveStops and RG.WeaveStops()
  if wx and #wx > 0 then
    local now = GetTime and GetTime() or 0
    local have = {}
    for _, s in ipairs(plan.stops) do for _, it in ipairs(s.items) do have[taskKey(it)] = true end end
    local front = {}
    for _, t in ipairs(wx) do
      local k = taskKey(t)
      if not have[k] and (skipUntil[k] or 0) <= now then
        have[k] = true
        local s = { items = { t }, wp = t.wp, act = t.act, key = k, off = true }
        local c2, x2, y2 = RG.ToWorld(t.wp[1], t.wp[2], t.wp[3])
        if c2 and c and c2 == c and px then
          s.x, s.y, s.pd = x2, y2, dist(px, py, x2, y2)
          t.pts = { { x = x2, y = y2, wp = t.wp } }
        end
        front[#front + 1] = s
      end
    end
    table.sort(front, function(a, b) return (a.pd or math.huge) < (b.pd or math.huge) end)
    for i = #front, 1, -1 do table.insert(plan.stops, 1, front[i]) end
    weaveFirst = #front
  end
  -- the dungeon to run now, once nothing of it is left to hand in first: the "Run" step below, and the first row of
  -- the tracker's steps
  plan.run = (weaveFirst == 0 and RG.WeaveDue and RG.WeaveDue()) or nil
  timedFirst(plan.stops)
  cache.plan = plan
  -- in a dungeon the arrow rests; the quest log carries the objectives
  if IsInInstance and select(2, IsInInstance()) and (select(2, IsInInstance()) == "party" or select(2, IsInInstance()) == "raid") then
    local name = GetInstanceInfo and (GetInstanceInfo()) or "the dungeon"
    local here
    for _, q in ipairs(RG.MyQuests and RG.MyQuests() or {}) do
      if not q.complete and q.zone == name then here = q break end
    end
    here = here or (function() for _, q in ipairs(RG.MyQuests and RG.MyQuests() or {}) do if not q.complete then return q end end end)()
    obj.kind, obj.key = "dungeon", "dungeon:" .. tostring(name)
    obj.text = "In " .. tostring(name) .. (here and (": " .. here.title .. (here.prog and (" " .. here.prog) or "")) or ": follow your group")
    obj.why = "Dungeon quests are tracked from your quest log; the arrow rests inside instances."
    obj.id = here and here.id
    obj.reqs = obj.id and RG.QuestRequirements(obj.id) or {}
    obj.count, obj.index = 0, 0
    return obj, plan
  end
  if g then
    obj.kind, obj.key = "goal", "goal:" .. tostring(g[1]) .. ":" .. tostring(g[2]) .. ":" .. tostring(g[3])
    obj.text, obj.wp = g[4] or "Your goal", g
    local n = #RG.db.goals
    obj.why = "Your own goal" .. (n > 1 and ("  ·  " .. (n - 1) .. " more queued") or "")
    local c2, x2, y2 = RG.ToWorld(g[1], g[2], g[3])
    local cc, ax, ay = RG.PlayerWorld()
    if c2 and cc == c2 then obj.dist = dist(ax, ay, x2, y2) end
    obj.reqs = {}
    obj.count, obj.index = n, 1
    return obj, plan
  end
  -- raid prep (Attunement.lua): the next quest of Onyxia's Lair's attunement
  -- (or the entrance of the raid picked in the tracker's Raids menu, RaidEntrances.lua)
  if RG.TrackerView and RG.TrackerView() == "raid" and RG.RaidPrepObjective then
    if (RG.RaidGoObjective and RG.RaidGoObjective(obj)) or RG.RaidPrepObjective(obj) then
      if obj.wp then
        local c2, x2, y2 = RG.ToWorld(obj.wp[1], obj.wp[2], obj.wp[3])
        local cc, ax, ay = RG.PlayerWorld()
        if c2 and cc == c2 then obj.dist = dist(ax, ay, x2, y2) end
      end
      return obj, plan
    end
  end
  -- the Misc mode (Library.lua): the library books, or a quest line of Journey > Misc
  if RG.TrackerView and RG.TrackerView() == "misc" and RG.MiscObjective then
    RG.MiscObjective(obj)
    if obj.wp then
      local c2, x2, y2 = RG.ToWorld(obj.wp[1], obj.wp[2], obj.wp[3])
      local cc, ax, ay = RG.PlayerWorld()
      if c2 and cc == c2 then obj.dist = dist(ax, ay, x2, y2) end
    end
    return obj, plan
  end
  -- on the way to the next zone: its auction house goods first
  local shop = shoppingStop()
  if shop then
    obj.kind, obj.key, obj.shopKey = "shop", "shop:" .. shop.key, shop.key
    obj.qtitle = "Shopping for " .. shop.zone
    obj.text = "Auction house: buy for " .. shop.zone
    local what, why = {}, {}
    for _, e in ipairs(shop.list) do
      local name = e.name or ("item " .. e.item)
      what[#what + 1] = e.need .. " " .. name
      why[#why + 1] = name .. " for " .. table.concat(e.quests, " and ")
    end
    obj.qline = table.concat(what, ", ")
    obj.why = "Bring these to " .. shop.zone .. ": " .. table.concat(why, "; ") .. ". Buy them on the auction house before you go, or skip."
    obj.wp, obj.dist = shop.wp, shop.dist
    obj.reqs, obj.count, obj.index = {}, 1, 1
    local s1 = plan.stops and plan.stops[1]
    if s1 then obj.nextText, obj.nextWp = stopText(s1, true), s1.wp end
    return obj, plan
  end
  local stops = plan.stops
  -- a stop you picked yourself
  local mi, md = manualStop(stops, c, px, py)
  -- the quest you're working on (its count went up): over the stop you were heading to, and over one you picked
  -- before that progress (your pick comes back once you stop)
  local wi, worked = workingStop(stops, c, px, py), false
  if wi and (mi == nil or (manual and working and working.t > manual.t)) then mi, md, worked = wi, nil, true end
  -- a pickup or hand-in right beside you comes first, whatever you were heading to (your pick or the plan's): it takes
  -- a moment, and walking past Velician with The Dying God on offer to come back later is the trip the guide is for.
  -- Your pick isn't dropped: once it's done, the guide goes back to it.
  local grab
  -- (how far the quest giver is, not the stop: a stop's spot is one of its tasks', and Senior Surveyor Fizzledowser,
  -- with Noxious Lair Investigation on offer as you hand in Gadgetzan Water Survey, is in Sprinkle's stop 68 yards off)
  -- (the nearest of them: Selling Fish from Dockmaster Baren, where you stand, before Gath'Ilzogg's poster 44 yards off)
  local grabD
  -- (and an objective that's one thing to click or one person to talk to: Unending Torment's Othmar's Head, a grey
  -- quest's, 2 yards off in Faranell's Apothecarium, came after a trip to the auction house and back for the Elixir
  -- of Agony storyline, because a grey quest counts for less than one of your level: the user's screenshot, 2026-12-22)
  local function quick(it)
    return it.act == "doing" and (it.okind == "o" or it.okind == "t") and ((it.need or 1) - (it.have or 0)) <= 1
  end
  for i, s in ipairs(stops) do
    if s.pd and s.pd <= GRAB_YD + R_NEAR then
      for _, it in ipairs(s.items) do
        if (it.act == "pickup" or it.act == "turnin" or quick(it)) and not it.deps and not it._sk then
          local d = (not it.pts and s.pd <= GRAB_YD) and s.pd or nil
          for _, p in ipairs(px and it.pts or {}) do
            local pd = dist(px, py, p.x, p.y)
            if pd <= GRAB_YD and (not d or pd < d) then d = pd end
          end
          if d and (not grabD or d < grabD) then grab, grabD = i, d end
        end
      end
    end
  end
  -- The grabbed stop is the first step, in the plan's list too: what can be done there now moves to the top as a stop
  -- of its own, and the rest (a hand-in still waiting on its objectives: Twisted Tools at Toron Rockhoof, while Cult
  -- Closure waits to be picked up beside him) keeps its place after them. (Done again on the same plan, it's a no-op.)
  if grab and grab > 1 then
    local s = stops[grab]
    local now, later = {}, {}
    for _, it in ipairs(s.items) do
      if (it.act ~= "doing" or quick(it)) and not it.deps then now[#now + 1] = it else later[#later + 1] = it end
    end
    -- (the one beside you first)
    if px and #now > 1 then
      local function near(it)
        local bd = math.huge
        for _, p in ipairs(it.pts or {}) do bd = math.min(bd, dist(px, py, p.x, p.y)) end
        return bd
      end
      local nd = {}
      for _, it in ipairs(now) do nd[it] = near(it) end
      table.sort(now, function(a, b) if nd[a] ~= nd[b] then return nd[a] < nd[b] end return ACT_RANK[a.act] < ACT_RANK[b.act] end)
    end
    local top = { items = now, x = s.x, y = s.y, wp = s.wp, dist = s.pd, pd = s.pd, act = now[1].act, key = taskKey(now[1]) }
    if #later > 0 then
      s.items, s.act, s.key = later, later[1].act, taskKey(later[1])
    else table.remove(stops, grab) end
    table.insert(stops, 1, top)
    grab = 1
  end
  if grab then mi = grab end
  if mi == false then
    local m = manual
    obj.kind, obj.key, obj.manual = "pick", "pick:" .. m.wp[1] .. ":" .. m.wp[2] .. ":" .. m.wp[3], true
    obj.text = "Head to " .. tostring(m.wp[4] or "your pick")
    obj.wp, obj.dist, obj.reqs = m.wp, md, {}
    obj.why = "You picked it. The plan picks up again once you're there, or after a while if you go elsewhere"
    -- (a quest you picked that the plan has no stop for: its name on the card, not the zone's twice)
    if m.task and m.task.id then
      for _, q in ipairs(RG.MyQuests and RG.MyQuests() or {}) do
        if q.id == m.task.id then obj.qtitle, obj.id = q.title, q.id; break end
      end
    end
    obj.count, obj.index = #stops, 0
    if stops[1] then obj.nextText, obj.nextWp = stopText(stops[1], true), stops[1].wp end
    return obj, plan
  end
  -- a dungeon you're the level for, with nothing of it left to fetch first: the "Run" step (Skip: not now). It's the
  -- first step, a row of its own at the top of the tracker's steps (plan.run), not the card for good: a step you
  -- click, the quest you're working on and a pickup beside you come first, and once that's done it's back. (It came
  -- before all of them, so a click on Place Western vial in Hillsbrad left Run Razorfen Kraul on the card: the
  -- user's screenshot, 2026-12-22.)
  if not mi and plan.run and RG.WeaveRun(obj) then
    if obj.wp then
      local c2, x2, y2 = RG.ToWorld(obj.wp[1], obj.wp[2], obj.wp[3])
      if c2 and c and c2 == c and px then obj.dist = dist(px, py, x2, y2) end
    end
    local s1 = stops[1]
    if s1 then obj.nextText, obj.nextWp = stopText(s1, true), s1.wp end
    obj.count, obj.index = #stops + 1, 1
    return obj, plan
  end
  if #stops > 0 then
    local pick = 1
    -- keep the stop you were already heading to unless another is clearly closer (one you can do now: not a hand-in
    -- still waiting on its objectives)
    if cache.obj and cache.obj.stopKey and not (stops[1] and stops[1].urgent) then
      for i, s in ipairs(stops) do
        for _, it in ipairs(s.items) do
          if taskKey(it) == cache.obj.stopKey and not it.deps then
            local first = stops[1]
            -- (nor one at the dungeon's door once there's something else to do)
            local early = it.door and not first.items[1].door
            if i ~= 1 and not early and first.pd and s.pd and not (first.pd < s.pd * 0.5 and s.pd - first.pd > 150) then pick = i end
            break
          end
        end
        if pick ~= 1 then break end
      end
    end
    if mi then pick = mi end
    local grabbed = grab ~= nil
    local s = stops[pick]
    -- what you clicked at this stop heads it
    local mk = mi and not grabbed and not worked and manual and manual.keys
    if mk then
      for j, x in ipairs(s.items) do
        if mk[taskKey(x)] then
          if j > 1 then table.insert(s.items, 1, table.remove(s.items, j)) end
          break
        end
      end
    end
    local it = s.items[1]
    obj.kind, obj.act = (it.act == "doing" and "doing" or it.act), it.act
    obj.key = "q:" .. s.key
    obj.stopKey = taskKey(it)
    obj.text, obj.wp, obj.dist, obj.stop = stopText(s), s.wp, s.pd, s
    -- (the arrow at what heads the card: a stop takes in everything within R_NEAR yards, and its spot is one task's.
    -- Pick up Divine Retribution from Kalaran Windblade, not What the Flux's plans 58 yards from him)
    if it.pts and s.x and not (it.pts[1] and it.pts[1].wp == s.wp) then
      local best, bd
      for _, p in ipairs(it.pts) do
        local d = dist(s.x, s.y, p.x, p.y)
        if not bd or d < bd then best, bd = p, d end
      end
      if best and bd > 10 and best.wp then
        obj.wp = best.wp
        obj.dist = px and dist(px, py, best.x, best.y) or obj.dist
      end
    end
    obj.why = stopWhy(s)
    -- (RG.TRY.errand: a stop in a capital you're in or passing)
    if s.errand then obj.why = "On your way  ·  " .. obj.why end
    if grabbed then obj.why = "Right here: on your way  ·  " .. obj.why
    elseif worked then obj.working = true; obj.why = "You're working on it  ·  " .. obj.why
    elseif mi then obj.manual = true; obj.why = "You picked it  ·  " .. obj.why end
    -- the tracker's top line: the quest, and the one thing to do for it ("Kill 15 Hillsbrad Farmers  9/15")
    obj.qtitle = it.title
    if it.act == "turnin" then obj.qline = "Hand in" .. ((it.label and it.label ~= "") and (" to " .. it.label) or "")
    elseif it.act == "pickup" then
      obj.qline = RG.PickupLine(it.id, it.label, it.title) or ("Pick up" .. ((it.label and it.label ~= "") and (" from " .. it.label) or ""))
    else
      local text, prog = RG.ObjectiveLine(it.okind, it.label or it.title, it.have, it.need, nil,
        it.okind == "k" and RG.ObjectiveRow(it.id, it.label, "k") or nil)
      obj.qline = text .. (prog and ("  " .. prog) or "")
    end
    obj.id = it.id
    obj.level, obj.group = it.level, it.group
    obj.reqs = it.id and RG.QuestRequirements(it.id) or {}
    obj.tag, obj.tagColor, obj.tagNote, obj.rank = RG.QuestWorth(it.level, it.group, it.id)
    obj.count, obj.index = #stops, pick
    if stops[pick + 1] then obj.nextText, obj.nextWp = stopText(stops[pick + 1], true), stops[pick + 1].wp
    elseif pick > 1 then obj.nextText, obj.nextWp = stopText(stops[1], true), stops[1].wp end
    return obj, plan
  end
  -- preobtaining a dungeon's quests, nothing to go and do right now: how it stands
  if RG.TrackerView and RG.TrackerView() == "dungeon" and RG.PrepPlan then
    local pl = RG.PrepPlan()
    obj.kind, obj.key = "prep", "prep:" .. tostring(pl.name)
    obj.text = RG.PrepSummary(pl)
    -- (ready: the card's green READY says it, with no sentence under it: the user, 2026-12-30)
    obj.dungeon, obj.ready = pl.name, pl.ready or nil
    obj.why = not pl.ready and RG.PrepWaitText(pl) or nil
    -- ready (or nothing to collect): the arrow and the card lead to the dungeon's entrance, as the Dungeons page's
    -- "Guide me to the entrance" does (it said ready and pointed nowhere: the user, 2026-12-21)
    local ent = RG.WAYPOINTS and RG.WAYPOINTS.dungeons and pl.name and RG.WAYPOINTS.dungeons[pl.name]
    if ent and (pl.ready or pl.total == 0 or (pl.can or 0) == 0) and not (IsInInstance and IsInInstance()) then
      local keyNote
      for _, k in ipairs(pl.keys or {}) do
        if k.key and k.key.need == "enter" then keyNote = "You don't have the key yet." end
      end
      obj.text = "Go to " .. pl.name
      obj.why = keyNote
      obj.wp = ent
      local c2, x2, y2
      if RG.WpWorld then c2, x2, y2 = RG.WpWorld(ent) elseif RG.ToWorld then c2, x2, y2 = RG.ToWorld(ent[1], ent[2], ent[3]) end
      if c2 and c and c2 == c and px and x2 then obj.dist = dist(px, py, x2, y2) end
    end
    obj.reqs, obj.count, obj.index = {}, 0, 0
    return obj, plan
  end
  -- nothing in the log to plan: the route's hub for this step
  local r = opt("routeGuide") and RG.CurrentRouteEntry and RG.CurrentRouteEntry()
  if r and RG.STEPS then
    local steps = RG.STEPS[r.zone .. "|" .. r.from] or {}
    local nx = RG.NextStep and RG.NextStep(r)
    for i = 1, #steps do
      if i == (nx or i) and not RG.StepIsDone(r, i) then
        local wp = RG.StepWaypoint and RG.StepWaypoint(r, i)
        -- every quest left on the step is already in your log, and none has a place we know (an event or an escort the
        -- quest data has no spot for): not "its quests start here", but the quest itself, the game's own words for it
        -- and the game's map area for it when it shows one
        local lines = RG.StepQuestLines and RG.StepQuestLines(r, i) or {}
        local doing, pickups = nil, 0
        for _, l in ipairs(lines) do
          if l.act == "pickup" then pickups = pickups + 1
          elseif l.act == "doing" and not doing then doing = l end
        end
        if doing and pickups == 0 then
          obj.kind, obj.key, obj.act = "route", "route:" .. r.zone .. "|" .. r.from .. "#" .. i, "doing"
          obj.text, obj.qtitle, obj.id = doing.name, doing.name, doing.id
          for _, ol in ipairs(RG.QuestObjectiveLines and RG.QuestObjectiveLines(doing.id) or {}) do
            if not ol.done then obj.qline = ol.text .. (ol.prog and ("  " .. ol.prog) or "") break end
          end
          local m, x, y = nil, nil, nil
          if RG.GamePOI then m, x, y = RG.GamePOI(doing.id) end
          obj.wp = m and { m, x, y, doing.name } or nil
          obj.clearArrow = not obj.wp
          obj.why = (RG.QuestObjectivesText and RG.QuestObjectivesText(doing.id))
            or (doing.name .. " is in your quest log. There's no known spot for it, so the quest log says what to do.")
          obj.reqs, obj.level = RG.QuestRequirements and RG.QuestRequirements(doing.id) or {}, doing.level
          obj.tag, obj.tagColor, obj.tagNote, obj.rank = RG.QuestWorth(doing.level, nil, doing.id)
          obj.count, obj.index = 1, 1
          if obj.wp then
            local c2, x2, y2 = RG.ToWorld(obj.wp[1], obj.wp[2], obj.wp[3])
            local cc, ax, ay = RG.PlayerWorld()
            if c2 and cc == c2 then obj.dist = dist(ax, ay, x2, y2) end
          end
          return obj, plan
        end
        -- (zone quests: a step out of the zone whose quests the plan left out, as they're done wholly elsewhere — Notarized
        -- Claim in Undercity, on Mount Hyjal's route — isn't a place to send you: the zone is done)
        if wp and RG.RouteMode and RG.RouteMode() == "zone" and RG.MapZone and RG.FollowZone and not RG.ZoneIs(RG.MapZone(wp[1]), RG.FollowZone()) then wp = nil end
        -- (nor, in zone quests, one whose every quest waits on something first: a level, or a quest out of the zone —
        -- The Lost Fragments at Theldurin the Lost, after Arathi's Myzrael chain. The tracker still lists the step)
        if wp and RG.RouteMode and RG.RouteMode() == "zone" and #lines > 0 then
          local waiting = true
          for _, l in ipairs(lines) do if l.act ~= "later" then waiting = false break end end
          if waiting then wp = nil end
        end
        if wp then
          local place = steps[i]:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("^At (.-) %(") or wp[4] or r.zone
          obj.kind, obj.key = "route", "route:" .. r.zone .. "|" .. r.from .. "#" .. i
          obj.text = "Head to " .. place:gsub("^the ", "The ", 1)
          obj.wp, obj.reqs = wp, {}
          obj.why = "Next step of your " .. r.zone .. " route; its quests start here."
          obj.count, obj.index = 1, 1
          local c2, x2, y2 = RG.ToWorld(wp[1], wp[2], wp[3])
          local cc, ax, ay = RG.PlayerWorld()
          if c2 and cc == c2 then obj.dist = dist(ax, ay, x2, y2) end
          return obj, plan
        end
        break
      end
    end
  end
  return nil, plan
end

local shared
local function announce(obj)
  if not (opt("shareObjective") and obj and obj.wp and IsInGroup and IsInGroup()) then return end
  local key = obj.key
  if shared == key then return end
  shared = key
  local msg = table.concat({ "O", obj.wp[1], obj.wp[2], obj.wp[3], (obj.text or ""):sub(1, 80) }, "|")
  if C_ChatInfo and C_ChatInfo.SendAddonMessage then
    pcall(C_ChatInfo.SendAddonMessage, "WPOBJ", msg, (IsInRaid and IsInRaid()) and "RAID" or "PARTY")
  end
end

-- Keep the arrow on the objective (or leave a pin you placed yourself alone).
local lastOverride
function RG.SyncObjective(obj)
  obj = obj or cache.obj
  if not obj then return end
  if obj.key ~= lastObjKey then
    lastObjKey = obj.key; objSince = GetTime and GetTime() or 0
    announce(obj)
  end
  -- nowhere known to go (a quest in your log with no spot): the guide's own pin from the step before is taken down, so
  -- the arrow doesn't keep pointing at a town you've been to (a pin you placed yourself stays)
  -- (not while the tracker follows your professions or your gear: the pin is theirs, RG.AutoPin)
  local view = RG.TrackerView and RG.TrackerView()
  local ownView = view == "prof" or view == "gear"
  if obj.clearArrow and not obj.wp and not ownView and RG.PinIsOurs and RG.PinIsOurs() and RG.ClearWaypoint then RG.ClearWaypoint() end
  if not obj.wp or (IsInInstance and IsInInstance()) then return end
  if not (opt("arrow") and (opt("autoArrow") or obj.kind == "goal")) then return end
  if obj.kind == "goal" then
    if obj.pinned ~= obj.key and cache.pinnedGoal ~= obj.key then
      cache.pinnedGoal = obj.key
      RG.PinWaypoint(obj.wp, true)
    end
    return
  end
  if not opt("smartPlan") then return end
  if RG.HasPin and RG.HasPin() and RG.PinIsOurs and not RG.PinIsOurs() then
    if lastOverride ~= obj.key then lastOverride = obj.key; RG.Log("override", obj.text) end
  end
  if RG.AutoPin then RG.AutoPin("obj:" .. obj.key .. (obj.kind == "route" and obj.act == "doing" and ":doing" or ""), obj.wp) end
end

-- (RG.TRY.list, Smart.lua RG.ListTick) Does the card have something for the list's zone? A route step doesn't (the plan
-- has nothing there), and nor does a dungeon's Run step on its own: it isn't the zone's, and it comes along to the
-- next zone as its first row. It held the list on Hillsbrad Foothills with the zone done, showing its old route steps,
-- until Razorfen Kraul was run (the user's screenshot, 2026-12-22).
local function listWork(obj, plan)
  if obj == nil or obj.kind == nil or obj.kind == "route" then return obj ~= nil and obj.stop ~= nil end
  if obj.kind == "run" then return plan ~= nil and plan.stops ~= nil and #plan.stops > 0 end
  return true
end

-- The current objective (recomputed at most every couple of seconds, or at once after a change).
-- Standing still (at a vendor, in a fight, away from the keys) it is kept for up to 10 seconds: what it depends on
-- besides where you are comes with an event that marks it dirty, and each rebuild made over 100 KB of garbage.
-- (5 minutes, not 10 seconds: the plan is the biggest thing the add-on builds, a frame of 40 to 80 ms in a busy city, and standing still every
-- change to what it reads comes with an event; Stutter Alert caught the 10 second one as a hitch every 10 seconds in Undercity)
local STILL_YD, STILL_MAX = 3, 300
-- The game sends QUEST_LOG_UPDATE many times a minute with nothing changed (every loot, every kill near a quest mob),
-- and each used to make the whole plan again. Now the log is looked at first (RG.QuestLogSigs, Speed.lua: its quests,
-- which are ready, every objective's count and words): the plan is made again only when that changed. For the first
-- half minute after a loading screen every update counts, as before: the game is still sending what it knows.
local logMaybe, logFine, logEager = true, nil, 0
local logCombatAt
function RG.Objective(force)
  if not (RG.db and UnitLevel) then return nil end
  local now = GetTime and GetTime() or 0
  if logMaybe then
    logMaybe = false
    local ok, _, fine = pcall(RG.QuestLogSigs or error)
    if not ok or fine == nil or fine ~= logFine or now < logEager then cache.dirty = true end
    logFine = ok and fine or nil
  end
  local age = now - cache.t
  local rebuild = force or cache.dirty or age > STILL_MAX
  local pc, px, py
  if not rebuild and age > 2 then
    if RG.PlayerWorld then pc, px, py = RG.PlayerWorld() end
    -- (moving: the plan is made again after 3 yards only once it's 8 seconds old, or after 40 yards once it's 3 seconds old: running
    -- through the open world it was made again every 3 seconds, a frame of 40 to 100 ms each time; Stutter Alert, 2026-12-05)
    -- (no position at all, as inside a dungeon where the game gives none: nothing to say you moved, so it stays; it was
    -- made again at every heartbeat, 3 seconds, each one a frame of about 100 ms and 6 MB of garbage, and the game's own
    -- item loading stalled right after each; Stutter Alert, 2026-12-06)
    if not pc or not px then rebuild = false
    elseif not (cache.px and pc == cache.pc) then rebuild = true
    else
      local far = math.max(math.abs(px - cache.px), math.abs(py - cache.py))
      rebuild = (far >= 40 and age > 3) or (far >= STILL_YD and age > 8)
    end
  end
  -- (in a fight the last plan stands, however old or far you ran: made again it was 10 to 25 ms, found with
  -- tools/harness/checks/combatsim.lua; the fight's end asks for it afresh above. A quest log change, or a call that
  -- forces it, still makes it)
  -- (and for 3 seconds after it: the fight's end already draws the tracker and opens loot)
  if inCombat() then logCombatAt = now end
  if rebuild and not force and not cache.dirty and cache.obj and (logCombatAt and now - logCombatAt < 3 and now >= logCombatAt) then rebuild = false end
  if rebuild then
    if not pc and RG.PlayerWorld then pc, px, py = RG.PlayerWorld() end
    cache.pc, cache.px, cache.py = pc, px, py
    local ok, obj = pcall(buildObjective)
    cache.t, cache.dirty = now, false
    if ok then
      cache.obj = obj
    else cache.obj = nil; RG.lastGuideError = obj end
    -- (RG.TRY.list, Smart.lua: the card has nothing for the list's zone: after a moment the list moves on, and the card
    -- is worked out again. Not in the half minute after a loading screen, while the game is still sending the log.)
    if ok and RG.ListTick and now >= logEager then
      if RG.ListTick(listWork(obj, cache.plan), now) then cache.dirty = true end
    end
  end
  return cache.obj
end
function RG.MarkObjectiveDirty() cache.dirty = true end
-- (RG.TRY.list, Smart.lua RG.ListTick) While the planned order of zones waits for a level: would the card have something
-- for the list's zone now? Worked out beside the card, which stays the ranking's until the answer is yes.
function RG.ListProbe()
  local db = RG.db
  if not (db and db.listHold) then return false end
  local hold, plan, key = db.listHold, cache.plan, db.smartKey
  db.listHold = nil
  local ok, obj = pcall(buildObjective)
  local work = ok and listWork(obj, cache.plan)
  db.listHold, cache.plan, db.smartKey = hold, plan, key
  return work or false
end
-- The arrow's target is a hunting area (a kill, loot or use objective): how close counts as "there", in yards.
function RG.ObjectiveArea(map, x, y)
  local o = cache.obj
  if not (o and o.act == "doing" and o.wp and o.wp[1] == map) then return nil end
  if math.abs((o.wp[2] or 0) - x) > 0.6 or math.abs((o.wp[3] or 0) - y) > 0.6 then return nil end
  local it = o.stop and o.stop.items and o.stop.items[1]
  if it and (it.okind == "o" or it.okind == "e" or it.okind == "t") then return 15 end   -- an object to use, a place to be, someone to talk to: closer
  return 45
end
function RG.GuidePlan() RG.Objective(); return cache.plan end
function RG.GuideReset() cache = { dirty = true, t = -99 }; lastObjKey = nil; skipUntil = {}; skipQuest = {} end

-- Skip the current stop for a while (Next key, right-click in the plan).
function RG.SkipStop(stop)
  if not stop then return end
  local until_ = (GetTime and GetTime() or 0) + 3600   -- an hour: a skipped stop should not come straight back
  local keys = {}
  for _, it in ipairs(stop.items) do skipUntil[taskKey(it)] = until_; keys[#keys + 1] = taskKey(it) end
  -- your pick, when it's this stop: let go of it too, or it brings the stop you skipped straight back ("You picked it")
  if manual then
    local mine = sameSpot(stop.wp, manual.wp)
    for _, it in ipairs(stop.items) do
      if manual.keys and manual.keys[taskKey(it)] then mine = true end
      for _, p in ipairs(it.pts or {}) do if sameSpot(p.wp, manual.wp) then mine = true end end
    end
    if mine then manual = nil end
  end
  RG.lastStopSkip = { keys = keys, text = stopText(stop, true), t = time and time() or 0 }
  RG.Log("skip", stopText(stop, true))
  cache.obj = nil; cache.dirty = true
end
-- Is the stop skipped last still skipped (its hour isn't up)? For the step card's Unskip button.
function RG.StopSkipLive()
  local l = RG.lastStopSkip
  if not l then return false end
  local now = GetTime and GetTime() or 0
  for _, k in ipairs(l.keys) do if (skipUntil[k] or 0) > now then return true end end
  return false
end
-- /wp undo: the stop skipped last comes back. Returns what it was.
function RG.UnskipStop()
  local l = RG.lastStopSkip
  if not l then return nil end
  for _, k in ipairs(l.keys) do skipUntil[k] = nil end
  RG.lastStopSkip = nil
  -- (the skip moved the planned order of zones on, StepView.lua: back to the zone it was on)
  if l.list and RG.ListBack then RG.ListBack(l.list) end
  cache.obj = nil; cache.dirty = true
  if RG.RefreshTracker then RG.RefreshTracker() end
  return l.text
end

-- One key that does the useful thing: point at the objective, or move on to the next one.
function RG.SmartNext()
  local obj = RG.Objective(true)
  if not obj then RG.Print("Nothing planned yet. Accept a quest, or add your own goal with " .. GOLD .. "/wp goto 45 60 Name|r.") return end
  if not obj.wp then RG.Notify(obj.text); return end
  local targeting = RG.ArrowTarget and RG.ArrowTarget(obj.wp)
  if targeting and obj.stop and obj.count and obj.count > 1 then
    RG.SkipStop(obj.stop)
    obj = RG.Objective(true)
    if not obj or not obj.wp then return end
    RG.Follow(obj.wp)
    RG.Notify("Next: " .. obj.text)
  elseif targeting and obj.kind == "goal" then
    RG.Notify("Heading to " .. obj.text)
  else
    RG.Follow(obj.wp)
    RG.Notify((obj.index and obj.count and obj.count > 1) and (obj.text .. "  (" .. obj.index .. " of " .. obj.count .. ")") or obj.text)
  end
  if RG.RefreshTracker then RG.RefreshTracker() end
  if RG.RefreshUI then RG.RefreshUI() end
end

-- ===========================================================================
-- Your own goals (works anywhere, including zones with no quest data)
-- ===========================================================================
function RG.AddGoal(wp)
  local g = goals()
  g[#g + 1] = wp
  while #g > 12 do table.remove(g, 1) end
  cache.dirty = true; cache.pinnedGoal = nil
  RG.SyncObjective(RG.Objective(true))
  if RG.RefreshTracker then RG.RefreshTracker() end
  if RG.RefreshUI then RG.RefreshUI() end
end
function RG.RemoveGoal(i)
  local g = goals()
  table.remove(g, i or 1)
  cache.dirty = true; cache.pinnedGoal = nil
  if #g == 0 and RG.ClearWaypoint then RG.ClearWaypoint() end
  lastObjKey = nil
  RG.SyncObjective(RG.Objective(true))
  if RG.RefreshTracker then RG.RefreshTracker() end
  if RG.RefreshUI then RG.RefreshUI() end
end
local function goalSlash(rest)
  rest = rest or ""
  local low = rest:lower()
  if low == "" or low == "list" then
    local g = goals()
    if #g == 0 then RG.Print("No goals yet. " .. GOLD .. "/wp goto 45.2 60.8 Camp|r adds one in this zone, " .. GOLD .. "/wp goto pin|r turns your map pin into one.") return end
    for i, w in ipairs(g) do RG.Print(i .. ". " .. tostring(w[4]) .. GREY .. string.format("  (%.0f, %.0f)", w[2], w[3]) .. "|r") end
    return
  elseif low == "clear" then
    RG.db.goals = {}; cache.dirty = true; cache.pinnedGoal = nil; lastObjKey = nil
    if RG.ClearWaypoint then RG.ClearWaypoint() end
    RG.Print("Goals cleared."); if RG.RefreshTracker then RG.RefreshTracker() end
    return
  elseif low == "done" or low == "skip" or low == "next" then
    if #goals() > 0 then RG.RemoveGoal(1); RG.Print("Goal done.") else RG.Print("No goals.") end
    return
  elseif low == "pin" then
    local wp = C_Map and C_Map.GetUserWaypoint and C_Map.GetUserWaypoint()
    if not wp then RG.Print("Put a pin on the map first (right-click the map, or " .. GOLD .. "/wp way x y|r).") return end
    RG.AddGoal({ wp.uiMapID, wp.position.x * 100, wp.position.y * 100, "My pin" })
    RG.Print("Goal added from your map pin.")
    return
  end
  local x, y, name = rest:match("^([%d%.]+)[,%s]+([%d%.]+)%s*(.*)$")
  if not (x and y) then RG.Print("Usage: " .. GOLD .. "/wp goto 45.2 60.8 Name|r  ·  " .. GOLD .. "/wp goto pin|r  ·  " .. GOLD .. "/wp goto list|r  ·  " .. GOLD .. "/wp goto done|r  ·  " .. GOLD .. "/wp goto clear|r") return end
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  if not map then RG.Print("Can't tell which zone you're in.") return end
  if name == "" then name = string.format("%s %.0f, %.0f", (C_Map.GetMapInfo and C_Map.GetMapInfo(map) and C_Map.GetMapInfo(map).name) or "Goal", tonumber(x), tonumber(y)) end
  RG.AddGoal({ map, tonumber(x), tonumber(y), name })
  RG.Print("Goal added: " .. GOLD .. name .. "|r. The arrow follows your goals one at a time.")
end

-- reached a goal / log an arrival
function RG.OnArrive(label)
  local o = cache.obj
  RG.Log("arrive", (o and o.text) or label, objSince and math.floor((GetTime() - objSince) + 0.5) or nil)
  if o and o.kind == "goal" then
    local k = o.key
    C_Timer.After(0.5, function()
      if RG.db and RG.db.goals and #RG.db.goals > 0 and cache.obj and cache.obj.key == k then RG.RemoveGoal(1) end
    end)
  end
end

-- ===========================================================================
-- What's worth doing near me
-- ===========================================================================
function RG.WhatsNear(radius)
  radius = radius or 500
  local plan = RG.GuidePlan() or { stops = {} }
  local out, seen = {}, {}
  for _, s in ipairs(plan.stops) do
    for _, it in ipairs(s.items) do
      local k = taskKey(it)
      if not seen[k] then
        seen[k] = true
        local tag, col, note, rank = RG.QuestWorth(it.level, it.group, it.id)
        out[#out + 1] = { text = itemText(it, true), title = it.title, act = it.act, wp = s.wp, dist = s.pd or 0, tag = tag, color = col, note = note, rank = rank or 0, level = it.level, stop = s }
      end
    end
  end
  -- quest givers close by that the route has not asked for yet
  local newQ = RG.NearbyNewQuests and RG.NearbyNewQuests(8) or {}
  for _, q in ipairs(newQ) do
    local k = "new:" .. tostring(q.id or q.name)
    if not seen[k] and q.wp then
      seen[k] = true
      local tag, col, note, rank = RG.QuestWorth(q.lvl, nil, q.id)
      out[#out + 1] = { text = RG.PickupText({ id = q.id, title = q.name, label = q.giver }) or ("Pick up " .. q.name .. (q.giver and (" from " .. q.giver) or "")), title = q.name, act = "pickup", wp = q.wp, dist = q.dist or 0, tag = tag, color = col, note = note, rank = rank or 0, level = q.lvl }
    end
  end
  table.sort(out, function(a, b)
    local aw, bw = (a.rank or 0) > 0, (b.rank or 0) > 0
    local ac = (a.dist or 0) <= radius and aw
    local bc = (b.dist or 0) <= radius and bw
    if ac ~= bc then return ac end
    return (a.dist or 0) < (b.dist or 0)
  end)
  return out
end

-- ===========================================================================
-- Minimal tracker preset
-- ===========================================================================
local MIN_FOLD = { quests = true, new = true, route = true, profs = true, reminders = true, fishing = true, upgrade = true }
function RG.SetMinimal(on)
  if on == nil then on = not RG.db.minimal end
  if on and not RG.db.minimal then
    RG.db.foldBefore = RG.db.trackerFold or {}
    local f = {}
    for k, v in pairs(RG.db.foldBefore) do f[k] = v end
    for k in pairs(MIN_FOLD) do f[k] = true end
    RG.db.trackerFold = f; RG.db.minimal = true
  elseif not on and RG.db.minimal then
    RG.db.trackerFold = RG.db.foldBefore or {}; RG.db.foldBefore = nil; RG.db.minimal = nil
  end
  RG.Print("Minimal tracker " .. (RG.db.minimal and "on: just your current objective. " or "off: all sections back. ") .. GOLD .. "/wp minimal|r switches.")
  if RG.RefreshTracker then RG.RefreshTracker() end
end

-- ===========================================================================
-- Events
-- ===========================================================================
RG.PartyGoals = {}
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "QUEST_ACCEPTED", "ZONE_CHANGED_NEW_AREA", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD", "CHAT_MSG_ADDON", "GROUP_ROSTER_UPDATE" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, a1, a2, a3, a4)
  if event == "PLAYER_LOGIN" then
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, "WPOBJ") end
    -- (the Ordered Guide's rules this character changed, /wp try: false is one switched off. A choice that is the
    -- guide's own now, made while the rule was still being tried, is forgotten: it isn't a change any more)
    for k, v in pairs(RG.db and RG.db.try or {}) do
      local def = RG.TRY_DEFAULT and RG.TRY_DEFAULT[k]
      if def == nil then def = false end
      if v == def then RG.db.try[k] = nil else RG.TRY[k] = v or nil end
    end
    if RG.db and RG.db.try and next(RG.db.try) == nil then RG.db.try = nil end
    -- after a reload or login: put the arrow back on what you were doing
    C_Timer.After(4, function() if RG.db then cache.dirty = true; RG.SyncObjective(RG.Objective(true)); if RG.RefreshTracker then RG.RefreshTracker() end end end)
    return
  end
  if event == "CHAT_MSG_ADDON" then
    if a1 == "WPOBJ" and a4 then
      local who = tostring(a4):match("^[^-]+") or tostring(a4)
      if who == (UnitName and UnitName("player")) then return end
      local m, x, y, text = tostring(a2):match("^O|(%d+)|([%d%.]+)|([%d%.]+)|(.*)$")
      if m then RG.PartyGoals[who] = { wp = { tonumber(m), tonumber(x), tonumber(y), who .. ": " .. text }, text = text, t = GetTime() }; if RG.QueueTracker then RG.QueueTracker() end end
    end
    return
  end
  if event == "GROUP_ROSTER_UPDATE" then
    if not (IsInGroup and IsInGroup()) then RG.PartyGoals = {}; shared = nil
    else shared = nil end
    return
  end
  if event == "QUEST_TURNED_IN" then RG.Log("turnin", a1) end
  -- (a quest log update: RG.Objective looks at whether the log changed before it makes the plan again)
  if event == "QUEST_LOG_UPDATE" then logMaybe = true else cache.dirty = true end
  if event == "PLAYER_ENTERING_WORLD" then logEager = (GetTime and GetTime() or 0) + 30 end
  if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    C_Timer.After(1.5, function() cache.dirty = true; if RG.db and not inCombat() then RG.SyncObjective(RG.Objective(true)) end; if RG.QueueTracker then RG.QueueTracker() end end)
  end
end)
do local h = ev:GetScript("OnEvent"); if h and RG.PerfWrap then ev:SetScript("OnEvent", RG.PerfWrap("guide events", h)) end end

-- Quests you abandoned (RG.db.abandoned = { [quest id] = your level then }): the Ordered Guide doesn't offer them and
-- the zone ranking doesn't count them (Profile.lua RG.QuestAbandoned): one dropped green or grey not again until you
-- take it again yourself, one dropped as too hard (yellow or above) at your next level. To the guide a quest you
-- dropped was one not taken yet: abandoning Kolkar Leaders, Echeyakee and five more green Barrens quests at 22 made them
-- the Barrens' first pick-ups, and the guide sent you back there (the user, 2026-12-20). Zone Quests still lists them:
-- it goes for everything.
-- Told from a hand-in as Questie tells it on WoW Forever: the server flags a quest handed in by the time it leaves the
-- log, and QUEST_TURNED_IN can come late or not at all. So a second after it leaves the log, a quest that isn't
-- flagged done, wasn't handed in, isn't back in your log and hadn't failed (an escort dropped to take it again) was
-- abandoned. A late hand-in takes it back off.
do
  local turned = {}   -- quest id -> GetTime() of its QUEST_TURNED_IN
  local af = CreateFrame("Frame")
  for _, e in ipairs({ "PLAYER_LOGIN", "QUEST_REMOVED", "QUEST_TURNED_IN", "QUEST_ACCEPTED" }) do pcall(af.RegisterEvent, af, e) end
  local function forget(id)
    local a = RG.db and RG.db.abandoned
    if not (a and a[id]) then return end
    a[id] = nil
    if next(a) == nil then RG.db.abandoned = nil end
    if RG.Touch then RG.Touch() end
  end
  local function check(id)
    local db = RG.db
    if not db then return end
    local t = turned[id]
    turned[id] = nil
    local failed = RG.QuestFailedSeen and RG.QuestFailedSeen(id)
    if t and (GetTime() - t) < 120 then return end
    if C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id) then return end
    if C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id) then return end
    if failed then return end
    db.abandoned = db.abandoned or {}
    db.abandoned[id] = UnitLevel and UnitLevel("player") or 1
    RG.Log("abandon", id)
    if RG.RefreshTracker then RG.RefreshTracker() end   -- (which calls RG.Touch: the guide's kept answers are asked again)
  end
  -- (once a character: what it abandoned before this was kept, from its run of the play log, PlayLog.lua: an "X" event
  -- with no "A" or "T" of the same quest after it. The Priest's seven Barrens quests were dropped the day before)
  local function fromPlayLog()
    local db = RG.db
    if not db or db.abandonRead then return end
    db.abandonRead = true
    local L = WaypathDB and WaypathDB.learn
    local run = L and L.runs and db.learnRun and L.runs[db.learnRun]
    local open = {}
    for _, e in ipairs(run and run.ev or {}) do
      local k, q, _, lvl = tostring(e):match("^(%a),([^,]*),([^,]*),([^,]*)")
      local id = (k == "X" or k == "A" or k == "T") and tonumber(q, 36) or nil
      if id then
        if k == "X" then open[id] = tonumber(lvl) or 1 else open[id] = nil end
      end
    end
    if next(open) == nil then return end
    db.abandoned = db.abandoned or {}
    for id, lvl in pairs(open) do if not db.abandoned[id] then db.abandoned[id] = lvl end end
    if RG.Touch then RG.Touch() end
  end
  local function onEvent(_, event, a1, a2)
    if event == "PLAYER_LOGIN" then
      C_Timer.After(2, fromPlayLog)
    elseif event == "QUEST_REMOVED" then
      if type(a1) == "number" then C_Timer.After(1, function() check(a1) end) end
    elseif event == "QUEST_TURNED_IN" then
      if type(a1) == "number" then turned[a1] = GetTime(); forget(a1) end
    else
      local id = a2 or a1   -- (questLogIndex, questID) on this client; questID alone on others
      if type(id) == "number" then forget(id) end
    end
  end
  af:SetScript("OnEvent", (RG.PerfWrap and RG.PerfWrap("abandoned quests", onEvent)) or onEvent)
end

-- a slow heartbeat: re-plan as you move, reach goals, keep the arrow honest
local beatSig   -- (what the plan looked like at the last beat: the tracker is redrawn when it changes)
local function beat()
  if RG.CardsOnly and RG.CardsOnly() then return end   -- (Cards only: the guide's heartbeat stops; switching back reloads)
  if RG.db and UnitLevel and not (RG.IsAlt and RG.IsAlt()) then
    local ok = pcall(function()
      local obj = RG.Objective()
      if obj and obj.kind == "goal" and obj.wp then
        local c2, x2, y2 = RG.ToWorld(obj.wp[1], obj.wp[2], obj.wp[3])
        local cc, ax, ay = RG.PlayerWorld()
        if c2 and cc == c2 and dist(ax, ay, x2, y2) < 12 then
          RG.Notify("Goal reached: " .. tostring(obj.text))
          RG.Log("arrive", obj.text, objSince and math.floor((GetTime() - objSince) + 0.5) or nil)
          RG.RemoveGoal(1)
          return
        end
      end
      if not inCombat() then RG.SyncObjective(obj) end
      -- the plan changed since the tracker last drew it (re-planned as you move, or quest data the game hadn't given
      -- yet when the tracker drew): draw it again, or it stays on the old list until the next quest event
      local plan = cache.plan
      local parts = { obj and obj.key or "-", plan and #plan.stops or 0 }
      for i = 1, math.min(8, plan and #plan.stops or 0) do parts[#parts + 1] = plan.stops[i].key end
      local sig = table.concat(parts, "|")
      if sig ~= beatSig then
        beatSig = sig
        if RG.QueueTracker then RG.QueueTracker() end
      end
    end)
    if not ok then cache.dirty = true end
  end
  C_Timer.After(3, beat)
end
if RG.PerfWrap then beat = RG.PerfWrap("guide heartbeat", beat) end
C_Timer.After(6, beat)

-- ===========================================================================
-- Options and slash commands
-- ===========================================================================
table.insert(RG.OPTIONS, { key = "smartPlan", label = "Plan the quest trip (the arrow picks the best next stop)", default = true })
table.insert(RG.OPTIONS, { key = "shareObjective", label = "Share my current objective with my party", default = false })

local function planChat()
  local plan = RG.GuidePlan()
  if not plan or #plan.stops == 0 then RG.Print("No planned stops: accept a quest or add a goal with " .. GOLD .. "/wp goto|r.") return end
  RG.Print(GOLD .. "Quest plan:|r " .. #plan.stops .. " stops" .. (plan.eta and plan.eta >= 60 and (", about " .. math.floor(plan.eta / 60 + 0.5) .. " min on foot") or "") .. (plan.elsewhere > 0 and (", " .. plan.elsewhere .. " task(s) on another continent") or ""))
  for i = 1, math.min(8, #plan.stops) do
    local s = plan.stops[i]
    RG.Print(string.format("%d. %s%s", i, stopText(s), s.dist and (GREY .. "  " .. RG.FormatYards(math.floor(s.dist)) .. "|r") or ""))
  end
end

local base = SlashCmdList.WAYPATH
SlashCmdList.WAYPATH = function(msg)
  local cmd, rest = (msg or ""):match("^%s*(%S+)%s*(.-)%s*$")
  cmd = cmd and cmd:lower()
  rest = rest or ""
  if cmd == "next" then RG.SmartNext(); return
  elseif cmd == "plan" then
    if rest:lower() == "chat" then planChat() elseif RG.ShowTab then RG.ShowTab("plan") else planChat() end
    return
  elseif cmd == "goto" or cmd == "goal" or cmd == "goals" then goalSlash(rest); return
  elseif cmd == "minimal" or cmd == "mini" then
    local r = rest:lower()
    RG.SetMinimal(r == "on" and true or (r == "off" and false or nil)); return
  elseif cmd == "why" then
    local o = RG.Objective(true)
    if not o then RG.Print("Nothing planned right now.") return end
    RG.Print(GOLD .. "Now:|r " .. o.text)
    if o.why then RG.Print(o.why) end
    if o.tag then RG.Print(o.tagColor .. o.tag .. "|r: " .. (o.tagNote or "")) end
    for _, rq in ipairs(o.reqs or {}) do RG.Print((rq.ok and GREEN .. "[x]|r " or (rq.ok == false and "[ ] " or "[?] ")) .. rq.text) end
    return
  elseif cmd == "near" then
    local list = RG.WhatsNear(500)
    if #list == 0 then RG.Print("Nothing worth doing nearby right now.") return end
    if rest:lower() == "go" then RG.Follow(list[1].wp); RG.Notify(list[1].text); return end
    RG.Print(GOLD .. "Near you:|r " .. GREY .. "(/wp near go points the arrow at the first)|r")
    for i = 1, math.min(6, #list) do
      local e = list[i]
      RG.Print(string.format("%d. %s%s  %s%s|r", i, e.text, GREY .. "  " .. RG.FormatYards(math.floor(e.dist or 0)) .. "|r", e.color or "", e.tag or ""))
    end
    return
  elseif cmd == "share" then
    local r = rest:lower()
    RG.db.shareObjective = (r == "on") or (r ~= "off" and not opt("shareObjective"))
    shared = nil
    RG.Print("Sharing your objective with your party: " .. (RG.db.shareObjective and "on" or "off"))
    if RG.db.shareObjective then announce(RG.Objective()) end
    return
  elseif cmd == "list" then
    -- The Ordered Guide's planned order of zones (RG.TRY.list, Smart.lua): where this character is in it, and a step
    -- on or back by hand for when the guide and the character have parted ways. Not in the help.
    local zone, at, n = RG.ListState()
    local r = rest:lower()
    if (r == "on" or r == "back") and (zone or at) then
      zone = RG.ListMove(r == "on" and 1 or -1)
      zone, at, n = RG.ListState()
    end
    if zone then RG.Print("Ordered Guide: " .. GOLD .. zone .. "|r, zone " .. tostring(at) .. " of " .. tostring(n) .. " in the order planned for your race and class.")
    elseif at == "hold" then RG.Print("Ordered Guide: the planned order waits for your next level (its next zone, " .. tostring(n or "?") .. ", is for later); the zone ranking picks until then.")
    elseif at == "ahead" then RG.Print("Ordered Guide: you've outgrown the planned order of zones (rested XP, or quests done elsewhere); the zone ranking picks from here.")
    elseif at == "over" then RG.Print("Ordered Guide: the planned order of zones is finished; the zone ranking picks from here.")
    else RG.Print("Ordered Guide: no planned order of zones for this character; the zone ranking picks.") end
    return
  elseif cmd == "try" then
    -- The Ordered Guide's rules (RG.TRY, Profile.lua), each measured with the bot before it became the default: /wp try
    -- changes one for this character, to see the guide with and without it. Not in the help: nothing here is a
    -- setting. (No command that changes a rule is spelled out in this file: the harness's drive runs every command it
    -- reads in the source, and it should go on driving the guide as it is.)
    local TRYS = {
      { "wide", "wide", "the Ordered Guide plans its whole zone at once, as Zone Quests does" },
      { "samemob", "sameMob", "an objective waits for a quest to pick up close by that wants the same mob" },
      { "stay", "stay", "the zone you're working on stays N levels past its range while its quests are in your log", true },
      { "gate", "gate", "a quest more than N levels above you waits", true },
      { "elite", "soloElite", "an elite quest waits until you're N levels above it", true },
      { "leave", "leave", "quests that cost the route more time than they give are left out (Routes/NotWorth.lua), but for gear you'd use" },
      { "rare", "rare", "a quest for an item that drops under N% of the time isn't offered", true },
      { "late", "late", "every zone stays N levels past its range", true },
      { "fit", "fit", "the guide goes to a zone at the levels its own quests suit, not its route window's" },
      { "focus", "focus", "the guide makes for Riverglades from level 38 and Mount Hyjal from 57, and stays while it has something to do there" },
      { "reach", "reach", "with nothing to do in the zones of your level, the guide goes to a zone outside its levels that has quests you can take" },
      { "slow", "slow", "the slowest zones of the route are left out (Smart.lua RG.ZONES_LEFT)" },
      { "early", "early", "a quest held for later is picked up where the plan goes anyway when it opens within N levels", true },
      { "dungeons", "dungeons", "the guide collects the quests of the dungeons worth running and sends you to run each at its level (DungeonWeave.lua)" },
      { "list", "list", "the guide's zones come in the order planned for your race and class (Routes/ZoneLists.lua), not from the zone ranking" },
      { "jump", "jump", "the planned order of zones, outgrown, goes on to where its plan was at your level; off: it's given up and the zone ranking picks" },
      { "ripe", "ripe", "a quest of the planned order at or below your level isn't held for the level the plan does it at" },
      { "here", "here", "a quest at or below your level with a giver, objective or hand-in within N yards of you is done though the planned order is elsewhere", true },
      { "danger", "danger", "a ready quest whose hand-in is among mobs well above you waits for its level (Profile.lua RG.HAND_IN_LATER)" },
      { "extra", "extra", "a quest you took that the guide leaves out is done only where its steps are within N yards of the plan's stops; else it's \"not worth it\"", true },
      { "catchup", "catchup", "N levels or more past the level the planned order came to a zone at, the guide catches up there by itself (PlanView.lua)", true },
    }
    local name, val = rest:lower():match("^(%S*)%s*(%S*)")
    local DEF = RG.TRY_DEFAULT or {}
    local function show(v) return (v == nil or v == false) and "off" or (v == true and "on" or tostring(v)) end
    -- (a character's own choice is kept only where it differs from the guide's: false is "off" where the guide has it on)
    local function set(key, v)
      if v == nil then v = false end
      RG.TRY[key] = v or nil
      local def = DEF[key]
      if def == nil then def = false end
      if v == def then RG.db.try[key] = nil else RG.db.try[key] = v end
    end
    RG.db.try = RG.db.try or {}
    if name == "off" then
      for _, t in ipairs(TRYS) do set(t[2], false) end
      RG.TryChanged(); RG.Print("Ordered Guide: every rule off for this character " .. GREY .. "(the guide step by step, as it was; \"default\" in its place brings the rules back)|r")
      return
    end
    if name == "default" or name == "fast" or name == "reset" then
      for _, t in ipairs(TRYS) do set(t[2], DEF[t[2]]) end
      RG.TryChanged(); RG.Print("Ordered Guide: its own rules again " .. GREY .. "(whole zones, stay 3, gate 4, elite 1, same mob, quests not worth it and the slowest zones left out, zone windows that fit, Riverglades from 38, Mount Hyjal from 57, dungeons, always a quest to do)|r")
      return
    end
    for _, t in ipairs(TRYS) do
      if t[1] == name then
        local v
        if val == "off" then v = false
        elseif val == "default" then v = DEF[t[2]]
        elseif t[4] then v = tonumber(val)   -- (a number sets it; anything else, off)
        elseif val == "on" then v = true
        else v = not RG.TRY[t[2]] end
        set(t[2], v)
        RG.TryChanged()
        RG.Print("Ordered Guide rule " .. GOLD .. t[1] .. "|r: " .. show(RG.TRY[t[2]]) .. GREY .. "  (" .. t[3] .. "; the guide's own: " .. show(DEF[t[2]]) .. ")|r")
        return
      end
    end
    RG.Print(GOLD .. "The Ordered Guide's rules|r " .. GREY .. "(a change is this character's only; \"default\" after the command brings the guide's own back, \"off\" switches every rule off)|r")
    for _, t in ipairs(TRYS) do
      local v = RG.TRY[t[2]]
      local own = RG.db.try[t[2]] ~= nil
      RG.Print("  /wp try " .. t[1] .. (t[4] and " N" or "") .. ": " .. ((v == nil or v == false) and (GREY .. "off|r") or (GREEN .. show(v) .. "|r")) ..
        (own and (GOLD .. "  yours|r" .. GREY .. " (the guide's own: " .. show(DEF[t[2]]) .. ")|r") or "") .. GREY .. "  " .. t[3] .. "|r")
    end
    return
  elseif cmd == "log" then
    local r = rest:lower()
    if r == "clear" then RG.db.ptlog = {}; RG.Print("Play-test log cleared.")
    elseif r == "copy" and RG.ShowErrors then RG.ShowErrors(RG.LogSummary(), "Waypath+ play-test log  ·  Ctrl+A, Ctrl+C to copy")
    else for line in RG.LogSummary():gmatch("[^\n]+") do RG.Print(line) end end
    return
  end
  return base(msg)
end
