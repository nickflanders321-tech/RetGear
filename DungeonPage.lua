local _, RG = ...
-- A dungeon's own page (Journey > Dungeon quests, a click on its card): a header with its picture, then tabs. The list
-- on the left is the page's usual rows; what you pick there is read in the pane on the right (under the list in a
-- narrow window). UI.lua calls in here to lay the page out, fill the list, draw the header and pane, and fill the
-- buttons at the foot.
--   Overview  your quests in pickup order, and the best the dungeon has for you
--   Quests    each quest with its chain and rewards (DungeonPrep.lua plans them)
--   Bosses and loot, Map: DungeonLoot.lua

local DP = {}
RG.DungeonPage = DP

DP.BANNER = 118
-- the header is as tall as its rows need at your text size; a short window gets a lower one, without the levels line.
-- Returns the height, and whether it's the low one
function DP.bannerHeight(frameHeight)
  local low = (frameHeight or 760) < 620
  local s = RG.UIKit.sz
  -- (the way back, the name with its arrows, the levels, the tabs, and the space between them)
  local need = 8 + s(23) + (low and 0 or 3) + s(25) + (low and 0 or s(15) + 1) + 4 + s(22) + 8
  return math.max(low and 100 or DP.BANNER, need), low
end
local WHITE = "Interface\\Buttons\\WHITE8X8"
local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY
local floor, max, min = math.floor, math.max, math.min

local function kit() return RG.UIKit end
local function S() return RG.UIState end
local function sz(n) return kit().sz(n) end
local function T() return kit().T end
local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
DP.plain = plain
local function refresh() RG.RefreshUINow() end

local function face(fs, size, head)
  if head then RG.UIFontHead(fs, size) else RG.UIFont(fs, size) end
end
DP.face = face
local function box(f, bg, edge)
  f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
  f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
  f:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4] or 1)
end
DP.box = box
local EDGE = { 0.3, 0.26, 0.18, 1 }
local BRASS = { 0.54, 0.416, 0.227, 1 }
local function tipOn(self)
  if self.itemID and not self.tip then
    GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetItemByID(self.itemID); GameTooltip:Show()
  elseif self.tip then
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show()
  end
end
local function tipOff() GameTooltip:Hide() end

-- ---------------------------------------------------------------------------
-- Which page
-- ---------------------------------------------------------------------------
function DP.isOpen() local s = S(); return s and s.tab == "dungeons" and s.dp ~= nil or false end
function DP.state() local s = S(); return s and s.dp end

--- The dungeon's entry in the route: { name, from, to, dq }
function DP.entry(name)
  for _, d in ipairs(RG.PrepDungeons and RG.PrepDungeons(true) or {}) do if d.name == name then return d end end
end

-- the dungeon the tracker prepares for
local function prepare(name)
  if RG.db.prepDungeon ~= name then
    RG.db.prepDungeon = name
    if RG.PrepForget then RG.PrepForget() end
    if RG.RouteChanged then RG.RouteChanged() end
  end
end
--- Open a dungeon's page (tab: "over", "bosses", "quests" or "map"); it becomes the one the tracker prepares for.
--- browsing: you're stepping through dungeons from the header, so a tracker that's following one stays on it
function RG.ShowDungeon(name, tab, pick, browsing)
  if not name or not DP.entry(name) then RG.ShowTab("dungeons") return end
  RG.ShowTab("dungeons")
  local s = S()
  s.dp = { name = name, tab = tab or "over" }
  if pick then for k, v in pairs(pick) do s.dp[k] = v end end
  if not (browsing and RG.TrackerView() == "dungeon") then prepare(name) end
  if kit().scrollTop then kit().scrollTop() end
  DP.resetPane()
  refresh()
end
function DP.close()
  S().dp = nil
  if kit().scrollTop then kit().scrollTop() end
  refresh()
end
function DP.setTab(tab)
  local d = DP.state()
  if not d then return end
  d.tab = tab
  if kit().scrollTop then kit().scrollTop() end
  DP.resetPane()
  refresh()
end

local function mapName(m)
  if not (m and C_Map and C_Map.GetMapInfo) then return nil end
  local ok, info = pcall(C_Map.GetMapInfo, m)
  return ok and info and info.name or nil
end
-- the zone a spot is in. (The data puts what stands inside Blackrock Mountain, outside its instances, on the map of the
-- whole continent: say the mountain.)
local function spotZone(p)
  if p[1] == 1415 and p[2] > 45 and p[2] < 53 and p[3] > 60 and p[3] < 68 then return "Blackrock Mountain" end
  return mapName(p[1])
end
function DP.entrance(name) return RG.WAYPOINTS and RG.WAYPOINTS.dungeons and RG.WAYPOINTS.dungeons[name] end
-- the arrow to a spot, and it stays: a second click doesn't switch it off (RG.ArrowTo would, being a toggle)
local function go(wp)
  if not wp then return end
  if RG.Follow then RG.Follow(wp) else RG.PinWaypoint(wp) end
end

-- the tabs this dungeon has: Bosses and the Map only when there's something to show on them
function DP.tabs(name)
  local plan = RG.PrepPlan(name)
  local out = { { "over", "Overview" } }
  if RG.DungeonBosses and #(RG.DungeonBosses(name) or {}) > 0 then out[#out + 1] = { "bosses", "Bosses and loot" } end
  out[#out + 1] = { "quests", plan.can > 0 and ("Quests  " .. plan.obtained .. "/" .. plan.can) or "Quests" }
  if RG.DungeonMap and RG.DungeonMap(name) then out[#out + 1] = { "map", "Map" } end
  return out
end

-- ---------------------------------------------------------------------------
-- Layout: where the list and the pane stand
-- ---------------------------------------------------------------------------
local SPLIT = {   -- each tab: how wide the list is, or how wide the pane is
  over = { pane = 330 }, bosses = { list = 260 }, quests = { list = 300 }, map = { pane = 230 },
}
local STACK_BELOW = 560   -- a content area narrower than this puts the pane under the list
--- g = { left, top, bottom, width (the window's), height, pad, scroll }; returns the list's width.
function DP.layout(frame, g)
  local d = DP.state()
  local total = g.width - g.left - g.pad - 14
  local split = SPLIT[d.tab] or SPLIT.over
  local stacked = total < STACK_BELOW
  local listW, paneW
  if stacked then listW, paneW = total, total + 6
  -- (a middling window shares the room instead of squeezing one side)
  elseif split.list then listW = min(split.list, floor(total * 0.44)); paneW = total - listW - 24
  else paneW = min(split.pane, floor(total * 0.45)); listW = total - paneW - 24 end
  local bodyH = g.height - g.top - g.bottom
  local pane = DP.pane(frame)
  g.scroll:ClearAllPoints()
  pane:ClearAllPoints()
  -- (a map or the checklist wants more of a narrow window than a list of names)
  local listShare = (d.tab == "map" or d.tab == "over") and 0.66 or 0.52
  if stacked then
    local listH = floor(bodyH * listShare)
    g.scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", g.left, -g.top)
    g.scroll:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -(g.pad + 14), -(g.top + listH))
    pane:SetPoint("TOPLEFT", frame, "TOPLEFT", g.left, -(g.top + listH + 8))
    pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -g.pad, g.bottom)
    DP.paneW, DP.paneH = total + 14, bodyH - listH - 8
  else
    g.scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", g.left, -g.top)
    g.scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", g.left + listW, g.bottom)
    pane:SetPoint("TOPLEFT", frame, "TOPLEFT", g.left + listW + 24, -g.top)
    pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -g.pad, g.bottom)
    DP.paneW, DP.paneH = g.width - g.pad - (g.left + listW + 24), bodyH
  end
  DP.listW, DP.stacked = listW, stacked
  DP.listH = stacked and floor(bodyH * listShare) or bodyH
  return listW
end

-- ---------------------------------------------------------------------------
-- The list's rows
-- ---------------------------------------------------------------------------
local function custom(r, key)
  local K = kit()
  K.hideAll(r)
  r.itemID, r.link, r.kind = nil, nil, "custom"
  r:SetBackdrop(nil); r.hl:Hide(); K.glow(r, false)
  r.ctl = rawget(r, "ctl") or {}
  local c = r.ctl[key]
  if not c then c = CreateFrame("Button", nil, r, "BackdropTemplate"); r.ctl[key] = c end
  c:ClearAllPoints(); c:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0); c:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, 0)
  c:Show()
  return c
end

-- the height wrapped words take at a width (the client reports one line before it has laid them out)
local function ceilH(fs, width)
  local h = fs:GetStringHeight() or 0
  if fs.GetUnboundedStringWidth then
    local uw = fs:GetUnboundedStringWidth() or 0
    local _, size = fs:GetFont()
    local lines = max(1, math.ceil(uw * 1.06 / max(1, width)))
    h = max(h, lines * (size or 12) * 1.2)
  end
  fs:SetHeight(max(1, math.ceil(h)))
  return math.ceil(h)
end
DP.textHeight = ceilH

