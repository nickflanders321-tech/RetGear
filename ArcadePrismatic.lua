-- Waypath+ Arena: the Prismatic print. A Mythic card that comes in the print a Mythic never had before: the foil.
--   * It is the fifth print (the slot a Gilded card uses), which no Mythic can be, so every place that already holds five
--     prints (the collection, grading, trading, the album) holds a Prismatic Mythic with no change; only its name, its sell
--     price and its look are new, and they live here.
--   * The look is three textures laid over the card, all in the game's ADD blend: a rainbow sheet whose window slides as
--     the card tilts (the mouse over it; at rest it drifts), a soft glare streak that slides the other way, and a sheet
--     of stars that brighten with the tilt and twinkle. tools/arcade/foil/foil_proto.py shows the same maths in Python.
--   * Where it comes from: the Guild Reserve's Mythics (ArcadeReserve.lua rolls it), and the chase meter.
-- Media/Arcade/PrismRainbow.tga, PrismGlare.tga, PrismSparkle.tga: tools/arcade/foil/make_textures.py
local _, RG = ...

local MEDIA = "Interface\\AddOns\\Waypath\\Media\\Arcade\\"
local CARD_V = 358 / 512
RG.ARCADE_PRISM_SELL = 50   -- the print's sell price, against 15 for a Full art and 40 for Gilded

-- is this card, in this print, a Prismatic?
function RG.ArcadeIsPrismatic(c, f)
  return f == 5 and c ~= nil and c.tier == 7 and c.mythic ~= nil and not c.mythic.camp and not c.mythic.one and true or false
end
-- the print's name on this card ("Gilded" for any card but a Mythic)
function RG.ArcadeFinishName(c, f, fallback)
  if RG.ArcadeIsPrismatic(c, f) then return "Prismatic" end
  return fallback
end
-- what a copy of this print sells for outside a slab (a Prismatic's 50 instead of Gilded's 40)
function RG.ArcadeFinishValue(c, f, fallback)
  if RG.ArcadeIsPrismatic(c, f) then return RG.ARCADE_PRISM_SELL end
  return fallback
end

