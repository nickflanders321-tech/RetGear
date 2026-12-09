-- Waypath+ Questing page (Journey > Questing). Its three buttons are what the tracker follows (the Ordered Guide, Zone
-- Quests, My Quest Log): the lit one is the tracker's, and a click switches the tracker, and brings it back on screen
-- if it was hidden or folded. The page under them is that guide's overview, what the small tracker has no room for:
-- the route zone by zone and the zones as cards to pick one (UI.lua's renderRoute, UIPages.lua's zone cards), and, here,
-- your quest log zone by zone with the quest you pick in the panel.
-- (The page had three views of its own, picked apart from the tracker's, with every step of every zone, a strip saying
-- where you're heading and a browser of the trip's stops: a second tracker that showed less than the first and didn't
-- match it. The user's call, 2026-12-05.)
-- UI.lua's renderRoute, SHOWCASE.route and ACTIONS.route call these.
local _, RG = ...
local QP = {}
RG.QuestPage = QP

local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY
local WHITE, RED = "|cffffffff", "|cffff6060"
local GREENC = { 0.56, 0.9, 0.6 }
local DOT = "  \194\183  "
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
-- The Ordered Guide: the route, a line a zone
-- ---------------------------------------------------------------------------------------------------------------------
-- A line says, left to right: the entry's levels in a box (gold a zone, purple a dungeon, blue a travel tip; filled for
-- the one the tracker follows), its name over where its town or its door is, and at the right what to do about it now
-- (You are here, Grab the flight path, Collect quests now) over how far it is: a bar and "5 / 52" steps for a zone,
-- "3 quests left" for a dungeon. The zones for your level stand first and the dungeons for it in a group of their own
-- under them: at 60 nine of the twelve lines under Now were dungeons, each saying "Go now" and "Head over at level 50",
-- with a map or a key before every one (the user's screenshot of 2026-12-05: "there has to be a better way to depict
-- this information"). The groups fold, and remember it (RG.db.routeFold).
-- UI.lua's renderRoute works the entries out ({ r, key, steps, doneN, done, where, dq, dqDone, pending, upNext }).

--- an entry's levels for its box, and the box's colour: "52-60"; a dungeon's start at the level you head over
function QP.rangeOf(e)
  local r = e.r
  local from, to = r.from, r.to
  if e.dq and e.dq.go and e.dq.go <= to then from = e.dq.go end
  local text = (r.kind == "travel" or from == to) and tostring(from) or (from .. "-" .. to)
  return text, (r.kind == "dungeon" and PURPLEC) or (r.kind == "travel" and BLUEC) or GOLDC
end
-- how many of a dungeon's quests are still to do (the ones you skipped aside)
local function questsLeft(name)
  if not RG.PrepPlan then return nil end
  local ok, plan = pcall(RG.PrepPlan, name)
  if not (ok and plan) then return nil end
  return (plan.total or 0) - (plan.skipped or 0)
end

local function routeRow(n, e, lvl, focus)
  local k = K()
  local T, sz = k.T, k.sz
  local r0 = e.r
  local now, travel = e.where == "now", r0.kind == "travel"
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "route", "route")
  if not c.title then
    c.title, c.sub = c:CreateFontString(nil, "OVERLAY"), c:CreateFontString(nil, "OVERLAY")
    c.status, c.count = c:CreateFontString(nil, "OVERLAY"), c:CreateFontString(nil, "OVERLAY")
    for _, f in ipairs({ c.title, c.sub }) do f:SetJustifyH("LEFT"); f:SetJustifyV("TOP") end
    for _, f in ipairs({ c.status, c.count }) do f:SetJustifyH("RIGHT"); f:SetWordWrap(false) end
    c.barBg = c:CreateTexture(nil, "ARTWORK"); c.barBg:SetTexture(WHITE8)
    c.barFill = c:CreateTexture(nil, "OVERLAY"); c.barFill:SetTexture(WHITE8)
    c.rule = c:CreateTexture(nil, "BORDER"); c.rule:SetHeight(1); c.rule:SetPoint("TOPLEFT", 0, 0); c.rule:SetPoint("TOPRIGHT", 0, 0)
  end

  -- what to do about it now (the right, top), and what the tooltip adds: the zone's notes, what to gather, its flight paths
  local about = {}
  if not travel and r0.notes and r0.notes ~= "" then about[#about + 1] = r0.notes end
  local gather = not e.done and RG.GatherHere and RG.GatherHere(r0.zone)
  if gather then about[#about + 1] = gather end
  local status, scol = "", T.dim
  if e.done then status, scol = "Done", GREENC
  elseif now and RG.ZoneName() == r0.zone then status, scol = "You are here", GREENC
  elseif now and e == focus then status, scol = "Now", GOLDC end
  if r0.fp and not e.done then
    if RG.KnowsFP(r0.fp) == false and lvl >= r0.from - 1 then status, scol = "Grab the " .. r0.fp .. " flight path", GOLDC end
  elseif r0.kind == "zone" and not e.done and RG.ZoneFlights and lvl >= r0.from - 1 then
    local missing = {}
    for _, node in ipairs(RG.ZoneFlights(r0.zone)) do if RG.KnowsFP(node) == false then missing[#missing + 1] = node end end
    if #missing == 1 then status, scol = "Grab the " .. missing[1] .. " flight path", GOLDC
    elseif #missing > 1 then status, scol = "Grab " .. #missing .. " flight paths", GOLDC; about[#about + 1] = "Flight paths here: " .. table.concat(missing, ", ") end
  end
  -- how far it is (the right, under that): a zone's steps as a bar, a dungeon's quests still to do
  local count, ccol, bar = "", T.dim, nil
  if e.dq then
    if e.dqDone then status, scol = "Quests done", GREENC
    -- (no "Go now" on a dungeon for your level: its group's label says they're for your level, and at 60 every one of
    -- them said it. One you're still too low to run, but can collect quests for, says so.)
    elseif lvl >= e.dq.prep and lvl < e.dq.go then status, scol = "Collect quests now", GOLDC end
    if e.dq.note and e.dq.note ~= "" then about[1] = e.dq.note end
    local left = not e.done and questsLeft(r0.zone)
    if left then count = left == 0 and "No quests left" or (left .. (left == 1 and " quest left" or " quests left")) end
  elseif e.steps then
    count, bar = (e.doneN or 0) .. " / " .. #e.steps, { e.doneN or 0, #e.steps }
  elseif e.pending and not e.done then
    count, ccol = "Steps coming", GOLDC
    if now then about[#about + 1] = "Until the steps arrive, take the quests you find here: the tracker follows them." end
  end
  if r0.kind == "dungeon" and not e.done and (now or e.where == "next") and RG.DUNGEON_XP_TIP then about[#about + 1] = RG.DUNGEON_XP_TIP end

  local W = k.width() - 2 * (k.padx or 0)
  local text, col = QP.rangeOf(e)
  local b = QP.badge(c, c, text, col, { filled = e == focus and not e.done, dim = e.done or not now, w = sz(46), h = sz(20), size = 11 })
  local left = b:GetWidth() + 12
  RG.UIFontSemi(c.title, sz(13.5)); RG.UIFont(c.sub, sz(12)); RG.UIFontSemi(c.status, sz(11.5)); RG.UIFont(c.count, sz(11))
  c.status:SetWidth(0); c.status:SetText(status); c.status:SetTextColor(scol[1], scol[2], scol[3], 1)
  c.count:SetWidth(0); c.count:SetText(count); c.count:SetTextColor(ccol[1], ccol[2], ccol[3], 1)
  -- (a long word at the right, "Grab the Freewind Post flight path" in a narrow list, is cut before it takes the name's room)
  local statusW = status ~= "" and ceil(c.status:GetStringWidth() or 0) or 0
  local most = floor((W - left) * 0.6)
  if statusW > most then statusW = most; c.status:SetWidth(most) end
  local barW = bar and sz(72) or 0
  local lowW = (count ~= "" and ceil(c.count:GetStringWidth() or 0) or 0) + (bar and (barW + 8) or 0)
  -- (with nothing to say over it, how far it is stands in the middle of the line, beside both the name and its place)
  local oneRight = status == ""
  local titleAvoid = oneRight and lowW or statusW
  local tc = e.done and T.dim or (travel and BLUEC) or (now and T.title) or T.ink
  c.title:SetText(travel and "Travel" or (r0.zone or "")); c.title:SetTextColor(tc[1], tc[2], tc[3], 1)
  c.title:SetWordWrap(false); c.title:SetWidth(max(40, W - left - titleAvoid - (titleAvoid > 0 and 14 or 0)))
  local subText = travel and (r0.notes or "") or (r0.kind ~= "pala" and r0.hub or "")
  if e.done and travel then subText = "" end
  c.sub:SetText(subText); c.sub:SetTextColor(T.dim[1], T.dim[2], T.dim[3], 1)
  local subW = max(40, W - left - lowW - (lowW > 0 and 14 or 0))
  local th = ceil(c.title:GetStringHeight() or sz(14))
  local sh = 0
  if subText ~= "" then
    -- (a travel tip is a sentence: it wraps, and its line grows to fit)
    if travel and k.fitText then sh = ceil(k.fitText(c.sub, subW))
    else c.sub:SetWordWrap(false); c.sub:SetWidth(subW); c.sub:SetHeight(0); sh = ceil(c.sub:GetStringHeight() or sz(12)) end
  end
  local content = th + (sh > 0 and (3 + sh) or 0)
  local h = max(sz(46), content + 18)
  local top = floor((h - content) / 2)
  c.title:ClearAllPoints(); c.title:SetPoint("TOPLEFT", c, "TOPLEFT", left, -top)
  c.sub:ClearAllPoints(); c.sub:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -3); c.sub:SetShown(sh > 0)
  b:ClearAllPoints()
  if h > sz(46) then b:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -(top - 2)) else b:SetPoint("LEFT", c, "LEFT", 0, 0) end
  c.status:ClearAllPoints(); c.status:SetPoint("TOPRIGHT", c, "TOPRIGHT", 0, -top); c.status:SetShown(status ~= "")
  c.count:ClearAllPoints()
  if oneRight then c.count:SetPoint("RIGHT", c, "RIGHT", 0, 0) else c.count:SetPoint("TOPRIGHT", c, "TOPRIGHT", 0, -(top + th + 4)) end
  c.count:SetShown(count ~= "")
  if bar then
    local pct = bar[2] > 0 and min(1, bar[1] / bar[2]) or 0
    local fc = e.done and T.goldDim or T.gold
    c.barBg:ClearAllPoints(); c.barBg:SetSize(barW, 3); c.barBg:SetPoint("RIGHT", c.count, "LEFT", -8, 0)
    c.barBg:SetVertexColor(T.line[1], T.line[2], T.line[3], 1); c.barBg:Show()
    c.barFill:ClearAllPoints(); c.barFill:SetSize(max(1, floor(barW * pct + 0.5)), 3); c.barFill:SetPoint("LEFT", c.barBg, "LEFT", 0, 0)
    c.barFill:SetVertexColor(fc[1], fc[2], fc[3], 1); c.barFill:SetShown(pct > 0)
  else c.barBg:Hide(); c.barFill:Hide() end

  -- (the lit line is the one in the panel)
  local picked = S().scZone == e
  k.glow(r, picked)
  c.rule:SetColorTexture(T.line[1], T.line[2], T.line[3], 1); c.rule:SetShown(not picked)
  r.hl:Show()
  r.h = h
  if not travel then r.onClick = function() S().routeSel = e.key; RG.RefreshUINow() end end
  local ew = RG.WAYPOINTS and (RG.WAYPOINTS.dungeons[r0.zone] or (RG.StepWaypoint and RG.StepWaypoint(r0, 1)))
  if ew then r.onRightClick = function() RG.PinWaypoint(ew) end; r.tip = "Right-click: show " .. tostring(ew[4]) .. " on the map." end
  if #about > 0 and not e.done then
    r.tip = WHITE .. (travel and "Travel" or r0.zone) .. "|r\n" .. GREY .. table.concat(about, "\n\n") .. "|r" .. (type(r.tip) == "string" and ("\n\n" .. GOLD .. r.tip .. "|r") or "")
  end
  r.entry = e
  r:Show()
  return n
end

local PLAN_NEXT = 6   -- (RG.TRY.list: how many zones of the planned order are under Coming up)
function QP.renderGuide(n, entries, lvl)
  local k, s = K(), S()
  local maxed = lvl >= (RG.MAX_LEVEL or 60)
  -- the panel shows the entry you clicked; until then the one the tracker follows, which comes first under Now
  local cur = RG.CurrentRouteEntry and RG.CurrentRouteEntry()
  local focus
  for _, e in ipairs(entries) do if e.where == "now" and cur and e.r == cur then focus = e end end
  -- (RG.TRY.list, Smart.lua: on its planned order of zones the guide's zone is the list's, whatever its levels say)
  local listed = RG.ListZone and RG.ListZone() and RG.ZONE_LIST or nil
  if listed and cur and not focus then
    for _, e in ipairs(entries) do if e.r == cur and not e.done then focus = e; e.where = "now" break end end
  end
  if not focus then for _, e in ipairs(entries) do if e.where == "now" and not e.pending and e.r.kind ~= "travel" then focus = e break end end end
  s.scZone = focus
  for _, e in ipairs(entries) do if s.routeSel and e.key == s.routeSel and e.r.kind ~= "travel" then s.scZone = e end end
  local upNext = false
  local byWhere = { now = {}, next = {}, later = {}, done = {} }
  for _, e in ipairs(entries) do
    if e.upNext then upNext = true end
    local l = byWhere[e.where]
    if l then l[#l + 1] = e end
  end
  -- ...and the page is in the list's order: the zone the list is on under Now, the zones it comes to next under
  -- Coming up in the order it comes to them (PLAN_NEXT of them), the rest of the route under Later. By the levels of
  -- each line, as the zone ranking's page is, every zone for your level was "now" and the next five levels' "coming
  -- up": not where the guide goes. Dungeons and travel tips stay where their levels put them.
  local planned
  if listed then
    local order = {}
    for i = (RG.db.listAt or 1) + 1, #listed do
      for _, e in ipairs(entries) do
        if e.r.kind == "zone" and not e.done and e ~= focus and not order[e] and RG.ZoneIs(listed[i], e.r.zone) then order[e] = i end
      end
    end
    local pool = {}
    for _, key in ipairs({ "now", "next", "later" }) do
      local keep = {}
      for _, e in ipairs(byWhere[key]) do
        if e.r.kind == "zone" and e ~= focus then pool[#pool + 1] = e
        elseif e ~= focus or key == "now" then keep[#keep + 1] = e end
      end
      byWhere[key] = keep
    end
    local at = {}
    for i, e in ipairs(pool) do at[e] = i end
    table.sort(pool, function(a, b)
      local oa, ob = order[a] or math.huge, order[b] or math.huge
      if oa ~= ob then return oa < ob end
      if a.r.from ~= b.r.from then return a.r.from < b.r.from end
      return at[a] < at[b]
    end)
    planned = { next = {}, later = {} }
    for _, e in ipairs(pool) do
      local soon = order[e] and #planned.next < PLAN_NEXT
      e.where = soon and "next" or "later"
      local l = soon and planned.next or planned.later
      l[#l + 1] = e
    end
  end
  local function group(key, label, foldedAtFirst)
    local open
    n, open = k.fold(n, "routeFold", key, label, foldedAtFirst)
    return open
  end
  local function lines(list) for _, e in ipairs(list) do n = routeRow(n, e, lvl, focus) end end
  -- (in the order of the levels their boxes say: a dungeon's box starts at the level you head over, which can be past
  -- the first level of its line in the route, and "56-60" stood over "55-60")
  local function shownFrom(e) return (e.dq and e.dq.go and e.dq.go <= e.r.to and e.dq.go) or e.r.from end
  local function byLevels(list)
    local at = {}
    for i, e in ipairs(list) do at[e] = i end
    table.sort(list, function(a, b)
      local fa, fb = shownFrom(a), shownFrom(b)
      if fa ~= fb then return fa < fb end
      return at[a] < at[b]
    end)
    return list
  end

  -- Now: the one the tracker follows, then the other zones (and travel tips) for your level
  local zones, dungeons = {}, {}
  for _, e in ipairs(byWhere.now) do
    if e ~= focus then
      local l = e.r.kind == "dungeon" and dungeons or zones
      l[#l + 1] = e
    end
  end
  if group("now", (upNext and "Up next" or "Now") .. DOT .. "level " .. lvl, false) then
    if focus then n = routeRow(n, focus, lvl, focus) end
    lines(zones)
    if not focus and #zones == 0 and #dungeons == 0 then
      n = n + 1; k.setItem(k.getRow(n), nil, nil, GREEN .. "Everything for your level is done|r", "", "", "", "green", nil, true)
      k.rows[n].iconBorder:Hide(); k.rows[n].icon:Hide()
    end
  end
  -- the dungeons for your level, apart from the zones
  if #dungeons > 0 and group("dungeons", (maxed and "Dungeons" or "Dungeons for your level") .. DOT .. #dungeons, false) then lines(byLevels(dungeons)) end
  -- Coming up: the next 5 levels; Later: the rest of the route; Done: folded until you ask
  if planned then
    if #planned.next + #byWhere.next > 0 and group("next", "Coming up" .. DOT .. "planned order" .. DOT .. (#planned.next + #byWhere.next), false) then
      lines(planned.next); lines(byLevels(byWhere.next))
    end
    if #planned.later + #byWhere.later > 0 and lvl > 10 and group("later", "Later" .. DOT .. (#planned.later + #byWhere.later), true) then
      lines(planned.later); lines(byLevels(byWhere.later))
    end
  else
  if #byWhere.next > 0 and group("next", "Coming up" .. DOT .. "next 5 levels" .. DOT .. #byWhere.next, false) then lines(byLevels(byWhere.next)) end
  if #byWhere.later > 0 and lvl > 10 and group("later", "Later" .. DOT .. #byWhere.later, true) then lines(byLevels(byWhere.later)) end
  end
  if #byWhere.done > 0 and group("done", "Done" .. DOT .. #byWhere.done, true) then
    for i = #byWhere.done, 1, -1 do n = routeRow(n, byWhere.done[i], lvl, focus) end
  end
  -- Leveling pace, last and folded until you ask: how long this level and the ones before it took. (It stood between
  -- the zones and the dungeons, with a pocket watch; the tracker's foot says when the next level comes.) Nothing to
  -- pace at the last level.
  if RG.Pace and not maxed and not (RG.IsAlt and RG.IsAlt()) and group("pace", "Leveling pace", true) then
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
  end
  if RG.PrepForget then RG.PrepForget() end
  return n
end

-- ---------------------------------------------------------------------------------------------------------------------
-- My Quest Log: your quests by zone, the zone you're in first, then the nearest (the tracker's order)
-- ---------------------------------------------------------------------------------------------------------------------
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
local function folded(zone)
  local f = RG.db and RG.db.questFold
  return (f and f[zone]) and true or false
end
-- the quest the panel shows: the one you clicked, while it's in your log; until then the first on the page
local function picked(gs)
  gs = gs or groups()
  local want = S().questSel
  local first, firstOpen
  for _, g in ipairs(gs) do
    for _, q in ipairs(g.list) do
      if want and q.id == want then return q end
      first = first or q
      if not firstOpen and not folded(g.zone) then firstOpen = q end
    end
  end
  return firstOpen or first
end

local function questRow(n, q, sel)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  -- under its name: what's still to do, as the quest log words it; a finished one, who takes it
  local sub = ""
  if q.complete then
    if q.label and q.label ~= "" and q.label ~= q.title then sub = "Hand in at " .. q.label end
  elseif not q.failed then
    local parts = {}
    for _, o in ipairs(q.objs or {}) do
      if not o.finished and type(o.text) == "string" and o.text ~= "" then parts[#parts + 1] = o.text end
    end
    -- (the first two, and how many more: three and four ran onto a second line that began or ended with a dot; the
    -- panel has every one)
    local more = #parts - 2
    if more > 0 then parts = { parts[1], parts[2], "+" .. more .. " more" } end
    sub = table.concat(parts, DOT)
  end
  local status = q.complete and (GREEN .. "Ready to hand in|r") or (q.failed and (RED .. "Failed|r")) or ""
  local away = (status == "" and q.dist) and RG.FormatYards(floor(q.dist)) or ""
  k.setItem(r, nil, nil, (q.complete and GREEN or WHITE) .. q.title .. "|r" .. (q.group and (GREY .. "  (group)|r") or ""),
    sub, status, away, (sel and sel.id == q.id) and "gold" or nil, nil, true)
  -- (its level in a box, in the game's colour for it; one ready to hand in: the box filled gold)
  local text, col = QP.levelOf(q.level, q.complete)
  rowBadge(r, text, col, { filled = q.complete })
  local wp = q.wp
  r.onClick = function()
    S().questSel = q.id
    if wp then RG.Follow(wp) end
    RG.RefreshUINow()
  end
  r.onRightClick = function() RG.OpenQuest(q.title, q.id) end
  r.tip = WHITE .. q.title .. "|r\n" .. GOLD .. "Click:|r " .. (wp and "the arrow points to it" or "show it in the panel")
    .. "\n" .. GOLD .. "Right-click:|r open it in your quest log"
  return n
end

function QP.renderLog(n)
  local k = K()
  local gs = groups()
  local sel = picked(gs)
  if #gs == 0 then
    n = n + 1
    local r = k.getRow(n)
    k.setItem(r, nil, nil, WHITE .. "No quests in your log|r", "", "", "", nil, nil, true)
    r.iconBorder:Hide(); r.icon:Hide()
    r.hl:Hide()
  end
  for _, g in ipairs(gs) do
    local open
    n, open = k.fold(n, "questFold", g.zone, g.zone .. DOT .. #g.list .. (g.ready > 0 and (DOT .. g.ready .. " ready") or ""), false)
    if open then
      for _, q in ipairs(g.list) do n = questRow(n, q, sel) end
    end
  end
  -- your own goals (/wp goto): listed while you have any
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

-- the panel: the quest picked, with every objective
function QP.panel()
  local q = picked()
  if not q then return { iconText = "-", iconTextColor = GOLDC, title = "My Quest Log", sub = "No quests in your log" } end
  local objs = q.objs or {}
  local doneN, lines = 0, {}
  for _, o in ipairs(objs) do
    local done = (o.finished or q.complete) and true or false
    if done then doneN = doneN + 1 end
    if type(o.text) == "string" and o.text ~= "" then
      lines[#lines + 1] = { text = done and (GREY .. o.text .. "|r") or o.text, dot = done and "disc" or "ring", dotDim = done }
    end
  end
  local spec = { titleFont = "body", title = q.title,
    sub = (q.zone or "") .. (q.group and ((q.zone and DOT or "") .. "group") or "") }
  -- (its level in the box where a picture would be, as on its row)
  spec.iconText, spec.iconTextColor = QP.levelOf(q.level, q.complete)
  spec.iconFilled = q.complete or nil
  spec.stats = {
    { "Objectives", q.complete and "Ready" or (q.failed and "Failed") or (#objs > 0 and (doneN .. "/" .. #objs) or "-"), q.complete and GREENC or nil },
    { "Away", q.dist and RG.FormatYards(floor(q.dist)) or "?" },
  }
  if q.complete and q.label and q.label ~= "" and q.label ~= q.title then
    table.insert(lines, 1, { text = GREEN .. "Hand in at " .. q.label .. "|r", dot = "disc" })
  end
  if #lines > 0 then spec.label, spec.lines = q.complete and "Ready to hand in" or "Objectives", lines end
  return spec
end
function QP.actions()
  local q = picked()
  if not q then return nil end
  local wp = q.wp
  return {
    { "Follow the arrow", function() if wp then RG.Follow(wp) end end, wp and ("To " .. tostring(wp[4] or q.title) .. ".") or "No place known for this quest yet.", off = not wp },
    { "Open in quest log", function() RG.OpenQuest(q.title, q.id) end },
  }
end
