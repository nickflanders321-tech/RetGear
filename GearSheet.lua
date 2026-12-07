-- Waypath+ gear sheet: Current Gear's and Gear Sets' slots laid out as the game's character sheet (the user's pick of
-- 2026-12-05, option B: "organized like the old What I Am Wearing tab. The two columns with 3 slots at the bottom").
-- Seven slots down each side, each a card with its icon on the outside edge and three short lines beside it (the slot
-- and where you stand, the piece, what's next for it or where it comes from); your character between the two columns,
-- wearing what the page is about (what you wear now; on Gear Sets, the set); the three weapons in a row underneath.
-- A sheet too narrow for the cards' words beside your character has the slots as icons down each side instead, as the
-- game's own character window does (the user's pick, 2026-12-05, for Gear Sets, then Current Gear); with no model at
-- all, the two columns of cards meet.
-- A card is a tile's data (RaidUI.lua's RG.TierTileGrid: slot, tag, name, icon, picked, pick, right, srcs and tips for
-- its icon's tooltip, line for the checks) with one more field, third = { text, color, right, rightColor, tick }: its
-- third line. WearPage.lua and BisPage.lua make the cards; this file only draws them.
local _, RG = ...
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min

local GS = {}
RG.GearSheet = GS
-- the sheet's sides, top to bottom, and the weapons (the old sheet's: seven a side)
GS.LEFT = { 1, 2, 3, 15, 5, 9, 10 }
GS.RIGHT = { 6, 7, 8, 11, 12, 13, 14 }
GS.WEAPONS = { 16, 17, 18 }

local CHECK = "Interface\\AddOns\\Waypath\\Media\\Check"
local MODEL_BG, MODEL_EDGE = { 0.063, 0.043, 0.031 }, { 0.18, 0.13, 0.075 }
local function P() return RG.TierTileParts end

-- ---------------------------------------------------------------------------
-- A card
-- ---------------------------------------------------------------------------
local function card(c, i)
  local b = c.items[i]
  if b then return b end
  local parts = P()
  b = CreateFrame("Button", nil, c, "BackdropTemplate")
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.edge = b:CreateTexture(nil, "ARTWORK")
  b.icon = b:CreateTexture(nil, "OVERLAY")
  -- (the item's tooltip is its icon's, as on a tile; a click on the icon is the card's)
  b.iconHit = CreateFrame("Button", nil, b)
  b.iconHit:SetAllPoints(b.edge)
  b.iconHit:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.iconHit:SetScript("OnEnter", parts.enter)
  b.iconHit:SetScript("OnLeave", function(self) local t = self:GetParent(); if t.UnlockHighlight then t:UnlockHighlight() end; GameTooltip:Hide() end)
  b.iconHit:SetScript("OnClick", function(self, button) parts.click(self:GetParent(), button) end)
  b.slot = b:CreateFontString(nil, "OVERLAY"); b.slot:SetWordWrap(false)
  b.tag = b:CreateFontString(nil, "OVERLAY"); b.tag:SetWordWrap(false)
  b.name = b:CreateFontString(nil, "OVERLAY"); b.name:SetWordWrap(false)
  b.third = b:CreateFontString(nil, "OVERLAY"); b.third:SetWordWrap(false)
  b.amt = b:CreateFontString(nil, "OVERLAY"); b.amt:SetWordWrap(false)
  b.tick = b:CreateTexture(nil, "OVERLAY"); b.tick:SetTexture(CHECK)
  local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 0.92, 0.65, 0.06)
  b:SetScript("OnClick", parts.click)
  c.items[i] = b
  return b
end

