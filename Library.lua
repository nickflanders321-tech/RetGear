local _, RG = ...
-- The tracker's Misc mode (the menu at its top: Misc), and the library books, its first line: Friend of the Library's
-- four quests, 35 books found all over the world. The user's ask and picks, 2026-12-31 and 2027-01-01: the books by
-- trip, the five a side has no good way to left out, and the Ordered Guide doesn't mention them.
-- The mode follows one line at a time ("Going for" under the header): the books, or a quest line of Misc.lua's.
--
-- Each book lies somewhere to click, and is handed in with a quest of its own: 32 to your side's librarian, 8 to the
-- mage trainer beside them (QuestieDB's Forever data). Where the books are, and what you click: Wowhead's WoW Forever
-- guide to the library books (read 2026-12-31, "updated after books moved"), which agrees with QuestieDB's spots within
-- half a point but for the two with an `alt`, QuestieDB's spot. Secrets of the Dreamers has QuestieDB's: the guide gives
-- a spot on a map of the Wailing Caverns, which the game has none of.
-- The flight master by a book and the yards from it (a straight line) are worked out from FlightPaths.lua; none where
-- nothing's close, or a mountain's between.

local GOLD, GREY, GREEN = RG.COLORS.GOLD, RG.COLORS.GREY, RG.COLORS.GREEN
local WHITE, LIGHT = "|cffffffff", "|cffd8b56a"
local NEED = 35   -- the last quest's books

-- quest = { book (item), what you click, map, x, y, Horde's flight master, yards, the Alliance's, yards, alt = {x, y}, note }
local BOOKS = {
  [79095] = { 208185, "Apothecary Society Primer", 1420, 59.4, 52.3, "Undercity", 700 },
  [79096] = { 210177, "book", 1421, 43.4, 41.2, "The Sepulcher", 100 },
  [78127] = { 209844, "Dalaran Digest", 1421, 63.5, 63.1, "The Sepulcher", 950 },
  [84395] = { 228132, "book", 1422, 38.3, 54.6, "Undercity", 1500, "Chillwind Camp", 900 },
  [84402] = { 228141, "book", 1422, 69.4, 72.8, nil, nil, "Chillwind Camp", 1200 },
  [84401] = { 228140, "book", 1423, 31.3, 21.0, "Light's Hope", nil, "Light's Hope", nil, alt = { 26.4, 15.1 } },
  [84400] = { 228138, "book", 1423, 47.3, 42.3, "Light's Hope", 1000, "Light's Hope", 1100 },
  [84398] = { 228135, "book", 1423, 71.8, 48.2, "Light's Hope", 60, "Light's Hope", 40 },
  [79948] = { 215815, "Manual", 1416, 48.4, 57.6, "Tarren Mill", 510, "Southshore", 1100 },
  [81954] = { 220350, "Book", 1425, 36.0, 72.8, nil, nil, "Aerie Peak", 1200 },
  [79949] = { 215816, "Scrolls", 1417, 73.6, 65.2, "Hammerfall", 780, "Refuge Pointe", 1100 },
  [79951] = { 215820, "Scrolls", 1418, 56.7, 39.9, "Kargath", 1300 },
  [81955] = { 220352, "Book", 1427, 37.8, 49.3, "Thorium Point", 290, "Thorium Point", 280 },
  [81953] = { 220349, "Book", 1428, 29.0, 28.9, "Flame Crest", 1100, "Morgan's Vigil", 1800 },
  [84396] = { 228133, "book", 1428, 29.6, 28.2, "Flame Crest", 1100, "Morgan's Vigil", 1800, alt = { 26.4, 24.4 } },
  [79953] = { 215824, "book", 1435, 61.4, 22.4, "Stonard", 610, "Nethergarde Keep", 1200 },
  [81947] = { 220345, "Book", 1435, 70.0, 51.0, "Stonard", 550, "Nethergarde Keep", 810 },
  [81956] = { 220353, "Book", 1419, 55.4, 32.2, "Stonard", 850, "Nethergarde Keep", 380 },
  [79535] = { 213165, "Research Notes", 1434, 41.4, 50.9, "Grom'gol", 1100, "Booty Bay", 1500 },
  [79093] = { 208860, "Gnomish Tome", 1436, 52.7, 53.8, "Grom'gol", 2000, "Sentinel Hill", 140 },
  [78142] = { 209845, "Spellbook", 1436, 45.4, 70.5, "Grom'gol", 1900, "Sentinel Hill", 570 },
  [79094] = { 207972, "book", 1454, 38.7, 78.4, "Orgrimmar", 160 },
  [78145] = { 209847, "Manual", 1413, 56.3, 8.8, "Orgrimmar", 1400, "Ratchet", 2000 },
  [79097] = { 208800, "Goblin Tome", 1413, 62.7, 36.3, "Ratchet", 70, "Ratchet", 70 },
  [78143] = { 209846, "Scrolls", 1413, 49.3, 33.0, "Crossroads", 290, "Ratchet", 1400, note = "In the cave of the Wailing Caverns" },
  [78149] = { 209851, "Scrolls", 1442, 74.4, 85.7 },
  [79952] = { 215822, "Waterlogged Book", 1445, 57.2, 20.8, "Brackenwall Village", 1200, "Theramore", 1200 },
  [79947] = { 215683, "Scrolls", 1441, 34.4, 40.1, "Freewind Post", 540, "Thalanaar", 1300 },
  [81949] = { 220346, "Book", 1446, 72.7, 47.8, "Gadgetzan", 1800, "Gadgetzan", 1700 },
  [81951] = { 220347, "Book", 1444, 50.6, 15.7 },
  [79950] = { 215817, "Mysterious Book", 1443, 55.1, 26.2, nil, nil, "Nijel's Point", 640 },
  [81952] = { 220348, "Book", 1447, 20.7, 62.0, "Valormok", 420, "Talrendis Point", 690 },
  [84399] = { 228136, "book", 1452, 60.7, 37.7, "Everlook", 70, "Everlook", 120 },
  [84397] = { 228134, "book", 1448, 65.2, 3.3, note = "Inside Timbermaw Hold" },
  [78124] = { 209843, "Scrolls", 1439, 59.6, 22.2, nil, nil, "Auberdine", 1800 },
  [78146] = { 209848, "Scrolls", 1437, 33.6, 47.9, nil, nil, "Menethil Harbor", 1000 },
  [78148] = { 209850, "Scrolls", 1432, 77.4, 14.0, nil, nil, "Thelsamar", 1400 },
  [79092] = { 203755, "Library Book", 1429, 65.4, 70.1, nil, nil, "Stormwind", 1400 },
  [78147] = { 209849, "Spellbook", 1431, 16.6, 28.5, nil, nil, "Sentinel Hill", 770 },
  [79091] = { 203754, "Library Book", 1455, 75.7, 10.5, nil, nil, "Ironforge", 250 },   -- (its quest is the Alliance's only)
}
-- The trips of each side, in order, 35 books; `stop`: after this one you pass the librarian on the way to the other
-- continent, so what you carry is handed in there. `out`: the five left out.
local SIDES = {
  Horde = { home = 1458, city = "Undercity", stop = 5,
    librarian = { 1458, 73.4, 33.0, "Owen Thadd", 211022 }, mage = { 1458, 73.1, 32.9, "Oran Snakewrithe", 7825 },
    { "Near Undercity", 79095, 79096, 78127 },
    { "The Plaguelands", 84395, 84402, 84401, 84400, 84398 },
    { "Hillsbrad to Arathi", 79948, 81954, 79949 },
    { "Around Blackrock", 79951, 81955, 81953, 84396 },
    { "Stonard to Westfall", 79953, 81947, 81956, 79535, 79093, 78142 },
    { "Orgrimmar and the Barrens", 79094, 78145, 79097, 78143, 78149 },
    { "Southern Kalimdor", 79952, 79947, 81949, 81951, 79950 },
    { "Northern Kalimdor", 81952, 84399, 84397, 78124 },
    out = { 78146, 78148, 79092, 78147, 79091 } },
  Alliance = { home = 1453, city = "Stormwind", stop = 6,
    librarian = { 1453, 48.9, 86.5, "Garion Wendell", 211033 }, mage = { 1453, 49.6, 85.8, "Jennea Cannon", 5497 },
    { "Elwynn to Duskwood", 79092, 79093, 78142, 78147 },
    { "Stranglethorn to the Swamp", 79535, 81956, 81947, 79953 },
    { "Around Blackrock", 81953, 84396, 81955, 79951 },
    { "Ironforge to the Wetlands", 79091, 78148, 78146 },
    { "Arathi to Alterac", 79949, 81954, 79948 },
    { "The Plaguelands", 84395, 84402, 84401, 84400, 84398 },
    { "Southern Kalimdor", 79952, 79947, 81949, 81951, 79950 },
    { "The Barrens", 79097, 78143, 78145 },
    { "Northern Kalimdor", 81952, 84399, 84397, 78124 },
    out = { 79094, 79095, 79096, 78127, 78149 } },
}
-- the four quests: books handed in, the level each opens at (QuestieDB), and what you pick one of (Wowhead's guide).
-- The last is the mage trainer's.
local PARTS = {
  { quest = 78150, need = 10, level = 1, items = { 277203, 277204 } },
  { quest = 79536, need = 20, level = 20, items = { 281634, 281635 } },
  { quest = 82208, need = 25, level = 35, items = { 277254, 277258, 277260 } },
  { quest = 84394, need = 35, level = 50, items = { 281637, 281636, 277202 }, mage = true },
}
RG.LIBRARY = { books = BOOKS, sides = SIDES, parts = PARTS, need = NEED }   -- (the harness's checks read it)

local function side() return SIDES[(RG.PLAYER_FACTION or (UnitFactionGroup and UnitFactionGroup("player"))) == "Alliance" and "Alliance" or "Horde"] end
local function isAlliance() return side() == SIDES.Alliance end
local function plural(n, one) return n .. " " .. one .. (n == 1 and "" or "s") end
local function yards(d) return d >= 1000 and ((string.format("%.1f", d / 1000):gsub("%.0$", "")) .. "k yd") or (d .. " yd") end
local function zoneOf(map)
  -- (the map's own name: MapZone gives a zone your route doesn't go to the name of a place in it)
  local i = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
  return i and i.name or (RG.MapZone and RG.MapZone(map)) or "?"
end
local function isMage(q) return q >= 84395 and q <= 84402 end   -- (the mage trainer's eight)
local function title(q)
  local d = RG.QDATA and RG.QDATA[q]
  local o = d and d.o and d.o[1]
  return RG.ItemName(BOOKS[q][1]) or (o and o[2]) or (d and d.n) or "A library book"
end
local function wpOf(q) local b = BOOKS[q]; return { b[3], b[4], b[5], title(q) } end
local function flight(q)
  local b = BOOKS[q]
  if isAlliance() then return b[8], b[9] end
  return b[6], b[7]
end

-- ---------------------------------------------------------------------------------------------------------------------
-- How far along the books are
-- ---------------------------------------------------------------------------------------------------------------------
--- { side, state = { [quest] = "done" | "bags" | "bank" }, handed, carried (in bags or bank), bank, toLibrarian, toMage
--- (books to hand in to each), total, left (books still to find, in order), cur (the one to get now), trip (its trip),
--- part (the first quest of the four not done), ready (that one can be taken now), due (hand in now), finished }
local kept, keptT
function RG.LibraryPlan()
  local now = GetTime and GetTime() or 0
  if kept and keptT == now then return kept end
  local S, db = side(), RG.db or {}
  local p = { side = S, state = {}, handed = 0, carried = 0, bank = 0, toLibrarian = 0, toMage = 0, left = {}, tripOf = {} }
  local function look(q)
    local item = BOOKS[q][1]
    if RG.QuestDone(q) then p.state[q] = "done"; p.handed = p.handed + 1
    else
      local bags = RG.ItemCount(item)
      if bags > 0 or RG.ItemCount(item, true) > 0 then
        p.state[q] = bags > 0 and "bags" or "bank"
        p.carried = p.carried + 1
        if bags == 0 then p.bank = p.bank + 1
        elseif isMage(q) then p.toMage = p.toMage + 1 else p.toLibrarian = p.toLibrarian + 1 end
      end
    end
  end
  for _, q in ipairs(S.out) do look(q) end   -- (one you found all the same counts)
  for t = 1, #S do for i = 2, #S[t] do local q = S[t][i]; p.tripOf[q] = t; look(q) end end
  p.total = p.handed + p.carried
  local later = db.libLater or {}
  local earlyLeft, earlyCarried = false, 0
  for t = 1, #S do
    for i = 2, #S[t] do
      local q = S[t][i]
      if not p.state[q] then
        -- (35 is enough, wherever they're from)
        if p.total < NEED then
          p.left[#p.left + 1] = q
          if t <= S.stop and not later[q] then earlyLeft = true end
        end
      elseif t <= S.stop and p.state[q] ~= "done" then earlyCarried = earlyCarried + 1 end
    end
  end
  for _, q in ipairs(p.left) do
    if q == db.libPick then p.cur, p.picked = q, true end
  end
  for _, q in ipairs(p.left) do if not p.cur and not later[q] then p.cur = q end end
  p.cur = p.cur or p.left[1]
  p.trip = p.cur and p.tripOf[p.cur]
  for i, x in ipairs(PARTS) do if not p.part and not RG.QuestDone(x.quest) then p.part = i end end
  local part = PARTS[p.part or 0]
  local lvl = UnitLevel and UnitLevel("player") or 1
  p.ready = part and p.handed >= part.need and lvl >= part.level or false
  p.wait = part and p.handed >= part.need and lvl < part.level and part.level or nil
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  p.home = map == S.home
  p.sig = p.handed .. ":" .. p.carried .. ":" .. tostring(p.part)
  if p.carried > 0 or p.ready then
    if #p.left == 0 then p.due = true
    elseif db.libHandSkip == p.sig then p.due = false
    elseif p.home then p.due = p.toLibrarian + p.toMage > 0 or p.ready
    elseif not p.picked then p.due = not earlyLeft and (earlyCarried >= 5 or p.ready) end
  end
  p.finished = not p.part
  kept, keptT = p, now
  return p
end
local function forget()
  kept = nil
  if RG.MarkObjectiveDirty then RG.MarkObjectiveDirty() end
end
local function redraw()
  forget()
  if RG.SyncObjective and RG.Objective then RG.SyncObjective(RG.Objective(true)) end
  if RG.RefreshTracker then RG.RefreshTracker() end
end
--- A click on a book: that one now, until you have it.
function RG.LibraryPick(q)
  if not RG.db then return end
  RG.db.libPick = q
  if RG.db.libLater then RG.db.libLater[q] = nil end
  redraw()
  if RG.Follow and q then RG.Follow(wpOf(q)) end
end
--- Skip: the book on the card goes to the end, a hand-in waits until what you carry changes. Returns what was skipped.
function RG.LibrarySkip()
  local p = RG.LibraryPlan()
  local what
  if p.due then
    if #p.left == 0 then return nil end
    RG.db.libHandSkip = p.sig
    what = "the hand-in"
    RG.db.libSkipped = { hand = true, text = what, t = time and time() or 0 }
  else
    if not p.cur or #p.left < 2 then return nil end
    RG.db.libLater = RG.db.libLater or {}
    -- (every one left was skipped before: round again)
    local fresh = 0
    for _, q in ipairs(p.left) do if not RG.db.libLater[q] and q ~= p.cur then fresh = fresh + 1 end end
    if fresh == 0 then RG.db.libLater = {} end
    RG.db.libLater[p.cur] = true
    RG.db.libPick = nil
    what = title(p.cur)
    RG.db.libSkipped = { quest = p.cur, text = what, t = time and time() or 0 }
  end
  forget()
  return what
end
--- What /wp undo and the card's Unskip bring back in the Misc mode: the last skip, for 10 minutes.
function RG.LibraryUndoable()
  local s = RG.db and RG.db.libSkipped
  if not s or RG.MiscLineNow() ~= "books" or (time and time() or 0) - (s.t or 0) > 600 then return nil end
  if s.hand then return RG.db.libHandSkip == RG.LibraryPlan().sig and s.text or nil end
  return RG.db.libLater and RG.db.libLater[s.quest] and not RG.LibraryPlan().state[s.quest] and s.text or nil
end
function RG.LibraryUndo()
  local text = RG.LibraryUndoable()
  if not text then return nil end
  local s = RG.db.libSkipped
  if s.hand then RG.db.libHandSkip = nil else RG.db.libLater[s.quest] = nil; RG.db.libPick = s.quest end
  RG.db.libSkipped = nil
  redraw()
  return text
end

-- which of the four quests can be taken once everything you carry is handed in, as "parts 1 and 2"
-- (from: leaving out those of an earlier stop, with that many books)
local function partsAt(total, from)
  local out = {}
  local lvl = UnitLevel and UnitLevel("player") or 1
  for i, x in ipairs(PARTS) do
    if total >= x.need and (not from or from < x.need) and lvl >= x.level and not RG.QuestDone(x.quest) then out[#out + 1] = i end
  end
  if #out == 0 then return nil end
  if #out == 1 then return "part " .. out[1], out end
  return "parts " .. table.concat(out, ", ", 1, #out - 1) .. " and " .. out[#out], out
end
local function way(q)
  local f, d = flight(q)
  if BOOKS[q].note then return BOOKS[q].note end
  if not f then return "No flight path close by: follow the arrow" end
  local city = f == "Undercity" or f == "Orgrimmar" or f == "Stormwind" or f == "Ironforge"
  return (city and "From " or "Fly to ") .. f .. ", then ride" .. (d and (" " .. yards(d)) or "")
end
local function at(wp) return zoneOf(wp[1]) .. " · " .. string.format("%.1f, %.1f", wp[2], wp[3]) end

-- the card for the books (obj: Guide.lua's objective; card: what StepView.lua writes on it)
local function bookObjective(obj)
  local p = RG.LibraryPlan()
  local S = p.side
  obj.count, obj.index = NEED, math.min(NEED, p.total + 1)
  local function card(tag, head, lines, pic) obj.card = { tag = tag, title = head, lines = lines, pic = pic }; obj.text, obj.qtitle = head, head end
  if p.finished then
    obj.key = "misc:books:done"
    card("Done", "Friend of the Library", { LIGHT .. "All four rewards are yours|r", plural(p.total, "book") .. " of 40", GREY .. "Pick another line at the top|r" },
      { icon = RG.ItemIcon(277202) })
    return
  end
  if p.due then
    obj.key = "misc:books:hand:" .. p.sig .. ":" .. p.toLibrarian .. ":" .. p.toMage
    local books = p.toLibrarian + p.toMage
    local bank = p.bank > 0 and ("|cffff9f43" .. p.bank .. " more in your bank: take " .. (p.bank == 1 and "it" or "them") .. " out first|r") or nil
    if books > 0 or p.bank > 0 then
      local who = (p.toLibrarian > 0 or books == 0) and S.librarian or S.mage
      local words = {}
      if p.toLibrarian > 0 then words[#words + 1] = p.toLibrarian .. " to " .. S.librarian[4] end
      if p.toMage > 0 then words[#words + 1] = p.toMage .. " to " .. S.mage[4] end
      local parts = partsAt(p.total)
      local lines = {}
      if books > 0 then lines[1] = LIGHT .. "Hand in " .. table.concat(words, ", ") .. "|r" end
      lines[#lines + 1] = bank
      lines[#lines + 1] = at(who)
      if parts then lines[#lines + 1] = GREY .. "Then take " .. parts .. " from them|r" end
      obj.wp = who
      card("Hand in", plural(books > 0 and books or p.bank, "library book"), lines, { npc = who[5], name = who[4] })
    else
      local part = PARTS[p.part]
      local who = part.mage and S.mage or S.librarian
      local d = RG.QDATA and RG.QDATA[part.quest]
      obj.id, obj.wp = part.quest, who
      card("Reward", d and d.n or "Friend of the Library", { LIGHT .. "Take part " .. p.part .. " from " .. who[4] .. "|r", at(who),
        GREY .. "For " .. part.need .. " books: pick one of " .. #part.items .. " rewards|r" }, { npc = who[5], name = who[4] })
    end
    obj.nextText = p.cur and title(p.cur) or nil
    obj.canSkip = #p.left > 0
    return
  end
  if not p.cur then
    obj.key = "misc:books:wait:" .. tostring(p.wait)
    card("Wait", "Friend of the Library", { LIGHT .. "Part " .. p.part .. " opens at level " .. tostring(p.wait or PARTS[p.part].level) .. "|r", "You've handed in " .. plural(p.handed, "book") },
      { icon = RG.ItemIcon(PARTS[p.part].items[1]) })
    return
  end
  local q = p.cur
  local b, name = BOOKS[q], title(q)
  obj.key = "misc:book:" .. q
  obj.wp, obj.canSkip = wpOf(q), #p.left > 1
  local lines = { LIGHT .. "Click the " .. b[2] .. "|r", at(obj.wp) }
  if #name > 22 then table.insert(lines, 1, WHITE .. name .. "|r") end
  if (RG.ZoneName and RG.ZoneName()) ~= zoneOf(b[3]) or b.note then lines[#lines + 1] = GREY .. way(q) .. "|r" end
  if b.alt then lines[#lines + 1] = "|cffff9f43" .. string.format("Not there? Try %.1f, %.1f", b.alt[1], b.alt[2]) .. "|r" end
  card("Book", name, lines, { icon = RG.ItemIcon(b[1]), name = b[2] == "book" and "Book" or b[2] })
  local nx
  local later = RG.db.libLater or {}
  for _, x in ipairs(p.left) do if not nx and x ~= q and not later[x] then nx = x end end
  obj.nextText = nx and title(nx) or ("Hand in at " .. S.city)
end

-- ---------------------------------------------------------------------------------------------------------------------
-- The Misc mode: which line
-- ---------------------------------------------------------------------------------------------------------------------
-- a quest line's plan is asked several times a redraw: kept until the quest log moves, 5 seconds at most
local plans = {}
local function linePlan(id)
  local now = GetTime and GetTime() or 0
  local k = plans[id]
  if k and now >= k.t and now - k.t < 5 then return k.plan end
  local pl = RG.MiscPlan(id)
  plans[id] = { plan = pl, t = now }
  return pl
end
--- "books", or the ID of one of RG.MISC's lines
function RG.MiscLineNow()
  local id = RG.db and RG.db.miscLine
  return id and RG.MiscLine(id) and id or "books"
end
function RG.SetMiscLine(id)
  if not RG.db then return end
  RG.db.miscLine = id ~= "books" and id or nil
  forget()
  RG.SetTrackerView("misc")
  local o = RG.Objective and RG.Objective(true)
  if o and RG.SyncObjective then RG.SyncObjective(o) end
end
--- what stands under the header: the line's name, and how far along it is
function RG.MiscHeader()
  local id = RG.MiscLineNow()
  if id == "books" then return "Library Books", math.min(NEED, RG.LibraryPlan().total) .. "/" .. NEED end
  local pl = linePlan(id)
  return RG.MiscLine(id).name, pl.doneN .. "/" .. pl.total
end
--- the bar along the tracker's bottom: left, right, how full
function RG.MiscFoot()
  local id = RG.MiscLineNow()
  if id == "books" then
    local p = RG.LibraryPlan()
    local n = math.min(NEED, p.total)
    return n .. " of " .. NEED .. " books", (p.carried > 0 and (p.carried .. " to hand in") or "") .. ((p.carried > 0 and n < NEED) and ", " or "") .. (n < NEED and ((NEED - n) .. " to find") or ""), n / NEED
  end
  local pl = linePlan(id)
  local left = pl.total - pl.doneN
  return RG.MiscLine(id).name, pl.complete and "done" or (plural(left, "quest") .. " to go"), pl.complete and 1 or pl.doneN / math.max(1, pl.total)
end
--- the "Going for" menu
function RG.TrackerMiscMenu(anchor)
  local cur = RG.MiscLineNow()
  local tick = "|TInterface\\AddOns\\Waypath\\Media\\Check:12:12:0:0:64:64:0:64:0:64:255:209:0|t  "
  local none = "|TInterface\\AddOns\\Waypath\\Media\\Check:12:12:0:0:64:64:0:2:0:2|t  "
  local e = {}
  local function add(id, name, what, right)
    e[#e + 1] = { (id == cur and tick or none) .. (id == cur and GOLD or WHITE) .. name .. "|r" .. GREY .. "   " .. what .. "|r",
      function() RG.SetMiscLine(id) end, right = GREY .. right .. "|r" }
  end
  e[1] = { "All over the world", head = true }
  add("books", "Library Books", "4 rewards", math.min(NEED, RG.LibraryPlan().total) .. "/" .. NEED)
  local bags
  for _, m in ipairs(RG.MISC) do
    if m.id ~= "sleepingbag" and not bags then bags = true; e[#e + 1] = { "Bags", head = true, gap = true } end
    local pl = linePlan(m.id)
    add(m.id, m.name, m.short, pl.complete and "done" or (pl.doneN .. "/" .. pl.total))
  end
  RG.ShowMenu(e, nil, anchor)
end

--- The card and the arrow in the Misc mode (Guide.lua). Always fills obj: with nothing to go to, it says so, and the
--- leveling guide's next stop doesn't come through.
function RG.MiscObjective(obj)
  obj.kind, obj.reqs = "misc", {}
  local id = RG.MiscLineNow()
  if id == "books" then bookObjective(obj)
  else
    local m, pl = RG.MiscLine(id), linePlan(id)
    if pl.complete or not pl.next then
      obj.key = "misc:" .. id .. ":done"
      obj.text, obj.qtitle = m.name, m.name
      obj.card = { tag = "Done", title = m.name, lines = { LIGHT .. "You've finished this line|r", m.what, GREY .. "Pick another line at the top|r" },
        pic = { icon = m.icon or RG.ItemIcon(m.item) } }
    else
      RG.ChainObjective(obj, pl, "misc:" .. id)
      -- (one that starts from something to click: what it is, not "Pick up" alone)
      local d = RG.QDATA and RG.QDATA[pl.next.live]
      if pl.next.state == "todo" and d and d.si and d.si[1] == "o" and obj.wp and obj.wp[4] == d.si[2] then obj.qline = "Click the " .. d.si[2] end
      -- (the quest after it in the line)
      local seen
      for _, st in ipairs(pl.stages) do
        for _, s in ipairs(st.steps) do
          if seen and not obj.nextText and s.state ~= "done" then obj.nextText = s.name .. (st.where and (" · " .. st.where) or "") end
          if s == pl.next then seen = true end
        end
      end
    end
  end
  if not obj.wp then obj.clearArrow = true end
  return true
end

-- ---------------------------------------------------------------------------------------------------------------------
-- The tracker's list (Tracker.lua calls these; t: its section, item, gap and fonts)
-- ---------------------------------------------------------------------------------------------------------------------
-- the four rewards: a bar each, as long as the books it takes, and what the next one offers
local rewards
function RG.MiscRewardsHide() if rewards then rewards:Hide() end end
local function rewardText(p)
  if not p.part then return GREEN .. "all four yours|r", 4 end
  local x = PARTS[p.part]
  local words = partsAt(p.total)
  if words then return GREEN .. words .. (p.ready and " ready|r" or " ready to hand in|r"), p.part end
  if p.total >= x.need then return "part " .. p.part .. " opens at level " .. x.level, p.part end
  return (x.need - p.total) .. " more for part " .. p.part, p.part
end
local function drawRewards(y, t)
  local P = RG.TPAL
  local body = _G.WaypathTracker.body
  local f = rewards
  if not f then
    f = CreateFrame("Frame", nil, body); rewards = f
    f.line = f:CreateTexture(nil, "BORDER"); f.line:SetHeight(1); f.line:SetPoint("TOPLEFT", 0, 0); f.line:SetPoint("TOPRIGHT", 0, 0)
    f.line:SetColorTexture(P.line[1], P.line[2], P.line[3], 1)
    local function text(justify)
      local s = f:CreateFontString(nil, "OVERLAY"); s:SetJustifyH(justify); s:SetWordWrap(false); return s
    end
    f.head, f.right, f.pick = text("LEFT"), text("RIGHT"), text("LEFT")
    f.bars = {}
    for i = 1, #PARTS do
      f.bars[i] = { edge = f:CreateTexture(nil, "BACKGROUND"), bg = f:CreateTexture(nil, "BORDER"), fill = f:CreateTexture(nil, "ARTWORK"), at = text("RIGHT") }
    end
    f.items = {}
    for i = 1, 3 do
      local b = CreateFrame("Button", nil, f); b:SetSize(26, 26)
      b.edge = b:CreateTexture(nil, "BACKGROUND"); b.edge:SetAllPoints()
      b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 1, -1); b.icon:SetPoint("BOTTOMRIGHT", -1, 1); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
      b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetItemByID(self.item); GameTooltip:Show() end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      f.items[i] = b
    end
  end
  local p = RG.LibraryPlan()
  local W = body:GetWidth()
  local F = t.fontSize
  RG.TLabelFont(f.head, F(11.5)); t.tfont(f.right, F(10.5)); t.tfont(f.pick, F(11.5))
  f.head:SetText("Rewards"); f.head:SetTextColor(P.gold[1], P.gold[2], P.gold[3])
  f.head:ClearAllPoints(); f.head:SetPoint("TOPLEFT", 0, -9)
  local words, at_ = rewardText(p)
  f.right:SetText(words); f.right:SetTextColor(P.where[1], P.where[2], P.where[3])
  f.right:ClearAllPoints(); f.right:SetPoint("TOPRIGHT", 0, -9)
  local top = 9 + F(11.5) + 9
  local gap = 7
  local unit = (W - 2 - gap * (#PARTS - 1)) / NEED
  local x, from = 1, 0
  for i, part in ipairs(PARTS) do
    local b = f.bars[i]
    local w = (part.need - from) * unit
    local full = math.max(0, math.min(1, (p.total - from) / (part.need - from)))
    local got = RG.QuestDone(part.quest)
    b.edge:SetShown(i == p.part); b.edge:SetColorTexture(P.light[1], P.light[2], P.light[3], 1)
    b.edge:ClearAllPoints(); b.edge:SetPoint("TOPLEFT", x - 1, -(top - 1)); b.edge:SetSize(w + 2, 8)
    b.bg:ClearAllPoints(); b.bg:SetPoint("TOPLEFT", x, -top); b.bg:SetSize(w, 6); b.bg:SetColorTexture(P.line[1], P.line[2], P.line[3], 1)
    b.fill:ClearAllPoints(); b.fill:SetPoint("TOPLEFT", x, -top); b.fill:SetSize(math.max(1, w * full), 6); b.fill:SetShown(full > 0)
    if got then b.fill:SetColorTexture(0.25, 0.75, 0.25, 1) else b.fill:SetColorTexture(0.91, 0.74, 0.38, 1) end
    t.tfont(b.at, F(10.5)); b.at:SetText(part.need)
    if got then b.at:SetTextColor(0.37, 0.83, 0.37) elseif p.total >= part.need then b.at:SetTextColor(0.94, 0.84, 0.54) else b.at:SetTextColor(P.muted[1], P.muted[2], P.muted[3]) end
    b.at:ClearAllPoints(); b.at:SetPoint("TOPRIGHT", f, "TOPLEFT", x + w, -(top + 10))
    x, from = x + w + gap, part.need
  end
  top = top + 10 + F(10.5) + 6
  local offer = PARTS[at_].items
  f.pick:SetText(p.part and ("Part " .. at_ .. ": pick one") or "The last pick"); f.pick:SetTextColor(P.where[1], P.where[2], P.where[3])
  f.pick:ClearAllPoints(); f.pick:SetPoint("TOPLEFT", 0, -(top + 13 - F(11.5) / 2))
  for i, b in ipairs(f.items) do
    local id = offer[i]
    b:SetShown(id ~= nil)
    if id then
      if RG.RequestItem then RG.RequestItem(id) end
      b.item = id
      b.icon:SetTexture(RG.ItemIcon(id) or 134400)
      local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[at_ == 1 and 2 or 3] or { r = 0.5, g = 0.5, b = 0.5 }
      b.edge:SetColorTexture(c.r, c.g, c.b, 1)
      b:ClearAllPoints(); b:SetPoint("TOPRIGHT", -(#offer - i) * 32, -top)
    end
  end
  local h = top + 26 + 8
  f:ClearAllPoints(); f:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y); f:SetSize(W, h); f:Show()
  return y + h
end

local showOut = false   -- (the left-out books, opened until you log out)
local function bookRows(n, y, t)
  local p = RG.LibraryPlan()
  local S = p.side
  local item, section, gap = t.item, t.section, t.gap
  local folded
  y = drawRewards(y, t)
  local function bookRow(q, num, plainRow)
    local st = p.state[q]
    local b = BOOKS[q]
    local cur = q == p.cur and not p.due
    local f, d = flight(q)
    local where = zoneOf(b[3])
    local wp = wpOf(q)
    n = n + 1
    y = item(n, y, (st and GREY or WHITE) .. title(q) .. "|r\n" .. GREY .. where .. ((f and d and not plainRow) and (" · from " .. f) or "") .. "|r", {
      indent = 22, cut = true, band = cur, step = { n = num or "", state = st and "done" or (cur and "cur" or "todo") },
      right = (st == "bags" and "in your bags") or (st == "bank" and "in your bank") or (not st and d and yards(d)) or nil,
      tip = WHITE .. title(q) .. "|r\n" .. GREY .. "Click the " .. b[2] .. ": " .. at(wp) .. (b.alt and string.format("\nAnother place it may be: %.1f, %.1f", b.alt[1], b.alt[2]) or "") ..
        "\n" .. way(q) .. "\nHand in to " .. (isMage(q) and S.mage or S.librarian)[4] .. ", " .. S.city .. "|r" ..
        (st and ("\n\n" .. GREEN .. (st == "done" and "Handed in" or "You have it") .. "|r") or ("\n\n" .. GOLD .. "Click:|r " .. (plainRow and "the arrow to it" or "get this one now"))),
      onClick = not st and function()
        if plainRow then if RG.Follow then RG.Follow(wp) end else RG.LibraryPick(q) end
      end or nil })
  end
  if p.due then
    local books = p.toLibrarian + p.toMage
    n = n + 1; y, folded = section(n, y, "Hand in · " .. S.city, "libtrip", books > 0 and plural(books, "book") or nil)
    if not folded then
      local num, first = 0, true
      local function person(who, sub, right)
        num = num + 1
        n = n + 1
        y = item(n, y, WHITE .. who[4] .. "|r\n" .. GREY .. sub .. "|r", { indent = 22, cut = true, step = { n = num, state = first and "cur" or "todo" }, band = first, right = right, wp = who,
          tip = WHITE .. who[4] .. "|r\n" .. GREY .. at(who) .. "|r\n\n" .. GOLD .. "Click:|r arrow on / off" })
        first = false
      end
      if p.toLibrarian > 0 then person(S.librarian, "The librarian", plural(p.toLibrarian, "book")) end
      if p.toMage > 0 then person(S.mage, "Beside the librarian, for the level 60 books", plural(p.toMage, "book")) end
      if p.bank > 0 then
        n = n + 1; y = item(n, y, "|cffff9f43" .. plural(p.bank, "book") .. " in your bank|r\n" .. GREY .. "Take " .. (p.bank == 1 and "it" or "them") .. " out first|r", { indent = 22 })
      end
      local _, list = partsAt(p.total)
      for _, i in ipairs(list or {}) do
        person(PARTS[i].mage and S.mage or S.librarian, "Part " .. i .. ": pick one of " .. #PARTS[i].items .. " rewards", PARTS[i].need .. " books")
      end
    end
    y = gap(y)
  elseif p.trip then
    local trip = S[p.trip]
    local have = 0
    for i = 2, #trip do if p.state[trip[i]] then have = have + 1 end end
    n = n + 1; y, folded = section(n, y, trip[1], "libtrip", have .. " of " .. (#trip - 1))
    if not folded then for i = 2, #trip do bookRow(trip[i], i - 1) end end
    y = gap(y)
  end
  -- the trips after it, and the two hand-ins
  if #p.left > 0 then
    local rows = {}
    local got, before = 0, p.due and p.total or nil   -- (at a hand-in stop: its parts are listed above)
    for t2 = 1, #S do
      local todo, first = 0, nil
      for i = 2, #S[t2] do if not p.state[S[t2][i]] then todo = todo + 1; first = first or S[t2][i] end end
      got = got + todo
      if todo > 0 and (p.due or t2 ~= p.trip) then rows[#rows + 1] = { name = S[t2][1], todo = todo, pick = first } end
      local lastTrip = t2 == #S
      if (t2 == S.stop and got > 0) or lastTrip then
        local there = math.min(NEED, p.total + got)
        local parts = partsAt(there, before)
        before = there
        rows[#rows + 1] = { hand = true, sub = lastTrip and "The end of it" or "On the way to the other continent", parts = parts }
      end
    end
    if #rows > 0 then
      n = n + 1; y, folded = section(n, y, "Coming up", "libnext")
      for _, r in ipairs(folded and {} or rows) do
        n = n + 1
        if r.hand then
          y = item(n, y, LIGHT .. "Hand in at " .. S.city .. "|r\n" .. GREY .. r.sub .. "|r", { indent = 22, cut = true, step = { n = "!", state = "todo" }, right = r.parts and (LIGHT .. r.parts .. "|r") or nil })
        else
          local q = r.pick
          y = item(n, y, WHITE .. r.name .. "|r", { indent = 22, single = true, right = plural(r.todo, "book"), onClick = function() RG.LibraryPick(q) end,
            tip = WHITE .. r.name .. "|r\n" .. GREY .. plural(r.todo, "book") .. " to find|r\n\n" .. GOLD .. "Click:|r do this trip now" })
        end
      end
      y = gap(y)
    end
    n = n + 1; y, folded = section(n, y, "Left out", "libout", "5 of 40")
    if not folded then
      n = n + 1
      y = item(n, y, "|cffc9b88f" .. (showOut and "-" or "+") .. "  Longest rides for " .. (isAlliance() and "the Alliance" or "the Horde") .. "|r", { indent = 8, single = true, right = showOut and "hide" or "show",
        tip = "35 books are enough for all four rewards. These five are the farthest for your side, or in the other side's towns.",
        onClick = function() showOut = not showOut; RG.RefreshTracker() end })
      if showOut then for _, q in ipairs(S.out) do bookRow(q, nil, true) end end
    end
    y = gap(y)
  end
  return n, y
end

-- a quest line: its quests in order, the done ones ticked. A long one (the Demon Hide Sack's) folds its done quests into
-- a line and shows the next eight.
local MAX = 8
local function chainRows(n, y, t)
  local id = RG.MiscLineNow()
  local m, pl = RG.MiscLine(id), linePlan(id)
  local folded
  n = n + 1; y, folded = t.section(n, y, "Quests", "miscline", pl.doneN .. " of " .. pl.total)
  if folded then return n, t.gap(y) end
  local function page() if RG.ShowTab then RG.ShowTab("misc") end end
  local long = pl.total > MAX
  if long and pl.doneN > 0 then
    n = n + 1; y = t.item(n, y, GREY .. plural(pl.doneN, "quest") .. " done|r", { single = true, indent = 22, onClick = page, tip = GOLD .. "Click:|r the whole line (Journey > Misc)" })
  end
  local i, shown, more = 0, 0, 0
  for _, st in ipairs(pl.stages) do
    for _, s in ipairs(st.steps) do
      i = i + 1
      local done = s.state == "done"
      if long and done then -- (in the line above)
      elseif long and shown >= MAX then more = more + 1
      else
        shown = shown + 1
        local wp = s.wp
        local now = s.state == "have" and s.now or nil
        local words, prog = RG.ChainStepWords(s)
        n = n + 1
        y = t.item(n, y, (done and GREY or WHITE) .. s.name .. "|r\n" .. GREY .. ((wp and not done) and (tostring(wp[4] or "") ~= "" and (wp[4] .. " · ") or "") .. zoneOf(wp[1]) or tostring(st.where)) .. "|r", {
          indent = 22, cut = true, band = s.isNext, step = { n = i, state = done and "done" or (s.isNext and "cur" or "todo") }, wp = (not done) and wp or nil,
          right = (now and now.verb == "Hand in" and (GREEN .. "ready|r")) or prog or (s.state == "have" and (GREEN .. "in log|r")) or (s.level and not done and ("level " .. s.level)) or nil,
          tip = WHITE .. s.name .. "|r\n" .. GREY .. tostring(s.text) .. "|r" .. ((words and not done) and ("\n\n" .. words) or "") ..
            "\n\n" .. ((wp and not done) and (GOLD .. "Click:|r arrow on / off\n") or "") .. GOLD .. "Right-click:|r the whole line (Journey > Misc)",
          onRightClick = page })
      end
    end
  end
  if more > 0 then
    n = n + 1; y = t.item(n, y, GREY .. "+" .. more .. " more on Journey > Misc|r", { single = true, indent = 22, onClick = page })
  end
  return n, t.gap(y)
end
--- the list in the Misc mode
function RG.MiscTrackerView(n, y, t)
  if RG.MiscLineNow() == "books" then return bookRows(n, y, t) end
  return chainRows(n, y, t)
end

-- a book picked up, one handed in, the city reached: the card and the arrow move on
do
  local last
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "BAG_UPDATE_DELAYED", "QUEST_TURNED_IN", "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "ZONE_CHANGED_NEW_AREA", "PLAYER_LEVEL_UP" }) do pcall(f.RegisterEvent, f, e) end
  local function check(_, event)
    if event ~= "BAG_UPDATE_DELAYED" then plans = {} end
    if (RG.CardsOnly and RG.CardsOnly()) or not (RG.db and RG.TrackerView and RG.TrackerView() == "misc") or RG.MiscLineNow() ~= "books" then return end
    kept = nil
    local p = RG.LibraryPlan()
    local sig = p.sig .. ":" .. p.bank .. ":" .. tostring(p.cur) .. ":" .. tostring(p.due)
    if sig == last then return end
    last = sig
    if RG.db.libPick and p.state[RG.db.libPick] then RG.db.libPick = nil end
    forget()
    if RG.QueueTracker then RG.QueueTracker() end
  end
  f:SetScript("OnEvent", RG.PerfWrap and RG.PerfWrap("library books", check) or check)
end
