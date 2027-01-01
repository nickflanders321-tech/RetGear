local _, RG = ...
-- The Ordered Guide's plan, shown (the user's picks, 2026-12-21: the tracker's T-A to T-D, Journey > Quests' J-B).
-- A character at 22 in the Barrens couldn't tell how far the guide was from Wailing Caverns, or what was left of the
-- zone. This is what the tracker and Journey > Quests read for that:
--   * where you are on the planned order of zones: the stop, how many of its steps are done, the level the plan came to
--     it at against yours (RG.PlanWhere);
--   * the dungeons coming up on it, the next one first, each with what's still to collect before its run
--     (RG.PlanMilestones);
--   * Catch up: past a stop's level, the rest of it goes but for what's needed later: a dungeon's quests, class quests,
--     hand-ins, and a quest that leads on to one the plan does at a later stop. What goes is left out of the plan for
--     good (RG.db.caughtUp) and the guide moves on to what stays, or to the next zone (RG.CatchUp, Undo: RG.PlanUndo);
--   * Skip the rest of a stop: the guide moves on to the next zone now (RG.SkipRestOfStop);
--   * Skip a quest and what follows it in its chain (RG.DropChain).
local GOLD, GREY, GREEN = RG.COLORS.GOLD, RG.COLORS.GREY, RG.COLORS.GREEN
RG.DUNGEON_COLOR = "|cffb48cff"   -- (a dungeon's quests and milestones: the purple of the mockups)
local function level() return UnitLevel and UnitLevel("player") or 1 end
local function now() return time and time() or 0 end

-- The short name a step row's tag gives a dungeon: the one players use, else its initials
local SHORT = { ["Wailing Caverns"] = "WC", ["Blackfathom Deeps"] = "BFD", ["Razorfen Kraul"] = "RFK", ["Razorfen Downs"] = "RFD",
  ["The Deadmines"] = "VC", ["Shadowfang Keep"] = "SFK", ["The Stockade"] = "Stocks", ["Gnomeregan"] = "Gnomer",
  ["Scarlet Monastery"] = "SM", ["Uldaman"] = "Ulda", ["Zul'Farrak"] = "ZF", ["Maraudon"] = "Mara",
  ["The Temple of Atal'Hakkar"] = "ST", ["Blackrock Depths"] = "BRD", ["Lower Blackrock Spire"] = "LBRS",
  ["Upper Blackrock Spire"] = "UBRS", ["Dire Maul"] = "DM", ["Stratholme"] = "Strat", ["Scholomance"] = "Scholo" }
function RG.DungeonShort(name)
  if not name then return "" end
  if SHORT[name] then return SHORT[name] end
  for k, v in pairs(SHORT) do if name:find(k, 1, true) == 1 then return v end end
  return (name:gsub("^The ", ""):gsub("(%a)[%a']*%s*", "%1"):upper())
end

-- Is the Ordered Guide on its planned order of zones now?
local function onList() return RG.ListZone and RG.ListZone() and RG.ZONE_LIST and RG.db and true or false end

-- Where you are: { zone, at, total, plan (the level the plan came to the stop at), nextLevel (the next stop's), you,
-- left (steps of the stop still to do), done (of them, done since you came to it), all }. nil: not on the list.
function RG.PlanWhere()
  if not onList() then return nil end
  local L, db = RG.ZONE_LIST, RG.db
  local at = db.listAt or 1
  local plan = RG.GuidePlan and RG.GuidePlan()
  local left = 0
  for _, s in ipairs(plan and plan.stops or {}) do if not s.off then left = left + 1 end end
  -- (the most steps seen at this stop since you came to it: what's gone from that is done, or dropped)
  local seen = db.planSeen
  if not seen or seen.at ~= at or seen.zone ~= L[at] then seen = { at = at, zone = L[at], max = 0 }; db.planSeen = seen end
  if left > seen.max then seen.max = left end
  return { zone = L[at], at = at, total = #L, plan = L.level[at], nextLevel = L.level[at + 1], you = level(),
    left = left, done = seen.max - left, all = seen.max }
end

-- The dungeons coming up on the plan, soonest first: { { name, visit, at (its level, or "Not now"'s), mins, st
-- (RG.WeaveStanding), picks = { pickup, ... } (its quests still to pick up: { id, name, wp, ... }), mine = { done, left }
-- (its quests in your log) } }. Not one run or skipped, or whose levels are past.
function RG.PlanMilestones(n)
  if not (RG.WeaveOn and RG.WeaveOn() and RG.WeaveVisits) then return {} end
  local out = {}
  local w = RG.WeaveWork and RG.WeaveWork()
  for _, v in ipairs(RG.WeaveVisits()) do
    local st = RG.WeaveStanding(v)
    if st and not st.ran and not st.skipped and level() <= st.out then
      local name = RG.WeaveName(v)
      local picks = {}
      for _, p in ipairs(w and w.pickups or {}) do if p.visit == name then picks[#picks + 1] = p end end
      out[#out + 1] = { name = name, visit = v, at = st.from, mins = v.mins, st = st, picks = picks, mine = RG.WeaveInLog(v) }
    end
  end
  table.sort(out, function(a, b) return a.at < b.at end)
  if n then for i = #out, n + 1, -1 do out[i] = nil end end
  return out
end
-- What a milestone says in one line: "4 quests to pick up, then run it", "Run it now: 3 quests inside", "at level 24"
function RG.PlanMilestoneText(m)
  local st = m.st
  local picks, have = #m.picks, st.have
  if st.phase == "collect" then
    local parts = {}
    if picks > 0 then parts[#parts + 1] = picks .. " quest" .. (picks == 1 and "" or "s") .. " to pick up" end
    if st.leads > 0 then parts[#parts + 1] = st.leads .. " to finish first" end
    return table.concat(parts, ", ") .. ", then run it"
  elseif st.phase == "run" then
    local left = #m.mine.left
    return "Run it now: " .. left .. " quest" .. (left == 1 and "" or "s") .. " to do inside"
  end
  -- (its level, nothing of it in your log yet: the plan picks its quests up where it goes)
  if level() >= m.at and have == 0 and picks > 0 then
    return picks .. " quest" .. (picks == 1 and "" or "s") .. " to pick up, then run it"
  end
  if level() < m.at then
    return "At level " .. m.at .. (have > 0 and (": " .. have .. " of its quests in your log") or "") ..
      ((picks > 0) and (", " .. picks .. " to pick up") or "")
  end
  return have > 0 and (have .. " of its quests in your log") or "Nothing of it in your log yet"
end
-- Its quests: have (in your log) of all (in your log + still to pick up)
function RG.PlanMilestoneCount(m) return m.st.have, m.st.have + #m.picks end

-- ---------------------------------------------------------------------------
-- Catch up
-- ---------------------------------------------------------------------------
-- does a quest lead on (its chain, a few quests deep) to one the plan does at a later stop, or to a dungeon's or a
-- class quest? Returns that quest's id.
local function leadsOn(id, after)
  local L = RG.ZONE_LIST
  if not (L and RG.QuestFollowers) then return nil end
  local seen, todo = { [id] = true }, { id }
  local depth = 0
  while #todo > 0 and depth < 8 do
    depth = depth + 1
    local nxt = {}
    for _, q in ipairs(todo) do
      for _, f in ipairs(RG.QuestFollowers(q)) do
        if not seen[f] then
          seen[f] = true
          local d = RG.QDATA and RG.QDATA[f]
          local done = RG.QuestDone and RG.QuestDone(f)
          if not done and d and RG.QuestForMe(d) then
            if (L.keep and L.keep[f] and ((L.at and L.at[f]) or 0) >= after) or (RG.WeaveQuestVisit and RG.WeaveQuestVisit(f)) or d.cq then return f end
            nxt[#nxt + 1] = f
          end
        end
      end
    end
    todo = nxt
  end
  return nil
end
-- Why a quest of the stop stays on a catch up (nil: it goes)
local function keepWhy(it, after)
  if it.act == "turnin" then return "ready to hand in" end
  local v = RG.WeaveQuestVisit and RG.WeaveQuestVisit(it.id)
  if v then return "for " .. v, v end
  local d = RG.QDATA and RG.QDATA[it.id]
  if d and d.cq then return "class quest" end
  local f = leadsOn(it.id, after)
  if f then
    local fd = RG.QDATA[f]
    local fv = RG.WeaveQuestVisit and RG.WeaveQuestVisit(f)
    return "leads to " .. tostring(fd and fd.n or f) .. (fv and (" (" .. fv .. ")") or (fd and fd.cq and " (class quest)") or " later"), fv
  end
  return nil
end
-- The stop's quests split: { zone, at, keep = { { id, title, why, dungeon } }, drop = { { id, title, mine } } }. nil: not
-- on the list. Kept until the plan is worked out again.
local splitMemo, splitPlan, splitKey
function RG.CatchUpSplit()
  if not onList() then return nil end
  local plan = RG.GuidePlan and RG.GuidePlan()
  local key = tostring(RG.StateGen and RG.StateGen() or 0) .. ":" .. tostring(RG.db.listAt)
  if splitMemo and splitPlan == plan and splitKey == key then return splitMemo end
  local L, at = RG.ZONE_LIST, RG.db.listAt or 1
  local after = L.level[at + 1] or ((L.level[at] or level()) + 3)
  local out = { zone = L[at], at = at, keep = {}, drop = {} }
  local seen, logged = {}, {}
  for _, q in ipairs(RG.MyQuests and RG.MyQuests() or {}) do if q.id then logged[q.id] = true end end
  for _, s in ipairs(plan and plan.stops or {}) do
    for _, it in ipairs(s.items or {}) do
      if it.id and not seen[it.id] then
        seen[it.id] = true
        local why, dungeon = keepWhy(it, after)
        if why then out.keep[#out.keep + 1] = { id = it.id, title = it.title, why = why, dungeon = dungeon }
        else out.drop[#out.drop + 1] = { id = it.id, title = it.title, mine = logged[it.id] } end
      end
    end
  end
  splitMemo, splitPlan, splitKey = out, plan, key
  return out
end
-- (RG.Objective has something to do: a stop, or a step of its own)
local function hasWork(o) return o ~= nil and (o.stop ~= nil or (o.kind ~= nil and o.kind ~= "route")) end
-- the list moves on from its stop, and past the next ones while they have nothing for you (as the card's Skip does on
-- a zone's last stop, StepView.lua). Returns where it was, for Undo.
local function leaveStop()
  local was = RG.ListLeave and RG.ListLeave()
  if not was then return nil end
  local moved = RG.Objective and RG.Objective(true)
  for _ = 1, 20 do
    if hasWork(moved) or not (RG.ListZone and RG.ListZone()) then break end
    RG.ListLeave()
    moved = RG.Objective(true)
  end
  return was
end
local function changed()
  if RG.Touch then RG.Touch() end
  if RG.MarkObjectiveDirty then RG.MarkObjectiveDirty() end
  if RG.Objective then local o = RG.Objective(true); if RG.SyncObjective then RG.SyncObjective(o) end end
  if RG.RefreshTracker then RG.RefreshTracker() end
  if RG.RefreshUI then RG.RefreshUI() end
end
local function drop(ids)
  RG.db.caughtUp = RG.db.caughtUp or {}
  for _, id in ipairs(ids) do RG.db.caughtUp[id] = true; if RG.UnchooseQuest then RG.UnchooseQuest(id) end end
end
-- Is this quest left out by a catch up or a chain skip?
function RG.CaughtUp(id) return id and RG.db and RG.db.caughtUp and RG.db.caughtUp[id] or false end

-- Catch up on the stop you're on: what goes is left out for good, the guide goes on with what stays (or, with nothing
-- staying, on to the next zone). Returns the split. auto: the levels you're past the stop, when it caught up by itself.
function RG.CatchUp(auto)
  local sp = RG.CatchUpSplit()
  if not sp or #sp.drop == 0 then return nil end
  local ids, mine = {}, {}
  for _, e in ipairs(sp.drop) do ids[#ids + 1] = e.id; if e.mine then mine[#mine + 1] = e.title end end
  drop(ids)
  local was
  if #sp.keep == 0 then
    if RG.MarkObjectiveDirty then RG.MarkObjectiveDirty() end
    was = leaveStop()
  end
  RG.db.planUndo = { kind = "catchup", ids = ids, list = was, zone = sp.zone, kept = #sp.keep, dropped = #ids, t = now(), auto = auto }
  if RG.Log then RG.Log("catchup", sp.zone .. ": " .. #ids .. " dropped, " .. #sp.keep .. " kept" .. (auto and " (by itself)" or "")) end
  RG.Print((auto and ("You're " .. auto .. " levels past " .. tostring(sp.zone) .. ", so the guide caught up there") or ("Caught up in " .. tostring(sp.zone))) .. ": " .. #ids .. " quest" .. (#ids == 1 and "" or "s") .. " left out, " .. #sp.keep .. " kept. " ..
    GREY .. "(/wp undo, or Undo on the tracker, brings them back.)|r")
  if #mine > 0 then RG.Print("In your log and left out now (abandon them if you like): " .. table.concat(mine, ", ") .. ".") end
  changed()
  return sp
end
-- Skip the rest of the stop: on to the next zone now. Its quests aren't dropped: the plan does what it has for later
-- stops there, and a quest of it in your log waits for the next time the plan comes to the zone.
function RG.SkipRestOfStop()
  if not onList() then return nil end
  local zone = RG.ListZone()
  if RG.MarkObjectiveDirty then RG.MarkObjectiveDirty() end
  local was = leaveStop()
  if not was then return nil end
  RG.db.planUndo = { kind = "skip", ids = {}, list = was, zone = zone, t = now() }
  if RG.Log then RG.Log("skip", "the rest of " .. tostring(zone)) end
  local to = RG.ListZone and RG.ListZone()
  RG.Print("Skipped the rest of " .. tostring(zone) .. (to and (": on to " .. to) or "") .. ". " .. GREY .. "(/wp undo brings it back.)|r")
  changed()
  return zone
end
-- Skip a quest and what follows it in its chain (the plan's own of them), for good
function RG.DropChain(id)
  if not id then return end
  local ids, seen, todo = { id }, { [id] = true }, { id }
  while #todo > 0 and #ids < 40 do
    local nxt = {}
    for _, q in ipairs(todo) do
      for _, f in ipairs(RG.QuestFollowers and RG.QuestFollowers(q) or {}) do
        if not seen[f] then seen[f] = true; ids[#ids + 1] = f; nxt[#nxt + 1] = f end
      end
    end
    todo = nxt
  end
  drop(ids)
  local d = RG.QDATA and RG.QDATA[id]
  local title = d and d.n or tostring(id)
  RG.db.planUndo = { kind = "chain", ids = ids, zone = title, dropped = #ids, t = now() }
  RG.Print("Skipped " .. title .. (#ids > 1 and (" and the " .. (#ids - 1) .. " quest" .. (#ids == 2 and "" or "s") .. " after it") or "") ..
    ". " .. GREY .. "(/wp undo brings " .. (#ids > 1 and "them" or "it") .. " back.)|r")
  changed()
end
-- The last catch up or skip, for its Undo (for 10 minutes), or nil
function RG.PlanUndoable()
  local u = RG.db and RG.db.planUndo
  if u and now() - (u.t or 0) < 600 then return u end
  return nil
end
-- Undo it: what it dropped comes back, and the list goes back to the stop it was on
function RG.PlanUndo()
  local u = RG.db and RG.db.planUndo
  if not u then return nil end
  for _, id in ipairs(u.ids or {}) do if RG.db.caughtUp then RG.db.caughtUp[id] = nil end end
  if RG.db.caughtUp and next(RG.db.caughtUp) == nil then RG.db.caughtUp = nil end
  if u.list and RG.ListBack then RG.ListBack(u.list) end
  RG.db.planUndo = nil
  changed()
  return u.kind == "skip" and ("the rest of " .. tostring(u.zone)) or ("what " .. (u.kind == "chain" and "skipping " or "catching up in ") .. tostring(u.zone) .. " left out")
end

-- The offer (the tracker's, and Journey > Quests'): you're 2 levels or more past the level the plan came to the stop
-- at, and a catch up would leave something out. { where, split, past } or nil. Dismissed for the stop: RG.CatchUpNo().
RG.CATCH_UP_AT = 2
function RG.CatchUpOffer()
  local w = RG.PlanWhere()
  if not (w and w.plan) or w.you - w.plan < RG.CATCH_UP_AT then return nil end
  local no = RG.db.catchUpNo
  if no and no.at == w.at and no.zone == w.zone then return nil end
  local sp = RG.CatchUpSplit()
  if not sp or #sp.drop == 0 then return nil end
  return { where = w, split = sp, past = w.you - w.plan }
end
function RG.CatchUpNo()
  local w = RG.PlanWhere()
  if w then RG.db.catchUpNo = { at = w.at, zone = w.zone } end
  if RG.RefreshTracker then RG.RefreshTracker() end
end

-- RG.TRY.catchup levels (4) or more past the stop, the catch up happens by itself (the user's pick, 2026-12-22: an
-- Undead Priest at 26 on the Barrens stop planned for 20, three dungeons on and the offer closed, was still sent
-- across the zone for an elite's quest and a cloak). Closing the offer doesn't stop it. Once a stop
-- (RG.db.autoCatchUp): Undo brings back what went, and it isn't done again there. Asked on a level, after a loading
-- screen and out of a fight: not in a dungeon or a fight, and only on the Ordered Guide.
function RG.CatchUpAuto()
  local db = RG.db
  local past = RG.TRY and tonumber(RG.TRY.catchup)
  if not (db and past and onList()) then return nil end
  if RG.CardsOnly and RG.CardsOnly() then return nil end
  if RG.TrackerView and RG.TrackerView() ~= "guide" then return nil end
  if (IsInInstance and IsInInstance()) or (InCombatLockdown and InCombatLockdown()) then return nil end
  -- (cheap first: the stop's planned level, and whether it was done here already)
  local L, at = RG.ZONE_LIST, db.listAt or 1
  if not (L.level[at] and level() - L.level[at] >= past) then return nil end
  local a = db.autoCatchUp
  if a and a.at == at and a.zone == L[at] then return nil end
  local w = RG.PlanWhere()
  if not (w and w.plan) or w.you - w.plan < past then return nil end
  local sp = RG.CatchUpSplit()
  if not sp or #sp.drop == 0 then return nil end
  db.autoCatchUp = { at = w.at, zone = w.zone }
  return RG.CatchUp(w.you - w.plan)
end
do
  local f = CreateFrame("Frame")
  local due = false
  local ask = function() due = false; RG.CatchUpAuto() end
  if RG.PerfWrap then ask = RG.PerfWrap("catchUpAuto", ask) end
  for _, e in ipairs({ "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }) do f:RegisterEvent(e) end
  f:SetScript("OnEvent", function()
    if due or not (C_Timer and C_Timer.After) then return end
    due = true
    C_Timer.After(3, ask)
  end)
end

-- What goes and what stays, as a menu (the tracker's "See what goes", Journey's)
function RG.CatchUpMenu(anchor)
  local sp = RG.CatchUpSplit()
  if not (sp and RG.ShowMenu) then return end
  local e = { { "Goes (" .. #sp.drop .. ")", head = true } }
  for i, d in ipairs(sp.drop) do
    if i > 14 then e[#e + 1] = { "+" .. (#sp.drop - 14) .. " more", off = true } break end
    e[#e + 1] = { d.title, nil, off = true, right = d.mine and "in your log" or nil }
  end
  e[#e + 1] = { sep = true }
  e[#e + 1] = { "Stays (" .. #sp.keep .. ")", head = true }
  for i, k in ipairs(sp.keep) do
    if i > 14 then e[#e + 1] = { "+" .. (#sp.keep - 14) .. " more", off = true } break end
    e[#e + 1] = { k.title, nil, off = true, right = k.why }
  end
  e[#e + 1] = { sep = true }
  e[#e + 1] = { GOLD .. "Catch up now|r", function() RG.CatchUp() end }
  RG.ShowMenu(e, "Catch up in " .. tostring(sp.zone), anchor)
end

-- /wp undo: the last catch up or skip comes back first (Undo on the tracker does the same)
local base = SlashCmdList and SlashCmdList.WAYPATH
if base then
  SlashCmdList.WAYPATH = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(%S*)")
    -- (unless a stop skipped or a step ticked since is the last thing done: that one first, as before)
    local u = cmd == "undo" and not (RG.TrackerView and RG.TrackerView() == "misc") and RG.PlanUndoable()
    local h = RG.db and RG.db.tickHistory
    local tick = h and h[#h] and RG.db.stepsDone and RG.db.stepsDone[h[#h].sk] and h[#h].t or 0
    if u and u.t >= tick and u.t >= ((RG.lastStopSkip and RG.lastStopSkip.t) or 0) then
      local what = RG.PlanUndo()
      if what then RG.Print("Back: " .. what .. ".") end
      return
    end
    if cmd == "catchup" then
      if not RG.CatchUp() then RG.Print("Nothing to catch up on here.") end
      return
    end
    return base(msg)
  end
end
