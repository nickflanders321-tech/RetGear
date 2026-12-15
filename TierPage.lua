-- Waypath+ Gear > Tier Sets (the user's ask, 2026-12-03: "rebuild the Tier layouts to look more like the BIS layouts
-- ... some spots will be blank, just dont show them"). A tab a tier along the top, then the set's title: its tier, its
-- name and a dot a piece (2026-12-05: the title went up from the middle of the sheet, and the middle went). Then its
-- pieces as tiles in the character sheet's order (2026-12-05: "the card shape treatment"), each saying where it drops
-- or which quest gives it; slots the set has no piece for are left out. On Tier 0.5 its quest chain is under them: a bar
-- of its quests, the one you're on, and one click opens every quest with what it needs and what it gives. Click a piece
-- and the panel on the right says how to get it, with the arrow there. (One view: Where to go, which grouped the pieces
-- by place, went the same day.) The data is RaidGear.lua's, RaidTiers.lua's and GearChain.lua's, the tiles
-- RaidUI.lua's. UI.lua's RENDER.tiers, SHOWCASE.tiers and ACTIONS.tiers call these.
local _, RG = ...
local TP = {}
RG.TierPage = TP
local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY
local floor, max, min = math.floor, math.max, math.min

local function K() return RG.UIKit end
local function S() return RG.UIState end
local function sz(n) return K().sz(n) end
local function refresh() if RG.RefreshUINow then RG.RefreshUINow() end end

-- the game's character window: its left column, its right column (Hands on top), the weapons
local LEFT = { 1, 2, 3, 15, 5, 9 }
local RIGHT = { 10, 6, 7, 8, 11, 12, 13, 14 }
local WEAPONS = { 16, 17, 18 }
local LABEL = { [1] = "Head", [2] = "Neck", [3] = "Shoulders", [15] = "Back", [5] = "Chest", [9] = "Wrists", [10] = "Hands", [6] = "Waist",
  [7] = "Legs", [8] = "Feet", [11] = "Ring", [12] = "Ring", [13] = "Trinket", [14] = "Trinket", [16] = "Main Hand", [17] = "Off Hand", [18] = "Ranged" }
local STATE = {
  equipped = { "worn", "Equipped" }, owned = { "worn", "In your bags" }, token = { "bags", "Token in bags" }, missing = { "todo", "To get" },
  upgraded = { "worn", "Upgraded" },
}
local TITLE, INK, DIM, MUTE = { 0.96, 0.82, 0.45 }, { 0.949, 0.918, 0.847 }, { 0.69, 0.62, 0.48 }, { 0.604, 0.541, 0.416 }
local GREENC, AMBERC = { 0.49, 0.788, 0.541 }, { 0.878, 0.659, 0.306 }

-- ---------------------------------------------------------------------------
-- The set on show, and its pieces slot by slot
-- ---------------------------------------------------------------------------
local function sets() return RG.TierList and RG.TierList() or {} end
--- the index of the set on show, the set, and every set: a tier asked for by name first (the tracker going for it),
--- then the one picked, else the newest raid set you have a piece of, else the first
local function picked()
  local s, list = S(), sets()
  if s.tierWant then
    for i, set in ipairs(list) do if set.tier == s.tierWant then s.tierSet = i end end
    s.tierWant, s.tierOpen = nil, nil
  end
  local sel = s.tierSet
  if not (type(sel) == "number" and list[sel]) then
    sel = nil
    for i, set in ipairs(list) do if set.raid and RG.TierProgress(set).have > 0 then sel = i end end
    sel = sel or 1
    s.tierSet = sel
  end
  return sel, list[sel], list
end
-- a set's piece for each slot: the one you have (worn first), else its own first; how many other choices it has (Tier
-- 0.5's vendor versions)
local RANK = { equipped = 1, owned = 2, upgraded = 2, token = 3, missing = 4 }
local function haveIt(pc) return pc.state == "equipped" or pc.state == "owned" or pc.state == "upgraded" end
-- a Tier 0 piece handed in for its Tier 0.5 piece: "Turned in for Sorcerer's Bindings (Tier 0.5)"
local function upgradedLine(pc)
  local to = pc.state == "upgraded" and RG.TierUpgradedTo and RG.TierUpgradedTo(pc.id)
  if not to then return nil end
  return "Turned in for " .. (RG.BisPage.itemTexts(to)) .. " (Tier 0.5)"
end
local function bySlot(set)
  local p = RG.TierProgress(set)
  local out, extra = {}, 0
  for _, pc in ipairs(p.pieces) do
    local inv = (RG.GoalSlotsFor(pc.id))[1]
    if inv then
      local cur = out[inv]
      if not cur then out[inv] = pc
      else
        extra = extra + 1
        if (RANK[pc.state] or 4) < (RANK[cur.state] or 4) then out[inv] = pc end
      end
    end
  end
  local have, slots = 0, 0
  for _, pc in pairs(out) do
    slots = slots + 1
    if haveIt(pc) then have = have + 1 end
  end
  return out, { have = have, slots = slots, extra = extra }
end
-- the piece the panel shows: the one you clicked, else the next one to go after, else the first
local function selectedPiece(set, pieces)
  local s = S()
  local want = s.tierOpen
  for _, pc in pairs(pieces) do if pc.id == want then return pc end end
  -- (a tile on Where to go that isn't the sheet's piece for its slot: Tier 0.5's other versions)
  if want then for _, pc in ipairs(RG.TierProgress(set).pieces) do if pc.id == want then return pc end end end
  local info = RG.TierSetInfo and RG.TierSetInfo(set)
  local nx = info and RG.TierNextPiece and RG.TierNextPiece(info)
  if nx then for _, pc in pairs(pieces) do if pc.id == nx.id then return pc, true end end end
  for _, inv in ipairs(RG.GOAL_SLOTS) do if pieces[inv] then return pieces[inv] end end
  return nil
end

-- ---------------------------------------------------------------------------
-- Over the pieces: the set's title (the user's ask, 2026-12-05: "move the tier 0 and set name up as a title and just
-- make it look a little better"). The tier and the set's name at the left, a dot a piece and how many you have at the
-- right, a rule under them (Tier 0.5's quest chain was a box under it; it went under the tiles). The middle went: its set
-- bonuses lit at "3 of 8" though one of the three was a Tier 0 piece turned in for its Tier 0.5 one, which doesn't
-- count toward Tier 0's bonuses ("Honestly I don't think we really need this info"), and its "From ..." line and the
-- note on the vendors' other versions went with them (the cards' tooltips and the panel say where a piece is from).
-- ---------------------------------------------------------------------------
-- how tall wrapped text is: the game can report one line for text laid out before it could wrap, so each line's own
-- width backs it up (as UI.lua's fitText does)
local function measure(fs, width)
  local txt = fs:GetText() or ""
  fs:SetText(""); fs:SetText(txt)
  local h = fs:GetStringHeight() or 0
  if txt ~= "" and fs.GetUnboundedStringWidth and width > 20 then
    local _, size = fs:GetFont()
    local lines = 0
    for part in (txt .. "\n"):gmatch("(.-)\n") do
      fs:SetText(part)
      lines = lines + max(1, math.ceil((fs:GetUnboundedStringWidth() or 0) * 1.08 / width))
    end
    fs:SetText(txt)
    h = max(h, lines * (size or 12) * 1.22)
  end
  return h
end
-- how tall wrapped text is, wrapped word by word as the game does (measure()'s guess left a line's gap under long
-- text; the game's own height can be one line before it has wrapped)
-- The answer is kept, as UI.lua's fitText keeps its heights: a page is drawn again with mostly the same words, and
-- setting a text a word at a time to measure it was most of what a page of tiles cost to draw (Current Gear and Gear
-- Sets have a tile for each of your 17 slots: tools/perf, 2026-12-05). Thrown away every minute, and not kept in the
-- first seconds after a login or /reload, while our own fonts may still be loading.
local wrapMemo, wrapCount, wrapBorn = {}, 0, 0
local function wrapHeight(fs, width)
  local txt = fs:GetText() or ""
  if not fs.GetUnboundedStringWidth or width <= 20 then return measure(fs, width) end
  local now = GetTime and GetTime() or 0
  if now - wrapBorn > 60 or now < wrapBorn then wrapMemo, wrapCount, wrapBorn = {}, 0, now end
  local path, fsize = fs:GetFont()
  local key = tostring(path) .. "\1" .. tostring(fsize) .. "\1" .. width .. "\1" .. txt
  local known = wrapMemo[key]
  if known then return known end
  local lines = 0
  for para in (txt .. "\n"):gmatch("(.-)\n") do
    local line = ""
    for word in para:gmatch("%S+") do
      local cand = line == "" and word or (line .. " " .. word)
      fs:SetText(cand)
      if line ~= "" and (fs:GetUnboundedStringWidth() or 0) > width then lines = lines + 1; line = word else line = cand end
    end
    lines = lines + 1
  end
  -- (a line is as tall as one line of the font says: the old 1.2 times its size left gaps)
  fs:SetText("Xy")
  local lineH = fs:GetStringHeight() or 0
  fs:SetText(txt)
  if lineH < 4 then local _, size = fs:GetFont(); lineH = (size or 12) * 1.15 end
  local h = lines * lineH
  if h > 0 and now > (RG.loginAt or 0) + 10 then
    if wrapCount >= 4000 then wrapMemo, wrapCount = {}, 0 end
    wrapMemo[key] = h; wrapCount = wrapCount + 1
  end
  return h
end
-- (and for Where to go's tiles, RaidUI.lua)
TP.wrapHeight = wrapHeight
local MEDIA = "Interface\\AddOns\\Waypath\\Media\\"
local BOXBG, BOXEDGE = { 0.082, 0.059, 0.039 }, { 0.29, 0.22, 0.11 }
local RULE = { 0.42, 0.34, 0.19 }   -- (the rule under DungeonPage.lua's group headings)
-- a dot a piece: yours first (green: worn, or in your bags or bank), then its token is in your bags (amber), then to get
-- (a dim ring). A Tier 0 piece turned in for its Tier 0.5 one is done and green like a worn one: its card says Upgraded
-- (its dot was brown, among the ones to get: the user's screenshot of 2026-12-05). One in your bags was amber until the
-- user's ask of 2026-12-06: "it should still be marked green as long as we own the item (or its upgraded variant)".
local PIP_RANK = { equipped = 1, upgraded = 1, owned = 1, token = 2, missing = 3 }
local PIP_COLOR = { GREENC, AMBERC, BOXEDGE }
local function fontString(c, key)
  local fs = c[key]
  if not fs then fs = c:CreateFontString(nil, "OVERLAY"); fs:SetJustifyH("LEFT"); c[key] = fs end
  fs:Show()
  return fs
end
-- The title, a row of its own over the tiles (and over Where to go)
local function titleRow(n, set, pieces, count)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "tiertitle", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  c.pips = c.pips or {}
  local y = sz(4)
  local tier = fontString(c, "tier")
  RG.UIFontLabel(tier, sz(10.5)); tier:SetTextColor(TITLE[1], TITLE[2], TITLE[3], 1); tier:SetWordWrap(false)
  tier:SetText(set.tier:upper())
  tier:ClearAllPoints(); tier:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -y)
  y = y + max(10, math.ceil(tier:GetStringHeight() or 10)) + sz(3)
  -- a dot a piece: by kind (worn, had, to get), in the sheet's order within each
  local ranks = {}
  for rank = 1, 3 do
    for _, col in ipairs({ LEFT, RIGHT, WEAPONS }) do
      for _, inv in ipairs(col) do
        local pc = pieces[inv]
        if pc and (PIP_RANK[pc.state] or 3) == rank then ranks[#ranks + 1] = rank end
      end
    end
  end
  local ps, pg = max(9, sz(9)), max(5, sz(5))
  local dotsW = #ranks * ps + max(0, #ranks - 1) * pg
  local cnt = fontString(c, "count")
  RG.UIFont(cnt, sz(11.5)); cnt:SetWordWrap(false)
  local cc = count.have > 0 and GREENC or DIM
  cnt:SetTextColor(cc[1], cc[2], cc[3], 1); cnt:SetText(count.have .. " of " .. count.slots)
  local sideW = dotsW + sz(10) + math.ceil(cnt:GetStringWidth() or 30)
  -- the set's name, with the dots and the count at the right of its line when there's room, else under it
  local name = fontString(c, "setName")
  RG.UIFontHead(name, sz(20)); name:SetTextColor(INK[1], INK[2], INK[3], 1)
  name:SetWordWrap(false); name:SetWidth(0)   -- (as wide as its words, to measure them)
  name:SetText(set.half and "Class quest set" or set.name)
  local beside = math.ceil(name:GetStringWidth() or 0) + sz(24) + sideW <= W
  local nameW = beside and (W - sideW - sz(24)) or W
  name:SetWordWrap(not beside); name:SetWidth(nameW)
  name:ClearAllPoints(); name:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -y)
  local nh = max(sz(18), wrapHeight(name, nameW))
  local dy, px   -- (the dots' middle, down c, and where they start)
  if beside then
    dy, px = y + floor(nh / 2), W - sideW
    y = y + nh
  else
    y = y + nh + sz(6)
    dy, px = y + floor(ps / 2), 0
    y = y + max(ps, math.ceil(cnt:GetStringHeight() or 12))
  end
  for i, rank in ipairs(ranks) do
    local p = c.pips[i]
    if not p then p = c:CreateTexture(nil, "ARTWORK"); c.pips[i] = p end
    local col = PIP_COLOR[rank] or BOXEDGE
    p:SetTexture(MEDIA .. (rank == 3 and "Ring" or "Disc")); p:SetVertexColor(col[1], col[2], col[3], 1)
    p:SetSize(ps, ps); p:ClearAllPoints(); p:SetPoint("LEFT", c, "TOPLEFT", px + (i - 1) * (ps + pg), -dy); p:Show()
  end
  for i = #ranks + 1, #c.pips do c.pips[i]:Hide() end
  cnt:ClearAllPoints(); cnt:SetPoint("LEFT", c, "TOPLEFT", px + dotsW + sz(10), -dy)
  -- the rule under it
  y = y + sz(9)
  local rule = c.rule
  if not rule then rule = c:CreateTexture(nil, "ARTWORK"); c.rule = rule end
  rule:SetColorTexture(RULE[1], RULE[2], RULE[3], 1)
  rule:ClearAllPoints(); rule:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -y); rule:SetSize(W, 1); rule:Show()
  y = y + 1
  -- (the checks find the title as its line, and its dots in c.pips)
  c.line = { key = "tiertitle", title = name:GetText(), sub = set.tier, right = cnt:GetText() }
  r.h = y + sz(10)
  r:Show()
  return n
end

-- ---------------------------------------------------------------------------
-- The pieces: a tile each, in the character sheet's order (head to toe, then the weapons), the tiles Where to go had
-- (the user's ask, 2026-12-05: "The second screenshot needs to get the card shape treatment as well"; of the mockup on
-- the Gear canvas, its "Tier Sets: Piece by Piece" page, they picked A). A tile: the slot and where you stand with it
-- (Equipped, In your bags; BoE on one the Auction House has too), the icon and the name, then how you get it: on Tier
-- 0.5 the quest that gives it and its number in the chain, else the dungeon and, under it, who drops it there and how
-- often. A piece you have is green: worn, in your bags or bank, or turned in for its Tier 0.5 one. Its icon shows the
-- item's tooltip.
-- ---------------------------------------------------------------------------
local WORN_BG, WORN_EDGE, WORN_HAIR, WORN_WHO = { 0.075, 0.125, 0.059 }, { 0.184, 0.42, 0.227 }, { 0.141, 0.251, 0.122 }, { 0.561, 0.722, 0.58 }
local function tileOf(set, inv, pc, sel)
  local BP = RG.BisPage
  local name, _, q = BP.itemTexts(pc.id, pc.g)
  local worn = haveIt(pc)   -- (green: yours, worn or not)
  local st = STATE[pc.state] or STATE.missing
  local okW, where = pcall(RG.TierWhere, pc.id, pc.g)
  where = okW and where or { places = {} }
  local up = upgradedLine(pc)
  local line = up or (RG.TierLine and RG.TierLine(where)) or ""
  local whoC = worn and WORN_WHO or nil
  local srcs, classic, boe = {}, false, false
  local hand = set.chain and RG.T05HandIn and RG.T05HandIn(inv)
  if up then
    srcs[1] = { who = up, whoColor = whoC }
  elseif hand then
    srcs[1] = { who = hand.name, full = hand.name .. ", quest " .. hand.at .. " of " .. hand.total, right = "Quest " .. hand.at,
      whoColor = whoC, rightColor = worn and GREENC or nil }
  else
    -- where it drops: the dungeon (or the place) on a line of its own, then who drops it there and how often under it
    -- (the user's ask of 2026-12-05: "putting the dungeon first and then the NPC and the drop % chance on a line below
    -- it"). The likeliest two; the Auction House only when nothing else has it, else a BoE tag says so.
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
    local groups, byPlace = {}, {}
    for j = 1, min(2, #list) do
      local p = list[j].p
      if p.kind == "ah" then
        srcs[#srcs + 1] = { who = "Auction House", whoColor = whoC }
      else
        local place = tostring(p.place or "")
        local g = byPlace[place]
        if not g then g = { place = place, lines = {} }; byPlace[place] = g; groups[#groups + 1] = g end
        local who = (p.kind == "world" and "Any creature") or (p.kind == "trash" and "Its other creatures") or tostring(p.who)
        local ch = RG.TierChance and RG.TierChance(p.chance) or nil
        if ch then classic = true end
        g.lines[#g.lines + 1] = { who = who, full = (p.kind == "world" and tostring(p.who) or who) .. ", " .. place, right = ch }
      end
    end
    for _, g in ipairs(groups) do
      srcs[#srcs + 1] = { who = g.place, whoColor = whoC, tight = true, noTip = true }
      for _, l in ipairs(g.lines) do srcs[#srcs + 1] = { who = l.who, full = l.full, right = l.right, whoColor = whoC or DIM } end
    end
    boe = ah and #groups > 0 and pc.state == "missing"
  end
  if #srcs == 0 then srcs[1] = { who = line } end
  local tag, tagColor
  if pc.state ~= "missing" then tag, tagColor = st[2], (worn and GREENC or AMBERC) end
  local id = pc.id
  local picked = (sel and sel.id == id) and true or false
  return { id = id, name = name, nameColor = BP.qColor(q), icon = RG.ItemIcon and RG.ItemIcon(id) or 134400, slot = LABEL[inv],
    slotColor = worn and GREENC or nil, tag = tag, tagColor = tagColor, bg = worn and WORN_BG or nil, edge = worn and WORN_EDGE or nil,
    hair = worn and WORN_HAIR or nil, picked = picked, srcs = srcs, classic = classic, boe = boe,
    pick = function() S().tierOpen, S().tierOpenAt = id, nil; refresh() end,
    -- (the checks find a piece as its line: its name, where and who, and where you stand with it)
    line = { key = "tierpiece", itemID = id, title = name, sub = line, picked = picked,
      right = (pc.state == "token" and "Token in your bags: hand it in") or st[2] } }
end
local function tilesRow(n, set, pieces)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "tiertiles", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local sel = selectedPiece(set, pieces)
  local tiles = {}
  for _, col in ipairs({ LEFT, RIGHT, WEAPONS }) do
    for _, inv in ipairs(col) do if pieces[inv] then tiles[#tiles + 1] = tileOf(set, inv, pieces[inv], sel) end end
  end
  local h = RG.TierTileGrid and RG.TierTileGrid(k, c, tiles, sz(2), W) or 0
  for j = #tiles + 1, #c.items do c.items[j]:Hide() end
  r.h = h + sz(6)
  r:Show()
  return n
end

-- ---------------------------------------------------------------------------
-- Tier 0.5's quest chain, under the tiles (the user's ask of 2026-12-05: "the quest chain line looks bad ... should be
-- below the gear cards and clicking it should expand the whole quest line? Have each quest line that matters show what
-- it gives ... list out requirements of each"; A of the mockup). Its heading says how far along you are and the gold
-- still to pay, with Show all / Fold. Under it a bar of its quests, each hand-in's pieces over the quest that gives
-- them, and the quest you're on, with Guide me. Opened: the whole line in four stages, a hand-in each, every quest with
-- who to see, the dungeons it takes you into, what it needs (your Tier 0 pieces, what to bring, what to do, gold) and
-- what it gives. The words are GearChain.lua's RG.T05ChainView.
-- ---------------------------------------------------------------------------
local CC = {
  doneDisc = { 0.114, 0.227, 0.133 }, doneEdge = { 0.31, 0.604, 0.361 }, tick = { 0.561, 0.878, 0.627 },
  ring = { 0.847, 0.71, 0.416 }, dot = { 0.96, 0.82, 0.45 }, todo = { 0.353, 0.275, 0.133 },
  segDone = { 0.847, 0.71, 0.416 }, segNow = { 0.96, 0.82, 0.45 }, segHand = { 0.29, 0.22, 0.094 }, segTodo = { 0.18, 0.129, 0.075 },
  nowBg = { 0.165, 0.114, 0.063 }, handBg = { 0.09, 0.063, 0.039 }, hair = { 0.141, 0.102, 0.063 }, brass = { 0.847, 0.71, 0.416 },
  chipBg = { 0.086, 0.059, 0.039 }, chipEdge = { 0.227, 0.165, 0.086 }, goldBg = { 0.122, 0.086, 0.043 }, goldEdge = { 0.42, 0.322, 0.149 },
  taskEdge = { 0.29, 0.22, 0.094 }, haveBg = { 0.071, 0.125, 0.059 }, haveEdge = { 0.184, 0.42, 0.227 }, nextEdge = { 0.659, 0.522, 0.251 },
  chipT = { 0.89, 0.839, 0.741 }, doneT = { 0.541, 0.478, 0.353 }, taskT = { 0.804, 0.749, 0.624 }, goldT = { 0.96, 0.82, 0.45 },
  coin = { 0.914, 0.769, 0.416 }, coinEdge = { 0.604, 0.478, 0.204 }, where = { 0.659, 0.596, 0.478 }, whereDone = { 0.49, 0.424, 0.306 },
  numDone = { 0.42, 0.353, 0.227 }, tagT = { 0.69, 0.62, 0.478 }, tagEdge = { 0.29, 0.22, 0.094 }, rule = { 0.227, 0.165, 0.086 },
}
local CLEAR = { 0, 0, 0, 0 }
local WHITE8 = "Interface\\Buttons\\WHITE8X8"
local ARROW = MEDIA .. "Icons\\Arrow"
local DOT = "  \194\183  "
local function boxed(f, bg, edge)
  if not f.rgBoxed then
    f:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
    f.rgBoxed = true
  end
  f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1); f:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4] or 1)
end
local function tex(c, key, layer)
  local t = c[key]
  if not t then t = c:CreateTexture(nil, layer or "ARTWORK"); c[key] = t end
  t:Show()
  return t
end
local function hideKey(c, key) if c[key] then c[key]:Hide() end end
local function textW(fs) return math.ceil(fs:GetStringWidth() or 0) end
-- a frame's tooltip: self.tipFn(GameTooltip) fills it
local function tipEnter(self)
  if not self.tipFn then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  self.tipFn(GameTooltip)
  GameTooltip:Show()
end
local function withTip(f)
  f:EnableMouse(true)
  f:SetScript("OnEnter", tipEnter)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return f
end
-- (opened, the list is the quests left; the done ones open with a button of their own: the user's ask of 2026-12-15,
-- "most of the time you are going to want to unfold it to see the quests you have left". Folding closes both.)
local function toggleChain()
  S().tierChainOpen = not S().tierChainOpen
  if not S().tierChainOpen then S().tierChainPast = nil end
  refresh()
end
local function togglePast() S().tierChainPast = not S().tierChainPast; refresh() end
-- what Show opens: the quests left (the one you're on and after), or the whole chain when none or all are done
local function openWords(view)
  local left = view.total - view.done
  if view.done == 0 or left <= 0 then return "Show all " .. view.total .. " quests" end
  return "Show " .. left .. (left == 1 and " quest left" or " quests left")
end
local function arrowLit(wp) return wp and RG.ArrowTarget and RG.ArrowTarget(wp) and RG.Opt and RG.Opt("arrow") and true or false end
local function follow(wp, name) if wp and RG.Follow then RG.Follow({ wp[1], wp[2], wp[3], wp[4] or name }) end end
-- an item's icon as a small button: the item's own tooltip, its edge in its quality's colour
local function itemIconButton(c, pool, i)
  c[pool] = c[pool] or {}
  local b = c[pool][i]
  if not b then
    b = CreateFrame("Button", nil, c)
    b.edge = b:CreateTexture(nil, "ARTWORK"); b.edge:SetAllPoints(b)
    b.icon = b:CreateTexture(nil, "OVERLAY"); b.icon:SetPoint("TOPLEFT", 1, -1); b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b:SetScript("OnEnter", function(self)
      if not self.itemID then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(self.itemID)
      if self.note then GameTooltip:AddLine(self.note, DIM[1], DIM[2], DIM[3], true) end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    c[pool][i] = b
  end
  return b
end
local function paintIcon(b, id, size, edge, dim)
  b.itemID = id
  b:SetSize(size, size)
  b.edge:SetColorTexture(edge[1], edge[2], edge[3], 1)
  b.icon:SetTexture((RG.ItemIcon and RG.ItemIcon(id)) or 134400)
  local k = dim and 0.55 or 1
  b.icon:SetVertexColor(k, k, k, 1)
  b:Show()
end
local function qualityEdge(id)
  local _, _, q = RG.BisPage.itemTexts(id)
  return RG.BisPage.qColor(q) or DIM
end

-- The heading: QUEST CHAIN, how far along you are, the gold still to pay; Show all / Fold at the right; a rule under it
local function chainHead(n, view)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "tierchainhead", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local open = S().tierChainOpen and true or false
  local top = sz(18)
  local bh = max(18, sz(21))
  local mid = top + floor(bh / 2)
  local lab = fontString(c, "lab")
  RG.UIFontLabel(lab, sz(11.5)); lab:SetWordWrap(false); lab:SetTextColor(TITLE[1], TITLE[2], TITLE[3], 1); lab:SetText("QUEST CHAIN")
  local all = view.done >= view.total
  local cnt = fontString(c, "cnt")
  RG.UIFont(cnt, sz(11.5)); cnt:SetWordWrap(false)
  cnt:SetText(all and ("All " .. view.total .. " done") or (view.done .. " of " .. view.total .. " done"))
  local cc = all and GREENC or DIM
  cnt:SetTextColor(cc[1], cc[2], cc[3], 1)
  -- Show all / Fold
  local fb = c.fold
  if not fb then
    fb = CreateFrame("Button", nil, c, "BackdropTemplate")
    fb.t = fb:CreateFontString(nil, "OVERLAY")
    local hl = fb:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 0.92, 0.65, 0.1)
    fb:SetScript("OnClick", toggleChain)
    c.fold = fb
  end
  boxed(fb, CLEAR, k.T.edge)
  RG.UIFontHead(fb.t, sz(11.5)); fb.t:SetText(open and "Fold" or openWords(view)); fb.t:SetTextColor(k.T.subT[1], k.T.subT[2], k.T.subT[3], 1)
  fb.t:ClearAllPoints(); fb.t:SetPoint("CENTER", fb, "CENTER", 0, 0)
  local fw = textW(fb.t) + sz(20)
  fb:SetSize(fw, bh); fb:ClearAllPoints(); fb:SetPoint("RIGHT", c, "TOPRIGHT", 0, -mid); fb:Show()
  fb.line = { key = "tierchainfold", title = fb.t:GetText() }
  -- the gold still to pay (its tooltip: which quests), when the room is there
  local gold = c.gold
  if not gold then
    gold = withTip(CreateFrame("Frame", nil, c, "BackdropTemplate"))
    gold.coin = gold:CreateTexture(nil, "ARTWORK"); gold.coin:SetTexture(MEDIA .. "Disc")
    gold.t = gold:CreateFontString(nil, "OVERLAY")
    c.gold = gold
  end
  local lw, cw = textW(lab), textW(cnt)
  -- what's left to pay of the whole chain's cost (the gold it takes and the Auction House's prices: the user's pick of
  -- 2026-12-06), "~" for a figure with a price in it, "+" when something has no price yet
  local G = RG.T05Gold
  local function fig(cost, est, unpriced)
    if (cost or 0) <= 0 then return (unpriced or 0) > 0 and "?" or nil end
    return (est and "~" or "") .. G(cost) .. ((unpriced or 0) > 0 and "+" or "")
  end
  local leftFig = fig(view.costLeft, view.estLeft, view.unpricedLeft)
  local allFig = fig(view.costAll, view.est, view.unpricedAll)
  local goldText
  if leftFig and allFig and (view.costLeft ~= view.costAll or view.unpricedLeft ~= view.unpricedAll) then goldText = leftFig .. " left of " .. allFig
  elseif leftFig then goldText = leftFig .. " to pay"
  elseif allFig then goldText = allFig .. " in all" end
  local gw = 0
  if goldText then
    RG.UIFont(gold.t, sz(11)); gold.t:SetText(goldText); gold.t:SetTextColor(CC.goldT[1], CC.goldT[2], CC.goldT[3], 1)
    local csz = max(7, sz(9))
    gw = sz(7) + csz + sz(5) + textW(gold.t) + sz(8)
  end
  local showGold = goldText and (lw + sz(10) + cw + sz(12) + gw + sz(12) + fw <= W)
  if showGold then
    local csz = max(7, sz(9))
    boxed(gold, CC.goldBg, CC.goldEdge)
    gold.coin:SetSize(csz, csz); gold.coin:SetVertexColor(CC.coin[1], CC.coin[2], CC.coin[3], 1)
    gold.coin:ClearAllPoints(); gold.coin:SetPoint("LEFT", gold, "LEFT", sz(7), 0)
    gold.t:ClearAllPoints(); gold.t:SetPoint("LEFT", gold.coin, "RIGHT", sz(5), 0)
    gold:SetSize(gw, max(16, sz(19)))
    local parts = view.costParts or {}
    gold.tipFn = function(tt)
      tt:SetText(goldText, CC.goldT[1], CC.goldT[2], CC.goldT[3])
      tt:AddLine("The gold the quests take, the Hallowed Brazier's price at the Argent Dawn, and the Auction House's price of everything they want from there", DIM[1], DIM[2], DIM[3], true)
      if #parts > 0 then tt:AddLine(" ") end
      for _, p in ipairs(parts) do tt:AddDoubleLine(p.i .. ". " .. p.name, fig(p.cost, p.est, p.unpriced) or "", 1, 1, 1, CC.goldT[1], CC.goldT[2], CC.goldT[3]) end
      if allFig and leftFig ~= allFig then tt:AddLine(" "); tt:AddDoubleLine("The whole chain", allFig, DIM[1], DIM[2], DIM[3], CC.goldT[1], CC.goldT[2], CC.goldT[3]) end
      if (view.unpricedLeft or 0) > 0 then
        tt:AddLine(" ")
        tt:AddLine(view.unpricedLeft .. (view.unpricedLeft == 1 and " item has" or " items have") .. " no price yet: open the Auction House and Waypath+ checks them.", DIM[1], DIM[2], DIM[3], true)
      end
    end
    gold:Show()
  else gold:Hide() end
  lab:ClearAllPoints(); lab:SetPoint("LEFT", c, "TOPLEFT", 0, -mid)
  cnt:ClearAllPoints(); cnt:SetPoint("LEFT", lab, "RIGHT", sz(10), 0)
  if showGold then gold:ClearAllPoints(); gold:SetPoint("LEFT", cnt, "RIGHT", sz(12), 0) end
  local y = top + bh + sz(7)
  local rule = tex(c, "rule")
  rule:SetColorTexture(RULE[1], RULE[2], RULE[3], 1); rule:ClearAllPoints(); rule:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -y); rule:SetSize(W, 1)
  local nx = view.rows[view.done + 1]
  c.line = { key = "tierchain", title = "Quest chain: " .. view.done .. " of " .. view.total .. " done", sub = nx and nx.name or "All done",
    right = goldText }
  r.h = y + 1
  r:Show()
  return n
end

-- The bar: a segment a quest (the done ones gold, the one you're on ringed), each hand-in's pieces over its segment and
-- its number under it. A click opens or folds the list; a segment's tooltip names its quest.
local function chainBar(n, view)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "tierchainbar", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local open = S().tierChainOpen and true or false
  local total = view.total
  local gap = max(2, sz(3))
  local segW = (W - (total - 1) * gap) / total
  local top = sz(12)
  local segH, handH = max(5, sz(6)), max(8, sz(10))
  local handAt = {}
  for si, s in ipairs(view.stages) do handAt[s.to] = si end
  local xs = {}
  for i = 1, total do
    local x = floor((i - 1) * (segW + gap) + 0.5)
    xs[i] = { x = x, w = max(2, floor(i * (segW + gap) - gap + 0.5) - x) }
  end
  -- each hand-in's pieces, centred over its segment (the first at the left edge, the last at the right): as big as
  -- the room between the hand-ins lets them be, so a narrow window shrinks them rather than piling them up
  local groups = {}
  for si, s in ipairs(view.stages) do
    local row = view.rows[s.to]
    local pieces = {}
    for _, g in ipairs(row and row.gives or {}) do if g.kind == "piece" then pieces[#pieces + 1] = g end end
    local seg = xs[s.to]
    if seg then groups[#groups + 1] = { si = si, s = s, row = row, pieces = pieces, cx = seg.x + floor(seg.w / 2) } end
  end
  local function place(isz, ig)
    local fits = true
    for gi, g in ipairs(groups) do
      g.cw = #g.pieces * isz + max(0, #g.pieces - 1) * ig
      g.left = min(max(0, g.cx - floor(g.cw / 2)), W - g.cw)
      if g.si == 1 then g.left = 0 elseif g.si == #view.stages then g.left = W - g.cw end
      local prev = groups[gi - 1]
      if prev and g.left < prev.left + prev.cw + ig then fits = false end
    end
    return fits
  end
  local isz = max(22, sz(30))
  local ig = sz(4)
  while not place(isz, ig) and isz > 14 do isz = isz - 2; ig = max(2, floor(isz / 8)) end
  local barY = top + isz + sz(8)
  c.segs = c.segs or {}
  for i = 1, total do
    local row = view.rows[i]
    local sb = c.segs[i]
    if not sb then
      sb = withTip(CreateFrame("Button", nil, c))
      sb.t = sb:CreateTexture(nil, "ARTWORK")
      sb:SetScript("OnClick", toggleChain)
      c.segs[i] = sb
    end
    local x, w = xs[i].x, xs[i].w
    local hand = handAt[i]
    local h = hand and handH or segH
    local col = (row.state == "done" and CC.segDone) or (row.state == "now" and CC.segNow) or (hand and CC.segHand) or CC.segTodo
    sb:SetSize(w, handH + sz(8)); sb:ClearAllPoints(); sb:SetPoint("TOPLEFT", c, "TOPLEFT", x, -(barY - sz(4)))
    sb.t:ClearAllPoints(); sb.t:SetPoint("LEFT", sb, "LEFT", 0, 0); sb.t:SetSize(w, h); sb.t:SetColorTexture(col[1], col[2], col[3], 1)
    local stateWord = (row.state == "done" and "Done") or (row.state == "now" and (row.inLog and "In your log" or "Next")) or nil
    sb.tipFn = function(tt)
      tt:SetText("Quest " .. i .. ": " .. row.name, 1, 1, 1)
      if stateWord then tt:AddLine(stateWord, DIM[1], DIM[2], DIM[3]) end
      tt:AddLine(" ")
      tt:AddLine("Click: " .. (open and "fold the list" or ((view.done == 0 or view.done >= total) and "every quest of the chain" or "the quests left")), TITLE[1], TITLE[2], TITLE[3])
    end
    sb.line = { key = "tierseg", n = i, title = row.name, state = row.state }
    sb:Show()
  end
  for i = total + 1, #c.segs do c.segs[i]:Hide() end
  -- (the quest you're on: a ring around its segment)
  local nowI = view.done + 1
  local ring = c.ring
  if not ring then ring = CreateFrame("Frame", nil, c, "BackdropTemplate"); c.ring = ring end
  if xs[nowI] then
    local h = handAt[nowI] and handH or segH
    boxed(ring, CLEAR, CC.ring)
    ring:SetSize(xs[nowI].w + 4, h + 4); ring:ClearAllPoints(); ring:SetPoint("LEFT", c, "TOPLEFT", xs[nowI].x - 2, -(barY - sz(4) + floor((handH + sz(8)) / 2)))
    ring:Show()
  else ring:Hide() end
  -- each hand-in's pieces over its segment, its number under it ("Quest 17"; just "17" where the words would run
  -- into each other)
  c.marks = c.marks or {}
  local labY = barY + handH + sz(7)
  local ic = 0
  for _, g in ipairs(groups) do
    local done = g.row.state == "done"
    for j, piece in ipairs(g.pieces) do
      ic = ic + 1
      local b = itemIconButton(c, "icons", ic)
      paintIcon(b, piece.id, isz, done and CC.doneEdge or qualityEdge(piece.id), false)
      b.note = g.row.name .. ", quest " .. g.s.to .. " of " .. view.total .. (done and ": handed in" or "")
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", g.left + (j - 1) * (isz + ig), -top)
    end
  end
  local function labels(long)
    local fits, prevR = true, nil
    for gi, g in ipairs(groups) do
      local lab = c.marks[gi]
      if not lab then lab = c:CreateFontString(nil, "OVERLAY"); lab:SetWordWrap(false); c.marks[gi] = lab end
      RG.UIFont(lab, sz(10)); lab:SetText((long and "Quest " or "") .. g.s.to)
      local lw = textW(lab)
      local lx = min(max(0, g.cx - floor(lw / 2)), W - lw)
      if g.si == 1 then lx = 0 elseif g.si == #view.stages then lx = W - lw end
      if prevR and lx < prevR + sz(6) then fits = false end
      prevR = lx + lw
      g.lx = lx
    end
    return fits
  end
  if not labels(true) then labels(false) end
  for gi, g in ipairs(groups) do
    local lab = c.marks[gi]
    local lc = (g.row.state == "done") and GREENC or MUTE
    lab:SetTextColor(lc[1], lc[2], lc[3], 1)
    lab:ClearAllPoints(); lab:SetPoint("TOPLEFT", c, "TOPLEFT", g.lx, -labY); lab:Show()
  end
  for j = ic + 1, #(c.icons or {}) do c.icons[j]:Hide() end
  for j = #groups + 1, #c.marks do c.marks[j]:Hide() end
  c.line = { key = "tierchainbar", title = "bar", segs = total }
  r.h = labY + max(10, sz(12)) + sz(4)
  r:Show()
  return n
end

-- A stage's heading: STAGE 2 · HANDS AND WAIST, its quests and how many are done, a rule under it
local function stageRow(n, view, si)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "tierstage", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local s = view.stages[si]
  local top = sz(16)
  local lab = fontString(c, "lab")
  RG.UIFontLabel(lab, sz(10.5)); lab:SetWordWrap(false); lab:SetTextColor(TITLE[1], TITLE[2], TITLE[3], 1)
  lab:SetText(("Stage " .. si .. DOT .. s.name):upper())
  local cnt = fontString(c, "cnt")
  RG.UIFont(cnt, sz(11)); cnt:SetWordWrap(false)
  local range = (s.from == s.to) and ("Quest " .. s.from) or ("Quests " .. s.from .. "\226\128\147" .. s.to)
  local all = s.done >= s.count
  cnt:SetText(range .. DOT .. (all and "done" or (s.done .. " of " .. s.count .. " done")))
  local cc = all and GREENC or DIM
  cnt:SetTextColor(cc[1], cc[2], cc[3], 1)
  local lh = max(10, math.ceil(lab:GetStringHeight() or 12))
  lab:ClearAllPoints(); lab:SetPoint("TOPLEFT", c, "TOPLEFT", sz(2), -top)
  cnt:ClearAllPoints(); cnt:SetPoint("RIGHT", c, "TOPRIGHT", 0, -(top + floor(lh / 2)))
  cnt:SetShown(textW(lab) + sz(16) + textW(cnt) <= W)
  local y = top + lh + sz(7)
  local rule = tex(c, "rule")
  rule:SetColorTexture(CC.rule[1], CC.rule[2], CC.rule[3], 1); rule:ClearAllPoints(); rule:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -y); rule:SetSize(W, 1)
  c.line = { key = "tierstage", title = lab:GetText(), right = cnt:GetText() }
  r.h = y + 1
  r:Show()
  return n
end

-- lays out boxes (each { w, h, put = function(x, y) }) a line at a time from x0, y0, at most maxW wide; each box
-- centred on its line. Returns where the last line ends.
local function flow(boxes, x0, y0, maxW, gx, gy)
  local lines, line, lw = {}, nil, 0
  for _, b in ipairs(boxes) do
    if not line or (lw + gx + b.w > maxW and #line > 0) then
      line = {}; lines[#lines + 1] = line; lw = -gx
    end
    line[#line + 1] = b; lw = lw + gx + b.w
  end
  local y = y0
  for li, l in ipairs(lines) do
    local lh = 0
    for _, b in ipairs(l) do lh = max(lh, b.h) end
    local x = x0
    for _, b in ipairs(l) do b.put(x, y + floor((lh - b.h) / 2)); x = x + b.w + gx end
    y = y + lh + (li < #lines and gy or 0)
  end
  return y
end
-- a chip: what a quest needs (an item, one of your Tier 0 pieces with a tick when you have it, something to do, gold)
local function chipFrame(c, i)
  c.chips = c.chips or {}
  local f = c.chips[i]
  if not f then
    f = withTip(CreateFrame("Frame", nil, c, "BackdropTemplate"))
    f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    f.iconEdge = f:CreateTexture(nil, "BORDER")
    f.coin = f:CreateTexture(nil, "ARTWORK"); f.coin:SetTexture(MEDIA .. "Disc")
    f.t = f:CreateFontString(nil, "OVERLAY"); f.t:SetWordWrap(false)
    f.prog = f:CreateFontString(nil, "OVERLAY"); f.prog:SetWordWrap(false)
    f.price = f:CreateFontString(nil, "OVERLAY"); f.price:SetWordWrap(false)
    f.tick = f:CreateTexture(nil, "OVERLAY"); f.tick:SetTexture(MEDIA .. "Check")
    c.chips[i] = f
  end
  return f
end
local function paintChip(f, ch, state, first, maxW)
  local done = state == "done"
  local h = max(18, sz(21))
  local bg, edge, tc = CC.chipBg, CC.chipEdge, done and CC.doneT or CC.chipT
  if ch.kind == "task" then bg, edge, tc = CLEAR, CC.taskEdge, done and CC.doneT or CC.taskT
  elseif ch.kind == "gold" then bg, edge, tc = done and CC.chipBg or CC.goldBg, done and CC.chipEdge or CC.goldEdge, done and CC.doneT or CC.goldT
  elseif ch.kind == "piece" then
    tc = done and { 0.435, 0.561, 0.706 } or { 0.29, 0.58, 0.894 }
    if ch.have and not done then bg, edge = CC.haveBg, CC.haveEdge end
  end
  if ch.done then bg, edge = CC.haveBg, CC.haveEdge end
  if first and state == "now" and not ch.done and ch.kind == "item" then edge = CC.nextEdge end
  boxed(f, bg, edge)
  local x = sz(8)
  f.icon:Hide(); f.iconEdge:Hide(); f.coin:Hide(); f.tick:Hide(); f.prog:Hide(); f.price:Hide()
  if ch.kind == "piece" and ch.id then
    local isz = max(12, sz(15))
    f.iconEdge:SetSize(isz + 2, isz + 2); f.iconEdge:SetColorTexture(0.173, 0.412, 0.69, 1)
    f.iconEdge:ClearAllPoints(); f.iconEdge:SetPoint("LEFT", f, "LEFT", sz(3), 0); f.iconEdge:Show()
    f.icon:SetTexture(ch.icon or 134400); f.icon:SetSize(isz, isz); f.icon:ClearAllPoints(); f.icon:SetPoint("CENTER", f.iconEdge, "CENTER", 0, 0); f.icon:Show()
    x = sz(3) + isz + 2 + sz(6)
  elseif ch.kind == "gold" then
    local csz = max(7, sz(9))
    f.coin:SetSize(csz, csz); f.coin:SetVertexColor(CC.coin[1], CC.coin[2], CC.coin[3], 1)
    f.coin:ClearAllPoints(); f.coin:SetPoint("LEFT", f, "LEFT", sz(7), 0); f.coin:Show()
    x = sz(7) + csz + sz(5)
  end
  RG.UIFont(f.t, sz(11)); f.t:SetText(ch.text or ""); f.t:SetTextColor(tc[1], tc[2], tc[3], 1)
  f.t:SetWidth(0)
  f.t:ClearAllPoints(); f.t:SetPoint("LEFT", f, "LEFT", x, 0)
  local tw = textW(f.t)
  local w = x + tw
  if ch.prog then
    RG.UIFont(f.prog, sz(11)); f.prog:SetText(ch.prog); f.prog:SetTextColor(MUTE[1], MUTE[2], MUTE[3], 1)
    f.prog:ClearAllPoints(); f.prog:SetPoint("LEFT", f.t, "RIGHT", sz(6), 0); f.prog:Show()
    w = w + sz(6) + textW(f.prog)
  end
  -- an item you can buy on the Auction House: what all the quest wants of it costs there, or "AH" with no price yet; a
  -- vendor's item (the Hallowed Brazier): its price
  if ch.ah or ch.vendor then
    local pc = ch.cost and (done and CC.doneT or CC.goldT) or MUTE
    RG.UIFont(f.price, sz(10.5)); f.price:SetText(ch.cost and RG.T05Gold(ch.cost) or "AH"); f.price:SetTextColor(pc[1], pc[2], pc[3], 1)
    f.price:ClearAllPoints(); f.price:SetPoint("LEFT", f, "LEFT", w + sz(7), 0); f.price:Show()
    w = w + sz(7) + textW(f.price)
  end
  if (ch.kind == "piece" and ch.have and not done) or ch.done then
    local tsz = max(9, sz(10))
    f.tick:SetSize(tsz, tsz); f.tick:SetVertexColor(GREENC[1], GREENC[2], GREENC[3], 1)
    f.tick:ClearAllPoints(); f.tick:SetPoint("LEFT", f, "LEFT", w + sz(5), 0); f.tick:Show()
    w = w + sz(5) + tsz
  end
  w = w + sz(8)
  -- (a chip too wide for its line is cut short, never runs out of the row)
  if w > maxW then
    local cut = w - maxW
    f.t:SetWidth(max(10, tw - cut)); w = maxW
  end
  f:SetSize(w, h)
  local tip = ch.tip
  local priceTip
  if ch.ah then
    local G = RG.T05Gold
    if not ch.cost then priceTip = "Auction House: no price yet. Open the Auction House and Waypath+ checks it."
    elseif (ch.need or 1) > 1 then priceTip = "Auction House: " .. G(ch.each) .. " each, " .. G(ch.cost) .. " for " .. ch.need
    else priceTip = "Auction House: " .. G(ch.cost) end
    if tip == "At the Auction House" then tip = nil end
  end
  f.tipFn = (tip or priceTip) and function(tt)
    tt:SetText(ch.text or "", 1, 1, 1)
    if tip then tt:AddLine(tip, DIM[1], DIM[2], DIM[3], true) end
    if priceTip then tt:AddLine(priceTip, CC.goldT[1], CC.goldT[2], CC.goldT[3], true) end
  end or nil
  return w, h
end

-- One quest of the chain, a row: a tick, a ring or an empty ring; its number; its name, who to see and the dungeons;
-- under them what it needs; at the right what it gives, or Guide me on the quest you're on
local function questRow(n, view, row)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "tierquest", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local st = row.state
  local now, done = st == "now", st == "done"
  local pieces, others = {}, {}
  for _, g in ipairs(row.gives) do if g.kind == "piece" then pieces[#pieces + 1] = g else others[#others + 1] = g end end
  local padL, padR, padT, padB = sz(10), sz(12), sz(9), sz(10)
  -- the right-hand column first: it decides the room the middle has
  local rightW, rightH = 0, 0
  local gl = fontString(c, "givesLab")
  gl:Hide()
  local gn = fontString(c, "givesNames")
  gn:Hide()
  local gi = fontString(c, "givesItems")
  gi:Hide()
  for _, b in ipairs(c.gicons or {}) do b:Hide() end
  local gb = c.guide
  if gb then gb:Hide() end
  local isz = max(22, sz(30))
  if #pieces > 0 or #others > 0 then
    RG.UIFontLabel(gl, sz(9)); gl:SetWordWrap(false); gl:SetText("GIVES"); gl:SetTextColor(MUTE[1], MUTE[2], MUTE[3], 1)
    rightW = textW(gl)
    rightH = max(8, math.ceil(gl:GetStringHeight() or 10))
    if #pieces > 0 then
      rightW = max(rightW, #pieces * isz + (#pieces - 1) * sz(4))
      local names = {}
      for _, g in ipairs(pieces) do names[#names + 1] = LABEL[g.slot] or g.name end
      RG.UIFont(gn, sz(10.5)); gn:SetWordWrap(false); gn:SetText(table.concat(names, DOT))
      local nc = done and GREENC or DIM
      gn:SetTextColor(nc[1], nc[2], nc[3], 1)
      rightW = max(rightW, textW(gn))
      rightH = rightH + sz(5) + isz + sz(4) + max(10, math.ceil(gn:GetStringHeight() or 12))
    end
    if #others > 0 then
      local names = {}
      for _, g in ipairs(others) do names[#names + 1] = g.name end
      local words = table.concat(names, others[1].choice and " or " or ", ")
      RG.UIFont(gi, sz(10.5)); gi:SetWordWrap(true); gi:SetJustifyH("RIGHT"); gi:SetText(words)
      gi:SetTextColor(INK[1], INK[2], INK[3], done and 0.6 or 1)
      local cap = sz(190)
      gi:SetWidth(0)
      local w = min(textW(gi), cap)
      gi:SetWidth(w)
      rightW = max(rightW, w)
      rightH = rightH + sz(4) + wrapHeight(gi, w)
    end
  end
  local wp = now and view.now and view.now.wp or nil
  if now and wp then
    if not gb then
      gb = CreateFrame("Button", nil, c, "BackdropTemplate")
      gb.icon = gb:CreateTexture(nil, "ARTWORK"); gb.icon:SetTexture(ARROW)
      gb.t = gb:CreateFontString(nil, "OVERLAY")
      local hl = gb:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 0.92, 0.65, 0.1)
      gb:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
      withTip(gb)
      c.guide = gb
    end
    local lit = arrowLit(wp)
    if lit then boxed(gb, { 0.847, 0.71, 0.416 }, { 0.94, 0.816, 0.541 }); gb.icon:SetVertexColor(0.23, 0.165, 0.07, 1)
    else boxed(gb, CLEAR, k.T.edge); gb.icon:SetVertexColor(TITLE[1], TITLE[2], TITLE[3], 1) end
    RG.UIFontHead(gb.t, sz(11.5)); gb.t:SetText(lit and "Guiding" or "Guide me")
    if lit then gb.t:SetTextColor(0.165, 0.114, 0.063, 1) else gb.t:SetTextColor(k.T.subT[1], k.T.subT[2], k.T.subT[3], 1) end
    local asz = max(9, sz(10))
    gb.icon:SetSize(asz, asz); gb.icon:ClearAllPoints(); gb.icon:SetPoint("LEFT", gb, "LEFT", sz(7), 0)
    gb.t:ClearAllPoints(); gb.t:SetPoint("LEFT", gb.icon, "RIGHT", sz(5), 0)
    local bw, bh = sz(7) + asz + sz(5) + textW(gb.t) + sz(9), max(18, sz(20))
    gb:SetSize(bw, bh)
    local step = RG.QuestNowWords and RG.QuestNowWords(view.now) or row.name
    gb.fn = function() follow(wp, row.name); refresh() end
    gb.tipFn = function(tt) tt:SetText("Now: " .. step, 1, 1, 1, 1, true); tt:AddLine(" "); tt:AddLine("Click: the arrow there", TITLE[1], TITLE[2], TITLE[3]) end
    gb.line = { key = "tierguide", title = row.name, sub = gb.t:GetText() }
    rightW = max(rightW, bw)
    rightH = (rightH > 0 and (rightH + sz(8)) or 0) + bh
  end
  -- the state and the number
  local ssz = max(12, sz(14))
  local numW = sz(22)
  local midX = padL + ssz + sz(9) + numW + sz(10)
  local midW = W - midX - padR - (rightW > 0 and (rightW + sz(16)) or 0)
  -- the first line(s): its name, who to see, the dungeons
  local nm = fontString(c, "name")
  RG.UIFontSemi(nm, sz(12.5)); nm:SetText(row.name); nm:SetWordWrap(true)
  local ncol = (done and MUTE) or (now and TITLE) or INK
  nm:SetTextColor(ncol[1], ncol[2], ncol[3], 1)
  local wh = fontString(c, "where")
  RG.UIFont(wh, sz(11.5)); wh:SetText(row.where or ""); wh:SetWordWrap(true)
  local wcol = done and CC.whereDone or CC.where
  wh:SetTextColor(wcol[1], wcol[2], wcol[3], 1)
  local boxes = {}
  local function textBox(fs)
    fs:SetWidth(0)
    local w = textW(fs)
    if w > midW then fs:SetWidth(midW); w = midW else fs:SetWidth(w + 1) end
    local h = math.ceil(wrapHeight(fs, w))
    fs:SetHeight(h)
    boxes[#boxes + 1] = { w = w, h = h, put = function(x, y) fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", c, "TOPLEFT", x, -y) end }
  end
  textBox(nm)
  -- what the quest costs, beside its name (the user's pick of 2026-12-06): its gold and the Auction House's prices,
  -- "~" for a figure with a price in it, "+" when something has no price yet; its tooltip says what's in it
  local ct = c.costTag
  if not ct then
    ct = withTip(CreateFrame("Frame", nil, c))
    ct.coin = ct:CreateTexture(nil, "ARTWORK"); ct.coin:SetTexture(MEDIA .. "Disc")
    ct.t = ct:CreateFontString(nil, "OVERLAY"); ct.t:SetWordWrap(false)
    c.costTag = ct
  end
  local costFig
  if (row.cost or 0) > 0 then costFig = (row.est and "~" or "") .. RG.T05Gold(row.cost) .. ((row.unpriced or 0) > 0 and "+" or "")
  elseif (row.unpriced or 0) > 0 then costFig = "AH" end
  if costFig then
    local csz = max(7, sz(9))
    local tc = (done and CC.doneT) or ((row.cost or 0) > 0 and CC.goldT) or MUTE
    ct.coin:SetSize(csz, csz); ct.coin:SetVertexColor(CC.coin[1], CC.coin[2], CC.coin[3], done and 0.5 or 1)
    ct.coin:ClearAllPoints(); ct.coin:SetPoint("LEFT", ct, "LEFT", 0, 0)
    RG.UIFont(ct.t, sz(11)); ct.t:SetText(costFig); ct.t:SetTextColor(tc[1], tc[2], tc[3], 1)
    ct.t:ClearAllPoints(); ct.t:SetPoint("LEFT", ct.coin, "RIGHT", sz(4), 0)
    local cw, chh = csz + sz(4) + textW(ct.t), max(12, sz(15))
    ct:SetSize(cw, chh); ct:Show()
    local bits = row.costBits or {}
    ct.tipFn = function(tt)
      tt:SetText(row.name .. ": " .. costFig, 1, 1, 1)
      for _, b in ipairs(bits) do tt:AddLine(b, DIM[1], DIM[2], DIM[3], true) end
      if (row.unpriced or 0) > 0 then tt:AddLine("Open the Auction House and Waypath+ checks the prices it hasn't got.", MUTE[1], MUTE[2], MUTE[3], true) end
    end
    boxes[#boxes + 1] = { w = cw, h = chh, put = function(x, y) ct:ClearAllPoints(); ct:SetPoint("TOPLEFT", c, "TOPLEFT", x, -y) end }
  else ct:Hide() end
  if (row.where or "") ~= "" then textBox(wh) else wh:Hide() end
  c.tags = c.tags or {}
  for ti, t in ipairs(row.tags or {}) do
    local f = c.tags[ti]
    if not f then f = CreateFrame("Frame", nil, c, "BackdropTemplate"); f.t = f:CreateFontString(nil, "OVERLAY"); f.t:SetPoint("CENTER", 0, 0); c.tags[ti] = f end
    boxed(f, CLEAR, CC.tagEdge)
    RG.UIFontSemi(f.t, sz(8.5)); f.t:SetText(t:upper()); f.t:SetTextColor(CC.tagT[1], CC.tagT[2], CC.tagT[3], done and 0.6 or 1)
    local fw, fh = min(midW, textW(f.t) + sz(10)), max(13, sz(15))
    f:SetSize(fw, fh); f:Show()
    boxes[#boxes + 1] = { w = fw, h = fh, put = function(x, y) f:ClearAllPoints(); f:SetPoint("TOPLEFT", c, "TOPLEFT", x, -y) end }
  end
  for ti = #(row.tags or {}) + 1, #c.tags do c.tags[ti]:Hide() end
  local y = flow(boxes, midX, padT, midW, sz(9), sz(3))
  -- (the state and the number sit on the name's first line)
  local nameMid = padT + floor(min(boxes[1].h, max(12, sz(15))) / 2)
  -- what it needs: a chip each (on the quest you're on, the first thing still to get is edged in brass)
  local chips = {}
  local firstOpen
  for ci, ch in ipairs(row.needs or {}) do if not firstOpen and ch.kind == "item" and not ch.done then firstOpen = ci end end
  for ci, ch in ipairs(row.needs or {}) do
    local f = chipFrame(c, ci)
    local w, h = paintChip(f, ch, st, ci == firstOpen, midW)
    f:Show()
    chips[#chips + 1] = { w = w, h = h, put = function(x, yy) f:ClearAllPoints(); f:SetPoint("TOPLEFT", c, "TOPLEFT", x, -yy) end }
  end
  for ci = #(row.needs or {}) + 1, #(c.chips or {}) do c.chips[ci]:Hide() end
  if #chips > 0 then y = flow(chips, midX, y + sz(7), midW, sz(6), sz(6)) end
  -- the state and the number, on the name's line
  local disc, mark = tex(c, "disc", "ARTWORK"), tex(c, "mark", "OVERLAY")
  disc:SetSize(ssz, ssz); disc:ClearAllPoints(); disc:SetPoint("CENTER", c, "TOPLEFT", padL + floor(ssz / 2), -nameMid)
  mark:ClearAllPoints(); mark:SetPoint("CENTER", disc, "CENTER", 0, 0)
  if done then
    disc:SetTexture(MEDIA .. "Disc"); disc:SetVertexColor(CC.doneDisc[1], CC.doneDisc[2], CC.doneDisc[3], 1)
    mark:SetTexture(MEDIA .. "Check"); mark:SetSize(ssz - 4, ssz - 4); mark:SetVertexColor(CC.tick[1], CC.tick[2], CC.tick[3], 1)
  elseif now then
    disc:SetTexture(MEDIA .. "Ring"); disc:SetVertexColor(CC.ring[1], CC.ring[2], CC.ring[3], 1)
    mark:SetTexture(MEDIA .. "Disc"); mark:SetSize(max(4, floor(ssz / 3)), max(4, floor(ssz / 3))); mark:SetVertexColor(CC.dot[1], CC.dot[2], CC.dot[3], 1)
  else
    disc:SetTexture(MEDIA .. "Ring"); disc:SetVertexColor(CC.todo[1], CC.todo[2], CC.todo[3], 1)
    mark:Hide()
  end
  local num = fontString(c, "num")
  -- (the body's figures: the title font's read 10 as "IO")
  RG.UIFontSemi(num, sz(12)); num:SetJustifyH("RIGHT"); num:SetWordWrap(false); num:SetWidth(numW); num:SetText(tostring(row.i))
  local ncc = (now and TITLE) or (done and CC.numDone) or MUTE
  num:SetTextColor(ncc[1], ncc[2], ncc[3], 1)
  num:ClearAllPoints(); num:SetPoint("RIGHT", c, "TOPLEFT", padL + ssz + sz(9) + numW, -nameMid)
  -- the right-hand column, top right
  local ry = padT
  if gl:GetText() and (#pieces > 0 or #others > 0) then
    gl:ClearAllPoints(); gl:SetPoint("TOPRIGHT", c, "TOPRIGHT", -padR, -ry); gl:Show()
    ry = ry + max(8, math.ceil(gl:GetStringHeight() or 10))
    if #pieces > 0 then
      ry = ry + sz(5)
      for j, g in ipairs(pieces) do
        local b = itemIconButton(c, "gicons", j)
        paintIcon(b, g.id, isz, done and CC.doneEdge or qualityEdge(g.id), false)
        b.note = nil
        b:ClearAllPoints(); b:SetPoint("TOPRIGHT", c, "TOPRIGHT", -padR - (#pieces - j) * (isz + sz(4)), -ry)
      end
      ry = ry + isz + sz(4)
      gn:ClearAllPoints(); gn:SetPoint("TOPRIGHT", c, "TOPRIGHT", -padR, -ry); gn:Show()
      ry = ry + max(10, math.ceil(gn:GetStringHeight() or 12))
    end
    if #others > 0 then
      ry = ry + sz(4)
      gi:ClearAllPoints(); gi:SetPoint("TOPRIGHT", c, "TOPRIGHT", -padR, -ry); gi:Show()
      ry = ry + wrapHeight(gi, gi:GetWidth() or sz(190))
    end
  end
  for j = #pieces + 1, #(c.gicons or {}) do c.gicons[j]:Hide() end
  if now and wp and gb then
    if ry > padT then ry = ry + sz(8) end
    gb:ClearAllPoints(); gb:SetPoint("TOPRIGHT", c, "TOPRIGHT", -padR, -ry); gb:Show()
    ry = ry + gb:GetHeight()
  end
  local h = max(y, ry) + padB
  -- its background: the quest you're on a shade lighter with a brass bar at its left; a hand-in a little lighter; a
  -- hairline under every row
  local bg = tex(c, "bg", "BACKGROUND")
  if now or #pieces > 0 then
    local col = now and CC.nowBg or CC.handBg
    bg:SetColorTexture(col[1], col[2], col[3], 1); bg:ClearAllPoints(); bg:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0); bg:SetSize(W, h)
  else bg:Hide() end
  local bar = tex(c, "bar", "BORDER")
  if now then
    bar:SetColorTexture(CC.brass[1], CC.brass[2], CC.brass[3], 1); bar:ClearAllPoints(); bar:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0); bar:SetSize(3, h)
  else bar:Hide() end
  local hair = tex(c, "hair", "BORDER")
  hair:SetColorTexture(CC.hair[1], CC.hair[2], CC.hair[3], 1); hair:ClearAllPoints(); hair:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -(h - 1)); hair:SetSize(W, 1)
  -- (the checks find a quest as its line: its name, who to see, what it needs and what it gives)
  local needs, gives = {}, {}
  for _, ch in ipairs(row.needs or {}) do
    needs[#needs + 1] = tostring(ch.text) .. (ch.prog and (" " .. ch.prog) or "") .. ((ch.ah or ch.vendor) and (" " .. (ch.cost and RG.T05Gold(ch.cost) or "AH")) or "")
  end
  for _, g in ipairs(row.gives or {}) do gives[#gives + 1] = g.name end
  c.line = { key = "tierquest", n = row.i, title = row.name, sub = row.where, state = st, needs = table.concat(needs, "; "), cost = costFig,
    gives = table.concat(gives, "; "), tags = table.concat(row.tags or {}, ", ") }
  r.h = h
  r:Show()
  return n
end

-- Opened, above the quests left: a button that shows (or hides) the ones you've done, a tick and their count
local function pastRow(n, view)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "tierchainpast", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local shown = S().tierChainPast and true or false
  local top = sz(12)
  local bh = max(18, sz(21))
  local b = c.btn
  if not b then
    b = CreateFrame("Button", nil, c, "BackdropTemplate")
    b.tick = b:CreateTexture(nil, "ARTWORK"); b.tick:SetTexture(MEDIA .. "Check")
    b.t = b:CreateFontString(nil, "OVERLAY")
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 0.92, 0.65, 0.1)
    b:SetScript("OnClick", togglePast)
    c.btn = b
  end
  boxed(b, CLEAR, k.T.edge)
  local tsz = max(9, sz(10))
  b.tick:SetSize(tsz, tsz); b.tick:SetVertexColor(GREENC[1], GREENC[2], GREENC[3], 1)
  b.tick:ClearAllPoints(); b.tick:SetPoint("LEFT", b, "LEFT", sz(8), 0)
  RG.UIFontHead(b.t, sz(11.5))
  b.t:SetText((shown and "Hide the " or "Show the ") .. view.done .. (view.done == 1 and " done quest" or " done quests"))
  b.t:SetTextColor(k.T.subT[1], k.T.subT[2], k.T.subT[3], 1)
  b.t:ClearAllPoints(); b.t:SetPoint("LEFT", b.tick, "RIGHT", sz(6), 0)
  b:SetSize(min(W, sz(8) + tsz + sz(6) + textW(b.t) + sz(10)), bh)
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -top); b:Show()
  b.line = { key = "tierchainpast", title = b.t:GetText() }
  c.line = { key = "tierchainpastrow", title = b.t:GetText() }
  r.h = top + bh
  r:Show()
  return n
end

-- the chain under the tiles: folded, the bar and the quest you're on; opened, the quests left a stage at a time (with a
-- button for the done ones), or every quest when none or all are done
local function chainSection(n)
  local ok, view = pcall(RG.T05ChainView)
  if not ok then
    if RG.RecordError then RG.RecordError("T05ChainView: " .. tostring(view)) end
    return n
  end
  if not view then return n end
  n = chainHead(n, view)
  n = chainBar(n, view)
  if S().tierChainOpen then
    local split = view.done > 0 and view.done < view.total
    if split then n = pastRow(n, view) end
    local first = (split and not S().tierChainPast) and (view.done + 1) or 1
    for si, s in ipairs(view.stages) do
      if s.to >= first then
        n = stageRow(n, view, si)
        for i = max(s.from, first), s.to do if view.rows[i] then n = questRow(n, view, view.rows[i]) end end
      end
    end
  else
    local cur = view.rows[view.done + 1]
    if cur then n = questRow(n, view, cur) end
  end
  return n
end

-- ---------------------------------------------------------------------------
-- The page, its panel and its buttons
-- ---------------------------------------------------------------------------
function TP.render()
  local k, s = K(), S()
  local n = 0
  if not (RG.RaidShown and RG.RaidShown()) then return 0 end
  local sel, set, list = picked()
  if not set then
    n = n + 1
    local r = k.getRow(n)
    k.setStep(r, "", GREY .. "No tier sets for your class.|r", false, nil)
    r.iconBorder:Hide(); r.icon:Hide(); r.tip = nil
    return n
  end
  -- a tab a tier, with how much of it you have
  local chips = {}
  for i, st in ipairs(list) do
    local _, cnt = bySlot(st)
    chips[#chips + 1] = { st.tier .. "  " .. cnt.have .. "/" .. cnt.slots, on = i == sel, tip = st.half and "Class quest set" or st.name,
      fn = function() s.tierSet, s.tierOpen, s.tierOpenAt = i, nil, nil; if k.scrollTop then k.scrollTop() end; refresh() end }
  end
  n = n + 1; RG.UIChips(k.getRow(n), chips)
  -- the set's title, its pieces as tiles, and on Tier 0.5 its quest chain under them. (One view: Where to go and the
  -- Piece by piece / Where to go chips went, the user's call of 2026-12-05: "There isnt really any need for 2 tabs
  -- anymore". A tile says where its piece drops; the panel's Guide me there and Open buttons take you there.)
  local pieces, count = bySlot(set)
  n = titleRow(n, set, pieces, count)
  n = tilesRow(n, set, pieces)
  -- Tier 0.5: its quest chain under the tiles
  if set.chain then n = chainSection(n) end
  -- (no colour key under the tiles: the user's call, 2026-12-04)
  return n
end

-- the place a piece was picked under on Where to go (its tile's group), while it's the piece the panel shows
local function pickedAt(pc)
  local s = S()
  return pc and s.tierOpen == pc.id and s.tierOpenAt or nil
end
-- the arrow to a place: the one it was picked under, else the first place of a piece that has one
local function wayTo(where, at)
  local first
  for _, p in ipairs(where and where.places or {}) do
    if p.wp then
      local name = ((p.kind == "quest" or p.kind == "vendor") and p.wp[4]) or p.place
      if at and p.place == at then return p.wp, name end
      first = first or { p.wp, name }
    end
  end
  if first then return first[1], first[2] end
  return nil
end
-- its best chance there (a piece two bosses drop: the likelier, as its tile's first line), else anywhere
local function bestChance(where, at)
  local best
  for _, p in ipairs(where and where.places or {}) do
    if (not at or p.place == at) and p.chance and (not best or p.chance > best) then best = p.chance end
  end
  if not best and at then return bestChance(where, nil) end
  return best
end
function TP.panel()
  local _, set = picked()
  if not set then return nil end
  local pieces, count = bySlot(set)
  local pc = selectedPiece(set, pieces)
  if not pc then return { icon = "Interface\\Icons\\INV_Misc_QuestionMark", title = set.name, sub = set.tier } end
  local name, _, q = RG.BisPage.itemTexts(pc.id, pc.g)
  local inv = (RG.GoalSlotsFor(pc.id))[1]
  local st = STATE[pc.state] or STATE.missing
  local ok, where = pcall(RG.TierWhere, pc.id, pc.g)
  where = ok and where or { places = {} }
  local lines = {}
  for _, p in ipairs(where.places) do
    local words
    if p.kind == "trash" then words = p.place .. "  \194\183  its other creatures"
    elseif p.kind == "world" then words = p.place .. "  \194\183  any of its creatures"
    elseif p.kind == "ah" then words = "Auction House"
    else words = p.place .. "  \194\183  " .. tostring(p.who) end
    local wp, place = p.wp, p.place
    lines[#lines + 1] = { text = words, right = RG.TierChance and RG.TierChance(p.chance) or nil,
      fn = wp and function() if RG.Follow then RG.Follow({ wp[1], wp[2], wp[3], wp[4] or place }) end end or nil,
      tip = wp and ("Click: the arrow to " .. tostring(wp[4] or place) .. ".") or nil }
  end
  local up = upgradedLine(pc)
  if up then table.insert(lines, 1, { text = up }) end
  if #lines == 0 then lines[1] = { text = "No source is listed for this piece yet." } end
  local spec = { icon = RG.ItemIcon and RG.ItemIcon(pc.id) or 134400, itemID = pc.id, quality = q, title = name, titleColor = RG.BisPage.qColor(q),
    sub = (LABEL[inv or 0] or "") .. "  \194\183  " .. set.tier .. " " .. (set.half and "class quest set" or set.name),
    badge = { text = st[2], color = (haveIt(pc) and GREENC) or (pc.state == "token" and AMBERC) or DIM },
    stats = { { "Set", count.have .. " / " .. count.slots, count.have > 0 and GREENC or nil }, { "Level", tostring(select(5, RG.ItemInfo(pc.id)) or 60) },
      { "Chance", (RG.TierChance and RG.TierChance(bestChance(where, pickedAt(pc)))) or "-" } },
    label = (where.token and (where.token .. " drops from")) or ((where.places[1] and (where.places[1].kind == "quest" or where.places[1].kind == "vendor")) and "How to get it") or "Where it drops",
    lines = lines, fn = function() if RG.ShowItemSource then RG.ShowItemSource(pc.g or pc.id) end end }
  -- a piece of Tier 0.5's chain: the quest that gives it, where you are in the chain, who takes it in, and what it takes
  local hand = set.chain and inv and RG.T05HandIn and RG.T05HandIn(inv)
  local okV, view = false, nil
  if hand then okV, view = pcall(RG.T05ChainView) end
  local row = okV and view and view.rows[hand.at] or nil
  if row then
    local all = view.done >= view.total
    spec.stats = { spec.stats[1], { "Quest", hand.at .. " of " .. hand.total },
      all and { "Chain", "Done", GREENC } or { "You're on", tostring(view.done + 1) } }
    local e = RG.QDATA and RG.QDATA[hand.id] and RG.QDATA[hand.id].e
    local wp = e and e[1] and { e[1], e[2], e[3], e[4] } or nil
    local handed = row.state == "done"
    local l1 = {}
    if up then l1[#l1 + 1] = { text = up } end
    l1[#l1 + 1] = { text = hand.name .. ", quest " .. hand.at .. " of " .. hand.total .. (handed and ": handed in" or "") }
    if row.who then
      l1[#l1 + 1] = { text = "Hand it in to " .. row.who .. ((row.place and row.place ~= "") and (", " .. row.place) or ""), right = wp and "arrow" or nil,
        fn = wp and function() follow(wp, row.who) end or nil, tip = wp and ("Click: the arrow to " .. row.who .. ".") or nil }
    end
    spec.label, spec.lines = "How to get it", l1
    local l2 = {}
    for _, ch in ipairs(row.needs or {}) do
      local right
      if ch.kind == "piece" then right = (handed and "handed in") or (ch.have and (GREEN .. "you have it|r")) or "not yet" end
      l2[#l2 + 1] = { text = (ch.kind == "gold" and (ch.gold .. " gold")) or tostring(ch.text), right = right }
    end
    if #l2 > 0 then spec.label2, spec.count2, spec.lines2 = handed and "It took" or "It takes", "", l2 end
  end
  -- a token piece: who takes the token, and what else the hand-in wants
  local t = where.turnin
  if t then
    local l2 = { { text = tostring(t.npc) .. ((t.where and t.where ~= "") and ("  \194\183  " .. t.where) or ""), right = t.wp and "arrow" or nil,
      fn = t.wp and function() if RG.Follow then RG.Follow({ t.wp[1], t.wp[2], t.wp[3], t.wp[4] or t.npc }) end end or nil, tip = "Quest: " .. tostring(t.title) } }
    if t.rep then
      local value, mine = RG.TierStanding and RG.TierStanding(t.rep[1])
      local met = value and value >= t.rep[3]
      l2[#l2 + 1] = { text = "Reputation: " .. tostring(t.rep[2]) .. ", " .. tostring(t.rep[4]), right = met and "you have it" or (mine and ("you: " .. mine) or nil) }
    end
    for _, need in ipairs(t.needs or {}) do
      local got = RG.TierCount and RG.TierCount(need[1]) or 0
      l2[#l2 + 1] = { text = need[3] .. "  " .. min(got, 999) .. " / " .. need[2] }
    end
    spec.label2, spec.count2, spec.lines2 = "Then hand it in", "", l2
  end
  return spec
end

function TP.actions()
  local _, set = picked()
  if not set then return nil end
  local key = "tier:" .. set.tier
  local on = RG.GearGoalKey and RG.GearGoalKey() == key
  local list = { { on and ("Going for " .. set.tier) or ("Go for " .. set.tier), function()
    RG.SetGearGoal(key)
    if RG.SetTrackerView then RG.SetTrackerView("gear") end
  end, "The tracker's Gear Guide works toward " .. tostring(set.name) .. ", piece by piece.", off = on } }
  local pieces = bySlot(set)
  local pc = selectedPiece(set, pieces)
  if pc then
    local ok, where = pcall(RG.TierWhere, pc.id, pc.g)
    local at = pickedAt(pc)
    local wp, wpName = wayTo(ok and where or nil, at)
    if wp then list[#list + 1] = { "Guide me there", function() if RG.Follow then RG.Follow({ wp[1], wp[2], wp[3], wp[4] or wpName }) end end, "The arrow to " .. tostring(wpName) .. "." } end
    -- a dungeon piece: its dungeon's page, at the boss (the place it was picked under first)
    local dun
    for _, p in ipairs(ok and where and where.places or {}) do if not dun and p.dungeon and at and p.place == at then dun = p end end
    for _, p in ipairs(ok and where and where.places or {}) do if not dun and p.dungeon then dun = p end end
    if dun and RG.ShowDungeon then
      list[#list + 1] = { "Open " .. dun.dungeon, function() RG.ShowDungeon(dun.dungeon, dun.boss and "bosses" or "over", dun.boss and { boss = dun.boss } or nil) end,
        "The dungeon's page: its bosses, loot and quests." }
    end
    list[#list + 1] = { "Item details", function() if RG.ShowItemSource then RG.ShowItemSource(pc.g or pc.id) end end, "Where it drops, who gives it, and the rest of what Waypath+ knows." }
  end
  return list
end
