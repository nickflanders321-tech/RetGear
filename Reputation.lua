-- Waypath+ Reputation: what the Reputation pages read (RepPage.lua draws them). The user's ask of 2026-12-29: your
-- standings, what each standing gives and how to earn it; for the supply faction (Durotar Supply and Logistics /
-- Azeroth Commerce Authority) the Craftsman's Writs you haven't done, the best stops first, and the Waylaid Crates by
-- what a Merchant's Favor costs.
--   Writs: each is a one-time quest (the December 8 hotfix), so the game's completed flag says which are done. They are
--   Objectives.lua's "Craftsman's Writ: <item>" quests: `e` is who takes it, `br` the writ and the item to hand in,
--   `r` the level (10 Journeyman, 20 Expert, 35 Artisan: 175 / 225 / 300 reputation).
--   Crates: Waylaid.lua's bundles; favor by tier and by gathered or crafted goods (the user's table, 2026-12-29, as
--   timesaver.gg and expcarry.com list it). A filled crate gives favor only; with a Forged Delivery Receipt on it
--   (15 favor from the camp's Uncertified Scribe, from Friendly) it gives 50 reputation (Wowhead news, 2 December 2026).
--   Favor rewards and their standings: method.gg's two guides (3 November 2026).
--   Every other faction's rewards (the user's ask, 2026-12-30): RepRewards.lua (tools/reps/gen.py), sorted here for this
--   character: what your class can wear and the recipes of your professions, the rest as a count.
local _, RG = ...
local R = {}
RG.Rep = R
local floor, max, min = math.floor, math.max, math.min

R.SUPPLY = {
  Horde = { id = 2587, name = "Durotar Supply and Logistics", zone = "The Barrens",
    camp = { 1413, 50.1, 29.4, "Dokimi" }, scribe = { 1413, 49.8, 30.0, "Kurvelk Shadowhoof" }, hired = 100361, special = 100363 },
  Alliance = { id = 2586, name = "Azeroth Commerce Authority", zone = "Redridge Mountains",
    camp = { 1433, 9.7, 70.9, "Marcy Baker" }, scribe = { 1433, 9.2, 76.4, "Dianne Softstep" }, hired = 100360, special = 100362 },
}
function R.supply() return R.SUPPLY[RG.PLAYER_FACTION == "Alliance" and "Alliance" or "Horde"] end

-- ---------------------------------------------------------------------------
-- Standings
-- ---------------------------------------------------------------------------
local STAND = { { -42000, "Hated" }, { -6000, "Hostile" }, { -3000, "Unfriendly" }, { 0, "Neutral" }, { 3000, "Friendly" },
  { 9000, "Honored" }, { 21000, "Revered" }, { 42000, "Exalted" } }
R.STAND = STAND
--- a standing from its points (0 = the start of Neutral): index 1-8, name, where it starts, where the next starts and
--- the next one's name (nil at Exalted)
function R.standing(value)
  value = value or 0
  local at = 1
  for i, s in ipairs(STAND) do if value >= s[1] then at = i end end
  local nx = STAND[at + 1]
  return at, STAND[at][2], STAND[at][1], nx and nx[1] or nil, nx and nx[2] or nil
end
function R.standingAt(name) for i, s in ipairs(STAND) do if s[2] == name then return i, s[1] end end end

-- what the supply faction's standings give (index into STAND)
R.SUPPLY_GIVES = {
  { 4, "Recipes for 30 to 45 favor" },
  { 5, "Recipes for 60 to 180 favor, the reagent bags, Forged Delivery Receipts" },
  { 6, "The top recipes and the Advertising License, 1,200 favor" },
  { 7, "Packmule Treat, 1,500 favor" },
  { 8, "The pack mount, 6,000 favor, and the tabard, 200 favor" },
}
-- what Merchant's Favor buys besides recipes: { name, favor, standing it needs (index into STAND) or nil }
R.FAVOR_REWARDS = {
  { "Forged Delivery Receipt", 15, 5 },
  { "Tabard", 200, 8 },
  { "Profession Certification", 1000, nil },
  { "Advertising License", 1200, 6 },
  { "Packmule Treat", 1500, 7 },
  { "Pack mount", 6000, 8 },
}

