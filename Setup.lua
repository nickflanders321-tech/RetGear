-- Waypath+ setup: one screen on first launch (the user's pick of 2026-12-05). Your character (main spec, 2nd spec, two
-- main professions), how the guide leads you (Ordered Guide, Zone Quests, My Quest Log) and the look and helpers, side
-- by side, with one Start button. Each choice takes effect as you make it, so the tracker behind it changes with you.
-- Rerun any time with /wp setup or from Settings, This character; every choice is in Settings too.
local _, RG = ...

local wiz

-- Professions you plan to level switch their reminders and plans on or off.
local PROF_KEYS = {
  Mining = { "mineReminder", "oreAlert" },
  Herbalism = { "herbAlert" },
  Cooking = { "campReminder", "wellFed" },
}
local function applyPlan(plan)
  -- every profession gets its answer, the ones left unticked too (as the setup showed them), so nothing falls back
  -- to the old default below
  for prof in pairs(RG.PROFESSIONS or {}) do
    if plan[prof] == nil then plan[prof] = RG.Plans(prof) and true or false end
  end
  RG.db.plan = plan
  for prof, keys in pairs(PROF_KEYS) do
    if not RG.Plans(prof) then for _, k in ipairs(keys) do RG.db[k] = false end end
  end
end
-- Does this character level the profession? Yes if it knows it, or if setup says so.
-- (Plans saved before every profession was in the guide only had these five, on by default. A plan that names any
-- other profession is a newer one: what it leaves out wasn't picked. Mining came back on for a character that had
-- picked Leatherworking and Skinning.)
local LEGACY = { Mining = true, Blacksmithing = true, Fishing = true, Cooking = true, ["First Aid"] = true }
local function oldPlan(plan)
  if next(plan) == nil then return false end   -- (an empty plan: nothing was picked)
  for k in pairs(plan) do if not LEGACY[k] then return false end end
  return true
end
-- the main professions this character has learned (the game allows two)
local function learnedMains()
  local n = 0
  for name in pairs(RG.Professions and RG.Professions() or {}) do
    local P = RG.PROFESSIONS and RG.PROFESSIONS[name]
    if P and P.kind ~= "secondary" then n = n + 1 end
  end
  return n
end
-- Cooking, Fishing and First Aid: everyone levels them (no slot needed), so they're never asked about
local SIDE = { Cooking = true, Fishing = true, ["First Aid"] = true }
function RG.Plans(prof)
  if RG.db and RG.db.profIgnore and RG.db.profIgnore[prof] then return false end
  if SIDE[prof] then return true end
  if RG.Skill and RG.Skill(prof) then return true end
  -- two main professions learned: no room for a third, whatever an older plan says
  if learnedMains() >= 2 then return false end
  local plan = RG.db and RG.db.plan
  if plan and plan[prof] ~= nil then return plan[prof] and true or false end
  if plan and not oldPlan(plan) then return false end
  return LEGACY[prof] and (plan ~= nil or RG.IsClass("PALADIN")) or false
