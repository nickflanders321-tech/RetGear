local _, RG = ...
-- The card window's picture cards: a page of places (sets, dungeon, raid and holiday packs) as pictures in a grid,
-- two across and three down, in place of the long lists. The Sets page (Arcade.lua) and the Shop's aisles (ArcadeShop.lua) hand it
-- what to show.

local X0, PW, COLS, GAP = 34, 722, 2, 10
local floor = math.floor
local grids = {}

local function U() return RG.ArcadeUI end

local function newCard(parent, u)
  local c = CreateFrame("Button", nil, parent, "BackdropTemplate")
  c:SetBackdrop({ bgFile = u.WHITE, edgeFile = u.WHITE, edgeSize = 1 })
  c.art = c:CreateTexture(nil, "ARTWORK", nil, 0)
  c.fade = c:CreateTexture(nil, "ARTWORK", nil, 1)
  c.top = c:CreateTexture(nil, "ARTWORK", nil, 3); c.top:SetPoint("TOPLEFT", 1, -1); c.top:SetPoint("TOPRIGHT", -1, -1)
  c.bot = c:CreateTexture(nil, "ARTWORK", nil, 3); c.bot:SetPoint("BOTTOMLEFT", 1, 1); c.bot:SetPoint("BOTTOMRIGHT", -1, 1)
  c.title = u.fs(c, "head", 14); c.title:SetPoint("TOPLEFT", 10, -9); c.title:SetPoint("TOPRIGHT", -10, -9); c.title:SetJustifyH("LEFT"); c.title:SetWordWrap(false)
  c.sub = u.fs(c, "body", 11.5); c.sub:SetPoint("TOPLEFT", 10, -29); c.sub:SetPoint("TOPRIGHT", -10, -29); c.sub:SetJustifyH("LEFT"); c.sub:SetWordWrap(false); c.sub:SetTextColor(0.94, 0.89, 0.78)
  c.status = u.fs(c, "body", 11); c.status:SetPoint("BOTTOMLEFT", 10, 12); c.status:SetJustifyH("LEFT"); c.status:SetWordWrap(false)
  c.barBg = c:CreateTexture(nil, "OVERLAY"); c.barBg:SetPoint("BOTTOMLEFT", 8, 4); c.barBg:SetPoint("BOTTOMRIGHT", -8, 4); c.barBg:SetHeight(3); c.barBg:SetColorTexture(1, 1, 1, 0.14)
  c.fill = c:CreateTexture(nil, "OVERLAY", nil, 1); c.fill:SetPoint("BOTTOMLEFT", 8, 4); c.fill:SetHeight(3)
  c.btn = u.gbtn(c, "", 96, 22, function() local e = c.entry; if e and e.button and e.button.enabled and e.button.fn then e.button.fn() end end)
  c.btn:SetPoint("BOTTOMRIGHT", -6, 5)
  for _, t in ipairs({ c.title, c.sub, c.status }) do t:SetShadowColor(0, 0, 0, 1); t:SetShadowOffset(1, -1) end
  -- a pack standing at the card's left (the Shop): its front, on a soft shadow
  c.pshade = c:CreateTexture(nil, "ARTWORK", nil, 4); c.pshade:SetTexture("Interface\\AddOns\\Waypath\\Media\\Arcade\\Soft"); c.pshade:SetVertexColor(0, 0, 0, 0.7); c.pshade:Hide()
  c.pack = c:CreateTexture(nil, "ARTWORK", nil, 5); c.pack:Hide()
  local hl = c:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 0.92, 0.65, 0.09)
  c:SetScript("OnClick", function(self) local e = self.entry; if e and e.fn then e.fn() end end)
  c:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(1, 0.84, 0.45, 1); local e = self.entry; if e and e.enter then e.enter(self) end end)
  c:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(0.42, 0.33, 0.17, 1); GameTooltip:Hide() end)
  return c
end

