-- Waypath+ Professions page (Professions > Professions): the professions you're levelling first, one open at a time,
-- with what to do in order (the same errands the tracker follows), the step you're on with its materials, why that
-- recipe, and the route and shopping list to 300 folded under it. Finished ones (300) and the ones you haven't learned
-- are folded groups at the bottom. The panel on the right says how old the prices are, what's left to spend, and the
-- next rank. UI.lua's RENDER.prof, SHOWCASE.prof and ACTIONS.prof call these.
local _, RG = ...
local PP = {}
RG.ProfPage = PP

local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY
local AMBER, WHITE, RED = "|cffe0a84e", "|cffffffff", "|cffff6060"
local floor, max, min = math.floor, math.max, math.min
local function K() return RG.UIKit end
local function S() return RG.UIState end
local function money(c) return RG.MoneyShort and RG.MoneyShort(c) or "" end

local ORDER = { "Mining", "Herbalism", "Skinning", "Blacksmithing", "Engineering", "Alchemy", "Leatherworking", "Tailoring", "Enchanting", "Cooking", "Fishing", "First Aid" }
PP.ORDER = ORDER
local KIND_WORD = { vendor = "vendor", herb = "herb", ore = "ore", stone = "stone", gem = "gem", cloth = "cloth", leather = "leather",
  meat = "meat", fish = "fish", elemental = "elemental", enchant = "enchanting", crafted = "you make it", drop = "drop" }
local SRC_WORD = { ah = "AH", vendor = "vendor", make = "make" }

local function bagsOnly(id)
  local f = (C_Item and C_Item.GetItemCount) or GetItemCount
  return (f and f(id, false)) or 0
end
local function withBank(id) return RG.MatCount and RG.MatCount(id) or bagsOnly(id) end
local function altsOf(id)
  local n = 0
  for _, a in ipairs(RG.AltStock and RG.AltStock(id) or {}) do n = n + (a.n or 0) end
  return n
end
local function ignored(name) return RG.db and RG.db.profIgnore and RG.db.profIgnore[name] end

