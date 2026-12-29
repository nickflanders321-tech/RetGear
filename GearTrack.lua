-- Waypath+ gear on the tracker (the Gear redesign canvas, options A, B and C):
--   * the Gear Guide view (the tracker's menu): each slot's best upgrade you can get now, one line a slot, weapons first
--     and then head to toe (Current Gear's order is the character sheet's; the tracker's is its own). The first is the card under the header (StepView.lua): the
--     item's icon (point at it for the item), where to get it and what it costs, and Skip. A skipped slot waits until
--     something changes: you level up, you put on something else there, or a better piece turns up for it. Then the
--     upgrades a level or three away, and your slots as a row of labelled boxes (green: an upgrade now, amber: one at a
--     later level, dark: at its best).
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
local GAIN, COST = "|cff7dc98a", "|cffe9c46a"
local CHANCE = "|cffd9ccb3"   -- a boss's drop chance, on a row's right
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
  local plain = name or RG.ItemName(g.id) or g.name or ("item " .. tostring(g.id))
  -- (BiS: in wowsims/forever's best-in-slot set for your main spec)
  local bis = RG.IsBis and (RG.IsBis(g) or (g.id and RG.BisEntry and RG.BisEntry(g.id))) and (GOLD .. " BiS|r") or ""
  return qcol(q) .. plain .. "|r" .. bis, plain, q
end
local function gainText(d) return string.format("+%.0f", d or 0) end
-- a piece's gain in green, or (your own pick, or a piece of what the tracker goes for, that isn't a gain) what it is
local function gainBit(u)
  if (u.d or 0) > 0.5 then return "|cff7dc98a" .. gainText(u.d) .. "|r" end
  return u.tag and ("|cff8fd3e3" .. u.tag:lower() .. "|r") or ""
end
local function plain(t) return ((t or ""):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function money(c)
  if not (c and c > 0) then return nil end
  if RG.MoneyShort then return RG.MoneyShort(c) end
  return RG.Money and RG.Money(c) or nil
end
local function wornName(link)
  if not link then return nil end
  return RG.ItemName(link) or link:match("%[(.-)%]")
end
-- (the Gear Guide's page is the panel of Gear > Current Gear: opened on the slot, when one is given. A click handler
-- passes its frame, which is no slot.)
local function openGear(slot)
  if RG.ShowGearSlot then RG.ShowGearSlot(slot) elseif RG.ShowTab then RG.ShowTab("gear") end
end
-- the page of what the tracker goes for (GearGoals.lua): Current Gear, Gear Sets (Pre-raid BiS or one of your sets)
-- or Tier Sets; slot: the one to pick there
local function goalKey() return RG.GearGoalKey and RG.GearGoalKey() or "now" end
local function openGoalPage(slot)
  local key = goalKey()
  if key == "now" then openGear(slot) return end
  if key:match("^tier:") then
    local s = RG.UIState
    if s then s.tierSet, s.tierView, s.tierOpen = nil, nil, nil; s.tierWant = key:match("^tier:(.+)$") end
    if RG.ShowTab then RG.ShowTab("tiers") end
    return
  end
  if RG.ShowBestInSlot then RG.ShowBestInSlot((key == "pre" or key == "raid") and key or tonumber(key:match("^set:(%d+)$")), slot) end
end
RG.GearOpenGoalPage = openGoalPage
local function itemIcon(id)
  if not id then return 134400 end
  local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if instant then
    local ok, _, _, _, _, icon = pcall(instant, id)
    if ok and icon then return icon end
  end
  return 134400
end

-- Your slots in the Gear Guide's order: weapons, then head to toe, rings, trinkets (the Current Gear tab, the tracker's
-- list and its row of boxes all follow it)
local SLOT_ORDER = { 16, 17, 18, 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14 }
local SLOT_POS = {}
for i, s in ipairs(SLOT_ORDER) do SLOT_POS[s] = i end
RG.GEAR_SLOT_ORDER = SLOT_ORDER
local NAME = { [1] = "Head", [2] = "Neck", [3] = "Shoulder", [15] = "Back", [5] = "Chest", [9] = "Wrist", [10] = "Hands", [6] = "Waist",
  [7] = "Legs", [8] = "Feet", [11] = "Ring", [12] = "Ring", [13] = "Trinket", [14] = "Trinket", [17] = "Off Hand" }
local ABBR = { [1] = "He", [2] = "Nk", [3] = "Sh", [15] = "Bk", [5] = "Ch", [9] = "Wr", [10] = "Hd", [6] = "Ws", [7] = "Lg", [8] = "Ft",
  [11] = "R1", [12] = "R2", [13] = "T1", [14] = "T2", [17] = "OH" }
local function guideSlot(slot) return RG.GuideSlotFor and RG.GuideSlotFor(slot) end
-- what a slot is called: the weapon slot by what you wield there, the ranged slot by what your class puts in it
local function slotName(slot)
  if NAME[slot] then return NAME[slot] end
  if slot == 16 then return guideSlot(16) == "2H" and "Two-hand" or "Main Hand" end
  if slot == 18 then
    if guideSlot(18) == "Relic" then return "Relic" end
    return RG.WEAPON_MODEL == "caster" and "Wand" or "Ranged"
  end
  return (RG.SLOT_NAMES and RG.SLOT_NAMES[slot]) or ""
end
local function slotAbbr(slot)
  if ABBR[slot] then return ABBR[slot] end
  if slot == 16 then return guideSlot(16) == "2H" and "2H" or "MH" end
  if slot == 18 then
    if guideSlot(18) == "Relic" then return "Rl" end
    return RG.WEAPON_MODEL == "caster" and "Wd" or "Rg"
  end
  return "?"
end
local function slotFull(slot)
  if slot == 11 or slot == 13 then return slotName(slot) .. " 1" end
  if slot == 12 or slot == 14 then return slotName(slot) .. " 2" end
  return slotName(slot)
end
RG.GearSlotName = slotFull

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
RG.YardsTo, RG.YardsBetween = yardsTo, yardsBetween   -- (ProfStart.lua measures the same way)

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
RG.GearNearestAH = nearestAH
-- the town an auctioneer (or a waypoint) stands in (its map's name: Orgrimmar, Booty Bay's zone...)
local function townOf(a)
  local info = a and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(a[1])
  return info and info.name or "town"
end
-- is the Auction House window open?
local function ahOpen()
  return (AuctionHouseFrame and AuctionHouseFrame:IsShown()) or (AuctionFrame and AuctionFrame:IsShown()) or false
end
-- how old the newest Auction House gear listing is (seconds), from the last full scan
local ahNewest, ahNewestAt, ahStore
local function ahAge()
  -- (the newest time kept for 30 seconds: every tracker draw walked every listing of the scan)
  local store = RG.db and RG.db.ahGear
  local now = GetTime and GetTime() or 0
  if ahStore ~= store or not ahNewestAt or now - ahNewestAt > 30 or now < ahNewestAt then
    local newest
    for _, a in pairs(store or {}) do
      if type(a) == "table" and a.t and (not newest or a.t > newest) then newest = a.t end
    end
    ahNewest, ahNewestAt, ahStore = newest or false, now, store
  end
  return ahNewest and (time() - ahNewest) or nil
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
-- Skip: the card's Skip button (or a right-click on the card) puts a slot's upgrade aside until something changes: you
-- level up, you put on something else in that slot, or a better piece than the skipped one turns up for it. Per
-- character (RG.db.gearSkip[slot] = { id, d, lvl, worn }); Unskip on the card, or a click on the slot's box, brings it
-- back.
-- ---------------------------------------------------------------------------
local cache, cacheT = nil, -99
local soonCache
local cacheKey, cacheKeep, cacheQuests = nil, 3, nil
local function skipRec(slot) return RG.db and RG.db.gearSkip and RG.db.gearSkip[slot] end
-- does the skip still hold? (cleared once you've levelled or changed that slot)
local function skipStands(slot)
  local s = skipRec(slot)
  if not s then return false end
  local worn = GetInventoryItemLink("player", slot) or false
  if s.lvl ~= (UnitLevel("player") or 1) or s.worn ~= worn then
    RG.db.gearSkip[slot] = nil
    if RG.db.gearSkipLast == slot then RG.db.gearSkipLast = nil end
    return false
  end
  return true
end
-- ...and for this pick: a better piece than the one skipped speaks up again (a skip made while going for something
-- else, below, holds there only)
local function skipHolds(slot, nx)
  if not skipStands(slot) then return false end
  local s = skipRec(slot)
  if s.goal then return false end
  if nx and nx.d and nx.d > (s.d or 0) + 0.5 then return false end
  return true
end
-- going for Pre-raid, a tier set or one of your sets: a skip holds for that goal and that piece
local function goalSkipHolds(slot, id, key)
  if not skipStands(slot) then return false end
  local s = skipRec(slot)
  return s.goal == key and s.id == id
end
local function afterSkip()
  cache = nil
  if RG.RefreshTracker then RG.RefreshTracker() end
  if RG.RefreshUI then RG.RefreshUI() end
end
function RG.GearSkip(slot)
  local key = goalKey()
  if key ~= "now" then
    for _, e in ipairs((RG.GearErrands())) do
      if e.slot == slot then
        RG.db.gearSkip = RG.db.gearSkip or {}
        RG.db.gearSkip[slot] = { id = e.target, d = 0, lvl = UnitLevel("player") or 1, worn = GetInventoryItemLink("player", slot) or false, t = time(), goal = key }
        RG.db.gearSkipLast = slot
        if RG.Notify then RG.Notify("Skipped: " .. plain(e.name or "") .. " (your " .. slotFull(slot) .. "), until you level up or change that slot") end
        break
      end
    end
    afterSkip()
    return
  end
  local ok, st = pcall(RG.GearStatus)
  for _, e in ipairs(ok and st and st.slots or {}) do
    if e.slot == slot and e.next then
      RG.db.gearSkip = RG.db.gearSkip or {}
      RG.db.gearSkip[slot] = { id = e.next.g.id, d = e.next.d, lvl = UnitLevel("player") or 1, worn = e.link or false, t = time() }
      RG.db.gearSkipLast = slot
      if RG.Notify then
        RG.Notify("Skipped: " .. plain((itemText(e.next.g))) .. " (your " .. slotFull(slot) .. "), until you level up, change that slot or a better piece turns up")
      end
      break
    end
  end
  afterSkip()
end
-- the card's Skip: the first slot on the list
function RG.GearSkipFocus()
  local e = (RG.GearErrands())[1]
  if e then RG.GearSkip(e.items[1].slot) end
end
function RG.GearUnskip(slot)
  if RG.db and RG.db.gearSkip then RG.db.gearSkip[slot] = nil end
  if RG.db and RG.db.gearSkipLast == slot then RG.db.gearSkipLast = nil end
  afterSkip()
end
-- what the card's Unskip would bring back: the last slot skipped, while its skip still stands (nil: nothing)
function RG.GearUndoableSkip()
  local slot = RG.db and RG.db.gearSkipLast
  if not (slot and skipStands(slot)) then return nil end
  local s = skipRec(slot)
  local name = s.id and RG.ItemName(s.id)
  return (name or "your upgrade") .. " (" .. slotFull(slot) .. ")"
end
function RG.GearUnskipLast()
  local slot = RG.db and RG.db.gearSkipLast
  if slot then RG.GearUnskip(slot) end
end
function RG.GearSkipped(slot) return skipStands(slot) end

-- ---------------------------------------------------------------------------
-- The errands: each slot's best upgrade you can get now, one a slot, in the slots' order
-- ---------------------------------------------------------------------------
-- kind: equip | bank | ah | craft | quest | dungeon | raid | token | rare | vendor | rep | other (and pick: a slot of
-- Pre-raid still to choose)
local function kindOf(g)
  if g.live == "bags" then return "equip" end
  if g.live == "bank" then return "bank" end
  if g.tk and RG.ItemCount and RG.ItemCount(g.tk, true) > 0 then return "token" end
  if g.how == "Raid" then return "raid" end
  if g.live == "ah" or g.how == "BoE" or g.how == "AH" then return "ah" end
  if g.live == "craft" or g.live == "altcraft" or g.how == "Crafted" or g.how == "Craft" then return "craft" end
  if g.how == "Quest" then return "quest" end
  if g.how == "Dungeon" or g.how == "Chest" then return "dungeon" end
  if g.how == "Rare mob" or g.how == "Drop" then return "rare" end
  if g.how == "Vendor" then return "vendor" end
  if g.how == "Reputation" then return "rep" end
  return "other"
end
local function questTitle(g) return ((g.src or ""):gsub("%s*%(.-%)$", "")) end
local function questPlace(qid, handIn)
  local d = qid and RG.QDATA and RG.QDATA[qid]
  local p = d and (handIn and d.e or d.s)
  if p and p[1] then return { p[1], p[2], p[3], p[4] } end
  return nil
end

-- How many times you've killed a piece's boss while going for it (the user's ask, 2026-12-13): RG.db.gearKills[item id]
-- [boss name] = kills, this character's. A kill counts for each piece on the Going for list that the boss drops (the
-- listener is under describe); a piece you have is let go, so going for it again starts at 0.
local function killsOf(id, who)
  local k = id and who and RG.db and RG.db.gearKills and RG.db.gearKills[id]
  return (k and k[who]) or 0
end
RG.GearKills = killsOf
local function killWord(n) return n .. (n == 1 and " kill" or " kills") end

-- the line under the item and the tooltip, from what an errand says (GearChain.lua rewrites a quest chain's errands
-- and has them made again)
local function finish(e)
  e.how = e.how or e.place
  -- the line under the item, short: what to do and where, and what it costs
  e.line = GREY .. e.verb .. "  ·  " .. e.place .. "|r" .. (e.cost and (GREY .. "  ·  |r" .. COST .. e.cost .. "|r") or "")
  -- a boss's piece (e.drops): the tracker's row names the place and the boss, with the chance on its right
  local dr = e.drops and e.drops[1]
  e.rowLine, e.chanceText, e.killText = nil, nil, nil
  if dr then
    e.rowLine = GREY .. tostring(dr.place) .. "  ·  " .. tostring(dr.who) .. "|r"
    local ch = RG.TierChance and RG.TierChance(dr.chance)
    e.chanceText = ch and (CHANCE .. ch .. "|r") or nil
    -- (and how many times you've killed the boss while going for it: under the chance)
    local k = killsOf(e.id, dr.who)
    e.killText = k > 0 and (GREY .. killWord(k) .. "|r") or nil
  end
  -- (a quest's line names the quest to do now; the card says what to do for it: GearChain.lua's e.step. An event's own
  -- words say what to do: "Ysida Freed")
  local s = e.step
  e.cardLine = s and (GREY .. ((s.verb == "Do") and "" or (s.verb .. "  ·  ")) .. tostring(s.what) .. "|r") or nil
  -- the tooltip: the piece, its slot and what it replaces, what to do in full, and what a click does
  e.tip = e.name .. (((e.gain or 0) > 0.5) and ("  " .. GAIN .. gainText(e.gain) .. "|r") or "") .. (e.tag and ("  " .. e.tagColor .. e.tag .. "|r") or "") .. "\n" ..
    GREY .. e.slotName .. ", " .. e.replaces .. "|r\n" ..
    GOLD .. (e.tipVerb or e.verb) .. "|r  " .. e.how .. (e.cost and (GREY .. "  ·  |r" .. e.cost .. (e.extra == "materials" and (GREY .. " (materials)|r") or "")) or "") ..
    (e.chanceText and (GREY .. "  ·  |r" .. e.chanceText .. GREY .. " drop|r") or "") ..
    (e.killText and (GREY .. "  ·  |r" .. e.killText) or "") ..
    ((e.extra and e.extra ~= "materials") and (GREY .. "  ·  " .. e.extra .. "|r") or "") ..
    (e.more and ("\n" .. e.more) or "") .. "\n\n" ..
    (e.act and (GOLD .. "Click:|r " .. (e.actTip or "do it") .. "\n") or (e.wp and (GOLD .. "Click:|r arrow on / off\n") or (GOLD .. "Click:|r " .. e.page .. "\n"))) ..
    GOLD .. "Right-click:|r " .. e.page
end
RG.GearErrandFinish = finish

-- fill in what an errand says: name (the item); verb and place (the line under it, short: what to do and where); how
-- (the same, in full: the giver, the boss, the zone, for the tooltips); cost; extra (one more thing to know); status
-- (now, here, group); wp; act (what a click does); tip
local TEAL = "|cff8fd3e3"
-- Who drops a dungeon's or a raid's piece, and how often (RG.TierWhere, RaidTiers.lua: the gear list's boss first, then
-- any other that has it; the chance is the dungeon page's, Classic's): { { who, place, chance, display, npc }, ... },
-- or nil when no one is named (a chest, "Several bosses" still count: they're who the list says).
local function dropsOf(g)
  if not (g and g.id and RG.TierWhere) then return nil end
  local ok, where = pcall(RG.TierWhere, g.id, g.how and g or nil)
  if not ok or type(where) ~= "table" then return nil end
  local out = {}
  for _, p in ipairs(where.places or {}) do
    if (p.kind == "dungeon" or p.kind == "raid" or p.kind == "token") and p.who and p.who ~= "" and p.who ~= p.place then
      local b = p.dungeon and p.boss and RG.DungeonBosses and RG.DungeonBosses(p.dungeon)[p.boss]
      out[#out + 1] = { who = tostring(p.who), place = tostring(p.place), chance = p.chance, display = p.display,
        npc = (b and b.c and b.c > 0) and b.c or nil, level = b and b.l or nil }
    end
  end
  return #out > 0 and out or nil
end
local function describe(e)
  local u = e.items[1]
  local g = u.g
  -- your pick, said on the line and the card (GearGoals.lua); the page a click opens when there's nothing else to do
  if e.mine then e.tag, e.tagColor = (e.goal == "set") and "YOUR SET" or "YOUR PICK", TEAL end
  local key = goalKey()
  e.page = (key == "now" and "the Current Gear tab") or (key:match("^tier:") and "the Tier Sets tab") or "the Gear Sets tab"
  -- a slot of Pre-raid still to choose: the off hand, next to a one-hander you picked
  if e.kind == "pick" then
    e.slotName = slotFull(e.slot)
    e.plainName = "Choose your " .. e.slotName:lower()
    e.name = GREY .. e.plainName .. "|r"
    e.verb, e.place = "Pick", "Gear Sets"
    e.how = "your main hand is a one-hander: pick what goes with it on the Gear Sets tab"
    e.icon, e.replaces, e.id, e.link = "Interface\\Icons\\INV_Misc_QuestionMark", "", nil, nil
    e.act, e.actTip, e.actLabel = function() openGoalPage(e.slot) end, "pick one on the Gear Sets tab", "Choose"
    e.line = GREY .. "Pick  ·  Gear Sets|r"
    e.tip = e.name .. "\n" .. GREY .. "Your main hand pick is one-handed, so your off hand needs a pick too.|r\n\n" .. GOLD .. "Click:|r the Gear Sets tab"
    return
  end
  e.name, e.plainName, e.quality = itemText(g)
  e.slot, e.slotName = u.slot, slotFull(u.slot)
  -- (going for something: the weapon slot is named after the piece you go for, not the one you hold)
  if e.goal and u.slot == 16 and RG.GoalSlotName then e.slotName = RG.GoalSlotName(16, g.id) end
  e.wornName = u.worn and (wornName(u.worn) or "your item") or nil
  e.replaces = e.wornName and ("replaces " .. e.wornName) or "fills an empty slot"
  e.id = g.id
  e.link = g.link or (g.id and select(2, RG.ItemInfo(g.id))) or nil
  e.icon = itemIcon(g.id)
  e.status, e.cost, e.extra, e.more, e.step, e.tipVerb, e.drops = nil, nil, nil, nil, nil, nil, nil
  local k = e.kind
  local zone = (g.zone and g.zone ~= "") and g.zone or nil
  if k == "equip" then
    e.verb, e.place, e.status = "Equip", "in your bags", "now"
    e.act, e.actTip, e.actLabel = function() RG.GearEquip(g, u.slot) end, "put it on", "Equip now"
  elseif k == "bank" then
    e.verb, e.place, e.how = "Bank", "in your bank", "take it out of your bank and put it on"
  elseif k == "ah" then
    e.wp = nearestAH()
    e.verb, e.place = "Buy", "Auction House"
    e.how = "Auction House" .. (e.wp and (", " .. townOf(e.wp)) or "")
    e.cost = money((g.live == "ah" and g.price) or (RG.Price and RG.Price(g.id)) or nil)
    if g.live ~= "ah" then e.extra = "not in your last scan" end
    e.ah = true
  elseif k == "craft" then
    local st = RG.CraftState and RG.CraftState(g)
    if g.live == "altcraft" then
      e.verb, e.place, e.how = "Ask", "your " .. tostring(g.crafter or "alt"), "your " .. tostring(g.crafter or "alt") .. " can make it"
    elseif st == "learn" then
      e.verb, e.place = "Learn", (g.prof and (g.prof .. " recipe") or "the recipe")
      e.how = "the recipe first" .. (g.prof and (", " .. g.prof .. (g.sk and (" " .. g.sk) or "")) or "")
    elseif st == "buy" then
      e.verb, e.place, e.how = "Buy", "Auction House", "Auction House (crafted)"
      e.wp = nearestAH()
      e.cost = money(RG.Price and RG.Price(g.id) or nil)
    else
      e.verb, e.place, e.how = "Make", g.prof or "your profession", "you can make it" .. (g.prof and (", " .. g.prof) or "")
      if g.price and money(g.price) then e.cost = money(g.price); e.extra = "materials" end
    end
  elseif k == "quest" then
    local title = questTitle(g)
    -- (the quest as WoW Forever's own data has it: Tier 0.5's hand-ins were made again under new IDs, GearChain.lua)
    local qid = (RG.GearQuestId and RG.GearQuestId(g)) or g.q
    e.qid = qid
    local inLog = false
    if RG.InLog then local ok, r = pcall(RG.InLog, title, qid); inLog = ok and r or false end
    e.inLog = inLog
    e.place = title
    local open = inLog or not qid or not RG.QuestPrereqsMet or RG.QuestPrereqsMet(qid)
    if inLog then
      e.verb, e.how = "Quest", title .. ", in your log"
      e.wp = questPlace(qid, true)
    else
      e.wp = open and questPlace(qid, false) or nil
      local giver = e.wp and e.wp[4] or (g.src or ""):match("%((.-)%)")
      e.verb = open and "Pick up" or "Chain"
      e.how = title .. ((open and giver) and (", " .. tostring(giver)) or "")
      if not open then e.extra = "after an earlier quest" end
    end
    -- (the line names the quest to do now: this one, or the one before it you can take; Tier 0.5's chain numbered. What
    -- to do for it is the card's line and the tooltip's, and the arrow goes there: GearChain.lua)
    if RG.GearQuestStep then pcall(RG.GearQuestStep, e, qid, inLog, open) end
  elseif k == "dungeon" then
    e.verb, e.place, e.status = "Run", tostring(g.zone), "group"
    e.how = tostring(g.zone) .. ((g.src and g.src ~= "" and g.src ~= g.zone) and (", " .. g.src) or "")
    e.wp = RG.WAYPOINTS and RG.WAYPOINTS.dungeons and RG.WAYPOINTS.dungeons[g.zone] or nil
    e.drops = dropsOf(g)
    local more = {}
    local sp, s = RG.GearSpecPiecesIn(g.zone)
    if s and #sp > 0 then more[#more + 1] = PINK .. #sp .. " for your " .. tostring(s.name) .. " set too|r" end
    local dq = RG.DUNGEON_QUESTS and RG.DUNGEON_QUESTS[g.zone]
    local qn = dq and dq.quests and #dq.quests or 0
    if qn > 0 then more[#more + 1] = GREY .. qn .. (qn == 1 and " quest" or " quests") .. " to pick up first|r" end
    e.more = #more > 0 and table.concat(more, "\n") or nil
  elseif k == "raid" then
    local boss, tok = g.src, nil
    if RG.RaidBossOf then boss, tok = RG.RaidBossOf(g.src) end
    e.verb, e.status = "Raid", "group"
    e.place = tostring(g.zone or "a raid") .. ((boss and boss ~= "") and ("  ·  " .. boss) or "")
    e.how = tostring(boss or "?") .. (tok and (" (its token, " .. tok .. ")") or "") .. ", " .. tostring(g.zone or "a raid")
    e.wp = RG.WAYPOINTS and RG.WAYPOINTS.dungeons and g.zone and RG.WAYPOINTS.dungeons[g.zone] or nil
    e.drops = dropsOf(g)
  elseif k == "token" then
    local where = RG.TierWhere and select(2, pcall(RG.TierWhere, g.id, g))
    local t = type(where) == "table" and where.turnin or nil
    e.verb, e.place = "Hand in", t and tostring(t.npc) or "its token"
    e.how = t and (tostring(t.npc) .. ((t.where and t.where ~= "") and (", " .. t.where) or "") .. ": its token is in your bags") or "its token is in your bags"
    e.wp, e.status = t and t.wp or nil, "now"
  elseif k == "rare" then
    e.verb, e.place = "Kill", tostring(g.src)
    e.how = tostring(g.src) .. (zone and (", " .. zone) or "")
    e.extra = "not always up"
    e.wp = RG.WaypointForText and RG.WaypointForText(g.src or "") or nil
  elseif k == "vendor" or k == "rep" then
    e.verb, e.place = "Buy", tostring(g.src)
    e.how = tostring(g.src) .. (zone and (", " .. zone) or "")
    if k == "vendor" and g.real and g.real > 0 then e.cost = g.real .. " Reals" end
    e.wp = RG.WaypointForText and RG.WaypointForText(g.src or "") or nil
  else
    e.verb = "Get"
    e.how = RG.GearSourceText and RG.GearSourceText(g) or tostring(g.src or "")
    e.place = tostring(g.src or e.how)
    -- (an item you picked that the gear lists don't have)
    if e.place == "" then
      local ix = RG.IndexWhere and RG.IndexWhere(g.id)
      e.place, e.how = ix or "not in Waypath+'s lists", ix or "Where it comes from isn't known"
    end
  end
  finish(e)
end

--- What getting a piece takes, in the tracker's own words, for the Gear tab's pages (Current Gear's tiles and the
--- upgrades in its panel say "Buy · Auction House · 12g" as the tracker's line does): the errand it would be, described
--- { verb, place, how, cost, extra, wp, act, actLabel, line, ... }, or nil. slot: the slot it's for; d: its gain.
function RG.GearDescribe(g, slot, d)
  if not (g and g.id) then return nil end
  local e = { kind = kindOf(g), items = { { g = g, d = d or 0, slot = slot, worn = GetInventoryItemLink("player", slot) } }, gain = d or 0, slot = slot }
  if not pcall(describe, e) then return nil end
  return e
end

-- Going for Pre-raid, a tier set or one of your sets (GearGoals.lua): a line for each of its slots you don't wear its
-- piece in yet, in the slots' order. A slot it leaves empty gets nothing.
local function copyEntry(g)
  local c = {}
  for k, v in pairs(g or {}) do c[k] = v end
  return c
end
-- (a piece you have, worn, in your bags or in your bank, is done: putting it on isn't a step, the user's ask 2026-12-06)
local function goalErrands(goal)
  local list = {}
  for _, slot in ipairs(SLOT_ORDER) do
    local t = goal.targets[slot]
    if t and not t.have then
      local g = copyEntry(t.g)
      g.id, g.link = t.id, nil
      g.slot = g.slot or (RG.GoalListSlot and RG.GoalListSlot(slot))
      local ok, d = pcall(RG.GuideDelta, g, (slot >= 11 and slot <= 14) and slot or nil)
      d = (ok and d) or 0
      local u = { g = g, d = d, slot = slot, worn = GetInventoryItemLink("player", slot) }
      if not goalSkipHolds(slot, t.id, goal.key) then
        if t.mine and goal.kind ~= "tier" then u.tag = (goal.kind == "set") and "YOUR SET" or "YOUR PICK" end
        list[#list + 1] = { kind = kindOf(g), items = { u }, gain = d, slot = slot, mine = t.mine and goal.kind ~= "tier", goal = goal.kind, target = t.id }
      end
    elseif not t and goal.open and goal.open[slot] == "open" then
      list[#list + 1] = { kind = "pick", items = { { g = {}, d = 0, slot = slot } }, gain = 0, slot = slot, goal = goal.kind }
    end
  end
  return list
end

-- What the errands were made from, besides what resets them outright (a new item in your bags, a goal or a pick:
-- RG.GearErrandsReset): the guide's state (the quest log, level, gear, zone, a skip: RG.StateGen), the slots' status,
-- how far along the quests they show are (RG.QuestNow noted which: a count moving doesn't move RG.StateGen) and where you
-- are, to 200 yards (the nearest of a quest's spots, the nearest auction house).
local function errandsKey(st)
  local parts = { tostring(RG.StateGen and RG.StateGen() or 0), tostring(st) }
  local c, x, y
  if RG.PlayerWorld then c, x, y = RG.PlayerWorld() end
  parts[#parts + 1] = (c and x and y) and (tostring(c) .. "/" .. math.floor(x / 200) .. "/" .. math.floor(y / 200)) or "-"
  local QL = C_QuestLog
  if cacheQuests and QL and QL.GetQuestObjectives then
    for _, id in ipairs(cacheQuests) do
      local n = QL.IsComplete and QL.IsComplete(id) and "c" or ""
      for _, o in ipairs(QL.GetQuestObjectives(id) or {}) do n = n .. "." .. tostring(o.numFulfilled or (o.finished and 1 or 0)) end
      parts[#parts + 1] = n
    end
  end
  return table.concat(parts, ":")
end
-- The errands (one a slot, in the slots' order), the upgrades a little above your level (in the same order), and the
-- status they come from. Kept until what they were made from changes (errandsKey), and a minute at most (3 seconds
-- while an item's data is still on its way). They were made again every 3 seconds whatever happened: going for Tier 0.5,
-- that's the whole chain planned again, 20-85 ms in the game every 3 seconds (StutterAlert, 2026-12-06).
function RG.GearErrands()
  if RG.GearBagCheck then RG.GearBagCheck() end   -- (a new item in your bags: GearSources.lua)
  local now = GetTime and GetTime() or 0
  if cache and now - cacheT < cacheKeep and now >= cacheT then
    local okS, st = pcall(RG.GearStatus)
    if okS and st == cache.st and errandsKey(st) == cacheKey then return cache, soonCache, cache.st end
  end
  local asked = {}
  if RG.QuestNowWatch then RG.QuestNowWatch(asked) end
  local list, soon = {}, {}
  local okG, goal = pcall(RG.GearGoalInfo or function() return nil end)
  goal = (okG and goal) or { key = "now", kind = "now", name = "Upgrades now", line = "Upgrades now" }
  local okS, st = pcall(RG.GearStatus)
  if not (okS and st) then st = nil end
  if goal.kind ~= "now" then
    list = goalErrands(goal)
  else
    for _, e in ipairs(st and st.slots or {}) do
      local nx = e.next
      if nx and nx.g and nx.d then
        local u = { g = nx.g, d = nx.d, slot = e.slot, worn = e.link }
        if nx.soon then
          if nx.pick then u.tag = "YOUR PICK" end
          if not skipHolds(e.slot, nx) then list[#list + 1] = { kind = kindOf(nx.g), items = { u }, gain = u.d, slot = e.slot, mine = nx.pick, target = nx.g.id } end
        else
          soon[#soon + 1] = u
        end
      end
    end
  end
  list.goal = goal
  for _, x in ipairs(list) do
    local ok, err = pcall(describe, x)
    if not ok then
      x.verb, x.how, x.name, x.line, x.slotName = "Get", "", (itemText(x.items[1].g)), "", slotFull(x.slot)
      if RG.RecordError then RG.RecordError("GearErrands: " .. tostring(err)) end
    end
  end
  local function pos(s) return SLOT_POS[s] or 99 end
  table.sort(list, function(a, b) return pos(a.slot) < pos(b.slot) end)
  table.sort(soon, function(a, b) return pos(a.slot) < pos(b.slot) end)
  -- (going for Tier 0.5: its pieces in the order its quest chain hands them out, GearChain.lua)
  if goal.kind == "tier" and RG.GearChainArrange then
    local ok, err = pcall(RG.GearChainArrange, list, goal)
    if not ok and RG.RecordError then RG.RecordError("GearChainArrange: " .. tostring(err)) end
  end
  -- (an upgrade in your bags isn't a step: putting it on is no errand, the user's ask 2026-12-06. It waits in list.equip
  -- for the line on the other views that puts it on with a click, and its slot's box)
  local keep, equip = {}, {}
  for _, x in ipairs(list) do if x.kind == "equip" then equip[#equip + 1] = x else keep[#keep + 1] = x end end
  if #equip > 0 then
    for i = #list, 1, -1 do list[i] = nil end
    for i, x in ipairs(keep) do list[i] = x end
  end
  -- (the piece you clicked on the list goes first: the card and the boss follow it, the user's ask 2026-12-10. Kept per
  -- goal until that piece is no longer on the list)
  local fr = RG.db and RG.db.gearFirst and RG.db.gearFirst[goal.key or "now"]
  if fr then
    for i, x in ipairs(list) do
      -- (not one of the chain's: its quests are the list, and the one you're on is always the step)
      if x.slot == fr.slot and x.target == fr.id and not x.chainNow then
        if i > 1 then table.remove(list, i); table.insert(list, 1, x) end
        break
      end
    end
  end
  list.equip = equip
  list.st = st
  if RG.QuestNowWatch then RG.QuestNowWatch(nil) end
  -- (the quests whose counts it showed, in a steady order; an item whose data hadn't come yet: asked again soon)
  cacheQuests = {}
  for id in pairs(asked) do cacheQuests[#cacheQuests + 1] = id end
  table.sort(cacheQuests)
  local loading = false
  for _, x in ipairs(list) do
    local g = x.items and x.items[1] and x.items[1].g
    if g and g.id and not x.link then loading = true break end
  end
  cache, cacheT, soonCache = list, now, soon
  cacheKey, cacheKeep = errandsKey(st), loading and 3 or 60
  return list, soon, st
end
function RG.GearErrandsReset() cache = nil end

-- A boss down: a kill for each piece on the Going for list that it drops (RG.GearKills). The game's encounter events
-- name the boss; one that isn't an encounter (a dungeon's rare: Skul, Stonespine) is read from its corpse after the
-- fight, as the Field Guide does (the combat log is closed to add-ons). A boss counts once a minute: the game sends both
-- ENCOUNTER_END and BOSS_KILL, and its corpse is still there afterwards.
do
  local lastKill, credited = {}, {}
  local function safe(fn, ...) local ok, v = pcall(fn, ...); if ok and v ~= nil and not (RG.IsSecret and RG.IsSecret(v)) then return v end end
  local function wanted()
    local ok, list = pcall(RG.GearErrands)
    return (ok and type(list) == "table") and list or {}
  end
  local function bossDown(list, name, npc)
    if not RG.db then return end
    -- (a piece you have now is let go: going for it again starts at 0)
    local kills = RG.db.gearKills
    if kills then for id in pairs(kills) do if RG.ItemCount(id, true) > 0 then kills[id] = nil end end end
    local key = type(name) == "string" and name:lower() or nil
    local who
    for _, e in ipairs(list) do
      for _, d in ipairs(e.drops or {}) do
        if (key and d.who:lower() == key) or (npc and d.npc == npc) then who = d.who end
      end
    end
    local now = GetTime and GetTime() or 0
    if not who or (lastKill[who] and now - lastKill[who] < 60) then return end
    lastKill[who] = now
    kills = kills or {}
    RG.db.gearKills = kills
    local seen = {}
    for _, e in ipairs(list) do
      for _, d in ipairs(e.drops or {}) do
        if e.id and d.who == who and not seen[e.id] then
          seen[e.id] = true
          local k = kills[e.id] or {}
          kills[e.id] = k
          k[who] = (k[who] or 0) + 1
        end
      end
    end
    if RG.RefreshTracker then RG.RefreshTracker() elseif RG.Touch then RG.Touch() end
  end
  RG.GearBossDown = function(name, npc) bossDown(wanted(), name, npc) end
  -- after a fight: a boss the list wants, dead, and yours (not tapped by someone else)
  local UNITS = { "target", "focus", "mouseover", "boss1", "boss2", "boss3", "boss4", "boss5" }
  for i = 1, 40 do UNITS[#UNITS + 1] = "nameplate" .. i end
  local function sweep()
    local list = wanted()
    local npcs
    for _, e in ipairs(list) do
      for _, d in ipairs(e.drops or {}) do if d.npc then npcs = npcs or {}; npcs[d.npc] = true end end
    end
    if not npcs then return end
    for _, u in ipairs(UNITS) do
      local g = UnitGUID and safe(UnitGUID, u)
      if type(g) == "string" and not credited[g] then
        local kind, _, _, _, _, id = strsplit("-", g)
        id = tonumber(id)
        if kind == "Creature" and id and npcs[id] and safe(UnitIsDead, u) == true and safe(UnitIsTapDenied, u) == false then
          credited[g] = true
          bossDown(list, nil, id)
        end
      end
    end
  end
  local f = CreateFrame("Frame")
  for _, ev in ipairs({ "ENCOUNTER_END", "BOSS_KILL", "PLAYER_REGEN_ENABLED" }) do pcall(f.RegisterEvent, f, ev) end
  local function onEvent(_, event, _, encounter, _, _, success)
    if RG.CardsOnly and RG.CardsOnly() then return end
    if event == "PLAYER_REGEN_ENABLED" then pcall(sweep) return end
    if event == "ENCOUNTER_END" and success ~= 1 and success ~= true then return end
    pcall(RG.GearBossDown, encounter)
  end
  f:SetScript("OnEvent", RG.PerfWrap and RG.PerfWrap("gearKills", onEvent) or onEvent)
end
--- Make an errand on the To do list the step: it goes first, and the card (and its boss) follow it.
function RG.GearMakeFirst(e)
  if not (e and e.slot and RG.db) then return end
  local goal = (RG.GearErrands()).goal
  RG.db.gearFirst = RG.db.gearFirst or {}
  RG.db.gearFirst[(goal and goal.key) or "now"] = { slot = e.slot, id = e.target }
  cache = nil
  if RG.RefreshTracker then RG.RefreshTracker() end
end
-- a row that isn't the step: its click makes it the step (its own click, the arrow or Equip, is the step's)
local function laterTip(e, page)
  local tip = e.tip or e.name or ""
  local cut = tip:find("\n\n" .. GOLD .. "Click:", 1, true)
  if cut then tip = tip:sub(1, cut - 1) end
  return tip .. "\n\n" .. GOLD .. "Click:|r make this the step\n" .. GOLD .. "Right-click:|r " .. tostring(page)
end

-- The card under the header in the Gear Guide view: the first errand (StepView.lua draws it)
function RG.GearFocus()
  local list = RG.GearErrands()
  local e = list[1]
  if not e then return nil end
  -- (a quest chain's piece: the card's label is where you are in the chain, its line what to do for the quest the
  -- errand's line names, under it what the chain's hand-in wants or which quest gives the piece, GearChain.lua)
  -- (Tier 0.5's chain: the card is the quest's; only the pieces this very quest gives are named on it, all of them)
  local chain, givesText = list.chain and e.chainNow or nil, nil
  if chain and e.step and e.step.gives then
    local t = {}
    local gives = list.chain.rows[1].gives or {}
    -- (more than one: their names alone, the card's line has no room for the slots too; the list under it has them)
    for _, g in ipairs(gives) do t[#t + 1] = tostring(g.name) .. (#gives == 1 and ("  |cff9a8a6a" .. tostring(g.slotName) .. "|r") or "") end
    givesText = table.concat(t, ", ")
  end
  return { chain = chain, givesText = givesText, verb = e.chip or e.verb, slot = e.slotName, slotID = e.slot, name = e.name, plainName = e.plainName, quality = e.quality, icon = e.icon,
    link = e.link, id = e.id, how = e.how, line = e.cardLine or e.line, cost = e.cost, extra = e.extra, more = e.more, replaces = e.replaces, note = e.note,
    gain = (not chain and (e.gain or 0) > 0.5) and gainText(e.gain) or nil, tag = e.tag, tagColor = e.tagColor, page = e.page,
    status = e.status, wp = e.wp, where = e.wp and e.wp[4] and tostring(e.wp[4]) or nil, act = e.act, actTip = e.actTip, actLabel = e.actLabel,
    kind = e.kind, quest = e.step and e.step.now, gives = e.step and e.step.gives, drops = e.drops }
end
-- what the tracker goes for, and how far along it is (Tracker.lua's line under the header)
function RG.GearGoalNow()
  local list = RG.GearErrands()
  return list.goal or { kind = "now", line = "Upgrades now" }, list
end

-- ---------------------------------------------------------------------------
-- Your slots at a glance: a box each, labelled, in the slots' order (on the tracker's list, under "Slots")
-- ---------------------------------------------------------------------------
-- (fill, edge, label colours; green: an upgrade you can get now, amber: one at a later level, dark: at its best, dim
-- brass: skipped, faint: empty, with nothing for it yet)
-- Going for something (GearGoals.lua): solid green with a green tick, you have its piece (worn, bags or bank) (bis is also a slot at its best in slot on
-- Upgrades now); brown, to get; blue-green, your own pick to get; amber, a slot still to pick; faint and unlabelled,
-- a slot the goal leaves alone.
local BOX = {
  now = { { 0.102, 0.165, 0.086 }, { 0.49, 0.788, 0.541 }, { 0.812, 0.914, 0.827 } },
  soon = { { 0.165, 0.114, 0.063 }, { 0.878, 0.659, 0.306 }, { 0.941, 0.839, 0.659 } },
  best = { { 0.102, 0.071, 0.043 }, { 0.29, 0.22, 0.11 }, { 0.604, 0.541, 0.416 } },
  skip = { { 0.11, 0.08, 0.045 }, { 0.54, 0.416, 0.18 }, { 0.79, 0.65, 0.29 } },
  empty = { { 0.059, 0.043, 0.027 }, { 0.2, 0.15, 0.08 }, { 0.42, 0.37, 0.28 } },
  -- (done: filled green, so it stands out from the outlined boxes still to get; the user's ask, 2026-12-04)
  bis = { { 0.165, 0.38, 0.2 }, { 0.55, 0.88, 0.6 }, { 1, 1, 1 } },
  todo = { { 0.086, 0.059, 0.039 }, { 0.42, 0.32, 0.149 }, { 0.851, 0.8, 0.702 } },
  mine = { { 0.059, 0.102, 0.114 }, { 0.247, 0.498, 0.569 }, { 0.749, 0.91, 0.945 } },
  open = { { 0.165, 0.114, 0.063 }, { 0.878, 0.659, 0.306 }, { 0.941, 0.839, 0.659 } },
  off = { { 0.047, 0.035, 0.024 }, { 0.15, 0.115, 0.07 }, { 0.36, 0.31, 0.23 } },
}
local STRIP_COLS, BOX_H, BOX_GAP = 9, 20, 4
local strip
local function stripFrame()
  local tr = _G.WaypathTracker
  if not (tr and tr.body) then return nil end
  if not strip then
    strip = CreateFrame("Frame", nil, tr.body)
    strip.boxes = {}
  end
  return strip
end
-- a box's tooltip and click, from what it shows (b.info)
local function boxEnter(self)
  local i = self.info
  if not i then return end
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  local col = BOX[i.state][3]
  GameTooltip:AddLine(i.name, col[1], col[2], col[3])
  GameTooltip:AddLine("Wearing: " .. (i.worn or "nothing"), 0.8, 0.8, 0.8, true)
  if i.goal then
    -- (going for Pre-raid, a tier set or one of your sets)
    if i.state == "bis" then
      GameTooltip:AddLine("Done: " .. ((i.have == "bags" and "it's in your bags: ") or (i.have == "bank" and "it's in your bank: ") or "you wear ") .. (i.next or "its piece") .. ".", 1, 1, 1, true)
    elseif i.state == "off" then GameTooltip:AddLine(i.goal .. " leaves this slot alone: nothing is suggested for it.", 0.8, 0.8, 0.8, true)
    elseif i.state == "open" then GameTooltip:AddLine("Your main hand pick is one-handed: pick an off hand to go with it on the Gear Sets tab.", 1, 1, 1, true)
    elseif i.state == "skip" then
      GameTooltip:AddLine("Skipped: " .. (i.next or "its piece"), 1, 1, 1, true)
      GameTooltip:AddLine("It comes back when you level up or put on something else here.", 0.8, 0.8, 0.8, true)
    else
      GameTooltip:AddLine((i.state == "mine" and "Your pick: " or "To get: ") .. (i.next or "?"), 1, 1, 1, true)
      if i.line then GameTooltip:AddLine(i.line, 0.8, 0.8, 0.8, true) end
    end
    GameTooltip:AddLine(" ")
    local click = (i.state == "skip" and "bring it back") or (i.act and i.actTip) or (i.wp and "arrow on / off") or i.page
    GameTooltip:AddLine(GOLD .. "Click:|r " .. tostring(click) .. "  ·  " .. GOLD .. "Right-click:|r " .. tostring(i.page), 1, 1, 1, true)
    GameTooltip:Show()
    return
  end
  if i.state == "bis" then
    GameTooltip:AddLine("Best in slot: you wear it, so nothing more is suggested for it.", 1, 1, 1, true)
  elseif i.state == "now" then
    GameTooltip:AddLine("Upgrade now: " .. i.next .. "  " .. GAIN .. i.gain .. "|r", 1, 1, 1, true)
    if i.line then GameTooltip:AddLine(i.line, 0.8, 0.8, 0.8, true) end
  elseif i.state == "soon" then
    GameTooltip:AddLine("Next upgrade at level " .. tostring(i.lvl) .. ": " .. i.next .. "  " .. AMBER .. i.gain .. "|r", 1, 1, 1, true)
    if i.line then GameTooltip:AddLine(i.line, 0.8, 0.8, 0.8, true) end
  elseif i.state == "skip" then
    GameTooltip:AddLine("Skipped: " .. i.next .. "  " .. GAIN .. i.gain .. "|r", 1, 1, 1, true)
    GameTooltip:AddLine("It comes back when you level up, put on something else here, or a better piece turns up.", 0.8, 0.8, 0.8, true)
  elseif i.state == "empty" then
    GameTooltip:AddLine("Nothing found for it at your level yet.", 0.8, 0.8, 0.8, true)
  else
    GameTooltip:AddLine("At its best: nothing you can get at your level beats it.", 0.8, 0.8, 0.8, true)
  end
  GameTooltip:AddLine(" ")
  local click = (i.state == "skip" and "bring it back") or (i.state == "now" and (i.actTip or (i.wp and "arrow on / off") or "the Current Gear tab"))
    or (i.state == "soon" and "where to get it") or "the Current Gear tab"
  GameTooltip:AddLine(GOLD .. "Click:|r " .. click .. (i.state ~= "best" and i.state ~= "empty" and ("  ·  " .. GOLD .. "Right-click:|r the Current Gear tab") or ""), 1, 1, 1, true)
  GameTooltip:Show()
end
local function boxClick(self, button)
  local i = self.info
  if not i then return end
  if i.goal then
    if button == "RightButton" then openGoalPage(i.slot) return end
    if i.state == "skip" then RG.GearUnskip(i.slot)
    elseif i.act then i.act()
    elseif i.wp and RG.ArrowTo then RG.ArrowTo(i.wp)
    else openGoalPage(i.slot) end
    return
  end
  if button == "RightButton" then openGear(i.slot) return end
  if i.state == "skip" then RG.GearUnskip(i.slot)
  elseif i.state == "now" and i.act then i.act()
  elseif i.state == "now" and i.wp and RG.ArrowTo then RG.ArrowTo(i.wp)
  elseif i.state == "soon" and i.g and RG.ShowItemSource then RG.ShowItemSource(i.g)
  else openGear(i.slot) end
end
local function stripBox(i)
  local b = strip.boxes[i]
  if b then return b end
  b = CreateFrame("Button", nil, strip)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.label = b:CreateFontString(nil, "OVERLAY"); b.label:SetPoint("CENTER", 0, 0); b.label:SetJustifyH("CENTER")
  RG.Font(b.label, "semibold", 9.5)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetPoint("TOPLEFT", 1, -1); b.hl:SetPoint("BOTTOMRIGHT", -1, 1); b.hl:SetColorTexture(1, 1, 1, 0.1)
  -- (a tick in the corner of a slot that's done)
  b.tickBg = b:CreateTexture(nil, "OVERLAY", nil, 1); b.tickBg:SetSize(13, 13); b.tickBg:SetPoint("TOPRIGHT", 5, 5)
  b.tickBg:SetTexture("Interface\\AddOns\\Waypath\\Media\\Disc"); b.tickBg:SetVertexColor(0.05, 0.12, 0.06, 1); b.tickBg:Hide()
  b.tick = b:CreateTexture(nil, "OVERLAY", nil, 2); b.tick:SetSize(11, 11); b.tick:SetPoint("CENTER", b.tickBg, "CENTER", 0, 0)
  b.tick:SetTexture("Interface\\AddOns\\Waypath\\Media\\Check"); b.tick:SetVertexColor(0.49, 0.95, 0.56, 1); b.tick:Hide()
  b:SetScript("OnEnter", boxEnter)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnClick", boxClick)
  strip.boxes[i] = b
  return b
end
-- the boxes at y on the tracker's list (the strip is part of the list, not a row of it: the tracker's next refresh hides
-- it unless the Gear Guide view draws it again). Returns where it ends.
local function drawStrip(y, cells)
  local f = stripFrame()
  if not f then return y end
  local tr = _G.WaypathTracker
  local width = (tr.body:GetWidth() or 276)
  local cols = STRIP_COLS
  local bw = math.floor((width - (cols - 1) * BOX_GAP) / cols)
  local rowsN = math.ceil(#cells / cols)
  local h = rowsN * BOX_H + (rowsN - 1) * BOX_GAP
  f:ClearAllPoints(); f:SetPoint("TOPLEFT", tr.body, "TOPLEFT", 0, -y); f:SetSize(width, h)
  for k, c in ipairs(cells) do
    local b = stripBox(k)
    local col, row = (k - 1) % cols, math.floor((k - 1) / cols)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", col * (bw + BOX_GAP), -row * (BOX_H + BOX_GAP)); b:SetSize(bw, BOX_H)
    local look = BOX[c.state] or BOX.best
    if RG.TFramed then RG.TFramed(b, look[1], look[2]) end
    b.label:SetText(c.abbr); b.label:SetTextColor(look[3][1], look[3][2], look[3][3])
    b.tick:SetShown(c.state == "bis"); b.tickBg:SetShown(c.state == "bis")
    b.info = c
    b:Show()
  end
  for k = #cells + 1, #strip.boxes do strip.boxes[k]:Hide(); strip.boxes[k].info = nil end
  f:Show()
  return y + h
end
-- (the boxes, for the harness's checks)
function RG.GearStripBoxes() return strip and strip:IsShown() and strip.boxes or {} end

-- ---------------------------------------------------------------------------
-- The Gear Guide view (Tracker.lua calls this when the menu is on Gear Guide)
-- h: Tracker.lua's own pieces { item, section, gap, isTarget, arrow }
-- ---------------------------------------------------------------------------
-- (every piece to get is a row: the tracker's list scrolls once it is taller than its cap, TrackerExtras.lua)
-- Going for Pre-raid, a tier set or one of your sets: its pieces still to get, then every slot as a box (done, to get,
-- your pick, or left alone)
-- (a slot's box says in its tooltip what its row says: a boss's piece, the place, the boss and the chance)
local function boxLine(er) return (er.rowLine and (er.rowLine .. (er.chanceText and ("  " .. er.chanceText) or "") .. (er.killText and (GREY .. "  ·  |r" .. er.killText) or ""))) or er.line end
-- what a row has on its right under the slot: a boss's piece, the chance and how many times you've killed the boss
-- for it (one line each); else whether it can be done now
local function rowUnder(e)
  if e.rowLine then return (e.chanceText and ("\n" .. e.chanceText) or "") .. (e.killText and ("\n" .. e.killText) or "") end
  return e.status and (GREY .. " · " .. (e.status == "now" and GREEN or GREY) .. e.status .. "|r") or ""
end
-- Going for Tier 0.5: its chain's quests in order, the one you're on first, each with the set's pieces it gives under it
-- (the user, 2026-12-28: a row a piece looked as if the piece came from the quest you're on). The next CHAIN_ROWS, and the
-- next one that gives a piece; the rest behind a line that opens them. A click on any is the arrow to the step you're at.
local CHAIN_ROWS = 6
local function chainView(n, y, h, list, page, pageName)
  local item, section, gap = h.item, h.section, h.gap
  local ch = list.chain
  local rows, all = ch.rows, RG.db and RG.db.gearChainAll
  n = n + 1; y = section(n, y, "Quests", nil, GREY .. #rows .. " left|r")
  local giver
  for i, r in ipairs(rows) do if r.gives and not giver then giver = i end end
  local shows = {}
  for i = 1, #rows do if all or i <= CHAIN_ROWS or i == giver then shows[#shows + 1] = i end end
  local hidden = #rows - #shows
  if hidden == 1 then shows, hidden = {}, 0; for i = 1, #rows do shows[i] = i end end   -- (it takes the line's own place)
  -- (another piece's row was made the step: a click on the quest you're on makes it the step again)
  local away = list[1] and not list[1].chainNow
  local wp = ch.now and ch.now.wp
  for _, i in ipairs(shows) do
    local r = rows[i]
    local cur = i == 1 and not away
    local text = (i == 1 and (h.isTarget and h.isTarget(wp)) and (h.arrow or "") or "") .. r.name
    for _, g in ipairs(r.gives or {}) do text = text .. "\n" .. tostring(g.name) .. "  " .. GREY .. tostring(g.slotName) .. "|r" end
    local back = i == 1 and away and function()
      if RG.db.gearFirst and list.goal then RG.db.gearFirst[list.goal.key or "now"] = nil end
      cache = nil
      if wp and RG.Follow then RG.Follow(wp) end
      if RG.RefreshTracker then RG.RefreshTracker() end
    end or nil
    n = n + 1
    y = item(n, y, text, { indent = 22, step = { n = r.i, state = cur and "cur" or "todo" }, band = cur, wp = (not back) and wp or nil,
      onClick = back or ((not wp) and page) or nil, onRightClick = page,
      tip = r.tip .. "\n\n" .. GOLD .. "Click:|r " .. (wp and (i == 1 and "arrow on / off" or "arrow to the step you're at") or pageName) .. "\n" .. GOLD .. "Right-click:|r " .. pageName })
  end
  if hidden > 0 or (all and #rows > CHAIN_ROWS + 1) then
    n = n + 1
    y = item(n, y, GREY .. (hidden > 0 and ("+" .. hidden .. " more quests") or "Show fewer") .. "|r", { single = true, indent = 22, noArrow = true,
      onClick = function() RG.db.gearChainAll = (hidden > 0) or nil; if RG.RefreshTracker then RG.RefreshTracker() end end })
  end
  return n, gap(y)
end
local function goalView(n, y, h, list)
  local item, section, gap = h.item, h.section, h.gap
  local isTarget, ARROW = h.isTarget or function() return false end, h.arrow or ""
  local goal = list.goal
  local pageName = (goal.kind == "tier") and "the Tier Sets tab" or "the Gear Sets tab"
  local function page() openGoalPage() end
  local rest = 0
  for _, e in ipairs(list) do if not (list.chain and e.chainNow) then rest = rest + 1 end end
  if list.chain then n, y = chainView(n, y, h, list, page, pageName) end
  if rest > 0 or not list.chain then n = n + 1; y = section(n, y, "To do", nil, GREY .. rest .. "|r") end
  if #list == 0 then
    local skipped = 0
    for slot, t in pairs(goal.targets) do if not t.have and goalSkipHolds(slot, t.id, goal.key) then skipped = skipped + 1 end end
    local text
    if goal.total == 0 then text = (goal.kind == "set") and ("Nothing in " .. goal.name .. " yet: pick its pieces on the Gear Sets tab.") or "Nothing to go for here yet."
    elseif skipped > 0 then text = "Nothing else to get: you skipped " .. skipped .. (skipped == 1 and " slot." or " slots.")
    else text = "Done: you have every piece of " .. goal.name .. "." end
    n = n + 1
    y = item(n, y, GREY .. text .. "|r", { onClick = page, tip = text .. "\n\n" .. GOLD .. "Click:|r " .. pageName })
  end
  local shownAt = 0
  for i = 1, #list do
    local e = list[i]
    if not (list.chain and e.chainNow) then
    shownAt = shownAt + 1
    -- (a boss's piece: the boss on its line and the chance under the slot, where "group" was; the user's pick, 2026-12-10)
    local right = ((goal.kind == "pre" and e.tag) and (e.tagColor .. "your pick|r") or (GREY .. tostring(e.slotName) .. "|r")) ..
      rowUnder(e)
    n = n + 1
    y = item(n, y, (isTarget(e.wp) and ARROW or "") .. e.name .. "\n" .. (e.rowLine or e.line),
      { indent = 22, step = { n = shownAt, state = i == 1 and "cur" or "todo" }, band = i == 1, right = right,
        wp = (i == 1 and not e.act) and e.wp or nil, tip = (i == 1) and e.tip or laterTip(e, e.page or pageName),
        onClick = (i > 1 and function() RG.GearMakeFirst(e) end) or e.act or ((not e.wp) and page) or nil, onRightClick = page })
    end
  end
  y = gap(y)
  -- every slot as a box
  local errOf = {}
  for _, e in ipairs(list) do errOf[e.slot] = e end
  local cells, count = {}, { bis = 0, skip = 0, off = 0, open = 0, rest = 0 }
  for _, slot in ipairs(SLOT_ORDER) do
    local t = goal.targets[slot]
    local state, nm
    if t then
      nm = RG.ItemName(t.id) or (t.g and t.g.name) or ("item " .. t.id)
      if t.have then state = "bis"
      elseif goalSkipHolds(slot, t.id, goal.key) then state = "skip"
      elseif t.mine and goal.kind == "pre" then state = "mine"
      else state = "todo" end
    elseif goal.open and goal.open[slot] == "open" then state = "open"
    else state = "off" end
    if count[state] then count[state] = count[state] + 1 else count.rest = count.rest + 1 end
    local er = errOf[slot]
    local abbr = slotAbbr(slot)
    if slot == 16 and t then abbr = (RG.GoalIsTwoHand and RG.GoalIsTwoHand(t.id)) and "2H" or "MH" end
    local worn = GetInventoryItemLink("player", slot)
    -- (a piece in your bags is done: a click on its box still puts it on)
    local act, actTip = er and er.act or nil, er and er.actTip or nil
    if t and t.have == "bags" then
      local id = t.id
      act, actTip = function() RG.GearEquip({ id = id, link = select(2, RG.ItemInfo(id)) }, slot) end, "put it on"
    end
    cells[#cells + 1] = { slot = slot, state = state, abbr = abbr, name = slotFull(slot), worn = worn and wornName(worn) or nil, next = nm, have = t and t.have or nil,
      line = er and boxLine(er) or nil,
      act = act, actTip = actTip, wp = er and er.wp or nil, goal = goal.name, page = pageName }
  end
  local parts = { GREEN .. count.bis .. " done|r" }
  if count.rest > 0 then parts[#parts + 1] = GREY .. count.rest .. " to get|r" end
  if count.open > 0 then parts[#parts + 1] = AMBER .. count.open .. " to pick|r" end
  if count.skip > 0 then parts[#parts + 1] = GREY .. count.skip .. " skipped|r" end
  if count.off > 0 then parts[#parts + 1] = GREY .. count.off .. " not in it|r" end
  n = n + 1; y = section(n, y, "Slots", nil, table.concat(parts, GREY .. " · |r"))
  y = drawStrip(y, cells) + 6
  y = gap(y)
  return n, y
end
function RG.GearTrackerView(n, y, h)
  local item, section, gap = h.item, h.section, h.gap
  local isTarget, ARROW = h.isTarget or function() return false end, h.arrow or ""
  local list, soon, st = RG.GearErrands()
  if list.goal and list.goal.kind ~= "now" then return goalView(n, y, h, list) end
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
    -- (the slots you skipped wait under Slots: their boxes say so, and a click brings one back)
    local skipped = 0
    for _, e in ipairs(st and st.slots or {}) do
      if e.next and e.next.soon and skipHolds(e.slot, e.next) then skipped = skipped + 1 end
    end
    n = n + 1
    y = item(n, y, GREY .. (skipped > 0 and ("Nothing else to get right now: you skipped " .. skipped .. (skipped == 1 and " slot." or " slots."))
      or "Nothing to get right now: every slot has the best you can get at your level.") .. "|r", { onClick = openGear,
      tip = "Quests, dungeons, crafts, vendors, your bags and bank" .. ((RG.db and RG.db.ahGear and next(RG.db.ahGear)) and " and the Auction House" or "") .. " were all checked." ..
        "\nA slot you skipped comes back when you level up, change it or a better piece turns up, or when you click its box under Slots.\n\n" .. GOLD .. "Click:|r the Current Gear tab" })
  end
  -- a line a slot: the item, then what to do and where (and what it costs); its gain on the right
  for i = 1, #list do
    local e = list[i]
    -- (your own pick leads its slot even when it isn't the biggest gain: it says so instead)
    local right = (((e.gain or 0) > 0.5 or not e.tag) and (GAIN .. gainText(e.gain) .. "|r") or (e.tagColor .. "your pick|r")) ..
      rowUnder(e)
    n = n + 1
    y = item(n, y, (isTarget(e.wp) and ARROW or "") .. e.name .. "\n" .. (e.rowLine or e.line),
      { indent = 22, step = { n = i, state = i == 1 and "cur" or "todo" }, band = i == 1, right = right,
        wp = (i == 1 and not e.act) and e.wp or nil, tip = (i == 1) and e.tip or laterTip(e, e.page or "the Current Gear tab"),
        onClick = (i > 1 and function() RG.GearMakeFirst(e) end) or e.act or ((not e.wp) and function() openGear(e.slot) end) or nil,
        onRightClick = function() openGear(e.slot) end })
  end
  y = gap(y)
  -- upgrades a level or three away (in the slots' order)
  if #soon > 0 then
    local lo, hi
    for _, u in ipairs(soon) do
      local l = u.g.lvl or 0
      lo, hi = math.min(lo or l, l), math.max(hi or l, l)
    end
    n = n + 1; y = section(n, y, "Soon", nil, GREY .. "level" .. (lo == hi and (" " .. lo) or ("s " .. lo .. "-" .. hi)) .. "|r")
    for i = 1, math.min(4, #soon) do
      local u = soon[i]
      local nm = itemText(u.g)
      n = n + 1
      y = item(n, y, nm, { single = true, indent = 8, right = AMBER .. (u.g.lvl or "?") .. " · " .. gainText(u.d) .. "|r",
        tip = nm .. "  " .. AMBER .. gainText(u.d) .. "|r\n" .. GREY .. slotFull(u.slot) .. ", from level " .. tostring(u.g.lvl) .. "  ·  " .. (RG.GearSourceText and RG.GearSourceText(u.g) or "") .. "|r\n\n" ..
          GOLD .. "Click:|r where to get it\n" .. GOLD .. "Right-click:|r the Current Gear tab",
        onClick = function() if RG.ShowItemSource then RG.ShowItemSource(u.g) end end, onRightClick = function() openGear(u.slot) end })
    end
    y = gap(y)
  end
  -- your slots at a glance: a labelled box each
  if st and st.slots and #st.slots > 0 then
    local by, errOf = {}, {}
    for _, e in ipairs(st.slots) do by[e.slot] = e end
    for _, e in ipairs(list) do errOf[e.slot] = e end
    for _, e in ipairs((RG.OnSecondSpec and RG.OnSecondSpec()) and {} or list.equip or {}) do errOf[e.slot] = e end
    local cells, count = {}, { now = 0, soon = 0, best = 0, skip = 0, empty = 0, bis = 0 }
    for _, slot in ipairs(SLOT_ORDER) do
      local e = by[slot]
      if e then
        local nx = e.next
        local state
        if nx and nx.soon and skipHolds(slot, nx) then state = "skip"
        elseif nx and nx.soon then state = "now"
        elseif nx then state = "soon"
        elseif e.bis then state = "bis"
        elseif e.best then state = "best"
        else state = "empty" end
        count[state] = count[state] + 1
        local er = errOf[slot]
        cells[#cells + 1] = { slot = slot, state = state, abbr = slotAbbr(slot), name = slotFull(slot), worn = e.link and wornName(e.link) or nil,
          next = nx and (itemText(nx.g)) or nil, gain = nx and gainText(nx.d) or nil, lvl = nx and nx.g.lvl or nil, g = nx and nx.g or nil,
          line = er and boxLine(er) or (nx and (GREY .. (RG.GearSourceText and RG.GearSourceText(nx.g) or "") .. "|r")) or nil,
          act = er and er.act or nil, actTip = er and er.actTip or nil, wp = er and er.wp or nil }
      end
    end
    -- (what the colours mean, in the colours)
    local parts = {}
    if count.now > 0 then parts[#parts + 1] = GAIN .. count.now .. " now|r" end
    if count.soon > 0 then parts[#parts + 1] = AMBER .. count.soon .. " later|r" end
    if count.skip > 0 then parts[#parts + 1] = GREY .. count.skip .. " skipped|r" end
    if count.bis > 0 then parts[#parts + 1] = GOLD .. count.bis .. " best in slot|r" end
    parts[#parts + 1] = GREY .. count.best .. " at best|r"
    n = n + 1; y = section(n, y, "Slots", nil, table.concat(parts, GREY .. " · |r"))
    y = drawStrip(y, cells) + 6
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
  -- (called on every refresh, before the view's own rows: the slot boxes go until the Gear Guide view draws them again)
  if strip then strip:Hide() end
  if SKIP_VIEWS[view] or not RG.db then return n, y end
  local item, section, gap = h.item, h.section, h.gap
  local isTarget, ARROW = h.isTarget or function() return false end, h.arrow or ""
  local list = RG.GearErrands()
  local drew = false
  -- 1. an upgrade in your bags: a click puts it on, a right-click says not now
  local shown = 0
  local inSecond = RG.OnSecondSpec and RG.OnSecondSpec()   -- (your 2nd spec's talents are up: the main gear in your bags is not for now)
  for _, e in ipairs(list.equip or {}) do
    if e.kind == "equip" and shown < 2 and not inSecond then
      local u = e.items[1]
      if not dismissed(u.g, u.slot) then
        shown = shown + 1
        local nm = itemText(u.g)
        n = n + 1
        y = item(n, y, UP_ICON .. " " .. nm .. "  " .. gainBit(u) .. GREY .. "  " .. slotFull(u.slot) .. "|r", { single = true, indent = 4,
          right = GOLD .. "Equip|r",
          tip = nm .. "  " .. gainBit(u) .. GREY .. " for your " .. slotFull(u.slot) .. ", " .. (u.worn and ("over " .. (wornName(u.worn) or "your item")) or "an empty slot") .. ". It's in your bags.|r\n\n" ..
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
      y = item(n, y, nm .. "  " .. gainBit(u) .. GREY .. "  " .. slotFull(u.slot) .. "|r", { single = true, indent = 8,
        right = price and (GOLD .. price .. "|r") or (GREY .. "none listed|r"),
        tip = nm .. "  " .. gainBit(u) .. GREY .. " for your " .. slotFull(u.slot) .. (price and (", " .. price .. " in your last scan") or ": none in your last scan") .. ".|r\n\n" .. GOLD .. "Click:|r search the Auction House for it",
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
        if i <= 2 then parts[#parts + 1] = (itemText(u.g)) .. " " .. gainBit(u) end
        tl[#tl + 1] = (itemText(u.g)) .. "  " .. gainBit(u) .. GREY .. "  " .. slotFull(u.slot) .. (u.g.price and money(u.g.price) and ("  ·  " .. money(u.g.price)) or "") .. "|r"
      end
      local wp = ahWp(a)
      local town = townOf(a)
      n = n + 1
      y = item(n, y, (isTarget(wp) and ARROW or "") .. GOLD .. town .. " Auction House:|r " .. table.concat(parts, GREY .. ", |r") .. (#listed > 2 and (GREY .. " +" .. (#listed - 2) .. "|r") or ""),
        { single = true, indent = 4, wp = wp, right = money(cost) and (GOLD .. money(cost) .. "|r") or nil,
          tip = GOLD .. (how == "here" and "You're in " or "Your route goes through ") .. town .. ".|r Upgrades listed in your last Auction House scan" ..
            (ahAge() and (" (" .. agoText(ahAge()) .. ")") or "") .. ":\n" .. table.concat(tl, "\n") .. "\n\n" .. GOLD .. "Click:|r arrow on / off\n" .. GOLD .. "Right-click:|r the Current Gear tab",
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
local dunCache, dunT, dunKey = {}, -99, nil
function RG.GearDungeonCount(zone)
  local now = GetTime and GetTime() or 0
  -- (kept until your gear, level or bags move, or a minute passes: it was worked out again every 10 seconds)
  local key = tostring(RG.StateGen and RG.StateGen() or 0) .. ":" .. tostring(RG.BagGen and RG.BagGen() or 0)
  if now - dunT > 60 or now < dunT or key ~= dunKey then dunCache, dunT, dunKey = {}, now, key end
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
    -- (your bags: only a new item changes the errands, and RG.GearBagCheck tells them)
    if ev == "BAG_UPDATE_DELAYED" then return end
    cache, townT = nil, -99
    if ev == "AUCTION_HOUSE_SHOW" or ev == "AUCTION_HOUSE_CLOSED" then
      if C_Timer then C_Timer.After(0.2, function() if RG.RefreshTracker then RG.RefreshTracker() end end) end
    end
  end)
end

-- ---------------------------------------------------------------------------
-- The tracker's "Going for:" line (Tracker.lua): what the Gear Guide works toward, your own sets too
-- ---------------------------------------------------------------------------
local DOT = "|TInterface\AddOns\Waypath\Media\Check:12:12:0:0:64:64:0:64:0:64:255:209:0|t  "
local RING = "|TInterface\AddOns\Waypath\Media\Check:12:12:0:0:64:64:0:2:0:2|t  "
function RG.TrackerGearMenu(anchor)
  if not (RG.ShowMenu and RG.GearGoalList) then return end
  local cur = goalKey()
  local e = { { "Go for which gear?", head = true } }
  -- (a new set of your own closes the Gear sets group, under Pre-raid BiS and the sets you have: your sets were a
  -- group of their own at the end, "Your goal sets", until the user's review of 2026-12-05)
  local function newSet()
    e[#e + 1] = { RING .. GOLD .. "+ New gear set|r", function() if RG.ShowBestInSlot then RG.ShowBestInSlot("new") end end }
  end
  local group
  for _, g in ipairs(RG.GearGoalList()) do
    if g.group and g.group ~= group then
      if group == "Gear sets" then newSet() end
      group = g.group
      e[#e + 1] = { g.group, head = true, gap = true }
    end
    local on, key = g.key == cur, g.key
    e[#e + 1] = { (on and DOT or RING) .. (on and GOLD or WHITE) .. g.name .. "|r", function() RG.SetGearGoal(key) end,
      right = g.right and (GREY .. g.right .. "|r") or nil }
  end
  if group == "Gear sets" then newSet() end
  RG.ShowMenu(e, nil, anchor)
end
