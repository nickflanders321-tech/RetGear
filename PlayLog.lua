local _, RG = ...
-- Waypath+ play log: a short record of how this character levels, so the guide can learn from how people really do
-- it (design: tools/learn/README.md). One run per character, account-wide in WaypathDB.learn.runs[runId]; the
-- character only keeps which run is its own (RG.db.learnRun). A run has no name, realm name or GUID in it: its id is
-- random. Nothing here leaves the computer yet (sharing comes later, PlayShare.lua); tools/learn/ingest.py reads it
-- from the saved variables.
--
-- A run: { v = add-on version at the start, race, class, fac = "A"/"H", lvl = start level, realm = "server N"
--   (the server number in the player GUID: WoW Forever has no realm names; what the number means isn't known), day = days since 1970 at the
--   start, played = in-game seconds counted so far, ev = { event, ... } }
-- An event is one string, fields joined by ",":
--   kind, quest id (base 36), seconds since the last event (base 36), level, XP %, map (base 36), x, y, guide
--   kind: A accepted, C objectives complete, T turned in, X abandoned (or failed), L level up, D died, H hearth,
--         F took a flight, Z entered a zone, V the add-on's version changed (the version in the quest field),
--         I a quest's drop counts (when it leaves the log: one per item and creature, DropRecord.lua), with 5 more
--         fields: item, creature, kills while the quest needed the item, kills that dropped it, items looted (base 36)
--   x, y: 0-99 on the map (empty in instances); guide: R route, Q zone quests, L quest log, - tracker hidden
-- Time is counted by the add-on itself (GetTime while logged in, not while away): never RequestTimePlayed, which
-- prints "Total time played" in chat.
local MAX_EVENTS = 6000          -- a whole 1-60 run is about 1,500: anything far past that is a bug, so stop there
local HEARTH = { [8690] = true } -- Hearthstone

local function b36(n)
  n = math.floor(tonumber(n) or 0)
  if n <= 0 then return "0" end
  local s, d = "", "0123456789abcdefghijklmnopqrstuvwxyz"
  while n > 0 do local r = n % 36; s = d:sub(r + 1, r + 1) .. s; n = (n - r) / 36 end
  return s
end
RG.LearnB36 = b36

local function store()
  if not WaypathDB then return nil end
  WaypathDB.learn = WaypathDB.learn or {}
  local L = WaypathDB.learn
  L.runs = L.runs or {}
  return L
end
function RG.LearnOn() local L = store(); return L ~= nil and not L.off end

local function maxLevel()
  if not GetMaxPlayerLevel then return 60 end
  local ok, m = pcall(GetMaxPlayerLevel)
  return (ok and tonumber(m)) or 60
end

-- the server number in the player's GUID ("Player-<server>-<id>"); what it means on WoW Forever isn't known
function RG.LearnServer()
  local ok, g = pcall(UnitGUID, "player")
  if not ok or type(g) ~= "string" or (RG.IsSecret and RG.IsSecret(g)) then return nil end
  return tonumber(g:match("^Player%-(%d+)%-"))
end

local function newId(runs)
  local d = "0123456789abcdefghijklmnopqrstuvwxyz"
  for _ = 1, 20 do
    local s = ""
    for _ = 1, 8 do local r = math.random(1, 36); s = s .. d:sub(r, r) end
    if not runs[s] then return s end
  end
end

-- the clock: in-game seconds, not counting time away (AFK)
local mark, away = nil, false
local function bank(run)
  local now = GetTime and GetTime() or 0
  if mark and not away and now > mark then run.played = (run.played or 0) + (now - mark) end
  mark = now
end

local run, runId
local function current()
  if run then return run end
  if not (RG.db and RG.LearnOn()) then return nil end
  if RG.CardsOnly and RG.CardsOnly() then return nil end
  local L = store()
  local id = RG.db.learnRun
  if id and L.runs[id] then run, runId = L.runs[id], id; return run end
  -- a new run, only for a character that's still levelling
  local lvl = UnitLevel and UnitLevel("player") or 1
  if lvl >= maxLevel() then return nil end
  id = newId(L.runs)
  if not id then return nil end
  local _, race = UnitRace("player")
  local _, class = UnitClass("player")
  -- (the realm-name functions return "" on WoW Forever: the GUID's server number instead)
  local realm = RG.LearnServer() and ("server " .. RG.LearnServer()) or (GetNormalizedRealmName and GetNormalizedRealmName()) or nil
  if realm == "" then realm = nil end
  run = { v = RG.VERSION, race = race, class = class, fac = (RG.PLAYER_FACTION == "Alliance") and "A" or "H",
    lvl = lvl, realm = realm, day = math.floor((time and time() or 0) / 86400), played = 0, ev = {} }
  L.runs[id], runId, RG.db.learnRun = run, id, id
  return run
end

local function guideLetter()
  if RG.Opt and not RG.Opt("tracker") then return "-" end
  local m = RG.RouteMode and RG.RouteMode() or "log"
  return (m == "guide" and "R") or (m == "zone" and "Q") or "L"
end

local function where()
  if IsInInstance then local inst = IsInInstance(); if inst then return "", "", "" end end
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  if not map then return "", "", "" end
  local pos = C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
  local x, y
  if pos and pos.GetXY then x, y = pos:GetXY() end
  if not (x and y) or (x == 0 and y == 0) then return b36(map), "", "" end
  return b36(map), tostring(math.min(99, math.floor(x * 100))), tostring(math.min(99, math.floor(y * 100)))
end

local function add(kind, quest, extra)
  local r = current()
  if not r or #r.ev >= MAX_EVENTS then return end
  if r.done and kind ~= "V" then return end
  bank(r)
  local dt = (r.played or 0) - (r.lastAt or 0)
  r.lastAt = r.played
  local lvl = UnitLevel and UnitLevel("player") or 0
  local xp, xpMax = UnitXP and UnitXP("player") or 0, UnitXPMax and UnitXPMax("player") or 0
  local pct = (xpMax and xpMax > 0) and math.min(99, math.floor(100 * xp / xpMax)) or 0
  local map, x, y = where()
  local q = ""
  if kind == "V" then q = tostring(quest or "")
  elseif quest then q = b36(quest) end
  r.ev[#r.ev + 1] = table.concat({ kind, q, b36(dt), lvl, pct, map, x, y, guideLetter() }, ",") .. (extra and ("," .. extra) or "")
  -- at the level cap the run is finished: nothing more to learn about levelling from it
  if kind == "L" and lvl >= maxLevel() then r.done = true end
end
RG.LearnAdd = add   -- (for the harness checks)

-- a quest's own drop counts, when it leaves the log (DropRecord.lua): { [item] = { [creature] = { kills, drops, items } } }
function RG.LearnDrops(quest, counts)
  if type(quest) ~= "number" or type(counts) ~= "table" then return end
  local items = {}
  for item in pairs(counts) do if type(item) == "number" then items[#items + 1] = item end end
  table.sort(items)
  for _, item in ipairs(items) do
    local npcs = {}
    for nid in pairs(counts[item]) do if type(nid) == "number" then npcs[#npcs + 1] = nid end end
    table.sort(npcs)
    for _, nid in ipairs(npcs) do
      local c = counts[item][nid]
      local k = type(c) == "table" and tonumber(c[1]) or 0
      if k > 0 then add("I", quest, table.concat({ b36(item), b36(nid), b36(k), b36(c[2]), b36(c[3]) }, ",")) end
    end
  end
end

-- quests whose objectives are done: each one once per run (a quest you abandon and take again can count again)
local complete = {}
local function scanComplete()
  local r = current()
  if not (r and C_QuestLog and C_QuestLog.IsComplete and RG.LogQuestInfos) then return end
  r.cdone = r.cdone or {}
  for _, info in ipairs(RG.LogQuestInfos()) do
    local q = info.questID
    if q and not r.cdone[q] and C_QuestLog.IsComplete(q) then r.cdone[q] = true; add("C", q) end
  end
end
local scanQueued = false
local function laterScan()
  if scanQueued then return end
  scanQueued = true
  local function go() scanQueued = false; pcall(scanComplete) end
  if C_Timer and C_Timer.After then C_Timer.After(1, go) else go() end
end

local turnedIn = {}   -- quest id -> GetTime() of its turn-in: the QUEST_REMOVED that follows isn't an abandon
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_LOGOUT", "PLAYER_FLAGS_CHANGED", "QUEST_ACCEPTED", "QUEST_TURNED_IN",
  "QUEST_REMOVED", "QUEST_LOG_UPDATE", "PLAYER_LEVEL_UP", "PLAYER_DEAD", "ZONE_CHANGED_NEW_AREA",
  "PLAYER_CONTROL_LOST" }) do pcall(ev.RegisterEvent, ev, e) end
RG.RegisterPlayerEvent(ev, "UNIT_SPELLCAST_SUCCEEDED")   -- (your own casts only: the hearthstone)
local function onEvent(_, event, a1, a2, a3)
  if event == "PLAYER_LOGIN" then
    mark = GetTime and GetTime() or 0
    away = UnitIsAFK and UnitIsAFK("player") and true or false
    local r = current()
    if r and r.vNow ~= RG.VERSION then
      if r.vNow then add("V", RG.VERSION) end
      r.vNow = RG.VERSION
    end
    laterScan()
    return
  end
  local r = current()
  if not r then return end
  if event == "PLAYER_LOGOUT" then bank(r)
  elseif event == "PLAYER_FLAGS_CHANGED" then
    if a1 == nil or a1 == "player" then bank(r); away = UnitIsAFK and UnitIsAFK("player") and true or false end
  elseif event == "QUEST_ACCEPTED" then
    local q = a2 or a1   -- (questLogIndex, questID) on this client; questID alone on others
    if type(q) == "number" then
      if r.cdone then r.cdone[q] = nil end
      add("A", q)
    end
  elseif event == "QUEST_TURNED_IN" then
    if type(a1) == "number" then turnedIn[a1] = GetTime and GetTime() or 0; add("T", a1) end
  elseif event == "QUEST_REMOVED" then
    if type(a1) == "number" then
      local t = turnedIn[a1]
      local done = t and ((GetTime and GetTime() or 0) - t) < 5
      if not done and C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then done = C_QuestLog.IsQuestFlaggedCompleted(a1) end
      turnedIn[a1] = nil
      if not done then add("X", a1) end
    end
  elseif event == "QUEST_LOG_UPDATE" then laterScan()
  elseif event == "PLAYER_LEVEL_UP" then add("L")
  elseif event == "PLAYER_DEAD" then add("D")
  elseif event == "ZONE_CHANGED_NEW_AREA" then add("Z")
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    if a1 == "player" and HEARTH[tonumber(a3) or 0] then add("H") end
  elseif event == "PLAYER_CONTROL_LOST" then
    -- a flight starts with the controls taken away; the taxi flag follows a moment later
    local function check() if UnitOnTaxi and UnitOnTaxi("player") then add("F") end end
    if C_Timer and C_Timer.After then C_Timer.After(1, check) else check() end
  end
end
ev:SetScript("OnEvent", (RG.PerfWrap and RG.PerfWrap("play log", onEvent)) or onEvent)

-- ---------------------------------------------------------------------------------------------------------------------
-- /wp learn: what your log holds.  /wp learn off | on
-- ---------------------------------------------------------------------------------------------------------------------
local function fmtTime(s)
  s = math.floor(s or 0)
  if s >= 3600 then return string.format("%dh %02dm", s / 3600, (s % 3600) / 60) end
  return string.format("%dm", s / 60)
end
-- where you are, as far as the game says: WoW Forever has no realm names (GetRealmName returns ""; the second part of
-- a full name is the character's surname, not a realm). The server number in your GUID is all there is, and what it
-- means (a server, a shard) isn't known.
local function realmLine()
  return "Server " .. tostring(RG.LearnServer() or "?") .. " (from your GUID; WoW Forever has no realm names)."
end
local function summary()
  local L = store()
  if not L then return end
  RG.Print(realmLine())
  if L.off then RG.Print("Play log is off: nothing is recorded. /wp learn on turns it back on.") return end
  local r = current()
  if not r then RG.Print("Play log: nothing recorded for this character (it only records while levelling).") return end
  bank(r)
  local counts, zones, zone, zoneStart, t = {}, {}, nil, 0, 0
  local function close() if zone then zones[zone] = (zones[zone] or 0) + (t - zoneStart) end end
  for _, e in ipairs(r.ev) do
    local kind, _, dt, _, _, map = strsplit(",", e)
    t = t + (tonumber(dt, 36) or 0)
    counts[kind] = (counts[kind] or 0) + 1
    local m = tonumber(map or "", 36)
    if m and m ~= zone then close(); zone, zoneStart = m, t end
  end
  t = r.played or t
  close()
  RG.Print(string.format("Play log: %d events over %s played since level %d. %d quests taken, %d turned in, %d abandoned, %d deaths.",
    #r.ev, fmtTime(r.played), r.lvl or 0, counts.A or 0, counts.T or 0, counts.X or 0, counts.D or 0))
  local list = {}
  for m, s in pairs(zones) do list[#list + 1] = { m, s } end
  table.sort(list, function(a, b) return a[2] > b[2] end)
  for i = 1, math.min(5, #list) do
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(list[i][1])
    RG.Print("  " .. ((info and info.name) or ("map " .. list[i][1])) .. ": " .. fmtTime(list[i][2]))
  end
  RG.Print("It stays on this computer for now. /wp learn off stops it.")
end

local base = SlashCmdList.WAYPATH
SlashCmdList.WAYPATH = function(msg)
  local cmd, rest = (msg or ""):match("^%s*(%S+)%s*(.-)%s*$")
  if cmd and cmd:lower() == "learn" then
    rest = (rest or ""):lower()
    local L = store()
    if not L then return end
    if rest == "off" then L.off = true; run, runId = nil, nil; RG.Print("Play log off: nothing more is recorded.")
    elseif rest == "on" then L.off = nil; RG.Print("Play log on.")
    else summary() end
    return
  end
  return base(msg)
end
