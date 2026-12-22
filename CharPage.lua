-- Waypath+ Character: the section at the top of the rail and its page (the user's picks of 2026-12-05 on the "Waypath+
-- Character completion" canvas: N3's rank for the whole, page 6's banner with page 3's row of Pre-Raid BiS, and a
-- Character section in the rail). The block over the satchel that showed the same at a glance is gone (the user, 2026-12-05:
-- the rail had too much on it). The numbers are Completion.lua's. UI.lua's RENDER.character draws the page.
-- The page (Character > Overview), top to bottom: a banner (your rank over a painting of the next place to go), then the
-- six parts side by side as tabs (the user's ask of 2026-12-06), and under them only the picked part's content: Level
-- (your level and XP), Quests (a painting a zone), Dungeons, Professions, Gear (Pre-Raid BiS and each tier set, an icon a
-- piece) or Raids. A click on a piece or a place opens its own page. What adds the most is a tab of its own
-- (CP.renderGains, at the end).
local _, RG = ...
local CP = {}
RG.CharPage = CP
local floor, ceil, min, max = math.floor, math.ceil, math.min, math.max

local WHITE8 = "Interface\\Buttons\\WHITE8X8"
local MEDIA = "Interface\\AddOns\\Waypath\\Media\\"
-- (a gold cup: WoW Forever's Achievement_General is the game's logo, not a crest)
local CREST = "Interface\\Icons\\Achievement_Quests_Completed_08"
local function K() return RG.UIKit end
local function S() return RG.UIState end
local function sz(n) return K().sz(n) end
local function T() return K().T end
local function refresh() if RG.RefreshUINow then RG.RefreshUINow() end end

-- a colour a part: gold Level, purple Dungeons (the guide's dungeon boxes), green Professions, blue Gear, orange Raids
local COL = {
  level = { 0.957, 0.82, 0.447 }, quests = { 0.373, 0.816, 0.753 }, dungeons = { 0.643, 0.553, 0.941 }, profs = { 0.49, 0.788, 0.541 },
  gear = { 0.373, 0.639, 0.941 }, raids = { 0.925, 0.541, 0.294 },
}
local RECIPE_COL = { 0.31, 0.604, 0.416 }
local GREEN, AMBER = { 0.49, 0.788, 0.541 }, { 0.878, 0.659, 0.306 }
local ICON = {
  level = "Interface\\Icons\\Achievement_Level_60", dungeons = "Interface\\Icons\\Achievement_Dungeon_GloryoftheHero",
  gear = "Interface\\Icons\\INV_Helmet_29", raids = "Interface\\Icons\\Achievement_Boss_Onyxia",
  profs = "Interface\\Icons\\Trade_BlackSmithing", quests = "Interface\\Icons\\INV_Scroll_03",
}
local PROF_ICON = { Cooking = "Interface\\Icons\\INV_Misc_Food_15", Fishing = "Interface\\Icons\\Trade_Fishing", ["First Aid"] = "Interface\\Icons\\Spell_Holy_SealOfSacrifice" }
local function profIcon(name)
  local P = name and RG.PROFESSIONS and RG.PROFESSIONS[name]
  return (P and P.icon) or PROF_ICON[name or ""] or "Interface\\Icons\\INV_Misc_QuestionMark"
end
-- (a click on a part no longer goes to another page: the parts are tabs over their own content, the user's ask of
-- 2026-12-06)
-- Zone Quests for a zone (Journey > Questing, the tracker following it)
local function openZone(zone)
  if RG.QuestPage and RG.QuestPage.followZone then RG.QuestPage.followZone(zone) end
  if RG.ShowTab then RG.ShowTab("route") end
end
local function gainText(g)
  if g >= 0.05 then return string.format("+%.1f%%", g) end
  return "+<0.1%"
end
local function rankName(p) return p.rank.name end
local function nextLine(c)
  if c.nextRank then return c.pct .. "%  \194\183  " .. c.nextRank.name .. " at " .. c.nextRank.from .. "%" end
  return c.pct .. "%  \194\183  every part complete"
end

-- ---------------------------------------------------------------------------
-- Small pieces
-- ---------------------------------------------------------------------------
local function gradient(tex, orient, a, b)
  tex:SetColorTexture(1, 1, 1, 1)
  if tex.SetGradient and CreateColor then tex:SetGradient(orient, CreateColor(a[1], a[2], a[3], a[4]), CreateColor(b[1], b[2], b[3], b[4]))
  elseif tex.SetGradientAlpha then tex:SetGradientAlpha(orient, a[1], a[2], a[3], a[4], b[1], b[2], b[3], b[4]) end
end
local function tex(c, key, layer)
  local t = c[key]
  if not t then t = c:CreateTexture(nil, layer or "ARTWORK"); c[key] = t end
  t:Show()
  return t
end
local function fs(c, key)
  local f = c[key]
  if not f then f = c:CreateFontString(nil, "OVERLAY"); f:SetJustifyH("LEFT"); c[key] = f end
  f:SetWordWrap(false)
  f:Show()
  return f
end
local function color(f, col) f:SetTextColor(col[1], col[2], col[3], 1) end
local function hideKeys(c, keys) for _, k in ipairs(keys) do if c[k] then c[k]:Hide() end end end
-- a frame's tooltip: self.tipFn(GameTooltip) fills it
local function tipEnter(self)
  if not self.tipFn then return end
  GameTooltip:SetOwner(self, self.tipAnchor or "ANCHOR_RIGHT")
  self.tipFn(GameTooltip)
  GameTooltip:Show()
end
local function tipLeave() GameTooltip:Hide() end
-- a pooled button in c[pool][i]: a highlight, a click calling self.fn, a tooltip from self.tipFn
local function pooled(c, pool, i)
  c[pool] = c[pool] or {}
  local b = c[pool][i]
  if not b then
    b = CreateFrame("Button", nil, c)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.04)
    b:RegisterForClicks("AnyUp")
    b:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
    b:SetScript("OnEnter", tipEnter); b:SetScript("OnLeave", tipLeave)
    c[pool][i] = b
  end
  b:Show()
  return b
end
local function hidePool(c, pool, from) for i = from, #(c[pool] or {}) do c[pool][i]:Hide() end end
-- a bar: its track and how much of it is filled
local function bar(c, key, x, y, w, h, frac, col)
  local bg = tex(c, key .. "Bg", "ARTWORK")
  local t = T()
  bg:SetColorTexture(t.line[1], t.line[2], t.line[3], 1)
  bg:ClearAllPoints(); bg:SetPoint("TOPLEFT", c, "TOPLEFT", x, -y); bg:SetSize(max(1, w), h)
  local fill = tex(c, key .. "Fill", "OVERLAY")
  fill:SetColorTexture(col[1], col[2], col[3], 1)
  fill:ClearAllPoints(); fill:SetPoint("TOPLEFT", bg, "TOPLEFT", 0, 0)
  local fw = floor(w * max(0, min(1, frac or 0)) + 0.5)
  fill:SetSize(max(1, fw), h); fill:SetShown(fw > 0)
end
-- an icon with a thin edge
local function icon(c, key, texture, x, y, size, edge, dim)
  local e = tex(c, key .. "Edge", "ARTWORK")
  edge = edge or T().line
  e:SetColorTexture(edge[1], edge[2], edge[3], 1)
  e:ClearAllPoints(); e:SetPoint("TOPLEFT", c, "TOPLEFT", x, -y); e:SetSize(size, size)
  local i = tex(c, key, "OVERLAY")
  i:SetTexture(texture); i:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  i:ClearAllPoints(); i:SetPoint("TOPLEFT", e, "TOPLEFT", 1, -1); i:SetPoint("BOTTOMRIGHT", e, "BOTTOMRIGHT", -1, 1)
  local k = dim and 0.4 or 1
  i:SetVertexColor(k, k, k, 1)
  if i.SetDesaturated then i:SetDesaturated(dim and true or false) end
  return i, e
end

-- ---------------------------------------------------------------------------
-- The banner: your rank over a painting of the next place to go
-- ---------------------------------------------------------------------------
local function openPlace(e)
  if not e then return end
  if e.kind == "raid" and RG.ShowRaid then RG.ShowRaid(e.place) return end
  if e.kind == "dungeon" and RG.ShowDungeon then RG.ShowDungeon(e.place) return end
end
local function bannerRow(n, c0)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "charbanner", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local H = sz(150)
  local t = T()
  local place = RG.CompletionNextPlace and RG.CompletionNextPlace()
  local bg = tex(c, "bg", "BACKGROUND")
  bg:SetColorTexture(t.panel[1], t.panel[2], t.panel[3], 1); bg:ClearAllPoints(); bg:SetPoint("TOPLEFT"); bg:SetSize(W, H)
  local art = place and RG.PlaceArt and { RG.PlaceArt(place.place) } or nil
  if not (art and art[1]) and RG.PlaceArt and RG.ZoneName then art = { RG.PlaceArt(RG.ZoneName()) } end
  -- the painting fills the banner: the whole of its width, a band of its height a little above the middle (or the
  -- middle of its width, for one wider than the banner)
  local pic = tex(c, "art", "BORDER")
  if art and art[1] then
    local l, rr, tt, bb, ratio = art[2] or 0, art[3] or 1, art[4] or 0, art[5] or 1, art[6] or 1.6
    local want = W / H
    if ratio < want then
      local f = ratio / want
      local span = (bb - tt) * f
      local top = max(tt, min(bb - span, tt + (bb - tt) * 0.42 - span / 2))
      tt, bb = top, top + span
    else
      local f = want / ratio
      local mid, half = (l + rr) / 2, (rr - l) * f / 2
      l, rr = mid - half, mid + half
    end
    pic:SetTexture(art[1]); pic:SetTexCoord(l, rr, tt, bb); pic:SetVertexColor(1, 1, 1, 1)
    pic:ClearAllPoints(); pic:SetPoint("TOPLEFT"); pic:SetSize(W, H)
  else pic:Hide() end
  -- (the words stand on the left and at the foot: the picture darkens toward them)
  local shade = tex(c, "shade", "ARTWORK")
  shade:ClearAllPoints(); shade:SetPoint("TOPLEFT"); shade:SetSize(W, H)
  gradient(shade, "HORIZONTAL", { 0.071, 0.051, 0.035, 0.94 }, { 0.071, 0.051, 0.035, 0.15 })
  local foot = tex(c, "shadeFoot", "ARTWORK")
  foot:ClearAllPoints(); foot:SetPoint("BOTTOMLEFT", c, "TOPLEFT", 0, -H); foot:SetSize(W, floor(H * 0.55))
  gradient(foot, "VERTICAL", { 0.071, 0.051, 0.035, 0.75 }, { 0.071, 0.051, 0.035, 0 })
  local edge = tex(c, "edge", "OVERLAY")
  edge:SetColorTexture(t.edge[1], t.edge[2], t.edge[3], 1); edge:ClearAllPoints(); edge:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -(H - 1)); edge:SetSize(W, 1)
  -- the rank
  local pad = sz(22)
  local crestSize = sz(52)
  icon(c, "crest", CREST, pad, sz(24), crestSize, t.edge)
  local rk = fs(c, "rank")
  RG.UIFontHead(rk, sz(34)); color(rk, t.title)
  rk:SetText(c0.rank.name)
  local tx = pad + crestSize + sz(14)
  rk:ClearAllPoints(); rk:SetPoint("TOPLEFT", c, "TOPLEFT", tx, -sz(20))
  local line = fs(c, "rankLine")
  RG.UIFont(line, sz(12)); color(line, t.text)
  line:SetText(nextLine(c0))
  line:ClearAllPoints(); line:SetPoint("TOPLEFT", c, "TOPLEFT", tx + 2, -sz(62))
  local bw = min(sz(240), max(sz(120), W * 0.32))
  bar(c, "rankBar", tx + 2, sz(84), bw, 3, c0.frac, t.gold)
  c.marks = c.marks or {}
  for i, rnk in ipairs(RG.COMPLETION_RANKS) do
    local m = c.marks[i]
    if not m then m = c:CreateTexture(nil, "OVERLAY"); c.marks[i] = m end
    local isNext = c0.nextRank and rnk[1] == c0.nextRank.name
    if rnk[2] > 0 and rnk[2] < 100 then
      local col = isNext and t.title or t.edge
      m:SetColorTexture(col[1], col[2], col[3], 1)
      m:SetSize(1, isNext and 9 or 7)
      m:ClearAllPoints(); m:SetPoint("TOPLEFT", c, "TOPLEFT", tx + 2 + floor(bw * rnk[2] / 100), -(sz(84) - (isNext and 3 or 2)))
      m:Show()
    else m:Hide() end
  end
  local who = fs(c, "who")
  RG.UIFontHead(who, sz(14)); color(who, t.ink)
  local race = UnitRace and UnitRace("player") or ""
  local cls = UnitClass and UnitClass("player") or ""
  who:SetText((UnitName and UnitName("player") or "") .. "  \194\183  " .. race .. " " .. cls .. "  \194\183  level " .. (UnitLevel and UnitLevel("player") or 1))
  who:ClearAllPoints(); who:SetPoint("TOPLEFT", c, "TOPLEFT", pad, -(H - sz(32)))
  -- the next place to go, at the right (as wide as its words, at most 45% of the banner); your name has the rest
  local right = W - pad
  local lab, nm, sub = fs(c, "placeLabel"), fs(c, "placeName"), fs(c, "placeSub")
  local placeW = 0
  if place then
    RG.UIFontLabel(lab, sz(9)); color(lab, t.gold); lab:SetText("NEXT PLACE TO GO"); lab:SetJustifyH("RIGHT")
    RG.UIFontHead(nm, sz(17)); color(nm, t.title); nm:SetText(place.place); nm:SetJustifyH("RIGHT")
    RG.UIFont(sub, sz(11)); color(sub, t.text); sub:SetText((place.sub or ""):gsub("^%a+: ", "")); sub:SetJustifyH("RIGHT")
    for _, f in ipairs({ lab, nm, sub }) do f:SetWidth(0); placeW = max(placeW, ceil(f:GetStringWidth() or 0)) end
    local mw = min(placeW, floor(W * 0.45))
    placeW = mw
    for _, f in ipairs({ lab, nm, sub }) do f:SetWidth(mw) end
    sub:ClearAllPoints(); sub:SetPoint("BOTTOMRIGHT", c, "TOPLEFT", right, -(H - sz(16)))
    nm:ClearAllPoints(); nm:SetPoint("BOTTOMRIGHT", sub, "TOPRIGHT", 0, sz(3))
    lab:ClearAllPoints(); lab:SetPoint("BOTTOMRIGHT", nm, "TOPRIGHT", 0, sz(4))
  else hideKeys(c, { "placeLabel", "placeName", "placeSub" }) end
  who:SetWidth(max(sz(60), W - 2 * pad - (placeW > 0 and (placeW + sz(16)) or 0)))
  -- a click on the banner goes to that place
  local hit = pooled(c, "hit", 1)
  hit:ClearAllPoints(); hit:SetPoint("TOPLEFT"); hit:SetSize(W, H)
  hit.fn = place and function() openPlace(place) end or nil
  hit.tipFn = place and function(tt) tt:SetText(place.place, 1, 1, 1); tt:AddLine(place.sub or "", t.dim[1], t.dim[2], t.dim[3], true) end or nil
  hit.hl:SetShown(place ~= nil)
  c.line = { key = "charbanner", title = c0.rank.name, sub = line:GetText(), right = place and place.place or nil }
  r.h = H + sz(14)
  r:Show()
  return n
