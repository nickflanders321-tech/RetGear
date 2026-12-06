local _, RG = ...
-- What the main window's pages show above their lists, and the panels that go with them: dungeon and zone picture
-- cards, maps with pins, filter chips, the slot grid, spec and profession cards, and the cards home.
-- UI.lua's renderers call these with the number of rows used so far; each returns the new number.

local P = {}
RG.Pages = P

local GOLD, GREEN, GREY = "|cffd8b56a", "|cff40c040", "|cffa0a0a0"
local floor, max, min = math.floor, math.max, math.min
local GREENC, BLUEC, GOLDC, MUTEC = { 0.56, 0.9, 0.6 }, { 0.62, 0.82, 1 }, { 0.96, 0.84, 0.5 }, { 0.69, 0.62, 0.48 }
local DOT = "  \194\183  "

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

-- ---------------------------------------------------------------------------
-- Journey > Dungeon quests: every dungeon as a picture card. Edit cards is where you hide the ones you don't want
-- here (a click) and put them in your own order (drag one onto another)
-- A card says how far its quests are ("5/8 quests completed", and what you can do about the rest) and the best thing
-- there for you. A dungeon with nothing left for you is marked Completed and its picture goes dim: you've run it at
-- least once, you have its key if it asks for one, every quest is done and nothing there beats what you wear
-- (DungeonDone.lua: the user's rule, 2026-12-05). The card's tooltip says which of the four are still open.
-- ---------------------------------------------------------------------------
local CHECK = "|TInterface\\AddOns\\Waypath\\Media\\Check:0:0:0:0:32:32:0:32:0:32:143:230:153|t "
-- a dungeon card's shape: between the two kinds of loading screen, so each shows nearly whole
local DUNGEON_SHAPE = 2.5
local function dungeonTint(name)
  local style = RG.ARCADE_DUNGEON_STYLE and RG.ARCADE_DUNGEON_STYLE[name]
  return style and { style[2][1] * 0.18 + 0.04, style[2][2] * 0.18 + 0.04, style[2][3] * 0.18 + 0.04 }
end

-- Pix Xizzix's weekly quest at 60 (Weekly.lua; the user's pick, 2026-12-06): what's left of the week, a wide card when
-- Pix is your next stop (pick it up, hand it in) or it's done, and a card for each of its three dungeons: the item, who
-- drops it, and once it's in your log how many you have. A dungeon's card opens its page at that boss.
local function openBoss(it)
  local at
  for i, b in ipairs(RG.DungeonBosses and RG.DungeonBosses(it.dungeon) or {}) do if b.n == it.bossKey then at = i end end
  RG.ShowDungeon(it.dungeon, at and "bosses" or "over", at and { boss = at } or nil)