-- one line of a list: a number, an icon or a creature's face; a title and a second line; something short on the right
-- e = { number, tick (true: done, false: to do), icon, iconDim, iconSize, iconEdge, itemID, face (a display id, or false:
--       unknown), title, titleColor, sub, subColor, right, rightColor, picked, dashed, fn, rightFn, tip, key }
local function drawLine(r, e)
  local c = custom(r, "dline")
  local th = T()
  if not c.t then
    c:RegisterForClicks("AnyUp")
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.disc = c:CreateTexture(nil, "ARTWORK"); c.disc:SetTexture("Interface\\AddOns\\Waypath\\Media\\Disc")
    c.num = c:CreateFontString(nil, "OVERLAY")
    c.t = c:CreateFontString(nil, "OVERLAY"); c.s = c:CreateFontString(nil, "OVERLAY"); c.r = c:CreateFontString(nil, "OVERLAY")
    local hl = c:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 0.92, 0.65, 0.07)
    c:SetScript("OnClick", function(self, button)
      if button == "RightButton" then if self.rightFn then self.rightFn(self) end
      elseif self.fn then self.fn(self) end
    end)
    c:SetScript("OnEnter", tipOn); c:SetScript("OnLeave", tipOff)
  end
  -- (no box round a line: a hairline over it, and the picked one a shade lighter)
  if e.picked then box(c, th.pick, th.pick) else c:SetBackdrop(nil) end
  if not c.hair then c.hair = c:CreateTexture(nil, "BORDER"); c.hair:SetHeight(1); c.hair:SetPoint("TOPLEFT", 0, 0); c.hair:SetPoint("TOPRIGHT", 0, 0) end
  c.hair:SetColorTexture(th.line[1], th.line[2], th.line[3], 1); c.hair:SetShown(not e.picked)
  local W = kit().width()
  local lead = 0
  local s = sz(30)
  c.icon:Hide(); c.disc:Hide(); c.num:Hide()
  if c.portrait then c.portrait:Hide() end
  if c.edge then c.edge:Hide() end
  if c.tickBox then c.tickBox:Hide(); c.tickMark:Hide() end
  if e.tick ~= nil then
    s = sz(16)
    if not c.tickBox then
      c.tickBox = c:CreateTexture(nil, "ARTWORK"); c.tickMark = c:CreateTexture(nil, "OVERLAY")
      c.tickMark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    end
    c.tickBox:SetSize(s, s); c.tickBox:ClearAllPoints(); c.tickBox:SetPoint("LEFT", 9, 0)
    c.tickBox:SetColorTexture(e.tick and 0.16 or 0.05, e.tick and 0.24 or 0.042, e.tick and 0.12 or 0.025, 1)
    c.tickMark:SetSize(s + 6, s + 6); c.tickMark:ClearAllPoints(); c.tickMark:SetPoint("CENTER", c.tickBox, "CENTER", 0, 0)
    c.tickBox:Show(); c.tickMark:SetShown(e.tick); lead = s + 20
  elseif e.number then
    c.disc:SetSize(sz(24), sz(24)); c.disc:ClearAllPoints(); c.disc:SetPoint("LEFT", 8, 0)
    if e.picked then c.disc:SetVertexColor(0.914, 0.749, 0.306, 1) else c.disc:SetVertexColor(0.29, 0.23, 0.12, 1) end
    c.disc:Show()
    face(c.num, sz(12), true); c.num:SetText(tostring(e.number)); c.num:ClearAllPoints(); c.num:SetPoint("CENTER", c.disc, "CENTER", 0, 0)
    if e.picked then c.num:SetTextColor(0.17, 0.11, 0.03, 1) else c.num:SetTextColor(th.title[1], th.title[2], th.title[3], 1) end
    c.num:Show(); lead = sz(24) + 14
  elseif e.face ~= nil then
    s = sz(30)
    c.portrait = c.portrait or DP.newPortrait(c)
    c.portrait:ClearAllPoints(); c.portrait:SetPoint("LEFT", 6, 0)
    DP.setPortrait(c.portrait, e.face or nil, s)
    c.portrait:Show(); lead = s + 12
  elseif e.icon then
    s = e.iconSize and sz(e.iconSize) or sz(24)
    c.icon:SetSize(s, s); c.icon:ClearAllPoints(); c.icon:SetPoint("LEFT", 8, 0); c.icon:SetTexture(e.icon)
    if c.icon.SetDesaturated then c.icon:SetDesaturated(e.iconDim and true or false) end
    c.icon:Show(); lead = s + 14
    if e.iconEdge then   -- (a coloured frame round it: an item's state)
      if not c.edge then c.edge = c:CreateTexture(nil, "BORDER") end
      c.edge:SetSize(s + 3, s + 3); c.edge:ClearAllPoints(); c.edge:SetPoint("CENTER", c.icon, "CENTER", 0, 0)
      c.edge:SetColorTexture(e.iconEdge[1], e.iconEdge[2], e.iconEdge[3], 1); c.edge:Show()
      lead = lead + 2
    end
  else lead = 10 end
  face(c.r, sz(11)); c.r:SetText(e.right or ""); c.r:ClearAllPoints(); c.r:SetPoint("RIGHT", -9, 0)
  local rc = e.rightColor or th.dim; c.r:SetTextColor(rc[1], rc[2], rc[3], 1)
  local rw = (e.right and e.right ~= "") and (c.r:GetStringWidth() + 10) or 0
  local tw = max(40, W - lead - rw - 12)
  face(c.t, sz(13)); c.t:SetText(e.title or ""); c.t:SetWidth(tw); c.t:SetJustifyH("LEFT"); c.t:SetWordWrap(true)
  local tc = e.titleColor or th.text; c.t:SetTextColor(tc[1], tc[2], tc[3], 1)
  face(c.s, sz(11)); c.s:SetText(e.sub or ""); c.s:SetWidth(tw); c.s:SetJustifyH("LEFT"); c.s:SetWordWrap(true)
  local sc = e.subColor or th.dim; c.s:SetTextColor(sc[1], sc[2], sc[3], 1)
  local h1, h2 = ceilH(c.t, tw), (e.sub and e.sub ~= "") and ceilH(c.s, tw) or 0
  local h = max(s + 10, h1 + h2 + (h2 > 0 and 3 or 0) + (e.tick ~= nil and 9 or 14))
  local top = floor((h - (h1 + h2 + (h2 > 0 and 3 or 0))) / 2)
  c.t:ClearAllPoints(); c.t:SetPoint("TOPLEFT", lead, -top)
  c.s:ClearAllPoints(); c.s:SetPoint("TOPLEFT", lead, -(top + h1 + 3))
  c.s:SetShown(h2 > 0)
  c.fn, c.rightFn, c.tip, c.line, c.itemID = e.fn, e.rightFn, e.tip, e, e.itemID   -- (an item and no tip: its tooltip)
  r.h = h
  r:Show()
  return c
end

local function rowAt(n) return kit().getRow(n + 1), n + 1 end
function DP.header(n, text) local r; r, n = rowAt(n); kit().setHeader(r, text); return n end
function DP.line(n, e) local r; r, n = rowAt(n); drawLine(r, e); return n end
function DP.custom(n, key) local r; r, n = rowAt(n); return custom(r, key), r, n end
--- A small heading over a group of lines: words on the left, something short on the right
function DP.group(n, text, right, rightColor)
  local c, r; c, r, n = DP.custom(n, "dgroup")
  local th = T()
  if not c.t then
    c.t = c:CreateFontString(nil, "OVERLAY"); c.r = c:CreateFontString(nil, "OVERLAY")
    c.rule = c:CreateTexture(nil, "ARTWORK")
  end
  c:SetBackdrop(nil)
  local W = kit().width()
  face(c.r, sz(11)); c.r:SetText(right or ""); c.r:ClearAllPoints(); c.r:SetPoint("BOTTOMRIGHT", -4, 5)
  local rc = rightColor or th.dim; c.r:SetTextColor(rc[1], rc[2], rc[3], 1)
  local rw = (right and right ~= "") and (c.r:GetStringWidth() + 12) or 0
  local tw = max(60, W - rw - 8)
  face(c.t, sz(12), true); c.t:SetText(text:upper()); c.t:SetWidth(tw); c.t:SetJustifyH("LEFT"); c.t:SetWordWrap(true)
  c.t:SetTextColor(th.title[1], th.title[2], th.title[3], 1); c.t:ClearAllPoints(); c.t:SetPoint("BOTTOMLEFT", 4, 5)
  r.h = ceilH(c.t, tw) + 12
  c.rule:SetColorTexture(0.42, 0.34, 0.19, 1); c.rule:ClearAllPoints()
  c.rule:SetPoint("BOTTOMLEFT", 0, 1); c.rule:SetPoint("BOTTOMRIGHT", 0, 1); c.rule:SetHeight(1)
  c.fn, c.tip = nil, nil
  r:Show()
  return n
end
function DP.words(n, text, color)
  local c, r; c, r, n = DP.custom(n, "dwords")
  local th = T()
  if not c.t then c.t = c:CreateFontString(nil, "OVERLAY") end
  c:SetBackdrop(nil)
  local W = kit().width()
  face(c.t, sz(11.5)); c.t:SetText(text); c.t:SetWidth(W - 8); c.t:SetJustifyH("LEFT"); c.t:SetWordWrap(true)
  c.t:ClearAllPoints(); c.t:SetPoint("TOPLEFT", 4, -3)
  local col = color or th.dim; c.t:SetTextColor(col[1], col[2], col[3], 1)
  r.h = ceilH(c.t, W - 8) + 8
  c.fn, c.tip = nil, nil
  r:Show()
  return n
end

-- ---------------------------------------------------------------------------
-- A creature's face: the game's own round portrait of its model, else the model itself, head and shoulders
-- ---------------------------------------------------------------------------
local UNKNOWN_FACE = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01"
function DP.newPortrait(parent)
  local p = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  p.tex = p:CreateTexture(nil, "ARTWORK"); p.tex:SetPoint("TOPLEFT", 2, -2); p.tex:SetPoint("BOTTOMRIGHT", -2, 2)
  return p
end
function DP.setPortrait(p, display, size)
  p:SetSize(size, size)
  box(p, { 0.043, 0.051, 0.078, 1 }, BRASS)
  display = display and display > 0 and display or nil
  if display and SetPortraitTextureFromCreatureDisplayID then
    SetPortraitTextureFromCreatureDisplayID(p.tex, display)
    p.tex:SetTexCoord(0, 1, 0, 1); p.tex:Show()
    if p.model then p.model:Hide() end
  elseif display and not (RG.WorldLoading and RG.WorldLoading()) then
    -- (a client without the portrait call: the model stands in the frame; never while a loading screen is up)
    if not p.model then
      local ok, m = pcall(CreateFrame, "PlayerModel", nil, p)
      if ok and m then p.model = m; m:SetPoint("TOPLEFT", 2, -2); m:SetPoint("BOTTOMRIGHT", -2, 2) end
    end
    local m = p.model
    if m and m.SetDisplayInfo then
      p.tex:Hide(); m:Show()
      if p.shown ~= display then
        p.shown = display
        pcall(m.SetDisplayInfo, m, display)
        if m.SetPortraitZoom then pcall(m.SetPortraitZoom, m, 0.9) end
        if m.SetFacing then pcall(m.SetFacing, m, 0.35) end
      end
    else p.tex:SetTexture(UNKNOWN_FACE); p.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93); p.tex:Show() end
  else
    p.tex:SetTexture(UNKNOWN_FACE); p.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93); p.tex:Show()
    if p.model then p.model:Hide() end
  end
  p.display = display