-- which of your professions are being levelled, finished, or not learned
local function lists(known)
  local levelling, finished, notLearned = {}, {}, {}
  for _, name in ipairs(ORDER) do
    local P, k = RG.PROFESSIONS and RG.PROFESSIONS[name], known[name]
    if P then
      if k and (k.rank or 0) >= 300 then finished[#finished + 1] = name
      elseif k and not ignored(name) then levelling[#levelling + 1] = name
      -- (one you said you'd level in the setup and haven't learned yet: with the others you're levelling, to learn)
      elseif not k and RG.Plans and RG.Plans(name) then levelling[#levelling + 1] = name
      elseif not k then notLearned[#notLearned + 1] = name end
    end
  end
  return levelling, finished, notLearned
end
PP.lists = lists

-- the profession that's open (one at a time): the one you picked, else the first you're levelling
local function openOne(levelling)
  local s = S()
  if s.profOpenNone then return nil end
  if s.profSel and RG.PROFESSIONS[s.profSel] then return s.profSel end
  return levelling[1]
end
PP.openOne = function()
  local lv = lists(RG.Professions())
  return openOne(lv)
end
local function toggle(name)
  local s = S()
  local cur = PP.openOne()
  if cur == name then s.profSel, s.profOpenNone = nil, true else s.profSel, s.profOpenNone = name, nil end
  RG.RefreshUINow()
end

-- one line about where a profession is now ("Heavy Silk Bandage x39  ·  learn it first")
local function summary(name, k, errands)
  local now = RG.ProfNow and RG.ProfNow(name, k and k.rank)
  if not now then return "" end
  if now.done then return GREEN .. "Nothing left to level|r" end
  if now.craft then
    local bits = { WHITE .. now.craft .. "|r" .. GREY .. " x" .. (now.leftWithMisses or now.left or 0) .. "|r" }
    local learn = now.st and now.st.learn
    if now.known ~= true and learn and learn.how ~= "known" and learn.how ~= "auto" then bits[#bits + 1] = AMBER .. "learn it first|r"
    else
      local short = 0
      for _, e in ipairs(now.mats or {}) do if not e.via and e.short > 0 then short = short + 1 end end
      bits[#bits + 1] = short > 0 and (AMBER .. short .. (short == 1 and " material" or " materials") .. " to get|r") or (GREEN .. "ready to make|r")
    end
    return table.concat(bits, GREY .. "  ·  |r")
  end
  local st = now.st
  if st then
    local what = st.gather or st.skin or (st.fish and ("fish in " .. st.fish)) or ""
    return WHITE .. what .. "|r" .. GREY .. "  ·  to " .. st.to .. "|r"
  end
  return ""
end

-- ---------------------------------------------------------------------------
-- The page
-- ---------------------------------------------------------------------------
function PP.render()
  local k = K()
  local known = RG.Professions()
  local n = 0
  local function row() n = n + 1; return k.getRow(n) end
  local function head(t) k.setHeader(row(), t); return k.rows[n] end
  local function line(id, title, sub, right, right2, icon, accent, quality, small)
    local r = row()
    local link = id and select(2, RG.ItemInfo(id))
    k.setItem(r, id, link, title, sub, right, right2, accent, quality, small)
    if icon then r.icon:SetTexture(icon) end
    return r
  end
  local function tbl(cols, cells, opt) local r = row(); RG.UITable(r, cols, cells, opt); return r end
  local function note(text)
    local r = row(); k.setStep(r, "", text, false, nil)
    r.iconBorder:Hide(); r.icon:Hide(); r.tip = nil
    return r
  end
  local levelling, finished, notLearned = lists(known)
  local open = openOne(levelling)
  local errands = {}

  -- no main profession yet: what to pick
  local mains = 0
  for name, P in pairs(RG.PROFESSIONS) do
    if P.kind ~= "secondary" and (known[name] or (RG.Plans and RG.Plans(name))) then mains = mains + 1 end
  end
  if mains == 0 then
    local r = line(nil, WHITE .. "Pick two main professions|r", "Mining + Blacksmithing  ·  Herbalism + Alchemy  ·  Skinning + Leatherworking  ·  Tailoring + Enchanting", "", "", 136240, nil, nil, true)
    r.tip = "Two main professions, plus Cooking, Fishing and First Aid.\n\nLearn one at a trainer and it appears here on its own. Mining also pairs with Engineering. Two gathering professions make the most gold while leveling."
  end

  -- a profession's header row: click to open or fold it
  local function header(name, sub, rightText, isOpen)
    local P = RG.PROFESSIONS[name]
    local r = line(nil, (isOpen and "|cfff5d173" or WHITE) .. name .. "|r", sub, rightText, "", P.icon, isOpen and "gold" or nil)
    r.onClick = function() toggle(name) end
    r.tip = isOpen and "Click to fold it." or "Click to open it."
    return r
  end

  -- one errand of the list under Now, numbered as the tracker numbers it (each profession has its own)
  local function errandRow(e)
    local first, second = RG.ErrandText(e)
    local r = row()
    k.setStep(r, tostring(e.n), first .. (second ~= "" and ("\n" .. GREY .. second .. "|r") or ""), false, function() RG.ErrandGo(e) end)
    local ahOpen = (AuctionHouseFrame and AuctionHouseFrame:IsShown()) or (AuctionFrame and AuctionFrame:IsShown())
    r.tip = (e.kind == "ah" and ahOpen) and "Click: search the Auction House for it." or (e.wp and ("Click: point the arrow at " .. tostring(e.wp[4]) .. ".") or nil)
    if e.tip then r.tip = (r.tip and (r.tip .. "\n") or "") .. e.tip end
  end

  -- an open profession's line under its name: its rank, and the next one ("Apprentice  ·  Journeyman at skill 50, level 10")
  local function rankLine(name, kk)
    local P = RG.PROFESSIONS[name]
    local cap = max(kk.max or 0, kk.rank or 0, 1)
    local nm = (cap <= 75 and "Apprentice") or (cap <= 150 and "Journeyman") or (cap <= 225 and "Expert") or "Artisan"
    for _, rk in ipairs({ { 75, "journeyman", "Journeyman", 50, 10 }, { 150, "expert", "Expert", 125, 20 }, { 225, "artisan", "Artisan", 200, 35 } }) do
      if cap <= rk[1] then
        local at = RG.ProfRankAt and RG.ProfRankAt(P, rk[2], rk[4]) or rk[4]
        return GREY .. nm .. "  ·  " .. rk[3] .. " at skill " .. at .. ", level " .. rk[5] .. "|r"
      end
    end
    return GREY .. nm .. "|r"
  end

  -- the materials of the step, as a table: what you have where, what you need and what it costs
  local MCOLS = { { w = 2.4 }, { w = 0.9, right = true }, { w = 0.9, right = true }, { w = 0.9, right = true }, { w = 0.9, right = true }, { w = 1.0, right = true }, { w = 1.8, right = true } }
  local TOTAL = "|cfff5d173"
  -- a total row: one wide cell, then the Cost column, where it is in the table above (MCOLS: 8.8 wide in all, Cost 1.8)
  local TCOLS = { { w = 7.0 }, { w = 1.8, right = true } }
  local function matsTable(list, ahOpen, shop)
    tbl(MCOLS, { "Material", "Bags", "Bank", "Alts", "Need", "Buy", "Cost" }, { head = true })
    local sum = 0
    for _, e in ipairs(list) do
      local bags = bagsOnly(e.id)
      local bank = max(0, withBank(e.id) - bags)
      local alts = altsOf(e.id)
      local unit, src = RG.MatUnitCost(e.id)
      local gatherer = RG.GatheredBy and RG.GatheredBy(e.id)
      local name = (RG.ItemInfo(e.id)) or e.name or ("item " .. e.id)
      local short = e.short or 0
      local buy = short == 0 and (GREEN .. "-|r") or (gatherer and (GREEN .. "gather|r") or (src == "make" and (GREY .. "make " .. short .. "|r") or (AMBER .. short .. "|r")))
      local cost = (short > 0 and unit and not gatherer) and (money(unit * short) .. GREY .. " " .. (SRC_WORD[src] or "") .. "|r") or (short > 0 and not unit and not gatherer and (GREY .. "no price|r") or "")
      if short > 0 and unit and not gatherer and not (e.via == nil and src == "make") then sum = sum + unit * short end
      local label = (e.via and (GREY .. "  for " .. e.via .. ": |r") or "") .. (short > 0 and WHITE or GREEN) .. name .. "|r"
      local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(e.id)) or (GetItemIcon and GetItemIcon(e.id)) or 134400
      local tips = {}
      if short > 0 then
        local _, _, spot = RG.MatBuy(e.id)
        if src == "ah" then tips[#tips + 1] = ahOpen and "Click: search the Auction House for it." or "At the Auction House, click to search for it." end
        if spot then tips[#tips + 1] = "Sold by " .. tostring(spot[4]) .. (src == "ah" and " too (the Auction House is cheaper, or nearly as cheap and nearer)" or "") .. ". Right-click: point the arrow there." end
      end
      local alt = RG.AltStockText and RG.AltStockText(e.id)
      if alt then tips[#tips + 1] = alt end
      tbl(MCOLS, { label, bags, bank, alts > 0 and alts or "-", e.need, buy, cost }, {
        icon = icon, itemID = e.id, tip = #tips > 0 and (name .. "\n" .. table.concat(tips, "\n")) or nil,
        fn = function() if RG.AHSearchItem and src == "ah" then RG.AHSearchItem(e.id) end end,
        rightFn = function() local _, _, spot = RG.MatBuy(e.id); if spot and RG.ArrowTo then RG.ArrowTo({ spot[1], spot[2], spot[3], (tostring(spot[4]):gsub(" <[^>]*>", "")) }) end end })
    end
    -- the total: the step's shopping (with the recipe, when you buy it), what it sells back, and what it really costs
    local spend = shop and shop.total or sum
    local back = shop and shop.sellBack or 0
    local net = spend - back
    local bits = {}
    if back > 0 then bits[#bits + 1] = GREY .. "sells back |r" .. GREEN .. money(back) .. "|r" end
    bits[#bits + 1] = GREY .. "really costs |r" .. (net > 0 and money(net) or (GREEN .. "nothing|r"))
    tbl(TCOLS, { TOTAL .. "Total|r   " .. table.concat(bits, GREY .. "  ·  |r"), spend > 0 and (TOTAL .. money(spend) .. "|r") or (GREEN .. "nothing to buy|r") },
      { tip = "Total: what you still need to buy for this step at the cheapest place for each (the Auction House or a vendor), with the recipe if you have to buy it." ..
        ((shop and (shop.unknown or 0) > 0) and ("\n" .. shop.unknown .. " without a price aren't in it.") or "") ..
        "\nSells back: what a vendor pays for what you make. Really costs: the difference.\nWhat you own and what you gather yourself aren't in it." })
  end

  -- the profession's whole route from here, as a table
  -- (a crafting profession: what each step costs, what a vendor pays for what you make, and the difference; a
  -- gathering one: what to gather and where)
  local RCOLS = { { w = 0.95 }, { w = 3.0 }, { w = 1.25, right = true }, { w = 1.25, right = true }, { w = 1.25, right = true } }
  local GCOLS = { { w = 1.2 }, { w = 2.35 }, { w = 3.2 } }
  local LEARN_AT = { trainer = "a trainer", vendor = "a vendor", ah = "the Auction House" }
  local function routeTable(name, P, rank, nowSt)
    local crafting = RG.CRAFTING_PROFS and RG.CRAFTING_PROFS[name]
    local sumCost, sumBack, any = 0, 0, false
    if crafting then tbl(RCOLS, { "Skill", "Recipe", "Cost", "Vendor", "Net" }, { head = true })
    else tbl(GCOLS, { "Skill", name == "Fishing" and "Fish" or "Gather", "Where" }, { head = true }) end
    for _, st in ipairs(RG.ProfPlan(P)) do
      if st.to > rank or (st.train and st.from >= rank) then
        local here = nowSt == st
        local skill = st.from .. (st.to ~= st.from and ("-" .. st.to) or "")
        if st.train then
          if crafting then tbl(RCOLS, { skill, AMBER .. "Train " .. st.train .. "|r", "", "", "" }, { tip = "Train " .. st.train })
          else tbl(GCOLS, { skill, AMBER .. "Train " .. st.train .. "|r", "" }, { tip = "Train " .. st.train }) end
        elseif crafting then
          local learn = st.learn
          local buys = learn and learn.how ~= "known" and learn.how ~= "auto" and (learn.cost or 0) > 0
          local what = (here and "|cfff5d173" or WHITE) .. tostring(st.craft or "") .. "|r" .. (st.n and (GREY .. "  x" .. st.n .. "|r") or "") .. (buys and (AMBER .. "  new|r") or "")
          local cost = st.cost and (st.cost + (st.learnCost or 0)) or nil
          local net = (cost and st.back) and (st.back - cost) or nil
          local tip = tostring(st.craft or "") .. (st.mats and ("\n" .. st.mats) or "")
          if buys then tip = tip .. "\n\nLearn it from " .. (LEARN_AT[learn.how] or "a trainer") .. (learn.who and (": " .. learn.who) or "") .. " for " .. money(learn.cost) .. " (in the cost)." end
          if (st.owned or 0) > 0 then tip = tip .. "\n\nYou have " .. money(st.owned) .. " of its materials in your bags and bank: they're free, not in the cost." end
          tbl(RCOLS, { skill, what, cost and money(cost) or "", (st.back and st.back > 0) and money(st.back) or "", net and RG.MoneySigned(net) or "" },
            { picked = here, tip = tip })
          if cost then sumCost, sumBack, any = sumCost + cost, sumBack + (st.back or 0), true end
        else
          local what = (here and "|cfff5d173" or WHITE) .. tostring(st.gather or st.skin or (st.fish and st.fish) or "") .. "|r"
          local where = st.where or (st.gather and ((name == "Mining" and RG.ORE_ZONES or RG.HERB_ZONES or {})[st.gather])) or ""
          -- (Fishing's steps say how to fish there, from what level, and pin the spot)
          if st.lvl and st.fish then where = where .. "  ·  level " .. st.lvl .. "+" end
          local wp = st.fish and st.wp
          tbl(GCOLS, { skill, what, GREY .. where .. "|r" }, { picked = here, fn = wp and function() RG.PinWaypoint(wp) end or nil,
            tip = tostring(st.gather or st.skin or st.fish or "") .. (where ~= "" and ("\n" .. where) or "") .. (st.text and ("\n\n" .. st.text) or "") .. (wp and ("\n\nClick to show " .. tostring(wp[4]) .. " on the map.") or "") })
        end
      end
    end
    if crafting and any then
      tbl(RCOLS, { "", TOTAL .. "Total, " .. rank .. " to 300|r", TOTAL .. money(sumCost) .. "|r", sumBack > 0 and (TOTAL .. money(sumBack) .. "|r") or "", TOTAL .. RG.MoneySigned(sumBack - sumCost) .. "|r" },
        { tip = "Every step from your skill to 300: what you'll buy (materials past what you own, and recipes), what a vendor pays back for what you make, and the difference." })
    end
  end

  -- the shopping list to 300
  local SCOLS = MCOLS
  local function shopTable(shop, ahOpen)
    tbl(SCOLS, { "Item", "Bags", "Bank", "Alts", "Need", "Buy", "Cost" }, { head = true })
    local sum = 0
    for _, l in ipairs(shop.learn or {}) do
      local c = (l.how and l.how.cost) or l.src.price
      local how = l.how and l.how.how or (l.src.how == "Vendor" and "vendor" or "")
      sum = sum + (c or 0)
      tbl(SCOLS, { AMBER .. "Recipe: " .. l.recipe .. "|r", "", "", "", "1", "1", c and (money(c) .. GREY .. " " .. (how == "trainer" and "trainer" or (how == "ah" and "AH" or "vendor")) .. "|r") or "" },
        { icon = "Interface\\Icons\\INV_Scroll_03", tip = RG.RecipeSourceText and RG.RecipeSourceText(l.recipe) or nil })
    end
    for _, e in ipairs(shop.list) do
      local bags = bagsOnly(e.id)
      local bank = max(0, (e.have or 0) - bags)
      local alts = altsOf(e.id)
      local name = (RG.ItemInfo(e.id)) or e.name
      local cost = e.gather and (GREEN .. "you gather it|r") or ((e.short > 0 and e.unit) and (money(e.unit * e.short) .. GREY .. " " .. (SRC_WORD[e.src] or "") .. "|r") or "")
      if not e.gather and e.short > 0 and e.unit then sum = sum + e.unit * e.short end
      local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(e.id)) or (GetItemIcon and GetItemIcon(e.id)) or 134400
      tbl(SCOLS, { (e.short > 0 and WHITE or GREEN) .. name .. "|r" .. GREY .. "  " .. (KIND_WORD[e.kind] or "") .. "|r", bags, bank, alts > 0 and alts or "-", e.need, e.short > 0 and (AMBER .. e.short .. "|r") or (GREEN .. "-|r"), cost },
        { icon = icon, itemID = e.id, fn = function() if RG.AHSearchItem and e.src ~= "vendor" then RG.AHSearchItem(e.id) end end,
          tip = e.short > 0 and (name .. "\n" .. (e.src == "vendor" and "Sold by profession supply vendors." or (ahOpen and "Click: search the Auction House for it." or "At the Auction House, click to search for it."))) or nil })
    end
    tbl(TCOLS, { TOTAL .. "Total to buy, to 300|r", TOTAL .. money(sum) .. "|r" },
      { tip = "Everything still to buy from your skill to 300, at the cheapest place for each, recipes included. What you own and what you gather yourself aren't in it." ..
        ((shop.unknown or 0) > 0 and ("\n" .. shop.unknown .. " without a price aren't in it.") or "") })
  end

  -- the camp object (and, for Cooking, the campfire) that goes with a profession
  local function campRows(sel)
    local list = {}
    for _, o in ipairs(RG.CAMP_OBJECTS or {}) do if o.prof == sel then list[#list + 1] = o end end
    if sel ~= "Cooking" and #list == 0 then return end
    local have = known[sel] and known[sel].rank or 0
    local un = 0
    for _, o in ipairs(list) do if have >= o.skill then un = un + 1 end end
    local isOpen
    n, isOpen = k.fold(n, "profFold", sel .. "#camp", "Camp" .. (#list > 0 and ("  ·  " .. un .. " / " .. #list .. " unlocked") or ""), true)
    if not isOpen then return end
    if sel == "Cooking" then
      local st, left = RG.CampState()
      local txt = st == "active" and (GREEN .. (left and string.format("%d min left", math.ceil(left / 60)) or "Active") .. "|r") or (st == "sitting" and (GOLD .. "Keep sitting...|r") or (st == "near" and (GOLD .. "Sit by the fire|r") or (GREY .. "No camp buff|r")))
      line(nil, WHITE .. "Camp buffs|r", "Place a campfire, add a camp object, /sit for a minute: the buffs last an hour.", txt, "", "Interface\\Icons\\Spell_Fire_Fire", nil, nil, true)
      for _, c in ipairs(RG.CAMPFIRES or {}) do
        local ok = have >= c.cook
        line(nil, (ok and WHITE or GREY) .. c.name .. "|r" .. GREY .. "   " .. c.slots .. " slots|r", c.how, ok and (GREEN .. "Ready|r") or (GOLD .. "Cooking " .. c.cook .. "|r"), "", "Interface\\Icons\\Spell_Fire_Fire", ok and "green" or nil, nil, true)
      end
    end
    for _, o in ipairs(list) do
      local ok = have >= o.skill
      line(nil, (ok and WHITE or GREY) .. o.name .. "|r" .. GREY .. "   skill " .. o.skill .. "|r", o.buff .. GREY .. "  ·  " .. o.how .. (o.mats and ("  ·  " .. o.mats) or "") .. "|r", ok and (GREEN .. "Unlocked|r") or (GOLD .. "Skill " .. o.skill .. "|r"), "", RG.PROFESSIONS[sel] and RG.PROFESSIONS[sel].icon, ok and "green" or nil, nil, true)
    end
  end

  -- the most profitable things you can make (recipes your profession window showed, at your Auction House prices)
  local function profitRows(sel)
    if not (known[sel] and RG.ProfitCrafts and RG.HasPrices and RG.HasPrices()) then return end
    local list, total = RG.ProfitCrafts(sel, 5)
    if not list or #list == 0 then return end
    local isOpen
    n, isOpen = k.fold(n, "profFold", sel .. "#profit", "Most profitable crafts  ·  " .. #list, true)
    if not isOpen then return end
    for _, c in ipairs(list) do
      local nm, _, quality = RG.ItemInfo(c.item)
      local r = line(c.item, nm or c.name, GREY .. "Materials |r" .. money(c.cost) .. GREY .. "  ·  sells for |r" .. money(c.sell) .. GREY .. " (" .. c.where .. ")|r",
        GREEN .. "+" .. money(c.profit) .. "|r", "", nil, nil, quality, true)
      r.tip = "Profit per craft at your Auction House prices (after the 5% cut), or what a vendor pays if that's more. Out of " .. total .. " " .. sel .. " recipes with a price for every material."
    end
  end
  -- smelt or sell: is the bar worth more than its ore
  local function smeltRows()
    if not (RG.SMELT and RG.HasPrices and RG.HasPrices()) then return end
    local list = {}
    for _, sm in ipairs(RG.SMELT) do
      local ore, bar = RG.Price(sm.ore), RG.Price(sm.bar)
      local barName = RG.ItemInfo(sm.bar)
      if ore and bar and barName and RG.ItemInfo(sm.ore) then list[#list + 1] = { sm = sm, ore = ore, bar = bar, name = barName } end
    end
    if #list == 0 then return end
    local isOpen
    n, isOpen = k.fold(n, "profFold", "Mining#smelt", "Smelt or sell  ·  " .. #list, true)
    if not isOpen then return end
    for _, e in ipairs(list) do
      local better = e.bar > e.ore
      line(e.sm.bar, e.name, GREY .. "Bar " .. money(e.bar) .. "  vs  ore " .. money(e.ore) .. "|r", better and (GREEN .. "Smelt it|r") or (GOLD .. "Sell the ore|r"), "", nil, better and "green" or nil, nil, true)
    end
  end

  -- gear you can make that's an upgrade for you
  local function upgradeRows(sel)
    if not (known[sel] and (sel == "Blacksmithing" or sel == "Leatherworking" or sel == "Tailoring" or sel == "Engineering")) then return end
    local list = {}
    for _, g in ipairs(RG.GUIDE or {}) do
      local needs = (g.prof == sel and g.sk) or (sel == "Blacksmithing" and not g.prof and g.bs)
      if needs and g.id then list[#list + 1] = { g = g, needs = needs } end
    end
    if #list == 0 then return end
    local isOpen
    n, isOpen = k.fold(n, "profFold", sel .. "#gear", "Upgrades you can make  ·  " .. #list, true)
    if not isOpen then return end
    local lvl = UnitLevel("player") or 1
    for _, x in ipairs(list) do
      local g, needs = x.g, x.needs
      local name, link, quality = k.itemName(g.id)
      local can = known[sel].rank >= needs
      local d = link and RG.GuideDelta and RG.GuideDelta(g)
      local own = RG.OwnState and RG.OwnState(g.id)
      local right = own == "equipped" and (GREEN .. "Equipped|r") or (can and (GREEN .. "You can make this|r") or (GREY .. "Needs " .. needs .. "|r"))
      local right2 = (g.lvl > lvl and (GREY .. "Wear at " .. g.lvl .. "|r")) or (d and d > 0.5 and (GREEN .. "Upgrade +" .. string.format("%.0f", d) .. "|r")) or ""
      line(g.id, name .. GREY .. "   " .. g.slot .. "  ·  lvl " .. g.lvl .. "|r", g.src .. ((g.zone and g.zone ~= "") and (GREY .. "  ·  " .. g.zone .. "|r") or ""), right, right2, nil, can and not own and "green" or nil, quality, true)
    end
  end

  -- one profession, open
  local function body(name)
    local P = RG.PROFESSIONS[name]
    local kk = known[name]
    local rank = kk and kk.rank or 0
    local ahOpen = (AuctionHouseFrame and AuctionHouseFrame:IsShown()) or (AuctionFrame and AuctionFrame:IsShown())
    local now = RG.ProfNow(name, kk and rank or 1)
    if not kk then
      -- not learned: where to learn it, and the route
      local pin, where = RG.ProfLearnSpot(name)
      local r = line(nil, GOLD .. "Learn " .. name .. "|r" .. GREY .. "  ·  no level needed|r", where and ("Closest trainer: " .. where) or "", pin and (GOLD .. "Arrow|r") or "", "", P.icon, "gold", nil, true)
      if pin then r.onClick = function() RG.ArrowTo(pin) end; r.tip = "Click: point the arrow at " .. pin[4] .. "." end
    elseif now and now.done then
      line(nil, GREEN .. name .. " is maxed|r", "", "", "", P.icon, "green", nil, true)
    else
      -- Now: what to do, in order (numbered as the tracker numbers it); the craft or the gathering is the big card, with
      -- its materials or its places under it
      local st = now and now.st
      local function stepCard(num)
        if not st then return end
        local pre = num and (GREY .. num .. ".  |r") or ""
        if now.craft then
          local rec = RG.Recipe(now.craft)
          local made = rec and (rec.i or ((RG.RECIPES or {})[now.craft] or {}).i)
          local col = RG.ColourText and RG.ColourText(now.colour)
          local subBits = {}
          if col then subBits[#subBits + 1] = col end
          if now.canNow then subBits[#subBits + 1] = (now.canNow > 0 and WHITE or GREY) .. "you can make " .. now.canNow .. " now|r" end
          local left = now.leftWithMisses or now.left or 0
          local r = line(made and made > 0 and made or nil, pre .. "|cff7dc98aMake|r  " .. WHITE .. now.craft .. "|r", table.concat(subBits, GREY .. "  ·  |r"), GOLD .. (st.route and "~" or "") .. left .. "|r", GREY .. "crafts to skill " .. st.to .. "|r", made and made > 0 and nil or P.icon, "gold")
          if st.mats then r.tip = now.craft .. "\n" .. st.mats .. (st.route and ("\n\nThe count already includes the crafts that won't give a point (the game's own chance for its colour" ..
            ((RG.WorkingOvertime and RG.WorkingOvertime() > 0) and (", and your Working Overtime " .. RG.WorkingOvertime() .. "/5: yellow and green crafts give a point " .. (4 * RG.WorkingOvertime()) .. "% more often") or "") .. ").") or "") end
          if now.mats and #now.mats > 0 then matsTable(now.mats, ahOpen, RG.ProfShopping and RG.ProfShopping(name, "step")) end
        else
          local what = st.gather and ((name == "Mining" and "Mine " or "Pick ") .. st.gather .. (st.also and (" and " .. st.also) or "")) or (st.skin and ("Skin " .. st.skin)) or (st.fish and ("Fish in " .. st.fish)) or name
          local sub = (st.gather and ((name == "Mining" and RG.ORE_ZONES or RG.HERB_ZONES or {})[st.gather])) or st.where or ""
          if st.skin and RG.SkinMaxLevel then sub = sub .. GREY .. "  ·  you can skin up to level " .. RG.SkinMaxLevel(rank) .. "|r" end
          line(nil, pre .. WHITE .. what .. "|r", sub or "", GOLD .. (st.to - rank) .. " points|r", GREY .. "to skill " .. st.to .. "|r", P.icon, "gold")
          -- where, one line each ("Clattering Scorpid (Durotar, level 6)"); the trainer is its own step in the list
          for _, pl in ipairs(RG.ProfPlaces and RG.ProfPlaces(name, now) or {}) do
            local title = tostring(pl.title or "")
            if not (title:find("^Train ") or title:find("^Learn ")) then
              local nm = title:gsub("^%a+ ", "", 1):gsub("^in ", "", 1)
              local plain = tostring(pl.sub or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
              local text
              if nm ~= "" and plain:find(nm, 1, true) == 1 then text = WHITE .. nm .. "|r" .. GREY .. plain:sub(#nm + 1) .. "|r"
              else text = WHITE .. title .. "|r" .. (plain ~= "" and (GREY .. "  ·  " .. plain .. "|r") or "") end
              local r = line(nil, text, "", pl.wp and (GOLD .. "Arrow|r") or "", "", "Interface\\Icons\\INV_Misc_Map_01", nil, nil, true)
              if pl.wp then r.onClick = function() RG.ArrowTo(pl.wp) end; r.tip = "Click: point the arrow at " .. pl.wp[4] .. "." end
            end
          end
          -- (Fishing: how to fish this stretch)
          if st.fish and st.text then note(GREY .. st.text .. "|r") end
        end
      end
      local mine = RG.ProfErrands and RG.ProfErrands(name) or {}
      if st then head("Now  ·  skill " .. st.from .. "-" .. st.to) elseif #mine > 0 then head("Now") end
      local drew = false
      for _, e in ipairs(mine) do
        if e.step and not drew then drew = true; stepCard(e.n) else errandRow(e) end
      end
      if not drew then stepCard(nil) end
      -- why this recipe (after the list, so the list reads in one piece)
      if st and now.craft and st.route and RG.ProfStepAlternatives then
        local alts = RG.ProfStepAlternatives(name, st)
        if #alts > 1 then
          head("Why this recipe")
          for i = 1, min(4, #alts) do
            local a = alts[i]
            local noteBits = {}
            if a.learn and a.learn.how ~= "known" and a.learn.how ~= "auto" and (a.learn.cost or 0) > 0 then noteBits[#noteBits + 1] = "learn " .. money(a.learn.cost) end
            noteBits[#noteBits + 1] = "~" .. a.crafts .. " crafts"
            if a.greyAt then noteBits[#noteBits + 1] = "grey at " .. a.greyAt end
            local rr = line(nil, (a.picked and WHITE or GREY) .. a.name .. "|r" .. (a.picked and (GREEN .. "   cheapest|r") or ""), GREY .. table.concat(noteBits, "  ·  ") .. "|r",
              (a.picked and "|cfff5d173" or GREY) .. money(a.cost) .. "|r", "", P.icon, nil, nil, true)
            rr.tip = "What it would cost to go from " .. st.from .. " to " .. (a.greyAt or st.to) .. " with " .. a.name .. " alone: learning it, the materials, less what it sells back for."
          end
        end
      end
      -- a recipe that's gone grey for you
      if now and now.skippedGrey then note(GREY .. tostring(now.skippedGrey.craft) .. " has gone grey for you: on to this step.|r") end
    end
    -- the route and the shopping list, folded
    local plan = RG.ProfPlan(P)
    local steps, total = 0, 0
    for _, st in ipairs(plan) do if not st.train and st.to > rank then steps = steps + 1; total = total + (st.cost or 0) + (st.learnCost or 0) - (st.back or 0) end end
    local isOpen
    if steps > 0 or not kk then
      n, isOpen = k.fold(n, "profFold", name .. "#route", "Route to 300  ·  " .. steps .. (steps == 1 and " step" or " steps"), true)
      if isOpen then routeTable(name, P, kk and rank or 0, now and now.st) end
    end
    if kk and RG.ProfShopping and RG.CRAFTING_PROFS and RG.CRAFTING_PROFS[name] then
      local shop = RG.ProfShopping(name, "all")
      if shop and (#shop.list > 0 or #(shop.learn or {}) > 0) then
        local toBuy = 0
        for _, e in ipairs(shop.list) do if e.short > 0 and not e.gather then toBuy = toBuy + 1 end end
        n, isOpen = k.fold(n, "profFold", name .. "#shop", "Shopping list to 300  ·  " .. toBuy .. " to buy", true)
        if isOpen then shopTable(shop, ahOpen) end
      end
    end
    -- Fishing and Cooking: the fishing guide, and the fish that level Cooking (UI.lua draws them)
    if (name == "Fishing" or name == "Cooking") and k.fishBody then n = k.fishBody(n, name) end
    profitRows(name)
    if name == "Mining" and kk then smeltRows() end
    upgradeRows(name)
    campRows(name)
  end

  -- your professions being levelled
  if #levelling > 0 then
    head("Levelling  ·  " .. #levelling)
    for _, name in ipairs(levelling) do
      local kk = known[name]
      local isOpen = open == name
      if kk then
        header(name, isOpen and rankLine(name, kk) or summary(name, kk, errands), WHITE .. kk.rank .. "|r" .. GREY .. " / " .. max(kk.max or 0, kk.rank) .. "|r", isOpen)
      else
        header(name, AMBER .. "Learn it at a trainer|r", GREY .. "not learned|r", isOpen)
      end
      if isOpen then body(name) end
    end
  end
  -- finished (300), folded
  if #finished > 0 then
    local isOpen
    n, isOpen = k.fold(n, "profFold", "#finished", "Finished  ·  " .. #finished, true)
    if isOpen then
      -- (one opens like the others: Fishing's guide, Cooking's fish and the camp objects are still worth a look at 300)
      for _, name in ipairs(finished) do
        local P = RG.PROFESSIONS[name]
        local isOpen2 = open == name
        local r = line(nil, (isOpen2 and "|cfff5d173" or WHITE) .. name .. "|r", "", GREEN .. "300 / 300|r", "", P.icon, isOpen2 and "gold" or nil, nil, true)
        r.onClick = function() toggle(name) end
        r.tip = isOpen2 and "Click to fold it." or "Click to open it."
        if isOpen2 then body(name) end
      end
    end
  end
  -- not learned, folded at the very bottom
  if #notLearned > 0 then
    local isOpen
    n, isOpen = k.fold(n, "profFold", "#notLearned", "Not learned  ·  " .. #notLearned, true)
    if isOpen then
      for _, name in ipairs(notLearned) do
        local P = RG.PROFESSIONS[name]
        local cost = RG.ProfCostTo300 and RG.ProfCostTo300(name)
        local kind = P.kind == "secondary" and "side profession" or (P.kind == "gather" and "gathering" or "crafting")
        local isOpen2 = open == name
        local r = line(nil, (isOpen2 and "|cfff5d173" or WHITE) .. name .. "|r", GREY .. kind .. "|r", cost and (GREY .. "to 300 about |r" .. money(cost)) or (P.kind == "gather" and (GREEN .. "free|r") or ""), "", P.icon, isOpen2 and "gold" or nil, nil, true)
        r.onClick = function() toggle(name) end
        r.tip = "Click to see how to learn it and its route."
        if isOpen2 then body(name) end
      end
    end
  end
  return n
end

-- ---------------------------------------------------------------------------
-- The panel on the right, and its buttons
-- ---------------------------------------------------------------------------
local function shown()
  local known = RG.Professions()
  local levelling = lists(known)
  local name = openOne(levelling)
  if name and RG.PROFESSIONS[name] then return name, known end
  for _, n2 in ipairs(ORDER) do if known[n2] and RG.PROFESSIONS[n2] then return n2, known end end
  return nil, known
end
function PP.panel()
  local sel, known = shown()
  local spec = {}
  -- how old the prices are (the cheapest picks use them)
  local priceLines = {}
  local anyCraft = false
  for name in pairs(known) do if RG.CRAFTING_PROFS and RG.CRAFTING_PROFS[name] and (known[name].rank or 0) < 300 then anyCraft = true end end
  if anyCraft then
    local stale = RG.PricesStale and RG.PricesStale()
    local wp = RG.NearestAH and RG.NearestAH()
    priceLines[1] = { text = (stale and AMBER or GREEN) .. (RG.PricesAgeText and RG.PricesAgeText() or "") .. "|r", dot = stale and "bell" or "ring",
      fn = wp and function() RG.ArrowTo(wp) end or nil,
      tip = (stale and "The cheapest picks use these prices: a visit to the Auction House checks them again (Waypath+ scans when you open it).\n" or "") .. (wp and ("Click: point the arrow at " .. wp[4] .. ".") or "") }
  end
  if not sel then
    spec.icon, spec.title, spec.sub = "Interface\\Icons\\INV_Misc_Note_01", "No profession yet", "Learn one at a trainer and it shows up here."
    if #priceLines > 0 then spec.label, spec.lines = "Prices", priceLines end
    return spec
  end
  local P, k = RG.PROFESSIONS[sel], known[sel]
  local rank = k and k.rank or 0
  local cap = k and math.max(k.max or 0, rank, 1) or 300
  local RANK = (cap <= 75 and "Apprentice") or (cap <= 150 and "Journeyman") or (cap <= 225 and "Expert") or "Artisan"
  spec.icon, spec.title = P.icon or 134400, sel
  spec.sub = k and (RANK .. "  ·  " .. rank .. " / " .. cap) or "Not learned"
  if k then spec.bar = { rank, 300, rank .. " / 300" } end
  -- what's left to spend
  local r = RG.ProfRoute and RG.ProfRoute(sel, k and rank or 1)
  local shop = k and RG.ProfShopping and RG.CRAFTING_PROFS and RG.CRAFTING_PROFS[sel] and RG.ProfShopping(sel, "step")
  local stats = {}
  if shop then stats[#stats + 1] = { "This step", money(max(0, (shop.total or 0) - (shop.sellBack or 0))) } end
  if r then stats[#stats + 1] = { "To 300", money(max(0, r.total - r.back)) } end
  if k then stats[#stats + 1] = { "Gold", money(GetMoney and GetMoney() or 0) } end
  if #stats > 0 then spec.stats = stats end
  local lines = {}
  for _, l in ipairs(priceLines) do lines[#lines + 1] = l end
  -- the next rank, and where
  local T = (RG.PLAYER_FACTION == "Alliance" and P.trainA) or P.train or {}
  local RANKS = { { 75, "journeyman", "Journeyman", 50, 10 }, { 150, "expert", "Expert", 125, 20 }, { 225, "artisan", "Artisan", 200, 35 } }
  for _, rk in ipairs(RANKS) do
    if k and cap <= rk[1] and T[rk[2]] then
      local pin = RG.TrainerPin and RG.TrainerPin(T[rk[2]])
      local at = RG.ProfRankAt and RG.ProfRankAt(P, rk[2], rk[4]) or rk[4]
      lines[#lines + 1] = { text = GOLD .. "Next rank:|r " .. rk[3] .. GREY .. "  ·  skill " .. at .. ", level " .. rk[5] .. "|r", dot = "ring",
        fn = pin and function() RG.ArrowTo(pin) end or nil, tip = tostring(T[rk[2]]) .. (pin and "\nClick: point the arrow there." or "") }
      break
    end
  end
  if #lines > 0 then spec.label, spec.lines = "Now", lines end
  -- your professions, to switch to another
  local mine = {}
  for _, name in ipairs(ORDER) do
    local kk = known[name]
    if kk and RG.PROFESSIONS[name] then
      mine[#mine + 1] = { text = (name == sel and "|cfff5d173" or "|cffe8dcc2") .. name .. "|r", right = (kk.rank or 0) .. " / " .. math.max(kk.max or 0, kk.rank or 0),
        dot = name == sel and "disc" or "ring", dotDim = name ~= sel, fn = function() S().profSel, S().profOpenNone = name, nil; RG.RefreshUINow() end, tip = "Open " .. name .. "." }
    end
  end
  if #mine > 1 then spec.label2, spec.lines2 = "Your professions", mine end
  return spec
end
function PP.actions()
  local sel, known = shown()
  if not sel then return nil end
  local list = {}
  local ahOpen = (AuctionHouseFrame and AuctionHouseFrame:IsShown()) or (AuctionFrame and AuctionFrame:IsShown())
  -- the first errand of this profession: the main button
  for _, e in ipairs(RG.ProfErrands and RG.ProfErrands(sel) or {}) do
    if e.wp or (e.kind == "ah" and ahOpen) then
      local label = (e.kind == "ah" and ahOpen) and "Search the AH" or (e.kind == "ah" and "Arrow to the AH" or (e.verb .. ": arrow"))
      list[#list + 1] = { label, function() RG.ErrandGo(e) end, (RG.ErrandText(e)):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") }
      break
    end
  end
  if #list == 0 and known[sel] and RG.NearestAH and RG.PricesStale and RG.PricesStale() then
    local wp = RG.NearestAH()
    if wp then list[#list + 1] = { "Arrow to the AH", function() RG.ArrowTo(wp) end, "Check prices at " .. wp[4] .. "." } end
  end
  list[#list + 1] = { "Follow on the tracker", function() if RG.SetTrackerView then RG.SetTrackerView("prof"); RG.RefreshUI() end end, "The tracker's Professions view lists the same errands, in order." }
  return list
end
