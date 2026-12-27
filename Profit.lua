-- What an item brings at the Auction House against a vendor, which bag items could be auctioned, and the warning
-- when a piece of your 2nd spec's set is sold at a vendor. (The "worth more on the AH" guard that used to live here,
-- with its bag coins, tooltip line, vendor warnings and /wp profit, is gone.)
local _, RG = ...
local RED = RG.COLORS.RED
local AH_CUT = 0.05 -- the Auction House keeps 5% of the sale
local function classOf(id)
  local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if not fn then return nil end
  return select(6, fn(id))
end

-- ---------------------------------------------------------------------------
-- Pricing one item
-- ---------------------------------------------------------------------------
-- Returns a table for one unit of an item, or nil if it can't be sold:
--   { ah = lowest listing, net = what you keep after the AH cut,
--     vendor = vendor price, gain = net - vendor, src = price source }
-- Bind on Pickup and quest items can never go on the Auction House, whatever a price list says
local function neverAuctioned(id)
  local bind = select(14, RG.ItemInfo(id))
  return bind == 1 or bind == 4
end
RG.NeverAuctioned = neverAuctioned
-- What it brings at the AH against a vendor. The AH side is what it really sells for (RG.SellPrice: the cheapest
-- listing now when that's lower than the market value, your own sales, its own random-enchant variant), less the cut.
function RG.ProfitInfo(id, link)
  if not id then return nil end
  local vendor = select(11, RG.ItemInfo(id)) or 0
  if neverAuctioned(id) then return { vendor = vendor, bound = true } end
  local _, src, rec = RG.Price(id)
  local ah, why = RG.SellPrice(id, link)
  if not ah or (rec and rec.none and not (why and why.variant)) then return { vendor = vendor, unpriced = true } end
  local net = math.floor(ah * (1 - AH_CUT))
  return { ah = ah, net = net, vendor = vendor, gain = net - vendor, src = src, age = rec and rec.t, why = why, slow = why and why.slow }
end

-- ---------------------------------------------------------------------------
-- Bag scan
-- ---------------------------------------------------------------------------
local C = C_Container
local function numSlots(bag) return ((C and C.GetContainerNumSlots) or GetContainerNumSlots)(bag) or 0 end
local function slotInfo(bag, slot) return C and C.GetContainerItemInfo and C.GetContainerItemInfo(bag, slot) end
-- soulbound: the slot says so, or the game does when asked about that bag slot (a Bind on Equip piece you wore)
local function bound(bag, slot, info)
  if info.isBound then return true end
  if C_Item and C_Item.IsBound and ItemLocation and ItemLocation.CreateFromBagAndSlot then
    local ok, b = pcall(function() return C_Item.IsBound(ItemLocation:CreateFromBagAndSlot(bag, slot)) end)
    if ok and b == true then return true end
  end
  return info.itemID and neverAuctioned(info.itemID) or false
end
RG.BagSlotBound = function(bag, slot) local info = slotInfo(bag, slot); return info and bound(bag, slot, info) or false end

-- Items in your bags that could go on the AH: not soulbound, not quest items.
local sellable, sellStamp = {}, nil
function RG.BagSellSet()
  if sellStamp and GetTime() - sellStamp < 2 then return sellable end
  sellStamp = GetTime()
  local set = {}
  for bag = 0, 4 do
    for slot = 1, numSlots(bag) do
      local info = slotInfo(bag, slot)
      if info and info.itemID and not bound(bag, slot, info) and classOf(info.itemID) ~= 12 then set[info.itemID] = (set[info.itemID] or 0) + (info.stackCount or 1) end
    end
  end
  sellable = set
  return set
end
-- ...as a list, for the Auction House scan (greys left out)
function RG.BagSellIDs()
  local out = {}
  for id in pairs(RG.BagSellSet()) do
    local q = select(3, RG.ItemInfo(id))
    if q == nil or q >= 1 then out[#out + 1] = id end
  end
  return out
end
local function invalidate() sellStamp = nil end
RG.ProfitInvalidate = invalidate

-- ---------------------------------------------------------------------------
-- Every button of the open bags
-- ---------------------------------------------------------------------------
local function eachBagButton(fn)
  -- Modern bags (one frame per bag, or the combined backpack)
  local frames = {}
  if ContainerFrameCombinedBags then frames[#frames + 1] = ContainerFrameCombinedBags end
  for i = 1, 13 do local f = _G["ContainerFrame" .. i]; if f then frames[#frames + 1] = f end end
  for _, f in ipairs(frames) do
    if f:IsShown() then
      if f.EnumerateValidItems then
        for _, b in f:EnumerateValidItems() do
          local bag = b.GetBagID and b:GetBagID()
          if bag then fn(b, bag, b:GetID()) end
        end
      else
        local bag = f.GetID and f:GetID()
        local name = f.GetName and f:GetName()
        for j = 1, 36 do
          local b = name and _G[name .. "Item" .. j]
          if not b then break end
          fn(b, bag, b:GetID())
        end
      end
    end
  end
end
RG.EachBagButton = eachBagButton

-- ---------------------------------------------------------------------------
-- At the vendor: a piece of your 2nd spec's set sold? Offer to buy it back
-- ---------------------------------------------------------------------------
local atVendor, watched = false, {}
local function counts()
  local out = {}
  for bag = 0, 4 do
    for slot = 1, numSlots(bag) do
      local info = slotInfo(bag, slot)
      if info and info.itemID then out[info.itemID] = (out[info.itemID] or 0) + (info.stackCount or 1) end
    end
  end
  return out
end
local function buybackIndex(id)
  if not (GetNumBuybackItems and GetBuybackItemLink) then return nil end
  for i = GetNumBuybackItems(), 1, -1 do
    local link = GetBuybackItemLink(i)
    if link and tonumber(link:match("item:(%d+)")) == id then return i end
  end
end

local function onVendor()
  atVendor = true
  watched = {}
  if not (RG.HealSet and RG.SecondSetOn and RG.SecondSetOn()) then return end
  local have = counts()
  local _, _, keep = RG.HealSet()
  for id in pairs(keep) do
    if have[id] then watched[id] = have[id] end
  end
end

local function checkSold()
  if not atVendor or not next(watched) then return end
  local have = counts()
  for id, was in pairs(watched) do
    local now = have[id] or 0
    if now < was then
      watched[id] = now
      if buybackIndex(id) then
        local link = select(2, RG.ItemInfo(id)) or "that item"
        RG.Print(RED .. "Careful:|r you sold " .. link .. ", a piece of your " .. (RG.SecondSpecName and RG.SecondSpecName() or "2nd spec") .. " set. Buy it back from the vendor's Buyback tab.")
        if RG.Toast then
          RG.Toast("2nd spec item sold", link .. " was in your " .. (RG.SecondSpecName and RG.SecondSpecName() or "2nd spec") .. " set.", select(10, RG.ItemInfo(id)), "Buy back", function()
            local i = buybackIndex(id)
            if i and MerchantFrame and MerchantFrame:IsShown() then BuybackItem(i); RG.Print("Bought back " .. link .. ".") else RG.Print("Open the vendor again to buy it back.") end
          end, 10)
        end
      end
    end
  end
end

local f = CreateFrame("Frame")
for _, e in ipairs({ "MERCHANT_SHOW", "MERCHANT_CLOSED", "BAG_UPDATE_DELAYED", "AUCTION_HOUSE_CLOSED" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function(_, event)
  if event == "MERCHANT_SHOW" then
    -- let the junk seller run first
    C_Timer.After(1.2, onVendor)
  elseif event == "MERCHANT_CLOSED" then
    atVendor = false; watched = {}
  elseif event == "BAG_UPDATE_DELAYED" then
    invalidate()
    checkSold()
  else
    invalidate()
    if RG.RefreshUI then RG.RefreshUI() end
  end
end)
