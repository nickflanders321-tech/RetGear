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
}
local TITLE, INK, DIM, MUTE = { 0.96, 0.82, 0.45 }, { 0.949, 0.918, 0.847 }, { 0.69, 0.62, 0.48 }, { 0.604, 0.541, 0.416 }
local GREENC, AMBERC = { 0.49, 0.788, 0.541 }, { 0.878, 0.659, 0.306 }

-- ---------------------------------------------------------------------------
-- The set on show, and its pieces slot by slot
-- ---------------------------------------------------------------------------
local function sets() return RG.TierList and RG.TierList() or {} end
--- the index of the set on show, the set, and every set: a tier asked for by name first (the tracker going for it),
--- then the one picked, else the newest raid set you have a piece of, else Tier 1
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
    if not sel then for i, set in ipairs(list) do if set.tier == "Tier 1" then sel = i end end end
    sel = sel or 1
    s.tierSet = sel
  end
  return sel, list[sel], list
end
-- a set's piece for each slot: the one you have (worn first), else its own first; how many other choices it has (Tier
-- 0.5's vendor versions)
local RANK = { equipped = 1, owned = 2, token = 3, missing = 4 }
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
    if pc.state == "equipped" or pc.state == "owned" then have = have + 1 end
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
local function stack(m, fs, y, gapAbove)
  y = y + (gapAbove or 0)
  fs:ClearAllPoints(); fs:SetPoint("TOP", m, "TOP", 0, -y); fs:Show()
  return y + max(1, measure(fs, fs:GetWidth() or 100))