end

-- ---------------------------------------------------------------------------
-- The pane on the right: what you picked, top to bottom
-- ---------------------------------------------------------------------------
function DP.pane(frame)
  if frame.dpane then return frame.dpane end
  local pane = CreateFrame("Frame", nil, frame, "BackdropTemplate"); frame.dpane = pane; DP.paneFrame = pane
  local sf = CreateFrame("ScrollFrame", nil, pane, "UIPanelScrollFrameTemplate"); pane.scroll = sf
  sf:SetPoint("TOPLEFT", 12, -10); sf:SetPoint("BOTTOMRIGHT", -20, 10)
  pcall(function()
    local sb = sf.ScrollBar
    if not sb then return end
    for _, k in ipairs({ "ScrollUpButton", "ScrollDownButton" }) do if sb[k] then sb[k]:Hide(); sb[k]:SetAlpha(0); sb[k]:EnableMouse(false) end end
    local th = sb.GetThumbTexture and sb:GetThumbTexture()
    if th then th:SetTexture(WHITE); th:SetVertexColor(0.6, 0.5, 0.28, 1); th:SetWidth(5) end
    if sb.SetWidth then sb:SetWidth(8) end
    sf.sb = sb
  end)
  local body = CreateFrame("Frame", nil, sf); body:SetSize(10, 10); sf:SetScrollChild(body); pane.body = body
  pane.pool, pane.used = {}, {}
  return pane
end
function DP.resetPane()
  if DP.paneFrame then DP.paneFrame.scroll:SetVerticalScroll(0) end
end

-- a pooled widget of a kind, made on first use
local function take(pane, kind, make)
  pane.used[kind] = (pane.used[kind] or 0) + 1
  pane.pool[kind] = pane.pool[kind] or {}
  local w = pane.pool[kind][pane.used[kind]]
  if not w then w = make(pane.body); pane.pool[kind][pane.used[kind]] = w end
  w:ClearAllPoints(); w:Show()
  return w
end

-- the pane being filled
local P = {}
DP.P = P
local function newText(parent) local f = parent:CreateFontString(nil, "OVERLAY"); f:SetJustifyH("LEFT"); return f end
function P.begin(frame)
  local pane = DP.pane(frame)
  for kind, list in pairs(pane.pool) do for _, w in ipairs(list) do w:Hide() end; pane.used[kind] = 0 end
  P.pane, P.y, P.w = pane, 0, max(160, (DP.paneW or 300) - 34)
  box(pane, T().box, T().boxEdge)
  pane:Show()
end
function P.finish() P.pane.body:SetSize(P.w, max(10, P.y + 4)) end
function P.space(n) P.y = P.y + n end
--- A block of words. opt = { size, color, head, center, gap, x, width }
function P.text(text, opt)
  opt = opt or {}
  local f = take(P.pane, "text", newText)
  local x = opt.x or 0
  local w = opt.width or (P.w - x)
  face(f, sz(opt.size or 12), opt.head)
  f:SetText(text); f:SetWidth(w); f:SetWordWrap(true); f:SetJustifyH(opt.center and "CENTER" or "LEFT")
  local c = opt.color or T().text; f:SetTextColor(c[1], c[2], c[3], 1)
  f:SetPoint("TOPLEFT", P.pane.body, "TOPLEFT", x, -P.y)
  local h = ceilH(f, w)
  if not opt.keep then P.y = P.y + h + (opt.gap or 6) end
  return h, f
end
function P.label(text) P.space(4); P.text(text:upper(), { size = 10.5, head = true, color = T().gold, gap = 3 }) end
--- A line you can click: words on the left, something short on the right
function P.line(left, right, fn, tip, rightFn)
  local b = take(P.pane, "line", function(parent)
    local b = CreateFrame("Button", nil, parent)
    b:RegisterForClicks("AnyUp")
    b.t, b.r = newText(b), newText(b)
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.92, 0.65, 0.08)
    b:SetScript("OnClick", function(self, button) if button == "RightButton" and self.rightFn then self.rightFn(self) elseif self.fn then self.fn(self) end end)
    b:SetScript("OnEnter", tipOn); b:SetScript("OnLeave", tipOff)
    return b
  end)
  face(b.r, sz(11)); b.r:SetText(right or ""); b.r:ClearAllPoints(); b.r:SetPoint("TOPRIGHT", 0, -1)
  local rw = (right and right ~= "") and (b.r:GetStringWidth() + 10) or 0
  face(b.t, sz(12)); b.t:SetText(left or ""); b.t:SetWidth(P.w - rw); b.t:SetWordWrap(true); b.t:ClearAllPoints(); b.t:SetPoint("TOPLEFT", 0, -1)
  local h = ceilH(b.t, P.w - rw) + 3
  b:SetSize(P.w, h); b:SetPoint("TOPLEFT", P.pane.body, "TOPLEFT", 0, -P.y)
  b.fn, b.tip, b.rightFn, b.itemID = fn, tip, rightFn, nil
  b:EnableMouse((fn or tip or rightFn) and true or false)
  P.y = P.y + h + 3
  return b
end
--- A button across the pane or beside the one before it (inline = true)
function P.button(text, fn, primary, tip)
  local b = take(P.pane, "button", function(parent)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b.t = b:CreateFontString(nil, "OVERLAY"); b.t:SetPoint("CENTER", 0, 0)
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 1, 1, 0.08)
    b:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
    b:SetScript("OnEnter", tipOn); b:SetScript("OnLeave", tipOff)
    return b
  end)
  face(b.t, sz(11.5), true); b.t:SetText(text:upper())
  if primary then box(b, { 0.914, 0.749, 0.306, 1 }, { 0.96, 0.84, 0.54, 1 }); b.t:SetTextColor(0.23, 0.165, 0.07, 1)
  else box(b, T().raised, BRASS); local c = T().subT; b.t:SetTextColor(c[1], c[2], c[3], 1) end
  b:SetSize(min(P.w, b.t:GetStringWidth() + 34), sz(24))
  b:SetPoint("TOPLEFT", P.pane.body, "TOPLEFT", 0, -P.y)
  b.fn, b.tip = fn, tip
  P.y = P.y + sz(24) + 6
  return b
end
--- Chips in a row: { { text, on, fn }, ... }
function P.chips(list)
  local x, h = 0, sz(21)
  for _, e in ipairs(list) do
    local b = take(P.pane, "chip", function(parent)
      local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
      b.t = b:CreateFontString(nil, "OVERLAY"); b.t:SetPoint("CENTER", 0, 0)
      b:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
      return b
    end)
    face(b.t, sz(11)); b.t:SetText(e[1])
    local w = b.t:GetStringWidth() + 20
    if x > 0 and x + w > P.w then x = 0; P.y = P.y + h + 4 end
    b:SetSize(w, h); b:SetPoint("TOPLEFT", P.pane.body, "TOPLEFT", x, -P.y)
    local on = e[2]
    box(b, on and T().pick or T().panel, on and T().gold or EDGE)
    local c = on and T().title or T().text; b.t:SetTextColor(c[1], c[2], c[3], 1)
    b.fn, b.label = e[3], e[1]
    x = x + w + 6
  end
  P.y = P.y + h + 8
end
--- A creature's face with its name beside it (or under it, centred)
function P.creature(display, title, sub, extra, size)
  size = size or sz(60)
  local p = take(P.pane, "face", DP.newPortrait)
  DP.setPortrait(p, display, size)
  p:SetPoint("TOPLEFT", P.pane.body, "TOPLEFT", 0, -P.y)
  local x = size + 12
  local top = P.y
  P.y = P.y + 3
  -- (a long name beside the face in a narrow pane would break mid-word: smaller letters, else under the face)
  local longest = ""
  for w in title:gmatch("%S+") do if #w > #longest then longest = w end end
  local titleSize, probe = 17, take(P.pane, "text", newText)
  probe:SetWordWrap(false); probe:SetWidth(0)
  local function wide() face(probe, sz(titleSize), true); probe:SetText(longest); return probe:GetStringWidth() > P.w - x end
  while titleSize > 13 and wide() do titleSize = titleSize - 1 end
  if wide() then x, titleSize = 0, 15; P.y = top + size + 6 end
  probe:Hide()
  P.text(title, { size = titleSize, head = true, color = T().title, x = x, gap = 2 })
  if sub then P.text(sub, { size = 11.5, color = T().text, x = x, gap = 2 }) end
  if extra then P.text(extra, { size = 11, color = T().dim, x = x, gap = 2 }) end
  P.y = max(P.y, top + size) + 8
