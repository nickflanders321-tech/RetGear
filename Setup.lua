-- Waypath+ setup wizard: six short pages on first launch that set Waypath+ up the
-- way you play. Rerun any time with /wp setup or the button in Settings.
local _, RG = ...
local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY

local W, H = 540, 490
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
  RG.db.plan = plan
  for prof, keys in pairs(PROF_KEYS) do
    if not RG.Plans(prof) then for _, k in ipairs(keys) do RG.db[k] = false end end
  end
end
-- Does this character level the profession? Yes if it knows it, or if setup says so.
-- (Plans saved before every profession was in the guide only had these four, on by default.)
local LEGACY = { Mining = true, Blacksmithing = true, Fishing = true, Cooking = true, ["First Aid"] = true }
function RG.Plans(prof)
  if RG.db and RG.db.profIgnore and RG.db.profIgnore[prof] then return false end
  if RG.Skill and RG.Skill(prof) then return true end
  local plan = RG.db and RG.db.plan
  if plan and plan[prof] ~= nil then return plan[prof] and true or false end
  return LEGACY[prof] and (plan ~= nil or RG.IsClass("PALADIN")) or false
end

-- ---------------------------------------------------------------------------
-- Widgets
-- ---------------------------------------------------------------------------
local function text(parent, tpl, str, w)
  local fs = RG.NewText(parent, tpl or "GameFontHighlight")
  fs:SetJustifyH("LEFT"); fs:SetJustifyV("TOP")
  if w then fs:SetWidth(w) end
  fs:SetText(str or "")
  return fs
end
local function check(parent, label, sub, getter, setter)
  local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  c:SetSize(26, 26)
  c.label = text(c, "GameFontNormal", label); c.label:SetPoint("LEFT", c, "RIGHT", 4, sub and 6 or 1)
  if sub then c.sub = text(c, "GameFontHighlightSmall", sub, W - 120); c.sub:SetPoint("TOPLEFT", c.label, "BOTTOMLEFT", 0, -2); c.sub:SetTextColor(0.75, 0.75, 0.75) end
  c.refresh = function() c:SetChecked(getter()) end
  c:SetScript("OnClick", function(self) setter(self:GetChecked() and true or false); if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856) end end)
  return c
end
-- stacks check rows from the top; each row is as tall as its own description, so a long one never runs into the next title
local function stackChecks(list, parent, y0, make)
  local y = y0
  for _, a in ipairs(list) do
    local c = make(a)
    c:SetPoint("TOPLEFT", 0, -y)
    local sh = c.sub and c.sub.GetStringHeight and c.sub:GetStringHeight()
    if type(sh) ~= "number" or sh < 10 then sh = 12 end
    y = y + math.max(34, 22 + sh) + 10
  end
  return y
end
local function choice(parent, label, desc, onPick, h)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(W - 70, h or 68)
  RG.Backdrop(b, { 0.07, 0.065, 0.06, 0.9 }, { 0.55, 0.5, 0.42, 0.85 })
  b.title = text(b, "GameFontNormal", label); b.title:SetPoint("TOPLEFT", 14, -10)
  b.desc = text(b, "GameFontHighlightSmall", desc, W - 110); b.desc:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -4); b.desc:SetTextColor(0.8, 0.8, 0.8)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetPoint("TOPLEFT", 3, -3); b.hl:SetPoint("BOTTOMRIGHT", -3, 3)
  b.hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight"); b.hl:SetBlendMode("ADD"); b.hl:SetAlpha(0.4)
  b.select = function(on)
    b:SetBackdropBorderColor(on and 0.9 or 0.4, on and 0.75 or 0.34, on and 0.42 or 0.22, 1)
    b:SetBackdropColor(on and 0.2 or 0.11, on and 0.155 or 0.098, on and 0.075 or 0.075, 1)
    RG.StyleText(b.title, on and "GameFontHighlight" or "GameFontNormal")
  end
  b:SetScript("OnClick", function() onPick(); if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115) end end)
  return b
end

