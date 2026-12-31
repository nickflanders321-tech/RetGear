-- Waypath+ cards: how the rarest two finds of the gallery (ArcadeGallery.lua) turn over in the pack screen.
--   A secret rare: the table goes dark around its back, the back cracks with light, and as it turns: "This card is in no list".
--   An alternate painting: the card turns over as the one you know, and that painting burns away to the other one.
-- Arcade.lua asks RG.ArcadeSpecialTurn how long to hold a back before it turns, and calls the seal and reveal hooks.
-- Calm reveals (/wp cards calm) skip both: the card turns over as any other.
local _, RG = ...
local MEDIA = "Interface\\AddOns\\Waypath\\Media\\Arcade\\"
local WAIT, STAY, FADE = 1.9, 2.4, 0.7      -- a secret: seconds in the dark before it turns, and after; then the light comes back
local HOLD, BURN = 1.0, 1.35                -- an alternate: seconds the known painting is seen, and the fire's way up the card
RG.ARCADE_REVEAL_TIMES = { WAIT, STAY, FADE, HOLD, BURN }
local function calm() local u = RG.ArcadeUI; local a = u and u.store and u.store(); return a and a.calm and true or false end
local function lv(f) local l = f.GetFrameLevel and f:GetFrameLevel(); return type(l) == "number" and l or 1 end
local function altBase(c) local u, k = RG.ArcadeUI, c and RG.ARCADE_ALT_OF and RG.ARCADE_ALT_OF[c.key or ""]; return k and u and u.byKey[k] or nil end
local function add(parent, name, layer, sub)
  local t = parent:CreateTexture(nil, layer, nil, sub or 0); t:SetTexture(MEDIA .. name); t:SetBlendMode("ADD"); return t
end

-- ---------------------------------------------------------------------------
-- A secret rare
-- ---------------------------------------------------------------------------
local dark                  -- the dark over the table, with what is drawn on it
local function darkOf(reveal)
  if dark then return dark end
  dark = CreateFrame("Frame", nil, reveal); dark:SetAllPoints(reveal); dark:Hide()
  dark.t = dark:CreateTexture(nil, "BACKGROUND"); dark.t:SetPoint("TOPLEFT", 4, -4); dark.t:SetPoint("BOTTOMRIGHT", -4, 4); dark.t:SetColorTexture(0.01, 0.005, 0.02, 1)
  dark.rays = add(dark, "Rays", "ARTWORK"); dark.rays:SetVertexColor(0.75, 0.6, 1)
  dark.glow = add(dark, "Glow", "ARTWORK", 1); dark.glow:SetVertexColor(0.85, 0.72, 1)
  dark.over = CreateFrame("Frame", nil, dark); dark.over:SetAllPoints(dark)
  dark.say = RG.ArcadeUI.fs(dark.over, "title", 20, "OVERLAY", "OUTLINE"); dark.say:SetTextColor(0.93, 0.87, 1); dark.say:SetText("This card is in no list")
  return dark
end
local function cracksOf(cover)
  local f = rawget(cover, "secretCracks")
  if not f then
    f = CreateFrame("Frame", nil, cover); f:SetAllPoints(cover); cover.secretCracks = f
    f.seep = add(f, "Glow", "ARTWORK"); f.seep:SetPoint("CENTER"); f.seep:SetVertexColor(0.8, 0.65, 1)
    for i = 1, 3 do local c = add(f, "PackCracks", "ARTWORK", i); c:SetAllPoints(f); c:SetTexCoord((i - 1) * 0.25, i * 0.25, 0, 0.75); c:SetVertexColor(0.93, 0.85, 1); f[i] = c end
  end
  f:SetFrameLevel(lv(cover) + 3); return f
end
local function lightsOn()   -- the table as it was
  if not (dark and rawget(dark, "card")) then return end
  local card = dark.card
  if dark.level then card:SetFrameLevel(dark.level) end
  local f = rawget(card.cover or {}, "secretCracks"); if f then f:Hide() end
  dark:SetScript("OnUpdate", nil); dark.card, dark.level, dark.turned = nil, nil, nil; dark:Hide()
