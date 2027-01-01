-- Waypath+ window: one dark sheet with a rail at the left. Rows are separated by hairlines; only things you pick
-- between (cards, the route style, a segmented choice) sit in a box.
local _, RG = ...
local GOLD, GREEN, RED, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.RED, RG.COLORS.GREY
local GetItemInfo = function(...) return RG.ItemInfo(...) end   -- the game has no global GetItemInfo here; Core wraps C_Item.GetItemInfo

-- ---------------------------------------------------------------------------
-- Theme
-- ---------------------------------------------------------------------------
local T = {
  -- (dark leather and brass, like the game's own windows and like the tracker: Tracker.lua's RG.TPAL)
  bg      = { 0.071, 0.051, 0.035, 1 },   -- the sheet
  rail    = { 0.051, 0.036, 0.024, 1 },   -- the rail at the left
  side    = { 0.043, 0.031, 0.02, 1 },    -- sunk boxes (search)
  panel   = { 0.122, 0.086, 0.051, 1 },   -- a lifted block (a card, the strip over a page)
  raised  = { 0.227, 0.153, 0.086, 1 },   -- a button
  edge    = { 0.42, 0.32, 0.15, 1 },      -- the edge of a box you pick or press
  line    = { 0.227, 0.165, 0.086, 1 },   -- a hairline between rows
  gold    = RG.ACCENT,                    -- the accent (brass)
  goldDim = { 0.55, 0.45, 0.26 },
  green   = { 0.49, 0.79, 0.54 },
  red     = { 0.95, 0.38, 0.38 },
  purple  = { 0.64, 0.21, 0.93 },         -- epic purple
  blue    = { 0.0, 0.44, 0.87 },          -- rare blue
  ink     = { 0.949, 0.918, 0.847 },      -- names
  text    = { 0.85, 0.8, 0.7 },
  dim     = { 0.69, 0.62, 0.48 },
  mute    = { 0.604, 0.541, 0.416 },
  row     = { 0.122, 0.086, 0.051 },
  rowEdge = { 0.42, 0.32, 0.15 },
  small   = { 0.102, 0.071, 0.043, 1 },
  title   = { 0.96, 0.82, 0.45 },         -- gold titles
  subT    = { 0.918, 0.82, 0.623 },       -- the line under a title, a button's words
  pick    = { 0.165, 0.114, 0.063, 1 },   -- the picked row, tab or category
  box     = { 0.071, 0.051, 0.035, 1 },
  boxEdge = { 0.227, 0.165, 0.086, 1 },
  frame   = { 0.66, 0.52, 0.25, 1 },      -- the window's gold edge
}
-- A dungeon's page in the dungeon's own colours (as a dungeon journal themes each dungeon): its tiles, their edges and
-- the gold headings tinted toward the colour of its Mythic (ArcadeMythicPlus.lua). Set for that page only; every
-- redraw starts from the normal look.
do
  local KEYS = { "panel", "small", "edge", "line", "title", "pick" }
  local base = {}
  for _, k in ipairs(KEYS) do base[k] = { unpack(T[k]) } end
  function RG.UIThemeReset() for _, k in ipairs(KEYS) do T[k] = { unpack(base[k]) } end end
  function RG.UIDungeonTheme(dn)
    local st = dn and RG.ARCADE_DUNGEON_STYLE and RG.ARCADE_DUNGEON_STYLE[dn]
    local h = st and st[2]
    if not h then return end
    local function mixc(c, k, a) return { c[1] * (1 - k) + h[1] * k * 0.5, c[2] * (1 - k) + h[2] * k * 0.5, c[3] * (1 - k) + h[3] * k * 0.5, a or c[4] or 1 } end
    T.panel = mixc(base.panel, 0.24); T.small = mixc(base.small, 0.2); T.pick = mixc(base.pick, 0.24)
    T.edge = { base.edge[1] * 0.45 + h[1] * 0.38, base.edge[2] * 0.45 + h[2] * 0.38, base.edge[3] * 0.45 + h[3] * 0.38, 1 }
    T.line = { base.line[1] * 0.5 + h[1] * 0.25, base.line[2] * 0.5 + h[2] * 0.25, base.line[3] * 0.5 + h[3] * 0.25, 1 }
    T.title = { h[1] + (1 - h[1]) * 0.3, h[2] + (1 - h[2]) * 0.3, h[3] + (1 - h[3]) * 0.3 }
  end
end
local FDIR = "Interface\\AddOns\\Waypath\\Media\\Fonts\\"
local FONT_TITLE = FDIR .. "Cinzel-SemiBold.ttf"    -- the section's name
local FONT_HEAD  = FDIR .. "Cinzel-ExtraBold.ttf"   -- small labels over a group of rows (a step heavier: SemiBold was thin and hard to read at this size)
local FONT_DISP  = FDIR .. "Marcellus-Regular.ttf"  -- titles, tabs, the rail, buttons
-- (a step heavier than the design's weights: the game draws a font thinner than a browser does, so Medium here looks
-- as Regular does in the mockups, and light text on this dark ground wants the weight)
local FONT_SEMI  = FDIR .. "Inter-SemiBold.ttf"     -- a row's name
local FONT_BODY  = FDIR .. "Inter-Medium.ttf"
local FONT_NUM   = FDIR .. "Inter-Medium.ttf"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local W, H = 1120, 760
local CW = W - 56   -- the width of the list (follows the window as you resize it)
-- Text size: 1.0 = original, saved per account. A- / A+ in the header change it.
local function TS() return (RG.db and RG.db.textSize) or 1.2 end
local function sz(n) return math.floor(n * TS() + 0.5) end
local GAP = 0   -- rows touch: a hairline parts them (a row of chips or cards asks for room under it, ROW_GAP)
local ROW_GAP = { chips = 10, custom = 12, cards = 14, dquest = 5, dsubhead = 3 }
local function ROW_H() return sz(46) end
local function HEAD_H() return sz(36) end
local function SUB_H() return sz(34) end
local function BAR_H() return sz(40) end
-- the settings' controls, made further down and used by pages above them
local SET = {}
-- which function draws a page's list (kept in a table: this file is at Lua's limit of 200 locals)
local RENDER = {}

local frame, scroll, content, tabs, sectionTitle
local rows = {}
local state = { tab = "route", open = {} }
RG.UIState = state
local function saveTab() if RG.db then RG.db.lastTab = state.tab end end

-- Sections in the sidebar, each with its pages as tabs along the top. (The Group page is gone.)
local SECTIONS = {
  -- (Character, how far along you are: the user's pick of 2026-12-05, with the block over the satchel; CharPage.lua)
  -- (What Adds the Most, a tab of its own so Completion fits on one screen, and two leaderboards, Guild and Everyone:
  -- the user's picks, 2026-12-05; CharPage.lua and CharBoard.lua)
  { key = "character", label = "Character", icon = "Interface\\AddOns\\Waypath\\Media\\Icons\\Character", tabs = { "character", "chargains", "charguild", "chareveryone" } },
  -- (Raids took Raid Prep's place: a card a raid, its attunement one of its tabs; the user's pick, 2026-12-04)
  -- (the Dungeon Keys tab is the Dungeons page's panel: the user's pick, 2026-12-04)
  { key = "journey", label = "Journey", icon = "Interface\\AddOns\\Waypath\\Media\\Icons\\Journey", tabs = { "route", "dungeons", "raids", "flights", "misc" } },
  -- (Best in Slot and Tier Sets took Raid & Tier's place: the user's pick, 2026-12-03. Then, their review of
  -- 2026-12-05: What I Wear is Current Gear, with the Gear Guide in its panel and no tab of its own, and Best in Slot
  -- is Gear Sets.)
  { key = "equip",   label = "Gear",    icon = "Interface\\AddOns\\Waypath\\Media\\Icons\\Gear", tabs = { "gear", "bis", "tiers" } },
  { key = "economy", label = "Professions", icon = "Interface\\AddOns\\Waypath\\Media\\Icons\\Economy", tabs = { "prof" } },
  -- (Reputation, a section of its own: the user's pick, 2026-12-29; Reputation.lua and RepPage.lua)
  { key = "reputation", label = "Reputation", icon = "Interface\\AddOns\\Waypath\\Media\\Icons\\Reputation", tabs = { "rep", "repwrits", "repcrates" } },
  { key = "cards",   label = "Cards",   icon = "Interface\\AddOns\\Waypath\\Media\\Icons\\Cards", tabs = { "cards" } },
}
local GROUPS, PARENT = {}, {}
for _, sec in ipairs(SECTIONS) do GROUPS[sec.key] = sec.tabs; for _, t in ipairs(sec.tabs) do PARENT[t] = sec.key end end
-- old section names still work (/wp money, minimap menu entries...)
local ALIAS = { money = "economy", spec2 = "equip", group = "journey" }
-- (a tab's name: every word with its capital)
local SUBLABEL = { route = "Quests", dungeons = "Dungeons", raidprep = "Raid Prep", raids = "Raids", flights = "Flight Paths", misc = "Misc",
  gear = "Current Gear", bis = "Gear Sets", tiers = "Tier Sets", raid = "Raid & Tier",
  prof = "Professions", camp = "Camping", gold = "Gold",
  cards = "Cards", settings = "Settings", character = "Overview", chargains = "What Adds the Most", charguild = "Guild", chareveryone = "Everyone",
  rep = "All Reputations", repwrits = "Writs", repcrates = "Waylaid Crates" }
local function parentOf(tab) return PARENT[tab] or tab end
state.lastSub = {}
-- Pages that are part of another page now, or have another name: the quest plan is Questing (My Quest Log), the 2nd
-- spec's set is Current Gear's 2nd spec switch (the specs are picked in Settings, This character), the Gear Guide is
-- Current Gear's panel (a slot's upgrades, best first: the user's call of 2026-12-05), prices and gold tips
-- share the Gold page, and the keys ("attune", "keys") are the Dungeons page's panel. Fishing & cooking is Fishing and
-- Cooking on the Professions page. Their old names still open them (/wp plan, /wp fish, links from the tracker and the
-- fishing HUD, a saved last page).
local MOVED = { plan = "route", attune = "dungeons", keys = "dungeons", heal = "gear", spec = "gear", guide = "gear", ah = "prof", gold = "prof", fish = "prof", cook = "prof", mail = "prof", raid = "tiers", raidprep = "raids" }
local function landOn(tab)
  if tab == "spec" or tab == "heal" then state.gearSpec2 = true end
  -- (Raid Prep is Onyxia's Lair's Attunement tab on Raids now)
  if tab == "raidprep" then state.raidOpen, state.raidSub, state.raidPiece = "Onyxia's Lair", "attune", nil end
  if tab == "fish" or tab == "cook" then
    state.profSel, state.profOpenNone = tab == "fish" and "Fishing" or "Cooking", nil
    -- (at 300, or not learned, it's in a folded group at the bottom: open that too)
    if RG.db then RG.db.profFold = RG.db.profFold or {}; RG.db.profFold["#finished"], RG.db.profFold["#notLearned"] = false, false end
  end
  return MOVED[tab] or tab
end

-- A box with a 1 px edge, for the things you pick between or press (cards, buttons, the search). A frame RG.Round
-- painted before gets its own colour setters back (RG.Round ties the edge to the fill).
local TILE = { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 }
local TILE2 = { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 }
local function tile(f, bg, edge, thick)
  if not f.SetBackdrop then Mixin(f, BackdropTemplateMixin) end
  if rawget(f, "rgRound") then
    local mix = BackdropTemplateMixin
    f.rgRound = nil
    if mix and mix.SetBackdropColor then f.SetBackdropColor, f.SetBackdropBorderColor = mix.SetBackdropColor, mix.SetBackdropBorderColor end
  end
  if rawget(f, "rgLine") then f.rgLine:Hide() end
  f:SetBackdrop(thick and TILE2 or TILE)
  f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
  local e = edge or T.edge
  f:SetBackdropBorderColor(e[1], e[2], e[3], e[4] or 1)
end
local function backdrop(f, bg, edge) tile(f, bg, edge) end
-- the picked row: the whole row a shade lighter, with a brass bar at its left edge
local function glowOf(f)
  local g = rawget(f, "glowTex")
  if not g then
    g = f:CreateTexture(nil, "BACKGROUND"); g:SetAllPoints(f); g:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.glowTex = g
    local b = f:CreateTexture(nil, "BORDER"); b:SetPoint("TOPLEFT", 0, 0); b:SetPoint("BOTTOMLEFT", 0, 0); b:SetWidth(2); b:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.glowBar = b
  end
  return g
end
local function setGlow(f, on)
  if not on and not rawget(f, "glowTex") then return end
  local g = glowOf(f)
  g:SetShown(on and true or false); f.glowBar:SetShown(on and true or false)
  if not on then return end
  g:SetVertexColor(T.pick[1], T.pick[2], T.pick[3], 1)
  f.glowBar:SetVertexColor(T.gold[1], T.gold[2], T.gold[3], 1)
end
-- a box you pick: the picked one a shade lighter with a brass edge, the others an empty box with a hairline edge
local NONE = { 0, 0, 0, 0 }
local function pickTile(f, on)
  if on then tile(f, T.pick, { T.gold[1], T.gold[2], T.gold[3], 1 }) else tile(f, NONE, T.line) end
  if rawget(f, "glowTex") then f.glowTex:Hide(); f.glowBar:Hide() end
end
-- (not set again when it already is: a redraw sets every text's font, and a font set makes the game lay its text out
-- anew)
local function font(fs, path, size, flags)
  flags = flags or ""
  local p, s, f = fs:GetFont()
  if p == path and s == size and (f or "") == flags then return end
  if not fs:SetFont(path, size, flags) then fs:SetFont("Fonts\\ARIALN.TTF", size, flags) end
end
-- Wraps a font string to `width` and gives it room for every line. Re-setting the
-- text makes the client lay it out again at the final width, and the line count
-- from the text's one-line width backs up GetStringHeight (which can report a
-- single line for text that was laid out before it was allowed to wrap).
-- The height of a text at a width, in a font, is kept (fitMemo): a page is drawn again with mostly the same rows, and
-- measuring meant setting each row's text three or more times over. The text is still set again at the final width,
-- so the game lays it out there.
-- (Thrown away every minute, and not kept at all in the first seconds after a login or /reload: our own fonts may
-- still be loading then, and a height measured in the game's stand-in font must not stay.)
local fitMemo, fitCount, fitBorn = {}, 0, 0
local function fitText(fs, width)
  fs:SetWidth(width); fs:SetWordWrap(true)
  if fs.SetMaxLines then fs:SetMaxLines(0) end
  local txt = fs:GetText() or ""
  fs:SetText(""); fs:SetText(txt)
  local now = GetTime and GetTime() or 0
  if now - fitBorn > 60 or now < fitBorn then fitMemo, fitCount, fitBorn = {}, 0, now end
  local path, fsize = fs:GetFont()
  local key = tostring(path) .. "\1" .. tostring(fsize) .. "\1" .. width .. "\1" .. txt
  local known = fitMemo[key]
  if known then fs:SetHeight(math.max(1, known)); return known end
  local h = fs:GetStringHeight() or 0
  if txt ~= "" and fs.GetUnboundedStringWidth and width > 20 then
    -- each line of the text on its own: measured whole, a source's "Dungeon: ... \n Boss: ... \n Drop rate: ..." got
    -- the room of one long line and the game cut it short with "..." (the user's screenshot, 2026-12-04)
    local _, size = fs:GetFont()
    local lines = 0
    for seg in (txt .. "\n"):gmatch("(.-)\n") do
      fs:SetText(seg)
      local uw = fs:GetUnboundedStringWidth() or 0
      lines = lines + math.max(1, math.ceil(uw * 1.08 / width))   -- whole words need a little slack
    end
    fs:SetText(txt)
    h = math.max(h, lines * (size or 12) * 1.22)
  end
  -- (not while the font is still loading: a text measured at no height isn't kept)
  if (h > 0 or txt == "") and now > (RG.loginAt or 0) + 10 then
    if fitCount >= 4000 then fitMemo, fitCount = {}, 0 end
    fitMemo[key] = h; fitCount = fitCount + 1
  end
  fs:SetHeight(math.max(1, h))
  return h
end
local function itemIcon(id)
  local _, _, _, _, icon = (C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant)(id)
  return icon or 134400
end
-- a guide item's name from the gear data, for items whose details the game hasn't sent (or never sends)
local guideNames, guideNamesFor
function RG.GuideItemName(id)
  if guideNamesFor ~= RG.GUIDE then
    guideNames, guideNamesFor = {}, RG.GUIDE
    for _, list in ipairs({ RG.GUIDE or {}, RG.GUIDE_ALT or {} }) do
      for _, g in ipairs(list) do if g.id and g.name then guideNames[g.id] = g.name end end
    end
  end
  return guideNames[id]
end
local function itemName(id)
  local name, link, quality = RG.ItemInfo(id)
  if not name then
    RG.RequestItem(id)
    local known = RG.GuideItemName(id)
    if known then return GREY .. known .. "|r", nil, nil end
    return GREY .. "Loading item " .. id .. "...|r", nil, nil
  end
  local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
  return (c and c.hex or "|cffffffff") .. name .. "|r", link, quality
end

-- ---------------------------------------------------------------------------
-- Rows: a label over a group, an item, an indented line under it, a bar and a to-do line. Nothing is boxed: a
-- hairline parts one row from the next, and the row that matters now is a shade lighter.
-- ---------------------------------------------------------------------------
-- (a row's words and its hairline stand PADX in from the list's edges; the picked row's fill runs the whole width)
local PADX = 10
local function ruleAt(r, left)
  r.rule:ClearAllPoints(); r.rule:SetPoint("TOPLEFT", left or PADX, 0); r.rule:SetPoint("TOPRIGHT", -PADX, 0)
  r.rule:SetColorTexture(T.line[1], T.line[2], T.line[3], 1); r.rule:Show()
end
local function getRow(i)
  if rows[i] then return rows[i] end
  local r = CreateFrame("Button", nil, content, "BackdropTemplate")
  r:SetWidth(CW)
  r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetPoint("TOPLEFT", 0, -1); r.hl:SetPoint("BOTTOMRIGHT", 0, 0)
  r.hl:SetColorTexture(1, 1, 1, 0.04)
  r.rule = r:CreateTexture(nil, "BORDER"); r.rule:SetHeight(1)

  -- (kept for the pages that still set it: nothing shows it)
  r.stripe = r:CreateTexture(nil, "ARTWORK"); r.stripe:SetPoint("TOPLEFT", 0, 0); r.stripe:SetSize(1, 1)

  -- icon with a quality-colored edge
  r.iconBorder = r:CreateTexture(nil, "ARTWORK"); r.iconBorder:SetSize(32, 32); r.iconBorder:SetPoint("LEFT", PADX, 0)
  r.icon = r:CreateTexture(nil, "OVERLAY"); r.icon:SetPoint("TOPLEFT", r.iconBorder, 1, -1); r.icon:SetPoint("BOTTOMRIGHT", r.iconBorder, -1, 1)
  r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  -- the item's tooltip from its icon (on the Gear tabs the row's own hover shows none: the user's ask of 2026-12-05,
  -- "the gear popups should only occur when you hover the item, not the entire row or card"); a click is the row's
  r.iconHit = CreateFrame("Button", nil, r)
  r.iconHit:SetAllPoints(r.iconBorder)
  r.iconHit:RegisterForClicks("AnyUp")
  r.iconHit:SetScript("OnEnter", function(self)
    local row = self:GetParent()
    if not (row.itemID or row.link) then return end
    if row.LockHighlight then row:LockHighlight() end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if row.link then GameTooltip:SetHyperlink(row.link) else GameTooltip:SetItemByID(row.itemID) end
    GameTooltip:Show()
  end)
  r.iconHit:SetScript("OnLeave", function(self) local row = self:GetParent(); if row.UnlockHighlight then row:UnlockHighlight() end; GameTooltip:Hide() end)
  r.iconHit:SetScript("OnClick", function(self, btn) local row = self:GetParent(); local f = row:GetScript("OnClick"); if f then f(row, btn) end end)
  r.iconHit:Hide()

  r.title = r:CreateFontString(nil, "OVERLAY"); font(r.title, FONT_SEMI, 12)
  r.title:SetPoint("TOPLEFT", r.iconBorder, "TOPRIGHT", 10, -2); r.title:SetJustifyH("LEFT"); r.title:SetJustifyV("TOP"); r.title:SetWordWrap(false)
  r.sub = r:CreateFontString(nil, "OVERLAY"); font(r.sub, FONT_NUM, 12); r.sub:SetTextColor(unpack(T.dim))
  r.sub:SetPoint("BOTTOMLEFT", r.iconBorder, "BOTTOMRIGHT", 10, 1); r.sub:SetJustifyH("LEFT"); r.sub:SetJustifyV("TOP"); r.sub:SetWordWrap(false)

  -- what's on the right: a word on its state (top) and a quieter one under it
  r.pill = CreateFrame("Frame", nil, r, "BackdropTemplate"); r.pill:SetHeight(18); r.pill:SetPoint("TOPRIGHT", -PADX, -6)
  r.pillText = r.pill:CreateFontString(nil, "OVERLAY"); font(r.pillText, FONT_SEMI, 11); r.pillText:SetPoint("RIGHT", 0, 0)
  r.meta = r:CreateFontString(nil, "OVERLAY"); font(r.meta, FONT_NUM, 11); r.meta:SetPoint("BOTTOMRIGHT", -PADX, 6); r.meta:SetJustifyH("RIGHT")

  -- section header pieces
  r.head = r:CreateFontString(nil, "OVERLAY"); font(r.head, FONT_HEAD, 11); r.head:SetPoint("BOTTOMLEFT", PADX, 7); r.head:SetTextColor(unpack(T.gold))
  r.headLine = r:CreateTexture(nil, "ARTWORK"); r.headLine:SetHeight(1); r.headLine:SetPoint("LEFT", r.head, "RIGHT", 10, 0); r.headLine:SetPoint("RIGHT", r, "RIGHT", 0, 0)
  r.headLine:SetColorTexture(T.gold[1], T.gold[2], T.gold[3], 0.3)

  -- progress bar pieces
  local W8 = "Interface\\Buttons\\WHITE8X8"
  r.barBg = r:CreateTexture(nil, "ARTWORK"); r.barBg:SetHeight(3); r.barBg:SetPoint("BOTTOMLEFT", PADX, 9); r.barBg:SetPoint("BOTTOMRIGHT", -PADX, 9); r.barBg:SetTexture(W8); r.barBg:SetVertexColor(T.line[1], T.line[2], T.line[3], 1)
  r.barFill = r:CreateTexture(nil, "OVERLAY"); r.barFill:SetHeight(3); r.barFill:SetPoint("LEFT", r.barBg, "LEFT", 0, 0); r.barFill:SetTexture(W8)
  r.barMark = r:CreateTexture(nil, "OVERLAY"); r.barMark:SetSize(2, 9); r.barMark:SetColorTexture(1, 1, 1, 0.8)
  r.barLabel = r:CreateFontString(nil, "OVERLAY"); font(r.barLabel, FONT_SEMI, 12); r.barLabel:SetPoint("TOPLEFT", PADX, -9)
  r.barValue = r:CreateFontString(nil, "OVERLAY"); font(r.barValue, FONT_NUM, 13); r.barValue:SetPoint("TOPRIGHT", -PADX, -9)

  r:RegisterForClicks("AnyUp")
  r:SetScript("OnEnter", function(self)
    if rawget(self, "hover") then self.hover() end
    if self.tip then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show(); return end
    if not self.itemID and not self.link then return end
    -- (on the Gear tabs only the icon shows the item: Current Gear, Gear Sets, Tier Sets)
    local tab = state.tab
    if (tab == "guide" or tab == "gear" or tab == "bis" or tab == "tiers") and self.iconHit:IsShown() then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if self.link then GameTooltip:SetHyperlink(self.link) else GameTooltip:SetItemByID(self.itemID) end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self, btn)
    if btn == "RightButton" and self.onRightClick then self.onRightClick(self); return end
    -- a place: one click sends the arrow there
    if btn ~= "RightButton" and not self.onClick and self.onDoubleClick and RG.ARROWFN[self.onDoubleClick] then self.onDoubleClick(self); return end
    if self.onDoubleClick then
      -- wait a moment so a double-click doesn't also do the single-click action
      local now = GetTime()
      if self.pending and now - self.pending < 0.35 then self.pending = nil; self.onDoubleClick(self); return end
      self.pending = now
      -- (a row whose click only picks it does that at once: nothing to undo if a second click makes it a double-click)
      if rawget(self, "instant") then if self.onClick then self.onClick(self) end return end
      local single = self.onClick
      C_Timer.After(0.35, function() if self.pending == now then self.pending = nil; if single then single(self) end end end)
      return
    end
    if self.onClick then self.onClick(self); return end
    local link = self.link or (self.itemID and select(2, RG.ItemInfo(self.itemID)))
    if not link then return end
    local insert = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
    if IsModifiedClick("CHATLINK") and insert then insert(link)
    elseif IsModifiedClick("DRESSUP") and DressUpItemLink then DressUpItemLink(link) end
  end)
  rows[i] = r
  return r
end

local function hideAll(r)
  r.onClick = nil; r.onRightClick = nil; r.tip = nil; r.onDoubleClick = nil; r.hover = nil; r.instant = nil
  if rawget(r, "rgLine") then r.rgLine:Hide() end
  if rawget(r, "glowTex") then r.glowTex:Hide(); r.glowBar:Hide() end
  r.title:SetWordWrap(false); r.sub:SetWordWrap(false)
  for _, k in ipairs({ "iconBorder", "icon", "iconHit", "title", "sub", "pill", "meta", "head", "headLine", "barBg", "barFill", "barMark", "barLabel", "barValue", "stripe", "rule" }) do r[k]:Hide() end
  local ctl = rawget(r, "ctl")
  if ctl then for _, c in pairs(ctl) do c:Hide() end end
end

local function setHeader(r, text)
  hideAll(r); r.itemID, r.link = nil, nil
  r.kind, r.h = "head", HEAD_H()
  font(r.head, FONT_HEAD, sz(10.5))
  r:SetBackdrop(nil); r.hl:Hide(); setGlow(r, false)
  -- small caps-style section label (only when the text has no colour codes to break)
  local label = text
  if not label:find("|", 1, true) then label = label:upper() end
  r.head:SetText(label); r.head:SetTextColor(unpack(T.gold)); r.head:SetShadowColor(0, 0, 0, 0); r.head:ClearAllPoints(); r.head:SetPoint("BOTTOMLEFT", PADX, 8); r.head:Show()
  -- a header too long for one line wraps instead of running off the edge
  local maxW = CW - 2 * PADX
  r.head:SetWidth(0); r.head:SetHeight(0); r.head:SetWordWrap(false)
  local wrapped = false
  if (r.head:GetStringWidth() or 0) > maxW then
    wrapped = true
    r.h = math.max(r.h, math.ceil(fitText(r.head, maxW) + 20))
  end
  -- a line runs on from the label to the right edge, in the accent (a group that folds ends it short of its + / -: fold())
  r.headLine:ClearAllPoints()
  r.headLine:SetPoint("LEFT", r.head, "RIGHT", 10, 0); r.headLine:SetPoint("RIGHT", r, "RIGHT", -PADX, 0)
  r.headLine:SetColorTexture(T.gold[1], T.gold[2], T.gold[3], 0.55)
  r.headLine:SetShown(not wrapped)
  r:Show()
end

-- accent: "gold" (the one that matters now) | "green" | nil  ·  quality: item quality for the icon's edge
-- small == "flat": a row with nothing at its left (no picture, no indent), its name and line from the margin (a list
-- whose rows would all show the same picture: Flight Paths)
local function setItem(r, id, link, title, sub, right, right2, accent, quality, small)
  hideAll(r); r.itemID, r.link = id, link
  local flat = small == "flat"
  if flat then small = false end
  local hero = state.hero and not small and not flat
  r.kind, r.h = small and "sub" or "item", small and SUB_H() or (hero and sz(70) or ROW_H())
  r:SetBackdrop(nil)
  local picked = hero or accent == "gold"
  setGlow(r, picked)
  if not picked then ruleAt(r, small and (PADX + 26) or PADX) end
  r.hl:Show()
  local size = flat and 0 or (small and sz(22) or (hero and sz(40) or sz(30)))
  local iconX = small and (PADX + 26) or PADX
  r.iconBorder:SetSize(math.max(size, 1), math.max(size, 1))
  r.iconBorder:ClearAllPoints(); r.iconBorder:SetPoint("LEFT", iconX, 0)
  r.iconBorder:SetShown(not flat); r.icon:SetShown(not flat)
  r.iconHit:SetShown(not flat and (id or link) and true or false)
  r.icon:SetTexture(id and itemIcon(id) or 134400); r.icon:SetDesaturated(false)
  r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93); r.icon:SetVertexColor(1, 1, 1, 1)
  local qc = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
  r.iconBorder:SetVertexColor(1, 1, 1, 1)
  if qc then r.iconBorder:SetColorTexture(qc.r, qc.g, qc.b, 0.95) else r.iconBorder:SetColorTexture(T.edge[1], T.edge[2], T.edge[3], 1) end
  font(r.title, hero and FONT_DISP or (small and FONT_BODY or FONT_SEMI), small and sz(12.5) or (hero and sz(17) or sz(13.5)))
  font(r.sub, FONT_NUM, small and sz(11.5) or sz(12))
  font(r.pillText, FONT_SEMI, sz(11.5)); font(r.meta, FONT_NUM, sz(11))
  r.title:SetTextColor(T.ink[1], T.ink[2], T.ink[3], 1); r.sub:SetTextColor(T.dim[1], T.dim[2], T.dim[3], 1)
  r.meta:SetTextColor(T.dim[1], T.dim[2], T.dim[3], 1)
  r.title:SetText(title or ""); r.title:Show()
  r.sub:SetText(sub or ""); r.sub:Show()
  -- the word on the right: plain text in its own colour (no box round it)
  local hasPill = right and right ~= ""
  local pillH = 0
  if hasPill then
    r.pill:SetBackdrop(nil)
    r.pillText:SetWidth(0); r.pillText:SetHeight(0); r.pillText:SetWordWrap(false); r.pillText:SetJustifyH("RIGHT")
    r.pillText:SetText(right)
    local pw, ph = math.ceil(r.pillText:GetStringWidth() or 10) + 2, sz(16)
    -- (long words on the right, "Grab the Crossroads flight path first" in a narrow window: they wrap, so the row's
    -- name keeps its room and the two never run into each other; the row grows to fit)
    local avail = CW - (iconX + size + 12) - PADX
    local roomR = math.max(math.min(70, avail * 0.3), avail - 22 - 120)
    if pw > roomR then pw = roomR; ph = math.max(ph, math.ceil(fitText(r.pillText, roomR))); pillH = ph end
    r.pill:SetSize(pw, ph)
    r.pill:Show()
  end
  local hasMeta = right2 and right2 ~= "" and (not small or not hasPill)
  local metaH, metaFit = 0, nil
  if hasMeta then
    r.meta:SetWidth(0); r.meta:SetHeight(0); r.meta:SetWordWrap(false); r.meta:SetJustifyH("RIGHT")
    r.meta:SetText(right2); r.meta:Show()
    -- (and the quieter words under it, the same way: "Questing  ·  31 to do" beside a town's name in a narrow window)
    local avail = CW - (iconX + size + 12) - PADX
    local roomR = math.max(math.min(70, avail * 0.3), avail - 22 - 120)
    if (r.meta:GetStringWidth() or 0) > roomR then metaFit = roomR; metaH = math.ceil(fitText(r.meta, roomR)) end
  end
  -- keep the name and its line clear of the right column: with both words there, the name stands beside the upper one
  -- and the line beside the lower one; one word alone is centred, so both keep clear of it
  local pillW, metaW = hasPill and r.pill:GetWidth() or 0, hasMeta and (metaFit or r.meta:GetStringWidth() or 0) or 0
  local stackedRight = hasPill and hasMeta and not small
  local rightW = math.max(pillW, metaW)
  -- (one of the two wrapped: its second line stands beside the other's text, so both keep clear of the wider)
  if stackedRight and (pillH > 0 or metaH > 0) then stackedRight = false end
  local titleAvoid = stackedRight and pillW or rightW
  local subAvoid = stackedRight and metaW or rightW
  local leftX = flat and PADX or (iconX + size + 12)
  -- long text wraps and the row grows to fit it (nothing is cut off with "...")
  -- (the name's least width gives way in a very narrow list, so it and the word on the right still fit side by side)
  local least = math.min(120, (CW - leftX - PADX) * 0.55)
  local th = fitText(r.title, math.max(least, CW - leftX - PADX - titleAvoid - (titleAvoid > 0 and 22 or 0)))
  local hasSub = sub and sub ~= ""
  local shh = fitText(r.sub, math.max(least, CW - leftX - PADX - subAvoid - (subAvoid > 0 and 22 or 0)))
  if not hasSub then shh = 0 end
  local gap = hasSub and 2 or 0
  local content = th + gap + shh
  local pad = small and 7 or (hero and 14 or 9)
  -- (the two words at the right, one over the other, need the row's height too: a wrapped one, or big text beside a
  -- one-line name, and they lay over each other)
  local rightH = 0
  if hasPill and hasMeta and not small then
    local ph0 = pillH > 0 and pillH or math.ceil(r.pillText:GetStringHeight() or sz(11.5))
    local mh0 = metaH > 0 and metaH or math.ceil(r.meta:GetStringHeight() or sz(11))
    rightH = ph0 + 2 + mh0
  else
    rightH = math.max(pillH, metaH)
  end
  r.h = math.max(r.h, math.ceil(content + pad * 2), math.ceil(rightH + pad * 2))
  local top = math.max(pad, (r.h - content) / 2)
  r.title:ClearAllPoints(); r.title:SetPoint("TOPLEFT", r, "TOPLEFT", leftX, -top)
  r.sub:ClearAllPoints(); r.sub:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -gap)
  r.pill:ClearAllPoints(); r.meta:ClearAllPoints()
  if small or not hasMeta then
    r.pill:SetPoint("RIGHT", r, "RIGHT", -PADX, 0); r.meta:SetPoint("RIGHT", r, "RIGHT", -PADX, 0)
  else
    local rtop = math.min(top, math.max(pad, (r.h - rightH) / 2))
    r.pill:SetPoint("TOPRIGHT", r, "TOPRIGHT", -PADX, -(rtop - 1)); r.meta:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -PADX, rtop)
    if not hasPill then r.meta:ClearAllPoints(); r.meta:SetPoint("RIGHT", r, "RIGHT", -PADX, 0) end
  end
  r:Show()
end

-- Progress bar row: label, value/max, optional marker (e.g. the hit cap)
local function setBar(r, label, value, max, color, valueText, mark)
  hideAll(r); r.itemID, r.link = nil, nil
  r.kind, r.h = "bar", BAR_H()
  font(r.barLabel, FONT_SEMI, sz(12.5)); font(r.barValue, FONT_NUM, sz(12.5))
  r:SetBackdrop(nil); setGlow(r, false); r.hl:Hide()
  ruleAt(r)
  r.barLabel:SetText(label); r.barLabel:SetTextColor(T.ink[1], T.ink[2], T.ink[3], 1); r.barLabel:Show()
  r.barValue:SetText(valueText or ""); r.barValue:SetTextColor(T.text[1], T.text[2], T.text[3], 1); r.barValue:Show()
  r.barBg:SetVertexColor(T.line[1], T.line[2], T.line[3], 1); r.barBg:Show()
  local width = CW - 2 * PADX
  local pct = max > 0 and math.min(1, value / max) or 0
  r.barFill:SetWidth(math.max(1, width * pct)); r.barFill:SetVertexColor(color[1], color[2], color[3], 0.95); r.barFill:Show()
  if mark and max > 0 then
    r.barMark:ClearAllPoints(); r.barMark:SetPoint("CENTER", r.barBg, "LEFT", width * math.min(1, mark / max), 0); r.barMark:Show()
  end
  r:Show()
end

-- A numbered to-do line under a route step. Wraps long text; Shift-click to tick it off by hand.
local function setStep(r, num, text, done, onClick, auto)
  hideAll(r); r.itemID, r.link = nil, nil
  r.kind = "step"
  r:SetBackdrop(nil); setGlow(r, false)
  r.hl:Show()
  local box = sz(14)
  local x = PADX + 26
  r.iconBorder:SetSize(box, box); r.iconBorder:ClearAllPoints(); r.iconBorder:SetPoint("TOPLEFT", x, -sz(7))
  local bc = auto and T.green or T.gold
  -- an empty ring, filled with a check when it's done (green when the game ticked it)
  local MEDIA = "Interface\\AddOns\\Waypath\\Media\\"
  r.iconBorder:SetTexture(MEDIA .. (done and "Disc" or "Ring")); r.iconBorder:SetTexCoord(0, 1, 0, 1); r.iconBorder:Show()
  if done then r.iconBorder:SetVertexColor(bc[1], bc[2], bc[3], 1) else r.iconBorder:SetVertexColor(T.edge[1], T.edge[2], T.edge[3], 1) end
  r.icon:SetTexture(MEDIA .. "Check"); r.icon:SetTexCoord(0, 1, 0, 1)
  r.icon:SetVertexColor(0.05, 0.07, 0.07, 1)
  r.icon:SetShown(done and true or false)
  font(r.title, FONT_BODY, sz(12.5))
  r.title:SetTextColor(T.text[1], T.text[2], T.text[3], 1)
  r.title:ClearAllPoints(); r.title:SetPoint("TOPLEFT", r.iconBorder, "TOPRIGHT", 10, 1)
  r.title:SetText((done and GREY or "|cffffffff") .. ((num ~= nil and num ~= "") and (num .. ".  ") or "") .. text .. "|r"); r.title:Show()
  local th = fitText(r.title, CW - x - box - 10 - PADX)
  r.h = math.max(sz(28), (th or sz(14)) + sz(13))
  r.onClick = onClick
  if auto then r.tip = "Done: " .. auto .. "\n|cffa0a0a0(detected from your game)|r"
  elseif done then r.tip = "Ticked by you. Click to untick." else r.tip = "This ticks itself when you finish it.\n|cffffd100Shift-click|r to skip it by hand." end
  r:Show()
end

-- ---------------------------------------------------------------------------
-- Tabs
-- ---------------------------------------------------------------------------
-- (The Gear Guide was a page here, a list of rows slot by slot. It's the panel of Gear > Current Gear now: a slot's
-- upgrades, a card each. WearPage.lua, the user's review of 2026-12-05.)
-- a gear list's slot, in words (the raid and dungeon pages name a piece's slot with it)
local GUIDE_SLOT_LABEL = { ["2H"] = "Two-handed weapon", ["Two-Hand"] = "Two-handed weapon", ["Main Hand"] = "One-handed weapon", ["Off Hand"] = "Off hand", ["Ranged"] = "Ranged / wand", Relic = "Relic (libram, idol or totem)" }
local SLOT_GUIDE = { [1] = "Head", [2] = "Neck", [3] = "Shoulder", [5] = "Chest", [6] = "Waist", [7] = "Legs", [8] = "Feet", [9] = "Wrist", [10] = "Hands", [11] = "Ring", [12] = "Ring", [13] = "Trinket", [14] = "Trinket", [15] = "Back", [16] = "2H", [17] = "Off Hand", [18] = "Ranged" }
-- the gear guide's weapon list for a slot: two-handers, or one-handers for dual wielders
-- and casters holding a one-hander
local function guideSlotFor(slot)
  if slot == 16 then
    local m = RG.WEAPON_MODEL
    if m == "DW" then return "Main Hand" end
    if m == "caster" then
      local worn = GetInventoryItemLink("player", 16)
      if worn and RG.EquipLoc(worn) ~= "INVTYPE_2HWEAPON" then return "Main Hand" end
    end
    return "2H"
  end
  if slot == 17 and RG.WEAPON_MODEL == "DW" then return "Main Hand" end   -- any one-hander fits the off hand
  if slot == 18 and RG.ActiveClass and RG.ActiveClass.relic then return "Relic" end   -- librams, idols and totems
  return SLOT_GUIDE[slot]
end
RG.GuideSlotFor = guideSlotFor
-- how you get a gear entry, short: for the right-hand pill of a row
local function gearHowPill(g, now)
  if g.live == "bags" then return GREEN .. "In your bags|r" end
  if g.live == "bank" then return GOLD .. "In your bank|r" end
  if g.how == "Raid" then return GOLD .. "Raid|r" end
  local price = RG.GearPriceText and RG.GearPriceText(g)
  if g.live == "ah" then return GOLD .. "Buy|r " .. (price or "") end
  if g.live == "craft" then return GREEN .. "You can make it|r" end
  if g.live == "altcraft" then return GOLD .. (g.crafter or "Your alt") .. " can make it|r" end
  local st = g.prof and RG.CraftState(g)
  if st == "make" then return GREEN .. "You can make it|r" end
  if st == "learn" then return GOLD .. "Learn the recipe|r" end
  if price and g.real then return GOLD .. "Buy|r " .. price end   -- (Pix Xizzix's Tarnished Undermine Real pieces, not the Auction House)
  if price then return GOLD .. "AH|r " .. price end
  if not now then return GREY .. "Level " .. g.lvl .. "|r" end
  return GREEN .. "Usable now|r"
end
RG.GearHowPill = gearHowPill
-- (the raid gear section, RaidUI.lua, draws with these)
RG.UIKit = { getRow = getRow, rows = rows, setItem = setItem, setHeader = setHeader, setBar = setBar, setStep = setStep, itemName = itemName,
  slotLabel = GUIDE_SLOT_LABEL, state = state, T = T, sz = sz, font = font, FONT_BODY = FONT_BODY, FONT_NUM = FONT_NUM, FONT_SEMI = FONT_SEMI, backdrop = backdrop }
-- (and what UIParts.lua's custom rows need)
RG.UIKit.hideAll, RG.UIKit.glow, RG.UIKit.fitText = hideAll, setGlow, fitText
RG.UIKit.width = function() return CW end
RG.UIKit.padx = PADX   -- the margin a row keeps at each side (UIParts.lua's chips, cards, maps and tables keep it too)
RG.UIKit.scrollTop = function() if scroll then scroll:SetVerticalScroll(0) end end
-- A group's label that folds: a click folds the group away or brings it back, with + or - at the right saying which
-- (remembered per character in RG.db[store][key], as the tracker's sections are). open: show it open whatever is
-- remembered, and with nothing to click (a search's results). Returns the new number of rows, and whether it's open.
RG.UIKit.fold = function(n, store, key, label, foldedAtFirst, open)
  local folded = RG.db[store] and RG.db[store][key]
  if folded == nil then folded = foldedAtFirst end
  if open then folded = false end
  n = n + 1
  local r = getRow(n)
  setHeader(r, label)
  if not open then
    -- (a long label wraps before it reaches the + / - at its right)
    local maxW = CW - 2 * PADX - 26
    r.head:SetWidth(0); r.head:SetHeight(0); r.head:SetWordWrap(false)
    if (r.head:GetStringWidth() or 0) > maxW then r.h = math.max(HEAD_H(), math.ceil(fitText(r.head, maxW) + 20)) end
    font(r.meta, FONT_NUM, sz(14)); r.meta:SetTextColor(T.gold[1], T.gold[2], T.gold[3], 1)
    r.meta:SetWidth(0); r.meta:SetHeight(0); r.meta:SetWordWrap(false)
    r.meta:SetText(folded and "+" or "-"); r.meta:ClearAllPoints(); r.meta:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -PADX, 6); r.meta:Show()
    r.headLine:SetPoint("RIGHT", r, "RIGHT", -(PADX + sz(16)), 0)   -- (the line stops short of the + / -)
    r.hl:Show()
    r.onClick = function() RG.db[store] = RG.db[store] or {}; RG.db[store][key] = not folded; RG.RefreshUINow() end
    r.tip = folded and "Click to show these." or "Click to fold these away."
  end
  return n, not folded
end
-- while something in the list is being dragged: the list scrolls when the mouse is near its top or bottom
RG.UIKit.dragScroll = function(dt)
  if not (scroll and GetCursorPosition) then return end
  local _, y = GetCursorPosition()
  y = (y or 0) / (scroll:GetEffectiveScale() or 1)
  local top, bottom = scroll:GetTop(), scroll:GetBottom()
  if not (top and bottom) then return end
  local dir = (y > top - 34 and -1) or (y < bottom + 34 and 1) or 0
  if dir == 0 then return end
  local range = scroll:GetVerticalScrollRange() or 0
  scroll:SetVerticalScroll(math.max(0, math.min(range, (scroll:GetVerticalScroll() or 0) + dir * 600 * dt)))
end
-- Gear > Current Gear: WearPage.lua draws it (its panel, the Gear Guide, and its buttons too, at the end of this file)
function RENDER.gear() return RG.WearPage and RG.WearPage.render() or 0 end

function RG.ShowProf(name)
  state.profSel, state.profOpenNone = name, nil
  if RG.ShowTab then RG.ShowTab("prof") end
end
-- Professions > Professions: ProfPage.lua draws it (and its panel and buttons, at the end of this file)
function RENDER.prof() return RG.ProfPage and RG.ProfPage.render() or 0 end

-- Journey > Quests. Its three buttons are what the tracker follows (QuestPage.lua), and the page under them is that
-- guide's stops in the tracker's step rows: the stop it's on and the next ones of the planned order (the Ordered
-- Guide), the zone's (Zone Quests), your quest log zone by zone (My Quest Log).
-- A zone found by the search for everything: Zone Quests follows it.
function RG.ShowRouteZone(zone)
  if RG.QuestPage then RG.QuestPage.followZone(zone) end
  RG.ShowTab("route")
  if scroll then scroll:SetVerticalScroll(0) end
  RG.RefreshUINow()
end

local function renderRoute()
  local QP = RG.QuestPage
  -- (Journey > Quests is the three quest guides only, at 60 too: the level 60 page, its keys and the card game's
  -- dungeon week went, and the reminders are in Settings > Reminders: the user's call, 2026-12-04)
  local n = QP.modeChips(0)
  -- the page for the tracker's mode, in the tracker's step rows (QuestPage.lua; the user's pick C, 2026-12-19)
  return QP.render(n)
end

local function ago(t)
  local m = math.floor((time() - (t or time())) / 60)
  if m < 1 then return "just now" elseif m < 60 then return m .. "m ago" elseif m < 1440 then return math.floor(m / 60) .. "h ago" end
  return math.floor(m / 1440) .. "d ago"
end

-- (the Bank Alt tab is gone: a bank alt's shopping list is on its tracker, and the quest items your main can buy show
-- on the step card with their price; the user's ask, 2026-12-05)

function RENDER.camp()
  local n = 0
  local p = RG.Professions()
  local function sk(name) return p[name] and p[name].rank or 0 end
  -- status
  local state, left = RG.CampState()
  n = n + 1
  local st = state == "active" and (GREEN .. (left and string.format("%d min left", math.ceil(left / 60)) or "Active") .. "|r")
    or (state == "sitting" and (GOLD .. "Keep sitting...|r") or (state == "near" and (GOLD .. "Sit down by the fire|r") or (GREY .. "No camp buff|r")))
  setItem(getRow(n), nil, nil, "|cffffffffCamp Benefits|r", "Place a campfire, add an object, /sit for about a minute, and the buffs last an hour. You can place one object per hour, and friends can add theirs.", st, "", "gold")
  rows[n].icon:SetTexture("Interface\\Icons\\Spell_Fire_Fire")
  -- recommendation
  local best, opts = RG.CampPick()
  n = n + 1; setHeader(getRow(n), "What to place when you camp alone")
  if best then
    for i, o in ipairs(opts) do
      n = n + 1
      setItem(getRow(n), nil, nil, (i == 1 and GOLD or "|cffffffff") .. o.name .. "|r" .. (i == 1 and (GREEN .. "   best for you right now|r") or ""), o.why, (o.value >= 1e6 and ((i == 1 and GREEN or GREY) .. "XP|r") or string.format("%s+%.0f|r", i == 1 and GREEN or GREY, o.value)), "", i == 1 and "gold" or nil, nil, true)
    end
  else
    n = n + 1; setItem(getRow(n), nil, nil, "|cffffffffGet any profession to 20|r", "Every profession, plus Fishing and First Aid, has a camp object at skill 20 (listed below).", "", "", nil, nil, true)
  end
  n = n + 1; setItem(getRow(n), nil, nil, GREY .. "Camp objects don't stack with the matching class buff (Sharpening Wheel and Strength of Earth Totem, Lodestone and Blessing of Might, Fish Bowl and Blessing of Kings...): in a group, bring one nobody's buff covers.|r", "", "", "", nil, nil, true)
  -- campfires
  local fires = 0
  for _, c in ipairs(RG.CAMPFIRES) do if sk("Cooking") >= c.cook then fires = fires + 1 end end
  n = n + 1; setHeader(getRow(n), string.format("Campfires  ·  %d / %d ready  ·  Cooking %d", fires, #RG.CAMPFIRES, sk("Cooking")))
  for _, c in ipairs(RG.CAMPFIRES) do
    n = n + 1
    local have = sk("Cooking") >= c.cook
    setItem(getRow(n), nil, nil, (have and "|cffffffff" or GREY) .. c.name .. "|r" .. GREY .. "   " .. c.slots .. " object slots  ·  " .. c.wood .. "|r", c.how, have and (GREEN .. "Ready|r") or (GOLD .. "Cooking " .. c.cook .. "|r"), c.learn and (GREY .. "learn at " .. c.learn .. "|r") or "", have and "green" or nil, nil, true)
    rows[n].icon:SetTexture("Interface\\Icons\\Spell_Fire_Fire")
  end
  -- objects
  local objN, objHave = 0, 0
  for _, o in ipairs(RG.CAMP_OBJECTS) do
    if p[o.prof] or (RG.Plans and RG.Plans(o.prof)) then objN = objN + 1; if sk(o.prof) >= o.skill then objHave = objHave + 1 end end
  end
  n = n + 1; setHeader(getRow(n), "Your camp objects" .. (objN > 0 and ("  ·  " .. objHave .. " / " .. objN .. " unlocked") or ""))
  for _, o in ipairs(RG.CAMP_OBJECTS) do
   if p[o.prof] or (RG.Plans and RG.Plans(o.prof)) then
    n = n + 1
    local have = sk(o.prof) >= o.skill
    setItem(getRow(n), nil, nil, (have and "|cffffffff" or GREY) .. o.name .. "|r" .. GREY .. "   " .. o.prof .. " " .. o.skill .. "|r", o.buff .. GREY .. "  ·  " .. o.how .. (o.mats and ("  ·  " .. o.mats) or "") .. "|r", have and (GREEN .. "Unlocked|r") or (GOLD .. o.prof .. " " .. o.skill .. "|r"), "", have and "green" or nil, nil, true)
    local PD = RG.PROFESSIONS[o.prof]
    rows[n].icon:SetTexture(PD and PD.icon or "Interface\\Icons\\Spell_Fire_Fire")
   end
  end
  -- plan
  n = n + 1; setHeader(getRow(n), string.format("Fishing %d  ·  Cooking %d  ·  leveling plan along your route", sk("Fishing"), sk("Cooking")))
  local lvl = UnitLevel("player")
  for _, s in ipairs(RG.CAMP_PLAN) do
   if not RG.CampPlanned or RG.CampPlanned(s) then
    n = n + 1
    local done = RG.CampPlanDone(s)
    local soon = not done and s.lvl <= lvl + 2
    local cw = RG.CampWaypoint and RG.CampWaypoint(s)
    setStep(getRow(n), "", (cw and RG.PIN or "") .. s.text .. GREY .. "   (level " .. s.lvl .. ", " .. s.zone .. ")|r", done, cw and function() RG.PinWaypoint(cw) end or function() end, done and "your skill is already there" or nil)
    if cw then rows[n].tip = "Click to show " .. cw[4] .. " on the map." end
    if soon then rows[n].title:SetText(GOLD .. "Now: |r" .. (cw and RG.PIN or "") .. s.text .. GREY .. "   (" .. s.zone .. ")|r") end
   end
  end
  return n
end

function RENDER.flights()
  local n = 0
  local list = RG.FlightList and RG.FlightList() or {}
  local sq = (state.search or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local learned, todo, hits = {}, {}, 0
  for _, e in ipairs(list) do
    local hay = (e.node .. " " .. e.zone .. " " .. (e.npc or "")):lower()
    if sq == "" or hay:find(sq, 1, true) then
      hits = hits + 1
      if e.known == true then learned[#learned + 1] = e else todo[#todo + 1] = e end
    end
  end
  -- a group's label, with how many are in it (it folds; a search opens every group, so nothing it finds stays hidden)
  local function group(key, label, count, foldedAtFirst)
    local open
    n, open = RG.UIKit.fold(n, "flightFold", key, label .. "  \194\183  " .. count, foldedAtFirst, sq ~= "")
    return open
  end
  local picked = state.showOn and RG.Pages and RG.Pages.flightPicked(list)
  -- a line each, in columns: the flight path, its zone, the flight master, the spot and how far (it was two lines a
  -- flight path, twelve to a page: the review of 2026-12-09). In a narrow list the flight master and the spot are left
  -- to the panel.
  local wide = CW >= 430
  -- (the spot's own column only where there's room for it beside the flight master's name: it's in the panel too)
  local spotOn = wide and CW >= sz(520)
  local function line(e)
    -- (no "Learned" / "Not learned" on every line: its group's label says it)
    local dist = e.dist and (e.dist >= 1000 and string.format("%.1f km", e.dist / 1000) or string.format("%d yd", e.dist)) or ""
    local spot = string.format("%.0f, %.0f", e.x, e.y)
    local cells = (spotOn and { "|cffffffff" .. e.node .. "|r", GOLD .. e.zone .. "|r", GREY .. (e.npc or "") .. "|r", GREY .. spot .. "|r", dist })
      or (wide and { "|cffffffff" .. e.node .. "|r", GOLD .. e.zone .. "|r", GREY .. (e.npc or "") .. "|r", dist })
      or { "|cffffffff" .. e.node .. "|r", GOLD .. e.zone .. "|r", dist }
    local wp, node = e.wp, e.node
    local opt = { picked = picked == e, rightFn = function() RG.PinWaypoint(wp) end }
    if state.showOn then
      -- a click picks it for the panel, at once
      opt.fn = function() state.flightSel = node; RG.RefreshUINow() end
      opt.tip = "Click to pick " .. e.node .. ": its buttons are in the panel. Right-click to pin it on the map."
    else
      opt.fn = function() RG.Follow(wp) end
      opt.tip = "Click to be guided to " .. e.node .. " (map pin and arrow). Right-click to pin only."
    end
    return { cells = cells, o = opt }
  end
  -- a group's lines as a table whose columns fit what's in them (ProfPage.lua's): every name whole at any text size,
  -- the flight master's column taking what's left
  local function rowsOf(group)
    local body = {}
    for _, e in ipairs(group) do body[#body + 1] = line(e) end
    if spotOn then n = RG.ProfPage.fitTable(n, { false, false, false, true, true }, { "Flight path", "Zone", "Flight master", "Spot", "Away" }, body, { flex = 3 })
    elseif wide then n = RG.ProfPage.fitTable(n, { false, false, false, true }, { "Flight path", "Zone", "Flight master", "Away" }, body, { flex = 3 })
    else n = RG.ProfPage.fitTable(n, { false, false, true }, { "Flight path", "Zone", "Away" }, body, { flex = 2 }) end
  end
  if hits == 0 then n = n + 1; setHeader(getRow(n), sq ~= "" and ("No flight path matches \"" .. state.search .. "\"") or "No flight path data") return n end
  -- the ones still to learn, open: by continent when they're on more than one (yours first, the nearest first inside
  -- each; the other folded), then the ones you have, folded away until you ask for them. (The line about talking to a
  -- flight master once is the panel's.)
  if #todo > 0 then
    local CONT = { [0] = "Eastern Kingdoms", [1] = "Kalimdor" }
    local conts, by = {}, {}
    for _, e in ipairs(todo) do
      local key = e.cont and CONT[e.cont] or "Elsewhere"
      if not by[key] then by[key] = {}; conts[#conts + 1] = key end
      by[key][#by[key] + 1] = e
    end
    if #conts > 1 and sq == "" then
      for i, key in ipairs(conts) do
        if group("todo:" .. key, key, #by[key] .. " to learn", i > 1) then
          rowsOf(by[key])
        end
      end
    elseif group("todo", sq == "" and "Flight paths to learn" or "Not learned", #todo, false) then
      rowsOf(todo)
    end
  end
  -- every one learned: a seal over the page says so (the user's pick, 2026-12-05), and the Learned group is folded under it
  if #todo == 0 and #learned > 0 and sq == "" then
    n = n + 1; RG.UISeal(getRow(n), "Every flight path learned", #learned .. " of " .. #learned)
  end
  if #learned > 0 and group("learned", "Learned", #learned, true) then
    rowsOf(learned)
  end
  return n
end

-- Journey > Dungeon quests: the dungeons as cards; a click opens that dungeon's own page (DungeonPage.lua)
local function renderDungeons()
  if not (RG.PrepPlan and RG.PrepDungeon) then return 0 end
  local DP = RG.DungeonPage
  if DP and DP.isOpen() then
    if RG.UIDungeonTheme then RG.UIDungeonTheme(state.dp.name) end
    return DP.render()
  end
  state.dqCur = nil
  return RG.Pages and RG.Pages.dungeons(0, RG.PrepDungeon()) or 0
end
-- the keys your level can still use first, then the ones you've outgrown (the Dungeons page's panel)
local function keyOrder()
  local lvl, out, old = UnitLevel("player") or 1, {}, {}
  for _, k in ipairs(RG.KEYS or {}) do
    local list = lvl > k.to and old or out
    list[#list + 1] = k.id
  end
  for _, id in ipairs(old) do out[#out + 1] = id end
  return out
end
-- a key that drops: who has it, and the way to that boss
local function openKeyDrop(k)
  local d = k.drop
  local at
  for i, b in ipairs(RG.DungeonBosses and RG.DungeonBosses(d.dungeon) or {}) do if b.n == d.boss then at = i end end
  RG.ShowDungeon(d.dungeon, at and "bosses" or "over", at and { boss = at } or nil)
end
-- A key (the Dungeons page's panel, a key's line on a dungeon page, the tracker, the search): the tracker's Dungeons
-- mode for the dungeon it opens, whose list has the key's quests, and Journey > Dungeons (the user's pick,
-- 2026-12-04). One that drops: the boss that has it. "onyxia" (the attunement): Raids > Onyxia's Lair > Attunement.
function RG.ShowKey(id)
  if id == "onyxia" then RG.ShowTab("raidprep") return end
  local k = RG.Key and RG.Key(id)
  if not k then RG.ShowTab("dungeons") return end
  state.keySel = id
  local ks = RG.KeyState and RG.KeyState(id) or {}
  if k.drop and not ks.have then openKeyDrop(k) return end
  if RG.SetPrepDungeon and k.dungeons and k.dungeons[1] then
    if RG.PrepForget then RG.PrepForget() end
    RG.SetPrepDungeon(k.dungeons[1])
  end
  RG.ShowTab("dungeons")
end

-- A chain's quests (a key's, or the Onyxia attunement's): one numbered line each, in the order you do them. A quest's
-- state is in its colour: done grey and ticked, in your log gold, the rest white, your next one marked. Nothing here
-- depends on where you stand, and the quests aren't grouped by trip: what to do on the way is in the panel, for the
-- quest you pick.
local function chainRows(n, pl)
  local picked = state.attSel or (pl.next and pl.next.id)
  -- (the Alliance chain has five quests called The True Masters: those say who each one sends you to)
  local named = {}
  for _, st in ipairs(pl.stages) do for _, s in ipairs(st.steps) do named[s.name] = (named[s.name] or 0) + 1 end end
  local num = 0
  for _, st in ipairs(pl.stages) do
    for _, s in ipairs(st.steps) do
      num = num + 1
      n = n + 1
      local r = getRow(n)
      local col = s.state == "done" and GREY or (s.state == "have" and "|cffffd100" or "|cffffffff")
      local tag = s.state == "have" and ("  " .. GREEN .. "\194\183 in your log|r") or (s.isNext and ("  " .. GOLD .. "\194\183 next|r") or "")
      local to = named[s.name] > 1 and s.turnin and s.turnin[4]
      local label = s.name .. ((to and to ~= s.name) and ("|r" .. GREY .. "  to " .. to) or "")
      setStep(r, tostring(num), col .. label .. "|r" .. tag, s.state == "done", nil, s.state == "done" and s.name or nil)
      -- (its level in a small box at the right, in the game's colour for it: it stood in brackets before the name)
      if s.level and s.level > 0 and RG.QuestPage and RG.QuestPage.badge then
        r.ctl = rawget(r, "ctl") or {}
        local text, c = RG.QuestPage.levelOf(s.level)
        local b = RG.QuestPage.badge(r, r.ctl, text, c, { dim = s.state == "done", h = sz(17), size = 10.5 })
        b:ClearAllPoints(); b:SetPoint("TOPRIGHT", r, "TOPRIGHT", -PADX, -sz(5))
      end
      local p, sid = s.wp, s.id
      -- a click reads the quest in the panel
      r.onClick = function() state.attSel = sid; RG.RefreshUINow() end
      r.onRightClick = p and function() RG.PinWaypoint(p) end or nil
      r.tip = "|cffffffff" .. s.name .. "|r\n" .. GOLD .. "Click:|r read it" .. (p and ("  \194\183  " .. GOLD .. "Right-click:|r point the arrow at " .. tostring(p[4])) or "")
      if sid == picked then setGlow(r, true) end
    end
  end
  return n
end
-- (Journey > Raids draws a raid's attunement with it: RaidsPage.lua)
RG.UIKit.chainRows = chainRows
-- a grey line of words with no ring before it
local function plainNote(n, text)
  n = n + 1
  local r = getRow(n)
  setStep(r, "", text, false, nil)
  r.iconBorder:Hide(); r.icon:Hide(); r.tip = nil; r.hl:Hide()
  return n
end

-- Journey > Raid Prep: what a raid asks of you before you can enter it, quest by quest. The raids still to do stand
-- over the ones you've finished, and both groups fold (as the keys do). One raid so far: Onyxia's Lair and its
-- Drakefire Amulet (Attunement.lua). With one there is nothing to pick: its quests are always open under its line.
function RENDER.raidprep()
  local n = 0
  if not RG.AttunementPlan then return n end
  local pl = RG.AttunementPlan()
  -- (coming to the page opens on your next quest: a click or the panel's arrows move from there)
  if not state.raidShown then state.raidShown = true; state.attSel = nil end
  state.attPlan = pl
  local attuned = pl.complete or (RG.AttunementItemInBags and RG.AttunementItemInBags()) or false
  local raids = { { name = "Onyxia's Lair", item = 16309, what = "Drakefire Amulet", done = attuned, plan = pl } }
  local todo, done = {}, {}
  for _, r in ipairs(raids) do
    local list = r.done and done or todo
    list[#list + 1] = r
  end
  local function raidRows(list)
    for _, r in ipairs(list) do
      n = n + 1
      local row = getRow(n)
      if RG.RequestItem then RG.RequestItem(r.item) end
      setItem(row, r.item, nil, r.name, r.what, "",
        (r.done and GREEN or GREY) .. (r.done and "Attuned" or (r.plan.doneN .. " of " .. r.plan.total .. " quests")) .. "|r", r.done and "green" or nil, nil, true)
      n = chainRows(n, r.plan)
    end
  end
  local open
  if #todo > 0 then
    n, open = RG.UIKit.fold(n, "raidFold", "todo", "Incomplete  \194\183  " .. #todo, false)
    if open then raidRows(todo) end
  else
    n = plainNote(n, GREY .. "You are attuned for every raid that asks for it.|r")
  end
  if #done > 0 then
    n, open = RG.UIKit.fold(n, "raidFold", "done", "Complete  \194\183  " .. #done, true)
    if open then raidRows(done) end
  end
  return n
end

-- A Misc line's quests as a bar under its name (the user's ask, 2026-12-06: where you are in the line, not a list of
-- every quest): a segment a quest, a wider gap between trips, the done ones gold, the one you're on ringed, the one the
-- panel reads raised (and lighter, when it's one still to come). It starts under the line's icon and ends where the row
-- does (the bag itself is the line's icon: not again at the bar's end). A segment's tooltip names its quest, a click
-- reads it in the panel. (Tier 0.5's chain bar, TierPage.lua, is the model.)
local MISC_SEG = { done = { 0.847, 0.71, 0.416 }, now = { 0.96, 0.82, 0.45 }, todo = { 0.18, 0.129, 0.075 }, pick = { 0.42, 0.32, 0.15 },
  ring = { 0.847, 0.71, 0.416 } }
local function miscBar(n, m, pl)
  n = n + 1
  local r = getRow(n)
  local c = RG.UICustomRow(r, "miscbar", "custom")
  local left = 26   -- (the line's icon stands PADX + 26 in, as a small row's does)
  local barW = CW - 2 * PADX - left
  local picked = state.attSel
  local steps, stageOf = {}, {}
  for si, st in ipairs(pl.stages) do
    for _, s in ipairs(st.steps) do steps[#steps + 1] = s; stageOf[#steps] = si end
  end
  local total = #steps
  local gap, stageGap = math.max(2, sz(3)), math.max(5, sz(9))
  local gaps = 0
  for i = 2, total do gaps = gaps + ((stageOf[i] ~= stageOf[i - 1]) and stageGap or gap) end
  local segW = (barW - gaps) / math.max(1, total)
  local segH, upH = math.max(5, sz(6)), math.max(9, sz(11))
  local hitH = upH + sz(8)
  local mid = math.floor(hitH / 2) + sz(2)
  c.segs = c.segs or {}
  local x = 0
  local nowI
  for i, s in ipairs(steps) do
    if i > 1 then x = x + ((stageOf[i] ~= stageOf[i - 1]) and stageGap or gap) end
    local sb = c.segs[i]
    if not sb then
      sb = CreateFrame("Button", nil, c)
      sb.t = sb:CreateTexture(nil, "ARTWORK")
      sb:SetScript("OnEnter", function(self)
        if not self.tipText then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.tipText, 1, 1, 1, 1, true); GameTooltip:Show()
      end)
      sb:SetScript("OnLeave", function() GameTooltip:Hide() end)
      c.segs[i] = sb
    end
    local x0, x1 = math.floor(x + 0.5), math.floor(x + segW + 0.5)
    local w = math.max(2, x1 - x0)
    if s.isNext then nowI = i end
    local col = (s.state == "done" and MISC_SEG.done) or ((s.state == "have" or s.isNext) and MISC_SEG.now) or
      ((s.id == picked) and MISC_SEG.pick) or MISC_SEG.todo
    local h = (s.id == picked) and upH or segH
    sb:SetSize(w, hitH); sb:ClearAllPoints(); sb:SetPoint("LEFT", c, "TOPLEFT", left + x0, -mid)
    sb.t:ClearAllPoints(); sb.t:SetPoint("LEFT", sb, "LEFT", 0, 0); sb.t:SetSize(w, h); sb.t:SetColorTexture(col[1], col[2], col[3], 1)
    local st = pl.stages[stageOf[i]]
    local word = (s.state == "done" and "Done") or (s.state == "have" and "In your log") or (s.isNext and "Next") or nil
    sb.tipText = "Quest " .. i .. " of " .. total .. ": " .. s.name .. (word and ("\n" .. GREY .. word .. "|r") or "") ..
      (st and st.where and ("\n" .. GREY .. st.where .. "|r") or "") .. "\n\n" .. GOLD .. "Click:|r read it"
    local sid = s.id
    sb:SetScript("OnClick", function() state.attSel = sid; RG.RefreshUINow() end)
    sb.line = { key = "miscseg", n = i, title = s.name, state = s.state }
    sb:Show()
    x = x + segW
  end
  for i = total + 1, #c.segs do c.segs[i]:Hide() end
  -- (the quest you're on: a ring around its segment)
  local ring = c.ring
  if not ring then ring = CreateFrame("Frame", nil, c, "BackdropTemplate"); c.ring = ring end
  local ns = nowI and c.segs[nowI]
  if ns then
    if not ring.rgBoxed then ring:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 }); ring.rgBoxed = true end
    ring:SetBackdropBorderColor(MISC_SEG.ring[1], MISC_SEG.ring[2], MISC_SEG.ring[3], 1)
    local h = (steps[nowI].id == picked) and upH or segH
    ring:SetSize(ns:GetWidth() + 4, h + 4); ring:ClearAllPoints(); ring:SetPoint("CENTER", ns.t, "CENTER", 0, 0)
    ring:Show()
  else ring:Hide() end
  c.line = { key = "miscbar", title = m.name, segs = total, now = nowI }
  r.h = mid + math.floor(hitH / 2) + sz(2)
  r:Show()
  return n
end
-- the quest you're on in a line: its number, its name, where it takes you, its level in a box; a click reads it in the
-- panel, a right-click points the arrow at it
local function miscNow(n, pl)
  local s = pl.next
  if not s then return n end
  local at, stage = 0, nil
  for _, st in ipairs(pl.stages) do
    for _, x in ipairs(st.steps) do at = at + 1; if x == s then stage = st break end end
    if stage then break end
  end
  n = n + 1
  local r = getRow(n)
  local col = s.state == "have" and "|cffffd100" or "|cffffffff"
  local tag = s.state == "have" and (GREEN .. "  \194\183 in your log|r") or ""
  setStep(r, tostring(at), col .. s.name .. "|r" .. (stage and stage.where and (GREY .. "  \194\183  " .. stage.where .. "|r") or "") .. tag, false, nil)
  if s.level and s.level > 0 and RG.QuestPage and RG.QuestPage.badge then
    r.ctl = rawget(r, "ctl") or {}
    local text, c = RG.QuestPage.levelOf(s.level)
    local b = RG.QuestPage.badge(r, r.ctl, text, c, { h = sz(17), size = 10.5 })
    b:ClearAllPoints(); b:SetPoint("TOPRIGHT", r, "TOPRIGHT", -PADX, -sz(5))
    -- (the words stop short of the box: where the line goes makes them long enough to run under it)
    local th = fitText(r.title, CW - (PADX + 26) - sz(14) - 10 - PADX - math.ceil(b:GetWidth() or 0) - sz(8))
    r.h = math.max(sz(28), (th or sz(14)) + sz(13))
  end
  local p, sid = s.wp, s.id
  r.onClick = function() state.attSel = sid; RG.RefreshUINow() end
  r.onRightClick = p and function() RG.PinWaypoint(p) end or nil
  r.tip = "|cffffffff" .. s.name .. "|r\n" .. GOLD .. "Click:|r read it" .. (p and ("  \194\183  " .. GOLD .. "Right-click:|r point the arrow at " .. tostring(p[4])) or "")
  if sid == (state.attSel or (state.attPlan and state.attPlan.next and state.attPlan.next.id)) then setGlow(r, true) end
  return n
end

-- Journey > Misc: quest lines worth knowing about for what they give (Misc.lua): each line's name and what it gives,
-- a bar of its quests and the one you're on (not a list of every quest: the user's ask, 2026-12-06). The ones still to
-- do stand over the ones you've finished, and both groups fold. A click on a line, a segment or the quest you're on
-- reads it in the panel, whose arrows step through the line.
function RENDER.misc()
  local n = 0
  if not (RG.MISC and RG.MiscPlan) then return n end
  -- (coming to the page opens on your next quest: a click or the panel's arrows move from there)
  if not state.miscShown then state.miscShown = true; state.attSel = nil end
  local todo, done = {}, {}
  for _, m in ipairs(RG.MISC) do
    local pl = RG.MiscPlan(m.id)
    if pl then
      local list = pl.complete and done or todo
      list[#list + 1] = { line = m, plan = pl }
    end
  end
  -- (the panel reads the line the picked quest is in: the first one still to do until you pick)
  local shown
  for _, e in ipairs(todo) do shown = shown or e end
  for _, e in ipairs(done) do shown = shown or e end
  if state.attSel then
    for _, list in ipairs({ todo, done }) do
      for _, e in ipairs(list) do
        for _, st in ipairs(e.plan.stages) do for _, s in ipairs(st.steps) do if s.id == state.attSel then shown = e end end end
      end
    end
  end
  state.attPlan = shown and shown.plan or nil
  local function lineRows(list)
    for _, e in ipairs(list) do
      local m, pl = e.line, e.plan
      n = n + 1
      local row = getRow(n)
      setItem(row, nil, nil, m.name, m.what, "",
        (pl.complete and GREEN or GREY) .. (pl.complete and "Done" or (pl.doneN .. " of " .. pl.total .. " quests")) .. "|r", pl.complete and "green" or nil, nil, true)
      row.icon:SetTexture(m.icon or (m.item and itemIcon(m.item)) or 134400)
      -- (what it gives, in full: the row's tooltip. It was two grey paragraphs under the line; the line under its name
      -- says it in a few words)
      row.tip = #(m.gives or {}) > 0 and ("|cffffffff" .. m.name .. "|r\n" .. GREY .. table.concat(m.gives, "\n\n") .. "|r") or nil
      -- (a click reads the line's next quest in the panel, or its last once it's done)
      local first = pl.next or (pl.stages[#pl.stages] and pl.stages[#pl.stages].steps[#pl.stages[#pl.stages].steps])
      local fid = first and first.id
      row.onClick = fid and function() state.attSel = fid; RG.RefreshUINow() end or nil
      n = miscBar(n, m, pl)
      if not pl.complete then n = miscNow(n, pl) end
    end
  end
  -- (with nothing left to do, a seal over the page says so (the user's pick, 2026-12-05) and the Done group is
  -- folded under it)
  -- the library books (Library.lua): a line of their own, followed on the tracker
  local books = RG.LibraryPlan and RG.LibraryPlan()
  local function bookRow()
    n = n + 1
    local row = getRow(n)
    local got = math.min(RG.LIBRARY.need, books.total)
    setItem(row, nil, nil, "Library Books", "4 rewards for 35 books from all over the world", "",
      (books.finished and GREEN or GREY) .. (books.finished and "Done" or (got .. " of " .. RG.LIBRARY.need .. " books")) .. "|r", books.finished and "green" or nil, nil, true)
    row.icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
    row.tip = "|cffffffffLibrary Books|r\n" .. GREY .. "Find books lying around the world and hand them in to " .. books.side.librarian[4] .. " in " .. books.side.city ..
      ". You pick a reward at 10, 20, 25 and 35 of them.|r\n\n" .. GOLD .. "Click:|r follow it on the tracker"
    row.onClick = function() RG.SetMiscLine("books"); RG.RefreshUI() end
  end
  local open
  local left = #todo + ((books and not books.finished) and 1 or 0)
  if left > 0 then
    n, open = RG.UIKit.fold(n, "miscFold", "todo", "To do  \194\183  " .. left, false)
    if open then
      if books and not books.finished then bookRow() end
      lineRows(todo)
    end
  elseif #done > 0 then
    n = n + 1; RG.UISeal(getRow(n), "Every quest line finished", #done .. " of " .. #done)
  end
  local finished = #done + ((books and books.finished) and 1 or 0)
  if finished > 0 then
    n, open = RG.UIKit.fold(n, "miscFold", "done", "Done  \194\183  " .. finished, true)
    if open then
      if books and books.finished then bookRow() end
      lineRows(done)
    end
  end
  return n
end

-- Professions > Fishing and Cooking: the fishing guide (where to fish now, goals, milestones, catches, poles and lures,
-- everything fishing brings up) and the fish that level Cooking, under the profession's own Now and Route to 300.
-- ProfPage.lua calls it for the open profession. Each part folds, remembered with the Professions page's other folds.
-- (The fishing switches and buttons are in Settings, Professions & fishing.)
-- only: draw just these parts ({ gear = true, ... }; the Professions page's tabs each show some), bare: with no folding
-- label over them (a tab that is one part)
local function fishBody(n, which, only)
  local p = RG.Professions()
  local fsk = (p.Fishing and p.Fishing.rank) or 0
  local csk = (p.Cooking and p.Cooking.rank) or 0
  local ORANGE = "|cffff8040"
  local fishing = which == "Fishing"
  local function part(key, label, foldedAtFirst)
    if only and not only[key] then return false end
    if only and only.bare then return true end
    local open
    n, open = RG.UIKit.fold(n, "profFold", which .. "#" .. key, label, foldedAtFirst)
    return open
  end
  -- a quiet "+ more / fewer" line under a list
  local function foldLine(open, text, key)
    n = n + 1
    setStep(getRow(n), "", GREY .. (open and "Show fewer" or text) .. "|r", false, function() state[key] = not open; RG.RefreshUI() end)
    rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
  end
  local z, zoneName = RG.FishZone()
  if fishing and part("now", "Right now", false) then
    -- (the next rank is a step under Now, and on the panel)
    if RG.Pages then n = RG.Pages.fishMap(n) end
    n = n + 1
    if z then
      local pill = z.status == "all" and (GREEN .. "Every fish bites|r") or (z.status == "some" and (GOLD .. "Some get away|r") or (RED .. "Too low|r"))
      setItem(getRow(n), nil, nil, "|cffffffff" .. z.zone .. "|r" .. GREY .. string.format("   fishing starts at %d, every fish bites at %d|r", math.max(1, z.min), z.full),
        string.format("Your skill %d%s%s = %d.%s", z.skill, z.pole > 0 and (" + pole " .. z.pole) or "", z.lure and (" + lure " .. z.lure) or "", z.eff,
          z.status ~= "all" and (" A lure (+25 to +100) closes the gap.") or "") .. GREY .. "  Zone skill levels follow Wowhead's WoW Forever beta table (the same as Classic); Blizzard hasn't confirmed them.|r", pill, "", z.status == "all" and "green" or nil)
    else
      setItem(getRow(n), nil, nil, "|cffffffff" .. (zoneName ~= "" and zoneName or "This zone") .. "|r", "No fishing level known for this zone.", "", "")
    end
    rows[n].icon:SetTexture("Interface\\Icons\\INV_Misc_Fish_02")
    local pool = RG.NearestPool and RG.NearestPool()
    if pool then
      n = n + 1
      setItem(getRow(n), nil, nil, "|cffffffffNearest pool: " .. pool.name .. "|r", pool.where .. GREY .. "  ·  /wp pool|r", GOLD .. "Guide me|r", "", nil, nil, true)
      rows[n].icon:SetTexture("Interface\\Icons\\INV_Misc_Fish_06")
      local wp = pool.wp
      rows[n].onClick = function() RG.Follow(wp) end
      rows[n].tip = "Click to pin the nearest pool cluster and turn the arrow on."
    end
    local s = RG.FishSession()
    if s and s.catches > 0 then
      n = n + 1
      local top = {}
      for id, c in pairs(s.items) do top[#top + 1] = { id = id, c = c } end
      table.sort(top, function(a, b) return a.c > b.c end)
      local parts = {}
      for i = 1, math.min(3, #top) do parts[#parts + 1] = (itemName(top[i].id) or "?") .. " x" .. top[i].c end
      setItem(getRow(n), nil, nil, string.format("|cffffffffThis session: %d fish|r", s.catches) .. (s.perHour and (GREY .. "   " .. s.perHour .. " per hour|r") or ""),
        table.concat(parts, ", "), s.gained > 0 and (GREEN .. "+" .. s.gained .. " skill|r") or "", (s.value or 0) > 0 and ("|cffffffff" .. RG.FishMoney(s.value) .. "|r" .. (s.goldPerHour and (GREY .. "  ·  " .. RG.FishMoney(s.goldPerHour) .. "/hr|r") or "")) or "")
      rows[n].icon:SetTexture("Interface\\Icons\\INV_Misc_Fish_14")
    end
  end
  -- goals: Artisan, the Extravaganza, your camp
  local pg = fishing and RG.FishPagle and RG.FishPagle()
  local dst, dmin
  if fishing and RG.FishDerby then dst, dmin = RG.FishDerby() end
  local ct = fishing and RG.FishCampTip and RG.FishCampTip()
  if (pg or dst or ct) and part("goals", "Goals", false) then
    if pg then
      n = n + 1
      setItem(getRow(n), nil, nil, "|cffffffffArtisan Fishing: Nat Pagle's four fish|r", "Take Nat Pagle, Angler Extreme at Tidefury Cove, Dustwallow Marsh first: these fish only bite once you have it. Click a fish to pin where it bites.",
        (pg.done == 4 and GREEN or GOLD) .. pg.done .. " / 4|r", "", pg.done == 4 and "green" or "gold")
      rows[n].icon:SetTexture("Interface\\Icons\\INV_Misc_Fish_31")
      for _, f in ipairs(pg.list) do
        n = n + 1
        local name, link, quality = itemName(f.id)
        setItem(getRow(n), f.id, link, name, GREY .. f.where .. "|r", f.have > 0 and (GREEN .. "Got it|r") or (GREY .. "Not yet|r"), "", nil, quality, true)
        if f.wp then local wp = f.wp; rows[n].onClick = function() RG.Follow(wp) end; rows[n].tip = "Click to pin where it bites and turn the arrow on." end
      end
    end
    if dst then
      n = n + 1
      local h, m = math.floor(dmin / 60), dmin % 60
      local when = (h >= 24 and (math.floor(h / 24) .. " d " .. (h % 24) .. " h") or (h > 0 and (h .. " h " .. m .. " min") or (m .. " min")))
      local tf, school = 0, nil
      if RG.FishTastyfish then tf, school = RG.FishTastyfish() end
      local sub = dst == "on" and ("Speckled Tastyfish: " .. tf .. " / 40. Turn in 40 to Riggle Bassbait in Booty Bay to win; every 5 also pay out at Jang.") or
        ("Sundays from 2 pm server time in Stranglethorn Vale." .. (tf > 0 and (" You have " .. tf .. " Speckled Tastyfish: Jang in Booty Bay pays out for every 5.") or ""))
      setItem(getRow(n), nil, nil, "|cffffffffStranglethorn Fishing Extravaganza|r", sub,
        dst == "on" and (GREEN .. "On: " .. h .. "h " .. m .. "m left|r") or (GREY .. "in " .. when .. "|r"), "", dst == "on" and "gold" or nil, nil, true)
      rows[n].icon:SetTexture("Interface\\Icons\\INV_Misc_Fish_30")
      rows[n].onClick = function() if school then RG.Follow(school) else state.fishDerby = not state.fishDerby; RG.RefreshUI() end end
      rows[n].onRightClick = function() state.fishDerby = not state.fishDerby; RG.RefreshUI() end
      rows[n].tip = (school and "Click to pin the Tastyfish schools. " or "") .. "Right-click for how it works and the prizes."
      if state.fishDerby then
        for _, line in ipairs(RG.FISH_DERBY) do
          n = n + 1; setStep(getRow(n), "", GREY .. line .. "|r", false, nil)
          rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
        end
      end
    end
    if ct then
      n = n + 1
      setItem(getRow(n), nil, nil, "|cffffffffYour " .. ct.name .. "|r", "Set it down where you fish: " .. ct.what .. ". Needs " .. ct.mats .. ".", GREY .. "Camp tab|r", "", nil, nil, true)
      rows[n].icon:SetTexture("Interface\\Icons\\INV_Misc_Fish_24")
      rows[n].onClick = function() state.profSub = state.profSub or {}; state.profSub.Fishing = "camp"; RG.RefreshUI() end
      rows[n].tip = "Click to open Fishing's Camp tab: its camp objects and what each needs."
    end
  end
  -- milestones: ranks, camp objects, fish caught
  local ms, msDone
  if fishing and RG.FishMilestones then ms, msDone = RG.FishMilestones() end
  if ms and part("milestones", "Fishing milestones  ·  " .. msDone .. " of " .. #ms, true) then
    local shownMs = 0
    for _, m in ipairs(ms) do
      -- (all of them when opened; otherwise what's done in the last rank reached, and the next few still to do)
      if state.fishMsAll or (not m.done and shownMs < 4) then
        do
          shownMs = shownMs + 1
          n = n + 1
          setItem(getRow(n), nil, nil, (m.done and GREY or "|cffffffff") .. m.name .. "|r", GREY .. (m.detail or "") .. "|r", m.done and (GREEN .. "Done|r") or (GOLD .. (m.need or "") .. "|r"), "", (not m.done and shownMs == 1) and "gold" or nil)
          rows[n].icon:SetTexture(m.done and "Interface\\RaidFrame\\ReadyCheck-Ready" or (m.kind == "rank" and "Interface\\Icons\\Trade_Fishing" or (m.kind == "camp" and "Interface\\Icons\\Spell_Fire_Fire" or "Interface\\Icons\\INV_Misc_Fish_02")))
          if m.wp then local wp = m.wp; rows[n].onClick = function() RG.PinWaypoint(wp) end; rows[n].tip = "Click to show " .. wp[4] .. " on the map." end
        end
      end
    end
    foldLine(state.fishMsAll, "+ every milestone, done ones too", "fishMsAll")
  end
  -- what this zone can bring up, and what is worth your time
  local best = fishing and RG.FishBest and RG.FishBest()
  local mine, myN = nil, 0
  if best and RG.FishMyRates then mine, myN = RG.FishMyRates(best.zone) end
  if myN < 20 then mine = nil end   -- (too few catches to say)
  if best and part("here", "What you can catch here  ·  " .. best.zone .. GREY .. "  (about " .. RG.FishMoney(best.perCatch) .. " per catch" .. (mine and (", your " .. myN .. " catches here in brackets") or "") .. ")|r", false) then
    local shown = 0
    for _, e in ipairs(best.list) do
      if shown >= 8 then break end
      shown = shown + 1
      n = n + 1
      local name, link, quality = itemName(e.id)
      local pill = (e == best.bestEv and e.ev > 0) and (GREEN .. "Worth the most|r") or (e == best.bestValue and e.value > 0 and (GOLD .. "Priciest fish|r")) or ""
      setItem(getRow(n), e.id, link, name .. GREY .. string.format("   %.1f%% of catches", e.chance) .. (mine and string.format("  (you: %d%%)", math.floor((mine[e.id] or 0) + 0.5)) or "") .. "|r", e.value > 0 and ("Worth " .. RG.FishMoney(e.value) .. GREY .. " each (" .. (e.src == "AH" and "auction house" or "vendor") .. ")  ·  about " .. RG.FishMoney(e.ev) .. " per catch|r") or (GREY .. "No price yet: scan the auction house|r"), pill, "", pill ~= "" and "gold" or nil, quality, true)
    end
  end
  -- your fishing trips
  local trips = fishing and RG.FishTrips and RG.FishTrips() or {}
  if #trips > 0 and part("trips", "Your fishing trips  ·  " .. #trips .. " kept", true) then
    local shownT = state.fishTripsAll and #trips or math.min(3, #trips)
    for i = 1, shownT do
      local t = trips[i]
      n = n + 1
      local ago = time() - (t.t or 0)
      local when = t.live and "now" or (ago < 3600 and (math.floor(ago / 60) .. " min ago") or (ago < 86400 and (math.floor(ago / 3600) .. " h ago") or (math.floor(ago / 86400) .. " days ago")))
      local topName = t.top and itemName(t.top)
      setItem(getRow(n), nil, nil, (t.live and GOLD or "|cffffffff") .. (t.zone or "Fishing") .. "|r" .. GREY .. "   " .. when .. "  ·  " .. t.mins .. " min|r",
        t.catches .. " fish" .. (topName and (GREY .. ", most of all " .. topName .. "|r") or "") .. (t.gained > 0 and (GREEN .. "  ·  +" .. t.gained .. " skill|r") or ""),
        (t.value or 0) > 0 and (GOLD .. RG.FishMoney(t.value) .. "|r") or "", t.live and (GREEN .. "On now|r") or "", t.live and "gold" or nil, nil, true)
      rows[n].icon:SetTexture(t.top and (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(t.top)) or "Interface\\Icons\\INV_Misc_Fish_14")
    end
    if #trips > 3 then foldLine(state.fishTripsAll, "+ " .. (#trips - 3) .. " more trips", "fishTripsAll") end
  end
  -- catch log
  local flog = fishing and RG.db.fish and RG.db.fish.log
  if flog and #flog > 0 and part("log", string.format("Catch log  ·  all time %s", RG.FishMoney(RG.db.fish.goldTotal or 0)), true) then
    local shownLog = state.fishLogAll and math.min(30, #flog) or math.min(5, #flog)
    for i = 1, shownLog do
      local e = flog[i]
      n = n + 1
      local name, link, quality = itemName(e.id)
      local ago = time() - (e.t or 0)
      local when = ago < 90 and "just now" or (ago < 5400 and (math.floor(ago / 60) .. " min ago") or (math.floor(ago / 3600) .. " h ago"))
      local adv, advTip
      if RG.FishAdvice then adv, advTip = RG.FishAdvice(e.id) end
      setItem(getRow(n), e.id, link, name .. GREY .. "   x" .. (e.qty or 1) .. "|r", GREY .. (e.zone or "") .. "  ·  " .. when .. "|r" .. (adv and ("  ·  " .. adv) or ""), (e.v or 0) > 0 and (GOLD .. RG.FishMoney((e.v or 0) * (e.qty or 1)) .. "|r") or "", "", nil, quality, true)
    end
    if #flog > 5 then foldLine(state.fishLogAll, "+ " .. (math.min(30, #flog) - 5) .. " more catches", "fishLogAll") end
  end
  -- Cooking: the raw fish in your bags that still give skill
  local cook, total
  if not fishing then cook, total = RG.CookNow() end
  if not fishing and not RG.db.cookRecipes then
    if part("cookNow", "Cook these at your campfire", false) then
      n = n + 1; setItem(getRow(n), nil, nil, GOLD .. "Open your Cooking window once|r", "Then Waypath+ knows your recipes and shows which fish in your bags still give Cooking skill.", "", "", nil, nil, true)
    end
  elseif not fishing and total > 0 and part("cookNow", string.format("Cook these at your campfire  ·  %d raw fish still give skill", total), false) then
    for _, e in ipairs(cook) do
      n = n + 1
      local name, link, quality = itemName(e.c.id)
      local col = e.st == "optimal" and ORANGE or (e.st == "medium" and "|cffffff00" or GREEN)
      setItem(getRow(n), e.c.id, link, name .. GREY .. "  x" .. e.have .. "|r", "Cook into " .. e.c.dish, col .. (e.st == "optimal" and "Skill every cook" or (e.st == "medium" and "Skill most cooks" or "Skill sometimes")) .. "|r", "", nil, quality, true)
    end
  end
  -- (where to fish for your skill is Fishing's Route to 300, in ProfPage.lua)
  -- Cooking: fish to catch and cook
  local night = RG.FishNight()
  if not fishing and part("fishCook", string.format("Fish to catch and cook  ·  it's %s on the server", night and "night" or "day"), false) then
    -- a table: the fish, where to catch it, the Cooking skill, and how it stands for you. A click shows the fish in
    -- the panel: what it cooks into and who sells the recipe (every row was two wrapped lines of all of it: the
    -- review of 2026-12-09)
    -- (its columns fit what's in them, ProfPage.lua's table: the names and the skills whole, the place cut if any)
    local body = {}
    for _, c in ipairs(RG.FISH_COOK) do
      if c.cook <= csk + 75 or c.ret then
        local name, link, quality = itemName(c.id)
        local have = RG.ItemCount(c.id)
        local cst = RG.CookState(c.dish)
        local pill
        if c.time == "night" and not night then pill = GREY .. "Night only|r"
        elseif c.time == "day" and night then pill = GREY .. "Day only|r"
        elseif fsk < c.fish then pill = GREY .. "Fishing " .. c.fish .. "|r"
        elseif csk < c.cook then pill = GREY .. "Cooking " .. c.cook .. "|r"
        elseif cst == "optimal" or cst == "medium" or cst == "easy" then pill = GREEN .. "Levels Cooking|r"
        elseif cst == "trivial" then pill = GREY .. "No more skill|r"
        elseif cst == "missing" then pill = GOLD .. "Get the recipe|r"
        else pill = "" end
        local qc = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
        local cid = c.id
        body[#body + 1] = { cells = { ((c.ret and GOLD) or (qc and qc.hex) or "|cffffffff") .. tostring(name) .. "|r" .. (have > 0 and (GREY .. "  x" .. have .. "|r") or ""),
            GREY .. tostring(c.where or "") .. "|r", GREY .. c.cook .. "|r", pill },
          o = { icon = itemIcon(c.id), itemID = c.id, picked = state.fishPick == cid,
            fn = function() state.fishPick = (state.fishPick ~= cid) and cid or nil; RG.RefreshUINow() end,
            tip = tostring(name) .. " cooks into " .. tostring(c.dish) .. ".\n" .. tostring(c.where or "") .. (c.season and ("\n" .. c.season .. " only.") or "") .. "\n\nClick: the recipe's sellers and the rest, in the panel." } }
      end
    end
    if #body > 0 then n = RG.ProfPage.fitTable(n, { false, false, true, true }, { "Fish", "Where", "Skill", "" }, body, { icon = true, flex = 2 }) end
  end
  if not fishing then return n end
  -- a grey "+ more / hide" line under a list
  local function moreLine(open, count, what, key)
    n = n + 1
    setStep(getRow(n), "", GREY .. (open and "Show fewer" or ("+ " .. count .. " " .. what)) .. "|r", false, function() state[key] = not open; RG.RefreshUI() end)
    rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
  end
  -- gear: what you have and what you can use now; the rest folds away
  if part("gear", "Poles, lures and fishing gear", false) then
    -- three groups that fold: poles, lures, the rest. In each the best one you have that your skill can use is marked
    -- (it was one flat list of every kind: the review of 2026-12-09).
    local GROUPS_ = { { "pole", "Poles", false }, { "lure", "Lures", false }, { "gear", "Other fishing gear", true } }
    for _, grp in ipairs(GROUPS_) do
      local list, best, bestBonus = {}, nil, -1
      for _, g in ipairs(RG.FISH_GEAR) do
        if g.kind == grp[1] then
          list[#list + 1] = g
          local usable = not g.skill or g.skill <= math.max(fsk, 1)
          if RG.ItemCount(g.id, true) > 0 and usable and (g.bonus or 0) > bestBonus then best, bestBonus = g, g.bonus or 0 end
        end
      end
      local open = false
      if #list > 0 then n, open = RG.UIKit.fold(n, "profFold", "Fishing#gear:" .. grp[1], grp[2] .. "  ·  " .. #list, grp[3]) end
      if open then
        for _, g in ipairs(list) do
          n = n + 1
          local name, link, quality = itemName(g.id)
          local have = RG.ItemCount(g.id, true)
          local pill
          if g == best then pill = GOLD .. "Best you have|r"
          elseif have > 0 then pill = GREEN .. (g.kind == "lure" and ("You have " .. have) or "You have it") .. "|r"
          elseif g.skill and fsk < g.skill then pill = GREY .. "Fishing " .. g.skill .. "|r"
          else pill = "" end
          setItem(getRow(n), g.id, link, name .. GREY .. "   +" .. g.bonus .. (g.mins and (" for " .. g.mins .. " min") or "") .. "|r", g.how, pill, "", (g == best and "gold") or (have > 0 and "green") or nil, quality, true)
        end
      end
    end
  end
  -- everything fishing can bring up
  local FL = RG.FISH_LOOT
  local idx = FL and RG.FishLootIndex()
  if idx and part("loot", "Everything fishing can bring up", true) then
    state.fishOpen = state.fishOpen or {}
    local function note(text)
      n = n + 1; setStep(getRow(n), "", text, false, nil)
      rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
    end
    local function lootName(id)
      local name, link, quality = RG.ItemInfo(id)
      if not name then
        RG.RequestItem(id)
        local info = FL.info[id]
        return GREY .. (info and info[1] or ("Item " .. id)) .. "|r", nil, info and info[3]
      end
      local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
      return (c and c.hex or "|cffffffff") .. name .. "|r", link, quality
    end
    local function plain(id) local info = FL.info[id]; return info and info[1] or ("Item " .. id) end
    local function pct(p) return p >= 10 and string.format("%d%%", math.floor(p + 0.5)) or (p >= 1 and string.format("%.1f%%", p) or string.format("%.2f%%", p)) end
    local function pillFor(p) return (p >= 20 and GREEN or (p >= 5 and GOLD or GREY)) .. pct(p) .. "|r" end
    local function holds(id, limit)
      local c = FL.contents[id]
      if not c then return nil end
      local t = {}
      for i = 1, math.min(limit, #c) do t[#t + 1] = plain(c[i][1]) .. " " .. pct(c[i][2]) end
      return table.concat(t, ", ") .. (#c > limit and (", +" .. (#c - limit) .. " more") or "")
    end
    -- item row: where it comes from, at what skill, and what a container holds
    local function lootRow(e, chance)
      local nm, link, quality = lootName(e.id)
      local where = {}
      for i = 1, math.min(3, #e.zones) do where[#where + 1] = e.zones[i][1] .. " " .. pct(e.zones[i][2]) end
      local extra = #e.zones - 3
      local sub = (#where > 0 and ("Where: " .. table.concat(where, ", ") .. (extra > 0 and (" and " .. extra .. " more zone" .. (extra > 1 and "s" or "")) or "")) or "")
      if #e.pools > 0 then sub = sub .. (sub ~= "" and "  ·  " or "") .. "Pool: " .. e.pools[1][1].name .. (#e.pools > 1 and (" +" .. (#e.pools - 1)) or "") end
      if e.skill then sub = sub .. "  ·  starts at skill " .. e.skill end
      local h = holds(e.id, 6)
      if h then sub = sub .. "\nHolds: " .. h end
      n = n + 1
      local seenHere = zoneName and RG.FishLearned and RG.FishLearned(zoneName, e.id) and chance ~= nil
      if seenHere then sub = "|cff66dd88You caught this here|r" .. (sub ~= "" and ("  ·  " .. sub) or "") end
      setItem(getRow(n), e.id, link, nm, sub, seenHere and (GREEN .. "caught|r") or pillFor(chance or e.best), "", nil, quality, true)
      local tip = { "Where it comes from (chance per catch):" }
      for _, z in ipairs(e.zones) do
        local full = RG.FISH_ZONES[z[1]]
        tip[#tip + 1] = z[1] .. "  " .. pct(z[2]) .. (full and ("  (skill " .. math.max(1, full - 95) .. "+, every fish bites at " .. full .. ")") or "")
      end
      for _, p in ipairs(e.pools) do tip[#tip + 1] = "Pool: " .. p[1].name .. "  " .. pct(p[2]) .. "  (" .. p[1].spots[1][4] .. ")" end
      local hh = holds(e.id, 20)
      if hh then tip[#tip + 1] = "\nHolds: " .. hh end
      rows[n].tip = table.concat(tip, "\n")
      local pool = e.pools[1] and e.pools[1][1]
      if pool and pool.spots[1] then local wp = pool.spots[1]; rows[n].onClick = function() RG.PinWaypoint(wp) end end
    end
    note(GREY .. "Chances are per catch, from the game's fishing loot tables (WoW Forever's own numbers aren't published). Hover a row for every zone; click a pool to pin it on your map.|r")
    -- this zone
    local here = FL.zones[zoneName or ""]
    if here then
      note("|cffffffffIn " .. zoneName .. " you can catch:|r")
      for _, c in ipairs(here) do
        local e = idx.byId[c[1]]
        if e then lootRow(e, c[2]) end
      end
    end
    -- groups, closed until you open them
    local CATS = { { "fish", "Fish and cooking ingredients" }, { "container", "Chests, crates, trunks, clams and bottles" },
      { "material", "Materials, water and other catches" }, { "misc", "Potions and miscellaneous" }, { "gear", "Gear" }, { "junk", "Junk" } }
    for _, cat in ipairs(CATS) do
      local lst = idx.byKind[cat[1]]
      if lst and #lst > 0 then
        local open = state.fishOpen[cat[1]]
        n = n + 1
        setStep(getRow(n), "", GOLD .. (open and "- " or "+ ") .. cat[2] .. "|r" .. GREY .. "  " .. #lst .. "|r", false,
          function() state.fishOpen[cat[1]] = not open; RG.RefreshUI() end)
        rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
        if open then for _, e in ipairs(lst) do lootRow(e) end end
      end
    end
    -- pools
    local open = state.fishOpen.pools
    n = n + 1
    setStep(getRow(n), "", GOLD .. (open and "- " or "+ ") .. "Pools, schools, wreckage and fishing spots|r" .. GREY .. "  " .. #FL.pools .. "|r", false,
      function() state.fishOpen.pools = not open; RG.RefreshUI() end)
    rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
    if open then
      for _, p in ipairs(FL.pools) do
        local first = p.items[1]
        local gives = {}
        for i = 1, math.min(4, #p.items) do gives[#gives + 1] = plain(p.items[i][1]) .. " " .. pct(p.items[i][2]) end
        local where = {}
        for i = 1, math.min(3, #p.spots) do where[#where + 1] = p.spots[i][4] end
        n = n + 1
        local spot = p.spots[1]
        setItem(getRow(n), first and first[1] or nil, nil, "|cffffffff" .. p.name .. "|r", "Gives: " .. table.concat(gives, ", ") .. (#p.items > 4 and (", +" .. (#p.items - 4) .. " more") or "") .. "\nWhere: " .. table.concat(where, "; "),
          first and pillFor(first[2]) or "", "", nil, nil, true)
        local tip = { "Gives (chance per catch):" }
        for _, c in ipairs(p.items) do tip[#tip + 1] = plain(c[1]) .. "  " .. pct(c[2]) end
        tip[#tip + 1] = "\nWhere:"
        for _, sp in ipairs(p.spots) do tip[#tip + 1] = sp[4] end
        rows[n].tip = table.concat(tip, "\n") .. "\n\nClick to show the nearest cluster on the map."
        rows[n].onClick = function() RG.PinWaypoint(spot) end
      end
    end
  end
  -- sell
  if part("sell", "Fish other professions buy", true) then
    for _, f in ipairs(RG.FISH_SELL) do
      n = n + 1
      local name, link, quality = itemName(f.id)
      setItem(getRow(n), f.id, link, name, f.note, "", RG.PriceText(f.id) or "", nil, quality, true)
    end
  end
  -- lifetime
  local d = RG.db.fish
  if d and (d.total or 0) > 0 and part("lifetime", string.format("Since you installed Waypath+: %d catches", d.total), true) then
    local top = {}
    for id, c in pairs(d.caught or {}) do top[#top + 1] = { id = id, c = c } end
    table.sort(top, function(a, b) return a.c > b.c end)
    local parts = {}
    for i = 1, math.min(5, #top) do parts[#parts + 1] = (itemName(top[i].id) or "?") .. " " .. top[i].c end
    n = n + 1; setStep(getRow(n), "", table.concat(parts, "  ·  "), false, nil)
    rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
  end
  return n
end
RG.UIKit.fishBody = fishBody

function RENDER.group()
  local n = 0
  local inGroup = (GetNumGroupMembers and GetNumGroupMembers() or 0) > 1
  -- how grouping is going for you
  local solo, grp, st, gt = RG.XPModes(5)
  n = n + 1
  local verdict, pill
  if solo and grp then
    local d = (grp - solo) / solo
    verdict = string.format("Grouped %s%.1fk XP/hr|r vs solo %s%.1fk|r over your last 5 levels.", GOLD, grp / 1000, GOLD, solo / 1000)
    pill = d >= 0.05 and (GREEN .. string.format("Grouping +%d%%", math.floor(d * 100 + 0.5)) .. "|r") or (d <= -0.05 and (GOLD .. string.format("Solo +%d%%", math.floor(-d / (1 + d) * 100 + 0.5)) .. "|r") or (GREY .. "About even|r"))
  else
    verdict = string.format("Keep playing: Waypath+ compares solo and grouped XP/hr once it has 10 minutes of each (now %dm solo, %dm grouped).", math.floor((st or 0) / 60), math.floor((gt or 0) / 60))
  end
  setItem(getRow(n), nil, nil, inGroup and string.format("|cffffffffIn a party of %d|r", GetNumGroupMembers()) or "|cffffffffPlaying solo|r", verdict, pill or "", "", "gold")
  rows[n].icon:SetTexture("Interface\\Icons\\INV_Misc_GroupLooking")

  if inGroup and RG.IsClass("PALADIN") then
    -- paladin duties
    n = n + 1; setHeader(getRow(n), "Your paladin duties")
    local aura = RG.MyAura and RG.MyAura()
    n = n + 1
    setItem(getRow(n), nil, nil, "|cffffffffAura|r", aura and ("You're running " .. aura .. ". Retribution adds damage; switch to Devotion if the tank struggles.") or "No Aura on. Turn on Retribution Aura (or Devotion for a shaky tank).",
      aura and (GREEN .. "On|r") or (GOLD .. "Turn one on|r"), "", aura and "green" or nil, nil, true)
    rows[n].icon:SetTexture("Interface\\Icons\\Spell_Holy_DevotionAura")
    for i = 1, 4 do
      local u = "party" .. i
      if RG.SafeCall(UnitExists, u) then
        n = n + 1
        local mine = RG.MyBlessingOn and RG.MyBlessingOn(u)
        local _, class = RG.SafeUnit(UnitClass, u)
        local cc = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        local name = (cc and string.format("|cff%02x%02x%02x", cc.r * 255, cc.g * 255, cc.b * 255) or "|cffffffff") .. (RG.SafeName(u) or u) .. "|r"
        local hpNow, hpMax = RG.SafeUnit(UnitHealth, u), RG.SafeUnit(UnitHealthMax, u)
        local hp = (hpNow and hpMax and hpMax > 0) and math.floor(hpNow / hpMax * 100) or nil
        setItem(getRow(n), nil, nil, name .. GREY .. "   level " .. (RG.SafeUnit(UnitLevel, u) or "?") .. "|r", mine and ("Has your " .. mine) or ("Suggested: " .. RG.SuggestBlessing(u)),
          mine and (GREEN .. "Blessed|r") or (GOLD .. "Needs a Blessing|r"), (hp and (GREY .. hp .. "% health|r") or ""), mine and "green" or nil, nil, true)
        rows[n].icon:SetTexture("Interface\\Icons\\Spell_Holy_FistOfJustice")
      end
    end
  end
  -- quests
  local qs = RG.GroupQuestInfo()
  local any = false
  for _, q in ipairs(qs) do
    local groupTag = q.tag and (q.tag:find("Group") or q.tag:find("Elite") or q.tag:find("Dungeon"))
    if inGroup or groupTag then
      if not any then n = n + 1; setHeader(getRow(n), inGroup and "Quests and who has them  ·  click to share" or "Group quests in your log"); any = true end
      n = n + 1
      local sub
      if inGroup then
        sub = (#q.have > 0 and (GREEN .. "Has it: " .. table.concat(q.have, ", ") .. "|r") or "") .. ((#q.have > 0 and #q.missing > 0) and GREY .. "  ·  |r" or "") .. (#q.missing > 0 and (GOLD .. "Missing: " .. table.concat(q.missing, ", ") .. "|r") or "")
      else sub = GREY .. "Easier with a group. See Find a group below.|r" end
      local pill = q.complete and (GREEN .. "Ready to turn in|r") or (groupTag and (GOLD .. q.tag .. "|r") or "")
      setItem(getRow(n), nil, nil, RG.LevelTag(q.level or RG.QuestLevel(q.title)) .. "|cffffd100" .. q.title .. "|r", sub, pill, (inGroup and #q.missing > 0) and (GOLD .. "Share|r") or "", nil, nil, true)
      rows[n].icon:SetTexture(136797)
      local id, title = q.id, q.title
      if inGroup and #q.missing > 0 then
        rows[n].onClick = function() RG.ShareQuest(id) end
        rows[n].onRightClick = function() RG.OpenQuest(title, id) end
        rows[n].tip = "Click to share this quest with your party. Right-click: open it in your quest log."
      else
        rows[n].onClick = function() RG.OpenQuest(title, id) end
        rows[n].tip = "Click to open it in your quest log."
      end
    end
  end
  -- find a group
  local sug = RG.GroupSuggestions()
  if #sug > 0 then
    n = n + 1; setHeader(getRow(n), "Find a group  ·  click to post in LookingForGroup")
    for _, sgg in ipairs(sug) do
      n = n + 1
      setItem(getRow(n), nil, nil, (sgg.kind == "dungeon" and "|cffa58bd8" or "|cffffd100") .. sgg.name .. "|r", GREY .. (sgg.note or "") .. "|r  ·  \"" .. RG.LFGMessage(sgg.name) .. "\"", GOLD .. "Post LFG|r", "", nil, nil, true)
      rows[n].icon:SetTexture(sgg.kind == "dungeon" and 136058 or 136797)
      local what = sgg.name
      rows[n].onClick = function() RG.PostLFG(what) end
      rows[n].tip = "Click to post: " .. RG.LFGMessage(what)
    end
  end
  -- dungeon runs
  local runs = RG.db.runs or {}
  n = n + 1; setHeader(getRow(n), #runs > 0 and "Dungeon runs" or "Dungeon runs  ·  run a dungeon and Waypath+ reports it here")
  for i = 1, math.min(10, #runs) do
    local r = runs[i]
    n = n + 1
    setItem(getRow(n), nil, nil, "|cffa58bd8" .. r.name .. "|r" .. GREY .. "   level " .. (r.level or "?") .. "  ·  " .. ago(r.t) .. "|r",
      string.format("%s  ·  %d kills  ·  %d deaths  ·  %.1fk XP/hr", RG.FormatDuration and RG.FormatDuration(r.dur) or "", r.kills or 0, r.deaths or 0, (r.xpHr or 0) / 1000),
      (#(r.loot or {}) > 0) and (GREEN .. #r.loot .. " loot|r") or "", "", nil, nil, true)
    rows[n].icon:SetTexture(136058)
    if r.loot and #r.loot > 0 then rows[n].tip = "Loot: " .. table.concat(r.loot, ", ") end
  end
  return n
end

-- ---------------------------------------------------------------------------
-- Settings: the categories down the left, a row a setting (its name and its control), and the panel at the right
-- saying what the setting you point at does and where else it can be changed. Long groups fold (Fishing, and the
-- leveling reminders once you're at the top level); a row that isn't for this character (another class's reminder,
-- a profession you don't have, an add-on you don't run) is left out. The user's pick of 2026-12-05: option A with
-- folds, and the moves, merges and removals of the "what goes where" board.
-- ---------------------------------------------------------------------------
local INK = "|cffe8dcc2"
-- a setting's short name, what it does (the panel's line), and where else it can be changed (the panel's "Also")
local SETTING_TEXT = {
  tracker = { "Show the tracker", "The quest tracker at the side of your screen." },
  smart = { "Pick the zone for me", "The Ordered Guide picks the zone that suits your level, where you are and your quest log. Off: the route's own order.", "/wp smart" },
  smartStepOrder = { "Start with the step I'm on", "In a zone, the step with quests you already have, or the one you're standing at, comes first. Off: the guide's order." },
  trackerItems = { "Quest item buttons", "A button beside a quest whose item you use (a horn, a vial)." },
  fishTracker = { "Fishing panel on the tracker", "Your skill, lure and catches on the tracker while you fish." },
  dungeonHelper = { "Dungeon upgrades", "In a dungeon, the upgrades it can drop for you, by boss, on the tracker." },
  trackerLocked = { "Lock in place", "So the tracker can't be dragged by accident." },
  profQuests = { "Starter quests in my route", "Puts profession quests like Camping 101 and Craftsman's Writ in the route." },
  autoQuest = { "Accept and hand in quests", "Automatically. Grey quests and ones that cost gold are left to you.", "Hold Shift at a quest giver to pause it." },
  questUpgradeMarks = { "Mark upgrade rewards", "Quests whose reward is an upgrade for you, on the tracker, the route and the quest log." },
  newQuests = { "New quests nearby", "Quests you can pick up close to you, on the tracker." },
  nameplateAlert = { "Quest mobs nearby", "Tells you when a mob you need for a quest shows up." },
  targetMacro = { "Quest target macro", "Keeps a WaypathTarget macro up to date with the quest mobs you still need.", "Put it on a bar from /macro and bind a key: targeting reaches farther than nameplates." },
  smartPlan = { "Plan the quest trip", "The arrow picks the best next stop for the quests in your log." },
  mapClicks = { "Map clicks move the arrow", "Quests picked on the map, minimap Ctrl-click, and Questie and TomTom pins." },
  walkRoutes = { "Walk round obstacles", "The arrow leads you round mountains, cliffs and walls, and through the floors of the Undercity, Ironforge and Orgrimmar. Not in caves or Thunder Bluff yet." },
  travelTips = { "Travel tips", "How to get there when the guide sends you to another zone." },
  fpNudge = { "Flight path reminders", "When you walk past a flight path you haven't learned." },
  efficiency = { "Efficiency tips", "Quests worth no XP, turn-ins to batch, rested XP." },
  talentReminder = { "Talent points", "A reminder when you have points to spend." },
  pixWeekly = { "Weekly quest at 60", "Pix Xizzix's In Demand quest in Booty Bay: a line on the tracker and here until you've picked it up this week." },
  wellFed = { "Well Fed", "A reminder to eat for Well Fed (+5% XP while leveling)." },
  campReminder = { "Make camp", "A reminder to set up camp for the 1-hour camp buff." },
  sleepingBag = { "Sleeping Bag", "A line on the tracker when Well-Rested has 10 minutes left or has run out, while you level with the bag." },
  reminders = { "Blessings and Seals", "A reminder when one is missing." },
  stoneReminder = { "Sharpen my weapon", "A reminder to use a sharpening stone or weightstone." },
  ammoReminder = { "Buy ammo", "A reminder to buy arrows or bullets while you're in town." },
  weaponTips = { "Weapon skill tips", "When a weapon's skill is far behind, and where to learn a weapon type you just got." },
  bagArrows = { "Marks on bag icons", "Green: an upgrade for you. Light: a piece for your 2nd spec." },
  upgradeToast = { "Upgrade pop-up", "When you get a gear upgrade." },
  specSwap = { "Swap gear with my spec", "Offers to swap gear when you change to or from your 2nd spec." },
  groupDuties = { "Group helper", "In a party: buff and aura reminders, shared quests, LFG posts." },
  groupAlerts = { "Group alerts", "A party member to dispel, or one about to die." },
  shareObjective = { "Share my objective", "Tells your party what you're working on." },
  arcadeToasts = { "Friends' cards", "Shows cards your friends pull and show off." },
  fieldGuideToasts = { "Field Guide rares", "Tells you when a rare for your Field Guide is nearby." },
  mineReminder = { "Find Minerals", "A reminder to turn it on." },
  profReminder = { "Trainers nearby", "A reminder to pick up professions when you're near their trainers." },
  profTips = { "Profession reminders", "A new ore or herb, train before the cap, gathering behind your level." },
  profTooltip = { "Profession counts", "On item tooltips: how many your next profession steps need, and what your other characters hold." },
  profBuyButton = { "Buy materials button", "At a vendor, buys the materials for your next profession steps." },
  fishHudIdle = { "HUD when not fishing", "Keeps the HUD's middle button on screen when you're not fishing." },
  fishImmersive = { "Immersive fishing", "Hides the interface while you fish. Moving, Esc or Enter brings it back." },
  fishSound = { "Loud bobber splash", "Music and ambience are muted while you fish." },
  fishRecast = { "Bobber gone alert", "A ding and a screen flash when it's time to cast again." },
  fishAutoLoot = { "Auto-loot while fishing", "Your catch goes straight to your bags; your own setting comes back 30 seconds after your last cast." },
  fishDoubleRight = { "Double-right-click to cast", "With your pole in your hands, two quick right-clicks on the world cast Fishing. Your right button is back to normal a moment later, and in any fight." },
  fishCombatSwap = { "Weapons back in a fight", "When a fight starts while you hold your fishing pole." },
  fishCampTip = { "Fishing Rack reminder", "Set down your Fishing Rack or Hut when you start fishing." },
  sellJunk = { "Sell junk", "Sells grey items at vendors." },
  autoRepair = { "Repair", "Repairs your gear at vendors." },
  bagReminder = { "Bags filling up", "A warning before your bags are full." },
  sortButton = { "Sort button", "On your bags and bank." },
  autoScan = { "Scan prices", "When you open the Auction House." },
  sharePrices = { "Share Auction House prices", "With other Waypath+ players, on a hidden channel: theirs fill in where you have none." },
  ahProgress = { "Scan progress", "Above the Auction House while it scans." },
  minimap = { "Minimap button", "The Waypath+ button on the minimap." },
  sounds = { "Sounds", "For pop-ups." },
  quietErrors = { "Catch errors quietly", "Waypath+ keeps its errors for you instead of showing them as they happen.", "/wp errors" },
  sharePrompt = { "Share reminders", "Now and then, when you have finds to share.", "/wp share" },
  learnShare = { "Help improve the guide", "Shares your quest order and timing (no names) with other Waypath+ players." },
  shareCompletion = { "Share my completion", "Your level, how complete this character is, its tier sets, two main professions and riding, for the Character leaderboards of your guild and other Waypath+ players. Off: you still see theirs.", "/wp completion" },
  tooltipAH = { "Auction House prices", "On item tooltips: what an item goes for on the Auction House, from your scans." },
}
local function refreshAll() if RG.RefreshTracker then RG.RefreshTracker() end; RG.RefreshUI() end
local function choiceOf(key, a, b) return { get = function() return RG.Opt(key) end, set = function(v) RG.db[key] = v; refreshAll() end, opts = { a, b } } end
-- (what This character is for: Level with the guide, Bank alt or Cards only)
function SET.roleNow()
  if RG.CardsOnly and RG.CardsOnly() then return "cards" end
  return (RG.CharMode and RG.CharMode() == "alt") and "alt" or "guide"
end
-- the controls that aren't a plain on/off switch (several stand for two or three switches: `keys`)
local SPECIAL = {
  accent = { kind = "swatch", name = "Accent colour", desc = "Headings, highlights and the arrow. It changes at once; a little text keeps its old colour until /reload." },
  arrowSize = { kind = "slider", name = "Arrow size", desc = "How big the arrow is.", also = "The mouse wheel over the arrow.", min = 50, max = 300, step = 10,
    get = function() return (RG.db.arrowScale or 1) * 100 end, set = function(v) if RG.SetArrowScale then RG.SetArrowScale(v / 100, true) end end },
  trackerSize = { kind = "slider", name = "Tracker size", desc = "How big the tracker is.", also = "Ctrl and the mouse wheel over the tracker.", min = 60, max = 160, step = 5,
    get = function() return (RG.db.trackerScale or 1) * 100 end, set = function(v) RG.db.trackerScale = v / 100; if RG.RefreshTracker then RG.RefreshTracker() end end },
  trackerAlpha = { kind = "slider", name = "Tracker background", desc = "How solid the tracker's background is.", also = "Alt and the mouse wheel over the tracker.", min = 15, max = 95, step = 5,
    get = function() return (RG.db.trackerAlpha or 0.85) * 100 end, set = function(v) RG.db.trackerAlpha = v / 100; if RG.RefreshTracker then RG.RefreshTracker() end end },
  textSize = { kind = "slider", name = "Text size", desc = "The text in this window.", also = "A- and A+ at the foot of this window.", min = 90, max = 170, step = 10, release = true,
    get = function() return (RG.db.textSize or 1.2) * 100 end, set = function(v) RG.db.textSize = v / 100; RG.RefreshUI() end },
  font = { kind = "choice", keys = { "trackerInter" }, name = "Tracker font", desc = "Waypath's modern font, or the game's own if the tracker's text ever looks blank." },
  spacing = { kind = "choice", keys = { "trackerRoomy" }, name = "Tracker spacing", desc = "The room between the tracker's lines." },
  length = { kind = "choice", keys = { "compactTracker" }, name = "Length", desc = "Short: quests near you first, the rest folded into a '+ More' row. Everything: every quest on the list." },
  fight = { kind = "choice", keys = { "trackerFade", "trackerCombatFold" }, name = "In a fight", desc = "What the tracker does while you're in combat.",
    opts = { { "stay", "Stay" }, { "fade", "Fade" }, { "fold", "Fold up" } },
    get = function() return RG.Opt("trackerCombatFold") and "fold" or (RG.Opt("trackerFade") and "fade" or "stay") end,
    set = function(v) RG.db.trackerCombatFold = v == "fold"; RG.db.trackerFade = v == "fade"; refreshAll() end },
  -- (the leveling route switch is this choice: off was My Quest Log, and picking a guide turned it back on)
  routeStyle = { kind = "cards", name = "What to follow", desc = "", also = "The menu at the top of the tracker.", keys = { "routeGuide" },
    opts = {
      { "guide", "Ordered Guide", "Every step, zone by zone", long = "The full route, zone by zone, with every step. The tracker shows the route and the arrow follows it." },
      { "zone", "Zone Quests", "One zone at a time", long = "One zone's route: the zone you're in, or one you pick at the top of the tracker." },
      { "log", "My Quest Log", "Only your quests", long = "Only the quests you have; new ones join as you pick them up. The tracker shows your quests." } },
    get = function() return RG.RouteMode and RG.RouteMode() or "log" end,
    set = function(v) if RG.SetRouteMode then RG.SetRouteMode(v, true) end; refreshAll() end },
  -- (the Ordered Guide's dungeons, DungeonWeave.lua: on for everyone. The user's go-ahead for a switch, 2026-12-07,
  -- "with plenty of disclaimer": what it costs is in the panel, it asks before it goes off, says it once more in
  -- chat, and the tracker's line says "no dungeons" for as long as it stays off)
  guideDungeons = { kind = "switch", name = "Dungeons in the guide",
    desc = function()
      local what = "The Ordered Guide picks up the quests of the dungeons worth running and sends you to run each at its level."
      local cost = RG.WeaveOffCost and RG.WeaveOffCost() or ""
      if RG.GuideDungeons and RG.GuideDungeons() then
        return what .. "\n\n" .. RED .. "Switching this off makes the way to 60 significantly longer. " .. cost .. "|r"
      end
      return RED .. "Off: the way to 60 is significantly longer. " .. cost .. "|r\n\nOn: " .. what
    end,
    also = "One dungeon only: right-click Skip on its Run step leaves that one out.",
    get = function() return (RG.GuideDungeons and RG.GuideDungeons()) and true or false end,
    set = function(on)
      if not RG.SetGuideDungeons then return end
      if on then RG.SetGuideDungeons(true); refreshAll() return end
      if not (StaticPopupDialogs and StaticPopup_Show) then return end
      StaticPopupDialogs.WAYPATH_GUIDE_DUNGEONS = {
        text = "Take the dungeons out of the Ordered Guide?\n\n" .. RED .. "The way to 60 gets significantly longer.|r " .. (RG.WeaveOffCost and RG.WeaveOffCost() or "")
          .. "\n\nTo leave out one dungeon only, right-click Skip on its Run step instead.",
        button1 = "Take them out", button2 = "Keep the dungeons",
        OnAccept = function()
          RG.SetGuideDungeons(false)
          RG.Print(RED .. "The Ordered Guide no longer sends you to dungeons: the way to 60 is significantly longer.|r " .. GREY .. "Settings > Guide > Dungeons in the guide brings them back.|r")
          refreshAll()
        end, timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3 }
      StaticPopup_Show("WAYPATH_GUIDE_DUNGEONS")
    end },
  objectives = { kind = "choice", name = "Quest objectives", desc = "Each quest's objectives under it on the tracker, coloured by progress. The quest I'm on: only the quest you're at, targeting or following lists them.", keys = { "trackerObjectives", "trackerFocus" },
    opts = { { "none", "One line" }, { "one", "The quest I'm on" }, { "all", "Every quest" } },
    get = function() return (not RG.Opt("trackerObjectives")) and "none" or (RG.Opt("trackerFocus") and "one" or "all") end,
    set = function(v) RG.db.trackerObjectives = v ~= "none"; if v ~= "none" then RG.db.trackerFocus = v == "one" end; refreshAll() end },
  levelUp = { kind = "choice", name = "Level-up", desc = "A banner when you level up, and one line on how long the level took and where the XP came from.", also = "/wp levels", keys = { "levelBanner", "levelReport" },
    opts = { { "off", "Off" }, { "banner", "Banner" }, { "report", "Report" }, { "both", "Both" } },
    get = function() local b, r = RG.Opt("levelBanner"), RG.Opt("levelReport"); return b and (r and "both" or "banner") or (r and "report" or "off") end,
    set = function(v) RG.db.levelBanner = (v == "banner" or v == "both"); RG.db.levelReport = (v == "report" or v == "both"); refreshAll() end },
  tipScores = { kind = "choice", name = "Scores", desc = "On item tooltips: how much better or worse an item is for you, and how close it is to the best for your level.", keys = { "tooltip", "tooltipBest" },
    opts = { { "off", "Off" }, { "score", "Score" }, { "best", "Score and best for my level" } },
    get = function() return (not RG.Opt("tooltip")) and "off" or (RG.Opt("tooltipBest") and "best" or "score") end,
    set = function(v) RG.db.tooltip = v ~= "off"; if v ~= "off" then RG.db.tooltipBest = v == "best" end; refreshAll() end },
  nodeAlerts = { kind = "choice", name = "Ore and herb alerts", desc = "When you're near ore or herbs you can gather. Every node: even ones that no longer give skill.", keys = { "oreAlert", "herbAlert", "oreAlertAll" },
    opts = { { "off", "Off" }, { "skill", "Ones that give skill" }, { "all", "Every node" } },
    get = function() return (not RG.Opt("oreAlert") and not RG.Opt("herbAlert")) and "off" or (RG.Opt("oreAlertAll") and "all" or "skill") end,
    set = function(v) RG.db.oreAlert = v ~= "off"; RG.db.herbAlert = v ~= "off"; if v ~= "off" then RG.db.oreAlertAll = v == "all" end; refreshAll() end },
  -- (one choice where there were two switches, on the "what goes where" board the user okayed, 2026-12-05)
  rewards = { kind = "choice", name = "Quest rewards", desc = "Pick it for me: when one reward is clearly the best for you, it's taken. Highlight it: the best one is marked and you choose.", keys = { "autoReward", "rewardPicker" },
    opts = { { "pick", "Pick it for me" }, { "mark", "Highlight it" }, { "off", "Off" } },
    get = function() if RG.Opt("autoReward") then return "pick" end; return RG.Opt("rewardPicker") and "mark" or "off" end,
    set = function(v) RG.db.autoReward = v == "pick"; RG.db.rewardPicker = v ~= "off"; refreshAll() end },
  arrowFollows = { kind = "choice", name = "Arrow follows", desc = "The route: the arrow moves on to your next step by itself. My pin only: it points at the pin you put on the map. Off: no arrow.", also = "/wp way 45 60 puts a pin; the arrow at the foot of this window turns it on and off.", keys = { "autoArrow", "arrow" },
    opts = { { "route", "The route" }, { "pin", "My pin only" }, { "off", "Off" } },
    get = function() if not RG.Opt("arrow") then return "off" end; return RG.Opt("autoArrow") and "route" or "pin" end,
    set = function(v)
      if v ~= "off" then RG.db.autoArrow = v == "route" end
      if (v ~= "off") ~= (RG.Opt("arrow") and true or false) then
        if RG.ToggleArrow then RG.ToggleArrow() else RG.db.arrow = v ~= "off" end
      end
      refreshAll()
    end },
  -- (Waypath+ guides you; two add-ons can plan the walking for it. All three are always there, so you can see they
  -- exist: one that isn't running is greyed out, `off`)
  walkBy = { kind = "choice", name = "Walking directions", keys = { "spf" },
    desc = function()
      local by = RG.PathAddon and RG.PathAddon()
      if by == "spf" then return "Shortest Path Forever plans the way and its own arrow leads you there. Close to the place, Waypath+'s arrow takes over." end
      if by == "pathlab" then return "PathLab plans the way and draws it on the map. Waypath+'s arrow follows its route." end
      return "Waypath+'s arrow finds the way by itself. Shortest Path Forever or PathLab, add-ons of their own, can plan the walking for it instead."
    end,
    opts = function()
      local function helper(key, short, name, on)
        return { key, short, not on and (name .. ": not installed, or turned off in your AddOns list.") or nil, off = not on }
      end
      return { { "own", "Waypath+" },
        helper("spf", "Shortest Path", "Shortest Path Forever", RG.SPFInstalled and RG.SPFInstalled()),
        helper("pathlab", "PathLab", "PathLab", RG.PathlabInstalled and RG.PathlabInstalled()) }
    end,
    get = function() return RG.PathAddon and RG.PathAddon() or "own" end,
    set = function(v) if RG.SetPathAddon then RG.SetPathAddon(v) end; refreshAll() end },
  charWindow = { kind = "choice", name = "Character window", desc = "Upgrade scores on your Character window, and a panel beside it on how your gear stands.", keys = { "paperdoll", "gearPanel" },
    opts = { { "off", "Off" }, { "scores", "Scores" }, { "both", "Scores and gear panel" } },
    get = function() if RG.Opt("gearPanel") then return "both" end; return RG.Opt("paperdoll") and "scores" or "off" end,
    set = function(v) RG.db.paperdoll = v ~= "off"; RG.db.gearPanel = v == "both"; refreshAll() end },
  -- things to do, beside the settings they belong to
  resetLook = { kind = "action", name = "Reset the look", desc = "Colour, sizes, font and spacing go back to how they came.", button = "Reset",
    run = function()
      for _, key in ipairs({ "arrowScale", "trackerScale", "trackerAlpha", "textSize", "trackerInter", "trackerRoomy" }) do RG.db[key] = nil end
      if RG.SetArrowScale then RG.SetArrowScale(1, true) end
      if RG.SetAccent then RG.SetAccent("brass", true) end
      refreshAll()
    end },
  moveMode = { kind = "action", name = "Place the on-screen pieces", desc = "Closes this window and outlines every Waypath+ piece in green (the tracker, the arrow, alerts, the fishing HUD): drag each where you want it, then click Done at the top of the screen.", also = "/wp move, or the game's Edit Mode.", button = "Place them",
    run = function()
      if InCombatLockdown and InCombatLockdown() then RG.Print("Not during a fight: try again once it's over.") return end
      if frame then frame:Hide() end
      if RG.MoveMode then RG.MoveMode(true) end
    end },
  showErrors = { kind = "action", name = "Show Waypath+ errors", desc = function() return (RG.db.errors and #RG.db.errors or 0) .. " caught. Opens a window you can copy from." end, button = "Show",
    run = function() if RG.ShowErrors then RG.ShowErrors() end end },
  trackerReset = { kind = "action", name = "Move the tracker back", desc = "Puts the tracker back on the right side at its normal size.", button = "Move it back",
    run = function()
      RG.db.trackerPos = nil; RG.db.trackerScale = nil; RG.db.trackerWidth = nil; RG.db.trackerMaxH = nil
      if WaypathTracker then WaypathTracker:ClearAllPoints(); WaypathTracker:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -260) end
      refreshAll()
    end },
  -- (What I Wear's chip and the Gear Guide's Tune Weights until the user moved them here, 2026-12-04)
  weights = { kind = "action", name = "Stat weights",
    desc = function()
      local pname = RG.WeightProfileName and RG.WeightProfileName()
      return "How much each stat counts in every gear score. Now: " .. (pname and ("your profile \"" .. pname .. "\"") or "Waypath+'s own for your spec")
        .. ". Edit them, save them as a profile, or import a Pawn scale."
    end, also = "/wp weights", button = "Edit",
    run = function() if RG.OpenWeightEditor then RG.OpenWeightEditor() end end },
  -- fishing: what you press, the HUD, and the way back from immersive fishing (the guide itself is Fishing on the
  -- Professions page). Everything waits for your own click or key press: the game doesn't let add-ons fish for you.
  fishKey = { kind = "action", name = "One-key fishing",
    desc = function()
      local key = RG.FishKey and RG.FishKey()
      return key and ("Press " .. key .. " to cast (it puts a lure on first if yours ran out), then press it again at the splash to hook the fish. It's only taken over while your pole is in your hands. Right-click to stop using it.")
        or "Pick a key: it casts, then hooks the fish when you press it at the splash."
    end,
    button = function() return (RG.FishKey and RG.FishKey()) or "Pick a key" end,
    run = function() if RG.FishPickKey then RG.FishPickKey(function() RG.RefreshUI() end) end end,
    rclick = function() if RG.FishSetKey then RG.FishSetKey(nil); RG.RefreshUI() end end,
    tip = function() local key = RG.FishKey and RG.FishKey(); return "Click to pick a key" .. (key and (", right-click to stop using " .. key) or "") .. ". Hooking uses the game's interact key on your bobber." end },
  fishOutfit = { kind = "action", name = "Fishing outfit",
    desc = function()
      local st, pole
      if RG.FishOutfitState then st, pole = RG.FishOutfitState() end
      if st == "on" then return "Your pole is in your hands. A fight puts your weapons back too." end
      return pole and ("Puts on " .. (itemName(pole) or "your pole") .. " and any fishing gear in your bags.") or "No fishing pole in your bags yet: Fishing on the Professions page lists poles and where to buy them."
    end, also = "/wp gofish, /wp weapons. Right-click while wearing your fishing hat, boots or gloves to make them part of the outfit.",
    button = function() local st = RG.FishOutfitState and RG.FishOutfitState(); return st == "on" and "Weapons back" or "Go fishing" end,
    run = function()
      if not RG.FishOutfitState then return end
      local st, pole = RG.FishOutfitState()
      if st == "on" then RG.FishGearOff() elseif pole then RG.FishGearOn() end
      if C_Timer then C_Timer.After(0.5, RG.RefreshUI) end
    end,
    rclick = function() if RG.FishSaveOutfit then RG.FishSaveOutfit() end end },
  -- (the HUD's switch and its layout are one choice)
  fishHud = { kind = "choice", keys = { "fishHud" }, name = "Fishing HUD", desc = "Cast, lure, food, your pole, camp, cooking and the fishing guide on one set of buttons.", also = "Move it in Edit Mode or with /wp move; size it with /wp fishhud size 120.",
    opts = { { "ring", "Ring" }, { "bar", "Bar" }, { "column", "Column" }, { "off", "Off" } },
    get = function() if RG.FishHUDLayout then return RG.FishHUDLayout() or "off" end; return RG.Opt("fishHud") and "ring" or "off" end,
    set = function(v)
      if RG.FishHUDSetLayout then RG.FishHUDSetLayout(v ~= "off" and v or nil) else RG.db.fishHud = v ~= "off" end
      refreshAll()
    end },
  fishRescue = { kind = "action", name = "Interface missing?", button = "Restore interface",
    desc = "If the interface stays hidden after fishing, this brings everything back. A meter that disappears while you fish: point at it and type /wp fishkeep, and it stays visible with the rest faded.",
    also = "/wp showui. /wp fishkeep list shows the kept frames; /wp fishkeep clear forgets them.",
    run = function() if RG.FishModeRescue then RG.FishModeRescue() end; RG.RefreshUI() end },
  -- This character: what it's for, its specs and professions, and the things you do to it
  role = { kind = "choice", name = "Used for",
    desc = "Level with the guide: the route, the tracker and every helper. Bank alt: a shopping list of quest items to buy and mail to your main, and the vendor and mailbox helpers. Cards only: just the trading cards, packs and Arena. A change reloads the interface.",
    opts = { { "guide", "Level with the guide" }, { "alt", "Bank alt" }, { "cards", "Cards only" } },
    get = function() return SET.roleNow() end,
    set = function(v)
      if v == SET.roleNow() or not (StaticPopupDialogs and StaticPopup_Show) then return end
      local name = UnitName("player") or "this character"
      local text = (v == "alt" and ("Make " .. name .. " a bank alt? No leveling guide: a shopping list of quest items to buy and mail to " .. (RG.MainName and RG.MainName() or "your main") .. ", and the vendor and mailbox helpers."))
        or (v == "cards" and ("Make " .. name .. " Cards only? The guide, the tracker, the arrow and every helper go; the cards, packs and Arena stay."))
        or ("Put " .. name .. " back on the leveling guide, with its own settings and progress?")
      StaticPopupDialogs.WAYPATH_CHAR_ROLE = { text = text .. "\n\nThe interface reloads to do it.", button1 = YES or "Yes", button2 = NO or "No",
        OnAccept = function()
          if v == "alt" then RG.SetCharMode("alt"); if RG.CardsOnly() then RG.SetCardsOnly(false) end
          else RG.SetCharMode("profile"); RG.SetCardsOnly(v == "cards") end
          if ReloadUI then ReloadUI() end
        end, timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3 }
      StaticPopup_Show("WAYPATH_CHAR_ROLE")
    end },
  makeMain = { kind = "action", name = "Make this my main", desc = "Your bank alts buy and mail for this character.", button = "Make main",
    run = function() RG.db.main = RG.PlayerKey(); RG.Print((UnitName("player") or "") .. " is now your main."); refreshAll() end },
  mainSpec = { kind = "choice", name = "Main spec", desc = "The one you level as. Gear scores and the Gear Guide follow it.",
    opts = function() local t = {}; for _, s in ipairs(RG.SpecList and RG.SpecList() or {}) do t[#t + 1] = { s.key, s.name } end; return t end,
    get = function() local m = RG.MainSpec and RG.MainSpec(); return m and m.key end,
    set = function(v) if RG.SetMainSpec then RG.SetMainSpec(v) end; refreshAll() end },
  -- (picking None is what the "Collect a 2nd spec set" switch did: it's gone, the user's ok of 2026-12-05)
  spec2 = { kind = "choice", name = "2nd spec", keys = { "healSet" },
    desc = "A gear set to collect for dual spec: Waypath+ keeps the best piece for each slot, marks them in your bags, never sells them, and offers to swap them on when you change spec. Its set is on Gear, Current Gear.",
    opts = function()
      local t = { { "none", "None" } }
      for _, s in ipairs(RG.SpecList and RG.SpecList() or {}) do if not (RG.IsMainSpec and RG.IsMainSpec(s)) then t[#t + 1] = { s.key, s.name } end end
      return t
    end,
    get = function()
      if not RG.Opt("healSet") then return "none" end
      local s = RG.SecondSpecActive and RG.SecondSpecActive()
      return s and s.key or "none"
    end,
    set = function(v)
      if v == "none" then RG.SetSecondSpec(nil); RG.db.healSet = false else RG.SetSecondSpec(v); RG.db.healSet = true end
      refreshAll()
    end },
  profPlan = { kind = "chips", name = "Main professions", desc = "The two you level. The guide, the tracker's Professions view and the reminders follow them. Cooking, Fishing and First Aid are guided for everyone.",
    list = function()
      local t = {}
      for _, pr in ipairs(RG.PROFESSION_LIST or {}) do
        local P = RG.PROFESSIONS and RG.PROFESSIONS[pr]
        if P and P.kind ~= "secondary" then
          local on = RG.ProfPlanned and RG.ProfPlanned(pr) or false
          t[#t + 1] = { pr, on = on, tip = pr .. ((RG.Skill and RG.Skill(pr)) and ("  ·  learned, " .. RG.Skill(pr)) or ""),
            fn = function()
              local ok, why = true, nil
              if RG.SetProfPlanned then ok, why = RG.SetProfPlanned(pr, not on) end
              if not ok and why then RG.Print(why) end
              refreshAll()
            end }
        end
      end
      return t
    end },
  runSetup = { kind = "action", name = "Run setup again", desc = "Your spec, your main professions, how the guide leads you, the look and the helpers, on one screen.", also = "/wp setup", button = "Run",
    run = function() if RG.ShowSetup then RG.ShowSetup() end end },
  resetTicks = { kind = "action", name = "Reset ticked tasks", desc = "Unticks every route task you ticked by hand.", button = "Reset",
    run = function() RG.db.stepsDone = {}; refreshAll(); RG.Print("Ticked tasks reset.") end },
  abandonGrey = { kind = "action", name = "Abandon grey quests", desc = "Drops quests too low to give useful XP. It asks first.", button = "Abandon",
    run = function() if RG.AbandonGreyQuests then RG.AbandonGreyQuests() end end },
  startOver = { kind = "action", name = "Start this character over", desc = "A brand new, empty profile for this character: settings back to how they came, its route, quests and plans cleared. Other characters and Auction House prices aren't touched. It asks first, then reloads.", button = "Start over",
    run = function()
      if not (StaticPopupDialogs and StaticPopup_Show) then return end
      StaticPopupDialogs.WAYPATH_RESET_PROFILE = { text = "Start " .. (UnitName("player") or "this character") .. " over with a brand new Waypath+ profile?\n\nIts settings, ticked steps, quests and plans are cleared. Other characters and Auction House prices aren't touched.",
        button1 = YES or "Yes", button2 = NO or "No", OnAccept = function() RG.ResetProfile() end, timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3 }
      StaticPopup_Show("WAYPATH_RESET_PROFILE")
    end },
}
do
  local f = choiceOf("trackerInter", { true, "Modern" }, { false, "Game font" }); for k, v in pairs(f) do SPECIAL.font[k] = v end
  -- (picking Modern gives the font another go: the tracker's check may have given up on it this session)
  local setFont = SPECIAL.font.set
  SPECIAL.font.set = function(v) if v then RG.trInterBad = nil end; setFont(v) end
  local s = choiceOf("trackerRoomy", { false, "Compact" }, { true, "Roomy" }); for k, v in pairs(s) do SPECIAL.spacing[k] = v end
  local l = choiceOf("compactTracker", { true, "Short" }, { false, "Everything" }); for k, v in pairs(l) do SPECIAL.length[k] = v end
end
-- options a control above stands for (they get no switch of their own): option key -> the control
local COVERED = {}
for id, sp in pairs(SPECIAL) do for _, k in ipairs(sp.keys or {}) do COVERED[k] = id end end
-- Groups that fold (an item "+name" in a category): folded at first unless `folded` says otherwise; `hidden`: it holds
-- the rows that are left out above it (another class's reminders), so they can still be found.
SET.folds = {
  trackerText = { name = "Tracker font and spacing", items = { "@font", "@spacing" },
    desc = "The tracker's font (Waypath's own, or the game's if its text ever looks blank) and the room between its lines." },
  leveling = { name = "Leveling", items = { "efficiency", "wellFed", "campReminder", "sleepingBag" },
    desc = "These matter while you level, so at the top level they fold away. On a character still leveling they're open.",
    folded = function() local m = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60; return (UnitLevel("player") or 1) >= m end },
  otherClass = { name = "Other classes' reminders", items = { "reminders", "stoneReminder", "ammoReminder" }, hidden = true,
    desc = "Reminders for another class's spells, weapons or ammo. They never come up for you." },
  fishing = { name = "Fishing", items = { "@fishKey", "@fishOutfit", "@fishHud", "fishHudIdle", "fishImmersive", "fishAutoLoot", "fishDoubleRight",
    "fishCombatSwap", "fishCampTip", "fishSound", "fishRecast", "fishTracker", "@fishRescue" },
    desc = "One-key fishing, your outfit, the fishing HUD and what happens while you fish. The fishing guide is Fishing on the Professions page." },
}
-- Rows shown only when they're for this character: another class's reminder, a profession you don't have, an add-on
-- you don't run, a choice that only means something in one way of following the guide.
SET.shown = {
  smart = function() return RG.RouteMode and RG.RouteMode() == "guide" end,
  ["@guideDungeons"] = function() return RG.RouteMode and RG.RouteMode() == "guide" end,
  smartStepOrder = function() return not (RG.RouteMode and RG.RouteMode() == "log") end,
  reminders = function() return RG.IsClass and RG.IsClass("PALADIN") end,
  stoneReminder = function() return RG.WEAPON_MODEL ~= "caster" and RG.WEAPON_MODEL ~= "feral" end,
  ammoReminder = function()
    local _, c = UnitClass("player")
    return c == "HUNTER" or c == "WARRIOR" or c == "ROGUE" or (RG.AmmoKind and RG.AmmoKind() ~= nil)
  end,
  mineReminder = function() return (RG.Skill and RG.Skill("Mining")) or (RG.Plans and RG.Plans("Mining")) end,
  ["@makeMain"] = function() return not (RG.IsAlt and RG.IsAlt()) and not (RG.IsMain and RG.IsMain()) end,
  ["@mainSpec"] = function() return not (RG.IsAlt and RG.IsAlt()) and #(RG.SpecList and RG.SpecList() or {}) > 1 end,
  ["@spec2"] = function() return not (RG.IsAlt and RG.IsAlt()) and #(RG.SpecList and RG.SpecList() or {}) > 1 end,
  ["@profPlan"] = function() return not (RG.IsAlt and RG.IsAlt()) end,
}
-- the categories, in order; "#..." is a group's label, "@..." a control from SPECIAL, "+..." a group that folds, anything
-- else an option's switch
local SETTING_CATS = {
  { "look", "Look & feel", { "#Colour", "@accent", "#Size", "@textSize", "@trackerSize", "@trackerAlpha", "@arrowSize",
    "#On screen", "@moveMode", "+trackerText", "#The add-on", "minimap", "sounds", "@resetLook" } },
  { "guide", "Guide", { "#How the guide leads you", "@routeStyle", "smart", "@guideDungeons", "smartStepOrder",
    "#Quests", "autoQuest", "@rewards", "questUpgradeMarks", "newQuests", "nameplateAlert", "targetMacro",
    "#Arrow", "@arrowFollows", "smartPlan", "mapClicks", "@walkBy", "walkRoutes", "#Travel", "travelTips", "fpNudge" } },
  { "tracker", "Tracker", { "#What it shows", "tracker", "@objectives", "trackerItems", "dungeonHelper",
    "#How it behaves", "@length", "@fight", "trackerLocked", "@trackerReset" } },
  { "remind", "Reminders", { "#Alerts", "@levelUp", "talentReminder", "pixWeekly", "#Your class", "reminders", "stoneReminder", "ammoReminder", "weaponTips", "+otherClass",
    "#In a group", "groupDuties", "groupAlerts", "shareObjective", "#Cards", "arcadeToasts", "fieldGuideToasts", "+leveling" } },
  { "gear", "Gear", { "#Scores", "@weights", "@charWindow", "#Item tooltips", "@tipScores", "tooltipAH", "profTooltip",
    "#Upgrades", "upgradeToast", "bagArrows", "#2nd spec", "specSwap" } },
  { "prof", "Professions & fishing", { "#Professions", "profReminder", "profTips", "profBuyButton", "profQuests", "#Gathering", "@nodeAlerts", "mineReminder", "+fishing" } },
  { "bags", "Bags & Auction House", { "#Bags and vendors", "sellJunk", "autoRepair", "bagReminder", "sortButton", "#Auction House", "autoScan", "ahProgress" } },
  { "char", "This character", { "#This character", "@role", "@makeMain", "#Your character", "@mainSpec", "@spec2", "@profPlan",
    "#Sharing", "sharePrices", "learnShare", "shareCompletion", "sharePrompt", "#Help", "@runSetup", "quietErrors", "@showErrors",
    "#Start over", "@resetTicks", "@abandonGrey", "@startOver" }, sep = true },
}
RG.SETTING_CATS = SETTING_CATS
-- a category's items with its folds opened out (for the search, and so no option is ever left without a page)
function SET.expand(list)
  local out = {}
  for _, e in ipairs(list) do
    local f = e:sub(1, 1) == "+" and SET.folds[e:sub(2)]
    if f then for _, k in ipairs(f.items) do out[#out + 1] = k end else out[#out + 1] = e end
  end
  return out
end
--- Where an option is set now, for the search: its category's key and name.
function RG.SettingHome(key)
  for _, c in ipairs(SETTING_CATS) do
    for _, e in ipairs(SET.expand(c[3])) do
      if e == key or e == "@" .. key then return c[1], c[2] end
      local sp = e:sub(1, 1) == "@" and SPECIAL[e:sub(2)]
      if sp then for _, k in ipairs(sp.keys or {}) do if k == key then return c[1], c[2] end end end
    end
  end
end
-- the item to show for an option key (a key a control stands for shows as that control)
function SET.itemFor(key) return COVERED[key] and ("@" .. COVERED[key]) or key end
-- is the row for this character?
function SET.visible(e)
  local f = SET.shown[e]
  if f then return f() and true or false end
  if e:sub(1, 1) == "@" then return SPECIAL[e:sub(2)] ~= nil end
  return true
end
-- a folded group's rows: the ones for you, or (hidden) the ones left out above it
function SET.foldItems(f)
  local out = {}
  for _, k in ipairs(f and f.items or {}) do
    if f.hidden then if not SET.visible(k) then out[#out + 1] = k end
    elseif SET.visible(k) then out[#out + 1] = k end
  end
  return out
end
-- an item's name, what it does and where else it's changed
function SET.words(e)
  local first = e:sub(1, 1)
  if first == "+" then local f = SET.folds[e:sub(2)]; return f and f.name or e, f and f.desc or "", nil end
  if first == "@" then
    local s = SPECIAL[e:sub(2)]
    if not s then return e, "", nil end
    local d = s.desc
    if type(d) == "function" then d = d() end
    if s.kind == "cards" then local cur = s.get(); for _, o in ipairs(s.opts) do if o[1] == cur and o.long then d = o.long end end end
    return s.name or e, d or "", s.also
  end
  local tx = SETTING_TEXT[e]
  if tx then return tx[1], tx[2], tx[3] end
  for _, o in ipairs(RG.OPTIONS or {}) do if o.key == e then return o.label, "", nil end end
  return e, "", nil
end
-- the category on show (the old Quests & travel opens Guide)
function SET.cur()
  local key = RG.db.settingsCat or "look"
  if key == "quests" then key = "guide"; RG.db.settingsCat = key end
  for _, c in ipairs(SETTING_CATS) do if c[1] == key then return c end end
  return SETTING_CATS[1]
end
-- the group an item is in: the label over it, or the fold it's in
function SET.groupOf(cat, e)
  local g
  for _, it in ipairs(cat[3]) do
    if it:sub(1, 1) == "#" then g = it:sub(2)
    elseif it == e then return g
    elseif it:sub(1, 1) == "+" then
      local f = SET.folds[it:sub(2)]
      for _, k in ipairs(f and f.items or {}) do if k == e then return f.name end end
    end
  end
  return g
end
-- pointing at a row shows it in the panel
function SET.hover(e)
  if state.setSel == e then return end
  state.setSel = e
  if RG.UIPanelRefresh then RG.UIPanelRefresh() end
end
--- An option found by the search: its page, the group it folds in opened, and it in the panel (open Settings after).
function RG.SettingReveal(key)
  local cat = RG.SettingHome(key)
  if not cat then return end
  RG.db.settingsCat = cat
  local item = SET.itemFor(key)
  for id, f in pairs(SET.folds) do
    for _, k in ipairs(f.items) do
      if k == item then RG.db.settingsFold = RG.db.settingsFold or {}; RG.db.settingsFold[id] = false end
    end
  end
  state.setSel = item
end
-- the panel's picture for a category: its own icon (the class's for This character)
function SET.icon(key)
  if key == "char" then
    local _, file = UnitClass("player")
    if file then return "Interface\\Icons\\ClassIcon_" .. file:sub(1, 1) .. file:sub(2):lower(), false end
  end
  local ICONS = { look = "Settings", guide = "Journey", tracker = "Tracker", remind = "Bell", gear = "Gear", prof = "Economy", bags = "Economy" }
  return "Interface\\AddOns\\Waypath\\Media\\Icons\\" .. (ICONS[key] or "Settings"), true
end
-- The panel: the setting you point at (the page's first until you do), what it does, and where else it's changed.
-- The box beside its name says how it's set: On or Off, a slider's value, the accent's colour, or the page's icon.
function SET.panel()
  local cat = SET.cur()
  local sel, ok = state.setSel, false
  for _, e in ipairs(cat[3]) do if e == sel then ok = true end end
  for _, e in ipairs(SET.expand(cat[3])) do if e == sel then ok = true end end
  if not ok then
    sel = nil
    for _, e in ipairs(cat[3]) do if e:sub(1, 1) ~= "#" and e:sub(1, 1) ~= "+" and SET.visible(e) then sel = e; break end end
  end
  if not sel then return nil end
  local name, desc, also = SET.words(sel)
  local first = sel:sub(1, 1)
  -- (beside the name, where it is: the page and its group; what it does runs the panel's width under them)
  local grp = first ~= "+" and SET.groupOf(cat, sel) or nil
  local spec = { title = name, sub = cat[2] .. ((grp and grp ~= cat[2]) and ("  ·  " .. grp) or "") }
  if desc and desc ~= "" then spec.label, spec.lines = first == "+" and "About" or "What it does", { { text = desc } } end
  local sp = first == "@" and SPECIAL[sel:sub(2)]
  if first ~= "@" and first ~= "+" then
    local on = RG.Opt(sel)
    spec.iconText, spec.iconTextColor = on and "On" or "Off", on and T.title or T.mute
  elseif sp and sp.kind == "switch" then
    local on = sp.get()
    spec.iconText, spec.iconTextColor = on and "On" or "Off", on and T.title or T.mute
  elseif sp and sp.kind == "slider" then
    spec.iconText, spec.iconTextColor = (math.floor(sp.get() / sp.step + 0.5) * sp.step) .. "%", T.title
  elseif sp and sp.kind == "swatch" then
    spec.icon, spec.flat, spec.iconColor = "Interface\\Buttons\\WHITE8X8", true, { T.gold[1], T.gold[2], T.gold[3], 1 }
  else
    local icon, flat = SET.icon(cat[1])
    spec.icon, spec.flat = icon, flat
    if flat then spec.iconColor = { T.gold[1], T.gold[2], T.gold[3], 1 } end
  end
  if first == "+" then
    -- a group that folds: what's in it, as it's set
    local lines = {}
    for _, k in ipairs(SET.foldItems(SET.folds[sel:sub(2)])) do
      local nm = SET.words(k)
      lines[#lines + 1] = { text = nm, right = (k:sub(1, 1) ~= "@") and (RG.Opt(k) and "On" or "Off") or nil }
    end
    spec.label2, spec.lines2 = "In it", lines
  elseif sel == "@role" then
    -- your other characters, and what each is for
    local others = {}
    for _, c in ipairs(RG.KnownChars and RG.KnownChars() or {}) do
      if c.key ~= RG.PlayerKey() then
        others[#others + 1] = { text = c.key:match("^(.-)%-") or c.key, right = (RG.db.main == c.key) and "your main" or (c.mode == "alt" and "bank alt" or nil) }
      end
    end
    if #others > 0 then spec.label2, spec.lines2 = "Your other characters", others end
  elseif also then
    spec.label2, spec.lines2 = "Also", { { text = also } }
  end
  return spec
end

-- the row's own controls (made once per row, hidden by hideAll)
local function ctlOf(r)
  local c = rawget(r, "ctl")
  if not c then c = {}; r.ctl = c end
  return c
end
-- a setting's name, wrapped to `width`; returns its height (placed by the caller). What it does is in the panel.
local function labelText(r, name, width)
  font(r.title, FONT_SEMI, sz(13.5))
  r.title:SetText(INK .. name .. "|r"); r.title:Show(); r.sub:Hide()
  return fitText(r.title, width)
end
local function placeLabel(r, top) r.title:ClearAllPoints(); r.title:SetPoint("TOPLEFT", r, "TOPLEFT", PADX, -top) end
local function card(r, hover)
  hideAll(r); r.itemID, r.link = nil, nil
  r:SetBackdrop(nil); setGlow(r, false)
  ruleAt(r)
  r.hl:SetShown(hover and true or false)
end
-- (a control's own buttons take the mouse from the row: pointing at them shows the row in the panel too)
local function rowHover(f) local row = f and f.GetParent and f:GetParent(); while row and not rawget(row, "kind") do row = row:GetParent() end; if row and rawget(row, "hover") then row.hover() end end

-- on/off: the name and a switch on the right; click anywhere on the row
local function setToggle(r, name, on, onClick)
  card(r, true); r.kind = "toggle"
  local c = ctlOf(r)
  local swW, swH, kn = sz(36), sz(20), sz(14)
  if not c.sw then c.sw = CreateFrame("Frame", nil, r); c.knob = CreateFrame("Frame", nil, c.sw) end
  c.sw:SetSize(swW, swH)
  if on then RG.Round(c.sw, T.gold[1], T.gold[2], T.gold[3], 1, math.floor(swH / 2)) else RG.Round(c.sw, 0.227, 0.188, 0.125, 1, math.floor(swH / 2)) end
  c.knob:SetSize(kn, kn)
  if on then RG.Round(c.knob, 0.102, 0.078, 0.031, 1, math.floor(kn / 2)) else RG.Round(c.knob, T.dim[1], T.dim[2], T.dim[3], 1, math.floor(kn / 2)) end
  c.knob:ClearAllPoints(); c.knob:SetPoint(on and "RIGHT" or "LEFT", c.sw, on and "RIGHT" or "LEFT", on and -3 or 3, 0); c.knob:Show()
  c.sw:ClearAllPoints(); c.sw:SetPoint("RIGHT", r, "RIGHT", -PADX, 0); c.sw:Show()
  local h = labelText(r, name, CW - 2 * PADX - swW - 24)
  r.h = math.max(sz(34), math.ceil(h + sz(8) * 2))
  placeLabel(r, (r.h - h) / 2)
  r.onClick = onClick
  r:Show()
end

-- a row of buttons, one picked (brown with a gold edge); `box` is the frame they sit in
local function segButtons(box, opts, cur, onPick)
  box.btns = box.btns or {}
  local x, pad, h = 3, sz(12), sz(26)
  for i, o in ipairs(opts) do
    local b = box.btns[i]
    if not b then
      b = CreateFrame("Button", nil, box)
      b.t = b:CreateFontString(nil, "OVERLAY"); b.t:SetPoint("CENTER", 0, 0)
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.06)
      b:SetScript("OnEnter", function(self)
        rowHover(box)
        if self.tipText then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.tipText, 1, 1, 1, 1, true); GameTooltip:Show() end
      end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      box.btns[i] = b
    end
    local picked = o[1] == cur
    font(b.t, picked and FONT_SEMI or FONT_BODY, sz(12)); b.t:SetText(o[2])
    if picked then b.t:SetTextColor(unpack(T.title)) else b.t:SetTextColor(T.dim[1], T.dim[2], T.dim[3], o.off and 0.4 or 1) end
    local w = math.ceil(b.t:GetStringWidth() or 40) + pad * 2
    b:SetSize(w, h); b:ClearAllPoints(); b:SetPoint("LEFT", box, "LEFT", x, 0)
    if picked then tile(b, T.raised, T.gold) else tile(b, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }) end
    local val = o[1]
    b.tipText = o[3]
    -- (off: can't be picked now; its tooltip says why)
    b:SetScript("OnClick", not o.off and function() if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115) end; onPick(val) end or nil)
    b:Show()
    x = x + w + 2
  end
  for i = #opts + 1, #box.btns do box.btns[i]:Hide() end
  box:SetSize(x + 1, h + 6)
  tile(box, T.side, T.edge)
end

-- pick one of a few: the name and a segmented control (under the name when the window is narrow)
local function setChoice(r, name, opts, cur, onPick)
  card(r, false); r.kind = "choice"
  local c = ctlOf(r)
  if not c.seg then c.seg = CreateFrame("Frame", nil, r) end
  segButtons(c.seg, opts, cur, onPick)
  local gw, gh = c.seg:GetWidth(), c.seg:GetHeight()
  local textW = CW - 2 * PADX - gw - 24
  local stacked = textW < sz(110)
  if stacked then textW = CW - 2 * PADX end
  local h = labelText(r, name, textW)
  local pad = sz(7)
  c.seg:ClearAllPoints()
  if stacked then
    r.h = math.ceil(pad + h + 6 + gh + pad)
    placeLabel(r, pad); c.seg:SetPoint("TOPLEFT", r, "TOPLEFT", PADX, -(pad + h + 6))
  else
    r.h = math.max(sz(36), math.ceil(math.max(h, gh) + pad * 2))
    placeLabel(r, (r.h - h) / 2); c.seg:SetPoint("RIGHT", r, "RIGHT", -PADX, 0)
  end
  c.seg:Show(); r:Show()
end

-- something to do: the name and a button on the right (click it, or anywhere on the row)
local function setAction(r, name, label, fn)
  card(r, true); r.kind = "action"
  local c = ctlOf(r)
  if not c.act then
    c.act = CreateFrame("Button", nil, r, "BackdropTemplate")
    c.act.t = c.act:CreateFontString(nil, "OVERLAY"); c.act.t:SetPoint("CENTER", 0, 0)
    local hl = c.act:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 1, 1, 0.07)
    c.act:SetScript("OnEnter", function(self) rowHover(self) end)
  end
  local b = c.act
  font(b.t, FONT_DISP, sz(12.5)); b.t:SetText(label or "Run"); b.t:SetTextColor(T.subT[1], T.subT[2], T.subT[3], 1)
  b:SetSize(math.ceil(b.t:GetStringWidth() or 30) + sz(24), sz(24))
  tile(b, T.raised, T.edge)
  b:ClearAllPoints(); b:SetPoint("RIGHT", r, "RIGHT", -PADX, 0)
  b:SetScript("OnClick", function() if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115) end; if fn then fn() end end)
  b:Show()
  local h = labelText(r, name, CW - 2 * PADX - b:GetWidth() - 24)
  r.h = math.max(sz(36), math.ceil(h + sz(8) * 2))
  placeLabel(r, (r.h - h) / 2)
  r.onClick = fn
  r:Show()
end

-- colour swatches beside the name: click one and it's picked (a ring round it); its name is its tooltip
local function setSwatches(r, name, list, cur, onPick)
  card(r, false); r.kind = "swatch"
  local c = ctlOf(r)
  if not c.swatch then c.swatch = CreateFrame("Frame", nil, r); c.swatch.btns = {} end
  local box = c.swatch
  local MEDIA = "Interface\\AddOns\\Waypath\\Media\\"
  local disc, gap = sz(20), sz(10)
  local cell = disc + gap
  for i, s in ipairs(list) do
    local b = box.btns[i]
    if not b then
      b = CreateFrame("Button", nil, box)
      b.ring = b:CreateTexture(nil, "ARTWORK"); b.ring:SetTexture(MEDIA .. "Ring")
      b.disc = b:CreateTexture(nil, "OVERLAY"); b.disc:SetTexture(MEDIA .. "Disc")
      b.t = b:CreateFontString(nil, "OVERLAY")   -- (its name: the tooltip says it)
      b:SetScript("OnEnter", function(self)
        rowHover(box)
        GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.t:GetText() or "", 1, 1, 1); GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      box.btns[i] = b
    end
    local picked = s[1] == cur
    font(b.t, FONT_BODY, sz(11)); b.t:SetText(s[2]); b.t:Hide()
    b:SetSize(cell, disc + sz(10)); b:ClearAllPoints(); b:SetPoint("LEFT", box, "LEFT", (i - 1) * cell, 0)
    b.disc:SetSize(disc, disc); b.disc:ClearAllPoints(); b.disc:SetPoint("CENTER", b, "CENTER", 0, 0); b.disc:SetVertexColor(s[3], s[4], s[5], 1)
    b.ring:SetSize(disc + sz(9), disc + sz(9)); b.ring:ClearAllPoints(); b.ring:SetPoint("CENTER", b.disc, "CENTER", 0, 0)
    b.ring:SetVertexColor(T.text[1], T.text[2], T.text[3], 1); b.ring:SetShown(picked)
    local key = s[1]
    b:SetScript("OnClick", function() onPick(key) end)
    b:Show()
  end
  for i = #list + 1, #box.btns do box.btns[i]:Hide() end
  local bw, bh = #list * cell, disc + sz(10)
  box:SetSize(bw, bh)
  local textW = CW - 2 * PADX - bw - 16
  local stacked = textW < sz(110)
  local h = labelText(r, name, stacked and (CW - 2 * PADX) or textW)
  local pad = sz(7)
  box:ClearAllPoints()
  if stacked then
    r.h = math.ceil(pad + h + 6 + bh + pad)
    placeLabel(r, pad); box:SetPoint("TOPLEFT", r, "TOPLEFT", PADX, -(pad + h + 6))
  else
    r.h = math.max(sz(40), math.ceil(math.max(h, bh) + pad * 2))
    placeLabel(r, (r.h - h) / 2); box:SetPoint("RIGHT", r, "RIGHT", -PADX + gap / 2, 0)
  end
  box:Show(); r:Show()
end

-- a slider with its value on the right; `spec` has min, max, step, get, set (and release: apply on letting go)
local function setSlider(r, name, spec)
  card(r, false); r.kind = "slider"
  local c = ctlOf(r)
  if not c.sl then
    local s = CreateFrame("Slider", nil, r)
    s:SetOrientation("HORIZONTAL"); s:EnableMouse(true)
    s.track = s:CreateTexture(nil, "BACKGROUND"); s.track:SetHeight(4); s.track:SetPoint("LEFT", s, "LEFT", 0, 0); s.track:SetPoint("RIGHT", s, "RIGHT", 0, 0)
    s.thumb = s:CreateTexture(nil, "OVERLAY"); s.thumb:SetTexture("Interface\\AddOns\\Waypath\\Media\\Disc")
    s:SetThumbTexture(s.thumb)
    s.fill = s:CreateTexture(nil, "ARTWORK"); s.fill:SetHeight(4); s.fill:SetPoint("LEFT", s.track, "LEFT", 0, 0); s.fill:SetPoint("RIGHT", s.thumb, "CENTER", 0, 0)
    c.slVal = r:CreateFontString(nil, "OVERLAY")
    s:SetScript("OnValueChanged", function(self, v)
      if self.busy or not self.spec then return end
      local sp = self.spec
      v = math.floor(v / sp.step + 0.5) * sp.step
      c.slVal:SetText(v .. "%")
      if not sp.release and v ~= self.last then self.last = v; sp.set(v) end
    end)
    s:SetScript("OnMouseUp", function(self)
      local sp = self.spec
      if sp and sp.release then local v = math.floor(self:GetValue() / sp.step + 0.5) * sp.step; if v ~= self.last then self.last = v; sp.set(v) end end
    end)
    s:SetScript("OnEnter", function(self) rowHover(self) end)
    c.sl = s
  end
  local s = c.sl
  s.spec = spec
  local v = math.floor(spec.get() / spec.step + 0.5) * spec.step
  s.busy = true
  s:SetMinMaxValues(spec.min, spec.max); s:SetValueStep(spec.step); if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
  s:SetValue(math.max(spec.min, math.min(spec.max, v))); s.last = v
  s.busy = false
  s:SetHeight(sz(20))
  s.track:SetColorTexture(T.line[1], T.line[2], T.line[3], 1); s.fill:SetColorTexture(T.gold[1], T.gold[2], T.gold[3], 1)
  s.thumb:SetSize(sz(14), sz(14)); s.thumb:SetVertexColor(T.gold[1], T.gold[2], T.gold[3], 1)
  font(c.slVal, FONT_SEMI, sz(13)); c.slVal:SetText(v .. "%"); c.slVal:SetTextColor(unpack(T.gold)); c.slVal:SetJustifyH("RIGHT"); c.slVal:SetWidth(sz(48))
  local labelW = sz(170)
  local stacked = CW - 2 * PADX - labelW - sz(48) - 36 < sz(100)
  local h = labelText(r, name, stacked and (CW - 2 * PADX) or labelW)
  local pad = sz(8)
  s:ClearAllPoints(); c.slVal:ClearAllPoints()
  if stacked then
    r.h = math.ceil(pad + h + 10 + sz(20) + pad)
    placeLabel(r, pad)
    s:SetPoint("TOPLEFT", r, "TOPLEFT", PADX, -(pad + h + 10)); s:SetPoint("RIGHT", r, "RIGHT", -(PADX + sz(48) + 12), 0)
    c.slVal:SetPoint("RIGHT", r, "RIGHT", -PADX, 0); c.slVal:SetPoint("TOP", s, "TOP", 0, 0)
  else
    r.h = math.max(sz(36), math.ceil(h + pad * 2))
    placeLabel(r, (r.h - h) / 2)
    s:SetPoint("LEFT", r, "LEFT", PADX + labelW + 16, 0); s:SetPoint("RIGHT", r, "RIGHT", -(PADX + sz(48) + 12), 0)
    c.slVal:SetPoint("RIGHT", r, "RIGHT", -PADX, 0)
  end
  s:Show(); c.slVal:Show(); r:Show()
end

-- big choices side by side (stacked when the window is narrow), a name and a short line each: what to follow
local function setCards(r, list, cur, onPick)
  hideAll(r); r.itemID, r.link = nil, nil
  r.kind = "cards"; r:SetBackdrop(nil); r.hl:Hide()
  local c = ctlOf(r)
  -- (its own key: a row that held picture cards has a "cards" container of another kind)
  if not c.styleCards then c.styleCards = CreateFrame("Frame", nil, r); c.styleCards.btns = {} end
  local box = c.styleCards
  local n, gapX = #list, 6
  local full = CW - 2 * PADX
  local across = full >= n * sz(120)
  local cw = across and math.floor((full - (n - 1) * gapX) / n) or full
  local hs = {}
  for i, o in ipairs(list) do
    local b = box.btns[i]
    if not b then
      b = CreateFrame("Button", nil, box)
      b.t = b:CreateFontString(nil, "OVERLAY"); b.t:SetJustifyH("LEFT")
      b.body = b:CreateFontString(nil, "OVERLAY"); b.body:SetJustifyH("LEFT"); b.body:SetJustifyV("TOP")
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 3, -3); hl:SetPoint("BOTTOMRIGHT", -3, 3); hl:SetColorTexture(1, 1, 1, 0.05)
      b:SetScript("OnEnter", function() rowHover(box) end)
      box.btns[i] = b
    end
    local picked = o[1] == cur
    pickTile(b, picked)   -- like the Arena's opponent picker
    font(b.t, FONT_DISP, sz(14)); b.t:SetText((picked and "|cfff5d173" or INK) .. o[2] .. "|r")
    b:SetFrameLevel(box:GetFrameLevel() + (picked and 2 or 1))
    font(b.body, FONT_NUM, sz(11.5)); b.body:SetText(o[3] or ""); b.body:SetTextColor(unpack(T.dim))
    b.t:ClearAllPoints(); b.t:SetPoint("TOPLEFT", b, "TOPLEFT", 14, -sz(11))
    local th = fitText(b.t, cw - 28)
    local bh = fitText(b.body, cw - 28)
    b.body:ClearAllPoints(); b.body:SetPoint("TOPLEFT", b.t, "BOTTOMLEFT", 0, -sz(4))
    hs[i] = math.ceil(sz(11) + th + sz(4) + bh + sz(12))
    local val = o[1]
    b:SetScript("OnClick", function() onPick(val) end)
    b:Show()
  end
  for i = n + 1, #box.btns do box.btns[i]:Hide() end
  local maxH, y = 0, 0
  for i = 1, n do maxH = math.max(maxH, hs[i]) end
  for i = 1, n do
    local b = box.btns[i]
    b:ClearAllPoints()
    if across then b:SetSize(cw, maxH); b:SetPoint("TOPLEFT", box, "TOPLEFT", (i - 1) * (cw + gapX), 0)
    else b:SetSize(cw, hs[i]); b:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -y); y = y + hs[i] + gapX end
  end
  r.h = (across and maxH or (y - gapX)) + sz(8)
  box:SetSize(full, r.h); box:ClearAllPoints(); box:SetPoint("TOPLEFT", r, "TOPLEFT", PADX, -sz(4)); box:Show()
  r:Show()
end

SET.toggle, SET.choice, SET.action, SET.text = setToggle, setChoice, setAction, SETTING_TEXT
-- a row with only a name over a row of chips (Main professions)
function SET.labelRow(r, name)
  card(r, false); r.kind = "label"
  local h = labelText(r, name, CW - 2 * PADX)
  r.h = math.max(sz(28), math.ceil(h + sz(7) * 2))
  placeLabel(r, (r.h - h) / 2)
  r:Show()
end

-- Settings > Reminders: what they say now (bags, hearth, trainer, repairs, ammo...), over their switches. They were on
-- Journey's route page until the user moved them here, 2026-12-04; a click does what the reminder asks (or points the
-- arrow at it).
local function remindersNow(n)
  local okR, rem = false, nil
  if RG.Reminders then okR, rem = pcall(RG.Reminders) end
  n = n + 1; setHeader(getRow(n), "Now")
  if not (okR and type(rem) == "table" and #rem > 0) then
    n = n + 1
    local r = getRow(n)
    setStep(r, "", GREY .. "Nothing to remind you of right now.|r", false, nil)
    r.iconBorder:Hide(); r.icon:Hide(); r.tip = nil
    return n
  end
  for i, rr in ipairs(rem) do rr.i = i end
  table.sort(rem, function(a, b) local pa, pb = a[3] or 3, b[3] or 3; if pa ~= pb then return pa < pb end return a.i < b.i end)
  for _, rr in ipairs(rem) do
    n = n + 1
    local rw = getRow(n)
    setItem(rw, nil, nil, rr[1], "", "", "", (rr[3] or 3) <= 1 and "gold" or nil, nil, true)
    rw.icon:SetTexture("Interface\\AddOns\\Waypath\\Media\\Icons\\Bell"); rw.icon:SetTexCoord(0, 1, 0, 1); rw.icon:SetVertexColor(T.gold[1], T.gold[2], T.gold[3], 0.95)
    rw.iconBorder:SetColorTexture(0, 0, 0, 0)
    rw.onClick = rr[2]
    if rr[4] and RG.ArrowTo then local wp = rr[4]; rw.onClick = function() if rr[2] then rr[2]() end; RG.ArrowTo(wp) end end
  end
  return n
end

local function renderSettings()
  local n = 0
  local byKey = {}
  for _, o in ipairs(RG.OPTIONS or {}) do byKey[o.key] = o end
  local cat = SET.cur()
  local items = cat[3]
  -- any option no page names yet goes at the end of Look & feel, so nothing is ever missing
  if cat[1] == "look" then
    local used, extra = {}, {}
    for _, c in ipairs(SETTING_CATS) do for _, k in ipairs(SET.expand(c[3])) do used[k] = true end end
    for _, o in ipairs(RG.OPTIONS or {}) do if not used[o.key] and not COVERED[o.key] then extra[#extra + 1] = o.key; used[o.key] = true end end
    if #extra > 0 then
      items = {}
      for _, k in ipairs(cat[3]) do items[#items + 1] = k end
      items[#items + 1] = "#Other"
      for _, k in ipairs(extra) do items[#items + 1] = k end
    end
  end
  -- one setting's row: its name and its control; pointing at it shows it in the panel
  local function draw(k)
    if k:sub(1, 1) == "@" then
      local s = SPECIAL[k:sub(2)]
      if not s then return end
      local name = s.name or k
      if s.kind == "swatch" then
        local list, cur = {}, RG.db.accent or "brass"
        for _, key in ipairs(RG.ACCENT_ORDER or {}) do local a = RG.ACCENTS[key]; if a then list[#list + 1] = { key, a[1], a[2], a[3], a[4] } end end
        n = n + 1; setSwatches(getRow(n), name, list, cur, function(v) state.setSel = k; RG.SetAccent(v, true) end)
      elseif s.kind == "switch" then
        local on = s.get()
        n = n + 1; setToggle(getRow(n), name, on, function() state.setSel = k; s.set(not on) end)
      elseif s.kind == "slider" then
        n = n + 1; setSlider(getRow(n), name, s)
      elseif s.kind == "choice" then
        local opts = s.opts
        if type(opts) == "function" then opts = opts() end
        n = n + 1; setChoice(getRow(n), name, opts, s.get(), function(v) state.setSel = k; s.set(v) end)
      elseif s.kind == "action" then
        local label, tip = s.button, s.tip
        if type(label) == "function" then label = label() end
        if type(tip) == "function" then tip = tip() end
        n = n + 1; setAction(getRow(n), name, label, s.run)
        rows[n].onRightClick, rows[n].tip = s.rclick, tip
      elseif s.kind == "cards" then
        n = n + 1; setCards(getRow(n), s.opts, s.get(), function(v) state.setSel = k; s.set(v) end)
      elseif s.kind == "chips" then
        n = n + 1; SET.labelRow(getRow(n), name)
        rows[n].hover = function() SET.hover(k) end
        n = n + 1; RG.UIChips(getRow(n), s.list())
      end
      rows[n].hover = function() SET.hover(k) end
      return
    end
    local o = byKey[k]
    if not o then return end
    local tx = SETTING_TEXT[k]
    local on = RG.Opt(k)
    n = n + 1
    setToggle(getRow(n), tx and tx[1] or o.label, on, function()
      RG.db[k] = not on
      if k == "minimap" and RG.MinimapButton then RG.MinimapButton() end
      if k == "fishHud" or k == "fishHudIdle" then if RG.FishHUDRefresh then RG.FishHUDRefresh(true) end end
      if k == "fishDoubleRight" and RG.FishDoubleRightDisarm then RG.FishDoubleRightDisarm() end
      state.setSel = k
      refreshAll()
    end)
    rows[n].hover = function() SET.hover(k) end
  end
  if cat[1] == "remind" then n = remindersNow(n) end
  for i, e in ipairs(items) do
    local first = e:sub(1, 1)
    if first == "#" then
      -- (a group's label only when something under it shows)
      local any = false
      for j = i + 1, #items do
        local f = items[j]
        if f:sub(1, 1) == "#" then break end
        if f:sub(1, 1) == "+" then if #SET.foldItems(SET.folds[f:sub(2)]) > 0 then any = true end
        elseif SET.visible(f) and (f:sub(1, 1) == "@" or byKey[f]) then any = true end
      end
      if any then n = n + 1; setHeader(getRow(n), e:sub(2)) end
    elseif first == "+" then
      local f = SET.folds[e:sub(2)]
      local list = SET.foldItems(f)
      if #list > 0 then
        local open
        n, open = RG.UIKit.fold(n, "settingsFold", e:sub(2), f.name .. "  ·  " .. #list, (f.folded == nil) or (f.folded and f.folded()) or false)
        rows[n].hover, rows[n].tip = function() SET.hover(e) end, nil
        if open then for _, k in ipairs(list) do draw(k) end end
      end
    elseif SET.visible(e) then
      draw(e)
    end
  end
  return n
end

-- ---------------------------------------------------------------------------
-- Window
-- ---------------------------------------------------------------------------
function RENDER.cards()
  if RG.Pages then return RG.Pages.cardsHome(0) end
  local n = 0
  local a, own, total, prints = { coins = 0 }, 0, 0, 0
  if RG.ArcadeStats then a, own, total, prints = RG.ArcadeStats() end
  local price = RG.ArcadePackPrice or 25
  local coins = a.coins or 0
  n = n + 1
  setItem(getRow(n), nil, nil, "|cffffffffYour collection|r", own .. " of " .. total .. " cards  ·  " .. prints .. " prints. Browse, sort, pin favourites to your showcase and trade extras.", GOLD .. "Open|r", "", nil)
  getRow(n).icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
  getRow(n).onClick = function() if RG.ShowArcade then RG.ShowArcade() end end
  n = n + 1
  local waiting = (RG.ArcadePacksWaiting and RG.ArcadePacksWaiting()) or 0
  setItem(getRow(n), nil, nil, "|cffffffffPack shop|r", "Open the packs you've earned, or buy new ones: five cards of items, NPCs and places, some as rare, holo or full art prints.", waiting > 0 and (GREEN .. waiting .. " to open|r") or (GOLD .. price .. " coins|r"), "", waiting > 0 and "green" or ((coins >= price) and "gold" or nil))
  getRow(n).icon:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
  getRow(n).onClick = function() if RG.ArcadeBuyNow then RG.ArcadeBuyNow() end end
  n = n + 1
  setItem(getRow(n), nil, nil, "|cffffffffWaypath Arena|r", "Duel the computer with the cards you have found. Every card plays as a minion, a spell or a weapon.  " .. GREY .. "Record " .. (a.bWins or 0) .. " won, " .. (a.bLoss or 0) .. " lost.|r", GOLD .. "Play|r", "", "gold")
  getRow(n).icon:SetTexture("Interface\\Icons\\Ability_Warrior_Challange")
  getRow(n).onClick = function() if RG.ShowBattle then RG.ShowBattle() end end
  n = n + 1
  setItem(getRow(n), nil, nil, "|cffffffffCoins|r", "You earn coins from quests, kills, skill-ups, dungeons, raids and duel wins; at 60 also elites, rares, reputation, gathering and battlegrounds." .. GREY .. "  Today's goals and the full ledger are in the collection window.|r", GOLD .. coins .. "|r", "", nil)
  getRow(n).icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
  return n
end

-- the Raid & tier page (RaidUI.lua draws it with the row helpers above); it only exists from level 58
function RENDER.raid()
  local n = 0
  if RG.RaidRender then n = RG.RaidRender(n, RG.UIKit) end
  return n
end

local TITLES = {
  character = { "Character", "How far along this character is: level, dungeons, professions, gear and raids, and what adds the most" },
  chargains = { "What Adds the Most", "Everything still to do for this character, the most first, and how much of the whole each is worth" },
  charguild = { "Guild leaderboard", "How complete your guildmates with Waypath+ are, and your characters in the guild" },
  chareveryone = { "Everyone leaderboard", "How complete every Waypath+ player your add-on has heard of is" },
  route = { "Quests", "The ordered guide, the zones' quests and your quest log" },
  gear  = { "Current Gear", "What you wear, slot by slot: where each slot stands, and every upgrade for it with where it comes from" },
  prof  = { "Professions", "Where you are in each profession, what you still need, and where to go for it" },
  settings = { "Settings", "How Waypath+ looks and what it does for you, by category" },
  gold  = { "Gold", "What to sell, what things cost, and up-to-date ways to make money" },
  camp  = { "Camping", "Campfire buffs, what to place, and the camp steps along your route" },
  dungeons = { "Dungeons", "Each dungeon's quests, bosses and loot, and the keys the dungeons ask for" },
  flights = { "Flight Paths", "Every flight master for your faction: click one and Waypath+ guides you there" },
  raidprep = { "Raid Prep", "What a raid asks of you before you can enter it, quest by quest" },
  raids = { "Raids", "Each raid: what its bosses drop for you, its best for each of your slots, and the attunement it asks for" },
  misc = { "Misc", "Quest lines worth doing for what they give you: the Sleeping Bag and the bigger bags" },
  cards = { "Cards", "Collect cards from the world and duel with them in Waypath Arena" },
  group = { "Group Play", "How grouping is going, your class duties, shared quests and finding a group" },
  raid  = { "Raid & Tier", "Your best raid upgrades, every tier set and the way to each piece" },
  bis   = { "Gear Sets", "Pre-raid best in slot and your own gear sets, slot by slot: change any slot to the item you want" },
  tiers = { "Tier Sets", "Your class's tier sets, a tab a tier: each piece, what you have and where it drops" },
  rep = { "Reputation", "Your standings, what each one gives and how to earn it" },
  repwrits = { "Writs", "The Craftsman's Writs you haven't done, by who takes them: the best stops first" },
  repcrates = { "Waylaid Crates", "Every Waylaid Crate by what a Merchant's Favor costs, and the cheapest way to fill it" },
}
-- a sub-tab's name on its button
local function subName(sub)
  return SUBLABEL[sub] or sub
end
-- ---------------------------------------------------------------------------
-- The window: one dark sheet. A rail at the left (you, the sections, your satchel, Settings and, at its foot, the
-- quick switches); a top bar with the section's name, the section's pages as underlined tabs beside it and the search
-- for everything; the list; a panel at the right for the thing picked on that page, with its buttons. A page that
-- shows one thing picked from many (a profession, a dungeon, a raid) has a strip under the top bar with that thing and
-- its own tabs (SET.stripFill). Hairlines part the regions: nothing is boxed. (The tabs had a band of their own under
-- the top bar and the quick switches a strip along the window's foot: 74 units of every page, the review of
-- 2026-12-09.)
-- ---------------------------------------------------------------------------
-- HEAD_TOP: the top bar. TAB_H: the strip under it, on a page that has one. FOOT_H: the margin at the window's foot.
-- ACT_H: the row of buttons at the foot of a page with no panel or strip.
local PAD, HEAD_TOP, TAB_H, FOOT_H, ACT_H, SHOW_W = 14, 54, 38, 10, 34, 300
local LGAP = 18          -- between the rail and the list (a row's words stand PADX further in)
local CATS_W = 196       -- the settings' categories
local SIDE_W, SIDE_MIN = 216, 56
local NAV_H = 40
local NAV_TOP = 110      -- where the sections start in the open rail
local SECLABEL = {}
for _, sec in ipairs(SECTIONS) do SECLABEL[sec.key] = sec.label end
-- Pages with the panel on the right (a function that returns what it shows), with buttons (a function that returns
-- them, the main one first) and with a strip over the list (a function that returns its label, title and line).
-- They're filled in after the page draws; see the end of this file.
local SHOWCASE, ACTIONS, HERO = {}, {}, {}
-- the ones for the view the page is on
local function panelFn()
  -- (an open dungeon has a pane of its own at the right: the keys' panel is the cards' only; its Bosses tab has the
  -- window's panel, as a raid's page has: DungeonLoot.lua)
  if state.tab == "dungeons" and state.dp then return state.dp.tab == "bosses" and RG.DungeonLootPanel or nil end
  return SHOWCASE[state.tab]
end
local function actsFn()
  if state.tab == "dungeons" then return ACTIONS.dungeons end
  return ACTIONS[state.tab]
end

local function sideWidth()
  if not frame then return SIDE_W end
  if (RG.db and RG.db.sideCollapsed) or (frame:GetWidth() or W) < 860 then return SIDE_MIN end
  return SIDE_W
end
local function contentLeft() return (frame and frame.contentLeft) or (SIDE_W + LGAP) end
-- the tabs' strip, the strip over the page, the list, the settings' categories, the panel and the buttons, for this
-- page and window size
local function placeNav()
  if not frame or not scroll then return end
  local L = contentLeft()
  local fw, fh = frame:GetWidth() or W, frame:GetHeight() or H
  local dpOpen = state.tab == "dungeons" and state.dp and true or false
  -- (a dungeon page's two columns, but its Bosses tab: that has the window's panel, as a raid's page has)
  local dp = dpOpen and state.dp.tab ~= "bosses" and RG.DungeonPage
  -- the strip under the top bar: only on a page that shows one thing picked from many, with that thing's own tabs
  -- (the section's pages are tabs in the top bar itself)
  local stripFn = RG.UIStrips[state.tab]
  local okStrip, stripSpec = pcall(function() return stripFn and stripFn() or nil end)
  if not okStrip and RG.RecordError then pcall(RG.RecordError, tostring(stripSpec)) end
  state.strip = okStrip and stripSpec or nil
  local bh = state.strip and TAB_H or 0
  local bn = frame.banner
  bn:ClearAllPoints()
  bn:SetPoint("TOPLEFT", frame, "TOPLEFT", L - LGAP, -HEAD_TOP); bn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -HEAD_TOP)
  bn:SetHeight(math.max(1, bh)); bn:SetShown(bh > 0)
  local top = HEAD_TOP + bh + (dpOpen and 10 or 0)
  -- A page that has a panel keeps it at every window size, 300 wide, so what is in it never moves about (or comes and
  -- goes) as the window is resized: the list gives up the room. The same goes for the strip over a page and the
  -- settings' list of categories. They always fit: the window can't be made narrower than leaves the list 300 beside
  -- the panel (700 wide, with the rail folded), and the rail folds below 860, where list, panel and rail fit.
  local showOn = panelFn() and true or false
  local acts = actsFn()
  -- (the dungeon cards have no buttons; a dungeon's page draws its own in its pane, under what they act on, but on its
  -- Bosses tab, where they're the panel's)
  if state.tab == "dungeons" and (dp or not dpOpen) then acts = nil end
  local right = PAD + (showOn and (SHOW_W + 8) or 0)
  local heroOn = (HERO[state.tab] and not dpOpen) and true or false
  state.showOn, state.heroOn = showOn, heroOn
  state.actMode = acts and ((heroOn and "hero") or (showOn and "panel") or "foot") or nil
  local footActs = state.actMode == "foot"
  local bottom = FOOT_H + (footActs and (sz(ACT_H) + 16) or 0)
  local heroH = heroOn and sz(74) or 0
  local hero = frame.hero
  hero:ClearAllPoints()
  hero:SetPoint("TOPLEFT", frame, "TOPLEFT", L - LGAP, -top); hero:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -top)
  hero:SetHeight(math.max(1, heroH)); hero:SetShown(heroOn)
  top = top + heroH
  local listTop = top
  -- the settings' categories, down the left of the page
  local catsOn = state.tab == "settings"
  state.catsOn = catsOn
  local cats = frame.cats
  cats:ClearAllPoints(); cats:SetPoint("TOPLEFT", frame, "TOPLEFT", L - LGAP, -top); cats:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", L - LGAP, FOOT_H)
  cats:SetWidth(CATS_W); cats:SetShown(catsOn)
  local left = L + (catsOn and (CATS_W - LGAP + 12) or 0)
  scroll:ClearAllPoints(); scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -(listTop + 6)); scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -right, bottom + 4)
  CW = math.max(300, fw - left - right)
  content:SetWidth(CW)
  local s = frame.show
  -- (Flight Paths' own search box stands over its panel)
  local sTop = top + ((state.tab == "flights" and showOn) and 40 or 0)
  s:ClearAllPoints(); s:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -sTop); s:SetWidth(SHOW_W)
  frame.showRoom = fh - sTop - FOOT_H
  frame.showRule:ClearAllPoints(); frame.showRule:SetPoint("TOPLEFT", frame, "TOPRIGHT", -(SHOW_W + 2), -top); frame.showRule:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", -(SHOW_W + 2), FOOT_H)
  frame.showRule:SetShown(showOn)
  if not showOn then s:Hide(); frame.show2:Hide() end
  if not acts then frame.acts:Hide() end
  if dp then
    -- a dungeon page has its own two columns
    CW = math.max(200, dp.layout(frame, { left = L, top = top, bottom = bottom, width = fw, height = fh, pad = PAD, scroll = scroll }))
    content:SetWidth(CW)
  end
end

-- badges: quests ready to hand in (Journey) and card packs waiting to be opened (Cards)
local function turnInsReady()
  local n = 0
  if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.IsComplete then
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
      local info = C_QuestLog.GetInfo(i)
      if info and not info.isHeader and info.questID and C_QuestLog.IsComplete(info.questID) then n = n + 1 end
    end
  end
  return n
end
local function packsWaiting() return (RG.ArcadePacksWaiting and RG.ArcadePacksWaiting()) or 0 end
RG.UITurnInsReady, RG.UIPacksWaiting = turnInsReady, packsWaiting

local function classInfo()
  local name, file = UnitClass("player")
  local cc = file and RAID_CLASS_COLORS and RAID_CLASS_COLORS[file]
  local code = cc and string.format("|cff%02x%02x%02x", math.floor(cc.r * 255), math.floor(cc.g * 255), math.floor(cc.b * 255)) or "|cffffffff"
  local icon = file and ("Interface\\Icons\\ClassIcon_" .. file:sub(1, 1) .. file:sub(2):lower()) or "Interface\\Icons\\INV_Misc_QuestionMark"
  return name or "", code, icon
end

-- the rail: you, the sections (the open one a shade lighter, in gold), the satchel
local function updateHeader()
  local sd = frame.side
  if not sd then return end
  local lvl = UnitLevel("player") or 1
  local xp, max = UnitXP and UnitXP("player") or 0, UnitXPMax and UnitXPMax("player") or 0
  local capLvl = GetMaxPlayerLevel and GetMaxPlayerLevel() or 60
  local rested = GetXPExhaustion and GetXPExhaustion() or nil
  local pct = (max and max > 0 and lvl < capLvl) and (xp / max) or 1
  local cname, ccode, cicon = classInfo()
  sd.name:SetText(UnitName("player") or "")
  sd.port:SetTexture(cicon)
  sd.cls:SetText(ccode .. ((RG.ClassSupported and RG.ActiveClass and RG.ActiveClass.name) or cname) .. "|r  ·  level " .. lvl)
  sd.xp:SetMinMaxValues(0, 1); sd.xp:SetValue(pct)
  if rested and rested > 0 then sd.xp:SetStatusBarColor(0.44, 0.66, 0.94) else sd.xp:SetStatusBarColor(unpack(T.gold)) end
  local bits = {}
  if lvl < capLvl and max and max > 0 then
    bits[#bits + 1] = math.floor(pct * 100) .. "%"
    local avg
    if RG.Pace then local _, _, a = RG.Pace(); avg = a end
    if avg and avg > 0 then bits[#bits + 1] = "~" .. math.max(1, math.floor(avg * (1 - pct) / 60 + 0.5)) .. "m to " .. (lvl + 1) end
    if rested and rested > 0 then bits[#bits + 1] = "|cff8fbaf3rested|r" end
  else bits[#bits + 1] = "max level" end
  sd.sub:SetText(table.concat(bits, "  ·  "))
  -- sections
  local cur = parentOf(state.tab)
  local badge = { journey = turnInsReady(), cards = packsWaiting() }
  local full = sideWidth() == SIDE_W
  local function paint(b, on)
    b.bg:SetShown(on); b.bar:SetShown(on)
    b.bg:SetColorTexture(T.pick[1], T.pick[2], T.pick[3], 1); b.bar:SetColorTexture(T.gold[1], T.gold[2], T.gold[3], 1)
    b.on = on
    local c = on and T.title or T.dim
    b.text:SetTextColor(c[1], c[2], c[3], 1); b.icon:SetVertexColor(c[1], c[2], c[3], 1)
  end
  for _, b in ipairs(sd.nav) do
    paint(b, b.key == cur and state.tab ~= "settings")
    local n = badge[b.key] or 0
    b.badge:SetShown(n > 0 and full); b.badgeT:SetText(n > 9 and "9+" or n); b.dot:SetShown(n > 0 and not full)
  end
  paint(sd.settings, state.tab == "settings")
  -- the satchel
  sd.hearth:SetText(GetBindLocation and GetBindLocation() or "?")
  sd.gold:SetText(RG.Money and RG.Money(GetMoney and GetMoney() or 0) or "")
  -- ...and the other currencies you hold, a line each: as many as there is room for between the sections and the
  -- satchel's two lines (relayout hides the whole satchel when even those don't fit)
  local cur = RG.Currencies and RG.Currencies() or {}
  local room = (frame:GetHeight() or H) - (NAV_TOP + #sd.nav * NAV_H) - NAV_H - 34 - 74 - (frame.quickH or 0)
  local shown = math.max(0, math.min(#cur, math.floor(room / 18)))
  for i = 1, math.max(shown, #sd.curRows) do
    local v = sd.curRows[i]
    if i <= shown then
      if not v then v = sd.satRow(2 + i, "", true); sd.curRows[i] = v end
      v:SetText(tostring(cur[i].quantity)); v:Show()
      v.label:SetText(RG.CURRENCY_SHORT[cur[i].name] or cur[i].name); v.label:SetWidth(math.max(40, SIDE_W - 39 - 10 - (v:GetStringWidth() or 20))); v.label:Show()
    elseif v then v:Hide(); v.label:Hide() end
  end
  sd.satchel:SetHeight(74 + shown * 18)
end

-- ---------------------------------------------------------------------------
-- The panel on the right, the strip over the page, and the page's buttons
-- ---------------------------------------------------------------------------
local function newFS(parent, path, size, color, justify)
  local f = parent:CreateFontString(nil, "OVERLAY"); font(f, path, size)
  if color then f:SetTextColor(color[1], color[2], color[3], 1) end
  f:SetJustifyH(justify or "LEFT")
  return f
end
local MEDIA = "Interface\\AddOns\\Waypath\\Media\\"
local SPAD = 20   -- the panel's inner margin
local function showLine(box, i)
  local l = box.lines[i]
  if l then return l end
  l = CreateFrame("Button", nil, box)
  l.dot = l:CreateTexture(nil, "ARTWORK"); l.dot:SetSize(10, 10); l.dot:SetPoint("TOPLEFT", 0, -3)
  l.t = newFS(l, FONT_BODY, 12, T.text); l.t:SetJustifyV("TOP")
  l.r = newFS(l, FONT_BODY, 12, T.dim, "RIGHT"); l.r:SetPoint("TOPRIGHT", 0, 0)
  l.hl = l:CreateTexture(nil, "HIGHLIGHT"); l.hl:SetPoint("TOPLEFT", -4, 2); l.hl:SetPoint("BOTTOMRIGHT", 4, -2); l.hl:SetColorTexture(1, 1, 1, 0.05)
  l:RegisterForClicks("AnyUp")
  -- (a card's item: Shift-click links it in chat, Ctrl-click tries it on; its right-click is the line's rightFn)
  l:SetScript("OnClick", function(self, button)
    if button == "RightButton" and self.rightFn then self.rightFn() return end
    if self.itemID and IsModifiedClick then
      local _, link = itemName(self.itemID)
      local insert = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
      if link and IsModifiedClick("CHATLINK") and insert then insert(link) return end
      if link and IsModifiedClick("DRESSUP") and DressUpItemLink then DressUpItemLink(link) return end
    end
    if self.fn then self.fn() end
  end)
  l:SetScript("OnEnter", function(self) if self.tip then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show() end end)
  l:SetScript("OnLeave", function() GameTooltip:Hide() end)
  box.lines[i] = l
  return l
end
-- A line as a card (e.card): a box with the item's icon, its words beside it and its gain at the right; the picked one
-- edged in gold. Its icon shows the item's tooltip (only the icon, as on the Gear tabs' tiles). Made the first time a
-- line is one.
local CARD_BG, CARD_EDGE, CARD_SEL = { 0.102, 0.071, 0.043 }, { 0.227, 0.165, 0.086 }, { 0.847, 0.71, 0.416 }
local function cardParts(l)
  if l.cbg then return end
  l.cbg = l:CreateTexture(nil, "BACKGROUND"); l.cbg:SetAllPoints(l)
  l.cedge = {}
  for k = 1, 4 do l.cedge[k] = l:CreateTexture(nil, "BORDER") end
  l.cedge[1]:SetPoint("TOPLEFT"); l.cedge[1]:SetPoint("TOPRIGHT"); l.cedge[1]:SetHeight(1)
  l.cedge[2]:SetPoint("BOTTOMLEFT"); l.cedge[2]:SetPoint("BOTTOMRIGHT"); l.cedge[2]:SetHeight(1)
  l.cedge[3]:SetPoint("TOPLEFT"); l.cedge[3]:SetPoint("BOTTOMLEFT"); l.cedge[3]:SetWidth(1)
  l.cedge[4]:SetPoint("TOPRIGHT"); l.cedge[4]:SetPoint("BOTTOMRIGHT"); l.cedge[4]:SetWidth(1)
  l.icEdge = l:CreateTexture(nil, "ARTWORK")
  l.ic = l:CreateTexture(nil, "OVERLAY"); l.ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  l.iconHit = CreateFrame("Button", nil, l)
  l.iconHit:SetAllPoints(l.icEdge)
  l.iconHit:RegisterForClicks("AnyUp")
  l.iconHit:SetScript("OnEnter", function(self)
    local line = self:GetParent()
    if line.LockHighlight then line:LockHighlight() end
    if not line.itemID then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    if not pcall(GameTooltip.SetItemByID, GameTooltip, line.itemID) then GameTooltip:SetText("Item " .. tostring(line.itemID)) end
    GameTooltip:Show()
  end)
  l.iconHit:SetScript("OnLeave", function(self) local line = self:GetParent(); if line.UnlockHighlight then line:UnlockHighlight() end; GameTooltip:Hide() end)
  l.iconHit:SetScript("OnClick", function(self, button) local line = self:GetParent(); local fn = line:GetScript("OnClick"); if fn then fn(line, button) end end)
end
local function cardShow(l, on)
  if not l.cbg then return end
  l.cbg:SetShown(on); l.icEdge:SetShown(on); l.ic:SetShown(on); l.iconHit:SetShown(on)
  for k = 1, 4 do l.cedge[k]:SetShown(on) end
end
-- A plain line's icon as an item: its tooltip on the icon alone (as on the Gear tabs), Shift-click links it, Ctrl-click
-- tries it on. Made the first time a line has one.
function SET.lineItem(l, id)
  local b = l.itemHit
  if not id then if b then b:Hide() end return end
  if not b then
    b = CreateFrame("Button", nil, l); l.itemHit = b
    b:SetAllPoints(l.dot)
    b:RegisterForClicks("AnyUp")
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      if self.id and pcall(GameTooltip.SetItemByID, GameTooltip, self.id) then GameTooltip:Show() end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self, button) local fn = l:GetScript("OnClick"); if fn then fn(l, button) end end)
  end
  b.id = id
  b:Show()
end
-- What a checklist's part and a box of totals add to a panel's line (made the first time a line is one, put away for
-- every other line).
function SET.lineExtras(l)
  if l.pbox then
    l.pbox:Hide(); l.pin:Hide(); l.pmark:Hide(); l.pbar:Hide(); l.act:Hide()
    l.seg[1]:Hide(); l.seg[2]:Hide()
  end
  if l.bx then l.bx:Hide() end
  if l.tl then for _, b in ipairs(l.tl) do b:Hide() end end
  if l.pp then for _, b in ipairs(l.pp) do b:Hide() end end
end
-- A part of a step, as a line of a checklist (the review's P6, 2026-12-09: the bullets looked like radio buttons, and
-- "buy or make" was two rows with OR between them):
--   e = { part = true, text (its name), right (have / need), done, bar = { have, need },
--         ways = { { label, on, fn, tip }, { ... } }  (two ways to get it: a switch, the one that's on filled),
--         act = { text, right, fn, tip }              (what to do about it, with its price) }
-- A click on the name is the line's own (e.fn); the switch and the line under it have their own. Returns its height.
function SET.partLine(l, e, width, fsz)
  if not l.pbox then
    l.pbox = l:CreateTexture(nil, "BORDER"); l.pin = l:CreateTexture(nil, "ARTWORK")
    l.pmark = l:CreateTexture(nil, "OVERLAY"); l.pmark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    l.pbar = CreateFrame("StatusBar", nil, l); l.pbar:SetStatusBarTexture(WHITE); l.pbar:SetHeight(3)
    local bi = l.pbar:CreateTexture(nil, "BACKGROUND"); bi:SetAllPoints(); bi:SetColorTexture(T.line[1], T.line[2], T.line[3], 1)
    local function tipOn(self) if self.tip then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show() end end
    local function tipOff() GameTooltip:Hide() end
    l.act = CreateFrame("Button", nil, l); l.act:RegisterForClicks("AnyUp")
    l.act.t = newFS(l.act, FONT_BODY, 11, T.dim); l.act.t:SetJustifyV("TOP"); l.act.t:SetPoint("TOPLEFT", 0, 0)
    l.act.r = newFS(l.act, FONT_BODY, 11, T.dim, "RIGHT"); l.act.r:SetPoint("TOPRIGHT", 0, 0)
    local ahl = l.act:CreateTexture(nil, "HIGHLIGHT"); ahl:SetPoint("TOPLEFT", -4, 2); ahl:SetPoint("BOTTOMRIGHT", 4, -2); ahl:SetColorTexture(1, 1, 1, 0.05)
    l.act:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
    l.act:SetScript("OnEnter", tipOn); l.act:SetScript("OnLeave", tipOff)
    l.seg = {}
    for i = 1, 2 do
      local b = CreateFrame("Button", nil, l, "BackdropTemplate"); l.seg[i] = b
      b:RegisterForClicks("AnyUp")
      b.t = newFS(b, FONT_BODY, 11, T.dim, "CENTER"); b.t:SetPoint("CENTER", 0, 0); b.t:SetWordWrap(false)
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 1, 1, 0.06)
      b:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
      b:SetScript("OnEnter", tipOn); b:SetScript("OnLeave", tipOff)
    end
  end
  local g = T.green
  -- the tick box
  local bs = math.max(10, math.floor(fsz * 0.95 + 0.5))
  local ind = bs + 8
  l.pbox:SetSize(bs, bs); l.pbox:ClearAllPoints(); l.pbox:SetPoint("TOPLEFT", l, "TOPLEFT", 0, -1)
  l.pin:SetSize(bs - 2, bs - 2); l.pin:ClearAllPoints(); l.pin:SetPoint("CENTER", l.pbox, "CENTER", 0, 0)
  if e.done then
    l.pbox:SetColorTexture(g[1], g[2], g[3], 1); l.pin:SetColorTexture(g[1] * 0.3, g[2] * 0.3, g[3] * 0.3, 1)
    l.pmark:SetSize(bs + 4, bs + 4); l.pmark:ClearAllPoints(); l.pmark:SetPoint("CENTER", l.pbox, "CENTER", 0, 0)
  else
    l.pbox:SetColorTexture(T.edge[1], T.edge[2], T.edge[3], 1); l.pin:SetColorTexture(T.bg[1], T.bg[2], T.bg[3], 1)
  end
  l.pbox:Show(); l.pin:Show(); l.pmark:SetShown(e.done and true or false)
  -- its name, and how many you have of how many
  local rw = (e.right and e.right ~= "") and (l.r:GetStringWidth() + 10) or 0
  l.r:ClearAllPoints(); l.r:SetPoint("TOPRIGHT", 0, 0)
  l.t:ClearAllPoints(); l.t:SetPoint("TOPLEFT", ind, 0); l.t:SetText(e.text or "")
  local y = math.max(bs + 1, math.ceil(fitText(l.t, width - ind - rw))) + 4
  if e.bar then
    local have, need = e.bar[1] or 0, math.max(1, e.bar[2] or 1)
    l.pbar:SetMinMaxValues(0, need); l.pbar:SetValue(math.min(have, need))
    if have >= need then l.pbar:SetStatusBarColor(g[1], g[2], g[3], 1) else l.pbar:SetStatusBarColor(T.gold[1], T.gold[2], T.gold[3], 1) end
    l.pbar:ClearAllPoints(); l.pbar:SetPoint("TOPLEFT", l, "TOPLEFT", ind, -(y + 1)); l.pbar:SetPoint("TOPRIGHT", l, "TOPRIGHT", 0, -(y + 1))
    l.pbar:Show()
    y = y + 3 + 6
  end
  -- two ways to get it: a switch
  if e.ways and #e.ways == 2 then
    local sh = math.max(18, sz(20))
    local need = {}
    for i = 1, 2 do
      local b = l.seg[i]
      font(b.t, FONT_BODY, sz(11)); b.t:SetWidth(0); b.t:SetText(e.ways[i].label or "")
      need[i] = math.ceil(b.t:GetStringWidth() or 40) + 16
    end
    -- (side by side, joined; one over the other, each as wide as the wider, when the panel is too narrow for both:
    -- big text)
    local stacked = need[1] + need[2] - 1 > width - ind
    local same = math.min(width - ind, math.max(need[1], need[2]))
    local x = ind
    for i = 1, 2 do
      local w, b = e.ways[i], l.seg[i]
      local bw = stacked and same or need[i]
      b.t:SetWidth(bw - 8)
      if w.on then tile(b, T.pick, { T.gold[1], T.gold[2], T.gold[3], 1 }); b.t:SetTextColor(T.title[1], T.title[2], T.title[3], 1)
      else tile(b, NONE, T.edge); b.t:SetTextColor(T.dim[1], T.dim[2], T.dim[3], 1) end
      b:SetSize(bw, sh); b:ClearAllPoints(); b:SetPoint("TOPLEFT", l, "TOPLEFT", stacked and ind or x, -(y + (stacked and (i - 1) * (sh - 1) or 0)))
      b.fn, b.tip, b.on = w.fn, w.tip, w.on
      b:Show()
      x = x + bw - 1
    end
    y = y + (stacked and (2 * sh - 1) or sh) + 5
  end
  -- what to do about it, and what it costs
  local a = e.act
  if a and a.text and a.text ~= "" then
    font(l.act.t, FONT_BODY, sz(11)); font(l.act.r, FONT_BODY, sz(11))
    l.act.r:SetText(a.right or "")
    local arw = (a.right and a.right ~= "") and (l.act.r:GetStringWidth() + 10) or 0
    l.act.t:SetText(a.text)
    local ah = math.max(12, math.ceil(fitText(l.act.t, width - ind - arw)))
    l.act:SetSize(width - ind, ah); l.act:ClearAllPoints(); l.act:SetPoint("TOPLEFT", l, "TOPLEFT", ind, -y)
    l.act.fn, l.act.tip = a.fn, a.tip
    l.act:EnableMouse((a.fn or a.tip) and true or false)
    l.act:Show()
    y = y + ah + 2
  end
  return y
end
-- A box of totals: e = { box = { { label, value }, ... } }, a label at the left and its figure at the right, a line each
function SET.boxLine(l, e, width, fsz)
  if not l.bx then
    l.bx = CreateFrame("Frame", nil, l, "BackdropTemplate")
    l.bx.rows = {}
  end
  local bx = l.bx
  tile(bx, T.box, T.boxEdge)
  l.t:SetText(""); l.r:SetText("")
  local pad, rh = 9, fsz + 7
  for i, d in ipairs(e.box) do
    local row = bx.rows[i]
    if not row then
      row = { k = newFS(bx, FONT_BODY, 11, T.dim), v = newFS(bx, FONT_BODY, 11, T.ink, "RIGHT") }
      bx.rows[i] = row
    end
    font(row.k, FONT_BODY, fsz); font(row.v, FONT_BODY, fsz)
    row.k:SetText(d[1] or ""); row.v:SetText(d[2] or "")
    row.k:ClearAllPoints(); row.k:SetPoint("TOPLEFT", bx, "TOPLEFT", pad, -(pad - 2 + (i - 1) * rh))
    row.v:ClearAllPoints(); row.v:SetPoint("TOPRIGHT", bx, "TOPRIGHT", -pad, -(pad - 2 + (i - 1) * rh))
    row.k:Show(); row.v:Show()
  end
  for i = #e.box + 1, #bx.rows do bx.rows[i].k:Hide(); bx.rows[i].v:Hide() end
  local h = 2 * pad - 4 + #e.box * rh - 4
  bx:ClearAllPoints(); bx:SetPoint("TOPLEFT", l, "TOPLEFT", 0, 0); bx:SetSize(width, h)
  bx:Show()
  return h
end
-- Numbers in boxes, two to a row (a raid's week at a glance, the user's pick of 2026-12-16):
--   e = { tiles = { { label, value, color, tip }, ... } }. Returns its height.
function SET.tilesLine(l, e, width, fsz)
  l.tl = l.tl or {}
  l.t:SetText(""); l.r:SetText("")
  local gap, pad = 8, 9
  local tw = math.floor((width - gap) / 2)
  local th = sz(10) + sz(17) + 2 * pad + 4
  for i, d in ipairs(e.tiles) do
    local b = l.tl[i]
    if not b then
      b = CreateFrame("Frame", nil, l, "BackdropTemplate")
      b.k = newFS(b, FONT_BODY, 10, T.mute); b.v = newFS(b, FONT_DISP, 17, T.ink)
      b:SetScript("OnEnter", function(self) if self.tip then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show() end end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      l.tl[i] = b
    end
    tile(b, T.panel, T.boxEdge)
    font(b.k, FONT_BODY, sz(10)); b.k:SetText(d[1] or ""); b.k:SetWidth(tw - 2 * pad); b.k:SetWordWrap(false)
    b.k:SetTextColor(T.mute[1], T.mute[2], T.mute[3], 1)
    local vs = sz(17)
    font(b.v, FONT_DISP, vs); b.v:SetWidth(0); b.v:SetText(d[2] or ""); b.v:SetWordWrap(false)
    while vs > 10 and (b.v:GetStringWidth() or 0) > tw - 2 * pad do vs = vs - 1; font(b.v, FONT_DISP, vs) end
    local c = d[3] or T.ink
    b.v:SetTextColor(c[1], c[2], c[3], 1)
    b.k:ClearAllPoints(); b.k:SetPoint("TOPLEFT", b, "TOPLEFT", pad, -pad)
    b.v:ClearAllPoints(); b.v:SetPoint("TOPLEFT", b.k, "BOTTOMLEFT", 0, -3)
    b.tip = d[4]; b:EnableMouse(d[4] and true or false)
    local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", l, "TOPLEFT", col * (tw + gap), -row * (th + gap)); b:SetSize(tw, th)
    b:Show()
  end
  for i = #e.tiles + 1, #l.tl do l.tl[i]:Hide() end
  local rows = math.ceil(#e.tiles / 2)
  return rows * th + math.max(0, rows - 1) * gap
end
-- A row of numbered boxes, one for each of a raid's bosses: green when killed this week, edged gold when it's the one
-- picked, dim when nothing it drops is known; a click picks it, the tooltip names it.
--   e = { pips = { { text, done, dim, sel, fn, tip }, ... } }. Returns its height.
function SET.pipsLine(l, e, width, fsz)
  l.pp = l.pp or {}
  l.t:SetText(""); l.r:SetText("")
  local gap, n = 5, #e.pips
  local per = n
  while per > 1 and (width - (per - 1) * gap) / per < sz(20) do per = per - 1 end
  per = math.ceil(n / math.ceil(n / math.max(1, per)))   -- (rows as even as they go: 13 is 7 and 6, not 9 and 4)
  -- (no wider than a square and a bit: Onyxia's one box was the panel's whole width)
  local pw, ph = math.min(sz(34), math.floor((width - (per - 1) * gap) / math.max(1, per))), sz(26)
  for i, d in ipairs(e.pips) do
    local b = l.pp[i]
    if not b then
      b = CreateFrame("Button", nil, l, "BackdropTemplate")
      b.t = newFS(b, FONT_SEMI, 11, T.ink, "CENTER"); b.t:SetPoint("CENTER", 0, 0)
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 1, 1, 0.08)
      b:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
      b:SetScript("OnEnter", function(self) if self.tip then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show() end end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      l.pp[i] = b
    end
    local g = T.green
    local edge = d.sel and T.gold or (d.done and { g[1], g[2], g[3], 1 }) or (d.dim and T.boxEdge) or T.edge
    tile(b, d.done and { 0.11, 0.2, 0.11, 1 } or T.panel, edge)
    font(b.t, FONT_SEMI, sz(11)); b.t:SetText(d.text or tostring(i))
    local c = d.done and g or (d.dim and T.mute) or T.ink
    b.t:SetTextColor(c[1], c[2], c[3], 1)
    b.fn, b.tip = d.fn, d.tip
    local col, row = (i - 1) % per, math.floor((i - 1) / per)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", l, "TOPLEFT", col * (pw + gap), -row * (ph + gap)); b:SetSize(pw, ph)
    b:Show()
  end
  for i = n + 1, #l.pp do l.pp[i]:Hide() end
  local rows = math.ceil(n / math.max(1, per))
  return rows * ph + math.max(0, rows - 1) * gap
end
-- spec.banner (a place's picture, RG.PlaceArt's values): the picture across the panel's top with the name and its line
-- on it, in place of the icon beside the name (a raid's page, the user's pick of 2026-12-16). Returns the y under it,
-- or nil when the spec has none.
function SET.banner(s, spec, w, y)
  if not s.bnr then
    local b = CreateFrame("Frame", nil, s, "BackdropTemplate")
    b.art = b:CreateTexture(nil, "ARTWORK", nil, 0); b.fade = b:CreateTexture(nil, "ARTWORK", nil, 1)
    b.st = b:CreateTexture(nil, "ARTWORK", nil, 2); b.st:SetPoint("TOPLEFT", 1, -1); b.st:SetPoint("TOPRIGHT", -1, -1)
    b.sb = b:CreateTexture(nil, "ARTWORK", nil, 2); b.sb:SetPoint("BOTTOMLEFT", 1, 1); b.sb:SetPoint("BOTTOMRIGHT", -1, 1)
    b.title = newFS(b, FONT_DISP, 18, T.title); b.sub = newFS(b, FONT_BODY, 11.5, T.subT)
    s.bnr = b
  end
  local b = s.bnr
  if not (spec.banner and spec.banner[1]) then
    b:Hide(); s.iconBox:Show(); s.title:Show()
    return nil
  end
  local h = sz(108)
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", s, "TOPLEFT", SPAD, -y); b:SetSize(w, h)
  tile(b, T.box, T.edge)
  local pictured = RG.DrawCardArt and RG.DrawCardArt(b.art, b.fade, spec.banner, w - 2, h - 2, T.box)
  if RG.CardShade then RG.CardShade(b.st, b.sb, h - 2, pictured and true or false) end
  font(b.sub, FONT_BODY, sz(11.5)); b.sub:SetText(spec.sub or ""); b.sub:SetWidth(w - 20); b.sub:SetWordWrap(false)
  b.sub:ClearAllPoints(); b.sub:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 10, 8)
  local ts = sz(18)
  font(b.title, FONT_DISP, ts); b.title:SetWidth(0); b.title:SetText(spec.title or ""); b.title:SetWordWrap(false)
  while ts > 12 and (b.title:GetStringWidth() or 0) > w - 20 do ts = ts - 1; font(b.title, FONT_DISP, ts) end
  b.title:SetWidth(w - 20); b.title:SetTextColor(T.title[1], T.title[2], T.title[3], 1)
  b.title:ClearAllPoints(); b.title:SetPoint("BOTTOMLEFT", b.sub, "TOPLEFT", 0, 3)
  b:Show(); s.iconBox:Hide(); s.title:Hide(); s.sub:Hide()
  return y + h + 12
end
-- (spec.model = { npc = NPC ID } or { display = display ID }: the creature in a box across the panel, under the name;
-- Journey > Quests' step card. Not inside an instance, where models aren't asked for, as the tracker's card does. One
-- that doesn't load is left out.) Returns the new y, or nil with no model.
function SET.model(s, spec, w, y)
  local m = spec.model
  local inInst = IsInInstance and select(1, IsInInstance())
  if not (m and (m.npc or m.display)) or inInst then
    if s.mdlBox then s.mdlBox:Hide() end
    return nil
  end
  if not s.mdlBox then
    local b = CreateFrame("Frame", nil, s, "BackdropTemplate")
    local ok, mf = pcall(CreateFrame, "DressUpModel", nil, b)
    if not (ok and mf) then return nil end
    mf:SetPoint("TOPLEFT", 1, -1); mf:SetPoint("BOTTOMRIGHT", -1, 1)
    -- (the whole creature, at the size it has once loaded: the game fixes a model's camera at its frame's size then)
    local function fit(self)
      pcall(function()
        if self.SetPortraitZoom then self:SetPortraitZoom(0) end
        if self.SetPosition then self:SetPosition(0, 0, 0) end
        if self.SetFacing then self:SetFacing(0.45) end
        if self.SetCamDistanceScale then
          local fid = self.GetModelFileID and self:GetModelFileID()
          self:SetCamDistanceScale((fid and RG.MODEL_CAM and RG.MODEL_CAM[fid]) or 1)
        end
      end)
    end
    mf:SetScript("OnModelLoaded", fit)
    b.mf, b.fit = mf, fit
    s.mdlBox = b
  end
  local b = s.mdlBox
  local h = sz(150)
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", s, "TOPLEFT", SPAD, -y); b:SetSize(w, h)
  tile(b, T.box, T.edge)
  local key = m.display and ("d" .. m.display) or ("n" .. m.npc)
  if b.cur ~= key then
    b.cur = key
    if b.mf.ClearModel then pcall(b.mf.ClearModel, b.mf) end
    local ok
    if m.display and b.mf.SetDisplayInfo then ok = pcall(b.mf.SetDisplayInfo, b.mf, m.display)
    else ok = pcall(b.mf.SetCreature, b.mf, m.npc) end
    if not ok then b.cur = nil; b:Hide() return nil end
    b.fit(b.mf)
  end
  b:Show()
  return y + h + 12
end
-- the lines of a box from y down; each { text, right, dot = "ring" | "disc" | "bell" | "check", fn, tip }, or { head = text },
-- a small heading over the lines after it. Returns the new y.
-- A card (Current Gear's upgrades): { card = true, itemID, icon, quality, sel, text, right, fn, rightFn, tip, line }; once
-- one doesn't fit, none after it shows (the page brings the rest: fillShowcase's footer). A plain line with seq = true
-- does the same; with tipItem = an item's ID, its icon shows the item's tooltip.
local function fillLines(box, list, y, width, room)
  local shown, full = 0, false
  -- The dot follows the text size. A fixed 10 unit dot hung 3 below the line's top sat low beside small text and high
  -- beside big text (the user's screenshot, 2026-12-05). It is centred on the first line (a little over half a font size
  -- down from the top, as the tracker's bullets are) and is 10 across at the default text size, as it was.
  local fsz = sz(11.5)
  local dsz = math.max(8, math.floor(fsz * 0.72 + 0.5))
  local dotTop = math.floor(fsz * 0.53 - dsz / 2 + 0.5)
  for i, e in ipairs(list or {}) do
    local l = showLine(box, i)
    font(l.t, FONT_BODY, fsz); font(l.r, FONT_BODY, fsz)
    l.r:SetText(e.right or "")
    local rw = (e.right and e.right ~= "") and (l.r:GetStringWidth() + 10) or 0
    local isz = (e.icon and not e.card) and (fsz + 3) or nil
    local indent = (isz and (isz + 7)) or (e.dot and (dsz + 7)) or 0
    l.itemID, l.rightFn, l.line = (e.card and e.itemID) or e.tipItem, e.rightFn, e.line
    SET.lineItem(l, not e.card and e.tipItem or nil)
    SET.lineExtras(l)
    if e.part or e.box or e.tiles or e.pips then
      -- a part of a checklist (a tick box, its name and count, a bar, and what to do about it), a box of totals, numbers
      -- in boxes, or a row of numbered boxes
      cardShow(l, false)
      l.dot:Hide()
      local h = (e.part and SET.partLine(l, e, width, fsz)) or (e.box and SET.boxLine(l, e, width, fsz))
        or (e.tiles and SET.tilesLine(l, e, width, fsz)) or SET.pipsLine(l, e, width, fsz)
      if room and y + h > room then l:Hide()
      else
        l:SetSize(width, h); l:ClearAllPoints(); l:SetPoint("TOPLEFT", box, "TOPLEFT", SPAD, -y)
        l.fn, l.tip = e.fn, e.tip
        l:EnableMouse((e.fn or e.tip) and true or false)
        l:Show(); shown = shown + 1
        y = y + h + (e.gap or 9)
      end
    elseif e.head then
      cardShow(l, false)
      l.dot:Hide()
      font(l.t, FONT_HEAD, sz(10.5))
      l.t:SetText(string.format("|cff%02x%02x%02x%s|r", T.gold[1] * 255, T.gold[2] * 255, T.gold[3] * 255, e.head:upper()))
      l.t:ClearAllPoints(); l.t:SetPoint("TOPLEFT", 0, 0)
      local h = math.max(12, math.ceil(fitText(l.t, width)))
      local top = y + (i > 1 and 10 or 0)
      if room and top + h + 10 + fsz > room then l:Hide()   -- (no heading with no line under it)
      else
        l:SetSize(width, h); l:ClearAllPoints(); l:SetPoint("TOPLEFT", box, "TOPLEFT", SPAD, -top)
        l.fn, l.tip = nil, nil
        l:EnableMouse(false)
        l:Show(); shown = shown + 1
        y = top + h + 10
      end
    elseif e.card then
      cardParts(l)
      local pad, isz = 6, math.max(22, sz(28))
      local edge = e.sel and CARD_SEL or CARD_EDGE
      l.cbg:SetColorTexture(CARD_BG[1], CARD_BG[2], CARD_BG[3], 1)
      for k = 1, 4 do l.cedge[k]:SetColorTexture(edge[1], edge[2], edge[3], 1) end
      local qc = e.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[e.quality]
      l.icEdge:SetSize(isz + 2, isz + 2); l.icEdge:ClearAllPoints(); l.icEdge:SetPoint("TOPLEFT", l, "TOPLEFT", pad, -pad)
      if qc then l.icEdge:SetColorTexture(qc.r, qc.g, qc.b, 0.9) else l.icEdge:SetColorTexture(T.edge[1], T.edge[2], T.edge[3], 1) end
      l.ic:SetSize(isz, isz); l.ic:ClearAllPoints(); l.ic:SetPoint("CENTER", l.icEdge, "CENTER", 0, 0); l.ic:SetTexture(e.icon or 134400)
      cardShow(l, true)
      local tx = pad + isz + 2 + 8
      l.t:ClearAllPoints(); l.t:SetPoint("TOPLEFT", tx, -(pad - 1)); l.t:SetText(e.text or "")
      l.r:ClearAllPoints(); l.r:SetPoint("TOPRIGHT", -(pad + 2), -(pad - 1))
      local th = math.ceil(fitText(l.t, width - tx - rw - pad))
      -- (measured word by word, as the game wraps: fitText's guess leaves room for a line more, which shows in a box)
      local exact = RG.TierPage and RG.TierPage.wrapHeight
      if exact then th = math.max(1, math.ceil(exact(l.t, width - tx - rw - pad))); l.t:SetHeight(th) end
      local h = math.max(th + 2 * pad - 2, isz + 2 + 2 * pad)
      l.dot:Hide()
      if full or (room and y + h > room) then l:Hide(); full = true
      else
        l:SetSize(width, h); l:ClearAllPoints(); l:SetPoint("TOPLEFT", box, "TOPLEFT", SPAD, -y)
        l.fn, l.tip = e.fn, e.tip
        l:EnableMouse(true)
        l:Show(); shown = shown + 1
        y = y + h + 6
      end
    else
    cardShow(l, false)
    l.r:ClearAllPoints(); l.r:SetPoint("TOPRIGHT", 0, 0)
    l.t:ClearAllPoints(); l.t:SetPoint("TOPLEFT", indent, 0); l.t:SetText(e.text or "")
    local th = math.ceil(fitText(l.t, width - indent - rw))
    l.dot:SetTexCoord(0, 1, 0, 1)
    if isz then l.dot:SetTexture(e.icon); l.dot:SetTexCoord(0.07, 0.93, 0.07, 0.93); l.dot:SetVertexColor(1, 1, 1, 1)
    elseif e.dot == "check" then l.dot:SetTexture(MEDIA .. "Check"); l.dot:SetVertexColor(T.green[1], T.green[2], T.green[3], 1)
    elseif e.dot == "bell" then l.dot:SetTexture(MEDIA .. "Icons\\Bell"); l.dot:SetVertexColor(T.gold[1], T.gold[2], T.gold[3], 1)
    elseif e.dot then l.dot:SetTexture(MEDIA .. (e.dot == "disc" and "Disc" or "Ring")); l.dot:SetVertexColor(e.dotDim and T.edge[1] or T.gold[1], e.dotDim and T.edge[2] or T.gold[2], e.dotDim and T.edge[3] or T.gold[3], 1) end
    local ds, off = isz or dsz, 0
    if e.dot == "check" and not isz then ds = dsz + 6; off = 3 end   -- (a tick is thin: bigger than a dot, on the same centre)
    l.dot:SetSize(ds, ds); l.dot:ClearAllPoints(); l.dot:SetPoint("TOPLEFT", l, "TOPLEFT", -off, isz and 0 or (off - dotTop))
    l.dot:SetShown((e.dot or isz) and true or false)
    if (e.seq and full) or (room and y + th > room) then l:Hide(); full = full or e.seq or false
    else
      l:SetSize(width, math.max(th, 12)); l:ClearAllPoints(); l:SetPoint("TOPLEFT", box, "TOPLEFT", SPAD, -y)
      l.fn, l.tip = e.fn, e.tip
      l:EnableMouse((e.fn or e.tip) and true or false)
      l:Show(); shown = shown + 1
      y = y + math.max(th, 12) + 7 + (e.gap or 0)   -- (e.gap: more room under it, as between an item's sources)
    end
    end
  end
  for i = #(list or {}) + 1, #box.lines do box.lines[i]:Hide() end
  return y, shown
end

-- The page's buttons: the main one filled with the accent, the others an outline. They stand where the thing they act
-- on is: in the strip over the page, in the panel under what it shows, or (a page with neither) in a row at its foot.
local function buildActions()
  local a = CreateFrame("Frame", nil, frame); frame.acts = a
  a.btns = {}
  a:Hide()
end
local function actButton(i)
  local a = frame.acts
  local b = a.btns[i]
  if b then return b end
  b = CreateFrame("Button", nil, a, "BackdropTemplate")
  b.t = b:CreateFontString(nil, "OVERLAY"); b.t:SetPoint("CENTER", 0, 0)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetPoint("TOPLEFT", 1, -1); b.hl:SetPoint("BOTTOMRIGHT", -1, 1); b.hl:SetColorTexture(1, 1, 1, 0.07)
  b:SetScript("OnClick", function(self) if self.fn and not self.off then if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115) end; self.fn() end end)
  b:SetScript("OnEnter", function(self) if self.tip then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show() end end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  a.btns[i] = b
  return b
end
--- list: { { label, fn, tip, off = true when it can't be used now }, ... }; the first is the main button.
--- mode "hero": one row, right-aligned in `width`, the main one last; "panel": rows that wrap inside `width`;
--- "foot": one row from the left. Returns the height they take and the width used.
local function fillActions(list, mode, width)
  local a = frame.acts
  if not a then return 0, 0 end
  if not list or #list == 0 or not mode then a:Hide(); return 0, 0 end
  local bh, gap = sz(mode == "panel" and 28 or ACT_H - 4), 8
  local sized = {}
  for i, e in ipairs(list) do
    local b = actButton(i)
    local main = i == 1
    font(b.t, FONT_DISP, sz(mode == "panel" and 12.5 or 13.5)); b.t:SetText(RG.TitleCase(e[1] or ""))
    if main then tile(b, { T.gold[1], T.gold[2], T.gold[3], 1 }, { T.gold[1], T.gold[2], T.gold[3], 1 }); b.t:SetTextColor(0.102, 0.078, 0.031, 1)
    else tile(b, T.raised, T.edge); b.t:SetTextColor(T.subT[1], T.subT[2], T.subT[3], 1) end
    local bw = math.ceil(b.t:GetStringWidth() or 60) + sz(mode == "panel" and 20 or 28)
    b:SetSize(bw, bh)
    b.fn, b.tip, b.off = e[2], e[3], e.off
    b:SetAlpha(e.off and 0.45 or 1)
    sized[i] = bw
  end
  for i = #list + 1, #a.btns do a.btns[i]:Hide() end
  local used, height = 0, bh
  if mode == "panel" then
    local x, y = 0, 0
    for i = 1, #list do
      local b = a.btns[i]
      if x > 0 and x + sized[i] > width then x, y = 0, y + bh + gap end
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", a, "TOPLEFT", x, -y); b:Show()
      x = x + sized[i] + gap
      used = math.max(used, x - gap)
    end
    height = y + bh
  else
    -- one row: the ones that don't fit are left out, the last ones first (the main button always stays)
    local keep, total = 0, -gap
    for i = 1, #list do
      if total + gap + sized[i] <= width then total = total + gap + sized[i]; keep = i else break end
    end
    local x = 0
    for i = 1, #list do
      local b = a.btns[i]
      b:ClearAllPoints()
      if i > keep then b:Hide()
      elseif mode == "hero" then b:SetPoint("RIGHT", a, "RIGHT", -x, 0); b:Show(); x = x + sized[i] + gap
      else b:SetPoint("LEFT", a, "LEFT", x, 0); b:Show(); x = x + sized[i] + gap end
    end
    used = math.max(0, total)
  end
  a:SetSize(math.max(1, mode == "panel" and width or used), height)
  a:Show()
  return height, used
end

local function buildShowcase()
  local s = CreateFrame("Frame", nil, frame); frame.show = s
  frame.showRule = frame:CreateTexture(nil, "ARTWORK"); frame.showRule:SetWidth(1); frame.showRule:SetColorTexture(T.line[1], T.line[2], T.line[3], 1)
  s.iconBox = CreateFrame("Button", nil, s, "BackdropTemplate"); s.iconBox:SetSize(40, 40)
  s.icon = s.iconBox:CreateTexture(nil, "ARTWORK"); s.icon:SetPoint("TOPLEFT", 1, -1); s.icon:SetPoint("BOTTOMRIGHT", -1, 1)
  s.iconBox:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
  s.iconBox:SetScript("OnEnter", function(self)
    if self.itemID then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetItemByID(self.itemID); GameTooltip:Show()
    elseif self.tip then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show() end
  end)
  s.iconBox:SetScript("OnLeave", function() GameTooltip:Hide() end)
  s.title = newFS(s, FONT_DISP, 18, T.title)
  s.sub = newFS(s, FONT_BODY, 12, T.dim)
  s.bar = CreateFrame("StatusBar", nil, s); s.bar:SetStatusBarTexture(WHITE); s.bar:SetHeight(3)
  local bi = s.bar:CreateTexture(nil, "BACKGROUND"); bi:SetAllPoints(); bi:SetColorTexture(T.line[1], T.line[2], T.line[3], 1)
  s.barText = newFS(s, FONT_BODY, 12, T.dim, "RIGHT")
  s.stats = {}
  for i = 1, 3 do s.stats[i] = { k = newFS(s, FONT_BODY, 10, T.mute), v = newFS(s, FONT_DISP, 17, T.ink) } end
  s.label = newFS(s, FONT_HEAD, 10.5, T.gold)
  s.lines = {}
  -- one of a chain: arrows to the one before and after it, and where it is in the chain
  local function arrow(label, point, x)
    local b = CreateFrame("Button", nil, s, "BackdropTemplate"); b:SetSize(26, 22); b:SetPoint(point, s, point, x, -12)
    tile(b, NONE, T.edge)
    b.t = newFS(b, FONT_SEMI, 13, T.ink, "CENTER"); b.t:SetPoint("CENTER", 0, 0); b.t:SetText(label)
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 1, 1, 0.08)
    b:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
    return b
  end
  s.prev = arrow("<", "TOPLEFT", SPAD); s.next = arrow(">", "TOPRIGHT", -SPAD)
  s.navText = newFS(s, FONT_BODY, 12, T.dim, "CENTER"); s.navText:SetPoint("TOP", s, "TOP", 0, -17)
  -- what kind of quest it is, when that matters (a dungeon's, an attunement's)
  s.badge = CreateFrame("Frame", nil, s); s.badge:SetHeight(16)
  s.badge.t = newFS(s.badge, FONT_HEAD, 10, T.title); s.badge.t:SetPoint("LEFT", 0, 0)
  local s2 = CreateFrame("Frame", nil, frame); frame.show2 = s2
  s2.label = newFS(s2, FONT_HEAD, 10.5, T.gold); s2.label:SetPoint("TOPLEFT", SPAD, -6)
  s2.count = newFS(s2, FONT_BODY, 12, T.dim, "RIGHT"); s2.count:SetPoint("TOPRIGHT", -SPAD, -6)
  s2.lines = {}
  s:Hide(); s2:Hide()
end
-- spec: { icon, itemID, quality, title, titleColor, sub, bar = { value, max, text }, stats = { { label, value, color } x3 },
--         label, lines = {...}, label2, count2, lines2 = {...}, fn (click the picture or title), tip }
-- acts: the page's buttons, when they go in the panel (under what it shows, over its lines)
local function fillShowcase(spec, acts)
  local s, s2 = frame.show, frame.show2
  if not s then return end
  if not (state.showOn and spec) then s:Hide(); s2:Hide(); return end
  local w = SHOW_W - 2 * SPAD
  local room = frame.showRoom or 400
  -- (spec.note: one quiet line at the panel's foot, { text, fn, tip }: when the prices were last checked. It was a
  -- line of the Next list, where it read as a step.)
  if not s.note then
    s.note = CreateFrame("Button", nil, s)
    s.note.t = newFS(s.note, FONT_BODY, 11, T.mute); s.note.t:SetPoint("LEFT", 0, 0); s.note.t:SetWordWrap(false)
    local hl = s.note:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", -4, 2); hl:SetPoint("BOTTOMRIGHT", 4, -2); hl:SetColorTexture(1, 1, 1, 0.05)
    s.note:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
    s.note:SetScript("OnEnter", function(self) if self.tip and self.tip ~= "" then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show() end end)
    s.note:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  if spec.note and spec.note.text then
    font(s.note.t, FONT_BODY, sz(11)); s.note.t:SetWidth(0); s.note.t:SetText(spec.note.text)
    s.note.t:SetTextColor(T.mute[1], T.mute[2], T.mute[3], 1)
    s.note:SetSize(math.min(w, math.ceil(s.note.t:GetStringWidth() or 60) + 4), sz(14) + 4)
    s.note:ClearAllPoints(); s.note:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", -(SHOW_W + 2) + SPAD, FOOT_H + 4)
    s.note.fn, s.note.tip, s.note.line = spec.note.fn, spec.note.tip, { key = "panelnote", title = spec.note.text }
    s.note:Show()
    room = room - (sz(14) + 14)
  else s.note:Hide() end
  local y = 18
  if spec.nav then
    s.navText:SetText(spec.nav.label or ""); s.navText:Show()
    for _, e in ipairs({ { s.prev, spec.nav.prev }, { s.next, spec.nav.next } }) do
      local b, fn = e[1], e[2]
      b.fn = fn; b.t:SetAlpha(fn and 1 or 0.3); b:Show()
    end
    y = 48
  else s.prev:Hide(); s.next:Hide(); s.navText:Hide() end
  -- (a picture across the top with the name on it, when the page gives one: SET.banner)
  local bannerY = SET.banner(s, spec, w, y)
  if bannerY then y = bannerY else
    -- the picture, with the name and its line beside it
    s.icon:SetTexture(spec.icon or 134400)
    if spec.flat then s.icon:SetTexCoord(0, 1, 0, 1) else s.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
    if spec.iconColor then s.icon:SetVertexColor(unpack(spec.iconColor)) else s.icon:SetVertexColor(1, 1, 1, 1) end
    local qc = spec.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[spec.quality]
    tile(s.iconBox, { 0.05, 0.043, 0.031, 1 }, qc and { qc.r, qc.g, qc.b, 1 } or T.edge)
    -- (spec.iconText: a number in the box in place of a picture, a quest's level or a zone's levels, in spec.iconTextColor;
    -- spec.iconFilled: the colour fills the box and the number is dark, a quest ready to hand in)
    if not s.iconNum then s.iconNum = newFS(s.iconBox, FONT_SEMI, 15, T.ink, "CENTER"); s.iconNum:SetPoint("CENTER", 0, 0) end
    if spec.iconText then
      local c = spec.iconTextColor or T.title
      local size = sz(15)
      font(s.iconNum, FONT_SEMI, size); s.iconNum:SetText(spec.iconText)
      while size > 8 and (s.iconNum:GetStringWidth() or 0) > 34 do size = size - 1; font(s.iconNum, FONT_SEMI, size) end
      if spec.iconFilled then
        tile(s.iconBox, { c[1], c[2], c[3], 1 }, { c[1], c[2], c[3], 1 }); s.iconNum:SetTextColor(0.102, 0.078, 0.031, 1)
      else
        tile(s.iconBox, { c[1] * 0.12 + 0.03, c[2] * 0.12 + 0.03, c[3] * 0.12 + 0.02, 1 }, { c[1], c[2], c[3], 0.6 }); s.iconNum:SetTextColor(c[1], c[2], c[3], 1)
      end
      s.icon:Hide(); s.iconNum:Show()
    else s.icon:Show(); s.iconNum:Hide() end
    s.iconBox.fn, s.iconBox.tip, s.iconBox.itemID = spec.fn, spec.tip, spec.itemID
    s.iconBox:ClearAllPoints(); s.iconBox:SetPoint("TOPLEFT", s, "TOPLEFT", SPAD, -y)
    local tx, tw = SPAD + 40 + 12, w - 52
    font(s.title, FONT_DISP, sz(16))
    s.title:SetText(spec.title or "")
    if spec.titleColor then s.title:SetTextColor(unpack(spec.titleColor)) else s.title:SetTextColor(unpack(T.title)) end
    local th = math.ceil(fitText(s.title, tw))
    s.title:ClearAllPoints(); s.title:SetPoint("TOPLEFT", s, "TOPLEFT", tx, -(y - 1))
    local by = y + th + 2
    font(s.sub, FONT_BODY, sz(11.5)); s.sub:SetText(spec.sub or "")
    if spec.sub and spec.sub ~= "" then
      local sh = math.ceil(fitText(s.sub, tw)); s.sub:ClearAllPoints(); s.sub:SetPoint("TOPLEFT", s, "TOPLEFT", tx, -by); s.sub:Show(); by = by + sh
    else s.sub:Hide() end
    y = math.max(y + 40, by) + 12
  end
  y = SET.model(s, spec, w, y) or y
  -- (spec.tier: a blue "Tier 0.5" box beside the badge: the user's ask, 2026-12-04)
  if not s.tierTag then
    s.tierTag = CreateFrame("Frame", nil, s, "BackdropTemplate"); s.tierTag:SetHeight(16)
    s.tierTag:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    s.tierTag.t = newFS(s.tierTag, FONT_SEMI, 9.5, T.title); s.tierTag.t:SetPoint("CENTER", 0, 0)
  end
  s.tierTag:Hide()
  if spec.badge or spec.tier then
    local bx = SPAD
    if spec.badge then
      local c = spec.badge.color or T.title
      font(s.badge.t, FONT_HEAD, sz(9.5)); s.badge.t:SetText(spec.badge.text:upper()); s.badge.t:SetTextColor(c[1], c[2], c[3], 1)
      s.badge:SetWidth(s.badge.t:GetStringWidth() + 4); s.badge:ClearAllPoints(); s.badge:SetPoint("TOPLEFT", s, "TOPLEFT", SPAD, -y); s.badge:Show()
      bx = SPAD + s.badge:GetWidth() + 10
    else s.badge:Hide() end
    if spec.tier then
      font(s.tierTag.t, FONT_SEMI, sz(9.5)); s.tierTag.t:SetText(spec.tier); s.tierTag.t:SetTextColor(0.9, 0.95, 1, 1)
      s.tierTag:SetBackdropColor(0.16, 0.36, 0.62, 1); s.tierTag:SetBackdropBorderColor(0.42, 0.64, 0.92, 1)
      s.tierTag:SetSize(s.tierTag.t:GetStringWidth() + 12, sz(15)); s.tierTag:ClearAllPoints(); s.tierTag:SetPoint("LEFT", s, "TOPLEFT", bx, -(y + 8)); s.tierTag:Show()
    end
    y = y + 22
  else s.badge:Hide() end
  if spec.bar then
    local b = spec.bar
    font(s.barText, FONT_BODY, sz(11.5)); s.barText:SetText(b[3] or "")
    local tw2 = s.barText:GetStringWidth() + 12
    s.bar:SetMinMaxValues(0, math.max(1, b[2] or 1)); s.bar:SetValue(math.min(b[1] or 0, b[2] or 1))
    s.bar:SetStatusBarColor(T.gold[1], T.gold[2], T.gold[3], 1)
    s.bar:ClearAllPoints(); s.bar:SetPoint("TOPLEFT", s, "TOPLEFT", SPAD, -(y + 6)); s.bar:SetPoint("TOPRIGHT", s, "TOPRIGHT", -(SPAD + tw2), -(y + 6))
    s.barText:ClearAllPoints(); s.barText:SetPoint("TOPRIGHT", s, "TOPRIGHT", -SPAD, -y)
    s.bar:Show(); s.barText:Show(); y = y + 24
  else s.bar:Hide(); s.barText:Hide() end
  -- the page's buttons are laid out first, to know their height: in a short window with big text the three numbers
  -- give way to them, so the buttons never hang out of the window's bottom
  local ah = 0
  if state.actMode == "panel" then ah = fillActions(acts, "panel", w) end
  local statsFit = y + sz(38) + 6 + (ah > 0 and (ah + 18) or 0) <= room
  if spec.stats and statsFit then
    local cw3 = w / 3
    for i, st in ipairs(s.stats) do
      local d = spec.stats[i]
      if d then
        font(st.k, FONT_BODY, sz(10)); font(st.v, FONT_DISP, sz(16))
        st.k:SetText(d[1]); st.v:SetWidth(0); st.v:SetText(d[2]); st.v:SetTextColor(unpack(d[3] or T.ink))
        -- (a word too wide for its third of the panel, "Two-hand" in a big font: smaller until it fits, never broken
        -- in the middle)
        st.v:SetWordWrap(false)
        local vs = sz(16)
        while vs > 10 and (st.v:GetStringWidth() or 0) > cw3 - 4 do vs = vs - 1; font(st.v, FONT_DISP, vs) end
        st.k:SetWidth(cw3); st.v:SetWidth(cw3)
        st.k:ClearAllPoints(); st.k:SetPoint("TOPLEFT", s, "TOPLEFT", SPAD + (i - 1) * cw3, -y)
        st.v:ClearAllPoints(); st.v:SetPoint("TOPLEFT", st.k, "BOTTOMLEFT", 0, -2)
        st.k:Show(); st.v:Show()
      else st.k:Hide(); st.v:Hide() end
    end
    y = y + sz(38) + 6
  else for _, st in ipairs(s.stats) do st.k:Hide(); st.v:Hide() end end
  -- the page's buttons, under what they act on (none for what it shows now, a raid with no piece picked: hidden, not the
  -- last page's left standing)
  if state.actMode == "panel" then
    if ah > 0 then
      frame.acts:ClearAllPoints(); frame.acts:SetPoint("TOPLEFT", s, "TOPLEFT", SPAD, -(y + 2))
      y = y + ah + 16
    end
  end
  -- (the label wraps inside the panel; with no room left for it and a line under it, the group isn't started)
  local lh = 0
  if spec.label and spec.lines and #spec.lines > 0 then
    font(s.label, FONT_HEAD, sz(10.5)); s.label:SetText(spec.label:upper())
    lh = math.max(12, math.ceil(fitText(s.label, w)))
  end
  -- (spec.bare: the lines with no label over them, when the title already says what they are: the dungeon keys)
  local bare = not spec.label and spec.bare and spec.lines and #spec.lines > 0
  -- (spec.footer: a list longer than the panel, Current Gear's upgrades for a slot. It's told how many lines fitted
  -- and gives the line that brings the rest: { text, fn }, or nothing)
  if not s.foot then
    s.foot = CreateFrame("Button", nil, s)
    s.foot.t = newFS(s.foot, FONT_BODY, 11.5, T.subT); s.foot.t:SetPoint("LEFT", 0, 0)
    local hl = s.foot:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", -4, 2); hl:SetPoint("BOTTOMRIGHT", 4, -2); hl:SetColorTexture(1, 1, 1, 0.05)
    s.foot:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
  end
  s.foot:Hide()
  local footH = spec.footer and (sz(14) + 8) or 0
  if (lh > 0 and y + 4 + lh + 12 + sz(12) <= room) or (bare and y + 4 + sz(12) <= room) then
    if bare then s.label:Hide(); y = y + 6
    else s.label:ClearAllPoints(); s.label:SetPoint("TOPLEFT", s, "TOPLEFT", SPAD, -(y + 4)); s.label:Show(); y = y + math.max(24, lh + 10) end
    local shown
    y, shown = fillLines(s, spec.lines, y, w, room - 10 - footH)
    local f = spec.footer and spec.footer(shown or 0)
    if f then
      font(s.foot.t, FONT_BODY, sz(11.5)); s.foot.t:SetText(f.text or ""); s.foot.t:SetTextColor(T.subT[1], T.subT[2], T.subT[3], 1)
      s.foot:SetSize(math.min(w, math.ceil(s.foot.t:GetStringWidth() or 60) + 4), sz(14) + 4)
      s.foot:ClearAllPoints(); s.foot:SetPoint("TOPLEFT", s, "TOPLEFT", SPAD, -y)
      s.foot.fn = f.fn
      s.foot.line = { key = "panelmore", title = f.text }
      s.foot:Show()
      y = y + sz(14) + 8
    end
  else s.label:Hide(); fillLines(s, {}, y, w) end
  s:SetHeight(math.min(room, y + 8))
  s:Show()
  -- the second group, under the first, while there's room for it
  local left = room - (y + 8) - 6
  if spec.label2 and left >= 60 then
    font(s2.label, FONT_HEAD, sz(10.5)); s2.label:SetText(spec.label2:upper())
    font(s2.count, FONT_BODY, sz(11.5)); s2.count:SetText(spec.count2 or "")
    s2:ClearAllPoints(); s2:SetPoint("TOPLEFT", s, "BOTTOMLEFT", 0, -6); s2:SetPoint("TOPRIGHT", s, "BOTTOMRIGHT", 0, -6)
    -- (the label keeps clear of the count at its right, and inside the panel)
    local cw2 = (spec.count2 and spec.count2 ~= "") and ((s2.count:GetStringWidth() or 0) + 10) or 0
    local lh2 = math.max(12, math.ceil(fitText(s2.label, math.max(60, w - cw2))))
    local y2 = fillLines(s2, spec.lines2 or {}, math.max(28, 6 + lh2 + 8), w, left - 8)
    s2:SetHeight(math.min(left, y2 + 4)); s2:Show()
  else s2:Hide() end
end

-- the strip over the page: a small label, what it's about, one line under it, and the page's buttons at the right
local function buildHero()
  local h = CreateFrame("Frame", nil, frame); frame.hero = h
  h.bg = h:CreateTexture(nil, "BACKGROUND"); h.bg:SetAllPoints(); h.bg:SetColorTexture(T.panel[1], T.panel[2], T.panel[3], 1)
  h.rule = h:CreateTexture(nil, "BORDER"); h.rule:SetHeight(1); h.rule:SetPoint("BOTTOMLEFT"); h.rule:SetPoint("BOTTOMRIGHT"); h.rule:SetColorTexture(T.line[1], T.line[2], T.line[3], 1)
  h.label = newFS(h, FONT_HEAD, 10.5, T.gold)
  h.title = newFS(h, FONT_DISP, 19, T.ink); h.title:SetWordWrap(false)
  h.sub = newFS(h, FONT_BODY, 12, T.dim); h.sub:SetWordWrap(false)
  h:Hide()
end
local function fillHero(spec, acts)
  local h = frame.hero
  if not (state.heroOn and spec) then h:Hide(); return end
  local x = LGAP + PADX
  local full = (h:GetWidth() or 600) - x - PADX - 4
  local _, used = fillActions(acts, "hero", math.max(120, math.floor(full * 0.56)))
  frame.acts:ClearAllPoints(); frame.acts:SetPoint("RIGHT", h, "RIGHT", -(PADX + 4), 0)
  local tw = math.max(120, full - used - (used > 0 and 20 or 0))
  font(h.label, FONT_HEAD, sz(10)); font(h.title, FONT_DISP, sz(17)); font(h.sub, FONT_BODY, sz(11.5))
  h.label:SetText((spec.label or ""):upper()); h.title:SetText(spec.title or ""); h.sub:SetText(spec.sub or "")
  for _, fs in ipairs({ h.label, h.title, h.sub }) do fs:SetWidth(tw); fs:SetWordWrap(false) end
  h.label:ClearAllPoints(); h.label:SetPoint("TOPLEFT", h, "TOPLEFT", x, -sz(11))
  h.title:ClearAllPoints(); h.title:SetPoint("TOPLEFT", h.label, "BOTTOMLEFT", 0, -sz(3))
  h.sub:ClearAllPoints(); h.sub:SetPoint("TOPLEFT", h.title, "BOTTOMLEFT", 0, -sz(3))
  h.tip = spec.tip
  h:Show()
end

-- The quick switches at the rail's foot. Open rail: the four switches from the left and the two text sizes at the
-- right, in one row. Folded rail: two across, three rows. Returns the height they take.
function SET.quickPlace(full, sw)
  local q = frame.quick
  if not q then return 0 end
  local all = {}
  for _, b in ipairs(q.left) do all[#all + 1] = b end
  for _, b in ipairs(q.right) do all[#all + 1] = b end
  local h
  if full then
    h = 34
    local x = 14
    for _, b in ipairs(q.left) do b:ClearAllPoints(); b:SetPoint("LEFT", q, "LEFT", x, 0); x = x + b:GetWidth() + 2 end
    x = 12
    for i = #q.right, 1, -1 do local b = q.right[i]; b:ClearAllPoints(); b:SetPoint("RIGHT", q, "RIGHT", -x, 0); x = x + b:GetWidth() + 2 end
  else
    h = 6 + 26 * math.ceil(#all / 2)
    for i, b in ipairs(all) do
      local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", q, "TOPLEFT", math.floor((sw - 56) / 2) + col * 28, -(4 + row * 26))
    end
  end
  q:ClearAllPoints(); q:SetPoint("BOTTOMLEFT", frame.side, "BOTTOMLEFT", 0, 0); q:SetSize(sw, h)
  return h
end

-- ---------------------------------------------------------------------------
-- The strip under the top bar, on a page that shows one thing picked from many (a profession, a dungeon, a raid): the
-- way back, the thing itself as a button that opens the list of the others (with < and > either side of it to step
-- through them), that thing's own tabs (underlined words, as the section's tabs are: one look for "which view", the
-- review of 2026-12-09) and one button at the right. RG.UIStrips[tab] returns what to show, or nil for none:
--   { back = { label, fn, tip }, pick = { icon, label, value, fn (given the button), tip, refill (given the button) },
--     prev = { fn, tip, key }, next = { fn, tip, key } (false: none that way), tabs = { { key, label, fn, tip } },
--     sel = the open tab's key, button = { label, short, fn, tip }, onHide }
-- ---------------------------------------------------------------------------
RG.UIStrips = RG.UIStrips or {}
function SET.stripBuild()
  local st = CreateFrame("Frame", nil, frame.banner); frame.strip = st
  st:SetAllPoints(frame.banner); st:SetFrameLevel(frame.banner:GetFrameLevel() + 2)
  local function btn()
    local b = CreateFrame("Button", nil, st, "BackdropTemplate")
    b:RegisterForClicks("AnyUp")
    b.t = b:CreateFontString(nil, "OVERLAY"); b.t:SetWordWrap(false); b.t:SetJustifyH("LEFT")
    b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetPoint("TOPLEFT", 1, -1); b.hl:SetPoint("BOTTOMRIGHT", -1, 1); b.hl:SetColorTexture(1, 1, 1, 0.06)
    b:SetScript("OnClick", function(self) if self.fn then self.fn(self) end end)
    b:SetScript("OnEnter", function(self)
      if self.dimTo and not self.on then self.t:SetTextColor(T.ink[1], T.ink[2], T.ink[3], 1) end
      if self.tip then GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show() end
    end)
    b:SetScript("OnLeave", function(self)
      if self.dimTo and not self.on then self.t:SetTextColor(self.dimTo[1], self.dimTo[2], self.dimTo[3], 1) end
      GameTooltip:Hide()
    end)
    return b
  end
  st.newButton = btn
  st.back, st.prev, st.next, st.pick, st.way = btn(), btn(), btn(), btn(), btn()
  st.pick.icon = st.pick:CreateTexture(nil, "ARTWORK"); st.pick.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  st.pick.val = st.pick:CreateFontString(nil, "OVERLAY"); st.pick.val:SetWordWrap(false)
  st.pick.mark = st.pick:CreateTexture(nil, "OVERLAY"); st.pick.mark:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
  st.seps = { st:CreateTexture(nil, "ARTWORK"), st:CreateTexture(nil, "ARTWORK") }
  st.tabs = {}
  st:SetScript("OnHide", function(self) if self.onHide then self.onHide() end end)
end
function SET.stripFill(spec, L, fw)
  if not spec then
    -- (what the page's strip had open, a menu of dungeons or professions, goes with it)
    if frame.strip then
      local was = frame.strip.onHide
      frame.strip.onHide = nil
      if was then was() end
      frame.strip:Hide()
    end
    return
  end
  if not frame.strip then SET.stripBuild() end
  local st = frame.strip
  st.onHide = spec.onHide
  local H = TAB_H
  local W = fw - 2 - (L - LGAP)
  local gold = { T.gold[1], T.gold[2], T.gold[3], 1 }
  local p = spec.pick
  local tabs = spec.tabs or {}
  local side = sz(20)
  -- ---- what each part needs, before anything is placed
  -- the tabs, at each of the sizes they can take (their gaps go first, then their size)
  local STEPS = { { 26, 13 }, { 18, 12.5 }, { 12, 11.5 }, { 8, 10 }, { 5, 9 } }
  local function tabsNeed(i)
    local gap, size = STEPS[i][1], sz(STEPS[i][2])
    local total = 0
    for j, t in ipairs(tabs) do
      local b = st.tabs[j]
      if not b then
        b = st.newButton(); st.tabs[j] = b
        b.line = b:CreateTexture(nil, "OVERLAY"); b.line:SetHeight(2); b.line:SetPoint("BOTTOMLEFT", 0, 0); b.line:SetPoint("BOTTOMRIGHT", 0, 0)
        b.hl:SetColorTexture(1, 1, 1, 0)
      end
      font(b.t, FONT_DISP, size); b.t:SetWidth(0); b.t:SetText(t.label or "")
      total = total + math.ceil(b.t:GetStringWidth()) + 2 + (j > 1 and gap or 0)
    end
    return total, gap
  end
  -- the button at the right, with its whole words and its short ones
  local wayFull, wayShort = 0, 0
  if spec.button then
    font(st.way.t, FONT_DISP, sz(12))
    st.way.t:SetText(RG.TitleCase(spec.button.label or "")); wayFull = math.ceil(st.way.t:GetStringWidth() or 60) + sz(20) + 18
    st.way.t:SetText(RG.TitleCase(spec.button.short or spec.button.label or "")); wayShort = math.ceil(st.way.t:GetStringWidth() or 60) + sz(20) + 18
  end
  -- the way back
  local backW = 0
  if spec.back then
    font(st.back.t, FONT_BODY, sz(11.5)); st.back.t:SetText("\226\128\185  " .. (spec.back.label or "Back"))
    backW = math.ceil(st.back.t:GetStringWidth() or 40) + 16 + 17
  end
  -- the thing picked: its picture, name and number, the mark that it opens a list, and the arrows either side
  local isz = sz(20)
  local px, nameW, valW, pickFixed = 0, 0, 0, 0
  if p then
    px = p.icon and (isz + 8) or 0
    font(st.pick.t, FONT_DISP, sz(14)); st.pick.t:SetWidth(0); st.pick.t:SetText(p.label or "")
    nameW = math.ceil(st.pick.t:GetStringWidth() or 60)
    font(st.pick.val, FONT_NUM, sz(10.5)); st.pick.val:SetText(p.value or "")
    valW = (p.value and p.value ~= "") and (math.ceil(st.pick.val:GetStringWidth() or 0) + 8) or 0
    pickFixed = px + 6 + sz(14) + 6 + (spec.prev ~= nil and (side + 6) or 0) + (spec.next ~= nil and (side + 6) or 0) + (#tabs > 0 and 27 or 0)
  end
  -- ---- what gives way when they don't all fit, in this order: the number beside the name, the button's long words,
  -- the tabs' gaps and size, and last of all the name itself (cut)
  local room = W - (LGAP + PADX) - PADX - backW - pickFixed
  local useVal, useShort, step = true, false, 1
  local function fits() return nameW + (useVal and valW or 0) + (useShort and wayShort or wayFull) + (tabsNeed(step)) <= room end
  if not fits() then useVal = false end
  if not fits() and spec.button and spec.button.short then useShort = true end
  while not fits() and step < #STEPS do step = step + 1 end
  local tabsW, gap = tabsNeed(step)
  local wayW = spec.button and (useShort and wayShort or wayFull) or 0
  if not useVal then valW = 0 end
  local even
  if nameW + valW + wayW + tabsW > room then
    local least = math.min(nameW, sz(70))
    nameW = math.max(least, room - valW - wayW - tabsW)
    -- (and if even that isn't enough, the tabs share what's left evenly)
    if nameW + wayW + tabsW > room and #tabs > 0 then even = math.max(10, math.floor((room - nameW - wayW - gap * (#tabs - 1)) / #tabs)) end
  end
  -- ---- placing them
  if spec.button then
    local b = st.way
    b.t:SetText(RG.TitleCase((useShort and spec.button.short) or spec.button.label or ""))
    tile(b, gold, gold); b.t:SetTextColor(0.102, 0.078, 0.031, 1)
    b.t:ClearAllPoints(); b.t:SetPoint("CENTER", 0, 0)
    b:SetSize(wayW - 18, math.min(H - 10, sz(24)))
    b:ClearAllPoints(); b:SetPoint("RIGHT", st, "RIGHT", -PAD, 0)
    b.fn, b.tip = spec.button.fn, spec.button.tip
    b:Show()
  else st.way:Hide() end
  local x = LGAP + PADX
  local seps = 0
  local function sep()
    seps = seps + 1
    local sp = st.seps[seps]
    sp:SetColorTexture(T.line[1], T.line[2], T.line[3], 1); sp:SetSize(1, H - 16)
    sp:ClearAllPoints(); sp:SetPoint("LEFT", st, "LEFT", x, 0); sp:Show()
    x = x + 1 + 16
  end
  if spec.back then
    local b = st.back
    b.dimTo = T.dim; b.t:SetTextColor(T.dim[1], T.dim[2], T.dim[3], 1)
    b.hl:SetColorTexture(1, 1, 1, 0)
    local bw = backW - 16 - 17
    b.t:ClearAllPoints(); b.t:SetPoint("LEFT", 0, 0)
    b:SetSize(bw, H - 8); b:ClearAllPoints(); b:SetPoint("LEFT", st, "LEFT", x, 0)
    b.fn, b.tip = spec.back.fn, spec.back.tip
    b:Show()
    x = x + bw + 16
    sep()
  else st.back:Hide() end
  local function arrow(b, e, label)
    if e == nil then b:Hide() return end
    font(b.t, FONT_SEMI, sz(12)); b.t:SetText(label)
    local c = e and T.title or T.mute
    b.t:SetTextColor(c[1], c[2], c[3], e and 1 or 0.5)
    b.t:ClearAllPoints(); b.t:SetPoint("CENTER", 0, 0)
    tile(b, NONE, e and T.edge or T.line)
    b:SetSize(side, side); b:ClearAllPoints(); b:SetPoint("LEFT", st, "LEFT", x, 0)
    b.fn, b.tip, b.dungeon = e and e.fn or nil, e and e.tip or nil, e and e.key or nil
    b:Show()
    x = x + side + 6
  end
  if p then
    arrow(st.prev, spec.prev, "<")
    local b = st.pick
    if p.icon then
      b.icon:SetSize(isz, isz); b.icon:ClearAllPoints(); b.icon:SetPoint("LEFT", b, "LEFT", 0, 0); b.icon:SetTexture(p.icon); b.icon:Show()
    else b.icon:Hide() end
    b.t:SetTextColor(T.title[1], T.title[2], T.title[3], 1)
    b.t:SetWidth(nameW); b.t:ClearAllPoints(); b.t:SetPoint("LEFT", b, "LEFT", px, 0)
    b.val:SetTextColor(T.dim[1], T.dim[2], T.dim[3], 1)
    b.val:SetShown(valW > 0); b.val:ClearAllPoints(); b.val:SetPoint("LEFT", b.t, "RIGHT", 8, -1)
    b.mark:SetSize(sz(14), sz(14)); b.mark:ClearAllPoints(); b.mark:SetPoint("RIGHT", b, "RIGHT", 0, -1)
    b.mark:SetShown(p.fn ~= nil); b:EnableMouse((p.fn or p.tip) and true or false)
    local pw = px + nameW + valW + 6 + sz(14)
    b.hl:SetColorTexture(1, 1, 1, 0.04)
    b:SetSize(pw, H - 8); b:ClearAllPoints(); b:SetPoint("LEFT", st, "LEFT", x, 0)
    b.fn, b.tip = p.fn, p.tip
    b:Show()
    x = x + pw + 6
    arrow(st.next, spec.next, ">")
    if #tabs > 0 then x = x + 10; sep() end
    if p.refill then p.refill(b) end
  else st.pick:Hide(); st.prev:Hide(); st.next:Hide() end
  for i = seps + 1, #st.seps do st.seps[i]:Hide() end
  -- its own tabs: underlined words
  for i, t in ipairs(tabs) do
    local b = st.tabs[i]
    local on = t.key == spec.sel
    local c = on and T.title or T.dim
    b.on, b.dimTo, b.key = on, T.dim, t.key
    b.t:SetTextColor(c[1], c[2], c[3], 1)
    b.line:SetColorTexture(T.gold[1], T.gold[2], T.gold[3], 1); b.line:SetShown(on)
    local bw = even or (math.ceil(b.t:GetStringWidth()) + 2)
    if even then b.t:SetWidth(bw) end
    b.t:ClearAllPoints(); b.t:SetPoint("CENTER", 0, 0)
    b:SetBackdrop(nil)
    b:SetSize(bw, H); b:ClearAllPoints(); b:SetPoint("TOPLEFT", st, "TOPLEFT", x, 0)
    b.fn, b.tip = t.fn, t.tip
    b:Show()
    x = x + bw + gap
  end
  for i = #tabs + 1, #st.tabs do st.tabs[i]:Hide() end
  st:Show()
end

-- the settings' categories: a list at the left of the page
local function fillCats()
  local c = frame.cats
  if not state.catsOn then c:Hide(); return end
  c.btns = c.btns or {}
  local cur = RG.db.settingsCat or "look"
  if cur == "quests" then cur = "guide" end   -- (Quests & travel is Guide now)
  local found
  for _, cat in ipairs(SETTING_CATS) do if cat[1] == cur then found = true end end
  if not found then cur = SETTING_CATS[1][1] end
  local searching = (state.search or "") ~= ""
  for i = 1, #SETTING_CATS do
    local b = c.btns[i]
    if not b then
      b = CreateFrame("Button", nil, c)
      b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
      b.t = b:CreateFontString(nil, "OVERLAY"); b.t:SetPoint("LEFT", 14, 0); b.t:SetJustifyH("LEFT")
      b.sep = b:CreateTexture(nil, "ARTWORK"); b.sep:SetHeight(1); b.sep:SetPoint("BOTTOMLEFT", b, "TOPLEFT", 4, 6); b.sep:SetPoint("BOTTOMRIGHT", b, "TOPRIGHT", -4, 6)
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.04)
      c.btns[i] = b
    end
  end
  -- A name a little too long for the list ("Bags & Auction House") is set a point or two smaller, so it keeps to its
  -- line; one much too long at this text size ("Professions & fishing" with big text) takes a second line. Both are
  -- measured in the heavier face, so a row doesn't change when it's picked. And the list keeps inside the window:
  -- with big text in a short window the names get smaller, a point at a time, until every category is on screen.
  local size, room = sz(12), (c:GetHeight() or 0) - 20
  local avail = CATS_W - 24 - 14 - 4
  local heights, pad
  while true do
    -- (a row is as tall as it always was at this text size; smaller names, lower rows)
    local rowMin = (size == sz(12)) and sz(26) or math.floor(size * 26 / 12 + 0.5)
    pad = (size == sz(12)) and 10 or math.max(6, math.floor(size * 0.6))
    local total = 14
    heights = {}
    for i, cat in ipairs(SETTING_CATS) do
      local b = c.btns[i]
      local on = cat[1] == cur and not searching
      local own = size
      font(b.t, FONT_SEMI, own); b.t:SetWidth(0); b.t:SetHeight(0); b.t:SetWordWrap(false); b.t:SetText(cat[2])
      while own > size - 2 and own > 9 and (b.t:GetStringWidth() or 0) > avail do own = own - 0.5; font(b.t, FONT_SEMI, own) end
      local oneLine = (b.t:GetStringWidth() or 0) <= avail
      if not oneLine then own = size end
      font(b.t, on and FONT_SEMI or FONT_BODY, own)
      heights[i] = oneLine and rowMin or math.max(rowMin, math.ceil(fitText(b.t, avail)) + pad)
      total = total + heights[i] + 2 + (cat.sep and 13 or 0)
    end
    if total <= room or size <= 10 or room <= 0 then break end
    size = size - 1
  end
  local y = 14
  for i, cat in ipairs(SETTING_CATS) do
    local b = c.btns[i]
    if cat.sep then y = y + 13 end
    local on = cat[1] == cur and not searching
    local bh = heights[i]
    b:SetSize(CATS_W - 24, bh); b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", 12, -y)
    b.bg:SetColorTexture(T.pick[1], T.pick[2], T.pick[3], 1); b.bg:SetShown(on)
    b.sep:SetColorTexture(T.line[1], T.line[2], T.line[3], 1); b.sep:SetShown(cat.sep and true or false)
    local col = on and T.title or T.dim
    b.t:SetTextColor(col[1], col[2], col[3], 1)
    local key = cat[1]
    b:SetScript("OnClick", function()
      RG.db.settingsCat = key
      if (state.search or "") ~= "" then state.search = ""; if frame.search then frame.search:SetText("") end end
      scroll:SetVerticalScroll(0); RG.RefreshUINow()
    end)
    b:Show()
    y = y + bh + 2
  end
  c:Show()
end

-- the panel on its own (a change that doesn't redraw the page)
function RG.UIPanelRefresh()
  local fn = frame and frame:IsShown() and panelFn()
  if not fn then return end
  local ok, err = pcall(function() fillShowcase(state.showOn and fn() or nil, state.actMode == "panel" and actsFn() and actsFn()() or nil) end)
  if not ok and RG.RecordError then pcall(RG.RecordError, tostring(err)) end
end

-- Many events ask for a redraw at once (looting fires several); coalesce them
-- into a single rebuild a tenth of a second later.
local refreshQueued
-- One change (a loot, a quest update) sets off several of these from different places over the next second (the bags,
-- the 2nd-spec gear, the mail snapshot, item data arriving): redraw once things have been quiet for 0.15 s, and at
-- the latest a second after the first request.
local firstReq, lastReq = nil, 0
local function refreshCheck()
  local now = GetTime and GetTime() or 0
  if not firstReq then refreshQueued = nil return end
  local quiet, waited = now - lastReq, now - firstReq
  if quiet >= 0.149 or waited >= 0.999 then
    firstReq, refreshQueued = nil, nil
    RG.RefreshUINow()
  else
    C_Timer.After(math.min(0.15 - quiet, 1.0 - waited) + 0.01, refreshCheck)
  end
end
function RG.RefreshUI()
  if not frame or not frame:IsShown() then return end
  local now = GetTime and GetTime() or 0
  lastReq = now
  if refreshQueued then return end
  refreshQueued, firstReq = true, now
  C_Timer.After(0.15, refreshCheck)
end
-- A redraw asked for by the game's own events while you play (your bags, your XP, a skill, your quest log): with the
-- window open, every kill and every looted item asked for one, and a page takes tens of milliseconds to draw, which
-- is a hitch in a fight. These come at most once every second and a half. A click, a setting or anything else you
-- do redraws at once, as before (RG.RefreshUI, RG.RefreshUINow).
local quietPending, quietLast = nil, -99
function RG.RefreshUIQuiet()
  if not frame or not frame:IsShown() or quietPending then return end
  local now = GetTime and GetTime() or 0
  local wait = 1.5 - (now - quietLast)
  if wait <= 0 or now < quietLast then quietLast = now; RG.RefreshUI() return end
  quietPending = true
  C_Timer.After(wait, function() quietPending = nil; quietLast = GetTime and GetTime() or 0; RG.RefreshUI() end)
end
RENDER.route, RENDER.settings = renderRoute, renderSettings
RENDER.dungeons = renderDungeons
-- Gear > Gear Sets (BisPage.lua) and Gear > Tier Sets (TierPage.lua); Journey > Raids (RaidsPage.lua)
function RENDER.raids() return RG.RaidsPage and RG.RaidsPage.render() or 0 end
function RENDER.bis() return RG.BisPage and RG.BisPage.render() or 0 end
function RENDER.tiers() return RG.TierPage and RG.TierPage.render() or 0 end
-- Character (CharPage.lua)
function RENDER.character() return RG.CharPage and RG.CharPage.render() or 0 end
function RENDER.chargains() return RG.CharPage and RG.CharPage.renderGains and RG.CharPage.renderGains() or 0 end
function RENDER.charguild() return RG.CharBoard and RG.CharBoard.render("guild") or 0 end
function RENDER.chareveryone() return RG.CharBoard and RG.CharBoard.render("everyone") or 0 end
function RENDER.rep() return RG.RepPage and RG.RepPage.render("all") or 0 end
function RENDER.repwrits() return RG.RepPage and RG.RepPage.render("writs") or 0 end
function RENDER.repcrates() return RG.RepPage and RG.RepPage.render("crates") or 0 end
function RG.RefreshUINow()
  if not frame or not frame:IsShown() then return end
  -- (not while a card is held by the mouse: a redraw hides every row first, and that would drop it. UIParts.lua
  -- redraws when the card is let go.)
  if RG.UICardHeld and RG.UICardHeld() then return end
  for _, r in pairs(rows) do r:Hide() end
  -- (a page that is part of another now: a saved last page, or one set by name)
  if MOVED[state.tab] then state.tab = landOn(state.tab) end
  -- the Tier Sets page is there at any level; with nothing for your class its tab is hidden
  if state.tab == "tiers" and not (RG.TierShown and RG.TierShown()) then state.tab = "bis" end
  if state.tab ~= "dungeons" then state.dp = nil end
  if not (state.tab == "raids" and state.raidSub == "attune") then state.raidShown = nil end
  if state.tab ~= "misc" then state.miscShown = nil end
  updateHeader()
  placeNav()
  for _, r in pairs(rows) do r:SetWidth(CW) end
  local n
  if RG.UIThemeReset then RG.UIThemeReset() end
  local okRender, errRender = pcall(function()
    n = (RENDER[state.tab] or RENDER.gold)()
  end)
  if RG.UIThemeReset then RG.UIThemeReset() end
  if not okRender then
    for _, r in pairs(rows) do r:Hide() end
    n = 0
    if RG.RecordError then pcall(RG.RecordError, tostring(errRender)) end
    local er = getRow(math.max(1, (type(n) == "number" and n or 0) + 1))
    setItem(er, nil, nil, RED .. "This page hit an error|r", GREY .. tostring(errRender):sub(1, 220) .. "|r", "", "", nil, nil, true)
    er.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    n = math.max(1, (type(n) == "number" and n or 0) + 1)
  end
  -- the top bar: the section's name
  local secName = state.tab == "settings" and "Settings" or SECLABEL[parentOf(state.tab)] or TITLES[state.tab][1]
  sectionTitle:SetText(secName:upper())
  local L = contentLeft()
  local fw = frame:GetWidth() or W
  sectionTitle:ClearAllPoints(); sectionTitle:SetPoint("LEFT", frame, "TOPLEFT", L + PADX, -(HEAD_TOP / 2))
  local titleEnd = L + PADX + math.ceil(sectionTitle:GetStringWidth() or 100)
  frame.topRule:ClearAllPoints(); frame.topRule:SetPoint("TOPLEFT", frame, "TOPLEFT", L - LGAP, -HEAD_TOP); frame.topRule:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -HEAD_TOP)
  if state.searchFor ~= state.tab then
    state.edit = nil
    state.searchFor = state.tab; state.search = ""
    if frame.search then frame.search:SetText("") end
  end
  if frame.search then
    -- (Flight Paths only: Settings had one too, a second search box under the one that already finds settings)
    frame.search:SetShown(state.tab == "flights")
    frame.search.hint:SetText("Search flight paths")
  end
  for _, b in ipairs(frame.hdr or {}) do
    local c = b.isOn() and T.gold or T.mute
    b.ic:SetVertexColor(c[1], c[2], c[3], 1)
  end
  -- stack rows with their own heights (a row of chips or cards asks for room under it)
  local y = 0
  for i = 1, n do
    local r = rows[i]
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:SetHeight(r.h or ROW_H())
    y = y + (r.h or ROW_H()) + GAP + (ROW_GAP[r.kind] or 0)
    if i == 1 then r.rule:Hide() end
    if r.kind == "step" and not r.iconBorder:IsShown() then
      r.title:ClearAllPoints(); r.title:SetPoint("TOPLEFT", r, "TOPLEFT", PADX + (rawget(r, "inset") or 0), -sz(6))
    end
    r.inset = nil
  end
  content:SetHeight(math.max(1, y))
  -- a row a page asked to have in view: to the top when it, and what follows it, would sit low or out of sight
  if state.reveal and state.reveal <= n then
    local top = 0
    for i = 1, state.reveal - 1 do top = top + (rows[i].h or ROW_H()) + GAP + (ROW_GAP[rows[i].kind] or 0) end
    local view = scroll:GetHeight() or 0
    local now = scroll:GetVerticalScroll() or 0
    if top < now or top - now > view * 0.5 then scroll:SetVerticalScroll(math.max(0, math.min(top - 2, y - view))) else scroll:SetVerticalScroll(math.min(now, math.max(0, y - view))) end
  end
  state.reveal = nil
  -- this section's pages as tabs, in the top bar beside the section's name: plain words, the open one in gold with a
  -- line under it (on the top bar's own rule)
  for _, b in pairs(frame.subBtns) do b:Hide() end
  local subs = state.tab ~= "settings" and GROUPS[parentOf(state.tab)]
  local x0 = titleEnd + 30
  local tabsEnd = titleEnd
  -- (the close button, and the least the search for everything keeps at their right)
  local closeW, searchMin = 50, 150
  local shownTabs = {}
  if subs and #subs > 1 then
    state.lastSub[parentOf(state.tab)] = state.tab
    for _, sub in ipairs(subs) do
      if not (sub == "tiers" and not (RG.TierShown and RG.TierShown())) then shownTabs[#shownTabs + 1] = sub end
    end
    -- they must fit inside the window: in a narrow one they lose their gaps, then size, then share the room evenly
    -- (and the search gives up its place to them, last of all)
    local avail = fw - closeW - searchMin - 16 - x0
    if avail < 40 * #shownTabs then avail = fw - closeW - x0 end
    local gap, size, total = 26, sz(13), 0
    for _, step in ipairs({ { 26, 13 }, { 18, 12.5 }, { 12, 11.5 }, { 8, 10 }, { 5, 9 } }) do
      gap, size = step[1], sz(step[2])
      total = -gap
      for _, sub in ipairs(shownTabs) do
        local b = frame.subBtns[sub]
        font(b.text, FONT_DISP, size); b.text:SetWidth(0); b.text:SetText(subName(sub))
        -- (as wide as the tab is drawn below: its words rounded up, and 2)
        total = total + math.ceil(b.text:GetStringWidth()) + 2 + gap
      end
      if total <= avail then break end
    end
    local even = total > avail and math.floor((avail - gap * (#shownTabs - 1)) / #shownTabs) or nil
    local x = x0
    for _, sub in ipairs(shownTabs) do
      local b = frame.subBtns[sub]
      local on = sub == state.tab
      local c = on and T.title or T.dim
      b.text:SetTextColor(c[1], c[2], c[3], 1)
      b.line:SetColorTexture(T.gold[1], T.gold[2], T.gold[3], 1); b.line:SetShown(on)
      b.on = on
      b.text:SetWordWrap(false)
      if even then b.text:SetWidth(math.max(10, even)); b:SetSize(even, HEAD_TOP - 2)
      else b:SetSize(math.ceil(b.text:GetStringWidth()) + 2, HEAD_TOP - 2) end
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -2); b:Show()
      x = x + b:GetWidth() + gap
    end
    tabsEnd = x - gap
  elseif subs then state.lastSub[parentOf(state.tab)] = state.tab end
  -- the search for everything: at the right of the top bar, as wide as the tabs leave it (with fewer words in it
  -- when it's narrow; in a window too narrow for both, the tabs stay)
  if frame.gsearch then
    local g = frame.gsearch
    local room = fw - closeW - (tabsEnd + 24)
    local gw = math.max(0, math.min(320, room))
    g:SetShown(gw >= 110)
    g:ClearAllPoints(); g:SetPoint("RIGHT", frame, "TOPRIGHT", -closeW, -(HEAD_TOP / 2)); g:SetWidth(math.max(110, gw))
    g.hint:SetText(gw >= 300 and "Search quests, zones, gear, cards and settings" or "Search")
  end
  -- Flight Paths' own search: over its panel
  if frame.search and frame.search:IsShown() then
    frame.search:SetWidth(SHOW_W - 2 * SPAD)
    frame.search:ClearAllPoints(); frame.search:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -(SPAD + 2), -(HEAD_TOP + 12))
  end
  -- the strip under the top bar, on a page that has one
  do
    local okP, errP = pcall(SET.stripFill, state.strip, L, fw)
    if not okP and RG.RecordError then pcall(RG.RecordError, tostring(errP)) end
  end
  -- the settings' categories, the panel on the right, the strip over the page and the buttons
  local okS, errS = pcall(function()
    fillCats()
    local show, acts, hero = panelFn(), actsFn(), HERO[state.tab]
    local list = state.actMode and acts and acts() or nil
    local spec = state.showOn and show and show() or nil
    fillShowcase(spec, state.actMode == "panel" and list or nil)
    fillHero(state.heroOn and hero and hero() or nil, list)
    if state.actMode == "foot" then
      fillActions(list, "foot", fw - L - PADX - PAD)
      frame.acts:ClearAllPoints(); frame.acts:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", L + PADX, FOOT_H + 10)
    elseif not state.actMode or (state.actMode == "panel" and not spec) then frame.acts:Hide() end
    frame.footActsRule:SetShown(state.actMode == "foot" and frame.acts:IsShown())
  end)
  if RG.Pages then pcall(RG.Pages.bubbles, frame, state.tab) end
  if RG.DungeonPage then
    local open = RG.DungeonPage.isOpen()
    if open then
      -- the dungeon's own pane (its strip is drawn with every page's, above)
      local okD, errD = pcall(RG.DungeonPage.after, frame)
      if not okD and RG.RecordError then pcall(RG.RecordError, tostring(errD)) end
    else RG.DungeonPage.hide(frame) end
  end
  if not okS then
    if frame.show then frame.show:Hide(); frame.show2:Hide() end
    if frame.acts then frame.acts:Hide() end
    if frame.hero then frame.hero:Hide() end
    if RG.RecordError then pcall(RG.RecordError, tostring(errS)) end
  end
end
do
  local draw = RG.PerfWrap("main window redraw", RG.RefreshUINow, function() return state.tab end)
  RG.RefreshUINow = function(...)
    if RG.TimeClicksSoon then RG.TimeClicksSoon() end   -- (its clicks timed too: Core.lua)
    return draw(...)
  end
end

-- Lay the window out for its current size: the rail (open or folded), the top bar, the list.
local function relayout()
  if not frame then return end
  local sw = sideWidth()
  local full = sw == SIDE_W
  local sd = frame.side
  sd:SetWidth(sw)
  local fw, fh = frame:GetWidth() or W, frame:GetHeight() or H
  for _, f in ipairs({ sd.name, sd.cls, sd.xp, sd.sub, sd.collapse }) do f:SetShown(full) end
  -- "Open the rail" only where it can open: in a window under 860 wide the rail is folded for want of room
  -- (sideWidth), not by your click, and the button would do nothing
  sd.expand:SetShown(not full and fw >= 860)
  sd.portBox:ClearAllPoints()
  if full then sd.portBox:SetSize(40, 40); sd.portBox:SetPoint("TOPLEFT", sd, "TOPLEFT", 18, -18)
  else sd.portBox:SetSize(34, 34); sd.portBox:SetPoint("TOP", sd, "TOP", 0, -12) end
  local navTop = full and NAV_TOP or 60
  for i, b in ipairs(sd.nav) do
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", sd, "TOPLEFT", 0, -(navTop + (i - 1) * NAV_H)); b:SetSize(sw, NAV_H)
    b.text:SetShown(full)
    b.icon:ClearAllPoints(); if full then b.icon:SetPoint("LEFT", 20, 0) else b.icon:SetPoint("CENTER") end
  end
  local navBottom = navTop + #sd.nav * NAV_H
  -- the quick switches at the rail's foot (a row in the open rail, two across in the folded one), Settings over
  -- them, the satchel over that
  local qh = SET.quickPlace(full, sw)
  frame.quickH = qh
  -- the satchel only where there's room for it under the sections
  sd.satchel:SetShown(full and (fh - navBottom) >= (78 + NAV_H + 30 + qh))
  sd.satchel:ClearAllPoints(); sd.satchel:SetPoint("BOTTOMLEFT", 0, NAV_H + qh + 4); sd.satchel:SetPoint("BOTTOMRIGHT", -1, NAV_H + qh + 4)
  sd.settings:ClearAllPoints(); sd.settings:SetPoint("BOTTOMLEFT", 0, qh)
  sd.settings:SetSize(sw, NAV_H); sd.settings.text:SetShown(full)
  sd.settings.icon:ClearAllPoints(); if full then sd.settings.icon:SetPoint("LEFT", 20, 0) else sd.settings.icon:SetPoint("CENTER") end
  sd.expand:ClearAllPoints(); sd.expand:SetPoint("BOTTOM", 0, NAV_H + qh + 6)
  frame.contentLeft = sw + 2 + LGAP
  frame.footRule:Hide()
  frame.footActsRule:ClearAllPoints(); frame.footActsRule:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", sw + 2, FOOT_H + sz(ACT_H) + 16); frame.footActsRule:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, FOOT_H + sz(ACT_H) + 16)
  placeNav()
end
RG.UIRelayout = function() relayout(); RG.RefreshUI() end

-- Small text-less icon button (the rail's fold and unfold)
local function iconButton(parent, tex, size, tip, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size, size)
  b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetSize(size - 12, size - 12); b.ic:SetPoint("CENTER"); b.ic:SetTexture(tex); b.ic:SetVertexColor(T.mute[1], T.mute[2], T.mute[3], 1)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.06)
  b:SetScript("OnClick", onClick)
  if tip then
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(tip); GameTooltip:Show() end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  return b
end

-- The rail: you (portrait, name, class, XP), the four sections with their badges, your satchel, Settings
local function buildSidebar()
  local sd = CreateFrame("Frame", nil, frame)
  frame.side = sd
  sd:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2); sd:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 2, 2); sd:SetWidth(SIDE_W)
  sd:SetFrameLevel((frame:GetFrameLevel() or 1) + 2)
  local bg = sd:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(T.rail[1], T.rail[2], T.rail[3], 1)
  local edge = sd:CreateTexture(nil, "BORDER"); edge:SetWidth(1); edge:SetPoint("TOPRIGHT"); edge:SetPoint("BOTTOMRIGHT"); edge:SetColorTexture(T.line[1], T.line[2], T.line[3], 1)
  -- you
  local pb = CreateFrame("Frame", nil, sd, "BackdropTemplate"); sd.portBox = pb
  pb:SetSize(40, 40)
  tile(pb, { 0, 0, 0, 1 }, T.edge)
  sd.port = pb:CreateTexture(nil, "ARTWORK"); sd.port:SetPoint("TOPLEFT", 1, -1); sd.port:SetPoint("BOTTOMRIGHT", -1, 1); sd.port:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  sd.name = newFS(sd, FONT_DISP, 16, T.ink); sd.name:SetPoint("TOPLEFT", sd, "TOPLEFT", 70, -19); sd.name:SetWidth(SIDE_W - 70 - 26); sd.name:SetWordWrap(false)
  sd.cls = newFS(sd, FONT_BODY, 11.5, T.dim); sd.cls:SetPoint("TOPLEFT", sd.name, "BOTTOMLEFT", 0, -4); sd.cls:SetWidth(SIDE_W - 70 - 10); sd.cls:SetWordWrap(false)
  sd.xp = CreateFrame("StatusBar", nil, sd); sd.xp:SetPoint("TOPLEFT", sd, "TOPLEFT", 18, -72); sd.xp:SetPoint("TOPRIGHT", sd, "TOPRIGHT", -18, -72); sd.xp:SetHeight(3); sd.xp:SetStatusBarTexture(WHITE)
  local xi = sd.xp:CreateTexture(nil, "BACKGROUND"); xi:SetAllPoints(); xi:SetColorTexture(T.line[1], T.line[2], T.line[3], 1)
  sd.sub = newFS(sd, FONT_BODY, 11, T.mute); sd.sub:SetPoint("TOPLEFT", sd.xp, "BOTTOMLEFT", 0, -6); sd.sub:SetWidth(SIDE_W - 36); sd.sub:SetWordWrap(false)
  sd.collapse = iconButton(sd, MEDIA .. "Icons\\FoldLeft", 22, "Fold the rail", function() RG.db.sideCollapsed = true; relayout(); RG.RefreshUINow() end)
  sd.collapse:SetPoint("TOPRIGHT", -4, -4)
  sd.expand = iconButton(sd, MEDIA .. "Icons\\FoldRight", 24, "Open the rail", function() RG.db.sideCollapsed = nil; relayout(); RG.RefreshUINow() end)
  sd.expand:SetPoint("BOTTOM", 0, NAV_H + 6)
  -- a section's line: its icon and name; the open one a shade lighter with a brass bar at the left
  local function navButton(icon, label)
    local b = CreateFrame("Button", nil, sd)
    b:SetSize(SIDE_W, NAV_H)
    b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetPoint("TOPLEFT", 0, 0); b.bg:SetPoint("BOTTOMRIGHT", -1, 0)
    b.bar = b:CreateTexture(nil, "BORDER"); b.bar:SetWidth(2); b.bar:SetPoint("TOPLEFT"); b.bar:SetPoint("BOTTOMLEFT")
    b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetPoint("TOPLEFT", 0, 0); b.hl:SetPoint("BOTTOMRIGHT", -1, 0); b.hl:SetColorTexture(1, 1, 1, 0.04)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(18, 18); b.icon:SetPoint("LEFT", 20, 0); b.icon:SetTexture(icon)
    b.text = b:CreateFontString(nil, "OVERLAY"); font(b.text, FONT_DISP, 15); b.text:SetPoint("LEFT", b, "LEFT", 50, 0); b.text:SetText(label)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
  end
  -- the four sections
  sd.nav = {}
  for i, sec in ipairs(SECTIONS) do
    local b = navButton(sec.icon, sec.label)
    b.key = sec.key
    b.badge = CreateFrame("Frame", nil, b); b.badge:SetSize(18, 18); b.badge:SetPoint("RIGHT", -14, 0)
    local bb = b.badge:CreateTexture(nil, "ARTWORK"); bb:SetAllPoints(); bb:SetTexture(MEDIA .. "Disc"); bb:SetVertexColor(T.gold[1], T.gold[2], T.gold[3], 1)
    b.badgeT = b.badge:CreateFontString(nil, "OVERLAY"); font(b.badgeT, FONT_SEMI, 10.5); b.badgeT:SetPoint("CENTER", 0, 0); b.badgeT:SetTextColor(0.102, 0.078, 0.031)
    b.dot = b:CreateTexture(nil, "OVERLAY"); b.dot:SetSize(8, 8); b.dot:SetPoint("TOPRIGHT", -8, -6); b.dot:SetTexture(MEDIA .. "Disc"); b.dot:SetVertexColor(T.gold[1], T.gold[2], T.gold[3], 1)
    b:SetScript("OnClick", function()
      state.tab = state.lastSub[sec.key] or sec.tabs[1]
      scroll:SetVerticalScroll(0); saveTab(); RG.RefreshUINow()
    end)
    b:SetScript("OnEnter", function(self)
      -- the folded rail: the name in a tooltip
      if sideWidth() ~= SIDE_W then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(sec.label)
        if sec.key == "journey" and turnInsReady() > 0 then GameTooltip:AddLine(turnInsReady() .. " ready to hand in", 1, 1, 1) end
        if sec.key == "cards" and packsWaiting() > 0 then GameTooltip:AddLine(packsWaiting() .. " packs to open", 1, 1, 1) end
        GameTooltip:Show() end
    end)
    sd.nav[i] = b
  end
  -- Settings at the very bottom
  local st = navButton(MEDIA .. "Icons\\Settings", "Settings"); sd.settings = st
  st:SetPoint("BOTTOMLEFT", 0, 0)
  st:SetScript("OnClick", function() state.tab = "settings"; scroll:SetVerticalScroll(0); saveTab(); RG.RefreshUINow() end)
  st:SetScript("OnEnter", function(self) if sideWidth() ~= SIDE_W then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText("Settings"); GameTooltip:Show() end end)
  -- the satchel: hearth and gold, then the other currencies you hold (updateHeader adds
  -- a line for each, and the satchel grows upwards by as many)
  local sat = CreateFrame("Frame", nil, sd); sd.satchel = sat
  sat:SetPoint("BOTTOMLEFT", 0, NAV_H + 4); sat:SetPoint("BOTTOMRIGHT", -1, NAV_H + 4); sat:SetHeight(74)
  local rule = sat:CreateTexture(nil, "ARTWORK"); rule:SetHeight(1); rule:SetPoint("TOPLEFT"); rule:SetPoint("TOPRIGHT"); rule:SetColorTexture(T.line[1], T.line[2], T.line[3], 1)
  local head = newFS(sat, FONT_HEAD, 10.5, T.gold); head:SetPoint("TOPLEFT", 20, -14); head:SetText("SATCHEL")
  -- a line: what it is on the left, how much on the right. The amount gives way to a long label, except on a
  -- currency's line (nameLed), where the name is cut short to leave the amount whole.
  local function satRow(i, label, nameLed)
    local l = newFS(sat, FONT_BODY, 11.5, T.mute); l:SetPoint("TOPLEFT", 20, -16 - i * 18); l:SetText(label); l:SetWordWrap(false)
    local v = newFS(sat, FONT_BODY, 11.5, T.text, "RIGHT"); v:SetPoint("TOPRIGHT", -18, -16 - i * 18)
    if not nameLed then v:SetPoint("LEFT", l, "RIGHT", 8, 0) end
    v:SetWordWrap(false)
    v.label = l
    return v
  end
  sd.hearth = satRow(1, "Hearth"); sd.gold = satRow(2, "Gold")
  sd.satRow, sd.curRows = satRow, {}
  -- under the mouse: every currency with its picture and whole name (a long name is cut short on its line, and a short
  -- window leaves some out)
  sat:EnableMouse(true)
  sat:SetScript("OnEnter", function(self)
    local cur = RG.Currencies and RG.Currencies() or {}
    if #cur == 0 then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText("Currencies", T.gold[1], T.gold[2], T.gold[3])
    for _, c in ipairs(cur) do
      GameTooltip:AddDoubleLine((c.icon and ("|T" .. c.icon .. ":14:14:0:0|t ") or "") .. c.name, tostring(c.quantity), 1, 1, 1, 1, 1, 1)
    end
    GameTooltip:Show()
  end)
  sat:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function build()
  frame = CreateFrame("Frame", "WaypathFrame", UIParent, "BackdropTemplate")
  local size = RG.db and RG.db.windowSize
  frame:SetSize(math.max(700, size and size[1] or W), size and size[2] or H)   -- (a size saved when it could be narrower)
  local pos = RG.db and RG.db.windowPos
  if pos then frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else frame:SetPoint("CENTER") end
  local last = RG.db and RG.db.lastTab
  last = last and (MOVED[last] or last)
  if last and TITLES[last] and last ~= "group" then state.tab = last end
  -- one sheet in a gold edge
  tile(frame, T.bg, T.frame, true)
  frame:SetMovable(true); frame:EnableMouse(true); frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); local p, _, rp, x, y = self:GetPoint(); RG.db.windowPos = { p, rp, x, y } end)
  frame:SetClampedToScreen(true); frame:SetFrameStrata("HIGH")
  tinsert(UISpecialFrames, "WaypathFrame")
  -- fit the screen: a client smaller than the window (a small game window, a big UI scale) shrinks it to fit, and it
  -- fits again whenever the game window or the UI scale changes
  local function fitScreen()
    local base = (RG.db and RG.db.windowScale) or 1
    local pw, ph = UIParent:GetWidth(), UIParent:GetHeight()
    local fw, fh = frame:GetWidth() * base, frame:GetHeight() * base
    local k = 1
    if type(pw) == "number" and pw > 0 and fw > 0 then k = math.min(k, (pw - 20) / fw) end
    if type(ph) == "number" and ph > 0 and fh > 0 then k = math.min(k, (ph - 20) / fh) end
    frame:SetScale(base * math.max(0.5, k))
  end
  RG.FitMainWindow = fitScreen
  frame:SetScale((RG.db and RG.db.windowScale) or 1)
  fitScreen()
  frame:HookScript("OnShow", fitScreen)
  do
    local ef = CreateFrame("Frame")
    ef:RegisterEvent("DISPLAY_SIZE_CHANGED"); ef:RegisterEvent("UI_SCALE_CHANGED")
    ef:SetScript("OnEvent", function() if frame:IsShown() then fitScreen(); relayout(); RG.RefreshUI() end end)
  end
  -- drag the bottom-right corner to resize the window (it remembers its size)
  frame:SetResizable(true)
  if frame.SetResizeBounds then frame:SetResizeBounds(700, 480, 1600, 1200) elseif frame.SetMinResize then frame:SetMinResize(700, 480); if frame.SetMaxResize then frame:SetMaxResize(1600, 1200) end end
  local grip = CreateFrame("Button", nil, frame)
  grip:SetSize(16, 16); grip:SetPoint("BOTTOMRIGHT", -2, 2); grip:SetFrameLevel((frame:GetFrameLevel() or 1) + 20)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up"); grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  -- The window follows the mouse by our own hand, not the game's StartSizing: that sizes from where the window's anchor
  -- says it is, which isn't where it stands once the screen's edge has pushed it back in, and the window jumped to a
  -- bigger size the moment the corner was pressed. Here the window is first pinned where it stands, and its size is
  -- what it was plus how far the mouse has moved, kept inside the smallest and largest sizes and the screen.
  -- The page is redrawn as it goes (about 20 times a second), so what's in the window follows its edge.
  local sizing
  local function sizeEnd()
    if not sizing then return end
    sizing = nil
    grip:SetScript("OnUpdate", nil)
    if RG.db then RG.db.windowSize = { math.floor(frame:GetWidth() + 0.5), math.floor(frame:GetHeight() + 0.5) }; local p, _, rp, x, y = frame:GetPoint(); RG.db.windowPos = { p, rp, x, y } end
    fitScreen(); relayout(); RG.RefreshUINow()
  end
  grip:SetScript("OnMouseDown", function(_, button)
    if button and button ~= "LeftButton" then return end
    local sc = frame:GetEffectiveScale() or 1
    if sc <= 0 then sc = 1 end
    local cx, cy = GetCursorPosition()
    local left, top = frame:GetLeft(), frame:GetTop()
    if not (left and top) then return end
    frame:ClearAllPoints(); frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    sizing = { x = (cx or 0) / sc, y = (cy or 0) / sc, w = frame:GetWidth(), h = frame:GetHeight(), sc = sc, left = left, top = top, drawn = 0 }
    grip:SetScript("OnUpdate", RG.PerfWrap("window resize", function()
      local s = sizing
      if not s then return end
      if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then sizeEnd() return end
      local mx, my = GetCursorPosition()
      mx, my = (mx or 0) / s.sc, (my or 0) / s.sc
      -- (no wider or taller than the screen has room for, from where the window's corner is)
      local roomW = (UIParent:GetRight() or 4000) * (UIParent:GetEffectiveScale() or 1) / s.sc - s.left
      local roomH = s.top - (UIParent:GetBottom() or 0) * (UIParent:GetEffectiveScale() or 1) / s.sc
      local w = math.max(700, math.min(1600, roomW, s.w + (mx - s.x)))
      local h = math.max(480, math.min(1200, roomH, s.h - (my - s.y)))
      if math.abs(w - frame:GetWidth()) < 0.5 and math.abs(h - frame:GetHeight()) < 0.5 then return end
      frame:SetSize(w, h)   -- (OnSizeChanged lays the window out again)
      local now = GetTime and GetTime() or 0
      if now - s.drawn >= 0.05 then s.drawn = now; RG.RefreshUINow() end
    end))
  end)
  grip:SetScript("OnMouseUp", sizeEnd)
  grip:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT"); GameTooltip:SetText("Drag to resize"); GameTooltip:AddLine("Double-click for the standard size", 1, 1, 1); GameTooltip:Show() end)
  grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
  grip:SetScript("OnDoubleClick", function() frame:SetSize(W, H); if RG.db then RG.db.windowSize = nil; RG.db.windowScale = nil end; fitScreen(); relayout(); RG.RefreshUINow() end)
  local lastW, lastH
  frame:SetScript("OnSizeChanged", function(self, w, h)
    if lastW and math.abs((w or 0) - lastW) < 2 and math.abs((h or 0) - lastH) < 2 then return end
    lastW, lastH = w, h
    if scroll then relayout(); RG.RefreshUI() end
  end)

  -- the top bar: the section's name, the search for everything beside it, close at the right
  local function hair() local t = frame:CreateTexture(nil, "ARTWORK"); t:SetHeight(1); t:SetColorTexture(T.line[1], T.line[2], T.line[3], 1); return t end
  sectionTitle = frame:CreateFontString(nil, "OVERLAY"); font(sectionTitle, FONT_TITLE, 19); sectionTitle:SetTextColor(unpack(T.title))
  frame.topRule, frame.footRule, frame.footActsRule = hair(), hair(), hair()
  frame.footActsRule:Hide()
  -- the strip under it: the section's pages as tabs and the page's tools (placed in RefreshUINow). A dungeon's page
  -- puts its own header here.
  local bn = CreateFrame("Frame", nil, frame, "BackdropTemplate"); frame.banner = bn
  bn:SetHeight(TAB_H); bn:SetFrameLevel((frame:GetFrameLevel() or 1) + 1)
  bn.rule = bn:CreateTexture(nil, "ARTWORK"); bn.rule:SetHeight(1); bn.rule:SetPoint("BOTTOMLEFT"); bn.rule:SetPoint("BOTTOMRIGHT"); bn.rule:SetColorTexture(T.line[1], T.line[2], T.line[3], 1)
  bn.bg = bn:CreateTexture(nil, "BACKGROUND"); bn.bg:SetAllPoints(); bn.bg:SetColorTexture(0.102, 0.071, 0.043, 1)
  -- (the old look's page title and its line: other pages still hide and show them)
  bn.title = bn:CreateFontString(nil, "OVERLAY"); font(bn.title, FONT_DISP, 12); bn.title:Hide()
  frame.sectionSub = bn:CreateFontString(nil, "OVERLAY"); font(frame.sectionSub, FONT_BODY, 12); frame.sectionSub:Hide()
  -- close: a quiet X in the corner
  local close = CreateFrame("Button", nil, frame)
  close:SetSize(30, 30); close:SetPoint("RIGHT", frame, "TOPRIGHT", -12, -(HEAD_TOP / 2)); close:SetFrameLevel((frame:GetFrameLevel() or 1) + 10)
  close.x = close:CreateFontString(nil, "OVERLAY"); font(close.x, FONT_SEMI, 14); close.x:SetPoint("CENTER", 0, 0); close.x:SetText("X"); close.x:SetTextColor(unpack(T.dim))
  local chl = close:CreateTexture(nil, "HIGHLIGHT"); chl:SetAllPoints(); chl:SetColorTexture(1, 1, 1, 0.06)
  close:SetScript("OnEnter", function(self) self.x:SetTextColor(unpack(T.title)) end)
  close:SetScript("OnLeave", function(self) self.x:SetTextColor(unpack(T.dim)) end)
  close:SetScript("OnClick", function() frame:Hide() end)

  buildSidebar()
  buildShowcase()
  buildHero()
  buildActions()
  frame.cats = CreateFrame("Frame", nil, frame)
  do
    local e = frame.cats:CreateTexture(nil, "ARTWORK"); e:SetWidth(1); e:SetPoint("TOPRIGHT"); e:SetPoint("BOTTOMRIGHT"); e:SetColorTexture(T.line[1], T.line[2], T.line[3], 1)
  end
  frame.cats:Hide()

  -- the quick switches (arrow, tracker, sounds, report this step) and the text size: at the foot of the rail, under
  -- Settings (SET.quickPlace lays them out for the open rail and the folded one). They had a strip of their own along
  -- the window's foot.
  local q = CreateFrame("Frame", nil, frame.side); frame.quick = q
  q.rule = q:CreateTexture(nil, "ARTWORK"); q.rule:SetHeight(1); q.rule:SetPoint("TOPLEFT", 0, 0); q.rule:SetPoint("TOPRIGHT", -1, 0); q.rule:SetColorTexture(T.line[1], T.line[2], T.line[3], 1)
  q.left, q.right = {}, {}
  frame.hdr = {}
  local function sq(w, side)
    local b = CreateFrame("Button", nil, q)
    b:SetSize(w, 26)
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.07)
    table.insert(side, 1, b)
    return b
  end
  local function sizeBtn(label, delta)
    local b = sq(28, q.right)
    b.t = b:CreateFontString(nil, "OVERLAY"); font(b.t, FONT_SEMI, 11.5); b.t:SetPoint("CENTER", 0, 0); b.t:SetText(label); b.t:SetTextColor(unpack(T.dim))
    b:SetScript("OnClick", function()
      RG.db.textSize = math.max(0.9, math.min(1.7, (RG.db.textSize or 1.2) + delta))
      RG.RefreshUI()
    end)
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(delta > 0 and "Bigger text" or "Smaller text"); GameTooltip:Show() end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  sizeBtn("A+", 0.1); sizeBtn("A-", -0.1)
  local function toggle(iconPath, tipTitle, tipText, action, isOn)
    local b = sq(28, q.left)
    b.ic = b:CreateTexture(nil, "OVERLAY"); b.ic:SetSize(14, 14); b.ic:SetPoint("CENTER"); b.ic:SetTexture(iconPath)
    b.isOn = isOn
    b:SetScript("OnClick", function() action(); RG.RefreshUI() end)
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(tipTitle); if tipText then GameTooltip:AddLine(tipText, 1, 1, 1, true) end; GameTooltip:Show() end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    frame.hdr[#frame.hdr + 1] = b
  end
  toggle(MEDIA .. "Icons\\Report", "Report this step", "Copy what you are on (step, quests, position) to paste into a bug report.",
    function() if RG.ReportStep then RG.ReportStep() end end, function() return true end)
  toggle(MEDIA .. "Icons\\Sound", "Sounds", "Pop-up sounds on or off.",
    function() RG.db.sounds = not RG.Opt("sounds") end, function() return RG.Opt("sounds") end)
  toggle(MEDIA .. "Icons\\Tracker", "Tracker", "Show or hide the quest tracker.",
    function() RG.db.tracker = not RG.Opt("tracker"); if RG.RefreshTracker then RG.RefreshTracker() end end, function() return RG.Opt("tracker") end)
  toggle(MEDIA .. "Icons\\Arrow", "Arrow", "Turn the waypoint arrow on or off.",
    function() RG.ToggleArrow() end, function() return RG.ArrowOnState() end)
  tabs = {}

  -- page tabs (this section's pages), drawn in RefreshUINow
  frame.subBtns = {}
  for _, sec in ipairs(SECTIONS) do
    for _, sub in ipairs(sec.tabs) do
      local b = CreateFrame("Button", nil, frame)
      b.text = b:CreateFontString(nil, "OVERLAY"); font(b.text, FONT_DISP, 13); b.text:SetPoint("CENTER", 0, 0); b.text:SetText(SUBLABEL[sub] or sub)
      b:SetSize(b.text:GetStringWidth() + 2, TAB_H)
      b.line = b:CreateTexture(nil, "OVERLAY"); b.line:SetHeight(2); b.line:SetPoint("BOTTOMLEFT", 0, 0); b.line:SetPoint("BOTTOMRIGHT", 0, 0)
      b:SetScript("OnEnter", function(self) if not self.on then self.text:SetTextColor(unpack(T.ink)) end end)
      b:SetScript("OnLeave", function(self) if not self.on then self.text:SetTextColor(unpack(T.dim)) end end)
      b:SetScript("OnClick", function() state.tab, state.dp = sub, nil; scroll:SetVerticalScroll(0); saveTab(); RG.RefreshUINow() end)
      b:SetFrameLevel((frame:GetFrameLevel() or 1) + 3)
      frame.subBtns[sub] = b
    end
  end

  -- the page's own search box
  frame.search = CreateFrame("EditBox", nil, frame, "BackdropTemplate")
  frame.search:SetSize(200, 26)
  tile(frame.search, T.side, T.line)
  font(frame.search, FONT_BODY, 12.5); frame.search:SetTextColor(unpack(T.ink)); frame.search:SetTextInsets(10, 8, 0, 0)
  frame.search:SetAutoFocus(false)
  frame.search.hint = frame.search:CreateFontString(nil, "OVERLAY"); font(frame.search.hint, FONT_BODY, 12); frame.search.hint:SetTextColor(unpack(T.mute))
  frame.search.hint:SetPoint("LEFT", 10, 0); frame.search.hint:SetText("Search settings")
  frame.search:SetScript("OnTextChanged", function(self)
    local t = self:GetText() or ""
    self.hint:SetShown(t == "")
    if state.search ~= t then state.search = t; RG.RefreshUI() end
  end)
  frame.search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
  frame.search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  frame.search:Hide()

  frame.search:SetFrameLevel((frame:GetFrameLevel() or 1) + 3)

  -- the search for everything (UISearch.lua), in the top bar of every page
  if RG.AttachSearch then
    local g = CreateFrame("EditBox", nil, frame, "BackdropTemplate"); frame.gsearch = g
    g:SetHeight(30); g:SetFrameLevel((frame:GetFrameLevel() or 1) + 4)
    tile(g, T.side, T.line)
    font(g, FONT_BODY, 12.5); g:SetTextColor(unpack(T.ink)); g:SetTextInsets(12, 8, 0, 0)
    g:SetAutoFocus(false)
    g.hint = g:CreateFontString(nil, "OVERLAY"); font(g.hint, FONT_BODY, 12); g.hint:SetTextColor(unpack(T.mute))
    g.hint:SetPoint("LEFT", 12, 0); g.hint:SetPoint("RIGHT", -8, 0); g.hint:SetJustifyH("LEFT"); g.hint:SetWordWrap(false)
    g.hint:SetText("Search quests, zones, dungeons, gear, cards and settings")
    RG.AttachSearch(frame, g)
  end

  scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", SIDE_W + LGAP, -(HEAD_TOP + TAB_H)); scroll:SetPoint("BOTTOMRIGHT", -PAD, FOOT_H)
  pcall(function()   -- slim scroll bar: no arrow buttons, a thin brass thumb
    local sb = scroll.ScrollBar
    if not sb then return end
    for _, k in ipairs({ "ScrollUpButton", "ScrollDownButton" }) do if sb[k] then sb[k]:Hide(); sb[k]:SetAlpha(0); sb[k]:EnableMouse(false) end end
    local th = sb.GetThumbTexture and sb:GetThumbTexture()
    if th then th:SetTexture(WHITE); th:SetVertexColor(T.edge[1], T.edge[2], T.edge[3], 1); th:SetWidth(4) end
    if sb.SetWidth then sb:SetWidth(6) end
    local function sizeThumb()
      if not th then return end
      local range, view = scroll:GetVerticalScrollRange() or 0, scroll:GetHeight() or 0
      th:SetHeight(range > 0 and math.max(40, view * view / (view + range)) or 40)
    end
    scroll:HookScript("OnScrollRangeChanged", sizeThumb)
    sizeThumb()
  end)
  content = CreateFrame("Frame", nil, scroll); content:SetSize(CW, 10)
  scroll:SetScrollChild(content)

  relayout()
  frame:SetScript("OnShow", function() if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_OPEN or 839) end; relayout(); RG.RefreshUI() end)
  frame:SetScript("OnHide", function() saveTab(); if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_CLOSE or 840) end end)
  frame:Hide()
end

-- the window's own font, at a size, for the files that add to it (UISearch.lua)
function RG.UIFont(fs, size, flags) font(fs, FONT_BODY, size, flags) end
function RG.UIFontHead(fs, size) font(fs, FONT_DISP, size) end     -- a title
function RG.UIFontLabel(fs, size) font(fs, FONT_HEAD, size) end    -- a small label over a group
function RG.UIFontSemi(fs, size) font(fs, FONT_SEMI, size) end
-- for the search (UISearch.lua): every page by its tab, and filling a page's own search box
function RG.UIPages()
  local out = {}
  for _, sec in ipairs(SECTIONS) do
    for _, t in ipairs(sec.tabs) do
      if t ~= "tiers" or (RG.TierShown and RG.TierShown()) then out[t] = { label = SUBLABEL[t] or sec.label, section = sec.label, title = TITLES[t] and TITLES[t][1] } end
    end
  end
  out.settings = { label = "Settings", section = "Waypath+", title = "Settings" }
  -- (the Gear tabs' names until 2026-12-05 still find them)
  if out.gear then out.gear.title = "Current Gear What I Wear" end
  if out.bis then out.bis.title = "Gear Sets Best in Slot pre-raid BiS goal sets" end
  -- (views of another page: their old names still open them)
  out.guide = { label = "Gear Guide", section = "Gear", title = "Current Gear upgrades" }
  out.raidprep = { label = "Raid Prep", section = "Journey", title = "Raids" }
  out.ah = { label = "Sell & prices", section = "Professions", title = "Auction House" }
  out.fish = { label = "Fishing", section = "Professions", title = "Fishing" }
  out.cook = { label = "Cooking", section = "Professions", title = "Cooking" }
  return out
end
function RG.UISetPageSearch(text)
  if not frame then return end
  state.searchFor, state.search = state.tab, text
  if frame.search then frame.search:SetText(text) end
  RG.RefreshUINow()
end

function RG.ShowTab(tab)
  if not frame then build() end
  tab = ALIAS[tab] or tab
  if GROUPS[tab] then tab = state.lastSub[tab] or GROUPS[tab][1] end
  tab = landOn(tab)
  if tab == "camp" then tab = landOn("cook") end
  if not TITLES[tab] then tab = "route" end
  state.tab = tab; saveTab(); frame:Show(); RG.RefreshUI()
end

function RG.ToggleUI()
  if not frame then build() end
  if frame:IsShown() then frame:Hide() else frame:Show(); RG.RefreshUINow() end
end

-- Item data arrives a moment after it's first asked for; redraw once it does. Once an item: the game drops item data it
-- hasn't needed for a while and loads it again when asked, so a page with many pieces kept redrawing itself, its boxes
-- flashing (the user's recording of 2026-12-04). An item that failed to load doesn't redraw either.
local pendingRefresh
local itemSeen = {}
local ev = CreateFrame("Frame")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("PLAYER_XP_UPDATE")
ev:RegisterEvent("SKILL_LINES_CHANGED")
ev:SetScript("OnEvent", function(_, event, id, ok)
  if not frame or not frame:IsShown() then return end
  -- (your bags, XP or a skill: redrawn with everything else they set off, RG.RefreshUIQuiet)
  if event ~= "GET_ITEM_INFO_RECEIVED" then RG.RefreshUIQuiet() return end
  if ok == false then return end
  local now = GetTime and GetTime() or 0
  if id then
    -- (only an item a page looked up and lacked: the rest are other add-ons' and the game's own loading)
    if RG.itemWanted and not RG.itemWanted[id] then return end
    if itemSeen[id] and now - itemSeen[id] < 120 then return end
    itemSeen[id] = now
  end
  if pendingRefresh then return end
  pendingRefresh = true
  C_Timer.After(0.3, function() pendingRefresh = nil; RG.RefreshUI() end)
end)

-- ---------------------------------------------------------------------------
-- What the panel on the right and the action bar show on each page (filled after the page draws)
-- ---------------------------------------------------------------------------
SHOWCASE.route = function() return RG.QuestPage and RG.QuestPage.panel() or nil end
-- (no strip over Quests: where you're heading, and its buttons, are the tracker's)
HERO.cards = function()
  local waiting = packsWaiting()
  local price = RG.ArcadePackPrice or 25
  return { label = "Cards", title = waiting > 0 and (waiting .. (waiting == 1 and " pack waiting" or " packs waiting")) or "Waypath cards",
    sub = waiting > 0 and "Earned while you level. Five cards in each." or ("A pack costs " .. price .. " coins. You earn coins as you play.") }
end
-- (the step picked: Follow the arrow, Open in quest log)
ACTIONS.route = function() return RG.QuestPage and RG.QuestPage.actions() or nil end

-- (Gear > Current Gear's panel is the Gear Guide: WearPage.lua's panel and buttons, further down)

-- Journey > Dungeons: the buttons of an open dungeon page
ACTIONS.dungeons = function() return RG.DungeonPage and RG.DungeonPage.actions() or nil end
-- Journey > Dungeons' panel: the dungeon keys (it was the Dungeon Keys tab: the user's pick, 2026-12-04), as one
-- checklist under a bar of how many you have (the user's pick A, 2026-12-16: two groups, and "Have it" on every line
-- of the second, said the same thing three times). A key still to get: an empty box, its quests done of how many and a
-- bar, what it opens under it; a click is the tracker's Dungeons for the dungeon it opens, the key's quests
-- in it (one that drops: the boss that has it). A key you have: ticked, at the foot.
SHOWCASE.dungeons = function()
  if not (RG.KEYS and RG.Key and RG.KeyState) then return nil end
  local todo, have = {}, {}
  for _, id in ipairs(keyOrder()) do
    local k, ks = RG.Key(id), RG.KeyState(id)
    local opens = (k.need == "enter" and "Opens " or "Shortcut: ") .. k.short
    if ks.have then
      local tip = k.name .. "\n" .. GREY .. "You have it. It opens " .. k.opens .. ".|r"
      have[#have + 1] = { part = true, done = true, text = GREY .. k.name .. "|r", tip = tip,
        act = { text = "|cff7a6e58" .. opens .. "|r", tip = tip }, gap = 8 }
    else
      local tip = k.name .. "\n" .. GREY .. (k.drop and k.drop.text or ("Opens " .. k.opens .. ".")) .. "|r\n\n" .. GOLD .. "Click:|r " ..
        (k.drop and ("open " .. k.drop.dungeon) or ("its quests on the tracker (Dungeons: " .. tostring(k.dungeons and k.dungeons[1]) .. ")"))
      local fn = function() RG.ShowKey(k.id) end
      todo[#todo + 1] = { part = true, text = "|cffffffff" .. k.name .. "|r", tip = tip, fn = fn,
        right = ks.total and (GOLD .. ks.doneN .. "/" .. ks.total .. "|r") or (GREY .. "Drops|r"),
        bar = ks.total and { ks.doneN, ks.total } or nil,
        act = { text = GREY .. opens .. "|r", fn = fn, tip = tip }, gap = 10 }
    end
  end
  local all = #todo + #have
  local lines = {}
  for _, e in ipairs(todo) do lines[#lines + 1] = e end
  for _, e in ipairs(have) do lines[#lines + 1] = e end
  return { icon = 134237, title = "Dungeon Keys",
    sub = #todo == 0 and "You have every key the dungeons ask for" or (#have .. " of " .. all .. " keys"),
    bar = all > 0 and { #have, all, #have .. " / " .. all } or nil,
    bare = true, lines = lines }
end

-- a quest giver or place for a panel's line: its name and zone
local function dqPlace(p)
  if not p then return nil end
  local zone
  if C_Map and C_Map.GetMapInfo then local ok, info = pcall(C_Map.GetMapInfo, p[1]); zone = ok and info and info.name end
  return (p[4] or "?") .. (zone and (GREY .. ", " .. zone .. "|r") or "")
end

-- Keys and Raid Prep: the quest picked in the chain (your next one when you arrive): what to do, where it starts
-- and ends, and what to do on the same visit
local function attAll()
  local all = {}
  for _, st in ipairs((state.attPlan and state.attPlan.stages) or {}) do
    for _, s in ipairs(st.steps) do all[#all + 1] = { s = s, stage = st } end
  end
  return all
end
local function attPicked()
  local all = attAll()
  local want = state.attSel or (state.attPlan and state.attPlan.next and state.attPlan.next.id)
  for i, e in ipairs(all) do if e.s.id == want then return e, i, all end end
  return all[#all], #all, all
end
-- (a key that drops has no chain: the panel says who has it)
local function dropKey()
  if state.tab == "raidprep" or state.tab == "raids" or state.tab == "misc" then return nil end
  local k = state.keySel and RG.Key and RG.Key(state.keySel)
  return k and k.drop and k or nil
end
SHOWCASE.attune = function()
  local k = dropKey()
  if k then
    local ks = RG.KeyState(k.id)
    return { icon = itemIcon(k.item), title = k.name, titleFont = "body", sub = ks.words,
      badge = { text = "Dungeon key", color = { 0.62, 0.8, 1 } }, label = "How to get it",
      lines = { { text = k.drop.text } },
      label2 = "Opens", count2 = "", lines2 = { { text = k.opens:sub(1, 1):upper() .. k.opens:sub(2) } } }
  end
  local e, at, all = attPicked()
  if not e then return nil end
  local q = e.s
  local sel = (state.tab ~= "raidprep" and state.tab ~= "raids") and state.keySel or "onyxia"
  local function go(i) local o = all[i]; return o and function() state.attSel = o.s.id; RG.RefreshUINow() end or nil end
  local inDungeon = e.stage.where:find("Blackrock", 1, true) or e.stage.where:find("Spire", 1, true)
  local spec = { icon = q.state == "done" and "Interface\\Buttons\\UI-CheckBox-Check" or (q.state == "have" and "Interface\\GossipFrame\\ActiveQuestIcon" or "Interface\\GossipFrame\\AvailableQuestIcon"),
    flat = true, title = q.name, titleFont = "body",
    sub = (q.state == "done" and "Done" or (q.state == "have" and "In your log" or (q.isNext and "Your next quest" or "Later in the chain"))) .. (q.level and ("  ·  level " .. q.level) or ""),
    nav = { label = at .. " of " .. #all, prev = go(at - 1), next = go(at + 1) },
    badge = (state.tab == "misc" and { text = (state.attPlan.line and state.attPlan.line.name or "Misc") .. " quest", color = { 0.82, 0.68, 1 } })
      or (inDungeon and { text = "Dungeon chain step", color = { 0.62, 0.8, 1 } }) or { text = sel == "onyxia" and "Attunement" or "Key quest", color = { 0.82, 0.68, 1 } } }
  local lines = { { text = q.text } }
  local function place(label, p)
    if not p then return end
    local wp = p
    lines[#lines + 1] = { text = GOLD .. label .. "|r  " .. dqPlace(p), fn = function() RG.PinWaypoint(wp) end, tip = "Click: show it on your map" }
  end
  -- (in your log: what's left of it and where, as the tracker's card says: "Collect Head of Rend Blackhand 0/1 · Upper
  -- Blackrock Spire entrance")
  if q.state == "have" and RG.ChainStepWords then
    local words, prog = RG.ChainStepWords(q)
    local wp = q.wp
    if words then
      lines[#lines + 1] = { text = GOLD .. "Now:|r  " .. words .. (prog and ("  " .. prog) or "") .. (wp and (GREY .. "  ·  |r" .. dqPlace(wp)) or ""),
        fn = wp and function() RG.PinWaypoint(wp) end or nil, tip = wp and "Click: show it on your map" or nil }
    end
  end
  place("Starts:", q.pickup); place("Hand in:", q.turnin)
  spec.label, spec.lines = "What to do", lines
  local tips = {}
  for _, t in ipairs(e.stage.tips or {}) do tips[#tips + 1] = { text = t } end
  if #tips > 0 then spec.label2, spec.count2, spec.lines2 = "On this visit", "", tips end
  return spec
end
ACTIONS.attune = function()
  local k = dropKey()
  if k then
    return { { "Open " .. k.drop.dungeon, function() openKeyDrop(k) end, k.drop.text } }
  end
  local e = attPicked()
  if not e then return nil end
  local q = e.s
  local wp = q.wp
  local list = {
    { "Point the arrow", function() if wp then RG.PinWaypoint(wp) end end, wp and ("To " .. tostring(wp[4]) .. ".") or "No place known for this quest.", off = not wp },
  }
  local key = state.tab ~= "raidprep" and state.tab ~= "raids" and state.tab ~= "misc" and state.keySel and RG.Key and RG.Key(state.keySel)
  if state.tab == "misc" then
    local line = state.attPlan and state.attPlan.line
    if line and not state.attPlan.complete and RG.SetMiscLine then
      list[#list + 1] = { "Follow on the tracker", function() RG.SetMiscLine(line.id); RG.RefreshUI() end,
        "The tracker's Misc mode follows " .. line.name .. ", and the arrow its next quest." }
    end
  elseif key then
    -- (the dungeon the key is for; the tracker's raid prep view is the Onyxia chain only)
    list[#list + 1] = { "Open " .. key.dungeons[1], function() RG.ShowDungeon(key.dungeons[1]) end, "The dungeon this key is for." }
  else
    -- (Raid Prep, not the raid picked last in the tracker's Raids menu; attuned, it's the raid's entrance)
    list[#list + 1] = { "Follow on the tracker", function() if RG.SetRaidGo then RG.SetRaidGo(nil); RG.RefreshUI() end end,
      RG.Attuned() and "You're attuned: the tracker and the arrow take you to Onyxia's Lair."
        or "The tracker's raid prep view walks you through the chain, and the arrow follows your next quest." }
  end
  if q.state == "have" and RG.ShareQuest and IsInGroup and IsInGroup() then
    list[#list + 1] = { "Share with party", function() RG.ShareQuest(q.id) end, "Offer this quest to your party." }
  end
  return list
end

-- (the Dungeon Keys tab; Journey > Raid Prep reads the Onyxia chain the same way)
SHOWCASE.keys, ACTIONS.keys = SHOWCASE.attune, ACTIONS.attune
SHOWCASE.raidprep, ACTIONS.raidprep = SHOWCASE.attune, ACTIONS.attune
-- Journey > Raids (RaidsPage.lua): a raid's Attunement tab is Raid Prep's chain, with its panel
SHOWCASE.raids = function()
  if state.raidOpen and state.raidSub == "attune" then return SHOWCASE.attune() end
  return RG.RaidsPage and RG.RaidsPage.panel() or nil
end
ACTIONS.raids = function()
  if state.raidOpen and state.raidSub == "attune" then return ACTIONS.attune() end
  return RG.RaidsPage and RG.RaidsPage.actions() or nil
end
-- (Journey > Misc reads a line's quests the same way)
SHOWCASE.misc, ACTIONS.misc = SHOWCASE.attune, ACTIONS.attune

-- Journey > Flight paths: the flight master picked
SHOWCASE.flights = function()
  if not (RG.Pages and RG.FlightList) then return nil end
  local e = RG.Pages.flightPicked(RG.FlightList())
  if not e then return { icon = "Interface\\Icons\\Ability_Mount_Gryphon_01", title = "No flight paths", sub = "No flight path data here." } end
  local spec = { icon = "Interface\\Icons\\Ability_Mount_Gryphon_01", title = e.node, titleFont = "body",
    sub = tostring(e.zone) .. "  ·  " .. (e.known == true and "learned" or (e.known == false and "not learned" or "not checked yet")) }
  spec.stats = { { "Away", e.dist and (e.dist >= 1000 and string.format("%.1f km", e.dist / 1000) or string.format("%d yd", e.dist)) or "?" },
    { "X", string.format("%.0f", e.x or 0) }, { "Y", string.format("%.0f", e.y or 0) } }
  local lines = { { text = "Flight master: " .. tostring(e.npc or "?") } }
  if e.known == nil then lines[#lines + 1] = { text = GREY .. "Talk to any flight master once and Waypath+ learns which of these you already have.|r" }
  elseif e.known ~= true then lines[#lines + 1] = { text = GREY .. "Talk to them once: Waypath+ ticks it off.|r" } end
  spec.label, spec.lines = "About it", lines
  return spec
end
ACTIONS.flights = function()
  if not (RG.Pages and RG.FlightList) then return nil end
  local e = RG.Pages.flightPicked(RG.FlightList())
  local wp = e and e.wp
  return {
    { "Guide me there", function() if wp then RG.Follow(wp) end end, "A map pin and the arrow.", off = not wp },
    { "Pin on the map", function() if wp then RG.PinWaypoint(wp) end end, nil, off = not wp },
  }
end
SHOWCASE.prof = function() return RG.ProfPage and RG.ProfPage.panel() or nil end
ACTIONS.prof = function() return RG.ProfPage and RG.ProfPage.actions() or nil end
SHOWCASE.gear = function() return RG.WearPage and RG.WearPage.panel() or nil end
ACTIONS.gear = function() return RG.WearPage and RG.WearPage.actions() or nil end
SHOWCASE.bis = function() return RG.BisPage and RG.BisPage.panel() or nil end
ACTIONS.bis = function() return RG.BisPage and RG.BisPage.actions() or nil end
SHOWCASE.tiers = function() return RG.TierPage and RG.TierPage.panel() or nil end
-- Settings: the setting you point at, what it does and where else it's changed
SHOWCASE.settings = function() return SET.panel() end
-- (Character > Guild and Everyone: the player picked, CharBoard.lua)
SHOWCASE.charguild = function() return RG.CharBoard and RG.CharBoard.panel("guild") or nil end
ACTIONS.charguild = function() return RG.CharBoard and RG.CharBoard.actions("guild") or nil end
SHOWCASE.chareveryone = function() return RG.CharBoard and RG.CharBoard.panel("everyone") or nil end
ACTIONS.chareveryone = function() return RG.CharBoard and RG.CharBoard.actions("everyone") or nil end
ACTIONS.tiers = function() return RG.TierPage and RG.TierPage.actions() or nil end
-- (Reputation: the faction, the stop or the crate picked, RepPage.lua)
SHOWCASE.rep = function() return RG.RepPage and RG.RepPage.panelAll() or nil end
ACTIONS.rep = function() return RG.RepPage and RG.RepPage.actionsAll() or nil end
SHOWCASE.repwrits = function() return RG.RepPage and RG.RepPage.panelWrits() or nil end
ACTIONS.repwrits = function() return RG.RepPage and RG.RepPage.actionsWrits() or nil end
SHOWCASE.repcrates = function() return RG.RepPage and RG.RepPage.panelCrates() or nil end
ACTIONS.repcrates = function() return RG.RepPage and RG.RepPage.actionsCrates() or nil end

-- (Settings has no panel: what a setting does is on the line under its name, and its actions are rows in the list)

-- Cards: the strip over the page says what's waiting (its coins, collection and Arena record are on the cards below)
ACTIONS.cards = function()
  local waiting = packsWaiting()
  return {
    { waiting > 0 and ("Open " .. waiting .. (waiting == 1 and " pack" or " packs")) or "Pack shop", function() if RG.ArcadeBuyNow then RG.ArcadeBuyNow() end end, "Open the packs you've earned, or buy new ones." },
    -- (Play in the Arena and Collection were buttons here too: the tiles under the strip are the way into both; the
    -- review of 2026-12-09)
  }
end
