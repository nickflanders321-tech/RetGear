-- Waypath+ cards: opening a pack, and a print that climbs as it turns (1.45, rebuilt in 1.109).
-- Every pack wears its own front (ArcadePackArt.lua: its boss, its place, a frame of its own materials) and tears along
-- the line under its top strip. A dungeon's or raid's frame bursts apart in its own pieces, its boss a dark shape in the
-- light for a moment, and the cards come out of it. A raid pack is chained shut first: each click heats the lock, the
-- third snaps it. A holiday pack is tied with a ribbon: each click loosens the bow, the third unwraps it.
-- Arcade.lua calls RG.ArcadeSealHooks ("setup", "pick", "tick", "open") and RG.ArcadeUpgradeMoment when an upgraded card
-- turns over.
local _, RG = ...
local MEDIA = "Interface\\AddOns\\Waypath\\Media\\Arcade\\"
local PW, PH = 214, 321        -- a pack on the opening screen (its front is a 256 x 384 cell)
local TEAR = 62 / 384          -- where its strip tears off, from the top
local function calm() local u = RG.ArcadeUI; local a = u and u.store and u.store(); return a and a.calm and true or false end

-- what holds a pack shut: a raid's chains, a holiday's ribbon (nil: only its own strip)
local function sealKind(meta)
  if not (meta and meta.dungeon) or meta.many or meta.gift then return nil end
  for _, d in ipairs(RG.ARCADE_DUNGEONS or {}) do
    if d[1] == meta.dungeon then return d.holiday and "gift" or (d.raid and "chains") or nil end
  end
  return nil
end
-- the front a pack wears: a place's name, or its size (nil: the plain foil, for the level 60 gift)
function RG.PackFrontOf(meta, kind)
  if not RG.PackCell or (meta and meta.gift) then return nil end
  local n = meta and not meta.many and meta.dungeon or ({ normal = "PACK", jumbo = "JUMBO", super = "SUPER JUMBO" })[kind or "normal"]
  return n and RG.PackCell(n) and n or nil
end
local function cell(tex, l, r, t, b, k0, k1) tex:SetTexCoord(l, r, t + (b - t) * k0, t + (b - t) * k1) end

