local _, RG = ...
-- Waypath+ play log sharing (design: tools/learn/README.md, "Sharing"). Every copy passes play logs (PlayLog.lua) on to
-- the other Waypath+ players it meets on a hidden channel, so they reach the owner's collector characters without
-- anyone pasting anything. Nothing shows in chat. The option "Help improve the guide" (or /wp learn off) stops it.
--
-- A run is cut into chunks: chunk 0 is its header, chunk c (1, 2, ...) holds events (c-1)*20+1 .. c*20. Only full
-- chunks are sent (and the last one once the run is finished), so a chunk never changes and copies can't disagree
-- about one. Messages (prefix WPPL, 254 bytes at most):
--   H|role|unsent                 "here": role c = collector, p = player; unsent = chunks it has that the collector hasn't
--   W|runId,runId,...             to a collector, whispered: "what do you have of these runs?"
--   K|runId:ranges;runId:ranges   "the collector has these chunks" (ranges like 0-14,16)
--   P|runId|c|i|n|text            part i of n of chunk c of a run
-- A copy keeps its own runs for good (they're the player's own log) and carries up to MAX_CARRY characters of other
-- players' chunks, dropping the ones a collector has first, then the oldest. A collector (/wp learn collect) keeps
-- every chunk it hears; tools/learn/ingest.py reads them from its saved variables.
local PREFIX = "WPPL"
local CHANNEL = "WaypathPL"
local PER_CHUNK = 20            -- events in a chunk
local PART = 200                -- characters of chunk text in one message
local MAX_CARRY = 300000        -- characters of other players' chunks a copy carries
local PER_VISIT = 12            -- chunk messages a copy broadcasts in one visit
local PER_WHISPER = 40          -- chunk messages it whispers to a collector in one visit
local GAP = 0.8                 -- seconds between two messages it sends
local SENDER_MAX = 150          -- messages accepted from one sender in 10 minutes

local function okId(s) return type(s) == "string" and s:match("^[0-9a-z]+$") and #s == 8 end
local function okText(s) return type(s) == "string" and not s:find("[^%w,;%.%-%+ ]") end

