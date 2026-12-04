-- Waypath+ raid gear: Gear > Tier Sets (RG.TierSetsRender, at the end: the tier sets view on a tab of its own, a tab a
-- tier) and the old "Raid & tier" page (RG.RaidRender, no longer on a tab). UI.lua hands over its row helpers as RG.UIKit.
-- Three views behind one switch row: Upgrades (your best raid upgrades, and every route to one slot), Tier sets (a grid of
-- every set of your class: one row per tier, one icon per slot) and Raids (the bosses of each raid, with what they drop for
-- you). The page and its tab only exist from level 58.
local _, RG = ...
local GOLD, GREEN, RED, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.RED, RG.COLORS.GREY
local WHITE, PURPLE = "|cffffffff", "|cffA58BD8"

local SHORT = { ["Molten Core"] = "Molten Core", ["Onyxia's Lair"] = "Onyxia", ["Blackwing Lair"] = "Blackwing Lair", ["Zul'Gurub"] = "Zul'Gurub",
  ["Ruins of Ahn'Qiraj"] = "Ahn'Qiraj 20", ["Temple of Ahn'Qiraj"] = "Ahn'Qiraj 40", ["Naxxramas"] = "Naxxramas" }

local function pctText(u)
  if u.pct and u.pct >= 1 then return string.format("+%d%%", math.floor(u.pct + 0.5)) end
  return string.format("+%.0f", u.d)
end
-- "Garr, Molten Core" / "Thaddius (Desecrated Headpiece), Naxxramas"
local function whereText(g)
  local boss, tok = RG.RaidBossOf(g.src)
  return boss .. (tok and (" (" .. tok .. " token)") or "") .. ", " .. (g.zone or "")
end
local function steps(g) return table.concat(RG.RouteSteps(g), GREY .. "  ›  |r" .. WHITE) end
local function wornName(slot)
  local link = slot and ((RG.WornLink and RG.WornLink(slot)) or GetInventoryItemLink("player", slot))
  if link then return (RG.ItemInfo(link)) or "your item" end
  return "an empty slot"
end

