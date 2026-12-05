-- Waypath+ Character: the section at the top of the rail and its page, and the block over the satchel that shows the
-- same at a glance (the user's picks of 2026-12-05 on the "Waypath+ Character completion" canvas: B for the glance, N3's
-- rank for the whole, page 6's banner with page 3's row of Pre-Raid BiS, and a Character section in the rail too).
-- The numbers are Completion.lua's. UI.lua's RENDER.character draws the page; its updateHeader places the block.
-- The page, top to bottom: a banner (your rank over a painting of the next place to go), the five parts side by side,
-- Gear (Pre-Raid BiS and each tier set, an icon a piece), What adds the most, then Professions, Dungeons and Raids,
-- folded at first. A click on a part, a piece or a place opens its own page.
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
  level = { 0.957, 0.82, 0.447 }, dungeons = { 0.643, 0.553, 0.941 }, profs = { 0.49, 0.788, 0.541 },
  gear = { 0.373, 0.639, 0.941 }, raids = { 0.925, 0.541, 0.294 },
}
local RECIPE_COL = { 0.31, 0.604, 0.416 }
local GREEN, AMBER = { 0.49, 0.788, 0.541 }, { 0.878, 0.659, 0.306 }
local ICON = {
  level = "Interface\\Icons\\Achievement_Level_60", dungeons = "Interface\\Icons\\Achievement_Dungeon_GloryoftheHero",
  gear = "Interface\\Icons\\INV_Helmet_29", raids = "Interface\\Icons\\Achievement_Boss_Onyxia",
  profs = "Interface\\Icons\\Trade_BlackSmithing",
}
local PROF_ICON = { Cooking = "Interface\\Icons\\INV_Misc_Food_15", Fishing = "Interface\\Icons\\Trade_Fishing", ["First Aid"] = "Interface\\Icons\\Spell_Holy_SealOfSacrifice" }
local function profIcon(name)
  local P = name and RG.PROFESSIONS and RG.PROFESSIONS[name]
  return (P and P.icon) or PROF_ICON[name or ""] or "Interface\\Icons\\INV_Misc_QuestionMark"