-- "0-3,5" <-> { [0] = true, [1] = true, [2] = true, [3] = true, [5] = true }
local function ranges(set)
  local list = {}
  for c in pairs(set) do list[#list + 1] = c end
  table.sort(list)
  local out, i = {}, 1
  while list[i] do
    local a, b = list[i], list[i]
    while list[i + 1] == b + 1 do i = i + 1; b = list[i] end
    out[#out + 1] = a == b and tostring(a) or (a .. "-" .. b)
    i = i + 1
  end
  return table.concat(out, ",")
end
local function unrange(s, into)
  into = into or {}
  for part in (s or ""):gmatch("[^,]+") do
    local a, b = part:match("^(%d+)%-(%d+)$")
    a, b = tonumber(a or part), tonumber(b or a or part)
    if a and b and b >= a and b - a < 2000 then for c = a, b do into[c] = true end end
  end
  return into
end

local function newShare(env)
  local S = {}
  local function L()
    local l = env.db()
    l.runs, l.carry, l.carryT, l.acked = l.runs or {}, l.carry or {}, l.carryT or {}, l.acked or {}
    return l
  end
  local queue, sending = {}, false
  local parts = {}            -- sender|run|c -> { n, got, [i] = text, t }
  local fromCount, fromReset = {}, 0
  S.heard = {}                -- sender -> time heard (this session)
  function S.heardN() local k = 0 for _ in pairs(S.heard) do k = k + 1 end return k end

  -- the chunks of one of this account's runs that are complete: { [c] = text }
  function S.ownChunks(run)
    local out = {}
    local h = { "H", run.v or "?", run.race or "?", run.class or "?", run.fac or "?", run.lvl or 0,
      tostring(run.realm or ""):match("%d+") or "", run.day or 0 }
    out[0] = table.concat(h, ",")
    local ev = run.ev or {}
    local n = math.floor(#ev / PER_CHUNK)
    if run.done and #ev % PER_CHUNK > 0 then n = n + 1 end
    for c = 1, n do
      local t = {}
      for i = (c - 1) * PER_CHUNK + 1, math.min(#ev, c * PER_CHUNK) do t[#t + 1] = ev[i] end
      out[c] = table.concat(t, ";")
    end
    return out
  end
  -- what this copy holds of a run: own (from the log) or carried
  function S.held(id)
    local l = L()
    if l.runs[id] then return S.ownChunks(l.runs[id]) end
    return l.carry[id] or {}
  end
  -- chunks the collector doesn't have yet: { { id, c, text, own }, ... }, own runs first
  function S.pending(only)
    local l, out = L(), {}
    if env.collector() then return out end
    local function add(id, chunks, own)
      if only and not only[id] then return end
      local ack = l.acked[id] or {}
      local cs = {}
      for c in pairs(chunks) do if not ack[c] then cs[#cs + 1] = c end end
      table.sort(cs)
      for _, c in ipairs(cs) do out[#out + 1] = { id, c, chunks[c], own } end
    end
    for id, run in pairs(l.runs) do add(id, S.ownChunks(run), true) end
    for id, chunks in pairs(l.carry) do add(id, chunks, false) end
    return out
  end

  -- sending: one message every GAP seconds
  local function pump()
    local m = table.remove(queue, 1)
    if not m then sending = false return end
    env.send(m[1], m[2], m[3])
    env.after(GAP, pump)
  end
  local function send(text, channel, target)
    if #queue >= 120 then return end
    queue[#queue + 1] = { text, channel, target }
    if not sending then sending = true; env.after(0, pump) end
  end
  S.queued = function() return #queue end
  local function sendChunk(id, c, text, channel, target)
    local n = math.max(1, math.ceil(#text / PART))
    for i = 1, n do send(table.concat({ "P", id, c, i, n, text:sub((i - 1) * PART + 1, i * PART) }, "|"), channel, target) end
    return n
  end
  -- up to max messages' worth of pending chunks (own first, then the least recently sent)
  local lastSent = {}
  local function sendPending(list, max, channel, target)
    table.sort(list, function(a, b)
      if a[4] ~= b[4] then return a[4] end
      local ta, tb = lastSent[a[1] .. "." .. a[2]] or 0, lastSent[b[1] .. "." .. b[2]] or 0
      if ta ~= tb then return ta < tb end
      if a[1] ~= b[1] then return a[1] < b[1] end
      return a[2] < b[2]
    end)
    local used, now = 0, env.now()
    for _, p in ipairs(list) do
      local cost = math.max(1, math.ceil(#p[3] / PART))
      -- (sent in the last two minutes, to a collector or the channel: not again before an answer can come)
      if now - (lastSent[p[1] .. "." .. p[2]] or -1000) < 120 then cost = 0 end
      if cost > 0 then
        if used + cost > max then break end
        used = used + sendChunk(p[1], p[2], p[3], channel, target)
        lastSent[p[1] .. "." .. p[2]] = now
      end
    end
    return used
  end

  function S.hello(channel)
    if not env.on() then return end
    send("H|" .. (env.collector() and "c" or "p") .. "|" .. #S.pending(), channel)
  end
  -- a visit's broadcast: some chunks for the other copies present to carry on
  function S.broadcast(channel)
    if not env.on() or env.collector() or not next(S.heard) then return 0 end
    return sendPending(S.pending(), PER_VISIT, channel)
  end
  -- a collector says what it has of the runs it heard from lately
  function S.acks(channel, ids)
    local l = L()
    local items = {}
    for id in pairs(ids or l.carryT) do
      local r = ranges(S.held(id))
      -- (a run it was asked about and has nothing of is answered too: "id:", so the asker sends all of it)
      if r ~= "" or ids then items[#items + 1] = id .. ":" .. r end
    end
    table.sort(items)
    local cur = "K|"
    for _, it in ipairs(items) do
      if #cur + #it + 1 > 250 then send(cur, channel.c, channel.t); cur = "K|" end
      cur = cur .. (cur == "K|" and "" or ";") .. it
    end
    if cur ~= "K|" then send(cur, channel.c, channel.t) end
  end

  local function put(id, c, text)
    local l = L()
    if l.runs[id] then return end                      -- one of this account's own runs
    local ch = l.carry[id] or {}
    if ch[c] then return end
    if not env.collector() and (l.acked[id] or {})[c] then return end   -- the collector has it: no need to carry
    ch[c] = text
    l.carry[id], l.carryT[id] = ch, env.now()
    S.dirty = (S.dirty or 0) + #text
    if not env.collector() and S.dirty > 20000 then S.dirty = 0; S.trim() end
  end
  -- keep what's carried under MAX_CARRY: chunks a collector has go first, then the runs heard of longest ago
  function S.trim()
    local l = L()
    if env.collector() then return end
    local total, runs = 0, {}
    for id, ch in pairs(l.carry) do
      local ack = l.acked[id] or {}
      for c, t in pairs(ch) do
        if ack[c] then ch[c] = nil else total = total + #t end
      end
      if next(ch) == nil then l.carry[id], l.carryT[id] = nil, nil else runs[#runs + 1] = id end
    end
    table.sort(runs, function(a, b) return (l.carryT[a] or 0) < (l.carryT[b] or 0) end)
    for _, id in ipairs(runs) do
      if total <= MAX_CARRY then break end
      for _, t in pairs(l.carry[id]) do total = total - #t end
      l.carry[id], l.carryT[id] = nil, nil
    end
    -- acks for runs nobody carries any more and that aren't this account's own
    for id in pairs(l.acked) do if not l.carry[id] and not l.runs[id] then l.acked[id] = nil end end
  end

  function S.onMessage(text, sender, channel)
    if not env.on() then return end
    if type(text) ~= "string" or #text > 254 or type(sender) ~= "string" or sender == "" or sender == env.me() then return end
    local now = env.now()
    if now - fromReset > 600 then fromCount, fromReset = {}, now end
    fromCount[sender] = (fromCount[sender] or 0) + 1
    if fromCount[sender] > SENDER_MAX then return end
    local kind = text:sub(1, 2)
    if kind == "H|" then
      local role, unsent = text:match("^H|([cp])|(%d+)$")
      if not role then return end
      local first = not S.heard[sender]
      S.heard[sender] = now
      if role == "c" and not env.collector() then
        -- a collector: ask it what it has of everything this copy would send
        local ids, seen = {}, {}
        for _, p in ipairs(S.pending()) do if not seen[p[1]] then seen[p[1]] = true; ids[#ids + 1] = p[1] end end
        local cur = "W|"
        for _, id in ipairs(ids) do
          if #cur + 9 > 250 then send(cur, "WHISPER", sender); cur = "W|" end
          cur = cur .. (cur == "W|" and "" or ",") .. id
        end
        if cur ~= "W|" then send(cur, "WHISPER", sender) end
      elseif first and channel ~= "WHISPER" and S.heardN() <= 20 then
        S.hello(channel)   -- (so a copy that joined later knows this one is here too)
      end
    elseif kind == "W|" then
      if not env.collector() then return end
      local ids = {}
      for id in text:sub(3):gmatch("[^,]+") do if okId(id) then ids[id] = true end end
      S.acks({ c = "WHISPER", t = sender }, ids)
      S.asked = S.asked or {}
      S.asked[sender] = now
    elseif kind == "K|" then
      local l = L()
      local mine = {}
      for item in text:sub(3):gmatch("[^;]+") do
        local id, r = item:match("^([0-9a-z]+):([%d,%-]*)$")
        if okId(id) then
          l.acked[id] = unrange(r, l.acked[id] or {})
          mine[id] = true
        end
      end
      -- the collector's answer to this copy's question: send what it's missing of those runs
      if channel == "WHISPER" and not env.collector() then
        sendPending(S.pending(mine), PER_WHISPER, "WHISPER", sender)
      end
    elseif kind == "P|" then
      local id, c, i, n, part = text:match("^P|([0-9a-z]+)|(%d+)|(%d+)|(%d+)|(.*)$")
      c, i, n = tonumber(c), tonumber(i), tonumber(n)
      if not (okId(id) and c and i and n and c <= 2000 and n >= 1 and n <= 8 and i >= 1 and i <= n and okText(part)) then return end
      if c == 0 and not part:find("^H,") and i == 1 then return end
      local k = sender .. "|" .. id .. "|" .. c
      local b = parts[k]
      if not b or b.n ~= n or now - b.t > 300 then b = { n = n, got = 0, t = now }; parts[k] = b end
      if not b[i] then b[i] = part; b.got = b.got + 1 end
      if b.got == n then
        parts[k] = nil
        local whole = table.concat(b, "", 1, n)
        put(id, c, whole)
        if env.collector() then S.got = S.got or {}; S.got[id] = true end
      end
    end
  end
  -- a collector, near the end of a visit: what it has of the runs it heard this visit (so carriers drop them)
  function S.collectorAcks(channel)
    if not (env.on() and env.collector() and S.got and next(S.got)) then return end
    S.acks({ c = channel }, S.got)
    S.got = nil
  end
  function S.status()
    local l = L()
    local carried, chunks, chars = 0, 0, 0
    for _, ch in pairs(l.carry) do carried = carried + 1; for _, t in pairs(ch) do chunks = chunks + 1; chars = chars + #t end end
    return { carried = carried, chunks = chunks, chars = chars, pending = #S.pending(), heard = S.heard }
  end
  return S
end
RG.__newShare = newShare   -- (the harness's checks make several copies talk to each other)

if not (CreateFrame and C_ChatInfo) then return end

-- ---------------------------------------------------------------------------------------------------------------------
-- The real client
-- ---------------------------------------------------------------------------------------------------------------------
RG.OPTIONS = RG.OPTIONS or {}
RG.OPTIONS[#RG.OPTIONS + 1] = { key = "learnShare", label = "Help improve the guide: share your quest order and timing, and how often quest items dropped for you (no names), with other Waypath+ players", default = true }

local function store()
  if not WaypathDB then return {} end
  WaypathDB.learn = WaypathDB.learn or {}
  return WaypathDB.learn
end
local env = {}
function env.db() return store() end
function env.now() return time() end
function env.me()
  local n, r = UnitFullName and UnitFullName("player")
  return (n and r and r ~= "") and (n .. "-" .. r) or (UnitName("player") or "")
end
function env.collector() return store().collect == true end
function env.on()
  if RG.CardsOnly and RG.CardsOnly() then return false end
  return RG.db ~= nil and not store().off and RG.Opt("learnShare") ~= false
end
function env.after(s, fn) if C_Timer and C_Timer.After then C_Timer.After(s, fn) else fn() end end
local function chanId() local id = GetChannelName and GetChannelName(CHANNEL); return tonumber(id) or 0 end
-- (the Auction House price sharing, PriceShare.lua, talks on the same channel during the same visits)
RG.ShareChannelId, RG.ShareMe = chanId, env.me
local function pricesOn() return RG.PriceShareOn and RG.PriceShareOn() or false end
function env.send(msg, channel, target)
  if not msg then return end
  if channel == "CHANNEL" then
    local id = chanId(); if id <= 0 then return end
    pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "CHANNEL", id)
  elseif channel == "WHISPER" then
    if target and target ~= "" then pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "WHISPER", target) end
  end
end

local S
local function share() if not S then S = newShare(env); RG.Share = S end return S end

if C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
-- keep the hidden channel out of the chat windows (as the leaderboard's, ArcadeBoard.lua)
if ChatFrame_AddMessageEventFilter then
  local function filter(_, _, _, _, _, chStr, _, _, _, _, chBase)
    if chBase == CHANNEL or (type(chStr) == "string" and chStr:find(CHANNEL, 1, true)) then return true end
  end
  for _, ev in ipairs({ "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER", "CHAT_MSG_CHANNEL_JOIN", "CHAT_MSG_CHANNEL_LEAVE" }) do
    pcall(ChatFrame_AddMessageEventFilter, ev, filter)
  end
end
local joined = false
local function joinCh()
  if joined or not JoinChannelByName then return end
  pcall(JoinChannelByName, CHANNEL); joined = true
  if ChatFrame_RemoveChannel then for i = 1, (NUM_CHAT_WINDOWS or 10) do local f = _G["ChatFrame" .. i]; if f then pcall(ChatFrame_RemoveChannel, f, CHANNEL) end end end
end
local function leaveCh() if joined and LeaveChannelByName then pcall(LeaveChannelByName, CHANNEL) end joined = false end

-- A visit of 85 seconds every 15 minutes, on the clock and 7.5 minutes after the leaderboard's (so the two don't share
-- a minute), only once the game's own channels are in (General and Trade keep /1 and /2), not in combat or an instance.
local sessionEnd, enteredAt = 0, 0
local function defaultChannelsReady()
  if not GetChannelList or GetTime() - enteredAt > 120 then return true end
  local ok, first = pcall(GetChannelList)
  return ok and first ~= nil
end
local COMBAT_TRIES = 5   -- a visit that would begin in a fight waits for it to end: this many times, 5 seconds apart
-- (the Character leaderboards, CompletionBoard.lua, talk on the same visits)
local function boardOn() return RG.CompBoardOn and RG.CompBoardOn() or false end
local function startSession(atOnce)
  if not (env.on() or pricesOn() or boardOn()) or sessionEnd > GetTime() then return end
  sessionEnd = GetTime() + 85
  local function begin(waited)
    -- (in a fight when the visit begins: it used to be given up, and the next was 15 minutes on. While questing you're
    -- in a fight half the time, so half the visits were missed)
    if InCombatLockdown and InCombatLockdown() then
      if waited < COMBAT_TRIES * 5 then env.after(5, function() begin(waited + 5) end) else sessionEnd = 0 end
      return
    end
    if IsInInstance then local inst, kind = IsInInstance(); if inst and kind ~= "none" then sessionEnd = 0 return end end
    if not defaultChannelsReady() then sessionEnd = 0 return end
    sessionEnd = GetTime() + 85
    local s = share()
    s.heard = {}
    joinCh()
    if env.on() then
      env.after(6, function() s.hello("CHANNEL") end)
      env.after(20, function() s.broadcast("CHANNEL") end)
      env.after(55, function() s.collectorAcks("CHANNEL") end)
    end
    -- Auction House prices: ask for the ones this character is missing (the answers come over the next half minute).
    -- Not before 25 seconds in: players arrive up to 20 seconds apart, and one who isn't in yet can't hear the question.
    -- (One who came late after a fight asks sooner: the others are in by then, and leave 80 seconds after they came.)
    if pricesOn() and RG.PriceShareVisit then env.after(math.max(5, 25 - waited), RG.PriceShareVisit) end
    -- the leaderboards: your completion and a few you've heard of, once everybody's in
    if boardOn() and RG.CompBoardVisit then env.after(math.max(5, 22 - waited), RG.CompBoardVisit) end
    -- (80 seconds in the channel, not 70: the price answers come in turns now, the last of them 20 seconds after
    -- a question)
    env.after(80, function() leaveCh() end)
  end
  env.after(atOnce and 0 or math.random(0, 15), function() begin(0) end)
end

local f = CreateFrame("Frame")
f:RegisterEvent("CHAT_MSG_ADDON")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("PLAYER_LEAVING_WORLD")
local function onEvent(_, ev, prefix, text, channel, sender)
  if ev == "CHAT_MSG_ADDON" then
    if prefix ~= PREFIX then return end
    pcall(share().onMessage, text, sender, channel)
  elseif ev == "PLAYER_ENTERING_WORLD" then
    if prefix then enteredAt = GetTime() end   -- (first argument: isInitialLogin)
  elseif ev == "PLAYER_LEAVING_WORLD" then
    sessionEnd = 0
    if C_Timer and C_Timer.After then C_Timer.After(8, leaveCh) else leaveCh() end
  end
end
f:SetScript("OnEvent", (RG.PerfWrap and RG.PerfWrap("play log sharing", onEvent)) or onEvent)
local acc, lastSlot = 0, -1
-- The visits are on the server's clock, the same for everybody. They were on the computer's: a player whose clock is
-- a minute or two off came when the others had left, and never met anyone.
local function clock() return (GetServerTime and GetServerTime()) or time() end
local function onUpdate(_, dt)
  acc = acc + (dt or 0)
  if acc < 5 then return end
  acc = 0
  local slot = math.floor((clock() - 450) / 900)
  if lastSlot < 0 then lastSlot = slot end
  if slot ~= lastSlot then lastSlot = slot; startSession() end
end
f:SetScript("OnUpdate", (RG.PerfWrap and RG.PerfWrap("play log sharing", onUpdate)) or onUpdate)

-- /wp learn share: what's being passed on.  /wp learn collect on|off: this account keeps every chunk it hears and tells
-- the others what it has (the owner's characters).
local base = SlashCmdList.WAYPATH
SlashCmdList.WAYPATH = function(msg)
  local cmd, rest = (msg or ""):match("^%s*(%S+)%s*(.-)%s*$")
  if cmd and cmd:lower() == "learn" then
    rest = (rest or ""):lower()
    if rest == "share" then
      local st = share().status()
      local heard = 0
      for _ in pairs(st.heard) do heard = heard + 1 end
      RG.Print(string.format("Sharing %s%s. %d chunks to pass on, carrying %d chunks of %d other players' runs (%d KB). %d Waypath+ players heard on the last visit.",
        env.on() and "on" or "off", env.collector() and " (collector)" or "", st.pending, st.chunks, st.carried, math.floor(st.chars / 1024), heard))
      return
    elseif rest == "collect on" or rest == "collect off" then
      store().collect = (rest == "collect on") or nil
      RG.Print("Collector " .. (store().collect and "on: this account keeps every play log chunk it hears." or "off."))
      return
    elseif rest == "visit" then
      sessionEnd = 0; startSession(true); RG.Print("Visiting the sharing channel now.")
      return
    end
  end
  return base(msg)
end
