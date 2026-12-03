-- Waypath+ gear on the tracker (the Gear redesign canvas, options A, B and C):
--   * the Gear Guide view (the tracker's menu): your upgrades as errands, in the order of the trip. What's in your bags
--     first, then what's where you are, then quests in your log, then the rest by how much they add, dungeons last. The
--     first errand is the card under the header (StepView.lua). Then the upgrades a level or three away, and your slots
--     at a glance.
--   * on the other views: an upgrade in your bags is one line, and a click puts it on; with the Auction House open, the
--     gear it has for you, a click searches for it; on the way into a town with an Auction House (you're there, or a
--     stop a little ahead is), what to buy there.
--   * inside a dungeon, the pieces it has for your 2nd spec (Tracker.lua's "Upgrades in" section asks for them), and on
--     the ordered guide's recommended dungeons, how many upgrades each has for you.
-- The step card names the quest reward to pick (StepView.lua, RG.QuestUpgrade). Every pick comes from the same pick
-- per slot as the Gear tab and the panel beside the Character window (RG.GearStatus), so they all agree.
local _, RG = ...
local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY
local WHITE, PINK, AMBER = "|cffffffff", "|cfff58cba", "|cffe0a84e"
local UP_ICON = "|TInterface\\Buttons\\UI-MicroStream-Green:12:12:0:0|t"
local DAY = 86400

-- ---------------------------------------------------------------------------
-- Small helpers
-- ---------------------------------------------------------------------------
local function qcol(q)
  local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
  if c and c.hex then return c.hex end
  if q and GetItemQualityColor then
    local ok, _, _, _, hex = pcall(GetItemQualityColor, q)
    if ok and type(hex) == "string" then return "|c" .. hex end
  end
  return WHITE
end
-- an item's name in its quality colour, and the plain name
local function itemText(g)
  local name, _, q = RG.ItemInfo(g.link or g.id)
  if not name and g.id then RG.RequestItem(g.id) end
  local plain = name or g.name or ("item " .. tostring(g.id))
  -- (BiS: in wowsims/forever's best-in-slot set for your main spec)
  local bis = RG.IsBis and (RG.IsBis(g) or (g.id and RG.BisEntry and RG.BisEntry(g.id))) and (GOLD .. " BiS|r") or ""
  return qcol(q) .. plain .. "|r" .. bis, plain
end
local function gainText(d) return string.format("+%.0f", d or 0) end
local function slotName(slot) return (RG.SLOT_NAMES and RG.SLOT_NAMES[slot]) or "" end
local function plain(t) return ((t or ""):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function money(c) return (c and c > 0 and RG.Money) and RG.Money(c) or nil end
local function wornName(link)
  if not link then return nil end
  return (RG.ItemInfo(link)) or link:match("%[(.-)%]")
end
local function openGear() if RG.ShowTab then RG.ShowTab("guide") end end

-- how far a waypoint { map, x, y } is from you, in yards (nil: another continent, or unknown)
local function yardsTo(wp)
  if not (wp and RG.PlayerWorld and RG.ToWorld) then return nil end
  local c, px, py = RG.PlayerWorld()
  local c2, x, y = RG.ToWorld(wp[1], wp[2], wp[3])
  if not (c and c2 and c == c2 and px and x) then return nil end
  return math.sqrt((px - x) ^ 2 + (py - y) ^ 2)
end
local function yardsBetween(a, b)
  if not (a and b and RG.ToWorld) then return nil end
  local c1, x1, y1 = RG.ToWorld(a[1], a[2], a[3])
  local c2, x2, y2 = RG.ToWorld(b[1], b[2], b[3])
  if not (c1 and c2 and c1 == c2 and x1 and x2) then return nil end
  return math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2)
end

-- the auction houses of your faction (Objectives.lua's RG.AUCTIONEERS: { map, x, y, auctioneer, "A" / "H" / "AH" })
local function myAuctioneers()
  local fac = ((UnitFactionGroup and UnitFactionGroup("player")) or ""):sub(1, 1)
  local out = {}
  for _, a in ipairs(RG.AUCTIONEERS or {}) do
    if fac == "" or tostring(a[5]):find(fac, 1, true) then out[#out + 1] = a end
  end
  return out
end
local function ahWp(a) return { a[1], a[2], a[3], a[4] } end
local function nearestAH()
  local best, bestD
  for _, a in ipairs(myAuctioneers()) do
    local d = yardsTo(a)
    if d and (not bestD or d < bestD) then best, bestD = a, d end
  end
  return best and ahWp(best) or nil, bestD
end
-- the town an auctioneer stands in (its map's name: Orgrimmar, Booty Bay's zone...)
local function townOf(a)
  local info = a and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(a[1])
  return info and info.name or "town"
end
-- is the Auction House window open?
local function ahOpen()
  return (AuctionHouseFrame and AuctionHouseFrame:IsShown()) or (AuctionFrame and AuctionFrame:IsShown()) or false
end
-- how old the newest Auction House gear listing is (seconds), from the last full scan
local function ahAge()
  local newest
  for _, a in pairs(RG.db and RG.db.ahGear or {}) do
    if type(a) == "table" and a.t and (not newest or a.t > newest) then newest = a.t end
  end
  return newest and (time() - newest) or nil
end
local function agoText(s)
  if not s then return "" end
  if s < 3600 then return "just now" end
  if s < DAY then return math.floor(s / 3600) .. " h ago" end
  local d = math.floor(s / DAY)
  return d .. (d == 1 and " day ago" or " days ago")
end

-- ---------------------------------------------------------------------------
-- Equip: a piece from your bags into the slot it was picked for (the game asks first for a Bind on Equip piece)
-- ---------------------------------------------------------------------------
function RG.GearEquip(g, slot)
  if not (g and (g.link or g.id)) then return end
  if InCombatLockdown and InCombatLockdown() then RG.Print("You can put it on after the fight.") return end
  -- (looked up when it's used: the game's own, then its C_Item twin; Compat.lua lists both)
  local equipFn = _G.EquipItemByName or (C_Item and C_Item.EquipItemByName)
  if not equipFn then return end
  pcall(equipFn, g.link or g.id, slot)
  if RG.GearStatusInvalidate then RG.GearStatusInvalidate() end
  if C_Timer then C_Timer.After(0.5, function() if RG.RefreshTracker then RG.RefreshTracker() end end) end
end

-- right-click "not now" on an upgrade in your bags: hidden until something changes (it's picked for another slot, or a
-- better one turns up), per character
local function dismissKey(g, slot) return tostring(g.link or g.id) .. "@" .. tostring(slot) end
local function dismissed(g, slot) return RG.db and RG.db.gearNotNow and RG.db.gearNotNow[dismissKey(g, slot)] end
local function dismiss(g, slot)
  RG.db.gearNotNow = RG.db.gearNotNow or {}
  RG.db.gearNotNow[dismissKey(g, slot)] = true
  if RG.RefreshTracker then RG.RefreshTracker() end
end

-- ---------------------------------------------------------------------------
-- The 2nd spec: what a dungeon has for its set
-- ---------------------------------------------------------------------------
local function secondSpec()
  local s = RG.SecondSpecActive and RG.SecondSpecActive()
  if not s or (RG.IsMainSpec and RG.IsMainSpec(s)) then return nil end
  return s
end
-- { { g, d } } for the 2nd spec's pieces that drop in a dungeon (its name as the gear lists write it), best first
function RG.GearSpecPiecesIn(zone)
  local s = secondSpec()
  if not (s and zone and RG.SpecGuide and RG.SpecDelta) then return {}, nil end
  local lvl = UnitLevel("player") or 1
  local out = {}
  local okG, guide = pcall(RG.SpecGuide, s)
  for _, g in ipairs(okG and guide or {}) do
    if g.id and g.zone and (g.how == "Dungeon" or g.how == "Chest") and (g.zone == zone or zone:find(g.zone, 1, true) or g.zone:find(zone, 1, true))
      and (g.lvl or 0) <= lvl + 3 and not RG.OwnState(g.id) then
      local _, link = RG.ItemInfo(g.id)
      if link then
        local okD, d = pcall(RG.SpecDelta, link)
        if okD and d and d > 0.5 then out[#out + 1] = { g = g, d = d } end
      else RG.RequestItem(g.id) end
    end
  end
  table.sort(out, function(a, b) return a.d > b.d end)
  return out, s
end

-- ---------------------------------------------------------------------------
-- The errands: each slot's best upgrade you can get now, grouped by where you get it
-- ---------------------------------------------------------------------------
-- kind: equip | bank | ah | craft | quest | dungeon | rare | vendor | rep | other
local function kindOf(g)
  if g.live == "bags" then return "equip" end
  if g.live == "bank" then return "bank" end
  if g.live == "ah" or g.how == "BoE" or g.how == "AH" then return "ah" end
  if g.live == "craft" or g.live == "altcraft" or g.how == "Crafted" or g.how == "Craft" then return "craft" end
  if g.how == "Quest" then return "quest" end
  if g.how == "Dungeon" or g.how == "Chest" then return "dungeon" end
  if g.how == "Rare mob" or g.how == "Drop" then return "rare" end
  if g.how == "Vendor" then return "vendor" end
  if g.how == "Reputation" then return "rep" end
  return "other"
end
local function keyOf(kind, u)
  local g = u.g
  if kind == "equip" or kind == "craft" or kind == "other" then return kind .. ":" .. tostring(g.link or g.id) .. ":" .. tostring(u.slot) end
  if kind == "bank" or kind == "ah" then return kind end
  if kind == "quest" then return "quest:" .. tostring(g.q or g.src) end
  if kind == "dungeon" then return "dungeon:" .. tostring(g.zone) end
  return kind .. ":" .. tostring(g.src)
end
local function questTitle(g) return ((g.src or ""):gsub("%s*%(.-%)$", "")) end
local function questPlace(g, handIn)
  local d = g.q and RG.QDATA and RG.QDATA[g.q]
  local p = d and (handIn and d.e or d.s)
  if p and p[1] then return { p[1], p[2], p[3], p[4] } end
  return nil
end
local function zoneOf(wp)
  if not wp then return nil end
  if RG.MapZone then local ok, z = pcall(RG.MapZone, wp[1]); if ok and z then return z end end
  local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(wp[1])
  return info and info.name
end

-- fill in what an errand says: verb, title, sub (the line under it), wp, act (what a click does), tip
local function describe(e)
  local u = e.items[1]
  local g = u.g
  local name = itemText(g)
  local slot = slotName(u.slot)
  local replaces = u.worn and ("replaces " .. (wornName(u.worn) or "your item")) or "fills an empty slot"
  e.status = nil
  -- (the line under each says where and the one thing to know; the slot, the giver and the rest are in the tooltip)
  if e.kind == "equip" then
    e.verb, e.title = "Equip", name
    e.sub = "In your bags  ·  " .. replaces
    e.act = function() RG.GearEquip(g, u.slot) end
    e.actTip = "put it on"
  elseif e.kind == "bank" then
    local names = {}
    for _, x in ipairs(e.items) do names[#names + 1] = (itemText(x.g)) end
    e.verb, e.title = "Bank", #names == 1 and names[1] or (#names .. " pieces")
    e.sub = "In your bank: take " .. (#names == 1 and "it" or "them") .. " out and put " .. (#names == 1 and "it" or "them") .. " on" .. (#names > 1 and ("  ·  " .. table.concat(names, GREY .. ", |r" .. GREY)) or "")
  elseif e.kind == "ah" then
    local names, cost, none = {}, 0, 0
    for _, x in ipairs(e.items) do
      names[#names + 1] = (itemText(x.g)) .. " " .. GREEN .. gainText(x.d) .. "|r" .. GREY
      local p = (x.g.live == "ah" and x.g.price) or (RG.Price and RG.Price(x.g.id)) or nil
      if p then cost = cost + p end
      if x.g.live ~= "ah" then none = none + 1 end
    end
    e.wp = nearestAH()
    e.cost = cost > 0 and cost or nil
    if #e.items == 1 then
      e.verb, e.title = "Buy", name
      e.sub = "Auction House" .. (money(e.cost) and ("  ·  " .. money(e.cost)) or "") .. (g.live ~= "ah" and "  ·  not in your last scan" or "")
    else
      e.verb, e.title = "Buy", #e.items .. " upgrades at the Auction House"
      e.sub = table.concat(names, ", ") .. (money(e.cost) and ("  ·  " .. money(e.cost)) or "")
    end
    e.ah = true
  elseif e.kind == "craft" then
    local st = RG.CraftState and RG.CraftState(g)
    if g.live == "altcraft" then
      e.verb, e.title = "Ask", name
      e.sub = "Your " .. tostring(g.crafter or "alt") .. " can make it"
    elseif st == "learn" then
      e.verb, e.title = "Learn", name
      e.sub = "The recipe first" .. (g.prof and ("  ·  " .. g.prof) or "")
    elseif st == "buy" then
      e.verb, e.title = "Buy", name
      e.sub = "Auction House (crafted)"
      e.wp = nearestAH()
    else
      e.verb, e.title = "Make", name
      e.sub = "You can make it" .. (g.prof and ("  ·  " .. g.prof) or "") .. (g.price and money(g.price) and ("  ·  materials " .. money(g.price)) or "")
    end
  elseif e.kind == "quest" then
    local inLog, title = false, questTitle(g)
    if RG.InLog then local ok, r = pcall(RG.InLog, title, g.q); inLog = ok and r or false end
    e.inLog = inLog
    if inLog then
      e.verb, e.title = "Quest", WHITE .. title .. "|r"
      e.wp = questPlace(g, true)
      e.sub = "Pick " .. name .. GREY
      e.status = "in your log"
    else
      local open = not g.q or not RG.QuestPrereqsMet or RG.QuestPrereqsMet(g.q)
      e.wp = open and questPlace(g, false) or nil
      e.verb, e.title = open and "Pick up" or "Chain", WHITE .. title .. "|r"
      e.sub = (open and ("From " .. tostring(e.wp and e.wp[4] or (g.src or "its giver"):match("%((.-)%)") or "its giver")) or "After an earlier quest") ..
        "  ·  " .. name .. GREY
    end
  elseif e.kind == "dungeon" then
    local names = {}
    for i, x in ipairs(e.items) do if i <= 2 then names[#names + 1] = (itemText(x.g)) .. GREY end end
    e.verb, e.title = "Run", WHITE .. tostring(g.zone) .. "|r"
    local more = #e.items > 2 and (" +" .. (#e.items - 2)) or ""
    e.sub = table.concat(names, ", ") .. more
    local sp, s = RG.GearSpecPiecesIn(g.zone)
    if s and #sp > 0 then e.sub = e.sub .. "  ·  " .. PINK .. #sp .. " for " .. s.name .. "|r" .. GREY end
    local dq = RG.DUNGEON_QUESTS and RG.DUNGEON_QUESTS[g.zone]
    local qn = dq and dq.quests and #dq.quests or 0
    if qn > 0 then e.sub = e.sub .. "  ·  " .. qn .. (qn == 1 and " quest" or " quests") .. " first" end
    e.wp = RG.WAYPOINTS and RG.WAYPOINTS.dungeons and RG.WAYPOINTS.dungeons[g.zone] or nil
  elseif e.kind == "rare" then
    e.verb, e.title = "Kill", WHITE .. tostring(g.src) .. "|r"
    e.sub = (g.zone and g.zone ~= "" and (g.zone .. "  ·  ") or "") .. name .. GREY .. "  ·  not always up"
    e.wp = RG.WaypointForText and RG.WaypointForText(g.src or "") or nil
  elseif e.kind == "vendor" then
    e.verb, e.title = "Buy", name
    e.sub = tostring(g.src) .. ((g.zone and g.zone ~= "") and (", " .. g.zone) or "") .. ((g.real and g.real > 0) and ("  ·  " .. g.real .. " Reals") or "")
    e.wp = RG.WaypointForText and RG.WaypointForText(g.src or "") or nil
  elseif e.kind == "rep" then
    e.verb, e.title = "Buy", name
    e.sub = tostring(g.src) .. ((g.zone and g.zone ~= "") and ("  ·  " .. g.zone) or "")
    e.wp = RG.WaypointForText and RG.WaypointForText(g.src or "") or nil
  else
    e.verb, e.title = "Get", name
    e.sub = RG.GearSourceText and RG.GearSourceText(g) or tostring(g.src or "")
  end
  -- where it is from you, said in the line when it tells you something
  if not e.status and e.wp then
    local d = yardsTo(e.wp)
    if d and d < 400 then e.status = "here" end
  end
  -- the tooltip: each piece, what it replaces, and what a click does
  local tl = {}
  for _, x in ipairs(e.items) do
    tl[#tl + 1] = (itemText(x.g)) .. "  " .. GREEN .. gainText(x.d) .. "|r" .. GREY .. "  " .. slotName(x.slot) ..
      (x.worn and (", over " .. (wornName(x.worn) or "your item")) or ", an empty slot") .. "|r"
  end
  e.tip = GOLD .. e.verb .. "|r  " .. e.title .. "\n" .. table.concat(tl, "\n") .. "\n\n" ..
    (e.act and (GOLD .. "Click:|r " .. (e.actTip or "do it") .. "\n") or (e.wp and (GOLD .. "Click:|r arrow on / off\n") or "")) ..
    GOLD .. "Right-click:|r the Gear Guide page"
end

local cache, cacheT = nil, -99
local soonCache
-- The errands, in the order of the trip, and the upgrades a little above your level: { errands }, { soon }, status
function RG.GearErrands()
  local now = GetTime and GetTime() or 0
  if cache and now - cacheT < 3 then return cache, soonCache, cache.st end
  local list, soon = {}, {}
  local okS, st = pcall(RG.GearStatus)
  if not (okS and st) then st = nil end
  local byKey = {}
  for _, e in ipairs(st and st.slots or {}) do
    local nx = e.next
    if nx and nx.g and nx.d then
      local u = { g = nx.g, d = nx.d, slot = e.slot, worn = e.link }
      if nx.soon then
        local kind = kindOf(nx.g)
        local key = keyOf(kind, u)
        local x = byKey[key]
        if not x then x = { kind = kind, items = {}, gain = 0 }; byKey[key] = x; list[#list + 1] = x end
        x.items[#x.items + 1] = u
        x.gain = x.gain + u.d
      else
        soon[#soon + 1] = u
      end
    end
  end
  for _, x in ipairs(list) do table.sort(x.items, function(a, b) return a.d > b.d end) end
  for _, x in ipairs(list) do
    local ok, err = pcall(describe, x)
    if not ok then
      x.verb, x.title, x.sub = "Get", (itemText(x.items[1].g)), ""
      if RG.RecordError then RG.RecordError("GearErrands: " .. tostring(err)) end
    end
  end
  -- the order of the trip: in your bags, then here, then quests in your log, then the rest (biggest gain first),
  -- dungeons (a group to find) last
  for _, x in ipairs(list) do
    if x.kind == "equip" then x.rank = 0
    elseif x.status == "here" then x.rank = 1
    elseif x.kind == "quest" and x.inLog then x.rank = 2
    elseif x.kind == "dungeon" then x.rank = 4
    else x.rank = 3 end
  end
  table.sort(list, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end return a.gain > b.gain end)
  table.sort(soon, function(a, b)
    local la, lb = a.g.lvl or 0, b.g.lvl or 0
    if la ~= lb then return la < lb end
    return a.d > b.d
  end)
  list.st = st
  cache, cacheT, soonCache = list, now, soon
  return list, soon, st
end
function RG.GearErrandsReset() cache = nil end

-- The card under the header in the Gear Guide view: the first errand
function RG.GearFocus()
  local list = RG.GearErrands()
  local e = list[1]
  if not e then return nil end
  local nx = list[2]
  local where = e.wp and e.wp[4] or nil
  return { verb = e.verb, title = e.title, line = e.sub, prog = gainText(e.gain), wp = e.wp, where = where and tostring(where) or nil,
    why = "Gear Guide: " .. (#e.items == 1 and ("your " .. slotName(e.items[1].slot)) or (#e.items .. " slots")) .. ", " .. gainText(e.gain) .. ".",
    next = nx and (nx.verb .. " " .. plain(nx.title)) or nil, act = e.act, actTip = e.actTip }
end

-- ---------------------------------------------------------------------------
-- The Gear Guide view (Tracker.lua calls this when the menu is on Gear Guide)
-- h: Tracker.lua's own pieces { item, section, gap, isTarget, arrow }
-- ---------------------------------------------------------------------------
local STRIP_ORDER = { 16, 17, 18, 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14 }
local function square(r, g, b) return "|TInterface\\Buttons\\WHITE8X8:10:10:0:0:8:8:0:8:0:8:" .. r .. ":" .. g .. ":" .. b .. "|t" end
function RG.GearTrackerView(n, y, h)
  local item, section, gap = h.item, h.section, h.gap
  local isTarget, ARROW = h.isTarget or function() return false end, h.arrow or ""
  local list, soon, st = RG.GearErrands()
  -- Auction House listings a day old or more, while one errand is a buy there
  local hasAH = false
  for _, e in ipairs(list) do if e.ah then hasAH = true end end
  local age = hasAH and ahAge() or nil
  if age and age > DAY and not ahOpen() then
    local wp = nearestAH()
    n = n + 1
    y = item(n, y, AMBER .. "Auction House gear seen " .. agoText(age) .. "|r" .. GREY .. "  ·  scan it there|r", { single = true, wp = wp,
      tip = "The upgrades to buy come from your last full Auction House scan. Open the Auction House and Waypath+ scans it again." .. (wp and ("\n\n" .. GOLD .. "Click:|r arrow to " .. tostring(wp[4])) or "") })
  end
  local total = 0
  for _, e in ipairs(list) do total = total + e.gain end
  n = n + 1; y = section(n, y, "To do", nil, GREY .. #list .. "|r" .. (total > 0.5 and ("  " .. GREEN .. gainText(total) .. "|r") or ""))
  if #list == 0 then
    n = n + 1
    y = item(n, y, GREY .. "Nothing to get right now: every slot has the best you can get at your level.|r", { onClick = openGear,
      tip = "Quests, dungeons, crafts, vendors, your bags and bank" .. ((RG.db and RG.db.ahGear and next(RG.db.ahGear)) and " and the Auction House" or "") .. " were all checked.\n\n" .. GOLD .. "Click:|r the Gear Guide page" })
  end
  local SHOWN = 6
  for i = 1, math.min(SHOWN, #list) do
    local e = list[i]
    local first = GOLD .. e.verb .. "|r  " .. e.title
    local second = e.sub .. (e.status and (GREY .. "  ·  |r" .. ((e.status == "here" or e.status == "now") and GREEN or GREY) .. e.status .. "|r") or "")
    n = n + 1
    y = item(n, y, (isTarget(e.wp) and ARROW or "") .. first .. "\n" .. GREY .. second .. "|r",
      { indent = 22, step = { n = i, state = i == 1 and "cur" or "todo" }, band = i == 1, right = GREEN .. gainText(e.gain) .. "|r",
        wp = (not e.act) and e.wp or nil, tip = e.tip,
        onClick = e.act or ((not e.wp) and openGear) or nil, onRightClick = openGear })
  end
  if #list > SHOWN then
    n = n + 1
    y = item(n, y, GREY .. "+" .. (#list - SHOWN) .. " more on the Gear Guide page|r", { single = true, indent = 22, onClick = openGear,
      tip = "Every slot's best upgrade, with every source for it.\n\n" .. GOLD .. "Click:|r the Gear Guide page" })
  end
  y = gap(y)
  -- upgrades a level or three away
  if #soon > 0 then
    local lo, hi = soon[1].g.lvl or 0, soon[#soon].g.lvl or 0
    n = n + 1; y = section(n, y, "Soon", nil, GREY .. "level" .. (lo == hi and (" " .. lo) or ("s " .. lo .. "-" .. hi)) .. "|r")
    for i = 1, math.min(4, #soon) do
      local u = soon[i]
      local nm = itemText(u.g)
      n = n + 1
      y = item(n, y, nm, { single = true, indent = 8, right = AMBER .. (u.g.lvl or "?") .. "  " .. gainText(u.d) .. "|r",
        tip = nm .. "  " .. AMBER .. gainText(u.d) .. "|r\n" .. GREY .. slotName(u.slot) .. ", from level " .. tostring(u.g.lvl) .. "  ·  " .. (RG.GearSourceText and RG.GearSourceText(u.g) or "") .. "|r\n\n" ..
          GOLD .. "Click:|r where to get it\n" .. GOLD .. "Right-click:|r the Gear Guide page",
        onClick = function() if RG.ShowItemSource then RG.ShowItemSource(u.g) end end, onRightClick = openGear })
    end
    y = gap(y)
  end
  -- your slots at a glance: a square each (green: an upgrade now, amber: one at a later level, plain: at its best)
  if st and st.slots and #st.slots > 0 then
    local by = {}
    for _, e in ipairs(st.slots) do by[e.slot] = e end
    local sq, tl = {}, {}
    for _, slot in ipairs(STRIP_ORDER) do
      local e = by[slot]
      if e then
        local nx = e.next
        if nx and nx.soon then sq[#sq + 1] = square(125, 201, 138)
        elseif nx then sq[#sq + 1] = square(224, 168, 78)
        else sq[#sq + 1] = square(74, 56, 24) end
        local worn = e.link and wornName(e.link)
        tl[#tl + 1] = (nx and nx.soon and GREEN or (nx and AMBER or GREY)) .. slotName(slot) .. "|r" .. GREY .. ": " .. (worn or "empty") ..
          (nx and ("  ›  " .. ((itemText(nx.g))) .. GREY .. " " .. gainText(nx.d) .. (nx.soon and "" or (" at " .. tostring(nx.g.lvl)))) or "") .. "|r"
      end
    end
    n = n + 1; y = section(n, y, "Slots", nil, GREY .. st.atBest .. " of " .. st.total .. " at their best|r")
    n = n + 1
    y = item(n, y, table.concat(sq, " "), { single = true, indent = 8,
      tip = table.concat(tl, "\n") .. "\n\n" .. GOLD .. "Click:|r the Gear Guide page", onClick = openGear })
    y = gap(y)
  end
  return n, y
end

-- ---------------------------------------------------------------------------
-- On the other views: an upgrade in your bags, the Auction House, a town ahead (Tracker.lua, under the card)
-- ---------------------------------------------------------------------------
-- the Auction House upgrades from the last scan (listed ones), best first
local function ahUpgrades()
  local out = {}
  for _, e in ipairs((RG.GearErrands())) do
    if e.kind == "ah" then for _, u in ipairs(e.items) do out[#out + 1] = u end end
  end
  table.sort(out, function(a, b) return a.d > b.d end)
  return out
end
-- a town with an Auction House of your faction: you're in it, or one of the plan's next stops is. auctioneer, "here" or
-- "ahead"
local townCache, townT = nil, -99
local function townAhead()
  local now = GetTime and GetTime() or 0
  if now - townT < 5 then return townCache and townCache[1], townCache and townCache[2] end
  townT = now
  townCache = nil
  local mine = myAuctioneers()
  for _, a in ipairs(mine) do
    local d = yardsTo(a)
    if d and d < 300 then townCache = { a, "here" } break end
  end
  if not townCache and RG.GuidePlan then
    local ok, gp = pcall(RG.GuidePlan)
    local stops = ok and gp and gp.stops or {}
    for i = 1, math.min(5, #stops) do
      local sw = stops[i].wp
      if sw then
        for _, a in ipairs(mine) do
          local d = yardsBetween(sw, a)
          if d and d < 300 then townCache = { a, "ahead" } break end
        end
      end
      if townCache then break end
    end
  end
  return townCache and townCache[1], townCache and townCache[2]
end
local SKIP_VIEWS = { gear = true, prof = true, dungeon = true, raid = true }
function RG.GearTrackerTop(n, y, view, h)
  if SKIP_VIEWS[view] or not RG.db then return n, y end
  local item, section, gap = h.item, h.section, h.gap
  local isTarget, ARROW = h.isTarget or function() return false end, h.arrow or ""
  local list = RG.GearErrands()
  local drew = false
  -- 1. an upgrade in your bags: a click puts it on, a right-click says not now
  local shown = 0
  for _, e in ipairs(list) do
    if e.kind == "equip" and shown < 2 then
      local u = e.items[1]
      if not dismissed(u.g, u.slot) then
        shown = shown + 1
        local nm = itemText(u.g)
        n = n + 1
        y = item(n, y, UP_ICON .. " " .. nm .. "  " .. GREEN .. gainText(u.d) .. "|r" .. GREY .. "  " .. slotName(u.slot) .. "|r", { single = true, indent = 4,
          right = GOLD .. "Equip|r",
          tip = nm .. "  " .. GREEN .. gainText(u.d) .. "|r" .. GREY .. " for your " .. slotName(u.slot) .. ", " .. (u.worn and ("over " .. (wornName(u.worn) or "your item")) or "an empty slot") .. ". It's in your bags.|r\n\n" ..
            GOLD .. "Click:|r put it on\n" .. GOLD .. "Right-click:|r not now",
          onClick = function() RG.GearEquip(u.g, u.slot) end, onRightClick = function() dismiss(u.g, u.slot) end })
        drew = true
      end
    end
  end
  -- 2. at the Auction House: the gear it has for you (a click searches for it)
  local ups = ahUpgrades()
  if ahOpen() and #ups > 0 then
    local age = ahAge()
    n = n + 1; y = section(n, y, "Gear here for you", nil, GREY .. (age and ("scanned " .. agoText(age)) or "") .. "|r")
    for i = 1, math.min(4, #ups) do
      local u = ups[i]
      local nm = itemText(u.g)
      local price = (u.g.live == "ah" and u.g.price and money(u.g.price)) or nil
      n = n + 1
      y = item(n, y, nm .. "  " .. GREEN .. gainText(u.d) .. "|r" .. GREY .. "  " .. slotName(u.slot) .. "|r", { single = true, indent = 8,
        right = price and (GOLD .. price .. "|r") or (GREY .. "none listed|r"),
        tip = nm .. "  " .. GREEN .. gainText(u.d) .. "|r" .. GREY .. " for your " .. slotName(u.slot) .. (price and (", " .. price .. " in your last scan") or ": none in your last scan") .. ".|r\n\n" .. GOLD .. "Click:|r search the Auction House for it",
        onClick = function() if RG.AHSearchItem then RG.AHSearchItem(u.g.id) end end })
    end
    drew = true
  elseif #ups > 0 and (view == "guide" or view == "zone" or view == "log") then
    -- 3. a town with an Auction House: you're in it, or the route gets there in a few stops
    local listed = {}
    for _, u in ipairs(ups) do if u.g.live == "ah" then listed[#listed + 1] = u end end
    local a, how = townAhead()
    if a and #listed > 0 then
      local cost, parts, tl = 0, {}, {}
      for i, u in ipairs(listed) do
        if u.g.price then cost = cost + u.g.price end
        if i <= 2 then parts[#parts + 1] = (itemText(u.g)) .. " " .. GREEN .. gainText(u.d) .. "|r" end
        tl[#tl + 1] = (itemText(u.g)) .. "  " .. GREEN .. gainText(u.d) .. "|r" .. GREY .. "  " .. slotName(u.slot) .. (u.g.price and money(u.g.price) and ("  ·  " .. money(u.g.price)) or "") .. "|r"
      end
      local wp = ahWp(a)
      local town = townOf(a)
      n = n + 1
      y = item(n, y, (isTarget(wp) and ARROW or "") .. GOLD .. town .. " Auction House:|r " .. table.concat(parts, GREY .. ", |r") .. (#listed > 2 and (GREY .. " +" .. (#listed - 2) .. "|r") or ""),
        { single = true, indent = 4, wp = wp, right = money(cost) and (GOLD .. money(cost) .. "|r") or nil,
          tip = GOLD .. (how == "here" and "You're in " or "Your route goes through ") .. town .. ".|r Upgrades listed in your last Auction House scan" ..
            (ahAge() and (" (" .. agoText(ahAge()) .. ")") or "") .. ":\n" .. table.concat(tl, "\n") .. "\n\n" .. GOLD .. "Click:|r arrow on / off\n" .. GOLD .. "Right-click:|r the Gear Guide page",
          onRightClick = openGear })
      drew = true
    end
  end
  if drew then y = gap(y) end
  return n, y
end

-- ---------------------------------------------------------------------------
-- How many of your upgrades a dungeon drops (the ordered guide's recommended dungeons)
-- ---------------------------------------------------------------------------
local dunCache, dunT = {}, -99
function RG.GearDungeonCount(zone)
  local now = GetTime and GetTime() or 0
  if now - dunT > 10 then dunCache, dunT = {}, now end
  local c = dunCache[zone]
  if c == nil then
    local ok, drops = pcall(RG.DungeonDrops or function() return {} end, zone, 99)
    c = ok and drops and #drops or 0
    dunCache[zone] = c
  end
  return c
end

-- the tracker shows a fresh pick once your gear, bags or level change
do
  local f = CreateFrame("Frame")
  for _, ev in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED" }) do pcall(f.RegisterEvent, f, ev) end
  f:SetScript("OnEvent", function(_, ev)
    cache, townT = nil, -99
    if ev == "AUCTION_HOUSE_SHOW" or ev == "AUCTION_HOUSE_CLOSED" then
      if C_Timer then C_Timer.After(0.2, function() if RG.RefreshTracker then RG.RefreshTracker() end end) end
    end
  end)
end
