-- Waypath+ on-screen tracker: quests first. The top line names the quest and the objective the arrow points
-- to; then your quests, pick-ups nearby and the route step. Gear, professions, dungeons and reminders live in the
-- main window now.
local _, RG = ...
local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY
local WHITE = "Interface\\Buttons\\WHITE8X8"
-- a step of a quest you took that the guide leaves out, done because it's on the way (RG.TRY.extra, Guide.lua buildTasks)
local EXTRA_TAG = "|cff9a8a6a  · extra|r"
local EXTRA_TIP = "\n\n|cff9a8a6aExtra:|r the guide leaves this quest out (it costs more time than it gives). You have it, and this is on the way to the guide's stops or only its hand-in is left, so it's done here."
-- the tracker's gold: a bronze, not the game's pure yellow (#FFD100) it was until 2026-12-05 (the user: "where does all
-- the yellow come from... shouldn't it be more of a bronze?"). Fixed: the restyle doesn't follow the accent setting.
-- (P.light is its lighter bronze, for titles; StepView.lua and TrackerExtras.lua have their own copy of GOLDC.)
local GOLDC = { 0.80, 0.60, 0.28 }
local W = 300
local tr, lines, collapsed
-- The tracker's look: a WoW quest-log panel, dark leather and brass. One panel with a brass edge and a lighter header;
-- nothing inside it is boxed (the step you're on is a block a shade lighter, a hairline parts the sections), gold
-- titles in Marcellus, small gold labels in Cinzel. Fixed colours: the accent setting tints the main window, not the tracker. StepView.lua and
-- TrackerExtras.lua use them too (RG.TPAL).
local P = {
  panel = { 0.071, 0.051, 0.035 }, border = { 0.42, 0.32, 0.15 }, inner = { 0.165, 0.122, 0.075 }, head = { 0.122, 0.086, 0.051 },
  gold = { 0.80, 0.60, 0.28 }, brass = { 0.79, 0.65, 0.29 }, light = { 0.88, 0.72, 0.45 }, ring = { 0.54, 0.416, 0.18 },
  btn = { 0.165, 0.114, 0.063 }, btnEdge = { 0.353, 0.263, 0.125 }, red = { 0.431, 0.043, 0.043 }, redEdge = { 0.69, 0.54, 0.227 },
  box = { 0.102, 0.071, 0.043 }, ink = { 0.949, 0.918, 0.847 }, muted = { 0.604, 0.541, 0.416 }, where = { 0.788, 0.722, 0.561 },
  strip = { 0.133, 0.094, 0.055 }, line = { 0.227, 0.165, 0.086 }, chip = { 0.18, 0.125, 0.063 }, dark = { 0.043, 0.031, 0.02 },
  bar = { 0.165, 0.102, 0.055 }, green = { 0.118, 1, 0 }, doneEdge = { 0.184, 0.478, 0.184 }, foot = { 0.086, 0.059, 0.035 },
  xp = { 0.54, 0.247, 0.82 }, pick = { 0.165, 0.114, 0.063 }, mute = { 0.604, 0.541, 0.416 },
  amber = { 0.88, 0.66, 0.31 }, ringTodo = { 0.494, 0.368, 0.175 },
}
RG.TPAL = P
-- the header (what it follows, and the boxed line under it) and the level bar along the bottom
local HEAD_H, FOOT_H = 64, 30
function RG.TrackerHeadH() return HEAD_H end
function RG.TrackerFootH() return FOOT_H end
local DISPLAY = "Interface\\AddOns\\Waypath\\Media\\Fonts\\Marcellus-Regular.ttf"
RG.TDISPLAY = DISPLAY
-- Cinzel for the small labels over a section (its lower case is small capitals)
local LABEL = "Interface\\AddOns\\Waypath\\Media\\Fonts\\Cinzel-SemiBold.ttf"
local function lfont(fs, size)
  if not fs:SetFont(LABEL, size, "") then fs:SetFont("Fonts\\FRIZQT__.TTF", size, "") end
end
RG.TLabelFont = lfont
-- Marcellus for titles (the game's own font if it won't load)
local function dfont(fs, size)
  if not fs:SetFont(DISPLAY, size, "") then fs:SetFont("Fonts\\FRIZQT__.TTF", size, "") end
end
RG.TDisplayFont = dfont
-- A filled box with a 1-pixel edge, of plain textures on f itself (nothing of the game's; under f's own text, never a
-- frame over it). ox: how far it reaches out past f's sides. key: where it's kept on f, for a second box on one frame.
-- Called again, it only recolours (and shows it). edge nil: no edge (a tinted block, or with no fill nothing at all).
local function framed(f, fill, edge, alpha, sub, ox, key)
  key = key or "_fr"
  local fr = rawget(f, key)
  if not fr then
    sub, ox = sub or -8, ox or 0
    fr = {}
    fr.fill = f:CreateTexture(nil, "BACKGROUND", nil, sub); fr.fill:SetPoint("TOPLEFT", -ox, 0); fr.fill:SetPoint("BOTTOMRIGHT", ox, 0)
    for _, k in ipairs({ "t", "b", "l", "r" }) do fr[k] = f:CreateTexture(nil, "BORDER", nil, sub) end
    fr.t:SetPoint("TOPLEFT", -ox, 0); fr.t:SetPoint("TOPRIGHT", ox, 0); fr.t:SetHeight(1)
    fr.b:SetPoint("BOTTOMLEFT", -ox, 0); fr.b:SetPoint("BOTTOMRIGHT", ox, 0); fr.b:SetHeight(1)
    fr.l:SetPoint("TOPLEFT", -ox, 0); fr.l:SetPoint("BOTTOMLEFT", -ox, 0); fr.l:SetWidth(1)
    fr.r:SetPoint("TOPRIGHT", ox, 0); fr.r:SetPoint("BOTTOMRIGHT", ox, 0); fr.r:SetWidth(1)
    fr.SetShown = function(self, on) for _, k in ipairs({ "fill", "t", "b", "l", "r" }) do self[k]:SetShown(on and true or false) end end
    f[key] = fr
  end
  if fill then fr.fill:SetColorTexture(fill[1], fill[2], fill[3], alpha or 1); fr.fill:Show() else fr.fill:Hide() end
  for _, k in ipairs({ "t", "b", "l", "r" }) do
    if edge then fr[k]:SetColorTexture(edge[1], edge[2], edge[3], 1); fr[k]:Show() else fr[k]:Hide() end
  end
  if not edge then
    -- (shown again later, it keeps to what it has: a fill or nothing)
    local hasFill = fill and true or false
    fr.SetShown = function(self, on) self.fill:SetShown(on and hasFill) end
  end
  return fr
end
RG.TFramed = framed
-- marks the line the arrow is pointing at
local ARROW = "|TInterface\\Minimap\\MinimapArrow:12:12|t"
local function isTarget(wp) return RG.ArrowTarget and RG.ArrowTarget(wp) end

-- (the names a step is ticked under, made once per entry: this is asked of every step of every zone for your level)
local tickKeys = setmetatable({}, { __mode = "k" })   -- entry -> { key = "Zone|from", [i] = "Zone|from#i" }
function RG.StepIsDone(entry, i)
  local keys = tickKeys[entry]
  if not keys then keys = { key = entry.zone .. "|" .. entry.from }; tickKeys[entry] = keys end
  local key, tick = keys.key, keys[i]
  if not tick then tick = key .. "#" .. i; keys[i] = tick end
  RG.db.stepsDone = RG.db.stepsDone or {}
  if RG.db.stepsDone[tick] then return true, "ticked" end
  local steps = RG.STEPS[key]
  if steps and RG.StepAuto then
    local ok, why = RG.StepAuto(entry, steps[i])
    if ok then return true, why end
  end
  return false
end

-- The step to do next in a route entry. Not always the first open one: among the next few, a step where you can
-- hand something in, or whose quests are already in your log, or that's right where you are comes first (less
-- walking). It looks only a few steps ahead (later ones can depend on earlier ones) and keeps its pick unless another
-- is clearly better, so it doesn't flip back and forth as you move. Off in Settings: always the guide's order.
local LOOKAHEAD = 4
local stepMemo, stepMemoT = {}, nil
local stepHold = {}   -- key -> index chosen last time
function RG.ForgetNextStep() stepMemoT = nil end
function RG.NextStep(r)
  if not (r and RG.STEPS) then return nil end
  local key = r.zone .. "|" .. r.from
  local steps = RG.STEPS[key] or {}
  -- (worked out at most once a second, or straight away after a quest log change)
  local now = GetTime and GetTime() or 0
  if not stepMemoT or now - stepMemoT >= 1 or now < stepMemoT then stepMemo, stepMemoT = {}, now end
  if stepMemo[key] ~= nil then return stepMemo[key] or nil end
  local open = {}
  for i = 1, #steps do
    if not RG.StepIsDone(r, i) then open[#open + 1] = i; if #open >= LOOKAHEAD then break end end
  end
  local pick = open[1]
  if pick and #open > 1 and RG.Opt and RG.Opt("smartStepOrder") then
    local quests = RG.MyQuests and RG.MyQuests() or nil
    local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local px, py
    if here and C_Map.GetPlayerMapPosition then
      local pos = C_Map.GetPlayerMapPosition(here, "player")
      if pos and pos.GetXY then px, py = pos:GetXY() elseif pos then px, py = pos.x, pos.y end
      if RG.IsSecret and (RG.IsSecret(px) or RG.IsSecret(py)) then px, py = nil, nil end
    end
    local score, waits = {}, {}
    for rank, i in ipairs(open) do
      local s = rank   -- the guide's order
      local ql = RG.StepQuestLines and RG.StepQuestLines(r, i, quests)
      local turnin, doing, now, near, pickup = false, false, false, false, false
      for _, l in ipairs(ql or {}) do
        if l.act ~= "later" and not l.away then near = true end
        -- (only for something on this step's map or yours: one in another zone waits for the trip there)
        if not l.away then
          if l.act == "turnin" then turnin = true elseif l.act == "doing" then doing = true elseif l.act == "pickup" then pickup = true end
        end
        if l.act ~= "later" then now = true end
      end
      if turnin then s = s - 3 elseif doing then s = s - 2 end
      -- all it has left is in another zone: after the steps with something to do here
      if now and not near then s = s + 3 end
      -- every quest in it has to wait (for an earlier step's quest, a level...): any step with something to do
      -- now comes first, even one further on or further away (Gordo's Task before the Brill step that needs it)
      if ql and #ql > 0 and not now then s = s + 10; waits[i] = true end
      -- (standing at a step only helps one with something to do now: one that waits stays behind)
      local wp = RG.StepWaypoint and RG.StepWaypoint(r, i)
      if wp and px and wp[1] == here and not waits[i] then
        local dx, dy = (wp[2] / 100) - px, (wp[3] / 100) - py
        local d = math.sqrt(dx * dx + dy * dy)
        -- (right in a town where this step has quests to pick up or hand in: do them now, you're standing there)
        if d < 0.05 then s = s - ((pickup or turnin) and 4 or 3) elseif d < 0.12 then s = s - 1 end
      end
      score[i] = s
    end
    for _, i in ipairs(open) do if score[i] < score[pick] then pick = i end end
    -- keep last time's pick unless the new one is clearly better
    local held = stepHold[key]
    if held and held ~= pick and score[held] and score[held] - score[pick] < 1 then pick = held end
    -- standing right at the quest giver of a step further on, with a quest to take or hand in there now (beyond the
    -- next few steps: Islen Waterseer offers Cleansed Water Returns to Felwood the moment you hand in Seeking Spiritual
    -- Aid): that step, while you're there, rather than a trip back for it later
    if px and not (score[pick] and score[pick] <= -1) then
      for i = (open[#open] or 0) + 1, #steps do
        local wp = RG.StepWaypoint and RG.StepWaypoint(r, i)
        if wp and wp[1] == here then
          local dx, dy = (wp[2] / 100) - px, (wp[3] / 100) - py
          if dx * dx + dy * dy < 0.0009 and not RG.StepIsDone(r, i) then
            for _, l in ipairs(RG.StepQuestLines and RG.StepQuestLines(r, i, quests) or {}) do
              if (l.act == "pickup" or l.act == "turnin") and not l.away then pick = i break end
            end
            if pick == i then break end
          end
        end
      end
    end
    -- every one of the next few has to wait (Fragments of the Past waits on Winterspring's Troubled Spirits of
    -- Kel'Theril): the first open step further on that has something to do now, if there is one
    if waits[pick] then
      local last = open[#open]
      for i = last + 1, #steps do
        if not RG.StepIsDone(r, i) then
          for _, l in ipairs(RG.StepQuestLines and RG.StepQuestLines(r, i, quests) or {}) do
            if l.act ~= "later" then pick = i break end
          end
          if pick == i then break end
        end
      end
    end
  end
  stepHold[key] = pick
  stepMemo[key] = pick or false
  return pick
end

-- Ticking a task by hand can be undone: the last few ticks are remembered.
local UNDO_SHOW = 600   -- the tracker offers "Undo" for 10 minutes after a tick
function RG.TickStep(sk, text)
  RG.db.stepsDone = RG.db.stepsDone or {}
  RG.db.stepsDone[sk] = true
  RG.db.tickHistory = RG.db.tickHistory or {}
  local h = RG.db.tickHistory
  for i = #h, 1, -1 do if h[i].sk == sk then table.remove(h, i) end end
  h[#h + 1] = { sk = sk, text = text, t = time() }
  while #h > 10 do table.remove(h, 1) end
  if RG.Log then RG.Log("stepskip", sk) end
  RG.RefreshTracker(); if RG.RefreshUI then RG.RefreshUI() end
end
-- Puts the most recent hand-ticked task back on the list. Returns its text.
function RG.UndoTick()
  local h = RG.db and RG.db.tickHistory
  while h and #h > 0 do
    local e = table.remove(h)
    if RG.db.stepsDone and RG.db.stepsDone[e.sk] then
      RG.db.stepsDone[e.sk] = nil
      RG.RefreshTracker(); if RG.RefreshUI then RG.RefreshUI() end
      return e.text
    end
  end
end
local function lastTick(prefix)
  local h = RG.db.tickHistory
  local e = h and h[#h]
  if e and RG.db.stepsDone and RG.db.stepsDone[e.sk] and time() - (e.t or 0) <= UNDO_SHOW
    and e.sk:sub(1, #prefix) == prefix then return e end
end
-- What /wp undo would bring back right now (the step card's Unskip button shows only then): the stop skipped last,
-- while it's still skipped, or a route step skipped in the last 10 minutes, whichever came last. nil: nothing.
function RG.UndoableSkip()
  if RG.TrackerView and RG.TrackerView() == "misc" then return RG.LibraryUndoable and RG.LibraryUndoable() end
  local s = RG.lastStopSkip
  local stopOn = s and RG.StopSkipLive and RG.StopSkipLive()
  local h = RG.db and RG.db.tickHistory
  local e = h and h[#h]
  local tickOn = e and RG.db.stepsDone and RG.db.stepsDone[e.sk] and time() - (e.t or 0) <= UNDO_SHOW
  if stopOn and (not tickOn or (s.t or 0) >= (e.t or 0)) then return s.text end
  if tickOn then return e.text end
end
local function plain(text) return ((text or ""):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- The route entry you're on: the questing zone for your level that still has
-- open steps, falling back to any zone that fits.
local function currentEntry()
  local lvl = UnitLevel("player")
  -- standing in a new zone that has no steps yet (WoW Forever's quest data for it isn't out): stay with it
  -- instead of sending you somewhere else; the tracker shows its quests from your log
  local zoneMode = RG.RouteMode and RG.RouteMode() == "zone"
  local here = (zoneMode and RG.FollowZone and RG.FollowZone()) or RG.ZoneName() or ""
  if here ~= "" then
    for _, r in ipairs(RG.ROUTE) do
      if r.kind == "zone" and r.zone == here and lvl >= r.from - 1 and lvl <= r.to then
        local steps = RG.STEPS[r.zone .. "|" .. r.from]
        if steps and #steps == 0 then return r end
      end
    end
  end
  local function open(r)
    local steps = RG.STEPS[r.zone .. "|" .. r.from] or {}
    for i = 1, #steps do if not RG.StepIsDone(r, i) then return true end end
    return false
  end
  -- Zone Quests (Smart.lua): the route never picks another zone than the one it follows (yours, or one you picked).
  -- Of that zone's route entries, the one for your level with work left, else the nearest in level with work, else a
  -- finished one (the tracker then says so and suggests where to go next); nil where the route has nothing (a city, a
  -- zone off the route).
  if zoneMode then
    -- (the zone you're in also covers the route's areas on its map: in the Valley of Trials you're "in Durotar", and
    -- at level 1 it's the Valley of Trials' steps you want; a zone you picked is just that zone)
    local _, picked = RG.FollowZone()
    -- (only an area without a map of its own, like the Valley of Trials, and only while your level fits it)
    local function onMap(r)
      if picked or not (RG.StepWaypoint and RG.MapZone) then return false end
      if (RG.ZONE_MAPS and RG.ZONE_MAPS[r.zone]) or lvl < r.from - 1 or lvl > r.to then return false end
      if r._zoneOf == nil then
        local wp = RG.StepWaypoint(r, 1)
        r._zoneOf = (wp and RG.MapZone(wp[1])) or false
      end
      return r._zoneOf == here
    end
    -- (an entry below your level counts only while it has a quest left that isn't grey: the Barrens' level 12 leg,
    -- with only Wenikee Boltbucket's level 14 chain left, isn't where to send a level 25 who has done the level 18 one)
    local function worthIt(r)
      if lvl <= r.to then return true end
      local sq = RG.STEP_QUESTS and RG.STEP_QUESTS[r.zone .. "|" .. r.from]
      if not (sq and RG.QDATA) then return true end
      local isDone = RG.QuestDone or function() return false end
      for i, ids in pairs(sq) do
        if not RG.StepIsDone(r, i) then
          for _, id in ipairs(ids) do
            local d = RG.QDATA[id]
            if d and not isDone(id) and not (RG.QuestIsGrey and RG.QuestIsGrey(d.l)) then return true end
          end
        end
      end
      return false
    end
    local best, bestD, done
    for _, r in ipairs(RG.ROUTE) do
      if r.kind == "zone" and (r.zone == here or onMap(r)) then
        if open(r) and worthIt(r) then
          local d = (lvl < r.from - 1 and (r.from - 1 - lvl)) or (lvl > r.to and (lvl - r.to)) or 0
          if not best or d < bestD then best, bestD = r, d end
        end
        done = done or r
      end
    end
    return best or done
  end
  if RG.SmartEntry then
    local ok, pick = pcall(RG.SmartEntry)
    if ok and pick then return pick end
  end
  -- 1. the first questing zone (in route order) for your level that still has work
  -- 2. else the next one coming up within 3 levels
  -- 3. else the zone for your level, finished (the tracker says so)
  local done
  for _, r in ipairs(RG.ROUTE) do
    if r.kind == "zone" and lvl >= r.from and lvl <= r.to then
      if open(r) then return r end
      done = done or r
    end
  end
  for _, r in ipairs(RG.ROUTE) do
    if r.kind == "zone" and r.from > lvl and r.from <= lvl + 3 and open(r) then return r end
  end
  return done
end

-- The zones to go to next, best first, other than skip: { { r = entry, why = text }, ... }. The smart route's ranking
-- (zones with something you can do now), then the route's next zones coming up within 3 levels (an Orc done with
-- Durotar at 10: the Barrens, from 12).
local function nextZones(skip, max)
  local out, seen = {}, {}
  local lvl = UnitLevel("player") or 1
  local function add(r, why, at)
    if #out < max and r ~= skip and (r.kind == "zone" or r.kind == "stop") and not seen[r.zone] and not (skip and r.zone == skip.zone) then
      seen[r.zone] = true; out[#out + 1] = { r = r, why = why, at = at }
    end
  end
  -- (RG.TRY.list, Smart.lua: the zones the planned order comes to next, those the route has an entry for; not the
  -- ranking's, which isn't where the guide goes)
  if RG.ListZone and RG.TrackerView and RG.TrackerView() == "guide" and RG.ListZone() and RG.ZONE_LIST then
    local L = RG.ZONE_LIST
    -- (each with the level the plan comes to it at, row.at: the zone's first entry's levels, "Tirisfal Glades 1-6", read
    -- as a step back for a character of 13 whom the plan brings back there at 15. The entry is the one of that level)
    for k = (RG.db.listAt or 1) + 1, #L do
      if #out >= max then break end
      local at, pick = L.level and L.level[k], nil
      for _, r in ipairs(RG.ROUTE or {}) do
        if r.kind == "zone" and RG.ZoneIs(L[k], r.zone) then
          pick = pick or r
          if at and r.from <= at and r.to >= at then pick = r break end
        end
      end
      if pick then add(pick, "next in the order planned for your race and class" .. (at and (", at level " .. at) or ""), at)
      -- (a city the plan stops in, which has no route entry: Undercity at 15 between Tirisfal and the Barrens, to hand in
      -- what Silverpine sent there. Left out, the quests for it looked dropped)
      elseif L[k] and L[k] ~= "" then
        add({ zone = L[k], kind = "stop" }, "a stop in the order planned for your race and class" .. (at and (", at level " .. at) or "") ..
          ": quests to hand in and pick up", at)
      end
    end
    return out
  end
  for _, o in ipairs((RG.SmartRank and RG.SmartRank()) or {}) do add(o.r, o.why) end
  for _, r in ipairs(RG.ROUTE or {}) do
    if r.kind == "zone" and r.to >= lvl and r.from <= lvl + 3 then
      local steps = RG.STEPS[r.zone .. "|" .. r.from] or {}
      local left = false
      for i = 1, #steps do if not RG.StepIsDone(r, i) then left = true break end end
      if left then add(r, r.from > lvl and ("from level " .. r.from) or "next on the route") end
    end
  end
  return out
end
-- the levels a coming-up zone is shown with: the level the planned order comes to it at, else its route entry's
local function nextLevels(o) return o.at and ("at " .. o.at) or (o.r.from and (o.r.from .. "-" .. o.r.to)) or "" end
RG.NextZoneLevels = nextLevels
RG.NextZones = nextZones   -- (Journey > Quests: the zones after this one, when the planned order isn't followed)
function RG.TrackerBestNext(skip) local z = nextZones(skip, 1)[1]; return z and z.r.zone end
-- "Stay" mode, nothing left here: the best zones to go to next (from the smart route's ranking). Returns the new y;
-- RG.trackerN is the row count after them. Clicking one shows the way there in your chat (no arrow is set).
function RG.TrackerNextZones(n, y, item, skip)
  local shown = 0
  for _, o in ipairs(nextZones(skip, 3)) do
    do
      shown = shown + 1
      n = n + 1
      local z = o.r.zone
      y = item(n, y, GOLD .. "Next: |r|cffffffff" .. z .. "|r" .. GREY .. "  ·  " .. nextLevels(o) .. "|r", { single = true, indent = 2,
        tip = "|cffffffff" .. z .. "|r\n" .. GREY .. tostring(o.why or "") .. "|r\n\n" .. GOLD .. "Click:|r how to get there",
        onClick = function()
          local t = RG.TravelSummary and RG.TravelSummary(z)
          RG.Print(z .. ": " .. (t or "see Journey > Quests for the way there."))
        end })
    end
  end
  if shown == 0 then n = n + 1; y = item(n, y, GREY .. "Journey > Quests has zones for your level.|r", { single = true, indent = 2, onClick = function() if RG.ShowTab then RG.ShowTab("route") end end }) end
  RG.trackerN = n
  return y
end

-- the map point of the first step still to do in a route entry (nil when it has none)
local function destWp(r)
  if not (r and RG.STEPS and RG.StepWaypoint) then return nil end
  local steps = RG.STEPS[r.zone .. "|" .. r.from] or {}
  local i = RG.NextStep(r)
  if i then return RG.StepWaypoint(r, i) end
  return RG.StepWaypoint(r, 1)
end
function RG.CurrentRouteEntry() local ok, r = pcall(currentEntry); return ok and r or nil end

-- A generated route step split into its quests, each with the one thing to do
-- next. Returns the list (hand-ins first, then pick-ups, then quests in your
-- log, then ones that open later), how many are done, how many count, and the
-- step's place and level range. nil for hand-written steps. Things in another zone than the step's (and yours) come
-- last: away = true.
--   { id, name, act = "turnin"|"pickup"|"doing"|"later", npc, wp, prog, how = how a quest without a giver starts, away }
local ACT_ORDER = { turnin = 1, pickup = 2, doing = 3, later = 4 }
-- A quest's kind and note (QuestNotes.lua, from Polestar's forever-db, CC BY 4.0): a short coloured tag for the line and
-- a sentence for its tooltip. nil when there is nothing to say.
local QTAG = { e = { "|cffff9f43Elite|r", "Elite or group quest: bring friends or a capital's world buffs, or skip it and keep going." },
  s = { "|cff9fd4ffEscort|r", "Escort: if the NPC isn't there, someone else is escorting it. Wait a moment for it to come back." },
  t = { "|cffe0b873Timed|r", "Timed quest: the clock starts when you accept it, so be ready before you do." } }
local noteMemo = { [true] = {}, [false] = {} }   -- the notes never change: worked out once per quest
local questNote
function RG.QuestNote(id, skipElite)
  if not id then return nil end
  local m = noteMemo[skipElite and true or false]
  local v = m[id]
  if v == nil then v = questNote(id, skipElite) or false; m[id] = v end
  -- (all but one: pieces to put together, which goes by your bags)
  local join = v and RG.CombineStep and RG.CombineStep(id)
  if join and join.note then return { tag = v.tag, long = v.long, n = join.note } end
  return v or nil
end
questNote = function(id, skipElite)
  local q = id and RG.QNOTE and RG.QNOTE[id]
  local hand = RG.PrepNote and RG.PrepNote(id)   -- (a hand-kept one says it better: where a ghost is summoned)
  local first   -- (items to get before its objective: GetFirst.lua)
  for _, e in ipairs(RG.GET_FIRST and RG.GET_FIRST[id] and RG.GET_FIRST[id].list or {}) do first = first or e.card end
  local n = (hand and hand.card) or first or (q and q.n)
  if not (q or n) then return nil end
  q = q or {}
  local tags, longs = {}, {}
  for c in (q.g or ""):gmatch(".") do
    local t = QTAG[c]
    if t and not (skipElite and c == "e") then tags[#tags + 1] = t[1]; longs[#longs + 1] = t[2] end
  end
  if #tags == 0 and not n then return nil end
  return { tag = #tags > 0 and table.concat(tags, " ") or nil, long = #longs > 0 and table.concat(longs, "\n") or nil, n = n }
end
local function noteTip(qn)
  if not qn then return "" end
  local about = {}
  if qn.long then about[#about + 1] = "|cffff9f43" .. qn.long .. "|r" end
  if qn.n then about[#about + 1] = qn.n end
  return #about > 0 and ("\n\n" .. table.concat(about, "\n")) or ""
end
-- A route step's quests, one line each. every: every quest, by the game's rules alone (RG.QuestBlocked), never the
-- Ordered Guide's waits; the main window's Zone Quests view asks so, whatever view the tracker is in.
-- raw: without the Ordered Guide's "a trip waits for the visit" (RG.TripWaits, Smart.lua, which asks so itself).
function RG.StepQuestLines(entry, i, myQuests, every, raw)
  local key = entry and (entry.zone .. "|" .. entry.from)
  local ids = key and RG.STEP_QUESTS and RG.STEP_QUESTS[key] and RG.STEP_QUESTS[key][i]
  if not (ids and RG.QDATA) then return nil end
  local isDone = RG.QuestDone or (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or function() return false end
  local byId = {}
  for _, q in ipairs(myQuests or (RG.MyQuests and RG.MyQuests()) or {}) do if q.id then byId[q.id] = q end end
  local lvl = UnitLevel("player") or 1
  local out, doneN, total = {}, 0, 0
  local handIn = {}   -- quests in your log, finished, that a quest of this step waits on (listed once)
  for _, id in ipairs(ids) do handIn[id] = true end   -- (one of the step's own has its own line)
  for _, id in ipairs(ids) do
    local d = RG.QDATA[id]
    if d and d.n and not d.rep and (not RG.QuestForMe or RG.QuestForMe(d)) and not (RG.HideProfQuest and RG.HideProfQuest(id)) then
      local done = isDone(id)
      local q = byId[id]
      local why, never
      -- grey and not in your log: optional, so it's left out (a grey one you already have still shows)
      if not done and not q and RG.QuestIsGrey and RG.QuestIsGrey(d.l) and not (RG.GreyButNeeded and RG.GreyButNeeded(id, isDone)) then done = true end
      if not done and not q then why, never = (every and RG.QuestBlocked or RG.QuestHeld)(id, d, isDone) end
      if never then done = true end   -- the other branch, a later step, or not for you: nothing to do here
      -- a dungeon quest: the guide and zone quests leave them out (one in your log, finished, can still be handed in)
      if not done and not (q and q.complete) and RG.QuestHiddenFromRoute and RG.QuestHiddenFromRoute(id) then done = true end
      total = total + 1
      if done then doneN = doneN + 1
      else
        local l = { id = id, name = d.n, level = d.l }
        if q and q.complete then
          l.act, l.npc = "turnin", d.e and d.e[4]
          l.wp = d.e and { d.e[1], d.e[2], d.e[3], d.e[4] ~= "" and d.e[4] or d.n }
        elseif q and not every and RG.QuestForLater and RG.QuestForLater(id, d.l) then
          -- (the Ordered Guide's own: in your log, and left until you're nearer its level)
          l.act, l.npc = "later", "at level " .. RG.QuestForLater(id, d.l)
        elseif q then
          l.act, l.prog, l.wp = "doing", q.prog, q.wp
        else
          -- what's still in the way: an earlier quest, your level, a profession, reputation...
          if why then
            l.act, l.npc = "later", why
            -- it waits on a quest you've finished but not handed in (Chillwind Horns on Felnok Steelspring, which
            -- belongs to an earlier zone's step): hand that one in here first
            for _, list in ipairs({ d.pg or {}, d.ps or {} }) do
              for _, p in ipairs(list) do
                local pq, pd = byId[p], RG.QDATA[p]
                if pq and pq.complete and not handIn[p] and pd and pd.e then
                  handIn[p] = true
                  out[#out + 1] = { id = p, name = pd.n or pq.title, level = pd.l, act = "turnin", npc = pd.e[4],
                    wp = { pd.e[1], pd.e[2], pd.e[3], pd.e[4] ~= "" and pd.e[4] or pd.n } }
                end
              end
            end
          elseif not d.s and d.si and d.si[4] and d.si[4][1] then
            -- it starts from an object you click or an item that always drops there (one that only sometimes drops
            -- never gets here: QuestBlocked leaves it out until you have it)
            local si, p = d.si, d.si[4][1]
            local from = (si[1] == "i" and si[3] and si[3][p[4]] or si[3][1]) or si[2]
            l.act, l.npc = "pickup", from
            l.how = si[1] == "o" and ("Click " .. si[2] .. " to start this quest.")
              or (si[3] and #si[3] > 0) and ("Kill " .. from .. " and loot " .. si[2] .. ": it starts this quest.")
              or ("Pick up " .. si[2] .. " here: it starts this quest.")
            l.wp = { p[1], p[2], p[3], from }
          elseif d.bi and d.e and RG.HasBringItems(d) then
            -- its items are in your bags: talking to the giver hands them in
            l.act, l.npc, l.bi = "turnin", d.e[4], true
            l.wp = { d.e[1], d.e[2], d.e[3], d.e[4] ~= "" and d.e[4] or d.n }
          elseif d.bi and RG.BringFarmable(d) then
            -- its items drop around here (QuestBlocked lets it through only then): collect them first, then hand them
            -- in as you take it (Salve via Hunting: 6 Corrupted Soul Shards from the oozes and owls)
            local f = RG.BringFarmable(d)[1]
            local count = (C_Item and C_Item.GetItemCount) or GetItemCount
            local have = count and count(f.item) or 0
            l.act, l.farm, l.npc = "doing", true, f.o[2]
            l.prog = math.min(have, f.need) .. "/" .. f.need
            local p = f.o[4][1]
            l.wp = { p[1], p[2], p[3], f.o[2] }
          else
            l.act, l.npc = "pickup", d.s and d.s[4]
            l.noGiver = not d.s
            l.wp = d.s and { d.s[1], d.s[2], d.s[3], d.s[4] ~= "" and d.s[4] or d.n }
          end
        end
        out[#out + 1] = l
      end
    end
  end
  -- What can be done on the step's own map (or the one you're on) comes first; a hand-in or an objective in another
  -- zone waits until you go there (it's batched with the next trip instead of sending you back and forth)
  local hub = RG.StepWaypoint and RG.StepWaypoint(entry, i)
  local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  for k, l in ipairs(out) do
    l._k = k
    l.away = (l.wp and hub and l.wp[1] ~= hub[1] and l.wp[1] ~= here) and true or nil
  end
  -- (the Ordered Guide, RG.TRY.visit: a hand-in, or a quest with nothing left to do but in another zone, waits when the
  -- guide is going to that zone anyway; it's done on that visit. Smart.lua RG.TripWaits)
  if not every and not raw and RG.TRY and (RG.TRY.visit or RG.TRY.errand) and RG.TripWaits then
    for _, l in ipairs(out) do
      local z, city
      if l.act == "turnin" and not l.bi and l.wp then
        z = RG.TripWaits(entry, l.wp)
        -- (RG.TRY.errand: one in a capital waits until you pass it, Smart.lua RG.ErrandWaits)
        if not z then city = RG.ErrandWaits(l.id, l.wp) end
      elseif l.act == "doing" and not l.farm then z = RG.QuestWaits(entry, l.name) end
      if z then l.visit, l.visitAct, l.act, l.npc = z, l.act, "later", "on your visit to " .. z
      elseif city then l.visit, l.visitAct, l.act, l.npc = city, l.act, "later", "when you pass " .. city end
    end
  end
  table.sort(out, function(a, b)
    if (a.away or false) ~= (b.away or false) then return not a.away end
    if a.act ~= b.act then return ACT_ORDER[a.act] < ACT_ORDER[b.act] end
    return a._k < b._k
  end)
  local text = RG.STEPS[key] and RG.STEPS[key][i] or ""
  local place, levels = text:gsub("^At ", ""):match("^(.-) %((levels? [%d%-]+)%)")
  if place then place = place:gsub("^the ", "The ", 1) end
  return out, doneN, total, place, levels
end

-- True once every quest for a dungeon is turned in (nothing left to collect or do there).
-- Quests from the data whose earlier steps you haven't done yet don't count.
function RG.QuestPrereqsMet(id)
  local d = id and RG.QDATA and RG.QDATA[id]
  if not d then return true end
  local done = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
  if not done then return true end
  local why = RG.QuestBlocked(id, d, done)
  if why and not why:find("^at level") then return false end
  return (d.r or 1) <= (UnitLevel("player") or 1) + 2
end
function RG.DungeonQuestsDone(dq)
  if not (dq and dq.quests and #dq.quests > 0 and RG.QuestState) then return false end
  local anyDone = false
  for _, q in ipairs(dq.quests) do
    if RG.QuestState((q[1]:gsub("%s*%(.-%)$", ""))) == "done" then anyDone = true
    elseif not q.id or RG.QuestPrereqsMet(q.id) then return false end
  end
  return anyDone   -- quests you can't take yet don't count as finished
end


-- ---------------------------------------------------------------------------
-- Frame
-- ---------------------------------------------------------------------------
-- Tracker text: Inter like the window, with the game's narrow font as the fallback (and as an option).
local ARIAL = "Fonts\\ARIALN.TTF"
local function tfont(fs, size)
  if RG.Opt("trackerInter") and not RG.trInterBad and RG.FONTS then
    if fs:SetFont(RG.FONTS.medium, size, "") then return end
  end
  fs:SetFont(ARIAL, size, "")
end
-- a font that lays text out at no width is broken here: stop using it. Only when the game's font gives the same text a
-- width: a line can measure nothing for other reasons (a loading screen, a frame not laid out yet), and blaming Inter
-- then switched the tracker to the game font for the rest of the session.
local function tcheck(fs, text)
  if text and text ~= "" and not RG.trInterBad and RG.Opt("trackerInter") and (fs:GetStringWidth() or 0) < 1 then
    local path, size, flags = fs:GetFont()
    fs:SetFont(ARIAL, size or 12, ""); fs:SetText(""); fs:SetText(text)
    if (fs:GetStringWidth() or 0) >= 1 then
      RG.trInterBad = true
    elseif path then
      fs:SetFont(path, size or 12, flags or ""); fs:SetText(""); fs:SetText(text)
    end
  end
end

-- A small right-click menu of our own (not a Blizzard dropdown, so nothing can be blocked or tainted).
local menuFrame, menuCatcher
function RG.ShowMenu(entries, title, anchor)
  if not entries or #entries == 0 then return end
  if not menuFrame then
    menuFrame = CreateFrame("Frame", "WaypathMenu", UIParent, "BackdropTemplate")
    menuFrame:SetFrameStrata("FULLSCREEN_DIALOG"); menuFrame:SetClampedToScreen(true)
    framed(menuFrame, P.panel, P.border, 1)
    menuFrame.btns = {}
    menuCatcher = CreateFrame("Button", nil, UIParent)
    menuCatcher:SetAllPoints(UIParent); menuCatcher:SetFrameStrata("FULLSCREEN"); menuCatcher:RegisterForClicks("AnyUp")
    menuCatcher:SetScript("OnClick", function() menuFrame:Hide() end)
    menuFrame:SetScript("OnHide", function() menuCatcher:Hide() end)
    menuFrame:Hide(); menuCatcher:Hide()
    tinsert(UISpecialFrames, "WaypathMenu")
  end
  for _, b in ipairs(menuFrame.btns) do b:Hide() end
  local y, wMax, midW, midR = 8, 150, 0, 0
  -- e: the entry, for its extras (right: text on the right; mid: a short column left of it; note: a second, smaller
  -- line; gap: space above it; fold: a heading you can click)
  local function row(i, text, fn, head, e)
    local b = menuFrame.btns[i]
    if not b then
      b = CreateFrame("Button", nil, menuFrame)
      b:SetHeight(20)
      b.t = b:CreateFontString(nil, "OVERLAY"); b.t:SetPoint("LEFT", 10, 0); b.t:SetJustifyH("LEFT")
      b.r = b:CreateFontString(nil, "OVERLAY"); b.r:SetPoint("TOPRIGHT", -10, -5); b.r:SetJustifyH("RIGHT")
      b.n = b:CreateFontString(nil, "OVERLAY"); b.n:SetPoint("TOPLEFT", 27, -19); b.n:SetJustifyH("LEFT")
      b.m = b:CreateFontString(nil, "OVERLAY"); b.m:SetJustifyH("RIGHT")
      -- (a light gold wash: the highlight is drawn over the words, so a solid colour hides the line under the mouse)
      b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(0.80, 0.60, 0.28, 0.12)
      b.t:SetTextColor(P.ink[1], P.ink[2], P.ink[3]); b.r:SetTextColor(P.muted[1], P.muted[2], P.muted[3])
      b:RegisterForClicks("LeftButtonUp")
      b:SetScript("OnClick", function(self) menuFrame:Hide(); if self.fn then pcall(self.fn) end end)
      b:SetScript("OnEnter", function(self) if self.fn then self.t:SetTextColor(P.light[1], P.light[2], P.light[3]) end end)
      b:SetScript("OnLeave", function(self) self.t:SetTextColor(P.ink[1], P.ink[2], P.ink[3]) end)
      menuFrame.btns[i] = b
    end
    local right, note, fold, mid = e and e.right, e and e.note, e and e.fold, e and e.mid
    local small = head and not fold
    if RG.Font then
      RG.Font(b.t, small and "regular" or "medium", small and 11 or 12); RG.Font(b.r, "regular", 11); RG.Font(b.n, "regular", 11); RG.Font(b.m, "regular", 11)
    else
      b.t:SetFont("Fonts\\ARIALN.TTF", 12, ""); b.r:SetFont("Fonts\\ARIALN.TTF", 11, ""); b.n:SetFont("Fonts\\ARIALN.TTF", 11, "")
      b.m:SetFont("Fonts\\ARIALN.TTF", 11, "")
    end
    b.t:SetText(text); b.fn = (not head or fold) and fn or nil
    b.r:SetText(right or ""); b.n:SetText(note or ""); b.m:SetText(mid or "")
    -- (the middle column lines up down the menu: it sits left of the widest text on the right of a line that has one)
    if mid then
      midW = math.max(midW, b.m:GetStringWidth() or 24)
      midR = math.max(midR, b.r:GetStringWidth() or 60)
    end
    b.t:ClearAllPoints()
    if note then b.t:SetPoint("TOPLEFT", 10, -4) else b.t:SetPoint("LEFT", 10, 0) end
    b.hl:SetShown(not head or b.fn ~= nil)
    local h = note and 34 or 20
    if e and e.gap then y = y + 6 end
    b:SetHeight(h)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", 4, -y); b:SetPoint("TOPRIGHT", -4, -y)
    b:Show()
    b.wT, b.wR, b.mid = (b.t:GetStringWidth() or 100) + 28, right and ((b.r:GetStringWidth() or 30) + 16) or 0, mid and true or false
    wMax = math.max(wMax, b.wT + b.wR, note and ((b.n:GetStringWidth() or 100) + 45) or 0)
    y = y + h
  end
  local i = 0
  menuFrame.seps = menuFrame.seps or {}
  for _, t in ipairs(menuFrame.seps) do t:Hide() end
  local nsep = 0
  if title then i = i + 1; row(i, GREY .. title .. "|r", nil, true) end
  -- (an entry { text, fn }; { text, head = true } is a heading, { text, off = true } a greyed-out line,
  -- { text, fn, fold = true } a heading you can click, in its own colours)
  for _, e in ipairs(entries) do
    if e.sep then
      -- (a hairline between groups of lines)
      nsep = nsep + 1
      local t = menuFrame.seps[nsep]
      if not t then t = menuFrame:CreateTexture(nil, "ARTWORK"); t:SetHeight(1); menuFrame.seps[nsep] = t end
      t:SetColorTexture(P.line[1], P.line[2], P.line[3], 1)
      t:ClearAllPoints(); t:SetPoint("TOPLEFT", 4, -(y + 4)); t:SetPoint("TOPRIGHT", -4, -(y + 4)); t:Show()
      y = y + 9
    else
    i = i + 1
    if e.fold then row(i, e[1], e[2], true, e)
    elseif e.head then row(i, GREY .. e[1] .. "|r", nil, true, e)
    elseif e.off then row(i, "|cff6a6a6a" .. e[1] .. "|r", nil, true, e)
    else row(i, e[1], e[2], nil, e) end
    end
  end
  for n = 1, i do
    local b = menuFrame.btns[n]
    if b.mid then
      b.m:ClearAllPoints(); b.m:SetPoint("TOPRIGHT", -(10 + midR + 14), -5)
      wMax = math.max(wMax, b.wT + midW + 14 + midR + 26)
    end
  end
  menuFrame:SetSize(wMax, y + 8)
  -- (one taller than the screen is drawn smaller, so its last lines can still be reached)
  local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
  local fit = (type(sh) == "number" and sh > 100 and y + 8 > sh - 16) and (sh - 16) / (y + 8) or 1
  menuFrame:SetScale(fit)
  if anchor and anchor.GetBottom then
    menuFrame:ClearAllPoints()
    -- (a wide one under something near the right edge of the screen hangs from its right corner, not off the screen)
    local left = anchor.GetLeft and anchor:GetLeft()
    local as, us = anchor.GetEffectiveScale and anchor:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if type(left) == "number" and type(as) == "number" and type(us) == "number" and us > 0 and type(sw) == "number"
        and left * as / us + wMax * fit > sw then
      menuFrame:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
    else
      menuFrame:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    end
    menuCatcher:Show(); menuFrame:Show()
    return
  end
  local cx, cy = GetCursorPosition()
  local s = UIParent:GetEffectiveScale()
  if type(s) ~= "number" or s <= 0 then s = 1 end
  if type(cx) ~= "number" or type(cy) ~= "number" then cx, cy = 600, 600 end
  menuFrame:ClearAllPoints(); menuFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", cx / s / fit - 6, cy / s / fit + 6)
  menuCatcher:Show(); menuFrame:Show()
end

local function line(i)
  if lines[i] then return lines[i] end
  local b = CreateFrame("Button", nil, tr.body)
  b:SetWidth(W - 24)
  b.text = b:CreateFontString(nil, "OVERLAY"); b.text:SetFont("Fonts\\ARIALN.TTF", 13, ""); b.text:SetPoint("TOPLEFT", 16, 0); b.text:SetWidth(W - 44); b.text:SetJustifyH("LEFT"); b.text:SetWordWrap(true)
  b.right = b:CreateFontString(nil, "OVERLAY"); b.right:SetFont("Fonts\\ARIALN.TTF", 10, ""); b.right:SetPoint("TOPRIGHT", 0, -1); b.right:SetJustifyH("RIGHT")
  b.right:SetShadowColor(0, 0, 0, 0.9); b.right:SetShadowOffset(1, -1)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetPoint("TOPLEFT", -4, 1); b.hl:SetPoint("BOTTOMRIGHT", 4, -1); b.hl:SetColorTexture(1, 1, 1, 0.06)
  b.box = b:CreateTexture(nil, "ARTWORK"); b.box:SetSize(12, 12); b.box:SetPoint("TOPLEFT", 0, -1)
  b.check = b:CreateTexture(nil, "OVERLAY"); b.check:SetSize(12, 12); b.check:SetPoint("CENTER", b.box, "CENTER", 0, 0); b.check:SetTexture("Interface\\AddOns\\Waypath\\Media\\Check"); b.check:SetVertexColor(0.05, 0.07, 0.07, 1)
  -- a route step's number in its ring, and the band behind the step you're on
  b.num = b:CreateFontString(nil, "OVERLAY"); b.num:SetFont("Fonts\\ARIALN.TTF", 9, ""); b.num:SetPoint("CENTER", b.box, "CENTER", 0, 0); b.num:Hide()
  b.band = b:CreateTexture(nil, "BACKGROUND"); b.band:SetPoint("TOPLEFT", -6, 2); b.band:SetPoint("BOTTOMRIGHT", 6, -3); b.band:SetColorTexture(P.gold[1], P.gold[2], P.gold[3], 0.07); b.band:Hide()
  -- a section's header: a hairline over it, its title a small label, the fold mark on the right
  b.secF = b:CreateTexture(nil, "BORDER"); b.secF:SetHeight(1); b.secF:SetPoint("TOPLEFT", 0, 3); b.secF:SetPoint("TOPRIGHT", 0, 3)
  b.secF:SetColorTexture(P.line[1], P.line[2], P.line[3], 1); b.secF:Hide()
  b.fold = b:CreateFontString(nil, "OVERLAY"); b.fold:SetFont("Fonts\\ARIALN.TTF", 13, ""); b.fold:SetPoint("TOPRIGHT", -2, -4)
  b.fold:SetTextColor(P.brass[1], P.brass[2], P.brass[3]); b.fold:Hide()
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnClick", function(self, btn)
    if btn == "RightButton" and self.menu and IsShiftKeyDown and IsShiftKeyDown() then RG.ShowMenu(self.menu()); return end   -- Shift + right-click: more options
    if btn == "RightButton" and self.onRightClick then self.onRightClick(); return end
    if btn == "LeftButton" and self.wpClick then
      -- a place: the line itself is the button. Your own click (tick, open) still runs; a plain click also sends the arrow.
      -- if your click already pinned this spot (Follow), the arrow is on: toggling it again would switch it straight off
      local was = RG.ArrowTarget and RG.ArrowTarget(self.wpClick)
      if self.onClick then self.onClick() end
      if not (IsShiftKeyDown and IsShiftKeyDown()) then
        if not was and RG.ArrowTarget and RG.ArrowTarget(self.wpClick) then
          if RG.RefreshArrow then RG.RefreshArrow() end
        else
          RG.ArrowTo(self.wpClick)
        end
      end
      return
    end
    if self.onDoubleClick then
      -- wait a moment so a double-click doesn't also do the single-click action
      local now = GetTime()
      if self.pending and now - self.pending < 0.3 then self.pending = nil; self.onDoubleClick(); return end
      self.pending = now
      local single = self.onClick
      C_Timer.After(0.3, function() if self.pending == now then self.pending = nil; if single then single() end end end)
      return
    end
    if self.onClick then self.onClick() end
  end)
  b:SetScript("OnEnter", function(self)
    local tip = self.tip
    if self.tipFn then local ok, t = pcall(self.tipFn); if ok and t then tip = t end end
    if tip then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(tip, 1, 1, 1, 1, true); GameTooltip:Show() end
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  lines[i] = b
  return b
end

local function build()
  tr = CreateFrame("Frame", "WaypathTracker", UIParent, "BackdropTemplate")
  tr:SetWidth(W); tr:SetClampedToScreen(true); tr:SetMovable(true); tr:EnableMouse(true); tr:SetFrameStrata("MEDIUM")
  -- one dark sheet with a thin brass edge
  framed(tr, P.panel, P.border, RG.db.trackerAlpha or 0.92)
  tr.headBg = tr:CreateTexture(nil, "BACKGROUND", nil, -7); tr.headBg:SetPoint("TOPLEFT", 1, -1); tr.headBg:SetPoint("TOPRIGHT", -1, -1); tr.headBg:SetHeight(33)
  tr.headBg:SetColorTexture(P.head[1], P.head[2], P.head[3], 1)
  tr.headLine = tr:CreateTexture(nil, "BORDER"); tr.headLine:SetPoint("TOPLEFT", 1, -34); tr.headLine:SetPoint("TOPRIGHT", -1, -34); tr.headLine:SetHeight(1)
  tr.headLine:SetColorTexture(P.line[1], P.line[2], P.line[3], 1)
  local pos = RG.db.trackerPos
  if pos then tr:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else tr:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -260) end
  -- (a place saved by its middle or bottom made the tracker grow upwards, over whatever sits above it: pin its top)
  if pos and not tostring(pos[1]):find("^TOP") and C_Timer and C_Timer.After then C_Timer.After(0, function() pcall(RG.TrackerSavePos) end) end
  tr:RegisterForDrag("LeftButton")
  -- Dragging: a drag always ends when the button is let go. (It used to be left going when it ended in combat, and
  -- the tracker then followed the mouse until /reload: nothing on it is protected, so it can stop at any time.) While
  -- it moves, a check every fifth of a second ends it too once the button is up, whatever swallowed the release.
  local dragTicker
  local function dragEnd()
    if dragTicker then dragTicker:Cancel(); dragTicker = nil end
    tr:StopMovingOrSizing()
    pcall(RG.TrackerSavePos)
  end
  local function dragBegin()
    if RG.Opt("trackerLocked") or (RG.TrackerFrozen and RG.TrackerFrozen()) then return end
    tr:StartMoving()
    if dragTicker then dragTicker:Cancel() end
    if C_Timer and C_Timer.NewTicker and IsMouseButtonDown then
      dragTicker = C_Timer.NewTicker(0.2, function() if not IsMouseButtonDown("LeftButton") then dragEnd() end end)
    end
  end
  tr:SetScript("OnDragStart", dragBegin)
  -- Ctrl + mouse wheel: size  ·  Shift + mouse wheel: width
  tr:EnableMouseWheel(true)
  tr:SetScript("OnMouseWheel", function(self, delta)
    if IsControlKeyDown and IsControlKeyDown() then
      RG.db.trackerScale = math.max(0.6, math.min(1.6, (RG.db.trackerScale or 1) + delta * 0.05))
    elseif IsAltKeyDown and IsAltKeyDown() then
      RG.db.trackerAlpha = math.max(0.15, math.min(0.95, (RG.db.trackerAlpha or 0.5) + delta * 0.05))
    elseif IsShiftKeyDown and IsShiftKeyDown() then
      RG.db.trackerWidth = math.max(240, math.min(560, (RG.db.trackerWidth or 300) + delta * 20))
    else
      -- the mouse wheel on its own: scroll the list
      if RG.TrackerScrollBy then RG.TrackerScrollBy(delta) end
      return
    end
    RG.RefreshTracker()
  end)
  tr:SetScript("OnDragStop", dragEnd)
  -- Edit Mode / /wp move shows it with the other pop-ups (it keeps its own saved place, by its top-right corner)
  if RG.RegisterMover then
    RG.RegisterMover(tr, "tracker", "Tracker", nil, nil, { own = {
      apply = function(f)
        local p = RG.db.trackerPos
        f:ClearAllPoints()
        if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -260) end
      end,
      save = function() RG.TrackerSavePos() end,
      reset = function() RG.db.trackerPos = nil end,
    } })
  end

  -- The header: what the tracker follows (click for the menu: the guide, zone quests, your quest log, professions),
  -- a line about it under that (in zone quests: the zone, click to pick another), and the buttons on the right.
  -- The current step sits under the header (StepView.lua), then the list.
  -- the crest: the arrow in a brass ring
  local cdisc = tr:CreateTexture(nil, "ARTWORK"); cdisc:SetSize(22, 22); cdisc:SetPoint("TOPLEFT", 8, -6); cdisc:SetTexture("Interface\\AddOns\\Waypath\\Media\\Disc")
  cdisc:SetVertexColor(P.btn[1], P.btn[2], P.btn[3], 1)
  local cring = tr:CreateTexture(nil, "ARTWORK", nil, 1); cring:SetAllPoints(cdisc); cring:SetTexture("Interface\\AddOns\\Waypath\\Media\\Ring")
  cring:SetVertexColor(P.ring[1], P.ring[2], P.ring[3], 1)
  local crest = tr:CreateTexture(nil, "OVERLAY"); crest:SetSize(11, 11); crest:SetPoint("CENTER", cdisc, "CENTER", 0, 0); crest:SetTexture("Interface\\AddOns\\Waypath\\Media\\Icons\\Arrow"); crest:SetVertexColor(P.light[1], P.light[2], P.light[3], 1)
  tr.crest = crest
  -- (the old top line's texts: kept for anything that sets them, never shown)
  tr.title = RG.NewText(tr, "GameFontNormal"); tr.title:Hide()
  tr.goal = RG.NewText(tr, "GameFontHighlightSmall"); tr.goal:Hide()
  tr.dist = RG.NewText(tr, "GameFontHighlightSmall"); tr.dist:Hide()
  local function dragFrom(f)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", dragBegin)
    f:SetScript("OnDragStop", dragEnd)
  end
  RG.TrackerDragFrom = dragFrom
  local mb = CreateFrame("Button", nil, tr); mb:SetHeight(22); mb:SetPoint("TOPLEFT", 34, -6); mb:SetPoint("TOPRIGHT", -88, -6)
  mb.text = mb:CreateFontString(nil, "OVERLAY"); mb.text:SetPoint("LEFT", 2, 0); mb.text:SetJustifyH("LEFT"); mb.text:SetWordWrap(false)
  dfont(mb.text, 15)
  mb.text:SetTextColor(P.gold[1], P.gold[2], P.gold[3]); mb.text:SetShadowColor(0, 0, 0, 0.9); mb.text:SetShadowOffset(1, -1)
  mb.chev = mb:CreateTexture(nil, "OVERLAY"); mb.chev:SetSize(10, 10); mb.chev:SetPoint("LEFT", mb.text, "RIGHT", 5, -1)
  mb.chev:SetTexture("Interface\\AddOns\\Waypath\\Media\\Icons\\FoldRight"); mb.chev:SetVertexColor(P.brass[1], P.brass[2], P.brass[3])
  if mb.chev.SetRotation then pcall(mb.chev.SetRotation, mb.chev, -math.pi / 2) end
  mb.hl = mb:CreateTexture(nil, "HIGHLIGHT"); mb.hl:SetAllPoints(); mb.hl:SetColorTexture(1, 1, 1, 0.04)
  mb:SetScript("OnClick", function(self) if RG.TrackerModeMenu then RG.TrackerModeMenu(self) end end)
  mb:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText("What the tracker follows", P.gold[1], P.gold[2], P.gold[3])
    GameTooltip:AddLine("Click: the ordered guide, one zone's quests, your quest log, your professions, a dungeon's quests, raid prep, your gear, or the library books and other quest lines (Misc).", 1, 1, 1, true)
    GameTooltip:AddLine(RG.Opt("trackerLocked") and "Locked (unlock in Settings)" or "Drag to move the tracker", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Mouse wheel: scroll the list  ·  Ctrl / Shift / Alt + wheel: size, width, see-through", 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  mb:SetScript("OnLeave", function() GameTooltip:Hide() end)
  dragFrom(mb)
  tr.modeBtn = mb
  -- the line under it
  -- (the button is the box: as wide as its text and caret, set as the text changes; what it counts sits at the
  -- tracker's right edge)
  local cx = CreateFrame("Button", nil, tr); cx:SetHeight(20); cx:SetPoint("TOPLEFT", 4, -40); cx:SetWidth(120)
  cx.boxF = framed(cx, nil, nil)
  cx.box = cx.boxF   -- (the old name)
  cx.right = cx:CreateFontString(nil, "OVERLAY"); cx.right:SetPoint("RIGHT", tr, "TOPRIGHT", -8, -50); cx.right:SetJustifyH("RIGHT"); cx.right:SetWordWrap(false)
  cx.left = cx:CreateFontString(nil, "OVERLAY"); cx.left:SetPoint("LEFT", 8, 0); cx.left:SetJustifyH("LEFT"); cx.left:SetWordWrap(false)
  tfont(cx.left, 11.5); tfont(cx.right, 11)
  cx.left:SetTextColor(P.muted[1], P.muted[2], P.muted[3]); cx.right:SetTextColor(P.muted[1], P.muted[2], P.muted[3])
  cx.chev = cx:CreateTexture(nil, "OVERLAY"); cx.chev:SetSize(9, 9); cx.chev:SetPoint("LEFT", cx.left, "RIGHT", 6, -1)
  cx.chev:SetTexture("Interface\\AddOns\\Waypath\\Media\\Icons\\FoldRight"); cx.chev:SetVertexColor(P.brass[1], P.brass[2], P.brass[3])
  if cx.chev.SetRotation then pcall(cx.chev.SetRotation, cx.chev, -math.pi / 2) end
  cx.chev:Hide()
  cx.hl = cx:CreateTexture(nil, "HIGHLIGHT"); cx.hl:SetPoint("TOPLEFT", 1, -1); cx.hl:SetPoint("BOTTOMRIGHT", -1, 1); cx.hl:SetColorTexture(1, 1, 1, 0.05)
  cx:SetScript("OnClick", function(self) if self.onClick then self.onClick(self) end end)
  cx:SetScript("OnEnter", function(self) if self.tip then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show() end end)
  cx:SetScript("OnLeave", function() GameTooltip:Hide() end)
  dragFrom(cx)
  tr.ctx = cx

  -- the buttons on the right: quiet icons, lit when you point at them
  local function hdrBtn(label, x, fn, tip)
    local b = CreateFrame("Button", nil, tr); b:SetSize(22, 22); b:SetPoint("TOPRIGHT", x, -6)
    b.t = b:CreateFontString(nil, "OVERLAY"); b.t:SetFont("Fonts\\ARIALN.TTF", 16, ""); b.t:SetPoint("CENTER", 0, 1); b.t:SetText(label)
    b.t:SetTextColor(P.brass[1], P.brass[2], P.brass[3])
    b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetPoint("TOPLEFT", 1, -1); b.hl:SetPoint("BOTTOMRIGHT", -1, 1); b.hl:SetColorTexture(0.80, 0.60, 0.28, 0.12)
    b:SetScript("OnClick", fn)
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(tip); GameTooltip:Show() end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
  end
  tr.min = hdrBtn("-", -6, function() RG.db.trackerCollapsed = not RG.db.trackerCollapsed; RG.RefreshTracker() end, "Collapse or expand", true)
  local g = hdrBtn("", -32, function()
    local v = RG.TrackerView and RG.TrackerView() or "guide"
    local tab = (v == "prof" and "prof") or (v == "dungeon" and "dungeons") or (v == "raid" and ((RG.RaidGo and RG.RaidGo()) and "raids" or "raidprep")) or (v == "gear" and "guide") or (v == "misc" and "misc") or "journey"
    if tab == "dungeons" and RG.ShowDungeon then RG.ShowDungeon(RG.PrepDungeon(), "quests")
    elseif RG.ShowTab then RG.ShowTab(tab) elseif RG.ToggleUI then RG.ToggleUI() end
  end, "Open the full guide")
  tr.guideBtn = g
  local gi = g:CreateTexture(nil, "OVERLAY"); gi:SetSize(13, 13); gi:SetPoint("CENTER"); gi:SetTexture("Interface\\AddOns\\Waypath\\Media\\Icons\\Journey"); gi:SetVertexColor(P.brass[1], P.brass[2], P.brass[3])
  -- arrow on/off switch
  local ab = CreateFrame("Button", nil, tr); ab:SetSize(22, 22); ab:SetPoint("TOPRIGHT", -58, -6)
  ab.hl = ab:CreateTexture(nil, "HIGHLIGHT"); ab.hl:SetPoint("TOPLEFT", 1, -1); ab.hl:SetPoint("BOTTOMRIGHT", -1, 1); ab.hl:SetColorTexture(0.80, 0.60, 0.28, 0.12)
  ab.icon = ab:CreateTexture(nil, "OVERLAY"); ab.icon:SetSize(12, 12); ab.icon:SetPoint("CENTER"); ab.icon:SetTexture("Interface\\AddOns\\Waypath\\Media\\Icons\\Arrow")
  ab:SetScript("OnClick", function(self)
    -- (the same switch as the Settings choice and the key: RG.ToggleArrow, Speed.lua)
    RG.ToggleArrow()
    if PlaySound and SOUNDKIT and RG.Opt("sounds") then pcall(PlaySound, SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115) end
    if self:IsMouseOver() then self:GetScript("OnEnter")(self) end
  end)
  ab:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Arrow: " .. (RG.Opt("arrow") and "on" or "off"))
    GameTooltip:AddLine("Click to turn the waypoint arrow " .. (RG.Opt("arrow") and "off" or "on") .. ".", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  ab:SetScript("OnLeave", function() GameTooltip:Hide() end)
  tr.arrowBtn = ab

  -- the level bar along the bottom: your level and how far into it, the time to the next one, and the XP bar
  tr.footBg = tr:CreateTexture(nil, "BACKGROUND", nil, -7); tr.footBg:SetPoint("BOTTOMLEFT", 1, 1); tr.footBg:SetPoint("BOTTOMRIGHT", -1, 1); tr.footBg:SetHeight(FOOT_H - 1)
  tr.footBg:SetColorTexture(P.foot[1], P.foot[2], P.foot[3], 1)
  tr.footLine = tr:CreateTexture(nil, "BORDER"); tr.footLine:SetPoint("BOTTOMLEFT", 1, FOOT_H); tr.footLine:SetPoint("BOTTOMRIGHT", -1, FOOT_H); tr.footLine:SetHeight(1)
  tr.footLine:SetColorTexture(P.line[1], P.line[2], P.line[3], 1)
  tr.lvl = tr:CreateFontString(nil, "OVERLAY"); tr.lvl:SetPoint("BOTTOMLEFT", 9, 15); tr.lvl:SetJustifyH("LEFT"); tfont(tr.lvl, 10.5)
  tr.lvl:SetTextColor(P.muted[1], P.muted[2], P.muted[3])
  tr.eta = tr:CreateFontString(nil, "OVERLAY"); tr.eta:SetPoint("BOTTOMRIGHT", -9, 15); tr.eta:SetJustifyH("RIGHT"); tfont(tr.eta, 10.5)
  tr.eta:SetTextColor(P.muted[1], P.muted[2], P.muted[3])
  local xpBox = CreateFrame("Frame", nil, tr); xpBox:SetHeight(6); xpBox:SetPoint("BOTTOMLEFT", 8, 6); xpBox:SetPoint("BOTTOMRIGHT", -8, 6)
  framed(xpBox, P.dark, nil)
  tr.xpBox = xpBox
  tr.xp = xpBox:CreateTexture(nil, "ARTWORK"); tr.xp:SetHeight(4); tr.xp:SetPoint("TOPLEFT", 1, -1)
  tr.xp:SetColorTexture(P.xp[1], P.xp[2], P.xp[3], 1)
  tr.rest = xpBox:CreateTexture(nil, "ARTWORK", nil, -1); tr.rest:SetHeight(4); tr.rest:SetPoint("TOPLEFT", tr.xp, "TOPRIGHT", 0, 0)
  tr.rest:SetColorTexture(0.3, 0.52, 0.9, 0.55); tr.rest:Hide()
  tr.foot = RG.NewText(tr, "GameFontHighlightSmall"); tr.foot:Hide()
  tr.pct = RG.NewText(tr, "GameFontHighlightSmall"); tr.pct:Hide()

  local sep = tr:CreateTexture(nil, "ARTWORK"); sep:SetHeight(1); sep:SetPoint("TOPLEFT", 1, -50); sep:SetPoint("TOPRIGHT", -1, -50); sep:SetColorTexture(P.line[1], P.line[2], P.line[3], 1); tr.sep = sep
  -- the rows live on a scroll child: the list scrolls once it is taller than its cap (TrackerExtras.lua)
  -- (it starts under the header and the current step: RG.TrackerTop)
  tr.scroll = CreateFrame("ScrollFrame", nil, tr); tr.scroll:SetPoint("TOPLEFT", 12, -56); tr.scroll:SetWidth(W - 24); tr.scroll:SetHeight(10)
  tr.body = CreateFrame("Frame", nil, tr.scroll); tr.body:SetWidth(W - 24); tr.body:SetHeight(10)
  tr.scroll:SetScrollChild(tr.body)
  lines = {}
  tr.rowList = lines
end

-- The dungeon quests list (view "dungeon") comes in groups (RG.PrepList's), each under a line with its name. A group
-- folds with a click on that line, for this session only: they're all open again at every login and /reload.
local PREP_GROUP = { now = "To do now", key = "For the key", other = "Needs another dungeon first", wait = "Needs an earlier quest", level = "Needs a level",
  have = "In your log, kept for the run", inside = "Picked up in the run", handin = "Hand in after the run", out = "To do outside the dungeon", after = "After the run" }
local prepFold = {}
-- Sections fold with a click on their header (remembered between sessions).
-- Professions and Reminders start folded so the tracker stays calm; a click opens them and remembers
local DEFAULT_FOLD = { profs = true, reminders = true }
local function folded(key)
  if not key then return nil end
  local v = RG.db.trackerFold and RG.db.trackerFold[key]
  -- beside Questie's own quest tracker the quest list starts folded (one click opens it), so the two don't repeat each other
  if v == nil and key == "quests" and RG.QuestieDoes and RG.QuestieDoes("tracker") then return true end
  if v == nil then return DEFAULT_FOLD[key] end
  return v
end
local function fontSize(base) return math.floor(base * ((RG.db.textSize or 1.2) / 1.2) + 0.5) end
-- How far down the list starts: under the header (what it follows, and the line under that) and the current step.
-- ---------------------------------------------------------------------------
-- The plan strip (the Ordered Guide on its planned order: the user's picks of the mockups T-A, T-B and T-C,
-- 2026-12-21; PlanView.lua). Between the header and the step card:
--   (T-A, where you are on the stop, was dropped 2026-12-21: the user found the tracker too tall. The line under the
--     header says the zone and "stop N of M")
--   past the stop's level: the catch-up offer in its own box, Catch up / See what goes / x; after it, what it did and
--     Undo (T-C);
--   the next dungeon in a purple card, what's left before its run, and a tick for each of its quests (T-B; its x
--     hides it).
-- ---------------------------------------------------------------------------
local PLAN_Y = HEAD_H + 2   -- (under the header and its line, which says the zone, the stop and "no dungeons")
local planH = 0
local BANNER_S = 60   -- (how long "Caught up..." and its Undo stay on the tracker)
local stripDun   -- (the dungeon on the strip's card: Coming up leaves it out)
local function hexc(h) return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 } end
local PC = { where = hexc("211810"), whereEdge = hexc("3a2c1c"), seg = hexc("b8893a"), segOff = hexc("3a2c1c"), dim = hexc("a8987a"),
  planGold = hexc("e0b85a"), offer = hexc("2b2015"), offerEdge = hexc("b8893a"), offerText = hexc("d8c9a8"), title = hexc("f0c75e"),
  hot = hexc("3a2a14"), btn = hexc("231a10"), btnEdge = hexc("4a3822"), done = hexc("1b2414"), doneEdge = hexc("4f7a3a"), doneText = hexc("9fe08a"),
  dun = hexc("241a2e"), dunEdge = hexc("6b4f8f"), dunMark = hexc("c79bff"), dunTitle = hexc("e2cfff"), dunSub = hexc("b9a9d4"), white = { 1, 1, 1 } }
local function ptext(parent, col)
  local fs = parent:CreateFontString(nil, "OVERLAY"); fs:SetJustifyH("LEFT"); fs:SetJustifyV("TOP"); fs:SetWordWrap(false)
  if col then fs:SetTextColor(col[1], col[2], col[3]) end
  return fs
end
local function pfont(fs, size, weight) if RG.Font then RG.Font(fs, weight or "medium", fontSize(size)) else fs:SetFont(ARIAL, fontSize(size), "") end end
local function tipOn(f)
  f:SetScript("OnEnter", function(self)
    if self.tip then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show() end
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
local function pbutton(parent)
  local b = CreateFrame("Button", nil, parent)
  b.t = ptext(b); b.t:SetPoint("CENTER", 0, 0); b.t:SetJustifyH("CENTER")
  b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetPoint("TOPLEFT", 1, -1); b.hl:SetPoint("BOTTOMRIGHT", -1, 1); b.hl:SetColorTexture(1, 1, 1, 0.06)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnClick", function(self, btn)
    if btn == "RightButton" then if self.rfn then self.rfn(self) end return end
    if self.fn then self.fn(self) end
  end)
  tipOn(b)
  return b
end
local function buildPlan()
  local F = CreateFrame("Frame", nil, tr)
  F:SetPoint("TOPLEFT", 8, -PLAN_Y); F:SetPoint("TOPRIGHT", -8, -PLAN_Y); F:SetHeight(10)
  -- T-C: the offer, and what a catch up did
  local ob = CreateFrame("Frame", nil, F)
  ob.title, ob.body = ptext(ob, PC.title), ptext(ob, PC.offerText)
  ob.body:SetWordWrap(true)
  ob.go, ob.see, ob.no = pbutton(ob), pbutton(ob), pbutton(ob)
  F.offer = ob
  local db2 = CreateFrame("Frame", nil, F)
  db2.text = ptext(db2, PC.doneText)
  db2.undo = pbutton(db2)
  F.done = db2
  -- T-B: the next dungeon
  local nb = pbutton(F); nb.t:Hide()
  nb.mark = nb:CreateTexture(nil, "ARTWORK"); nb.mark:SetColorTexture(PC.dunMark[1], PC.dunMark[2], PC.dunMark[3], 1)
  if nb.mark.SetRotation then pcall(nb.mark.SetRotation, nb.mark, math.pi / 4) end
  nb.title, nb.sub, nb.lv, nb.count = ptext(nb, PC.dunTitle), ptext(nb, PC.dunSub), ptext(nb, PC.dunTitle), ptext(nb, PC.dunSub)
  nb.lv:SetJustifyH("RIGHT"); nb.count:SetJustifyH("RIGHT")
  nb.x = pbutton(nb)
  nb.ticks = {}
  F.dun = nb
  tr.planF = F
  return F
end
-- segments in a row (a stop's steps, a dungeon's quests): n of them, `lit` lit; one bar when there are too many
local function segments(owner, list, x, y, width, n, lit, on, off, h)
  local one = n > 24 or n < 1
  local count = one and 2 or n
  for i = 1, math.max(#list, count) do
    local s = list[i]
    if i <= count then
      if not s then s = owner:CreateTexture(nil, "ARTWORK"); list[i] = s end
      s:ClearAllPoints(); s:SetHeight(h)
      if one then
        local f = n > 0 and lit / n or 0
        local fw = math.floor(width * f + 0.5)
        if i == 1 then s:SetPoint("TOPLEFT", x, -y); s:SetWidth(math.max(1, fw)); s:SetColorTexture(on[1], on[2], on[3], 1); s:SetShown(fw > 0)
        else s:SetPoint("TOPLEFT", x + fw, -y); s:SetWidth(math.max(1, width - fw)); s:SetColorTexture(off[1], off[2], off[3], 1); s:SetShown(width - fw > 0) end
      else
        local gapW = 2
        local sw = (width - gapW * (n - 1)) / n
        s:SetPoint("TOPLEFT", x + (i - 1) * (sw + gapW), -y); s:SetWidth(math.max(1, sw))
        local c = i <= lit and on or off
        s:SetColorTexture(c[1], c[2], c[3], 1); s:Show()
      end
    elseif s then s:Hide() end
  end
end
-- Lays the strip out; its height (0: nothing to show, the line under the header shows instead)
local function planStrip()
  local w = RG.TrackerView and RG.TrackerView() == "guide" and RG.PlanWhere and RG.PlanWhere() or nil
  if not w then
    if tr.planF then tr.planF:Hide() end
    planH, stripDun = 0, nil
    return 0
  end
  local F = tr.planF or buildPlan()
  local fw = W - 16
  local y = 0
  -- T-C
  local offer = RG.CatchUpOffer and RG.CatchUpOffer()
  local u = RG.PlanUndoable and RG.PlanUndoable()
  if offer then
    local o, sp = F.offer, offer.split
    framed(o, PC.offer, PC.offerEdge)
    pfont(o.title, 13, "semibold"); pfont(o.body, 12)
    o.title:SetText("You're " .. offer.past .. " level" .. (offer.past == 1 and "" or "s") .. " past " .. tostring(w.zone))
    local duns, seen = {}, {}
    for _, k in ipairs(sp.keep) do if k.dungeon and not seen[k.dungeon] then seen[k.dungeon] = true; duns[#duns + 1] = k.dungeon end end
    local nd, nk = #sp.drop, #sp.keep
    local body = "Catch up drops " .. nd .. " quest" .. (nd == 1 and "" or "s") .. " here"
    if nk == 0 then body = body .. " and moves on to the next stop."
    else
      body = body .. " and keeps the " .. (nk == 1 and "one" or tostring(nk)) .. " that " ..
        (#duns > 0 and (table.concat(duns, ", ") .. " and later stops need") or "later stops need") .. "."
    end
    o.body:SetText(body)
    o.title:ClearAllPoints(); o.title:SetPoint("TOPLEFT", 10, -10); o.title:SetWidth(fw - 20)
    o.body:ClearAllPoints(); o.body:SetPoint("TOPLEFT", 10, -(10 + fontSize(13) + 8)); o.body:SetWidth(fw - 20)
    local bh = math.ceil(o.body:GetStringHeight() or fontSize(12) * 2)
    local by = 10 + fontSize(13) + 8 + bh + 9
    local btnH = fontSize(12) + 14
    local xw = 34
    local half = math.floor((fw - 20 - xw - 16) / 2)
    local function btn(b, x, width, label, fill, edge, col, weight)
      framed(b, fill, edge)
      pfont(b.t, 12, weight); b.t:SetText(label); b.t:SetTextColor(col[1], col[2], col[3])
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -by); b:SetSize(width, btnH); b:Show()
    end
    btn(o.go, 10, half, "Catch up", PC.hot, PC.offerEdge, PC.title, "semibold")
    btn(o.see, 10 + half + 8, half, "See what goes", PC.btn, PC.btnEdge, PC.offerText)
    btn(o.no, 10 + 2 * half + 16, xw, "x", PC.btn, PC.btnEdge, PC.dim)
    o.go.fn = function() RG.CatchUp() end
    o.go.tip = "Leave out " .. nd .. " of " .. tostring(w.zone) .. "'s quests for good and keep " .. nk .. ".\n" .. GREY .. "Undo brings them back.|r"
    o.see.fn = function(self) RG.CatchUpMenu(self) end
    o.see.tip = "The quests a catch up leaves out, and the ones it keeps and why."
    o.no.fn = function() RG.CatchUpNo() end
    o.no.tip = "Not now: not offered again for this stop."
    local h = by + btnH + 10
    o:ClearAllPoints(); o:SetPoint("TOPLEFT", 0, -y); o:SetSize(fw, h); o:Show()
    y = y + h + 6
  else F.offer:Hide() end
  -- (what a catch up or a skip did: for a minute, then it goes by itself; /wp undo still works for 10. The user: "does
  -- this banner never go away?", 2026-12-21, when it stayed the whole 10 minutes and until the next redraw)
  -- (one the guide did by itself, RG.CatchUpAuto, stays three minutes: it may come in the middle of a fight's loot)
  local bannerLeft = u and ((u.auto and BANNER_S * 3 or BANNER_S) - ((time and time() or 0) - (u.t or 0))) or 0
  if u and not offer and bannerLeft > 0 then
    local d = F.done
    if d.timerFor ~= u.t and C_Timer and C_Timer.After then
      d.timerFor = u.t
      C_Timer.After(bannerLeft + 0.5, function() if RG.RefreshTracker then RG.RefreshTracker() end end)
    end
    framed(d, PC.done, PC.doneEdge)
    pfont(d.text, 12.5)
    local what = (u.kind == "catchup" and u.auto and ("Caught up, " .. tostring(u.auto) .. " levels past: " .. tostring(u.dropped) .. " dropped"))
      or (u.kind == "catchup" and ("Caught up: " .. tostring(u.dropped) .. " dropped, " .. tostring(u.kept) .. " kept"))
      or (u.kind == "skip" and ("Skipped the rest of " .. tostring(u.zone)))
      or ("Skipped " .. tostring(u.zone) .. ((u.dropped or 1) > 1 and (" and " .. (u.dropped - 1) .. " after it") or ""))
    d.text:SetText(what)
    pfont(d.undo.t, 12.5, "semibold"); d.undo.t:SetText("Undo"); d.undo.t:SetTextColor(PC.title[1], PC.title[2], PC.title[3])
    local uw = (d.undo.t:GetStringWidth() or 30) + 16
    local h = fontSize(12.5) + 16
    d.undo:ClearAllPoints(); d.undo:SetPoint("TOPRIGHT", -2, 0); d.undo:SetSize(uw, h); d.undo:Show()
    d.undo.fn = function() local t = RG.PlanUndo(); if t then RG.Print("Back: " .. t .. ".") end end
    d.undo.tip = "Undo it (/wp undo does the same)."
    d.text:ClearAllPoints(); d.text:SetPoint("LEFT", 10, 0); d.text:SetWidth(fw - 20 - uw)
    d:ClearAllPoints(); d:SetPoint("TOPLEFT", 0, -y); d:SetSize(fw, h); d:Show()
    y = y + h + 6
  else F.done:Hide() end
  -- T-B
  local m = not RG.db.planBoxOff and RG.PlanMilestones and RG.PlanMilestones(1)[1] or nil
  -- (from 2 levels before it, or once one of its quests is in your log; until then it's a line under Coming up: the
  -- user at 12, "why is the level 20 dungeon already pinned", 2026-12-27)
  if m and m.st.have == 0 and (UnitLevel("player") or 1) < m.at - 2 then m = nil end
  local nb = F.dun
  stripDun = m and m.name or nil
  if m then
    local have, all = RG.PlanMilestoneCount(m)
    framed(nb, PC.dun, PC.dunEdge)
    pfont(nb.title, 13, "semibold"); pfont(nb.sub, 12); pfont(nb.lv, 13, "semibold"); pfont(nb.count, 12)
    nb.title:SetText(m.name); nb.sub:SetText(RG.PlanMilestoneText(m))
    nb.lv:SetText("level " .. m.at); nb.count:SetText(all > 0 and (have .. " of " .. all) or "")
    local ms = fontSize(9)
    nb.mark:SetSize(ms, ms)
    nb.sub:SetWordWrap(true); if nb.sub.SetMaxLines then nb.sub:SetMaxLines(2) end
    nb.mark:ClearAllPoints(); nb.mark:SetPoint("LEFT", 12, 0)
    local rx = 22   -- (room for the x)
    local rw = math.max(nb.lv:GetStringWidth() or 40, nb.count:GetStringWidth() or 30)
    nb.lv:ClearAllPoints(); nb.lv:SetPoint("TOPRIGHT", -rx, -9)
    nb.count:ClearAllPoints(); nb.count:SetPoint("TOPRIGHT", -rx, -(9 + fontSize(13) + 4))
    nb.title:ClearAllPoints(); nb.title:SetPoint("TOPLEFT", 12 + ms + 10, -9); nb.title:SetWidth(fw - (12 + ms + 10) - rw - rx - 8)
    nb.sub:ClearAllPoints(); nb.sub:SetPoint("TOPLEFT", 12 + ms + 10, -(9 + fontSize(13) + 4)); nb.sub:SetWidth(fw - (12 + ms + 10) - rw - rx - 8)
    local subH = math.min(2 * (fontSize(12) + 3), math.max(fontSize(12), math.ceil(nb.sub:GetStringHeight() or fontSize(12))))
    local h = 9 + fontSize(13) + 4 + subH + 9
    local x = nb.x
    framed(x, nil, nil)
    pfont(x.t, 12); x.t:SetText("x"); x.t:SetTextColor(PC.dunSub[1], PC.dunSub[2], PC.dunSub[3])
    x:ClearAllPoints(); x:SetPoint("TOPRIGHT", -3, -3); x:SetSize(16, 16); x:Show()
    x.fn = function()
      RG.db.planBoxOff = true
      RG.Print("The next-dungeon card is hidden. Right-click a step for \"Show the next dungeon\" to bring it back.")
      RG.RefreshTracker()
    end
    x.tip = "Hide the next-dungeon card"
    nb.tip = "|cffe2cfff" .. m.name .. "|r\n" .. GREY .. "The next dungeon on the guide's way: run it at level " .. m.at .. ", about " .. tostring(m.mins) ..
      " minutes inside with a group.|r\n\n" .. GOLD .. "Click:|r its page in Journey > Dungeons\n" .. GOLD .. "Right-click:|r not now, or never"
    nb.fn = function() if RG.ShowDungeon then RG.ShowDungeon(m.visit[1]) elseif RG.ShowTab then RG.ShowTab("route") end end
    nb.rfn = function()
      RG.ShowMenu({
        { m.name .. ": not now", function() RG.WeaveLater(m.visit); RG.RefreshTracker() end, right = "back at " .. ((UnitLevel("player") or 1) + (RG.WEAVE_LATER or 3)) },
        { m.name .. ": never", function() RG.WeaveSkip(m.visit); RG.RefreshTracker() end },
        { sep = true },
        { "Hide this card", x.fn },
      }, m.name)
    end
    nb:ClearAllPoints(); nb:SetPoint("TOPLEFT", 0, -y); nb:SetSize(fw, h); nb:Show()
    y = y + h + 6
    -- a tick for each of its quests: the ones in your log lit
    segments(F, nb.ticks, 0, y, fw, all, have, PC.dunMark, PC.segOff, 4)
    y = y + 4 + 6
  else
    nb:Hide()
    for _, s in ipairs(nb.ticks) do s:Hide() end
  end
  if y == 0 then F:Hide(); planH = 0; return 0 end
  F:SetHeight(y); F:Show()
  planH = y
  return y
end
-- Where the step card begins: under the plan strip, or under the header
function RG.TrackerCardTop() if planH > 0 then return PLAN_Y + planH end return HEAD_H + 4 end
function RG.TrackerTop()
  local h = RG.StepCardHeight and RG.StepCardHeight() or 0
  return RG.TrackerCardTop() + (h > 0 and (h + 6) or 0) + 4
end
-- The sections under Quests (new quests, route, class quests, dungeon, upgrade, professions, reminders) share one
-- "More" row until you open it, so the side bar stays short: the first thing it shows is what to do now.
local SECONDARY = { pala = "Class quests" }
local hints, skipped, moreOpen = {}, 0, false
local lastSkipped = false   -- the last section went into the "More" row: it drew nothing, so it leaves no gap either
local function gap(y) if lastSkipped then return y end return y + 5 end
local function section(n, y, label, key, right)
  lastSkipped = false
  if key and SECONDARY[key] and not moreOpen then
    local name = SECONDARY[key]
    if key == "dungeon" or key == "pala" then name = label:gsub("^Class quests: ", ""):gsub("%s*$", "") end
    local plain = right and right:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or ""
    hints[#hints + 1] = { name = name, note = plain, urgent = right ~= nil and right:find(GREEN, 1, true) ~= nil }
    skipped = skipped + 1
    lastSkipped = true
    if lines[n] then lines[n]:Hide() end
    return y, true
  end
  local b = line(n)
  b._sig = nil; b._q, b._top = nil, y
  b._live, b._timer, b._rbase, b.tipFn = nil, nil, nil, nil
  if rawget(b, "_tick") or rawget(b, "_step") then
    b.box:SetSize(12, 12); b.box:ClearAllPoints(); b.box:SetPoint("TOPLEFT", 0, -1); b.check:SetSize(12, 12); b.check:SetVertexColor(0.05, 0.07, 0.07, 1)
    b._tick, b._step = nil, nil
  end
  b.num:Hide(); b.band:Hide()
  if rawget(b, "xb") then b.xb:Hide() end
  b.onClick, b.onRightClick, b.tip, b.onDoubleClick, b.menu, b.wpClick = nil, nil, nil, nil, nil, nil
  b.box:Hide(); b.check:Hide()
  local isFolded = folded(key)
  if key then
    b.onClick = function()
      RG.db.trackerFold = RG.db.trackerFold or {}
      RG.db.trackerFold[key] = not folded(key)
      RG.RefreshTracker()
    end
    b.tip = isFolded and "Click to show this section." or "Click to fold this section away."
  end
  -- the bar: title in Marcellus gold on the left, what it counts on the right, then + or - (folded or open)
  b.secF:SetShown(true)
  b.fold:SetShown(key ~= nil); b.fold:SetText(isFolded and "+" or "-")
  -- (its middle on the title's capitals. The game spreads a font's size over its ascent and descent, so Cinzel's
  -- capitals' middle is 0.464 of the size below the title's top, and Arial Narrow 13's "-" 7.67 below its own top, its
  -- "+" 6.63. At -4 the "-" sat on the title's baseline like an underscore and the count beside it looked high: the
  -- user's screenshot of 2026-12-21, measured there)
  b.fold:ClearAllPoints(); b.fold:SetPoint("TOPRIGHT", -2, -6 - 0.464 * fontSize(11.5) + (isFolded and 6.63 or 7.67))
  b.text:ClearAllPoints(); b.text:SetPoint("TOPLEFT", 0, -6); lfont(b.text, fontSize(11.5))
  b.text:SetWordWrap(false); if b.text.SetMaxLines then b.text:SetMaxLines(1) end
  b.text:SetShadowColor(0, 0, 0, 0)
  b.text:SetTextColor(P.gold[1], P.gold[2], P.gold[3])
  b.text:SetText(label)
  tfont(b.right, fontSize(10.5)); b.right:SetText(right or ""); b.right:SetShown(right ~= nil)
  b.right:SetTextColor(P.where[1], P.where[2], P.where[3])
  b.right:ClearAllPoints(); b.right:SetPoint("TOPRIGHT", key and -16 or 0, -6)
  b.text:SetWidth(math.max(40, W - 24 - 8 - (right and ((b.right:GetStringWidth() or 0) + 8) or 0) - (key and 16 or 4)))
  if rawget(b, "pbg") then b.pbg:Hide(); b.pbar:Hide() end
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, -y); b:SetHeight(20); b:Show()
  return y + 25, isFolded
end
-- opts: onClick, onRightClick, tip, box (checkbox state), right (right-hand text), single (one line, cut with ...)
local function item(n, y, text, opts)
  opts = opts or {}
  if opts.close and not opts._xpad then opts.rpad, opts._xpad = (opts.rpad or 0) + 16, true end   -- (room for its x)
  local b = line(n)
  b.onClick, b.tip, b.onRightClick, b.menu = opts.onClick, opts.tip, opts.onRightClick, opts.menu
  b.onDoubleClick = nil
  b.wpClick = (opts.wp and not opts.noArrow) and opts.wp or nil
  local indent = opts.indent or (opts.box ~= nil and 16 or 8)
  -- the same line as last refresh (most lines, most of the time): keep its text and layout, only place it. Setting text
  -- and measuring it is the costly part of a tracker refresh, and this skips it.
  local sig = tostring(text) .. "\1" .. tostring(opts.right) .. "\1" .. indent .. "\1" .. W .. "\1" .. fontSize(13) .. "\1" ..
    (opts.single and "s" or "") .. (opts.cut and "c" or "") .. tostring(opts.box) .. (RG.trInterBad and "a" or "") .. (RG.Opt("trackerInter") and "i" or "") ..
    "\1" .. tostring(opts.progress and math.floor(opts.progress * 40)) .. (RG.Opt("trackerRoomy") and "r" or "") ..
    "\1" .. tostring(opts.rpad) .. tostring(opts.tickAt) .. tostring(opts.tickState) .. "\1" .. (opts.step and (opts.step.n .. opts.step.state) or "") .. (opts.band and "b" or "")
  -- (opts.tight: the next line belongs with this one, a profession part's name and what to do about it: no space)
  local spacing = opts.tight and 1 or (RG.Opt("trackerRoomy") and 8 or 4)
  b._q, b._top = opts.quest, y
  b._live, b._timer, b._rbase, b.tipFn = opts.live, opts.timer, opts.rbase, opts.tipFn
  -- opts.close: a small x at the right end that hides what the row is about (the next-dungeon box, the catch-up offer)
  if opts.close then
    local xb = rawget(b, "xb")
    if not xb then
      xb = CreateFrame("Button", nil, b); xb:SetSize(16, 16); xb:SetPoint("TOPRIGHT", 2, 1)
      xb.t = xb:CreateFontString(nil, "OVERLAY"); xb.t:SetFont(ARIAL, 13, ""); xb.t:SetPoint("CENTER", 0, 1); xb.t:SetText("x")
      xb.t:SetTextColor(P.muted[1], P.muted[2], P.muted[3])
      xb:RegisterForClicks("LeftButtonUp")
      xb:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
      xb:SetScript("OnEnter", function(self)
        self.t:SetTextColor(1, 1, 1)
        if self.tip then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show() end
      end)
      xb:SetScript("OnLeave", function(self) self.t:SetTextColor(P.muted[1], P.muted[2], P.muted[3]); GameTooltip:Hide() end)
      b.xb = xb
    end
    xb.fn, xb.tip = opts.close, opts.closeTip or "Hide this"
    xb:Show()
  elseif rawget(b, "xb") then b.xb:Hide() end
  if b._sig == sig and b._h then
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, -y); b:Show()
    return y + b._h + spacing + (b._prog and 2 or 0)
  end
  b.secF:SetShown(false); b.fold:Hide()
  tfont(b.right, fontSize(11.5)); b.right:SetText(opts.right or ""); b.right:SetShown(opts.right ~= nil)
  b.right:SetTextColor(P.muted[1], P.muted[2], P.muted[3])
  b.right:ClearAllPoints(); b.right:SetPoint("TOPRIGHT", -(opts.rpad or 0), -1)
  -- (a second line on the right, a boss's drop chance under a gear row's slot: its lines as far apart as the text's,
  -- which is a size bigger, so it sits beside the text's second line)
  if b.right.SetSpacing then b.right:SetSpacing((opts.right and tostring(opts.right):find("\n", 1, true)) and (fontSize(13) - fontSize(11.5)) or 0) end
  local rw = opts.right and ((b.right:GetStringWidth() or 0) + 8) or 0
  b.text:ClearAllPoints(); b.text:SetPoint("TOPLEFT", indent, 0); tfont(b.text, fontSize(13))
  b.text:SetTextColor(P.ink[1], P.ink[2], P.ink[3])
  local avail = W - 24 - indent - rw - (opts.rpad or 0)
  b.text:SetWidth(avail)
  b.text:SetShadowColor(0, 0, 0, 0.9); b.text:SetShadowOffset(1, -1)
  local multi = not opts.single and tostring(text):find("\n", 1, true)   -- text with its own line breaks lays itself out
  -- opts.alt: the right-hand text belongs to the first line only (a part's price beside its name), so the lines under
  -- it run the row's full width; a first line too long to share its row takes `alt` instead: the same row with what
  -- was on the right in its own text
  if multi and opts.right and opts.alt then
    b.text:SetWordWrap(false); b.text:SetWidth(0); b.text:SetText((tostring(text):match("^[^\n]*")))
    if (b.text:GetStringWidth() or 0) + rw > avail + rw then text = opts.alt; b.right:SetText(""); b.right:Hide() end
    avail = avail + rw
    b.text:SetWidth(avail)
  end
  -- opts.cut: a first line too long for its row (a book's title) ends in "..." instead of going on under itself
  if multi and opts.cut then
    local head, rest = tostring(text):match("^([^\n]*)(\n.*)$")
    b.text:SetWordWrap(false); b.text:SetWidth(0); b.text:SetText(head)
    if (b.text:GetStringWidth() or 0) > avail then
      local col, words = head:match("^(|c%x%x%x%x%x%x%x%x)(.-)|r$")
      if not col then col, words = "", head end
      while #words > 4 and (b.text:GetStringWidth() or 0) > avail do
        words = words:sub(1, -2):gsub("[\128-\255]*$", ""):gsub("[%s:,]+$", "")
        b.text:SetText(col .. words .. "...")
      end
      text = col .. words .. "..." .. (col ~= "" and "|r" or "") .. rest
    end
    avail = avail + rw   -- (what's on the right belongs to the first line: the one under it runs the row's width)
    b.text:SetWidth(avail)
  end
  -- a line that needs more than one row wraps to two at most, and its height comes from its width (the font's own
  -- height reading can lag a frame behind and let the next row print over it)
  b.text:SetWordWrap(false); if b.text.SetMaxLines then b.text:SetMaxLines(1) end
  if not opts.single and not multi then b.text:SetWidth(0) end
  b.text:SetText(text); tcheck(b.text, text)
  local rows = 1
  if not opts.single and not multi then
    local natural = b.text:GetStringWidth() or 0
    rows = math.max(1, math.min(2, math.ceil(natural / math.max(1, avail) - 0.03)))
    b.text:SetWidth(avail); b.text:SetWordWrap(true)
    if b.text.SetMaxLines then b.text:SetMaxLines(2) end
    b.text:SetText(text)
  elseif multi then
    b.text:SetWidth(avail); b.text:SetWordWrap(true)
    if b.text.SetMaxLines then b.text:SetMaxLines(0) end
    b.text:SetText(text)
  end
  if (b._tick and not opts.tickAt) or (b._step and not opts.step) then
    b.box:SetSize(12, 12); b.box:ClearAllPoints(); b.box:SetPoint("TOPLEFT", 0, -1); b.check:SetSize(12, 12); b.check:SetVertexColor(0.05, 0.07, 0.07, 1)
    b._tick, b._step = nil, nil
  end
  b.num:Hide()
  b.band:SetShown(opts.band and true or false)
  -- A bullet is centred on the row's first line. The text follows the text size (fontSize) and the bullet used to be a
  -- fixed 10 to 14 across, 7 down from the row's top: right at the default size and low at a smaller one (the user's
  -- screenshots, 2026-12-05). The centre is a little over half the text size down (7 at the default 13, so nothing
  -- moves there); the bullet gets smaller with small text, and stays as it was with big text (the text's indent is
  -- fixed: a bigger bullet would touch it).
  local fs13 = fontSize(13)
  local midY = fs13 * 0.53
  local function bullet(size, x)
    size = math.max(8, math.min(size, math.floor(size * fs13 / 13 + 0.5)))
    b.box:SetSize(size, size); b.box:ClearAllPoints(); b.box:SetPoint("TOPLEFT", x, -math.floor(midY - size / 2 + 0.5))
    return size
  end
  if opts.step then
    -- a route step: a ring with its number (a tick once it's done; a filled disc for the step you're on)
    local st = opts.step
    b._step = true
    b.box:Show(); local bs = bullet(14, 2)
    b.box:SetTexture("Interface\\AddOns\\Waypath\\Media\\" .. (st.state == "cur" and "Disc" or "Ring"))
    if st.state == "done" then
      b.box:SetVertexColor(P.doneEdge[1], P.doneEdge[2], P.doneEdge[3], 1)
      b.check:SetSize(bs - 4, bs - 4); b.check:SetVertexColor(P.green[1], P.green[2], P.green[3], 1); b.check:Show()
    else
      b.check:Hide()
      if st.state == "cur" then b.box:SetVertexColor(P.gold[1], P.gold[2], P.gold[3], 1); b.num:SetTextColor(0.1, 0.07, 0.02)
      else b.box:SetVertexColor(P.btnEdge[1] * 1.4, P.btnEdge[2] * 1.4, P.btnEdge[3] * 1.4, 1); b.num:SetTextColor(P.muted[1], P.muted[2], P.muted[3]) end
      b.num:SetFont("Fonts\\ARIALN.TTF", math.max(7, math.floor(9 * fs13 / 13 + 0.5)), "")   -- (the number fits the disc)
      b.num:SetText(tostring(st.n)); b.num:Show()
    end
  elseif opts.tickAt then
    -- a small green tick (a finished objective)
    b._tick = true
    b.box:Show(); local bs = bullet(10, opts.tickAt)
    b.check:SetSize(bs, bs)
    if opts.tickState then
      -- not done yet (a part of a profession step): a ring, gold for the one to get now, amber for one in the bank
      -- ("on": the picked one of two ways, a filled dot)
      local c = ((opts.tickState == "cur" or opts.tickState == "on") and P.gold) or (opts.tickState == "bank" and P.amber) or P.ringTodo
      b.box:SetTexture("Interface\\AddOns\\Waypath\\Media\\" .. (opts.tickState == "on" and "Disc" or "Ring")); b.box:SetVertexColor(c[1], c[2], c[3], 1)
      b.check:Hide()
    else
      b.box:SetTexture("Interface\\AddOns\\Waypath\\Media\\Disc"); b.box:SetVertexColor(0.35, 0.85, 0.45, 1)
      b.check:Show()
    end
  elseif opts.box ~= nil then
    b.box:Show(); local bs = bullet(12, 0); b.check:SetSize(bs, bs)
    b.box:SetTexture("Interface\\AddOns\\Waypath\\Media\\" .. (opts.box and "Disc" or "Ring"))
    if opts.box then b.box:SetVertexColor(GOLDC[1], GOLDC[2], GOLDC[3], 1) else b.box:SetVertexColor(0.42, 0.42, 0.42, 1) end
    b.check:SetShown(opts.box and true or false)
  else b.box:Hide(); b.check:Hide() end
  local rowH = fontSize(13) + 3
  local h = opts.single and math.max(16, rowH) or (multi and math.max(16, (b.text:GetStringHeight() or 14) + 2) or math.max(16, rows * rowH))
  -- (three lines on the right, a gear row's slot, chance and kills: the row is as tall as they are)
  if opts.right and not opts.single then
    local _, breaks = tostring(opts.right):gsub("\n", "")
    if breaks >= 2 then h = math.max(h, (breaks + 1) * rowH) end
  end
  -- a quest's progress: a thin bar under the line (gold while under way, green when done)
  if opts.progress then
    if not rawget(b, "pbg") then
      b.pbg = b:CreateTexture(nil, "BACKGROUND"); b.pbg:SetHeight(2); b.pbg:SetColorTexture(1, 1, 1, 0.08)
      b.pbar = b:CreateTexture(nil, "BORDER"); b.pbar:SetHeight(2)
    end
    local bw = math.max(20, avail - 4)
    b.pbg:ClearAllPoints(); b.pbg:SetPoint("BOTTOMLEFT", indent, -2); b.pbg:SetWidth(bw)
    b.pbar:ClearAllPoints(); b.pbar:SetPoint("BOTTOMLEFT", indent, -2); b.pbar:SetWidth(math.max(1, bw * opts.progress))
    if opts.progress >= 1 then b.pbar:SetColorTexture(0.35, 0.85, 0.45, 0.9) else b.pbar:SetColorTexture(GOLDC[1], GOLDC[2], GOLDC[3], 0.8) end
    b.pbg:Show(); b.pbar:Show()
  elseif rawget(b, "pbg") then b.pbg:Hide(); b.pbar:Hide() end
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, -y); b:SetHeight(h); b:Show()
  b._sig, b._h, b._prog = sig, h, opts.progress ~= nil
  return y + h + spacing + (opts.progress and 2 or 0)
end

-- Right-click on a tracker line: point the arrow at it (turning the arrow on if it was off).
-- task (optional): { id, act } of one quest at that place, which then heads the step (Guide.lua)
function RG.Follow(wp, task)
  if not wp then return end
  if not RG.Opt("arrow") then RG.db.arrow = true; if RG.RefreshArrow then RG.RefreshArrow() end end
  RG.PinWaypoint(wp)
  -- you picked it: it's the current step for a while (Guide.lua)
  if RG.PickManually then RG.PickManually(wp, task) end
  if RG.RefreshTracker then RG.RefreshTracker() end
end

-- Tooltip for a quest in your log.
-- the reward-upgrade mark and tooltip line for a quest (GearPlus.lua)
local function upTag(id) return (id and RG.QuestUpgradeTag and RG.QuestUpgradeTag(id)) or "" end
-- before the name, for one-line rows that cut long names short
local function upFront(id) local t = upTag(id); return t ~= "" and (t:gsub("^%s+", "") .. " ") or "" end
local function upTip(id) return (id and RG.QuestUpgradeTip and RG.QuestUpgradeTip(id)) or "" end
-- A zone's quests in your log that its plan doesn't do there now, and why: their objectives or the one to hand them
-- in to are in another zone ("Undercity at 15" when the planned order goes there then), the plan does them at a later
-- level, their items hardly ever drop, there's no known place for them, or what's left is a reputation. The tracker's
-- "Also in your log" and Journey > Quests show them. zone: the plan's; stops: its stops (RG.GuidePlan's); quests:
-- RG.MyQuests(); view: the tracker's. Returns { { q, why (a few words), plan (a sentence, or nil) }, ... }.
function RG.AlsoInLog(zone, stops, quests, view)
  local inPlan = {}
  for _, st in ipairs(stops or {}) do for _, it in ipairs(st.items) do inPlan[it.title] = true end end
  local spotZone = {}
  for _, sp in ipairs(RG.QuestSpots and RG.QuestSpots() or {}) do
    if not sp.turnin and not spotZone[sp.quest] and sp.wp and RG.MapZone then spotZone[sp.quest] = RG.MapZone(sp.wp[1]) or false end
  end
  local rest = {}
  -- (the zone's: under its heading in your quest log, or given or handed in there)
  local function ofZone(q)
    if RG.ZoneIs(q.zone, zone) then return true end
    local qd = q.id and RG.QDATA and RG.QDATA[q.id]
    if not (qd and RG.MapZone) then return false end
    return (qd.s and RG.ZoneIs(RG.MapZone(qd.s[1]), zone)) or (qd.e and RG.ZoneIs(RG.MapZone(qd.e[1]), zone)) or false
  end
  for _, q in ipairs(quests) do
    if ofZone(q) and not inPlan[q.title] and not q.failed and not (RG.DungeonQuestHidden and RG.DungeonQuestHidden(q.id, q.zone)) then
      local why, away, plan
      if q.complete then
        local qd = q.id and RG.QDATA and RG.QDATA[q.id]
        local ez = qd and qd.e and RG.MapZone and RG.MapZone(qd.e[1])
        why = "hand in" .. ((ez and not RG.ZoneIs(ez, zone)) and (" in " .. ez) or "")
        if ez and not RG.ZoneIs(ez, zone) then away = ez
        else
          local wait = view == "guide" and RG.HandInWaits and RG.HandInWaits(q.id)
          if wait then
            why = "at " .. wait
            plan = "Handed in among mobs well above your level: the guide does it at level " .. wait .. "."
          end
        end
      else
        local z = spotZone[q.title]
        if z and not RG.ZoneIs(z, zone) then why = "in " .. z; away = z
        elseif z == nil then
          local rep = false
          for _, o in ipairs(q.objs or {}) do if o.type == "reputation" and not o.finished then rep = true end end
          -- (what's left is an item to buy, Objectives.lua's br: no spot on the map, but not "no place known". Elixir
          -- of Agony's Lesser Troll's Blood Elixir, an auction house buy, in Hillsbrad that has no auction house:
          -- Guide.lua's buy step is only for an auction house in the plan's zone)
          local buy
          local qd = q.id and RG.QDATA and RG.QDATA[q.id]
          local count = (C_Item and C_Item.GetItemCount) or GetItemCount
          if not rep and qd and qd.br and count then
            for _, b in ipairs(qd.br) do
              local miss = (b[2] or 1) - (count(b[1]) or 0)
              if miss > 0 then
                local nm = RG.ItemName(b[1])
                if not nm and RG.RequestItem then RG.RequestItem(b[1]) end   -- (named on the next redraw)
                local what = (miss > 1 and (miss .. " ") or "") .. (nm or "the item")
                if b[3] == "v" and b[7] then
                  local vz = RG.MapZone and b[4] and RG.MapZone(b[4])
                  buy = buy or { short = "buy from a vendor", plan = "What's left is to buy " .. what .. " from " .. tostring(b[7]) .. (vz and (" in " .. vz) or "") .. "." }
                elseif b[3] == "a" then
                  local ah = RG.GearNearestAH and RG.GearNearestAH()
                  local town = ah and RG.MapZone and RG.MapZone(ah[1])
                  buy = buy or { short = "buy on the AH", plan = "What's left is to buy " .. what .. " at an auction house" ..
                    (town and (" (nearest: " .. town .. ")") or "") .. ": pick it up next time you're at one." }
                end
              end
            end
          end
          if buy then why, plan = buy.short, buy.plan
          else why = rep and "reputation" or "no place known" end
        else
          -- (here, but not on the plan: why, as Guide.lua's wanted() has it. A quest you took is never left out as
          -- not worth it, RG.QuestLeftOut: that's for quests still to be picked up. "left out" said none of this)
          local me = UnitLevel("player") or 1
          local listed = view == "guide" and RG.ListLater and RG.ListLater(q.id)
          local gate = not listed and RG.QuestForLater and RG.QuestForLater(q.id, q.level)
          if listed then
            why = "at " .. listed
            plan = "The planned order does it at level " .. listed .. ", on a later visit to " .. zone .. "."
          elseif gate then
            local qd = q.id and RG.QDATA and RG.QDATA[q.id]
            local lv = q.level or (qd and qd.l) or 0
            local elite = not (RG.TRY.gate and lv > me + RG.TRY.gate)
            why = "at " .. gate
            plan = elite and ("An elite quest: the guide does it at level " .. gate .. ", when you can take it alone with a capital's world buffs.")
              or ("Well above your level: the guide does it at level " .. gate .. ".")
          elseif RG.QuestRareDrop and RG.QuestRareDrop(q.id) then
            why = "rare drop"
            plan = "Its items hardly ever drop: the guide doesn't send you for them. Pick them up if you pass by."
          elseif view == "guide" and RG.QuestOffPlan and RG.QuestOffPlan(q.id) then
            -- (RG.TRY.extra: one the guide leaves out, with a step away from the plan's stops: Guide.lua buildTasks)
            why = "not worth it"
            plan = "The guide leaves this quest out: it costs more time than it gives. It isn't on the way to the plan's stops, so the guide doesn't send you for it. Abandon it, or finish it if you pass by."
          else
            why = "not planned"
            plan = "The guide's plan has no stop for it here right now."
          end
        end
      end
      -- (another zone the planned order comes to later: it's done there then, "Undercity at 15". Not "hand in in
      -- Undercity at 15": a right-hand text that long cuts the quest's name short; the tip says hand in)
      local lv = view == "guide" and away and RG.ListVisit and RG.ListVisit(away)
      if lv then
        local me = UnitLevel("player") or 1
        why = away .. (lv > me and (" at " .. lv) or " later")
        plan = "The planned order comes to " .. away .. (lv > me and (" at level " .. lv) or " later") ..
          (q.complete and ": you hand it in then." or ": you do it then.")
      end
      rest[#rest + 1] = { q = q, why = why, plan = plan }
    end
  end
  return rest
end
local function questTip(q)
  local t = RG.LevelTag(q.level) .. "|cffffffff" .. q.title .. "|r"
  if q.zone then t = t .. "\n" .. GREY .. q.zone .. "|r" end
  t = t .. noteTip(RG.QuestNote(q.id, q.group)) .. upTip(q.id)
  if q.complete then t = t .. "\n" .. GREEN .. "Complete: ready to turn in|r"
  else
    for _, o in ipairs(q.objs or {}) do
      if o.text and o.text ~= "" then t = t .. "\n" .. (o.finished and (GREY .. "  - " .. o.text .. "|r") or ("|cffffffff  - " .. o.text .. "|r")) end
    end
    if RG.DropTip then t = t .. RG.DropTip(q.id) end
  end
  if q.dist then t = t .. "\n" .. GREY .. (q.complete and "Turn in: " or "Nearest: ") .. (q.label ~= "" and q.label or "") .. ", " .. RG.FormatYards(q.dist) .. "|r" end
  if q.complete and q.wp then
    t = t .. "\n\n" .. GOLD .. "Click / right-click:|r arrow to the hand-in\n" .. GOLD .. "Click:|r arrow on / off\n" .. GOLD .. "Shift-click:|r link it in chat (chat box open), else open your quest log\n" .. GOLD .. "Shift + right-click:|r more options (link, hide)"
  else
    t = t .. "\n\n" .. GOLD .. "Click:|r open in your quest log" .. (q.wp and ("\n" .. GOLD .. "Right-click:|r the arrow follows this quest\n" .. GOLD .. "Click:|r arrow on / off") or "") .. "\n" .. GOLD .. "Shift-click:|r link it in chat (chat box open)"
  end
  return t
end

-- The level bar and the line under it, and the objective counts, on their own: what a kill or a loot changes when nothing
-- else did (the full draw below says the same thing, a frame of 40 to 100 ms; see the queue at the foot of this file)
-- In the Misc mode the bar along the bottom is the line's: how many books, or quests, of how many (Library.lua). True then.
local function miscFoot()
  local on = RG.TrackerView and RG.TrackerView() == "misc" and RG.MiscFoot and not (RG.IsAlt and RG.IsAlt())
  local c = on and P.gold or P.xp
  tr.xp:SetColorTexture(c[1], c[2], c[3], 1)
  if not on then return false end
  local left, right, frac = RG.MiscFoot()
  tr.lvl:SetText(left); tr.eta:SetText(right)
  tr.xp:SetWidth(math.max(1, (W - 18) * frac)); tr.rest:Hide()
  return true
end
function RG.TrackerLight()
  if not (tr and tr:IsShown()) or (RG.CardsOnly and RG.CardsOnly()) then return end
  if RG.db and RG.db.trackerCollapsed then return end
  local lvl = UnitLevel("player")
  local xp, max = UnitXP("player"), UnitXPMax("player")
  local rate, eta
  if RG.XPRate then rate, eta = RG.XPRate() end
  local rested = GetXPExhaustion and GetXPExhaustion()
  if rested and RG.IsSecret and RG.IsSecret(rested) then rested = nil end
  local frac = (max and max > 0) and math.min(1, xp / max) or 0
  tr.lvl:SetText("Level " .. lvl .. " · " .. math.floor(frac * 100) .. "%" .. (rested and rested > 0 and "  ·  |cff7fa6e6rested|r" or ""))
  local maxLvl = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
  if lvl >= maxLvl then tr.eta:SetText("max level")
  elseif eta and RG.FormatETA then tr.eta:SetText("level " .. (lvl + 1) .. " in about " .. RG.FormatETA(eta))
  else tr.eta:SetText("") end
  local bw = W - 18
  tr.xp:SetWidth(math.max(1, bw * frac))
  local rw = (rested and rested > 0 and max and max > 0) and math.min(bw * (1 - frac), bw * rested / max) or 0
  if rw >= 1 then tr.rest:SetWidth(rw); tr.rest:Show() else tr.rest:Hide() end
  miscFoot()
  if RG.TrackerLiveUpdate then pcall(RG.TrackerLiveUpdate) end
end

function RG.RefreshTracker()
  if RG.CardsOnly and RG.CardsOnly() then return end
  if not RG.db or not RG.db then return end
  if not RG.Opt("tracker") then if tr then tr:Hide() end return end
  if not tr then build() end
  -- a quest-item button is on screen and a fight is on: the game won't let it be moved or hidden, so the tracker holds still
  -- (it catches up when the fight ends)
  if RG.TrackerFrozen and RG.TrackerFrozen() then
    RG.trackerDeferred = true
    if RG.TrackerLiveUpdate then pcall(RG.TrackerLiveUpdate) end
    return
  end
  tr:Show()
  -- size and width (Ctrl / Shift + mouse wheel)
  W = RG.db.trackerWidth or 300
  tr:SetWidth(W); tr.body:SetWidth(W - 24); tr.scroll:SetWidth(W - 24); tr:SetScale(RG.db.trackerScale or 1)
  framed(tr, P.panel, P.border, RG.db.trackerAlpha or 0.92)
  -- pairs, not ipairs: a folded section leaves a gap in the list, and ipairs stops at the first gap (old rows stayed on screen)
  -- rows are not hidden first: every row up to the last one is placed again below, and the rest are hidden at the end
  -- (hiding and showing each row on every refresh made the game lay the whole tracker out twice)
  if tr._w ~= W then tr._w = W; for _, b in pairs(lines) do b:SetWidth(W - 24); b._sig = nil end end
  local lvl = UnitLevel("player")
  local xp, max = UnitXP("player"), UnitXPMax("player")
  local rate, eta
  if RG.XPRate then rate, eta = RG.XPRate() end
  local rested = GetXPExhaustion and GetXPExhaustion()
  if rested and RG.IsSecret and RG.IsSecret(rested) then rested = nil end
  -- the level bar: "Level 53 · 42%", "level 54 in about 3 h" (at your pace this session), rested XP a paler stretch
  local frac = (max and max > 0) and math.min(1, xp / max) or 0
  tr.lvl:SetText("Level " .. lvl .. " · " .. math.floor(frac * 100) .. "%" .. (rested and rested > 0 and "  ·  |cff7fa6e6rested|r" or ""))
  local maxLvl = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
  -- at max level the level bar has nothing to say: it goes, and the tracker ends under its last line
  -- (a bank alt keeps it: its line says whose alt it is)
  local maxed = lvl >= maxLvl and not (RG.IsAlt and RG.IsAlt()) and not (RG.TrackerView and RG.TrackerView() == "misc")
  FOOT_H = maxed and 6 or 30
  for _, f in ipairs({ tr.footBg, tr.footLine, tr.lvl, tr.eta, tr.xpBox }) do f:SetShown(not maxed) end
  if lvl >= maxLvl then tr.eta:SetText("max level")
  elseif eta and RG.FormatETA then tr.eta:SetText("level " .. (lvl + 1) .. " in about " .. RG.FormatETA(eta))
  else tr.eta:SetText("") end
  -- the header: what the tracker follows (Smart.lua), the line under it, and the current step (StepView.lua)
  local view = RG.TrackerView and RG.TrackerView() or "log"
  local alt = RG.IsAlt and RG.IsAlt()
  tr.modeBtn.text:SetWidth(0); tr.modeBtn.text:SetText(alt and "Bank alt" or (RG.ModeName and RG.ModeName(view)) or "Waypath+")
  -- (from 36 in to the chevron and the three buttons at the right: the longest mode name fits a tracker of the smallest width)
  if (tr.modeBtn.text:GetStringWidth() or 0) > W - 138 then tr.modeBtn.text:SetWidth(W - 138) end
  do
    local okO, o = pcall(RG.Objective or function() end)
    tr.crest:SetDesaturated(not (okO and o and o.wp))
  end
  do
    local bw = W - 18
    tr.xp:SetWidth(math.max(1, bw * frac))
    local rw = (rested and rested > 0 and max and max > 0) and math.min(bw * (1 - frac), bw * rested / max) or 0
    if rw >= 1 then tr.rest:SetWidth(rw); tr.rest:Show() else tr.rest:Hide() end
  end
  miscFoot()
  if tr.arrowBtn then
    local on = RG.Opt("arrow")
    tr.arrowBtn.icon:SetDesaturated(not on)
    if on then tr.arrowBtn.icon:SetVertexColor(P.light[1], P.light[2], P.light[3]) else tr.arrowBtn.icon:SetVertexColor(0.45, 0.45, 0.45) end
  end
  local quests = RG.MyQuests and RG.MyQuests() or {}
  -- the line under the header: what it's following right now (click: more)
  do
    local left, right, click, tip, drop
    if alt then left = "Bank alt for " .. (RG.MainName and RG.MainName() or "your main")
    elseif view == "guide" then
      local r = RG.CurrentRouteEntry and RG.CurrentRouteEntry()
      left = r and ("|cffffffff" .. r.zone .. "|r" .. GREY .. "  ·  levels " .. r.from .. "-" .. r.to .. "|r") or (GREY .. "No route zone for your level|r")
      -- (RG.TRY.list, Smart.lua: the zone of the order planned for your race and class, and its place in it; a capital
      -- or a zone the route has no entry for is named as it is)
      local lz, lat, ln = nil, nil, nil
      if RG.ListState and RG.db.smart ~= false then lz, lat, ln = RG.ListState() end
      if lz then left = "|cffffffff" .. lz .. "|r" .. GREY .. "  ·  stop " .. lat .. " of " .. ln .. "|r" end
      -- (the guide's dungeons switched off in Settings: said here for as long as they stay off)
      local noDungeons = RG.GuideDungeons and not RG.GuideDungeons()
      -- (on the planned order nothing: "stop N of M" says it, and "planned order" beside it cut that to "stop 13 of...")
      right = noDungeons and "|cffff6060no dungeons|r" or (RG.db.smart == false and "in order" or (not lz and "smart order" or nil))
      click = function() if RG.ShowTab then RG.ShowTab("route") end end
      tip = GOLD .. "Ordered Guide|r: the route, zone by zone" .. (RG.db.smart == false and ", in its order."
        or (lz and ". The zones come in the order planned for your race and class: everything you can do in a zone, then the next. What's left elsewhere is done when the order comes back to it."
        or ". The smart zone order picks the zone that suits your level, where you are and your quest log.")) ..
        (lat == "hold" and "\nThe planned order waits for your next level; the smart zone order picks until then." or "") ..
        (lat == "ahead" and "\nYou've outgrown the planned order of zones; the smart zone order picks from here." or "") ..
        "\nSettings > Guide switches the smart zone order." ..
        (noDungeons and ("\n\n|cffff6060No dungeons: the way to 60 is significantly longer.|r " .. (RG.WeaveOffCost and RG.WeaveOffCost() or "") .. "\nSettings > Guide > Dungeons in the guide brings them back.") or "") ..
        "\n\n" .. GOLD .. "Click:|r Journey > Quests"
    elseif view == "zone" then
      local zn, picked = RG.FollowZone()
      local r = RG.CurrentRouteEntry and RG.CurrentRouteEntry()
      if r then
        local steps, d = RG.STEPS[r.zone .. "|" .. r.from] or {}, 0
        for i = 1, #steps do if RG.StepIsDone(r, i) then d = d + 1 end end
        if #steps > 0 then right = math.floor(d / #steps * 100 + 0.5) .. "% done" end
      end
      left = "Selected Zone: |cffffffff" .. tostring(zn or "?") .. "|r"
      click = function(self) if RG.TrackerZoneMenu then RG.TrackerZoneMenu(self) end end
      tip = GOLD .. "Zone Quests|r: one zone's route. It follows the zone you're in" .. (picked and "" or (" (" .. tostring(zn or "?") .. " now)")) .. ", or keeps to one you pick (until you log out).\n\n" .. GOLD .. "Click:|r pick a zone"
      drop = true
    elseif view == "log" then
      local ready = 0
      for _, q in ipairs(quests) do if q.complete then ready = ready + 1 end end
      left = #quests .. "/" .. ((C_QuestLog.GetMaxNumQuestsCanAccept and C_QuestLog.GetMaxNumQuestsCanAccept()) or 20) .. " quests" .. (ready > 0 and (GREY .. "  ·  |r" .. GREEN .. ready .. " ready|r") or "")
      right = "nearest first"
      click = function() if ToggleQuestLog then ToggleQuestLog() end end
      tip = GOLD .. "My Quest Log|r: only the quests you have. Pick up a quest and it joins the plan." ..
        (RG.Opt("routeGuide") and "" or ("\n" .. GREY .. "The ordered guide and zone quests need the leveling route: pick one in the menu above and it's turned on.|r")) .. "\n\n" .. GOLD .. "Click:|r open your quest log"
    elseif view == "dungeon" then
      local pl = RG.PrepPlan and RG.PrepPlan() or { total = 0, obtained = 0, can = 0 }
      left = "Selected Dungeon: |cffffffff" .. tostring(pl.name or "none") .. "|r"
      right = pl.total > 0 and (pl.obtained .. "/" .. (pl.can or pl.total)) or nil
      click = function(self) if RG.TrackerDungeonMenu then RG.TrackerDungeonMenu(self) end end
      tip = GOLD .. "Dungeons|r: every quest for the dungeon you pick, and the quests that lead to them, before you run it. The dungeon's own quests are picked up and kept for the run.\n\n" .. GOLD .. "Click:|r pick a dungeon"
      drop = true
    elseif view == "raid" then
      -- (Raids: Raid Prep, Onyxia's Lair's attunement, or a raid's entrance, RaidEntrances.lua: the user's pick of 2026-12-09)
      local go = RG.RaidGo and RG.RaidGo()
      click = function(self) if RG.TrackerRaidMenu then RG.TrackerRaidMenu(self) end end
      if go then
        left = "Raid: |cffffffff" .. go.raid .. "|r"
        tip = GOLD .. "Raids|r: the way to " .. go.raid .. "'s entrance. The arrow points at it once its spot is known.\n\n" .. GOLD .. "Click:|r Raid Prep or another raid"
      else
        local pl = RG.AttunementPlan and RG.AttunementPlan() or { total = 0, doneN = 0 }
        left = "Raid Prep: |cffffffffOnyxia's Lair|r"
        right = pl.total > 0 and (pl.doneN .. "/" .. pl.total) or nil
        tip = GOLD .. "Raid Prep|r: the Drakefire Amulet chain that opens Onyxia's Lair, for your faction, in the fewest trips. The arrow follows the next quest.\n\n" .. GOLD .. "Click:|r Raid Prep or a raid's entrance"
      end
      drop = true
    elseif view == "misc" then
      local name, count = RG.MiscHeader()
      left, right = "Going for: |cffffffff" .. name .. "|r", count
      click = function(self) RG.TrackerMiscMenu(self) end
      tip = GOLD .. "Misc|r: things worth doing for what they give, one at a time: the library books, the sleeping bag, and the quest lines that give a bag. The arrow follows the one you pick.\n\n" .. GOLD .. "Click:|r pick another"
      drop = true
    elseif view == "gear" then
      -- (GearTrack.lua and GearGoals.lua: what it goes for, picked in the list this line opens, your own sets too)
      local okG, goal, list = pcall(RG.GearGoalNow or function() end)
      if not (okG and goal) then goal, list = { kind = "now", line = "Upgrades now" }, {} end
      left = "Going for: |cffffffff" .. tostring(goal.line) .. "|r"
      if goal.kind == "now" then
        local gain = 0
        for _, e in ipairs(list or {}) do gain = gain + (e.gain or 0) end
        right = gain > 0.5 and (GREEN .. string.format("+%.0f", gain) .. " to get|r") or nil
      else
        right = (goal.have or 0) .. "/" .. (goal.total or 0)
      end
      click = function(self) if RG.TrackerGearMenu then RG.TrackerGearMenu(self) end end
      tip = GOLD .. "Gear Guide|r: " .. (goal.kind == "now" and "the best upgrade you can get now for each slot, weapons first and then head to toe."
        or ("going for " .. tostring(goal.name) .. ": its pieces you don't have yet, slot by slot (" .. (goal.have or 0) .. " of " .. (goal.total or 0) .. " got).")) ..
        " The first one is the card above: Skip moves on to the next slot.\n\n" .. GOLD .. "Click:|r go for something else: Pre-raid BiS, a tier set or one of your own gear sets"
      drop = true
    else
      local picked = RG.ProfPicked and RG.ProfPicked()
      local k = picked and RG.Professions()[picked]
      left = "Profession: |cffffffff" .. tostring(picked or "none") .. "|r"
      right = k and ((k.rank or 0) .. "/" .. math.max(k.max or 0, k.rank or 0)) or nil
      click = function(self) if RG.TrackerProfMenu then RG.TrackerProfMenu(self) end end
      tip = GOLD .. "Professions|r: what to do next for the profession you pick, in order: buy, learn, make, train.\n\n" .. GOLD .. "Click:|r pick a profession"
      drop = true
    end
    local cx = tr.ctx
    cx.right:SetText(right or ""); cx.onClick, cx.tip = click, tip
    cx.left:SetWidth(0); cx.left:SetText(left or "")
    local room = (W - 16) - ((right and right ~= "") and ((cx.right:GetStringWidth() or 0) + 10) or 0) - 18 - (drop and 15 or 0)
    cx.left:SetWidth(math.max(20, math.min(room, (cx.left:GetStringWidth() or 0) + 2)))
    -- (boxed like the mockup's dropdown; the caret only when it opens a list)
    cx.chev:SetShown(drop and true or false)
    local has = left and left ~= ""
    cx.boxF:SetShown(has and true or false)
    cx:SetWidth(has and ((cx.left:GetWidth() or 0) + 16 + (drop and 15 or 0)) or 1)
  end
  -- the plan strip (the Ordered Guide on its planned order), in place of the line under the header
  local okP = pcall(planStrip)
  if not okP then planH = 0; if tr.planF then tr.planF:Hide() end end
  -- the current step under the header (it knows whether the tracker is folded)
  if RG.RefreshStepView then RG.stepCardFromTracker = true; pcall(RG.RefreshStepView); RG.stepCardFromTracker = nil end
  local top = RG.TrackerTop()
  tr.sep:ClearAllPoints(); tr.sep:SetPoint("TOPLEFT", 0, -(top - 4)); tr.sep:SetPoint("TOPRIGHT", 0, -(top - 4))
  if RG.db.trackerCollapsed or (RG.trackerInCombat and RG.Opt("trackerCombatFold")) then
    -- folded: the header and the current step
    tr.scroll:Hide(); if RG.TrackerChrome then RG.TrackerChrome(false) end
    tr.min.t:SetText("+"); tr.sep:Hide()
    tr:SetHeight(top - 2 + FOOT_H)
    return
  end
  tr.scroll:Show(); tr.min.t:SetText("-"); tr.sep:Show()

  if RG.MiscRewardsHide and not (view == "misc" and RG.MiscLineNow() == "books" and not alt) then RG.MiscRewardsHide() end
  local n, y = 0, 0
  if RG.TrackerItemBegin then RG.TrackerItemBegin() end
  hints, skipped, moreOpen = {}, 0, RG.db.trackerMore == true
  -- bank alt: just the shopping list for your main
  if RG.IsAlt and RG.IsAlt() then
    tr.lvl:SetText("Bank alt for " .. (RG.MainName() or "your main")); tr.title:SetText("Waypath+")
    -- secret guide: walk a new alt to the Auction House
    local gl, gdone, gtotal = nil, 0, 0
    if RG.AltGuideLines then gl, gdone, gtotal = RG.AltGuideLines() end
    if gl then
      local isFolded
      n = n + 1; y, isFolded = section(n, y, "Bank alt setup", "altguide", GREY .. gdone .. "/" .. gtotal .. "|r")
      if not isFolded then
        for _, l in ipairs(gl) do n = n + 1; y = item(n, y, (isTarget(l[4]) and ARROW or "") .. l[1], { onClick = l[2], tip = l[3] .. (l[4] and ("\n" .. GOLD .. "Click:|r arrow on / off") or ""), wp = l[4] }) end
        n = n + 1; y = item(n, y, GREY .. "Hide this guide|r", { single = true, onClick = function() RG.AltGuideHide() end, tip = "/wp bankalt brings it back." })
      end
      y = gap(y)
    end
    local list = RG.ShoppingList and RG.ShoppingList() or {}
    n = n + 1; y = section(n, y, #list > 0 and "Buy and mail" or "Nothing to send right now")
    for i = 1, math.min(6, #list) do
      local e = list[i]
      n = n + 1
      y = item(n, y, (RG.ItemName(e.id) or ("item " .. e.id)) .. "  x" .. e.need .. (e.toBuy > 0 and (GREY .. "  (buy " .. e.toBuy .. ")|r") or (GREEN .. "  (in your bags)|r")) .. "\n" .. GREY .. e.quest .. "|r", { onClick = function() RG.SearchAH(e.id) end, tip = "At the Auction House, click to search for it." })
    end
    if RG.TrackerItemEnd then RG.TrackerItemEnd() end
    if RG.TrackerFinish then RG.TrackerFinish(y) end
    return
  end
  local compact = RG.Opt and RG.Opt("compactTracker")
  local MAXQ = compact and 14 or 40   -- (the list scrolls, so this is generous; ready quests never count)
  -- 0a. the sleeping bag (Misc.lua): its Well-Rested about to run out, or run out, while you level with the bag
  do
    local okB, bag = pcall(RG.SleepingBagLine or function() end)
    if okB and bag then
      n = n + 1; y = item(n, y, bag.text, { single = true, tip = bag.tip, onClick = RG.OpenSleepingBag })
      y = gap(y)
    end
  end
  -- 0a2. professions you picked at the setup and haven't learned, when a trainer is near and you have the fee, and the
  -- tool each needs (ProfStart.lua); then gear (GearTrack.lua): an upgrade in your bags (a click puts it on), the gear
  -- the Auction House has for you while it's open, and what to buy there when your route takes you into its town
  if RG.ProfStartTop then
    local okP, pn, py = pcall(RG.ProfStartTop, n, y, view, { item = item, gap = gap, isTarget = isTarget, arrow = ARROW })
    if okP and pn then n, y = pn, py elseif not okP and RG.RecordError then RG.RecordError("ProfStartTop: " .. tostring(pn)) end
  end
  if RG.GearTrackerTop then
    local okG, gn, gy = pcall(RG.GearTrackerTop, n, y, view, { item = item, section = section, gap = gap, isTarget = isTarget, arrow = ARROW })
    if okG and gn then n, y = gn, gy elseif not okG and RG.RecordError then RG.RecordError("GearTrackerTop: " .. tostring(gn)) end
  end
  -- 0. fishing: shows while you hold a pole or caught something in the last 10 minutes
  local fl, fright = nil, nil
  if RG.FishTrackerLines then fl, fright = RG.FishTrackerLines() end
  if fl and #fl > 0 then
    local isFolded
    n = n + 1; y, isFolded = section(n, y, "Fishing", "fishing", fright)
    if not isFolded then
      for i, l in ipairs(fl) do
        if not compact or i <= 2 then   -- compact: your skill and the one thing to know; the rest is under Professions > Fishing
          n = n + 1
          y = item(n, y, l[1], { single = l[2] ~= nil, right = l[2], onClick = l[3], tip = l[4] })   -- no right-hand text: let a long line wrap instead of cutting it short
        end
      end
    end
    y = gap(y)
    MAXQ = compact and 4 or 6 -- keep the tracker short while fishing
  end
  -- 0c. in a dungeon: your upgrades from it, by boss (GearPlus.lua); only upgrades are listed
  if RG.DungeonUpgradesHere and RG.Opt("dungeonHelper") then
    local okD, dn, ups = pcall(RG.DungeonUpgradesHere)
    if okD and dn and ups then
      local isFolded
      n = n + 1; y, isFolded = section(n, y, "Upgrades in " .. dn, "dunUp", #ups > 0 and (GREEN .. #ups .. "|r") or nil)
      if not isFolded then
        if #ups == 0 then
          n = n + 1; y = item(n, y, GREY .. "Nothing here beats what you wear.|r", { single = true })
        else
          local shown = compact and 4 or 8
          for i, u in ipairs(ups) do
            if i > shown then break end
            local nm, link = RG.ItemInfo(u.id)
            local slotName = RG.SLOT_NAMES and RG.SLOT_NAMES[u.slot] or ""
            local later = u.lvl and u.lvl > (UnitLevel("player") or 1)
            n = n + 1
            y = item(n, y, (u.boss and (GOLD .. u.boss .. ":|r ") or "") .. (link or nm or (u.g and u.g.name) or ("item " .. u.id)),
              { single = true, indent = 12,
                right = GREEN .. "+" .. string.format("%.0f", u.d) .. "|r" .. (later and (GREY .. " L" .. u.lvl .. "|r") or ""),
                tip = (link or nm or "") .. "\n" .. GREEN .. string.format("+%.0f", u.d) .. "|r" .. GREY .. " for your " .. (slotName ~= "" and slotName or "gear") ..
                  (u.boss and (", from " .. u.boss) or ", a drop here") .. (later and (" (you can wear it at level " .. u.lvl .. ")") or "") .. "|r",
                onClick = u.g and function() RG.ShowItemSource(u.g) end or nil })
          end
          if #ups > shown then n = n + 1; y = item(n, y, GREY .. "+" .. (#ups - shown) .. " more on the Gear tab|r", { single = true, onClick = function() if RG.ShowTab then RG.ShowTab("gear") end end }) end
        end
        -- what it has for your 2nd spec's set (GearTrack.lua)
        local okP, sp, s2 = pcall(RG.GearSpecPiecesIn or function() return {} end, dn)
        if okP and s2 and sp and #sp > 0 then
          local names, tl = {}, {}
          for i, x in ipairs(sp) do
            local nm = RG.ItemName(x.g.id) or x.g.name or "item"
            if i <= 3 then names[#names + 1] = nm end
            tl[#tl + 1] = (x.g.src and (GOLD .. x.g.src .. ":|r ") or "") .. nm .. GREY .. "  +" .. string.format("%.0f", x.d) .. "|r"
          end
          n = n + 1
          y = item(n, y, "|cfff58cbaFor " .. s2.name .. ":|r " .. table.concat(names, GREY .. ", |r") .. (#sp > 3 and (GREY .. " +" .. (#sp - 3) .. "|r") or ""),
            { single = true, indent = 12, tip = "|cfff58cbaFor your " .. s2.name .. " set|r, from " .. dn .. ":\n" .. table.concat(tl, "\n") .. "\n\n" .. GOLD .. "Click:|r your " .. s2.name .. " set (Gear > Current Gear)",
              onClick = function() if RG.ShowSecondSet then RG.ShowSecondSet() end end })
        end
      end
      y = gap(y)
    end
  end
  -- 1. new quests nearby (your quest log)
  local new = view == "log" and RG.NearbyNewQuests and RG.NearbyNewQuests(8) or {}
  -- 2. the route (the ordered guide and zone quests): the zone's steps, one line each, the step you're on opened up into
  -- its quests; then what comes after (the guide: the next zones and dungeons; zone quests: where to go when it's done)
  local function oneLine(t) return (plain(t or ""):gsub("%s+", " "):gsub("^ ", "")) end
  -- the dungeons coming up on the plan (PlanView.lua): one being collected for or run now is the strip's card, not
  -- "coming up"
  local DUN = RG.DUNGEON_COLOR or "|cffb48cff"
  local function soonDungeons()
    local out = {}
    for _, m in ipairs(view == "guide" and RG.PlanMilestones and RG.PlanMilestones(4) or {}) do
      if not m.st.phase and m.name ~= stripDun then out[#out + 1] = m end
    end
    return out
  end
  local function dungeonRow(m, indent)
    n = n + 1
    y = item(n, y, DUN .. m.name .. "|r", { single = true, indent = indent or 8, right = GREY .. "at " .. m.at .. "|r",
      tip = DUN .. m.name .. "|r\n" .. GREY .. "A dungeon on the guide's way, about " .. tostring(m.mins) .. " minutes inside with a group.|r\n" ..
        RG.PlanMilestoneText(m) .. "\n\n" .. GOLD .. "Click:|r its page in Journey > Dungeons",
      onClick = function() if RG.ShowDungeon then RG.ShowDungeon(m.visit[1]) elseif RG.ShowTab then RG.ShowTab("route") end end })
  end
  local function comingUp(r)
    local rows = nextZones(r, 3)
    local duns = soonDungeons()
    if #rows == 0 and #duns == 0 then return end
    local isFolded
    n = n + 1; y, isFolded = section(n, y, "Coming up", "next")
    if isFolded then y = gap(y) return end
    -- (the zones in the plan's order, each dungeon put in at its level: "Thunder Bluff at 23, Wailing Caverns at 24")
    local di = 1
    for _, row in ipairs(rows) do
      while duns[di] and row.at and duns[di].at <= row.at do dungeonRow(duns[di]); di = di + 1 end
      local z = row.r.zone
      n = n + 1
      y = item(n, y, "|cffffffff" .. z .. "|r", { single = true, indent = 8, right = GREY .. RG.NextZoneLevels(row) .. "|r",
        tip = "|cffffffff" .. z .. "|r\n" .. GREY .. tostring(row.why or "") .. "|r\n\n" .. GOLD .. "Click:|r how to get there",
        onClick = function() local t = RG.TravelSummary and RG.TravelSummary(z); RG.Print(z .. ": " .. (t or "see Journey > Quests for the way there.")) end })
    end
    -- (and the next one after them, when it's within a few levels)
    local lvl = UnitLevel("player") or 1
    if duns[di] and (di == 1 or duns[di].at <= lvl + 4) then dungeonRow(duns[di]) end
    y = gap(y)
  end
  -- Right-click on a step of the Ordered Guide (T-D): skip it, its quest's chain, the rest of the stop, catch up, the
  -- dungeon it's for
  local function stepMenu(st)
    local e = {}
    local refresh = function() if RG.SyncObjective then RG.SyncObjective(RG.Objective(true)) end; RG.RefreshTracker() end
    e[#e + 1] = { "Skip this step", function() RG.SkipStop(st); refresh() end, right = "for an hour" }
    local seen, dn, first, quests = {}, {}, nil, {}
    for _, it in ipairs(st.items or {}) do
      if it.id and not seen[it.id] then
        seen[it.id] = true
        first = first or it.id
        if it.act ~= "turnin" then quests[#quests + 1] = it end
        local v = it.dungeon or (RG.WeaveQuestVisit and RG.WeaveQuestVisit(it.id))
        if v and not dn[v] then dn[#dn + 1] = v; dn[v] = true end
      end
    end
    for _, it in ipairs(quests) do
      local more = RG.QuestFollowers and #RG.QuestFollowers(it.id) or 0
      e[#e + 1] = { #quests == 1 and "Skip this quest" or ("Skip " .. tostring(it.title)), function() RG.DropChain(it.id) end,
        right = more > 0 and "and its chain" or "for good" }
    end
    local w = RG.PlanWhere and RG.PlanWhere()
    if w then
      e[#e + 1] = { sep = true }
      e[#e + 1] = { "Skip the rest of " .. w.zone, function() RG.SkipRestOfStop() end, right = w.left .. " step" .. (w.left == 1 and "" or "s") }
      local sp = RG.CatchUpSplit and RG.CatchUpSplit()
      if sp and #sp.drop > 0 then e[#e + 1] = { "Catch up here", function() RG.CatchUp() end, right = "keeps " .. #sp.keep } end
    end
    if #dn > 0 then e[#e + 1] = { sep = true } end
    for _, v in ipairs(dn) do
      e[#e + 1] = { v .. ": not now", function() RG.WeaveLater(v); refresh() end, right = "back at " .. ((UnitLevel("player") or 1) + (RG.WEAVE_LATER or 3)) }
      e[#e + 1] = { v .. ": never", function() RG.WeaveSkip(v); refresh() end }
    end
    if first and RG.ShowQuestInPlan then
      e[#e + 1] = { sep = true }
      e[#e + 1] = { "Show in the plan", function() RG.ShowQuestInPlan(first) end }
    end
    if RG.db.planBoxOff then e[#e + 1] = { "Show the next dungeon", function() RG.db.planBoxOff = nil; RG.RefreshTracker() end } end
    RG.ShowMenu(e, RG.PrepStepText and RG.PrepStepText(st.items[1]) or "Step")
  end
  -- A dungeon's quests the guide is collecting (T-A's group under the steps): what's in your log, what's still to pick up
  local function forDungeon()
    if view ~= "guide" then return end
    local m = RG.PlanMilestones and RG.PlanMilestones(1)[1]
    if not m or (not m.st.phase and (UnitLevel("player") or 1) < m.at) then return end
    local have, all = RG.PlanMilestoneCount(m)
    if all == 0 then return end
    local isFolded
    n = n + 1; y, isFolded = section(n, y, DUN .. "For " .. m.name .. "|r", "fordungeon", GREY .. have .. " of " .. all .. "|r")
    if isFolded then y = gap(y) return end
    local shown = 0
    local function row(level, title, why, opts)
      if shown >= 6 then return end
      shown = shown + 1
      opts.single, opts.indent, opts.right = true, 8, GREY .. why .. "|r"
      n = n + 1
      y = item(n, y, RG.LevelTag(level) .. "|cffd8c9a8" .. tostring(title) .. "|r", opts)
    end
    for _, q in ipairs(m.mine.done) do row(q.level, q.title, "ready", { noArrow = true, onClick = function() RG.OpenQuest(q.title, q.id) end }) end
    for _, q in ipairs(m.mine.left) do
      row(q.level, q.title, "in your log", { noArrow = true, tip = "|cffffffff" .. q.title .. "|r\nIn your quest log: done in the run.", onClick = function() RG.OpenQuest(q.title, q.id) end })
    end
    for _, p in ipairs(m.picks) do
      local z = p.wp and RG.MapZone and RG.MapZone(p.wp[1])
      local d = p.id and RG.QDATA and RG.QDATA[p.id]
      row(p.level or (d and d.l), p.name, z or "pick up", { wp = p.wp,
        tip = "|cffffffff" .. tostring(p.name) .. "|r\nTo pick up" .. (z and (" in " .. z) or "") .. (p.label and (", from " .. p.label) or "") .. ".\n\n" .. GOLD .. "Click:|r arrow on / off" })
    end
    if all > shown then n = n + 1; y = item(n, y, GREY .. "+" .. (all - shown) .. " more|r", { single = true, indent = 8, noArrow = true }) end
    y = gap(y)
  end
  -- under a quest whose starting item is in your bags: which item to click, and a button that does it at the right of
  -- the two lines (placed out of combat only)
  local function startLine(held, name, tip)
    if RG.TrackerItemPlace and RG.Opt("trackerItems") ~= false then RG.TrackerItemPlace(line(n), held, { title = name }) end
    n = n + 1
    y = item(n, y, "|cffe6e6e6Click " .. (held.name or "its item") .. " in your bags|r", { single = true, indent = 24, rpad = 32, tip = tip })
  end
  local function routeSection()
    local r = currentEntry()
    if not r then
      if view == "zone" then
        local zn = RG.FollowZone() or "here"
        local isFolded
        n = n + 1; y, isFolded = section(n, y, "Route · " .. zn, "route", GREY .. "no steps|r")
        if not isFolded then
          n = n + 1; y = item(n, y, GREY .. "No route steps in this zone.|r", { single = true, indent = 2,
            tip = "Zone Quests keeps to one zone's route, and " .. zn .. " has none. Go to a zone on the route (below), or pick one at the top of the tracker, and it follows you there." })
          y = RG.TrackerNextZones and RG.TrackerNextZones(n, y, item, nil) or y
          n = RG.trackerN or n
        end
        y = gap(y)
      end
      return
    end
    local key = r.zone .. "|" .. r.from
    local steps = RG.STEPS[key] or {}
    local cur = RG.NextStep(r)
    -- zone quests: the steps are the planner's stops, nearest first (the current step is the one the card shows); the
    -- route's own steps only when there's nothing to plan (a hand-written step, say)
    -- (the Ordered Guide plans its zone whole, RG.TRY.wide: it lists the planner's stops too)
    local planned = view == "zone" or (view == "guide" and RG.GuideWide and RG.GuideWide())
    local zstops = planned and RG.GuidePlan and (RG.GuidePlan() or {}).stops or nil
    if zstops and #zstops == 0 then zstops = nil end
    -- (the Ordered Guide on its planned order of zones, with nothing left planned here: the zone's done, and the list
    -- moves on in a moment. Not the route's own steps: the plan had left those quests out, and they read as more to do,
    -- under the step before them ticked "done"; Hillsbrad Foothills, the user's screenshot, 2026-12-22)
    local listDone = planned and view == "guide" and not zstops and RG.ListZone and RG.ListZone() ~= nil
    local right
    local runV = view == "guide" and (RG.GuidePlan and (RG.GuidePlan() or {}).run) or nil
    if zstops then right = GREY .. (#zstops + (runV and 1 or 0)) .. " to do|r"
    elseif listDone then right = runV and (GREY .. "1 to do|r") or (GREEN .. "done|r")
    elseif #steps == 0 then right = GOLD .. "new zone|r"
    elseif cur then right = GREY .. "step " .. cur .. " of " .. #steps .. "|r"
    else right = GREEN .. "done|r" end
    local isFolded
    -- (RG.TRY.list: the stops are the list's zone's, which in a capital, or with another entry's quests, isn't the
    -- route entry's: named as it is, and the way there is the way to it)
    local planZone = view == "guide" and RG.ListZone and RG.ListZone() or nil
    -- (not when the entry is that zone's own, or an area of it with no map of its own: the Valley of Trials is Durotar's)
    if planZone and (RG.ZoneIs(planZone, r.zone) or (RG.GuideEntryZone and RG.GuideEntryZone(r) == planZone)) then planZone = nil end
    n = n + 1; y, isFolded = section(n, y, (zstops and "Steps · " or "Route · ") .. (planZone or r.zone), "route", right)
    if isFolded then y = gap(y) return end
    -- the smart zone order's other good zones (the ordered guide)
    if view == "guide" and RG.SmartAlternatives and RG.db.smart ~= false then
      local ok, alts = pcall(RG.SmartAlternatives, r)
      if ok and alts and #alts > 0 then
        local names = {}
        for _, o in ipairs(alts) do names[#names + 1] = o.r.zone end
        n = n + 1
        y = item(n, y, GREY .. "Also good: " .. table.concat(names, ", ") .. "|r", { single = true, indent = 2,
          tip = GOLD .. "Smart zone order|r picks the zone that suits your level, where you are and your quest log.\n\n" .. (function() local t = {} for _, o in ipairs(alts) do t[#t + 1] = "|cffffffff" .. o.r.zone .. "|r: " .. o.why end return table.concat(t, "\n") end)() .. "\n\n" .. GOLD .. "Settings > Tracker|r turns it off." })
      end
    end
    -- a flight master you haven't learned yet, close by: grab it while you're here
    if RG.NearbyFlight then
      local fe = RG.NearbyFlight()
      if fe then
        n = n + 1
        y = item(n, y, (isTarget(fe.wp) and ARROW or RG.PIN or "") .. GOLD .. "Grab the " .. fe.node .. " flight path|r", { single = true, indent = 2, wp = fe.wp,
          right = GREY .. math.floor(fe.dist) .. " yd|r",
          tip = GOLD .. "Flight path nearby:|r " .. fe.node .. " (" .. fe.zone .. ")" .. (fe.npc and (", from " .. fe.npc) or "") .. ".\nLearn it now and you can fly back here later instead of running." ..
            (fe.known == nil and ("\n" .. GREY .. "Already have it? Talk to any flight master once and Waypath+ remembers which ones you know.|r") or "") ..
            "\n\n" .. GOLD .. "Click:|r arrow on / off\n" .. GOLD .. "Right-click:|r show it on the map",
          onRightClick = function() RG.PinWaypoint(fe.wp) end })
      end
    end
    -- one step: its number in a ring (a tick once done), the place, and how much is left; the whole text in its tooltip
    local function stepRow(i, state)
      local ql, qd, qt, place, levels = RG.StepQuestLines(r, i, quests)
      local sk = key .. "#" .. i
      local wp = RG.StepWaypoint and RG.StepWaypoint(r, i)
      local full = oneLine(steps[i])
      local rt
      if state == "done" then rt = GREY .. "done|r"
      elseif ql and state == "cur" then rt = GOLD .. qd .. "/" .. qt .. "|r"
      elseif ql and #ql > 0 then rt = GREY .. #ql .. " quest" .. (#ql == 1 and "" or "s") .. "|r" end
      local drops = ""
      if state == "cur" and ql and RG.DropTip then
        for _, l in ipairs(ql) do if l.act ~= "turnin" and l.act ~= "later" then drops = drops .. RG.DropTip(l.id):gsub("^\n\n" .. GOLD:gsub("%p", "%%%0") .. "Drops:|r", "") end end
        if drops ~= "" then drops = "\n\n" .. GOLD .. "Drops:|r" .. drops end
      end
      local col = (state == "cur" and "|cffffffff") or (state == "done" and GREY) or "|cffd6d6d6"
      n = n + 1
      y = item(n, y, (isTarget(wp) and ARROW or "") .. col .. (place or full) .. "|r" .. ((state == "cur" and levels) and (GREY .. "  ·  " .. levels .. "|r") or ""),
        { single = true, indent = 22, step = { n = i, state = state }, band = state == "cur", right = rt, wp = wp,
          tip = "|cffffffff" .. full .. "|r" .. (ql and ("\n" .. GREY .. qd .. " of " .. qt .. " quests done|r") or "") .. drops .. "\n\n" ..
            (wp and (GOLD .. "Click:|r arrow on / off\n" .. GOLD .. "Right-click:|r show it on the map\n") or "") ..
            (state ~= "done" and (GOLD .. "Shift-click:|r skip this step") or GREY .. "Done|r"),
          onClick = function() if state ~= "done" and IsShiftKeyDown and IsShiftKeyDown() then RG.TickStep(sk, steps[i]) end end,
          onRightClick = wp and function() RG.Follow(wp) end or nil })
      return ql, wp, sk, full
    end
    -- what's left to do once the zone's steps are listed: the way there, and (zone quests) where to go after
    local function afterSteps()
      if RG.TravelSummary then
        local to = planZone or r.zone
        local tip = RG.TravelSummary(to)
        local cardWp = planZone and RG.Objective and (RG.Objective() or {}).wp or nil
        if tip then n = n + 1; y = item(n, y, GOLD .. "Getting there:|r " .. tip, { single = true, indent = 2, wp = cardWp or destWp(r), tip = GOLD .. "Getting there:|r " .. tip .. "\n\nThe quickest way from here, using your hearthstone, the flight paths you know, zeppelins and boats.\n\n" .. GOLD .. "Click:|r arrow to the first stop in " .. to }) end
      end
      if view == "zone" then
        local names = {}
        for _, o in ipairs(nextZones(r, 2)) do names[#names + 1] = o.r.zone end
        if #names > 0 then
          n = n + 1; y = item(n, y, GREY .. "When it's done: " .. table.concat(names, " or ") .. "|r", { single = true, indent = 2,
            tip = "Zone Quests keeps to " .. r.zone .. ". When it's done, go to one of these (or pick one at the top of the tracker) and it follows you there." })
        end
      end
    end
    -- the Ordered Guide's dungeon to run now (DungeonWeave.lua, Guide.lua plan.run): the first step, a row of its own.
    -- It's the card until you click another step or work on a quest; a click on it brings it back.
    if runV then
      local okR, ro = pcall(RG.Objective or function() end)
      local isRun = okR and ro and ro.kind == "run"
      local vname = RG.WeaveName(runV)
      local mine = RG.WeaveInLog and RG.WeaveInLog(runV) or { left = {}, done = {} }
      local ent = RG.WAYPOINTS and RG.WAYPOINTS.dungeons and RG.WAYPOINTS.dungeons[runV[1]]
      local names = {}
      for _, q in ipairs(mine.left) do names[#names + 1] = "  " .. q.title end
      local refresh = function() if RG.SyncObjective then RG.SyncObjective(RG.Objective(true)) end; RG.RefreshTracker() end
      n = n + 1
      y = item(n, y, ((ent and isTarget(ent)) and ARROW or "") .. (isRun and "|cffffffff" or "|cffd6d6d6") .. "Run " .. DUN .. vname .. "|r",
        { single = true, indent = 22, step = { n = 1, state = isRun and "cur" or "todo" }, band = isRun, noArrow = true,
          right = GREY .. #mine.left .. " quest" .. (#mine.left == 1 and "" or "s") .. " inside|r",
          tip = "|cffffffff" .. "Run " .. vname .. "|r\n" .. GREY .. "With a group: about " .. runV.mins .. " minutes inside|r" ..
            (#names > 0 and ("\n\n" .. GOLD .. "To finish inside:|r\n" .. table.concat(names, "\n")) or "") ..
            "\n\n" .. GOLD .. "Click:|r make it the current step (arrow to the entrance)\n" .. GOLD .. "Right-click:|r not now, or skip it for good",
          onClick = function()
            if RG.PickManually then RG.PickManually(nil) end
            if ent then
              if not RG.Opt("arrow") then RG.db.arrow = true end
              RG.PinWaypoint(ent, true)
              if RG.RefreshArrow then RG.RefreshArrow() end
            end
            refresh()
          end,
          onRightClick = function()
            if not RG.ShowMenu then return end
            RG.ShowMenu({
              { vname .. ": not now", function() RG.WeaveLater(runV); refresh() end, right = "back at " .. ((UnitLevel("player") or 1) + (RG.WEAVE_LATER or 3)) },
              { vname .. ": never", function() RG.WeaveSkip(runV); refresh() end },
            })
          end })
    end
    if zstops then
      -- zone quests: the planner's stops, the one the current step shows opened up into everything at that stop
      local okO, o = pcall(RG.Objective or function() end)
      local curStop = okO and o and o.stop or nil
      -- (a place you picked that isn't a stop, or the dungeon's Run row above: none of these is current)
      local picked = okO and o and (o.kind == "pick" or o.kind == "run")
      local shownS = 0
      local limit = RG.trackerAllSteps and #zstops or 6
      for i, st in ipairs(zstops) do
        if shownS < limit then
          shownS = shownS + 1
          local it = st.items[1]
          local isCur = (curStop and st == curStop) or (not curStop and not picked and i == 1)
          local text = RG.PrepStepText(it)
          -- (a quest the guide collects for a dungeon: the dungeon's short name, in its colour)
          local dv
          if view == "guide" then
            for _, x in ipairs(st.items) do dv = dv or x.dungeon or (x.id and RG.WeaveQuestVisit and RG.WeaveQuestVisit(x.id)) end
          end
          local dtag = dv and (DUN .. RG.DungeonShort(dv) .. "|r") or nil
          local yd = st.pd and (GREY .. RG.FormatYards(math.floor(st.pd)) .. "|r") or nil
          n = n + 1
          y = item(n, y, (isTarget(st.wp) and ARROW or "") .. (isCur and "|cffffffff" or "|cffd6d6d6") .. text .. "|r" .. (it.extra and EXTRA_TAG or ""),
            { single = true, indent = 22, step = { n = i + (runV and 1 or 0), state = isCur and "cur" or "todo" }, band = isCur, wp = st.wp,
              right = (dtag and yd) and (dtag .. "  " .. yd) or dtag or yd,
              tip = "|cffffffff" .. text .. "|r\n" .. GREY .. tostring(it.title) .. (st.wp and st.wp[4] and st.wp[4] ~= it.title and (", " .. st.wp[4]) or "") .. "|r" ..
                (it.extra and EXTRA_TIP or "") ..
                (RG.DropTip and it.act ~= "turnin" and RG.DropTip(it.id, it.act == "doing" and it.label or nil) or "") ..
                (dv and ("\n" .. DUN .. "For " .. dv .. "|r") or "") ..
                "\n\n" .. GOLD .. "Click:|r arrow on / off\n" .. GOLD .. "Right-click:|r " .. (view == "guide" and "skip it, its chain, the rest of the zone, or catch up" or "skip this stop for an hour (/wp undo brings it back)"),
              onRightClick = function()
                if view == "guide" and RG.ShowMenu then stepMenu(st) return end
                if RG.SkipStop then RG.SkipStop(st); if RG.SyncObjective then RG.SyncObjective(RG.Objective(true)) end; RG.RefreshTracker() end
              end })
          -- every quest at the stop, each on a line of its own (not only the current stop's: Violence Into Verdure's last
          -- wreck, where Celastrus also drops, showed only Celastrus, with nothing to click to get back to it)
          for k = 2, #st.items do
            local x = st.items[k]
            local xt = RG.PrepStepText(x)
            n = n + 1
            y = item(n, y, GREY .. xt .. "|r" .. ((x.act == "doing" and x.title ~= it.title) and (GREY .. "  ·  " .. tostring(x.title) .. "|r") or "") .. (x.extra and EXTRA_TAG or ""),
              { single = true, indent = 30, band = isCur, noArrow = true,
                tip = "|cffffffff" .. xt .. "|r\n" .. GREY .. tostring(x.title) .. "|r" .. (x.extra and EXTRA_TIP or "") ..
                  (RG.DropTip and x.act ~= "turnin" and RG.DropTip(x.id, x.act == "doing" and x.label or nil) or "") ..
                  "\n\n" .. GOLD .. "Click:|r make it the current step (arrow on)",
                onClick = st.wp and function() RG.Follow(st.wp, { id = x.id, act = x.act }) end or nil })
          end
        end
      end
      if #zstops > 6 then
        local more = #zstops - shownS
        n = n + 1
        y = item(n, y, GREY .. (RG.trackerAllSteps and "Show fewer steps" or ("+" .. more .. " more step" .. (more == 1 and "" or "s"))) .. "|r",
          { single = true, indent = 22, noArrow = true,
            tip = RG.trackerAllSteps and "Fold the list back to the next 6 stops." or "Show every stop in the list (until you log out).",
            onClick = function() RG.trackerAllSteps = not RG.trackerAllSteps; RG.RefreshTracker() end })
      end
      -- the zone's quests in your log the plan can't take you to here, and why (their mobs are in another zone, there's no
      -- known place for them, or what's left is a reputation), so the list doesn't look cut short
      do
        local rest = RG.AlsoInLog(planZone or r.zone, zstops, quests, view)
        if #rest > 0 then
          n = n + 1; y = item(n, y, "|cffc9a54aAlso in your log|r", { single = true, indent = 2, right = "|cff9a8a6a" .. #rest .. "|r",
            tip = "Your " .. r.zone .. " quests the plan doesn't do now: their objectives or the one to hand them in to are in another zone, it does them at a later level (\"at 17\"), the guide leaves them out and they aren't on its way (\"not worth it\"), their items hardly ever drop, there's no known place for them, or what's left is a reputation. Hover one for more; click to see it in Journey > Quests." })
          for i, e in ipairs(rest) do
            if i > 5 and not RG.trackerAllLog then
              n = n + 1
              y = item(n, y, GREY .. "+" .. (#rest - 5) .. " more in your quest log|r", { single = true, indent = 12, noArrow = true,
                tip = "Show all of them (until you log out).",
                onClick = function() RG.trackerAllLog = true; RG.RefreshTracker() end })
              break
            end
            local q = e.q
            n = n + 1
            -- (click: do it now, RG.ChooseQuest: the plan takes it in until it's done and it's the card; the user's
            -- pick, 2026-12-22. Not the row's own arrow click: that made the quest's spot a bare "Head to" pick)
            local chosenQ = RG.QuestChosen and RG.QuestChosen(q.id)
            y = item(n, y, RG.LevelTag(q.level) .. "|cff9a8a6a" .. q.title .. "|r", { single = true, indent = 12, right = "|cff9a8a6a" .. e.why .. "|r", wp = q.wp, noArrow = true,
              tip = questTip(q) .. (e.plan and ("\n\n" .. GOLD .. e.plan .. "|r") or "") ..
                (chosenQ and ("\n\n" .. GOLD .. "You chose to do it|r, but the guide has no place for it from here.") or "") ..
                "\n\n" .. GOLD .. "Click:|r do it now (the guide plans it until it's done)\n" .. GOLD .. "Right-click:|r more",
              onClick = function() if q.id and RG.ChooseQuest then RG.ChooseQuest(q.id, q.wp) else RG.OpenQuest(q.title, q.id) end end,
              onRightClick = function()
                local m = {}
                if q.id and RG.ChooseQuest then m[#m + 1] = { "Do it now", function() RG.ChooseQuest(q.id, q.wp) end } end
                if RG.ShowQuestInPlan then m[#m + 1] = { "Show in Journey > Quests", function() RG.ShowQuestInPlan(q.id) end } end
                m[#m + 1] = { "Open in quest log", function() RG.OpenQuest(q.title, q.id) end }
                if chosenQ then m[#m + 1] = { "Leave it out again", function() RG.UnchooseQuest(q.id); RG.RefreshTracker() end } end
                if RG.ShowMenu then RG.ShowMenu(m, q.title) else RG.OpenQuest(q.title, q.id) end
              end })
          end
          if RG.trackerAllLog and #rest > 5 then
            n = n + 1
            y = item(n, y, GREY .. "Show fewer|r", { single = true, indent = 12, noArrow = true,
              tip = "Fold the list back to 5 quests.",
              onClick = function() RG.trackerAllLog = false; RG.RefreshTracker() end })
          end
        end
      end
      afterSteps()
    elseif cur and not listDone then
      -- the step done just before it (where you are in the zone)
      for i = cur - 1, 1, -1 do if RG.StepIsDone(r, i) then stepRow(i, "done") break end end
      local qlines, wp, sk, full = stepRow(cur, "cur")
      if qlines then
        -- the arrow goes to the first thing to do: a hand-in, else a pick-up, else the hub
        if RG.AutoPin and not (RG.Opt("smartPlan") and RG.Objective and RG.Objective()) then
          local first = qlines[1]
          if first and first.wp and (first.act == "turnin" or first.act == "pickup") then RG.AutoPin(sk .. "@" .. first.act .. first.id, first.wp)
          elseif wp then RG.AutoPin(sk, wp) end
        end
        -- its quests, one line each: an icon per kind of task, like the quest log (? hand in, ! pick up, sword to do, clock for later)
        local VERB = { turnin = "|TInterface\\GossipFrame\\ActiveQuestIcon:13:13:0:-1|t ", pickup = "|TInterface\\GossipFrame\\AvailableQuestIcon:13:13:0:-1|t ",
          doing = "|TInterface\\Icons\\INV_Sword_27:13:13:0:-1:64:64:5:59:5:59|t ", later = "|TInterface\\Icons\\INV_Misc_PocketWatch_01:13:13:0:-1:64:64:5:59:5:59|t " }
        local shownL = 0
        for _, l in ipairs(qlines) do
          if shownL < 6 then
            shownL = shownL + 1
            local nameCol = (l.act == "later" and GREY) or (l.act == "turnin" and "|cff8be0a4") or (l.act == "doing" and "|cff9fd4ff") or "|cffffffff"
            local rt
            if l.act == "turnin" then rt = GREEN .. "hand in|r"
            elseif l.act == "pickup" then
              local sk = RG.PickupStart and RG.PickupStart(l.id, l.npc)
              rt = GREY .. (sk == "loot" and "loot" or sk == "click" and "click" or "pick up") .. "|r"
            elseif l.act == "doing" then rt = l.prog and ("|cffffffff" .. l.prog .. "|r") or (GREY .. "in your log|r")
            else rt = GREY .. "later|r" end
            local tip
            if l.act == "turnin" then tip = "Done: take it back to " .. (l.npc or "the quest giver") .. "."
            elseif l.act == "pickup" then tip = l.how or ("Get this quest from " .. (l.npc or "the quest giver") .. ".")
            elseif l.act == "doing" then tip = "In your quest log: finish its objectives."
            else tip = "Not open yet: it becomes available " .. l.npc .. "." end
            if l.wp then tip = tip .. "\n\n" .. GOLD .. "Click:|r arrow on / off\n" .. GOLD .. "Right-click:|r show it on the map" end
            if l.act == "doing" then tip = tip .. (l.wp and "\n" or "\n\n") .. GOLD .. "Click:|r open the quest" end
            -- what kind of quest it is, and the one thing people get wrong about it (QuestNotes.lua)
            local qn = RG.QuestNote(l.id)
            tip = tip .. noteTip(qn) .. upTip(l.id) .. ((RG.DropTip and l.act ~= "turnin" and l.act ~= "later") and RG.DropTip(l.id) or "")
            n = n + 1
            y = item(n, y, (isTarget(l.wp) and ARROW or "") .. VERB[l.act] .. nameCol .. l.name .. "|r" .. ((qn and qn.tag) and ("  " .. qn.tag) or "") .. upTag(l.id),
              { single = true, indent = 26, band = true, right = rt, wp = l.wp, tip = "|cffffffff" .. l.name .. "|r\n" .. tip,
                onClick = function() if l.act == "doing" then RG.OpenQuest(l.name, l.id) elseif l.wp then RG.PinWaypoint(l.wp) end end,
                onRightClick = l.wp and function() RG.Follow(l.wp, { id = l.id }) end or nil })
          end
        end
        if #qlines > shownL then n = n + 1; y = item(n, y, GREY .. "+" .. (#qlines - shownL) .. " more|r", { single = true, indent = 26, band = true, noArrow = true }) end
      else
        -- a hand-written step: what it says, in full
        if wp and RG.AutoPin then RG.AutoPin(sk, wp) end
        n = n + 1
        y = item(n, y, GREY .. full .. "|r", { indent = 22, band = true, wp = wp,
          tip = GOLD .. "Shift-click:|r tick this off" .. (wp and ("\n" .. GOLD .. "Click:|r arrow on / off\n" .. GOLD .. "Right-click:|r show " .. tostring(wp[4]) .. " on the map") or ""),
          onClick = function() if IsShiftKeyDown and IsShiftKeyDown() then RG.TickStep(sk, steps[cur]) end end,
          onRightClick = wp and function() RG.Follow(wp) end or nil })
      end
      -- the steps after it
      local shownN, more = 0, 0
      local limitN = RG.trackerAllSteps and #steps or 4
      for i = 1, #steps do
        if i ~= cur and not RG.StepIsDone(r, i) then
          if shownN < limitN then shownN = shownN + 1; stepRow(i, "todo") else more = more + 1 end
        end
      end
      if more > 0 or (RG.trackerAllSteps and shownN > 4) then
        n = n + 1
        y = item(n, y, GREY .. (RG.trackerAllSteps and "Show fewer steps" or ("+" .. more .. " more step" .. (more == 1 and "" or "s"))) .. "|r",
          { single = true, indent = 22, noArrow = true,
            tip = (RG.trackerAllSteps and "Fold the list back to the next 4 steps." or "Show every step left in this zone (until you log out)."),
            onClick = function() RG.trackerAllSteps = not RG.trackerAllSteps; RG.RefreshTracker() end })
      end
      afterSteps()
    elseif #steps == 0 and not listDone then
      n = n + 1; y = item(n, y, GOLD .. "New zone: steps are coming.|r " .. GREY .. "Take the quests you find here. Journey > Quests has other zones for your level.|r", { onClick = function() if RG.ShowTab then RG.ShowTab("route") end end })
    elseif view == "zone" then
      n = n + 1; y = item(n, y, GREEN .. "All done in " .. r.zone .. ".|r", { single = true, onClick = function() if RG.ShowTab then RG.ShowTab("route") end end,
        tip = "Zone Quests keeps to one zone, so it won't send you elsewhere. Go to the next zone yourself (below), or pick one at the top of the tracker, and it follows you there.\n\n" .. GOLD .. "Click:|r Journey > Quests" })
      y = RG.TrackerNextZones and RG.TrackerNextZones(n, y, item, r) or y
      n = RG.trackerN or n
    else
      -- (the Ordered Guide on its planned order of zones moves on by itself in a few seconds: Smart.lua RG.ListTick)
      local onList = RG.ListZone and RG.ListZone()
      n = n + 1; y = item(n, y, GREEN .. (onList and "All done here: on to the next zone in a moment." or "All done here. Journey > Quests has your next zone.") .. "|r",
        { single = true, onClick = function() if onList and RG.MarkObjectiveDirty then RG.MarkObjectiveDirty(); RG.RefreshTracker() elseif RG.ShowTab then RG.ShowTab("route") end end })
    end
    local u = lastTick(key .. "#")
    if u then
      local short = oneLine(u.text); if #short > 30 then short = short:sub(1, 28) .. "..." end
      n = n + 1
      y = item(n, y, GREY .. "Skipped: " .. short .. "|r", { single = true, right = GOLD .. "Undo|r", tip = "Click to put this step back on your list.\n" .. GREY .. oneLine(u.text) .. "\n/wp undo does the same.|r",
        onClick = function() RG.UndoTick() end })
    end
    y = gap(y)
    -- (no "Recommended dungeons" section: the Ordered Guide's dungeons are woven into its plan, DungeonWeave.lua, and a
    -- list beside it read as more to do; the user, 2026-12-19)
    if view == "guide" then forDungeon(); comingUp(r) end
  end
  -- looted items that start a quest, over the route's steps: a line each with the item to click, and its button
  local function bagSection()
    local list = RG.BagQuests and RG.BagQuests(view == "guide") or {}
    if #list == 0 then return end
    local isFolded
    n = n + 1; y, isFolded = section(n, y, "Start from your bags", "bagquests", GREY .. #list .. "|r")
    if not isFolded then
      for _, e in ipairs(list) do
        local tip = "|cffffffff" .. e.name .. "|r" .. (e.level and (GREY .. "  (level " .. e.level .. ")|r") or "") .. "\n|cffffffff" ..
          (e.held.name or "The item that starts it") .. "|r" .. GREY .. " is in your bags: click it to start the quest.|r"
        n = n + 1
        y = item(n, y, RG.LevelTag(e.level) .. "|cffffffff" .. e.name .. "|r", { single = true, indent = 8, rpad = 32, right = GOLD .. "start it|r", tip = tip })
        startLine(e.held, e.name, tip)
      end
    end
    y = gap(y)
  end
  if view == "guide" or view == "zone" then bagSection(); routeSection() end
  -- 2b. at 60, Pix Xizzix's weekly quest until you've picked it up this week (Weekly.lua; the user's pick, 2026-12-06):
  -- under the route's steps, over every other view's list
  local pix = RG.PixReminder and RG.PixReminder()
  if pix then
    local isFolded
    n = n + 1; y, isFolded = section(n, y, "Weekly quest", "pixweekly", GREY .. RG.PixLeft(pix.left) .. " left|r")
    if not isFolded then
      n = n + 1
      y = item(n, y, "Pick up " .. (pix.q and ("|cffffffff" .. pix.q.name .. "|r") or "this week's In Demand quest") .. " from Pix Xizzix, Booty Bay",
        { wp = RG.PIX_WP, tip = "|cffffffffPix Xizzix|r, Booty Bay\nOne In Demand quest a week: an item from each of three dungeons.\n\n" .. GOLD .. "Click:|r arrow on / off" })
    end
    y = gap(y)
  end
  if view == "log" and #quests > 0 then
    local ready = 0
    for _, q in ipairs(quests) do if q.complete then ready = ready + 1 end end
    local isFolded
    n = n + 1; y, isFolded = section(n, y, "Quests", "quests", GREY .. #quests .. "/" .. ((C_QuestLog.GetMaxNumQuestsCanAccept and C_QuestLog.GetMaxNumQuestsCanAccept()) or 20) .. (ready > 0 and ("  ·  " .. GREEN .. ready .. " ready|r") or "") .. "|r")
    if not isFolded then
      -- turn-in run: the arrow chains through every ready quest, nearest first
      local readyWp = RG.ReadyQuests and #RG.ReadyQuests() or 0
      local running = RG.TurnInRunActive and RG.TurnInRunActive()
      if readyWp >= 2 or running then
        n = n + 1
        y = item(n, y, (running and (GREEN .. "Turn-in run on|r" .. GREY .. ": " .. readyWp .. " left (click to stop)|r") or (GREEN .. "Turn-in run|r" .. GREY .. ": " .. readyWp .. " ready, nearest first|r")),
          { single = true, indent = 2, tip = "Click: the arrow takes you to each ready quest in turn, nearest first, and moves on as you hand them in.",
            onClick = function() if RG.TurnInRun then RG.TurnInRun() end end })
      end
      -- grouped by zone: the zone you're in first, then the nearest zones
      local here = RG.ZoneName()
      local groups, byZone = {}, {}
      -- quests you hid from the tracker (right-click > Hide); gone from the list once they leave your log
      local hiddenQ, hiddenN = RG.db.trackerHidden, 0
      if hiddenQ then
        local inLog = {}
        for _, q in ipairs(quests) do inLog[q.id] = true end
        for id in pairs(hiddenQ) do if not inLog[id] then hiddenQ[id] = nil end end
        if next(hiddenQ) == nil then RG.db.trackerHidden = nil; hiddenQ = nil end
      end
      for _, q in ipairs(quests) do
        if hiddenQ and hiddenQ[q.id] then hiddenN = hiddenN + 1 else
        local z = q.zone or "Other"
        local g = byZone[z]
        if not g then g = { zone = z, list = {}, here = (z == here) }; byZone[z] = g; groups[#groups + 1] = g end
        g.list[#g.list + 1] = q
        if q.dist and (not g.dist or q.dist < g.dist) then g.dist = q.dist end
        if q.complete then g.ready = (g.ready or 0) + 1 end
        g.minLevel = math.min(g.minLevel or 99, q.level or 99)
        end
      end
      table.sort(groups, function(a2, b2)
        if a2.here ~= b2.here then return a2.here end
        if (a2.dist ~= nil) ~= (b2.dist ~= nil) then return a2.dist ~= nil end
        if a2.dist and b2.dist and a2.dist ~= b2.dist then return a2.dist < b2.dist end
        return a2.minLevel < b2.minLevel
      end)
      local shownQ, hidden = 0, 0
      for _, g in ipairs(groups) do
        if shownQ >= MAXQ or (compact and not g.here and not g.ready and (g.dist or 1e9) > 2500) then hidden = hidden + #g.list   -- compact: far zones fold into "+N more"
        else
          local zf = RG.db.trackerFold and RG.db.trackerFold["zone:" .. g.zone]
          n = n + 1
          y = item(n, y, (zf and "+ " or "") .. "|cffc9a54a" .. g.zone .. "|r" .. (g.here and "|cff9a8a6a  (you're here)|r" or ""),
            { single = true, indent = 2, right = "|cff9a8a6a" .. #g.list .. (g.ready and ("  ·  |cff1eff00" .. g.ready .. " ready|r") or "") .. "|r",
              tip = "Click to fold or show this zone's quests.",
              onClick = function()
                RG.db.trackerFold = RG.db.trackerFold or {}
                RG.db.trackerFold["zone:" .. g.zone] = not RG.db.trackerFold["zone:" .. g.zone] or nil
                RG.RefreshTracker()
              end })
          if not zf then
            -- one quest line (level, name, progress, distance)
            local function questLine(q)
                local frac
                if not q.complete and q.prog then
                  local sum, k = 0, 0
                  for a, b in tostring(q.prog):gmatch("(%d+)%s*/%s*(%d+)") do
                    a, b = tonumber(a), tonumber(b)
                    if b and b > 0 then sum = sum + math.min(1, a / b); k = k + 1 end
                  end
                  if k > 0 then frac = sum / k end
                end
                local status
                if q.complete then status = "|cff1eff00turn in|r"
                elseif q.failed then status = "|cffff3333failed|r"
                else status = q.prog and ("|cffffffff" .. q.prog .. "|r") or "" end
                -- (as the quest log reads: no distance on the line, it's in the tooltip)
                local where = ""
                -- objectives under the quest (a setting)
                local objOn = RG.Opt("trackerObjectives") and not q.failed
                if objOn and RG.Opt("trackerFocus") and RG.TrackerQuestActive and not q.complete then objOn = RG.TrackerQuestActive(q) end   -- only the quest being worked on opens
                -- a quest with a usable item (a horn, a vial) gets its button at the right of its line (the current step's card has one too)
                local itm = RG.Opt("trackerItems") and RG.QuestItemFor and RG.QuestItemFor(q) or nil
                local rpad = itm and 32 or nil
                n = n + 1
                local titleN = n
                local qn = RG.QuestNote(q.id, q.group)
                local rbase = objOn and ((q.failed and status or "") .. where) or (status .. where)
                local tm = RG.TrackerTimerText and RG.TrackerTimerText(q.id) or ""   -- a timed quest: the time left, ticking
                -- the title in its level's colour (grey, green, yellow, orange, red), green once it's ready to hand in
                local tcol = q.complete and "|cff1eff00" or ((q.level and RG.QuestColor and RG.QuestColor(q.level)) or "|cffcc9947")
                y = item(n, y, (isTarget(q.wp) and ARROW or "") .. RG.LevelTag(q.level) .. upFront(q.id) .. tcol .. q.title .. "|r" .. (q.group and (GREY .. " (group)|r") or "") .. ((qn and qn.tag) and ("  " .. qn.tag) or ""),
                  { single = true, indent = 12, quest = true, rpad = rpad, right = tm .. rbase, timer = tm ~= "" and q.id or nil, rbase = rbase,
                    tip = questTip(q), wp = q.wp,
                    -- a quest ready to hand in: click points the arrow at the hand-in, right-click opens it
                    onClick = function()
                      -- Shift-click with a chat box open: link the quest in chat
                      if IsShiftKeyDown and IsShiftKeyDown() and RG.LinkQuestInChat and RG.LinkQuestInChat(q) then return end
                      if q.complete and q.wp and not (IsShiftKeyDown and IsShiftKeyDown()) then RG.Follow(q.wp, { id = q.id }) else RG.OpenQuest(q.title, q.id) end
                    end,
                    menu = function()
                      local e = {}
                      e[#e + 1] = { "Link in chat", function() if not (RG.LinkQuestInChat and RG.LinkQuestInChat(q, true)) then RG.Print("Open a chat box first (press Enter), then try again.") end end }
                      e[#e + 1] = { "Hide from the tracker", function() RG.db.trackerHidden = RG.db.trackerHidden or {}; RG.db.trackerHidden[q.id] = true; RG.RefreshTracker() end }
                      if q.wp then e[#e + 1] = { q.complete and "Arrow to the hand-in" or "Arrow to this quest", function() RG.Follow(q.wp, { id = q.id }) end } end
                      e[#e + 1] = { "Open in your quest log", function() RG.OpenQuest(q.title, q.id) end }
                      if not q.complete then e[#e + 1] = { "Skip it for now (10 min)", function() if RG.SkipQuest then RG.SkipQuest(q.title) end; RG.RefreshTracker() end } end
                      return e, RG.LevelTag(q.level) .. q.title
                    end,
                    -- right-click: the arrow follows this quest
                    onRightClick = function()
                      if q.wp then RG.Follow(q.wp, { id = q.id })
                      else RG.Print("No location known for " .. q.title .. " yet. Click it to open the quest.") end
                    end })
                if itm and RG.TrackerItemPlace then RG.TrackerItemPlace(lines[titleN], itm, q) end
                if not objOn then return end
                if q.complete then
                  n = n + 1
                  y = item(n, y, GREEN .. "Ready to hand in|r" .. ((q.label and q.label ~= "") and (GREY .. " at " .. q.label .. "|r") or ""),
                    { single = true, indent = 24, tickAt = 10, rpad = rpad, tip = GREEN .. "Done: ready to hand in|r\n\n" .. GOLD .. "Click:|r arrow to the hand-in",
                      onClick = function() if q.wp then RG.Follow(q.wp, { id = q.id }) else RG.OpenQuest(q.title, q.id) end end })
                  return
                end
                for oi, o in ipairs(q.objs or {}) do
                  if o.text and o.text ~= "" then
                    local name, have, need, done, col = RG.TrackerObjective(o)
                    n = n + 1
                    y = item(n, y, (done and GREY or "|cffe6e6e6") .. name .. "|r",
                      { single = true, indent = 24, tickAt = done and 10 or nil, rpad = rpad, live = { q.id, oi },
                        right = (need and need > 0) and (col .. (have or 0) .. "/" .. need .. "|r") or nil,
                        -- hover: where it is (worked out when you point at it, not on every redraw)
                        tipFn = function()
                          local t = "|cffffffff" .. name .. "|r" .. ((need and need > 0) and (GREY .. "  " .. (have or 0) .. "/" .. need .. "|r") or "")
                          if not done then
                            local wp, src, dist = RG.QuestObjectiveSpot and RG.QuestObjectiveSpot(q.title, name)
                            if wp then
                              local zone = C_Map and C_Map.GetMapInfo and wp[1] and C_Map.GetMapInfo(wp[1])
                              t = t .. "\n" .. GREY .. "Nearest: " .. ((src and src ~= name) and (src .. ", ") or "") .. ((zone and zone.name) and (zone.name .. ", ") or "") ..
                                (dist and RG.FormatYards and RG.FormatYards(dist) or "") .. "|r"
                            else t = t .. "\n" .. GREY .. "No place known for it yet.|r" end
                            if RG.DropTip then t = t .. RG.DropTip(q.id, name) end
                            t = t .. "\n\n" .. GOLD .. "Click:|r the arrow to the nearest place for it\n"
                          else t = t .. "\n\n" end
                          return t .. GOLD .. "Shift-click:|r open in your quest log"
                        end,
                        onClick = function()
                          if done or (IsShiftKeyDown and IsShiftKeyDown()) then RG.OpenQuest(q.title, q.id) return end
                          local wp = RG.QuestObjectiveSpot and RG.QuestObjectiveSpot(q.title, name)
                          if wp then
                            if RG.ArrowTarget and RG.ArrowTarget(wp) and RG.ArrowTo then RG.ArrowTo(wp) else RG.Follow(wp) end
                          else RG.OpenQuest(q.title, q.id) end
                        end })
                  end
                end
            end
            -- ready-to-hand-in quests never count towards the limit and three or more fold into one line (the turn-in run
            -- takes you round them), so they can't push the quests you're still doing out of the list
            local readyL, active = {}, {}
            for _, q in ipairs(g.list) do if q.complete then readyL[#readyL + 1] = q else active[#active + 1] = q end end
            if #readyL >= 3 then
              local names = {}
              for _, q in ipairs(readyL) do names[#names + 1] = q.title end
              n = n + 1
              y = item(n, y, GREEN .. #readyL .. " ready to turn in|r" .. GREY .. ": " .. table.concat(names, ", ") .. "|r",
                { single = true, indent = 12, tip = GREEN .. "Ready to turn in:|r\n" .. table.concat(names, "\n") .. ((RG.TurnInPlanText and ("\n\n" .. GOLD .. "Plan:|r " .. RG.TurnInPlanText())) or "") .. "\n\n" .. GOLD .. "Click:|r the turn-in run: this zone first, then the others by how quickly you get there",
                  onClick = function() if RG.TurnInRun then RG.TurnInRun() end end })
            else
              for _, q in ipairs(readyL) do questLine(q) end
            end
            for k, q in ipairs(active) do
              if g.here then
                -- the zone you're in: every quest you're still doing is listed, whatever the limit
                if k > 15 then hidden = hidden + 1 else shownQ = shownQ + 1; questLine(q) end
              elseif shownQ >= MAXQ then hidden = hidden + 1
              else shownQ = shownQ + 1; questLine(q) end
            end
          end
        end
      end
      if hiddenN > 0 then
        n = n + 1; y = item(n, y, GREY .. hiddenN .. " hidden|r", { single = true, indent = 12, tip = "You hid " .. hiddenN .. " quest" .. (hiddenN == 1 and "" or "s") .. " from the tracker.\n\n" .. GOLD .. "Click:|r show them again",
          onClick = function() RG.db.trackerHidden = nil; RG.RefreshTracker() end })
      end
      if hidden > 0 then
        n = n + 1; y = item(n, y, GREY .. "+" .. hidden .. " more in your quest log|r", { single = true, indent = 12, onClick = function() if ToggleQuestLog then ToggleQuestLog() end end })
      end
    end
    y = gap(y)
  end
  -- new quests to pick up nearby (not the ones the route already lists)
  do
    local r0 = currentEntry()
    if r0 and #new > 0 then
      local steps0 = RG.STEPS[r0.zone .. "|" .. r0.from] or {}
      for i = 1, #steps0 do
        if not RG.StepIsDone(r0, i) then
          local ql = RG.StepQuestLines(r0, i, quests)
          if ql then
            local skip = {}
            for _, l in ipairs(ql) do skip[l.id] = true end
            for k = #new, 1, -1 do if new[k].id and skip[new[k].id] then table.remove(new, k) end end
          end
          break
        end
      end
    end
    for k = #new, 3, -1 do new[k] = nil end
  end
  if view == "log" and #new > 0 then
    local isFolded
    n = n + 1; y, isFolded = section(n, y, "New quests nearby", "new")
    if not isFolded then
      for _, q in ipairs(new) do
        n = n + 1
        y = item(n, y, (isTarget(q.wp) and ARROW or "") .. RG.LevelTag(q.lvl) .. upFront(q.id) .. "|cffffffff" .. q.name .. "|r", { single = true, right = GREY .. RG.FormatYards(q.dist) .. "|r", wp = q.wp,
          tip = RG.LevelTag(q.lvl) .. "|cffffffff" .. q.name .. "|r\n" .. GREY .. "From " .. (q.giver or "a quest giver") .. "|r" .. upTip(q.id) .. "\n\n" .. GOLD .. "Click:|r show " .. (q.giver or "the quest giver") .. " on the map\n" .. GOLD .. "Click:|r arrow on / off",
          onClick = function() RG.PinWaypoint(q.wp) end, onRightClick = function() RG.Follow(q.wp) end,
          menu = function()
            return { { "Arrow to " .. (q.giver or "the quest giver"), function() RG.Follow(q.wp) end },
                     { "Don't suggest this quest", function() if RG.IgnoreQuest then RG.IgnoreQuest(q.id) end; RG.RefreshTracker() end } }, RG.LevelTag(q.lvl) .. q.name
          end })
      end
    end
    y = gap(y)
  end
  -- 3b. hand-written class chain (paladin): the next step for your level
  local shownClassSteps = view == "prof" or view == "dungeon" or view == "raid" or view == "gear" or view == "misc"
  for _, pr in ipairs((view ~= "prof" and view ~= "dungeon" and view ~= "raid" and view ~= "gear" and view ~= "misc") and RG.ROUTE or {}) do
    if pr.kind == "pala" and lvl >= pr.from and lvl <= pr.to then
      local pkey = pr.zone .. "|" .. pr.from
      local psteps = RG.STEPS[pkey] or {}
      local left, first, firstI = 0, nil, nil
      for i, text in ipairs(psteps) do
        if not RG.StepIsDone(pr, i) then left = left + 1; if not first then first, firstI = text, i end end
      end
      if first then
        local isFolded
        shownClassSteps = true
        n = n + 1; y, isFolded = section(n, y, "Class quests: " .. pr.hub, "pala", GREY .. left .. " to do|r")
        if not isFolded then
          local sk = pkey .. "#" .. firstI
          local wp = RG.StepWaypoint and RG.StepWaypoint(pr, firstI)
          n = n + 1
          y = item(n, y, (isTarget(wp) and ARROW or (wp and RG.PIN or "")) .. first, { box = false, wp = wp,
            tip = GOLD .. "Shift-click:|r tick this off" .. (wp and ("\n" .. GOLD .. "Click:|r arrow on / off\n" .. GOLD .. "Right-click:|r show " .. wp[4] .. " on the map") or "") .. "\nJourney > Quests has the whole chain.",
            onClick = function() if IsShiftKeyDown and IsShiftKeyDown() then RG.TickStep(sk, first) end end, onRightClick = wp and function() RG.Follow(wp) end or nil })
        end
        y = gap(y)
      end
      break
    end
  end
  -- 3c. class quests from the quest database (every class): shown when no
  -- hand-written class chain is active right now
  if not shownClassSteps and RG.ClassQuests then
    local cq = RG.ClassQuests(3)
    if #cq > 0 then
      local isFolded
      n = n + 1; y, isFolded = section(n, y, "Class quests", "pala", cq[1].now and (GREEN .. "pick up now|r") or (GREY .. "at " .. cq[1].req .. "|r"))
      if not isFolded then
        for _, q in ipairs(cq) do
          local wp = q.wp
          n = n + 1
          y = item(n, y, (isTarget(wp) and ARROW or "") .. RG.LevelTag(q.lvl) .. (q.now and "|cffcc9947" or GREY) .. q.name .. "|r", { single = true, wp = wp,
            right = q.now and (GREY .. "from " .. (q.giver or "?") .. "|r") or (GREY .. "at level " .. q.req .. "|r"),
            tip = "|cffffffff" .. q.name .. "|r\n" .. GREY .. "From " .. (q.giver or "?") .. (q.now and "" or (" at level " .. q.req)) .. "|r\n\n" .. GOLD .. "Click:|r show the quest giver on the map\n" .. GOLD .. "Click:|r arrow on / off",
            onClick = function() RG.PinWaypoint(wp) end })
        end
      end
      y = gap(y)
    end
  end
  -- 4. next dungeon: quests still to collect
  local dr, dq = nil, nil   -- dungeons: on the Route page in the main window
  if dr then
    local missing = {}
    for _, q in ipairs(dq.quests) do
      local st = RG.QuestState and RG.QuestState((q[1]:gsub("%s*%(.-%)$", "")))
      if not st and (not q.id or RG.QuestPrereqsMet(q.id)) then missing[#missing + 1] = q end
    end
    local isFolded
    n = n + 1; y, isFolded = section(n, y, dr.zone, "dungeon", lvl >= dq.go and (GREEN .. "go now|r") or (GREY .. "go at " .. dq.go .. "|r"))
    if not isFolded then
      if lvl >= dq.go and RG.TravelSummary then
        local tip = RG.TravelSummary(dr.zone)
        if tip then n = n + 1; y = item(n, y, GOLD .. "Getting there:|r " .. tip, { wp = destWp(dr), tip = "Click: arrow to " .. dr.zone }) end
      end
      if #missing == 0 then n = n + 1; y = item(n, y, GREEN .. "All its quests are in your log.|r", { single = true })
      else
        for i = 1, math.min(3, #missing) do
          local q = missing[i]
          local gw = q.wp or (RG.WAYPOINTS and RG.WAYPOINTS.givers[q[2]])
          n = n + 1
          y = item(n, y, (isTarget(gw) and ARROW or "") .. RG.LevelTag(RG.QuestLevel(q[1])) .. "|cffcc9947" .. q[1] .. "|r", { single = true, right = GREY .. "pick up|r", wp = gw,
            tip = "|cffffffff" .. q[1] .. "|r\n" .. GREY .. q[2] .. ", " .. q[3] .. "|r" .. (gw and ("\n\n" .. GOLD .. "Click:|r show " .. q[2] .. " on the map\n" .. GOLD .. "Click:|r arrow on / off") or ""),
            onClick = gw and function() RG.PinWaypoint(gw) end or nil, onRightClick = gw and function() RG.Follow(gw) end or nil })
        end
        if #missing > 3 then n = n + 1; y = item(n, y, GREY .. "+" .. (#missing - 3) .. " more on Journey > Quests|r", { single = true, onClick = function() if RG.ShowTab then RG.ShowTab("route") end end }) end
      end
      -- what it drops for you
      local drops = RG.DungeonDrops and RG.DungeonDrops(dr.zone, 2) or {}
      if #drops > 0 then
        local parts = {}
        for _, dd in ipairs(drops) do parts[#parts + 1] = (RG.ItemName(dd.g.id) or "item") .. " " .. GREEN .. string.format("+%.0f", dd.d) .. "|r" end
        n = n + 1; y = item(n, y, GOLD .. "Drops for you:|r " .. table.concat(parts, GREY .. ", |r"), { tip = GREY .. "Upgrades from your gear guide that drop here.|r", onClick = function() if RG.ShowTab then RG.ShowTab("gear") end end })
      end
    end
    y = gap(y)
  end
  -- 5. next upgrade (one line)
  local up = nil   -- upgrades: the Gear guide (and the Gear badge) in the main window
  if up then
    local name = RG.ItemName(up.g.id) or "item"
    local isFolded
    n = n + 1; y, isFolded = section(n, y, "Next upgrade", "upgrade")
    if not isFolded then
      n = n + 1; y = item(n, y, "|cffffffff" .. name .. "|r", { single = true, right = GREEN .. string.format("+%.0f", up.d) .. "|r",
        tip = "|cffffffff" .. name .. "|r  " .. GREEN .. string.format("+%.0f %s", up.d, RG.SCORE_NAME) .. "|r\n" .. GREY .. up.g.src .. ", " .. up.g.zone .. "|r\n\n" .. GOLD .. "Click:|r where it drops or which quest gives it\n" .. GOLD .. "Right-click:|r open the Gear guide",
        wp = RG.WaypointForText and RG.WaypointForText(up.g.src or ""),
        onClick = function() if RG.ShowItemSource then RG.ShowItemSource(up.g, { note = GREEN .. string.format("+%.0f", up.d) .. "|r" .. GREY .. " over what you wear|r" }) end end,
        onRightClick = function() if RG.ShowTab then RG.ShowTab("guide") end end })
    end
    y = gap(y)
  end
  -- 5a. preobtain dungeon quests (DungeonPrep.lua): every quest once, one per line, in the order you can do them (the
  -- ones you can work on now in the planner's order, so the first is the current step; then the ones they open, and so
  -- on). Click a quest to go and do it (one that waits: the quest it waits on).
  if view == "dungeon" and RG.PrepPlan then
    local pl = RG.PrepPlan()
    local work = RG.PrepWork()
    local gp = RG.GuidePlan and RG.GuidePlan()
    local stops = gp and gp.stops or {}
    local okO, curObj = pcall(RG.Objective or function() end)
    curObj = okO and curObj or nil
    local rows, skipped = RG.PrepList(pl, stops, work)
    local nowN, handN = 0, 0
    for _, r in ipairs(rows) do
      if r.g == "now" then nowN = nowN + 1 end
      if r.g == "now" and r.s.state == "ready" then handN = handN + 1 end
    end
    -- in a dungeon: the quests kept for the run show their objectives, and the header how many are done
    local inRun = false
    if IsInInstance then local inst, kind = IsInInstance(); inRun = inst and (kind == "party" or kind == "raid") or false end
    if RG.db.prepBack then
      n = n + 1
      y = item(n, y, GOLD .. "<  Back to the ordered guide|r", { single = true, indent = 2,
        tip = "You came here from the guide's recommended dungeons.\n\n" .. GOLD .. "Click:|r go back to the ordered guide",
        onClick = function() RG.SetTrackerView("guide") end })
      y = gap(y)
    end
    local isFolded
    n = n + 1; y, isFolded = section(n, y, "Quests · " .. tostring(pl.name or "no dungeon"), "prepquests",
      pl.total > 0 and (GREY .. ((inRun and pl.obtained > 0 and (pl.handin .. "/" .. pl.obtained .. " done"))
        or (nowN > 0 and nowN == handN and (handN .. " to hand in")) or (nowN > 0 and (nowN .. " to do now"))
        or (pl.obtained .. "/" .. pl.can .. " in your log")) .. "|r") or nil)
    if not isFolded then
      if pl.total == 0 then
        n = n + 1; y = item(n, y, GREY .. "Nothing to collect for " .. tostring(pl.name or "this dungeon") .. ". Pick another dungeon above.|r", { onClick = function() if RG.ShowTab then RG.ShowTab("dungeons") end end })
      elseif nowN == 0 and not inRun then
        n = n + 1
        y = item(n, y, pl.ready and (GREEN .. RG.PrepSummary(pl) .. "|r")
          or (GREY .. "Nothing to go and do right now. " .. RG.PrepWaitText(pl):gsub("^Nothing to go and do right now%.$", "") .. "|r"), { indent = 2 })
      end
      -- the keys it asks for that you don't have (Keys.lua): a line each. One with quests has them in the list below
      for _, ke in ipairs(pl.keys or {}) do
        local k, ks, kt = ke.key, ke.state, ke.quest
        local enter = k.need == "enter"
        local off = kt and kt.state == "skipped"
        local tip = { "|cffffffff" .. k.name .. "|r", GREY .. "Opens " .. k.opens .. ". " .. (enter and "One in the group needs it to get in." or "A shortcut: the run works without it.") .. "|r" }
        if off then tip[#tip + 1] = GREY .. "You skipped its quests.|r"
        elseif k.drop then tip[#tip + 1] = "|cffffffff" .. k.drop.text .. "|r"
        else
          tip[#tip + 1] = "|cffffffff" .. ks.words .. "|r" .. ((ks.next and ks.next.name) and (GREY .. "  ·  next: " .. ks.next.name .. "|r") or "")
          if kt then tip[#tip + 1] = GREY .. "Its quests are in the list below.|r" end
        end
        tip[#tip + 1] = ""
        tip[#tip + 1] = off and (GOLD .. "Click:|r bring its quests back") or (GOLD .. "Click:|r its quests (Journey > Dungeons)")
        local kid = k.id
        n = n + 1
        y = item(n, y, (enter and GOLD or GREY) .. "Key:|r |cffffffff" .. k.name .. "|r", { single = true, indent = 2,
          right = off and (GREY .. "skipped|r") or ((enter and GOLD or GREY) .. tostring(ks.short or "") .. "|r"), tip = table.concat(tip, "\n"),
          onClick = function() if off then RG.PrepSkipMenu(kt) elseif RG.ShowKey then RG.ShowKey(kid) end end })
      end
      local byId = {}
      for _, r in ipairs(rows) do byId[r.s.id] = r end
      -- one line a chain: the quests you can do now, the ones picked up in the run, and the dungeon's own quests; a
      -- chain's quests in between (Blackrock Depths' A Taste of Flame is 11) are in its tooltip and on the dungeon page
      local targets, shown = {}, {}
      local allTargets = RG.PrepTargets and RG.PrepTargets(pl) or pl.quests
      for _, t in ipairs(allTargets) do targets[t.id] = t end
      for _, r in ipairs(rows) do
        -- (of a key's waiting quests: the last, and one picked up inside a dungeon)
        local between = r.g == "wait" or r.g == "after" or r.g == "level" or (r.g == "key" and r.s.state ~= "inside")
        if targets[r.s.id] or not between then shown[#shown + 1] = r end
      end
      -- in groups, each under a line that says what they are and how many (click it to fold them away; they're all
      -- open again at every login and /reload): what a quest waits for is said once, not on every line
      local inGroup, lastG = {}, nil
      for _, r in ipairs(shown) do inGroup[r.g] = (inGroup[r.g] or 0) + 1 end
      for _, r in ipairs(shown) do
        local g = r.g
        if g ~= lastG then
          if lastG then y = y + 3 end
          lastG = g
          n = n + 1
          y = item(n, y, (prepFold[g] and "+ " or "") .. "|cffc9a54a" .. (PREP_GROUP[g] or g) .. "|r",
            { single = true, indent = 2, right = "|cff9a8a6a" .. inGroup[g] .. "|r",
              tip = prepFold[g] and "Click to show these quests." or "Click to fold these quests away.",
              onClick = function() prepFold[g] = not prepFold[g] or nil; RG.RefreshTracker() end })
        end
        if not prepFold[g] then
          local st = r.s
          local tt = targets[st.id]
          local chainN = tt and #tt.chain or 0
          -- (the one the card shows, not every quest at its stop: a click on another there moves the band to it)
          local isCur = curObj ~= nil and curObj.id == st.id and r.g == "now"
          local goal = RG.PrepRowGoal(r, rows)
          local wp = goal and goal.stop and goal.stop.stop.wp
          local col = (st.state == "ready" and "|cff1eff00") or (r.g == "now" and "|cffffffff") or (r.g == "have" and "|cffc9b88f") or "|cff9a9a9a"
          local zone = r.stop and r.stop.stop.wp and RG.MapZone and RG.MapZone(r.stop.stop.wp[1])
          -- the tooltip: what's next for it, or why it waits
          local lines = { "|cffffffff" .. st.name .. "|r" .. (st.level and (GREY .. "  (level " .. st.level .. ")|r") or "") }
          if r.stop then lines[#lines + 1] = RG.PrepStepText(r.stop.item) .. (zone and (GREY .. ", " .. zone .. "|r") or "") end
          if st.key then
            lines[#lines + 1] = GOLD .. "For the " .. (st.key.name:gsub("^The ", "")) .. "|r" .. GREY .. ": it opens " .. st.key.opens .. ".|r"
            local advice = RG.PrepKeyAdvice and RG.PrepKeyAdvice(st.key, st.id)
            if advice then lines[#lines + 1] = "|cffffffff" .. advice .. "|r" end
          end
          if r.g == "other" then
            lines[#lines + 1] = GOLD .. "Done inside " .. st.other .. "|r" .. GREY .. ": run it first, then come back to " .. tostring(pl.name) .. "'s quests.|r"
            if st.why then lines[#lines + 1] = GREY .. (st.why:gsub("^%l", string.upper)) .. ".|r" end
          elseif st.held then lines[#lines + 1] = "|cffffffff" .. (st.held.name or "The item that starts it") .. "|r" .. GREY .. " is in your bags: click it to start the quest.|r"
          elseif r.g == "handin" then lines[#lines + 1] = GREY .. "Done: hand it in once you're out of the dungeon.|r"
          elseif r.g == "have" then lines[#lines + 1] = GREY .. "In your log: one of " .. tostring(pl.name) .. "'s quests, kept for the run.|r"
          elseif r.g == "key" and st.state == "after" then lines[#lines + 1] = GREY .. "Comes after the quest before it, which is done inside a dungeon.|r"
          elseif r.g == "after" then lines[#lines + 1] = GREY .. "Comes after a quest you can only do inside " .. tostring(pl.name) .. ".|r"
          elseif r.g == "inside" and not st.trip then lines[#lines + 1] = GREY .. (st.why and (st.why:gsub("^%l", string.upper)) or "Starts inside the dungeon") .. ": pick it up during the run.|r"
          elseif st.why then lines[#lines + 1] = GREY .. (st.why:gsub("^%l", string.upper)) .. ".|r" end
          if RG.PrepQuestDetail then for _, l in ipairs(RG.PrepQuestDetail(st, pl.name)) do lines[#lines + 1] = l end end
          if chainN > 1 then
            -- (its chain, in order: the lines in between aren't in the list)
            lines[#lines + 1] = GOLD .. "Its chain:|r"
            for i, cs in ipairs(tt.chain) do
              if i > 14 then lines[#lines + 1] = GREY .. "  ...|r" break end
              lines[#lines + 1] = (cs.id == st.id and "|cffffffff" or GREY) .. "  " .. ((tt.done or 0) + i) .. ". " .. cs.name .. "|r  " .. RG.PrepStateText(cs)
            end
          elseif #r.before > 0 then
            local names = {}
            for _, p in ipairs(r.before) do names[#names + 1] = byId[p] and byId[p].s.name or "?" end
            lines[#lines + 1] = GREY .. "First: " .. table.concat(names, ", ") .. "|r"
          end
          -- (the first of a chain that's for one of the dungeon's quests: say which)
          if not tt and (r.g == "now" or r.g == "out" or r.g == "handin" or r.g == "other") then
            local opens = {}
            for _, t in ipairs(allTargets) do
              for i, cs in ipairs(t.chain) do
                if cs.id == st.id and t.id ~= st.id then opens[#opens + 1] = t.name .. " (step " .. ((t.done or 0) + i) .. " of " .. ((t.done or 0) + #t.chain) .. ")" break end
              end
            end
            if #opens > 0 then lines[#lines + 1] = GREY .. "Leads to " .. table.concat(opens, ", ") .. ".|r" end
          end
          if st.other and r.g ~= "other" then
            lines[#lines + 1] = GREY .. "Done inside " .. st.other .. ": pick it up and keep it for that run.|r"
          elseif not st.held and (work.keep[st.id] or st.target) and st.state ~= "ready" and r.g ~= "have" and r.g ~= "after" and r.g ~= "inside" and r.g ~= "key" and r.g ~= "other" then
            lines[#lines + 1] = GREY .. "One of " .. tostring(pl.name) .. "'s quests: pick it up and keep it for the run.|r"
          end
          lines[#lines + 1] = ""
          -- (done inside another dungeon: a click prepares for that one, where it's one of the quests kept for the run)
          local toOther = r.g == "other" and RG.DUNGEON_QUESTS and RG.DUNGEON_QUESTS[st.other] and st.other or nil
          if toOther then lines[#lines + 1] = GOLD .. "Click:|r switch to " .. toOther .. "'s quests"
          elseif goal and goal ~= r then lines[#lines + 1] = GOLD .. "Click:|r go and do " .. goal.s.name .. " first"
          elseif goal then lines[#lines + 1] = GOLD .. "Click:|r make it the current step"
          elseif r.g == "have" or st.state == "have" or st.state == "ready" then lines[#lines + 1] = GOLD .. "Click:|r open it in your quest log"
          elseif r.t and r.t.keyOnly then lines[#lines + 1] = GOLD .. "Click:|r the key's quests (Journey > Dungeons)"
          else lines[#lines + 1] = GOLD .. "Click:|r read it on " .. tostring(pl.name) .. "'s page" end
          lines[#lines + 1] = GOLD .. "Right-click:|r skip it and the rest of its chain (or bring it back)"
          n = n + 1
          y = item(n, y, ((wp and r.g == "now" and isTarget(isCur and curObj.wp or wp)) and ARROW or "") .. RG.LevelTag(st.level) .. col .. st.name .. "|r",
            { single = true, indent = 8, band = isCur, tip = table.concat(lines, "\n"), rpad = st.held and 32 or nil,
              right = (r.g == "other" and (GREY .. st.other .. "|r"))
                or (tt and (r.g == "wait" or (r.g == "key" and st.state ~= "inside")) and chainN > 1) and (GREY .. (chainN - 1) .. " before it|r")
                or ((r.g == "now" or r.g == "handin" or r.g == "out" or r.g == "wait" or r.g == "level" or (r.g == "key" and st.state ~= "inside")) and RG.PrepRowAction(r)) or nil,
              onClick = function()
                if toOther then RG.SetPrepDungeon(toOther)
                elseif wp then
                  -- (which quest, too: Trouble at the Docks shares its stop with Serpentbloom, and the card stayed on that)
                  if RG.Follow then RG.Follow(wp, { id = goal.s.id, act = goal.stop.item.act }) end
                  if RG.SyncObjective and RG.Objective then RG.SyncObjective(RG.Objective(true)) end
                  RG.RefreshTracker()
                elseif (st.state == "have" or st.state == "ready") and RG.OpenQuest then RG.OpenQuest(st.name, st.id)
                elseif r.t and r.t.keyOnly then if RG.ShowKey then RG.ShowKey(r.t.key.id) end   -- (a key's own quest: its page)
                elseif RG.ShowDungeon then RG.ShowDungeon(pl.name, "quests", { quest = r.t and r.t.id or st.id }) end   -- (the rest: read it on the dungeon's page)
              end,
              onRightClick = function() RG.PrepSkipMenu(r.t, st) end })
          -- (looted, not started)
          if st.held then startLine(st.held, st.name, table.concat(lines, "\n")) end
          -- (one kept for the run: its objectives under it while you're in a dungeon, or once it's under way)
          if r.g == "have" and RG.QuestObjectiveWords then
            local objs = RG.QuestObjectiveWords(st.id)
            local open = inRun
            for _, o in ipairs(objs) do if o.done or (o.prog and not tostring(o.prog):find("^0%s*/")) then open = true end end
            for _, o in ipairs(open and objs or {}) do
              n = n + 1
              y = item(n, y, (o.done and GREY or "|cffe6e6e6") .. o.text .. "|r", { single = true, indent = 24, tickAt = o.done and 10 or nil,
                right = o.prog and ((o.done and GREEN or "|cffffffff") .. o.prog .. "|r") or nil,
                tip = "|cffffffff" .. st.name .. "|r\n" .. (o.done and GREEN or "|cffffffff") .. o.text .. (o.prog and ("  " .. o.prog) or "") .. "|r\n\n" .. GOLD .. "Click:|r open it in your quest log",
                onClick = function() if RG.OpenQuest then RG.OpenQuest(st.name, st.id) end end })
            end
          end
        end
      end
      -- what to carry in (RG.DUNGEON_NOTES): a line a quest, the items in its tooltip
      for _, sh in ipairs(RG.PrepShopping and RG.PrepShopping(pl) or {}) do
        local all = sh.got == #sh.items
        local tip = { "|cffffffff" .. sh.quest.name .. "|r", GREY .. "Bring these in and it's done in the same run.|r" }
        for _, b in ipairs(sh.items) do
          tip[#tip + 1] = (b.done and GREEN or "|cffffffff") .. b.count .. " " .. b.name .. "  " .. b.have .. "/" .. b.count .. "|r" .. GREY .. "  (" .. b.where .. ")|r"
        end
        tip[#tip + 1] = ""; tip[#tip + 1] = GOLD .. "Click:|r open it on " .. tostring(pl.name) .. "'s page"
        local qid = sh.quest.id
        n = n + 1; y = item(n, y, (all and GREEN or "|cffffffff") .. "Bring for " .. sh.quest.name .. "|r", { single = true, indent = 2,
          right = (all and GREEN or GREY) .. sh.got .. "/" .. #sh.items .. "|r", tip = table.concat(tip, "\n"),
          onClick = function() if RG.ShowDungeon then RG.ShowDungeon(pl.name, "quests", { quest = qid }) end end })
      end
      if skipped > 0 then
        n = n + 1; y = item(n, y, GREY .. skipped .. " skipped  ·  bring back|r", { single = true, indent = 2,
          tip = "Quests you skipped, with their chains. Journey > Dungeons brings them back.\n\n" .. GOLD .. "Click:|r open it",
          onClick = function() if RG.ShowDungeon then RG.ShowDungeon(RG.PrepDungeon(), "quests") end end })
      end
    end
    y = gap(y)
  end
  -- 5a2. raid prep (Attunement.lua): Onyxia's Lair's attunement chain, a trip at a time. Finished trips fold into one
  -- line; the next quest has the band. Click a quest: the arrow to where it starts; once it's in your log, to its next
  -- objective (a dungeon's entrance for one inside it), then to whoever takes it. A quest in your log says how far along
  -- it is on the right ("0/1"), or "ready" to hand in.
  -- (a raid picked in the Raids menu instead, or Onyxia's Lair once you're attuned: its entrance and its bosses,
  -- RaidEntrances.lua)
  local raidGo = view == "raid" and RG.RaidGoLines and RG.RaidGoLines()
  if raidGo then
    local go = RG.RaidGo()
    local isFolded
    n = n + 1; y, isFolded = section(n, y, go.raid, "raidgo", nil)
    if not isFolded then
      for _, l in ipairs(raidGo) do
        n = n + 1; y = item(n, y, l.text, { single = true, right = l.right, tip = l.tip, onClick = l.onClick, onRightClick = l.onRightClick })
      end
    end
    y = gap(y)
  end
  if view == "raid" and not raidGo and RG.AttunementPlan then
    local pl = RG.AttunementPlan()
    local isFolded
    n = n + 1; y, isFolded = section(n, y, "Onyxia's Lair · " .. pl.name .. " attunement", "raidprep",
      GREY .. pl.doneN .. "/" .. pl.total .. "|r")
    if not isFolded then
      local function left(st)
        local k = 0
        for _, q in ipairs(st.steps) do if q.state ~= "done" then k = k + 1 end end
        return k
      end
      local doneStages = 0
      for _, st in ipairs(pl.stages) do if left(st) == 0 then doneStages = doneStages + 1 end end
      if doneStages > 0 then
        n = n + 1; y = item(n, y, GREY .. doneStages .. (doneStages == 1 and " trip" or " trips") .. " done|r", { single = true,
          tip = "Trips you've finished. Journey > Raid Prep shows the whole chain.\n\n" .. GOLD .. "Click:|r open it",
          onClick = function() if RG.ShowTab then RG.ShowTab("raidprep") end end })
      end
      for _, st in ipairs(pl.stages) do
        if left(st) > 0 then
          local tips = {}
          for _, t in ipairs(st.tips or {}) do tips[#tips + 1] = GREY .. t .. "|r" end
          n = n + 1; y = item(n, y, GOLD .. st.title .. "|r", { single = true,
            tip = GOLD .. st.title .. "|r\n" .. GREY .. tostring(st.where) .. "|r" .. (#tips > 0 and ("\n\n" .. table.concat(tips, "\n")) or "") })
          for _, q in ipairs(st.steps) do
            local col = (q.state == "done" and GREY) or (q.state == "have" and GREEN) or "|cffffffff"
            local where = q.wp and RG.MapZone and RG.MapZone(q.wp[1])
            local now = q.state == "have" and q.now or nil
            local ready = now and now.verb == "Hand in"
            local lines = { "|cffffffff" .. q.name .. "|r" .. (q.level and (GREY .. "  (level " .. q.level .. ")|r") or ""), q.text }
            if ready then
              lines[#lines + 1] = GREEN .. "Ready to hand in" .. (now.where and (" to " .. tostring(now.where)) or "") .. ".|r"
            elseif q.state == "have" then
              lines[#lines + 1] = GREEN .. "In your quest log.|r"
              for _, l in ipairs(now and now.lines or {}) do
                lines[#lines + 1] = (l.done and GREEN or "|cffffffff") .. tostring(l.text) .. (l.prog and ("  " .. l.prog) or "") .. "|r"
              end
            end
            if q.state == "done" then lines[#lines + 1] = GREY .. "Done.|r" end
            if q.pickable and not q.isNext then
              lines[#lines + 1] = ""; lines[#lines + 1] = GOLD .. "Click:|r do this one now (these can be done in any order)"
            elseif q.wp then lines[#lines + 1] = ""; lines[#lines + 1] = GOLD .. "Click:|r arrow to " .. tostring(q.wp[4] or "it") .. (where and (", " .. where) or "") end
            -- (one objective: how far along it is; several: their lines are in the tooltip)
            local prog = now and not ready and #(now.lines or {}) == 1 and now.prog or nil
            n = n + 1
            y = item(n, y, ((q.wp and isTarget(q.wp) and q.state ~= "done") and ARROW or "") .. RG.LevelTag(q.level) .. col .. q.name .. "|r",
              { single = true, indent = 2, band = q.isNext, tip = table.concat(lines, "\n"),
                right = (ready and (GREEN .. "ready|r")) or (prog and ("|cffffffff" .. prog .. "|r")) or (q.state == "have" and (GREEN .. "in log|r"))
                  or (q.state == "done" and (GREY .. "done|r")) or nil,
                onClick = function()
                  -- (one of several to do in any order: it becomes the current step, card and all)
                  if q.pickable and RG.PickAttunementStep then RG.PickAttunementStep(q.id) end
                  if q.wp and RG.Follow then RG.Follow(q.wp) end
                  if q.pickable and RG.SyncObjective and RG.Objective then RG.SyncObjective(RG.Objective(true)) end
                  RG.RefreshTracker()
                end })
          end
        end
      end
    end
    y = gap(y)
  end
  -- 5a3. gear (the menu at the top: Gear Guide, GearTrack.lua): your upgrades as errands in the order of the trip (the
  -- first is the card under the header), the ones a few levels away, and your slots at a glance
  if view == "gear" and RG.GearTrackerView then
    local okG, gn, gy = pcall(RG.GearTrackerView, n, y, { item = item, section = section, gap = gap, isTarget = isTarget, arrow = ARROW })
    if okG and gn then n, y = gn, gy elseif not okG and RG.RecordError then RG.RecordError("GearTrackerView: " .. tostring(gn)) end
  end
  -- 5a4. misc (the menu at the top: Misc, Library.lua): the library books by trip, or a quest line of Journey > Misc
  if view == "misc" and RG.MiscTrackerView then
    local okM, mn, my = pcall(RG.MiscTrackerView, n, y, { item = item, section = section, gap = gap, fontSize = fontSize, tfont = tfont })
    if okM and mn then n, y = mn, my elseif not okM and RG.RecordError then RG.RecordError("MiscTrackerView: " .. tostring(mn)) end
  end
  -- 5b. professions (the menu at the top: Professions): the profession picked in the drop-down under the header (one at
  -- a time, RG.ProfPicked), its errands in order (the same list its Professions page numbers), then a skill bar for each
  -- profession. The first errand is the card under the header.
  if view == "prof" then
    local ahOpen = (AuctionHouseFrame and AuctionHouseFrame:IsShown()) or (AuctionFrame and AuctionFrame:IsShown())
    local known = RG.Professions()
    local picked = RG.ProfPicked and RG.ProfPicked()
    local function page(name) if RG.ShowProf then RG.ShowProf(name) end end
    -- old prices: one line, a click points the arrow at the Auction House (for the picked one, when it's a craft)
    local pk = picked and known[picked]
    if pk and (pk.rank or 0) < 300 and RG.CRAFTING_PROFS and RG.CRAFTING_PROFS[picked] and RG.PricesStale and RG.PricesStale() then
      local wp = RG.NearestAH and RG.NearestAH()
      n = n + 1
      y = item(n, y, "|cffe0a84e" .. RG.PricesAgeText() .. "|r" .. GREY .. "  ·  check them at the AH|r", { single = true, wp = wp,
        tip = "The cheapest recipes are picked with your Auction House prices: a visit checks them again." .. (wp and ("\n\n" .. GOLD .. "Click:|r arrow to " .. wp[4]) or "") })
    end
    if not picked then
      n = n + 1; y = item(n, y, GREY .. "No profession to level right now. Learn one at a trainer, or open the Professions page for plans.|r", { onClick = function() if RG.ShowTab then RG.ShowTab("prof") end end })
    else
      -- (checking prices is the line above: not a step of its own)
      -- (and what a craft step needs is listed under the step, a row a part: not the errands that fetch them)
      local rows = {}
      for _, e in ipairs(RG.ProfErrands(picked)) do if not (e.kind == "ah" and e.verb == "Scan") and not e.part then rows[#rows + 1] = e end end
      n = n + 1; y = section(n, y, "To do", nil, GREY .. #rows .. "|r")
      if #rows == 0 then
        local done = pk and (pk.rank or 0) >= 300
        n = n + 1
        y = item(n, y, GREY .. (done and (picked .. " is finished: 300 / 300. Pick another above.") or "Nothing to do for it right now.") .. "|r", { tip = GOLD .. "Click:|r its page", onClick = function() page(picked) end })
      end
      for i = 1, math.min(8, #rows) do
        local e = rows[i]
        local first, second = RG.ErrandText(e)
        local searches = e.kind == "ah" and ahOpen
        -- a craft step: how many of its parts are in your bags (green at all of them: you can start), and what the
        -- rest costs to buy
        -- (a name too long to share its line with the count: the count goes on the line under it)
        local right, altText
        local head = (isTarget(e.wp) and ARROW or "") .. first
        if e.parts and #e.parts > 0 then
          local got = 0
          for _, p in ipairs(e.parts) do if p.state == "have" then got = got + 1 end end
          right = (got == #e.parts and GREEN or GREY) .. got .. " / " .. #e.parts .. "|r"
          if got == #e.parts then second = second .. GREY .. "  ·  |r" .. GREEN .. "ready to make|r"
          elseif (e.toBuy or 0) > 0 then second = second .. GREY .. "  ·  |r" .. RG.MoneyShort(e.toBuy) end
          altText = head .. "\n" .. GREY .. second .. "|r" .. (got < #e.parts and (GREY .. "  ·  |r" .. right) or "")
        end
        n = n + 1
        y = item(n, y, head .. (second ~= "" and ("\n" .. GREY .. second .. "|r") or ""),
          { indent = 22, step = { n = i, state = i == 1 and "cur" or "todo" }, band = i == 1, wp = (not searches) and e.wp or nil, right = right, alt = altText,
            tip = first .. (second ~= "" and ("\n" .. second) or "") .. (e.tip and ("\n" .. GREY .. e.tip .. "|r") or "") .. "\n\n" ..
              (searches and (GOLD .. "Click:|r search the Auction House for it\n") or (e.wp and (GOLD .. "Click:|r arrow on / off\n") or "")) ..
              GOLD .. "Right-click:|r the " .. picked .. " page",
            onClick = (searches or not e.wp) and function() if searches then RG.ErrandGo(e) else page(picked) end end or nil,
            onRightClick = function() page(picked) end })
        -- its parts: the recipe and each material, with what you have of what it takes on the right, and under each
        -- what to do about it (RG.PartRows: buy so many and where, with the price; for a reagent you could make
        -- yourself both ways, a click picks one). One in your bags is a green line; one in the bank waits in amber.
        local cur = e.todo and e.todo[1]
        for _, p in ipairs(e.parts or {}) do
          local about = {}
          if not p.recipe and p.state ~= "have" and (p.have or 0) > 0 then
            local inBank = p.have - (p.bags or 0)
            about[#about + 1] = "You have " .. p.have .. " of the " .. p.need .. (inBank > 0 and (": " .. inBank .. " in your bank") or "") .. "."
          end
          if p.state == "bank" then about[#about + 1] = "It turns green once it's all in your bags." end
          if p.unsure then about[#about + 1] = "If you know this recipe already, open your " .. picked .. " window once: Waypath+ reads your recipes there." end
          if p.tip then about[#about + 1] = p.tip end
          local prs = RG.PartRows(p, p == cur)
          for ri, r in ipairs(prs) do
            local search = r.ah and ahOpen and not r.pick
            local wp = (not search and not r.pick) and r.wp or nil
            local text = (isTarget(wp) and ARROW or "") .. r.text
            local head, rest = text:match("^([^\n]*)\n(.*)$")
            local two = r.level == 2
            n = n + 1
            y = item(n, y, text,
              { indent = two and 50 or 36, tickAt = r.mark and (two and 36 or 22) or nil,
                tickState = (r.mark and r.mark ~= "tick") and (r.mark == "off" and "todo" or r.mark) or nil,
                single = r.small, right = r.right, wp = wp, tight = ri < #prs,
                alt = (head and r.right) and (head .. "\n" .. r.right .. GREY .. "  ·  |r" .. rest) or nil,
                tip = (not r.small) and ("|cffffffff" .. tostring(p.name) .. "|r" .. (r.level > 0 and ("\n" .. r.text .. (r.right and ("  " .. r.right) or "")) or "") ..
                  (#about > 0 and ("\n" .. GREY .. table.concat(about, "\n") .. "|r") or "") .. (r.why and ("\n" .. GREY .. r.why .. "|r") or "") .. "\n\n" ..
                  (r.pick and (GOLD .. "Click:|r do it this way\n") or (search and (GOLD .. "Click:|r search the Auction House for it\n") or (wp and (GOLD .. "Click:|r arrow on / off\n") or ""))) ..
                  GOLD .. "Right-click:|r the " .. picked .. " page") or nil,
                onClick = (r.pick and function() RG.ReagentPick(p.id, r.pick, p.best) end) or (search and function() RG.AHSearchItem(r.ah) end) or nil,
                onRightClick = (not r.small) and function() page(picked) end or nil })
          end
        end
      end
      if #rows > 8 then
        n = n + 1
        y = item(n, y, GREY .. "+" .. (#rows - 8) .. " more on the " .. picked .. " page|r", { single = true, indent = 22, onClick = function() page(picked) end })
      end
      y = gap(y)
    end
    -- a skill bar for each profession you have or plan, until it reaches 300
    local pick = {}
    for _, name in ipairs(RG.ProfPickable and RG.ProfPickable() or {}) do
      if ((known[name] or {}).rank or 0) < 300 then pick[#pick + 1] = name end
    end
    if #pick > 0 then
      n = n + 1; y = section(n, y, "Skill", nil, nil)
      for _, name in ipairs(pick) do
        local k = known[name] or { rank = 0, max = 0 }   -- (one you plan to level, not learned yet)
        local cap = math.max(k.max or 0, k.rank or 0, 1)
        n = n + 1
        y = item(n, y, (name == picked and "|cffe0b873" or "|cffffffff") .. name .. "|r", { single = true, right = (k.rank or 0) .. " / " .. cap, progress = math.min(1, (k.rank or 0) / cap),
          tip = name .. " " .. (k.rank or 0) .. " / " .. cap .. "\n\n" .. GOLD .. "Click:|r its page", onClick = function() page(name) end })
      end
      y = gap(y)
    end
  end
  -- 6. reminders: the most important few
  local rem = {}   -- reminders: in the main window and as pop-ups
  if #rem > 0 then
    for i, rr in ipairs(rem) do rr.i = i end
    table.sort(rem, function(a, b) local pa, pb = a[3] or 3, b[3] or 3; if pa ~= pb then return pa < pb end return a.i < b.i end)
    local isFolded
    n = n + 1; y, isFolded = section(n, y, "Reminders", "reminders", GREY .. #rem .. "|r")
    if not isFolded then
      for i = 1, math.min(4, #rem) do local rr = rem[i]; n = n + 1; y = item(n, y, rr[1], { onClick = rr[2], wp = rr[4], tip = rr[4] and (GOLD .. "Click:|r arrow on / off") or nil }) end
      if #rem > 4 then n = n + 1; y = item(n, y, GREY .. "+" .. (#rem - 4) .. " more  ·  turn reminders off in Settings|r", { single = true, onClick = function() if RG.ShowTab then RG.ShowTab("settings") end end }) end
    end
  end
  -- the sections that were folded into one row
  lastSkipped = false
  if #hints > 0 and not moreOpen then
    local parts, full = {}, {}
    for _, h in ipairs(hints) do
      local t = h.name .. ((h.note and h.note ~= "") and (": " .. h.note) or "")
      parts[#parts + 1] = h.urgent and (GREEN .. t .. "|r") or (GREY .. t .. "|r")
      full[#full + 1] = (h.urgent and GREEN or "|cffffffff") .. t .. "|r"
    end
    n = n + 1
    y = item(n, y, "|cff8a8a8a+ MORE|r   " .. table.concat(parts, GREY .. "  ·  |r"),
      { single = true, indent = 2, tip = table.concat(full, "\n") .. "\n\n" .. GOLD .. "Click:|r show these sections",
        onClick = function() RG.db.trackerMore = true; RG.RefreshTracker() end })
  elseif moreOpen then
    n = n + 1
    y = item(n, y, "|cff8a8a8a- SHOW LESS|r", { single = true, indent = 2, tip = "Fold the extra sections back into one row.",
      onClick = function() RG.db.trackerMore = false; RG.RefreshTracker() end })
  end
  -- safety net: whatever the layout above did, no row past the last one it placed may stay on screen
  tr.rowCount = n
  for i, b in pairs(lines) do if i > n then b:Hide() end end
  if RG.TrackerItemEnd then RG.TrackerItemEnd() end
  if RG.TrackerFinish then RG.TrackerFinish(y) else tr.body:SetHeight(math.max(10, y)); tr:SetHeight(RG.TrackerTop() + y + 6 + FOOT_H) end
end

-- ---------------------------------------------------------------------------------------------------------------------
-- The menu at the top of the tracker, and the zone picker of zone quests (Smart.lua keeps the choices)
-- ---------------------------------------------------------------------------------------------------------------------
-- (a gold tick; the others get the tick's clear corner, so the names line up)
local DOT = "|TInterface\\AddOns\\Waypath\\Media\\Check:12:12:0:0:64:64:0:64:0:64:255:209:0|t  "
local RING = "|TInterface\\AddOns\\Waypath\\Media\\Check:12:12:0:0:64:64:0:2:0:2|t  "
function RG.TrackerModeMenu(anchor)
  local view = RG.TrackerView()
  local function pick(v, gap)
    local on = view == v
    return { (on and DOT or RING) .. (on and GOLD or "|cffffffff") .. RG.ModeName(v) .. "|r", function() RG.SetTrackerView(v) end, gap = gap }
  end
  -- (the names only: what each one is, is in the tooltip of the line under the header once it's picked)
  -- (Professions and Gear Guide last: the user's order, 2026-12-03; three groups split by a gap, no headings:
  -- questing, instances, the character, the user's pick 2026-12-16)
  RG.ShowMenu({ pick("guide"), pick("zone"), pick("log"), pick("dungeon", true), pick("raid"), pick("prof", true), pick("gear"), pick("misc", true) }, nil, anchor)
end

-- professions: which one the tracker works on (one at a time, like Raid Prep's raid)
function RG.TrackerProfMenu(anchor)
  local cur = RG.ProfPicked and RG.ProfPicked()
  local known = RG.Professions()
  local e = { { "Work on which profession?", head = true } }
  for _, name in ipairs(RG.ProfPickable and RG.ProfPickable() or {}) do
    local on = name == cur
    local k = known[name]
    e[#e + 1] = { (on and DOT or RING) .. (on and GOLD or "|cffffffff") .. name .. "|r" .. GREY .. "   " .. (k and ((k.rank or 0) .. " / " .. math.max(k.max or 0, k.rank or 0)) or "not learned") .. "|r",
      function() RG.ProfPick(name) end }
  end
  RG.ShowMenu(e, nil, anchor)
end

-- zone quests: the zone you're in, or one of the route's zones near your level (picked until you log out)
function RG.TrackerZoneMenu(anchor)
  local lvl = UnitLevel and UnitLevel("player") or 1
  local zn, picked = RG.FollowZone()
  local here = RG.ZoneName() or ""
  local e = { { (not picked and DOT or RING) .. (not picked and GOLD or "|cffffffff") .. "The zone I'm in|r" .. GREY .. (here ~= "" and ("   " .. here) or "") .. "|r", function() RG.SetZonePick(nil) end } }
  local byZone, list = {}, {}
  for _, r in ipairs(RG.ROUTE or {}) do
    if r.kind == "zone" and r.to >= lvl - 6 and r.from <= lvl + 6 then
      local z = byZone[r.zone]
      if not z then z = { zone = r.zone, from = r.from, to = r.to, done = 0, total = 0 }; byZone[r.zone] = z; list[#list + 1] = z end
      z.from, z.to = math.min(z.from, r.from), math.max(z.to, r.to)
      local steps = RG.STEPS[r.zone .. "|" .. r.from] or {}
      z.total = z.total + #steps
      for i = 1, #steps do if RG.StepIsDone(r, i) then z.done = z.done + 1 end end
    end
  end
  table.sort(list, function(a, b) if a.from ~= b.from then return a.from < b.from end return a.zone < b.zone end)
  local band
  for i, z in ipairs(list) do
    if i > 18 then break end
    local b = math.floor(z.from / 10) * 10
    if b ~= band then band = b; e[#e + 1] = { "Levels " .. b .. "-" .. (b + 10), head = true, gap = true } end
    local on = picked and zn == z.zone
    local pct = z.total > 0 and math.floor(z.done / z.total * 100 + 0.5) or nil
    e[#e + 1] = { (on and DOT or RING) .. (on and GOLD or (pct == 100 and GREY or "|cffffffff")) .. z.zone .. "|r" .. GREY .. "  " .. z.from .. "-" .. z.to ..
      (z.zone == here and "   here" or "") .. "|r",
      function() RG.SetZonePick(z.zone) end,
      right = pct and (GREY .. (pct == 100 and "done" or (pct .. "%")) .. "|r") or nil }
  end
  RG.ShowMenu(e, nil, anchor)
end

-- Raids: Raid Prep (Onyxia's Lair's attunement, Attunement.lua), or a raid to go to (its entrance, RaidEntrances.lua;
-- one with more than one entrance asks which, nearest first). The user's pick of 2026-12-09.
function RG.TrackerRaidMenu(anchor)
  local att = RG.AttunementPlan and RG.AttunementPlan()
  local go = RG.RaidGo and RG.RaidGo()
  local raidOn = RG.TrackerView() == "raid"
  local prepOn = raidOn and not go
  local e = {
    { "Raid Prep", head = true },
    { (prepOn and DOT or RING) .. (prepOn and GOLD or "|cffffffff") .. "Onyxia's Lair|r" .. GREY .. "  attunement|r",
      function() if RG.SetRaidGo then RG.SetRaidGo(nil) else RG.SetTrackerView("raid") end end,
      right = att and (GREY .. (att.complete and "done" or (att.doneN .. "/" .. att.total)) .. "|r") or nil },
    { "Raids", head = true, gap = true },
  }
  for _, r in ipairs(RG.RAID_ORDER or {}) do
    local on = raidOn and go and go.raid == r.raid
    local count = #((RG.RAID_ENTRANCES or {})[r.raid] or {})
    local name = r.raid
    e[#e + 1] = { (on and DOT or RING) .. (on and GOLD or "|cffffffff") .. name .. "|r" .. GREY .. "  " .. r.size .. " players|r",
      function() if RG.RaidEntranceMenu then RG.RaidEntranceMenu(name, anchor) end end,
      right = count > 1 and (GREY .. count .. " entrances|r") or nil }
  end
  RG.ShowMenu(e, nil, anchor)
end

-- preobtain dungeon quests: which dungeon (the next one for your level unless you pick one)
function RG.TrackerDungeonMenu(anchor)
  local cur = RG.PrepDungeon and RG.PrepDungeon()
  local raidOn = RG.TrackerView and RG.TrackerView() == "raid"
  local e = {}
  local auto = not (RG.db and RG.db.prepDungeon) and not raidOn
  e[#e + 1] = { (auto and DOT or RING) .. (auto and GOLD or "|cffffffff") .. "The next one for my level|r", function()
    RG.db.prepDungeon = nil
    if RG.PrepForget then RG.PrepForget() end
    if RG.TrackerView() ~= "dungeon" then RG.SetTrackerView("dungeon") elseif RG.RouteChanged then RG.RouteChanged() end
  end }
  -- every dungeon, whatever your level, by where you stand with it (RG.PrepMenuGroups): quests to hand in, to collect, ready to
  -- run (with and without its key), then above your level, below it, done and without quests, which stay folded to
  -- one line until you click it (remembered). A folded group still shows the dungeon you picked.
  local folds = RG.db.prepMenuFold or {}
  for _, g in ipairs(RG.PrepMenuGroups and RG.PrepMenuGroups() or {}) do
    if #g.rows > 0 then
      local folded = folds[g.key]
      if folded == nil then folded = g.fold or false end
      e[#e + 1] = { (folded and "|cff9a917e" or GOLD) .. g.title .. "|r", function()
        RG.db.prepMenuFold = RG.db.prepMenuFold or {}
        RG.db.prepMenuFold[g.key] = not folded
        RG.TrackerDungeonMenu(anchor)
      end, fold = true, gap = true, right = GREY .. #g.rows .. "|r" .. GOLD .. (folded and "  +" or "  -") .. "|r" }
      for _, d in ipairs(g.rows) do
        local on = not auto and not raidOn and d.name == cur
        -- (the level range only where it's the point: the dungeons above and below you, and the ones without quests)
        local range = (g.key == "above" or g.key == "below" or g.key == "none") and ("  " .. d.from .. "-" .. d.to) or ""
        if folded and not on then                                     -- (hidden until its group is opened)
        elseif g.key == "none" then e[#e + 1] = { d.name .. range, off = true }
        else
          -- (one you skipped in the guide says so; picking it brings it back)
          local skipped = RG.DungeonSkipped and RG.DungeonSkipped(d.name)
          e[#e + 1] = { (on and DOT or RING) .. (on and GOLD or (g.key == "done" and GREY or "|cffffffff")) .. d.name .. "|r" .. GREY .. range .. (d.key and ("   " .. d.key) or "") .. (skipped and "   skipped" or "") .. "|r",
            function() if skipped then RG.SkipDungeon(d.name, true) end; RG.SetPrepDungeon(d.name) end,
            right = d.right and (((g.key == "collect" and (d.now or 0) > 0 and "|cffffffff") or ((g.key == "ready" or g.key == "handin") and GREEN) or GREY) .. d.right .. "|r") or nil,
            now = d.now }
        end
      end
    end
  end
  RG.ShowMenu(e, nil, anchor)
end

-- the professions view's current step (the card under the tracker's header, StepView.lua)
-- (the first errand of the professions you follow, ProfRoute.lua; checking prices is the tracker's own line, so it
-- leads only when there's nothing else)
function RG.ProfFocus()
  local all = RG.ProfErrands and RG.ProfErrands() or {}
  local list = {}
  for _, x in ipairs(all) do if not (x.kind == "ah" and x.verb == "Scan") and not x.part then list[#list + 1] = x end end
  if #list == 0 then list = all end
  local e = list[1]
  if not e then return nil end
  local second = list[2]
  local k = e.prof and RG.Professions()[e.prof]
  -- a craft step with something still to get: the card is the part to get now, and after it the next part (or the
  -- crafting itself)
  -- (a reagent you make yourself: the material of it to get now)
  local p = e.todo and e.todo[1]
  p = p and (p.focus or p)
  if p then
    local bits = {}
    if p.state == "bank" then bits[#bits + 1] = p.recipe and "In your bank" or (p.bank .. " in your bank")
    elseif p.where and p.where ~= "" then bits[#bits + 1] = p.where end
    if p.state == "get" and p.cost and p.cost > 0 and p.kind ~= "make" then bits[#bits + 1] = "|cffffffff" .. RG.MoneyShort(p.cost) .. "|r" end
    local after = e.todo[2]
    after = after and (after.focus or after)
    local function short(x) return (x.state == "bank" and "Bank" or x.verb or "Get") .. " " .. (x.recipe and "" or (((x.state == "get" and x.n) or x.need) .. " ")) .. tostring(x.name) end
    return { verb = (p.state == "bank" and "Bank") or p.verb or "Get", title = (short(p):gsub("^%S+ ", "", 1)), line = #bits > 0 and table.concat(bits, GREY .. "  ·  |r") or nil,
      wp = p.state == "get" and p.wp or nil, where = (p.state == "get" and p.wp) and tostring(p.wp[4]) or nil,
      why = tostring(e.prof) .. ": for " .. tostring(e.made or e.title) .. ".",
      next = after and short(after) or (e.verb .. " " .. tostring(e.title)) }
  end
  local _, sub = RG.ErrandText(e)
  return { verb = e.verb, title = tostring(e.title), line = sub ~= "" and sub or nil, wp = e.wp,
    where = e.wp and tostring(e.wp[4]) or nil,
    why = "Professions: " .. (e.prof and (e.prof .. (k and (" " .. k.rank) or "")) or "your next errand") .. ".",
    next = second and (second.verb .. " " .. tostring(second.title)) or nil }
end

-- Where the tracker is: always by its top-right corner, so folding and unfolding grows and shrinks it downwards
-- (the game's own drag can leave it anchored by its middle or bottom).
function RG.TrackerSavePos()
  if not tr or InCombatLockdown() then return end
  local top, right = tr:GetTop(), tr:GetRight()
  if not (top and right) then return end
  tr:ClearAllPoints(); tr:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", right, top)
  RG.db.trackerPos = { "TOPRIGHT", "BOTTOMLEFT", right, top }
end

-- Right after a /reload the game can draw some text in our own font blank until it's set again (the font file is
-- still loading): lay every line out afresh a moment later, and once more after that.
function RG.TrackerRepaint()
  if not tr then return end
  for _, b in pairs(lines) do b._sig = nil; if b.text then b.text:SetText("") end end
  if tr.title then
    local t = tr.title:GetText()
    if not tr.title:SetFont(RG.FONTS.display or RG.FONTS.semibold, 14, "") then tfont(tr.title, 14) end
    tr.title:SetText(""); tr.title:SetText(t or "")
  end
  if tr.goal then local g = tr.goal:GetText(); tr.goal:SetText(""); tr.goal:SetText(g or "") end
  RG.RefreshTracker()
end
local repaint = CreateFrame("Frame")
repaint:RegisterEvent("PLAYER_ENTERING_WORLD")
repaint:SetScript("OnEvent", function(_, _, isLogin, isReload)
  -- (a login or a /reload only, where the font is still loading: every loading screen, a dungeon door or a portal as well, made three
  -- whole redraws, 40 ms or more each, found with tools/harness/stutterhook.lua)
  if isLogin == false and isReload == false then return end
  if not (C_Timer and C_Timer.After) then return end
  for _, d in ipairs({ 0.5, 2, 5 }) do C_Timer.After(d, function() pcall(RG.TrackerRepaint) end) end
end)

-- Fade the tracker during fights so it doesn't cover the action.
table.insert(RG.OPTIONS, { key = "trackerLocked", label = "Lock the tracker in place", default = false })
table.insert(RG.OPTIONS, { key = "trackerFade", label = "Fade the tracker during combat", default = false })
table.insert(RG.OPTIONS, { key = "trackerCombatFold", label = "Fold the tracker to one line during combat", default = true })
table.insert(RG.OPTIONS, { key = "smart", label = "Smart zone order: the ordered guide picks the zone that suits your level, where you are and your quest log", default = true })
local fade = CreateFrame("Frame")
fade:RegisterEvent("PLAYER_REGEN_DISABLED"); fade:RegisterEvent("PLAYER_REGEN_ENABLED")
fade:SetScript("OnEvent", function(_, event)
  RG.trackerInCombat = event == "PLAYER_REGEN_DISABLED"
  if not tr then return end
  if event == "PLAYER_REGEN_DISABLED" and RG.Opt("trackerFade") then tr:SetAlpha(0.35) else tr:SetAlpha(1) end
  -- (RG.RedrawTracker: a fight starting or ending changes how the tracker is drawn, nothing it says)
  -- (the fight's end: the whole list drawn again, 5 to 12 ms, as the loot window opens. A moment later, with the other draws:
  -- the queue below, 0.4 s; a fight starting folds it at once, that is a few lines)
  local late = event == "PLAYER_REGEN_ENABLED" and RG.QueueTracker
  if RG.trackerDeferred and event == "PLAYER_REGEN_ENABLED" then RG.trackerDeferred = nil; if late then late() else RG.RedrawTracker() end
  elseif RG.Opt("trackerCombatFold") and not RG.db.trackerCollapsed then if late then late() else RG.RedrawTracker() end end
end)

-- Refresh on the things that change the tracker, at most a few times a second.
local pending
-- (Progress counts keep updating during a fight: the tracker only re-lays-out lines that changed, so that stays cheap.)
-- RG.RedrawTracker draws the tracker from what is known; RG.RefreshTracker first says "something may have changed"
-- (RG.Touch, Core.lua), so the answers kept between refreshes are worked out afresh. A click, a setting, a skip call
-- RG.RefreshTracker, as they always have. The queue below (the game's events, several a second while you kill and
-- loot) redraws: what an event changes, RG.StateGen has already seen.
do
  local draw = RG.PerfWrap("trackerRefresh", RG.RefreshTracker)
  RG.RedrawTracker = function(...)
    if RG.TimeClicksSoon then RG.TimeClicksSoon(true) end   -- (its clicks timed too: Core.lua)
    return draw(...)
  end
end
function RG.RefreshTracker() if RG.Touch then RG.Touch() end return RG.RedrawTracker() end
-- (a draw that took long waits longer before the next: 30 times what it cost, between 0.4 and 4 seconds; so a busy minute
-- of events cannot make one slow frame after another)
local lastCost, lastDrawAt, lastDrawGen = 0, -99, nil
local function drawNow()
  pending = nil
  local t0 = debugprofilestop and debugprofilestop() or 0
  RG.RedrawTracker()
  lastCost = debugprofilestop and (debugprofilestop() - t0) or 0
  lastDrawAt = GetTime and GetTime() or 0
  lastDrawGen = RG.Epoch and RG.Epoch() or nil
end
local function queue(wait)
  if RG.CardsOnly and RG.CardsOnly() then return end
  if pending then return end
  pending = true
  local d = math.max(0.4, math.min(4, lastCost * 0.03), wait or 0)
  C_Timer.After(d, drawNow)
end
RG.QueueTracker = queue
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "TAXIMAP_OPENED", "SKILL_LINES_CHANGED", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "TRAINER_SHOW" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event)
  if event == "TRAINER_SHOW" and RG.db then RG.db.trainerDue = nil end
  if event == "PLAYER_LOGIN" then
    -- what /wp perf times inside a refresh (wrapped once the other files have loaded)
    for _, n in ipairs({ "Objective", "MyQuests", "CurrentRouteEntry", "SmartRankNow", "NearbyNewQuests", "ClassQuests", "XPRate", "StepIsDone", "StepAuto" }) do
      if type(RG[n]) == "function" then RG[n] = RG.PerfWrap("  in " .. n, RG[n]) end
    end
    C_Timer.After(2, RG.RefreshTracker)
  else
    if RG.Perf and RG.Perf.on then local q = RG.Perf.q; q[event] = (q[event] or 0) + 1 end   -- (/wp perf: who asks for a refresh)
    -- A kill, a loot or a quest-log update that changed nothing the draw is made of (RG.Epoch has settled what the events
    -- noted: your quests, level, gear, bags, flights): the level bar and the counts now, the whole draw at most every 6
    -- seconds. A real change draws it at once, as before.
    if (event == "PLAYER_XP_UPDATE" or event == "BAG_UPDATE_DELAYED" or event == "QUEST_LOG_UPDATE") and RG.Epoch and lastDrawGen
       and RG.Epoch() == lastDrawGen and not (RG.CardsOnly and RG.CardsOnly()) then
      local now = GetTime and GetTime() or 0
      if now - lastDrawAt < 6 then
        if not RG.lightQueued then
          RG.lightQueued = true
          C_Timer.After(0.25, function() RG.lightQueued = nil; pcall(RG.TrackerLight) end)
        end
        queue(6 - (now - lastDrawAt))
        return
      end
    end
    queue()
  end
end)

-- Questie's own quest tracker shares the top-right corner: when the two overlap, sit just below
-- Questie's (only moving ours; Questie's frame and settings are left alone). Dragging ours keeps it where you put it.
local function overlap(a, b)
  local al, ab, aw, ah = a:GetRect()
  local bl, bb, bw, bh = b:GetRect()
  if not (al and bl) then return false end
  local as, bs = a:GetEffectiveScale(), b:GetEffectiveScale()
  al, ab, aw, ah = al * as, ab * as, aw * as, ah * as
  bl, bb, bw, bh = bl * bs, bb * bs, bw * bs, bh * bs
  return al < bl + bw and bl < al + aw and ab < bb + bh and bb < ab + ah
end
local function avoidQuestie()
  local q = _G.Questie_BaseFrame
  if not (tr and tr:IsShown() and q and q.IsShown and q:IsShown()) then return end
  if RG.TrackerFrozen and RG.TrackerFrozen() then return end
  local ok, hit = pcall(overlap, tr, q)
  if not (ok and hit) then return end
  -- you dragged ours onto Questie's on purpose: leave it there
  if RG.db and RG.db.trackerOverQuestie then return end
  local okB, qb = pcall(q.GetBottom, q)
  local right = tr:GetRight()
  if not (okB and qb and right) then return end
  -- offsets are in our frame's own scale; not if that pushes ours into the bottom third of the screen
  local top = qb * q:GetEffectiveScale() / tr:GetEffectiveScale() - 8
  if top * tr:GetEffectiveScale() < UIParent:GetHeight() * UIParent:GetEffectiveScale() * 0.35 then return end
  tr:ClearAllPoints()
  tr:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", right, top)
end
local hooked
local function hookDrag()
  if hooked or not tr then return end
  hooked = true
  tr:HookScript("OnDragStop", function()
    local q = _G.Questie_BaseFrame
    local ok, hit = false, false
    if q and q.IsShown and q:IsShown() then ok, hit = pcall(overlap, tr, q) end
    if RG.db then RG.db.trackerOverQuestie = (ok and hit) or nil end
  end)
end
avoidQuestie = RG.PerfWrap("questieAvoid", avoidQuestie)
if C_Timer and C_Timer.NewTicker then
  C_Timer.NewTicker(3, function() pcall(hookDrag); pcall(avoidQuestie) end)
end
