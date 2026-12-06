local _, RG = ...
-- Pix Xizzix's weekly quest (Booty Bay, level 60): one "In Demand" quest a week, an item from each of three dungeons,
-- for an Undermine Satchel. The game only says which one is up this week when someone opens Pix's window (or has it in
-- their quest log), so what's seen is kept until the weekly reset: for all your characters (WaypathDB.pixWeek) and for
-- your guild (addon messages, prefix WPPX). Journey > Dungeons shows it at the top at 60 (UIPages.lua P.weekly); the
-- tracker and Settings > Reminders say to pick it up while you haven't (the user's picks, 2026-12-06).

local GOLD, GREY = "|cffd8b56a", "|cffa0a0a0"
local floor, abs, max = math.floor, math.abs, math.max

-- The four quests: each item, who drops it and the dungeon as Journey > Dungeons names it (the fourth value: the boss
-- as the dungeon's page lists it, when that's another name). 96075, 96076 and 96088 are in QuestieDB's Forever data;
-- 96087 is from warcraft.wiki.gg (its Wowhead link), not in QuestieDB yet.
local LIST = {
  { id = 96075, name = "In Demand - Blackrock Legal Records", items = {
    { "Overseer's License", "Overlord Wyrmthalak", "Lower Blackrock Spire" },
    { "Nefarion's Remit", "General Drakkisath", "Upper Blackrock Spire" },
    { "Bronzebeard Wedding Contract", "Emperor Dagran Thaurissan", "Blackrock Depths" } } },
  { id = 96076, name = "In Demand - Ancient Elven Curiosities", items = {
    { "Felvine Seed", "Alzzin the Wildshaper", "Dire Maul East" },
    { "Ancient Memento", "Prince Tortheldrin", "Dire Maul West" },
    { "Earthstone Diamond Pinky Ring", "King Gordok", "Dire Maul North" } } },
  { id = 96087, name = "In Demand - Plague Records", items = {
    { "Headmaster's Records", "Darkmaster Gandling", "Scholomance" },
    { "Grain Shipment Orders", "Baron Rivendare", "Stratholme Undead" },
    { "Dathrohan's Correspondence", "Grand Crusader Dathrohan", "Stratholme Living", "Balnazzar" } } },
  { id = 96088, name = "In Demand - Titan Relics", items = {
    { "Ysera's Tear", "Shade of Eranikus", "The Temple of Atal'Hakkar" },
    { "Mark of Xavius", "Varrox Bleakhoof", "Blackmaw Hold" },
    { "Freya's Sigil", "Nanaya", "The Shaper's Terrace" } } },
}
local BY, BY_TITLE = {}, {}
for _, q in ipairs(LIST) do BY[q.id] = q; BY_TITLE[q.name:lower()] = q end
-- Pix Xizzix (QuestieDB: NPC 227853, Stranglethorn Vale 28.5, 75.9)
local PIX = { 1434, 28.5, 75.9, "Pix Xizzix" }
RG.PIX_QUESTS, RG.PIX_WP = LIST, PIX