end
--- A row of small faces that open something: { { display, name, fn, tip }, ... }
function P.faces(list)
  local s, x = sz(38), 0
  for _, e in ipairs(list) do
    local b = take(P.pane, "smallface", function(parent)
      local b = CreateFrame("Button", nil, parent)
      b.p = DP.newPortrait(b); b.p:SetPoint("TOPLEFT", 0, 0)
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.92, 0.65, 0.14)
      b:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
      b:SetScript("OnEnter", tipOn); b:SetScript("OnLeave", tipOff)
      return b
    end)
    if x > 0 and x + s > P.w then x = 0; P.y = P.y + s + 5 end
    DP.setPortrait(b.p, e.display, s)
    b.p:SetFrameLevel(b:GetFrameLevel())
    b:SetSize(s, s); b:SetPoint("TOPLEFT", P.pane.body, "TOPLEFT", x, -P.y)
    b.fn, b.tip, b.name = e.fn, e.tip or e.name, e.name
    x = x + s + 5
  end
  P.y = P.y + s + 8
end

local QUALITY = { [0] = { 0.62, 0.62, 0.62 }, { 1, 1, 1 }, { 0.31, 0.88, 0.35 }, { 0.35, 0.67, 1 }, { 0.75, 0.48, 1 }, { 1, 0.6, 0.2 } }
local function itemIcon(id)
  local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local _, _, _, _, icon = instant(id)
  return icon or 134400