end
function P.weekly(n)
  local ok, st = pcall(RG.PixWeek or function() end)
  if not (ok and st and st.at60) then return n end
  local q, left = st.q, RG.PixLeft(st.left)
  n = header(n, (q and ("Weekly: " .. q.name) or "Weekly quest") .. "  \194\183  " .. left .. " left")
  local wp = RG.PIX_WP
  local function arrow() if wp and RG.ArrowTo then RG.ArrowTo(wp) end end
  local about = "|cffffffffPix Xizzix|r, Booty Bay\n" .. GREY .. "One In Demand quest a week: an item from each of three dungeons, for an Undermine Satchel.|r"
  if st.who then about = about .. "\n" .. GREY .. "This week's quest: heard from " .. st.who .. " in your guild.|r" end
  -- (the header names the quest: the card says what to do about it)
  local card
  if st.done then
    card = { key = "pix", title = "Done this week", sub = CHECK .. "Handed in to Pix Xizzix", subColor = GREENC, dim = true, done = true,
      tip = about .. "\n\n" .. GREEN .. "Done this week.|r Pix has a new one after the reset, in " .. left .. "." }
  elseif st.have and st.ready then
    card = { key = "pix", title = "Hand it in to Pix Xizzix", sub = "Booty Bay  \194\183  you have all three items", subColor = GREENC, picked = true, fn = arrow,
      tip = about .. "\n\n" .. GOLD .. "Click:|r arrow to Pix Xizzix" }
  elseif not st.have then
    card = { key = "pix", title = "Pick it up from Pix Xizzix", sub = "Booty Bay", subColor = GOLDC, picked = true, fn = arrow,
      tip = about .. (q and "" or ("\n" .. GREY .. "Which one it is this week shows here once you, another of your characters or a guild member running Waypath+ has seen it.|r"))
        .. "\n\n" .. GOLD .. "Click:|r arrow to Pix Xizzix" }
  end
  if card then
    card.art = { RG.PlaceArt("Stranglethorn Vale") }
    n = cards(n, { card }, 1, K().sz(62))
  end
  if q and not st.done then
    local out = {}
    for i, it in ipairs(st.items or {}) do
      local got = st.have and it.finished
      out[#out + 1] = { key = "pix" .. i, title = it.dungeon, art = { RG.PlaceArt(it.dungeon) }, tint = dungeonTint(it.dungeon), dim = got,
        sub2 = it.name, sub2Color = got and GREENC or nil, sub = it.boss, subColor = MUTEC,
        tag = st.have and ((got and CHECK or "") .. (it.have or 0) .. "/" .. (it.need or 1)) or nil, tagColor = got and GREENC or GOLDC,
        fn = function() openBoss(it) end,
        tip = "|cffffffff" .. it.name .. "|r\n" .. GREY .. "Drops from " .. it.boss .. " in " .. it.dungeon .. ".|r\n\n" .. GOLD .. "Click:|r open " .. it.dungeon }
    end
    if #out > 0 then n = cards(n, out, 3, nil, 1.9) end
  end
  return header(n, "Dungeons")
end

