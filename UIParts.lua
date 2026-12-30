local _, RG = ...
-- Pieces the main window's pages are built from, beyond its rows: a row of filter chips, a grid of picture cards (with
-- an edit mode) and a zone map with numbered pins. Each fills one row of the page's list; UI.lua hands
-- them its row (RG.UIKit). Also what the pages remember: hidden cards and the order you put cards in.

local WHITE = "Interface\\Buttons\\WHITE8X8"
local MEDIA = "Interface\\AddOns\\Waypath\\Media\\"
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min

local function kit() return RG.UIKit end
local function sz(n) return kit().sz(n) end
local function face(fs, size, head) if head and RG.UIFontHead then RG.UIFontHead(fs, size) else RG.UIFont(fs, size) end end
local function box(f, bg, edge)
  if not f.rgBoxed then
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
    f.rgBoxed = true
  end
  f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1); f:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4] or 1)
end
local function tip(self)
  if not self.tip then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show()
end
local function tipOff() GameTooltip:Hide() end

-- ---------------------------------------------------------------------------
-- What is remembered
-- ---------------------------------------------------------------------------
local function bucket(name, kind)
  RG.db[name] = RG.db[name] or {}
  RG.db[name][kind] = RG.db[name][kind] or {}
  return RG.db[name][kind]
end
function RG.IsHiddenCard(kind, key) local h = RG.db and RG.db.hiddenCards; return h and h[kind] and h[kind][key] and true or false end
function RG.ToggleHiddenCard(kind, key) local b = bucket("hiddenCards", kind); b[key] = not b[key] or nil end
function RG.ResetCards(kind)
  if RG.db.hiddenCards then RG.db.hiddenCards[kind] = nil end
  if RG.db.cardOrder then RG.db.cardOrder[kind] = nil end
