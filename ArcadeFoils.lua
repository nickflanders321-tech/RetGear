-- Waypath+ cards: one foil pattern for each finish, behind the character.
--   Common     nothing: matte
--   Rare       silver: a glint that runs round the frame's metal, and a breath of brushed silver behind the art
--   Holo       runes in every colour, faint until a slanting band of light passes over them
--   Full art   ley lines, with light flowing along them
--   Gilded     gold leaf with a tooled halo; a glint catches only its raised parts (a Frostbound card: the same in ice)
--   Prismatic  cut crystal, two sets of facets that slide against each other (a dungeon's Mythic too, at its own strength)
-- How it's drawn: a pattern is a mask (its shape) over a sheet of colours. The mask drifts a little, the colours slide
-- under it at another speed, so every rune and facet changes colour by itself. All of it sits under the 3D model or the
-- item's picture; a place has nothing in front of its picture, so there it keeps to the sky and the edges.
-- It moves on the cards you see at 136 or wider, and on a small card while you point at it. On a big card the light
-- follows the mouse. /wp cards calm: every pattern stands still.
-- The pictures: tools/arcade/art_foils.py (Media/Arcade/Foil2_*).
local _, RG = ...
local MEDIA = "Interface\\AddOns\\Waypath\\Media\\Arcade\\"
local F = MEDIA .. "Foil2_"
local CARD_V = 358 / 512
local CLAMP = "CLAMPTOBLACKADDITIVE"
local sin, cos, min, max, abs = math.sin, math.cos, math.min, math.max, math.abs
local ICE = { 0.6, 0.86, 1 }
local MOVE_W, BIG_W = 136, 190           -- this wide: it moves by itself; this wide: it follows the mouse
local CYCLE, SWEEP = 6.4, 2.3            -- seconds from one glint to the next, and how long one takes

local live = setmetatable({}, { __mode = "k" })   -- card widget -> its state, while its pattern moves
local function calm() local a = WaypathDB and WaypathDB.arcade; return a and a.calm end
local function now() return GetTime and GetTime() or 0 end

-- which pattern a card wears
local function kindOf(card, finish)
  if not (card and finish) then return nil end
  if card.mythic then return RG.ArcadeIsPrismatic and RG.ArcadeIsPrismatic(card, finish) and "crystal" or nil end
  if card.tier == 7 then return "crystal" end
  return finish == 2 and "silver" or finish == 3 and "runes" or finish == 4 and "ley" or finish == 5 and "leaf" or nil
end
RG.ArcadeFoilKind = kindOf

-- ---------------------------------------------------------------------------
-- The pieces. Each pattern: { sheet, blend, strength at rest, masks... }, from the back to the front
-- (masks: V where the foil may show, A and B the two shapes, L the band of light)
-- ---------------------------------------------------------------------------
local WHITE = "Interface\\Buttons\\WHITE8X8"
local SPEC = {
  silver = { { F .. "Brushed", "ADD", 0.07, "V" }, { F .. "Brushed", "ADD", 0.2, "V", "L" } },
  runes = { a = F .. "RunesA", b = F .. "RunesB",
    { WHITE, "BLEND", 0.34, "V" }, { F .. "Spectrum", "ADD", 0.5, "V", "A" }, { F .. "Spectrum", "ADD", 0.55, "V", "B" },
    { F .. "Spectrum", "ADD", 0.16, "V", "L" }, { F .. "Spectrum", "ADD", 1, "V", "L", "A" } },
  ley = { a = F .. "LeyA", b = F .. "LeyB",
    { WHITE, "BLEND", 0.26, "V" }, { F .. "Aurora", "ADD", 0.34, "V", "B" }, { F .. "Aurora", "ADD", 0.85, "V", "A" } },
  leaf = {
    { F .. "Leaf", "BLEND", 0.96, "V" }, { F .. "LeafL", "ADD", 0.34, "V" }, { F .. "LeafR", "ADD", 0.34, "V" },
    { F .. "LeafL", "ADD", 1, "V", "L" }, { F .. "LeafR", "ADD", 1, "V", "L" } },
  crystal = { a = F .. "FacetA", b = F .. "FacetB", e = F .. "FacetE",
    { WHITE, "BLEND", 0.24, "V" }, { F .. "Spectrum", "ADD", 0.36, "V", "B" }, { F .. "Spectrum", "ADD", 0.42, "V", "A" },
    { WHITE, "ADD", 0.26, "V", "E" }, { WHITE, "ADD", 0.8, "V", "E", "L" } },
}
local MASKFILE = { all = "MaskAll", edge = "MaskEdge", full = "MaskFull", fulledge = "MaskFullEdge", leaf = "MaskLeaf" }

local function newMask(fr, file)
  if not fr.CreateMaskTexture then return nil end
  local ok, m = pcall(fr.CreateMaskTexture, fr)
  if not (ok and m) then return nil end
  m:SetTexture(file, CLAMP, CLAMP)
  return m
end
-- one pattern on one card: its textures and masks, made the first time it is worn there. where: "under" the model or the
-- item, "over" a place's painting, or "film", on a painted Mythic (a picture with nothing to go behind)
local LAYER = { under = { "BORDER", 0 }, over = { "ARTWORK", 3 }, film = { "ARTWORK", 0 } }
local function setOf(w, st, kind, where)
  local key = kind .. where
  local s = st.sets[key]
  if s then return s end
  local fr = w.artClip
  if where == "film" then
    fr = CreateFrame("Frame", nil, w); fr:SetAllPoints(w); RG.ArcadeLayer(w, fr, 3)
    if fr.SetClipsChildren then fr:SetClipsChildren(true) end
  end
  local spec, lay = SPEC[kind], LAYER[where]
  s = { kind = kind, fr = fr, own = where == "film" }
  s.V, s.L = newMask(fr, F .. "MaskAll"), newMask(fr, F .. "Band")
  s.A, s.B, s.E = spec.a and newMask(fr, spec.a), spec.b and newMask(fr, spec.b), spec.e and newMask(fr, spec.e)
  if s.V then s.V:SetAllPoints(fr) end
  for i, p in ipairs(spec) do
    local t = fr:CreateTexture(nil, lay[1], nil, lay[2] + i - 1)
    t:SetTexture(p[1]); t:SetBlendMode(p[2]); t:SetAllPoints(fr); t:SetAlpha(p[3])
    if p[1] == WHITE and p[2] == "BLEND" then t:SetVertexColor(0.01, 0.015, 0.04) end   -- (a little shade, so the foil shows on a bright sky)
    t.lit = false
    for k = 4, #p do
      local m = s[p[k]]
      if m and t.AddMaskTexture then t:AddMaskTexture(m) elseif p[k] ~= "V" then t.off = true end   -- (no masks on this client: the shape would be a plain sheet of colour)
      if p[k] == "L" then t.lit = true end
    end
    t.a = p[3]; t:Hide(); s[i] = t
  end
  -- (the soft light under the mouse, on a big card)
  s.glare = fr:CreateTexture(nil, lay[1], nil, min(7, lay[2] + #spec)); s.glare:SetTexture(MEDIA .. "Glow"); s.glare:SetBlendMode("ADD")
  if s.V and s.glare.AddMaskTexture then s.glare:AddMaskTexture(s.V) end
  s.glare:Hide()
  st.sets[key] = s
  return s
end
-- the glint on the frame's own metal: the frame's picture again, only where the band of light is
local function rimOf(w, st)
  local r = st.rim
  if r then return r end
  r = {}
  r.L = newMask(w.top, F .. "Band")
  for i = 1, 2 do
    local t = w.top:CreateTexture(nil, "ARTWORK", nil, 1); t:SetBlendMode("ADD"); t:SetTexCoord(0, 1, 0, CARD_V); t:SetAllPoints(w)
    if r.L and t.AddMaskTexture then t:AddMaskTexture(r.L) end
    t:Hide(); r[i] = t
  end
  st.rim = r
  return r
end

-- ---------------------------------------------------------------------------
-- Where everything is now. tx, ty: how the card is turned (-1 to 1); lx: where the band of light is, 0 is the middle of the
-- picture and 1 its width; lk: how bright it is; h: how much the mouse holds it
-- ---------------------------------------------------------------------------
local function put(m, st, x, y) if m then m:ClearAllPoints(); m:SetPoint("CENTER", st.set.fr, "CENTER", x, y) end end
local function slide(t, d) d = d % 0.5; t:SetTexCoord(d, d + 0.5, d * 0.5, d * 0.5 + 0.5 * t.ratio) end
local function place(w, st, tx, ty, lx, lk, h)
  local s, W = st.set, st.W
  local kind = s.kind
  local cy = st.cy
  put(s.L, st, lx * W, cy)
  if RG.ArcadeSceneMove then RG.ArcadeSceneMove(w, tx, ty, now() - st.t0) end   -- (a boss's Full art scene: ArcadeFullScenes.lua)
  if kind == "runes" then
    put(s.A, st, tx * 0.030 * W, cy + ty * 0.024 * W); put(s.B, st, -tx * 0.022 * W, cy - ty * 0.018 * W)
    slide(s[2], 0.25 + tx * 0.17); slide(s[3], 0.1 - tx * 0.14); slide(s[4], 0.2 + tx * 0.2); slide(s[5], 0.25 + tx * 0.17)
    s[4]:SetAlpha(s[4].a * lk * st.k); s[5]:SetAlpha(s[5].a * lk * st.k)
  elseif kind == "ley" then
    put(s.A, st, tx * 0.020 * W, cy + ty * 0.016 * W); put(s.B, st, tx * 0.034 * W, cy + ty * 0.028 * W)
    slide(s[3], st.flow); slide(s[2], st.flow * 0.75 + 0.2)
  elseif kind == "leaf" then
    -- (turned left, the left-lit relief is the brighter; the glint is the same two, where the light is)
    s[2]:SetAlpha(s[2].a * st.k * (0.5 - 0.5 * tx)); s[3]:SetAlpha(s[3].a * st.k * (0.5 + 0.5 * tx))
    s[4]:SetAlpha(s[4].a * st.k * lk * (0.75 - 0.25 * tx)); s[5]:SetAlpha(s[5].a * st.k * lk * (0.75 + 0.25 * tx))
  elseif kind == "crystal" then
    put(s.A, st, tx * 0.028 * W, cy + ty * 0.022 * W); put(s.E, st, tx * 0.028 * W, cy + ty * 0.022 * W); put(s.B, st, -tx * 0.040 * W, cy - ty * 0.030 * W)
    slide(s[3], 0.25 + tx * 0.24); slide(s[2], 0.1 - tx * 0.21)
    s[5]:SetAlpha(s[5].a * lk * st.k)
  elseif kind == "silver" then
    s[2]:SetAlpha(s[2].a * lk * st.k)
  end
  local r = st.rimOn and st.rim
  if r then
    if r.L then r.L:ClearAllPoints(); r.L:SetPoint("CENTER", w, "CENTER", lx * 1.15 * w.cw, 0) end
    r[1]:SetAlpha(st.rimOn * lk); r[2]:SetAlpha(st.rimOn * lk)
  end
  if st.big then
    if h > 0.02 then
      s.glare:ClearAllPoints(); s.glare:SetPoint("CENTER", s.fr, "CENTER", tx * 0.5 * W, ty * 0.5 * st.H); s.glare:SetAlpha(0.2 * h); s.glare:Show()
    else s.glare:Hide() end
  end
end
-- standing still: the light rests on the upper right, off the character's middle
local function still(w, st)
  st.flow = st.phase
  place(w, st, (st.phase - 0.5) * 1.2, 0.2, 0.27, 0.8, 0)
end
local function step(w, st, t, dt)
  local age = t - st.t0
  -- the card's own slow drift, or the mouse
  local gx, gy, hold = sin(age * 0.42 + st.phase * 6.28), 0.6 * cos(age * 0.31 + st.phase * 6.28), 0
  if st.big and w.IsMouseOver and w:IsMouseOver() and GetCursorPosition then
    local cx, cy = GetCursorPosition()
    local es = w:GetEffectiveScale()
    local l, b, wd, ht = w:GetRect()
    if type(cx) == "number" and type(l) == "number" and type(es) == "number" and es > 0 and wd > 0 and ht > 0 then
      gx, gy, hold = max(-1, min(1, (cx / es - l) / wd * 2 - 1)), max(-1, min(1, (cy / es - b) / ht * 2 - 1)), 1
    end
  end
  local e = min(1, dt * 7)   -- (it leans over to where it's going, never jumps)
  st.tx, st.ty, st.h = st.tx + (gx - st.tx) * e, st.ty + (gy - st.ty) * e, st.h + (hold - st.h) * min(1, dt * 5)
  st.flow = (st.flow + dt * 0.045) % 1000
  -- the glint: across in SWEEP seconds, then a rest
  local c = ((age + st.lag) % CYCLE) / SWEEP
  local lx, lk = -0.95, 0
  if c < 1 then local q = c * c * (3 - 2 * c); lx, lk = -0.85 + 1.7 * q, min(1, 6 * min(c, 1 - c)) end
  local h = st.h
  place(w, st, st.tx, st.ty, lx + (st.tx * 0.5 - lx) * h, lk + (1 - lk) * h, h)
end

-- one ticker for every pattern that moves (30 times a second)
local tick, acc = CreateFrame("Frame"), 0
local function onTick(_, dt)
  if not next(live) then return end
  acc = acc + (dt or 0)
  if acc < 1 / 30 then return end
  local d = min(acc, 0.1); acc = 0
  local t = now()
  for w, st in pairs(live) do
    if not st.set then live[w] = nil
    elseif w:IsVisible() then step(w, st, t, d) end
  end
end
tick:SetScript("OnUpdate", RG.PerfWrap and RG.PerfWrap("arcadeFoils", onTick) or onTick)

-- a small card stands still until you point at it
local function enter(w)
  local st = rawget(w, "foil2")
  if st and st.set and not live[w] and not calm() then st.t0, st.lag, st.tx, st.ty = now(), 0, (st.phase - 0.5) * 1.2, 0.2; live[w] = st end
end
local function leave(w)
  local st = rawget(w, "foil2")
  if st and st.set and live[w] and (w.cw or 0) < MOVE_W then live[w] = nil; still(w, st) end
end

-- ---------------------------------------------------------------------------
-- Putting a pattern on a card, and taking it off
-- ---------------------------------------------------------------------------
local function off(w)
  live[w] = nil
  local st = rawget(w, "foil2")
  if not (st and st.set) then return end
  local s = st.set
  for i = 1, #s do s[i]:Hide() end
  s.glare:Hide()
  if s.own then s.fr:Hide() end
  if st.rim then st.rim[1]:Hide(); st.rim[2]:Hide() end
  st.set, st.rimOn = nil, nil
end

local function wear(w, card, finish, kind)
  local st = rawget(w, "foil2")
  if not st then
    st = { sets = {}, phase = w.phase or math.random(), tx = 0, ty = 0, h = 0, flow = math.random(), t0 = now() }
    st.lag = st.phase * CYCLE
    rawset(w, "foil2", st)
    if w.HookScript then pcall(w.HookScript, w, "OnEnter", enter); pcall(w.HookScript, w, "OnLeave", leave) end
  end
  local u, cw = w.u or 1, w.cw or 136
  local painted = card.mythic and true or false
  local full = not painted and finish == 4
  local scn = rawget(w, "scn")
  local drawn = scn and scn.sky:IsShown()                          -- (drawn scenery fills the window from the back)
  local model = rawget(w, "model"); model = model and model:IsShown()
  local scene = RG.ArcadeWinterVeilFull and RG.ArcadeWinterVeilFull(card, finish)   -- (a painting: its figure is part of the picture)
  local where = painted and "film" or ((card.kind == 3 or drawn or scene) and "over" or "under")
  local open = where ~= "under" and not (drawn and model)          -- (nothing stands in front: sky and edges only)
  local s = setOf(w, st, kind, where)
  st.set = s
  if s.own then s.fr:Show(); RG.ArcadeLayer(w, s.fr, 3) end
  local W, H = 232 * u, 182 * u
  if full then W, H = 248 * u, 350 * u elseif painted then W, H = cw, cw * 358 / 256 end
  st.W, st.H, st.big = W, H, cw >= BIG_W
  st.k = scene and 0.5 or open and (kind == "runes" and 1 or 0.75) or 1
  -- a square sheet over the window (bigger on a small card, so its runes and lines can still be read); on a tall picture
  -- it hangs from the top, where the foil is
  local size = (full or painted) and W * 1.25 or W * (cw < 120 and 1.7 or 1.18)
  st.cy = (full or painted) and (H - W * 1.1) / 2 or 0
  if s.V then
    s.V:SetTexture(F .. MASKFILE[painted and "fulledge" or full and (open and "fulledge" or "full") or open and "edge" or kind == "leaf" and "leaf" or "all"], CLAMP, CLAMP)
  end
  if s.A then s.A:SetSize(size, size) end
  if s.B then s.B:SetSize(size, size) end
  if s.E then s.E:SetSize(size, size) end
  if s.L then s.L:SetSize(W * 1.75, max(W * 1.75, H * 1.25)) end
  local ratio = min(1, H / W)
  local frost = kind == "leaf" and RG.ArcadeIsFrost and RG.ArcadeIsFrost(card, finish)
  for i = 1, #s do
    local t = s[i]
    t.ratio = ratio
    t:SetAlpha(t.a * st.k)
    if kind == "leaf" then
      -- (the halo stays round: the sheet is cut to the window's shape, never squeezed)
      t:SetTexCoord(0.02, 0.98, 0.40 - 0.40 * 0.96 * ratio, 0.40 + 0.56 * 0.96 * ratio)
      if t.SetDesaturated then t:SetDesaturated(frost and true or false) end
      if frost then t:SetVertexColor(ICE[1], ICE[2], ICE[3]) else t:SetVertexColor(1, 1, 1) end
    end
    t:SetShown(not t.off)
  end
  s.glare:SetSize(W * 0.9, W * 0.9); s.glare:Hide()
  local gc = kind == "leaf" and not frost
  s.glare:SetVertexColor(gc and 1 or 0.9, gc and 0.86 or 0.95, gc and 0.55 or 1)
  -- the frame's metal
  if (kind == "silver" or kind == "leaf") and not full and w.frameTex:IsShown() then
    local r = rimOf(w, st)
    if r.L then
      r.L:SetSize(cw * 1.9, cw * 2.3)
      r[1]:SetTexture(w.frameTex:GetTexture()); r[2]:SetTexture(w.edge:GetTexture())
      local g = kind == "leaf" and not frost
      for i = 1, 2 do r[i]:SetVertexColor(1, g and 0.9 or 1, g and 0.62 or 1); r[i]:Show() end
      st.rimOn = kind == "leaf" and 0.6 or 1
    end
  end
  still(w, st)
  if cw >= MOVE_W and not calm() then st.t0 = now(); live[w] = st end
end

-- the old foil went over the whole card, picture and character alike: a sweep, a still sheen, turning rays and twinkles.
-- The patterns take their place (a Mythic keeps its twinkles)
local function quiet(w, card, finish)
  local fx = rawget(w, "fxset")
  if not fx then return end
  local q = rawget(w, "foilFx"); if not q then q = {}; rawset(w, "foilFx", q) end
  local myth = card.tier == 7
  q.aura, q.rune, q.finish, q.prism, q.sheen = fx.aura or 0, fx.rune, fx.finish, fx.prism, nil
  q.foil, q.spin, q.rays, q.sparks = 0, false, false, myth and fx.sparks or false
  w.fxset = q
  w.sheen:Hide(); w.rays:Hide(); w.foil:Hide()
  if not q.sparks then for _, sp in ipairs(w.sparks) do sp:Hide() end end
  if not myth then w.rune:Hide() end
  local g = rawget(w, "gild"); if g and g.flecks then g.flecks:SetAlpha(0.35) end   -- (the flecks lie over the words: a hint of them is enough now)
  local wv = rawget(w, "wv"); if wv and wv.sweep then wv.sweep:Hide() end   -- (a Winter Veil Holo: its stripes stay, the runes are its shine)
end

local function dress(w, card, finish)
  off(w)
  if not (card and finish) then return end
  local kind = kindOf(card, finish)
  if finish >= 2 or kind then quiet(w, card, finish) end
  if kind then wear(w, card, finish, kind) end
end
RG.ArcadeCardHooks = RG.ArcadeCardHooks or {}
table.insert(RG.ArcadeCardHooks, dress)
-- (a painted Mythic has a hook of its own: ArcadePrismatic.lua)
local orig = RG.ArcadeMythicCardHook
function RG.ArcadeMythicCardHook(w, card, finish)
  if orig then pcall(orig, w, card, finish) end
  if not (card and card.mythic) then return end
  -- (its turning edge, which ArcadePrismatic.lua takes for its own film and puts away; and that film itself, which
  -- lies over the words: the crystal is a Prismatic's foil now)
  local edge, film = rawget(w, "prism"), rawget(w, "prismFilm")
  if edge and edge.SetRotation then edge:Show() end
  if film then film:Hide() end
  dress(w, card, finish)
end
-- a card turning over in a pack catches the light as it lands: its first glint starts with the turn, on any size of card
RG.ArcadeRevealHooks = RG.ArcadeRevealHooks or {}
table.insert(RG.ArcadeRevealHooks, function(w)
  local st = rawget(w, "foil2")
  if not (st and st.set) or calm() then return end
  enter(w); st.t0, st.lag = now(), 0
  if (w.cw or 0) < MOVE_W and C_Timer and C_Timer.After then
    C_Timer.After(SWEEP + 0.1, function() if not (w.IsMouseOver and w:IsMouseOver()) then leave(w) end end)
  end
end)
RG.ArcadeFoilStep, RG.ArcadeFoilDress = step, dress   -- (tools/harness/checks/card_foils.lua)