-- Sets a card's words at the room it has and measures them: how tall its three lines are together.
local function paint(K, b, d, width)
  local sz = K.sz
  local parts = P()
  local pad, isz, gapI = max(5, sz(7)), sz(36), max(5, sz(8))
  local textW = max(20, width - 2 * pad - (isz + 2) - gapI)
  parts.box(b, d.bg or parts.bg, (d.picked and parts.sel) or d.edge or parts.edge)
  -- the slot, and where you stand with it at the other end of its line
  local sc = d.slotColor or parts.mute
  RG.UIFontLabel(b.slot, sz(9)); b.slot:SetWidth(0); b.slot:SetText((d.slot or ""):upper()); b.slot:SetTextColor(sc[1], sc[2], sc[3], 1)
  b.slot:Show(); b.name:Show()   -- (an icon alone hid them)
  local tagW = 0
  local tag = d.tag or (d.boe and "BoE") or nil
  if tag then
    local tc = d.tagColor or parts.dim
    RG.UIFontSemi(b.tag, sz(9.5)); b.tag:SetText(tag); b.tag:SetTextColor(tc[1], tc[2], tc[3], 1)
    tagW = ceil(b.tag:GetStringWidth() or 30)
    b.tag:Show()
  else b.tag:Hide() end
  -- (a slot's name too long for the room beside the tag is cut short)
  local slotRoom = textW - (tagW > 0 and (tagW + 6) or 0)
  if (b.slot:GetStringWidth() or 0) > slotRoom then b.slot:SetWidth(max(4, slotRoom)) end
  local slotH = max(8, ceil(b.slot:GetStringHeight() or 10))
  -- the piece: one line, cut short where its room ends (its icon's tooltip and the panel have it whole)
  local qc = d.nameColor or parts.who
  RG.UIFontSemi(b.name, sz(12)); b.name:SetWidth(textW); b.name:SetText(d.name or ""); b.name:SetTextColor(qc[1], qc[2], qc[3], 1)
  local nameH = max(10, ceil(b.name:GetStringHeight() or sz(12)))
  b.name:SetHeight(nameH)
  -- the third line: what's next or where it comes from (a price or a chance at its end), or a tick and "Best in slot"
  local t = d.third
  local thirdH, thirdW, amtW, tickW = 0, 0, 0, 0
  if t and t.text and t.text ~= "" then
    if t.right and t.right ~= "" then
      local rc = t.rightColor or parts.pct
      RG.UIFontSemi(b.amt, sz(10)); b.amt:SetText(t.right); b.amt:SetTextColor(rc[1], rc[2], rc[3], 1)
      amtW = ceil(b.amt:GetStringWidth() or 0) + sz(5)
      -- (a card too narrow for the words beside it, the smallest window at the biggest text: the words alone)
      if textW - amtW < sz(48) then amtW = 0; b.amt:Hide() else b.amt:Show() end
    else b.amt:Hide() end
    local tc = t.color or parts.dim
    if t.tick then
      tickW = sz(9) + sz(4)
      b.tick:SetSize(sz(9), sz(9)); b.tick:SetVertexColor(tc[1], tc[2], tc[3], 1); b.tick:Show()
    else b.tick:Hide() end
    local room = max(20, textW - amtW - tickW)
    RG.UIFont(b.third, sz(10)); b.third:SetWidth(0); b.third:SetText(t.text); b.third:SetTextColor(tc[1], tc[2], tc[3], 1)
    thirdW = ceil(b.third:GetStringWidth() or 0)
    if thirdW > room then b.third:SetWidth(room); thirdW = room end
    thirdH = max(8, ceil(b.third:GetStringHeight() or sz(10)))
    b.third:SetHeight(thirdH)
    b.third:Show()
  else
    b.third:Hide(); b.amt:Hide(); b.tick:Hide()
  end
  local m = b.rgM or {}
  b.rgM = m
  m.pad, m.isz, m.gapI, m.textW, m.slotH, m.nameH, m.thirdH, m.thirdW, m.tickW = pad, isz, gapI, textW, slotH, nameH, thirdH, thirdW, tickW
  m.textH = slotH + sz(3) + nameH + (thirdH > 0 and (sz(2) + thirdH) or 0)
  b.d, b.itemID, b.line = d, d.id, d.line
  return m.textH
end

-- Puts a painted card at x, y in its container, width by h. mirror: the icon at the right and the words running in
-- from it (the sheet's right side, as the game's character window has its slots).
local function seat(K, b, x, y, width, h, mirror)
  local sz = K.sz
  local parts = P()
  local d, m = b.d, b.rgM
  b:SetSize(width, h); b:ClearAllPoints(); b:SetPoint("TOPLEFT", b:GetParent(), "TOPLEFT", x, -y)
  -- the icon, edged in the piece's quality
  local ec = d.iconEdge or d.nameColor or parts.who
  b.edge:SetSize(m.isz + 2, m.isz + 2); b.edge:ClearAllPoints()
  if mirror then b.edge:SetPoint("RIGHT", b, "RIGHT", -m.pad, 0) else b.edge:SetPoint("LEFT", b, "LEFT", m.pad, 0) end
  b.edge:SetColorTexture(ec[1], ec[2], ec[3], 0.9)
  b.icon:SetSize(m.isz, m.isz); b.icon:ClearAllPoints(); b.icon:SetPoint("CENTER", b.edge, "CENTER", 0, 0)
  b.icon:SetTexture(d.icon)
  -- (d.flat: the game's picture of an empty slot, whole and faint, not an item's icon with its edge cut off)
  if d.flat then b.icon:SetTexCoord(0, 1, 0, 1) else b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
  b.icon:SetAlpha(d.iconAlpha or 1)
  -- the words: three lines, as a block in the middle of the card's height
  local x0 = mirror and m.pad or (m.pad + m.isz + 2 + m.gapI)
  local x1 = x0 + m.textW
  local y1 = max(2, floor((h - m.textH) / 2))
  local y2 = y1 + m.slotH + sz(3)
  local y3 = y2 + m.nameH + sz(2)
  b.slot:ClearAllPoints(); b.tag:ClearAllPoints(); b.name:ClearAllPoints()
  b.name:SetJustifyH(mirror and "RIGHT" or "LEFT")
  b.name:SetPoint("TOPLEFT", b, "TOPLEFT", x0, -y2)
  if mirror then
    b.slot:SetJustifyH("RIGHT"); b.slot:SetPoint("TOPRIGHT", b, "TOPLEFT", x1, -y1)
    b.tag:SetJustifyH("LEFT"); b.tag:SetPoint("TOPLEFT", b, "TOPLEFT", x0, -(y1 - 1))
  else
    b.slot:SetJustifyH("LEFT"); b.slot:SetPoint("TOPLEFT", b, "TOPLEFT", x0, -y1)
    b.tag:SetJustifyH("RIGHT"); b.tag:SetPoint("TOPRIGHT", b, "TOPLEFT", x1, -(y1 - 1))
  end
  if m.thirdH > 0 then
    b.third:ClearAllPoints(); b.amt:ClearAllPoints(); b.tick:ClearAllPoints()
    local ty = y3 + max(0, floor((m.thirdH - sz(9)) / 2))
    if mirror then
      b.third:SetJustifyH("RIGHT"); b.third:SetPoint("TOPRIGHT", b, "TOPLEFT", x1, -y3)
      b.tick:SetPoint("TOPRIGHT", b, "TOPLEFT", x1 - m.thirdW - sz(4), -ty)
      b.amt:SetJustifyH("LEFT"); b.amt:SetPoint("TOPLEFT", b, "TOPLEFT", x0, -y3)
    else
      b.third:SetJustifyH("LEFT"); b.third:SetPoint("TOPLEFT", b, "TOPLEFT", x0 + m.tickW, -y3)
      b.tick:SetPoint("TOPLEFT", b, "TOPLEFT", x0, -ty)
      b.amt:SetJustifyH("RIGHT"); b.amt:SetPoint("TOPRIGHT", b, "TOPLEFT", x1, -y3)
    end
  end
  b:Show()
end
-- how tall a card is for its tallest words (every card of a sheet is as tall as the next)
local function heightFor(K, textH)
  local sz = K.sz
  return max(sz(36) + 2 + 2 * sz(5), textH + 2 * sz(6))
end

-- A card as an icon alone (a narrow sheet): its box in the card's colours (green for a piece you have that's best in
-- slot, gold when picked), the icon in it edged in its quality, and the card's tick in the corner.
local function paintIcon(b, d)
  local parts = P()
  parts.box(b, d.bg or parts.bg, (d.picked and parts.sel) or d.edge or parts.edge)
  b.slot:Hide(); b.tag:Hide(); b.name:Hide(); b.third:Hide(); b.amt:Hide()
  local t = d.third
  b.rgTick = t and t.tick and (t.color or parts.dim) or nil
  b.d, b.itemID, b.line = d, d.id, d.line
end
local function seatIcon(K, b, x, y, s)
  local sz = K.sz
  local parts = P()
  local d = b.d
  b:SetSize(s, s); b:ClearAllPoints(); b:SetPoint("TOPLEFT", b:GetParent(), "TOPLEFT", x, -y)
  local isz = s - 2 * max(3, sz(4)) - 2
  local ec = d.iconEdge or d.nameColor or parts.who
  b.edge:SetSize(isz + 2, isz + 2); b.edge:ClearAllPoints(); b.edge:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.edge:SetColorTexture(ec[1], ec[2], ec[3], 0.9)
  b.icon:SetSize(isz, isz); b.icon:ClearAllPoints(); b.icon:SetPoint("CENTER", b.edge, "CENTER", 0, 0)
  b.icon:SetTexture(d.icon)
  if d.flat then b.icon:SetTexCoord(0, 1, 0, 1) else b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
  b.icon:SetAlpha(d.iconAlpha or 1)
  if b.rgTick then
    local tc = b.rgTick
    b.tick:SetDrawLayer("OVERLAY", 2)
    b.tick:SetSize(sz(14), sz(14)); b.tick:ClearAllPoints(); b.tick:SetPoint("BOTTOMRIGHT", b.edge, "BOTTOMRIGHT", 2, -2)
    b.tick:SetVertexColor(tc[1], tc[2], tc[3], 1); b.tick:Show()
  else b.tick:Hide() end
  b:Show()
end

-- ---------------------------------------------------------------------------
-- Your character, between the columns
-- ---------------------------------------------------------------------------
-- (the camera stays where it was set for the size the frame had when the model loaded: StepView.lua's note. So the
-- whole body again once it has loaded, and the model is asked for again when the box changes size.)
local function fit(self)
  pcall(function()
    if self.SetPortraitZoom then self:SetPortraitZoom(0) end
    if self.SetPosition then self:SetPosition(0, 0, 0) end
    if self.SetFacing then self:SetFacing(self.rgFacing or 0) end
    -- a box narrower than a body with its shoulders and a staff: the camera a little further back
    if self.SetCamDistanceScale then self:SetCamDistanceScale(self.rgBack or 1) end
  end)
end
-- Your tabard on a set's model: yes unless you said no in the box under it (the user's asks, 2026-12-05; kept per
-- character). The box is always there on Gear Sets: the tabard you wear, or else one in your bags (your guild's
-- first), or it says you have none.
local function tabardOn() return not (RG.db and RG.db.sheetNoTabard) end
local function wornTabard() return GetInventoryItemLink and GetInventoryItemLink("player", 19) or nil end
local GUILD_TABARD = 5976
local bagTab, bagTabGen
local function bagTabard()
  local gen = RG.BagGen and RG.BagGen() or 0
  if bagTabGen == gen then return bagTab or nil end
  bagTabGen, bagTab = gen, false
  local C = C_Container
  local slots = (C and C.GetContainerNumSlots) or GetContainerNumSlots
  local link = (C and C.GetContainerItemLink) or GetContainerItemLink
  local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if not (slots and link and instant) then return nil end
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    local ok, num = pcall(slots, bag)
    for slot = 1, (ok and tonumber(num) or 0) do
      local okL, l = pcall(link, bag, slot)
      if okL and l then
        local okI, id, _, _, loc = pcall(instant, l)
        if okI and loc == "INVTYPE_TABARD" and (not bagTab or id == GUILD_TABARD) then bagTab = l end
      end
    end
  end
  return bagTab or nil