end
--- What kind of thing it is, as the game says it: "Back · Cloth", "Two-Hand · Maces"
function DP.itemType(id)
  local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local _, _, sub, loc = instant(id)
  local slot = loc and loc ~= "" and _G[loc]
  if sub == "Miscellaneous" then sub = nil end   -- (the game's word for "no kind": it says nothing)
  if slot and sub and sub ~= "" and sub ~= slot then
    -- ("Two-Hand" and "Two-Handed Maces": the kind alone says it)
    if sub:find(slot, 1, true) then return sub end
    return slot .. "  \194\183  " .. sub
  end
  return slot or sub or ""
end
-- Items the game hasn't sent yet are asked for a few at a time (a page of dungeons names hundreds at once); each
-- one that arrives redraws the page, which asks for the next ones.
local ASK_AT_ONCE = 60
local asked, askedAt, since = 0, -1, {}
local GIVEN_UP = 15   -- seconds: an item the game still hasn't sent isn't coming soon
local function ask(id)
  local now = GetTime and GetTime() or 0
  if now ~= askedAt then asked, askedAt = 0, now end
  if asked < ASK_AT_ONCE then asked = asked + 1; since[id] = since[id] or now; RG.RequestItem(id) end
end
--- What the page needs to know to judge an item: its link, the level it needs. While the game hasn't sent it: nil,
--- then "loading", or "unknown" once it has had long enough
function DP.itemFacts(id)
  local _, link, _, _, minLevel, _, _, _, loc = RG.ItemInfo(id)
  if not link then
    ask(id)
    local state = (since[id] and (GetTime and GetTime() or 0) - since[id] > GIVEN_UP) and "unknown" or "loading"
    -- (an answer made while an item's data is on its way isn't one to keep: Completion.lua's dungeons part)
    if state == "loading" then DP.loadingSeen = true end
    return nil, state
  end
  if not loc or loc == "" then local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant; loc = select(4, instant(id)) end
  return { link = link, level = minLevel or 0, gear = loc and RG.EQUIP_SLOTS[loc] and true or false }
end
--- How much better than what you wear, or nil: every drop you can equip is weighed the way its tooltip weighs it (the
--- gear guide lists only a few picks a slot, so it can't be what decides this)
function DP.upgrade(id)
  local f = DP.itemFacts(id)
  if not (f and f.gear and RG.ClassAllows(f.link)) then return nil end
  local ok, delta = pcall(RG.Compare, f.link)
  if ok and delta and delta > 0.5 then return delta end
end
--- An item you could wear that does something its score can't count: that line of it, else nil
function DP.effect(id)
  local f = DP.itemFacts(id)
  if not (f and f.gear and RG.CanUse(f.link) and RG.ClassAllows(f.link)) then return nil end
  return RG.UnscoredEffect(f.link)
end
--- The level an item needs when you're not there yet, else nil
function DP.laterLevel(id)
  local f = DP.itemFacts(id)
  return f and f.level > (UnitLevel("player") or 1) and f.level or nil
end
local function itemClick(self)
  local id = self.itemID
  if not id then return end
  local link = select(2, RG.ItemInfo(id))
  if link and IsModifiedClick then
    local insert = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
    if IsModifiedClick("CHATLINK") and insert then insert(link) return end
    if IsModifiedClick("DRESSUP") and DressUpItemLink then DressUpItemLink(link) return end
  end
  if self.fn then self.fn() elseif RG.ShowItemSource and RG.GuideByID and RG.GuideByID[id] then RG.ShowItemSource(RG.GuideByID[id]) end
end
--- Item tiles: { { id, name, quality, note, note2, plus, fn }, ... } in `cols` columns
function P.items(list, cols)
  cols = cols or 1
  while cols > 1 and (P.w - (cols - 1) * 6) / cols < sz(170) do cols = cols - 1 end
  local w = floor((P.w - (cols - 1) * 6) / cols)
  local rowTop, rowH = P.y, 0
  for i, e in ipairs(list) do
    local col = (i - 1) % cols
    if col == 0 and i > 1 then rowTop = rowTop + rowH + 6; rowH = 0 end
    local b = take(P.pane, "item", function(parent)
      local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
      b:RegisterForClicks("AnyUp")
      b.edge = b:CreateTexture(nil, "ARTWORK"); b.icon = b:CreateTexture(nil, "OVERLAY")
      b.t, b.n, b.n2, b.plus = newText(b), newText(b), newText(b), newText(b)
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 0.92, 0.65, 0.08)
      b:SetScript("OnClick", itemClick)
      b:SetScript("OnEnter", function(self) tipOn(self) end); b:SetScript("OnLeave", tipOff)
      return b
    end)
    local q = QUALITY[e.quality or 1] or QUALITY[1]
    box(b, { 0.125, 0.105, 0.065, 1 }, EDGE)
    local ic = sz(32)
    b.edge:SetSize(ic + 2, ic + 2); b.edge:ClearAllPoints(); b.edge:SetPoint("LEFT", 6, 0); b.edge:SetColorTexture(q[1], q[2], q[3], 0.9)
    b.icon:SetSize(ic, ic); b.icon:ClearAllPoints(); b.icon:SetPoint("CENTER", b.edge, "CENTER", 0, 0); b.icon:SetTexture(itemIcon(e.id)); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    face(b.plus, sz(12.5), true); b.plus:SetText(e.plus and string.format("+%.0f", e.plus) or ""); b.plus:SetTextColor(0.56, 0.9, 0.6, 1)
    b.plus:ClearAllPoints(); b.plus:SetPoint("TOPRIGHT", -7, -6)
    local pw = e.plus and (b.plus:GetStringWidth() + 8) or 0
    local x = ic + 16
    local tw = w - x - 8
    local y = 6
    local function put(fs, text, size, color, width)
      if not text or text == "" then fs:Hide() return end
      face(fs, sz(size)); fs:SetText(text); fs:SetWidth(width); fs:SetWordWrap(true); fs:SetTextColor(color[1], color[2], color[3], 1)
      fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", x, -y); fs:Show()
      y = y + ceilH(fs, width) + 1
    end
    -- (large text in a narrow pane: a name's long word gets smaller letters rather than breaking in two)
    local size, longest = 12, ""
    for word in tostring(e.name):gmatch("%S+") do if #word > #longest then longest = word end end
    b.t:SetWidth(0); b.t:SetWordWrap(false)
    while size > 8 do
      face(b.t, sz(size)); b.t:SetText(longest)
      if b.t:GetStringWidth() <= tw - pw then break end
      size = size - 1
    end
    put(b.t, e.name, size, q, tw - pw)
    put(b.n, e.note, 10.5, T().dim, tw)
    put(b.n2, e.note2, 10.5, T().subT, tw)
    local h = max(ic + 14, y + 5)
    b:SetSize(w, h); b:SetPoint("TOPLEFT", P.pane.body, "TOPLEFT", col * (w + 6), -rowTop)
    b.itemID, b.fn, b.tip, b.item = e.id, e.fn, nil, e
    rowH = max(rowH, h)
  end
  if #list > 0 then P.y = rowTop + rowH + 8 end
end

-- ---------------------------------------------------------------------------
-- Switching dungeons from the header
-- ---------------------------------------------------------------------------
--- the dungeons you can step through, in the cards' order (your own order, hidden ones left out), and where `current` is
function DP.switchList(current)
  local cards = {}
  for i, e in ipairs(RG.PrepDungeons and RG.PrepDungeons(true) or {}) do cards[i] = { key = e.name, e = e } end
  local shown = RG.ArrangeCards and RG.ArrangeCards("dungeon", cards, false) or cards
  local found
  for _, c in ipairs(shown) do if c.key == current then found = true end end
  if not found then shown = cards end   -- (the one you're on is hidden: step through them all)
  local out, at = {}, 1
  for i, c in ipairs(shown) do out[i] = c.e; if c.key == current then at = i end end
  return out, at
end
function DP.step(delta)
  local d = DP.state()
  if not d then return end
  local list, at = DP.switchList(d.name)
  local other = list[at + delta]
  DP.closeList()
  if other then RG.ShowDungeon(other.name, d.tab, nil, true) end
end

local menu
function DP.closeList() if menu then menu:Hide() end end
local function buildList()
  menu = CreateFrame("Frame", "WaypathDungeonList", UIParent, "BackdropTemplate")
  menu:SetFrameStrata("FULLSCREEN_DIALOG"); menu:SetClampedToScreen(true); menu:EnableMouse(true)
  local catch = CreateFrame("Button", nil, UIParent); menu.catch = catch
  catch:SetAllPoints(UIParent); catch:SetFrameStrata("FULLSCREEN"); catch:RegisterForClicks("AnyUp")
  catch:SetScript("OnClick", function() menu:Hide() end)
  menu:SetScript("OnHide", function() catch:Hide() end)
  local sf = CreateFrame("ScrollFrame", nil, menu, "UIPanelScrollFrameTemplate"); menu.scroll = sf
  sf:SetPoint("TOPLEFT", 5, -5); sf:SetPoint("BOTTOMRIGHT", -26, 5)
  local body = CreateFrame("Frame", nil, sf); body:SetSize(10, 10); sf:SetScrollChild(body); menu.body = body
  menu.rows = {}
  if UISpecialFrames then table.insert(UISpecialFrames, "WaypathDungeonList") end
  menu:Hide(); catch:Hide()
end
--- the whole list under the name: its levels, and the best upgrade each has for you
function DP.toggleList(anchor)
  if menu and menu:IsShown() then menu:Hide() return end
  local d = DP.state()
  if not d then return end
  if not menu then buildList() end
  local th = T()
  box(menu, { 0.075, 0.062, 0.038, 0.98 }, th.gold)
  local list, at = DP.switchList(d.name)
  local rowH, W = sz(21), sz(330)
  for i, e in ipairs(list) do
    local b = menu.rows[i]
    if not b then
      b = CreateFrame("Button", nil, menu.body, "BackdropTemplate")
      b.t, b.r = b:CreateFontString(nil, "OVERLAY"), b:CreateFontString(nil, "OVERLAY")
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.92, 0.65, 0.1)
      b:SetScript("OnClick", function(self)
        menu:Hide()
        local now = DP.state()
        if now and self.dungeon ~= now.name then RG.ShowDungeon(self.dungeon, now.tab, nil, true) end
      end)
      menu.rows[i] = b
    end
    local best = DP.bestForYou and DP.bestForYou(e.name)[1]
    b.dungeon = e.name
    b:SetSize(W, rowH); b:ClearAllPoints(); b:SetPoint("TOPLEFT", menu.body, "TOPLEFT", 0, -(i - 1) * rowH)
    local on = i == at
    box(b, on and th.pick or { 0, 0, 0, 0 }, on and th.gold or { 0, 0, 0, 0 })
    face(b.r, sz(11)); b.r:SetText(e.from .. "-" .. e.to .. (best and (GREEN .. string.format("  +%.0f", best.plus) .. "|r") or ""))
    b.r:ClearAllPoints(); b.r:SetPoint("RIGHT", -8, 0); b.r:SetTextColor(th.dim[1], th.dim[2], th.dim[3], 1)
    face(b.t, sz(12)); b.t:SetText(e.name); b.t:SetWordWrap(false); b.t:SetJustifyH("LEFT")
    b.t:SetWidth(max(60, W - b.r:GetStringWidth() - 24)); b.t:ClearAllPoints(); b.t:SetPoint("LEFT", 8, 0)
    b.t:SetTextColor(th.text[1], th.text[2], th.text[3], 1)
    b:Show()
  end
  for i = #list + 1, #menu.rows do menu.rows[i]:Hide() end
  local rows = min(#list, 16)
  menu.body:SetSize(W, max(10, #list * rowH))
  menu:SetSize(W + 31, rows * rowH + 10)
  menu:ClearAllPoints(); menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", -4, -2)
  menu.catch:Show(); menu:Show()
  -- (open with the dungeon you're on in view)
  menu.scroll:SetVerticalScroll(max(0, min(#list - rows, at - floor(rows / 2) - 1)) * rowH)
end

-- ---------------------------------------------------------------------------
-- The header over the page: its picture, name, levels, the way there, and the tabs
-- ---------------------------------------------------------------------------
local function buildHeader(frame)
  local h = CreateFrame("Frame", nil, frame.banner, "BackdropTemplate"); frame.dhead = h
  h:SetAllPoints(frame.banner); h:SetFrameLevel(frame.banner:GetFrameLevel() + 2)
  h.art = h:CreateTexture(nil, "ARTWORK", nil, 0); h.art:SetPoint("TOPLEFT", 1, -1); h.art:SetPoint("BOTTOMRIGHT", -1, 1)
  h.shade = h:CreateTexture(nil, "ARTWORK", nil, 1); h.shade:SetPoint("TOPLEFT", 1, -1); h.shade:SetPoint("BOTTOMRIGHT", -1, 1); h.shade:SetColorTexture(0.03, 0.025, 0.012, 0.56)
  local function link(parent)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b.t = b:CreateFontString(nil, "OVERLAY"); b.t:SetPoint("CENTER", 0, 0)
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 1, 1, 0.1)
    b:SetScript("OnEnter", tipOn); b:SetScript("OnLeave", tipOff)
    return b
  end
  h.back = link(h); h.back:SetPoint("TOPLEFT", 10, -8); h.back:SetScript("OnClick", DP.close)
  -- another dungeon, without going back: the one before or after, or the name for the whole list
  h.prev, h.next = link(h), link(h)
  h.prev:SetScript("OnClick", function() DP.step(-1) end)
  h.next:SetScript("OnClick", function() DP.step(1) end)
  h.pick = link(h)
  h.pick:SetScript("OnClick", function(self) DP.toggleList(self) end)
  h.pick.mark = h.pick:CreateTexture(nil, "OVERLAY"); h.pick.mark:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
  h:SetScript("OnHide", function() DP.closeList() end)
  h.title = h.pick:CreateFontString(nil, "OVERLAY"); h.title:SetJustifyH("LEFT"); h.title:SetShadowColor(0, 0, 0, 1); h.title:SetShadowOffset(1, -1)
  h.sub = h:CreateFontString(nil, "OVERLAY"); h.sub:SetJustifyH("LEFT"); h.sub:SetShadowColor(0, 0, 0, 1); h.sub:SetShadowOffset(1, -1)
  h.way = link(h); h.way:SetPoint("TOPRIGHT", -10, -10)
  h.way:SetScript("OnClick", function(self) go(self.wp) end)
  h.tabs = {}
  for i = 1, 4 do
    local b = link(h); h.tabs[i] = b
    b:SetScript("OnClick", function(self) DP.setTab(self.key) end)
  end
  return h
end
local function drawHeader(frame)
  local d = DP.state()
  local high, low = DP.bannerHeight(frame:GetHeight())
  local e = DP.entry(d.name)
  local h = frame.dhead or buildHeader(frame)
  local th = T()
  local w = max(200, (frame:GetWidth() or 900) - (frame.contentLeft or 250) - 22)
  local file, l, r, t, b, ratio = RG.PlaceArt(d.name)
  if file then
    local shape = (w - 2) / (high - 2)
    if shape >= ratio then local keep = (b - t) * ratio / shape; local mid = t + (b - t) * 0.5; t, b = mid - keep / 2, mid + keep / 2
    else local keep = (r - l) * shape / ratio; local mid = (l + r) / 2; l, r = mid - keep / 2, mid + keep / 2 end
    h.art:SetTexture(file); h.art:SetTexCoord(l, r, t, b); h.art:Show()
  else h.art:Hide() end
  box(h, { 0.07, 0.058, 0.035, 1 }, { 0.42, 0.33, 0.17, 1 })
  -- (the way back is a button, boxed as the tabs are and in brighter words: a bare small link wasn't found, the user's
  -- review, 2026-12-05)
  face(h.back.t, sz(12.5), true); h.back.t:SetText("<   ALL DUNGEONS"); h.back.t:SetTextColor(1, 0.92, 0.66, 1)
  h.back:SetSize(h.back.t:GetStringWidth() + 22, sz(22)); box(h.back, { 0.08, 0.067, 0.04, 0.92 }, BRASS)
  h.back.tip = "Back to the list of every dungeon"
  face(h.title, sz(21), true); h.title:SetText(d.name); h.title:SetTextColor(1, 0.92, 0.66, 1)
  local top = 8 + sz(23) + (low and 0 or 3)
  local row, side = sz(25), sz(21)
  local list, at = DP.switchList(d.name)
  for k, b in ipairs({ h.prev, h.next }) do
    local other = list[at + (k == 1 and -1 or 1)]
    face(b.t, sz(13), true); b.t:SetText(k == 1 and "<" or ">")
    local c = other and th.title or { 0.45, 0.4, 0.3 }; b.t:SetTextColor(c[1], c[2], c[3], 1)
    box(b, { 0.08, 0.067, 0.04, 0.85 }, other and BRASS or EDGE)
    b:SetSize(side, side); b.dungeon = other and other.name or nil
    b.tip = other and (other.name .. "  \194\183  levels " .. other.from .. "-" .. other.to) or nil
  end
  h.sub:SetShown(not low)
  local wp = DP.entrance(d.name)
  local where = wp and mapName(wp[1])
  face(h.sub, sz(12)); h.sub:SetText((e and ("Levels " .. e.from .. "-" .. e.to) or "") .. (where and ("  \194\183  entrance in " .. where) or ""))
  h.sub:SetTextColor(0.95, 0.9, 0.78, 1)
  if wp then
    h.way.wp = wp; h.way.tip = "A map pin and the arrow to " .. tostring(wp[4]) .. "."
    face(h.way.t, sz(11), true); h.way.t:SetText(w > 560 and "GUIDE ME TO THE ENTRANCE" or "ENTRANCE")
    h.way.t:SetTextColor(0.23, 0.165, 0.07, 1); box(h.way, { 0.914, 0.749, 0.306, 1 }, { 0.96, 0.84, 0.54, 1 })
    h.way:SetSize(h.way.t:GetStringWidth() + 26, sz(22)); h.way:Show()
  else h.way:Hide() end
  -- the arrows either side of the name (a long name gets smaller letters in a narrow window, and is cut last of all)
  local avail = max(80, w - 14 - 2 * (side + 5) - sz(16) - 30 - ((wp and h.way:GetWidth()) or 0))
  h.title:SetWordWrap(false); h.title:SetWidth(0)
  for _, size in ipairs({ 21, 18, 16, 14, 12, 11 }) do
    face(h.title, sz(size), true); h.title:SetText(d.name)
    if h.title:GetStringWidth() <= avail then break end
  end
  local nameW = min(avail, math.ceil(h.title:GetStringWidth()) + 2)
  h.title:SetWidth(nameW)
  h.prev:ClearAllPoints(); h.prev:SetPoint("TOPLEFT", h, "TOPLEFT", 12, -(top + floor((row - side) / 2)))
  h.pick:ClearAllPoints(); h.pick:SetPoint("TOPLEFT", h, "TOPLEFT", 12 + side + 5, -top); h.pick:SetSize(nameW + sz(16) + 10, row)
  box(h.pick, { 0, 0, 0, 0.001 }, { 0, 0, 0, 0 })
  h.title:ClearAllPoints(); h.title:SetPoint("LEFT", h.pick, "LEFT", 3, 0)
  h.pick.mark:SetSize(sz(14), sz(14)); h.pick.mark:ClearAllPoints(); h.pick.mark:SetPoint("LEFT", h.title, "RIGHT", 4, -2)
  h.pick.tip = "Every dungeon: click to switch"
  h.next:ClearAllPoints(); h.next:SetPoint("TOPLEFT", h, "TOPLEFT", 12 + side + 5 + h.pick:GetWidth() + 4, -(top + floor((row - side) / 2)))
  h.sub:ClearAllPoints(); h.sub:SetPoint("TOPLEFT", h, "TOPLEFT", 12 + side + 8, -(top + row + 1))
  h.sub:SetWidth(max(80, w - 30 - side)); h.sub:SetWordWrap(false)
  local tabs = DP.tabs(d.name)
  local size, pad = 11, 26
  local function total()
    local sum = 0
    for i, tb in ipairs(tabs) do
      local btn = h.tabs[i]; face(btn.t, sz(size), true); btn.t:SetText(tb[2]:upper()); sum = sum + btn.t:GetStringWidth() + pad + 5
    end
    return sum
  end
  for _, step in ipairs({ { 11, 26 }, { 10, 16 }, { 9, 10 }, { 8, 6 } }) do
    size, pad = step[1], step[2]
    if total() <= w - 20 then break end
  end
  local x = 10
  for i, btn in ipairs(h.tabs) do
    local tb = tabs[i]
    if tb then
      local on = d.tab == tb[1]
      btn.key, btn.on = tb[1], on
      btn:SetSize(btn.t:GetStringWidth() + pad, sz(22)); btn:ClearAllPoints(); btn:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", x, 8)
      box(btn, on and { 0.23, 0.17, 0.055, 1 } or { 0.08, 0.067, 0.04, 0.92 }, on and th.gold or { 0.42, 0.33, 0.19, 1 })
      if on then btn.t:SetTextColor(1, 0.92, 0.66, 1) else btn.t:SetTextColor(0.9, 0.85, 0.72, 1) end
      btn:Show(); x = x + btn:GetWidth() + 5
    else btn:Hide() end
  end
  h:Show()
end

-- ---------------------------------------------------------------------------
-- Quests: what each quest says, shared by the Overview and the Quests tab
-- ---------------------------------------------------------------------------
local function qd(id) return id and RG.QDATA and RG.QDATA[id] end
local QICON = { have = "Interface\\GossipFrame\\ActiveQuestIcon", ready = "Interface\\GossipFrame\\ActiveQuestIcon", pickup = "Interface\\GossipFrame\\AvailableQuestIcon" }
local STATE_COLOR = { pickup = { 0.96, 0.84, 0.5 }, ready = { 0.96, 0.84, 0.5 }, have = { 0.56, 0.9, 0.6 }, wait = { 0.6, 0.8, 1 }, level = { 0.72, 0.67, 0.55 },
  after = { 0.72, 0.67, 0.55 }, inside = { 0.72, 0.67, 0.55 }, skipped = { 0.6, 0.57, 0.5 } }
local function stateWords(t)
  local before = #t.chain - 1
  if t.state == "have" then return "In your log: keep it for the run" end
  if t.state == "ready" then return "Ready to hand in" end
  if t.state == "after" then return "After the run" end
  if t.state == "inside" then return t.trip and t.why and (t.why:gsub("^%l", string.upper)) or "Starts in the run" end
  if t.state == "skipped" then return "Skipped, with its chain" end
  if t.state == "level" then return t.why and (t.why:gsub("^at ", "At ")) or "Needs a higher level" end
  if before > 0 then return before .. " quest" .. (before == 1 and "" or "s") .. " before it" end
  return t.state == "wait" and "An earlier quest first" or "Pick it up"
end
local function place(p)
  if not p then return nil end
  local zone = spotZone(p)
  return (p[4] or "?") .. (zone and (", " .. zone) or "")
end
-- what it asks, from its objectives ("k" kill, "i" bring an item, "o" an object, "e" an event)
-- (the same words as the tracker's tooltip: DungeonPrep.lua's RG.QuestObjectiveWords)
local function objective(id)
  local lines = {}
  for _, o in ipairs(RG.QuestObjectiveWords and RG.QuestObjectiveWords(id) or {}) do
    lines[#lines + 1] = (o.done and GREEN or "") .. o.text .. (o.prog and ("  " .. o.prog) or "") .. (o.done and "|r" or "")
  end
  return #lines > 0 and table.concat(lines, "\n") or nil
end
-- the next thing to do in a quest's chain, and where: { map, x, y, name }
local function nextStep(t)
  for _, st in ipairs(t.chain or {}) do
    local d = qd(st.id)
    if st.state == "pickup" then
      -- (a giver, or the item or object that starts it)
      local wp = RG.PrepPickupWp(d)
      if wp then return st, wp end
    end
    if (st.state == "ready" or st.state == "have") and not st.target and d and d.e then return st, { d.e[1], d.e[2], d.e[3], d.e[4] } end
  end
end
DP.nextStep = nextStep

-- The trip before the run, in pickup order: a stop for each zone with something to pick up or hand in, a line a quest.
-- { { zone, quests = { { name, id, who, handIn, opens, target, wp, zone } }, done = { quests of it you have }, wp }, ... },
-- { notes }, { quests you have whose giver is in none of those zones }
function DP.readyCheck(plan)
  local stops, byZone, seen, notes, mine = {}, {}, {}, {}, {}
  local inside, after, later, skipped = {}, {}, {}, 0
  for _, t in ipairs(plan.quests) do
    if t.state == "skipped" then skipped = skipped + 1
    elseif t.state == "inside" then inside[#inside + 1] = t.name
    elseif t.state == "after" then after[#after + 1] = t.name
    elseif t.state == "have" then
      local d = qd(t.id)
      mine[#mine + 1] = { name = t.name, id = t.id, target = t.id, who = d and d.s and d.s[4] or nil, zone = d and d.s and spotZone(d.s) or nil }
    else
      local st, wp = nextStep(t)
      if st and not seen[st.id] then
        seen[st.id] = true
        local zone = spotZone(wp) or "Elsewhere"
        local stop = byZone[zone]
        if not stop then stop = { zone = zone, quests = {}, done = {}, wp = wp }; byZone[zone] = stop; stops[#stops + 1] = stop end
        stop.quests[#stop.quests + 1] = { name = st.name, id = st.id, who = wp[4], handIn = st.state ~= "pickup", opens = st.id ~= t.id and t.name or nil, target = t.id, wp = wp, zone = zone }
      elseif not st then later[#later + 1] = t.name .. (t.why and (" (" .. t.why .. ")") or "") end
    end
  end
  local others = {}
  for _, q in ipairs(mine) do
    local stop = q.zone and byZone[q.zone]
    if stop then stop.done[#stop.done + 1] = q else others[#others + 1] = q end
  end
  if #inside > 0 then notes[#notes + 1] = { text = "Starts in the run: " .. table.concat(inside, ", ") .. "." } end
  if #after > 0 then notes[#notes + 1] = { text = "After the run: " .. table.concat(after, ", ") .. "." } end
  if #later > 0 then notes[#notes + 1] = { text = "Later: " .. table.concat(later, ", ") .. "." } end
  if skipped > 0 then notes[#notes + 1] = { text = skipped .. " skipped (the Quests tab brings them back)." } end
  return stops, notes, others
end
-- the line you're on: the one you clicked while it's still to do, else the first
local function pickedStep(stops, id)
  local first
  for _, stop in ipairs(stops) do
    for _, q in ipairs(stop.quests) do
      first = first or q
      if q.id == id then return q end
    end
  end
  return first
end
DP.pickedStep = pickedStep
local function stepWords(q)
  if q.handIn then return "Hand in to " .. tostring(q.who) end
  local how = RG.PrepStartHow(qd(q.id))
  local from = tostring(q.who)
  if how then from = (how.loot and ("Loot it from " .. how.who)) or (how.object and ("Click " .. how.item)) or from end
  return from .. (q.opens and ("  \194\183  opens " .. q.opens) or "")
end
local function stepTip(q)
  local how = not q.handIn and RG.PrepStartHow(qd(q.id))
  local what = q.handIn and " to hand it in." or (how and (".\n" .. how.text)) or " to pick it up."
  return "Click: the arrow to " .. tostring(q.who) .. what .. "\nThe arrow moves to the next one when you have."
end

-- the arrow to a line of the checklist, remembered so it can move on when you've done it
local function goStep(dungeon, q)
  if not q then return end
  go(q.wp)
  RG.db.dpArrow = { name = dungeon, id = q.id, handIn = q.handIn, zone = q.zone, wp = q.wp }
end
DP.goStep = goStep
-- a quest was taken or handed in: if the arrow was still on that line's spot, on to the next line (the same zone's first)
local function moveOn(a, ours)
  if RG.db.dpArrow ~= a then return end
  if RG.PrepForget then RG.PrepForget() end
  local stops = DP.readyCheck(RG.PrepPlan(a.name))
  local near, first
  for _, stop in ipairs(stops) do
    for _, q in ipairs(stop.quests) do
      if q.id == a.id and q.handIn == a.handIn then return end   -- (still to do: it was another quest)
      first = first or q
      if stop.zone == a.zone then near = near or q end
    end
  end
  RG.db.dpArrow = nil
  local nx = near or first
  if ours and nx then
    goStep(a.name, nx)
    RG.Notify("Next for " .. a.name .. ": " .. (nx.handIn and "hand in " or "") .. nx.name .. " (" .. tostring(nx.who) .. ")")
  elseif ours then
    RG.Notify("That's everything to pick up for " .. a.name .. " for now")
  end
  if DP.isOpen() then RG.RefreshUI() end
end
do
  local ev = CreateFrame("Frame")
  for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN" }) do pcall(ev.RegisterEvent, ev, e) end
  ev:SetScript("OnEvent", function()
    local a = RG.db and RG.db.dpArrow
    if not a then return end
    -- (asked now, before the route moves the arrow on for this same quest)
    local ours = RG.ArrowTarget and RG.ArrowTarget(a.wp) or false
    C_Timer.After(0.8, function() moveOn(a, ours) end)
  end)
end

-- the card rewards waiting in a level 60 dungeon (ArcadeDungeonWeek.lua): the week's featured one says so above the
-- checklist, and each has its mastery and final boss under it
local function rewardWeek(name)
  local DW = RG.DungeonWeek
  if not (DW and DW.BY[name] and (UnitLevel("player") or 1) >= 60) then return nil end
  return DW, DW.status()
end
local function rewardLine(n, DW, icon, title, sub)
  return DP.line(n, { icon = icon, title = title, sub = sub, key = "reward",
    fn = function() DW.open() end, tip = "Click: all the dungeon rewards (Cards > Today)" })
end
local function featuredRow(n, name)
  local DW, s = rewardWeek(name)
  if not (s and s.featured.name == name) then return n end
  return rewardLine(n, DW, "Interface\\Icons\\INV_Misc_Coin_01", "Dungeon of the week",
    s.featuredDone and "Done this week" or ("First clear: " .. DW.short(DW.PAY.featured)))
end
local function rewardRows(n, name)
  local DW, s = rewardWeek(name)
  if not s then return n end
  n = DP.group(n, "Card rewards", "")
  return rewardLine(n, DW, "Interface\\Icons\\INV_Misc_Ticket_Tarot_Stack_01", "Mastery and final boss", DW.lineFor(name))
end

-- "8/8 quests completed", as the dungeon's card says it (DungeonDone.lua); a dungeon with no quests for you says that
local function questCount(name, plan)
  local st = RG.DungeonStanding and RG.DungeonStanding(name, plan)
  if not st or st.total == 0 then return "No quests here for you", st end
  return st.done .. "/" .. st.total .. " quests completed", st
end

local function renderOverview(n)
  local d = DP.state()
  local plan = RG.PrepPlan(d.name)
  local stops, notes, others = DP.readyCheck(plan)
  local picked = pickedStep(stops, d.step)
  n = featuredRow(n, d.name)
  n = DP.header(n, "Before you go")
  local green = { 0.56, 0.9, 0.6 }
  -- the key it asks for, whether you have it, and the way to it (Journey > Keys)
  local locked
  for _, k in ipairs(RG.KeysFor and RG.KeysFor(d.name) or {}) do
    local ks = RG.KeyState(k.id)
    local enter = k.need == "enter"
    if enter and not ks.have then locked = k end
    local kid = k.id
    if RG.RequestItem then RG.RequestItem(k.item) end
    n = DP.line(n, { icon = itemIcon(k.item), iconDim = not ks.have, title = k.name,
      sub = ks.have and "You have it" or ((enter and "One in the group needs it to get in" or ("Opens " .. k.opens)) .. "  \194\183  " .. ks.words),
      subColor = ks.have and green or nil, right = ks.have and "" or ks.short, key = "key",
      fn = function() RG.ShowKey(kid) end,
      tip = k.name .. "\nOpens " .. k.opens .. ".\n\n" .. GOLD .. "Click:|r how to get it" })
  end
  -- what to carry in for its quests (RG.DUNGEON_NOTES): a line an item, ticked when you have enough
  for _, sh in ipairs(RG.PrepShopping and RG.PrepShopping(plan) or {}) do
    local qid = sh.quest.id
    n = DP.group(n, "Bring for " .. sh.quest.name, sh.got .. " of " .. #sh.items, sh.got == #sh.items and green or nil)
    for _, b in ipairs(sh.items) do
      if RG.RequestItem then RG.RequestItem(b.id) end
      n = DP.line(n, { icon = itemIcon(b.id), iconDim = not b.done, title = b.count .. "  " .. b.name, sub = b.where,
        subColor = b.done and green or nil, right = b.have .. " / " .. b.count, key = "bring",
        fn = function() d.quest = qid; DP.setTab("quests") end,
        tip = b.name .. "\n" .. b.where .. ".\n\n" .. GOLD .. "Click:|r read " .. sh.quest.name })
    end
  end
  if plan.total == 0 then
    -- (the count, as on its card: it said "No quests left to collect"; the user's ask of 2026-12-05)
    local words, st = questCount(d.name, plan)
    n = DP.words(n, words .. "." .. ((st and st.complete) and " Nothing is left for you here." or (locked and "" or " You're ready to run it.")), T().text)
  elseif #stops == 0 then
    n = DP.words(n, "Nothing to pick up or hand in right now.", T().text)
  end
  local function doneLine(q)
    local id = q.id
    n = DP.line(n, { tick = true, title = q.name, titleColor = T().dim, sub = "In your log" .. (q.who and ("  \194\183  from " .. q.who) or ""),
      key = "done", fn = function() d.quest = id; DP.setTab("quests") end, tip = "In your log. Click: read it on the Quests tab." })
  end
  for i, stop in ipairs(stops) do
    local total = #stop.quests + #stop.done
    n = DP.group(n, i .. "  \194\183  " .. stop.zone, #stop.done .. " of " .. total .. " in your log", #stop.done > 0 and green or nil)
    for _, q in ipairs(stop.quests) do
      local on = q == picked
      n = DP.line(n, { tick = false, title = q.name, sub = stepWords(q), picked = on, key = "stop",
        right = on and "arrow" or nil, rightColor = T().title,
        fn = function() d.step = q.id; goStep(d.name, q); RG.RefreshUI() end,
        tip = stepTip(q) })
    end
    for _, q in ipairs(stop.done) do doneLine(q) end
  end
  if #others > 0 then
    n = DP.group(n, "In your log", #others .. (#others == 1 and " quest" or " quests"), green)
    for _, q in ipairs(others) do doneLine(q) end
  end
  for _, note in ipairs(notes) do n = DP.words(n, note.text) end
  n = rewardRows(n, d.name)
  return n
end

local function renderQuests(n)
  local d = DP.state()
  local plan = RG.PrepPlan(d.name)
  S().dqCur, S().dqPlan = d.name, plan
  local picked
  for _, t in ipairs(plan.quests) do if t.id == d.quest then picked = t end end
  if not picked then
    for _, t in ipairs(plan.quests) do if not picked and t.state ~= "skipped" then picked = t end end
    picked = picked or plan.quests[1]
    d.quest = picked and picked.id
  end
  -- (every quest skipped, or only gotten once inside: "ready, 0 quests in your log" would read as a mistake)
  n = DP.header(n, (plan.total == 0 or plan.can == 0) and (questCount(d.name, plan)) or RG.PrepSummary(plan))
  for _, t in ipairs(plan.quests) do
    local tid = t.id
    n = DP.line(n, { icon = QICON[t.state] or "Interface\\GossipFrame\\AvailableQuestIcon",
      iconDim = t.state ~= "pickup" and t.state ~= "ready" and t.state ~= "have",
      title = t.name, sub = stateWords(t), subColor = STATE_COLOR[t.state], right = t.level and tostring(t.level) or "",
      picked = t == picked, key = tid,
      fn = function() d.quest = tid; DP.resetPane(); RG.RefreshUI() end,
      rightFn = function() RG.PrepSkipMenu(t) end,
      tip = t.name .. "\n" .. stateWords(t) .. ".\n\n" .. GOLD .. "Click:|r read it  \194\183  " .. GOLD .. "Right-click:|r " .. (t.state == "skipped" and "bring it back" or "skip it and its chain") })
  end
  return n
end

local function bestForYou(name)
  local out, seen = {}, {}
  local function add(id, itemName, quality, note, at)
    if seen[id] then return end
    local plus = DP.upgrade(id)
    if plus then
      local later = DP.laterLevel(id)
      seen[id] = true
      out[#out + 1] = { id = id, name = itemName, quality = quality, note = note .. (later and ("  \194\183  needs level " .. later) or ""), plus = plus, later = later, at = at }
    end
  end
  for i, boss in ipairs(RG.DungeonBosses and RG.DungeonBosses(name) or {}) do
    for _, it in ipairs(boss.loot or {}) do add(it[1], it[2], it[3], boss.n .. (it[4] and ("  \194\183  " .. it[4] .. "%") or ""), { boss = i }) end
  end
  for _, it in ipairs(RG.DungeonOtherDrops and RG.DungeonOtherDrops(name) or {}) do add(it[1], it[2], it[3], it[5] or "Drops inside") end
  local plan = RG.PrepPlan(name)
  for _, t in ipairs(plan.quests) do
    for _, it in ipairs(RG.DungeonRewards and RG.DungeonRewards(t.id) or {}) do add(it[1], it[2], it[3], "Quest: " .. t.name, { quest = t.id }) end
  end
  -- what you can put on now comes before what waits for a level
  table.sort(out, function(a, b)
    if (a.later == nil) ~= (b.later == nil) then return a.later == nil end
    if a.plus ~= b.plus then return a.plus > b.plus end
    return a.id < b.id
  end)
  return out
end
DP.bestForYou = bestForYou
-- How many of your equipment slots something here is clearly better for, with what you could put on now: by a twentieth
-- of what you wear there at least. (Counting every item that scores a point more makes every dungeon look the same.)
function DP.slotsToImprove(name, best)
  local seen, n = {}, 0
  for _, e in ipairs(best or bestForYou(name)) do
    local f = not e.later and DP.itemFacts(e.id)
    if f then
      local ok, delta, slot, _, old = pcall(RG.Compare, f.link)
      if ok and delta and slot and not seen[slot] and delta >= max(5, 0.05 * (old or 0)) then seen[slot] = true; n = n + 1 end
    end
  end
  return n
end

local function paneOverview(frame)
  local d = DP.state()
  P.begin(frame)
  local best = bestForYou(d.name)
  P.text("BEST FOR YOU HERE", { size = 12.5, head = true, color = T().title })
  local top = {}
  for i = 1, min(5, #best) do top[i] = best[i] end
  if #top == 0 then P.text("Nothing here beats what you wear.", { color = T().dim })
  else P.items(top, 1) end
  local bosses = RG.DungeonBosses and RG.DungeonBosses(d.name) or {}
  if #bosses > 0 then
    P.space(6)
    P.text(#bosses .. (#bosses == 1 and " BOSS" or " BOSSES"), { size = 12.5, head = true, color = T().title })
    local faces = {}
    for i, boss in ipairs(bosses) do
      faces[i] = { display = RG.DungeonBossDisplay(boss), name = boss.n, tip = boss.n .. (boss.l and ("  \194\183  level " .. boss.l) or "") .. (boss.r and "  \194\183  rare" or ""),
        fn = function() d.boss = i; DP.setTab("bosses") end }
    end
    P.faces(faces)
  end
  P.finish()
end

local function paneQuest(frame)
  local d = DP.state()
  local plan = RG.PrepPlan(d.name)
  local t
  for _, q in ipairs(plan.quests) do if q.id == d.quest then t = q end end
  P.begin(frame)
  if not t then P.text("Nothing to read: no quests left here.", { color = T().dim }); P.finish(); return end
  local q = qd(t.id)
  P.text(t.name, { size = 17, head = true, color = T().title, gap = 2 })
  -- (the level it needs, only while you're under it and the state doesn't already say so)
  local short = q and q.r and t.state ~= "level" and (UnitLevel("player") or 1) < q.r
  P.text("Level " .. tostring(t.level or "?") .. "  \194\183  " .. stateWords(t) .. (short and ("  \194\183  needs level " .. q.r) or ""), { size = 11.5, color = T().dim })
  local obj = objective(t.id)
  if obj then P.label("Objective"); P.text(obj, { size = 12 }) end
  -- (hand-kept rules: the tracker reads the same, DungeonPrep.lua's RG.DUNGEON_NOTES)
  local note = RG.PrepNote and RG.PrepNote(t.id)
  if note and note.how then
    P.label("How it works")
    for i, h in ipairs(note.how) do P.text(i .. ".  " .. h, { size = 12 }) end
  end
  local bring = RG.PrepBring and RG.PrepBring(t.id) or {}
  if #bring > 0 then
    P.label("Bring with you")
    for _, b in ipairs(bring) do
      P.line((b.done and GREEN or "") .. b.count .. "  " .. b.name .. (b.done and "|r" or "") .. GREY .. "  \194\183  " .. b.where .. "|r",
        b.have .. " / " .. b.count)
    end
  end
  -- (no giver: the item or object that starts it, and the way there when it can be gone and got)
  local how = RG.PrepStartHow(q)
  if how then
    P.label("Starts")
    local wp = RG.PrepPickupWp(q)
    if wp then
      P.line(place({ wp[1], wp[2], wp[3], how.who }), "arrow", function() go(wp) end, "Click: the arrow to " .. tostring(how.who) .. ".")
    end
    P.text(how.text, { size = 12 })
  end
  for _, e in ipairs({ { "Starts", q and q.s }, { "Hand in", q and q.e } }) do
    local p = e[2]
    if p then
      P.label(e[1])
      local wp = { p[1], p[2], p[3], p[4] }
      P.line(place(p), "arrow", function() go(wp) end, "Click: the arrow to " .. tostring(p[4]) .. ".")
    end
  end
  if #t.chain > 1 then
    P.label("The chain")
    local same, part = {}, {}
    for _, st in ipairs(t.chain) do same[st.name] = (same[st.name] or 0) + 1 end
    local lit = false
    for i, st in ipairs(t.chain) do
      local sd = qd(st.id)
      local name = st.name
      if same[name] > 1 then part[name] = (part[name] or 0) + 1; name = name .. " (" .. part[st.name] .. " of " .. same[st.name] .. ")" end
      if sd and sd.s and sd.s[4] and sd.s[4] ~= "" and same[st.name] > 1 then name = name .. GREY .. "  " .. sd.s[4] .. "|r" end
      local act = (st.state == "pickup" or st.state == "ready" or st.state == "have") and not lit
      if act then lit = true end
      -- (numbered on from the quests of the chain already done, like the tracker: they aren't listed)
      P.line((act and GOLD or (st.state == "skipped" and GREY or "")) .. ((t.done or 0) + i) .. ".  " .. name .. (act and "|r" or ""),
        plain(RG.PrepStateText(st)), function() RG.PrepSkipMenu(t, st) end, "Click: skip it and the rest of its chain, or bring it back.")
    end
  end
  local rewards = RG.DungeonRewards and RG.DungeonRewards(t.id) or {}
  if #rewards > 0 then
    local choose = 0
    for _, it in ipairs(rewards) do if it[4] then choose = choose + 1 end end
    P.label(choose > 1 and "Choose one" or "Reward")
    local list = {}
    for i, it in ipairs(rewards) do list[i] = { id = it[1], name = it[2], quality = it[3], note = DP.itemType(it[1]), plus = DP.upgrade(it[1]) } end
    P.items(list, 2)
  end
  P.finish()
end

-- ---------------------------------------------------------------------------
-- What UI.lua calls
-- ---------------------------------------------------------------------------
--- the list's rows (UI.lua's renderDungeons)
function DP.render()
  local d = DP.state()
  -- (each dungeon's plan is kept until the guide's state moves, RG.PrepPlan: a skip or another dungeon picked forgets
  -- them, a redraw doesn't)
  local tabs, ok = DP.tabs(d.name), false
  for _, t in ipairs(tabs) do if t[1] == d.tab then ok = true end end
  if not ok then d.tab = "over" end
  if d.tab == "quests" then return renderQuests(0) end
  if d.tab == "bosses" and RG.DungeonLootList then return RG.DungeonLootList(0) end
  if d.tab == "map" and RG.DungeonMapList then return RG.DungeonMapList(0) end
  return renderOverview(0)
end
--- the header and the pane, drawn once the list is
function DP.after(frame)
  local d = DP.state()
  drawHeader(frame)
  if d.tab == "quests" then paneQuest(frame)
  elseif d.tab == "bosses" and RG.DungeonLootPane then RG.DungeonLootPane(frame)
  elseif d.tab == "map" and RG.DungeonMapPane then RG.DungeonMapPane(frame)
  else paneOverview(frame) end
end
function DP.hide(frame)
  if frame.dhead then frame.dhead:Hide() end
  if frame.dpane then frame.dpane:Hide() end
end
--- the buttons at the foot (nil: none on this tab)
function DP.actions()
  local d = DP.state()
  if not d then return nil end
  if d.tab ~= "over" and d.tab ~= "quests" then return nil end
  local plan = RG.PrepPlan(d.name)
  local t
  if d.tab == "quests" then for _, q in ipairs(plan.quests) do if q.id == d.quest then t = q end end end
  local st, wp, line
  if t then st, wp = nextStep(t)
  elseif d.tab == "over" then
    line = pickedStep((DP.readyCheck(plan)), d.step)
    if line then wp, st = line.wp, line end
  end
  local out = {
    { "Point the arrow", function() if line then goStep(d.name, line) else go(wp) end end, wp and ("To " .. tostring(wp[4]) .. (st and (" for " .. st.name) or "") .. ".") or "Nothing to pick up or hand in before the run.", off = not wp },
  }
  -- (the button says which way a click goes: on to this dungeon, or back to your route)
  if RG.TrackerView() == "dungeon" and RG.PrepDungeon() == d.name then
    out[#out + 1] = { "Stop following", function() RG.SetTrackerView(RG.RouteMode()); RG.RefreshUI() end, "The tracker is on " .. d.name .. ". Click: back to your route." }
  else
    out[#out + 1] = { "Follow on the tracker", function() prepare(d.name); RG.SetTrackerView("dungeon"); RG.RefreshUI() end, "The tracker takes you through every quest of " .. d.name .. " in order." }
  end
  local share = {}
  if d.tab == "quests" then if t and t.state == "have" then share[1] = t.id end
  else for _, q in ipairs(plan.quests) do if q.state == "have" then share[#share + 1] = q.id end end end
  local grouped = IsInGroup and IsInGroup()
  out[#out + 1] = { "Share with party", function() for _, id in ipairs(share) do RG.ShareQuest(id) end end,
    (#share == 0 and "None of these quests is in your log yet.") or (not grouped and "You're not in a group.") or "Share the quests you have with your party.",
    off = #share == 0 or not grouped }
  if t then out[#out + 1] = { t.state == "skipped" and "Bring it back" or "Skip it", function() RG.PrepSkipMenu(t) end, "Skip this quest and its chain, or bring it back." } end
  return out
end
