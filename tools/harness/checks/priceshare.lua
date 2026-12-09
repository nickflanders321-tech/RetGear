-- Auction House price sharing (PriceShare.lua): copies of the sharing code on a simulated hidden channel. A player
-- with no prices asks; the ones who scanned lately answer, once between them; a shared price is marked, never
-- replaces a newer look of your own, and a number far off your own is left alone. A price a copy was told is passed
-- on only when nobody's own scan answers, with the time it was seen; an older price of your own fills a blank; a
-- full scan that read everything says "none listed"; a long list of questions is asked in turn and answered in turn.
local FEL, STONE, FEATHER, LIBRAM = 14256, 7912, 17056, 18333

-- a little network: copies, a clock, timers and a channel everybody is in
local function network(newPriceShare)
  local N = { t = 1000000, timers = {}, copies = {}, sent = {} }
  local seq = 0
  local function at(s, fn) seq = seq + 1; N.timers[#N.timers + 1] = { N.t + s, seq, fn } end
  function N.copy(name, prices, wants, wait)
    local env, c = {}, { name = name, prices = prices, changed = 0 }
    function env.prices() return prices end
    function env.wants() return wants or {} end
    function env.ok(id) return id ~= 99999 end
    function env.now() return math.floor(N.t) end
    function env.me() return name end
    function env.on() return not c.off end
    function env.after(s, fn) at(s, fn) end
    function env.rand() return wait or 3 end
    function env.changed() c.changed = c.changed + 1 end
    function env.scanned() return c.fullAt end   -- (when a full scan of this copy's read every auction)
    function env.vendor(id) return N.vendor and N.vendor[id] end   -- (what a vendor pays for an item)
    function env.send(msg)
      N.sent[#N.sent + 1] = { from = name, msg = msg }
      for other, o in pairs(N.copies) do
        if other ~= name then at(0.1, function() o.S.onMessage(msg, name) end) end
      end
    end
    c.S = newPriceShare(env)
    N.copies[name] = c
    return c
  end
  function N.run(seconds)
    local stop = N.t + seconds
    while true do
      table.sort(N.timers, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
      local tm = N.timers[1]
      if not tm or tm[1] > stop then break end
      table.remove(N.timers, 1)
      N.t = tm[1]
      tm[3]()
    end
    N.t = stop
  end
  function N.count(kind, from)
    local n = 0
    for _, m in ipairs(N.sent) do if m.msg:sub(1, 1) == kind and (not from or m.from == from) then n = n + 1 end end
    return n
  end
  return N
end

return {
  {
    name = "priceshare-ask-and-answer",
    about = "a player with no prices asks on the channel; one of the players who scanned lately answers, and the price arrives marked as shared",
    run = function(T)
      local N = network(T.RG.__newPriceShare)
      local now = N.t
      local scanned = function() return { [FEL] = { price = 12500, t = now - 600, seen = now - 600, n = 307, last = 12500, v = 12600, vt = now - 600 },
        [STONE] = { price = 166, t = now - 600, seen = now - 600, n = 5792, last = 166 } } end
      local a = N.copy("Asker", {}, { FEL, STONE, FEATHER, 99999 })
      local b = N.copy("Scanner", scanned(), {}, 3)
      local c = N.copy("Other", scanned(), {}, 6)
      a.S.visit(); b.S.visit(); c.S.visit()
      N.run(30)
      T.eq(N.count("Q", "Asker"), 1, "the asker asks once")
      T.ok(not N.sent[1].msg:find("99999", 1, true), "not for an item that can't be auctioned (" .. N.sent[1].msg .. ")")
      T.eq(N.count("Q", "Scanner") + N.count("Q", "Other"), 0, "the ones with nothing to ask for stay quiet")
      T.eq(N.count("A"), 1, "one of the two who know answers, not both")
      local rec = a.prices[FEL]
      T.ok(rec and rec.price == 12500 and rec.v == 12600 and rec.n == 307, "Felcloth's price arrives: cheapest, value and how many (" .. tostring(rec and rec.price) .. ")")
      T.eq(rec and rec.src, "s", "marked as shared")
      T.ok(rec and math.abs(rec.t - (now - 600)) <= 60, "with the time it was seen (to the minute), not the time it arrived (" .. tostring(rec and rec.t - now) .. ")")
      T.eq(a.prices[STONE] and a.prices[STONE].price, 166, "Solid Stone's too")
      T.ok(a.prices[FEATHER] == nil, "nobody knows Light Feather: no price")
      T.ok(a.changed > 0, "and the lists redraw")
      T.eq(a.S.got, 2, "two prices from other players")
    end,
  },
  {
    name = "priceshare-late-arrival",
    about = "a player whose own visit begins just after somebody's question (they arrived a few seconds later) still answers it; the next visit, minutes later, answers the same item again",
    run = function(T)
      local N = network(T.RG.__newPriceShare)
      local now = N.t
      local a = N.copy("Asker", {}, { FEL })
      local b = N.copy("Scanner", { [FEL] = { price = 12500, t = now - 600, seen = now - 600, n = 307, last = 12500 } }, { STONE }, 5)
      a.S.visit()
      N.run(1)          -- the question is heard, the answer waits its few seconds
      b.S.visit()       -- ...and the scanner's own turn to ask comes
      N.run(30)
      T.eq(b.S.heard, 1, "the question was heard")
      T.eq(b.S.gave, 1, "and answered, though the scanner asked for its own in between")
      T.eq(a.prices[FEL] and a.prices[FEL].price, 12500, "the price arrives")
      -- fifteen minutes on, the next visit
      N.run(900)
      a.prices[FEL] = nil
      a.S.visit(); b.S.visit()
      N.run(30)
      T.eq(b.S.gave, 2, "an item answered on the last visit is answered again on the next")
    end,
  },
  {
    name = "priceshare-keeps-your-own",
    about = "a shared price doesn't replace one of yours that's as new, or one that's far off yours; an old one of yours is replaced",
    run = function(T)
      local N = network(T.RG.__newPriceShare)
      local now = N.t
      local a = N.copy("Asker", {
        [FEL] = { price = 13000, t = now - 300, seen = now - 300, n = 300, last = 13000 },                        -- newer than theirs
        [STONE] = { price = 160, t = now - 5 * 86400, seen = now - 5 * 86400, n = 10, last = 160, d = { [1] = { 160, 1, true } } },   -- old
        [LIBRAM] = { price = 30000, t = now - 2 * 86400, seen = now - 2 * 86400, n = 40, last = 30000 },          -- old, theirs is far off
      }, { FEL, STONE, LIBRAM })
      N.copy("Scanner", {
        [FEL] = { price = 12500, t = now - 3600, seen = now - 3600, n = 307, last = 12500 },
        [STONE] = { price = 170, t = now - 3600, seen = now - 3600, n = 5000, last = 170 },
        [LIBRAM] = { price = 912, t = now - 3600, seen = now - 3600, n = 6, last = 912 },
      }, {})
      -- (only what's missing or old is asked for; the answers for the rest are tried by hand)
      a.S.visit(); N.run(30)
      T.ok(N.sent[1] and not N.sent[1].msg:find(tostring(FEL), 1, true), "a price you have, a few minutes old, isn't asked for (" .. tostring(N.sent[1] and N.sent[1].msg) .. ")")
      T.eq(a.prices[STONE].price, 170, "an old price of yours is replaced by a newer shared one")
      T.ok(a.prices[STONE].d ~= nil, "keeping the item's days of history")
      T.eq(a.prices[LIBRAM].price, 30000, "a shared price 33 times under yours is left alone")
      a.S.onMessage("A|" .. FEL .. ":12500:0:60:307", "Scanner")
      T.eq(a.prices[FEL].price, 13000, "one older than yours is left alone")
      T.ok(a.prices[FEL].src == nil, "and yours stays yours")
      -- nonsense is ignored
      a.S.onMessage("A|" .. FEATHER .. ":0:0:5:10;garbage;" .. FEATHER .. ":50:0:99999:10", "Scanner")
      T.ok(a.prices[FEATHER] == nil, "a price of nothing, or one a week old, isn't taken")
      a.S.onMessage("A|" .. FEATHER .. ":50:0:5:10", "Asker")
      T.ok(a.prices[FEATHER] == nil, "nor your own message coming back")
    end,
  },
  {
    name = "priceshare-passed-on",
    about = "a price you were told is passed on when nobody's own scan answers, with the time it was seen and not the time you heard it; somebody's own scan answers first; a told price over six hours old fills a blank, last of all, and one over a day old isn't passed on; with the option off nothing is said or taken",
    run = function(T)
      local N = network(T.RG.__newPriceShare)
      local now = N.t
      local a = N.copy("Asker", {}, { FEL, STONE, LIBRAM })
      local b = N.copy("Relay", {
        [FEL] = { price = 12500, t = now - 600, seen = now - 600, n = 307, last = 12500, src = "s" },       -- told ten minutes ago
        [STONE] = { price = 166, t = now - 7 * 3600, seen = now - 7 * 3600, n = 5000, last = 166, src = "s" },   -- told, seven hours old
        [LIBRAM] = { price = 912, t = now - 25 * 3600, seen = now - 25 * 3600, n = 6, last = 912, src = "s" },   -- told, over a day old
      }, {})
      a.S.visit(); N.run(4)
      T.eq(N.count("A"), 0, "a told price isn't given at once: somebody's own scan may answer")
      N.run(14)
      T.eq(N.count("A"), 1, "nobody did: it's passed on")
      local rec = a.prices[FEL]
      T.ok(rec and rec.price == 12500 and rec.src == "s", "the price arrives, marked as shared")
      T.ok(rec and math.abs(rec.t - (now - 600)) <= 60, "with the time it was seen, not the time it was passed on (" .. tostring(rec and rec.t - now) .. ")")
      T.ok(a.prices[STONE] == nil, "a told price seven hours old waits longer: an older price of somebody's own scan may come")
      N.run(30)
      rec = a.prices[STONE]
      T.ok(rec and rec.price == 166 and rec.src == "s", "nobody had one: with nothing for the item, the told price of seven hours ago is passed on")
      T.ok(rec and math.abs(rec.t - (now - 7 * 3600)) <= 60, "and says how old it is (" .. tostring(rec and rec.t - now) .. ")")
      T.ok(a.prices[LIBRAM] == nil, "a told price over a day old isn't passed on")
      T.eq(b.S.relayed, 2, "the copy counts both as passed on")
      -- with somebody's own scan there, that one answers
      N.run(900)
      a.prices[FEL] = nil
      local c = N.copy("Scanner", { [FEL] = { price = 12000, t = N.t - 300, seen = N.t - 300, n = 300, last = 12000 } }, {}, 5)
      a.S.visit(); N.run(60)
      T.eq(a.prices[FEL] and a.prices[FEL].price, 12000, "with a scanner there, the scanner's own price is the answer")
      T.eq(c.S.gave, 1, "given by the scanner")
      T.eq(b.S.relayed, 2, "and not passed on a second time")
      -- the option off
      N.run(900)
      a.prices[FEL] = nil
      b.off, c.off = true, true
      local before = N.count("A")
      a.S.visit(); N.run(60)
      T.eq(N.count("A"), before, "with the option off a copy doesn't answer")
      b.off, c.off, a.off = nil, nil, true
      before = N.count("Q")
      a.S.visit(); N.run(60)
      T.eq(N.count("Q"), before, "or ask")
      a.S.onMessage("A|" .. LIBRAM .. ":912:0:1:6", "Relay")
      T.ok(a.prices[LIBRAM] == nil, "or take a price")
    end,
  },
  {
    name = "priceshare-under-the-vendor",
    about = "a shared price under what a vendor pays for the item is left alone and counted; one at or over it is taken, and so is one for an item whose vendor price the game hasn't loaded",
    run = function(T)
      local N = network(T.RG.__newPriceShare)
      local now = N.t
      N.vendor = { [STONE] = 200, [FEL] = 2500 }
      local a = N.copy("Asker", {}, { STONE, FEL, FEATHER })
      N.copy("Scanner", {
        [STONE] = { price = 5, t = now - 600, seen = now - 600, n = 1, last = 5 },            -- 5c: a vendor pays 2s
        [FEL] = { price = 12500, t = now - 600, seen = now - 600, n = 307, last = 12500 },
        [FEATHER] = { price = 49, t = now - 600, seen = now - 600, n = 300, last = 49 },      -- (no vendor price known)
      }, {})
      a.S.visit(); N.run(30)
      T.ok(a.prices[STONE] == nil, "5c for an item a vendor pays 2s for isn't taken")
      T.eq(a.S.refused, 1, "and is counted")
      T.eq(a.prices[FEL] and a.prices[FEL].price, 12500, "a price over the vendor's is")
      T.eq(a.prices[FEATHER] and a.prices[FEATHER].price, 49, "and one for an item with no vendor price known")
      a.S.onMessage("A|" .. STONE .. ":200:0:5:10", "Scanner")
      T.eq(a.prices[STONE] and a.prices[STONE].price, 200, "the vendor's price itself is fine")
    end,
  },
  {
    name = "priceshare-older-fills-a-blank",
    about = "a price of your own scan between six hours and a day old is given to a player who has nothing for the item, not to one who has something; and a fresh one from anybody is given first",
    run = function(T)
      local N = network(T.RG.__newPriceShare)
      local now = N.t
      local nine = function() return { [STONE] = { price = 166, t = now - 9 * 3600, seen = now - 9 * 3600, n = 5000, last = 166 },
        [FEL] = { price = 12500, t = now - 30 * 3600, seen = now - 30 * 3600, n = 300, last = 12500 } } end
      local a = N.copy("Asker", {}, { STONE, FEL })
      local b = N.copy("Yesterday", nine(), {})
      a.S.visit(); N.run(60)
      local rec = a.prices[STONE]
      T.ok(rec and rec.price == 166 and rec.src == "s", "with nothing for it, a price nine hours old is welcome")
      T.ok(rec and math.abs(rec.t - (now - 9 * 3600)) <= 60, "and says how old it is")
      T.ok(a.prices[FEL] == nil, "one thirty hours old isn't given")
      -- the next visit: the asker has the nine-hour price now, and asks only for a fresh one
      N.run(900)
      local before = N.count("A")
      a.S.visit(); N.run(60)
      T.eq(N.count("O"), 2, "it isn't asked for as a blank again (" .. N.count("O") .. " O messages in all: the first visit's, and Felcloth's again)")
      T.eq(N.count("A"), before, "and the same nine-hour price isn't sent again")
      T.ok(b.S.tooOld >= 1, "the copy counts a question it only had too old a price for (" .. b.S.tooOld .. ")")
      -- a fresh price beats the older one, whoever is quicker
      local N2 = network(T.RG.__newPriceShare)
      local a2 = N2.copy("Asker", {}, { STONE })
      N2.copy("Yesterday", { [STONE] = { price = 166, t = N2.t - 9 * 3600, seen = N2.t - 9 * 3600, n = 5000, last = 166 } }, {}, 2)
      N2.copy("Today", { [STONE] = { price = 171, t = N2.t - 600, seen = N2.t - 600, n = 4000, last = 171 } }, {}, 9)
      a2.S.visit(); N2.run(60)
      T.eq(a2.prices[STONE] and a2.prices[STONE].price, 171, "the fresh price is the one given, though the older copy was quicker")
      T.eq(N2.count("A"), 1, "once")
    end,
  },
  {
    name = "priceshare-none-listed",
    about = "a player whose full scan read every auction tells one who asks that an item isn't listed; the asker shows it and stops asking; a newer look of your own that found none isn't overwritten by an older shared price",
    run = function(T)
      local N = network(T.RG.__newPriceShare)
      local now = N.t
      local a = N.copy("Asker", { [STONE] = { price = 160, t = now - 3 * 86400, seen = now - 3 * 86400, n = 10, last = 160 } }, { FEATHER, STONE, FEL })
      local b = N.copy("Scanner", {
        [FEL] = { price = 12500, t = now - 590, seen = now - 590, n = 307, last = 12500 },        -- met by the scan
        [STONE] = { price = 150, t = now - 5 * 86400, seen = now - 5 * 86400, n = 3, last = 150 },   -- not met: an old price
      }, {})
      b.fullAt = now - 600
      a.S.visit(); N.run(30)
      local rec = a.prices[FEATHER]
      T.ok(rec and rec.none and rec.src == "s" and rec.price == nil, "Light Feather: none listed, as told")
      T.ok(rec and math.abs(rec.t - (now - 600)) <= 60, "as of the scan (" .. tostring(rec and rec.t - now) .. ")")
      rec = a.prices[STONE]
      T.ok(rec and rec.none and rec.price == 160 and rec.src == "s", "Solid Stone: none listed now, and the last price you knew stays")
      T.eq(a.prices[FEL] and a.prices[FEL].price, 12500, "what the scan met has its price")
      T.eq(a.S.none, 2, "two \"none listed\" counted")
      -- the next visit doesn't ask for them
      N.run(900)
      local before = N.count("Q")
      a.S.visit(); N.run(30)
      T.eq(N.count("Q"), before, "the next visit has nothing to ask")
      -- a scan that didn't read everything says nothing
      local N2 = network(T.RG.__newPriceShare)
      local a2 = N2.copy("Asker", {}, { FEATHER })
      N2.copy("Scanner", {}, {})
      a2.S.visit(); N2.run(30)
      T.eq(N2.count("A"), 0, "without a full scan that read everything, nothing is said about an item it has no record of")
      -- your own look, newer than a shared price
      local t = N2.t
      a2.prices[FEL] = { price = 9000, last = 9000, t = t - 3600, seen = t - 2 * 86400, n = 0, none = true }
      a2.S.onMessage("A|" .. FEL .. ":12500:0:120:300", "Scanner")
      T.ok(a2.prices[FEL].none and a2.prices[FEL].src == nil, "you found none listed an hour ago: a price somebody saw two hours ago doesn't replace that")
      a2.S.onMessage("A|" .. FEL .. ":12500:0:5:300", "Scanner")
      T.eq(a2.prices[FEL].price, 12500, "one seen five minutes ago does")
      a2.S.onMessage("A|" .. FEL .. ":0:0:120:0", "Scanner")
      T.ok(not a2.prices[FEL].none, "and \"none listed\" as of two hours ago doesn't replace that")
      -- two who know: a full scan of two hours ago that didn't meet the item, and a search of ten minutes ago that did.
      -- Whoever is quicker, the newer look is what the asker ends up with
      for _, quick in ipairs({ "Scan", "Search" }) do
        local N3 = network(T.RG.__newPriceShare)
        local a3 = N3.copy("Asker", {}, { FEL })
        local full = N3.copy("Scan", {}, {}, quick == "Scan" and 2 or 9)
        full.fullAt = N3.t - 7200
        N3.copy("Search", { [FEL] = { price = 12500, t = N3.t - 600, seen = N3.t - 600, n = 3, last = 12500 } }, {}, quick == "Search" and 2 or 9)
        a3.S.visit(); N3.run(60)
        local r = a3.prices[FEL]
        T.ok(r and r.price == 12500 and not r.none, quick .. " answers first: the asker ends up with the price seen ten minutes ago")
        T.ok(N3.count("A") <= 2, "in two answers at most (" .. N3.count("A") .. ")")
      end
    end,
  },
  {
    name = "priceshare-many-items",
    about = "a long list is asked for in several messages, each short enough for the game, and answered the same way, sixty at a time; what nobody answered is asked last on the next visit; a copy gives 180 prices a visit at most, the ones the most players asked for first",
    run = function(T)
      local N = network(T.RG.__newPriceShare)
      local now = N.t
      local wants, have = {}, {}
      for i = 1, 200 do
        wants[i] = 250000 + i
        have[250000 + i] = { price = 1000000 + i, t = now - 60, seen = now - 60, n = 12345, last = 1000000 + i, v = 1000500 + i, vt = now - 60 }
      end
      local a = N.copy("Asker", {}, wants)
      N.copy("Scanner", have, {})
      a.S.visit(); N.run(120)
      local long, got = 0, 0
      for _, m in ipairs(N.sent) do if #m.msg > 254 then long = long + 1 end end
      for _ in pairs(a.prices) do got = got + 1 end
      T.eq(long, 0, "no message is longer than the game allows")
      T.eq(a.S.askedFor, 80, "80 items are asked for in a visit, the first of the list")
      T.ok(N.count("Q") >= 2, "in several messages (" .. N.count("Q") .. ")")
      T.eq(got, 80, "and all 80 are answered, sixty at a time (it used to stop at 60 and forget the rest)")
      -- nobody answers: the questions take turns
      local N2 = network(T.RG.__newPriceShare)
      local b = N2.copy("Asker", {}, wants)
      local function askedIds(from)
        local set, n = {}, 0
        for k = from, #N2.sent do
          local m = N2.sent[k].msg
          if m:sub(1, 2) == "Q|" then for id in m:gmatch("%d+") do set[tonumber(id)] = true; n = n + 1 end end
        end
        return set, n
      end
      b.S.visit(); N2.run(60)
      local first = askedIds(1)
      T.ok(first[250001] and first[250080] and not first[250081], "the first visit asks for the first 80")
      local at = #N2.sent + 1
      N2.run(900); b.S.visit(); N2.run(60)
      local second = askedIds(at)
      T.ok(second[250081] and second[250160] and not second[250001], "the second for the next 80, not the same ones again")
      at = #N2.sent + 1
      N2.run(900); b.S.visit(); N2.run(60)
      local third, n3 = askedIds(at)
      T.ok(third[250161] and third[250200] and third[250001] and not third[250081], "the third for the last 40, then the first ones again")
      T.eq(n3, 80, "80 again")
      -- three players ask for 240 different items, and all three for one more: 180 are given, that one among them
      local N3 = network(T.RG.__newPriceShare)
      local big = {}
      for i = 1, 241 do big[300000 + i] = { price = 500 + i, t = N3.t - 60, seen = N3.t - 60, n = 5, last = 500 + i } end
      local askers = {}
      for k = 1, 3 do
        local w = { 300241 }
        for i = 1, 79 do w[#w + 1] = 300000 + (k - 1) * 80 + i end
        w[#w + 1] = 300000 + k * 80   -- (80 of its own after the shared one makes 81: the last waits for the next visit)
        askers[k] = N3.copy("Asker" .. k, {}, w)
      end
      local sc = N3.copy("Scanner", big, {})
      for k = 1, 3 do askers[k].S.visit() end
      N3.run(120)
      T.eq(sc.S.gave, 180, "a copy gives 180 prices in a visit (" .. sc.S.gave .. ")")
      T.ok(sc.S.capped > 0, "and counts the questions past that (" .. sc.S.capped .. ")")
      T.ok(askers[1].prices[300241] and askers[2].prices[300241] and askers[3].prices[300241], "the item all three asked for is among them")
    end,
  },
  {
    name = "priceshare-in-the-game",
    about = "the real client: the option is on a settings page, a visit asks on the hidden channel for what this character lacks, an answer is taken and the tooltip says it's shared",
    race = "Orc", class = "WARRIOR", level = 10,
    run = function(T)
      local RG, G = T.RG, T.W.G
      T.ok(RG.Opt("sharePrices") ~= false, "sharing is on by default")
      T.ok(RG.PriceShareOn and RG.PriceShareOn(), "and the sharing code agrees")
      -- an answer from another player for an item with no price
      RG.db.prices[FEATHER] = nil
      T.W.fire("CHAT_MSG_ADDON", "WPAHh", "A|" .. FEATHER .. ":49:52:10:300", "CHANNEL", "Someone-Forever")
      local rec = RG.db.prices[FEATHER]
      T.ok(rec and rec.price == 49 and rec.src == "s", "an answer heard on the channel is taken as a shared price")
      T.eq(RG.__tipPrice(FEATHER), 52, "the tooltip's price is the value of its listings")
      -- how it went is kept, a line a day, with the account
      RG.PriceShareFlush()
      local today = G.date("%Y-%m-%d")
      local row = RG.root.shareLog and RG.root.shareLog[today]
      T.ok(type(row) == "table" and row.got == 1 and row.peers == 1, "the day's line in the saved log counts the price taken and the player heard (" .. tostring(row and row.got) .. ", " .. tostring(row and row.peers) .. ")")
      RG.PriceShareFlush()
      T.eq(RG.root.shareLog[today].got, 1, "and counts it once")
      -- when a full scan last read every auction is the account's, like the prices
      RG.db.ahFullAt = 12345
      T.eq(RG.root.markets.Horde.ahFullAt, 12345, "the time of the last complete full scan is kept with the account's Horde market, not the character")
      RG.db.ahFullAt = nil
      -- your own look at its listings takes over again
      local ids = RG.PriceWantedIDs()
      T.ok(type(ids) == "table", "the scan's list of wanted items is there for asking")
      RG.db.sharePrices = false
      RG.db.prices[STONE] = nil
      T.W.fire("CHAT_MSG_ADDON", "WPAHh", "A|" .. STONE .. ":166:0:1:5000", "CHANNEL", "Someone-Forever")
      T.ok(RG.db.prices[STONE] == nil, "with the option off nothing is taken")
      RG.db.sharePrices = nil
      -- the other side's prices, and copies from before the markets were kept apart, aren't heard
      T.W.fire("CHAT_MSG_ADDON", "WPAHa", "A|" .. STONE .. ":166:0:1:5000", "CHANNEL", "Someone-Forever")
      T.ok(RG.db.prices[STONE] == nil, "an Alliance player's price isn't taken by a Horde character")
      T.W.fire("CHAT_MSG_ADDON", "WPAH", "A|" .. STONE .. ":167:0:1:5000", "CHANNEL", "Someone-Forever")
      T.ok(RG.db.prices[STONE] == nil, "nor an old copy's, with every market mixed")
      -- a price shared is your side's, even while you stand at a goblin Auction House
      RG.ahMarket = "Neutral"
      T.W.fire("CHAT_MSG_ADDON", "WPAHh", "A|" .. STONE .. ":168:0:1:5000", "CHANNEL", "Someone-Forever")
      RG.ahMarket = nil
      T.eq(RG.MarketPrices("Horde")[STONE] and RG.MarketPrices("Horde")[STONE].price, 168, "a Horde player's price goes to the Horde market")
      T.ok(RG.MarketPrices("Neutral")[STONE] == nil, "and never to the neutral one")
      RG.db.sharePrices = nil
    end,
  },
}
