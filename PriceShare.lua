local _, RG = ...
-- Waypath+ Auction House prices, shared between players. On each visit to the hidden channel (PlayShare.lua: 85
-- seconds every 15 minutes, everyone at the same time) a copy asks for the prices it's missing, and the copies that
-- scanned the Auction House lately answer. Nothing shows in chat. The option "Share Auction House prices" stops it.
--
-- Messages (prefix WPAH, 254 bytes at most):
--   Q|id,id,...                          "who has a price for these items?" (what this character watches and carries,
--                                        with no price or one older than STALE)
--   A|id:price:value:age:n;...           answers: the cheapest listing and the value of the listings (copper, value 0
--                                        when not known), how many minutes ago it was seen, how many were listed
-- Rules that keep it honest and quiet:
--   * only prices from your own scans are passed on (never one that was shared with you), and only fresh ones;
--   * a shared price never replaces one that's as new, and one far off a price of your own (FAR times) is left alone;
--   * a shared price is marked (rec.src = "s": the tooltip says "shared"), isn't added to the item's days of history,
--     and your own next scan checks the item as if it had no price;
--   * an item somebody already answered this visit isn't answered again; a sender is only heard so often.
-- Players don't arrive at the same second. A question heard before your own visit's turn to ask is still answered
-- (it used to be forgotten the moment you asked: a player who came a few seconds after the asker gave nothing).
local PREFIX = "WPAH"
local STALE = 6 * 3600        -- a price older than this is asked for, and isn't offered
local ASK_MAX = 80            -- items asked for in a visit
local ANSWER_MAX = 60         -- prices answered in a visit
local MSG = 240               -- characters of a message's list
local GAP = 0.8               -- seconds between two messages it sends
local SENDER_MAX = 60         -- messages accepted from one sender in 10 minutes
local FAR = 5                 -- a shared price this many times off a price of your own is left alone
local DAY = 86400
local ANSWERED = 120          -- seconds an answered item stays answered (a visit lasts 70)

