local _, RG = ...
-- Waypath+ kills and drops you count yourself, and what each quest took.
-- While you're on a quest whose item drops from mobs the quest data names, the add-on counts every one of those mobs
-- you kill, every corpse that drops the item and how many of it you loot: the step card lists them beside each mob
-- (StepView.lua). The card's numbers are this character's, for this quest (RG.db.runs[quest].d[item][npc]): a quest
-- just taken starts at 0. Behind them the counts are kept account-wide (RG.db.drops[item][npc] = { kills, kills that
-- dropped it, items looted }), so an alt doing the quest adds to them: those are what a rate is worked out from. Where the data doesn't say how often the item drops (WoW Forever's own zones,
-- mostly: no open loot table has them yet), a rate is worked out from them (RG.DropInfo, StepView.lua) once a mob has
-- MIN_KILLS kills, marked as yours; a rate in the quest data always wins over a counted one.
-- What a quest took (RG.QuestRunSummary): for every quest in your log, the kills of the mobs its objectives still need
-- (to kill, or to loot from), the XP they gave, the coin and what their other loot sells for, and how long it took
-- from the first kill until the objectives were done. The step card shows it at the hand-in (StepView.lua), where the
-- table of kills and drops has gone. Kept per character until the quest leaves your log (RG.db.runs).
-- Kills: the combat log is closed to add-ons on this client, so a kill is read from the corpse after the fight, as the
-- card game's Field Guide does (ArcadeFieldGuide.lua): your target, mouse-over or a nameplate that's dead and was yours
-- (not tapped by someone else), or a corpse you loot. XP: the game's own "Wormwing Harpy dies, you gain 300 experience."
-- line, by the mob's name (a kill whose corpse wasn't seen still counts there).
-- In a party: the party's kills count (a corpse the party tapped is yours), and a drop that went to someone else is
-- read from the chat ("Bob receives loot: [Grizzled Bear Heart]."). The line doesn't say which corpse: it goes to the
-- newest counted corpse that could drop the item and has no drop yet (or the next one counted, for a minute). An item
-- the quest wants one of drops for everyone at once: only your own loot counts there.
local MIN_KILLS = 5

local function safe(fn, ...) local ok, v = pcall(fn, ...); if ok and v ~= nil and not (RG.IsSecret and RG.IsSecret(v)) then return v end end
local function npcOfGuid(g)
  if type(g) ~= "string" or (RG.IsSecret and RG.IsSecret(g)) then return nil end
  local kind, _, _, _, _, id = strsplit("-", g)
  if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
  return tonumber(id)
end

-- What to count: creature id -> { [item id] = true }, the items of quests in your log that you still need, where the
-- quest data names the mobs (with a rate or without). For what each quest takes: creature id -> { [quest] = true } and
-- mob name -> { [quest] = true }, the mobs of every objective you still need (to kill them or loot from them), and
-- quest -> { [item] = true }, its items. Rebuilt when the quest log changes.
local watch, watchQ, watchName, objItem, any = {}, {}, {}, {}, false
local watchItem, one = {}, {}   -- items still needed whose mobs are named; those the quest wants one of
local function run(qid)
  local all = RG.db.runs or {}; RG.db.runs = all
  local r = all[qid]
  -- (t0: the first kill; last: the last thing that happened; secs: the time between them, a gap of more than
  -- GAP counted as GAP, so a break or a logout isn't; k: kills by NPC, x: XP lines by mob name; items: the quest's items
  -- looted; cu: coin looted from its corpses; ven: what their other loot sells for; done: when its objectives were done)
  if not r then r = { t0 = time(), last = time(), secs = 0, k = {}, x = {}, xp = 0, items = 0, cu = 0, ven = 0 }; all[qid] = r end
  return r
end
-- (any of its kills made in a group: they're the party's, not yours alone, and the card says "party kills")
local function grouped(r)
  if not r.party and IsInGroup and safe(IsInGroup) == true then r.party = true end
end
local GAP = 300
local function tick(r)
  local now = time()
  r.secs = (r.secs or 0) + math.max(0, math.min(GAP, now - (r.last or now)))
  r.last = now
