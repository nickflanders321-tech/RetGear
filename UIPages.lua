local _, RG = ...
-- What the main window's pages show above their lists, and the panels that go with them: dungeon and zone picture
-- cards, maps with pins, filter chips, favourites, the slot grid, spec and profession cards, and the cards home.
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
local function cards(n, list, cols, h) local r; r, n = row(n); RG.UICards(r, list, cols, h); return n end
local function refresh() RG.RefreshUINow() end
local function toTop() local k = K(); if k.scrollTop then k.scrollTop() end end
local function level() return (UnitLevel and UnitLevel("player")) or 1 end
local function hiddenMaps() return RG.db and RG.db.hideMaps end

-- a map row, when this client has the map's picture and maps aren't switched off
local function map(n, mapID, pins, height, title)
  if hiddenMaps() or not (mapID and RG.MapHasArt(mapID)) then return n end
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
local function mapsChip()
  return { "Maps", on = not hiddenMaps(), fn = function() RG.db.hideMaps = not RG.db.hideMaps or nil; refresh() end, tip = "Show or hide the maps on these pages." }
end

-- the menu a picture card opens on a right-click: favourite it, or hide it from the grid
local function cardMenu(kind, key, name, anchor)
  if not RG.ShowMenu then return end
  RG.ShowMenu({
    { RG.IsFav(kind, key) and "Remove from favourites" or "Add to favourites", function() RG.ToggleFav(kind, key); refresh() end },
    { "Hide this card", function() RG.ToggleHiddenCard(kind, key); refresh() end },
    { "Show all hidden cards again", function() RG.ResetCards(kind); refresh() end },
  }, name, anchor)
end

