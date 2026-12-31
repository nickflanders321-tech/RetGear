-- Waypath+ cards: a card's border: its dungeon's side rails, its rarity's crest, and a Mythic's boss stepping out of the frame.
--   * the rails are the place's own materials (timber and iron, brass gears, basalt and lava...): 16 kits, one for each
--     dungeon and raid (RG.PACK_KIT, or KIT below), drawn by tools/arcade/art_borders.py
--   * the crest says the rarity by its shape as well as its metal: small caps, corner studs, brackets, a small crest, a
--     crest with wings, a broken crown, a full crown
--   * on a big card (190 and up) everything shows and stands a little past the card's edge; on a small one the rails are
--     thinner and the crest is small, so neighbours never touch; under 90 there is no border
--   * a dungeon's Mythic, big: its boss is larger and its head and shoulders stand in front of the frame and the crown
--   * the mouse over a big card: the place behind shifts a little one way and the creature the other (not with calm on)
-- Card widgets are used again for other cards: every paint first puts the card back as it was (RG.ArcadeCardHooks, no card).
local _, RG = ...
local MEDIA = "Interface\\AddOns\\Waypath\\Media\\Arcade\\"
local BIG, SMALL = 190, 90

-- which kit a place uses, when RG.PACK_KIT (ArcadePackArt.lua) doesn't say
local KIT = {
  ["The Hall of Thanes"] = "dwarf", ["Ragefire Chasm"] = "lava", ["Ruins of Lordaeron"] = "gothic", ["The Deadmines"] = "timber",
  ["Wailing Caverns"] = "vine", ["Shadowfang Keep"] = "gothic", ["Blackfathom Deeps"] = "coral", ["Excavation Site: Wetlands"] = "timber",
  ["The Stockade"] = "prison", ["City of Dalaran"] = "arcane", ["Gnomeregan"] = "gear", ["Razorfen Kraul"] = "thorn",
  ["Scarlet Monastery"] = "scarlet", ["The Drowned City"] = "coral", ["Razorfen Downs"] = "thorn", ["Krol'dok Stronghold"] = "orc",
  ["Uldaman"] = "dwarf", ["Zul'Farrak"] = "troll", ["Maraudon"] = "vine", ["Alcaz Prison"] = "prison", ["Blackmaw Hold"] = "orc",
  ["Blackrock Depths"] = "lava", ["The Temple of Atal'Hakkar"] = "troll", ["Dire Maul"] = "elven", ["Blackrock Spire"] = "orc",
  ["Stratholme"] = "gothic", ["Scholomance"] = "gothic", ["The Shaper's Terrace"] = "jungle", ["The Barrow Deeps"] = "elven",
  ["Hyjal Summit"] = "elven", ["Onyxia's Lair"] = "dragon",
}
-- the rails' places on BordersRails.blp
local RAIL = {}
for i, k in ipairs({ "arcane", "coral", "dragon", "dwarf", "elven", "gear", "gothic", "jungle", "lava", "orc", "prison", "scarlet", "thorn", "timber", "troll", "vine" }) do RAIL[k] = i - 1 end
RG.ARCADE_RAILS = RAIL

-- the place a card is from (a dungeon or raid), and its kit
local function placeOf(c)
  return c and ((RG.ARCADE_SET_MYTHIC_OF and RG.ARCADE_SET_MYTHIC_OF[c.key or ""]) or c.dun or (RG.ARCADE_DUNGEON_OF and RG.ARCADE_DUNGEON_OF[c.name])) or nil
end
function RG.ArcadeRailOf(c)
  local p = placeOf(c); if not p then return nil end
  local e = RG.PACK_KIT and RG.PACK_KIT[p]
  local k = e and e[1]
  if not (k and RAIL[k]) then k = KIT[p] end
  return k and RAIL[k] and k or nil, p
end
-- a piece of a sheet, in its pixels, a pixel in from its edges
local function cut(t, x, y, w, h, flip)
  local l, r = (x + 1) / 1024, (x + w - 1) / 1024
  if flip then l, r = r, l end
  t:SetTexCoord(l, r, (y + 1) / 1024, (y + h - 1) / 1024)
