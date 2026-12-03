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
local FONT_HEAD  = FDIR .. "Cinzel-SemiBold.ttf"    -- small labels over a group of rows
local FONT_DISP  = FDIR .. "Marcellus-Regular.ttf"  -- titles, tabs, the rail, buttons
local FONT_SEMI  = FDIR .. "Inter-Medium.ttf"       -- a row's name
local FONT_BODY  = FDIR .. "Inter-Regular.ttf"
local FONT_NUM   = FDIR .. "Inter-Regular.ttf"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local W, H = 1120, 760
local CW = W - 56   -- the width of the list (follows the window as you resize it)
-- Text size: 1.0 = original, saved per account. A- / A+ in the header change it.
local function TS() return (RG.db and RG.db.textSize) or 1.2 end
local function sz(n) return math.floor(n * TS() + 0.5) end
local GAP = 0   -- rows touch: a hairline parts them (a row of chips or cards asks for room under it, ROW_GAP)
local ROW_GAP = { chips = 10, custom = 12, cards = 14 }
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
local state = { tab = "route", near = true, onlyUp = false, bySlot = false, src = nil, open = {} }
RG.UIState = state
local function saveTab() if RG.db then RG.db.lastTab = state.tab end end

-- Sections in the sidebar, each with its pages as tabs along the top. (The Group page is gone.)
local SECTIONS = {
  { key = "journey", label = "Journey", icon = "Interface\\AddOns\\Waypath\\Media\\Icons\\Journey", tabs = { "route", "keys", "dungeons", "raidprep", "flights", "misc" } },
  { key = "equip",   label = "Gear",    icon = "Interface\\AddOns\\Waypath\\Media\\Icons\\Gear", tabs = { "guide", "gear", "raid", "spec" } },
  { key = "economy", label = "Professions", icon = "Interface\\AddOns\\Waypath\\Media\\Icons\\Economy", tabs = { "prof", "fish", "gold", "mail" } },
  { key = "cards",   label = "Cards",   icon = "Interface\\AddOns\\Waypath\\Media\\Icons\\Cards", tabs = { "cards" } },
}
local GROUPS, PARENT = {}, {}
for _, sec in ipairs(SECTIONS) do GROUPS[sec.key] = sec.tabs; for _, t in ipairs(sec.tabs) do PARENT[t] = sec.key end end
-- old section names still work (/wp money, minimap menu entries...)
local ALIAS = { money = "economy", spec2 = "equip", group = "journey" }
-- (a tab's name: every word with its capital)
local SUBLABEL = { route = "Route", keys = "Dungeon Keys", dungeons = "Dungeon Quests", raidprep = "Raid Prep", flights = "Flight Paths", misc = "Misc",
  guide = "Gear Guide", gear = "What I Wear", raid = "Raid & Tier", spec = "2nd Spec",
  prof = "Professions", fish = "Fishing & Cooking", camp = "Camping", gold = "Gold", mail = "Bank Alt",
  cards = "Cards", settings = "Settings" }
local function parentOf(tab) return PARENT[tab] or tab end
state.lastSub = {}
-- Pages that are part of another page now, or have another name: the quest plan is a view of the Route, the 2nd
-- spec's gear is under the 2nd spec, prices and gold tips share the Gold page, and the keys ("attune") are the
-- Dungeon Keys tab. Their old names still open them (/wp plan, links from the tracker, a saved last page).
local MOVED = { plan = "route", attune = "keys", heal = "spec", ah = "gold" }
local function landOn(tab)
  if tab == "plan" then state.routeView = "log" end
  return MOVED[tab] or tab
end
-- Journey > Dungeon Keys
local function keysView() return state.tab == "keys" end
local function planView() return state.tab == "route" and state.routeView == "log" end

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
local function font(fs, path, size, flags) if not fs:SetFont(path, size, flags or "") then fs:SetFont("Fonts\\ARIALN.TTF", size, flags or "") end end
-- Wraps a font string to `width` and gives it room for every line. Re-setting the
-- text makes the client lay it out again at the final width, and the line count
-- from the text's one-line width backs up GetStringHeight (which can report a
-- single line for text that was laid out before it was allowed to wrap).
local function fitText(fs, width)
  fs:SetWidth(width); fs:SetWordWrap(true)
  if fs.SetMaxLines then fs:SetMaxLines(0) end
  local txt = fs:GetText() or ""
  fs:SetText(""); fs:SetText(txt)
  local h = fs:GetStringHeight() or 0
  if txt ~= "" and fs.GetUnboundedStringWidth and width > 20 then
    local uw = fs:GetUnboundedStringWidth() or 0
    local _, size = fs:GetFont()
    local lines = math.max(1, math.ceil(uw * 1.08 / width))   -- whole words need a little slack
    h = math.max(h, lines * (size or 12) * 1.22)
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
  for _, k in ipairs({ "iconBorder", "icon", "title", "sub", "pill", "meta", "head", "headLine", "barBg", "barFill", "barMark", "barLabel", "barValue", "stripe", "rule" }) do r[k]:Hide() end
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
  if (r.head:GetStringWidth() or 0) > maxW then
    r.h = math.max(r.h, math.ceil(fitText(r.head, maxW) + 20))
  end
  r:Show()
end

-- accent: "gold" (the one that matters now) | "green" | nil  ·  quality: item quality for the icon's edge
local function setItem(r, id, link, title, sub, right, right2, accent, quality, small)
  hideAll(r); r.itemID, r.link = id, link
  local hero = state.hero and not small
  r.kind, r.h = small and "sub" or "item", small and SUB_H() or (hero and sz(70) or ROW_H())
  r:SetBackdrop(nil)
  local picked = hero or accent == "gold"
  setGlow(r, picked)
  if not picked then ruleAt(r, small and (PADX + 26) or PADX) end
  r.hl:Show()
  local size = small and sz(22) or (hero and sz(40) or sz(30))
  local iconX = small and (PADX + 26) or PADX
  r.iconBorder:SetSize(size, size)
  r.iconBorder:ClearAllPoints(); r.iconBorder:SetPoint("LEFT", iconX, 0)
  r.iconBorder:Show(); r.icon:Show()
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
  if hasPill then
    r.pill:SetBackdrop(nil)
    r.pillText:SetText(right)
    r.pill:SetSize(math.ceil(r.pillText:GetStringWidth() or 10) + 2, sz(16))
    r.pill:Show()
  end
  local hasMeta = right2 and right2 ~= "" and (not small or not hasPill)
  if hasMeta then r.meta:SetText(right2); r.meta:Show() end
  -- keep the name and its line clear of the right column: with both words there, the name stands beside the upper one
  -- and the line beside the lower one; one word alone is centred, so both keep clear of it
  local pillW, metaW = hasPill and r.pill:GetWidth() or 0, hasMeta and (r.meta:GetStringWidth() or 0) or 0
  local stackedRight = hasPill and hasMeta and not small
  local rightW = math.max(pillW, metaW)
  local titleAvoid = stackedRight and pillW or rightW
  local subAvoid = stackedRight and metaW or rightW
  local leftX = iconX + size + 12
  -- long text wraps and the row grows to fit it (nothing is cut off with "...")
  local th = fitText(r.title, math.max(120, CW - leftX - PADX - titleAvoid - (titleAvoid > 0 and 22 or 0)))
  local hasSub = sub and sub ~= ""
  local shh = fitText(r.sub, math.max(120, CW - leftX - PADX - subAvoid - (subAvoid > 0 and 22 or 0)))
  if not hasSub then shh = 0 end
  local gap = hasSub and 2 or 0
  local content = th + gap + shh
  local pad = small and 7 or (hero and 14 or 9)
  r.h = math.max(r.h, math.ceil(content + pad * 2))
  local top = math.max(pad, (r.h - content) / 2)
  r.title:ClearAllPoints(); r.title:SetPoint("TOPLEFT", r, "TOPLEFT", leftX, -top)
  r.sub:ClearAllPoints(); r.sub:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -gap)
  r.pill:ClearAllPoints(); r.meta:ClearAllPoints()
  if small or not hasMeta then
    r.pill:SetPoint("RIGHT", r, "RIGHT", -PADX, 0); r.meta:SetPoint("RIGHT", r, "RIGHT", -PADX, 0)
  else
    r.pill:SetPoint("TOPRIGHT", r, "TOPRIGHT", -PADX, -(top - 1)); r.meta:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -PADX, top)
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
-- Gear guide order: the two-hander first (your biggest upgrade), then head to toe.
local GUIDE_SLOTS = { "2H", "Main Hand", "Off Hand", "Ranged", "Relic", "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet", "Ring", "Trinket" }
local GUIDE_SLOT_LABEL = { ["2H"] = "Two-handed weapon", ["Main Hand"] = "One-handed weapon", ["Off Hand"] = "Off hand", ["Ranged"] = "Ranged / wand", Relic = "Relic (libram, idol or totem)" }
-- "Upgrades only": hide pieces you already beat; keep tips, things you cannot use yet, and ones still loading
local function guideKeep(g, lvl)
  if g.tip or not g.id then return true end
  if not RG.GearShown(g) then return false end
  if state.src and g.how ~= state.src then return false end
  if not state.onlyUp then return true end
  local own = RG.OwnState(g.id)
  if own == "equipped" then return false end
  if g.lvl > lvl then return true end
  local _, link = GetItemInfo(g.id)
  if not link then return true end
  local d = RG.GuideDelta(g)
  return d == nil or d > 0.5
end
local function guideRank(g)   -- bigger = better: real gain first, then what you already carry, then the rest
  if not g.id then return 0 end
  local own = RG.OwnState(g.id)
  if own == "equipped" then return -1000 end
  local d = g.lvl <= UnitLevel("player") and RG.GuideDelta(g) or nil
  return (d or -50) + (own == "owned" and 5 or 0)