end
-- the main professions, in the guide's order (Cooking, Fishing and First Aid aren't picked: they're everyone's)
local function mainProfs()
  local out = {}
  for _, pr in ipairs(RG.PROFESSION_LIST or {}) do if not SIDE[pr] then out[#out + 1] = pr end end
  return out
end
--- A main profession this character levels (the setup's tick, and Settings, This character).
function RG.ProfPlanned(prof) return RG.Plans(prof) end
--- Tick or untick a main profession: two at most, as the game allows. A learned one unticked is left alone by the
--- guide. Returns false and why when it can't.
function RG.SetProfPlanned(prof, on)
  if on and not RG.Plans(prof) then
    local c = 0
    for _, p in ipairs(mainProfs()) do if RG.Plans(p) then c = c + 1 end end
    if c >= 2 then return false, "You have two already: untick one first." end
  end
  local plan = {}
  for k, v in pairs(RG.db.plan or {}) do plan[k] = v end
  plan[prof] = on and true or false
  if RG.IgnoreProfession then RG.IgnoreProfession(prof, (not on) and RG.Skill(prof) ~= nil) end
  applyPlan(plan)
  if RG.Touch then RG.Touch() end
  return true
end

-- ---------------------------------------------------------------------------
-- The look: the main window's (a dark brown sheet with a brass edge, Marcellus titles, Cinzel labels, Inter text)
-- ---------------------------------------------------------------------------
local FDIR = "Interface\\AddOns\\Waypath\\Media\\Fonts\\"
local F_DISP, F_HEAD, F_SEMI, F_BODY = FDIR .. "Marcellus-Regular.ttf", FDIR .. "Cinzel-SemiBold.ttf", FDIR .. "Inter-Medium.ttf", FDIR .. "Inter-Regular.ttf"
local MEDIA = "Interface\\AddOns\\Waypath\\Media\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"
-- (three columns: your character is the widest, so every profession's name fits beside its icon)
local PAD, GAP, COL1, COL2, COL3 = 24, 22, 272, 236, 250
local W, H = 2 * PAD + COL1 + COL2 + COL3 + 2 * GAP, 620
-- (the main window's palette, UI.lua's T; these if it isn't there)
local FALLBACK = { bg = { 0.071, 0.051, 0.035, 1 }, panel = { 0.122, 0.086, 0.051, 1 }, raised = { 0.227, 0.153, 0.086, 1 },
  edge = { 0.42, 0.32, 0.15, 1 }, line = { 0.227, 0.165, 0.086, 1 }, gold = { 0.847, 0.71, 0.416 }, ink = { 0.949, 0.918, 0.847 },
  text = { 0.85, 0.8, 0.7 }, dim = { 0.69, 0.62, 0.48 }, mute = { 0.604, 0.541, 0.416 }, title = { 0.96, 0.82, 0.45 },
  subT = { 0.918, 0.82, 0.623 }, pick = { 0.165, 0.114, 0.063, 1 }, frame = { 0.66, 0.52, 0.25, 1 } }
local function pal() return (RG.UIKit and RG.UIKit.T) or FALLBACK end
local function fs(parent, path, size, color, justify)
  local f = parent:CreateFontString(nil, "OVERLAY")
  if not f:SetFont(path, size, "") then f:SetFont("Fonts\\FRIZQT__.TTF", size, "") end
  local c = color or pal().text
  f:SetTextColor(c[1], c[2], c[3], 1)
  f:SetJustifyH(justify or "LEFT"); f:SetJustifyV("TOP")
  return f
end
local function box(f, bg, edge, thick)
  if not f.SetBackdrop then Mixin(f, BackdropTemplateMixin) end
  f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = thick and 2 or 1 })
  f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
  f:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4] or 1)
end
local function hairline(parent, y)
  local t = parent:CreateTexture(nil, "ARTWORK"); t:SetHeight(1)
  t:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y); t:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, y)
  local c = pal().line; t:SetColorTexture(c[1], c[2], c[3], 1)
  return t
end
local function click() if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115) end end
-- a button: the main one filled with brass, the others brown with a brass edge
local function button(parent, label, main, w)
  local T = pal()
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(w or 120, 30)
  b.t = fs(b, F_DISP, 15, main and { 0.102, 0.078, 0.031 } or T.subT, "CENTER"); b.t:SetPoint("CENTER", 0, 0); b.t:SetText(label)
  if main then box(b, { T.gold[1], T.gold[2], T.gold[3], 1 }, { T.gold[1], T.gold[2], T.gold[3], 1 }) else box(b, T.raised, T.edge) end
  local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 1, 1, 0.07)
  return b
end
-- a column's label, a hairline running on from it
local function colLabel(parent, text, x, y, w)
  local l = fs(parent, F_HEAD, 11, pal().gold); l:SetPoint("TOPLEFT", x, y); l:SetText(text:upper())
  local t = parent:CreateTexture(nil, "ARTWORK"); t:SetHeight(1)
  t:SetPoint("LEFT", l, "RIGHT", 10, 0); t:SetWidth(math.max(10, w - (l:GetStringWidth() or 80) - 10))
  local c = pal().gold; t:SetColorTexture(c[1], c[2], c[3], 0.35)
  return l
end
-- a small label over a control
local function small(parent, text, x, y)
  local l = fs(parent, F_HEAD, 9.5, pal().mute); l:SetPoint("TOPLEFT", x, y); l:SetText(text:upper())
  return l
end
-- a box you pick: the picked one a shade lighter with a brass edge
local function pickBox(b, on, off)
  local T = pal()
  if on then box(b, T.pick, { T.gold[1], T.gold[2], T.gold[3], 1 }) else box(b, { 0, 0, 0, 0 }, T.line) end
  if b.title then local c = on and T.title or (off and T.mute or T.ink); b.title:SetTextColor(c[1], c[2], c[3], 1) end