function P.dungeons(n, cur)
  if not RG.PrepDungeons then return n end
  local s = S()
  local editing = s.edit == "dungeon"
  if not editing then n = P.weekly(n) end
  local all = {}
  for _, d in ipairs(RG.PrepDungeons(true)) do all[#all + 1] = d end
  local list, summary = {}, {}
  -- (a dungeon's plan, the best things there for you and where it stands: worked out once a card)
  local function planOf(name)
    if not summary[name] then
      local pl = RG.PrepPlan(name)
      local best = RG.DungeonPage and RG.DungeonPage.bestForYou(name) or {}
      summary[name] = { total = pl.total, can = pl.can, obtained = pl.obtained, ready = pl.ready, best = best,
        st = RG.DungeonStanding and RG.DungeonStanding(name, pl, best) or { done = 0, total = pl.total, left = pl.total, checks = {} } }
    end
    return summary[name]
  end
  for _, d in ipairs(all) do
    -- (Hide completed hides every completed dungeon, the picked one too: it was kept before, and a click did nothing)
    local keep = editing or not s.dqHideDone or not planOf(d.name).st.complete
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
      { "Hide completed", on = s.dqHideDone, fn = function() s.dqHideDone = not s.dqHideDone; refresh() end,
        tip = "Leave out the dungeons marked Completed: run at least once, with no key, quest or upgrade left for you there." },
      { "Edit cards", fn = function() s.edit = "dungeon"; refresh() end, tip = "Hide the dungeons you don't want here (click a card) and put the rest in your own order (drag a card onto another)." },
    }
  end
  n = chips(n, bar)
  local out = {}
  for _, e in ipairs(shown) do
    local d, name = e.d, e.key
    local sum = planOf(name)
    local tint = dungeonTint(name)
    -- what's waiting there: how far its quests are, and the best thing for you
    local best, st = sum.best, sum.st
    local ready = sum.ready and sum.can > 0
    local count = st.done .. "/" .. st.total .. " quests completed"
    -- (after the count, what you can do about the rest now: collect them, or go, with them in your log)
    local quests = (st.total == 0 and "No quests here for you") or (st.left == 0 and count)
      or (ready and (count .. DOT .. sum.obtained .. " in your log")) or (st.toCollect > 0 and (count .. DOT .. st.toCollect .. " to collect")) or count
    local card = { key = name, editKind = "dungeon", title = name, right = "Lv " .. d.from .. "-" .. d.to,
      art = { RG.PlaceArt(name) }, tint = tint, picked = name == cur,
      sub2 = quests, sub2Color = (st.total == 0 and MUTEC) or ((st.left == 0 or ready) and GREENC) or GOLDC,
      sub = best[1] and string.format("Best for you: %s  +%.0f", best[1].name, best[1].plus) or (st.ran and "Nothing here beats what you wear" or "Not run yet"),
      subColor = best[1] and GREENC or MUTEC,
      tag = nil, tagColor = GREENC }
    local slots = #best > 0 and RG.DungeonPage.slotsToImprove(name, best) or 0
    if slots > 0 then card.tag = slots .. (slots == 1 and " slot to improve" or " slots to improve") end
    -- nothing left for you there: one line says so, and the picture steps back
    if st.complete and not editing then
      card.dim, card.done = true, true
      card.sub2, card.sub, card.subColor = nil, CHECK .. "Completed", GREENC
      card.tag, card.tagColor = st.total > 0 and (st.done .. "/" .. st.total .. " quests") or nil, MUTEC
    end
    -- (the four things Completed asks for, ticked or not)
    local checks = {}
    for _, c in ipairs(st.checks) do checks[#checks + 1] = (c.ok and GREEN or GREY) .. (c.ok and "+  " or "-  ") .. c.text .. "|r" end
    if editing then
      card.edit = "hide"
      card.fn = function() RG.ToggleHiddenCard("dungeon", name); refresh() end
      card.dropFn = function(onto) RG.MoveCardTo("dungeon", shown, name, onto); refresh() end
      card.tip = "Click: " .. (RG.IsHiddenCard("dungeon", name) and "show " or "hide ") .. name .. ".\nDrag it onto another card to move it there."
    else
      card.fn = function() RG.ShowDungeon(name) end
      card.tip = "|cffffffff" .. name .. "|r" .. (st.complete and (GREEN .. "  \194\183  completed|r") or "") .. "\n" .. table.concat(checks, "\n")
        .. "\n\n" .. GOLD .. "Click:|r open it" .. (name == cur and "\nThe tracker is preparing for this one." or "")
    end
    out[#out + 1] = card
  end
  if #out > 0 then n = cards(n, out, 2, nil, DUNGEON_SHAPE)
  else n = header(n, s.dqHideDone and "Every dungeon here is completed or hidden" or "Every dungeon is hidden: Edit cards brings them back") end
  if RG.PrepForget then RG.PrepForget() end
  return n
end

-- ---------------------------------------------------------------------------
-- Journey > Questing > Zone Quests: every zone of the route as a picture card, by level band; a click makes the
-- tracker follow that zone (the lit card is the one it follows)
-- ---------------------------------------------------------------------------
--- entries: the route's entries as UI.lua worked them out ({ r, steps, doneN, done, pending }); pick(zone): a card's click
function P.zones(n, entries, pick)
  local lvl = level()
  local here = RG.ZoneName and RG.ZoneName()
  local follow = RG.FollowZone and RG.FollowZone()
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
  -- the bands are a row of chips, one band's cards at a time (a folded row a band left the page mostly empty lines: the
  -- user's pick, 2026-12-04). It opens on the band of the zone the tracker follows, so the lit card is in sight; with
  -- none of the route's zones followed (you're in a city), on your level's band: the last one that starts at or under
  -- your level. A zone the search found (s.zoneShow) brings its band.
  local s = S()
  local show = s.zoneShow
  s.zoneShow = nil
  if show then
    for _, band in ipairs(bands) do
      for _, z in ipairs(band.zones) do if z.zone == show then s.zoneBand = band.at end end
    end
  end
  local want = s.zoneBand
  local ok = false
  for _, band in ipairs(bands) do if band.at == want then ok = true end end
  if not ok then
    want = bands[1].at
    for _, band in ipairs(bands) do if band.at <= lvl then want = band.at end end
    for _, band in ipairs(bands) do
      for _, z in ipairs(band.zones) do if z.zone == follow then want = band.at end end
    end
  end
  local list2 = {}
  for _, band in ipairs(bands) do
    local at = band.at
    list2[#list2 + 1] = { at >= 60 and "60" or (at .. "-" .. (at + 10)), on = at == want,
      tip = (at >= 60 and "Level 60" or ("Levels " .. at .. "-" .. (at + 10))) .. ": " .. #band.zones .. (#band.zones == 1 and " zone" or " zones") .. (band.left == 0 and ", all done" or ""),
      fn = function() s.zoneBand = at; toTop(); refresh() end }
  end
  n = chips(n, list2)
  for _, band in ipairs(bands) do
    if band.at == want then
      local out = {}
      for _, z in ipairs(band.zones) do
        local finished = z.left == 0
        local sub = z.here and "You are here" or (finished and "Done") or (z.total > 0 and (z.done .. "/" .. z.total .. " steps"))
          or (z.pending and "Steps coming") or (z.from <= lvl and "For your level" or ("From level " .. z.from))
        local zone = z.zone
        out[#out + 1] = { key = zone, title = zone, right = z.from .. "-" .. z.to, art = { RG.PlaceArt(zone) }, sub = sub,
          subColor = (z.here and GREENC) or (finished and { 0.62, 0.6, 0.55 }) or nil, picked = zone == follow, dim = finished and not z.here and zone ~= follow,
          fn = function() pick(zone) end,
          tip = zone .. "  \194\183  levels " .. z.from .. "-" .. z.to .. "\nClick: the tracker follows this zone." }
      end
      n = cards(n, out, 3, nil, 120 / 84)
    end
  end
  return n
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

-- (Gear > Current Gear is WearPage.lua's)

-- Professions > Fishing: the nearest pool on its zone's map
function P.fishMap(n)
  local pool = RG.NearestPool and RG.NearestPool()
  local wp = pool and pool.wp
  if not wp then return n end
  return map(n, wp[1], { { x = wp[2], y = wp[3], label = 1, on = true, tip = tostring(pool.name) .. "\nClick for the arrow.", fn = function() RG.Follow(wp) end } },
    140, (mapName(wp[1]) or "") .. "  ·  " .. tostring(pool.name))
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
  -- the week's card rewards for running dungeons (ArcadeDungeonWeek.lua; it was on Journey's level 60 page until the user
  -- moved it here, 2026-12-04)
  local DW = RG.DungeonWeek
  local week = DW and DW.status()
  if week then
    n = header(n, "This week in dungeons")
    local f = week.featured
    r, n = row(n)
    K().setItem(r, nil, nil, "Dungeon of the week: " .. f.name,
      week.featuredDone and "Done: a new one comes with the weekly reset" or ("First clear: " .. DW.short(DW.PAY.featured)),
      "", week.featuredDone and (GREEN .. "Done|r") or "", nil, nil, true)
    r.icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
    r.onClick = function() RG.ShowDungeon(f.name) end
    r.tip = GOLD .. "Click:|r open " .. f.name
    r, n = row(n)
    local nxt = week.next
    K().setItem(r, nil, nil, "Dungeon tour: " .. week.tour .. " of " .. DW.PAY.tour[#DW.PAY.tour].at .. " different dungeons",
      nxt and ("Next at " .. nxt.at .. ": " .. DW.short(nxt)) or "All of this week's steps earned", "", "", nil, nil, true)
    r.icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
    r.onClick = function() DW.open() end
    r.tip = GOLD .. "Click:|r all the dungeon rewards (Cards > Today)"
  end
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
