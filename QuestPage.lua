-- Waypath+ Quests page (Journey > Quests). Its three buttons are what the tracker follows (the Ordered Guide, Zone
-- Quests, My Quest Log): the lit one is the tracker's, and a click switches the tracker, and brings it back on screen
-- if it was hidden or folded. The page under them is that mode in the tracker's own rows, with the room it lacks:
-- Ordered Guide: the stop you're at, step by step, then only the next few stops of the planned order (RG.ListStops)
-- with what the plan does at each; Zone Quests: the zone's steps; My Quest Log: the log zone by zone. A step picked
-- shows its card in the panel (the NPC, the objectives, why it's here); right-click puts the arrow on it.
-- (It was a route of every zone, cards to pick a zone, and a strip: a second tracker that didn't look like the first.
-- The user picked this, option C of the mockup, and kept the name Quests, 2026-12-19.)
-- UI.lua's renderRoute, SHOWCASE.route and ACTIONS.route call these.
local _, RG = ...
local QP = {}
RG.QuestPage = QP

local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY
local WHITE, RED = "|cffffffff", "|cffff6060"
local GREENC = { 0.56, 0.9, 0.6 }
local DOT = "  \194\183  "
local DUN = "|cffb48cff"   -- (a dungeon's quests and marks: PlanView.lua's RG.DUNGEON_COLOR)
local floor, ceil, min, max = math.floor, math.ceil, math.min, math.max
local function K() return RG.UIKit end
local function S() return RG.UIState end
local WHITE8 = "Interface\\Buttons\\WHITE8X8"
local GOLDC, PURPLEC, BLUEC = { 0.93, 0.76, 0.36 }, { 0.68, 0.58, 0.9 }, { 0.44, 0.66, 0.86 }

-- ---------------------------------------------------------------------------------------------------------------------
-- A level in a small box
-- ---------------------------------------------------------------------------------------------------------------------
-- Journey's lists had the same picture on every row (the game's "?" on each quest, a map or a key on each line of the
-- route), which said nothing, and a quest's level in brackets before its name. The level stands in a small box where
-- the picture was, in the colour the game gives a quest of that level; a line of the route has its levels there. (The
-- user's ask, 2026-12-05: "Why does every step have a ? box, what does that add?", "the bracketed level in front of
-- quest names is very ugly".)
-- "|cffRRGGBB" -> { r, g, b }
local function rgbOf(code)
  local r, g, b = tostring(code or ""):match("|cff(%x%x)(%x%x)(%x%x)")
  if not r then return { 1, 0.82, 0 } end
  return { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 }
end
--- The box, drawn on `parent` and kept in `store.badge` (a row's ctl, so the row hides it when it's used for something
--- else). o = { filled (the colour fills it, dark number), dim, w (its least width), h, size (the number's) }
function QP.badge(parent, store, text, col, o)
  o = o or {}
  local sz = K().sz
  local b = store.badge
  if not b then
    b = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    b:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 })
    b.t = b:CreateFontString(nil, "OVERLAY"); b.t:SetPoint("CENTER", 0, 0)
    store.badge = b
  end
  RG.UIFontSemi(b.t, sz(o.size or 11))
  b.t:SetText(text or "")
  b:SetSize(math.max(o.w or sz(28), math.ceil(b.t:GetStringWidth() or 0) + 10), o.h or sz(19))
  if o.filled then
    b:SetBackdropColor(col[1], col[2], col[3], 1); b:SetBackdropBorderColor(col[1], col[2], col[3], 1)
    b.t:SetTextColor(0.102, 0.078, 0.031, 1)
  else
    b:SetBackdropColor(col[1], col[2], col[3], o.dim and 0.05 or 0.1); b:SetBackdropBorderColor(col[1], col[2], col[3], o.dim and 0.3 or 0.6)
    b.t:SetTextColor(col[1], col[2], col[3], o.dim and 0.65 or 1)
  end
  b:Show()
  return b
end
-- a quest's level in the box, on one of the list's usual rows: where its picture would be
local function rowBadge(r, text, col, o)
  r.iconBorder:Hide(); r.icon:Hide(); r.iconHit:Hide()
  r.ctl = rawget(r, "ctl") or {}
  local b = QP.badge(r, r.ctl, text, col, o)
  b:ClearAllPoints(); b:SetPoint("RIGHT", r.iconBorder, "RIGHT", 0, 0)
  return b
end
--- a quest's level and its colour, for a box ("-" and gold for one the game gives no level)
function QP.levelOf(level, ready)
  local has = level and level > 0
  return has and tostring(level) or "-", ready and GOLDC or rgbOf(has and RG.QuestColor(level) or nil)
end

-- ---------------------------------------------------------------------------------------------------------------------
-- The three buttons
-- ---------------------------------------------------------------------------------------------------------------------
-- (a button here says "follow this": the tracker has to be on screen, and open, to follow it)
local function showTracker()
  RG.db.tracker = true
  RG.db.trackerCollapsed = nil
end
function QP.follow(mode)
  local s = S()
  s.questSel, s.routeSel = nil, nil
  showTracker()
  -- (the one it follows already: nothing to change, so the guide's pick of a zone stays as it is)
  if RG.TrackerView() == mode then
    if RG.RefreshTracker then RG.RefreshTracker() end
  else
    RG.SetRouteMode(mode, true)
  end
  if K().scrollTop then K().scrollTop() end
  RG.RefreshUINow()
end
-- Zone Quests on a zone of the route (a card's click, a zone found by the search). The zone you're in isn't a pick: the
-- tracker follows you again, as "The zone I'm in" does in its own menu.
function QP.followZone(zone)
  local here = RG.ZoneName and RG.ZoneName()
  if zone == "" or (zone and RG.ZoneIs(here, zone)) then zone = nil end
  RG.db.zonePick = zone
  showTracker()
  RG.SetRouteMode("zone", true)
  RG.RefreshUINow()
end
function QP.modeChips(n)
  local view = RG.TrackerView()
  local function chip(mode, tip)
    return { RG.ModeName(mode), on = view == mode, fn = function() QP.follow(mode) end, tip = tip }
  end
  n = n + 1
  RG.UIChips(K().getRow(n), {
    chip("guide", "The tracker follows the route, zone by zone."),
    chip("zone", "The tracker follows one zone's quests: the zone you're in, or the one you pick here."),
    chip("log", "The tracker follows only the quests in your log."),
  })
  return n
end

-- ---------------------------------------------------------------------------------------------------------------------
-- The page: stops, a line a step, as the tracker has them
-- ---------------------------------------------------------------------------------------------------------------------
-- (The page was the route a line a zone, the zones as picture cards and the quest log by zone: three lists that looked
-- nothing like the tracker they were about. The user's pick C, 2026-12-19: every stop open in the tracker's step rows,
-- a step's card in the panel; the tab is "Quests". Only the next stops, not the whole plan to 60.)
--   The Ordered Guide: the stop the guide is on (the planner's steps in its zone, as the tracker lists them, and the
--     zone's quests in your log it doesn't do there, RG.AlsoInLog), then the next stops of the planned order
--     (RG.ListStops: what is handed in, picked up and done at each). Without a planned order: the next zones.
--   Zone Quests: the zone's steps and the quests in your log it doesn't do there.
--   My Quest Log: your quests by zone, the zone you're in first.
-- A click on a step shows its card in the panel; a right-click points the arrow at it.
local NEXT_STOPS = 5
local VERB = { turnin = "Hand in", pickup = "Pick up", doing = "Do" }
-- (a quest from a mob's drop or an object you click: "Loot Shadumbra's Head from Shadumbra", Guide.lua's RG.PickupText)
function QP.stepWords(it)
  return (it.act == "pickup" and RG.PickupText and RG.PickupText(it)) or (VERB[it.act] .. " " .. tostring(it.title))
end

-- a stop's name over its steps: the zone, where it comes in the plan, and how many steps
local function stopHead(n, title, sub, right, here)
  local k = K()
  local T, sz = k.T, k.sz
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "qstop", "qstop")
  if not c.title then
    c.title, c.sub, c.right = c:CreateFontString(nil, "OVERLAY"), c:CreateFontString(nil, "OVERLAY"), c:CreateFontString(nil, "OVERLAY")
    for _, f in ipairs({ c.title, c.sub, c.right }) do f:SetWordWrap(false) end
    c.title:SetJustifyH("LEFT"); c.sub:SetJustifyH("LEFT"); c.right:SetJustifyH("RIGHT")
    c.rule = c:CreateTexture(nil, "BORDER"); c.rule:SetHeight(1)
  end
  RG.UIFontHead(c.title, sz(15)); RG.UIFont(c.sub, sz(11.5)); RG.UIFont(c.right, sz(11.5))
  local tc = here and T.title or T.ink
  c.title:SetWidth(0); c.title:SetText(title or ""); c.title:SetTextColor(tc[1], tc[2], tc[3], 1)
  c.sub:SetWidth(0); c.sub:SetText(sub or ""); c.sub:SetTextColor(T.dim[1], T.dim[2], T.dim[3], 1)
  c.right:SetWidth(0); c.right:SetText(right or ""); c.right:SetTextColor(T.dim[1], T.dim[2], T.dim[3], 1)
  local W = k.width() - 2 * (k.padx or 0)
  local rw = ceil(c.right:GetStringWidth() or 0)
  local tw = min(ceil(c.title:GetStringWidth() or 0), W - rw - 20)
  c.title:SetWidth(max(40, tw))
  c.sub:SetWidth(max(0, W - tw - rw - 34))
  local h = sz(36)
  c.title:ClearAllPoints(); c.title:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 0, sz(7))
  -- (the game has no BASELINE point: the smaller words sit on the title's bottom, a pixel up for their smaller descent)
  c.sub:ClearAllPoints(); c.sub:SetPoint("BOTTOMLEFT", c.title, "BOTTOMRIGHT", 10, 1)
  c.right:ClearAllPoints(); c.right:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, sz(7) + 1)
  c.rule:ClearAllPoints(); c.rule:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 0, 0); c.rule:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, 0)
  c.rule:SetColorTexture(T.line[1], T.line[2], T.line[3], 1)
  r.h = h
  r:Show()
  return n
end

-- one step: a ring, what to do, a few grey words after it, its level in a box at the right. e = { key, text, tag, level,
-- ready, now, wp, card (what the panel shows), tip }
local function stepLine(n, e)
  local k = K()
  local sz = k.sz
  local s = S()
  n = n + 1
  local r = k.getRow(n)
  local picked = s.qpSel == e.key
  local text = (e.now and WHITE or "|cffd6d6d6") .. e.text .. "|r" .. ((e.tag and e.tag ~= "") and (GREY .. "  \194\183  " .. e.tag .. "|r") or "")
  k.setStep(r, "", text, false, nil)
  local W = k.width()
  local px = k.padx or 0
  if e.level and e.level > 0 then
    r.ctl = rawget(r, "ctl") or {}
    local lt, lc = QP.levelOf(e.level, e.ready)
    local b = QP.badge(r, r.ctl, lt, lc, { filled = e.ready, h = sz(17), size = 10.5 })
    b:ClearAllPoints(); b:SetPoint("TOPRIGHT", r, "TOPRIGHT", -px, -sz(5))
    -- (the words stop short of the box)
    local th = k.fitText(r.title, W - (px + 26) - sz(14) - 10 - px - ceil(b:GetWidth() or 0) - sz(8))
    r.h = max(sz(28), (th or sz(14)) + sz(13))
  end
  k.glow(r, picked)
  if picked then s.qpPick = e end
  local wp = e.wp
  r.onClick = function() s.qpSel = e.key; RG.RefreshUINow() end
  r.onRightClick = wp and function() RG.Follow(wp) end or nil
  r.tip = (e.tip or (WHITE .. e.text .. "|r")) .. "\n\n" .. GOLD .. "Click:|r its card in the panel" ..
    (wp and ("\n" .. GOLD .. "Right-click:|r point the arrow at it") or "")
  if s.qpWant and e.id == s.qpWant then
    s.qpSel, s.qpWant, s.qpPick = e.key, nil, e
    k.glow(r, true)
    k.state.reveal = n
  end
  s.qpFirst = s.qpFirst or e
  return n
end

-- a quest's level: the quest log's, else the quest data's
local function qlevel(id, lv)
  if lv and lv > 0 then return lv end
  local d = id and RG.QDATA and RG.QDATA[id]
  return d and d.l or nil
end
local function logOf()
  local t = {}
  for _, q in ipairs(RG.MyQuests and RG.MyQuests() or {}) do if q.id then t[q.id] = q end end
  return t
end

-- the stop the guide (or Zone Quests) is on: the planner's steps in its zone, then your quests it doesn't do there
local function currentStop(n, mode, log)
  local s = S()
  local plan = RG.GuidePlan and RG.GuidePlan() or nil
  local stops = plan and plan.stops or {}
  local okO, o = pcall(RG.Objective or function() end)
  local curStop = okO and o and o.stop or nil
  local zone
  if mode == "zone" then zone = RG.FollowZone and RG.FollowZone() or nil
  else
    zone = RG.ListZone and RG.ListZone() or nil
    if not zone then
      local cur = RG.CurrentRouteEntry and RG.CurrentRouteEntry()
      zone = cur and cur.zone
    end
  end
  zone = zone or (RG.ZoneName and RG.ZoneName()) or "Your zone"
  local here = RG.ZoneName and RG.ZoneIs(RG.ZoneName(), zone)
  local steps = 0
  for _, st in ipairs(stops) do steps = steps + #st.items end
  local sub
  if mode == "zone" then sub = here and "you are here" or "Zone Quests"
  else
    local _, at, total
    if RG.ListState then _, at, total = RG.ListState() end
    sub = (type(at) == "number" and ("stop " .. at .. " of " .. total .. "  \194\183  ") or "") .. (here and "you are here" or "now")
  end
  n = stopHead(n, zone, sub, steps > 0 and (steps .. (steps == 1 and " step" or " steps")) or "", true)
  if #stops == 0 then
    n = n + 1
    local r = K().getRow(n)
    K().setItem(r, nil, nil, GREY .. "Nothing left to do here.|r", "", "", "", nil, nil, true)
    r.iconBorder:Hide(); r.icon:Hide(); r.hl:Hide()
  end
  local first = true
  for si, st in ipairs(stops) do
    local isCur = (curStop and st == curStop) or (not curStop and si == 1)
    for ii, it in ipairs(st.items) do
      local q = it.id and log[it.id]
      local text = RG.PrepStepText(it) .. (it.extra and "|cff9a8a6a  · extra|r" or "")
      local tag = (ii == 1 and st.pd) and RG.FormatYards(floor(st.pd)) or ""
      if ii > 1 and it.act == "doing" and it.title then tag = it.title end
      -- (a quest the guide collects for a dungeon: which, in the dungeon's colour)
      local dv = mode == "guide" and (it.dungeon or (it.id and RG.WeaveQuestVisit and RG.WeaveQuestVisit(it.id)))
      if dv then tag = DUN .. "for " .. dv .. "|r" .. (tag ~= "" and (GREY .. DOT .. tag) or "") end
      -- (an extra: a quest you took that the guide leaves out, done here because it's on the way; RG.TRY.extra)
      local extra = it.extra and " The guide leaves this quest out (it costs more time than it gives), but you have it and this is on the way." or ""
      n = stepLine(n, { key = "c:" .. tostring(it.act) .. ":" .. tostring(it.id) .. ":" .. tostring(it.label or ""), id = it.id, text = text, tag = tag,
        level = qlevel(it.id, q and q.level), ready = it.act == "turnin", now = isCur, wp = st.wp,
        card = { act = it.act, id = it.id, title = it.title, label = it.label, okind = it.okind, q = q, wp = st.wp, zone = zone,
          why = (isCur and (first and "Next on the plan." or "At the stop the plan is on now.") or ("On the plan here, " .. (st.pd and (RG.FormatYards(floor(st.pd)) .. " away") or "in " .. zone) .. ".")) .. extra } })
      first = false
    end
  end
  -- your quests of this zone that the plan doesn't do here
  local rest = RG.AlsoInLog and RG.AlsoInLog(zone, stops, RG.MyQuests and RG.MyQuests() or {}, mode) or {}
  if #rest > 0 then
    n = n + 1
    local r = K().getRow(n)
    K().setItem(r, nil, nil, GOLD .. "Also in your log|r", "", GREY .. #rest .. "|r", "", nil, nil, true)
    r.iconBorder:Hide(); r.icon:Hide(); r.hl:Hide()
    for _, e in ipairs(rest) do
      local q = e.q
      n = stepLine(n, { key = "a:" .. tostring(q.id or q.title), id = q.id, text = q.title, tag = e.why, level = q.level, ready = q.complete, wp = q.wp,
        card = { act = q.complete and "turnin" or "doing", id = q.id, title = q.title, q = q, wp = q.wp, zone = zone, why = e.plan or ("Not on the plan here now: " .. tostring(e.why) .. ".") } })
    end
  end
  -- the way there, when it's somewhere else
  if not here and RG.TravelSummary then
    local tip = RG.TravelSummary(zone)
    if tip then
      n = n + 1
      local r = K().getRow(n)
      K().setItem(r, nil, nil, GOLD .. "Getting there:|r " .. tip, "", "", "", nil, nil, true)
      r.iconBorder:Hide(); r.icon:Hide(); r.hl:Hide()
    end
  end
  return n, zone
end

-- the next stops of the planned order (RG.ListStops), or without one the next zones
local function nextStops(n, log)
  local list = RG.ListStops and RG.ListStops(NEXT_STOPS)
  local lvl = UnitLevel("player") or 1
  if list then
    local mineAt = {}
    for _, st in ipairs(list) do
      local c = 0
      for _, it in ipairs(st.items) do if it.mine and it.act == "turnin" then c = c + 1 end end
      mineAt[st] = c
    end
    for _, st in ipairs(list) do
      local sub = "stop " .. st.at .. "  \194\183  " .. ((st.level and st.level > lvl) and ("at level " .. st.level) or "next")
      local right = #st.items > 0 and (#st.items .. (#st.items == 1 and " step" or " steps")) or "on the way"
      n = stopHead(n, st.zone, sub, right, false)
      local where = st.zone .. ((st.level and st.level > lvl) and (" at " .. st.level) or "")
      for _, it in ipairs(st.items) do
        local q = log[it.id]
        local tag = it.mine and "your log" or (it.why and ("to " .. it.why)) or ""
        local why
        if it.act == "turnin" and it.mine then
          local more = (mineAt[st] or 1) - 1
          why = "In your log. The plan hands it in at its " .. where .. " stop" .. (more > 0 and (", with " .. more .. " more of yours") or "") .. "."
        elseif it.act == "turnin" then why = "The plan picks it up at an earlier stop and hands it in here, " .. where .. "."
        elseif it.act == "pickup" then why = "The plan picks it up here, " .. where .. (it.why and (", and hands it in in " .. it.why) or "") .. "."
        else why = "Its objectives are here: the plan does it at this stop, " .. where .. "." end
        n = stepLine(n, { key = "s" .. st.at .. ":" .. it.act .. ":" .. tostring(it.id), id = it.id, text = QP.stepWords(it), tag = tag,
          level = qlevel(it.id, it.level), ready = it.act == "turnin" and q and q.complete, wp = it.wp or (q and q.wp),
          card = { act = it.act, id = it.id, title = it.title, q = q, wp = it.wp or (q and q.wp), zone = st.zone, why = why } })
      end
    end
    return n
  end
  -- (no planned order: the guide's next zones, as the tracker's Coming up names them)
  for _, o in ipairs(RG.NextZones and RG.NextZones(RG.CurrentRouteEntry and RG.CurrentRouteEntry() or nil, 3) or {}) do
    n = stopHead(n, o.r.zone, RG.NextZoneLevels and RG.NextZoneLevels(o) or "", "", false)
  end
  return n
end

-- your quest log by zone, the zone you're in first, then the nearest (the tracker's order)
local function groups()
  local here = RG.ZoneName and RG.ZoneName()
  local list, byZone = {}, {}
  for _, q in ipairs(RG.MyQuests and RG.MyQuests() or {}) do
    local z = q.zone or "Other"
    local g = byZone[z]
    if not g then g = { zone = z, list = {}, ready = 0, here = z == here, minLevel = 99 }; byZone[z] = g; list[#list + 1] = g end
    g.list[#g.list + 1] = q
    if q.dist and (not g.dist or q.dist < g.dist) then g.dist = q.dist end
    if q.complete then g.ready = g.ready + 1 end
    g.minLevel = min(g.minLevel, q.level or 99)
  end
  table.sort(list, function(a, b)
    if a.here ~= b.here then return a.here end
    if (a.dist ~= nil) ~= (b.dist ~= nil) then return a.dist ~= nil end
    if a.dist and b.dist and a.dist ~= b.dist then return a.dist < b.dist end
    if a.minLevel ~= b.minLevel then return a.minLevel < b.minLevel end
    return a.zone < b.zone
  end)
  return list
end
local function renderLog(n)
  local gs = groups()
  if #gs == 0 then
    n = n + 1
    local r = K().getRow(n)
    K().setItem(r, nil, nil, WHITE .. "No quests in your log|r", "", "", "", nil, nil, true)
    r.iconBorder:Hide(); r.icon:Hide(); r.hl:Hide()
  end
  for _, g in ipairs(gs) do
    n = stopHead(n, g.zone, g.here and "you are here" or "", #g.list .. (#g.list == 1 and " quest" or " quests") .. (g.ready > 0 and ("  \194\183  " .. g.ready .. " ready") or ""), g.here)
    for _, q in ipairs(g.list) do
      local tag
      if q.complete then tag = (q.label and q.label ~= "" and q.label ~= q.title) and ("to " .. q.label) or "ready"
      elseif q.failed then tag = RED .. "failed|r"
      else
        local parts = {}
        for _, o in ipairs(q.objs or {}) do if not o.finished and type(o.text) == "string" and o.text ~= "" then parts[#parts + 1] = o.text end end
        tag = parts[1] and (parts[1] .. (#parts > 1 and (" +" .. (#parts - 1)) or "")) or ""
      end
      n = stepLine(n, { key = "l:" .. tostring(q.id or q.title), id = q.id, text = (q.complete and "Hand in " or "") .. q.title, tag = tag,
        level = q.level, ready = q.complete, now = g.here, wp = q.wp,
        card = { act = q.complete and "turnin" or "doing", id = q.id, title = q.title, q = q, wp = q.wp, zone = g.zone,
          why = q.dist and (RG.FormatYards(floor(q.dist)) .. " away.") or nil } })
    end
  end
  -- your own goals (/wp goto): listed while you have any
  local k = K()
  local goals = RG.db.goals or {}
  if #goals > 0 then
    n = n + 1; k.setHeader(k.getRow(n), "Your own goals" .. DOT .. #goals)
    for i, g in ipairs(goals) do
      n = n + 1
      local r = k.getRow(n)
      k.setItem(r, nil, nil, WHITE .. tostring(g[4]) .. "|r", string.format("%.1f, %.1f", g[2], g[3]), i == 1 and (GOLD .. "Heading here|r") or "", "", nil, nil, true)
      rowBadge(r, tostring(i), GOLDC, { filled = i == 1 })
      r.onClick = function() RG.Follow(g) end
      r.onRightClick = function() RG.RemoveGoal(i) end
      r.tip = "Click for the arrow. Right-click removes this goal."
    end
  end
  return n
end

-- the leveling pace, last and folded until you ask: how long this level and the ones before it took
local function pace(n)
  local k = K()
  local lvl = UnitLevel("player") or 1
  if not RG.Pace or lvl >= (RG.MAX_LEVEL or 60) or (RG.IsAlt and RG.IsAlt()) then return n end
  local open
  n, open = k.fold(n, "routeFold", "pace", "Leveling pace", true)
  if not open then return n end
  local T = k.T
  local now, last, avg = RG.Pace()
  local eta
  if RG.XPRate then eta = select(2, RG.XPRate()) end
  n = n + 1
  local pr = k.getRow(n)
  k.setItem(pr, nil, nil, WHITE .. "Level " .. lvl .. "|r" .. GREY .. "   " .. RG.FormatDuration(now) .. " so far" .. (eta and (DOT .. "next level in about " .. (RG.FormatETA(eta) or "?")) or "") .. "|r",
    last and (GREY .. "Last level " .. RG.FormatDuration(last) .. DOT .. "average of last 5: " .. RG.FormatDuration(avg) .. "|r") or (GREY .. "Times for earlier levels appear after your next level-up|r"),
    "", "", nil, nil, true)
  pr.iconBorder:Hide(); pr.icon:Hide(); pr.hl:Hide()
  local t = RG.db.levelTime or {}
  local maxT = 1
  for l = max(1, lvl - 12), lvl do if t[l] and t[l] > maxT then maxT = t[l] end end
  for l = lvl, max(1, lvl - 12), -1 do
    if t[l] then
      n = n + 1
      k.setBar(k.getRow(n), "Level " .. l .. (l == lvl and "  (now)" or ""), t[l], maxT, l == lvl and T.gold or T.goldDim, RG.FormatDuration(t[l]))
    end
  end
  return n
end

-- ---------------------------------------------------------------------------------------------------------------------
-- The plan as a level ruler (the user's pick J-B, 2026-12-21; PlanView.lua)
-- ---------------------------------------------------------------------------------------------------------------------
-- Ten levels across, the planned order's stops as blocks in rows from the level the plan comes to each to the next
-- one's, the dungeons as purple marks at their levels, a gold line at your level and a dashed one at the level the plan
-- came to the stop it's on. < and > page ten levels; a click on a stop lists its steps under the ruler.
local SPAN = 10
local DUNC = { 0.71, 0.55, 1 }
local function pool(c, key, make)
  c[key] = c[key] or {}
  local list, i = c[key], 0
  return function()
    i = i + 1
    local f = list[i]
    if not f then f = make(); list[i] = f; c.items[#c.items + 1] = f end
    f:Show()
    return f
  end
end
local function ruler(n)
  local L = RG.ZONE_LIST
  local w = RG.PlanWhere and RG.PlanWhere()
  if not (L and w) then return n end
  local k = K()
  local T, sz = k.T, k.sz
  local s = S()
  local lvl = UnitLevel("player") or 1
  local maxL = RG.MAX_LEVEL or 60
  local from = s.qpRulerFrom or max(1, min(lvl - 2, maxL - SPAN))
  from = max(1, min(from, maxL - SPAN))
  local to = from + SPAN
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "qruler", "qruler")
  local W = k.width() - 2 * (k.padx or 0)
  local edge = sz(20)
  local span = W - 2 * edge
  local function xOf(l) return edge + (l - from) / SPAN * span end
  -- (the frames: made once, each kept in the row's container and hidden by it between draws)
  local fs = pool(c, "fsP", function() local f = c:CreateFontString(nil, "OVERLAY"); f:SetWordWrap(false); return f end)
  local tex = pool(c, "texP", function() return c:CreateTexture(nil, "ARTWORK") end)
  local btn = pool(c, "btnP", function()
    local b = CreateFrame("Button", nil, c)
    b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
    -- (the box is b.bg with its four edges; the button itself can be wider, to take clicks on a name beside the box)
    b.e = {}
    for i = 1, 4 do b.e[i] = b:CreateTexture(nil, "BORDER") end
    b.e[1]:SetPoint("TOPLEFT", b.bg); b.e[1]:SetPoint("TOPRIGHT", b.bg); b.e[1]:SetHeight(1)
    b.e[2]:SetPoint("BOTTOMLEFT", b.bg); b.e[2]:SetPoint("BOTTOMRIGHT", b.bg); b.e[2]:SetHeight(1)
    b.e[3]:SetPoint("TOPLEFT", b.bg); b.e[3]:SetPoint("BOTTOMLEFT", b.bg); b.e[3]:SetWidth(1)
    b.e[4]:SetPoint("TOPRIGHT", b.bg); b.e[4]:SetPoint("BOTTOMRIGHT", b.bg); b.e[4]:SetWidth(1)
    b.t = b:CreateFontString(nil, "OVERLAY"); b.t:SetWordWrap(false); b.t:SetJustifyH("LEFT")
    b:RegisterForClicks("LeftButtonUp")
    b:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
    b:SetScript("OnEnter", function(self)
      if self.tip then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show() end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
  end)
  local function paint(b, bg, ed, a)
    b.bg:SetColorTexture(bg[1], bg[2], bg[3], a or 1)
    for i = 1, 4 do b.e[i]:SetColorTexture(ed[1], ed[2], ed[3], 1) end
  end
  local top = sz(18)
  -- the scale: each level's number over a tick
  for l = from, to do
    local x = xOf(l)
    local t = tex(); t:SetColorTexture(T.line[1], T.line[2], T.line[3], 1); t:SetSize(1, sz(5))
    t:ClearAllPoints(); t:SetPoint("TOPLEFT", c, "TOPLEFT", x, -top + sz(4))
    local f = fs(); RG.UIFont(f, sz(10)); f:SetText(tostring(l))
    local tc = l == lvl and T.title or T.mute
    f:SetTextColor(tc[1], tc[2], tc[3], 1)
    f:ClearAllPoints(); f:SetPoint("BOTTOM", c, "TOPLEFT", x, -top + sz(2))
  end
  -- the stops in the levels shown. Stops the plan comes to at one level share that level's width (up to the next stop's
  -- level), in order, so no two boxes cover the same levels; a box too narrow for its name has the name beside it, and
  -- each box (with its name) goes in the first row it fits in, as many rows as it takes (the 50s have up to nine stops
  -- at a level)
  local laneH, gap = sz(18), sz(2)
  local laneEnd, lanes = {}, 1
  local i = 1
  while i <= #L do
    local a = L.level[i] or 1
    local j = i
    while j < #L and (L.level[j + 1] or a) <= a do j = j + 1 end
    local e = L.level[j + 1] or (a + 1)
    if e <= a then e = a + 1 end
    local k = j - i + 1
    for q = 0, k - 1 do
      local s0, s1 = a + q * (e - a) / k, a + (q + 1) * (e - a) / k
      if s1 > from and s0 < to then
        local si = i + q
        local b = btn(); b:SetAlpha(1)
        local past, cur = si < w.at, si == w.at
        local picked = s.qpStop == si
        if cur then paint(b, T.gold, T.title, 0.22)
        elseif past then paint(b, T.line, T.line, 0.6)
        else paint(b, T.panel, picked and T.title or T.edge, 1) end
        RG.UIFontSemi(b.t, sz(10.5))
        local tc = (cur and T.title) or (past and T.mute) or T.ink
        b.t:SetTextColor(tc[1], tc[2], tc[3], 1)
        b.t:SetText(L[si])
        local tw = (b.t.GetUnboundedStringWidth or b.t.GetStringWidth)(b.t) or 0
        local x0, x1 = xOf(max(s0, from)) + 1, xOf(min(s1, to)) - 1
        if x1 - x0 < sz(4) then x1 = x0 + sz(4) end
        -- (the name: inside the box, else right of it, else left of it if the right runs off the ruler)
        local side, h0, h1 = "in", x0, x1
        if tw + sz(8) > x1 - x0 then
          if x1 + sz(3) + tw <= W - sz(18) or x0 - sz(3) - tw < sz(18) then side, h1 = "right", x1 + sz(3) + tw
          else side, h0 = "left", x0 - sz(3) - tw end
        end
        local lane = #laneEnd + 1
        for r2 = 1, #laneEnd do if laneEnd[r2] <= h0 - sz(5) then lane = r2 break end end
        laneEnd[lane] = h1
        lanes = max(lanes, lane)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", c, "TOPLEFT", h0, -(top + sz(6) + (lane - 1) * (laneH + gap)))
        b:SetSize(h1 - h0, laneH)
        b.bg:ClearAllPoints(); b.bg:SetPoint("TOPLEFT", b, "TOPLEFT", x0 - h0, 0); b.bg:SetSize(x1 - x0, laneH)
        b.t:ClearAllPoints()
        if side == "in" then b.t:SetPoint("LEFT", b.bg, "LEFT", 4, 0); b.t:SetPoint("RIGHT", b.bg, "RIGHT", -2, 0)
        elseif side == "right" then b.t:SetPoint("LEFT", b.bg, "RIGHT", sz(3), 0)
        else b.t:SetPoint("RIGHT", b.bg, "LEFT", -sz(3), 0) end
        b.tip = WHITE .. L[si] .. "|r\nStop " .. si .. " of " .. #L .. ", at level " .. tostring(L.level[si]) .. "\n" ..
          GREY .. (cur and "The stop the guide is on." or (past and "Done: the guide has been past it." or "Coming up.")) .. "|r\n\n" .. GOLD .. "Click:|r its steps under the ruler"
        b.fn = function() s.qpStop = (s.qpStop == si or cur) and nil or si; RG.RefreshUINow() end
      end
    end
    i = j + 1
  end
  local lanesBottom = top + sz(6) + lanes * (laneH + gap)
  -- the dungeons, at their levels (one run or skipped: dim)
  -- (two at one level, or names that would run into each other: the later one goes a row down)
  local dy = lanesBottom + sz(4)
  local dunEnd, dunRows = {}, 1
  for _, v in ipairs(RG.WeaveVisits and RG.WeaveOn and RG.WeaveOn() and RG.WeaveVisits() or {}) do
    local st = RG.WeaveStanding(v)
    local at = st and st.from or v.at
    if st and not st.skipped and at >= from and at <= to then
      local x = xOf(at)
      local f = fs(); RG.UIFontSemi(f, sz(10)); f:SetText(RG.DungeonShort(RG.WeaveName(v)) .. (st.ran and " (run)" or ""))
      f:SetTextColor(DUNC[1], DUNC[2], DUNC[3], st.ran and 0.5 or 1)
      local tw = (f.GetUnboundedStringWidth or f.GetStringWidth)(f) or 0
      local x0, x1 = x - sz(5), x + sz(5) + 3 + tw
      local row = #dunEnd + 1
      for r2 = 1, #dunEnd do if dunEnd[r2] <= x0 - sz(4) then row = r2 break end end
      dunEnd[row] = x1
      dunRows = max(dunRows, row)
      local d = tex(); d:SetTexture("Interface\\AddOns\\Waypath\\Media\\Disc"); d:SetSize(sz(9), sz(9))
      d:SetVertexColor(DUNC[1], DUNC[2], DUNC[3], st.ran and 0.35 or 1)
      if d.SetRotation then d:SetRotation(0) end
      d:ClearAllPoints(); d:SetPoint("CENTER", c, "TOPLEFT", x, -(dy + sz(5) + (row - 1) * sz(13)))
      f:ClearAllPoints(); f:SetPoint("LEFT", d, "RIGHT", 3, 0)
    end
  end
  local bottom = dy + sz(14) + (dunRows - 1) * sz(13)
  -- you (a solid gold line, at your level and how far into it you are) and the plan (dashed, the level it came to the
  -- stop it's on)
  local function vline(x, col, dashed, label)
    if x < edge - 1 or x > W - edge + 1 then return end
    local h = bottom - top
    if dashed then
      local seg = sz(4)
      for yy = 0, h - seg, seg * 2 do
        local t = tex(); t:SetColorTexture(col[1], col[2], col[3], 0.8); t:SetSize(1, seg)
        t:ClearAllPoints(); t:SetPoint("TOPLEFT", c, "TOPLEFT", x, -(top + yy))
      end
    else
      local t = tex(); t:SetColorTexture(col[1], col[2], col[3], 0.95); t:SetSize(2, h)
      t:ClearAllPoints(); t:SetPoint("TOPLEFT", c, "TOPLEFT", x - 1, -top)
    end
    local f = fs(); RG.UIFontSemi(f, sz(10)); f:SetText(label); f:SetTextColor(col[1], col[2], col[3], 1)
    f:ClearAllPoints(); f:SetPoint("TOP", c, "TOPLEFT", x, -(bottom + sz(2)))
    return f
  end
  local xp, xpMax = UnitXP and UnitXP("player") or 0, UnitXPMax and UnitXPMax("player") or 0
  local frac = (xpMax and xpMax > 0) and min(0.99, xp / xpMax) or 0
  local youF = vline(xOf(lvl + frac), T.title, false, "you " .. lvl)
  if w.plan and w.plan ~= lvl then
    local pf = vline(xOf(w.plan), T.dim, true, "plan " .. w.plan)
    -- (the two words apart when the lines are close)
    if pf and youF and math.abs(xOf(lvl + frac) - xOf(w.plan)) < sz(44) then
      pf:ClearAllPoints(); pf:SetPoint("TOPRIGHT", c, "TOPLEFT", xOf(w.plan) - 2, -(bottom + sz(2)))
      youF:ClearAllPoints(); youF:SetPoint("TOPLEFT", c, "TOPLEFT", xOf(lvl + frac) + 2, -(bottom + sz(2)))
    end
  end
  -- < and >: ten levels back or on
  local function pager(text, dx, x, anchor)
    local b = btn(); paint(b, T.raised, T.edge, 1)
    RG.UIFontSemi(b.t, sz(12)); b.t:SetText(text); b.t:SetTextColor(T.subT[1], T.subT[2], T.subT[3], 1)
    b.t:ClearAllPoints(); b.t:SetPoint("CENTER", 0, 0)
    b:SetSize(sz(16), laneH)
    b:ClearAllPoints(); b:SetPoint(anchor, c, "TOPLEFT", x, -(top + sz(6)))
    b.bg:ClearAllPoints(); b.bg:SetAllPoints(b)
    local off = (dx < 0 and from <= 1) or (dx > 0 and to >= maxL)
    b:SetAlpha(off and 0.35 or 1)
    b.tip = dx < 0 and "Levels " .. max(1, from - SPAN) .. "-" .. max(1, from - SPAN) + SPAN or "Levels " .. min(maxL - SPAN, from + SPAN) .. "-" .. min(maxL, to + SPAN)
    b.fn = not off and function() s.qpRulerFrom = from + dx; RG.RefreshUINow() end or nil
  end
  pager("<", -SPAN, 0, "TOPLEFT")
  pager(">", SPAN, W, "TOPRIGHT")
  r.h = bottom + sz(20)
  r:Show()
  return n
end
-- A stop picked on the ruler that isn't the one the guide is on: its steps, as the plan has them there
local function pickedStop(n, log)
  local s = S()
  local L, at = RG.ZONE_LIST, RG.db.listAt or 1
  local i = s.qpStop
  if not (L and i and L[i]) or i == at then s.qpStop = nil return n, false end
  if i < at then
    n = stopHead(n, L[i], "stop " .. i .. DOT .. "at level " .. tostring(L.level[i]), "done", false)
    n = n + 1
    local r = K().getRow(n)
    K().setItem(r, nil, nil, GREY .. "The guide has been past this stop.|r", "", "", "", nil, nil, true)
    r.iconBorder:Hide(); r.icon:Hide(); r.hl:Hide()
    return n, true
  end
  local list = RG.ListStops and RG.ListStops(i - at) or {}
  local st = list[#list]
  if not (st and st.at == i) then return n, false end
  local lvl = UnitLevel("player") or 1
  n = stopHead(n, st.zone, "stop " .. i .. DOT .. ((st.level and st.level > lvl) and ("at level " .. st.level) or "next"),
    #st.items > 0 and (#st.items .. (#st.items == 1 and " step" or " steps")) or "on the way", false)
  for _, it in ipairs(st.items) do
    local q = log[it.id]
    local dv = RG.WeaveQuestVisit and RG.WeaveQuestVisit(it.id)
    n = stepLine(n, { key = "s" .. st.at .. ":" .. it.act .. ":" .. tostring(it.id), id = it.id, text = QP.stepWords(it),
      tag = dv and (DUN .. "for " .. dv .. "|r") or (it.mine and "your log" or (it.why and ("to " .. it.why)) or ""),
      level = qlevel(it.id, it.level), ready = it.act == "turnin" and q and q.complete, wp = it.wp or (q and q.wp),
      card = { act = it.act, id = it.id, title = it.title, q = q, wp = it.wp or (q and q.wp), zone = st.zone, why = "On the plan at stop " .. i .. ", " .. st.zone .. "." } })
  end
  n = n + 1
  local r = K().getRow(n)
  K().setItem(r, nil, nil, GOLD .. "Back to the stop the guide is on|r", "", "", "", nil, nil, true)
  r.iconBorder:Hide(); r.icon:Hide()
  r.onClick = function() s.qpStop = nil; RG.RefreshUINow() end
  return n, true
end

--- The page under the three buttons, for the tracker's mode. n: the rows so far; returns the new count.
function QP.render(n)
  local s = S()
  local mode = RG.RouteMode and RG.RouteMode() or "guide"
  s.qpPick, s.qpFirst = nil, nil
  local log = logOf()
  local plan = mode == "guide" and RG.PlanWhere and RG.PlanWhere()
  if mode == "log" then n = renderLog(n)
  elseif plan then
    -- (the Ordered Guide on its planned order: the ruler, then the stop picked on it or the one the guide is on, then
    -- the next stops folded away: the ruler has them)
    n = ruler(n)
    local shown
    n, shown = pickedStop(n, log)
    if not shown then n = currentStop(n, mode, log) end
    local open
    n, open = K().fold(n, "routeFold", "nextstops", "The next stops, step by step", true)
    if open then n = nextStops(n, log) end
    n = pace(n)
  else
    n = currentStop(n, mode, log)
    if mode == "guide" then n = nextStops(n, log); n = pace(n) end
  end
  -- (the step picked, while it's on the page; else the first: the one the plan does next. On the planned order, the
  -- panel shows the plan itself until a step is picked)
  if plan and not s.qpPick then s.qpSel = "plan"
  elseif not s.qpPick then s.qpPick = s.qpFirst; if s.qpFirst then s.qpSel = s.qpFirst.key end end
  s.qpWant = nil
  if RG.PrepForget then RG.PrepForget() end
  return n
end

-- ---------------------------------------------------------------------------------------------------------------------
-- The panel: the step's card
-- ---------------------------------------------------------------------------------------------------------------------
-- who to show: the one who takes it for a hand-in, the one who gives it for a pick-up, the creature of its first
-- objective for one to do (else whoever gives it)
local function cardModel(c)
  local d = c.id and RG.QDATA and RG.QDATA[c.id]
  if not d then return nil end
  local function npc(p) return p and tonumber(p[5]) end
  if c.act == "turnin" then return npc(d.e) and { npc = npc(d.e) } end
  if c.act == "pickup" then return npc(d.s) and { npc = npc(d.s) } end
  for _, o in ipairs(d.o or {}) do
    local ids = o[5]
    if (o[1] == "k" or o[1] == "i" or o[1] == "t") and type(ids) == "table" and tonumber(ids[1]) then return { npc = tonumber(ids[1]) } end
  end
  return npc(d.s) and { npc = npc(d.s) } or nil
end
-- The panel on the planned order with no step picked (J-B): where you are, the next dungeons, the stops after this one
local function planPanel()
  local w = RG.PlanWhere and RG.PlanWhere()
  if not w then return nil end
  local spec = { iconText = tostring(w.at), iconTextColor = GOLDC, title = w.zone,
    sub = "Stop " .. w.at .. " of " .. w.total .. DOT .. "plan " .. tostring(w.plan) .. ", you " .. w.you }
  if w.all > 0 then spec.bar = { w.done, w.all, w.done .. " of " .. w.all .. " steps" } end
  local lines = {}
  for _, m in ipairs(RG.PlanMilestones and RG.PlanMilestones(3) or {}) do
    local have, all = RG.PlanMilestoneCount(m)
    lines[#lines + 1] = { text = DUN .. m.name .. "|r" .. GREY .. DOT .. "level " .. m.at .. "|r\n" .. RG.PlanMilestoneText(m), dot = m.st.phase and "disc" or "ring",
      right = all > 0 and (have .. "/" .. all) or nil,
      tip = DUN .. m.name .. "|r\nAbout " .. tostring(m.mins) .. " minutes inside with a group.\n\n" .. GOLD .. "Click:|r its page in Journey > Dungeons",
      fn = function() if RG.ShowDungeon then RG.ShowDungeon(m.visit[1]) end end }
  end
  if #lines > 0 then spec.label, spec.lines = "Next dungeons", lines
  else spec.label, spec.lines = "Next dungeons", { { text = GREY .. "None coming up on the plan.|r" } } end
  local L, nxt = RG.ZONE_LIST, {}
  for i = w.at + 1, math.min(#L, w.at + 4) do
    nxt[#nxt + 1] = { text = WHITE .. L[i] .. "|r" .. GREY .. DOT .. "level " .. tostring(L.level[i]) .. "|r", dot = "ring", dotDim = true,
      fn = function() S().qpStop = i; RG.RefreshUINow() end, tip = GOLD .. "Click:|r its steps" }
  end
  if #nxt > 0 then spec.label2, spec.lines2 = "Then", nxt end
  return spec
end
function QP.panel()
  local s0 = S()
  if s0.qpSel == "plan" and not s0.qpPick then
    local p = planPanel()
    if p then return p end
  end
  local e = s0.qpPick
  if not e then
    local mode = RG.RouteMode and RG.RouteMode() or "guide"
    return { iconText = "-", iconTextColor = GOLDC, title = RG.ModeName and RG.ModeName(mode) or "Quests", sub = mode == "log" and "No quests in your log" or "Nothing to do here right now" }
  end
  local c = e.card or {}
  local d = c.id and RG.QDATA and RG.QDATA[c.id]
  local q = c.q
  local spec = { titleFont = "body", title = c.title or e.text }
  spec.iconText, spec.iconTextColor = QP.levelOf(e.level, e.ready)
  spec.iconFilled = e.ready or nil
  -- what to do and with whom: "Hand in to Gordon Wendham · Undercity"
  local who
  if c.act == "turnin" then who = d and d.e and d.e[4]
  elseif c.act == "pickup" then who = d and d.s and d.s[4] end
  local verb = c.act == "turnin" and "Hand in" or (c.act == "pickup" and "Pick up") or (q and "In your log" or "Do")
  spec.sub = verb .. (who and ((c.act == "turnin" and " to " or " from ") .. who) or "") .. (c.zone and (DOT .. c.zone) or "")
  -- (no giver: "Kill Shadumbra and loot it: it starts the quest · Ashenvale")
  local own = c.act == "pickup" and not who and RG.PickupLine and RG.PickupLine(c.id, nil, c.title)
  if own then spec.sub = own .. (c.zone and (DOT .. c.zone) or "") end
  spec.model = cardModel(c)
  -- the objectives: the quest log's while it's in yours, else the quest data's
  local lines = {}
  if q then
    for _, o in ipairs(q.objs or {}) do
      local done = (o.finished or q.complete) and true or false
      if type(o.text) == "string" and o.text ~= "" then lines[#lines + 1] = { text = done and (GREY .. o.text .. "|r") or o.text, dot = done and "disc" or "ring", dotDim = done } end
    end
    if q.complete then table.insert(lines, 1, { text = GREEN .. "Ready to hand in|r", dot = "disc" }) end
  elseif d then
    for _, o in ipairs(d.o or {}) do
      if type(o[2]) == "string" and o[2] ~= "" then lines[#lines + 1] = { text = o[2], dot = "ring" } end
    end
  end
  if #lines > 0 then spec.label, spec.lines = "Objectives", lines end
  if c.why then spec.label2, spec.lines2 = "Why here", { { text = GREY .. c.why .. "|r" } } end
  if not spec.label and spec.label2 then spec.label, spec.lines, spec.label2, spec.lines2 = spec.label2, spec.lines2, nil, nil end
  return spec
end
-- the plan's buttons (J-B): catch up, see what goes, skip the rest of the stop, undo
local function planActions()
  local w = RG.PlanWhere and RG.PlanWhere()
  if not w then return nil end
  local sp = RG.CatchUpSplit and RG.CatchUpSplit()
  local drops = sp and #sp.drop or 0
  local u = RG.PlanUndoable and RG.PlanUndoable()
  local acts = {
    { "Catch up", function() RG.CatchUp() end,
      drops > 0 and ("Leave out " .. drops .. " of " .. w.zone .. "'s quests and keep " .. #sp.keep .. ": what stays is what's needed later, a dungeon's quests, class quests, hand-ins and quests that lead on to a later stop.") or "Nothing here a catch up would leave out.", off = drops == 0 },
    { "See what goes", function() RG.CatchUpMenu() end, "The quests a catch up leaves out, and the ones it keeps.", off = drops == 0 },
    { "Skip the rest of " .. w.zone, function() RG.SkipRestOfStop() end, "On to the next zone of the plan now. /wp undo brings it back." },
  }
  if u then acts[#acts + 1] = { "Undo", function() RG.PlanUndo() end, "Undo the last catch up or skip." } end
  return acts
end
function QP.actions()
  local s0 = S()
  if s0.qpSel == "plan" and not s0.qpPick then
    local a = planActions()
    if a then return a end
  end
  local e = s0.qpPick
  if not e then return nil end
  local c = e.card or {}
  local wp = c.wp or e.wp
  local acts = {
    { "Follow the arrow", function() if wp then RG.Follow(wp) end end, wp and ("To " .. tostring(wp[4] or c.title) .. ".") or "No place known for this step yet.", off = not wp },
  }
  if c.q then acts[#acts + 1] = { "Open in quest log", function() RG.OpenQuest(c.q.title, c.q.id) end } end
  if RG.RouteMode and RG.RouteMode() == "guide" and RG.PlanWhere and RG.PlanWhere() then
    acts[#acts + 1] = { "Back to the plan", function() s0.qpSel, s0.qpPick = "plan", nil; RG.RefreshUINow() end, "Where you are, the next dungeons, catch up." }
  end
  return acts
end

--- The tracker's "Also in your log": a quest's row opens Journey > Quests on it (the panel shows its card).
function RG.ShowQuestInPlan(id)
  if not id then return end
  S().qpWant = id
  RG.ShowTab("route")
  RG.RefreshUINow()
end
