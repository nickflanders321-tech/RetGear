local _, RG = ...
-- Waypath+ Auction House gear, shared between players. A full scan leaves a list of every piece of gear on the
-- Auction House with its price (RG.db.ahGear, GearSources.lua): the gear lists' "Auction House" source. A player who
-- never scans had none of it. On a visit to the hidden channel (PlayShare.lua, with the prices of PriceShare.lua) a
-- copy with no list of the last FRESH hours asks for one, and a copy whose own full scan read one answers with the
-- pieces the asker can wear around its level. Nothing shows in chat. The option "Share Auction House prices" stops it.
--
-- Messages (prefix WPAG, 254 bytes at most):
--   G|token|level|weapon kinds|armour kinds|shield    "what gear is on the Auction House for me?" The kinds are the
--                                                     game's item subclass numbers the asker can use, dots between.
--   E|token|age|id:price:n;id:price:n;...             the answer, in as many messages as it takes: the item, its
--                                                     cheapest buyout (copper) and how many are listed, as of age
--                                                     minutes ago.
-- Who answers: a copy whose own full scan is FRESH at once (after a few seconds, each copy its own), one whose scan is
-- up to OLD old after OLD_WAIT seconds more; whoever hears somebody else's answer to a question drops its own. A copy
-- never passes on a list it was given: it was picked for somebody else's class and level.
-- What's sent: per slot the PER_SLOT pieces of the highest item level (the cheaper first on a tie), of those the asker
-- can use and wear within five levels, as GearSources.lua picks them from a scan of your own. The asker's own gear
-- lists then judge them like any other listing.
-- Rules that keep it quiet and honest: a copy gives LISTS_A_VISIT lists a visit; a sender is heard once in SENDER_GAP;
-- an asker takes one sender's answer; a piece priced under what a vendor pays is left out; a listing of your own scan
-- that's as new stays; a shared piece is marked (a.s: its page says another player's scan saw it).
--
-- A random enchant ("of the Bear") isn't told apart here, nor in a scan of your own: this client's item links carry
-- it as a bonus number further along the link, which Auction.lua and GearSources.lua don't read yet (BACKLOG.md).
local PREFIX = "WPAG"
local FRESH = 6 * 3600        -- with a list this new (your own scan's or a shared one) nothing is asked
local OLD = 24 * 3600         -- a scan of your own up to this old still answers
local OLD_WAIT = 14           -- seconds a question waits for a fresh scan before an older one answers it
local PER_SLOT = 12           -- pieces a slot
local LIST_MAX = 220          -- ...and in a list
local LISTS_A_VISIT = 2       -- lists a copy gives in a visit
local MSG = 236               -- characters of a message's list
local GAP = 1.0               -- seconds between two messages it sends
local ASKED = 120             -- seconds an answer to your question is taken
local SENDER_GAP = 600        -- seconds before the same sender's next question is heard

local function pack(head, items, sep)
  local out, cur = {}, nil
  for _, it in ipairs(items) do
    if cur and #head + #cur + #sep + #it > MSG then out[#out + 1] = head .. cur; cur = nil end
    cur = cur and (cur .. sep .. it) or it
  end
  if cur then out[#out + 1] = head .. cur end
  return out
end
local function set(text)
  local t = {}
  for n in tostring(text or ""):gmatch("%d+") do t[tonumber(n)] = true end
  return t
end

-- env: on(), now(), me(), after(seconds, fn), send(text), rand(a, b), changed() (pieces came in), ok(id) whether an
--   item can be auctioned; for asking: wearer() { level, weapons = { kinds }, armor = { kinds }, shield } or nil,
--   newest() when the newest listing it holds was seen, take(id, price, n, when) keep a shared listing (true when
--   kept), vendor(id); for answering: gearAt() when its own full scan read its list, gear() that list as
--   { { id, p, n }, ... }, info(id) -> slot, item class, subclass, is a cloak, level to wear it, item level (nothing
--   while the game hasn't loaded the item); open() whether the channel is there
local function newGearShare(env)
  -- asked: lists asked for; got: pieces taken; gave: lists given; gaveEntries: pieces in them; heard: questions heard
  local S = { asked = 0, got = 0, gave = 0, gaveEntries = 0, heard = 0 }
  local queue, sending = {}, false
  local pending = {}              -- token -> a question waiting for its turn to be answered
  local lastFrom = {}             -- sender -> when its last question was heard
  local given, givenAt = 0, -1e9  -- lists given this visit
  local myTok, askedAt, from, turn = nil, -1e9, nil, 0
  local dirty = false

  local function pump()
    local m = table.remove(queue, 1)
    if not m then sending = false return end
    env.send(m)
    env.after(GAP, pump)
  end
  local function send(text)
    if #queue >= 60 then return end
    queue[#queue + 1] = text
    if not sending then sending = true; env.after(0, pump) end
  end
  S.queued = function() return #queue end
  S.token = function() return myTok end

  -- a short name for this copy's question (its answers carry it): from the player's name and the visit's number
  local function token()
    local h = 7 + turn
    for i = 1, #tostring(env.me()) do h = (h * 31 + tostring(env.me()):byte(i)) % 46656 end
    local D = "0123456789abcdefghijklmnopqrstuvwxyz"
    local a, b, c = math.floor(h / 1296) % 36, math.floor(h / 36) % 36, h % 36
    return D:sub(a + 1, a + 1) .. D:sub(b + 1, b + 1) .. D:sub(c + 1, c + 1)
  end

  -- A visit begins: with no list of the last FRESH hours, ask for one.
  function S.visit()
    if not env.on() then return end
    local now = env.now()
    local newest = env.newest()
    if newest and now - newest <= FRESH and now >= newest then return end
    local me = env.wearer()
    if not me then return end
    turn = turn + 1
    myTok, askedAt, from = token(), now, nil
    S.asked = S.asked + 1
    send(table.concat({ "G", myTok, math.floor(me.level or 1), table.concat(me.weapons or {}, "."), table.concat(me.armor or {}, "."), me.shield and 1 or 0 }, "|"))
  end

  -- can the asker use it? (Core.lua's RG.CanUse, for somebody else's class)
  local function usable(q, class, sub, cloak)
    if class == 2 then
      if sub == 14 then return true end           -- miscellaneous
      if sub == 20 then return false end          -- fishing poles
      return q.weapons[sub] or false
    elseif class == 4 then
      if sub == 0 or cloak then return true end
      if sub == 6 then return q.shield end
      if sub >= 7 then return false end           -- librams, idols, totems: never auctioned
      return q.armor[sub] or false
    end
    return false
  end

  local function give(q)
    if not env.on() or (env.open and not env.open()) then return end
    local now = env.now()
    if now - givenAt > 300 then given, givenAt = 0, now end
    if given >= LISTS_A_VISIT then return end
    local at = env.gearAt()
    if not at or now - at > OLD then return end
    local bySlot, slots = {}, {}
    for _, e in ipairs(env.gear()) do
      local slot, class, sub, cloak, minLevel, ilvl = env.info(e.id)
      if slot and env.ok(e.id) and usable(q, class, sub, cloak) and minLevel <= q.level + 5 and (minLevel >= q.level - 10 or ilvl >= q.level) then
        local t = bySlot[slot]
        if not t then t = {}; bySlot[slot] = t; slots[#slots + 1] = slot end
        t[#t + 1] = { id = e.id, p = e.p, n = e.n, ilvl = ilvl }
      end
    end
    table.sort(slots)
    local out = {}
    for _, slot in ipairs(slots) do
      local t = bySlot[slot]
      table.sort(t, function(x, y)
        if x.ilvl ~= y.ilvl then return x.ilvl > y.ilvl end
        if x.p ~= y.p then return x.p < y.p end
        return x.id < y.id
      end)
      for k = 1, math.min(PER_SLOT, #t) do
        if #out < LIST_MAX then
          out[#out + 1] = t[k].id .. ":" .. math.floor(t[k].p) .. ":" .. math.max(1, math.min(tonumber(t[k].n) or 1, 99999))
        end
      end
    end
    if #out == 0 then return end
    given = given + 1
    S.gave, S.gaveEntries = S.gave + 1, S.gaveEntries + #out
    local head = "E|" .. q.tok .. "|" .. math.max(0, math.floor((now - at) / 60)) .. "|"
    for _, m in ipairs(pack(head, out, ";")) do send(m) end
  end

  function S.onMessage(text, sender)
    if not env.on() or type(text) ~= "string" or type(sender) ~= "string" or sender == "" then return end
    if sender == env.me() or sender:match("^[^-]+") == tostring(env.me()):match("^[^-]+") then return end
    local now = env.now()
    local kind, body = text:match("^(%u)|(.*)$")
    if kind == "G" then
      local tok, level, ws, as, sh = body:match("^(%w+)|(%d+)|([%d%.]*)|([%d%.]*)|(%d)$")
      level = tonumber(level)
      if not tok or #tok > 8 or not level or level < 1 or level > 200 then return end
      if lastFrom[sender] and now - lastFrom[sender] < SENDER_GAP then return end
      lastFrom[sender] = now
      S.heard = S.heard + 1
      local at = env.gearAt()
      if not at or now - at > OLD or now < at then return end
      local q = { tok = tok, level = level, weapons = set(ws), armor = set(as), shield = sh == "1" }
      pending[tok] = q
      -- (after a moment, so that of several copies with a list one answers and the others hear it)
      env.after(env.rand(2, 9) + (now - at > FRESH and OLD_WAIT or 0), function()
        if pending[tok] ~= q then return end
        pending[tok] = nil
        give(q)
      end)
    elseif kind == "E" then
      local tok, age, list = body:match("^(%w+)|(%d+)|(.*)$")
      age = tonumber(age)
      if not tok or not age then return end
      pending[tok] = nil                                  -- somebody is answering that one
      if tok ~= myTok or now - askedAt > ASKED then return end
      if from and from ~= sender then return end          -- one sender's list, not two mixed
      if age * 60 > OLD then return end
      from = sender
      local when, took, k = now - age * 60, 0, 0
      for part in list:gmatch("[^;]+") do
        k = k + 1
        if k > 40 then break end
        local id, price, n = part:match("^(%d+):(%d+):(%d+)$")
        id, price, n = tonumber(id), tonumber(price), tonumber(n)
        if id and price >= 1 and price <= 2e9 and env.ok(id) then
          local floor = env.vendor and env.vendor(id)
          if not (type(floor) == "number" and floor > 0 and price < floor) and env.take(id, price, math.max(1, n), when) then took = took + 1 end
        end
      end
      if took > 0 then
        S.got = S.got + took
        -- (a list comes in a dozen messages: the gear lists are made again once, after the last of them)
        if not dirty then dirty = true; env.after(3, function() dirty = false; env.changed() end) end
      end
    end
  end
  return S
end
RG.__newGearShare = newGearShare   -- (the harness's checks make several copies talk to each other)

if not (CreateFrame and C_ChatInfo) then return end

-- ---------------------------------------------------------------------------------------------------------------------
-- The real client
-- ---------------------------------------------------------------------------------------------------------------------
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant or function() end
local KEEP = 3 * 86400        -- a shared listing older than this is forgotten (GearSources.lua shows none that old)

local env = {}
function env.now() return time() end
function env.me() return RG.ShareMe and RG.ShareMe() or (UnitName("player") or "") end
function env.on() return RG.PriceShareOn ~= nil and RG.PriceShareOn() and RG.db ~= nil end
function env.ok(id) return not (RG.NeverAuctioned and RG.NeverAuctioned(id)) end
function env.open() return (RG.ShareChannelId and RG.ShareChannelId() or 0) > 0 end
function env.after(s, fn) if C_Timer and C_Timer.After then C_Timer.After(s, fn) else fn() end end
function env.rand(a, b) return math.random(a, b) end
function env.vendor(id)
  if not RG.ItemInfo then return nil end
  local ok, v = pcall(function() return (select(11, RG.ItemInfo(id))) end)
  return ok and type(v) == "number" and v or nil
end
function env.send(msg)
  local id = RG.ShareChannelId and RG.ShareChannelId() or 0
  if id <= 0 then return end
  pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "CHANNEL", id)
end
function env.changed()
  -- (and the listings nobody shows any more go)
  local store, now = RG.db and RG.db.ahGear, time()
  if type(store) == "table" then
    for key, a in pairs(store) do if type(a) == "table" and a.s and now - (a.t or 0) > KEEP then store[key] = nil end end
  end
  if RG.GearSourcesChanged then RG.GearSourcesChanged() end
  if RG.RefreshUI then RG.RefreshUI() end
end

-- what this character can use, as the question says it
function env.wearer()
  local C = RG.ActiveClass
  if not (C and type(C.weapons) == "table") then return nil end
  local lvl = UnitLevel("player") or 1
  local armor = {}
  for sub, from in pairs(C.armor or {}) do if type(from) == "number" and lvl >= from then armor[#armor + 1] = sub end end
  table.sort(armor)
  return { level = lvl, weapons = C.weapons, armor = armor, shield = C.shield and true or false }
end

-- the list a full scan of your own left (not the pieces another player shared), looked over at most every 30 seconds:
-- when it was read, the newest listing of any kind, and the pieces by item
local seen = { at = -1e9 }
local function look()
  local now = GetTime and GetTime() or 0
  if now - seen.at < 30 and seen.store == (RG.db and RG.db.ahGear) then return seen end
  seen = { at = now, store = RG.db and RG.db.ahGear, list = {} }
  local byId = {}
  for _, a in pairs(seen.store or {}) do
    if type(a) == "table" and type(a.t) == "number" then
      if not seen.newest or a.t > seen.newest then seen.newest = a.t end
      local id = not a.s and type(a.p) == "number" and tonumber(tostring(a.l):match("^item:(%d+)"))
      if id then
        if not seen.own or a.t > seen.own then seen.own = a.t end
        local e = byId[id]
        if not e then e = { id = id, p = a.p, n = tonumber(a.n) or 1 }; byId[id] = e; seen.list[#seen.list + 1] = e
        else e.n = e.n + (tonumber(a.n) or 1); if a.p < e.p then e.p = a.p end end
      end
    end
  end
  return seen
end
function env.newest() return look().newest end
function env.gearAt() return look().own end
local loads = 0
function env.gear() loads = 0; return look().list end
function env.info(id)
  local _, _, _, loc, _, class, sub = GetItemInfoInstant(id)
  local slot = loc and RG.LOC_GUIDE and RG.LOC_GUIDE[loc]
  if not slot or (class ~= 2 and class ~= 4) then return nil end
  local name, _, _, ilvl, minLevel = GetItemInfo(id)
  if not name then
    -- not loaded: asked for a few at a time (the next list has them), not a thousand at once
    if loads < 60 and RG.RequestItem then loads = loads + 1; RG.RequestItem(id) end
    return nil
  end
  return slot, class, sub or -1, loc == "INVTYPE_CLOAK", minLevel or 1, ilvl or 0
end
-- a shared listing goes among the scan's own (the key a scan gives a plain piece), unless yours is as new
function env.take(id, price, n, when)
  if not RG.db then return false end
  local store = RG.db.ahGear
  if type(store) ~= "table" then store = {}; RG.db.ahGear = store end
  local key = "item:" .. id .. "::::::"
  local cur = store[key]
  if type(cur) == "table" and (cur.t or 0) >= when then return false end
  store[key] = { l = key, p = price, n = n, t = when, s = 1 }
  seen.at = -1e9
  return true
end

local S
local function share() if not S then S = newGearShare(env); RG.GearSharing = S end return S end
share()
-- (PlayShare.lua calls RG.PriceShareVisit a few seconds into each visit to the channel: the gear question goes with it)
local priceVisit = RG.PriceShareVisit
function RG.PriceShareVisit()
  pcall(share().visit)
  if priceVisit then priceVisit() end
end

if C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
local f = CreateFrame("Frame")
f:RegisterEvent("CHAT_MSG_ADDON")
local function onEvent(_, _, prefix, text, _, sender)
  if prefix ~= PREFIX then return end
  pcall(share().onMessage, text, sender)
end
f:SetScript("OnEvent", (RG.PerfWrap and RG.PerfWrap("gear sharing", onEvent)) or onEvent)
