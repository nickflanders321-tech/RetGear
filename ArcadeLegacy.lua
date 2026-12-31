-- Waypath+ Arena: Legacy stages for the Mythic mounts that have a real counterpart in the game.
--   I   Summoned  you own the card (pull it from a pack)
--   II  Bound     you know the real mount in the game (checked at login and when your spells change)
--   III Mastered  you win 10 Arena matches with the card in your deck (a counter per card)
-- Mastering a card pays once, LEGACY_PAY coins, and marks it in the collection tooltip and /wp legacy. All 26 Mythic mounts take
-- part (spell IDs from the game's mount list, warcraft.wiki.gg/wiki/Mount_ID).
local _, RG = ...

RG.ARCADE_LEGACY_WINS = 10
local LEGACY_PAY = 60
-- card name -> the spell that teaches the real mount
RG.ARCADE_LEGACY = {
  ["Black War Steed"] = 22717, ["Dreadsteed"] = 23161, ["Swift White Steed"] = 23228,
  ["Black War Kodo"] = 22718, ["Great White Kodo"] = 23247,
  ["Black War Ram"] = 22720, ["Swift White Ram"] = 23240,
  ["Black War Raptor"] = 22721, ["Swift Blue Raptor"] = 23241,
  ["Black War Tiger"] = 22723,
  ["Black War Wolf"] = 22724, ["Swift Timber Wolf"] = 23251, ["Frostwolf Howler"] = 23509,
  ["Swift Mistsaber"] = 23219, ["Swift Frostsaber"] = 23221, ["Swift Stormsaber"] = 23338,
  ["Swift Yellow Mechanostrider"] = 23222, ["Swift White Mechanostrider"] = 23223, ["Swift Green Mechanostrider"] = 23225,
  ["Black Qiraji Battle Tank"] = { 25863, 26655, 26656 },   -- (the Black tank has three spells: any one counts)
  ["Blue Qiraji Battle Tank"] = 25953, ["Red Qiraji Battle Tank"] = 26054, ["Yellow Qiraji Battle Tank"] = 26055, ["Green Qiraji Battle Tank"] = 26056,
  ["Swift Razzashi Raptor"] = 24242, ["Swift Zulian Tiger"] = 24252,
}

local function store() return RG.ArcadeUI and RG.ArcadeUI.store and RG.ArcadeUI.store() end
local function slot(a, name) a.legacy = a.legacy or {}; a.legacy[name] = a.legacy[name] or {}; return a.legacy[name] end
local function owns(a, name)
  local s = a.cards and a.cards[name]
  if not s then return false end
  for f = 1, 5 do if (s[f] or 0) > 0 then return true end end
  return false
end

-- 0 not started, 1 Summoned, 2 Bound, 3 Mastered; and the wins so far
function RG.ArcadeMountLegacyStage(name)
  local a = store(); local spell = RG.ARCADE_LEGACY[name]
  if not (a and spell) then return nil end
  local l = (a.legacy and a.legacy[name]) or {}
  if (l.wins or 0) >= RG.ARCADE_LEGACY_WINS and l.bound then return 3, l.wins end
  if l.bound then return 2, l.wins or 0 end
  if owns(a, name) then return 1, l.wins or 0 end
  return 0, l.wins or 0
end

function RG.ArcadeMountLegacyKnows(spell)
  if type(spell) == "table" then
    for _, id in ipairs(spell) do if RG.ArcadeMountLegacyKnows(id) then return true end end
    return false
  end
  return IsSpellKnown and IsSpellKnown(spell) or false
end
local NAMES = { "Summoned", "Bound", "Mastered" }
local function check()
  local a = store(); if not a then return end
  for name, spell in pairs(RG.ARCADE_LEGACY) do
    local l = slot(a, name)
    if not l.bound and owns(a, name) and RG.ArcadeMountLegacyKnows(spell) then
      l.bound = true
      if RG.Print then RG.Print("Legacy: your " .. name .. " is Bound. Win " .. RG.ARCADE_LEGACY_WINS .. " Arena matches with it in your deck to master it.") end
    end
  end
end
RG.ArcadeMountLegacyCheck = check

-- an Arena win: every Legacy card in the deck counts it. Returns the lines to show with the prize
function RG.ArcadeMountLegacyWin(a, deck)
  local lines = {}
  if not (a and deck and deck.cards) then return lines end
  for name in pairs(RG.ARCADE_LEGACY) do
    if (deck.cards[name] or 0) > 0 then
      local l = slot(a, name)
      local before = l.wins or 0
      l.wins = before + 1
      if l.bound and before < RG.ARCADE_LEGACY_WINS and l.wins >= RG.ARCADE_LEGACY_WINS and not l.paid then
        l.paid = true; a.coins = (a.coins or 0) + LEGACY_PAY
        lines[#lines + 1] = "Legacy: " .. name .. " is Mastered: +" .. LEGACY_PAY .. " coins"
      end
    end
  end
  return lines
end

-- the collection's tooltip for a Legacy card you don't have yet
RG.ArcadeTipHooks = RG.ArcadeTipHooks or {}
table.insert(RG.ArcadeTipHooks, function(cd)
  if not (cd and RG.ARCADE_LEGACY[cd.name]) then return false end
  GameTooltip:AddLine("Legacy: pull it, learn the real mount in the game, then win " .. RG.ARCADE_LEGACY_WINS .. " Arena matches with it", 0.55, 0.8, 1, true)
  return false   -- (the usual "where it comes from" line follows)
end)

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "SPELLS_CHANGED", "COMPANION_LEARNED" }) do pcall(ev.RegisterEvent, ev, e) end
local pending
ev:SetScript("OnEvent", function()
  if pending then return end
  pending = true
  local function go() pending = nil; pcall(check) end
  if C_Timer and C_Timer.After then C_Timer.After(5, go) else go() end
end)

