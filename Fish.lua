-- Waypath+ fishing (WoW Forever): where to fish for your skill, ranks, gear,
-- fish to cook, and a live fishing session (skill, lure, catches, zone check).
-- Data: WoW Forever beta guides (build 1.60.1) and the QuestieDB Forever item,
-- NPC and quest data. Zone skill levels: Wowhead's WoW Forever beta table (2026-10, same as
-- Classic, plus Zephras Isle, Thousand Needles and the dungeons); Blizzard hasn't confirmed them.
local _, RG = ...
local GOLD, GREEN, GREY, RED = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY, RG.COLORS.RED
local ORANGE = "|cffff8040"
local FISH_ICON = "|TInterface\\Icons\\Trade_Fishing:14:14|t "
table.insert(RG.OPTIONS, { key = "fishTracker", label = "Fishing panel on the tracker while I fish (skill, lure, catches)", default = true })

-- ---------------------------------------------------------------------------
-- Data
-- ---------------------------------------------------------------------------
-- Skill at which every fish bites in a zone (catches start 95 below that).
RG.FISH_ZONES = {
  ["Zephras Isle"] = 25,
  ["Tirisfal Glades"] = 25, ["Durotar"] = 25, ["Mulgore"] = 25, ["Elwynn Forest"] = 25, ["Dun Morogh"] = 25, ["Teldrassil"] = 25,
  ["Undercity"] = 25, ["Orgrimmar"] = 25, ["Thunder Bluff"] = 25, ["Stormwind City"] = 25, ["Ironforge"] = 25, ["Darnassus"] = 25,
  ["The Barrens"] = 75, ["Silverpine Forest"] = 75, ["Darkshore"] = 75, ["Loch Modan"] = 75, ["Westfall"] = 75,
  ["Ashenvale"] = 150, ["Duskwood"] = 150, ["Hillsbrad Foothills"] = 150, ["Redridge Mountains"] = 150, ["Stonetalon Mountains"] = 150, ["Wetlands"] = 150,
  ["Alterac Mountains"] = 225, ["Arathi Highlands"] = 225, ["Desolace"] = 225, ["Dustwallow Marsh"] = 225, ["Stranglethorn Vale"] = 225, ["Swamp of Sorrows"] = 225,
  ["Thousand Needles"] = 225, ["Alcaz Island"] = 225,
  ["Azshara"] = 300, ["Felwood"] = 300, ["Feralas"] = 300, ["The Hinterlands"] = 300, ["Moonglade"] = 300, ["Tanaris"] = 300, ["Un'Goro Crater"] = 300, ["Western Plaguelands"] = 300,
  ["Jaguero Isle"] = 300,
  -- dungeons with water (Wowhead's WoW Forever fishing table)
  ["Blackfathom Deeps"] = 75, ["The Deadmines"] = 75, ["Wailing Caverns"] = 75, ["Scarlet Monastery"] = 225,
  ["Maraudon"] = 300, ["The Temple of Atal'Hakkar"] = 300,
  ["Burning Steppes"] = 425, ["Deadwind Pass"] = 425, ["Eastern Plaguelands"] = 425, ["Silithus"] = 425, ["Winterspring"] = 425,
  ["Stratholme"] = 425, ["Scholomance"] = 425, ["Zul'Gurub"] = 425,
}
-- Subzones that are harder than their zone.
RG.FISH_SUBZONES = { ["Jademir Lake"] = 425, ["Bay of Storms"] = 425 }

-- How to reach each rank (Horde). max = skill cap while you have that rank.
RG.FISH_RANKS = {
  { name = "Apprentice", max = 75,  at = 0,   lvl = 5,  how = "Any Fishing trainer, 1s: Armand Cromwell in the Undercity canals, Lumak in Orgrimmar, Kah Mistrunner in Thunder Bluff." },
  { name = "Journeyman", max = 150, at = 50,  lvl = 10, how = "Fishing trainer at 50 skill and level 10, 5s." },
  { name = "Expert",     max = 225, at = 125, lvl = 20, how = "Book \"Expert Fishing - The Bass and You\" from Old Man Heming in Booty Bay, 1g, at 125 skill and level 20. It isn't soulbound, so your bank alt can buy it or check the AH.", wp = { 1434, 27.4, 77.2, "Old Man Heming" } },
  { name = "Artisan",    max = 300, at = 225, lvl = 35, how = "Quest Nat Pagle, Angler Extreme at Tidefury Cove, Dustwallow Marsh (level 35; 225 skill in Classic). Bring Misty Reed Mahi Mahi, Sar'theris Striker, Feralas Ahi and Savage Coast Blue Sailfin.", wp = { 1445, 58.6, 60.1, "Nat Pagle" } },
}

-- Where to fish, by skill, for an Undead Horde paladin.
RG.FISH_ROUTE = {
  { from = 1, to = 75, lvl = 5, zone = "Undercity", spot = "Undercity canals", text = "Fish the canals by Armand Cromwell (trainer) and Lizbeth Cromwell (supplies): safe, no mobs. Tirisfal's lakes give lots of Sickly Looking Fish. A Shiny Bauble helps below 25.", wp = { 1458, 80.7, 31.3, "Armand Cromwell" } },
  { from = 75, to = 150, lvl = 10, zone = "Silverpine Forest", spot = "Wherever you quest", text = "No lure needed now. Fish while you wait on respawns in Silverpine, the Barrens and Hillsbrad: Longjaw Mud Snapper and Bristle Whisker Catfish level your Cooking. The Undercity canals still work." },
  { from = 150, to = 225, lvl = 30, zone = "Stranglethorn Vale", spot = "Islands southeast of Grom'gol", text = "Take the zeppelin to Grom'gol and fish the two small islands to its southeast: Rockscale Cod, Spotted Yellowtail, Oily Blackmouth, Firefin Snapper. Or Dustwallow's inland water for catfish and Mithril Head Trout. Fish get away below 225, so use Nightcrawlers.", wp = { 1434, 32.5, 29.4, "Grom'gol" } },
  { from = 225, to = 300, lvl = 42, zone = "Tanaris", spot = "Steamwheedle Port coast", text = "Tanaris coast: Spotted Yellowtail, Firefin Snapper, Glossy Mightfish, plus Summer Bass or Winter Squid by season. Or Feralas inland lakes from Camp Mojache for Redgill (not Jademir Lake). Fish get away below 300: keep a lure on." },
}

-- Poles, lures and fishing gear. bonus = Fishing skill (Classic values in the beta).
RG.FISH_GEAR = {
  { kind = "pole", id = 6256,  bonus = 0,  how = "Fishing supply vendors (Lizbeth Cromwell, Undercity), about 23c" },
  { kind = "pole", id = 12225, bonus = 3,  how = "Alliance quest (The Family and the Fishing Pole, Auberdine): the Horde can't take it; buy a Strong Fishing Pole instead" },
  { kind = "pole", id = 6365,  bonus = 5,  skill = 10, how = "Fishing vendors, about 9s: Lizbeth Cromwell (Undercity), Shankys (Orgrimmar), Kilxx (Ratchet)" },
  { kind = "pole", id = 285094, bonus = 15, skill = 50, how = "Drops from Lord Angler, a level 44 rare in Dustwallow Marsh (about 57.8, 61.6); Bind on Equip, so also on the AH (WoW Forever, level 20, Fishing 50)" },
  { kind = "pole", id = 6367,  bonus = 20, skill = 100, how = "Shellfish Traps underwater in Desolace (level 25); also on the AH" },
  { kind = "pole", id = 19022, bonus = 25, skill = 100, how = "Horde quest Snapjaws, Mon! from Katoom the Angler, Revantusk Village, The Hinterlands (level 44)" },
  { kind = "pole", id = 19970, bonus = 35, skill = 300, how = "Win the Stranglethorn Fishing Extravaganza (Master Angler)" },
  { kind = "lure", id = 6529,  bonus = 25,  mins = 10, how = "Any fishing vendor, 50c" },
  { kind = "lure", id = 6530,  bonus = 50,  mins = 10, skill = 50,  how = "Fishing vendors, 1s (Sun Rock Retreat, Ratchet, Undercity)" },
  { kind = "lure", id = 6811,  bonus = 50,  mins = 10, skill = 50,  how = "Quest: Electropellers" },
  { kind = "lure", id = 6532,  bonus = 75,  mins = 10, skill = 100, how = "Fishing vendors, 2s 50c" },
  { kind = "lure", id = 7307,  bonus = 75,  mins = 10, skill = 100, how = "Drops from Rotted One, Duskwood" },
  { kind = "lure", id = 6533,  bonus = 100, mins = 5,  skill = 100, how = "Fishing vendors (Shankys, Kilxx, Lizbeth Cromwell), 2s 50c" },
  -- WoW Forever's own fishing items (beta reports; sources not published yet)
  { kind = "lure", id = 268880, bonus = 25, mins = 10, how = "WoW Forever lure; where to get it isn't published yet" },
  { kind = "lure", id = 286732, bonus = 30, mins = 30, how = "Quest reward: Bottles and Baubles (WoW Forever)" },
  { kind = "gear", id = 259846, bonus = 25, mins = 10, how = "Worn hat: +25 for 10 min, usable every 10 min. Reward of Summer Frontier Fishery, a Horde fishing quest in Azshara (level 48). Kurll's Winter Frontier Fishery there gives Deep-Sea Waders instead" },
  { kind = "gear", id = 19972, bonus = 5, how = "Extravaganza: Keefer's Angelfish" },
  { kind = "gear", id = 19969, bonus = 5, how = "Extravaganza: Brownell's Blue Striped Racer" },
  { kind = "gear", id = 19971, bonus = 5, skill = 150, how = "Extravaganza: Dezian Queenfish (permanent pole upgrade)" },
}
-- The Alliance versions of the Horde-written texts above: trainers, where to fish, and vendors.
if RG.PLAYER_FACTION == "Alliance" then
  RG.FISH_RANKS[1].how = "Any Fishing trainer, 1s: Arnold Leland in Stormwind, Grimnur Stonebrand in Ironforge, Astaia in Darnassus, Harold Riggs in the Wetlands."
  RG.FISH_ROUTE = {
    { from = 1, to = 75, lvl = 5, zone = "Stormwind City", spot = "Stormwind canals and Elwynn Forest lakes", text = "Fish the Stormwind canals by Arnold Leland (trainer) or the Elwynn Forest lakes near Goldshire: safe, few mobs. A Shiny Bauble helps below skill 50." },
    { from = 75, to = 150, lvl = 10, zone = "Redridge Mountains", spot = "Lake Everstill", text = "No lure needed now. Fish Lake Everstill in Redridge and the Westfall and Loch Modan waters while you quest: Longjaw Mud Snapper and Bristle Whisker Catfish level you fast." },
    { from = 150, to = 225, lvl = 30, zone = "Stranglethorn Vale", spot = "Booty Bay and the Stranglethorn coast", text = "Booty Bay is neutral, with an inn, a flight path and the Expert book from Old Man Heming. Fish the Stranglethorn coast and nearby waters: Rockscale Cod, Spotted Yellowtail, Oily Blackmouth and Firefin Snapper." },
    { from = 225, to = 300, lvl = 42, zone = "Tanaris", spot = "Gadgetzan coast", text = "Tanaris coast: Spotted Yellowtail, Firefin Snapper, Glossy Mightfish, plus Summer Bass or Winter Squid by season. Or the Feralas lakes from Feathermoon Stronghold." },
  }
  RG.FISH_GEAR_A = {
    [6256] = "Fishing supply vendors in Stormwind, Ironforge and Darnassus, about 23c",
    [6365] = "Fishing vendors, about 9s, in Stormwind, Ironforge and Darnassus",
    [12225] = "Quest: The Family and the Fishing Pole (Gubber Blump, Auberdine, Darkshore)",
    [19022] = "A Horde quest (Hinterlands); the Alliance can't take it. Buy a Strong Fishing Pole or look on the AH",
    [6530] = "Fishing vendors, 1s (Stormwind, Ironforge, Darnassus, Booty Bay)",
    [6533] = "Fishing vendors, 2s 50c (Stormwind, Ironforge, Darnassus, Booty Bay)",
  }
  for _, g in ipairs(RG.FISH_GEAR) do if RG.FISH_GEAR_A[g.id] then g.how = RG.FISH_GEAR_A[g.id] end end
end
local POLE, LURE = {}, {}
for _, g in ipairs(RG.FISH_GEAR) do if g.kind == "pole" then POLE[g.id] = g.bonus elseif g.kind == "lure" then LURE[g.id] = g end end

-- Fish that level Cooking or feed you. cook = Cooking skill for the recipe.
RG.FISH_COOK = {
  { id = 6291,  dish = "Brilliant Smallfish",      cook = 1,   fish = 1,   where = "Inland: Undercity canals, Tirisfal lakes", recipe = "Martine Tramblay (Tirisfal), Lizbeth Cromwell (Undercity)", note = "Keep a few raw for Fish Bowls" },
  { id = 6303,  dish = "Slitherskin Mackerel",     cook = 1,   fish = 1,   where = "Coast: Durotar, starting zones" },
  { id = 6289,  dish = "Longjaw Mud Snapper",      cook = 50,  fish = 1,   where = "Inland: Silverpine, Barrens, Undercity canals", recipe = "Lizbeth Cromwell (Undercity), Killian Sanatha (Silverpine)" },
  { id = 6361,  dish = "Rainbow Fin Albacore",     cook = 50,  fish = 1,   where = "Coast: Silverpine, Barrens", recipe = "Ronald Burch (Undercity), Killian Sanatha (Silverpine), Kilxx (Ratchet)" },
  { id = 6522,  dish = "Savory Deviate Delight",   cook = 85,  fish = 1,   where = "Barrens oases, Wailing Caverns", recipe = "Recipe drops (check the AH)", note = "Fun transform; sells well" },
  { id = 6308,  dish = "Bristle Whisker Catfish",  cook = 100, fish = 75,  where = "Inland: Hillsbrad, Stonetalon, Barrens, Dustwallow", recipe = "Derak Nightfall (Hillsbrad), Ronald Burch (Undercity), Kilxx (Ratchet)" },
  { id = 6362,  dish = "Rockscale Cod",            cook = 175, fish = 130, where = "Coast: Stranglethorn, Desolace", recipe = "Lizbeth Cromwell (Undercity), Wulan (Desolace)" },
  { id = 8365,  dish = "Mithril Head Trout",       cook = 175, fish = 130, where = "Inland: Dustwallow, Arathi, Swamp of Sorrows", recipe = "Lizbeth Cromwell (Undercity), Wulan (Desolace)", note = "Also the Fishing Rack reagent" },
  { id = 4603,  dish = "Spotted Yellowtail",       cook = 225, fish = 130, where = "Coast: Stranglethorn, Tanaris", recipe = "Gikkix (Gadgetzan)" },
  { id = 13754, dish = "Cooked Glossy Mightfish",  cook = 225, fish = 205, where = "Coast: Tanaris, Feralas", recipe = "Kelsey Yance (Booty Bay)" },
  { id = 13758, dish = "Filet of Redgill",         cook = 225, fish = 205, where = "Inland: Feralas, The Hinterlands, Un'Goro", recipe = "Kelsey Yance (Booty Bay)" },
  { id = 13755, dish = "Grilled Squid",            cook = 240, fish = 205, where = "Coast: Tanaris, Azshara, Feralas (winter)", recipe = "Gikkix (Gadgetzan)", note = "Well Fed +10 Agility: crit for Ret", ret = true, season = "winter" },
  { id = 13756, dish = "Hot Smoked Bass",          cook = 240, fish = 205, where = "Coast: Tanaris, Feralas (summer)", recipe = "Kelsey Yance (Booty Bay)", season = "summer" },
  { id = 13759, dish = "Nightfin Soup",            cook = 250, fish = 205, where = "Feralas, The Hinterlands, Western Plaguelands", recipe = "Gikkix (Gadgetzan)", note = "Mana regen: great when you heal", time = "night" },
  { id = 13760, dish = "Poached Sunscale Salmon",  cook = 250, fish = 205, where = "Feralas, The Hinterlands, Azshara", recipe = "Gikkix (Gadgetzan)", note = "Health regen while leveling", time = "day" },
  { id = 13888, dish = "Lobster Stew",             cook = 275, fish = 205, where = "Coast: Feralas, Azshara", recipe = "Sheendra Tallgrass (Camp Mojache)" },
  { id = 13893, dish = "Mightfish Steak",          cook = 275, fish = 205, where = "Coast: Feralas, Tanaris", recipe = "Sheendra Tallgrass (Camp Mojache)" },
  { id = 13889, dish = "Baked Salmon",             cook = 275, fish = 205, where = "Feralas, The Hinterlands", recipe = "Sheendra Tallgrass (Camp Mojache)" },
}
-- Fish other professions buy (sell these).
RG.FISH_SELL = {
  { id = 6358,  note = "Blackmouth Oil (Alchemy 80). Coasts and Oily Blackmouth schools" },
  { id = 6359,  note = "Fire Oil (Alchemy 130). Coasts and Stonetalon lakes" },
  { id = 13422, note = "Stonescale Oil (Alchemy 250). Coastal swarms in Feralas, Tanaris, Azshara" },
  { id = 7973,  note = "Big-mouth Clam: Zesty Clam Meat and sometimes a pearl. Tanaris, Feralas, Stranglethorn coasts" },
}

RG.FISH_DERBY = {
  "Stranglethorn Fishing Extravaganza: Sundays from 2 pm server time (beta report). Turn in 40 Speckled Tastyfish to Riggle Bassbait in Booty Bay first to win.",
  "Winner picks the Arcanite Fishing Pole (+35) or the Hook of the Master Angler, and gets an Extravagant Extravaganza Coin to spend with Jang.",
  "Everyone else: Jang pays out for every 5 Tastyfish (Apprentice Angler). Tastyfish now stack to 40.",
  "Rare fish (4 hours to turn in): Keefer's Angelfish (Lucky Fishing Hat), Dezian Queenfish (Eternium line), Brownell's Blue Striped Racer (boots).",
}

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
local function db()
  RG.db.fish = RG.db.fish or { caught = {}, total = 0 }
  return RG.db.fish
end
function RG.FishSkill()
  local p = RG.Professions()
  local f = p.Fishing
  return f and f.rank or nil, f and f.max or 0
end
local function cookSkill() local p = RG.Professions().Cooking; return p and p.rank or 0 end

-- Catches per skill point (Classic rule of thumb: 1 below 75, one more every 25 after).
function RG.FishCatchesPerPoint(skill)
  if not skill or skill < 75 then return 1 end
  return math.floor((skill - 75) / 25) + 1
end

-- a fishing pole by what the game says it is (weapon, Fishing Poles), so a pole we have no data on still counts
local function isPoleItem(id)
  if not id then return false end
  local f = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
  if not f then return false end
  local ok, _, _, _, _, _, classID, subID = pcall(f, id)
  return ok and classID == 2 and subID == 20
end
RG.IsFishingPole = function(id) return POLE[id] ~= nil or isPoleItem(id) end
local function poleBonus()
  local id = GetInventoryItemID and GetInventoryItemID("player", 16)
  if id and POLE[id] then return POLE[id], id end
  if isPoleItem(id) then return 0, id end
  return nil, id
end
function RG.HasPole() return poleBonus() ~= nil end

-- Lure: the weapon enchant on your pole, and which lure you last used.
local lastLure
function RG.FishLure()
  if not RG.HasPole() or not GetWeaponEnchantInfo then return nil end
  local has, ms = GetWeaponEnchantInfo()
  if not has then return nil end
  return (ms or 0) / 1000, lastLure and LURE[lastLure] and LURE[lastLure].bonus or nil
end

-- What's boosting you while you fish: the lure on your pole, food buffs and the campfire.
-- Each: { key, icon, label, left (seconds or nil), warn (true under a minute), tip }
local function fmtLeft(sec)
  sec = math.max(0, math.floor(sec + 0.5))
  if sec >= 3600 then return string.format("%dh %dm", sec / 3600, (sec % 3600) / 60) end
  return string.format("%d:%02d", sec / 60, sec % 60)
end
RG.FmtLeft = fmtLeft
function RG.FishBuffs()
  local out = {}
  -- lure (weapon enchant on the pole)
  if RG.HasPole() then
    local left, bonus = RG.FishLure()
    if left then
      local icon = lastLure and RG.ItemIcon(lastLure) or "Interface\\Icons\\INV_Misc_Food_26"
      out[#out + 1] = { key = "lure", icon = icon, label = "Lure" .. (bonus and (" +" .. bonus) or ""), left = left, warn = left < 60,
        tip = "Lure on your pole" .. (bonus and (": +" .. bonus .. " Fishing skill") or "") .. ". It runs out in " .. fmtLeft(left) .. "." }
    else
      out[#out + 1] = { key = "lure", icon = "Interface\\Icons\\INV_Misc_Food_26", label = "No lure", missing = true, tip = "A lure adds 25 to 100 Fishing skill for 5-10 minutes, so fewer fish get away." }
    end
  end
  -- food and fishing buffs from your auras
  local seen = {}
  RG.FindAura("player", "HELPFUL", function(a)
    local n = a.name
    if n == "Well Fed" or n:find("Fishing", 1, true) then
      if not seen[n] then
        seen[n] = true
        local exp = a.expirationTime
        local left = (type(exp) == "number" and not (RG.IsSecret and RG.IsSecret(exp)) and exp > 0) and (exp - GetTime()) or nil
        out[#out + 1] = { key = "food", icon = a.icon or "Interface\\Icons\\INV_Misc_Fish_13", label = n, left = left, warn = left and left < 120,
          tip = n .. (left and (": " .. fmtLeft(left) .. " left") or "") }
      end
    end
  end)
  -- campfire
  if RG.CampState then
    local st, left = RG.CampState()
    if st == "active" then
      out[#out + 1] = { key = "camp", icon = "Interface\\Icons\\Spell_Fire_Fire", label = "Camp Benefits", left = left, warn = left and left < 120, tip = "Camp Benefits from your campfire: " .. (left and (fmtLeft(left) .. " left") or "active") }
    elseif st == "sitting" then
      out[#out + 1] = { key = "camp", icon = "Interface\\Icons\\Spell_Fire_Fire", label = "Campfire", tip = "Sit by the fire for Camp Benefits." }
    elseif st == "near" then
      out[#out + 1] = { key = "camp", icon = "Interface\\Icons\\Spell_Fire_Fire", label = "Campfire near", tip = "A campfire is close by." }
    end
  end
  return out
end

-- The lure and food worth offering a button for: the best you carry, only when that boost is missing
-- or nearly gone. { lure = {macro, icon, label, title, tip}, food = {...} }
local function countItem(id) return RG.ItemCount(id) end
function RG.FishBoostChoice()
  local out = {}
  if not RG.HasPole() then return out end
  local skill = RG.FishSkill() or 0
  local left = RG.FishLure()
  if not left or left < 60 then
    local bestId, best
    for id, g in pairs(LURE) do
      if countItem(id) > 0 and (not g.skill or skill >= g.skill) and (not best or g.bonus > best.bonus) then bestId, best = id, g end
    end
    -- the lure you picked (right-click the HUD's lure button), while you still carry it
    local pick = RG.db and RG.db.fishLurePick
    if pick and LURE[pick] and countItem(pick) > 0 then bestId, best = pick, LURE[pick] end
    if bestId then
      local name = RG.ItemName(bestId) or ("item:" .. bestId)
      out.lure = { macro = "/use item:" .. bestId .. "\n/use 16", icon = RG.ItemIcon(bestId) or "Interface\\Icons\\INV_Misc_Food_26", label = "Lure",
        title = "Apply " .. name, tip = "+" .. best.bonus .. " Fishing skill for " .. best.mins .. " minutes. You have " .. countItem(bestId) .. "." }
    end
  end
  local hasFood = false
  for _, b in ipairs(RG.FishBuffs()) do if b.key == "food" and (not b.left or b.left >= 120) then hasFood = true end end
  if not hasFood then
    local pick
    for _, c in ipairs(RG.FISH_COOK) do
      if countItem(c.dish) > 0 and (not pick or c.cook > pick.cook) then pick = c end
    end
    if pick then
      out.food = { macro = "/use " .. pick.dish, icon = (RG.ItemInfo and select(10, RG.ItemInfo(pick.dish))) or "Interface\\Icons\\INV_Misc_Fish_13", label = "Eat",
        title = "Eat " .. pick.dish, tip = "A cooked fish for the Well Fed buff. You have " .. countItem(pick.dish) .. "." }
    end
  end
  return out
end

-- The zone you're in: skill where every fish bites, and how you compare.
function RG.FishZone()
  local zone = RG.ZoneName()
  local sub = GetSubZoneText and GetSubZoneText() or ""
  local full = RG.FISH_SUBZONES[sub] or RG.FISH_ZONES[zone]
  if not full then return nil, zone end
  local skill = RG.FishSkill() or 0
  local pole = poleBonus() or 0
  local lureLeft, lure = RG.FishLure()
  local eff = skill + pole + ((lureLeft and lure) or 0)
  local status
  if eff >= full then status = "all"
  elseif eff >= full - 95 then status = "some"
  else status = "none" end
  return { zone = (RG.FISH_SUBZONES[sub] and sub or zone), full = full, min = full - 95, eff = eff, status = status, skill = skill, pole = pole, lure = lureLeft and lure }, zone
end

-- Everything fishing can bring up (data in FishLoot.lua, generated): one entry per item with
-- the zones and pools it comes from, its best chance and the lowest skill it starts at.
local lootIdx
function RG.FishLootIndex()
  if lootIdx then return lootIdx end
  local L = RG.FISH_LOOT
  if not L then return nil end
  local byId = {}
  local function get(id) local e = byId[id]; if not e then e = { id = id, zones = {}, pools = {}, best = 0 }; byId[id] = e end; return e end
  for zone, lst in pairs(L.zones) do
    for _, c in ipairs(lst) do
      local e = get(c[1]); e.zones[#e.zones + 1] = { zone, c[2] }
      if c[2] > e.best then e.best = c[2] end
      local full = RG.FISH_ZONES[zone]
      if full then local need = math.max(1, full - 95); if not e.skill or need < e.skill then e.skill = need end end
    end
  end
  for _, p in ipairs(L.pools) do
    for _, c in ipairs(p.items) do
      local e = get(c[1]); e.pools[#e.pools + 1] = { p, c[2] }
      if c[2] > e.best then e.best = c[2] end
    end
  end
  local byKind = {}
  for id, e in pairs(byId) do
    table.sort(e.zones, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    local info = L.info[id]
    e.name, e.kind = info and info[1] or ("Item " .. id), info and info[2] or "material"
    byKind[e.kind] = byKind[e.kind] or {}
    table.insert(byKind[e.kind], e)
  end
  for _, lst in pairs(byKind) do table.sort(lst, function(a, b) if a.best ~= b.best then return a.best > b.best end return a.name < b.name end) end
  lootIdx = { byId = byId, byKind = byKind }
  return lootIdx
end

-- Is it day or night on the server (for Nightfin / Sunscale)?
function RG.FishNight()
  local h = GetGameTime and GetGameTime() or 12
  return h >= 18 or h < 6
end

-- Your rank and what's next.
function RG.FishNextRank()
  local skill, max = RG.FishSkill()
  if not skill then return RG.FISH_RANKS[1], "learn" end
  for _, r in ipairs(RG.FISH_RANKS) do
    if r.max > (max or 0) then
      local lvl = UnitLevel("player")
      local ready = skill >= r.at and lvl >= r.lvl
      return r, ready and "ready" or "later"
    end
  end
  return nil
end

-- ---------------------------------------------------------------------------
-- Cooking: which raw fish in your bags still give skill
-- ---------------------------------------------------------------------------
-- Read from your Cooking window each time you open it: recipe -> difficulty.
local function scanCooking()
  if not (GetTradeSkillLine and GetNumTradeSkills and GetTradeSkillInfo) then return end
  local ok, line = pcall(GetTradeSkillLine)
  if not ok or line ~= "Cooking" then return end
  local out = {}
  for i = 1, (GetNumTradeSkills() or 0) do
    local name, kind = GetTradeSkillInfo(i)
    if name and kind and kind ~= "header" then out[name:lower()] = kind end
  end
  if next(out) then RG.db.cookRecipes = out; RG.db.cookScanAt = cookSkill() end
end
-- difficulty of a dish for you: "optimal" | "medium" | "easy" | "trivial" | "unknown" (not learned or not scanned)
function RG.CookState(dish)
  local r = RG.db and RG.db.cookRecipes
  if not r then return nil end
  return r[dish:lower()] or "missing"
end
local function countItem(id) return RG.ItemCount(id) end
-- Raw fish in your bags that still give Cooking skill.
function RG.CookNow()
  local list, total = {}, 0
  for _, c in ipairs(RG.FISH_COOK) do
    local have = countItem(c.id)
    if have > 0 then
      local st = RG.CookState(c.dish)
      if st == "optimal" or st == "medium" or st == "easy" then list[#list + 1] = { c = c, have = have, st = st }; total = total + have end
    end
  end
  table.sort(list, function(a, b) return a.c.cook > b.c.cook end)
  return list, total
end

-- ---------------------------------------------------------------------------
-- Value of a catch, what the zone can give you, and what is worth your time
-- ---------------------------------------------------------------------------
local function fmtMoney(c)
  c = math.floor((c or 0) + 0.5)
  if c >= 10000 then return string.format("%dg %ds", c / 10000, (c % 10000) / 100) end
  if c >= 100 then return string.format("%ds %dc", c / 100, c % 100) end
  return c .. "c"
end
RG.FishMoney = fmtMoney
-- copper value of one item: your AH scan (or Auctionator/TSM), else what a vendor pays
local function itemValue(id)
  local p = RG.Price and RG.db and RG.db.prices and RG.Price(id)
  if p and p > 0 then return p, "AH" end
  local sell = RG.ItemInfo and select(11, RG.ItemInfo(id))
  if sell and sell > 0 then return sell, "vendor" end
  return 0, nil
end
RG.FishItemValue = itemValue
-- Everything this zone can bring up: { id, chance (%), value, ev (copper per catch), name }, best chance first.
function RG.FishZoneLoot()
  local L = RG.FISH_LOOT
  if not L then return nil end
  local zone = RG.ZoneName()
  local sub = GetSubZoneText and GetSubZoneText() or ""
  local lst = L.zones[sub] or L.zones[zone]
  if not lst then return nil, zone end
  local out = {}
  for _, c in ipairs(lst) do
    local v, src = itemValue(c[1])
    local info = L.info and L.info[c[1]]
    out[#out + 1] = { id = c[1], chance = c[2], value = v, src = src, ev = v * c[2] / 100, name = info and info[1] or ("Item " .. c[1]), kind = info and info[2] }
  end
  table.sort(out, function(a, b) return a.chance > b.chance end)
  return out, (L.zones[sub] and sub or zone)
end
-- What to do with a catch: cook it (still levels Cooking), sell it to the AH or a vendor, or keep it for a reagent.
function RG.FishAdvice(id)
  for _, c in ipairs(RG.FISH_COOK) do
    if c.id == id then
      local st = RG.CookState and RG.CookState(c.dish)
      if st == "optimal" or st == "medium" or st == "easy" then return GREEN .. "cook it|r", "Still gives Cooking skill: cook it at a campfire." end
      if c.note and c.note:find("reagent", 1, true) then return GOLD .. "keep|r", c.note end
    end
  end
  for _, f in ipairs(RG.FISH_SELL) do
    if f.id == id then return GOLD .. "sell|r", f.note end
  end
  local v, src = itemValue(id)
  if v >= 100 then return GREY .. "sell " .. fmtMoney(v) .. "|r", "Worth about " .. fmtMoney(v) .. " (" .. (src == "AH" and "auction house" or "vendor") .. ")." end
  return nil
end
-- The Stranglethorn Fishing Extravaganza: Sundays from 2 pm server time (beta report), about two hours.
function RG.FishDerby()
  if not (C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime) then return nil end
  local t = C_DateAndTime.GetCurrentCalendarTime()
  if not (t and t.weekday and t.hour) then return nil end
  local minsNow = ((t.weekday - 1) * 24 + t.hour) * 60 + (t.minute or 0)
  local start = 14 * 60            -- Sunday 14:00 (weekday 1 = Sunday)
  local length = 120
  local diff = (start - minsNow) % (7 * 24 * 60)
  if minsNow >= start and minsNow < start + length then return "on", start + length - minsNow end
  return "soon", diff
end

-- Best things to fish for here: highest value per catch, and the single most valuable fish.
function RG.FishBest()
  local lst, zone = RG.FishZoneLoot()
  if not lst then return nil end
  local byEv, byValue = lst[1], lst[1]
  for _, e in ipairs(lst) do
    if e.chance >= 1 and e.ev > (byEv.ev or 0) then byEv = e end
    if e.chance >= 1 and e.value > (byValue.value or 0) then byValue = e end
  end
  local per = 0
  for _, e in ipairs(lst) do per = per + e.ev end
  return { zone = zone, list = lst, bestEv = byEv, bestValue = byValue, perCatch = per }
end

-- ---------------------------------------------------------------------------
-- Fishing session: catches, fish per hour, skill gained
-- ---------------------------------------------------------------------------
local session = { start = nil, last = nil, catches = 0, skillStart = nil, items = {}, value = 0 }
RG.FishSessionData = session
-- Your fishing trips: a session ends after 20 minutes without a catch (or when you log out), and is kept with what
-- it brought: { t (when it started), mins, catches, value, gained, zone, top = item id }. The last 30 are kept.
local function tripOf(s)
  if not (s.start and s.catches and s.catches > 0) then return nil end
  local top, topN = nil, 0
  for id, c in pairs(s.items or {}) do if c > topN then top, topN = id, c end end
  local zone, zN = nil, 0
  for z, c in pairs(s.zones or {}) do if c > zN then zone, zN = z, c end end
  local skill = RG.FishSkill()
  return { t = s.wall or time(), mins = math.max(1, math.floor((s.last - s.start) / 60 + 0.5)), catches = s.catches, value = math.floor(s.value or 0),
    gained = (skill and s.skillStart) and math.max(0, skill - s.skillStart) or 0, zone = zone, top = top }
end
local function saveTrip()
  local t = tripOf(session)
  if not (t and RG.db) then return end
  local d = RG.db.fish or {}
  RG.db.fish = d
  d.trips = d.trips or {}
  if d.trips[1] and d.trips[1].t == t.t then d.trips[1] = t else table.insert(d.trips, 1, t) end
  d.trips[31] = nil
end
RG.FishSaveTrip = saveTrip
-- the trips, newest first; the one going on now first of all (live = true)
function RG.FishTrips()
  local out = {}
  local now = tripOf(session)
  if now and session.last and GetTime() - session.last <= 20 * 60 then now.live = true; out[1] = now end
  for _, t in ipairs(RG.db and RG.db.fish and RG.db.fish.trips or {}) do if not (now and now.live and t.t == now.t) then out[#out + 1] = t end end
  return out
end
-- Learning from your own catches: the loot tables we ship come from the classic database, and Forever
-- drops some things (chests, crates, clams) in places that database does not list. Whatever you actually
-- catch is added to that zone, so Professions > Fishing, the "Here:" line and the route all know about it.
local learned = {}   -- zone .. ":" .. id -> true
function RG.FishLearned(zone, id) return learned[zone .. ":" .. id] == true end
local function applySeen(zone, id)
  local L = RG.FISH_LOOT
  if not (L and zone and zone ~= "" and id) then return end
  L.zones[zone] = L.zones[zone] or {}
  for _, c in ipairs(L.zones[zone]) do if c[1] == id then return end end
  table.insert(L.zones[zone], { id, 0.3 })
  learned[zone .. ":" .. id] = true
  L.info = L.info or {}
  if not L.info[id] then
    local name, _, q = RG.ItemInfo(id)
    L.info[id] = { name or ("Item " .. id), "misc", q or 1 }
  end
  lootIdx = nil
end
function RG.FishApplySeen()
  local d = RG.db and RG.db.fish
  for zone, items in pairs(d and d.seen or {}) do for id in pairs(items) do pcall(applySeen, zone, id) end end
end
function RG.FishSeenList()
  local out = {}
  local d = RG.db and RG.db.fish
  for zone, items in pairs(d and d.seen or {}) do for id, n in pairs(items) do if learned[zone .. ":" .. id] then out[#out + 1] = { zone = zone, id = id, n = n } end end end
  return out
end
local seenFrame = CreateFrame("Frame")
seenFrame:RegisterEvent("PLAYER_LOGIN")
seenFrame:RegisterEvent("PLAYER_LOGOUT")
seenFrame:SetScript("OnEvent", function(_, event) if event == "PLAYER_LOGOUT" then pcall(saveTrip) else RG.FishApplySeen() end end)
local function onCatch()
  if not (IsFishingLoot and IsFishingLoot()) then return end
  local now = GetTime()
  if not session.last or now - session.last > 20 * 60 then
    saveTrip()
    session.start, session.catches, session.items, session.value = now, 0, {}, 0
    session.wall, session.zones = time(), {}
    session.skillStart = RG.FishSkill()
  end
  session.last = now
  session.catches = session.catches + 1
  local d = db()
  d.total = (d.total or 0) + 1
  for i = 1, (GetNumLootItems and GetNumLootItems() or 0) do
    local link = GetLootSlotLink and GetLootSlotLink(i)
    local id = link and tonumber(link:match("item:(%d+)"))
    if id then
      local qty = select(3, GetLootSlotInfo(i)) or 1
      session.items[id] = (session.items[id] or 0) + qty
      d.caught[id] = (d.caught[id] or 0) + qty
      local zn = RG.ZoneName()
      if zn ~= "" then
        session.zones = session.zones or {}; session.zones[zn] = (session.zones[zn] or 0) + qty
        d.seen = d.seen or {}; d.seen[zn] = d.seen[zn] or {}
        d.seen[zn][id] = (d.seen[zn][id] or 0) + qty
        pcall(applySeen, zn, id)
      end
      -- the catch log: last 100 catches with what they were worth when caught
      local v = itemValue(id)
      session.value = (session.value or 0) + v * qty
      d.goldTotal = (d.goldTotal or 0) + v * qty
      d.log = d.log or {}
      table.insert(d.log, 1, { t = time(), id = id, qty = qty, v = v, zone = RG.ZoneName() })
      d.log[101] = nil
    end
  end
  if RG.QueueTracker then RG.QueueTracker() end
end
-- Active = pole in hand, or a catch in the last 10 minutes.
function RG.FishActive()
  if RG.IsAlt and RG.IsAlt() then return false end
  if not RG.Opt("fishTracker") then return false end
  if session.last and GetTime() - session.last < 600 then return true end
  return RG.HasPole()
end
function RG.FishSession()
  if not session.start then return nil end
  local mins = math.max(1, (session.last - session.start) / 60)
  local skill = RG.FishSkill()
  return { catches = session.catches, perHour = (session.catches > 1 and session.last - session.start >= 180) and math.floor(session.catches / mins * 60 + 0.5) or nil,
    gained = (skill and session.skillStart) and (skill - session.skillStart) or 0, items = session.items,
    value = session.value or 0, goldPerHour = (session.last - session.start >= 180) and math.floor((session.value or 0) / mins * 60 + 0.5) or nil }
end

-- How long to your next goal: catches per point now, and to your rank's cap (or the next zone where every fish
-- bites), at the pace of this session when there is one. { per, target, catches, mins, what }
function RG.FishForecast()
  local skill, max = RG.FishSkill()
  if not skill or skill >= 300 then return nil end
  local per = RG.FishCatchesPerPoint(skill)
  local target, what = max, "your rank's cap"
  if skill >= max then return { per = per } end
  local catches = 0
  for k = skill, target - 1 do catches = catches + RG.FishCatchesPerPoint(k) end
  local s = RG.FishSession()
  local mins = s and s.perHour and s.perHour > 0 and math.floor(catches / s.perHour * 60 + 0.5) or nil
  return { per = per, target = target, catches = catches, mins = mins, what = what }
end
-- What you've caught in a zone yourself: { [id] = percent }, and how many catches that's from
function RG.FishMyRates(zone)
  local d = RG.db and RG.db.fish
  local seen = d and d.seen and d.seen[zone]
  if not seen then return nil, 0 end
  local total = 0
  for _, n in pairs(seen) do total = total + n end
  if total == 0 then return nil, 0 end
  local out = {}
  for id, n in pairs(seen) do out[id] = n * 100 / total end
  return out, total
end

-- Artisan Fishing: Nat Pagle wants one of each of these (take his quest first: they only bite then)
RG.FISH_PAGLE = {
  { id = 16967, pool = "Feralas Ahi Fishing Location", where = "Verdantis River, Feralas" },
  { id = 16970, pool = "Misty Reed Mahi Mahi Fishing Location", where = "Misty Reed Strand, Swamp of Sorrows" },
  { id = 16968, pool = "Sar'theris Striker Fishing Location", where = "Sar'theris Strand, Desolace" },
  { id = 16969, pool = "Savage Coast Blue Sailfin Fishing Location", where = "Savage Coast, Stranglethorn Vale" },
}
local function poolSpot(name)
  for _, p in ipairs(RG.FISH_LOOT and RG.FISH_LOOT.pools or {}) do
    if p.name == name and p.spots and p.spots[1] then local s = p.spots[1]; return { s[1], s[2], s[3], name:gsub(" Fishing Location", "") } end
  end
end
RG.FishPoolSpot = poolSpot
-- { list = { {id, have, wp, where}, ... }, done = n } while Artisan is your next rank
function RG.FishPagle()
  local skill, max = RG.FishSkill()
  if not skill or (max or 0) >= 300 or skill < 150 then return nil end
  local out, done = {}, 0
  for _, f in ipairs(RG.FISH_PAGLE) do
    local have = RG.ItemCount(f.id)
    if have > 0 then done = done + 1 end
    out[#out + 1] = { id = f.id, have = have, wp = poolSpot(f.pool), where = f.where }
  end
  return { list = out, done = done }
end
-- Fishing milestones: your ranks, the camp objects Fishing gives you, and how many fish you've caught.
-- Each: { name, done, detail, need (what's left) }
local function knowsSpell(name)
  local ok, n = pcall(function()
    if C_Spell and C_Spell.GetSpellInfo then local i = C_Spell.GetSpellInfo(name); return i and i.name end
    return GetSpellInfo and (GetSpellInfo(name))
  end)
  return ok and n ~= nil
end
function RG.FishMilestones()
  local skill, max = RG.FishSkill()
  skill, max = skill or 0, max or 0
  local out = {}
  for _, r in ipairs(RG.FISH_RANKS) do
    local done = max >= r.max
    out[#out + 1] = { kind = "rank", name = r.name .. " Fishing", done = done, detail = done and ("Up to " .. r.max .. " skill") or r.how,
      need = not done and (skill < r.at and ("Fishing " .. r.at) or ("level " .. r.lvl)) or nil, wp = r.wp }
  end
  for _, o in ipairs(RG.CAMP_OBJECTS or {}) do
    if o.prof == "Fishing" then
      local has = knowsSpell(o.name)
      out[#out + 1] = { kind = "camp", name = o.name, done = has, detail = o.buff .. ". " .. o.how .. ".", need = not has and (skill < o.skill and ("Fishing " .. o.skill) or "learn it") or nil }
    end
  end
  local total = RG.db and RG.db.fish and RG.db.fish.total or 0
  for _, n in ipairs({ 100, 500, 1000, 5000 }) do
    out[#out + 1] = { kind = "catch", name = n .. " fish caught", done = total >= n, detail = "You've caught " .. total .. " in all.", need = total < n and (total .. " / " .. n) or nil }
  end
  local done = 0
  for _, m in ipairs(out) do if m.done then done = done + 1 end end
  return out, done
end
-- Speckled Tastyfish for the Extravaganza: how many you carry, and where the schools are
RG.TASTYFISH = 19807
function RG.FishTastyfish()
  return RG.ItemCount(RG.TASTYFISH), poolSpot("School of Tastyfish")
end
-- Your Fishing Rack or Fishing Hut (Camp.lua): uncommon or rare fish for an hour. Offered once per session.
function RG.FishCampTip()
  local skill = RG.FishSkill()
  if not skill or skill < 140 or not RG.Opt("fishCampTip") then return nil end
  local s = RG.FishSessionData
  if s.campTipHidden then return nil end
  local hut = skill >= 300
  return { name = hut and "Fishing Hut" or "Fishing Rack", what = hut and "rare fish for an hour, plus lures" or "uncommon fish for an hour, plus lures",
    mats = hut and "5 Simple Wood, 2 Bolt of Runecloth, 1 Seasonal Fish Steaks" or "2 Simple Wood, 1 Crystal Vial, 2 Raw Mithril Head Trout" }
end
table.insert(RG.OPTIONS, { key = "fishCampTip", label = "Remind me to set down my Fishing Rack or Hut when I start fishing", default = true })

-- Lines for the tracker's Fishing section: { text, right, onClick, tip }
function RG.FishTrackerLines()
  if not RG.FishActive() then return nil end
  local out = {}
  local skill, max = RG.FishSkill()
  local function open() if RG.ShowTab then RG.ShowTab("fish") end end
  if not skill then
    out[1] = { GOLD .. "Learn Fishing|r" .. GREY .. " from a Fishing trainer|r", nil, open }
    return out, nil
  end
  local per = RG.FishCatchesPerPoint(skill)
  local fc = RG.FishForecast()
  local eta = fc and fc.catches and (fc.mins and (" · " .. (fc.mins >= 60 and (math.floor(fc.mins / 60) .. "h " .. (fc.mins % 60) .. "m") or (fc.mins .. " min")) .. " to " .. fc.target) or (" · " .. fc.catches .. " catches to " .. fc.target)) or ""
  out[#out + 1] = { "|cffffffffSkill " .. skill .. "/" .. max .. "|r" .. GREY .. "  ·  " .. per .. " catch" .. (per > 1 and "es" or "") .. " a point" .. eta .. "|r", nil, open,
    "Your Fishing skill. At " .. skill .. " it takes about " .. per .. " catch" .. (per > 1 and "es" or "") .. " for each point." .. (fc and fc.catches and ("\nAbout " .. fc.catches .. " catches to " .. fc.target .. (fc.mins and (", around " .. fc.mins .. " minutes at this session's pace") or "") .. ".") or "") }
  if skill >= max and max < 300 then
    local r = RG.FishNextRank()
    if r then out[#out + 1] = { ORANGE .. "Capped: train " .. r.name .. "|r", nil, open, r.how } end
  end
  local z = RG.FishZone()
  if z then
    local t
    if z.status == "all" then t = GREEN .. "Every fish bites here|r"
    elseif z.status == "some" then t = ORANGE .. "Some fish get away|r" .. GREY .. " (need " .. z.full .. ", you have " .. z.eff .. ")|r"
    else t = RED .. "Too low to fish here|r" .. GREY .. " (need " .. z.min .. "+)|r" end
    out[#out + 1] = { t, nil, open, z.zone .. ": every fish bites at " .. z.full .. ", fishing starts at " .. math.max(1, z.min) .. ".\nYour skill " .. z.skill .. (z.pole > 0 and (" + pole " .. z.pole) or "") .. (z.lure and (" + lure " .. z.lure) or "") .. " = " .. z.eff .. "." }
  end
  if RG.HasPole() then
    local left = RG.FishLure()
    if left then
      out[#out + 1] = { GREY .. "Lure|r", (left < 60 and ORANGE or "|cffffffff") .. math.ceil(left / 60) .. " min|r" }
    elseif z and z.status ~= "all" then
      out[#out + 1] = { ORANGE .. "No lure on your pole|r", nil, open, "A lure adds 25 to 100 skill for 5-10 minutes so fewer fish get away." }
    end
  end
  for _, b in ipairs(RG.FishBuffs()) do
    if b.key == "food" or b.key == "camp" then
      out[#out + 1] = { GREY .. b.label .. "|r", b.left and ((b.warn and ORANGE or "|cffffffff") .. fmtLeft(b.left) .. "|r") or GREEN .. "on|r", nil, b.tip }
    end
  end
  local best = RG.FishBest()
  if best and best.bestEv and best.bestEv.ev > 0 then
    out[#out + 1] = { GREY .. "Worth catching|r", "|cffffffff" .. best.bestEv.name .. "|r", open, string.format("Best value here: %s (%.0f%% of catches, %s each). About %s per catch overall.", best.bestEv.name, best.bestEv.chance, fmtMoney(best.bestEv.value), fmtMoney(best.perCatch)) }
  end
  local s = RG.FishSession()
  if s and s.catches > 0 then
    out[#out + 1] = { GREY .. "This session|r", "|cffffffff" .. s.catches .. " fish|r" .. (s.perHour and (GREY .. "  ·  " .. s.perHour .. "/hr|r") or "") .. (s.gained > 0 and (GREEN .. "  +" .. s.gained .. "|r") or "") }
    if s.value and s.value > 0 then
      out[#out + 1] = { GREY .. "Catch value|r", "|cffffffff" .. fmtMoney(s.value) .. "|r" .. (s.goldPerHour and (GREY .. "  ·  " .. fmtMoney(s.goldPerHour) .. "/hr|r") or ""), open, "What this session's catches are worth at your AH scan prices (vendor price where there is none)." }
    end
  end
  local dst, dmin = RG.FishDerby()
  if dst == "on" then out[#out + 1] = { GREEN .. "Fishing Extravaganza is on|r", GREY .. fmtLeft(dmin * 60) .. " left|r", open, "Stranglethorn Fishing Extravaganza (Sundays from 2 pm server time). Turn in 40 Speckled Tastyfish to Riggle Bassbait in Booty Bay first." }
  elseif dst == "soon" and dmin < 12 * 60 then out[#out + 1] = { GREY .. "Fishing Extravaganza|r", "|cffffffffin " .. fmtLeft(dmin * 60) .. "|r", open, "Stranglethorn Fishing Extravaganza: Sundays from 2 pm server time (beta report)." } end
  local ct = RG.FishCampTip()
  if ct and s and s.catches > 0 and s.catches < 15 then
    out[#out + 1] = { GOLD .. "Set down your " .. ct.name .. "|r", nil, function() RG.FishSessionData.campTipHidden = true; if RG.QueueTracker then RG.QueueTracker() end end,
      ct.name .. ": " .. ct.what .. ".\nNeeds " .. ct.mats .. ".\nClick to hide this for the session." }
  end
  local pg = RG.FishPagle()
  if pg and pg.done > 0 and pg.done < 4 then out[#out + 1] = { GREY .. "Nat Pagle's fish|r", "|cffffffff" .. pg.done .. "/4|r", open, "The four fish Nat Pagle wants for Artisan Fishing (Fishing, on the Professions page)." } end
  local tf = RG.FishTastyfish()
  if dst == "on" and tf > 0 then out[#out + 1] = { GREY .. "Speckled Tastyfish|r", (tf >= 40 and GREEN or "|cffffffff") .. tf .. "/40|r", open, tf >= 40 and "Hurry to Riggle Bassbait in Booty Bay!" or "40 wins the Extravaganza: turn them in to Riggle Bassbait in Booty Bay." } end
  local cook, n = RG.CookNow()
  if n > 0 then
    out[#out + 1] = { GOLD .. "Cook " .. n .. " raw fish|r" .. GREY .. ": still levels Cooking|r", nil, open,
      "At your campfire: " .. cook[1].c.dish .. (cook[2] and (", " .. cook[2].c.dish) or "") .. "." }
  end
  return out, GREY .. (z and z.zone or "") .. "|r"
end

-- ---------------------------------------------------------------------------
-- Reminders (tracker)
-- ---------------------------------------------------------------------------
local baseReminders = RG.Reminders
function RG.Reminders()
  local out = baseReminders and baseReminders() or {}
  if (RG.IsAlt and RG.IsAlt()) or not RG.Plans or not RG.Plans("Fishing") then return out end
  local skill, max = RG.FishSkill()
  if skill and max and skill >= max and max < 300 then
    local r, st = RG.FishNextRank()
    if r and st == "ready" then
      out[#out + 1] = { FISH_ICON .. GOLD .. "Fishing capped at " .. max .. "|r" .. GREY .. ": get " .. r.name .. "|r", function() if RG.ShowTab then RG.ShowTab("fish") end end, 6 }
    end
  end
  -- cooking reminder only away from fishing (the Fishing section shows it then)
  if not RG.FishActive() and RG.Plans("Cooking") then
    local _, n = RG.CookNow()
    if n >= 5 then out[#out + 1] = { GOLD .. "Cook " .. n .. " raw fish|r" .. GREY .. " at your next campfire: they still level Cooking|r", function() if RG.ShowTab then RG.ShowTab("cook") end end, 7 } end
  end
  return out
end

-- ---------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------
local lureCounts = {}
local function snapshotLures() for id in pairs(LURE) do lureCounts[id] = countItem(id) end end
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "LOOT_OPENED", "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE", "BAG_UPDATE_DELAYED", "SKILL_LINES_CHANGED" }) do pcall(ev.RegisterEvent, ev, e) end
RG.RegisterPlayerEvent(ev, "UNIT_INVENTORY_CHANGED")
ev:SetScript("OnEvent", function(_, event, a1)
  if RG.IsAlt and RG.IsAlt() then return end
  if event == "PLAYER_LOGIN" then snapshotLures()
  elseif event == "LOOT_OPENED" then pcall(onCatch)
  elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_UPDATE" then pcall(scanCooking)
  elseif event == "BAG_UPDATE_DELAYED" then
    -- a lure used up while holding a pole = the lure on it now
    if RG.HasPole() then for id in pairs(LURE) do local c = countItem(id); if lureCounts[id] and c < lureCounts[id] then lastLure = id end end end
    snapshotLures()
  end
  if RG.FishActive() and RG.QueueTracker then RG.QueueTracker() end
end)
-- keep the lure timer moving on the tracker while fishing
if C_Timer and C_Timer.NewTicker then
  C_Timer.NewTicker(30, function() if RG.db and RG.FishActive() and RG.QueueTracker and not (InCombatLockdown and InCombatLockdown()) then RG.QueueTracker() end end)
end

local base = SlashCmdList.WAYPATH
SlashCmdList.WAYPATH = function(msg)
  local cmd = (msg or ""):match("^%s*(%S+)")
  cmd = cmd and cmd:lower()
  if cmd == "fish" or cmd == "cook" then if RG.ShowTab then RG.ShowTab(cmd) end return end
  return base(msg)
end

-- ---------------------------------------------------------------------------
-- Fishing sound mode: the game doesn't tell addons when a fish bites, so the
-- next best thing is to make the bobber's own splash impossible to miss.
-- While you fish: sound effects to full, music and ambience off, sound on in
-- the background. Your settings come back 30 seconds after your last cast.
-- When a cast ends without a catch, a ding and a quick flash say "cast again".
-- ---------------------------------------------------------------------------
table.insert(RG.OPTIONS, { key = "fishSound", label = "Loud bobber splash while fishing (music and ambience muted)", default = true })
table.insert(RG.OPTIONS, { key = "fishRecast", label = "Ding and screen flash when my bobber is gone (cast again)", default = true })
local FISHING_IDS = { [7620] = true, [7731] = true, [7732] = true, [18248] = true, [33095] = true, [51294] = true, [131474] = true }
local function isFishing(spellID)
  if RG.IsSecret and RG.IsSecret(spellID) then return false end
  if spellID and FISHING_IDS[spellID] then return true end
  local ok, name = pcall(function()
    if C_Spell and C_Spell.GetSpellInfo then local i = C_Spell.GetSpellInfo(spellID); return i and i.name end
    return GetSpellInfo and GetSpellInfo(spellID)
  end)
  return ok and name == "Fishing"
end
local SOUND_CVARS = { Sound_SFXVolume = "1.0", Sound_MusicVolume = "0", Sound_AmbienceVolume = "0", Sound_EnableSoundWhenGameIsInBG = "1" }
local saved, lastCast, castEndedAt, lootedAt
local function soundOn()
  if saved or not RG.Opt("fishSound") or not GetCVar or not SetCVar then return end
  saved = {}
  for k, v in pairs(SOUND_CVARS) do
    local ok, cur = pcall(GetCVar, k)
    if ok and cur then saved[k] = cur; pcall(SetCVar, k, v) end
  end
end
local function soundOff()
  if not saved then return end
  for k, v in pairs(saved) do pcall(SetCVar, k, v) end
  saved = nil
end
RG.FishSoundRestore = soundOff

local flash
local function recastAlert()
  if not RG.Opt("fishRecast") then return end
  if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.READY_CHECK or 8960, "Master") end
  if not flash then
    -- on the game world, so it still shows while immersive fishing hides the interface
    local parent = WorldFrame or UIParent
    flash = CreateFrame("Frame", nil, parent)
    flash:SetAllPoints(parent); flash:SetFrameStrata("FULLSCREEN_DIALOG"); flash:EnableMouse(false)
    flash.t = flash:CreateTexture(nil, "BACKGROUND"); flash.t:SetAllPoints()
    flash.t:SetTexture("Interface\\FullScreenTextures\\LowHealth"); flash.t:SetBlendMode("ADD"); flash.t:SetVertexColor(0.3, 0.7, 1)
  end
  local t = 0
  flash:SetAlpha(0.9); flash:Show()
  flash:SetScript("OnUpdate", function(self, dt)
    t = t + dt
    self:SetAlpha(math.max(0, 0.9 - t * 1.5))
    if t > 0.6 then self:Hide(); self:SetScript("OnUpdate", nil) end
  end)
  if UIErrorsFrame then UIErrorsFrame:AddMessage("Bobber gone: cast again", 0.4, 0.8, 1) end
end

local sev = CreateFrame("Frame")
for _, e in ipairs({ "LOOT_OPENED", "PLAYER_LOGOUT", "PLAYER_REGEN_DISABLED" }) do pcall(sev.RegisterEvent, sev, e) end
for _, e in ipairs({ "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP" }) do RG.RegisterPlayerEvent(sev, e) end   -- (your own casts only)
sev:SetScript("OnEvent", function(_, event, unit, _, spellID)
  if event == "PLAYER_LOGOUT" then soundOff() return end
  if event == "PLAYER_REGEN_DISABLED" then soundOff() return end -- in a fight: back to normal sound
  if event == "LOOT_OPENED" then lootedAt = GetTime() return end
  if unit ~= "player" or not isFishing(spellID) then return end
  if event == "UNIT_SPELLCAST_CHANNEL_START" then
    lastCast = GetTime(); castEndedAt = nil
    soundOn()
  elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
    castEndedAt = GetTime()
    local ended = castEndedAt
    -- no loot window right after the cast ended: the fish got away or the bobber timed out
    C_Timer.After(1.2, function()
      if castEndedAt == ended and not (lootedAt and lootedAt >= ended - 0.5) and not (InCombatLockdown and InCombatLockdown()) then recastAlert() end
    end)
  end
end)
if C_Timer and C_Timer.NewTicker then
  C_Timer.NewTicker(5, function()
    if saved and lastCast and GetTime() - lastCast > 30 and not (castEndedAt == nil) then soundOff() end
  end)
end
