-- Waypath+ core: reads item stats, scores them for Ret, compares against what
-- you're wearing, and adds an upgrade line to every item tooltip.
local ADDON, RG = ...
_G.Waypath = RG
-- /wp perf's breakdown: RG.PerfWrap("name", fn) returns fn itself that, only while /wp perf is measuring, adds up the milliseconds
-- it took and the kilobytes it allocated (garbage the game has to collect, which is what feels like micro-stutter).
-- Wrap the callback of every recurring timer and per-frame handler with it.
-- At all other times it only times the call: one that takes RG.PERF_SLOW_MS or more (a felt hitch is a 50 ms frame) is
-- kept in WaypathDB.perfSlow, the last 60 across sessions, with the time it happened. A stutter another add-on (such as
-- StutterAlert) charges to Waypath+ is matched to the function that ran long by that time (tools/perf/stutter.py).
RG.Perf = RG.Perf or { on = false, ms = {}, kb = {}, n = {}, q = {} }
RG.PERF_SLOW_MS = 20
local function keepSlow(name, ms)
  local db = _G.WaypathDB
  if type(db) ~= "table" then return end
  local log = db.perfSlow
  if type(log) ~= "table" then log = {}; db.perfSlow = log end
  log[#log + 1] = { t = time and time() or 0, ms = math.floor(ms * 10 + 0.5) / 10, n = (name:gsub("^%s+", "")), v = RG.VERSION }
  while #log > 60 do table.remove(log, 1) end
end
-- detail (optional): a function asked only when a call was slow, its answer kept beside the name ("main window
-- redraw (dungeons)": which page)
function RG.PerfWrap(name, fn, detail)
  local P = RG.Perf
  local stop, mem = debugprofilestop, collectgarbage
  local function slow(ms)
    local d
    if detail then local ok, v = pcall(detail); if ok and v ~= nil then d = tostring(v) end end
    keepSlow(d and (name .. " (" .. d .. ")") or name, ms)
  end
  local function fin(t0, k0, ...)
    local ms, k1 = stop() - t0, mem("count")
    P.ms[name] = (P.ms[name] or 0) + ms; P.n[name] = (P.n[name] or 0) + 1
    if k1 > k0 then P.kb[name] = (P.kb[name] or 0) + (k1 - k0) end
    if ms >= RG.PERF_SLOW_MS then slow(ms) end
    return ...
  end
  local function timed(t0, ...)
    local ms = stop() - t0
    if ms >= RG.PERF_SLOW_MS then slow(ms) end
    return ...
  end
  return function(...)
    if not stop then return fn(...) end
    if not P.on then return timed(stop(), fn(...)) end
    return fin(stop(), mem("count"), fn(...))
  end
end
-- The clicks on Waypath+'s own windows, timed: a click that does its work before the redraw RG.PerfWrap times (or
-- none) was a felt hitch nobody could name. RG.TimeClicks(root, label) gives every button under root that has none a
-- PreClick (the clock starts) and a PostClick (it stops), never touching the click itself; a slow one is kept in
-- WaypathDB.perfSlow as "click <label>: <the button's name or text>". A protected button (an item's use button) or one
-- with a PreClick or PostClick of its own is left alone. Buttons made later are timed at the next call (a redraw).
do
  local timed = setmetatable({}, { __mode = "k" })
  local stop = debugprofilestop
  local function plain(s)
    if type(s) ~= "string" or s == "" then return nil end
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("%s+", " ")
    return s ~= "" and s:sub(1, 40) or nil
  end
  local function textOf(f)
    local t = plain(f.GetText and f:GetText())
    if t then return t end
    for _, r in ipairs({ f:GetRegions() }) do
      t = r.GetText and plain(r:GetText())
      if t then return t end
    end
  end
  local function labelOf(f)
    local n = f.GetName and f:GetName()
    if n then return n end
    local t = textOf(f)
    if t then return t end
    local p = f.GetParent and f:GetParent()
    t = p and ((p.GetName and p:GetName()) or textOf(p))
    return t and ("a button in " .. t) or "a button"
  end
  local t0, which
  local function pre(self) t0, which = stop(), self end
  local function post(self)
    if which ~= self or not t0 then return end
    local ms = stop() - t0
    t0, which = nil, nil
    if ms >= RG.PERF_SLOW_MS then keepSlow("click " .. (timed[self] or "") .. ": " .. labelOf(self), ms) end
  end
  local function walk(f, label)
    if timed[f] == nil and f.HasScript and f:HasScript("PreClick") then
      if (f.IsProtected and f:IsProtected()) or f:GetScript("PreClick") or f:GetScript("PostClick") then timed[f] = false
      else f:SetScript("PreClick", pre); f:SetScript("PostClick", post); timed[f] = label end
    end
    local n = f.GetNumChildren and f:GetNumChildren() or 0
    if n > 0 then
      local kids = { f:GetChildren() }
      for i = 1, #kids do walk(kids[i], label) end
    end
  end
  function RG.TimeClicks(root, label)
    if stop and root and root.GetChildren then pcall(walk, root, label) end
  end
  -- after a redraw of the main window (a second later) or of the tracker (at most every 10 seconds: it's drawn again
  -- several times a second while you kill and loot)
  local waiting, trackerAt = false, -100
  function RG.TimeClicksSoon(tracker)
    if waiting or not (C_Timer and C_Timer.After and GetTime) then return end
    if tracker and GetTime() - trackerAt < 10 then return end
    waiting = true
    C_Timer.After(1, function()
      waiting = false
      local w, t = _G.WaypathFrame, _G.WaypathTracker
      if w and w:IsShown() then RG.TimeClicks(w, "window") end
      if t and t:IsShown() and GetTime() - trackerAt >= 10 then trackerAt = GetTime(); RG.TimeClicks(t, "tracker") end
    end)
  end
end
-- The world is loading: from the moment a loading screen starts (zoning into a dungeon, a portal, a boat) until a few
-- seconds after you're back. Nothing that touches chat channels or loads 3D models in the background runs then: the
-- game is tearing the world down and building the next one, and timers still fire under a loading screen.
-- RG.WhenWorldReady(fn) runs fn once it's over (now, if it already is).
do
  local loading, quietUntil = false, 0
  local function now() return GetTime and GetTime() or 0 end
  function RG.WorldLoading() return loading or now() < quietUntil end
  function RG.WhenWorldReady(fn)
    if not RG.WorldLoading() then return fn() end
    if C_Timer and C_Timer.After then C_Timer.After(1, function() RG.WhenWorldReady(fn) end) end
  end
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "PLAYER_LEAVING_WORLD", "LOADING_SCREEN_ENABLED", "LOADING_SCREEN_DISABLED", "PLAYER_ENTERING_WORLD" }) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function(_, ev)
    if ev == "PLAYER_LEAVING_WORLD" or ev == "LOADING_SCREEN_ENABLED" then loading = true
    else loading = false; quietUntil = now() + 5 end
  end)
end
if RG.PruneQuests then RG.PruneQuests() end   -- drop quests this race or class can never take (Objectives.lua has loaded)
-- The version from the .toc (the release build fills it in; "dev" when run from a checkout)
do
  local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local ok, v = pcall(function() return meta and meta(ADDON, "Version") end)
  RG.VERSION = (ok and type(v) == "string" and not v:find("@")) and v or "dev"
end

-- Classic WoW text colors: quest-log gold, quest-complete green, error red, poor-quality grey
local GOLD = "|cffd8b56a"   -- the accent (Cartographer look: brass)
local GREEN, RED, GREY = "|cff40c040", "|cffff3333", "|cffa0a0a0"
-- Inter (SIL OFL) ships in Media/Fonts; fall back to the game's own fonts if it can't load.
RG.FONTS = { regular = "Interface\\AddOns\\Waypath\\Media\\Fonts\\Inter-Regular.ttf", medium = "Interface\\AddOns\\Waypath\\Media\\Fonts\\Inter-Medium.ttf", semibold = "Interface\\AddOns\\Waypath\\Media\\Fonts\\Inter-SemiBold.ttf",
  -- Fraunces (SIL OFL): the serif for titles and numbers
  display = "Interface\\AddOns\\Waypath\\Media\\Fonts\\Fraunces-SemiBold.ttf", black = "Interface\\AddOns\\Waypath\\Media\\Fonts\\Fraunces-Black.ttf" }
function RG.Font(fs, weight, size, flags)
  local ok = fs:SetFont(RG.FONTS[weight] or RG.FONTS.regular, size, flags or "")
  if not ok then fs:SetFont("Fonts\\ARIALN.TTF", size, flags or "") end
end
RG.ACCENT = { 0.847, 0.71, 0.416 }
-- Accent colours (Settings > Look, /wp theme). The accent table is changed in place, so everything that
-- reads it at draw time follows; text already coloured with a fixed code changes on /reload.
RG.ACCENT_ORDER = { "brass", "mint", "gold", "sky", "rose", "violet", "light" }
RG.ACCENTS = {
  brass = { "Brass", 0.847, 0.71, 0.416 }, mint = { "Mint", 0.31, 0.82, 0.77 }, gold = { "Gold", 0.96, 0.76, 0.25 }, sky = { "Sky", 0.38, 0.65, 0.98 },
  rose = { "Rose", 0.96, 0.45, 0.62 }, violet = { "Violet", 0.70, 0.55, 0.98 }, light = { "High contrast", 1, 1, 1 },
}
function RG.ApplyAccent(name)
  local a = RG.ACCENTS[name or "brass"] or RG.ACCENTS.brass
  RG.ACCENT[1], RG.ACCENT[2], RG.ACCENT[3] = a[2], a[3], a[4]
end
-- Localisation scaffolding: RG.L["English text"] returns the translation for the game's language,
-- or the English text itself. Add a language with RG.AddLocale("deDE", { ["English text"] = "Text" }) from a
-- Locales/<code>.lua file (see LOCALES.md). New code wraps player-facing strings in RG.L[...].
RG.L = setmetatable({}, { __index = function(_, k) return k end })
function RG.AddLocale(code, strings)
  if GetLocale and GetLocale() == code then for k, v in pairs(strings) do rawset(RG.L, k, v) end end
end
-- Inter for every piece of text: the game's built-in font objects (gold, ornate) mapped to the window's look.
local STYLE = {
  GameFontNormal         = { "semibold", 13, 0.847, 0.71, 0.416 },
  GameFontNormalLarge    = { "display", 17, 0.937, 0.902, 0.824 },
  GameFontNormalSmall    = { "medium", 12, 0.847, 0.71, 0.416 },
  GameFontHighlight      = { "regular", 13, 0.937, 0.902, 0.824 },
  GameFontHighlightSmall = { "regular", 12, 0.82, 0.78, 0.7 },
  GameFontDisableSmall   = { "regular", 11, 0.6, 0.57, 0.5 },
}
function RG.StyleText(fs, tpl)
  local st = STYLE[tpl]
  if not st then return fs end
  RG.Font(fs, st[1], st[2]); fs:SetTextColor(st[3], st[4], st[5]); fs:SetShadowColor(0, 0, 0, 0)
  return fs
end
function RG.NewText(parent, tpl)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  return RG.StyleText(fs, tpl)
end

RG.COLORS = { GOLD = GOLD, GREEN = GREEN, RED = RED, GREY = GREY }

function RG.Print(msg) DEFAULT_CHAT_FRAME:AddMessage(GOLD .. "Waypath+|r " .. tostring(msg)) end
-- Small confirmations (pins, arrow on/off) flash in the middle of the screen instead of filling chat.
function RG.Notify(msg)
  if UIErrorsFrame and UIErrorsFrame.AddMessage then UIErrorsFrame:AddMessage(tostring(msg), 1, 0.82, 0) else RG.Print(msg) end
end

-- ---------------------------------------------------------------------------
-- Saved settings
-- ---------------------------------------------------------------------------
-- Route entries that moved level: carry hand-ticked steps over to the new key.
local MOVED_STEPS = { ["Arathi Highlands|30"] = "Arathi Highlands|33", ["Mount Hyjal|58"] = "Mount Hyjal|57", ["Ruins of Lordaeron|16"] = "Ruins of Lordaeron|15",
  ["Wailing Caverns|17"] = "Wailing Caverns|15", ["Shadowfang Keep|22"] = "Shadowfang Keep|20", ["Scarlet Monastery|33"] = "Scarlet Monastery Graveyard|30",
  ["Dire Maul East|55"] = "Dire Maul East|54", ["Dire Maul West|57"] = "Dire Maul West|56", ["Dire Maul North|57"] = "Dire Maul North|56",
  ["Stratholme|58"] = "Stratholme Living|58", ["Upper Blackrock Spire|58"] = "Upper Blackrock Spire|59", ["The Stockade|22"] = "The Stockade|24" }
-- Coming from RetGear (the old name): take over its saved progress once. Its
-- saved data is only readable while the old RetGear folder is still installed,
-- so this runs on the first login with both, then turns RetGear off.
local function oldAddonLoaded()
  local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  return f and f("RetGear")
end
local function migrateFromRetGear()
  if not oldAddonLoaded() then return end
  if not WaypathDB and type(RetGearDB) == "table" then
    WaypathDB = RetGearDB
    WaypathDB.migratedFrom = "RetGear"
    RG.migrated = true
  end
  local disable = (C_AddOns and C_AddOns.DisableAddOn) or DisableAddOn
  if disable then pcall(disable, "RetGear") end
  RG.oldAddonOn = true
end
-- ---------------------------------------------------------------------------
-- Profiles: every character has its own profile (settings, route progress,
-- quests, flight paths, weights, professions plan, 2nd spec set...). A few
-- things are shared by the whole account: Auction House prices and alerts,
-- recipes read from profession windows, which character is your main and what
-- it has (for bank alts), the error log, and where windows sit on screen.
-- WaypathDB.chars[character] = "profile" (full guide) or "alt" (bank alt).
-- ---------------------------------------------------------------------------
local SHARED = {
  prices = true, priceRule = true, tracked = true, alerts = true, lastFullScan = true, recipes = true, ahGear = true,
  main = true, mainHave = true, mainLevel = true, mainBS = true, mailDone = true,
  errors = true, chars = true, profiles = true, profilesMigrated = true, migratedFrom = true, altGuide = true,
  trackerPos = true, trackerScale = true, trackerWidth = true, trackerMaxH = true, windowPos = true, arrowPos = true, arrowScale = true,
  speedBarPos = true, mmAngle = true, textSize = true, seenVersion = true, matStock = true,
  drops = true,   -- drop rates you counted yourself (DropRecord.lua)
  ahFullAt = true,   -- when a full scan last read every auction: it says which of the account's prices are "none listed"
  shareLog = true,   -- how the price sharing went, a line a day (PriceShare.lua)
  markets = true,    -- prices and ahFullAt for each Auction House market (Horde, Alliance, Neutral): see below
}
RG.SHARED_KEYS = SHARED
local function charKey() return (UnitName("player") or "?") .. "-" .. ((GetRealmName and GetRealmName()) or "") end

