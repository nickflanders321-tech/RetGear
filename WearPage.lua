-- Waypath+ Gear > Current Gear: what you wear, with the Gear Guide beside it. (It was What I Wear, and the Gear Guide
-- a tab of its own with a list of rows; the user's review of 2026-12-05: "What I Wear should be renamed to Current Gear
-- and it can probably be combined with Gear Guide. The Gear Guide could just be the right panel suggesting all of the
-- items", and "making the gear on cards instead of rows like they still are in the gear guide".)
-- The page, drawn as Tier Sets and Gear Sets are: a title (your gear score, a dot a slot, how many slots are at their
-- best, your hit against the cap), then a tile a slot in the character sheet's order. A tile is what you wear there,
-- and under its rule what's next for the slot: the upgrade Waypath+ would go for and how you get it, in the tracker's
-- words ("Buy · Auction House"), with its gain in the corner; or, green, that nothing you can get beats it. Under the
-- tiles, the dungeons with the most upgrades for you.
-- Click a slot and the panel is its Gear Guide: every piece that beats what you wear there, from every source (the gear
-- lists, your bags and bank, the Auction House, crafts), the one the tracker goes for first and then the biggest gain,
-- a card each with where it comes from. Click one and the panel's buttons act on it (Equip now, Where to get it,
-- Preview). Click a dungeon for its upgrades and the quests to bring.
-- Weapon setup and Sim me are the chips along the top (the stat weights are in Settings, Gear). With a 2nd spec picked,
-- a switch along the top shows its set the same way (SecondSpec.lua's RG.SpecSet and RG.SpecGuide).
-- The data is GearPlus.lua's (RG.GearStatus, RG.GearBySource) and GearSources.lua's (RG.GearCandidates); the title is
-- BisPage.lua's and the tiles RaidUI.lua's. UI.lua's RENDER.gear, SHOWCASE.gear and ACTIONS.gear call these.
local _, RG = ...
local WP = {}
RG.WearPage = WP
local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY
local AMBER_T, TEAL_T = "|cffe0a84e", "|cff8fd3e3"
local floor, max, min = math.floor, math.max, math.min

local function K() return RG.UIKit end
local function S() return RG.UIState end
local function sz(n) return K().sz(n) end
local function refresh() if RG.RefreshUINow then RG.RefreshUINow() end end

-- the game's character window, read as a page: its left side top to bottom, its right side, the weapons (Gear Sets'
-- own order: one list for both pages)
local ORDER = (RG.BisPage and RG.BisPage.SHEET_ORDER) or { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
local GREENC, AMBERC, GOLDC, DIM, MUTE, INK = { 0.49, 0.788, 0.541 }, { 0.878, 0.659, 0.306 }, { 0.847, 0.71, 0.416 },
  { 0.69, 0.62, 0.48 }, { 0.604, 0.541, 0.416 }, { 0.949, 0.918, 0.847 }

local function slotName(inv, id) return RG.GoalSlotName and RG.GoalSlotName(inv, id) or (RG.SLOT_NAMES and RG.SLOT_NAMES[inv]) or "" end
local function idOf(link) return link and tonumber(link:match("item:(%d+)")) or nil end
local function gainText(d) return string.format("+%.0f", d or 0) end
local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
-- where a piece comes from, in a line
local function sourceLine(g)
  local t = RG.GearSourceText and RG.GearSourceText(g)
  if t and t ~= "" then return t end
  return tostring(g.src or g.how or "")
end
local function gName(g) return RG.ItemName(g.link or g.id) or g.name or ("Item " .. tostring(g.id)) end
-- a piece's name in its quality's colour, its quality, and its name plain (for a card in the panel)
local function colored(g)
  local name, _, q = RG.BisPage.itemTexts(g.id, g)
  local qc = RG.BisPage.qColor(q)
  local hex = qc and string.format("|cff%02x%02x%02x", qc[1] * 255, qc[2] * 255, qc[3] * 255) or "|cffffffff"
  return hex .. name .. "|r", q, name
end

-- ---------------------------------------------------------------------------
-- Where each slot stands
-- ---------------------------------------------------------------------------
-- { [inv] = { inv, link, id, score, st = "now" | "soon" | "best" | "bis" | "unused" | "none", next = { g, d, soon } } }
-- and the counts: now (an upgrade you can get at your level), soon (an upgrade later: a few levels off, or a Bind on
-- Pickup craft that waits for more skill), best (nothing better near your level), and the gear score
local function slots()
  local out, c = {}, { now = 0, soon = 0, best = 0, score = 0 }
  local ok, st = pcall(RG.GearStatus)
  local status = {}
  for _, e in ipairs(ok and st and st.slots or {}) do status[e.slot] = e end
  for _, inv in ipairs(RG.SLOT_ORDER) do
    local link = GetInventoryItemLink("player", inv)
    local e = status[inv] or {}
    local s = { inv = inv, link = link, id = idOf(link), score = link and RG.Score(link) or 0, next = e.next }
    c.score = c.score + s.score
    if e.next and e.next.soon then s.st = "now"; c.now = c.now + 1
    elseif e.next then s.st = "soon"; c.soon = c.soon + 1
    elseif e.best and not link and inv == 17 then s.st = "unused"   -- (an off hand beside a two-hander)
    elseif e.best then s.st = e.bis and "bis" or "best"; c.best = c.best + 1
    else s.st = "none" end
    out[inv] = s
  end
  -- (the two rings, the two trinkets: each knows the piece the other is going for)
  for a, b in pairs({ [11] = 12, [12] = 11, [13] = 14, [14] = 13 }) do
    local o = out[b]
    if out[a] and o and o.next and o.next.g then out[a].twin = o.next.g.id end
  end
  return out, c
end

-- the dungeons with upgrades for you (gear you can wear within 8 levels), the biggest total gain first:
-- { { zone, total, lvl, items = { { g, d } } } }
local dunCache, dunT
local function dungeons()
  -- (the page, its panel and its buttons all ask in one redraw: once is enough)
  local now = GetTime and GetTime() or 0
  if dunCache and dunT and now - dunT < 1 then return dunCache end
  local lvl = UnitLevel("player") or 1
  local cands = {}
  if RG.GearCandidates then cands = RG.GearCandidates() or {} end
  local by, seen = {}, {}
  for _, g in ipairs(cands) do
    if g.id and (g.how == "Dungeon" or g.how == "Chest") and g.zone and g.zone ~= "" and (g.lvl or 0) <= lvl + 8 and (g.lvl or 0) >= lvl - 15
      and not RG.OwnState(g.id) and not seen[g.id] then
      local d = RG.GuideDelta(g)
      if d and d > 0.5 then
        seen[g.id] = true
        local e = by[g.zone] or { zone = g.zone, total = 0, lvl = 99, items = {} }
        by[g.zone] = e
        e.lvl = min(e.lvl, g.lvl or 99)
        e.items[#e.items + 1] = { g = g, d = d }
      end
    end
  end
  local list = {}
  for _, e in pairs(by) do
    table.sort(e.items, function(a, b) return a.d > b.d end)
    -- the gain: the best piece for each slot (two rings, two trinkets), not three two-handers added up
    local used = {}
    for _, it in ipairs(e.items) do
      local gs = it.g.slot or "?"
      local room = (gs == "Ring" or gs == "Trinket") and 2 or 1
      if (used[gs] or 0) < room then used[gs] = (used[gs] or 0) + 1; e.total = e.total + it.d end
    end
    list[#list + 1] = e
  end
  table.sort(list, function(a, b) if a.total ~= b.total then return a.total > b.total end return a.zone < b.zone end)
  dunCache, dunT = list, now
  return list
end
local function questsFor(zone)
  local dq = RG.DUNGEON_QUESTS and RG.DUNGEON_QUESTS[zone]
  return dq and dq.quests or {}
end

-- the slot or dungeon picked: the one clicked, else the first upgrade you can get now, else your main hand
local function selected(all)
  local s = S()
  local w = s.wearSel
  if type(w) == "number" and all[w] then return w end
  if type(w) == "string" and w:match("^d:") then return w end
  for _, inv in ipairs(RG.GEAR_SLOT_ORDER or RG.SLOT_ORDER) do if all[inv] and all[inv].st == "now" then return inv end end
  return 16
end

-- what an upgrade for later waits for: its level ("35"; long: "level 35"), or, when you have the level, the skill of
-- the profession that makes it ("Tailoring 300": a Bind on Pickup craft. It read "at 57" at level 60.)
local function laterWhat(g, long)
  local lvl = UnitLevel("player") or 1
  if (g.lvl or 0) <= lvl and RG.CraftState then
    local _, prof, need = RG.CraftState(g)
    if prof then return prof .. " " .. tostring(need or "?") end
  end
  return (long and "level " or "") .. tostring(g.lvl or "?")
end
-- the badge over the panel for where a slot stands (both specs' pages)
local BADGE = { now = { "Upgrade now", GOLDC }, soon = { "Upgrade later", AMBERC }, best = { "At its best", GREENC }, bis = { "Best in slot", GREENC } }
-- "Next: <name>  +gain" for a tooltip, with what an upgrade for later waits for
local function nextLine(nx)
  if not nx then return nil end
  local g = nx.g
  return (nx.soon and GREEN or AMBER_T) .. "Next: " .. gName(g) .. (nx.d and ("  " .. gainText(nx.d)) or "") .. "|r"
    .. (nx.soon and "" or (GREY .. " at " .. laterWhat(g, true) .. "|r"))
end

-- ---------------------------------------------------------------------------
-- The Gear Guide for a slot: what beats what you wear there
-- ---------------------------------------------------------------------------
local PAIR = { [11] = true, [12] = true, [13] = true, [14] = true }
-- the gear lists' slot words a piece for this slot can have (your main hand: two-handers and one-handers both; the
-- off hand of someone who fights with two weapons: any one-hander)
local function wordsFor(inv)
  local gs = RG.GuideSlotFor and RG.GuideSlotFor(inv)
  local t = {}
  if gs then t[gs] = true end
  if inv == 16 then t["2H"], t["Main Hand"] = true, true end
  if inv == 17 then t["Off Hand"] = true end
  return t
end
local function order(list)
  table.sort(list, function(a, b)
    if (a.lead or false) ~= (b.lead or false) then return a.lead or false end
    if (a.now or false) ~= (b.now or false) then return a.now or false end
    if a.d ~= b.d then return a.d > b.d end
    if (a.g.lvl or 0) ~= (b.g.lvl or 0) then return (a.g.lvl or 0) > (b.g.lvl or 0) end
    return (a.g.id or 0) < (b.g.id or 0)
  end)
  return list
end
--- { { g, d, now, lead, mine }, ... } for a slot (s: its entry from slots()): every piece from every source (the gear
--- lists, your bags and bank, the Auction House, crafts) that beats what you wear there and you can wear within a few
--- levels. The one the tracker and the tile go for leads (RG.GearStatus's pick, or your own pick on Gear Sets), then
--- what you can get now, the biggest gain first, then what waits for a level or a skill. A slot where you wear its
--- best in slot gets none (GearGoals.lua: nothing more is suggested for it).
function WP.upgrades(inv, s)
  -- (a slot RG.GearStatus calls at its best has none either: its tile says so, and the two must agree. One of two
  -- rings would else list the piece the other ring is going for, the two slots of a pair never being sent after the
  -- same piece.)
  if not s or s.st == "bis" or s.st == "best" or s.st == "unused" then return {} end
  -- (the panel and its buttons both ask in one redraw: once is enough)
  local now = GetTime and GetTime() or 0
  local k = WP.upKeep
  if k and k.inv == inv and k.t == now and k.next == s.next and k.st == s.st and k.twin == s.twin then return k.list end
  local lvl = UnitLevel("player") or 1
  local words = wordsFor(inv)
  local bs = RG.Skill and RG.Skill("Blacksmithing") or 0
  local out, seen = {}, {}
  for _, g in ipairs(RG.GearCandidates and RG.GearCandidates() or RG.GUIDE or {}) do
    if g.id and not g.tip and g.slot and words[g.slot] and (g.lvl or 0) <= lvl + 6 and not (not g.live and RG.OwnState(g.id))
      and not (g.bs and bs < g.bs) then
      local d = RG.GuideDelta(g, PAIR[inv] and inv or nil)
      if d and d > 0.5 then
        -- (the same piece from two sources: the one in your bags or on the Auction House over the list's)
        local cur = seen[g.id]
        if not cur then
          cur = { g = g, d = d, now = RG.GearNow(g, lvl) and true or false }
          seen[g.id] = cur
          out[#out + 1] = cur
        elseif g.live and not cur.g.live then cur.g, cur.d, cur.now = g, d, true end
      end
    end
  end
  -- (a ring or a trinket: the piece the other slot of the pair is going for is that slot's)
  local twin = s.twin
  if twin and seen[twin] and not (s.next and s.next.g and s.next.g.id == twin) then
    for i = #out, 1, -1 do if out[i].g.id == twin then table.remove(out, i) end end
    seen[twin] = nil
  end
  local nx = s.next
  if nx and nx.g and nx.g.id then
    local cur = seen[nx.g.id]
    -- (your own pick for the slot may be on no list: it leads all the same. The card is the tile's piece exactly: its
    -- entry and its gain as RG.GearStatus has them)
    if not cur then cur = {}; out[#out + 1] = cur end
    cur.g, cur.d, cur.now = nx.g, nx.d or cur.d or 0, nx.soon and true or false
    cur.lead, cur.mine = true, nx.pick and true or false
  end
  local list = order(out)
  WP.upKeep = { inv = inv, t = now, next = s.next, st = s.st, twin = s.twin, list = list }
  return list
end

-- what getting a piece takes, as the tracker says it (GearTrack.lua's RG.GearDescribe): its words ("Buy · Auction
-- House"), its cost, and the errand itself. Kept while nothing changes: the page, its panel and its buttons all ask.
local howCache, howGen = {}, nil
local function howOf(g, inv, d)
  local gen = RG.Epoch and RG.Epoch() or nil
  if gen ~= howGen then howCache, howGen = {}, gen end
  local key = tostring(g) .. ":" .. tostring(inv)
  local h = howCache[key]
  if h == nil then
    local e = RG.GearDescribe and RG.GearDescribe(g, inv, d)
    if e and e.verb then
      h = { words = plain(e.verb) .. "  \194\183  " .. plain(e.place or ""), cost = e.cost and plain(e.cost) or nil, e = e }
    else
      h = { words = sourceLine(g) }
    end
    howCache[key] = h
  end
  return h
end
function WP.howReset() howCache = {} end

-- ---------------------------------------------------------------------------
-- The tiles
-- ---------------------------------------------------------------------------
-- A slot's tile. s: its entry (your main spec's from slots(), your 2nd spec's from slots2()); key: what the checks find
-- it as; onPick(inv): a click.
local function tileOf(s, sel, key, onPick, s2)
  local BP = RG.BisPage
  local W = BP.WORN
  local inv = s.inv
  local id = s.id or (s.p and s.p.id) or nil
  local slot = slotName(inv, id)
  local nx, st = s.next, s.st
  local d = { slot = slot, picked = sel == inv, pick = function() onPick(inv) end, srcs = {} }
  if id then
    local nm, _, q = BP.itemTexts(id)
    d.id, d.name, d.nameColor, d.icon = id, nm, BP.qColor(q) or INK, (RG.ItemIcon and RG.ItemIcon(id)) or 134400
  else
    d.name = (st == "unused" and ((s.why == "notset" and s2) and ("Not part of a " .. s2.name .. " set") or "Not used: the two-hander takes both hands"))
      or (s2 and "Nothing yet") or "Empty"
    d.nameColor, d.icon, d.flat, d.iconAlpha, d.iconEdge, d.tipTitle = MUTE, BP.emptyIcon(inv), true, 0.55, BP.C.ring, slot
  end
  local right, look = "", "todo"
  if nx and (st == "now" or st == "soon") then
    -- what's next for the slot: the piece, and how you get it (for later: what it waits for)
    local g = nx.g
    local un, _, uq = BP.itemTexts(g.id, g)
    right = nx.d and gainText(nx.d) or "Next"
    d.tag, d.tagColor = right, (st == "now") and GREENC or AMBERC
    local how = (st == "soon") and { words = "At " .. laterWhat(g, true) } or howOf(g, inv, nx.d)
    d.srcs = { { who = un, whoColor = BP.qColor(uq) or INK, tight = true, noTip = true, nowrap = true },
      { who = how.words, right = how.cost, whoColor = DIM, noTip = true } }
    d.tips = { nextLine(nx) }
    d.right = function() if RG.ShowItemSource then RG.ShowItemSource(g) end end
    if st == "soon" then right = right .. " at " .. laterWhat(g)
    elseif g.live == "bags" or g.live == "bank" then right = right .. " in your " .. g.live end
  elseif st == "bis" or st == "best" then
    look = "worn"
    right = (st == "bis") and "Best in slot" or "At its best"
    d.bg, d.edge, d.hair, d.slotColor = W.bg, W.edge, W.hair, GREENC
    d.srcs = { { who = right, whoColor = GREENC, center = true, noTip = true } }
    d.tips = { (st == "bis") and "Your best in slot: nothing more is suggested for it." or "Nothing near your level beats it." }
  elseif st == "unused" then
    look = "none"
    d.bg = W.emptyBg
    d.tips = { s.why == "notset" and d.name or "Your two-hander takes both hands." }
  else
    look = "empty"
    d.srcs = { { who = "Nothing for this slot yet", whoColor = MUTE, center = true, noTip = true } }
  end
  -- (the checks find a slot as its line)
  d.line = { key = key, slot = inv, itemID = id, title = d.name, right = right, state = st, look = look, picked = d.picked,
    next = nx and nx.g and gName(nx.g) or nil }
  return d
end
local function tilesRow(n, all, sel, key, onPick, s2)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "weartiles", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local tiles = {}
  for _, inv in ipairs(ORDER) do if all[inv] then tiles[#tiles + 1] = tileOf(all[inv], sel, key, onPick, s2) end end
  local h = RG.TierTileGrid and RG.TierTileGrid(k, c, tiles, sz(2), W, nil, RG.BisPage.TILE_OPTS) or 0
  for j = #tiles + 1, #c.items do c.items[j]:Hide() end
  r.h = h + sz(6)
  r:Show()
  return n
end

-- The title over the tiles: your gear score, a dot a slot (green: at its best; amber: its upgrade is in your bags or
-- bank; a ring: an upgrade to go and get) and how many are at their best; at the right of the label's line your hit
-- against the cap. (What the column in the middle of the sheet said, until the sheet went: the user's review of
-- 2026-12-05.) s2: your 2nd spec's set is on the page (its score, no hit).
local function titleRow(n, all, count, s2)
  local pips = {}
  for _, inv in ipairs(ORDER) do
    local s = all[inv]
    local st = s and s.st
    if st == "best" or st == "bis" then pips[#pips + 1] = 1
    elseif st == "now" or st == "soon" then
      local live = s.next and s.next.g and s.next.g.live
      pips[#pips + 1] = (st == "now" and (live == "bags" or live == "bank")) and 2 or 3
    end
  end
  local total = count.now + count.soon + count.best
  local m = RG.MainSpec and RG.MainSpec()
  local t = { key = "weartitle", pips = pips, count = count.best .. " of " .. total .. " at " .. (total == 1 and "its" or "their") .. " best",
    countColor = count.best > 0 and GREENC or DIM }
  t.label = s2 and (s2.name .. " set, your 2nd spec") or ((m and m.name and (m.name .. " gear")) or "Your gear")
  t.name = (s2 and (s2.name .. " Score ") or "Gear Score ") .. string.format("%.0f", count.score)
  -- hit against the cap (the hit your talents give is in it, read from them or set by hand: /wp talenthit)
  local cap = RG.db and RG.db.hitCap or 0
  if cap > 0 and RG.CurrentHit and not s2 then
    local hit = RG.CurrentHit() or 0
    local th, thBy = 0, nil
    if RG.TalentHitUsed then th, thBy = RG.TalentHitUsed() end
    t.side = string.format("Hit %.0f%% / %d%%", hit, cap)
      .. (((th or 0) > 0) and string.format("  \194\183  %s%% from %s", tostring(floor(th * 10 + 0.5) / 10), thBy == "talents" and "talents" or "what you set") or "")
    t.sideColor = hit >= cap and GREENC or DIM
  end
  t.line = { key = "weartitle", title = t.name, sub = t.label, right = t.count, side = t.side, now = count.now, soon = count.soon, best = count.best }
  return RG.BisPage.titleRow(n, t)
end

-- The dungeons with the most upgrades for you, under the slots: a tile each, as the slots are (they were three flat
-- cards, the last thing on the Gear tab that wasn't a tile). A tile: how much its upgrades add up to in the corner, the
-- dungeon's name, and under the rule how many upgrades it has for you (from which level, when that's above yours) and
-- the quests to pick up first. A click shows its upgrades in the panel.
local DUNGEON_C = { 0.765, 0.651, 0.941 }
local function dungeonRow(n, list, sel)
  local k = K()
  if #list == 0 then return n end
  n = n + 1; k.setHeader(k.getRow(n), "Dungeons with upgrades for you")
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "weardungeons", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local lvl = UnitLevel("player") or 1
  local tiles = {}
  for j = 1, min(3, #list) do
    local e = list[j]
    local key = "d:" .. e.zone
    local nq = #questsFor(e.zone)
    local ups = #e.items .. (#e.items == 1 and " upgrade" or " upgrades")
    local srcs = { { who = ups .. (e.lvl > lvl and (", from level " .. e.lvl) or ""), noTip = true } }
    if nq > 0 then srcs[#srcs + 1] = { who = nq .. (nq == 1 and " quest" or " quests") .. " to pick up first", whoColor = DIM, noTip = true } end
    tiles[#tiles + 1] = { name = e.zone, nameColor = DUNGEON_C, iconEdge = RG.BisPage.C.ring, icon = 136058, flat = true, slot = "Dungeon",
      tag = gainText(e.total), tagColor = GREENC, srcs = srcs, picked = sel == key, tipTitle = e.zone,
      tips = { ups .. " for you" .. (e.lvl > lvl and (", from level " .. e.lvl) or "") .. (nq > 0 and (". " .. nq .. (nq == 1 and " quest" or " quests") .. " to pick up first.") or ".") },
      pick = function() local s = S(); s.wearSel = key; s.wearOff = nil; refresh() end,
      line = { key = "weardungeon", title = e.zone, right = gainText(e.total), picked = sel == key } }
  end
  local opts = RG.BisPage.TILE_OPTS
  local h = RG.TierTileGrid and RG.TierTileGrid(k, c, tiles, sz(2), W, nil, { maxCols = opts.maxCols, minW = opts.minW, icon = opts.icon }) or 0
  for j = #tiles + 1, #c.items do c.items[j]:Hide() end
  r.h = h + sz(6)
  r:Show()
  return n
end

-- ---------------------------------------------------------------------------
-- Your 2nd spec's set (SecondSpec.lua) on the same page: the best piece you own for each slot, and the next one on
-- its list. A switch along the top shows it (the user's pick, 2026-12-04: the 2nd Spec tab is gone, the specs are
-- picked in Settings, This character). Each slot says where it stands as on your main spec's page: the same tiles, the
-- same title, the same panel. (It counted the slots you had any piece for, "Collected 15 of 17", and coloured a card
-- by where its piece was: the user's report of 2026-12-04.)
-- ---------------------------------------------------------------------------
-- the 2nd spec on show (nil: your main spec's gear)
function WP.second()
  if not S().gearSpec2 then return nil end
  local s = RG.SecondSetOn and RG.SecondSetOn() and RG.SecondSpecActive and RG.SecondSpecActive()
  return s or nil
end
--- the switch between your main spec and your 2nd spec, added to a page's chips (none without a 2nd spec)
function WP.specChips(chips)
  chips = chips or {}
  local s = RG.SecondSetOn and RG.SecondSetOn() and RG.SecondSpecActive and RG.SecondSpecActive()
  if not s then return chips end
  local m = RG.MainSpec and RG.MainSpec()
  local two = WP.second() ~= nil
  chips[#chips + 1] = { m and m.name or "Main spec", on = not two, fn = function() S().gearSpec2, S().wearOff = nil, nil; refresh() end,
    tip = "Your main spec, the one you level as: what you wear and its upgrades." }
  chips[#chips + 1] = { s.name, on = two, fn = function() S().gearSpec2, S().wearOff = true, nil; refresh() end,
    tip = "Your 2nd spec: the " .. s.name .. " set Waypath+ collects for dual spec, the best piece you own for each slot by " .. s.name .. "'s stat values "
      .. "(worn, in your bags or in your bank: open your bank once so Waypath+ remembers it). Its pieces are marked in your bags and never sold. "
      .. "(Pick the specs in Settings, This character.)" }
  return chips
end
--- open Current Gear on your 2nd spec's set
function RG.ShowSecondSet()
  S().gearSpec2 = true
  if RG.ShowTab then RG.ShowTab("gear") end
end
--- open Current Gear on a slot (the tracker's Gear Guide: a right-click on one of its lines)
function RG.ShowGearSlot(slot)
  local s = S()
  s.gearSpec2 = nil
  if type(slot) == "number" then s.wearSel = slot end
  if RG.ShowTab then RG.ShowTab("gear") end
end

-- where each of the set's slots is on the page: its slot in the set, and which of two (rings, trinkets)
local SET_SLOT = { [1] = { "Head", 1 }, [2] = { "Neck", 1 }, [3] = { "Shoulder", 1 }, [15] = { "Back", 1 }, [5] = { "Chest", 1 },
  [9] = { "Wrist", 1 }, [10] = { "Hands", 1 }, [6] = { "Waist", 1 }, [7] = { "Legs", 1 }, [8] = { "Feet", 1 }, [11] = { "Ring", 1 },
  [12] = { "Ring", 2 }, [13] = { "Trinket", 1 }, [14] = { "Trinket", 2 }, [16] = { "Main Hand", 1 }, [17] = { "Off Hand", 1 }, [18] = { "Ranged", 1 } }
local WHERE = { worn = "wearing it", bags = "in your bags", bank = "in your bank" }
local function listSlot(g) return g.slot == "Two-Hand" and "Main Hand" or g.slot end
-- the next piece on the spec's list for a slot: not yours yet, better than the set's (skip: ids another slot of the
-- set already wants). The best you can get now (your level, and the skill for a Bind on Pickup craft: RG.GearNow, as
-- for your main spec); else the first within 5 levels. Returns it, its gain (nil when the game hasn't told us the item
-- yet: the list's own score ranks it) and whether you can get it now.
local function canNow(g, lvl)
  if RG.GearNow then return RG.GearNow(g, lvl) end
  return (g.lvl or 0) <= lvl
end
local function nextFor(s, slot, p, lvl, skip)
  local best, bestSc, bestD, soon, soonD
  for _, g in ipairs(RG.SpecGuide(s)) do
    if listSlot(g) == slot and (g.lvl or 0) <= lvl + 5 and not RG.OwnState(g.id) and not skip[g.id] then
      local link = select(2, RG.ItemInfo(g.id))
      local sc = link and RG.SpecScore(link, s) or (g.score or 0)
      local d = link and (sc - (p and p.score or 0)) or nil
      if not p or not link or sc > p.score + 0.5 then
        if canNow(g, lvl) then
          if not best or sc > bestSc then best, bestSc, bestD = g, sc, d end
        elseif not soon then soon, soonD = g, d end
      end
    end
  end
  if best then return best, bestD, true end
  return soon, soonD, false
end
-- { [inv] = { inv, slot, p (the set's piece), st = "now" | "soon" | "best" | "none" | "unused", why, next = { g, d, soon } } }
-- and the counts, as your main spec's: now, soon, best, score
local function slots2(s)
  local lvl = UnitLevel("player") or 1
  local set, total = RG.SpecSet()
  local inSet = {}
  for _, sl in ipairs(RG.SpecSlots(s)) do inSet[sl] = true end
  local mh = set["Main Hand"] and set["Main Hand"][1]
  local twoHand = mh and RG.EquipLoc(mh.link) == "INVTYPE_2HWEAPON"
  local out, c, skip = {}, { now = 0, soon = 0, best = 0, score = total }, {}
  for _, inv in ipairs(ORDER) do
    local slot, k = SET_SLOT[inv][1], SET_SLOT[inv][2]
    local e = { inv = inv, slot = slot }
    if not inSet[slot] then e.st, e.why = "unused", "notset"
    elseif slot == "Off Hand" and twoHand then e.st, e.why = "unused", "twohand"
    else
      local p = set[slot] and set[slot][k]
      e.p = p
      local g, d, now = nextFor(s, slot, p, lvl, skip)
      if g then skip[g.id] = true; e.next = { g = g, d = d, soon = now } end
      if e.next and e.next.soon then e.st = "now"; c.now = c.now + 1
      elseif e.next then e.st = "soon"; c.soon = c.soon + 1
      elseif p then e.st = "best"; c.best = c.best + 1
      else e.st = "none" end
    end
    out[inv] = e
  end
  -- (the two rings, the two trinkets: each knows the piece the other is going for)
  for a, b in pairs({ [11] = 12, [12] = 11, [13] = 14, [14] = 13 }) do
    local o = out[b]
    if out[a] and o and o.next and o.next.g then out[a].twin = o.next.g.id end
  end
  return out, c
end
local function selected2(all)
  local w = S().wearSel2
  if type(w) == "number" and all[w] then return w end
  for _, inv in ipairs(ORDER) do if all[inv].st == "now" then return inv end end
  for _, inv in ipairs(ORDER) do if all[inv].st == "none" then return inv end end
  return 16
end
--- the 2nd spec's Gear Guide for a slot (e: its entry from slots2()): every piece on its list within a few levels that
--- beats the set's piece, the one its tile names first, then what you can get now by gain, then what waits. A piece the
--- game hasn't sent yet joins once it has: the page redraws then.
function WP.upgrades2(s, e)
  if not e or e.st == "unused" or e.st == "best" then return {} end
  local lvl = UnitLevel("player") or 1
  local bs = RG.Skill and RG.Skill("Blacksmithing") or 0
  local out, seen = {}, {}
  for _, g in ipairs(RG.SpecGuide(s)) do
    if g.id and listSlot(g) == e.slot and (g.lvl or 0) <= lvl + 5 and not (g.bs and bs < g.bs) and not RG.OwnState(g.id) and not seen[g.id]
      and not (e.twin == g.id and not (e.next and e.next.g and e.next.g.id == g.id)) then
      local link = select(2, RG.ItemInfo(g.id))
      if not link and RG.RequestItem then RG.RequestItem(g.id) end
      local d = link and (RG.SpecScore(link, s) - (e.p and e.p.score or 0)) or nil
      if d and d > 0.5 then
        seen[g.id] = true
        out[#out + 1] = { g = g, d = d, now = canNow(g, lvl) and true or false, spec2 = s }
      end
    end
  end
  local nx = e.next
  if nx and nx.g and nx.g.id then
    for _, u in ipairs(out) do if u.g.id == nx.g.id then u.lead = true end end
  end
  return order(out)
end

-- ---------------------------------------------------------------------------
-- The page
-- ---------------------------------------------------------------------------
-- how scores are weighed: your weapon setup (and a Ret Paladin's build); and Sim me
local function setupChips(n)
  local k = K()
  local chips = WP.specChips()
  local setups = RG.WeaponSetupChoices and RG.WeaponSetupChoices()
  if setups then
    local cur = RG.WeaponSetup and RG.WeaponSetup()
    for _, o in ipairs(setups) do
      local key = o.key
      chips[#chips + 1] = { o.label, on = key == cur, fn = function() RG.SetWeaponSetup(key) end,
        tip = "Your weapon setup: the weapon lists and upgrade scores follow how you fight." }
    end
  end
  local ms = RG.MainSpec and RG.MainSpec()
  if RG.PLAYER_CLASS == "PALADIN" and RG.SetRetBuild and ms and ms.key == "ret" and RG.RET_BUILDS then
    local cur = RG.RetBuild()
    for _, b in ipairs(RG.RET_BUILDS) do
      local key = b.key
      chips[#chips + 1] = { b.label, on = key == cur, fn = function() RG.SetRetBuild(key) end,
        tip = "The WoW Forever simulator (wowsims) weighs Ret gear differently for each build. Weights you set yourself stay." }
    end
  end
  -- (the stat weights were a chip here: they're in Settings, Gear now, the user's call of 2026-12-04)
  -- your character for the WoW Forever simulator (SimExport.lua)
  if RG.SimExport then
    chips[#chips + 1] = { "Sim me", fn = function() RG.SimExport.show() end,
      tip = "Your gear, talents, race and professions for the WoW Forever simulator (wowsims). Copy the text, open the sim's page for your spec, then Import > Addon and paste: it simulates your real DPS." }
  end
  if #chips > 0 then n = n + 1; RG.UIChips(k.getRow(n), chips) end
  return n
end
-- your 2nd spec's chips: the switch, and its set for the simulator, as Sim me does what you wear (SimExport.lua)
local function setupChips2(n, s)
  local k = K()
  local chips = WP.specChips()
  if RG.SimExport then
    chips[#chips + 1] = { "Sim me", fn = function()
        local links = {}
        for inv, e in pairs((slots2(s))) do links[inv] = e.p and e.p.link or nil end
        RG.SimExport.show(s, links)
      end,
      tip = "Your " .. s.name .. " set, race and professions for the WoW Forever simulator (wowsims), with your talents when you're in " .. s.name .. " now. "
        .. "Copy the text, open the sim's page for the spec, then Import > Addon and paste." }
  end
  n = n + 1; RG.UIChips(k.getRow(n), chips)
  return n
end

-- a click on a slot: it's the one the panel shows, from the top of its list
local function pickSlot(inv) local s = S(); s.wearSel = inv; s.wearOff = nil; refresh() end
local function pickSlot2(inv) local s = S(); s.wearSel2 = inv; s.wearOff = nil; refresh() end

function WP.render()
  local s2 = WP.second()
  if s2 then
    local n = setupChips2(0, s2)
    local all, count = slots2(s2)
    n = titleRow(n, all, count, s2)
    n = tilesRow(n, all, selected2(all), "wearslot2", pickSlot2, s2)
    return n
  end
  local n = setupChips(0)
  local all, count = slots()
  local list = dungeons()
  local sel = selected(all)
  n = titleRow(n, all, count)
  n = tilesRow(n, all, sel, "wearslot", pickSlot)
  n = dungeonRow(n, list, sel)
  return n
end

-- ---------------------------------------------------------------------------
-- The panel and its buttons
-- ---------------------------------------------------------------------------
local function pickedDungeon(sel)
  if type(sel) ~= "string" then return nil end
  local zone = sel:sub(3)
  for _, e in ipairs(dungeons()) do if e.zone == zone then return e end end
  return nil
end
-- the upgrade of a slot's list the panel's buttons act on: the one you clicked, else the first (the one its tile names)
local function pickedUpgrade(list, key)
  local want = S().wearUp and S().wearUp[key]
  for _, u in ipairs(list) do if u.g.id == want then return u end end
  return list[1]
end
local function linkOf(g) return select(2, RG.ItemInfo(g.link or g.id)) end
-- The Gear Guide in the panel: a card an upgrade (its icon with the item's tooltip, its name, how you get it, its gain),
-- the picked one edged in gold. As many as fit; a line under them brings the next ones.
--   key: the slot's (the piece you picked in its list, and how far down it you are, are kept by it); label: the
--   words over the cards
local function guideLines(spec, list, key, label, s2)
  local s = S()
  local picked = pickedUpgrade(list, key)
  local off = (s.wearOff and s.wearOff.key == key and s.wearOff.at) or 0
  if off >= #list then off = 0 end
  local lines = {}
  for i = off + 1, #list do
    local u = list[i]
    local g = u.g
    local cname, q, name = colored(g)
    local bis = (RG.IsBis and RG.IsBis(g, s2 and s2.key)) or (g.id and RG.BisEntry and RG.BisEntry(g.id, s2 and s2.key) ~= nil)
    local how
    if not u.now then how = "At " .. laterWhat(g, true)
    else
      local h = howOf(g, key, u.d)
      how = h.words .. (h.cost and ("  \194\183  " .. h.cost) or "")
    end
    if g.slot == "2H" and key == 16 and not s2 then how = "Two-hander  \194\183  " .. how end
    local id = g.id
    lines[#lines + 1] = { card = true, itemID = id, icon = (RG.ItemIcon and RG.ItemIcon(id)) or 134400, quality = q, sel = picked == u,
      text = cname .. (bis and (GOLD .. "  BiS|r") or "") .. (u.mine and (TEAL_T .. "  Your pick|r") or "") .. "\n" .. GREY .. how .. "|r",
      right = (u.now and GREEN or AMBER_T) .. gainText(u.d) .. "|r",
      fn = function() s.wearUp = s.wearUp or {}; s.wearUp[key] = id; refresh() end,
      rightFn = function() if RG.ShowItemSource then RG.ShowItemSource(g) end end,
      tip = GOLD .. "Click:|r the buttons above act on it  \194\183  " .. GOLD .. "Right-click:|r where it comes from",
      line = { key = "wearup", slot = key, itemID = id, title = name, right = gainText(u.d), now = u.now, lead = u.lead or false, picked = picked == u } }
  end
  spec.label = label
  spec.lines = lines
  -- (the panel says how many fitted; the line under them brings the rest, and the best back)
  local total = #list
  spec.footer = function(shown)
    local left = total - off - shown
    if left > 0 then
      return { text = "Show " .. left .. " more", fn = function() s.wearOff = { key = key, at = off + max(1, shown) }; refresh() end }
    elseif off > 0 then
      return { text = "Back to the best", fn = function() s.wearOff = nil; refresh() end }
    end
    return nil
  end
  return picked
end

local function panel2(s)
  local BP = RG.BisPage
  local all = slots2(s)
  local inv = selected2(all)
  local e = all[inv]
  local lvl = UnitLevel("player") or 1
  local slot = slotName(inv, e.p and e.p.id)
  local spec
  if e.p then
    local name, _, q = BP.itemTexts(e.p.id)
    spec = { icon = RG.ItemIcon and RG.ItemIcon(e.p.id) or 134400, itemID = e.p.id, quality = q, title = name, titleColor = BP.qColor(q),
      sub = slot .. "  ·  " .. WHERE[e.p.where] }
  else
    spec = { icon = BP.emptyIcon(inv), flat = true, title = slot,
      sub = e.why == "twohand" and "Your " .. s.name .. " two-hander takes both hands." or (e.why == "notset" and ("Not part of a " .. s.name .. " set.") or ("Nothing for your " .. s.name .. " set yet")) }
  end
  local bd = BADGE[e.st]
  if bd then spec.badge = { text = bd[1], color = bd[2] } end
  local nx = e.next
  spec.stats = { { "Score", e.p and string.format("%.0f", e.p.score) or "-" }, { "Next", nx and (nx.d and gainText(nx.d) or "?") or "-", nx and (nx.soon and GREENC or AMBERC) or nil },
    { "At level", nx and tostring(nx.g.lvl or "?") or "-" } }
  if e.st == "unused" then return spec end
  local list = WP.upgrades2(s, e)
  if #list > 0 then
    guideLines(spec, list, inv, "Upgrades for your " .. s.name .. " set", s)
  else
    spec.label = "Upgrades for your " .. s.name .. " set"
    spec.lines = { { text = nx and (gName(nx.g) .. "\n" .. GREY .. "At " .. laterWhat(nx.g, true) .. "|r")
      or (e.p and "Nothing near your level beats it." or ("Nothing on the list near your level yet: any piece with " .. tostring(s.stats or ""):match("^[^,]*") .. " will do.")),
      fn = nx and function() RG.ShowItemSource(nx.g) end or nil } }
  end
  -- the spec's list for the slot around your level
  local l2 = {}
  for _, g in ipairs(RG.SpecGuide(s)) do
    if listSlot(g) == e.slot and (g.lvl or 0) <= lvl + 10 and (g.lvl or 0) >= lvl - 12 then
      local own = RG.OwnState(g.id)
      local right = (own == "equipped" and (GREEN .. "wearing it|r")) or (own and (GREEN .. "saved|r"))
        or ((g.lvl or 0) > lvl and (GREY .. "level " .. g.lvl .. "|r")) or (GOLD .. "go get it|r")
      l2[#l2 + 1] = { text = gName(g) .. "\n" .. GREY .. sourceLine(g) .. "|r", right = right, fn = function() RG.ShowItemSource(g) end,
        tip = "Click: where it drops, who gives it or how to make it." }
    end
  end
  while #l2 > 6 do table.remove(l2, 1) end
  if #l2 > 0 then spec.label2, spec.count2, spec.lines2 = "On the " .. s.name .. " list near your level", "", l2 end
  return spec
end

local function actions2(s)
  local all = slots2(s)
  local inv = selected2(all)
  local e = all[inv]
  local list = (e and e.st ~= "unused") and WP.upgrades2(s, e) or {}
  local up = pickedUpgrade(list, inv)
  local g = (up and up.g) or (e and e.next and e.next.g) or nil
  local acts = {}
  local link = g and linkOf(g)
  acts[#acts + 1] = { "Where to get it", function() if g then RG.ShowItemSource(g, { note = GOLD .. "For your " .. s.name .. " " .. e.slot .. "|r" }) end end,
    "Where it drops, who gives it or how to make it, with the arrow.", off = not g }
  acts[#acts + 1] = { "Preview", function() if link and DressUpItemLink then DressUpItemLink(link) end end, "Try it on in the dressing room.", off = not link }
  local _, total = RG.SpecSet()
  local m = RG.MainSpec and RG.MainSpec()
  local wearing = RG.db and RG.db.wearingHeal
  acts[#acts + 1] = { wearing and ("Put " .. (m and m.name or "main") .. " back on") or ("Equip the " .. s.name .. " set"), function() if RG.SwapGear then RG.SwapGear() end; refresh() end,
    wearing and "Re-equips the gear you wore before the swap (/wp gear 1)." or ("Puts on the best " .. s.name .. " piece from your bags for each slot and remembers what you wore (/wp gear 2)."),
    off = total <= 0 and not wearing }
  return acts
end

function WP.panel()
  local s2 = WP.second()
  if s2 then return panel2(s2) end
  local all = slots()
  local sel = selected(all)
  local lvl = UnitLevel("player") or 1
  if type(sel) == "string" then
    local e = pickedDungeon(sel)
    if not e then S().wearSel = nil; return { icon = 136058, flat = true, title = sel:sub(3), sub = "No upgrades for you here any more." } end
    local lines = {}
    for _, it in ipairs(e.items) do
      local g = it.g
      local slot = (K().slotLabel and K().slotLabel[g.slot]) or g.slot or ""
      local cname, q = colored(g)
      lines[#lines + 1] = { card = true, itemID = g.id, icon = (RG.ItemIcon and RG.ItemIcon(g.id)) or 134400, quality = q,
        text = cname .. "\n" .. GREY .. slot .. "  ·  " .. tostring(g.src or "") .. ((g.lvl or 0) > lvl and ("  ·  level " .. g.lvl) or "") .. "|r",
        right = gainText(it.d), fn = function() RG.ShowItemSource(g) end, tip = "Click: where it drops." }
    end
    local spec = { icon = 136058, flat = true, title = e.zone, sub = #e.items .. (#e.items == 1 and " upgrade" or " upgrades") .. " for you" .. (e.lvl > lvl and ("  ·  from level " .. e.lvl) or ""),
      stats = { { "Upgrades", tostring(#e.items) }, { "Gain", gainText(e.total), GREENC }, { "From", "level " .. tostring(e.lvl) } },
      label = "Its upgrades for you", lines = lines }
    local qs = {}
    for _, q in ipairs(questsFor(e.zone)) do
      local wp = q.wp
      qs[#qs + 1] = { text = tostring(q[1]) .. ((q[2] and q[2] ~= "") and ("\n" .. GREY .. q[2] .. "|r") or ""),
        fn = wp and function() RG.Follow(wp) end or nil, tip = wp and "Click: the arrow to the quest giver." or nil }
    end
    if #qs > 0 then spec.label2, spec.count2, spec.lines2 = "Quests to pick up first", "", qs end
    return spec
  end
  local s = all[sel]
  local BP = RG.BisPage
  local slot = slotName(sel, s.id)
  local spec
  if s.id then
    local name, _, q = BP.itemTexts(s.id)
    spec = { icon = RG.ItemIcon and RG.ItemIcon(s.id) or 134400, itemID = s.id, quality = q, title = name, titleColor = BP.qColor(q),
      sub = slot .. "  ·  equipped", bis = RG.BisEntry and RG.BisEntry(s.id) ~= nil, tier = RG.TierOfItem and RG.TierOfItem(s.id) or nil }
  else
    spec = { icon = BP.emptyIcon(sel), flat = true, title = slot, sub = s.st == "unused" and "Your two-hander takes both hands." or "Nothing in this slot" }
  end
  local bd = BADGE[s.st]
  if bd then spec.badge = { text = bd[1], color = bd[2] } end
  local nx = s.next
  spec.stats = { { "Score", string.format("%.0f", s.score) }, { "Next", nx and gainText(nx.d) or "-", nx and (nx.soon and GREENC or AMBERC) or nil },
    { "At level", nx and tostring(nx.g.lvl or "?") or "-" } }
  -- the Gear Guide for the slot
  local list = WP.upgrades(sel, s)
  if #list > 0 then
    guideLines(spec, list, sel, "Upgrades for your " .. slot:lower())
  else
    spec.label = "Upgrades for your " .. slot:lower()
    spec.lines = { { text = (s.st == "unused" and "Nothing goes here with a two-hander.") or (s.st == "bis" and "You wear its best in slot: nothing more is suggested for it.")
      or (s.link and "Nothing near your level beats it." or "Nothing for this slot near your level yet.") } }
  end
  -- a slot with nothing to get: the best piece from each kind of source for it, to see what else there is (with
  -- upgrades, the cards above are every one of them, from every source)
  local gs = RG.GuideSlotFor and RG.GuideSlotFor(sel)
  if gs and RG.GearBySource and s.st ~= "unused" and #list == 0 then
    local by = RG.GearBySource(gs, sel)
    local groups = {}
    for _, grp in ipairs(RG.SOURCE_GROUPS or {}) do if by[grp] then groups[#groups + 1] = grp end end
    table.sort(groups, function(a, b)
      local x, y = by[a], by[b]
      if (x.now or false) ~= (y.now or false) then return x.now or false end
      return x.d > y.d
    end)
    local l2 = {}
    for _, grp in ipairs(groups) do
      if #l2 >= 6 then break end
      local b = by[grp]
      local g = b.g
      local right = (b.own == "equipped" and (GREEN .. "wearing it|r")) or (b.own and (AMBER_T .. "in your bags|r"))
        or (b.d > 0.5 and ((b.now and GREEN or AMBER_T) .. gainText(b.d) .. "|r")) or (GREY .. "no better|r")
      l2[#l2 + 1] = { text = GOLD .. grp .. "|r  " .. gName(g) .. "\n" .. GREY .. sourceLine(g) .. ((g.lvl or 0) > lvl and ("  ·  level " .. g.lvl) or "") .. "|r",
        right = right, fn = function() RG.ShowItemSource(g) end, tip = "Click: where it drops, who gives it or how to make it." }
    end
    if #l2 > 0 then spec.label2, spec.count2, spec.lines2 = "The best from each source", "", l2 end
  end
  return spec
end

function WP.actions()
  local s2 = WP.second()
  if s2 then return actions2(s2) end
  local all = slots()
  local sel = selected(all)
  if type(sel) == "string" then
    local e = pickedDungeon(sel)
    if not e then return nil end
    local zone = e.zone
    local ew = RG.WAYPOINTS and RG.WAYPOINTS.dungeons and RG.WAYPOINTS.dungeons[zone]
    local list = {}
    if RG.ShowDungeon and RG.DungeonPage and RG.DungeonPage.entry and RG.DungeonPage.entry(zone) then
      list[#list + 1] = { "Open its dungeon page", function() RG.ShowDungeon(zone) end, "Its bosses, loot and quests." }
    end
    list[#list + 1] = { "Show the entrance", function() if ew then RG.PinWaypoint(ew) end end, "Pin the entrance on your map.", off = not ew }
    return list
  end
  local s = all[sel]
  -- the upgrade picked in the panel's list: the first (the one the slot's tile names) until you click another
  local up = s and pickedUpgrade(WP.upgrades(sel, s), sel) or nil
  local g = up and up.g
  local list = {}
  if g and g.live == "bags" and up.now then
    local slot = sel
    list[#list + 1] = { "Equip now", function() RG.GearEquip(g, slot); refresh() end, "Put it on (out of combat)." }
  end
  local link = g and linkOf(g)
  list[#list + 1] = { "Where to get it", function() if g then RG.ShowItemSource(g, { note = GREEN .. gainText(up.d) .. "|r" .. GREY .. " over what you wear|r" }) end end,
    "Where it drops, who gives it or how to make it, with the arrow.", off = not g }
  list[#list + 1] = { "Preview", function() if link and DressUpItemLink then DressUpItemLink(link) end end, "Try it on in the dressing room.", off = not link }
  return list
end
