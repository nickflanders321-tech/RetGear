-- Waypath+ setup wizard: three short pages on first launch (your main professions, your spec, automation and
-- extras), in the main window's look. Rerun any time with /wp setup or the button in Settings.
local _, RG = ...
local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY

local wiz
local show   -- (page navigation, defined below; the first page's choices use it)

-- ---------------------------------------------------------------------------
-- Presets: which helpers are on. Anything not listed keeps its default.
-- ---------------------------------------------------------------------------
local ALL_KEYS = {}
local function allKeys() if #ALL_KEYS == 0 then for _, o in ipairs(RG.OPTIONS) do ALL_KEYS[#ALL_KEYS + 1] = o.key end end return ALL_KEYS end
RG.PRESETS = {
  full = { label = "Full guidance", desc = "Everything on: route, arrow, auto quests, reminders and alerts. Best while you learn the game.", off = {} },
  balanced = { label = "Balanced", desc = "All the help, less chatter: no fight reports in chat, no quest-mob pings, fewer pop-ups.",
    off = { "nameplateAlert", "levelBanner", "wellFed" } },
  cardsonly = { label = "Cards only", desc = "No guide and no helpers: just the trading cards, packs and Arena. Turn it off any time in Settings or with /wp cardsonly off.", off = {}, cards = true },
  minimal = { label = "Minimal", desc = "Tracker, tooltips and vendor safety only. You drive; Waypath+ stays quiet.",
    on = { "tracker", "tooltip", "upgradeToast", "sellJunk", "autoRepair", "profitWatch", "autoScan", "minimap", "arrow", "bagReminder", "rewardPicker", "healSet" } },
}
function RG.ApplyPreset(name)
  local p = RG.PRESETS[name]
  if not p then return end
  for _, k in ipairs(allKeys()) do
    if p.on then RG.db[k] = false else RG.db[k] = nil end
  end
  RG.db.cardsOnly = p.cards and true or nil
  for _, k in ipairs(p.on or {}) do RG.db[k] = true end
  for _, k in ipairs(p.off or {}) do RG.db[k] = false end
  RG.db.preset = name
end

-- Professions you plan to level switch their reminders and plans on or off.
local PROF_KEYS = {
  Mining = { "mineReminder", "oreAlert" },
  Herbalism = { "herbAlert" },
  Cooking = { "campReminder", "wellFed" },
}
local function applyPlan(plan)
  -- every profession gets its answer, the ones left unticked too (as the wizard showed them), so nothing falls back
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

-- ---------------------------------------------------------------------------
-- The look: the main window's (a dark brown sheet with a brass edge, Marcellus titles, Cinzel labels, Inter text)
-- ---------------------------------------------------------------------------
local FDIR = "Interface\\AddOns\\Waypath\\Media\\Fonts\\"
local F_DISP, F_HEAD, F_SEMI, F_BODY = FDIR .. "Marcellus-Regular.ttf", FDIR .. "Cinzel-SemiBold.ttf", FDIR .. "Inter-Medium.ttf", FDIR .. "Inter-Regular.ttf"
local MEDIA = "Interface\\AddOns\\Waypath\\Media\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local W, H, PAD = 600, 560, 28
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
  b.t = fs(b, F_DISP, 14, main and { 0.102, 0.078, 0.031 } or T.subT, "CENTER"); b.t:SetPoint("CENTER", 0, 0); b.t:SetText(label)
  if main then box(b, { T.gold[1], T.gold[2], T.gold[3], 1 }, { T.gold[1], T.gold[2], T.gold[3], 1 }) else box(b, T.raised, T.edge) end
  local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 1, 1, 0.07)
  return b
end
-- a box you pick (a profession, a spec): the picked one a shade lighter with a brass edge
local function tile(parent, w, h, icon, title, sub, onClick)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(w, h)
  local x = 12
  if icon then
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(h - 16, h - 16); b.icon:SetPoint("LEFT", 8, 0)
    b.icon:SetTexture(icon); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    x = h
  end
  b.title = fs(b, F_SEMI, 13, pal().ink); b.title:SetText(title)
  b.sub = fs(b, F_BODY, 11, pal().dim); b.sub:SetText(sub or "")
  if sub ~= nil then
    b.title:SetPoint("BOTTOMLEFT", b, "LEFT", x, 1); b.sub:SetPoint("TOPLEFT", b, "LEFT", x, -2)
  else b.title:SetPoint("LEFT", x, 0) end
  local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1); hl:SetColorTexture(1, 1, 1, 0.05)
  b.select = function(on, off)
    local T = pal()
    if on then box(b, T.pick, { T.gold[1], T.gold[2], T.gold[3], 1 }) else box(b, { 0, 0, 0, 0 }, T.line) end
    local c = on and T.title or (off and T.mute or T.ink)
    b.title:SetTextColor(c[1], c[2], c[3], 1)
    if b.icon then b.icon:SetDesaturated(off and true or false); b.icon:SetAlpha(off and 0.5 or 1) end
    b:SetEnabled(not off)
  end
  b:SetScript("OnClick", function() onClick(); click() end)
  b.select(false)
  return b
