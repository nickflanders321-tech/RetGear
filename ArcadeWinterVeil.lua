local _, RG = ...
-- Waypath+ cards: the Feast of Winter Veil's cards (the Winter Veil update).
--   * On sale: from 4 December to 2 January the Feast's packs are in the Shop in all three sizes (Pack, Jumbo, Super Jumbo)
--     for coins, as well as earned by its quests. Outside those days they are earned only. (Arcade.lua openOne and
--     ArcadeHolidayPacks.lua do the buying; ArcadeShop.lua lists it.) The cards still carry the year they were opened.
--   * Evergreen frame: every Winter Veil card in every print but Holo and Frostbound has a holly-green border with gold
--     trim, holly in two corners and a string of lights.
--   * Candy-cane foil: a Winter Veil card's Holo has red and white stripes round it and a pale sweep that crosses it,
--     instead of the rainbow shimmer.
--   * Frostbound: the Gilded slot on a Winter Veil card (about 1 pack in 15, the same as Gilded elsewhere). The Gilded
--     card in ice: frost in the corners, icicles along the top, snow falling across the picture, an ice-blue glow.
--   * Media/Arcade/WVEvergreen.tga, WVCandy.tga, WVFrost.tga: tools/arcade/art_winterveil.py
--   * /wp wvcheck draws every Winter Veil card in every print at every size and lists anything wrong.
-- (Costume editions of cards you know, in Winter Veil hats, are not in this one: a hat has to sit on each 3D model by hand.)

local MEDIA = "Interface\\AddOns\\Waypath\\Media\\Arcade\\"
local CARD_V = 358 / 512
local WV = "Feast of Winter Veil"
local function U() return RG.ArcadeUI end

local function isWV(c) return c ~= nil and c.dun == WV and c.tier ~= 7 and not c.mythic and not c.field and true or false end
RG.ArcadeIsWinterVeil = isWV
function RG.ArcadeCanFrost(c) return isWV(c) end
function RG.ArcadeIsFrost(c, f) return f == 5 and isWV(c) end

-- ---------------------------------------------------------------------------
-- When the packs are on sale (by the dates: from 4 December 00:00 to the end of 2 January, 30 days)
-- ---------------------------------------------------------------------------
local function window(year)
  if not time then return nil end
  local s = time({ year = year, month = 12, day = 4, hour = 0, min = 0, sec = 0 })
  return s, s + 30 * 24 * 3600
end
local function saleWindow()
  if RG.ARCADE_SALE_FORCE ~= nil then return RG.ARCADE_SALE_FORCE and (time and time() or 0) or nil, nil, (date and date("*t").year or 2026) end
  if not (time and date) then return nil end
  local t = time(); local y = date("*t", t).year
  for _, yr in ipairs({ y, y - 1 }) do
    local s, e = window(yr)
    if s and t >= s and t < e then return s, e, yr end
  end
end
function RG.ArcadeHolidaySale(dn)
  if dn ~= WV then return false end
  if RG.ARCADE_SALE_FORCE ~= nil then return RG.ARCADE_SALE_FORCE and true or false end
  return saleWindow() ~= nil
end
function RG.ArcadeHolidaySaleEnds(dn)
  if dn ~= WV then return nil end
  local _, e = saleWindow()
  return e and (e - 3600) or nil   -- (the last day, 2 January, not the morning after)
end
function RG.ArcadeHolidaySaleYear(dn)
  if dn ~= WV then return nil end
  local _, _, y = saleWindow()
  return y
end

-- ---------------------------------------------------------------------------
-- The print's name, and the places that ask who can be Gilded
-- ---------------------------------------------------------------------------
do
  local fname, fval, cg = RG.ArcadeFinishName, RG.ArcadeFinishValue, RG.ArcadeCanGild
  function RG.ArcadeFinishName(c, f, fallback)
    if RG.ArcadeIsFrost(c, f) then return "Frostbound" end
    return fname and fname(c, f, fallback) or fallback
  end
  function RG.ArcadeFinishValue(c, f, fallback)
    return fval and fval(c, f, fallback) or fallback
  end
  function RG.ArcadeCanGild(c) return (cg and cg(c)) or isWV(c) end
end

