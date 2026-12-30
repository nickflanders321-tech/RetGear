local _, RG = ...
-- A dungeon's own page (Journey > Dungeons, a click on its card). The window's strip under the top bar has the way
-- back, the dungeon's name (a click: the list of them all, < and > step through them), its tabs and the way to its
-- entrance (RG.UIStrips.dungeons). The list on the left is the page's usual rows; what you pick there is read in the
-- pane on the right (under the list in a narrow window), with its buttons under its name. UI.lua calls in here to lay
-- the page out, fill the list and draw the pane. (It had a header of its own with a picture, tabs in boxes and a row
-- of buttons at the foot: the review of 2026-12-09 gave it the window's own parts.)
--   Overview  the place: its picture, levels, group, key, the way there, its bosses; beside them where you stand with it,
--             its quests in a line and the best it has for you (D1 of the page mockup, the user's pick of 2026-12-23:
--             the quest checklist that stood here is the Quests tab's)
--   Quests    each quest with its chain and rewards (DungeonPrep.lua plans them), before the run and inside
--   Bosses, Map: DungeonLoot.lua

local DP = {}
RG.DungeonPage = DP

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

-- the tabs this dungeon has: Bosses and the Map only when there's something to show on them. (Quests had a count, of
-- the quests to pick up before the run: it said 0/4 over a list of 5, with one that starts inside. The count is the
-- list's own now: the user's call, 2026-12-23.)
function DP.tabs(name)
  local out = { { "over", "Overview" } }
  if RG.DungeonBosses and #(RG.DungeonBosses(name) or {}) > 0 then out[#out + 1] = { "bosses", "Bosses" } end
  out[#out + 1] = { "quests", "Quests" }
  if RG.DungeonMap and RG.DungeonMap(name) then out[#out + 1] = { "map", "Map" } end
  return out
end

-- ---------------------------------------------------------------------------
-- Layout: where the list and the pane stand
-- ---------------------------------------------------------------------------
local SPLIT = {   -- each tab: how wide the list is, or how wide the pane is
  over = { pane = 360 }, bosses = { list = 260 }, quests = { pane = 330 }, map = { pane = 230 },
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
  -- (lines touch, a hairline between them, as every list's rows do: as custom rows they stood 12 apart)
  r.kind = "dline"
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
  if c.stripe then c.stripe:Hide(); c.r2:Hide(); c.barBg:Hide(); c.barFg:Hide() end   -- (DP.questCard's)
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
  if e.right2 then rw = max(rw, sz(58)) + 10 end   -- (a quest card's level stands under its state)
  local tw = max(40, W - lead - rw - 12)
  face(c.t, sz(13)); c.t:SetText(e.title or ""); c.t:SetWidth(tw); c.t:SetJustifyH("LEFT"); c.t:SetWordWrap(true)
  local tc = e.titleColor or th.text; c.t:SetTextColor(tc[1], tc[2], tc[3], 1)
  face(c.s, sz(11)); c.s:SetText(e.sub or ""); c.s:SetWidth(tw); c.s:SetJustifyH("LEFT"); c.s:SetWordWrap(true)
  local sc = e.subColor or th.dim; c.s:SetTextColor(sc[1], sc[2], sc[3], 1)
  local h1, h2 = ceilH(c.t, tw), (e.sub and e.sub ~= "") and ceilH(c.s, tw) or 0
  local h = max(s + 10, h1 + h2 + (h2 > 0 and 3 or 0) + (e.tick ~= nil and 9 or 14))
  local top = floor((h - (h1 + h2 + (h2 > 0 and 3 or 0))) / 2)
  c.lead = lead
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
--- A small heading over a group of lines: words on the left, something short on the right (fn: the heading opens
--- something, as "All bosses and loot", its words in gold)
function DP.group(n, text, right, rightColor, fn, tip)
  local c, r; c, r, n = DP.custom(n, "dgroup")
  local th = T()
  if not c.t then
    c.t = c:CreateFontString(nil, "OVERLAY"); c.r = c:CreateFontString(nil, "OVERLAY")
    c.rule = c:CreateTexture(nil, "ARTWORK")
    c:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
    c:SetScript("OnEnter", tipOn); c:SetScript("OnLeave", tipOff)
  end
  if fn and not rightColor then rightColor = th.title end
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
  c.fn, c.tip = fn, tip
  r:Show()
  return n
end
--- A heading inside a group, a rule after it: "Before the run · 4"
function DP.subhead(n, text)
  local c, r; c, r, n = DP.custom(n, "dsubhead")
  r.kind = "dsubhead"
  if not c.t then c.t = c:CreateFontString(nil, "OVERLAY"); c.rule = c:CreateTexture(nil, "ARTWORK"); c.rule:SetHeight(1) end
  c:SetBackdrop(nil)
  local W = kit().width()
  local th = T()
  face(c.t, sz(12.5), true); c.t:SetWidth(0); c.t:SetText(text); c.t:SetJustifyH("LEFT"); c.t:SetWordWrap(false)
  c.t:SetTextColor(th.title[1], th.title[2], th.title[3], 1); c.t:ClearAllPoints(); c.t:SetPoint("BOTTOMLEFT", 2, 5)
  local tw = min(W - 8, math.ceil(c.t:GetStringWidth() or 60))
  c.rule:SetColorTexture(th.line[1], th.line[2], th.line[3], 1); c.rule:ClearAllPoints()
  c.rule:SetPoint("BOTTOMLEFT", tw + 14, 11); c.rule:SetPoint("BOTTOMRIGHT", 0, 11); c.rule:SetShown(tw + 30 < W)
  r.h = sz(12.5) + 20
  c.fn, c.tip = nil, nil
  r:Show()
  return n
end
--- A bar across the list, in up to two parts: done (gold) and in your log (green), of a total
function DP.progress(n, done, more, total)
  local c, r; c, r, n = DP.custom(n, "dprogress")
  r.kind = "dprogress"
  c:SetBackdrop(nil); c.fn, c.tip = nil, nil
  if not c.bg then
    c.bg = c:CreateTexture(nil, "BACKGROUND"); c.a = c:CreateTexture(nil, "ARTWORK"); c.b = c:CreateTexture(nil, "ARTWORK")
    c.bg:SetPoint("TOPLEFT", 0, 0); c.bg:SetPoint("TOPRIGHT", 0, 0); c.bg:SetHeight(4)
  end
  local th, W = T(), kit().width()
  c.bg:SetColorTexture(th.line[1], th.line[2], th.line[3], 1)
  total = max(1, total)
  local w1 = floor(W * min(1, done / total)); local w2 = min(W - w1, floor(W * more / total))
  c.a:SetColorTexture(th.gold[1], th.gold[2], th.gold[3], 1); c.b:SetColorTexture(0.45, 0.72, 0.48, 1)
  c.a:ClearAllPoints(); c.a:SetPoint("TOPLEFT", 0, 0); c.a:SetSize(max(1, w1), 4); c.a:SetShown(w1 > 0)
  c.b:ClearAllPoints(); c.b:SetPoint("TOPLEFT", w1, 0); c.b:SetSize(max(1, w2), 4); c.b:SetShown(w2 > 0)
  r.h = 6
  r:Show()
  return n
end
--- A quest as a card: a stripe in its state's colour, its name with what to do next under it, its state and level at the
--- right. e: as DP.line's, with stripe (colour), right2 (under right) and bar = { have, of } along the foot
function DP.questCard(n, e)
  local r; r, n = rowAt(n)
  -- (a state said in a whole sentence goes under the name: at the right it squeezed the name into three lines)
  if e.right and #plain(e.right) > 34 then e.sub, e.right = e.right .. (e.sub and ("\n" .. e.sub) or ""), nil end
  local c = drawLine(r, e)
  local th = T()
  r.kind = "dquest"
  if not c.stripe then
    c.stripe = c:CreateTexture(nil, "ARTWORK"); c.stripe:SetWidth(3)
    c.stripe:SetPoint("TOPLEFT", 1, -1); c.stripe:SetPoint("BOTTOMLEFT", 1, 1)
    c.r2 = c:CreateFontString(nil, "OVERLAY")
    c.barBg = c:CreateTexture(nil, "ARTWORK", nil, 1); c.barFg = c:CreateTexture(nil, "ARTWORK", nil, 2)
  end
  local bg = e.picked and th.pick or th.panel
  box(c, { bg[1], bg[2], bg[3], e.picked and 1 or 0.6 }, e.picked and th.gold or th.boxEdge)
  c.hair:Hide()
  local sc = e.stripe or th.edge
  c.stripe:SetColorTexture(sc[1], sc[2], sc[3], 1); c.stripe:Show()
  local two = e.right2 and e.right2 ~= ""
  face(c.r2, sz(11)); c.r2:SetText(e.right2 or ""); c.r2:SetTextColor(th.dim[1], th.dim[2], th.dim[3], 1); c.r2:SetShown(two and true or false)
  if two then
    local state = e.right and e.right ~= ""
    c.r:ClearAllPoints(); c.r:SetPoint("BOTTOMRIGHT", c, "RIGHT", -10, 1)
    c.r2:ClearAllPoints(); c.r2:SetPoint(state and "TOPRIGHT" or "RIGHT", c, "RIGHT", -10, state and -2 or 0)
    r.h = max(r.h, sz(11) * 2 + 18)
  end
  if not c.s:IsShown() then   -- (a name alone: in the middle of the card)
    c.t:ClearAllPoints(); c.t:SetPoint("LEFT", c, "LEFT", c.lead, 0)
  end
  c.barBg:SetShown(e.bar and true or false); c.barFg:SetShown(e.bar and e.bar[1] > 0 or false)
  if e.bar then
    local w = kit().width() - 5
    c.barBg:SetColorTexture(th.line[1], th.line[2], th.line[3], 1); c.barFg:SetColorTexture(th.gold[1], th.gold[2], th.gold[3], 1)
    c.barBg:ClearAllPoints(); c.barBg:SetPoint("BOTTOMLEFT", 4, 1); c.barBg:SetSize(w, 3)
    c.barFg:ClearAllPoints(); c.barFg:SetPoint("BOTTOMLEFT", 4, 1); c.barFg:SetSize(max(1, floor(w * min(1, e.bar[1] / max(1, e.bar[2])))), 3)
    r.h = r.h + 3
  end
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
--- A gap between blocks of the list
function DP.gap(n, h)
  local c, r; c, r, n = DP.custom(n, "dgap")
  c:SetBackdrop(nil); c.fn, c.tip = nil, nil
  r.h = h or 8
  r:Show()
  return n
end

-- A place's picture across the list, its name and a line on it (a dungeon's or a raid's Overview: the card game's
-- painting or its loading screen, RG.PlaceArt's values)
function DP.banner(n, art, title, sub)
  local c, r; c, r, n = DP.custom(n, "dbanner")
  c:SetBackdrop(nil); c.fn, c.tip = nil, nil
  local th = T()
  local b = c.bnr
  if not b then
    b = CreateFrame("Frame", nil, c, "BackdropTemplate"); c.bnr = b
    b.art = b:CreateTexture(nil, "ARTWORK", nil, 0); b.fade = b:CreateTexture(nil, "ARTWORK", nil, 1)
    b.st = b:CreateTexture(nil, "ARTWORK", nil, 2); b.st:SetPoint("TOPLEFT", 1, -1); b.st:SetPoint("TOPRIGHT", -1, -1)
    b.sb = b:CreateTexture(nil, "ARTWORK", nil, 2); b.sb:SetPoint("BOTTOMLEFT", 1, 1); b.sb:SetPoint("BOTTOMRIGHT", -1, 1)
    b.title = b:CreateFontString(nil, "OVERLAY"); b.sub = b:CreateFontString(nil, "OVERLAY")
    b.title:SetJustifyH("LEFT"); b.sub:SetJustifyH("LEFT")
  end
  local W, h = kit().width(), sz(124)
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0); b:SetSize(W, h)
  box(b, th.box, th.edge)
  local pictured = RG.DrawCardArt and RG.DrawCardArt(b.art, b.fade, art, W - 2, h - 2, th.box) or false
  if RG.CardShade then RG.CardShade(b.st, b.sb, h - 2, pictured and true or false) end
  face(b.sub, sz(12.5)); b.sub:SetText(sub or ""); b.sub:SetWidth(W - 28); b.sub:SetWordWrap(false)
  b.sub:SetTextColor(th.subT[1], th.subT[2], th.subT[3], 1)
  b.sub:ClearAllPoints(); b.sub:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 14, 11)
  local ts = sz(26)
  face(b.title, ts, true); b.title:SetWidth(0); b.title:SetText(title or ""); b.title:SetWordWrap(false)
  while ts > 14 and (b.title:GetStringWidth() or 0) > W - 28 do ts = ts - 1; face(b.title, ts, true) end
  b.title:SetWidth(W - 28); b.title:SetTextColor(th.ink[1], th.ink[2], th.ink[3], 1)
  b.title:ClearAllPoints(); b.title:SetPoint("BOTTOMLEFT", b.sub, "TOPLEFT", 0, 3)
  b:Show()
  r.h = h + 14
  r:Show()
  return n
end

-- Numbers in boxes across the list, up to `cols` a row: { { label, value, color, tip, fn }, ... }
function DP.tiles(n, tiles, cols)
  local c, r; c, r, n = DP.custom(n, "dtiles")
  c:SetBackdrop(nil); c.fn, c.tip = nil, nil
  local th = T()
  c.tl = c.tl or {}
  local W, gap, pad = kit().width(), 8, 10
  cols = max(1, min(cols or 3, #tiles))
  while cols > 1 and (W - (cols - 1) * gap) / cols < sz(118) do cols = cols - 1 end
  local tw = floor((W - (cols - 1) * gap) / cols)
  local thH = sz(11) + sz(19) + 2 * pad + 6
  for i, d in ipairs(tiles) do
    local b = c.tl[i]
    if not b then
      b = CreateFrame("Button", nil, c, "BackdropTemplate")
      b.k = b:CreateFontString(nil, "OVERLAY"); b.v = b:CreateFontString(nil, "OVERLAY")
      b.k:SetJustifyH("LEFT"); b.v:SetJustifyH("LEFT")
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 0.92, 0.65, 0.06)
      b.hl = hl
      b:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
      b:SetScript("OnEnter", tipOn); b:SetScript("OnLeave", tipOff)
      c.tl[i] = b
    end
    box(b, th.panel, th.boxEdge)
    face(b.k, sz(11)); b.k:SetText(d[1] or ""); b.k:SetWidth(tw - 2 * pad); b.k:SetWordWrap(false)
    b.k:SetTextColor(th.mute[1], th.mute[2], th.mute[3], 1)
    local vs = sz(19)
    face(b.v, vs, true); b.v:SetWidth(0); b.v:SetText(d[2] or ""); b.v:SetWordWrap(false)
    while vs > 10 and (b.v:GetStringWidth() or 0) > tw - 2 * pad do vs = vs - 1; face(b.v, vs, true) end
    b.v:SetWidth(tw - 2 * pad)
    local col = d[3] or th.ink
    b.v:SetTextColor(col[1], col[2], col[3], 1)
    b.k:ClearAllPoints(); b.k:SetPoint("TOPLEFT", b, "TOPLEFT", pad, -pad)
    b.v:ClearAllPoints(); b.v:SetPoint("TOPLEFT", b.k, "BOTTOMLEFT", 0, -4)
    b.tip, b.fn, b.label = d[4], d[5], d[1]
    b.hl:SetShown(d[5] and true or false)
    local cx, cy = (i - 1) % cols, floor((i - 1) / cols)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", cx * (tw + gap), -cy * (thH + gap)); b:SetSize(tw, thH)
    b:Show()
  end
  for i = #tiles + 1, #c.tl do c.tl[i]:Hide() end
  local rows = math.ceil(#tiles / cols)
  r.h = rows * thH + max(0, rows - 1) * gap + 16
  r:Show()
  return n
end

-- Boxes in a grid, a face (or an icon), a name and a line under it; a click opens it (an Overview's bosses):
-- { { display (a creature's), icon, title, sub, fn, tip, dim }, ... }
function DP.cards(n, list, key)
  local c, r; c, r, n = DP.custom(n, key or "dcards")
  c:SetBackdrop(nil); c.fn, c.tip = nil, nil
  local th = T()
  c.cards = c.cards or {}
  local W, gap = kit().width(), 8
  local cols = max(1, min(4, #list))
  while cols > 1 and (W - (cols - 1) * gap) / cols < sz(160) do cols = cols - 1 end
  cols = math.ceil(#list / math.ceil(#list / cols))   -- (rows as even as they go: four in three columns is two and two)
  local cw = floor((W - (cols - 1) * gap) / cols)
  local fs, pad = sz(38), 8
  local tw = cw - fs - 2 * pad - 10
  local rowTop, rowH = 0, 0
  for i, e in ipairs(list) do
    local b = c.cards[i]
    if not b then
      b = CreateFrame("Button", nil, c, "BackdropTemplate")
      b.p = DP.newPortrait(b)
      b.icon = b:CreateTexture(nil, "ARTWORK")
      b.t = b:CreateFontString(nil, "OVERLAY"); b.s = b:CreateFontString(nil, "OVERLAY")
      b.t:SetJustifyH("LEFT"); b.s:SetJustifyH("LEFT"); b.t:SetJustifyV("TOP"); b.s:SetJustifyV("TOP")
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 0.92, 0.65, 0.07)
      b:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
      b:SetScript("OnEnter", tipOn); b:SetScript("OnLeave", tipOff)
      c.cards[i] = b
    end
    local col = (i - 1) % cols
    if col == 0 and i > 1 then rowTop = rowTop + rowH + gap; rowH = 0 end
    box(b, th.panel, th.boxEdge)
    if e.icon then
      b.p:Hide(); b.icon:SetTexture(e.icon); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93); b.icon:SetSize(fs, fs)
      b.icon:ClearAllPoints(); b.icon:SetPoint("TOPLEFT", pad, -pad); b.icon:Show()
    else
      b.icon:Hide(); DP.setPortrait(b.p, e.display, fs); b.p:ClearAllPoints(); b.p:SetPoint("TOPLEFT", pad, -pad); b.p:Show()
      b.p:SetFrameLevel(b:GetFrameLevel())
    end
    b.p:SetAlpha(e.dim and 0.5 or 1)
    face(b.t, sz(12.5)); b.t:SetText(e.title or ""); b.t:SetWidth(tw); b.t:SetWordWrap(true)
    local tc = e.dim and th.mute or th.ink; b.t:SetTextColor(tc[1], tc[2], tc[3], 1)
    face(b.s, sz(11)); b.s:SetText(e.sub or ""); b.s:SetWidth(tw); b.s:SetWordWrap(true)
    b.s:SetTextColor(th.dim[1], th.dim[2], th.dim[3], 1)
    local h1 = ceilH(b.t, tw)
    local h2 = (e.sub and e.sub ~= "") and ceilH(b.s, tw) or 0
    local hText = h1 + (h2 > 0 and (h2 + 2) or 0)
    local h = max(fs, hText) + 2 * pad
    local ty = pad + floor((max(fs, hText) - hText) / 2)
    b.t:ClearAllPoints(); b.t:SetPoint("TOPLEFT", fs + pad + 10, -ty)
    b.s:ClearAllPoints(); b.s:SetPoint("TOPLEFT", b.t, "BOTTOMLEFT", 0, -2); b.s:SetShown(h2 > 0)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", col * (cw + gap), -rowTop)
    b:SetSize(cw, h)
    b.fn, b.tip, b.title, b.top = e.fn, e.tip, e.title, rowTop
    rowH = max(rowH, h)
    b:Show()
  end
  -- (the cards of a row as tall as its tallest)
  local tallest = {}
  for i = 1, #list do local b = c.cards[i]; tallest[b.top] = max(tallest[b.top] or 0, b:GetHeight() or 0) end
  for i = 1, #list do local b = c.cards[i]; b:SetHeight(tallest[b.top]) end
  for i = #list + 1, #c.cards do c.cards[i]:Hide() end
  r.h = (#list > 0 and (rowTop + rowH) or 0) + 14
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
  P.pane, P.y, P.w, P.x0, P.boxes = pane, 0, max(160, (DP.paneW or 300) - 34), 0, {}
  box(pane, T().box, T().boxEdge)
  pane:Show()
end
function P.finish() P.pane.body:SetSize(P.w + P.x0, max(10, P.y + 4)) end
function P.space(n) P.y = P.y + n end
--- No box round the pane: it holds boxes of its own (the Overview's)
function P.bare() P.pane:SetBackdrop(nil) end
--- A box round what's drawn until P.boxEnd: everything in it stands `pad` in from its edges
function P.boxBegin(pad)
  pad = pad or 14
  P.boxes[#P.boxes + 1] = { y = P.y, pad = pad }
  P.y = P.y + pad - 2
  P.x0, P.w = P.x0 + pad, P.w - 2 * pad
end
function P.boxEnd()
  local b = table.remove(P.boxes)
  if not b then return end
  P.x0, P.w = P.x0 - b.pad, P.w + 2 * b.pad
  P.y = P.y + b.pad - 8   -- (what's in it left its usual gap under it)
  local h = P.y - b.y
  local function tex(layer) return function(parent) return parent:CreateTexture(nil, layer) end end
  local bg = take(P.pane, "boxbg", tex("BACKGROUND"))
  bg:SetPoint("TOPLEFT", P.pane.body, "TOPLEFT", P.x0, -b.y); bg:SetSize(P.w, h)
  local th = T()
  bg:SetColorTexture(th.panel[1], th.panel[2], th.panel[3], 1)
  for i = 1, 4 do
    local e = take(P.pane, "boxedge", tex("BORDER"))
    e:SetColorTexture(th.boxEdge[1], th.boxEdge[2], th.boxEdge[3], 1)
    if i <= 2 then e:SetSize(P.w, 1); e:SetPoint("TOPLEFT", bg, i == 1 and "TOPLEFT" or "BOTTOMLEFT", 0, i == 1 and 0 or 1)
    else e:SetSize(1, h); e:SetPoint("TOPLEFT", bg, i == 3 and "TOPLEFT" or "TOPRIGHT", i == 3 and 0 or -1, 0) end
  end
  P.y = P.y + 14
end
--- A block of words. opt = { size, color, head, center, gap, x, width }
function P.text(text, opt)
  opt = opt or {}
  local f = take(P.pane, "text", newText)
  local x = opt.x or 0
  local w = opt.width or (P.w - x)
  face(f, sz(opt.size or 12), opt.head)
  f:SetText(text); f:SetWidth(w); f:SetWordWrap(true); f:SetJustifyH(opt.center and "CENTER" or "LEFT")
  local c = opt.color or T().text; f:SetTextColor(c[1], c[2], c[3], 1)
  f:SetPoint("TOPLEFT", P.pane.body, "TOPLEFT", x + P.x0, -P.y)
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
  b:SetSize(P.w, h); b:SetPoint("TOPLEFT", P.pane.body, "TOPLEFT", P.x0, -P.y)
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
  b:SetPoint("TOPLEFT", P.pane.body, "TOPLEFT", P.x0, -P.y)
  b.fn, b.tip = fn, tip
  P.y = P.y + sz(24) + 6
  return b
end
--- The page's buttons in a row that wraps, the main one first and filled: { { label, fn, tip, off = true }, ... }
--- (DP.actions' list), in the look of every panel's buttons
function P.actions(list)
  if not list or #list == 0 then return end
  local x, h, gap = 0, sz(26), 8
  for i, e in ipairs(list) do
    local b = take(P.pane, "act", function(parent)
      local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
      b.t = b:CreateFontString(nil, "OVERLAY"); b.t:SetPoint("CENTER", 0, 0)
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 1, 1, 0.07)
      b:SetScript("OnClick", function(self) if self.fn and not self.off then self.fn() end end)
      b:SetScript("OnEnter", tipOn); b:SetScript("OnLeave", tipOff)
      return b
    end)
    face(b.t, sz(12.5), true); b.t:SetText(RG.TitleCase and RG.TitleCase(e[1] or "") or (e[1] or ""))
    if i == 1 then box(b, { 0.847, 0.71, 0.416, 1 }, { 0.847, 0.71, 0.416, 1 }); b.t:SetTextColor(0.102, 0.078, 0.031, 1)
    else box(b, T().raised, T().edge); local c = T().subT; b.t:SetTextColor(c[1], c[2], c[3], 1) end
    local w = min(P.w, math.ceil(b.t:GetStringWidth() or 60) + sz(20))
    if x > 0 and x + w > P.w then x = 0; P.y = P.y + h + gap end
    b:SetSize(w, h); b:SetPoint("TOPLEFT", P.pane.body, "TOPLEFT", x + P.x0, -P.y)
    b.fn, b.tip, b.off = e[2], e[3], e.off
    b:SetAlpha(e.off and 0.45 or 1)
    x = x + w + gap
  end
  P.y = P.y + h + 12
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
    b:SetSize(w, h); b:SetPoint("TOPLEFT", P.pane.body, "TOPLEFT", x + P.x0, -P.y)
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
  p:SetPoint("TOPLEFT", P.pane.body, "TOPLEFT", P.x0, -P.y)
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
    b:SetSize(s, s); b:SetPoint("TOPLEFT", P.pane.body, "TOPLEFT", x + P.x0, -P.y)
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
  -- (the game's words for "no kind": it says nothing; a raid's tier token is Miscellaneous, Junk)
  if sub == "Miscellaneous" or sub == "Junk" then sub = nil end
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
    b:SetSize(w, h); b:SetPoint("TOPLEFT", P.pane.body, "TOPLEFT", col * (w + 6) + P.x0, -rowTop)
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
-- The strip over the page (the window's own, UI.lua's SET.stripFill)
-- ---------------------------------------------------------------------------
RG.UIStrips = RG.UIStrips or {}
RG.UIStrips.dungeons = function()
  local d = DP.state()
  if not (d and DP.entry(d.name)) then return nil end
  local e = DP.entry(d.name)
  local tabs, ok = {}, false
  for _, t in ipairs(DP.tabs(d.name)) do
    local key = t[1]
    if key == d.tab then ok = true end
    tabs[#tabs + 1] = { key = key, label = t[2], fn = function() DP.setTab(key) end }
  end
  if not ok then d.tab = "over" end
  local list, at = DP.switchList(d.name)
  local function stepTo(delta)
    local other = list[at + delta]
    if not other then return false end
    return { fn = function() DP.step(delta) end, key = other.name, tip = other.name .. "  \194\183  levels " .. other.from .. "-" .. other.to }
  end
  local wp = DP.entrance(d.name)
  local where = wp and mapName(wp[1])
  return {
    back = { label = "All dungeons", fn = DP.close, tip = "Back to the list of every dungeon" },
    pick = { label = d.name, value = e.from .. "-" .. e.to, fn = function(b) DP.toggleList(b) end,
      tip = d.name .. "\nLevels " .. e.from .. "-" .. e.to .. (where and ("  \194\183  entrance in " .. where) or "") .. "\n\nClick: every dungeon, to switch." },
    prev = stepTo(-1), next = stepTo(1), tabs = tabs, sel = d.tab,
    button = wp and { label = "Guide me to the entrance", short = "Entrance", fn = function() go(wp) end, tip = "A map pin and the arrow to " .. tostring(wp[4]) .. "." } or nil,
    onHide = DP.closeList,
  }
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
  if t.state == "have" then return "In your log" end
  if t.state == "ready" then return "Ready to hand in" end
  if t.state == "after" then return "After the run" end
  if t.held then return "In your bags: start it" end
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
    -- (a quest of the chain to hand in, or one that isn't the dungeon's own: whoever takes it)
    if (st.state == "ready" or (st.state == "have" and not st.target)) and d and d.e then return st, { d.e[1], d.e[2], d.e[3], d.e[4] } end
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

-- what each quest of the plan is waiting on, counted: { pickup, earlier, ready, have, level, inside, after, skipped }
local function questKinds(plan)
  local k = { pickup = 0, earlier = 0, ready = 0, have = 0, level = 0, inside = 0, after = 0, skipped = 0 }
  for _, t in ipairs(plan.quests) do
    local s = t.state
    if s == "pickup" and #(t.chain or {}) > 1 then s = "earlier" elseif s == "wait" then s = "earlier" end
    if k[s] then k[s] = k[s] + 1 end
  end
  return k
end
-- the Overview's line about its quests: "5 for you: 3 to pick up, 1 after earlier quests, 1 that starts inside."
local function questSentence(plan, st)
  if not st or st.total == 0 then return "No quests here for you." end
  local k = questKinds(plan)
  local parts = {}
  local function add(count, one, many) if count > 0 then parts[#parts + 1] = count .. " " .. (count == 1 and one or many) end end
  add(k.have, "in your log", "in your log")
  add(k.ready, "to hand in", "to hand in")
  add(k.pickup, "to pick up", "to pick up")
  add(k.earlier, "after earlier quests", "after earlier quests")
  add(k.level, "at a higher level", "at a higher level")
  add(k.inside, "that starts inside", "that start inside")
  add(k.after, "after the run", "after the run")
  add(k.skipped, "skipped", "skipped")
  local head = st.total .. " for you" .. (st.done > 0 and (", " .. st.done .. " done") or "")
  if #parts == 0 then return "All " .. st.total .. " done." end
  return head .. ": " .. table.concat(parts, ", ") .. "."
end
DP.questSentence = questSentence

local ARROW_ICON = "Interface\\AddOns\\Waypath\\Media\\Icons\\Arrow"
-- how many different items its bosses and other creatures are known to drop
function DP.dropsKnown(name)
  local seen, n = {}, 0
  local function count(loot) for _, it in ipairs(loot) do if not seen[it[1]] then seen[it[1]] = true; n = n + 1 end end end
  for _, b in ipairs(RG.DungeonBosses and RG.DungeonBosses(name) or {}) do count(b.loot) end
  count(RG.DungeonOtherDrops and RG.DungeonOtherDrops(name) or {})
  return n
end
-- the key tile: none needed, or whether you have it (a click: how to get it, Journey > Keys)
local function keyTile(name)
  local keys = RG.KeysFor and RG.KeysFor(name) or {}
  if #keys == 0 then return { "Key", "None needed", T().mute, "No key is needed for any of it." } end
  local missing, lines = 0, {}
  for _, k in ipairs(keys) do
    local ks = RG.KeyState(k.id)
    if not ks.have then missing = missing + 1 end
    lines[#lines + 1] = k.name .. ": opens " .. k.opens .. (ks.have and "  (you have it)" or "")
  end
  local first = keys[1].id
  -- (one key: the tile is named after it, "Skeleton Key")
  return { #keys == 1 and keys[1].name or "Keys", missing == 0 and "You have it" or (#keys == 1 and "Not yet" or (missing .. " to get")),
    missing == 0 and { 0.56, 0.9, 0.6 } or T().title,
    table.concat(lines, "\n") .. "\n\n" .. GOLD .. "Click:|r how to get it", function() RG.ShowKey(first) end }
end

-- The Overview (D1 of the page mockup, the user's pick of 2026-12-23): the place. Its picture, its numbers, the way
-- there and its bosses down the list; where you stand with it, its quests and the best it has for you in the pane.
local function renderOverview(n)
  local d = DP.state()
  local e = DP.entry(d.name)
  local bosses = RG.DungeonBosses and RG.DungeonBosses(d.name) or {}
  local wp = DP.entrance(d.name)
  local zone = wp and spotZone(wp)
  n = featuredRow(n, d.name)
  n = DP.banner(n, RG.PlaceArt and { RG.PlaceArt(d.name) } or nil, d.name, "Dungeon" .. (zone and ("  \194\183  " .. zone) or ""))
  local toBosses = #bosses > 0 and function() DP.setTab("bosses") end or nil
  local tiles = { { "Levels", e.from .. " \226\128\147 " .. e.to, nil, "The levels it's made for." } }
  if e.dq and e.dq.go then tiles[#tiles + 1] = { "Best at", tostring(e.dq.go), nil, "The level the guide sends you in at." } end
  tiles[#tiles + 1] = { "Group", "5 players" }
  tiles[#tiles + 1] = { "Bosses", #bosses > 0 and tostring(#bosses) or "Not known", #bosses == 0 and T().mute or nil,
    toBosses and "Click: every boss, with what it drops for you." or nil, toBosses }
  tiles[#tiles + 1] = keyTile(d.name)
  local drops = DP.dropsKnown(d.name)
  tiles[#tiles + 1] = { "Drops known", tostring(drops), drops == 0 and T().mute or nil,
    "What its bosses and other creatures are known to drop." .. (toBosses and "\nClick: see them." or ""), toBosses }
  n = DP.tiles(n, tiles, 3)
  -- the way there: the route's words for it, and its entrance
  if e.notes or wp then
    n = DP.group(n, "Getting there")
    if e.notes then n = DP.words(n, e.notes, T().text) end
    if wp then
      n = DP.line(n, { icon = ARROW_ICON, iconSize = 20, title = tostring(wp[4] or "Entrance"),
        sub = (zone and (zone .. "  ") or "") .. string.format("%.1f, %.1f", wp[2], wp[3]), right = "arrow", rightColor = T().title,
        key = "entrance", fn = function() go(wp) end, tip = "Click: a map pin and the arrow to the entrance." })
    end
  end
  -- its bosses, a box each: a click opens it on the Bosses tab
  if #bosses > 0 then
    n = DP.group(n, "Bosses", "All bosses and loot  \226\128\186", nil, toBosses, "Click: every boss, with what it drops for you.")
    local cards = {}
    for i, b in ipairs(bosses) do
      local k = #b.loot
      cards[i] = { display = RG.DungeonBossDisplay(b), title = b.n,
        sub = (b.l and ("Level " .. b.l) or "Boss") .. (b.r and "  \194\183  rare" or "") .. "  \194\183  "
          .. (k == 0 and "no drops known" or (k .. (k == 1 and " drop" or " drops"))),
        fn = function() d.boss, d.piece, d.faceSeek = i, nil, true; DP.setTab("bosses") end,
        tip = b.n .. "\n" .. GOLD .. "Click:|r it and what it drops" }
    end
    n = DP.cards(n, cards, "dbosscards")
  end
  n = rewardRows(n, d.name)
  return n
end

-- The Quests tab: one count over the list (the tab has none), and the quests in the order you meet them: before the
-- run, inside, after it, and the ones you skipped. A key's quests stand apart from them (the user, 2026-12-28), as the
-- key with its whole chain: over the rest on the dungeon it opens, under them on one that only has a part of it.
local GROUPS = { "Before the run", "Inside", "After the run", "Skipped" }
local function groupOf(t)
  if t.state == "inside" then return 2 elseif t.state == "after" then return 3 elseif t.state == "skipped" then return 4 end
  return 1
end
-- what to do next for a quest, under its name
local function nextWords(t)
  local q = qd(t.id)
  if t.state == "ready" then local w = place(q and q.e); return w and ("Hand in to " .. w) or nil end
  if t.state == "have" then
    for _, o in ipairs(RG.QuestObjectiveWords and RG.QuestObjectiveWords(t.id) or {}) do
      if not o.done then return o.text .. (o.prog and ("  " .. o.prog) or "") end
    end
    return nil
  end
  if t.state == "skipped" then return nil end
  local st, wp = nextStep(t)
  if st and st.id ~= t.id then return (st.state == "pickup" and "Next: " or "Hand in: ") .. st.name .. (wp and ("  \194\183  " .. place(wp)) or "") end
  if #(t.chain or {}) > 1 and t.state ~= "inside" then
    for _, x in ipairs(t.chain) do if x.state == "have" and x.id ~= t.id then return "In your log: " .. x.name end end
  end
  local how = RG.PrepStartHow and RG.PrepStartHow(q)
  if how then return how.text end
  local at = place(q and q.s)
  if at then return at end
  local o = RG.QuestObjectiveWords and RG.QuestObjectiveWords(t.id)
  return o and o[1] and o[1].text or nil
end
-- the keys of the open dungeon's Quests tab, each quest of a key by its id: { step, work, at (its place in the chain) }
local function keyWork(name, plan)
  local works, byId = RG.DungeonKeyWork and RG.DungeonKeyWork(name, plan.quests) or {}, {}
  for _, w in ipairs(works) do
    w.steps = {}
    for _, st in ipairs(w.plan and w.plan.stages or {}) do
      for _, x in ipairs(st.steps) do w.steps[#w.steps + 1] = x; byId[x.id] = { step = x, work = w, at = #w.steps, stage = st } end
    end
  end
  return works, byId
end
-- a step's name, numbered when the chain has another of the same name (Seal of Ascension comes twice)
local function keyStepName(w, at)
  local same, part = 0, 0
  for i, x in ipairs(w.steps) do if x.name == w.steps[at].name then same = same + 1; if i <= at then part = part + 1 end end end
  return w.steps[at].name .. (same > 1 and ("  (" .. part .. " of " .. same .. ")") or "")
end
local function keyStepWords(x)
  if x.state == "done" then return "Done" elseif x.state == "have" then return "In your log" end
  return x.isNext and "Next" or "Later"
end
-- the quest being read: one of the dungeon's, or a key's that isn't (a stand-in with no chain of its own: keyStep)
local function pickedQuest(d, plan, byId)
  for _, t in ipairs(plan.quests) do if t.id == d.quest then return t end end
  local k = byId[d.quest or 0]
  if k then return { id = d.quest, name = k.step.name, level = k.step.level, state = k.step.state, chain = {}, keyStep = k.step } end
end
local function renderKey(n, w, plan, picked)
  local d, th = DP.state(), T()
  local k, ks = w.key, w.state
  local need = k.need == "enter" and "One in the group needs it to get in" or "A shortcut: there's another way"
  if RG.RequestItem then RG.RequestItem(k.item) end
  local kid = k.id
  n = DP.questCard(n, { icon = itemIcon(k.item), iconSize = 30, title = k.name, titleColor = th.title, key = "key", stripe = th.gold,
    sub = "Opens " .. k.opens .. ".  " .. need .. "." .. (k.drop and ("\n" .. k.drop.text) or ""),
    right = ks.have and "You have it" or (ks.total and (ks.doneN .. " of " .. ks.total .. " quests") or "Drops"),
    rightColor = ks.have and { 0.56, 0.9, 0.6 } or th.title, bar = ks.total and { ks.doneN, ks.total } or nil,
    fn = k.drop and k.drop.dungeon ~= d.name and function() RG.ShowKey(kid) end or nil,
    tip = k.drop and k.drop.dungeon ~= d.name and (k.name .. "\n\n" .. GOLD .. "Click:|r open " .. k.drop.dungeon) or nil })
  local own = {}
  for _, t in ipairs(plan.quests) do own[t.id] = t end
  for i, x in ipairs(w.steps) do
    local id, t = x.id, own[x.id]
    local skipped = t and t.state == "skipped"
    local words = skipped and stateWords(t) or keyStepWords(x)
    local finished = x.state == "done"
    local color = finished and { 0.45, 0.62, 0.47 } or (skipped and STATE_COLOR.skipped) or (x.state == "have" and STATE_COLOR.have) or (x.isNext and th.title) or th.dim
    n = DP.questCard(n, { number = not finished and i or nil, tick = finished or nil, title = keyStepName(w, i), titleColor = finished and th.dim or nil,
      sub = not finished and x.text or nil, right = words, rightColor = color, right2 = not finished and x.level and ("Level " .. x.level) or nil,
      stripe = color, picked = picked and picked.id == id, key = id,
      fn = function() d.quest = id; DP.resetPane(); RG.RefreshUI() end,
      rightFn = t and function() RG.PrepSkipMenu(t) end or nil,
      tip = x.name .. "\n" .. words .. ".\n\n" .. GOLD .. "Click:|r read it" .. (t and ("  \194\183  " .. GOLD .. "Right-click:|r " .. (skipped and "bring it back" or "skip it and its chain")) or "") })
  end
  return n
end
local function renderQuests(n)
  local d = DP.state()
  local plan = RG.PrepPlan(d.name)
  S().dqCur, S().dqPlan = d.name, plan
  local works, byId = keyWork(d.name, plan)
  local picked = pickedQuest(d, plan, byId)
  if not picked then
    -- (the first of the list as it's drawn: not a key's while there's another)
    for _, t in ipairs(plan.quests) do if not picked and t.state ~= "skipped" and not byId[t.id] then picked = t end end
    for _, w in ipairs(works) do if not picked and w.plan and w.plan.next then d.quest = w.plan.next.id; picked = pickedQuest(d, plan, byId) end end
    picked = picked or plan.quests[1]
    d.quest = picked and picked.id
  end
  local words, st = questCount(d.name, plan)
  if not st or st.total == 0 or plan.total == 0 then
    n = DP.group(n, words)
  else
    n = DP.group(n, st.total .. (st.total == 1 and " quest" or " quests") .. " for you", st.done .. " done  \194\183  " .. (plan.obtained or 0) .. " in your log")
    kit().getRow(n).kind = "dtight"   -- (the bar right under the heading's rule)
    n = DP.progress(n, st.done, plan.obtained or 0, st.total)
  end
  local function keys(opens)
    local count = 0
    for _, w in ipairs(works) do if w.opens == opens then count = count + 1 end end
    if count == 0 then return end
    n = DP.subhead(n, opens and (count == 1 and "Its key" or "Its keys") or (count == 1 and "Key quests" or "Keys"))
    for _, w in ipairs(works) do if w.opens == opens then n = renderKey(n, w, plan, picked) end end
  end
  keys(true)
  local byGroup = { {}, {}, {}, {} }
  for _, t in ipairs(plan.quests) do if not byId[t.id] then local g = byGroup[groupOf(t)]; g[#g + 1] = t end end
  for gi, list in ipairs(byGroup) do
    if #list > 0 then
      n = DP.subhead(n, GROUPS[gi] .. "  \194\183  " .. #list)
      for _, t in ipairs(list) do
        local tid = t.id
        n = DP.questCard(n, { icon = QICON[t.state] or "Interface\\GossipFrame\\AvailableQuestIcon", iconSize = 20,
          iconDim = t.state ~= "pickup" and t.state ~= "ready" and t.state ~= "have",
          title = t.name, titleColor = t.state == "skipped" and T().dim or nil, sub = nextWords(t),
          right = stateWords(t), rightColor = STATE_COLOR[t.state], right2 = t.level and ("Level " .. t.level) or nil,
          stripe = STATE_COLOR[t.state], picked = t == picked, key = tid,
          fn = function() d.quest = tid; DP.resetPane(); RG.RefreshUI() end,
          rightFn = function() RG.PrepSkipMenu(t) end,
          tip = t.name .. "\n" .. stateWords(t) .. ".\n\n" .. GOLD .. "Click:|r read it  \194\183  " .. GOLD .. "Right-click:|r " .. (t.state == "skipped" and "bring it back" or "skip it and its chain") })
      end
    end
  end
  keys(false)
  -- what to carry in for its quests (RG.DUNGEON_NOTES): a line an item, ticked when you have enough. (It was the
  -- Overview's, before the run's checklist moved here.)
  local green = { 0.56, 0.9, 0.6 }
  for _, sh in ipairs(RG.PrepShopping and RG.PrepShopping(plan) or {}) do
    local qid = sh.quest.id
    n = DP.group(n, "Bring for " .. sh.quest.name, sh.got .. " of " .. #sh.items, sh.got == #sh.items and green or nil)
    for _, b in ipairs(sh.items) do
      if RG.RequestItem then RG.RequestItem(b.id) end
      n = DP.line(n, { icon = itemIcon(b.id), iconDim = not b.done, title = b.count .. "  " .. b.name, sub = b.where,
        subColor = b.done and green or nil, right = b.have .. " / " .. b.count, key = "bring",
        fn = function() d.quest = qid; DP.resetPane(); RG.RefreshUI() end,
        tip = b.name .. "\n" .. b.where .. ".\n\n" .. GOLD .. "Click:|r read " .. sh.quest.name })
    end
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

-- the Overview's pane: where you stand with it (the three things that make its card say Completed: DungeonDone.lua),
-- its quests in a line with the way to them, and the best it has for you
local TICK_ON = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14:0:0|t  "
local TICK_OFF = "|TInterface\\AddOns\\Waypath\\Media\\Ring:12:12:1:0|t   "
local function paneOverview(frame)
  local d = DP.state()
  local th = T()
  P.begin(frame); P.bare()
  local plan = RG.PrepPlan(d.name)
  local st = RG.DungeonStanding and RG.DungeonStanding(d.name, plan) or { ran = false, done = 0, total = 0, left = 0, keysMissing = 0 }
  local green = { 0.56, 0.9, 0.6 }
  local function check(ok, what, right, tip)
    local b = P.line((ok and (GREEN .. TICK_ON) or TICK_OFF) .. what .. (ok and "|r" or ""), right, nil, tip)
    b.r:SetTextColor(th.dim[1], th.dim[2], th.dim[3], 1)
  end
  P.boxBegin()
  P.label("Completion Checklist")
  check(st.ran, "Run it once", st.ran and "done" or "not yet", "Its last boss killed, a real run inside it (a quarter of an hour, or 30 kills), or one of its quests done inside it, by this character.")
  if st.total > 0 then
    check(st.left == 0, "Its quests", st.done .. " of " .. st.total .. " done" .. ((plan.skipped or 0) > 0 and (", " .. plan.skipped .. " skipped") or ""))
  else check(true, "Its quests", "none for you") end
  local keys = RG.KeysFor and RG.KeysFor(d.name) or {}
  if #keys > 0 then
    local enter
    for _, k in ipairs(keys) do if k.need == "enter" and not RG.KeyState(k.id).have then enter = true end end
    check(st.keysMissing == 0, #keys == 1 and "Its key" or "Its keys", st.keysMissing == 0 and "you have it" or (enter and "one in the group needs it" or "still to get"),
      (enter and "One in the group needs it to get in.\n" or "") .. "Journey > Keys says how to get it.")
  end
  if st.complete then P.space(2); P.text("Completed: nothing is left for you here.", { size = 11.5, color = green }) end
  P.boxEnd()
  -- its quests in a line; the tracker and the arrow take you through them
  P.boxBegin()
  local head = P.line("QUESTS", "Open Quests  \226\128\186", function() DP.setTab("quests") end, "Every quest, with its chain and rewards.")
  face(head.t, sz(10.5), true); head.t:SetTextColor(th.gold[1], th.gold[2], th.gold[3], 1)
  head.r:SetTextColor(th.title[1], th.title[2], th.title[3], 1)
  P.space(2)
  P.text(questSentence(plan, st), { size = 12.5, gap = 10 })
  local acts = DP.actions() or {}
  -- (the tracker first, as on the mockup; then the arrow, then sharing)
  local order = {}
  for _, a in ipairs(acts) do if a[1]:find("ollow", 1, true) then table.insert(order, 1, a) else order[#order + 1] = a end end
  P.actions(order)
  P.boxEnd()
  -- the best it has for you
  P.label("Best for you here")
  local best = bestForYou(d.name)
  local top = {}
  for i = 1, min(5, #best) do top[i] = best[i] end
  if #top == 0 then P.text("Nothing here beats what you wear.", { color = th.dim })
  else P.items(top, 1) end
  P.finish()
end

local function paneQuest(frame)
  local d = DP.state()
  local plan = RG.PrepPlan(d.name)
  local _, byId = keyWork(d.name, plan)
  local t, key = pickedQuest(d, plan, byId), byId[d.quest or 0]
  P.begin(frame)
  if not t then P.text("Nothing to read: no quests left here.", { color = T().dim }); P.finish(); return end
  local q = qd(t.id)
  P.text(t.name, { size = 17, head = true, color = T().title, gap = 2 })
  -- (the level it needs, only while you're under it and the state doesn't already say so)
  local short = q and q.r and t.state ~= "level" and (UnitLevel("player") or 1) < q.r
  P.text("Level " .. tostring(t.level or "?") .. "  \194\183  " .. (t.keyStep and keyStepWords(t.keyStep) or stateWords(t)) .. (short and ("  \194\183  needs level " .. q.r) or ""), { size = 11.5, color = T().dim, gap = 10 })
  P.actions(DP.actions())
  -- (a key's quest: which key, what for, and what to do; the visit's tips under it)
  if key then
    local k = key.work.key
    P.label("Key quest " .. key.at .. " of " .. #key.work.steps)
    P.text(k.name .. ": opens " .. k.opens .. ".", { size = 12 })
    P.label("What to do")
    P.text(key.step.text, { size = 12 })
    for _, tip in ipairs(key.stage.tips or {}) do P.text(tip, { size = 11.5, color = T().dim }) end
  end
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
--- the pane, drawn once the list is
function DP.after(frame)
  local d = DP.state()
  if d.tab == "quests" then paneQuest(frame)
  elseif d.tab == "bosses" then DP.hide(frame)   -- (the window's panel: DungeonLoot.lua's RG.DungeonLootPanel)
  elseif d.tab == "map" and RG.DungeonMapPane then RG.DungeonMapPane(frame)
  else paneOverview(frame) end
end
function DP.hide(frame)
  if frame.dpane then frame.dpane:Hide() end
end
--- the page's buttons, drawn in the pane under the name of what they act on (nil: none on this tab)
function DP.actions()
  local d = DP.state()
  if not d then return nil end
  if d.tab == "bosses" then return RG.DungeonLootActions and RG.DungeonLootActions() or nil end
  if d.tab ~= "over" and d.tab ~= "quests" then return nil end
  local plan = RG.PrepPlan(d.name)
  local t
  if d.tab == "quests" then local _, byId = keyWork(d.name, plan); t = pickedQuest(d, plan, byId) end
  local st, wp, line
  if t and t.keyStep then st, wp = t.keyStep, t.keyStep.state ~= "done" and t.keyStep.wp or nil
  elseif t then st, wp = nextStep(t)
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
  if t and not t.keyStep then out[#out + 1] = { t.state == "skipped" and "Bring it back" or "Skip it", function() RG.PrepSkipMenu(t) end, "Skip this quest and its chain, or bring it back." } end
  return out
end
