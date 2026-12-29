local _, RG = ...
-- Waypath+ character leaderboards: how complete each character is (Completion.lua), against your guild and against
-- every Waypath+ player your add-on has heard of. The user's picks of 2026-12-05 on the "Waypath+ Character completion"
-- canvas, its Leaderboard page: A, two new Character tabs (Guild and Everyone; CharBoard.lua draws them), R3, the top
-- three on a podium, and G3, your place shown nowhere else. Ranked by the whole only; two at the same number: whoever
-- got there first goes first. Your other characters are on your boards too, from their last login, marked as yours.
--
-- There is no server: each copy shares its own character's numbers with the players it can reach and passes on what it
-- has heard, as the Arena board does (ArcadeBoard.lua):
--   your guild      on the guild's add-on channel: at login, when your number changes, and when a guildmate asks
--   your group      when it changes
--   everyone else   on the hidden channel's visits every 15 minutes (PlayShare.lua's, with the Auction House prices)
-- Who's on Guild: those heard on the guild's channel, and anybody heard of who is on the game's guild roster.
-- Messages (prefix WPCB, 254 bytes at most):
--   B|2|class|level|permille|since                   "here are mine": since = when it reached that number (server time)
--   H|name,class,level,permille,since,age;...        "ones I have heard of": age = minutes since that one was heard
-- (Version 2 counts six parts, Quests among them: 2026-12-06. Version 1's B|1 and G| counted five, and are left alone, as
-- are the players heard of in them: a board only compares players counted the same way.)
--   Q|                                               "send me yours" (to the guild, at login)
--   D|1|details                                      "my sets, professions and riding", right after a B| (2026-12-28)
--   X|name,age,details;...                           the same, passed on for a few players heard of
-- details = tiers_professions_riding: "0:1:8:8/0.5:1:3:8_9:300/3:265_2" = Tier 0, the class's first set of that tier,
-- 8 of 8 pieces, ...; Tailoring (PROFS' 9th) at 300, ...; Riding 0 none, 1 Apprentice, 2 Journeyman; "-" = none, or not
-- known. Copies from before v1.107.0 leave D| and X| alone, and send none: the panel says "Not shared yet".
-- The numbers come from each player's own add-on, so the boards are an honour system. The only checks: 0 to 100%, a
-- level from 1 to 60, and 100% (Legend) needs level 60. Someone not heard of for 30 days drops off.
-- Settings > This character > Share my completion (or /wp completion off) stops yours being sent; you still see others.
local PREFIX = "WPCB"
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local CLASS_ID = {}
for i, c in ipairs(CLASSES) do CLASS_ID[c] = i end
local MAX_LEVEL = 60
-- (the main professions by number, as the messages give them: add new ones at the end only)
local PROFS = { "Alchemy", "Blacksmithing", "Enchanting", "Engineering", "Herbalism", "Leatherworking", "Mining", "Skinning", "Tailoring" }
local PROF_ID = {}
for i, p in ipairs(PROFS) do PROF_ID[p] = i end
local KEEP = 30 * 86400          -- someone not heard of for this long drops off
local KEEP_MINE = 90 * 86400     -- one of your characters not logged in for this long drops off your boards
local MAX_ENTRIES = 1500
local GOSSIP_MAX = 5             -- players in one "ones I have heard of"
local PER_SENDER = 5             -- seconds between two messages of a kind taken from the same sender
local FORMAT = 2                 -- the messages' version: what the numbers count (2: six parts, with Quests)
local LAUNCH = 1793833200        -- WoW Forever's launch (November 4 2026): nobody got anywhere before it
local floor, min, max = math.floor, math.min, math.max

local function norm(s) return tostring(s or ""):lower() end
local function validName(n) return type(n) == "string" and #n >= 2 and #n <= 48 and not n:find("[%c,;|]") end

-- Details as text to { tiers = { { tier, nth, have, total } }, profs = { { name, skill } }, riding }; nil when they can't be right
local function readDetails(d)
  if type(d) ~= "string" or #d > 90 then return nil end
  local ts, ps, rs = d:match("^([%d%.:/%-]+)_([%d:/%-]+)_([012%-])$")
  if not ts then return nil end
  local out = { tiers = {}, profs = {}, riding = tonumber(rs) }
  if ts ~= "-" then
    for part in ts:gmatch("[^/]+") do
      local tier, nth, have, total = part:match("^(%d%.?%d?):(%d):(%d%d?):(%d%d?)$")
      nth, have, total = tonumber(nth), tonumber(have), tonumber(total)
      if not tier or total < 1 or total > 19 or have > total or #out.tiers >= 6 then return nil end
      out.tiers[#out.tiers + 1] = { tier = tier, nth = nth, have = have, total = total }
    end
  end
  if ps ~= "-" then
    for part in ps:gmatch("[^/]+") do
      local id, skill = part:match("^(%d+):(%d+)$")
      id, skill = tonumber(id), tonumber(skill)
      if not (id and PROFS[id]) or skill > 300 or #out.profs >= 2 then return nil end
      out.profs[#out.profs + 1] = { name = PROFS[id], skill = skill }
    end
  end
  return out
end
RG.CompBoardDetails = readDetails
-- This character's details, from its completion (RG.Completion's parts)
local function writeDetails(c, class)
  local parts = c and c.parts or {}
  local ts, ps, riding = {}, {}, "-"
  for _, s in ipairs(parts.gear and parts.gear.sets or {}) do
    local tier = tostring(s.tier or ""):match("^Tier (%d%.?%d?)$")
    if tier then
      local n, nth = 0, 1
      for _, o in ipairs((RG.TIER_SETS or {})[class] or {}) do
        if o.tier == s.tier then n = n + 1; if o.name == s.name then nth = n end end
      end
      ts[#ts + 1] = tier .. ":" .. nth .. ":" .. s.have .. ":" .. s.total
    end
  end
  for _, p in ipairs(parts.profs and parts.profs.list or {}) do
    if p.main and p.learned and PROF_ID[p.name] then ps[#ps + 1] = PROF_ID[p.name] .. ":" .. p.skill end
  end
  for _, s in ipairs(parts.level and parts.level.skills or {}) do
    if s.kind == "riding" then riding = s.rank >= 150 and 2 or (s.rank >= 1 and 1 or 0) end
  end
  local d = (#ts > 0 and table.concat(ts, "/") or "-") .. "_" .. (#ps > 0 and table.concat(ps, "/") or "-") .. "_" .. riding
  return readDetails(d) and d or nil
end
RG.__compBoardWrite = writeDetails   -- (the harness's checks)

-- env: db() the account's store; now() server time; me() this character's name; id() its GUID (or nil); guild() its
-- guild's name or nil; sharing() whether its numbers go out; mine() { c = class, l = level, p = permille, d = details } or nil;
-- send(msg, channel); after(seconds, fn); random(a, b)
local function newBoard(env)
  local B = {}
  local lastFrom, lastReply, lastGuildAnswer = {}, -100, -100
  local swept = false   -- (you looked for among the players heard of, once a session)
  local function db()
    local d = env.db()
    d.entries = d.entries or {}
    d.mine = d.mine or {}
    return d
  end
  -- Two forms of a name are one character. WoW Forever gives your own name without its surname ("Plucky"), and a
  -- sender's with it, after a space ("Plucky Recks"; on a realm it's "Name-Realm"). v1.83.0 took your own message
  -- coming back for somebody else's and showed you twice (the user's screenshots and saved board, 2026-12-06).
  local function canon(s) return (norm(s):gsub("[%- ]+", " ")) end
  local function first(c) return c:match("^(%S+)") or c end
  local function sameName(a, b)
    a, b = canon(a), canon(b)
    if a == "" or b == "" then return false end
    if a == b then return true end
    if a:find(" ", 1, true) and b:find(" ", 1, true) then return false end
    return first(a) == first(b)
  end
  -- this character's key among yours: its GUID, which doesn't change; its name where there's none
  local function meKey()
    local id = env.id and env.id()
    if type(id) == "string" and id ~= "" then return "#" .. norm(id) end
    return norm(env.me())
  end
  local function myRecord() return db().mine[meKey()] end
  -- this character's name in its fullest form (the surname, once it's been seen)
  local function myName()
    local n, o = env.me() or "", myRecord()
    if o and o.name and #o.name > #n and sameName(o.name, n) then return o.name end
    return n
  end

  -- is this sender me?
  function B.isMe(sender) return sameName(sender, myName()) end
  -- the names of your characters (this one, and the others from their last login)
  local function mineNames()
    local set = {}
    for _, m in pairs(db().mine) do if m.name then set[canon(m.name)] = true end end
    return set
  end

  -- Your guild's roster as the game lists it (the client below reads it): who's in your guild, heard on its channel or
  -- not. Before it, a guildmate whose numbers only came passed on by others (online while you weren't) never showed on
  -- Guild: the user's saved board, 2026-12-06, Squid Zero and Needmore Beers on Everyone but not on Guild.
  local roster, rosterGuild   -- all: every name; one: one-word names; full: first names of the full ones
  local function inRoster(name)
    if not roster or rosterGuild ~= env.guild() then return false end
    local c = canon(name)
    if c == "" then return false end
    if roster.all[c] then return true end
    if c:find(" ", 1, true) then return roster.one[first(c)] or false end
    return roster.full[c] or false
  end
  -- the roster read: everybody heard of who's in it goes on Guild. complete: every member was read, so one put there
  -- before who isn't in it any more has left. True when the Guild board changed.
  function B.setRoster(names, complete)
    local g = env.guild()
    if not g then roster, rosterGuild = nil, nil; return false end
    local r = { all = {}, one = {}, full = {} }
    for _, n in ipairs(names) do
      local c = canon(n)
      if c ~= "" then
        r.all[c] = true
        if c:find(" ", 1, true) then r.full[first(c)] = true else r.one[c] = true end
      end
    end
    roster, rosterGuild = r, g
    -- (a roster without you in it gives its names some other way than the senders': nobody is taken off then)
    if complete and not inRoster(myName()) then complete = false end
    local moved = false
    for _, e in pairs(db().entries) do
      if inRoster(e.name) then
        if e.g ~= g then e.g, moved = g, true end
      elseif complete and e.g == g then
        e.g, moved = nil, true
      end
    end
    return moved
  end

  -- the numbers a message gives, checked: class id, level, permille, since; nil when they can't be right
  local function check(cid, l, p, s, now)
    cid, l, p, s = tonumber(cid), tonumber(l), tonumber(p), tonumber(s)
    if not (cid and CLASSES[cid] and l and p and s) then return nil end
    l, p, s = floor(l), floor(p), floor(s)
    if l < 1 or l > MAX_LEVEL or p < 0 or p > 1000 then return nil end
    if p >= 1000 and l < MAX_LEVEL then return nil end   -- (Legend needs the top level)
    s = max(LAUNCH, min(s, now))
    return cid, l, p, s
  end

  local function put(name, cid, l, p, s, seen, near, guild)
    if not validName(name) then return false end
    local now = env.now()
    cid, l, p, s = check(cid, l, p, s, now)
    if not cid then return false end
    local d = db()
    local k = norm(name)
    -- (nobody else says what my numbers are, or my other characters')
    if B.isMe(name) or mineNames()[canon(name)] then return false end
    local e = d.entries[k]
    if e and (e.t or 0) >= seen and not near then return false end
    if not e then e = {}; d.entries[k] = e end
    e.name, e.c, e.l, e.p, e.s, e.v = name, CLASSES[cid], l, p, s, FORMAT
    e.t = max(seen, e.t or 0)
    if near then e.near = now end
    if guild then e.g = guild elseif inRoster(name) then e.g = rosterGuild end
    return true
  end

  -- this character's numbers, kept with your other characters'. True when they changed.
  function B.noteMine()
    local m = env.mine()
    local k = meKey()
    local nm = env.me() or ""
    if not (m and CLASS_ID[m.c] and k ~= "" and nm ~= "") then return false end
    local d = db()
    local now = env.now()
    local o = d.mine[k]
    local merged = false
    -- this character kept under another key (its name, or the name's other form): one record, the fullest name
    for k2, x in pairs(d.mine) do
      if k2 ~= k and x.c == m.c and sameName(x.name, nm) then
        merged = true
        if not o then o = x
        elseif x.p == o.p and x.s and (not o.s or x.s < o.s) then o.s = x.s end   -- (it got there at the earlier)
        if #(x.name or "") > #nm then nm = x.name end
        d.mine[k2] = nil
      end
    end
    if o and o.name and #o.name > #nm and sameName(o.name, nm) then nm = o.name end
    local changed = not o or o.p ~= m.p or o.l ~= m.l or o.c ~= m.c or o.name ~= nm or (m.d ~= nil and o.d ~= m.d)
    if not o then o = {} end
    d.mine[k] = o
    if o.p ~= m.p then o.s = now end
    o.name, o.c, o.l, o.p, o.g, o.t = nm, m.c, m.l, m.p, env.guild(), now
    o.s = o.s or now
    o.d = m.d or o.d
    -- (and not among the players heard of: somebody passed you on)
    if changed or merged or not swept then
      swept = true
      for k2, e in pairs(d.entries) do if e.c == m.c and sameName(e.name, nm) then d.entries[k2] = nil end end
    end
    return changed
  end

  function B.announceText()
    local o = myRecord()
    local cid = o and CLASS_ID[o.c]
    if not cid then return nil end
    return table.concat({ "B", FORMAT, cid, o.l, o.p, o.s or env.now() }, "|")
  end
  function B.announce(channel)
    if not env.sharing() then return false end
    B.noteMine()
    local t = B.announceText()
    if not t then return false end
    env.send(t, channel)
    local o = myRecord()
    if o and o.d then env.send("D|1|" .. o.d, channel) end
    return true
  end

  -- another player's details: only for one whose numbers are here, and only when newer than what's kept
  local function putDetails(name, d, seen)
    local e = db().entries[norm(name)]
    if not e or (e.dt or 0) >= seen or not readDetails(d) then return false end
    local moved = e.d ~= d
    e.d, e.dt = d, seen
    return moved
  end
  -- the details of a few players heard of in the last week, picked at random
  function B.detailsText()
    local now, all = env.now(), {}
    for _, e in pairs(db().entries) do
      if e.v == FORMAT and e.d and now - (e.dt or 0) < 7 * 86400 then all[#all + 1] = e end
    end
    local text = "X|"
    for n = 1, min(GOSSIP_MAX, #all) do
      local e = table.remove(all, env.random(1, #all))
      local part = table.concat({ e.name, floor(max(0, now - e.dt) / 60), e.d }, ",")
      if #text + #part + 1 > 240 then break end
      text = text .. (n > 1 and ";" or "") .. part
    end
    return #text > 2 and text or nil
  end

  -- a few of the players heard of in the last week: the three best, and others picked at random
  function B.gossipText(skip)
    local now, all = env.now(), {}
    for k, e in pairs(db().entries) do
      if k ~= skip and e.v == FORMAT and now - (e.t or 0) < 7 * 86400 and CLASS_ID[e.c] then all[#all + 1] = e end
    end
    if #all == 0 then return nil end
    table.sort(all, function(a, b) if a.p ~= b.p then return a.p > b.p end return (a.s or 0) < (b.s or 0) end)
    local pick, rest = {}, {}
    for i, e in ipairs(all) do if i <= 3 then pick[#pick + 1] = e else rest[#rest + 1] = e end end
    while #pick < GOSSIP_MAX and #rest > 0 do pick[#pick + 1] = table.remove(rest, env.random(1, #rest)) end
    local parts = {}
    for _, e in ipairs(pick) do
      parts[#parts + 1] = table.concat({ e.name, CLASS_ID[e.c], e.l, e.p, e.s or LAUNCH, floor(max(0, now - (e.t or now)) / 60) }, ",")
    end
    local text = "H|" .. table.concat(parts, ";")
    while #text > 240 and #parts > 1 do parts[#parts] = nil; text = "H|" .. table.concat(parts, ";") end
    return text
  end

  -- a message from another copy; true when the boards changed
  function B.onMessage(text, sender, channel)
    if type(text) ~= "string" or #text > 254 or type(sender) ~= "string" or sender == "" then return false end
    if B.isMe(sender) then
      -- your own message coming back (the guild's channel sends it to you too): the name it came with is your full one
      local o = myRecord()
      if o and o.name and #sender > #o.name and sameName(o.name, sender) and text == B.announceText() then o.name = sender end
      return false
    end
    local now = env.now()
    local kind = text:sub(1, 2)
    local lk = norm(sender) .. kind
    if lastFrom[lk] and now - lastFrom[lk] < PER_SENDER then return false end
    lastFrom[lk] = now
    if kind == "B|" then
      local c, l, p, s = text:match("^B|" .. FORMAT .. "|(%d)|(%d+)|(%d+)|(%d+)$")
      if not c then return false end
      local e = db().entries[norm(sender)]
      local isNew = not (e and e.near and now - e.near < 1800)
      local ok = put(sender, c, l, p, s, now, true, channel == "GUILD" and env.guild() or nil)
      -- somebody new on the hidden channel or in your group: what you know, and your own (the guild asks at login)
      if ok and isNew and channel ~= "GUILD" and env.sharing() and now - lastReply > 20 then
        lastReply = now
        local t = B.gossipText(norm(sender))
        env.after(1 + env.random(0, 30) / 10, function()
          if t then env.send(t, channel) end
          B.announce(channel)
        end)
      end
      return ok
    elseif kind == "H|" then
      local n, any = 0, false
      for part in text:sub(3):gmatch("[^;]+") do
        n = n + 1
        if n > GOSSIP_MAX + 2 then break end
        local full, c, l, p, s, age = part:match("^([^,]+),(%d),(%d+),(%d+),(%d+),(%d+)$")
        if full and put(full, c, l, p, s, now - min(tonumber(age) or 0, 99999) * 60, false, nil) then any = true end
      end
      return any
    elseif kind == "D|" then
      local d = text:match("^D|1|([^|]+)$")
      return d ~= nil and putDetails(sender, d, now)
    elseif kind == "X|" then
      local n, any = 0, false
      for part in text:sub(3):gmatch("[^;]+") do
        n = n + 1
        if n > GOSSIP_MAX then break end
        local full, age, d = part:match("^([^,]+),(%d+),([^,]+)$")
        if full and putDetails(full, d, now - min(tonumber(age) or 0, 99999) * 60) then any = true end
      end
      return any
    elseif kind == "Q|" then
      if channel == "GUILD" and env.sharing() and now - lastGuildAnswer > 20 then
        lastGuildAnswer = now
        env.after(1 + env.random(0, 40) / 10, function() B.announce("GUILD") end)
      end
    end
    return false
  end

  function B.prune()
    local d, now, n = db(), env.now(), 0
    lastFrom = {}
    for k, e in pairs(d.entries) do
      if now - (e.t or 0) > KEEP or e.v ~= FORMAT then d.entries[k] = nil else n = n + 1 end
    end
    for k, m in pairs(d.mine) do if now - (m.t or 0) > KEEP_MINE then d.mine[k] = nil end end
    if n > MAX_ENTRIES then
      local all = {}
      for k, e in pairs(d.entries) do all[#all + 1] = { k, e.t or 0 } end
      table.sort(all, function(a, b) return a[2] < b[2] end)
      for i = 1, n - MAX_ENTRIES do d.entries[all[i][1]] = nil end
    end
  end

  -- a board, best first: "guild" (heard on your guild's channel, and your characters in it) or "everyone".
  -- Each: { key, name, c, l, p, s, t, near, g, me = this character, mine = another of yours }
  function B.list(which)
    local d, now, g, mk = db(), env.now(), env.guild(), meKey()
    local out, mineSet, me = {}, mineNames(), myName()
    for k, e in pairs(d.entries) do
      if e.v == FORMAT and not mineSet[canon(e.name)] and now - (e.t or 0) <= KEEP and (which ~= "guild" or (g and e.g == g)) and not sameName(e.name, me) then
        out[#out + 1] = { key = k, name = e.name, c = e.c, l = e.l, p = e.p, s = e.s or LAUNCH, t = e.t, near = e.near, g = e.g, d = e.d }
      end
    end
    for k, m in pairs(d.mine) do
      local cur = k == mk
      if cur or which ~= "guild" or (g and m.g == g) then
        out[#out + 1] = { key = k, name = m.name, c = m.c, l = m.l, p = m.p, s = m.s or LAUNCH, t = m.t, g = m.g, d = m.d, me = cur, mine = not cur }
      end
    end
    table.sort(out, function(a, b)
      if a.p ~= b.p then return a.p > b.p end
      if a.s ~= b.s then return a.s < b.s end
      return norm(a.name) < norm(b.name)
    end)
    return out
  end
  function B.count() local n = 0 for _ in pairs(db().entries) do n = n + 1 end return n end
  return B
end
RG.__newCompBoard = newBoard   -- (the harness's checks make several copies talk to each other)
RG.COMP_BOARD_CLASSES = CLASSES

if not (CreateFrame and C_ChatInfo) then return end

-- ---------------------------------------------------------------------------------------------------------------------
-- The real client
-- ---------------------------------------------------------------------------------------------------------------------
RG.OPTIONS = RG.OPTIONS or {}
RG.OPTIONS[#RG.OPTIONS + 1] = { key = "shareCompletion", label = "Share this character's completion, tier sets, professions and riding with my guild and other Waypath+ players", default = true }

local function clock() return (GetServerTime and GetServerTime()) or time() end
local function safe(fn, ...)
  if not fn then return nil end
  local ok, v = pcall(fn, ...)
  if ok and v ~= nil and not (RG.IsSecret and RG.IsSecret(v)) then return v end
end
local function cardsOnly() return RG.CardsOnly and RG.CardsOnly() end

local env = {}
function env.db()
  WaypathDB = WaypathDB or {}
  WaypathDB.compBoard = WaypathDB.compBoard or {}
  return WaypathDB.compBoard
end
function env.now() return clock() end
function env.me() return (RG.ShareMe and RG.ShareMe()) or (UnitName("player") or "") end
function env.id() return (UnitGUID and safe(UnitGUID, "player")) or nil end
function env.guild() return (IsInGuild and IsInGuild() and safe(GetGuildInfo, "player")) or nil end
function env.sharing() return RG.db ~= nil and not cardsOnly() and RG.Opt("shareCompletion") ~= false end
-- (not counted in a fight or inside an instance: counting weighs every dungeon's loot against your gear, tens of
-- milliseconds, and in a dungeon the bags and quest log change all the time. The last count is what's shared there.)
local function busy()
  if InCombatLockdown and InCombatLockdown() then return true end
  local inInst = IsInInstance and IsInInstance()
  return inInst and true or false
end
-- The last numbers counted, used again by every announce (a group, the guild, a visit to the hidden channel) until
-- something that can move them has happened (stale: the events below).
local mineKept, stale = nil, true
function env.mine()
  if not (RG.Completion and RG.db) or busy() then return nil end
  if mineKept and not stale then return mineKept end
  local ok, c = pcall(RG.Completion)
  if not ok or type(c) ~= "table" then return nil end
  local _, cls = UnitClass("player")
  mineKept, stale = { c = cls, l = UnitLevel("player") or 1, p = floor((c.frac or 0) * 1000 + 1e-9), d = writeDetails(c, cls) }, false
  return mineKept
end
function env.send(msg, channel)
  if not msg or (RG.WorldLoading and RG.WorldLoading()) then return end
  if channel == "CHANNEL" then
    local id = RG.ShareChannelId and RG.ShareChannelId() or 0
    if id > 0 then pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "CHANNEL", id) end
  elseif channel and channel ~= "" then
    pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, channel)
  end
end
function env.after(s, fn) if C_Timer and C_Timer.After then C_Timer.After(s, fn) else fn() end end
function env.random(a, b) return math.random(a, b) end

local B = newBoard(env)
RG.CompBoard = B
RG.CompBoardNow = clock
RG.CompBoardGuild = env.guild
RG.CompBoardSharing = env.sharing
-- a name as the boards show it: WoW Forever has no realms, the part after the "-" is the surname ("Plucky-Recks" is
-- Plucky Recks); on a realm, the name alone
function RG.CompBoardName(full)
  full = tostring(full or "")
  local realm = (GetRealmName and safe(GetRealmName)) or ""
  if realm == "" then return (full:gsub("%-", " ", 1)) end
  return full:match("^([^%-]+)") or full
end

-- the boards are open: draw them again (at most every 1.5 seconds)
local function changed()
  local st = RG.UIState
  if st and (st.tab == "charguild" or st.tab == "chareveryone") and RG.RefreshUIQuiet then RG.RefreshUIQuiet() end
end

-- to the guild, at most every two minutes
local lastGuild, guildPending = -1000, false
local function shareGuild()
  if guildPending or not env.guild() then return end
  guildPending = true
  env.after(max(3, 120 - (clock() - lastGuild)), function()
    guildPending = false
    if cardsOnly() then return end
    if B.announce("GUILD") then lastGuild = clock() end
  end)
end
-- to the group, when it changes (at most once a minute)
local lastGroup = -1000
local function groupChannel()
  if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
  if IsInRaid and IsInRaid() then return "RAID" end
  if IsInGroup and IsInGroup() then return "PARTY" end
end
local function shareGroup()
  local ch = groupChannel()
  if not ch or cardsOnly() or clock() - lastGroup < 60 then return end
  if B.announce(ch) then lastGroup = clock() end
end

-- Your guild's roster, for the Guild board (B.setRoster): read when the game says it changed, at most every 30 seconds,
-- not in a fight (a few hundred names, but no work there); asked for once at login. Names come as the senders' do; a
-- "-Realm" on the end is taken off.
local lastRoster, rosterWait = -1000, false
local function readRoster()
  rosterWait = false
  if cardsOnly() or not RG.db or not (env.guild() and GetNumGuildMembers and GetGuildRosterInfo) then return end
  if InCombatLockdown and InCombatLockdown() then return end   -- (the next GUILD_ROSTER_UPDATE brings it back)
  local total = tonumber(safe(GetNumGuildMembers)) or 0
  if total <= 0 then return end   -- (not here yet)
  lastRoster = clock()
  local realm = safe(GetNormalizedRealmName)
  local tail = type(realm) == "string" and realm ~= "" and ("-" .. realm):lower() or nil
  local names = {}
  for i = 1, min(total, 2000) do
    local n = safe(GetGuildRosterInfo, i)
    if type(n) == "string" and n ~= "" then
      if tail and #n > #tail and n:sub(-#tail):lower() == tail then n = n:sub(1, -#tail - 1) end
      names[#names + 1] = n
    end
  end
  local ok, moved = pcall(B.setRoster, names, #names == total)
  if ok and moved then changed() end
end
local function rosterSoon()
  if rosterWait or not env.guild() then return end
  rosterWait = true
  env.after(max(2, 30 - (clock() - lastRoster)), readRoster)
end

-- PlayShare.lua's visits to the hidden channel: whether they're wanted for the boards, and the boards' part of one
-- (called some 20 seconds in, when everybody's there): your own numbers, and a few of the players you've heard of
function RG.CompBoardOn() return env.sharing() end
function RG.CompBoardVisit()
  if not env.sharing() then return end
  B.announce("CHANNEL")
  env.after(8 + math.random(0, 12), function()
    local t = B.gossipText()
    if t then env.send(t, "CHANNEL") end
    local x = B.detailsText()
    if x then env.send(x, "CHANNEL") end
  end)
end

-- Your numbers may have changed (a level, a quest handed in, gear, a recipe, back out of a dungeon): counted once,
-- 20 seconds after the first of them, at most every 2 minutes, never in a fight or inside an instance (then once
-- the fight is over or you're back out). Nothing is counted on a clock or on a loot.
local dirty, waiting, lastCount = false, false, -1000
local GAP, SETTLE = 120, 20
local function count()
  waiting = false
  if not dirty or cardsOnly() or not RG.db then return end
  if busy() then return end   -- (PLAYER_REGEN_ENABLED / PLAYER_ENTERING_WORLD bring it back)
  dirty = false
  lastCount = clock()
  local function finish(whole)
    if not whole then dirty = true; return end   -- (a fight or a dungeon came first: counted after it)
    local ok, moved = pcall(B.noteMine)
    if ok and moved then shareGuild(); changed() end
  end
  -- (the slow parts a few milliseconds a frame first: at once it was a 100 ms frame in the game)
  if RG.CompletionWarm then RG.CompletionWarm(finish, function() return not busy() end) else finish(true) end
end
count = (RG.PerfWrap and RG.PerfWrap("completion boards", count)) or count
local function soon()
  if not dirty or waiting or busy() then return end
  waiting = true
  env.after(max(SETTLE, GAP - (clock() - lastCount)), count)
end
local function mayHaveMoved() dirty, stale = true, true; soon() end

if C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("CHAT_MSG_ADDON")
f:RegisterEvent("GROUP_ROSTER_UPDATE")
f:RegisterEvent("GUILD_ROSTER_UPDATE")
local MOVES = { PLAYER_LEVEL_UP = true, QUEST_TURNED_IN = true, PLAYER_EQUIPMENT_CHANGED = true, NEW_RECIPE_LEARNED = true, SKILL_LINES_CHANGED = true }
for e in pairs(MOVES) do pcall(f.RegisterEvent, f, e) end
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
local groupWait = false
local function onEvent(_, ev, prefix, text, channel, sender)
  if MOVES[ev] then
    mayHaveMoved()
  elseif ev == "PLAYER_ENTERING_WORLD" then
    -- out of a dungeon or raid: its runs, bosses and loot are counted now
    local inInst = IsInInstance and IsInInstance()
    if not inInst and prefix == false and text == false then mayHaveMoved() else soon() end
  elseif ev == "PLAYER_REGEN_ENABLED" then
    soon()
  elseif ev == "GUILD_ROSTER_UPDATE" then
    if not cardsOnly() then rosterSoon() end
  elseif ev == "CHAT_MSG_ADDON" then
    if prefix ~= PREFIX or cardsOnly() then return end
    if RG.IsSecret and (RG.IsSecret(text) or RG.IsSecret(sender)) then return end
    local ok, moved = pcall(B.onMessage, text, sender, channel)
    if ok and moved then changed() end
  elseif ev == "PLAYER_LOGIN" then
    env.after(20 + math.random(0, 10), function()
      if cardsOnly() or not RG.db then return end
      pcall(B.prune)
      pcall(B.noteMine)
      if env.guild() then
        env.send("Q|", "GUILD")
        if B.announce("GUILD") then lastGuild = clock() end
        -- (who's in the guild: the answer comes as GUILD_ROSTER_UPDATE)
        local ask = (C_GuildInfo and C_GuildInfo.GuildRoster) or GuildRoster
        if ask then pcall(ask) end
        rosterSoon()
      end
      shareGroup()
    end)
  elseif ev == "GROUP_ROSTER_UPDATE" then
    if groupWait then return end
    groupWait = true
    env.after(6, function() groupWait = false; shareGroup() end)
  end
end
f:SetScript("OnEvent", (RG.PerfWrap and RG.PerfWrap("completion boards", onEvent)) or onEvent)

-- /wp completion off | on: whether this character's completion is shared. /wp completion: how the boards stand.
local base = SlashCmdList and SlashCmdList.WAYPATH
if base then
  SlashCmdList.WAYPATH = function(msg)
    local cmd, rest = (msg or ""):match("^%s*(%S+)%s*(.-)%s*$")
    if cmd and cmd:lower() == "completion" and RG.db then
      rest = (rest or ""):lower()
      if rest == "off" then
        RG.db.shareCompletion = false
        RG.Print("This character's completion is no longer shared. You still see everyone else's on the Character tabs.")
      elseif rest == "on" then
        RG.db.shareCompletion = true
        RG.Print("This character's completion is shared with your guild and other Waypath+ players.")
        shareGuild()
      else
        local g = env.guild()
        RG.Print(string.format("Completion %s. %d players on your Everyone board%s.", env.sharing() and "shared" or "not shared",
          #B.list("everyone"), g and string.format(", %d on %s's", #B.list("guild"), g) or ""))
        if RG.ShowTab then RG.ShowTab("chareveryone") end
      end
      if RG.RefreshUI then RG.RefreshUI() end
      return
    end
    return base(msg)
  end
end