-- ---------------------------------------------------------------------------
-- The look
-- ---------------------------------------------------------------------------
local live = setmetatable({}, { __mode = "k" })   -- card widgets showing a Frostbound or a candy-cane now
local ICE = { 0.72, 0.88, 1 }

local function maskIt(w, f, ...)
  if not f.CreateMaskTexture then return end
  local texs = { ... }
  pcall(function()
    local mk = f:CreateMaskTexture()
    mk:SetPoint("TOPLEFT", w, "TOPLEFT", 0, 0); mk:SetSize(w.cw or 256, (w.ch or 358) / CARD_V)
    mk:SetTexture(MEDIA .. "CardMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    for _, t in ipairs(texs) do t:AddMaskTexture(mk) end
  end)
end

local function wvOf(w)
  local f = rawget(w, "wv")
  if f then return f end
  f = CreateFrame("Frame", nil, w); f:SetAllPoints(w)
  if RG.ArcadeLayer then RG.ArcadeLayer(w, f, 6) end
  -- (the frame lies on the card's own, under its words and numbers: over them its holly hid the cost and a rule's first
  -- word; it comes and goes with this frame)
  f.ring = w.top:CreateTexture(nil, "ARTWORK", nil, 2); f.ring:SetAllPoints(w); f.ring:SetTexCoord(0, 1, 0, CARD_V)
  f:SetScript("OnHide", function(self) self.ring:Hide() end); f:SetScript("OnShow", function(self) self.ring:Show() end)
  f.sweep = f:CreateTexture(nil, "OVERLAY", nil, 2); f.sweep:SetTexture(MEDIA .. "PrismGlare"); f.sweep:SetBlendMode("ADD"); f.sweep:SetAllPoints(f)
  f.sweep:SetVertexColor(1, 0.9, 0.9); f.sweep:Hide()
  f.snow = {}
  for i = 1, 7 do
    local s = f:CreateTexture(nil, "OVERLAY", nil, 3); s:SetTexture(MEDIA .. "Soft"); s:SetBlendMode("ADD"); s:SetVertexColor(0.9, 0.97, 1); s:Hide()
    f.snow[i] = { tex = s, x = (i * 0.137 + 0.05) % 1, speed = 0.05 + (i % 4) * 0.018, phase = i * 1.7 }
  end
  f.phase = math.random() * 6.28
  maskIt(w, f, f.sweep)
  rawset(w, "wv", f)
  return f
end

local function frostTextures(w)
  local g = rawget(w, "gild")
  local list = { w.body, w.frameTex, w.edge, w.plate, w.panel }
  if g then list[#list + 1] = g.flecks; for _, t in ipairs(g.c or {}) do list[#list + 1] = t end end
  return list
end

local function reset(w)
  if rawget(w, "frostOn") then
    for _, t in ipairs(frostTextures(w)) do
      if t.SetDesaturated then t:SetDesaturated(false) end
      t:SetVertexColor(1, 1, 1, 1)
    end
    rawset(w, "frostOn", nil)
  end
  local f = rawget(w, "wv")
  if f then
    f:Hide(); f.sweep:Hide()
    for _, s in ipairs(f.snow) do s.tex:Hide() end
  end
  live[w] = nil
end

RG.ArcadeCardHooks = RG.ArcadeCardHooks or {}
table.insert(RG.ArcadeCardHooks, function(w, card, finish)
  if not card then reset(w); return end
  if not isWV(card) then reset(w); return end
  local u = w.u or 1
  local f = wvOf(w)
  if finish == 5 then
    -- Frostbound: the gold card, in ice (the Gilded hook has just drawn it)
    for _, t in ipairs(frostTextures(w)) do
      if t.SetDesaturated then t:SetDesaturated(true) end
      t:SetVertexColor(ICE[1], ICE[2], ICE[3], 1)
    end
    rawset(w, "frostOn", true)
    w.name:SetTextColor(0.88, 0.96, 1); w.name:SetShadowColor(0.05, 0.12, 0.2, 1)
    w.nameB:SetTextColor(0.88, 0.96, 1); w.nameB:SetShadowColor(0.05, 0.12, 0.2, 1)
    w.type:SetTextColor(0.68, 0.86, 1); w.text:SetTextColor(0.86, 0.93, 1); w.num:SetTextColor(0.68, 0.86, 1)
    -- (the story's brown, which a Gilded card's dark glass leaves hard to read, as pale ice; a Winter Veil card is all story)
    local t = w.text.GetText and w.text:GetText()
    if type(t) == "string" and t:find("|cff6b5a42", 1, true) then w.text:SetText((t:gsub("|cff6b5a42", "|cffb4cde4"))) end
    w.crest:SetVertexColor(0.72, 0.9, 1); w.iconEdge:SetVertexColor(0.72, 0.9, 1)
    w.glow:SetVertexColor(0.55, 0.82, 1, 0.6)
    if w.spot:IsShown() then w.spot:SetVertexColor(0.7, 0.9, 1, 0.6) end
    w.aura:SetVertexColor(0.55, 0.82, 1)
    for _, sp in ipairs(w.sparks or {}) do sp:SetVertexColor(0.85, 0.95, 1, 0.8) end
    f.ring:SetTexture(MEDIA .. "WVFrost"); f.ring:SetVertexColor(1, 1, 1, 1); f.ring:Show()
    f.sweep:Hide()
    f:Show()
    live[w] = "frost"
  elseif finish == 3 then
    -- the Holo: candy-cane stripes and a pale sweep, instead of the rainbow
    f.ring:SetTexture(MEDIA .. "WVCandy"); f.ring:SetVertexColor(1, 1, 1, 1); f.ring:Show()
    f.sweep:Show()
    for _, s in ipairs(f.snow) do s.tex:Hide() end
    if w.foil then w.foil:Hide() end
    local fx = rawget(w, "fxset")
    if fx then w.fxset = setmetatable({ foil = 0 }, { __index = fx }) end
    f:Show()
    live[w] = "candy"
  else
    f.ring:SetTexture(MEDIA .. "WVEvergreen"); f.ring:SetVertexColor(1, 1, 1, 1); f.ring:Show()
    f.sweep:Hide()
    for _, s in ipairs(f.snow) do s.tex:Hide() end
    f:Show()
    live[w] = nil
  end
end)

-- one ticker for every Frostbound or candy-cane card on screen (about 24 times a second)
local tick, acc = CreateFrame("Frame"), 0
tick:SetScript("OnUpdate", function(_, dt)
  acc = acc + dt
  if acc < 1 / 24 then return end
  acc = 0
  local t = GetTime and GetTime() or 0
  for w, kind in pairs(live) do
    local f = rawget(w, "wv")
    if f and w:IsVisible() then
      if kind == "candy" then
        local k = ((t + f.phase) % 3.8) / 3.8
        local x = -0.5 + k * 1.5
        f.sweep:SetTexCoord(x, x + 0.5, 0, 1)
        f.sweep:SetAlpha(0.55 * math.sin(k * math.pi))
      else
        local cw, ch = w.cw or 136, w.ch or 190
        for i, s in ipairs(f.snow) do
          local y = (t * s.speed + s.x * 3 + s.phase) % 1
          local x = s.x + 0.025 * math.sin(t * 0.9 + s.phase)
          s.tex:ClearAllPoints()
          s.tex:SetPoint("CENTER", w, "TOPLEFT", x * cw, -(0.1 + y * 0.62) * ch)
          local sz = math.max(2, cw * 0.028)
          s.tex:SetSize(sz, sz)
          s.tex:SetAlpha(0.8 * math.sin(y * math.pi))
          s.tex:Show()
        end
      end
    end
  end
end)
do local h = tick.GetScript and tick:GetScript("OnUpdate"); if h and RG.PerfWrap then tick:SetScript("OnUpdate", RG.PerfWrap("wvTick", h)) end end

-- turning over in a pack: the Gilded burst with the card's own name for it
RG.ArcadeRevealHooks = RG.ArcadeRevealHooks or {}
table.insert(RG.ArcadeRevealHooks, function(card, g, reveal)
  if not (g and RG.ArcadeIsFrost(g.card, g.finish)) then return end
  if reveal and reveal.title and not reveal.record then reveal.title:SetText("A Frostbound card!") end
end)

-- ---------------------------------------------------------------------------
-- /wp wvcheck
-- ---------------------------------------------------------------------------
local SIZES = { { "Collection grid", 104 }, { "Pack", 136 }, { "Card page", 230 } }
local checking
function RG.ArcadeWinterVeilCheck()
  if checking then RG.Print("The Winter Veil check is already running.") return end
  local u = U(); if not u then return end
  checking = true
  local host = CreateFrame("Frame", nil, UIParent); host:SetSize(10, 10); host:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -3000, 3000); host:Show()
  local ws = {}
  for i, s in ipairs(SIZES) do ws[i] = u.makeCard(host, s[2]); ws[i]:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0); ws[i].noTip = true end
  local list = {}
  for _, c in ipairs(u.CARDS) do if isWV(c) then list[#list + 1] = c end end
  local bad, n, i = {}, 0, 0
  local function problem(t) if #bad < 400 then bad[#bad + 1] = t end end
  local probe, refs = host:CreateTexture(nil, "ARTWORK"), {}
  probe:SetSize(1, 1); probe:SetPoint("TOPLEFT"); probe:SetAlpha(0)
  local function ref(file)
    if refs[file] == nil then probe:SetTexture(MEDIA .. file); refs[file] = probe:GetTexture() or false end
    return refs[file]
  end
  local function is(t, file)
    local r, v = ref(file), t and t.GetTexture and t:GetTexture()
    if r == false or v == nil then return false end
    if type(r) == "string" and type(v) == "string" then return r:lower() == v:lower() end
    return r == v
  end
  local want = { [1] = "WVEvergreen", [2] = "WVEvergreen", [3] = "WVCandy", [4] = "WVEvergreen", [5] = "WVFrost" }
  local function checkOne(c)
    n = n + 1
    for k, w in ipairs(ws) do
      for f = 1, 5 do
        local where = c.name .. " (" .. SIZES[k][1] .. ", " .. u.FINISH[f][1] .. ")"
        local ok, err = pcall(u.paint, w, c, f, 1)
        if not ok then problem(where .. ": " .. tostring(err)) else
          local wv = rawget(w, "wv")
          if not (wv and wv:IsShown() and wv.ring:IsShown()) then problem(where .. ": its Winter Veil layer is missing")
          elseif not is(wv.ring, want[f]) then problem(where .. ": the wrong Winter Veil layer") end
          if wv and wv:GetFrameLevel() <= w.top:GetFrameLevel() then problem(where .. ": the layer is under the card's frame") end
          local nm = w.cw >= 190 and w.name or w.nameB
          if nm.IsTruncated and nm:IsTruncated() then problem(where .. ": its name is cut short") end
        end
      end
      -- and painted as a card of another set, none of it is left
      local other
      for _, c2 in ipairs(u.CARDS) do if not isWV(c2) and not c2.mythic then other = c2 break end end
      if other then
        pcall(u.paint, w, other, 3, 1)
        local wv = rawget(w, "wv")
        if wv and wv:IsShown() then problem(c.name .. " (" .. SIZES[k][1] .. "): the Winter Veil layer stays on another card") end
        if rawget(w, "frostOn") then problem(c.name .. " (" .. SIZES[k][1] .. "): the ice stays on another card") end
      end
    end
  end
  RG.Print("Drawing " .. #list .. " Winter Veil cards in every print at " .. #SIZES .. " sizes...")
  local function step()
    for _ = 1, 6 do
      i = i + 1
      local c = list[i]
      if not c then
        checking = false; host:Hide()
        local out = { "Waypath+ Winter Veil check: " .. n .. " cards in 5 prints at " .. #SIZES .. " sizes, " .. #bad .. " problem(s)", "" }
        for _, l in ipairs(bad) do out[#out + 1] = l end
        if #bad == 0 then out[#out + 1] = "Every Winter Veil card draws its frame, candy-cane or frost at every size and print." end
        if RG.ShowErrors then RG.ShowErrors(table.concat(out, "\n"), "Waypath+ Winter Veil check  ·  Ctrl+A, Ctrl+C to copy") else RG.Print(out[1]) end
        return
      end
      local ok, err = pcall(checkOne, c)
      if not ok then problem(c.name .. ": " .. tostring(err)) end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0.02, step) else step() end
  end
  step()
end

do
  local base = SlashCmdList and SlashCmdList.WAYPATH
  if base then
    SlashCmdList.WAYPATH = function(msg)
      local cmd = (msg or ""):match("^%s*(%S+)")
      cmd = cmd and cmd:lower()
      if cmd == "wvcheck" then RG.ArcadeWinterVeilCheck() return end
      return base(msg)
    end
  end
end
