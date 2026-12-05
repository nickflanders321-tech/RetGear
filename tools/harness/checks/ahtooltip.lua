-- The Waypath+ AH line on item tooltips: our own scan's price (never another add-on's) on every item that can go on
-- the Auction House, with how old it is; "N/A" when it hasn't been scanned. None on an item that can't go there.
local FROST_OIL, LINEN = 3829, 2589
local LOCKBOX, CONJURED_WATER = 5759, 5350   -- Thorium Lockbox (the user's screenshot, 2026-12-04), Conjured Water

local function lineOf(T, id)
  local _G = T.G
  local GameTooltip = _G.GameTooltip
  GameTooltip:SetOwner(_G.UIParent, "ANCHOR_NONE")
  GameTooltip:SetItemByID(id)
  for i = 1, GameTooltip:NumLines() do
    local l = _G["GameTooltipTextLeft" .. i]
    local t = l and l:GetText()
    if t and t:find("Waypath+ AH", 1, true) then
      local r = _G["GameTooltipTextRight" .. i]
      return t, r and r:GetText() or ""
    end
  end
end

return {
  {
    name = "ah-tooltip-line",
    about = "every item's tooltip has one Waypath+ AH line: the scan's market value and its age, or N/A before a scan",
    race = "Orc", class = "WARRIOR", level = 10,
    run = function(T)
      local time = T.G.time
      local RG = T.RG
      RG.db.prices[FROST_OIL] = nil
      local left, right = lineOf(T, FROST_OIL)
      T.ok(right and right:find("N/A", 1, true), "not scanned: N/A (" .. tostring(right) .. ")")
      T.ok(left and left:find("not scanned", 1, true), "and says so on the right (" .. tostring(right) .. ")")
      -- a full scan's market value wins over the one cheap listing
      RG.db.prices[FROST_OIL] = { price = 100, t = time() - 2 * 3600, seen = time() - 2 * 3600, n = 12, last = 100, v = 2500 }
      left, right = lineOf(T, FROST_OIL)
      T.ok(right and right:find(RG.CoinText(2500), 1, true), "the market value, not the cheapest, on the right (" .. tostring(right) .. ")")
      T.ok(left and left:find("2h ago", 1, true), "how old it is, on the left (" .. tostring(left) .. ")")
      -- only once
      local n, _G = 0, T.G
      local GameTooltip = _G.GameTooltip
      for i = 1, GameTooltip:NumLines() do
        local t = _G["GameTooltipTextLeft" .. i]:GetText()
        if t and t:find("Waypath+ AH", 1, true) then n = n + 1 end
      end
      T.eq(n, 1, "one line only")
      -- none listed now: the last price, and says so
      RG.db.prices[LINEN] = { price = 40, t = time() - 3 * 86400, n = 0, none = true, last = 40 }
      left, right = lineOf(T, LINEN)
      T.ok(right and right:find(RG.CoinText(40), 1, true), "none listed: the last price seen (" .. tostring(right) .. ")")
      T.ok(left and left:find("none listed", 1, true) and left:find("3d ago", 1, true), "none listed, 3d ago (" .. tostring(left) .. ")")
      -- another add-on's price block (Auctionator's Vendor / Auction / Inventory): ours goes right under Vendor
      local _G = T.G
      local tt = _G.GameTooltip
      tt:HookScript("OnTooltipSetItem", function(self)
        self:AddDoubleLine("|cffffd100Vendor|r", "1s 75c"); self:AddDoubleLine("Auction", "unknown"); self:AddLine("Inventory")
      end)
      lineOf(T, FROST_OIL)
      local order = {}
      for i = 1, tt:NumLines() do order[#order + 1] = tostring(_G["GameTooltipTextLeft" .. i]:GetText()) end
      local function at(pat) for i, t in ipairs(order) do if t:find(pat, 1, true) then return i end end end
      T.ok(at("Vendor") and at("Waypath+ AH") == at("Vendor") + 1, "right under the Vendor line: " .. table.concat(order, " / "))
      T.ok(at("Auction") == at("Waypath+ AH") + 1 and at("Inventory") == at("Auction") + 1, "the lines below move down one, in order")
      T.eq(_G["GameTooltipTextRight" .. at("Auction")]:GetText(), "unknown", "their right-hand text moves with them")
      T.ok(_G["GameTooltipTextRight" .. at("Inventory")]:GetText() == nil, "a line without right-hand text stays without")
      T.ok(RG.CoinText(17500):find("|TInterface\\MoneyFrame\\UI-SilverIcon", 1, true), "the coins are the game's coin textures: " .. RG.CoinText(17500))
      -- laid out like Auctionator's vendor price: "1 <silver> 75 <copper>", "2 <gold> 05 <silver> 00 <copper>"
      local function shape(c) return (RG.CoinText(c):gsub("|T[^|]-UI%-(%a+)Icon:12:12:0:0|t", "<%1>")) end
      T.eq(shape(175), "1 <Silver> 75 <Copper>", "1s 75c")
      T.eq(shape(20500), "2 <Gold> 05 <Silver> 00 <Copper>", "2g 5s")
      T.eq(shape(7), "7 <Copper>", "7c")
      -- turned off
      RG.db.tooltipAH = false
      T.ok(not lineOf(T, FROST_OIL), "the option turns it off")
      RG.db.tooltipAH = nil
    end,
  },
  {
    name = "ah-tooltip-not-auctionable",
    about = "no Waypath+ AH line on an item that can't go on the Auction House: a locked box (the user's Thorium Lockbox showed 'none listed · N/A', 2026-12-04) and a conjured item, as on bound and quest items; an item that can keeps its line",
    race = "Orc", class = "MAGE", level = 50,
    run = function(T)
      local W, G = T.W, T.G
      -- (the game's tooltip says so under the name; the simulated world's items know no locks or conjuring)
      local SAYS = { [LOCKBOX] = "Locked", [CONJURED_WATER] = "Conjured Item" }
      local base = W.itemTooltip
      W.itemTooltip = function(link)
        local name, full, id, lines = base(link)
        if name and SAYS[id] then
          local copy = { lines[1], { leftText = SAYS[id] } }
          for i = 2, #lines do copy[#copy + 1] = lines[i] end
          lines = copy
        end
        return name, full, id, lines
      end
      for _, id in ipairs({ LOCKBOX, CONJURED_WATER }) do
        T.RG.db.prices[id] = { t = G.time() - 20 * 3600, n = 0, none = true }   -- (as the user's scan had the lockbox: none listed)
        local left = lineOf(T, id)
        local second = G.GameTooltipTextLeft2 and G.GameTooltipTextLeft2:GetText()
        T.ok(second == SAYS[id], "the tooltip of item " .. id .. " says " .. SAYS[id] .. " (" .. tostring(second) .. ")")
        T.ok(not left, "and has no Waypath+ AH line (" .. tostring(left) .. ")")
      end
      T.ok(lineOf(T, FROST_OIL) ~= nil, "an item that can go on the AH keeps its line")
      W.itemTooltip = base
    end,
  },
}