end
-- the seven crests: three across, 292 x 200 (the left half of a card's top, from 14 left of it and 46 above; 2 pixels a
-- unit); the eighth is the right half of the Artifact's broken crown. Below them the lower left corners, 128 across.
local function crestAt(i) return 2 + (i % 3) * 292, 2 + math.floor(i / 3) * 200 end
function RG.ArcadeCrestOf(c) local t = c and tonumber(c.tier); return t and t >= 1 and t <= 7 and t or nil end

-- ---------------------------------------------------------------------------
-- The pieces on a card
-- ---------------------------------------------------------------------------
local function piecesOf(w)
  local d = rawget(w, "bord")
  if d then return d end
  d = { all = {} }
  local function tex(key, sheet)
    local t = w.top:CreateTexture(nil, "ARTWORK", nil, 2); t:SetTexture(MEDIA .. sheet); t:Hide()
    d[key] = t; d.all[#d.all + 1] = t
  end
  tex("railL", "BordersRails"); tex("railR", "BordersRails")
  tex("tl", "BordersCrests"); tex("tr", "BordersCrests"); tex("bl", "BordersCrests"); tex("br", "BordersCrests")
  tex("crownL", "BordersCrests"); tex("crownR", "BordersCrests"); tex("dot", "BordersCrests")   -- (dot: the kind's emblem in the crown's ring, behind a painted card's figure)
  rawset(w, "bord", d)
  return d
end
-- behind the figure of a card in the road cards' look, or on top as on every other card
local function level(w, d, low)
  low = low and rawget(w, "roadM") and true or false
  if (d.low or false) == low then return end
  d.low = low
  for _, t in ipairs(d.all) do t:SetParent(low and w.roadM or w.top) end
end
-- t on card w, its corners in card units
local function at(w, t, x0, y0, x1, y1)
  local u = w.u or 1
  t:ClearAllPoints()
  t:SetPoint("TOPLEFT", w, "TOPLEFT", x0 * u, -y0 * u); t:SetPoint("BOTTOMRIGHT", w, "TOPLEFT", x1 * u, -y1 * u)
  t:Show()
end
local function rails(w, d, kit, big)
  local x = 4 + RAIL[kit] * 64
  -- (28 units wide, standing half off the card's edge; on a small card thin, between the edge and the picture)
  local mid, half = big and 0 or 4, big and 14 or 8.4
  cut(d.railL, x, 2, 56, 544); at(w, d.railL, mid - half, 42, mid + half, 314)
  cut(d.railR, x, 2, 56, 544, true); at(w, d.railR, 256 - mid - half, 42, 256 - mid + half, 314)
end
local function corners(w, d, tier, big)
  local x, y = crestAt(tier - 1)
  local x2, y2 = x, y
  if tier == 6 then x2, y2 = crestAt(7) end
  -- (k: their size; o: how far in from the card's corner)
  local k, o = big and 1 or 0.74, big and 0 or 2.6
  local l, f, e = o - 14 * k, o + 51 * k, o + 50 * k
  cut(d.tl, x, y + 64, 130, 128); at(w, d.tl, l, l, f, e)
  cut(d.tr, x2, y2 + 64, 130, 128, true); at(w, d.tr, 256 - f, l, 256 - l, e)
  local bx, by, g = 2 + (tier - 1) * 128, 602, o + 48 * k
  local t = o - 10 * k
  cut(d.bl, bx, by, 124, 124); at(w, d.bl, l, 358 - o - 52 * k, g, 358 - t)
  cut(d.br, bx, by, 124, 124, true); at(w, d.br, 256 - g, 358 - o - 52 * k, 256 - l, 358 - t)
end
-- the crown (Epic and up): k its scale, about the middle of the card's top edge; down: how much lower it sits
local function crown(w, d, tier, k, down)
  if tier < 4 then return end
  local x, y = crestAt(tier - 1)
  local x2, y2 = x, y
  if tier == 6 then x2, y2 = crestAt(7) end
  -- (its half: 51 to 128 across, from 46 above the card to 32 down)
  cut(d.crownL, x + 130, y, 155, 156); at(w, d.crownL, 128 - 77 * k, -46 * k + down, 128, 32 * k + down)
  cut(d.crownR, x2 + 130, y2, 155, 156, true); at(w, d.crownR, 128, -46 * k + down, 128 + 77 * k, 32 * k + down)
end

-- a card in a grading case: there is little room past its edges
local function inCase(w)
  local p = w.GetParent and w:GetParent()
  return p and rawget(p, "card") == w and rawget(p, "glass") and true or false
end

-- ---------------------------------------------------------------------------
-- A Mythic's boss, out of its window
-- ---------------------------------------------------------------------------
-- How each boss stands: s, how much bigger than in the window; y, how far down the card (units) the middle of its picture is.
-- Set from the real models' sizes (tools/render/model.py): the head stands about 28 above the card, the feet on the name's
-- edge or cut there, the shoulders inside the card. A boss not listed stands as STAND says.
RG.ARCADE_BREAKOUT = {
  ["Aku'mai"] = { 1.9, 75 }, ["Amnennar the Coldbringer"] = { 1.7, 75 }, ["Archaedas"] = { 1.93, 77 }, ["Archmage Arugal"] = { 1.06, 74 },
  ["Baron Rivendare"] = { 1.8, 82 }, ["Blazeroar"] = { 0.5, 82 }, ["Bruegal Ironknuckle"] = { 1.82, 63 }, ["Charlga Razorflank"] = { 0.97, 88 },
  ["Chief Ukorz Sandscalp"] = { 1.8, 79 }, ["Darkmaster Gandling"] = { 1.4, 78 }, ["Edwin VanCleef"] = { 1.44, 67 }, ["Emperor Dagran Thaurissan"] = { 1.79, 66 },
  ["Goraluk Anvilcrack"] = { 1.57, 68 }, ["Jammal'an the Prophet"] = { 1.79, 76 }, ["Jergosh the Invoker"] = { 1.66, 75 }, ["King Gordok"] = { 1.6, 82 },
  ["Mekgineer Thermaplugg"] = { 1.90, 73 }, ["Min'loth the Serpent"] = { 1.51, 68 }, ["Mutanus the Devourer"] = { 1.56, 82 }, ["Nanaya"] = { 1.43, 66 },
  ["Overlord Mugg"] = { 1.63, 60 }, ["Plunder"] = { 1.16, 46 }, ["Princess Theradras"] = { 1.71, 83 }, ["Rath'mael"] = { 1.30, 68 },
  ["Relic Guardian"] = { 1.16, 46 }, ["Scarlet Commander Mograine"] = { 1.42, 67 }, ["Shade of the Archmage"] = { 1.39, 64 }, ["Varrox Bleakhoof"] = { 1.86, 65 },
}
local STAND = { 1.2, 80 }
-- where the boss is cut, so the name stays clear: the window's lower edge, or on a Full art print (a dungeon's Mythic usually
-- is one) down in the dark its text sits on
local function footOf(w) return rawget(w, "fullArt") and 250 or 203 end

-- (one more layer while a boss is out: the frame goes between the picture and the creature, so the rest move up one)
local relevel = RG.ArcadeRelevel
function RG.ArcadeRelevel(w)
  local b = rawget(w, "brk")
  if not (b and b.on) then return relevel(w) end
  local base = w.GetFrameLevel and w:GetFrameLevel() or 1
  for fr, off in pairs(rawget(w, "layers") or {}) do if fr.SetFrameLevel then fr:SetFrameLevel(base + (off >= 2 and off + 1 or off)) end end
  b.back:SetFrameLevel(base + 2); b.boss:SetFrameLevel(base + 3)
end
-- the parts of the frame that go behind the boss
local function frameParts(w)
  local l = { w.win, w.frameTex, w.edge }
  for _, t in ipairs((rawget(w, "bord") or {}).all or {}) do l[#l + 1] = t end
  return l
end
-- where the boss's picture is: dx, dy a small shift (the mouse)
local function standAt(w, b, dx, dy)
  local u, FOOT = w.u or 1, footOf(w)
  local h = 2 * (FOOT - b.y)              -- (the picture ends exactly at the window's foot, so nothing has to be clipped)
  local wd = h * (228 / 178)              -- (the window's own shape: the game frames the creature as it does in the window)
  local m = b.m
  if m then
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", w, "TOPLEFT", (128 - wd / 2 + dx) * u, -(FOOT - h) * u); m:SetPoint("BOTTOMRIGHT", w, "TOPLEFT", (128 + wd / 2 + dx) * u, -FOOT * u)
  end
  if b.pic then
    local z = b.size
    b.tex:ClearAllPoints(); b.tex:SetPoint("CENTER", b.boss, "TOPLEFT", (128 + 60 + dx) * u, -(b.y + 60 + dy) * u); b.tex:SetSize(z * u, z * u)
  end
  return h
end
local function stepBack(w)
  local b = rawget(w, "brk")
  if not (b and b.on) then return end
  b.on = false
  for _, t in ipairs(frameParts(w)) do t:SetParent(w.top) end
  b.back:Hide(); b.boss:Hide(); b.tex:Hide()
  b.m, b.pic = nil, nil
  w.crest:SetSize(30 * w.u, 30 * w.u); w.crest:ClearAllPoints(); w.crest:SetPoint("CENTER", w, "TOPLEFT", 128 * w.u, -9 * w.u)
  relevel(w)
end
-- a boss the game can't draw: its own picture
local function pictureOf(card)
  local file, l, r, t, b
  if RG.ItemCell then file, l, r, t, b = RG.ItemCell(card.name) end
  if not file and RG.BossCell then file, l, r, t, b = RG.BossCell((placeOf(card))) end
  return file, l, r, t, b
end
local function showPicture(w, b, card)
  local file, l, r, t, bt = pictureOf(card)
  if not file then return false end
  b.tex:SetTexture(file); b.tex:SetTexCoord(l, r, t, bt)
  b.m, b.pic, b.size, b.y = nil, true, 236, 88
  -- (the boss frame ends at the window's foot and clips its picture there)
  standAt(w, b, 0, 0); b.tex:Show()
  w.art:Hide()
  return true
end
local function stepOut(w, card)
  local m = rawget(w, "model")
  local live = m and m:IsShown() and m.creature
  if not live and not (w.art:IsShown() and pictureOf(card)) and not (RG.BossCell and RG.BossCell((placeOf(card)))) then return end
  local u = w.u
  local b = rawget(w, "brk")
  if not b then
    b = {}
    b.back = CreateFrame("Frame", nil, w); b.back:SetAllPoints(w)
    b.boss = CreateFrame("Frame", nil, w)
    b.boss:SetPoint("TOPLEFT", w, "TOPLEFT", -60 * u, 60 * u); b.boss:SetPoint("BOTTOMRIGHT", w, "TOPLEFT", 316 * u, -203 * u)
    if b.boss.SetClipsChildren then b.boss:SetClipsChildren(true) end
    b.tex = b.boss:CreateTexture(nil, "ARTWORK"); b.tex:Hide()
    rawset(w, "brk", b)
  end
  b.on, b.pic, b.m = true, nil, nil
  b.boss:SetPoint("BOTTOMRIGHT", w, "TOPLEFT", 316 * u, -footOf(w) * u)
  b.back:Show(); b.boss:Show()
  local d = rawget(w, "bord")    -- (the crown without its ring: the emblem it holds has moved)
  if d then cut(d.crownL, 586 + 130, 402, 155, 156); cut(d.crownR, 586 + 130, 402, 155, 156, true) end
  for _, t in ipairs(frameParts(w)) do t:SetParent(b.back) end
  -- the kind's emblem: from the top, where the boss's head is, to the joint above the name
  w.crest:SetSize(24 * u, 24 * u); w.crest:ClearAllPoints(); w.crest:SetPoint("CENTER", w, "TOPLEFT", 128 * u, -199 * u)
  if live then
    local e = RG.ARCADE_BREAKOUT[card.name] or STAND
    b.m, b.y = m, e[2]
    local h = standAt(w, b, 0, 0)
    -- (the game scales a model to its frame's height: the camera sits back by as much, less what the boss grows)
    m.camMul = (h / 178) / e[1]
    if e[3] then m.face = e[3] end
    RG.ArcadeLayer(w, m, 2)
    RG.ArcadeRelevel(w)
    if RG.ArcadeApplyCam then RG.ArcadeApplyCam(m, card) end
    if m.SetFacing and m.face then pcall(m.SetFacing, m, m.face) end
    -- (a model this client can't draw, file number 0 once it has been on screen long enough to load: the boss's picture
    -- instead. Hidden alone is no sign of that: the Mythic moment keeps the boss hidden until the card lands)
    if C_Timer and C_Timer.After then
      local seen, tries = 0, 0
      local token = {}; b.token = token
      local function look()
        if w.card ~= card or not b.on or b.m ~= m or b.token ~= token then return end
        tries = tries + 1
        if m:IsShown() then seen = seen + 0.5 end
        local ok, fid = false, nil
        if m.GetModelFileID then ok, fid = pcall(m.GetModelFileID, m) end
        if ok and type(fid) == "number" and fid > 0 then return end   -- (loaded)
        if ok and fid == 0 and (seen >= 2.5 or (seen >= 2 and not m:IsShown())) then
          m:Hide()
          if showPicture(w, b, card) then if rawget(w, "scn") and RG.ArcadeUI.hideScene then RG.ArcadeUI.hideScene(w.scn) end else stepBack(w) end
          return
        end
        if tries < 40 then C_Timer.After(0.5, look) end
      end
      C_Timer.After(0.5, look)
    end
  else
    showPicture(w, b, card)
    RG.ArcadeRelevel(w)
  end
end

-- ---------------------------------------------------------------------------
-- The mouse over a big card: the place behind moves a little away from it, the creature a little toward it
-- ---------------------------------------------------------------------------
local tilt = CreateFrame("Frame"); tilt:Hide()
local function place(w, x, y, k)
  if rawget(w, "roadOn") then   -- (ArcadeRoad.lua: a Full art print sways by itself)
    if w.roadR and not w.roadR.sway then RG.RoadPlace(w, 9 * x * k * (w.cw / 672), -5 * y * k * (w.cw / 672), k) end
    return
  end
  local u, bg = w.u or 1, rawget(w, "smBg")
  if bg and bg:IsShown() then
    -- (a little bigger than its window while it moves, so no edge shows)
    local g, dx, dy = 5 * k * u, -4 * x * k * u, -3 * y * k * u
    bg:ClearAllPoints(); bg:SetPoint("TOPLEFT", w.artClip, "TOPLEFT", -g + dx, g + dy); bg:SetPoint("BOTTOMRIGHT", w.artClip, "BOTTOMRIGHT", g + dx, -g + dy)
  end
  local b, m = rawget(w, "brk"), rawget(w, "model")
  if b and b.on then standAt(w, b, 3 * x * k, 0)
  elseif m and m:IsShown() and rawget(w, "pic") then
    local dx, dy = 2 * x * k * u, 1.5 * y * k * u
    m:ClearAllPoints(); m:SetPoint("TOPLEFT", w.pic, "TOPLEFT", 2 + dx, -2 + dy); m:SetPoint("BOTTOMRIGHT", w.pic, "BOTTOMRIGHT", -2 + dx, 2 + dy)
  end
end
local function settle(w)
  if tilt.w ~= w then return end
  tilt.w = nil; tilt:Hide()
  local bg = rawget(w, "smBg"); if bg then bg:ClearAllPoints(); bg:SetAllPoints(w.artClip) end
end
tilt:SetScript("OnUpdate", function(self, dt)
  self.acc = (self.acc or 0) + (dt or 0)
  if self.acc < 1 / 40 then return end
  local w, step = self.w, math.min(0.1, self.acc); self.acc = 0
  if not w then self:Hide() return end
  if not w:IsVisible() then settle(w) return end
  local over = w:IsMouseOver()
  if over and GetCursorPosition then
    local cx, cy = GetCursorPosition()
    local s, l, b, wd, ht = w:GetEffectiveScale(), w:GetRect()
    if type(l) == "number" and wd > 0 and ht > 0 and s > 0 then
      local tx = math.max(-1, math.min(1, ((cx / s - l) / wd) * 2 - 1)); local ty = math.max(-1, math.min(1, ((cy / s - b) / ht) * 2 - 1))
      local e = math.min(1, step * 9)
      self.x, self.y = self.x + (tx - self.x) * e, self.y + (ty - self.y) * e
    end
  end
  self.k = math.max(0, math.min(1, self.k + (over and step or -step) * 5))
  place(w, self.x, self.y, self.k)
  if self.k <= 0 and not over then settle(w) end
end)
do local h = tilt.GetScript and tilt:GetScript("OnUpdate"); if h and RG.PerfWrap then tilt:SetScript("OnUpdate", RG.PerfWrap("cardTilt", h)) end end
local function hoverStart(w)
  local a = WaypathDB and WaypathDB.arcade
  if (a and a.calm) or not w.card or not rawget(w, "known") or w.card.mythic then return end
  if tilt.w and tilt.w ~= w then place(tilt.w, 0, 0, 0); settle(tilt.w) end
  if tilt.w ~= w then tilt.w, tilt.x, tilt.y, tilt.k = w, 0, 0, 0 end
  tilt:Show()
end
RG.ArcadeTilt = tilt

-- ---------------------------------------------------------------------------
-- After every paint
-- ---------------------------------------------------------------------------
local function border(w, card, finish)
  local d = rawget(w, "bord")
  if not (card and finish) then
    settle(w); stepBack(w)
    if d then for _, t in ipairs(d.all) do t:Hide() end; level(w, d, false) end
    return
  end
  local cw = w.cw or 0
  if cw < SMALL or not rawget(w, "top") then return end
  local tier = RG.ArcadeCrestOf(card)
  local kit = RG.ArcadeRailOf(card)
  local big, case = cw >= BIG, inCase(w)
  if big and not rawget(w, "tiltOn") and w.HookScript then rawset(w, "tiltOn", true); pcall(w.HookScript, w, "OnEnter", hoverStart) end
  local full, gold = finish == 4 and not card.mythic, finish == 5 and not card.mythic
  d = piecesOf(w); level(w, d, rawget(w, "roadOn"))
  for _, t in ipairs(d.all) do t:Hide() end
  -- (a Full art print has no frame and a painted Mythic its own: no rails there, but on a dungeon's Mythic, whatever its print. Winter Veil's cards have a frame of their own)
  local own = card.dun == "Feast of Winter Veil"
  if kit and (not full or tier == 7) and not card.mythic then rails(w, d, kit, big and not case) end
  if tier and not own then
    if not gold then corners(w, d, tier, big and not case) end      -- (a Gilded print has gold corners of its own)
    if d.low and tier >= 4 then   -- (its ring holds the kind's emblem, as on every other card)
      local k, y = 1, 9
      if case then k, y = 0.5, 9.5 elseif not big then k, y = 0.45, 10 end
      d.dot:SetTexture(MEDIA .. "Crests"); d.dot:SetTexCoord((card.kind - 1) / 4, card.kind / 4, 0, 1); at(w, d.dot, 128 - 15 * k, y - 15 * k, 128 + 15 * k, y + 15 * k)
    end
    if big and not case then crown(w, d, tier, 1, 0) else crown(w, d, tier, case and 0.5 or 0.45, case and 5 or 6) end
  end
  if big and not case and tier == 7 and card.kind == 2 and not card.mythic and RG.ARCADE_SET_MYTHIC_OF and RG.ARCADE_SET_MYTHIC_OF[card.key or ""] then stepOut(w, card) end
end
RG.ArcadeBorder = border
RG.ArcadeCardHooks = RG.ArcadeCardHooks or {}
table.insert(RG.ArcadeCardHooks, border)
RG.ArcadeLookHooks = RG.ArcadeLookHooks or {}; table.insert(RG.ArcadeLookHooks, border)   -- (an older card in the road cards' look: ArcadeRoad.lua)
-- (a painted Mythic's paint ends in this one instead)
local mythicHook = RG.ArcadeMythicCardHook
function RG.ArcadeMythicCardHook(w, card, finish)
  if mythicHook then pcall(mythicHook, w, card, finish) end
  if card and card.mythic then pcall(border, w, card, finish) end
end
