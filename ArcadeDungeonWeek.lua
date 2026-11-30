local _, RG = ...
-- Waypath Cards: level 60 dungeon rewards, on top of a clear's own (ArcadeRewards.lua counts the runs and calls here).
--   Dungeon of the week   one featured dungeon, the same for everyone in your region: its first clear that week pays
--   Weekly dungeon tour   clear different dungeons in one week: a step at 3, 5 and 7
--   Final boss            a cleared run finished: once a dungeon a day
--   Guild run             a clear with 3 or more guildmates in the group: twice a day
--   Mastery               5, 10 and 25 clears of one dungeon, counting the game's own kill statistics; once each
-- Every one is paid at level 60 only, in coins and packs exactly as written here (no coin boost on top). The week's and
-- the day's rewards are per account, like the coins; clears made before 60 still count toward mastery.

local MAX_LEVEL = 60

-- name: the dungeon as the dungeon pages name it (wings apart) · set: its card set (for its packs) · iid: its instance ·
-- final: the boss that ends it · stats: the game's kill statistics for that boss, where it has them
-- (The order is the featured dungeon's rotation: wings of one place don't follow each other. Blackmaw Hold and the
-- Shaper's Terrace are new in WoW Forever: their final bosses are the ones their card sets lead with.)
local LIST = {
  { name = "Blackrock Depths", set = "Blackrock Depths", iid = 230, final = "Emperor Dagran Thaurissan", stats = { 1095 } },
  { name = "Scholomance", set = "Scholomance", iid = 289, final = "Darkmaster Gandling", stats = { 15030 } },
  { name = "Dire Maul East", set = "Dire Maul", iid = 429, final = "Alzzin the Wildshaper" },
  { name = "Stratholme Living", set = "Stratholme", iid = 329, final = "Balnazzar" },
  { name = "Lower Blackrock Spire", set = "Blackrock Spire", iid = 229, final = "Overlord Wyrmthalak", stats = { 6145 } },
  { name = "Blackmaw Hold", set = "Blackmaw Hold", iid = 2974, final = "Varrox Bleakhoof" },
  { name = "Dire Maul West", set = "Dire Maul", iid = 429, final = "Prince Tortheldrin" },
  { name = "Stratholme Undead", set = "Stratholme", iid = 329, final = "Baron Rivendare", stats = { 1097, 15031 } },
  { name = "Upper Blackrock Spire", set = "Blackrock Spire", iid = 229, final = "General Drakkisath", stats = { 1096 } },
  { name = "The Shaper's Terrace", set = "The Shaper's Terrace", iid = 3001, final = "Nanaya" },
  { name = "Dire Maul North", set = "Dire Maul", iid = 429, final = "King Gordok", stats = { 6146 } },
}
local BY = {}
for _, d in ipairs(LIST) do BY[d.name] = d end

local PAY = {
  featured = { coins = 80, packs = { jumbo = 1 }, dpk = 2 },
  tour = {
    { at = 3, coins = 40, packs = { jumbo = 1 } },
    { at = 5, coins = 60, packs = { jumbo = 1 } },
    { at = 7, coins = 100, packs = { jumbo = 1, super = 1 } },
  },
  final = { coins = 15, packs = { jumbo = 1 } },
  guild = { coins = 15, packs = { jumbo = 1 }, day = 2, mates = 3 },
  mastery = {
    { at = 5, coins = 50, packs = { jumbo = 1 } },
    { at = 10, coins = 100, packs = { jumbo = 1 } },
    { at = 25, coins = 0, packs = { jumbo = 1, super = 1 } },
  },
}

-- (one boss, two names: Stratholme's Grand Crusader is Balnazzar once the fight is on)
local DW = { LIST = LIST, BY = BY, PAY = PAY, ALIAS = { ["Grand Crusader Dathrohan"] = "Balnazzar" } }
RG.DungeonWeek = DW

local function A() return RG.ArcadeUI and RG.ArcadeUI.store and RG.ArcadeUI.store() end
local function level() return (UnitLevel and UnitLevel("player")) or 1 end
local function today() return date and date("%Y-%m-%d") or "today" end
local function say(text)
  local msg = "|cffffd36bWaypath Cards:|r " .. text
  if RG.Notify then RG.Notify(msg) elseif RG.Print then RG.Print(msg) end
end

--- The number of this week: it changes at your region's weekly reset.
function DW.week()
  local v = RG.ArcadeLockout and RG.ArcadeLockout() or 0
  -- (the lockout is the hour of the next reset when the game says, else already a week number)
  if v > 100000 then v = math.floor(v / 168) end
  return v
end
--- This week's featured dungeon.
function DW.featured() return LIST[(DW.week() % #LIST) + 1] end

-- the week's and the day's record
local function book(a)
  a.dw = a.dw or {}
  local b = a.dw
  local w = DW.week()
  if b.week ~= w then b.week, b.done, b.featured, b.tour = w, {}, nil, {} end
  b.done, b.tour = b.done or {}, b.tour or {}
  local t = today()
  if b.day ~= t then b.day, b.final, b.guild = t, {}, 0 end
  b.final = b.final or {}
  return b
end
local function mastery(a, name)
  a.mast = a.mast or {}
  local m = a.mast[name]
  if not m then m = { n = 0, paid = 0 }; a.mast[name] = m end
  return m
end

-- "+80 coins, 1 jumbo pack, 2 Scholomance packs"
local function words(r, dn, dpk)
  local bits = {}
  if (r.coins or 0) > 0 then bits[#bits + 1] = "+" .. r.coins .. " coins" end
  local j, s = r.packs and r.packs.jumbo or 0, r.packs and r.packs.super or 0
  if j > 0 then bits[#bits + 1] = j .. " jumbo pack" .. (j > 1 and "s" or "") end
  if s > 0 then bits[#bits + 1] = s .. " super jumbo pack" .. (s > 1 and "s" or "") end
  if dpk and dpk > 0 then bits[#bits + 1] = dpk .. " " .. dn:gsub("^The ", "") .. " packs" end
  return table.concat(bits, ", ")
end
DW.words = words
--- A reward in a few words: "80 coins and a Jumbo Pack"
function DW.short(r)
  local bits = {}
  if (r.coins or 0) > 0 then bits[#bits + 1] = r.coins .. " coins" end
  if r.packs and r.packs.super then bits[#bits + 1] = "a Super Jumbo" end
  if r.packs and r.packs.jumbo then bits[#bits + 1] = "a Jumbo Pack" end
  if r.dpk then bits[#bits + 1] = r.dpk .. " of its packs" end
  if #bits < 2 then return bits[1] or "" end
  return table.concat(bits, ", ", 1, #bits - 1) .. " and " .. bits[#bits]
end

local function pay(label, r, entry)
  if not RG.ArcadeGrant then return end
  local extra = ""
  if r.dpk and entry and RG.ArcadeGrantDungeon then
    RG.ArcadeGrantDungeon(entry.set, r.dpk)
    extra = ", " .. r.dpk .. " " .. entry.set:gsub("^The ", "") .. " packs"
  end
  RG.ArcadeGrant(label, r.coins or 0, r.packs, true, extra)
end

-- every mastery step reached and not yet paid; quiet: no message of its own (the login's one covers them)
local function payMastery(a, entry, quiet)
  local m = mastery(a, entry.name)
  local got = {}
  while PAY.mastery[m.paid + 1] and m.n >= PAY.mastery[m.paid + 1].at do
    local step = PAY.mastery[m.paid + 1]
    m.paid = m.paid + 1
    got[#got + 1] = step
    if quiet then
      a.coins = (a.coins or 0) + step.coins
      a.stats = a.stats or {}; a.stats.bonus = (a.stats.bonus or 0) + step.coins
      a.tok = a.tok or { normal = 0, jumbo = 0, super = 0 }
      for k, n in pairs(step.packs) do a.tok[k] = (a.tok[k] or 0) + n end
    else
      pay(entry.name .. " mastery: " .. step.at .. " clears", step)
    end
  end
  return got
end

--- A run of this dungeon counted as cleared (three bosses).
function DW.onClear(name)
  local a, entry = A(), BY[name]
  if not (a and entry) then return end
  local m = mastery(a, name)
  m.n = m.n + 1
  if level() < MAX_LEVEL then return end
  local b = book(a)
  local f = DW.featured()
  if f.name == name and not b.featured then
    b.featured = true
    pay("Dungeon of the week: " .. name, PAY.featured, entry)
  end
  if not b.done[name] then
    b.done[name] = true
    local n = DW.tourCount()
    for i, step in ipairs(PAY.tour) do
      if n >= step.at and not b.tour[i] then
        b.tour[i] = true
        pay("Dungeon tour: " .. step.at .. " different dungeons this week", step)
      end
    end
  end
  payMastery(a, entry)
end
--- The final boss of a cleared run.
function DW.onFinal(name)
  local a, entry = A(), BY[name]
  if not (a and entry) or level() < MAX_LEVEL then return end
  local b = book(a)
  if b.final[name] then return end
  b.final[name] = true
  pay(name .. " finished: " .. entry.final .. " defeated", PAY.final)
end
--- A cleared run with guildmates. Returns true when it paid.
function DW.onGuild(name)
  local a = A()
  if not (a and BY[name]) or level() < MAX_LEVEL then return false end
  local b = book(a)
  if b.guild >= PAY.guild.day then return false end
  b.guild = b.guild + 1
  pay("Guild run: " .. name, PAY.guild)
  return true
end

function DW.tourCount()
  local a = A(); if not a then return 0 end
  local n = 0
  for _ in pairs(book(a).done) do n = n + 1 end
  return n
end
--- Where the week stands, for the pages: { featured = entry, featuredDone, tour = n, next = tour step or nil,
--- done = { [name] = true }, finals = { [name] = true today }, guild = n today }
function DW.status()
  local a = A(); if not a then return nil end
  local b = book(a)
  local n = DW.tourCount()
  local nxt
  for _, step in ipairs(PAY.tour) do if not nxt and n < step.at then nxt = step end end
  return { featured = DW.featured(), featuredDone = b.featured and true or false, tour = n, next = nxt, done = b.done, finals = b.final, guild = b.guild }
end
--- A dungeon's mastery: clears, and the next step (nil: all three earned)
function DW.mastery(name)
  local a = A(); if not (a and BY[name]) then return nil end
  local m = mastery(a, name)
  return m.n, PAY.mastery[m.paid + 1], m.paid
end

--- Runs from before: the game's kill statistics for a final boss count as clears. Pays the steps they reach, with one
--- message for all of them.
function DW.retro()
  local a = A(); if not a or not RG.ArcadeStatKills then return end
  if level() < MAX_LEVEL then return end
  local coins, jumbo, super, names = 0, 0, 0, {}
  for _, entry in ipairs(LIST) do
    local m = mastery(a, entry.name)
    for _, id in ipairs(entry.stats or {}) do m.n = math.max(m.n, RG.ArcadeStatKills(id) or 0) end
    local got = payMastery(a, entry, true)
    for _, step in ipairs(got) do
      coins = coins + step.coins
      jumbo = jumbo + (step.packs.jumbo or 0)
      super = super + (step.packs.super or 0)
    end
    if #got > 0 then names[#names + 1] = entry.name end
  end
  if #names > 0 then
    say("Dungeon mastery for " .. table.concat(names, ", ") .. " (" .. words({ coins = coins, packs = { jumbo = jumbo, super = super } }) .. ")")
    if RG.ArcadeRefresh then RG.ArcadeRefresh(true) end
  end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_LEVEL_UP" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, arg1)
  if event == "PLAYER_LEVEL_UP" and (tonumber(arg1) or level()) < MAX_LEVEL then return end
  -- (after the other login rewards, and never under a loading screen: statistics are asked once the world is there)
  C_Timer.After(9, function()
    local function go() pcall(DW.retro) end
    if RG.WhenWorldReady then RG.WhenWorldReady(go) else go() end
  end)
end)

-- ---------------------------------------------------------------------------
-- Cards > Today > Dungeon week: the week at a glance (Arcade.lua hands over its page's drawing tools)
-- ---------------------------------------------------------------------------
local GOLDC, GREENC, PURPLEC = { 1, 0.82, 0.4 }, { 0.48, 0.88, 0.54 }, { 0.75, 0.62, 1 }
function DW.view(p)
  local s = DW.status()
  if not s then return end
  local f = s.featured
  if level() < MAX_LEVEL then
    p.pgBox(1, 192, 92, "Level 60 dungeon rewards",
      "These begin at level 60: a dungeon of the week, a weekly tour, and rewards for final bosses, guild runs and mastery.\nClears you make on the way already count toward mastery.")
  else
    p.pgBox(1, 192, 76, "Dungeon of the week: " .. f.name,
      s.featuredDone and "|cff7be08aDone this week.|r A new dungeon comes with the weekly reset."
      or ("Your first clear this week: " .. DW.short(PAY.featured) .. "."), s.featuredDone and GREENC or GOLDC)
  end
  p.pgHead(1, 278, "Dungeon tour", "resets with the week")
  local nxt = s.next
  p.pgBar(1, 304, "Different level 60 dungeons cleared this week", s.tour .. " / " .. PAY.tour[#PAY.tour].at, s.tour / PAY.tour[#PAY.tour].at, nxt and GOLDC or GREENC)
  local steps = {}
  for _, step in ipairs(PAY.tour) do
    local got = s.tour >= step.at
    steps[#steps + 1] = (got and "|cff7be08a" or "") .. step.at .. " dungeons: " .. DW.short(step) .. (got and "  (earned)|r" or "")
  end
  p.pgBox(2, 346, 74, "", table.concat(steps, "\n"))
  p.pgHead(2, 428, "Each day")
  local finals = 0
  for _ in pairs(s.finals or {}) do finals = finals + 1 end
  p.pgBar(2, 452, "Final boss of a cleared run: " .. DW.short(PAY.final) .. ", once a dungeon", finals .. " today", finals > 0 and 1 or 0, finals > 0 and GREENC or GOLDC, 32)
  p.pgBar(3, 486, "Guild run, " .. PAY.guild.mates .. "+ guildmates with you: " .. DW.short(PAY.guild), s.guild .. " / " .. PAY.guild.day, s.guild / PAY.guild.day, s.guild >= PAY.guild.day and GREENC or GOLDC, 32)
  local m = {}
  for _, step in ipairs(PAY.mastery) do m[#m + 1] = tostring(step.at) end
  p.pgHead(3, 526, "Mastery", "clears of one dungeon: " .. table.concat(m, ", "))
  local colW = math.floor((p.PGW - 2 * 18) / 3)
  for i, d in ipairs(LIST) do
    local n, step = DW.mastery(d.name)
    local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
    p.pgKV(i, p.PGX + col * (colW + 18), 548 + row * 25, colW, (d.name:gsub("Blackrock Spire", "Spire"):gsub("^The ", "")),
      step and (n .. " / " .. step.at) or "|cff7be08adone|r", step and math.min(1, n / step.at) or 1)
  end
end

--- Open the cards on the dungeon week.
function DW.open()
  if RG.ShowArcade then RG.ShowArcade() end
  if RG.ArcadeView then RG.ArcadeView.mode, RG.ArcadeView.todaySub = "today", "dungeons" end
  if RG.ArcadeRefresh then RG.ArcadeRefresh(true) end
end
--- A dungeon's own line: its mastery and today's final boss ("Mastery 2 of 5 clears · final boss: 15 coins and a Jumbo Pack")
function DW.lineFor(name)
  local s = DW.status()
  if not (s and BY[name]) then return nil end
  local n, step = DW.mastery(name)
  local m = step and ("Mastery " .. n .. " of " .. step.at .. " clears: " .. DW.short(step)) or "Mastery complete"
  local f = s.finals[name] and "Final boss: earned today" or ("Final boss: " .. DW.short(PAY.final))
  return m .. "  \194\183  " .. f
end
