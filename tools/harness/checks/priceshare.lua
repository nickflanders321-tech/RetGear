-- Auction House price sharing (PriceShare.lua): copies of the sharing code on a simulated hidden channel. A player
-- with no prices asks; the ones who scanned lately answer, once between them; a shared price is marked, never
-- replaces a newer one of your own, isn't passed on again, and a number far off your own is left alone.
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
    name = "priceshare-not-passed-on",
    about = "a price that was shared with you isn't passed on as if you'd seen it, old prices aren't offered, and with the option off nothing is said or taken",
    run = function(T)
      local N = network(T.RG.__newPriceShare)
      local now = N.t
      local a = N.copy("Asker", {}, { FEL, STONE })
      local b = N.copy("Relay", {
        [FEL] = { price = 12500, t = now - 600, seen = now - 600, n = 307, last = 12500, src = "s" },   -- shared with them
        [STONE] = { price = 166, t = now - 9 * 3600, seen = now - 9 * 3600, n = 5000, last = 166 },     -- nine hours old
      }, {})
      a.S.visit(); N.run(30)
      T.eq(N.count("A"), 0, "nothing to answer with")
      T.ok(a.prices[FEL] == nil and a.prices[STONE] == nil, "so nothing arrives")
      -- the option off
      b.prices[STONE] = { price = 166, t = now, seen = now, n = 5000, last = 166 }
      b.off = true
      a.S.visit(); N.run(30)
      T.eq(N.count("A"), 0, "with the option off a copy doesn't answer")
      b.off, a.off = nil, true
      local before = N.count("Q")
      a.S.visit(); N.run(30)
      T.eq(N.count("Q"), before, "or ask")
      a.S.onMessage("A|" .. STONE .. ":166:0:1:5000", "Relay")
      T.ok(a.prices[STONE] == nil, "or take a price")
    end,
  },
  {
    name = "priceshare-many-items",
    about = "a long list is asked for in several messages, each short enough for the game, and answered the same way",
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
      T.eq(got, 60, "and 60 are answered in a visit")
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
      T.W.fire("CHAT_MSG_ADDON", "WPAH", "A|" .. FEATHER .. ":49:52:10:300", "CHANNEL", "Someone-Forever")
      local rec = RG.db.prices[FEATHER]
      T.ok(rec and rec.price == 49 and rec.src == "s", "an answer heard on the channel is taken as a shared price")
      T.eq(RG.__tipPrice(FEATHER), 52, "the tooltip's price is the value of its listings")
      -- your own look at its listings takes over again
      local ids = RG.PriceWantedIDs()
      T.ok(type(ids) == "table", "the scan's list of wanted items is there for asking")
      RG.db.sharePrices = false
      RG.db.prices[STONE] = nil
      T.W.fire("CHAT_MSG_ADDON", "WPAH", "A|" .. STONE .. ":166:0:1:5000", "CHANNEL", "Someone-Forever")
      T.ok(RG.db.prices[STONE] == nil, "with the option off nothing is taken")
      RG.db.sharePrices = nil
    end,
  },
}
