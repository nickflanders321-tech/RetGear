-- Auction House prices (Auction.lua): what an item's listings are worth, read from the Sell and Buy tabs and from a
-- full scan. Prices seen in game on 1 Dec 2026 that came out wrong, as checks.
local function repeated(list)
  local out = {}
  for _, x in ipairs(list) do for _ = 1, x[2] do out[#out + 1] = x[1] end end
  return out
end
-- Felcloth as it was listed: 307, the cheapest 50 at 1g 25s, then 39 at 1g 50s, and the bulk around 4g to 5g 75s
local FELCLOTH = { { 12500, 50 }, { 15000, 39 }, { 20000, 3 }, { 30000, 10 }, { 31281, 2 }, { 31597, 9 }, { 39097, 2 },
  { 39996, 10 }, { 39997, 9 }, { 39998, 15 }, { 39999, 31 }, { 42067, 5 }, { 42069, 20 }, { 50000, 14 }, { 56969, 20 },
  { 57400, 3 }, { 57497, 25 }, { 57499, 9 }, { 57500, 22 }, { 58199, 6 }, { 88400, 3 } }

return {
  {
    name = "ah-value-keeps-a-big-cheap-lot",
    about = "an item's value is the average of its cheapest listings: a big cheap lot counts (Felcloth, 89 of 307 at 1g 25s to 1g 50s, was priced at 3g 68s), one stray cheap listing doesn't",
    run = function(T)
      local v = T.RG.__scanValue(repeated(FELCLOTH))
      T.ok(v and v >= 12500 and v <= 15000, "Felcloth is worth what its cheapest 89 cost (1g 25s to 1g 50s), not 3g 68s (" .. tostring(v) .. ")")
      -- one 10c listing among twenty at 1g is still a mistake, not the market
      local bait = { 10 }
      for _ = 1, 20 do bait[#bait + 1] = 10000 end
      T.eq(T.RG.__scanValue(bait), 10000, "one stray 10c listing among twenty at 1g doesn't make it worth 10c")
    end,
  },
  {
    name = "ah-item-listings-not-divided",
    about = "an item that doesn't stack: a line of its listings stands for several identical auctions, and the price is one item's (Libram of Focus, 33 at 3g 0s 89c, was priced at 9s 12c)",
    run = function(T)
      local RG, G = T.RG, T.W.G
      local LIBRAM = 18333
      local rows = { { 30089, 33 }, { 39389, 1 }, { 39489, 1 }, { 39499, 4 }, { 115598, 2 }, { 1007500, 1 } }
      local CA = T.W.apis.C_AuctionHouse
      local saved = { n = rawget(CA, "GetNumItemSearchResults"), i = rawget(CA, "GetItemSearchResultInfo") }
      CA.GetNumItemSearchResults = function() return #rows end
      CA.GetItemSearchResultInfo = function(_, i) local r = rows[i]; return r and { buyoutAmount = r[1], quantity = r[2] } end
      RG.db.prices[LIBRAM] = nil
      RG.__readItemSearch({ itemID = LIBRAM, itemSuffix = 0 })
      CA.GetNumItemSearchResults, CA.GetItemSearchResultInfo = saved.n, saved.i
      local rec = RG.db.prices[LIBRAM]
      T.eq(rec and rec.price, 30089, "the cheapest is 3g 0s 89c")
      T.eq(rec and rec.n, 42, "42 are listed (not 6 lines)")
      T.eq(rec and rec.v, 30089, "and that's what its listings are worth")
      T.eq(RG.__tipPrice(LIBRAM), 30089, "the tooltip says 3g 0s 89c")
    end,
  },
  {
    name = "ah-tooltip-is-what-is-listed-now",
    about = "the tooltip's price is the value of the listings at the last look, not the 14-day market value; a commodity counts every item of a line",
    run = function(T)
      local RG, G = T.RG, T.W.G
      local FEL = 14256
      -- three days of a 3g 60s market value, then today's listings
      local today = math.floor(G.time() / 86400)
      RG.db.prices[FEL] = { price = 36000, t = G.time() - 86400, n = 200, last = 36000, seen = G.time() - 86400,
        d = { [today - 1] = { 36000, 1, true }, [today - 2] = { 36000, 1, true }, [today - 3] = { 36000, 1, true } } }
      local CA = T.W.apis.C_AuctionHouse
      local saved = { n = rawget(CA, "GetNumCommoditySearchResults"), i = rawget(CA, "GetCommoditySearchResultInfo") }
      CA.GetNumCommoditySearchResults = function() return #FELCLOTH end
      CA.GetCommoditySearchResultInfo = function(_, i) local r = FELCLOTH[i]; return r and { unitPrice = r[1], quantity = r[2] } end
      RG.__readCommoditySearch(FEL)
      CA.GetNumCommoditySearchResults, CA.GetCommoditySearchResultInfo = saved.n, saved.i
      local rec = RG.db.prices[FEL]
      T.eq(rec and rec.price, 12500, "the cheapest is 1g 25s")
      T.eq(rec and rec.n, 307, "307 are listed (not 21 lines)")
      local tip = RG.__tipPrice(FEL)
      T.ok(tip and tip >= 12500 and tip <= 15000, "the tooltip says what it's listed for now (" .. tostring(tip) .. ")")
      local mv = RG.MarketValue(FEL)
      T.ok(mv and mv > 20000, "the 14-day market value still remembers the earlier days (" .. tostring(mv) .. ")")
    end,
  },
  {
    name = "ah-full-scan-answer-late",
    about = "a full scan whose answer takes longer than the 20 seconds Waypath+ waits is still read when it comes; and it prices a watched item that's on none of this character's lists (Solid Stone, a mining material, without Mining)",
    run = function(T)
      local RG, G = T.RG, T.W.G
      local SOLID, DENSE = 7912, 12365
      local CA = T.W.apis.C_AuctionHouse
      rawset(G, "AuctionHouseFrame", { IsShown = function() return true end })
      local asked = 0
      CA.ReplicateItems = function() asked = asked + 1 end
      CA.GetNumReplicateItems = function() return 0 end
      RG.db.lastFullScan = nil
      RG.db.prices[SOLID], RG.db.prices[DENSE] = nil, nil
      RG.ScanAH(true)
      T.eq(asked, 1, "opening the Auction House asks for a full scan")
      T.step(25)   -- no answer in 20 seconds: on to the items one by one
      T.ok(not RG.db.prices[SOLID], "no price for Solid Stone yet")
      -- the answer comes: stacks, with the stack's buyout
      local rows = { { SOLID, 20, 20 * 166 }, { SOLID, 10, 10 * 170 }, { DENSE, 5, 5 * 900 } }
      CA.GetNumReplicateItems = function() return #rows end
      CA.GetReplicateItemInfo = function(i)
        local r = rows[i + 1]
        return nil, nil, r[2], nil, nil, nil, nil, nil, nil, r[3], nil, nil, nil, nil, nil, nil, r[1]
      end
      CA.GetReplicateItemLink = function() return nil end
      T.W.fire("REPLICATE_ITEM_LIST_UPDATE"); T.step(2)
      local rec = RG.db.prices[SOLID]
      T.eq(rec and rec.price, 166, "the late answer is read: Solid Stone's cheapest is 1s 66c")
      T.eq(RG.db.prices[DENSE] and RG.db.prices[DENSE].price, 900, "and Dense Stone's 9s")
      -- the same answer announced again isn't read twice
      rows = { { SOLID, 1, 1 } }
      T.W.fire("REPLICATE_ITEM_LIST_UPDATE"); T.step(2)
      T.eq(RG.db.prices[SOLID] and RG.db.prices[SOLID].price, 166, "an update nobody asked for is left alone")
      rawset(G, "AuctionHouseFrame", nil)
    end,
  },
  {
    name = "ah-full-scan-counts-every-listing",
    about = "a full scan values an item from every listing, not the first ones the server sends: Thick Leather, 6,733 listed from 6s 49c, was 1g 71s when a greedy seller's stacks came first",
    run = function(T)
      local RG, G = T.RG, T.W.G
      local THICK, RUNECLOTH = 4304, 14047
      local CA = T.W.apis.C_AuctionHouse
      rawset(G, "AuctionHouseFrame", { IsShown = function() return true end })
      CA.ReplicateItems = function() end
      CA.GetNumReplicateItems = function() return 0 end
      RG.db.lastFullScan = nil
      RG.db.prices[THICK], RG.db.prices[RUNECLOTH] = nil, nil
      RG.ScanAH(true)
      -- 25 stacks of 20 at 1g 71s read first (500 items: more than the old sample of 400, or 60 for an item nothing
      -- watches), then 330 stacks of 20 from 6s 49c to about 7s 15c
      local rows = {}
      for _, id in ipairs({ THICK, RUNECLOTH }) do
        for _ = 1, 25 do rows[#rows + 1] = { id, 20, 20 * 17100 } end
        for j = 0, 329 do rows[#rows + 1] = { id, 20, 20 * (649 + (j % 67)) } end
      end
      CA.GetNumReplicateItems = function() return #rows end
      CA.GetReplicateItemInfo = function(i)
        local r = rows[i + 1]
        return nil, nil, r[2], nil, nil, nil, nil, nil, nil, r[3], nil, nil, nil, nil, nil, nil, r[1]
      end
      CA.GetReplicateItemLink = function() return nil end
      T.W.fire("REPLICATE_ITEM_LIST_UPDATE"); T.step(30)
      for _, id in ipairs({ THICK, RUNECLOTH }) do
        local rec = RG.db.prices[id]
        T.eq(rec and rec.price, 649, id .. ": the cheapest is 6s 49c")
        local tip = RG.__tipPrice(id)
        T.ok(tip and tip >= 649 and tip <= 700, id .. ": its listings are worth about 6s 60c, not 1g 71s (" .. tostring(tip) .. ")")
      end
      -- the counts give what the list of every item gave
      T.eq(RG.__histValue({ [10] = 1, [10000] = 20 }), 10000, "one stray 10c listing among twenty at 1g still isn't the market")
      rawset(G, "AuctionHouseFrame", nil)
    end,
  },
  {
    name = "ah-full-scan-no-long-frame",
    about = "a full scan of a busy Auction House (40,000 auctions of 6,000 items) is read and written down a few milliseconds a frame: writing every price down at the end was a frame of 420 ms (StutterAlert, 2026-12-06)",
    run = function(T)
      local RG, G = T.RG, T.W.G
      local THICK = 4304
      local CA = T.W.apis.C_AuctionHouse
      rawset(G, "AuctionHouseFrame", { IsShown = function() return true end })
      CA.ReplicateItems = function() end
      CA.GetNumReplicateItems = function() return 0 end
      RG.db.lastFullScan = nil
      RG.db.prices[THICK] = nil
      RG.ScanAH(true)
      local rows = {}
      for j = 0, 39999 do
        local id = (j % 6000 == 0) and THICK or (30000 + j % 6000)
        rows[#rows + 1] = { id, 5, 5 * (700 + (j % 97)) }
      end
      CA.GetNumReplicateItems = function() return #rows end
      CA.GetReplicateItemInfo = function(i)
        local r = rows[i + 1]
        return nil, nil, r[2], nil, nil, nil, nil, nil, nil, r[3], nil, nil, nil, nil, nil, nil, r[1]
      end
      CA.GetReplicateItemLink = function() return nil end
      G.WaypathDB.perfSlow = {}
      T.W.fire("REPLICATE_ITEM_LIST_UPDATE"); T.step(60)
      local last = RG.db.ahLast
      T.ok(last and last.kind == "full" and last.auctions == 40000, "the scan finished")
      T.ok(last and (last.others or 0) >= 5900, "every other item's last price remembered (" .. tostring(last and last.others) .. ")")
      T.eq(RG.db.prices[THICK] and RG.db.prices[THICK].price, 700, "a watched item's price written down")
      local slow = {}
      for _, s in ipairs(G.WaypathDB.perfSlow) do if s.n == "AH full scan" then slow[#slow + 1] = s.ms .. " ms" end end
      T.eq(table.concat(slow, ", "), "", "no frame of the scan took 20 ms or more")
      rawset(G, "AuctionHouseFrame", nil)
    end,
  },
  {
    name = "ah-full-scan-updates-once-watched",
    about = "a full scan gives today's price to an item with days of history that this character no longer watches (it used to keep the price of the day it was last watched), takes over from a price another player shared, and notes when it read every auction",
    run = function(T)
      local RG, G = T.RG, T.W.G
      local ITEM = 987654   -- (an item nothing watches)
      local CA = T.W.apis.C_AuctionHouse
      rawset(G, "AuctionHouseFrame", { IsShown = function() return true end })
      CA.ReplicateItems = function() end
      CA.GetNumReplicateItems = function() return 0 end
      RG.db.lastFullScan, RG.db.ahFullAt = nil, nil
      T.ok(not RG.IsPriceWatched(ITEM) and not RG.PriceWantedIDs()[ITEM], "the item is on none of this character's lists")
      RG.db.prices[ITEM] = { price = 5, last = 5, t = 1000, seen = 1000, n = 1, src = "s", d = { [1] = { 5, 1, true } } }
      RG.ScanAH(true)
      local rows = {}
      for j = 0, 59 do rows[#rows + 1] = { ITEM, 20, 20 * (649 + (j % 7)) } end
      CA.GetNumReplicateItems = function() return #rows end
      CA.GetReplicateItemInfo = function(i)
        local r = rows[i + 1]
        return nil, nil, r[2], nil, nil, nil, nil, nil, nil, r[3], nil, nil, nil, nil, nil, nil, r[1]
      end
      CA.GetReplicateItemLink = function() return nil end
      T.W.fire("REPLICATE_ITEM_LIST_UPDATE"); T.step(30)
      local rec = RG.db.prices[ITEM]
      T.eq(rec and rec.price, 649, "its price is the scan's")
      T.ok(rec and rec.t > 1000 and rec.src == nil, "seen now, and your own again, not a shared one")
      T.ok(rec and rec.d ~= nil, "its days of history stay")
      T.ok(type(RG.db.ahFullAt) == "number", "and the scan notes that it read every auction")
      rawset(G, "AuctionHouseFrame", nil)
    end,
  },
  {
    name = "ah-price-follows-cheapest-not-one-greedy-listing",
    about = "the price shown is what's listed now, not a 14-day average; one greedy listing among days of normal prices doesn't move it (Bolt of Runecloth, 28s, shown at ~20g after one scan found a lone bolt at 29g)",
    run = function(T)
      local RG, G = T.RG, T.W.G
      local BOLT, today, now = 14048, math.floor(G.time() / 86400), G.time()
      -- a week of 29s, then today: a scan at 28s51c and a later one with one bolt left, at 29g
      local d = {}
      for k = 1, 7 do d[today - k] = { 2900, 1, true } end
      d[today] = { 292851, 2, true }
      RG.db.prices[BOLT] = { price = 290000, v = 290000, vt = now, seen = now, t = now, n = 1, last = 290000, d = d }
      local mv = RG.MarketValue(BOLT)
      T.ok(mv and mv < 3500, "the market value leaves the day with the lone listing out (" .. tostring(mv) .. ")")
      local p = RG.Price(BOLT)
      T.ok(p and p < 3500, "so one bolt at 29g doesn't make it 29g (" .. tostring(p) .. ")")
      -- plenty listed: what's listed now is the price, whatever the last two weeks were
      RG.db.prices[BOLT] = { price = 100, v = 100, vt = now, seen = now, t = now, n = 100, last = 100, d = d }
      T.eq(RG.Price(BOLT), 100, "100 listed at 1s are 1s, not an average with last week")
      -- listed high but plenty of them: that's the market
      RG.db.prices[BOLT] = { price = 9000, v = 9000, vt = now, seen = now, t = now, n = 40, last = 9000, d = d }
      T.eq(RG.Price(BOLT), 9000, "40 listed at 90s is 90s")
    end,
  },
  {
    name = "ah-old-prices-let-go",
    about = "prices worked out before the fixes are let go once: records with a history go, the others keep their cheapest price",
    run = function(T)
      local RG = T.RG
      RG.db.priceRule = nil
      RG.db.lastFullScan = 12345
      RG.db.prices[18333] = { price = 912, t = 1, n = 6, last = 912, d = { [1] = { 912, 1, true } }, v = 912, vt = 1 }
      RG.db.prices[7912] = { price = 166, t = 1, n = 30, last = 166, v = 400, vt = 1 }
      RG.__fixOldPrices()
      T.ok(RG.db.prices[18333] == nil, "a record with a history (it may hold a divided price) is gone")
      local rec = RG.db.prices[7912]
      T.ok(rec and rec.price == 166 and rec.v == nil, "one a full scan saw keeps its cheapest price, without the old value")
      T.eq(RG.db.priceRule, 2, "done once")
      T.ok(RG.db.lastFullScan == nil, "and the next visit can scan in full straight away")
      RG.db.prices[18333] = { price = 30089, t = 2, n = 42, last = 30089, d = { [2] = { 30089, 1, true } } }
      RG.__fixOldPrices()
      T.ok(RG.db.prices[18333] ~= nil, "prices recorded after that stay")
    end,
  },
}