-- What each Auction House market keeps apart (RG.db.prices and RG.db.ahFullAt read the current market's)
local MARKET_KEYS = { prices = true, ahFullAt = true }
RG.MARKETS = { "Horde", "Alliance", "Neutral" }
-- your own side's market
function RG.HomeMarket() return RG.PLAYER_FACTION == "Alliance" and "Alliance" or "Horde" end
-- the market RG.db.prices means now: the Auction House you're at (Auction.lua sets RG.ahMarket), else your own side's
function RG.PriceMarket() return RG.ahMarket or RG.HomeMarket() end
-- one market's saved data ({ prices = {...}, ahFullAt = time }), made when missing
function RG.MarketData(m)
  local root = RG.root or WaypathDB
  if type(root.markets) ~= "table" then root.markets = {} end
  local d = root.markets[m]
  if type(d) ~= "table" then d = {}; root.markets[m] = d end
  if type(d.prices) ~= "table" then d.prices = {} end
  return d
end
function RG.MarketPrices(m) return RG.MarketData(m).prices end

local function setupProfiles(root)
  root.profiles = root.profiles or {}
  root.chars = root.chars or {}
  -- before profiles, everything belonged to your main (or to whoever logged in)
  if not root.profilesMigrated then
    local owner = root.main or charKey()
    local p = root.profiles[owner] or {}
    local move = {}
    for k in pairs(root) do if not SHARED[k] then move[#move + 1] = k end end
    for _, k in ipairs(move) do p[k] = root[k]; root[k] = nil end
    root.profiles[owner] = p
    if next(p) then root.chars[owner] = root.chars[owner] or "profile" end
    root.profilesMigrated = true
  end
  local key = charKey()
  root.profiles[key] = root.profiles[key] or {}
  local prof = root.profiles[key]
  -- When a full scan last read every auction was kept by the character that scanned, while the prices are the
  -- account's: your other characters couldn't tell a player who asked that an item isn't listed. The newest one moves
  -- to the account.
  for _, p in pairs(root.profiles) do
    if type(p) == "table" and p.ahFullAt ~= nil then
      if type(p.ahFullAt) == "number" and p.ahFullAt > (tonumber(root.ahFullAt) or 0) then root.ahFullAt = p.ahFullAt end
      p.ahFullAt = nil
    end
  end
  -- Auction House prices are kept for each market apart: the Horde's, the Alliance's, and the goblins' neutral one
  -- (Booty Bay, Gadgetzan, Everlook), each with prices of its own. They used to be one list for the whole account,
  -- so a scan in Booty Bay or on a character of the other side replaced your own side's prices. The old list was a
  -- mix of all three: each side gets a copy of it (its own next scan puts it right), and the neutral one starts empty.
  if type(root.markets) ~= "table" then
    local function copy(t)
      if type(t) ~= "table" then return t end
      local o = {}
      for k, v in pairs(t) do o[k] = copy(v) end
      return o
    end
    local old = type(root.prices) == "table" and root.prices or {}
    root.markets = {
      Horde = { prices = old, ahFullAt = root.ahFullAt },
      Alliance = { prices = copy(old), ahFullAt = root.ahFullAt },
      Neutral = { prices = {} },
    }
    root.prices, root.ahFullAt = nil, nil
  end
  RG.root, RG.profile = root, prof
  -- RG.db: one table for the rest of the add-on; shared keys go to the account, and the prices to the market
  -- RG.PriceMarket() names (Auction.lua: the one you're standing at, else your own side's)
  return setmetatable({}, {
    __index = function(_, k)
      if MARKET_KEYS[k] then return RG.MarketData(RG.PriceMarket())[k] end
      if SHARED[k] then return root[k] end return prof[k] end,
    __newindex = function(_, k, v)
      if MARKET_KEYS[k] then RG.MarketData(RG.PriceMarket())[k] = v
      elseif SHARED[k] then root[k] = v else prof[k] = v end end,
  })
end

local function InitDB()
  pcall(migrateFromRetGear)
  if WaypathDB == nil then RG.freshInstall = true end
  WaypathDB = WaypathDB or {}
  local db = setupProfiles(WaypathDB)
  RG.db = db
  RG.ApplyAccent(db.accent)
  -- the DPS coach was removed: drop its saved fight history
  db.fights, db.spellAvg, db.coach, db.coachChat = nil, nil, nil, nil
  -- The dungeons "run at least once" were read from the account's achievements, so an alt had every dungeon your other
  -- characters ran (a level 22 had Scholomance, and the guide never sent it to Wailing Caverns): forget them once, and
  -- DungeonDone.lua reads this character's own record again.
  if not db.dungeonRanMine then db.dungeonRan, db.dungeonRanMine = nil, true end
  -- (and once more: the whole challenge "earned by me" was another account's on Forever, 2026-12-23; kill statistics
  -- set them again)
  if not db.dungeonRanMine2 then db.dungeonRan, db.dungeonRanMine2 = nil, true end
  if db.stepsDone then
    for old, new in pairs(MOVED_STEPS) do
      for k, v in pairs(db.stepsDone) do
        local i = k:match("^" .. old:gsub("%p", "%%%0") .. "#(%d+)$")
        if i then db.stepsDone[new .. "#" .. i] = v; db.stepsDone[k] = nil end
      end
    end
  end
  -- stat weights and hit cap are kept per class (a mage's weights aren't a paladin's);
  -- the weights saved before this belonged to the paladin
  db.weightsByClass, db.hitCapByClass = db.weightsByClass or {}, db.hitCapByClass or {}
  if not db.weightsPerClass then
    if db.weights and next(db.weights) then db.weightsByClass.PALADIN = db.weights end
    if db.hitCap then db.hitCapByClass.PALADIN = db.hitCap end
    db.weightsPerClass = true
  end
  local cls = RG.PLAYER_CLASS or "PALADIN"
  db.weightsByClass[cls] = db.weightsByClass[cls] or {}
  db.weights = db.weightsByClass[cls]
  for k, v in pairs(RG.DEFAULT_WEIGHTS) do if db.weights[k] == nil then db.weights[k] = v end end
  if db.hitCapByClass[cls] == nil then db.hitCapByClass[cls] = RG.DEFAULT_HIT_CAP end
  db.hitCap = db.hitCapByClass[cls]
  if RG.ApplySimBuild then RG.ApplySimBuild() end
  if RG.ApplyMainSpec then RG.ApplyMainSpec(true) end
  if RG.SyncDefaultWeights then RG.SyncDefaultWeights() end
  if db.talentHit == nil then db.talentHit = 0 end
  if db.tooltip == nil then db.tooltip = true end
  if db.levelAlerts == nil then db.levelAlerts = true end
  db.prices = db.prices or {}     -- [itemID] = { price = copper, t = time(), n = listings }
  db.tracked = db.tracked or {}   -- [itemID] = true (extra items you asked to watch)
end
RG.InitDB = InitDB

-- ---------------------------------------------------------------------------
-- Full profile vs bank alt. Each character picks the first time it logs in
-- with Waypath+ (the very first character is a full profile). Your "main" is
-- the character bank alts buy and mail for.
-- ---------------------------------------------------------------------------
RG.PlayerKey = charKey
-- "Cards only" mode (see Mode.lua): the guide and helpers are off for this character
function RG.CardsOnly() return RG.db ~= nil and RG.db.cardsOnly == true end
function RG.CharMode()
  local r = RG.root
  return r and r.chars and r.chars[charKey()] or nil
end
function RG.IsAlt() return RG.CharMode() == "alt" end
function RG.IsMain() return RG.db ~= nil and RG.db.main == charKey() end
function RG.SetCharMode(mode)
  if not RG.root then return end
  RG.root.chars[charKey()] = mode
  if mode == "profile" and not RG.root.main then RG.root.main = charKey() end
  if mode == "alt" and RG.root.main == charKey() then RG.root.main = nil end
end
-- Start this character over: a brand new, empty profile (settings back to defaults).
function RG.ResetProfile()
  if not RG.root then return end
  RG.root.profiles[charKey()] = {}
  ReloadUI()
end
-- The first-login question for a new character.
function RG.AskCharMode()
  if not (StaticPopupDialogs and StaticPopup_Show) then RG.SetCharMode("profile"); return end
  local main = RG.MainName()
  StaticPopupDialogs.WAYPATH_NEW_CHAR = {
    text = "|cffffd100Waypath+|r: first time on %s.\n\n|cffffd100New profile|r: the full leveling guide with this character's own settings, route progress and professions. Your other characters keep theirs.\n\n|cffffd100Bank alt|r: no leveling guide. A shopping list of quest items to buy and mail" .. (main and (" to " .. main) or " to your main") .. ", and the vendor and mailbox helpers.",
    button1 = "New profile", button2 = "Bank alt", button3 = "Cards only",
    OnAlt = function()
      RG.SetCharMode("profile")
      RG.db.welcomed, RG.db.setupDone = true, true
      RG.SetCardsOnly(true)
      RG.Print("Cards only: the guide and helpers are off for " .. (UnitName("player") or "this character") .. ". /wp cardsonly off brings them back.")
    end,
    OnAccept = function()
      RG.SetCharMode("profile")
      RG.Print("New profile for " .. (UnitName("player") or "this character") .. ".")
      if RG.ShowWelcome and not RG.db.setupDone then RG.ShowWelcome() end
    end,
    OnCancel = function(_, _, reason)
      if reason ~= "clicked" then return end   -- closed some other way: ask again next login
      RG.SetCharMode("alt")
      RG.db.setupDone, RG.db.welcomed = true, true
      ReloadUI()
    end,
    timeout = 0, whileDead = true, hideOnEscape = false, preferredIndex = 3,
  }
  StaticPopup_Show("WAYPATH_NEW_CHAR", UnitName("player") or "this character")
end
function RG.KnownChars()
  local out = {}
  for k, m in pairs((RG.root and RG.root.chars) or {}) do out[#out + 1] = { key = k, mode = m } end
  table.sort(out, function(a, b) return a.key < b.key end)
  return out
end
-- An event that is only wanted for your own character (a cast, a channel): registered for the player alone, where the
-- game can do that, so it doesn't call the add-on for every other unit in sight just to be told "not you".
function RG.RegisterPlayerEvent(f, event)
  if f.RegisterUnitEvent and pcall(f.RegisterUnitEvent, f, event, "player") then return end
  pcall(f.RegisterEvent, f, event)
end
-- Run fn once, `delay` seconds after the last call with this key (bursts of
-- bag and quest events collapse into one piece of work).
local debounced = {}
function RG.Debounce(key, delay, fn)
  if debounced[key] then debounced[key].fn = fn; return end
  debounced[key] = { fn = fn }
  C_Timer.After(delay, function() local d = debounced[key]; debounced[key] = nil; if d then d.fn() end end)
end

-- RG.StateGen(): a number that goes up whenever something the guide's slow answers depend on has changed ("is this
-- step done", "can I take this quest", "which zone next", "my class quests"). Those answers were worked out again on
-- every tracker refresh, several times a second while you kill and loot, though a kill changes none of them. They are
-- now kept while the number stays the same. It goes up when:
--   * a quest is taken, handed in, dropped or finished (your log's quests and which are ready: RG.QuestLogSigs; a
--     count going up doesn't change it), you level, learn a skill or a spell, a flight path, bind your hearthstone,
--     change gear or zone, or the items of a bring-items quest in your bags change, or one that starts a quest;
--   * your standing with a faction changed (at most every 5 seconds: a kill that gives reputation opens no quest,
--     crossing into Honored may);
--   * anything asks for it by hand (RG.Touch: a setting, a skip, a tick, any refresh that isn't the tracker's own
--     queue, which is how a click reaches the tracker).
-- For the first half minute after a loading screen every quest log event counts, as before: the game is still
-- sending what it knows.
-- RG.Epoch(): the same, and it also goes up every 45 seconds, whatever happened. What no event tells us about (a
-- holiday starting, the game's "quest done" flags arriving late) is never older than that; the answers that used to
-- be worked out in every frame that asked are kept by this one. (Working them all out afresh is the costly part of
-- a tracker refresh, a few milliseconds by level 40: it now happens when something changed, not twice a second.)
do
  local gen, capGen, stamp, CAP = 1, 0, -99, 45   -- (10 until 1.80.2: every 10 seconds the route's whole set of kept answers was worked out afresh, a frame of 40 to 80 ms that Stutter Alert caught as a hitch; the events cover what changes, this is the net under them)
  local logMaybe, bagMaybe, logSig, bagSig, eager, fpSeen = true, true, nil, nil, 0, nil
  local repMaybe, repAt = false, -99
  local bring   -- item id -> true: what any bring-items quest asks for (built on first use)
  local function bringSig()
    local C = C_Container
    local numSlots, itemID = (C and C.GetContainerNumSlots) or _G.GetContainerNumSlots, (C and C.GetContainerItemID) or _G.GetContainerItemID
    local count = (C_Item and C_Item.GetItemCount) or _G.GetItemCount
    if not (numSlots and itemID and count and RG.QDATA) then return nil end
    if not bring then
      bring = {}
      for _, d in pairs(RG.QDATA) do if d.bi then for _, b in ipairs(d.bi) do bring[b[1]] = true end end end
    end
    local starts = RG.ItemStartsQuest   -- (DungeonPrep.lua: an item that starts a quest came or went)
    local sig = 0
    for bag = 0, 4 do
      for slot = 1, numSlots(bag) or 0 do
        local id = itemID(bag, slot)
        if id and bring[id] then sig = sig + id * 7 + (count(id) or 0) end
        if id and starts and starts(id, bag, slot) then sig = sig + id * 11 end
      end
    end
    return sig
  end
  -- (the events only note that something may have changed: what it was is looked at when somebody asks)
  local function settle(now)
    if RG.fpVer ~= fpSeen then fpSeen = RG.fpVer; gen = gen + 1 end   -- (a flight path learned)
    if logMaybe then
      logMaybe = false
      local ok, sig = pcall(RG.QuestLogSigs or error)
      if not ok or sig == nil or sig ~= logSig or now < eager then gen = gen + 1 end
      logSig = ok and sig or nil
    end
    if bagMaybe then
      bagMaybe = false
      local ok, sig = pcall(bringSig)
      if not ok or sig == nil or sig ~= bagSig then gen = gen + 1 end
      bagSig = ok and sig or nil
    end
    if repMaybe and (now - repAt >= 5 or now < repAt) then repMaybe, repAt = false, now; gen = gen + 1 end
  end
  function RG.Touch() gen = gen + 1 end
  function RG.StateGen()
    settle(GetTime and GetTime() or 0)
    return gen
  end
  function RG.Epoch()
    local now = GetTime and GetTime() or 0
    if now - stamp >= CAP or now < stamp then capGen = capGen + 1; stamp = now end
    settle(now)
    return gen + capGen
  end
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "QUEST_LOG_UPDATE", "UNIT_QUEST_LOG_CHANGED", "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED", "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED",
    "LEARNED_SPELL_IN_TAB", "SPELLS_CHANGED", "TAXIMAP_OPENED", "HEARTHSTONE_BOUND", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED",
    "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "QUEST_DATA_LOAD_RESULT", "UPDATE_FACTION" }) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function(_, event, unit)
    if event == "QUEST_LOG_UPDATE" then logMaybe = true
    elseif event == "UNIT_QUEST_LOG_CHANGED" then if unit == "player" then logMaybe = true end
    elseif event == "BAG_UPDATE_DELAYED" then bagMaybe = true
    elseif event == "UPDATE_FACTION" then repMaybe = true
    else
      gen = gen + 1
      if event == "PLAYER_ENTERING_WORLD" then eager = (GetTime and GetTime() or 0) + 30; logMaybe = true end
    end
  end)
end

-- RG.BagGen(): a number that goes up when the items in your bags change, not how many of each (a stack growing, an
-- arrow shot, an item moved to another slot leave it alone). The gear lists are rebuilt when it does: before, every
-- loot rebuilt them, though only a new piece of gear can change them.
do
  local gen, dirty, a0, b0 = 1, true, nil, nil
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD" }) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function() dirty = true end)
  function RG.BagGen()
    if not dirty then return gen end
    dirty = false
    local C = C_Container
    local numSlots, itemID = (C and C.GetContainerNumSlots) or _G.GetContainerNumSlots, (C and C.GetContainerItemID) or _G.GetContainerItemID
    if not (numSlots and itemID) then gen = gen + 1 return gen end   -- (can't tell: every bag event counts)
    local a, b = 0, 0
    local ok = pcall(function()
      for bag = 0, 4 do
        for slot = 1, numSlots(bag) or 0 do
          local id = itemID(bag, slot)
          if id then a = a + id; b = b + (id % 65521) * (id % 65521) end
        end
      end
    end)
    if not ok or a ~= a0 or b ~= b0 then gen = gen + 1 end
    a0, b0 = ok and a or nil, ok and b or nil
    return gen
  end
end

-- Auras are "secret" to addons during combat on this client: reading them then
-- throws a taint error. All aura reads go through here: in combat it returns
-- nil, true ("can't tell") without touching the API, and any other refusal is
-- caught the same way.
local isSecret = issecretvalue or function() return false end
RG.IsSecret = isSecret
-- Unit info (names, health, class) can also come back "secret" on this client,
-- e.g. for nameplates or in combat. These return nil instead of a hidden value.
function RG.Safe(v) if v == nil or isSecret(v) then return nil end return v end
function RG.SafeUnit(fn, unit)
  if not fn then return nil end
  local ok, a, b = pcall(fn, unit)
  if not ok then return nil end
  return RG.Safe(a), RG.Safe(b)
end
function RG.SafeName(unit) return (RG.SafeUnit(UnitName, unit)) end
-- Any unit query with any arguments: its first result, or nil if refused or hidden.
function RG.SafeCall(fn, ...)
  if not fn then return nil end
  local ok, a = pcall(fn, ...)
  if not ok then return nil end
  return RG.Safe(a)
end
function RG.AurasLocked() return (InCombatLockdown and InCombatLockdown()) and true or false end
function RG.FindAura(unit, filter, test)
  if RG.AurasLocked() then return nil, true end
  local ok, res = pcall(function()
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
      for i = 1, 40 do
        local a = C_UnitAuras.GetAuraDataByIndex(unit, i, filter)
        if not a then return nil end
        if a.name and not isSecret(a.name) then
          local r = test(a)
          if r then return r end
        end
      end
    elseif UnitAura then
      for i = 1, 40 do
        local n, _, _, dispel, _, exp, src = UnitAura(unit, i, filter)
        if not n then return nil end
        local r = test({ name = n, dispelName = dispel, expirationTime = exp, sourceUnit = src })
        if r then return r end
      end
    end
  end)
  if ok then return res end
  return nil, true
end
-- A player buff by name: the aura table, or nil (second value true when it couldn't be read).
function RG.PlayerBuff(name)
  return RG.FindAura("player", "HELPFUL", function(a) return a.name == name and a end)
end

function RG.MainName()
  local m = RG.db and RG.db.main
  return m and m:match("^(.-)%-") or m
end

-- ---------------------------------------------------------------------------
-- Item info helpers (modern client API with fallbacks)
-- ---------------------------------------------------------------------------
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
local GetItemStats = (C_Item and C_Item.GetItemStats) or _G.GetItemStats

-- The items a page looked up and the game hadn't loaded: when one of these arrives the window redraws, and not for the
-- hundreds of others other add-ons and the game load (a 120-event burst redrew the whole page each time, the Stutter
-- Alert reports of 2026-12-07). Filled by ItemInfo / ItemName / RequestItem below.
RG.itemWanted = {}
local function wantItem(item)
  local id = tonumber(item) or tonumber(tostring(item):match("item:(%d+)"))
  if id then RG.itemWanted[id] = true end
end
function RG.ItemInfo(item)
  local a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p, q = GetItemInfo(item)
  if a == nil and item then wantItem(item) end
  return a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p, q
end
-- An item's name for a line of text, or nil. The game drops item data it hasn't needed for a while, so GetItemInfo
-- gives nil again for an item it named a minute ago (the shopping stop's "2 Thorium Bar" became "2 item 12359" on a
-- redraw, the user's recording of 2026-12-05): a name once seen is kept for the session, and before the game has sent
-- one, the names Waypath+ carries (crafting materials, gear) stand in.
local nameSeen = {}
function RG.ItemName(item)
  if not item then return nil end
  local id = tonumber(item)
  local n = GetItemInfo(item)
  if n then
    if id then nameSeen[id] = n end
    return n
  end
  wantItem(item)
  -- (a link names itself: "of the Bear" and the like are in it, not in the item's own name)
  if not id then
    local s = tostring(item)
    n = s:match("|h%[(.-)%]|h")
    if n then return n end
    id = tonumber(s:match("item:(%d+)"))
    if not id then return nil end
  end
  if nameSeen[id] then return nameSeen[id] end
  local m = RG.MAT_INFO and RG.MAT_INFO[id]
  if m and m[1] then return m[1] end
  local e = RG.IndexEntry and RG.IndexEntry(id)
  return e and e.name or nil
end
-- how many you carry (bank too with bank = true); this client has the count under C_Item only
function RG.ItemCount(item, bank)
  local f = (C_Item and C_Item.GetItemCount) or _G.GetItemCount
  if not (f and item) then return 0 end
  local ok, n = pcall(f, item, bank and true or false)
  return (ok and type(n) == "number") and n or 0
end
-- an item's icon, known right away (no need for its info to have loaded)
function RG.ItemIcon(item)
  if not item then return nil end
  if C_Item and C_Item.GetItemIconByID then local ok, ic = pcall(C_Item.GetItemIconByID, item); if ok and ic then return ic end end
  if _G.GetItemIcon then local ok, ic = pcall(_G.GetItemIcon, item); if ok and ic then return ic end end
  local _, _, _, _, ic = GetItemInfoInstant(item)
  return ic
end
function RG.EquipLoc(item)
  local _, _, _, equipLoc = GetItemInfoInstant(item)
  return equipLoc
end
-- (each item asked for at most once a minute: a page that asks for every piece it shows on each redraw, and redraws when
-- one arrives, kept itself redrawing while the game's item data came and went, the user's recording of 2026-12-04)
local asked = {}
function RG.RequestItem(id)
  if not id then return end
  RG.itemWanted[id] = true
  local now = GetTime and GetTime() or 0
  if asked[id] and now - asked[id] < 60 then return end
  asked[id] = now
  if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
end

-- ---------------------------------------------------------------------------
-- Stat extraction: the stat table plus vanilla-style "Equip:" lines
-- ---------------------------------------------------------------------------
-- One rule keeps this from counting anything twice: the game often gives the same stat in both places (the stat table
-- says "Spell Power 8" and the tooltip says "Equip: Increases damage and healing done by magical spells and effects by
-- up to 8"; a hit rating of 10 shows as "Improves your chance to hit by 1%"). So each stat is read from the table and
-- from the text separately, and the larger of the two counts, never the sum. tools/audit/stats.py runs every
-- weapon and armor piece in the game through this in each form the game could present it.
--
-- WoW Forever stores hit, crit, haste, dodge, parry and block as ratings (wowsims/forever's mechanics, from the game
-- files): 10 per 1% hit, 14 per 1% crit, 10 per 1% haste, 12 per 1% dodge, 15 per 1% parry, 5 per 1% block. Waypath+
-- weighs those per 1%, so a rating is divided down. Defense is per point; expertise stays a rating (its weight is per
-- rating point, from the same simulator).
local STAT_KEYS = {}
do
  local function add(names, key, div, also)
    for _, n in ipairs(names) do
      STAT_KEYS[n] = { key, div or 1, also }; STAT_KEYS[n .. "_SHORT"] = { key, div or 1, also }
    end
  end
  add({ "ITEM_MOD_STRENGTH" }, "STR"); add({ "ITEM_MOD_AGILITY" }, "AGI"); add({ "ITEM_MOD_STAMINA" }, "STA")
  add({ "ITEM_MOD_INTELLECT" }, "INT"); add({ "ITEM_MOD_SPIRIT" }, "SPI")
  add({ "ITEM_MOD_ATTACK_POWER", "ITEM_MOD_MELEE_ATTACK_POWER" }, "AP")
  add({ "ITEM_MOD_RANGED_ATTACK_POWER" }, "RAP")
  add({ "ITEM_MOD_FERAL_ATTACK_POWER" }, "FAP")
  add({ "ITEM_MOD_CRIT_RATING", "ITEM_MOD_CRIT_MELEE_RATING", "ITEM_MOD_CRIT_SPELL_RATING", "ITEM_MOD_CRIT_RANGED_RATING" }, "CRIT", 14)
  add({ "ITEM_MOD_HIT_RATING", "ITEM_MOD_HIT_MELEE_RATING", "ITEM_MOD_HIT_SPELL_RATING", "ITEM_MOD_HIT_RANGED_RATING" }, "HIT", 10)
  add({ "ITEM_MOD_HASTE_RATING", "ITEM_MOD_HASTE_MELEE_RATING", "ITEM_MOD_HASTE_SPELL_RATING" }, "HASTE", 10)
  add({ "ITEM_MOD_HASTE_RANGED_RATING" }, "RHASTE", 10)
  add({ "ITEM_MOD_EXPERTISE_RATING" }, "EXPERTISE")
  add({ "ITEM_MOD_DEFENSE_SKILL_RATING" }, "DEF")
  add({ "ITEM_MOD_DODGE_RATING" }, "DODGE", 12)
  add({ "ITEM_MOD_PARRY_RATING" }, "PARRY", 15)
  add({ "ITEM_MOD_BLOCK_RATING" }, "BLOCK", 5)
  add({ "ITEM_MOD_BLOCK_VALUE" }, "BLOCKVAL")
  -- spell power is damage and healing; the older split stats are one each
  add({ "ITEM_MOD_SPELL_POWER" }, "SP", 1, "HEAL")
  add({ "ITEM_MOD_SPELL_DAMAGE_DONE" }, "SP")
  add({ "ITEM_MOD_SPELL_HEALING_DONE" }, "HEAL")
  add({ "ITEM_MOD_MANA_REGENERATION", "ITEM_MOD_POWER_REGEN0" }, "MP5")
  STAT_KEYS.RESISTANCE0_NAME = { "ARMOR", 1 }
end
RG.STAT_KEYS = STAT_KEYS
-- Spell schools in "Increases damage done by Shadow spells and effects by up to X."
local SCHOOL = { holy = "SP_HOLY", fire = "SP_FIRE", nature = "SP_NATURE", frost = "SP_FROST", shadow = "SP_SHADOW", arcane = "SP_ARCANE" }

-- "Equip:" text: { pattern (lower case, one number), stat, divisor }. The number may have decimals ("by 1.5%").
local N = "([%d]+%.?%d*)"
local LINE_PATTERNS = {
  -- percents (the Classic wording)
  -- (WoW Forever words them "with melee attacks", "with Melee and Ranged attacks", "with ranged weapons", "with
  -- spells", with a decimal: "by 1.0%". Forever merges melee, ranged and spell crit and hit into one stat each.
  -- "the critical strike chance of your Flash of Light" is one spell's, which no weight measures: not matched.)
  { "chance to get a critical strike[^%d]- by " .. N .. "%%", "CRIT" },
  { "chance to hit[^%d]- by " .. N .. "%%", "HIT" },
  { "increases your chance to dodge an attack by " .. N .. "%%", "DODGE" },
  { "increases your chance to parry an attack by " .. N .. "%%", "PARRY" },
  { "increases your chance to block attacks with a shield by " .. N .. "%%", "BLOCK" },
  { "increases your ranged attack speed by " .. N .. "%%", "RHASTE" },
  { "increases ranged attack speed by " .. N .. "%%", "RHASTE" },
  { "increases your attack and casting speed by " .. N .. "%%", "HASTE" },
  { "increases your attack speed by " .. N .. "%%", "HASTE" },
  { "increases attack speed by " .. N .. "%%", "HASTE" },
  { "increases your haste by " .. N .. "%%", "HASTE" },
  { "increases your expertise by " .. N .. "%%", "EXPERTISE", 0.1 },   -- 1% = 10 rating
  -- ratings (the later wording, should WoW Forever's tooltips use it)
  { "critical strike rating by " .. N, "CRIT", 14 }, { "%+" .. N .. " critical strike rating", "CRIT", 14 }, { "%+" .. N .. " crit rating", "CRIT", 14 },
  { "hit rating by " .. N, "HIT", 10 }, { "%+" .. N .. " hit rating", "HIT", 10 },
  { "haste rating by " .. N, "HASTE", 10 }, { "%+" .. N .. " haste rating", "HASTE", 10 },
  { "dodge rating by " .. N, "DODGE", 12 }, { "%+" .. N .. " dodge rating", "DODGE", 12 },
  { "parry rating by " .. N, "PARRY", 15 }, { "%+" .. N .. " parry rating", "PARRY", 15 },
  { "block rating by " .. N, "BLOCK", 5 }, { "%+" .. N .. " block rating", "BLOCK", 5 },
  { "expertise rating by " .. N, "EXPERTISE" }, { "%+" .. N .. " expertise", "EXPERTISE" }, { "increases your expertise by " .. N .. "%.?$", "EXPERTISE" },
  { "defense rating by " .. N, "DEF" }, { "%+" .. N .. " defense rating", "DEF" },
  -- flat stats
  { "increased defense %+" .. N, "DEF" }, { "increases defense by " .. N, "DEF" },
  { "^equip: %+" .. N .. " attack power%.?$", "AP" },
  { "increases attack power by " .. N, "AP" },
  { "increases ranged attack power by " .. N, "RAP" }, { "^equip: %+" .. N .. " ranged attack power%.?$", "RAP" },
  { "increases damage and healing done by magical spells and effects by up to " .. N, "SP" },
  { "increases damage and healing done by magical spells and effects by up to " .. N, "HEAL" },
  { "increases spell power by " .. N, "SP" }, { "increases spell power by " .. N, "HEAL" },
  { "increases damage done by magical spells and effects by up to " .. N, "SP" },
  { "increases healing done by spells and effects by up to " .. N, "HEAL" },
  { "increases healing done by up to " .. N, "HEAL" },
  { "and damage done by up to " .. N .. " for all magical spells", "SP" },
  { "restores " .. N .. " mana per 5 sec%.?$", "MP5" },   -- (not "... to your Imp", "... in Haunted areas")
  { "increases the block value of your shield by " .. N, "BLOCKVAL" },
}
RG.LINE_PATTERNS = LINE_PATTERNS
-- conditional bonuses no weight measures: only against some creatures, only in some forms, a chance on hit, a use
local CONDITIONAL = { "when fighting", " against ", "forms only", "chance on hit", "chance on melee", "chance when hit",
  " to your ", " areas", "while ", " for your pet" }

local function blank()
  return { STR = 0, AGI = 0, STA = 0, INT = 0, SPI = 0, AP = 0, RAP = 0, CRIT = 0, HIT = 0, SP = 0,
           SP_HOLY = 0, SP_FIRE = 0, SP_NATURE = 0, SP_FROST = 0, SP_SHADOW = 0, SP_ARCANE = 0,
           DPS = 0, SPEED = 0, HEAL = 0, MP5 = 0, SCRIT = 0,
           ARMOR = 0, DEF = 0, DODGE = 0, PARRY = 0, BLOCK = 0, BLOCKVAL = 0,
           HASTE = 0, RHASTE = 0, EXPERTISE = 0, FAP = 0 }
end

-- raw: GetItemStats' table (or nil); lines: the tooltip's { leftText, rightText } lines (or nil). Pure: the audit
-- (tools/audit/stats.py) calls it directly.
function RG.ParseItemStats(raw, lines)
  local s, tab, txt = blank(), {}, {}
  if raw then
    for k, v in pairs(raw) do
      local m = STAT_KEYS[k]
      if m and type(v) == "number" then
        tab[m[1]] = (tab[m[1]] or 0) + v / m[2]
        if m[3] then tab[m[3]] = (tab[m[3]] or 0) + v / m[2] end
      end
      if (k == "ITEM_MOD_DAMAGE_PER_SECOND_SHORT" or k == "ITEM_MOD_DAMAGE_PER_SECOND") and type(v) == "number" then s.DPS = v end
    end
  end
  -- in the text too, each stat counts once, at its largest: the game can show one stat in two wordings (its stat line
  -- and its spell's line), and one line can match more than one pattern
  local seenLine = {}
  local function put(key, v) if v > (txt[key] or 0) then txt[key] = v end end
  for _, line in ipairs(lines or {}) do
    local t = type(line.leftText) == "string" and line.leftText:lower()
    if t then t = t:gsub("%s+$", "") end
    if t and not seenLine[t] then
      seenLine[t] = true
      local r = type(line.rightText) == "string" and line.rightText:lower()
      local sp = r and r:match("speed (%d+%.%d+)")
      if sp then s.SPEED = tonumber(sp) end
      local dps = t:match("^%(([%d%.]+) damage per second%)")
      if dps and s.DPS == 0 then s.DPS = tonumber(dps) end
      local armor = t:match("^(%d+) armor$")
      if armor then put("ARMOR", tonumber(armor)) end
      local block = t:match("^(%d+) block$")
      if block then put("BLOCKVAL", tonumber(block)) end
      if t:find("^equip:") then
        -- feral attack power ("... in Cat, Bear, Dire Bear and Moonkin forms only") counts only in those forms
        if t:find("forms only") then
          local fap = t:match("attack power by " .. N) or t:match("%+" .. N .. " attack power")
          if fap then put("FAP", tonumber(fap)) end
        end
        local cond = false
        for _, c in ipairs(CONDITIONAL) do if t:find(c, 1, true) then cond = true end end
        if not cond then
          local school, n = t:match("increases damage done by (%a+) spells and effects by up to " .. N)
          if school and SCHOOL[school] then put(SCHOOL[school], tonumber(n)) end
          for _, p in ipairs(LINE_PATTERNS) do
            local n = t:match(p[1])
            if n and tonumber(n) then put(p[2], tonumber(n) / (p[3] or 1)) end
          end
        end
      end
    end
  end
  -- table and text: the larger of the two, never the sum (a stat only in the table counts as it is, a penalty too)
  for k in pairs(s) do
    local a, b = tab[k], txt[k]
    if a and b then s[k] = math.max(a, b) elseif a then s[k] = a elseif b then s[k] = b end
  end
  return s
end

--- What a score can't tell you about an item, from its tooltip's lines and your class's name: { effect = the first
--- line no weight measures (a use, a chance on hit, a bonus only against some creatures or in some forms, an Equip
--- line none of the patterns reads), notMine = true when the item's classes leave yours out, skill = { name, rank }
--- when wearing it takes a profession ("Requires Engineering (230)": WoW Forever's engineering goggles, cloaks and
--- belts) }. Pure.
function RG.ReadAside(lines, mine)
  local m = {}
  local allowed = type(ITEM_CLASSES_ALLOWED) == "string" and ITEM_CLASSES_ALLOWED or "Classes: %s"
  local classPattern = "^" .. allowed:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)")
  local needs = type(ITEM_MIN_SKILL) == "string" and ITEM_MIN_SKILL or "Requires %s (%d)"
  local skillPattern = "^" .. needs:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.-)"):gsub("%%d", "(%%d+)") .. "$"
  for _, line in ipairs(lines) do
    local plain = type(line.leftText) == "string" and not (RG.IsSecret and RG.IsSecret(line.leftText)) and line.leftText
    if plain then
      local classes = plain:match(classPattern)
      if classes and mine and not classes:find(mine, 1, true) then m.notMine = true end
      local skill, rank = plain:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match(skillPattern)
      if skill and tonumber(rank) and not m.skill then m.skill = { name = skill, rank = tonumber(rank) } end
      local t = plain:lower():gsub("%s+$", "")
      local effect = t:find("^use:") or t:find("^chance on hit:")
      if not effect and t:find("^equip:") then
        local read = false
        local cond = false
        for _, c in ipairs(CONDITIONAL) do if t:find(c, 1, true) then cond = true end end
        if not cond then
          local school = t:match("increases damage done by (%a+) spells and effects by up to ")
          if school and SCHOOL[school] then read = true end
          for _, p in ipairs(LINE_PATTERNS) do if not read and t:match(p[1]) then read = true end end
        end
        effect = not read
      end
      if effect and not m.effect then m.effect = (plain:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
    end
  end
  return m
end
local aside = {}
local function readAside(link)
  local m = aside[link]
  if m then return m end
  local data = C_TooltipInfo and C_TooltipInfo.GetHyperlink and C_TooltipInfo.GetHyperlink(link)
  local lines = data and data.lines
  if not (lines and #lines > 1) then return nil end   -- (not loaded yet: ask again later)
  m = RG.ReadAside(lines, UnitClass and UnitClass("player"))
  aside[link] = m
  return m
end
function RG.UnscoredEffect(link) local m = link and readAside(link); return m and m.effect or nil end
function RG.ClassAllows(link) local m = link and readAside(link); return not (m and m.notMine) end
-- can you wear it with the professions you have? (Rose Colored Goggles need Engineering 230 in WoW Forever, and have no
-- level to wait for: they are no upgrade for anyone else)
function RG.SkillAllows(link)
  local m = link and readAside(link)
  local need = m and m.skill
  if not need then return true end
  return ((RG.Skill and RG.Skill(need.name)) or 0) >= need.rank
end

local cache = {}
-- (everything read from tooltips: the stats, and whose piece it is and what it needs)
local missAt, missVal = {}, {}
function RG.ClearScoreCache() wipe(cache); wipe(aside); wipe(missAt); wipe(missVal); if RG.Touch then RG.Touch() end end   -- (and what was weighed with them: RG.Touch)
function RG.GetStats(link)
  if not link then return nil end
  if cache[link] then return cache[link] end
  -- An item the game hasn't loaded yet: asking again for its tooltip on every call (a gear pass asks for every piece on
  -- your lists, several times) made the game build hundreds of tooltips and send the item-data events back in a burst
  -- (Stutter Alert: 100 to 190 ms every 90 seconds, then a 700 ms stall). Once is enough for the next 15 seconds.
  local now = GetTime and GetTime() or 0
  local at = missAt[link]
  if at and now >= at and now - at < 15 then return missVal[link] end
  local raw = GetItemStats and GetItemStats(link)
  local data = C_TooltipInfo and C_TooltipInfo.GetHyperlink and C_TooltipInfo.GetHyperlink(link)
  local s = RG.ParseItemStats(raw, data and data.lines)
  -- (the same lines tell RG.ClassAllows and RG.UnscoredEffect what they need, without a second look at the tooltip)
  if data and data.lines and #data.lines > 1 and not aside[link] then aside[link] = RG.ReadAside(data.lines, UnitClass and UnitClass("player")) end
  -- Only remember the result once the item's data has actually loaded.
  if raw or (data and data.lines and #data.lines > 1) then cache[link] = s; missAt[link] = nil; missVal[link] = nil
  else missAt[link] = now; missVal[link] = s end
  return s
end

-- ---------------------------------------------------------------------------
-- Scoring
-- ---------------------------------------------------------------------------
local RANGED_LOC = { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true }
-- How much of a weapon's damage counts, by the class's weapon model (Classes/<Class>.lua):
-- 2H = one big two-hander, DW = two one-handers, caster/feral = weapon damage doesn't count,
-- ranged = the ranged weapon is the big one (melee weapons only count a little).
local MULT_2H = { ["2H"] = 1, DW = 0.75, ranged = 1, caster = 0, feral = 1, tank = 0.6 }
local MULT_1H = { ["2H"] = 0.55, DW = 1, ranged = 0.55, caster = 0, feral = 0.55, tank = 1 }

-- Can this character wear or wield it? (armor type, weapon skill, shields, relics)
function RG.CanUse(link)
  local C = RG.ActiveClass
  if not (C and C.weapons) or not GetItemInfoInstant then return true end
  local _, _, _, loc, _, classID, subID = GetItemInfoInstant(link)
  if not classID then return true end
  if classID == 2 then
    if subID == 14 or subID == 20 then return true end   -- miscellaneous, fishing poles
    if not C._weaponSet then C._weaponSet = {}; for _, w in ipairs(C.weapons) do C._weaponSet[w] = true end end
    return C._weaponSet[subID] or false
  elseif classID == 4 then
    if subID == 0 or loc == "INVTYPE_CLOAK" then return true end
    if subID == 6 then return C.shield and true or false end
    if subID >= 7 and subID <= 9 then return C.relic == subID end
    local from = C.armor and C.armor[subID]
    return from ~= nil and (UnitLevel("player") or 1) >= from
  end
  return true
end

-- When the default weights change (a new wowsims/forever update), every saved weight still at the old default moves to
-- the new one; a weight you set yourself (/wp weight) stays yours.
function RG.SyncDefaultWeights()
  local db = RG.db
  if not (db and db.weights and RG.DEFAULT_WEIGHTS) then return end
  local cls = RG.PLAYER_CLASS or "PALADIN"
  local m = RG.MainSpec and RG.MainSpec()
  local key = m and m.key or "main"
  db.weightsBase = db.weightsBase or {}
  local id = cls .. ":" .. key
  local base = db.weightsBase[id]
  local hand = RG.HAND_WEIGHTS and RG.HAND_WEIGHTS[cls] and RG.HAND_WEIGHTS[cls][key]
  local changed = false
  local nb = {}
  for k, v in pairs(RG.DEFAULT_WEIGHTS) do
    local was
    if base then was = base[k] elseif hand then was = hand[k] end
    local cur = db.weights[k]
    if cur == nil or (was ~= nil and math.abs(cur - was) < 1e-6 and cur ~= v) then db.weights[k] = v; changed = true end
    nb[k] = v
  end
  db.weightsBase[id] = nb
  if changed and RG.ClearScoreCache then RG.ClearScoreCache() end
end

-- Level scaling. The weights are level-60 values (wowsims/forever simulates level 60): there 1% crit is worth about
-- 2.4% of everything your Attack Power and weapon add up to. Lower down that total is much smaller (less Attack Power,
-- a slower, weaker weapon), so 1% crit, hit, haste, dodge... is worth fewer points of Strength or Attack Power. Those
-- weights scale with a typical character's Attack Power plus 14 x weapon DPS at your level (about 20 x level + 80),
-- reaching the full value at 60. Flat stats (Strength, Attack Power, spell damage, Stamina) and weapon DPS don't scale:
-- they are what the percents are measured against. tools/gear/gen.py uses the same formula for the gear lists.
RG.LEVEL_SCALED = { CRIT = true, HIT = true, HASTE = true, RHASTE = true, EXPERTISE = true, SCRIT = true,
  DODGE = true, PARRY = true, BLOCK = true, DEF = true }
function RG.LevelFactor(lvl)
  lvl = lvl or (UnitLevel and UnitLevel("player")) or 60
  if type(lvl) ~= "number" or lvl <= 0 then lvl = 60 end
  return math.max(0.15, math.min(1, (lvl + 4) / 64))
end
-- the weight that counts right now: level-scaled for the percent stats
-- Agility and Intellect: for a damage spec (weights per Attack Power or Ranged AP) most of their worth is the crit they
-- give (in WoW Forever Intellect gives a Ret Paladin or Enhancement Shaman about as much crit as Agility does), so that
-- part scales with your level like crit itself. The part that is Attack Power stays: Agility gives a Rogue 1 AP, a Cat
-- 1 AP, a Hunter 2 ranged AP. tools/gear/gen.py's score() does the same.
RG.AGI_AP = { ROGUE = { AP = 1 }, DRUID = { AP = 1 }, HUNTER = { RAP = 2 } }
local function critPart(w, k, v, f, cls)
  if not (w.AP == 1 or w.RAP == 1) then return v end      -- casters, healers and tanks: as they are
  local flat = 0
  if k == "AGI" then for stat, per in pairs(RG.AGI_AP[cls or ""] or {}) do flat = flat + per * (w[stat] or 0) end end
  flat = math.min(v, flat)
  return flat + (v - flat) * f
end
function RG.EffWeight(w, k, f, cls)
  local v = w[k]
  if not v then return nil end
  f = f or RG.LevelFactor()
  if RG.LEVEL_SCALED[k] then v = v * f
  elseif (k == "AGI" or k == "INT") and v > 0 then v = critPart(w, k, v, f, cls or RG.PLAYER_CLASS) end
  return v
end

-- parts (optional): filled with each stat's share of the score, for the tooltip's breakdown
-- Ret builds (Gear tab): wowsims/forever weighs Ret gear for two builds, Unsealed Wrath (the default) and Holy Shock.
-- Switching puts the chosen build's weights into the class's and the Ret spec's tables; your untouched saved weights
-- follow (RG.SyncDefaultWeights), ones you set yourself stay.
RG.RET_BUILDS = { { key = "unsealed", label = "Unsealed Wrath", sim = "ret" }, { key = "holyshock", label = "Holy Shock", sim = "ret_holyshock" } }
function RG.RetBuild() return (RG.db and RG.db.retBuild) or "unsealed" end
function RG.ApplySimBuild()
  if RG.PLAYER_CLASS ~= "PALADIN" then return end
  local sims = RG.SIM_WEIGHTS and RG.SIM_WEIGHTS.PALADIN
  local hand = RG.HAND_WEIGHTS and RG.HAND_WEIGHTS.PALADIN and RG.HAND_WEIGHTS.PALADIN.ret
  if not (sims and sims.ret and hand) then return end
  local pick = sims.ret
  for _, b in ipairs(RG.RET_BUILDS) do if b.key == RG.RetBuild() and sims[b.sim] then pick = sims[b.sim] end end
  local targets = { RG.CLASSES and RG.CLASSES.PALADIN and RG.CLASSES.PALADIN.weights }
  for _, s in ipairs((RG.SPECS or {}).PALADIN or {}) do if s.key == "ret" and s.weights then targets[#targets + 1] = s.weights end end
  for _, t in pairs(targets) do
    for _, b in ipairs(RG.RET_BUILDS) do for k in pairs(sims[b.sim] or {}) do t[k] = hand[k] end end
    for k, v in pairs(pick) do t[k] = v end
  end
end
function RG.SetRetBuild(key)
  if not RG.db then return end
  RG.db.retBuild = key
  RG.ApplySimBuild()
  if RG.ApplyMainSpec then RG.ApplyMainSpec(true) end
  RG.SyncDefaultWeights()
  if RG.ClearScoreCache then RG.ClearScoreCache() end
  if RG.CompareReset then RG.CompareReset() end
  if RG.UpdateBagArrows then pcall(RG.UpdateBagArrows) end
  if RG.RefreshUI then RG.RefreshUI() end
end

-- The score of a stat table (RG.GetStats) for an item that goes in equip slot loc. Pure: the audit
-- (tools/audit/stats.py) checks it against tools/gear/gen.py's score() for every item, class, spec and level.
-- f: level factor (default: yours); parts (optional): filled with each stat's share, for the tooltip's breakdown
function RG.ScoreStats(s, loc, slot, w, model, f, parts, ilvl, cls)
  f = f or RG.LevelFactor()
  local score = 0
  for k, v in pairs(s) do
    if k ~= "DPS" and k ~= "SPEED" and v ~= 0 and w[k] then
      local c = v * RG.EffWeight(w, k, f, cls)
      score = score + c
      if parts then parts[k] = (parts[k] or 0) + c end
    end
  end
  if s.DPS > 0 then
    model = model or "2H"
    local wd, sp = 0, 0
    if RANGED_LOC[loc] then
      wd = s.DPS * (w.RANGED_DPS or 0)
    else
      local twoH = loc == "INVTYPE_2HWEAPON"
      local mult
      if twoH then mult = MULT_2H[model] or 1
      elseif slot == 17 or loc == "INVTYPE_WEAPONOFFHAND" then mult = model == "DW" and 0.5 or 0
      else mult = MULT_1H[model] or 1 end
      wd = s.DPS * (w.WEAPON_DPS or 0) * mult
      if twoH and model == "2H" and s.SPEED > 3.0 then sp = (s.SPEED - 3.0) * 10 * (w.SLOW_BONUS or 0) end
      if model == "DW" and not twoH and slot ~= 17 and s.SPEED > 2.6 then sp = (s.SPEED - 2.6) * 10 * (w.SLOW_BONUS or 0) end
    end
    score = score + wd + sp
    if parts then parts.WEAPON = (parts.WEAPON or 0) + wd; if sp ~= 0 then parts.SPEED = (parts.SPEED or 0) + sp end end
  end
  -- a libram, idol or totem changes one of your spells, which no stat weight measures: rank it by item level
  -- (the gear generator does the same, so the lists and this agree)
  if score <= 0 and loc == "INVTYPE_RELIC" and type(ilvl) == "number" then
    score = ilvl * 0.5
    if parts then parts.RELIC = (parts.RELIC or 0) + score end
  end
  return score
end

-- Score an item for you. hitRoom = how much hit % still counts before the cap (nil = all of it); slot = the inventory
-- slot it would go in (17 = off-hand); parts (optional): filled with each stat's share, for the tooltip's breakdown.
-- w and model are optional: the 2nd spec's set scores with its spec's weights and weapon model.
function RG.Score(link, hitRoom, slot, w, model, parts)
  local s = RG.GetStats(link)
  if not s then return 0 end
  if not RG.CanUse(link) then return 0 end
  w = w or RG.db.weights
  if hitRoom and s.HIT > 0 then
    local c = {}; for k, v in pairs(s) do c[k] = v end
    c.HIT = math.max(0, math.min(s.HIT, hitRoom)); s = c
  end
  local loc = RG.EquipLoc(link)
  local ilvl = loc == "INVTYPE_RELIC" and select(4, GetItemInfo(link)) or nil
  return RG.ScoreStats(s, loc, slot, w, model or RG.WEAPON_MODEL or "2H", nil, parts, ilvl)
end

-- Total hit % from equipped gear plus talents.
-- Hit from your talents, read from each talent's own tooltip (the text of the rank you have), so it follows what the game says
-- and not a list of ours: "Increases your chance to hit with melee attacks and spells by 3%", "Increases your hit chance by
-- 3%". WoW Forever merges melee, ranged and spell hit into one stat, so a talent's hit counts once whatever it applies to.
-- A talent that changes a debuff, a trap or one ability's hit isn't a stat and is left out. /wp talenthit N sets it by hand,
-- /wp talenthit auto goes back to reading it.
local TALENT_HIT_PATTERNS = { "chance to hit[^%d]-by (%d+%.?%d*)%%", "hit chance by (%d+%.?%d*)%%" }
local TALENT_HIT_NOT = { "trap", "feign", "abilit", "reduc", "enem", "target", "opponent", "against", "when ", "while ", "after " }
local talentHit, talentHitList, talentHitWhy
local TALENT_TIP = "WaypathTalentScan"
-- (also tested by tools/harness/checks/talenthit.lua)
function RG.TalentHitFromLines(lines)
  for _, raw in ipairs(lines) do
    local t = tostring(raw):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower()
    if t:find("^next rank") then break end   -- (what the next rank would give isn't yours yet)
    -- (only the words up to the percent say what it is the hit of: "...hit chance by 3% and reduces the duration of..." is a hit)
    for _, pat in ipairs(TALENT_HIT_PATTERNS) do
      local _, e, pct = t:find(pat)
      if pct then
        local upto, skip = t:sub(1, e), false
        for _, w in ipairs(TALENT_HIT_NOT) do if upto:find(w, 1, true) then skip = true end end
        if not skip then return tonumber(pct) end
      end
    end
  end
  return 0
end
local talentHitAt = 0
function RG.TalentHit()
  -- (read again after a minute: at login the talents may not have been there yet)
  local now = GetTime and GetTime() or 0
  if talentHit and now - talentHitAt < 60 then return talentHit, talentHitList end
  talentHitAt = now
  local total, list = 0, {}
  talentHitWhy = nil
  local tabs = GetNumTalentTabs and select(2, pcall(GetNumTalentTabs))
  if not (type(tabs) == "number" and tabs > 0 and GetTalentInfo and CreateFrame) then talentHitWhy = "this game doesn't list your talents the classic way"
  else
    local tip = _G[TALENT_TIP]
    if not tip then local ok, f = pcall(CreateFrame, "GameTooltip", TALENT_TIP, nil, "GameTooltipTemplate"); tip = ok and f or nil end
    if not (tip and tip.SetTalent) then talentHitWhy = "this game can't show a talent's tooltip to read"
    else
      for tab = 1, tabs do
        local n = select(2, pcall(GetNumTalents, tab))
        for i = 1, (type(n) == "number" and n or 0) do
          local ok, name, _, _, _, rank = pcall(GetTalentInfo, tab, i)
          if ok and type(name) == "string" and type(rank) == "number" and rank > 0 then
            pcall(tip.SetOwner, tip, UIParent, "ANCHOR_NONE"); pcall(tip.ClearLines, tip)
            if pcall(tip.SetTalent, tip, tab, i) then
              local lines = {}
              for k = 2, (tip.NumLines and tip:NumLines() or 0) do
                local fs = _G[TALENT_TIP .. "TextLeft" .. k]
                local txt = fs and fs.GetText and fs:GetText()
                if type(txt) == "string" and not (RG.IsSecret and RG.IsSecret(txt)) then lines[#lines + 1] = txt end
              end
              local pct = RG.TalentHitFromLines(lines)
              if pct > 0 then total = total + pct; list[#list + 1] = { name = name, rank = rank, pct = pct } end
            end
          end
        end
      end
      pcall(tip.Hide, tip)
    end
  end
  talentHit, talentHitList = total, list
  return total, list
end
-- what the gear screen counts: yours set by hand, else what the talents give
function RG.TalentHitUsed()
  local by = tonumber(RG.db and RG.db.talentHit) or 0
  if by > 0 then return by, "set by hand" end
  return (RG.TalentHit()), "talents"
end
do
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD", "TRAIT_CONFIG_UPDATED" }) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function() talentHit, talentHitList = nil, nil end)
end
function RG.CurrentHit()
  local total = RG.TalentHitUsed()
  for slot = 1, 18 do
    local link = GetInventoryItemLink("player", slot)
    if link then total = total + (RG.GetStats(link).HIT or 0) end
  end
  return total
end

-- Compare an item with what you'd replace. Returns delta, replacedSlot, newScore, oldScore.
-- While you hold a fishing pole (or nothing) your real weapon is in your bags:
-- upgrades are measured against the last weapon you wore, as long as you still have it.
local function isPole(l)
  if not l then return false end
  local info = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
  if not info then return false end
  local _, _, _, _, _, classID, subID = info(l)
  return classID == 2 and subID == 20
end
RG.IsFishingPole = isPole
local function rememberWeapons()
  if not RG.db then return end
  local mh = GetInventoryItemLink("player", 16)
  if mh and not isPole(mh) then
    RG.db.lastWeapons = { [16] = mh, [17] = GetInventoryItemLink("player", 17) }
  end
end
RG.RememberWeapons = rememberWeapons
local function wornLink(slot)
  local l = GetInventoryItemLink("player", slot)
  if slot ~= 16 and slot ~= 17 then return l end
  local mh = GetInventoryItemLink("player", 16)
  if mh and not isPole(mh) then return l end
  local lw = RG.db and RG.db.lastWeapons
  local keep = lw and lw[slot]
  if keep and RG.ItemCount(keep) > 0 then return keep end
  if slot == 16 and isPole(mh) then return RG.BestBagWeapon and RG.BestBagWeapon() or nil end
  return l
end
-- The best main-hand weapon in your bags (used while a fishing pole is in your hands
-- and no weapon was remembered yet). Cached until your bags change.
local bagBest, bagDirty = nil, true
function RG.BestBagWeapon()
  if not bagDirty then return bagBest end
  bagDirty, bagBest = false, nil
  local C = C_Container
  local numSlots = (C and C.GetContainerNumSlots) or GetContainerNumSlots
  local itemLink = (C and C.GetContainerItemLink) or GetContainerItemLink
  if not (numSlots and itemLink) then return nil end
  local best, bestScore
  for bag = 0, 4 do
    for slot = 1, (numSlots(bag) or 0) do
      local l = itemLink(bag, slot)
      local loc = l and RG.EquipLoc(l)
      if loc and (loc == "INVTYPE_2HWEAPON" or loc == "INVTYPE_WEAPON" or loc == "INVTYPE_WEAPONMAINHAND") and not isPole(l) and (not RG.CanUse or RG.CanUse(l)) then
        local sc = RG.Score(l, nil, 16) or 0
        if not bestScore or sc > bestScore then best, bestScore = l, sc end
      end
    end
  end
  bagBest = best
  return best
end
do
  local bf = CreateFrame("Frame")
  pcall(bf.RegisterEvent, bf, "BAG_UPDATE_DELAYED")
  bf:SetScript("OnEvent", function() bagDirty = true end)
end
RG.WornLink = wornLink
do
  local f = CreateFrame("Frame")
  pcall(f.RegisterEvent, f, "PLAYER_EQUIPMENT_CHANGED"); pcall(f.RegisterEvent, f, "PLAYER_ENTERING_WORLD")
  f:SetScript("OnEvent", function() pcall(rememberWeapons) end)
end

-- onlySlot: compare against that one slot (the gear lists use it to suggest a different ring or trinket for each slot)
-- parts (optional): filled with the stat-by-stat difference for the slot the answer picks (the tooltip's breakdown)
local function compareRaw(link, onlySlot, parts)
  local loc = RG.EquipLoc(link)
  local slots = loc and RG.EQUIP_SLOTS[loc]
  if not slots then return nil end
  if onlySlot then
    local fits = false
    for _, s in ipairs(slots) do if s == onlySlot then fits = true end end
    if not fits then return nil end
    slots = { onlySlot }
  end
  if not RG.CanUse(link) then return nil end   -- wrong armor type or weapon skill
  -- another class's piece: its tooltip says "Classes: Priest" (Tier 0.5's vendor sets, class quest rewards). GetStats reads
  -- the tooltip first, which tells ClassAllows too
  RG.GetStats(link)
  if not RG.ClassAllows(link) then return nil end
  -- one that takes a profession you don't have to wear (the tooltip's red "Requires Engineering (230)")
  if not RG.SkillAllows(link) then return nil end
  local cap = RG.db.hitCap
  local curHit = RG.CurrentHit()
  local best
  local hitW = RG.EffWeight(RG.db.weights, "HIT") or 0
  for _, slot in ipairs(slots) do
    local pn, po = parts and {} or nil, parts and {} or nil
    local old = wornLink(slot)
    -- the weapon remembered while your hand is empty (wornLink) is this very item: compare it against nothing,
    -- not against itself (a shield had taken a two-hander off, and the two-hander then looked like no upgrade)
    if old and old == link and not GetInventoryItemLink("player", slot) then old = nil end
    local oldScore, oldHit = 0, 0
    if old then oldHit = RG.GetStats(old).HIT; oldScore = RG.Score(old, nil, slot, nil, nil, po) end
    -- Two-hander replaces main hand and off hand together.
    if loc == "INVTYPE_2HWEAPON" then
      local off = wornLink(17)
      if off then oldScore = oldScore + RG.Score(off, nil, 17, nil, nil, po); oldHit = oldHit + RG.GetStats(off).HIT end
    end
    -- Anything in the off hand takes a two-hander off: it replaces that too.
    if slot == 17 then
      local main = wornLink(16)
      if main and main ~= link and RG.EquipLoc(main) == "INVTYPE_2HWEAPON" then
        oldScore = oldScore + RG.Score(main, nil, 16, nil, nil, po); oldHit = oldHit + RG.GetStats(main).HIT
      end
    end
    local hitWithout = curHit - oldHit
    local newScore = RG.Score(link, math.max(0, cap - hitWithout), slot, nil, nil, pn)
    -- Count the old item's hit only up to the cap too.
    if old and oldHit > 0 then
      local capped = math.max(0, math.min(oldHit, cap - hitWithout))
      oldScore = oldScore - (oldHit - capped) * hitW
      if po then po.HIT = (po.HIT or 0) - (oldHit - capped) * hitW end
    end
    local delta = newScore - oldScore
    if not best or delta > best.delta then best = { delta = delta, slot = slot, new = newScore, old = oldScore, pn = pn, po = po } end
  end
  if parts and best then
    for k, v in pairs(best.pn) do parts[k] = (parts[k] or 0) + v end
    for k, v in pairs(best.po) do parts[k] = (parts[k] or 0) - v end
  end
  return best.delta, best.slot, best.new, best.old
end
-- Remembered until your gear, level, talents or stat weights change (or two minutes pass, as a safety net: every 30
-- seconds was a pass over every piece on your lists, twice a minute, for nothing that had changed): the gear lists,
-- the Character panel, tooltips and bag arrows ask about the same items over and over, and each answer costs a
-- tooltip read the first time.
local cmpMemo, cmpT = {}, 0
local brkMemo = {}   -- (the tooltip's "+38 Crit · +12 Strength" line, kept as long as the comparisons are)
function RG.CompareReset() cmpMemo, brkMemo = {}, {} end
function RG.Compare(link, onlySlot)
  if type(link) ~= "string" then return compareRaw(link, onlySlot) end
  local now = GetTime and GetTime() or 0
  if now - cmpT > 120 or now < cmpT then cmpMemo, brkMemo = {}, {}; cmpT = now end
  local key = onlySlot and (link .. "#" .. onlySlot) or link
  local m = cmpMemo[key]
  if m == nil then
    local d, s, n, o = compareRaw(link, onlySlot)
    m = d and { d, s, n, o } or false
    cmpMemo[key] = m
  end
  if not m then return nil end
  return m[1], m[2], m[3], m[4]
end
-- RG.Compare for "is it an upgrade?": a slot you keep (RG.KeptSlot, GearGoals.lua: a tier piece worn there, the set
-- you're going for) gains nothing. A ring or trinket is compared with the other of its pair instead when only one is kept.
-- Returns delta (0 when kept), slot, new score, old score, and why the slot is kept.
local KEEP_PAIR = { [11] = 12, [12] = 11, [13] = 14, [14] = 13 }
function RG.CompareFree(link, onlySlot)
  local d, s, n, o = RG.Compare(link, onlySlot)
  if not (d and s and RG.KeptSlot) then return d, s, n, o end
  local why = RG.KeptSlot(s, link)
  if not why then return d, s, n, o end
  local other = not onlySlot and KEEP_PAIR[s]
  if other and not RG.KeptSlot(other, link) then
    local d2, s2, n2, o2 = RG.Compare(link, other)
    if d2 then return d2, s2, n2, o2 end
  end
  return 0, s, n, n, why
end
do
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "ACTIVE_TALENT_GROUP_CHANGED", "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "SKILL_LINES_CHANGED" }) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function() cmpMemo, brkMemo = {}, {} end)
end

-- "+38 Crit · +12 Strength · -20 Weapon damage": where an upgrade (or a downgrade) comes from, biggest first
local PART_NAME = { STR = "Strength", AGI = "Agility", STA = "Stamina", INT = "Intellect", SPI = "Spirit", AP = "Attack Power",
  RAP = "Ranged AP", FAP = "Feral AP", CRIT = "Crit", SCRIT = "Spell crit", HIT = "Hit", HASTE = "Haste", RHASTE = "Ranged haste",
  EXPERTISE = "Expertise", SP = "Spell power", SP_HOLY = "Holy damage", SP_FIRE = "Fire damage", SP_NATURE = "Nature damage",
  SP_FROST = "Frost damage", SP_SHADOW = "Shadow damage", SP_ARCANE = "Arcane damage", HEAL = "Healing", MP5 = "Mana regen",
  ARMOR = "Armor", DEF = "Defense", DODGE = "Dodge", PARRY = "Parry", BLOCK = "Block", BLOCKVAL = "Block value",
  WEAPON = "Weapon damage", SPEED = "Weapon speed", RELIC = "Item level" }
-- (an item's tooltip is set again several times a second while the mouse rests on it: the line is worked out once)
function RG.ScoreBreakdown(link)
  local kept = type(link) == "string" and brkMemo[link]
  if kept then return kept end
  local parts = {}
  local ok, d = pcall(compareRaw, link, nil, parts)
  if not ok or not d then return nil end
  local list = {}
  for k, v in pairs(parts) do if math.abs(v) >= 0.5 then list[#list + 1] = { k = k, v = v } end end
  if #list == 0 then return nil end
  table.sort(list, function(a, b) return math.abs(a.v) > math.abs(b.v) end)
  local out = {}
  for i = 1, math.min(4, #list) do
    local e = list[i]
    out[#out + 1] = (e.v > 0 and GREEN .. string.format("+%.0f", e.v) or RED .. string.format("%.0f", e.v)) .. "|r " .. GREY .. (PART_NAME[e.k] or e.k) .. "|r"
  end
  local line = table.concat(out, GREY .. "  ·  |r")
  if type(link) == "string" then brkMemo[link] = line end
  return line
end

function RG.FormatDelta(d)
  if not d then return "" end
  if d > 0.5 then return GREEN .. string.format("+%.0f", d) .. "|r"
  elseif d < -0.5 then return RED .. string.format("%.0f", d) .. "|r" end
  return GREY .. "±0|r"
end

-- ---------------------------------------------------------------------------
-- Tooltip line
-- ---------------------------------------------------------------------------
-- Can the item in this tooltip never go on the Auction House? It says so in one of its first lines: bound to you
-- (Soulbound, Binds when picked up, a quest item, account bound), a conjured item, or a locked box ("Locked": the
-- user's report of 2026-12-04, a Thorium Lockbox can't be auctioned but had a Waypath+ AH line). Such an item gets no
-- AH price.
local NO_AUCTION_LINES = {}
for _, k in ipairs({ "ITEM_SOULBOUND", "ITEM_BIND_ON_PICKUP", "ITEM_BIND_QUEST", "ITEM_ACCOUNTBOUND", "ITEM_BNETACCOUNTBOUND", "ITEM_BIND_TO_ACCOUNT",
  "ITEM_BIND_TO_BNETACCOUNT", "ITEM_ACCOUNTBOUND_UNTIL_EQUIP", "ITEM_CONJURED", "LOCKED" }) do
  if type(_G[k]) == "string" then NO_AUCTION_LINES[_G[k]] = true end
end
for _, t in ipairs({ "Soulbound", "Binds when picked up", "Quest Item", "Conjured Item", "Locked" }) do NO_AUCTION_LINES[t] = true end
function RG.TooltipNoAuction(tooltip, data)
  for _, ln in ipairs(data and data.lines or {}) do
    local t = ln.leftText
    if type(t) == "string" and not (RG.IsSecret and RG.IsSecret(t)) and NO_AUCTION_LINES[t] then return true end
  end
  local name = tooltip and tooltip.GetName and tooltip:GetName()
  if name then
    for i = 2, math.min(8, (tooltip.NumLines and tooltip:NumLines()) or 0) do
      local fs = _G[name .. "TextLeft" .. i]
      local ok, t = pcall(function() return fs and fs:GetText() end)
      if ok and type(t) == "string" and not (RG.IsSecret and RG.IsSecret(t)) and NO_AUCTION_LINES[t] then return true end
    end
  end
  return false
end

local function OnTooltip(tooltip, data)
  if not RG.db or RG.CardsOnly() or not RG.Opt("tooltip") or not tooltip.GetItem then return end
  local _, link = tooltip:GetItem()
  if not link then return end
  local loc = RG.EquipLoc(link)
  if not loc or not RG.EQUIP_SLOTS[loc] then return end
  local score = RG.Score(link)
  local delta, _, _, _, kept = RG.CompareFree(link)
  local icon = RG.LOGO_INLINE
  local right
  if kept then right = nil   -- (a slot you keep: no comparison at all, the user's call of 2026-12-21, RG.KeptSlot)
  elseif delta and delta > 0.5 then right = GREEN .. string.format("+%.0f upgrade", delta) .. "|r"
  elseif delta and delta < -0.5 then right = RED .. string.format("%.0f", delta) .. "|r" .. GREY .. " vs worn|r"
  elseif delta then right = GREY .. "same as worn|r" end
  tooltip:AddLine(" ")
  if right then tooltip:AddDoubleLine(icon .. GOLD .. RG.SCORE_NAME .. "|r  " .. string.format("%.0f", score), right)
  else tooltip:AddLine(icon .. GOLD .. RG.SCORE_NAME .. "|r  " .. string.format("%.0f", score)) end
  local why = not kept and delta and math.abs(delta) > 0.5 and RG.ScoreBreakdown and RG.ScoreBreakdown(link)
  if why then tooltip:AddLine(why, 1, 1, 1, true) end
  local id = tonumber(link:match("item:(%d+)"))
  if id then
    local guide = RG.GuideByID and RG.GuideByID[id]
    if guide then tooltip:AddLine(GREY .. "Leveling pick: " .. guide.src .. ", " .. guide.zone .. "|r", 1, 1, 1, true) end
    -- (its Auction House price is Auction.lua's own tooltip line, on every item)
  end
  tooltip:Show()
end

if TooltipDataProcessor and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnTooltip)
else
  GameTooltip:HookScript("OnTooltipSetItem", OnTooltip)
  if ItemRefTooltip then ItemRefTooltip:HookScript("OnTooltipSetItem", OnTooltip) end
end

-- ---------------------------------------------------------------------------
-- Guide lookups
-- ---------------------------------------------------------------------------
RG.GuideByID = {}
for _, g in ipairs(RG.GUIDE) do if g.id then RG.GuideByID[g.id] = g end end

-- Is this guide item an upgrade for you right now? Returns delta or nil if
-- the item data hasn't loaded yet.
-- (g.link: a piece seen in your bags, on the Auction House or made by a recipe you know, with its own random enchant)
function RG.GuideDelta(g, onlySlot)
  local link = g.link
  if not link then
    local _, l = GetItemInfo(g.id)
    if not l then RG.RequestItem(g.id); return nil end
    link = l
  elseif not GetItemInfo(link) then RG.RequestItem(g.id); return nil end
  return RG.Compare(link, onlySlot)   -- delta, slot, new score, old score
end
-- the same, with a slot you keep gaining nothing (RG.CompareFree)
function RG.GuideDeltaFree(g, onlySlot)
  local link = g.link
  if not link then
    local _, l = GetItemInfo(g.id)
    if not l then RG.RequestItem(g.id); return nil end
    link = l
  elseif not GetItemInfo(link) then RG.RequestItem(g.id); return nil end
  return RG.CompareFree(link, onlySlot)
end

-- The best upgrades for you that drop in a dungeon (from your class's gear guide).
-- The gear guide files Lower and Upper Blackrock Spire together ("Blackrock Spire"), and Dire Maul's three wings
-- ("Dire Maul"): the boss (g.src) says which part. A Spire boss not listed as Upper is Lower; a Dire Maul drop from
-- no listed boss (trash, a chest) shows for every wing.
local WING_OF = {}
for wing, bosses in pairs({
  ["Upper Blackrock Spire"] = { "Pyroguard Emberseer", "Solakar Flamewreath", "Warchief Rend Blackhand", "Gyth", "The Beast",
    "General Drakkisath", "Goraluk Anvilcrack", "Jed Runewatcher", "Lord Valthalak" },
  ["Dire Maul East"] = { "Pusillin", "Zevrim Thornhoof", "Hydrospawn", "Lethtendris", "Alzzin the Wildshaper", "Isalien", "Old Ironbark" },
  ["Dire Maul West"] = { "Tendris Warpwood", "Illyanna Ravenoak", "Magister Kalendris", "Immol'thar", "Prince Tortheldrin", "Tsu'zee", "Lord Hel'nurath" },
  ["Dire Maul North"] = { "Guard Mol'dar", "Stomper Kreeg", "Guard Fengus", "Guard Slip'kik", "Captain Kromcrush", "Cho'Rush the Observer", "King Gordok" },
}) do for _, b in ipairs(bosses) do WING_OF[b] = wing end end
local WHOLE = { ["Upper Blackrock Spire"] = "Blackrock Spire", ["Lower Blackrock Spire"] = "Blackrock Spire",
  ["Dire Maul East"] = "Dire Maul", ["Dire Maul West"] = "Dire Maul", ["Dire Maul North"] = "Dire Maul" }
-- (the whole gear list is walked for a dungeon: the answer is kept for ten seconds, or until your gear, your level or
-- the items in your bags change, or a minute passes (10 seconds until 1.86.2: a pass over the whole gear list every 10 seconds, 20 ms at the end of every fight in a dungeon); the Route page asks it of every dungeon each time it draws, the tracker of the ones
-- it recommends)
local dropsMemo, dropsAt, dropsBag, dropsLvl = {}, -99, nil, nil
function RG.DungeonDropsReset() dropsAt = -99 end
function RG.DungeonDrops(routeZone, max)
  local now = GetTime and GetTime() or 0
  local bag, lvl = RG.BagGen and RG.BagGen() or nil, UnitLevel and UnitLevel("player") or nil
  if now - dropsAt > 60 or now < dropsAt or bag ~= dropsBag or lvl ~= dropsLvl then dropsMemo, dropsAt, dropsBag, dropsLvl = {}, now, bag, lvl end
  local kept = dropsMemo[routeZone]
  if kept then
    local res = {}
    for i = 1, math.min(max or 3, #kept) do res[i] = kept[i] end
    return res
  end
  local out = {}
  local loading = false   -- (an item the game hasn't told us about yet: the answer isn't kept)
  local whole = WHOLE[routeZone]
  for _, g in ipairs(RG.GUIDE or {}) do
    -- (the dungeon asked about first, what you own only for its drops: the game was asked about every dungeon's every piece)
    local here = g.id and (g.how == "Dungeon" or g.how == "Chest") and g.zone and g.zone ~= "" and (routeZone:find(g.zone, 1, true) or g.zone:find(routeZone, 1, true))
    if here and not RG.OwnState(g.id) then
      if here and whole and g.zone == whole then
        local wing = WING_OF[g.src or ""]
        if whole == "Blackrock Spire" then here = (wing or "Lower Blackrock Spire") == routeZone
        else here = wing == nil or wing == routeZone end
      end
      if here then
        local d = RG.GuideDeltaFree(g)
        if d == nil then loading = true end
        if d and d > 0.5 then out[#out + 1] = { g = g, d = d } end
      end
    end
  end
  table.sort(out, function(a, b) return a.d > b.d end)
  if not loading then
    local keep = {}
    for i, e in ipairs(out) do keep[i] = e end
    dropsMemo[routeZone] = keep
  end
  for i = #out, (max or 3) + 1, -1 do out[i] = nil end
  return out
end

local wornIds, wornAt = {}, nil   -- the item ids you're wearing, read once a frame (and again when gear changes)
do
  local f = CreateFrame("Frame")
  pcall(f.RegisterEvent, f, "PLAYER_EQUIPMENT_CHANGED"); RG.RegisterPlayerEvent(f, "UNIT_INVENTORY_CHANGED")   -- (yours only: a party member's gear changing is not a change of yours)
  f:SetScript("OnEvent", function() wornAt = nil; dropsAt = -99; RG.ownMemo = nil end)
end
-- (a tracker redraw asks this for every piece on the gear lists, hundreds of calls to the game: the answers are kept
-- while your bags and gear are the same, and for 10 seconds at most; the bank and a stack that grew don't count as a change)
do
  local memo, memoGen, memoAt = {}, nil, -99
  function RG.OwnState(id)
    local now = GetTime and GetTime()
    local bg = RG.BagGen and RG.BagGen() or now
    if RG.ownMemo == nil or bg ~= memoGen or now - memoAt > 60 or now < memoAt then
      RG.ownMemo = true; memoGen, memoAt = bg, now
      for k in pairs(memo) do memo[k] = nil end
    end
    local kept = memo[id]
    if kept ~= nil then return kept or nil end
    if now ~= wornAt then
      wornAt = now
      for k in pairs(wornIds) do wornIds[k] = nil end
      for slot = 1, 18 do
        local l = GetInventoryItemLink("player", slot)
        local i = l and tonumber(l:match("item:(%d+)"))
        if i then wornIds[i] = true end
      end
    end
    local state
    if wornIds[id] then state = "equipped"
    else
      local count = C_Item and C_Item.GetItemCount and C_Item.GetItemCount(id, true) or (GetItemCount and GetItemCount(id, true)) or 0
      if count and count > 0 then state = "owned" end
    end
    memo[id] = state or false
    return state
  end
end

-- ---------------------------------------------------------------------------
-- Professions: returns { Mining = {rank, max}, Blacksmithing = {rank, max} }
-- ---------------------------------------------------------------------------
-- Professions by their English name, whatever language the game client is in (the route data is in English).
-- The game's skill line numbers are the same everywhere; on clients without them, the profession spells' names
-- (which the game translates) tell us which is which.
local SKILL_LINE = { [171] = "Alchemy", [164] = "Blacksmithing", [333] = "Enchanting", [202] = "Engineering", [182] = "Herbalism",
  [165] = "Leatherworking", [186] = "Mining", [393] = "Skinning", [197] = "Tailoring", [185] = "Cooking", [129] = "First Aid", [356] = "Fishing" }
local PROF_SPELL = { Alchemy = 2259, Blacksmithing = 2018, Enchanting = 7411, Engineering = 4036, Leatherworking = 2108, Mining = 2575,
  Skinning = 8613, Tailoring = 3908, Cooking = 2550, ["First Aid"] = 3273, Fishing = 7620 }
-- (Herbalism's spell is "Herb Gathering", so its skill name is listed per language)
local HERB = { ["Herbalism"] = true, ["Kräuterkunde"] = true, ["Herboristerie"] = true, ["Herboristería"] = true, ["Herborismo"] = true,
  ["Erbalismo"] = true, ["Травничество"] = true, ["약초 채집"] = true, ["草药学"] = true, ["草藥學"] = true }
local localToEnglish
function RG.EnglishProf(name)
  if not name or name == "" then return name end
  if RG.PROFESSIONS and RG.PROFESSIONS[name] then return name end
  if HERB[name] then return "Herbalism" end
  if not localToEnglish then
    localToEnglish = {}
    local gsi = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
    for en, sid in pairs(PROF_SPELL) do
      local ok, loc = pcall(gsi, sid)
      if ok and type(loc) == "string" and loc ~= "" then localToEnglish[loc] = en end
    end
  end
  return localToEnglish[name] or name
end
-- (Asked hundreds of times while the gear lists are built, "do you have the skill for this piece", and each time it
-- read every profession from the game into a new table: the answer is kept for the rest of the frame, and dropped the
-- moment a skill changes. Callers only read it.)
-- The skills window's lines: { { name, header, rank, max }, ... }, or nil when the client has none. WoW Forever has them
-- in C_SkillInfo (found 2026-12-09: the old GetNumSkillLines is gone there); an older client in the globals. A line
-- given as a table (as C_ functions often do) is read by the field names such tables use.
local function skillLineFns()
  local SI = C_SkillInfo
  return (SI and SI.GetNumSkillLines) or GetNumSkillLines, (SI and SI.GetSkillLineInfo) or GetSkillLineInfo
end
local function pick(t, keys) for _, k in ipairs(keys) do if t[k] ~= nil then return t[k] end end end
function RG.SkillLines()
  local numFn, infoFn = skillLineFns()
  if not (numFn and infoFn) then return nil end
  local okN, n = pcall(numFn)
  if not okN or type(n) ~= "number" or n <= 0 then return nil end
  local out = {}
  for i = 1, n do
    local ok, a, b, _, d, _, _, g = pcall(infoFn, i)
    if ok then
      if type(a) == "table" then
        out[#out + 1] = { pick(a, { "skillName", "name", "skillLineName" }), pick(a, { "isHeader", "header" }) and true or false,
          tonumber(pick(a, { "skillRank", "rank", "currentRank", "skillLineRank" }) or 0) or 0,
          tonumber(pick(a, { "skillMaxRank", "maxRank", "max", "skillLineMaxRank" }) or 0) or 0 }
      elseif a then
        out[#out + 1] = { a, b and true or false, tonumber(d or 0) or 0, tonumber(g or 0) or 0 }
      end
    end
  end
  return out
end

local profKept, profAt
do
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "SKILL_LINES_CHANGED", "CHAT_MSG_SKILL", "LEARNED_SPELL_IN_TAB", "SPELLS_CHANGED", "PLAYER_ENTERING_WORLD" }) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function() profKept = nil end)
end
function RG.Professions()
  local now = GetTime and GetTime()
  if profKept and now and profAt == now then return profKept end
  local out = {}
  if GetProfessions and GetProfessionInfo then
    local p = { GetProfessions() }
    for i = 1, 6 do
      if p[i] then
        local name, _, rank, max, _, _, line = GetProfessionInfo(p[i])
        name = (line and SKILL_LINE[line]) or RG.EnglishProf(name)
        if name then out[name] = { rank = rank or 0, max = max or 0 } end
      end
    end
  else
    for _, l in ipairs(RG.SkillLines() or {}) do
      if l[1] and not l[2] then out[RG.EnglishProf(l[1])] = { rank = l[3], max = l[4] } end
    end
  end
  profKept, profAt = out, now
  return out
end

-- The zone you're in, by its English name (the route's), whatever language the client is in: from the game's map
-- number, which is the same everywhere. Falls back to the game's own (translated) name for places we don't list.
local INSTANCE_EN = { [389] = "Ragefire Chasm", [43] = "Wailing Caverns", [36] = "The Deadmines", [33] = "Shadowfang Keep", [34] = "The Stockade",
  [48] = "Blackfathom Deeps", [90] = "Gnomeregan", [47] = "Razorfen Kraul", [189] = "Scarlet Monastery", [129] = "Razorfen Downs",
  [70] = "Uldaman", [209] = "Zul'Farrak", [349] = "Maraudon", [109] = "The Temple of Atal'Hakkar", [230] = "Blackrock Depths",
  [229] = "Blackrock Spire", [329] = "Stratholme", [289] = "Scholomance", [429] = "Dire Maul" }
local CITY_EN = { [1454] = "Orgrimmar", [1456] = "Thunder Bluff", [1458] = "Undercity", [1453] = "Stormwind City", [1455] = "Ironforge", [1457] = "Darnassus" }
local mapToZone
local zoneT, zoneV
function RG.ZoneName()
  local now = GetTime and GetTime() or 0
  if zoneV and zoneT == now then return zoneV end
  local loc = (GetRealZoneText and GetRealZoneText()) or ""
  if loc == "" and GetZoneText then loc = GetZoneText() or "" end
  local res = loc
  local inInst = IsInInstance and IsInInstance()
  if inInst and GetInstanceInfo then
    local ok, _, _, _, _, _, _, _, iid = pcall(GetInstanceInfo)
    if ok and iid and INSTANCE_EN[iid] then res = INSTANCE_EN[iid] end
  elseif C_Map and C_Map.GetBestMapForUnit then
    local z = RG.MapZone(C_Map.GetBestMapForUnit("player"))
    if z then res = z end
  end
  zoneT, zoneV = now, res
  return res
end

-- The route's name for the zone a map is in (a cave or a town's map counts as its zone), or nil.
local zoneOfMap = {}
function RG.MapZone(m)
  if not (m and C_Map) then return nil end
  local hit = zoneOfMap[m]
  if hit ~= nil then return hit or nil end
  do
    if not mapToZone then
      -- ZONE_MAPS also names places inside a zone (Ratchet, Auberdine, Valanaar...) with the zone's map: for each map,
      -- the route's zone name wins, then the map's own name, then the first alphabetically (pairs() order is random,
      -- and a player anywhere in the Barrens used to be "in Ratchet", which no route entry is)
      mapToZone = {}
      local routeZone = {}
      for _, r in ipairs(RG.ROUTE or {}) do routeZone[r.zone] = true end
      for z in pairs(RG.ROUTE_ZONE_NAMES or {}) do routeZone[z] = true end
      local function rank(z, m)
        if routeZone[z] then return 0 end
        local info = C_Map.GetMapInfo and C_Map.GetMapInfo(m)
        if info and info.name == z then return 1 end
        return 2
      end
      for z, m in pairs(RG.ZONE_MAPS or {}) do
        local cur = mapToZone[m]
        if not cur then mapToZone[m] = z
        else
          local a, b = rank(z, m), rank(cur, m)
          if a < b or (a == b and z < cur) then mapToZone[m] = z end
        end
      end
      -- (and a map whose own name is a route zone is that zone, whatever places ZONE_MAPS lists on it: Shen'dralas,
      -- which ZONE_MAPS only has as "Shen Dralas" and its places, was "in Bristleback Retreat")
      for mm, z in pairs(mapToZone) do
        if not routeZone[z] then
          local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mm)
          if info and info.name and routeZone[info.name] then mapToZone[mm] = info.name end
        end
      end
      for mm, z in pairs(CITY_EN) do mapToZone[mm] = z end
    end
  end
  local res, cur, guard = false, m, 0
  while cur and guard < 6 do
    guard = guard + 1
    if mapToZone[cur] then res = mapToZone[cur]; break end
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(cur)
    cur = info and info.parentMapID
    if info and info.mapType and info.mapType <= 2 then break end   -- (reached the continent: not a listed zone)
  end
  zoneOfMap[m] = res
  return res or nil
end

-- Which of the game's quest objectives is our objective #k? By its text (English clients), or else by position
-- when the quest has the same number of objectives in both (other languages).
-- Does the game's objective line belong to this name? It contains it, and no longer name of the same quest that also
-- contains it is in the line too: "Firegut Ogre" is not "Firegut Ogre Mage slain: 0/6" (Extinguish the Firegut: with
-- the ogres done, the mages' line was read as theirs, and the arrow stayed on the ogres).
local function owns(text, name, qdo)
  if not (text and name) then return false end
  if not text:find(name, 1, true) then
    -- a place in our data says what to do there, "Use Bag of Enchanted Seeds: the Ruined Ballista"; the game counts it
    -- by the thing, "Ruined Ballista reclaimed: 0/1" (Violence Into Verdure: unmatched, the game's line became a
    -- "Kill Ruined Ballista reclaimed" of its own)
    local thing = name:match(":%s+[Tt]he%s+(.+)$") or name:match(":%s+(.+)$")
    if not (thing and #thing >= 4 and text:find(thing, 1, true)) then return false end
    name = thing
  end
  for _, x in ipairs(qdo) do
    local n2 = x[2]
    if n2 and #n2 > #name and n2:find(name, 1, true) and text:find(n2, 1, true) then return false end
  end
  return true
end
function RG.MatchObjective(objs, qdo, k)
  local d = qdo and qdo[k]
  if not (d and objs) then return nil end
  -- (several objectives with the same name, Valuable Vantages' three "Credit"s: the n-th of that name is the game's n-th)
  local nth = 0
  for i = 1, k do if qdo[i][2] == d[2] then nth = nth + 1 end end
  for _, o in ipairs(objs) do
    if owns(o.text, d[2], qdo) then
      nth = nth - 1
      if nth == 0 then return o end
    end
  end
  -- (fewer of that name in the game than in the data: the last one there is)
  for i = #objs, 1, -1 do local o = objs[i]; if owns(o.text, d[2], qdo) then return o end end
  if #objs == #qdo then
    -- only when no objective of this quest matches by text (so an English client never guesses)
    for _, x in ipairs(qdo) do for _, o in ipairs(objs) do if o.text and o.text:find(x[2], 1, true) then return nil end end end
    return objs[k]
  end
  return nil
end
-- An item a quest asks for that nothing drops, made from one that does (an objective's 8th value, tools/objectives/made.json:
-- Coagulated Rot, from 7 Living Rot ground with the Mortar and Pestle). The game counts only the made item, so what to do
-- for it now comes from your bags: { okind = "i", label = "Living Rot", have = 3, need = 7 } while you collect, then
-- { okind = "e", label = "Use the Mortar and Pestle to make Coagulated Rot", ready = true }. nil for any other objective,
-- or once the quest log's line (game) is done.
-- An object used with an item you loot first, which the quest log doesn't count (an object objective's 10th value,
-- tools/objectives/gen.py: Samuel's Remains from Samuel Fipps, then buried at Marla's Grave) is the same kind of thing:
-- { okind = "i", label = "Samuel's Remains", have = 0, need = 1, fetch = that value } until it's in your bags, then nil
-- (the objective as it is: bury them at the grave).
-- A creature summoned with an item (a kill objective's 10th value from RG.LinkSummons: Lillith Nefara, for Proving
-- Allegiance) is the same kind of thing: { okind = "i", label = "Candle of Beckoning", fetch = that value } until it's
-- in your bags, then { okind = "e", label = "Click Lillith's Dinner Table to summon Lillith Nefara" }, and once she's
-- summoned (the summoning quest handed in, within SUMMON_STAYS seconds) nil: kill her.
local SUMMON_STAYS = 300
local summonedAt = {}   -- [summoning quest ID] = GetTime() when it was handed in
do
  local f = CreateFrame("Frame")
  pcall(f.RegisterEvent, f, "QUEST_TURNED_IN")
  f:SetScript("OnEvent", function(_, _, qid)
    if qid and RG.SUMMON_OF and RG.SUMMON_OF[qid] and RG.SUMMON_OF[qid].role == "summon" then
      summonedAt[qid] = GetTime and GetTime() or 0
      if RG.ForgetQuestSpots then RG.ForgetQuestSpots() end
      if RG.Touch then RG.Touch() end
    end
  end)
end
local function summonedNow(sid)
  local t, now = summonedAt[sid], GetTime and GetTime() or 0
  return t and now >= t and now - t < SUMMON_STAYS or false
end
-- Items to get before an objective can be done, which the quest log doesn't count (d.first, GetFirst.lua): the first one
-- still missing, { okind = "i", label = "Wooden Key", have = 0, need = 1, fetch = its row }, or for things somebody hands
-- you, all of theirs, { okind = "e", label = "Get E.C.A.C. and Thieves' Tools", ... }; with them all, what to make of them
-- when that's the objective's own item ({ okind = "e", label = "Use the cover...", ready = true }), else nil: the
-- objective as it is. Once you've had them all, one used up (a carcass laid out) sends you back only after GOT_STAYS seconds.
local GOT_STAYS = 180
local function getFirst(e, game, count)
  if not count or #e.items == 0 then return nil end
  local function have(id) return tonumber(count(id)) or 0 end
  if e.made and have(e.made) > 0 then return nil end
  local now = GetTime and GetTime() or 0
  local left = math.max(1, (game and tonumber(game.numRequired) or 1) - (game and tonumber(game.numFulfilled) or 0))
  local function want(it) return (it.left and left or it.n or 1) * (it.per or 1) end
  local from = 1
  if e.chain then for i, it in ipairs(e.items) do if have(it[1]) >= want(it) then from = i + 1 end end end
  local first, any
  for i = from, #e.items do
    local it = e.items[i]
    if have(it[1]) > 0 then any = true end
    if not first and have(it[1]) < want(it) then first = it end
  end
  local kept = RG.db and RG.db.getFirst
  if not first then
    e.had = now
    if e.keep and RG.db then RG.db.getFirst = kept or {}; RG.db.getFirst[e.key] = true end
    return e.make and { okind = "e", label = e.make, ready = true } or nil
  end
  if e.keep and kept and kept[e.key] then
    if any then return nil end
    kept[e.key] = nil
  elseif not e.keep and e.had and now >= e.had and now - e.had < (e.stays or GOT_STAYS) then return nil end
  if not first.who then return { okind = "i", label = first[2], have = have(first[1]), need = want(first), fetch = first } end
  local names, got, all = {}, 0, 0
  for i = from, #e.items do
    local it = e.items[i]
    if it.who == first.who then
      all = all + 1
      if have(it[1]) >= want(it) then got = got + 1 else names[#names + 1] = it[2] end
    end
  end
  return { okind = "e", label = "Get " .. table.concat(names, " and "), have = got, need = all, fetch = first }
end
-- One of an objective's items to get first, by its name, as an item objective of its own (as RG.FetchAsItem). nil: none.
function RG.FirstAsItem(o, label)
  local want = o and o.first and label and tostring(label):lower()
  if not want then return nil end
  for _, it in ipairs(o.first.items) do
    if it[2]:lower() == want then
      it.asItem = it.asItem or { "i", it[2], it[3], it[4], it[5], it[1], #it[6] > 0 and it[6] or nil }
      return it.asItem
    end
  end
end
-- The item to use for an objective of a quest, once it's what the step says (Polly's E.C.A.C.): its ID, or nil.
function RG.FirstUse(id, label)
  local d = id and label and RG.QDATA and RG.QDATA[id]
  for _, o in ipairs(d and d.o or {}) do
    local e = o.first
    if e and e.use and (label == o[2] or label == e.make) and (not e.need or RG.ItemCount(e.need) > 0) then
      for _, u in ipairs(e.use) do if RG.ItemCount(u) > 0 then return u end end
    end
  end
end
function RG.MadeObjective(d, game)
  if not d or (game and game.finished) then return nil end
  local count = (C_Item and C_Item.GetItemCount) or GetItemCount
  if d.first then
    local first = getFirst(d.first, game, count)
    if first then return first end
  end
  local f = (d[1] == "o" or d[1] == "k") and d[10]
  if f then
    if f.summon and summonedNow(f.summon) then return nil end
    if not count or (tonumber(count(f[1])) or 0) > 0 then
      if f.summon then return { okind = "e", label = "Click " .. tostring(f.at) .. " to summon " .. tostring(d[2]) } end
      return nil
    end
    return { okind = "i", label = tostring(f[2]), have = 0, need = 1, fetch = f }
  end
  local mk = d[1] == "i" and d[8]
  if not mk then return nil end
  local have = count and tonumber(count(mk[1])) or 0
  if have >= mk[2] then return { okind = "e", label = "Use the " .. tostring(mk[5]) .. " to make " .. tostring(d[2]), ready = true } end
  return { okind = "i", label = tostring(mk[4]), have = have, need = mk[2] }
end
-- An object objective's item to loot first (its 10th value) as an item objective of its own, for what reads those (the
-- step card's picture and drop table): { "i", "Samuel's Remains", {"Samuel Fipps"}, spots, {1919}, 16333, {100} }. nil
-- for any other objective. Made once per objective.
local fetchAsItem = setmetatable({}, { __mode = "k" })
function RG.FetchAsItem(o)
  local f = o and (o[1] == "o" or o[1] == "k") and o[10]
  if not f then return nil end
  local x = fetchAsItem[o]
  if not x then x = { "i", f[2], f[3], f[4], f[5], f[1], (f[6] and #f[6] > 0) and f[6] or nil }; fetchAsItem[o] = x end
  return x
end
-- Do we know a flight path whose name contains this text? nil = never seen a flight master yet.
local fpMemo, fpMemoFor, fpMemoVer
function RG.KnowsFP(part)
  -- nil = we can't tell yet (no flight master visited since Waypath+ was installed); a character
  -- Waypath+ has followed from level 1 starts with an empty, complete list (fpsAll)
  local fps = RG.db.fps
  if not fps or (not next(fps) and not RG.db.fpsAll) then return nil end
  -- (the travel planner asks this hundreds of times in one pass: the answer is kept until the list of known paths changes)
  if fpMemoFor ~= fps or fpMemoVer ~= RG.fpVer then fpMemo, fpMemoFor, fpMemoVer = {}, fps, RG.fpVer end
  local hit = fpMemo[part]
  if hit ~= nil then return hit end
  local p = part:lower()
  hit = false
  for name in pairs(fps) do if name:lower():find(p, 1, true) then hit = true; break end end
  fpMemo[part] = hit
  return hit
end
function RG.Skill(name) local p = RG.Professions()[name]; return p and p.rank or nil end
-- A title's or a button's words, every one with its capital ("Hide finished" -> "Hide Finished"), but for the small
-- joining words inside it ("Pin on the Map"). Words already in capitals stay; so does text with colour codes in it.
local SMALL_WORDS = { a = 1, an = 1, the = 1, ["and"] = 1, ["or"] = 1, of = 1, on = 1, ["in"] = 1, to = 1, ["for"] = 1, at = 1, by = 1, per = 1 }
function RG.TitleCase(s)
  if type(s) ~= "string" or s:find("|", 1, true) then return s end
  local first = true
  return (s:gsub("%f[%w\128-\255][%a\128-\255][%w'\128-\255]*", function(w)
    local was = first
    first = false
    if not was and SMALL_WORDS[w] then return w end
    return w:sub(1, 1):upper() .. w:sub(2)
  end))
end
-- a shorter name for a currency whose own doesn't fit a narrow line (the satchel in the main window's rail)
RG.CURRENCY_SHORT = { ["Tarnished Undermine Real"] = "Tarnished Reals" }
-- The currencies you hold other than gold, in the order of the game's Currency tab: { { name, quantity, icon, id }, ... }.
-- The game's list leaves out what's under a header you've folded there, so each one seen is remembered by its ID and
-- read on its own after that (never by opening the headers: that would change the game's own window).
function RG.Currencies()
  local C = C_CurrencyInfo
  local out = {}
  if not (C and C.GetCurrencyListSize and C.GetCurrencyListInfo) then return out end
  local seen = RG.db and RG.db.currencySeen
  local listed = {}
  local okN, size = pcall(C.GetCurrencyListSize)
  for i = 1, (okN and tonumber(size)) or 0 do
    local ok, info = pcall(C.GetCurrencyListInfo, i)
    if ok and type(info) == "table" and not info.isHeader and info.name then
      local id = info.currencyID
      if not id and C.GetCurrencyListLink and C.GetCurrencyIDFromLink then
        local okL, link = pcall(C.GetCurrencyListLink, i)
        if okL and link then local okI, v = pcall(C.GetCurrencyIDFromLink, link); id = okI and v or nil end
      end
      -- (one you've moved to Unused in the game's window is left out here too)
      local keep = info.discovered ~= false and not info.isTypeUnused
      if id then
        listed[id] = true
        if RG.db and (keep or seen) then
          if not seen then seen = {}; RG.db.currencySeen = seen end
          seen[id] = keep or nil
        end
      end
      if keep and (tonumber(info.quantity) or 0) > 0 then out[#out + 1] = { name = info.name, quantity = info.quantity, icon = info.iconFileID, id = id } end
    end
  end
  if seen and C.GetCurrencyInfo then
    local more = {}
    for id in pairs(seen) do
      if not listed[id] then
        local ok, info = pcall(C.GetCurrencyInfo, id)
        if ok and type(info) == "table" and info.name and (tonumber(info.quantity) or 0) > 0 then
          more[#more + 1] = { name = info.name, quantity = info.quantity, icon = info.iconFileID, id = id }
        end
      end
    end
    table.sort(more, function(a, b) return a.name < b.name end)
    for _, c in ipairs(more) do out[#out + 1] = c end
  end
  return out
end
-- Crafted gear in the gear guide (generated entries carry prof and sk, hand-written ones bs):
--   "make"  you can make it now
--   "buy"   Bind on Equip, and you can't make it (yet): buy one on the Auction House
--   "skill" Bind on Pickup, you have the profession but not the skill yet
--   "no"    Bind on Pickup and you don't have the profession: not for you
function RG.CraftState(g)
  local prof = g.prof or (g.bs and "Blacksmithing")
  if not prof then return nil end
  local need, have = g.sk or g.bs or 0, RG.Skill(prof)
  if have and have >= need then
    -- your skill is high enough; once you've opened the profession window we know whether you have the recipe
    local known = RG.KnowsCraft and RG.KnowsCraft(prof, g.id)
    if known == false then return "learn", prof, need, have end
    return "make", prof, need, have
  end
  if g.boe or not g.prof then return "buy", prof, need, have end
  if have then return "skill", prof, need, have end
  return "no", prof, need, have
end
-- in your gear guide at all (Bind on Pickup crafts only for their own profession)
-- Questie, which nearly everyone runs beside Waypath+: what it already shows or does, so we don't do it twice.
-- (We only read its settings; we never change them.)
function RG.QuestieProfile()
  local Q = rawget(_G, "Questie")
  if type(Q) ~= "table" then return nil end
  local ok, p = pcall(function() return Q.db and Q.db.profile end)
  return ok and type(p) == "table" and p or nil
end
function RG.QuestieDoes(what)
  local p = RG.QuestieProfile()
  if not p then return false end
  if what == "accept" then return type(p.autoAccept) == "table" and p.autoAccept.enabled == true end
  if what == "turnin" then return p.autocomplete == true end
  if what == "tracker" then return p.trackerEnabled ~= false end
  if what == "nameplates" then return p.nameplateEnabled ~= false end
  if what == "map" then return p.enableMapIcons ~= false end
  if what == "available" then return p.enableAvailable ~= false end
  return false
end
-- An option whose default steps back when Questie already covers it: your own choice in Settings always wins.
function RG.OptBesideQuestie(key, what)
  if RG.db and RG.db[key] ~= nil then return RG.db[key] ~= false end
  if RG.QuestieDoes(what) then return false end
  return RG.Opt(key)
end

function RG.GearShown(g)
  if RG.CraftState(g) == "no" then return false end
  -- a quest reward from a quest you've already turned in (you took another reward, or sold it): it's gone
  if g.how == "Quest" and g.q and not g.live and C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
    local ok, done = pcall(C_QuestLog.IsQuestFlaggedCompleted, g.q)
    if ok and done == true and not RG.OwnState(g.id) then return false end
  end
  -- a quest reward from a quest your race or class can't take (another race's starting quests, say)
  if g.how == "Quest" and g.q and RG.QDATA and RG.QuestForMe then
    local d = RG.QDATA[g.q]
    if d and not RG.QuestForMe(d) then return false end
  end
  return true
end
-- something you can go and get now (for "best upgrades now", the tracker and the level-up count)
function RG.GearGettable(g) local st = RG.CraftState(g); return st == nil or st == "make" or st == "buy" or st == "learn" end

-- ---------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LEVEL_UP")
f:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("TAXIMAP_OPENED")
f:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" and arg1 == ADDON then
    InitDB()
  elseif event == "PLAYER_LOGIN" then
    -- a brand-new character knows no flight paths yet: remember that, so the reminders work before its first flight
    if RG.db.fps == nil and UnitLevel and (UnitLevel("player") or 99) <= 2 then RG.db.fps, RG.db.fpsAll = {}, true end
    -- a character Waypath+ hasn't seen: the first one gets a full profile, any
    -- later one is asked: its own new profile, or a bank alt
    if RG.CardsOnly() then
      -- the cards-only switch: no guide messages, no questions, no news
      if not RG.CharMode() then RG.SetCharMode("profile") end
      RG.db.welcomed, RG.db.setupDone = true, true
      return
    end
    if not RG.CharMode() then
      local others = 0
      for k in pairs(RG.root.chars) do if k ~= RG.PlayerKey() then others = others + 1 end end
      if others == 0 then RG.SetCharMode("profile")
      else C_Timer.After(2.5, function() if RG.AskCharMode then RG.AskCharMode() end end) end
    end
    -- quest, zone and profession names are matched in English: say so once on other clients
    local loc = GetLocale and GetLocale()
    if loc and loc ~= "enUS" and loc ~= "enGB" and RG.root and not RG.root.localeWarned then
      RG.root.localeWarned = true
      C_Timer.After(9, function()
        RG.Print("Waypath+ is made for English game clients. On this client (" .. loc .. ") route steps, quest names, professions and fishing may not be recognized. Everything else still works.")
      end)
    end
    -- after an update: what's new (once per version)
    C_Timer.After(7, function()
      local N = RG.NEWS
      if not (N and N.version == RG.VERSION and RG.root) then return end
      local seen = RG.root.seenVersion
      if seen == RG.VERSION then return end
      RG.root.seenVersion = RG.VERSION
      if RG.freshInstall then return end
      -- the versions since the one you last saw (at most three of them)
      local lines = {}
      for i, sec in ipairs(N.sections or {}) do
        if sec.v == seen or i > 3 then break end
        for _, l in ipairs(sec.lines) do if not l:find("^%s") then lines[#lines + 1] = l end end
      end
      if #lines == 0 then return end
      RG.Print("Updated to " .. GOLD .. RG.VERSION .. "|r. What's new:")
      for i = 1, math.min(4, #lines) do
        local short = lines[i]:match("^(.-[%.:])%s") or lines[i]
        if #short > 140 then short = short:sub(1, 137) .. "..." end
        DEFAULT_CHAT_FRAME:AddMessage("   " .. GOLD .. "•|r " .. short)
      end
      DEFAULT_CHAT_FRAME:AddMessage("   " .. GREY .. "/wp news for everything|r")
    end)
    if RG.oldAddonOn and StaticPopupDialogs and StaticPopup_Show then
      StaticPopupDialogs.WAYPATH_REPLACED = {
        text = "RetGear is now |cffffd100Waypath+|r." .. (RG.migrated and "\n\nYour progress, settings and ticked steps came across." or "") .. "\n\nReload to switch the old RetGear off. You can then delete the RetGear folder from Interface\\AddOns.",
        button1 = RELOADUI or "Reload", button2 = LATER or "Later",
        OnAccept = function() ReloadUI() end, timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
      }
      C_Timer.After(2, function() StaticPopup_Show("WAYPATH_REPLACED") end)
    end
    -- ask the server for guide items a few at a time (the guide has ~170 items)
    local ids = {}
    for _, g in ipairs(RG.GUIDE) do if g.id then ids[#ids + 1] = g.id end end
    for i = 1, #ids, 20 do
      C_Timer.After((i - 1) / 20 * 0.5, function() for j = i, math.min(i + 19, #ids) do RG.RequestItem(ids[j]) end end)
    end
    local _, class = UnitClass("player")
    local _, race = UnitRace("player")
    -- your main: the first character past level 10 that logs in with the add-on
    if not RG.db.main and not RG.IsAlt() and ((UnitLevel("player") or 1) >= 10 or class == "PALADIN") then RG.db.main = RG.PlayerKey() end
    if RG.IsAlt() then
      RG.Print("Bank alt mode: buying and mailing for " .. GOLD .. (RG.MainName() or "your main") .. "|r. /wp mail shows the shopping list. (/wp main makes this character your main.)")
      return
    end
    local cname = UnitClass("player") or "your class"
    if not RG.ClassSupported then RG.Print("Loaded. " .. cname .. " isn't set up yet: the route, quests, arrow, travel and professions all work, and item scores use a general melee guide for now.")
    elseif RG.PLAYER_FACTION == "Alliance" and not (RG.db and RG.db.allianceBetaSeen) then
      if RG.db then RG.db.allianceBetaSeen = true end
      RG.Print("Loaded. Alliance routes are new: quest steps come from WoW Forever's quest data, the zone order and travel tips are hand-written. Professions and some gear sources are still being matched to Alliance towns, so tell me (/wp report) if a step looks wrong.")
    elseif not RG.RaceSupported then RG.Print("Loaded. Your starting zone isn't in the route yet: it picks up from level 12, which is the same for every race on your side.") end
  elseif RG.IsAlt() or RG.CardsOnly() then
    return
  elseif event == "PLAYER_LEVEL_UP" then
    if not RG.db.levelAlerts then return end
    local lvl = arg1
    local found = {}
    for _, g in ipairs(RG.GUIDE) do
      if g.id and (g.lvl == lvl or (g.lvl < lvl and g.lvl >= lvl - 1)) then
        local d = RG.GuideDeltaFree(g)
        if d and d > 0.5 and not RG.OwnState(g.id) then
          local _, link = GetItemInfo(g.id)
          found[#found + 1] = (link or ("item " .. g.id)) .. " " .. RG.FormatDelta(d) .. GREY .. " (" .. g.src .. ", " .. g.zone .. ")|r"
        end
      end
    end
    local go = {}
    for _, r in ipairs(RG.ROUTE or {}) do if r.from == lvl then go[#go + 1] = r.zone .. (r.kind == "dungeon" and " (dungeon)" or "") end end
    if #go > 0 then RG.Print("Level " .. lvl .. ": time for " .. table.concat(go, ", ") .. ". /wp for the route.") end
    for _, t in ipairs(RG.TRAVEL or {}) do
      if t.lvl == lvl and not (t.fp and RG.KnowsFP(t.fp)) then RG.Print("Travel: " .. t.text) end
    end
    for name, dq in pairs(RG.DUNGEON_QUESTS or {}) do
      if dq.prep == lvl then
        local where = {}
        for _, q in ipairs(dq.quests) do where[#where + 1] = q[1] .. GREY .. " (" .. q[3] .. ")|r" end
        RG.Print("Start collecting " .. GOLD .. name .. "|r quests now (head over at " .. dq.go .. "):")
        for _, w in ipairs(where) do DEFAULT_CHAT_FRAME:AddMessage("   " .. w) end
      elseif dq.go == lvl then
        RG.Print("You're ready for " .. GOLD .. name .. "|r. Grab a group!")
      end
    end
    if #found > 0 then
      RG.Print("Level " .. lvl .. "! New upgrades in reach:")
      for _, s in ipairs(found) do DEFAULT_CHAT_FRAME:AddMessage("   " .. s) end
    end
  elseif event == "TAXIMAP_OPENED" then
    -- Remember every flight path this character knows.
    RG.db.fps = RG.db.fps or {}
    local nodes
    if C_TaxiMap and C_TaxiMap.GetAllTaxiNodes then
      local mapID = (GetTaxiMapID and GetTaxiMapID()) or (C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player"))
      nodes = mapID and C_TaxiMap.GetAllTaxiNodes(mapID)
    end
    if nodes then
      for _, n in ipairs(nodes) do
        if n.name and n.state ~= (Enum.FlightPathState and Enum.FlightPathState.Unreachable or 2) then RG.db.fps[n.name] = true; RG.fpVer = (RG.fpVer or 0) + 1 end
      end
    elseif NumTaxiNodes and TaxiNodeName then
      for i = 1, NumTaxiNodes() do
        local t = TaxiNodeGetType and TaxiNodeGetType(i)
        if t ~= "NONE" then RG.db.fps[TaxiNodeName(i)] = true; RG.fpVer = (RG.fpVer or 0) + 1 end
      end
    end
    if RG.RefreshUI then RG.RefreshUI() end
  elseif event == "PLAYER_EQUIPMENT_CHANGED" then
    if RG.RefreshUI then RG.RefreshUI() end
  end
end)

-- ---------------------------------------------------------------------------
-- Slash commands
-- ---------------------------------------------------------------------------
SLASH_WAYPATH1, SLASH_WAYPATH2, SLASH_WAYPATH3, SLASH_WAYPATH4 = "/waypath", "/wp", "/rg", "/retgear"
SlashCmdList.WAYPATH = function(msg)
  msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local cmd, rest = msg:match("^(%S+)%s*(.*)$")
  cmd = cmd and cmd:lower() or ""
  if cmd == "" then
    if RG.ToggleUI then RG.ToggleUI() end
  elseif cmd == "arrow3d" then
    RG.db.arrow3d = (rest ~= "off"); RG.Print("3D arrow " .. (RG.db.arrow3d and "on" or "off"))
  elseif cmd == "fishseen" then
    local l = RG.FishSeenList and RG.FishSeenList() or {}
    if #l == 0 then RG.Print("No catches learned yet beyond the built-in tables.") end
    for _, e in ipairs(l) do RG.Print(e.zone .. ": " .. ((RG.FISH_LOOT and RG.FISH_LOOT.info[e.id] or {})[1] or ("item " .. e.id)) .. " x" .. e.n) end
  elseif cmd == "gpscheck" then
    if RG.GPSCheck then RG.GPSCheck() end
  elseif cmd == "trail" then
    if rest == "reset" then RG.TrailReset(); RG.Print("Learned paths cleared.")
    elseif rest == "off" or rest == "on" then RG.db.trail = (rest == "on"); RG.Print("Learned paths " .. rest .. ".")
    elseif rest == "export" or rest == "import" then RG.ShowTrailBox(rest)
    else RG.Print("Learned paths: " .. (RG.TrailSize and RG.TrailSize() or 0) .. " points remembered. /wp trail off | on | reset | export | import") end
  elseif cmd == "route" and (rest == "guide" or rest == "smart" or rest == "guided" or rest == "zone" or rest == "log" or rest == "") then
    -- what the tracker follows: guide (the route in order; smart / guided: with the smart zone order on or off),
    -- zone (one zone's route) or log (only your quests)
    if rest == "" then
      RG.Print("Following: " .. (RG.ModeName and RG.ModeName(RG.RouteMode()) or "?") .. (RG.RouteMode() == "guide" and (RG.db.smart == false and " (in order)" or " (smart zone order)") or "") ..
        ". /wp route guide | zone | log  ·  /wp route smart | guided: the guide with the smart zone order on or off")
      return
    end
    if RG.SetRouteStyle then RG.SetRouteStyle(rest == "guide" and "guide" or rest) end
  elseif cmd == "smart" then
    if RG.SmartToggle then RG.SmartToggle(rest == "on" or (rest ~= "off" and RG.db.smart == false)) end
  elseif cmd == "weight" then
    local stat, val = rest:match("^(%S+)%s+([%d%.]+)$")
    stat = stat and stat:upper()
    if stat and RG.db.weights[stat] ~= nil then
      RG.db.weights[stat] = tonumber(val); wipe(cache); if RG.CompareReset then RG.CompareReset() end
      RG.Print(RG.STAT_LABELS[stat] .. " weight set to " .. val)
      if RG.RefreshUI then RG.RefreshUI() end
    else
      RG.Print("Weights (AP = 1):")
      for k, v in pairs(RG.db.weights) do DEFAULT_CHAT_FRAME:AddMessage(string.format("   %s%s|r %s = %s", GOLD, k, RG.STAT_LABELS[k] or "", v)) end
      RG.Print("Change one with /wp weight STR 2.5")
    end
  elseif cmd == "reset" then
    RG.db.weightsByClass[RG.PLAYER_CLASS or "PALADIN"] = {}; InitDB(); wipe(cache); RG.Print("Weights reset to the defaults.")
  elseif cmd == "hitcap" and tonumber(rest) then
    RG.db.hitCap = tonumber(rest); RG.db.hitCapByClass[RG.PLAYER_CLASS or "PALADIN"] = RG.db.hitCap; RG.Print("Hit cap set to " .. rest .. "%.")
  elseif cmd == "talenthit" then
    if tonumber(rest) then
      RG.db.talentHit = tonumber(rest); RG.Print("Hit from talents set to " .. rest .. "%.")
      if tonumber(rest) <= 0 then RG.Print("(0 reads it from your talents again.)") end
    elseif rest == "auto" then
      RG.db.talentHit = 0; RG.Print("Hit from talents is read from your talents again.")
    else
      local v, how = RG.TalentHitUsed()
      RG.Print("Hit from talents: " .. v .. "% (" .. how .. ").")
      if how == "talents" and v == 0 and talentHitWhy then RG.Print("Can't read them: " .. talentHitWhy .. ". Set it by hand with /wp talenthit N.") end
      for _, t in ipairs(select(2, RG.TalentHit()) or {}) do DEFAULT_CHAT_FRAME:AddMessage(string.format("   %s%s|r (rank %d): +%s%%", GOLD, t.name, t.rank, tostring(t.pct))) end
      RG.Print("/wp talenthit N sets it by hand, /wp talenthit auto reads your talents.")
    end
  elseif cmd == "tooltip" then
    RG.db.tooltip = not RG.Opt("tooltip"); RG.Print("Tooltip scores " .. (RG.db.tooltip and "on." or "off."))
  elseif cmd == "track" then
    local id = tonumber(rest:match("item:(%d+)") or rest)
    if id then RG.db.tracked[id] = true; RG.Print("Tracking Auction House prices for item " .. (select(2, GetItemInfo(id)) or id) .. ".") end
  elseif cmd == "untrack" then
    local id = tonumber(rest:match("item:(%d+)") or rest)
    if id then RG.db.tracked[id] = nil; RG.Print("Stopped tracking item " .. id .. ".") end
  elseif cmd == "scan" then
    if RG.ScanAH then RG.ScanAH(true) end
  else
    RG.Print("Commands (type /wp on its own to open the guide):")
    for _, line in ipairs({
      "|cffffd100Guide|r  /wp  ·  /wp setup  ·  /wp settings  ·  /wp tracker",
      "|cffffd100Questing|r  /wp next  ·  /wp plan  ·  /wp near  ·  /wp why  ·  /wp goto 45 60 Name  ·  /wp minimal  ·  /wp undo  ·  /wp route guide | zone | log  ·  /wp way 45 60  ·  /wp auto  ·  /wp pace  ·  /wp session",
      "|cffffd100Tabs|r  /wp group  ·  /wp heal  ·  /wp fish  ·  /wp camp  ·  /wp gold  ·  /wp mail  ·  /wp fp  ·  /wp log",
      "|cffffd100Group|r  /wp lfg Scarlet Monastery",
      "|cffffd100Auction House|r  /wp scan  ·  /wp autoscan  ·  /wp track [item]  ·  /wp untrack [item]  ·  /wp alert [item] 25",
      "|cffffd100Bags|r  /wp sort  ·  /wp sort bank",
      "|cffffd100" .. RG.SCORE_NAME .. "|r  /wp weight STR 2.5  ·  /wp hitcap 9  ·  /wp talenthit 3  ·  /wp reset  ·  /wp tooltip",
      "|cffffd100Characters|r  /wp main",
    }) do DEFAULT_CHAT_FRAME:AddMessage("   " .. line) end
  end
end

-- Addon compartment (the addons button by the minimap)
function Waypath_OnAddonCompartmentClick() if RG.ToggleUI then RG.ToggleUI() end end
function Waypath_OnAddonCompartmentEnter(_, frame)
  GameTooltip:SetOwner(frame or UIParent, "ANCHOR_LEFT")
  GameTooltip:SetText("Waypath+"); GameTooltip:AddLine("Click to open the guide.", 1, 1, 1)
  GameTooltip:Show()
end
function Waypath_OnAddonCompartmentLeave() GameTooltip:Hide() end