end
--- A grid's cards in the order you've put them (the ones you haven't moved keep their own order, after them), and,
--- outside edit mode, without the ones you've hidden. Each card needs a key.
function RG.ArrangeCards(kind, cards, editing)
  local order = RG.db.cardOrder and RG.db.cardOrder[kind]
  local rank = {}
  for i, k in ipairs(order or {}) do rank[k] = i end
  local list = {}
  for i, c in ipairs(cards) do
    if editing or not RG.IsHiddenCard(kind, c.key) then list[#list + 1] = { c = c, at = rank[c.key] or (10000 + i) } end
  end
  table.sort(list, function(a, b) return a.at < b.at end)
  local out = {}
  for i, e in ipairs(list) do out[i] = e.c end
  return out
end
--- Move a card to another card's place in a grid (`shown` is the grid as it's arranged now): the cards between the
--- two move up by one, as when you drag a card onto another.
function RG.MoveCardTo(kind, shown, key, onto)
  local order, from, to = {}, nil, nil
  for i, c in ipairs(shown) do
    order[i] = c.key
    if c.key == key then from = i elseif c.key == onto then to = i end
  end
  if not (from and to) then return end
  table.remove(order, from); table.insert(order, to, key)
  RG.db.cardOrder = RG.db.cardOrder or {}
  RG.db.cardOrder[kind] = order
end

-- ---------------------------------------------------------------------------
-- A place's picture: its loading screen (dungeons and raids), else the card game's picture of it
-- ---------------------------------------------------------------------------
-- names that share another picture: a dungeon's wings, zones with no picture of their own, card sets that aren't places, holidays
local ART_AS = {
  ["Excavation Site"] = "Excavation Site: Wetlands",
  ["Scarlet Monastery Graveyard"] = "Scarlet Monastery", ["Scarlet Monastery Library"] = "Scarlet Monastery",
  ["Scarlet Monastery Armory"] = "Scarlet Monastery", ["Scarlet Monastery Cathedral"] = "Scarlet Monastery",
  ["Dire Maul East"] = "Dire Maul", ["Dire Maul North"] = "Dire Maul", ["Dire Maul West"] = "Dire Maul",
  ["Lower Blackrock Spire"] = "Blackrock Spire", ["Upper Blackrock Spire"] = "Blackrock Spire",
  ["Stratholme Living"] = "Stratholme", ["Stratholme Undead"] = "Stratholme",
  ["Scarlet Enclave"] = "Tyr's Hand",   -- (the raid announced for later: the Scarlet town it stands by, until it has a picture)
  ["Mount Hyjal"] = "Hyjal Summit", ["Alterac Valley"] = "Dun Baldar", ["Riverglades"] = "Farholde Keep", ["Shen'dralas"] = "Forlorn Gardens", ["Zephras Isle"] = "Valanaar",
  ["Darkspear Islands"] = "Durotar",   -- (WoW Forever's island zone off Kalimdor: the Darkspear trolls' home coast, as for the Echo Isles)
  -- the card game's other sets
  ["Beast bosses"] = "Wailing Caverns", ["Beast rares"] = "Razorfen Kraul", ["Demon bosses"] = "Ragefire Chasm", ["Demon rares"] = "Dire Maul",
  ["Dragonkin bosses"] = "Onyxia's Lair", ["Dragonkin rares"] = "The Temple of Atal'Hakkar", ["Elemental bosses"] = "Blackrock Depths",
  ["Elemental rares"] = "Maraudon", ["Giant rares"] = "Uldaman", ["Humanoid bosses"] = "The Deadmines", ["Humanoid rares"] = "The Stockade",
  ["Undead bosses"] = "Scholomance", ["Undead rares"] = "Stratholme", ["Legendary items"] = "Blackrock Spire",
  ["Epic items, item level 70s"] = "Zul'Farrak", ["Epic items, item level 80s"] = "Gnomeregan", ["Epic items, item level 90s"] = "Razorfen Downs",
  ["Mythic"] = "The Hall of Thanes", ["Other NPCs"] = "Shadowfang Keep", ["All zones"] = "City of Dalaran", ["World bosses"] = "Onyxia's Lair",
  ["Lunar Festival"] = "Moonglade", ["Love is in the Air"] = "Stormwind City", ["Children's Week"] = "Goldshire",
  ["Midsummer Fire Festival"] = "Westfall", ["Hallow's End"] = "Tirisfal Glades", ["Feast of Winter Veil"] = "Winterspring",
}
local SCREEN_SHAPE = (4 / 3) * 0.98 / 0.56        -- the picture on a loading screen, between the logo and the bar
local WIDE_SHAPE = (16 / 9) / 0.664               -- the newer wide ones: clear above and below the picture
local PAINT_SHAPE = 120 / 84
--- name -> texture, left, right, top, bottom (the whole picture and nothing around it), its width : height
function RG.PlaceArt(name)
  if not name then return nil end
  if RG.RoadSetArt and RG.ARCADE_ROAD_SHOW[name] then return RG.RoadSetArt(name) end   -- (one of the road sets: ArcadeRoad.lua)
  -- (a route entry for two zones at once, "Western & Eastern Plaguelands", takes the first one's picture)
  if not (RG.ARCADE_PLACE and RG.ARCADE_PLACE[name]) then
    local first, second = name:match("^(.-) & %a+ (.+)$")
    if first then name = first .. " " .. second end
  end
  name = ART_AS[name] or name
  local s = RG.ARCADE_PLACE_FILE and RG.ARCADE_PLACE_FILE[name]
  if s then
    if s[2] == 1 then return s[1], 0, 1, 0.168, 0.832, WIDE_SHAPE end
    return s[1], 0.01, 0.99, 0.235, 0.795, SCREEN_SHAPE
  end
  local e = RG.ARCADE_PLACE and RG.ARCADE_PLACE[name]
  if e then
    local file, l, r, t, b = RG.PlaceCell(name)
    return file, l, r, t, b, PAINT_SHAPE
  end
end

local function gradient(tex, orient, a, b)
  tex:SetColorTexture(1, 1, 1, 1)
  if tex.SetGradient and CreateColor then tex:SetGradient(orient, CreateColor(a[1], a[2], a[3], a[4]), CreateColor(b[1], b[2], b[3], b[4]))
  elseif tex.SetGradientAlpha then tex:SetGradientAlpha(orient, a[1], a[2], a[3], a[4], b[1], b[2], b[3], b[4]) end
end
--- Puts a picture on a card of w x h without stretching it. A picture at least as wide as the card fills it (a little
--- off each side); a narrower one is shown whole against the card's right edge and fades into the card's colour
--- (`fade`, a texture) where the words are.
function RG.DrawCardArt(tex, fade, art, w, h, tint, dim)
  if not (art and art[1]) then tex:Hide(); fade:Hide() return false end
  local l, r, t, b, ratio = art[2] or 0, art[3] or 1, art[4] or 0, art[5] or 1, art[6] or PAINT_SHAPE
  local shown = w
  local card = w / max(1, h)
  if ratio >= card then
    local keep = card / ratio; local mid, half = (l + r) / 2, (r - l) * keep / 2
    l, r = mid - half, mid + half
  else shown = floor(h * ratio + 0.5) end
  tex:ClearAllPoints(); tex:SetPoint("TOPRIGHT", -1, -1); tex:SetSize(shown, h)
  tex:SetTexture(art[1]); tex:SetTexCoord(l, r, t, b)
  local k = dim and 0.62 or 1
  tex:SetVertexColor(k, k, k, 1); tex:Show()
  if shown < w - 1 then
    local c = tint or { 0.14, 0.115, 0.075 }
    local fw = floor(shown * 0.4)
    fade:ClearAllPoints(); fade:SetPoint("TOPLEFT", tex, "TOPLEFT", 0, 0); fade:SetSize(fw, h)
    gradient(fade, "HORIZONTAL", { c[1], c[2], c[3], 1 }, { c[1], c[2], c[3], 0 }); fade:Show()
  else fade:Hide() end
  return true
end
--- The soft shading behind a card's words, top and bottom: the picture shows through it.
function RG.CardShade(top, bottom, h, shown)
  top:SetShown(shown); bottom:SetShown(shown)
  if not shown then return end
  top:SetHeight(floor(h * 0.46)); bottom:SetHeight(floor(h * 0.34))
  gradient(top, "VERTICAL", { 0, 0, 0, 0 }, { 0, 0, 0, 0.74 })
  gradient(bottom, "VERTICAL", { 0, 0, 0, 0.78 }, { 0, 0, 0, 0 })
end

-- ---------------------------------------------------------------------------
-- A custom row: nothing of the usual row shows, only its own container
-- ---------------------------------------------------------------------------
local function padx() return kit().padx or 0 end
-- the room a custom row has: the list's width less the margin every row keeps at each side
local function roomW() return kit().width() - 2 * padx() end
local NONE = { 0, 0, 0, 0 }
local function custom(r, key, kind)
  kit().hideAll(r)
  r.itemID, r.link, r.kind = nil, nil, kind or "custom"
  r:SetBackdrop(nil); r.hl:Hide(); kit().glow(r, false)
  r.ctl = rawget(r, "ctl") or {}
  local c = r.ctl[key]
  if not c then
    c = CreateFrame("Frame", nil, r)
    c.items = {}
    r.ctl[key] = c
  end
  c:ClearAllPoints(); c:SetPoint("TOPLEFT", r, "TOPLEFT", padx(), 0); c:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -padx(), 0)
  for _, i in ipairs(c.items) do i:Hide() end
  c:Show()
  return c
end
-- (for pages that draw their own: BisPage.lua's character sheet)
RG.UICustomRow = custom

--- A seal over a page whose list is all done: a ring with a tick, a title and a count line under it, centred (the Flight
--- Paths and Misc pages, with every one learned or finished; the user's pick, 2026-12-05). Fills the row it is given.
function RG.UISeal(r, title, sub)
  local c = custom(r, "seal", "custom")
  local T = kit().T
  if not c.ring then
    c.ring = c:CreateTexture(nil, "ARTWORK"); c.ring:SetTexture(MEDIA .. "RingThin")
    c.tick = c:CreateTexture(nil, "OVERLAY"); c.tick:SetTexture(MEDIA .. "Check")
    c.title = c:CreateFontString(nil, "OVERLAY"); c.sub = c:CreateFontString(nil, "OVERLAY")
  end
  -- (a gold ring with a gold tick, as in the mockup: the add-on's own Ring and Check shapes, tinted)
  local d = sz(36)
  c.ring:SetVertexColor(T.gold[1], T.gold[2], T.gold[3], 1)
  c.ring:SetSize(d, d); c.ring:ClearAllPoints(); c.ring:SetPoint("TOP", c, "TOP", 0, -sz(16)); c.ring:Show()
  c.tick:SetVertexColor(T.gold[1], T.gold[2], T.gold[3], 1)
  c.tick:SetSize(sz(22), sz(22)); c.tick:ClearAllPoints(); c.tick:SetPoint("CENTER", c.ring, "CENTER", 0, 0); c.tick:Show()
  RG.UIFontHead(c.title, sz(18)); c.title:SetTextColor(T.title[1], T.title[2], T.title[3], 1)
  c.title:SetWordWrap(false); c.title:SetText(title); c.title:ClearAllPoints(); c.title:SetPoint("TOP", c.ring, "BOTTOM", 0, -sz(8)); c.title:Show()
  RG.UIFont(c.sub, sz(12)); c.sub:SetTextColor(T.dim[1], T.dim[2], T.dim[3], 1)
  c.sub:SetWordWrap(false); c.sub:SetText(sub or ""); c.sub:ClearAllPoints(); c.sub:SetPoint("TOP", c.title, "BOTTOM", 0, -sz(4)); c.sub:Show()
  r.h = sz(18) + d + sz(8) + sz(22) + sz(4) + sz(14) + sz(10)
  r:Show()
end

-- ---------------------------------------------------------------------------
-- Filter chips: { { label, on = true, fn, tip }, ... }; they wrap onto more lines when they need to. Chips marked
-- side = true are a second group (Gear Sets: the spec whose set the picks are, beside the sets): they stand at the
-- right end of the last line when the room is there, and follow the others like any chip when it isn't.
-- ---------------------------------------------------------------------------
function RG.UIChips(r, chips)
  local c = custom(r, "chips", "chips")
  local T, W = kit().T, roomW()
  local h = max(22, sz(21))
  local x, y = 0, 0
  local sideFrom, sideW = nil, 0
  for i, e in ipairs(chips) do
    local b = c.items[i]
    if not b then
      b = CreateFrame("Button", nil, c, "BackdropTemplate")
      b.t = b:CreateFontString(nil, "OVERLAY"); b.t:SetPoint("CENTER", 0, 0)
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 1, 1, 0.07)
      b:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
      b:SetScript("OnEnter", tip); b:SetScript("OnLeave", tipOff)
      c.items[i] = b
    end
    if e.on and RG.UIFontSemi then RG.UIFontSemi(b.t, sz(11.5)) else face(b.t, sz(11.5)) end
    b.t:SetText(RG.TitleCase(e[1]))
    local w = ceil(b.t:GetStringWidth() or 40) + 22
    if x > 0 and x + w > W then x, y = 0, y + h + 5 end
    b:SetSize(w, h); b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", x, -y)
    box(b, e.on and T.pick or NONE, e.on and T.pick or T.line)
    local tc = e.on and T.title or T.dim
    b.t:SetTextColor(tc[1], tc[2], tc[3], 1)
    b.fn, b.tip, b.label, b.on = e.fn, e.tip, e[1], e.on and true or false
    b:Show()
    if e.side then
      sideFrom = sideFrom or { i = i, x = x, y = y }
      sideW = sideW + w + ((i > sideFrom.i) and 6 or 0)
    end
    x = x + w + 6
  end
  -- (the second group, all on the line it starts on: over to the right end of that line)
  if sideFrom and sideFrom.y == y and sideFrom.x + sideW <= W and sideFrom.x > 0 then
    local shift = W - (sideFrom.x + sideW)
    for i = sideFrom.i, #chips do
      local b = c.items[i]
      local _, _, _, bx, by = b:GetPoint(1)
      if chips[i].side and bx then b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", bx + shift, by) end
    end
  end
  r.h = y + h + 8
  c:ClearAllPoints(); c:SetPoint("TOPLEFT", r, "TOPLEFT", padx(), -8); c:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -padx(), 0)
  r:Show()
  return r
end

-- ---------------------------------------------------------------------------
-- Picture cards. card = { key, title, sub, right, tag, tagColor, art = { RG.PlaceArt(name) }, tint, fn, rightFn, tip,
--   picked, dim, packs = true (the three card packs on the picture), edit = "hide" | nil (the corner says hide or
--   show), dropFn (edit mode: the card can be dragged onto another, and this is called with that card's key),
--   subColor, sub2 (a line above sub), sub2Color }
-- ---------------------------------------------------------------------------
-- Dragging a card onto another: the card you hold comes away with the mouse (its place stays, as an empty outline),
-- and the card under the mouse gets a brass edge: yours takes its place. Letting go there calls the held card's
-- dropFn; letting go anywhere else puts it back. The list scrolls while the mouse is near its top or bottom.
-- (No bar to show which side of that card yours lands: it had to be drawn over the held card to be seen, and read as
-- a stray line through it.)
-- The card is held for as long as the mouse button is down, and that is asked of the game every frame: its own "the
-- drag stopped" also comes when the card is hidden for a moment, which every redraw of the page does, and cards were
-- dropped half a second into a drag with the button still down. For the same reason the page isn't redrawn while a
-- card is held (RG.UICardHeld; UI.lua redraws when it's let go).
local drag   -- { grid, from (the card held), over (the card under the mouse), dx, dy (where on the card you took hold), level }
local HELD = 0.86   -- the held card lets a little of what's under it show
local function cardAlpha(d) return (d.edit == "hide" and RG.IsHiddenCard(d.editKind, d.key)) and 0.45 or 1 end
local function mouse(f)
  local x, y = GetCursorPosition()
  local sc = f:GetEffectiveScale() or 1
  if sc <= 0 then sc = 1 end
  return (x or 0) / sc, (y or 0) / sc
end
local function dragOver()
  for _, it in ipairs(drag.grid.items) do
    if it ~= drag.from and it:IsShown() and it.card and it.card.dropFn and it:IsMouseOver() then return it end
  end
end
local function dragMark(over)
  local d, T = drag, kit().T
  if d.over and d.over ~= over and d.over.card then
    local e = d.over.card.picked and T.gold or T.line
    d.over:SetBackdropBorderColor(e[1], e[2], e[3], e[4] or 1)
  end
  d.over = over
  if over then over:SetBackdropBorderColor(T.gold[1], T.gold[2], T.gold[3], 1) end
end
-- the held card back in its place in the grid, as it was
local function dragHome(d)
  local b = d.from
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", d.grid, "TOPLEFT", b.homeX or 0, b.homeY or 0)
  b:SetFrameLevel(d.level)
  b:SetAlpha(b.card and cardAlpha(b.card) or 1)
  d.grid.slot:Hide()
end
--- drop: let go with the mouse (the card lands on the one under it, if there is one). quiet: no redraw afterwards
--- (the caller is about to redraw).
local function dragEnd(drop, quiet)
  local d = drag
  if not d then return end
  local over = drop and dragOver() or nil
  dragMark(nil)
  drag = nil
  d.grid:SetScript("OnUpdate", nil)
  dragHome(d)
  local card = d.from.card
  if over and card and card.dropFn then card.dropFn(over.card.key)   -- (which redraws the page)
  elseif not quiet and RG.RefreshUINow then RG.RefreshUINow() end   -- (whatever was put off while the card was held)
end
local function buttonDown() return not IsMouseButtonDown or IsMouseButtonDown("LeftButton") end
--- Is a card being dragged? UI.lua asks before it redraws the page, and puts the redraw off while one is. A drag that
--- can't go on (the window was closed under it, or the button is up) ends here, so the page is never left frozen.
function RG.UICardHeld()
  if not drag then return false end
  if not drag.grid:IsVisible() then dragEnd(false, true) return false end
  if IsMouseButtonDown and not buttonDown() then dragEnd(true, true) return false end
  return true
end
local function dragStart(b)
  if drag then dragEnd(false, true) end
  local c, T = b:GetParent(), kit().T
  if not c.slot then c.slot = CreateFrame("Frame", nil, c, "BackdropTemplate") end
  local level = b:GetFrameLevel() or 1
  -- the place it leaves: an empty outline
  c.slot:ClearAllPoints(); c.slot:SetPoint("TOPLEFT", c, "TOPLEFT", b.homeX or 0, b.homeY or 0); c.slot:SetSize(b:GetWidth(), b:GetHeight())
  box(c.slot, { 0, 0, 0, 0.25 }, T.line); c.slot:SetFrameLevel(level); c.slot:Show()
  local mx, my = mouse(b)
  drag = { grid = c, from = b, level = level, dx = mx - (b:GetLeft() or mx), dy = my - (b:GetTop() or my) }
  b:SetFrameLevel(level + 20)
  b:SetAlpha(HELD)
  GameTooltip:Hide()
  c:SetScript("OnUpdate", RG.PerfWrap("card drag", function(_, dt)
    local d = drag
    if not d then return end
    -- let go: it lands on the card under the mouse, or goes back
    if IsMouseButtonDown and not buttonDown() then dragEnd(true) return end
    local x, y = mouse(b)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x - d.dx, y - d.dy)
    if kit().dragScroll then kit().dragScroll(dt or 0) end
    local over = dragOver()
    if over ~= d.over then dragMark(over) end
  end))
end
local function newCard(c)
  local b = CreateFrame("Button", nil, c, "BackdropTemplate")
  b:RegisterForClicks("AnyUp")
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart", function(self) if self.card and self.card.dropFn then dragStart(self) end end)
  -- (the game's "drag stopped" only where it can't be asked whether the button is down: see above)
  b:SetScript("OnDragStop", function(self) if drag and drag.from == self and not IsMouseButtonDown then dragEnd(true) end end)
  b.art = b:CreateTexture(nil, "ARTWORK", nil, 0)
  b.fade = b:CreateTexture(nil, "ARTWORK", nil, 1)
  b.top = b:CreateTexture(nil, "ARTWORK", nil, 3); b.top:SetPoint("TOPLEFT", 1, -1); b.top:SetPoint("TOPRIGHT", -1, -1)
  b.bot = b:CreateTexture(nil, "ARTWORK", nil, 3); b.bot:SetPoint("BOTTOMLEFT", 1, 1); b.bot:SetPoint("BOTTOMRIGHT", -1, 1)
  b.title = b:CreateFontString(nil, "OVERLAY"); b.right = b:CreateFontString(nil, "OVERLAY")
  b.sub = b:CreateFontString(nil, "OVERLAY"); b.tag = b:CreateFontString(nil, "OVERLAY"); b.sub2 = b:CreateFontString(nil, "OVERLAY")
  for _, t in ipairs({ b.title, b.right, b.sub, b.tag, b.sub2 }) do t:SetShadowColor(0, 0, 0, 1); t:SetShadowOffset(1, -1) end
  local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 0.92, 0.65, 0.09)
  b:SetScript("OnClick", function(self, button)
    if button == "RightButton" then if self.rightFn then self.rightFn(self) end
    elseif self.fn then self.fn(self) end
  end)
  b:SetScript("OnEnter", tip); b:SetScript("OnLeave", tipOff)
  return b
end
-- the card game's three packs, standing on the right of a card
local PACKS = { "PACK", "JUMBO", "SUPER JUMBO" }
local function drawPacks(b, on, h)
  if not on then for _, t in ipairs(b.packs or {}) do t:Hide() end return end
  if not b.packs then
    b.packs = {}
    for i = 1, 3 do b.packs[i] = b:CreateTexture(nil, "ARTWORK", nil, 4) end
  end
  local ph = floor(h * 0.66); local pw = floor(ph * 2 / 3)
  for i, t in ipairs(b.packs) do
    local file, l, r, top, bot
    if RG.PackCell then file, l, r, top, bot = RG.PackCell(PACKS[i]) end
    if file then t:SetTexture(file); t:SetTexCoord(l, r, top, bot) end
    t:SetSize(pw, ph); t:ClearAllPoints()
    t:SetPoint("RIGHT", b, "RIGHT", -12 - (3 - i) * floor(pw * 0.72), i == 2 and 3 or -1)
    t:Show()
  end
end
-- a name that doesn't fit gets a little smaller before it is cut short
local function fitTitle(fs, text, width, size)
  face(fs, size, true); fs:SetWidth(0); fs:SetText(text)
  while size > 9 and (fs:GetStringWidth() or 0) > width do size = size - 0.5; face(fs, size, true) end
  fs:SetWidth(width)
end
--- height: each card's; or nil with `shape` (width : height), so the cards keep their picture's shape.
--- strip: the picture is a strip across the card's top and the words stand under it, on the card's own colour (the
--- dungeons: three across, with words that don't lie on a busy picture; the review of 2026-12-09).
--- A card's d.bar (0 to 1) draws a thin bar along its foot: how far along it is.
function RG.UICards(r, cards, cols, height, shape, strip)
  local c = custom(r, "cards")
  local T, W = kit().T, roomW()
  local gap = 10
  -- fewer columns when the cards would be too narrow to read
  while cols > 1 and (W - gap * (cols - 1)) / cols < 150 do cols = cols - 1 end
  -- (words under a strip need their lines whole: fewer across when a card's lines would be cut, at big text)
  if strip then while cols > 1 and (W - gap * (cols - 1)) / cols < sz(205) do cols = cols - 1 end end
  local w = floor((W - gap * (cols - 1)) / cols)
  local h = height or (shape and floor(w / shape + 0.5)) or sz(86)
  local artH = strip and floor(w * 0.21) or 0
  if strip then h = artH + sz(62) end
  for i, d in ipairs(cards) do
    local b = c.items[i]
    if not b then b = newCard(c); c.items[i] = b end
    local col, row = (i - 1) % cols, floor((i - 1) / cols)
    b.homeX, b.homeY = col * (w + gap), -row * (h + gap)
    -- (a card held by the mouse stays with it through a redraw: its place is kept for when it's let go)
    if not (drag and drag.from == b) then b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", b.homeX, b.homeY) end
    b:SetSize(w, h)
    local tint = d.tint or T.panel
    box(b, { tint[1], tint[2], tint[3], 1 }, d.picked and T.gold or T.line)
    -- how far along it is: a thin bar along the card's foot
    if d.bar then
      if not b.barBg then b.barBg = b:CreateTexture(nil, "ARTWORK", nil, 5); b.barFill = b:CreateTexture(nil, "ARTWORK", nil, 6) end
      b.barBg:SetColorTexture(0, 0, 0, 0.6); b.barBg:ClearAllPoints(); b.barBg:SetPoint("BOTTOMLEFT", 1, 1); b.barBg:SetPoint("BOTTOMRIGHT", -1, 1); b.barBg:SetHeight(3); b.barBg:Show()
      local fw = floor((w - 2) * max(0, min(1, d.bar)) + 0.5)
      b.barFill:SetColorTexture(T.gold[1], T.gold[2], T.gold[3], 1); b.barFill:ClearAllPoints(); b.barFill:SetPoint("BOTTOMLEFT", 1, 1); b.barFill:SetSize(max(1, fw), 3); b.barFill:SetShown(fw > 0)
    elseif b.barBg then b.barBg:Hide(); b.barFill:Hide() end
    if strip then
      -- the picture across the top, cut to the strip's shape from its middle; the words under it, three lines
      local art = d.art
      if art and art[1] then
        local l, rr, t0, b0, ratio = art[2] or 0, art[3] or 1, art[4] or 0, art[5] or 1, art[6] or PAINT_SHAPE
        local shapeNow = (w - 2) / max(1, artH)
        if ratio < shapeNow then local keep = ratio / shapeNow; local mid, half = (t0 + b0) / 2, (b0 - t0) * keep / 2; t0, b0 = mid - half, mid + half
        else local keep = shapeNow / ratio; local mid, half = (l + rr) / 2, (rr - l) * keep / 2; l, rr = mid - half, mid + half end
        b.art:ClearAllPoints(); b.art:SetPoint("TOPLEFT", 1, -1); b.art:SetSize(w - 2, artH); b.art:SetTexture(art[1]); b.art:SetTexCoord(l, rr, t0, b0)
        local kk = d.dim and 0.5 or 1
        b.art:SetVertexColor(kk, kk, kk, 1); b.art:Show()
      else b.art:Hide() end
      b.fade:Hide(); b.top:Hide(); b.bot:Hide(); drawPacks(b, false, h)
      local y0 = artH + 1 + sz(7)
      local tag = d.edit == "hide" and (RG.IsHiddenCard(d.editKind, d.key) and "show  +" or "hide  x") or nil
      face(b.right, sz(10.5)); b.right:SetText(tag or d.right or ""); b.right:ClearAllPoints(); b.right:SetPoint("TOPRIGHT", -9, -(y0 + 1))
      if tag then b.right:SetTextColor(0.62, 0.82, 1, 1) else b.right:SetTextColor(T.dim[1], T.dim[2], T.dim[3], 1) end
      b.right:Show()
      fitTitle(b.title, d.title or "", max(40, w - 18 - (b.right:GetStringWidth() or 0) - 8), sz(12.5))
      b.title:ClearAllPoints(); b.title:SetPoint("TOPLEFT", 9, -y0); b.title:SetJustifyH("LEFT"); b.title:SetWordWrap(false)
      local ttl = d.dim and T.dim or T.title
      b.title:SetTextColor(ttl[1], ttl[2], ttl[3], 1)
      face(b.sub2, sz(10.5)); b.sub2:SetText(d.sub2 or ""); b.sub2:ClearAllPoints(); b.sub2:SetPoint("TOPLEFT", 9, -(y0 + sz(18)))
      b.sub2:SetWidth(w - 18); b.sub2:SetJustifyH("LEFT"); b.sub2:SetWordWrap(false)
      local c2 = d.sub2Color or T.dim; b.sub2:SetTextColor(c2[1], c2[2], c2[3], 1); b.sub2:SetShown(d.sub2 and true or false)
      face(b.sub, sz(10.5)); b.sub:SetText(d.sub or ""); b.sub:ClearAllPoints(); b.sub:SetPoint("TOPLEFT", 9, -(y0 + sz(18) + sz(14)))
      b.sub:SetWidth(w - 18); b.sub:SetJustifyH("LEFT"); b.sub:SetWordWrap(false)
      local c1 = d.subColor or T.dim; b.sub:SetTextColor(c1[1], c1[2], c1[3], 1)
      -- (a strip has no tag: cleared with a font, or the game stops with "Font not set" on a card never drawn plain)
      face(b.tag, sz(10.5)); b.tag:SetText("")
    else
    local pictured = RG.DrawCardArt(b.art, b.fade, d.art, w - 2, h - 2, tint, d.dim)
    -- (the shading is for words over a picture; a plain card needs none)
    RG.CardShade(b.top, b.bot, h - 2, pictured)
    drawPacks(b, d.packs, h)
    local narrow = pictured and w < 200
    local big = pictured and not narrow
    face(b.right, sz(10.5)); face(b.sub, sz(10.5)); face(b.tag, sz(10.5))
    local tag = d.edit == "hide" and (RG.IsHiddenCard(d.editKind, d.key) and "show  +" or "hide  x") or d.tag
    local tc = d.edit and { 0.62, 0.82, 1 } or d.tagColor or { 0.9, 0.85, 0.72 }
    local hasRight = d.right and d.right ~= ""
    -- a narrow card, or a long name, gets the whole top line: the levels go to the bottom corner
    local size = sz(big and 13.5 or 11.5)
    local free = hasRight and (not tag or tag == "")
    local long = false
    if hasRight and not narrow then
      face(b.right, sz(10.5)); b.right:SetText(d.right)
      face(b.title, size, true); b.title:SetWidth(0); b.title:SetText(d.title or "")
      long = (b.title:GetStringWidth() or 0) > w - 26 - (b.right:GetStringWidth() or 0)
    end
    local low = long or (narrow and free)
    b.right:SetText(d.right or ""); b.right:ClearAllPoints()
    if low then b.right:SetPoint("BOTTOMRIGHT", -8, 7) else b.right:SetPoint("TOPRIGHT", -9, -8) end
    b.right:SetShown((not narrow) or (low and true) or false)
    b.right:SetTextColor(0.95, 0.9, 0.76, 1)
    local beside = (hasRight and not narrow and not low) and (b.right:GetStringWidth() + 8) or 0
    fitTitle(b.title, d.title or "", max(40, w - 18 - beside), size)
    b.title:ClearAllPoints(); b.title:SetPoint("TOPLEFT", 9, -7)
    b.title:SetJustifyH("LEFT"); b.title:SetWordWrap(false)
    local ttl = (d.picked or pictured) and T.title or (T.ink or T.title)
    b.title:SetTextColor(ttl[1], ttl[2], ttl[3], 1)
    -- (a tag stands to the left of levels that moved down to its corner)
    local aside = low and (b.right:GetStringWidth() + 9) or 0
    b.tag:SetText(tag or ""); b.tag:ClearAllPoints(); b.tag:SetPoint("BOTTOMRIGHT", -9 - aside, 7); b.tag:SetTextColor(tc[1], tc[2], tc[3], 1)
    local tagW = (tag and tag ~= "") and (b.tag:GetStringWidth() + 6) or 0
    -- (a card too narrow for its line beside the tag in its corner, big text in a small window: the tag gives way,
    -- so the two never lie over each other; the card's tooltip and its page still say it)
    if tagW > 0 and (d.sub or "") ~= "" and (w - 20 - tagW - aside) < 90 then b.tag:SetText(""); tagW = 0 end
    local corner = tagW + aside
    b.sub:SetText(d.sub or ""); b.sub:ClearAllPoints(); b.sub:SetPoint("BOTTOMLEFT", 9, 7)
    b.sub:SetWidth(max(30, w - 20 - corner)); b.sub:SetJustifyH("LEFT"); b.sub:SetWordWrap(false)
    local c1 = d.subColor or { 0.94, 0.89, 0.78 }; b.sub:SetTextColor(c1[1], c1[2], c1[3], 1)
    face(b.sub2, sz(11)); b.sub2:SetText(d.sub2 or ""); b.sub2:ClearAllPoints(); b.sub2:SetPoint("BOTTOMLEFT", b.sub, "TOPLEFT", 0, 5)
    -- (with no line under it, it stands in the corner's row: it stops short of the words there)
    b.sub2:SetWidth(max(30, w - 20 - (((d.sub or "") == "") and corner or 0))); b.sub2:SetJustifyH("LEFT"); b.sub2:SetWordWrap(false)
    local c2 = d.sub2Color or { 0.94, 0.89, 0.78 }; b.sub2:SetTextColor(c2[1], c2[2], c2[3], 1)
    b.sub2:SetShown(d.sub2 and true or false)
    -- (two lines of words want the shading a little higher)
    if d.sub2 and pictured then b.bot:SetHeight(floor((h - 2) * 0.46)) end
    end
    b.fn, b.rightFn, b.tip, b.card, b.at = d.fn, d.rightFn, d.tip, d, i
    -- (a hidden card is faint in edit mode)
    b:SetAlpha((drag and drag.from == b and HELD) or cardAlpha(d))
    b:Show()
  end
  local rowsN = max(1, ceil(#cards / cols))
  r.h = rowsN * h + (rowsN - 1) * gap
  r:Show()
  return r
end

-- ---------------------------------------------------------------------------
-- A zone's map with numbered pins. pins = { { x, y (percent), label, tip, fn, on = true (lit) }, ... }
-- ---------------------------------------------------------------------------
local function mapArt(mapID)
  if not (mapID and C_Map and C_Map.GetMapArtLayers and C_Map.GetMapArtLayerTextures) then return nil end
  local ok, layers = pcall(C_Map.GetMapArtLayers, mapID)
  local l = ok and layers and layers[1]
  if not (l and (l.layerWidth or 0) > 0 and (l.tileWidth or 0) > 0) then return nil end
  local ok2, tiles = pcall(C_Map.GetMapArtLayerTextures, mapID, 1)
  if not (ok2 and tiles and #tiles > 0) then return nil end
  return l, tiles
end
function RG.MapHasArt(mapID) return mapArt(mapID) ~= nil end
--- Draws the map into row r, `height` tall: the whole width of the map, and the band of it that holds the pins.
--- Returns false (and leaves the row alone) when this client has no picture of the map.
function RG.UIMap(r, mapID, pins, height, title)
  local l, tiles = mapArt(mapID)
  if not l then return false end
  local c = custom(r, "map")
  local W = roomW()
  local T = kit().T
  local scale = W / l.layerWidth
  local full = l.layerHeight * scale
  local h = min(height or sz(190), floor(full))
  -- the band to show: centred on the pins
  local lo, hi
  for _, p in ipairs(pins or {}) do
    local y = p.y / 100 * full
    lo = lo and min(lo, y) or y; hi = hi and max(hi, y) or y
  end
  local mid = lo and (lo + hi) / 2 or full / 2
  local top = max(0, min(full - h, mid - h / 2))
  local n = 0
  local function item(i, make)
    local f = c.items[i]
    if not f then f = make(); c.items[i] = f end
    f:Show()
    return f
  end
  local cols = ceil(l.layerWidth / l.tileWidth)
  local tw, th = l.tileWidth * scale, l.tileHeight * scale
  for i, id in ipairs(tiles) do
    local col, row = (i - 1) % cols, floor((i - 1) / cols)
    -- the part of this tile that is on the map, then the part of that inside the band
    local x0, y0 = col * tw, row * th
    local x1, y1 = min(x0 + tw, W), min(y0 + th, full)
    local a, b = max(y0, top), min(y1, top + h)
    if x1 > x0 + 0.5 and b > a + 0.5 then
      n = n + 1
      local f = item(n, function()
        local f = CreateFrame("Frame", nil, c)
        f.t = f:CreateTexture(nil, "ARTWORK"); f.t:SetAllPoints(f)
        return f
      end)
      f:SetSize(x1 - x0, b - a); f:ClearAllPoints(); f:SetPoint("TOPLEFT", c, "TOPLEFT", x0, -(a - top))
      f.t:SetTexture(id)
      f.t:SetTexCoord(0, (x1 - x0) / tw, (a - y0) / th, (b - y0) / th)
    end
  end
  -- (the frame, the name and the pins sit above the tiles)
  local over = c.over
  if not over then
    over = CreateFrame("Frame", nil, c, "BackdropTemplate"); c.over = over
    over:SetAllPoints(c)
    over:SetBackdrop({ edgeFile = WHITE, edgeSize = 1 })
    over.name = over:CreateFontString(nil, "OVERLAY"); over.name:SetPoint("TOPLEFT", 8, -7)
    over.shade = over:CreateTexture(nil, "ARTWORK"); over.shade:SetColorTexture(0.04, 0.032, 0.02, 0.8)
    over.pins = {}
  end
  over:SetFrameLevel((c:GetFrameLevel() or 1) + 4); over:Show()
  over:SetBackdropBorderColor(T.line[1], T.line[2], T.line[3], 1)
  face(over.name, sz(11.5)); over.name:SetText(title or ""); over.name:SetTextColor(0.95, 0.9, 0.8, 1)
  over.shade:ClearAllPoints(); over.shade:SetPoint("TOPLEFT", over.name, "TOPLEFT", -5, 4); over.shade:SetPoint("BOTTOMRIGHT", over.name, "BOTTOMRIGHT", 5, -4)
  over.shade:SetShown(title and true or false)
  local used = 0
  for _, p in ipairs(pins or {}) do
    local x, y = p.x / 100 * W, p.y / 100 * full - top
    if y >= 6 and y <= h - 6 then
      used = used + 1
      local b = over.pins[used]
      if not b then
        b = CreateFrame("Button", nil, over)
        b.ring = b:CreateTexture(nil, "ARTWORK"); b.ring:SetAllPoints(b); b.ring:SetTexture(MEDIA .. "Disc")
        b.dot = b:CreateTexture(nil, "ARTWORK", nil, 2); b.dot:SetPoint("TOPLEFT", 2, -2); b.dot:SetPoint("BOTTOMRIGHT", -2, 2); b.dot:SetTexture(MEDIA .. "Disc")
        b.n = b:CreateFontString(nil, "OVERLAY"); b.n:SetPoint("CENTER", 0, 0)
        b:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
        b:SetScript("OnEnter", tip); b:SetScript("OnLeave", tipOff)
        over.pins[used] = b
      end
      local size = p.on and 24 or 20
      b:SetSize(size, size); b:ClearAllPoints(); b:SetPoint("CENTER", over, "TOPLEFT", max(size / 2, min(W - size / 2, x)), -y)
      b:SetFrameLevel(over:GetFrameLevel() + (p.on and 3 or 1))
      b.ring:SetVertexColor(p.on and 1 or 0.86, p.on and 0.92 or 0.69, p.on and 0.6 or 0.36, 1)
      b.dot:SetVertexColor(p.on and 0.5 or 0.09, p.on and 0.36 or 0.075, p.on and 0.08 or 0.05, 1)
      face(b.n, sz(10.5)); b.n:SetText(tostring(p.label or used)); b.n:SetTextColor(1, 0.92, 0.65, 1)
      b.fn, b.tip, b.pin = p.fn, p.tip, p
      b:Show()
    end
  end
  for i = used + 1, #over.pins do over.pins[i]:Hide() end
  r.h = h
  r:Show()
  return true
end

-- ---------------------------------------------------------------------------
-- A table's line: cells in columns. cols = { { w = share of the width, right = true }, ... }; cells = their text.
-- opt = { head = true (the column names), picked, fn, rightFn, itemID, link, icon (before the first cell), tip }
-- ---------------------------------------------------------------------------
function RG.UITable(r, cols, cells, opt)
  opt = opt or {}
  local c = custom(r, "table", "table")
  local T, W = kit().T, roomW()
  local b = c.items[1]
  if not b then
    b = CreateFrame("Button", nil, c, "BackdropTemplate")
    b:RegisterForClicks("AnyUp")
    b.cells = {}
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetPoint("TOPLEFT", 0, -1); b.hl:SetPoint("BOTTOMRIGHT", 0, 0); b.hl:SetColorTexture(1, 1, 1, 0.05)
    b.rule = b:CreateTexture(nil, "BORDER"); b.rule:SetHeight(1); b.rule:SetPoint("TOPLEFT", 0, 0); b.rule:SetPoint("TOPRIGHT", 0, 0)
    b:SetScript("OnClick", function(self, button)
      if button == "RightButton" then if self.rightFn then self.rightFn(self) end return end
      local link = self.link or (self.itemID and RG.ItemInfo and select(2, RG.ItemInfo(self.itemID)))
      if link and IsModifiedClick then
        local insert = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
        if IsModifiedClick("CHATLINK") and insert then insert(link) return end
        if IsModifiedClick("DRESSUP") and DressUpItemLink then DressUpItemLink(link) return end
      end
      if self.fn then self.fn(self) end
    end)
    b:SetScript("OnEnter", function(self)
      if self.tip then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show()
      elseif self.link or self.itemID then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.link then GameTooltip:SetHyperlink(self.link) else GameTooltip:SetItemByID(self.itemID) end
        GameTooltip:Show()
      end
    end)
    b:SetScript("OnLeave", tipOff)
    c.items[1] = b
  end
  local h = opt.head and sz(22) or sz(30)
  b:SetSize(W, h); b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
  box(b, opt.picked and T.pick or NONE, NONE)
  b.rule:SetColorTexture(T.line[1], T.line[2], T.line[3], 1); b.rule:SetShown(not opt.head and not opt.picked)
  b.hl:SetShown(not opt.head)
  b:EnableMouse(not opt.head)
  local total = 0
  for _, col in ipairs(cols) do total = total + col.w end
  local x = 0
  for i, col in ipairs(cols) do
    local fs = b.cells[i]
    if not fs then fs = b:CreateFontString(nil, "OVERLAY"); b.cells[i] = fs end
    local cw = floor(W * col.w / total)
    local lead = (i == 1 and opt.icon) and (h - 8 + 8) or 0
    if opt.head and RG.UIFontLabel then RG.UIFontLabel(fs, sz(9.5)) else face(fs, sz(12)) end
    fs:SetText(opt.head and tostring(cells[i] or ""):upper() or tostring(cells[i] or ""))
    local tc = opt.head and (T.mute or T.dim) or T.text
    fs:SetTextColor(tc[1], tc[2], tc[3], 1)
    fs:SetJustifyH(col.right and "RIGHT" or "LEFT"); fs:SetWordWrap(false)
    fs:ClearAllPoints(); fs:SetPoint("LEFT", b, "LEFT", x + (i == 1 and 0 or 8) + lead, 0); fs:SetWidth(max(10, cw - 16 - lead))
    fs:Show()
    x = x + cw
  end
  for i = #cols + 1, #b.cells do b.cells[i]:Hide() end
  if opt.icon then
    b.icon:SetSize(h - 8, h - 8); b.icon:ClearAllPoints(); b.icon:SetPoint("LEFT", b, "LEFT", 0, 0)
    b.icon:SetTexture(opt.icon); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93); b.icon:Show()
  else b.icon:Hide() end
  b.fn, b.rightFn, b.tip, b.itemID, b.link = opt.fn, opt.rightFn, opt.tip, opt.itemID, opt.link
  b.line = { cells = cells, picked = opt.picked, head = opt.head }
  b:Show()
  r.h = h
  r:Show()
  return r
end

-- ---------------------------------------------------------------------------
-- An entry: a line of a list with a picture, a name (and a small boxed word after it), a quieter line under it, and at
-- the right a figure with a quieter line under that. One line tall or two. A profession's route (a step each), the
-- crafts you can make. Only the picture shows an item's tooltip; the line shows its own tip.
-- e = { icon, quality (the picture's edge), itemID, title, tag, sub, right, sub2, picked, dim, fn, rightFn, tip, h }
-- ---------------------------------------------------------------------------
function RG.UIEntry(r, e)
  local c = custom(r, "entry", "entry")
  local T, W = kit().T, roomW()
  local b = c.items[1]
  if not b then
    b = CreateFrame("Button", nil, c, "BackdropTemplate")
    b:RegisterForClicks("AnyUp")
    b.bar = b:CreateTexture(nil, "ARTWORK"); b.bar:SetWidth(2); b.bar:SetPoint("TOPLEFT", 0, 0); b.bar:SetPoint("BOTTOMLEFT", 0, 0)
    b.rule = b:CreateTexture(nil, "BORDER"); b.rule:SetHeight(1); b.rule:SetPoint("TOPLEFT", 0, 0); b.rule:SetPoint("TOPRIGHT", 0, 0)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetPoint("TOPLEFT", 0, -1); b.hl:SetPoint("BOTTOMRIGHT", 0, 0); b.hl:SetColorTexture(1, 1, 1, 0.05)
    b.edge = b:CreateTexture(nil, "ARTWORK")
    b.icon = b:CreateTexture(nil, "OVERLAY"); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.t, b.s = b:CreateFontString(nil, "OVERLAY"), b:CreateFontString(nil, "OVERLAY")
    b.rt, b.rs = b:CreateFontString(nil, "OVERLAY"), b:CreateFontString(nil, "OVERLAY")
    for _, fs in ipairs({ b.t, b.s }) do fs:SetJustifyH("LEFT"); fs:SetWordWrap(false) end
    for _, fs in ipairs({ b.rt, b.rs }) do fs:SetJustifyH("RIGHT"); fs:SetWordWrap(false) end
    b.tag = CreateFrame("Frame", nil, b, "BackdropTemplate")
    b.tag.t = b.tag:CreateFontString(nil, "OVERLAY"); b.tag.t:SetPoint("CENTER", 0, 0)
    b.iconHit = CreateFrame("Button", nil, b); b.iconHit:SetAllPoints(b.edge); b.iconHit:RegisterForClicks("AnyUp")
    b.iconHit:SetScript("OnEnter", function(self)
      local row = self:GetParent()
      if row.LockHighlight then row:LockHighlight() end
      if not row.itemID then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if not pcall(GameTooltip.SetItemByID, GameTooltip, row.itemID) then GameTooltip:SetText("Item " .. tostring(row.itemID)) end
      GameTooltip:Show()
    end)
    b.iconHit:SetScript("OnLeave", function(self) local row = self:GetParent(); if row.UnlockHighlight then row:UnlockHighlight() end; GameTooltip:Hide() end)
    b.iconHit:SetScript("OnClick", function(self, button) local row = self:GetParent(); local fn = row:GetScript("OnClick"); if fn then fn(row, button) end end)
    b:SetScript("OnClick", function(self, button)
      if button == "RightButton" then if self.rightFn then self.rightFn(self) end return end
      local link = self.itemID and RG.ItemInfo and select(2, RG.ItemInfo(self.itemID))
      if link and IsModifiedClick then
        local insert = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
        if IsModifiedClick("CHATLINK") and insert then insert(link) return end
        if IsModifiedClick("DRESSUP") and DressUpItemLink then DressUpItemLink(link) return end
      end
      if self.fn then self.fn(self) end
    end)
    b:SetScript("OnEnter", tip); b:SetScript("OnLeave", tipOff)
    c.items[1] = b
  end
  local two = (e.sub and e.sub ~= "") or (e.sub2 and e.sub2 ~= "")
  local h = e.h and sz(e.h) or (two and sz(48) or sz(32))
  b:SetSize(W, h); b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
  box(b, e.picked and T.pick or NONE, NONE)
  b.bar:SetColorTexture(T.gold[1], T.gold[2], T.gold[3], 1); b.bar:SetShown(e.picked and true or false)
  b.rule:SetColorTexture(T.line[1], T.line[2], T.line[3], 1); b.rule:SetShown(not e.picked)
  local x = 10
  if e.icon then
    local isz = two and sz(32) or sz(22)
    local qc = e.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[e.quality]
    b.edge:SetSize(isz + 2, isz + 2); b.edge:ClearAllPoints(); b.edge:SetPoint("LEFT", b, "LEFT", x, 0)
    if qc then b.edge:SetColorTexture(qc.r, qc.g, qc.b, 0.9) else b.edge:SetColorTexture(T.edge[1], T.edge[2], T.edge[3], 1) end
    b.icon:SetSize(isz, isz); b.icon:ClearAllPoints(); b.icon:SetPoint("CENTER", b.edge, "CENTER", 0, 0); b.icon:SetTexture(e.icon)
    if b.icon.SetDesaturated then b.icon:SetDesaturated(e.dim and true or false) end
    b.edge:Show(); b.icon:Show(); b.iconHit:SetShown(e.itemID and true or false)
    x = x + isz + 2 + 10
  else b.edge:Hide(); b.icon:Hide(); b.iconHit:Hide() end
  -- the right: a figure, and a quieter line under it
  local rpad = 10
  if RG.UIFontSemi then RG.UIFontSemi(b.rt, sz(12.5)) else face(b.rt, sz(12.5)) end
  b.rt:SetText(e.right or ""); b.rt:SetTextColor(T.text[1], T.text[2], T.text[3], 1)
  face(b.rs, sz(10.5)); b.rs:SetText(e.sub2 or ""); b.rs:SetTextColor(T.dim[1], T.dim[2], T.dim[3], 1)
  -- (what each line keeps clear at its right: the figure beside the name, the quieter line beside the one under it;
  -- on a line of its own height they share one line, and the wider counts)
  local rw1 = (e.right and e.right ~= "") and (ceil(b.rt:GetStringWidth() or 0) + 14) or 0
  local rw2 = (e.sub2 and e.sub2 ~= "") and (ceil(b.rs:GetStringWidth() or 0) + 14) or 0
  if not two then rw1 = max(rw1, rw2); rw2 = rw1 end
  local hasRs = e.sub2 and e.sub2 ~= ""
  b.rt:ClearAllPoints(); b.rs:ClearAllPoints()
  if two and hasRs then
    b.rt:SetPoint("BOTTOMRIGHT", b, "RIGHT", -rpad, 1); b.rs:SetPoint("TOPRIGHT", b, "RIGHT", -rpad, -4); b.rs:Show()
  else
    b.rt:SetPoint("RIGHT", b, "RIGHT", -rpad, 0); b.rs:Hide()
  end
  -- the name, the boxed word after it, and the line under them
  local tw = max(40, W - x - rw1 - rpad)
  if RG.UIFontSemi then RG.UIFontSemi(b.t, sz(12.5)) else face(b.t, sz(12.5)) end
  b.t:SetWidth(0); b.t:SetText(e.title or "")
  local tc = e.dim and T.dim or T.ink; b.t:SetTextColor(tc[1], tc[2], tc[3], 1)
  local tagW = 0
  if e.tag and e.tag ~= "" then
    face(b.tag.t, sz(9.5)); b.tag.t:SetText(e.tag); b.tag.t:SetTextColor(0.88, 0.66, 0.31, 1)
    tagW = ceil(b.tag.t:GetStringWidth() or 30) + 12
    box(b.tag, NONE, { 0.55, 0.42, 0.18, 1 })
    b.tag:SetSize(tagW, sz(15))
  end
  local nameW = min(ceil(b.t:GetStringWidth() or 40) + 2, tw - (tagW > 0 and (tagW + 10) or 0))
  b.t:SetWidth(max(20, nameW))
  local hasSub = e.sub and e.sub ~= ""
  b.t:ClearAllPoints()
  if two and hasSub then b.t:SetPoint("BOTTOMLEFT", b, "LEFT", x, 1) else b.t:SetPoint("LEFT", b, "LEFT", x, 0) end
  if tagW > 0 then b.tag:ClearAllPoints(); b.tag:SetPoint("LEFT", b.t, "RIGHT", 10, 0); b.tag:Show() else b.tag:Hide() end
  face(b.s, sz(11)); b.s:SetText(e.sub or ""); b.s:SetTextColor(T.dim[1], T.dim[2], T.dim[3], 1)
  b.s:SetWidth(max(40, W - x - rw2 - rpad)); b.s:ClearAllPoints(); b.s:SetPoint("TOPLEFT", b, "LEFT", x, -4); b.s:SetShown(hasSub and true or false)
  b.fn, b.rightFn, b.tip, b.itemID = e.fn, e.rightFn, e.tip, e.itemID
  b.line = e
  b.hl:SetShown((e.fn or e.tip) and true or false)
  b:EnableMouse(true)
  b:Show()
  r.h = h
  r:Show()
  return b
end

-- ---------------------------------------------------------------------------
-- Tiles side by side: a name, words that wrap under it, and a line at the foot (a profession's camp pieces). As many
-- across as fit (three in a wide list); the tiles of a line are as tall as its tallest.
-- list = { { title, text, foot, dim, tip, fn }, ... }
-- ---------------------------------------------------------------------------
function RG.UITiles(r, list, across)
  local c = custom(r, "tiles", "tiles")
  local T, W = kit().T, roomW()
  local cols = across or 3
  if W < sz(560) then cols = min(cols, 2) end
  if W < sz(330) then cols = 1 end
  local gap, pad = 10, 12
  local tw = floor((W - gap * (cols - 1)) / cols)
  local y, rowH = 0, 0
  local tiles = {}
  for i, e in ipairs(list) do
    local b = c.items[i]
    if not b then
      b = CreateFrame("Button", nil, c, "BackdropTemplate")
      b.t, b.s, b.f = b:CreateFontString(nil, "OVERLAY"), b:CreateFontString(nil, "OVERLAY"), b:CreateFontString(nil, "OVERLAY")
      for _, fs in ipairs({ b.t, b.s, b.f }) do fs:SetJustifyH("LEFT"); fs:SetJustifyV("TOP") end
      b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetPoint("TOPLEFT", 1, -1); b.hl:SetPoint("BOTTOMRIGHT", -1, 1); b.hl:SetColorTexture(1, 1, 1, 0.04)
      b:SetScript("OnClick", function(self) if self.fn then self.fn(self) end end)
      b:SetScript("OnEnter", tip); b:SetScript("OnLeave", tipOff)
      c.items[i] = b
    end
    box(b, T.box or T.small, T.boxEdge or T.line)
    local inner = tw - 2 * pad
    face(b.t, sz(13.5), true); b.t:SetText(e.title or "")
    local tc = e.dim and T.dim or T.title; b.t:SetTextColor(tc[1], tc[2], tc[3], 1)
    local h1 = ceil(kit().fitText(b.t, inner))
    face(b.s, sz(11)); b.s:SetText(e.text or ""); b.s:SetTextColor(T.dim[1], T.dim[2], T.dim[3], 1)
    local h2 = (e.text and e.text ~= "") and ceil(kit().fitText(b.s, inner)) or 0
    face(b.f, sz(11)); b.f:SetText(e.foot or ""); b.f:SetTextColor(T.text[1], T.text[2], T.text[3], 1)
    local h3 = (e.foot and e.foot ~= "") and ceil(kit().fitText(b.f, inner)) or 0
    b.t:ClearAllPoints(); b.t:SetPoint("TOPLEFT", pad, -pad)
    b.s:ClearAllPoints(); b.s:SetPoint("TOPLEFT", pad, -(pad + h1 + 6)); b.s:SetShown(h2 > 0)
    b.f:ClearAllPoints(); b.f:SetPoint("BOTTOMLEFT", pad, pad - 2); b.f:SetShown(h3 > 0)
    b.need = pad + h1 + (h2 > 0 and (6 + h2) or 0) + (h3 > 0 and (10 + h3) or 0) + pad
    b.fn, b.tip, b.line = e.fn, e.tip, e
    tiles[i] = b
  end
  for i, b in ipairs(tiles) do
    local col = (i - 1) % cols
    if col == 0 then
      y = y + (i > 1 and (rowH + gap) or 0)
      rowH = 0
      for j = i, min(#tiles, i + cols - 1) do rowH = max(rowH, tiles[j].need) end
    end
    b:SetSize(tw, rowH); b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", col * (tw + gap), -y)
    b:Show()
  end
  r.h = y + rowH
  r:Show()
  return r
end

-- ---------------------------------------------------------------------------
-- A plain bar: how far along something is, its number at the left and the end's at the right, and a tick where each
-- stretch of the way ends (a profession's route to 300). ticks = { value, ... }
-- ---------------------------------------------------------------------------
function RG.UIProgress(r, value, maxV, ticks, left, right)
  local c = custom(r, "progress", "progress")
  local T, W = kit().T, roomW()
  if not c.bg then
    c.bg = c:CreateTexture(nil, "BACKGROUND"); c.fill = c:CreateTexture(nil, "ARTWORK")
    c.l, c.r = c:CreateFontString(nil, "OVERLAY"), c:CreateFontString(nil, "OVERLAY")
    c.ticks = {}
  end
  local h = sz(26)
  face(c.l, sz(10.5)); c.l:SetText(left or ""); c.l:SetTextColor(T.title[1], T.title[2], T.title[3], 1)
  face(c.r, sz(10.5)); c.r:SetText(right or ""); c.r:SetTextColor(T.mute[1], T.mute[2], T.mute[3], 1)
  local lw = (left and left ~= "") and (ceil(c.l:GetStringWidth() or 0) + 10) or 0
  local rw = (right and right ~= "") and (ceil(c.r:GetStringWidth() or 0) + 10) or 0
  c.l:ClearAllPoints(); c.l:SetPoint("LEFT", c, "LEFT", 0, 0); c.l:Show()
  c.r:ClearAllPoints(); c.r:SetPoint("RIGHT", c, "RIGHT", 0, 0); c.r:Show()
  local bw = max(20, W - lw - rw)
  local bh = max(3, sz(5))
  local frac = max(0, min(1, (value or 0) / max(1, maxV or 1)))
  c.bg:SetColorTexture(T.line[1], T.line[2], T.line[3], 1); c.bg:SetSize(bw, bh); c.bg:ClearAllPoints(); c.bg:SetPoint("LEFT", c, "LEFT", lw, 0); c.bg:Show()
  c.fill:SetColorTexture(T.gold[1], T.gold[2], T.gold[3], 1); c.fill:SetSize(max(1, floor(bw * frac)), bh); c.fill:ClearAllPoints(); c.fill:SetPoint("LEFT", c, "LEFT", lw, 0); c.fill:Show()
  local used = 0
  for _, v in ipairs(ticks or {}) do
    if v > (value or 0) and v < (maxV or 1) then
      used = used + 1
      local t = c.ticks[used]
      if not t then t = c:CreateTexture(nil, "OVERLAY"); c.ticks[used] = t end
      t:SetColorTexture(T.edge[1], T.edge[2], T.edge[3], 1); t:SetSize(1, bh + 6)
      t:ClearAllPoints(); t:SetPoint("CENTER", c, "LEFT", lw + floor(bw * v / maxV), 0); t:Show()
    end
  end
  for i = used + 1, #c.ticks do c.ticks[i]:Hide() end
  r.h = h
  r:Show()
  return r
end

-- ---------------------------------------------------------------------------
-- One-time bubbles: what's new, pointed at once (dismissed for good, per account)
-- ---------------------------------------------------------------------------
--- Show the bubble `key` at a point (as SetPoint takes it), unless it has been dismissed. Returns the bubble.
function RG.UIBubble(parent, key, text, point, anchor, relPoint, x, y)
  if not (RG.db and anchor) then return nil end
  RG.db.seenTips = RG.db.seenTips or {}
  parent.bubbles = parent.bubbles or {}
  local b = parent.bubbles[key]
  if RG.db.seenTips[key] then if b then b:Hide() end return nil end
  -- one at a time: the next waits until this one is dismissed
  for k, o in pairs(parent.bubbles) do if k ~= key and o:IsShown() then return nil end end
  if not b then
    b = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    b:SetFrameStrata("DIALOG"); b:EnableMouse(true)
    local T = kit().T
    box(b, { T.pick[1], T.pick[2], T.pick[3], 0.99 }, T.gold)
    b.head = b:CreateFontString(nil, "OVERLAY"); face(b.head, 13, true); b.head:SetPoint("TOPLEFT", 12, -10); b.head:SetText("New"); b.head:SetTextColor(T.title[1], T.title[2], T.title[3], 1)
    b.t = b:CreateFontString(nil, "OVERLAY"); face(b.t, 12.5); b.t:SetPoint("TOPLEFT", b.head, "BOTTOMLEFT", 0, -5); b.t:SetWidth(256); b.t:SetJustifyH("LEFT"); b.t:SetTextColor(0.93, 0.89, 0.8, 1)
    b.ok = CreateFrame("Button", nil, b, "BackdropTemplate"); b.ok:SetSize(70, 22); b.ok:SetPoint("BOTTOMRIGHT", -10, 9)
    box(b.ok, { T.gold[1], T.gold[2], T.gold[3], 1 }, T.gold)
    b.ok.t = b.ok:CreateFontString(nil, "OVERLAY"); face(b.ok.t, 12, true); b.ok.t:SetPoint("CENTER", 0, 0); b.ok.t:SetText("Got it"); b.ok.t:SetTextColor(0.102, 0.078, 0.031, 1)
    b.ok:SetScript("OnClick", function() RG.db.seenTips[key] = true; b:Hide(); if RG.RefreshUI then RG.RefreshUI() end end)
    parent.bubbles[key] = b
  end
  b.t:SetText(text)
  b:SetSize(280, ceil((b.t:GetStringHeight() or 28) + 72))
  b:ClearAllPoints(); b:SetPoint(point, anchor, relPoint, x, y)
  b:Show()
  return b
end

-- ---------------------------------------------------------------------------
-- Say when something unlocks: the Onyxia chain, once per character, at the level it can be started
-- ---------------------------------------------------------------------------
function RG.CheckUnlocks(level)
  if not (RG.db and RG.AttunementPlan and RG.Toast) then return false end
  if RG.db.toldOnyxia then return false end
  local alliance = (RG.PLAYER_FACTION or (UnitFactionGroup and UnitFactionGroup("player"))) == "Alliance"
  level = level or (UnitLevel and UnitLevel("player")) or 1
  if level < (alliance and 48 or 55) then return false end
  local pl = RG.AttunementPlan()
  if pl.complete or pl.doneN > 0 then RG.db.toldOnyxia = true return false end   -- (already on it: nothing to announce)
  RG.db.toldOnyxia = true
  RG.Toast("Onyxia attunement", "You can start the chain now" .. (pl.next and (": " .. pl.next.name .. ".") or "."), RG.LOGO, "Open",
    function() if RG.ShowTab then RG.ShowTab("raidprep") end end, 20)
  return true
end
do
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_LEVEL_UP"); f:RegisterEvent("PLAYER_ENTERING_WORLD")
  f:SetScript("OnEvent", function(_, event, a1)
    local lvl = event == "PLAYER_LEVEL_UP" and tonumber(a1) or nil
    -- (a moment later, and never under a loading screen: the quest log and the saved settings are ready by then)
    if C_Timer and C_Timer.After then
      C_Timer.After(8, function()
        local function go() if not (RG.CardsOnly and RG.CardsOnly()) then pcall(RG.CheckUnlocks, lvl) end end
        if RG.WhenWorldReady then RG.WhenWorldReady(go) else go() end
      end)
    end
  end)
end