end

-- ---------------------------------------------------------------------------
-- The six parts side by side (on two lines when the list is narrow). They're tabs: the one picked shows its own content
-- under them, and only that (the user's ask of 2026-12-06: no more scrolling past everything, no jumps to other pages).
-- ---------------------------------------------------------------------------
-- the part picked: remembered per character; at first, the first one not complete
function CP.picked(c0)
  local k = RG.db and RG.db.charPart
  if k and c0.parts[k] then return k end
  for _, key in ipairs(c0.order) do
    local p = c0.parts[key]
    if p.counted and p.frac < 1 then return key end
  end
  return c0.order[1]
end
local function partsRow(n, c0)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "charparts", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local t = T()
  local gap = sz(18)
  local cols = W >= #c0.order * sz(112) + (#c0.order - 1) * gap and #c0.order or 3
  local cw = floor((W - (cols - 1) * gap) / cols)
  local h = sz(82)
  local pad = sz(7)
  local on = CP.picked(c0)
  for i, key in ipairs(c0.order) do
    local p = c0.parts[key]
    local b = pooled(c, "parts", i)
    local col, row = (i - 1) % cols, floor((i - 1) / cols)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", col * (cw + gap), -(pad + row * (h + 2 * pad + sz(8)))); b:SetSize(cw, h)
    -- the picked one: lifted, with the accent under it (as the page's tabs)
    local picked = key == on
    local bg = tex(b, "tabBg", "BACKGROUND")
    bg:SetColorTexture(t.pick[1], t.pick[2], t.pick[3], 1); bg:ClearAllPoints()
    bg:SetPoint("TOPLEFT", b, "TOPLEFT", -pad, pad); bg:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", pad, -pad)
    bg:SetShown(picked)
    local ul = tex(b, "tabLine", "BORDER")
    ul:SetColorTexture(t.gold[1], t.gold[2], t.gold[3], 1); ul:ClearAllPoints()
    ul:SetPoint("TOPLEFT", b, "BOTTOMLEFT", -pad, -pad); ul:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", pad, -pad); ul:SetHeight(2)
    ul:SetShown(picked)
    b.hl:ClearAllPoints(); b.hl:SetPoint("TOPLEFT", b, "TOPLEFT", -pad, pad); b.hl:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", pad, -pad)
    local ic = key == "profs" and (p.list and p.list[1] and p.list[1].name and profIcon(p.list[1].name)) or ICON[key]
    icon(b, "ic", ic or ICON[key], 0, 2, sz(26))
    local cnt = fs(b, "count")
    -- (the numbers in the window's gold: six colours of number sat on the brown window, the review of 2026-12-09)
    RG.UIFontHead(cnt, p.counted and sz(22) or sz(15)); color(cnt, p.counted and t.title or t.dim)
    cnt:SetText(p.value or "")
    cnt:SetWidth(cw - sz(36)); cnt:ClearAllPoints(); cnt:SetPoint("LEFT", b, "TOPLEFT", sz(36), -(2 + floor(sz(26) / 2)))
    local nm = fs(b, "name")
    if RG.UIFontSemi then RG.UIFontSemi(nm, sz(12)) else RG.UIFont(nm, sz(12)) end
    color(nm, picked and t.title or t.text); nm:SetText(p.label); nm:SetWidth(cw)
    nm:ClearAllPoints(); nm:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -sz(36))
    bar(b, "bar", 0, sz(55), cw, 3, p.frac, COL[key])
    local nx = fs(b, "next")
    RG.UIFont(nx, sz(10.5)); color(nx, t.dim)
    local words
    if key == "profs" then words = "Skill " .. RG.CompletionNumber(p.skill or 0) .. "  \194\183  recipes " .. RG.CompletionNumber(p.rec or 0) .. " / " .. RG.CompletionNumber(p.recMax or 0)
    elseif key == "gear" then words = "BiS " .. (p.bisHave or 0) .. " / " .. #(p.bis or {}) .. "  \194\183  tier " .. (p.tierHave or 0) .. " / " .. (p.tierTotal or 0)
    elseif key == "raids" then words = p.counted and "Raids cleared once" or "Counts once a raid opens"
    elseif key == "dungeons" then words = "Completed"
    else words = p.next or "" end
    nx:SetText(words); nx:SetWidth(cw)
    nx:ClearAllPoints(); nx:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -sz(64))
    b.fn = function() RG.db.charPart = key; refresh() end
    b.tipFn = function(tt)
      tt:SetText(p.label .. (p.counted and ("  " .. p.pct .. "%") or ""), 1, 1, 1)
      for _, l in ipairs(p.lines or {}) do tt:AddDoubleLine(l[1], l[2], 0.85, 0.8, 0.7, 1, 1, 1) end
    end
  end
  hidePool(c, "parts", #c0.order + 1)
  local lines = ceil(#c0.order / cols)
  c.line = { key = "charparts", title = "parts", right = c0.pct .. "%" }
  r.h = lines * (h + 2 * pad) + (lines - 1) * sz(8) + sz(10)
  r:Show()
  return n
end

-- ---------------------------------------------------------------------------
-- Gear: Pre-Raid BiS and each tier set, an icon a piece (lit when you have it)
-- ---------------------------------------------------------------------------
local function openBis(inv)
  local s = S()
  s.bisWhere, s.bisSel = "pre", inv
  if RG.ShowTab then RG.ShowTab("bis") end
end
local function openTier(tier)
  local s = S()
  s.tierWant = tier
  if RG.ShowTab then RG.ShowTab("tiers") end
end
-- (a piece you have is green, worn or in your bags or bank: the user's ask of 2026-12-06)
local MARK = { worn = GREEN, equipped = GREEN, upgraded = COL.gear, bags = GREEN, bank = GREEN, owned = GREEN }
local function pieceIcon(c, i, id, have, mark, x, y, size, fn, note)
  local b = pooled(c, "pieces", i)
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", x, -y); b:SetSize(size, size)
  local edge = have and COL.gear or { 0.165, 0.114, 0.063 }
  icon(b, "ic", (RG.ItemIcon and RG.ItemIcon(id)) or 134400, 0, 0, size, edge, not have)
  local m = tex(b, "mark", "OVERLAY")
  local mc = mark and MARK[mark]
  if mc then
    m:SetTexture(MEDIA .. "Disc"); m:SetVertexColor(mc[1], mc[2], mc[3], 1)
    m:SetSize(max(7, sz(8)), max(7, sz(8))); m:ClearAllPoints(); m:SetPoint("CENTER", b, "BOTTOMRIGHT", -1, 1)
  else m:Hide() end
  b.itemID = id
  b.fn = fn
  b.tipAnchor = "ANCHOR_RIGHT"
  b.tipFn = function(tt)
    if not pcall(tt.SetItemByID, tt, id) then tt:SetText("Item " .. tostring(id)) end
    if note then tt:AddLine(note, 0.69, 0.62, 0.48, true) end
  end
  b.hl:SetShown(false)
  return b
end
local WHERE = { worn = "You wear it", bags = "In your bags", bank = "In your bank" }
local TSTATE = { equipped = "You wear it", owned = "You have it", upgraded = "Turned in for its Tier 0.5 piece", token = "Its token is in your bags", missing = "Still to get" }
local function gearRow(n, g)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "chargear", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local t = T()
  local labelW = sz(150)
  local size, gap = sz(30), sz(4)
  local y, pi = 0, 0
  c.labels = c.labels or {}
  local li = 0
  -- one line: its name and count at the left, then its pieces (onto more lines when they don't fit)
  local function group(x0, title, count, pieces, room)
    li = li + 1
    local box = c.labels[li]
    if not box then box = CreateFrame("Frame", nil, c); c.labels[li] = box end
    box:ClearAllPoints(); box:SetPoint("TOPLEFT", c, "TOPLEFT", x0, -y); box:SetSize(labelW - sz(8), size); box:Show()
    local a, b = fs(box, "title"), fs(box, "count")
    if RG.UIFontSemi then RG.UIFontSemi(a, sz(12)) else RG.UIFont(a, sz(12)) end
    color(a, t.title); a:SetText(title); a:SetWidth(labelW - sz(8)); a:ClearAllPoints(); a:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -1)
    RG.UIFont(b, sz(10.5)); color(b, t.dim); b:SetText(count); b:SetWidth(labelW - sz(8)); b:ClearAllPoints(); b:SetPoint("TOPLEFT", a, "BOTTOMLEFT", 0, -sz(2))
    local x, yy = x0 + labelW, y
    for _, pc in ipairs(pieces) do
      if x + size > x0 + room and x > x0 + labelW then x, yy = x0 + labelW, yy + size + gap end
      pi = pi + 1
      pieceIcon(c, pi, pc.id, pc.have, pc.mark, x, yy, size, pc.fn, pc.note)
      x = x + size + gap
    end
    return yy + size
  end
  -- Pre-Raid BiS
  local bisPieces = {}
  for _, b in ipairs(g.bis or {}) do
    bisPieces[#bisPieces + 1] = { id = b.id, have = b.have, mark = b.where, fn = function() openBis(b.inv) end, note = b.have and WHERE[b.where] or "Still to get" }
  end
  y = group(0, "Pre-Raid BiS", (g.bisHave or 0) .. " / " .. #bisPieces, bisPieces, W) + sz(10)
  -- the tier sets: each on its own line, however wide the window
  for _, s in ipairs(g.sets or {}) do
    local pieces = {}
    for _, sl in ipairs(s.slots) do
      local mark = sl.state == "equipped" and "equipped" or (sl.state == "upgraded" and "upgraded") or (sl.state == "owned" and "owned") or nil
      pieces[#pieces + 1] = { id = sl.id, have = sl.have, mark = mark, fn = function() openTier(s.set and s.set.key or s.tier) end, note = TSTATE[sl.state] }
    end
    y = group(0, s.tier, s.name .. "  \194\183  " .. s.have .. " / " .. s.total, pieces, W) + sz(10)
  end
  for j = li + 1, #c.labels do c.labels[j]:Hide() end
  hidePool(c, "pieces", pi + 1)
  c.line = { key = "chargear", title = "Pre-Raid BiS", right = (g.bisHave or 0) .. " / " .. #(g.bis or {}) }
  r.h = y
  r:Show()
  return n
end

-- ---------------------------------------------------------------------------
-- What adds the most: two columns of what's still to do and how much each is worth
-- ---------------------------------------------------------------------------
local function openGain(e)
  if e.kind == "zone" then openZone(e.zone)
  elseif e.kind == "item" then
    if e.tier and not e.sub:find("best in slot", 1, true) then openTier(e.tier) else openBis(e.inv) end
  elseif e.kind == "prof" or e.kind == "recipes" then if RG.ShowTab then RG.ShowTab("prof") end
  elseif e.kind == "skill" then if e.weapon and not e.learned and RG.WeaponMasterPin then RG.WeaponMasterPin(e.skill) end
  else openPlace(e) end
end
-- (the leaderboards' panel, CharBoard.lua, shows what adds the most too)
CP.openGain = openGain
function CP.gainIcon(e)
  if e.kind == "item" then return (RG.ItemIcon and RG.ItemIcon(e.id)) or 134400 end
  if e.kind == "dungeon" then return ICON.dungeons end
  if e.kind == "raid" then return ICON.raids end
  if e.kind == "zone" then return ICON.quests end
  if e.kind == "skill" then return e.icon or ICON.level end
  return profIcon(e.prof)
end
CP.gainText = gainText
local function gainsRow(n, list, top, plainSub)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "chargains", "chargains")
  local W = k.width() - 2 * (k.padx or 0)
  local t = T()
  local cols = W >= sz(560) and 2 or 1
  local gap = sz(26)
  local cw = floor((W - (cols - 1) * gap) / cols)
  local h = sz(48)
  for i, e in ipairs(list) do
    local b = pooled(c, "gains", i)
    local col, row = (i - 1) % cols, floor((i - 1) / cols)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", col * (cw + gap), -row * h); b:SetSize(cw, h)
    local wide = e.kind == "dungeon" or e.kind == "raid" or e.kind == "zone"
    local isz = sz(32)
    local pic = tex(b, "pic", "ARTWORK")
    local ic, edge = nil, nil
    if wide then
      hideKeys(b, { "ic", "icEdge" })
      local art = RG.PlaceArt and { RG.PlaceArt(e.place or e.zone) } or {}
      local pw, ph = isz * 2, isz
      if art[1] then
        local l, rr, tt, bb, ratio = art[2] or 0, art[3] or 1, art[4] or 0, art[5] or 1, art[6] or 2
        if ratio >= 2 then local keep = 2 / ratio; local mid, half = (l + rr) / 2, (rr - l) * keep / 2; l, rr = mid - half, mid + half end
        pic:SetTexture(art[1]); pic:SetTexCoord(l, rr, tt, bb)
      else pic:SetColorTexture(t.panel[1], t.panel[2], t.panel[3], 1) end
      pic:ClearAllPoints(); pic:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -floor((h - ph) / 2)); pic:SetSize(pw, ph)
    else
      pic:Hide()
      local texture = CP.gainIcon(e)
      ic, edge = icon(b, "ic", texture, isz, floor((h - isz) / 2), isz)
    end
    local tx = isz * 2 + sz(12)
    local gn = fs(b, "gain")
    if RG.UIFontSemi then RG.UIFontSemi(gn, sz(11.5)) else RG.UIFont(gn, sz(11.5)) end
    color(gn, GREEN); gn:SetText(gainText(e.gain)); gn:SetJustifyH("RIGHT")
    gn:ClearAllPoints(); gn:SetPoint("RIGHT", b, "TOPLEFT", cw, -floor(h / 2))
    local gw = ceil(gn:GetStringWidth() or 30)
    -- (a bar for the gain, against the biggest one on the page)
    if top and top > 0 then
      local bw = sz(54)
      local track, fill = tex(b, "gtrack", "ARTWORK"), tex(b, "gfill", "OVERLAY")
      track:SetColorTexture(t.line[1], t.line[2], t.line[3], 1); track:ClearAllPoints(); track:SetPoint("RIGHT", b, "TOPLEFT", cw - sz(48), -floor(h / 2)); track:SetSize(bw, 3)
      fill:SetColorTexture(GREEN[1], GREEN[2], GREEN[3], 1); fill:ClearAllPoints(); fill:SetPoint("LEFT", track, "LEFT", 0, 0)
      fill:SetSize(max(1, floor(bw * min(1, (e.gain or 0) / top) + 0.5)), 3)
      gw = sz(48) + bw
    else hideKeys(b, { "gtrack", "gfill" }) end
    local nm, sb = fs(b, "name"), fs(b, "sub")
    if RG.UIFontSemi then RG.UIFontSemi(nm, sz(12)) else RG.UIFont(nm, sz(12)) end
    color(nm, t.title); nm:SetText(e.name); nm:SetWidth(max(40, cw - tx - gw - sz(10)))
    nm:ClearAllPoints(); nm:SetPoint("TOPLEFT", b, "TOPLEFT", tx, -sz(8))
    -- (in a group of its kind the line needn't say "Quests: " again)
    RG.UIFont(sb, sz(11)); color(sb, t.dim); sb:SetText(plainSub and (tostring(e.sub or ""):gsub("^%a+: ", "")) or (e.sub or "")); sb:SetWidth(max(40, cw - tx - gw - sz(10)))
    nm:SetWordWrap(false); sb:SetWordWrap(false)
    sb:ClearAllPoints(); sb:SetPoint("TOPLEFT", nm, "BOTTOMLEFT", 0, -sz(3))
    local rule = tex(b, "rule", "BORDER")
    rule:SetColorTexture(t.line[1], t.line[2], t.line[3], 1); rule:ClearAllPoints(); rule:SetPoint("BOTTOMLEFT"); rule:SetSize(cw, 1)
    b.fn = function() openGain(e) end
    b.itemID = e.kind == "item" and e.id or nil
    b.tipFn = e.kind == "item" and function(tt)
      if not pcall(tt.SetItemByID, tt, e.id) then tt:SetText(e.name) end
      tt:AddLine(e.sub, 0.69, 0.62, 0.48, true)
    end or nil
  end
  hidePool(c, "gains", #list + 1)
  local lines = ceil(#list / cols)
  c.line = { key = "chargains", title = list[1] and list[1].name or "", right = list[1] and gainText(list[1].gain) or "" }
  r.h = lines * h + sz(6)
  r:Show()
  return n
end

-- ---------------------------------------------------------------------------
-- Professions: skill and recipes, a tile each
-- ---------------------------------------------------------------------------
local function rankOf(e)
  if not e.name then return "Pick one in Settings" end
  if not e.learned then return "Not learned yet" end
  local m = e.max or 0
  if m >= 300 then return "Artisan" elseif m >= 225 then return "Expert" elseif m >= 150 then return "Journeyman" end
  return "Apprentice"
end
local function profsRow(n, p)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "charprofs", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local t = T()
  local gap = sz(16)
  local cols = max(2, min(#p.list, floor((W + gap) / (sz(150) + gap))))
  local cw = floor((W - (cols - 1) * gap) / cols)
  local h = sz(92)
  for i, e in ipairs(p.list) do
    local b = pooled(c, "profs", i)
    local col, row = (i - 1) % cols, floor((i - 1) / cols)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", col * (cw + gap), -row * (h + sz(8))); b:SetSize(cw, h)
    icon(b, "ic", profIcon(e.name), 0, 0, sz(34), nil, not e.learned)
    local nm, rk = fs(b, "name"), fs(b, "rank")
    if RG.UIFontSemi then RG.UIFontSemi(nm, sz(12)) else RG.UIFont(nm, sz(12)) end
    color(nm, t.title); nm:SetText(e.name or "Main profession"); nm:SetWidth(cw - sz(44))
    nm:ClearAllPoints(); nm:SetPoint("TOPLEFT", b, "TOPLEFT", sz(44), -1)
    RG.UIFont(rk, sz(10.5)); color(rk, t.dim); rk:SetText(rankOf(e)); rk:SetWidth(cw - sz(44))
    rk:ClearAllPoints(); rk:SetPoint("TOPLEFT", nm, "BOTTOMLEFT", 0, -sz(2))
    local sl, sv = fs(b, "skillL"), fs(b, "skillV")
    RG.UIFont(sl, sz(10.5)); color(sl, t.mute); sl:SetText("Skill")
    sl:ClearAllPoints(); sl:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -sz(44))
    RG.UIFont(sv, sz(10.5)); color(sv, t.text); sv:SetText(e.skill .. " / 300"); sv:SetJustifyH("RIGHT")
    sv:ClearAllPoints(); sv:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, -sz(44))
    bar(b, "skillBar", 0, sz(59), cw, 2, e.skill / 300, COL.profs)
    local rl, rv = fs(b, "recL"), fs(b, "recV")
    RG.UIFont(rl, sz(10.5)); color(rl, t.mute); rl:SetText("Recipes")
    rl:ClearAllPoints(); rl:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -sz(66))
    RG.UIFont(rv, sz(10.5)); rv:SetJustifyH("RIGHT")
    local recWords, recFrac
    if not e.name then recWords = ""
    elseif (e.recTotal or 0) == 0 then recWords = "no recipes"
    elseif e.learned and not e.read then recWords = "open its window to count"
    else recWords = e.rec .. " / " .. e.recTotal; recFrac = e.rec / e.recTotal end
    color(rv, recFrac and t.text or t.dim); rv:SetText(recWords)
    rv:ClearAllPoints(); rv:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, -sz(66))
    rv:SetWidth(cw - sz(56))
    if recFrac then bar(b, "recBar", 0, sz(81), cw, 2, recFrac, RECIPE_COL)
    else hideKeys(b, { "recBarBg", "recBarFill" }) end
    b.fn = function() if RG.ShowTab then RG.ShowTab("prof") end end
    b.tipFn = function(tt)
      tt:SetText(e.name or "Main profession", 1, 1, 1)
      tt:AddDoubleLine("Skill", e.skill .. " / 300", 0.85, 0.8, 0.7, 1, 1, 1)
      if (e.recTotal or 0) > 0 then tt:AddDoubleLine("Recipes known", (e.read or not e.learned) and (e.rec .. " / " .. e.recTotal) or "not counted yet", 0.85, 0.8, 0.7, 1, 1, 1) end
      if e.learned and not e.read and (e.recTotal or 0) > 0 then tt:AddLine("Open its window once and Waypath+ counts the recipes you know.", 0.69, 0.62, 0.48, true) end
    end
  end
  hidePool(c, "profs", #p.list + 1)
  local lines = ceil(#p.list / cols)
  c.line = { key = "charprofs", title = "professions", right = p.pct .. "%" }
  r.h = lines * h + (lines - 1) * sz(8) + sz(6)
  r:Show()
  return n
end

-- ---------------------------------------------------------------------------
-- Dungeons: each one's painting, lit once it's Completed
-- ---------------------------------------------------------------------------
-- a place's painting on a tile: lit with a green tick once it's done, dark and grey until then (Dungeons and Raids)
local function placeTile(b, name, done)
  local t = T()
  local e = tex(b, "edge", "BACKGROUND")
  local ec = done and t.edge or { 0.165, 0.114, 0.063 }
  e:SetColorTexture(ec[1], ec[2], ec[3], 1); e:ClearAllPoints(); e:SetAllPoints(b)
  local pic = tex(b, "pic", "ARTWORK")
  local art = RG.PlaceArt and { RG.PlaceArt(name) } or {}
  if art[1] then
    local l, rr, tt, bb, ratio = art[2] or 0, art[3] or 1, art[4] or 0, art[5] or 1, art[6] or 2
    if ratio >= 2 then local keep = 2 / ratio; local mid, half = (l + rr) / 2, (rr - l) * keep / 2; l, rr = mid - half, mid + half
    else local keep = ratio / 2; local mid, half = (tt + bb) / 2, (bb - tt) * keep / 2; tt, bb = mid - half, mid + half end
    pic:SetTexture(art[1]); pic:SetTexCoord(l, rr, tt, bb)
  else pic:SetColorTexture(t.panel[1], t.panel[2], t.panel[3], 1) end
  pic:ClearAllPoints(); pic:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1); pic:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
  local kk = done and 1 or 0.42
  pic:SetVertexColor(kk, kk, kk, 1)
  if pic.SetDesaturated then pic:SetDesaturated(not done) end
  local disc, tick = tex(b, "disc", "OVERLAY"), tex(b, "tick", "OVERLAY")
  if done then
    local ds = max(11, sz(13))
    disc:SetTexture(MEDIA .. "Disc"); disc:SetVertexColor(GREEN[1], GREEN[2], GREEN[3], 1); disc:SetSize(ds, ds)
    disc:ClearAllPoints(); disc:SetPoint("TOPRIGHT", b, "TOPRIGHT", -3, -3)
    tick:SetTexture(MEDIA .. "Check"); tick:SetVertexColor(0.071, 0.051, 0.035, 1); tick:SetSize(ds - 3, ds - 3)
    tick:ClearAllPoints(); tick:SetPoint("CENTER", disc, "CENTER", 0, 0)
    if disc.SetDrawLayer then tick:SetDrawLayer("OVERLAY", 2) end
  else disc:Hide(); tick:Hide() end
end
-- the tiles' grid, as wide as the list: { columns, tile width, tile height, gap }
local function tileGrid(W)
  local gap = sz(6)
  local cols = max(3, floor((W + gap) / (sz(88) + gap)))
  local cw = floor((W - (cols - 1) * gap) / cols)
  return cols, cw, floor(cw / 2), gap
end

-- A part's places as named lines, three across: the place's picture, its name, where it stands at the right and a bar
-- under the name (they were a grid of pictures with no names, dark until done: which zone was which only a tooltip
-- said; the review of 2026-12-09). cells = { { name, right, rightColor, frac, done, fn, tipFn } }
local function placeLines(n, key, cells, lineRight)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, key, key)
  local W = k.width() - 2 * (k.padx or 0)
  local t = T()
  local gap = sz(26)
  local cols = (W >= sz(760) and 3) or (W >= sz(470) and 2) or 1
  local cw = floor((W - (cols - 1) * gap) / cols)
  local h = sz(44)
  local ph = sz(28)
  local pw = ph * 2
  for i, e in ipairs(cells) do
    local b = pooled(c, "cells", i)
    local col, row = (i - 1) % cols, floor((i - 1) / cols)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", col * (cw + gap), -row * h); b:SetSize(cw, h)
    local edge, pic = tex(b, "edge", "BACKGROUND"), tex(b, "pic", "ARTWORK")
    local ec = e.done and GREEN or t.edge
    edge:SetColorTexture(ec[1], ec[2], ec[3], 1); edge:ClearAllPoints(); edge:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -floor((h - ph) / 2) + 1); edge:SetSize(pw + 2, ph + 2)
    local art = RG.PlaceArt and { RG.PlaceArt(e.name) } or {}
    if art[1] then
      local l, rr, tt, bb, ratio = art[2] or 0, art[3] or 1, art[4] or 0, art[5] or 1, art[6] or 2
      if ratio >= 2 then local keep = 2 / ratio; local mid, half = (l + rr) / 2, (rr - l) * keep / 2; l, rr = mid - half, mid + half
      else local keep = ratio / 2; local mid, half = (tt + bb) / 2, (bb - tt) * keep / 2; tt, bb = mid - half, mid + half end
      pic:SetTexture(art[1]); pic:SetTexCoord(l, rr, tt, bb)
    else pic:SetColorTexture(t.panel[1], t.panel[2], t.panel[3], 1) end
    pic:ClearAllPoints(); pic:SetPoint("TOPLEFT", edge, "TOPLEFT", 1, -1); pic:SetSize(pw, ph)
    pic:SetVertexColor(1, 1, 1, 1)
    local tx = pw + 2 + sz(10)
    local rt = fs(b, "right")
    RG.UIFont(rt, sz(11)); color(rt, e.rightColor or t.dim); rt:SetText(e.right or ""); rt:SetJustifyH("RIGHT"); rt:SetWordWrap(false)
    rt:ClearAllPoints(); rt:SetPoint("TOPRIGHT", b, "TOPLEFT", cw, -sz(8))
    local rw = ceil(rt:GetStringWidth() or 30)
    local nm = fs(b, "name")
    if RG.UIFontSemi then RG.UIFontSemi(nm, sz(12)) else RG.UIFont(nm, sz(12)) end
    color(nm, e.done and GREEN or t.ink); nm:SetText(e.name); nm:SetWidth(max(40, cw - tx - rw - sz(8))); nm:SetWordWrap(false)
    nm:ClearAllPoints(); nm:SetPoint("TOPLEFT", b, "TOPLEFT", tx, -sz(8))
    bar(b, "bar", tx, sz(29), cw - tx, 3, e.frac or 0, e.done and GREEN or t.gold)
    local rule = tex(b, "rule", "BORDER")
    rule:SetColorTexture(t.line[1], t.line[2], t.line[3], 1); rule:ClearAllPoints(); rule:SetPoint("BOTTOMLEFT"); rule:SetSize(cw, 1)
    b.fn, b.tipFn = e.fn, e.tipFn
  end
  hidePool(c, "cells", #cells + 1)
  local lines = max(1, ceil(#cells / cols))
  c.line = { key = key, title = key == "chardungeons" and "dungeons" or "quests", right = lineRight }
  r.h = lines * h + sz(6)
  r:Show()
  return n
end

local function dungeonsRow(n, p)
  local cells = {}
  for _, d in ipairs(p.list) do
    local done = d.st.complete
    local ok, all = 0, 0
    for _, chk in ipairs(d.st.checks or {}) do all = all + 1; if chk.ok then ok = ok + 1 end end
    cells[#cells + 1] = { name = d.name, done = done, frac = done and 1 or (all > 0 and ok / all or 0),
      right = done and "Completed" or (d.from and (d.from .. "-" .. d.to) or ""), rightColor = done and GREEN or nil,
      fn = function() if RG.ShowDungeon then RG.ShowDungeon(d.name) end end,
      tipFn = function(tt)
        tt:SetText(d.name, 1, 1, 1)
        if d.from then tt:AddLine("Levels " .. d.from .. "-" .. d.to, 0.69, 0.62, 0.48) end
        tt:AddLine(done and "Completed" or "Not completed yet", done and GREEN[1] or 0.85, done and GREEN[2] or 0.8, done and GREEN[3] or 0.7)
        for _, chk in ipairs(d.st.checks or {}) do
          local cc = chk.ok and GREEN or { 0.69, 0.62, 0.48 }
          tt:AddLine((chk.ok and "|TInterface\\AddOns\\Waypath\\Media\\Check:0|t " or "   ") .. chk.text, cc[1], cc[2], cc[3], true)
        end
      end }
  end
  return placeLines(n, "chardungeons", cells, p.value)
end

-- ---------------------------------------------------------------------------
-- Raids: a painting each, as the dungeons are: lit with a tick once cleared, grey until then (the user's ask of
-- 2026-12-05: no words under the pictures). The tooltip says when it opens and which bosses are down.
-- ---------------------------------------------------------------------------
local function raidsRow(n, p)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "charraids", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local list = p.list or {}
  local cols, cw, ch, gap = tileGrid(W)
  for i, rd in ipairs(list) do
    local b = pooled(c, "raids", i)
    local col, row = (i - 1) % cols, floor((i - 1) / cols)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", col * (cw + gap), -row * (ch + gap)); b:SetSize(cw, ch)
    placeTile(b, rd.raid, rd.cleared and true or false)
    local known = RG.RAID_ORDER and (function() for _, x in ipairs(RG.RAID_ORDER) do if x.raid == rd.raid then return true end end end)()
    b.fn = (known and RG.ShowRaid and RG.RaidShown and RG.RaidShown()) and function() RG.ShowRaid(rd.raid) end or nil
    b.hl:SetShown(b.fn ~= nil)
    b.tipFn = function(tt)
      tt:SetText(rd.raid, 1, 1, 1)
      if rd.later then tt:AddLine("Announced for later. It counts once it opens.", 0.69, 0.62, 0.48, true)
      elseif not rd.open then tt:AddLine("Opens " .. (rd.opens or "") .. ". It counts from that day.", 0.69, 0.62, 0.48, true)
      else
        tt:AddLine(rd.cleared and "Cleared" or ("Not cleared yet: " .. (rd.down or 0) .. " of " .. #rd.bosses .. (#rd.bosses == 1 and " boss" or " bosses") .. " down"),
          rd.cleared and GREEN[1] or 0.85, rd.cleared and GREEN[2] or 0.8, rd.cleared and GREEN[3] or 0.7)
        local k2 = RG.db and RG.db.raidKills and RG.db.raidKills[rd.raid] or {}
        for _, boss in ipairs(rd.bosses) do
          local cc = k2[boss] and GREEN or { 0.69, 0.62, 0.48 }
          tt:AddLine((k2[boss] and ("|T" .. MEDIA .. "Check:0|t ") or "   ") .. boss, cc[1], cc[2], cc[3])
        end
      end
    end
  end
  hidePool(c, "raids", #list + 1)
  local lines = ceil(#list / cols)
  c.line = { key = "charraids", title = "raids", right = p.value }
  r.h = lines * ch + max(0, lines - 1) * gap + sz(8)
  r:Show()
  return n
end

-- ---------------------------------------------------------------------------
-- Level: your level, and how far to the next
-- ---------------------------------------------------------------------------
local function levelRow(n, p)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "charlevel", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local t = T()
  local lvl, cap = p.lvl or 1, p.cap or 60
  local big = fs(c, "big")
  RG.UIFontHead(big, sz(34)); color(big, COL.level)
  big:SetWidth(0); big:SetText(tostring(lvl))
  big:ClearAllPoints(); big:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -sz(6))
  local x = ceil(big:GetStringWidth() or sz(40)) + sz(18)
  local frac, words = 1, "Max level"
  if lvl < cap then
    local xp = tonumber(UnitXP and UnitXP("player")) or 0
    local mx = tonumber(UnitXPMax and UnitXPMax("player")) or 0
    local rest = tonumber(GetXPExhaustion and GetXPExhaustion())
    frac = mx > 0 and min(1, xp / mx) or 0
    words = RG.CompletionNumber(xp) .. " / " .. RG.CompletionNumber(mx) .. " XP to level " .. (lvl + 1)
      .. ((rest and rest > 0) and ("  \194\183  " .. RG.CompletionNumber(rest) .. " rested") or "")
  end
  local line = fs(c, "xpText")   -- (not "line": c.line is the row's own record, for the harness and the search)
  RG.UIFont(line, sz(12)); color(line, t.text)
  line:SetText(words); line:SetWidth(max(sz(60), W - x))
  line:ClearAllPoints(); line:SetPoint("TOPLEFT", c, "TOPLEFT", x, -sz(9))
  bar(c, "xp", x, sz(30), max(sz(60), min(sz(360), W - x)), 4, frac, COL.level)
  local sub = fs(c, "sub")
  RG.UIFont(sub, sz(11)); color(sub, t.dim)
  sub:SetText("Level " .. lvl .. " of " .. cap); sub:SetWidth(max(sz(60), W - x))
  sub:ClearAllPoints(); sub:SetPoint("TOPLEFT", c, "TOPLEFT", x, -sz(42))
  c.line = { key = "charlevel", title = "Level " .. lvl, sub = words }
  -- each skill: a tile with its icon, rank and bar (dim until learned; a weapon not learned: click for its master)
  local skills = p.skills or {}
  local top = sz(74)
  local gap = sz(16)
  local cols = max(2, floor((W + gap) / (sz(170) + gap)))
  local cw = floor((W - (cols - 1) * gap) / cols)
  local h = sz(40)
  for i, s in ipairs(skills) do
    local b = pooled(c, "skills", i)
    local col, row = (i - 1) % cols, floor((i - 1) / cols)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", col * (cw + gap), -(top + row * (h + sz(6)))); b:SetSize(cw, h)
    local isz = sz(26)
    icon(b, "ic", s.icon or ICON.level, 0, 0, isz, nil, not s.learned)
    local nm, vl = fs(b, "name"), fs(b, "value")
    if RG.UIFontSemi then RG.UIFontSemi(nm, sz(11.5)) else RG.UIFont(nm, sz(11.5)) end
    color(nm, s.learned and t.title or t.dim); nm:SetText(s.name)
    nm:ClearAllPoints(); nm:SetPoint("TOPLEFT", b, "TOPLEFT", isz + sz(8), -1)
    RG.UIFont(vl, sz(10.5)); color(vl, s.frac >= 1 and GREEN or (s.learned and t.text or t.dim))
    vl:SetText(s.learned and (s.rank .. " / " .. s.cap) or ("0 / " .. s.cap)); vl:SetJustifyH("RIGHT"); vl:SetWidth(0)
    vl:ClearAllPoints(); vl:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, -sz(2))
    nm:SetWidth(max(sz(30), cw - isz - sz(14) - ceil(vl:GetStringWidth() or 40)))
    bar(b, "skillBar", isz + sz(8), sz(20), cw - isz - sz(8), 2, s.frac, COL.level)
    local canPin = s.kind == "weapon" and not s.learned and RG.WeaponMasterPin ~= nil
    b.fn = canPin and function() RG.WeaponMasterPin(s.name) end or nil
    b.hl:SetShown(b.fn ~= nil)
    b.tipFn = function(tt)
      tt:SetText(s.name, 1, 1, 1)
      tt:AddDoubleLine("Skill", s.rank .. " / " .. s.cap, 0.85, 0.8, 0.7, 1, 1, 1)
      local note
      if s.kind == "riding" then note = "Apprentice Riding at level 40 makes it 75, Journeyman Riding at 60 makes it 150."
      elseif not s.learned and s.kind == "weapon" then
        local m = RG.WeaponMaster and RG.WeaponMaster(s.name)
        note = "Not learned yet: " .. (m and (m[4] .. " teaches it.") or "a weapon master teaches it.") .. " Click to put them on your map."
      elseif not s.learned then note = "Not learned yet."
      elseif s.frac < 1 and s.kind == "weapon" then note = "It rises as you fight with it, 5 a level at most." end
      if note then tt:AddLine(note, 0.69, 0.62, 0.48, true) end
    end
  end
  hidePool(c, "skills", #skills + 1)
  local lines = ceil(#skills / cols)
  if #skills > 0 then c.line.right = p.skillsFull .. " / " .. #skills .. " skills" end
  r.h = top + lines * h + max(0, lines - 1) * sz(6) + sz(6)
  if #skills == 0 then r.h = sz(68) end
  r:Show()
  return n
end

-- ---------------------------------------------------------------------------
-- Quests: a painting a zone, in the order you level through them, lit with a tick once every quest in it is done and
-- grey until then, with a thin gold line along its foot for how far you are (the user's pick Z2, 2026-12-06). A click
-- is Zone Quests for that zone.
-- ---------------------------------------------------------------------------
local function questsRow(n, p)
  -- (the zones with the most left first; the finished ones last)
  local list = {}
  for i, z in ipairs(p.zones or {}) do list[i] = z end
  table.sort(list, function(a, b)
    local la, lb = a.total - a.have, b.total - b.have
    if (la > 0) ~= (lb > 0) then return la > 0 end
    if la ~= lb then return la > lb end
    return a.name < b.name
  end)
  local cells = {}
  for _, z in ipairs(list) do
    local done = z.have >= z.total
    cells[#cells + 1] = { name = z.name, done = done, frac = z.have / max(1, z.total), right = z.have .. " / " .. z.total, rightColor = done and GREEN or nil,
      fn = function() openZone(z.name) end,
      tipFn = function(tt)
        tt:SetText(z.name, 1, 1, 1)
        local left = z.total - z.have
        tt:AddLine(z.have .. " of " .. z.total .. " quests done" .. (left > 0 and ("  \194\183  " .. left .. " to go") or ""),
          done and GREEN[1] or 0.85, done and GREEN[2] or 0.8, done and GREEN[3] or 0.7)
        tt:AddLine("Click: Zone Quests for " .. z.name, 0.96, 0.82, 0.45)
      end }
  end
  return placeLines(n, "charquests", cells, p.value)
end

-- ---------------------------------------------------------------------------
-- The page
-- ---------------------------------------------------------------------------
function CP.render()
  local k = K()
  local n = 0
  if not RG.Completion then return 0 end
  local c0 = RG.Completion()
  n = bannerRow(n, c0)
  n = partsRow(n, c0)
  -- the picked part's content, and only that, under a label with where it stands (What adds the most is a tab of its
  -- own: the user's asks of 2026-12-05 and 2026-12-06, so this page fits on one screen)
  local key = CP.picked(c0)
  local p = c0.parts[key]
  local D = "  \194\183  "
  local label = (key == "level" and ("Level" .. D .. (p.value or "")))
    or (key == "quests" and ("Quests" .. D .. RG.CompletionNumber(p.have or 0) .. " / " .. RG.CompletionNumber(p.total or 0) .. " done"))
    or (key == "dungeons" and ("Dungeons" .. D .. (p.value or "") .. " completed"))
    or (key == "raids" and ("Raids" .. D .. (p.counted and ((p.value or "") .. " cleared") or (p.value or ""))))
    or ((p.label or key) .. D .. (p.pct or 0) .. "%")
  n = n + 1
  k.setHeader(k.getRow(n), label)
  if key == "level" then n = levelRow(n, p)
  elseif key == "quests" then n = questsRow(n, p)
  elseif key == "dungeons" then n = dungeonsRow(n, p)
  elseif key == "profs" then n = profsRow(n, p)
  elseif key == "gear" then n = gearRow(n, p)
  elseif key == "raids" then n = raidsRow(n, p) end
  return n
end

-- Character > What Adds the Most: everything still to do, the most first, with how much of the whole each is worth (it
-- was a group on the Overview page; the user's ask of 2026-12-05, so that page fits on one screen). A click opens its
-- own page.
local GAINS_SHOWN = 30
function CP.renderGains()
  local k = K()
  if not RG.Completion then return 0 end
  local c0 = RG.Completion()
  local gains = RG.CompletionGains(GAINS_SHOWN)
  local n = 1
  k.setHeader(k.getRow(n), "What adds the most  \194\183  " .. c0.pct .. "% now")
  if #gains == 0 then
    n = n + 1
    local r = k.getRow(n)
    local c = RG.UICustomRow(r, "chargainsnone", "custom")
    local t = T()
    local f = fs(c, "text")
    RG.UIFontHead(f, sz(15)); color(f, t.ink); f:SetText("Nothing left to add: every part is complete")
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -sz(14))
    c.line = { key = "chargainsnone", title = f:GetText() }
    r.h = sz(46); r:Show()
    return n
  end
  -- groups by kind, each folding, the one with the biggest gain first; inside, best first (one list mixed raids,
  -- gear, zones and professions: the review of 2026-12-09)
  local GROUP = { raid = "Raids", dungeon = "Dungeons", item = "Gear", zone = "Quests", prof = "Professions", recipes = "Professions", skill = "Skills" }
  local groups, byLabel, top = {}, {}, 0
  for _, e in ipairs(gains) do
    local label = GROUP[e.kind] or "Other"
    local g = byLabel[label]
    if not g then g = { label = label, list = {}, best = 0 }; byLabel[label] = g; groups[#groups + 1] = g end
    g.list[#g.list + 1] = e
    g.best = max(g.best, e.gain or 0)
    top = max(top, e.gain or 0)
  end
  table.sort(groups, function(a, b) if a.best ~= b.best then return a.best > b.best end return a.label < b.label end)
  for _, g in ipairs(groups) do
    local open
    n, open = k.fold(n, "charFold", "gains:" .. g.label, g.label .. "  \194\183  " .. #g.list, false)
    if open then n = gainsRow(n, g.list, top, true) end
  end
  return n
end