RG.OPTIONS[#RG.OPTIONS + 1] = { key = "pixWeekly", label = "Remind me to pick up Pix Xizzix's weekly quest at 60", default = true }

local function safe(fn, ...)
  if not fn then return nil end
  local ok, v = pcall(fn, ...)
  if ok and v ~= nil and not (RG.IsSecret and RG.IsSecret(v)) then return v end
end
local function cardsOnly() return RG.CardsOnly and RG.CardsOnly() end
local function now() return (GetServerTime and GetServerTime()) or time() end
local function level() return (UnitLevel and UnitLevel("player")) or 1 end
local function after(s, fn) if C_Timer and C_Timer.After then C_Timer.After(s, fn) else fn() end end

-- ---------------------------------------------------------------------------
-- The week
-- ---------------------------------------------------------------------------
local WEEK = 7 * 86400
--- Seconds until the weekly reset: the game's answer, else Tuesday 15:00 UTC in the Americas (7 am Pacific) and
--- Wednesday 04:00 UTC elsewhere (what players report for WoW Forever).
local function secsLeft()
  local s = C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset and safe(C_DateAndTime.GetSecondsUntilWeeklyReset)
  if type(s) == "number" and s > 0 and s <= WEEK then return s end
  local region = (GetCurrentRegion and safe(GetCurrentRegion)) or 1
  local anchor = (region == 1) and (5 * 86400 + 15 * 3600) or (6 * 86400 + 4 * 3600)   -- (1 Jan 1970 was a Thursday)
  return WEEK - ((now() - anchor) % WEEK)
end
--- This week, as the hour of its reset (the same number for everyone in the region), and the seconds left in it.
local function week()
  local s = secsLeft()
  return floor((now() + s) / 3600 + 0.5), s
end
-- (two clocks a second apart can round to neighbouring hours)
local function sameWeek(a, b) return type(a) == "number" and type(b) == "number" and abs(a - b) <= 1 end
RG.PixWeekKey = week

--- "2d 14h", "5h 20m", "35m"
function RG.PixLeft(s)
  s = max(0, floor(s or 0))
  local d, h, m = floor(s / 86400), floor(s % 86400 / 3600), floor(s % 3600 / 60)
  if d > 0 then return d .. "d " .. h .. "h" end
  if h > 0 then return h .. "h " .. m .. "m" end
  return max(1, m) .. "m"
end

-- ---------------------------------------------------------------------------
-- What's known about this week (account-wide)
-- ---------------------------------------------------------------------------
local gen = 0          -- goes up when something new is learned (the tracker's kept answer)
local function store()
  WaypathDB = WaypathDB or {}
  if type(WaypathDB.pixWeek) ~= "table" then WaypathDB.pixWeek = {} end
  return WaypathDB.pixWeek
end
local function known(key)
  local s = store()
  if s.id and BY[s.id] and sameWeek(s.reset, key or week()) then return s end
end

local function redraw()
  if RG.Touch then RG.Touch() end
  local st = RG.UIState
  if st and st.tab == "dungeons" and RG.RefreshUIQuiet then RG.RefreshUIQuiet() end
  if RG.QueueTracker then RG.QueueTracker() end
end

local PREFIX = "WPPX"
local function inGuild() return IsInGuild and IsInGuild() and true or false end
local function send(msg)
  if cardsOnly() or not inGuild() or not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return false end
  if RG.WorldLoading and RG.WorldLoading() then return false end
  return pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "GUILD")
end
-- what you saw yourself goes to the guild once a week (a moment later: the quest window may still be opening)
local function tell()
  local k = known()
  if not k or k.told or k.how ~= "seen" then return end
  if send("W|" .. k.reset .. "|" .. k.id) then k.told = true end
end

--- This week's quest is `id`: seen at Pix, in a quest log or handed in ("seen"), or from a guild member ("guild", who).
--- What you saw yourself beats what you heard. quiet: no redraw (while a page or the tracker is being drawn).
local function learn(id, how, who, quiet)
  if not BY[id] then return end
  local key = week()
  local s = store()
  local had = sameWeek(s.reset, key) and s.id or nil
  if had == id and (s.how == "seen" or how ~= "seen") then return end
  if had and had ~= id and s.how == "seen" and how ~= "seen" then return end
  local told = had == id and s.told or nil
  WaypathDB.pixWeek = { reset = key, id = id, how = how, who = who, told = told }
  gen = gen + 1
  if not quiet then redraw() end
  if how == "seen" and had ~= id then after(3, tell) end
end
RG.PixLearn = learn   -- (tests)

-- ---------------------------------------------------------------------------
-- This character's week
-- ---------------------------------------------------------------------------
local function flagged(id) return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and safe(C_QuestLog.IsQuestFlaggedCompleted, id) or false end
local function inLog(q) return RG.InLog and RG.InLog(q.name, q.id) or false end
local function thisWeek(rec, key) return type(rec) == "table" and BY[rec.id] and sameWeek(rec.reset, key) and rec or nil end

-- the quest log's objectives, item by item: by the item's name, else in the order the game lists them
local function progress(q)
  local objs = C_QuestLog and C_QuestLog.GetQuestObjectives and safe(C_QuestLog.GetQuestObjectives, q.id)
  if type(objs) ~= "table" then objs = {} end
  local out, used = {}, {}
  for i, it in ipairs(q.items) do
    local want = it[1]:lower()
    local o
    for j, x in ipairs(objs) do
      if not used[j] and type(x) == "table" and tostring(x.text or ""):lower():find(want, 1, true) then o = x; used[j] = true break end
    end
    if not o and type(objs[i]) == "table" and not used[i] then o = objs[i]; used[i] = true end
    local need = (o and tonumber(o.numRequired)) or 1
    local have = (o and tonumber(o.numFulfilled)) or 0
    out[i] = { name = it[1], boss = it[2], dungeon = it[3], bossKey = it[4] or it[2], have = have, need = need,
      finished = o and (o.finished or have >= need) or false }
  end
  return out
end

--- Where this character stands with this week's quest:
--- { at60, key, left (seconds), q (the quest, when known), have (in your log), ready (all three items), done (handed in
---   this week), how / who (how it's known, when not from you), items = { name, boss, dungeon, have, need, finished } }
function RG.PixWeek()
  local key, left = week()
  local st = { at60 = level() >= 60, key = key, left = left }
  local db = RG.db or {}
  for _, q in ipairs(LIST) do
    if inLog(q) then st.q, st.have = q, true break end
  end
  if not st.q then
    local d = thisWeek(db.pixDone, key)
    if d then st.q, st.done = BY[d.id], true end
  end
  if not st.q then
    -- handed in before this was kept (the game's flag clears at the reset), unless Pix offered it to you this week
    local offered = thisWeek(db.pixSeen, key)
    for _, q in ipairs(LIST) do
      if flagged(q.id) and not (offered and offered.id == q.id) then st.q, st.done = q, true end
    end
  end
  if st.q then learn(st.q.id, "seen", nil, true) end
  local k = known(key)
  if not st.q and k then st.q = BY[k.id] end
  if k and st.q and k.id == st.q.id and k.how ~= "seen" then st.how, st.who = k.how, k.who end
  if st.q then
    if st.have then
      st.items = progress(st.q)
      local all = true
      for _, it in ipairs(st.items) do all = all and it.finished end
      st.ready = all or (C_QuestLog and C_QuestLog.IsComplete and safe(C_QuestLog.IsComplete, st.q.id)) or false
    else
      st.items = {}
      for i, it in ipairs(st.q.items) do st.items[i] = { name = it[1], boss = it[2], dungeon = it[3], bossKey = it[4] or it[2] } end
    end
  end
  return st
end

-- The tracker's and the reminders' question, kept between refreshes: at 60, not picked up and not done this week.
local keptAt, kept
function RG.PixReminder()
  if cardsOnly() or not RG.db or RG.Opt("pixWeekly") == false or level() < 60 then return nil end
  local at = tostring(RG.StateGen and RG.StateGen() or 0) .. ":" .. gen .. ":" .. floor(now() / 600)
  if at ~= keptAt then
    keptAt = at
    local ok, st = pcall(RG.PixWeek)
    kept = ok and st and not st.have and not st.done and st or false
  end
  if not kept then return nil end
  kept.left = secsLeft()
  return kept
end

-- Settings > Reminders' Now list (a click: the arrow to Pix)
local baseReminders = RG.Reminders
function RG.Reminders()
  local out = baseReminders and baseReminders() or {}
  local st = RG.PixReminder()
  if st then
    out[#out + 1] = { GOLD .. "Pick up " .. (st.q and st.q.name or "Pix Xizzix's weekly quest") .. "|r" .. GREY .. "  \194\183  Pix Xizzix, Booty Bay|r", nil, 2, PIX }
  end
  return out
end

-- ---------------------------------------------------------------------------
-- What the game shows: Pix's window, the quest window, the log, a hand-in
-- ---------------------------------------------------------------------------
local function idOf(id, title)
  if id and BY[id] then return id end
  local q = title and BY_TITLE[tostring(title):lower()]
  return q and q.id or nil
end
-- Pix offers it to you: this week's quest, and not handed in by you yet
local function offered(id)
  if not BY[id] then return end
  if RG.db then RG.db.pixSeen = { reset = (week()), id = id } end
  learn(id, "seen")
end
local function onGossip()
  local G = C_GossipInfo
  local avail = G and G.GetAvailableQuests and safe(G.GetAvailableQuests)
  for _, q in ipairs(type(avail) == "table" and avail or {}) do
    if type(q) == "table" then local id = idOf(q.questID, q.title); if id then offered(id) end end
  end
  local active = G and G.GetActiveQuests and safe(G.GetActiveQuests)
  for _, q in ipairs(type(active) == "table" and active or {}) do
    if type(q) == "table" then local id = idOf(q.questID, q.title); if id then learn(id, "seen") end end
  end
end
local function onGreeting()
  for i = 1, (GetNumAvailableQuests and safe(GetNumAvailableQuests) or 0) do
    local id = idOf(nil, GetAvailableTitle and safe(GetAvailableTitle, i)); if id then offered(id) end
  end
  for i = 1, (GetNumActiveQuests and safe(GetNumActiveQuests) or 0) do
    local id = idOf(nil, GetActiveTitle and safe(GetActiveTitle, i)); if id then learn(id, "seen") end
  end
end

-- a guild member's message: "W|<week>|<quest>" (this week's quest), "Q|<week>" (who knows it?)
local heardAt, replying = 0, false
local function onMessage(text, sender)
  local kind, a, b = tostring(text or ""):match("^(%u)|(%d+)|?(%d*)$")
  local key = week()
  if not (kind and sameWeek(tonumber(a), key)) then return end
  if kind == "W" then
    local id = tonumber(b)
    if not BY[id] then return end
    heardAt = now()
    local who = sender and ((RG.CompBoardName and RG.CompBoardName(sender)) or sender) or nil
    learn(id, "guild", who)
  elseif kind == "Q" then
    -- one answer is enough: wait a moment, and stay quiet when someone else answered first
    local k = known(key)
    if not k or replying then return end
    replying = true
    local asked = now()
    after(1 + math.random(0, 40) / 10, function()
      replying = false
      if heardAt >= asked then return end
      local k2 = known()
      if k2 then send("W|" .. k2.reset .. "|" .. k2.id) end
    end)
  end
end
RG.__pixMessage = onMessage   -- (tests)

if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "CHAT_MSG_ADDON" }) do
  pcall(f.RegisterEvent, f, e)
end
local function onEvent(_, ev, a1, a2, a3, a4)
  if cardsOnly() then return end
  if ev == "CHAT_MSG_ADDON" then
    if a1 ~= PREFIX or (RG.IsSecret and (RG.IsSecret(a2) or RG.IsSecret(a4))) then return end
    if a3 == "GUILD" then onMessage(a2, a4) end
  elseif ev == "GOSSIP_SHOW" then onGossip()
  elseif ev == "QUEST_GREETING" then onGreeting()
  elseif ev == "QUEST_DETAIL" then
    local id = GetQuestID and safe(GetQuestID)
    if BY[id] then offered(id) end
  elseif ev == "QUEST_ACCEPTED" then
    -- (the quest's id is the first value on newer clients, the second on older ones)
    local id = (BY[a1] and a1) or (BY[a2] and a2) or nil
    if id then learn(id, "seen") end
  elseif ev == "QUEST_TURNED_IN" then
    if BY[a1] then
      if RG.db then RG.db.pixDone = { reset = (week()), id = a1 } end
      learn(a1, "seen")
      redraw()
    end
  elseif ev == "PLAYER_LOGIN" then
    -- once the log has loaded: what this character shows, then ask the guild if nobody has said yet
    after(20 + math.random(0, 10), function()
      if cardsOnly() or not RG.db then return end
      pcall(RG.PixWeek)
      if known() then tell()
      elseif level() >= 60 then send("Q|" .. week()) end
    end)
  end
end
f:SetScript("OnEvent", (RG.PerfWrap and RG.PerfWrap("weekly quest", onEvent)) or onEvent)
