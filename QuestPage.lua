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
local floor, min = math.floor, math.min
local function K() return RG.UIKit end
local function S() return RG.UIState end
-- (the game's yellow "?": greyed for a quest that isn't finished, as the game greys it)
local QUEST_ICON = "Interface\\GossipFrame\\ActiveQuestIcon"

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
    sub = table.concat(parts, DOT)
  end
  local status = q.complete and (GREEN .. "Ready to hand in|r") or (q.failed and (RED .. "Failed|r")) or ""
  local away = (status == "" and q.dist) and RG.FormatYards(floor(q.dist)) or ""
  k.setItem(r, nil, nil, RG.LevelTag(q.level) .. (q.complete and GREEN or WHITE) .. q.title .. "|r" .. (q.group and (GREY .. "  (group)|r") or ""),
    sub, status, away, (sel and sel.id == q.id) and "gold" or nil, nil, true)
  r.icon:SetTexture(QUEST_ICON); r.icon:SetTexCoord(0, 1, 0, 1); r.icon:SetDesaturated(not q.complete)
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
    k.setItem(r, nil, nil, WHITE .. "No quests in your log|r", "", "", "")
    r.icon:SetTexture(QUEST_ICON); r.icon:SetTexCoord(0, 1, 0, 1); r.icon:SetDesaturated(true)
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
      k.setItem(r, nil, nil, WHITE .. i .. ".  " .. tostring(g[4]) .. "|r", string.format("%.1f, %.1f", g[2], g[3]), i == 1 and (GOLD .. "Heading here|r") or "", "")
      r.icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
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
  if not q then return { icon = QUEST_ICON, flat = true, iconColor = { 0.6, 0.6, 0.6, 1 }, title = "My Quest Log", sub = "No quests in your log" } end
  local objs = q.objs or {}
  local doneN, lines = 0, {}
  for _, o in ipairs(objs) do
    local done = (o.finished or q.complete) and true or false
    if done then doneN = doneN + 1 end
    if type(o.text) == "string" and o.text ~= "" then
      lines[#lines + 1] = { text = done and (GREY .. o.text .. "|r") or o.text, dot = done and "disc" or "ring", dotDim = done }
    end
  end
  local spec = { icon = QUEST_ICON, flat = true, titleFont = "body", title = q.title,
    sub = (q.zone or "") .. (q.group and ((q.zone and DOT or "") .. "group") or "") }
  if not q.complete then spec.iconColor = { 0.6, 0.6, 0.6, 1 } end
  spec.stats = {
    { "Level", q.level and tostring(q.level) or "?" },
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