end
-- what comes off for a set: every slot that shows (the tabard last, so it can stay)
local BARE = { 1, 3, 4, 5, 6, 7, 8, 9, 10, 15, 16, 17, 18 }

-- How your character holds their weapons (the user's ask, 2026-12-05): the main and off hand in hand, the ranged one
-- alone (a wand, a bow...), or put away; the arrows under your character go round them, kept per character. A relic
-- doesn't show, so there's no ranged step without a ranged weapon, and no put-away one where the game can't do it.
local function weaponMode()
  local v = RG.db and RG.db.sheetWeapons
  return (v == "ranged" or v == "sheathed") and v or "hands"
end
local RANGED = { [2] = "Bow", [3] = "Gun", [16] = "Thrown", [18] = "Crossbow", [19] = "Wand" }
local function rangedName(id)
  local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if not (id and instant) then return nil end
  local ok, _, _, _, loc, _, cls, sub = pcall(instant, id)
  if not ok or loc == "INVTYPE_RELIC" or (cls and cls ~= 2) then return nil end
  return RANGED[sub] or "Ranged"
end
-- the steps the arrows go round, for this model
local function weaponModes(m)
  local t = { "hands" }
  if m.rgRanged then t[#t + 1] = "ranged" end
  if m.SetSheathed then t[#t + 1] = "sheathed" end
  return t
end
local function modeOf(m)
  local mode = weaponMode()
  if (mode == "ranged" and not m.rgRanged) or (mode == "sheathed" and not m.SetSheathed) then return "hands" end
  return mode
end

-- the pieces the model wears over what you have on, or over nothing for a set, then its weapons as the arrows say
-- (the game drops a piece tried on before the model has loaded: they go on again when it says it has). Every step
-- puts or takes off each piece it's about, so a change of step needs no new model.
local function wearAll(m)
  if m.rgBare then
    -- (keeping the tabard you wear: everything else taken off a slot at a time, so it stays the one the game drew
    -- with your guild's emblem; one from your bags, or a client without that, is tried on after it all comes off)
    local t = m.rgTabard
    if t and m.UndressSlot and t == wornTabard() then
      for _, inv in ipairs(BARE) do pcall(m.UndressSlot, m, inv) end
    elseif m.Undress then
      pcall(m.Undress, m)
      if t then pcall(m.TryOn, m, t) end
    end
  end
  for _, link in ipairs(m.rgWear or {}) do pcall(m.TryOn, m, link) end
  local wp, mode = m.rgWeap or {}, modeOf(m)
  if mode == "ranged" then
    if m.UndressSlot then pcall(m.UndressSlot, m, 16); pcall(m.UndressSlot, m, 17) end
    if wp[18] then pcall(m.TryOn, m, wp[18]) end
  else
    if m.UndressSlot then pcall(m.UndressSlot, m, 18) end
    -- (named hands, so an off-hand weapon isn't put in the main hand)
    if wp[16] then pcall(m.TryOn, m, wp[16], "MAINHANDSLOT") end
    if wp[17] then pcall(m.TryOn, m, wp[17], "SECONDARYHANDSLOT") end
  end
  if m.SetSheathed then pcall(m.SetSheathed, m, mode == "sheathed") end
end
local turn, watch
-- The model's box. It belongs to the page's list, not to the sheet's own row: a redraw hides every row and shows it
-- again, and the game loads a model anew when it has been hidden for a moment, which flashed your character on every
-- redraw and took the set's pieces off it (the user's recording of 2026-12-05). The list stays; the box is put over
-- the row and goes when the row does.
local function modelBox(c)
  local row = c:GetParent()
  local host = row and row:GetParent()
  if not host then return nil end
  local box = rawget(host, "rgSheetModel")
  if box ~= nil then return box or nil end
  box = CreateFrame("Frame", nil, host, "BackdropTemplate")
  local ok, m = pcall(CreateFrame, "DressUpModel", nil, box)
  if not (ok and m) then box:Hide(); host.rgSheetModel = false; return nil end
  m:SetPoint("TOPLEFT", 1, -1); m:SetPoint("BOTTOMRIGHT", -1, 1)
  if m.SetKeepModelOnHide then pcall(m.SetKeepModelOnHide, m, true) end
  m:SetScript("OnModelLoaded", function(self) fit(self); wearAll(self) end)
  -- a drag turns them, as in the game's own windows
  if GetCursorPosition and m.SetFacing then
    turn = turn or RG.PerfWrap("gearsheet-turn", function(self)
      local x = GetCursorPosition()
      self.rgFacing = (self.rgFacing or 0) + (x - (self.rgDragX or x)) * 0.012
      self.rgDragX = x
      self:SetFacing(self.rgFacing)
    end)
    m:EnableMouse(true)
    m:SetScript("OnMouseDown", function(self, button)
      if button ~= "LeftButton" then return end
      self.rgDragX = GetCursorPosition()
      self:SetScript("OnUpdate", turn)
    end)
    m:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
    m:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
  end
  -- gone with the sheet: a redraw that draws another page leaves the sheet's row hidden
  watch = watch or RG.PerfWrap("gearsheet-watch", function(self)
    local o = self.rgOwner
    if not (o and o:IsVisible()) then self:Hide() end
  end)
  box:SetScript("OnUpdate", watch)
  -- (hidden, by that or with the window: it stays so until the sheet is drawn again, and is dressed again then, in
  -- case the game let the model go)
  box:SetScript("OnHide", function(self) self.key = nil; if self:IsShown() then self:Hide() end end)
  box.m = m
  host.rgSheetModel = box
  GS.box = box
  return box
end
-- what shows on you: when it changes, so does the model
local SEEN = { 1, 3, 15, 5, 4, 19, 9, 10, 6, 7, 8, 16, 17, 18 }
local function wornKey()
  local t = {}
  for i, inv in ipairs(SEEN) do t[i] = tostring(GetInventoryItemLink("player", inv) or 0):match("item:(%d+)") or "0" end
  return table.concat(t, ".")
end
-- Puts on the pieces the game knows by now; the rest a moment later, once it has heard of them (eight tries). And once
-- more for a model that hadn't loaded when its pieces went on and never said when it had.
local function putOn(box, key)
  if box.key ~= key then return end
  local m = box.m
  local links, weap, missing = {}, {}, false
  for _, id in ipairs(box.want or {}) do
    local _, link = RG.ItemInfo(id)
    if link then links[#links + 1] = link else missing = true end
  end
  for inv, id in pairs(box.weap or {}) do
    local _, link = RG.ItemInfo(id)
    if link then weap[inv] = link else missing = true end
  end
  m.rgWear, m.rgWeap = links, weap
  wearAll(m)
  box.tries = (box.tries or 0) + 1
  if C_Timer and C_Timer.After and ((missing and box.tries < 8) or box.tries < 2) then
    C_Timer.After(missing and 0.8 or 0.4, function() if box:IsVisible() then putOn(box, key) end end)
  end
end
-- Dresses the model: you as you stand (bare: with all of it taken off but tabard, a tabard's link), then each piece of
-- wear (item ids) over it, and weap ({ [16|17|18] = item id }) as the arrows say. Only when what it shows changes: a
-- model set again starts over, which shows.
local function dress(box, wear, weap, w, h, bare, tabard, now)
  local m = box.m
  box.args = { wear, weap, w, h, bare }
  tabard = bare and tabard or nil
  local tid = tabard and tostring(tabard):match("item:(%d+)") or ""
  local look = wornKey() .. "|" .. (bare and ("bare" .. tid .. "|") or "") .. table.concat(wear or {}, ".")
    .. "|w" .. tostring(weap[16] or 0) .. "." .. tostring(weap[17] or 0) .. "." .. tostring(weap[18] or 0)
  local key = look .. "|" .. floor(w) .. "x" .. floor(h)
  if box.key == key then box.pending = nil; return end
  -- (only the size changed, as at every step of dragging the window bigger or smaller: your character stays as they
  -- are until the size has held for a moment, then comes again for it; anew at every step, they were gone for the
  -- whole drag: the user's recording of 2026-12-05)
  if not now and box.key and box.look == look and C_Timer and C_Timer.After then
    if box.pending ~= key then
      box.pending = key
      C_Timer.After(0.4, function()
        if box.pending == key and box:IsVisible() then dress(box, wear, weap, w, h, bare, tabard, true) end
      end)
    end
    return
  end
  box.key, box.look, box.pending, box.want, box.weap, box.tries = key, look, nil, wear or {}, weap, 0
  m.rgWear, m.rgWeap, m.rgBare, m.rgTabard = nil, nil, bare and true or nil, tabard
  -- (the camera: your character stands about 0.6 of the box's diagonal tall and 0.5 wide at the shoulders, whatever
  -- the box's shape, read off the user's recording of 2026-12-05; so back far enough that they're no more than 86% of
  -- its height and 92% of its width. A wide, short box, the icons' sheet, had the top of their head cut off.)
  local diag = math.sqrt(w * w + h * h)
  m.rgBack = max(1, min(2, max(0.70 * diag / max(1, h), 0.55 * diag / max(1, w))))
  if not pcall(m.SetUnit, m, "player") then return end
  fit(m)
  putOn(box, key)
end
-- the tabard a set's model wears: nil when you said no or have none
local function tabardLink()
  if not tabardOn() then return nil end
  return wornTabard() or bagTabard()
end
-- The tabard's tick box, in a strip at the foot of the model's box (h tall); a click dresses the model again at once.
local function tabardBox(box, sz, h)
  local tb = box.tab
  if not tb then
    tb = CreateFrame("Button", nil, box)
    tb.edge = tb:CreateTexture(nil, "ARTWORK")
    tb.fill = tb:CreateTexture(nil, "ARTWORK", nil, 1)
    tb.mark = tb:CreateTexture(nil, "OVERLAY"); tb.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    tb.text = tb:CreateFontString(nil, "OVERLAY"); tb.text:SetWordWrap(false)
    local hl = tb:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.92, 0.65, 0.06)
    tb:SetScript("OnClick", function(self)
      if not (wornTabard() or bagTabard()) then return end
      RG.db.sheetNoTabard = tabardOn() or nil
      tabardBox(box, self.sz, self.h)
      local a = box.args
      if a then dress(box, a[1], a[2], a[3], a[4], a[5], tabardLink()) end
    end)
    box.tab = tb
  end
  tb.sz, tb.h = sz, h
  -- (no tabard anywhere: "No tabard", the box empty whatever you said)
  local has = (wornTabard() or bagTabard()) and true or false
  local on = tabardOn() and has
  local s = max(10, sz(13))
  local parts = P()
  tb.edge:SetSize(s, s); tb.edge:ClearAllPoints(); tb.edge:SetPoint("LEFT", tb, "LEFT", sz(4), 0)
  tb.edge:SetColorTexture(parts.edge[1], parts.edge[2], parts.edge[3], 1)
  tb.fill:SetPoint("TOPLEFT", tb.edge, "TOPLEFT", 1, -1); tb.fill:SetPoint("BOTTOMRIGHT", tb.edge, "BOTTOMRIGHT", -1, 1)
  tb.fill:SetColorTexture(on and 0.16 or 0.05, on and 0.24 or 0.042, on and 0.12 or 0.025, 1)
  tb.mark:SetSize(s + 6, s + 6); tb.mark:ClearAllPoints(); tb.mark:SetPoint("CENTER", tb.edge, "CENTER", 0, 0)
  tb.mark:SetShown(on)
  local c = on and parts.dim or parts.mute
  RG.UIFontSemi(tb.text, sz(11)); tb.text:SetText(has and "Tabard" or "No tabard"); tb.text:SetTextColor(c[1], c[2], c[3], 1)
  tb.text:ClearAllPoints(); tb.text:SetPoint("LEFT", tb.edge, "RIGHT", sz(6), 0)
  tb:SetSize(sz(4) + s + sz(6) + ceil(tb.text:GetStringWidth() or 40) + sz(6), h)
  tb:SetFrameLevel(box:GetFrameLevel() + 3)
  tb:Show()
  return tb
end

-- The weapons' arrows: ‹ what your character holds › (a click on the words goes on too). Their width is the widest
-- step's, so the arrows stay put as they go round.
local MEDIA_ICONS = "Interface\\AddOns\\Waypath\\Media\\Icons\\"
local function modeName(m, mode)
  if mode == "ranged" then return m.rgRanged or "Ranged" end
  if mode == "sheathed" then return "Sheathed" end
  return m.rgOffHand and "Main & off hand" or "Main hand"
end
local function weaponsBox(box, sz, h)
  local cy = box.cyc
  local m = box.m
  if not cy then
    cy = CreateFrame("Frame", nil, box)
    -- one step on (or back), straight onto the model: no new model, so no flash
    local function go(dir)
      local modes, cur = weaponModes(m), modeOf(m)
      local at = 1
      for k, v in ipairs(modes) do if v == cur then at = k end end
      local nxt = modes[((at - 1 + dir) % #modes) + 1]
      RG.db.sheetWeapons = nxt ~= "hands" and nxt or nil
      cy.text:SetText(modeName(m, nxt))
      wearAll(m)
    end
    local function arrow(tex, dir)
      local b = CreateFrame("Button", nil, cy)
      b.t = b:CreateTexture(nil, "ARTWORK"); b.t:SetAllPoints(); b.t:SetTexture(MEDIA_ICONS .. tex)
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.92, 0.65, 0.1)
      b:SetScript("OnClick", function() go(dir) end)
      return b
    end
    cy.prev, cy.next = arrow("FoldLeft", -1), arrow("FoldRight", 1)
    cy.mid = CreateFrame("Button", nil, cy)
    cy.text = cy.mid:CreateFontString(nil, "OVERLAY"); cy.text:SetWordWrap(false); cy.text:SetPoint("CENTER")
    local hl = cy.mid:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.92, 0.65, 0.06)
    cy.mid:SetScript("OnClick", function() go(1) end)
    cy.go = go
    box.cyc = cy
  end
  local modes = weaponModes(m)
  if #modes < 2 then cy:Hide(); return nil end
  local parts = P()
  local a = max(12, sz(16))
  RG.UIFontSemi(cy.text, sz(11)); cy.text:SetTextColor(parts.dim[1], parts.dim[2], parts.dim[3], 1)
  local tw = 0
  for _, mode in ipairs(modes) do
    cy.text:SetText(modeName(m, mode)); tw = max(tw, ceil(cy.text:GetStringWidth() or 60))
  end
  cy.text:SetText(modeName(m, modeOf(m)))
  local midW = tw + 2 * sz(6)
  for _, b in ipairs({ cy.prev, cy.next }) do
    b:SetSize(a, a); b.t:SetVertexColor(parts.dim[1], parts.dim[2], parts.dim[3], 1)
  end
  cy.prev:ClearAllPoints(); cy.prev:SetPoint("LEFT", cy, "LEFT", 0, 0)
  cy.mid:SetSize(midW, h); cy.mid:ClearAllPoints(); cy.mid:SetPoint("LEFT", cy.prev, "RIGHT", 0, 0)
  cy.next:ClearAllPoints(); cy.next:SetPoint("LEFT", cy.mid, "RIGHT", 0, 0)
  cy:SetSize(2 * a + midW, h)
  cy:SetFrameLevel(box:GetFrameLevel() + 3)
  cy:Show()
  return cy
end
-- the weapons a page didn't name: those you wear (your character as you stand)
local function wornId(inv)
  local l = GetInventoryItemLink and GetInventoryItemLink("player", inv)
  return l and tonumber(tostring(l):match("item:(%d+)")) or nil
end


-- ---------------------------------------------------------------------------
-- The sheet
-- ---------------------------------------------------------------------------
--- How a sheet W wide is laid out: { colW, rightX, gap, midX, midW (nil: no room for the character), per, weapW, weapX,
--- icons (the slots as icons, colW square: only where the page allows it, canIcons) }
function GS.layout(K, W, canModel, canIcons)
  local sz = K.sz
  local gap = max(6, sz(8))
  -- (a card is no wider than its words need, so a wide window gives the room to your character: the user's ask,
  -- 2026-12-05)
  local colW = min(floor(W * 0.35), sz(280))
  local midW = W - 2 * colW - 2 * gap
  local L = { gap = gap, weapX = 0 }
  local isq = sz(44)
  if canModel and colW >= sz(200) and midW >= sz(110) then
    L.colW, L.rightX, L.midX, L.midW = colW, W - colW, colW + gap, midW
  elseif canModel and canIcons and W - 2 * (isq + gap) >= sz(90) then
    -- too narrow for a card's words beside your character: the slots as icons down each side, as the game's own
    -- character window has them, and the weapons as three under your character (the user's pick, 2026-12-05, over
    -- two columns of cut-off names); a piece's name is on its icon's tooltip and in the panel
    L.icons = true
    L.colW, L.rightX, L.midX, L.midW = isq, W - isq, isq + gap, W - 2 * (isq + gap)
    L.per, L.weapW = 3, isq
    L.weapX = floor((W - (3 * isq + 2 * gap)) / 2)
    return L
  else
    L.colW = floor((W - gap) / 2)
    L.rightX = W - L.colW
  end
  -- the weapons: three across, two where a third of the page is too narrow for a weapon's name
  L.weapW = floor((W - 2 * gap) / 3)
  L.per = 3
  if L.weapW < sz(150) then L.per, L.weapW = 2, L.colW end
  return L
end

--- Draws the sheet in c (a custom row's container), y down it, W wide. cards: { [inventory slot] = a card };
--- opts.wear: the item ids your character wears over what you have on (nil: as you stand); opts.bare: over nothing (a
--- set: only its pieces show, an empty slot bare); opts.tabardBox: with bare, a tick box under your character for
--- keeping your tabard on; opts.weapons: { [16|17|18] = item id } your character holds (a slot not named: the one you
--- wear, unless bare), in hand, the ranged one or put away as the arrows under them say (both pages, the user's ask of
--- 2026-12-05); opts.icons: a sheet too narrow for the cards' words beside your character has the slots as
--- icons (Current Gear and Gear Sets; elsewhere the two columns of cards meet). Returns where it ends.
function RG.GearSheetDraw(K, c, cards, y, W, opts)
  local sz = K.sz
  -- (no 3D model while a loading screen is up or just after: the character is drawn again once the world is back)
  local box = not (RG.WorldLoading and RG.WorldLoading()) and modelBox(c) or nil
  local L = GS.layout(K, W, box ~= nil, opts and opts.icons)
  local vgap = max(5, sz(7))
  -- paint every card at its width, and find the tallest words
  local seats, textH, i = {}, 0, 0
  local function add(inv, x, row, width, mirror, weapon)
    local d = cards[inv]
    if not d then return end
    i = i + 1
    local b = card(c, i)
    if L.icons then paintIcon(b, d) else textH = max(textH, paint(K, b, d, width)) end
    seats[#seats + 1] = { b = b, x = x, row = row, width = width, mirror = mirror, weapon = weapon }
  end
  for j, inv in ipairs(GS.LEFT) do add(inv, 0, j - 1, L.colW, false) end
  for j, inv in ipairs(GS.RIGHT) do add(inv, L.rightX, j - 1, L.colW, true) end
  for j, inv in ipairs(GS.WEAPONS) do add(inv, L.weapX + ((j - 1) % L.per) * (L.weapW + L.gap), floor((j - 1) / L.per), L.weapW, false, true) end
  for j = i + 1, #c.items do c.items[j]:Hide() end
  local h = L.icons and L.colW or heightFor(K, textH)
  local sideH = #GS.LEFT * (h + vgap) - vgap
  local wy = y + sideH + sz(13)
  for _, s in ipairs(seats) do
    local sy = (s.weapon and wy or y) + s.row * (h + vgap)
    if L.icons then seatIcon(K, s.b, s.x, sy, h) else seat(K, s.b, s.x, sy, s.width, h, s.mirror) end
  end
  -- your character
  if box then
    if L.midW then
      P().box(box, MODEL_BG, MODEL_EDGE)
      box.rgOwner = c
      box:SetFrameLevel(c:GetFrameLevel() + 1)
      box:SetSize(L.midW, sideH); box:ClearAllPoints(); box:SetPoint("TOPLEFT", c, "TOPLEFT", L.midX, -y)
      box:Show()
      -- the weapons it holds: the page's, or (as you stand) those you wear
      local bare = opts and opts.bare
      local weap = {}
      for _, inv in ipairs(GS.WEAPONS) do
        local id = opts and opts.weapons and opts.weapons[inv]
        if id == nil and not bare then id = wornId(inv) end
        weap[inv] = id
      end
      local m = box.m
      m.rgRanged, m.rgOffHand = rangedName(weap[18]), weap[17] and true or nil
      -- a strip under your character: the weapons' arrows, and on a set the tabard's tick box; side by side, or one
      -- over the other where they don't fit
      local rowH = max(18, sz(24))
      local tb = (bare and opts.tabardBox) and tabardBox(box, sz, rowH) or nil
      if not tb and box.tab then box.tab:Hide() end
      local cy = weaponsBox(box, sz, rowH)
      local gapS, pad = sz(14), sz(6)
      local stripH = 0
      if tb and cy and tb:GetWidth() + gapS + cy:GetWidth() > L.midW - 2 * pad then
        stripH = 2 * rowH
        tb:ClearAllPoints(); tb:SetPoint("BOTTOM", box, "BOTTOM", 0, 1 + rowH)
        cy:ClearAllPoints(); cy:SetPoint("BOTTOM", box, "BOTTOM", 0, 1)
      elseif tb or cy then
        stripH = rowH
        local tw = (tb and tb:GetWidth() or 0) + ((tb and cy) and gapS or 0) + (cy and cy:GetWidth() or 0)
        local x = floor((L.midW - tw) / 2)
        if tb then tb:ClearAllPoints(); tb:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", x, 1); x = x + tb:GetWidth() + gapS end
        if cy then cy:ClearAllPoints(); cy:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", x, 1) end
      end
      m:ClearAllPoints(); m:SetPoint("TOPLEFT", 1, -1); m:SetPoint("BOTTOMRIGHT", -1, 1 + stripH)
      dress(box, opts and opts.wear, weap, L.midW, sideH - stripH, bare, tb and tabardLink() or nil)
    else box:Hide() end
  end
  return wy + ceil(#GS.WEAPONS / L.per) * (h + vgap) - vgap
end

-- ---------------------------------------------------------------------------
-- Loading screens: the 3D character is let go as one starts (zoning into a dungeon or anywhere else) and drawn again
-- once the world is back. It was kept loaded while hidden (SetKeepModelOnHide) through every loading screen, which is
-- the one thing Waypath+ held in the game's model system across a zone change; the step card's model has been let go
-- of the same way since 1.68. The page is drawn again a few seconds after you're back.
-- ---------------------------------------------------------------------------
do
  local away = CreateFrame("Frame")
  for _, e in ipairs({ "PLAYER_LEAVING_WORLD", "LOADING_SCREEN_ENABLED" }) do pcall(away.RegisterEvent, away, e) end
  away:SetScript("OnEvent", function()
    local box = GS.box
    if not box then return end
    pcall(function()
      local m = box.m
      if m then
        if m.SetKeepModelOnHide then m:SetKeepModelOnHide(false) end
        m:SetScript("OnUpdate", nil)
        if m.ClearModel then m:ClearModel() end
      end
      box.key, box.look, box.pending = nil, nil, nil
      box:Hide()
    end)
    GS.letGo = true
  end)
  local back = CreateFrame("Frame")
  back:RegisterEvent("PLAYER_ENTERING_WORLD")
  back:SetScript("OnEvent", function()
    if not (GS.letGo and C_Timer and C_Timer.After) then return end
    GS.letGo = nil
    -- (RG.WorldLoading stays true for 5 seconds after the screen)
    C_Timer.After(6, function()
      local m = GS.box and GS.box.m
      if m and m.SetKeepModelOnHide then pcall(m.SetKeepModelOnHide, m, true) end
      if RG.RefreshUIQuiet then pcall(RG.RefreshUIQuiet) end
    end)
  end)
end