-- a click-to-cycle row, like Weapon setup (left-click next, right-click previous)
local function cycleRow(K, n, title, labels, idx, icon, tip, onSet)
  local parts = {}
  for i, l in ipairs(labels) do parts[#parts + 1] = (i == idx and GOLD or GREY) .. l .. "|r" end
  K.setItem(K.getRow(n), nil, nil, WHITE .. title .. "|r", table.concat(parts, GREY .. "  ·  |r"), GOLD .. labels[idx] .. "|r", "", nil, nil, true)
  local r = K.rows[n]
  r.icon:SetTexture(icon)
  r.onClick = function() onSet(idx % #labels + 1) end
  r.onRightClick = function() onSet((idx - 2) % #labels + 1) end
  r.tip = tip
end

-- a small grey text row (no icon, no click)
local function note(K, n, text)
  K.setStep(K.getRow(n), "", text, false, nil)
  local r = K.rows[n]
  r.iconBorder:Hide(); r.icon:Hide(); r.tip = nil
end
local function stepRow(K, n, text, fn)
  K.setStep(K.getRow(n), "", text, false, fn)
  local r = K.rows[n]
  r.iconBorder:Hide(); r.icon:Hide(); r.tip = nil
end

-- ---------------------------------------------------------------------------
-- View 1: upgrades
-- ---------------------------------------------------------------------------
local function upRow(K, n, u, big)
  local g = u.g
  local name, link, quality = K.itemName(g.id)
  local sub = GREY .. "Replaces " .. wornName(u.slot) .. "  ·  " .. whereText(g) .. (g.tier and ("  ·  " .. g.tier .. " set") or "") .. "|r"
  K.setItem(K.getRow(n), g.id, link, name .. GREY .. "   " .. (K.slotLabel[g.slot] or g.slot) .. "|r", sub,
    GREEN .. pctText(u) .. "|r", u.token and (GOLD .. "Token in bags|r") or (GOLD .. "Raid|r"), big and "gold" or nil, quality, not big)
  K.rows[n].onClick = function() K.state.raidSlot = g.slot; RG.RefreshUI() end
  K.rows[n].onRightClick = function() RG.ShowItemSource(g, { note = GREEN .. pctText(u) .. "|r" .. GREY .. " over " .. wornName(u.slot) .. "|r" }) end
  K.rows[n].tip = "Click for every route to this slot. Right-click for where this piece drops and a map pin."
end

local function viewUpgrades(K, n, sc)
  local state = K.state
  if #sc.top == 0 then
    n = n + 1; K.setItem(K.getRow(n), nil, nil, GREEN .. "No raid piece beats your gear yet.|r", GREY .. "Every raid piece your class can use was weighed against what you wear.|r", "", "", "green", nil, true)
    return n
  end
  local best = sc.top[1]
  n = n + 1; K.setHeader(K.getRow(n), "Best next upgrade  ·  " .. (K.slotLabel[best.g.slot] or best.g.slot))
  n = n + 1; upRow(K, n, best, true)
  n = n + 1
  K.setItem(K.getRow(n), nil, nil, WHITE .. "Route|r", WHITE .. steps(best.g) .. "|r", GREY .. RG.RouteEffort(best.g) .. "|r", "", nil, nil, true)
  K.rows[n].icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
  K.rows[n].tip = nil
  n = n + 1; K.setHeader(K.getRow(n), "All slots, biggest gain first  ·  " .. #sc.top .. " have an upgrade")
  local SHOWN = state.raidAll and #sc.top or 6
  for i = 1, math.min(SHOWN, #sc.top) do n = n + 1; upRow(K, n, sc.top[i], false) end
  if #sc.top > 6 then
    n = n + 1
    stepRow(K, n, GREY .. (state.raidAll and "Show fewer" or ("Show " .. (#sc.top - 6) .. " more slots")) .. "|r", function() state.raidAll = not state.raidAll; RG.RefreshUI() end)
  end
  return n
end

-- every route to one slot: raid and every other source, biggest gain first
local function viewRoutes(K, n, slotName)
  local state = K.state
  n = n + 1; K.setHeader(K.getRow(n), (K.slotLabel[slotName] or slotName) .. "  ·  every route")
  n = n + 1; stepRow(K, n, GREY .. "Back to your best upgrades|r", function() state.raidSlot = nil; RG.RefreshUI() end)
  local lvl = UnitLevel("player") or 1
  local routes, seen, loading = {}, {}, 0
  local function consider(g)
    if not g.id or g.slot ~= slotName or seen[g.id] or RG.OwnState(g.id) then return end
    if RG.GearShown and not RG.GearShown(g) then return end
    seen[g.id] = true
    local d, slot, _, old = RG.GuideDelta(g)
    if d == nil then local _, wait = RG.RaidDelta(g); if wait then loading = loading + 1 end elseif d > 0.5 then routes[#routes + 1] = { g = g, d = d, slot = slot, pct = (old and old > 0) and (d / old * 100) or nil } end
  end
  for _, g in ipairs(RG.RaidList()) do consider(g) end
  for _, g in ipairs((RG.GearCandidates and (RG.GearCandidates())) or {}) do if (g.lvl or 0) <= lvl + 3 then consider(g) end end
  table.sort(routes, function(a, b) if a.d ~= b.d then return a.d > b.d end return (a.g.lvl or 0) < (b.g.lvl or 0) end)
  if routes[1] then
    n = n + 1
    K.setItem(K.getRow(n), nil, nil, WHITE .. "You wear|r  " .. wornName(routes[1].slot), "", "", "", nil, nil, true)
    K.rows[n].icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_08"); K.rows[n].tip = nil
  end
  if #routes == 0 then
    n = n + 1; note(K, n, GREEN .. "Nothing for this slot beats what you wear." .. (loading > 0 and (GREY .. "  (" .. loading .. " still loading)") or "") .. "|r")
    return n
  end
  local SHOWN = state.routeAll and #routes or 6
  for i = 1, math.min(SHOWN, #routes) do
    local u = routes[i]
    local g = u.g
    local name, link, quality = K.itemName(g.id)
    local price = RG.GearPriceText and RG.GearPriceText(g)
    n = n + 1
    K.setItem(K.getRow(n), g.id, link, GOLD .. i .. ".|r  " .. name,
      WHITE .. steps(g) .. "|r" .. GREY .. "  ·  " .. RG.RouteEffort(g) .. "  ·  Cost: " .. (price and price:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or "Free") .. "|r",
      GREEN .. pctText(u) .. "|r", RG.GearHowPill and g.how ~= "Raid" and RG.GearHowPill(g, true) or "", i == 1 and "gold" or nil, quality, true)
    K.rows[n].onClick = function() RG.ShowItemSource(g, { note = GREEN .. pctText(u) .. "|r" .. GREY .. " over " .. wornName(u.slot) .. "|r" }) end
    K.rows[n].tip = "Click for the details and a map pin."
  end
  if #routes > 6 then
    n = n + 1
    stepRow(K, n, GREY .. (state.routeAll and "Show fewer" or ("Show " .. (#routes - 6) .. " more routes")) .. "|r", function() state.routeAll = not state.routeAll; RG.RefreshUI() end)
  end
  n = n + 1; note(K, n, GREY .. "Each route is a drop, vendor or quest from the game's own data. Ranked by gain first, then the lower level.|r")
  return n
end

-- ---------------------------------------------------------------------------
-- Small widgets that live inside one list row (the row is the card; these are its children)
-- ---------------------------------------------------------------------------
local function kids(r)
  if not rawget(r, "rgKids") then
    local kd = { segs = {}, cells = {}, named = {} }
    r.rgKids = kd
    r:HookScript("OnHide", function(self)
      local k = rawget(self, "rgKids")
      for _, list in pairs({ k.segs, k.cells, k.named }) do for _, w in pairs(list) do w:Hide() end end
    end)
  end
  return rawget(r, "rgKids")
end
local function namedFS(K, r, key, fontPath, size)
  local kd = kids(r)
  local fs = kd.named[key]
  if not fs then fs = r:CreateFontString(nil, "OVERLAY"); kd.named[key] = fs end
  K.font(fs, fontPath, K.sz(size))
  return fs
end
local function namedTex(r, key, layer)
  local kd = kids(r)
  local t = kd.named[key]
  if not t then t = r:CreateTexture(nil, layer or "ARTWORK"); kd.named[key] = t end
  return t
end
-- a row that holds widgets: reset it like a header, then size it ourselves
local function widgetRow(K, n, h)
  local r = K.getRow(n)
  K.setHeader(r, "")
  r.head:Hide(); r.headLine:Hide()
  r.kind, r.h = "widgets", K.sz(h)
  r:Show()
  return r
end

-- ---------------------------------------------------------------------------
-- View 2: tier sets, one row per tier, one icon per slot
-- ---------------------------------------------------------------------------
local COLS = { "Head", "Shoulder", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet", "Ring" }
local COL_NAME = { Head = "Head", Shoulder = "Shoulders", Chest = "Chest", Wrist = "Wrists", Hands = "Hands", Waist = "Waist", Legs = "Legs", Feet = "Feet", Ring = "Ring" }
local COL_SHORT = { Head = "HEAD", Shoulder = "SHLD", Chest = "CHST", Wrist = "WRST", Hands = "HAND", Waist = "BELT", Legs = "LEGS", Feet = "FEET", Ring = "RING" }
local COL_OF = {}
for i, c in ipairs(COLS) do COL_OF[c] = i end
local EQUIP = { INVTYPE_HEAD = "Head", INVTYPE_SHOULDER = "Shoulder", INVTYPE_CHEST = "Chest", INVTYPE_ROBE = "Chest", INVTYPE_WRIST = "Wrist",
  INVTYPE_HAND = "Hands", INVTYPE_WAIST = "Waist", INVTYPE_LEGS = "Legs", INVTYPE_FEET = "Feet", INVTYPE_FINGER = "Ring" }
local STATE_TXT = { equipped = GREEN .. "Equipped|r", owned = "|cff4aa3ffIn your bags or bank|r", token = GOLD .. "The token for it is in your bags|r", missing = GREY .. "Not yet|r" }
local BORDER = { equipped = { 0.37, 0.82, 0.54 }, owned = { 0.29, 0.64, 1.0 }, token = { 0.85, 0.71, 0.35 }, missing = { 0.26, 0.28, 0.30 } }

local function slotOf(pc)
  if pc.g and COL_OF[pc.g.slot] then return pc.g.slot end
  if GetItemInfoInstant then
    local _, _, _, loc = GetItemInfoInstant(pc.id)
    if loc and EQUIP[loc] then return EQUIP[loc] end
  end
  return nil
end
local function iconOf(id)
  local ic = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id))
  if not ic and GetItemInfoInstant then ic = select(5, GetItemInfoInstant(id)) end
  return ic or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- the grid: pieces of one set laid into slot columns; a slot with two pieces (the class quest set offers a choice) starts another row
local function layoutSet(pieces)
  local variants = {}
  local function put(col, pc)
    for _, v in ipairs(variants) do if not v[col] then v[col] = pc; return end end
    variants[#variants + 1] = { [col] = pc }
  end
  local unknown = {}
  for _, pc in ipairs(pieces) do
    local sl = slotOf(pc)
    if sl then put(COL_OF[sl], pc) else unknown[#unknown + 1] = pc end
  end
  for _, pc in ipairs(unknown) do
    local col
    for c = 1, #COLS do if not (variants[1] and variants[1][c]) then col = c; break end end
    put(col or 1, pc)
  end
  if #variants == 0 then variants[1] = {} end
  return variants
end

-- how a place is written where there's little room
local ABBR = { ["Molten Core"] = "MC", ["Onyxia's Lair"] = "Onyxia", ["Blackwing Lair"] = "BWL", ["Zul'Gurub"] = "ZG", ["Ruins of Ahn'Qiraj"] = "AQ20",
  ["Temple of Ahn'Qiraj"] = "AQ40", ["Naxxramas"] = "Naxx", ["Blackrock Spire"] = "BRS", ["Blackrock Depths"] = "BRD", ["Scholomance"] = "Scholo",
  ["Stratholme"] = "Strat", ["Auction House"] = "AH" }
local KIND_WORD = { quest = "Quest", vendor = "Vendor", world = "World drop", ah = "AH", trash = "Trash" }
-- the two short lines under an icon: the place, and who there
local function cellWords(where)
  local p = where.places[1]
  if not p then return "", "no source" end
  local who = KIND_WORD[p.kind] or p.who
  if p.kind == "token" then who = "Token" end
  return ABBR[p.place] or p.place, who
end

local function cellEnter(self)
  local d = self.data
  if not d then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  local ok = pcall(function()
    if d.link then GameTooltip:SetHyperlink(d.link) else GameTooltip:SetItemByID(d.id) end
  end)
  if not ok then GameTooltip:SetText(d.name or "Item", 1, 1, 1) end
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine(STATE_TXT[d.state] or "", 1, 1, 1)
  if d.where then GameTooltip:AddLine(d.where, 0.8, 0.8, 0.8, true) end
  if d.upText then GameTooltip:AddLine(d.upText, 1, 1, 1, true) end
  GameTooltip:AddLine("Click for how to get it  \194\183  Shift-click to link  \194\183  Ctrl-click to preview", 0.6, 0.6, 0.6, true)
  GameTooltip:Show()
end
local function linkOrTry(id, link)
  link = link or select(2, RG.ItemInfo(id))
  local insert = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
  if link and IsModifiedClick and IsModifiedClick("CHATLINK") and insert then insert(link); return true end
  if link and IsModifiedClick and IsModifiedClick("DRESSUP") and DressUpItemLink then DressUpItemLink(link); return true end
end
local function cellClick(self, btn)
  local d = self.data
  if not d or linkOrTry(d.id, d.link) then return end
  if d.open then d.open() end
end

local LABEL_W = 112
local function metrics(K, r)
  local w = r:GetWidth()
  if not w or w < 200 then w = 560 end
  local lw = math.min(K.sz(LABEL_W), math.floor(w * 0.22))
  local cw = (w - lw - K.sz(10)) / #COLS
  local isz = math.max(K.sz(16), math.min(K.sz(36), math.floor(cw) - 8))
  return w, lw, cw, isz
end

local function cell(K, r, i)
  local kd = kids(r)
  local c = kd.cells[i]
  if c then return c end
  c = CreateFrame("Button", nil, r)
  c.bd = c:CreateTexture(nil, "ARTWORK")
  c.ic = c:CreateTexture(nil, "OVERLAY"); c.ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  c.up = c:CreateFontString(nil, "OVERLAY")
  c.lb = c:CreateFontString(nil, "OVERLAY"); c.lb:SetJustifyH("CENTER"); c.lb:SetWordWrap(false)
  c.lb2 = c:CreateFontString(nil, "OVERLAY"); c.lb2:SetJustifyH("CENTER"); c.lb2:SetWordWrap(false)
  c:RegisterForClicks("AnyUp")
  c:SetScript("OnEnter", cellEnter)
  c:SetScript("OnLeave", function() GameTooltip:Hide() end)
  c:SetScript("OnClick", cellClick)
  kd.cells[i] = c
  return c
end

-- the column names above the grid
local function columnHeads(K, n)
  local r = widgetRow(K, n, 18)
  local _, lw, cw = metrics(K, r)
  -- (in a narrow window the names would run into each other: short ones, all alike)
  local short = false
  for i, name in ipairs(COLS) do
    local fs = namedFS(K, r, "col" .. i, K.FONT_BODY, 10)
    fs:SetWidth(0); fs:SetText(COL_NAME[name]:upper())
    if fs:GetStringWidth() > cw - 2 then short = true end
  end
  for i, name in ipairs(COLS) do
    local fs = namedFS(K, r, "col" .. i, K.FONT_BODY, short and 9 or 10)
    fs:ClearAllPoints(); fs:SetPoint("CENTER", r, "LEFT", lw + (i - 0.5) * cw, 0)
    fs:SetWordWrap(false); fs:SetText(short and COL_SHORT[name] or COL_NAME[name]:upper()); fs:SetWidth(cw - 1)
    fs:SetTextColor(unpack(K.T.dim)); fs:Show()
  end
end

-- one row of the grid: the set's label, then its pieces in their slot columns
local function gridRow(K, n, label, variant, info, onSelect, onPiece)
  local r = widgetRow(K, n, 8 + 36 + 3 + 26 + 4)
  local _, lw, cw, isz = metrics(K, r)
  K.backdrop(r, K.T.small, nil, 10)
  r.hl:Show()
  r.onClick = onSelect
  r.tip = "Click to see this set piece by piece."
  -- the label column: tier, set name, slots filled, bar
  local t1 = namedFS(K, r, "tier", K.FONT_SEMI, 12)
  t1:ClearAllPoints(); t1:SetPoint("TOPLEFT", r, "TOPLEFT", K.sz(12), -K.sz(10)); t1:SetJustifyH("LEFT")
  t1:SetText(label.tier); t1:SetTextColor(unpack(K.T.text)); t1:Show()
  local t2 = namedFS(K, r, "name", K.FONT_BODY, 10.5)
  t2:ClearAllPoints(); t2:SetPoint("TOPLEFT", t1, "BOTTOMLEFT", 0, -K.sz(2)); t2:SetJustifyH("LEFT")
  t2:SetWidth(lw - K.sz(14)); t2:SetWordWrap(false)
  t2:SetText(label.name); t2:SetTextColor(unpack(K.T.dim)); t2:Show()
  local t3 = namedFS(K, r, "count", K.FONT_NUM, 12)
  local bg, fill = namedTex(r, "barBg", "ARTWORK"), namedTex(r, "barFill", "OVERLAY")
  if info then
    t3:ClearAllPoints(); t3:SetPoint("TOPLEFT", t2, "BOTTOMLEFT", 0, -K.sz(5)); t3:SetJustifyH("LEFT")
    local done = info.have >= info.total
    t3:SetText(string.format("%d / %d", info.have, info.total)); t3:SetTextColor(unpack(done and K.T.green or K.T.text)); t3:Show()
    local bw = lw - K.sz(18)
    bg:ClearAllPoints(); bg:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", K.sz(12), K.sz(7)); bg:SetSize(bw, K.sz(4)); bg:SetColorTexture(0.12, 0.17, 0.22, 0.9); bg:Show()
    fill:ClearAllPoints(); fill:SetPoint("BOTTOMLEFT", bg, "BOTTOMLEFT", 0, 0); fill:SetSize(math.max(1, bw * (info.total > 0 and info.have / info.total or 0)), K.sz(4))
    local fc = done and K.T.green or K.T.gold
    fill:SetColorTexture(fc[1], fc[2], fc[3], 1); fill:SetShown(info.have > 0)
  else t3:Hide(); bg:Hide(); fill:Hide() end
  -- the icons
  for ci = 1, #COLS do
    local c = cell(K, r, ci)
    local pc = variant[ci]
    if not pc then
      c:Hide()
    else
      local name, link = K.itemName(pc.id)
      local col = BORDER[pc.state] or BORDER.missing
      c:SetSize(cw, r.h); c:ClearAllPoints(); c:SetPoint("TOPLEFT", r, "TOPLEFT", lw + (ci - 1) * cw, 0)
      c.bd:ClearAllPoints(); c.bd:SetPoint("TOP", c, "TOP", 0, -K.sz(8)); c.bd:SetSize(isz + 4, isz + 4)
      c.bd:SetColorTexture(col[1], col[2], col[3], 1)
      c.ic:ClearAllPoints(); c.ic:SetPoint("CENTER", c.bd, "CENTER", 0, 0); c.ic:SetSize(isz, isz)
      c.ic:SetTexture(iconOf(pc.id))
      local have = pc.state ~= "missing"
      c.ic:SetDesaturated(not have); c.ic:SetAlpha(have and 1 or 0.6)
      c.up:ClearAllPoints(); c.up:SetPoint("BOTTOMRIGHT", c.ic, "BOTTOMRIGHT", -1, 2)
      K.font(c.up, K.FONT_SEMI, K.sz(10), "OUTLINE")
      if pc.up and not have then c.up:SetText(pctText(pc.up)); c.up:SetTextColor(0.37, 0.82, 0.54); c.up:Show() else c.up:Hide() end
      local where = RG.TierWhere(pc.id, pc.g)
      local place, who = cellWords(where)
      K.font(c.lb, K.FONT_BODY, K.sz(9.5)); K.font(c.lb2, K.FONT_BODY, K.sz(9))
      c.lb:ClearAllPoints(); c.lb:SetPoint("TOP", c.bd, "BOTTOM", 0, -K.sz(2)); c.lb:SetWidth(cw - 3); c.lb:SetText(place)
      c.lb2:ClearAllPoints(); c.lb2:SetPoint("TOP", c.lb, "BOTTOM", 0, -1); c.lb2:SetWidth(cw - 3); c.lb2:SetText(who)
      c.lb:SetTextColor(unpack(have and K.T.text or K.T.gold)); c.lb2:SetTextColor(unpack(K.T.dim)); c.lb:Show(); c.lb2:Show()
      c.data = {
        id = pc.id, link = link, name = name, state = pc.state, where = RG.TierLine(where),
        upText = pc.up and (pctText(pc.up) .. " over " .. wornName(pc.up.slot)) or nil,
        open = function() onPiece(pc.id) end,
      }
      c:Show()
    end
  end
end

-- ---------------------------------------------------------------------------
-- A set's pieces, as far as you've got them
-- ---------------------------------------------------------------------------
local QUALITY = { [0] = { 0.62, 0.62, 0.62 }, { 1, 1, 1 }, { 0.31, 0.88, 0.35 }, { 0.35, 0.67, 1 }, { 0.75, 0.48, 1 }, { 1, 0.6, 0.2 } }
local function have(pc) return pc.state == "equipped" or pc.state == "owned" end
-- { set, pieces in slot order, filled = slots you have, slots, slotOfPiece = { [id] = column } }
local function setInfo(set)
  local p = RG.TierProgress(set)
  local variants = layoutSet(p.pieces)
  local out = { set = set, progress = p, variants = variants, pieces = {}, col = {}, done = {}, have = 0, slots = 0 }
  for ci = 1, #COLS do
    local any
    for _, v in ipairs(variants) do
      local pc = v[ci]
      if pc then
        any = true; out.pieces[#out.pieces + 1] = pc; out.col[pc.id] = ci
        if have(pc) then out.done[ci] = true end
      end
    end
    if any then out.slots = out.slots + 1; if out.done[ci] then out.have = out.have + 1 end end
  end
  return out
end
local function nameOf(pc) return (RG.ItemInfo(pc.id)) or (pc.g and pc.g.name) or ("Item " .. pc.id) end
local function qualityOf(pc) return QUALITY[select(3, RG.ItemInfo(pc.id)) or 4] or QUALITY[4] end
-- the piece to go after next: one whose token you hold, else the biggest upgrade, else the first you lack
local function nextPiece(info)
  local best
  for _, pc in ipairs(info.pieces) do
    if not have(pc) and not info.done[info.col[pc.id]] then
      if pc.state == "token" then return pc end
      if not best or (pc.up and (not best.up or pc.up.d > best.up.d)) then best = pc end
    end
  end
  return best
end
local function follow(wp, name)
  if not wp then return end
  RG.Follow({ wp[1], wp[2], wp[3], wp[4] or name })
end

-- the card under a piece you've opened: where it drops, how a token is handed in, and the buttons
local function detail(K, n, pc, where)
  local DP = RG.DungeonPage
  local c, r; c, r, n = DP.custom(n, "tdetail")
  local T = K.T
  DP.box(c, { 0.09, 0.075, 0.048, 1 }, { 0.54, 0.416, 0.227, 1 })
  c.lines, c.btns = c.lines or {}, c.btns or {}
  local W = K.width()
  local y, used = 8, 0
  local green, gold = { 0.56, 0.9, 0.6 }, T.gold
  local function line(e)
    used = used + 1
    local b = c.lines[used]
    if not b then
      b = CreateFrame("Button", nil, c)
      b.t, b.r = b:CreateFontString(nil, "OVERLAY"), b:CreateFontString(nil, "OVERLAY")
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.92, 0.65, 0.08)
      b:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
      b:SetScript("OnEnter", function(self)
        if self.itemID and not self.tip then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(self.itemID); GameTooltip:Show()
        elseif self.tip then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show() end
      end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      c.lines[used] = b
    end
    if e.head and used > 1 then y = y + 5 end
    DP.face(b.r, K.sz(11)); b.r:SetText(e.r or ""); b.r:ClearAllPoints(); b.r:SetPoint("TOPRIGHT", -2, -1)
    local rc = e.rcolor or T.dim; b.r:SetTextColor(rc[1], rc[2], rc[3], 1)
    local rw = (e.r and e.r ~= "") and (b.r:GetStringWidth() + 12) or 0
    local w = W - 28
    DP.face(b.t, K.sz(e.head and 10.5 or 12), e.head); b.t:SetText(e.head and e.head:upper() or e.t); b.t:SetJustifyH("LEFT"); b.t:SetWordWrap(true)
    b.t:SetWidth(math.max(80, w - rw)); b.t:ClearAllPoints(); b.t:SetPoint("TOPLEFT", 2, -1)
    local tc = e.head and gold or e.color or T.text; b.t:SetTextColor(tc[1], tc[2], tc[3], 1)
    local h = DP.textHeight(b.t, math.max(80, w - rw)) + (e.head and 3 or 5)
    b:SetSize(w, h); b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", 14, -y)
    b.fn, b.tip, b.itemID, b.row = e.fn, e.tip, e.itemID, e
    b:EnableMouse((e.fn or e.tip or e.itemID) and true or false)
    b:Show()
    y = y + h
  end
  local turnin = where.turnin
  local first = where.places[1]
  local obtained = first and (first.kind == "quest" or first.kind == "vendor")
  if first then
    line({ head = where.token and (where.token .. " drops from") or (obtained and "How to get it" or "Where it drops") })
  elseif not turnin then line({ t = "No source is listed for this piece yet.", color = T.dim }) end
  local classic = false
  for _, p in ipairs(where.places) do
    local words
    if p.kind == "trash" then words = p.place .. "  \194\183  its other creatures" .. (p.note and (", such as " .. p.note) or "")
    elseif p.kind == "world" then words = p.place .. "  \194\183  any of its creatures, such as " .. p.who
    elseif p.kind == "ah" then words = "Auction House  \194\183  it binds when equipped, so anyone can sell it"
    else words = p.place .. "  \194\183  " .. p.who end
    local ch = RG.TierChance(p.chance)
    if ch then classic = true end
    local wp, place = p.wp, p.place
    line({ t = words, r = (ch or "") .. (wp and ((ch and "    " or "") .. "|cfff0d080arrow|r") or ""),
      fn = wp and function() follow(wp, place) end or nil,
      tip = wp and ("Click: the arrow to " .. tostring(wp[4] or place) .. ".") or nil })
    for _, l in ipairs(p.lines or {}) do
      if l[1] ~= "Quest" and l[1] ~= "Vendor" and l[1] ~= "Where" then line({ t = GREY .. l[1] .. ":|r " .. l[2] }) end
    end
  end
  if turnin then
    classic = true
    line({ head = "Then hand it in" })
    local wp = turnin.wp
    line({ t = turnin.npc .. (turnin.where ~= "" and ("  \194\183  " .. turnin.where) or ""), r = wp and "|cfff0d080arrow|r" or "",
      fn = wp and function() follow(wp, turnin.npc) end or nil, tip = "Quest: " .. turnin.title })
    if turnin.rep then
      local value, mine = RG.TierStanding(turnin.rep[1])
      local met = value and value >= turnin.rep[3]
      line({ t = "Reputation: " .. turnin.rep[2] .. ", " .. turnin.rep[4], r = met and "you have it" or (mine and ("you: " .. mine) or ""), rcolor = met and green or T.dim })
    end
    for _, need in ipairs(turnin.needs or {}) do
      local got = RG.TierCount(need[1])
      line({ t = need[3], itemID = need[1], r = math.min(got, 999) .. " / " .. need[2], color = got >= need[2] and green or T.text, rcolor = got >= need[2] and green or T.dim })
    end
  end
  -- the buttons
  local list = {}
  local arrowTo, arrowName
  if turnin and pc.state == "token" and turnin.wp then arrowTo, arrowName = turnin.wp, turnin.npc
  else for _, p in ipairs(where.places) do if not arrowTo and p.wp then arrowTo, arrowName = p.wp, p.place end end end
  if arrowTo then
    -- (a quest giver or vendor is a person: their name, not the town's)
    if first and (first.kind == "quest" or first.kind == "vendor") and arrowTo[4] then arrowName = arrowTo[4] end
    list[#list + 1] = { "Guide me to " .. tostring(arrowName), function() follow(arrowTo, arrowName) end, true }
  end
  local dun
  for _, p in ipairs(where.places) do if not dun and p.dungeon then dun = p end end
  if dun then
    list[#list + 1] = { "Open " .. dun.dungeon .. "'s page", function() RG.ShowDungeon(dun.dungeon, dun.boss and "bosses" or "over", dun.boss and { boss = dun.boss } or nil) end }
  end
  list[#list + 1] = { "Item details", function() if pc.g and RG.ShowItemSource then RG.ShowItemSource(pc.g, pc.up and { note = GREEN .. pctText(pc.up) .. "|r" .. GREY .. " over " .. wornName(pc.up.slot) .. "|r" } or nil) end end }
  y = y + 6
  local x, h = 14, math.max(22, K.sz(24))
  for i, e in ipairs(list) do
    local b = c.btns[i]
    if not b then
      b = CreateFrame("Button", nil, c, "BackdropTemplate")
      b.t = b:CreateFontString(nil, "OVERLAY"); b.t:SetPoint("CENTER", 0, 0)
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 1, 1, 0.08)
      b:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
      c.btns[i] = b
    end
    DP.face(b.t, K.sz(11), true); b.t:SetText(e[1]:upper())
    if e[3] then DP.box(b, { 0.914, 0.749, 0.306, 1 }, { 0.96, 0.84, 0.54, 1 }); b.t:SetTextColor(0.23, 0.165, 0.07, 1)
    else DP.box(b, T.raised, { 0.54, 0.416, 0.227, 1 }); b.t:SetTextColor(T.subT[1], T.subT[2], T.subT[3], 1) end
    local bw = math.min(W - 28, b.t:GetStringWidth() + 28)
    if x > 14 and x + bw > W - 14 then x = 14; y = y + h + 5 end
    b:SetSize(bw, h); b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", x, -y)
    b.fn, b.label = e[2], e[1]
    b:Show()
    x = x + bw + 6
  end
  y = y + h + 6
  if classic then line({ t = "Drop chances and hand-ins are Classic's; WoW Forever may differ.", color = T.dim }) end
  for i = used + 1, #c.lines do c.lines[i]:Hide() end
  for i = #list + 1, #c.btns do c.btns[i]:Hide() end
  r.h = y + 6
  r:Show()
  return n
end

-- bring the row of the piece you jumped to into view
local function scrollToRow(K, index)
  C_Timer.After(0.05, function()
    local r = K.rows[index]
    local content = r and r:GetParent()
    local sf = content and content:GetParent()
    local top, ct = r and r:GetTop(), content and content:GetTop()
    if not (sf and sf.SetVerticalScroll and top and ct) then return end
    local range = sf.GetVerticalScrollRange and sf:GetVerticalScrollRange() or 0
    sf:SetVerticalScroll(math.max(0, math.min(range, ct - top - 4)))
  end)
end

local function viewPieces(K, n, info)
  local state, DP = K.state, RG.DungeonPage
  local set = info.set
  local nx = nextPiece(info)
  local open = state.tierOpen
  if open == nil and nx then open = nx.id end
  n = DP.group(n, set.name, info.have .. " of " .. info.slots .. " yours", info.have > 0 and { 0.56, 0.9, 0.6 } or nil)
  if info.have >= info.slots and info.slots > 0 then n = DP.words(n, "You have the whole set.", { 0.56, 0.9, 0.6 }) end
  -- Tier 0.5: how far along its quest chain you are, and the next quest (a click: the arrow to whoever gives or takes it)
  local ch = set.chain and RG.T05Chain and RG.T05Chain()
  if ch then
    local nx = ch.next
    local wp = nx and nx.wp
    n = DP.line(n, { icon = "Interface\\Icons\\INV_Misc_Book_09", title = nx and ("Quest chain: " .. ch.done .. " of " .. ch.total .. " done") or ("Quest chain: all " .. ch.total .. " done"),
      sub = nx and ((nx.inLog and "In your log: " or "Next: ") .. nx.name .. (nx.who and ("  \194\183  " .. (nx.inLog and "hand in to " or "from ") .. nx.who) or ""))
        or "Done: the set's vendors sell each spec's version of its pieces now",
      right = wp and "arrow" or nil, rightColor = K.T.title, key = "tierchain",
      fn = wp and function() follow(wp, nx.who) end or nil })
  end
  local jump
  for _, pc in ipairs(info.pieces) do
    local id = pc.id
    local where = RG.TierWhere(id, pc.g)
    local st = pc.state
    local right, rc
    if st == "equipped" then right, rc = "Equipped", { 0.56, 0.9, 0.6 }
    elseif st == "owned" then right, rc = "In your bags", { 0.29, 0.64, 1 }
    elseif st == "token" then right, rc = "Token in your bags: hand it in", K.T.gold
    elseif info.done[info.col[id]] then right, rc = "Slot filled", K.T.dim
    else right = (nx and nx.id == id and "Next  " or "") .. (pc.up and pctText(pc.up) or ""); rc = pc.up and { 0.56, 0.9, 0.6 } or K.T.gold end
    local on = open == id
    n = DP.line(n, { icon = iconOf(id), iconSize = 30, iconDim = st == "missing", iconEdge = BORDER[st] or BORDER.missing, itemID = id,
      title = nameOf(pc), titleColor = qualityOf(pc), sub = COL_NAME[COLS[info.col[id]]] .. "  \194\183  " .. RG.TierLine(where),
      right = right, rightColor = rc, picked = on, key = "tierpiece",
      fn = function() if linkOrTry(id) then return end state.tierOpen = (not on) and id or false; RG.RefreshUINow() end })
    if on then
      if state.tierJump == id then jump = n; state.tierJump = nil end
      n = detail(K, n, pc, where)
    end
  end
  local bonuses = RG.SetBonuses(set)
  if bonuses then
    n = DP.group(n, "Set bonuses")
    for _, b in ipairs(bonuses) do
      n = DP.words(n, b.n .. " pieces: " .. b.text .. ((info.progress.have >= b.n) and "  (active)" or ""), (info.progress.have >= b.n) and { 0.56, 0.9, 0.6 } or K.T.text)
    end
  elseif set.half then n = DP.words(n, "The class quest set and Pix Xizzix's pieces have no set bonus. Pick the pieces that suit your spec.") end
  if jump then scrollToRow(K, jump) end
  return n
end

-- ---------------------------------------------------------------------------
-- Where to go: the pieces you still need, by the place that has them
-- ---------------------------------------------------------------------------
local function raidSize(place)
  for _, r in ipairs(RG.RAID_ORDER or {}) do if r.raid == place then return r.size, r.bosses end end
end
local function viewPlaces(K, n, infos, openPiece)
  local DP = RG.DungeonPage
  local groups, order, hand = {}, {}, {}
  local many = #infos > 1
  local seenPiece = {}
  for _, entry in ipairs(infos) do
    local info, index = entry[1], entry[2]
    for _, pc in ipairs(info.pieces) do
      if not have(pc) and not info.done[info.col[pc.id]] and not seenPiece[pc.id] then
        seenPiece[pc.id] = true
        local where = RG.TierWhere(pc.id, pc.g)
        if pc.state == "token" then hand[#hand + 1] = { pc = pc, set = index, where = where }
        else
          local onlyAH = true
          for _, p in ipairs(where.places) do if p.kind ~= "ah" then onlyAH = false end end
          local mine = {}
          for _, p in ipairs(where.places) do
            if p.kind ~= "ah" or onlyAH then
              local g = groups[p.place]
              if not g then g = { place = p.place, list = {}, kind = p.kind }; groups[p.place] = g; order[#order + 1] = g end
              g.wp = g.wp or p.wp
              g.dungeon = g.dungeon or p.dungeon
              local e = mine[p.place]
              if not e then e = { pc = pc, set = index, tier = info.set.tier, whos = {}, kind = p.kind, chance = p.chance }; mine[p.place] = e; g.list[#g.list + 1] = e end
              local who = p.kind == "trash" and "Trash" or (p.kind == "world" and "Any creature there") or p.who
              e.whos[#e.whos + 1] = who
              if p.chance and (not e.chance or p.chance > e.chance) then e.chance = p.chance end
            end
          end
        end
      end
    end
  end
  if #hand > 0 then
    n = DP.group(n, "Hand in now", #hand .. (#hand == 1 and " token" or " tokens") .. " in your bags", K.T.gold)
    for _, e in ipairs(hand) do
      local t = e.where.turnin
      n = DP.line(n, { icon = iconOf(e.pc.id), iconSize = 30, iconEdge = BORDER.token, itemID = e.pc.id, title = nameOf(e.pc), titleColor = qualityOf(e.pc),
        sub = t and (t.npc .. (t.where ~= "" and ("  \194\183  " .. t.where) or "")) or "Hand its token in",
        right = t and (RG.TierReady(t) and "Ready" or "Needs more") or "", rightColor = t and RG.TierReady(t) and { 0.56, 0.9, 0.6 } or K.T.dim,
        key = "tierplace", fn = function() openPiece(e.set, e.pc.id) end })
    end
  end
  local RANK = { raid = 1, token = 1, trash = 1, dungeon = 1, world = 1, quest = 2, vendor = 2, other = 3, ah = 4 }
  table.sort(order, function(a, b)
    local ra, rb = RANK[a.kind] or 3, RANK[b.kind] or 3
    if ra ~= rb then return ra < rb end
    if #a.list ~= #b.list then return #a.list > #b.list end
    return a.place < b.place
  end)
  if #order == 0 and #hand == 0 then return DP.words(n, "Nothing left to get here: you have every piece.", { 0.56, 0.9, 0.6 }) end
  for _, g in ipairs(order) do
    local size, bosses = raidSize(g.place)
    n = DP.group(n, g.place .. (size and ("  \194\183  " .. size .. " players") or ""), #g.list .. (#g.list == 1 and " piece for you" or " pieces for you"))
    if g.wp then
      local wp, place = g.wp, g.place
      n = DP.line(n, { icon = "Interface\\Icons\\INV_Misc_Map_01", title = "Guide me there", sub = wp[4] or place, key = "tierway",
        right = "arrow", rightColor = K.T.title, fn = function() follow(wp, place) end })
    end
    local at = {}
    for i, b in ipairs(bosses or {}) do at[b] = i end
    table.sort(g.list, function(a, b)
      local x, y = at[a.whos[1]] or 99, at[b.whos[1]] or 99
      if x ~= y then return x < y end
      return a.pc.id < b.pc.id
    end)
    for _, e in ipairs(g.list) do
      local pc = e.pc
      local who = table.concat(e.whos, ", ", 1, math.min(3, #e.whos))
      n = DP.line(n, { icon = iconOf(pc.id), iconSize = 30, iconDim = true, iconEdge = BORDER.missing, itemID = pc.id, title = who,
        sub = nameOf(pc) .. (e.kind == "token" and "  (its token)" or "") .. (many and ("  \194\183  " .. e.tier) or ""), subColor = qualityOf(pc),
        right = RG.TierChance(e.chance) or "", key = "tierplace", fn = function() openPiece(e.set, pc.id) end })
    end
  end
  return DP.words(n, "Drop chances are Classic's; WoW Forever may differ.")
end

-- ---------------------------------------------------------------------------
-- The Tier sets view: a set (or all of them), piece by piece or by place
-- ---------------------------------------------------------------------------
local function viewTiers(K, n, sc)
  local state = K.state
  local sets = RG.TierList()
  if #sets == 0 then n = n + 1; note(K, n, GREY .. "No tier sets for your class.|r"); return n end
  local sel = state.tierSet
  -- (a tier asked for by name: the tracker going for a tier set; and no "All sets" now, a tab a tier: the user's pick)
  if state.tierWant then
    for i, s in ipairs(sets) do if s.tier == state.tierWant then sel = i end end
    state.tierWant, state.tierSet = nil, sel
  end
  if sel == "all" then sel = nil end
  if not (sel and sets[sel]) then
    -- the first view: the newest raid set you already have a piece of, else the first raid set
    sel = nil
    for i, s in ipairs(sets) do if s.raid and RG.TierProgress(s).have > 0 then sel = i end end
    if not sel then for i, s in ipairs(sets) do if s.tier == "Tier 1" then sel = i end end end
    sel = sel or 1
    state.tierSet = sel
  end
  local infos = {}
  for i, set in ipairs(sets) do infos[i] = setInfo(set) end
  local function pick(v) return function() state.tierSet = v; state.tierOpen = nil; if K.scrollTop then K.scrollTop() end; RG.RefreshUINow() end end
  local chips = {}
  for i, info in ipairs(infos) do
    chips[#chips + 1] = { info.set.tier .. "  " .. info.have .. "/" .. info.slots, on = sel == i, fn = pick(i), tip = info.set.name }
  end
  n = n + 1; RG.UIChips(K.getRow(n), chips)
  local places = state.tierView == "places"
  local function view(v) return function() state.tierView = v; if K.scrollTop then K.scrollTop() end; RG.RefreshUINow() end end
  n = n + 1
  RG.UIChips(K.getRow(n), { { sel == "all" and "Every set at a glance" or "Piece by piece", on = not places, fn = view(nil) },
    { "Where to go", on = places, fn = view("places"), tip = "The pieces you still need, grouped by the raid or dungeon that has them." } })
  local function openPiece(index, id)
    state.tierSet, state.tierView, state.tierOpen, state.tierJump = index, nil, id, id
    RG.RefreshUINow()
  end
  if places then
    local want = {}
    if sel == "all" then for i, info in ipairs(infos) do want[#want + 1] = { info, i } end
    else want[1] = { infos[sel], sel } end
    return viewPlaces(K, n, want, openPiece)
  end
  if sel ~= "all" then return viewPieces(K, n, infos[sel]) end
  n = n + 1; columnHeads(K, n)
  for i, info in ipairs(infos) do
    local set = info.set
    for vi, v in ipairs(info.variants) do
      n = n + 1
      local label = { tier = vi == 1 and set.tier or (set.tier .. " (alt)"), name = vi == 1 and (set.half and "Class quest set" or set.name) or "other choice" }
      gridRow(K, n, label, v, vi == 1 and { have = info.have, total = info.slots } or nil, pick(i), function(id) openPiece(i, id) end)
    end
  end
  n = n + 1; note(K, n, GREY .. "Border: green worn, blue in bags or bank, gold token in bags, grey not yet. A green +% is how much a piece would upgrade you. Click one for how to get it.|r")
  return n
end

-- ---------------------------------------------------------------------------
-- View 3: raids
-- ---------------------------------------------------------------------------
local function viewRaids(K, n, sc)
  local state = K.state
  local raids = RG.RAID_ORDER or {}
  if #raids == 0 then return n end
  local idx = state.raidIdx
  if not idx then
    -- the first view: the raid with the most upgrades for you
    local bestN = -1
    idx = 1
    for i, r in ipairs(raids) do
      local c = 0
      for _, l in pairs(sc.byBoss[r.raid] or {}) do c = c + #l end
      if c > bestN then bestN, idx = c, i end
    end
    state.raidIdx = idx
  end
  local labels = {}
  for i, r in ipairs(raids) do labels[i] = SHORT[r.raid] or r.raid end
  n = n + 1
  cycleRow(K, n, "Raid", labels, idx, "Interface\\Icons\\INV_Misc_Map_01", "Click for the next raid, right-click for the previous.", function(i) state.raidIdx = i; RG.RefreshUI() end)
  local raid = raids[idx]
  local per = sc.byBoss[raid.raid] or {}
  local total = 0
  local ranked = {}
  for _, b in ipairs(raid.bosses) do
    local l = per[b] or {}
    total = total + #l
    local sum = 0
    for _, u in ipairs(l) do sum = sum + u.d end
    ranked[#ranked + 1] = { b = b, c = #l, sum = sum, cleared = RG.RaidCleared(raid.raid, b) }
  end
  table.sort(ranked, function(a, b) if a.c ~= b.c then return a.c > b.c end return a.sum > b.sum end)
  local order = {}
  for _, r in ipairs(ranked) do if r.c > 0 and #order < 3 then order[#order + 1] = r.b end end
  n = n + 1
  K.setItem(K.getRow(n), nil, nil, (total > 0 and GREEN or GREY) .. total .. " upgrade" .. (total == 1 and "" or "s") .. " for you in " .. raid.raid .. "|r",
    GREY .. (#order > 0 and ("Most upgrades: " .. table.concat(order, ", ")) or "Nothing here beats your gear yet") .. "  ·  " .. raid.size .. " players|r", "", "", total > 0 and "green" or nil, nil, true)
  K.rows[n].icon:SetTexture("Interface\\Icons\\INV_Misc_Head_Dragon_01"); K.rows[n].tip = nil
  for _, b in ipairs(raid.bosses) do
    local l = per[b] or {}
    local names = {}
    for i = 1, math.min(3, #l) do
      local nm = RG.ItemInfo(l[i].g.id) or l[i].g.name or "item"
      local tok = select(2, RG.RaidBossOf(l[i].g.src))
      names[#names + 1] = (tok and (tok .. " token") or nm) .. GREEN .. " " .. pctText(l[i]) .. "|r"
    end
    local cleared = RG.RaidCleared(raid.raid, b)
    n = n + 1
    K.setItem(K.getRow(n), nil, nil, (cleared and "|TInterface\\AddOns\\Waypath\\Media\\Check:12:12|t " or "") .. ((#l > 0) and (WHITE .. b .. "|r") or (GREY .. b .. "|r")),
      (#l > 0) and (GREY .. table.concat(names, GREY .. "  ·  |r") .. (#l > 3 and (GREY .. "  +" .. (#l - 3) .. " more") or "") .. "|r") or (GREY .. "Nothing for you|r"),
      (#l > 0) and (GREEN .. #l .. (#l == 1 and " upgrade|r" or " upgrades|r")) or "", cleared and (GOLD .. "Cleared this week|r") or "", nil, nil, true)
    K.rows[n].icon:SetTexture(#l > 0 and "Interface\\Icons\\INV_Misc_Head_Dragon_01" or "Interface\\Icons\\INV_Misc_QuestionMark")
    local first = l[1]
    if first then K.rows[n].onClick = function() RG.ShowItemSource(first.g, { note = GREEN .. pctText(first) .. "|r" .. GREY .. " over " .. wornName(first.slot) .. "|r" }) end end
    K.rows[n].tip = first and "Click for the best piece it drops for you." or nil
  end
  n = n + 1; note(K, n, GREY .. "Drops come from the game's loot tables. A tick means you killed it this week (your saved raid lockouts).|r")
  return n
end

-- ---------------------------------------------------------------------------
-- The section
-- ---------------------------------------------------------------------------
function RG.RaidRender(n, K)
  if not RG.RaidShown() then return n end
  local state = K.state
  local KEYS = { "up", "tier", "raid" }
  local view = state.raidView
  local vi = 1
  for i, k in ipairs(KEYS) do if k == view then vi = i end end
  view = KEYS[vi]
  local sc = RG.RaidScan()
  -- Upgrades / Tier sets / Raids: filter chips, as on the other pages
  local list = {}
  for i, label in ipairs({ "Upgrades", "Tier sets", "Raids" }) do
    list[i] = { label, on = i == vi, fn = function() state.raidView = KEYS[i]; state.raidSlot = nil; RG.RefreshUINow() end }
  end
  n = n + 1; RG.UIChips(K.getRow(n), list)
  if sc.loading > 0 then n = n + 1; note(K, n, GREY .. sc.loading .. " items are still loading from the game. This updates itself.|r") end
  local ok, res = pcall(function()
    local m = n
    if view == "up" then
      if state.raidSlot then m = viewRoutes(K, m, state.raidSlot) else m = viewUpgrades(K, m, sc) end
    elseif view == "tier" then m = viewTiers(K, m, sc)
    elseif view == "raid" then m = viewRaids(K, m, sc) end
    return m
  end)
  if ok then return res end
  if RG.RecordError then RG.RecordError("RaidRender: " .. tostring(res)) end
  return n
end

-- ---------------------------------------------------------------------------
-- Gear > Tier Sets (the user's pick, 2026-12-03: a tab a tier): the tier sets view on a page of its own, and its button
-- to go for the set on the tracker (GearGoals.lua)
-- ---------------------------------------------------------------------------
function RG.TierSetsRender(n, K)
  if not RG.RaidShown() then return n end
  local ok, res = pcall(viewTiers, K, n, RG.RaidScan())
  if ok then return res end
  if RG.RecordError then RG.RecordError("TierSetsRender: " .. tostring(res)) end
  return n
end
function RG.TierSetsActions()
  local state = RG.UIState
  local sets = RG.TierList()
  local set = state and type(state.tierSet) == "number" and sets[state.tierSet] or nil
  if not set then return nil end
  local key = "tier:" .. set.tier
  local on = RG.GearGoalKey and RG.GearGoalKey() == key
  return { { on and ("Going for " .. set.tier) or ("Go for " .. set.tier), function()
    RG.SetGearGoal(key)
    if RG.SetTrackerView then RG.SetTrackerView("gear") end
  end, "The tracker's Gear Guide works toward " .. tostring(set.name) .. ", piece by piece.", off = on } }
end
