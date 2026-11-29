local _, RG = ...
-- The card window in the main window's look: a slim top bar (name, coins), a banner with the page's name, its totals and
-- the tabs; and on the Collection a pane beside the cards that reads the card you point at or pick, so looking at one
-- doesn't open a second window. Arcade.lua draws the pages; this file only arranges them.

local WHITE = "Interface\\Buttons\\WHITE8X8"
local floor, max = math.floor, math.max
local PER, PANE_W = 15, 176           -- the Collection: five cards across, three down, beside the pane
local COLS_PANE, STEP_PANE, X0_PANE = 5, 110, 34

local function U() return RG.ArcadeUI end
local TITLES = { cards = "Collection", album = "Album", sets = "Sets", shop = "Pack shop", today = "Today", feats = "Feats", trade = "Trade", stats = "Ledger" }
local KINDS = { "Item", "NPC", "Place", "Raider" }
local PRINTS = { "Common", "Rare", "Holo", "Full art", "Gilded" }

-- ---------------------------------------------------------------------------
-- The header
-- ---------------------------------------------------------------------------
local function dress(f)
  if rawget(f, "look") then return f.look end
  local u = U()
  local L = {}
  f.look = L
  -- the old centred plate, its tagline and rule make way
  for _, r in ipairs({ f:GetRegions() }) do
    local tex = r.GetTexture and r:GetTexture()
    if type(tex) == "string" then
      local p = { r:GetPoint(1) }
      if tex:find("Plate", 1, true) or (tex:find("Rule", 1, true) and p[1] == "TOP") then r:Hide() end
    end
  end
  f.tagline:Hide()
  f.title:ClearAllPoints(); f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 28, -22); f.title:SetText("CARDS")
  u.setfont(f.title, "title", 20)
  -- coins and free packs, on the right of the top bar
  f.coins:ClearAllPoints(); f.coins:SetPoint("TOPRIGHT", f, "TOPRIGHT", -62, -24)
  f.coinIcon:ClearAllPoints(); f.coinIcon:SetPoint("RIGHT", f.coins, "LEFT", -6, 0)
  f.free:ClearAllPoints(); f.free:SetPoint("RIGHT", f.coinIcon, "LEFT", -14, 0)
  local bn = CreateFrame("Frame", nil, f, "BackdropTemplate"); L.banner = bn
  bn:SetFrameLevel(u.lv(f) + 1)
  bn:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -52); bn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -52); bn:SetHeight(102)
  bn:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
  bn:SetBackdropColor(0.17, 0.12, 0.075, 0.96); bn:SetBackdropBorderColor(0.5, 0.41, 0.24, 0.8)
  L.name = u.fs(bn, "title", 16); L.name:SetPoint("TOPLEFT", 14, -10); L.name:SetTextColor(u.GOLDC[1], u.GOLDC[2], u.GOLDC[3])
  -- the totals line (the Album writes a set's stages here), under the page's name
  f.sub:SetParent(bn)
  f.sub:ClearAllPoints(); f.sub:SetPoint("TOPLEFT", bn, "TOPLEFT", 14, -32); f.sub:SetWidth(f:GetWidth() - 64)
  f.sub:SetJustifyH("LEFT"); f.sub:SetSpacing(2); u.setfont(f.sub, "body", 12.5)
  -- (a size smaller, so the longest tab's name stays inside the banner)
  for _, t in pairs(f.modes) do t:SetFrameLevel(u.lv(f) + 4); u.setfont(t.label, "head", 12) end
  -- progress, on the banner's title line: the whole collection's, or the Album's set
  local bar = CreateFrame("Frame", nil, bn); L.bar = bar
  bar:SetSize(200, 8); bar:SetPoint("TOPRIGHT", bn, "TOPRIGHT", -14, -15)
  bar.bg = bar:CreateTexture(nil, "ARTWORK"); bar.bg:SetAllPoints(bar); bar.bg:SetColorTexture(1, 0.9, 0.7, 0.12)
  bar.fill = bar:CreateTexture(nil, "OVERLAY"); bar.fill:SetPoint("TOPLEFT", 0, 0); bar.fill:SetPoint("BOTTOMLEFT", 0, 0); bar.fill:SetColorTexture(0.95, 0.78, 0.29, 1)
  bar.text = u.fs(bar, "head", 11); bar.text:SetPoint("RIGHT", bar, "LEFT", -8, 0); bar.text:SetTextColor(0.9, 0.84, 0.68)
  return L
end

local function progress(L, view)
  local u = U()
  local a = u.store()
  local have, total
  if view.mode == "cards" and a then
    local _, own, all = RG.ArcadeStats()
    have, total = own, all
  elseif view.mode == "album" and a then
    local sets = u.getSets()
    local st
    for _, x in ipairs(sets) do if x.name == view.album then st = x end end
    st = st or sets[1]
    if st and #st.cards > 0 then
      have, total = 0, #st.cards
      for _, c in ipairs(st.cards) do if u.owned(a, c.id) > 0 then have = have + 1 end end
    end
  end
  if not (have and total and total > 0) then L.bar:Hide() return end
  L.bar.text:SetText(have .. " / " .. total)
  L.bar.fill:SetWidth(max(1, 200 * math.min(1, have / total))); L.bar.fill:SetShown(have > 0)
  L.bar:Show()
end

-- ---------------------------------------------------------------------------
-- The Collection's pane
-- ---------------------------------------------------------------------------
local function arenaLine(c)
  local B = RG.Battle
  if not (B and B.defs) then return nil end
  local d = B.defs[c.key or c.name] or (B.derive and B.derive(c))
  if not d then return nil end
  local body = d.type == "minion" and (d.atk .. "/" .. d.hp .. " minion") or (d.type == "weapon" and (d.atk .. "/" .. d.dur .. " weapon") or "spell")
  return "In the Arena: " .. d.cost .. " mana " .. body
end

local function buildPane(f)
  local u = U()
  local p = CreateFrame("Frame", nil, f, "BackdropTemplate"); f.pane = p
  p:SetFrameLevel(u.lv(f) + 2)
  p:SetPoint("TOPRIGHT", f, "TOPRIGHT", -24, -196); p:SetSize(PANE_W, 446)
  p:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
  p:SetBackdropColor(0.07, 0.055, 0.032, 0.96); p:SetBackdropBorderColor(0.5, 0.41, 0.24, 0.75)
  p.card = u.makeCard(p, 138); p.card:SetPoint("TOP", p, "TOP", 0, -10); p.card:SetFrameLevel(u.lv(p) + 2)
  p.card.noTip = true; p.card.hover = false; p.card:EnableMouse(false)
  local function line(font, size, y, h)
    local t = u.fs(p, font, size); t:SetPoint("TOP", p, "TOP", 0, y); t:SetWidth(PANE_W - 16); t:SetHeight(h)
    t:SetJustifyH("CENTER"); t:SetJustifyV("TOP"); t:SetWordWrap(true)
    return t
  end
  p.name = line("title", 13, -212, 36)
  p.kind = line("head", 10.5, -250, 14); p.kind:SetTextColor(0.825, 0.737, 0.56)
  p.arena = line("body", 11.5, -268, 28); p.arena:SetTextColor(0.9, 0.86, 0.74)
  p.owned = line("body", 11.5, -300, 44); p.owned:SetTextColor(0.833, 0.743, 0.565)
  p.view = u.gbtn(p, "View large", PANE_W - 20, 28, function() if p.data then RG.ArcadeOpenDetail(p.data) end end, true)
  p.view:SetPoint("BOTTOM", p, "BOTTOM", 0, 40)
  p.pin = u.gbtn(p, "Pin to showcase", PANE_W - 20, 24, function()
    local c = p.data
    if not c then return end
    local on = RG.ArcadePin(c); RG.ArcadeMsg(c.name .. (on and " added to your showcase." or " removed from your showcase."))
    RG.ArcadeRefresh(true)
  end)
  p.pin:SetPoint("BOTTOM", p, "BOTTOM", 0, 10)
  return p
end

local function show(f, c)
  local u = U()
  local p = f.pane
  if not p then return end
  if not c then p:Hide() return end
  local a = u.store()
  local have = u.owned(a, c.id)
  p.data = c
  u.paint(p.card, c, have > 0 and u.bestFinish(a, c.id) or 1, have)
  local tier = u.TIER[c.tier]
  u.setfont(p.name, "title", 13); p.name:SetText(c.name); p.name:SetTextColor(tier[3][1], tier[3][2], tier[3][3])
  if RG.ArcadeFitBox then RG.ArcadeFitBox(p.name, 36) end
  p.kind:SetText((KINDS[c.kind] or "Card") .. "  ·  " .. tier[1])
  p.arena:SetText(arenaLine(c) or "")
  local slot = a.cards[c.key or c.name] or {}
  local bits = {}
  for k = 1, 5 do if (slot[k] or 0) > 0 then bits[#bits + 1] = PRINTS[k] .. " " .. slot[k] end end
  p.owned:SetText(have > 0 and ("You have: " .. table.concat(bits, ", ")) or "Not in your collection yet. View it large to craft one.")
  p.pin:SetEnabled(have > 0)
  local pinned = false
  for _, key in ipairs(a.showcase or {}) do if key == (c.key or c.name) then pinned = true end end
  p.pin:SetText(pinned and "Unpin from showcase" or "Pin to showcase")
  p:Show()
end

local function picked(f)
  local sel = RG.ArcadeView.sel
  local first
  for _, cell in ipairs(f.cells) do
    if cell:IsShown() and cell.card then
      first = first or cell.card
      if sel == (cell.card.key or cell.card.name) then return cell.card end
    end
  end
  return first
end

--- Called once the Collection's cards are drawn: the pane reads the picked card (the first on the page, to begin with).
function RG.ArcadeCardsPane(f)
  local c = picked(f)
  if c then RG.ArcadeView.sel = c.key or c.name end
  for _, cell in ipairs(f.cells) do
    local on = cell:IsShown() and cell.card == c
    if on and not rawget(cell, "pick") then
      -- a gold rim just outside the picked card
      cell.pick = CreateFrame("Frame", nil, cell, "BackdropTemplate"); cell.pick:SetFrameLevel(U().lv(cell) + 40)
      cell.pick:SetPoint("TOPLEFT", -3, 3); cell.pick:SetPoint("BOTTOMRIGHT", 3, -3)
      cell.pick:SetBackdrop({ edgeFile = WHITE, edgeSize = 2 }); cell.pick:SetBackdropBorderColor(1, 0.85, 0.42, 1)
    end
    if rawget(cell, "pick") then cell.pick:SetShown(on) end
  end
  show(f, c)
end

--- A click on a card in the Collection: the first picks it into the pane (true: nothing else to do); a click on the
--- picked card goes on to open it large.
function RG.ArcadePaneSelect(c)
  local v = RG.ArcadeView
  local f = _G.WaypathArcade
  if v.mode ~= "cards" or not (f and f.pane) then return false end
  local key = c.key or c.name
  if v.sel == key then return false end
  v.sel = key
  RG.ArcadeCardsPane(f)
  return true
end

local function hover(f)
  if rawget(f, "paneHover") then return end
  f.paneHover = true
  for _, cell in ipairs(f.cells) do
    cell:HookScript("OnEnter", function(self)
      if RG.ArcadeView.mode ~= "cards" or not self.card then return end
      if f.insp then f.insp:Hide() end   -- (the pane is the closer look; a graded copy still shows its case beside it)
      show(f, self.card)
    end)
    cell:HookScript("OnLeave", function() if RG.ArcadeView.mode == "cards" then show(f, picked(f)) end end)
  end
end

--- How many cards a Collection page holds.
function RG.ArcadeCardsPer() return PER end

local function place(f, paned)
  local COLS = #f.cells / 3
  for i, cell in ipairs(f.cells) do
    if not rawget(cell, "gridX") then cell.gridX, cell.gridY = cell.homeX, cell.homeY end
    local x, y = cell.gridX, cell.gridY
    if paned then
      if i <= PER then x, y = X0_PANE + ((i - 1) % COLS_PANE) * STEP_PANE, cell.gridY - (floor((i - 1) / COLS_PANE) - floor((i - 1) / COLS)) * 150 end
    end
    cell.homeX, cell.homeY = x, y
    cell:ClearAllPoints(); cell:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
  end
end

-- ---------------------------------------------------------------------------
-- The Album: a missing item says who drops it, where Waypath+'s gear lists know
-- ---------------------------------------------------------------------------
local sources
local function sourceOf(c)
  if c.kind ~= 1 or not c.ref then return nil end
  if not sources then
    sources = {}
    for _, list in ipairs({ RG.GUIDE or {} }) do
      for _, g in ipairs(list) do if g.id and g.src and g.src ~= "" then sources[g.id] = sources[g.id] or g.src end end
    end
  end
  local g = RG.GuideByID and RG.GuideByID[c.ref]
  local s = (g and g.src) or sources[c.ref]
  return s and (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) or nil
end
function RG.ArcadeAlbumSource(cell, c, hidden)
  local s = (not hidden) and sourceOf(c) or nil
  if not s then if rawget(cell, "albSrc") then cell.albSrc:Hide() end return end
  local u = U()
  if not rawget(cell, "albSrc") then
    cell.albSrc = u.fs(cell.albTag, "body", 9); cell.albSrc:SetJustifyH("CENTER"); cell.albSrc:SetJustifyV("TOP")
    cell.albSrc:SetShadowColor(0, 0, 0, 1); cell.albSrc:SetShadowOffset(1, -1); cell.albSrc:SetWordWrap(true)
    if cell.albSrc.SetMaxLines then cell.albSrc:SetMaxLines(3) end
  end
  local w = cell:GetWidth()
  cell.albSrc:SetWidth(w - 6); cell.albSrc:SetHeight(32)
  cell.albSrc:ClearAllPoints(); cell.albSrc:SetPoint("TOP", cell.albTag, "TOP", 0, -140 * w / 256)
  cell.albSrc:SetText(s); cell.albSrc:SetTextColor(0.86, 0.9, 1); cell.albSrc:Show()
end

-- ---------------------------------------------------------------------------
-- Trade: your cards on the left, the offer being made on the right
-- ---------------------------------------------------------------------------
local function buildTrade(f)
  local u = U()
  local p = CreateFrame("Frame", nil, f, "BackdropTemplate"); f.tradePane = p
  p:SetFrameLevel(u.lv(f) + 2); p:SetSize(224, 290)
  p:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
  p:SetBackdropColor(0.07, 0.055, 0.032, 0.96); p:SetBackdropBorderColor(0.5, 0.41, 0.24, 0.75)
  p.head = u.fs(p, "title", 14); p.head:SetPoint("TOP", 0, -12); p.head:SetTextColor(u.GOLDC[1], u.GOLDC[2], u.GOLDC[3])
  local function block(y, h)
    local t = u.fs(p, "body", 12); t:SetPoint("TOPLEFT", 14, y); t:SetWidth(196); t:SetHeight(h)
    t:SetJustifyH("LEFT"); t:SetJustifyV("TOP"); t:SetWordWrap(true); t:SetSpacing(2)
    return t
  end
  p.give = block(-36, 56); p.get = block(-96, 56); p.warn = block(-156, 46)
  p.go = u.gbtn(p, "Offer to group", 196, 30, function() if p.act then p.act() end end, true)
  p.go:SetPoint("BOTTOM", 0, 42)
  p.look = u.gbtn(p, "View the card", 196, 24, function() if p.card then RG.ArcadeOpenDetail(p.card) end end)
  p.look:SetPoint("BOTTOM", 0, 12)
  return p
end
--- e = { c = card, f = print, n = copies } picked in the list (or nil); incoming = an offer waiting for your answer
function RG.ArcadeTradePane(f, y, e, incoming, act)
  local p = f.tradePane or buildTrade(f)
  p:ClearAllPoints(); p:SetPoint("TOPRIGHT", f, "TOPRIGHT", -40, -y)
  p:SetHeight(math.max(278, math.min(296, 648 - y)))   -- (above the page arrows)
  p.head:SetText(incoming and "Your answer" or "Your offer")
  local gold = "|cffffd36b"
  p.card, p.act = e and e.c, e and act or nil
  if e then
    p.give:SetText(gold .. "You give|r\n" .. e.c.name .. "\n" .. RG.ArcadePullLabel(e.c.tier, e.f, e.c))
    p.warn:SetText(e.n >= 2 and ("You keep " .. (e.n - 1) .. " more of this print.") or "|cffffb08aThis is your only copy of this print: it leaves your collection.|r")
  else
    p.give:SetText(gold .. "You give|r\nPick a card in the list.")
    p.warn:SetText("")
  end
  p.get:SetText(gold .. "You get|r\n" .. (incoming and ((incoming.from or "Someone") .. "'s " .. tostring(incoming.key)) or "Whatever someone in your group answers with."))
  p.go:SetText(incoming and "Answer with this card" or "Offer to group")
  p.go:SetEnabled(e ~= nil); p.look:SetEnabled(e ~= nil)
  p:Show()
end

RG.ArcadeViewHooks = RG.ArcadeViewHooks or {}
table.insert(RG.ArcadeViewHooks, function(view, ctx)
  local f = ctx.frame
  local L = dress(f)
  L.name:SetText(TITLES[view.mode] or "Cards")
  progress(L, view)
  local paned = view.mode == "cards"
  if paned and not f.pane then buildPane(f) end
  place(f, paned)
  hover(f)
  if f.pane and not paned then f.pane:Hide() end
  if f.tradePane then f.tradePane:Hide() end
  if not paned then for _, cell in ipairs(f.cells) do if rawget(cell, "pick") then cell.pick:Hide() end end end
end)