end
-- one of a few, side by side, as wide as the column (a spec, a 2nd spec)
local function seg(parent, x, y, w)
  local s = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  s:SetPoint("TOPLEFT", x, y); s:SetSize(w, 30)
  box(s, { 0.09, 0.063, 0.039, 1 }, pal().line)
  s.btns = {}
  s.fill = function(opts, cur, onPick)
    local n = #opts
    local bw = math.floor((w - 4 - (n - 1) * 2) / math.max(1, n))
    for i, o in ipairs(opts) do
      local b = s.btns[i]
      if not b then
        b = CreateFrame("Button", nil, s, "BackdropTemplate")
        b.title = fs(b, F_SEMI, 12, pal().ink, "CENTER"); b.title:SetPoint("CENTER", 0, 0)
        local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.06)
        s.btns[i] = b
      end
      b:SetSize(bw, 26); b:ClearAllPoints(); b:SetPoint("LEFT", s, "LEFT", 2 + (i - 1) * (bw + 2), 0)
      b.title:SetText(o[2])
      local picked = o[1] == cur
      if picked then box(b, pal().raised, { pal().gold[1], pal().gold[2], pal().gold[3], 1 }) else box(b, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }) end
      local c = picked and pal().title or pal().dim
      b.title:SetTextColor(c[1], c[2], c[3], 1)
      local v = o[1]
      b:SetScript("OnClick", function() click(); onPick(v) end)
      b:Show()
    end
    for i = #opts + 1, #s.btns do s.btns[i]:Hide() end
  end
  return s
