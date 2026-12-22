-- Waypath+ gear goals: what the Gear Guide works toward (the Gear redesign canvas, "Best in slot and tier sets"; the
-- user's picks of 2026-12-03: one Best in Slot tab with its sets under it, the character sheet, a tab a tier, and the
-- tracker's "Going for:" line).
--   * Best in slot, Pre-raid (Gear > Best in Slot): a piece for every slot. Waypath+'s pick is wowsims/forever's set for
--     the spec picked there (your main spec at first), its raid pieces left out; a spec wowsims has no set for gets the
--     best-scored piece the gear lists have from level 50 to 60, outside raids. You can put any item in any slot instead
--     (your pick): it is that slot's best in slot everywhere, and Reset puts Waypath+'s back.
--   * Your own goal sets (for the raids): named, filled a slot at a time. A slot you leave empty stays empty: nothing is
--     suggested there (the user's call, 2026-12-03).
--   * Your class's tier sets (Gear > Tier Sets, RG.TierList).
--   * The goal (the tracker's "Going for:" line): Upgrades now (the best you can get now in each slot, the Gear Guide as
--     it always was), Pre-raid, a tier set or one of your sets. Per character.
-- Whatever the goal, a slot where you wear its best in slot (your pick, else Waypath+'s) gets no more suggestions.
local _, RG = ...
local GOLD, GREY = RG.COLORS.GOLD, RG.COLORS.GREY

-- the slots in the Gear Guide's order (weapons, then head to toe), and the pairs
local ORDER = { 16, 17, 18, 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14 }
RG.GOAL_SLOTS = ORDER
local PAIR = { [11] = 12, [12] = 11, [13] = 14, [14] = 13 }
local NAME = { [1] = "Head", [2] = "Neck", [3] = "Shoulder", [15] = "Back", [5] = "Chest", [9] = "Wrist", [10] = "Hands", [6] = "Waist",
  [7] = "Legs", [8] = "Feet", [11] = "Ring 1", [12] = "Ring 2", [13] = "Trinket 1", [14] = "Trinket 2", [16] = "Main Hand", [17] = "Off Hand", [18] = "Ranged" }
-- the gear lists' word for a slot (16 and 18 depend on the weapon and the class)
local LIST_SLOT = { [1] = "Head", [2] = "Neck", [3] = "Shoulder", [15] = "Back", [5] = "Chest", [9] = "Wrist", [10] = "Hands", [6] = "Waist",
  [7] = "Legs", [8] = "Feet", [11] = "Ring", [12] = "Ring", [13] = "Trinket", [14] = "Trinket", [17] = "Off Hand" }
-- the slots an item can go in, by where the game says it's worn
local LOC = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CLOAK = { 15 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
  INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 },
  INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPON = { 16, 17 },
  INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
  INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}
-- (classes that can hold a one-hander in the off hand)
local DUAL = { WARRIOR = true, ROGUE = true, HUNTER = true }

local function equipLoc(id)
  local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if not (f and id) then return nil end
  local ok, _, _, _, loc = pcall(f, id)
  return ok and loc or nil
end
local function idOf(x)
  if type(x) == "number" then return x end
  if type(x) == "string" then return tonumber(x:match("item:(%d+)") or x:match("^%s*(%d+)%s*$")) end
  return nil
end
RG.GoalItemId = idOf

-- (the gear lists' slot word, for an item the game hasn't told us about yet)
local BY_WORD = { Head = { 1 }, Neck = { 2 }, Shoulder = { 3 }, Back = { 15 }, Chest = { 5 }, Wrist = { 9 }, Hands = { 10 }, Waist = { 6 },
  Legs = { 7 }, Feet = { 8 }, Ring = { 11, 12 }, Trinket = { 13, 14 }, ["2H"] = { 16 }, ["Main Hand"] = { 16, 17 }, ["Off Hand"] = { 17 },
  Ranged = { 18 }, Relic = { 18 } }
--- the slots a kind of item can go in (by GetItemInfoInstant's equip location: empty, it isn't worn)
function RG.GoalSlotsForLoc(loc)
  if loc == "INVTYPE_WEAPON" and not DUAL[RG.PLAYER_CLASS or ""] then return { 16 } end
  return loc and LOC[loc] or {}
end
--- the slots an item can go in (empty: it isn't worn)
function RG.GoalSlotsFor(id)
  local loc = equipLoc(id)
  -- (the item index knows every piece, for when the game doesn't say)
  if not (loc and LOC[loc]) and id and RG.IndexEntry then
    local e = RG.IndexEntry(id)
    if e and e.loc then loc = e.loc end
  end
  local s = loc and LOC[loc]
  if not s then
    local g = id and RG.ItemSourceEntry and RG.ItemSourceEntry(id)
    s = g and BY_WORD[g.slot or ""]
    if not s then return {} end
    loc = (g.slot == "Main Hand") and "INVTYPE_WEAPON" or nil
  end
  if loc == "INVTYPE_WEAPON" and not DUAL[RG.PLAYER_CLASS or ""] then return { 16 } end
  return s
end
local function fits(id, inv)
  for _, s in ipairs(RG.GoalSlotsFor(id)) do if s == inv then return true end end
  return false
end
local function twoHand(id) return id and equipLoc(id) == "INVTYPE_2HWEAPON" or false end
RG.GoalIsTwoHand = twoHand

-- what a slot is called: the weapon slot by what goes there, the ranged slot by what the class puts in it
local function slotName(inv, id)
  if inv == 16 then
    if id and twoHand(id) then return "Two-hand" end
    return "Main Hand"
  end
  if inv == 18 then
    if RG.ActiveClass and RG.ActiveClass.relic then return "Relic" end
    return RG.WEAPON_MODEL == "caster" and "Wand" or "Ranged"
  end
  return NAME[inv] or ""
end
RG.GoalSlotName = slotName
-- the gear lists' word for a slot
local function listSlot(inv)
  if inv == 16 then return RG.GuideSlotFor and RG.GuideSlotFor(16) or "2H" end
  if inv == 18 then return (RG.ActiveClass and RG.ActiveClass.relic) and "Relic" or "Ranged" end
  return LIST_SLOT[inv]
end

local function db() return RG.db end
local stamp = 0
--- after a pick, a set or the goal changes: every list that reads them picks the change up
local function changed()
  stamp = stamp + 1
  if RG.GearStatusInvalidate then RG.GearStatusInvalidate() end
  if RG.GearErrandsReset then RG.GearErrandsReset() end
  if RG.RefreshTracker then RG.RefreshTracker() end
  if RG.RefreshUI then RG.RefreshUI() end
end
RG.GoalsChanged = changed
function RG.GoalStamp() return stamp end

-- ---------------------------------------------------------------------------
-- Waypath+'s best in slot
-- ---------------------------------------------------------------------------
local function mainKey() local m = RG.MainSpec and RG.MainSpec(); return m and m.key end
--- the spec whose set Waypath+'s picks come from: the one picked on the Best in Slot tab, else your main spec
function RG.BisSpecKey()
  local k = db() and db().bisSpec
  if k and RG.BisList and RG.BisList(k) then return k end
  return mainKey()
end
--- your class's specs that wowsims/forever has a set for
function RG.BisSpecs()
  local out = {}
  for _, s in ipairs(RG.SpecList and RG.SpecList() or {}) do if RG.BisList and RG.BisList(s.key) then out[#out + 1] = s end end
  return out
end
function RG.SetBisSpec(key)
  if not db() then return end
  db().bisSpec = (key ~= mainKey()) and key or nil
  changed()
end

local function isRaid(g) return g.how == "Raid" or (RG.RaidEntry and RG.RaidEntry(g.id) ~= nil) or false end
-- can it be in the set? (a piece for another weapon setup, a raid piece, another class's piece or one that needs a
-- profession you don't have are left out)
local function usable(g, setup)
  if not (g.id and g.slot) or g.tip then return false end
  if g.ws and setup and g.ws ~= setup then return false end
  if isRaid(g) then return false end
  local _, link = RG.ItemInfo(g.id)
  if link then
    if RG.ClassAllows and not RG.ClassAllows(link) then return false end
    if RG.SkillAllows and not RG.SkillAllows(link) then return false end
  end
  return true
end
local wb, wbKey, wbT, wbSpare, wbSource
--- { [slot] = gear list entry }: Waypath+'s pick for each slot, the off hand that goes with a one-hander you pick when
--- its pick is a two-hander, and where the picks come from ("wowsims" or "lists")
function RG.WaypathBis()
  local key = RG.BisSpecKey()
  local setup = RG.WeaponSetup and RG.WeaponSetup() or nil
  local ck = tostring(RG.PLAYER_CLASS) .. ":" .. tostring(key) .. ":" .. tostring(setup) .. ":" .. tostring(RG.guideBuilt or 0) .. ":" .. tostring(UnitLevel and UnitLevel("player") or 0)
  local now = GetTime and GetTime() or 0
  if wb and wbKey == ck and now - wbT < 600 then return wb, wbSpare, wbSource end
  local by, filler = {}, {}
  local function add(g, fill)
    if not usable(g, setup) then return end
    local l = by[g.slot] or {}
    by[g.slot] = l
    for _, x in ipairs(l) do if x.id == g.id then return end end
    l[#l + 1] = g
    if fill then filler[g] = true end
  end
  local list = key and RG.BisList and RG.BisList(key)
  local source = list and "wowsims" or "lists"
  local function fromLists(only)
    -- (the spec's own list where it isn't your main spec's, else the guide's)
    local own = key and key ~= mainKey() and (((RG.SPEC_GEAR or {})[RG.PLAYER_CLASS or ""] or {})[key])
    for _, l in ipairs(own and { own } or { RG.GUIDE or {}, RG.GUIDE_ALT or {} }) do
      for _, g in ipairs(l) do
        if (g.lvl or 0) >= 50 and (g.lvl or 0) <= 60 and (not only or only[g.slot]) then add(g, only ~= nil) end
      end
    end
  end
  if list then
    for _, g in ipairs(list) do add(g) end
    -- a slot the set's pieces don't fill (a piece of it the lists have no source for: a random-enchant world drop like
    -- Shadow's Master's Leggings) gets the lists' best, as a spec with no set has it
    local need, any = {}, false
    for _, gs in ipairs({ "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet" }) do
      if not by[gs] then need[gs], any = true, true end
    end
    if #(by.Ring or {}) < 2 then need.Ring, any = true, true end
    if #(by.Trinket or {}) < 2 then need.Trinket, any = true, true end
    if not (by["2H"] or by["Main Hand"]) then need["2H"], need["Main Hand"], need["Off Hand"], any = true, true, true, true end
    if not (by.Ranged or by.Relic) then need.Ranged, need.Relic, any = true, true, true end
    if any then fromLists(need) end
  else
    fromLists()
  end
  -- (the set's own pieces first: a ring or trinket from the lists only takes the place the set leaves)
  for _, l in pairs(by) do
    table.sort(l, function(a, b)
      if (filler[a] or false) ~= (filler[b] or false) then return not filler[a] end
      if (a.score or 0) ~= (b.score or 0) then return (a.score or 0) > (b.score or 0) end
      return a.id < b.id
    end)
  end
  local out = {}
  for inv, gs in pairs(LIST_SLOT) do
    if gs ~= "Ring" and gs ~= "Trinket" and gs ~= "Off Hand" and by[gs] then out[inv] = by[gs][1] end
  end
  if by.Ring then out[11], out[12] = by.Ring[1], by.Ring[2] end
  if by.Trinket then out[13], out[14] = by.Trinket[1], by.Trinket[2] end
  -- weapons: a two-hander, or a main hand and an off hand, whichever scores more
  local two = by["2H"] and by["2H"][1]
  local mh = by["Main Hand"] and by["Main Hand"][1]
  local oh = by["Off Hand"] and by["Off Hand"][1]
  if not oh and DUAL[RG.PLAYER_CLASS or ""] and by["Main Hand"] then oh = by["Main Hand"][2] end
  local spare
  if two and (not mh or (two.score or 0) >= (mh.score or 0) + (oh and oh.score or 0)) then out[16], spare = two, oh
  else out[16], out[17] = mh, oh end
  local rs = (RG.ActiveClass and RG.ActiveClass.relic) and "Relic" or "Ranged"
  out[18] = (by[rs] and by[rs][1]) or (by.Ranged and by.Ranged[1]) or nil
  wb, wbKey, wbT, wbSpare, wbSource = out, ck, now, spare, source
  return out, spare, source
end
function RG.WaypathBisReset() wb = nil end

-- ---------------------------------------------------------------------------
-- What a slot holds: Pre-raid (your picks over Waypath+'s), a set, a tier
-- ---------------------------------------------------------------------------
local function picks() return (db() and db().bisPicks) or {} end
function RG.BisPick(inv) return picks()[inv] end
function RG.BisPickCount() local n = 0; for _ in pairs(picks()) do n = n + 1 end; return n end
--- Pre-raid's piece for a slot: its item ID, its gear list entry (nil for one the lists don't have), whether it's your
--- pick, and (no piece) why: "twohand" (the off hand, next to a two-hander), "open" (nothing picked yet) or "none"
function RG.BisTarget(inv)
  local p = picks()[inv]
  if inv == 17 then
    local mid = RG.BisTarget(16)
    if mid and twoHand(mid) then return nil, nil, false, "twohand" end
    if p then return p, RG.ItemSourceEntry and RG.ItemSourceEntry(p) or nil, true end
    local out, spare = RG.WaypathBis()
    local g = out[17] or spare
    if g then return g.id, g, false end
    return nil, nil, false, "open"
  end
  if p then return p, RG.ItemSourceEntry and RG.ItemSourceEntry(p) or nil, true end
  local g = (RG.WaypathBis())[inv]
  if g then return g.id, g, false end
  return nil, nil, false, "none"
end

-- ---------------------------------------------------------------------------
-- Raid BiS (Classes/RaidGear.lua RG.RAID_BIS): each spec's best gear once the raids are open, wowsims/forever's raid set
-- where it has one, else Waypath+'s own pick from the spec's weights. Read only: your own picks go in a gear set.
-- ---------------------------------------------------------------------------
--- the specs of your class that have a Raid BiS, in Settings' order
function RG.RaidBisSpecs()
  local out, all = {}, (RG.RAID_BIS or {})[RG.PLAYER_CLASS or ""] or {}
  for _, sp in ipairs(RG.SpecList and RG.SpecList() or {}) do if all[sp.key] then out[#out + 1] = sp end end
  return out
end
--- the spec whose Raid BiS is shown: the one picked on the tab, else Pre-raid's (your main spec)
function RG.RaidBisSpecKey()
  local all = (RG.RAID_BIS or {})[RG.PLAYER_CLASS or ""] or {}
  local k = db() and db().raidBisSpec
  if k and all[k] then return k end
  k = RG.BisSpecKey and RG.BisSpecKey()
  if k and all[k] then return k end
  local m = RG.MainSpec and RG.MainSpec()
  if m and all[m.key] then return m.key end
  local first = RG.RaidBisSpecs()[1]
  return first and first.key or nil
end
--- the spec's Raid BiS sets (more than one where wowsims has a set for each weapon setup: Dual wield, Two-handed)
function RG.RaidBisSets(key)
  key = key or RG.RaidBisSpecKey()
  return key and ((RG.RAID_BIS or {})[RG.PLAYER_CLASS or ""] or {})[key] or nil
end
--- the set on show: the one picked, else the first
function RG.RaidBisSet()
  local sets = RG.RaidBisSets()
  if not sets then return nil, 0 end
  local i = db() and db().raidBisSet or 1
  if not sets[i] then i = 1 end
  return sets[i], i
end
function RG.SetRaidBis(key, index)
  if not db() then return end
  if key then db().raidBisSpec = key end
  db().raidBisSet = index or nil
  changed()
end
--- the Raid BiS piece for a slot (your side's: the Alliance's own pick where it differs), or nil
function RG.RaidBisTarget(inv)
  local set = RG.RaidBisSet()
  if not set then return nil end
  local id = set.items and set.items[inv]
  if RG.PLAYER_FACTION == "Alliance" and set.a and set.a[inv] ~= nil then id = set.a[inv] end
  if id == 0 then return nil end
  return id
end

local function wornId(inv)
  local l = GetInventoryItemLink and GetInventoryItemLink("player", inv)
  return l and tonumber(l:match("item:(%d+)")) or nil
end
--- where you have an item for a slot: "worn" (there, or in the other slot of a pair), "bags", "bank", or nil
function RG.GoalHave(id, inv)
  if not id then return nil end
  if wornId(inv) == id or (PAIR[inv] and wornId(PAIR[inv]) == id) then return "worn" end
  local bags = RG.ItemCount and RG.ItemCount(id, false) or 0
  if bags > 0 then return "bags" end
  local all = RG.ItemCount and RG.ItemCount(id, true) or 0
  if all > 0 then return "bank" end
  return nil
end

-- your own sets
function RG.GoalSets() return (db() and db().goalSets) or {} end
function RG.GoalSet(id)
  for _, s in ipairs(RG.GoalSets()) do if s.id == id then return s end end
  return nil
end
local function setNamed(name, except)
  for _, s in ipairs(RG.GoalSets()) do if s.name == name and s.id ~= except then return s end end
  return nil
end
--- a new set (named "New set", "New set 2"... unless you give a name), with nothing in it yet
function RG.NewGoalSet(name)
  if not db() then return nil end
  db().goalSets = db().goalSets or {}
  db().goalSetNext = (db().goalSetNext or 0) + 1
  local base = (name and name:match("%S")) and name:gsub("^%s+", ""):gsub("%s+$", "") or "New set"
  local nm, k = base, 1
  while setNamed(nm) do k = k + 1; nm = base .. " " .. k end
  local s = { id = db().goalSetNext, name = nm, items = {} }
  table.insert(db().goalSets, s)
  changed()
  return s
end
function RG.RenameGoalSet(id, name)
  local s = RG.GoalSet(id)
  name = name and name:gsub("^%s+", ""):gsub("%s+$", "")
  if not (s and name and name ~= "") then return false end
  if setNamed(name, id) then return false, "You have a set with that name already." end
  s.name = name
  changed()
  return true
end
function RG.DeleteGoalSet(id)
  local list = RG.GoalSets()
  for i, s in ipairs(list) do
    if s.id == id then
      table.remove(list, i)
      if db().gearGoal == "set:" .. id then db().gearGoal = nil end
      changed()
      return true
    end
  end
  return false
end

-- the table a goal keeps its pieces in: Pre-raid's picks, or a set's items
local function holder(where)
  if where == "pre" then
    if not db() then return nil end
    db().bisPicks = db().bisPicks or {}
    return db().bisPicks
  end
  local s = RG.GoalSet(where)
  return s and s.items or nil
end
--- put an item in a slot of Pre-raid (where = "pre") or of a set (where = its id). A two-hander in the main hand clears
--- the off hand; an off hand next to a two-hander is refused. On Pre-raid, Waypath+'s own pick is no pick of yours.
--- Returns true, or false and why.
function RG.GoalPut(where, inv, item)
  local id = idOf(item)
  if not (id and inv) then return false, "No item." end
  if not fits(id, inv) then return false, "That doesn't go in your " .. slotName(inv) .. "." end
  local h = holder(where)
  if not h then return false, "No set." end
  if inv == 17 then
    local mh = (where == "pre") and RG.BisTarget(16) or h[16]
    if mh and twoHand(mh) then return false, "Your main hand is a two-hander: pick a one-hander for it first." end
  end
  if where == "pre" then
    local own = (inv == 17) and nil or (RG.WaypathBis())[inv]
    if own and own.id == id then h[inv] = nil else h[inv] = id end
  else h[inv] = id end
  if inv == 16 and twoHand(id) then h[17] = nil end
  changed()
  return true
end
--- Pre-raid: back to Waypath+'s pick; a set: the slot is left empty
function RG.GoalClear(where, inv)
  local h = holder(where)
  if h and h[inv] ~= nil then h[inv] = nil; changed() end
end
function RG.GoalClearAll(where)
  local h = holder(where)
  if not h then return end
  for k in pairs(h) do h[k] = nil end
  changed()
end
--- what a set holds in a slot (nil: left empty)
function RG.GoalSetItem(where, inv) local h = holder(where); return h and h[inv] or nil end

-- a tier set by its tier ("Tier 0", "Tier 0.5"...)
local function tierSet(tier)
  for _, s in ipairs(RG.TierList and RG.TierList() or {}) do if s.key == tier then return s end end
  for _, s in ipairs(RG.TierList and RG.TierList() or {}) do if s.tier == tier then return s end end
  return nil
end
RG.GoalTierSet = tierSet
-- a tier set's piece for each slot: the one you have (worn, then bags, then bank), else its first
local RANK = { worn = 1, bags = 2, bank = 3 }
local function tierPieces(set)
  local out = {}
  for _, id in ipairs(set.ids or {}) do
    local slots = RG.GoalSlotsFor(id)
    local inv = slots[1]
    if inv then
      local have = RG.GoalHave(id, inv)
      -- (a Tier 0 piece handed in for its Tier 0.5 piece, which you have, is done: the tracker sends you for it no more)
      if not have and RG.TierUpgradedTo and RG.TierUpgradedTo(id) then have = "worn" end
      local cur = out[inv]
      if not cur or (have and (not cur.have or RANK[have] < RANK[cur.have])) then out[inv] = { id = id, have = have } end
    end
  end
  return out
end

-- ---------------------------------------------------------------------------
-- The goal
-- ---------------------------------------------------------------------------
--- the goal's key: "now" (Upgrades now), "pre", "tier:Tier 0", "set:3"
function RG.GearGoalKey()
  local k = db() and db().gearGoal
  if not k or k == "now" then return "now" end
  if k == "pre" then return k end
  if k == "raid" then return RG.RaidBisSet() and k or "now" end
  local sid = k:match("^set:(%d+)$")
  if sid then return RG.GoalSet(tonumber(sid)) and k or "now" end
  local tier = k:match("^tier:(.+)$")
  if tier then return tierSet(tier) and k or "now" end
  return "now"
end
function RG.SetGearGoal(key)
  if not db() then return end
  db().gearGoal = (key and key ~= "now") and key or nil
  changed()
end

local function entryOf(id) return RG.ItemSourceEntry and RG.ItemSourceEntry(id) or (RG.TierSource and RG.TierSource(id)) or nil end
--- { key, kind = "now" | "pre" | "tier" | "set", name (in the menu), line (the tracker's line), set (a tier's), and
--- for all but "now": targets = { [slot] = { id, g, mine, have } }, have, worn, total, open = { [slot] = why } }
function RG.GearGoalInfo(key)
  key = key or RG.GearGoalKey()
  if key == "now" then return { key = "now", kind = "now", name = "Upgrades now", line = "Upgrades now" } end
  local info = { key = key, targets = {}, have = 0, worn = 0, total = 0, open = {} }
  local function add(inv, id, g, mine, have0)
    local have = have0 or RG.GoalHave(id, inv)
    info.targets[inv] = { id = id, g = g or entryOf(id), mine = mine and true or false, have = have }
    info.total = info.total + 1
    if have then info.have = info.have + 1 end
    if have == "worn" then info.worn = info.worn + 1 end
  end
  if key == "pre" then
    info.kind, info.name, info.line = "pre", "Pre-raid BiS", "Pre-raid BiS"
    for _, inv in ipairs(ORDER) do
      local id, g, mine, why = RG.BisTarget(inv)
      if id then add(inv, id, g, mine) elseif why then info.open[inv] = why end
    end
    return info
  end
  if key == "raid" then
    info.kind, info.name, info.line = "raid", "Raid BiS", "Raid BiS"
    for _, inv in ipairs(ORDER) do
      local id = RG.RaidBisTarget(inv)
      if id then add(inv, id, nil, false) else info.open[inv] = "none" end
    end
    return info
  end
  local sid = key:match("^set:(%d+)$")
  if sid then
    local s = RG.GoalSet(tonumber(sid))
    info.kind, info.name, info.line, info.setId = "set", s and s.name or "?", s and s.name or "?", s and s.id
    for _, inv in ipairs(ORDER) do
      local id = s and s.items[inv]
      if id then add(inv, id, nil, true) end
    end
    return info
  end
  local tier = key:match("^tier:(.+)$")
  local set = tier and tierSet(tier)
  info.kind, info.set = "tier", set
  info.name = set and (set.tier .. "  \194\183  " .. set.name) or tostring(tier)
  info.line = set and (set.tier .. " set") or tostring(tier)
  local pieces = set and tierPieces(set) or {}
  for _, inv in ipairs(ORDER) do
    local pc = pieces[inv]
    if pc then add(inv, pc.id, entryOf(pc.id), false, pc.have) end
  end
  return info
end

-- ---------------------------------------------------------------------------
-- Kept slots: a slot whose piece stays on, whatever scores a little higher (the user's report of 2026-12-21: wearing
-- Tier 0 and Tier 0.5, the dungeon's upgrades offered Funeral Cuffs at +1 for the Tier 0 bracers: "I'm not going to
-- replace it with a random piece of gear"). A slot is kept when
--   * you wear a tier set's piece there (Tier 0, Tier 0.5, a raid tier), or
--   * the set you're going for (the tracker's "Going for:") has a piece for it: a tier set or one of your own sets
--     always; Pre-raid BiS when its piece there is a tier piece or you have it already (Pre-raid fills every slot, and
--     until you have its piece the best you can get meanwhile still counts).
-- The goal's own piece for the slot and any tier piece are never held back. The dungeon's upgrades, the quest
-- upgrade marks, the quest reward window, the item tooltip, the loot toast, bag arrows and the Gear Guide all ask.
-- ---------------------------------------------------------------------------
local tierIds, tierKey
local function tierOf(id)
  if not id then return nil end
  local key = tostring(RG.guideBuilt) .. ":" .. tostring(RG.raidDataVer) .. ":" .. #(RG.GUIDE or {}) .. ":" .. #(RG.GUIDE_ALT or {}) .. ":" .. tostring(RG.PLAYER_CLASS)
  if tierKey ~= key then
    tierIds, tierKey = {}, key
    for _, s in ipairs(RG.TierList and RG.TierList() or {}) do
      for _, x in ipairs(s.ids or {}) do if not tierIds[x] then tierIds[x] = s.tier end end
    end
  end
  return tierIds[id]
end
local goalMemo, goalMemoKey
local function goalNow()
  local key = RG.GearGoalKey()
  if key == "now" then return nil end
  local mk = key .. ":" .. stamp .. ":" .. tostring(RG.StateGen and RG.StateGen() or 0) .. ":" .. tostring(RG.BagGen and RG.BagGen() or 0)
  if goalMemoKey ~= mk then
    local ok, info = pcall(RG.GearGoalInfo, key)
    goalMemo, goalMemoKey = ok and info or false, mk
  end
  return goalMemo or nil
end
--- why a slot keeps what's there ("your Tier 0 piece", "your Tier 0.5 set"), or nil. cand: the item that would go in
--- (its id or link); the goal's own piece and tier pieces are never held back.
function RG.KeptSlot(inv, cand)
  if not inv or not RG.db then return nil end
  local cid = idOf(cand)
  if cid and tierOf(cid) then return nil end
  local w = wornId(inv)
  local t = w and tierOf(w)
  if t then return "your " .. t .. " piece" end
  local goal = goalNow()
  local tg = goal and goal.targets and goal.targets[inv]
  if tg and tg.id then
    if cid and (tg.id == cid or (PAIR[inv] and goal.targets[PAIR[inv]] and goal.targets[PAIR[inv]].id == cid)) then return nil end
    if goal.kind ~= "pre" or tierOf(tg.id) or tg.have then return "your " .. (goal.line or "goal") end
  end
  return nil
end

--- every goal, for the tracker's menu: { key, name, right (how many of its pieces you have: worn, bags or bank), group }. The groups are
--- the Gear tab's: Gear sets (Pre-raid BiS, then your own) and Tier sets. (Your own were a group of their own at the
--- end, "Your goal sets", and Pre-raid stood alone under "Best in slot": the user's review of 2026-12-05.)
function RG.GearGoalList()
  local out = { { key = "now", name = "Upgrades now", right = nil, group = nil } }
  local pre = RG.GearGoalInfo("pre")
  out[#out + 1] = { key = "pre", name = "Pre-raid BiS", right = pre.have .. "/" .. pre.total, group = "Gear sets" }
  if RG.RaidShown and RG.RaidShown() and RG.RaidBisSet() then
    local r = RG.GearGoalInfo("raid")
    out[#out + 1] = { key = "raid", name = "Raid BiS", right = r.have .. "/" .. r.total, group = "Gear sets" }
  end
  for _, s in ipairs(RG.GoalSets()) do
    local i = RG.GearGoalInfo("set:" .. s.id)
    out[#out + 1] = { key = "set:" .. s.id, name = s.name, right = i.have .. "/" .. i.total, group = "Gear sets" }
  end
  if RG.TierShown and RG.TierShown() then
    for _, s in ipairs(RG.TierList and RG.TierList() or {}) do
      local i = RG.GearGoalInfo("tier:" .. (s.key or s.tier))
      out[#out + 1] = { key = "tier:" .. (s.key or s.tier), name = s.tier .. "  \194\183  " .. s.name, right = i.have .. "/" .. i.total, group = "Tier sets" }
    end
  end
  return out
end

-- ---------------------------------------------------------------------------
-- The slot rule, for RG.GearStatus (GearPlus.lua): a slot where you wear its best in slot gets nothing more; your pick
-- leads its slot while you can wear it at your level
-- ---------------------------------------------------------------------------
local function copyOf(g)
  local c = {}
  for k, v in pairs(g or {}) do c[k] = v end
  return c
end
-- Pre-raid's piece for the slot as you stand: its id, its entry, whether it's your pick, and whether the slot holds it
-- now. A ring or a trinket can sit in either slot of its pair, so the slot that holds one of the pair's two pieces is
-- the one that's done, and the other slot goes for the piece you don't wear yet. (The first trinket's piece worn in the
-- second slot made the first slot "Best in slot", a Carrot on a Stick in it, and sent the slot that held the piece
-- after another: the user's report of 2026-12-05.)
local function slotPick(inv)
  local id, g, mine = RG.BisTarget(inv)
  local other = PAIR[inv]
  local w = wornId(inv)
  if not other then return id, g, mine, id ~= nil and w == id end
  local oid, og, omine = RG.BisTarget(other)
  if w and w == id then return id, g, mine, true end
  if w and w == oid then return oid, og, omine, true end
  -- (not one of the two: the one the other slot doesn't hold. Two of one piece: a second one.)
  if id and oid and oid ~= id and wornId(other) == id then return oid, og, omine, false end
  return id, g, mine, false
end
function RG.GoalAdjustSlot(e, lvl)
  if not (e and e.slot) then return end
  -- (below 50 Waypath+'s picks can't be worn yet: only your own picks count)
  if (lvl or 1) < 50 and not next(picks()) then return end
  local id, g, mine, done = slotPick(e.slot)
  if not id then return end
  if done then
    e.next, e.best, e.bis = nil, true, true
    return
  end
  local have = RG.GoalHave(id, e.slot)
  if not mine then return end
  local minLevel = select(5, RG.ItemInfo(id))
  if not minLevel then if RG.RequestItem then RG.RequestItem(id) end return end
  if minLevel > (lvl or 1) then return end
  local entry = copyOf(g)
  entry.id, entry.slot, entry.lvl = id, entry.slot or listSlot(e.slot), entry.lvl or minLevel
  entry.link = nil
  if have == "bags" then entry.live = "bags" elseif have == "bank" then entry.live = "bank" end
  local d = RG.GuideDelta and RG.GuideDelta(entry, PAIR[e.slot] and e.slot or nil) or nil
  e.next = { g = entry, d = math.max(0, d or 0), soon = true, pick = true }
  e.best = false
end
--- is a slot at Pre-raid's best in slot (worn)?
function RG.GoalSlotDone(inv)
  local _, _, _, done = slotPick(inv)
  return done or false
end

-- the gear lists' slot of a piece, for an entry made up for an item the lists don't have
RG.GoalListSlot = listSlot
RG.GOAL_SLOT_NAME = NAME

-- picks change when you swap spec or the gear lists are rebuilt
do
  local f = CreateFrame("Frame")
  for _, ev in ipairs({ "PLAYER_LEVEL_UP", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_TALENT_UPDATE" }) do pcall(f.RegisterEvent, f, ev) end
  f:SetScript("OnEvent", function() wb = nil end)
end
