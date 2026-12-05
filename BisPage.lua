-- Waypath+ Gear > Best in Slot (the Gear redesign canvas, "Best in Slot A · Character sheet": the user's pick of
-- 2026-12-03). Its sets as chips along the top: Pre-raid (Waypath+'s pick for every slot, with yours on top), your own
-- goal sets, and + New goal set. A set is drawn as the character sheet: the slots where the game's character window has
-- them, the weapons under them, and in the middle how far along the set you are. Click a slot and the panel on the right
-- shows its piece and where it comes from (on Pre-raid, Waypath+'s own pick beside yours); Change item lists what can go
-- there (search by name or item ID, or Shift-click an item in your bags); Reset puts Waypath+'s pick back. The data is
-- GearGoals.lua's. UI.lua's RENDER.bis, SHOWCASE.bis and ACTIONS.bis call these.
local _, RG = ...
local BP = {}
RG.BisPage = BP
local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY
local AMBER_T, TEAL_T = "|cffe0a84e", "|cff8fd3e3"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local floor, max, min = math.floor, math.max, math.min

local function K() return RG.UIKit end
local function S() return RG.UIState end
local function sz(n) return K().sz(n) end
local function refresh() if RG.RefreshUINow then RG.RefreshUINow() end end

-- the character sheet: its left column, its right column, the weapons under them
local LEFT = { 1, 2, 3, 15, 5, 9, 10 }
local RIGHT = { 6, 7, 8, 11, 12, 13, 14 }
local WEAPONS = { 16, 17, 18 }
-- the game's own picture of an empty slot
local EMPTY = { [1] = "Head", [2] = "Neck", [3] = "Shoulder", [15] = "Chest", [5] = "Chest", [9] = "Wrists", [10] = "Hands", [6] = "Waist",
  [7] = "Legs", [8] = "Feet", [11] = "Finger", [12] = "Finger", [13] = "Trinket", [14] = "Trinket", [16] = "MainHand", [17] = "SecondaryHand", [18] = "Ranged" }
local function emptyIcon(inv) return "Interface\\PaperDoll\\UI-PaperDoll-Slot-" .. (EMPTY[inv] or "Chest") end

-- a slot's card: fill, edge, the colour of its words, and the word for where you stand with it (the mockup's)
local LOOK = {
  worn = { { 0.067, 0.106, 0.055 }, { 0.184, 0.42, 0.227 }, { 0.49, 0.788, 0.541 }, "Equipped" },
  bags = { { 0.114, 0.082, 0.043 }, { 0.42, 0.32, 0.149 }, { 0.878, 0.659, 0.306 }, "In your bags" },
  bank = { { 0.114, 0.082, 0.043 }, { 0.42, 0.32, 0.149 }, { 0.878, 0.659, 0.306 }, "In your bank" },
  todo = { { 0.082, 0.055, 0.035 }, { 0.227, 0.165, 0.086 }, { 0.69, 0.62, 0.48 }, "To get" },
  open = { { 0.071, 0.051, 0.035 }, { 0.42, 0.32, 0.149 }, { 0.878, 0.659, 0.306 }, "To pick" },
  empty = { { 0.059, 0.043, 0.027 }, { 0.2, 0.15, 0.08 }, { 0.604, 0.541, 0.416 }, "" },
  none = { { 0.047, 0.035, 0.024 }, { 0.15, 0.115, 0.07 }, { 0.48, 0.42, 0.31 }, "" },
}
local TEAL, TEAL_TEXT, SEL = { 0.247, 0.498, 0.569 }, { 0.561, 0.827, 0.89 }, { 0.847, 0.71, 0.416 }

local function box(f, bg, edge)
  if not f.rgBoxed then
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
    f.rgBoxed = true
  end
  f:SetBackdropColor(bg[1], bg[2], bg[3], 1); f:SetBackdropBorderColor(edge[1], edge[2], edge[3], 1)
end
local function qColor(q)
  local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
  if c then return { c.r, c.g, c.b }, c.hex end
  return nil, nil
end
local function itemTexts(id, g)
  local name, link, q = RG.ItemInfo(id)
  if not name and RG.RequestItem then RG.RequestItem(id) end
  -- (the item index knows every piece's name and quality before the game has told us; its name is WoW Forever's own, so it
  -- goes before the gear list's: the list's could be Classic's, and a slot showed both in turn while the game's item
  -- data came and went, the user's recording of 2026-12-04)
  local e = not (name and q) and RG.IndexEntry and RG.IndexEntry(id) or nil
  return name or (e and e.name) or (g and g.name) or ("Item " .. tostring(id)), link, q or (e and e.q)
end
local function slotName(inv, id) return RG.GoalSlotName and RG.GoalSlotName(inv, id) or "" end
-- "Cloth", "Staff"... (what the game calls the kind of item)
local function kindOf(id)
  local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if not (f and id) then return nil end
  local ok, _, _, sub = pcall(f, id)
  return ok and sub or nil
end
-- where a piece comes from, in a line
local function sourceText(id, g)
  if g and (g.src or g.how) then
    if RG.GearSourceText then
      local t = RG.GearSourceText(g)
      if t and t ~= "" then return (g.how and g.how ~= "" and (g.how .. ": ") or "") .. t end
    end
    return tostring(g.how or "") .. (g.src and (": " .. g.src) or "")
  end
  return RG.IndexWhere and RG.IndexWhere(id) or "Where it comes from isn't known"
end

-- ---------------------------------------------------------------------------
-- Which set, which slot
-- ---------------------------------------------------------------------------
-- the set on show: "pre", or the ID of one of your sets
local function where()
  local s = S()
  local w = s.bisWhere
  if w ~= "pre" and not (w and RG.GoalSet and RG.GoalSet(w)) then w = "pre"; s.bisWhere = w end
  return w
end
local function keyOf(w) return w == "pre" and "pre" or ("set:" .. tostring(w)) end
local function infoOf(w) return RG.GearGoalInfo(keyOf(w)) end
-- what a slot of the set holds: GearGoals.lua's { id, g, mine, have }, or { why } for a slot with no piece
local function slotOf(w, inv, info)
  local t = info.targets[inv]
  if t then return t end
  return { why = info.open[inv] or (w == "pre" and "none" or "empty") }
end
-- the slot picked: the one you clicked, else the first one to get
local function selected(w, info)
  local s = S()
  if s.bisSel then return s.bisSel end
  for _, inv in ipairs(RG.GOAL_SLOTS) do
    local t = info.targets[inv]
    if t and t.have ~= "worn" then return inv end
  end
  return 1
end

--- Open the tab on a set ("pre", a set's ID, or "new" for a new set of your own) and a slot
function RG.ShowBestInSlot(w, slot)
  local s = S()
  if w == "new" then
    local set = RG.NewGoalSet and RG.NewGoalSet()
    w = set and set.id or "pre"
    s.bisRename = set and true or nil
    s.bisSel = nil
  end
  s.bisWhere = w or s.bisWhere or "pre"
  if slot then s.bisSel = slot end
  s.bisPick, s.bisFind, s.bisDel = nil, nil, nil
  if RG.ShowTab then RG.ShowTab("bis") end
end

local function put(w, inv, id)
  local ok, why = RG.GoalPut(w, inv, id)
  local s = S()
  if ok then
    s.bisPick, s.bisFind, s.bisTyping = nil, nil, nil
    s.bisSel = inv
    refresh()
  elseif why and RG.Print then RG.Print(why) end
  return ok
end

-- ---------------------------------------------------------------------------
-- The character sheet
-- ---------------------------------------------------------------------------
-- a card's icon: the item's tooltip and what the card adds (only the icon: a card's tooltip covered the next cards as
-- the mouse crossed them; the user's ask of 2026-12-05, "the gear popups should only occur when you hover the item, not
-- the entire row or card")
local function cardEnter(self)
  local card = self:GetParent()
  local i = card and card.info
  if not i then return end
  if card.LockHighlight then card:LockHighlight() end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  if i.id then
    if not pcall(GameTooltip.SetItemByID, GameTooltip, i.id) then GameTooltip:SetText(i.name or "") end
    GameTooltip:AddLine(" ")
    if i.mine then GameTooltip:AddLine("Your pick for your " .. i.slot:lower() .. ".", TEAL_TEXT[1], TEAL_TEXT[2], TEAL_TEXT[3], true) end
    for _, l in ipairs(i.lines or {}) do GameTooltip:AddLine(l, 0.8, 0.8, 0.8, true) end
    GameTooltip:AddLine(GOLD .. "Click:|r " .. (i.clickTip or "this slot") .. "  ·  " .. GOLD .. "Right-click:|r where it comes from", 1, 1, 1, true)
  else
    GameTooltip:SetText(i.slot)
    GameTooltip:AddLine(i.name, 0.8, 0.8, 0.8, true)
    GameTooltip:AddLine(GOLD .. "Click:|r this slot", 1, 1, 1, true)
  end
  GameTooltip:Show()
end
local function cardClick(self, button)
  local i = self.info
  if not i then return end
  if i.id and button == "LeftButton" and IsModifiedClick then
    local _, link = RG.ItemInfo(i.id)
    local insert = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
    if link and IsModifiedClick("CHATLINK") and insert then insert(link) return end
    if link and IsModifiedClick("DRESSUP") and DressUpItemLink then DressUpItemLink(link) return end
  end
  if button == "RightButton" and i.id then
    if RG.ShowItemSource then RG.ShowItemSource(i.g or i.id) end
    return
  end
  -- (another page's sheet, Tier Sets: its own click)
  if i.select then i.select() return end
  local s = S()
  s.bisSel, s.bisPick = i.inv, nil
  refresh()
end
local function card(c, k)
  local b = c.items[k]
  if b then return b end
  b = CreateFrame("Button", nil, c, "BackdropTemplate")
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.iconBox = CreateFrame("Frame", nil, b, "BackdropTemplate")
  b.icon = b.iconBox:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 1, -1); b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
  b.tick = b.iconBox:CreateTexture(nil, "OVERLAY"); b.tick:SetSize(12, 12); b.tick:SetPoint("TOPRIGHT", 4, 4)
  b.tick:SetTexture("Interface\\AddOns\\Waypath\\Media\\Check"); b.tick:SetVertexColor(0.49, 0.788, 0.541, 1)
  b.slot = b:CreateFontString(nil, "OVERLAY"); b.slot:SetJustifyH("LEFT"); b.slot:SetWordWrap(false)
  b.tag = b:CreateFontString(nil, "OVERLAY"); b.tag:SetJustifyH("LEFT"); b.tag:SetWordWrap(false)
  b.chip = b:CreateFontString(nil, "OVERLAY"); b.chip:SetJustifyH("RIGHT"); b.chip:SetWordWrap(false)
  b.name = b:CreateFontString(nil, "OVERLAY"); b.name:SetJustifyH("LEFT"); b.name:SetWordWrap(false)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetPoint("TOPLEFT", 1, -1); b.hl:SetPoint("BOTTOMRIGHT", -1, 1); b.hl:SetColorTexture(1, 1, 1, 0.05)
  -- (the tooltip is the icon's; a click on the icon is the card's)
  b.iconHit = CreateFrame("Button", nil, b)
  b.iconHit:SetAllPoints(b.iconBox)
  b.iconHit:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.iconHit:SetScript("OnEnter", cardEnter)
  b.iconHit:SetScript("OnLeave", function(self) local cd = self:GetParent(); if cd.UnlockHighlight then cd:UnlockHighlight() end; GameTooltip:Hide() end)
  b.iconHit:SetScript("OnClick", function(self, button) cardClick(self:GetParent(), button) end)
  b:SetScript("OnClick", cardClick)
  c.items[k] = b
  return b
end
-- Paints a card. d = { inv, id, slot (its label), name, nameC, look (a LOOK entry), edge (over the look's), owned
-- (the icon in colour), tick, tag (a word beside the slot's name, in tagC), chip (the word at the right: the look's
-- by default), sel, info (what a point and a click use: { inv, id, g, slot, name, mine, lines, clickTip, select }) }.
-- Tier Sets (TierPage.lua) paints its sheet with it too.
local function paint(b, d, width, h)
  local look = d.look
  b:SetSize(width, h)
  box(b, look[1], (d.sel and SEL) or d.edge or look[2])
  local isz = h - 10
  b.iconBox:SetSize(isz, isz); b.iconBox:ClearAllPoints(); b.iconBox:SetPoint("LEFT", b, "LEFT", 5, 0)
  local qc = d.id and qColor(select(3, RG.ItemInfo(d.id)))
  box(b.iconBox, { 0.05, 0.04, 0.03 }, qc or { 0.227, 0.165, 0.086 })
  b.icon:SetTexture(d.id and (RG.ItemIcon and RG.ItemIcon(d.id)) or emptyIcon(d.inv))
  if d.id then b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) else b.icon:SetTexCoord(0, 1, 0, 1) end
  b.icon:SetDesaturated(not (d.id and d.owned))
  b.icon:SetAlpha(d.id and 1 or 0.55)
  b.tick:SetShown(d.tick and true or false)
  local tx = 5 + isz + 8
  RG.UIFontLabel(b.slot, sz(10)); RG.UIFont(b.tag, sz(9)); RG.UIFont(b.chip, sz(10)); RG.UIFontSemi(b.name, sz(11.5))
  local sc = d.slotC or look[3]
  b.slot:SetWidth(0)   -- (as wide as its words, to measure them; cut to the card's room below)
  b.slot:SetText((d.slot or ""):upper()); b.slot:SetTextColor(sc[1], sc[2], sc[3], 1)
  b.slot:ClearAllPoints(); b.slot:SetPoint("TOPLEFT", b, "TOPLEFT", tx, -5)
  local tc = d.tagC or TEAL_TEXT
  b.tag:SetText(d.tag or ""); b.tag:SetTextColor(tc[1], tc[2], tc[3], 1)
  b.tag:ClearAllPoints(); b.tag:SetPoint("LEFT", b.slot, "RIGHT", 6, 0)
  local cc = d.chipC or look[3]
  b.chip:SetText(d.chip or (d.id and look[4]) or ""); b.chip:SetTextColor(cc[1], cc[2], cc[3], 1)
  b.chip:ClearAllPoints(); b.chip:SetPoint("TOPRIGHT", b, "TOPRIGHT", -7, -5)
  -- (a narrow card: the tag wins over the word at the right, which the edge and the tick say too; narrower still, the
  -- slot's name and edge say it alone)
  local room = width - tx - 7
  local slotW, tagW = b.slot:GetStringWidth() or 0, (d.tag and d.tag ~= "") and ((b.tag:GetStringWidth() or 0) + 6) or 0
  if slotW + tagW + 10 + (b.chip:GetStringWidth() or 0) > room then b.chip:SetText("") end
  if slotW + tagW > room then b.tag:SetText("") end
  -- (and a card too narrow for the slot's own name cuts it short: it never runs out of the card, the user's
  -- screenshot of 2026-12-04, "SHOULDER" and "MAIN HAND" over the next card)
  if slotW > room then b.slot:SetWidth(max(4, room)) end
  local nc = d.nameC or { 0.949, 0.918, 0.847 }
  b.name:SetText(d.name or ""); b.name:SetTextColor(nc[1], nc[2], nc[3], 1)
  b.name:ClearAllPoints(); b.name:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", tx, 6); b.name:SetWidth(max(4, width - tx - 8))
  b.info, b.line = d.info, nil
end
local function fillCard(b, w, inv, info, width, h, sel)
  local t = slotOf(w, inv, info)
  local mine = t.mine and w == "pre"
  local look, name, nameC
  if t.id then
    local nm, _, q = itemTexts(t.id, t.g)
    name = nm
    nameC = qColor(q) or { 0.949, 0.918, 0.847 }
    look = LOOK[t.have or "todo"] or LOOK.todo
  else
    if t.why == "twohand" then look, name = LOOK.none, "Not used: the two-hander takes both hands"
    elseif t.why == "open" then look, name = LOOK.open, "Choose an off hand"
    elseif t.why == "empty" then look, name = LOOK.empty, "Nothing picked: left alone"
    else look, name = LOOK.empty, "Nothing for this slot" end
    nameC = look[3]
  end
  local slot = slotName(inv, t.id)
  paint(b, { inv = inv, id = t.id, slot = slot, name = name, nameC = nameC, look = look, edge = mine and TEAL or nil, owned = t.have ~= nil,
    tick = t.have == "worn", tag = mine and "YOUR PICK" or nil, slotC = mine and TEAL_TEXT or nil, sel = sel,
    info = { inv = inv, id = t.id, g = t.g, mine = mine, slot = slot, name = name } }, width, h)
end
BP.card, BP.paint, BP.box, BP.LOOK, BP.qColor, BP.itemTexts, BP.emptyIcon = card, paint, box, LOOK, qColor, itemTexts, emptyIcon
-- How a character sheet W wide is laid out (Best in Slot, What I Wear and Tier Sets share it). Wide enough: the game's
-- three columns, the slots at the left and the right of a middle midMin wide at least (share of W when that is more).
-- A window too small for that (its cards would be too narrow for a slot's name, let alone a piece's: the user's
-- screenshot of 2026-12-04) puts the middle on top, across the page, and the slots under it in two columns, the
-- weapons two to a row.
--   { narrow, colW (a slot card), rightX (the right column), midX, midW, per (weapons to a row), weapW (a weapon's card) }
function BP.sheetLayout(W, midMin, share, gap)
  local midW = max(midMin, floor(W * share))
  local colW = floor((W - midW - 2 * gap) / 2)
  if colW >= sz(125) then
    return { colW = colW, rightX = colW + gap + midW + gap, midX = colW + gap, midW = midW, per = 3, weapW = floor((W - 2 * gap) / 3) }
  end
  colW = floor((W - gap) / 2)
  return { narrow = true, colW = colW, rightX = colW + gap, midX = 0, midW = W, per = 2, weapW = colW }
end
-- the middle of the sheet: how far along the set is. across: on top of a narrow sheet, the number at the left and the
-- bar and the counts beside it. Returns its height.
local function middle(c, x, width, height, info, w, across)
  local m = c.mid
  if not m then
    m = CreateFrame("Frame", nil, c)
    m.big = m:CreateFontString(nil, "OVERLAY"); m.big:SetJustifyH("CENTER")
    m.of = m:CreateFontString(nil, "OVERLAY"); m.of:SetJustifyH("CENTER")
    m.barBg = m:CreateTexture(nil, "BACKGROUND"); m.barBg:SetColorTexture(0.165, 0.114, 0.063, 1)
    m.barW = m:CreateTexture(nil, "ARTWORK"); m.barW:SetColorTexture(0.49, 0.788, 0.541, 1)
    m.barB = m:CreateTexture(nil, "ARTWORK"); m.barB:SetColorTexture(0.878, 0.659, 0.306, 1)
    m.lines = {}
    for i = 1, 4 do m.lines[i] = m:CreateFontString(nil, "OVERLAY"); m.lines[i]:SetJustifyH("LEFT") end
    c.mid = m
  end
  local worn, bags, picks = info.worn, 0, 0
  for _, t in pairs(info.targets) do
    if t.have == "bags" or t.have == "bank" then bags = bags + 1 end
    if t.mine and w == "pre" then picks = picks + 1 end
  end
  local total = info.total
  m:ClearAllPoints(); m:SetPoint("TOPLEFT", c, "TOPLEFT", x, 0)
  RG.UIFontHead(m.big, sz(30)); RG.UIFont(m.of, sz(11))
  m.big:SetText(tostring(worn + bags)); m.big:SetTextColor(0.949, 0.918, 0.847, 1)
  m.of:SetText("of " .. total .. (w == "pre" and " slots" or " in the set")); m.of:SetTextColor(0.604, 0.541, 0.416, 1)
  m.big:ClearAllPoints(); m.of:ClearAllPoints(); m.barBg:ClearAllPoints()
  local bw
  if across then
    local lw = max(floor(width * 0.36), math.ceil(m.of:GetStringWidth() or 0) + 12)
    m.big:SetPoint("TOP", m, "TOPLEFT", lw / 2, -2)
    bw = width - lw - 12
    m.barBg:SetPoint("TOPLEFT", m, "TOPLEFT", lw + 8, -12)
  else
    m.big:SetPoint("TOP", m, "TOP", 0, -max(10, floor(height * 0.16)))
    bw = width - 20
    m.barBg:SetPoint("TOP", m.of, "BOTTOM", 0, -10)
  end
  m.of:SetPoint("TOP", m.big, "BOTTOM", 0, -2)
  m.barBg:SetSize(bw, 5)
  local fw = total > 0 and floor(bw * worn / total) or 0
  local fb = total > 0 and floor(bw * bags / total) or 0
  m.barW:ClearAllPoints(); m.barW:SetPoint("TOPLEFT", m.barBg, "TOPLEFT", 0, 0); m.barW:SetSize(max(1, fw), 5); m.barW:SetShown(fw > 0)
  m.barB:ClearAllPoints(); m.barB:SetPoint("TOPLEFT", m.barBg, "TOPLEFT", fw, 0); m.barB:SetSize(max(1, fb), 5); m.barB:SetShown(fb > 0)
  local rows = {
    { "Equipped  " .. worn, { 0.49, 0.788, 0.541 } },
    { "In your bags  " .. bags, { 0.878, 0.659, 0.306 } },
    w == "pre" and { "Your picks  " .. picks, TEAL_TEXT } or false,
    { "To get  " .. max(0, total - worn - bags), { 0.69, 0.62, 0.48 } },
  }
  local y, shown = 14, 0
  for i, fs in ipairs(m.lines) do
    local e = rows[i]
    if e then
      RG.UIFont(fs, sz(11)); fs:SetText(e[1]); fs:SetTextColor(e[2][1], e[2][2], e[2][3], 1)
      fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", m.barBg, "BOTTOMLEFT", 0, -(y + shown * sz(17))); fs:Show()
      shown = shown + 1
    else fs:Hide() end
  end
  if across then height = max(2 + sz(30) + 2 + sz(11), 12 + 5 + y + shown * sz(17)) + 6 end
  m:SetSize(width, height)
  m:Show()
  return height
end
local function sheet(n, w, info)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "bissheet", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local gap, vgap = 8, max(5, sz(5))
  local lay = BP.sheetLayout(W, sz(118), 0.22, gap)
  local cardH = max(42, sz(40))
  local sel = selected(w, info)
  local i = 0
  local function place(inv, x, y, width)
    i = i + 1
    local b = card(c, i)
    fillCard(b, w, inv, info, width, cardH, inv == sel)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", x, -y); b:Show()
  end
  -- (a narrow sheet: the middle first, across the page, the slots under it)
  local y0 = lay.narrow and (middle(c, 0, W, nil, info, w, true) + gap) or 0
  for j, inv in ipairs(LEFT) do place(inv, 0, y0 + (j - 1) * (cardH + vgap), lay.colW) end
  for j, inv in ipairs(RIGHT) do place(inv, lay.rightX, y0 + (j - 1) * (cardH + vgap), lay.colW) end
  local wy = y0 + #LEFT * (cardH + vgap) + sz(8)
  for j, inv in ipairs(WEAPONS) do
    place(inv, ((j - 1) % lay.per) * (lay.weapW + gap), wy + floor((j - 1) / lay.per) * (cardH + vgap), lay.weapW)
  end
  if not lay.narrow then middle(c, lay.midX, lay.midW, #LEFT * (cardH + vgap) - vgap, info, w) end
  r.h = wy + math.ceil(#WEAPONS / lay.per) * (cardH + vgap) - vgap + 8
  r:Show()
  return n
end

-- ---------------------------------------------------------------------------
-- A text box in a row of its own (a set's name; the picker's search)
-- ---------------------------------------------------------------------------
-- (note: the words beside the box; in a list too narrow for them there, under it, across the page: beside a 240-wide
-- box in the smallest window they had 30 to themselves and ran down over the sheet, a word a line)
local function editRow(n, key, label, width, note)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, key, "custom")
  if not c.box then
    c.label = c:CreateFontString(nil, "OVERLAY"); c.label:SetJustifyH("LEFT")
    local e = CreateFrame("EditBox", nil, c, "BackdropTemplate")
    box(e, { 0.043, 0.031, 0.02 }, { 0.42, 0.32, 0.15 })
    e:SetAutoFocus(false); e:SetMaxLetters(60); e:SetTextInsets(8, 8, 0, 0)
    e:SetTextColor(0.949, 0.918, 0.847, 1)
    e.hint = e:CreateFontString(nil, "OVERLAY"); e.hint:SetPoint("LEFT", 9, 0); e.hint:SetJustifyH("LEFT")
    c.note = c:CreateFontString(nil, "OVERLAY"); c.note:SetJustifyH("LEFT"); c.note:SetWordWrap(true)
    c.box = e
  end
  RG.UIFontLabel(c.label, sz(10.5)); c.label:SetText((label or ""):upper()); c.label:SetTextColor(0.847, 0.71, 0.416, 1)
  c.label:ClearAllPoints(); c.label:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -8)
  local e = c.box
  RG.UIFont(e, sz(12.5)); RG.UIFont(e.hint, sz(12)); e.hint:SetTextColor(0.604, 0.541, 0.416, 1)
  local W = k.width() - 2 * (k.padx or 0)
  local bw, bh = min(width, W), max(24, sz(26))
  e:SetSize(bw, bh); e:ClearAllPoints(); e:SetPoint("TOPLEFT", c.label, "BOTTOMLEFT", 0, -5)
  RG.UIFont(c.note, sz(11)); c.note:SetTextColor(0.604, 0.541, 0.416, 1)
  c.note:ClearAllPoints()
  local side, under = W - bw - 12, 0
  if side >= sz(150) then
    c.note:SetPoint("LEFT", e, "RIGHT", 12, 0); c.note:SetWidth(side)
    c.note:SetText(""); c.note:SetText(note or "")
  else
    c.note:SetPoint("TOPLEFT", e, "BOTTOMLEFT", 0, -6); c.note:SetWidth(W)
    c.note:SetText(""); c.note:SetText(note or "")
    if (note or "") ~= "" then under = math.ceil(c.note:GetStringHeight() or sz(11)) + 6 end
  end
  e:Show(); c.label:Show(); c.note:Show()
  r.h = bh + 8 + sz(14) + 12 + under
  r:Show()
  return n, c
end

-- a set of yours: its name (Enter keeps a new one)
local function nameRow(n, set)
  local s = S()
  local c
  n, c = editRow(n, "bisname", "Set name", 240, "Click a slot, then Change item. A slot you leave empty stays empty: the Gear Guide suggests nothing there.")
  local e = c.box
  e.hint:SetText("")
  e.setId = set.id
  if not e:HasFocus() then e:SetText(set.name) end
  local function keep(self)
    local t = self:GetText() or ""
    local cur = RG.GoalSet(self.setId)
    if cur and t ~= cur.name then
      local ok, why = RG.RenameGoalSet(self.setId, t)
      if not ok then self:SetText(cur.name); if why and RG.Print then RG.Print(why) end end
    end
  end
  e:SetScript("OnEnterPressed", function(self) keep(self); self:ClearFocus() end)
  e:SetScript("OnEscapePressed", function(self) local cur = RG.GoalSet(self.setId); if cur then self:SetText(cur.name) end; self:ClearFocus() end)
  e:SetScript("OnEditFocusLost", function(self) keep(self) end)
  e:SetScript("OnTextChanged", nil)
  if s.bisRename then
    s.bisRename = nil
    e:SetFocus(); e:HighlightText()
  end
  return n
end

-- ---------------------------------------------------------------------------
-- Change item: what can go in the slot
-- ---------------------------------------------------------------------------
local function wornId(inv)
  local l = GetInventoryItemLink and GetInventoryItemLink("player", inv)
  return l and tonumber(l:match("item:(%d+)")) or nil
end
local function bagIds()
  local out = {}
  local C = C_Container
  local slots = (C and C.GetContainerNumSlots) or GetContainerNumSlots
  local link = (C and C.GetContainerItemLink) or GetContainerItemLink
  if not (slots and link) then return out end
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    local ok, num = pcall(slots, bag)
    for slot = 1, (ok and num or 0) do
      local okL, l = pcall(link, bag, slot)
      local id = okL and l and tonumber(l:match("item:(%d+)"))
      if id then out[#out + 1] = id end
    end
  end
  return out
end
-- the gear lists' slot words an item for this slot can have
local function listWords(inv)
  if inv == 16 then return { ["2H"] = true, ["Main Hand"] = true } end
  if inv == 17 then return { ["Off Hand"] = true, ["Main Hand"] = true } end
  if inv == 18 then return { Ranged = true, Relic = true } end
  return { [RG.GoalListSlot(inv) or ""] = true }
end
local function fitsSlot(id, inv)
  for _, s in ipairs(RG.GoalSlotsFor(id)) do if s == inv then return true end end
  return false
end
--- { { id, g, tag, tagColor } }: what can go in a slot, the ones that matter first, then the gear lists (level 50 and up,
--- raid pieces too) best-scored first; find: a part of a name, or an item ID
function BP.candidates(w, inv, find)
  local out, seen = {}, {}
  local function add(id, g, tag, tagColor)
    if not id or seen[id] or not fitsSlot(id, inv) then return end
    seen[id] = true
    out[#out + 1] = { id = id, g = g, tag = tag, tagColor = tagColor }
  end
  find = (find or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local num = tonumber(find:match("^(%d+)$") or "")
  if num then add(num, RG.ItemSourceEntry and RG.ItemSourceEntry(num), "Item " .. num, GOLD) end
  local cur = RG.GoalSetItem and RG.GoalSetItem(w, inv)
  if w == "pre" then
    local own, spare = RG.WaypathBis()
    local g = own[inv] or (inv == 17 and spare) or nil
    if g then add(g.id, g, "Waypath+ pick", GOLD) end
    local p = RG.BisPick(inv)
    if p then add(p, RG.ItemSourceEntry(p), "Your pick", TEAL_T) end
  elseif cur then add(cur, RG.ItemSourceEntry(cur), "In the set", TEAL_T) end
  local wid = wornId(inv)
  if wid then add(wid, RG.ItemSourceEntry(wid), "You wear it", GREEN) end
  for _, id in ipairs(bagIds()) do add(id, RG.ItemSourceEntry(id), "In your bags", AMBER_T) end
  local fixed = #out
  local words = listWords(inv)
  local pool = {}
  local lists = { RG.GUIDE or {}, RG.GUIDE_ALT or {}, RG.RaidList and RG.RaidList() or {} }
  for _, l in ipairs(lists) do
    for _, g in ipairs(l) do
      if g.id and not g.tip and words[g.slot or ""] and (g.lvl or 0) >= 50 and not seen[g.id] then
        seen[g.id] = true
        pool[#pool + 1] = g
      end
    end
  end
  table.sort(pool, function(a, b) if (a.score or 0) ~= (b.score or 0) then return (a.score or 0) > (b.score or 0) end return a.id < b.id end)
  for _, g in ipairs(pool) do
    if fitsSlot(g.id, inv) then out[#out + 1] = { id = g.id, g = g } end
  end
  -- a name: only the ones that have it (the typed ID stays), then every other piece in the game that has it, from the
  -- item index (the highest item level first)
  local more = 0
  if find ~= "" and not num then
    local low, keep = find:lower(), {}
    for _, e in ipairs(out) do
      local nm = RG.ItemName(e.id) or (e.g and e.g.name) or ""
      if nm:lower():find(low, 1, true) then keep[#keep + 1] = e end
    end
    out = keep
    for _, e in ipairs(RG.IndexFind and RG.IndexFind(find, inv) or {}) do
      if not seen[e.id] then
        seen[e.id] = true
        local g = RG.ItemSourceEntry and RG.ItemSourceEntry(e.id) or nil
        out[#out + 1] = { id = e.id, g = g, ix = true }
        more = more + 1
      end
    end
  end
  return out, fixed, more
end

local findBox
local function picker(n, w, inv)
  local k, s = K(), S()
  local slot = slotName(inv)
  n = n + 1; k.setHeader(k.getRow(n), "Pick your " .. slot:lower())
  local c
  n, c = editRow(n, "bisfind", "Search", 260, "Or Shift-click an item in your bags.")
  local e = c.box
  findBox = e
  e.hint:SetText("A name, or an item ID")
  if (e:GetText() or "") ~= (s.bisFind or "") then e:SetText(s.bisFind or "") end
  e.hint:SetShown((s.bisFind or "") == "")
  e:SetScript("OnTextChanged", function(self)
    local t = self:GetText() or ""
    self.hint:SetShown(t == "")
    if S().bisFind ~= t then S().bisFind = t; S().bisTyping = true; if RG.RefreshUI then RG.RefreshUI() end end
  end)
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus(); S().bisTyping = nil end)
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus(); S().bisTyping = nil end)
  e:SetScript("OnEditFocusLost", nil)
  -- (the page redraws as you type: the box keeps its place and the keys)
  if s.bisTyping and not e:HasFocus() then e:SetFocus(); if e.SetCursorPosition then e:SetCursorPosition(#(e:GetText() or "")) end end
  local list, fixed, more = BP.candidates(w, inv, s.bisFind)
  if #list == 0 then
    n = n + 1
    local r = k.getRow(n)
    k.setStep(r, "", GREY .. "Nothing for your " .. slot:lower() .. " matches that. An item ID finds any item.|r", false, nil)
    r.iconBorder:Hide(); r.icon:Hide(); r.tip = nil
  end
  local shown = 0
  for idx, cand in ipairs(list) do
    if shown >= 40 then break end
    shown = shown + 1
    if idx == fixed + 1 and fixed > 0 and #list - more > fixed then n = n + 1; k.setHeader(k.getRow(n), "From the gear lists, best first") end
    if idx == #list - more + 1 and more > 0 then n = n + 1; k.setHeader(k.getRow(n), "Every other piece with that name") end
    n = n + 1
    local r = k.getRow(n)
    local name, link, q = itemTexts(cand.id, cand.g)
    local d = cand.g and RG.GuideDelta and select(2, pcall(RG.GuideDelta, cand.g, (inv >= 11 and inv <= 14) and inv or nil))
    local gain = (type(d) == "number" and d > 0.5) and (GREEN .. string.format("+%.0f", d) .. "|r") or ""
    local sub = (cand.g or cand.ix or not (cand.tag == "In your bags" or cand.tag == "You wear it")) and sourceText(cand.id, cand.g) or ""
    k.setItem(r, cand.id, link, name, sub, gain, cand.tag and (cand.tagColor .. cand.tag .. "|r") or "", nil, q)
    local id = cand.id
    r.onClick = function() put(w, inv, id) end
    r.tip = GOLD .. "Click:|r put it in your " .. slot:lower()
  end
  if #list > shown then
    n = n + 1
    local r = k.getRow(n)
    k.setStep(r, "", GREY .. "+" .. (#list - shown) .. " more: type part of a name to find one.|r", false, nil)
    r.iconBorder:Hide(); r.icon:Hide(); r.tip = nil
  end
  return n
end

-- Shift-click an item in your bags while picking: it goes in the slot
local function onInsert(link)
  if RG.CardsOnly and RG.CardsOnly() then return end
  local s = S()
  if not (s and s.bisPick and s.tab == "bis" and findBox and findBox:IsVisible()) then return end
  if ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() then return end
  local id = RG.GoalItemId and RG.GoalItemId(link)
  if id then put(where(), s.bisPick, id) end
end
if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", onInsert)
elseif ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", onInsert) end

-- ---------------------------------------------------------------------------
-- The page
-- ---------------------------------------------------------------------------
function BP.render()
  local k, s = K(), S()
  local n = 0
  local w = where()
  -- the sets: Pre-raid, yours, and a new one
  local chips = { { "Pre-raid", on = w == "pre", fn = function() RG.ShowBestInSlot("pre") end, tip = "Waypath+'s pick for every slot, with yours on top." } }
  for _, set in ipairs(RG.GoalSets()) do
    local id = set.id
    chips[#chips + 1] = { set.name, on = w == id, fn = function() RG.ShowBestInSlot(id) end, tip = "Your own set: " .. set.name .. "." }
  end
  chips[#chips + 1] = { "+ New goal set", fn = function() RG.ShowBestInSlot("new") end,
    tip = "A set of your own, for when the raids open: name it, then pick a piece for each slot you want." }
  n = n + 1; RG.UIChips(k.getRow(n), chips)
  if s.bisPick then return picker(n, w, s.bisPick) end
  local info = infoOf(w)
  local goalOn = RG.GearGoalKey and RG.GearGoalKey() == keyOf(w)
  if w == "pre" then
    -- what Waypath+'s picks are, and the specs it has a set for
    local _, _, source = RG.WaypathBis()
    local key = RG.BisSpecKey and RG.BisSpecKey()
    local specName
    for _, sp in ipairs(RG.SpecList and RG.SpecList() or {}) do if sp.key == key then specName = sp.name end end
    local picks = RG.BisPickCount()
    n = n + 1
    local r = k.getRow(n)
    k.setItem(r, nil, nil, "Pre-raid best in slot",
      (source == "wowsims" and ("Waypath+'s picks: wowsims/forever's " .. tostring(specName or "") .. " set") or "Waypath+'s picks: the best your class's gear lists have from level 50 to 60, outside raids") ..
        (picks > 0 and (GREY .. "  ·  |r" .. TEAL_T .. picks .. " of yours|r") or ""),
      goalOn and (GREEN .. "The tracker goes for it|r") or "", GREY .. info.worn .. " of " .. info.total .. " worn|r", nil, nil, true)
    r.icon:SetTexture("Interface\\Icons\\INV_Chest_Cloth_17")
    r.tip = nil
    local specs = RG.BisSpecs and RG.BisSpecs() or {}
    if #specs > 1 then
      local list = {}
      for _, sp in ipairs(specs) do
        local sk = sp.key
        list[#list + 1] = { sp.name, on = sk == key, fn = function() RG.SetBisSpec(sk) end, tip = "Waypath+'s picks from wowsims/forever's " .. sp.name .. " set." }
      end
      n = n + 1; RG.UIChips(k.getRow(n), list)
    end
  else
    n = nameRow(n, RG.GoalSet(w))
  end
  n = sheet(n, w, info)
  n = n + 1
  local r = k.getRow(n)
  k.setStep(r, "", GREY .. (w == "pre"
    and "Your pick is that slot's best in slot everywhere: the Gear Guide works toward it, and once you wear it, suggests nothing more for that slot. Reset puts Waypath+'s pick back."
    or "The tracker goes for this set when you pick it under Going for (or Go for it, at the right). A slot you leave empty stays empty.") .. "|r", false, nil)
  r.iconBorder:Hide(); r.icon:Hide(); r.tip = nil
  return n
end

--- the panel's lines for every way to get an item (GearSources.lua's RG.ItemWays): a line each, its kind and place
--- first ("Dungeon: Upper Blackrock Spire"), then what it takes (the boss, the drop rate, the price)
function BP.waysLines(id, g)
  local out = {}
  for _, w in ipairs(RG.ItemWays and RG.ItemWays(id, g) or {}) do
    local e = w.g or g or id
    out[#out + 1] = { text = w.head .. (#w.lines > 0 and ("\n" .. GREY .. table.concat(w.lines, "\n") .. "|r") or ""),
      fn = function() if RG.ShowItemSource then RG.ShowItemSource(e) end end, tip = "Click: where it is, with the arrow.", gap = 8 }
  end
  if #out == 0 then out[1] = { text = sourceText(id, g), fn = function() if RG.ShowItemSource then RG.ShowItemSource(g or id) end end } end
  return out
end

function BP.panel()
  local s = S()
  local w = where()
  local info = infoOf(w)
  local inv = s.bisPick or selected(w, info)
  local t = slotOf(w, inv, info)
  local slot = slotName(inv, t.id)
  if s.bisPick then
    return { icon = emptyIcon(inv), flat = true, title = "Pick your " .. slot:lower(), sub = "Click one on the left, search by name or item ID, or Shift-click an item in your bags.",
      label = "In it now", lines = { { text = t.id and (itemTexts(t.id, t.g)) or "Nothing yet" } } }
  end
  local spec
  if t.id then
    local name, _, q = itemTexts(t.id, t.g)
    local minLevel = select(5, RG.ItemInfo(t.id))
    local kind = kindOf(t.id)
    local have = (t.have == "worn" and { "Equipped", { 0.49, 0.788, 0.541 } }) or ((t.have == "bags" or t.have == "bank") and { t.have == "bags" and "In bags" or "In bank", { 0.878, 0.659, 0.306 } })
      or { "To get", { 0.69, 0.62, 0.48 } }
    spec = { icon = RG.ItemIcon and RG.ItemIcon(t.id) or 134400, itemID = t.id, quality = q, title = name, titleColor = qColor(q),
      sub = slot .. (kind and ("  ·  " .. kind) or ""),
      badge = (w == "pre") and (t.mine and { text = "Your pick", color = TEAL_TEXT } or { text = "Waypath+ pick" }) or { text = "In " .. tostring(info.name) },
      stats = { { "Slot", slot }, { "Level", tostring(minLevel or "?") }, { "You", have[1], have[2] } },
      bis = RG.BisEntry and RG.BisEntry(t.id) ~= nil, tier = RG.TierOfItem and RG.TierOfItem(t.id) or nil,
      label = "Where it comes from",
      lines = BP.waysLines(t.id, t.g),
      fn = function() if RG.ShowItemSource then RG.ShowItemSource(t.g or t.id) end end }
    -- (your pick: Waypath+'s own, beside it)
    if w == "pre" and t.mine then
      local own, spare = RG.WaypathBis()
      local g = own[inv] or (inv == 17 and spare) or nil
      if g then
        local on = itemTexts(g.id, g)
        spec.label2, spec.count2 = "Waypath+'s pick", ""
        spec.lines2 = { { text = on .. "\n" .. GREY .. sourceText(g.id, g) .. "|r", fn = function() if RG.ShowItemSource then RG.ShowItemSource(g) end end, tip = "Reset (below) puts it back." } }
      end
    end
  else
    local why = (t.why == "twohand" and "Your main hand is a two-hander, so nothing goes here.")
      or (t.why == "open" and "Your main hand is a one-hander: pick an off hand to go with it.")
      or (t.why == "empty" and "Nothing picked: the Gear Guide leaves this slot alone. Change item puts a piece here.")
      or "Waypath+ has nothing for this slot: Change item puts a piece here."
    spec = { icon = emptyIcon(inv), flat = true, title = slot, sub = why }
  end
  return spec
end

function BP.actions()
  local s = S()
  local w = where()
  if s.bisPick then
    return { { "Done", function() s.bisPick, s.bisFind, s.bisTyping = nil, nil, nil; refresh() end, "Back to the sheet, leaving the slot as it is." } }
  end
  local info = infoOf(w)
  local inv = selected(w, info)
  local t = slotOf(w, inv, info)
  local slot = slotName(inv, t.id)
  local list = {}
  list[#list + 1] = { "Change item", function() s.bisPick, s.bisFind, s.bisTyping = inv, nil, true; if K().scrollTop then K().scrollTop() end; refresh() end,
    "Put any item in your " .. slot:lower() .. ".", off = t.why == "twohand" }
  if w == "pre" then
    list[#list + 1] = { "Reset", function() RG.GoalClear("pre", inv) end, "Put Waypath+'s pick back in your " .. slot:lower() .. ".", off = not t.mine }
  else
    list[#list + 1] = { "Clear", function() RG.GoalClear(w, inv) end, "Leave your " .. slot:lower() .. " out of the set: nothing is suggested for it.", off = not t.id }
  end
  local goalOn = RG.GearGoalKey and RG.GearGoalKey() == keyOf(w)
  list[#list + 1] = { goalOn and "Going for it" or "Go for it", function()
    RG.SetGearGoal(keyOf(w))
    if RG.SetTrackerView then RG.SetTrackerView("gear") end
  end, "The tracker's Gear Guide works toward this set, slot by slot.", off = goalOn }
  if w == "pre" then
    list[#list + 1] = { "Reset all", function() RG.GoalClearAll("pre") end, "Put Waypath+'s pick back in every slot.", off = RG.BisPickCount() == 0 }
  else
    list[#list + 1] = { "Rename", function() s.bisRename = true; refresh() end, "Give the set another name." }
    local sure = s.bisDel == w
    list[#list + 1] = { sure and "Delete: sure?" or "Delete set", function()
      if s.bisDel == w then RG.DeleteGoalSet(w); s.bisDel, s.bisWhere, s.bisSel = nil, "pre", nil else s.bisDel = w end
      refresh()
    end, sure and "Click again to delete it." or "Delete this set (asks once more)." }
  end
  return list
end