end
-- where a click on a part goes
local PART_TAB = { level = "route", dungeons = "dungeons", profs = "prof", gear = "bis", raids = "raids" }
local function openPart(key)
  local tab = PART_TAB[key]
  if key == "raids" and not (RG.RaidShown and RG.RaidShown()) then return end
  if tab and RG.ShowTab then RG.ShowTab(tab) end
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
-- The five parts side by side (on two lines when the list is narrow)
-- ---------------------------------------------------------------------------
local function partsRow(n, c0)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "charparts", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local t = T()
  local gap = sz(18)
  local cols = W >= 5 * sz(120) + 4 * gap and 5 or 3
  local cw = floor((W - (cols - 1) * gap) / cols)
  local h = sz(82)
  for i, key in ipairs(c0.order) do
    local p = c0.parts[key]
    local b = pooled(c, "parts", i)
    local col, row = (i - 1) % cols, floor((i - 1) / cols)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", col * (cw + gap), -row * (h + sz(10))); b:SetSize(cw, h)
    local ic = key == "profs" and (p.list and p.list[1] and p.list[1].name and profIcon(p.list[1].name)) or ICON[key]
    icon(b, "ic", ic or ICON[key], 0, 2, sz(26))
    local cnt = fs(b, "count")
    RG.UIFontHead(cnt, p.counted and sz(22) or sz(15)); color(cnt, p.counted and COL[key] or t.dim)
    cnt:SetText(p.value or "")
    cnt:SetWidth(cw - sz(36)); cnt:ClearAllPoints(); cnt:SetPoint("LEFT", b, "TOPLEFT", sz(36), -(2 + floor(sz(26) / 2)))
    local nm = fs(b, "name")
    if RG.UIFontSemi then RG.UIFontSemi(nm, sz(12)) else RG.UIFont(nm, sz(12)) end
    color(nm, t.title); nm:SetText(p.label); nm:SetWidth(cw)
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
    b.fn = function() openPart(key) end
    b.tipFn = function(tt)
      tt:SetText(p.label .. (p.counted and ("  " .. p.pct .. "%") or ""), 1, 1, 1)
      for _, l in ipairs(p.lines or {}) do tt:AddDoubleLine(l[1], l[2], 0.85, 0.8, 0.7, 1, 1, 1) end
    end
  end
  hidePool(c, "parts", #c0.order + 1)
  local lines = ceil(#c0.order / cols)
  c.line = { key = "charparts", title = "parts", right = c0.pct .. "%" }
  r.h = lines * h + (lines - 1) * sz(10) + sz(8)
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
local MARK = { worn = GREEN, equipped = GREEN, upgraded = COL.gear, bags = AMBER, bank = AMBER, owned = AMBER }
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
  -- the tier sets: two to a line when they fit
  local setW = labelW + 8 * (size + gap)
  local perLine = (W >= 2 * setW + sz(30)) and 2 or 1
  local sets = g.sets or {}
  local i = 1
  while i <= #sets do
    local bottom = y
    for j = 0, perLine - 1 do
      local s = sets[i + j]
      if s then
        local pieces = {}
        for _, sl in ipairs(s.slots) do
          local mark = sl.state == "equipped" and "equipped" or (sl.state == "upgraded" and "upgraded") or (sl.state == "owned" and "owned") or nil
          pieces[#pieces + 1] = { id = sl.id, have = sl.have, mark = mark, fn = function() openTier(s.tier) end, note = TSTATE[sl.state] }
        end
        local x0 = j * floor(W / perLine)
        local b = group(x0, s.tier, s.name .. "  \194\183  " .. s.have .. " / " .. s.total, pieces, perLine == 2 and floor(W / 2) - sz(10) or W)
        bottom = max(bottom, b)
      end
    end
    y = bottom + sz(10)
    i = i + perLine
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
  if e.kind == "item" then
    if e.tier and not e.sub:find("best in slot", 1, true) then openTier(e.tier) else openBis(e.inv) end
  elseif e.kind == "prof" or e.kind == "recipes" then if RG.ShowTab then RG.ShowTab("prof") end
  else openPlace(e) end
end
local function gainsRow(n, list)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "chargains", "custom")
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
    local wide = e.kind == "dungeon" or e.kind == "raid"
    local isz = sz(32)
    local pic = tex(b, "pic", "ARTWORK")
    local ic, edge = nil, nil
    if wide then
      hideKeys(b, { "ic", "icEdge" })
      local art = RG.PlaceArt and { RG.PlaceArt(e.place) } or {}
      local pw, ph = isz * 2, isz
      if art[1] then
        local l, rr, tt, bb, ratio = art[2] or 0, art[3] or 1, art[4] or 0, art[5] or 1, art[6] or 2
        if ratio >= 2 then local keep = 2 / ratio; local mid, half = (l + rr) / 2, (rr - l) * keep / 2; l, rr = mid - half, mid + half end
        pic:SetTexture(art[1]); pic:SetTexCoord(l, rr, tt, bb)
      else pic:SetColorTexture(t.panel[1], t.panel[2], t.panel[3], 1) end
      pic:ClearAllPoints(); pic:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -floor((h - ph) / 2)); pic:SetSize(pw, ph)
    else
      pic:Hide()
      local texture = e.kind == "item" and ((RG.ItemIcon and RG.ItemIcon(e.id)) or 134400) or profIcon(e.prof)
      ic, edge = icon(b, "ic", texture, isz, floor((h - isz) / 2), isz)
    end
    local tx = isz * 2 + sz(12)
    local gn = fs(b, "gain")
    if RG.UIFontSemi then RG.UIFontSemi(gn, sz(11.5)) else RG.UIFont(gn, sz(11.5)) end
    color(gn, GREEN); gn:SetText(gainText(e.gain)); gn:SetJustifyH("RIGHT")
    gn:ClearAllPoints(); gn:SetPoint("RIGHT", b, "TOPLEFT", cw, -floor(h / 2))
    local gw = ceil(gn:GetStringWidth() or 30)
    local nm, sb = fs(b, "name"), fs(b, "sub")
    if RG.UIFontSemi then RG.UIFontSemi(nm, sz(12)) else RG.UIFont(nm, sz(12)) end
    color(nm, t.title); nm:SetText(e.name); nm:SetWidth(max(40, cw - tx - gw - sz(10)))
    nm:ClearAllPoints(); nm:SetPoint("TOPLEFT", b, "TOPLEFT", tx, -sz(8))
    RG.UIFont(sb, sz(11)); color(sb, t.dim); sb:SetText(e.sub or ""); sb:SetWidth(max(40, cw - tx - gw - sz(10)))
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
local function dungeonsRow(n, p)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "chardungeons", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local t = T()
  local gap = sz(6)
  local cols = max(3, floor((W + gap) / (sz(88) + gap)))
  local cw = floor((W - (cols - 1) * gap) / cols)
  local ch = floor(cw / 2)
  for i, d in ipairs(p.list) do
    local b = pooled(c, "dng", i)
    local col, row = (i - 1) % cols, floor((i - 1) / cols)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", col * (cw + gap), -row * (ch + gap)); b:SetSize(cw, ch)
    local done = d.st.complete
    local e = tex(b, "edge", "BACKGROUND")
    local ec = done and t.edge or { 0.165, 0.114, 0.063 }
    e:SetColorTexture(ec[1], ec[2], ec[3], 1); e:ClearAllPoints(); e:SetAllPoints(b)
    local pic = tex(b, "pic", "ARTWORK")
    local art = RG.PlaceArt and { RG.PlaceArt(d.name) } or {}
    if art[1] then
      local l, rr, tt, bb, ratio = art[2] or 0, art[3] or 1, art[4] or 0, art[5] or 1, art[6] or 2
      if ratio >= 2 then local keep = 2 / ratio; local mid, half = (l + rr) / 2, (rr - l) * keep / 2; l, rr = mid - half, mid + half end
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
    b.fn = function() if RG.ShowDungeon then RG.ShowDungeon(d.name) end end
    b.tipFn = function(tt)
      tt:SetText(d.name, 1, 1, 1)
      if d.from then tt:AddLine("Levels " .. d.from .. "-" .. d.to, 0.69, 0.62, 0.48) end
      tt:AddLine(done and "Completed" or "Not completed yet", done and GREEN[1] or 0.85, done and GREEN[2] or 0.8, done and GREEN[3] or 0.7)
      for _, chk in ipairs(d.st.checks or {}) do
        local cc = chk.ok and GREEN or { 0.69, 0.62, 0.48 }
        tt:AddLine((chk.ok and "|TInterface\\AddOns\\Waypath\\Media\\Check:0|t " or "   ") .. chk.text, cc[1], cc[2], cc[3], true)
      end
    end
  end
  hidePool(c, "dng", #p.list + 1)
  local lines = ceil(#p.list / cols)
  c.line = { key = "chardungeons", title = "dungeons", right = p.value }
  r.h = lines * ch + max(0, lines - 1) * gap + sz(8)
  r:Show()
  return n
end

-- ---------------------------------------------------------------------------
-- Raids: a tile each, a dot a boss (lit once it's down)
-- ---------------------------------------------------------------------------
local function raidsRow(n, p)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "charraids", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local t = T()
  local gap = sz(16)
  local list = p.list or {}
  local cols = max(1, min(#list, floor((W + gap) / (sz(190) + gap))))
  local cw = floor((W - (cols - 1) * gap) / cols)
  local ph = sz(80)
  local h = ph + sz(30)
  for i, rd in ipairs(list) do
    local b = pooled(c, "raids", i)
    local col, row = (i - 1) % cols, floor((i - 1) / cols)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", col * (cw + gap), -row * (h + sz(8))); b:SetSize(cw, h)
    local e = tex(b, "edge", "BACKGROUND")
    e:SetColorTexture(t.line[1], t.line[2], t.line[3], 1); e:ClearAllPoints(); e:SetPoint("TOPLEFT"); e:SetSize(cw, ph)
    local pic = tex(b, "pic", "ARTWORK")
    local art = RG.PlaceArt and { RG.PlaceArt(rd.raid) } or {}
    if art[1] then
      local l, rr, tt, bb, ratio = art[2] or 0, art[3] or 1, art[4] or 0, art[5] or 1, art[6] or 2
      local want = cw / ph
      if ratio >= want then local keep = want / ratio; local mid, half = (l + rr) / 2, (rr - l) * keep / 2; l, rr = mid - half, mid + half
      else local keep = ratio / want; local mid, half = (tt + bb) / 2, (bb - tt) * keep / 2; tt, bb = mid - half, mid + half end
      pic:SetTexture(art[1]); pic:SetTexCoord(l, rr, tt, bb)
    else pic:SetColorTexture(t.panel[1], t.panel[2], t.panel[3], 1) end
    pic:ClearAllPoints(); pic:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1); pic:SetSize(cw - 2, ph - 2)
    local lit = rd.open
    local kk = lit and 0.85 or 0.4
    pic:SetVertexColor(kk, kk, kk, 1)
    if pic.SetDesaturated then pic:SetDesaturated(not lit) end
    local strip = tex(b, "strip", "OVERLAY")
    strip:SetColorTexture(0.051, 0.035, 0.024, 0.8); strip:ClearAllPoints(); strip:SetPoint("BOTTOMLEFT", pic, "BOTTOMLEFT", 0, 0); strip:SetSize(cw - 2, sz(26))
    local nm = fs(b, "name")
    RG.UIFontHead(nm, sz(14)); color(nm, t.title); nm:SetText(rd.raid); nm:SetWidth(cw - sz(18))
    nm:ClearAllPoints(); nm:SetPoint("BOTTOMLEFT", pic, "BOTTOMLEFT", sz(8), sz(6))
    if nm.SetDrawLayer then nm:SetDrawLayer("OVERLAY", 3) end
    local tag = fs(b, "tag")
    RG.UIFont(tag, sz(10)); tag:SetJustifyH("RIGHT")
    local tagText = rd.cleared and "Cleared" or (rd.later and "Later") or ((not rd.open and rd.opens) and ("Opens " .. rd.opens)) or nil
    if tagText then
      color(tag, rd.cleared and GREEN or t.text); tag:SetText(tagText)
      tag:ClearAllPoints(); tag:SetPoint("TOPRIGHT", pic, "TOPRIGHT", -sz(7), -sz(6))
    else tag:Hide() end
    -- a dot a boss, and how many are down
    b.pips = b.pips or {}
    local ps, pg = max(6, sz(7)), max(2, sz(3))
    for j, boss in ipairs(rd.bosses) do
      local d = b.pips[j]
      if not d then d = b:CreateTexture(nil, "ARTWORK"); b.pips[j] = d end
      local down = RG.db and RG.db.raidKills and RG.db.raidKills[rd.raid] and RG.db.raidKills[rd.raid][boss]
      d:SetTexture(MEDIA .. (down and "Disc" or "Ring"))
      local dc = down and GREEN or t.edge
      d:SetVertexColor(dc[1], dc[2], dc[3], 1); d:SetSize(ps, ps)
      d:ClearAllPoints(); d:SetPoint("TOPLEFT", b, "TOPLEFT", (j - 1) * (ps + pg), -(ph + sz(10))); d:Show()
    end
    for j = #rd.bosses + 1, #b.pips do b.pips[j]:Hide() end
    local cnt = fs(b, "count")
    RG.UIFont(cnt, sz(10.5)); color(cnt, t.dim); cnt:SetJustifyH("RIGHT")
    cnt:SetText(#rd.bosses > 0 and (rd.down .. " / " .. #rd.bosses .. (#rd.bosses == 1 and " boss" or " bosses")) or "Counts once it opens")
    cnt:ClearAllPoints(); cnt:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, -(ph + sz(7)))
    local known = RG.RAID_ORDER and (function() for _, x in ipairs(RG.RAID_ORDER) do if x.raid == rd.raid then return true end end end)()
    b.fn = (known and RG.ShowRaid and RG.RaidShown and RG.RaidShown()) and function() RG.ShowRaid(rd.raid) end or nil
    b.hl:SetShown(b.fn ~= nil)
    b.tipFn = function(tt)
      tt:SetText(rd.raid, 1, 1, 1)
      if rd.later then tt:AddLine("Announced for later. It counts once it opens.", 0.69, 0.62, 0.48, true)
      elseif not rd.open then tt:AddLine("Opens " .. (rd.opens or "") .. ". It counts from that day.", 0.69, 0.62, 0.48, true)
      else
        tt:AddLine(rd.cleared and "Cleared" or "Clear it once: every boss down", rd.cleared and GREEN[1] or 0.85, rd.cleared and GREEN[2] or 0.8, rd.cleared and GREEN[3] or 0.7)
        local k2 = RG.db and RG.db.raidKills and RG.db.raidKills[rd.raid] or {}
        for _, boss in ipairs(rd.bosses) do
          local cc = k2[boss] and GREEN or { 0.69, 0.62, 0.48 }
          tt:AddLine(boss, cc[1], cc[2], cc[3])
        end
      end
    end
  end
  hidePool(c, "raids", #list + 1)
  local lines = ceil(#list / cols)
  c.line = { key = "charraids", title = "raids", right = p.value }
  r.h = lines * h + max(0, lines - 1) * sz(8) + sz(6)
  r:Show()
  return n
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
  local open
  local g = c0.parts.gear
  n, open = k.fold(n, "charFold", "gear", "Gear  \194\183  " .. g.pct .. "%", false)
  if open then n = gearRow(n, g) end
  local gains = RG.CompletionGains(6)
  if #gains > 0 then
    n, open = k.fold(n, "charFold", "gains", "What adds the most", false)
    if open then n = gainsRow(n, gains) end
  end
  local p = c0.parts.profs
  n, open = k.fold(n, "charFold", "profs", "Professions  \194\183  " .. p.pct .. "%", true)
  if open then n = profsRow(n, p) end
  local d = c0.parts.dungeons
  n, open = k.fold(n, "charFold", "dungeons", "Dungeons  \194\183  " .. d.value, true)
  if open then n = dungeonsRow(n, d) end
  local rd = c0.parts.raids
  n, open = k.fold(n, "charFold", "raids", "Raids  \194\183  " .. (rd.counted and (rd.value .. " cleared") or rd.value), true)
  if open then n = raidsRow(n, rd) end
  return n
end

-- ---------------------------------------------------------------------------
-- The block over the satchel: your rank, then the five parts, a line each. A click opens the Character page.
-- UI.lua's updateHeader calls this with the room there is; it returns how much it took.
-- ---------------------------------------------------------------------------
local HEAD_H, ROW_H = 64, 34
local function blockTip(self)
  if not RG.Completion then return end
  local c0 = RG.Completion()
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  local key = self.partKey
  if key then
    local p = c0.parts[key]
    GameTooltip:SetText(p.label .. (p.counted and ("  " .. p.pct .. "%") or ""), 1, 1, 1)
    for _, l in ipairs(p.lines or {}) do GameTooltip:AddDoubleLine(l[1], l[2], 0.85, 0.8, 0.7, 1, 1, 1) end
    if key == "profs" then
      for _, e in ipairs(p.list or {}) do
        if e.name then GameTooltip:AddDoubleLine("   " .. e.name, e.skill .. ((e.recTotal or 0) > 0 and ("  \194\183  " .. ((e.read or not e.learned) and (e.rec .. " / " .. e.recTotal) or "?")) or ""), 0.69, 0.62, 0.48, 0.85, 0.8, 0.7) end
      end
    end
  else
    GameTooltip:SetText("Character  " .. c0.pct .. "%", 1, 1, 1)
    GameTooltip:AddLine(c0.rank.name .. (c0.nextRank and ("  \194\183  " .. c0.nextRank.name .. " at " .. c0.nextRank.from .. "%") or ""), 0.96, 0.82, 0.45)
    for _, k in ipairs(c0.order) do
      local p = c0.parts[k]
      GameTooltip:AddDoubleLine(p.label, p.counted and (p.pct .. "%") or p.value, 0.85, 0.8, 0.7, 1, 1, 1)
    end
  end
  GameTooltip:Show()
end
local function buildBlock(sd)
  local b = CreateFrame("Frame", nil, sd)
  local t = T()
  b.rule = b:CreateTexture(nil, "ARTWORK"); b.rule:SetHeight(1); b.rule:SetPoint("TOPLEFT"); b.rule:SetPoint("TOPRIGHT")
  b.rule:SetColorTexture(t.line[1], t.line[2], t.line[3], 1)
  local h = CreateFrame("Button", nil, b)
  b.head = h
  h:SetPoint("TOPLEFT", 0, -1); h:SetPoint("TOPRIGHT", 0, -1); h:SetHeight(HEAD_H - 2)
  h.bg = h:CreateTexture(nil, "BACKGROUND"); h.bg:SetAllPoints()
  h.bar = h:CreateTexture(nil, "BORDER"); h.bar:SetWidth(2); h.bar:SetPoint("TOPLEFT"); h.bar:SetPoint("BOTTOMLEFT")
  h.hl = h:CreateTexture(nil, "HIGHLIGHT"); h.hl:SetAllPoints(); h.hl:SetColorTexture(1, 1, 1, 0.04)
  h.edge = h:CreateTexture(nil, "ARTWORK"); h.edge:SetSize(32, 32); h.edge:SetPoint("TOPLEFT", 18, -11)
  h.crest = h:CreateTexture(nil, "OVERLAY"); h.crest:SetPoint("TOPLEFT", h.edge, "TOPLEFT", 1, -1); h.crest:SetPoint("BOTTOMRIGHT", h.edge, "BOTTOMRIGHT", -1, 1)
  h.crest:SetTexture(CREST); h.crest:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  h.rank = h:CreateFontString(nil, "OVERLAY"); RG.UIFontHead(h.rank, 17); h.rank:SetJustifyH("LEFT"); h.rank:SetWordWrap(false)
  h.rank:SetPoint("TOPLEFT", 60, -10)
  h.pct = h:CreateFontString(nil, "OVERLAY"); if RG.UIFontSemi then RG.UIFontSemi(h.pct, 12) else RG.UIFont(h.pct, 12) end
  h.pct:SetJustifyH("RIGHT"); h.pct:SetPoint("TOPRIGHT", -18, -13)
  h.sub = h:CreateFontString(nil, "OVERLAY"); RG.UIFont(h.sub, 10.5); h.sub:SetJustifyH("LEFT"); h.sub:SetWordWrap(false)
  h.sub:SetPoint("TOPLEFT", 60, -32)
  h.track = h:CreateTexture(nil, "ARTWORK"); h.track:SetHeight(3); h.track:SetPoint("TOPLEFT", 18, -52); h.track:SetPoint("TOPRIGHT", -18, -52)
  h.fill = h:CreateTexture(nil, "OVERLAY"); h.fill:SetHeight(3); h.fill:SetPoint("TOPLEFT", h.track, "TOPLEFT", 0, 0)
  h.marks = {}
  for i = 1, 3 do h.marks[i] = h:CreateTexture(nil, "OVERLAY") end
  h:SetScript("OnClick", function() if RG.ShowTab then RG.ShowTab("character") end end)
  h:SetScript("OnEnter", blockTip); h:SetScript("OnLeave", tipLeave)
  b.rows = {}
  for i = 1, 5 do
    local r = CreateFrame("Button", nil, b)
    r:SetHeight(ROW_H)
    r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.04)
    r.edge = r:CreateTexture(nil, "ARTWORK"); r.edge:SetSize(18, 18); r.edge:SetPoint("TOPLEFT", 18, -7)
    r.edge:SetColorTexture(t.line[1], t.line[2], t.line[3], 1)
    r.ic = r:CreateTexture(nil, "OVERLAY"); r.ic:SetPoint("TOPLEFT", r.edge, "TOPLEFT", 1, -1); r.ic:SetPoint("BOTTOMRIGHT", r.edge, "BOTTOMRIGHT", -1, 1)
    r.ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.label = r:CreateFontString(nil, "OVERLAY"); RG.UIFont(r.label, 11.5); r.label:SetJustifyH("LEFT"); r.label:SetPoint("TOPLEFT", 44, -8)
    r.label:SetTextColor(t.mute[1], t.mute[2], t.mute[3], 1)
    r.value = r:CreateFontString(nil, "OVERLAY"); RG.UIFont(r.value, 11.5); r.value:SetJustifyH("RIGHT"); r.value:SetPoint("TOPRIGHT", -18, -8)
    r.value:SetTextColor(t.text[1], t.text[2], t.text[3], 1); r.value:SetWordWrap(false)
    r.track = r:CreateTexture(nil, "ARTWORK"); r.track:SetHeight(2); r.track:SetPoint("TOPLEFT", 44, -27); r.track:SetPoint("TOPRIGHT", -18, -27)
    r.track:SetColorTexture(t.line[1], t.line[2], t.line[3], 1)
    r.fill = r:CreateTexture(nil, "OVERLAY"); r.fill:SetHeight(2); r.fill:SetPoint("TOPLEFT", r.track, "TOPLEFT", 0, 0)
    r:SetScript("OnClick", function() if RG.ShowTab then RG.ShowTab("character") end end)
    r:SetScript("OnEnter", blockTip); r:SetScript("OnLeave", tipLeave)
    b.rows[i] = r
  end
  sd.charBlock = b
  return b
end
--- sd: the rail. room: the height free over the satchel (0 when the satchel isn't showing, or the rail is folded).
--- on: the Character page is open (the block's head is picked). Returns the height it takes.
function RG.CharRailBlock(sd, room, on)
  local b = sd.charBlock
  local cardsOnly = RG.CardsOnly and RG.CardsOnly()
  if cardsOnly or not RG.Completion or (room or 0) < HEAD_H + 6 then
    if b then b:Hide() end
    return 0
  end
  b = b or buildBlock(sd)
  local t = T()
  local ok, c0 = pcall(RG.Completion)
  if not ok or not c0 then b:Hide() return 0 end
  local rows = min(5, floor((room - HEAD_H - 6) / ROW_H))
  local h = HEAD_H + rows * ROW_H + 6
  b:ClearAllPoints()
  b:SetPoint("BOTTOMLEFT", sd.satchel, "TOPLEFT", 0, 0); b:SetPoint("BOTTOMRIGHT", sd.satchel, "TOPRIGHT", 0, 0)
  b:SetHeight(h)
  local hd = b.head
  hd.bg:SetColorTexture(t.pick[1], t.pick[2], t.pick[3], 1); hd.bg:SetShown(on and true or false)
  hd.bar:SetColorTexture(t.gold[1], t.gold[2], t.gold[3], 1); hd.bar:SetShown(on and true or false)
  hd.edge:SetColorTexture(t.edge[1], t.edge[2], t.edge[3], 1)
  hd.rank:SetText(c0.rank.name); hd.rank:SetTextColor(t.title[1], t.title[2], t.title[3], 1)
  hd.pct:SetText(c0.pct .. "%"); hd.pct:SetTextColor(t.title[1], t.title[2], t.title[3], 1)
  hd.sub:SetText(c0.nextRank and (c0.nextRank.name .. " at " .. c0.nextRank.from .. "%") or "Every part complete")
  hd.sub:SetTextColor(t.mute[1], t.mute[2], t.mute[3], 1)
  local W = max(40, (sd:GetWidth() or 216) - 1 - 36)
  hd.rank:SetWidth(W - 42 - 40); hd.sub:SetWidth(W - 42)
  hd.track:SetColorTexture(t.line[1], t.line[2], t.line[3], 1)
  hd.fill:SetColorTexture(t.gold[1], t.gold[2], t.gold[3], 1)
  local fw = floor(W * c0.frac + 0.5)
  hd.fill:SetWidth(max(1, fw)); hd.fill:SetShown(fw > 0)
  local mi = 0
  for _, rnk in ipairs(RG.COMPLETION_RANKS) do
    if rnk[2] > 0 and rnk[2] < 100 then
      mi = mi + 1
      local m = hd.marks[mi]
      if m then
        local isNext = c0.nextRank and rnk[1] == c0.nextRank.name
        local col = isNext and t.title or t.edge
        m:SetColorTexture(col[1], col[2], col[3], 1); m:SetSize(1, isNext and 9 or 7)
        m:ClearAllPoints(); m:SetPoint("TOPLEFT", hd.track, "TOPLEFT", floor(W * rnk[2] / 100), isNext and 3 or 2); m:Show()
      end
    end
  end
  local profIc = ICON.profs
  local pl = c0.parts.profs.list
  if pl and pl[1] and pl[1].name then profIc = profIcon(pl[1].name) end
  for i, r in ipairs(b.rows) do
    local key = c0.order[i]
    if i <= rows and key then
      local p = c0.parts[key]
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -(HEAD_H + (i - 1) * ROW_H)); r:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, -(HEAD_H + (i - 1) * ROW_H))
      r.ic:SetTexture(key == "profs" and profIc or ICON[key])
      r.label:SetText(p.label)
      r.value:SetText(p.value or "")
      local cc = COL[key]
      r.fill:SetColorTexture(cc[1], cc[2], cc[3], 1)
      local rw = max(1, (sd:GetWidth() or 216) - 1 - 62)
      local f2 = floor(rw * p.frac + 0.5)
      r.fill:SetWidth(max(1, f2)); r.fill:SetShown(p.counted and f2 > 0)
      r.partKey = key
      r:Show()
    else r:Hide() end
  end
  b:Show()
  return h
end
