-- ArcadeBattle.lua - the card duel: the board, the computer opponent, deck building (rules live in Battle.lua).
-- Opened from the cards window ("Waypath Arena") or with /wp arena. Hidden like the cards.
local ADDON, RG = ...
local B = RG.Battle
if not B then return end
local U                      -- the card window's helpers, resolved when the arena first opens
local win, game
local W, H = 1180, 700       -- window
local HW = 100               -- hand card width
local MW, MH = 88, 104       -- a minion on the board
local S = { targeting = false, level = 2, busy = false, aiN = 0, held = 0, msgT = 0, mode = "menu", mull = {}, pkey = false }
local gliding = {}      -- widgets easing to their place (see place())
local pt               -- defined below: put a widget's centre at x, y in the window
local ui = { widgetOf = {}, hand = {}, mins = { {}, {} }, back = {}, crystals = { {}, {} }, pos = {}, floats = {}, dots = {}, trail = {}, shaking = {}, embers = {} }

local function Sh(f, on) if on then f:Show() else f:Hide() end end
-- Which engine side is the local player? 1 against the computer; the guest of a player duel is side 2.
local ME = 1
local function E(v) return v == 1 and ME or 3 - ME end   -- screen slot (1 = me) to engine side
local function V(s) return s == ME and 1 or 2 end         -- engine side to screen slot
local function cap(s) return (s or ""):sub(1, 1):upper() .. (s or ""):sub(2) end
local CLS_ICON = function(c) return "Interface\\Icons\\ClassIcon_" .. cap((c or "warrior"):lower()) end
local POWER_ICON = { WARRIOR = "Ability_Warrior_DefensiveStance", PALADIN = "Spell_Holy_HolyBolt", HUNTER = "Ability_Marksmanship", ROGUE = "Ability_Rogue_Eviscerate",
  PRIEST = "Spell_Holy_Heal", SHAMAN = "Spell_Nature_HealingWaveGreater", MAGE = "Spell_Fire_Fireball02", WARLOCK = "Spell_Shadow_LifeDrain02", DRUID = "Ability_Racial_BearForm" }
local CLASS_COL = { WARRIOR = { 0.78, 0.61, 0.43 }, PALADIN = { 0.96, 0.55, 0.73 }, HUNTER = { 0.67, 0.83, 0.45 }, ROGUE = { 1, 0.96, 0.41 },
  PRIEST = { 1, 1, 1 }, SHAMAN = { 0, 0.44, 0.87 }, MAGE = { 0.41, 0.8, 0.94 }, WARLOCK = { 0.702, 0.627, 0.476 }, DRUID = { 1, 0.49, 0.04 } }
local REWARD = { 4, 8, 14 }
local LEVELS = { "Apprentice", "Adept", "Archmage" }
local TILE_ME, TILE_FOE = { 1, 0.86, 0.52 }, { 0.78, 0.6, 0.95 }

