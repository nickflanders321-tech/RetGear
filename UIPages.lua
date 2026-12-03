local _, RG = ...
-- What the main window's pages show above their lists, and the panels that go with them: dungeon and zone picture
-- cards, maps with pins, filter chips, the slot grid, spec and profession cards, and the cards home.
-- UI.lua's renderers call these with the number of rows used so far; each returns the new number.

local P = {}
RG.Pages = P

local GOLD, GREEN, GREY = "|cffd8b56a", "|cff40c040", "|cffa0a0a0"
local floor, max, min = math.floor, math.max, math.min
local GREENC, BLUEC, GOLDC = { 0.56, 0.9, 0.6 }, { 0.62, 0.82, 1 }, { 0.96, 0.84, 0.5 }

local function K() return RG.UIKit end
local function S() return RG.UIState end
local function row(n) return K().getRow(n + 1), n + 1 end
local function header(n, text) local r; r, n = row(n); K().setHeader(r, text); return n end
local function chips(n, list) local r; r, n = row(n); RG.UIChips(r, list); return n end
local function cards(n, list, cols, h, shape) local r; r, n = row(n); RG.UICards(r, list, cols, h, shape); return n end
local function refresh() RG.RefreshUINow() end
local function toTop() local k = K(); if k.scrollTop then k.scrollTop() end end
local function level() return (UnitLevel and UnitLevel("player")) or 1 end

-- a map row, when this client has the map's picture
local function map(n, mapID, pins, height, title)
  if not (mapID and RG.MapHasArt(mapID)) then return n end
  local r = K().getRow(n + 1)
  if RG.UIMap(r, mapID, pins, K().sz(height), title) then return n + 1 end
  return n
end
local function mapName(m)
  if not (m and C_Map and C_Map.GetMapInfo) then return nil end
  local ok, info = pcall(C_Map.GetMapInfo, m)
  return ok and info and info.name or nil
end
local function playerMap() return C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") or nil end

