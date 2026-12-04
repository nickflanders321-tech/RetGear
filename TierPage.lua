-- Waypath+ Gear > Tier Sets as the character sheet (the user's ask, 2026-12-03: "rebuild the Tier layouts to look more
-- like the BIS layouts and have the set info displayed in the center ... some spots will be blank, just dont show
-- them"). A tab a tier along the top. The set's pieces stand where the game's character window has their slots (Hands
-- tops the right column, as in the game); slots the set has no piece for are left out. In the middle, the set itself:
-- its name, how much of it you have, where it comes from, the Tier 0.5 quest chain and the set bonuses. Click a piece
-- and the panel on the right says how to get it; Where to go lists what you still need by place. The data is
-- RaidGear.lua's and RaidTiers.lua's, the cards are BisPage.lua's. UI.lua's RENDER.tiers, SHOWCASE.tiers and
-- ACTIONS.tiers call these.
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
  equipped = { "worn", "Equipped" }, owned = { "bags", "In your bags" }, token = { "bags", "Token in bags" }, missing = { "todo", "To get" },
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
  local info = RG.TierSetInfo and RG.TierSetInfo(set)
  local nx = info and RG.TierNextPiece and RG.TierNextPiece(info)
  if nx then for _, pc in pairs(pieces) do if pc.id == nx.id then return pc, true end end end
  for _, inv in ipairs(RG.GOAL_SLOTS) do if pieces[inv] then return pieces[inv] end end
  return nil