-- ---------------------------------------------------------------------------
-- A tiny clock: delays and per-frame animations (works whether or not C_Timer exists)
-- ---------------------------------------------------------------------------
local clock, timers, ticks = 0, {}, {}
local driver = CreateFrame("Frame")
driver:SetScript("OnUpdate", function(_, dt)
  dt = type(dt) == "number" and dt or 0.016
  clock = clock + dt
  for i = #timers, 1, -1 do
    local t = timers[i]
    if clock >= t.t then table.remove(timers, i); local ok, err = pcall(t.fn); if not ok and RG.Print and RG.Opt and RG.Opt("debug") then RG.Print("arena: " .. tostring(err)) end end
  end
  for i = #ticks, 1, -1 do
    if ticks[i](dt) == false then table.remove(ticks, i) end
  end
end)
RG.BattleDriver = driver
do local h = driver.GetScript and driver:GetScript("OnUpdate"); if h and RG.PerfWrap then driver:SetScript("OnUpdate", RG.PerfWrap("arenaDriver", h)) end end
local function after(sec, fn) timers[#timers + 1] = { t = clock + sec, fn = fn } end
local function tick(fn) ticks[#ticks + 1] = fn end

-- small sounds from the game's own sound kit (each is optional: a missing id is simply skipped)
local SOUNDS = { play = "IG_ABILITY_ICON_DROP", draw = "IG_ABILITY_ICON_PICKUP", hit = "IG_CHARACTER_INFO_TAB", turn = "IG_PLAYER_INVITE",
  win = "IG_QUEST_LIST_COMPLETE", lose = "IG_QUEST_FAILED", click = "IG_MAINMENU_OPTION_CHECKBOX_ON" }
local function sfx(name)
  local a = RG.ArcadeUI and RG.ArcadeUI.store and RG.ArcadeUI.store()
  if a and a.mute then return end
  local kit = SOUNDKIT and SOUNDKIT[SOUNDS[name]]
  if kit and PlaySound then pcall(PlaySound, kit) end
end
local function hueOf(c)
  local r, g, b = c[1], c[2], c[3]
  local mx, mn = math.max(r, g, b), math.min(r, g, b)
  if mx == mn then return 0.72 end
  local d = mx - mn
  local h
  if mx == r then h = ((g - b) / d) % 6 elseif mx == g then h = (b - r) / d + 2 else h = (r - g) / d + 4 end
  return (h / 6) % 1
end

-- ---------------------------------------------------------------------------
-- Cards as they play
-- ---------------------------------------------------------------------------
local cobj = {}
local function cardObj(key)
  local d = B.defs[key]; if not d then return nil end
  local c = cobj[key]
  if c then return c end
  local real = U.byKey[key] or (RG.ArcadeSecretByKey and RG.ArcadeSecretByKey(key))   -- (the other player may hold a card nobody told you about)
  if real then c = {}; for k, v in pairs(real) do c[k] = v end
  else c = { id = 0, kind = 2, name = d.name, tier = d.tier or 1, ref = 0, icon = "Interface\\Icons\\" .. (d.icon or "INV_Misc_QuestionMark"), key = key } end
  c.text, c.lore, c.def = d.text, d.lore, d
  c.num = nil
  cobj[key] = c
  return c
end
local function iconOf(key, m)
  if m and m.icon then return "Interface\\Icons\\" .. m.icon end
  local c = key and cardObj(key)
  if c then return U.iconFor(c) end
  return "Interface\\Icons\\INV_Misc_QuestionMark"
end
local function finishOf(key, side)
  local c = U.byKey[key]
  if side == 1 and c then local a = U.store(); return a and U.bestFinish(a, c.id) or 1 end
  if side == 2 and c then local n = #key % 10; return n == 0 and 3 or (n <= 2 and 2 or 1) end
  return 1
end
local CLASS_NAME = { WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest", SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" }
local function typeLine(d)
  local t
  if d.type == "minion" then t = d.tribe and (B.TRIBE_NAME[d.tribe] or cap(d.tribe)) or "Minion"
  else t = d.type == "weapon" and "Weapon" or "Spell" end
  if d.hclass then t = CLASS_NAME[d.hclass] .. " " .. t end
  return t
end

local function badge(top, tex, size, layer)
  local t = top:CreateTexture(nil, layer or "ARTWORK", nil, 3); t:SetTexture(U.MEDIA .. tex); t:SetSize(size, size)
  return t
end
-- cost, attack and health on a card
local function decorate(w)
  if rawget(w, "decorated") then return end
  w.decorated = true
  local u, top = w.u, w.top
  w.costB = badge(top, "BadgeCost", 42 * u); w.costB:SetPoint("CENTER", w, "TOPLEFT", 21 * u, -22 * u)
  w.costT = U.fs(top, "title", 25 * u, "OVERLAY", "OUTLINE"); w.costT:SetPoint("CENTER", w.costB, "CENTER", 0, 0)
  w.atkB = badge(top, "BadgeAtk", 44 * u); w.atkB:SetPoint("CENTER", w, "TOPLEFT", 25 * u, -336 * u)
  w.atkT = U.fs(top, "title", 26 * u, "OVERLAY", "OUTLINE"); w.atkT:SetPoint("CENTER", w.atkB, "CENTER", 0, 0)
  w.hpB = badge(top, "BadgeHp", 44 * u); w.hpB:SetPoint("CENTER", w, "TOPLEFT", 231 * u, -336 * u)
  w.hpT = U.fs(top, "title", 26 * u, "OVERLAY", "OUTLINE"); w.hpT:SetPoint("CENTER", w.hpB, "CENTER", 0, 0)
  w.playGlow = w:CreateTexture(nil, "BACKGROUND", nil, -7); w.playGlow:SetTexture(U.MEDIA .. "Glow"); w.playGlow:SetBlendMode("ADD")
  w.playGlow:SetPoint("TOPLEFT", w, "TOPLEFT", -0.2 * w.cw, 0.14 * w.ch); w.playGlow:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", 0.2 * w.cw, -0.14 * w.ch); w.playGlow:SetVertexColor(0.3, 1, 0.4, 0.9); w.playGlow:Hide()
  w.xMark = U.fs(top, "title", 60 * u, "OVERLAY", "OUTLINE"); w.xMark:SetPoint("CENTER", w, "CENTER", 0, 0); w.xMark:SetTextColor(1, 0.2, 0.2); w.xMark:SetText("X"); w.xMark:Hide()
end
local function cardStats(w, d, live)
  w.costT:SetText(live and live.cost or d.cost); Sh(w.costB, true); Sh(w.costT, true)
  local show = d.type ~= "spell"
  Sh(w.atkB, show); Sh(w.atkT, show); Sh(w.hpB, show); Sh(w.hpT, show)
  if show then
    local atk, hp, base = d.atk, d.hp or d.dur, d.hp
    if live then atk, hp = live.atk, live.hp end
    w.atkT:SetText(atk); w.hpT:SetText(hp)
    local good = live and live.atk > d.atk
    w.atkT:SetTextColor(good and 0.5 or 1, 1, good and 0.5 or 1)
    local hurt = live and live.hp < live.maxhp
    w.hpT:SetTextColor(1, hurt and 0.45 or 1, hurt and 0.45 or ((live and live.maxhp > (d.hp or 0)) and 0.5 or 1))
  end
end
-- every card shows its Arena numbers, in the collection too (Arcade.lua's paint calls this; no def: none shown)
function RG.ArcadeCardStats(w, d)
  if not d then
    if rawget(w, "decorated") then Sh(w.costB, false); Sh(w.costT, false); Sh(w.atkB, false); Sh(w.atkT, false); Sh(w.hpB, false); Sh(w.hpT, false) end
    return
  end
  U = U or RG.ArcadeUI
  decorate(w); cardStats(w, d)
end
-- paint a card widget (cached by key so models and art are not reloaded every refresh)
-- rules keywords stand out in the card text
local KEYWORDS = { "Divine Shield", "Battlecry", "Deathrattle", "Windfury", "Lifesteal", "Stealth", "Poisonous", "Taunt", "Charge", "Rush", "Freeze", "Silence", "Spell Damage", "Combo", "Overload", "Discover" }
local function hilite(t)
  for _, k in ipairs(KEYWORDS) do t = t:gsub(k, "|cff9a3a08" .. k .. "|r") end
  return t
end
RG.ArcadeHilite = hilite
local function paintCard(w, key, owner, live)
  local c = cardObj(key)
  if not c then w:Hide() return end
  local d = c.def
  w:Show()
  if w.pkey ~= key or w.powner ~= owner then
    w.pkey, w.powner = key, owner
    w.roadRules = (RG.ArcadeLookOf and RG.ArcadeLookOf(c, finishOf(key, owner))) and true or nil   -- (a road card tells its rules at hand size too: ArcadeRoad.lua)
    U.paint(w, c, finishOf(key, owner), nil)
    decorate(w)
    w.fin:SetText(""); w.pill:Hide(); w.num:SetText(""); w.count:SetText("")
    if c.mythic or c.road or rawget(w, "roadOn") then cardStats(w, d, live); return end   -- (a Mythic is its own painted card: nothing to lay out)
    w.type:SetText(typeLine(d))
    if w.cw >= 190 then
      U.layoutText(w, true)
      U.fitText(w.name, d.name, 212 * w.u, 16 * w.u, 8, "title")
      w.text:SetText(U.ink(w, hilite(d.text or "") .. (d.lore and d.lore ~= "" and (RG.ArcadeStoryGap(d.text, d.lore) .. "|cff6b5a42" .. d.lore .. "|r") or "")))
    else   -- hand and board cards: the name on the parchment in a readable size, the effect line under it
      w.name:SetText("")
      local t = (d.text or ""):gsub("%s+", " ")
      if #t > 56 then t = t:sub(1, 54):gsub("%s*%S*$", "") .. "..." end
      U.layoutText(w, false, d.name, U.ink(w, hilite(t)))
    end
  end
  cardStats(w, d, live)
end

-- ---------------------------------------------------------------------------
-- Rewards and saved decks
-- ---------------------------------------------------------------------------
local function store() return U.store() end
-- (the last three are earned: ArcadeCollector.lua's achievements and monthly quests unlock them)
local BACKS = { "Back", "Back2", "Back3", "Back4", "Back5", "Back6", "Back7", "Back8" }
local BACK_NAMES = { "Midnight", "Crimson", "Emerald", "Azure", "Gilt", "Cartographer", "Ember", "Radiant" }
RG.ARCADE_BACK_NAMES = BACK_NAMES
local function backOpen(a, i) return i <= 5 or (RG.ArcadeBackUnlocked and RG.ArcadeBackUnlocked(a, BACK_NAMES[i])) end
function RG.CardBackName()
  local a = U and U.store and U.store()
  local i = (a and a.cardBack) or 1
  if not backOpen(a, i) then i = 1 end
  return BACKS[i] or "Back"
end
local function avail(a)   -- the keys you can put in a deck, and how many copies
  local out, keys = {}, {}
  for _, k in ipairs(B.BASIC) do out[k] = 2; keys[#keys + 1] = k end
  for _, c in ipairs(U.CARDS) do
    local k = c.key or c.name
    if not B.defs[k] then B.derive(c) end
    local n = U.owned(a, c.id)
    if n > 0 then
      local d = B.defs[k]
      if not out[k] then keys[#keys + 1] = k end
      out[k] = math.min(B.maxCopies(d), n)
    end
  end
  return out, keys
end
local function deckOf(a, i)
  a.decks = a.decks or {}
  a.decks[i] = a.decks[i] or { cards = {}, name = "Deck " .. i }
  return a.decks[i]
end
local function deckSize(dk) local n = 0; for _, v in pairs(dk.cards) do n = n + v end return n end
local function cleanDeck(a, dk)   -- drop anything you no longer own
  local have = avail(a)
  for k, v in pairs(dk.cards) do
    if not have[k] then dk.cards[k] = nil elseif v > have[k] then dk.cards[k] = have[k] end
  end
  for k in pairs(RG.ARCADE_ALT_OF or {}) do   -- (a card and its alternate painting share their place)
    local v = dk.cards[k]
    if v then local room = B.maxCopies(B.defs[k]) - B.sameIn(dk.cards, k); if room < v then dk.cards[k] = room > 0 and room or nil end end
  end
end
local function fillDeck(a, dk)
  cleanDeck(a, dk)
  local have, keys = avail(a)
  local seed = {}
  for k, v in pairs(dk.cards) do for _ = 1, v do seed[#seed + 1] = k end end
  local cls = a.heroClass or (UnitClass and select(2, UnitClass("player"))) or "WARRIOR"
  local keep = {}
  for _, k in ipairs(seed) do if B.classOK(B.defs[k], cls) then keep[#keep + 1] = k end end
  local deck = B.randomDeck(keys, 6, math.random, keep, function(k) return have[k] end, cls)
  dk.cards = {}
  for _, k in ipairs(deck) do dk.cards[k] = (dk.cards[k] or 0) + 1 end
end
local function expand(dk)
  local l = {}
  for k, v in pairs(dk.cards) do for _ = 1, v do l[#l + 1] = k end end
  table.sort(l, function(x, y) local a, b = B.defs[x], B.defs[y]; if a.cost ~= b.cost then return a.cost < b.cost end return x < y end)
  return l
end

-- ---------------------------------------------------------------------------
-- Deck codes: a deck as one line of text, to paste to a friend or into a post
-- ---------------------------------------------------------------------------
local CODE_HEAD = "WPD1"
local function cardToken(k)
  for i, bk in ipairs(B.BASIC) do if bk == k then return "b" .. i end end
  local c = U.byKey[k]
  if not c or c.kind == 4 then return nil end   -- Raiders exist only on your own collection
  if c.secret then return tostring(900000 + c.secret) end   -- (its own number: where it is in the card list differs from player to player)
  return tostring(c.id)
end
local function tokenCard(tok)
  local n = tok:match("^b(%d+)$")
  if n then return B.BASIC[tonumber(n)] end
  local c = U.CARDS[tonumber(tok) or 0] or (RG.ArcadeSecretCard and RG.ArcadeSecretCard((tonumber(tok) or 0) - 900000))
  if not c or c.kind == 4 then return nil end
  local k = c.key or c.name
  if not B.defs[k] then B.derive(c) end
  return B.defs[k] and k or nil
end
local function deckCode(a, dk)
  local counts, order = {}, {}
  for _, k in ipairs(expand(dk)) do
    local t = cardToken(k)
    if t then if not counts[t] then counts[t] = 0; order[#order + 1] = t end; counts[t] = counts[t] + 1 end
  end
  local parts = {}
  for _, t in ipairs(order) do parts[#parts + 1] = t .. (counts[t] > 1 and ("x" .. counts[t]) or "") end
  return CODE_HEAD .. "|" .. (a.heroClass or select(2, UnitClass("player")) or "WARRIOR") .. "|" .. table.concat(parts, ",")
end
local function deckImport(a, dk, code)
  code = (code or ""):gsub("%s+", "")
  local head, cls, body = code:match("^([^|]+)|([^|]*)|(.*)$")
  if head ~= CODE_HEAD then return false, "That is not a Waypath deck code." end
  local have = avail(a)
  local cards, total, skipped = {}, 0, 0
  for tok in body:gmatch("[^,]+") do
    local t, n = tok:match("^(b?%d+)x?(%d*)$")
    if not t then return false, "The deck code is damaged." end
    n = tonumber(n) or 1
    local k = tokenCard(t)
    if not k then return false, "A card in that code is not in this version of Waypath+." end
    for _ = 1, n do
      if total >= B.DECK then break end
      local cap = math.min(have[k] or 0, B.maxCopies(B.defs[k]) - B.sameIn(cards, k))
      if (cards[k] or 0) < cap then cards[k] = (cards[k] or 0) + 1; total = total + 1 else skipped = skipped + 1 end
    end
  end
  dk.cards = cards
  if CLASS_COL[cls] then a.heroClass = cls end
  return true, total .. " cards loaded" .. (skipped > 0 and (", " .. skipped .. " not owned yet: craft or find them, then Auto-fill") or "")
end

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------
local function say(txt, hold)
  if not win then return end
  win.msg:ClearAllPoints(); win.msg:SetPoint("CENTER", win, "BOTTOMLEFT", 600, S.mode == "mull" and 480 or 506)
  win.msg:SetText(txt or ""); S.msgT = clock + (hold or 3)
end

local function boardPos(side, i, n)
  return 600 - (n - 1) * 48 + (i - 1) * 96, side == 1 and 318 or 438
end
local HERO_POS = { [1] = { 600, 218 }, [2] = { 600, 592 } }   -- yours sits above the hand, not under it
local POWER_POS = { [1] = { 696, 204 }, [2] = { 696, 604 } }
local WEAPON_POS = { [1] = { 504, 204 }, [2] = { 504, 604 } }

local function floatText(x, y, txt, r, g, b, size)
  local f
  for _, q in ipairs(ui.floats) do if not q.live then f = q; break end end
  if not f then return end
  f.live, f.t = true, 0
  f.fs:ClearAllPoints(); f.x, f.y = x, y
  U.setfont(f.fs, "title", size or 22, "OUTLINE")
  f.fs:SetText(txt); f.fs:SetTextColor(r, g, b); f.fs:SetAlpha(1); f.fs:Show()
  f.fs:SetPoint("CENTER", win.fx, "BOTTOMLEFT", x, y)
end

local function refresh() end   -- defined below
local function afterAction() end
local sendMove = function(act) end   -- replaced by the player-duel layer

local function myTurn() return game and not game.over and game.phase == "play" and game.cur == ME and not S.busy end

local function clearTarget()
  S.targeting = false
  for _, d in ipairs(ui.dots) do d:Hide() end
  if win then refresh() end
end

local function startTarget(t)
  t.valid = t.valid or {}
  S.targeting = t
  refresh()
end

local function targetSet(list) local s = {}; for _, o in ipairs(list) do s[B.ref(o)] = true end return s end

local function doTarget(ref)
  local t = S.targeting
  if not t then return end
  if not t.valid[ref] then say("That is not a valid target.", 1.5) clearTarget() return end
  local ok, why
  if t.kind == "play" then ok, why = B.play(game, ME, t.slot, ref)
    if ok then sendMove({ t = "play", i = t.slot, tgt = ref }) end
  elseif t.kind == "att" then ok, why = B.attack(game, ME, t.aref, ref)
    if ok then sendMove({ t = "att", a = t.aref, d = ref }) end
  elseif t.kind == "power" then ok, why = B.heroPower(game, ME, ref)
    if ok then sendMove({ t = "hp", tgt = ref }) end end
  S.targeting = false
  for _, d in ipairs(ui.dots) do d:Hide() end
  if not ok then say(why or "You cannot do that.", 2) end
  afterAction()
end

local function onChar(ref)
  if not game or game.over then return end
  if S.mode == "mull" then return end
  if S.targeting then doTarget(ref) return end
  if not myTurn() then say(S.busy and "The opponent is thinking..." or "Wait for your turn.", 1.5) return end
  local c = B.char(game, ref)
  if not c or c.side ~= ME then return end
  local ok, why = B.canAttack(game, ME, c)
  if not ok then say(why or "That cannot attack.", 2) return end
  startTarget({ kind = "att", aref = ref, valid = targetSet(B.attackTargets(game, ME, c)), from = ref })
end

local function onHand(slot, btn)
  if not game then return end
  if S.mode == "mull" then if S.mullSent then return end S.mull[slot] = not S.mull[slot] or nil; refresh() return end
  if btn == "RightButton" then clearTarget() return end
  if S.targeting then clearTarget() end
  if not myTurn() then say(S.busy and "The opponent is thinking..." or "Wait for your turn.", 1.5) return end
  local ok, why = B.canPlay(game, ME, slot)
  if not ok then say(why or "You cannot play that.", 2) return end
  local need = B.needsTarget(game, ME, slot)
  if need then
    startTarget({ kind = "play", slot = slot, valid = targetSet(B.targets(game, ME, B.defs[game.p[ME].hand[slot]].tgt)), from = "hand" .. slot })
    say("Choose a target.", 4)
  else
    local ok2, why2 = B.play(game, ME, slot)
    if ok2 then sendMove({ t = "play", i = slot }) end
    if not ok2 then say(why2 or "", 2) end
    afterAction()
  end
end

local function onPower()
  if not game or S.mode == "mull" then return end
  if S.targeting then clearTarget() return end
  if not myTurn() then return end
  local ok, why = B.canHeroPower(game, ME)
  if not ok then say(why or "You cannot use your hero power.", 2) return end
  local h = B.HERO[game.p[ME].class]
  if h.tgt then
    startTarget({ kind = "power", valid = targetSet(B.targets(game, ME, h.tgt)), from = "power1" })
    say("Choose a target.", 4)
  else B.heroPower(game, ME); sendMove({ t = "hp" }); afterAction() end
end

-- the thing shown big on the left: whatever you point at
local function preview(key, live, owner)
  if not win or not key then return end
  local w = (S.mode == "deck" and win.pv2) or win.pv
  if not w then return end
  paintCard(w, key, owner or 1, live)
  w:Show()
end

-- ---------- widgets ----------
local function makeMinion(parent)
  local m = CreateFrame("Button", nil, parent)
  m:SetSize(MW, MH)
  m.glow = m:CreateTexture(nil, "BACKGROUND"); m.glow:SetTexture(U.MEDIA .. "Glow"); m.glow:SetBlendMode("ADD"); m.glow:SetSize(150, 150); m.glow:SetPoint("CENTER", m, "TOP", 0, -44); m.glow:Hide()
  m.back = m:CreateTexture(nil, "BACKGROUND", nil, 2); m.back:SetColorTexture(0.071, 0.063, 0.048, 1); m.back:SetSize(66, 66); m.back:SetPoint("CENTER", m, "TOP", 0, -44)
  m.icon = m:CreateTexture(nil, "ARTWORK", nil, 7); m.icon:SetSize(66, 66); m.icon:SetPoint("CENTER", m, "TOP", 0, -44); m.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  m.scn = U.newScene(m, 66, 66, m.back)
  -- the picture is the card's own: its 3D model (a creature) or painting (a place), under a frame of badges and text
  local okm, mdl = pcall(CreateFrame, "DressUpModel", nil, m)
  if okm and mdl then
    mdl:SetSize(62, 62); mdl:SetPoint("CENTER", m, "TOP", 0, -44); mdl:SetFrameLevel(U.lv(m) + 2); mdl:Hide()
    mdl:SetScript("OnModelLoaded", function(self) pcall(function() if self.SetPortraitZoom and self.zoom then self:SetPortraitZoom(self.zoom) end; if RG.ArcadeApplyCam then RG.ArcadeApplyCam(self) end; if self.SetFacing then self:SetFacing(0.5) end end) end)
    m.mdl = mdl
  end
  local top = CreateFrame("Frame", nil, m); top:SetAllPoints(m); top:SetFrameLevel(U.lv(m) + 4)
  m.top = top
  m.flashTex = top:CreateTexture(nil, "OVERLAY", nil, 6); m.flashTex:SetTexture(U.MEDIA .. "Glow"); m.flashTex:SetBlendMode("ADD"); m.flashTex:SetSize(170, 170); m.flashTex:SetPoint("CENTER", m, "TOP", 0, -44); m.flashTex:SetVertexColor(1, 0.9, 0.55, 1); m.flashTex:Hide()
  m.tile = top:CreateTexture(nil, "ARTWORK", nil, 2); m.tile:SetSize(88, 88); m.tile:SetPoint("TOP", m, "TOP", 0, 0)
  -- the square portrait is trimmed to the frame's outline (arch, or shield for Taunt)
  pcall(function()
    m.mask = m:CreateMaskTexture(); m.mask:SetAllPoints(m.tile)
    m.mask:SetTexture(U.MEDIA .. "MinionFrameMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m.icon:AddMaskTexture(m.mask); m.back:AddMaskTexture(m.mask)
  end)
  m.ice = top:CreateTexture(nil, "ARTWORK", nil, 3); m.ice:SetTexture(U.MEDIA .. "Ice"); m.ice:SetSize(84, 84); m.ice:SetPoint("CENTER", m.tile, "CENTER"); m.ice:SetAlpha(0.7); m.ice:Hide()
  m.bubble = top:CreateTexture(nil, "ARTWORK", nil, 4); m.bubble:SetTexture(U.MEDIA .. "Bubble"); m.bubble:SetBlendMode("ADD"); m.bubble:SetSize(96, 96); m.bubble:SetPoint("CENTER", m.tile, "CENTER"); m.bubble:Hide()
  m.atkB = top:CreateTexture(nil, "OVERLAY", nil, 1); m.atkB:SetTexture(U.MEDIA .. "BadgeAtk"); m.atkB:SetSize(32, 32); m.atkB:SetPoint("CENTER", m.tile, "BOTTOMLEFT", 8, 6)
  m.hpB = top:CreateTexture(nil, "OVERLAY", nil, 1); m.hpB:SetTexture(U.MEDIA .. "BadgeHp"); m.hpB:SetSize(32, 32); m.hpB:SetPoint("CENTER", m.tile, "BOTTOMRIGHT", -8, 6)
  m.atkT = U.fs(top, "title", 17, "OVERLAY", "OUTLINE"); m.atkT:SetPoint("CENTER", m.atkB, "CENTER", 0, 0)
  m.hpT = U.fs(top, "title", 17, "OVERLAY", "OUTLINE"); m.hpT:SetPoint("CENTER", m.hpB, "CENTER", 0, 0)
  -- the name sits inside the tile, on a dark band across the top: nothing hangs below the tile to run into the hero or the turn banner
  m.nameBand = top:CreateTexture(nil, "ARTWORK", nil, 3); m.nameBand:SetColorTexture(0.02, 0.015, 0.05, 0.62)
  m.nameBand:SetPoint("TOPLEFT", m.tile, "TOPLEFT", 8, -3); m.nameBand:SetPoint("TOPRIGHT", m.tile, "TOPRIGHT", -8, -3); m.nameBand:SetHeight(14)
  m.name = U.fs(top, "head", 9, "OVERLAY"); m.name:SetPoint("TOP", m.tile, "TOP", 0, -6); m.name:SetWidth(MW - 16); m.name:SetWordWrap(false); m.name:SetTextColor(0.95, 0.9, 0.78)
  m.zz = U.fs(top, "title", 14, "OVERLAY", "OUTLINE"); m.zz:SetPoint("TOPRIGHT", m.tile, "TOPRIGHT", -8, -20); m.zz:SetTextColor(0.7, 0.8, 1); m.zz:SetText("Zz")
  m.fx = U.fs(top, "head", 9, "OVERLAY", "OUTLINE"); m.fx:SetPoint("TOPLEFT", m.tile, "TOPLEFT", 8, -20); m.fx:SetTextColor(1, 0.85, 0.5)
  m:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  m:SetScript("OnClick", function(self, btn) if btn == "RightButton" then clearTarget() else onChar(self.ref) end end)
  m:SetScript("OnEnter", function(self)
    self.hov = true; S.hoverRef = self.ref
    if self.m and self.m.key and B.defs[self.m.key] then preview(self.m.key, self.m, V(self.m.side))
    elseif self.m then
      -- a token has no card: describe it
      win.tokTip:SetText("|cfff5d273" .. self.m.name .. "|r\n" .. self.m.atk .. "/" .. self.m.hp .. (self.m.kw.taunt and "  Taunt" or "")); win.tokTip:Show()
    end
  end)
  m:SetScript("OnLeave", function(self) self.hov = false; if S.hoverRef == self.ref then S.hoverRef = nil end; win.tokTip:Hide() end)
  return m
end

local function paintMinion(w, m, side)
  w.m, w.ref = m, m.uid
  w:Show()
  local cc = m.key and not m.token and cardObj(m.key)
  -- the same picture the card shows: a creature's model, a place's painting, an item's icon
  local pk, p1, l, r, t, b = "icon", iconOf(m.key, m)
  if cc and U.portrait then pk, p1, l, r, t, b = U.portrait(cc) end
  local shownModel = false
  if pk == "model" and w.mdl and w.mdl.SetDisplayInfo then
    if w.mdlId ~= p1 then w.mdlOk = pcall(w.mdl.SetDisplayInfo, w.mdl, p1); w.mdlId = p1 end
    shownModel = w.mdlOk and true or false
    if shownModel then
      w.mdl.zoom = cc and U.modelZoom and U.modelZoom(cc) or 0.4
      if w.mdl.SetPortraitZoom then pcall(w.mdl.SetPortraitZoom, w.mdl, w.mdl.zoom) end
      if cc and RG.ArcadeApplyCam then RG.ArcadeApplyCam(w.mdl, cc) end
      if w.mdl.SetPosition then pcall(w.mdl.SetPosition, w.mdl, 0, 0, 0) end
    end
  end
  if w.mdl then w.mdl:SetShown(shownModel) end
  if pk == "tex" then w.icon:SetTexture(p1); w.icon:SetTexCoord(l, r, t, b)
  else w.icon:SetTexture((pk == "icon" and p1) or iconOf(m.key, m)); w.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
  -- an item, a spell or a token has only an icon: it sits as a medallion on scenery of its own, so no two look alike
  local cut = pk == "tex" and cc and cc.kind ~= 3   -- (an item's or a creature's cut-out picture: over scenery of its own too)
  local medal = (pk ~= "tex" and pk ~= "scene") and not shownModel
  local own = cut and cc.road and cc.road.po and RG.RoadBack   -- (a road card's figure stands before its own place)
  if own then w.back:SetTexture((own(cc))); w.back:SetTexCoord(select(2, own(cc)))
  else w.back:SetColorTexture(0.071, 0.063, 0.048, 1); w.back:SetTexCoord(0, 1, 0, 1) end
  if own then U.hideScene(w.scn)
  elseif pk == "scene" and cc then U.setScene(w.scn, cc, false)
  elseif shownModel and cc and U.sharedModel and U.sharedModel(cc) then U.setScene(w.scn, cc, false)
  elseif medal or cut then U.setScene(w.scn, cc or { name = m.name or "?", kind = 3, id = #(m.key or m.name or "?") }, false)
  else U.hideScene(w.scn) end
  w.icon:SetSize(medal and 40 or 66, medal and 40 or 66); w.icon:SetShown(not shownModel and pk ~= "scene")
  local iron = m.kw.taunt
  w.tile:SetTexture(U.MEDIA .. (iron and "MinionTaunt" or "MinionFrame"))
  if rawget(w, "mask") then pcall(w.mask.SetTexture, w.mask, U.MEDIA .. (iron and "MinionTauntMask" or "MinionFrameMask"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") end
  local c = side == 1 and TILE_ME or TILE_FOE
  w.tile:SetVertexColor(c[1], c[2], c[3], m.kw.stealth and 0.7 or 1)
  w.icon:SetAlpha(m.kw.stealth and 0.45 or 1)
  w.atkT:SetText(m.atk); w.hpT:SetText(m.hp)
  w.atkT:SetTextColor(1, 1, 1)
  w.hpT:SetTextColor(1, m.hp < m.maxhp and 0.45 or 1, m.hp < m.maxhp and 0.45 or 1)
  w.name:SetText(m.name)
  Sh(w.bubble, m.kw.shield); Sh(w.ice, m.frozen)
  Sh(w.zz, m.sick and not (m.kw.charge or m.kw.rush) and not m.frozen)
  -- its keywords as small icons (not bare letters): windfury, lifesteal, poison, deathrattle, end of turn, stealth
  local bits = {}
  local function ic(path) bits[#bits + 1] = "|TInterface\\Icons\\" .. path .. ":13:13:0:0:64:64:5:59:5:59|t" end
  if m.kw.windfury then ic("Spell_Nature_Windfury") end
  if m.kw.lifesteal then ic("Spell_Shadow_LifeDrain02") end
  if m.kw.poison then ic("Ability_Poisons") end
  if m.dr then ic("Spell_Shadow_DeathCoil") end
  if m.eot then ic("INV_Misc_PocketWatch_01") end
  if m.kw.stealth then ic("Ability_Stealth") end
  if m.trig then ic("INV_Misc_Bell_01") end               -- (it answers to something: "Whenever...")
  if m.fl and m.fl.cleave then ic("Ability_Warrior_Cleave") elseif m.fl and not m.fl.noatk then ic("Spell_Holy_MindVision") end
  if m.rooted or (m.fl and m.fl.noatk) then ic("Spell_Nature_Web") end   -- (it can't attack)
  w.fx:SetText(table.concat(bits, ""))
  w.glow:Hide()
end

local function makeHero(parent, side)
  local h = CreateFrame("Button", nil, parent)
  h:SetSize(112, 112); h.side = side
  h.glow = h:CreateTexture(nil, "BACKGROUND"); h.glow:SetTexture(U.MEDIA .. "Glow"); h.glow:SetBlendMode("ADD"); h.glow:SetSize(190, 190); h.glow:SetPoint("CENTER"); h.glow:Hide()
  h.back = h:CreateTexture(nil, "BACKGROUND", nil, 2); h.back:SetColorTexture(0.071, 0.063, 0.048, 1); h.back:SetSize(76, 76); h.back:SetPoint("CENTER")
  h.icon = h:CreateTexture(nil, "ARTWORK", nil, 1); h.icon:SetSize(76, 76); h.icon:SetPoint("CENTER"); h.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  h.tile = h:CreateTexture(nil, "ARTWORK", nil, 2); h.tile:SetTexture(U.MEDIA .. "HeroFrame"); h.tile:SetAllPoints(h);
  pcall(function()
    h.mask = h:CreateMaskTexture(); h.mask:SetAllPoints(h)
    h.mask:SetTexture(U.MEDIA .. "HeroFrameMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    h.icon:AddMaskTexture(h.mask); h.back:AddMaskTexture(h.mask)
  end) h.tile:SetVertexColor((side == 1 and TILE_ME or TILE_FOE)[1], (side == 1 and TILE_ME or TILE_FOE)[2], (side == 1 and TILE_ME or TILE_FOE)[3], 1)
  h.ice = h:CreateTexture(nil, "ARTWORK", nil, 3); h.ice:SetTexture(U.MEDIA .. "Ice"); h.ice:SetAllPoints(h); h.ice:SetAlpha(0.7); h.ice:Hide()
  h.hpB = h:CreateTexture(nil, "OVERLAY", nil, 1); h.hpB:SetTexture(U.MEDIA .. "BadgeHp"); h.hpB:SetSize(42, 42); h.hpB:SetPoint("CENTER", h, "BOTTOMRIGHT", -6, 8)
  h.hpT = U.fs(h, "title", 22, "OVERLAY", "OUTLINE"); h.hpT:SetPoint("CENTER", h.hpB, "CENTER", 0, 0)
  h.atkB = h:CreateTexture(nil, "OVERLAY", nil, 1); h.atkB:SetTexture(U.MEDIA .. "BadgeAtk"); h.atkB:SetSize(38, 38); h.atkB:SetPoint("CENTER", h, "BOTTOMLEFT", 6, 8)
  h.atkT = U.fs(h, "title", 20, "OVERLAY", "OUTLINE"); h.atkT:SetPoint("CENTER", h.atkB, "CENTER", 0, 0)
  h.arm = U.fs(h, "title", 16, "OVERLAY", "OUTLINE"); h.arm:SetPoint("TOPRIGHT", h, "TOPRIGHT", -2, -2); h.arm:SetTextColor(0.989, 0.883, 0.671)
  h.name = U.fs(h, "head", 11, "OVERLAY"); h.name:SetPoint("BOTTOM", h, "TOP", 0, 2); h.name:SetTextColor(0.96, 0.84, 0.5)
  if side == 1 then h.name:Hide() end   -- your own name would sit on your minions' names; the tooltip still has it
  h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  h:SetScript("OnClick", function(self, btn) if btn == "RightButton" then clearTarget() else onChar("h" .. E(self.side)) end end)
  return h
end

local function makeSmall(parent, size)   -- hero power / weapon buttons
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size, size)
  b.glow = b:CreateTexture(nil, "BACKGROUND"); b.glow:SetTexture(U.MEDIA .. "Glow"); b.glow:SetBlendMode("ADD"); b.glow:SetSize(size * 1.8, size * 1.8); b.glow:SetPoint("CENTER"); b.glow:SetVertexColor(0.3, 1, 0.4, 0.9); b.glow:Hide()
  b.back = b:CreateTexture(nil, "BACKGROUND", nil, 2); b.back:SetColorTexture(0.071, 0.063, 0.048, 1); b.back:SetSize(size * 0.72, size * 0.72); b.back:SetPoint("CENTER")
  b.icon = b:CreateTexture(nil, "ARTWORK", nil, 1); b.icon:SetSize(size * 0.74, size * 0.74); b.icon:SetPoint("CENTER"); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.tile = b:CreateTexture(nil, "ARTWORK", nil, 2); b.tile:SetTexture(U.MEDIA .. "Tile"); b.tile:SetAllPoints(b)
  b.cost = b:CreateTexture(nil, "OVERLAY", nil, 1); b.cost:SetTexture(U.MEDIA .. "BadgeCost"); b.cost:SetSize(size * 0.42, size * 0.42); b.cost:SetPoint("CENTER", b, "TOP", 0, -2)
  b.costT = U.fs(b, "title", size * 0.26, "OVERLAY", "OUTLINE"); b.costT:SetPoint("CENTER", b.cost, "CENTER")
  b.t1 = U.fs(b, "title", size * 0.3, "OVERLAY", "OUTLINE"); b.t1:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 2, 0); b.t1:SetTextColor(1, 0.9, 0.4)
  b.t2 = U.fs(b, "title", size * 0.3, "OVERLAY", "OUTLINE"); b.t2:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 0); b.t2:SetTextColor(1, 0.5, 0.5)
  return b
end

local function buildWindow()
  U = RG.ArcadeUI
  win = CreateFrame("Frame", "WaypathBattle", UIParent, "BackdropTemplate")
  win:SetSize(W, H); win:SetPoint("CENTER"); win:SetFrameStrata("HIGH"); win:SetMovable(true); win:EnableMouse(true); win:SetClampedToScreen(true)
  win:SetBackdrop({ bgFile = U.WHITE, edgeFile = U.WHITE, edgeSize = 2 })
  -- Fireside: a carved wooden frame with brass trim around a warm tabletop
  win:SetBackdropColor(0.165, 0.094, 0.043, 1); win:SetBackdropBorderColor(0.65, 0.48, 0.23, 1)
  win.night = win:CreateTexture(nil, "BACKGROUND", nil, 0); win.night:SetColorTexture(0.11, 0.07, 0.035, 1); win.night:SetPoint("TOPLEFT", 10, -10); win.night:SetPoint("BOTTOMRIGHT", -10, 10)
  win.tableF = CreateFrame("Frame", nil, win); win.tableF:SetAllPoints(win); win.tableF:SetFrameLevel(U.lv(win) + 3)
  -- the painted table (tools/arcade/art_table.py): carved frame, leather field, minion rows, hero alcoves, the shelf
  win.table = win.tableF:CreateTexture(nil, "BACKGROUND"); win.table:SetTexture(U.MEDIA .. "Tabletop"); win.table:SetPoint("TOPLEFT", 2, -2); win.table:SetPoint("BOTTOMRIGHT", -2, 2)
  win.tableF:Hide()
  -- the table: a painted backdrop in the colours of your hero's class, with the table drawn over it
  win.scnF = CreateFrame("Frame", nil, win); win.scnF:SetPoint("TOPLEFT", 2, -2); win.scnF:SetPoint("BOTTOMRIGHT", -2, 2); win.scnF:SetFrameLevel(U.lv(win) + 1)
  win.scn = U.newScene(win.scnF, W - 4, H - 4)
  win.bgF = CreateFrame("Frame", nil, win); win.bgF:SetAllPoints(win.scnF); win.bgF:SetFrameLevel(U.lv(win) + 2)
  win.bg = win.bgF:CreateTexture(nil, "ARTWORK"); win.bg:SetTexture(U.MEDIA .. "Board"); win.bg:SetAllPoints(win.bgF); win.bg:SetAlpha(0.72)
  win.scnF:Hide()
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", function(self) self:StartMoving() end)
  win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  win:SetScript("OnMouseUp", function(_, btn) if S.targeting then clearTarget() end end)
  if UISpecialFrames then table.insert(UISpecialFrames, "WaypathBattle") end
  local ph = UIParent and UIParent.GetHeight and UIParent:GetHeight()
  local pw = UIParent and UIParent.GetWidth and UIParent:GetWidth()
  local sc = 1
  if type(ph) == "number" and ph > 0 and ph < H + 30 then sc = math.min(sc, (ph - 30) / H) end
  if type(pw) == "number" and pw > 0 and pw < W + 30 then sc = math.min(sc, (pw - 30) / W) end
  local fit = math.max(0.5, math.min(1, sc))
  do local a = U.store and U.store(); win:SetScale(fit * ((a and tonumber(a.arenaScale)) or 1)) end
  -- drag the corner: a small table beside the game, or a big one
  if U.scaleGrip then win.grip = U.scaleGrip(win, "arenaScale", function() return fit end) end

  win.close = U.gbtn(win, "X", 28, 24, function() win:Hide() end); win.close:SetPoint("TOPRIGHT", -8, -8); win.close:SetFrameLevel(U.lv(win) + 40)
  win.logo = win:CreateTexture(nil, "ARTWORK"); win.logo:SetTexture(RG.LOGO or ""); win.logo:SetSize(26, 26); win.logo:SetPoint("TOPLEFT", 14, -10)
  win.title = U.fs(win, "title", 15); win.title:SetPoint("TOPLEFT", 46, -14); win.title:SetTextColor(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3]); win.title:SetText("WAYPATH ARENA")

  -- screens
  win.menu = CreateFrame("Frame", nil, win); win.menu:SetAllPoints(win); win.menu:SetFrameLevel(U.lv(win) + 5)
  win.deck = CreateFrame("Frame", nil, win); win.deck:SetAllPoints(win); win.deck:SetFrameLevel(U.lv(win) + 5)
  win.board = CreateFrame("Frame", nil, win); win.board:SetAllPoints(win); win.board:SetFrameLevel(U.lv(win) + 5)
  win.fx = CreateFrame("Frame", nil, win); win.fx:SetAllPoints(win); win.fx:SetFrameLevel(U.lv(win) + 60)
  win.fx:EnableMouse(false)

  -- floating numbers and the aiming dots
  for i = 1, 14 do local f = { live = false }; f.fs = U.fs(win.fx, "title", 22, "OVERLAY", "OUTLINE"); f.fs:Hide(); ui.floats[i] = f end
  -- impact flash: a soft burst where something is hit, red for damage and gold for a shield breaking
  win.flash = win.fx:CreateTexture(nil, "OVERLAY"); win.flash:SetTexture(U.MEDIA .. "Glow"); win.flash:SetBlendMode("ADD"); win.flash:Hide()
  ui.flashT = 0
  for i = 1, 16 do local d = win.fx:CreateTexture(nil, "OVERLAY"); d:SetTexture(U.MEDIA .. "Glow"); d:SetBlendMode("ADD"); d:SetSize(26, 26); d:Hide(); ui.dots[i] = d end
  for i = 1, 10 do local d = win.fx:CreateTexture(nil, "OVERLAY"); d:SetTexture(U.MEDIA .. "Glow"); d:SetBlendMode("ADD"); d:SetSize(30, 30); d:SetVertexColor(1, 0.55, 0.2, 1); d:Hide(); ui.trail[i] = d end
  for i = 1, 24 do local t = win.fx:CreateTexture(nil, "OVERLAY"); t:SetTexture(U.MEDIA .. "Glow"); t:SetBlendMode("ADD"); t:SetSize(12, 12); t:Hide(); ui.embers[i] = { tex = t, live = false } end
  ui.reticle = win.fx:CreateTexture(nil, "OVERLAY"); ui.reticle:SetTexture("Interface\\AddOns\\Waypath\\Media\\Ring"); ui.reticle:SetBlendMode("ADD"); ui.reticle:SetSize(46, 46); ui.reticle:Hide()
  win.msg = U.fs(win.fx, "head", 15, "OVERLAY", "OUTLINE"); win.msg:SetPoint("CENTER", win, "BOTTOMLEFT", 600, 506); win.msg:SetTextColor(1, 0.95, 0.75); win.msg:SetText("")
  win.banner = U.fs(win.fx, "title", 40, "OVERLAY", "OUTLINE"); win.banner:SetPoint("CENTER", win, "BOTTOMLEFT", 600, 378); win.banner:SetText(""); win.banner:Hide()
  win.tokTip = U.fs(win.board, "head", 13, "OVERLAY", "OUTLINE"); win.tokTip:SetPoint("CENTER", win, "BOTTOMLEFT", 125, 480); win.tokTip:SetWidth(220); win.tokTip:SetJustifyH("CENTER"); win.tokTip:Hide()

  tick(function(dt)
    -- glide, drop and lunge
    for w in pairs(gliding) do
      local settled = true
      local k = math.min(1, dt * 16)
      if rawget(w, "gx") ~= nil and rawget(w, "bx") ~= nil then
        w.gx = w.gx + (w.bx - w.gx) * k; w.gy = w.gy + (w.by - w.gy) * k
        if math.abs(w.bx - w.gx) > 0.4 or math.abs(w.by - w.gy) > 0.4 then settled = false else w.gx, w.gy = w.bx, w.by end
        local ox, oy = 0, 0
        local L = rawget(w, "lunge")
        if L then
          L.t = L.t + dt
          local q = L.t / L.dur
          if q >= 1 then w.lunge = nil else
            local f = math.sin(math.pi * q); f = f * f * (q < 0.5 and 1 or 1)
            ox, oy = L.dx * f, L.dy * f; settled = false
          end
        end
        pt(w, w.gx + ox, w.gy + oy)
      end
      local fl = rawget(w, "flash")
      if fl and w.flashTex then
        w.flash = fl - dt
        if w.flash <= 0 then w.flash = nil; w.flashTex:Hide() else w.flashTex:SetAlpha(math.min(1, w.flash / 0.35)); w.flashTex:Show(); settled = false end
      end
      if settled then gliding[w] = nil end
    end
    -- messages fade, floats rise
    if win.msg and S.msgT > 0 and clock > S.msgT then win.msg:SetText(""); S.msgT = 0 end
    for _, f in ipairs(ui.floats) do
      if f.live then
        f.t = f.t + dt
        local k = f.t / 1.1
        if k >= 1 then f.live = false; f.fs:Hide()
        else f.fs:ClearAllPoints(); f.fs:SetPoint("CENTER", win.fx, "BOTTOMLEFT", f.x, f.y + 46 * k); f.fs:SetAlpha(k < 0.6 and 1 or (1 - k) / 0.4) end
      end
    end
    -- aiming arrow
    if not S.targeting and ui.reticle then ui.reticle:Hide() end
    if S.targeting and win:IsShown() and GetCursorPosition then
      local from = S.targeting.from
      local sp = ui.pos[from == "power1" and "power1" or (type(from) == "string" and from:find("^hand") and "hand" or from)]
      if from and type(from) == "string" and from:find("^hand") then sp = { 600, 150 } end
      if sp then
        local cx, cy = GetCursorPosition()
        local es = win:GetEffectiveScale()
        local l, b = win:GetLeft(), win:GetBottom()
        if type(cx) == "number" and type(es) == "number" and type(l) == "number" and type(b) == "number" and es > 0 then
          local tx, ty = cx / es - l, cy / es - b
          local n = #ui.dots
          for i, d in ipairs(ui.dots) do
            local k = i / n
            d:ClearAllPoints(); d:SetPoint("CENTER", win, "BOTTOMLEFT", sp[1] + (tx - sp[1]) * k, sp[2] + (ty - sp[2]) * k + math.sin(k * 3.14) * 18)
            d:SetSize(14 + 20 * k, 14 + 20 * k); d:SetVertexColor(0.4 + 0.6 * k, 1 - 0.5 * k, 0.4, 0.95); d:Show()
          end
          -- a ring on the cursor: bright over something you can hit, grey over nothing
          local t = S.targeting
          local over = S.hoverRef and t.valid and t.valid[S.hoverRef]
          ui.reticle:ClearAllPoints(); ui.reticle:SetPoint("CENTER", win, "BOTTOMLEFT", tx, ty)
          local pulse = 1 + 0.12 * math.sin((S.ph or 0) * 10)
          ui.reticle:SetSize((over and 58 or 40) * pulse, (over and 58 or 40) * pulse)
          if over then ui.reticle:SetVertexColor(1, 0.35, 0.25, 1) else ui.reticle:SetVertexColor(0.821, 0.733, 0.557, 0.55) end
          ui.reticle:Show()
        end
      end
    end
    -- ready attackers breathe; a pending end-turn warning makes them blaze
    do
      S.ph = (S.ph or 0) + dt
      local warn = (S.warnT or 0) > 0
      for s2 = 1, 2 do for _, w in ipairs(ui.mins[s2]) do
        if rawget(w, "pulse") and w:IsShown() then
          local a = warn and (0.65 + 0.35 * math.sin(S.ph * 9)) or (0.62 + 0.28 * math.sin(S.ph * 3))
          w.glow:SetAlpha(a); w.glow:SetSize(warn and 175 or 150, warn and 175 or 150)
        end
      end end
      for s2 = 1, 2 do local h = ui.hero[s2]
        if rawget(h, "pulse") then h.glow:SetAlpha(warn and (0.65 + 0.35 * math.sin(S.ph * 9)) or (0.62 + 0.28 * math.sin(S.ph * 3))) end
      end
      if warn then S.warnT = S.warnT - dt end
    end
    -- hit shake
    for w in pairs(ui.shaking) do
      w.shk = w.shk - dt
      if w.shk <= 0 then ui.shaking[w] = nil; w.shk = nil; if rawget(w, "bx") then pt(w, w.bx, w.by) end
      else
        local a = 5 * (w.shk / 0.3)
        if rawget(w, "bx") then pt(w, w.bx + math.sin(S.ph * 70) * a, w.by + math.cos(S.ph * 83) * a * 0.6) end
      end
    end
    -- embers from fallen minions
    for _, e in ipairs(ui.embers) do
      if e.live then
        e.t = e.t + dt
        local k = e.t / e.dur
        if k >= 1 then e.live = false; e.tex:Hide()
        else
          e.tex:ClearAllPoints(); e.tex:SetPoint("CENTER", win, "BOTTOMLEFT", e.x + e.vx * e.t, e.y + e.vy * e.t - 30 * e.t * e.t)
          e.tex:SetAlpha(1 - k); e.tex:SetSize(e.sz * (1 - 0.5 * k), e.sz * (1 - 0.5 * k))
        end
      end
    end
    -- mana crystals pop when they fill
    for s2 = 1, 2 do for _, c in ipairs(ui.crystals[s2]) do
      if rawget(c, "pop") then
        c.pop = c.pop - dt
        if c.pop <= 0 then c.pop = nil; c:SetSize(24, 24) else local q = math.sin(math.pi * (1 - c.pop / 0.45)); c:SetSize(24 + 12 * q, 24 + 12 * q) end
      end
    end end
    -- the opponent's clock in a player duel
    if S.pvp and win.clockT and RG.Duel and RG.Duel.opponentLeft then
      local left = RG.Duel.opponentLeft()
      if left then
        local m, sec = math.floor(left / 60), math.floor(left % 60)
        win.clockT:SetText(string.format("%s's clock  %d:%02d", S.foeName or "Opponent", m, sec))
        win.clockT:SetTextColor(left < 30 and 1 or 0.82, left < 30 and 0.4 or 0.7, left < 30 and 0.35 or 0.95)
      else win.clockT:SetText("") end
    end
    -- strike trail
    if ui.flashT and ui.flashT > 0 then
      ui.flashT = ui.flashT - dt
      local k = math.max(0, ui.flashT) / 0.3
      win.flash:SetAlpha(k)
      local sz = (ui.flashSize or 120) * (1.6 - 0.6 * k)
      win.flash:SetSize(sz, sz)
      if ui.flashT <= 0 then win.flash:Hide() end
    end
    if ui.shakeT and ui.shakeT > 0 then
      ui.shakeT = ui.shakeT - dt
      local m = 5 * math.max(0, ui.shakeT) / 0.25
      win.fx:ClearAllPoints(); win.fx:SetPoint("TOPLEFT", win, "TOPLEFT", (math.random() - 0.5) * 2 * m, (math.random() - 0.5) * 2 * m)
      win.fx:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", (math.random() - 0.5) * 2 * m, (math.random() - 0.5) * 2 * m)
      if ui.shakeT <= 0 then win.fx:ClearAllPoints(); win.fx:SetAllPoints(win) end
    end
    if ui.trailT and ui.trailT > 0 then
      ui.trailT = ui.trailT - dt
      local k = 1 - math.max(0, ui.trailT) / 0.35
      for i, d in ipairs(ui.trail) do
        local q = (i / #ui.trail)
        d:ClearAllPoints()
        d:SetPoint("CENTER", win, "BOTTOMLEFT", ui.t1[1] + (ui.t2[1] - ui.t1[1]) * math.min(1, q * 0.5 + k * 0.5), ui.t1[2] + (ui.t2[2] - ui.t1[2]) * math.min(1, q * 0.5 + k * 0.5))
        d:SetAlpha(math.max(0, 1 - k) * (0.4 + 0.6 * q)); d:Show()
      end
      if ui.trailT <= 0 then for _, d in ipairs(ui.trail) do d:Hide() end end
    end
  end)
  return win
end

-- ---------------------------------------------------------------------------
-- The board
-- ---------------------------------------------------------------------------
pt = function(w, x, y) w:ClearAllPoints(); w:SetPoint("CENTER", win, "BOTTOMLEFT", x, y) end
-- Things glide to their place instead of jumping: a drawn card slides in from the deck, a summoned minion drops
-- onto the board with a flash, attackers lunge at their target.
local DECK_POS = { [1] = { 1065, 108 }, [2] = { 1065, 548 } }
local function place(w, x, y, fromX, fromY)
  w.bx, w.by = x, y
  if rawget(w, "gx") == nil then
    w.gx, w.gy = fromX or x, fromY or y
    if fromX then w.fresh = true end
  end
  gliding[w] = true
end
local function unplace(w) w.gx, w.gy = nil, nil; gliding[w] = nil; w.lunge = nil end
local function lunge(w, tx, ty)
  if not w or rawget(w, "bx") == nil then return end
  w.lunge = { t = 0, dur = 0.34, dx = (tx - w.bx) * 0.55, dy = (ty - w.by) * 0.55 }
  gliding[w] = true
end
local GREEN, RED = { 0.3, 1, 0.4, 0.95 }, { 1, 0.3, 0.25, 0.95 }
local logLines = {}
local function logLine(txt)
  logLines[#logLines + 1] = txt
  while #logLines > 11 do table.remove(logLines, 1) end
  if win and win.log then win.log:SetText(table.concat(logLines, "\n")) end
end

local function strike(a, d)
  local p1, p2 = ui.pos[a], ui.pos[d]
  if not p1 or not p2 then return end
  ui.t1, ui.t2, ui.trailT = p1, p2, 0.35
  lunge(ui.widgetOf[a], p2[1], p2[2])
end

local function banner(txt, r, g, b)
  win.banner:SetText(txt); win.banner:SetTextColor(r, g, b); win.banner:Show()
  local id = (S.bid or 0) + 1; S.bid = id
  after(1.3, function() if S.bid == id then win.banner:Hide() end end)
end

local function consume()
  if not game then return end
  local evs = game.ev; game.ev = {}
  local n = 0
  for _, e in ipairs(evs) do
    local p = e.tgt and ui.pos[e.tgt]
    if e.t == "dmg" and p then
      floatText(p[1], p[2], "-" .. e.n, 1, 0.3, 0.3, e.n >= 5 and 34 or 26)
      win.flash:ClearAllPoints(); win.flash:SetPoint("CENTER", win.fx, "BOTTOMLEFT", p[1], p[2]); win.flash:SetVertexColor(1, 0.25, 0.15, 1)
      ui.flashT, ui.flashSize = 0.3, e.n >= 5 and 220 or 150; win.flash:Show()
      if e.n >= 5 then ui.shakeT = 0.25 end
      local w = ui.widgetOf[e.tgt]
      if w then w.shk = 0.3; ui.shaking[w] = true; gliding[w] = nil end
      sfx("hit")
    elseif e.t == "heal" and p then floatText(p[1], p[2], "+" .. e.n, 0.4, 1, 0.5, 24)
    elseif e.t == "pop" and p then
      floatText(p[1], p[2], "Shield!", 1, 0.9, 0.5, 18)
      win.flash:ClearAllPoints(); win.flash:SetPoint("CENTER", win.fx, "BOTTOMLEFT", p[1], p[2]); win.flash:SetVertexColor(1, 0.9, 0.5, 1)
      ui.flashT, ui.flashSize = 0.3, 140; win.flash:Show()
    elseif e.t == "armor" and p then floatText(p[1], p[2], "+" .. e.n .. " armor", 0.989, 0.883, 0.671, 16)
    elseif e.t == "freeze" and p then floatText(p[1], p[2], "Frozen", 0.5, 0.85, 1, 16)
    elseif e.t == "silence" and p then floatText(p[1], p[2], "Silenced", 0.8, 0.8, 0.8, 16)
    elseif e.t == "attack" then strike(e.a, e.d)
    elseif e.t == "play" then
      local d = B.defs[e.key]
      if d then
        logLine((e.side == ME and "|cff9fe39a" or "|cffe39a9a") .. (e.side == ME and "You play " or (S.pvp and (S.foeName .. " plays ") or "Foe plays ")) .. d.name .. "|r")
        if e.side ~= ME then preview(e.key, nil, 2) end
        sfx("play")
      end
    elseif e.t == "die" then
      logLine("|cffaaaaaa" .. (e.name or "A minion") .. " dies|r")
      if p then
        for _, em in ipairs(ui.embers) do
          if not em.live and n < 8 then
            n = n + 1
            em.live, em.t, em.dur = true, 0, 0.7 + math.random() * 0.5
            em.x, em.y = p[1] + (math.random() - 0.5) * 50, p[2] + (math.random() - 0.5) * 40
            em.vx, em.vy, em.sz = (math.random() - 0.5) * 70, 30 + math.random() * 70, 14 + math.random() * 12
            em.tex:SetVertexColor(1, 0.5 + math.random() * 0.3, 0.2, 1); em.tex:Show()
          end
        end
        n = 0
      end
    elseif e.t == "discover" and e.side ~= ME then logLine("|cffe39a9a" .. (S.pvp and (S.foeName or "The foe") or "Foe") .. " discovers a card|r")
    elseif e.t == "fatigue" then say((e.side == ME and "You are" or "The foe is") .. " out of cards: " .. e.n .. " damage!", 3)
    elseif e.t == "burn" then if e.side == ME then say("Your hand is full. " .. (B.defs[e.key] and B.defs[e.key].name or "A card") .. " burns.", 3) end
    elseif e.t == "turn" then
      if S.mode == "play" and e.side == ME then sfx("turn") end
      if S.mode == "play" then banner(e.side == ME and "Your turn" or "Opponent's turn", e.side == ME and 0.96 or 0.8, e.side == ME and 0.82 or 0.6, e.side == ME and 0.45 or 0.95) end
    end
  end
end

-- Ladder: update the rating for a finished duel. Returns the result table, or nil if the game was unranked.
local function rankResult(a, won)
  local R = RG.Rank
  if not (a and R) or game.winner == 0 then return nil end
  local opp, ranked = nil, true
  if S.pvp then
    opp = S.foeRating or R.START
    -- the same opponent only counts a few times a day, so a pair of friends can't farm the ladder
    local today = date and date("%Y-%m-%d") or "today"
    if a.rDay ~= today then a.rDay = today; a.rVs = {} end
    a.rVs = a.rVs or {}
    local who = (S.foeName or "?"):lower()
    a.rVs[who] = (a.rVs[who] or 0) + 1
    if a.rVs[who] > 3 then ranked = false end
  else
    opp = R.AI[S.level] or R.START
  end
  if not ranked then return { unranked = true } end
  local res = R.apply(a, opp, won)
  -- a reward seal for each new highest rank you reach (falling and climbing again earns nothing twice)
  if res and res.promoted and res.after and res.after.key and RG.ArcadeGrantBonus and (a.rewardKey or 0) < res.after.key then
    a.rewardKey = res.after.key
    RG.ArcadeGrantBonus(1)
    res.reward = true
  end
  return res
end
local function rankLine(res)
  if not res then return "" end
  if res.unranked then return "|cffa89bc9Unranked: you have already played them 3 times today|r" end
  local c = res.after.color
  local hex = string.format("|cff%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
  local d = res.delta
  local txt = (d >= 0 and "|cff9fe39a+" or "|cffe39a9a") .. d .. " RR|r   " .. hex .. res.after.label .. "|r"
  if res.after.top then txt = txt .. "  |cffa89bc9(" .. res.after.rr .. " RR)|r" else txt = txt .. "  |cffa89bc9(" .. res.after.rr .. " / 100)|r" end
  if res.promoted then txt = txt .. "\n|cffffd36bPROMOTED!|r" .. (res.reward and "  |cffd9a8ff+1 reward pack|r" or "") elseif res.demoted then txt = txt .. "\n|cffe39a9aDemoted|r" end
  if res.placement and res.placement <= RG.Rank.PLACEMENT then txt = txt .. "\n|cffa89bc9Placement game " .. res.placement .. " of " .. RG.Rank.PLACEMENT .. "|r" end
  return txt
end
local function overFx(won, a)
  local o = win.over
  if won then o.glow:SetVertexColor(1, 0.8, 0.3, 0.6) else o.glow:SetVertexColor(0.55, 0.35, 0.95, 0.5) end
  local st = a and (S.pvp and a.pvpStreak or a.bStreak) or 0
  o.streak:SetText(won and st > 1 and ("Win streak: " .. st) or "")
  o.rank:SetText(rankLine(S.lastRank))
  o.t = 0
  if PlaySound and SOUNDKIT then local id = won and SOUNDKIT.IG_QUEST_LIST_COMPLETE or SOUNDKIT.IG_QUEST_FAILED; if id then pcall(PlaySound, id) end end
end
local function finish()
  if S.finished then return end
  S.finished = true; S.busy = true
  local a = store()
  local won = game.winner == ME
  local lines, prize = {}, 0
  if S.pvp then
    if a then
      -- (a duel against a player has its own streak: it never adds to or breaks the streak bonus against the computer)
      if won then a.pvpWins = (a.pvpWins or 0) + 1; a.pvpStreak = (a.pvpStreak or 0) + 1 elseif game.winner ~= 0 then a.pvpLoss = (a.pvpLoss or 0) + 1; a.pvpStreak = 0 end
      -- wins and losses by class against class, per card update: /wp share passes them on (no names) to help balance
      local me, foe = game.p[ME] and game.p[ME].class, game.p[3 - ME] and game.p[3 - ME].class
      if game.winner ~= 0 and type(me) == "string" and type(foe) == "string" then
        local ver = tostring(RG.VERSION or "?"):match("^(%d+%.%d+)") or "?"
        a.pvpByClass = a.pvpByClass or {}
        local t = a.pvpByClass[ver] or {}; a.pvpByClass[ver] = t
        local k = me .. ">" .. foe
        local e = t[k] or { 0, 0 }; t[k] = e
        if won then e[1] = e[1] + 1 else e[2] = e[2] + 1 end
      end
    end
    S.lastRank = rankResult(a, won)
    local t = won and "VICTORY" or (game.winner == 0 and "A DRAW" or "DEFEAT")
    win.over.title:SetText(t); win.over.title:SetTextColor(won and 1 or 0.9, won and 0.84 or 0.4, won and 0.4 or 0.4)
    overFx(won, a)
    win.over.body:SetText((won and ("You beat |cfff5d273" .. (S.foeName or "your friend") .. "|r.") or ((S.foeName or "Your opponent") .. " wins this one.")) .. (S.endReason and ("\n" .. S.endReason) or "") .. "\nFriendly duel: no coins are won or lost.")
    after(1.4, function() win.over:Show() end)
    if RG.Duel and RG.Duel.ended then RG.Duel.ended() end
    return
  end
  if a then
    a.stats = a.stats or {}
    if won then
      prize = REWARD[S.level]
      local today = date and date("%Y-%m-%d") or "today"
      if a.arenaDay ~= today then a.arenaDay = today; prize = prize + 8; lines[#lines + 1] = "First arena win today: +8 bonus" end
      a.bWins = (a.bWins or 0) + 1
      a.bStreak = (a.bStreak or 0) + 1
      if RG.ArcadeMountLegacyWin then
        local okL, ll = pcall(RG.ArcadeMountLegacyWin, a, deckOf(a, a.deckSel or 1))
        if okL then for _, x in ipairs(ll) do lines[#lines + 1] = x end end
      end
      local g = U.goalProgress(a, "duel2", 1)
      if g then lines[#lines + 1] = g end
      g = U.goalProgress(a, "win3", 1); if g then lines[#lines + 1] = g end
      if S.level == 3 then g = U.goalProgress(a, "archm", 1); if g then lines[#lines + 1] = g end end
      if a.bStreak % 3 == 0 then prize = prize + 6; lines[#lines + 1] = "Win streak of " .. a.bStreak .. ": +6 bonus" end
    else
      prize = 1; a.bLoss = (a.bLoss or 0) + 1; a.bStreak = 0
    end
    if won then prize = math.floor(prize * (U.EARN_RATE or 1) + 0.5) end   -- wins pay the same +20% as everything else you earn
    a.coins = (a.coins or 0) + prize; a.stats.duel = (a.stats.duel or 0) + prize
  end
  S.lastRank = rankResult(a, won)
  local t = won and "VICTORY" or (game.winner == 0 and "A DRAW" or "DEFEAT")
  win.over.title:SetText(t); win.over.title:SetTextColor(won and 1 or 0.9, won and 0.84 or 0.4, won and 0.4 or 0.4)
  overFx(won, a)
  win.over.body:SetText((won and ("You earn |cfff5d273" .. prize .. " coins|r.") or ("A consolation |cfff5d273" .. prize .. " coin|r for trying.")) .. (#lines > 0 and ("\n" .. table.concat(lines, "\n")) or ""))
  after(1.4, function() win.over:Show() end)
  if RG.ArcadeRefresh then RG.ArcadeRefresh(true) end
end

local function aiStep(gid)
  if gid ~= S.gid or not game or game.over or game.cur ~= 2 then return end
  S.aiN = S.aiN + 1
  local act = S.aiN < 40 and B.aiPick(game, 2, S.level) or nil
  if act then
    B.exec(game, 2, act)
    afterAction()
    if not game.over then after(act.t == "play" and 1.4 or 0.8, function() aiStep(gid) end) end
  else
    B.endTurn(game, 2)
    S.busy = false; S.aiN = 0
    afterAction()
  end
end
local function startAI()
  S.busy = true; S.aiN = 0
  local gid = S.gid
  after(1.5, function() aiStep(gid) end)
end

-- what is still unused this turn: attackers that could swing, cards that could be played, the hero power
local function unused()
  local n, plays, power = 0, 0, false
  -- (a Rush minion with nothing to hit doesn't count)
  for _, m in ipairs(game.p[ME].board) do if B.canAttack(game, ME, m) and #B.attackTargets(game, ME, m) > 0 then n = n + 1 end end
  if B.canAttack(game, ME, game.p[ME]) then n = n + 1 end
  for i = 1, #game.p[ME].hand do if B.canPlay(game, ME, i) then plays = plays + 1 end end
  if B.canHeroPower(game, ME) then power = true end
  return n, plays, power
end
local WARN_MODES = { [0] = "Off", [1] = "Attackers", [2] = "Everything" }
local function warnMode() local a = store(); return a and a.endWarn or 1 end
local function endTurn()
  if not myTurn() then return end
  local mode = warnMode()
  if mode > 0 and not S.confirmEnd then
    local n, plays, power = unused()
    local bits = {}
    if n > 0 then bits[#bits + 1] = n .. (n == 1 and " attacker is" or " attackers are") .. " ready" end
    if mode >= 2 and plays > 0 then bits[#bits + 1] = plays .. (plays == 1 and " card is" or " cards are") .. " playable" end
    if mode >= 2 and power then bits[#bits + 1] = "your hero power is unused" end
    if #bits > 0 then
      S.confirmEnd = true; S.warnT = 3
      win.endBtn:SetText("End anyway?")
      say("|cffffd060" .. table.concat(bits, ", ") .. ".|r  Click End Turn again to end your turn.", 4)
      sfx("click")
      local id = (S.warnId or 0) + 1; S.warnId = id
      after(4, function() if S.warnId == id then S.confirmEnd = false; S.warnT = 0; if win.endBtn then win.endBtn:SetText("End Turn") end end end)
      refresh()
      return
    end
  end
  S.confirmEnd = false; S.warnT = 0; S.warnId = (S.warnId or 0) + 1
  win.endBtn:SetText("End Turn")
  clearTarget()
  B.endTurn(game, ME)
  sendMove({ t = "end" })
  if S.pvp then afterAction() return end
  if not game.over and game.cur == 2 then S.busy = true end
  afterAction()
  if not game.over and game.cur == 2 then startAI() end
end

function RG.ArenaDiscoverPick(i)
  if not (game and game.pend and game.pend.side == ME and game.cur == ME) then return end
  if B.choose(game, ME, i) then sendMove({ t = "pick", i = i }); sfx("draw"); afterAction() end
end

afterAction = function()
  if S.confirmEnd then S.confirmEnd = false; S.warnT = 0; if win and win.endBtn then win.endBtn:SetText("End Turn") end end
  consume()
  refresh()
  if game and game.over then finish() end
end

function ui.bindHeroes()
  for s = 1, 2 do
    ui.widgetOf["h" .. E(s)] = ui.hero[s]
    ui.pos["h" .. E(s)] = { HERO_POS[s][1], HERO_POS[s][2] }
  end
end
local function makeBoard()
  local bd = win.board
  win.pv = U.makeCard(bd, 230); pt(win.pv, 125, 470); win.pv.noTip = true; win.pv.hover = false; win.pv:Hide()
  win.log = U.fs(bd, "body", 12, "OVERLAY"); win.log:SetPoint("TOPLEFT", win, "BOTTOMLEFT", 14, 300); win.log:SetWidth(232); win.log:SetJustifyH("LEFT"); win.log:SetJustifyV("TOP"); win.log:SetTextColor(0.85, 0.8, 0.65); win.log:SetText("")
  for s = 1, 2 do
    for i = 1, 7 do ui.mins[s][i] = makeMinion(bd); ui.mins[s][i]:Hide() end
  end
  ui.hero = { makeHero(bd, 1), makeHero(bd, 2) }
  ui.power, ui.weapon = {}, {}
  for s = 1, 2 do
    local x, y = HERO_POS[s][1], HERO_POS[s][2]
    place(ui.hero[s], x, y); ui.hero[s].gx, ui.hero[s].gy = x, y; pt(ui.hero[s], x, y)
    ui.power[s] = makeSmall(bd, 62); pt(ui.power[s], POWER_POS[s][1], POWER_POS[s][2])
    ui.weapon[s] = makeSmall(bd, 56); pt(ui.weapon[s], WEAPON_POS[s][1], WEAPON_POS[s][2]); ui.weapon[s].cost:Hide(); ui.weapon[s].costT:Hide()
    ui.weapon[s]:Hide()
  end
  ui.pos.power1 = { POWER_POS[1][1], POWER_POS[1][2] }
  ui.bindHeroes()
  ui.power[1]:RegisterForClicks("LeftButtonUp"); ui.power[1]:SetScript("OnClick", function() onPower() end)
  for s = 1, 2 do
    ui.power[s]:SetScript("OnEnter", function(self)
      local h = B.HERO[game.p[E(s)].class]
      win.tokTip:SetText("|cfff5d273" .. h.power .. "|r  (" .. (h.cost or 2) .. " mana)\n" .. h.text); win.tokTip:Show()
    end)
    ui.power[s]:SetScript("OnLeave", function() win.tokTip:Hide() end)
    ui.weapon[s]:SetScript("OnEnter", function(self)
      local w = game.p[E(s)].weapon
      -- (what it does besides hitting: its card's words after "Equip a ... weapon.")
      local wd = w and w.key and B.defs[w.key]
      local wtx = wd and wd.type == "weapon" and (wd.text or ""):gsub("^Equip an? %d+/%d+ weapon%.%s*", "") or nil
      if wtx == "" then wtx = nil end
      if w then win.tokTip:SetText("|cfff5d273" .. (w.name or "Weapon") .. "|r\n" .. w.atk .. " attack, " .. w.dur .. " durability" .. (wtx and ("\n" .. wtx) or "")); win.tokTip:Show() end
    end)
    ui.weapon[s]:SetScript("OnLeave", function() win.tokTip:Hide() end)
    ui.hero[s]:SetScript("OnEnter", function() S.hoverRef = "h" .. E(s); win.tokTip:SetText("|cfff5d273" .. game.p[E(s)].name .. "|r\n" .. B.HERO[game.p[E(s)].class].title); win.tokTip:Show() end)
    ui.hero[s]:SetScript("OnLeave", function() if S.hoverRef == "h" .. E(s) then S.hoverRef = nil end; win.tokTip:Hide() end)
  end
  -- hand
  for i = 1, 10 do
    local w = U.makeCard(bd, HW); w.noTip = true; w.hover = false; w.hslot = i
    w.onCard = function(self, btn) onHand(self.hslot, btn) end
    w:HookScript("OnEnter", function(self) self.hov = true; if game and game.p[ME].hand[self.hslot] then preview(game.p[ME].hand[self.hslot], nil, 1) end; refresh() end)
    w:HookScript("OnLeave", function(self) self.hov = false; refresh() end)
    w:Hide(); ui.hand[i] = w
    local b = bd:CreateTexture(nil, "ARTWORK"); b:SetTexture(U.MEDIA .. "Back"); b:SetTexCoord(0, 1, 0, 358 / 512); b:SetSize(22, 31); b:Hide(); ui.back[i] = b
  end
  -- mana
  ui.mana = {}
  for s = 1, 2 do
    for i = 1, 10 do
      local c = bd:CreateTexture(nil, "ARTWORK"); c:SetTexture(U.MEDIA .. "Crystal"); c:SetSize(24, 24)
      c:SetPoint("CENTER", win, "BOTTOMLEFT", 1005 + ((i - 1) % 5) * 28, (s == 1 and 166 or 604) - math.floor((i - 1) / 5) * 28)
      c:Hide(); ui.crystals[s][i] = c
    end
    ui.mana[s] = U.fs(bd, "title", 19, "OVERLAY", "OUTLINE"); ui.mana[s]:SetPoint("CENTER", win, "BOTTOMLEFT", 1065, s == 1 and 204 or 640); ui.mana[s]:SetTextColor(0.6, 0.8, 1)
  end
  ui.deckT = { U.fs(bd, "head", 13, "OVERLAY"), U.fs(bd, "head", 13, "OVERLAY") }
  ui.deckT[1]:SetPoint("CENTER", win, "BOTTOMLEFT", 1065, 108); ui.deckT[2]:SetPoint("CENTER", win, "BOTTOMLEFT", 1065, 548)
  for s = 1, 2 do ui.deckT[s]:SetTextColor(0.885, 0.79, 0.6) end
  win.endBtn = U.gbtn(bd, "End Turn", 170, 40, endTurn, true); pt(win.endBtn, 1065, 378)
  local function warnLabel() return "Reminder: " .. WARN_MODES[warnMode()] end
  win.warnBtn = U.gbtn(bd, warnLabel(), 170, 20, function(self)
    local a = store(); if not a then return end
    a.endWarn = (warnMode() + 1) % 3; self:SetText(warnLabel()); S.confirmEnd = false; win.endBtn:SetText("End Turn")
  end)
  pt(win.warnBtn, 1065, 336)
  win.sndBtn = U.gbtn(bd, "Sound: On", 170, 20, function(self)
    local a = store(); if not a then return end
    a.mute = not a.mute or nil; self:SetText(a.mute and "Sound: Off" or "Sound: On")
  end)
  pt(win.sndBtn, 1065, 312)
  win.turnT = U.fs(bd, "head", 13, "OVERLAY", "OUTLINE"); win.turnT:SetPoint("CENTER", win, "BOTTOMLEFT", 1065, 436); win.turnT:SetTextColor(0.96, 0.84, 0.5)
  win.clockT = U.fs(bd, "head", 12, "OVERLAY", "OUTLINE"); win.clockT:SetPoint("CENTER", win, "BOTTOMLEFT", 1065, 412)
  win.concede = U.gbtn(bd, "Concede", 90, 22, function(self)
    if not game or game.over then win:Hide() return end
    if not S.sure then S.sure = true; self:SetText("Sure?"); after(3, function() S.sure = false; if win.concede then win.concede:SetText("Concede") end end) return end
    S.sure = false; self:SetText("Concede"); game.over = true; game.winner = 3 - ME; S.endReason = S.pvp and "You conceded." or nil; if S.pvp and RG.Duel then RG.Duel.sendEnd("F") end; afterAction()
  end)
  win.concede:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 14, 10)
  -- emotes (player duels): six friendly lines, shown as a speech bubble by your hero or theirs
  local EMOTES = { "Greetings!", "Well played.", "Thanks!", "Wow!", "Oops.", "Your move." }
  RG.ARENA_EMOTES = EMOTES
  win.bubbles = {}
  for k = 1, 2 do
    local b = CreateFrame("Frame", nil, bd, "BackdropTemplate"); b:SetSize(150, 34); b:SetFrameLevel(U.lv(bd) + 90)
    b:SetBackdrop({ bgFile = U.WHITE, edgeFile = U.WHITE, edgeSize = 1 }); b:SetBackdropColor(0.97, 0.94, 0.85, 0.97); b:SetBackdropBorderColor(0.6, 0.45, 0.2, 1)
    b.t = U.fs(b, "head", 12, "OVERLAY"); b.t:SetPoint("CENTER"); b.t:SetTextColor(0.15, 0.1, 0.05)
    pt(b, 790, k == 1 and 262 or 590); b:Hide(); win.bubbles[k] = b
  end
  win.emoteMenu = CreateFrame("Frame", nil, bd, "BackdropTemplate"); win.emoteMenu:SetSize(150, #EMOTES * 26 + 42); win.emoteMenu:SetFrameLevel(U.lv(bd) + 100)
  win.emoteMenu:SetBackdrop({ bgFile = U.WHITE, edgeFile = U.WHITE, edgeSize = 1 }); win.emoteMenu:SetBackdropColor(0.052, 0.047, 0.035, 0.96); win.emoteMenu:SetBackdropBorderColor(0.72, 0.58, 0.3, 1)
  win.emoteMenu:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 110, 36); win.emoteMenu:Hide()
  for i, txt in ipairs(EMOTES) do
    local b = U.gbtn(win.emoteMenu, txt, 134, 22, function() win.emoteMenu:Hide(); RG.ArenaEmote(i) end)
    b:SetPoint("TOPLEFT", 8, -8 - (i - 1) * 26)
  end
  win.emoteMute = U.gbtn(win.emoteMenu, "Hide their emotes", 134, 22, function(self)
    local a = store(); if not a then return end
    a.noEmotes = not a.noEmotes
    self:SetText(a.noEmotes and "Show their emotes" or "Hide their emotes")
  end)
  win.emoteMute:SetPoint("BOTTOMLEFT", 8, 8)
  win.emoteBtn = U.gbtn(bd, "Emote", 80, 22, function() win.emoteMenu:SetShown(not win.emoteMenu:IsShown()) end)
  win.emoteBtn:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 110, 10); win.emoteBtn:Hide()
  -- the opening-hand table: a dark panel so the cards and the button read clearly over the board
  win.mullPanel = CreateFrame("Frame", nil, bd, "BackdropTemplate")
  win.mullPanel:SetSize(760, 260); pt(win.mullPanel, 600, 392); win.mullPanel:SetFrameLevel(U.lv(bd) + 3)
  win.mullPanel:SetBackdrop({ bgFile = U.WHITE, edgeFile = U.WHITE, edgeSize = 2 }); win.mullPanel:SetBackdropColor(0.052, 0.047, 0.035, 0.93); win.mullPanel:SetBackdropBorderColor(0.72, 0.58, 0.3, 1)
  win.mullPanel:Hide()
  -- the mulligan's instruction lives inside the panel, above the cards (never over them)
  win.mullTitle = U.fs(win.mullPanel, "head", 15, "OVERLAY"); pt(win.mullTitle, 600, 503); win.mullTitle:SetTextColor(0.96, 0.84, 0.5)
  win.mullTitle:SetText("Click any cards you want to swap, then keep the rest."); win.mullTitle:Hide()
  win.mullBtn = U.gbtn(bd, "Keep these cards", 200, 38, function() RG.BattleMulligan() end, true); pt(win.mullBtn, 600, 283); win.mullBtn:Hide(); win.mullBtn:SetFrameLevel(U.lv(bd) + 120)
  -- Discover: choose one of three cards
  win.discPanel = CreateFrame("Frame", nil, bd, "BackdropTemplate")
  win.discPanel:SetSize(820, 400); pt(win.discPanel, 600, 380); win.discPanel:SetFrameLevel(U.lv(bd) + 140); win.discPanel:EnableMouse(true)
  win.discPanel:SetBackdrop({ bgFile = U.WHITE, edgeFile = U.WHITE, edgeSize = 2 }); win.discPanel:SetBackdropColor(0.052, 0.047, 0.035, 0.95); win.discPanel:SetBackdropBorderColor(0.72, 0.58, 0.3, 1)
  win.discTitle = U.fs(win.discPanel, "head", 16, "OVERLAY"); win.discTitle:SetPoint("TOP", 0, -14); win.discTitle:SetTextColor(0.96, 0.84, 0.5); win.discTitle:SetText("Discover: choose a card to add to your hand")
  win.discCards = {}
  for i = 1, 3 do
    local w = U.makeCard(win.discPanel, 230); w.noTip = true; w.hover = false; w:SetFrameLevel(U.lv(win.discPanel) + 4)
    w:SetPoint("CENTER", win.discPanel, "CENTER", (i - 2) * 262, -14)
    w.onCard = function() if RG.ArenaDiscoverPick then RG.ArenaDiscoverPick(i) end end
    win.discCards[i] = w
  end
  win.discPanel:Hide()
  -- the end screen
  win.over = CreateFrame("Frame", nil, win, "BackdropTemplate"); U.darkPanel(win.over, 480, 370); win.over:SetPoint("CENTER", 0, 20); win.over:SetFrameLevel(U.lv(win) + 80); win.over:EnableMouse(true); win.over:Hide()
  local o = win.over
  o.glow = o:CreateTexture(nil, "BACKGROUND", nil, 1); o.glow:SetTexture(U.MEDIA .. "Glow"); o.glow:SetBlendMode("ADD"); o.glow:SetSize(420, 300); o.glow:SetPoint("TOP", 0, 80); o.glow:SetVertexColor(1, 0.8, 0.3, 0.6)
  o.logo = o:CreateTexture(nil, "ARTWORK"); o.logo:SetTexture(RG.LOGO_LARGE or RG.LOGO); o.logo:SetSize(70, 70); o.logo:SetPoint("TOP", 0, -18)
  o.title = U.fs(o, "title", 38); o.title:SetPoint("TOP", 0, -98)
  o.rank = U.fs(o, "head", 15); o.rank:SetPoint("TOP", 0, -144); o.rank:SetWidth(440)
  o.body = U.fs(o, "body", 14); o.body:SetPoint("TOP", 0, -196); o.body:SetWidth(420); o.body:SetTextColor(0.9, 0.85, 0.72)
  o.streak = U.fs(o, "head", 13); o.streak:SetPoint("BOTTOM", 0, 76); o.streak:SetTextColor(1, 0.83, 0.42)
  local again = U.gbtn(o, "Another duel", 160, 34, function() o:Hide(); RG.BattleMenu() end, true); again:SetPoint("BOTTOMLEFT", 40, 26)
  local done = U.gbtn(o, "Close", 130, 34, function() o:Hide(); win:Hide() end); done:SetPoint("BOTTOMRIGHT", -40, 26)
  tick(function(dt)
    if o:IsShown() then
      o.t = (o.t or 0) + dt
      o.glow:SetAlpha(0.55 + 0.35 * math.sin(o.t * 2.6))
      local k = math.min(1, o.t * 4); o:SetAlpha(k)
      if o.logo.SetRotation then o.logo:SetRotation(0) end
    else o.t = 0 end
  end)
  -- the VS splash that opens a duel
  local vs = CreateFrame("Frame", nil, win); vs:SetAllPoints(win); vs:SetFrameLevel(U.lv(win) + 70); vs:EnableMouse(true); vs:Hide()
  win.vs = vs
  vs.dim = vs:CreateTexture(nil, "BACKGROUND"); vs.dim:SetColorTexture(0.02, 0.01, 0.06, 0.86); vs.dim:SetAllPoints(vs)
  local function side(tag)
    local g = {}
    g.glow = vs:CreateTexture(nil, "ARTWORK", nil, 1); g.glow:SetTexture(U.MEDIA .. "Glow"); g.glow:SetBlendMode("ADD"); g.glow:SetSize(320, 320)
    g.icon = vs:CreateTexture(nil, "ARTWORK", nil, 2); g.icon:SetSize(130, 130); g.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    g.ring = vs:CreateTexture(nil, "ARTWORK", nil, 3); g.ring:SetTexture(U.MEDIA .. "Tile"); g.ring:SetSize(158, 158)
    g.name = U.fs(vs, "title", 24, "OVERLAY", "OUTLINE")
    g.sub = U.fs(vs, "head", 14, "OVERLAY", "OUTLINE")
    g.back = vs:CreateTexture(nil, "ARTWORK", nil, 2); g.back:SetSize(44, 62); g.back:SetTexCoord(0, 1, 0, 358 / 512)
    return g
  end
  vs.a, vs.b = side("a"), side("b")
  vs.logo = vs:CreateTexture(nil, "ARTWORK", nil, 4); vs.logo:SetTexture(RG.LOGO_LARGE or RG.LOGO); vs.logo:SetSize(90, 90)
  vs.vs = U.fs(vs, "title", 72, "OVERLAY", "OUTLINE"); vs.vs:SetTextColor(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3])
  vs.tag = U.fs(vs, "head", 15, "OVERLAY", "OUTLINE"); vs.tag:SetTextColor(0.948, 0.847, 0.643)
  vs:SetScript("OnMouseUp", function() vs.t = 9 end)
  local function put(g, x, y)
    g.glow:ClearAllPoints(); g.glow:SetPoint("CENTER", win, "BOTTOMLEFT", x, y)
    g.icon:ClearAllPoints(); g.icon:SetPoint("CENTER", win, "BOTTOMLEFT", x, y)
    g.ring:ClearAllPoints(); g.ring:SetPoint("CENTER", win, "BOTTOMLEFT", x, y)
    g.name:ClearAllPoints(); g.name:SetPoint("CENTER", win, "BOTTOMLEFT", x, y - 112)
    g.sub:ClearAllPoints(); g.sub:SetPoint("CENTER", win, "BOTTOMLEFT", x, y - 140)
    g.back:ClearAllPoints(); g.back:SetPoint("CENTER", win, "BOTTOMLEFT", x, y - 190)
  end
  -- the opening-hand panel, its prompt and its button sit out the VS splash: they used to show through the
  -- dimmed splash and print on top of the logo and the "VS the computer" line
  local function mullAlpha(k)
    for _, f in ipairs({ win.mullPanel, win.mullBtn }) do if f and f.SetAlpha then f:SetAlpha(k) end end
    -- (the opening hand's cards too: they showed through the splash, under the logo)
    if S.mode == "mull" and ui.hand then for i = 1, 10 do local w = ui.hand[i]; if w and w.SetAlpha then w:SetAlpha(k) end end end
  end
  tick(function(dt)
    if not vs:IsShown() then if win.mullPanel and win.mullPanel:GetAlpha() < 1 then mullAlpha(1) end return end
    vs.t = (vs.t or 0) + dt
    local t = vs.t
    local e = math.min(1, t / 0.55); e = 1 - (1 - e) * (1 - e) * (1 - e)    -- ease out
    put(vs.a, 300 - 520 * (1 - e), 380); put(vs.b, 900 + 520 * (1 - e), 380)
    local k = math.max(0, math.min(1, (t - 0.35) / 0.3))
    vs.vs:ClearAllPoints(); vs.vs:SetPoint("CENTER", win, "BOTTOMLEFT", 600, 395 + (1 - k) * 40); vs.vs:SetAlpha(k)
    vs.logo:ClearAllPoints(); vs.logo:SetPoint("CENTER", win, "BOTTOMLEFT", 600, 480 + (1 - k) * 30); vs.logo:SetAlpha(k)
    vs.tag:ClearAllPoints(); vs.tag:SetPoint("CENTER", win, "BOTTOMLEFT", 600, 330); vs.tag:SetAlpha(k)
    local pulse = 0.5 + 0.2 * math.sin(t * 5)
    vs.a.glow:SetAlpha(pulse * e); vs.b.glow:SetAlpha(pulse * e)
    local fade = t > 2.2 and math.max(0, 1 - (t - 2.2) / 0.5) or 1
    vs:SetAlpha(fade)
    mullAlpha(1 - fade)
    if t > 2.7 then vs:Hide(); vs:SetAlpha(1); mullAlpha(1) end
  end)
  function ui.showVS()
    local me, foe = game.p[ME], game.p[3 - ME]
    local function dress(g, P, mine)
      local cc = CLASS_COL and CLASS_COL[P.class] or { 1, 1, 1 }
      g.icon:SetTexture(CLS_ICON(P.class)); g.ring:SetVertexColor(cc[1], cc[2], cc[3], 1); g.glow:SetVertexColor(cc[1], cc[2], cc[3], 0.6)
      g.name:SetText(P.name or "?"); g.name:SetTextColor(cc[1], cc[2], cc[3]); g.sub:SetText(B.HERO[P.class].title .. (mine and (S.myRankLabel and ("  -  " .. S.myRankLabel) or "") or (S.foeRankLabel and ("  -  " .. S.foeRankLabel) or "")))
      g.back:SetTexture(U.MEDIA .. RG.CardBackName())
    end
    local a0 = store()
    S.myRankLabel = a0 and RG.Rank and RG.Rank.info(RG.Rank.rating(a0)).label
    S.foeRankLabel = S.pvp and S.foeRating and RG.Rank.info(S.foeRating).label or (not S.pvp and RG.Rank.info(RG.Rank.AI[S.level] or 1000).label)
    dress(vs.a, me, true); dress(vs.b, foe, false)
    vs.tag:SetText(S.pvp and "FRIENDLY DUEL" or ("VS THE COMPUTER  -  " .. string.upper(LEVELS[S.level] or "")))
    vs.t = 0; vs:SetAlpha(1); mullAlpha(0); vs:Show()
  end
end

refresh = function()
  if not (win and game and S.mode ~= "menu" and S.mode ~= "deck") then return end
  local me, foe = game.p[ME], game.p[3 - ME]
  local tg = S.targeting
  local mine = myTurn()
  ui.pos = { ["h1"] = ui.pos.h1, ["h2"] = ui.pos.h2, power1 = ui.pos.power1 }
  -- minions
  for s = 1, 2 do
    local P = game.p[E(s)]
    local n = #P.board
    for i = 1, 7 do
      local w, m = ui.mins[s][i], P.board[i]
      if m then
        local wasShown = rawget(w, "gx") ~= nil
        paintMinion(w, m, s)
        local x, y = boardPos(s, i, n)
        if wasShown then place(w, x, y) else
          place(w, x, y, x, y + (s == 1 and 46 or -46)); pt(w, w.gx, w.gy)   -- a new minion drops in
          w.flash = 0.45
        end
        ui.widgetOf[m.uid] = w
        ui.pos[m.uid] = { x, y + 8 }
        local col
        if tg then if tg.valid[m.uid] then col = s == 1 and GREEN or RED end
        elseif s == 1 and mine and S.mode == "play" and B.canAttack(game, ME, m) then col = GREEN end
        if col then w.glow:SetVertexColor(col[1], col[2], col[3], col[4]); w.glow:Show() else w.glow:Hide() end
        w.pulse = (col == GREEN and not tg and s == 1) or nil
      else w:Hide(); unplace(w); w.pulse = nil end
    end
  end
  -- heroes
  for s = 1, 2 do
    local P, h = game.p[E(s)], ui.hero[s]
    h.icon:SetTexture(CLS_ICON(P.class))
    h.hpT:SetText(P.hp); h.hpT:SetTextColor(1, P.hp < P.maxhp and 0.5 or 1, P.hp < P.maxhp and 0.5 or 1)
    local atk = B.heroAtk(P)
    Sh(h.atkB, atk > 0); Sh(h.atkT, atk > 0); h.atkT:SetText(atk)
    h.arm:SetText(P.armor > 0 and ("|TInterface\\Icons\\INV_Shield_06:15:15:0:0:64:64:5:59:5:59|t " .. P.armor) or "")
    h.name:SetText(P.name)
    Sh(h.ice, P.frozen)
    local col
    if tg then if tg.valid["h" .. E(s)] then col = s == 1 and GREEN or RED end
    elseif s == 1 and mine and S.mode == "play" and B.canAttack(game, ME, P) then col = GREEN end
    if col then h.glow:SetVertexColor(col[1], col[2], col[3], col[4]); h.glow:Show() else h.glow:Hide() end
    h.pulse = (col == GREEN and not tg and s == 1) or nil
    do   -- the frame takes the colour of the hero's class
      local cc = CLASS_COL[P.class]
      if cc then h.tile:SetVertexColor(cc[1], cc[2], cc[3], 1) end
    end
    -- power and weapon
    local pw, hp = ui.power[s], B.HERO[P.class]
    pw.icon:SetTexture("Interface\\Icons\\" .. (POWER_ICON[P.class] or "INV_Misc_QuestionMark"))
    pw.costT:SetText(hp.cost)
    pw.icon:SetDesaturated(P.hpUsed and true or false)
    pw.tile:SetVertexColor(P.hpUsed and 0.5 or 1, P.hpUsed and 0.5 or 0.85, P.hpUsed and 0.55 or 0.5, 1)
    Sh(pw.glow, s == 1 and mine and S.mode == "play" and B.canHeroPower(game, ME))
    pt(pw, POWER_POS[s][1], POWER_POS[s][2])
    local wp = ui.weapon[s]
    if P.weapon then
      wp:Show(); wp.icon:SetTexture("Interface\\Icons\\INV_Sword_04"); wp.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
      local wc = P.weapon.key and cardObj(P.weapon.key)   -- (the weapon itself)
      if wc and wc.kind == 1 and U.portrait then
        local pk, file, l, r, t, b = U.portrait(wc)
        if file then wp.icon:SetTexture(file); if pk == "tex" then wp.icon:SetTexCoord(l, r, t, b) end end
      end
      wp.t1:SetText(P.weapon.atk); wp.t2:SetText(P.weapon.dur)
      wp.tile:SetVertexColor(1, 0.85, 0.5, 1)
    else wp:Hide() end
    -- mana
    for i = 1, 10 do
      local c = ui.crystals[s][i]
      local lit = i <= P.mana
      if lit and rawget(c, "wasLit") == false and ui.manaSeen then c.pop = 0.45 end     -- a crystal that fills up pops
      c.wasLit = lit
      c:Show(); c:SetTexture(U.MEDIA .. (lit and "Crystal" or "CrystalDim")); c:SetAlpha(i <= P.maxMana and 1 or 0.4)
      local locked = (P.ol or 0) > 0 and game.cur == P.side and i > P.maxMana - P.ol and i <= P.maxMana
      if c.SetVertexColor then if locked then c:SetVertexColor(1, 0.4, 0.35) else c:SetVertexColor(1, 1, 1) end end
    end
    ui.manaSeen = true
    ui.mana[s]:SetText(P.mana .. " / " .. P.maxMana .. (((P.olNext or 0) > 0) and ("  |cffff7766(" .. P.olNext .. " locked next turn)|r") or (((P.ol or 0) > 0 and game.cur == P.side) and ("  |cffff7766(" .. P.ol .. " locked)|r") or "")))
    local low = #P.deck <= 3
    ui.deckT[s]:SetText("|cffc9b48aDeck|r " .. (low and "|cffff6a5a" or "|cffffffff") .. #P.deck .. (low and " !" or "") .. "|r     |cffc9b48aHand|r |cffffffff" .. #P.hand .. "|r")
  end
  -- opponent hand
  local nb = #foe.hand
  for i = 1, 10 do
    local b = ui.back[i]
    if i <= nb then
      b:ClearAllPoints(); b:SetPoint("CENTER", win, "BOTTOMLEFT", 600 + (i - (nb + 1) / 2) * 24, 684); b:SetTexture(U.MEDIA .. RG.CardBackName()); b:Show()
    else b:Hide() end
  end
  -- my hand
  local n = #me.hand
  local mull = S.mode == "mull"
  -- (the hand fans across at most 620: a full hand of 10 at 700 ran past the board onto the mana and deck panel)
  local step = n > 1 and math.min(mull and 130 or 106, 620 / (n - 1)) or 0
  for i = 1, 10 do
    local w, key = ui.hand[i], me.hand[i]
    if key then
      local x = 600 - (n - 1) * step / 2 + (i - 1) * step
      local y = (w.hov and not mull) and 86 or 78
      if mull then y = 399 end
      local fresh = rawget(w, "gx") == nil
      if fresh and not mull then place(w, x, y, DECK_POS[1][1], DECK_POS[1][2]); pt(w, w.gx, w.gy) else place(w, x, y) end
      if fresh and mull then w.gx, w.gy = x, y; pt(w, x, y) end
      w:SetFrameLevel(U.lv(win.board) + 10 + i * 6 + (w.hov and 80 or 0))
      w.hslot = i
      paintCard(w, key, 1)
      local can = mine and S.mode == "play" and not tg and B.canPlay(game, ME, i)
      Sh(w.playGlow, can)
      Sh(w.xMark, mull and S.mull[i])
      -- cards you can't afford this turn look dimmer, with a red cost
      local dim = mine and S.mode == "play" and not tg and not can
      w:SetAlpha(mull and S.mull[i] and 0.6 or (dim and 0.8 or 1))
      if w.costT then w.costT:SetTextColor(dim and 1 or 1, dim and 0.4 or 1, dim and 0.4 or 1) end
      -- a discount (the next card costs less): show what it costs now, in green
      if w.costT and mine and B.costOf and (game.p[ME].discount or 0) > 0 then
        local dd = B.defs[key]
        local now = B.costOf(game, ME, key)
        if dd and now < dd.cost then w.costT:SetText(now); if not dim then w.costT:SetTextColor(0.4, 1, 0.4) end end
      end
    else w:Hide(); unplace(w) end
  end
  -- buttons
  win.endBtn:SetEnabled(mine and S.mode == "play")
  Sh(win.endBtn, S.mode ~= "mull")
  Sh(win.mullPanel, S.mode == "mull"); Sh(win.mullTitle, S.mode == "mull")
  local idle = mine and S.mode == "play" and #B.actions(game, ME) == 0
  if win.discPanel then
    local pd = game.pend
    local on = pd and pd.side == ME and S.mode == "play" and not game.over
    if on then
      for i = 1, 3 do local w, k = win.discCards[i], pd.opts[i]; if k then paintCard(w, k, 1); w:Show() else w:Hide() end end
      win.discPanel:Show()
    else win.discPanel:Hide() end
  end
  win.endBtn:SetActive(idle and true or false)
  if win.emoteBtn then
    local on = S.pvp and not game.over and true or false
    Sh(win.emoteBtn, on); if not on then win.emoteMenu:Hide() end
  end
  win.turnT:SetText(game.over and "" or (S.mode == "mull" and "" or (game.cur == ME and "YOUR TURN" or (S.pvp and (string.upper(S.foeName or "") .. "'S TURN") or "OPPONENT'S TURN"))))
  if win.turnT.SetTextColor then if game.cur == ME or S.mode == "mull" then win.turnT:SetTextColor(0.96, 0.84, 0.5) else win.turnT:SetTextColor(0.82, 0.66, 0.98) end end
end

-- ---------------------------------------------------------------------------
-- Starting a duel
-- ---------------------------------------------------------------------------
local aiPools = {}
local function aiPool()
  if not aiPools.keys then
    aiPools.keys = {}
    for _, c in ipairs(U.CARDS) do
      if c.kind ~= 4 then local k = c.key or c.name; if not B.defs[k] then B.derive(c) end; aiPools.keys[#aiPools.keys + 1] = k end
    end
    for _, k in ipairs(B.BASIC) do aiPools.keys[#aiPools.keys + 1] = k end
  end
  return aiPools.keys
end

local function show(which)
  S.mode = which == "board" and S.mode or which
  Sh(win.menu, which == "menu"); Sh(win.deck, which == "deck"); Sh(win.board, which == "board")
  Sh(win.bg, false); Sh(win.scnF, false); Sh(win.tableF, which == "board"); Sh(win.night, which ~= "board")
  win.title:SetText(which == "menu" and "" or which == "deck" and "DECK BUILDER" or "WAYPATH ARENA")
  if win.logo then Sh(win.logo, which ~= "menu") end
  if which ~= "board" then for _, d in ipairs(ui.dots) do d:Hide() end end
end

local function beginGame(g)
  game = g
  S.gid = (S.gid or 0) + 1
  S.mode, S.mull, S.targeting, S.finished, S.busy, S.aiN, S.mullSent = "mull", {}, false, false, false, 0, false
  win.over:Hide(); logLines = {}; win.log:SetText("")
  for _, w in ipairs(ui.hand) do w.pkey = false; w.hov = false; unplace(w) end
  for s2 = 1, 2 do for _, w in ipairs(ui.mins[s2]) do unplace(w) end end
  ui.pos = { power1 = ui.pos.power1 }; ui.bindHeroes()
  show("board"); S.mode = "mull"
  do   -- the backdrop takes the colour of your class and a landmark chosen by the pairing
    local c = CLASS_COL[g.p[ME].class] or { 0.6, 0.5, 0.9 }
    U.setScene(win.scn, { name = "arena:" .. g.p[ME].class .. ":" .. g.p[3 - ME].class, kind = 3, id = 1, hue = hueOf(c), val = 0.5 }, false)
  end
  win.pv:Hide()
  do local a = store(); win.warnBtn:SetText("Reminder: " .. WARN_MODES[warnMode()]); win.sndBtn:SetText(a and a.mute and "Sound: Off" or "Sound: On") end
  win.mullBtn:Show(); win.mullBtn:SetEnabled(true); win.mullBtn:SetText("Keep these cards")
  say("", 0)
  refresh()
  if ui.showVS then ui.showVS() end
  logLine("|cfff5d273" .. (game.first == ME and "You go first." or ((S.pvp and (S.foeName or "Your friend") or "The foe") .. " goes first. You get the Lucky Coin and 5 Armor.")) .. "|r")
end

local function startMatch()
  local a = store(); if not a then return end
  local dk = deckOf(a, a.deckSel or 1)
  cleanDeck(a, dk)
  if deckSize(dk) ~= B.DECK then say("Your deck needs exactly " .. B.DECK .. " cards.", 3) return end
  for _, k in ipairs(expand(dk)) do if not B.defs[k] then return end end
  local cls = a.heroClass or select(2, UnitClass("player")) or "WARRIOR"
  do   -- class cards of another hero can't come along
    local off, which = 0, nil
    for k, v in pairs(dk.cards) do local d = B.defs[k]; if not B.classOK(d, cls) then off = off + v; which = d.hclass end end
    if off > 0 then say(off .. " card" .. (off == 1 and " is" or "s are") .. " for " .. (CLASS_NAME[which] or "another class") .. " only. Pick that hero or take them out of the deck.", 5) return end
  end
  local cap = ({ 3, 4, 5 })[S.level]
  local aiCls = B.CLASSES[math.random(#B.CLASSES)]
  local aiDeck = B.randomDeck(aiPool(), cap, math.random, nil, nil, aiCls)
  ME, S.pvp, S.foeName, S.endReason, S.foeRating = 1, false, nil, nil, nil
  beginGame(B.new({ decks = { expand(dk), aiDeck }, classes = { cls, aiCls }, names = { (UnitName and UnitName("player")) or "You", B.OPPONENTS[aiCls] }, seed = math.random(1, 2000000000) }))
end

function RG.BattleMulligan()
  if not game or S.mode ~= "mull" then return end
  if S.pvp then
    if S.mullSent then return end
    S.mullSent = true
    local set = {}
    for i, v in pairs(S.mull) do if v then set[i] = true end end
    win.mullBtn:SetEnabled(false); win.mullBtn:SetText("Waiting for " .. (S.foeName or "your friend") .. "...")
    if RG.Duel then RG.Duel.mulligan(ME, set) end
    return
  end
  B.mulligan(game, 1, S.mull)
  local set = {}
  for i, k in ipairs(game.p[2].hand) do local d = B.defs[k]; if d and d.cost >= 4 and k ~= "coin" then set[i] = true end end
  B.mulligan(game, 2, set)
  S.mode = "play"; S.mull = {}
  win.mullBtn:Hide(); say("", 0)
  afterAction()
  if not game.over and game.cur == 2 then startAI() end
end

-- ---------------------------------------------------------------------------
-- Menu
-- ---------------------------------------------------------------------------
local menu = { cls = {}, slots = {}, lvl = {} }
local function myClass(a)
  local _, c
  if UnitClass then _, c = UnitClass("player") end
  return a.heroClass or c or "WARRIOR"
end
local LEVEL_ICON = { "Spell_Nature_Polymorph", "Spell_Frost_FrostBolt02", "Spell_Arcane_StarFire" }
local LEVEL_BLURB = { "Plays loosely with a plain deck.", "Plays sensibly.", "Plays carefully, bosses included." }
local function deckCurve(dk)
  local c = { 0, 0, 0, 0, 0, 0, 0 }
  for k, v in pairs(dk.cards) do
    local d = B.defs[k]
    if d then local i = math.min(7, (d.cost or 0) + 1); c[i] = c[i] + v end
  end
  return c
end
local function refreshMenu()
  local a = store(); if not a then return end
  local dk = deckOf(a, a.deckSel or 1)
  cleanDeck(a, dk)
  local cls = myClass(a)
  for c, b in pairs(menu.cls) do b:SetSel(c == cls) end
  local h = B.HERO[cls]; local cc = CLASS_COL[cls] or { 1, 1, 1 }
  menu.show.icon:SetTexture(CLS_ICON(cls)); menu.show.pIcon:SetTexture("Interface\\Icons\\" .. (POWER_ICON[cls] or "INV_Misc_QuestionMark"))
  menu.show.name:SetText(h.title); menu.show.name:SetTextColor(cc[1], cc[2], cc[3])
  menu.show.pName:SetText(h.power .. "  |cff8fb8ff(" .. h.cost .. " mana)|r"); menu.show.pText:SetText(h.text)
  menu.show.ring:SetVertexColor(cc[1], cc[2], cc[3], 1); menu.show.glow:SetVertexColor(cc[1], cc[2], cc[3], 0.55)
  local bk = U.MEDIA .. RG.CardBackName()
  for i, b in ipairs(menu.slots) do
    local d2 = deckOf(a, i); local n = deckSize(d2)
    b:SetSel(i == (a.deckSel or 1))
    b.name:SetText("Deck " .. i)
    b.count:SetText(n == B.DECK and "|cff9fe39aReady|r  " .. n .. " / " .. B.DECK or ("|cffe39a9a" .. n .. " / " .. B.DECK .. "|r"))
    b.back:SetTexture(bk)
    local cv = deckCurve(d2); local mx = 1
    for _, v in ipairs(cv) do mx = math.max(mx, v) end
    for j, bar in ipairs(b.bars) do bar:SetHeight(math.max(2, 30 * cv[j] / mx)); bar:SetVertexColor(0.95, 0.78, 0.35, n > 0 and 0.9 or 0.25) end
  end
  for i, b in ipairs(menu.lvl) do b:SetSel(i == S.level) end
  for i, b in ipairs(menu.backs or {}) do
    local on = i == (a.cardBack or 1)
    if on then b:SetBackdropBorderColor(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3], 1) else b:SetBackdropBorderColor(0.3, 0.27, 0.22, 0.9) end
    local open = backOpen(a, i)
    b.tex:SetDesaturated(not open); b.tex:SetAlpha(open and 1 or 0.4)
  end
  local n = deckSize(dk)
  menu.deckInfo:SetText(n == B.DECK and "|cff9fe39aDeck ready|r" or ("|cffe39a9a" .. n .. " / " .. B.DECK .. " cards|r"))
  -- (an empty deck: the big button builds one from your cards and starts, so a first match is one click away; a deck
  -- you've started stays yours to finish)
  menu.play:SetEnabled(n == B.DECK or n == 0)
  if menu.pvp then menu.pvp:SetEnabled(n == B.DECK) end
  menu.play:SetText(n == B.DECK and "Enter the Arena" or (n == 0 and "Build me a deck and play" or "Finish your deck first"))
  menu.lvlInfo:SetText("|cffa89bc9Win|r |cfff5d273" .. REWARD[S.level] .. " coins|r  |cffa89bc9" .. LEVEL_BLURB[S.level] .. "|r")
  local R = RG.Rank
  if R then
    local inf = R.info(R.rating(a))
    local c = inf.color
    menu.rankName:SetText(inf.label); menu.rankName:SetTextColor(c[1], c[2], c[3])
    menu.rankBar:SetVertexColor(c[1], c[2], c[3], 1)
    menu.rankBar:SetWidth(inf.top and 242 or math.max(2, 242 * inf.rr / 100))
    if inf.top then menu.rankPts:SetText(inf.rr .. " RR above the summit") else menu.rankPts:SetText(inf.rr .. " / 100 RR   |cffa89bc9" .. inf.toNext .. " to promotion|r") end
    local g = a.rGames or 0
    menu.rankSub:SetText(g < R.PLACEMENT and ("Placement " .. g .. "/" .. R.PLACEMENT) or ("Peak " .. R.info(a.rPeak or R.rating(a)).label .. "  ·  " .. (R.seasonName and R.seasonName() or "")))
  end
  menu.rec:SetText("|cfff5d273" .. (a.bWins or 0) .. "|r won   |cffe39a9a" .. (a.bLoss or 0) .. "|r lost")
  menu.rec2:SetText("|cfff5d273" .. (a.pvpWins or 0) .. "|r won   |cffe39a9a" .. (a.pvpLoss or 0) .. "|r lost")
  menu.rec3:SetText(((a.bStreak or 0) > 1) and ("|cffffd36bWin streak: " .. a.bStreak .. "|r") or "|cffa89bc9Your first win each day pays +8 coins|r")
end
local deckRefresh = function() end

local function pbox(parent, w, h)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(w, h)
  b:SetBackdrop({ bgFile = U.WHITE, edgeFile = U.WHITE, edgeSize = 1 })
  b.glow = b:CreateTexture(nil, "BACKGROUND", nil, 1); b.glow:SetTexture(U.MEDIA .. "Glow"); b.glow:SetBlendMode("ADD"); b.glow:SetPoint("TOPLEFT", -14, 14); b.glow:SetPoint("BOTTOMRIGHT", 14, -14); b.glow:SetVertexColor(0.95, 0.78, 0.35, 0); b.glow:SetAlpha(0)
  function b:Paint()
    if self.sel then self:SetBackdropColor(0.2, 0.15, 0.08, 0.98); self:SetBackdropBorderColor(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3], 1); self.glow:SetAlpha(0.35)
    elseif self.hov then self:SetBackdropColor(0.183, 0.163, 0.124, 0.98); self:SetBackdropBorderColor(0.85, 0.72, 0.42, 1); self.glow:SetAlpha(0.18)
    else self:SetBackdropColor(0.108, 0.097, 0.073, 0.95); self:SetBackdropBorderColor(0.4, 0.34, 0.24, 0.9); self.glow:SetAlpha(0) end
  end
  function b:SetSel(on) self.sel = on and true or false; self:Paint() end
  b:HookScript("OnEnter", function(self) self.hov = true; self:Paint() end)
  b:HookScript("OnLeave", function(self) self.hov = false; self:Paint() end)
  b:Paint()
  return b
end

local function buildMenu()
  local p = CreateFrame("Frame", nil, win.menu, "BackdropTemplate")
  p:SetSize(1060, 640); p:SetPoint("CENTER", win, "CENTER", 0, -14)   -- (on the window itself: no second frame inside it)
  local function label(txt, x, y) local f = U.fs(p, "head", 12); f:SetPoint("TOPLEFT", x, y); f:SetTextColor(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3]); f:SetText(txt); return f end
  local t = U.fs(p, "title", 30); t:SetPoint("TOP", 0, -22); t:SetTextColor(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3]); t:SetText("WAYPATH ARENA")
  local lg = p:CreateTexture(nil, "ARTWORK"); lg:SetTexture(RG.LOGO_LARGE or RG.LOGO); lg:SetSize(56, 56); lg:SetPoint("TOPLEFT", 24, -14)
  local lg2 = p:CreateTexture(nil, "ARTWORK"); lg2:SetTexture(RG.LOGO_LARGE or RG.LOGO); lg2:SetSize(56, 56); lg2:SetPoint("TOPRIGHT", -24, -14)
  local sub = U.fs(p, "body", 13); sub:SetPoint("TOP", 0, -62); sub:SetTextColor(0.918, 0.82, 0.623); sub:SetText("Duel with the cards you have found. Every card plays as a minion, a spell or a weapon.")

  -- heroes: portrait buttons in class colours
  label("CHOOSE YOUR HERO", 24, -96)
  for i, c in ipairs(B.CLASSES) do
    local b = pbox(p, 72, 92)
    b:SetPoint("TOPLEFT", 24 + (i - 1) * 76, -118)
    local cc = CLASS_COL[c]
    b.ico = b:CreateTexture(nil, "ARTWORK"); b.ico:SetTexture(CLS_ICON(c)); b.ico:SetSize(46, 46); b.ico:SetPoint("TOP", 0, -8); b.ico:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.ringT = b:CreateTexture(nil, "OVERLAY"); b.ringT:SetTexture(U.MEDIA .. "Tile"); b.ringT:SetSize(56, 56); b.ringT:SetPoint("CENTER", b.ico); b.ringT:SetVertexColor(cc[1], cc[2], cc[3], 0.9)
    b.nm = U.fs(b, "head", 11); b.nm:SetPoint("BOTTOM", 0, 10); b.nm:SetText(B.HERO[c].title); b.nm:SetTextColor(cc[1], cc[2], cc[3])
    b:SetScript("OnClick", function() local a = store(); a.heroClass = c; refreshMenu() end)
    menu.cls[c] = b
  end
  -- showcase of the chosen hero
  local sc = CreateFrame("Frame", nil, p, "BackdropTemplate")
  sc:SetSize(270, 226); sc:SetPoint("TOPLEFT", 766, -100)
  sc:SetBackdrop({ bgFile = U.WHITE, edgeFile = U.WHITE, edgeSize = 1 }); sc:SetBackdropColor(0.09, 0.08, 0.061, 0.95); sc:SetBackdropBorderColor(0.6, 0.5, 0.28, 0.9)
  menu.show = {}
  local S2 = menu.show
  S2.glow = sc:CreateTexture(nil, "BACKGROUND", nil, 1); S2.glow:SetTexture(U.MEDIA .. "Glow"); S2.glow:SetBlendMode("ADD"); S2.glow:SetSize(220, 220); S2.glow:SetPoint("TOP", 0, 20)
  S2.icon = sc:CreateTexture(nil, "ARTWORK"); S2.icon:SetSize(84, 84); S2.icon:SetPoint("TOP", 0, -18); S2.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  S2.ring = sc:CreateTexture(nil, "OVERLAY"); S2.ring:SetTexture(U.MEDIA .. "Tile"); S2.ring:SetSize(104, 104); S2.ring:SetPoint("CENTER", S2.icon)
  S2.name = U.fs(sc, "title", 20); S2.name:SetPoint("TOP", 0, -112)
  S2.pIcon = sc:CreateTexture(nil, "ARTWORK"); S2.pIcon:SetSize(30, 30); S2.pIcon:SetPoint("TOPLEFT", 16, -146); S2.pIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  S2.pName = U.fs(sc, "head", 12); S2.pName:SetPoint("TOPLEFT", 54, -146); S2.pName:SetTextColor(0.96, 0.84, 0.5)
  S2.pText = U.fs(sc, "body", 12); S2.pText:SetPoint("TOPLEFT", 54, -164); S2.pText:SetWidth(204); S2.pText:SetJustifyH("LEFT"); S2.pText:SetTextColor(0.85, 0.8, 0.7)

  -- decks
  label("YOUR DECK", 24, -238)
  for i = 1, 3 do
    local b = pbox(p, 200, 84)
    b:SetPoint("TOPLEFT", 24 + (i - 1) * 208, -260)
    b.back = b:CreateTexture(nil, "ARTWORK"); b.back:SetSize(42, 59); b.back:SetPoint("LEFT", 10, 0); b.back:SetTexCoord(0, 1, 0, 358 / 512)
    b.name = U.fs(b, "head", 14); b.name:SetPoint("TOPLEFT", 62, -12); b.name:SetTextColor(0.96, 0.9, 0.7)
    b.count = U.fs(b, "body", 12); b.count:SetPoint("TOPLEFT", 62, -32)
    b.bars = {}
    for j = 1, 7 do
      local bar = b:CreateTexture(nil, "ARTWORK"); bar:SetTexture(U.WHITE); bar:SetWidth(8); bar:SetHeight(2)
      bar:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 62 + (j - 1) * 18, 10); b.bars[j] = bar
    end
    b:SetScript("OnClick", function() local a = store(); a.deckSel = i; refreshMenu() end)
    menu.slots[i] = b
  end
  local edit = U.gbtn(p, "Edit deck", 118, 36, function() RG.BattleDeck() end); edit:SetPoint("TOPLEFT", 642, -262)
  local auto = U.gbtn(p, "Auto-fill", 118, 36, function() local a = store(); fillDeck(a, deckOf(a, a.deckSel or 1)); refreshMenu() end); auto:SetPoint("TOPLEFT", 642, -304)
  menu.deckInfo = U.fs(p, "head", 12); menu.deckInfo:SetPoint("TOPLEFT", 120, -238)

  -- opponents
  label("OPPONENT", 24, -362)
  for i = 1, 3 do
    local b = pbox(p, 200, 84)
    b:SetPoint("TOPLEFT", 24 + (i - 1) * 208, -384)
    b.ico = b:CreateTexture(nil, "ARTWORK"); b.ico:SetTexture("Interface\\Icons\\" .. LEVEL_ICON[i]); b.ico:SetSize(48, 48); b.ico:SetPoint("LEFT", 12, 0); b.ico:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.ringT = b:CreateTexture(nil, "OVERLAY"); b.ringT:SetTexture(U.MEDIA .. "Tile"); b.ringT:SetSize(58, 58); b.ringT:SetPoint("CENTER", b.ico)
    b.nm = U.fs(b, "head", 14); b.nm:SetPoint("TOPLEFT", 74, -14); b.nm:SetText(LEVELS[i]); b.nm:SetTextColor(0.96, 0.9, 0.7)
    for k = 1, 3 do   -- difficulty pips
      local pip = b:CreateTexture(nil, "ARTWORK"); pip:SetTexture(U.MEDIA .. "Crystal"); pip:SetSize(16, 16); pip:SetPoint("TOPLEFT", 74 + (k - 1) * 18, -38)
      if k > i then pip:SetVertexColor(0.373, 0.333, 0.253, 0.5) end
    end
    b.chip = U.fs(b, "head", 12); b.chip:SetPoint("BOTTOMLEFT", 74, 10); b.chip:SetTextColor(0.96, 0.84, 0.5); b.chip:SetText("+" .. REWARD[i] .. " coins")
    b:SetScript("OnClick", function() S.level = i; local a = store(); a.level = i; refreshMenu() end)
    menu.lvl[i] = b
  end
  menu.lvlInfo = U.fs(p, "body", 12); menu.lvlInfo:SetPoint("TOPLEFT", 120, -362); menu.lvlInfo:SetJustifyH("LEFT")

  -- play
  menu.play = U.gbtn(p, "Enter the Arena", 400, 58, function()
    local a = store()
    if a and deckSize(deckOf(a, a.deckSel or 1)) == 0 then fillDeck(a, deckOf(a, a.deckSel or 1)); refreshMenu() end
    startMatch()
  end, true); menu.play:SetPoint("TOPLEFT", 24, -494)
  menu.play:SetActive(true)
  menu.pvp = U.gbtn(p, "Challenge target", 136, 40, function()
    if not RG.DuelTarget then return end
    local ok, err, who = RG.DuelTarget()   -- (asks for your hero first, then sends)
    menu.msg:SetText(ok and ("Choose your hero to challenge " .. who .. ".") or (err or ""))
  end)
  menu.pvp:SetPoint("TOPLEFT", 440, -503)
  menu.pvp:SetScript("OnEnter", function(self) self:Paint(true); GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText("Friendly duel with another Waypath+ player"); GameTooltip:AddLine("Target them first (or type /wp duel Name). You both play your selected Arena deck. No coins change hands.", 1, 1, 1, true); GameTooltip:Show() end)
  menu.pvp:SetScript("OnLeave", function(self) self:Paint(false); GameTooltip:Hide() end)
  menu.party = U.gbtn(p, "Duel your party", 136, 40, function() RG.ArenaPartyPanel() end)
  menu.party:SetPoint("TOPLEFT", 584, -503)
  menu.party:SetScript("OnEnter", function(self) self:Paint(true); GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText("Invite a party member"); GameTooltip:AddLine("Shows everyone in your group, who has Waypath+, and lets you send a duel invite with one click.", 1, 1, 1, true); GameTooltip:Show() end)
  menu.party:SetScript("OnLeave", function(self) self:Paint(false); GameTooltip:Hide() end)
  menu.match = U.gbtn(p, "Find a match", 150, 40, function()
    if not RG.MatchToggle then return end
    if RG.Match and RG.Match.searching then RG.MatchToggle(); menu.msg:SetText(""); if RG.MatchChanged then RG.MatchChanged() end return end
    -- pick the hero first: the match itself starts on its own once someone is found
    RG.ArenaPickHero("FIND A MATCH", "Pick the hero you'll play. The duel starts by itself as soon as another Waypath+ player is found.", "Search", function()
      local ok = RG.MatchToggle()
      menu.msg:SetText(ok and "Searching for another Waypath+ player..." or "")
      if RG.MatchChanged then RG.MatchChanged() end
    end)
  end)
  menu.match:SetPoint("TOPLEFT", 728, -503)
  menu.match:SetScript("OnEnter", function(self) self:Paint(true); GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText("Matchmaking"); GameTooltip:AddLine("Finds another Waypath+ player who is searching right now (same realm and faction) with a similar rank, and starts a friendly duel. Nothing is sent until you press this, and it stops when you press it again.", 1, 1, 1, true); GameTooltip:Show() end)
  menu.match:SetScript("OnLeave", function(self) self:Paint(false); GameTooltip:Hide() end)
  function RG.MatchChanged()
    local M = RG.Match
    if not (M and menu.match and menu.match.SetText) then return end
    if M.searching then
      local n = M.count and M.count() or 0
      menu.match:SetText(n > 0 and ("Cancel (" .. n .. " found)") or "Cancel search")
    else menu.match:SetText("Find a match") end
  end
  local rulesBtn = U.gbtn(p, "How to play", 110, 40, function() menu.rulesBox:SetShown(not menu.rulesBox:IsShown()) end); rulesBtn:SetPoint("TOPLEFT", 890, -503)

  -- rank and record
  local rb = CreateFrame("Frame", nil, p, "BackdropTemplate")
  rb:SetSize(270, 146); rb:SetPoint("TOPLEFT", 766, -336)
  rb:SetBackdrop({ bgFile = U.WHITE, edgeFile = U.WHITE, edgeSize = 1 }); rb:SetBackdropColor(0.09, 0.08, 0.061, 0.95); rb:SetBackdropBorderColor(0.6, 0.5, 0.28, 0.9)
  local function rl(txt, y) local f = U.fs(rb, "head", 11); f:SetPoint("TOPLEFT", 14, y); f:SetTextColor(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3]); f:SetText(txt) end
  rl("RANKED LADDER", -10)
  local lb = U.gbtn(rb, "Leaderboard", 96, 20, function() if RG.Leaderboard then RG.Leaderboard() end end); lb:SetPoint("TOPRIGHT", -10, -7)
  menu.rankName = U.fs(rb, "title", 20); menu.rankName:SetPoint("TOPLEFT", 14, -24)
  -- the rank's sub line gets a line of its own: beside the 20-pt rank name it printed on top of it
  menu.rankSub = U.fs(rb, "body", 11); menu.rankSub:SetPoint("TOPLEFT", 14, -47); menu.rankSub:SetWidth(242); menu.rankSub:SetJustifyH("LEFT"); if menu.rankSub.SetWordWrap then menu.rankSub:SetWordWrap(false) end; menu.rankSub:SetTextColor(0.825, 0.737, 0.56)
  menu.rankBg = rb:CreateTexture(nil, "ARTWORK"); menu.rankBg:SetColorTexture(0.02, 0.02, 0.06, 1); menu.rankBg:SetSize(242, 10); menu.rankBg:SetPoint("TOPLEFT", 14, -64)
  menu.rankBar = rb:CreateTexture(nil, "OVERLAY"); menu.rankBar:SetTexture(U.WHITE); menu.rankBar:SetHeight(10); menu.rankBar:SetPoint("TOPLEFT", menu.rankBg, "TOPLEFT", 0, 0); menu.rankBar:SetWidth(2)
  menu.rankPts = U.fs(rb, "body", 11); menu.rankPts:SetPoint("TOPLEFT", 14, -77); menu.rankPts:SetTextColor(0.85, 0.8, 0.7)
  rl("VS THE COMPUTER", -92); menu.rec = U.fs(rb, "body", 12); menu.rec:SetPoint("TOPRIGHT", -14, -92)
  rl("PLAYER DUELS", -108); menu.rec2 = U.fs(rb, "body", 12); menu.rec2:SetPoint("TOPRIGHT", -14, -108)
  menu.rec3 = U.fs(rb, "body", 11); menu.rec3:SetPoint("TOPLEFT", 14, -126)

  menu.msg = U.fs(p, "head", 13); menu.msg:SetPoint("TOPLEFT", 24, -568); menu.msg:SetWidth(700); menu.msg:SetJustifyH("LEFT"); menu.msg:SetTextColor(1, 0.7, 0.5)
  local back = U.gbtn(p, "Back to cards", 130, 28, function() win:Hide(); if RG.ShowArcade then RG.ShowArcade() end end); back:SetPoint("BOTTOMLEFT", 24, 18)

  -- rules drawer
  local rbx = CreateFrame("Frame", nil, p, "BackdropTemplate")
  U.darkPanel(rbx, 760, 400); rbx:SetPoint("CENTER", p, "CENTER", 0, 20); rbx:SetFrameLevel(U.lv(p) + 30); rbx:Hide(); menu.rulesBox = rbx
  local rt = U.fs(rbx, "title", 20); rt:SetPoint("TOP", 0, -18); rt:SetTextColor(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3]); rt:SetText("HOW TO PLAY")
  local rules = U.fs(rbx, "body", 13); rules:SetPoint("TOPLEFT", 28, -56); rules:SetWidth(704); rules:SetJustifyH("LEFT"); rules:SetJustifyV("TOP"); rules:SetTextColor(0.88, 0.84, 0.76); if rules.SetSpacing then rules:SetSpacing(4) end
  rules:SetText("Each hero has 30 health. You gain one more mana crystal every turn, up to ten, and draw a card. Whoever goes second starts with 5 armor and The Coin (one extra mana once). Your hand holds 10 cards (a card drawn into a full hand is lost), your board 7 minions, and drawing from an empty deck costs more health each time.\n\n"
    .. "Click a card in your hand to play it. Click a minion that glows green, then something to attack. New minions must wait a turn, unless they have Charge (anything) or Rush (minions only).\n\n"
    .. "Taunt must be attacked first. Divine Shield blocks one hit. Stealth can't be targeted until it attacks. Windfury attacks twice, Lifesteal heals your hero by the damage dealt, Poisonous destroys any minion it damages. Frozen characters miss their next attack, and Silence removes a minion's text. Battlecries happen when a card is played, deathrattles when it dies, and some minions act at the end of your turn.\n\n"
    .. "Items become spells and weapons, NPCs and Raiders become minions, and Places become area spells.\n\n"
    .. "A deck is 30 cards, at most two copies of each (one of each Legendary or Artifact). Cards you have not found yet are not available, but a few basic cards always are.")
  local rx = U.gbtn(rbx, "Close", 100, 28, function() rbx:Hide() end); rx:SetPoint("BOTTOM", 0, 18)

  -- card backs
  menu.backs = {}
  for i, name in ipairs(BACKS) do
    local b = CreateFrame("Button", nil, p, "BackdropTemplate")
    b:SetSize(34, 48); b:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -24 - (#BACKS - i) * 42, 16)
    b:SetBackdrop({ bgFile = U.WHITE, edgeFile = U.WHITE, edgeSize = 2 }); b:SetBackdropColor(0, 0, 0, 1)
    b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetTexture(U.MEDIA .. name); b.tex:SetTexCoord(0, 1, 0, 358 / 512); b.tex:SetPoint("TOPLEFT", 2, -2); b.tex:SetPoint("BOTTOMRIGHT", -2, 2)
    b:SetScript("OnClick", function() local a = store(); if a and backOpen(a, i) then a.cardBack = i end; refreshMenu(); if RG.ArcadeRefresh then pcall(RG.ArcadeRefresh, true) end end)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(BACK_NAMES[i] .. " card back")
      if not backOpen(store(), i) then GameTooltip:AddLine((RG.ArcadeBackHow and RG.ArcadeBackHow(BACK_NAMES[i])) or "Earned in the Feats tab", 0.8, 0.8, 0.8, true) end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    menu.backs[i] = b
  end
  local cbl = U.fs(p, "head", 12); cbl:SetPoint("RIGHT", menu.backs[1], "LEFT", -10, 0); cbl:SetTextColor(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3]); cbl:SetText("CARD BACK")
end

-- ---------------------------------------------------------------------------
-- Deck builder
-- ---------------------------------------------------------------------------
local D = { cost = nil, typ = nil, page = 1, search = "", cells = {}, rows = {}, list = {}, per = 15 }
local function deckCountOf(dk, key) return dk.cards[key] or 0 end
local function curDeck() local a = store(); return a, deckOf(a, a.deckSel or 1) end
RG.__deckCode, RG.__deckImport = function() local a, dk = curDeck(); return deckCode(a, dk) end, function(code) local a, dk = curDeck(); return deckImport(a, dk, code) end
local function limitFor(a, key) local have = avail(a); return have[key] or 0 end

local function computeList()
  local a = store()
  local have, keys = avail(a)
  local out = {}
  local s = D.search:lower()
  for _, k in ipairs(keys) do
    local d = B.defs[k]
    local ok = true
    if D.cost then if D.cost == 7 then ok = d.cost >= 7 else ok = d.cost == D.cost end end
    if ok and D.typ and d.type ~= D.typ then ok = false end
    if ok and s ~= "" and not d.name:lower():find(s, 1, true) then ok = false end
    if ok and not B.classOK(d, myClass(a)) then ok = false end   -- your hero's class cards and neutral ones
    if ok then out[#out + 1] = k end
  end
  table.sort(out, function(x, y) local a1, b1 = B.defs[x], B.defs[y]; if a1.cost ~= b1.cost then return a1.cost < b1.cost end return a1.name < b1.name end)
  D.list = out
end

deckRefresh = function()
  if not (win and win.deck) then return end
  local a, dk = curDeck()
  cleanDeck(a, dk)
  computeList()
  local pages = math.max(1, math.ceil(#D.list / D.per))
  if D.page > pages then D.page = pages end
  if D.page < 1 then D.page = 1 end
  for i, w in ipairs(D.cells) do
    local k = D.list[(D.page - 1) * D.per + i]
    if k then
      paintCard(w, k, 1)
      local have, lim = deckCountOf(dk, k), limitFor(a, k)
      w.count:SetText(have .. "/" .. lim)
      w:SetAlpha(have >= lim and 0.45 or 1)
      w.key = k
    else w:Hide(); w.key = nil end
  end
  D.pageT:SetText("Page " .. D.page .. " / " .. pages .. "   (" .. #D.list .. " cards)")
  -- the deck list, in cost order
  local rows = {}
  for k, v in pairs(dk.cards) do rows[#rows + 1] = k end
  table.sort(rows, function(x, y) local a1, b1 = B.defs[x], B.defs[y]; if a1.cost ~= b1.cost then return a1.cost < b1.cost end return a1.name < b1.name end)
  for i, r in ipairs(D.rows) do
    local k = rows[i]
    if k then
      local d = B.defs[k]
      r.key = k; r:Show()
      r.cost:SetText(d.cost)
      r.name:SetText(d.name)
      local tc = (U.TIER[d.tier or 1] or U.TIER[1])[3]
      r.name:SetTextColor(tc[1], tc[2], tc[3])
      if not B.classOK(d, myClass(a)) then r.name:SetText("|cffff5544" .. d.name .. " (" .. (CLASS_NAME[d.hclass] or "") .. ")|r") end
      r.n:SetText(dk.cards[k] > 1 and ("x" .. dk.cards[k]) or "")
    else r:Hide(); r.key = nil end
  end
  local n = deckSize(dk)
  D.count:SetText(n .. " / " .. B.DECK)
  D.count:SetTextColor(n == B.DECK and 0.6 or 1, n == B.DECK and 1 or 0.8, n == B.DECK and 0.6 or 0.5)
  D.name:SetText("Deck " .. (a.deckSel or 1) .. "  |cffc9b48a(" .. (CLASS_NAME[myClass(a)] or "") .. ")|r")
  -- filter buttons
  for c, b in pairs(D.costB) do b:SetActive(c == (D.cost or "all")) end
  for t, b in pairs(D.typB) do b:SetActive(t == (D.typ or "all")) end
end

local function addCard(key)
  local a, dk = curDeck()
  if deckSize(dk) >= B.DECK then say("The deck is full.", 2) D.hint:SetText("The deck is full (" .. B.DECK .. ")."); return end
  if limitFor(a, key) > 0 and deckCountOf(dk, key) >= B.maxCopies(B.defs[key]) - B.sameIn(dk.cards, key) and B.sameIn(dk.cards, key) > 0 then D.hint:SetText("A card and its alternate art share one place in a deck."); return end
  if deckCountOf(dk, key) >= limitFor(a, key) then D.hint:SetText("You cannot add more copies of that."); return end
  dk.cards[key] = deckCountOf(dk, key) + 1
  D.hint:SetText("")
  sfx("draw")
  deckRefresh()
end
local function removeCard(key)
  local a, dk = curDeck()
  local n = deckCountOf(dk, key)
  if n <= 0 then return end
  dk.cards[key] = n > 1 and n - 1 or nil
  sfx("play")
  deckRefresh()
end

local function buildDeck()
  local dscr = win.deck
  win.pv2 = U.makeCard(dscr, 230); pt(win.pv2, 700, 462); win.pv2.noTip = true; win.pv2.hover = false; win.pv2:Hide()
  D.costB, D.typB = {}, {}
  local function fbtn(label, w, x, store_, k, fn)
    local b = U.gbtn(dscr, label, w, 22, fn); b:SetPoint("TOPLEFT", win, "TOPLEFT", x, -46); store_[k] = b; return b
  end
  fbtn("All", 36, 24, D.costB, "all", function() D.cost = nil; D.page = 1; deckRefresh() end)
  for c = 0, 7 do fbtn(c == 7 and "7+" or tostring(c), 36, 24 + (c + 1) * 40, D.costB, c, function() D.cost = c; D.page = 1; deckRefresh() end) end
  fbtn("All", 44, 24 + 9 * 40 + 14, D.typB, "all", function() D.typ = nil; D.page = 1; deckRefresh() end)
  local xs = 24 + 9 * 40 + 14 + 48
  for _, t in ipairs({ { "minion", "Minions" }, { "spell", "Spells" }, { "weapon", "Weapons" } }) do
    fbtn(t[2], 70, xs, D.typB, t[1], function() D.typ = t[1]; D.page = 1; deckRefresh() end); xs = xs + 74
  end
  -- search
  local sb = CreateFrame("EditBox", nil, dscr, "BackdropTemplate")
  sb:SetSize(130, 22); sb:SetPoint("TOPLEFT", win, "TOPLEFT", 24 + 9 * 40 + 14 + 48 + 3 * 74 + 6, -46)
  sb:SetBackdrop({ bgFile = U.WHITE, edgeFile = U.WHITE, edgeSize = 1 }); sb:SetBackdropColor(0.03, 0.02, 0.07, 0.95); sb:SetBackdropBorderColor(0.45, 0.38, 0.25, 0.9)
  U.setfont(sb, "body", 12); sb:SetTextColor(0.95, 0.9, 0.78); sb:SetTextInsets(8, 6, 0, 0); sb:SetAutoFocus(false); sb:SetMaxLetters(30)
  sb:SetScript("OnTextChanged", function(self) local t = self:GetText() or ""; if t ~= D.search then D.search = t; D.page = 1; deckRefresh() end end)
  sb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  D.sb = sb
  local hint = U.fs(sb, "body", 12); hint:SetPoint("LEFT", 8, 0); hint:SetText("Search"); hint:SetTextColor(0.59, 0.527, 0.4)
  sb:SetScript("OnEditFocusGained", function() hint:Hide() end)
  sb:SetScript("OnEditFocusLost", function(self) hint:SetShown((self:GetText() or "") == "") end)
  -- the grid
  for i = 1, D.per do
    local w = U.makeCard(dscr, HW); w.noTip = true; w.hover = false
    local col, row = (i - 1) % 5, math.floor((i - 1) / 5)
    pt(w, 76 + col * 108, 536 - row * 150)
    w.onCard = function(self, btn) if self.key then if btn == "RightButton" then removeCard(self.key) else addCard(self.key) end end end
    w:HookScript("OnEnter", function(self) if self.key then preview(self.key, nil, 1) end end)
    D.cells[i] = w; w:Hide()
  end
  D.pageT = U.fs(dscr, "head", 12); D.pageT:SetPoint("CENTER", win, "BOTTOMLEFT", 300, 112); D.pageT:SetTextColor(0.903, 0.807, 0.613)
  local prev = U.gbtn(dscr, "<", 36, 24, function() D.page = D.page - 1; deckRefresh() end); prev:SetPoint("CENTER", win, "BOTTOMLEFT", 170, 112)
  local nxt = U.gbtn(dscr, ">", 36, 24, function() D.page = D.page + 1; deckRefresh() end); nxt:SetPoint("CENTER", win, "BOTTOMLEFT", 430, 112)
  local tips = U.fs(dscr, "body", 12); tips:SetPoint("CENTER", win, "BOTTOMLEFT", 700, 270); tips:SetWidth(230); tips:SetTextColor(0.818, 0.73, 0.555)
  tips:SetText("Click a card to add it.\nRight-click to take one out.\nTwo copies of each, one of each legendary.")
  D.hint = U.fs(dscr, "head", 12); D.hint:SetPoint("CENTER", win, "BOTTOMLEFT", 700, 220); D.hint:SetWidth(230); D.hint:SetTextColor(1, 0.7, 0.5); D.hint:SetText("")
  -- the list
  D.name = U.fs(dscr, "title", 16); D.name:SetPoint("TOPLEFT", win, "TOPLEFT", 836, -42); D.name:SetTextColor(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3])
  D.count = U.fs(dscr, "title", 16); D.count:SetPoint("TOPRIGHT", win, "TOPRIGHT", -20, -42)
  for i = 1, 30 do
    local r = CreateFrame("Button", nil, dscr)
    r:SetSize(326, 18); r:SetPoint("TOPLEFT", win, "TOPLEFT", 836, -66 - (i - 1) * 18.4)
    r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetColorTexture(0.142, 0.127, 0.096, i % 2 == 0 and 0.55 or 0.3); r.bg:SetAllPoints(r)
    r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetColorTexture(1, 0.9, 0.5, 0.12); r.hl:SetAllPoints(r)
    r.cost = U.fs(r, "title", 11, "OVERLAY"); r.cost:SetPoint("LEFT", 8, 0); r.cost:SetTextColor(0.5, 0.75, 1); r.cost:SetWidth(20)
    r.name = U.fs(r, "head", 11, "OVERLAY"); r.name:SetPoint("LEFT", 32, 0); r.name:SetWidth(240); r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
    r.n = U.fs(r, "head", 11, "OVERLAY"); r.n:SetPoint("RIGHT", -8, 0); r.n:SetTextColor(1, 0.9, 0.5)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r:SetScript("OnClick", function(self) if self.key then removeCard(self.key) end end)
    r:SetScript("OnEnter", function(self) if self.key then preview(self.key, nil, 1) end end)
    r:Hide(); D.rows[i] = r
  end
  local done = U.gbtn(dscr, "Done", 100, 26, function() RG.BattleMenu() end, true); done:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -20, 14)
  local clear = U.gbtn(dscr, "Clear", 80, 26, function() local a, dk = curDeck(); dk.cards = {}; deckRefresh() end); clear:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -128, 14)
  local fill = U.gbtn(dscr, "Auto-fill", 100, 26, function() local a, dk = curDeck(); fillDeck(a, dk); deckRefresh() end); fill:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -216, 14)
  -- deck code box: "Share" fills it with your deck's code (select all, copy); paste a friend's code and press Load
  local cb = CreateFrame("Frame", nil, dscr, "BackdropTemplate")
  cb:SetSize(520, 92); cb:SetPoint("BOTTOM", win, "BOTTOM", 0, 56); cb:SetFrameStrata("DIALOG"); cb:Hide()
  cb:SetBackdrop({ bgFile = U.WHITE, edgeFile = U.WHITE, edgeSize = 1 }); cb:SetBackdropColor(0.071, 0.063, 0.048, 0.98); cb:SetBackdropBorderColor(0.7, 0.55, 0.25, 1)
  local cbt = U.fs(cb, "body", 12); cbt:SetPoint("TOPLEFT", 12, -10); cbt:SetTextColor(0.9, 0.85, 0.7); cbt:SetText("Deck code: copy it to share, or paste one and press Load")
  local eb = CreateFrame("EditBox", nil, cb, "BackdropTemplate")
  eb:SetSize(496, 24); eb:SetPoint("TOPLEFT", 12, -32); eb:SetAutoFocus(false); eb:SetMaxLetters(600)
  eb:SetBackdrop({ bgFile = U.WHITE, edgeFile = U.WHITE, edgeSize = 1 }); eb:SetBackdropColor(0.03, 0.02, 0.07, 0.95); eb:SetBackdropBorderColor(0.45, 0.38, 0.25, 0.9)
  U.setfont(eb, "body", 12); eb:SetTextColor(0.95, 0.9, 0.78); eb:SetTextInsets(6, 6, 0, 0)
  eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  local load = U.gbtn(cb, "Load", 90, 24, function()
    local a, dk = curDeck(); local ok, msg = deckImport(a, dk, eb:GetText())
    RG.Print(ok and ("Deck code: " .. msg .. ".") or ("Deck code: " .. msg)); if ok then deckRefresh() end
  end); load:SetPoint("BOTTOMLEFT", 12, 8)
  local closeB = U.gbtn(cb, "Close", 90, 24, function() cb:Hide() end); closeB:SetPoint("BOTTOMRIGHT", -12, 8)
  local share = U.gbtn(dscr, "Deck code", 100, 26, function()
    if cb:IsShown() then cb:Hide() return end
    local a, dk = curDeck(); eb:SetText(deckCode(a, dk)); cb:Show(); eb:SetFocus(); eb:HighlightText()
  end); share:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -324, 14)
end

-- ---------------------------------------------------------------------------
-- The party panel: everyone in your group, who has Waypath+, one click to challenge
-- ---------------------------------------------------------------------------
local party
local PARTY_ROWS = 10
local function partyRefresh()
  if not (party and party.f:IsShown()) then return end
  U = U or RG.ArcadeUI
  local list = RG.DuelRoster and RG.DuelRoster() or {}
  local now = GetTime and GetTime() or 0
  local waited = now - (RG.duelPingT or 0)
  local D = RG.Duel
  party.empty:SetShown(#list == 0)
  for i = 1, PARTY_ROWS do
    local r, m = party.rows[i], list[i]
    if m then
      local cc = CLASS_COL[m.class] or { 0.9, 0.9, 0.9 }
      r.name:SetText(m.name); r.name:SetTextColor(cc[1], cc[2], cc[3])
      local st
      if not m.online then st = "|cff808080offline|r"
      elseif r.sentTo == m.full and D and D.state == "out" then st = "|cfff5d273invite sent, waiting...|r"
      elseif m.seen then
        local rk = m.seen.rating and RG.Rank and RG.Rank.info(m.seen.rating).label
        st = "|cff7fe39aWaypath+ ready|r" .. (rk and ("  |cffa89bc9" .. rk .. "|r") or "")
      elseif waited < 4 then st = "|cffa89bc9looking...|r"
      else st = "|cffe39a9ano Waypath+ found|r" end
      r.status:SetText(st)
      r.btn:SetEnabled(m.online and not (D and D.state))
      r.full, r.seen = m.full, m.seen
      r.frame:Show()
    else r.frame:Hide(); r.full = nil end
  end
  party.note:SetText(#list > PARTY_ROWS and ("Showing the first " .. PARTY_ROWS .. " of " .. #list .. " players.") or "")
end
local function buildParty()
  U = RG.ArcadeUI
  local f = CreateFrame("Frame", "WaypathPartyDuel", UIParent, "BackdropTemplate")
  U.darkPanel(f, 420, 150 + PARTY_ROWS * 34)
  f:SetPoint("CENTER", 0, 40); f:SetFrameStrata("DIALOG"); f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", function(self) self:StartMoving() end); f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  if UISpecialFrames then table.insert(UISpecialFrames, "WaypathPartyDuel") end
  party = { f = f, rows = {} }
  local logo = f:CreateTexture(nil, "ARTWORK"); logo:SetTexture(RG.LOGO or ""); logo:SetSize(30, 30); logo:SetPoint("TOPLEFT", 16, -14)
  local t = U.fs(f, "title", 18); t:SetPoint("TOPLEFT", 54, -16); t:SetTextColor(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3]); t:SetText("DUEL YOUR PARTY")
  local sub = U.fs(f, "body", 12); sub:SetPoint("TOPLEFT", 18, -52); sub:SetWidth(384); sub:SetJustifyH("LEFT"); sub:SetTextColor(0.885, 0.79, 0.6)
  sub:SetText("Everyone in your group who has Waypath+ can be challenged. You both play your selected Arena deck; friendly duels pay no coins.")
  party.empty = U.fs(f, "body", 13); party.empty:SetPoint("TOP", 0, -120); party.empty:SetWidth(360); party.empty:SetTextColor(0.85, 0.8, 0.65)
  party.empty:SetText("You are not in a group yet. Invite a friend with the normal party tools, then come back here, or use Challenge target.")
  for i = 1, PARTY_ROWS do
    local row = CreateFrame("Frame", nil, f)
    row:SetSize(388, 30); row:SetPoint("TOPLEFT", 16, -96 - (i - 1) * 34)
    local bg = row:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(row); bg:SetColorTexture(0.142, 0.127, 0.096, 0.6)
    local r = { frame = row }
    r.name = U.fs(row, "head", 13); r.name:SetPoint("LEFT", 10, 0); r.name:SetWidth(120); r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
    r.status = U.fs(row, "body", 11); r.status:SetPoint("LEFT", 136, 0); r.status:SetWidth(170); r.status:SetJustifyH("LEFT")
    r.btn = U.gbtn(row, "Duel", 64, 24, function()
      if not r.full then return end
      if not r.seen then RG.Print("No Waypath+ answer from " .. r.full .. " yet. They need the add-on to accept; sending the invite anyway.") end
      RG.DuelChallenge(r.full, false, function() r.sentTo = r.full; partyRefresh() end)
    end)
    r.btn:SetPoint("RIGHT", -6, 0)
    row:Hide(); party.rows[i] = r
  end
  party.note = U.fs(f, "body", 11); party.note:SetPoint("BOTTOM", 0, 50); party.note:SetTextColor(0.7, 0.65, 0.5)
  local ref = U.gbtn(f, "Look again", 120, 28, function() if RG.DuelPing then RG.DuelPing() end; partyRefresh() end); ref:SetPoint("BOTTOMLEFT", 18, 14)
  local cl = U.gbtn(f, "Close", 100, 28, function() f:Hide() end); cl:SetPoint("BOTTOMRIGHT", -18, 14)
  f:SetScript("OnShow", function() if RG.DuelPing then RG.DuelPing() end; partyRefresh() end)
  f:RegisterEvent("GROUP_ROSTER_UPDATE")
  f:SetScript("OnEvent", function() if RG.DuelPing then RG.DuelPing() end; partyRefresh() end)
  local acc = 0
  f:SetScript("OnUpdate", function(_, dt) acc = acc + (dt or 0); if acc >= 1 then acc = 0; partyRefresh() end end)
  f:Hide()
end
function RG.ArenaPartyPanel()
  U = U or RG.ArcadeUI
  if not party then buildParty() end
  if party.f:IsShown() then party.f:Hide() else party.f:Show() end
end
function RG.DuelRosterChanged() partyRefresh() end

function RG.BattleDeck() show("deck"); deckRefresh() end
function RG.BattleMenu()
  S.targeting = false
  show("menu"); refreshMenu()
  if game and not game.over and (S.mode == "play" or S.mode == "mull") then end
end

function RG.ShowBattle()
  if WaypathFrame and WaypathFrame.IsShown and WaypathFrame:IsShown() then WaypathFrame:Hide() end   -- never stack on the main window
  if not win then
    U = RG.ArcadeUI
    if not U then if RG.Print then RG.Print("Waypath Arena needs the card window files (Arcade.lua) to load.") end return end
    buildWindow(); makeBoard(); buildMenu(); buildDeck()
    local a = store(); if a and a.level then S.level = a.level end
  end
  local a = store(); if a then a.seen = true end
  win:Show()
  if game and not game.over and (S.mode == "play" or S.mode == "mull") then show("board"); refresh()
  else S.mode = "menu"; RG.BattleMenu() end
end

local slashBase = SlashCmdList.WAYPATH
SlashCmdList.WAYPATH = function(msg)
  local cmd = (msg or ""):match("^%s*(%S+)")
  cmd = cmd and cmd:lower()
  if cmd == "legacy" then if RG.ArcadeMountLegacyReport then RG.ArcadeMountLegacyReport() end return true end
  if cmd == "arena" or cmd == "duel" then
    local ok, err = xpcall(RG.ShowBattle, function(e) return tostring(e) .. " " .. tostring(debugstack and debugstack(2, 3, 0) or "") end)
    if not ok then
      if win then win:Hide() end
      win = nil   -- rebuild next time
      if RG.Print then RG.Print("Waypath Arena hit a snag: " .. tostring(err)) end
    elseif not (win and win:IsShown()) then
      if RG.Print then RG.Print("Waypath Arena did not open. Try /reload and /wp arena again.") end
    end
    return
  end
  return slashBase(msg)
end

-- ---------------------------------------------------------------------------
-- Hooks for player-versus-player duels (the messaging lives in ArcadeDuel.lua)
-- ---------------------------------------------------------------------------
function RG.ArenaPvPDeck()
  U = U or RG.ArcadeUI
  if not U then return nil, "The card window is not ready yet." end
  local a = store(); if not a then return nil, "Your card collection is not ready yet." end
  local dk = deckOf(a, a.deckSel or 1)
  cleanDeck(a, dk)
  local auto = false
  if deckSize(dk) ~= B.DECK then   -- no finished deck yet: build one for this duel (your saved deck is left alone)
    local tmp = { name = "duel", cards = {} }
    for k, v in pairs(dk.cards) do tmp.cards[k] = v end
    pcall(fillDeck, a, tmp)
    if deckSize(tmp) ~= B.DECK then return nil, "Your deck needs exactly " .. B.DECK .. " cards. Open the Waypath Arena menu to finish it." end
    dk, auto = tmp, true
  end
  local list = expand(dk)
  for _, k in ipairs(list) do
    if not B.defs[k] then return nil, "A card in your deck is not ready yet." end
  end
  -- Raider cards only exist on your own collection, so the other player could not load them, and another hero's class
  -- cards can't come along: swap them out for this duel
  local cls = a.pvpClass or myClass(a)
  local keep, swapped = {}, 0
  for _, k in ipairs(list) do if k:sub(1, 1) == "@" or not B.classOK(B.defs[k], cls) then swapped = swapped + 1 else keep[#keep + 1] = k end end
  if swapped > 0 then
    local have, keys = avail(a)
    local pool, limit = {}, {}
    for _, k in ipairs(keys) do if k:sub(1, 1) ~= "@" then pool[#pool + 1] = k end end
    local deck = B.randomDeck(pool, 6, math.random, keep, function(k) return math.min(have[k] or 0, B.maxCopies(B.defs[k])) end, cls)
    list = deck
    if #list ~= B.DECK then return nil, "Could not build a duel deck without your Raider cards." end
  end
  return list, a.pvpClass or myClass(a), (UnitName and UnitName("player")) or "Player", swapped, auto
end

-- Choosing your hero for a duel against a player: a small box with the nine heroes (your last duel hero picked), shown
-- before a challenge goes out and when you accept one. onPick(class) runs on "Duel"; onCancel on "Cancel" or Escape.
function RG.ArenaPickHero(title, sub, okText, onPick, onCancel)
  U = U or RG.ArcadeUI
  local a = store()
  if not (U and a) then onPick(nil) return end
  local f = RG.__heroPick
  if not f then
    f = CreateFrame("Frame", "WaypathDuelHero", UIParent, "BackdropTemplate")
    U.darkPanel(f, 520, 214)
    f:SetPoint("TOP", UIParent, "TOP", 0, -110); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:EnableMouse(true)
    tinsert(UISpecialFrames, "WaypathDuelHero")
    f.t = U.fs(f, "title", 16); f.t:SetPoint("TOP", 0, -14); f.t:SetTextColor(U.GOLDC[1], U.GOLDC[2], U.GOLDC[3])
    f.s = U.fs(f, "body", 12); f.s:SetPoint("TOP", 0, -38); f.s:SetWidth(480); f.s:SetTextColor(0.85, 0.82, 0.74)
    f.btn = {}
    for i, c in ipairs(B.CLASSES) do
      local b = CreateFrame("Button", nil, f, "BackdropTemplate")
      b:SetSize(50, 66); b:SetPoint("TOPLEFT", 26 + (i - 1) * 52, -62)
      b:SetBackdrop({ bgFile = U.WHITE, edgeFile = U.WHITE, edgeSize = 2 }); b:SetBackdropColor(0.086, 0.077, 0.058, 0.95)
      b.ico = b:CreateTexture(nil, "ARTWORK"); b.ico:SetTexture(CLS_ICON(c)); b.ico:SetSize(38, 38); b.ico:SetPoint("TOP", 0, -5); b.ico:SetTexCoord(0.07, 0.93, 0.07, 0.93)
      b.nm = U.fs(b, "head", 9); b.nm:SetPoint("BOTTOM", 0, 5); b.nm:SetText(B.HERO[c].title); local cc = CLASS_COL[c]; b.nm:SetTextColor(cc[1], cc[2], cc[3])
      b:SetScript("OnClick", function() f.pick = c; f.paint() end)
      b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(B.HERO[c].title)
        local h = B.HERO[c]
        GameTooltip:AddLine((h.power or "Hero power") .. " (" .. (h.cost or 2) .. " mana): " .. (h.text or ""), 1, 1, 1, true)
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      f.btn[c] = b
    end
    f.desc = U.fs(f, "body", 12); f.desc:SetPoint("TOP", 0, -136); f.desc:SetWidth(480); f.desc:SetTextColor(0.851, 0.76, 0.578)
    f.ok = U.gbtn(f, "Duel", 150, 30, function() end, true); f.ok:SetPoint("BOTTOMLEFT", 80, 14)
    f.no = U.gbtn(f, "Cancel", 150, 30, function() end); f.no:SetPoint("BOTTOMRIGHT", -80, 14)
    function f.paint()
      for c, b in pairs(f.btn) do
        local on = c == f.pick
        local cc = CLASS_COL[c]
        b:SetBackdropBorderColor(on and cc[1] or 0.3, on and cc[2] or 0.27, on and cc[3] or 0.36, 1)
        b.ico:SetDesaturated(not on); b.ico:SetAlpha(on and 1 or 0.7)
      end
      local h = B.HERO[f.pick]
      f.desc:SetText(h and ("|cffffffff" .. h.title .. "|r  ·  " .. (h.power or "Hero power") .. " (" .. (h.cost or 2) .. " mana): " .. (h.text or "")) or "")
    end
    RG.__heroPick = f
  end
  f.t:SetText(title or "CHOOSE YOUR HERO"); f.s:SetText(sub or "")
  f.pick = a.pvpClass or myClass(a)
  if not B.HERO[f.pick] then f.pick = "WARRIOR" end
  f.ok:SetText(okText or "Duel")
  local decided = false
  f.ok:SetScript("OnClick", function() decided = true; a.pvpClass = f.pick; f:Hide(); onPick(f.pick) end)
  f.no:SetScript("OnClick", function() f:Hide() end)
  f:SetScript("OnHide", function() if not decided then decided = true; if onCancel then onCancel() end end end)
  f.paint(); f:Show()
end
function RG.ArenaPvPStart(o)
  U = U or RG.ArcadeUI
  if not win then RG.ShowBattle() end
  if not win then return false end
  ME, S.pvp, S.foeName, S.endReason, S.foeRating = o.me, true, o.foeName, nil, o.foeRating
  beginGame(B.new({ decks = o.decks, classes = o.classes, names = o.names, seed = o.seed, first = o.first }))
  win:Show()
  return true
end
function RG.ArenaPvPApplyMull(set1, set2)
  if not game or S.mode ~= "mull" then return end
  B.mulligan(game, 1, set1); B.mulligan(game, 2, set2)
  S.mode, S.mull = "play", {}
  win.mullBtn:Hide(); say("", 0)
  afterAction()
end
function RG.ArenaPvPMove(act)       -- the opponent's move, returns true and the engine seed afterwards
  if not game or game.over or game.phase ~= "play" or game.cur == ME then return false end
  clearTarget()
  local ok
  if act.t == "end" then ok = B.endTurn(game, 3 - ME) else ok = B.exec(game, 3 - ME, act) end
  afterAction()
  return ok and true or false, game.seed
end
function RG.ArenaPvPOver(winner, why)
  if not game or game.over then return end
  game.over, game.winner, S.endReason = true, winner, why
  afterAction()
end
local function bubble(k, text)
  local b = win and win.bubbles and win.bubbles[k]
  if not b then return end
  b.t:SetText(text); b:Show()
  b.tok = (b.tok or 0) + 1
  local mine = b.tok
  after(3.5, function() if b.tok == mine then b:Hide() end end)
end
-- you say something (player duels only): the opponent gets it as a bubble by their hero, you see it by yours
function RG.ArenaEmote(i)
  if not (S.pvp and RG.Duel and RG.Duel.sendEmote and RG.ARENA_EMOTES) then return end
  if RG.Duel.sendEmote(i) then bubble(1, RG.ARENA_EMOTES[i] or "") end
end
-- your opponent said something
function RG.ArenaPvPEmote(i)
  if not (S.pvp and RG.ARENA_EMOTES and RG.ARENA_EMOTES[i]) then return end
  local a = store()
  if a and a.noEmotes then return end
  bubble(2, RG.ARENA_EMOTES[i])
end
function RG.ArenaPvPState() return game, ME, S end
function RG.ArenaPvPRating() U = U or RG.ArcadeUI; local a = U and store(); return RG.Rank and RG.Rank.rating(a) or 1000 end
function RG.ArenaPvPSeed() return game and game.seed end
function RG.ArenaPvPSetSend(fn) sendMove = fn end

-- test hooks
RG.__battleGame = function() return game end
RG.__battleBusy = function() return S.busy end
RG.__battleAfter = function() afterAction() end
RG.__battleUI = function() return ui, S end
