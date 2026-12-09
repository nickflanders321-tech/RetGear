-- Auction House markets (Core.lua, Auction.lua): the Horde's, the Alliance's and the goblins' neutral one (Booty Bay,
-- Gadgetzan, Everlook) each keep prices of their own. They used to be one list for the account, so a scan at a goblin
-- Auction House, or on a character of the other side, replaced your own side's prices.
local LINEN = 2589

local function lineTexts(T, id)
  local _G = T.G
  local GameTooltip = _G.GameTooltip
  GameTooltip:SetOwner(_G.UIParent, "ANCHOR_NONE")
  GameTooltip:SetItemByID(id)
  local out = {}
  for i = 1, GameTooltip:NumLines() do
    local l = _G["GameTooltipTextLeft" .. i]
    local t = l and l:GetText()
    if t and t:find("Waypath+ AH", 1, true) then
      local r = _G["GameTooltipTextRight" .. i]
      out[#out + 1] = { t, r and r:GetText() or "" }
    end
  end
  return out
end

return {
  {
    name = "ah-markets-old-prices-split",
    about = "the account's one price list from before is copied to each side's market (the Horde's and the Alliance's apart), and the neutral market starts empty",
    race = "Orc", class = "WARRIOR", level = 10,
    run = function(T)
      local RG = T.RG
      local m = RG.root.markets
      T.ok(type(m) == "table" and m.Horde and m.Alliance and m.Neutral, "the account keeps three markets")
      T.ok(RG.root.prices == nil, "and no price list of the old kind")
      T.eq(RG.HomeMarket(), "Horde", "an orc's own market is the Horde's")
      RG.db.prices[LINEN] = { price = 50, t = T.G.time(), n = 3 }
      T.ok(m.Horde.prices[LINEN] and not m.Alliance.prices[LINEN] and not m.Neutral.prices[LINEN], "a price of this character's goes to the Horde market only")
      -- the move itself, on an account saved before the markets
      local root = { profilesMigrated = true, prices = { [LINEN] = { price = 70, t = 1, d = { [1] = { 70, 1 } } } }, ahFullAt = 99 }
      local savedRoot, savedDB, savedProfile = RG.root, RG.db, RG.profile
      local ok = pcall(function()
        T.G.WaypathDB = root
        RG.InitDB()
      end)
      local moved = root.markets
      T.ok(ok and type(moved) == "table", "an old saved file loads")
      T.eq(moved and moved.Horde.prices[LINEN].price, 70, "the Horde market has the old price")
      T.eq(moved and moved.Alliance.prices[LINEN].price, 70, "the Alliance market has it too")
      T.ok(moved and moved.Alliance.prices[LINEN] ~= moved.Horde.prices[LINEN] and moved.Alliance.prices[LINEN].d ~= moved.Horde.prices[LINEN].d, "as a copy of its own (a scan on one side doesn't change the other's)")
      T.ok(moved and next(moved.Neutral.prices or {}) == nil, "the neutral market starts empty")
      T.eq(moved and moved.Horde.ahFullAt, 99, "the last complete scan's time goes with it")
      T.ok(root.prices == nil and root.ahFullAt == nil, "and the old list is gone")
      T.G.WaypathDB, RG.root, RG.db, RG.profile = savedRoot, savedRoot, savedDB, savedProfile
    end,
  },
  {
    name = "ah-markets-goblin-auction-house",
    about = "at a goblin Auction House (an auctioneer of no side) prices go to the neutral market and the tooltip shows its price; when it shuts, your own side's again, with the neutral price on a line of its own",
    race = "Orc", class = "WARRIOR", level = 10,
    run = function(T)
      local RG, G = T.RG, T.G
      RG.MarketPrices("Horde")[LINEN] = { price = 40, t = G.time(), seen = G.time(), n = 5, last = 40 }
      RG.MarketPrices("Neutral")[LINEN] = nil
      -- the goblin's auctioneer: an npc of no side
      local ue, uf = G.UnitExists, G.UnitFactionGroup
      rawset(G, "UnitExists", function(u) if u == "npc" then return true end return ue(u) end)
      rawset(G, "UnitFactionGroup", function(u) if u == "npc" then return nil end return uf(u) end)
      T.eq(RG.__marketHere(), "Neutral", "an auctioneer of no side is the neutral market")
      rawset(G, "UnitFactionGroup", function(u) if u == "npc" then return "Horde", "Horde" end return uf(u) end)
      T.eq(RG.__marketHere(), "Horde", "a Horde auctioneer is the Horde's")
      rawset(G, "UnitFactionGroup", function(u) if u == "npc" then return nil end return uf(u) end)
      local savedOpt = RG.db.autoScan
      RG.db.autoScan = false
      rawset(G, "AuctionHouseFrame", { IsShown = function() return true end })
      T.W.fire("AUCTION_HOUSE_SHOW")
      T.eq(RG.PriceMarket(), "Neutral", "at the goblins' Auction House prices are the neutral market's")
      RG.db.prices[LINEN] = { price = 90, t = G.time(), seen = G.time(), n = 2, last = 90 }
      T.eq(RG.MarketPrices("Neutral")[LINEN].price, 90, "a price seen there goes to the neutral market")
      T.eq(RG.MarketPrices("Horde")[LINEN].price, 40, "and leaves the Horde's alone")
      local lines = lineTexts(T, LINEN)
      T.ok(lines[1] and lines[1][1]:find("neutral", 1, true) ~= nil, "the tooltip's line says neutral (" .. tostring(lines[1] and lines[1][1]) .. ")")
      T.ok(lines[2] and lines[2][1]:find("Horde", 1, true) ~= nil, "and a second line has the Horde's price (" .. tostring(lines[2] and lines[2][1]) .. ")")
      rawset(G, "AuctionHouseFrame", nil)
      T.W.fire("AUCTION_HOUSE_CLOSED")
      T.eq(RG.PriceMarket(), "Horde", "once it shuts, prices are the Horde's again")
      T.eq(RG.Price(LINEN), 40, "the guide's price is the Horde's")
      lines = lineTexts(T, LINEN)
      T.eq(#lines, 2, "the tooltip has two Waypath+ AH lines")
      T.ok(lines[1] and not lines[1][1]:find("neutral", 1, true), "your side's first")
      T.ok(lines[2] and lines[2][1]:find("neutral", 1, true) ~= nil, "then the neutral one")
      rawset(G, "UnitExists", ue); rawset(G, "UnitFactionGroup", uf)
      RG.db.autoScan = savedOpt
    end,
  },
}