--- Show a page of cards on the card window. list = { { title, sub, status, color, art (a place's name), pack (a place whose pack stands on it), tint,
--- progress (0..1), barColor, dim, fn, enter, button = { label, enabled, fn } }, ... }; y: the top, under the page's heading.
function RG.ArcadeGrid(frame, key, list, y, h)
  local u = U()
  local g = grids[key]
  if not g then
    g = CreateFrame("Frame", nil, frame); g:SetFrameLevel((frame:GetFrameLevel() or 1) + 6)
    g.cards = {}
    grids[key] = g
  end
  local w = floor((PW - GAP * (COLS - 1)) / COLS)
  g:ClearAllPoints(); g:SetPoint("TOPLEFT", frame, "TOPLEFT", X0, y); g:SetSize(PW, h * 3 + GAP * 2)
  for i, e in ipairs(list) do
    local c = g.cards[i]
    if not c then c = newCard(g, u); g.cards[i] = c end
    local col, row = (i - 1) % COLS, floor((i - 1) / COLS)
    c:SetSize(w, h); c:ClearAllPoints(); c:SetPoint("TOPLEFT", g, "TOPLEFT", col * (w + GAP), -row * (h + GAP))
    local t = e.tint or { 0.13, 0.105, 0.07 }
    c:SetBackdropColor(t[1], t[2], t[3], 1); c:SetBackdropBorderColor(0.42, 0.33, 0.17, 1)
    local art = e.art and RG.PlaceArt and { RG.PlaceArt(e.art) }
    local pictured = RG.DrawCardArt(c.art, c.fade, art, w - 2, h - 2, t, e.dim)
    RG.CardShade(c.top, c.bot, h - 2, pictured)
    -- (a pack at the left: the words start beside it)
    local x, pf, pl, pr, pt, pb = 10, nil, nil, nil, nil, nil
    if e.pack and RG.PackCell then pf, pl, pr, pt, pb = RG.PackCell(e.pack) end
    c.pack:SetShown(pf and true or false); c.pshade:SetShown(pf and true or false)
    if pf then
      local ph = h - 12; local pw = ph * 2 / 3
      c.pack:SetTexture(pf); c.pack:SetTexCoord(pl, pr, pt, pb); c.pack:SetSize(pw, ph); c.pack:ClearAllPoints(); c.pack:SetPoint("LEFT", c, "LEFT", 7, 0)
      c.pack:SetVertexColor(e.dim and 0.55 or 1, e.dim and 0.55 or 1, e.dim and 0.6 or 1, 1)
      c.pshade:SetSize(pw * 1.5, ph * 1.15); c.pshade:ClearAllPoints(); c.pshade:SetPoint("CENTER", c.pack, "CENTER", 3, -2)
      x = math.floor(pw + 17)
    end
    c.title:SetPoint("TOPLEFT", x, -9); c.sub:SetPoint("TOPLEFT", x, -29); c.status:SetPoint("BOTTOMLEFT", x, e.button and pf and 34 or 12)
    c.title:SetText(e.title or ""); c.title:SetTextColor(1, 0.92, 0.68)
    c.sub:SetText(e.sub or "")
    c.status:SetText(e.status or ""); local sc = e.color or { 0.86, 0.81, 0.7 }; c.status:SetTextColor(sc[1], sc[2], sc[3])
    local btn = e.button
    c.btn:SetShown(btn and true or false)
    if btn then c.btn:SetText(btn.label or ""); c.btn:SetEnabled(btn.enabled and true or false) end
    c.status:SetPoint("RIGHT", c, "RIGHT", btn and not pf and -106 or -8, 0)
    -- (a long name or line a little smaller rather than cut short: ArcadeFit.lua)
    if RG.ArcadeFitLine then
      RG.ArcadeFitLine(c.title, w - 10 - x, 14, 9, "head")
      RG.ArcadeFitLine(c.sub, w - 10 - x, 11.5, 8)
      RG.ArcadeFitLine(c.status, w - x - (btn and not pf and 106 or 8), 11, 8)
    end
    c.barBg:SetShown(e.progress ~= nil); c.fill:SetShown(e.progress ~= nil)
    if e.progress then
      local bc = e.barColor or { 0.91, 0.77, 0.42 }
      c.fill:SetColorTexture(bc[1], bc[2], bc[3], 1); c.fill:SetWidth(math.max(1, (w - 16) * math.min(1, e.progress)))
    end
    c.entry = e
    c:Show()
  end
  for i = #list + 1, #g.cards do g.cards[i]:Hide() end
  g:Show()
  return g
end
function RG.ArcadeGridHide(key) if key then if grids[key] then grids[key]:Hide() end else for _, g in pairs(grids) do g:Hide() end end end

-- every redraw of the card window starts with no grid: the page being drawn shows its own
RG.ArcadeViewHooks = RG.ArcadeViewHooks or {}
table.insert(RG.ArcadeViewHooks, 1, function() RG.ArcadeGridHide() end)