end
-- where a set comes from, in a line: its places, the first few
local function placesOf(set, pieces)
  local seen, list = {}, {}
  for _, inv in ipairs(RG.GOAL_SLOTS) do
    local pc = pieces[inv]
    if pc then
      local ok, where = pcall(RG.TierWhere, pc.id, pc.g)
      for _, p in ipairs(ok and where and where.places or {}) do
        local place = p.kind == "ah" and "the Auction House" or p.place
        if place and not seen[place] then seen[place] = true; list[#list + 1] = place end
      end
    end
  end
  if #list == 0 then return nil end
  if #list > 3 then return table.concat(list, ", ", 1, 3) .. " and " .. (#list - 3) .. " more" end
  if #list == 1 then return list[1] end
  return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
end

-- ---------------------------------------------------------------------------
-- The middle of the sheet: the set
-- ---------------------------------------------------------------------------
local function text(m, key, font, size, color, width)
  local fs = m[key]
  if not fs then fs = m:CreateFontString(nil, "OVERLAY"); fs:SetJustifyH("CENTER"); fs:SetWordWrap(true); m[key] = fs end
  font(fs, sz(size)); fs:SetTextColor(color[1], color[2], color[3], 1)
  fs:SetWidth(width)
  return fs
end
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
-- how tall wrapped text is, wrapped word by word as the game does (measure()'s guess left a line's gap under the long
-- set bonuses; the game's own height can be one line before it has wrapped)
local function wrapHeight(fs, width)
  local txt = fs:GetText() or ""
  if not fs.GetUnboundedStringWidth or width <= 20 then return measure(fs, width) end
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
  return lines * lineH
end
local function stack(m, fs, y, gapAbove)
  y = y + (gapAbove or 0)
  fs:ClearAllPoints(); fs:SetPoint("TOP", m, "TOP", 0, -y); fs:Show()
  return y + max(1, measure(fs, fs:GetWidth() or 100))
end
-- The middle as a bonus track (the user's pick, 2026-12-04): the set's name, a pip a piece (green: worn, amber: in
-- your bags or bank, or its token is; dim: to get), the Tier 0.5 quest chain in a box of its own with its bar and the
-- next quest, then the set bonuses down the left, each behind a round badge with the pieces it takes (lit once you
-- have that many). Text is left-aligned under the centred title.
local MEDIA = "Interface\\AddOns\\Waypath\\Media\\"
local BOXBG, BOXEDGE = { 0.082, 0.059, 0.039 }, { 0.29, 0.22, 0.11 }
local PIP_RANK = { equipped = 1, owned = 2, token = 2, missing = 3 }
local function middle(c, x, width, set, pieces, count)
  local m = c.mid
  if not m then
    m = CreateFrame("Frame", nil, c)
    m.pips, m.badges = {}, {}
    local ch = CreateFrame("Button", nil, m, "BackdropTemplate")
    ch.label = ch:CreateFontString(nil, "OVERLAY"); ch.label:SetJustifyH("LEFT")
    ch.count = ch:CreateFontString(nil, "OVERLAY"); ch.count:SetJustifyH("RIGHT")
    ch.barBg = ch:CreateTexture(nil, "ARTWORK"); ch.barBg:SetColorTexture(0.165, 0.114, 0.063, 1)
    ch.bar = ch:CreateTexture(nil, "OVERLAY"); ch.bar:SetColorTexture(GREENC[1], GREENC[2], GREENC[3], 1)
    ch.t = ch:CreateFontString(nil, "OVERLAY"); ch.t:SetJustifyH("LEFT"); ch.t:SetWordWrap(true)
    local hl = ch:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 0.92, 0.65, 0.06)
    ch:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
    ch:SetScript("OnEnter", function(self) if self.tip then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show() end end)
    ch:SetScript("OnLeave", function() GameTooltip:Hide() end)
    m.chain = ch
    c.mid = m
  end
  local L = 8                       -- (the left and right margin inside the middle)
  local w = width - 2 * L
  local y = 2
  -- the title, centred
  local tier = text(m, "tier", RG.UIFontLabel, 10.5, TITLE, w)
  tier:SetText(set.tier:upper())
  y = stack(m, tier, y)
  m.name = text(m, "name", RG.UIFontHead, 17, INK, w); m.name:SetText(set.half and "Class quest set" or set.name)
  y = stack(m, m.name, y, 2)
  -- a pip a piece: worn, then had, then to get
  local states = {}
  for _, pc in pairs(pieces) do states[#states + 1] = pc.state end
  table.sort(states, function(a, b) return (PIP_RANK[a] or 3) < (PIP_RANK[b] or 3) end)
  local ps, pg = max(9, sz(9)), max(5, sz(5))
  local px = floor((width - (#states * ps + (#states - 1) * pg)) / 2)
  y = y + 10
  for i, st in ipairs(states) do
    local p = m.pips[i]
    if not p then p = m:CreateTexture(nil, "ARTWORK"); m.pips[i] = p end
    local col = (st == "equipped" and GREENC) or ((st == "owned" or st == "token") and AMBERC) or BOXEDGE
    p:SetTexture(MEDIA .. ((st == "missing") and "Ring" or "Disc")); p:SetVertexColor(col[1], col[2], col[3], 1)
    p:SetSize(ps, ps); p:ClearAllPoints(); p:SetPoint("TOPLEFT", m, "TOPLEFT", px + (i - 1) * (ps + pg), -y); p:Show()
  end
  for i = #states + 1, #m.pips do m.pips[i]:Hide() end
  y = y + ps
  local cnt = text(m, "count", RG.UIFont, 11.5, count.have > 0 and GREENC or DIM, w)
  cnt:SetText(count.have >= count.slots and count.slots > 0 and "You have the whole set" or (count.have .. " of " .. count.slots .. " yours"))
  y = stack(m, cnt, y, 5)
  -- Tier 0.5: its quest chain in a box (a click: the arrow to whoever gives or takes the next quest); other sets: where
  -- they come from
  local where = text(m, "where", RG.UIFont, 11, MUTE, w)
  local chn = set.chain and RG.T05Chain and RG.T05Chain()
  local ch = m.chain
  if chn then
    where:Hide()
    local nx = chn.next
    local title = nx and ("Quest chain: " .. chn.done .. " of " .. chn.total .. " done") or ("Quest chain: all " .. chn.total .. " done")
    local sub = nx and ((nx.inLog and "In your log: " or "Next: ") .. nx.name .. (nx.who and ("  \194\183  " .. (nx.inLog and "hand in to " or "from ") .. nx.who) or ""))
      or "Done: the set's vendors sell each spec's version of its pieces now"
    RG.BisPage.box(ch, BOXBG, BOXEDGE)
    RG.UIFontLabel(ch.label, sz(10)); ch.label:SetTextColor(TITLE[1], TITLE[2], TITLE[3], 1); ch.label:SetText("QUEST CHAIN")
    ch.label:ClearAllPoints(); ch.label:SetPoint("TOPLEFT", ch, "TOPLEFT", 8, -7)
    RG.UIFont(ch.count, sz(10.5)); ch.count:SetTextColor(DIM[1], DIM[2], DIM[3], 1); ch.count:SetText(chn.done .. " / " .. chn.total)
    ch.count:ClearAllPoints(); ch.count:SetPoint("TOPRIGHT", ch, "TOPRIGHT", -8, -7)
    local lh = max(10, ch.label:GetStringHeight() or 10)
    local bw = w - 16
    ch.barBg:ClearAllPoints(); ch.barBg:SetPoint("TOPLEFT", ch, "TOPLEFT", 8, -(7 + lh + 5)); ch.barBg:SetSize(bw, 4)
    local fw = chn.total > 0 and floor(bw * chn.done / chn.total) or 0
    ch.bar:ClearAllPoints(); ch.bar:SetPoint("TOPLEFT", ch.barBg, "TOPLEFT", 0, 0); ch.bar:SetSize(max(1, fw), 4); ch.bar:SetShown(fw > 0)
    local wp = nx and nx.wp
    RG.UIFont(ch.t, sz(11)); ch.t:SetWidth(bw); ch.t:SetTextColor(INK[1], INK[2], INK[3], 1)
    local first = nx and (((nx.inLog and "In your log: " or "Next: ")) .. nx.name) or "All done"
    local second = nx and nx.who and ((nx.inLog and "Hand in to " or "From ") .. nx.who) or (not nx and "The vendors sell each spec's version of its pieces now") or nil
    ch.t:SetText(((wp and RG.PIN) or "") .. first .. (second and ("\n|cffb09e7a" .. second .. "|r") or ""))
    ch.t:ClearAllPoints(); ch.t:SetPoint("TOPLEFT", ch.barBg, "BOTTOMLEFT", 0, -7)
    local th = max(12, wrapHeight(ch.t, bw))
    local h = 7 + lh + 5 + 4 + 7 + th + 8
    ch:SetSize(w, h); ch:ClearAllPoints(); ch:SetPoint("TOPLEFT", m, "TOPLEFT", L, -(y + 10))
    ch.fn = wp and function() if RG.Follow then RG.Follow({ wp[1], wp[2], wp[3], wp[4] or nx.who }) end end or nil
    ch.tip = wp and ("Click: the arrow to " .. tostring(nx.who or wp[4]) .. ".") or nil
    -- (the checks find it as the chain's line)
    ch.line = { key = "tierchain", title = title, sub = sub }
    ch:Show()
    y = y + 10 + h
  else
    ch:Hide()
    local pl = placesOf(set, pieces)
    where:SetText(pl and ("From " .. pl) or "")
    if pl then y = stack(m, where, y, 6) else where:Hide() end
  end
  -- the set bonuses, down the left: a badge with the pieces each takes, lit once you have them
  local bonuses = RG.SetBonuses and RG.SetBonuses(set)
  local hd = text(m, "bonusHead", RG.UIFontLabel, 10, TITLE, w)
  local bi = 0
  local bs = max(17, sz(17))
  if bonuses or set.half then
    hd:SetText(bonuses and "SET BONUSES" or "SET BONUS"); hd:SetJustifyH("LEFT")
    hd:ClearAllPoints(); hd:SetPoint("TOPLEFT", m, "TOPLEFT", L, -(y + 14)); hd:Show()
    y = y + 14 + max(10, hd:GetStringHeight() or 10)
  else hd:Hide() end
  for _, b in ipairs(bonuses or {}) do
    bi = bi + 1
    local on = count.have >= b.n
    local bd = m.badges[bi]
    if not bd then
      bd = CreateFrame("Frame", nil, m)
      bd.disc = bd:CreateTexture(nil, "ARTWORK"); bd.disc:SetAllPoints()
      bd.n = bd:CreateFontString(nil, "OVERLAY"); bd.n:SetPoint("CENTER", 0, 0)
      m.badges[bi] = bd
    end
    bd:SetSize(bs, bs)
    bd.disc:SetTexture(MEDIA .. (on and "Disc" or "Ring"))
    local dc = on and GREENC or DIM
    bd.disc:SetVertexColor(dc[1], dc[2], dc[3], 1)
    RG.UIFontSemi(bd.n, sz(10)); bd.n:SetText(tostring(b.n))
    local nc = on and { 0.06, 0.1, 0.06 } or DIM
    bd.n:SetTextColor(nc[1], nc[2], nc[3], 1)
    bd:ClearAllPoints(); bd:SetPoint("TOPLEFT", m, "TOPLEFT", L, -(y + 8)); bd:Show()
    local tw = w - bs - 8
    local fs = text(m, "bonus" .. bi, RG.UIFont, 11, on and GREENC or DIM, tw)
    fs:SetJustifyH("LEFT"); fs:SetText(b.text)
    fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", bd, "TOPRIGHT", 8, -1); fs:Show()
    y = y + 8 + max(bs, wrapHeight(fs, tw) + 1)
  end
  if not bonuses and set.half then
    bi = 1
    local fs = text(m, "bonus1", RG.UIFont, 11, DIM, w)
    fs:SetJustifyH("LEFT"); fs:SetText("None: pick the pieces that suit your spec.")
    fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", m, "TOPLEFT", L, -(y + 6)); fs:Show()
    y = y + 6 + max(1, wrapHeight(fs, w))
  end
  for j = bi + 1, 12 do local fs = m["bonus" .. j]; if fs then fs:Hide() end end
  for j = (bonuses and #bonuses or 0) + 1, #m.badges do m.badges[j]:Hide() end
  -- other choices (Tier 0.5's vendor versions; no "the tracker goes for this set": the user's call, 2026-12-04)
  local note = text(m, "note", RG.UIFont, 10.5, MUTE, w)
  note:SetJustifyH("LEFT")
  note:SetText(count.extra > 0 and ("The vendors also sell " .. count.extra .. " other " .. (count.extra == 1 and "version" or "versions") .. ", one for each spec.") or "")
  if note:GetText() ~= "" then
    note:ClearAllPoints(); note:SetPoint("TOPLEFT", m, "TOPLEFT", L, -(y + 14)); note:Show()
    y = y + 14 + max(1, wrapHeight(note, w))
  else note:Hide() end
  m:ClearAllPoints(); m:SetPoint("TOPLEFT", c, "TOPLEFT", x, 0); m:SetSize(width, y + 4)
  m:Show()
  return y + 4
end

-- ---------------------------------------------------------------------------
-- The sheet
-- ---------------------------------------------------------------------------
local function sheet(n, set, pieces, count)
  local k, BP = K(), RG.BisPage
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "tiersheet", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local gap, vgap = 8, max(5, sz(5))
  local lay = BP.sheetLayout(W, sz(170), 0.34, gap)
  local cardH = max(42, sz(40))
  local left, right, weap = {}, {}, {}
  for _, inv in ipairs(LEFT) do if pieces[inv] then left[#left + 1] = inv end end
  for _, inv in ipairs(RIGHT) do if pieces[inv] then right[#right + 1] = inv end end
  for _, inv in ipairs(WEAPONS) do if pieces[inv] then weap[#weap + 1] = inv end end
  local sel, nextOne = selectedPiece(set, pieces)
  local info = RG.TierSetInfo and RG.TierSetInfo(set)
  local nx = info and RG.TierNextPiece and RG.TierNextPiece(info)
  local i = 0
  local function place(inv, x, y, width)
    i = i + 1
    local b = BP.card(c, i)
    local pc = pieces[inv]
    local name, _, q = BP.itemTexts(pc.id, pc.g)
    local st = STATE[pc.state] or STATE.missing
    local look = BP.LOOK[st[1]]
    local isNext = nx and nx.id == pc.id
    local line = upgradedLine(pc)
    if not line then
      local okW, where = pcall(RG.TierWhere, pc.id, pc.g)
      line = okW and where and RG.TierLine and RG.TierLine(where) or nil
    end
    local id = pc.id
    BP.paint(b, { inv = inv, id = id, slot = LABEL[inv], name = name, nameC = BP.qColor(q), look = look,
      owned = haveIt(pc), tick = pc.state == "equipped" or pc.state == "upgraded",
      tag = isNext and pc.state == "missing" and "NEXT" or nil, tagC = TITLE, chip = st[2], sel = sel and sel.id == id,
      info = { inv = inv, id = id, g = pc.g, slot = LABEL[inv], name = name, lines = line and { line } or nil, clickTip = "how to get it",
        select = function() S().tierOpen = id; refresh() end } }, width, cardH)
    -- (the checks find a piece as its line: its name, where and who, and where you stand with it)
    b.line = { key = "tierpiece", itemID = id, title = name, sub = line or "", picked = sel and sel.id == id,
      right = (pc.state == "token" and "Token in your bags: hand it in") or st[2] }
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", x, -y); b:Show()
  end
  -- (a narrow sheet, BisPage.lua's BP.sheetLayout: the set's middle first, across the page, the pieces under it)
  local y0 = lay.narrow and (middle(c, 0, W, set, pieces, count) + gap) or 0
  for j, inv in ipairs(left) do place(inv, 0, y0 + (j - 1) * (cardH + vgap), lay.colW) end
  for j, inv in ipairs(right) do place(inv, lay.rightX, y0 + (j - 1) * (cardH + vgap), lay.colW) end
  local rowsH = max(#left, #right) * (cardH + vgap) - vgap
  local h = y0 + rowsH
  if not lay.narrow then h = max(rowsH, middle(c, lay.midX, lay.midW, set, pieces, count)) end
  if #weap > 0 then
    local wy = h + sz(8)
    for j, inv in ipairs(weap) do
      place(inv, ((j - 1) % lay.per) * (lay.weapW + gap), wy + floor((j - 1) / lay.per) * (cardH + vgap), lay.weapW)
    end
    h = wy + math.ceil(#weap / lay.per) * (cardH + vgap) - vgap
  end
  for j = i + 1, #c.items do c.items[j]:Hide() end
  r.h = h + 8
  r:Show()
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
      fn = function() s.tierSet, s.tierOpen = i, nil; if k.scrollTop then k.scrollTop() end; refresh() end }
  end
  n = n + 1; RG.UIChips(k.getRow(n), chips)
  local places = s.tierView == "places"
  local function view(v) return function() s.tierView = v; if k.scrollTop then k.scrollTop() end; refresh() end end
  n = n + 1
  RG.UIChips(k.getRow(n), { { "Piece by piece", on = not places, fn = view(nil) },
    { "Where to go", on = places, fn = view("places"), tip = "The pieces you still need, grouped by the raid or dungeon that has them." } })
  if places and RG.TierPlacesView and RG.TierSetInfo then
    local function openPiece(_, id) s.tierView, s.tierOpen = nil, id; refresh() end
    return RG.TierPlacesView(k, n, { { RG.TierSetInfo(set), sel } }, openPiece)
  end
  local pieces, count = bySlot(set)
  n = sheet(n, set, pieces, count)
  -- (no colour key under the sheet: the user's call, 2026-12-04)
  return n
end

-- the arrow to a place: the first place of a piece that has one
local function wayTo(where)
  for _, p in ipairs(where and where.places or {}) do
    if p.wp then return p.wp, ((p.kind == "quest" or p.kind == "vendor") and p.wp[4]) or p.place end
  end
  return nil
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
    badge = { text = st[2], color = ((pc.state == "equipped" or pc.state == "upgraded") and GREENC) or ((pc.state == "owned" or pc.state == "token") and AMBERC) or DIM },
    stats = { { "Set", count.have .. " / " .. count.slots, count.have > 0 and GREENC or nil }, { "Level", tostring(select(5, RG.ItemInfo(pc.id)) or 60) },
      { "Chance", (where.places[1] and RG.TierChance and RG.TierChance(where.places[1].chance)) or "-" } },
    label = (where.token and (where.token .. " drops from")) or ((where.places[1] and (where.places[1].kind == "quest" or where.places[1].kind == "vendor")) and "How to get it") or "Where it drops",
    lines = lines, fn = function() if RG.ShowItemSource then RG.ShowItemSource(pc.g or pc.id) end end }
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
    local wp, wpName = wayTo(ok and where or nil)
    if wp then list[#list + 1] = { "Guide me there", function() if RG.Follow then RG.Follow({ wp[1], wp[2], wp[3], wp[4] or wpName }) end end, "The arrow to " .. tostring(wpName) .. "." } end
    -- a dungeon piece: its dungeon's page, at the boss
    local dun
    for _, p in ipairs(ok and where and where.places or {}) do if not dun and p.dungeon then dun = p end end
    if dun and RG.ShowDungeon then
      list[#list + 1] = { "Open " .. dun.dungeon, function() RG.ShowDungeon(dun.dungeon, dun.boss and "bosses" or "over", dun.boss and { boss = dun.boss } or nil) end,
        "The dungeon's page: its bosses, loot and quests." }
    end
    list[#list + 1] = { "Item details", function() if RG.ShowItemSource then RG.ShowItemSource(pc.g or pc.id) end end, "Where it drops, who gives it, and the rest of what Waypath+ knows." }
  end
  return list
end
