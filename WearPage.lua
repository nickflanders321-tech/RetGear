-- Waypath+ Gear > What I Wear as the character sheet (the user's ask, 2026-12-04: "rebuild to look more like the
-- other new gear pages"; the Gear redesign canvas's "What I Wear" board, built as mocked). What you wear, slot by slot,
-- where the game's character window has the slots, the weapons under them. Each slot says where it stands: at its best
-- (green, a tick), an upgrade you can get now (+gain), or better in a few levels (+gain at level N). In the middle: your
-- gear score, how many slots are at their best, and hit against the cap. Under the sheet, the dungeons with the most
-- upgrades for you. Click a slot and the panel shows what you wear there, its next upgrade, and the best piece from each
-- kind of source; click a dungeon for its upgrades and the quests to bring. Weapon setup and stat weights are the chips
-- along the top. The data is GearPlus.lua's (RG.GearStatus, RG.GearBySource); the cards are BisPage.lua's. UI.lua's
-- RENDER.gear, SHOWCASE.gear and ACTIONS.gear call these.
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
-- and the counts: now (an upgrade you can get at your level), soon (a few levels off), best (nothing better near your
-- level), and the gear score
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
-- a slot's card: its look, the word at the right, and its colours
local function cardOf(s)
  local BP = RG.BisPage
  local L = BP.LOOK
  local nx = s.next
  if s.st == "now" then
    return L.bags, gainText(nx.d) .. ((nx.g.live == "bags" or nx.g.live == "bank") and (" in your " .. nx.g.live) or ""), GREENC, GOLDC
  elseif s.st == "soon" then
    return L.todo, gainText(nx.d) .. " at " .. tostring(nx.g.lvl or "?"), AMBERC, DIM
  elseif s.st == "bis" then return L.worn, "Best in slot", GREENC, nil
  elseif s.st == "best" then return L.worn, "At its best", GREENC, nil
  elseif s.st == "unused" then return L.none, "", nil, nil end
  return L.empty, "", nil, nil
end
local function slotLines(s)
  local nx = s.next
  if not nx then
    if s.st == "unused" then return { "Your two-hander takes both hands." } end
    return { s.link and "Nothing near your level beats it." or "Nothing for this slot near your level yet." }
  end
  local name = (RG.ItemInfo(nx.g.link or nx.g.id)) or nx.g.name or ("Item " .. tostring(nx.g.id))
  return { (nx.soon and GREEN or AMBER_T) .. "Next: " .. name .. "  " .. gainText(nx.d) .. "|r" .. (nx.soon and "" or (GREY .. " at level " .. tostring(nx.g.lvl) .. "|r")) }
end
local function placeSlot(c, i, s, x, y, width, h, sel)
  local BP = RG.BisPage
  local b = BP.card(c, i)
  local look, chip, chipC, slotC = cardOf(s)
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
  b.line = { key = "wearslot", slot = inv, title = name, right = chip, state = s.st, picked = sel }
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
local function middle(c, x, width, height, count)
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
  m:ClearAllPoints(); m:SetPoint("TOPLEFT", c, "TOPLEFT", x, 0); m:SetSize(width, height)
  local top = max(10, floor(height * 0.12))
  local big = text(m, "big", RG.UIFontHead, 30, INK)
  big:SetText(string.format("%.0f", count.score))
  big:ClearAllPoints(); big:SetPoint("TOP", m, "TOP", 0, -top)
  local of = text(m, "of", RG.UIFont, 11, MUTE)
  of:SetText("gear score")
  of:ClearAllPoints(); of:SetPoint("TOP", big, "BOTTOM", 0, -2)
  -- the bar: at their best in green, an upgrade now in gold
  local total = max(1, count.now + count.soon + count.best)
  local bw = width - 20
  m.barBg:ClearAllPoints(); m.barBg:SetPoint("TOP", of, "BOTTOM", 0, -10); m.barBg:SetSize(bw, 5)
  local fa, fb = floor(bw * count.best / total), floor(bw * count.now / total)
  m.barA:ClearAllPoints(); m.barA:SetPoint("TOPLEFT", m.barBg, "TOPLEFT", 0, 0); m.barA:SetSize(max(1, fa), 5); m.barA:SetShown(fa > 0)
  m.barB:ClearAllPoints(); m.barB:SetPoint("TOPLEFT", m.barBg, "TOPLEFT", fa, 0); m.barB:SetSize(max(1, fb), 5); m.barB:SetShown(fb > 0)
  local rows = { { "At their best  " .. count.best, GREENC }, { "Upgrade now  " .. count.now, GOLDC }, { "Better soon  " .. count.soon, AMBERC } }
  local y = 14
  for i, e in ipairs(rows) do
    local fs = text(m, "line" .. i, RG.UIFont, 11, e[2], "LEFT")
    fs:SetText(e[1])
    fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", m.barBg, "BOTTOMLEFT", 0, -(y + (i - 1) * sz(17)))
  end
  -- hit against the cap
  local cap = RG.db and RG.db.hitCap or 0
  local hl = text(m, "hit", RG.UIFont, 11, DIM, "LEFT")
  if cap > 0 and RG.CurrentHit then
    local hit = RG.CurrentHit() or 0
    hl:SetText("Hit  " .. (hit >= cap and GREEN or "|cfff2ead8") .. string.format("%.0f%%", hit) .. "|r" .. GREY .. " / " .. cap .. "%|r")
    hl:ClearAllPoints(); hl:SetPoint("TOPLEFT", m.barBg, "BOTTOMLEFT", 0, -(y + #rows * sz(17) + 8))
    m.hitBg:ClearAllPoints(); m.hitBg:SetPoint("TOPLEFT", hl, "BOTTOMLEFT", 0, -5); m.hitBg:SetSize(bw, 5); m.hitBg:Show()
    local fw = floor(bw * min(1, hit / cap))
    local hc = hit >= cap and GREENC or GOLDC
    m.hitFill:SetColorTexture(hc[1], hc[2], hc[3], 1)
    m.hitFill:ClearAllPoints(); m.hitFill:SetPoint("TOPLEFT", m.hitBg, "TOPLEFT", 0, 0); m.hitFill:SetSize(max(1, fw), 5); m.hitFill:SetShown(fw > 0)
  else
    hl:Hide(); m.hitBg:Hide(); m.hitFill:Hide()
  end
  m:Show()
end

local function sheet(n, all, count, sel)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "wearsheet", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local gap, vgap = 8, max(5, sz(5))
  local midW = max(sz(118), floor(W * 0.22))
  local colW = floor((W - midW - 2 * gap) / 2)
  local cardH = max(42, sz(40))
  local i = 0
  local function place(inv, x, y, width)
    i = i + 1
    placeSlot(c, i, all[inv], x, y, width, cardH, sel == inv)
  end
  for j, inv in ipairs(LEFT) do place(inv, 0, (j - 1) * (cardH + vgap), colW) end
  for j, inv in ipairs(RIGHT) do place(inv, colW + gap + midW + gap, (j - 1) * (cardH + vgap), colW) end
  local wy = #LEFT * (cardH + vgap) + sz(8)
  local w3 = floor((W - 2 * gap) / 3)
  for j, inv in ipairs(WEAPONS) do place(inv, (j - 1) * (w3 + gap), wy, w3) end
  middle(c, colW + gap, midW, #LEFT * (cardH + vgap) - vgap, count)
  for j = i + 1, #c.items do c.items[j]:Hide() end
  r.h = wy + cardH + 8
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
  local w3 = floor((W - 2 * gap) / 3)
  local cardH = max(42, sz(40))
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
    BP.paint(b, { inv = nil, slot = ups .. (e.lvl > lvl and (" · from " .. e.lvl) or ""), name = zone, nameC = { 0.765, 0.651, 0.941 },
      look = BP.LOOK.todo, chip = gainText(e.total), chipC = GREENC, sel = sel == key,
      info = { slot = zone, name = zone, select = function() S().wearSel = key; refresh() end } }, w3, cardH)
    -- (a dungeon has no item: its own picture, and a tooltip that says what it has)
    b.icon:SetTexture(136058); b.icon:SetTexCoord(0, 1, 0, 1); b.icon:SetDesaturated(false); b.icon:SetAlpha(1)
    b.info.name = table.concat(tip, "\n")
    b.line = { key = "weardungeon", title = zone, right = gainText(e.total), picked = sel == key }
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", (j - 1) * (w3 + gap), 0); b:Show()
  end
  for j = shown + 1, #c.items do c.items[j]:Hide() end
  r.h = cardH + 8
  r:Show()
  return n
end

-- ---------------------------------------------------------------------------
-- The page
-- ---------------------------------------------------------------------------
-- how scores are weighed: your weapon setup (and a Ret Paladin's build), and the stat weights
local function setupChips(n)
  local k = K()
  local chips = {}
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
  if RG.OpenWeightEditor then
    local pname = RG.WeightProfileName and RG.WeightProfileName()
    -- (the chips are title-cased, which a "+'s" would not survive: the profile's name is in the tooltip)
    chips[#chips + 1] = { "Stat weights", fn = function() RG.OpenWeightEditor() end,
      tip = "Scores use " .. (pname and ("your profile \"" .. pname .. "\"") or "Waypath+'s own weights for your spec") ..
        ". Click to edit them, save them as a profile, or import a Pawn scale." }
  end
  -- your character for the WoW Forever simulator (SimExport.lua)
  if RG.SimExport then
    chips[#chips + 1] = { "Sim me", fn = function() RG.SimExport.show() end,
      tip = "Your gear, talents, race and professions for the WoW Forever simulator (wowsims). Copy the text, open the sim's page for your spec, then Import > Addon and paste: it simulates your real DPS." }
  end
  if #chips > 0 then n = n + 1; RG.UIChips(k.getRow(n), chips) end
  return n
end

function WP.render()
  local k = K()
  local n = setupChips(0)
  local all, count = slots()
  local list = dungeons()
  local sel = selected(all)
  local loading = select(2, RG.GearCandidates and RG.GearCandidates()) or 0
  n = n + 1
  local r = k.getRow(n)
  local sub
  if count.now + count.soon == 0 then sub = GREEN .. "Every slot is at its best for your level|r"
  else
    sub = (count.now > 0 and (GREEN .. count.now .. (count.now == 1 and " upgrade" or " upgrades") .. " you can get now|r") or "No upgrade you can get now")
      .. (count.soon > 0 and (GREY .. "  ·  " .. count.soon .. " more in the next few levels|r") or "")
  end
  k.setItem(r, nil, nil, "What you wear", sub, loading > 0 and (GREY .. loading .. " items still loading|r") or "", "", nil, nil, true)
  r.icon:SetTexture("Interface\\Icons\\INV_Chest_Cloth_17")
  r.tip = nil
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
      sub = slot .. "  ·  equipped" }
  else
    spec = { icon = BP.emptyIcon(sel), flat = true, title = slot, sub = s.st == "unused" and "Your two-hander takes both hands." or "Nothing in this slot" }
  end
  local BADGE = { now = { "Upgrade now", GOLDC }, soon = { "Better soon", AMBERC }, best = { "At its best", GREENC }, bis = { "Best in slot", GREENC } }
  local bd = BADGE[s.st]
  if bd then spec.badge = { text = bd[1], color = bd[2] } end
  local nx = s.next
  spec.stats = { { "Score", string.format("%.0f", s.score) }, { "Next", nx and gainText(nx.d) or "-", nx and (nx.soon and GREENC or AMBERC) or nil },
    { "At level", nx and tostring(nx.g.lvl or "?") or "-" } }
  if nx then
    local g = nx.g
    local name = (RG.ItemInfo(g.link or g.id)) or g.name or ("Item " .. tostring(g.id))
    spec.label = nx.soon and "Next upgrade" or ("Next upgrade, at level " .. tostring(g.lvl))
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
