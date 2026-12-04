-- Waypath+ learning your professions on the way (the user's ask, 2026-12-03): the main professions you picked at the
-- setup and haven't learned yet are a line at the top of the tracker as soon as one of their trainers is near (you're
-- in its town, or the route gets there in a few stops) and you have the fee, so you skin or mine what you meet from
-- the start. And the tool each one needs (Skinning Knife, Mining Pick, Blacksmith Hammer, Arclight Spanner), once you
-- have the profession or are about to learn it, when someone near sells it.
-- Where: Professions/StartData.lua (tools/profs/start.lua: every trainer, WoW Forever's junior trainers in the starting
-- areas too, and every seller of the tools) and Professions/Generated.lua's crafting trainers (RG.PROF_TRAINER_SPOTS).
local _, RG = ...
local GOLD, GREY = RG.COLORS.GOLD, RG.COLORS.GREY
local SIDE = { Cooking = true, Fishing = true, ["First Aid"] = true }   -- (everyone's: not one of your two)
local GATHER = { Herbalism = true, Mining = true, Skinning = true }
local TOOL = { Skinning = 7005, Mining = 2901, Blacksmithing = 5956, Engineering = 6219 }
local TOOL_NAME = { [7005] = "Skinning Knife", [2901] = "Mining Pick", [5956] = "Blacksmith Hammer", [6219] = "Arclight Spanner" }
local FEE = 10       -- Apprentice: 10 copper (QuestieDB's Forever data: trainingcost=10)
local NEAR = 600     -- yards: close enough to go now (the town you're in)
local AHEAD = 250    -- yards from one of the route's next stops

local function myFaction() return ((UnitFactionGroup and UnitFactionGroup("player")) or ""):sub(1, 1) end
local function forMe(f) local me = myFaction(); return me == "" or tostring(f or ""):find(me, 1, true) ~= nil end
local function yardsTo(p)
  if not (p and RG.PlayerWorld and RG.ToWorld) then return nil end
  local c, px, py = RG.PlayerWorld()
  local c2, x, y = RG.ToWorld(p[1], p[2], p[3])
  if not (c and c2 and c == c2 and px and x) then return nil end
  return math.sqrt((px - x) ^ 2 + (py - y) ^ 2)
end
local function yardsBetween(a, b)
  if not (a and b and RG.ToWorld) then return nil end
  local c1, x1, y1 = RG.ToWorld(a[1], a[2], a[3])
  local c2, x2, y2 = RG.ToWorld(b[1], b[2], b[3])
  if not (c1 and c2 and c1 == c2 and x1 and x2) then return nil end
  return math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2)
end
-- the route's next few stops (the ordered guide's plan)
local function nextStops()
  local out = {}
  if not RG.GuidePlan then return out end
  local ok, gp = pcall(RG.GuidePlan)
  for i, st in ipairs(ok and gp and gp.stops or {}) do
    if i > 5 then break end
    if st.wp then out[#out + 1] = st.wp end
  end
  return out
end
-- of a list of { map, x, y, name, faction }: the nearest of yours within reach now, or one the route passes; and how far
local function reachable(list, stops)
  local best, bestD
  for _, p in ipairs(list or {}) do
    if forMe(p[5]) then
      local d = yardsTo(p)
      if d and d <= NEAR and (not bestD or d < bestD) then best, bestD = p, d end
    end
  end
  if best then return best, bestD, false end
  for _, w in ipairs(stops) do
    for _, p in ipairs(list or {}) do
      if forMe(p[5]) then
        local d = yardsBetween(w, p)
        if d and d <= AHEAD then return p, yardsTo(p), true end
      end
    end
  end
  return nil
end
-- every trainer of a profession: the junior and gathering trainers, then the crafting trainers' spots
local function trainersOf(prof)
  local list = {}
  for _, p in ipairs(RG.PROF_START_TRAINERS and RG.PROF_START_TRAINERS[prof] or {}) do list[#list + 1] = p end
  for _, p in ipairs(RG.PROF_TRAINER_SPOTS and RG.PROF_TRAINER_SPOTS[prof] or {}) do list[#list + 1] = p end
  return list
end
local function nameOf(p) return (tostring(p[4] or "a trainer"):gsub("%s*%(.-%)$", "")) end
local function wpOf(p) return { p[1], p[2], p[3], nameOf(p) } end
local function distText(d, ahead)
  if ahead then return "on your way" end
  if not d then return "" end
  if d < 40 then return "here" end
  return RG.FormatYards and RG.FormatYards(math.floor(d)) or (math.floor(d) .. " yd")
end
local function have(id)
  if RG.ItemCount and RG.ItemCount(id, true) > 0 then return true end
  return RG.OwnState and RG.OwnState(id) ~= nil
end

-- "not now" (right-click): hidden until you log in again
local notNow = {}

--- What to learn and buy, nearest first: { { kind = "learn" | "tool", prof, text, right, wp, tip } }
function RG.ProfStartLines()
  if not RG.db then return {} end
  local known = RG.Professions and RG.Professions() or {}
  local mains = 0
  for name in pairs(known) do if not SIDE[name] then mains = mains + 1 end end
  local plan = RG.db.plan or {}
  local stops = nextStops()
  local out, learning = {}, {}
  -- 1. the professions you picked and haven't learned (gathering first: they pay from the first kill), while a main
  -- profession slot is free
  local want = {}
  for prof, on in pairs(plan) do
    if on and not SIDE[prof] and RG.PROFESSIONS and RG.PROFESSIONS[prof] and not known[prof]
      and not (RG.db.profIgnore and RG.db.profIgnore[prof]) then want[#want + 1] = prof end
  end
  table.sort(want, function(a, b) if (GATHER[a] or false) ~= (GATHER[b] or false) then return GATHER[a] or false end return a < b end)
  local money = GetMoney and GetMoney() or 0
  for _, prof in ipairs(want) do
    if mains >= 2 then break end
    local p, d, ahead = reachable(trainersOf(prof), stops)
    if p and money >= FEE and not notNow["learn:" .. prof] then
      learning[prof] = true
      local who = nameOf(p)
      out[#out + 1] = { kind = "learn", prof = prof, wp = wpOf(p), d = d or 9999,
        text = GOLD .. "Learn|r |cffffffff" .. prof .. "|r" .. GREY .. "  ·  " .. who .. "|r", right = GREY .. distText(d, ahead) .. "|r",
        tip = GOLD .. "Learn " .. prof .. "|r\nYou picked it at the setup and haven't learned it yet. " .. who .. (p[6] and " (a junior trainer)" or "") ..
          " teaches it" .. (ahead and ", on your route" or ", close by") .. ": Apprentice costs 10 copper." ..
          (GATHER[prof] and ("\nLearn it now and you can " .. (prof == "Skinning" and "skin the beasts you kill" or (prof == "Mining" and "mine the ore you pass" or "pick the herbs you pass")) .. " from the start.") or "") ..
          "\n\n" .. GOLD .. "Click:|r arrow on / off\n" .. GOLD .. "Right-click:|r not now (until you log in again)" }
      mains = mains + 1
    end
  end
  -- 2. the tool for a profession you have, or are about to learn
  for prof, tool in pairs(TOOL) do
    if (known[prof] or learning[prof]) and not have(tool) and not notNow["tool:" .. tool] then
      local p, d, ahead = reachable(RG.PROF_TOOL_VENDORS and RG.PROF_TOOL_VENDORS[tool] or {}, stops)
      if p then
        local who = nameOf(p)
        local tn = (RG.ItemInfo and RG.ItemInfo(tool)) or TOOL_NAME[tool]
        out[#out + 1] = { kind = "tool", prof = prof, wp = wpOf(p), d = (d or 9999) + 1,
          text = GOLD .. "Buy|r a |cffffffff" .. tn .. "|r" .. GREY .. "  ·  " .. who .. "|r", right = GREY .. distText(d, ahead) .. "|r",
          tip = GOLD .. "Buy a " .. tn .. "|r\n" .. prof .. " needs one in your bags" .. (prof == "Mining" and " (or in your hand)" or "") .. ". " .. who .. " sells it" ..
            (ahead and ", on your route." or ", close by.") .. "\n\n" .. GOLD .. "Click:|r arrow on / off\n" .. GOLD .. "Right-click:|r not now (until you log in again)",
          key = "tool:" .. tool }
      end
    end
  end
  for _, e in ipairs(out) do e.key = e.key or ("learn:" .. e.prof) end
  table.sort(out, function(a, b) return a.d < b.d end)
  return out
end

-- the tracker's top lines (Tracker.lua, under the card): the route's views and your quest log
local SKIP_VIEWS = { gear = true, prof = true, dungeon = true, raid = true }
function RG.ProfStartTop(n, y, view, h)
  if SKIP_VIEWS[view] or not RG.db then return n, y end
  local lines = RG.ProfStartLines()
  if #lines == 0 then return n, y end
  local isTarget, ARROW = h.isTarget or function() return false end, h.arrow or ""
  for i, e in ipairs(lines) do
    if i > 3 then break end
    n = n + 1
    y = h.item(n, y, (isTarget(e.wp) and ARROW or "") .. e.text, { single = true, indent = 4, right = e.right, wp = e.wp, tip = e.tip,
      onRightClick = function() notNow[e.key] = true; if RG.RefreshTracker then RG.RefreshTracker() end end })
  end
  return n, h.gap(y)
end

-- learning one, or buying the tool, takes its line away
do
  local f = CreateFrame("Frame")
  for _, ev in ipairs({ "SKILL_LINES_CHANGED", "BAG_UPDATE_DELAYED", "PLAYER_MONEY" }) do pcall(f.RegisterEvent, f, ev) end
  f:SetScript("OnEvent", function()
    -- (the tracker's own queue: it redraws once for everything that asked, where this used to redraw it a second time
    -- half a second after every looted item or coin)
    if RG.QueueTracker then RG.QueueTracker() end
  end)
end