-- the factions the game lists: { { name, value, id, group (the header it's under) }, ... }. What's under a header you
-- folded in the game's own Reputation window isn't listed (never opened from here: that would change that window).
function R.factions()
  local out, header = {}, nil
  local get = C_Reputation and C_Reputation.GetFactionDataByIndex
  local num = (C_Reputation and C_Reputation.GetNumFactions) or GetNumFactions
  local n = 0
  if num then local ok, v = pcall(num); if ok and type(v) == "number" then n = v end end
  for i = 1, n do
    local name, value, id, isHeader, hasRep
    if get then
      local ok, f = pcall(get, i)
      if ok and type(f) == "table" then name, value, id, isHeader, hasRep = f.name, f.currentStanding, f.factionID, f.isHeader, f.isHeaderWithRep end
    elseif GetFactionInfo then
      local ok, a, _, _, _, _, v, _, _, h, _, hr, _, _, fi = pcall(GetFactionInfo, i)
      if ok then name, value, id, isHeader, hasRep = a, v, fi, h, hr end
    end
    if isHeader and not hasRep then header = name
    elseif name and type(value) == "number" then out[#out + 1] = { name = name, value = value, id = id, group = header } end
  end
  -- the supply faction, when the list hasn't got it (not met yet, or under a folded header)
  local sup = R.supply()
  local has = false
  for _, f in ipairs(out) do if f.id == sup.id or f.name == sup.name then has = true; f.supply = true end end
  if not has then
    local v = RG.TierStanding and RG.TierStanding(sup.id)
    table.insert(out, 1, { name = sup.name, value = v or 0, id = sup.id, supply = true, unmet = v == nil })
  end
  return out
end

local function done(q) return (RG.QuestDone and RG.QuestDone(q)) or false end
local function onQuest(q) return C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(q) or false end
local function level() return (UnitLevel and UnitLevel("player")) or 60 end
local function price(id) if not (id and RG.Price and RG.db and RG.db.prices) then return nil end return (RG.Price(id)) end

-- ---------------------------------------------------------------------------
-- What the other factions' standings give
-- ---------------------------------------------------------------------------
-- The cities, by hand (they sell no items for a standing): 10% off at Honored, the one discount that's confirmed (Blizzard's
-- hotfix of 19 November names it for riding training; guides disagree on more at Revered and Exalted), and their mounts
-- for other races at Exalted (games.gg's reputation guide, 26 December 2026).
local CITIES = { [76] = { "Orc", "wolves" }, [530] = { "Troll", "raptors" }, [81] = { "Tauren", "kodos" }, [68] = { "Scourge", "skeletal horses" },
  [72] = { "Human", "horses" }, [47] = { "Dwarf", "rams" }, [54] = { "Gnome", "mechanostriders" }, [69] = { "NightElf", "sabers" } }
local CLASS_BIT = { WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16, SHAMAN = 64, MAGE = 128, WARLOCK = 256, DRUID = 1024 }
local function hasBit(mask, bit) return floor(mask / bit) % 2 == 1 end

-- can your class use it? Armor counts in the heaviest kind you wear at that level: a warrior isn't shown the cloth.
local function forClass(id, lvl, mask)
  local bit = CLASS_BIT[RG.PLAYER_CLASS or ""]
  if mask and bit and not hasBit(mask, bit) then return false end
  if not GetItemInfoInstant then return true end
  local _, _, _, loc, _, class, sub = GetItemInfoInstant(id)
  if class == 6 or class == 11 then return RG.PLAYER_CLASS == "HUNTER" end   -- ammunition and quivers
  if class ~= 2 and class ~= 4 then return true end
  if class == 4 and sub == 5 then return true end   -- (for looks only: the goblin towns' hats)
  if class == 4 and sub and sub >= 1 and sub <= 4 and loc ~= "INVTYPE_CLOAK" then
    local C = RG.ActiveClass
    local best
    for kind, from in pairs((C and C.armor) or {}) do if from <= max(level(), lvl or 0) and (not best or kind > best) then best = kind end end
    return best == nil or sub == best
  end
  return RG.CanUse(id) and true or false
end

local gives, givesKey = {}, nil
--- what a faction gives you, by standing: { [5 to 8] = { list, others = pieces for other classes, recipes = recipes for
--- professions you don't have, profs = { those professions } } }, or nil when nothing is known. list: { id, name, quality,
--- level (it needs), prof (a recipe's), recipe (what it teaches) }, your gear first, then what anyone can use, then your
--- recipes; a city's are { text }. A piece sold for several levels is the one for yours.
function R.rewards(id)
  if not id then return nil end
  local lvl = level()
  local profs = (RG.Professions and RG.Professions()) or {}
  local names = {}
  for p in pairs(profs) do names[#names + 1] = p end
  table.sort(names)
  local key = (RG.PLAYER_CLASS or "") .. lvl .. table.concat(names, ",")
  if key ~= givesKey then gives, givesKey = {}, key end
  if gives[id] ~= nil then return gives[id] or nil end
  local out
  local city = CITIES[id]
  if city then
    out = { [6] = { list = { { text = "10% off its vendors, class training, riding and mounts" } } } }
    if city[1] ~= RG.PLAYER_RACE then out[8] = { list = { { text = "Its mounts: " .. city[2] } } } end
  end
  local data = RG.REP_REWARDS and RG.REP_REWARDS[id]
  for st = 5, 8 do
    if data and data[st] then
      local g = { list = {}, others = 0, recipes = 0, profs = {} }
      local byName, otherSeen = {}, {}
      for line in data[st]:gmatch("[^|]+") do
        local iid, q, need, mask, prof, name = line:match("^(%d+);(%d*);(%d*);(%d*);([^;]*);(.*)$")
        iid, need, mask = tonumber(iid), tonumber(need), tonumber(mask)
        if prof ~= "" then
          if profs[prof] then
            g.list[#g.list + 1] = { id = iid, name = name, quality = tonumber(q), prof = prof, recipe = name:gsub("^%a+: ", ""), kind = 3 }
          else
            g.recipes = g.recipes + 1
            if not g.profs[prof] then g.profs[prof] = true; g.profs[#g.profs + 1] = prof end
          end
        elseif not forClass(iid, need, mask) then
          if not otherSeen[name] then otherSeen[name] = true; g.others = g.others + 1 end
        else
          local had = byName[name]
          local hl, nl = had and had.level or 0, need or 0
          -- (the same piece for several levels: the highest you can wear, else the lowest)
          if not had then
            local class = GetItemInfoInstant and select(6, GetItemInfoInstant(iid))
            had = { id = iid, name = name, quality = tonumber(q), level = need, kind = (class == 2 or class == 4) and 1 or 2 }
            byName[name] = had
            g.list[#g.list + 1] = had
          elseif (nl <= lvl and (hl > lvl or nl > hl)) or (nl > lvl and hl > lvl and nl < hl) then
            had.id, had.level, had.quality = iid, need, tonumber(q)
          end
        end
      end
      table.sort(g.profs)
      table.sort(g.list, function(a, b)
        if a.kind ~= b.kind then return a.kind < b.kind end
        if (a.quality or 0) ~= (b.quality or 0) then return (a.quality or 0) > (b.quality or 0) end
        return a.name < b.name
      end)
      out = out or {}
      out[st] = g
    end
  end
  gives[id] = out or false
  return out
end

--- the next standing that gives you something: its index and its list (R.rewards), or nil
function R.nextReward(id, value)
  local g = R.rewards(id)
  if not g then return nil end
  for st = (R.standing(value)) + 1, 8 do
    if g[st] and #g[st].list > 0 then return st, g[st].list end
  end
end

-- ---------------------------------------------------------------------------
-- Craftsman's Writs
-- ---------------------------------------------------------------------------
local WRIT_REP = { [10] = 175, [20] = 225, [35] = 300 }
local WRIT_TIER = { [10] = "Journeyman", [20] = "Expert", [35] = "Artisan" }
local writs, watched
local function buildWrits()
  writs, watched = {}, {}
  for id, d in pairs(RG.QDATA or {}) do
    local item = d.n and d.n:match("^Craftsman's Writ: (.+)$")
    if item and d.e and d.br and d.br[1] then
      local o = d.o and d.o[1]
      local iid = (d.br[2] and d.br[2][1]) or (o and o[1] == "i" and o[6]) or nil
      local rec = RG.RECIPES and RG.RECIPES[item]
      local w = { q = id, item = item, writ = d.br[1][1], iid = iid, count = (d.br[2] and d.br[2][2]) or 1, level = d.r or 10,
        rep = WRIT_REP[d.r or 10] or 175, tier = WRIT_TIER[d.r or 10] or "Journeyman",
        map = d.e[1], x = d.e[2], y = d.e[3], npc = d.e[4], prof = rec and rec.p or nil }
      writs[#writs + 1] = w
      watched[w.writ] = true
      if iid then watched[iid] = true end
    end
  end
  table.sort(writs, function(a, b) return a.q < b.q end)
  for cid, c in pairs(RG.WAYLAID or {}) do
    watched[cid] = true
    for _, m in ipairs(c[2]) do watched[m[1]] = true end
  end
end
--- the price scan watches every writ, every item a writ asks for, every crate and what fills it (Auction.lua)
-- (the lists are built a moment after login, never inside a scan: going through every quest there was a long frame)
function RG.RepWatched(id) return (watched and watched[id]) or false end
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
  if not (C_Timer and C_Timer.After) then return end
  C_Timer.After(3, function() if not writs and RG.db and not (RG.CardsOnly and RG.CardsOnly()) then pcall(buildWrits) end end)
end)

-- what making it yourself costs, when you know the recipe: its materials at what each costs you
local function craftCost(w)
  local rec = RG.RECIPES and RG.RECIPES[w.item]
  if not (rec and rec.r and RG.RecipeKnown and RG.MatUnitCost) then return nil end
  if RG.RecipeKnown(w.item, rec.p) ~= true then return nil end
  local total = 0
  for _, m in ipairs(rec.r) do
    local c = RG.MatUnitCost(m[1])
    if not c then return nil end
    total = total + c * m[2]
  end
  return floor(total / max(1, rec.y or 1) * w.count + 0.5)
end

--- every writ with how it stands now: done, hasWrit, hasItem, writCost, itemCost (0 when you have it, nil when no
--- price is known), make (cheaper made than bought), cost (both, or nil)
local keptAt, kept
function R.writs()
  local now = GetTime and GetTime() or 0
  if kept and keptAt == now then return kept end
  if not writs then buildWrits() end
  for _, w in ipairs(writs) do
    w.done = done(w.q)
    w.hasWrit = onQuest(w.q) or RG.ItemCount(w.writ, true) > 0
    w.hasItem = w.iid ~= nil and RG.ItemCount(w.iid, true) >= w.count
    w.writCost = w.hasWrit and 0 or price(w.writ)
    local ah = w.iid and price(w.iid)
    ah = ah and ah * w.count or nil
    local craft = (not w.hasItem) and craftCost(w) or nil
    w.make = craft ~= nil and (ah == nil or craft <= ah)
    w.itemCost = w.hasItem and 0 or (w.make and craft) or ah
    w.cost = (w.writCost and w.itemCost) and (w.writCost + w.itemCost) or nil
  end
  kept, keptAt = writs, now
  return writs
end

--- the writs by who takes them, the best stop first: { { key, npc, map, x, y, zone, writs (all of its writs),
--- left (the ones to do now), rep, cost (nil when a price is missing), per (copper per 100 reputation) }, ... },
--- then how many writs are done, how many there are, and the stops for a later level.
--- A stop is better the less a point of reputation costs there; each further writ at the same stop counts a tenth
--- in its favour (one trip, more of them).
function R.stops()
  local lvl = level()
  local by, list, later, nDone, nAll = {}, {}, {}, 0, 0
  for _, w in ipairs(R.writs()) do
    nAll = nAll + 1
    if w.done then nDone = nDone + 1 end
    local key = w.npc .. "@" .. w.map
    local s = by[key]
    if not s then
      s = { key = key, npc = w.npc, map = w.map, x = w.x, y = w.y, zone = (RG.MapZone and RG.MapZone(w.map)) or "", writs = {}, left = {}, wait = {}, rep = 0, cost = 0 }
      by[key] = s
    end
    s.writs[#s.writs + 1] = w
    if not w.done then
      if w.level <= lvl then
        s.left[#s.left + 1] = w
        s.rep = s.rep + w.rep
        if s.cost and w.cost then s.cost = s.cost + w.cost else s.cost = nil end
      else s.wait[#s.wait + 1] = w end
    end
  end
  for _, s in pairs(by) do
    if #s.left > 0 then
      s.per = s.cost and floor(s.cost * 100 / s.rep + 0.5) or nil
      s.score = s.per and s.per / (1 + 0.1 * (#s.left - 1)) or nil
      list[#list + 1] = s
    elseif #s.wait > 0 then later[#later + 1] = s end
  end
  table.sort(list, function(a, b)
    if (a.score ~= nil) ~= (b.score ~= nil) then return a.score ~= nil end
    if a.score and a.score ~= b.score then return a.score < b.score end
    if #a.left ~= #b.left then return #a.left > #b.left end
    return a.key < b.key
  end)
  table.sort(later, function(a, b)
    if a.wait[1].level ~= b.wait[1].level then return a.wait[1].level < b.wait[1].level end
    return a.key < b.key
  end)
  return list, nDone, nAll, later
end

-- ---------------------------------------------------------------------------
-- Waylaid Crates
-- ---------------------------------------------------------------------------
local TIERS = { "Apprentice", "Journeyman", "Expert", "Artisan" }
local TIER_LEVEL = { Apprentice = 10, Journeyman = 10, Expert = 20, Artisan = 35 }
local FAVOR = { Apprentice = { 5, 10 }, Journeyman = { 10, 20 }, Expert = { 15, 30 }, Artisan = { 20, 40 } }
R.RECEIPT_FAVOR, R.RECEIPT_REP = 15, 50
local function crateKind(name)
  local tier
  for _, t in ipairs(TIERS) do if name:find(t, 1, true) then tier = t end end
  local crafted = name:find("Fabrics$") or name:find("Ingots$") or name:find("Parts$")
  return tier, crafted and true or false
end
--- every crate: { id, name, tier, crafted, favor, level, have (in bags and bank), opts (RG.WaylaidOptions: its
--- bundles, the cheapest to finish first), fill (what the cheapest still costs, 0 when you have it all, nil with no
--- price), crate (0 when you have one, else its price), cost, per (copper per favor) }, the cheapest favor first;
--- the ones you carry come first in their own list. Returns mine, others, later (above your level).
function R.crates()
  local lvl = level()
  local mine, others, later = {}, {}, {}
  for cid, c in pairs(RG.WAYLAID or {}) do
    local tier, crafted = crateKind(c[1])
    if tier then
      local e = { id = cid, name = c[1], tier = tier, crafted = crafted, favor = FAVOR[tier][crafted and 2 or 1], level = TIER_LEVEL[tier] }
      e.have = RG.ItemCount(cid, true)
      e.opts = RG.WaylaidOptions and RG.WaylaidOptions(cid) or {}
      e.fill = e.opts[1] and e.opts[1].cost or nil
      e.crate = e.have > 0 and 0 or price(cid)
      e.cost = (e.fill and e.crate) and (e.fill + e.crate) or nil
      e.per = e.cost and floor(e.cost / e.favor + 0.5) or nil
      if e.have > 0 then mine[#mine + 1] = e elseif e.level > lvl then later[#later + 1] = e else others[#others + 1] = e end
    end
  end
  local function order(a, b)
    if (a.per ~= nil) ~= (b.per ~= nil) then return a.per ~= nil end
    if a.per and a.per ~= b.per then return a.per < b.per end
    if a.favor ~= b.favor then return a.favor > b.favor end
    return a.name < b.name
  end
  table.sort(mine, order); table.sort(others, order); table.sort(later, order)
  return mine, others, later
end

--- how much Merchant's Favor you hold, or nil when the game doesn't list it
function R.favor()
  for _, c in ipairs(RG.Currencies and RG.Currencies() or {}) do
    if c[1] == "Merchant's Favor" then return c[2] or 0 end
  end
  return nil
end