-- lists of text packed into messages of MSG characters at most: head .. item .. sep .. item ...
local function pack(head, items, sep)
  local out, cur = {}, nil
  for _, it in ipairs(items) do
    if cur and #cur + #sep + #it > MSG then out[#out + 1] = head .. cur; cur = nil end
    cur = cur and (cur .. sep .. it) or it
  end
  if cur then out[#out + 1] = head .. cur end
  return out
end

-- env: prices() the price records, wants() the item ids this character wants prices for (most wanted first),
--   ok(id) whether an item can be on the Auction House at all, now(), me(), on(), after(seconds, fn), send(text),
--   rand(a, b), changed() (prices came in)
local function newPriceShare(env)
  local S = { got = 0, gave = 0, askedFor = 0, heard = 0 }
  local queue, sending = {}, false
  local answered = {}           -- item -> when somebody answered it (this visit: for ANSWERED seconds)
  local asked = {}              -- item -> true: somebody asked for it, and it hasn't been answered
  local answering = false
  local fromCount, fromReset = {}, 0
  local function done(id, now) local t = answered[id]; return t ~= nil and now - t < ANSWERED end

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

  -- a price of your own that's worth passing on
  local function mine(rec, now)
    return type(rec) == "table" and not rec.src and not rec.none and type(rec.price) == "number" and rec.price >= 1
      and now - (rec.seen or rec.t or 0) <= STALE
  end

  -- A visit begins: ask for what's missing.
  function S.visit()
    -- (what others have asked you in the last seconds stays: it's answered in a moment)
    local now = env.now()
    for id, t in pairs(answered) do if now - t >= ANSWERED then answered[id] = nil end end
    if not env.on() then return end
    local P, ids, seen = env.prices(), {}, {}
    for _, id in ipairs(env.wants()) do
      local rec = P[id]
      if #ids < ASK_MAX and not seen[id] and env.ok(id) and (type(rec) ~= "table" or now - (rec.t or 0) > STALE) then
        seen[id] = true; ids[#ids + 1] = tostring(id)
      end
    end
    S.askedFor = #ids
    for _, m in ipairs(pack("Q|", ids, ",")) do send(m) end
  end

  local function answer()
    answering = false
    if not env.on() then return end
    local P, now, out = env.prices(), env.now(), {}
    local ids = {}
    for id in pairs(asked) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
      local rec = P[id]
      if #out < ANSWER_MAX and not done(id, now) and mine(rec, now) then
        answered[id] = now
        local v = (rec.v and rec.vt and now - rec.vt <= STALE) and rec.v or 0
        out[#out + 1] = table.concat({ id, math.floor(rec.price), math.floor(v),
          math.max(0, math.floor((now - (rec.seen or rec.t)) / 60)), math.max(0, math.min(tonumber(rec.n) or 0, 99999)) }, ":")
      end
    end
    asked = {}
    S.gave = S.gave + #out
    for _, m in ipairs(pack("A|", out, ";")) do send(m) end
  end

  -- one answered price: kept unless yours is as new, or it's far off a price of your own
  local function accept(id, price, value, age, n)
    if not env.ok(id) or price < 1 or price > 2e9 or age * 60 > STALE then return false end
    local P, now = env.prices(), env.now()
    local when = now - age * 60
    local rec = P[id]
    if type(rec) ~= "table" then rec = nil end
    if rec then
      local t0 = rec.seen or rec.t or 0
      if t0 >= when - 1800 then return false end
      local p0 = rec.price or rec.last
      if not rec.src and p0 and p0 > 0 and now - t0 < 7 * DAY and (price > p0 * FAR or price * FAR < p0) then return false end
    end
    -- (a value that makes no sense beside the cheapest listing is left out: the cheapest is the price then)
    if value < price or value > price * FAR then value = nil end
    P[id] = { price = price, last = price, t = when, seen = when, n = n, v = value, vt = value and when or nil,
      src = "s", d = rec and rec.d or nil }
    return true
  end

  function S.onMessage(text, sender)
    if not env.on() or type(text) ~= "string" or type(sender) ~= "string" or sender == "" then return end
    if sender == env.me() or sender:match("^[^-]+") == tostring(env.me()):match("^[^-]+") then return end
    local now = env.now()
    if now - fromReset > 600 then fromCount, fromReset = {}, now end
    fromCount[sender] = (fromCount[sender] or 0) + 1
    if fromCount[sender] > SENDER_MAX then return end
    local kind, body = text:match("^(%u)|(.*)$")
    if kind == "Q" then
      local any, k = false, 0
      for id in body:gmatch("%d+") do
        id, k = tonumber(id), k + 1
        if k > 60 then break end
        if id then S.heard = S.heard + 1 end
        if id and not done(id, now) then asked[id] = true; any = true end
      end
      -- (after a moment, so that of several copies with the price one answers and the others hear it)
      if any and not answering then answering = true; env.after(env.rand(2, 9), answer) end
    elseif kind == "A" then
      local took = 0
      for part in body:gmatch("[^;]+") do
        local id, price, value, age, n = part:match("^(%d+):(%d+):(%d+):(%d+):(%d+)$")
        id, price, value, age, n = tonumber(id), tonumber(price), tonumber(value), tonumber(age), tonumber(n)
        if id then
          answered[id] = now; asked[id] = nil
          if accept(id, price, value, age, n) then took = took + 1 end
        end
      end
      if took > 0 then S.got = S.got + took; env.changed() end
    end
  end
  return S
end
RG.__newPriceShare = newPriceShare   -- (the harness's checks make several copies talk to each other)

if not (CreateFrame and C_ChatInfo) then return end

-- ---------------------------------------------------------------------------------------------------------------------
-- The real client
-- ---------------------------------------------------------------------------------------------------------------------
local env = {}
function env.prices() return RG.db.prices end
function env.now() return time() end
function env.me() return RG.ShareMe and RG.ShareMe() or (UnitName("player") or "") end
function env.on()
  if RG.CardsOnly and RG.CardsOnly() then return false end
  return RG.db ~= nil and RG.db.prices ~= nil and RG.Opt("sharePrices") ~= false
end
function env.ok(id) return not (RG.NeverAuctioned and RG.NeverAuctioned(id)) end
function env.after(s, fn) if C_Timer and C_Timer.After then C_Timer.After(s, fn) else fn() end end
function env.rand(a, b) return math.random(a, b) end
function env.changed()
  if RG.ProfitInvalidate then RG.ProfitInvalidate() end
  if RG.RefreshUI then RG.RefreshUI() end
end
function env.send(msg)
  local id = RG.ShareChannelId and RG.ShareChannelId() or 0
  if id <= 0 then return end
  pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "CHANNEL", id)
end
-- what this character wants prices for: what's in its bags first, then everything else it watches
function env.wants()
  local out, seen = {}, {}
  local function add(id) if type(id) == "number" and not seen[id] then seen[id] = true; out[#out + 1] = id end end
  local bags = {}
  if RG.BagSellSet then for id in pairs(RG.BagSellSet()) do bags[#bags + 1] = id end end
  table.sort(bags)
  for _, id in ipairs(bags) do add(id) end
  local rest = {}
  if RG.PriceWantedIDs then for id in pairs(RG.PriceWantedIDs()) do rest[#rest + 1] = id end end
  table.sort(rest)
  for _, id in ipairs(rest) do add(id) end
  return out
end

local S
local function share() if not S then S = newPriceShare(env); RG.PriceSharing = S end return S end
RG.PriceShareOn = env.on
-- (PlayShare.lua calls this a few seconds into each visit to the channel)
function RG.PriceShareVisit() pcall(share().visit) end

if C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
local f = CreateFrame("Frame")
f:RegisterEvent("CHAT_MSG_ADDON")
local function onEvent(_, _, prefix, text, _, sender)
  if prefix ~= PREFIX then return end
  pcall(share().onMessage, text, sender)
end
f:SetScript("OnEvent", (RG.PerfWrap and RG.PerfWrap("price sharing", onEvent)) or onEvent)

-- /wp shared: how the price sharing is going
local base = SlashCmdList.WAYPATH
SlashCmdList.WAYPATH = function(msg)
  local cmd = (msg or ""):match("^%s*(%S+)")
  if cmd and cmd:lower() == "shared" then
    local s = share()
    local n = 0
    for _, rec in pairs(RG.db.prices or {}) do if type(rec) == "table" and rec.src then n = n + 1 end end
    RG.Print(string.format("Auction House price sharing is %s. This session: %d prices from other players, %d given (other players asked you for %d), %d asked for on the last visit. %d of your prices are shared ones now.",
      env.on() and "on" or "off", s.got, s.gave, s.heard, s.askedFor, n))
    return
  end
  return base(msg)
end