end
-- a switch on a line: its name, and a pill at the right (gold when on), as in Settings
local function switch(parent, x, y, w, title, get, set, refreshers)
  local T = pal()
  local b = CreateFrame("Button", nil, parent)
  b:SetPoint("TOPLEFT", x, y); b:SetSize(w, 30)
  b.title = fs(b, F_SEMI, 12.5, T.ink); b.title:SetPoint("LEFT", 0, 0); b.title:SetWidth(w - 48); b.title:SetWordWrap(false); b.title:SetText(title)
  b.sw = CreateFrame("Frame", nil, b); b.sw:SetSize(34, 18); b.sw:SetPoint("RIGHT", 0, 0)
  b.knob = CreateFrame("Frame", nil, b.sw); b.knob:SetSize(12, 12)
  local rule = b:CreateTexture(nil, "BORDER"); rule:SetHeight(1); rule:SetPoint("BOTTOMLEFT", 0, 0); rule:SetPoint("BOTTOMRIGHT", 0, 0); rule:SetColorTexture(T.line[1], T.line[2], T.line[3], 1)
  local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", -6, 0); hl:SetPoint("BOTTOMRIGHT", 6, 1); hl:SetColorTexture(1, 1, 1, 0.04)
  local function refresh()
    local on, P = get() and true or false, pal()
    if on then RG.Round(b.sw, P.gold[1], P.gold[2], P.gold[3], 1, 9); RG.Round(b.knob, 0.102, 0.078, 0.031, 1, 6)
    else RG.Round(b.sw, 0.227, 0.188, 0.125, 1, 9); RG.Round(b.knob, P.dim[1], P.dim[2], P.dim[3], 1, 6) end
    b.knob:ClearAllPoints(); b.knob:SetPoint(on and "RIGHT" or "LEFT", b.sw, on and "RIGHT" or "LEFT", on and -3 or 3, 0)
  end
  b:SetScript("OnClick", function() set(not get()); refresh(); click() end)
  refreshers[#refreshers + 1] = refresh
  return b
end

-- ---------------------------------------------------------------------------
-- The screen
-- ---------------------------------------------------------------------------
local refreshers = {}
local function refresh() for _, r in ipairs(refreshers) do r() end end
local GUIDES = {
  { "guide", "Ordered Guide", "Every step of the route, zone by zone. The tracker shows the route and the arrow follows it." },
  { "zone", "Zone Quests", "One zone's route: the zone you're in, or one you pick at the top of the tracker." },
  { "log", "My Quest Log", "Only the quests you have; new ones join as you pick them up." },
}
local HELPERS = {
  { "autoQuest", "Accept and hand in quests" },
  { "autoReward", "Pick quest rewards", "rewardPicker" },
  { "autoArrow", "Arrow follows my step" },
  { "sellJunk", "Sell junk and repair", "autoRepair" },
  { "profitWatch", "Protect items worth more" },
  { "groupDuties", "Group helper", "groupAlerts" },
}

local function build()
  local T = pal()
  wiz = CreateFrame("Frame", "WaypathSetup", UIParent, "BackdropTemplate")
  wiz:SetSize(W, H); wiz:SetPoint("CENTER", 0, 30); wiz:SetFrameStrata("DIALOG"); wiz:SetClampedToScreen(true)
  wiz:SetMovable(true); wiz:EnableMouse(true); wiz:RegisterForDrag("LeftButton")
  wiz:SetScript("OnDragStart", wiz.StartMoving); wiz:SetScript("OnDragStop", wiz.StopMovingOrSizing)
  tinsert(UISpecialFrames, "WaypathSetup")
  box(wiz, T.bg, T.frame, true)
  -- the top bar: the name, who it's for, the close button
  local head = fs(wiz, F_DISP, 18, T.title); head:SetPoint("TOPLEFT", PAD, -15); head:SetText("Waypath+ Setup")
  wiz.who = fs(wiz, F_HEAD, 10, T.mute, "RIGHT"); wiz.who:SetPoint("TOPRIGHT", -54, -19)
  local close = CreateFrame("Button", nil, wiz, "BackdropTemplate"); close:SetSize(24, 24); close:SetPoint("TOPRIGHT", -16, -12)
  box(close, T.raised, T.edge)
  close.t = fs(close, F_DISP, 14, T.subT, "CENTER"); close.t:SetPoint("CENTER", 0, 0); close.t:SetText("x")
  wiz.close = close
  hairline(wiz, -48)
  local x1, x2, x3, top = PAD, PAD + COL1 + GAP, PAD + COL1 + GAP + COL2 + GAP, -66

  -- 1. Your character: the spec you level as, a 2nd spec to collect gear for, your two main professions
  colLabel(wiz, "Your character", x1, top, COL1)
  small(wiz, "Main spec", x1, top - 26)
  local mainSeg = seg(wiz, x1, top - 42, COL1)
  small(wiz, "2nd spec", x1, top - 84)
  local secondSeg = seg(wiz, x1, top - 100, COL1)
  local profLabel = small(wiz, "Main professions  ·  pick two", x1, top - 142)
  local full = fs(wiz, F_BODY, 11, { 1, 0.42, 0.38 }); full:SetPoint("TOPLEFT", x1, top - 158 - 5 * 40 - 4); full:SetWidth(COL1)
  local profTiles = {}
  local tw = math.floor((COL1 - 6) / 2)
  for i, pr in ipairs(mainProfs()) do
    local P = RG.PROFESSIONS and RG.PROFESSIONS[pr] or {}
    local b = CreateFrame("Button", nil, wiz, "BackdropTemplate")
    b:SetSize(tw, 34)
    b:SetPoint("TOPLEFT", x1 + ((i - 1) % 2) * (tw + 6), top - 158 - math.floor((i - 1) / 2) * 40)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(22, 22); b.icon:SetPoint("LEFT", 6, 0)
    b.icon:SetTexture(P.icon or 134400); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.title = fs(b, F_SEMI, 11.5, T.ink); b.title:SetPoint("LEFT", b.icon, "RIGHT", 7, 0); b.title:SetWidth(tw - 41); b.title:SetWordWrap(false); b.title:SetText(pr)
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 1, 1, 0.05)
    b:SetScript("OnClick", function()
      local ok, why = RG.SetProfPlanned(pr, not RG.Plans(pr))
      full:SetText(ok and "" or (why or ""))
      click(); refresh()
    end)
    b:SetScript("OnEnter", function(self)
      local r = RG.Skill and RG.Skill(pr)
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(pr, 1, 1, 1)
      if r then GameTooltip:AddLine("Learned: " .. r, 0.8, 0.8, 0.8) end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    profTiles[#profTiles + 1] = b
    refreshers[#refreshers + 1] = function() pickBox(b, RG.Plans(pr)) end
  end
  local side = fs(wiz, F_BODY, 11, T.mute); side:SetPoint("TOPLEFT", x1, top - 158 - 5 * 40 - 20); side:SetWidth(COL1)
  side:SetText("Cooking, Fishing and First Aid are guided for everyone.")
  refreshers[#refreshers + 1] = function()
    local specs = RG.SpecList and RG.SpecList() or {}
    local m = RG.MainSpec and RG.MainSpec()
    local opts, opts2 = {}, { { "none", "None" } }
    for _, s in ipairs(specs) do
      opts[#opts + 1] = { s.key, s.name }
      if not (m and m.key == s.key) then opts2[#opts2 + 1] = { s.key, s.name } end
    end
    mainSeg.fill(opts, (RG.MainSpecChosen and RG.MainSpecChosen() and m) and m.key or nil, function(v) RG.SetMainSpec(v); refresh() end)
    local cur2 = RG.Opt("healSet") and RG.SecondSpecActive and RG.SecondSpecActive()
    secondSeg.fill(opts2, cur2 and cur2.key or "none", function(v)
      if v == "none" then RG.SetSecondSpec(nil); RG.db.healSet = false else RG.SetSecondSpec(v); RG.db.healSet = true end
      refresh()
    end)
    mainSeg:SetShown(#specs > 1); secondSeg:SetShown(#specs > 1)
  end
  profLabel:Show()

  -- 2. The guide: what the tracker follows (the tracker behind this window changes as you pick)
  colLabel(wiz, "The guide", x2, top, COL2)
  for i, g in ipairs(GUIDES) do
    local b = CreateFrame("Button", nil, wiz, "BackdropTemplate")
    b:SetSize(COL2, 100); b:SetPoint("TOPLEFT", x2, top - 26 - (i - 1) * 108)
    b.title = fs(b, F_DISP, 16, T.ink); b.title:SetPoint("TOPLEFT", 14, -12); b.title:SetText(g[2])
    b.sub = fs(b, F_BODY, 11.5, T.dim); b.sub:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -6); b.sub:SetWidth(COL2 - 28); b.sub:SetText(g[3])
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 1, 1, 0.05)
    b:SetScript("OnClick", function() if RG.SetRouteMode then RG.SetRouteMode(g[1], true) end; click(); refresh() end)
    refreshers[#refreshers + 1] = function() pickBox(b, (RG.RouteMode and RG.RouteMode()) == g[1]) end
  end
  local hint = fs(wiz, F_BODY, 11, T.mute); hint:SetPoint("TOPLEFT", x2, top - 26 - 3 * 108 - 2); hint:SetWidth(COL2)
  hint:SetText("The menu at the top of the tracker switches any time.")

  -- 3. Look and help: the accent, the text size, and what Waypath+ does for you
  colLabel(wiz, "Look and help", x3, top, COL3)
  small(wiz, "Accent colour", x3, top - 26)
  local discs = {}
  for i, key in ipairs(RG.ACCENT_ORDER or {}) do
    local a = RG.ACCENTS and RG.ACCENTS[key]
    if a then
      local b = CreateFrame("Button", nil, wiz)
      b:SetSize(30, 30); b:SetPoint("TOPLEFT", x3 + (i - 1) * 34 - 4, top - 40)
      b.ring = b:CreateTexture(nil, "ARTWORK"); b.ring:SetSize(30, 30); b.ring:SetPoint("CENTER"); b.ring:SetTexture(MEDIA .. "Ring")
      b.disc = b:CreateTexture(nil, "OVERLAY"); b.disc:SetSize(20, 20); b.disc:SetPoint("CENTER"); b.disc:SetTexture(MEDIA .. "Disc"); b.disc:SetVertexColor(a[2], a[3], a[4], 1)
      b:SetScript("OnClick", function() if RG.SetAccent then RG.SetAccent(key, true) end; click(); refresh() end)
      b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(a[1], 1, 1, 1); GameTooltip:Show() end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      discs[#discs + 1] = b
      refreshers[#refreshers + 1] = function()
        local P = pal()
        b.ring:SetVertexColor(P.text[1], P.text[2], P.text[3], 1); b.ring:SetShown((RG.db.accent or "brass") == key)
      end
    end
  end
  small(wiz, "Text size", x3, top - 84)
  local sl = CreateFrame("Slider", nil, wiz)
  sl:SetOrientation("HORIZONTAL"); sl:EnableMouse(true); sl:SetSize(180, 18); sl:SetPoint("TOPLEFT", x3, top - 102)
  sl.track = sl:CreateTexture(nil, "BACKGROUND"); sl.track:SetHeight(4); sl.track:SetPoint("LEFT"); sl.track:SetPoint("RIGHT"); sl.track:SetColorTexture(T.line[1], T.line[2], T.line[3], 1)
  sl.thumb = sl:CreateTexture(nil, "OVERLAY"); sl.thumb:SetTexture(MEDIA .. "Disc"); sl.thumb:SetSize(14, 14); sl.thumb:SetVertexColor(T.gold[1], T.gold[2], T.gold[3], 1)
  sl:SetThumbTexture(sl.thumb)
  sl.fill = sl:CreateTexture(nil, "ARTWORK"); sl.fill:SetHeight(4); sl.fill:SetPoint("LEFT", sl.track, "LEFT", 0, 0); sl.fill:SetPoint("RIGHT", sl.thumb, "CENTER", 0, 0); sl.fill:SetColorTexture(T.gold[1], T.gold[2], T.gold[3], 1)
  sl:SetMinMaxValues(90, 170); sl:SetValueStep(10); if sl.SetObeyStepOnDrag then sl:SetObeyStepOnDrag(true) end
  local slVal = fs(wiz, F_SEMI, 13, T.gold, "RIGHT"); slVal:SetPoint("LEFT", sl, "RIGHT", 10, 0); slVal:SetWidth(52)
  sl:SetScript("OnValueChanged", function(self, v)
    if self.busy then return end
    v = math.floor(v / 10 + 0.5) * 10
    slVal:SetText(v .. "%")
  end)
  sl:SetScript("OnMouseUp", function(self)
    local v = math.floor(self:GetValue() / 10 + 0.5) * 10
    RG.db.textSize = v / 100
    if RG.RefreshUI then RG.RefreshUI() end
  end)
  refreshers[#refreshers + 1] = function()
    local v = math.floor((RG.db.textSize or 1.2) * 100 / 10 + 0.5) * 10
    sl.busy = true; sl:SetValue(v); sl.busy = false; slVal:SetText(v .. "%")
  end
  small(wiz, "Let Waypath+ help", x3, top - 142)
  for i, h in ipairs(HELPERS) do
    local key, also = h[1], h[3]
    switch(wiz, x3, top - 156 - (i - 1) * 32, COL3, h[2], function() return RG.Opt(key) end,
      function(v) RG.db[key] = v; if also then RG.db[also] = v end end, refreshers)
  end

  -- the foot: where it all lives later, and Start
  local foot = hairline(wiz, -(H - 60))
  foot:ClearAllPoints(); foot:SetPoint("BOTTOMLEFT", wiz, "BOTTOMLEFT", 2, 60); foot:SetPoint("BOTTOMRIGHT", wiz, "BOTTOMRIGHT", -2, 60)
  local note = fs(wiz, F_BODY, 11.5, T.dim); note:SetPoint("BOTTOMLEFT", PAD, 24)
  note:SetText("All of this is in Settings, and This character runs the setup again.")
  wiz.next = button(wiz, "Start", true, 140); wiz.next:SetPoint("BOTTOMRIGHT", -PAD, 15)
end

local function finish()
  -- every profession gets its answer (as today's ticks show them), so nothing falls back to the old default
  local plan = {}
  for k, v in pairs(RG.db.plan or {}) do plan[k] = v end
  applyPlan(plan)
  RG.db.welcomed = true; RG.db.setupDone = true
  wiz:Hide()
  if RG.Touch then RG.Touch() end
  if RG.RefreshTracker then RG.RefreshTracker() end
  if RG.MinimapButton then RG.MinimapButton() end
  -- the tour, once, right after the first setup (/wp tour shows it again)
  if not RG.db.tourSeen and not (RG.CardsOnly and RG.CardsOnly()) and RG.ShowTour then
    RG.db.tourSeen = true
    RG.tourDue = (GetTime and GetTime() or 0) + 3
    C_Timer.After(1.5, function() RG.ShowTour(1) end)
  end
  RG.Print("Setup saved. /wp setup runs it again; Settings has every switch.")
end

function RG.ShowSetup()
  if RG.IsAlt and RG.IsAlt() then RG.Print("This character is a bank alt. /wp char profile gives it its own full profile.") return end
  if not wiz then
    build()
    wiz.close:SetScript("OnClick", function() finish() end)
    wiz.next:SetScript("OnClick", function() click(); finish() end)
  end
  local _, class = UnitClass("player")
  local cname = class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or (UnitClass("player"))
  wiz.who:SetText(((UnitName("player") or "") .. "  ·  level " .. (UnitLevel("player") or 1) .. " " .. (cname or "")):upper())
  wiz:Show(); refresh()
  if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.IG_QUEST_LOG_OPEN or 844) end
end
-- First launch shows the setup instead of the old welcome card.
RG.ShowWelcome = RG.ShowSetup

local base = SlashCmdList.WAYPATH
SlashCmdList.WAYPATH = function(msg)
  local cmd = (msg or ""):match("^%s*(%S+)")
  if cmd and (cmd:lower() == "setup" or cmd:lower() == "wizard") then RG.ShowSetup() return end
  return base(msg)
end