-- Dress the opening screen's pack: its front in two pieces (the strip above the tear line, the rest below), or, with no
-- front of its own, the plain foil wrapper Arcade.lua tints
function RG.PackDress(reveal, name)
  reveal.artPack = name
  local seal = reveal.seal
  local w, h = PW, PH
  if not name then w, h = 160, 320 end
  reveal.packW, reveal.packH = w, h
  seal:SetSize(w, h)
  reveal.sealTex:ClearAllPoints(); reveal.sheen:ClearAllPoints()
  local line = name and h * TEAR or 63
  if name then
    local file, l, r, t, b = RG.PackCell(name)
    reveal.sealTex:SetTexture(file); cell(reveal.sealTex, l, r, t, b, TEAR, 1)
    reveal.sealTex:SetPoint("TOPLEFT", seal, "TOPLEFT", 0, -line); reveal.sealTex:SetPoint("BOTTOMRIGHT", seal, "BOTTOMRIGHT", 0, 0)
    reveal.strip:SetTexture(file); cell(reveal.strip, l, r, t, b, 0, TEAR)
    reveal.sealTex:SetVertexColor(1, 1, 1, 1); reveal.strip:SetVertexColor(1, 1, 1, 1)
    reveal.sheen:SetPoint("TOPLEFT", reveal.sheenF, "TOPLEFT", 5, -line); reveal.sheen:SetPoint("BOTTOMRIGHT", reveal.sheenF, "BOTTOMRIGHT", -5, 5)
    for _, bt in ipairs(reveal.packBack) do bt:SetTexture(file); cell(bt, l, r, t, b, 0, 1); bt:SetSize(w, h); bt:SetVertexColor(0.62, 0.62, 0.68, 1) end
  else
    reveal.sealTex:SetTexCoord(0, 1, 0, 1); reveal.strip:SetTexCoord(0, 1, 0, 1); reveal.sealTex:SetAllPoints(seal)
    reveal.sheen:SetPoint("TOPLEFT", reveal.sheenF, "TOPLEFT", 11, -68); reveal.sheen:SetPoint("BOTTOMRIGHT", reveal.sheenF, "BOTTOMRIGHT", -11, 30)
    for _, bt in ipairs(reveal.packBack) do bt:SetTexture(MEDIA .. "PackBody"); bt:SetTexCoord(0, 1, 0, 1); bt:SetSize(w, h) end
  end
  for i, bt in ipairs(reveal.packBack) do bt:ClearAllPoints(); bt:SetPoint("CENTER", seal, "CENTER", (i == 1 and -1 or 1) * (name and 26 or 22), -3) end
  for i, d in ipairs(reveal.dashes) do d:ClearAllPoints(); d:SetPoint("CENTER", reveal.sheenF, "TOPLEFT", 14 + (i - 1) * (w - 28) / (#reveal.dashes - 1), -line) end
  reveal.stripTrim:SetShown(not name)
  reveal.packKind:SetShown(not name)
  -- (the count on several packs at once sits on the middle of the pack)
  reveal.sealCount:ClearAllPoints(); reveal.sealCount:SetPoint("CENTER", name and seal or reveal.emb, "CENTER", 0, 0)
end
-- the strip above the tear line, lifted by the tear and thrown off by the opening
function RG.PackStrip(r, sc, dx, dy, rot, alpha)
  local w = (r.packW or 160) * sc
  local f = rawget(r, "packfx")
  if r.phase == "seal" and f and rawget(f, "kind") then dx, dy, rot = 0, 0, 0 end   -- (chained or tied: the strip can't lift yet)
  local h = rawget(r, "artPack") and (r.packH or PH) * TEAR * sc or w / 2
  for _, t in ipairs({ r.strip, r.stripTrim }) do
    t:SetSize(w, h); t:ClearAllPoints(); t:SetPoint("TOP", r.seal, "TOP", dx, dy)
    if t.SetRotation then t:SetRotation(rot) end
    t:SetAlpha(alpha)
  end
end

-- ---------------------------------------------------------------------------
-- What the opening draws: chains or a ribbon over the pack, and the burst
-- ---------------------------------------------------------------------------
local BITS, EMBERS = 18, 24
local HOARD_FLASH = 1.25       -- (a boss hoard: longer, with its name)
local FLASH = 0.55              -- seconds the boss stands in the light before the cards come out
local function fx(reveal)
  local f = rawget(reveal, "packfx")
  if f then return f end
  local seal = reveal.seal
  f = CreateFrame("Frame", nil, seal); f:SetSize(PW, PH); f:SetPoint("CENTER", seal, "CENTER", 0, 0)
  f:SetFrameLevel((seal:GetFrameLevel() or 1) + 4)
  local function tex(parent, name, layer, sub, add)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    if name then t:SetTexture(MEDIA .. name) end
    if add then t:SetBlendMode("ADD") end
    t:Hide(); return t
  end
  -- (the chains are drawn 256 x 512, the ribbon the size of a front)
  f.chains = tex(f, "PackChains"); f.chains:SetSize(PW, PW * 2); f.chains:SetPoint("CENTER", f, "CENTER", 0, 8)
  f.heat = tex(f, "Glow", "OVERLAY", 1, true); f.heat:SetSize(130, 130); f.heat:SetPoint("CENTER", f, "CENTER", 0, -5); f.heat:SetVertexColor(1, 0.45, 0.15)
  f.lock = tex(f, "PackLock", "OVERLAY", 2); f.lock:SetSize(54, 54)
  f.ribbon = tex(f, "PackRibbon2"); f.ribbon:SetAllPoints(f)
  f.bow = tex(f, "PackBow2", "OVERLAY", 2); f.bow:SetSize(100, 100)
  -- light leaking out along the tear
  f.leak = tex(f, "Glow", "OVERLAY", 3, true); f.leak:SetPoint("CENTER", f, "TOP", 0, -PH * TEAR); f.leak:SetSize(PW * 1.25, 60); f.leak:SetVertexColor(1, 0.9, 0.65)
  -- a boss hoard: light cracks the front from the middle out, one ring of cracks after another
  f.cracks = {}
  for i = 1, 3 do
    local c = tex(f, "PackCracks", "ARTWORK", -1, true); c:SetAllPoints(f); c:SetTexCoord((i - 1) * 0.25, i * 0.25, 0, 0.75); f.cracks[i] = c
  end
  f.inner = tex(f, "Glow", "ARTWORK", -2, true); f.inner:SetPoint("CENTER", f, "CENTER", 0, -20); f.inner:SetVertexColor(1, 0.75, 0.35)
  -- the burst lives on the reveal (it outlasts the pack)
  local B = CreateFrame("Frame", nil, reveal); B:SetSize(10, 10); B:SetPoint("CENTER", reveal, "CENTER", 0, 20)
  B:SetFrameLevel((reveal:GetFrameLevel() or 1) + 46); B:Hide()
  B.light = tex(B, "Glow", "BACKGROUND", 0, true); B.light:SetPoint("CENTER")
  B.core = tex(B, "Glow", "BACKGROUND", 1, true); B.core:SetPoint("CENTER"); B.core:SetVertexColor(1, 0.95, 0.82)
  B.rays = tex(B, "Rays", "BORDER", 0, true); B.rays:SetPoint("CENTER")
  B.shock = tex(B, "Shock", "ARTWORK", 0, true); B.shock:SetPoint("CENTER")
  B.boss = tex(B, nil, "ARTWORK", 2); B.boss:SetPoint("CENTER"); B.boss:SetVertexColor(0.02, 0.01, 0.03)
  if RG.ArcadeUI and RG.ArcadeUI.fs then B.word = RG.ArcadeUI.fs(B, "title", 40); B.word:SetPoint("CENTER", B, "CENTER", 0, -178); B.word:SetTextColor(1, 0.86, 0.45); B.word:SetText("BOSS HOARD"); B.word:Hide() end
  B.bits, B.embers = {}, {}
  for i = 1, BITS do B.bits[i] = { t = tex(B, nil, "ARTWORK", 5), life = 0 } end
  for i = 1, EMBERS do B.embers[i] = { t = tex(B, "Spark", "OVERLAY", 2, true), life = 0 } end
  B:SetScript("OnUpdate", function(self, dt)
    self.t = self.t + dt
    local t, big = self.t, self.big
    local FLASH = self.flash or FLASH
    local out = big and FLASH + 0.35 or 0.4
    local a = math.min(1, t / 0.07) * math.max(0, 1 - math.max(0, t - (big and FLASH - 0.1 or 0.05)) / (out - 0.1))
    local grow = 1 + 0.35 * math.min(1, t / out)
    self.light:SetSize(620 * grow, 620 * grow); self.light:SetAlpha((big and 0.8 or 0.5) * a)
    self.core:SetSize(330 * grow, 330 * grow); self.core:SetAlpha((big and 0.8 or 0.45) * a)
    self.rays:SetShown(big); self.rays:SetSize(720 * grow, 720 * grow); self.rays:SetAlpha(0.5 * a)
    if self.rays.SetRotation then self.rays:SetRotation(t * 0.35) end
    local es = math.min(1, t / 0.5)
    self.shock:SetSize(60 + 640 * es, 60 + 640 * es); self.shock:SetAlpha((big and 0.7 or 0.35) * (1 - es))
    if self.boss:IsShown() then
      local z = 270 * (0.9 + 0.22 * math.min(1, t / (FLASH + 0.2)))
      self.boss:SetSize(z, z); self.boss:SetAlpha(math.min(1, t / 0.1) * math.max(0, 1 - math.max(0, t - FLASH) / 0.22))
    end
    if self.word and self.word:IsShown() then self.word:SetAlpha(math.max(0, math.min(1, (t - 0.32) / 0.2)) * math.max(0, 1 - math.max(0, t - FLASH) / 0.3)) end
    for _, p in ipairs(self.bits) do
      if t < p.life then
        p.vy = p.vy - 760 * dt; p.x, p.y = p.x + p.vx * dt, p.y + p.vy * dt; p.r = p.r + p.vr * dt
        p.t:ClearAllPoints(); p.t:SetPoint("CENTER", self, "CENTER", p.x, p.y)
        if p.t.SetRotation then p.t:SetRotation(p.r) end
        p.t:SetAlpha(math.min(1, (p.life - t) / 0.35)); p.t:Show()
      else p.t:Hide() end
    end
    for _, p in ipairs(self.embers) do
      if t < p.life then
        p.vy = p.vy - 300 * dt; p.vx = p.vx * (1 - 0.8 * dt); p.x, p.y = p.x + p.vx * dt, p.y + p.vy * dt
        p.t:ClearAllPoints(); p.t:SetPoint("CENTER", self, "CENTER", p.x, p.y)
        p.t:SetAlpha(0.8 * math.min(1, (p.life - t) / 0.4)); p.t:Show()
      else p.t:Hide() end
    end
    if t > math.max(1.9, FLASH + 0.6) then self:Hide() end
  end)
  f.boom = B
  f.fade = 0
  f:SetScript("OnUpdate", function(self, dt)
    if self.fade > 0 then
      self.fade = self.fade - dt
      local k = math.max(0, self.fade) / 0.45
      self:SetAlpha(k)
      if self.kind == "gift" then self.bow:ClearAllPoints(); self.bow:SetPoint("CENTER", self, "CENTER", 0, -38 + 120 * (1 - k)) end
      if self.fade <= 0 then self:Hide(); self:SetAlpha(1) end
    end
  end)
  reveal.packfx = f
  return f
end

-- The burst: the front's own frame in pieces, sparks in its colour, and behind them its boss as a dark shape (big:
-- a dungeon, raid or holiday pack; a plain pack only throws its foil)
local function burst(reveal, f)
  local B = f.boom
  local name = rawget(reveal, "artPack")
  local kit = name and RG.PACK_KIT and RG.PACK_KIT[name]
  local acc = kit and kit[3] or reveal.sealCol or { 1, 0.85, 0.5 }
  local quiet = calm()
  local hoard = rawget(f, "hoard")
  B.t, B.big = 0, f.big and not quiet
  B.flash = hoard and HOARD_FLASH or nil
  if hoard then acc = { 1, 0.85, 0.42 } end
  if B.word then B.word:SetShown(hoard and B.big and true or false); B.word:SetAlpha(0) end
  B.light:SetVertexColor(acc[1], acc[2] * 0.85, acc[3] * 0.7); B.rays:SetVertexColor(acc[1], acc[2], acc[3]); B.shock:SetVertexColor(1, 0.92, 0.75)
  local file, l, r, t, b
  if B.big and RG.BossCell then file, l, r, t, b = RG.BossCell(name) end
  if file then B.boss:SetTexture(file); B.boss:SetTexCoord(l, r, t, b) end
  B.boss:SetShown(file and true or false)
  local n = quiet and 0 or (f.big and BITS or 9)
  for i, p in ipairs(B.bits) do
    local pf, pl, pr, pt, pb
    if i <= n and name and RG.PackBit then pf, pl, pr, pt, pb = RG.PackBit(name, (i - 1) % 6 + 1) end
    p.life = 0; p.t:Hide()
    if pf then
      p.t:SetTexture(pf); p.t:SetTexCoord(pl, pr, pt, pb)
      -- each piece leaves from its own place on the frame and flies away from the middle
      local a = (i / n) * 6.283 + math.random() * 0.3
      local v = (f.big and 250 or 170) + math.random() * 260
      p.x, p.y = math.cos(a) * PW * 0.42, math.sin(a) * PH * 0.42
      p.vx, p.vy = math.cos(a) * v, math.sin(a) * v + 190
      p.r, p.vr = math.random() * 6.283, (math.random() - 0.5) * 11
      p.life = 1.0 + math.random() * 0.7
      local z = (f.big and 46 or 30) * (0.7 + math.random() * 0.7); p.t:SetSize(z, z)
    end
  end
  for i, p in ipairs(B.embers) do
    local a = math.random() * 6.283; local v = 110 + math.random() * 330
    p.x, p.y, p.vx, p.vy = 0, 0, math.cos(a) * v, math.sin(a) * v + 120
    p.life = (quiet or (not f.big and i > 10)) and 0 or 0.6 + math.random() * 0.9
    p.t:Hide()
    local z = 5 + math.random() * 10; p.t:SetSize(z, z); p.t:SetVertexColor(acc[1], acc[2] * 0.9, acc[3] * 0.75)
  end
  for _, x in ipairs({ B.light, B.core, B.rays, B.shock }) do x:SetAlpha(0); x:Show() end
  B:Show()
  reveal.dealWait = B.big and (B.flash or FLASH) or 0
end

local hooks = {}
local DEFAULT_HINT = "Drag across the top to rip it open   ·   or click it three times"
function hooks.setup(reveal, meta, kind)
  local f = fx(reveal)
  f.kind = sealKind(meta)
  f.big = rawget(reveal, "artPack") and meta and meta.dungeon and not meta.many and true or false
  f.fade = 0; f:SetAlpha(1); f:SetSize(reveal.packW or PW, reveal.packH or PH)
  for _, t in ipairs({ f.chains, f.heat, f.lock, f.ribbon, f.bow }) do t:Hide() end
  f.leak:Show(); f.leak:SetAlpha(0)
  f.hoard, f.cracked = meta and meta.hoard and true or false, nil
  for _, c in ipairs(f.cracks) do c:SetAlpha(0); c:SetShown(f.hoard) end
  f.inner:SetAlpha(0); f.inner:SetShown(f.hoard)
  for _, d in ipairs(reveal.dashes) do d:SetShown(not f.kind) end   -- (chained or tied, there is no tearing along the line)
  f.boom:Hide(); reveal.dealWait = 0
  reveal.sealHint:SetText(DEFAULT_HINT)
  if f.kind == "chains" then
    f.chains:Show(); f.lock:Show(); f.heat:Show(); f.heat:SetAlpha(0)
    f.lock:ClearAllPoints(); f.lock:SetPoint("CENTER", f, "CENTER", 0, -5)
    f.chains:SetVertexColor(1, 1, 1); f.lock:SetVertexColor(1, 1, 1)
    reveal.sealHint:SetText("Click the lock three times to break the chains")
  elseif f.kind == "gift" then
    f.ribbon:SetAlpha(1); f.ribbon:Show(); f.bow:Show()
    -- (each holiday ties its own colour: the front's accent)
    local k = RG.PACK_KIT and RG.PACK_KIT[meta.dungeon]
    local c = k and k[3] or { 1, 0.85, 0.5 }
    f.ribbon:SetVertexColor(c[1], c[2], c[3]); f.bow:SetVertexColor(c[1], c[2], c[3])
    f.bow:ClearAllPoints(); f.bow:SetPoint("CENTER", f, "CENTER", 0, -38)
    reveal.sealHint:SetText("Click the bow three times to unwrap it")
  end
  f:Show()
end
function hooks.pick(reveal)
  local f = rawget(reveal, "packfx")
  if f and rawget(f, "kind") == "chains" then RG.ArcadeFx("clank") end
end
function hooks.tick(reveal, t, tt)
  local f = rawget(reveal, "packfx")
  if not f then return end
  if f.hoard then
    local h = math.min(1, tt / 0.8)
    local beat = calm() and 1 or 0.85 + 0.15 * math.sin(t * 11)
    for i, c in ipairs(f.cracks) do c:SetAlpha(math.max(0, math.min(1, h * 3.2 - (i - 1))) * beat) end
    local z = PW * (0.7 + 1.1 * h); f.inner:SetSize(z, z); f.inner:SetAlpha(0.6 * h * beat)
    if h > 0.08 and not f.cracked then f.cracked = true; RG.ArcadeFx("upgrade") end
  end
  f.leak:SetAlpha(f.kind and 0 or math.min(1, tt * 1.4) * (0.8 + 0.2 * math.sin(t * 13)))
  if f.kind == "chains" then
    local h = math.min(1, tt / 0.85)
    f.heat:SetAlpha(h * (0.75 + 0.25 * math.sin(t * 9)))
    f.chains:SetVertexColor(1, 1 - 0.45 * h, 1 - 0.7 * h)
    f.lock:SetVertexColor(1, 1 - 0.35 * h, 1 - 0.6 * h)
    f.lock:ClearAllPoints(); f.lock:SetPoint("CENTER", f, "CENTER", math.sin(t * 50) * 1.5 * h, -5)
  elseif f.kind == "gift" then
    f.bow:ClearAllPoints(); f.bow:SetPoint("CENTER", f, "CENTER", math.sin(t * 6) * 2 * tt, -38 + 12 * tt)
    f.ribbon:SetAlpha(1 - 0.35 * tt)
  end
end
function hooks.open(reveal)
  local f = rawget(reveal, "packfx")
  if not f then return end
  if rawget(reveal, "artPack") then
    for _, s in ipairs(reveal.shards or {}) do s.tex:Hide() end   -- (its own pieces fly, not the plain coloured chips)
    reveal.shardT = 0
    burst(reveal, f)
  end
  if f.big and f.kind ~= "gift" then
    RG.ArcadeFx("boom")
    if calm() then reveal.shakeT = 0 else reveal.shakeT, reveal.shakeK = 0.45, 3 end
  end
  if f.kind == "chains" then RG.ArcadeFx("snap") elseif f.kind == "gift" then RG.ArcadeFx("giftpop") end
  f.heat:Hide(); f.leak:SetAlpha(0)
  if f.hoard then
    if not calm() then reveal.shakeT, reveal.shakeK = 0.7, 4.5 end
  end
  f.fade = 0.45
end
RG.ArcadeSealHooks = RG.ArcadeSealHooks or {}
table.insert(RG.ArcadeSealHooks, function(event, reveal, ...)
  local fn = hooks[event]
  if fn then fn(reveal, ...) end
end)

-- A print that climbs as it turns: a beat after the card turns over it shivers, light cracks round its frame, a white
-- flash, and it settles as the better print with a tag ("Rare -> Holo"). The card was already saved as the better
-- print (Arcade.lua's pack opening rolls it); this only shows it.
local upfx = setmetatable({}, { __mode = "k" })
function RG.ArcadeUpgradeMoment(card, g, reveal)
  local UI = RG.ArcadeUI
  if not (UI and card and g and g.upgraded) then return end
  local fr = upfx[card]
  if not fr then
    fr = CreateFrame("Frame", nil, card); fr:SetAllPoints(card)
    fr.flash = fr:CreateTexture(nil, "OVERLAY", nil, 7); fr.flash:SetAllPoints(card); fr.flash:SetColorTexture(1, 1, 1, 1); fr.flash:SetBlendMode("ADD")
    fr.sparks = {}
    for i = 1, 5 do
      local s = fr:CreateTexture(nil, "OVERLAY", nil, 6); s:SetTexture(MEDIA .. "Spark"); s:SetBlendMode("ADD"); fr.sparks[i] = s
    end
    upfx[card] = fr
  end
  fr:SetFrameLevel((card:GetFrameLevel() or 1) + 30)
  fr.flash:SetAlpha(0); for _, s in ipairs(fr.sparks) do s:Hide() end
  local p1, rel, p2, x0, y0 = card:GetPoint(1)
  local t, done = 0, false
  local FIN = UI.FINISH or {}
  fr:Show()
  fr:SetScript("OnUpdate", function(self, dt)
    t = t + dt
    if t >= 0.45 and t < 1.05 then
      if not self.started then self.started = true; RG.ArcadeFx("upgrade") end
      local k = (t - 0.45) / 0.6
      if p1 and type(x0) == "number" then card:ClearAllPoints(); card:SetPoint(p1, rel, p2, x0 + math.sin(t * 80) * 2.5 * k, y0 + math.cos(t * 65) * 1.5 * k) end
      for i, s in ipairs(self.sparks) do   -- light cracking along the edge
        if math.random() < 0.25 then
          local side = math.random(4)
          local w, h = card:GetWidth() or 100, card:GetHeight() or 140
          local x = side <= 2 and math.random() * w or (side == 3 and 0 or w)
          local y = side >= 3 and -math.random() * h or (side == 1 and 0 or -h)
          s:ClearAllPoints(); s:SetPoint("CENTER", card, "TOPLEFT", x, y); local z = 10 + math.random() * 16; s:SetSize(z, z); s:Show()
        end
        s:SetAlpha(0.5 + 0.5 * math.random())
      end
    elseif t >= 1.05 and not done then
      done = true
      if p1 and type(x0) == "number" then card:ClearAllPoints(); card:SetPoint(p1, rel, p2, x0, y0) end
      for _, s in ipairs(self.sparks) do s:Hide() end
      self.flash:SetAlpha(1)
      pcall(UI.paint, card, g.card, g.finish, 1)
      local from, to = FIN[g.upgraded] and FIN[g.upgraded][1] or "?", FIN[g.finish] and FIN[g.finish][1] or "?"
      -- (the game's font has no arrow, and the space over the card holds one word)
      if card.new then card.new:SetText("|cffffd36b" .. string.upper(to) .. "!|r") end
      -- the burst in the reveal, in the new print's light
      local b = reveal and rawget(reveal, "burst")
      if b then
        b:ClearAllPoints(); b:SetPoint("CENTER", card, "CENTER", 0, 0)
        local sz = (card.cw or 136) * 3.2; b:SetSize(sz, sz); b:SetVertexColor(1, 0.92, 0.7, 1)
        reveal.burstLeft, reveal.burstMax, reveal.burstSpin = 1.4, 1.4, 0
        b:Show()
      end
    elseif done then
      local k = math.max(0, 1 - (t - 1.05) / 0.35)
      self.flash:SetAlpha(k * k)
      if k <= 0 then self:SetScript("OnUpdate", nil); self.started = nil; self:Hide() end
    end
  end)
end