end
local function rebuild()
  watch, watchQ, watchName, objItem, any = {}, {}, {}, {}, false
  watchItem, one = {}, {}
  if not (RG.db and RG.QDATA and RG.LogQuestInfos) then return end
  if RG.CardsOnly and RG.CardsOnly() then return end
  local QL = C_QuestLog or {}
  for _, info in ipairs(RG.LogQuestInfos()) do
    local qid = info.questID
    local d = qid and RG.QDATA[qid]
    if d and d.o then
      local objs = QL.GetQuestObjectives and QL.GetQuestObjectives(qid) or {}
      local complete = QL.IsComplete and QL.IsComplete(qid)
      for _, o in ipairs(d.o) do
        if o[1] == "i" and type(o[6]) == "number" then objItem[qid] = objItem[qid] or {}; objItem[qid][o[6]] = true end
        if (o[1] == "i" or o[1] == "k") and o[5] and #o[5] > 0 then
          -- still needed: the quest log's line for it isn't finished (no line found: the quest isn't complete)
          local need, name, found, single = true, tostring(o[2] or ""):lower(), false, false
          for _, l in ipairs(objs) do
            local t = type(l.text) == "string" and l.text:lower()
            if t and name ~= "" and t:find(name, 1, true) then found = true; need = not l.finished; single = l.numRequired == 1 end
          end
          if not found and complete then need = false end
          if need then
            if o[1] == "i" and type(o[6]) == "number" then watchItem[o[6]] = true; if single then one[o[6]] = true end end
            for i, nid in ipairs(o[5]) do
              if o[1] == "i" and type(o[6]) == "number" then
                watch[nid] = watch[nid] or {}
                watch[nid][o[6]] = true
              end
              watchQ[nid] = watchQ[nid] or {}; watchQ[nid][qid] = true
              local nm = o[3] and o[3][i]
              if nm then watchName[nm] = watchName[nm] or {}; watchName[nm][qid] = true end
              any = true
            end
          end
        end
      end
      -- (its objectives all done: when, for the time it took)
      local r = RG.db.runs and RG.db.runs[qid]
      if r and complete and not r.done then tick(r); r.done = time() end
    end
  end
end

local function rec(item, nid)
  local all = RG.db.drops or {}; RG.db.drops = all
  local byNpc = all[item] or {}; all[item] = byNpc
  local r = byNpc[nid] or { 0, 0, 0 }; byNpc[nid] = r
  -- (counted before items were: one each)
  if not r[3] then r[3] = r[2] end
  return r
end

-- this character's count for a quest in its log: the same three numbers
local function mine(r, item, nid)
  r.d = r.d or {}
  local byNpc = r.d[item] or {}; r.d[item] = byNpc
  local m = byNpc[nid] or { 0, 0, 0 }; byNpc[nid] = m
  return m
end

-- a corpse counts once (also across a /reload: the last few are remembered)
local killed = {}     -- GUID -> { [item] = true }: what it was counted for
local killedQ = {}    -- GUID -> { [quest] = true }: whose run it counted in
local got = {}        -- GUID .. item (or "cu") -> how many were seen: a corpse opened twice counts once
local recent = {}     -- { GUID, npc, when }: the last corpses counted, for a party member's drop
local pending = {}    -- { item, how many, when }: a party member's drops no counted corpse fits yet
-- a counted corpse gave the item: first = it hadn't before, more = how many
local function drop(g, nid, item, first, more)
  local r = rec(item, nid)
  if first then r[2] = r[2] + 1 end
  r[3] = r[3] + more
  for qid in pairs(killedQ[g] or {}) do
    if objItem[qid] and objItem[qid][item] then
      local m = mine(run(qid), item, nid)
      if first then m[2] = m[2] + 1 end
      m[3] = m[3] + more
    end
  end
end
-- ...to someone else in the party: the quest's run counts the items too (what a kill gives)
local function partyGot(g, nid, item, n)
  got[g .. ":" .. item] = n
  drop(g, nid, item, true, n)
  for qid in pairs(killedQ[g] or {}) do
    if objItem[qid] and objItem[qid][item] then local r = run(qid); r.items = r.items + n; tick(r) end
  end
end
local function kill(nid, guid)
  if not (nid and guid and RG.db) then return nil end
  if killed[guid] then return killed[guid] end
  local items, quests = watch[nid], watchQ[nid]
  if not (items or quests) then return nil end
  local seen = RG.db.dropGuids or {}; RG.db.dropGuids = seen
  for _, g in ipairs(seen) do if g == guid then killed[guid], killedQ[guid] = {}, {}; return killed[guid] end end
  table.insert(seen, guid); while #seen > 40 do table.remove(seen, 1) end
  local snap, qs = {}, {}
  for item in pairs(items or {}) do snap[item] = true; local r = rec(item, nid); r[1] = r[1] + 1 end
  for qid in pairs(quests or {}) do
    qs[qid] = true
    local r = run(qid)
    r.k[nid] = (r.k[nid] or 0) + 1
    grouped(r)
    for item in pairs(items or {}) do
      if objItem[qid] and objItem[qid][item] then local m = mine(r, item, nid); m[1] = m[1] + 1 end
    end
    tick(r)
  end
  killed[guid], killedQ[guid] = snap, qs
  recent[#recent + 1] = { guid, nid, time() }; while #recent > 40 do table.remove(recent, 1) end
  -- (a party member's drop that was waiting for its corpse: one a corpse)
  for i = #pending, 1, -1 do
    local p = pending[i]
    if time() - p[3] > 60 then table.remove(pending, i)
    elseif snap[p[1]] then table.remove(pending, i); partyGot(guid, nid, p[1], p[2]); break end
  end
  return snap
end

local function sweep()
  if not any then return end
  local units = { "target", "mouseover", "focus" }
  for i = 1, 40 do units[#units + 1] = "nameplate" .. i end
  for _, u in ipairs(units) do
    local guid = UnitGUID and safe(UnitGUID, u)
    local nid = npcOfGuid(guid)
    if nid and (watch[nid] or watchQ[nid]) and not killed[guid] then
      local dead = UnitIsDead and safe(UnitIsDead, u)
      local denied = UnitIsTapDenied and safe(UnitIsTapDenied, u)
      if dead == true and denied == false then kill(nid, guid) end
    end
  end
end

-- What loot sells for (the game's sell price, once it knows the item: asked again a moment later when it doesn't)
local function sellPrice(link)
  local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not get then return nil end
  local ok, p = pcall(function() return select(11, get(link)) end)
  return ok and type(p) == "number" and p or nil
end
local function addSale(qs, link, n, tries)
  local p = sellPrice(link)
  if p then
    for qid in pairs(qs) do local r = RG.db.runs and RG.db.runs[qid]; if r then r.ven = r.ven + p * n end end
  elseif (tries or 0) < 3 and C_Timer and C_Timer.After then
    C_Timer.After(1, function() pcall(addSale, qs, link, n, (tries or 0) + 1) end)
  end
end

-- looting: the game says which corpse each item (and the coin) came from; a corpse you loot was yours
local MONEY = (Enum and Enum.LootSlotType and Enum.LootSlotType.Money) or 2
local function looted()
  if not (any and GetNumLootItems and GetLootSourceInfo) then return end
  for i = 1, (safe(GetNumLootItems) or 0) do
    local link = GetLootSlotLink and safe(GetLootSlotLink, i)
    local item = type(link) == "string" and tonumber(link:match("item:(%d+)"))
    local money = not item and GetLootSlotType and safe(GetLootSlotType, i) == MONEY
    local src = { pcall(GetLootSourceInfo, i) }
    if src[1] and (item or money) then
      -- (the coin from one corpse: the slot's own words, "1 Silver\n23 Copper", where the source's count isn't the copper)
      local coinText
      if money and #src <= 3 and GetLootSlotInfo then
        local okI, _, text = pcall(GetLootSlotInfo, i)
        if okI and type(text) == "string" and not (RG.IsSecret and RG.IsSecret(text)) then
          local c = 0
          for num, unit in text:gmatch("(%d+)%s*(%a+)") do
            local u = unit:lower()
            c = c + tonumber(num) * ((u:find("^gold") and 10000) or (u:find("^silver") and 100) or 1)
          end
          if c > 0 then coinText = c end
        end
      end
      for k = 2, #src, 2 do
        local g = src[k]
        local nid = npcOfGuid(g)
        local snap = nid and kill(nid, g)
        if snap then
          local n = tonumber(src[k + 1]) or 1
          if money and coinText and n <= 1 then n = coinText end
          if n < 1 then n = 1 end
          local key = g .. ":" .. (item or "cu")
          local more = n - (got[key] or 0)
          if more > 0 then
            local first = got[key] == nil
            got[key] = n
            if item and snap[item] then drop(g, nid, item, first, more) end
            local qs, sale = killedQ[g] or {}, nil
            for qid in pairs(qs) do
              local r = run(qid)
              if money then r.cu = r.cu + more
              elseif objItem[qid] and objItem[qid][item] then r.items = r.items + more
              else sale = sale or {}; sale[qid] = true end
              tick(r)
            end
            if sale then addSale(sale, link, more) end
          end
        end
      end
    end
  end
end

-- "Bob receives loot: [Grizzled Bear Heart]." / "...[Wormwing Pinfeather]x2.": a party member's drop (yours is read
-- from the loot window)
local function partyLoot(text)
  if type(text) ~= "string" or (RG.IsSecret and RG.IsSecret(text)) then return end
  if text:find("^You ") or not text:find(" receives loot: ", 1, true) then return end
  local item = tonumber(text:match("|Hitem:(%d+)"))
  if not (item and watchItem[item]) or one[item] then return end
  local n = tonumber(text:match("|h|rx(%d+)")) or 1
  sweep()   -- (its corpse may not have been looked at yet)
  local now = time()
  for i = #recent, 1, -1 do
    local k = recent[i]
    if now - k[3] > 180 then break end
    local g = k[1]
    if killed[g] and killed[g][item] and got[g .. ":" .. item] == nil then partyGot(g, k[2], item, n); return end
  end
  pending[#pending + 1] = { item, n, now }; while #pending > 10 do table.remove(pending, 1) end
end
RG.DropRecordPartyLoot = partyLoot   -- (for the harness's checks)

-- "Wormwing Harpy dies, you gain 300 experience." (COMBATLOG_XPGAIN_FIRSTPERSON, and with a rested or group bonus
-- after it): the XP of a kill, by the mob's name
local function xpGain(text)
  if type(text) ~= "string" or (RG.IsSecret and RG.IsSecret(text)) then return end
  local name, n = text:match("^(.+) dies, you gain ([%d,]+) experience")
  n = n and tonumber((n:gsub(",", "")))
  if not (name and n) then return end
  for qid in pairs(watchName[name] or {}) do
    local r = run(qid)
    r.xp = r.xp + n
    r.x[name] = (r.x[name] or 0) + 1
    grouped(r)
    tick(r)
  end
end
RG.DropRecordXP = xpGain   -- (for the harness's checks)

-- What you've counted for an item from these mobs: { percent or 0 per mob } in the same order, and the kills
-- they're from, or nil when no mob has MIN_KILLS kills yet.
function RG.MyDropChances(item, npcs)
  local all = RG.db and RG.db.drops
  local byNpc = all and item and all[item]
  if not (byNpc and npcs) then return nil end
  local out, kills, anyRate = {}, 0, false
  for i, nid in ipairs(npcs) do
    local r = byNpc[nid]
    if r and r[1] >= MIN_KILLS and r[2] > 0 then
      out[i] = 100 * r[2] / r[1]; kills = kills + r[1]; anyRate = true
    else out[i] = 0 end
  end
  if not anyRate then return nil end
  return out, kills
end
RG.DROP_MIN_KILLS = MIN_KILLS
-- What you've counted so far for an item from these mobs, all of them together: kills, kills that dropped it, and the
-- items looted (0, 0, 0 when none), on every character of the account. Shown from the first kill ("no drops in 4 kills yet", "1 in 6 kills so far") until
-- there are enough kills for a rate.
function RG.MyDropCounts(item, npcs)
  local all = RG.db and RG.db.drops
  local byNpc = all and item and all[item]
  local kills, drops, items = 0, 0, 0
  if byNpc and npcs then
    for _, nid in ipairs(npcs) do
      local r = byNpc[nid]
      if r then kills = kills + (r[1] or 0); drops = drops + (r[2] or 0); items = items + (r[3] or r[2] or 0) end
    end
  end
  return kills, drops, items
end
-- This character's count for a quest in its log, one mob: kills, kills that dropped the item, items (0, 0, 0 from the
-- moment the quest is taken: the step card's numbers)
function RG.QuestDropCounts(qid, item, nid)
  local r = qid and RG.db and RG.db.runs and RG.db.runs[qid]
  local m = r and r.d and r.d[item] and r.d[item][nid]
  if not m then return 0, 0, 0 end
  return m[1] or 0, m[2] or 0, m[3] or 0
end

-- What a quest has taken so far (RG.db.runs), or nil when nothing was counted for it: { kills, mobs = { { name, kills },
-- ... } most first, xp (nil: none of its kills' XP lines were seen), secs (from the first kill until its objectives
-- were done), item = the quest's item to collect (its name), items = how many were looted, perKill, copper, vendor,
-- done = its objectives are done, party = kills were made in a group }
function RG.QuestRunSummary(qid)
  local r = qid and RG.db and RG.db.runs and RG.db.runs[qid]
  if not r then return nil end
  local d = RG.QDATA and RG.QDATA[qid]
  local nameOf, item = {}, nil
  for _, o in ipairs(d and d.o or {}) do
    for i, nid in ipairs(o[5] or {}) do nameOf[nid] = nameOf[nid] or (o[3] and o[3][i]) end
    if o[1] == "i" and not item then item = tostring((o[8] and o[8][4]) or o[2] or "") end
  end
  local per, kills, mobs = {}, 0, {}
  for nid, n in pairs(r.k or {}) do
    local nm = nameOf[nid] or ("#" .. tostring(nid))
    per[nm] = (per[nm] or 0) + n
  end
  -- (a kill whose corpse wasn't seen gave its XP line all the same: the larger count, a mob at a time)
  for nm, n in pairs(r.x or {}) do if n > (per[nm] or 0) then per[nm] = n end end
  for nm, n in pairs(per) do kills = kills + n; mobs[#mobs + 1] = { nm, n } end
  table.sort(mobs, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
  if kills == 0 then return nil end
  local items = r.items or 0
  return { kills = kills, mobs = mobs, xp = (r.xp or 0) > 0 and r.xp or nil, secs = r.secs or 0, item = (items > 0 and item ~= "") and item or nil,
    items = items, perKill = items > 0 and items / kills or nil, copper = r.cu or 0, vendor = r.ven or 0, done = r.done and true or false,
    party = r.party or false }
end

local ev = CreateFrame("Frame")
local queued = false
local function later()
  if queued then return end
  queued = true
  local function go() queued = false; pcall(rebuild) end
  if C_Timer and C_Timer.After then C_Timer.After(0.5, go) else go() end
end
for _, e in ipairs({ "PLAYER_LOGIN", "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "PLAYER_TARGET_CHANGED",
  "PLAYER_REGEN_ENABLED", "LOOT_OPENED", "LOOT_READY", "CHAT_MSG_COMBAT_XP_GAIN", "CHAT_MSG_LOOT" }) do pcall(ev.RegisterEvent, ev, e) end
-- (your target's flags only: every mob in a fight raises this)
if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, "UNIT_FLAGS", "target") else pcall(ev.RegisterEvent, ev, "UNIT_FLAGS") end
local function onEvent(_, event, unit)
  if event == "QUEST_REMOVED" then
    -- (handed in or abandoned: what it took is done with)
    local runs = RG.db and RG.db.runs
    if runs and type(unit) == "number" then runs[unit] = nil end
    later()
  elseif event == "PLAYER_LOGIN" or event == "QUEST_LOG_UPDATE" or event == "QUEST_ACCEPTED" then later()
  elseif not any then return
  elseif event == "CHAT_MSG_COMBAT_XP_GAIN" then pcall(xpGain, unit)
  elseif event == "CHAT_MSG_LOOT" then pcall(partyLoot, unit)
  elseif event == "PLAYER_TARGET_CHANGED" then pcall(sweep)
  elseif event == "UNIT_FLAGS" then if unit == "target" then pcall(sweep) end
  elseif event == "PLAYER_REGEN_ENABLED" then
    pcall(sweep)
    if C_Timer and C_Timer.After then C_Timer.After(1.5, function() pcall(sweep) end) end
  else pcall(looted) end
end
ev:SetScript("OnEvent", (RG.PerfWrap and RG.PerfWrap("drop counts", onEvent)) or onEvent)
