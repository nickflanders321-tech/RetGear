-- Waypath+ speed tools (ideas from RestedXP and other speed-leveling addons):
-- auto accept/turn-in with smart rewards, a quest-mob targeting macro and
-- bar, quest item buttons, quest mob nameplate alerts, a waypoint arrow,
-- leveling pace per level, and a bag-space reminder.
local _, RG = ...
local GOLD, GREEN, RED, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.RED, RG.COLORS.GREY
local GOLDC = RG.ACCENT or { 0.847, 0.71, 0.416 }

for _, o in ipairs({
  { key = "autoQuest",     label = "Auto accept and turn in quests (hold Shift to pause)", default = true },
  { key = "autoReward",    label = "Auto pick quest rewards when the choice is clear", default = true },
  { key = "nameplateAlert", label = "Tell me when a quest mob shows up nearby", default = true },
  { key = "targetMacro",   label = "Keep a WaypathTarget macro that targets the quest mobs I still need (put it on a bar from /macro)", default = true },
  { key = "arrow",         label = "Arrow to my map pin (/wp way 45 60)", default = true },
  { key = "spf",           label = "Let Shortest Path Forever or PathLab give walking directions (when installed)", default = true },
  { key = "walkRoutes",    label = "The arrow leads round mountains, cliffs and walls", default = true },
  { key = "routeGuide",    label = "Leveling route: step-by-step zone route on Journey > Quests and in the tracker, and the arrow follows its steps", default = true },
  { key = "autoArrow",     label = "Arrow follows my next route step automatically", default = true },
  { key = "smartStepOrder", label = "Within a zone, do the step with quests I already have, or the one I'm standing at, first (otherwise the guide's order)", default = true },
  -- (off unless you turn it on in Settings: the guide still picks up the quests it wants on the way, see
  -- RG.NearbyNewQuests' "valued")
  { key = "newQuests",     label = "Show new quests I can pick up nearby", default = false },
  { key = "compactTracker", label = "Keep the tracker short (fewer lines: quests near you first, a one-line fishing readout)", default = true },
  { key = "trackerRoomy", label = "Roomier tracker (more space between lines)", default = false },
  { key = "trackerObjectives", label = "List each quest's objectives under it, coloured by progress (off: one line per quest)", default = true },
  { key = "trackerFocus", label = "Only the quest you're working on shows its objectives (the one you're at, targeting or following; the rest are one line)", default = false },
  { key = "trackerItems", label = "A button for a quest's usable item (click to use it; the tracker holds still while you fight)", default = true },
  { key = "mapClicks",     label = "Let map clicks drive the arrow (quests picked on the map, minimap Ctrl-click, Questie and TomTom pins)", default = true },
  { key = "bagReminder",   label = "Warn me before my bags fill up", default = true },
}) do table.insert(RG.OPTIONS, o) end

local function combat() return InCombatLockdown and InCombatLockdown() end
local pendingAfterCombat = {}
local function afterCombat(key, fn) if combat() then pendingAfterCombat[key] = fn else fn() end end

-- ===========================================================================
-- 1. Auto accept / turn in
-- ===========================================================================
local paused = false -- set when the game refuses (full quest log, full bags)
local function auto() return RG.Opt("autoQuest") and not paused and not (IsShiftKeyDown and IsShiftKeyDown()) end

-- Repeatable hand-ins (Blood Shards for Spirit of the Wind, Argent Dawn and faction turn-ins, Darkmoon decks...)
-- aren't in your quest log and can be handed in over and over: doing that by itself spends your items, so those
-- are always left to you. Only quests in your log are turned in automatically.
local function inLogByID(id)
  if not (id and id > 0) then return nil end
  if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then return C_QuestLog.GetLogIndexForQuestID(id) ~= nil end
  if GetQuestLogIndexByID then return (GetQuestLogIndexByID(id) or 0) > 0 end
  return nil
end
local function inLogByTitle(title)
  if not title then return nil end
  if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do local q = C_QuestLog.GetInfo(i); if q and not q.isHeader and q.title == title then return true end end
    return false
  end
  return nil
end
local told = {}
local function manualHandIn(title)
  if title and not told[title] then told[title] = true; RG.Notify((title or "This quest") .. " can be handed in again and again: hand it in yourself") end
end
-- A quest that's only there to get another quest's item (Finding the Antidote gets Need for a Cure's antidote from
-- Kor'ghan): parent = that quest. Such a one is taken and handed in like any other while the item is still to get, even
-- though the game lets you repeat it.
local function feeds(sub, parent)
  local s, p = RG.QDATA and RG.QDATA[sub], RG.QDATA and RG.QDATA[parent]
  if not (s and p and s.pa == parent and s.e and s.e[4]) then return false end
  for _, o in ipairs(p.o or {}) do
    if o[1] == "i" then
      for _, src in ipairs(o[3] or {}) do if src == s.e[4] then return true end end
    end
  end
  return false
end
RG.QuestFeeds = feeds
local function neededNow(id)
  -- (a creature summoned with an item, Profile.lua RG.LinkSummons: the Crate of Candles' quest while you've no Candle
  -- of Beckoning, Lillith's Dinner Table's once you have one, while Proving Allegiance's kill is still to do)
  local sm = RG.SUMMON_OF and RG.SUMMON_OF[id]
  if sm then
    if not (C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(sm.parent)) then return false end
    if C_QuestLog.IsComplete and C_QuestLog.IsComplete(sm.parent) then return false end
    local count = (C_Item and C_Item.GetItemCount) or GetItemCount
    local have = count and (tonumber(count(sm.f[1])) or 0) > 0
    if sm.role == "item" then return not have end
    return have and true or false
  end
  local d = RG.QDATA and RG.QDATA[id]
  local pa = d and d.pa
  if not (pa and feeds(id, pa) and C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(pa)) then return false end
  return not (C_QuestLog.IsComplete and C_QuestLog.IsComplete(pa))
end
-- the quest window that's open now (accept / progress / reward): one you can repeat, or not in your log?
local function repeatHandIn()
  local id = GetQuestID and GetQuestID()
  if not (id and id > 0) then return false end
  if neededNow(id) then return false end
  if C_QuestLog and C_QuestLog.IsRepeatableQuest and C_QuestLog.IsRepeatableQuest(id) then return true end
  if IsQuestRepeatable and IsQuestRepeatable(id) then return true end
  return inLogByID(id) == false
end
RG.RepeatHandIn = repeatHandIn

-- Questie's own auto accept / auto turn-in: when it's on, Questie does that step and we stay out of its way (two add-ons
-- clicking the same window at once can pick the wrong quest). Questie leaves quests with a choice of rewards to you;
-- picking the best one is still ours.
local function qAccept() return RG.QuestieDoes and RG.QuestieDoes("accept") end
local function qTurnin() return RG.QuestieDoes and RG.QuestieDoes("turnin") end
local function onGossip()
  if not auto() or not C_GossipInfo then return end
  for _, q in ipairs((not qTurnin()) and C_GossipInfo.GetActiveQuests and C_GossipInfo.GetActiveQuests() or {}) do
    if q.isComplete then
      if not neededNow(q.questID) and (q.repeatable or (q.frequency and q.frequency > 0) or inLogByID(q.questID) == false) then manualHandIn(q.title)
      else C_GossipInfo.SelectActiveQuest(q.questID); return end
    end
  end
  for _, q in ipairs((not qAccept()) and C_GossipInfo.GetAvailableQuests and C_GossipInfo.GetAvailableQuests() or {}) do
    if neededNow(q.questID) or (not q.isTrivial and not q.repeatable) then C_GossipInfo.SelectAvailableQuest(q.questID); return end
  end
end
local function onGreeting()
  if not auto() then return end
  for i = 1, ((not qTurnin()) and GetNumActiveQuests and GetNumActiveQuests() or 0) do
    local title, complete = GetActiveTitle(i)
    if complete then
      local id = GetActiveQuestID and GetActiveQuestID(i)
      local logged = id and inLogByID(id)
      if logged == nil then logged = inLogByTitle(title) end
      if logged == false then manualHandIn(title) else SelectActiveQuest(i); return end
    end
  end
  for i = 1, ((not qAccept()) and GetNumAvailableQuests and GetNumAvailableQuests() or 0) do
    local trivial, _, repeatable
    if GetAvailableQuestInfo then trivial, _, repeatable = GetAvailableQuestInfo(i) end
    if not trivial and not repeatable then SelectAvailableQuest(i); return end
  end
end
local function onDetail()
  if not auto() or qAccept() then return end
  do local id = GetQuestID and GetQuestID(); if id and id > 0 and C_QuestLog and C_QuestLog.IsRepeatableQuest and C_QuestLog.IsRepeatableQuest(id) and not neededNow(id) then return end end
  if QuestGetAutoAccept and QuestGetAutoAccept() then if AcknowledgeAutoAcceptQuest then AcknowledgeAutoAcceptQuest() end return end
  AcceptQuest()
end
local function onProgress()
  if not auto() or qTurnin() then return end
  if repeatHandIn() then manualHandIn(GetTitleText and GetTitleText()) return end
  if GetQuestMoneyToGet and GetQuestMoneyToGet() > 0 then return end -- costs gold: you decide
  if IsQuestCompletable and IsQuestCompletable() then CompleteQuest() end
end
local function onComplete(retry)
  if not auto() then return end
  if repeatHandIn() then manualHandIn(GetTitleText and GetTitleText()) return end
  local n = GetNumQuestChoices and GetNumQuestChoices() or 0
  if n <= 1 then if not qTurnin() then GetQuestReward(n == 1 and 1 or nil) end return end
  if not RG.Opt("autoReward") or not RG.ScoreRewards then return end
  local r = RG.ScoreRewards()
  if r.unknown and not retry then C_Timer.After(0.6, function() onComplete(true) end); return end
  if r.unknown then return end
  local pick, why
  if r.upI and (not r.healI or r.healI == r.upI) then pick, why = r.upI, string.format("+%.0f %s", r.up, RG.SCORE_NAME)
  elseif not r.upI and not r.healI and r.toolI then pick, why = r.toolI, "the tool for your profession"
  elseif not r.upI and not r.healI and r.goldI then pick, why = r.goldI, "sells for the most"
  end
  if pick then
    RG.Print("Picked " .. (GetQuestItemLink("choice", pick) or "a reward") .. GREY .. " (" .. why .. ")|r")
    GetQuestReward(pick)
  elseif r.upI and r.healI then
    RG.Print("Your call: " .. (GetQuestItemLink("choice", r.upI) or "") .. " is an upgrade for you, " .. (GetQuestItemLink("choice", r.healI) or "") .. " is an upgrade for your " .. (RG.SecondSpecName and RG.SecondSpecName() or "2nd spec") .. " set.")
  end
end

-- ===========================================================================
-- 2. Quest mobs: targeting macro + bar + nameplate alerts
-- ===========================================================================
local function questTargets()
  local names, seen = {}, {}
  if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries) then return names end
  for i = 1, C_QuestLog.GetNumQuestLogEntries() do
    local info = C_QuestLog.GetInfo(i)
    if info and not info.isHeader and info.questID and not (C_QuestLog.IsComplete and C_QuestLog.IsComplete(info.questID)) then
      for _, o in ipairs(C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(info.questID) or {}) do
        if o.type == "monster" and not o.finished and o.text then
          local name = o.text:match("^(.-) slain:") or o.text:match("^(.-):%s*%d")
          if name and name ~= "" and not seen[name] then
            seen[name] = true
            names[#names + 1] = { name = name, have = o.numFulfilled, need = o.numRequired, quest = info.title }
          end
        end
      end
    end
  end
  -- "collect X" objectives: target the mobs that drop it (QuestieDB Forever data)
  if RG.QDATA then
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
      local info = C_QuestLog.GetInfo(i)
      local qd = info and not info.isHeader and info.questID and RG.QDATA[info.questID]
      if qd and qd.o and not (C_QuestLog.IsComplete and C_QuestLog.IsComplete(info.questID)) then
        local objs = C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(info.questID) or {}
        for _, o in ipairs(objs) do
          if not o.finished and o.text then
            for k, d in ipairs(qd.o) do
              if ((o.type ~= "monster" and (d[1] == "i" or (d[1] == "o" and d[10]))) or d.first) and RG.MatchObjective(objs, qd.o, k) == o then
                -- (an item made from another: the mobs drop that one, Living Rot, counted in your bags; an object used
                -- with an item you loot first, Samuel's Remains: its mobs until it's in your bags, then none)
                local made = RG.MadeObjective(d, o)
                local have, need, drop = o.numFulfilled, o.numRequired, d[2]
                if made and made.need then have, need, drop = made.have, made.need, made.label end
                local mobs = (made and made.fetch and made.fetch[3]) or ((made and made.ready) and {}) or d[3]
                for _, mob in ipairs(mobs) do
                  if not seen[mob] then
                    seen[mob] = true
                    names[#names + 1] = { name = mob, have = have, need = need, quest = info.title, drop = drop }
                  end
                end
              end
            end
          end
        end
      end
    end
  end
  return names
end
RG.QuestTargets = questTargets

-- ---------------------------------------------------------------------------
-- Nearest quest objective / turn-in (QuestieDB Forever coordinates)
-- ---------------------------------------------------------------------------
local function toWorld(map, x, y)
  if not (C_Map and C_Map.GetWorldPosFromMapPos) then return nil end
  local v = CreateVector2D and CreateVector2D(x / 100, y / 100) or { x = x / 100, y = y / 100 }
  local ok, cont, wp = pcall(C_Map.GetWorldPosFromMapPos, map, v)
  if not ok or not wp then return nil end
  return cont, wp.x, wp.y
end
-- the world position of a map spot never changes, so it is worked out once per spot (each lookup asked the game and made a vector
-- and a table: thousands of them on every quest-log update were most of the tracker's memory garbage). A failed lookup is not kept.
local wpW = setmetatable({}, { __mode = "k" })
local function wpWorld(wp)
  local e = wpW[wp]
  if e then return e[1], e[2], e[3] end
  local c, x, y = toWorld(wp[1], wp[2], wp[3])
  if c then wpW[wp] = { c, x, y } end
  return c, x, y
end
RG.WpWorld = wpWorld
local function playerWorld()
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local pos = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
  if not pos then return nil end
  return toWorld(map, pos.x * 100, pos.y * 100)
end
RG.ToWorld, RG.PlayerWorld = toWorld, playerWorld
-- Every place you could go right now: unfinished objectives and quests ready to turn in.
-- The game's own quest areas (the shaded blob on the world map), when this client has them: tried for objectives
-- nobody has data for yet. /wp poicheck says which of these the game answers.
local function gamePOI(qid)
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  if C_QuestLog and C_QuestLog.GetNextWaypointForMap and map then
    local ok, x, y = pcall(C_QuestLog.GetNextWaypointForMap, qid, map)
    if ok and type(x) == "number" and type(y) == "number" and x > 0 then return map, x * 100, y * 100, "waypoint" end
  end
  if QuestPOIGetIconInfo then
    local ok, _, x, y = pcall(QuestPOIGetIconInfo, qid)
    if ok and type(x) == "number" and type(y) == "number" and x > 0 and map then return map, x * 100, y * 100, "poi" end
  end
  if C_QuestLog and C_QuestLog.GetQuestsOnMap and map then
    local ok, list = pcall(C_QuestLog.GetQuestsOnMap, map)
    if ok and type(list) == "table" then
      for _, e in ipairs(list) do if e.questID == qid and type(e.x) == "number" and e.x > 0 then return map, e.x * 100, e.y * 100, "map" end end
    end
  end
end
RG.GamePOI = gamePOI

-- Where an objective really gets done: every time one of your objective counters goes up (a kill counts, an item
-- drops), Waypath+ notes where you stood. Those spots (yours, and other players' from /wp share reports in
-- CommunityQuests.lua) join the database's hunting areas, so the arrow learns the places WoW Forever changed.
local function objKey(text)
  text = tostring(text or ""):gsub("%s*%(?%d+%s*/%s*%d+%)?%s*", " "):gsub(":%s*$", ""):gsub("%s+", " ")
  return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end
RG.ObjKey = objKey
local function learnedFor(qid, key)
  local out = {}
  local mine = RG.db and RG.db.objLearn and RG.db.objLearn[qid] and RG.db.objLearn[qid][key]
  for _, p in ipairs(mine or {}) do out[#out + 1] = p end
  local com = RG.COMMUNITY_O and RG.COMMUNITY_O[qid] and RG.COMMUNITY_O[qid][key]
  for _, p in ipairs(com or {}) do out[#out + 1] = p end
  return out
end
-- A place a quest sends you to (kind e: release the kitten at the moonwell, then bring the cat back): reached once you've
-- stood within 25 yards of it, kept per character until the quest leaves your log (the game doesn't say when you've done
-- the first part of an event, so the next place only shows once you've been to this one)
local AREA_REACH = 25
local function areaReached(qid, k, d)
  if not RG.db then return false end
  local seen = RG.db.areaSeen and RG.db.areaSeen[qid]
  if seen and seen[k] then return true end
  local c, px, py = playerWorld()
  if not c then return false end
  for _, p in ipairs(d[4] or {}) do
    local c2, x, y = wpWorld(p)
    if c2 == c and (x - px) ^ 2 + (y - py) ^ 2 <= AREA_REACH * AREA_REACH then
      RG.db.areaSeen = RG.db.areaSeen or {}
      RG.db.areaSeen[qid] = RG.db.areaSeen[qid] or {}
      RG.db.areaSeen[qid][k] = true
      return true
    end
  end
  return false
end
do   -- (a quest handed in or dropped: where you've been for it no longer matters)
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "QUEST_TURNED_IN", "QUEST_REMOVED" }) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function(_, _, qid) if RG.db and RG.db.areaSeen and qid then RG.db.areaSeen[qid] = nil end end)
end
-- Every quest in your log. The game lists the log by position, and leaves out the quests under a zone header you've
-- collapsed (the tracker lost Winterspring's quests until a /reload expanded the headers again). Those are asked by ID:
-- the quests Waypath+ has seen in your log or watched you accept (RG.db.logSeen), still on them.
-- Returns the game's entries (C_QuestLog.GetInfo) with idx (their place in the list) and zone (their header), and for a
-- hidden one { questID, title, level, hidden = true }.
do
  local ev = CreateFrame("Frame")
  for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN" }) do pcall(ev.RegisterEvent, ev, e) end
  ev:SetScript("OnEvent", function(_, event, a1, a2)
    if not RG.db then return end
    RG.db.logSeen = RG.db.logSeen or {}
    if event == "QUEST_ACCEPTED" then
      local id = a2 or a1   -- (questLogIndex, questID) on this client; questID alone on others
      if type(id) == "number" then RG.db.logSeen[id] = true end
    elseif type(a1) == "number" then RG.db.logSeen[a1] = nil end
  end)
end
function RG.LogQuestInfos()
  local out, have = {}, {}
  if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo) then return out end
  local zone
  for i = 1, C_QuestLog.GetNumQuestLogEntries() do
    local info = C_QuestLog.GetInfo(i)
    if info and info.isHeader then zone = info.title
    elseif info and info.questID then info.idx, info.zone = i, zone; out[#out + 1] = info; have[info.questID] = true end
  end
  if not RG.db then return out end
  RG.db.logSeen = RG.db.logSeen or {}
  local seen = RG.db.logSeen
  for id in pairs(have) do seen[id] = true end
  local onQuest = C_QuestLog.IsOnQuest
  for id in pairs(seen) do
    if not have[id] then
      if onQuest and onQuest(id) then
        local d = RG.QDATA and RG.QDATA[id]
        local title = (C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)) or (d and d.n)
        if title then out[#out + 1] = { questID = id, title = title, level = d and d.l, isHeader = false, hidden = true } end
      else
        seen[id] = nil   -- (handed in or dropped)
      end
    end
  end
  return out
end
-- Someone to talk to that the game doesn't count: a quest it gives no objectives reads as complete the moment you take
-- it, though our data says to talk to someone before the hand-in (The Glowing Shard: Sputtervalve in Ratchet, "Tell me
-- about the Glowing Shard.", then Falla Sagewind above Wailing Caverns). Its talk objectives (kind t) you haven't had
-- yet, { [objective number] = true }, or nil: none (one with the person you hand it in to is the hand-in itself). Had:
-- you opened their chat window with the quest in your log (RG.db.areaSeen, like the places reached; dropped at the
-- hand-in)
RG.TALK_SAY = {   -- what to pick in their chat window (hand-written): [quest id] = "the option's words"
  [6981] = "Tell me about the Glowing Shard.",   -- Sputtervalve, Ratchet (the user's screenshot, 2026-12-21)
}
local function npcIn(list, id)
  for _, n in ipairs(type(list) == "table" and list or {}) do if n == id then return true end end
  return false
end
-- (only a quest whose one objective is the talk: several are often "one of them", Your First Horse's four horses)
local function talksLeft(qid, qd, objs)
  if not (qd and qd.o) or #qd.o ~= 1 or #(objs or {}) > 0 then return nil end
  local seen = RG.db and RG.db.areaSeen and RG.db.areaSeen[qid]
  local out
  for k, d in ipairs(qd.o) do
    if d[1] == "t" and d[4] and #d[4] > 0 and not (seen and seen[k]) and not (qd.e and qd.e[5] and npcIn(d[5], qd.e[5])) then
      out = out or {}
      out[k] = true
    end
  end
  return out
end
RG.QuestTalksLeft = function(qid)
  local qd = qid and RG.QDATA and RG.QDATA[qid]
  if not (qd and C_QuestLog and C_QuestLog.IsComplete and C_QuestLog.IsComplete(qid)) then return nil end
  return talksLeft(qid, qd, C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(qid) or {})
end
do   -- (their chat window, or a quest window of theirs, opened: had)
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS" }) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function()
    if RG.CardsOnly and RG.CardsOnly() then return end
    local guid = UnitGUID and UnitGUID("npc")
    local npc = guid and tonumber((select(6, strsplit("-", guid))))
    if not (npc and RG.db and RG.LogQuestInfos) then return end
    local got = false
    for _, info in ipairs(RG.LogQuestInfos()) do
      local qid = info.questID
      local left = RG.QuestTalksLeft(qid)
      for k in pairs(left or {}) do
        if npcIn(RG.QDATA[qid].o[k][5], npc) then
          RG.db.areaSeen = RG.db.areaSeen or {}
          RG.db.areaSeen[qid] = RG.db.areaSeen[qid] or {}
          RG.db.areaSeen[qid][k] = true
          got = true
        end
      end
    end
    if got then
      if RG.ForgetQuestSpots then RG.ForgetQuestSpots() end
      if RG.MarkObjectiveDirty then RG.MarkObjectiveDirty() end
      if RG.RefreshTracker then RG.RefreshTracker() end
    end
  end)
end
local dbSpots = {}   -- [questId * 64 + objective number] = the spots the database gives for it (see below)
local function buildQuestSpots()
  local spots = {}
  if not (RG.QDATA and C_QuestLog and C_QuestLog.GetNumQuestLogEntries) then return spots end
  for _, info in ipairs(RG.LogQuestInfos()) do
    local qid = info.questID
    local qd = qid and RG.QDATA[qid]
    local complete = qd and C_QuestLog.IsComplete and C_QuestLog.IsComplete(qid)
    local talks = complete and RG.QuestTalksLeft(qid)
    if complete and not talks then
      if qd.e then spots[#spots + 1] = { turnin = true, quest = info.title, label = qd.e[4], wp = { qd.e[1], qd.e[2], qd.e[3], qd.e[4] ~= "" and qd.e[4] or info.title } } end
    elseif qid then
      local objs = C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(qid) or {}
      local used = {}
      -- (where players made progress is filed under the objective's words: two objectives with the same words, Valuable
      -- Vantages' three "Credit"s, can't tell theirs apart, so neither uses them: the spot where you did one would send
      -- you back there for the others)
      local twice, seenKey = {}, {}
      for _, o in ipairs(objs) do
        if o.text then local k = objKey(o.text); if seenKey[k] then twice[k] = true end; seenKey[k] = true end
      end
      local areaNext = true   -- (places are done in order: only the first one you haven't reached yet shows)
      -- (the last such place stays while the quest isn't done, even once you've been there: A Revenge Now Bitter is
      -- done by talking to Felflick near its place, and with its only place "reached" the quest had nowhere to go, so
      -- the guide sent you off to other quests until the game called it complete)
      local lastArea
      local firstSaid = {}   -- (items to get first that several objectives share: one of them has the spots)
      for k, d in ipairs((qd and qd.o) or {}) do
        if d[1] == "e" and not RG.MatchObjective(objs, qd.o, k) then lastArea = k end
      end
      for k, d in ipairs((qd and qd.o) or {}) do
        -- (by text, or by position on clients in other languages)
        local game = RG.MatchObjective(objs, qd.o, k)
        -- (complete, someone still to talk to: only them)
        local skipArea = talks and not talks[k] or false
        -- (an item another quest you're on is getting for you: go and do that one, not back to whoever gives the item)
        if d[1] == "i" then
          for _, other in ipairs(RG.LogQuestInfos()) do
            local o = other.questID
            if o ~= qid and RG.QuestFeeds(o, qid) and not (C_QuestLog.IsComplete and C_QuestLog.IsComplete(o)) then skipArea = true end
          end
        end
        -- (one the game counts, "free five captives 2/5", shows until it's done; one it doesn't, the moonwell before Winna,
        -- until you've been there, and only once you've been to the places before it)
        if d[1] == "e" and not game then
          if not areaNext or (k ~= lastArea and areaReached(qid, k, d)) then skipArea = true else areaNext = false end
        end
        if not (game and game.finished) and not skipArea then
          -- spots let go of beside Questie (memory, below): Questie's own spawns for this objective
          -- (the database's spawn points of an objective never change while you play: their tables are made once and reused, only the
          -- progress on them is refreshed; this was most of the memory garbage of every quest-log update)
          -- (an item made from another, Coagulated Rot: the one you loot, counted in your bags, then the tool to make it.
          -- An object used with an item you loot first, Samuel's Remains: where that drops until it's in your bags)
          local made = RG.MadeObjective(d, game)
          local f = made and made.fetch
          local shared = f and d.first and firstSaid[d.first]
          if f and d.first then firstSaid[d.first] = true end
          local mk = (qid * 64 + k) * (f and -1 or 1)
          local memo = dbSpots[mk]
          if not (memo and memo.title == info.title and memo.f == f) then
            local list = (f and f[4]) or d[4] or (RG.QuestieObjectiveSpots and RG.QuestieObjectiveSpots(qid, d[2])) or {}
            local mobs, name = (f and f[3]) or d[3], (f and f[2]) or d[2]
            memo = { title = info.title, n = #list, f = f }
            for _, p in ipairs(list) do
              local src = (type(p[4]) == "number" and mobs[p[4]]) or (type(p[4]) == "string" and p[4]) or name
              local wl = d[2]
              if f then wl = (src ~= name) and (name .. " (" .. src .. ")") or name
              elseif d[1] == "i" then wl = ((d[8] and d[8][4]) or d[2]) .. " (" .. src .. ")" end
              memo[#memo + 1] = { quest = info.title, label = name, src = src, okind = f and "i" or d[1], wp = { p[1], p[2], p[3], wl } }
            end
            if #memo > 0 then dbSpots[mk] = memo end   -- (an empty answer may only mean Questie has not loaded yet: asked again)
          end
          local have, need = game and game.numFulfilled, game and game.numRequired
          local label, okind = d[2], d[1]
          if made then label, okind, have, need = made.label, made.okind, made.have, made.need end
          for _, sp in ipairs(shared and {} or memo) do
            sp.have, sp.need, sp.label, sp.okind = have, need, label, okind
            spots[#spots + 1] = sp
          end
          -- and where players actually got it done (not while the item is still to get: that was done elsewhere)
          if game and game.text then
            local key = objKey(game.text); used[key] = true
            for _, p in ipairs((twice[key] or f) and {} or learnedFor(qid, key)) do
              spots[#spots + 1] = { quest = info.title, label = label, src = d[2], have = have, need = need, okind = okind, learned = true,
                wp = { p[1], p[2], p[3], d[2] } }
            end
          end
        end
      end
      -- objectives the database has no spots for (new WoW Forever quests): what players found, else the game's own area.
      -- An event (fill the gourd at the waterfall, bury the remains at the shrine) counts where it's done, so where players
      -- got it done is where to go (for an escort, where it ends); none at all when our data has a place for the event
      local hasArea = false
      for _, d in ipairs((qd and qd.o) or {}) do if d[1] == "e" then hasArea = true end end
      for _, o in ipairs(objs) do
        local event = o.type == "event"
        if o.text and not o.finished and not (event and hasArea) then
          local key = objKey(o.text)
          if not used[key] then
            local kind = (o.type == "monster" and "k") or (o.type == "item" and "i") or (o.type == "object" and "o") or (event and "e") or nil
            local any = false
            for _, p in ipairs(twice[key] and {} or learnedFor(qid, key)) do
              any = true
              spots[#spots + 1] = { quest = info.title, label = key, src = key, have = o.numFulfilled, need = o.numRequired, okind = kind, learned = true,
                wp = { p[1], p[2], p[3], key } }
            end
            -- Questie knows where (spawns of the mob, object or whatever drops the item)
            if not any and RG.QuestieObjectiveSpots then
              for _, p in ipairs(RG.QuestieObjectiveSpots(qid, key) or {}) do
                any = true
                spots[#spots + 1] = { quest = info.title, label = key, src = p[4] or key, have = o.numFulfilled, need = o.numRequired, okind = kind, questie = true,
                  wp = { p[1], p[2], p[3], key } }
              end
            end
            if not any then
              local m, x, y = gamePOI(qid)
              if m then spots[#spots + 1] = { quest = info.title, label = key, src = key, have = o.numFulfilled, need = o.numRequired, okind = kind, poi = true, wp = { m, x, y, key } } end
            end
          end
        end
      end
    end
  end
  return spots
end
-- Building the list (every spawn point of every open objective) made hundreds of tables each time and it was asked for several
-- times a second (the tracker, the map pins, the guide). It only changes with the quest log, the zone or what players have
-- learned, so it is kept for a few seconds and dropped at once on those events. Callers only read it.
local spotsCache, spotsT
function RG.ForgetQuestSpots() spotsCache = nil end
function RG.QuestSpots()
  local now = GetTime and GetTime()
  if spotsCache and now and spotsT and now - spotsT < 3 and now >= spotsT then return spotsCache end
  local out = buildQuestSpots()
  spotsCache, spotsT = out, now
  return out
end
do
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "UNIT_QUEST_LOG_CHANGED", "ZONE_CHANGED_NEW_AREA", "QUEST_POI_UPDATE" }) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function() spotsCache = nil end)
end
do   -- the learning itself
  local last, queued = {}, false
  local function scan()
    queued = false
    if not (RG.db and C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetQuestObjectives) then return end
    if RG.CardsOnly and RG.CardsOnly() then return end
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local pos = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
    for _, info in ipairs(RG.LogQuestInfos()) do
      local qid = info.questID
      if qid then
        for _, o in ipairs(C_QuestLog.GetQuestObjectives(qid) or {}) do
          if o.text and type(o.numFulfilled) == "number" then
            local key = objKey(o.text)
            local k = qid .. "\0" .. key
            local prev = last[k]
            last[k] = o.numFulfilled
            -- (not in a town or an inn: an item bought at the Auction House or handed over by a friend says nothing about where it drops)
            if prev and o.numFulfilled > prev and pos and pos.x and pos.x > 0 and not (IsResting and IsResting()) and not (UnitOnTaxi and UnitOnTaxi("player")) then
              local x, y = math.floor(pos.x * 1000 + 0.5) / 10, math.floor(pos.y * 1000 + 0.5) / 10
              RG.db.objLearn = RG.db.objLearn or {}
              local q = RG.db.objLearn[qid] or {}; RG.db.objLearn[qid] = q
              local list = q[key] or {}; q[key] = list
              local near = false
              for _, p in ipairs(list) do if p[1] == map and (p[2] - x) ^ 2 + (p[3] - y) ^ 2 < 9 then near = true; p[4] = (p[4] or 1) + 1 break end end
              if not near then table.insert(list, 1, { map, x, y, 1 }); while #list > 6 do table.remove(list) end end
            end
          end
        end
      end
    end
  end
  local lf = CreateFrame("Frame")
  for _, e in ipairs({ "QUEST_LOG_UPDATE", "UNIT_QUEST_LOG_CHANGED", "PLAYER_LOGIN" }) do pcall(lf.RegisterEvent, lf, e) end
  lf:SetScript("OnEvent", function(_, event, unit)
    if event == "UNIT_QUEST_LOG_CHANGED" and unit ~= "player" then return end
    local now = GetTime and GetTime() or 0
    if queued and now - queued < 2 then return end
    queued = now
    C_Timer.After(0.3, scan)
  end)
  -- quests you handed in no longer need their spots
  local tf = CreateFrame("Frame"); pcall(tf.RegisterEvent, tf, "QUEST_TURNED_IN")
  tf:SetScript("OnEvent", function(_, _, qid)
    -- (kept a while for /wp share; trimmed to the 40 most recent quests)
    if not (RG.db and RG.db.objLearn) then return end
    local ids = {}
    for id in pairs(RG.db.objLearn) do ids[#ids + 1] = id end
    if #ids > 40 then table.sort(ids); for j = 1, #ids - 40 do RG.db.objLearn[ids[j]] = nil end end
  end)
end
-- Quests you can pick up: high enough level, not done, not in your log, prerequisites met.
-- Rebuilt when you level, turn in or accept quests (it checks a couple of thousand quests).
-- (and when your quest log itself changes, RG.StateGen in Core.lua: the game's QUEST_LOG_UPDATE comes many times a
-- minute with nothing changed, and used to throw this list away every time)
local availCache, availDirty, availGen = nil, true, nil
function RG.MarkQuestsDirty() availDirty = true end
local function done(id) return C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id) end
local byLevel, byLevelOf   -- quest ids by quest level, built on first use
local entryOf = {}         -- id -> the list entry for that quest (reused)
local function availableQuests()
  local gen = RG.StateGen and RG.StateGen() or nil
  if not availDirty and availCache and availGen == gen then return availCache end
  availDirty, availGen = false, gen
  local list, inLog = {}, {}
  local function logged(q) return inLog[q] or false end
  if not (RG.QDATA and C_QuestLog) then availCache = list; return list end
  for i = 1, (C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries() or 0) do
    local info = C_QuestLog.GetInfo(i)
    if info and info.questID then inLog[info.questID] = true end
  end
  local lvl = UnitLevel("player")
  -- only the quests in your level window are looked at (about a tenth of the table), through an index by quest level
  -- (where it's taken: its giver, or an object that's always there to click — Fetid Corruption, from a Corrupted Growth
  -- on a tree in Mount Hyjal, no NPC's)
  local function startOf(d)
    if d.s then return d.s end
    local si = d.si
    if si and si[1] == "o" and si[5] == 1 and si[4] and si[4][1] then
      local p = si[4][1]
      return { p[1], p[2], p[3], si[2] or "" }
    end
  end
  if not byLevel or byLevelOf ~= RG.QDATA then
    byLevel, byLevelOf, entryOf = {}, RG.QDATA, {}
    for id, d in pairs(RG.QDATA) do
      if d.n and startOf(d) then local l = d.l or 1; byLevel[l] = byLevel[l] or {}; byLevel[l][#byLevel[l] + 1] = id end
    end
  end
  for L = lvl - 5, lvl + 3 do for _, id in ipairs(byLevel[L] or {}) do local d = RG.QDATA[id]
    local st = d and startOf(d)
    if st and d.n and lvl >= (d.r or 1) and not inLog[id] and not done(id) and RG.QuestForMe(d) then
      if not RG.QuestHeld(id, d, done, logged, true) then
        -- the entry for a quest never changes, so it is made once and reused (rebuilding the list made ~40 KB of garbage)
        local e = entryOf[id]
        if not e then e = { id = id, name = d.n, lvl = d.l, giver = st[4], wp = { st[1], st[2], st[3], st[4] ~= "" and st[4] or d.n } }; entryOf[id] = e end
        list[#list + 1] = e
      end
    end
  end end
  -- quests the game has shown you that our data does not know (new WoW Forever content): remembered from when you talked to the giver
  local faction = UnitFactionGroup and UnitFactionGroup("player")
  for id, g in pairs((RG.db and RG.db.givers) or {}) do
    local ql = g.l or lvl
    if type(g) == "table" and g.m and not inLog[id] and not done(id) and not (RG.QDATA and RG.QDATA[id] and RG.QDATA[id].s)
       and ql >= lvl - 5 and ql <= lvl + 3 and (not g.f or g.f == faction) then
      list[#list + 1] = { id = id, name = g.n, lvl = ql, giver = g.g, wp = { g.m, g.x, g.y, g.g or g.n }, learned = true }
    end
  end
  availCache = list
  return list
end
RG.AvailableQuests = availableQuests

-- Quests the game itself marks as available on this map (quest-line starters and offers), for givers our data lacks.
local function offeredOnMap()
  local out = {}
  if not (C_Map and C_Map.GetBestMapForUnit) then return out end
  local map, guard = C_Map.GetBestMapForUnit("player"), 0
  local inLog = {}
  for i = 1, (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries() or 0) do
    local info = C_QuestLog.GetInfo(i)
    if info and info.questID then inLog[info.questID] = true end
  end
  local lvl = UnitLevel("player") or 1
  while map and map > 0 and guard < 3 do
    if C_QuestLine and C_QuestLine.GetAvailableQuestLines then
      local ok, list = pcall(C_QuestLine.GetAvailableQuestLines, map)
      if ok and type(list) == "table" then
        for _, e in ipairs(list) do
          local id = e.questID
          if id and e.x and e.y and not inLog[id] and not done(id) and not (RG.QDATA and RG.QDATA[id] and RG.QDATA[id].s) then
            local ql = lvl
            if C_QuestLog.GetQuestDifficultyLevel then local ok2, v = pcall(C_QuestLog.GetQuestDifficultyLevel, id); if ok2 and type(v) == "number" and v > 0 then ql = v end end
            if ql >= lvl - 5 and ql <= lvl + 3 then
              out[#out + 1] = { id = id, name = e.questName or ("Quest " .. id), lvl = ql, giver = nil, wp = { map, e.x * 100, e.y * 100, e.questName or "Quest giver" } }
            end
          end
        end
      end
    end
    local inf = C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    map = inf and inf.parentMapID; guard = guard + 1
  end
  return out
end

-- Your class quests from the quest database (every class, including Forever's
-- new ones) that the route's steps don't already carry: the ones to take now, then the next ones coming up (up to
-- 3 levels ahead), lowest level first. Raid tier-set turn-ins are left out. A quest counts as "now" once it is
-- near your level (no more than 3 above you), even if the giver would hand it out sooner: Brutal Armor (level 30)
-- can be taken at 20, but it's no use until the late 20s.
local classCache, classDirty, classGen = nil, true, nil
local classOf, classOfData   -- quest id -> its data, for the class quests in the quest data (classOfData: the table they were read from)
local inRoute   -- quest id -> true for every quest in this character's route steps
local function routeHas(id)
  if not inRoute then
    inRoute = {}
    for _, list in pairs(RG.STEP_QUESTS or {}) do
      for _, ids in pairs(list) do for _, q in ipairs(ids) do inRoute[q] = true end end
    end
  end
  return inRoute[id]
end
function RG.ClassQuests(max)
  local gen = RG.StateGen and RG.StateGen() or nil
  if classDirty or not classCache or classGen ~= gen then
    classDirty, classGen = false, gen
    local list, inLog = {}, {}
    if RG.QDATA and C_QuestLog then
      for i = 1, (C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries() or 0) do
        local info = C_QuestLog.GetInfo(i)
        if info and info.questID then inLog[info.questID] = true end
      end
      local lvl = UnitLevel("player")
      -- (the class quests are picked out of the quest data once: it doesn't change after login, and reading through
      -- all of it, thousands of quests for a few dozen, was a good part of the first refresh after any change)
      if not classOf or classOfData ~= RG.QDATA then
        classOf, classOfData = {}, RG.QDATA
        for id, d in pairs(RG.QDATA) do if d.cq then classOf[id] = d end end
      end
      for id, d in pairs(classOf) do
        local from = math.max(d.r or 1, (d.l or 1) - 3)
        if d.cq and d.s and d.n and (d.r or 1) < 58 and from <= lvl + 3 and (d.l or 1) >= lvl - 8 and not inLog[id] and not done(id) and RG.QuestForMe(d) and not routeHas(id) then
          local ok = true
          if d.x then for _, p in ipairs(d.x) do if done(p) or inLog[p] then ok = false break end end end
          if ok and d.pg then for _, p in ipairs(d.pg) do if not (done(p) or inLog[p]) then ok = false break end end end
          if ok and d.ps then ok = false; for _, p in ipairs(d.ps) do if done(p) or inLog[p] then ok = true break end end end
          -- everything else that keeps the giver from offering it (counting the quest before it as done while you're on it)
          if ok then
            local why = RG.QuestHeld(id, d, function(q) return done(q) or inLog[q] end, function(q) return inLog[q] or false end)
            if why and not why:find("^at level") then ok = false end
          end
          if ok then
            list[#list + 1] = { id = id, name = d.n, lvl = d.l, req = from, now = lvl >= from, giver = d.s[4],
              wp = { d.s[1], d.s[2], d.s[3], d.s[4] ~= "" and d.s[4] or d.n } }
          end
        end
      end
      table.sort(list, function(a, b) if a.now ~= b.now then return a.now end if a.req ~= b.req then return a.req < b.req end return a.id < b.id end)
    end
    classCache = list
  end
  local out = {}
  for i = 1, math.min(max or #classCache, #classCache) do out[i] = classCache[i] end
  return out
end
local markBase = RG.MarkQuestsDirty
function RG.MarkQuestsDirty() classDirty = true; if RG.ForgetMyQuests then RG.ForgetMyQuests() end; markBase(); if RG.Touch then RG.Touch() end end
function RG.IgnoreQuest(id) if id and RG.db then RG.db.ignoredQuests = RG.db.ignoredQuests or {}; RG.db.ignoredQuests[id] = true; RG.MarkQuestsDirty(); RG.Print("Won't suggest that quest again. " .. "/wp unhide brings them all back.") end end
-- Nearest few quest givers with something for you, on your continent.
function RG.NearbyNewQuests(max, valued)
  -- (on beside Questie too: the guide picks which to pick up on the way, which Questie's map marks don't)
  -- (the plan's own pick, valued, goes on beside Questie: that setting steps back only from listing them, which
  -- Questie does too. It stops only when you turned it off yourself)
  if valued then
    if RG.db and RG.db.newQuests == false then return {} end
  elseif not RG.Opt("newQuests") then return {} end
  local c, px, py = playerWorld()
  if not c then return {} end
  local out = {}
  local seen = {}
  local ign = RG.db and RG.db.ignoredQuests or {}
  local function take(q)
    if seen[q.id] or ign[q.id] then return end
    if RG.HideProfQuest and RG.HideProfQuest(q.id, q.name) then return end
    local c2, x, y = toWorld(q.wp[1], q.wp[2], q.wp[3])
    if c2 == c and x then seen[q.id] = true; q.dist = math.sqrt((x - px) ^ 2 + (y - py) ^ 2); q.x, q.y = x, y; out[#out + 1] = q end
  end
  for _, q in ipairs(availableQuests()) do take(q) end
  for _, q in ipairs(offeredOnMap()) do take(q) end
  -- rank by what the quest is worth for the distance: yellow and orange quests first, grey ones last,
  -- quests that open a chain or sit in a busy hub (several givers close together) a little higher
  local W = { [0] = 0.12, [1] = 0.3, [2] = 0.6, [3] = 0.9, [4] = 1.0 }
  -- (neighbours within 150 yards are found through a grid of 150-yard cells, not by comparing every quest with every other)
  local cells = {}
  for _, o in ipairs(out) do
    local k = math.floor(o.x / 150) * 65536 + math.floor(o.y / 150)
    local c = cells[k]; if not c then c = {}; cells[k] = c end
    c[#c + 1] = o
  end
  for _, q in ipairs(out) do
    local rank = 2
    if RG.QuestWorth and q.lvl then local _, _, _, r = RG.QuestWorth(q.lvl, nil, q.id); rank = r or 2 end
    local hub = 0
    local gx, gy = math.floor(q.x / 150), math.floor(q.y / 150)
    for ix = gx - 1, gx + 1 do
      for iy = gy - 1, gy + 1 do
        local c = cells[ix * 65536 + iy]
        if c then
          for _, o in ipairs(c) do
            if o ~= q and (o.x - q.x) ^ 2 + (o.y - q.y) ^ 2 <= 150 * 150 then hub = hub + 1 end
          end
        end
      end
    end
    q.rank = rank
    q.score = (W[rank] or 0.6) * (1 + 0.12 * math.min(hub, 4)) / (q.dist + 250)
  end
  table.sort(out, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.dist < b.dist end)
  if valued then   -- the planner only wants quests worth walking to
    for i = #out, 1, -1 do if out[i].rank == 0 and RG.GreyChain(out[i].id) then table.remove(out, i) end end
  end
  for i = #out, (max or 2) + 1, -1 do out[i] = nil end
  return out
end

-- ---------------------------------------------------------------------------
-- Quest levels and your quest list (for the tracker)
-- ---------------------------------------------------------------------------
-- Quest level by title, from the quest database (built once, on first use).
local levelByName
function RG.QuestLevel(title)
  if not title then return nil end
  if not levelByName then
    levelByName = {}
    for _, d in pairs(RG.QDATA or {}) do
      if d.n and d.l then
        local k = d.n:lower()
        if not levelByName[k] or d.l < levelByName[k] then levelByName[k] = d.l end
      end
    end
  end
  return levelByName[(title:gsub("%s*%(.-%)$", "")):lower()]
end

-- The game's quest colors: red (far above you), orange, yellow, green, grey (no XP).
function RG.QuestColor(level)
  local lvl = UnitLevel("player") or 1
  level = level or lvl
  local d = level - lvl
  if d >= 5 then return "|cffff1a1a" end
  if d >= 3 then return "|cffff8040" end
  if d >= -2 then return "|cffffff00" end
  local grey = lvl <= 5 and 0 or (lvl <= 39 and (lvl - 5 - math.floor(lvl / 10)) or (lvl - 1 - math.floor(lvl / 5)))
  if level > grey then return "|cff40c040" end
  return "|cff808080"
end
-- A quest so far below you it gives almost no XP: optional on the route (it never holds a step open).
-- (RG.QuestColor's own sums, without the color: this is asked of every quest of every zone for your level)
function RG.QuestIsGrey(level)
  if not level or level <= 0 then return false end
  local lvl = UnitLevel("player") or 1
  if level - lvl >= -2 then return false end
  local grey = lvl <= 5 and 0 or (lvl <= 39 and (lvl - 5 - math.floor(lvl / 10)) or (lvl - 1 - math.floor(lvl / 5)))
  return level <= grey
end
-- Is a quest grey, and the rest of its chain too? (Wenikee Boltbucket, level 14, isn't worth leaving out: it opens Rilli
-- Greasygob and the Samophlange Manual further on)
function RG.GreyChain(id)
  local n = 0
  while id and n < 8 do
    local d = RG.QDATA and RG.QDATA[id]
    if not d then return true end
    if not RG.QuestIsGrey(d.l) then return false end
    id, n = d.nx, n + 1
  end
  return true
end
-- "[30]" in the quest's color.
function RG.LevelTag(level)
  if not level or level <= 0 then return "" end
  return RG.QuestColor(level) .. "[" .. level .. "]|r "
end

function RG.FormatYards(d)
  if not d then return nil end
  if d >= 1000 then return string.format("%.1fk yd", d / 1000) end
  return string.format("%d yd", math.floor(d + 0.5))
end

-- Every quest in your log: level, progress, whether it's ready, and the
-- nearest place to work on it (objective or turn-in) with its distance.
-- Ready quests first, then nearest, then the rest by level.
-- Where the game itself says a finished quest is handed in (for quests our data does not know yet).
local function liveTurnIn(qid, title)
  if C_QuestLog and C_QuestLog.GetNextWaypoint then
    local ok, m, x, y = pcall(C_QuestLog.GetNextWaypoint, qid)
    if ok and m and x and y then return { m, x * 100, y * 100, title } end
  end
  if C_QuestLog and C_QuestLog.GetQuestsOnMap and C_Map and C_Map.GetBestMapForUnit then
    local map, guard = C_Map.GetBestMapForUnit("player"), 0
    while map and map > 0 and guard < 6 do
      local ok, list = pcall(C_QuestLog.GetQuestsOnMap, map)
      if ok and type(list) == "table" then
        for _, e in ipairs(list) do
          if e.questID == qid and e.x and e.y then return { map, e.x * 100, e.y * 100, title } end
        end
      end
      local inf = C_Map.GetMapInfo and C_Map.GetMapInfo(map)
      map = inf and inf.parentMapID; guard = guard + 1
    end
  end
  -- last resort: Questie's own database, when it is installed
  if RG.QuestieWaypoint then
    local w = RG.QuestieWaypoint(qid, "finish")
    if w then return { w[1], w[2], w[3], title or w[4] } end
  end
end
RG.QuestTurnInPoint = liveTurnIn

-- Asked several times per tracker refresh: within one frame (same GetTime) the answer can't change, so it's built once.
-- Callers only read the list. Quest log events clear it straight away.
local myqCache, myqT
do
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "UNIT_QUEST_LOG_CHANGED" }) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function() myqCache = nil; RG.__nearC = nil; if RG.ForgetNextStep then RG.ForgetNextStep() end end)
end
local buildMyQuests
function RG.MyQuests()
  local now = GetTime and GetTime()
  if myqCache and now and myqT == now then return myqCache end
  local out = buildMyQuests()
  myqCache, myqT = out, now
  return out
end
function RG.ForgetMyQuests() myqCache = nil end
-- A quest seen failed in your log this session (an escort, a timed quest): one you drop then is to take again, not an
-- abandon (Guide.lua). Asked once, and forgotten then.
local failedSeen = {}
function RG.QuestFailedSeen(id)
  local v = failedSeen[id]
  failedSeen[id] = nil
  return v == true
end
-- Your quest log as two numbers, to tell whether it changed (the game sends QUEST_LOG_UPDATE many times for nothing):
-- the first follows which quests you have and which are ready or failed (RG.Epoch), the second every objective's
-- count and words too (the plan, Guide.lua). The same whatever order the list is in.
local sigOf, sigCoarse, sigFine
function RG.QuestLogSigs()
  local list = RG.MyQuests()
  if list == sigOf then return sigCoarse, sigFine end
  local a, b = #list, #list
  for _, q in ipairs(list) do
    local id = q.id or 0
    local h = (id % 1000003) * (q.complete and 3 or 1) + (q.failed and 5 or 0)
    a = a + h
    local o = 0
    for i, ob in ipairs(q.objs or {}) do
      o = o + i * 131 + (tonumber(ob.numFulfilled) or 0) * 17 + (tonumber(ob.numRequired) or 0) * 3 + (ob.finished and 7 or 0) + (type(ob.text) == "string" and #ob.text or 0)
    end
    b = b + h + o * (id % 8191 + 1)
  end
  sigOf, sigCoarse, sigFine = list, a, b
  return a, b
end
buildMyQuests = function()
  local out = {}
  if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo) then return out end
  local c, px, py = playerWorld()
  local near = {}
  -- (the nearest spot of every quest means walking every known quest spot, which made most of this function's garbage: it is kept
  -- for two seconds while you stay on the same continent, and dropped at once when your quest log changes)
  local nc, nnow = RG.__nearC, GetTime and GetTime() or 0
  if c and nc and nc.c == c and nnow - nc.t < 2 and nc.spots == RG.QuestSpots() then
    near = nc.near
  elseif c then
    for _, sp in ipairs(RG.QuestSpots()) do
      local c2, x, y = wpWorld(sp.wp)
      if c2 == c then
        local dd = math.sqrt((x - px) ^ 2 + (y - py) ^ 2)
        local cur = near[sp.quest]
        if not cur or dd < cur.dist then near[sp.quest] = { dist = dd, wp = sp.wp, label = sp.label } end
      end
    end
    RG.__nearC = { c = c, t = nnow, near = near, spots = RG.QuestSpots() }
  end
  for _, info in ipairs(RG.LogQuestInfos()) do
    local i, zone = info.idx, info.zone   -- (no place in the list: under a collapsed header)
    if info.title and info.questID then
      local complete = C_QuestLog.IsComplete and C_QuestLog.IsComplete(info.questID) and true or false
      local objs = C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(info.questID) or {}
      local prog, total, doneN
      total, doneN = #objs, 0
      for _, o in ipairs(objs) do
        if o.finished then doneN = doneN + 1
        elseif not prog and o.numRequired and o.numRequired > 0 then prog = string.format("%d/%d", o.numFulfilled or 0, o.numRequired) end
      end
      if not prog and total > 1 and not complete then prog = doneN .. "/" .. total end
      local n = near[info.title]
      local qd = RG.QDATA and RG.QDATA[info.questID]
      local level = (info.level and info.level > 0 and info.level) or (qd and qd.l) or RG.QuestLevel(info.title)
      -- a finished quest always knows where to hand in: the quest data's finisher, even on another continent
      if complete and qd and qd.e and qd.e[1] then
        local ewp = { qd.e[1], qd.e[2], qd.e[3], qd.e[4] or info.title }
        local d
        local c2, x, y = toWorld(ewp[1], ewp[2], ewp[3])
        if c and c2 == c then d = math.sqrt((x - px) ^ 2 + (y - py) ^ 2) end
        n = { dist = d, wp = ewp, label = ewp[4] }
      end
      if complete and not (n and n.wp) then
        local lw = liveTurnIn(info.questID, info.title)
        if lw then
          local d
          local c2, x, y = toWorld(lw[1], lw[2], lw[3])
          if c and c2 == c then d = math.sqrt((x - px) ^ 2 + (y - py) ^ 2) end
          n = { dist = d, wp = lw, label = lw[4] }
        end
      end
      -- (C_QuestLog.GetInfo has no isFailed on WoW Forever: C_QuestLog.IsFailed says it, as Questie reads it)
      local failed = info.isFailed or (C_QuestLog.IsFailed and C_QuestLog.IsFailed(info.questID)) or nil
      if failed then failedSeen[info.questID] = true end
      out[#out + 1] = { id = info.questID, idx = i, title = info.title, level = level, complete = complete, failed = failed,
        prog = prog, objs = objs, zone = zone, dist = n and n.dist, wp = n and n.wp, label = n and n.label,
        group = (info.suggestedGroup or 0) > 1 }
    end
  end
  table.sort(out, function(a, b)
    if a.complete ~= b.complete then return a.complete end
    if (a.dist ~= nil) ~= (b.dist ~= nil) then return a.dist ~= nil end
    if a.dist and b.dist and a.dist ~= b.dist then return a.dist < b.dist end
    return (a.level or 0) < (b.level or 0)
  end)
  return out
end

-- The nearest known spot for one objective of a quest in your log (the tracker's objective rows: click for the arrow).
-- Returns the waypoint and where it comes from (a mob or an object), or nil.
function RG.QuestObjectiveSpot(title, objName)
  local c, px, py = playerWorld()
  if not c or not title then return nil end
  local best, bestD, bestLen, any
  for _, s in ipairs(RG.QuestSpots()) do
    if not s.turnin and s.quest == title and s.wp then
      local c2, x, y = toWorld(s.wp[1], s.wp[2], s.wp[3])
      if c2 == c then
        local d = math.sqrt((x - px) ^ 2 + (y - py) ^ 2)
        -- how much of the row's words it matches: the longest name wins ("Firegut Ogre Mage slain" is the mages', not the
        -- ogres' whose name it also contains), then the nearest
        local len = 0
        if objName then
          if s.label == objName then len = 9999
          else
            if s.label and objName:find(s.label, 1, true) then len = #s.label end
            if s.src and #s.src > len and objName:find(s.src, 1, true) then len = #s.src end
          end
        end
        if len > 0 and (not best or len > bestLen or (len == bestLen and d < bestD)) then best, bestD, bestLen = s, d, len end
        if not any or d < any.d then any = { s = s, d = d } end
      end
    end
  end
  local dist = best and bestD
  if not best and any then best, dist = any.s, any.d end
  if best then return best.wp, best.src, dist end
end

-- Nearest spot on your continent; turnin = true only looks at turn-ins.
function RG.NearestSpot(turnin)
  local c, px, py = playerWorld()
  if not c then return nil end
  local best, bestD
  for _, s in ipairs(RG.QuestSpots()) do
    if (turnin and s.turnin) or (not turnin and not s.turnin) then
      local c2, x, y = toWorld(s.wp[1], s.wp[2], s.wp[3])
      if c2 == c then
        local d = math.sqrt((x - px) ^ 2 + (y - py) ^ 2)
        if not bestD or d < bestD then best, bestD = s, d end
      end
    end
  end
  if best then best.dist = bestD end
  return best
end
local targetSet = {}   -- the quest mobs you still need, by name (the nameplate alert's list)

-- The WaypathTarget macro: a /targetexact line for each quest mob you still need (to kill, or that drops an item you
-- need: the Scourge for Living Rot). Targeting reaches farther than nameplates, so a key bound to it finds a quest mob
-- before its nameplate shows. A macro of this character's (its quests are its own), kept up to date out of combat (the
-- game won't let add-ons change a macro in a fight). You put it on a bar yourself; Waypath+ only rewrites its lines.
-- The last line that finds someone wins, so the current step's mobs go last (and are the first kept when the 255
-- letters a macro holds run out).
local MACRO, MACRO_MAX = "WaypathTarget", 255
local lastBody, toldFull
local function updateMacro()
  if not (CreateMacro and EditMacro and GetMacroIndexByName) then return end
  local list = questTargets()
  local cur = RG.Objective and RG.Objective()
  local curTitle = cur and cur.qtitle
  local first, rest = {}, {}
  for _, t in ipairs(list) do if curTitle and t.quest == curTitle then first[#first + 1] = t else rest[#rest + 1] = t end end
  for _, t in ipairs(rest) do first[#first + 1] = t end
  local lines, size = {}, #"/cleartarget\n"
  for _, t in ipairs(first) do
    local line = "/targetexact " .. t.name .. "\n"
    if size + #line <= MACRO_MAX then lines[#lines + 1] = line; size = size + #line end
  end
  local body = "/cleartarget\n"
  for i = #lines, 1, -1 do body = body .. lines[i] end
  if #lines == 0 then body = body .. "/run print(\"Waypath+: no quest mobs to target right now\")" end
  if body == lastBody then return end
  local idx = GetMacroIndexByName(MACRO)
  if idx and idx > 0 then
    if pcall(EditMacro, idx, MACRO, nil, body) then lastBody = body end
  else
    local ok, made = pcall(CreateMacro, MACRO, "INV_Misc_Spyglass_03", body, true)
    if ok and made then
      lastBody = body
      RG.Print("Made the " .. GOLD .. MACRO .. "|r macro: it targets the quest mobs you still need. Open /macro, Character Specific Macros, drag it to an action bar and bind a key.")
    elseif not toldFull then
      toldFull = true
      RG.Print("Couldn't make the " .. MACRO .. " macro: your character-specific macros are full. Delete one in /macro and it's made.")
    end
  end
end
RG.UpdateTargetMacro = updateMacro

local function refreshBar()
  if WaypathSpeedBar then WaypathSpeedBar:Hide() end   -- (the old quest bar, gone)
  targetSet = {}
  for _, t in ipairs(questTargets()) do targetSet[t.name] = t end
  if RG.Opt("targetMacro") and not (RG.IsAlt and RG.IsAlt()) then afterCombat("macro", updateMacro) end
end
RG.RefreshSpeedBar = refreshBar

local lastAlert = {}
local function nameplate(unit)
  if not RG.OptBesideQuestie("nameplateAlert", "nameplates") or (RG.IsAlt and RG.IsAlt()) then return end
  local name = RG.SafeName(unit)
  local t = name and targetSet[name]
  if not t or RG.SafeUnit(UnitIsDead, unit) then return end
  if lastAlert[name] and GetTime() - lastAlert[name] < 180 then return end
  lastAlert[name] = GetTime()
  RG.Print(GOLD .. "Quest mob nearby:|r " .. name .. (t.drop and (GREY .. " (drops " .. t.drop .. ")|r") or "") .. GREY .. (t.have and t.need and string.format("  (%d/%d)", t.have, t.need) or "") .. "  ·  press your WaypathTarget macro|r")
  if RG.Opt("sounds") and PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.MAP_PING or 3175) end
end

-- ===========================================================================
-- 3. Waypoint arrow (points at your map pin)
-- ===========================================================================
local lastAuto, lastPlaced, lastLabel
local ourPin, currentPin   -- (below: the pin's own helpers)
local spfLeads       -- (below: is Shortest Path Forever leading the way to our place now, or has it handed it back?)
-- A pin or a clear asked for in a fight or with the world map open waits to reach the game (RG.PinWaypoint, below).
-- deferredPin = { wp, quiet, game's-pin-shaped copy for the arrow }; deferredClear = true.
local deferredPin, deferredClear, deferredStand
-- What the arrow follows meanwhile: the waiting place, not the game's pin. The game's pin stayed on the step before,
-- and the arrow with it: at the Sepulcher with the map open, Return to Podrig's step card said Podrig and the arrow
-- "Fly from The Sepulcher to Undercity", back to the bat master it was taken from (seen in play, 2026-12-19).
-- Returns the pin (game's shape) and its label, or false while a clear waits, or nil when nothing waits.
local function waitingPin()
  if deferredClear then return false end
  local d = deferredPin
  if not d then return nil end
  if not d[3] then
    local wp = d[1]
    d[3] = { uiMapID = wp[1], position = CreateVector2D and CreateVector2D(wp[2] / 100, wp[3] / 100) or { x = wp[2] / 100, y = wp[3] / 100 } }
  end
  return d[3], d[1][4]
end
local function samePin(a, b) return a and b and a.map == b.map and math.abs(a.x - b.x) < 0.2 and math.abs(a.y - b.y) < 0.2 end
-- counts the pins placed: arriving lets go of the pin you reached a moment later, but not of one placed since (the
-- next step, pinned as soon as you'd picked up or handed in, often at the very same NPC)
local pinSerial = 0
local arrow
local function worldPos(mapID, pos)
  if not (C_Map and C_Map.GetWorldPosFromMapPos and mapID and pos) then return nil end
  local cont, wp = C_Map.GetWorldPosFromMapPos(mapID, pos)
  if not wp then return nil end
  return cont, wp.x, wp.y
end
-- The arrow: a dark disc with a gold ring, an arrow that turns smoothly and goes
-- green when you face your target (gold when close to it, red when it's behind
-- you), the destination's name, distance and time to get there, travel steps
-- when it's in another zone, and a check mark when you arrive.
local function lerp(a, b, t) return a + (b - a) * t end
local function angleColor(rel)
  -- rel: 0 = straight ahead, pi = behind. green when you face it, amber to the side, soft red behind
  local t = math.min(1, math.abs(rel) / math.pi)
  if t < 0.35 then local k = t / 0.35; return lerp(0.28, 1, k), lerp(0.9, 0.78, k), lerp(0.38, 0.30, k) end
  local k = (t - 0.35) / 0.65; return 1, lerp(0.78, 0.35, k), lerp(0.30, 0.35, k)
end
local function fmtTime(sec)
  if not sec or sec <= 0 or sec > 5999 then return nil end
  return string.format("%d:%02d", math.floor(sec / 60), math.floor(sec % 60))
end
-- Arrow size: 50% to 300%. Mouse wheel over the arrow, /wp arrowsize 150, or the Settings tab.
function RG.SetArrowScale(sc, quiet)
  sc = math.max(0.5, math.min(3, tonumber(sc) or 1))
  RG.db.arrowScale = sc
  if arrow then arrow:SetScale(sc) end
  if not quiet and RG.Notify then RG.Notify(string.format("Arrow size %d%%", math.floor(sc * 100 + 0.5))) end
  return sc
end
local function buildArrow()
  if arrow then return end
  arrow = CreateFrame("Frame", "WaypathArrow", UIParent)
  arrow:SetSize(110, 110); arrow:SetMovable(true); arrow:EnableMouse(true); arrow:RegisterForDrag("LeftButton"); arrow:SetClampedToScreen(true)
  arrow:SetScale(RG.db.arrowScale or 1)
  local pos = RG.db.arrowPos
  if pos then arrow:SetPoint(pos[1], UIParent, pos[1], pos[2], pos[3]) else arrow:SetPoint("TOP", UIParent, "TOP", 0, -150) end
  arrow:SetScript("OnDragStart", arrow.StartMoving)
  arrow:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); local p, _, _, x, y = self:GetPoint(); RG.db.arrowPos = { p, x, y } end)
  -- disc and ring
  arrow.glow = arrow:CreateTexture(nil, "ARTWORK"); arrow.glow:SetAlpha(0)   -- kept for old callers; the arrow has no disc or ring any more
  -- the arrow itself
  arrow.tex = arrow:CreateTexture(nil, "OVERLAY"); arrow.tex:SetSize(62, 62); arrow.tex:SetPoint("CENTER")
  arrow.tex:SetTexture("Interface\\Minimap\\MinimapArrow"); arrow.tex:SetVertexColor(GOLDC[1], GOLDC[2], GOLDC[3])
  -- 3D look: a pre-rendered solid arrow (tools/media/arrow3d.py), one sprite-sheet frame per heading,
  -- tinted like the flat arrow, with a highlight added on top
  arrow.sheet = arrow:CreateTexture(nil, "OVERLAY"); arrow.sheet:SetSize(100, 100); arrow.sheet:SetPoint("CENTER", 0, 0)
  arrow.sheet:SetTexture("Interface\\AddOns\\Waypath\\Media\\Arrow3D")
  arrow.spec = arrow:CreateTexture(nil, "OVERLAY", nil, 2); arrow.spec:SetSize(100, 100); arrow.spec:SetPoint("CENTER", 0, 0)
  arrow.spec:SetTexture("Interface\\AddOns\\Waypath\\Media\\Arrow3DSpec"); arrow.spec:SetBlendMode("ADD")
  -- the next frame, blended in by the fraction between two headings, so turning is continuous
  arrow.sheet2 = arrow:CreateTexture(nil, "OVERLAY", nil, 1); arrow.sheet2:SetSize(100, 100); arrow.sheet2:SetPoint("CENTER", 0, 0)
  arrow.sheet2:SetTexture("Interface\\AddOns\\Waypath\\Media\\Arrow3D")
  arrow.spec2 = arrow:CreateTexture(nil, "OVERLAY", nil, 3); arrow.spec2:SetSize(100, 100); arrow.spec2:SetPoint("CENTER", 0, 0)
  arrow.spec2:SetTexture("Interface\\AddOns\\Waypath\\Media\\Arrow3DSpec"); arrow.spec2:SetBlendMode("ADD")
  arrow.check = arrow:CreateTexture(nil, "OVERLAY"); arrow.check:SetSize(44, 44); arrow.check:SetPoint("CENTER")
  arrow.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready"); arrow.check:Hide()
  -- text: destination above, distance and time below, travel hint under that
  arrow.label = arrow:CreateFontString(nil, "OVERLAY"); RG.Font(arrow.label, "semibold", 13); arrow.label:SetPoint("BOTTOM", arrow, "TOP", 0, 2); arrow.label:SetShadowColor(0, 0, 0, 0.9); arrow.label:SetShadowOffset(1, -1)
  arrow.label:SetTextColor(GOLDC[1], GOLDC[2], GOLDC[3]); arrow.label:SetWidth(260); arrow.label:SetWordWrap(false)
  arrow.dist = arrow:CreateFontString(nil, "OVERLAY"); RG.Font(arrow.dist, "medium", 16); arrow.dist:SetPoint("TOP", arrow, "BOTTOM", 0, 2); arrow.dist:SetShadowColor(0, 0, 0, 0.9); arrow.dist:SetShadowOffset(1, -1)
  arrow.hint = arrow:CreateFontString(nil, "OVERLAY"); RG.Font(arrow.hint, "regular", 11); arrow.hint:SetPoint("TOP", arrow.dist, "BOTTOM", 0, -2)
  arrow.hint:SetTextColor(0.78, 0.82, 0.85); arrow.hint:SetShadowColor(0, 0, 0, 0.9); arrow.hint:SetShadowOffset(1, -1); arrow.hint:SetWidth(260); arrow.hint:SetWordWrap(true)
  -- right-click or double-click to turn it off; mouse wheel to resize
  local lastUp = 0
  arrow:SetScript("OnDragStart", function(self) self.dragged = true; self:StartMoving() end)
  arrow:SetScript("OnMouseDown", function(self) self.dragged = false end)
  arrow:SetScript("OnMouseUp", function(self, btn)
    if btn == "LeftButton" and not self.dragged and IsShiftKeyDown and IsShiftKeyDown() and RG.SmartNext then RG.SmartNext(); return end   -- Shift-click: on to the next stop
    if btn == "RightButton" then RG.ArrowOff(); return end
    local now = GetTime()
    if now - lastUp < 0.35 then lastUp = 0; RG.ArrowOff() else lastUp = now end
  end)
  arrow:EnableMouseWheel(true)
  arrow:SetScript("OnMouseWheel", function(self, delta)
    RG.SetArrowScale((RG.db.arrowScale or 1) + delta * 0.1, true)
  end)
  arrow:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText("Waypoint arrow", GOLDC[1], GOLDC[2], GOLDC[3])
    GameTooltip:AddLine("Green: you're facing it. Red: it's behind you.", 1, 1, 1, true)
    GameTooltip:AddLine("Drag: move  ·  Mouse wheel: resize (or /wp arrowsize 150)", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("Shift-click: on to the next stop", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("Double-click or right-click: turn it off", 0.7, 0.7, 0.7)
    if not (RG.SPFInstalled() or RG.PathlabInstalled()) then GameTooltip:AddLine("Tip: with Shortest Path Forever or PathLab installed, you get planned routes around walls and mountains.", 0.9, 0.75, 0.35, true) end
    GameTooltip:Show()
  end)
  arrow:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- a quick pulse whenever the target changes
  arrow.pulse = 0
  local shown, lastKey, arrivedAt, arrivedSerial = 0, nil, nil, nil
  local doneKey   -- the pin you already arrived at: standing there again is not a new arrival
  local acc = 0
  -- The game knows the next leg of a quest's way (a door, a cave mouth, a stair). When it gives one that isn't the
  -- pin itself, the arrow leads there first (straight away: it's the way in), then on to the pin.
  local legQuest = {}
  local function questOf(wp, key)
    local qid = legQuest[key]
    if qid == nil then
      qid = false
      for _, q in ipairs(RG.MyQuests and RG.MyQuests() or {}) do
        if q.id and q.wp and samePin({ map = wp.uiMapID, x = wp.position.x * 100, y = wp.position.y * 100 }, { map = q.wp[1], x = q.wp[2], y = q.wp[3] }) then qid = q.id; break end
      end
      legQuest[key] = qid
    end
    return qid or nil
  end
  -- (where the leg is doesn't change from one moment to the next: asked of the game twice a second, per pin)
  local legKey, legAt, legC, legX, legY = nil, -99, nil, nil, nil
  local function gameLeg(wp, key, cont, px, py, d, tx, ty)
    if not (C_QuestLog and C_QuestLog.GetNextWaypoint) then return end
    local now = GetTime and GetTime() or 0
    if legKey ~= key or now - legAt >= 0.5 or now < legAt then
      legKey, legAt, legC, legX, legY = key, now, nil, nil, nil
      local qid = questOf(wp, key)
      if qid then
        local ok, m, x, y = pcall(C_QuestLog.GetNextWaypoint, qid)
        if ok and m and x and y and not (RG.IsSecret and (RG.IsSecret(x) or RG.IsSecret(m))) then
          legC, legX, legY = worldPos(m, CreateVector2D and CreateVector2D(x, y) or { x = x, y = y })
        end
      end
    end
    local c, lx, ly = legC, legX, legY
    if not (c and c == cont) then return end
    local dl = math.sqrt((lx - px) ^ 2 + (ly - py) ^ 2)
    if dl < 12 or dl > d + 150 then return end
    -- (the leg is the pin itself, or you're already past it: no detour)
    if tx and math.sqrt((lx - tx) ^ 2 + (ly - ty) ^ 2) < 20 then return end
    -- on the way to the pin (nearer than it, roughly the same direction): take it straight away. Otherwise it may be
    -- leading to another part of the quest, so only when you're blocked.
    local onWay = false
    if tx and d > 0 and dl < d then
      local cos = ((lx - px) * (tx - px) + (ly - py) * (ty - py)) / (dl * d)
      onWay = cos > 0.35
    end
    return lx - px, ly - py, "The way in: the game's next leg of this quest", onWay
  end
  -- a quest's note about where up or down it is ("at the top of the tower, up the ramp"; QuestNotes.lua)
  local function whereNote(wp, key)
    local qid = questOf(wp, key)
    local n = qid and RG.QNOTE and RG.QNOTE[qid]
    return n and n.w
  end
  -- what the slower pass keeps from one pin to the next, and the words it last made
  local pinMap, pinC, pinX, pinY
  local distYd, distSecs, distText = nil, nil, ""
  local function setText(fs, text) if fs:GetText() ~= text then fs:SetText(text) end end
  local FR, COLS3, CELL3, SHEET3 = 64, 8, 256, 2048
  local function uv(idx)
    local col = idx % COLS3; local row = (idx - col) / COLS3
    return col * CELL3 / SHEET3, (col + 1) * CELL3 / SHEET3, row * CELL3 / SHEET3, (row + 1) * CELL3 / SHEET3
  end
  -- (every frame: only touches the textures when the heading, colour or 3D setting changed since the last one)
  local s3on, s3rot, s3r, s3g, s3b
  local function sync3d(self)
    local on = RG.db.arrow3d ~= false and self.tex:IsShown()
    local r, g, b
    if on then r, g, b = self.tex:GetVertexColor() end
    if on == s3on and (not on or (self.rot == s3rot and r == s3r and g == s3g and b == s3b)) then return end
    if on ~= s3on then
      self.tex:SetAlpha(on and 0 or 1)
      self.sheet:SetShown(on); self.spec:SetShown(on); self.sheet2:SetShown(on); self.spec2:SetShown(on)
    end
    s3on, s3rot, s3r, s3g, s3b = on, self.rot, r, g, b
    if not on then return end
    -- two neighbouring frames, weighted by where the heading falls between them
    local pos = ((self.rot or 0) % (2 * math.pi)) / (2 * math.pi) * FR
    local i0 = math.floor(pos); local f = pos - i0
    i0 = i0 % FR
    local i1 = (i0 + 1) % FR
    local l, rr, t, bt = uv(i0)
    self.sheet:SetTexCoord(l, rr, t, bt); self.spec:SetTexCoord(l, rr, t, bt)
    l, rr, t, bt = uv(i1)
    self.sheet2:SetTexCoord(l, rr, t, bt); self.spec2:SetTexCoord(l, rr, t, bt)
    self.sheet:SetVertexColor(r or 1, g or 1, b or 1); self.sheet2:SetVertexColor(r or 1, g or 1, b or 1)
    self.sheet:SetAlpha(1); self.sheet2:SetAlpha(f)
    self.spec:SetAlpha(1 - f); self.spec2:SetAlpha(f)
  end
  arrow:SetScript("OnUpdate", function(self, dt)
    sync3d(self)
    if self.pulse > 0 then self.pulse = math.max(0, self.pulse - dt * 2.5); local k = 1 + 0.18 * self.pulse; local z = 100 * k; self.sheet:SetSize(z, z); self.spec:SetSize(z, z); self.sheet2:SetSize(z, z); self.spec2:SetSize(z, z) end
    if arrivedAt then
      local t = GetTime() - arrivedAt
      self:SetAlpha(math.max(0, 1 - math.max(0, t - 1.2) * 2))
      if t > 1.7 then
        arrivedAt = nil; self.check:Hide(); self.tex:Show(); self:SetAlpha(1)
        -- (a pin placed since you arrived is the next step's: it stays, and so does the arrow)
        if arrivedSerial == pinSerial then
          if not (InCombatLockdown and InCombatLockdown()) and not (RG.MapOpen and RG.MapOpen()) and C_Map.ClearUserWaypoint then C_Map.ClearUserWaypoint() end
          self:Hide()
          -- (and the guide may put it back: while that step isn't done it's still where to go, a steady "You're
          -- here" while you stand there)
          lastAuto = nil
        end
      end
      return
    end
    -- every frame: ease towards the heading found by the slower pass below, so turning follows the display's frame rate
    if rawget(self, "wang") then
      local f = GetPlayerFacing and GetPlayerFacing()
      if f and not (RG.IsSecret and RG.IsSecret(f)) then
        local tg = self.wang - f
        local df = (tg - shown + math.pi) % (2 * math.pi) - math.pi
        shown = shown + df * (1 - math.exp(-dt * 20))
        self.tex:SetRotation(shown); self.rot = shown
      end
    end
    -- (ten times a second: where you are, how far it is, what to say. Nothing is handed to the game that hasn't
    -- changed, and nothing is built to be thrown away: this made a string and three tables twenty times a second)
    acc = acc + dt; if acc < 0.1 then return end
    local step = acc; acc = 0
    local wp, waitLabel = waitingPin()
    if wp == false then self.wang = nil; self:Hide(); return end   -- (a clear waits: the arrow is off already)
    -- Shortest Path Forever leading the way to our place: the game's pin is its next bend, and its arrow is the one on
    -- screen (near the place it hands it back: then the pin is ours, or waits for the fight to end)
    if not wp and spfLeads and spfLeads() then self.wang = nil; self:Hide(); return end
    if not wp then wp, waitLabel = waitingPin() end
    if not wp then wp = C_Map.GetUserWaypoint and C_Map.GetUserWaypoint() end
    local mapID = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local ppos = mapID and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(mapID, "player")
    -- some maps (a new zone, a small sub-area) give no position: ask the pin's own map, then the maps above yours
    if not ppos and wp and C_Map.GetPlayerMapPosition then
      local tries, seen = { wp.uiMapID }, {}
      local m = mapID
      for _ = 1, 5 do
        if not (m and C_Map.GetMapInfo) then break end
        local info = C_Map.GetMapInfo(m); m = info and info.parentMapID
        if m and m > 0 then tries[#tries + 1] = m end
      end
      for _, tm in ipairs(tries) do
        if tm and not seen[tm] then
          seen[tm] = true
          local pp = C_Map.GetPlayerMapPosition(tm, "player")
          if pp then mapID, ppos = tm, pp; break end
        end
      end
    end
    local facing = GetPlayerFacing and GetPlayerFacing()
    if RG.IsSecret and RG.IsSecret(facing) then facing = nil end
    -- no heading for a moment (mounted turns, cutscenes): keep the last one rather than losing the arrow
    if facing then self.lastFacing = facing else facing = self.lastFacing end
    if not (wp and ppos and facing) then self.wang = nil; self:Hide(); return end
    local wm, wx, wy = wp.uiMapID, wp.position.x, wp.position.y
    -- (the pin as a number: its map and its place to a thousandth of the map)
    local key = wm * 1e8 + math.floor(wx * 1000) * 1e4 + math.floor(wy * 1000)
    if key ~= lastKey then lastKey = key; self.pulse = 1; pinMap, pinC = nil, nil end
    local label = waitLabel or lastPlaced and wm == lastPlaced.map and math.abs(wx * 100 - lastPlaced.x) < 0.2 and math.abs(wy * 100 - lastPlaced.y) < 0.2 and lastLabel or nil
    if not label and C_Map.GetMapInfo then
      -- (the map's name, asked once per pin)
      if pinMap == nil then local info = C_Map.GetMapInfo(wm); pinMap = info and info.name or false end
      label = pinMap or nil
    end
    setText(self.label, label or "")
    local c1, px, py = worldPos(mapID, ppos)
    -- (where the pin is in the world, worked out once per pin)
    if not pinC then pinC, pinX, pinY = worldPos(wm, wp.position) end
    local c2, tx, ty = pinC, pinX, pinY
    local entHint
    local labX, labY, labLeft, labEnds, labHint
    -- in a capital, and the way there starts with a mage's portal: lead to the bank, where mages open them
    local bank, bankText
    if wm ~= mapID and RG.PortalBank and C_Map.GetMapInfo then
      if pinMap == nil then local info = C_Map.GetMapInfo(wm); pinMap = info and info.name or false end
      if pinMap then bank, bankText = RG.PortalBank(pinMap) end
      if bank and bank.map ~= c1 then bank = nil end
    end
    if bank then c2, tx, ty = bank.map, bank.x, bank.y end
    if not (c1 and c2 and c1 == c2) and RG.DungeonEntrance then
      -- the target is inside a dungeon: lead to its door on the outside map
      local ent = RG.DungeonEntrance(wp.uiMapID)
      if ent then
        local ec, ex, ey = worldPos(ent.map, CreateVector2D and CreateVector2D(ent.x, ent.y) or { x = ent.x, y = ent.y })
        if ec and ec == c1 then c2, tx, ty = ec, ex, ey; entHint = "Dungeon entrance: " .. ent.name end
      end
    end
    -- PathLab picked for the walking directions (PathLab.lua): the way along its route
    if bank then RG.PathlabEnd()
    elseif RG.PathAddon() == "pathlab" then
      local p = self.lab or {}
      self.lab = p
      p.key, p.serial, p.map, p.x, p.y, p.label = key, pinSerial, wm, wx, wy, label
      p.ours = waitLabel ~= nil or ourPin(currentPin())
      p.c, p.wx, p.wy, p.pc, p.px, p.py = pinC, pinX, pinY, c1, px, py
      p.d = c1 and c1 == c2 and math.sqrt((tx - px) ^ 2 + (ty - py) ^ 2) or nil
      p.area = RG.ObjectiveArea and RG.ObjectiveArea(wm, wx * 100, wy * 100) or nil
      local ok, a, b, left, ends, h = pcall(RG.PathlabLead, p)
      if ok then labX, labY, labLeft, labEnds, labHint = a, b, left, ends, h
      elseif RG.RecordError and not self.labErr then self.labErr = true; RG.RecordError("PathLab: " .. tostring(a)) end
    end
    if labX and not (c1 and c2 and c1 == c2) then
      -- another continent: PathLab's walk to the boat, the zeppelin or the flight master
      self.check:Hide(); self.tex:Show()
      self.wang = math.atan2(labY, labX)
      self.tex:SetVertexColor(angleColor((self.wang - facing + math.pi) % (2 * math.pi) - math.pi))
      distYd = nil
      setText(self.dist, string.format("%d yd", math.floor(labLeft))); setText(self.hint, labHint or "")
      return
    end
    if not (c1 and c2 and c1 == c2) then
      self.wang = nil
      -- another continent: point the way with travel steps instead
      self.tex:SetVertexColor(0.6, 0.6, 0.6); setText(self.dist, GREY .. "another continent|r")
      if pinMap == nil then local info = C_Map.GetMapInfo and C_Map.GetMapInfo(wm); pinMap = info and info.name or false end
      local legs = pinMap and RG.TravelPlan and RG.TravelPlan(pinMap)
      setText(self.hint, legs and legs[1] and ("Next: " .. legs[1].text) or "")
      return
    end
    local dx, dy = tx - px, ty - py -- x = north, y = west
    local d = math.sqrt(dx * dx + dy * dy)
    if bank and d < 25 then
      -- (not "arrived": the place itself is still a portal away, and its pin stays)
      self.wang = nil; self.tex:Hide(); self.check:Show()
      setText(self.dist, GREEN .. "At the bank|r"); setText(self.hint, bankText)
      return
    end
    -- a hunting area (kill or loot objective): once you're in it, the arrow says so and waits instead of
    -- steering you to one exact spot; the guide moves on to the next area when this one is done
    local area = not bank and RG.ObjectiveArea and RG.ObjectiveArea(wp.uiMapID, wp.position.x * 100, wp.position.y * 100)
    if area and d < area then
      self.tex:Hide(); self.check:Show(); self.wang = nil
      setText(self.dist, GREEN .. "In the area|r"); setText(self.hint, GREY .. (label or "") .. "|r")
      return
    elseif not arrivedAt then self.check:Hide(); self.tex:Show() end
    if doneKey and (doneKey ~= key or d > 25) then doneKey = nil end
    -- (under the place or over it, by PathLab's floors: not there yet)
    local under = labX and labEnds and labLeft > 40
    if d < 10 and doneKey == key and not under then
      -- still at the pin you reached (the guide put it back because the hand-in or pickup isn't done yet):
      -- a steady check, no new "arrive", no sound, no clearing and re-placing the pin every few seconds
      self.wang = nil; self.tex:Hide(); self.check:Show()
      setText(self.dist, GREEN .. "You're here|r"); setText(self.hint, GREY .. (label or "") .. "|r")
      return
    end
    if d < 10 and not under then
      arrivedAt = GetTime(); doneKey = key; arrivedSerial = pinSerial
      if RG.OnArrive then pcall(RG.OnArrive, label) end
      self.tex:Hide(); self.check:Show()
      self.dist:SetText(GREEN .. "Arrived|r"); self.hint:SetText("")
      if RG.Opt("sounds") and PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.READY_CHECK or 8960) end
      return
    end
    -- the game's next leg of the quest (a door, a cave mouth, a stair) comes first; then learned paths when you
    -- are not getting closer, or are going round in circles near a target above or below you
    local pathHint
    local okg, gx, gy, gh, onWay
    if not bank and not labX then okg, gx, gy, gh, onWay = pcall(gameLeg, wp, key, c1, px, py, d, tx, ty) end
    if not okg then gx = nil end
    local okw, wx2, wy2, wh
    if not labX and not (gx and onWay) and RG.WalkLead then okw, wx2, wy2, wh = pcall(RG.WalkLead, c1, px, py, tx, ty, mapID) end
    if labX then dx, dy = labX, labY; pathHint = labHint
    elseif gx and onWay then dx, dy = gx, gy; pathHint = gh
    elseif okw and wx2 then dx, dy = wx2, wy2; pathHint = wh
    elseif RG.PathTick and not bank then
      local ok, ox, oy, h, stuck = pcall(RG.PathTick, c1, px, py, tx, ty, d, GetUnitSpeed and GetUnitSpeed("player") or 0, step, key)
      if ok then
        if ox then dx, dy = ox, oy end
        pathHint = h
        if stuck and not ox then
          if gx then dx, dy = gx, gy; pathHint = gh
          elseif not (RG.SPFInstalled() or RG.PathlabInstalled()) then pathHint = (h or "Blocked?") .. "  (Shortest Path Forever or PathLab plans around this)" end
        end
      end
    end
    -- close by: the quest's own note on where up or down it is
    if d < 150 and not bank and (not pathHint or pathHint:find("^Above or below")) then
      local okw, w = pcall(whereNote, wp, key)
      if okw and w then pathHint = (pathHint and (pathHint .. ". ") or "") .. w end
    end
    -- smooth turning
    self.wang = math.atan2(dy, dx)
    local target = self.wang - facing
    local rel = (target + math.pi) % (2 * math.pi) - math.pi
    self.tex:SetVertexColor(angleColor(rel))
    -- distance and time to arrive at your current speed
    local speed = GetUnitSpeed and GetUnitSpeed("player") or 0
    if RG.IsSecret and RG.IsSecret(speed) then speed = 0 end
    -- (the words are made again only when the yards or the seconds they show have changed)
    local yd, secs = math.floor(d), speed > 0.5 and math.floor(d / speed) or -1
    if secs > 5999 then secs = -1 end
    if yd ~= distYd or secs ~= distSecs then
      distYd, distSecs = yd, secs
      local eta = secs >= 0 and fmtTime(math.max(secs, 0.5)) or nil
      distText = string.format("%d yd", yd) .. (eta and (GREY .. "  ·  " .. eta .. "|r") or "")
    end
    setText(self.dist, distText)
    -- in another zone: the first travel step
    local hint, cast = bankText or "", false
    if not bank and wm ~= mapID and d > 600 and RG.TravelPlan and C_Map.GetMapInfo then
      if pinMap == nil then local info = C_Map.GetMapInfo(wm); pinMap = info and info.name or false end
      local legs = pinMap and RG.TravelPlan(pinMap)
      if legs and legs[1] and legs[1].how ~= "walk" then hint = "Fastest: " .. legs[1].text; cast = legs[1].how == "teleport" end
    end
    if pathHint and not bank and not cast then hint = pathHint end   -- (a portal to ask for: said, whatever the walk's hint is)
    if entHint and hint == "" then hint = entHint end
    if hint == "" and math.abs(rel) > 2.6 then hint = "It's behind you" end
    setText(self.hint, hint)
  end)
  -- Edit Mode / /wp move shows it with the other pop-ups (it keeps its own saved place)
  if RG.RegisterMover then
    RG.RegisterMover(arrow, "arrow", "Waypoint arrow", nil, function(f, was)
      if was then return end
      f.__mvUpd = f:GetScript("OnUpdate"); f:SetScript("OnUpdate", nil)
      f.check:Hide(); f.tex:Show(); f.label:SetText("Next stop"); f.dist:SetText("120 yd"); f.hint:SetText("")
    end, {
      done = function(f) if f.__mvUpd then f:SetScript("OnUpdate", f.__mvUpd); f.__mvUpd = nil end end,
      own = {
        apply = function(f)
          local p = RG.db.arrowPos
          f:ClearAllPoints()
          if p then f:SetPoint(p[1], UIParent, p[1], p[2], p[3]) else f:SetPoint("TOP", UIParent, "TOP", 0, -150) end
        end,
        save = function(f) local p, _, _, x, y = f:GetPoint(); RG.db.arrowPos = { p, x, y } end,
        reset = function() RG.db.arrowPos = nil end,
      } })
  end
end
-- (Edit Mode / /wp move: made, hidden, so it can be placed before the first waypoint)
if RG.RegisterMoverMaker then RG.RegisterMoverMaker(function() if RG.db and not arrow then buildArrow(); arrow:Hide() end end) end
-- Shortest Path Forever (a separate add-on with a baked walking map of the whole world) plans routes
-- around mountains, walls and cave mouths. When it is installed it takes over the directions for the
-- pin Waypath+ places, and its arrow is shown instead of ours. Unless PathLab or Waypath+ itself is picked for that
-- (RG.PathAddon, PathLab.lua): then no place of ours goes to it, and a journey it starts to our pin by itself is ended
-- (nearHere, below: every place is one for our own arrow).
local function spfApi()
  local api = ShortestPathForever and ShortestPathForever.API
  if api and type(api.Navigate) == "function" then return api end
end
function RG.SPFInstalled() return ShortestPathForever ~= nil and type(ShortestPathForever.API) == "table" end
local function spfOwned(api)
  if not (api and api.CurrentStop) then return false end
  local ok, cur = pcall(api.CurrentStop, "Waypath+")
  return ok and cur ~= nil
end
local spfAdopted, spfEnd   -- (below, after the pin's own helpers)
local function spfActive()
  local api = spfApi()
  return spfOwned(api) or spfAdopted(api)
end
local refreshArrow
local spfStandDown   -- (below, after the pin's own helpers)
function RG.RefreshArrow() if refreshArrow then refreshArrow() end end
refreshArrow = function()
  -- (the way back to your body after dying shows even with the arrow switched off; the setting itself isn't touched)
  local corpseRun = RG.CorpseRun and RG.CorpseRun()
  if not RG.Opt("arrow") and not corpseRun and spfStandDown then spfStandDown(); RG.PathlabEnd() end
  if not (RG.Opt("arrow") or corpseRun) or (RG.IsAlt and RG.IsAlt() and not (RG.AltGuideActive and RG.AltGuideActive())) then if arrow then arrow:Hide() end return end
  -- (a pin waiting for the fight to end or the map to close: the arrow shows it already; a waiting clear: it's off)
  local waiting = waitingPin()
  local has = waiting or (waiting == nil and C_Map and C_Map.HasUserWaypoint and C_Map.HasUserWaypoint())
  if has and not waiting and spfLeads() then if arrow then arrow:Hide() end return end
  if has then buildArrow(); arrow:Show() elseif arrow then arrow:Hide() end
end
-- ---------------------------------------------------------------------------
-- Route waypoints (Waypoints.lua: { uiMapID, x, y, label })
-- ---------------------------------------------------------------------------
RG.PIN = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:13:13|t "
function RG.StepWaypoint(entry, i)
  local gw = entry and RG.STEP_WP and RG.STEP_WP[entry.zone .. "|" .. entry.from]
  if gw and gw[i] then return gw[i] end
  local W = RG.WAYPOINTS
  local key = entry and (entry.zone .. "|" .. entry.from)
  local list = W and key and W.steps[key]
  local orig = key and RG.STEP_ORIG and RG.STEP_ORIG[key]
  return list and list[(orig and orig[i]) or i]
end
function RG.WaypointForText(text)
  local W = RG.WAYPOINTS
  if not (W and text) then return nil end
  for name, wp in pairs(W.givers) do if text:find(name, 1, true) then return wp end end
end
function RG.CampWaypoint(step)
  local W = RG.WAYPOINTS
  if not (W and RG.CAMP_PLAN) then return nil end
  for i, s in ipairs(RG.CAMP_PLAN) do if s == step then return W.camp[i] end end
end
function currentPin()
  local wp = C_Map and C_Map.GetUserWaypoint and C_Map.GetUserWaypoint()
  return wp and { map = wp.uiMapID, x = wp.position.x * 100, y = wp.position.y * 100 }
end
-- Where Waypath+ last put the pin. Kept in the saved variables too: the game keeps the pin itself across a /reload, and
-- with this forgotten the pin looked like one you'd placed, which the guide then left alone until you reached it.
local function placed()
  if not lastPlaced and RG.db and RG.db.lastPin then
    local p = RG.db.lastPin
    lastPlaced, lastLabel = { map = p[1], x = p[2], y = p[3] }, p[4]
  end
  return lastPlaced
end
-- Shortest Path Forever also plans a journey of its own, under nobody's name, to any map pin that appears (its "map pin
-- routes", on by default), ours too: a place we'd kept for our own arrow it then guided anyway, and moved the pin to its
-- route's next bend. Our arrow took that bend, a few yards off, for the place: "Arrived", the pin cleared, the guide put
-- it back, and round again every three seconds, standing still (seen in play, Undercity, 2026-12-30). A journey of no
-- owner's to the place we pinned is that one. (Looked at
-- twice a second at most, or when the pin moves: reading its journey copies it. now: look this moment, wherever the pin is.)
local adoptAt, adoptPin, adoptX, adoptY, adoptIs = -99, nil, nil, nil, false
spfAdopted = function(api, now)
  local lp = placed()
  if not (lp and api and api.Journey) then return false end
  local t = GetTime and GetTime() or 0
  local cur = C_Map and C_Map.GetUserWaypoint and C_Map.GetUserWaypoint()
  local cx, cy = cur and cur.position.x * 100, cur and cur.position.y * 100
  if not now then
    if cur and cur.uiMapID == lp.map and math.abs(cx - lp.x) < 0.2 and math.abs(cy - lp.y) < 0.2 then return false end
    if adoptPin == lp and adoptX == cx and adoptY == cy and t >= adoptAt and t - adoptAt < 0.5 then return adoptIs end
  end
  adoptAt, adoptPin, adoptX, adoptY, adoptIs = t, lp, cx, cy, false
  local ok, j = pcall(api.Journey)
  local g = ok and type(j) == "table" and j.owner == nil and j.goal
  if g and g.map and g.x and g.y then
    -- (its place can be on another map than the one we pinned on: compared in the world, in yards)
    local c, x, y = toWorld(g.map, g.x * 100, g.y * 100)
    local c2, x2, y2 = toWorld(lp.map, lp.x, lp.y)
    adoptIs = c ~= nil and c == c2 and x ~= nil and x2 ~= nil and (x - x2) ^ 2 + (y - y2) ^ 2 < 25
  end
  return adoptIs
end
-- End its guide to our place, whichever way it began. One of no owner's can't be cancelled by name: asked for the same
-- place under ours, SPF hands it over as it is, and then it can. The game's pin is left on, or put back on, our place.
spfEnd = function(api)
  if not (api and api.Cancel) then return end
  if not spfOwned(api) then
    if not (api.Navigate and spfAdopted(api, true)) then return end
    local lp = placed()
    pcall(api.Navigate, "Waypath+", lp.map, lp.x / 100, lp.y / 100, lastLabel or "Waypoint")
  end
  pcall(api.Cancel, "Waypath+")
  adoptAt = -99
end
-- Is the pin on the map (cur) Waypath+'s own? One it placed and nothing has moved. Or, while Shortest Path Forever
-- guides a pin we handed it, wherever the game's pin is now: it moves the game's pin along its own route (to the next
-- bend, with its "marker follows the arrow" on), so the pin isn't where we put it, and that isn't you choosing a place.
-- Read as yours, it stopped the arrow following the guide: every step after the first stayed on the one before.
-- (A place you choose in Shortest Path Forever itself ends our journey there, and is yours.)
function ourPin(cur)
  local lp = placed()
  if cur and lp and samePin(cur, lp) then return true end
  return spfActive()
end
-- Where the arrow is headed: the game's pin, or the place we handed Shortest Path Forever while it moves that pin about.
local function headed()
  -- (a pin still waiting for the fight to end or the map to close is where the arrow already points; a waiting clear: nowhere)
  if deferredClear then return nil end
  local d = deferredPin
  if d then
    if not d[4] then d[4] = { map = d[1][1], x = d[1][2], y = d[1][3] } end
    return d[4]
  end
  if spfActive() and placed() then return lastPlaced end
  return currentPin()
end
-- The game's map code reacts to a new pin by running protected calls; if that is triggered from our
-- (insecure) code in combat it gets blocked. So pins and clears wait until combat ends.
-- And until the world map (or the zone map) is closed: while it's open, its pin code listens for the pin changing
-- (USER_WAYPOINT_UPDATED, WaypointLocationDataProvider) and runs at once inside our call. The pins it takes from its
-- pools then carry our taint, and from then on every fight that opens or redraws the map is blocked from
-- SetPassThroughButtons, blamed on Waypath+ ("/wp errors": hundreds a session, 2026-12-06). With the map closed nothing
-- of the map's runs.
-- We never "super-track" the pin: the game answers that at once by rebuilding its objective tracker, and doing that
-- from add-on code taints the tracker (the "Waypath has been blocked from an action only available to the Blizzard
-- UI" pop-up at login, and "Auras cannot be accessed when secret" errors). Our own arrow doesn't need it.
-- (deferredPin, deferredClear and deferredStand are declared with the arrow, above: it follows a waiting pin)
local function inCombat() return InCombatLockdown and InCombatLockdown() end
local function mapOpen()
  for _, m in ipairs({ WorldMapFrame, BattlefieldMapFrame }) do
    if m and m.IsShown and m:IsShown() then return true end
  end
  return false
end
RG.MapOpen = mapOpen
local combatWatch = CreateFrame("Frame")
combatWatch:RegisterEvent("PLAYER_REGEN_ENABLED")
local watchMap
local function applyDeferred()
  if inCombat() then return end   -- (PLAYER_REGEN_ENABLED comes back here)
  if mapOpen() then if deferredPin or deferredClear or deferredStand then watchMap() end return end
  combatWatch:SetScript("OnUpdate", nil)
  if deferredClear then deferredClear = nil; deferredPin = nil; RG.ClearWaypoint() end
  if deferredPin then local d = deferredPin; deferredPin = nil; RG.PinWaypoint(d[1], d[2]) end
  if deferredStand then deferredStand = nil; refreshArrow() end   -- (the arrow still off: Shortest Path Forever's guide ends now)
end
combatWatch:SetScript("OnEvent", applyDeferred)
-- (the map closing has no event: looked at four times a second, only while something waits for it)
function watchMap()
  local acc = 0
  combatWatch:SetScript("OnUpdate", function(_, dt)
    acc = acc + (dt or 0)
    if acc < 0.25 then return end
    acc = 0
    if not deferredPin and not deferredClear and not deferredStand then combatWatch:SetScript("OnUpdate", nil) return end
    applyDeferred()
  end)
end
-- The arrow is switched off while Shortest Path Forever guides the pin we handed it: its guide ends too. Its arrow is
-- the one on screen then, and on a teleport leg its "Cast Teleport: Thunder Bluff" prompt, neither of which the Arrow
-- switch reached: only a right-click on our own arrow ended its guide (seen in play, Winterspring, 2026-12-09). The
-- place is kept, so the switch turned back on hands it over again (RG.ToggleArrow). Like a pin, it waits for the
-- fight to end and the map to close: ending its guide moves the game's pin.
local stoodDown
spfStandDown = function()
  local api = spfApi()
  if not (api and api.Cancel and spfActive()) then return end
  if inCombat() then deferredStand = true; return end
  if mapOpen() then deferredStand = true; watchMap(); return end
  local lp = placed()
  spfEnd(api)
  -- (its guide ending puts back the pin it found, ours, or leaves none: on a teleport leg it had taken the pin off)
  stoodDown = lp and { wp = { lp.map, lp.x, lp.y, lastLabel or "Waypoint" }, pinLeft = currentPin() ~= nil } or nil
end
-- A place on your own map within this many yards (straight line) isn't handed to Shortest Path Forever: our own arrow
-- points there. Where walkways stack (the Undercity's canals under its rings) SPF can't tell which one you or the place
-- are on (the game gives no height), and sent you round the city to an NPC you were standing beside. Nor is a place in
-- the city you're in, where it's one built in layers and Waypath+ has its floors (Walk.lua's city routes): our arrow
-- leads the whole way there.
-- Nor is a place whose way there starts with a mage's portal, while you're in a capital: SPF has to start a portal
-- somewhere, so it walked you across the Undercity to the Magic Quarter, where nothing stands (seen in play,
-- 2026-12-23). Our arrow leads to the bank and says to ask in chat; out of the capital, portalWatch hands the place
-- over.
local SPF_NEAR = 100
local portalWait   -- the place kept back from SPF for a portal
local portalWatch = CreateFrame("Frame")
portalWatch:Hide()
local function nearHere(wp)
  if RG.PathAddon() ~= "spf" then return true end
  if RG.PortalLeg and RG.PortalLeg(wp[1]) then return true end
  local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  if not here or here ~= wp[1] then return false end
  if RG.CITY_WALK and RG.CITY_WALK[here] and RG.Opt("walkRoutes") then return true end
  local c, px, py = playerWorld()
  local c2, x, y = wpWorld(wp)
  return c ~= nil and c == c2 and px ~= nil and x ~= nil and ((x - px) ^ 2 + (y - py) ^ 2) <= SPF_NEAR * SPF_NEAR
end
local handing = false   -- (a pin is being placed: its own events don't ask for it again)
function RG.PinWaypoint(wp, quiet)
  if not (wp and C_Map and C_Map.SetUserWaypoint and UiMapPoint) then RG.Print("This client doesn't support map pins.") return end
  -- (waiting, the arrow points there already: refreshArrow shows it, though the game's pin is the old one or none)
  if inCombat() then
    deferredPin = { wp, quiet }; deferredClear = nil
    if not quiet then RG.Notify("Pin for " .. wp[4] .. " is set as soon as combat ends") end
    refreshArrow()
    return
  end
  if mapOpen() then
    deferredPin = { wp, quiet }; deferredClear = nil; watchMap()
    if not quiet then RG.Notify("Pin for " .. wp[4] .. " is set when you close the map") end
    refreshArrow()
    return
  end
  local api = spfApi()
  local near = api and nearHere(wp)
  -- (its guide ended first: ending puts back the pin it found, which would replace ours)
  local was = handing
  handing = true
  if near then spfEnd(api) end
  local ok = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(wp[1], wp[2] / 100, wp[3] / 100))
  if not ok then handing = was; if not quiet then RG.Print("Can't pin " .. wp[4] .. " from here.") end return end
  lastPlaced = { map = wp[1], x = wp[2], y = wp[3] }; lastLabel = wp[4]
  if RG.db then RG.db.lastPin = { wp[1], wp[2], wp[3], wp[4] } end
  pinSerial = pinSerial + 1
  stoodDown = nil
  portalWait = near and RG.PathAddon() == "spf" and RG.PortalLeg and RG.PortalLeg(wp[1]) and wp or nil
  portalWatch:SetShown(portalWait ~= nil)
  -- (near, it may have taken the new pin for a journey of its own already: that one ends)
  if near then spfEnd(api) elseif api then pcall(api.Navigate, "Waypath+", wp[1], wp[2] / 100, wp[3] / 100, wp[4]) end
  handing = was
  -- you asked for it (a click, not the route moving on by itself): if the arrow was switched off, it comes back on
  if not quiet and RG.db and not RG.Opt("arrow") then RG.db.arrow = true end
  if RG.RefreshArrow then RG.RefreshArrow() end
  if not quiet then RG.Notify("Pinned " .. wp[4] .. ": follow the arrow") end
end
-- Shortest Path Forever guiding the place we handed it from afar: its arrow leads, and the game's pin is its route's
-- next bend, not our place. Once you're near that place (or in the same city built in layers), it hands it back:
-- its guide ends and the pin is ours again, so the arrow is ours and measures to the place itself. Our arrow showed
-- beside its arrow before, pointing at that bend with the map's name for a label: in the Undercity "62 yd" through a
-- wall while you stood at the quest giver (seen in play, 2026-12-20).
local lpKey, lpWp
local spfWatch = CreateFrame("Frame")
spfWatch:Hide()
spfLeads = function()
  if not spfActive() then spfWatch:Hide() return false end
  local lp = placed()
  if lp and not handing then
    if lp ~= lpKey then lpKey, lpWp = lp, { lp.map, lp.x, lp.y, lastLabel or "Waypoint" } end
    if nearHere(lpWp) then
      handing = true
      local ok, err = pcall(RG.PinWaypoint, { lp.map, lp.x, lp.y, lastLabel or "Waypoint" }, true)
      handing = false
      if not ok and RG.RecordError then RG.RecordError("Arrow hand-back: " .. tostring(err)) end
      -- (in a fight or with the map open the pin waits, and the arrow points at the waiting place meanwhile)
      if not spfActive() or waitingPin() then spfWatch:Hide() return false end
    end
  end
  -- (while it leads, looked at once a second: walking up to the place moves no pin, so no event says you're near)
  spfWatch:Show()
  return true
end
do
  local acc = 0
  spfWatch:SetScript("OnUpdate", RG.PerfWrap("arrow: hand-back watch", function(self, dt)
    acc = acc + (dt or 0)
    if acc < 1 then return end
    acc = 0
    if not RG.Opt("arrow") then self:Hide() return end
    if not spfLeads() then self:Hide(); refreshArrow() end
  end))
end
-- (once a second, only while a place is kept back for a portal: through the portal, or gone another way, it's pinned
-- again, which hands it to Shortest Path Forever like any other)
do
  local acc = 0
  portalWatch:SetScript("OnUpdate", RG.PerfWrap("arrow: portal watch", function(self, dt)
    acc = acc + (dt or 0)
    if acc < 1 then return end
    acc = 0
    if inCombat() or mapOpen() or deferredPin or deferredClear or not RG.Opt("arrow") then return end
    if RG.WorldLoading and RG.WorldLoading() then return end
    local wp, cur = portalWait, currentPin()
    if not (wp and cur and samePin(cur, { map = wp[1], x = wp[2], y = wp[3] })) then portalWait = nil; self:Hide() return end
    if not (C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")) or RG.ZoneName() == "" then return end
    if not RG.PortalLeg(wp[1]) then RG.PinWaypoint(wp, true) end
  end))
end
function RG.ClearWaypoint()
  RG.PathlabEnd()
  -- (waiting, the arrow is off already)
  if inCombat() then deferredClear = true; if arrow then arrow:Hide() end return end
  if mapOpen() then deferredClear = true; watchMap(); if arrow then arrow:Hide() end return end
  local api = spfApi()
  spfEnd(api)
  if C_Map and C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
  if arrow then arrow:Hide() end
end
--- Settings > Guide > Walking directions: "spf", "pathlab", or "own" (Waypath+'s arrow alone). The place the arrow is on
--- goes to the one picked, and whoever led there before stops.
function RG.SetPathAddon(v)
  local to = RG.PinIsOurs() and headed()
  to = to and { to.map, to.x, to.y, lastLabel or "Waypoint" }
  RG.PathlabEnd()
  RG.db.spf = v ~= "own"
  if v ~= "own" then RG.db.pathAddon = v end
  if to and RG.Opt("arrow") then RG.PinWaypoint(to, true) else refreshArrow() end
end
-- PathLab got there before our arrow did and took the pin off: the guide may put it back while the step isn't done
function RG.PathlabArrived() lastAuto = nil; refreshArrow() end
-- You switched the arrow off (right-click or double-click it, or click its target): it's off, like the Arrow button,
-- until you turn it back on or point it somewhere yourself (click a quest, step or quest giver, Shift-click for the next
-- stop, /wp way). (There used to be an "off for this step" that came back by itself; it came back after every
-- hearthstone and loading screen, so it went.)
function RG.ArrowOff()
  if RG.db then RG.db.arrow = false end
  RG.ClearWaypoint()
  RG.Notify("Arrow off: the Arrow button turns it back on")
  if RG.RefreshTracker then RG.RefreshTracker() end
end
-- the Arrow switch (header button, minimap menu, key): off, or back on to the route
function RG.ToggleArrow()
  if not RG.db then return end
  if RG.Opt("arrow") then
    RG.db.arrow = false
  else
    RG.db.arrow = true
    lastAuto = nil
    local back = stoodDown
    if RG.MarkObjectiveDirty then RG.MarkObjectiveDirty() end
    if RG.SyncObjective then pcall(RG.SyncObjective, RG.Objective and RG.Objective(true)) end
    -- the place Shortest Path Forever was guiding when the switch went off, if the route hasn't pinned its own just
    -- now and the pin is still that one (or still gone, where its guide ending left none): handed over again
    if back and stoodDown == back and not deferredPin and not spfActive() then
      local cur = currentPin()
      if (cur == nil and not back.pinLeft) or (cur and samePin(cur, { map = back.wp[1], x = back.wp[2], y = back.wp[3] })) then RG.PinWaypoint(back.wp, true) end
    end
    stoodDown = nil
  end
  if RG.RefreshArrow then RG.RefreshArrow() end
  if RG.RefreshTracker then RG.RefreshTracker() end
  RG.Notify("Arrow " .. (RG.Opt("arrow") and "on" or "off"))
end
function RG.ArrowOnState() return RG.Opt("arrow") and true or false end
-- Double-click a quest, step or quest giver: arrow on to it, or off if it's already the target.
function RG.ArrowTo(wp)
  if not wp then return end
  local cur = headed()
  if cur and samePin(cur, { map = wp[1], x = wp[2], y = wp[3] }) then
    RG.ArrowOff()
    if RG.PickManually then RG.PickManually(nil) end
  else
    if not RG.Opt("arrow") then RG.db.arrow = true end
    RG.PinWaypoint(wp, true)
    RG.Notify("Arrow on: " .. wp[4])
    -- you picked it: it's the current step for a while (Guide.lua)
    if RG.PickManually then RG.PickManually(wp) end
  end
  if RG.RefreshTracker then RG.RefreshTracker() end
end
-- a click handler that sends the arrow to wp; remembered so list rows know a plain click may run it
RG.ARROWFN = setmetatable({}, { __mode = "k" })
function RG.ArrowFn(wp)
  if not wp then return nil end
  local f = function() RG.ArrowTo(wp) end
  RG.ARROWFN[f] = true
  return f
end
-- true when the pin on the map is one Waypath+ placed (not one you set yourself)
function RG.PinIsOurs()
  local cur = currentPin()
  return cur and ourPin(cur) or false
end
function RG.HasPin() return currentPin() ~= nil end
function RG.ArrowTarget(wp)
  local cur = headed()
  return wp and cur and samePin(cur, { map = wp[1], x = wp[2], y = wp[3] }) or false
end
-- Dead: the arrow leads you back to your body. Following the way you walked before (learned paths) and Shortest
-- Path Forever (when installed) both work off this pin like any other, so the way back is the fastest known one.
local corpse = { active = false, told = false }
function RG.CorpseRun() return corpse.active end
local function corpsePoint()
  if not (C_Map and C_Map.GetBestMapForUnit) then return end
  local m = C_Map.GetBestMapForUnit("player")
  if not m then return end
  local x, y
  if C_DeathInfo and C_DeathInfo.GetCorpseMapPosition then
    local ok, v = pcall(C_DeathInfo.GetCorpseMapPosition, m)
    if ok and v then
      if type(v) == "table" and v.GetXY then x, y = v:GetXY() elseif type(v) == "table" then x, y = v.x, v.y end
    end
  elseif GetCorpseMapPosition then
    local ok, a, b = pcall(GetCorpseMapPosition, m)
    if ok then x, y = a, b end
  end
  if type(x) == "number" and type(y) == "number" and (x > 0 or y > 0) then return m, x * 100, y * 100 end
end
local function corpseSync()
  local ghost = RG.SafeCall(UnitIsGhost, "player")
  if ghost then
    if inCombat() then return end
    local m, x, y = corpsePoint()
    if not m then return end    -- not released yet, or the game does not know where it is: try again in a moment
    local cur = currentPin()
    if corpse.active and cur and samePin(cur, { map = m, x = x, y = y }) then return end
    -- (the Arrow setting is left alone: switching it on here and back afterwards left it on for good after a /reload
    -- as a ghost; RefreshArrow shows the arrow for the run instead)
    corpse.active = true
    RG.PinWaypoint({ m, x, y, "Your body" }, true)
    if not corpse.told then corpse.told = true; RG.Notify("Run back to your body: follow the arrow") end
  elseif corpse.active then
    corpse.active = false; corpse.told = false
    if RG.PinIsOurs and RG.PinIsOurs() then RG.ClearWaypoint() end
    if RG.RefreshArrow then RG.RefreshArrow() end
    if RG.RefreshTracker then RG.RefreshTracker() end
  end
end
RG.CorpseSync = corpseSync
do
  local cf = CreateFrame("Frame")
  for _, e in ipairs({ "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_ENABLED" }) do pcall(cf.RegisterEvent, cf, e) end
  cf:SetScript("OnEvent", function() if C_Timer then C_Timer.After(0.5, corpseSync) end end)
  if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(2, function() if RG.CardsOnly and RG.CardsOnly() then return end; if corpse.active or (UnitIsGhost and UnitIsGhost("player")) then corpseSync() end end) end
end
-- Called by the tracker with the next unfinished step that has a waypoint.
local autoHeld = false
function RG.AutoPin(key, wp)
  if RG.CardsOnly and RG.CardsOnly() then return end
  if corpse.active then return end    -- the way back to your body comes first
  -- (the tracker follows your professions or your gear: the leveling route's next stop, worked out in the background,
  -- isn't where you're going, so it doesn't take the arrow off the place you clicked; back on the route, its stop
  -- gets the arrow again)
  local view = RG.TrackerView and RG.TrackerView()
  if view == "prof" or view == "gear" then autoHeld = true return end
  if autoHeld then autoHeld, lastAuto = false, nil end
  if not RG.Opt("routeGuide") or not RG.Opt("autoArrow") or not RG.Opt("arrow") or key == lastAuto then return end
  if IsInInstance and IsInInstance() then return end
  local cur = currentPin()
  if cur and not ourPin(cur) then return end -- you placed your own pin: leave it
  lastAuto = key
  RG.PinWaypoint(wp, true)
end

function RG.SetWaypoint(x, y)
  if not (C_Map and C_Map.SetUserWaypoint and UiMapPoint) then RG.Print("This client doesn't support map pins.") return end
  if inCombat() then RG.Print("Can't place a pin during combat.") return end
  if mapOpen() then RG.Print("Close the map first, then place the pin.") return end
  local mapID = C_Map.GetBestMapForUnit("player")
  if not mapID or (C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(mapID)) then RG.Print("Can't place a pin here.") return end
  C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, x / 100, y / 100))
  lastPlaced = nil -- a pin you chose: auto-follow leaves it alone
  if RG.db then RG.db.lastPin = nil end
  refreshArrow()
  RG.Notify(string.format("Pin set at %.1f, %.1f: follow the arrow", x, y))
end

-- ===========================================================================
-- 4. Leveling pace: time played at each level
-- ===========================================================================
local function paceTick()
  if RG.IsAlt and RG.IsAlt() then return end
  if RG.SafeCall(UnitIsAFK, "player") then return end
  RG.db.levelTime = RG.db.levelTime or {}
  local lvl = UnitLevel("player")
  RG.db.levelTime[lvl] = (RG.db.levelTime[lvl] or 0) + 30
end
function RG.Pace()
  local t = RG.db.levelTime or {}
  local lvl = UnitLevel("player")
  local sum, n = 0, 0
  for l = lvl - 1, math.max(1, lvl - 5), -1 do if t[l] then sum = sum + t[l]; n = n + 1 end end
  return t[lvl] or 0, t[lvl - 1], n > 0 and sum / n or nil
end
function RG.FormatDuration(s)
  if not s then return "?" end
  local h, m = math.floor(s / 3600), math.floor((s % 3600) / 60)
  return h > 0 and string.format("%dh %02dm", h, m) or string.format("%dm", m)
end

-- ===========================================================================
-- 5. Bag space
-- ===========================================================================
local function freeSlots()
  -- only slots that take ordinary items: an ammo pouch, quiver or profession bag can be empty while the bags are "full"
  local C, free = C_Container, 0
  for bag = 0, 4 do
    local n, kind
    if C and C.GetContainerNumFreeSlots then n, kind = C.GetContainerNumFreeSlots(bag) elseif GetContainerNumFreeSlots then n, kind = GetContainerNumFreeSlots(bag) end
    if type(n) == "number" and (kind == nil or kind == 0) then free = free + n end
  end
  return free
end
RG.FreeSlots = freeSlots

local baseReminders = RG.Reminders
function RG.Reminders()
  local out = baseReminders and baseReminders() or {}
  if RG.Opt("bagReminder") then
    local free = freeSlots()
    if free <= 3 then
      out[#out + 1] = { "|TInterface\\Icons\\INV_Misc_Bag_08:14:14|t " .. (free == 0 and RED or GOLD) .. "Bags " .. (free == 0 and "full" or ("almost full: " .. free .. " free")) .. "|r" .. GREY .. ". Vendor, bank" .. ((RG.IsAlt and not RG.IsAlt() and RG.db.main) and ", or mail spare mats to your bank alt" or "") .. "|r", nil, free == 0 and 1 or 2 }
    end
  end
  return out
end

-- ===========================================================================
-- Events
-- ===========================================================================
local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE",
  "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "BAG_UPDATE_DELAYED", "PLAYER_REGEN_ENABLED", "NAME_PLATE_UNIT_ADDED",
  "UI_ERROR_MESSAGE", "USER_WAYPOINT_UPDATED", "SUPER_TRACKING_CHANGED", "ZONE_CHANGED_NEW_AREA", "PLAYER_LEVEL_UP", "QUEST_TURNED_IN" }) do pcall(f.RegisterEvent, f, e) end
local barQueued
local function queueBar() if barQueued then return end; barQueued = true; C_Timer.After(0.5, function() barQueued = nil; refreshBar() end) end
f:SetScript("OnEvent", function(_, event, a1, a2)
  if event == "PLAYER_LOGIN" then
    if RG.db then RG.db.arrowPaused = nil end   -- (the old "off for this step", from saved variables before it went)
    paceTick = RG.PerfWrap("pace", paceTick)
    C_Timer.NewTicker(30, paceTick)
    -- distances on the tracker follow you as you move; standing still there's nothing new to show (events and the
    -- guide's heartbeat redraw it when something else changes), so then only every 5 minutes, and while you move every 10 seconds
    -- (a redraw is the biggest thing the tracker does, 30 to 60 ms in a busy city: at 5 and 30 seconds Stutter Alert caught it as a hitch)
    local tc, tx, ty, tAt = nil, nil, nil, 0
    C_Timer.NewTicker(5, function()
      if combat() or not RG.QueueTracker then return end
      local c, x, y = playerWorld()
      local now = GetTime and GetTime() or 0
      -- (no position, as inside a dungeon: nothing to follow, so the same as standing still; it was counted as moving and redrew every 10 seconds)
      local still = not x or (c == tc and tx and math.abs(x - tx) < 3 and math.abs(y - ty) < 3)
      if (still and now - tAt < 300) or (not still and now - tAt < 10) then return end
      tc, tx, ty, tAt = c, x, y, now
      RG.QueueTracker()
    end)
    C_Timer.After(3, function() refreshBar(); refreshArrow() end)
  elseif event == "GOSSIP_SHOW" then onGossip()
  elseif event == "QUEST_GREETING" then onGreeting()
  elseif event == "QUEST_DETAIL" then onDetail()
  elseif event == "QUEST_PROGRESS" then onProgress()
  elseif event == "QUEST_COMPLETE" then onComplete()
  elseif event == "PLAYER_REGEN_ENABLED" then
    for k, fn in pairs(pendingAfterCombat) do pendingAfterCombat[k] = nil; fn() end
  elseif event == "NAME_PLATE_UNIT_ADDED" then nameplate(a1)
  elseif event == "UI_ERROR_MESSAGE" then
    local msg = tostring(a2 or a1 or ""):lower()
    if msg:find("quest log is full") or msg:find("inventory is full") or msg:find("bags are full") then
      if not paused then paused = true; RG.Print("Auto quests paused: " .. (msg:gsub("[%.%s]+$", "")) .. ". They'll resume when you have room.") end
    end
  elseif event == "USER_WAYPOINT_UPDATED" or event == "SUPER_TRACKING_CHANGED" or event == "ZONE_CHANGED_NEW_AREA" then
    refreshArrow()
  elseif event == "PLAYER_LEVEL_UP" or event == "QUEST_TURNED_IN" then
    RG.MarkQuestsDirty(); queueBar()
  else
    if paused and (event == "QUEST_REMOVED" or event == "BAG_UPDATE_DELAYED") and freeSlots() > 0 then paused = false end
    -- (a quest log update with nothing new in it marks nothing: RG.StateGen tells the lists when the log changed)
    if event ~= "BAG_UPDATE_DELAYED" and event ~= "QUEST_LOG_UPDATE" then RG.MarkQuestsDirty() end
    queueBar()
  end
end)

-- ===========================================================================
-- Everything can drive the arrow: the world map, the minimap, Questie and TomTom-style pins
-- ===========================================================================
do
  local function on() return RG.Opt and RG.Opt("mapClicks") end
  local function title(qid) return (C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(qid)) or "Quest" end

  -- 1. Pick a quest on the world map or in the quest log (the game "super-tracks" it): the arrow goes there
  local lastQ
  local function followSuper()
    if not on() then return end
    -- the game picks quests on its own too (after every loading screen, on accepting one): that doesn't undo "off"
    if not RG.Opt("arrow") then return end
    local S = C_SuperTrack
    if not S then return end
    if S.IsSuperTrackingUserWaypoint and S.IsSuperTrackingUserWaypoint() then return end   -- our own pin
    local qid = S.GetSuperTrackedQuestID and S.GetSuperTrackedQuestID()
    if not qid or qid == 0 then lastQ = nil; return end
    if qid == lastQ then return end
    lastQ = qid
    local wp
    for _, q in ipairs(RG.MyQuests and RG.MyQuests() or {}) do if q.id == qid and q.wp then wp = q.wp; break end end
    wp = wp or liveTurnIn(qid, title(qid))
    if wp and RG.Follow then RG.Follow({ wp[1], wp[2], wp[3], wp[4] or title(qid) }, { id = qid }) end
  end
  local sf = CreateFrame("Frame")
  pcall(sf.RegisterEvent, sf, "SUPER_TRACKING_CHANGED")
  sf:SetScript("OnEvent", function() if C_Timer then C_Timer.After(0.1, followSuper) end end)

  -- 2. Questie, and anything else that sets a TomTom waypoint on a Ctrl-click: send it to our arrow
  local function installTomTom()
    if rawget(_G, "TomTom") or not on() then return end
    local T, uids = {}, {}
    function T:AddWaypoint(map, x, y, opts)
      if type(self) ~= "table" or self ~= T then map, x, y, opts = self, map, x, y end
      if type(map) ~= "number" or type(x) ~= "number" or type(y) ~= "number" then return end
      local label = type(opts) == "table" and (opts.title or opts.name) or nil
      -- (other add-ons call this on their own too, not only on a Ctrl-click: an arrow you switched off stays off)
      if RG.Follow and RG.Opt("arrow") then RG.Follow({ map, x * 100, y * 100, label or "Waypoint" }) end
      -- shaped like TomTom's own: Questie keeps it, and Ctrl-clicking the same icon again turns it off
      local uid = { map, x, y, title = label, from = type(opts) == "table" and opts.from or nil }
      uids[#uids + 1] = uid
      if #uids > 20 then table.remove(uids, 1) end
      return uid
    end
    -- only clear the arrow if it is still on that waypoint (an old one Questie forgets shouldn't turn off your route)
    function T:RemoveWaypoint(uid)
      if type(self) ~= "table" or self ~= T then uid = self end
      if type(uid) == "table" and type(uid[1]) == "number" and RG.ArrowTarget then
        if not RG.ArrowTarget({ uid[1], (uid[2] or 0) * 100, (uid[3] or 0) * 100 }) then return end
      end
      if RG.ClearWaypoint then RG.ClearWaypoint() end
    end
    function T:ClearAllWaypoints() if RG.ClearWaypoint then RG.ClearWaypoint() end end
    function T:SetCrazyArrow() end
    function T:SetClosestWaypoint() end
    function T:GetClosestWaypoint() return uids[#uids] end
    function T:GetDistanceToWaypoint() return nil end
    _G.TomTom = T
  end

  -- 3. Ctrl-click the minimap: the arrow goes to that spot
  local OUT = { 466.6667, 400, 333.3333, 266.6667, 200, 133.3333 }
  local INN = { 300, 240, 180, 120, 80, 50 }
  local function minimapClick(_, btn)
    if RG.CardsOnly and RG.CardsOnly() then return end
    if btn ~= "LeftButton" or not on() or not (IsControlKeyDown and IsControlKeyDown()) then return end
    if not (Minimap and C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return end
    local c, px, py = playerWorld()
    local map = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not (c and map and GetCursorPosition) then return end
    local mx, my = Minimap:GetCenter()
    local scale = Minimap:GetEffectiveScale()
    local cx, cy = GetCursorPosition()
    local dx, dy = cx / scale - mx, cy / scale - my
    local radius = Minimap:GetWidth() / 2
    if (dx * dx + dy * dy) > radius * radius then return end
    local zoom = (Minimap.GetZoom and Minimap:GetZoom() or 0) + 1
    local tbl = (IsIndoors and IsIndoors()) and INN or OUT
    local k = (tbl[zoom] or tbl[1]) / Minimap:GetWidth()   -- yards per pixel
    local f = 0
    if GetCVar and GetCVar("rotateMinimap") == "1" and GetPlayerFacing then f = GetPlayerFacing() or 0 end
    local E = (dx * math.cos(f) - dy * math.sin(f)) * k
    local N = (dx * math.sin(f) + dy * math.cos(f)) * k
    local ok, m2, pos = pcall(C_Map.GetMapPosFromWorldPos, c, CreateVector2D(px + N, py - E), map)   -- world x = north, y = west
    if not ok then return end
    if type(m2) == "table" then pos, m2 = m2, map end
    if pos and pos.x and pos.y and RG.Follow then
      RG.Follow({ m2 or map, pos.x * 100, pos.y * 100, "Minimap spot" })
    end
  end
  local mf = CreateFrame("Frame")
  mf:RegisterEvent("PLAYER_LOGIN")
  mf:SetScript("OnEvent", function()
    installTomTom()
    if Minimap and Minimap.HookScript then pcall(Minimap.HookScript, Minimap, "OnMouseUp", minimapClick) end   -- a hook only: the minimap itself is never touched
  end)
end

-- Remember where quests were offered, so a giver our data lacks is guided to next time (shared by all your characters).
do
  local lf = CreateFrame("Frame")
  for _, e in ipairs({ "GOSSIP_SHOW", "QUEST_DETAIL", "QUEST_GREETING" }) do pcall(lf.RegisterEvent, lf, e) end
  local function learn(id, title, level)
    if not (id and id > 0 and title and RG.db) then return end
    if RG.QDATA and RG.QDATA[id] and RG.QDATA[id].s then return end
    local c, px, py = playerWorld()
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local pos = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
    if not pos then return end
    RG.db.givers = RG.db.givers or {}
    local npc = RG.SafeCall(UnitName, "npc") or RG.SafeCall(UnitName, "target")
    local old = RG.db.givers[id]
    RG.db.givers[id] = { n = title, l = (level and level > 0 and level) or (old and old.l), m = map, x = pos.x * 100, y = pos.y * 100, g = npc,
      f = UnitFactionGroup and UnitFactionGroup("player") or nil }
    RG.MarkQuestsDirty()
    -- once, after a handful: say how to hand them on (new zones fill in faster with players' finds)
    if not old and not RG.db.shareHinted then
      local k = 0; for _ in pairs(RG.db.givers) do k = k + 1 end
      if k >= 5 then RG.db.shareHinted = true; RG.Print("You've found " .. k .. " quests Waypath+ doesn't know yet (new WoW Forever content). Type /wp share to copy them for a bug report, and they'll be in everyone's guide in the next update.") end
    end
  end
  -- and where a quest our data lacks is handed in (QUEST_PROGRESS / QUEST_COMPLETE at its ender)
  local function learnEnd(id)
    if not (id and id > 0 and RG.db) then return end
    if RG.QDATA and RG.QDATA[id] and RG.QDATA[id].e then return end
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local pos = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
    if not pos then return end
    RG.db.enders = RG.db.enders or {}
    local npc = RG.SafeCall(UnitName, "npc") or RG.SafeCall(UnitName, "target")
    RG.db.enders[id] = { n = GetTitleText and GetTitleText() or nil, m = map, x = pos.x * 100, y = pos.y * 100, g = npc, f = UnitFactionGroup and UnitFactionGroup("player") or nil }
  end
  -- What a giver did NOT offer. Our data can miss a requirement (a hidden earlier quest, reputation, a changed level
  -- in WoW Forever), so when you talk to a giver and a quest we expected isn't in the list, Waypath+ stops sending you
  -- there until you level up or hand in a quest at that giver.
  local byGiver
  local function giverQuests(name)
    if not byGiver then
      byGiver = {}
      for id, d in pairs(RG.QDATA or {}) do
        local g = d.s and d.s[4]
        if g and g ~= "" then byGiver[g] = byGiver[g] or {}; table.insert(byGiver[g], id) end
      end
    end
    return byGiver[name]
  end
  -- What the giver you're talking to offers, for the plan (RG.TalkOffers): a quest of the route it has no pick-up for
  -- gets one where you stand (Rootwork at Marn Euhorn was in his quest window and on no line of the card).
  local talk
  local function rememberOffers(npc, ids)
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local pos = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
    local x, y
    if pos and pos.GetXY then x, y = pos:GetXY() end
    if not (x and y) or RG.IsSecret and (RG.IsSecret(x) or RG.IsSecret(y)) then return end
    local now = GetTime and GetTime() or 0
    -- (the same giver a moment ago: what they offered then still counts, a quest taken since is in your log)
    if talk and talk.npc == npc and now - talk.t < 90 then for id in pairs(talk.ids) do ids[id] = true end end
    talk = { npc = npc, ids = ids, t = now, wp = { map, x * 100, y * 100, npc } }
    if RG.MarkObjectiveDirty then RG.MarkObjectiveDirty() end
  end
  -- { npc, ids = { [quest] = true }, wp } while you're still beside them (a minute and a half at most), else nil
  function RG.TalkOffers()
    if not talk or not GetTime or GetTime() - talk.t > 90 then return nil end
    local c1, x1, y1 = RG.PlayerWorld()
    local c2, x2, y2 = RG.WpWorld(talk.wp)
    if not (c1 and c2 and c1 == c2) then return nil end
    if (x1 - x2) ^ 2 + (y1 - y2) ^ 2 > 25 * 25 then return nil end
    return talk
  end
  local function noteOffers(ids, titles)
    if not (RG.db and RG.QDATA and UnitName) then return end
    local npc = RG.SafeCall(UnitName, "npc")
    if not npc or RG.SafeCall(UnitIsPlayer, "npc") then return end
    local list = giverQuests(npc)
    if not list then return end
    do
      local offered = {}
      for id in pairs(ids) do offered[id] = true end
      for _, id in ipairs(list) do local d = RG.QDATA[id]; if d.n and titles[d.n] then offered[id] = true end end
      if next(offered) then rememberOffers(npc, offered) end
    end
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local info = map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    local parent = info and info.parentMapID
    local lvl = UnitLevel("player") or 1
    local isDone = C_QuestLog.IsQuestFlaggedCompleted or function() return false end
    RG.db.notOffered = RG.db.notOffered or {}
    local changed = false
    for _, id in ipairs(list) do
      local d = RG.QDATA[id]
      local offered = ids[id] or (d.n and titles[d.n])
      if offered then
        if RG.db.notOffered[id] then RG.db.notOffered[id] = nil; changed = true end
      elseif not d.rep and RG.QuestForMe(d) and not isDone(id) and not (C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id))
         and (not map or not d.s[1] or d.s[1] == map or parent == d.s[1])
         and not RG.QuestBlocked(id, d) then
        -- we thought you could take it here and now, and the game says no
        RG.db.notOffered[id] = lvl; changed = true
      end
    end
    if changed then RG.MarkQuestsDirty(); if RG.QueueTracker then RG.QueueTracker() end end
  end
  local function gossipOffers()
    local ids, titles = {}, {}
    for _, q in ipairs((C_GossipInfo and C_GossipInfo.GetAvailableQuests and C_GossipInfo.GetAvailableQuests()) or {}) do
      if q.questID then ids[q.questID] = true end
      if q.title then titles[q.title] = true end
    end
    return ids, titles
  end
  local function greetingOffers()
    local ids, titles = {}, {}
    for i = 1, (GetNumAvailableQuests and GetNumAvailableQuests() or 0) do
      local t = GetAvailableTitle and GetAvailableTitle(i)
      if t then titles[t] = true end
    end
    return ids, titles
  end
  RG.__noteOffers = noteOffers   -- (tests)
  pcall(lf.RegisterEvent, lf, "PLAYER_LEVEL_UP"); pcall(lf.RegisterEvent, lf, "QUEST_TURNED_IN")
  pcall(lf.RegisterEvent, lf, "QUEST_PROGRESS"); pcall(lf.RegisterEvent, lf, "QUEST_COMPLETE")
  lf:SetScript("OnEvent", function(_, event, a1)
    if event == "PLAYER_LEVEL_UP" then if RG.db then RG.db.notOffered = nil end return end
    if event == "QUEST_TURNED_IN" then
      -- handing something in can open the next quest at that giver (or anywhere in a chain): look again
      local d = RG.QDATA and a1 and RG.QDATA[a1]
      local at = d and d.e and d.e[4]
      for id in pairs((RG.db and RG.db.notOffered) or {}) do
        local q = RG.QDATA and RG.QDATA[id]
        if not q or (at and q.s and q.s[4] == at) then RG.db.notOffered[id] = nil end
      end
      RG.MarkQuestsDirty()
      return
    end
    if event == "GOSSIP_SHOW" then pcall(noteOffers, gossipOffers()) end
    if event == "QUEST_GREETING" then pcall(noteOffers, greetingOffers()) return end
    if (event == "QUEST_PROGRESS" or event == "QUEST_COMPLETE") and GetQuestID then learnEnd(GetQuestID()) return end
    if event == "GOSSIP_SHOW" and C_GossipInfo and C_GossipInfo.GetAvailableQuests then
      for _, q in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do learn(q.questID, q.title, q.questLevel) end
    elseif event == "QUEST_DETAIL" and GetQuestID then
      learn(GetQuestID(), GetTitleText and GetTitleText(), nil)
      -- (a giver who opens straight on one quest's window offers that one)
      local id, npc = GetQuestID(), RG.SafeCall(UnitName, "npc")
      if id and id > 0 and npc and RG.QDATA and RG.QDATA[id] and not RG.SafeCall(UnitIsPlayer, "npc") then pcall(rememberOffers, npc, { [id] = true }) end
    end
  end)
end

local base = SlashCmdList.WAYPATH
SlashCmdList.WAYPATH = function(msg)
  local cmd, rest = (msg or ""):match("^%s*(%S+)%s*(.*)$")
  cmd = cmd and cmd:lower()
  if cmd == "poicheck" then
    -- which of the game's quest-location answers this client gives (for the arrow's accuracy)
    local lines = {}
    local function has(t, k) return t and t[k] and "yes" or "no" end
    lines[#lines + 1] = "C_QuestLog.GetNextWaypointForMap: " .. has(C_QuestLog, "GetNextWaypointForMap") .. "   GetNextWaypoint: " .. has(C_QuestLog, "GetNextWaypoint")
    lines[#lines + 1] = "QuestPOIGetIconInfo: " .. (QuestPOIGetIconInfo and "yes" or "no") .. "   C_QuestLog.GetQuestsOnMap: " .. has(C_QuestLog, "GetQuestsOnMap") .. "   C_TaskQuest: " .. (C_TaskQuest and "yes" or "no")
    local n = 0
    for i = 1, (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries() or 0) do
      local info = C_QuestLog.GetInfo(i)
      if info and not info.isHeader and info.questID and n < 6 then
        n = n + 1
        local m, x, y, how = gamePOI(info.questID)
        lines[#lines + 1] = info.title .. ": " .. (m and string.format("%s map %d at %.1f, %.1f", how, m, x, y) or "no area from the game")
      end
    end
    local learned = 0
    for _, q in pairs((RG.db and RG.db.objLearn) or {}) do for _, l in pairs(q) do learned = learned + #l end end
    lines[#lines + 1] = "Spots learned from your own quests so far: " .. learned
    RG.ShowErrors(table.concat(lines, "\n"), "Quest location check  ·  Ctrl+A, Ctrl+C to copy and paste it back")
    return
  end
  if cmd == "way" then
    local x, y = (rest or ""):match("([%d%.]+)[,%s]+([%d%.]+)")
    if x and y then RG.SetWaypoint(tonumber(x), tonumber(y)) else RG.Print("Usage: /wp way 45.2 60.8  (coordinates in your current zone)") end
    return
  elseif cmd == "arrowsize" or cmd == "arrowscale" then
    local v = tonumber((rest or ""):match("[%d%.]+"))
    if not v then RG.Print("Arrow size is " .. math.floor((RG.db.arrowScale or 1) * 100 + 0.5) .. "%. Use " .. "/wp arrowsize 150 (50 to 300), or the mouse wheel over the arrow.") return end
    if v > 3 then v = v / 100 end
    RG.SetArrowScale(v)
    if RG.RefreshArrow then RG.RefreshArrow() end
  elseif cmd == "unhide" then
    RG.db.ignoredQuests = {}; RG.MarkQuestsDirty(); RG.Print("Hidden quests are suggested again.")
  elseif cmd == "next" then
    local s2 = RG.NearestSpot(false) or RG.NearestSpot(true)
    if s2 then RG.PinWaypoint(s2.wp) else RG.Print("No quest objectives with a known location near you.") end
    return
  elseif cmd == "auto" then
    RG.db.autoQuest = not RG.Opt("autoQuest"); paused = false
    RG.Print("Auto accept and turn in " .. (RG.Opt("autoQuest") and "on (hold Shift to pause)." or "off."))
    return
  elseif cmd == "undo" then
    -- the last skip: a stop of your quests (the current step's Skip) or a route step, whichever came last
    local h = RG.db.tickHistory
    local lastTick = h and h[#h] and RG.db.stepsDone and RG.db.stepsDone[h[#h].sk] and h[#h].t or 0
    local s = RG.lastStopSkip
    -- (the tracker's Misc mode has skips of its own: a library book, Library.lua)
    local t = RG.TrackerView and RG.TrackerView() == "misc" and RG.LibraryUndo and RG.LibraryUndo() or nil
    if t then RG.Print("Back on your list: " .. t) return end
    if s and s.t >= lastTick and RG.UnskipStop then t = RG.UnskipStop() end
    t = t or (RG.UndoTick and RG.UndoTick()) or (RG.UnskipStop and RG.UnskipStop())
    if t then RG.Print("Back on your list: " .. t) else RG.Print("Nothing to undo: nothing skipped.") end
    return
  elseif cmd == "pace" then
    local cur, last, avg = RG.Pace()
    RG.Print(string.format("This level: %s  ·  last level: %s  ·  average of last 5: %s", RG.FormatDuration(cur), last and RG.FormatDuration(last) or "not recorded yet", avg and RG.FormatDuration(avg) or "not recorded yet"))
    return
  end
  return base(msg)
end

-- Small public API for other add-ons (WaypathAPI).
_G.WaypathAPI = {
  version = function() return RG.VERSION end,
  -- Pin a map point ({ uiMapID, x, y, label }, x and y in map percent) and point the arrow at it.
  Pin = function(uiMapID, x, y, label) if RG.PinWaypoint then RG.PinWaypoint({ uiMapID, x, y, label or "Waypath+" }) end end,
  Clear = function() if RG.ClearWaypoint then RG.ClearWaypoint() end end,
  -- The step Waypath+ is guiding you on: { zone, from, to } or nil.
  CurrentZone = function() local e = RG.CurrentRouteEntry and RG.CurrentRouteEntry(); return e and { zone = e.zone, from = e.from, to = e.to } or nil end,
}

-- ===========================================================================
-- /wp share: the quests this character found that Waypath+'s data doesn't know yet (new WoW Forever content), as text
-- to paste into a GitHub issue. Each one becomes part of everyone's guide in the next data update (tools/community).
-- Nothing is ever sent anywhere by the add-on itself: you copy it and paste it, or don't.
-- ===========================================================================
local function shareLines()
  local out, n = { "WPQ1 " .. tostring(RG.VERSION) .. " " .. tostring(UnitFactionGroup and UnitFactionGroup("player") or "?") }, 0
  local function clean(v) return (tostring(v or ""):gsub("[|\r\n]", " ")) end
  local ids = {}
  for id in pairs((RG.db and RG.db.givers) or {}) do ids[id] = true end
  for id in pairs((RG.db and RG.db.enders) or {}) do ids[id] = true end
  local sorted = {}
  for id in pairs(ids) do sorted[#sorted + 1] = id end
  table.sort(sorted)
  for _, id in ipairs(sorted) do
    local g, e = RG.db.givers and RG.db.givers[id], RG.db.enders and RG.db.enders[id]
    local d = RG.QDATA and RG.QDATA[id]
    -- only quests the published data doesn't have at all (one it knows without a giver starts from an item or object)
    local fresh = not d or d.community
    local needS, needE = fresh and g and not (d and d.s and not d.community), fresh and e and not (d and d.e and not d.community)
    if (needS or needE) and type(id) == "number" then
      local t = g or e
      out[#out + 1] = table.concat({ id, clean(t.n), t.l or "", t.f or "",
        needS and string.format("%d,%.1f,%.1f,%s", g.m or 0, g.x or 0, g.y or 0, clean(g.g)) or "",
        needE and string.format("%d,%.1f,%.1f,%s", e.m or 0, e.x or 0, e.y or 0, clean(e.g)) or "" }, "|")
      n = n + 1
    end
  end
  -- where you got objectives done (helps everyone's arrow): O|quest|objective|map,x,y,count;...
  for qid, objs in pairs((RG.db and RG.db.objLearn) or {}) do
    for key, list in pairs(objs) do
      local pts = {}
      for _, p in ipairs(list) do pts[#pts + 1] = string.format("%d,%.1f,%.1f,%d", p[1] or 0, p[2] or 0, p[3] or 0, p[4] or 1) end
      if #pts > 0 and type(qid) == "number" then out[#out + 1] = table.concat({ "O", qid, clean(key), table.concat(pts, ";") }, "|"); n = n + 1 end
    end
  end
  -- Arena duels against other players, class against class (no names): A|card update|your class|their class|won|lost
  local ar = WaypathDB and WaypathDB.arcade and WaypathDB.arcade.pvpByClass
  local vers = {}
  for ver in pairs(ar or {}) do vers[#vers + 1] = ver end
  table.sort(vers)
  for _, ver in ipairs(vers) do
    local keys = {}
    for k in pairs(ar[ver]) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do
      local me, foe = k:match("^(%u+)>(%u+)$")
      local e = ar[ver][k]
      if me and type(e) == "table" then out[#out + 1] = table.concat({ "A", ver, me, foe, e[1] or 0, e[2] or 0 }, "|"); n = n + 1 end
    end
  end
  return out, n
end
RG.ShareLines = shareLines
function RG.ShareFinds()
  local out, n = shareLines()
  if RG.db then RG.db.shareSeen = n end
  if n == 0 then RG.Print("Nothing new to share yet: every quest you've seen is already in Waypath+'s data. Thanks for checking!") return end
  out[#out + 1] = ""
  out[#out + 1] = "Paste this whole box into a new issue: github.com/nickflanders321-tech/RetGear/issues/new?template=quests.yml"
  RG.ShowErrors(table.concat(out, "\n"), "What you found that Waypath+ doesn't know yet (" .. n .. ")  ·  Ctrl+A, Ctrl+C to copy")
end
-- Now and then (at most once a week, and only with a good number of new finds), one line in chat suggests /wp share.
table.insert(RG.OPTIONS, { key = "sharePrompt", label = "Remind me now and then when I have finds to /wp share", default = true })
do
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_ENTERING_WORLD")
  f:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    C_Timer.After(90, function()
      if not (RG.db and RG.Opt and RG.Opt("sharePrompt")) then return end
      if RG.CardsOnly and RG.CardsOnly() then return end
      local now = time and time() or 0
      if now - (RG.db.sharePromptT or 0) < 7 * 86400 then return end
      local ok, _, n = pcall(shareLines)
      if not ok or type(n) ~= "number" then return end
      local fresh = n - (RG.db.shareSeen or 0)
      if fresh < 10 then return end
      RG.db.sharePromptT = now
      RG.Print("You've found " .. fresh .. " quest spots and quests other players' arrows don't know yet. |cffffd100/wp share|r makes a box to paste into a GitHub issue; it helps everyone. (Turn this reminder off in Settings.)")
    end)
  end)
end

-- Players' finds (CommunityQuests.lua, from /wp share reports): quests WoW Forever's published data doesn't have yet
-- join the quest table, so the new-quests list, the tracker and the arrow can use them. Data that arrives later
-- from QuestieDB always wins.
do
  local FAC = { Horde = "OUTRS", Alliance = "HDNGA" }
  for id, c in pairs(RG.COMMUNITY_Q or {}) do
    if RG.QDATA and c.n then
      local d = RG.QDATA[id]
      if not d then
        d = { n = c.n, l = c.l, r = c.l and math.max(1, c.l - 4) or nil, ra = c.f and FAC[c.f] or nil, community = true }
        if not (d.ra and not d.ra:find(RG.RACE_LETTER or "?", 1, true)) then RG.QDATA[id] = d else d = nil end
      end
      if d then
        if not d.s and c.s then d.s = c.s end
        if not d.e and c.e then d.e = c.e end
      end
    end
  end
  RG.COMMUNITY_Q = nil
end

-- ===========================================================================
-- Memory: a quest you have already done never needs its objective spots again (the mob and object positions are most of
-- the quest table). Shortly after login they are dropped for every quest this character has finished; the name, levels
-- and prerequisites stay, so chains and the Route tab still read the same. Frees up to about a megabyte on a high level.
-- ===========================================================================
do
  local cf = CreateFrame("Frame")
  cf:RegisterEvent("PLAYER_ENTERING_WORLD")
  cf:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    C_Timer.After(15, function()
      if not (RG.QDATA and C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs) then return end
      local ok, ids = pcall(C_QuestLog.GetAllCompletedQuestIDs)
      if not ok or type(ids) ~= "table" then return end
      for _, id in ipairs(ids) do
        local d = RG.QDATA[id]
        if d and d.o and not (C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id)) then d.o = nil end
      end
      -- beside Questie, its database already holds every spawn: the quests not in your log let go of their spots too
      -- (the objective names and mobs stay); if you take one later, the arrow reads the spots from Questie. Not the
      -- quests around your level, which you may take this session: Questie has no spawns for many of WoW Forever's own
      -- (Balance Through Strength, Blight No More in Mount Hyjal), and taken after login they showed "no place known"
      local lvl = UnitLevel and UnitLevel("player") or 1
      if RG.QuestieDataWorks and RG.QuestieDataWorks() then
        -- (nor a dungeon's quests and every quest of their chains: the dungeon quests view sends you through those at
        -- any level, and picked up after login, Forging the Shaft (level 48, for A Taste of Flame) showed "to do" with
        -- nowhere to go until a /reload)
        local chain = {}
        local function walk(id, depth)
          if chain[id] or depth > 30 then return end
          chain[id] = true
          local d = RG.QDATA[id]
          for _, p in ipairs(d and d.pg or {}) do walk(p, depth + 1) end
          for _, p in ipairs(d and d.ps or {}) do walk(p, depth + 1) end
        end
        -- (...and the quests that come after them, and after every quest in your log: a storyline you're in goes on
        -- past the level window. Unending Torment's last part, 97292, which Questie doesn't have, taken after login at
        -- level 28 had no place, so it was never the nearest quest and a click on its objective opened the quest log:
        -- the user's screenshot, 2026-12-22. The walk above only went back from the dungeon's list, which has its first part.)
        local after = {}
        for id, d in pairs(RG.QDATA) do
          for _, key in ipairs({ "ps", "pg" }) do
            for _, p in ipairs(d[key] or {}) do after[p] = after[p] or {}; table.insert(after[p], id) end
          end
          if d.nx then after[id] = after[id] or {}; table.insert(after[id], d.nx) end
        end
        local ahead = {}
        local function forward(id, depth)
          if ahead[id] or depth > 30 then return end
          ahead[id] = true; chain[id] = true
          for _, f in ipairs(after[id] or {}) do forward(f, depth + 1) end
        end
        for _, dq in pairs(RG.DUNGEON_QUESTS or {}) do
          for _, q in ipairs(dq.quests or {}) do if q.id then walk(q.id, 0); forward(q.id, 0) end end
          for _, q in ipairs(dq.extra or {}) do if q.id then walk(q.id, 0); forward(q.id, 0) end end
        end
        for _, info in ipairs(RG.LogQuestInfos and RG.LogQuestInfos() or {}) do
          if info.questID then forward(info.questID, 0) end
        end
        for id, d in pairs(RG.QDATA) do
          local soon = (d.l or d.r or 0) >= lvl - 3 and (d.r or 1) <= lvl + 6
          -- (nor one taken only with its items in your bags, bi: you collect them before it's in your log, and Questie is
          -- only asked about quests in your log; and never a place to go, kind e: our own hand-checked places and
          -- Polestar's, which Questie doesn't have. Both lost their steps beside Questie: Salve via Hunting, the kitten)
          if d.o and not d.bi and not soon and not chain[id] and not (C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id)) then
            for _, o in ipairs(d.o) do if o[1] ~= "e" then o[4] = nil end end
          end
        end
      end
    end)
  end)
end