end
local function middle(c, x, width, set, pieces, count)
  local m = c.mid
  if not m then
    m = CreateFrame("Frame", nil, c)
    m.barBg = m:CreateTexture(nil, "BACKGROUND"); m.barBg:SetColorTexture(0.165, 0.114, 0.063, 1)
    m.barW = m:CreateTexture(nil, "ARTWORK"); m.barW:SetColorTexture(GREENC[1], GREENC[2], GREENC[3], 1)
    m.barB = m:CreateTexture(nil, "ARTWORK"); m.barB:SetColorTexture(AMBERC[1], AMBERC[2], AMBERC[3], 1)
    m.chain = CreateFrame("Button", nil, m)
    m.chain.t = m.chain:CreateFontString(nil, "OVERLAY"); m.chain.t:SetJustifyH("CENTER"); m.chain.t:SetWordWrap(true); m.chain.t:SetPoint("TOP", 0, 0)
    local hl = m.chain:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.92, 0.65, 0.08)
    m.chain:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
    m.chain:SetScript("OnEnter", function(self) if self.tip then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show() end end)
    m.chain:SetScript("OnLeave", function() GameTooltip:Hide() end)
    m.bonus = {}
    c.mid = m
  end
  local w = width - 16
  local worn = 0
  for _, pc in pairs(pieces) do if pc.state == "equipped" then worn = worn + 1 end end
  local y = 2
  local tier = text(m, "tier", RG.UIFontLabel, 10.5, TITLE, w)
  tier:SetText(set.tier:upper())
  y = stack(m, tier, y)
  m.name = text(m, "name", RG.UIFontHead, 17, INK, w); m.name:SetText(set.half and "Class quest set" or set.name)
  y = stack(m, m.name, y, 2)
  local cnt = text(m, "count", RG.UIFont, 12, count.have > 0 and GREENC or DIM, w)
  cnt:SetText(count.have >= count.slots and count.slots > 0 and "You have the whole set" or (count.have .. " of " .. count.slots .. " yours"))
  y = stack(m, cnt, y, 6)
  -- the bar: worn in green, the rest you have in amber
  local bw = min(w, sz(150))
  m.barBg:ClearAllPoints(); m.barBg:SetPoint("TOP", m, "TOP", 0, -(y + 6)); m.barBg:SetSize(bw, 5); m.barBg:Show()
  local fw = count.slots > 0 and floor(bw * worn / count.slots) or 0
  local fb = count.slots > 0 and floor(bw * (count.have - worn) / count.slots) or 0
  m.barW:ClearAllPoints(); m.barW:SetPoint("TOPLEFT", m.barBg, "TOPLEFT", 0, 0); m.barW:SetSize(max(1, fw), 5); m.barW:SetShown(fw > 0)
  m.barB:ClearAllPoints(); m.barB:SetPoint("TOPLEFT", m.barBg, "TOPLEFT", fw, 0); m.barB:SetSize(max(1, fb), 5); m.barB:SetShown(fb > 0)
  y = y + 6 + 5
  -- where it comes from
  local where = text(m, "where", RG.UIFont, 11.5, MUTE, w)
  local pl = set.chain and "the Tier 0.5 quest chain, then its vendors" or placesOf(set, pieces)
  where:SetText(pl and ("From " .. pl) or "")
  y = stack(m, where, y, 8)
  -- Tier 0.5: how far along its quest chain you are, and the next quest (a click: the arrow to whoever gives or takes it)
  local ch = set.chain and RG.T05Chain and RG.T05Chain()
  if ch then
    local nx = ch.next
    local title = nx and ("Quest chain: " .. ch.done .. " of " .. ch.total .. " done") or ("Quest chain: all " .. ch.total .. " done")
    local sub = nx and ((nx.inLog and "In your log: " or "Next: ") .. nx.name .. (nx.who and ("  \194\183  " .. (nx.inLog and "hand in to " or "from ") .. nx.who) or ""))
      or "Done: the set's vendors sell each spec's version of its pieces now"
    RG.UIFont(m.chain.t, sz(11.5)); m.chain.t:SetWidth(w); m.chain.t:SetTextColor(TITLE[1], TITLE[2], TITLE[3], 1)
    m.chain.t:SetText(title .. "\n|cffb09e7a" .. sub .. "|r")
    local h = max(14, measure(m.chain.t, w))
    m.chain.t:SetHeight(h)
    m.chain:SetSize(w, h); m.chain:ClearAllPoints(); m.chain:SetPoint("TOP", m, "TOP", 0, -(y + 8))
    local wp = nx and nx.wp
    m.chain.fn = wp and function() if RG.Follow then RG.Follow({ wp[1], wp[2], wp[3], wp[4] or nx.who }) end end or nil
    m.chain.tip = wp and ("Click: the arrow to " .. tostring(nx.who or wp[4]) .. ".") or nil
    -- (the checks find it as the chain's line)
    m.chain.line = { key = "tierchain", title = title, sub = sub }
    m.chain:Show()
    y = y + 8 + h
  else m.chain:Hide() end
  -- the set bonuses, the ones you have in green
  local bonuses = RG.SetBonuses and RG.SetBonuses(set)
  local bi = 0
  if bonuses then
    local hd = text(m, "bonusHead", RG.UIFontLabel, 10, TITLE, w); hd:SetText("SET BONUSES")
    y = stack(m, hd, y, 12)
    for _, b in ipairs(bonuses) do
      bi = bi + 1
      local fs = text(m, "bonus" .. bi, RG.UIFont, 11, count.have >= b.n and GREENC or DIM, w)
      fs:SetText("(" .. b.n .. ") " .. b.text)
      y = stack(m, fs, y, 4)
    end
  elseif set.half then
    bi = 1
    local fs = text(m, "bonus1", RG.UIFont, 11, DIM, w); fs:SetText("No set bonus: pick the pieces that suit your spec.")
    y = stack(m, fs, y, 10)
  end
  if m.bonusHead and not bonuses then m.bonusHead:Hide() end
  for j = bi + 1, 12 do local fs = m["bonus" .. j]; if fs then fs:Hide() end end
  -- other choices (Tier 0.5's vendor versions) and what the tracker goes for
  local note = text(m, "note", RG.UIFont, 11, MUTE, w)
  local key = "tier:" .. set.tier
  local goalOn = RG.GearGoalKey and RG.GearGoalKey() == key
  note:SetText((count.extra > 0 and (count.extra .. " other " .. (count.extra == 1 and "version" or "versions") .. " of these pieces: the vendors sell each spec's") or "") ..
    (goalOn and ((count.extra > 0 and "\n" or "") .. "|cff7dc98aThe tracker goes for this set|r") or ""))
  if note:GetText() ~= "" then y = stack(m, note, y, 10) else note:Hide() end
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
  local midW = max(sz(170), floor(W * 0.34))
  local colW = floor((W - midW - 2 * gap) / 2)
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
    local okW, where = pcall(RG.TierWhere, pc.id, pc.g)
    local line = okW and where and RG.TierLine and RG.TierLine(where) or nil
    local id = pc.id
    BP.paint(b, { inv = inv, id = id, slot = LABEL[inv], name = name, nameC = BP.qColor(q), look = look,
      owned = pc.state == "equipped" or pc.state == "owned", tick = pc.state == "equipped",
      tag = isNext and pc.state == "missing" and "NEXT" or nil, tagC = TITLE, chip = st[2], sel = sel and sel.id == id,
      info = { inv = inv, id = id, g = pc.g, slot = LABEL[inv], name = name, lines = line and { line } or nil, clickTip = "how to get it",
        select = function() S().tierOpen = id; refresh() end } }, width, cardH)
    -- (the checks find a piece as its line: its name, where and who, and where you stand with it)
    b.line = { key = "tierpiece", itemID = id, title = name, sub = line or "", picked = sel and sel.id == id,
      right = (pc.state == "token" and "Token in your bags: hand it in") or st[2] }
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", x, -y); b:Show()
  end
  for j, inv in ipairs(left) do place(inv, 0, (j - 1) * (cardH + vgap), colW) end
  for j, inv in ipairs(right) do place(inv, colW + gap + midW + gap, (j - 1) * (cardH + vgap), colW) end
  local rowsH = max(#left, #right) * (cardH + vgap) - vgap
  local midH = middle(c, colW + gap, midW, set, pieces, count)
  local h = max(rowsH, midH)
  if #weap > 0 then
    local wy = h + sz(8)
    local w3 = floor((W - 2 * gap) / 3)
    for j, inv in ipairs(weap) do place(inv, (j - 1) * (w3 + gap), wy, w3) end
    h = wy + cardH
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
  n = n + 1
  local r = k.getRow(n)
  k.setStep(r, "", GREY .. "Green with a tick: you wear it. Amber: in your bags or bank, or its token is. Click a piece for how to get it." .. "|r", false, nil)
  r.iconBorder:Hide(); r.icon:Hide(); r.tip = nil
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
    elseif p.kind == "ah" then words = "Auction House  \194\183  it binds when equipped"
    else words = p.place .. "  \194\183  " .. tostring(p.who) end
    local wp, place = p.wp, p.place
    lines[#lines + 1] = { text = words, right = RG.TierChance and RG.TierChance(p.chance) or nil,
      fn = wp and function() if RG.Follow then RG.Follow({ wp[1], wp[2], wp[3], wp[4] or place }) end end or nil,
      tip = wp and ("Click: the arrow to " .. tostring(wp[4] or place) .. ".") or nil }
  end
  if #lines == 0 then lines[1] = { text = "No source is listed for this piece yet." } end
  local spec = { icon = RG.ItemIcon and RG.ItemIcon(pc.id) or 134400, itemID = pc.id, quality = q, title = name, titleColor = RG.BisPage.qColor(q),
    sub = (LABEL[inv or 0] or "") .. "  \194\183  " .. set.tier .. " " .. (set.half and "class quest set" or set.name),
    badge = { text = st[2], color = (pc.state == "equipped" and GREENC) or ((pc.state == "owned" or pc.state == "token") and AMBERC) or DIM },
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
