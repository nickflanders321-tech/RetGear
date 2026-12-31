-- Waypath+ cards: the road cards (five sets of their own and the holidays' Mythics), painted the way each kind should look.
-- A legend steps out of a heavy frame, a town is a picture postcard, a zeppelin is a travel poster, a companion stands in a
-- storybook, a spell is a page from a spell book, a battlefield's frame is half blue and half red, a holiday's border is made of
-- the holiday. What is on each card is in ArcadeRoadCards.lua (made by tools/arcade/road.py from road_cards.py); this file paints it.
--   One card, from the back: its place (roadBg), a rainbow behind the figure (roadFoil), the frame (roadFr), the figure, which may
--   reach over the frame (roadFig), and the text. Every measure here is in the card's own 672 by 942 grid, as the art is drawn.
--   Card widgets are used again for other cards: the hook at the end puts everything away before each paint.
local _, RG = ...
local MEDIA = "Interface\\AddOns\\Waypath\\Media\\Arcade\\"
local ROAD = RG.ARCADE_ROAD or {}
local ATL = RG.ARCADE_ROAD_ATLAS or {}

-- where each kind of card keeps its words. n: the name (x, y, x2, size, minimum lines' height); col: name, line, rules, story, number
-- up: the words stand on this line and grow upwards; down: they hang from this one; end_: how far down they may go
local GOLD, DARK = "ffd97a", "9a3a08"
local LAY = {
  leg = { up = 884, x = 92, x2 = 580, nx = 30, nx2 = 642, ns = 66, top = 600, small = { 60, 690, 612, 884 }, col = { "fff4d6", "f2c063", "efe2c4", "dccfac", "b9a67d" }, kw = GOLD },
  story = { up = 884, x = 92, x2 = 580, nx = 30, nx2 = 642, ns = 46, top = 620, small = { 60, 690, 612, 884 }, col = { "fff4d6", "f2c063", "efe2c4", "dccfac", "b9a67d" }, kw = GOLD },
  hol = { up = 872, x = 100, x2 = 572, nx = 38, nx2 = 634, ns = 54, top = 610, small = { 70, 690, 602, 870 }, col = { "fff4d6", "ffd98a", "f6ecd4", "d8ccae", "d8ccae" }, kw = GOLD },
  place = { head = 46, box = { 734, 882 }, x = 80, x2 = 592, nx = 122, nx2 = 636, ns = 58, liney = 693, small = { 66, 726, 606, 884 }, col = { "fff4d6", "3a2a18", "efe2c4", "bfb497", "fff4d6" }, kw = GOLD, num = 907 },
  post = { down = 684, end_ = 908, x = 110, x2 = 566, nx = 110, nx2 = 590, ns = 62, gap = 22, left = true, small = { 60, 690, 612, 908 }, col = { "fff6dc", "f3e6c4", "ffffff", "eadfc2", "8a744a" }, kw = "ffe9a8", num = 929 },
  comp = { up = 886, x = 104, x2 = 568, nx = 38, nx2 = 634, ns = 47, top = 712, small = { 60, 716, 612, 884 }, col = { "5a3a1e", "a06a2c", "4a3524", "7d6448", "9a7c50" }, kw = "a13c10" },
  page = { head = 56, box = { 598, 800 }, x = 200, x2 = 598, nx = 124, nx2 = 634, ns = 44, liney = 544, storyy = 878, left = true, small = { 60, 724, 612, 890 }, col = { "35240f", "35240f", "35240f", "6a4c22", "6a4c22" }, kw = "8c2d0c", num = 905 },
  com = { down = 570, end_ = 884, x = 86, x2 = 586, nx = 50, nx2 = 622, ns = 46, small = { 60, 570, 612, 880 }, col = { "2c1c0a", "7b5b2b", "33240f", "6d5636", "aeb6c4" }, kw = DARK, num = 917 },
  bg = { down = 654, end_ = 884, x = 112, x2 = 560, nx = 74, nx2 = 598, ns = 45, small = { 60, 716, 612, 890 }, col = { "fff4d6", "f2c063", "efe2c4", "c2b698", "b9ad8c" }, kw = GOLD, gap = 14 },
  day = { down = 696, end_ = 888, x = 84, x2 = 588, nx = 60, nx2 = 612, ns = 50, small = { 66, 690, 606, 886 }, col = { "5b3c14", "a4691c", "3b2a14", "7a6240", "fff4d6" }, kw = "a13c10", num = 907 },
  night = { down = 696, end_ = 888, x = 84, x2 = 588, nx = 60, nx2 = 612, ns = 50, small = { 66, 690, 606, 886 }, col = { "f2f6ff", "a9bdf0", "dfe8ff", "a5b3d8", "aebfe8" }, kw = GOLD, num = 907 },
  pan = { down = 690, end_ = 872, x = 104, x2 = 568, nx = 60, nx2 = 612, ns = 46, small = { 60, 684, 612, 874 }, col = { "fff4d6", "f2c063", "efe2c4", "c2b698", "e8c777" }, kw = GOLD, nonum = true, noline = true },
}
LAY.ep = setmetatable({ col = { "fff4ff", "dcb4ff", "efe2c4", "dccfac", "b9a67d" } }, { __index = LAY.leg })
LAY.ra = setmetatable({ col = { "f4faff", "9cc8ff", "efe2c4", "dccfac", "b9a67d" } }, { __index = LAY.leg })
LAY.ink = LAY.story
-- the gallery (ArcadeGalleryCards.lua). tint: the line under the name is in the card's colour; fn: the letters of its name and words
LAY.alt = LAY.leg
LAY.sec = setmetatable({ tint = true, nonum = true, nx = 40, nx2 = 632 }, { __index = LAY.leg })
LAY.hero = setmetatable({ tint = true, nx = 40, nx2 = 632 }, { __index = LAY.leg })
LAY.vil = setmetatable({ tint = true, nx = 44, nx2 = 628, num = 892, up = 872, col = { "ececf2", "9696a0", "dcdce2", "a8a8b2", "8c8c98" } }, { __index = LAY.leg })
LAY.ride, LAY.drg, LAY.rel = LAY.hero, LAY.hero, LAY.hero   -- (mounts and beasts, dragonflights, relics)
LAY.mur = { down = 660, end_ = 880, x = 92, x2 = 580, nx = 36, nx2 = 636, ns = 46, small = { 40, 690, 632, 880 }, col = { "fff4d6", "f2c063", "efe2c4", "c2b698", "b9a67d" }, kw = GOLD }
LAY.old = { head = 46, box = { 632, 842 }, x = 84, x2 = 588, nx = 122, nx2 = 618, ns = 44, liney = 577, small = { 66, 628, 606, 846 }, col = { "fff8e6", "fff8e6", "22180c", "604628", "fff8e6" }, kw = "7a1c10", num = 880, fn = "old" }
local POSTM = setmetatable({ down = 678, end_ = 914, x = 64, x2 = 608, nx = 60, nx2 = 612, ns = 52, gap = 0, tight = true }, { __index = LAY.post })   -- (a poster at hand size: no dashed line, the rules under the name)
for _, k in ipairs({ "two", "al", "ho" }) do LAY[k] = LAY.bg end
for i = 0, 2 do LAY["pan" .. i] = LAY.pan end
for _, k in ipairs({ "lun", "lov", "egg", "sun", "hal", "win" }) do LAY[k] = LAY.hol end
RG.ROAD_LAY = LAY

-- an older card's entry, made the first time it is shown: a boss or Legendary from ArcadeLookCards.lua (its painting, on sheets after
-- the road cards' own), a place from its tall painting (ArcadePlacesTall.lua)
local LOOK1 = #ATL
do
  local n = RG.ARCADE_LOOK_SHEETS or { 0, 0 }
  for i = 1, n[1] do ATL[#ATL + 1] = { "LookPlaces" .. i, 2048, 2048 } end
  for i = 1, n[2] do ATL[#ATL + 1] = { "LookFigures" .. i, 2048, 2048 } end
end
local FRAME = { [3] = "ra", [4] = "ep", [5] = "leg" }
function RG.ArcadeLookFor(c)
  if c.tier == 7 or c.mythic or c.road then return nil end
  local line = (c.text or ""):gsub("%.$", "")
  if c.kind == 2 then
    local e = RG.ARCADE_LOOK and RG.ARCADE_LOOK[c.key or c.name]
    if not (e and FRAME[c.tier]) then return nil end
    local x, y = (e[2] % 10) * 204, math.floor(e[2] / 10) * 286
    if c.dun and not c.field and line:find("^%a+ boss") then line = "Boss of " .. c.dun end
    return { st = FRAME[c.tier], line = line, bg = { LOOK1 + e[1], x + 1, x + 203, y + 1, y + 285 },
      fig = { LOOK1 + RG.ARCADE_LOOK_SHEETS[1] + e[3], e[4], e[4] + e[6], e[5], e[5] + e[7], e[8], e[9], e[10], e[11] } }
  elseif c.kind == 3 and RG.PlaceCell and RG.ARCADE_PLACE_TALL and RG.ARCADE_PLACE_TALL[c.name] then
    line = line:gsub("^Found in ", "")
    while #line > 24 and line:find(", ") do line = line:gsub(",[^,]*$", "") end   -- (a raid's: what fits its label)
    return { st = "place", line = line, tall = c.name, low = c.tier >= 4 and 20 or nil }   -- (low: its name under the crown)
  end
end
-- how a card is painted: a road card's own entry; for an older boss, Legendary or place, its entry of ArcadeLookCards.lua (nil: the
-- ordinary frame). A boss with a Full art scene (ArcadeFullScenes.lua) keeps the scene on that print
function RG.ArcadeLookOf(card, finish)
  if not card then return nil end
  if card.road then return card.road end
  if card.tier == 7 or card.mythic or not RG.ArcadeLookFor then return nil end
  if (RG.ArcadeFullScene and RG.ArcadeFullScene(card, finish)) or (RG.ArcadeWinterVeilFull and RG.ArcadeWinterVeilFull(card, finish)) then return nil end
  if card.look == nil then card.look = RG.ArcadeLookFor(card) or false end
  return card.look or nil
end

local function rgb(h) return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 end
-- a piece of one of the art sheets: { sheet, left, right, top, bottom } in pixels
local function cell(tex, c)
  local a = ATL[c[1]]; if not a then tex:Hide() return end
  tex:SetTexture(MEDIA .. a[1]); tex:SetTexCoord(c[2] / a[2], c[3] / a[2], c[4] / a[3], c[5] / a[3]); tex:Show()
end
function RG.RoadCell(c)
  local a = c and ATL[c[1]]; if not a then return nil end
  return MEDIA .. a[1], c[2] / a[2], c[3] / a[2], c[4] / a[3], c[5] / a[3]
end

-- ---------------------------------------------------------------------------
-- What moves: a Holo's rainbow drifts behind the figure; a Full art's place and figure sway apart
-- ---------------------------------------------------------------------------
local live, clock = setmetatable({}, { __mode = "k" }), 0
local mover = CreateFrame("Frame")
local function move(_, dt)
  if not next(live) then mover:Hide() return end
  clock = clock + (type(dt) == "number" and dt or 0.016)
  for w, r in pairs(live) do
    if not w.IsVisible or w:IsVisible() then
      if r.dark then   -- (a villain: its light comes up under your mouse, and goes down again)
        local to = w.IsMouseOver and w:IsMouseOver() and 1 or 0
        if r.lit ~= to then
          local step = (type(dt) == "number" and dt or 0.016) * 4
          r.lit = to > r.lit and math.min(1, r.lit + step) or math.max(0, r.lit - step)
          RG.RoadLight(w, r)
        end
        if r.lit > 0 then local s = (clock * 0.09 + (w.phase or 0)) % 1; w.roadFoil:SetTexCoord(s, s + 0.8, -s, 1.1 - s) end
      end
      if r.foil then
        local s = (clock * 0.05 + (w.phase or 0)) % 1
        w.roadFoil:SetTexCoord(s, s + 0.8, -s, 1.1 - s); w.roadFoil:SetAlpha(r.foil * (0.8 + 0.2 * math.sin(clock * 1.7 + (w.phase or 0) * 6)))
      end
      if r.lunge then   -- (it comes at you, fast out and slow back: when its card turns over, or it speaks)
        r.lunge = r.lunge + (type(dt) == "number" and dt or 0.016)
        r.grow = 0.1 * math.sin(math.min(1, r.lunge / 0.75) ^ 0.55 * 3.1416)
        if r.lunge >= 0.75 then r.lunge, r.grow = nil, 0 end
      elseif r.breathe then r.grow = 0.005 * (1 + math.sin(clock * 1.7 + (w.phase or 0) * 6)) end
      if (r.breathe or r.lunge or r.grow == 0) and not (r.sway or r.run or r.float) then RG.RoadPlace(w, r.dx or 0, r.dy or 0, r.room); if r.grow == 0 then r.grow = nil end end
      if r.run then   -- (a mount at a run: up and down with its stride, the ground sliding by)
        local k, a = w.cw / 672, clock * 1.1 + (w.phase or 0) * 6
        RG.RoadPlace(w, 5 * math.sin(a) * k, 7 * math.abs(math.sin(a * 3)) * k, 1)
      elseif r.float then   -- (a relic hangs in the air, and its runes glow and fade)
        local k, a = w.cw / 672, clock * 1.2 + (w.phase or 0) * 6
        RG.RoadPlace(w, 0, 7 * math.sin(a) * k, 0.8); w.roadTrim:SetAlpha(0.7 + 0.3 * math.sin(a * 1.3))
      end
      if r.ember then local s = clock * 0.06 + (w.phase or 0); w.roadEmb:SetTexCoord(0.04 * math.sin(clock * 0.8), 1.3 + 0.04 * math.sin(clock * 0.8), s % 1, s % 1 + 1.8) end
      if r.sway and not (r.run or r.float) then
        local k, a = w.cw / 672, clock * 0.7 + (w.phase or 0) * 6
        RG.RoadPlace(w, r.sway * math.sin(a) * k, r.sway * 0.4 * math.cos(a * 0.8) * k)
      end
    end
  end
end
mover:SetScript("OnUpdate", RG.PerfWrap and RG.PerfWrap("roadCards", move) or move); mover:Hide()
-- a villain's card, from lying in the dark (r.lit 0) to standing in its own light (1)
function RG.RoadLight(w, r)
  local v = r.lit or 0
  local a = 0.5 + 0.5 * v
  w.roadBg:SetVertexColor(a, a, a); w.roadFig:SetVertexColor(0.62 + 0.38 * v, 0.62 + 0.38 * v, 0.62 + 0.38 * v)
  w.roadTrim:SetAlpha(v)
  local x, y, z = rgb((w.roadLook or {}).k or "ffffff")
  w.roadFoil:SetVertexColor(0.2 + x * 0.8, 0.2 + y * 0.8, 0.2 + z * 0.8); w.roadFoil:SetAlpha((0.42 + (r.base or 0)) * v); w.roadFoil:SetShown(v > 0)
end
-- put the place and the figure where they belong, dx and dy aside (the place goes the other way: that is the depth)
function RG.RoadPlace(w, dx, dy, room)   -- (room: the picture a little bigger than its window, so that no edge shows as it moves)
  local r, k = w.roadR, w.cw / 672
  if not r then return end
  r.dx, r.dy, r.room = dx, dy, room
  local g = (r.sway and 14 or 14 * (room or 0)) * k
  local b = r.box
  w.roadBg:ClearAllPoints()
  w.roadBg:SetPoint("TOPLEFT", w, "TOPLEFT", b[1] * k - g - dx * 0.6, -b[2] * k + g - dy * 0.6); w.roadBg:SetPoint("BOTTOMRIGHT", w, "TOPLEFT", b[3] * k + g - dx * 0.6, -b[4] * k - g - dy * 0.6)
  if r.fig then
    local f, q = r.fig, r.grow or 0
    local gx, gy = (f[8] - f[6]) * q / 2, (f[9] - f[7]) * q   -- (it grows from its feet, so the words stay clear)
    w.roadFig:ClearAllPoints()
    w.roadFig:SetPoint("TOPLEFT", w, "TOPLEFT", (f[6] - gx) * k + dx, -(f[7] - gy) * k + dy); w.roadFig:SetPoint("BOTTOMRIGHT", w, "TOPLEFT", (f[8] + gx) * k + dx, -f[9] * k + dy)
  end
end

-- a painted creature comes at you, and back
function RG.ArcadeRoadLunge(w)
  local r = rawget(w, "roadOn") and w.roadR
  if not (r and r.fig) then return false end
  local a = RG.ArcadeUI and RG.ArcadeUI.store and RG.ArcadeUI.store()
  if (a and a.calm) or r.lunge then return true end
  r.lunge = 0; live[w] = r; mover:Show()
  return true
end

-- ---------------------------------------------------------------------------
-- The words
-- ---------------------------------------------------------------------------
local function high(t, width, size, text)   -- how tall a text is (a guess from its letters, until the game has measured it)
  local plain = (text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  if plain == "" then return 0 end
  local est = math.ceil(#plain * size * 0.5 / math.max(1, width)) * size * 1.22
  local h = t.GetStringHeight and t:GetStringHeight()
  if type(h) == "number" and h > 1 then return h end
  return est
end
local function at(w, t, x, y, x2, y2, how)
  local k = w.cw / 672
  t:ClearAllPoints()
  t:SetWidth((x2 - x) * k)
  if y2 then t:SetHeight((y2 - y) * k) elseif t.SetHeight then t:SetHeight(0) end
  t:SetPoint(how or "TOPLEFT", w, "TOPLEFT", (how == "BOTTOM" and (x + x2) / 2 or x) * k, -y * k)
end
-- rules: true shows what the card does even on a small card (your hand in the Arena); num: its number in the set
function RG.RoadText(w, card, def, rules)
  local U, road = RG.ArcadeUI, w.roadLook or card.road
  local L, k = LAY[road.st] or LAY.leg, w.cw / 672
  local big, mid = w.cw >= 190, w.cw >= 120 or (rules and w.cw >= 80)
  if road.st == "post" and mid and not big then L = POSTM end
  local N, LN, TX, ST, CAP = w.roadName, w.roadLine, w.roadText, w.roadStory, w.roadCap
  local title = road.title or card.name
  for i, t in ipairs({ N, LN, TX, ST }) do t:SetTextColor(rgb(L.col[i])); t:Hide(); if t.SetMaxLines then t:SetMaxLines(0) end end
  CAP:Hide()
  local light = L.kw == GOLD or L.kw == "ffe9a8"
  for _, t in ipairs({ N, LN, TX, ST }) do t:SetShadowColor(0, 0, 0, light and 0.9 or 0) end
  if L.fn then N:SetShadowColor(0, 0, 0, 0.9); LN:SetShadowColor(0, 0, 0, 0.9) end
  if road.st == "place" then LN:SetShadowColor(0, 0, 0, 0) end
  if road.k and L.tint then LN:SetTextColor(rgb(road.k)) elseif road.k and not L.fn then N:SetTextColor(rgb(road.k)); LN:SetTextColor(rgb(road.k)) end
  local text = def and def.text or ""
  local first
  if road.st == "page" then
    first = text:sub(1, 1); text = text:sub(2)
    CAP:SetText(first); U.setfont(CAP, "title", math.max(7, 84 * k)); CAP:ClearAllPoints(); CAP:SetPoint("CENTER", w, "TOPLEFT", 130 * k, -664 * k); CAP:SetShown(first ~= "")
  end
  if RG.ArcadeHilite then text = RG.ArcadeHilite(text):gsub("|cff9a3a08", "|cff" .. L.kw) end
  local story = RG.ARCADE_LORE and RG.ARCADE_LORE[card.key or card.name] or ""
  local function name(x, y, x2, size, min, h, wrap, just)
    N:SetWordWrap(wrap and true or false); N:SetJustifyH(just or "CENTER"); N:SetJustifyV("MIDDLE")
    at(w, N, x, y, x2, h and y + h or nil)
    local width = (x2 - x) * k
    if wrap then
      -- two lines: each word has to fit, and both lines the height
      local s, long = size, 1
      for word in title:gmatch("%S+") do long = math.max(long, #word) end
      while s > min and (long * s * 0.82 > width or math.ceil(#title * s * 0.8 / width) * s * 1.25 > h * k) do s = s - 0.5 end
      U.setfont(N, "title", s); N:SetText(title); if N.SetMaxLines then N:SetMaxLines(3) end
      for _ = 1, 8 do if s <= 6 or not (N.IsTruncated and N:IsTruncated()) then break end s = s - 0.5; U.setfont(N, "title", s) end
    else U.fitText(N, title, width, size, min, L.fn or "title") end
    N:Show()
  end
  if not mid then
    local s = L.small
    w.roadHead = s[2]
    name(s[1], s[2], s[3], 13, 7, s[4] - s[2], true)
    return
  end
  local ts, ss = math.max(big and 9.5 or 7.5, 33 * k), math.max(8, 25 * k)
  local just = L.left and "LEFT" or "CENTER"
  local wd, gap = (L.x2 - L.x) * k, 7 * k
  -- (a creature's attack and health sit in the bottom corners: its words keep clear of them)
  local mn = def and def.type ~= "spell"
  local sx, sx2 = L.x, L.x2
  if mn and L.left then sx = 136 elseif mn and road.st == "comp" then sx, sx2 = 128, 544
  elseif not mn and not big and road.st ~= "page" then sx, sx2 = math.min(sx, 66), math.max(sx2, 606) end
  wd = (sx2 - sx) * k
  if mn and not big and not card.road then sx, sx2 = math.max(sx, 118), math.min(sx2, 554); wd = (sx2 - sx) * k end
  local tx, tx2 = sx, sx2
  if mn then sx, sx2 = math.max(sx, 132), math.min(sx2, 540) end
  local showStory = big and story ~= ""
  local showLine = big and not L.noline
  TX:SetJustifyH(just); ST:SetJustifyH(just); TX:SetJustifyV("TOP"); ST:SetJustifyV("TOP"); LN:SetJustifyH(L.head and "CENTER" or just)
  TX:SetWordWrap(true); ST:SetWordWrap(true); LN:SetWordWrap(false)
  U.fitText(LN, road.line or "", (L.head and (L.liney == 693 and 286 or 500) or (L.x2 - L.x + 60)) * k, math.max(7.5, (L.fn and 27 or 23) * k), 6, L.fn or "head")
  LN:SetShown(showLine)
  local lh = showLine and not L.head and math.max(7.5, 23 * k) * 1.5 or 0
  local ns = L.ns * k
  -- how much room the rules and the story have, and the sizes that fit it
  local room
  if L.up then room = (L.up - L.top) * k - ns * 1.15 - lh
  elseif L.down then room = (L.end_ - (L.left and not L.tight and 804 or L.down)) * k - (L.left and not L.tight and 0 or ns * 1.15 + lh + (L.gap or 0) * k)
  elseif L.storyy then room = (L.box[2] - L.box[1]) * k
  else room = (L.box[2] - L.box[1]) * k end
  local th, sh
  for _, t in ipairs({ TX, ST }) do t:ClearAllPoints(); t:SetPoint("TOPLEFT", w, "TOPLEFT", 0, 0) end   -- (a text without a place can't be measured)
  local function measure()
    U.setfont(TX, L.fn or "body", ts); TX:SetWidth(wd); if TX.SetHeight then TX:SetHeight(0) end; TX:SetText(text); th = high(TX, wd, ts, text)
    local swd = L.storyy and (590 - 82) * k or (sx2 - sx) * k
    U.setfont(ST, L.fn or "body", ss); ST:SetWidth(swd); if ST.SetHeight then ST:SetHeight(0) end; ST:SetText(story); sh = showStory and high(ST, swd, ss, story) or 0
  end
  measure()
  local function over() return th + ((L.storyy or sh == 0) and 0 or sh + gap) > room end
  local ts0 = ts
  while over() and ts > (big and 9 or 7) do ts = ts - 0.5; ss = math.max(7.5, ss - 0.5); measure() end
  if over() and showStory and not L.storyy then   -- (no room for both: the rules, at their full size again)
    showStory = false; ts = ts0; measure()
    while over() and ts > (big and 9 or 7) do ts = ts - 0.5; measure() end
  end
  while over() and ts > ((L.tight or ((road.st == "place" or road.st == "mur" or road.st == "old") and not big)) and 5 or 6.5) do ts = ts - 0.5; measure() end
  TX:Show(); ST:SetShown(showStory)
  -- and where they go
  local all = th + ((showStory and not L.storyy) and sh + gap or 0)
  local function stack(y)   -- the rules from y down (in the card's units), and the story under them
    at(w, TX, tx, y, tx2)
    if L.storyy then at(w, ST, 82, L.storyy, 590, nil, "BOTTOM"); ST:SetJustifyH("CENTER") else at(w, ST, sx, y + (th + gap) / k, sx2) end
  end
  if L.up then
    local y = L.up - all / k
    stack(y)
    if showLine then at(w, LN, L.x - 30, y - lh / k, L.x2 + 30) end
    w.roadHead = y - (lh + ns * 1.12) / k   -- (where the words begin: a stamp stands on it)
    name(L.nx, y - (lh + ns * 1.12) / k, L.nx2, ns, big and 9 or 6, ns * 1.12 / k)
    if not big and N.IsTruncated and N:IsTruncated() then   -- (a long name at hand size: on two lines)
      w.roadHead = y - 17 / k; name(L.nx, w.roadHead, L.nx2, 7.5, 5.5, 17 / k, true)
    end
  elseif L.down then
    name(L.nx, L.down, L.nx2, ns, big and 9 or road.st == "mur" and 4.5 or 6, ns * 1.12 / k, nil, just)
    local y = L.down + ns * 1.12 / k + (L.gap or 0) * (L.left and 0 or 1)
    if showLine then at(w, LN, L.left and L.x or L.x - 30, y, L.x2 + 30); y = y + lh / k end
    if L.left and not L.tight then y = math.max(y, 804) end
    stack(y + math.max(0, math.min(18, (L.end_ - y - all / k) / 2)))
  else
    name(L.nx, L.head + (road.low or 0), L.nx2, ns, big and 9 or L.fn and 4.5 or 6, 62)
    if not big and not L.fn and N.IsTruncated and N:IsTruncated() then name(L.nx, L.head - 6, L.nx2, 7.5, 5.5, 17 / k, true) end
    if showLine then at(w, LN, 60, L.liney, 612, L.liney + 30); LN:SetJustifyV("MIDDLE") end
    stack(L.storyy and L.box[1] + 8 or L.box[1] + math.max(0, (L.box[2] - L.box[1] - all / k) / 2))
  end
end

-- ---------------------------------------------------------------------------
-- The card (Arcade.lua's paint calls this for a card with a road entry, in place of its own frame and picture)
-- ---------------------------------------------------------------------------
local OFF = { "body", "frameTex", "slot", "glow", "rune", "iconBack", "iconEdge", "art", "spot", "emb", "rays", "nameB", "text", "type", "edge", "plate", "fade", "scrim", "shade", "win", "panel", "crest", "gem", "sheen", "floor", "artBg" }
RG.ArcadeLookHooks = RG.ArcadeLookHooks or {}   -- what an older card in this look wears besides (its rarity's crown and its dungeon's rails, a Field Guide stamp, its voice)
RG.ArcadeRoadHooks = RG.ArcadeRoadHooks or {}   -- the stamps a road card can wear too (a grade's case, First Edition, Misprint, the Collector's mark)
function RG.ArcadePaintRoad(w, card, finish, copies, def, a, road)
  local U, k = RG.ArcadeUI, w.cw / 672
  road = road or card.road; w.roadLook = road; w.roadHead = 690
  if not rawget(w, "roadBg") then
    w.roadC = CreateFrame("Frame", nil, w); w.roadC:SetAllPoints(w); if w.roadC.SetClipsChildren then w.roadC:SetClipsChildren(true) end; RG.ArcadeLayer(w, w.roadC, 1)
    w.roadM = CreateFrame("Frame", nil, w); w.roadM:SetAllPoints(w); RG.ArcadeLayer(w, w.roadM, 2)
    w.roadO = CreateFrame("Frame", nil, w); w.roadO:SetAllPoints(w); RG.ArcadeLayer(w, w.roadO, 3)
    w.roadBg = w.roadC:CreateTexture(nil, "BACKGROUND")
    w.roadSlab = w.roadC:CreateTexture(nil, "ARTWORK"); w.roadSlab:SetTexture("Interface\\Buttons\\WHITE8x8")
    w.roadFoil = w.roadC:CreateTexture(nil, "BORDER"); w.roadFoil:SetTexture(MEDIA .. "RoadFoil", "REPEAT", "REPEAT"); w.roadFoil:SetBlendMode("ADD"); w.roadFoil:SetAllPoints(w.roadBg)
    w.roadEmb = w.roadC:CreateTexture(nil, "ARTWORK", nil, 1); w.roadEmb:SetTexture(MEDIA .. "GalleryEmbers", "REPEAT", "REPEAT"); w.roadEmb:SetBlendMode("ADD"); w.roadEmb:SetAllPoints(w); w.roadEmb:Hide()   -- (the sparks round a dragon)
    w.roadFr = w.roadM:CreateTexture(nil, "ARTWORK", nil, 0); w.roadFr:SetAllPoints(w)
    w.roadDash = w.roadM:CreateTexture(nil, "ARTWORK", nil, 2); w.roadDash:SetTexture("Interface\\Buttons\\WHITE8x8")
    w.roadTrim = w.roadM:CreateTexture(nil, "ARTWORK", nil, 1); w.roadTrim:SetAllPoints(w)
    w.roadFig = w.roadO:CreateTexture(nil, "ARTWORK")
    w.roadName, w.roadLine, w.roadText = U.fs(w.top, "title", 14), U.fs(w.top, "head", 9), U.fs(w.top, "body", 11)
    w.roadStory, w.roadCap = U.fs(w.top, "body", 9), U.fs(w.top, "title", 24)
    w.roadStory:SetAlpha(0.95); w.roadCap:SetTextColor(1, 0.96, 0.82)
    if w.roadC.CreateMaskTexture then   -- (the card's rounded corners)
      pcall(function()
        local mk = w.roadC:CreateMaskTexture(); mk:SetPoint("TOPLEFT", w, "TOPLEFT", 0, 0); mk:SetSize(w.cw, w.ch / 0.69921875)
        mk:SetTexture(MEDIA .. "CardMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); w.roadMask = mk; w.roadBg:AddMaskTexture(mk); w.roadFoil:AddMaskTexture(mk)
      end)
    end
  end
  for _, n in ipairs(OFF) do local t = rawget(w, n); if t and t.Hide then t:Hide() end end
  if rawget(w, "scn") and U.hideScene then U.hideScene(w.scn) end
  w.name:SetText(""); w.type:SetText(""); w.text:SetText(""); w.fin:SetText(""); w.fullArt = false
  w.roadOn = true
  local r = { box = road.box or { 0, 0, 672, 942 }, fig = road.fig }
  local calm = a and a.calm
  if finish == 4 and w.cw >= 100 and not calm then r.sway = 5 end
  if card.kind == 2 and road.fig and w.cw >= 190 and not calm then r.breathe = true end
  r.foil = ({ [2] = 0.1, [3] = 0.34, [4] = 0.26, [5] = 0.2 })[finish]
  local st = road.st
  if st == "hero" then r.foil = math.max(r.foil or 0, 0.16) end                -- (a class hero always shimmers a little, in its class's colour)
  if st == "old" and r.foil then r.foil = r.foil * 1.5 end                     -- (stars, not bands)
  if st == "vil" then r.dark, r.lit, r.base = true, 0, r.foil or 0; r.foil = nil end   -- (in the dark until your mouse finds it)
  local big = w.cw >= 190 and not calm
  if st == "ride" and big then r.run = true elseif st == "rel" and big then r.float = true end
  if st == "drg" then r.ember = w.cw >= 100 and not calm or nil end
  if card.tier == 7 then r.foil, r.sway = 0.3, w.cw >= 100 and not calm and 6 or nil end
  w.roadR = r
  if road.tall then
    local file, x0, x1, y0, y1 = RG.PlaceCell(road.tall, true)
    w.roadBg:SetTexture(file); w.roadBg:SetTexCoord(x0, x1, y0, y1); w.roadBg:Show()
  else cell(w.roadBg, road.bg) end
  w.roadC:Show(); w.roadM:Show()
  cell(w.roadFr, RG.ARCADE_ROAD_FRAME[road.st] or RG.ARCADE_ROAD_FRAME.leg)
  local gild = finish == 5
  w.roadFr:SetDesaturated(gild); if gild then w.roadFr:SetVertexColor(1, 0.83, 0.42) else w.roadFr:SetVertexColor(1, 1, 1) end
  if st == "hero" and road.k and not gild then w.roadFr:SetVertexColor(rgb(road.k)) end
  if road.k and RG.ARCADE_ROAD_FRAME[st .. "trim"] then
    cell(w.roadTrim, RG.ARCADE_ROAD_FRAME[st .. "trim"]); w.roadTrim:SetVertexColor(rgb(gild and "e8b84a" or road.k)); w.roadTrim:SetAlpha(r.dark and 0 or 1)
  elseif road.st == "page" and road.k then w.roadTrim:SetAlpha(1); cell(w.roadTrim, RG.ARCADE_ROAD_FRAME.trim); w.roadTrim:SetVertexColor(rgb(gild and "9a6a12" or road.k)) else w.roadTrim:Hide() end
  if road.slab then
    w.roadSlab:ClearAllPoints(); w.roadSlab:SetPoint("TOPLEFT", w, "TOPLEFT", 24 * k, -672 * k); w.roadSlab:SetPoint("BOTTOMRIGHT", w, "TOPLEFT", 648 * k, -918 * k)
    w.roadSlab:SetVertexColor(rgb(road.slab)); w.roadSlab:Show()
  else w.roadSlab:Hide() end
  if road.slab and w.cw < 190 then   -- (small: no room for the poster's dashed line, so its colour goes over it)
    w.roadDash:ClearAllPoints(); w.roadDash:SetPoint("TOPLEFT", w, "TOPLEFT", 60 * k, -768 * k); w.roadDash:SetPoint("BOTTOMRIGHT", w, "TOPLEFT", 612 * k, -812 * k)
    w.roadDash:SetVertexColor(rgb(road.slab)); w.roadDash:Show()
  else w.roadDash:Hide() end
  w.roadEmb:SetShown(st == "drg")
  if st == "drg" then w.roadEmb:SetVertexColor(rgb(road.k)); w.roadEmb:SetTexCoord(0, 1.3, 0, 1.8); w.roadEmb:SetAlpha(0.75) end
  w.roadO:SetShown(road.fig and true or false)
  if road.fig then cell(w.roadFig, road.fig) end
  RG.RoadPlace(w, 0, 0)
  if r.dark then RG.RoadLight(w, r); w.roadFoil:SetDesaturated(finish < 3) end   -- (a plain print lights in the villain's own color, a Holo in all of them)
  w.roadFoil:SetTexture(MEDIA .. (st == "old" and "GalleryStars" or "RoadFoil"), "REPEAT", "REPEAT")
  if r.foil then w.roadFoil:Show(); w.roadFoil:SetDesaturated(finish == 2); w.roadFoil:SetTexCoord(0, 0.8, 0, 1.1); w.roadFoil:SetAlpha(r.foil)
    if gild then w.roadFoil:SetVertexColor(1, 0.8, 0.4) elseif st == "hero" and road.k then local x, y, z = rgb(road.k); w.roadFoil:SetVertexColor(0.35 + x * 0.65, 0.35 + y * 0.65, 0.35 + z * 0.65) else w.roadFoil:SetVertexColor(1, 1, 1) end
  elseif not r.dark then w.roadFoil:Hide() end
  if r.foil or r.sway or r.breathe or r.dark or r.run or r.float or r.ember then live[w] = r; mover:Show() end
  RG.RoadText(w, card, def, w.roadRules)
  -- the number in its set, how the print was made (a tab on the card's top edge), and how many you have
  local L = LAY[road.st] or LAY.leg
  w.num:SetTextColor(rgb(L.col[5])); w.num:SetShown(w.cw >= 150 and not L.nonum and card.tier ~= 7)
  w.num:SetShadowColor(0, 0, 0, (L.kw == GOLD or road.st == "day") and 0.9 or 0)
  w.num:ClearAllPoints(); w.num:SetPoint("CENTER", w, "TOPLEFT", 336 * k, -(L.num or 901) * k)
  if w.num:IsShown() and w.numLong then
    U.setfont(w.num, "head", math.max(6.5, 20 * k)); w.num:SetText(w.numLong[1])
    local wd = w.num.GetUnboundedStringWidth and w.num:GetUnboundedStringWidth() or w.num:GetStringWidth()
    if type(wd) ~= "number" or wd > 380 * k or #w.numLong[1] * 13 > 520 then w.num:SetText(w.numLong[2]) end
  end
  if w.cw >= 150 and finish > 1 or (card.tier == 7 and w.cw >= 150) then
    w.pill:ClearAllPoints(); w.pill:SetPoint("TOPLEFT", w, "TOPLEFT", 480 * k, 8 * k); w.pill:SetPoint("BOTTOMRIGHT", w, "TOPLEFT", 648 * k, -36 * k); w.pill:Show()
    U.setfont(w.fin, "title", math.max(6, 18 * k)); w.fin:SetText(((card.tier == 7 and "Mythic") or (RG.ArcadeFinishName and RG.ArcadeFinishName(card, finish, U.FNAME and U.FNAME[finish] or "")) or ""):upper())
  else w.pill:Hide() end
  U.setfont(w.count, "title", math.max(9, 13 * w.u), "OUTLINE"); w.count:SetText(copies and copies > 1 and ("x" .. copies) or "")
  if a and a.showcase then for _, n in ipairs(a.showcase) do if n == (card.key or card.name) then w.pin:Show() end end end
  for _, fn in ipairs(RG.ArcadeRoadHooks) do pcall(fn, w, card, finish) end
  if not card.road then for _, fn in ipairs(RG.ArcadeLookHooks) do pcall(fn, w, card, finish) end end
end

-- before every paint: everything of a road card away, and the pieces it borrowed back in their places
RG.ArcadeCardHooks = RG.ArcadeCardHooks or {}
table.insert(RG.ArcadeCardHooks, 1, function(w, card)
  if card or not rawget(w, "roadBg") or not w.roadOn then return end
  if w.roadR and w.roadR.dark then w.roadBg:SetVertexColor(1, 1, 1); w.roadFig:SetVertexColor(1, 1, 1) end
  w.roadOn = nil; live[w] = nil; w.roadR = nil; w.roadLook = nil
  w.roadC:Hide(); w.roadM:Hide(); w.roadO:Hide()
  for _, n in ipairs({ "roadName", "roadLine", "roadText", "roadStory", "roadCap" }) do w[n]:Hide() end
  local u = w.u
  w.num:ClearAllPoints(); w.num:SetPoint("CENTER", w, "TOPLEFT", 128 * u, -343 * u)
  w.num:SetShadowColor(0, 0, 0, 0)
  w.pill:ClearAllPoints(); w.pill:SetPoint("TOPLEFT", w, "TOPLEFT", 184 * u, -6 * u); w.pill:SetPoint("BOTTOMRIGHT", w, "TOPLEFT", 246 * u, -22 * u); w.pill:Hide()
  w.text:Show()
end)

-- ---------------------------------------------------------------------------
-- The sets always for sale, with fronts of their own (Media/Arcade/RoadPacks.blp, tools/arcade/road_packs.py; the gallery's three: ArcadeGallery.lua)
-- ---------------------------------------------------------------------------
local SETAT = {}
for i, n in ipairs(RG.ARCADE_ROAD_SETS or {}) do SETAT[n] = i end
function RG.ArcadeRoadSet(name) return SETAT[name or ""] ~= nil end
-- what a road card is, for the lines that say "Item", "NPC" or "Place" (nil for every other card)
local KINDS = { page = "Spell", post = "Journey", story = "Story", ink = "Story", place = "Place", day = "Place", night = "Place", com = "Common folk", comp = "Companion", sec = "Secret", mur = "Painting", rel = "Relic" }
function RG.ArcadeRoadKind(c)
  local r = c and c.road
  if not r then return nil end
  if c.kind == 2 then return r.st == "comp" and "Companion" or "Creature" end
  if r.st == "alt" then return c.kind == 3 and "Place" or "Item" end
  if r.st == "old" then return c.kind == 3 and "Place" or "Spell" end
  return KINDS[r.st] or (r.st:find("^pan") and "Panorama") or (r.st == "bg" or r.st == "two") and "Battlefield" or "Story"
end
-- its picture on the Arena's board: who it is, else a square of its place, else its spell's icon
function RG.RoadPortrait(c)
  local r = c.road
  if r.icon then return "icon", "Interface\\Icons\\" .. r.icon end
  if r.po then return "tex", RG.RoadCell(r.po) end
  return "tex", RG.RoadBack(c)
end
-- a square out of the card's picture: what stands behind a figure on the Arena's board
function RG.RoadBack(c)
  local b = c.road.bg
  local h = (b[3] - b[2]) * 0.8; local x, y = (b[2] + b[3]) / 2, b[4] + (b[5] - b[4]) * 0.3
  return RG.RoadCell({ b[1], x - h / 2, x + h / 2, math.max(b[4], y - h / 2), math.max(b[4], y - h / 2) + h })
end
-- the picture on a road set's tile: a wide strip of one of its cards
RG.ARCADE_ROAD_SHOW = { ["Legends of the Road"] = "The Last Mok'Nathal", ["Famous Places"] = "Booty Bay", ["Companions and Common Folk"] = "Murky", ["The Spellbook"] = "Polymorph", ["Battlegrounds"] = "Alterac Valley" }
function RG.RoadSetArt(name)
  local e = ROAD[RG.ARCADE_ROAD_SHOW[name] or ""]; if not e then return nil end
  local b = e.bg; local wd, full = b[3] - b[2], b[5] - b[4]
  local h = math.min(full, wd * 0.7); local top = b[4] + (full - h) * 0.42
  local file, l, r, t, bt = RG.RoadCell({ b[1], b[2], b[3], top, top + h })
  return file, l, r, t, bt, wd / h
end
-- where a road card comes from (the collection's tooltip)
RG.ArcadeTipHooks = RG.ArcadeTipHooks or {}
table.insert(RG.ArcadeTipHooks, function(c)
  if not (c and c.road and c.dun and SETAT[c.dun]) then return false end
  GameTooltip:AddLine("From any pack, or a " .. c.dun .. " pack to look for this set only", 0.55, 0.8, 1, true)
  return true
end)
local KIT = {   -- { the frame its pieces come from, main colour, accent }
  ["Legends of the Road"] = { "timber", { 0.416, 0.247, 0.11 }, { 1, 0.816, 0.541 } },
  ["Famous Places"] = { "elven", { 0.173, 0.329, 0.471 }, { 0.749, 0.894, 1 } },
  ["Companions and Common Folk"] = { "vine", { 0.298, 0.416, 0.18 }, { 0.894, 0.949, 0.627 } },
  ["The Spellbook"] = { "arcane", { 0.29, 0.196, 0.565 }, { 0.847, 0.769, 1 } },
  ["Battlegrounds"] = { "orc", { 0.369, 0.149, 0.133 }, { 1, 0.769, 0.604 } },
}
local function px(x, y, w, h) return MEDIA .. "RoadPacks", (x + 1) / 1024, (x + w - 1) / 1024, (y + 1) / 1024, (y + h - 1) / 1024 end
RG.PACK_KIT = RG.PACK_KIT or {}
for n, k in pairs(KIT) do if SETAT[n] then RG.PACK_KIT[n] = k end end
do
  local front, boss = RG.PackCell, RG.BossCell
  function RG.PackCell(name) local i = SETAT[name or ""]; if i then return px((i - 1) % 4 * 256, math.floor((i - 1) / 4) * 384, 256, 384) end; if front then return front(name) end end
  function RG.BossCell(name) local i = SETAT[name or ""]; if i then return px(256 + (i - 1) % 4 * 170, 384 + math.floor((i - 1) / 4) * 170, 170, 170) end; if boss then return boss(name) end end
end
-- a line about each on its Album page and in the Shop (what its cards do; what is in it)
RG.ARCADE_THEMES = RG.ARCADE_THEMES or {}
for n, t in pairs({
  ["Legends of the Road"] = { about = "famous faces, each with a trick", has = "The people and creatures everyone met on the way to 60, the roads and boats between, and twelve stories." },
  ["Famous Places"] = { about = "a spell for every town, by day and by night", has = "Towns as picture postcards, the capitals by day and by night, and views that run over three cards." },
  ["Companions and Common Folk"] = { about = "small and cheap, better together", has = "Companion pets, and the ordinary folk and creatures of the road." },
  ["The Spellbook"] = { about = "spells for decks of their own class", has = "Five pages for each of the nine classes." },
  ["Battlegrounds"] = { about = "Alliance and Horde, soldiers and fields", has = "Alterac Valley, Warsong Gulch and Arathi Basin, and who fights there." },
}) do if SETAT[n] then RG.ARCADE_THEMES[n] = t end end
