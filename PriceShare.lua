local _, RG = ...
-- Waypath+ Auction House prices, shared between players. On each visit to the hidden channel (PlayShare.lua: 85
-- seconds every 15 minutes, everyone at the same time) a copy asks for the prices it's missing, and the copies that
-- know answer. Nothing shows in chat. The option "Share Auction House prices" stops it.
--
-- Messages (prefix WPAH, 254 bytes at most):
--   Q|id,id,...                          "who has a price for these items?" (what this character watches and carries,
--                                        with no price or one older than FRESH). Answered with prices up to FRESH old.
--   O|id,id,...                          "...and for these an older one will do": the ones of the Q list it has
--                                        nothing at all for. Answered with a price up to OLD old when there's no
--                                        fresher one. (A copy from before this message doesn't know it and answers Q.)
--   A|id:price:value:age:n;...           answers: the cheapest listing and the value of the listings (copper, value 0
--                                        when not known), how many minutes ago it was seen, how many were listed.
--                                        id:0:0:age:0 is "none listed, as of age minutes ago" (a copy from before it
--                                        reads a price of nothing and leaves it).
-- Who answers, and when (so the best answer there is gets given, once):
--   * at once (after a few seconds, each copy its own), a copy whose own scan saw the price within FRESH, or saw that
--     none is listed: its own search that found none, or a full scan of its own that read every auction and not this;
--   * after RELAY_WAIT seconds with no such answer, a copy that was told the price by another player within FRESH. It
--     passes on the time the price was seen, never the time it heard it, so a price can't grow younger on the way;
--   * after OLD_WAIT seconds, for an O question, a copy whose own scan saw the price within OLD;
--   * after TOLD_OLD_WAIT seconds, for an O question, a copy that was told a price seen within OLD (with few players
--     on, the one who scanned last night isn't there in the morning, and everybody he told used to stay silent);
--   * and once more, a copy whose own scan knows the item from well after the answer it just heard.
-- Rules that keep it honest and quiet:
--   * a shared price never replaces one that's as new (nor a look of your own that found none listed since), and one
--     far off a price of your own (FAR times) is left alone; so is one under what a vendor pays for the item (with
--     no price of your own there was nothing to hold a wrong one against);
--   * a shared price is marked (rec.src = "s": the tooltip says "shared"), isn't added to the item's days of history,
--     and your own next scan checks the item as if it had no price;
--   * an item somebody already answered this visit isn't answered again; a sender is only heard so often; a copy
--     gives ANSWER_MAX prices at a time and VISIT_MAX in a visit, the ones most players asked for first, and keeps
--     the rest of the questions for its next go (it used to forget them, lowest item numbers answered first);
--   * what was asked for and not answered goes to the back of the next visit's questions, so a list longer than
--     ASK_MAX is all asked in turn (it used to ask the same first ASK_MAX every visit).
-- Players don't arrive at the same second. A question heard before your own visit's turn to ask is still answered
-- (it used to be forgotten the moment you asked: a player who came a few seconds after the asker gave nothing).
-- Each side's prices go on a prefix of its own (WPAHh for the Horde's market, WPAHa for the Alliance's): the
-- Auction House prices of one side are no use to the other. Only your own side's market is shared, never the goblins'
-- neutral one (Core.lua keeps the three apart). Copies from before this talked on WPAH with every market mixed, and
-- aren't heard.
local PREFIXES = { Horde = "WPAHh", Alliance = "WPAHa" }
local function prefix() return PREFIXES[RG.HomeMarket and RG.HomeMarket() or "Horde"] or PREFIXES.Horde end
local FRESH = 6 * 3600        -- a price older than this is asked for again, and isn't passed on to a Q question
local OLD = 24 * 3600         -- ...a price of your own scan up to this old still fills a blank (an O question)
local ASK_MAX = 80            -- items asked for in a visit
local ANSWER_MAX = 60         -- prices answered at a time
local VISIT_MAX = 180         -- ...and in a visit
local MSG = 240               -- characters of a message's list
local GAP = 0.8               -- seconds between two messages it sends
local SENDER_MAX = 60         -- messages accepted from one sender in 10 minutes
local FAR = 5                 -- a shared price this many times off a price of your own is left alone
local DAY = 86400
local ANSWERED = 120          -- seconds an answered item stays answered, and a question stays asked (a visit lasts 80)
local RELAY_WAIT = 8          -- seconds a question waits for somebody's own scan before a shared price answers it
local OLD_WAIT = 14           -- ...and for any fresh price before an older one answers it
local TOLD_OLD_WAIT = 20      -- ...and for an older one of somebody's own scan before an older one it was told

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
--   rand(a, b), changed() (prices came in); and, when the copy has them: scanned() when a full scan of its own last
--   read every auction, open() whether the channel is there to send on, vendor(id) what a vendor pays for an item
local function newPriceShare(env)
  -- got: prices taken from other players; none: "none listed" taken; gave: answers given; relayed: of those, ones it
  -- was told itself; heard: items others asked for; capped: questions it could have answered past VISIT_MAX;
  -- tooOld: questions it only had a price too old for; refused: prices under the vendor's; visits and asked: its own
  -- visits and what it asked for in all of them; peers: the players heard from since the log last counted them
  local S = { got = 0, none = 0, gave = 0, relayed = 0, askedFor = 0, heard = 0, capped = 0, tooOld = 0, refused = 0,
    visits = 0, asked = 0, peers = {} }
  local queue, sending = {}, false
  local answered = {}           -- item -> when somebody answered it (this visit: for ANSWERED seconds)
  local asked = {}              -- item -> { t = when first asked, n = how many asked, old = an older price will do }
  local answering = false
  local given, givenAt = 0, -1e9   -- answers given this visit
  local turn, askedTurn = 0, {}    -- the visit's number; item -> the visit it was last asked on with no answer since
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

  -- when this copy last looked at an item (a search or scan of its own, or the look a shared price came from)
  local function lookOf(rec) return math.max(rec.t or 0, rec.seen or 0) end

  -- What this copy can say about an item: "p" a price or "n" none listed, when that was seen, and how long the
  -- question waits for a better answer first (0: its own scan, fresh; RELAY_WAIT: told by another player; OLD_WAIT:
  -- its own scan, older than FRESH; TOLD_OLD_WAIT: told, and older than FRESH). nil: nothing; false: only a price too
  -- old to pass on.
  local function holds(rec, now, old, fullAt)
    if type(rec) ~= "table" then rec = nil end
    -- none listed: its own look that found none (or one it was told of), or a full scan of its own that read every
    -- auction after its last look at this item and didn't meet it
    local tn, told
    if rec and rec.none then tn, told = rec.t or 0, rec.src ~= nil end
    if fullAt and (not rec or (rec.t or 0) < fullAt - 60) and (not tn or fullAt > tn) then tn, told = fullAt, false end
    if tn and now - tn <= FRESH and now >= tn then return "n", tn, told and RELAY_WAIT or 0 end
    if rec and not rec.none and type(rec.price) == "number" and rec.price >= 1 then
      local t = rec.seen or rec.t or 0
      if now - t <= FRESH then return "p", t, rec.src and RELAY_WAIT or 0 end
      if now - t <= OLD then
        if old then return "p", t, rec.src and TOLD_OLD_WAIT or OLD_WAIT end
        return false
      end
    end
    return nil
  end

  -- A visit begins: ask for what's missing.
  function S.visit()
    -- (what others have asked you in the last seconds stays: it's answered in a moment)
    local now = env.now()
    for id, t in pairs(answered) do if now - t >= ANSWERED then answered[id] = nil end end
    if not env.on() then return end
    turn = turn + 1
    local P, list, seen = env.prices(), {}, {}
    for _, id in ipairs(env.wants()) do
      local rec = P[id]
      if not seen[id] and env.ok(id) and (type(rec) ~= "table" or now - (rec.t or 0) > FRESH) then
        seen[id] = true
        list[#list + 1] = { id = id, k = #list, last = askedTurn[id] or 0, old = type(rec) ~= "table" or now - lookOf(rec) > OLD }
      end
    end
    -- the ones never asked first, then the ones asked longest ago; most wanted first among those
    table.sort(list, function(a, b) if a.last ~= b.last then return a.last < b.last end return a.k < b.k end)
    local ids, olds = {}, {}
    for i = 1, math.min(ASK_MAX, #list) do
      local e = list[i]
      askedTurn[e.id] = turn
      ids[#ids + 1] = tostring(e.id)
      if e.old then olds[#olds + 1] = tostring(e.id) end
    end
    S.askedFor = #ids
    S.visits, S.asked = S.visits + 1, S.asked + #ids
    for _, m in ipairs(pack("O|", olds, ",")) do send(m) end
    for _, m in ipairs(pack("Q|", ids, ",")) do send(m) end
  end

  local function answer()
    answering = false
    if not env.on() or (env.open and not env.open()) then asked = {} return end
    local P, now = env.prices(), env.now()
    if now - givenAt > 300 then given, givenAt = 0, now end
    local fullAt = env.scanned and env.scanned() or nil
    local list, later = {}, false
    for id, q in pairs(asked) do
      if done(id, now) or now - q.t >= ANSWERED or not env.ok(id) then asked[id] = nil
      else
        local rec = P[id]
        local kind, when, wait = holds(rec, now, q.old, fullAt)
        if not kind then
          if kind == false then S.tooOld = S.tooOld + 1 end
          asked[id] = nil
        elseif now - q.t < wait then later = true   -- (somebody with a better answer may still give it)
        else list[#list + 1] = { id = id, n = q.n, kind = kind, when = when, rec = rec, told = wait == RELAY_WAIT or wait == TOLD_OLD_WAIT } end
      end
    end
    -- what the most players asked for first
    table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.id < b.id end)
    local out = {}
    for _, e in ipairs(list) do
      if given >= VISIT_MAX then S.capped = S.capped + 1; asked[e.id] = nil
      elseif #out >= ANSWER_MAX then later = true
      else
        local id, rec = e.id, e.rec
        answered[id] = now; asked[id] = nil
        given = given + 1
        if e.told then S.relayed = S.relayed + 1 end
        local age = math.max(0, math.floor((now - e.when) / 60))
        if e.kind == "n" then out[#out + 1] = id .. ":0:0:" .. age .. ":0"
        else
          local v = (rec.v and rec.vt and rec.vt >= e.when - 60) and rec.v or 0
          out[#out + 1] = table.concat({ id, math.floor(rec.price), math.floor(v), age, math.max(0, math.min(tonumber(rec.n) or 0, 99999)) }, ":")
        end
      end
    end
    S.gave = S.gave + #out
    for _, m in ipairs(pack("A|", out, ";")) do send(m) end
    if later and next(asked) and not answering then answering = true; env.after(env.rand(2, 9), answer) end
  end

  -- one answered price: kept unless you've looked as lately yourself, or it's far off a price of your own
  local function accept(id, price, value, age, n)
    if not env.ok(id) or price < 1 or price > 2e9 or age * 60 > OLD then return false end
    -- Under what a vendor pays: a mistake, a bait listing or a lie, and not what the item is worth. (It goes to the
    -- back of the questions, or it'd be asked for first again on every visit.)
    local floor = env.vendor and env.vendor(id)
    if type(floor) == "number" and floor > 0 and price < floor then
      S.refused = S.refused + 1
      askedTurn[id] = turn
      return false
    end
    local P, now = env.prices(), env.now()
    local when = now - age * 60
    local rec = P[id]
    if type(rec) ~= "table" then rec = nil end
    if rec then
      -- (your last look, not the last time a price was seen: a search of yours that found none listed an hour ago
      -- is newer than somebody's price of two hours ago)
      if lookOf(rec) >= when - 1800 then return false end
      local t0 = rec.seen or rec.t or 0
      local p0 = rec.price or rec.last
      if not rec.src and p0 and p0 > 0 and now - t0 < 7 * DAY and (price > p0 * FAR or price * FAR < p0) then return false end
    end
    -- (a value that makes no sense beside the cheapest listing is left out: the cheapest is the price then)
    if value < price or value > price * FAR then value = nil end
    P[id] = { price = price, last = price, t = when, seen = when, n = n, v = value, vt = value and when or nil,
      src = "s", d = rec and rec.d or nil }
    return true
  end
  -- "none listed": the last price you knew stays, marked as not listed now
  local function acceptNone(id, age)
    if not env.ok(id) or age * 60 > FRESH then return false end
    local P, now = env.prices(), env.now()
    local when = now - age * 60
    local rec = P[id]
    if type(rec) ~= "table" then rec = nil end
    if rec and lookOf(rec) >= when - 1800 then return false end
    local last = rec and (rec.price or rec.last) or nil
    P[id] = { price = last, last = last, t = when, seen = rec and (rec.seen or (rec.price and not rec.none and rec.t)) or nil,
      n = 0, none = true, v = rec and rec.v or nil, vt = rec and rec.vt or nil, src = "s", d = rec and rec.d or nil }
    return true
  end

  function S.onMessage(text, sender)
    if not env.on() or type(text) ~= "string" or type(sender) ~= "string" or sender == "" then return end
    if sender == env.me() or sender:match("^[^-]+") == tostring(env.me()):match("^[^-]+") then return end
    local now = env.now()
    S.peers[sender] = true
    if now - fromReset > 600 then fromCount, fromReset = {}, now end
    fromCount[sender] = (fromCount[sender] or 0) + 1
    if fromCount[sender] > SENDER_MAX then return end
    local kind, body = text:match("^(%u)|(.*)$")
    if kind == "Q" or kind == "O" then
      local any, k = false, 0
      for id in body:gmatch("%d+") do
        id, k = tonumber(id), k + 1
        if k > 60 then break end
        if id and kind == "Q" then S.heard = S.heard + 1 end
        if id and not done(id, now) then
          local q = asked[id]
          if not q then q = { t = now, n = 0 }; asked[id] = q end
          if kind == "Q" then q.n = q.n + 1 else q.old = true end
          any = true
        end
      end
      -- (after a moment, so that of several copies with the price one answers and the others hear it)
      if any and not answering then answering = true; env.after(env.rand(2, 9), answer) end
    elseif kind == "A" then
      local took, mine = 0, false
      local fullAt = env.scanned and env.scanned() or nil
      for part in body:gmatch("[^;]+") do
        local id, price, value, age, n = part:match("^(%d+):(%d+):(%d+):(%d+):(%d+)$")
        id, price, value, age, n = tonumber(id), tonumber(price), tonumber(value), tonumber(age), tonumber(n)
        if id then
          askedTurn[id] = nil
          -- An answer settles the question, unless your own scan knows the item from well after what was answered
          -- (somebody's "none listed" of two hours ago, and you saw it listed ten minutes ago): yours follows then.
          local q = asked[id]
          local kind, when, wait
          if q then kind, when, wait = holds(env.prices()[id], now, q.old, fullAt) end
          if kind and wait == 0 and when > now - age * 60 + 1800 then mine = true
          else answered[id] = now; asked[id] = nil end
          if price == 0 and n == 0 then
            if acceptNone(id, age) then S.none = S.none + 1; took = took + 1 end
          elseif accept(id, price, value, age, n) then S.got = S.got + 1; took = took + 1 end
        end
      end
      if took > 0 then env.changed() end
      if mine and not answering then answering = true; env.after(env.rand(2, 9), answer) end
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
function env.prices() return RG.MarketPrices(RG.HomeMarket()) end
function env.now() return time() end
function env.me() return RG.ShareMe and RG.ShareMe() or (UnitName("player") or "") end
function env.on()
  if RG.CardsOnly and RG.CardsOnly() then return false end
  return RG.db ~= nil and RG.db.prices ~= nil and RG.Opt("sharePrices") ~= false
end
function env.ok(id) return not (RG.NeverAuctioned and RG.NeverAuctioned(id)) end
-- what a vendor pays for it (nil while the game hasn't loaded the item)
function env.vendor(id)
  if not RG.ItemInfo then return nil end
  local ok, v = pcall(function() return (select(11, RG.ItemInfo(id))) end)
  return ok and type(v) == "number" and v or nil
end
-- when a full scan of this character's last read every auction (Auction.lua), or nil
function env.scanned() local t = RG.db and RG.MarketData(RG.HomeMarket()).ahFullAt; return type(t) == "number" and t or nil end
function env.open() return (RG.ShareChannelId and RG.ShareChannelId() or 0) > 0 end
function env.after(s, fn) if C_Timer and C_Timer.After then C_Timer.After(s, fn) else fn() end end
function env.rand(a, b) return math.random(a, b) end
function env.changed()
  if RG.ProfitInvalidate then RG.ProfitInvalidate() end
  if RG.RefreshUI then RG.RefreshUI() end
end
function env.send(msg)
  local id = RG.ShareChannelId and RG.ShareChannelId() or 0
  if id <= 0 then return end
  pcall(C_ChatInfo.SendAddonMessage, prefix(), msg, "CHANNEL", id)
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

-- How the sharing went, a line a day, kept with the account for LOG_DAYS days (RG.db.shareLog["2026-12-05"]): the
-- counts of /wp shared used to be gone with the session, so nothing could say whether a player who never scans gets
-- his prices. visits: this copy's visits; asked: items asked for; got / none: prices and "none listed" taken; gave /
-- relayed: answers given, and those of them it was told itself; heard: items others asked for; capped / tooOld /
-- refused: as above; peers: the most players heard from in one visit; gearAsked / gearGot / gearGave: GearShare.lua's
-- lists asked for, pieces taken and lists given.
local LOG_DAYS = 30
local snap = {}
local function flush()
  if not (S and RG.db) then return end
  local log = RG.db.shareLog
  if type(log) ~= "table" then log = {}; RG.db.shareLog = log end
  local day = date("%Y-%m-%d")
  local row = log[day]
  if type(row) ~= "table" then row = {}; log[day] = row end
  local function add(key, from, k)
    local v = tonumber(from[k]) or 0
    local d = v - (snap[key] or 0)
    snap[key] = v
    if d > 0 then row[key] = (row[key] or 0) + d end
  end
  for _, k in ipairs({ "visits", "asked", "got", "none", "gave", "relayed", "heard", "capped", "tooOld", "refused" }) do add(k, S, k) end
  local G = RG.GearSharing
  if G then add("gearAsked", G, "asked"); add("gearGot", G, "got"); add("gearGave", G, "gave") end
  local peers = 0
  for _ in pairs(S.peers) do peers = peers + 1 end
  S.peers = {}
  if peers > (row.peers or 0) then row.peers = peers end
  if next(row) == nil then log[day] = nil end
  local cutoff = date("%Y-%m-%d", time() - LOG_DAYS * DAY)
  for k in pairs(log) do if type(k) ~= "string" or k < cutoff then log[k] = nil end end
end
RG.PriceShareFlush = function() pcall(flush) end
-- (PlayShare.lua calls this a few seconds into each visit to the channel; the log is written near the visit's end)
function RG.PriceShareVisit()
  pcall(share().visit)
  env.after(50, RG.PriceShareFlush)
end

if C_ChatInfo.RegisterAddonMessagePrefix then for _, p in pairs(PREFIXES) do pcall(C_ChatInfo.RegisterAddonMessagePrefix, p) end end
local f = CreateFrame("Frame")
f:RegisterEvent("CHAT_MSG_ADDON")
f:RegisterEvent("PLAYER_LOGOUT")
local function onEvent(_, event, prefix, text, _, sender)
  if event == "PLAYER_LOGOUT" then pcall(flush) return end
  if prefix ~= (PREFIXES[RG.HomeMarket()] or PREFIXES.Horde) then return end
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
    for _, rec in pairs(env.prices()) do if type(rec) == "table" and rec.src then n = n + 1 end end
    RG.Print(string.format("Auction House price sharing is %s. This session: %d prices from other players and %d \"none listed\", %d given (%d of them passed on from another player; other players asked you for %d). %d asked for on the last visit. %d of your prices are shared ones now.",
      env.on() and "on" or "off", s.got, s.none, s.gave, s.relayed, s.heard, s.askedFor, n))
    RG.Print(string.format("Questions you couldn't answer: %d you only had a price too old for, %d past the %d a visit. Prices left alone for being under the vendor's: %d.", s.tooOld, s.capped, VISIT_MAX, s.refused))
    -- the last days, from the saved log
    pcall(flush)
    local days = {}
    for day, row in pairs(RG.db.shareLog or {}) do if type(day) == "string" and type(row) == "table" then days[#days + 1] = day end end
    table.sort(days, function(a, b) return a > b end)
    for i = 1, math.min(7, #days) do
      local r = RG.db.shareLog[days[i]]
      RG.Print(string.format("  %s: %d visits, asked for %d, got %d and %d \"none listed\", gave %d, %d players heard at most%s", days[i]:sub(6),
        r.visits or 0, r.asked or 0, r.got or 0, r.none or 0, r.gave or 0, r.peers or 0,
        ((r.gearGot or 0) + (r.gearGave or 0) > 0) and string.format("; gear: %d pieces taken, %d lists given", r.gearGot or 0, r.gearGave or 0) or ""))
    end
    return
  end
  return base(msg)
end
