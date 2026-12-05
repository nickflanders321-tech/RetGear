-- Waypath+ Gear > Gear Sets (it was Best in Slot until the user's review of 2026-12-05: "Best in Slot probably needs to
-- be renamed to Gear Sets ... needs a design overhaul like we did with Tier Sets"). Its sets as chips along the top:
-- Pre-raid BiS (Waypath+'s pick for every slot, with yours on top), your own gear sets, and + New gear set. A set is
-- drawn as Tier Sets draws one: its title (a small label, its name, a dot a slot and how many you have, a rule), then a
-- tile a slot in the character sheet's order, five to a row where they fit (head to chest, wrists to feet, rings and
-- trinkets, weapons), each saying where its piece comes from. (Until then it was the character sheet with how far
-- along you are in a column between its two sides: "it looks bad, especially the center between the two columns".)
-- Click a slot and the panel on the right shows its piece and where it comes from (on Pre-raid BiS, Waypath+'s own pick
-- beside yours); Change item lists what can go there (search by name or item ID, or Shift-click an item in your bags);
-- Reset puts Waypath+'s pick back. The data is GearGoals.lua's, the tiles RaidUI.lua's. UI.lua's RENDER.bis,
-- SHOWCASE.bis and ACTIONS.bis call these.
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
  -- (a name being typed for a set is kept when you go on to another set)
  if s.bisNaming and BP.endNaming then BP.endNaming(true) end
  s.bisNaming, s.bisNameText, s.bisNameFresh = nil, nil, nil
  if w == "new" then
    local set = RG.NewGoalSet and RG.NewGoalSet()
    w = set and set.id or "pre"
    -- (its name in a box to type over)
    if set then s.bisNaming, s.bisNameFresh = set.id, true end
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
BP.card, BP.paint, BP.box, BP.LOOK, BP.qColor, BP.itemTexts, BP.emptyIcon = card, paint, box, LOOK, qColor, itemTexts, emptyIcon

-- ---------------------------------------------------------------------------
-- The title over a page's tiles, as Tier Sets has it: a small label, the name, a dot a slot and a count at the right, a
-- rule under them. (Gear Sets and Current Gear, WearPage.lua, both stand on it: what the column between the sheet's
-- two sides said is here, in one line.)
--   t = { key, label, extra (blue-green words after the label: how many picks are yours), side (words at the right of
--         the label's line: your hit), sideColor, name, pips = { 1 | 2 | 3, ... } (green, amber, a ring: a dot a slot),
--         count, countColor, line (what the checks find it as) }
-- ---------------------------------------------------------------------------
local TITLE, INK, DIMC, MUTE = { 0.96, 0.82, 0.45 }, { 0.949, 0.918, 0.847 }, { 0.69, 0.62, 0.48 }, { 0.604, 0.541, 0.416 }
local GREENC, AMBERC = { 0.49, 0.788, 0.541 }, { 0.878, 0.659, 0.306 }
local RULE, RING_C = { 0.42, 0.34, 0.19 }, { 0.29, 0.22, 0.11 }
local MEDIA = "Interface\\AddOns\\Waypath\\Media\\"
local PIP_COLOR = { GREENC, AMBERC, RING_C }
BP.C = { title = TITLE, ink = INK, dim = DIMC, mute = MUTE, green = GREENC, amber = AMBERC, ring = RING_C, teal = TEAL, tealText = TEAL_TEXT }
local function fs(c, key)
  local f = c[key]
  if not f then f = c:CreateFontString(nil, "OVERLAY"); f:SetJustifyH("LEFT"); c[key] = f end
  f:Show()
  return f
end
function BP.titleRow(n, t)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, t.key or "geartitle", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  c.pips = c.pips or {}
  local y = sz(4)
  -- the label's line: the label, the words after it, and at the right the page's other number
  local side = fs(c, "side")
  RG.UIFont(side, sz(11)); side:SetWordWrap(false); side:SetJustifyH("RIGHT"); side:SetWidth(0)
  side:SetText(t.side or "")
  local sc = t.sideColor or DIMC
  side:SetTextColor(sc[1], sc[2], sc[3], 1)
  local sideW = (t.side and t.side ~= "") and (math.ceil(side:GetStringWidth() or 0) + sz(14)) or 0
  local label = fs(c, "label")
  RG.UIFontLabel(label, sz(10.5)); label:SetWordWrap(false); label:SetWidth(0)
  label:SetTextColor(TITLE[1], TITLE[2], TITLE[3], 1); label:SetText((t.label or ""):upper())
  local labelW = math.ceil(label:GetStringWidth() or 0)
  -- (a label too long for its line is cut short; the words at the right give way first in a narrow window)
  if labelW + sideW > W then sideW = 0 end
  if labelW > W - sideW then labelW = max(20, W - sideW); label:SetWidth(labelW) end
  label:ClearAllPoints(); label:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -y)
  side:ClearAllPoints(); side:SetPoint("TOPRIGHT", c, "TOPRIGHT", 0, -(y - 1))
  side:SetShown(sideW > 0)
  local extra = fs(c, "extra")
  RG.UIFontLabel(extra, sz(10.5)); extra:SetWordWrap(false); extra:SetWidth(0)
  extra:SetTextColor(TEAL_TEXT[1], TEAL_TEXT[2], TEAL_TEXT[3], 1); extra:SetText((t.extra or ""):upper())
  extra:ClearAllPoints(); extra:SetPoint("TOPLEFT", c, "TOPLEFT", labelW + sz(10), -y)
  extra:SetShown((t.extra or "") ~= "" and labelW + sz(10) + math.ceil(extra:GetStringWidth() or 0) + sideW <= W)
  y = y + max(10, math.ceil(label:GetStringHeight() or 10)) + sz(3)
  -- a dot a slot: worn or at its best first (green), then had (amber), then to get (a dim ring)
  local ranks = {}
  for rank = 1, 3 do for _, p in ipairs(t.pips or {}) do if p == rank then ranks[#ranks + 1] = rank end end end
  local ps, pg = max(9, sz(9)), max(5, sz(5))
  local dotsW = #ranks * ps + max(0, #ranks - 1) * pg
  local cnt = fs(c, "count")
  RG.UIFont(cnt, sz(11.5)); cnt:SetWordWrap(false)
  local cc = t.countColor or DIMC
  cnt:SetTextColor(cc[1], cc[2], cc[3], 1); cnt:SetText(t.count or "")
  local rightW = dotsW + (((t.count or "") ~= "") and ((dotsW > 0 and sz(10) or 0) + math.ceil(cnt:GetStringWidth() or 30)) or 0)
  -- the name, with the dots and the count at the right of its line when there's room, else under it
  local name = fs(c, "name")
  RG.UIFontHead(name, sz(20)); name:SetTextColor(INK[1], INK[2], INK[3], 1)
  name:SetWordWrap(false); name:SetWidth(0)   -- (as wide as its words, to measure them)
  name:SetText(t.name or "")
  local beside = math.ceil(name:GetStringWidth() or 0) + sz(24) + rightW <= W
  local nameW = beside and (W - rightW - sz(24)) or W
  name:SetWordWrap(not beside); name:SetWidth(nameW)
  name:ClearAllPoints(); name:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -y)
  local wrapH = RG.TierPage and RG.TierPage.wrapHeight
  local nh = max(sz(18), math.ceil(wrapH and wrapH(name, nameW) or (name:GetStringHeight() or sz(20))))
  local dy, px   -- (the dots' middle, down c, and where they start)
  if beside then
    dy, px = y + floor(nh / 2), W - rightW
    y = y + nh
  else
    y = y + nh + sz(6)
    dy, px = y + floor(ps / 2), 0
    y = y + max(ps, math.ceil(cnt:GetStringHeight() or 12))
  end
  -- (dots that don't fit the page across, a set's 17 in the smallest window with big text: the count says it alone)
  local showDots = px + dotsW + rightW - dotsW <= W
  for i, rank in ipairs(ranks) do
    local pip = c.pips[i]
    if not pip then pip = c:CreateTexture(nil, "ARTWORK"); c.pips[i] = pip end
    local col = PIP_COLOR[rank] or RING_C
    pip:SetTexture(MEDIA .. (rank == 3 and "Ring" or "Disc")); pip:SetVertexColor(col[1], col[2], col[3], 1)
    pip:SetSize(ps, ps); pip:ClearAllPoints(); pip:SetPoint("LEFT", c, "TOPLEFT", px + (i - 1) * (ps + pg), -dy); pip:SetShown(showDots)
  end
  for i = #ranks + 1, #c.pips do c.pips[i]:Hide() end
  cnt:ClearAllPoints(); cnt:SetPoint("LEFT", c, "TOPLEFT", px + (showDots and (dotsW + (dotsW > 0 and sz(10) or 0)) or 0), -dy)
  -- the rule under it
  y = y + sz(9)
  local rule = c.rule
  if not rule then rule = c:CreateTexture(nil, "ARTWORK"); c.rule = rule end
  rule:SetColorTexture(RULE[1], RULE[2], RULE[3], 1)
  rule:ClearAllPoints(); rule:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -y); rule:SetSize(W, 1); rule:Show()
  y = y + 1
  c.line = t.line or { key = t.key or "geartitle", title = t.name, sub = t.label, right = t.count, side = t.side }
  r.h = y + sz(10)
  r:Show()
  return n
end

-- ---------------------------------------------------------------------------
-- The slots: a tile each (RaidUI.lua's RG.TierTileGrid, as Tier Sets), in the character sheet's order: its left side
-- top to bottom, then its right side, then the weapons. Five to a row where they fit, which makes a row of each part
-- (head, neck, shoulders, back, chest; wrists, hands, waist, legs, feet; rings and trinkets; weapons). A tile: the slot
-- and where you stand with its piece (Equipped, green; In your bags; Your pick, blue-green), its icon and name, and
-- under the rule where it comes from. A slot with no piece is the game's picture of the empty slot.
-- ---------------------------------------------------------------------------
BP.SHEET_ORDER = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
BP.TILE_OPTS = { maxCols = 5, minW = 118, icon = 36, rows = { 5, 5, 4, 3 } }
local WORN_BG, WORN_EDGE, WORN_HAIR, WORN_WHO = { 0.075, 0.125, 0.059 }, { 0.184, 0.42, 0.227 }, { 0.141, 0.251, 0.122 }, { 0.561, 0.722, 0.58 }
local EMPTY_BG = { 0.071, 0.051, 0.035 }
BP.WORN = { bg = WORN_BG, edge = WORN_EDGE, hair = WORN_HAIR, who = WORN_WHO, emptyBg = EMPTY_BG }
local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
--- Where a piece comes from, as a tile's lines (Tier Sets' way: the place on a line of its own, then who has it there
--- and how often; a Tier 0.5 piece its quest and that quest's number in the chain). Returns the lines, whether a drop
--- chance is Classic's, and whether the Auction House has it too (a BoE tag). worn: you wear it (its words in green).
function BP.whereSrcs(id, g, inv, worn)
  local whoC = worn and WORN_WHO or nil
  local dim = whoC or DIMC
  local srcs = {}
  local function two(head, words, right, full)
    if head and head ~= "" then srcs[#srcs + 1] = { who = head, whoColor = whoC, tight = true, noTip = true } end
    if words and words ~= "" then
      srcs[#srcs + 1] = { who = words, whoColor = dim, right = right, full = full or ((head and head ~= "") and (head .. ": " .. words) or words) }
    end
  end
  local hand = inv and RG.TierOfItem and RG.TierOfItem(id) == "Tier 0.5" and RG.T05HandIn and RG.T05HandIn(inv)
  if hand then
    -- (the quest's name on a line of its own: beside its number, in a tile this narrow, it broke into three)
    srcs[1] = { who = hand.name, whoColor = whoC, tight = true, noTip = true }
    srcs[2] = { who = "Quest " .. hand.at .. " of " .. hand.total, full = hand.name .. ", quest " .. hand.at .. " of " .. hand.total, whoColor = dim }
    return srcs, false, false
  end
  local how = g and g.how
  if not g or how == "Dungeon" or how == "Chest" or how == "Drop" or how == "Raid" or how == "BoE" or how == "AH" then
    local ok, where = pcall(RG.TierWhere, id, g)
    where = ok and where or { places = {} }
    local list, ah = {}, false
    for i, p in ipairs(where.places) do
      if p.kind == "ah" then ah = true end
      if p.kind ~= "ah" or #where.places == 1 then list[#list + 1] = { p = p, i = i } end
    end
    table.sort(list, function(a, b)
      local ca, cb = a.p.chance or -1, b.p.chance or -1
      if ca ~= cb then return ca > cb end
      return a.i < b.i
    end)
    local classic, groups, byPlace = false, {}, {}
    for j = 1, min(2, #list) do
      local p = list[j].p
      if p.kind == "ah" then
        local price = RG.Price and RG.Price(id)
        srcs[#srcs + 1] = { who = "Auction House", whoColor = whoC, right = price and RG.Money and plain(RG.Money(price)) or nil }
      else
        local place = tostring(p.place or "")
        local grp = byPlace[place]
        if not grp then grp = { place = place, lines = {} }; byPlace[place] = grp; groups[#groups + 1] = grp end
        local who = (p.kind == "world" and "Any creature") or (p.kind == "trash" and "Its other creatures") or tostring(p.who)
        local ch = RG.TierChance and RG.TierChance(p.chance) or nil
        if ch then classic = true end
        grp.lines[#grp.lines + 1] = { who = who, full = (p.kind == "world" and tostring(p.who) or who) .. ", " .. place, right = ch }
      end
    end
    for _, grp in ipairs(groups) do
      srcs[#srcs + 1] = { who = grp.place, whoColor = whoC, tight = true, noTip = true }
      for _, l in ipairs(grp.lines) do srcs[#srcs + 1] = { who = l.who, full = l.full, right = l.right, whoColor = dim } end
    end
    if #srcs == 0 then
      srcs[1] = { who = (not g and RG.IndexWhere and RG.IndexWhere(id)) or "Where it comes from isn't known", whoColor = dim }
    end
    return srcs, classic, ah and #groups > 0
  end
  local src, zone = plain(g.src), plain(g.zone)
  if how == "Quest" then two("Quest", (src:gsub("%s*%(.-%)$", "")), nil, src)
  elseif how == "Crafted" or how == "Craft" then two("Crafted", src)
  elseif how == "Vendor" then two("Vendor", src, (g.real and g.real > 0) and (g.real .. " Reals") or nil, src .. (zone ~= "" and (", " .. zone) or ""))
  elseif how == "Reputation" then two("Reputation", src, nil, src .. (zone ~= "" and (", " .. zone) or ""))
  elseif how == "Rare mob" then two(zone ~= "" and zone or "Rare creature", src)
  else two(tostring(how or ""), src ~= "" and src or zone) end
  if #srcs == 0 then srcs[1] = { who = sourceText(id, g), whoColor = dim } end
  return srcs, false, false
end

local function pickSlot(inv)
  local s = S()
  -- (a name being typed is kept when you click on)
  if s.bisNaming and BP.endNaming then BP.endNaming(true) end
  s.bisSel, s.bisPick = inv, nil
  refresh()
end
local function tileOf(w, inv, info, sel)
  local t = slotOf(w, inv, info)
  local mine = t.mine and w == "pre"
  local slot = slotName(inv, t.id)
  local d = { slot = slot, picked = inv == sel, pick = function() pickSlot(inv) end, srcs = {} }
  if t.id then
    local name, _, q = itemTexts(t.id, t.g)
    local worn = t.have == "worn"
    d.id, d.name, d.nameColor, d.icon = t.id, name, qColor(q) or INK, RG.ItemIcon and RG.ItemIcon(t.id) or 134400
    local classic, boe
    d.srcs, classic, boe = BP.whereSrcs(t.id, t.g, inv, worn)
    d.classic = classic
    if worn then d.bg, d.edge, d.hair, d.slotColor, d.tag, d.tagColor = WORN_BG, WORN_EDGE, WORN_HAIR, GREENC, "Equipped", GREENC
    elseif t.have == "bags" or t.have == "bank" then d.tag, d.tagColor = (t.have == "bags") and "In your bags" or "In your bank", AMBERC
    elseif mine then d.tag, d.tagColor = "Your pick", TEAL_TEXT
    else d.boe = boe end
    if mine then
      d.tips = { "Your pick for your " .. slot:lower() .. "." }
      if not worn then d.slotColor, d.edge = TEAL_TEXT, TEAL end
    end
    local g = t.g
    d.right = function() if RG.ShowItemSource then RG.ShowItemSource(g or t.id) end end
    d.line = { key = "bisslot", slot = inv, itemID = t.id, title = name, right = d.tag or "To get", have = t.have, mine = mine, picked = d.picked }
  else
    local name = (t.why == "twohand" and "Not used: the two-hander takes both hands") or (t.why == "open" and "Choose an off hand")
      or (t.why == "empty" and "Nothing picked") or "Nothing for this slot"
    d.name, d.nameColor, d.icon, d.flat, d.iconAlpha, d.iconEdge, d.bg = name, MUTE, emptyIcon(inv), true, 0.55, RING_C, EMPTY_BG
    d.tipTitle = slot
    d.tips = { (t.why == "twohand" and "Your main hand is a two-hander, so nothing goes here.")
      or (t.why == "open" and "Your main hand is a one-hander: pick an off hand to go with it.")
      or (t.why == "empty" and "Nothing picked: the Gear Guide leaves this slot alone. Change item puts a piece here.")
      or "Waypath+ has nothing for this slot: Change item puts a piece here." }
    if t.why == "open" then d.tag, d.tagColor, d.edge = "To pick", AMBERC, { 0.42, 0.32, 0.149 } end
    d.line = { key = "bisslot", slot = inv, title = name, right = d.tag or "", why = t.why, picked = d.picked }
  end
  return d
end
-- (a narrow window: fewer to a row, as Tier Sets)
function BP.sheetLayout(W, midMin, share, gap)
  local midW = max(midMin, floor(W * share))
  local colW = floor((W - midW - 2 * gap) / 2)
  if colW >= sz(125) then
    return { colW = colW, rightX = colW + gap + midW + gap, midX = colW + gap, midW = midW, per = 3, weapW = floor((W - 2 * gap) / 3) }
  end
  colW = floor((W - gap) / 2)
  return { narrow = true, colW = colW, rightX = colW + gap, midX = 0, midW = W, per = 2, weapW = colW }
end
local function tilesRow(n, w, info)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "bistiles", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local sel = selected(w, info)
  local tiles = {}
  for _, inv in ipairs(BP.SHEET_ORDER) do tiles[#tiles + 1] = tileOf(w, inv, info, sel) end
  local h = RG.TierTileGrid and RG.TierTileGrid(k, c, tiles, sz(2), W, nil, BP.TILE_OPTS) or 0
  for j = #tiles + 1, #c.items do c.items[j]:Hide() end
  r.h = h + sz(6)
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

-- A set of yours: its name is the page's title. A new set, and Rename, put the name in a box over the title to type
-- over: Enter keeps it, Escape leaves it as it was, and a click on a slot keeps it too. (The box was always there,
-- with a line of small print beside it, until the page got its title.) The page redraws under you while you type (your
-- bags, an item's data arriving), and a redraw takes the keys from the box: it gets them back, and keeps what you typed.
function BP.endNaming(keep)
  local s = S()
  local id, text = s.bisNaming, s.bisNameText
  s.bisNaming, s.bisNameText, s.bisNameFresh = nil, nil, nil
  if not (keep and id and text) then return end
  local cur = RG.GoalSet(id)
  if cur and text ~= cur.name and text:match("%S") then
    local ok, why = RG.RenameGoalSet(id, text)
    if not ok and why and RG.Print then RG.Print(why) end
  end
end
local function nameRow(n, set)
  local s = S()
  local c
  n, c = editRow(n, "bisname", "Set name", 240, "Enter keeps it.")
  local e = c.box
  e.hint:SetText("")
  e.setId = set.id
  local want = s.bisNameText or set.name
  if (e:GetText() or "") ~= want then e:SetText(want) end
  e:SetScript("OnTextChanged", function(self) if S().bisNaming then S().bisNameText = self:GetText() or "" end end)
  e:SetScript("OnEnterPressed", function(self) if S().bisNaming then S().bisNameText = self:GetText() or S().bisNameText end; BP.endNaming(true); self:ClearFocus(); refresh() end)
  e:SetScript("OnEscapePressed", function(self) BP.endNaming(false); self:ClearFocus(); refresh() end)
  e:SetScript("OnEditFocusLost", nil)
  if not e:HasFocus() then
    e:SetFocus()
    if s.bisNameFresh then e:HighlightText() elseif e.SetCursorPosition then e:SetCursorPosition(#(e:GetText() or "")) end
  end
  s.bisNameFresh = nil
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

-- Change item: the box to search in, then what can go in the slot, a tile a piece as the rest of the Gear tab is drawn
-- (they were rows of a list: the user's review of 2026-12-05, "making the gear on cards instead of rows"). A tile says
-- why it's offered where a slot's tile names the slot (Waypath+ pick, You wear it, In your bags), its gain over what
-- you wear in the corner, and where it comes from under the rule. A click puts it in the slot.
local TAG_C = { ["Waypath+ pick"] = TITLE, ["Your pick"] = TEAL_TEXT, ["In the set"] = TEAL_TEXT, ["You wear it"] = GREENC, ["In your bags"] = AMBERC }
local function pickTiles(n, key, cands, w, inv)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, key, "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local pair = (inv >= 11 and inv <= 14) and inv or nil
  local tiles = {}
  for _, cand in ipairs(cands) do
    local id = cand.id
    local name, _, q = itemTexts(id, cand.g)
    local d = cand.g and RG.GuideDelta and select(2, pcall(RG.GuideDelta, cand.g, pair))
    local gain = (type(d) == "number" and d > 0.5) and string.format("+%.0f", d) or nil
    local owned = cand.tag == "In your bags" or cand.tag == "You wear it"
    local srcs = (cand.g or cand.ix or not owned) and (BP.whereSrcs(id, cand.g, inv)) or {}
    tiles[#tiles + 1] = { id = id, name = name, nameColor = qColor(q) or INK, icon = RG.ItemIcon and RG.ItemIcon(id) or 134400,
      slot = cand.tag or "", slotColor = cand.tag and (TAG_C[cand.tag] or TITLE) or nil, tag = gain, tagColor = GREENC, srcs = srcs,
      pick = function() put(w, inv, id) end,
      line = { key = "bispick", itemID = id, title = name, right = gain or "", tag = cand.tag } }
  end
  local h = RG.TierTileGrid and RG.TierTileGrid(k, c, tiles, sz(2), W, nil, { maxCols = 5, minW = 118, icon = 36 }) or 0
  for j = #tiles + 1, #c.items do c.items[j]:Hide() end
  r.h = h + sz(6)
  r:Show()
  return n
end
local findBox
local function picker(n, w, inv)
  local k, s = K(), S()
  local slot = slotName(inv)
  local c
  n, c = editRow(n, "bisfind", "Pick your " .. slot:lower(), 260, nil)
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
  local function note(text)
    n = n + 1
    local r = k.getRow(n)
    k.setStep(r, "", GREY .. text .. "|r", false, nil)
    r.iconBorder:Hide(); r.icon:Hide(); r.tip = nil
  end
  if #list == 0 then note("Nothing for your " .. slot:lower() .. " matches that. An item ID finds any item.") end
  -- three groups: the ones that matter (Waypath+'s pick, yours, what you wear and carry), the gear lists best first,
  -- and, searching by name, every other piece in the game with it; 40 at most
  local groups = { { key = "bispick1" }, { key = "bispick2", head = "From the gear lists, best first" }, { key = "bispick3", head = "Every other piece with that name" } }
  local shown = 0
  for idx, cand in ipairs(list) do
    if shown >= 40 then break end
    shown = shown + 1
    local g = (idx > #list - more and 3) or (idx > fixed and 2) or 1
    local grp = groups[g]
    grp[#grp + 1] = cand
  end
  -- (the gear lists' heading only under pieces of the first group, as before)
  if #groups[1] == 0 then groups[2].head = nil end
  for _, grp in ipairs(groups) do
    if #grp > 0 then
      if grp.head then n = n + 1; k.setHeader(k.getRow(n), grp.head) end
      n = pickTiles(n, grp.key, grp, w, inv)
    end
  end
  if #list > shown then note("+" .. (#list - shown) .. " more: type part of a name to find one.") end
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
  -- the sets: Pre-raid BiS, yours, and a new one
  local chips = { { "Pre-raid BiS", on = w == "pre", fn = function() RG.ShowBestInSlot("pre") end,
    tip = "Waypath+'s pick for every slot, with yours on top. Your pick is that slot's best in slot everywhere: the Gear Guide works toward it, and once you wear it, suggests nothing more for that slot." } }
  for _, set in ipairs(RG.GoalSets()) do
    local id = set.id
    chips[#chips + 1] = { set.name, on = w == id, fn = function() RG.ShowBestInSlot(id) end, tip = "Your own set: " .. set.name .. "." }
  end
  chips[#chips + 1] = { "+ New gear set", fn = function() RG.ShowBestInSlot("new") end,
    tip = "A set of your own, for when the raids open: name it, then pick a piece for each slot you want. A slot you leave empty stays empty: the Gear Guide suggests nothing there." }
  -- (Pre-raid BiS: the specs wowsims/forever has a set for stand at the right end of the same line; they had a line
  -- of their own, which pushed the weapons' row off the page in a window the size of the user's)
  local source, specName
  if w == "pre" and not s.bisPick then
    local _
    _, _, source = RG.WaypathBis()
    local key = RG.BisSpecKey and RG.BisSpecKey()
    for _, sp in ipairs(RG.SpecList and RG.SpecList() or {}) do if sp.key == key then specName = sp.name end end
    local specs = RG.BisSpecs and RG.BisSpecs() or {}
    if #specs > 1 then
      for _, sp in ipairs(specs) do
        local sk = sp.key
        chips[#chips + 1] = { sp.name, on = sk == key, side = true, fn = function() RG.SetBisSpec(sk) end,
          tip = "Waypath+'s picks from wowsims/forever's " .. sp.name .. " set." }
      end
    end
  end
  n = n + 1; RG.UIChips(k.getRow(n), chips)
  if s.bisPick then return picker(n, w, s.bisPick) end
  local info = infoOf(w)
  -- the title: what the set is, a dot a slot, how many of its pieces you have
  local pips, have = {}, 0
  for _, inv in ipairs(BP.SHEET_ORDER) do
    local t = info.targets[inv]
    if t then
      pips[#pips + 1] = (t.have == "worn" and 1) or (t.have and 2) or 3
      if t.have then have = have + 1 end
    end
  end
  local title = { key = "bistitle", pips = pips, count = have .. " of " .. info.total, countColor = have > 0 and GREENC or DIMC }
  if w == "pre" then
    -- what Waypath+'s picks are
    local picks = RG.BisPickCount()
    title.label = (source == "wowsims") and ("Waypath+'s picks: wowsims/forever's " .. tostring(specName or "") .. " set")
      or "Waypath+'s picks: the best from level 50 to 60, outside raids"
    title.extra = picks > 0 and (picks .. " of yours") or nil
    title.name = "Pre-Raid Best in Slot"
  else
    local set = RG.GoalSet(w)
    if s.bisNaming == w then n = nameRow(n, set) end
    title.label, title.name = "Your gear set", set.name
  end
  title.line = { key = "bistitle", title = title.name, sub = title.label, right = title.count, extra = title.extra }
  n = BP.titleRow(n, title)
  n = tilesRow(n, w, info)
  -- (no line of small print under the tiles: what a pick does is the chips' tooltip and the buttons')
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
  end, goalOn and "The tracker's Gear Guide is working toward this set, slot by slot." or "The tracker's Gear Guide works toward this set, slot by slot.", off = goalOn }
  if w == "pre" then
    list[#list + 1] = { "Reset all", function() RG.GoalClearAll("pre") end, "Put Waypath+'s pick back in every slot.", off = RG.BisPickCount() == 0 }
  else
    list[#list + 1] = { "Rename", function() s.bisNaming, s.bisNameText, s.bisNameFresh = w, nil, true; if K().scrollTop then K().scrollTop() end; refresh() end,
      "Give the set another name.", off = s.bisNaming == w }
    local sure = s.bisDel == w
    list[#list + 1] = { sure and "Delete: sure?" or "Delete set", function()
      if s.bisDel == w then RG.DeleteGoalSet(w); s.bisDel, s.bisWhere, s.bisSel = nil, "pre", nil; BP.endNaming(false) else s.bisDel = w end
      refresh()
    end, sure and "Click again to delete it." or "Delete this set (asks once more)." }
  end
  return list
end