end
-- a switch on a line: its name, a line about it, and a box at the right (filled with a tick when on)
local function toggle(parent, w, title, sub, get, set)
  local T = pal()
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, 44)
  b.title = fs(b, F_SEMI, 13, T.ink); b.title:SetPoint("TOPLEFT", 0, -6); b.title:SetText(title)
  b.sub = fs(b, F_BODY, 11, T.dim); b.sub:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -3); b.sub:SetWidth(w - 50); b.sub:SetWordWrap(false); b.sub:SetText(sub)
  b.box = CreateFrame("Frame", nil, b, "BackdropTemplate"); b.box:SetSize(18, 18); b.box:SetPoint("RIGHT", -4, 0)
  b.tick = b.box:CreateTexture(nil, "OVERLAY"); b.tick:SetSize(14, 14); b.tick:SetPoint("CENTER", 0, 0); b.tick:SetTexture(MEDIA .. "Check"); b.tick:SetVertexColor(0.1, 0.07, 0.03, 1)
  local rule = b:CreateTexture(nil, "BORDER"); rule:SetHeight(1); rule:SetPoint("BOTTOMLEFT", 0, 0); rule:SetPoint("BOTTOMRIGHT", 0, 0); rule:SetColorTexture(T.line[1], T.line[2], T.line[3], 1)
  local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", -6, 0); hl:SetPoint("BOTTOMRIGHT", 6, 1); hl:SetColorTexture(1, 1, 1, 0.04)
  b.refresh = function()
    local on = get() and true or false
    local P = pal()
    if on then box(b.box, { P.gold[1], P.gold[2], P.gold[3], 1 }, { P.gold[1], P.gold[2], P.gold[3], 1 }) else box(b.box, P.bg, P.edge) end
    b.tick:SetShown(on)
  end
  b:SetScript("OnClick", function() set(not get()); b.refresh(); click() end)
  return b
end
local function label(parent, text, y)
  local l = fs(parent, F_HEAD, 11, pal().gold); l:SetPoint("TOPLEFT", 0, y); l:SetText(text:upper())
  return l
end