-- ---------------------------------------------------------------------------
-- Pages
-- ---------------------------------------------------------------------------
local pages, page = {}, 1
local plan = {}
local function newPage(title)
  local p = CreateFrame("Frame", nil, wiz)
  p:SetPoint("TOPLEFT", 26, -36); p:SetPoint("BOTTOMRIGHT", -26, 72)
  p.title = text(p, "GameFontNormalLarge", title); p.title:SetPoint("TOPLEFT", 0, 0)
  local line = p:CreateTexture(nil, "ARTWORK"); line:SetHeight(1); line:SetPoint("TOPLEFT", 0, -24); line:SetPoint("TOPRIGHT", 0, -24); line:SetColorTexture(1, 0.82, 0, 0.3)
  p.refreshers = {}
  pages[#pages + 1] = p
  p:Hide()
  return p
end

local function buildPages()
  -- 1. Welcome: the first thing anyone sees is the one big choice. The full guide, or only the card game.
  local p1 = newPage("Welcome, " .. (UnitName("player") or "adventurer") .. "! How do you want to use Waypath+?")
  local intro = text(p1, "GameFontHighlight", "Pick one. You can switch at any time in Settings, from the minimap button's menu, or with " .. GOLD .. "/wp cardsonly|r.", W - 70)
  intro:SetPoint("TOPLEFT", 0, -36); intro:SetSpacing(3)
  local function bigChoice(y, icon, label, desc, onPick)
    local c = choice(p1, label, desc, onPick, 120)
    c:SetPoint("TOPLEFT", 0, y)
    c.title:ClearAllPoints(); c.title:SetPoint("TOPLEFT", 78, -14)
    if RG.StyleText then RG.StyleText(c.title, "GameFontNormalLarge") end
    c.desc:ClearAllPoints(); c.desc:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -6); c.desc:SetWidth(W - 70 - 96)
    local ic = c:CreateTexture(nil, "ARTWORK"); ic:SetSize(52, 52); ic:SetPoint("LEFT", 14, 0); ic:SetTexture(icon)
    if icon ~= RG.LOGO_LARGE then ic:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
    return c
  end
  local full = bigChoice(-74, RG.LOGO_LARGE, "Full Waypath+  (leveling guide and cards)",
    "The route from 1 to 60 with the arrow and tracker, quests accepted and handed in for you, gear upgrades, professions, gold and travel tips, plus the trading card game. A minute of setup follows.",
    function() show(2) end)
  local cards = bigChoice(-204, "Interface\\Icons\\INV_Misc_Ticket_Tarot_Stack_01", "Cards only  (just the card game)",
    "Only the trading cards, packs, Arena duels and the leaderboard. The guide, tracker, arrow, quest automation, tooltips and every other helper stay off. Open the cards with /wp or the minimap button.",
    function()
      RG.db.preset = "cardsonly"; RG.ApplyPreset("cardsonly"); RG.SetCardsOnly(true)
      RG.db.welcomed, RG.db.setupDone = true, true
      if wiz then wiz:Hide() end
      RG.Print("Cards only is on: /wp or the minimap button opens the cards. Settings, the minimap menu or /wp cardsonly off brings the guide back.")
      if RG.MinimapButton then pcall(RG.MinimapButton) end
      if RG.ShowArcade then RG.ShowArcade() end
    end)
  table.insert(p1.refreshers, function()
    local co = RG.CardsOnly and RG.CardsOnly()
    full.select(not co); cards.select(co and true or false)
  end)

  -- 2. Character and professions
  local p2 = newPage("Your character")
  local mainText = text(p2, "GameFontHighlight", "", W - 70); mainText:SetPoint("TOPLEFT", 0, -38)
  local mainBtn = RG.ThemeButton(p2); mainBtn:SetSize(170, 22); mainBtn:SetPoint("TOPLEFT", 0, -78); mainBtn:SetText("Make this my main")
  mainBtn:SetScript("OnClick", function() RG.db.main = RG.PlayerKey(); p2.refreshers[1]() end)
  table.insert(p2.refreshers, function()
    local isMain = RG.db.main == RG.PlayerKey()
    mainText:SetText((isMain and (GREEN .. UnitName("player") .. " is your main|r (the character your bank alts buy for).") or (GOLD .. "This character has its own profile.|r Make it your main if your bank alts should buy for it."))
      .. GREY .. " Every character has its own settings and progress.|r")
    mainBtn:SetShown(not isMain)
  end)
  local seen = text(p2, "GameFontNormal", "", W - 70); seen:SetPoint("TOPLEFT", 0, -106)
  table.insert(p2.refreshers, function()
    local d = RG.Detect()
    seen:SetText(GREY .. "Detected:|r " .. GOLD .. d.faction .. "|r " .. RG.DetectLine())
  end)
  local profHead = text(p2, "GameFontNormal", "Professions  " .. GREY .. "ticked = guided. Ones you learn later are added automatically.|r", W - 70); profHead:SetPoint("TOPLEFT", 0, -132)
  for i, pr in ipairs(RG.PROFESSION_LIST) do
    local c = check(p2, pr, nil, function() if plan[pr] ~= nil then return plan[pr] end return RG.Plans(pr) end, function(v) plan[pr] = v; RG.IgnoreProfession(pr, not v and RG.Skill(pr) ~= nil) end)
    local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
    c:SetPoint("TOPLEFT", col * (W / 2 - 30), -154 - row * 26)
    table.insert(p2.refreshers, function()
      local r = RG.Skill(pr)
      c.label:SetText(pr .. (r and (GREEN .. "  learned, " .. r .. "|r") or ""))
      c.refresh()
    end)
  end

  -- 2b. Main spec: never assumed, you pick what you level as
  local pm = newPage("What do you level as?")
  local note = text(pm, "GameFontHighlightSmall", "Pick your main spec. Gear scores, the Gear guide and reminders follow it. You can change it any time on the Spec tab.", W - 70)
  note:SetPoint("TOPLEFT", 0, -34); note:SetTextColor(0.8, 0.8, 0.8)
  local mainBtns = {}
  local specs = RG.SpecList and RG.SpecList() or {}
  local bh = #specs > 4 and 52 or 62
  for i, sp in ipairs(specs) do
    local b = choice(pm, sp.name .. "   " .. GREY .. sp.role .. "|r", sp.stats or "", function() RG.SetMainSpec(sp.key); for _, r in ipairs(pm.refreshers) do r() end end, bh - 4)
    b:SetPoint("TOPLEFT", 0, -62 - (i - 1) * bh)
    b.key = sp.key; mainBtns[#mainBtns + 1] = b
  end
  local askNote = text(pm, "GameFontNormal", "", W - 70); askNote:SetPoint("BOTTOMLEFT", 0, 4)
  table.insert(pm.refreshers, function()
    local sure = RG.MainSpecChosen and RG.MainSpecChosen()
    for _, b in ipairs(mainBtns) do b.select(sure and RG.MainSpec() and RG.MainSpec().key == b.key) end
    askNote:SetText(sure and (GREEN .. "You level as " .. RG.MainSpec().name .. ".|r") or (GOLD .. "Not picked yet.|r" .. GREY .. " Click one, or Next to decide later.|r"))
  end)

  -- 3. How you play
  local pp = newPage("How do you play?")
  local sy = -40
  -- a question and its choices (the picked one filled with the accent); a choice's third value, when given, is a line
  -- under the buttons that says what the picked one does. Buttons that don't fit on one row go on to the next.
  local function segment(question, key, opts, default)
    local q = text(pp, "GameFontNormal", question, W - 70); q:SetPoint("TOPLEFT", 0, sy)
    local bs, x, row = {}, 0, 0
    local about
    for _, o in ipairs(opts) do if o[3] then about = text(pp, "GameFontHighlightSmall", "", W - 70); about:SetTextColor(0.79, 0.75, 0.66) break end end
    -- (what the tracker follows goes through Smart.lua, and only when you click: showing the page changes nothing)
    local function pickIt(v, shown)
      if key ~= "routeStyle" then RG.db[key] = v
      elseif not shown and RG.SetRouteMode then RG.SetRouteMode(v, true) end
      for k, b in pairs(bs) do b:SetPicked(k == v) end
      if about then for _, o in ipairs(opts) do if o[1] == v then about:SetText(o[3] or "") end end end
    end
    for _, o in ipairs(opts) do
      local b = RG.ThemeButton(pp)
      b:SetText(o[2])
      local w = math.max(96, math.ceil((b.label:GetStringWidth() or (#o[2] * 7)) + 28))
      if x > 0 and x + w > W - 70 then x, row = 0, row + 1 end
      b:SetSize(w, 22); b:SetPoint("TOPLEFT", x, sy - 20 - row * 28)
      b:SetScript("OnClick", function() pickIt(o[1]) end)
      bs[o[1]] = b; x = x + w + 6
    end
    if about then about:SetPoint("TOPLEFT", 0, sy - 48 - row * 28); sy = sy - 16 end
    sy = sy - row * 28
    table.insert(pp.refreshers, function() pickIt((key == "routeStyle" and RG.RouteMode and RG.RouteMode()) or RG.db[key] or default, true) end)
    sy = sy - 62
  end
  segment("What matters most?", "goal", { { "fast", "Level fast" }, { "balanced", "Balanced" }, { "scenic", "Enjoy the zones" } }, "balanced")
  segment("Solo or with others?", "playStyle", { { "solo", "Solo only" }, { "group", "Open to dungeons and groups" } }, "solo")
  segment("Travel", "travel", { { "any", "Use boats, zeppelins and hearth" }, { "walk", "Keep travel short" } }, "any")
  segment("What to follow", "routeStyle", {
    { "guide", "Ordered guide", "The full route, zone by zone, with every step." },
    { "zone", "Zone quests", "One zone's route: the zone you're in, or one you pick at the top of the tracker." },
    { "log", "My quest log", "Only the quests you have; new ones join as you pick them up." } }, "guide")
  segment("Your role", "role", { { "dps", "Damage" }, { "tank", "Tank" }, { "heal", "Healer" } }, "dps")
  local why = text(pp, "GameFontHighlightSmall", GREY .. "Waypath+ uses these to choose routes, gear and dungeon steps. Change them any time with /wp setup.|r", W - 70)
  why:SetPoint("TOPLEFT", 0, sy)

  -- 4. Preset
  local p3 = newPage("How much help do you want?")
  local btns = {}
  local function pick(name) RG.db.preset = name; for k, b in pairs(btns) do b.select(k == name) end end
  local y = -38
  for _, name in ipairs({ "full", "balanced", "minimal", "cardsonly" }) do
    local pr = RG.PRESETS[name]
    local b = choice(p3, pr.label, pr.desc, function() pick(name) end)
    b:SetPoint("TOPLEFT", 0, y); y = y - 70
    btns[name] = b
  end
  local note = text(p3, "GameFontHighlightSmall", GREY .. "You'll fine-tune the big switches on the next page.|r", W - 70); note:SetPoint("TOPLEFT", 0, y - 4)
  table.insert(p3.refreshers, function() pick(RG.db.preset or "full") end)

  -- 4. Automation (preset applied on entering this page)
  local p4 = newPage("Automation")
  local auto = {
    { "autoQuest", "Accept and turn in quests for me", "Hold Shift at a quest giver to pause. Skips grey quests and quests that cost gold." },
    { "autoReward", "Pick the quest reward when the choice is clear", "Your upgrade first, then best vendor value. Asks when an upgrade for you and one for your 2nd spec compete." },
    { "autoArrow", "Arrow follows my next route step", "Never moves a pin you placed yourself." },
    { "sellJunk", "Sell grey junk and repair at vendors", "Anything worth more on the AH is kept, and you get a buy-back button if you sell it by mistake." },
  }
  stackChecks(auto, p4, 36, function(a)
    local c = check(p4, a[2], a[3], function() return RG.Opt(a[1]) end, function(v) RG.db[a[1]] = v; if a[1] == "sellJunk" then RG.db.autoRepair = v end end)
    table.insert(p4.refreshers, c.refresh)
    return c
  end)

  -- 5. Extras
  local p5 = newPage("Extras")
  local extras = {
    { "healSet", "Collect gear for a 2nd spec", "Pick the spec below (or later on the 2nd Spec tab). Dual spec unlocks at 40; Waypath+ tracks your best pieces for it and never sells them." },
    { "profitWatch", "Protect items worth more on the AH", "Gold coin on the bag slot, kept out of junk sales, warning at vendors." },
    { "newQuests", "Show new quests near me", "Turn this off if you also run Questie, so you don't see them twice." },
    { "groupDuties", "Group helper", "In a party: who needs a Blessing, Aura reminder, dispel and \"dying\" alerts, shared quests and LFG posts." },
  }
  local yEnd = stackChecks(extras, p5, 36, function(a)
    local c = check(p5, a[2], a[3], function() return RG.Opt(a[1]) end, function(v) RG.db[a[1]] = v; if a[1] == "groupDuties" then RG.db.groupAlerts = v end end)
    table.insert(p5.refreshers, c.refresh)
    return c
  end)
  local alt = text(p5, "GameFontHighlightSmall", GOLD .. "Bank alt?|r Just log in on it: Waypath+ notices it isn't your main and shows a shopping list of quest items to buy and mail, with a one-click button at the mailbox.", W - 70)
  alt:SetPoint("TOPLEFT", 0, -yEnd); alt:SetSpacing(2)
  -- 2nd spec: one button per spec of your class
  local specLabel = text(p5, "GameFontNormal", GOLD .. "2nd spec:|r", 80)
  specLabel:SetPoint("TOPLEFT", 0, -yEnd - 46)
  local specBtns, x = {}, 80
  for _, sp in ipairs(RG.SpecList and RG.SpecList() or {}) do
    do
      local b = RG.ThemeButton(p5)
      b:SetSize(math.max(84, (#sp.name * 7) + 20), 22); b:SetPoint("TOPLEFT", x, -yEnd - 42); b:SetText(sp.name)
      b:SetScript("OnClick", function() if RG.IsMainSpec(sp) then RG.Print(sp.name .. " is your main spec. Pick a different one here.") return end; RG.SetSecondSpec(sp.key); RG.db.healSet = true; for _, r in ipairs(p5.refreshers) do r() end end)
      b.key = sp.key
      specBtns[#specBtns + 1] = b; x = x + b:GetWidth() + 6
    end
  end
  table.insert(p5.refreshers, function()
    local cur = RG.SecondSpec and RG.SecondSpec()
    for _, b in ipairs(specBtns) do if cur and cur.key == b.key then b:LockHighlight() else b:UnlockHighlight() end end
  end)

  -- 6. Done
  local p6 = newPage("You're all set")
  local summary = text(p6, "GameFontHighlight", "", W - 70); summary:SetPoint("TOPLEFT", 0, -38); summary:SetSpacing(4)
  table.insert(p6.refreshers, function()
    local pr = RG.PRESETS[RG.db.preset or "full"]
    local lv = {}
    for _, n in ipairs({ "Mining", "Herbalism", "Skinning", "Blacksmithing", "Engineering", "Alchemy", "Leatherworking", "Tailoring", "Enchanting", "Cooking", "Fishing", "First Aid" }) do if RG.Plans(n) then lv[#lv + 1] = n end end
    summary:SetText(GOLD .. "You:|r " .. RG.DetectLine() .. ", " .. (RG.db.goal or "balanced") .. ", " .. (RG.db.playStyle or "solo") .. "\n" .. GOLD .. "Help level:|r " .. pr.label .. "\n" .. GOLD .. "Professions:|r " .. (#lv > 0 and table.concat(lv, ", ") or "none") .. "\n"
      .. GOLD .. "Auto quests:|r " .. (RG.Opt("autoQuest") and "on (hold Shift to pause)" or "off") .. "\n" .. GOLD .. "Main spec:|r " .. ((RG.MainSpec and RG.MainSpec()) and RG.MainSpec().name or "?") .. ((RG.MainSpecChosen and RG.MainSpecChosen()) and "" or " (not picked: /wp spec)") .. "\n" .. GOLD .. "2nd spec:|r " .. ((RG.SecondSpecActive and RG.SecondSpecActive()) and (RG.SecondSpecActive().name .. (RG.Opt("healSet") and ", collecting its gear" or "")) or "none yet (/wp spec)") .. "\n\n"
      .. GOLD .. "Worth remembering|r\n"
      .. GOLD .. "/wp|r  the full guide        " .. GOLD .. "/wp next|r  pin your nearest objective\n"
      .. GOLD .. "/wp group|r  group play         " .. GOLD .. "/wp camp|r  camp, fishing, cooking\n"
      .. GOLD .. "/wp setup|r  run this again    " .. GOLD .. "/wp fish|r  fishing\n"
      .. GOLD .. "Right-click|r a route step to pin it")
  end)
end

-- ---------------------------------------------------------------------------
-- Frame and navigation
-- ---------------------------------------------------------------------------
show = function(i)
  -- leaving a page: apply what it set
  if page == 3 and i > 3 and RG.db.preset == "cardsonly" then
    -- cards only needs none of the remaining pages: switch it on and finish
    RG.ApplyPreset("cardsonly"); RG.SetCardsOnly(true)
    RG.db.welcomed, RG.db.setupDone = true, true
    wiz:Hide()
    RG.Print("Cards only is on: just the trading cards, packs and Arena (/wp cards). /wp cardsonly off brings the guide back.")
    return
  end
  if page == 2 and i > 2 then applyPlan(plan) end
  if page == 5 and i == 6 then RG.ApplyPreset(RG.db.preset or "full"); applyPlan(plan) end
  page = i
  for k, p in ipairs(pages) do
    p:SetShown(k == i)
    if k == i then for _, r in ipairs(p.refreshers) do r() end end
  end
  wiz.back:SetEnabled(i > 1)
  wiz.next:SetText(i == #pages and "Open the guide" or (i == 1 and "Full guide" or "Next"))
  wiz.skip:SetShown(i > 1 and i < #pages)   -- the first page is the choice itself: no way past it without making it
  for k, d in ipairs(wiz.dots) do d:SetVertexColor(k == i and 1 or 0.35, k == i and 0.82 or 0.35, k == i and 0 or 0.35, 1) end
end
local function finish(open)
  if page < 5 then applyPlan(plan) end
  RG.db.welcomed = true; RG.db.setupDone = true
  wiz:Hide()
  if RG.RefreshTracker then RG.RefreshTracker() end
  if RG.MinimapButton then RG.MinimapButton() end
  if open and RG.ToggleUI then RG.ToggleUI() end
  -- the short tour, once, right after setup (not for "cards only"; /wp tour shows it again)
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
    wiz = CreateFrame("Frame", "WaypathSetup", UIParent, "BackdropTemplate")
    wiz:SetSize(W, H); wiz:SetPoint("CENTER", 0, 40); wiz:SetFrameStrata("DIALOG")
    wiz:SetMovable(true); wiz:EnableMouse(true); wiz:RegisterForDrag("LeftButton")
    wiz:SetScript("OnDragStart", wiz.StartMoving); wiz:SetScript("OnDragStop", wiz.StopMovingOrSizing)
    tinsert(UISpecialFrames, "WaypathSetup")
    RG.DialogBackdrop(wiz)
    RG.DialogHeader(wiz, "Waypath+ Setup", 300)
    local close = RG.ThemeClose(wiz)
    close:SetScript("OnClick", function()
      if page == 1 then wiz:Hide(); RG.Print("No choice made yet: Waypath+ asks again next time you log in (/wp setup asks now).") return end
      finish(false)
    end)
    wiz.back = RG.ThemeButton(wiz); wiz.back:SetSize(100, 24); wiz.back:SetPoint("BOTTOMLEFT", 22, 20); wiz.back:SetText("Back")
    wiz.next = RG.ThemeButton(wiz); wiz.next:SetSize(130, 24); wiz.next:SetPoint("BOTTOMRIGHT", -22, 20)
    wiz.skip = RG.ThemeButton(wiz); wiz.skip:SetSize(110, 24); wiz.skip:SetPoint("RIGHT", wiz.next, "LEFT", -8, 0); wiz.skip:SetText("Skip setup")
    wiz.back:SetScript("OnClick", function() if page > 1 then show(page - 1) end end)
    wiz.next:SetScript("OnClick", function() if page < #pages then show(page + 1) else finish(true) end end)
    wiz.skip:SetScript("OnClick", function() finish(false) end)
    buildPages()
    wiz.dots = {}
    for i = 1, #pages do
      local d = wiz:CreateTexture(nil, "OVERLAY"); d:SetSize(10, 10); d:SetTexture("Interface\\Buttons\\WHITE8X8")
      d:SetPoint("BOTTOM", wiz, "BOTTOM", (i - (#pages + 1) / 2) * 18, 54)
      wiz.dots[i] = d
    end
  end
  plan = {}
  for k, v in pairs(RG.db.plan or {}) do plan[k] = v end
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