RG.ArcadeMountLegacyReport = function()
  for name in pairs(RG.ARCADE_LEGACY) do
    local st, w = RG.ArcadeMountLegacyStage(name)
    RG.Print(name .. ": " .. (st and st > 0 and NAMES[st] or "not started") .. (st == 2 and (" (" .. w .. "/" .. RG.ARCADE_LEGACY_WINS .. " wins)") or ""))
  end
end

-- ---------------------------------------------------------------------------
-- On the card: three pips down the left edge for a Legacy mount (gold for each stage reached), and an orange ribbon for a
-- print you own a Misprint of (RG.ArcadeCardHooks: called with the widget, its card and its finish after every paint)
-- ---------------------------------------------------------------------------
local function stampOf(w)
  local s = rawget(w, "wpstamp")
  if s then return s end
  if not CreateFrame then return nil end
  s = CreateFrame("Frame", nil, w)
  s:SetAllPoints(w)
  if RG.ArcadeLayer then RG.ArcadeLayer(w, s, 6) else s:SetFrameLevel((w.GetFrameLevel and w:GetFrameLevel() or 1) + 6) end
  s.pip = {}
  for i = 1, 3 do
    local t = s:CreateTexture(nil, "OVERLAY"); t:SetColorTexture(1, 0.85, 0.4, 1); s.pip[i] = t
  end
  -- a Misprint: a second, orange outline a few pixels off true, like a plate that slipped (and, on a big card, a small tag below)
  s.edge = {}
  for i = 1, 4 do local t = s:CreateTexture(nil, "OVERLAY"); t:SetColorTexture(0.96, 0.52, 0.2, 0.95); s.edge[i] = t end
  s.pill = s:CreateTexture(nil, "OVERLAY"); s.pill:SetColorTexture(0.96, 0.52, 0.2, 1)
  local u = RG.ArcadeUI
  s.ribT = (u and u.fs) and u.fs(s, "head", 9, "OVERLAY") or s:CreateFontString(nil, "OVERLAY")
  s.ribT:SetText("MISPRINT"); s.ribT:SetTextColor(0.14, 0.07, 0.02)
  rawset(w, "wpstamp", s)
  return s
end

local function stamp(w, card, finish)
  local s = rawget(w, "wpstamp")
  if not card then if s then s:Hide() end return end
  local stage = RG.ARCADE_LEGACY[card.name] and RG.ArcadeMountLegacyStage(card.name) or nil
  local a = store()
  local mis = a and a.misprint and finish and a.misprint[(card.key or card.name) .. ":" .. finish]
  mis = mis and mis > 0
  if not (stage or mis) then if s then s:Hide() end return end
  s = s or stampOf(w); if not s then return end
  s:Show()
  local cw = w.cw or 136
  local ps = math.max(4, math.floor(cw * 0.035))
  for i = 1, 3 do
    local p = s.pip[i]
    if stage then
      p:ClearAllPoints(); p:SetPoint("TOPLEFT", w, "TOPLEFT", math.floor(cw * 0.035), -math.floor(cw * 0.34) - (i - 1) * (ps + 3)); p:SetSize(ps, ps)
      if i <= stage then p:SetColorTexture(1, 0.85, 0.4, 1) else p:SetColorTexture(0.2, 0.17, 0.12, 0.85) end
      p:Show()
    else p:Hide() end
  end
  if mis then
    local o, th = math.max(2, math.floor(cw * 0.02)), math.max(1, math.floor(cw * 0.012))
    local h = w.ch or math.floor(cw * 1.4)
    local E = s.edge
    E[1]:ClearAllPoints(); E[1]:SetPoint("TOPLEFT", w, "TOPLEFT", o, -o); E[1]:SetPoint("TOPRIGHT", w, "TOPRIGHT", o, -o); E[1]:SetHeight(th)
    E[2]:ClearAllPoints(); E[2]:SetPoint("BOTTOMLEFT", w, "BOTTOMLEFT", o, -o); E[2]:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", o, -o); E[2]:SetHeight(th)
    E[3]:ClearAllPoints(); E[3]:SetPoint("TOPLEFT", w, "TOPLEFT", o, -o); E[3]:SetPoint("BOTTOMLEFT", w, "BOTTOMLEFT", o, -o); E[3]:SetWidth(th)
    E[4]:ClearAllPoints(); E[4]:SetPoint("TOPRIGHT", w, "TOPRIGHT", o, -o); E[4]:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", o, -o); E[4]:SetWidth(th)
    for i = 1, 4 do E[i]:Show() end
    if cw >= 180 then
      s.pill:ClearAllPoints(); s.pill:SetPoint("TOP", w, "BOTTOM", 0, 2); s.pill:SetSize(70, 15); s.pill:Show()
      s.ribT:ClearAllPoints(); s.ribT:SetPoint("CENTER", s.pill, "CENTER", 0, 0); s.ribT:Show()
    else s.pill:Hide(); s.ribT:Hide() end
  else
    for i = 1, 4 do s.edge[i]:Hide() end
    s.pill:Hide(); s.ribT:Hide()
  end
end
RG.ArcadeStamp = stamp   -- (a Mythic's paint calls it from ArcadePrismatic.lua's hook; every other card from ArcadeCardHooks)
RG.ArcadeCardHooks = RG.ArcadeCardHooks or {}
table.insert(RG.ArcadeCardHooks, function(w, card, finish) stamp(w, card, finish) end)
if RG.ArcadeRoadHooks then table.insert(RG.ArcadeRoadHooks, RG.ArcadeCardHooks[#RG.ArcadeCardHooks]) end   -- (a road card wears it too: ArcadeRoad.lua)