-- ---------------------------------------------------------------------------
-- Pages: your main professions, your spec (main and 2nd), automation and extras
-- ---------------------------------------------------------------------------
local pages, page = {}, 1
local plan = {}
local function newPage(title, sub)
  local p = CreateFrame("Frame", nil, wiz)
  p:SetPoint("TOPLEFT", PAD, -64); p:SetPoint("BOTTOMRIGHT", -PAD, 64)
  p.title = fs(p, F_DISP, 22, pal().ink); p.title:SetPoint("TOPLEFT", 0, 0); p.title:SetText(title)
  p.sub = fs(p, F_BODY, 12, pal().dim); p.sub:SetPoint("TOPLEFT", 0, -32); p.sub:SetWidth(W - 2 * PAD); p.sub:SetText(sub or "")
  p.refreshers = {}
  pages[#pages + 1] = p
  p:Hide()
  return p
end
local function refresh(p) for _, r in ipairs(p.refreshers) do r() end end
local CW = W - 2 * PAD

local function buildPages()
  -- 1. Main professions (Cooking, Fishing and First Aid are everyone's)
  local p1 = newPage("Your main professions", "Pick two. Cooking, Fishing and First Aid are guided for everyone.")
  local mains = {}
  for _, pr in ipairs(RG.PROFESSION_LIST) do if not SIDE[pr] then mains[#mains + 1] = pr end end
  local KIND = { gather = "gathering", craft = "crafting" }
  local tw, th = math.floor((CW - 12) / 2), 48
  local function planned(pr)
    if RG.Skill(pr) then return not (RG.db.profIgnore and RG.db.profIgnore[pr]) end
    if learnedMains() >= 2 then return false end   -- (two learned: they're the two)
    if plan[pr] ~= nil then return plan[pr] end
    return RG.Plans(pr)
  end
  -- two at most, as the game allows: a third waits until you untick one
  local full = fs(p1, F_BODY, 11, { 1, 0.38, 0.38 }); full:SetPoint("TOPLEFT", 0, -48)
  local function picked()
    local c = 0
    for _, pr in ipairs(mains) do if planned(pr) then c = c + 1 end end
    return c
  end
  table.insert(p1.refreshers, function() if picked() < 2 then full:SetText("") end end)
  for i, pr in ipairs(mains) do
    local P = RG.PROFESSIONS and RG.PROFESSIONS[pr] or {}
    local t
    t = tile(p1, tw, th, P.icon, pr, "", function()
      local v = not planned(pr)
      if v and picked() >= 2 then full:SetText("You have two already: untick one first."); return end
      plan[pr] = v
      RG.IgnoreProfession(pr, not v and RG.Skill(pr) ~= nil)
      refresh(p1)
    end)
    local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
    t:SetPoint("TOPLEFT", col * (tw + 12), -62 - row * (th + 8))
    table.insert(p1.refreshers, function()
      local r = RG.Skill(pr)
      t.sub:SetText(r and ("learned  ·  " .. r) or (KIND[P.kind] or "crafting"))
      t.select(planned(pr))
    end)
  end

  -- 2. Spec: what you level as, and a 2nd spec to collect gear for (each spec says its role)
  local p2 = newPage("Your spec", "Gear scores and the gear guide follow your main spec.")
  local specs = RG.SpecList and RG.SpecList() or {}
  local n = math.max(1, #specs)
  local sw = math.floor((CW - (n - 1) * 8) / n)
  label(p2, "Main spec", -62)
  local mainTiles = {}
  for i, sp in ipairs(specs) do
    local t = tile(p2, sw, 48, nil, sp.name, sp.role, function()
      RG.SetMainSpec(sp.key); refresh(p2)
    end)
    t:SetPoint("TOPLEFT", (i - 1) * (sw + 8), -82)
    t:SetScript("OnEnter", function(self) if sp.stats then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(sp.name .. "  ·  " .. sp.role, 1, 1, 1); GameTooltip:AddLine(sp.stats, 0.8, 0.8, 0.8, true); GameTooltip:Show() end end)
    t:SetScript("OnLeave", function() GameTooltip:Hide() end)
    t.key = sp.key; mainTiles[#mainTiles + 1] = t
  end
  label(p2, "2nd spec", -152)
  local note = fs(p2, F_BODY, 11, pal().mute); note:SetPoint("TOPLEFT", 0, -168); note:SetWidth(CW)
  note:SetText("Dual spec opens at level 40: until then Waypath+ keeps the best pieces for it and never sells them.")
  local secondTiles = {}
  local n2 = n + 1
  local sw2 = math.floor((CW - (n2 - 1) * 8) / n2)
  local none = tile(p2, sw2, 48, nil, "None", "", function() RG.SetSecondSpec(false); RG.db.healSet = false; refresh(p2) end)
  none:SetPoint("TOPLEFT", 0, -190)
  for i, sp in ipairs(specs) do
    local t = tile(p2, sw2, 48, nil, sp.name, sp.role, function()
      RG.SetSecondSpec(sp.key); RG.db.healSet = true; refresh(p2)
    end)
    t:SetPoint("TOPLEFT", i * (sw2 + 8), -190)
    t.key = sp.key; secondTiles[#secondTiles + 1] = t
  end
  table.insert(p2.refreshers, function()
    local m = RG.MainSpecChosen and RG.MainSpecChosen() and RG.MainSpec()
    for _, t in ipairs(mainTiles) do t.select(m and m.key == t.key) end
    local s = RG.Opt("healSet") and RG.SecondSpec and RG.SecondSpec()
    none.select(not s)
    for _, t in ipairs(secondTiles) do
      local isMain = RG.MainSpec and RG.MainSpec() and RG.MainSpec().key == t.key
      t.select(s and s.key == t.key and not isMain, isMain)
    end
  end)

  -- 3. Automation and extras
  local p3 = newPage("Automation and extras", "What Waypath+ does for you. Every switch is in Settings too.")
  local y = -64
  label(p3, "Automation", y); y = y - 18
  local function row(key, title, sub, also)
    local t = toggle(p3, CW, title, sub, function() return RG.Opt(key) end, function(v) RG.db[key] = v; if also then RG.db[also] = v end end)
    t:SetPoint("TOPLEFT", 0, y); y = y - 46
    table.insert(p3.refreshers, t.refresh)
  end
  row("autoQuest", "Accept and turn in quests", "Hold Shift at a quest giver to pause. Skips grey quests and ones that cost gold.")
  row("autoReward", "Pick the quest reward when the choice is clear", "Your upgrade first, then the best vendor price.")
  row("autoArrow", "The arrow follows your next step", "It never moves a pin you placed yourself.")
  row("sellJunk", "Sell grey junk and repair at vendors", "Anything worth more on the Auction House is kept.", "autoRepair")
  y = y - 10
  label(p3, "Extras", y); y = y - 18
  row("profitWatch", "Protect items worth more on the AH", "A coin on the bag slot, kept out of junk sales, a warning at vendors.")
  row("groupDuties", "Group helper", "In a party: buffs, dispels, \"dying\" alerts, shared quests and LFG posts.", "groupAlerts")
end

-- ---------------------------------------------------------------------------
-- Frame and navigation
-- ---------------------------------------------------------------------------
show = function(i)
  if page == 1 and i > 1 then applyPlan(plan) end
  page = i
  for k, p in ipairs(pages) do
    p:SetShown(k == i)
    if k == i then refresh(p) end
  end
  wiz.back:SetShown(i > 1)
  wiz.next.t:SetText(i == #pages and "Done" or "Next")
  wiz.step:SetText(("Step " .. i .. " of " .. #pages):upper())
  local T = pal()
  for k, d in ipairs(wiz.dots) do
    local c = k == i and T.gold or T.edge
    d:SetVertexColor(c[1], c[2], c[3], 1)
  end
end
local function finish(open)
  applyPlan(plan)
  RG.db.welcomed = true; RG.db.setupDone = true
  wiz:Hide()
  if RG.RefreshTracker then RG.RefreshTracker() end
  if RG.MinimapButton then RG.MinimapButton() end
  if open and RG.ToggleUI then RG.ToggleUI() end
  -- the short tour, once, right after setup (/wp tour shows it again)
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
    local T = pal()
    wiz = CreateFrame("Frame", "WaypathSetup", UIParent, "BackdropTemplate")
    wiz:SetSize(W, H); wiz:SetPoint("CENTER", 0, 40); wiz:SetFrameStrata("DIALOG"); wiz:SetClampedToScreen(true)
    wiz:SetMovable(true); wiz:EnableMouse(true); wiz:RegisterForDrag("LeftButton")
    wiz:SetScript("OnDragStart", wiz.StartMoving); wiz:SetScript("OnDragStop", wiz.StopMovingOrSizing)
    tinsert(UISpecialFrames, "WaypathSetup")
    box(wiz, T.bg, T.frame, true)
    -- the top bar: the name, the step, the close button
    local head = fs(wiz, F_DISP, 17, T.title); head:SetPoint("TOPLEFT", PAD, -16); head:SetText("Waypath+ Setup")
    wiz.step = fs(wiz, F_HEAD, 10, T.mute, "RIGHT"); wiz.step:SetPoint("TOPRIGHT", -58, -20)
    local close = CreateFrame("Button", nil, wiz, "BackdropTemplate"); close:SetSize(24, 24); close:SetPoint("TOPRIGHT", -18, -12)
    box(close, T.raised, T.edge)
    close.t = fs(close, F_DISP, 14, T.subT, "CENTER"); close.t:SetPoint("CENTER", 0, 0); close.t:SetText("x")
    close:SetScript("OnClick", function() finish(false) end)
    hairline(wiz, -48)
    -- the foot: back, the dots, next
    local foot = hairline(wiz, -(H - 60))
    foot:ClearAllPoints(); foot:SetPoint("BOTTOMLEFT", wiz, "BOTTOMLEFT", 2, 60); foot:SetPoint("BOTTOMRIGHT", wiz, "BOTTOMRIGHT", -2, 60)
    wiz.back = button(wiz, "Back", false, 110); wiz.back:SetPoint("BOTTOMLEFT", PAD, 16)
    wiz.next = button(wiz, "Next", true, 130); wiz.next:SetPoint("BOTTOMRIGHT", -PAD, 16)
    wiz.back:SetScript("OnClick", function() if page > 1 then show(page - 1); click() end end)
    wiz.next:SetScript("OnClick", function() click(); if page < #pages then show(page + 1) else finish(true) end end)
    buildPages()
    wiz.dots = {}
    for i = 1, #pages do
      local d = wiz:CreateTexture(nil, "OVERLAY"); d:SetSize(8, 8); d:SetTexture(MEDIA .. "Disc")
      d:SetPoint("BOTTOM", wiz, "BOTTOM", (i - (#pages + 1) / 2) * 16, 27)
      wiz.dots[i] = d
    end
  end
  plan = {}
  for k, v in pairs(RG.db.plan or {}) do plan[k] = v end
  page = 1
  wiz:Show(); show(1)
  if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.IG_QUEST_LOG_OPEN or 844) end
end
-- First launch shows the wizard instead of the old welcome card.
RG.ShowWelcome = RG.ShowSetup

local base = SlashCmdList.WAYPATH
SlashCmdList.WAYPATH = function(msg)
  local cmd = (msg or ""):match("^%s*(%S+)")
  if cmd and (cmd:lower() == "setup" or cmd:lower() == "wizard") then RG.ShowSetup() return end
  return base(msg)
end
