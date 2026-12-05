-- Waypath+ Gear > What I Wear as the character sheet (the user's ask, 2026-12-04: "rebuild to look more like the
-- other new gear pages"; the Gear redesign canvas's "What I Wear" board, built as mocked). What you wear, slot by slot,
-- where the game's character window has the slots, the weapons under them. Each slot says where it stands: at its best
-- (green, a tick), an upgrade you can get now (+gain), or an upgrade later (+gain at the level, or the skill of the
-- profession that makes it, it waits for). In the middle: your gear score, how many slots are at their best, an
-- upgrade now or later (later only while there is one), and hit against the cap. Under the sheet, the dungeons with the most
-- upgrades for you. Click a slot and the panel shows what you wear there, its next upgrade, and the best piece from each
-- kind of source; click a dungeon for its upgrades and the quests to bring. Weapon setup and Sim me are the chips along
-- the top (the stat weights are in Settings, Gear: the user moved them there, 2026-12-04). The data is GearPlus.lua's (RG.GearStatus, RG.GearBySource); the cards are BisPage.lua's. UI.lua's
-- RENDER.gear, SHOWCASE.gear and ACTIONS.gear call these. With a 2nd spec picked, a switch along the top shows its set
-- on the same sheet instead, each slot saying where it stands the same way (SecondSpec.lua's RG.SpecSet; the Gear Guide
-- has the switch too).
local _, RG = ...
local WP = {}
RG.WearPage = WP
local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY
local AMBER_T, PURPLE_T = "|cffe0a84e", "|cffc3a6f0"
local floor, max, min = math.floor, math.max, math.min

local function K() return RG.UIKit end
local function S() return RG.UIState end
local function sz(n) return K().sz(n) end
local function refresh() if RG.RefreshUINow then RG.RefreshUINow() end end

-- the game's character window: its left column, its right column, the weapons under them (as Best in Slot's)
local LEFT = { 1, 2, 3, 15, 5, 9, 10 }
local RIGHT = { 6, 7, 8, 11, 12, 13, 14 }
local WEAPONS = { 16, 17, 18 }
local GREENC, AMBERC, GOLDC, DIM, MUTE, INK = { 0.49, 0.788, 0.541 }, { 0.878, 0.659, 0.306 }, { 0.847, 0.71, 0.416 },
  { 0.69, 0.62, 0.48 }, { 0.604, 0.541, 0.416 }, { 0.949, 0.918, 0.847 }

local function slotName(inv, id) return RG.GoalSlotName and RG.GoalSlotName(inv, id) or (RG.SLOT_NAMES and RG.SLOT_NAMES[inv]) or "" end
local function idOf(link) return link and tonumber(link:match("item:(%d+)")) or nil end
local function gainText(d) return string.format("+%.0f", d or 0) end
-- where a piece comes from, in a line
local function sourceLine(g)
  local t = RG.GearSourceText and RG.GearSourceText(g)
  if t and t ~= "" then return t end
  return tostring(g.src or g.how or "")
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

