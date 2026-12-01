-- The Waypath+ AH line on item tooltips: our own scan's price (never another add-on's) on every item that can go on
-- the Auction House, with how old it is; "N/A" when it hasn't been scanned.
local FROST_OIL, LINEN = 3829, 2589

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
      T.ok(left and left:find("N/A", 1, true), "not scanned: N/A (" .. tostring(left) .. ")")
      T.ok(right and right:find("not scanned", 1, true), "and says so on the right (" .. tostring(right) .. ")")
      -- a full scan's market value wins over the one cheap listing
      RG.db.prices[FROST_OIL] = { price = 100, t = time() - 2 * 3600, seen = time() - 2 * 3600, n = 12, last = 100, v = 2500 }
      left, right = lineOf(T, FROST_OIL)
      T.ok(left and left:find(RG.Money(2500), 1, true), "the market value, not the cheapest (" .. tostring(left) .. ")")
      T.ok(right and right:find("2h ago", 1, true), "how old it is (" .. tostring(right) .. ")")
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
      T.ok(left and left:find(RG.Money(40), 1, true), "none listed: the last price seen (" .. tostring(left) .. ")")
      T.ok(right and right:find("none listed", 1, true) and right:find("3d ago", 1, true), "none listed, 3d ago (" .. tostring(right) .. ")")
      -- turned off
      RG.db.tooltipAH = false
      T.ok(not lineOf(T, FROST_OIL), "the option turns it off")
      RG.db.tooltipAH = nil
    end,
  },
}