-- ---------------------------------------------------------------------------
-- Journey > Dungeon quests: the dungeons as picture cards, with filters and an edit mode
-- ---------------------------------------------------------------------------
local FEW = 3
function P.dungeons(n, cur)
  if not RG.PrepDungeons then return n end
  local s, lvl = S(), level()
  if s.dqRange == nil then s.dqRange = true end
  local editing = s.edit == "dungeon"
  local all = {}
  for _, d in ipairs(RG.PrepDungeons(true)) do all[#all + 1] = d end
  local list, summary = {}, {}
  local function planOf(name)
    if not summary[name] then local pl = RG.PrepPlan(name); summary[name] = { total = pl.total, text = RG.PrepSummary(pl) } end
    return summary[name]
  end
  for _, d in ipairs(all) do
    local inRange = d.to >= lvl - 6 and d.from <= lvl + 8
    local keep = editing or d.name == cur or ((not s.dqRange or inRange) and (not s.dqFav or RG.IsFav("dungeon", d.name))
      and (not s.dqHideDone or planOf(d.name).total > 0))
    if keep then list[#list + 1] = { key = d.name, d = d, inRange = inRange } end
  end
  local shown = RG.ArrangeCards("dungeon", list, editing)
  -- one row of cards unless you ask for all of them: the one you're preparing for comes first
  local full = editing or s.dqAll
  local show = {}
  if full then show = shown
  else
    for _, e in ipairs(shown) do if e.key == cur then show[#show + 1] = e end end
    -- then the ones for your level, nearest first
    local rest = {}
    for _, e in ipairs(shown) do if e.key ~= cur then rest[#rest + 1] = e end end
    table.sort(rest, function(a, b)
      if a.inRange ~= b.inRange then return a.inRange end
      local x, y = math.abs(a.d.from - lvl), math.abs(b.d.from - lvl)
      if x ~= y then return x < y end
      return a.key < b.key
    end)
    for _, e in ipairs(rest) do if #show < FEW then show[#show + 1] = e end end
  end
  local bar
  if editing then
    bar = {
      { "Hide cards", on = s.editTool ~= "move", fn = function() s.editTool = "hide"; refresh() end, tip = "Click a card to hide it, or to bring it back." },
      { "Reorder", on = s.editTool == "move", fn = function() s.editTool = "move"; refresh() end, tip = "Click a card to move it one place earlier." },
      { "Reset", fn = function() RG.ResetCards("dungeon"); refresh() end, tip = "Every card back, in the usual order." },
      { "Done", on = true, fn = function() s.edit = nil; refresh() end },
    }
  else
    bar = {
      { "My level range", on = s.dqRange, fn = function() s.dqRange = not s.dqRange; refresh() end },
      { "Hide finished", on = s.dqHideDone, fn = function() s.dqHideDone = not s.dqHideDone; refresh() end, tip = "Leave out dungeons with nothing left to collect." },
      { "Favourites" .. (RG.FavCount("dungeon") > 0 and ("  " .. RG.FavCount("dungeon")) or ""), on = s.dqFav, fn = function() s.dqFav = not s.dqFav; refresh() end, tip = "Only the dungeons you've marked (right-click a card)." },
      { s.dqAll and "Show fewer" or ("All " .. #shown), on = s.dqAll, fn = function() s.dqAll = not s.dqAll; refresh() end },
      { "Edit cards", fn = function() s.edit, s.editTool = "dungeon", "hide"; refresh() end, tip = "Hide dungeons or put them in your own order." },
    }
  end
  n = chips(n, bar)
  local out = {}
  for _, e in ipairs(show) do
    local d, name = e.d, e.key
    local sum = planOf(name)
    local style = RG.ARCADE_DUNGEON_STYLE and RG.ARCADE_DUNGEON_STYLE[name]
    local tint = style and { style[2][1] * 0.18 + 0.04, style[2][2] * 0.18 + 0.04, style[2][3] * 0.18 + 0.04 }
    local card = { key = name, kind = "dungeon", editKind = "dungeon", title = name, right = d.from .. "-" .. d.to,
      art = { RG.PlaceArt(name) }, tint = tint, picked = name == cur,
      sub = sum.total == 0 and "All collected" or (sum.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^Ready for .-: ", "")),
      tag = sum.total == 0 and "done" or nil, tagColor = GREENC }
    if editing then
      card.edit = s.editTool == "move" and "move" or "hide"
      card.fn = function()
        if s.editTool == "move" then RG.MoveCard("dungeon", shown, name) else RG.ToggleHiddenCard("dungeon", name) end
        refresh()
      end
      card.tip = s.editTool == "move" and "Move " .. name .. " one place earlier." or "Hide or show " .. name .. "."
    else
      card.fn = function()
        RG.db.prepDungeon = name
        s.dqSel = nil
        if RG.PrepForget then RG.PrepForget() end
        if RG.RouteChanged then RG.RouteChanged() end
        toTop(); refresh()
      end
      card.rightFn = function(b) cardMenu("dungeon", name, name, b) end
      card.tip = "Prepare for " .. name .. ".\nRight-click: favourite it or hide it."
    end
    out[#out + 1] = card
  end
  if #out > 0 then n = cards(n, out, 3, K().sz(58))
  else n = header(n, "No dungeon matches those filters") end
  if RG.PrepForget then RG.PrepForget() end
  return n
end

-- ---------------------------------------------------------------------------
-- Journey > Route: the zones around your level, and a map of where you're going
-- ---------------------------------------------------------------------------
function P.route(n)
  if not (RG.ROUTE and RG.Opt("routeGuide")) then return n end
  local s, lvl = S(), level()
  local here = RG.ZoneName and RG.ZoneName()
  local list, seen = {}, {}
  for _, r in ipairs(RG.ROUTE) do
    if r.kind == "zone" and r.to >= lvl and not seen[r.zone] and #list < 8 then
      seen[r.zone] = true
      list[#list + 1] = { key = r.zone, r = r }
    end
  end
  local shown = RG.ArrangeCards("zone", list, false)
  local out = {}
  for i = 1, min(3, #shown) do
    local r, zone = shown[i].r, shown[i].key
    local picked = s.search == zone
    out[#out + 1] = { key = zone, kind = "zone", title = zone, right = r.from .. "-" .. r.to, art = { RG.PlaceArt(zone) },
      sub = zone == here and "You are here" or (r.from <= lvl and "For your level" or "From level " .. r.from),
      tag = picked and "showing only this" or nil, tagColor = GOLDC, picked = picked or zone == here,
      fn = function() toTop(); RG.UISetPageSearch(picked and "" or zone) end,
      rightFn = function(b) cardMenu("zone", zone, zone, b) end,
      tip = (picked and "Click: show the whole route again." or ("Click: show only " .. zone .. ".")) .. "\nRight-click: favourite it or hide it." }
  end
  if #out > 0 then n = cards(n, out, 3, K().sz(54)) end
  -- where you're headed: the current step's zone, with the trip's stops pinned on it
  local obj = RG.Objective and RG.Objective()
  local mapID = (obj and obj.wp and obj.wp[1]) or playerMap()
  local pins, lit = {}, false
  local plan = RG.GuidePlan and RG.GuidePlan()
  for i, st in ipairs((plan and plan.stops) or {}) do
    local wp = st.wp
    if wp and wp[1] == mapID and #pins < 9 then
      local on = obj and obj.stop == st
      lit = lit or on
      pins[#pins + 1] = { x = wp[2], y = wp[3], label = i, on = on, tip = (RG.StopText and RG.StopText(st) or tostring(wp[4])) .. "\nClick for the arrow.",
        fn = function() RG.Follow(wp) end }
    end
  end
  if obj and obj.wp and obj.wp[1] == mapID and not lit then
    local wp = obj.wp
    pins[#pins + 1] = { x = wp[2], y = wp[3], label = "!", on = true, tip = tostring(obj.text or wp[4]) .. "\nClick for the arrow.", fn = function() RG.Follow(wp) end }
  end
  if (s.search or "") == "" then n = map(n, mapID, pins, 100, mapName(mapID)) end
  return n
end

-- ---------------------------------------------------------------------------
-- Journey > Quest plan: the trip on a map, and the stop you pick in the panel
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
function P.planMap(n)
  local st, sel, stops = P.planPicked()
  local mapID = st and st.wp and st.wp[1]
  if not mapID then return n end
  local pins = {}
  for i, o in ipairs(stops) do
    if o.wp and o.wp[1] == mapID and #pins < 12 then
      pins[#pins + 1] = { x = o.wp[2], y = o.wp[3], label = i, on = i == sel, tip = (RG.StopText and RG.StopText(o) or tostring(o.wp[4])),
        fn = function() S().planSel = i; refresh() end }
    end
  end
  return map(n, mapID, pins, 140, (mapName(mapID) or "The trip") .. "  ·  walking order")
end

-- ---------------------------------------------------------------------------
-- Journey > Flight paths: chips, a map of the zone with its flight masters, and the one you pick in the panel
-- ---------------------------------------------------------------------------
function P.flightKeep(e)
  local f = S().flightFilter
  if f == "todo" then return e.known ~= true
  elseif f == "learned" then return e.known == true
  elseif f == "zone" then return e.zone == (RG.ZoneName and RG.ZoneName())
  elseif f == "fav" then return RG.IsFav("flight", e.node) end
  return true
end
function P.flightPicked(list)
  local s = S()
  list = list or (RG.FlightList and RG.FlightList()) or {}
  for _, e in ipairs(list) do if e.node == s.flightSel then return e end end
  local here = RG.ZoneName and RG.ZoneName()
  local first
  for _, e in ipairs(list) do
    if P.flightKeep(e) and e.known ~= true then
      if e.zone == here then return e end
      first = first or e
    end
  end
  return first or list[1]
end
function P.flights(n, list)
  local s = S()
  local function f(key, label) return { label, on = s.flightFilter == key, fn = function() s.flightFilter = key; s.flightSel = nil; refresh() end } end
  n = chips(n, { f(nil, "All"), f("todo", "Not learned"), f("learned", "Learned"), f("zone", "This zone"),
    f("fav", "Favourites" .. (RG.FavCount("flight") > 0 and ("  " .. RG.FavCount("flight")) or "")), mapsChip() })
  local sel = P.flightPicked(list)
  local mapID = sel and sel.wp and sel.wp[1]
  if mapID then
    local pins = {}
    for _, e in ipairs(list) do
      if e.wp and e.wp[1] == mapID and #pins < 12 then
        local node = e.node
        pins[#pins + 1] = { x = e.wp[2], y = e.wp[3], label = #pins + 1, on = e == sel, tip = node .. (e.known == true and "  (learned)" or ""),
          fn = function() s.flightSel = node; refresh() end }
      end
    end
    n = map(n, mapID, pins, 150, mapName(mapID) or sel.zone)
  end
  return n
end

-- ---------------------------------------------------------------------------
-- Gear: filters and favourites
-- ---------------------------------------------------------------------------
local SOURCES = { "Quest", "Dungeon", "Rare mob", "Vendor", "Crafted", "Drop" }
function P.guideChips(r)
  local s = S()
  local list = { { "All sources", on = not s.src and not s.guideFav, fn = function() s.src, s.guideFav = nil, nil; toTop(); refresh() end } }
  for _, src in ipairs(SOURCES) do
    list[#list + 1] = { src, on = s.src == src, fn = function() s.src, s.guideFav = (s.src ~= src) and src or nil, nil; toTop(); refresh() end }
  end
  list[#list + 1] = { "Favourites" .. (RG.FavCount("item") > 0 and ("  " .. RG.FavCount("item")) or ""), on = s.guideFav,
    fn = function() s.guideFav = not s.guideFav or nil; toTop(); refresh() end, tip = "The gear you've marked (right-click a piece)." }
  list[#list + 1] = { "Slot by slot", on = s.bySlot, fn = function() s.bySlot = not s.bySlot; toTop(); refresh() end }
  RG.UIChips(r, list)
end
--- The gear guide's list when "Favourites" is on.
function P.guideFavourites()
  local out = { { header = "Your favourites", top = true } }
  for _, g in ipairs(RG.GUIDE or {}) do
    if g.id and not g.tip and RG.IsFav("item", g.id) then out[#out + 1] = { g = g } end
  end
  if #out == 1 then out[#out + 1] = { note = "Right-click a piece of gear to add it to your favourites" } end
  return out
end
--- A star on a gear row, and a right-click menu that adds or removes it.
function P.star(r, id)
  if not (id and r) then return end
  local fav = RG.IsFav("item", id)
  if fav then r.title:SetText("|cffffd24a* |r" .. (r.title:GetText() or "")) end
  local other = r.onRightClick
  r.onRightClick = function(self)
    local e = { { RG.IsFav("item", id) and "Remove from favourites" or "Add to favourites", function() RG.ToggleFav("item", id); refresh() end } }
    if other then e[#e + 1] = { "Open its quest", function() other(self) end } end
    if RG.ShowMenu then RG.ShowMenu(e, "This piece", self) else RG.ToggleFav("item", id); refresh() end
  end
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
    list[#list + 1] = { e[2] .. "  ·  " .. e[3], on = view == e[1], fn = function() s.ahView = e[1]; s.ahSel = nil; toTop(); refresh() end }
  end
  n = chips(n, list)
  s.ahShown = nil
  local function pick(id, extra)
    if not s.ahShown then s.ahShown = extra end
    if s.ahSel == id then s.ahShown = extra end
  end
  local function opt(id, link)
    return { itemID = id, link = link, icon = itemIconOf(id), picked = s.ahSel == id, fn = function() s.ahSel = id; refresh() end }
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
  local steps = { { text = "1.  Open the Auction House." }, { text = "2.  Press Scan prices, at the top of this page." }, { text = "3.  Prices fill in here and on item tooltips." } }
  if not e or (not scanned and not s.ahSel) then
    if not scanned then
      return { icon = "Interface\\Icons\\INV_Misc_Coin_01", title = "FIRST SCAN", sub = "It takes one Auction House visit.", label = "How", lines = steps }
    end
    return { icon = "Interface\\Icons\\INV_Misc_Coin_01", title = "PRICES", sub = "Pick an item to see its price." }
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
  list[#list + 1] = { "Scan prices", function() RG.ScanAH(true) end, "Check every watched price (with the Auction House open)." }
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
    { key = "collection", title = "Your collection", sub = own .. " of " .. total .. " cards", tag = "open", art = { RG.PlaceArt("Ironforge") },
      tip = "Browse, sort, pin favourites to your showcase and trade extras.", fn = function() if RG.ShowArcade then RG.ShowArcade() end end },
    { key = "shop", title = "Pack shop", sub = "Five cards a pack", art = { RG.PlaceArt("Booty Bay") }, picked = waiting > 0,
      tag = waiting > 0 and (waiting .. " to open") or (price .. " coins"), tagColor = waiting > 0 and GREENC or GOLDC,
      tip = "Open the packs you've earned, or buy new ones.", fn = function() if RG.ArcadeBuyNow then RG.ArcadeBuyNow() end end },
    { key = "arena", title = "Waypath Arena", sub = (a.bWins or 0) .. " won, " .. (a.bLoss or 0) .. " lost", tag = "play", art = { RG.PlaceArt("Blackrock Spire") },
      tip = "Duel the computer with the cards you've found. Every card plays as a minion, a spell or a weapon.", fn = function() if RG.ShowBattle then RG.ShowBattle() end end },
    { key = "today", title = "Today's goals", sub = "Daily, weekly and monthly", tag = "view", art = { RG.PlaceArt("Moonglade") },
      tip = "Today's goals, your guarantees and your free pack.", fn = function()
        if RG.ShowArcade then RG.ShowArcade() end
        if RG.ArcadeView then RG.ArcadeView.mode = "today"; if RG.ArcadeRefresh then RG.ArcadeRefresh() end end
      end },
  }
  n = cards(n, out, 2, K().sz(96))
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
  local shown = RG.UIBubble(frame, "search", "One search now finds pages, dungeons, zones, quests, flight paths, gear, settings and your cards.",
    "BOTTOMRIGHT", frame, "BOTTOMRIGHT", -24, 108)
  if shown then return end
  if tab == "dungeons" then
    RG.UIBubble(frame, "cards", "Right-click a dungeon card to favourite or hide it. Edit cards puts them in your order.",
      "BOTTOMRIGHT", frame, "BOTTOMRIGHT", -24, 108)
  elseif tab == "guide" then
    RG.UIBubble(frame, "favourites", "Right-click a piece of gear to add it to your favourites.", "BOTTOMRIGHT", frame, "BOTTOMRIGHT", -24, 108)
  end
end