end
-- how long this card's back waits before it turns (0: it turns at once)
function RG.ArcadeSpecialTurn(card, g, reveal)
  if not (g and g.card and g.card.secret) or calm() or not card.cover then return 0 end
  lightsOn()                -- (two in one opening: the second takes the dark over)
  local d, f = darkOf(reveal), cracksOf(card.cover)
  local w = (card.cw or 136) * (card.GetScale and card:GetScale() or 1)
  d.card, d.turned, d.at, d.level = card, nil, 0, rawget(card, "spotLevel") or lv(card)
  d:SetFrameLevel(lv(reveal) + 17); d.over:SetFrameLevel(lv(reveal) + 60)
  for _, t in ipairs({ d.rays, d.glow }) do t:ClearAllPoints(); t:SetPoint("CENTER", card, "CENTER", 0, 0); t:SetAlpha(0) end
  d.rays:SetSize(w * 3.6, w * 3.6); d.glow:SetSize(w * 2.6, w * 3.2)
  d.say:ClearAllPoints(); d.say:SetPoint("TOP", card, "BOTTOM", 0, -16); d.say:SetAlpha(0)
  d.t:SetAlpha(0); f.seep:SetSize((card.cw or 136) * 1.1, (card.ch or 190) * 1.1); f.seep:SetAlpha(0)
  for i = 1, 3 do f[i]:SetAlpha(0) end
  f:Show(); d:Show()
  RG.ArcadeFx("rumble")
  local cracked = 0
  d:SetScript("OnUpdate", function(self, dt)
    self.at = self.at + dt
    local t = self.at
    -- (the card stays above the dark, whatever else moves it: the spotlight of a pack's last card lets go of it early)
    if lv(card) ~= lv(reveal) + 19 then card:SetFrameLevel(lv(reveal) + 19) end
    if not self.turned then
      self.t:SetAlpha(0.93 * math.min(1, t / 0.6))
      for i = 1, 3 do
        local k = math.max(0, math.min(1, (t - 0.45 * i) / 0.22))
        if k > 0 and cracked < i then cracked = i; RG.ArcadeFx("crack"); self.jolt = 1 end
        f[i]:SetAlpha(k * (0.8 + 0.2 * math.sin(t * 23 + i)))
      end
      self.jolt = math.max(0, (self.jolt or 0) - dt * 4)
      if t < WAIT then card.cover:ClearAllPoints(); card.cover:SetPoint("CENTER", math.sin(t * 90) * 3 * self.jolt, math.cos(t * 71) * 2 * self.jolt) end
      f.seep:SetAlpha(0.5 * math.min(1, math.max(0, t - 0.5) / WAIT))
      self.glow:SetAlpha(0.35 * math.min(1, math.max(0, t - 0.5) / WAIT))
      if t > WAIT + 6 then lightsOn() end      -- (never turned: the light comes back whatever happens)
      return
    end
    local s = t - self.turned
    local k = s < STAY and 1 or math.max(0, 1 - (s - STAY) / FADE)
    self.t:SetAlpha(0.93 * k)
    self.rays:SetAlpha(0.6 * k * math.min(1, s / 0.3)); if self.rays.SetRotation then self.rays:SetRotation(t * 0.12) end
    self.glow:SetAlpha(k * (0.4 + 0.5 * math.max(0, 1 - s / 0.8)))
    self.say:SetAlpha(k * math.min(1, math.max(0, s - 0.15) / 0.5))
    if k <= 0 then lightsOn() end
  end)
  return WAIT
end

-- ---------------------------------------------------------------------------
-- An alternate painting
-- ---------------------------------------------------------------------------
local fires = setmetatable({}, { __mode = "k" })
-- the known painting, on a sheet over the card that is cut shorter and shorter from below, with the fire along the cut
local function fireOf(card)
  local f = fires[card]
  if f then return f end
  local u = RG.ArcadeUI
  f = CreateFrame("Frame", nil, card); f:SetAllPoints(card); f:Hide(); fires[card] = f
  f.clip = CreateFrame("Frame", nil, f); f.clip:SetPoint("TOPLEFT", card, "TOPLEFT", -16, 22); f.clip:SetPoint("TOPRIGHT", card, "TOPRIGHT", 16, 22)
  if f.clip.SetClipsChildren then f.clip:SetClipsChildren(true) end
  f.old = u.makeCard(f.clip, card.cw or 136); f.old:ClearAllPoints(); f.old:SetPoint("TOPLEFT", card, "TOPLEFT", 0, 0); f.old.noTip = true; f.old:EnableMouse(false)
  f.top = CreateFrame("Frame", nil, f); f.top:SetAllPoints(card)
  f.edge = f.top:CreateTexture(nil, "ARTWORK"); f.edge:SetTexture(MEDIA .. "GalleryBurn")
  f.heat = add(f.top, "Glow", "ARTWORK", -1); f.heat:SetVertexColor(1, 0.45, 0.12)
  f.bits = {}
  for i = 1, 16 do local s = add(f.top, "Spark", "OVERLAY"); s:SetVertexColor(1, 0.65, 0.25); s:Hide(); f.bits[i] = { t = s, life = 0 } end
  return f
end
local function fireOut(card)
  local f = fires[card]
  if f then f:SetScript("OnUpdate", nil); f:Hide() end
end
local function burn(card, g, reveal)
  local base, print1 = card.altFrom, g.upgraded or g.finish
  card.altFrom = nil
  local u, f = RG.ArcadeUI, fireOf(card)
  local h, w = card.ch or 190, card.cw or 136
  f:SetFrameLevel(lv(card) + 30); f.clip:SetFrameLevel(lv(card) + 31); f.old:SetFrameLevel(lv(card) + 32); f.top:SetFrameLevel(lv(card) + 60)
  f.clip:SetHeight(h + 44); f.edge:Hide(); f.heat:Hide()
  for _, b in ipairs(f.bits) do b.life = 0; b.t:Hide() end
  local t, lit, spent = 0, false, 0
  f:Show(); f.old:Hide()
  f:SetScript("OnUpdate", function(self, dt)
    t = t + dt
    if t < HOLD then return end
    if not lit then
      lit = true
      u.paint(self.old, base, print1, 1); self.old:Show()
      u.paint(card, g.card, print1, 1)          -- (under the sheet, already the other painting)
      self.edge:Show(); self.heat:Show(); RG.ArcadeFx("crackle")
    end
    local p = math.min(1, (t - HOLD) / BURN)
    local y = -h + (h + 12) * (p * p * (3 - 2 * p))      -- where the fire is, from the card's top
    self.clip:SetHeight(math.max(1, 22 - y))
    if y > -1 then self.old:Hide() end
    local a = math.min(1, p * 8, (1 - p) * 8)
    local x = (t * 0.35) % 0.5
    self.edge:SetTexCoord(x, x + 0.5, 0, 1); self.edge:ClearAllPoints(); self.edge:SetPoint("CENTER", card, "TOPLEFT", w / 2, y); self.edge:SetSize(w + 28, w * 0.34); self.edge:SetAlpha(a)
    self.heat:ClearAllPoints(); self.heat:SetPoint("CENTER", card, "TOPLEFT", w / 2, y); self.heat:SetSize(w * 1.5, w * 0.75); self.heat:SetAlpha(a * (0.6 + 0.15 * math.sin(t * 31)))
    spent = spent + dt
    for _, b in ipairs(self.bits) do
      if b.life <= 0 and p < 1 and spent > 0.03 then
        spent = 0; b.life, b.x, b.y, b.vx, b.vy, b.z = 0.5 + math.random() * 0.5, math.random() * w, y, (math.random() - 0.5) * 40, 40 + math.random() * 70, 6 + math.random() * 10; b.t:SetSize(b.z, b.z); b.t:Show()
      end
      if b.life > 0 then
        b.life = b.life - dt; b.x, b.y = b.x + b.vx * dt, b.y + b.vy * dt
        b.t:ClearAllPoints(); b.t:SetPoint("CENTER", card, "TOPLEFT", b.x, b.y); b.t:SetAlpha(math.max(0, math.min(1, b.life * 2)))
        if b.life <= 0 then b.t:Hide() end
      end
    end
    if p >= 1 and t > HOLD + BURN + 1 then
      fireOut(card)
      if g.upgraded and RG.ArcadeUpgradeMoment then RG.ArcadeUpgradeMoment(card, g, reveal) end   -- (a print that climbs does so after the fire)
    end
  end)
end

-- ---------------------------------------------------------------------------
RG.ArcadeSealHooks = RG.ArcadeSealHooks or {}
table.insert(RG.ArcadeSealHooks, function(event, reveal)
  if event ~= "setup" then return end
  lightsOn()
  for i, card in ipairs(reveal.cards or {}) do
    fireOut(card); card.altFrom = nil
    local f = rawget(card.cover or {}, "secretCracks"); if f then f:Hide() end
    local g = reveal.got and reveal.got[i]
    local base = g and not calm() and altBase(g.card)
    if base then           -- face down it is still the card you know, so a peek under its corner gives nothing away
      RG.ArcadeFaceShow(card); RG.ArcadeUI.paint(card, base, g.upgraded or g.finish, 1); RG.ArcadeFaceHide(card)
      card:Hide(); card.altFrom = base
    end
  end
end)
RG.ArcadeRevealHooks = RG.ArcadeRevealHooks or {}
table.insert(RG.ArcadeRevealHooks, function(card, g, reveal)
  if dark and rawget(dark, "card") == card then dark.turned = dark.at; RG.ArcadeFx("upgrade") end
  if rawget(card, "altFrom") then burn(card, g, reveal) end
end)