-- ---------------------------------------------------------------------------
-- Journey > Dungeon quests: every dungeon as a picture card. Edit cards is where you hide the ones you don't want
-- here (a click) and put them in your own order (drag one onto another)
-- ---------------------------------------------------------------------------
-- a dungeon card's shape: between the two kinds of loading screen, so each shows nearly whole
local DUNGEON_SHAPE = 2.5
function P.dungeons(n, cur)
  if not RG.PrepDungeons then return n end
  local s = S()
  local editing = s.edit == "dungeon"
  local all = {}
  for _, d in ipairs(RG.PrepDungeons(true)) do all[#all + 1] = d end
  local list, summary = {}, {}
  local function planOf(name)
    if not summary[name] then local pl = RG.PrepPlan(name); summary[name] = { total = pl.total, can = pl.can, obtained = pl.obtained, ready = pl.ready } end
    return summary[name]
  end
  for _, d in ipairs(all) do
    local keep = editing or d.name == cur or not s.dqHideDone or planOf(d.name).total > 0
    if keep then list[#list + 1] = { key = d.name, d = d } end
  end
  local shown = RG.ArrangeCards("dungeon", list, editing)
  local bar
  if editing then
    bar = {
      { "Reset", fn = function() RG.ResetCards("dungeon"); refresh() end, tip = "Every card back, in the usual order." },
      { "Done", on = true, fn = function() s.edit = nil; refresh() end },
    }
  else
    bar = {
      { "Hide finished", on = s.dqHideDone, fn = function() s.dqHideDone = not s.dqHideDone; refresh() end, tip = "Leave out dungeons with nothing left to collect." },
      { "Edit cards", fn = function() s.edit = "dungeon"; refresh() end, tip = "Hide the dungeons you don't want here (click a card) and put the rest in your own order (drag a card onto another)." },
    }
  end
  n = chips(n, bar)
  local out = {}
  for _, e in ipairs(shown) do
    local d, name = e.d, e.key
    local sum = planOf(name)
    local style = RG.ARCADE_DUNGEON_STYLE and RG.ARCADE_DUNGEON_STYLE[name]
    local tint = style and { style[2][1] * 0.18 + 0.04, style[2][2] * 0.18 + 0.04, style[2][3] * 0.18 + 0.04 }
    -- what's waiting there: quests still to collect, and the best thing for you
    local best = RG.DungeonPage and RG.DungeonPage.bestForYou(name) or {}
    local ready = sum.ready and sum.can > 0
    local quests = (sum.total == 0 and "No quests left to collect") or (sum.can == 0 and "Nothing to pick up first")
      or (sum.ready and("Ready: " .. sum.obtained .. (sum.obtained == 1 and " quest" or " quests") .. " in your log"))
      or (sum.can - sum.obtained == 1 and "1 quest to collect") or ((sum.can - sum.obtained) .. " quests to collect")
    local card = { key = name, editKind = "dungeon", title = name, right = "Lv " .. d.from .. "-" .. d.to,
      art = { RG.PlaceArt(name) }, tint = tint, picked = name == cur,
      sub2 = quests, sub2Color = ready and GREENC or GOLDC,
      sub = best[1] and string.format("Best for you: %s  +%.0f", best[1].name, best[1].plus) or "Nothing here beats what you wear",
      subColor = best[1] and GREENC or nil,
      tag = nil, tagColor = GREENC }
    local slots = #best > 0 and RG.DungeonPage.slotsToImprove(name, best) or 0
    if slots > 0 then card.tag = slots .. (slots == 1 and " slot to improve" or " slots to improve") end
    if editing then
      card.edit = "hide"
      card.fn = function() RG.ToggleHiddenCard("dungeon", name); refresh() end
      card.dropFn = function(onto) RG.MoveCardTo("dungeon", shown, name, onto); refresh() end
      card.tip = "Click: " .. (RG.IsHiddenCard("dungeon", name) and "show " or "hide ") .. name .. ".\nDrag it onto another card to move it there."
    else
      card.fn = function() RG.ShowDungeon(name) end
      card.tip = "Open " .. name .. "." .. (name == cur and "\nThe tracker is preparing for this one." or "")
    end
    out[#out + 1] = card
  end
  if #out > 0 then n = cards(n, out, 2, nil, DUNGEON_SHAPE)
  else n = header(n, s.dqHideDone and "Every dungeon here is finished or hidden" or "Every dungeon is hidden: Edit cards brings them back") end
  if RG.PrepForget then RG.PrepForget() end
  return n
end

-- ---------------------------------------------------------------------------
-- Journey > Route > Zone Quests: every zone of the route as a picture card, by level band; a click shows its steps
-- ---------------------------------------------------------------------------
--- entries: the route's entries as UI.lua worked them out ({ r, steps, doneN, done, pending }); pick(zone): a card's click
function P.zones(n, entries, pick)
  local lvl = level()
  local here = RG.ZoneName and RG.ZoneName()
  local byZone, list = {}, {}
  for _, e in ipairs(entries or {}) do
    local r = e.r
    if r.kind == "zone" then
      local z = byZone[r.zone]
      if not z then z = { zone = r.zone, from = r.from, to = r.to, done = 0, total = 0, left = 0 }; byZone[r.zone] = z; list[#list + 1] = z end
      z.from, z.to = min(z.from, r.from), max(z.to, r.to)
      z.total = z.total + (e.steps and #e.steps or 0)
      z.done = z.done + (e.steps and e.doneN or 0)
      if not e.done then z.left = z.left + 1 end
      if e.pending then z.pending = true end
    end
  end
  table.sort(list, function(a, b) if a.from ~= b.from then return a.from < b.from end return a.zone < b.zone end)
  if #list == 0 then return header(n, "No zones on your route") end
  -- by level band; a band folds at a click on its label, and one with nothing left to do in it starts folded
  local bands = {}
  for _, z in ipairs(list) do
    local b = z.from >= 60 and 60 or floor(z.from / 10) * 10
    local band = bands[#bands]
    if not band or band.at ~= b then band = { at = b, zones = {}, left = 0 }; bands[#bands + 1] = band end
    band.zones[#band.zones + 1] = z
    local isHere = RG.ZoneIs and RG.ZoneIs(here, z.zone) or here == z.zone
    z.here = isHere
    if z.left > 0 or isHere then band.left = band.left + 1 end
  end
  for _, band in ipairs(bands) do
    local open
    n, open = K().fold(n, "zoneFold", tostring(band.at), (band.at >= 60 and "Level 60" or ("Levels " .. band.at .. "-" .. (band.at + 10))) .. "  \194\183  " .. #band.zones, band.left == 0)
    if open then
      local out = {}
      for _, z in ipairs(band.zones) do
        local finished = z.left == 0
        local sub = z.here and "You are here" or (finished and "Done") or (z.total > 0 and (z.done .. " of " .. z.total .. " steps done"))
          or (z.pending and "Steps coming") or (z.from <= lvl and "For your level" or ("From level " .. z.from))
        local zone = z.zone
        out[#out + 1] = { key = zone, title = zone, right = z.from .. "-" .. z.to, art = { RG.PlaceArt(zone) }, sub = sub,
          subColor = (z.here and GREENC) or (finished and { 0.62, 0.6, 0.55 }) or nil, picked = z.here, dim = finished and not z.here,
          fn = function() pick(zone) end,
          tip = zone .. "  \194\183  levels " .. z.from .. "-" .. z.to .. "\nClick: its steps." }
      end
      n = cards(n, out, 3, nil, 120 / 84)
    end
  end
  return n
end

-- ---------------------------------------------------------------------------
-- Journey > Route > My Quest Log: the stop you pick in the panel
-- ---------------------------------------------------------------------------
function P.planPicked()
  local plan = RG.GuidePlan and RG.GuidePlan()
  local stops = (plan and plan.stops) or {}
  local obj = RG.Objective and RG.Objective()
  local i = S().planSel
  if not (i and stops[i]) then
    i = nil
    for k, st in ipairs(stops) do if obj and obj.stop == st then i = k end end
    i = i or (stops[1] and 1)
  end
  return i and stops[i], i, stops
end

-- ---------------------------------------------------------------------------
-- Journey > Flight paths: the one the panel shows (the list itself is UI.lua's)
-- ---------------------------------------------------------------------------
-- the one you clicked; until then the nearest you haven't learned (this zone's first), or the nearest of all
function P.flightPicked(list)
  local s = S()
  list = list or (RG.FlightList and RG.FlightList()) or {}
  for _, e in ipairs(list) do if e.node == s.flightSel then return e end end
  local here = RG.ZoneName and RG.ZoneName()
  local first
  for _, e in ipairs(list) do
    if e.known ~= true then
      if e.zone == here then return e end
      first = first or e
    end
  end
  return first or list[1]
end

-- ---------------------------------------------------------------------------
-- Gear: filters
-- ---------------------------------------------------------------------------
local SOURCES = { "Quest", "Dungeon", "Rare mob", "Vendor", "Crafted", "Drop" }
function P.guideChips(r)
  local s = S()
  local list = { { "All sources", on = not s.src and not s.preRaid, fn = function() s.src, s.preRaid = nil, nil; toTop(); refresh() end } }
  for _, src in ipairs(SOURCES) do
    list[#list + 1] = { src, on = s.src == src and not s.preRaid, fn = function() s.src = (s.src ~= src or s.preRaid) and src or nil; s.preRaid = nil; toTop(); refresh() end }
  end
  list[#list + 1] = { "Slot by slot", on = s.bySlot and not s.preRaid, fn = function() s.bySlot = not s.bySlot or s.preRaid or nil; s.preRaid = nil; toTop(); refresh() end }
  -- (the last stretch and 60: dungeons and quests only, the best for each slot; Endgame.lua)
  if level() >= 55 or s.preRaid then
    list[#list + 1] = { "Pre-raid gear", on = s.preRaid, fn = function() s.preRaid = not s.preRaid or nil; if s.preRaid then s.src, s.bySlot = nil, nil end toTop(); refresh() end,
      tip = "The best piece each slot can get from dungeons and quests, and where to get it." }
  end
  RG.UIChips(r, list)
end

-- Gear > What I wear: every slot at a glance, with the upgrade waiting for it
local SLOTS = { { 1, "Head" }, { 2, "Neck" }, { 3, "Shoulder" }, { 15, "Back" }, { 5, "Chest" }, { 9, "Wrist" }, { 10, "Hands" }, { 6, "Waist" },
  { 7, "Legs" }, { 8, "Feet" }, { 11, "Ring 1" }, { 12, "Ring 2" }, { 13, "Trinket 1" }, { 14, "Trinket 2" }, { 16, "Main hand" }, { 17, "Off hand" }, { 18, "Ranged" } }
function P.wear(n, ups)
  local best = {}
  for _, u in ipairs(ups or {}) do
    if u.now and u.slot and (not best[u.slot] or u.d > best[u.slot].d) then best[u.slot] = u end
  end
  local out = {}
  for _, e in ipairs(SLOTS) do
    local slot, label = e[1], e[2]
    local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
    local name = link and ((GetItemInfo and GetItemInfo(link)) or link:match("%[(.-)%]")) or nil
    local u = best[slot]
    out[#out + 1] = { key = slot, title = label, sub = name or "empty", tag = u and string.format("+%.0f", u.d) or nil, tagColor = GREENC,
      tint = u and { 0.09, 0.13, 0.07 } or nil,
      tip = label .. ": " .. (name or "empty") .. (u and "\nClick: where to get the upgrade." or "\nNothing better right now."),
      fn = u and function() if RG.ShowItemSource then RG.ShowItemSource(u.g) end end or nil }
  end
  return cards(n, out, 4, K().sz(48))
end

-- ---------------------------------------------------------------------------
-- Gear > 2nd spec: specs as choice cards
-- ---------------------------------------------------------------------------
local ROLE_TINT = { tank = { 0.09, 0.12, 0.19 }, heal = { 0.08, 0.16, 0.1 }, healer = { 0.08, 0.16, 0.1 }, melee = { 0.19, 0.1, 0.07 },
  ranged = { 0.15, 0.13, 0.06 }, caster = { 0.12, 0.09, 0.19 } }
--- which = "main" (the spec you level as) or "second" (the one you collect for)
function P.specCards(n, list, which)
  local cur = RG.SecondSpec and RG.SecondSpec()
  local sure = RG.MainSpecChosen and RG.MainSpecChosen()
  local out = {}
  for _, sp in ipairs(list) do
    local isMain = RG.IsMainSpec and RG.IsMainSpec(sp)
    local picked, tag, color, fn
    if which == "main" then
      picked = isMain
      tag = isMain and (sure and "your main spec" or "assumed: click to confirm") or "level as this"
      color = (isMain and sure) and GREENC or GOLDC
      fn = function() RG.SetMainSpec(sp.key) end
    else
      picked = cur and cur.key == sp.key
      tag = isMain and (picked and "you level as this" or "your main spec") or (picked and "your 2nd spec" or "choose")
      color = (picked and not isMain) and GREENC or GOLDC
      fn = function() if isMain then RG.Print(sp.name .. " is your main spec. Pick a different spec for your second set.") else RG.SetSecondSpec(sp.key) end end
    end
    out[#out + 1] = { key = sp.key, title = sp.name, right = sp.role, sub = tag, tag = nil, picked = picked, tagColor = color,
      tint = ROLE_TINT[tostring(sp.kind or ""):lower()], tip = sp.name .. "  ·  " .. sp.role .. "\n" .. tostring(sp.stats or ""), fn = fn }
  end
  return cards(n, out, 3, K().sz(60))
end

-- ---------------------------------------------------------------------------
-- Professions: one card each
-- ---------------------------------------------------------------------------
local SIDE = { "Cooking", "Fishing", "First Aid" }
function P.professions(n, known, order)
  local list, have = {}, {}
  for _, name in ipairs(order) do
    local k = known[name]
    if k and RG.PROFESSIONS[name] then list[#list + 1] = name; have[name] = true end
  end
  for _, name in ipairs(SIDE) do if not have[name] and RG.PROFESSIONS[name] then list[#list + 1] = name end end
  local s = S()
  local out = {}
  for _, name in ipairs(list) do
    local k = known[name]
    out[#out + 1] = { key = name, title = name, right = k and (k.rank .. " / " .. (k.max or k.rank)) or "",
      sub = k and ((k.rank or 0) >= 300 and "maxed" or (RG.PROFESSIONS[name].kind == "secondary" and "side profession" or "main profession")) or "not learned",
      picked = s.profSel == name, tint = k and { 0.17, 0.12, 0.06 } or { 0.12, 0.1, 0.075 },
      tip = "Show " .. name .. ".",
      fn = function()
        s.profSel = name
        RG.db.profOpen = RG.db.profOpen or {}
        for _, other in ipairs(list) do RG.db.profOpen[other] = other == name end
        toTop(); refresh()
      end }
  end
  if #out > 0 then n = cards(n, out, 3, K().sz(54)) end
  return n
end

-- Professions > Fishing: the nearest pool on its zone's map
function P.fishMap(n)
  local pool = RG.NearestPool and RG.NearestPool()
  local wp = pool and pool.wp
  if not wp then return n end
  return map(n, wp[1], { { x = wp[2], y = wp[3], label = 1, on = true, tip = tostring(pool.name) .. "\nClick for the arrow.", fn = function() RG.Follow(wp) end } },
    140, (mapName(wp[1]) or "") .. "  ·  " .. tostring(pool.name))
end

-- ---------------------------------------------------------------------------
-- Professions > Sell & prices: what's in your bags, the gear you can buy and the materials, each as a table
-- ---------------------------------------------------------------------------
local function money(v) return (v and RG.Money) and RG.Money(v) or (GREY .. "-|r") end
local function held(id) return (GetItemCount and GetItemCount(id)) or 0 end
local function tableRow(n, cols, line, opt) local r; r, n = row(n); RG.UITable(r, cols, line, opt); return n end
local function note(n, text)
  local r; r, n = row(n); K().setStep(r, "", GREY .. text .. "|r", false, nil)
  r.iconBorder:Hide(); r.icon:Hide(); r.tip = nil
  return n
end
local function itemLine(id, link)
  local name, l = K().itemName(id)
  return name, link or l
end
local function itemIconOf(id) return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id)) or 134400 end

function P.ah(n, gear, mats)
  local s = S()
  local items, unpriced, total = {}, {}, 0
  if RG.ProfitList and RG.Opt("profitWatch") then items, unpriced, total = RG.ProfitList() end
  local view = s.ahView or ((#items + #unpriced > 0 and "sell") or (#gear > 0 and "gear") or (#mats > 0 and "mats") or "sell")
  local list = {}
  for _, e in ipairs({ { "sell", "In your bags", #items + #unpriced }, { "gear", "Gear to buy", #gear }, { "mats", "Materials", #mats } }) do
    list[#list + 1] = { e[2] .. "  ·  " .. e[3], on = view == e[1], fn = function() s.ahView = e[1]; s.ahSel, s.goldFocus = nil, nil; toTop(); refresh() end }
  end
  n = chips(n, list)
  s.ahShown = nil
  local function pick(id, extra)
    if not s.ahShown then s.ahShown = extra end
    if s.ahSel == id then s.ahShown = extra end
  end
  local function opt(id, link)
    return { itemID = id, link = link, icon = itemIconOf(id), picked = s.ahSel == id and s.goldFocus ~= "tip", fn = function() s.ahSel, s.goldFocus = id, nil; refresh() end }
  end
  if view == "sell" then
    local cols = { { w = 34 }, { w = 14, right = true }, { w = 18, right = true }, { w = 34, right = true } }
    if not (RG.ProfitList and RG.Opt("profitWatch")) then return note(n, "Watching your bags is switched off (Settings, Bags & Auction House).") end
    if #items + #unpriced == 0 then return note(n, "Nothing in your bags is worth more on the Auction House than at a vendor.") end
    if total > 0 then n = header(n, "Sell on the AH, not the vendor  (+" .. RG.Money(total) .. ")") end
    n = tableRow(n, cols, { "Item", "In bags", "After cut", "Keep or sell" }, { head = true })
    for _, e in ipairs(items) do
      local name, link = itemLine(e.id, e.link)
      pick(e.id, { id = e.id, link = link, count = e.count, net = e.p.net, vendor = e.p.vendor, gain = e.total })
      n = tableRow(n, cols, { name, tostring(e.count), money(e.p.net), GREEN .. "Auction +" .. RG.Money(e.total) .. "|r" }, opt(e.id, link))
    end
    for _, e in ipairs(unpriced) do
      local name, link = itemLine(e.id, e.link)
      pick(e.id, { id = e.id, link = link, count = e.count, vendor = e.p and e.p.vendor })
      n = tableRow(n, cols, { name, tostring(e.count), GREY .. "-|r", GOLD .. "Check price|r" }, opt(e.id, link))
    end
    return n
  end
  local isGear = view == "gear"
  local all = isGear and gear or mats
  if #all == 0 then return note(n, isGear and "Nothing tracked yet: /wp track [item link]" or "Materials show up with Mining or Blacksmithing.") end
  -- items with a price first; the ones never seen on the AH fold into one line (click to list them)
  local key = isGear and "ahAllGear" or "ahAllMats"
  local priced, unseen = {}, {}
  for _, id in ipairs(all) do if RG.Price(id) then priced[#priced + 1] = id else unseen[#unseen + 1] = id end end
  local shown = s[key] and all or priced
  local cols = isGear and { { w = 46 }, { w = 7, right = true }, { w = 15, right = true }, { w = 32 } } or { { w = 50 }, { w = 12, right = true }, { w = 20, right = true }, { w = 18, right = true } }
  if #shown > 0 then n = tableRow(n, cols, isGear and { "Item", "Lvl", "Price", "Or get it from" } or { "Item", "In bags", "Price", "Alert at" }, { head = true }) end
  for _, id in ipairs(shown) do
    local name, link = itemLine(id)
    local g = RG.GuideByID[id]
    local alert = RG.db.alerts and RG.db.alerts[id]
    pick(id, { id = id, link = link, count = held(id), price = RG.Price(id), guide = g, alert = alert })
    local line = isGear and { name, g and tostring(g.lvl) or "", money(RG.Price(id)), g and g.src or (GREY .. "Tracked by you|r") }
      or { name, tostring(held(id)), money(RG.Price(id)), alert and (GOLD .. RG.Money(alert) .. "|r") or "" }
    n = tableRow(n, cols, line, opt(id, link))
  end
  if #unseen > 0 then
    local r; r, n = row(n)
    K().setStep(r, "", GREY .. (s[key] and "Hide the ones without a price" or ("+ " .. #unseen .. " not seen on the AH yet  ·  click to list them")) .. "|r", false, function() s[key] = not s[key]; refresh() end)
    r.iconBorder:Hide(); r.icon:Hide(); r.tip = nil
  end
  return n
end

function P.ahShow()
  local s = S()
  local e = s.ahShown
  local scanned = RG.HasPrices and RG.HasPrices()
  local steps = { { text = "1.  Open the Auction House." }, { text = "2.  Press Scan prices, beside this page's tabs." }, { text = "3.  Prices fill in here and on item tooltips." } }
  if not e or (not scanned and not s.ahSel) then
    if not scanned then
      return { icon = "Interface\\Icons\\INV_Misc_Coin_01", title = "First scan", sub = "It takes one Auction House visit.", label = "How", lines = steps }
    end
    return { icon = "Interface\\Icons\\INV_Misc_Coin_01", title = "Prices", sub = "Pick an item to see its price." }
  end
  local name, _, quality = RG.ItemInfo(e.link or e.id)
  local spec = { icon = itemIconOf(e.id), itemID = e.id, quality = quality, title = name or (K().itemName(e.id)), titleFont = "body",
    sub = e.guide and ("Level " .. e.guide.lvl .. " gear") or (e.count and e.count > 0 and (e.count .. " in your bags") or "Watched price") }
  spec.stats = { { "In bags", tostring(e.count or 0) }, { "Price", money(e.net or e.price or RG.Price(e.id)) } }
  if e.vendor then spec.stats[3] = { "Vendor", money(e.vendor) } end
  local lines = {}
  local pt = RG.PriceText(e.id, e.link)
  if pt then lines[#lines + 1] = { text = pt } else lines[#lines + 1] = { text = GREY .. "No price yet: open the Auction House to check it.|r" } end
  if e.gain then lines[#lines + 1] = { text = GREEN .. "+" .. RG.Money(e.gain) .. "|r over a vendor for the lot" } end
  if e.guide then lines[#lines + 1] = { text = "Or: " .. tostring(e.guide.src) } end
  if e.alert then lines[#lines + 1] = { text = GOLD .. "Alert set at " .. RG.Money(e.alert) .. "|r" } end
  spec.label, spec.lines = "Price", lines
  spec.label2, spec.lines2 = "Price alerts", { { text = GREY .. "/wp alert [item] 25 tells you when it drops to 25 silver.|r" } }
  return spec
end
function P.ahActions()
  local e = S().ahShown
  local list = {
    { "Search the Auction House", function() if e and RG.SearchAH then RG.SearchAH(e.id) end end, "With the Auction House open: its search for this item.", off = not e },
  }
  if e and e.guide and RG.ShowItemSource then
    list[#list + 1] = { "Where to get it", function() RG.ShowItemSource(e.guide) end, "Where it drops, who gives it or how to make it." }
  end
  return list
end

-- ---------------------------------------------------------------------------
-- Cards (the main window's page): four picture cards
-- ---------------------------------------------------------------------------
function P.cardsHome(n)
  local a, own, total = { coins = 0 }, 0, 0
  if RG.ArcadeStats then a, own, total = RG.ArcadeStats() end
  local waiting = (RG.ArcadePacksWaiting and RG.ArcadePacksWaiting()) or 0
  local price = RG.ArcadePackPrice or 25
  local out = {
    { key = "collection", title = "Your collection", sub = own .. " of " .. total .. " cards", tag = "open", art = { RG.PlaceArt("The Hall of Thanes") },
      tip = "Browse, sort, pin cards to your showcase and trade extras.", fn = function() if RG.ShowArcade then RG.ShowArcade() end end },
    { key = "shop", title = "Pack shop", sub = "Five cards a pack", art = { RG.PlaceArt("City of Dalaran") }, packs = true, picked = waiting > 0,
      tag = waiting > 0 and (waiting .. " to open") or (price .. " coins"), tagColor = waiting > 0 and GREENC or GOLDC,
      tip = "Open the packs you've earned, or buy new ones.", fn = function() if RG.ArcadeBuyNow then RG.ArcadeBuyNow() end end },
    { key = "arena", title = "Waypath Arena", sub = (a.bWins or 0) .. " won, " .. (a.bLoss or 0) .. " lost", tag = "play", art = { RG.PlaceArt("Blackrock Spire") },
      tip = "Duel the computer with the cards you've found. Every card plays as a minion, a spell or a weapon.", fn = function() if RG.ShowBattle then RG.ShowBattle() end end },
    { key = "today", title = "Today's goals", sub = "Daily, weekly and monthly", tag = "view", art = { RG.PlaceArt("Excavation Site: Wetlands") },
      tip = "Today's goals, your guarantees and your free pack.", fn = function()
        if RG.ShowArcade then RG.ShowArcade() end
        if RG.ArcadeView then RG.ArcadeView.mode = "today"; if RG.ArcadeRefresh then RG.ArcadeRefresh() end end
      end },
  }
  n = cards(n, out, 2, nil, 2.4)
  local r; r, n = row(n)
  K().setItem(r, nil, nil, "|cffffffffCoins|r", "From quests, kills, skill-ups, dungeons, raids and duel wins; at 60 also elites, rares, reputation, gathering and battlegrounds.",
    GOLD .. (a.coins or 0) .. "|r", "", nil)
  r.icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
  return n
end

-- ---------------------------------------------------------------------------
-- What's new, pointed out once
-- ---------------------------------------------------------------------------
function P.bubbles(frame, tab)
  if not (frame and RG.UIBubble) then return end
  -- (at the foot of the right-hand side, clear of the tabs, the banner's tools and the list)
  local shown = frame.gsearch and RG.UIBubble(frame, "search", "One search now finds pages, dungeons, zones, quests, flight paths, gear, settings and your cards.",
    "TOPLEFT", frame.gsearch, "BOTTOMLEFT", 0, -8)
  if shown then return end
  if tab == "dungeons" then
    RG.UIBubble(frame, "cards", "Edit cards hides dungeons or puts them in your order.", "BOTTOMRIGHT", frame, "BOTTOMRIGHT", -24, 52)
  end
end