-- ---------------------------------------------------------------------------
-- The sheet
-- ---------------------------------------------------------------------------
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
-- the badge over the panel for where a slot stands (both specs' sheets)
local BADGE = { now = { "Upgrade now", GOLDC }, soon = { "Upgrade later", AMBERC }, best = { "At its best", GREENC }, bis = { "Best in slot", GREENC } }
-- a slot's card by where it stands: its look (BisPage.lua's LOOK, by name), the word at the right, and its colours.
-- Your main spec's sheet and your 2nd spec's paint their cards with it, so green means the same on both: nothing near
-- your level beats it (the 2nd spec's sheet coloured a card by where its piece was, so every piece you wore looked at
-- its best, upgrades and all: the user's screenshots of 2026-12-04). nx.d is nil while the game hasn't told us the item.
local function cardOf(st, nx)
  local gain = nx and (nx.d and gainText(nx.d) or "Next")
  if st == "now" then
    return "bags", gain .. ((nx.g.live == "bags" or nx.g.live == "bank") and (" in your " .. nx.g.live) or ""), GREENC, GOLDC
  elseif st == "soon" then
    return "todo", gain .. " at " .. laterWhat(nx.g), AMBERC, DIM
  elseif st == "bis" then return "worn", "Best in slot", GREENC, nil
  elseif st == "best" then return "worn", "At its best", GREENC, nil
  elseif st == "unused" then return "none", "", nil, nil end
  return "empty", "", nil, nil
end
-- "Next: <name>  +gain" for a tooltip, with what an upgrade for later waits for
local function nextLine(nx)
  if not nx then return nil end
  local g = nx.g
  local name = (RG.ItemInfo(g.link or g.id)) or g.name or ("Item " .. tostring(g.id))
  return (nx.soon and GREEN or AMBER_T) .. "Next: " .. name .. (nx.d and ("  " .. gainText(nx.d)) or "") .. "|r"
    .. (nx.soon and "" or (GREY .. " at " .. laterWhat(g, true) .. "|r"))
end
local function slotLines(s)
  local nx = s.next
  if not nx then
    if s.st == "unused" then return { "Your two-hander takes both hands." } end
    return { s.link and "Nothing near your level beats it." or "Nothing for this slot near your level yet." }
  end
  return { nextLine(nx) }
end
local function placeSlot(c, i, s, x, y, width, h, sel)
  local BP = RG.BisPage
  local b = BP.card(c, i)
  local lookKey, chip, chipC, slotC = cardOf(s.st, s.next)
  local look = BP.LOOK[lookKey]
  local slot = slotName(s.inv, s.id)
  local name, nameC
  if s.id then
    local nm, _, q = BP.itemTexts(s.id)
    name, nameC = nm, BP.qColor(q)
  elseif s.st == "unused" then name, nameC = "Not used: the two-hander takes both hands", MUTE
  else name, nameC = "Empty", MUTE end
  local inv = s.inv
  BP.paint(b, { inv = inv, id = s.id, slot = slot, name = name, nameC = nameC, look = look, owned = s.id ~= nil,
    tick = s.st == "best" or s.st == "bis", chip = chip, chipC = chipC, slotC = slotC, sel = sel,
    -- (an empty slot's tooltip has no item: its name line says what's next)
    info = { inv = inv, id = s.id, slot = slot, name = s.id and name or (name .. "\n" .. slotLines(s)[1]), lines = slotLines(s), clickTip = "its next upgrade",
      select = function() S().wearSel = inv; refresh() end } }, width, h)
  -- (the checks find a slot as its line)
  b.line = { key = "wearslot", slot = inv, title = name, right = chip, state = s.st, look = lookKey, picked = sel }
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", x, -y); b:Show()
end

-- the middle of the sheet: the gear score and where the slots stand
local function text(m, key, font, size, color, justify)
  local fs = m[key]
  if not fs then fs = m:CreateFontString(nil, "OVERLAY"); m[key] = fs end
  fs:SetJustifyH(justify or "CENTER")
  font(fs, sz(size)); fs:SetTextColor(color[1], color[2], color[3], 1)
  fs:Show()
  return fs
end
-- (s: the 2nd spec's set is on the sheet: its score, the same counts, no hit line)
-- (across: on top of a narrow sheet, the score at the left and the bar, the counts and the hit beside it: BisPage.lua's
-- BP.sheetLayout. Returns its height.)
local function middle(c, x, width, height, count, s, across)
  local m = c.mid
  if not m then
    m = CreateFrame("Frame", nil, c)
    m.barBg = m:CreateTexture(nil, "BACKGROUND"); m.barBg:SetColorTexture(0.165, 0.114, 0.063, 1)
    m.barA = m:CreateTexture(nil, "ARTWORK"); m.barA:SetColorTexture(GREENC[1], GREENC[2], GREENC[3], 1)
    m.barB = m:CreateTexture(nil, "ARTWORK"); m.barB:SetColorTexture(GOLDC[1], GOLDC[2], GOLDC[3], 1)
    m.hitBg = m:CreateTexture(nil, "BACKGROUND"); m.hitBg:SetColorTexture(0.165, 0.114, 0.063, 1)
    m.hitFill = m:CreateTexture(nil, "ARTWORK")
    c.mid = m
  end
  m:ClearAllPoints(); m:SetPoint("TOPLEFT", c, "TOPLEFT", x, 0)
  local big = text(m, "big", RG.UIFontHead, 30, INK)
  big:SetText(string.format("%.0f", count.score))
  local of = text(m, "of", RG.UIFont, 11, MUTE)
  of:SetText(s and (s.name:lower() .. " score") or "gear score")
  big:ClearAllPoints(); of:ClearAllPoints(); m.barBg:ClearAllPoints()
  -- the bar: at their best in green, an upgrade now in gold
  local total = max(1, count.now + count.soon + count.best)
  local bw
  if across then
    local lw = max(floor(width * 0.36), math.ceil(of:GetStringWidth() or 0) + 12)
    big:SetPoint("TOP", m, "TOPLEFT", lw / 2, -2)
    bw = width - lw - 12
    m.barBg:SetPoint("TOPLEFT", m, "TOPLEFT", lw + 8, -12)
  else
    big:SetPoint("TOP", m, "TOP", 0, -max(10, floor(height * 0.12)))
    bw = width - 20
    m.barBg:SetPoint("TOP", of, "BOTTOM", 0, -10)
  end
  of:SetPoint("TOP", big, "BOTTOM", 0, -2)
  m.barBg:SetSize(bw, 5)
  local fa, fb = floor(bw * count.best / total), floor(bw * count.now / total)
  m.barA:ClearAllPoints(); m.barA:SetPoint("TOPLEFT", m.barBg, "TOPLEFT", 0, 0); m.barA:SetSize(max(1, fa), 5); m.barA:SetShown(fa > 0)
  m.barB:ClearAllPoints(); m.barB:SetPoint("TOPLEFT", m.barBg, "TOPLEFT", fa, 0); m.barB:SetSize(max(1, fb), 5); m.barB:SetShown(fb > 0)
  -- (an upgrade later only while there is one: at the top level there's never one to wait for, and "Better soon  0"
  -- said nothing, the user's call of 2026-12-04)
  local rows = { { "At their best  " .. count.best, GREENC }, { "Upgrade now  " .. count.now, GOLDC } }
  if count.soon > 0 then rows[#rows + 1] = { "Upgrade later  " .. count.soon, AMBERC } end
  local y = 14
  for i, e in ipairs(rows) do
    local fs = text(m, "line" .. i, RG.UIFont, 11, e[2], "LEFT")
    fs:SetText(e[1])
    fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", m.barBg, "BOTTOMLEFT", 0, -(y + (i - 1) * sz(17)))
  end
  for i = #rows + 1, 3 do if m["line" .. i] then m["line" .. i]:Hide() end end
  -- hit against the cap
  local cap = RG.db and RG.db.hitCap or 0
  local hl = text(m, "hit", RG.UIFont, 11, DIM, "LEFT")
  local hb = text(m, "hitBy", RG.UIFont, 10, MUTE, "LEFT")
  local used = 12 + 5 + y + #rows * sz(17)   -- (across: how far down the bar, the counts and the hit reach)
  if cap > 0 and RG.CurrentHit and not s then
    local hit = RG.CurrentHit() or 0
    hl:SetText("Hit  " .. (hit >= cap and GREEN or "|cfff2ead8") .. string.format("%.0f%%", hit) .. "|r" .. GREY .. " / " .. cap .. "%|r")
    hl:ClearAllPoints(); hl:SetPoint("TOPLEFT", m.barBg, "BOTTOMLEFT", 0, -(y + #rows * sz(17) + 8))
    m.hitBg:ClearAllPoints(); m.hitBg:SetPoint("TOPLEFT", hl, "BOTTOMLEFT", 0, -5); m.hitBg:SetSize(bw, 5); m.hitBg:Show()
    local fw = floor(bw * min(1, hit / cap))
    local hc = hit >= cap and GREENC or GOLDC
    m.hitFill:SetColorTexture(hc[1], hc[2], hc[3], 1)
    m.hitFill:ClearAllPoints(); m.hitFill:SetPoint("TOPLEFT", m.hitBg, "TOPLEFT", 0, 0); m.hitFill:SetSize(max(1, fw), 5); m.hitFill:SetShown(fw > 0)
    -- the hit your talents give is in it, read from them or set by hand (/wp talenthit): say how much
    local th, thBy = 0, nil
    if RG.TalentHitUsed then th, thBy = RG.TalentHitUsed() end
    used = used + 8 + sz(11) + 5 + 5
    if (th or 0) > 0 then
      hb:SetText(string.format("%s%% from %s", tostring(floor(th * 10 + 0.5) / 10), thBy == "talents" and "talents" or "what you set"))
      hb:ClearAllPoints(); hb:SetPoint("TOPLEFT", m.hitBg, "BOTTOMLEFT", 0, -4)
      used = used + 4 + sz(10)
    else hb:Hide() end
  else
    hl:Hide(); hb:Hide(); m.hitBg:Hide(); m.hitFill:Hide()
  end
  if across then height = max(2 + sz(30) + 2 + sz(11), used) + 6 end
  m:SetSize(width, height)
  m:Show()
  return height
end

-- (s, placeOne: the 2nd spec's set, its cards drawn by placeOne)
local function sheet(n, all, count, sel, s, placeOne)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "wearsheet", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local gap, vgap = 8, max(5, sz(5))
  local lay = RG.BisPage.sheetLayout(W, sz(118), 0.22, gap)
  local cardH = max(42, sz(40))
  local i = 0
  local placeFn = placeOne or placeSlot
  local function place(inv, x, y, width)
    i = i + 1
    placeFn(c, i, all[inv], x, y, width, cardH, sel == inv, s)
  end
  -- (a narrow sheet: the middle first, across the page, the slots under it)
  local y0 = lay.narrow and (middle(c, 0, W, nil, count, s, true) + gap) or 0
  for j, inv in ipairs(LEFT) do place(inv, 0, y0 + (j - 1) * (cardH + vgap), lay.colW) end
  for j, inv in ipairs(RIGHT) do place(inv, lay.rightX, y0 + (j - 1) * (cardH + vgap), lay.colW) end
  local wy = y0 + #LEFT * (cardH + vgap) + sz(8)
  for j, inv in ipairs(WEAPONS) do
    place(inv, ((j - 1) % lay.per) * (lay.weapW + gap), wy + floor((j - 1) / lay.per) * (cardH + vgap), lay.weapW)
  end
  if not lay.narrow then middle(c, lay.midX, lay.midW, #LEFT * (cardH + vgap) - vgap, count, s) end
  for j = i + 1, #c.items do c.items[j]:Hide() end
  r.h = wy + math.ceil(#WEAPONS / lay.per) * (cardH + vgap) - vgap + 8
  r:Show()
  return n
end

-- the dungeons, three cards in a row
local function dungeonRow(n, list, sel)
  local k, BP = K(), RG.BisPage
  if #list == 0 then return n end
  n = n + 1; k.setHeader(k.getRow(n), "Dungeons with upgrades for you")
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "weardungeons", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local gap = 8
  -- (three to a row; two on a narrow sheet, as the weapons above them)
  local lay = BP.sheetLayout(W, sz(118), 0.22, gap)
  local w3, per = lay.weapW, lay.per
  local cardH = max(42, sz(40))
  local vgap = max(5, sz(5))
  local lvl = UnitLevel("player") or 1
  local shown = 0
  for j = 1, min(3, #list) do
    local e = list[j]
    shown = j
    local b = BP.card(c, j)
    local key = "d:" .. e.zone
    local nq = #questsFor(e.zone)
    local ups = #e.items .. (#e.items == 1 and " upgrade" or " upgrades")
    local zone = e.zone
    local tip = { GREY .. ups .. (e.lvl > lvl and ("  ·  from level " .. e.lvl) or "") .. "|r" }
    if nq > 0 then tip[#tip + 1] = GOLD .. nq .. (nq == 1 and " quest" or " quests") .. " to pick up first|r" end
    -- ("· 30+": from level 30; the words "from level 30" are in its tooltip, and didn't fit a card three to a row)
    BP.paint(b, { inv = nil, slot = ups .. (e.lvl > lvl and (" \194\183 " .. e.lvl .. "+") or ""), name = zone, nameC = { 0.765, 0.651, 0.941 },
      look = BP.LOOK.todo, chip = gainText(e.total), chipC = GREENC, sel = sel == key,
      info = { slot = zone, name = zone, select = function() S().wearSel = key; refresh() end } }, w3, cardH)
    -- (a dungeon has no item: its own picture, and a tooltip that says what it has)
    b.icon:SetTexture(136058); b.icon:SetTexCoord(0, 1, 0, 1); b.icon:SetDesaturated(false); b.icon:SetAlpha(1)
    b.info.name = table.concat(tip, "\n")
    b.line = { key = "weardungeon", title = zone, right = gainText(e.total), picked = sel == key }
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", ((j - 1) % per) * (w3 + gap), -floor((j - 1) / per) * (cardH + vgap)); b:Show()
  end
  for j = shown + 1, #c.items do c.items[j]:Hide() end
  r.h = math.ceil(shown / per) * (cardH + vgap) - vgap + 8
  r:Show()
  return n
end

-- ---------------------------------------------------------------------------
-- Your 2nd spec's set (SecondSpec.lua) on the same sheet: the best piece you own for each slot, and the next one on
-- its list. A switch along the top of What I Wear and the Gear Guide shows it (the user's pick, 2026-12-04: the 2nd
-- Spec tab is gone, the specs are picked in Settings, This character). Each slot says where it stands as on your main
-- spec's sheet: the same cards (cardOf), the same counts in the middle. (It counted the slots you had any piece for,
-- "Collected 15 of 17", and coloured a card by where its piece was: the user's report of 2026-12-04.)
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
  chips[#chips + 1] = { m and m.name or "Main spec", on = not two, fn = function() S().gearSpec2 = nil; refresh() end,
    tip = "Your main spec, the one you level as: what you wear and its upgrades." }
  chips[#chips + 1] = { s.name, on = two, fn = function() S().gearSpec2 = true; refresh() end,
    tip = "Your 2nd spec: the " .. s.name .. " set Waypath+ collects for dual spec, the best piece you own for each slot by " .. s.name .. "'s stat values "
      .. "(worn, in your bags or in your bank: open your bank once so Waypath+ remembers it). Its pieces are marked in your bags and never sold. "
      .. "(Pick the specs in Settings, This character.)" }
  return chips
end
--- open What I Wear on your 2nd spec's set
function RG.ShowSecondSet()
  S().gearSpec2 = true
  if RG.ShowTab then RG.ShowTab("gear") end
end

-- where each of the set's slots is on the sheet: its slot in the set, and which of two (rings, trinkets)
local SET_ORDER = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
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
  for _, inv in ipairs(SET_ORDER) do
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
  return out, c
end
local function gName(g) return (RG.ItemInfo(g.link or g.id)) or g.name or ("Item " .. tostring(g.id)) end
local function placeSetSlot(c, i, e, x, y, width, h, sel, s)
  local BP = RG.BisPage
  local b = BP.card(c, i)
  local p, nx = e.p, e.next
  local lookKey, chip, chipC, slotC = cardOf(e.st, nx)
  local look = BP.LOOK[lookKey]
  local name, nameC
  if e.st == "unused" then
    nameC = MUTE
    name = e.why == "twohand" and "Not used: the two-hander takes both hands" or ("Not part of a " .. s.name .. " set")
  elseif p then
    local nm, _, q = BP.itemTexts(p.id)
    name, nameC = nm, BP.qColor(q)
  else
    name, nameC = "Nothing yet", MUTE
  end
  local id = p and p.id
  local slot = slotName(e.inv, id)
  local lines = {}
  if p then lines[#lines + 1] = s.name .. " score " .. string.format("%.0f", p.score) .. ", " .. WHERE[p.where] end
  lines[#lines + 1] = nextLine(nx) or (e.st == "unused" and name or (p and "Nothing near your level beats it." or "Nothing on the list for this slot near your level yet."))
  BP.paint(b, { inv = e.inv, id = id, slot = slot, name = name, nameC = nameC, look = look, owned = id ~= nil,
    tick = e.st == "best", chip = chip, chipC = chipC, slotC = slotC, sel = sel,
    info = { inv = e.inv, id = id, slot = slot, name = id and name or lines[#lines], lines = lines, clickTip = "what to look for",
      select = function() S().wearSel2 = e.inv; refresh() end } }, width, h)
  b.line = { key = "wearslot2", slot = e.inv, title = name, right = chip, state = e.st, look = lookKey, picked = sel }
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", x, -y); b:Show()
end
local function selected2(all)
  local w = S().wearSel2
  if type(w) == "number" and all[w] then return w end
  for _, inv in ipairs(SET_ORDER) do if all[inv].st == "now" then return inv end end
  for _, inv in ipairs(SET_ORDER) do if all[inv].st == "none" then return inv end end
  return 16
end

-- (no line over the sheet saying how far the set is: the sheet's middle says it; the user took the line out, 2026-12-04)
local function render2(n, s)
  local k = K()
  local chips = WP.specChips()
  -- the set for the WoW Forever simulator, as Sim me does what you wear on your main spec (SimExport.lua)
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
  local all, count = slots2(s)
  n = sheet(n, all, count, selected2(all), s, placeSetSlot)
  return n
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
  spec.label = "Next for your " .. s.name .. " set" .. ((nx and not nx.soon) and (", at " .. laterWhat(nx.g, true)) or "")
  if nx then
    local g = nx.g
    spec.lines = { { text = gName(g) .. "\n" .. GREY .. sourceLine(g) .. "|r", right = nx.d and gainText(nx.d) or nil,
      fn = function() RG.ShowItemSource(g, { note = GOLD .. "Next for your " .. s.name .. " " .. e.slot .. "|r" }) end,
      tip = "Click: where it drops, who gives it or how to make it." } }
  else
    spec.lines = { { text = e.p and "Nothing near your level beats it." or ("Nothing on the list near your level yet: any piece with " .. tostring(s.stats or ""):match("^[^,]*") .. " will do.") } }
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
  local e = all[selected2(all)]
  local nx = e and e.next
  local list = {}
  local link = nx and select(2, RG.ItemInfo(nx.g.link or nx.g.id))
  list[#list + 1] = { "Where to get it", function() if nx then RG.ShowItemSource(nx.g, { note = GOLD .. "Next for your " .. s.name .. " " .. e.slot .. "|r" }) end end,
    "Where it drops, who gives it or how to make it, with the arrow.", off = not nx }
  list[#list + 1] = { "Preview", function() if link and DressUpItemLink then DressUpItemLink(link) end end, "Try it on in the dressing room.", off = not link }
  local _, total = RG.SpecSet()
  local m = RG.MainSpec and RG.MainSpec()
  local wearing = RG.db and RG.db.wearingHeal
  list[#list + 1] = { wearing and ("Put " .. (m and m.name or "main") .. " back on") or ("Equip the " .. s.name .. " set"), function() if RG.SwapGear then RG.SwapGear() end; refresh() end,
    wearing and "Re-equips the gear you wore before the swap (/wp gear 1)." or ("Puts on the best " .. s.name .. " piece from your bags for each slot and remembers what you wore (/wp gear 2)."),
    off = total <= 0 and not wearing }
  return list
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

-- (no "What you wear" line over the sheet: its middle says how many slots can be upgraded; the user took the line out,
-- 2026-12-04)
function WP.render()
  local s2 = WP.second()
  if s2 then return render2(0, s2) end
  local n = setupChips(0)
  local all, count = slots()
  local list = dungeons()
  local sel = selected(all)
  n = sheet(n, all, count, sel)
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
      local name = (RG.ItemInfo(g.link or g.id)) or g.name or ("Item " .. tostring(g.id))
      local slot = (K().slotLabel and K().slotLabel[g.slot]) or g.slot or ""
      lines[#lines + 1] = { text = name .. "\n" .. GREY .. slot .. "  ·  " .. tostring(g.src or "") .. ((g.lvl or 0) > lvl and ("  ·  level " .. g.lvl) or "") .. "|r",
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
  if nx then
    local g = nx.g
    local name = (RG.ItemInfo(g.link or g.id)) or g.name or ("Item " .. tostring(g.id))
    spec.label = nx.soon and "Next upgrade" or ("Next upgrade, at " .. laterWhat(g, true))
    spec.lines = { { text = name .. "\n" .. GREY .. sourceLine(g) .. "|r", right = gainText(nx.d),
      fn = function() RG.ShowItemSource(g, { note = GREEN .. gainText(nx.d) .. "|r" .. GREY .. " over what you wear|r" }) end,
      tip = "Click: where it drops, who gives it or how to make it." } }
  else
    spec.label = "Next upgrade"
    spec.lines = { { text = s.st == "unused" and "Nothing goes here with a two-hander." or (s.link and "Nothing near your level beats it." or "Nothing for this slot near your level yet.") } }
  end
  -- the best piece from each kind of source for the slot, what you can get now first, then the biggest gain
  local gs = RG.GuideSlotFor and RG.GuideSlotFor(sel)
  if gs and RG.GearBySource and s.st ~= "unused" then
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
      local name = (RG.ItemInfo(g.link or g.id)) or g.name or ("Item " .. tostring(g.id))
      local right = (b.own == "equipped" and (GREEN .. "wearing it|r")) or (b.own and (AMBER_T .. "in your bags|r"))
        or (b.d > 0.5 and ((b.now and GREEN or AMBER_T) .. gainText(b.d) .. "|r")) or (GREY .. "no better|r")
      l2[#l2 + 1] = { text = GOLD .. grp .. "|r  " .. name .. "\n" .. GREY .. sourceLine(g) .. ((g.lvl or 0) > lvl and ("  ·  level " .. g.lvl) or "") .. "|r",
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
  local nx = s and s.next
  local list = {}
  if nx and (nx.g.live == "bags") and nx.soon then
    local g, slot = nx.g, sel
    list[#list + 1] = { "Equip now", function() RG.GearEquip(g, slot); refresh() end, "Put it on (out of combat)." }
  end
  local link = nx and select(2, RG.ItemInfo(nx.g.link or nx.g.id))
  list[#list + 1] = { "Where to get it", function() if nx then RG.ShowItemSource(nx.g, { note = GREEN .. gainText(nx.d) .. "|r" .. GREY .. " over what you wear|r" }) end end,
    "Where it drops, who gives it or how to make it, with the arrow.", off = not nx }
  list[#list + 1] = { "Preview", function() if link and DressUpItemLink then DressUpItemLink(link) end end, "Try it on in the dressing room.", off = not link }
  return list
end