-- ---------------------------------------------------------------------------
-- The foil on a card widget
-- ---------------------------------------------------------------------------
local live = setmetatable({}, { __mode = "k" })   -- card widgets showing a Prismatic now
local function foilOf(w)
  local f = rawget(w, "prismFilm")
  if f then return f end
  f = CreateFrame("Frame", nil, w); f:SetAllPoints(w)
  if RG.ArcadeLayer then RG.ArcadeLayer(w, f, 4) end
  f.rb = f:CreateTexture(nil, "OVERLAY", nil, 1); f.rb:SetTexture(MEDIA .. "PrismRainbow"); f.rb:SetBlendMode("ADD"); f.rb:SetAllPoints(f)
  f.gl = f:CreateTexture(nil, "OVERLAY", nil, 2); f.gl:SetTexture(MEDIA .. "PrismGlare"); f.gl:SetBlendMode("ADD"); f.gl:SetAllPoints(f)
  f.sp = f:CreateTexture(nil, "OVERLAY", nil, 3); f.sp:SetTexture(MEDIA .. "PrismSparkle"); f.sp:SetBlendMode("ADD"); f.sp:SetAllPoints(f)
  f.sp:SetTexCoord(0, 1, 0, CARD_V)
  -- the card's rounded shape, where the client has masks (the same mask the Mythic's own art uses)
  if f.CreateMaskTexture then
    pcall(function()
      local mk = f:CreateMaskTexture()
      mk:SetPoint("TOPLEFT", w, "TOPLEFT", 0, 0); mk:SetSize(w.cw or 256, (w.ch or 358) / CARD_V)
      mk:SetTexture(MEDIA .. "CardMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
      f.rb:AddMaskTexture(mk); f.gl:AddMaskTexture(mk); f.sp:AddMaskTexture(mk)
    end)
  end
  f.phase = math.random() * 6.28
  rawset(w, "prismFilm", f)
  return f
end

-- tilt, -1 (turned left) to 1 (turned right), and up to down: the mouse over the card, or a slow drift when it is not there
local function tiltOf(w, f, t)
  if w.IsMouseOver and w:IsMouseOver() and GetCursorPosition and w.GetRect then
    local cx, cy = GetCursorPosition()
    local s = (w.GetEffectiveScale and w:GetEffectiveScale()) or 1
    local l, b, wd, ht = w:GetRect()
    if type(l) == "number" and wd and wd > 0 and ht and ht > 0 and s > 0 then
      local tx = ((cx / s - l) / wd) * 2 - 1
      local ty = ((cy / s - b) / ht) * 2 - 1
      return math.max(-1, math.min(1, tx)), math.max(-1, math.min(1, ty)), true
    end
  end
  return math.sin(t * 0.55 + f.phase), math.cos(t * 0.37 + f.phase) * 0.6, false
end

local function setLook(w, f, t)
  local tx, ty, hover = tiltOf(w, f, t)
  local u0 = 0.25 + tx * 0.215
  local v0 = 0.325 + ty * 0.2
  f.rb:SetTexCoord(u0, u0 + 0.5, v0, v0 + 0.35)
  f.rb:SetAlpha(hover and 0.3 or 0.22)
  local g0 = 0.25 - tx * 0.22
  f.gl:SetTexCoord(g0, g0 + 0.5, 0, 1)
  f.gl:SetAlpha(hover and 0.5 or 0.4)
  local tw = 0.85 + 0.15 * math.sin(t * 3.1 + f.phase)
  f.sp:SetAlpha(math.min(1, (0.35 + 0.65 * math.abs(tx)) * tw))
end

-- one ticker for every Prismatic on screen (about 30 times a second)
local tick, acc = CreateFrame("Frame"), 0
tick:SetScript("OnUpdate", function(_, dt)
  acc = acc + dt
  if acc < 1 / 30 then return end
  acc = 0
  local t = GetTime and GetTime() or 0
  for w in pairs(live) do
    local f = rawget(w, "prismFilm")
    if f and w:IsVisible() then pcall(setLook, w, f, t) end
  end
end)

local function show(w, on)
  local f = rawget(w, "prismFilm")
  if on then
    f = foilOf(w); f:Show(); live[w] = true; setLook(w, f, GetTime and GetTime() or 0)
  elseif f then
    f:Hide(); live[w] = nil
  end
end

-- after every Mythic paint: the foil if this is a Prismatic, none if not
local orig = RG.ArcadeMythicCardHook
function RG.ArcadeMythicCardHook(w, card, finish)
  if orig then pcall(orig, w, card, finish) end
  show(w, card ~= nil and RG.ArcadeIsPrismatic(card, finish))
  if RG.ArcadeStamp then pcall(RG.ArcadeStamp, w, card, finish) end   -- (Legacy pips, a Misprint ribbon: ArcadeLegacy.lua)
end
-- and a widget painted as anything but a Mythic (or emptied) loses it
RG.ArcadeCardHooks = RG.ArcadeCardHooks or {}
table.insert(RG.ArcadeCardHooks, function(w, card)
  if not (card and card.mythic) then show(w, false) end
end)

-- ---------------------------------------------------------------------------
-- The reveal: a Prismatic's flip is longer, its back shimmers through the spectrum as it turns, and when it lands a glare
-- sweeps across the face and a rainbow ring blooms behind it (RG.ArcadeRevealHooks, called as the card turns over)
-- ---------------------------------------------------------------------------
local function hue(h)   -- 0..1 around the spectrum, to r, g, b
  h = (h % 1) * 6
  local i, f = math.floor(h), h - math.floor(h)
  local q = 1 - f
  if i == 0 then return 1, f, 0 elseif i == 1 then return q, 1, 0 elseif i == 2 then return 0, 1, f
  elseif i == 3 then return 0, q, 1 elseif i == 4 then return f, 0, 1 else return 1, 0, q end
end
RG.ArcadeHue = hue

local SWEEP = 1.1
local function moment(card, g)
  if not (g and RG.ArcadeIsPrismatic(g.card, g.finish)) then return end
  local m = rawget(card, "pmoment")
  if not m then
    m = CreateFrame("Frame", nil, card)
    m:SetAllPoints(card); m:SetFrameLevel((card.GetFrameLevel and card:GetFrameLevel() or 1) + 20)
    m.gl = m:CreateTexture(nil, "OVERLAY"); m.gl:SetTexture(MEDIA .. "PrismGlare"); m.gl:SetBlendMode("ADD"); m.gl:SetAllPoints(m)
    m.ring = m:CreateTexture(nil, "BACKGROUND"); m.ring:SetTexture(MEDIA .. "Glow"); m.ring:SetBlendMode("ADD")
    m.ring:SetPoint("CENTER", m, "CENTER", 0, 0); m.ring:SetSize((card.cw or 136) * 2.4, (card.cw or 136) * 2.4)
    rawset(card, "pmoment", m)
  end
  local t0 = 0
  m:Show()
  m:SetScript("OnUpdate", function(self, dt)
    t0 = t0 + dt
    local k = t0 / SWEEP
    if k >= 1 then self:SetScript("OnUpdate", nil); self:Hide(); return end
    -- the glare slides left to right across the face
    local u = -0.5 + k * 1.5
    self.gl:SetTexCoord(u, u + 0.5, 0, 1)
    self.gl:SetAlpha(math.sin(k * math.pi))
    local r, gg, b = hue(k * 1.3)
    self.ring:SetVertexColor(r, gg, b, 1)
    self.ring:SetAlpha(0.8 * (1 - k) ^ 1.5)
  end)
end
RG.ArcadePrismaticMoment = moment
RG.ArcadeRevealHooks = RG.ArcadeRevealHooks or {}
table.insert(RG.ArcadeRevealHooks, moment)

-- ---------------------------------------------------------------------------
-- The reveal's meter and a loaded pack's shimmer. RG.ArcadeRevealMeter("setup", reveal, meta) when the pack screen opens;
-- ("done", reveal) when the last card has turned: the bar climbs from where it was to where it is (or fills, flashes and
-- empties when the meter paid out). A pack the meter pays out in shimmers with the rainbow until it is torn.
-- ---------------------------------------------------------------------------
local function meterOf(r)
  local m = rawget(r, "pmeter")
  if m then return m end
  local u = RG.ArcadeUI
  m = CreateFrame("Frame", nil, r)
  m:SetSize(300, 26); m:SetPoint("BOTTOM", r, "BOTTOM", 0, 56); m:SetFrameLevel((r.GetFrameLevel and r:GetFrameLevel() or 1) + 8)
  m.bg = m:CreateTexture(nil, "BACKGROUND"); m.bg:SetColorTexture(0.12, 0.1, 0.16, 0.9); m.bg:SetPoint("BOTTOMLEFT", 0, 0); m.bg:SetSize(300, 7)
  m.fill = m:CreateTexture(nil, "ARTWORK"); m.fill:SetColorTexture(0.75, 0.62, 1, 1); m.fill:SetPoint("BOTTOMLEFT", 0, 0); m.fill:SetSize(1, 7)
  m.glow = m:CreateTexture(nil, "OVERLAY"); m.glow:SetColorTexture(1, 1, 1, 1); m.glow:SetPoint("BOTTOMLEFT", 0, 0); m.glow:SetSize(300, 7); m.glow:SetAlpha(0)
  m.t = (u and u.fs) and u.fs(m, "head", 10.5) or m:CreateFontString(nil, "OVERLAY")
  m.t:SetPoint("BOTTOM", m, "BOTTOM", 0, 10); m.t:SetTextColor(0.8, 0.72, 1)
  m.t:SetWidth(300); m.t:SetJustifyH("CENTER"); if m.t.SetWordWrap then m.t:SetWordWrap(false) end   -- (one line, never over the bar)
  m.sh = r.seal and r.seal:CreateTexture(nil, "ARTWORK", nil, 3)
  if m.sh then m.sh:SetTexture(MEDIA .. "PrismRainbow"); m.sh:SetBlendMode("ADD"); m.sh:SetAllPoints(r.seal); m.sh:Hide() end
  rawset(r, "pmeter", m)
  return m
end

local function paintBar(m, pts, cap, flash)
  m.fill:SetWidth(math.max(1, 300 * math.min(1, pts / cap)))
  m.t:SetText((flash and "PRISMATIC METER  ·  FULL" or ("PRISMATIC METER  ·  " .. pts .. " / " .. cap)))
end

function RG.ArcadeRevealMeter(what, r, meta)
  if not (r and CreateFrame) then return end
  local cap = RG.ARCADE_CHASE_CAP or 240
  if what == "setup" then
    local m = meterOf(r)
    local show = meta and meta.chaseBefore and not meta.gift and not meta.many
    m.meta = show and meta or nil
    if not show then m:Hide(); if m.sh then m.sh:Hide() end; m:SetScript("OnUpdate", nil); return end
    local before = meta.chaseFired and cap or meta.chaseBefore
    paintBar(m, before, cap, meta.chaseFired)
    m.glow:SetAlpha(0); m:Show()
    -- a loaded pack shimmers until it is torn
    if m.sh and meta.chaseFired then
      m.sh:Show()
      local t0 = 0
      m:SetScript("OnUpdate", function(self, dt)
        t0 = t0 + dt
        if r.phase ~= "seal" then self.sh:Hide(); self:SetScript("OnUpdate", nil); return end
        local u = (t0 * 0.18) % 1
        self.sh:SetTexCoord(u * 0.5, u * 0.5 + 0.5, 0.2 + 0.1 * math.sin(t0), 0.7 + 0.1 * math.sin(t0))
        self.sh:SetAlpha(0.2 + 0.09 * math.sin(t0 * 3))
      end)
    else m:SetScript("OnUpdate", nil) end
  elseif what == "done" then
    local m = rawget(r, "pmeter")
    local meta0 = m and m.meta
    if not (m and meta0) then return end
    m.meta = nil
    local from = meta0.chaseFired and cap or meta0.chaseBefore
    local to = meta0.chaseFired and 0 or meta0.chaseAfter
    local t0 = 0
    local DUR = 0.9
    m:SetScript("OnUpdate", function(self, dt)
      t0 = t0 + dt
      local k = math.min(1, t0 / DUR)
      local e = 1 - (1 - k) ^ 3
      if meta0.chaseFired then
        -- full: a flash, then it empties
        if t0 < 0.5 then paintBar(self, cap, cap, true); self.glow:SetAlpha(0.8 * (1 - t0 / 0.5))
        else local k2 = math.min(1, (t0 - 0.5) / 0.8); paintBar(self, math.floor(cap * (1 - k2) + 0.5), cap); self.glow:SetAlpha(0) end
        if t0 >= 1.3 then self:SetScript("OnUpdate", nil) end
      else
        local v = math.floor(from + (to - from) * e + 0.5)
        paintBar(self, v, cap)
        self.glow:SetAlpha(to > from and 0.5 * (1 - k) or 0)
        if k >= 1 then self:SetScript("OnUpdate", nil) end
      end
    end)
  end
end