end
-- The guide's own picks, plus the upgrade the gear pop-up beside the Character window names for a slot when that one
-- comes from the by-source alternatives (RG.GUIDE_ALT, for example a crafted Bind on Equip piece): the guide must
-- never be missing an upgrade the pop-up shows.
local function guidePool()
  local pool, seen = {}, {}
  for _, g in ipairs(RG.GUIDE) do pool[#pool + 1] = g; if g.id then seen[g.id] = true end end
  local ok, st = pcall(function() return RG.GearStatus and RG.GearStatus() end)
  for _, e in ipairs(ok and st and st.slots or {}) do
    local g = e.next and e.next.g
    if g and g.id and not seen[g.id] then pool[#pool + 1] = g; seen[g.id] = true end
  end
  return pool
end
local function guideRows()
  local list, lvl = {}, UnitLevel("player")
  local pool = guidePool()
  if state.near then
    -- near your level: per slot, what's coming in the next few levels (up to 4 each)
    local lo, hi = lvl - 3, lvl + 8
    local tips = {}
    for _, g in ipairs(RG.GUIDE) do if g.tip and g.lvl >= lo - 5 and g.lvl <= hi then tips[#tips + 1] = g end end
    if #tips > 0 then list[#list + 1] = { header = "Tips" }; for _, g in ipairs(tips) do list[#list + 1] = { g = g } end end
    for _, slot in ipairs(GUIDE_SLOTS) do
      local items = {}
      for _, g in ipairs(pool) do
        if g.id and g.slot == slot and g.lvl <= hi and (g.lvl >= lo or g.alt) and RG.OwnState(g.id) ~= "equipped" and guideKeep(g, lvl) then items[#items + 1] = g end
      end
      local rank = {}
      for _, g in ipairs(items) do rank[g] = guideRank(g) end
      table.sort(items, function(a, b) if rank[a] ~= rank[b] then return rank[a] > rank[b] end return a.lvl < b.lvl end)
      if #items > 0 then
        list[#list + 1] = { header = (GUIDE_SLOT_LABEL[slot] or slot) }   -- (the level window is the same for every slot)
        -- the best 5; the rest behind a "show more" line
        state.guideSlotAll = state.guideSlotAll or {}
        local all = state.guideSlotAll[slot]
        for i = 1, (all and #items or math.min(5, #items)) do list[#list + 1] = { g = items[i] } end
        if #items > 5 then
          list[#list + 1] = { more = function() state.guideSlotAll[slot] = not all; RG.RefreshUI() end,
            text = all and "Show fewer" or ("Show " .. (#items - 5) .. " more") }
        end
      end
    end
  else
    -- the whole guide: by level bracket, then slot
    local brackets = { { 1, 19, "Levels 1-19" }, { 20, 29, "Levels 20-29" }, { 30, 39, "Levels 30-39" }, { 40, 49, "Levels 40-49" }, { 50, 57, "Levels 50-57" }, { 58, 60, "Levels 58-60 · pre-raid" } }
    local order = {}
    for i, sl in ipairs(GUIDE_SLOTS) do order[sl] = i end
    for _, b in ipairs(brackets) do
      local items = {}
      for _, g in ipairs(pool) do if g.lvl >= b[1] and g.lvl <= b[2] and guideKeep(g, lvl) then items[#items + 1] = g end end
      table.sort(items, function(x, y)
        local ox, oy = x.tip and 0 or (order[x.slot] or 99), y.tip and 0 or (order[y.slot] or 99)
        if ox ~= oy then return ox < oy end
        return x.lvl < y.lvl
      end)
      if #items > 0 then
        list[#list + 1] = { header = b[3] }
        for _, g in ipairs(items) do list[#list + 1] = { g = g } end
      end
    end
  end
  return list
end

local function fillGuideItem(r, g, lvl)
      local name, link, quality = itemName(g.link or g.id)
      local own = not g.live and RG.OwnState(g.id) or nil
      local d = link and RG.GuideDelta(g)
      local right, accent
      if own == "equipped" then right = GREEN .. "Equipped|r"; accent = "green"
      elseif own == "owned" then right = GOLD .. "In your bags|r"
      elseif g.bs and (RG.Skill("Blacksmithing") or 0) < g.bs then
        local sk = RG.Skill("Blacksmithing")
        right = GREY .. "Smithing " .. g.bs .. (sk and (" · you " .. sk) or "") .. "|r"
      elseif g.prof and RG.CraftState(g) == "skill" then
        local _, prof, need, have = RG.CraftState(g)
        right = GREY .. prof .. " " .. need .. (have and (" · you " .. have) or "") .. "|r"
      elseif g.lvl > lvl then right = GREY .. "Level " .. (g.approx and "~" or "") .. g.lvl .. "|r"
      elseif d then
        -- (the one the panel shows is the lit one)
        if d > 0.5 then right = GREEN .. "Upgrade " .. string.format("+%.0f", d) .. "|r"; accent = (state.scBest and state.scBest[1] and state.scBest[1].g == g) and "gold" or nil
        else right = GREY .. "Not an upgrade|r" end
      else right = GREY .. "Loading|r" end
      local right2 = g.live and RG.GearHowPill(g, true) or (g.ah and RG.PriceText(g.id)) or (GREY .. g.how .. "|r")
      if g.bs and (RG.Skill("Blacksmithing") or 0) >= g.bs and not own then right2 = GREEN .. "You can make this|r" end
      if g.prof and RG.CraftState(g) == "make" and not own then right2 = GREEN .. "You can make this|r" end
      if g.prof and RG.CraftState(g) == "learn" and not own then right2 = GOLD .. "Learn the recipe first|r" end
      local qsrc = g.how == "Quest" and g.src and g.src:gsub("%s*%(.-%)$", "")
      local qIn = qsrc and RG.InLog and RG.InLog(qsrc)
      if qIn and not own then right2 = GOLD .. "Quest in your log|r" end
      local repl = ""
      if d and d > 0.5 and link then
        local _, slot = RG.Compare(link)
        local worn = slot and GetInventoryItemLink("player", slot)
        local wn = worn and GetItemInfo(worn)
        repl = GREY .. "  ·  " .. (wn and ("replaces " .. wn) or "fills an empty slot") .. "|r"
      end
      setItem(r, g.id, link, name .. GREY .. "   " .. g.slot .. "  ·  lvl " .. (g.approx and "~" or "") .. g.lvl .. "|r", g.src .. ((g.zone and g.zone ~= "") and (((g.zone and g.zone ~= "") and (GREY .. "  ·  " .. g.zone .. "|r") or "")) or "") .. repl, right, right2, accent, quality)
      r.onClick = function() RG.ShowItemSource(g, d and d > 0.5 and { note = GREEN .. string.format("+%.0f", d) .. "|r" .. GREY .. " over what you wear|r" } or nil) end
      if qIn then r.onRightClick = function() RG.OpenQuest(qsrc) end end
end

local function renderGuide()
  -- Pre-raid gear (Endgame.lua): the filters, then the best of dungeons and quests for each slot
  if state.preRaid and RG.Pages and RG.Pages.preRaid then
    RG.Pages.guideChips(getRow(1))
    return RG.Pages.preRaid(1)
  end
  local list = guideRows()
  local lvl = UnitLevel("player")
  if #list == 0 then list = { { header = "Nothing near your level · untick Near my level" } } end
  -- the best pieces you could go and get right now
  do
    -- (every source: the guide, your bags and bank, the Auction House, crafts)
    local best, seenB = {}, {}
    for _, g in ipairs(RG.GearCandidates and RG.GearCandidates() or RG.GUIDE) do
      if g.id and not g.tip and g.lvl <= lvl and (not state.src or g.how == state.src) and not (not g.live and RG.OwnState(g.id)) and not (g.bs and (RG.Skill("Blacksmithing") or 0) < g.bs) and RG.GearNow(g, lvl) and not seenB[g.link or g.id] then
        seenB[g.link or g.id] = true
        local d = RG.GuideDelta(g)
        if d and d > 0.5 then best[#best + 1] = { g = g, d = d + ((g.how == "Quest" and g.src and RG.InLog and RG.InLog((g.src:gsub("%s*%(.-%)$", "")))) and 3 or 0) } end
      end
    end
    table.sort(best, function(a, b) return a.d > b.d end)
    state.scBest = best   -- (the panel on the right shows the first)
    if #best > 0 then
      local top = { { header = "Best upgrades you can get now", top = true } }
      local inTop = {}
      local allB = state.guideBestAll
      for i = 1, (allB and #best or math.min(5, #best)) do top[#top + 1] = { g = best[i].g }; inTop[best[i].g] = true end
      if #best > 5 then
        top[#top + 1] = { more = function() state.guideBestAll = not allB; scroll:SetVerticalScroll(0); RG.RefreshUI() end,
          text = allB and "Show fewer" or ("Show " .. (#best - 5) .. " more upgrades you can get now") }
      end
      top[#top + 1] = { header = state.near and "Coming up near your level" or "The whole guide", top = true }
      -- (a piece already in the list above isn't listed twice)
      for _, e in ipairs(list) do if not (e.g and inTop[e.g]) then top[#top + 1] = e end end
      -- and a slot left with nothing under its header loses the header too
      local clean = {}
      for i, e in ipairs(top) do
        local nx = top[i + 1]
        if not (e.header and not e.top and (not nx or nx.header)) then clean[#clean + 1] = e end
      end
      top = clean
      list = top
    end
  end
  -- your 2nd spec: a link to its gear list
  -- slot by slot: what you wear and the best piece you could swap in
  if state.bySlot then
    local SLOTNUM = { Head = 1, Neck = 2, Shoulder = 3, Back = 15, Chest = 5, Wrist = 9, Hands = 10, Waist = 6, Legs = 7, Feet = 8, Ring = 11, Trinket = 13, ["2H"] = 16, ["Main Hand"] = 16, ["Off Hand"] = 17, Ranged = 18, Relic = 18 }
    list = {}
    local mySlots = {}
    local relic = RG.ActiveClass and RG.ActiveClass.relic
    for _, sl in ipairs(GUIDE_SLOTS) do if sl ~= "Relic" or relic then mySlots[#mySlots + 1] = sl end end
    for _, slot in ipairs(mySlots) do
      local items = {}
      for _, g in ipairs(RG.GUIDE) do
        if g.id and not g.tip and g.slot == slot and g.lvl <= lvl and RG.OwnState(g.id) ~= "equipped" and guideKeep(g, lvl) then items[#items + 1] = g end
      end
      local rank = {}
      for _, g in ipairs(items) do rank[g] = guideRank(g) end
      table.sort(items, function(a, b) return rank[a] > rank[b] end)
      local worn = SLOTNUM[slot] and GetInventoryItemLink("player", SLOTNUM[slot])
      local wn = worn and GetItemInfo(worn)
      list[#list + 1] = { header = (GUIDE_SLOT_LABEL[slot] or slot) .. GREY .. "   wearing " .. (wn or "nothing") .. "|r" }
      local g = items[1]
      local d = g and RG.GuideDelta(g)
      if g and (d == nil or d > 0.5) then list[#list + 1] = { g = g }
      else list[#list + 1] = { note = items[1] and "Nothing better at your level yet" or "No guide piece for this slot at your level" } end
    end
  end
  -- one compact control line (the 2nd spec's own gear list is on its tab, next to this one)
  table.insert(list, 1, { ctl = "view" })
  local off = 0
  for i, e in ipairs(list) do
    local r = getRow(i + off)
    if e.header then setHeader(r, e.header)
    elseif e.ctl == "view" then
      -- the filters: source, and slot by slot
      if RG.Pages then RG.Pages.guideChips(r) else setHeader(r, "Gear") end
    elseif e.more then
      setStep(r, "", GREY .. e.text .. "|r", false, e.more)
      r.iconBorder:Hide(); r.icon:Hide(); r.tip = nil
    elseif e.note then
      setItem(r, nil, nil, GREY .. e.note .. "|r", "", "", "", nil, nil, true)
      r.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    elseif e.g.tip then
      setItem(r, nil, nil, GOLD .. "Tip|r" .. GREY .. "  ·  level " .. e.g.lvl .. "|r", e.g.text, "", "", "gold")
      r.icon:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
    else
      fillGuideItem(r, e.g, lvl)
    end
  end
  return #list + off
end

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
RG.UIKit.hideAll, RG.UIKit.glow = hideAll, setGlow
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
    font(r.meta, FONT_NUM, sz(14)); r.meta:SetTextColor(T.gold[1], T.gold[2], T.gold[3], 1)
    r.meta:SetText(folded and "+" or "-"); r.meta:ClearAllPoints(); r.meta:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -PADX, 6); r.meta:Show()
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
function RENDER.gear()
  local n, total = 0, 0
  local hit, cap = RG.CurrentHit(), RG.db.hitCap
  -- summary bars first
  n = n + 1; local scoreRow = getRow(n)
  n = n + 1
  setBar(getRow(n), "Hit chance", math.min(hit, cap), cap, hit >= cap and T.green or T.gold, string.format("%s%.0f%%|r / %d%% cap", hit >= cap and GREEN or "|cffffffff", hit, cap))
  -- slots at their best for your level
  if RG.GearStatus then
    local st = RG.GearStatus()
    n = n + 1
    setBar(getRow(n), "Slots at their best for your level", st.atBest, math.max(1, st.total), st.atBest >= st.total and T.green or T.gold,
      string.format("%s%d|r / %d", st.atBest >= st.total and GREEN or "|cffffffff", st.atBest, st.total))
  end
  -- how you fight, and the weights your scores use
  local setups = RG.WeaponSetupChoices and RG.WeaponSetupChoices()
  if setups then
    local cur = RG.WeaponSetup and RG.WeaponSetup()
    local idx = 1
    for i, o in ipairs(setups) do if o.key == cur then idx = i end end
    n = n + 1
    local labels = {}
    for i, o in ipairs(setups) do labels[#labels + 1] = (i == idx and GOLD or GREY) .. o.label .. "|r" end
    setItem(getRow(n), nil, nil, "|cffffffffWeapon setup|r", table.concat(labels, GREY .. "  ·  |r"), GOLD .. setups[idx].label .. "|r", "", nil, nil, true)
    rows[n].icon:SetTexture("Interface\\Icons\\INV_Sword_04")
    rows[n].onClick = function() local nx = setups[idx % #setups + 1]; RG.SetWeaponSetup(nx.key) end
    rows[n].tip = "Click for the next setup. Your weapon lists and upgrade scores follow how you fight."
  end
  local ms = RG.MainSpec and RG.MainSpec()
  if RG.PLAYER_CLASS == "PALADIN" and RG.SetRetBuild and ms and ms.key == "ret" then
    local cur, idx = RG.RetBuild(), 1
    for i, b in ipairs(RG.RET_BUILDS) do if b.key == cur then idx = i end end
    local labels = {}
    for i, b in ipairs(RG.RET_BUILDS) do labels[#labels + 1] = (i == idx and GOLD or GREY) .. b.label .. "|r" end
    n = n + 1
    setItem(getRow(n), nil, nil, "|cffffffffRet build|r", table.concat(labels, GREY .. "  ·  |r"), GOLD .. RG.RET_BUILDS[idx].label .. "|r", "", nil, nil, true)
    rows[n].icon:SetTexture("Interface\\Icons\\Spell_Holy_AuraOfLight")
    rows[n].onClick = function() RG.SetRetBuild(RG.RET_BUILDS[idx % #RG.RET_BUILDS + 1].key) end
    rows[n].tip = "Click to switch. The WoW Forever simulator (wowsims) weighs Ret gear differently for each build: Holy Shock values hit, crit and spell power more. Weights you set yourself stay."
  end
  if RG.OpenWeightEditor then
    n = n + 1
    local pname = RG.WeightProfileName and RG.WeightProfileName()
    setItem(getRow(n), nil, nil, "|cffffffffStat weights|r", GREY .. (pname and ("Your profile \"" .. pname .. "\"") or "Waypath+'s own for your spec") .. "  ·  edit them or import a Pawn scale|r",
      GOLD .. "Edit|r", "", nil, nil, true)
    rows[n].icon:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
    rows[n].onClick = function() RG.OpenWeightEditor() end
    local profs = RG.WeightProfiles and RG.WeightProfiles() or {}
    local names = {}
    for k in pairs(profs) do names[#names + 1] = k end
    table.sort(names)
    if #names > 0 then
      rows[n].onRightClick = function()
        local i = 0
        for j, k in ipairs(names) do if k == pname then i = j end end
        local nx = names[i + 1]
        RG.UseWeightProfile(nx)
      end
      rows[n].tip = "Click to edit. Right-click to switch profile: " .. table.concat(names, ", ") .. ", then Waypath+'s own."
    else rows[n].tip = "Click to edit your weights, save them as a profile, or paste a Pawn scale to import it." end
  end
  -- gear check: every source (the gear lists, your bags and bank, the Auction House, crafts) against what you wear
  local lvl = UnitLevel("player")
  local ups, loading = {}, 0
  local cands, stillLoading = {}, 0
  if RG.GearCandidates then cands, stillLoading = RG.GearCandidates() end
  loading = stillLoading or 0
  local seenUp = {}
  for _, g in ipairs(cands) do
    if g.id and g.lvl <= lvl + 8 and (g.lvl >= lvl - 15 or g.live) and not (not g.live and RG.OwnState(g.id)) then
      local d, slot, new, old = RG.GuideDelta(g)
      if d == nil then
        -- (only an item the game hasn't sent yet is "loading"; one this spec can't wear just has no score)
        local _, wait = RG.RaidDelta and RG.RaidDelta(g)
        if wait then loading = loading + 1 end
      elseif d > 0.5 then
        local key = g.link or g.id
        if not seenUp[key] then
          seenUp[key] = true
          ups[#ups + 1] = { g = g, d = d, slot = slot, now = RG.GearNow(g, lvl), pct = (old and old > 0) and (d / old * 100) or nil }
        end
      end
    end
  end
  table.sort(ups, function(a, b) if a.now ~= b.now then return a.now end return a.d > b.d end)
  -- (the biggest gains first; one row per slot first, then the runners-up, so one slot can't fill the list)
  do
    local slotSeen = {}
    for _, u in ipairs(ups) do
      local k = (u.slot or 0) .. (u.now and "n" or "l")
      if not slotSeen[k] then slotSeen[k] = true; u.first = true end
    end
    table.sort(ups, function(a, b) if a.now ~= b.now then return a.now end if (a.first or false) ~= (b.first or false) then return a.first or false end return a.d > b.d end)
  end
  if RG.Pages then n = n + 1; setHeader(getRow(n), "Your slots"); n = RG.Pages.wear(n, ups) end
  local hasAH = RG.db.ahGear and next(RG.db.ahGear)
  n = n + 1; setHeader(getRow(n), "Gear check  ·  your best upgrades from every source" .. (loading > 0 and (GREY .. "   (" .. loading .. " items still loading)|r") or ""))
  if #ups == 0 then
    n = n + 1; setItem(getRow(n), nil, nil, GREEN .. "Nothing beats your gear for the next 8 levels.|r", "Quest rewards, dungeon drops, crafts, your bags" .. (hasAH and " and the Auction House" or "") .. " were all checked.", "", "", "green", nil, true)
  end
  if not hasAH then
    n = n + 1
    setItem(getRow(n), nil, nil, GREY .. "Auction House gear not checked yet|r", GREY .. "Open the Auction House and let Waypath+ run a full scan: every piece of gear listed (random enchants too) joins this list with its price.|r", "", "", nil, nil, true)
    rows[n].icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
  end
  local SHOWN = state.gearAll and #ups or 5
  for i = 1, math.min(SHOWN, #ups) do
    local u = ups[i]
    n = n + 1
    local name, link2, quality = itemName(u.g.link or u.g.id)
    local worn = u.slot and ((RG.WornLink and RG.WornLink(u.slot)) or GetInventoryItemLink("player", u.slot))
    local mhNow = GetInventoryItemLink("player", 16)
    local wornName = worn and (RG.ItemInfo(worn) or "your item")
      or ((u.slot == 16 and RG.IsFishingPole and RG.IsFishingPole(mhNow)) and "your fishing pole" or "an empty slot")
    setItem(getRow(n), u.g.id, link2, name .. GREY .. "   " .. (GUIDE_SLOT_LABEL[u.g.slot] or u.g.slot) .. "|r",
      GREY .. "Replaces " .. wornName .. "  ·  " .. u.g.src .. (u.g.zone ~= "" and (", " .. u.g.zone) or "") .. "|r",
      (u.now and GREEN or GOLD) .. "+" .. string.format("%.0f", u.d) .. (u.pct and string.format(" (%d%%)", math.floor(u.pct + 0.5)) or "") .. "|r",
      u.now and gearHowPill(u.g, true) or (GREY .. "Level " .. u.g.lvl .. "|r"), u.now and "gold" or nil, quality, true)
    rows[n].onClick = function() RG.ShowItemSource(u.g, { note = GREEN .. string.format("+%.0f", u.d) .. "|r" .. GREY .. " over " .. wornName .. "|r" }) end
  end
  if #ups > 5 then
    n = n + 1
    setStep(getRow(n), "", GREY .. (state.gearAll and "Show fewer" or ("Show " .. (#ups - 5) .. " more upgrades")) .. "|r", false, function() state.gearAll = not state.gearAll; RG.RefreshUI() end)
    rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
  end
  -- which dungeons are worth running for you
  local dung = {}
  for _, u in ipairs(ups) do
    if (u.g.how == "Dungeon" or u.g.how == "Chest") and u.g.zone ~= "" then
      local e = dung[u.g.zone] or { zone = u.g.zone, total = 0, items = {}, lvl = 99 }
      dung[u.g.zone] = e
      e.total = e.total + u.d; e.lvl = math.min(e.lvl, u.g.lvl)
      e.items[#e.items + 1] = u
    end
  end
  local dl = {}
  for _, e in pairs(dung) do dl[#dl + 1] = e end
  table.sort(dl, function(a, b) return a.total > b.total end)
  if #dl > 0 then
    n = n + 1; setHeader(getRow(n), "Dungeons with upgrades for you")
    for i = 1, (state.gearDungAll and #dl or math.min(5, #dl)) do
      local e = dl[i]
      table.sort(e.items, function(a, b) return a.d > b.d end)
      local parts = {}
      for j = 1, math.min(4, #e.items) do
        local it = e.items[j]
        parts[#parts + 1] = (RG.ItemInfo(it.g.id) or "item") .. " " .. GREEN .. string.format("+%.0f", it.d) .. "|r" .. GREY .. " (" .. it.g.src .. ")|r"
      end
      -- the quests to pick up before going in
      local dq = RG.DUNGEON_QUESTS and RG.DUNGEON_QUESTS[e.zone]
      local qn = dq and dq.quests and #dq.quests or 0
      if qn > 0 then parts[#parts + 1] = GOLD .. qn .. " quest" .. (qn > 1 and "s" or "") .. " to pick up first|r" end
      n = n + 1
      setItem(getRow(n), nil, nil, "|cffA58BD8" .. e.zone .. "|r" .. GREY .. "   " .. #e.items .. " upgrade" .. (#e.items > 1 and "s" or "") .. "|r", table.concat(parts, GREY .. "  ·  |r"),
        GREEN .. "+" .. string.format("%.0f", e.total) .. " total|r", e.lvl > lvl and (GREY .. "from level " .. e.lvl .. "|r") or "", nil, nil, true)
      rows[n].icon:SetTexture(136058)
      local ew = RG.WAYPOINTS and RG.WAYPOINTS.dungeons[e.zone]
      local zone = e.zone
      rows[n].onClick = function() state.gearDungeon = state.gearDungeon ~= zone and zone or nil; RG.RefreshUI() end
      if ew then rows[n].onRightClick = function() RG.PinWaypoint(ew) end end
      rows[n].tip = "Click for its upgrades and the quests to bring" .. (ew and "; right-click to show the entrance on the map." or ".")
      if state.gearDungeon == zone then
        for _, it in ipairs(e.items) do
          n = n + 1
          local nm, l2, q2 = itemName(it.g.id)
          setItem(getRow(n), it.g.id, l2, nm, GREY .. it.g.src .. (it.g.lvl > lvl and ("  ·  level " .. it.g.lvl) or "") .. "|r", GREEN .. string.format("+%.0f", it.d) .. "|r", "", nil, q2, true)
          local gg = it.g
          rows[n].onClick = function() RG.ShowItemSource(gg) end
        end
        for _, q in ipairs(dq and dq.quests or {}) do
          n = n + 1
          setItem(getRow(n), nil, nil, GOLD .. "Quest|r  " .. q[1], GREY .. (q[2] or "") .. ((q[3] and q[3] ~= "") and ("  ·  " .. q[3]) or "") .. "|r", "", "", nil, nil, true)
          rows[n].icon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
          if q.wp then local wp = q.wp; rows[n].onClick = function() RG.Follow(wp) end; rows[n].tip = "Click to point the arrow at the quest giver." end
        end
      end
    end
    if #dl > 5 then
      n = n + 1
      setStep(getRow(n), "", GREY .. (state.gearDungAll and "Show fewer" or ("Show " .. (#dl - 5) .. " more dungeons")) .. "|r", false, function() state.gearDungAll = not state.gearDungAll; RG.RefreshUI() end)
      rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
    end
  end
  n = n + 1; setHeader(getRow(n), "Equipped")
  -- each slot's next upgrade: the same pick as the panel beside the Character window
  local nextOf = {}
  if RG.GearStatus then
    local okS, st = pcall(RG.GearStatus)
    for _, e in ipairs(okS and st and st.slots or {}) do nextOf[e.slot] = e.next end
  end
  for _, slot in ipairs(RG.SLOT_ORDER) do
    local link = GetInventoryItemLink("player", slot)
    n = n + 1
    local r = getRow(n)
    local score = link and RG.Score(link) or 0
    total = total + score
    local nextUp = nextOf[slot]
    local id = link and tonumber(link:match("item:(%d+)"))
    local quality = link and select(3, RG.ItemInfo(link))
    local sub = RG.SLOT_NAMES[slot]
    if nextUp then
      local nm = RG.ItemInfo(nextUp.g.link or nextUp.g.id) or nextUp.g.name or ("item " .. nextUp.g.id)
      sub = sub .. GREY .. "  ·  next: |r" .. nm .. GREY .. " · " .. RG.GearSourceText(nextUp.g) .. "|r"
    end
    -- (the item's name in its quality colour, without the chat link's brackets, like every other list)
    setItem(r, id, link, link and (link:gsub("|h%[(.-)%]|h", "|h%1|h")) or (GREY .. "Empty slot|r"), sub, nextUp and ((nextUp.soon and GREEN or GOLD) .. "Upgrade +" .. string.format("%.0f", nextUp.d) .. "|r" .. (nextUp.soon and "" or (GREY .. " L" .. nextUp.g.lvl .. "|r"))) or "", string.format("%s%.0f|r", GOLD, score), nil, quality)
    local slotName = RG.SLOT_NAMES[slot]
    -- click: the best piece from each kind of source for this slot
    r.onClick = function() state.gearSlot = state.gearSlot ~= slot and slot or nil; RG.RefreshUI() end
    r.onRightClick = nextUp and function() RG.ShowItemSource(nextUp.g, { note = GOLD .. "Next upgrade for your " .. slotName .. ":|r " .. GREEN .. string.format("+%.0f", nextUp.d) .. "|r" }) end or nil
    r.tip = "Click for the best piece from every source for this slot: your bags, quests, dungeons, crafts, the Auction House, vendors and reputation" .. (nextUp and ".\nRight-click for the next upgrade." or ".")
    if not link then r.icon:SetTexture(136516); r.icon:SetDesaturated(true) else r.icon:SetDesaturated(false) end
    if state.gearSlot == slot and RG.GearBySource then
      local by = RG.GearBySource(guideSlotFor(slot), slot)
      local any = false
      -- the 5 best sources first (what you can get now, then the biggest gain); the rest behind "show more"
      local groups = {}
      for _, grp in ipairs(RG.SOURCE_GROUPS) do if by[grp] then groups[#groups + 1] = grp end end
      table.sort(groups, function(a, b)
        local x, y = by[a], by[b]
        if (x.now or false) ~= (y.now or false) then return x.now or false end
        return x.d > y.d
      end)
      local allS = state.gearSrcAll
      local shownG = {}
      for i, grp in ipairs(groups) do if allS or i <= 5 then shownG[grp] = true end end
      for _, grp in ipairs(groups) do
        local b = shownG[grp] and by[grp]
        if b then
          any = true
          n = n + 1
          local nm, l2, q2 = itemName(b.g.link or b.g.id)
          local pill = b.own == "equipped" and (GREEN .. "Wearing it|r") or (b.own and (GOLD .. "In your bags|r"))
            or (b.d > 0.5 and ((b.now and GREEN or GOLD) .. string.format("+%.0f", b.d) .. "|r") or (GREY .. "no better|r"))
          setItem(getRow(n), b.g.id, l2, GOLD .. grp .. "|r  " .. nm, GREY .. RG.GearSourceText(b.g) .. "|r",
            pill, b.g.lvl > lvl and (GREY .. "Level " .. b.g.lvl .. "|r") or gearHowPill(b.g, true), nil, q2, true)
          local gg = b.g
          rows[n].onClick = function() RG.ShowItemSource(gg) end
        end
      end
      if #groups > 5 then
        n = n + 1
        setStep(getRow(n), "", GREY .. (allS and "Show fewer" or ("Show " .. (#groups - 5) .. " more sources")) .. "|r", false, function() state.gearSrcAll = not allS; RG.RefreshUI() end)
        rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
      end
      if not any then n = n + 1; setStep(getRow(n), "", GREY .. "Nothing for this slot near your level yet.|r", false, nil); rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil end
    end
  end
  setBar(scoreRow, (RG.SCORE_NAME or "Upgrade score"):gsub(" score$", "") .. " gear score", total, math.max(total, 1), T.gold, string.format("%s%.0f|r", GOLD, total))
  -- pre-raid checklist: the level 52+ picks from the gear guide, one row per item
  n = n + 1; setHeader(getRow(n), "Pre-raid checklist · the best piece for each slot from dungeons, quests, tier sets, crafting and Pix Xizzix, level 52 to 60")
  for _, slot in ipairs(GUIDE_SLOTS) do
    local best = {}
    for _, list in ipairs({ RG.GUIDE, RG.GUIDE_ALT or {} }) do
      for _, g in ipairs(list) do if g.id and g.slot == slot and g.lvl >= 52 and (list == RG.GUIDE or not g.ws) then best[#best + 1] = g end end
    end
    table.sort(best, function(a, b) return (a.score or 999) > (b.score or 999) end)
    for i = 1, math.min((slot == "Ring" or slot == "Trinket") and 2 or 1, #best) do
      local g = best[i]
      n = n + 1
      local name, link2, quality = itemName(g.id)
      local own = RG.OwnState(g.id)
      local pill = own == "equipped" and (GREEN .. "Equipped|r") or (own == "owned" and (GOLD .. "In your bags|r") or (GREY .. "Not yet|r"))
      setItem(getRow(n), g.id, link2, name .. GREY .. "   " .. (GUIDE_SLOT_LABEL[g.slot] or g.slot) .. "|r", g.src .. ((g.zone and g.zone ~= "") and (GREY .. "  ·  " .. g.zone .. "|r") or "") .. (g.tier and (GOLD .. "  ·  " .. g.tier .. " set|r") or ""), pill, (g.real and g.real > 0) and (GREY .. g.real .. " Reals|r") or (g.ah and RG.PriceText(g.id) or ""), own == "equipped" and "green" or nil, quality)
    end
  end
  return n
end

local PROF_ORDER = { "Mining", "Herbalism", "Skinning", "Blacksmithing", "Engineering", "Alchemy", "Leatherworking", "Tailoring", "Enchanting", "Cooking", "Fishing", "First Aid" }
local RANKS = { { "apprentice", "Apprentice", 0, 1 }, { "journeyman", "Journeyman", 50, 10 }, { "expert", "Expert", 125, 20 }, { "artisan", "Artisan", 200, 35 } }
local KIND_WORD = { vendor = "vendor", herb = "herb", ore = "ore", stone = "stone", gem = "gem", cloth = "cloth", leather = "leather",
  meat = "meat", fish = "fish", elemental = "elemental", enchant = "enchanting", crafted = "you make it", drop = "drop" }
function RG.ShowProf(name)
  state.profSel = name
  if RG.ShowTab then RG.ShowTab("prof") end
end
function RENDER.prof()
  local known = RG.Professions()
  local lvl = UnitLevel("player")
  local n = 0
  local function head(t) n = n + 1; setHeader(getRow(n), t) end
  local function line(id, title, sub, right, right2, icon, accent, quality, small)
    n = n + 1; local r = getRow(n)
    local link = id and select(2, RG.ItemInfo(id))
    setItem(r, id, link, title, sub, right, right2, accent, quality, small)
    if icon then r.icon:SetTexture(icon) end
    return r
  end
  -- a place you can double-click to send the arrow there
  local function place(pl, icon)
    local r = line(nil, "|cffffffff" .. pl.title .. "|r", pl.sub or "", "", "", icon or "Interface\\Icons\\INV_Misc_Map_01", pl.wp and "gold" or nil)
    if pl.wp then
      r.onDoubleClick = RG.ArrowFn(pl.wp)
      r.tip = "Click to put " .. pl.wp[4] .. " on your map and point the arrow at it."
    end
    return r
  end
  -- your professions: one section each, open or folded
  local mine = {}
  for _, name in ipairs(PROF_ORDER) do
    local def = RG.PROFESSIONS[name]
    -- side professions (Cooking, Fishing, First Aid) always have their section: anyone can learn them
    if def and not (RG.db.profIgnore and RG.db.profIgnore[name]) and (known[name] or def.kind == "secondary" or (RG.Plans and RG.Plans(name))) then mine[#mine + 1] = name end
  end
  if RG.Pages then n = RG.Pages.professions(n, known, PROF_ORDER) end
  local browsing = state.profSel and RG.PROFESSIONS[state.profSel] and state.profSel
  for _, m in ipairs(mine) do if m == browsing then browsing = nil end end
  RG.db.profOpen = RG.db.profOpen or {}
  local function isOpen(name)
    local v = RG.db.profOpen[name]
    if v == nil then return #mine <= 2 or name == mine[1] or name == state.profSel end
    return v
  end
  local mains = 0
  for _, m in ipairs(mine) do if RG.PROFESSIONS[m].kind ~= "secondary" then mains = mains + 1 end end
  if mains == 0 then
    head("Your professions")
    local pr = line(nil, "|cffffffffPick two main professions|r", "Mining + Blacksmithing  ·  Herbalism + Alchemy  ·  Skinning + Leatherworking  ·  Tailoring + Enchanting", "", "", 136240, nil, nil, true)
    pr.tip = "Two main professions, plus Cooking, Fishing and First Aid.\n\nLearn one at a trainer and it appears here on its own. Mining also pairs with Engineering. Two gathering professions make the most gold while leveling."
  end

  -- the camp object (and, for Cooking, the campfire) that goes with a profession
  local function campBlock(sel)
    local lines = {}
    for _, o in ipairs(RG.CAMP_OBJECTS or {}) do if o.prof == sel then lines[#lines + 1] = o end end
    if sel ~= "Cooking" and #lines == 0 then return end
    local un = 0
    for _, o in ipairs(lines) do if (known[sel] and known[sel].rank or 0) >= o.skill then un = un + 1 end end
    head("Camp" .. (#lines > 0 and ("  ·  " .. un .. " / " .. #lines .. " unlocked") or ""))
    if sel == "Cooking" then
      local st, left = RG.CampState()
      local txt = st == "active" and (GREEN .. (left and string.format("%d min left", math.ceil(left / 60)) or "Active") .. "|r") or (st == "sitting" and (GOLD .. "Keep sitting...|r") or (st == "near" and (GOLD .. "Sit by the fire|r") or (GREY .. "No camp buff|r")))
      line(nil, "|cffffffffCamp buffs|r", "Place a campfire, add a camp object, /sit for a minute: the buffs last an hour.", txt, "", "Interface\\Icons\\Spell_Fire_Fire", "gold", nil, true)
      for _, c in ipairs(RG.CAMPFIRES or {}) do
        local have = (known.Cooking and known.Cooking.rank or 0) >= c.cook
        line(nil, (have and "|cffffffff" or GREY) .. c.name .. "|r" .. GREY .. "   " .. c.slots .. " slots|r", c.how, have and (GREEN .. "Ready|r") or (GOLD .. "Cooking " .. c.cook .. "|r"), "", "Interface\\Icons\\Spell_Fire_Fire", have and "green" or nil, nil, true)
      end
    end
    for _, o in ipairs(lines) do
      local have = (known[sel] and known[sel].rank or 0) >= o.skill
      line(nil, (have and "|cffffffff" or GREY) .. o.name .. "|r" .. GREY .. "   skill " .. o.skill .. "|r", o.buff .. GREY .. "  ·  " .. o.how .. (o.mats and ("  ·  " .. o.mats) or "") .. "|r", have and (GREEN .. "Unlocked|r") or (GOLD .. "Skill " .. o.skill .. "|r"), "", RG.PROFESSIONS[sel] and RG.PROFESSIONS[sel].icon, have and "green" or nil, nil, true)
    end
  end

  local function body(sel)
  -- a section: its bar (click to fold or open), then the guide
  local P = RG.PROFESSIONS[sel]
  local k = known[sel]
  local rank, max = k and k.rank or 0, k and k.max or 0
  if k and not k.max then max = rank end
  local open = isOpen(sel)
  -- (open and not learned: the Learn line under it says so, once)
  n = n + 1; setBar(getRow(n), (open and "[-]  " or "[+]  ") .. sel, rank, math.max(max, rank, 1), T.gold, k and (rank .. " / " .. max) or (open and "" or (GREY .. "Not learned yet|r")))
  rows[n].onClick = function() RG.db.profOpen[sel] = not isOpen(sel); RG.RefreshUINow() end
  rows[n].tip = open and "Click to fold this profession." or "Click to open this profession."
  local now = RG.ProfNow(sel, rank)
  if not open then
    local what
    if not k then what = GOLD .. "Not learned yet|r"
    elseif now and now.done then what = GREEN .. "Done: 300|r"
    elseif now and now.craft then
      local short = 0
      for _, e in ipairs(now.mats or {}) do if not e.via then short = short + e.short end end
      what = "Now: " .. now.craft .. " x" .. (now.left or 0) .. (short > 0 and (GREY .. "  ·  " .. short .. " materials to get|r") or (GREEN .. "  ·  you have everything|r"))
    elseif now and now.st then what = "Now: " .. (now.st.gather or now.st.skin or (now.st.fish and ("fish in " .. now.st.fish)) or "") .. GREY .. "  ·  until " .. now.st.to .. "|r" end
    if what and k then line(nil, what, "", "", "", P.icon, nil, nil, true) end   -- (not learned: the bar already says so)
    return
  end
  local T2 = P.train or {}
  -- training
  if not k then
    local start = T2.start and T2.start[RG.RACE_LETTER]
    local pin = RG.TrainerPin(start or T2.apprentice)
    local r = line(nil, GOLD .. "Learn " .. sel .. "|r" .. GREY .. "  ·  no level needed|r", start and ("Closest trainer: " .. start) or (T2.apprentice or ""), GOLD .. "Train|r", "", P.icon, "gold")
    if pin then r.onDoubleClick = RG.ArrowFn(pin); r.tip = "Click to put " .. pin[4] .. " on your map." end
  else
    for ri = 2, #RANKS do
      local key, label, needSkill, needLvl = RANKS[ri][1], RANKS[ri][2], RANKS[ri][3], RANKS[ri][4]
      local cap = ({ 75, 150, 225, 300 })[ri - 1]
      if max <= cap and max < 300 and rank >= needSkill - 10 and T2[key] then
        local ready = rank >= needSkill and lvl >= needLvl
        local pin = RG.TrainerPin(T2[key])
        local r = line(nil, (ready and GOLD or "|cffffffff") .. "Train " .. label .. "|r" .. GREY .. "  ·  skill " .. needSkill .. ", level " .. needLvl .. "|r", T2[key],
          ready and (GOLD .. "Train now|r") or (GREY .. (rank < needSkill and ("at skill " .. needSkill) or ("at level " .. needLvl)) .. "|r"), "", P.icon, ready and "gold" or nil)
        if pin then r.onDoubleClick = RG.ArrowFn(pin); r.tip = "Click to put " .. pin[4] .. " on your map." end
        break
      end
    end
  end
  -- now: the current step and its materials
  if now and now.done then
    line(nil, GREEN .. sel .. " is maxed|r", "Nothing left to level. Its recipes and gold tips are still on the Gold tab.", "", "", P.icon, "green")
  elseif now and now.st then
    local st = now.st
    if now.craft then
      head("Now: " .. now.craft .. "  ·  skill " .. st.from .. "-" .. st.to)
      local others = {}
      for _, o in ipairs(now.options or {}) do if o ~= now.craft then others[#others + 1] = o end end
      local col = RG.ColourText and RG.ColourText(now.colour)
      local extra = (now.leftWithMisses or 0) - (now.left or 0)
      -- (kept to a line or two: what to make and whether you can, the colour when it's known, the alternatives. The
      -- how-it's-counted notes are in the tooltip)
      local more = {}
      local sub = col or ""
      if not col then more[#more + 1] = "Open your " .. sel .. " window once and Waypath+ reads the recipe's colour." end
      if now.expected then
        more[#more + 1] = "About " .. now.expected .. " crafts by the game's odds (learned from your crafting)" .. ((now.greyAt and now.greyAt < st.to) and (", grey at " .. now.greyAt) or "") .. "."
      elseif extra > 0 then more[#more + 1] = "The materials include " .. extra .. " extra for misses." end
      if #others > 0 then sub = sub .. (sub ~= "" and "  ·  " or "") .. GREY .. "or: " .. table.concat(others, ", ") .. "|r" end
      -- how many you can make right now (bags), after making the bars/bolts, and with vendor materials too
      if now.canNow then
        local parts = { (now.canNow > 0 and "|cffffffff" or GREY) .. "You can make " .. now.canNow .. " now|r" }
        if (now.canCrafted or 0) > now.canNow then parts[#parts + 1] = now.canCrafted .. " after making the bars or bolts" end
        if now.canVendor and now.canVendor > (now.canCrafted or 0) then parts[#parts + 1] = now.canVendor .. " with vendor materials" end
        sub = parts[1] .. (#parts > 1 and (GREY .. "  ·  " .. table.concat(parts, "  ·  ", 2) .. "|r") or "") .. (sub ~= "" and ("\n" .. sub) or "")
      end
      local mr = line(nil, "|cffffffffMake " .. (now.left or 0) .. " more " .. now.craft .. "|r", sub,
        GOLD .. (now.left or 0) .. " left|r", GREY .. "to skill " .. st.to .. "|r", P.icon, "gold")
      mr.tip = (st.mats and (st.mats .. "\n\n") or "") .. (#more > 0 and (table.concat(more, "\n") .. "\n\n") or "") .. "Crafts left are the guide's count for the rest of this step (it already includes some misses)."
      -- a recipe learned from an item (pattern, plans, formula): where to get it
      if now.learnSrc then
        local txt = RG.RecipeSourceText(now.craft)
        if txt then
          local lr = line(nil, (now.known == false and (GOLD .. "Learn it first|r") or (GREY .. "Not from a trainer|r")) .. "|cffffffff  " .. now.craft .. "|r",
            txt,
            now.learnSrc.how and (GOLD .. now.learnSrc.how .. "|r") or "", now.learnSrc.rank and now.learnSrc.rank > 0 and (GREY .. "skill " .. now.learnSrc.rank .. "|r") or "", "Interface\\Icons\\INV_Scroll_03", now.known == false and "gold" or nil)
          if now.learnSrc.best then
            lr.onDoubleClick = RG.ArrowFn({ now.learnSrc.best[1], now.learnSrc.best[2], now.learnSrc.best[3], now.learnSrc.best[4] })
          end
          local more = {}
          for i = 2, math.min(4, #now.learnSrc.vendors) do more[#more + 1] = "also sold by " .. now.learnSrc.vendors[i][4] end
          for _, d in ipairs(now.learnSrc.drops) do more[#more + 1] = "drops from " .. d[4] end
          lr.tip = (now.learnSrc.best and "Double-click: point the arrow there.\n" or "") .. table.concat(more, "\n")
            .. (now.known == nil and ("\n\nOpen your " .. sel .. " window and Waypath+ knows if you have it.") or "")
        end
      end
      if now.skippedGrey then
        line(nil, GREY .. tostring(now.skippedGrey.craft) .. " has gone grey for you|r", GREY .. "No more points from it, so Waypath+ moved on to this step.|r", "", "", P.icon, nil, nil, true)
      end
      if #others > 0 then
        -- cheapest or fastest: which of the step's recipes to make
        local mode = RG.ProfPathMode and RG.ProfPathMode() or "cheap"
        n = n + 1
        setStep(getRow(n), "", GREY .. "Picking: |r" .. (mode == "cheap" and "the cheapest" or "the fewest materials to get") .. GREY .. "  ·  click for " .. (mode == "cheap" and "the fewest materials to get" or "the cheapest") .. "|r", false,
          function() if RG.ToggleProfPath then RG.ToggleProfPath() end end)
        rows[n].iconBorder:Hide(); rows[n].icon:Hide()
        rows[n].tip = "Cheapest: the recipe whose missing materials cost the least (vendor prices, then your last Auction House prices).\nFewest materials: the one you're closest to making from your bags (less to farm or buy)."
      end
      -- shopping list: this step, the next one too, or the rest of the route
      state.profShop = state.profShop or {}
      local scope = state.profShop[sel] or "step"
      local shop = RG.ProfShopping and RG.ProfShopping(sel, scope)
      if shop then
        local SC = { step = "this step", next = "this step and the next", all = "the rest of the route" }
        local NEXT = { step = "next", next = "all" }
        local PREV = { next = "step", all = "next" }
        local function go(to) if to then state.profShop[sel] = to; RG.RefreshUI() end end
        local missing = 0
        for _, e in ipairs(shop.list) do if e.short > 0 then missing = missing + 1 end end
        local cost = shop.total > 0 and (" ~" .. RG.Money(shop.total)) or ""
        head("Shopping list  ·  " .. SC[scope])
        rows[n].onClick = function() go(NEXT[scope]) end
        rows[n].onRightClick = function() go(PREV[scope]) end
        rows[n].tip = (NEXT[scope] and ("Click: " .. SC[NEXT[scope]] .. ".") or "") .. (PREV[scope] and ((NEXT[scope] and "\n" or "") .. "Right-click: back to " .. SC[PREV[scope]] .. ".") or "")
        n = n + 1
        local summary = missing == 0 and #(shop.learn or {}) == 0 and (GREEN .. "You have everything for " .. SC[scope] .. "|r")
          or ("|cffffffff" .. missing .. " to get|r" .. (shop.total > 0 and (GREY .. "  ·  about |r" .. RG.Money(shop.total) .. GREY .. " to buy|r") or "")
            .. (shop.unknown > 0 and (GREY .. "  ·  " .. shop.unknown .. " without a price|r") or "")
            .. (shop.owned > 0 and (GREY .. "  ·  you already have " .. RG.Money(shop.owned) .. " of it|r") or ""))
        setStep(getRow(n), "", summary, false, nil)
        rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
        -- what it really costs you: less what you gather yourself, less what the crafts sell back for at a vendor
        if (shop.gathered or 0) > 0 or (shop.sellBack or 0) > 0 then
          local parts = {}
          if (shop.gathered or 0) > 0 then parts[#parts + 1] = "you gather " .. RG.Money(shop.gathered) .. GREY .. " worth yourself (not in the total)" end
          if (shop.sellBack or 0) > 0 then parts[#parts + 1] = "what you make sells back for |r" .. RG.Money(shop.sellBack) .. GREY .. " at a vendor" end
          local net = (shop.total or 0) - (shop.sellBack or 0)
          n = n + 1
          setStep(getRow(n), "", GREY .. table.concat(parts, "  ·  ") .. ((shop.sellBack or 0) > 0 and ("  ·  |r" .. (net > 0 and ("|cffffffffreally costs about " .. RG.Money(net) .. "|r") or (GREEN .. "pays for itself|r"))) or "|r"), false, nil)
          rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = "Gathered: ore, herbs, leather or fish from a gathering profession you have count as free (they cost time, not gold).\nSells back: what a vendor pays for the items you'll make (often more on the Auction House)."
        end
        -- move between the three views both ways: back to a shorter list, or on to a longer one
        if PREV[scope] then
          n = n + 1
          setStep(getRow(n), "", GOLD .. "< Back|r" .. GREY .. "  to " .. SC[PREV[scope]] .. "|r", false, function() go(PREV[scope]) end)
          rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
        end
        if NEXT[scope] then
          n = n + 1
          setStep(getRow(n), "", GOLD .. "Show more >|r" .. GREY .. "  " .. SC[NEXT[scope]] .. "|r", false, function() go(NEXT[scope]) end)
          rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
        end
        local ahOpen = (AuctionHouseFrame and AuctionHouseFrame:IsShown()) or (AuctionFrame and AuctionFrame:IsShown())
        for _, l in ipairs(shop.learn or {}) do
          local known = RG.RecipeKnown(l.recipe, sel)
          local r = line(l.src.item, "|cffffffff" .. (RG.ItemInfo(l.src.item) or ("Recipe: " .. l.recipe)) .. "|r" .. GREY .. "   recipe, skill " .. (l.src.rank or l.from) .. "|r",
            RG.RecipeSourceText(l.recipe) or "", known == false and ("|cffff6060Learn it|r") or (GREY .. "if you don't have it|r"),
            (l.src.how == "Vendor" and l.src.price and l.src.price > 0) and (GREY .. "vendor ~|r" .. RG.Money(l.src.price)) or "", "Interface\\Icons\\INV_Scroll_03", nil, nil, true)
          if l.src.best then r.onDoubleClick = RG.ArrowFn({ l.src.best[1], l.src.best[2], l.src.best[3], l.src.best[4] }); r.tip = "Double-click: point the arrow there." end
        end
        for _, e in ipairs(shop.list) do
          local info = RG.MAT_INFO and RG.MAT_INFO[e.id]
          local kind = info and KIND_WORD[info[2]] or ""
          local name, _, quality = RG.ItemInfo(e.id)
          local title = (e.short > 0 and "|cffffffff" or GREEN) .. (name or e.name) .. "|r" .. GREY .. "   " .. kind .. "|r"
          local sub = "Need " .. e.need .. "  ·  you have " .. e.have .. (e.alts and (GREY .. "  ·  " .. e.alts .. "|r") or "")
          local price = ""
          if e.short > 0 and e.gather then
            price = GREEN .. "you gather it|r"
          elseif e.short > 0 and e.unit then
            price = GREY .. ((e.src == "vendor" and "vendor ") or (e.src == "make" and "to make ") or "AH ") .. "~|r" .. RG.Money(math.floor(e.unit * e.short + 0.5))
          end
          local r = line(e.id, title, sub, e.short > 0 and ("|cffff6060" .. e.short .. " more|r") or (GREEN .. "Ready|r"), price, nil, e.short > 0 and nil or "green", quality, true)
          if e.short > 0 then
            local pl = RG.MatPlaces(e.id, 1)[1]
            local tips = {}
            if pl and pl.wp then r.onDoubleClick = RG.ArrowFn(pl.wp); tips[#tips + 1] = pl.title .. ": " .. pl.wp[4] .. "\nDouble-click: point the arrow there." end
            if e.src ~= "vendor" then
              r.onClick = function() if RG.AHSearchItem then RG.AHSearchItem(e.id) end end
              tips[#tips + 1] = (ahOpen and "Click: search the Auction House for it." or "At the Auction House, click to search for it.")
            else
              tips[#tips + 1] = "Sold by profession supply vendors: at one, the \"Buy profession materials\" button buys what's missing (only when you click it)."
            end
            r.tip = table.concat(tips, "\n")
          end
        end
      else
        line(nil, GREY .. "Materials: " .. (st.mats or "see the guide") .. "|r", "Open your " .. sel .. " window once and Waypath+ reads the exact recipe from it.", "", "", P.icon, nil, nil, true)
      end
    elseif st.gather then
      head("Now: " .. st.gather .. (st.also and (" and " .. st.also) or "") .. "  ·  skill " .. st.from .. "-" .. st.to)
      local zonesOf = (sel == "Mining" and RG.ORE_ZONES) or RG.HERB_ZONES or {}
      line(nil, "|cffffffff" .. (sel == "Mining" and "Mine " or "Pick ") .. st.gather .. "|r", (zonesOf[st.gather] or "") .. (sel == "Herbalism" and (GREY .. "  ·  needs character level " .. math.max(1, math.floor(st.from / 5)) .. "|r") or ""), GOLD .. (st.to - rank) .. " points|r", GREY .. "to skill " .. st.to .. "|r", P.icon, "gold")
    elseif st.fish then
      head("Now: fishing  ·  skill " .. st.from .. "-" .. st.to)
      line(nil, "|cffffffffFish in " .. st.fish .. "|r", (st.where or "") .. (st.lvl and (GREY .. "  ·  from character level " .. st.lvl .. "|r") or ""), GOLD .. (st.to - rank) .. " points|r", GREY .. "to skill " .. st.to .. "|r", P.icon, "gold")
    elseif st.skin then
      head("Now: skinning  ·  skill " .. st.from .. "-" .. st.to)
      line(nil, "|cffffffff" .. st.skin .. "|r", (st.where or "") .. GREY .. "  ·  you can skin up to level " .. RG.SkinMaxLevel(rank) .. "|r", GOLD .. (st.to - rank) .. " points|r", "", P.icon, "gold")
    end
    -- where to go
    local places = RG.ProfPlaces(sel, now)
    if #places > 0 then
      head("Where to go")
      for _, pl in ipairs(places) do place(pl) end
    end
    -- what comes next
    if now.next then
      local nx = now.next
      local opts = RG.StepOptions(nx)
      local label = opts[1] or nx.gather or nx.skin or (nx.fish and ("Fish in " .. nx.fish))
      local sub = nx.mats or ""
      if opts[1] then
        local m = RG.MatsFor(opts[1], nx.n or 0)
        if m then
          local parts = {}
          for _, e in ipairs(m) do if not e.via and e.short > 0 then parts[#parts + 1] = e.short .. " " .. e.name end end
          sub = #parts > 0 and ("Still to get: " .. table.concat(parts, ", ")) or (GREEN .. "You already have the materials|r")
        end
      end
      head("Next")
      line(nil, "|cffffffff" .. label .. (nx.n and (GREY .. "   x" .. nx.n .. "|r") or "") .. "|r" .. GREY .. "  ·  skill " .. nx.from .. "-" .. nx.to .. "|r", sub, "", "", P.icon, nil, nil, true)
    end
  end
  -- the whole route
  head(sel .. " 1-300"); rows[n].tip = "Source: " .. (P.source or "WoW Forever guide")
  if (state.profFullOf or {})[sel] then
    for _, st in ipairs(RG.ProfPlan(P)) do
      local here = now and now.st == st
      local passed = rank >= st.to and not st.train
      local title
      if st.train then title = GOLD .. "Train: " .. st.train .. "|r"
      elseif st.craft then
        title = st.craft .. GREY .. "   x" .. (st.n or "?") .. "|r"
        if not passed and RG.ProfPickOption and RG.HasPrices and RG.HasPrices() then
          local _, _, c = RG.ProfPickOption(st, st.n or 0, sel)
          if c and c > 0 then title = title .. GREY .. "  ~|r" .. RG.Money(c) end
        end
      elseif st.gather then title = st.gather .. (st.also and (GREY .. " and " .. st.also .. "|r") or "")
      elseif st.skin then title = st.skin
      elseif st.fish then title = "Fish in " .. st.fish end
      title = (here and GOLD or (passed and GREY or "|cffffffff")) .. (title or "") .. "|r"
      line(nil, title .. GREY .. "  ·  " .. st.from .. (st.to ~= st.from and ("-" .. st.to) or "") .. "|r", st.mats or st.where or "", here and (GREEN .. "You're here|r") or (passed and (GREY .. "Done|r") or ""), "", P.icon, here and "gold" or nil, nil, true)
    end
  end
  n = n + 1
  state.profFullOf = state.profFullOf or {}
  setStep(getRow(n), "", "Show every step of the " .. sel .. " route", state.profFullOf[sel], function() state.profFullOf[sel] = not state.profFullOf[sel]; RG.RefreshUI() end)
  if P.fishTab then line(nil, "|cffffffffFishing guide|r", "Zones by skill, lures, poles and the derby are on the Fishing tab (/wp fish).", "", "", P.icon, nil, nil, true) end
  if P.supplies then line(nil, GREY .. "Supplies|r", P.supplies, "", "", P.icon, nil, nil, true) end

  -- Mining and Blacksmithing extras
  if sel == "Mining" and known["Mining"] and RG.HasPrices and RG.HasPrices() then   -- (before any AH visit there's nothing to compare)
    head("Smelt or sell")
    local any = false
    for _, sm in ipairs(RG.SMELT) do
      local ore, bar = RG.Price(sm.ore), RG.Price(sm.bar)
      local oreName, barName = RG.ItemInfo(sm.ore), RG.ItemInfo(sm.bar)
      if ore and bar and oreName and barName then
        any = true
        local better = bar > ore
        line(sm.bar, barName, GREY .. "Bar " .. RG.Money(bar) .. "  vs  ore " .. RG.Money(ore) .. "|r", better and (GREEN .. "Smelt it|r") or (GOLD .. "Sell the ore|r"), "", nil, better and "green" or nil)
      end
    end
    if not any then n = n + 1; setStep(getRow(n), "", "Open the Auction House once to compare ore and bar prices here.", false, nil); rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil end
  end
  if known[sel] and (sel == "Blacksmithing" or sel == "Leatherworking" or sel == "Tailoring" or sel == "Engineering") then
    local bs = known[sel]
    local headed = false
    for _, g in ipairs(RG.GUIDE) do
      local needs = (g.prof == sel and g.sk) or (sel == "Blacksmithing" and not g.prof and g.bs)
      if needs and g.id then
        if not headed then head(sel .. " upgrades for you"); headed = true end
        local name, link, quality = itemName(g.id)
        local can = bs and bs.rank >= needs
        local d = link and RG.GuideDelta(g)
        local own = RG.OwnState(g.id)
        local right = own == "equipped" and (GREEN .. "Equipped|r") or (can and (GREEN .. "You can make this|r") or (GREY .. "Needs " .. needs .. "|r"))
        local right2 = (g.lvl > lvl and (GREY .. "Wear at " .. g.lvl .. "|r")) or (d and d > 0.5 and (GREEN .. "Upgrade +" .. string.format("%.0f", d) .. "|r")) or ""
        line(g.id, name .. GREY .. "   " .. g.slot .. "  ·  lvl " .. g.lvl .. "|r", g.src .. ((g.zone and g.zone ~= "") and (GREY .. "  ·  " .. g.zone .. "|r") or ""), right, right2, nil, can and not own and "green" or nil, quality)
      end
    end
  end
  -- material prices for this profession
  local ids = P.mats or {}
  if #ids > 0 and k then
    -- only what has a price or is in your bags; the rest is one line (it would only say "no price yet")
    local rest = 0
    local headed = false
    for _, id in ipairs(ids) do
      local cnt = RG.MatCount and RG.MatCount(id) or 0
      if (RG.Price and RG.Price(id)) or cnt > 0 then
        if not headed then head("Material prices"); headed = true end
        local nm2, _, quality = itemName(id)
        line(id, nm2, cnt > 0 and ("You have " .. cnt) or "", "", RG.PriceText(id) or "", nil, nil, quality, true)
      else rest = rest + 1 end
    end
    if rest > 0 and not (RG.HasPrices and RG.HasPrices()) then
      if not headed then head("Material prices") end
      n = n + 1; setStep(getRow(n), "", GREY .. "Open the Auction House once to see what " .. sel .. "'s " .. rest .. " materials cost.|r", false, nil)
      rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
    end
  end
  campBlock(sel)
  end -- body

  local shownMain, shownSide
  for _, name in ipairs(mine) do
    local side = RG.PROFESSIONS[name].kind == "secondary"
    if side and not shownSide then shownSide = true; head("Side professions  ·  no slot needed") end
    if not side and not shownMain and mains > 0 then shownMain = true; head("Main professions") end
    body(name)
  end
  if browsing then head("Reading: " .. browsing); body(browsing) end

  -- the most profitable things you can make right now (recipes your profession windows showed, at today's prices)
  if RG.ProfitCrafts and RG.HasPrices and RG.HasPrices() then
    local any = false
    for _, name in ipairs(mine) do
      local list, total = RG.ProfitCrafts(name, 5)
      if list and #list > 0 then
        if not any then head("Most profitable crafts you know"); any = true end
        for _, c in ipairs(list) do
          local nm, _, quality = RG.ItemInfo(c.item)
          local r = line(c.item, (nm or c.name) .. GREY .. "   " .. name .. "|r",
            GREY .. "Materials |r" .. RG.Money(math.floor(c.cost + 0.5)) .. GREY .. "  ·  sells for |r" .. RG.Money(math.floor(c.sell + 0.5)) .. GREY .. " (" .. c.where .. ")|r",
            GREEN .. "+" .. RG.Money(math.floor(c.profit + 0.5)) .. "|r", "", nil, nil, quality, true)
          r.tip = "Profit per craft at your last Auction House prices (after the 5% cut), or what a vendor pays if that's more. Out of " .. total .. " " .. name .. " recipes with prices for every material."
        end
      end
    end
  end

  -- every other profession's route
  head("Other professions")
  for _, name in ipairs(PROF_ORDER) do
    local isMine = false
    for _, m in ipairs(mine) do if m == name then isMine = true end end
    local P2 = RG.PROFESSIONS[name]
    if P2 and not isMine then
      local steps = 0
      for _, st in ipairs(RG.ProfPlan(P2)) do if not st.train then steps = steps + 1 end end
      local r = line(nil, (name == browsing and GOLD or "|cffffffff") .. name .. "|r", steps .. " steps from 1 to 300" .. GREY .. "  ·  " .. (P2.kind == "gather" and "gathering" or (P2.kind or "")) .. "|r", name == browsing and (GREEN .. "Open|r") or "", "", P2.icon, name == browsing and "gold" or nil, nil, true)
      r.onClick = function() state.profSel = name; state.profFullOf = state.profFullOf or {}; state.profFullOf[name] = true; RG.RefreshUINow() end
    end
  end
  return n
end

-- The current objective as a row (shared by the Route and Quest plan tabs).
local ACT_ICON = { turnin = "Interface\\GossipFrame\\ActiveQuestIcon", pickup = "Interface\\GossipFrame\\AvailableQuestIcon",
  doing = "Interface\\Icons\\INV_Sword_27", goal = "Interface\\Icons\\INV_Misc_Map_01", route = "Interface\\Icons\\INV_Misc_Map_01", dungeon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01" }
-- The Route tab's three views, named as the tracker names what it follows: the ordered guide (the route in order, zone
-- by zone), zone quests (every zone of the route; the one you pick shows its steps) and my quest log (the trip for the
-- quests you have: what was the Quest plan tab). state.routeView: nil (the guide), "zone" or "log".
local function routeViewChips(n)
  local view = state.routeView or "guide"
  local function go(v)
    return function()
      state.routeView = v ~= "guide" and v or nil
      state.planSel, state.zoneSel, state.search = nil, nil, ""
      if frame.search then frame.search:SetText("") end
      if scroll then scroll:SetVerticalScroll(0) end
      RG.RefreshUINow()
    end
  end
  n = n + 1
  RG.UIChips(getRow(n), {
    { "Ordered Guide", on = view == "guide", fn = go("guide"), tip = "The route in order, zone by zone, with every step." },
    { "Zone Quests", on = view == "zone", fn = go("zone"), tip = "Every zone of the route: pick one for its steps." },
    { "My Quest Log", on = view == "log", fn = go("log"), tip = "The best order for the quests in your log, with what each one needs." },
  })
  return n
end
-- Journey > Route > Zone Quests, on a zone (the search for everything, a link)
function RG.ShowRouteZone(zone)
  state.routeView, state.zoneSel, state.search = "zone", zone, ""
  RG.ShowTab("route")
  if frame and frame.search then frame.search:SetText("") end
  if scroll then scroll:SetVerticalScroll(0) end
  RG.RefreshUINow()
end
local function nowRow(n, withReqs)
  local obj = RG.Objective and RG.Objective()
  if not obj then return n, nil end
  -- (the strip over the page says where you're heading, with its buttons: the row is for a window too small for it)
  if not state.heroOn then
  n = n + 1
  local r = getRow(n)
  local more = (obj.count and obj.count > 1) and (GREY .. "  ·  stop " .. (obj.index or 1) .. " of " .. obj.count .. "|r") or ""
  setItem(r, nil, nil, "|cffffffff" .. obj.text .. "|r", (obj.why or "") .. more, obj.tag and (obj.tagColor .. obj.tag .. "|r") or "", obj.dist and RG.FormatYards(math.floor(obj.dist)) or "", "gold")
  r.icon:SetTexture(ACT_ICON[obj.act or obj.kind] or ACT_ICON.route)
  local wp = obj.wp
  r.onClick = function() if wp then RG.Follow(wp) end end
  r.onDoubleClick = RG.ArrowFn(wp)
  r.onRightClick = (obj.stop and obj.count and obj.count > 1) and function() RG.SkipStop(obj.stop); RG.SyncObjective(RG.Objective(true)); RG.RefreshUI(); RG.RefreshTracker() end or nil
  r.tip = (obj.tag and (obj.tagColor .. obj.tag .. "|r: " .. (obj.tagNote or "") .. "\n\n") or "") .. "Click for the map pin and arrow. Double-click turns the arrow on or off." .. (r.onRightClick and " Right-click skips this stop." or "")
  end
  if withReqs then
    -- What the stop you're on needs before it can be done (the strip over the page names the stop): each line is
    -- ticked once it's met. They only tell: there is nothing to click.
    local labelled = false
    for _, rq in ipairs(obj.reqs or {}) do
      if rq.ok ~= nil or rq.kind == "obj" then
        if not labelled then labelled = true; n = n + 1; setHeader(getRow(n), "This stop needs") end
        n = n + 1
        local sr = getRow(n)
        setItem(sr, nil, nil, (rq.ok and GREY or "|cffffffff") .. rq.text .. "|r", "", "", "", nil, nil, true)
        sr.icon:SetTexture("Interface\\AddOns\\Waypath\\Media\\" .. (rq.ok and "Disc" or "Ring")); sr.icon:SetTexCoord(0, 1, 0, 1)
        sr.icon:SetVertexColor(rq.ok and T.gold[1] or 0.5, rq.ok and T.gold[2] or 0.5, rq.ok and T.gold[3] or 0.5, 1)
        sr.hl:Hide()
        sr.tip = rq.ok and "Done." or "Still to do, before this stop can be finished."
      end
    end
  end
  return n, obj
end

local function renderRoute()
  local lvl = UnitLevel("player")
  local mining = RG.Skill("Mining") or 0
  local n = 0
  -- (at 60 this is the level 60 page, until the zones are asked for: Endgame.lua)
  local home = RG.EndgameHome and RG.EndgameHome() or false
  state.homeShown = home
  local zoneView = state.routeView == "zone"
  if zoneView then home = false; state.homeShown = false end
  if (state.search or "") == "" then n = routeViewChips(n); n = nowRow(n) end
  -- reminders (bags, hearth, trainer, repairs...): they left the tracker and live here now
  state.scRem = nil
  if (state.search or "") == "" and RG.Reminders then
    local okR, rem = pcall(RG.Reminders)
    if okR and type(rem) == "table" and #rem > 0 then
      for i, rr in ipairs(rem) do rr.i = i end
      table.sort(rem, function(a, b) local pa, pb = a[3] or 3, b[3] or 3; if pa ~= pb then return pa < pb end return a.i < b.i end)
      state.scRem = rem   -- (with the panel on the right showing, they're listed there instead)
    end
    if okR and type(rem) == "table" and #rem > 0 and not state.showOn and not zoneView then
      n = n + 1; setHeader(getRow(n), "Reminders")
      for i = 1, math.min(4, #rem) do
        local rr = rem[i]
        n = n + 1
        setItem(getRow(n), nil, nil, rr[1], "", "", "", (rr[3] or 3) <= 1 and "gold" or nil, nil, true)
        local rw = getRow(n)
        rw.icon:SetTexture("Interface\\AddOns\\Waypath\\Media\\Icons\\Bell"); rw.icon:SetTexCoord(0, 1, 0, 1); rw.icon:SetVertexColor(T.gold[1], T.gold[2], T.gold[3], 0.95)
        rw.iconBorder:SetColorTexture(0, 0, 0, 0)
        getRow(n).onClick = rr[2]
        if rr[4] and RG.ArrowTo then local wp = rr[4]; getRow(n).onClick = function() if rr[2] then rr[2]() end; RG.ArrowTo(wp) end end
      end
    end
  end
  if home then state.scZone = nil; return RG.Pages.home(n) end
  if lvl >= 60 and (state.search or "") == "" and RG.Pages and RG.Pages.home and not zoneView then
    n = n + 1
    local r = getRow(n)
    setStep(r, "", GOLD .. "Back to the level 60 page|r", false, function() state.fullRoute = nil; scroll:SetVerticalScroll(0); RG.RefreshUI() end)
    r.iconBorder:Hide(); r.icon:Hide(); r.tip = nil
  end
  -- the step-by-step route switched off (an old setting): the zones for your level still show
  local routeOn = RG.Opt("routeGuide")
  if not routeOn and (state.search or "") == "" and not zoneView then
    n = n + 1
    setItem(getRow(n), nil, nil, "Leveling route off", "Your quests, the tracker and the arrow work as usual, and the zones for your level are below.", "", GOLD .. "Turn it on|r")
    local wr = getRow(n)
    wr.icon:SetTexture(134269); wr.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    wr.onClick = function() if RG.SetRouteMode then RG.SetRouteMode("guide", true) else RG.db.routeGuide = true end; RG.Print("Leveling route on: the tracker follows the ordered guide."); RG.RefreshUI() end
    wr.tip = "Click to turn on the leveling route: the steps here, the tracker follows the ordered guide, and the arrow follows the next step."
  end
  local KIND = { zone = GREY .. "Questing|r", dungeon = "|cffA58BD8Dungeon|r", pala = GOLD .. "Paladin|r", travel = "|cff6FA8DCTravel|r" }
  local ICON = { zone = 134269, dungeon = 136058, pala = 135920, travel = "Interface\\Icons\\Ability_Mount_Wyvern_01" }
  RG.db.stepsDone = RG.db.stepsDone or {}
  state.showDone = state.showDone or {}
  local list = {}
  for i, r in ipairs(RG.ROUTE) do list[i] = r end
  for _, t in ipairs(RG.TRAVEL or {}) do list[#list + 1] = { from = t.lvl, to = t.lvl, kind = "travel", zone = "Travel", hub = "", notes = t.text, fp = t.fp, travel = true } end
  local ORDER = { pala = 0, travel = 1, zone = 2, dungeon = 3 }
  table.sort(list, function(a, b) if a.from ~= b.from then return a.from < b.from end return (ORDER[a.kind] or 9) < (ORDER[b.kind] or 9) end)

  -- work out each entry: its steps, which are done, and where it belongs (now / next / later / done)
  local entries = {}
  state.scZone = nil
  for _, r in ipairs(list) do
    local e = { r = r, key = r.zone .. "|" .. r.from }
    e.steps = RG.STEPS and RG.STEPS[e.key]
    -- a new zone whose quests aren't in WoW Forever's data yet has an empty step list: that's "steps coming", not "done"
    if e.steps and #e.steps == 0 then e.steps, e.pending = nil, true end
    e.past = lvl > r.to
    e.dq = r.kind == "dungeon" and RG.DUNGEON_QUESTS[r.zone]
    e.dqDone = e.dq and RG.DungeonQuestsDone and RG.DungeonQuestsDone(e.dq)
    e.auto, e.doneN = {}, 0
    if e.steps then
      for i, text in ipairs(e.steps) do
        local ok, why
        if RG.StepAuto then ok, why = RG.StepAuto(r, text) end
        if not ok and e.dqDone then ok, why = true, "all of this dungeon's quests are turned in" end
        if ok then e.auto[i] = why end
        if ok or RG.db.stepsDone[e.key .. "#" .. i] or e.past then e.doneN = e.doneN + 1 end
      end
    end
    if r.kind == "travel" then
      local k = r.fp and RG.KnowsFP(r.fp)
      e.done = (k == true) or lvl > r.from + 2
    elseif e.dq then
      e.done = e.dqDone or e.past
    elseif e.steps then
      e.done = e.doneN >= #e.steps
    else
      e.done = e.past
    end
    if e.done then e.where = "done"
    elseif lvl >= r.from and lvl <= r.to then e.where = "now"
    elseif r.from <= lvl + 5 then e.where = "next"
    else e.where = "later" end
    -- a dungeon you're collecting quests for counts as "now"
    if e.dq and not e.done and lvl >= e.dq.prep and lvl <= r.to then e.where = "now" end
    entries[#entries + 1] = e
  end

  -- one route entry: a card, then (when open) its unfinished steps, dungeon quests, camp and bank-alt items
  local function card(e, openDefault)
    local r = e.r
    local now = e.where == "now"
    n = n + 1
    local row = getRow(n)
    local col = e.done and GREY or (now and GOLD or "|cffffffff")
    local gather = not e.done and RG.GatherHere and RG.GatherHere(r.zone)
    -- The line under the name is a few words at most (a travel tip is nothing but its sentence). What used to be a
    -- paragraph here (the zone's notes, what to gather, the flight paths, dungeon advice) is in the row's tooltip.
    local sub = r.kind == "travel" and (r.notes or "") or ""
    local about = {}
    if r.kind ~= "travel" and r.notes and r.notes ~= "" then about[#about + 1] = r.notes end
    if gather then about[#about + 1] = gather end
    local range = r.from == r.to and ("Level " .. r.from) or ("Levels " .. r.from .. "-" .. r.to)
    -- "You are here" only where you are; the entry the tracker follows says "Now", the others at your level just their range
    local hereZone = RG.ZoneName() == r.zone
    local status = e.done and (GREEN .. "Done|r") or (now and ((hereZone and (GREEN .. "You are here|r")) or (e.focus and (GOLD .. "Now|r")) or (GREY .. range .. "|r")) or (GREY .. range .. "|r"))
    if r.fp and not e.done then
      local k = RG.KnowsFP(r.fp)
      if k == false and lvl >= r.from - 1 then status = GOLD .. "Grab the " .. r.fp .. " flight path|r" end
    elseif r.kind == "zone" and not e.done and RG.ZoneFlights and lvl >= r.from - 1 then
      -- no flight path written on the entry: name the zone's own flight paths you don't have yet
      local missing = {}
      for _, node in ipairs(RG.ZoneFlights(r.zone)) do if RG.KnowsFP(node) == false then missing[#missing + 1] = node end end
      if #missing == 1 then status = GOLD .. "Grab the " .. missing[1] .. " flight path|r"
      elseif #missing > 1 then status = GOLD .. "Grab " .. #missing .. " flight paths|r"; about[#about + 1] = "Flight paths here: " .. table.concat(missing, ", ") end
    end
    if e.dq then
      if e.dqDone then status = GREEN .. "Quests done|r"
      elseif lvl >= e.dq.prep and lvl < e.dq.go then status = GOLD .. "Collect quests now|r"
      elseif lvl >= e.dq.go and lvl <= r.to then status = GREEN .. "Go now|r" end
      sub = "Head over at level " .. e.dq.go
      if e.dq.note and e.dq.note ~= "" then about[1] = e.dq.note end
    end
    if r.kind == "dungeon" and not e.done and (now or e.where == "next") and RG.DUNGEON_XP_TIP then about[#about + 1] = RG.DUNGEON_XP_TIP end
    local titleText = r.kind == "travel" and ("|cff6FA8DC" .. "Travel" .. "|r" .. GREY .. "   level " .. r.from .. "|r") or (col .. r.zone .. "|r" .. GREY .. (r.kind == "pala" and "" or ("   " .. r.hub)) .. "|r")
    local open = routeOn and e.steps and not e.done and ((state.open[e.key] == nil and openDefault) or state.open[e.key] == true)
    local left = e.steps and (#e.steps - e.doneN) or 0
    local meta = (KIND[r.kind] or "") .. ((routeOn and e.steps) and (GREY .. "   ·   " .. (e.done and ("all " .. #e.steps .. " done") or (left .. " to do")) .. "|r") or "")
    if routeOn and e.pending and not e.done then
      meta = (KIND[r.kind] or "") .. GOLD .. "   ·   steps coming|r"
      if now then about[#about + 1] = "Until the steps arrive, take the quests you find here: the tracker follows them." end
    end
    local accent = e.done and nil or (now and "gold" or (r.kind == "pala" and "gold" or (r.kind == "dungeon" and "purple" or (r.kind == "travel" and "blue" or nil))))
    if state.hero and r.kind ~= "travel" and r.kind ~= "pala" and (r.hub or "") ~= "" then
      titleText = col .. r.zone .. "|r"
      sub = "|cffd2c6ac" .. r.hub .. "|r" .. (sub ~= "" and ("\n" .. sub) or "")
    end
    setItem(row, nil, nil, titleText, e.done and "" or sub, status, meta, accent, nil, e.done)
    if routeOn and e.steps and not e.done then row.onClick = function() state.open[e.key] = not open; RG.RefreshUI() end end
    if routeOn and e.steps and not e.done then row.tip = open and "Click to fold the steps." or "Click to open the steps." end
    local ew = RG.WAYPOINTS and (RG.WAYPOINTS.dungeons[r.zone] or (RG.StepWaypoint and RG.StepWaypoint(r, 1)))
    if ew then row.onRightClick = function() RG.PinWaypoint(ew) end; row.tip = (type(row.tip) == "string" and (row.tip .. "\n") or "") .. "Right-click: show " .. ew[4] .. " on the map." end
    if #about > 0 and not e.done then
      row.tip = "|cffffffff" .. (r.kind == "travel" and "Travel" or r.zone) .. "|r\n" .. GREY .. table.concat(about, "\n\n") .. "|r" .. (type(row.tip) == "string" and ("\n\n" .. GOLD .. row.tip .. "|r") or "")
    end
    row.icon:SetTexture(ICON[r.kind] or 134269)
    if e.done then return end
    -- how to get there from where you are
    if open and r.kind ~= "pala" and r.kind ~= "travel" and RG.TravelPlan and RG.Opt("travelTips") then
      local legs, to = RG.TravelPlan(r.zone)
      if legs and #legs > 0 then
        local parts = {}
        for i, l in ipairs(legs) do parts[#parts + 1] = (l.how == "tip" and GREY or "|cffffffff") .. i .. ". " .. l.text .. "|r" end
        n = n + 1
        setItem(getRow(n), nil, nil, GOLD .. "Getting to " .. to .. "|r", table.concat(parts, GREY .. "   |r"), "", "", "blue", nil, true)
        rows[n].icon:SetTexture("Interface\\Icons\\Ability_Mount_Wyvern_01")
      end
    end
    -- unfinished steps (finished ones hidden behind a "show" line)
    if open then
      local showAll = state.showDone[e.key]
      local num = 0
      -- step pager: one unfinished step at a time (click: next, right-click: back)
      state.pager = state.pager or {}
      local total = 0
      for i = 1, #e.steps do if not (e.auto[i] or RG.db.stepsDone[e.key .. "#" .. i] or e.past) then total = total + 1 end end
      local page = state.pager[e.key]
      if page then page = math.max(1, math.min(page, math.max(total, 1))); state.pager[e.key] = page end
      local pk = e.key
      if total > 1 and page then
        n = n + 1
        do
          setItem(getRow(n), nil, nil, GOLD .. "Step " .. page .. " of " .. total .. "|r", "Click for the next step, right-click for the previous one.", GOLD .. "Next|r", GREY .. "Show all|r", nil, nil, true)
          rows[n].onClick = function() state.pager[pk] = page % total + 1; RG.RefreshUI() end
          rows[n].onRightClick = function() state.pager[pk] = (page - 2) % total + 1; RG.RefreshUI() end
          rows[n].onDoubleClick = function() state.pager[pk] = nil; RG.RefreshUI() end
          rows[n].tip = "Click: next step. Right-click: previous step. Double-click: show every step again."
        end
        rows[n].icon:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
      end
      local seen = 0
      local nextI = (not e.done and not e.past and RG.NextStep) and RG.NextStep(r) or nil
      for i, text in ipairs(e.steps) do
        local sk = e.key .. "#" .. i
        local auto = e.auto[i]
        local isDone = auto or RG.db.stepsDone[sk] or e.past
        if not isDone then seen = seen + 1 end
        if (not isDone or showAll) and (not page or (not isDone and seen == page)) then
          num = num + 1
          n = n + 1
          local wp = RG.StepWaypoint and RG.StepWaypoint(r, i)
          local srow = getRow(n)
          -- generated steps: a short title here, the quests one per row below
          local ql, qd, qt, place, levels
          -- (Zone Quests goes for every quest: the Ordered Guide's waits aren't its own, whatever the tracker follows)
          if RG.StepQuestLines then ql, qd, qt, place, levels = RG.StepQuestLines(r, i, nil, state.routeView == "zone") end
          local shown = text
          if ql and place then shown = place .. (levels and (" (" .. levels .. ")") or "") .. GREY .. "  ·  " .. qd .. "/" .. qt .. " quests done|r" end
          if i == nextI and not isDone then shown = GOLD .. "Next:|r " .. shown end
          setStep(srow, i, (wp and RG.PIN or "") .. shown, isDone, function()
            -- steps tick themselves from your quest log; a hand tick needs Shift so a stray click can't skip a step
            if RG.db.stepsDone[sk] then RG.db.stepsDone[sk] = nil; RG.RefreshUI(); if RG.RefreshTracker then RG.RefreshTracker() end
            elseif IsShiftKeyDown and IsShiftKeyDown() then
              if RG.TickStep then RG.TickStep(sk, text) else RG.db.stepsDone[sk] = true; RG.RefreshUI() end
            end
          end, auto or (e.past and not RG.db.stepsDone[sk] and "you've outleveled this part of the route" or nil))
          if wp then
            srow.onRightClick = function() RG.PinWaypoint(wp) end
            srow.tip = (srow.tip or "") .. "\n|cffffd100Right-click: show " .. wp[4] .. " on the map and follow the arrow|r"
          end
          -- quests this step names that are in your log: click to open them
          if not isDone and ql then
            local VERB = { turnin = GREEN .. "Hand in|r ", pickup = "|cffffd100Pick up|r ", doing = "|cffffffffDo|r ", later = GREY .. "Later:|r " }
            -- quests that open later in a chain share one grey line (hover it for why each is waiting)
            local laters, laterTip = {}, {}
            for _, l in ipairs(ql) do if l.act == "later" then laters[#laters + 1] = l.name; laterTip[#laterTip + 1] = l.name .. ": opens " .. tostring(l.npc) end end
            for _, l in ipairs(ql) do if l.act ~= "later" then
              n = n + 1
              local qr = getRow(n)
              local sub
              if l.act == "turnin" then sub = GREEN .. "Done: take it to " .. (l.npc or "the quest giver") .. "|r"
              elseif l.act == "pickup" and l.npc and l.npc == place then sub = ""   -- (the step above already names the giver)
              elseif l.act == "pickup" then sub = GREY .. (l.how or (l.npc and ("Get it from " .. l.npc)) or "Starts from an item or object") .. "|r"
              elseif l.act == "doing" then sub = GREY .. "In your quest log" .. (l.prog and (": " .. l.prog) or "") .. "|r"
              else sub = GREY .. "Opens " .. l.npc .. "|r" end
              setItem(qr, nil, nil, VERB[l.act] .. RG.LevelTag(l.level) .. (l.act == "later" and GREY or "|cffffffff") .. l.name .. "|r", sub, nil, "", nil, nil, true)
              qr.icon:SetTexture(136797)
              local lw = l.wp
              qr.onClick = function() if l.act == "doing" then RG.OpenQuest(l.name, l.id) elseif lw then RG.PinWaypoint(lw) end end
              qr.onRightClick = lw and function() RG.PinWaypoint(lw) end or nil
              qr.onDoubleClick = lw and RG.ArrowFn(lw) or nil
              qr.tip = (l.act == "doing" and "Click to open it in your quest log." or (lw and ("Click: show " .. lw[4] .. " on the map\nDouble-click: arrow on / off") or "")) 
            end end
            if #laters > 0 then
              local seenL, uniq = {}, {}
              for _, nm in ipairs(laters) do if not seenL[nm] then seenL[nm] = true; uniq[#uniq + 1] = nm end end
              n = n + 1
              setStep(getRow(n), "", GREY .. "Later here: " .. table.concat(uniq, ", ") .. "|r", false, nil)
              rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = table.concat(laterTip, "\n")
            end
          elseif not isDone then
            for _, q in ipairs(RG.QuestsInText and RG.QuestsInText(text) or {}) do
              n = n + 1
              local qr = getRow(n)
              setItem(qr, nil, nil, RG.LevelTag(q.level or RG.QuestLevel(q.title)) .. "|cffffd100" .. q.title .. "|r", GREY .. "Click to open it in your quest log|r",
                q.complete and (GREEN .. "Ready to turn in|r") or (GOLD .. "In your log|r"), "", nil, nil, true)
              qr.icon:SetTexture(136797)
              qr.onClick = function() RG.OpenQuest(q.title, q.id) end
              qr.tip = "Click to open " .. q.title .. " in your quest log."
            end
          end
        end
      end
      -- paging: one unfinished step at a time
      if total > 1 and not page then
        n = n + 1
        setStep(getRow(n), "", GREY .. "Show one step at a time|r", false, function() state.pager[pk] = 1; RG.RefreshUI() end)
        rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = "Pages through the " .. total .. " steps left here, one at a time."
      end
      if e.doneN > 0 then
        n = n + 1
        local tr = getRow(n)
        setStep(tr, "", GREY .. (showAll and ("Hide the " .. e.doneN .. " finished step" .. (e.doneN > 1 and "s" or "")) or ("+ " .. e.doneN .. " finished step" .. (e.doneN > 1 and "s" or "") .. " hidden  ·  click to show")) .. "|r", false, function() state.showDone[e.key] = not showAll; RG.RefreshUI() end)
        tr.iconBorder:Hide(); tr.icon:Hide(); tr.tip = nil
      end
    end
    -- dungeon quests still to do
    if e.dq and lvl >= e.dq.prep - 4 then
      for _, q in ipairs(e.dq.quests) do
        local qs = RG.QuestState and RG.QuestState((q[1]:gsub("%s*%(.-%)$", "")))
        if qs ~= "done" then
          n = n + 1
          local qr = getRow(n)
          local pill = qs == "ready" and (GREEN .. "Ready to turn in|r") or (qs == "log" and (GOLD .. "In your log|r") or (GREY .. "Pick up|r"))
          local gw = q.wp or (RG.WAYPOINTS and RG.WAYPOINTS.givers[q[2]])
          setItem(qr, nil, nil, RG.LevelTag(RG.QuestLevel(q[1])) .. "|cffffd100" .. q[1] .. "|r", (gw and RG.PIN or "") .. q[2] .. GREY .. "  ·  " .. q[3] .. "|r", pill, "", nil, nil, true)
          qr.icon:SetTexture(136797)
          local title = q[1]
          if qs == "log" or qs == "ready" then
            qr.onClick = function() RG.OpenQuest(title) end
            qr.tip = "Click to open it in your quest log." .. (gw and ("\nRight-click: show " .. q[2] .. " on the map.") or "")
            if gw then qr.onRightClick = function() RG.PinWaypoint(gw) end end
          elseif gw then qr.onClick = function() RG.PinWaypoint(gw) end; qr.onRightClick = qr.onClick; qr.tip = "Click to show " .. q[2] .. " on the map." end
        end
      end
    end
    -- the dungeon's best drops for you
    if e.dq and lvl >= e.dq.prep - 4 and RG.DungeonDrops then
      for _, dd in ipairs(RG.DungeonDrops(r.zone, 3)) do
        n = n + 1
        local name, link2, quality = itemName(dd.g.id)
        setItem(getRow(n), dd.g.id, link2, name .. GREY .. "   " .. (GUIDE_SLOT_LABEL[dd.g.slot] or dd.g.slot) .. "|r", GREY .. "Drops from " .. dd.g.src .. "|r",
          GREEN .. string.format("+%.0f", dd.d) .. "|r", dd.g.lvl > lvl and (GREY .. "level " .. dd.g.lvl .. "|r") or "", nil, quality, true)
      end
    end
    -- camping / fishing / cooking and bank-alt items for the zone you're in
    if now and RG.CampForEntry then
      for _, cs in ipairs(RG.CampForEntry(r)) do
        if not RG.CampPlanDone(cs) then
          n = n + 1
          local cr = getRow(n)
          setItem(cr, nil, nil, "|cffffffff" .. cs.text .. "|r", "", GOLD .. "Camp · fish · cook|r", "", nil, nil, true)
          cr.icon:SetTexture("Interface\\Icons\\Spell_Fire_Fire")
          cr.onClick = function() RG.ShowTab("camp") end
          local cw = RG.CampWaypoint and RG.CampWaypoint(cs)
          if cw then cr.onRightClick = function() RG.PinWaypoint(cw) end; cr.tip = "Click for the Camp tab. Right-click: show " .. cw[4] .. " on the map." end
        end
      end
    end
    if now and RG.MailForEntry then
      for _, m in ipairs(RG.MailForEntry(r)) do
        if not m.done then
          n = n + 1
          local mr = getRow(n)
          local have = m.missing == 0 and (GREEN .. "Have it|r") or (m.selfMade and (GREEN .. "You can make it|r") or (GOLD .. "Bank alt: mail it|r"))
          local what = m.q.any and (m.missing .. " of " .. #m.items .. " pages missing") or (m.items[1].count .. "x " .. m.items[1].name)
          setItem(mr, not m.q.any and m.items[1].id or nil, nil, "|cffffd100" .. m.q.quest .. "|r" .. GREY .. "   level " .. m.q.lvl .. "|r", what .. GREY .. "  ·  " .. m.q.giver .. "|r", have, m.q.any and "" or (RG.PriceText(m.items[1].id) or ""), m.missing == 0 and "green" or nil, nil, true)
          mr.icon:SetTexture("Interface\\Icons\\INV_Letter_15")
          local mq = m.q.quest
          local inLog = RG.InLog and RG.InLog(mq)
          mr.onClick = function() if not (inLog and RG.OpenQuest(mq)) then RG.ShowTab("mail") end end
          local mw = RG.WaypointForText and RG.WaypointForText(m.q.giver)
          mr.tip = (inLog and "Click to open it in your quest log." or "Click for the Bank alt tab.") .. (mw and (" Right-click: show " .. mw[4] .. " on the map.") or "")
          if mw then mr.onRightClick = function() RG.PinWaypoint(mw) end end
        end
      end
    end
  end

  -- a foldable section header
  local function section(label, key, count, defaultOpen)
    n = n + 1
    local r = getRow(n)
    local isOpen = state[key]
    if isOpen == nil then isOpen = defaultOpen end
    setHeader(r, label .. (count and (GREY .. "   " .. count .. "|r") or ""))
    r.onClick = function() state[key] = not isOpen; RG.RefreshUI() end
    r.tip = isOpen and "Click to fold this section." or "Click to show this section."
    return isOpen
  end
  local function count(where) local c = 0; for _, e in ipairs(entries) do if e.where == where then c = c + 1 end end; return c end

  -- nothing at your exact level (a new character that ticked its starting zone, say): the next zone is "Now"
  if count("now") == 0 then
    for _, e in ipairs(entries) do if e.where == "next" then e.where = "now"; e.upNext = true; break end end
  end
  -- the entry the tracker follows: first under Now, open, and what the panel shows
  local cur = RG.CurrentRouteEntry and RG.CurrentRouteEntry()
  local focus
  for _, e in ipairs(entries) do if e.where == "now" and cur and e.r == cur then focus = e end end
  if not focus then for _, e in ipairs(entries) do if e.where == "now" and not e.pending and e.r.kind ~= "travel" then focus = e; break end end end

  -- Zone Quests: every zone of the route as a card (UIPages.lua); the one you pick shows its steps here, with a
  -- line that goes back to the cards
  if zoneView then
    local mine = {}
    for _, e in ipairs(entries) do if state.zoneSel and e.r.kind == "zone" and e.r.zone == state.zoneSel then mine[#mine + 1] = e end end
    if #mine == 0 then
      state.zoneSel, state.scZone = nil, focus
      return RG.Pages and RG.Pages.zones(n, entries, function(zone) state.zoneSel = zone; if scroll then scroll:SetVerticalScroll(0) end; RG.RefreshUINow() end) or n
    end
    n = n + 1
    RG.UIChips(getRow(n), { { "All Zones", fn = function() state.zoneSel = nil; if scroll then scroll:SetVerticalScroll(0) end; RG.RefreshUINow() end, tip = "Back to every zone." } })
    state.scZone = mine[1]
    for _, e in ipairs(mine) do
      if not e.done and state.scZone.done then state.scZone = e end
      state.hero = true; card(e, true); state.hero = nil
    end
    return n
  end

  -- search box: every entry whose zone, hub, notes or steps mention the words
  local sq = (state.search or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if sq ~= "" then
    local hits = 0
    for _, e in ipairs(entries) do
      local hay = (e.r.zone .. " " .. (e.r.hub or "") .. " " .. (e.r.notes or "")):lower()
      if e.steps then for _, t in ipairs(e.steps) do hay = hay .. " " .. t:lower() end end
      if hay:find(sq, 1, true) then hits = hits + 1; card(e, true) end
    end
    if hits == 0 then n = n + 1; setHeader(getRow(n), "No route entry matches \"" .. state.search .. "\"") end
    return n
  end
  -- Now: always open, steps showing
  local upNext = false
  for _, e in ipairs(entries) do if e.upNext then upNext = true end end
  if section((upNext and "Up next" or "Now") .. "  ·  level " .. lvl, "secNow", nil, true) then
    -- the entry the tracker follows comes first, open; the others at your level stay folded below it
    local any = false
    if focus then focus.focus = true; state.hero = true; card(focus, true); state.hero = nil; any = true end
    state.scZone = focus
    local others = 0
    for _, e in ipairs(entries) do if e.where == "now" and e ~= focus then others = others + 1 end end
    if focus and others > 0 then
      n = n + 1; setStep(getRow(n), "", GREY .. (routeOn and "Also at your level  ·  click one to open its steps|r" or "Also at your level|r"), false, nil)
      rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
    end
    for _, e in ipairs(entries) do if e.where == "now" and e ~= focus then card(e, false); any = true end end
    if not any then
      n = n + 1; setItem(getRow(n), nil, nil, GREEN .. "Everything for your level is done.|r", "Your next zones are under Coming up.", "", "", "green", nil, true)
    end
  end
  -- leveling pace: one line (click for splits)
  if RG.Pace and not (RG.IsAlt and RG.IsAlt()) then
    local cur, last, avg = RG.Pace()
    local eta
    if RG.XPRate then eta = select(2, RG.XPRate()) end
    n = n + 1
    local pr = getRow(n)
    setItem(pr, nil, nil, "|cffffffffLevel " .. lvl .. "|r" .. GREY .. "   " .. RG.FormatDuration(cur) .. " so far" .. (eta and ("  ·  next level in about " .. (RG.FormatETA(eta) or "?")) or "") .. "|r",
      last and (GREY .. "Last level " .. RG.FormatDuration(last) .. "  ·  average of last 5: " .. RG.FormatDuration(avg) .. "|r") or (GREY .. "Times for earlier levels appear after your next level-up|r"),
      state.pace and (GREY .. "hide splits|r") or (GREY .. "show splits|r"), "", nil, nil, true)
    pr.icon:SetTexture("Interface\\Icons\\INV_Misc_PocketWatch_01")
    pr.onClick = function() state.pace = not state.pace; RG.RefreshUI() end
    if state.pace then
      local t = RG.db.levelTime or {}
      local maxT = 1
      for l = math.max(1, lvl - 12), lvl do if t[l] and t[l] > maxT then maxT = t[l] end end
      for l = lvl, math.max(1, lvl - 12), -1 do
        if t[l] then
          n = n + 1
          setBar(getRow(n), "Level " .. l .. (l == lvl and "  (now)" or ""), t[l], maxT, l == lvl and T.gold or T.goldDim, RG.FormatDuration(t[l]))
        end
      end
    end
  end

  -- Coming up: the next 5 levels, closed until you open them
  local nNext = count("next")
  if nNext > 0 and section("Coming up  ·  next 5 levels", "secNext", nNext .. " to do", true) then
    for _, e in ipairs(entries) do if e.where == "next" then card(e, false) end end
  end
  -- Later: the rest of the route, by level bracket
  local nLater = count("later")
  if nLater > 0 and lvl > 10 and section("Later", "secLater", nLater .. " to do", false) then
    local lastBracket
    for _, e in ipairs(entries) do
      if e.where == "later" then
        local r = e.r
        local bracket = r.from >= 60 and "Level 60" or ("Levels " .. (math.floor(r.from / 10) * 10) .. "-" .. (math.floor(r.from / 10) * 10 + 9))
        if bracket ~= lastBracket then
          n = n + 1; setStep(getRow(n), "", GOLD .. bracket .. "|r", false, nil)
          rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
          lastBracket = bracket
        end
        card(e, false)
      end
    end
  end
  -- Done: hidden unless you open it
  local nDone = count("done")
  if nDone > 0 and section("Done", "secDone", nDone .. " finished", false) then
    for i = #entries, 1, -1 do local e = entries[i]; if e.where == "done" then card(e, false) end end
  end
  return n
end

local function renderAH()
  setHeader(getRow(1), "Prices and what to sell")
  local ids = RG.TrackedIDs()
  table.sort(ids, function(a, b)
    local ga, gb = RG.GuideByID[a], RG.GuideByID[b]
    local la, lb = ga and ga.lvl or 99, gb and gb.lvl or 99
    if la ~= lb then return la < lb end
    return a < b
  end)
  local n = 1
  -- scan status
  local st = RG.AHScanState and RG.AHScanState()
  local last = RG.db.lastFullScan
  local mins = last and math.floor((time() - last) / 60)
  n = n + 1
  local has = RG.HasPrices and RG.HasPrices()
  setItem(getRow(n), nil, nil, st and (GOLD .. "Checking prices: " .. st .. "|r") or "|cffffffffPrices|r",
    st and "Search for anything yourself and Waypath+ steps aside right away."
      or (not has and "Open the Auction House once and the prices fill in here."
      or ((mins and ("Last full scan " .. (mins < 60 and (mins .. " min") or (math.floor(mins / 60) .. " h")) .. " ago") or "Prices from your visits") .. GREY .. "  ·  opening the AH updates them|r")),
    st and (GREY .. "click to stop|r") or "", "", st and "gold" or nil, nil, true)
  rows[n].icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
  if st then rows[n].onClick = function() if RG.StopAHScan then RG.StopAHScan() end end end
  local gear, mats = {}, {}
  for _, id in ipairs(ids) do if RG.GuideByID[id] or RG.db.tracked[id] then gear[#gear + 1] = id else mats[#mats + 1] = id end end
  return RG.Pages.ah(n, gear, mats)
end


local GOLD_ICON = {
  ["Auction House"] = "Interface\\Icons\\INV_Misc_Coin_01",
  Mining = "Interface\\Icons\\Trade_Mining",
  Blacksmithing = "Interface\\Icons\\Trade_BlackSmithing",
  Farming = "Interface\\Icons\\INV_Fabric_Linen_01",
  Forever = "Interface\\Icons\\INV_Misc_Note_01",
  Fishing = "Interface\\Icons\\Trade_Fishing",
}
local function renderGold()
  -- what your bags, the gear you can buy and your materials sell for (what was the Sell & prices tab)...
  local n = renderAH()
  local G = RG.GOLD
  -- ...then the tips (the one you click is read in the panel)
  local prof = RG.Professions()
  local tips = RG.GoldTips(state.goldAll)
  state.goldList = tips
  local tipShown
  if state.showOn and state.goldFocus == "tip" then
    for _, t in ipairs(tips) do if t.title == state.goldSel then tipShown = t.title end end
  end
  if not tipShown and state.goldFocus == "tip" then state.goldFocus = nil end
  n = n + 1; setHeader(getRow(n), "Gold tips")
  local order, byCat = {}, {}
  for _, t in ipairs(tips) do
    if not byCat[t.cat] then byCat[t.cat] = {}; order[#order + 1] = t.cat end
    table.insert(byCat[t.cat], t)
  end
  for _, cat in ipairs(order) do
    n = n + 1
    setStep(getRow(n), "", GOLD .. (cat == "Forever" and "New in WoW Forever" or cat) .. "|r", false, nil)
    rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil; rows[n].hl:Hide()
    for _, t in ipairs(byCat[cat]) do
      n = n + 1
      local missing = t.prof and not prof[t.prof]
      local right = missing and (GREY .. "needs " .. t.prof .. "|r") or ((t.from <= 1 and t.to >= 60) and "" or (GREY .. "levels " .. t.from .. "-" .. t.to .. "|r"))
      if state.showOn then
        -- (one line each; the panel reads the one you pick)
        local title = t.title
        setStep(getRow(n), "", (missing and GREY or "|cffffffff") .. title .. "|r" .. (right ~= "" and ("   " .. right) or ""), false, nil)
        rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
        rows[n].inset = 14
        rows[n].onClick = function() state.goldSel, state.goldFocus = title, "tip"; RG.RefreshUI() end
        rows[n].tip = "Click to read it in the panel."
        if tipShown == title then setGlow(rows[n], true) end
      else
        setItem(getRow(n), nil, nil, (missing and GREY or "|cffffffff") .. t.title .. "|r", t.text, right, "", nil)
        rows[n].icon:SetTexture(GOLD_ICON[cat] or (RG.PROFESSIONS[cat] and RG.PROFESSIONS[cat].icon) or "Interface\\Icons\\INV_Misc_Coin_02")
      end
      if t.ids and not missing then
        -- the tip's items, only once the AH has a price for them (otherwise they'd only repeat "no price yet")
        for _, id in ipairs(t.ids) do
          if RG.Price(id) then
            n = n + 1
            local name, link, quality = itemName(id)
            local p = RG.ProfitInfo and RG.ProfitInfo(id)
            local vend = p and p.vendor and p.vendor > 0 and (GREY .. "vendor |r" .. RG.Money(p.vendor)) or ""
            setItem(getRow(n), id, link, name, vend, "", RG.PriceText(id) or "", nil, quality, true)
          end
        end
      end
    end
  end
  n = n + 1
  setStep(getRow(n), "", "Show tips for every level, not just mine", state.goldAll, function() state.goldAll = not state.goldAll; RG.RefreshUI() end)
  n = n + 1; setStep(getRow(n), "", GREY .. "Tips updated " .. G.updated .. "|r", false, nil)
  rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = G.note
  return n
end

-- ---------------------------------------------------------------------------
-- 2nd Spec: pick any spec of your class, its build and tips (Classes/Specs.lua)
-- ---------------------------------------------------------------------------
local function specIcon(r, s) r.icon:SetTexture(s and s.icon or "Interface\\Icons\\INV_Misc_QuestionMark") end
local function dualSpecRows(n, s)
  local lvl = UnitLevel("player")
  local ds = RG.HasDualSpec and RG.HasDualSpec()
  local at = RG.DUAL_SPEC_LEVEL or 40
  n = n + 1
  local dsText = lvl < at and ("Unlocks at level " .. at .. " (" .. (at - lvl) .. " to go). Start saving " .. s.name .. " pieces now: they're listed below.")
    or (ds and ("You have dual spec. Switch at your class trainer, then put on your " .. s.name .. " set.") or "Unlocked! Visit your class trainer in a capital city to learn it.")
  setItem(getRow(n), nil, nil, "|cffF58CBADual spec: " .. s.name .. "|r", dsText, ds and (GREEN .. "Ready|r") or (lvl >= at and (GOLD .. "Go learn it|r") or (GREY .. "Level " .. at .. "|r")), "", "gold")
  specIcon(rows[n], s)
  local _, total = RG.SpecSet()
  if total > 0 then
    n = n + 1
    local wearing = RG.db.wearingHeal
    local main = RG.MainSpec and RG.MainSpec()
    local mainName = main and main.name or "main"
    setItem(getRow(n), nil, nil, wearing and ("|cffffffffPut your " .. mainName .. " gear back on|r") or ("|cffffffffEquip your " .. s.name .. " set|r"),
      wearing and ("Re-equips the " .. mainName .. " gear you wore before the swap.") or ("Puts on the best " .. s.name .. " piece from your bags for each slot and remembers your " .. mainName .. " gear. Also: /wp gear 2, /wp gear 1."),
      GOLD .. "Swap|r", "", "gold")
    if wearing then specIcon(rows[n], main) else specIcon(rows[n], s) end
    rows[n].onClick = function() if RG.SwapGear then RG.SwapGear() end end
  end
  return n
end

-- ---------------------------------------------------------------------------
-- 2nd spec: its gear. Your 2nd set slot by slot, then what to hunt for by level
-- ---------------------------------------------------------------------------
local HOW_ICON = { Drop = 133639, Quest = 136797, Crafted = 136241, BoE = 133784, Dungeon = 136058, Vendor = 133784, ["Rare mob"] = 133639, Chest = 132596, Reputation = 236681 }
-- the rows from n on, for the 2nd spec s
local function specGearRows(n, s)
  local lvl = UnitLevel("player")
  local set, total = RG.SpecSet()
  local guide = RG.SpecGuide(s)
  -- your set, slot by slot
  local slots = RG.SpecSlots(s)
  local filled = 0
  for _, g in pairs(set) do filled = filled + #g end
  n = n + 1; setHeader(getRow(n), string.format("Your %s set  ·  %d of %d slots  ·  %s score %.0f", s.name, filled, #slots, s.name, total))
  local used = {}
  local hasTwoHand = set["Main Hand"] and set["Main Hand"][1] and RG.EquipLoc(set["Main Hand"][1].link) == "INVTYPE_2HWEAPON"
  -- empty slots fold into one line (the hunting list below fills them); click it to see each slot's next piece
  local empty = {}
  for _, slot in ipairs(slots) do
    used[slot] = (used[slot] or 0) + 1
    if not (set[slot] and set[slot][used[slot]]) and not (slot == "Off Hand" and hasTwoHand) then empty[#empty + 1] = slot end
  end
  used = {}
  local showEmpty = state.healSlots
  for _, slot in ipairs(slots) do
    used[slot] = (used[slot] or 0) + 1
    local p = set[slot] and set[slot][used[slot]]
    if not (slot == "Off Hand" and hasTwoHand) and (p or showEmpty) then
      -- next thing on the list for this slot that you can use soon and don't own
      local nextG
      for _, g in ipairs(guide) do
        local gs = g.slot == "Two-Hand" and "Main Hand" or g.slot
        if gs == slot and g.lvl <= lvl + 5 and not RG.OwnState(g.id) then
          local link = select(2, RG.ItemInfo(g.id))
          local better = not p or not link or RG.SpecScore(link, s) > p.score + 0.5
          if better then nextG = g; break end
        end
      end
      n = n + 1
      local r = getRow(n)
      local hunt = nextG and ((RG.ItemInfo(nextG.id) or "item") .. GREY .. "  ·  " .. nextG.src .. ((nextG.zone and nextG.zone ~= "") and (", " .. nextG.zone) or "") .. "|r") or nil
      if p then
        local name, _, quality = RG.ItemInfo(p.link)
        local where = p.where == "worn" and "wearing it" or (p.where == "bank" and "in your bank" or "in your bags")
        setItem(r, p.id, p.link, (name or p.link) .. GREY .. "   " .. slot .. "|r", hunt and (GOLD .. "Next: |r" .. hunt) or (GREY .. "Nothing better on the list yet|r"), GREEN .. string.format("%.0f", p.score) .. "|r", GREY .. where .. "|r", nil, quality, true)
      else
        setItem(r, nextG and nextG.id or nil, nil, GREY .. slot .. ": nothing yet|r", hunt and (GOLD .. "Look for: |r" .. hunt) or (GREY .. "Any piece with " .. s.stats:match("^[^,]+") .. " will do|r"), "", "", nil, nil, true)
        if not nextG then r.icon:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot") end
      end
      if nextG then r.onClick = function() RG.ShowItemSource(nextG, { note = GOLD .. "Next for your " .. s.name .. " " .. slot .. "|r" }) end end
    end
  end
  if #empty > 0 then
    n = n + 1
    local names, seen = {}, {}
    for _, sl in ipairs(empty) do if not seen[sl] then seen[sl] = true; names[#names + 1] = sl end end
    setStep(getRow(n), "", GREY .. (showEmpty and "Hide the empty slots" or ("+ " .. #empty .. " empty: " .. table.concat(names, ", ") .. "  ·  click for what to look for")) .. "|r", false,
      function() state.healSlots = not showEmpty; RG.RefreshUI() end)
    rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
  end
  -- the hunting list, in 5-level steps, each named after where most of it comes from
  local bs = RG.Skill and RG.Skill("Blacksmithing") or 0
  for lo = 25, 60, 5 do
    local hi = lo + 4
    if state.healAll or hi >= lvl - 3 then
      local inBand, zones, zcount = {}, {}, {}
      for _, g in ipairs(guide) do
        if g.lvl >= lo and g.lvl <= hi then
          inBand[#inBand + 1] = g
          if g.zone and g.zone ~= "" then
            if not zcount[g.zone] then zones[#zones + 1] = g.zone end
            zcount[g.zone] = (zcount[g.zone] or 0) + 1
          end
        end
      end
      if #inBand > 0 then
        table.sort(zones, function(a, b) return zcount[a] > zcount[b] end)
        local top = {}
        for i = 1, math.min(3, #zones) do top[i] = zones[i] end
        n = n + 1; setHeader(getRow(n), "Levels " .. math.max(lo, 28) .. "-" .. math.min(hi, 60) .. (#top > 0 and ("  ·  " .. table.concat(top, ", ")) or ""))
        for _, g in ipairs(inBand) do
          n = n + 1
          local name, link, quality = itemName(g.id)
          local own = RG.OwnState(g.id)
          local pill
          if own == "equipped" then pill = GREEN .. "Wearing it|r"
          elseif own then pill = GREEN .. "Saved|r"
          elseif g.bs then pill = bs >= g.bs and (GREEN .. "You can make it|r") or (GOLD .. "Blacksmithing " .. g.bs .. "|r")
          elseif lvl < g.lvl then pill = GREY .. "Level " .. g.lvl .. (g.approx and "ish" or "") .. "|r"
          else pill = GOLD .. "Go get it|r" end
          local score = link and RG.SpecScore(link, s) or (g.score or 0)
          local sub = g.src .. GREY .. "  ·  " .. g.zone .. "  ·  " .. g.slot .. (g.note and ("  ·  " .. g.note) or "") .. "|r"
          setItem(getRow(n), g.id, link, name, sub, pill, g.ah and RG.PriceText(g.id) or (GREY .. s.name .. " " .. string.format("%.0f", score) .. "|r"), own and "green" or nil, quality)
          if not link then rows[n].icon:SetTexture(HOW_ICON[g.how] or 134400) end
          rows[n].onClick = function() RG.ShowItemSource(g) end
        end
      end
    end
  end
  n = n + 1
  setStep(getRow(n), "", "Show the list for every level, not just mine", state.healAll, function() state.healAll = not state.healAll; RG.RefreshUI() end)
  n = n + 1; setHeader(getRow(n), "Collecting a 2nd set")
  local tips = {
    "Collect from level 30: dual spec unlocks at " .. (RG.DUAL_SPEC_LEVEL or 40) .. " in WoW Forever, at your class trainer in a capital city.",
    "Everything in your " .. s.name .. " set is marked in your bags, and Waypath+ won't vendor or auction it.",
    "Two sets fill your bags fast: buy bigger bags and park the set in your bank between runs (open your bank once so Waypath+ remembers it).",
    "Save the set in the game's Equipment Manager too, or use the Swap button above (/wp gear 2, /wp gear 1).",
    "Scores use " .. s.name .. "'s own stat values. Forever loot is still being mapped: the list updates twice a week.",
  }
  for _, t in ipairs(tips) do
    n = n + 1
    setItem(getRow(n), nil, nil, "|cffffffff" .. t .. "|r", "", "", "", nil, nil, true)
    specIcon(rows[n], s)
  end
  return n
end

local function renderSpec()
  local n = 0
  local list = RG.SpecList and RG.SpecList() or {}
  if #list == 0 then n = n + 1; setHeader(getRow(n), "No spec data for your class yet"); return n end
  local cur = RG.SecondSpec and RG.SecondSpec()
  local sure = RG.MainSpecChosen and RG.MainSpecChosen()
  n = n + 1; setHeader(getRow(n), "Your main spec  ·  the one you level as" .. (sure and "" or "  ·  not confirmed yet"))
  n = RG.Pages.specCards(n, list, "main")
  n = n + 1; setHeader(getRow(n), "Pick your 2nd spec  ·  click one")
  n = RG.Pages.specCards(n, list, "second")
  if not cur then
    n = n + 1
    setItem(getRow(n), nil, nil, GREY .. "No 2nd spec yet|r", GREY .. "Pick one above: Waypath+ then collects gear for it, never sells it, and swaps it on when you change spec. Dual spec unlocks at level " .. (RG.DUAL_SPEC_LEVEL or 40) .. ".|r", "", "", nil, nil, true)
    return n
  end
  if RG.IsMainSpec(cur) then
    n = n + 1
    setItem(getRow(n), nil, nil, GOLD .. cur.name .. " is the spec you level with|r", GREY .. "Your Gear guide already follows it. Pick one of the other specs to collect a second set.|r", "", "", nil, nil, true)
  else
    n = dualSpecRows(n, cur)
  end
  -- (the stats are on the spec's row above)
  n = n + 1; setHeader(getRow(n), "Playing " .. cur.name)
  for _, t in ipairs(cur.tips or {}) do
    n = n + 1
    setItem(getRow(n), nil, nil, "|cffffffff" .. t .. "|r", "", "", "", nil, nil, true)
    specIcon(rows[n], cur)
  end
  if cur.forever and #cur.forever > 0 then
    n = n + 1; setHeader(getRow(n), "New in WoW Forever")
    for _, t in ipairs(cur.forever) do
      n = n + 1
      setItem(getRow(n), nil, nil, "|cffffffff" .. t .. "|r", "", "", "", nil, nil, true)
      rows[n].icon:SetTexture("Interface\\Icons\\INV_Misc_Gem_Pearl_04")
    end
  end
  n = n + 1
  setStep(getRow(n), "", GREY .. "Guide: " .. ((cur.source or ""):gsub("^https?://", ""):gsub("^www%.", "")) .. "  ·  updated " .. (RG.SPECS_UPDATED or "") .. "|r", false, nil)
  rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
  -- its gear: your set slot by slot, then what to hunt for
  if not RG.IsMainSpec(cur) then n = specGearRows(n, cur) end
  return n
end

local function ago(t)
  local m = math.floor((time() - (t or time())) / 60)
  if m < 1 then return "just now" elseif m < 60 then return m .. "m ago" elseif m < 1440 then return math.floor(m / 60) .. "h ago" end
  return math.floor(m / 1440) .. "d ago"
end

function RENDER.mail()
  local n = 0
  local alt = RG.IsAlt()
  local main = RG.MainName() or "your main"
  n = n + 1
  setItem(getRow(n), nil, nil, alt and ("|cffffffffBank alt for " .. main .. "|r") or "|cffffffffYour bank alt|r",
    alt and "Buy what's below on the AH (click an item to search for it), then open a mailbox and press the Waypath+ button to attach it all."
      or "These quests use items you can buy. Have your bank alt buy them and mail them here. Log in on the alt to see the same list.",
    alt and (GOLD .. "Main: " .. main .. "|r") or (GREY .. "Main: " .. (RG.db.main and main or "not set") .. "|r"), "", "gold")
  rows[n].icon:SetTexture("Interface\\Icons\\INV_Letter_15")
  -- secret bank-alt guide: open on an alt still setting up, folded on your main (/wp bankalt opens it)
  if RG.ALT_STEPS then
    local open = state.altGuide
    if open == nil then open = RG.altGuideOpen or (alt and RG.AltGuideActive and RG.AltGuideActive()) or false end
    n = n + 1
    local done, total = 0, #RG.ALT_STEPS
    if alt and RG.AltGuideProgress then done = RG.AltGuideProgress() end
    setItem(getRow(n), nil, nil, GOLD .. "Secret: a bank alt in ten minutes|r", open and GREY .. RG.ALT_INTRO .. "|r" or (GREY .. "Make a new " .. ((RG.PLAYER_FACTION == "Alliance") and "Human" or "Undead") .. " and Waypath+ walks it to the " .. ((RG.ALT_HUB and RG.ALT_HUB.ah) or "Auction House") .. " with the arrow. Click to see the steps.|r"),
      alt and (done >= total and (GREEN .. "Done|r") or (GOLD .. done .. "/" .. total .. "|r")) or (GREY .. (open and "hide" or "show") .. "|r"), "", "gold", nil, not open)
    rows[n].icon:SetTexture("Interface\\Icons\\INV_Misc_Key_03")
    rows[n].onClick = function() state.altGuide = not open; RG.altGuideOpen = nil; RG.RefreshUI() end
    if open then
      for i, s in ipairs(RG.ALT_STEPS) do
        n = n + 1
        local isDone = alt and RG.AltStepDone and RG.AltStepDone(i) or false
        local wp = s.wp
        setStep(getRow(n), i, (wp and RG.PIN or "") .. GOLD .. s.title .. ":|r " .. s.text, isDone, function() if wp then RG.PinWaypoint(wp) end end, isDone and "done on this character" or nil)
        if wp then rows[n].tip = "Click to point the arrow at " .. wp[4] .. "." end
      end
      for _, line in ipairs(RG.ALT_LEVELING) do
        n = n + 1; setStep(getRow(n), "", GREY .. line .. "|r", false, nil)
        rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
      end
      if not alt then
        n = n + 1; setStep(getRow(n), "", GREY .. "On your main, everything is already linked: once the alt logs in, Waypath+ treats it as your bank alt and shows the shopping list there.|r", false, nil)
        rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
      end
    end
  end
  -- shopping list
  local list = RG.ShoppingList()
  local total, unknown = 0, 0
  n = n + 1; setHeader(getRow(n), #list > 0 and "Shopping list  ·  next few levels for " .. main or "Nothing to buy for the next few levels")
  local cols = { { w = 46 }, { w = 23 }, { w = 8, right = true }, { w = 12, right = true }, { w = 11, right = true } }
  if #list > 0 then n = n + 1; RG.UITable(getRow(n), cols, { "Item", "Quest", "Level", "Count", "Price" }, { head = true }) end
  for _, e in ipairs(list) do
    n = n + 1
    local name, link = itemName(e.id)
    local price = RG.Price(e.id)
    if price then total = total + price * e.toBuy elseif e.toBuy > 0 then unknown = unknown + 1 end
    local status = e.toBuy == 0 and (GREEN .. "in the alt's bags|r") or (GOLD .. "buy " .. e.toBuy .. "|r")
    if not alt then status = GOLD .. "need " .. e.need .. "|r" end
    RG.UITable(getRow(n), cols, { name, e.quest, tostring(e.lvl or ""), status, price and RG.Money(price) or (GREY .. "-|r") },
      { itemID = e.id, link = link, icon = itemIcon(e.id), fn = function() RG.SearchAH(e.id) end })
  end
  if #list > 0 then
    n = n + 1
    local tl = total > 0 and ("About " .. RG.Money(total) .. " to buy everything" .. (unknown > 0 and (GREY .. "  ·  " .. unknown .. " without a price yet|r") or ""))
      or (GREY .. "Open the Auction House once to see what it all costs.|r")
    setStep(getRow(n), "", tl, false, nil); rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
  end
  -- every quest
  n = n + 1; setHeader(getRow(n), "Quests you can skip the farming for")
  for _, m in ipairs(RG.MailQuests(nil, true)) do
    n = n + 1
    local pill
    if m.done then pill = GREEN .. "Done|r"
    elseif m.missing == 0 then pill = GREEN .. (m.q.any and "All pages|r" or "Have it|r")
    elseif m.selfMade then pill = GREEN .. "Make it yourself|r"
    elseif m.q.bs then pill = GOLD .. "Blacksmithing " .. m.q.bs .. "|r"
    else pill = GOLD .. "Mail it|r" end
    local what = m.q.any and (#m.items - m.missing .. " of " .. #m.items .. " pages") or (m.items[1].count .. "x " .. m.items[1].name)
    setItem(getRow(n), (not m.q.any) and m.items[1].id or nil, nil, (m.done and GREY or "|cffffd100") .. m.q.quest .. "|r" .. GREY .. "   " .. m.q.zone .. "  ·  level " .. m.q.lvl .. "|r",
      what .. GREY .. "  ·  " .. m.q.giver .. "  ·  " .. m.q.why .. "|r", pill, "", m.done and "green" or nil)
    if m.q.any then rows[n].icon:SetTexture("Interface\\Icons\\INV_Misc_Note_02") end
    local mw = RG.WaypointForText and RG.WaypointForText(m.q.giver)
    if mw then rows[n].onClick = function() RG.PinWaypoint(mw) end; rows[n].tip = "Click to show " .. mw[4] .. " on the map." end
  end
  return n
end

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
  local function row(e)
    n = n + 1
    local r = getRow(n)
    local status = e.known == true and (GREEN .. "Learned|r") or (e.known == false and (GOLD .. "Not learned|r") or "")
    local right2 = e.dist and (e.dist >= 1000 and string.format("%.1f km", e.dist / 1000) or string.format("%d yd", e.dist)) or ""
    -- (in a narrow list only the zone: the flight master and the spot are in the panel, and the line stays one line)
    local where = CW >= 430 and (e.zone .. GREY .. "  ·  " .. (e.npc or "") .. "  ·  " .. string.format("%.0f, %.0f", e.x, e.y) .. "|r") or e.zone
    setItem(r, nil, nil, "|cffffffff" .. e.node .. "|r", where, status, right2, nil)
    r.icon:SetTexture("Interface\\Icons\\Ability_Mount_Gryphon_01")
    local wp, node = e.wp, e.node
    r.onDoubleClick = RG.ArrowFn(wp)
    r.onRightClick = function() RG.PinWaypoint(wp) end
    if state.showOn then
      -- a click picks it for the panel, at once: no wait to see whether it becomes a double-click, and the page is
      -- redrawn now, not with the next batch of changes
      r.instant = true
      r.onClick = function() state.flightSel = node; RG.RefreshUINow() end
      if picked == e then setGlow(r, true) end
      r.tip = "Click to pick " .. e.node .. ": its buttons are in the panel. Double-click for the arrow, right-click to pin it on the map."
    else
      r.onClick = function() RG.Follow(wp) end
      r.tip = "Click to be guided to " .. e.node .. " (map pin and arrow). Right-click to pin only."
    end
  end
  if hits == 0 then n = n + 1; setHeader(getRow(n), sq ~= "" and ("No flight path matches \"" .. state.search .. "\"") or "No flight path data") return n end
  local function note(text)
    n = n + 1; setStep(getRow(n), "", GREY .. text .. "|r", false, nil)
    rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil; rows[n].hl:Hide()
  end
  local unknown = false
  for _, e in ipairs(todo) do if e.known == nil then unknown = true end end
  -- two groups: the ones still to learn, open, and the ones you have, folded away until you ask for them
  if #todo > 0 then
    if group("todo", sq == "" and "Flight paths to learn" or "Not learned", #todo, false) then
      if unknown then note("Talk to any flight master once and Waypath+ learns which of these you already have.") end
      for _, e in ipairs(todo) do row(e) end
    end
  elseif sq == "" then
    note("You have learned every flight path.")
  end
  if #learned > 0 and group("learned", "Learned", #learned, true) then
    for _, e in ipairs(learned) do row(e) end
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
-- Journey > Dungeon Keys: a line for each dungeon key, the ones you still need over the ones you have; the one picked
-- opens under its line
local function keyRow(n, sel, id, item, name, sub, short, have)
  n = n + 1
  local r = getRow(n)
  if RG.RequestItem then RG.RequestItem(item) end
  setItem(r, item, nil, name, sub, "", (have and GREEN or GREY) .. short .. "|r", sel == id and "gold" or (have and "green" or nil), nil, true)
  r.onClick = function() state.keySel, state.keyPicked, state.attSel, state.keyReveal = id, id, nil, true; RG.RefreshUINow() end
  r.tip = GOLD .. "Click:|r how to get it"
  return n
end
-- the keys your level can still use first, then the ones you've outgrown
local function keyOrder()
  local lvl, out, old = UnitLevel("player") or 1, {}, {}
  for _, k in ipairs(RG.KEYS or {}) do
    local list = lvl > k.to and old or out
    list[#list + 1] = k.id
  end
  for _, id in ipairs(old) do out[#out + 1] = id end
  return out
end
-- The page of a key: Journey > Dungeon Keys, on that key. "onyxia" (the attunement): Journey > Raid Prep.
function RG.ShowKey(id)
  if id == "onyxia" then RG.ShowTab("raidprep") return end
  state.keyWant, state.keyPicked = id, id
  RG.ShowTab("keys")
end
-- a key that drops: who has it, and the way to that boss
local function openKeyDrop(k)
  local d = k.drop
  local at
  for i, b in ipairs(RG.DungeonBosses and RG.DungeonBosses(d.dungeon) or {}) do if b.n == d.boss then at = i end end
  RG.ShowDungeon(d.dungeon, at and "bosses" or "over", at and { boss = at } or nil)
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
      local lvl = s.level and RG.LevelTag and RG.LevelTag(s.level) or ""
      local col = s.state == "done" and GREY or (s.state == "have" and "|cffffd100" or "|cffffffff")
      local tag = s.state == "have" and ("  " .. GREEN .. "\194\183 in your log|r") or (s.isNext and ("  " .. GOLD .. "\194\183 next|r") or "")
      local to = named[s.name] > 1 and s.turnin and s.turnin[4]
      local label = s.name .. ((to and to ~= s.name) and ("|r" .. GREY .. "  to " .. to) or "")
      setStep(r, tostring(num), lvl .. col .. label .. "|r" .. tag, s.state == "done", nil, s.state == "done" and s.name or nil)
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
-- a grey line of words with no ring before it
local function plainNote(n, text)
  n = n + 1
  local r = getRow(n)
  setStep(r, "", text, false, nil)
  r.iconBorder:Hide(); r.icon:Hide(); r.tip = nil; r.hl:Hide()
  return n
end

local function renderAttune()
  local n = 0
  if not (RG.KEYS and RG.Key and RG.KeyState) then return n end
  local todo, have = {}, {}
  for _, id in ipairs(keyOrder()) do
    local list = RG.KeyState(id).have and have or todo
    list[#list + 1] = id
  end
  -- (coming to the page opens the key asked for, else the one you last picked, else the next one you need. And it
  -- opens on that key's next quest: a click or the panel's arrows move from there)
  if not state.keysShown then
    state.keysShown = true
    state.attSel, state.keyReveal = nil, true
    state.keySel = state.keyPicked or (RG.NextKey and RG.NextKey()) or nil
  end
  if state.keyWant then
    state.keySel, state.attSel, state.keyReveal = state.keyWant, nil, true
    -- (a key asked for by name is shown: its group opens if it was folded away)
    local group = RG.KeyState(state.keyWant) and RG.KeyState(state.keyWant).have and "have" or "todo"
    if group == "have" or (RG.db.keyFold and RG.db.keyFold[group]) then RG.db.keyFold = RG.db.keyFold or {}; RG.db.keyFold[group] = false end
    state.keyWant = nil
  end
  local sel = state.keySel
  if not (sel and RG.Key(sel)) then sel = todo[1] or have[1]; state.keySel = sel end
  local key = sel and RG.Key(sel)
  local ks = key and RG.KeyState(sel)
  local pl = key and RG.KeyPlan(sel) or nil
  state.attPlan = pl
  -- what a key takes, under its line: its quests in order, or who drops it
  local function detail(m)
    if not pl or (ks.have and not pl.complete) then
      -- (a key that drops: who has it. One with quests that you already carry: they're behind you)
      m = m + 1
      local r = getRow(m)
      local text = ks.have and (GREEN .. "You have it. It opens " .. key.opens .. ".|r") or key.drop.text
      local open = key.drop and function() openKeyDrop(key) end or nil
      setStep(r, "", text, ks.have, open)
      r.tip = open and (GOLD .. "Click:|r open " .. key.drop.dungeon) or nil
      return m
    end
    return chainRows(m, pl)
  end
  local function keyRows(list)
    for _, id in ipairs(list) do
      local k, st = RG.Key(id), RG.KeyState(id)
      n = keyRow(n, sel, id, k.item, k.name, (k.need == "enter" and "Opens " or "Shortcut: ") .. k.short,
        st.have and "Have it" or (st.total and (st.doneN .. " of " .. st.total .. " quests") or "Drops"), st.have)
      if id == sel then
        -- (just picked: its line is brought into view, so what it opens isn't left below the fold)
        if state.keyReveal then state.reveal, state.keyReveal = n, nil end
        n = detail(n)
      end
    end
  end
  -- two groups that fold: the keys you still need, open, and the ones you have, folded away until you ask for them
  local open
  if #todo > 0 then
    n, open = RG.UIKit.fold(n, "keyFold", "todo", "Unobtained keys  \194\183  " .. #todo, false)
    if open then keyRows(todo) end
  else
    n = plainNote(n, GREY .. "You have every key the dungeons ask for.|r")
  end
  if #have > 0 then
    n, open = RG.UIKit.fold(n, "keyFold", "have", "Obtained keys  \194\183  " .. #have, true)
    if open then keyRows(have) end
  end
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

-- Journey > Misc: quest lines that aren't the route's (Misc.lua): what each gives, and its quests in order under its
-- line, as a raid's on Raid Prep. The ones still to do stand over the ones you've finished, and both groups fold. A
-- click on a quest reads it in the panel; the guides leave these quests out, so this page is where they're followed.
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
      row.icon:SetTexture(m.icon)
      row.tip = nil
      for _, g in ipairs(m.gives or {}) do n = plainNote(n, GREY .. g .. "|r") end
      n = chainRows(n, pl)
    end
  end
  local open
  if #todo > 0 then
    n, open = RG.UIKit.fold(n, "miscFold", "todo", "To do  \194\183  " .. #todo, false)
    if open then lineRows(todo) end
  else
    n = plainNote(n, GREY .. "You've finished every quest line here.|r")
  end
  if #done > 0 then
    n, open = RG.UIKit.fold(n, "miscFold", "done", "Done  \194\183  " .. #done, true)
    if open then lineRows(done) end
  end
  return n
end

local function renderPlan()
  local n = 0
  local obj
  state.homeShown = nil
  n = routeViewChips(n)
  n, obj = nowRow(n, true)
  if not obj then
    n = n + 1
    setItem(getRow(n), nil, nil, "|cffffffffNothing planned yet|r", "Accept a quest and Waypath+ plans the trip. Zones with no quest data: add your own goal with /wp goto 45 60 Name.", "", "")
    getRow(n).icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
  end
  local plan = RG.GuidePlan and RG.GuidePlan() or { stops = {}, elsewhere = 0 }
  local stops = plan.stops or {}
  if #stops > 0 then
    local mins = plan.eta and math.max(1, math.floor(plan.eta / 60 + 0.5))
    n = n + 1; setHeader(getRow(n), "Your trip  ·  " .. #stops .. " stop" .. (#stops > 1 and "s" or "") .. (mins and ("  ·  about " .. mins .. " min on foot") or ""))
    for i, st in ipairs(stops) do
      n = n + 1
      local r = getRow(n)
      local cur = obj and obj.stop == st
      local rest = {}
      for k = 2, #st.items do rest[#rest + 1] = RG.StopText and RG.StopText({ items = { st.items[k] } }, true) or st.items[k].title end
      local it = st.items[1]
      local tag, col = RG.QuestWorth(it.level, it.group, it.id)
      -- one numbered line per stop (the one you're heading to is the card above: here it's lit, not repeated in
      -- full); what else is at a stop, and the quest a "do" stop is for, are in its tooltip
      local title = RG.StopText and RG.StopText(st) or it.title
      setStep(r, tostring(i), (cur and GOLD or "|cffffffff") .. title .. "|r"
        .. (st.dist and (GREY .. "  ·  +" .. RG.FormatYards(math.floor(st.dist)) .. "|r") or "") .. (tag and ("  " .. col .. tag .. "|r") or ""), false, nil)
      local wp = st.wp
      local at = i
      local read = state.showOn and RG.Pages and select(2, RG.Pages.planPicked()) == i
      if cur or read then setGlow(r, true) end
      if state.showOn then r.onClick = function() state.planSel = at; RG.RefreshUI() end
      else r.onClick = function() RG.Follow(wp) end end
      r.onDoubleClick = RG.ArrowFn(wp)
      r.onRightClick = function() RG.SkipStop(st); RG.SyncObjective(RG.Objective(true)); RG.RefreshUI(); RG.RefreshTracker() end
      r.tip = "|cffffffff" .. title .. "|r" .. (#rest > 0 and ("\nAlso here: " .. table.concat(rest, ", ")) or ((it.act == "doing" and ("\nQuest: " .. it.title)) or ""))
        .. (cur and ("\n" .. GOLD .. "You are heading here.|r") or "") .. "\n\nClick to be guided here. Right-click to skip this stop for 10 minutes."
    end
  end
  if (plan.elsewhere or 0) > 0 then
    n = n + 1
    setItem(getRow(n), nil, nil, "|cffffffff" .. plan.elsewhere .. " task" .. (plan.elsewhere > 1 and "s are" or " is") .. " on another continent|r", "They join the plan when you arrive. The travel tips under Guide steps show how to get there.", "", "")
    getRow(n).icon:SetTexture("Interface\\Icons\\Ability_Mount_Wyvern_01")
  end
  -- quests that are not worth your time right now
  local weak = {}
  for _, q in ipairs(RG.MyQuests and RG.MyQuests() or {}) do
    if not q.complete then
      local tag, col, note, rank = RG.QuestWorth(q.level, q.group, q.id)
      if tag and rank <= 1 then weak[#weak + 1] = { q = q, tag = tag, col = col, note = note } end
    end
  end
  -- (the lists you look at less fold to their heading, as a quest journal folds its repeatables; a click opens them,
  -- and they stay as you left them)
  RG.db.planOpen = RG.db.planOpen or {}
  local function foldHead(key, text, summary)
    local open = RG.db.planOpen[key] and true or false
    n = n + 1
    local h = getRow(n)
    setHeader(h, (open and "-  " or "+  ") .. text .. (open and "" or ("  ·  " .. summary)))
    h.onClick = function() RG.db.planOpen[key] = not open; RG.RefreshUI() end
    h.tip = open and "Click to fold it." or "Click to open it."
    return open
  end
  if #weak > 0 and foldHead("weak", "Worth a second look", #weak .. " quest" .. (#weak == 1 and "" or "s") .. " not worth much now") then
    for i = 1, math.min(6, #weak) do
      local w = weak[i]
      n = n + 1
      local r = getRow(n)
      setItem(r, nil, nil, "|cffffffff" .. w.q.title .. "|r", w.note, w.col .. w.tag .. "|r", w.q.level and ("L" .. w.q.level) or "")
      r.icon:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
      local q = w.q
      r.onClick = function() RG.OpenQuest(q.title, q.id) end
      r.tip = "Click to open this quest in your log. /wp greys offers to drop the grey ones."
    end
  end
  -- quest givers close by
  local near = RG.WhatsNear and RG.WhatsNear(500) or {}
  local newOnes = {}
  for _, e in ipairs(near) do if e.act == "pickup" and (e.dist or 0) < 600 then newOnes[#newOnes + 1] = e end end
  local nearest
  for _, e in ipairs(newOnes) do if e.dist and (not nearest or e.dist < nearest) then nearest = e.dist end end
  if #newOnes > 0 and foldHead("near", "New quests near you", #newOnes .. (nearest and (", the nearest " .. RG.FormatYards(math.floor(nearest)) .. " away") or "")) then
    for i = 1, math.min(4, #newOnes) do
      local e = newOnes[i]
      n = n + 1
      local r = getRow(n)
      setItem(r, nil, nil, "|cffffffff" .. e.text .. "|r", e.note or "", e.tag and (e.color .. e.tag .. "|r") or "", RG.FormatYards(math.floor(e.dist or 0)))
      r.icon:SetTexture(ACT_ICON.pickup)
      local wp = e.wp
      r.onClick = function() RG.Follow(wp) end
      r.tip = "Click to be guided to the quest giver."
    end
  end
  -- your own goals (/wp goto): listed while you have any
  local goals = RG.db.goals or {}
  if #goals > 0 then
    n = n + 1; setHeader(getRow(n), "Your own goals  \194\183  " .. #goals)
    for i, g in ipairs(goals) do
      n = n + 1
      local r = getRow(n)
      setItem(r, nil, nil, "|cffffffff" .. i .. ".  " .. tostring(g[4]) .. "|r", string.format("%.1f, %.1f", g[2], g[3]), i == 1 and (GOLD .. "Heading here|r") or "", "", i == 1 and "gold" or nil)
      r.icon:SetTexture(ACT_ICON.goal)
      r.onClick = function() RG.Follow(g) end
      r.onRightClick = function() RG.RemoveGoal(i) end
      r.tip = "Click for the arrow. Right-click removes this goal."
    end
  end
  return n
end

function RENDER.fish()
  local n = 0
  local p = RG.Professions()
  local fsk, fmax = (p.Fishing and p.Fishing.rank) or 0, (p.Fishing and p.Fishing.max) or 0
  local csk, cmax = (p.Cooking and p.Cooking.rank) or 0, (p.Cooking and p.Cooking.max) or 0
  local lvl = UnitLevel("player")
  local ORANGE = "|cffff8040"
  -- skill bars
  local rankName = "not learned"
  for _, r in ipairs(RG.FISH_RANKS) do if fmax >= r.max then rankName = r.name end end
  n = n + 1; setBar(getRow(n), "Fishing  ·  " .. rankName, fsk, math.max(fmax, 1), T.blue or T.gold, p.Fishing and (fsk .. " / " .. fmax) or "learn it from a trainer")
  n = n + 1; setBar(getRow(n), "Cooking", csk, math.max(cmax, 1), T.gold, p.Cooking and (csk .. " / " .. cmax) or "learn it from a trainer")
  if RG.Pages then n = RG.Pages.fishMap(n) end
  -- right now
  n = n + 1; setHeader(getRow(n), "Right now")
  local nextR, st = RG.FishNextRank()
  if nextR then
    n = n + 1
    local pill = st == "ready" and (GREEN .. "Do it now|r") or (st == "learn" and (GOLD .. "Learn Fishing|r") or (GREY .. "Fishing " .. nextR.at .. ", level " .. nextR.lvl .. "|r"))
    setItem(getRow(n), nil, nil, "|cffffffffNext rank: " .. nextR.name .. "|r" .. GREY .. "   (cap " .. nextR.max .. ")|r", nextR.how, pill, "", st == "ready" and "gold" or nil)
    rows[n].icon:SetTexture("Interface\\Icons\\Trade_Fishing")
    if nextR.wp then local wp = nextR.wp; rows[n].onClick = function() RG.PinWaypoint(wp) end; rows[n].tip = "Click to show " .. wp[4] .. " on the map." end
  end
  local z, zoneName = RG.FishZone()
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
  -- a quiet "+ more / fewer" line under a list
  local function foldLine(open, text, key)
    n = n + 1
    setStep(getRow(n), "", GREY .. (open and "Show fewer" or text) .. "|r", false, function() state[key] = not open; RG.RefreshUI() end)
    rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
  end
  -- your fishing tools: what you press, then every fishing switch (they're here, not in Settings)
  n = n + 1; setHeader(getRow(n), "Your fishing tools")
  rows[n].tip = "Everything here waits for your own click or key press: the game doesn't let add-ons fish for you."
  if state.fishToolsWant then state.reveal, state.fishToolsWant = n, nil end
  n = n + 1
  local key = RG.FishKey and RG.FishKey()
  SET.action(getRow(n), "One-key fishing", key and ("Press " .. key .. " to cast (it puts a lure on first if yours ran out), then press it again at the splash to hook the fish. It's only taken over while your pole is in your hands. Right-click to stop using it.") or "Pick a key: it casts, then hooks the fish when you press it at the splash.",
    key or "Pick a key", function() if RG.FishPickKey then RG.FishPickKey(function() RG.RefreshUI() end) end end)
  rows[n].onRightClick = function() if RG.FishSetKey then RG.FishSetKey(nil); RG.RefreshUI() end end
  rows[n].tip = "Click to pick a key" .. (key and ", right-click to stop using " .. key or "") .. ". Hooking uses the game's interact key on your bobber."
  if RG.FishOutfitState then
    local st, pole = RG.FishOutfitState()
    n = n + 1
    local poleName = pole and itemName(pole)
    SET.action(getRow(n), "Fishing outfit", st == "on" and "Your pole is in your hands. A fight puts your weapons back too." or (pole and ("Puts on " .. poleName .. GREY .. " and any fishing gear in your bags.|r") or "No fishing pole in your bags yet: see Poles, lures and fishing gear below."),
      st == "on" and "Weapons back" or "Go fishing", function() if st == "on" then RG.FishGearOff() elseif pole then RG.FishGearOn() end; if C_Timer then C_Timer.After(0.5, RG.RefreshUI) end end)
    rows[n].onRightClick = function() RG.FishSaveOutfit() end
    rows[n].tip = "Click to " .. (st == "on" and "put your weapons back" or "put your fishing outfit on") .. ". Right-click while wearing your fishing hat, boots or gloves to make them part of the outfit.  /wp gofish  \194\183  /wp weapons"
  end
  local function switch(k, name, desc)
    local on = RG.Opt(k)
    n = n + 1
    SET.toggle(getRow(n), name or SET.text[k][1], desc or SET.text[k][2], on, function()
      RG.db[k] = not on
      if k == "fishDoubleRight" and RG.FishDoubleRightDisarm then RG.FishDoubleRightDisarm() end
      if k == "fishHudIdle" and RG.FishHUDRefresh then RG.FishHUDRefresh(true) end
      RG.RefreshUI()
    end)
  end
  if RG.FishHUDLayout and RG.FishHUDSetLayout then
    -- (the HUD's switch and its layout are one choice)
    n = n + 1
    SET.choice(getRow(n), "Fishing HUD", "Cast, lure, food, your pole, camp, cooking and this guide on one set of buttons. Move it in Edit Mode or with /wp move; size with /wp fishhud size 120.",
      { { "ring", "Ring" }, { "bar", "Bar" }, { "column", "Column" }, { "off", "Off" } }, RG.FishHUDLayout() or "off",
      function(v) RG.FishHUDSetLayout(v ~= "off" and v or nil); RG.RefreshUI() end)
  else switch("fishHud") end
  switch("fishHudIdle")
  switch("fishImmersive")
  switch("fishSound")
  switch("fishRecast")
  switch("fishAutoLoot", "Auto-loot while fishing", "Your catch goes straight to your bags; your own setting comes back 30 seconds after your last cast.")
  switch("fishDoubleRight", nil, "With your pole in your hands, two quick right-clicks on the world cast Fishing. Your right button is back to normal a moment later, and in any fight.")
  switch("fishCombatSwap")
  switch("fishCampTip")
  if RG.FishModeRescue then
    n = n + 1
    SET.action(getRow(n), "Interface missing?", "If the interface stays hidden after fishing, this brings everything back. Also /wp showui.", "Restore interface", function() RG.FishModeRescue(); RG.RefreshUI() end)
    n = n + 1
    setStep(getRow(n), "", GREY .. "A meter disappears while you fish? Point at it and type /wp fishkeep: it stays visible with the rest faded. Type it again to undo; /wp fishkeep list shows them.|r", false, nil)
    rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].hl:Hide()
    rows[n].tip = "Immersive fishing fades the whole interface, other add-ons' frames too.  Hover the frame, then type /wp fishkeep (or /wp fishkeep FrameName).  /wp fishkeep clear forgets them all."
  end
  -- goals: Artisan, the Extravaganza, your camp
  local pg = RG.FishPagle and RG.FishPagle()
  local dst, dmin
  if RG.FishDerby then dst, dmin = RG.FishDerby() end
  local ct = RG.FishCampTip and RG.FishCampTip()
  if pg or dst or ct then n = n + 1; setHeader(getRow(n), "Goals") end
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
    rows[n].onClick = function() if RG.ShowTab then RG.ShowTab("camp") end end
    rows[n].tip = "Click for the Camp tab: blueprints, materials and where to get them."
  end
  -- milestones: ranks, camp objects, fish caught
  if RG.FishMilestones then
    local ms, msDone = RG.FishMilestones()
    n = n + 1; setHeader(getRow(n), "Fishing milestones  ·  " .. msDone .. " of " .. #ms)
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
  local best = RG.FishBest and RG.FishBest()
  if best then
    local mine, myN = nil, 0
    if RG.FishMyRates then mine, myN = RG.FishMyRates(best.zone) end
    if myN < 20 then mine = nil end   -- (too few catches to say)
    n = n + 1; setHeader(getRow(n), "What you can catch here  ·  " .. best.zone .. GREY .. "  (about " .. RG.FishMoney(best.perCatch) .. " per catch" .. (mine and (", your " .. myN .. " catches here in brackets") or "") .. ")|r")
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
  local trips = RG.FishTrips and RG.FishTrips() or {}
  if #trips > 0 then
    n = n + 1; setHeader(getRow(n), "Your fishing trips  ·  " .. #trips .. " kept")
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
  local flog = RG.db.fish and RG.db.fish.log
  if flog and #flog > 0 then
    local shownLog = state.fishLogAll and math.min(30, #flog) or math.min(5, #flog)
    n = n + 1; setHeader(getRow(n), string.format("Catch log  ·  all time %s", RG.FishMoney(RG.db.fish.goldTotal or 0)))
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
  -- cook now
  local cook, total = RG.CookNow()
  if not RG.db.cookRecipes then
    n = n + 1; setItem(getRow(n), nil, nil, GOLD .. "Open your Cooking window once|r", "Then Waypath+ knows your recipes and shows which fish in your bags still give Cooking skill.", "", "", nil, nil, true)
  elseif total > 0 then
    n = n + 1; setHeader(getRow(n), string.format("Cook these at your campfire  ·  %d raw fish still give skill", total))
    for _, e in ipairs(cook) do
      n = n + 1
      local name, link, quality = itemName(e.c.id)
      local col = e.st == "optimal" and ORANGE or (e.st == "medium" and "|cffffff00" or GREEN)
      setItem(getRow(n), e.c.id, link, name .. GREY .. "  x" .. e.have .. "|r", "Cook into " .. e.c.dish, col .. (e.st == "optimal" and "Skill every cook" or (e.st == "medium" and "Skill most cooks" or "Skill sometimes")) .. "|r", "", nil, quality, true)
    end
  end
  -- where to fish
  n = n + 1; setHeader(getRow(n), "Where to fish for your skill")
  for _, r in ipairs(RG.FISH_ROUTE) do
    n = n + 1
    local here = fsk >= r.from and fsk < r.to
    local done = fsk >= r.to
    setItem(getRow(n), nil, nil, (here and GOLD or (done and GREY or "|cffffffff")) .. r.from .. "-" .. r.to .. "  ·  " .. r.spot .. "|r" .. GREY .. "   " .. r.zone .. "|r", r.text,
      here and (GREEN .. "You're here|r") or (done and (GREY .. "Done|r") or (GREY .. "level " .. r.lvl .. "+|r")), "", here and "gold" or nil)
    rows[n].icon:SetTexture("Interface\\Icons\\Trade_Fishing")
    if r.wp then local wp = r.wp; rows[n].onClick = function() RG.PinWaypoint(wp) end; rows[n].tip = "Click to show " .. wp[4] .. " on the map." end
  end
  -- fish to catch and cook
  local night = RG.FishNight()
  n = n + 1; setHeader(getRow(n), string.format("Fish to catch and cook  ·  Cooking %d  ·  it's %s on the server", csk, night and "night" or "day"))
  for _, c in ipairs(RG.FISH_COOK) do
    if c.cook <= csk + 75 or c.ret then
      n = n + 1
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
      local sub = "-> " .. c.dish .. GREY .. "  ·  " .. c.where .. "  ·  Cooking " .. c.cook .. (c.recipe and ("  ·  recipe: " .. c.recipe) or "") .. (c.note and ("  ·  " .. c.note) or "") .. (c.season and ("  ·  " .. c.season .. " only") or "") .. "|r"
      setItem(getRow(n), c.id, link, name .. (have > 0 and (GREY .. "  x" .. have .. " in bags|r") or ""), sub, pill, "", c.ret and "gold" or nil, quality, true)
    end
  end
  -- a grey "+ more / hide" line under a list
  local function moreLine(open, count, what, key)
    n = n + 1
    setStep(getRow(n), "", GREY .. (open and "Show fewer" or ("+ " .. count .. " " .. what)) .. "|r", false, function() state[key] = not open; RG.RefreshUI() end)
    rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
  end
  -- gear: what you have and what you can use now; the rest folds away
  n = n + 1; setHeader(getRow(n), "Poles, lures and fishing gear")
  local useful, other = {}, {}
  for _, g in ipairs(RG.FISH_GEAR) do
    local have = RG.ItemCount(g.id, true)
    if have > 0 or (not g.skill or g.skill <= math.max(fsk, 1) + 25) and not tostring(g.how):find("Extravaganza") then useful[#useful + 1] = g else other[#other + 1] = g end
  end
  local gearList = useful
  if state.fishGearAll then gearList = {}; for _, g in ipairs(useful) do gearList[#gearList + 1] = g end; for _, g in ipairs(other) do gearList[#gearList + 1] = g end end
  for _, g in ipairs(gearList) do
    n = n + 1
    local name, link, quality = itemName(g.id)
    local have = RG.ItemCount(g.id, true)
    local pill
    if have > 0 then pill = GREEN .. (g.kind == "lure" and ("You have " .. have) or "You have it") .. "|r"
    elseif g.skill and fsk < g.skill then pill = GREY .. "Fishing " .. g.skill .. "|r"
    else pill = "" end
    setItem(getRow(n), g.id, link, name .. GREY .. "   +" .. g.bonus .. (g.mins and (" for " .. g.mins .. " min") or "") .. "|r", g.how, pill, "", have > 0 and "green" or nil, quality, true)
  end
  if #other > 0 then moreLine(state.fishGearAll, #other, "more for higher skill and the Extravaganza", "fishGearAll") end
  -- everything fishing can bring up
  local FL = RG.FISH_LOOT
  local idx = FL and RG.FishLootIndex()
  if idx then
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
    n = n + 1; setHeader(getRow(n), "Everything fishing can bring up")
    rows[n].tip = "Chances are per catch, from the game's fishing loot tables (WoW Forever's own numbers aren't published). Hover a row for every zone; click a pool to pin it on your map."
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
  n = n + 1; setHeader(getRow(n), "Fish other professions buy")
  for _, f in ipairs(RG.FISH_SELL) do
    n = n + 1
    local name, link, quality = itemName(f.id)
    setItem(getRow(n), f.id, link, name, f.note, "", RG.PriceText(f.id) or "", nil, quality, true)
  end
  -- lifetime
  local d = RG.db.fish
  if d and (d.total or 0) > 0 then
    local top = {}
    for id, c in pairs(d.caught or {}) do top[#top + 1] = { id = id, c = c } end
    table.sort(top, function(a, b) return a.c > b.c end)
    local parts = {}
    for i = 1, math.min(5, #top) do parts[#parts + 1] = (itemName(top[i].id) or "?") .. " " .. top[i].c end
    n = n + 1; setHeader(getRow(n), string.format("Since you installed Waypath+: %d catches", d.total))
    n = n + 1; setStep(getRow(n), "", table.concat(parts, "  ·  "), false, nil)
    rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil
  end
  return n
end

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
-- Settings: categories down the left, one control per setting (a switch, a choice, swatches, a slider)
-- ---------------------------------------------------------------------------
local INK = "|cffe8dcc2"
local function accentCode() return string.format("|cff%02x%02x%02x", math.floor(T.gold[1] * 255), math.floor(T.gold[2] * 255), math.floor(T.gold[3] * 255)) end
-- a short name and one line on what it does; the option's own (longer) label is the tooltip
local SETTING_TEXT = {
  tracker = { "Show the tracker", "The quest tracker at the side of your screen." },
  smart = { "Smart zone order", "The ordered guide picks the zone that suits your level, where you are and your quest log. Off: the route's own order." },
  trackerObjectives = { "Quest objectives", "Each quest's objectives under it, coloured by progress." },
  trackerFocus = { "Quest objectives: the quest I'm on", "Only the quest you're at, targeting or following lists its objectives." },
  trackerItems = { "Quest item buttons", "A button beside a quest whose item you use (a horn, a vial)." },
  trackerProfs = { "Profession steps", "Your professions' next step and the materials you're short of." },
  fishTracker = { "Fishing panel", "Your skill, lure and catches on the tracker while you fish." },
  dungeonHelper = { "Dungeon upgrades", "In a dungeon, the upgrades it can drop for you, by boss." },
  trackerLocked = { "Lock in place", "So it can't be dragged by accident." },
  routeGuide = { "Leveling route", "A step-by-step route on the Route tab and in the tracker; the arrow follows its steps." },
  smartStepOrder = { "Steps you've started first", "In a zone, the step with quests you already have, or the one you're standing at, comes first. Off: the guide's order." },
  profQuests = { "Profession starter quests", "Puts quests like Camping 101 and Craftsman's Writ in the route." },
  autoQuest = { "Accept and hand in quests", "Automatically. Hold Shift at a quest giver to pause it." },
  autoReward = { "Pick quest rewards", "When one reward is clearly the best for you." },
  rewardPicker = { "Highlight the best reward", "Marks the reward to take when you choose it yourself." },
  newQuests = { "New quests nearby", "Quests you can pick up close to you, on the tracker." },
  nameplateAlert = { "Quest mobs nearby", "Tells you when a mob you need for a quest shows up." },
  targetMacro = { "Quest target macro", "Keeps a WaypathTarget macro up to date with the quest mobs you still need. Put it on a bar from /macro and bind a key: targeting reaches farther than nameplates." },
  questUpgradeMarks = { "Mark upgrade rewards", "Quests whose reward is an upgrade, on the tracker, the route and the quest log." },
  shareObjective = { "Share my objective", "Tells your party what you're working on." },
  arrow = { "Arrow to my map pin", "The arrow points at the pin you put on the map (/wp way 45 60)." },
  autoArrow = { "Arrow follows the route", "The arrow moves on to your next route step by itself." },
  smartPlan = { "Plan the quest trip", "The arrow picks the best next stop for the quests in your log." },
  mapClicks = { "Map clicks move the arrow", "Quests picked on the map, minimap Ctrl-click, and Questie and TomTom pins." },
  spf = { "Walking directions", "From Shortest Path Forever, when it's installed." },
  travelTips = { "Travel tips", "How to get there when the guide sends you to another zone." },
  fpNudge = { "Flight path reminders", "When you walk past a flight path you haven't learned." },
  levelBanner = { "Level-up banner", "A banner when you level up." },
  levelReport = { "Level-up report", "One line on how long the level took and where the XP came from (/wp levels)." },
  efficiency = { "Efficiency tips", "Quests worth no XP, turn-ins to batch, rested XP." },
  talentReminder = { "Talent points", "A reminder when you have points to spend." },
  wellFed = { "Well Fed", "A reminder to eat for Well Fed (+5% XP while leveling)." },
  campReminder = { "Make camp", "A reminder to set up camp for the 1-hour camp buff." },
  sleepingBag = { "Sleeping Bag", "A line on the tracker when Well-Rested has 10 minutes left or has run out, while you level with the bag." },
  reminders = { "Blessings and Seals", "A reminder when one is missing." },
  stoneReminder = { "Sharpen my weapon", "A reminder to use a sharpening stone or weightstone." },
  ammoReminder = { "Buy ammo", "A reminder to buy arrows or bullets while you're in town." },
  weaponTips = { "Weapon skill tips", "When a weapon's skill is far behind, and where to learn a weapon type you just got." },
  tooltip = { "Scores on item tooltips", "How much better or worse an item is for you." },
  tooltipBest = { "Best for my level", "Item tooltips say how close an item is to the best for your level." },
  paperdoll = { "Scores on the character screen", "Upgrade scores on your Character window." },
  gearPanel = { "Gear status panel", "Beside the Character window." },
  bagArrows = { "Upgrade marks on bag icons", "Green: an upgrade for you. Light: a piece for your 2nd spec." },
  upgradeToast = { "Upgrade pop-up", "When you get a gear upgrade." },
  healSet = { "Collect a 2nd spec set", "Keeps a gear set for your 2nd spec (Gear, 2nd spec)." },
  specSwap = { "Swap gear with my spec", "Offers to swap gear when you change to or from your 2nd spec." },
  groupDuties = { "Group helper", "In a party: buff and aura reminders, shared quests, LFG posts." },
  groupAlerts = { "Group alerts", "A party member to dispel, or one about to die." },
  arcadeToasts = { "Friends' cards", "Shows cards your friends pull and show off." },
  fieldGuideToasts = { "Field Guide rares", "Tells you when a rare for your Field Guide is nearby." },
  mineReminder = { "Find Minerals", "A reminder to turn it on." },
  oreAlert = { "Ore alerts", "When you're near ore that still gives Mining skill." },
  herbAlert = { "Herb alerts", "When you're near herbs that still give Herbalism skill." },
  oreAlertAll = { "Alerts for every node", "Ore and herbs you can gather, even ones that no longer give skill." },
  profReminder = { "Trainers nearby", "A reminder to pick up professions when you're near their trainers." },
  profTips = { "Profession reminders", "A new ore or herb, train before the cap, gathering behind your level." },
  profTooltip = { "Profession tooltips", "How many your next steps need, and what your other characters hold." },
  profBuyButton = { "Buy materials button", "At a vendor, buys the materials for your next profession steps." },
  fishHud = { "Fishing HUD", "Your fishing buttons around one button (move it in Edit Mode)." },
  fishHudIdle = { "HUD when not fishing", "Keeps the HUD's middle button on screen when you're not fishing." },
  fishImmersive = { "Immersive fishing", "Hides the interface while you fish (move, Esc or Enter brings it back)." },
  fishSound = { "Loud bobber splash", "Music and ambience are muted while you fish." },
  fishRecast = { "Bobber gone alert", "A ding and a screen flash when it's time to cast again." },
  fishAutoLoot = { "Auto-loot", "While you fish." },
  fishDoubleRight = { "Double-right-click to cast", "Casts Fishing while you hold your pole." },
  fishCombatSwap = { "Weapons back in a fight", "When a fight starts while you hold your fishing pole." },
  fishCampTip = { "Fishing Rack reminder", "Set down your Fishing Rack or Hut when you start fishing." },
  sellJunk = { "Sell junk", "Sells grey items at vendors." },
  autoRepair = { "Repair", "Repairs your gear at vendors." },
  bagReminder = { "Bags filling up", "A warning before your bags are full." },
  sortButton = { "Sort button", "On your bags and bank." },
  profitWatch = { "Worth more on the AH", "A warning before you vendor something that sells for more at the Auction House." },
  autoScan = { "Scan prices", "When you open the Auction House." },
  sharePrices = { "Share prices", "With other Waypath+ players, on a hidden channel: theirs fill in where you have none." },
  ahProgress = { "Scan progress", "Above the Auction House while it scans." },
  minimap = { "Minimap button", "The Waypath+ button on the minimap." },
  sounds = { "Sounds", "For pop-ups." },
  quietErrors = { "Catch errors quietly", "See them with /wp errors." },
  sharePrompt = { "Share reminders", "Now and then, when you have finds to /wp share." },
  learnShare = { "Help improve the guide", "Shares your quest order and timing (no names) with other Waypath+ players." },
  tooltipAH = { "Prices on item tooltips", "What an item goes for on the Auction House, from your scans." },
}
local function refreshAll() if RG.RefreshTracker then RG.RefreshTracker() end; RG.RefreshUI() end
local function choiceOf(key, a, b) return { get = function() return RG.Opt(key) end, set = function(v) RG.db[key] = v; refreshAll() end, opts = { a, b } } end
-- the controls that aren't a plain on/off switch
local SPECIAL = {
  accent = { kind = "swatch", name = "Accent colour", desc = "Headings, highlights and the arrow. It changes at once; a little text keeps its old colour until /reload." },
  arrowSize = { kind = "slider", name = "Arrow size", desc = "Also: the mouse wheel over the arrow.", min = 50, max = 300, step = 10,
    get = function() return (RG.db.arrowScale or 1) * 100 end, set = function(v) if RG.SetArrowScale then RG.SetArrowScale(v / 100, true) end end },
  trackerSize = { kind = "slider", name = "Tracker size", desc = "Also: Ctrl + mouse wheel over the tracker.", min = 60, max = 160, step = 5,
    get = function() return (RG.db.trackerScale or 1) * 100 end, set = function(v) RG.db.trackerScale = v / 100; if RG.RefreshTracker then RG.RefreshTracker() end end },
  trackerAlpha = { kind = "slider", name = "Tracker background", desc = "How solid it is. Also: Alt + mouse wheel over the tracker.", min = 15, max = 95, step = 5,
    get = function() return (RG.db.trackerAlpha or 0.85) * 100 end, set = function(v) RG.db.trackerAlpha = v / 100; if RG.RefreshTracker then RG.RefreshTracker() end end },
  textSize = { kind = "slider", name = "Text size", desc = "The text in this window. Also: A- and A+ at the top.", min = 90, max = 170, step = 10, release = true,
    get = function() return (RG.db.textSize or 1.2) * 100 end, set = function(v) RG.db.textSize = v / 100; RG.RefreshUI() end },
  font = { kind = "choice", keys = { "trackerInter" }, name = "Tracker font", desc = "Waypath's modern font, or the game's own if the tracker's text ever looks blank." },
  spacing = { kind = "choice", keys = { "trackerRoomy" }, name = "Tracker spacing", desc = "The room between the tracker's lines." },
  length = { kind = "choice", keys = { "compactTracker" }, name = "Length", desc = "Short: quests near you first, the rest folded into a \"+ More\" row." },
  fight = { kind = "choice", keys = { "trackerFade", "trackerCombatFold" }, name = "In a fight", desc = "What the tracker does while you're in combat.",
    opts = { { "stay", "Stay" }, { "fade", "Fade" }, { "fold", "Fold up" } },
    get = function() return RG.Opt("trackerCombatFold") and "fold" or (RG.Opt("trackerFade") and "fade" or "stay") end,
    set = function(v) RG.db.trackerCombatFold = v == "fold"; RG.db.trackerFade = v == "fade"; refreshAll() end },
  routeStyle = { kind = "cards", name = "What to follow", desc = "Ordered Guide Zone Quests My Quest Log. Also: the menu at the top of the tracker.",
    opts = {
      { "guide", "Ordered Guide", "The full route, zone by zone, with every step. The tracker shows the route." },
      { "zone", "Zone Quests", "One zone's route: the zone you're in, or one you pick at the top of the tracker. The tracker shows the route." },
      { "log", "My Quest Log", "Only the quests you have; new ones join as you pick them up. The tracker shows your quests." } },
    get = function() return RG.RouteMode and RG.RouteMode() or "log" end,
    set = function(v) if RG.SetRouteMode then RG.SetRouteMode(v, true) end; refreshAll() end },
  -- one control for what used to be two or three switches (the options underneath are the same ones)
  objectives = { kind = "choice", name = "Quest objectives", desc = "Each quest's objectives under it on the tracker, coloured by progress.", keys = { "trackerObjectives", "trackerFocus" },
    opts = { { "none", "One line per quest" }, { "one", "The quest I'm on", "Only the quest you're at, targeting or following lists its objectives." }, { "all", "Every quest" } },
    get = function() return (not RG.Opt("trackerObjectives")) and "none" or (RG.Opt("trackerFocus") and "one" or "all") end,
    set = function(v) RG.db.trackerObjectives = v ~= "none"; if v ~= "none" then RG.db.trackerFocus = v == "one" end; refreshAll() end },
  levelUp = { kind = "choice", name = "Level-up", desc = "A banner when you level up, and one line on how long the level took and where the XP came from (/wp levels).", keys = { "levelBanner", "levelReport" },
    opts = { { "off", "Off" }, { "banner", "Banner" }, { "report", "Report" }, { "both", "Both" } },
    get = function() local b, r = RG.Opt("levelBanner"), RG.Opt("levelReport"); return b and (r and "both" or "banner") or (r and "report" or "off") end,
    set = function(v) RG.db.levelBanner = (v == "banner" or v == "both"); RG.db.levelReport = (v == "report" or v == "both"); refreshAll() end },
  tipScores = { kind = "choice", name = "Scores on item tooltips", desc = "How much better or worse an item is for you, and how close it is to the best for your level.", keys = { "tooltip", "tooltipBest" },
    opts = { { "off", "Off" }, { "score", "Score" }, { "best", "Score and best for my level" } },
    get = function() return (not RG.Opt("tooltip")) and "off" or (RG.Opt("tooltipBest") and "best" or "score") end,
    set = function(v) RG.db.tooltip = v ~= "off"; if v ~= "off" then RG.db.tooltipBest = v == "best" end; refreshAll() end },
  nodeAlerts = { kind = "choice", name = "Ore and herb alerts", desc = "When you're near ore or herbs you can gather.", keys = { "oreAlert", "herbAlert", "oreAlertAll" },
    opts = { { "off", "Off" }, { "skill", "Ones that give skill" }, { "all", "Every node", "Even ones that no longer give skill." } },
    get = function() return (not RG.Opt("oreAlert") and not RG.Opt("herbAlert")) and "off" or (RG.Opt("oreAlertAll") and "all" or "skill") end,
    set = function(v) RG.db.oreAlert = v ~= "off"; RG.db.herbAlert = v ~= "off"; if v ~= "off" then RG.db.oreAlertAll = v == "all" end; refreshAll() end },
  -- things to do, beside the settings they belong to
  resetLook = { kind = "action", name = "Reset the look", desc = "Colour, sizes, font and spacing go back to how they came.", button = "Reset",
    run = function()
      for _, key in ipairs({ "arrowScale", "trackerScale", "trackerAlpha", "textSize", "trackerInter", "trackerRoomy" }) do RG.db[key] = nil end
      if RG.SetArrowScale then RG.SetArrowScale(1, true) end
      if RG.SetAccent then RG.SetAccent("brass", true) end
      refreshAll()
    end },
  moveMode = { kind = "action", name = "Move pop-ups and on-screen pieces", desc = "Closes this window and outlines every Waypath+ piece in green (the tracker, the arrow, alerts, the fishing HUD): drag each where you want it, then click Done at the top of the screen. Also: /wp move, or the game's Edit Mode.", button = "Place them",
    run = function()
      if InCombatLockdown and InCombatLockdown() then RG.Print("Not during a fight: try again once it's over.") return end
      if frame then frame:Hide() end
      if RG.MoveMode then RG.MoveMode(true) end
    end },
  showErrors = { kind = "action", name = "Show Waypath+ errors", desc = function() return (RG.db.errors and #RG.db.errors or 0) .. " caught. Opens a window you can copy from." end, button = "Show",
    run = function() if RG.ShowErrors then RG.ShowErrors() end end },
  trackerReset = { kind = "action", name = "Move the tracker back", desc = "Puts the on-screen tracker back on the right side at its normal size.", button = "Move it back",
    run = function()
      RG.db.trackerPos = nil; RG.db.trackerScale = nil; RG.db.trackerWidth = nil; RG.db.trackerMaxH = nil
      if WaypathTracker then WaypathTracker:ClearAllPoints(); WaypathTracker:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -260) end
      refreshAll()
    end },
  swapGear = { kind = "action", name = "Swap to 2nd spec gear / back", desc = "Swap between your 2nd spec's set and your main gear (pick the spec under Gear, 2nd spec).", button = "Swap",
    run = function() if RG.SwapGear then RG.SwapGear() end end },
  fishLink = { kind = "action", name = "Fishing switches", desc = "The HUD, immersive fishing, the bobber alerts, auto-loot and the rest are on the Fishing & cooking page, under Your fishing tools.", button = "Open the page",
    run = function() state.fishToolsWant = true; RG.ShowTab("fish") end },
}
-- the fishing switches: on Professions, Fishing & cooking (and the settings' search still finds them)
local FISH_SWITCHES = { "fishHud", "fishHudIdle", "fishImmersive", "fishSound", "fishRecast", "fishAutoLoot", "fishDoubleRight", "fishCombatSwap", "fishCampTip" }
do
  local f = choiceOf("trackerInter", { true, "Modern" }, { false, "Game font" }); for k, v in pairs(f) do SPECIAL.font[k] = v end
  local s = choiceOf("trackerRoomy", { false, "Compact" }, { true, "Roomy" }); for k, v in pairs(s) do SPECIAL.spacing[k] = v end
  local l = choiceOf("compactTracker", { true, "Short" }, { false, "Everything" }); for k, v in pairs(l) do SPECIAL.length[k] = v end
end
-- options a control above stands for (they get no switch of their own)
local COVERED = {}
for _, sp in pairs(SPECIAL) do for _, k in ipairs(sp.keys or {}) do COVERED[k] = true end end
for _, k in ipairs(FISH_SWITCHES) do COVERED[k] = true end
-- the categories, in order; "#..." is a heading, "@..." a control from SPECIAL, anything else an option's switch
local SETTING_CATS = {
  { "look", "Look", { "#Colours", "@accent", "#Sizes and places", "@arrowSize", "@trackerSize", "@trackerAlpha", "@textSize", "@moveMode", "#Text", "@font", "@spacing", "@resetLook",
    "#The add-on", "minimap", "sounds", "quietErrors", "@showErrors", "sharePrompt", "learnShare" } },
  { "tracker", "Tracker", { "#What it follows", "@routeStyle", "routeGuide", "smart", "smartStepOrder", "profQuests",
    "#What it shows", "tracker", "@objectives", "trackerItems", "trackerProfs", "fishTracker", "dungeonHelper",
    "#How it behaves", "@length", "@fight", "trackerLocked", "@trackerReset" } },
  { "quests", "Quests & travel", { "#Questing", "autoQuest", "autoReward", "rewardPicker", "questUpgradeMarks",
    "#Finding quests and mobs", "newQuests", "nameplateAlert", "targetMacro",
    "#The arrow", "autoArrow", "smartPlan", "arrow", "mapClicks", "spf",
    "#Travel", "travelTips", "fpNudge" } },
  { "remind", "Reminders", { "#Leveling", "@levelUp", "efficiency", "talentReminder", "wellFed", "campReminder", "sleepingBag",
    "#Your class", "reminders", "stoneReminder", "ammoReminder", "weaponTips",
    "#In a group", "groupDuties", "groupAlerts", "shareObjective",
    "#Cards", "arcadeToasts", "fieldGuideToasts" } },
  { "gear", "Gear", { "#Scores", "@tipScores", "paperdoll", "gearPanel", "bagArrows", "upgradeToast", "#2nd spec", "healSet", "specSwap", "@swapGear" } },
  { "prof", "Professions & fishing", { "#Gathering", "mineReminder", "@nodeAlerts",
    "#Professions", "profReminder", "profTips", "profTooltip", "profBuyButton",
    "#Fishing", "@fishLink" } },
  { "bags", "Bags & Auction House", { "#Bags and vendors", "sellJunk", "autoRepair", "bagReminder", "sortButton", "#Auction House", "profitWatch", "tooltipAH", "autoScan", "sharePrices", "ahProgress" } },
  { "char", "This character", {}, sep = true },
}
RG.SETTING_CATS = SETTING_CATS
--- Where an option is set now, for the search: its category's key and name; "fish" for the switches on the Fishing page.
function RG.SettingHome(key)
  for _, k in ipairs(FISH_SWITCHES) do if k == key then return "fish", "Fishing & cooking" end end
  for _, c in ipairs(SETTING_CATS) do
    for _, e in ipairs(c[3]) do
      if e == key then return c[1], c[2] end
      local sp = e:sub(1, 1) == "@" and SPECIAL[e:sub(2)]
      if sp then
        if e == "@" .. key then return c[1], c[2] end
        for _, k in ipairs(sp.keys or {}) do if k == key then return c[1], c[2] end end
      end
    end
  end
end

-- the row's own controls (made once per row, hidden by hideAll)
local function ctlOf(r)
  local c = rawget(r, "ctl")
  if not c then c = {}; r.ctl = c end
  return c
end
-- a setting's name and the line under it, wrapped to `width`; returns their height (placed by the caller)
local function labelText(r, name, desc, width)
  font(r.title, FONT_SEMI, sz(13.5)); font(r.sub, FONT_NUM, sz(12))
  r.title:SetText(INK .. name .. "|r"); r.title:Show()
  r.sub:SetTextColor(T.dim[1], T.dim[2], T.dim[3], 1)
  local hasDesc = desc and desc ~= ""
  r.sub:SetText(hasDesc and desc or ""); r.sub:SetShown(hasDesc and true or false)
  local th = fitText(r.title, width)
  local sh = hasDesc and fitText(r.sub, width) or 0
  r.sub:ClearAllPoints(); r.sub:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -3)
  return th + (hasDesc and (sh + 3) or 0)
end
local function placeLabel(r, top) r.title:ClearAllPoints(); r.title:SetPoint("TOPLEFT", r, "TOPLEFT", PADX, -top) end
local function card(r, hover)
  hideAll(r); r.itemID, r.link = nil, nil
  r:SetBackdrop(nil); setGlow(r, false)
  ruleAt(r)
  r.hl:SetShown(hover and true or false)
end

-- on/off: the name, what it does, and a switch on the right; click anywhere on the row
local function setToggle(r, name, desc, on, onClick, tip)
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
  -- (what it does is on the line under its name, always: there's no panel to point at)
  local h = labelText(r, name, desc, CW - 2 * PADX - swW - 24)
  r.h = math.max(sz(44), math.ceil(h + sz(9) * 2))
  placeLabel(r, (r.h - h) / 2)
  r.onClick = onClick; r.tip = tip
  r:Show()
end

-- a row of buttons, one picked (filled with the accent); `box` is the frame they sit in
local function segButtons(box, opts, cur, onPick)
  box.btns = box.btns or {}
  local x, pad, h = 3, sz(12), sz(26)
  for i, o in ipairs(opts) do
    local b = box.btns[i]
    if not b then
      b = CreateFrame("Button", nil, box)
      b.t = b:CreateFontString(nil, "OVERLAY"); b.t:SetPoint("CENTER", 0, 0)
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.06)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      box.btns[i] = b
    end
    local picked = o[1] == cur
    -- the Arena's buttons: the picked one brown with a gold edge and gold text
    font(b.t, picked and FONT_SEMI or FONT_BODY, sz(12)); b.t:SetText(o[2])
    if picked then b.t:SetTextColor(unpack(T.title)) else b.t:SetTextColor(T.dim[1], T.dim[2], T.dim[3], 1) end
    local w = math.ceil(b.t:GetStringWidth() or 40) + pad * 2
    b:SetSize(w, h); b:ClearAllPoints(); b:SetPoint("LEFT", box, "LEFT", x, 0)
    if picked then tile(b, T.raised, T.gold) else tile(b, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }) end
    local val = o[1]
    b:SetScript("OnClick", function() if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115) end; onPick(val) end)
    b:SetScript("OnEnter", o[3] and function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(o[3], 1, 1, 1, 1, true); GameTooltip:Show() end or nil)
    b:Show()
    x = x + w + 2
  end
  for i = #opts + 1, #box.btns do box.btns[i]:Hide() end
  box:SetSize(x + 1, h + 6)
  tile(box, T.side, T.edge)
end

-- pick one of a few: the name, what it does, and a segmented control (under the text when the window is narrow)
local function setChoice(r, name, desc, opts, cur, onPick)
  card(r, false); r.kind = "choice"
  local c = ctlOf(r)
  if not c.seg then c.seg = CreateFrame("Frame", nil, r) end
  segButtons(c.seg, opts, cur, onPick)
  local gw, gh = c.seg:GetWidth(), c.seg:GetHeight()
  local textW = CW - 2 * PADX - gw - 24
  local stacked = textW < sz(200)
  if stacked then textW = CW - 2 * PADX end
  local h = labelText(r, name, desc, textW)
  local pad = sz(9)
  c.seg:ClearAllPoints()
  if stacked then
    r.h = math.ceil(pad + h + 8 + gh + pad)
    placeLabel(r, pad); c.seg:SetPoint("TOPLEFT", r, "TOPLEFT", PADX, -(pad + h + 8))
  else
    r.h = math.max(sz(46), math.ceil(math.max(h, gh) + pad * 2))
    placeLabel(r, (r.h - h) / 2); c.seg:SetPoint("RIGHT", r, "RIGHT", -PADX, 0)
  end
  c.seg:Show(); r:Show()
end

-- something to do: the name, what it does, and a button on the right (click it, or anywhere on the row)
local function setAction(r, name, desc, label, fn)
  card(r, true); r.kind = "action"
  local c = ctlOf(r)
  if not c.act then
    c.act = CreateFrame("Button", nil, r, "BackdropTemplate")
    c.act.t = c.act:CreateFontString(nil, "OVERLAY"); c.act.t:SetPoint("CENTER", 0, 0)
    local hl = c.act:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 1, 1, 0.07)
  end
  local b = c.act
  font(b.t, FONT_DISP, sz(12.5)); b.t:SetText(label or "Run"); b.t:SetTextColor(T.subT[1], T.subT[2], T.subT[3], 1)
  b:SetSize(math.ceil(b.t:GetStringWidth() or 30) + sz(24), sz(26))
  tile(b, T.raised, T.edge)
  b:ClearAllPoints(); b:SetPoint("RIGHT", r, "RIGHT", -PADX, 0)
  b:SetScript("OnClick", function() if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115) end; if fn then fn() end end)
  b:Show()
  local h = labelText(r, name, desc, CW - 2 * PADX - b:GetWidth() - 24)
  r.h = math.max(sz(44), math.ceil(h + sz(9) * 2))
  placeLabel(r, (r.h - h) / 2)
  r.onClick = fn
  r:Show()
end

-- colour swatches: click one and it's picked (a ring round it)
local function setSwatches(r, name, desc, list, cur, onPick)
  card(r, false); r.kind = "swatch"
  local c = ctlOf(r)
  if not c.swatch then c.swatch = CreateFrame("Frame", nil, r); c.swatch.btns = {} end
  local box = c.swatch
  local pad = sz(12)
  local h = labelText(r, name, desc, CW - 2 * PADX)
  placeLabel(r, pad)
  local bw, bh, disc = sz(72), sz(54), sz(24)
  local perRow = math.max(1, math.floor((CW - 2 * PADX) / bw))
  local MEDIA = "Interface\\AddOns\\Waypath\\Media\\"
  for i, s in ipairs(list) do
    local b = box.btns[i]
    if not b then
      b = CreateFrame("Button", nil, box)
      b.ring = b:CreateTexture(nil, "ARTWORK"); b.ring:SetTexture(MEDIA .. "Ring")
      b.disc = b:CreateTexture(nil, "OVERLAY"); b.disc:SetTexture(MEDIA .. "Disc")
      b.t = b:CreateFontString(nil, "OVERLAY")
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.04)
      box.btns[i] = b
    end
    local picked = s[1] == cur
    b:SetSize(bw, bh); b:ClearAllPoints()
    b:SetPoint("TOPLEFT", box, "TOPLEFT", ((i - 1) % perRow) * bw, -math.floor((i - 1) / perRow) * bh)
    b.disc:SetSize(disc, disc); b.disc:ClearAllPoints(); b.disc:SetPoint("TOP", b, "TOP", 0, -sz(6)); b.disc:SetVertexColor(s[3], s[4], s[5], 1)
    b.ring:SetSize(disc + sz(10), disc + sz(10)); b.ring:ClearAllPoints(); b.ring:SetPoint("CENTER", b.disc, "CENTER", 0, 0)
    b.ring:SetVertexColor(T.text[1], T.text[2], T.text[3], 1); b.ring:SetShown(picked)
    font(b.t, picked and FONT_SEMI or FONT_BODY, sz(11)); b.t:SetText(s[2]); b.t:ClearAllPoints(); b.t:SetPoint("TOP", b.disc, "BOTTOM", 0, -sz(7))
    b.t:SetTextColor(unpack(picked and T.text or T.dim))
    local key = s[1]
    b:SetScript("OnClick", function() onPick(key) end)
    b:Show()
  end
  for i = #list + 1, #box.btns do box.btns[i]:Hide() end
  local lines = math.ceil(#list / perRow)
  box:SetSize(perRow * bw, lines * bh)
  box:ClearAllPoints(); box:SetPoint("TOPLEFT", r, "TOPLEFT", PADX - sz(24), -(pad + h + sz(6))); box:Show()
  r.h = math.ceil(pad + h + sz(6) + lines * bh + pad - sz(4))
  r:Show()
end

-- a slider with its value on the right; `spec` has min, max, step, get, set (and release: apply on letting go)
local function setSlider(r, name, desc, spec)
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
  font(c.slVal, FONT_SEMI, sz(13)); c.slVal:SetText(v .. "%"); c.slVal:SetTextColor(unpack(T.gold)); c.slVal:SetJustifyH("RIGHT"); c.slVal:SetWidth(sz(52))
  local labelW = sz(230)
  local stacked = CW - 2 * PADX - labelW - sz(52) - 40 < sz(120)
  local h = labelText(r, name, desc, stacked and (CW - 2 * PADX) or labelW)
  local pad = sz(9)
  s:ClearAllPoints(); c.slVal:ClearAllPoints()
  if stacked then
    r.h = math.ceil(pad + h + 10 + sz(20) + pad)
    placeLabel(r, pad)
    s:SetPoint("TOPLEFT", r, "TOPLEFT", PADX, -(pad + h + 10)); s:SetPoint("RIGHT", r, "RIGHT", -(PADX + sz(52) + 12), 0)
    c.slVal:SetPoint("RIGHT", r, "RIGHT", -PADX, 0); c.slVal:SetPoint("TOP", s, "TOP", 0, 0)
  else
    r.h = math.max(sz(48), math.ceil(h + pad * 2))
    placeLabel(r, (r.h - h) / 2)
    s:SetPoint("LEFT", r, "LEFT", PADX + labelW + 20, 0); s:SetPoint("RIGHT", r, "RIGHT", -(PADX + sz(52) + 12), 0)
    c.slVal:SetPoint("RIGHT", r, "RIGHT", -PADX, 0)
  end
  s:Show(); c.slVal:Show(); r:Show()
end

-- big choices with a paragraph each, side by side (stacked when the window is narrow): the route style
local function setCards(r, list, cur, onPick, dim)
  hideAll(r); r.itemID, r.link = nil, nil
  r.kind = "cards"; r:SetBackdrop(nil); r.hl:Hide()
  local c = ctlOf(r)
  -- (its own key: a row that held picture cards has a "cards" container of another kind)
  if not c.styleCards then c.styleCards = CreateFrame("Frame", nil, r); c.styleCards.btns = {} end
  local box = c.styleCards
  local n, gapX = #list, -1
  local full = CW - 2 * PADX
  local across = full >= n * sz(160)
  local cw = across and math.floor((full - (n - 1) * gapX) / n) or full
  local hs = {}
  for i, o in ipairs(list) do
    local b = box.btns[i]
    if not b then
      b = CreateFrame("Button", nil, box)
      b.t = b:CreateFontString(nil, "OVERLAY"); b.t:SetJustifyH("LEFT")
      b.tag = b:CreateFontString(nil, "OVERLAY")
      b.body = b:CreateFontString(nil, "OVERLAY"); b.body:SetJustifyH("LEFT"); b.body:SetJustifyV("TOP")
      b.stripe = b:CreateTexture(nil, "ARTWORK"); b.stripe:SetWidth(3); b.stripe:SetPoint("TOPLEFT", 6, -11); b.stripe:SetPoint("BOTTOMLEFT", 6, 11)
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 3, -3); hl:SetPoint("BOTTOMRIGHT", -3, 3); hl:SetColorTexture(1, 1, 1, 0.05)
      box.btns[i] = b
    end
    local picked = o[1] == cur
    pickTile(b, picked)   -- like the Arena's opponent picker
    b.stripe:Hide()
    font(b.t, FONT_DISP, sz(14.5)); b.t:SetText((picked and "|cfff5d173" or INK) .. o[2] .. "|r")
    b:SetFrameLevel(box:GetFrameLevel() + (picked and 2 or 1))
    font(b.tag, FONT_BODY, sz(10.5)); b.tag:SetText(picked and (accentCode() .. "in use|r") or ""); b.tag:ClearAllPoints(); b.tag:SetPoint("TOPRIGHT", b, "TOPRIGHT", -14, -sz(15))
    font(b.body, FONT_NUM, sz(12)); b.body:SetText(o[3]); b.body:SetTextColor(unpack(T.dim))
    b.t:ClearAllPoints(); b.t:SetPoint("TOPLEFT", b, "TOPLEFT", 18, -sz(13))
    local th = fitText(b.t, cw - 36 - (picked and (b.tag:GetStringWidth() + 8) or 0))
    local bh = fitText(b.body, cw - 36)
    b.body:ClearAllPoints(); b.body:SetPoint("TOPLEFT", b.t, "BOTTOMLEFT", 0, -sz(6))
    hs[i] = math.ceil(sz(13) + th + sz(6) + bh + sz(14))
    b:SetAlpha(dim and 0.55 or 1)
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
  r.h = across and maxH or (y - gapX)
  box:SetSize(full, r.h); box:ClearAllPoints(); box:SetPoint("TOPLEFT", r, "TOPLEFT", PADX, 0); box:Show()
  r:Show()
end

SET.toggle, SET.choice, SET.action, SET.text = setToggle, setChoice, setAction, SETTING_TEXT

-- every word you type must appear somewhere (any order) in the setting, its description or its category
local function settingMatches(hay, q, any)
  hay = hay:lower()
  for w in q:gmatch("%S+") do
    local hit = hay:find(w, 1, true)
    if any and hit and #w > 2 then return true end
    if not any and not hit then return false end
  end
  return not any
end

local function renderCharacter(n)
  local function action(label, sub, fn)
    n = n + 1
    setAction(getRow(n), label, sub, "Run", fn)
  end
  -- this character's profile
  local mode = RG.CharMode and RG.CharMode()
  local isMain = RG.IsMain and RG.IsMain()
  n = n + 1; setHeader(getRow(n), "This character  ·  " .. (UnitName("player") or "") .. "  ·  " .. (mode == "alt" and "bank alt" or "own profile") .. (isMain and ", your main" or ""))
  if mode == "alt" then
    action("Give this character its own profile", "Turns off bank alt mode: the full leveling guide with this character's own settings and progress (reloads)", function() RG.SetCharMode("profile"); ReloadUI() end)
  else
    action("Make this character a bank alt", "No leveling guide here: a shopping list of quest items to buy and mail to " .. (RG.MainName() or "your main") .. ", plus the vendor and mailbox helpers (reloads)", function() RG.SetCharMode("alt"); ReloadUI() end)
    if not isMain then action("Make this my main", "Your bank alts buy and mail for this character", function() RG.db.main = RG.PlayerKey(); RG.Print(UnitName("player") .. " is now your main."); RG.RefreshUI() end) end
  end
  action(RG.CardsOnly() and "Turn Cards only off" or "Cards only mode", RG.CardsOnly() and "Brings the guide, tracker and helpers back (reloads)" or "Turns off the guide, tracker, arrow and every helper and pop-up: only the trading cards, packs and Arena stay (reloads)", function()
    RG.SetCardsOnly(not RG.CardsOnly())
    if ReloadUI then ReloadUI() end
  end)
  action("Start this character over", "A brand new, empty profile for this character: settings back to defaults, route, quests and plans cleared (reloads; asks first)", function()
    if StaticPopupDialogs and StaticPopup_Show then
      StaticPopupDialogs.WAYPATH_RESET_PROFILE = { text = "Start " .. (UnitName("player") or "this character") .. " over with a brand new Waypath+ profile?\n\nIts settings, ticked steps, quests and plans are cleared. Other characters and Auction House prices aren't touched.",
        button1 = YES or "Yes", button2 = NO or "No", OnAccept = function() RG.ResetProfile() end, timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3 }
      StaticPopup_Show("WAYPATH_RESET_PROFILE")
    end
  end)
  local others = {}
  for _, c in ipairs(RG.KnownChars and RG.KnownChars() or {}) do
    if c.key ~= RG.PlayerKey() then others[#others + 1] = c.key:match("^(.-)%-") .. (c.mode == "alt" and " (bank alt)" or "") .. ((RG.db.main == c.key) and " (main)" or "") end
  end
  if #others > 0 then
    n = n + 1
    setStep(getRow(n), "", GREY .. "Your other characters: " .. table.concat(others, ", ") .. "|r", false, nil)
    rows[n].iconBorder:Hide(); rows[n].icon:Hide(); rows[n].tip = nil; rows[n].hl:Hide()
  end
  n = n + 1; setHeader(getRow(n), "Actions")
  action("Run setup again", "Help level, professions, automation and extras, in six short pages", function() if RG.ShowSetup then RG.ShowSetup() end end)
  action("Reset ticked tasks", "Untick every route task you ticked by hand", function() RG.db.stepsDone = {}; RG.RefreshUI(); if RG.RefreshTracker then RG.RefreshTracker() end; RG.Print("Ticked tasks reset.") end)
  action("Abandon grey quests", "Drops quests too low to give useful XP (asks first)", function() if RG.AbandonGreyQuests then RG.AbandonGreyQuests() end end)
  return n
end

local function renderSettings()
  local n = 0
  local byKey, used = {}, {}
  for _, o in ipairs(RG.OPTIONS or {}) do byKey[o.key] = o end
  for _, cat in ipairs(SETTING_CATS) do for _, k in ipairs(cat[3]) do used[k] = true end end
  -- any option no category names yet goes at the end of Look, so nothing is ever missing
  local extra = {}
  for _, o in ipairs(RG.OPTIONS or {}) do if not used[o.key] and not COVERED[o.key] then extra[#extra + 1] = o.key; used[o.key] = true end end
  local function itemsOf(cat)
    if cat[1] ~= "look" or #extra == 0 then return cat[3] end
    local t = {}
    for _, k in ipairs(cat[3]) do t[#t + 1] = k end
    t[#t + 1] = "#Other"
    for _, k in ipairs(extra) do t[#t + 1] = k end
    return t
  end
  local function nameOf(k)
    if k:sub(1, 1) == "@" then
      local s = SPECIAL[k:sub(2)]
      local d = s and s.desc or ""
      if type(d) == "function" then d = d() end
      return s and s.name or k, d
    end
    local tx, o = SETTING_TEXT[k], byKey[k]
    if tx then return tx[1], tx[2] end
    return o and o.label or k, ""
  end
  -- one setting's row
  local function draw(k)
    if k:sub(1, 1) == "@" then
      local id = k:sub(2)
      local s = SPECIAL[id]
      if not s then return end
      local name, desc = nameOf(k)
      if s.kind == "swatch" then
        local list, cur = {}, RG.db.accent or "brass"
        for _, key in ipairs(RG.ACCENT_ORDER or {}) do local a = RG.ACCENTS[key]; if a then list[#list + 1] = { key, a[1], a[2], a[3], a[4] } end end
        n = n + 1; setSwatches(getRow(n), name, desc, list, cur, function(v) RG.SetAccent(v, true) end)
      elseif s.kind == "slider" then
        n = n + 1; setSlider(getRow(n), name, desc, s)
      elseif s.kind == "choice" then
        n = n + 1; setChoice(getRow(n), name, desc, s.opts, s.get(), s.set)
      elseif s.kind == "action" then
        n = n + 1; setAction(getRow(n), name, desc, s.button, s.run)
      elseif s.kind == "cards" then
        if (state.search or "") ~= "" then n = n + 1; setHeader(getRow(n), s.name) end   -- (on its own page the heading above already says it)
        n = n + 1; setCards(getRow(n), s.opts, s.get(), s.set, false)
      end
      return
    end
    local o = byKey[k]
    if not o then return end
    local name, desc = nameOf(k)
    local on = RG.Opt(k)
    n = n + 1
    setToggle(getRow(n), name, desc, on, function()
      RG.db[k] = not on
      if k == "minimap" and RG.MinimapButton then RG.MinimapButton() end
      if k == "fishHud" or k == "fishHudIdle" then if RG.FishHUDRefresh then RG.FishHUDRefresh(true) end end
      refreshAll()
    end, (o.label ~= name and o.label ~= desc) and (INK .. name .. "|r\n" .. o.label) or nil)
  end
  local q = state.search and state.search:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
  if q ~= "" then
    -- a search looks through every category (and the fishing switches, which live on the Fishing page): what has
    -- every word, else what has any of them
    local function collect(any)
      local hits = {}
      local function scan(title, keys)
        local list = {}
        for _, k in ipairs(keys) do
          if k:sub(1, 1) ~= "#" then
            local name, desc = nameOf(k)
            local o = byKey[k]
            local words = title .. " " .. name .. " " .. desc .. " " .. k .. " " .. (o and o.label or "")
            local sp = k:sub(1, 1) == "@" and SPECIAL[k:sub(2)]
            for _, opt in ipairs(sp and sp.opts or {}) do words = words .. " " .. tostring(opt[2]) end
            for _, ok in ipairs(sp and sp.keys or {}) do words = words .. " " .. ok .. " " .. ((byKey[ok] and byKey[ok].label) or "") end
            if settingMatches(words, q, any) then list[#list + 1] = k end
          end
        end
        if #list > 0 then hits[#hits + 1] = { title, list } end
      end
      for _, cat in ipairs(SETTING_CATS) do scan(cat[2], itemsOf(cat)) end
      scan("Fishing  \194\183  also on the Fishing & cooking page", FISH_SWITCHES)
      return hits
    end
    local hits = collect(false)
    if #hits == 0 then hits = collect(true) end
    if #hits == 0 then n = n + 1; setHeader(getRow(n), "No settings match \"" .. state.search .. "\"") end
    for _, h in ipairs(hits) do
      n = n + 1; setHeader(getRow(n), h[1])
      for _, k in ipairs(h[2]) do draw(k) end
    end
    return n
  end
  local catKey = RG.db.settingsCat or "look"
  local cat
  for _, c in ipairs(SETTING_CATS) do if c[1] == catKey then cat = c end end
  cat = cat or SETTING_CATS[1]
  -- (the categories are a list at the left of the page; a window too narrow for it gets them as chips)
  if not state.catsOn then
    local list = {}
    for _, c in ipairs(SETTING_CATS) do
      list[#list + 1] = { c[2], on = c == cat, fn = function()
        RG.db.settingsCat = c[1]
        if RG.UIKit.scrollTop then RG.UIKit.scrollTop() end
        RG.RefreshUINow()
      end }
    end
    n = n + 1; RG.UIChips(getRow(n), list)
  end
  if cat[1] == "char" then return renderCharacter(n) end
  for _, k in ipairs(itemsOf(cat)) do
    if k:sub(1, 1) == "#" then n = n + 1; setHeader(getRow(n), k:sub(2)) else draw(k) end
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
  route = { "Leveling Route", "Your path from your starting zone to 60" },
  guide = { "Gear Guide", "Upgrades for your spec by level, and where they come from" },
  gear  = { "My Gear", "What you're wearing and what to chase next" },
  prof  = { "Professions", "Where you are in each profession, what you still need, and where to go for it" },
  settings = { "Settings", "How Waypath+ looks and what it does for you, by category" },
  gold  = { "Gold", "What to sell, what things cost, and up-to-date ways to make money" },
  camp  = { "Camping", "Campfire buffs, what to place, and the camp steps along your route" },
  dungeons = { "Dungeon Quests", "Collect a dungeon's quests, and the quests that lead to them, before you run it" },
  keys = { "Dungeon Keys", "The keys dungeons need, which you have, and the way to each" },
  flights = { "Flight Paths", "Every flight master for your faction: click one and Waypath+ guides you there" },
  raidprep = { "Raid Prep", "What a raid asks of you before you can enter it, quest by quest" },
  misc = { "Misc", "Quest lines off the route that are worth knowing about, and what each gives you" },
  fish  = { "Fishing & Cooking", "Where to fish for your skill, ranks, gear, and fish that level your Cooking" },
  mail  = { "Bank Alt", "Quest items to buy and mail instead of farming" },
  cards = { "Cards", "Collect cards from the world and duel with them in Waypath Arena" },
  group = { "Group Play", "How grouping is going, your class duties, shared quests and finding a group" },
  spec  = { "2nd Spec", "Pick any spec of your class: how to play it and the gear to collect for it" },
  raid  = { "Raid & Tier", "Your best raid upgrades, every tier set and the way to each piece" },
}
-- a sub-tab's name on its button (the Route tab is the level 60 page at 60)
local function subName(sub)
  if sub == "route" and (UnitLevel("player") or 1) >= 60 then return "Level 60" end
  return SUBLABEL[sub] or sub
end
-- ---------------------------------------------------------------------------
-- The window: one dark sheet. A rail at the left (you, the four sections, your satchel, Settings); a top bar with the
-- section's name and the search for everything; the section's pages as underlined tabs with the page's tools beside
-- them; the list; a panel at the right for the thing picked on that page, with its buttons; the quick switches at the
-- foot (no line of hints there: it was a lot of small print that nobody needed). Hairlines part the regions: nothing
-- is boxed.
-- ---------------------------------------------------------------------------
-- TOP_H: the top bar. TAB_H: the tabs and tools under it. HERO_H: the strip over a page that has one (where you're
-- heading, with the page's buttons). ACT_H: the row of buttons at the foot of a page with no panel or strip.
local PAD, HEAD_TOP, TAB_H, FOOT_H, ACT_H, SHOW_W = 14, 54, 38, 36, 34, 300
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
  if state.tab == "dungeons" then return nil end
  if state.tab == "route" then return planView() and SHOWCASE.plan or SHOWCASE.route end
  return SHOWCASE[state.tab]
end
local function actsFn()
  if state.tab == "dungeons" then return ACTIONS.dungeons end
  if state.tab == "route" then return planView() and ACTIONS.plan or ACTIONS.route end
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
  local subs = state.tab ~= "settings" and GROUPS[PARENT[state.tab] or ""]
  local dp = state.tab == "dungeons" and state.dp and RG.DungeonPage
  -- (a page with no tabs and no tools of its own, Cards, has no strip: its list starts under the top bar)
  local strip = (subs and #subs > 1) or state.tab == "settings"
  local bh = (dp and dp.bannerHeight(fh)) or (strip and TAB_H) or 0
  local bn = frame.banner
  bn:ClearAllPoints()
  if dp then
    -- a dungeon's own header (its picture, name and tabs) stands in the list's column
    bn:SetPoint("TOPLEFT", frame, "TOPLEFT", L, -(HEAD_TOP + 10)); bn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, -(HEAD_TOP + 10))
  else
    bn:SetPoint("TOPLEFT", frame, "TOPLEFT", L - LGAP, -HEAD_TOP); bn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -HEAD_TOP)
  end
  bn:SetHeight(math.max(1, bh)); bn:SetShown(bh > 0)
  bn.rule:SetShown(not dp); bn.bg:SetShown(not dp)
  local top = HEAD_TOP + bh + (dp and 20 or 0)
  -- A page that has a panel keeps it at every window size, 300 wide, so what is in it never moves about (or comes and
  -- goes) as the window is resized: the list gives up the room. The same goes for the strip over a page and the
  -- settings' list of categories. They always fit: the window can't be made narrower than leaves the list 300 beside
  -- the panel (700 wide, with the rail folded), and the rail folds below 860, where list, panel and rail fit.
  local showOn = panelFn() and true or false
  local acts = actsFn()
  -- (the dungeon cards have no buttons; a dungeon's page has them on its Overview and Quests tabs)
  if state.tab == "dungeons" then acts = (dp and (state.dp.tab == "over" or state.dp.tab == "quests")) and acts or nil end
  local right = PAD + (showOn and (SHOW_W + 8) or 0)
  local heroOn = (HERO[state.tab] and not dp) and true or false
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
  s:ClearAllPoints(); s:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -top); s:SetWidth(SHOW_W)
  frame.showRoom = fh - top - FOOT_H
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
  local ok, _, _, total = false
  if RG.ProfitList then ok, _, _, total = pcall(RG.ProfitList) end
  sd.sell:SetText((ok and type(total) == "number" and total > 0 and RG.Money) and RG.Money(total) or GREY .. "nothing yet|r")
  -- ...and the other currencies you hold, a line each: as many as there is room for between the sections and the
  -- satchel's three lines (relayout hides the whole satchel when even those don't fit)
  local cur = RG.Currencies and RG.Currencies() or {}
  local room = (frame:GetHeight() or H) - (NAV_TOP + #sd.nav * NAV_H) - NAV_H - 34 - 92
  local shown = math.max(0, math.min(#cur, math.floor(room / 18)))
  for i = 1, math.max(shown, #sd.curRows) do
    local v = sd.curRows[i]
    if i <= shown then
      if not v then v = sd.satRow(3 + i, "", true); sd.curRows[i] = v end
      v:SetText(tostring(cur[i].quantity)); v:Show()
      v.label:SetText(RG.CURRENCY_SHORT[cur[i].name] or cur[i].name); v.label:SetWidth(math.max(40, SIDE_W - 39 - 10 - (v:GetStringWidth() or 20))); v.label:Show()
    elseif v then v:Hide(); v.label:Hide() end
  end
  sd.satchel:SetHeight(92 + shown * 18)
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
  l:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
  l:SetScript("OnEnter", function(self) if self.tip then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show() end end)
  l:SetScript("OnLeave", function() GameTooltip:Hide() end)
  box.lines[i] = l
  return l
end
-- the lines of a box from y down; each { text, right, dot = "ring" | "disc" | "bell", fn, tip }. Returns the new y.
local function fillLines(box, list, y, width, room)
  local shown = 0
  for i, e in ipairs(list or {}) do
    local l = showLine(box, i)
    font(l.t, FONT_BODY, sz(11.5)); font(l.r, FONT_BODY, sz(11.5))
    l.r:SetText(e.right or "")
    local rw = (e.right and e.right ~= "") and (l.r:GetStringWidth() + 10) or 0
    local indent = e.dot and 17 or 0
    l.t:ClearAllPoints(); l.t:SetPoint("TOPLEFT", indent, 0); l.t:SetText(e.text or "")
    local th = math.ceil(fitText(l.t, width - indent - rw))
    if e.dot == "bell" then l.dot:SetTexture(MEDIA .. "Icons\\Bell"); l.dot:SetVertexColor(T.gold[1], T.gold[2], T.gold[3], 1)
    elseif e.dot then l.dot:SetTexture(MEDIA .. (e.dot == "disc" and "Disc" or "Ring")); l.dot:SetVertexColor(e.dotDim and T.edge[1] or T.gold[1], e.dotDim and T.edge[2] or T.gold[2], e.dotDim and T.edge[3] or T.gold[3], 1) end
    l.dot:SetShown(e.dot and true or false)
    if room and y + th > room then l:Hide()
    else
      l:SetSize(width, math.max(th, 12)); l:ClearAllPoints(); l:SetPoint("TOPLEFT", box, "TOPLEFT", SPAD, -y)
      l.fn, l.tip = e.fn, e.tip
      l:EnableMouse((e.fn or e.tip) and true or false)
      l:Show(); shown = shown + 1
      y = y + math.max(th, 12) + 7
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
  local y = 18
  if spec.nav then
    s.navText:SetText(spec.nav.label or ""); s.navText:Show()
    for _, e in ipairs({ { s.prev, spec.nav.prev }, { s.next, spec.nav.next } }) do
      local b, fn = e[1], e[2]
      b.fn = fn; b.t:SetAlpha(fn and 1 or 0.3); b:Show()
    end
    y = 48
  else s.prev:Hide(); s.next:Hide(); s.navText:Hide() end
  -- the picture, with the name and its line beside it
  s.icon:SetTexture(spec.icon or 134400)
  if spec.flat then s.icon:SetTexCoord(0, 1, 0, 1) else s.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
  if spec.iconColor then s.icon:SetVertexColor(unpack(spec.iconColor)) else s.icon:SetVertexColor(1, 1, 1, 1) end
  local qc = spec.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[spec.quality]
  tile(s.iconBox, { 0.05, 0.043, 0.031, 1 }, qc and { qc.r, qc.g, qc.b, 1 } or T.edge)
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
  if spec.badge then
    local c = spec.badge.color or T.title
    font(s.badge.t, FONT_HEAD, sz(9.5)); s.badge.t:SetText(spec.badge.text:upper()); s.badge.t:SetTextColor(c[1], c[2], c[3], 1)
    s.badge:SetWidth(s.badge.t:GetStringWidth() + 4); s.badge:ClearAllPoints(); s.badge:SetPoint("TOPLEFT", s, "TOPLEFT", SPAD, -y); s.badge:Show()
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
  if spec.stats then
    local cw3 = w / 3
    for i, st in ipairs(s.stats) do
      local d = spec.stats[i]
      if d then
        font(st.k, FONT_BODY, sz(10)); font(st.v, FONT_DISP, sz(16))
        st.k:SetText(d[1]); st.v:SetText(d[2]); st.v:SetTextColor(unpack(d[3] or T.ink))
        st.k:SetWidth(cw3); st.v:SetWidth(cw3)
        st.k:ClearAllPoints(); st.k:SetPoint("TOPLEFT", s, "TOPLEFT", SPAD + (i - 1) * cw3, -y)
        st.v:ClearAllPoints(); st.v:SetPoint("TOPLEFT", st.k, "BOTTOMLEFT", 0, -2)
        st.k:Show(); st.v:Show()
      else st.k:Hide(); st.v:Hide() end
    end
    y = y + sz(38) + 6
  else for _, st in ipairs(s.stats) do st.k:Hide(); st.v:Hide() end end
  -- the page's buttons, under what they act on
  if acts and state.actMode == "panel" then
    local ah = fillActions(acts, "panel", w)
    frame.acts:ClearAllPoints(); frame.acts:SetPoint("TOPLEFT", s, "TOPLEFT", SPAD, -(y + 2))
    y = y + ah + 16
  end
  if spec.label and spec.lines and #spec.lines > 0 then
    font(s.label, FONT_HEAD, sz(10.5)); s.label:SetText(spec.label:upper())
    s.label:ClearAllPoints(); s.label:SetPoint("TOPLEFT", s, "TOPLEFT", SPAD, -(y + 4)); s.label:Show(); y = y + 24
    y = fillLines(s, spec.lines, y, w, room - 10)
  else s.label:Hide(); fillLines(s, {}, y, w) end
  s:SetHeight(math.min(room, y + 8))
  s:Show()
  -- the second group, under the first, while there's room for it
  local left = room - (y + 8) - 6
  if spec.label2 and left >= 60 then
    font(s2.label, FONT_HEAD, sz(10.5)); s2.label:SetText(spec.label2:upper())
    font(s2.count, FONT_BODY, sz(11.5)); s2.count:SetText(spec.count2 or "")
    s2:ClearAllPoints(); s2:SetPoint("TOPLEFT", s, "BOTTOMLEFT", 0, -6); s2:SetPoint("TOPRIGHT", s, "BOTTOMRIGHT", 0, -6)
    local y2 = fillLines(s2, spec.lines2 or {}, 28, w, left - 8)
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

-- the settings' categories: a list at the left of the page
local function fillCats()
  local c = frame.cats
  if not state.catsOn then c:Hide(); return end
  c.btns = c.btns or {}
  local cur = RG.db.settingsCat or "look"
  local found
  for _, cat in ipairs(SETTING_CATS) do if cat[1] == cur then found = true end end
  if not found then cur = SETTING_CATS[1][1] end
  local searching = (state.search or "") ~= ""
  local y = 14
  for i, cat in ipairs(SETTING_CATS) do
    local b = c.btns[i]
    if not b then
      b = CreateFrame("Button", nil, c)
      b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
      b.t = b:CreateFontString(nil, "OVERLAY"); b.t:SetPoint("LEFT", 14, 0); b.t:SetJustifyH("LEFT")
      b.sep = b:CreateTexture(nil, "ARTWORK"); b.sep:SetHeight(1); b.sep:SetPoint("BOTTOMLEFT", b, "TOPLEFT", 4, 6); b.sep:SetPoint("BOTTOMRIGHT", b, "TOPRIGHT", -4, 6)
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.04)
      c.btns[i] = b
    end
    if cat.sep then y = y + 13 end
    local on = cat[1] == cur and not searching
    b:SetSize(CATS_W - 24, sz(26)); b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", 12, -y)
    b.bg:SetColorTexture(T.pick[1], T.pick[2], T.pick[3], 1); b.bg:SetShown(on)
    b.sep:SetColorTexture(T.line[1], T.line[2], T.line[3], 1); b.sep:SetShown(cat.sep and true or false)
    font(b.t, on and FONT_SEMI or FONT_BODY, sz(12)); b.t:SetText(cat[2])
    local col = on and T.title or T.dim
    b.t:SetTextColor(col[1], col[2], col[3], 1)
    local key = cat[1]
    b:SetScript("OnClick", function()
      RG.db.settingsCat = key
      if (state.search or "") ~= "" then state.search = ""; if frame.search then frame.search:SetText("") end end
      scroll:SetVerticalScroll(0); RG.RefreshUINow()
    end)
    b:Show()
    y = y + sz(26) + 2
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
-- (a page with two views names the second one: the keys, the quest plan)
RENDER.guide, RENDER.route, RENDER.settings, RENDER.gold, RENDER.spec = renderGuide, renderRoute, renderSettings, renderGold, renderSpec
RENDER.attune, RENDER.dungeons, RENDER.plan = renderAttune, renderDungeons, renderPlan
function RG.RefreshUINow()
  if not frame or not frame:IsShown() then return end
  -- (not while a card is held by the mouse: a redraw hides every row first, and that would drop it. UIParts.lua
  -- redraws when the card is let go.)
  if RG.UICardHeld and RG.UICardHeld() then return end
  for _, r in pairs(rows) do r:Hide() end
  -- (a page that is part of another now: a saved last page, or one set by name)
  if MOVED[state.tab] then state.tab = landOn(state.tab) end
  -- the Raid & tier page opens at level 58; below that (or with nothing for your class) its tab is hidden
  if state.tab == "raid" and not (RG.RaidShown and RG.RaidShown()) then state.tab = "guide" end
  if state.tab ~= "dungeons" then state.dp = nil end
  if not keysView() then state.keysShown = nil end
  if state.tab ~= "raidprep" then state.raidShown = nil end
  if state.tab ~= "misc" then state.miscShown = nil end
  if state.tab ~= "route" then state.homeShown = nil end
  updateHeader()
  placeNav()
  for _, r in pairs(rows) do r:SetWidth(CW) end
  local n
  if RG.UIThemeReset then RG.UIThemeReset() end
  local okRender, errRender = pcall(function()
    local view = (keysView() and "attune") or (planView() and "plan") or state.tab
    n = (RENDER[view] or RENDER.gold)()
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
  if frame.gsearch then
    local x = math.max(L + 190, L + PADX + (sectionTitle:GetStringWidth() or 100) + 24)
    frame.gsearch:ClearAllPoints(); frame.gsearch:SetPoint("LEFT", frame, "TOPLEFT", x, -(HEAD_TOP / 2))
    frame.gsearch:SetWidth(math.max(160, math.min(440, fw - x - 56)))
  end
  frame.topRule:ClearAllPoints(); frame.topRule:SetPoint("TOPLEFT", frame, "TOPLEFT", L - LGAP, -HEAD_TOP); frame.topRule:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -HEAD_TOP)
  frame.near:SetShown(state.tab == "guide" and not state.preRaid)
  if frame.onlyUp then frame.onlyUp:SetShown(state.tab == "guide" and not state.preRaid) end
  frame.near:SetChecked(state.near); frame.onlyUp:SetChecked(state.onlyUp)
  if state.searchFor ~= state.tab then
    state.edit = nil
    state.searchFor = state.tab; state.search = ""
    if frame.search then frame.search:SetText("") end
  end
  if frame.search then
    frame.search:SetShown(state.tab == "settings" or (state.tab == "route" and not state.homeShown and not state.routeView) or state.tab == "flights")
    frame.search.hint:SetText(state.tab == "route" and "Search the route" or (state.tab == "flights" and "Search flight paths" or "Search settings"))
  end
  for _, b in ipairs(frame.hdr or {}) do
    local c = b.isOn() and T.gold or T.mute
    b.ic:SetVertexColor(c[1], c[2], c[3], 1)
  end
  frame.scan:SetShown(state.tab == "gold")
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
  -- this section's pages as tabs: plain words, the open one in gold with a line under it
  for _, b in pairs(frame.subBtns) do b:Hide() end
  local subs = GROUPS[parentOf(state.tab)]
  local x0 = L + PADX
  local tabsEnd = x0
  -- page tools stand at the right of the tabs' strip (a button or a tick box that doesn't fit is left out until the
  -- window is wider; the search box shrinks to fit)
  local shownTabs = {}
  if subs and #subs > 1 then
    state.lastSub[parentOf(state.tab)] = state.tab
    for _, sub in ipairs(subs) do
      if not (sub == "raid" and not (RG.RaidShown and RG.RaidShown())) then shownTabs[#shownTabs + 1] = sub end
    end
    -- they must fit inside the window: in a narrow one they lose their gaps, then size, then share the room evenly
    local avail = fw - PAD - x0
    local gap, size, total = 26, sz(13), 0
    for _, step in ipairs({ { 26, 13 }, { 18, 12.5 }, { 12, 11.5 }, { 8, 10 }, { 5, 9 } }) do
      gap, size = step[1], sz(step[2])
      total = -gap
      for _, sub in ipairs(shownTabs) do
        local b = frame.subBtns[sub]
        font(b.text, FONT_DISP, size); b.text:SetWidth(0); b.text:SetText(subName(sub))
        total = total + b.text:GetStringWidth() + gap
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
      if even then b.text:SetWidth(math.max(10, even)); b:SetSize(even, TAB_H)
      else b:SetSize(math.ceil(b.text:GetStringWidth()) + 2, TAB_H) end
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -HEAD_TOP); b:Show()
      x = x + b:GetWidth() + gap
    end
    tabsEnd = x
  elseif subs then state.lastSub[parentOf(state.tab)] = state.tab end
  local anchor
  local room = fw - PAD - 6 - tabsEnd
  for _, f in ipairs({ frame.scan, frame.near, frame.onlyUp }) do
    if f and f:IsShown() then
      if f:GetWidth() + 10 <= room then room = room - f:GetWidth() - 10 else f:Hide() end
    end
  end
  if frame.search and frame.search:IsShown() then
    if room >= 120 then frame.search:SetWidth(math.min(210, room)) else frame.search:Hide() end
  end
  for _, f in ipairs({ frame.scan, frame.search, frame.near, frame.onlyUp }) do
    if f and f:IsShown() then
      f:ClearAllPoints()
      if anchor then f:SetPoint("RIGHT", anchor, "LEFT", -10, 0) else f:SetPoint("RIGHT", frame, "TOPRIGHT", -(PAD + 4), -(HEAD_TOP + TAB_H / 2)) end
      anchor = f
    end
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
      -- the dungeon's own header and pane, in place of the section's tabs
      for _, b in pairs(frame.subBtns) do b:Hide() end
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

-- a small outlined button (a page's tool beside its tabs)
local function panelButton(parent, text, w, h)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(w, h or 22)
  tile(b, T.raised, T.edge)
  b.label = b:CreateFontString(nil, "OVERLAY"); font(b.label, FONT_DISP, 12.5); b.label:SetPoint("CENTER", 0, 0); b.label:SetTextColor(unpack(T.subT))
  b.SetText = function(self, t) self.label:SetText(RG.TitleCase(t)) end
  b.GetText = function(self) return self.label:GetText() end
  b:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(T.gold[1], T.gold[2], T.gold[3], 1); self.label:SetTextColor(unpack(T.title)) end)
  b:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(T.edge[1], T.edge[2], T.edge[3], 1); self.label:SetTextColor(unpack(T.subT)) end)
  b:SetText(text)
  return b
end
-- a tick box with its words (Near my level, Upgrades only): SetChecked / GetChecked like a check button
local function chip(parent, text, onClick)
  local b = CreateFrame("Button", nil, parent)
  b.box = CreateFrame("Frame", nil, b, "BackdropTemplate"); b.box:SetSize(13, 13); b.box:SetPoint("LEFT", 2, 0)
  tile(b.box, T.side, T.edge)
  b.tick = b.box:CreateTexture(nil, "OVERLAY"); b.tick:SetPoint("TOPLEFT", -1, 1); b.tick:SetPoint("BOTTOMRIGHT", 1, -1); b.tick:SetTexture(MEDIA .. "Check"); b.tick:SetVertexColor(T.title[1], T.title[2], T.title[3], 1)
  b.label = b:CreateFontString(nil, "OVERLAY"); font(b.label, FONT_BODY, 12); b.label:SetPoint("LEFT", b.box, "RIGHT", 7, 0); b.label:SetTextColor(T.dim[1], T.dim[2], T.dim[3]); b.label:SetText(RG.TitleCase(text))
  b:SetSize(b.label:GetStringWidth() + 26, 24)
  b:SetScript("OnEnter", function(self) self.label:SetTextColor(T.ink[1], T.ink[2], T.ink[3]) end)
  b:SetScript("OnLeave", function(self) self.label:SetTextColor(T.dim[1], T.dim[2], T.dim[3]) end)
  b.SetChecked = function(self, on) self.checked = on and true or false; self.tick:SetShown(self.checked) end
  b.GetChecked = function(self) return self.checked end
  b:SetScript("OnClick", function(self) self:SetChecked(not self.checked); onClick(self) end)
  return b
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
  -- the satchel only where there's room for it under the sections
  sd.satchel:SetShown(full and (fh - navBottom) >= (96 + NAV_H + 30))
  sd.settings:SetSize(sw, NAV_H); sd.settings.text:SetShown(full)
  sd.settings.icon:ClearAllPoints(); if full then sd.settings.icon:SetPoint("LEFT", 20, 0) else sd.settings.icon:SetPoint("CENTER") end
  frame.contentLeft = sw + 2 + LGAP
  -- the foot: the quick switches on the right (their label only when there's room)
  frame.quickLabel:SetShown(fw >= 1240)
  local qw = frame.quickW + (frame.quickLabel:IsShown() and (frame.quickLabel:GetStringWidth() + 12) or 0)
  frame.quick:SetWidth(qw)
  frame.footRule:ClearAllPoints(); frame.footRule:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", sw + 2, FOOT_H); frame.footRule:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, FOOT_H)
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
  -- the satchel: hearth, gold, what your bags would sell for, then the other currencies you hold (updateHeader adds
  -- a line for each, and the satchel grows upwards by as many)
  local sat = CreateFrame("Frame", nil, sd); sd.satchel = sat
  sat:SetPoint("BOTTOMLEFT", 0, NAV_H + 4); sat:SetPoint("BOTTOMRIGHT", -1, NAV_H + 4); sat:SetHeight(92)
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
  sd.hearth = satRow(1, "Hearth"); sd.gold = satRow(2, "Gold"); sd.sell = satRow(3, "Sellable")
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

  -- the foot, right: quick switches (arrow, tracker, sounds, report this step) and the text size
  local q = CreateFrame("Frame", nil, frame); frame.quick = q
  q:SetHeight(28); q:SetPoint("RIGHT", frame, "BOTTOMRIGHT", -(PAD + 8), FOOT_H / 2)
  frame.quickLabel = newFS(q, FONT_BODY, 11, T.mute); frame.quickLabel:SetPoint("LEFT", q, "LEFT", 0, 0); frame.quickLabel:SetText("Quick switches")
  frame.hdr = {}
  local qx = 0
  local function sq(w)
    local b = CreateFrame("Button", nil, q)
    b:SetSize(w, 26); b:SetPoint("RIGHT", q, "RIGHT", -qx, 0); qx = qx + w + 2
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.07)
    return b
  end
  local function sizeBtn(label, delta)
    local b = sq(30)
    b.t = b:CreateFontString(nil, "OVERLAY"); font(b.t, FONT_SEMI, 11.5); b.t:SetPoint("CENTER", 0, 0); b.t:SetText(label); b.t:SetTextColor(unpack(T.dim))
    b:SetScript("OnClick", function()
      RG.db.textSize = math.max(0.9, math.min(1.7, (RG.db.textSize or 1.2) + delta))
      RG.RefreshUI()
    end)
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(delta > 0 and "Bigger text" or "Smaller text"); GameTooltip:Show() end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  sizeBtn("A+", 0.1); sizeBtn("A-", -0.1)
  qx = qx + 6
  local function toggle(iconPath, tipTitle, tipText, action, isOn)
    local b = sq(28)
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
  frame.quickW = qx
  frame.quickLabel:ClearAllPoints(); frame.quickLabel:SetPoint("RIGHT", q, "RIGHT", -(qx + 6), 0)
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

  frame.near = chip(frame, "Near my level", function(self) state.near = self:GetChecked(); RG.RefreshUI() end)
  frame.near:SetChecked(state.near)
  frame.onlyUp = chip(frame, "Upgrades only", function(self) state.onlyUp = self:GetChecked() and true or false; RG.RefreshUI() end)
  frame.onlyUp:SetChecked(state.onlyUp)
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

  frame.scan = panelButton(frame, "Scan prices", 104, 26)
  frame.scan:SetScript("OnClick", function() RG.ScanAH(true) end)
  frame.scan:SetScript("OnEnter", function(self)
    self:SetBackdropBorderColor(T.gold[1], T.gold[2], T.gold[3], 1)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText("Check every watched price (with the Auction House open).", 1, 1, 1, 1, true); GameTooltip:Show()
  end)
  frame.scan:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(T.edge[1], T.edge[2], T.edge[3], 1); GameTooltip:Hide() end)
  for _, f in ipairs({ frame.near, frame.onlyUp, frame.search, frame.scan }) do f:SetFrameLevel((frame:GetFrameLevel() or 1) + 3) end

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
function RG.UIFont(fs, size) font(fs, FONT_BODY, size) end
function RG.UIFontHead(fs, size) font(fs, FONT_DISP, size) end     -- a title
function RG.UIFontLabel(fs, size) font(fs, FONT_HEAD, size) end    -- a small label over a group
function RG.UIFontSemi(fs, size) font(fs, FONT_SEMI, size) end
-- for the search (UISearch.lua): every page by its tab, and filling a page's own search box
function RG.UIPages()
  local out = {}
  for _, sec in ipairs(SECTIONS) do
    for _, t in ipairs(sec.tabs) do
      if t ~= "raid" or (RG.RaidShown and RG.RaidShown()) then out[t] = { label = SUBLABEL[t] or sec.label, section = sec.label, title = TITLES[t] and TITLES[t][1] } end
    end
  end
  out.settings = { label = "Settings", section = "Waypath+", title = "Settings" }
  -- (views of another page: their old names still open them)
  out.plan = { label = "Quest plan", section = "Journey", title = "My Quest Log" }
  out.ah = { label = "Sell & prices", section = "Professions", title = "Auction House" }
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
  if tab == "camp" then tab = "prof"; RG.db.profOpen = RG.db.profOpen or {}; RG.db.profOpen.Cooking = true; state.profSel = "Cooking" end
  if not TITLES[tab] then tab = "route" end
  state.tab = tab; saveTab(); frame:Show(); RG.RefreshUI()
end

function RG.ToggleUI()
  if not frame then build() end
  if frame:IsShown() then frame:Hide() else frame:Show(); RG.RefreshUINow() end
end

-- Item data arrives a moment after it's first asked for; redraw once it does.
local pendingRefresh
local ev = CreateFrame("Frame")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("PLAYER_XP_UPDATE")
ev:RegisterEvent("SKILL_LINES_CHANGED")
ev:SetScript("OnEvent", function(_, event)
  if not frame or not frame:IsShown() then return end
  if event == "BAG_UPDATE_DELAYED" then RG.RefreshUI() return end   -- (redrawn with everything else the bags set off)
  if pendingRefresh then return end
  pendingRefresh = true
  C_Timer.After(0.3, function() pendingRefresh = nil; RG.RefreshUI() end)
end)

-- ---------------------------------------------------------------------------
-- What the panel on the right and the action bar show on each page (filled after the page draws)
-- ---------------------------------------------------------------------------
local ROUTE_ICON = { zone = 134269, dungeon = 136058, pala = 135920, travel = "Interface\\Icons\\Ability_Mount_Wyvern_01" }
local function remLines()
  local out = {}
  for i, rr in ipairs(state.scRem or {}) do
    if i > 5 then break end
    local fn = rr[2]
    if rr[4] and RG.ArrowTo then local wp = rr[4]; fn = function() if rr[2] then rr[2]() end; RG.ArrowTo(wp) end end
    out[#out + 1] = { text = rr[1], dot = "bell", fn = fn }
  end
  if #out == 0 then out[1] = { text = GREY .. "Nothing to remind you of.|r" } end
  return out
end
SHOWCASE.route = function()
  local spec = { label2 = "Reminders", count2 = (state.scRem and #state.scRem > 0) and tostring(#state.scRem) or "", lines2 = remLines() }
  if state.homeShown then
    local h = state.scHome or {}
    local keys = h.keys or {}
    spec.icon, spec.title = 133016, "Level 60"
    spec.sub = #keys == 0 and "You have every dungeon key" or (#keys .. (#keys == 1 and " dungeon key" or " dungeon keys") .. " still to collect")
    local lines = {}
    if h.week and not h.week.featuredDone then
      local name = h.week.featured.name
      lines[#lines + 1] = { text = "Dungeon of the week: " .. name, dot = "ring", fn = function() RG.ShowDungeon(name) end }
    end
    if keys[1] then
      local id = keys[1].k.id
      lines[#lines + 1] = { text = "Get the " .. keys[1].k.name:gsub("^The ", "") .. ": it opens " .. keys[1].k.short, dot = "ring", fn = function() RG.ShowKey(id) end }
    end
    if h.top then
      local name = h.top.name
      lines[#lines + 1] = { text = "Run " .. name .. ": " .. h.top.slots .. (h.top.slots == 1 and " slot" or " slots") .. " to improve", dot = "ring", fn = function() RG.ShowDungeon(name) end }
    end
    lines[#lines + 1] = { text = "See your pre-raid gear, slot by slot", dot = "ring", fn = function() RG.ShowPreRaid() end }
    spec.label, spec.lines = "Next up", lines
    return spec
  end
  local e = state.scZone
  if not e then
    spec.icon, spec.title, spec.sub = 134269, "Your route", "Nothing left at your level right now: your next zones are under Coming up."
    return spec
  end
  local r = e.r
  spec.icon = ROUTE_ICON[r.kind] or ROUTE_ICON.zone
  spec.title = r.zone or ""
  local range = r.from == r.to and ("level " .. r.from) or ("levels " .. r.from .. "-" .. r.to)
  spec.sub = ((r.hub and r.hub ~= "") and (r.hub .. "  ·  ") or "") .. range
  if e.steps and #e.steps > 0 then
    spec.bar = { e.doneN or 0, #e.steps, (e.doneN or 0) .. " / " .. #e.steps }
    local lines = {}
    RG.db.stepsDone = RG.db.stepsDone or {}
    for i, text in ipairs(e.steps) do
      if not (e.auto[i] or RG.db.stepsDone[e.key .. "#" .. i]) then
        lines[#lines + 1] = { text = text, dot = "ring", dotDim = #lines > 0 }
        if #lines >= 5 then break end
      end
    end
    if #lines > 0 then spec.label, spec.lines = "Next steps", lines end
  end
  return spec
end
HERO.route = function()
  local obj = RG.Objective and RG.Objective()
  local lvl = UnitLevel("player") or 1
  if not obj then
    return { label = "Now  \194\183  level " .. lvl, title = "Nothing planned yet", sub = "Accept a quest and Waypath+ plans the trip. A zone with no quest data: add your own goal with /wp goto 45 60 Name." }
  end
  local label = "Now  \194\183  level " .. lvl .. ((obj.count and obj.count > 1) and ("  \194\183  stop " .. (obj.index or 1) .. " of " .. obj.count) or "")
  local bits = {}
  if obj.why and obj.why ~= "" then bits[#bits + 1] = obj.why end
  -- (the reason usually says how far it is already)
  if obj.dist and not tostring(obj.why or ""):find(" away", 1, true) then bits[#bits + 1] = GOLD .. RG.FormatYards(math.floor(obj.dist)) .. " away|r" end
  if obj.tag then bits[#bits + 1] = (obj.tagColor or "") .. obj.tag .. "|r" end
  return { label = label, title = obj.text, sub = table.concat(bits, "  \194\183  ") }
end
HERO.cards = function()
  local waiting = packsWaiting()
  local price = RG.ArcadePackPrice or 25
  return { label = "Cards", title = waiting > 0 and (waiting .. (waiting == 1 and " pack waiting" or " packs waiting")) or "Waypath cards",
    sub = waiting > 0 and "Earned while you level. Five cards in each." or ("A pack costs " .. price .. " coins. You earn coins as you play.") }
end
ACTIONS.route = function()
  local obj = RG.Objective and RG.Objective()
  if state.homeShown then
    return {
      { "Follow the arrow", function() if obj and obj.wp and RG.Follow then RG.Follow(obj.wp) end end, "Put the current step on your map and point the arrow at it.", off = not (obj and obj.wp) },
      { "Keys", function() RG.ShowTab("keys") end, "The keys dungeons need, and the way to each." },
      { "Pre-raid gear", function() RG.ShowPreRaid() end, "The best piece each slot can get from dungeons and quests." },
      { "Report step", function() if RG.ReportStep then RG.ReportStep() end end, "Copy what you are on (step, quests, position) to paste into a bug report." },
    }
  end
  return {
    { "Follow the arrow", function() if obj and obj.wp and RG.Follow then RG.Follow(obj.wp) end end, "Put the current step on your map and point the arrow at it.", off = not (obj and obj.wp) },
    { "Skip step", function() if RG.SkipCurrentStep then RG.SkipCurrentStep(); RG.RefreshUI() end end, "Skip the current step. /wp undo brings it back.", off = not obj },
    { "Report step", function() if RG.ReportStep then RG.ReportStep() end end, "Copy what you are on (step, quests, position) to paste into a bug report." },
  }
end

local function bestNow() local b = state.scBest; return b and b[1] end
local function sourceOf(g, d)
  if g.go then return g.go() end
  if RG.ShowItemSource then RG.ShowItemSource(g, d and d > 0.5 and { note = GREEN .. string.format("+%.0f", d) .. "|r" .. GREY .. " over what you wear|r" } or nil) end
end
local function linkInChat(link)
  if not link then return end
  local insert = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
  if insert and insert(link) then return end
  local open = ChatFrame_OpenChat or (ChatFrameUtil and ChatFrameUtil.OpenChat)
  if open then open(link) end
end
SHOWCASE.guide = function()
  local b = bestNow()
  if not b then
    return { icon = "Interface\\Icons\\INV_Misc_QuestionMark", title = "No upgrades right now", sub = "Nothing you can get at your level beats what you wear. The pieces coming up are in the list." }
  end
  local g, d = b.g, b.d
  local name, _, quality = itemName(g.link or g.id)
  local spec = { icon = itemIcon(g.id), itemID = g.id, quality = quality, title = name, titleFont = "body", sub = (GUIDE_SLOT_LABEL[g.slot] or g.slot) .. "  ·  level " .. (g.approx and "~" or "") .. g.lvl,
    fn = function() sourceOf(g, d) end }
  local gain = RG.GuideDelta and RG.GuideDelta(g)
  spec.stats = { { "Slot", g.slot or "" }, { "Level", tostring(g.lvl or "") }, { "Gain", gain and string.format("+%.0f", gain) or "?", T.green } }
  local where = (g.how and (g.how .. ": ") or "") .. (g.src or "") .. ((g.zone and g.zone ~= "") and (GREY .. "  ·  " .. g.zone .. "|r") or "")
  spec.label, spec.lines = "Where it comes from", { { text = where, fn = function() sourceOf(g, d) end, tip = "Click for where it drops, who gives it or how to make it." } }
  return spec
end
ACTIONS.guide = function()
  local b = bestNow()
  local link = b and select(2, itemName(b.g.link or b.g.id))
  local list = {}
  if b then
    list[#list + 1] = { "Where to get it", function() sourceOf(b.g, b.d) end, "Where it drops, who gives it or how to make it, with the arrow." }
    list[#list + 1] = { "Preview", function() if link and DressUpItemLink then DressUpItemLink(link) end end, "Try it on in the dressing room.", off = not link }
    list[#list + 1] = { "Link in chat", function() linkInChat(link) end, nil, off = not link }
  end
  list[#list + 1] = { "Tune weights", function() if RG.OpenWeightEditor then RG.OpenWeightEditor() end end, "How much each stat counts in the score (/wp weight)." }
  return list
end

-- Journey > Dungeon quests: the buttons of an open dungeon page
ACTIONS.dungeons = function() return RG.DungeonPage and RG.DungeonPage.actions() or nil end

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
  if state.tab == "raidprep" or state.tab == "misc" then return nil end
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
  local sel = state.tab ~= "raidprep" and state.keySel or "onyxia"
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
  local key = state.tab ~= "raidprep" and state.tab ~= "misc" and state.keySel and RG.Key and RG.Key(state.keySel)
  if state.tab == "misc" then
    -- (a Misc line has no view of the tracker: the arrow is how it's followed)
  elseif key then
    -- (the dungeon the key is for; the tracker's raid prep view is the Onyxia chain only)
    list[#list + 1] = { "Open " .. key.dungeons[1], function() RG.ShowDungeon(key.dungeons[1]) end, "The dungeon this key is for." }
  else
    list[#list + 1] = { "Follow on the tracker", function() if RG.SetTrackerView then RG.SetTrackerView("raid"); RG.RefreshUI() end end, "The tracker's raid prep view walks you through the chain, and the arrow follows your next quest." }
  end
  if q.state == "have" and RG.ShareQuest and IsInGroup and IsInGroup() then
    list[#list + 1] = { "Share with party", function() RG.ShareQuest(q.id) end, "Offer this quest to your party." }
  end
  return list
end

-- (the Dungeon Keys tab; Journey > Raid Prep reads the Onyxia chain the same way)
SHOWCASE.keys, ACTIONS.keys = SHOWCASE.attune, ACTIONS.attune
SHOWCASE.raidprep, ACTIONS.raidprep = SHOWCASE.attune, ACTIONS.attune
-- (Journey > Misc reads a line's quests the same way)
SHOWCASE.misc, ACTIONS.misc = SHOWCASE.attune, ACTIONS.attune

-- Journey > Quest plan: the stop picked on the map or in the list
SHOWCASE.plan = function()
  if not RG.Pages then return nil end
  local st, i, stops = RG.Pages.planPicked()
  if not st then return { icon = 134269, title = "Nothing planned", sub = "Accept a quest and Waypath+ plans the trip." } end
  local obj = RG.Objective and RG.Objective()
  local spec = { icon = ACT_ICON[st.items[1].act] or ACT_ICON.route, flat = true, titleFont = "body", title = tostring((st.wp and st.wp[4]) or st.items[1].title),
    sub = (obj and obj.stop == st) and "You are heading here" or "A stop on your trip" }
  local function go(k) return stops[k] and function() state.planSel = k; RG.RefreshUI() end or nil end
  if #stops > 1 then spec.nav = { label = i .. " of " .. #stops, prev = go(i - 1), next = go(i + 1) } end
  spec.stats = { { "Stop", tostring(i) }, { "Quests", tostring(#st.items) }, { "Away", st.dist and RG.FormatYards(math.floor(st.dist)) or "?" } }
  local lines = {}
  for k, it in ipairs(st.items) do
    if k > 7 then lines[#lines + 1] = { text = GREY .. "and " .. (#st.items - 7) .. " more|r" } break end
    lines[#lines + 1] = { text = (RG.StopText and RG.StopText({ items = { it } }, true)) or it.title, dot = "ring" }
  end
  spec.label, spec.lines = "Here", lines
  return spec
end
ACTIONS.plan = function()
  if not RG.Pages then return nil end
  local st = RG.Pages.planPicked()
  local wp = st and st.wp
  return {
    { "Follow the arrow", function() if wp then RG.Follow(wp) end end, wp and ("To " .. tostring(wp[4]) .. ".") or nil, off = not wp },
    { "Pin on the map", function() if wp then RG.PinWaypoint(wp) end end, nil, off = not wp },
    { "Skip for 10 minutes", function()
      if not st then return end
      RG.SkipStop(st); state.planSel = nil; RG.SyncObjective(RG.Objective(true)); RG.RefreshUI(); RG.RefreshTracker()
    end, "Leave this stop out of the plan for a while.", off = not st },
  }
end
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
  if e.known ~= true then lines[#lines + 1] = { text = GREY .. "Talk to them once: Waypath+ ticks it off.|r" } end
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
-- Professions > Gold tips: the tip picked
SHOWCASE.gold = function()
  if state.goldFocus ~= "tip" then return RG.Pages and RG.Pages.ahShow() end
  for _, t in ipairs(state.goldList or {}) do
    if t.title == state.goldSel then
      return { icon = GOLD_ICON[t.cat] or "Interface\\Icons\\INV_Misc_Coin_02", title = t.title, titleFont = "body",
        sub = (t.cat == "Forever" and "New in WoW Forever" or t.cat) .. ((t.from <= 1 and t.to >= 60) and "" or ("  ·  levels " .. t.from .. "-" .. t.to)),
        label = "The tip", lines = { { text = t.text } } }
    end
  end
  return RG.Pages and RG.Pages.ahShow()
end
ACTIONS.gold = function() return state.goldFocus ~= "tip" and RG.Pages and RG.Pages.ahActions() or nil end

-- the profession the panel shows: the one you picked (a click in its list), else the first you're levelling
local function profShown(known)
  if state.profSel and known[state.profSel] and RG.PROFESSIONS[state.profSel] then return state.profSel end
  for _, name in ipairs(PROF_ORDER) do
    local k = known[name]
    if k and RG.PROFESSIONS[name] and (k.max or 0) > 0 and (k.rank or 0) < 300 then return name end
  end
  for _, name in ipairs(PROF_ORDER) do if known[name] and RG.PROFESSIONS[name] then return name end end
end
SHOWCASE.prof = function()
  local known = RG.Professions()
  local sel = profShown(known)
  if not sel then
    return { icon = "Interface\\Icons\\INV_Misc_Note_01", title = "No profession yet", sub = "Learn one at a trainer and it shows up here, with what to make next and what you still need." }
  end
  local P, k = RG.PROFESSIONS[sel], known[sel]
  local rank = k.rank or 0
  local max = math.max(k.max or 0, rank, 1)
  local spec = { icon = P.icon or 134400, title = sel, sub = (P.kind == "secondary" and "Secondary profession" or "Primary profession") .. "  ·  " .. rank .. " of " .. max,
    bar = { rank, max, rank .. " / " .. max } }
  local now = RG.ProfNow and RG.ProfNow(sel, rank)
  local lines = {}
  if now and now.done then lines[1] = { text = GREEN .. sel .. " is maxed.|r" }
  elseif now and now.craft then
    lines[1] = { text = "|cff3fd94a" .. now.craft .. "|r" .. GREY .. "  x" .. (now.left or 0) .. "|r", dot = "disc" }
    local short = 0
    for _, e in ipairs(now.mats or {}) do
      if not e.via and (e.short or 0) > 0 then
        short = short + 1
        if #lines < 5 then lines[#lines + 1] = { text = e.name or ("item " .. tostring(e.id)), right = (e.have or 0) .. " / " .. (e.need or 0), dot = "ring", dotDim = true } end
      end
    end
    if short == 0 then lines[#lines + 1] = { text = GREEN .. "You have every material.|r" } end
  elseif now and now.st then
    local st = now.st
    local what = st.gather and ((sel == "Mining" and "Mine " or "Pick ") .. st.gather) or (st.skin and ("Skin " .. st.skin)) or (st.fish and ("Fish in " .. st.fish)) or "Keep going"
    lines[1] = { text = what, right = "to " .. st.to, dot = "disc" }
  end
  if #lines > 0 then spec.label, spec.lines = (now and now.craft) and "Next to make" or "Now", lines end
  local mine = {}
  for _, name in ipairs(PROF_ORDER) do
    local kk = known[name]
    if kk and RG.PROFESSIONS[name] then
      mine[#mine + 1] = { text = (name == sel and "|cfff5d173" or "|cffe8dcc2") .. name .. "|r", right = (kk.rank or 0) .. " / " .. math.max(kk.max or 0, kk.rank or 0),
        dot = name == sel and "disc" or "ring", dotDim = name ~= sel, fn = function() state.profSel = name; RG.RefreshUINow() end, tip = "Show " .. name .. " here." }
    end
  end
  if #mine > 1 then spec.label2, spec.lines2 = "Your professions", mine end
  return spec
end

-- (Settings has no panel: what a setting does is on the line under its name, and its actions are rows in the list)

-- Cards: the strip over the page says what's waiting (its coins, collection and Arena record are on the cards below)
ACTIONS.cards = function()
  local waiting = packsWaiting()
  return {
    { waiting > 0 and ("Open " .. waiting .. (waiting == 1 and " pack" or " packs")) or "Pack shop", function() if RG.ArcadeBuyNow then RG.ArcadeBuyNow() end end, "Open the packs you've earned, or buy new ones." },
    { "Play in the Arena", function() if RG.ShowBattle then RG.ShowBattle() end end, "Duel the computer with the cards you have found." },
    { "Collection", function() if RG.ShowArcade then RG.ShowArcade() end end, "Browse, sort and trade your cards." },
  }
end
