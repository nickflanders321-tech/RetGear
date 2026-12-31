-- Battle.lua - the rules of the card duel (a pure engine: no frames, no game API, so it can be tested on its own).
-- Every card in the collection becomes a minion, a spell or a weapon, with stats and effects worked out from the
-- card itself, so a card always plays the same way. The duel follows the familiar rules: 30 health, a growing pool
-- of mana, 30-card decks, 7 minions a side, hand of 10, taunt, charge, divine shield, battlecries and deathrattles.
local ADDON, RG = ...
RG = RG or {}
local B = {}
RG.Battle = B
local floor, max, min, ceil = math.floor, math.max, math.min, math.ceil

B.MAXMANA, B.MAXHAND, B.MAXBOARD, B.DECK, B.HP = 10, 10, 7, 30, 30
B.KW = { taunt = "Taunt", charge = "Charge", rush = "Rush", shield = "Divine Shield", stealth = "Stealth", windfury = "Windfury", lifesteal = "Lifesteal", poison = "Poisonous" }
B.TRIBE_NAME = { beast = "Beast", undead = "Undead", demon = "Demon", dragonkin = "Dragon", elemental = "Elemental", humanoid = "Humanoid", pirate = "Pirate", elder = "Elder", mechanical = "Mech", giant = "Giant", creature = "Creature", camp = "Camp object" }
B.TRIBE_PLURAL = { beast = "Beasts", undead = "Undead", demon = "Demons", dragonkin = "Dragons", elemental = "Elementals", humanoid = "Humanoids", pirate = "Pirates", elder = "Elders", mechanical = "Mechs", giant = "Giants", creature = "Creatures" }
B.KWORDER = { "taunt", "charge", "rush", "shield", "stealth", "windfury", "lifesteal", "poison" }
B.defs = {}
-- going second: how the two seats are evened out (tuned by simulation, see tools/balance)
B.TUNE = { firstSkipDraw = false, secondExtra = 0, secondArmor = 5,
  minionBase = 0,    -- a vanilla minion has 2 * cost + minionBase stats
  kwExtra = { shield = 2, rush = 1, lifesteal = 1, taunt = 0, bc_heal = 1, dr_summon = 1, windfury = 1 },  -- extra stat price per keyword or effect
  archCost = { mend = -2, armor = -1, rally = -1, shadow = -1 } }    -- mana nudge per spell archetype

local function hash(s) local h = 5381; for i = 1, #s do h = (h * 33 + s:byte(i)) % 2147483629 end return h end
local function seeded(s) s = s % 2147483646 + 1; return function(n) s = (s * 48271) % 2147483647; return s % n + 1 end end
local function copy(t) local c = {}; for k, v in pairs(t) do c[k] = v end return c end

-- ---------------------------------------------------------------------------
-- Effects are small tables: { op = "dmg", n = 3, at = "t" }.  "at" says who it hits:
--   t = the chosen target, self = this minion, eface/fface = enemy/own hero, emin/fmin/min = all enemy/own/any minions,
--   fall = all your characters, all = everything, rand = random enemy character, randmin = random enemy minion
-- ---------------------------------------------------------------------------
local function dmg(n, at) return { op = "dmg", n = n, at = at or "t" } end
local function heal(n, at) return { op = "heal", n = n, at = at or "t" } end
local function buff(a, h, at, temp) return { op = "buff", a = a, h = h, at = at or "t", temp = temp } end
local function kwop(k, at) return { op = "kw", k = k, at = at or "t" } end
local function draw(n) return { op = "draw", n = n or 1 } end
local function armor(n) return { op = "armor", n = n } end
local function summon(n, tok) return { op = "summon", n = n, tok = tok } end
local function weaponOp(a, d) return { op = "weapon", a = a, d = d } end
local function freeze(at) return { op = "freeze", at = at or "t" } end

local TOKENS = {   -- what summoning cards bring along
  beast = { name = "Wolf Pup", atk = 1, hp = 1, icon = "Ability_Hunter_Pet_Wolf" },
  undead = { name = "Skeleton", atk = 1, hp = 1, icon = "Spell_Shadow_AnimateDead" },
  demon = { name = "Imp", atk = 1, hp = 1, icon = "Spell_Shadow_SummonImp" },
  dragonkin = { name = "Whelp", atk = 1, hp = 1, icon = "INV_Misc_Head_Dragon_01" },
  elemental = { name = "Spark", atk = 1, hp = 1, icon = "Spell_Fire_Fire" },
  pirate = { name = "Defias Pirate", atk = 1, hp = 1, icon = "INV_Helmet_30" },
  humanoid = { name = "Recruit", atk = 1, hp = 1, icon = "Ability_Warrior_Charge" },
  mechanical = { name = "Gizmo", atk = 1, hp = 1, icon = "INV_Misc_Gear_01" },
  creature = { name = "Hatchling", atk = 1, hp = 1, icon = "Ability_Hunter_Pet_Wolf" },
  guard = { name = "Guardian", atk = 1, hp = 2, icon = "INV_Shield_06", kw = { taunt = true } },
  image = { name = "Mirror Image", atk = 0, hp = 2, icon = "Spell_Magic_LesserInvisibilty", kw = { taunt = true } },
  recruit = { name = "Militia", atk = 1, hp = 1, icon = "Ability_Warrior_Charge" },
  hand = { name = "Silver Hand Recruit", atk = 1, hp = 1, icon = "Spell_Holy_PrayerOfHealing" },
}
local TOKEN_TRIBE = { pirate = "pirate", beast = "beast", undead = "undead", demon = "demon", dragonkin = "dragonkin", elemental = "elemental", mechanical = "mechanical", creature = "beast" }
local function tok(kind, n, a, h, extra)
  local t = copy(TOKENS[kind] or TOKENS.humanoid); t.atk = a or t.atk; t.hp = h or t.hp
  if extra then t.kw = copy(extra) end
  t.token = true; t.tribe = t.tribe or TOKEN_TRIBE[kind]
  return t
end
B.TOKENS = TOKENS
-- a creature that calls its young calls its own kind (a shark's were wolf pups): name -> who comes, its icon
local YOUNG = {
  ["Leech Widow"] = { "Spiderling", "Ability_Hunter_Pet_Spider" }, ["Darkmist Widow"] = { "Darkmist Spiderling", "Ability_Hunter_Pet_Spider" },
  ["Lord Condar"] = { "Buzzard", "Ability_Hunter_Pet_Vulture" }, ["Pridewing Patriarch"] = { "Pridewing Wyvern", "Ability_Mount_Wyvern_01" },
  ["Thicket Lurker"] = { "Thicket Hatchling", "Ability_Hunter_Pet_Raptor" }, ["Ravasaur Matriarch"] = { "Ravasaur Hatchling", "Ability_Hunter_Pet_Raptor" },
  ["Araga"] = { "Mountain Cub", "Ability_Hunter_Pet_Cat" }, ["Broken Tooth"] = { "Cougar Cub", "Ability_Hunter_Pet_Cat" },
  ["Rippa"] = { "Young Frenzy", "INV_Misc_Fish_02" }, ["Matriarch Bristlefur"] = { "Bristlefur Cub", "Ability_Hunter_Pet_Bear" }, ["Lieutenant Skarresh"] = { "Salamander Hatchling", "Spell_Fire_Fire" },
}
local function rename(ops, y)
  for _, o in ipairs(ops or {}) do if o.op == "summon" and o.tok and (o.tok.name == "Wolf Pup" or o.tok.name == "Hatchling") then o.tok.name, o.tok.icon = y[1], y[2] end end
end

-- ---------------------------------------------------------------------------
-- Describing a card in words
-- ---------------------------------------------------------------------------
local function stat(a, h) if (h or 0) == 0 then return "+" .. a .. " Attack" end return "+" .. a .. "/+" .. h end
local NUM = { "one", "two", "three", "four", "five", "six", "seven" }
local function an(n) n = tostring(n); return (n:sub(1, 1) == "8" or n == "11" or n == "18") and "an " or "a " end
local function a_an(tribe) return ((tribe == "undead" or tribe == "elemental" or tribe == "elder") and "an " or "a ") .. (B.TRIBE_NAME[tribe] or tribe) end
local function plural(n)
  local head, tail = n:match("^(.-)( of .+)$")
  if head then return plural(head) .. tail end
  if n:find("olf$") then return n:sub(1, -2) .. "ves" end
  if n:find("Sheep$") or n:find("Spawn$") or n:find("Brood$") or n:find("Undead$") or n:find("Naga$") then return n end
  if n:find("man$") and not n:find("[Hh]uman$") and not n:find("[Ss]haman$") then return n:sub(1, -3) .. "en" end
  if n:find("[^aeiou]y$") then return n:sub(1, -2) .. "ies" end
  return n .. "s"
end
-- who the card you are reading may pick (its Battlecry or spell): written into the effect
local PICK
local PICKED = { emin = "an enemy minion", fmin = "a friendly minion", min = "a minion", enemy = "an enemy", friend = "a friendly character", esmall = "an enemy minion with 3 or less Attack", ebig = "an enemy minion with 5 or more Attack", edmg = "a damaged enemy minion" }
local opsText
local function condText(c)
  if c.k == "hold" then return "If you're holding " .. a_an(c.tribe) end
  if c.k == "ctrl" then return "If you control " .. (c.tribe == "elder" and "another Elder" or a_an(c.tribe)) end
  if c.k == "last" then return "If you played " .. a_an(c.tribe) .. " last turn" end
  if c.k == "weapon" then return "If you have a weapon" end
  if c.k == "died" then return "If " .. c.key .. " died this game" end
  if c.k == "armor" then return "If you have Armor" end
  if c.k == "hurt" then return "If your hero is damaged" end
  if c.k == "spell" then return "If you cast a spell this turn" end
  return "If"
end
-- who an effect with a filter reaches ("all enemy minions with 2 or less Attack", "all Undead")
local function fltText(o)
  local f, side = o.flt, o.at == "emin" and "enemy " or o.at == "fmin" and "friendly " or ""
  if f.tribe then return "all " .. side .. (B.TRIBE_PLURAL[f.tribe] or f.tribe) end
  if f.hurt then return "all damaged " .. side .. "minions" end
  return "all " .. side .. "minions with " .. (f.maxatk and (f.maxatk .. " or less") or (f.minatk .. " or more")) .. " Attack"
end
local FLT_TEXT = {
  dmg = function(o) return "Deal " .. o.n .. " damage to " .. fltText(o) end,
  destroy = function(o) return "Destroy " .. fltText(o) end,
  bounce = function(o) return "Return " .. fltText(o) .. " to their owner's hand" end,
  freeze = function(o) return "Freeze " .. fltText(o) end,
  buff = function(o) return "Give " .. fltText(o) .. " " .. (o.h == 0 and "+" .. o.a .. " Attack" or "+" .. o.a .. "/+" .. o.h) end,
}
local POOLNAME = { spell = "spell", minion = "minion", class = "card from your class", weapon = "weapon", legendary = "Legendary card" }
local function opText(o, first)
  local op, at = o.op, o.at
  if o.text then return o.text end
  if FLT_TEXT[op] and o.flt then return FLT_TEXT[op](o) end
  if op == "hero" then return "Give your hero +" .. o.a .. " Attack this turn"
  elseif op == "if" then
    local t = opsText(o.ops)
    local s = condText(o.cond) .. ", " .. t:sub(1, 1):lower() .. t:sub(2)
    if o.els then s = s .. ". Otherwise, " .. opsText(o.els):gsub("^%u", string.lower) end
    return s
  elseif op == "split" then return "Deal " .. o.n .. " damage randomly split among all enemies"
  elseif op == "discover" then return "Discover " .. (POOLNAME[o.pool] and "a " .. POOLNAME[o.pool] or a_an(o.pool))
  elseif op == "give" then local d = B.defs[o.key]; return "Add " .. (o.n and o.n > 1 and (o.n .. " ") or "") .. (d and d.name or o.key) .. (o.n and o.n > 1 and "s" or "") .. " to your hand"
  elseif op == "ramp" then return "Gain " .. (o.n == 1 and "an empty Mana Crystal" or (o.n .. " empty Mana Crystals"))
  elseif op == "wbuff" then return "Give your weapon +" .. o.a .. (o.d and o.d > 0 and ("/+" .. o.d) or " Attack")
  elseif op == "armordmg" then return "Deal damage equal to your Armor"
  elseif op == "bounce" then return at == "randmin" and "Return a random enemy minion to its owner's hand" or "Return " .. (PICKED[PICK or ""] or "a minion") .. " to " .. (PICK == "fmin" and "your" or "its owner's") .. " hand"
  elseif op == "transform" then return "Transform " .. (PICKED[PICK or ""] or "a minion") .. " into " .. an(o.tok.atk) .. o.tok.atk .. "/" .. o.tok.hp .. " " .. o.tok.name
  elseif op == "nop" then return ""
  elseif op == "tutor" then return "Draw " .. a_an(o.pool) .. " from your deck"
  elseif op == "steal" then return at == "t" and "Take control of " .. (PICKED[PICK or ""] or "an enemy minion") or "Take control of a random enemy minion"
  elseif op == "revive" then return "Summon " .. (o.n == 1 and "a random friendly minion" or (o.n .. " random friendly minions")) .. " that died this game"
  elseif op == "root" then return (at == "t" or at == "it") and (at == "t" and "Web an enemy minion: it can't attack" or "that minion can't attack until silenced") or at == "randmin" and "Web a random enemy minion: it can't attack" or "Enemy minions can't attack until they are silenced"
  elseif op == "copyhand" then return "Add a copy of a minion to your hand"
  elseif op == "tax" then return "Enemy spells cost (" .. o.n .. ") more next turn"
  elseif op == "disarm" then return "Destroy your opponent's weapon"
  elseif op == "discount" then return "The next card you play this turn costs (" .. o.n .. ") less"
  elseif op == "ready" then return "it may attack again"
  elseif op == "swaphp" then return "Swap Health with a minion"
  elseif op == "gainsp" then return "Gain Spell Damage +" .. o.n
  elseif op == "dmg" then
    local who = ({ emin = " to all enemy minions", min = " to all minions", eface = " to the enemy hero", rand = " to a random enemy", randmin = " to a random enemy minion", fface = " to your hero", all = " to all characters", eall = " to all enemies", it = " to it", allo = " to all other characters", mother = " to all other minions", big = " to the enemy minion with the most Health", self = " to this minion", fmin = " to all friendly minions", fother = " to your other minions", adj = " to the minions next to it" })[at] or at == "t" and PICKED[PICK or ""] and " to " .. PICKED[PICK] or ""
    return "Deal " .. o.n .. " damage" .. who
  elseif op == "heal" then
    local who = ({ fface = " to your hero", fall = " to all friendly characters", self = " to this minion" })[at] or ""
    if at == "t" and PICK == "fmin" then who = " to a friendly minion" end
    return "Restore " .. o.n .. " Health" .. who
  elseif op == "buff" then
    local s = (o.h == 0 and not o.temp) and stat(o.a, 0) or (o.h == 0 and ("+" .. o.a .. " Attack") or ("+" .. o.a .. "/+" .. o.h))
    local tail = o.temp and " this turn" or ""
    if at == "t" then return "Give a friendly minion " .. s .. tail elseif at == "fmin" then return "Give your minions " .. s .. tail
    elseif at == "fother" then return "Give your other minions " .. s .. tail
    elseif at == "ftribe" then return (o.all and "Give your " or "Give your other ") .. (B.TRIBE_PLURAL[o.tribe] or o.tribe) .. " " .. s .. tail
    elseif at == "it" then return "give it " .. s .. tail
    else return "Gain " .. s .. tail end
  elseif op == "kw" then
    local k = B.KW[o.k]
    if at == "t" then return "Give a friendly minion " .. k elseif at == "fmin" then return "Give your minions " .. k elseif at == "it" then return "give it " .. k else return "Gain " .. k end
  elseif op == "draw" then return o.n == 1 and "Draw a card" or ("Draw " .. o.n .. " cards")
  elseif op == "armor" then return "Gain " .. o.n .. " Armor"
  elseif op == "summon" then
    local t = o.tok or (o.pick and o.pick[1])
    if o.pick then return "Summon a random " .. (o.what or "Totem") end
    local kws = ""
    if t.kw then local l = {}; for _, k in ipairs(B.KWORDER) do if t.kw[k] then l[#l + 1] = B.KW[k] end end; if #l > 0 then kws = " with " .. table.concat(l, ", ") end end
    if o.n == 1 then return "Summon " .. an(t.atk) .. t.atk .. "/" .. t.hp .. " " .. t.name .. kws end
    local pl = plural(t.name)
    return "Summon " .. (NUM[o.n] or o.n) .. " " .. t.atk .. "/" .. t.hp .. " " .. pl .. kws
  elseif op == "destroy" then return at == "all" and "Destroy all minions" or at == "mother" and "Destroy all other minions" or at == "randmin" and "Destroy a random enemy minion" or ("Destroy " .. (o.what or PICKED[PICK or ""] or "a minion"))
  elseif op == "freeze" then
    if at == "emin" then return "Freeze all enemy minions" end
    if at == "randmin" then return "Freeze a random enemy minion" end
    if at == "it" then return "Freeze it" end
    return first and ("Freeze " .. (PICKED[PICK or ""] or "a character")) or "Freeze it"
  elseif op == "silence" then return at == "emin" and "Silence all enemy minions" or "Silence " .. (PICKED[PICK or ""] or "a minion")
  elseif op == "mana" then return "Gain " .. o.n .. " Mana Crystal" .. (o.n == 1 and "" or "s") .. " this turn only"
  elseif op == "weapon" then return "Equip " .. (o.name and (o.name .. ", ") or "") .. an(o.a) .. o.a .. "/" .. o.d .. " weapon"
  end
  return ""
end
opsText = function(ops)
  local parts = {}
  local i = 1
  ops = ops or {}
  while i <= #ops do
    local o, n = ops[i], ops[i + 1]
    if o.hide then i = i + 1
    elseif o.op == "tutor" and n and n.op == "tutor" and n.pool == o.pool and not o.text then
      parts[#parts + 1] = "Draw 2 " .. (B.TRIBE_PLURAL[o.pool] or (o.pool .. "s")) .. " from your deck"; i = i + 2
    elseif o.op == "kw" and n and n.op == "kw" and n.at == o.at then
      parts[#parts + 1] = opText(o, i == 1) .. " and " .. B.KW[n.k]; i = i + 2
    elseif o.op == "buff" and o.at == "t" and not o.temp and not o.text and n and n.op == "kw" and n.at == "t" and not n.text and not n.hide then
      local n2 = ops[i + 2]
      local two = n2 and n2.op == "kw" and n2.at == "t" and not n2.text and not n2.hide
      parts[#parts + 1] = opText(o, i == 1) .. (two and ", " or " and ") .. B.KW[n.k] .. (two and " and " .. B.KW[n2.k] or ""); i = i + (two and 3 or 2)
    else parts[#parts + 1] = opText(o, i == 1); i = i + 1 end
  end
  for i = 2, #parts do parts[i] = parts[i]:sub(1, 1):upper() .. parts[i]:sub(2) end
  for i = #parts, 2, -1 do   -- (the same thing done twice is said once)
    if parts[i]:lower() == parts[i - 1]:lower() then
      local one = parts[i - 1]
      local two = one:gsub("^([Dd]iscover) an? (%a+)$", "%1 two %2s"):gsub("^([Aa]dd) a Coin ", "%1 two Coins ")
      parts[i - 1] = two ~= one and two or one .. " twice"; table.remove(parts, i)
    end
  end
  return table.concat(parts, ". ")
end
B.opsText = opsText

local function lower1(t) return t:sub(1, 1):lower() .. t:sub(2) end
local WHEN = { spell = "Whenever you cast a spell, ", heal = "Whenever a character is healed, ", armor = "Whenever you gain Armor, ", hurt = "Whenever this takes damage, ",
  attack = "After this attacks, ", kill = "After this attacks and kills a minion, ", hero = "Whenever your hero attacks, ", start = "At the start of your turn, ",
  espell = "Whenever your opponent casts a spell, ", edeath = "Whenever an enemy minion dies, ", card = "Whenever you play a card, " }
local function trigText(t)
  local a = t.tribe and a_an(t.tribe) or "a minion"
  local when = t.ev == "summon" and "Whenever you summon " .. a .. ", "
    or t.ev == "death" and (t.tribe and "Whenever another friendly " .. (B.TRIBE_NAME[t.tribe] or t.tribe) .. " dies, " or t.real and "Whenever another friendly minion card dies, " or "Whenever another friendly minion dies, ")
    or WHEN[t.ev] or ""
  return when .. lower1(opsText(t.ops))
end
local function flagText(f, parts)
  if f.noatk then parts[#parts + 1] = "Can't attack" end
  if f.cleave then parts[#parts + 1] = "Also damages the minions next to whomever this attacks" end
  if f.vs then parts[#parts + 1] = "Deals double damage to " .. (B.TRIBE_PLURAL[f.vs] or f.vs) end
  if f.bc2 then parts[#parts + 1] = "Your Battlecries trigger twice" end
  if f.dr2 then parts[#parts + 1] = "Your minions' Deathrattles trigger twice" end
  if f.cheap then parts[#parts + 1] = "Your " .. (f.cheap.tribe and (B.TRIBE_PLURAL[f.cheap.tribe] or f.cheap.tribe) or f.cheap.type .. "s") .. " cost (" .. f.cheap.n .. ") less" end
end
function B.describe(d)
  local parts = {}
  PICK = d.tgt
  if d.type == "minion" then
    local l = {}
    for _, k in ipairs(B.KWORDER) do if d.kw and d.kw[k] then l[#l + 1] = B.KW[k] end end
    if #l > 0 then parts[#parts + 1] = table.concat(l, ", ") end
    if d.sp then parts[#parts + 1] = "Spell Damage +" .. d.sp end
    if d.fl then flagText(d.fl, parts) end
    if d.bc then parts[#parts + 1] = "Battlecry: " .. opsText(d.bc) end
    if d.combo then parts[#parts + 1] = "Combo: " .. opsText(d.combo) end
    if d.dr then parts[#parts + 1] = "Deathrattle: " .. opsText(d.dr) end
    if d.eot then
      local t = opsText(d.eot)
      parts[#parts + 1] = "At the end of your turn, " .. t:sub(1, 1):lower() .. t:sub(2)
    end
    if d.trig then
      parts[#parts + 1] = trigText(d.trig)
    end
  else
    parts[#parts + 1] = opsText(d.ops)
    if d.type == "weapon" then
      -- (a weapon's own abilities: a class weapon's Battlecry was never written on it)
      local w = d.wp or {}
      local l = {}
      for _, k in ipairs(B.KWORDER) do if w.kw and w.kw[k] then l[#l + 1] = B.KW[k] end end
      if #l > 0 then parts[#parts + 1] = table.concat(l, ", ") end
      if w.ranged then parts[#parts + 1] = "Your hero takes no damage when attacking" end
      if w.vs then parts[#parts + 1] = "Double damage to " .. (B.TRIBE_PLURAL[w.vs] or w.vs) end
      if d.bc then parts[#parts + 1] = "Battlecry: " .. opsText(d.bc) end
      if w.hit then parts[#parts + 1] = "After your hero attacks, " .. lower1(opsText(w.hit)) end
      if w.trig then parts[#parts + 1] = trigText(w.trig) end
      if w.dr then parts[#parts + 1] = "Deathrattle: " .. opsText(w.dr) end
    end
    if d.combo then parts[#parts + 1] = "Combo: " .. opsText(d.combo) end
  end
  if d.ol and d.ol > 0 then parts[#parts + 1] = "Overload: (" .. d.ol .. ")" end
  local s = table.concat(parts, ". ")
  if s ~= "" then s = s .. "." end
  return s
end

-- ---------------------------------------------------------------------------
-- Turning a card into a playable one
-- ---------------------------------------------------------------------------
local WEAPONS = {}
for w in ("sword blade axe dagger mace hammer staff stave wand spear polearm bow crossbow gun fist claw scythe reaver cleaver halberd glaive rapier scimitar katana talon slayer maul club cudgel lance pike knife thrasher bludgeon crusher rod flail whip"):gmatch("%a+") do WEAPONS[#WEAPONS + 1] = w end
local SLOT = {   -- piece of gear -> the sorts of spell it becomes (one of them, by its name)
  { "candy candies chocolate chocolates cookie milk cake treat treats bun pie egg ale wine stew bread pudding punch cider sampler bouquet rose petals", "snack" },
  { "ring band signet seal loop", "buff rally discover tribal" },
  { "boot treads sandals footwraps greaves stompers slippers walkers", "charge quick vanish" },
  { "helm helmet crown circlet cowl hood mask coif visor cap headband", "silence discover draw" },
  { "chest breastplate vest tunic robe chestguard hauberk armor plate jerkin brigandine vestments", "armor bastion mend" },
  { "shield buckler bulwark aegis barricade", "bastion armor" },
  { "cloak cape drape shroud mantle", "shadow vanish quick" },
  { "gloves gauntlets bracers bindings wristguards handguards grips mitts fists", "frenzy smite disarm split" },
  { "belt girdle waistband cord sash", "mend armor sap" },
  { "pants leggings legguards kilt legplates breeches", "summon bastion charge" },
  { "necklace amulet pendant choker talisman medallion charm idol libram totem relic orb sphere tome book scroll trinket figurine", "draw tutor discover split" },
  { "potion elixir flask vial phial", "heal coin frenzy sap" },
  { "shoulders shoulderpads spaulders pauldrons epaulets", "rally buff armor" },
}
local ZONE = {   -- places by their feel
  { "frost ice winter snow alterac dun glacier cold chill wintergrasp", "blizzard freeze freezeall" },
  { "burning searing blackrock ember lava fire hell flame molten forge", "aoe burn split" },
  { "plague scourge naxx dead stratholme dark tomb crypt grave undercity graveyard cemetery barrow", "nova raise sap" },
  { "forest glade grove wood teldrassil elwynn moonglade duskwood darkshore ashenvale feralas garden", "mend web heal" },
  { "stronghold keep fort gate watch hold bastion citadel tower garrison barracks", "bastion armor summon" },
  { "camp village town city harbor port market inn farm farmstead orchard ranch stead post", "summon rally draw" },
  { "mountain peak spire highland range rock cliff crag canyon ridge pass mine quarry excavation", "quake armor weaponize" },
  { "swamp marsh mire pit fen lake river falls sea coast shore bay isle island water pool", "freeze vanish mend" },
  { "temple shrine altar sanctum monastery abbey chapel library", "discover heal smite" },
  { "den lair burrow hive nest cave cavern caverns warren", "brood kill web" },
  { "ruins ancient vault hall halls ossuary", "draw tutor transform" },
}
local function words2(s) local w = {}; for x in s:gmatch("[%w_]+") do w[#w + 1] = x end return w end
local function words(s) local w = {}; for x in s:lower():gmatch("%a+") do w[#w + 1] = x end return w end
local function pickWord(r, s) local l = words2(s); return l[r(#l)] end
local function matchList(name, list)
  local ws = words(name)
  for _, row in ipairs(list) do
    for k in row[1]:gmatch("%a+") do
      for _, w in ipairs(ws) do
        if w == k or w == k .. "s" or (#k >= 4 and w:sub(-#k) == k) then return row[2] end
      end
    end
  end
end
local fromDesign
-- (what an item really is: ArcadeItemHomes.lua; its name only says it for one the game's tables don't have yet)
local SLOT_ARCH = { head = "silence discover draw", neck = "draw tutor discover split", shoulder = "rally buff armor", chest = "armor bastion mend", waist = "mend armor sap", legs = "summon bastion charge",
  feet = "charge quick vanish", wrist = "frenzy smite disarm split", hands = "frenzy smite disarm split", finger = "buff rally discover tribal", trinket = "draw tutor discover split", shield = "bastion armor",
  back = "shadow vanish quick", held = "draw tutor discover split" }
local function isWeapon(name)
  local s = RG.ARCADE_ITEM_SLOT and RG.ARCADE_ITEM_SLOT[name]
  if s then return s == "weapon" end
  for _, w in ipairs(words(name)) do
    for _, k in ipairs(WEAPONS) do if w == k or w == k .. "s" or (#k >= 4 and w:sub(-#k) == k) then return true end end
  end
end

-- spell archetypes: function(cost) -> ops, target spec, (cost override)
local ARCH = {}
ARCH.bolt = function(c) return { dmg(c <= 3 and c + 1 or c + 2) }, "any" end
ARCH.smite = function(c) return { dmg(c + 2) }, "emin" end
ARCH.burn = function(c) return { dmg(c + 2, "eface") } end
ARCH.heal = function(c) return { heal(c * 2 + 2) }, "friend" end
ARCH.mend = function(c) if c >= 3 then return { heal(c + 1, "fall"), draw(1) } end return { heal(c + 2, "fall") } end
ARCH.buff = function(c) local a = floor(c * 0.8 + 1); return { buff(a, c < 3 and a - 1 or a) }, "fmin" end
ARCH.rally = function(c) local n = c >= 6 and 2 or 1; if c >= 4 and c < 6 then return { buff(1, 1, "fmin"), draw(1) } end return { buff(n, n, "fmin") } end
ARCH.draw = function(c) if c >= 2 and c % 2 == 0 then return { draw(c / 2), armor(2) } end return { draw(floor((c + 1) / 2)) } end
ARCH.aoe = function(c) return { dmg(ceil(c / 2), "emin") } end
ARCH.quake = function(c) return { dmg(floor(max(c, 2) / 2) + 1, "min") }, nil, max(c, 2) end
ARCH.armor = function(c) if c >= 3 then return { armor(c + 2), draw(1) } end return { armor(c * 2) } end
ARCH.summon = function(c) local n = min(3, floor(c / 2) + 1); local s = max(1, floor((2 * c + 1) / n / 2)); return { summon(n, tok("recruit", n, s, s)) } end
ARCH.kill = function(c)   -- (one price for one effect: a small one, a big one, any one, any one and more)
  local d = { op = "destroy", at = "t" }
  if c <= 4 then return { d }, "esmall", 4 elseif c == 5 then return { d }, "ebig", 4 elseif c <= 7 then return { d }, "emin", 6 end
  return { d, armor(4) }, "emin", 7
end
ARCH.web = function(c) if c >= 4 then return { { op = "root", at = "t" }, draw(1) }, "emin", 5 end return { { op = "root", at = "t" } }, "emin", 4 end
ARCH.vanish = function(c) if c >= 4 then return { { op = "bounce", at = "t" }, draw(1) }, "emin", 4 end return { { op = "bounce", at = "t" } }, "min", 2 end
ARCH.disarm = function(c) if c >= 4 then return { { op = "disarm" }, draw(2) }, nil, 4 end return { { op = "disarm" }, armor(3) }, nil, 2 end
ARCH.transform = function(c) return { { op = "transform", at = "t", tok = { name = "Sheep", atk = 1, hp = 1, icon = "Spell_Nature_Polymorph", token = true, tribe = "beast" } } }, "emin", 5 end
ARCH.split = function(c) return { { op = "split", n = c + 2 } } end
ARCH.quick = function(c) local n = c >= 4 and 2 or 1; return { draw(n), { op = "discount", n = n } }, nil, n * 2 end
ARCH.discover = function(c) if c >= 4 then return { { op = "discover", pool = "class" }, draw(1) }, nil, 3 end return { { op = "discover", pool = c % 2 == 0 and "minion" or "spell" } }, nil, 2 end
ARCH.sap = function(c) return { dmg(c, "eface"), heal(c, "fface") } end
ARCH.raise = function(c) if c >= 4 then return { { op = "revive", n = 2 } }, nil, 6 end return { { op = "revive", n = 1 } }, nil, 3 end
ARCH.freezeall = function(c) if c >= 4 then return { freeze("emin"), draw(2) }, nil, 5 end return { freeze("emin") }, nil, 3 end
ARCH.weaponize = function(c) local a = floor(c / 2) + 1; return { { op = "weapon", a = a, d = 2 } } end
ARCH.snack = function(c) if c % 3 == 0 then return { buff(1, 1), heal(2, "fface") }, "fmin", 1 elseif c % 3 == 1 then return { heal(5) }, "friend", 1 end return { heal(4), draw(1) }, "friend", 2 end
-- (these three need a tribe: the set's own, or any tribe a card can be about)
ARCH.muster = function(c, tr) local s = max(1, floor(c / 2) + 1); return { { op = "tutor", pool = tr }, summon(1, tok(tr, 1, s, s)) }, nil, c + 1 end
ARCH.kin = function(c, tr) local n = c >= 4 and 2 or 1; return { { op = "buff", a = n, h = n, at = "ftribe", tribe = tr, all = true }, { op = "tutor", pool = tr } }, nil, n * 2 end
ARCH.tribal = function(c, tr) return { { op = "tutor", pool = tr }, armor(c) }, nil, max(1, c - 1) end
ARCH.brood = function(c, tr) local n = min(5, c + 1); return { summon(n, tok(tr)) } end
ARCH.tutor = function(c, tr) return { { op = "tutor", pool = tr }, { op = "tutor", pool = tr } }, nil, 2 end
ARCH.silence = function(c) return { { op = "silence", at = "t" }, draw(1) }, "min", 1 end
ARCH.freeze = function(c) return { dmg(c + 1), freeze("t") }, "enemy" end
ARCH.blizzard = function(c) return { dmg(max(1, ceil(c / 3)), "emin"), freeze("emin") }, nil, max(c, 3) end
ARCH.charge = function(c) return { buff(2, 0), kwop("charge") }, "fmin", min(c, 2) end
ARCH.bastion = function(c) if c >= 4 then return { buff(2, 2), kwop("taunt"), kwop("shield") }, "fmin", 4 elseif c == 3 then return { buff(1, 3), kwop("taunt") }, "fmin", 2 end return { kwop("taunt"), kwop("shield") }, "fmin", 2 end
ARCH.shadow = function(c) return { buff(1, 0), kwop("stealth") }, "fmin", min(max(c, 1), 3) end
ARCH.frenzy = function(c) c = max(c, 1); return { buff(c + 1, 1) }, "fmin", c end
ARCH.nova = function(c) local n = max(1, ceil(c / 2.5)); return { dmg(n, "emin"), heal(n, "fall") }, nil, max(c, 4) end
ARCH.coin = function() return { { op = "mana", n = 2 } }, nil, 0 end
ARCH.wipe = function() return { { op = "destroy", at = "all" } }, nil, 7 end
ARCH.tap = function() return { dmg(2, "fface"), draw(2) }, nil, 1 end
local POOLS = {
  { "bolt", "smite", "heal", "buff", "draw", "aoe", "silence", "charge", "shadow", "armor", "summon", "freeze", "tap", "burn", "frenzy", "vanish", "quick", "discover", "split", "sap", "disarm", "tribal", "raise" },
  { "bolt", "smite", "mend", "buff", "rally", "draw", "aoe", "armor", "summon", "freeze", "blizzard", "bastion", "nova", "kill", "burn", "frenzy", "web", "vanish", "split", "sap", "kin", "brood", "discover", "transform", "weaponize", "freezeall", "tutor" },
  { "bolt", "smite", "mend", "rally", "draw", "aoe", "quake", "armor", "summon", "kill", "nova", "frenzy", "blizzard", "burn", "web", "transform", "split", "sap", "raise", "brood", "muster", "weaponize" },
  { "bolt", "quake", "draw", "aoe", "summon", "rally", "kill", "burn", "frenzy", "split", "raise", "sap" },
}
local function poolFor(c) return POOLS[c <= 2 and 1 or c <= 4 and 2 or c <= 6 and 3 or 4] end

-- minion features: each returns what it adds and what it costs in stats
local FEATURES = {}
local function F(name, minc, maxc, fn) FEATURES[name] = { min = minc, max = maxc, fn = fn } end
F("taunt", 1, 10, function(d) d.kw.taunt = true; return 1, 0.7 end)
F("charge", 1, 5, function(d) d.kw.charge = true; return 2, 0.3 end)
F("rush", 2, 8, function(d) d.kw.rush = true; return 1, 0.4 end)
F("shield", 1, 8, function(d) d.kw.shield = true; return 2, 0.5 end)
F("stealth", 2, 8, function(d) d.kw.stealth = true; return 1, 0.4 end)
F("windfury", 3, 10, function(d) d.kw.windfury = true; return 2, 0.35 end)
F("lifesteal", 2, 10, function(d) d.kw.lifesteal = true; return 2, 0.5 end)
F("poison", 2, 8, function(d) d.kw.poison = true; return 3, 0.5 end)
F("bc_dmg", 1, 10, function(d) local n = 1 + floor(d.cost / 3); d.bc = { dmg(n) }; d.tgt = "any"; return 2 * n end)
F("bc_heal", 2, 10, function(d) local n = d.cost; d.bc = { heal(n) }; d.tgt = "friend"; return 1 + floor(n / 3) end)
F("bc_buff", 2, 10, function(d) local n = d.cost >= 5 and 2 or 1; d.bc = { buff(n, n) }; d.tgt = "fmin"; return 2 * n end)
F("bc_draw", 3, 10, function(d) local n = d.cost >= 6 and 2 or 1; d.bc = { draw(n) }; return 2 * n end)
F("bc_armor", 2, 10, function(d) d.bc = { armor(d.cost) }; return ceil(d.cost / 2) end)
F("bc_aoe", 4, 10, function(d) d.bc = { dmg(1, "emin") }; return 3 end)
F("bc_summon", 3, 10, function(d) local n = d.cost >= 6 and 2 or 1; d.bc = { summon(n, tok(d.tribeTok or "humanoid")) }; return 2 * n end)
F("bc_freeze", 2, 10, function(d) d.bc = { freeze("t") }; d.tgt = "emin"; return 2 end)
F("bc_silence", 3, 10, function(d) d.bc = { { op = "silence", at = "t" } }; d.tgt = "min"; return 2 end)
F("bc_self", 2, 8, function(d) local n = max(2, floor(d.cost / 2)); d.bc = { dmg(n, "fface") }; return -n end)
F("dr_dmg", 2, 10, function(d) local n = 1 + floor(d.cost / 3); d.dr = { dmg(n, "rand") }; return 2 * n end)
F("dr_draw", 2, 10, function(d) d.dr = { draw(1) }; return 3 end)
F("dr_summon", 2, 10, function(d) local n = d.cost >= 6 and 2 or 1; d.dr = { summon(n, tok(d.tribeTok or "humanoid")) }; return 2 * n end)
F("dr_heal", 2, 10, function(d) d.dr = { heal(d.cost, "fface") }; return 1 + floor(d.cost / 3) end)
F("dr_buff", 3, 10, function(d) d.dr = { buff(1, 1, "fmin") }; return 3 end)
F("dr_armor", 2, 10, function(d) d.dr = { armor(d.cost) }; return ceil(d.cost / 2) end)
F("eot_heal", 2, 10, function(d) d.eot = { heal(1, "fall") }; return 2 end)
F("eot_dmg", 3, 10, function(d) d.eot = { dmg(1, "rand") }; return 3 end)
F("eot_buff", 4, 10, function(d) d.eot = { buff(1, 1, "self") }; return 3 end)
F("eot_armor", 2, 10, function(d) d.eot = { armor(1) }; return 2 end)
-- synergies (given to minions that would otherwise have no text): tribes that reward building around them
F("syn_tribebuff", 2, 10, function(d) local n = d.cost >= 6 and 2 or 1; d.bc = { { op = "buff", a = n, h = n, at = "ftribe", tribe = d.tribe } }; return 2 * n end)
F("syn_onsummon", 2, 8, function(d) d.trig = { ev = "summon", tribe = d.tribe, ops = { buff(1, d.tribe == "undead" and 1 or 0, "it") } }; return d.tribe == "undead" and 3 or 2 end)
F("syn_grow", 2, 8, function(d) d.trig = { ev = "death", ops = { buff(1, 1, "self") } }; return 2 end)
F("syn_holddragon", 2, 10, function(d) local n = 1 + floor(d.cost / 2); d.bc = { { op = "if", cond = { k = "hold", tribe = "dragonkin" }, ops = { dmg(n) } } }; d.tgt = "any"; return n end)
F("syn_lastelem", 2, 10, function(d) local n = 1 + floor(d.cost / 3); d.bc = { { op = "if", cond = { k = "last", tribe = "elemental" }, ops = { dmg(n, "rand"), draw(1) } } }; return 1 + n end)
F("syn_spellpower", 1, 7, function(d) d.sp = d.cost >= 5 and 2 or 1; return d.sp + 1 end)
F("syn_onspell", 1, 5, function(d) d.trig = { ev = "spell", ops = { buff(1, d.cost >= 3 and 1 or 0, "self") } }; return d.cost >= 3 and 3 or 2 end)
F("syn_discover", 3, 10, function(d) d.bc = { { op = "discover", pool = d.tribe == "demon" and "demon" or (d.tribe == "dragonkin" and "dragonkin" or "spell") } }; return 3 end)
F("syn_tutor", 2, 8, function(d) d.bc = { { op = "tutor", pool = d.tribe } }; return 2 end)
-- (the newer ones: hurt, slain foes, blows that spread, webs, Combo, weapons)
F("enrage", 2, 10, function(d) d.trig = { ev = "hurt", ops = { buff(d.cost >= 6 and 3 or 2, 0, "self") } }; return 1, -0.3 end)
F("kill_grow", 2, 10, function(d) local n = d.cost >= 6 and 2 or 1; d.trig = { ev = "kill", ops = { buff(n, n, "self") } }; return n end)
F("edeath_grow", 2, 10, function(d) d.trig = { ev = "edeath", ops = { buff(1, 1, "self") } }; return 2 end)
F("heal_grow", 2, 10, function(d) d.trig = { ev = "heal", ops = { buff(1, 0, "self") } }; return 1 end)
F("armor_dmg", 2, 10, function(d) d.trig = { ev = "armor", ops = { dmg(d.cost >= 5 and 2 or 1, "rand") } }; return 1 end)
F("spell_dmg", 2, 10, function(d) d.trig = { ev = "spell", ops = { dmg(d.cost >= 6 and 2 or 1, "rand") } }; return d.cost >= 6 and 4 or 2 end)
F("start_dmg", 3, 10, function(d) d.trig = { ev = "start", ops = { dmg(d.cost >= 5 and 2 or 1, "rand") } }; return d.cost >= 5 and 4 or 2 end)
F("att_armor", 2, 10, function(d) d.trig = { ev = "attack", ops = { armor(d.cost >= 5 and 4 or 2) } }; return d.cost >= 5 and 2 or 1 end)
F("att_freeze", 2, 10, function(d) d.trig = { ev = "attack", ops = { freeze("it") } }; return 1 end)
F("cleave", 4, 10, function(d) d.fl = { cleave = true }; return 2, 0.3 end)
F("bc_root", 4, 10, function(d) d.bc = { { op = "root", at = "t" } }; d.tgt = "emin"; return 4 end)
F("bc_bounce", 3, 10, function(d) d.bc = { { op = "bounce", at = "t" } }; d.tgt = "emin"; return 3 end)
F("bc_disarm", 2, 8, function(d) d.bc = { { op = "disarm" } }; return 1 end)
F("bc_less", 2, 8, function(d) local n = d.cost >= 5 and 2 or 1; d.bc = { { op = "discount", n = n } }; return n end)
F("bc_split", 3, 10, function(d) local n = floor(d.cost / 2) + 1; d.bc = { { op = "split", n = n } }; return ceil(n * 1.4) end)
F("bc_healall", 2, 10, function(d) local n = floor(d.cost / 2) + 1; d.bc = { heal(n, "fall") }; return ceil(n / 2) end)
F("bc_squad", 4, 10, function(d) local n = d.cost >= 6 and 3 or 2; d.bc = { summon(n, tok(d.tribeTok or "humanoid")) }; return 2 * n - 1 end)
F("bc_weapon", 3, 10, function(d) local n = d.cost >= 5 and 3 or 2; d.bc = { { op = "weapon", a = n, d = 2 } }; return n + 1 end)
F("bc_wbuff", 2, 8, function(d) d.bc = { { op = "if", cond = { k = "weapon" }, ops = { { op = "wbuff", a = 1, d = 1 } }, els = { { op = "weapon", a = 1, d = 3 } } } }; return 2 end)
F("dr_aoe", 4, 10, function(d) d.dr = { dmg(d.cost >= 6 and 2 or 1, "emin") }; return d.cost >= 6 and 4 or 2 end)
F("dr_freeze", 2, 10, function(d) d.dr = { freeze("emin") }; return 2 end)
F("combo_dmg", 2, 10, function(d) local n = 1 + floor(d.cost / 2); d.combo = { dmg(n) }; d.tgt = "any"; return ceil(n * 1.4) end)
F("combo_buff", 2, 8, function(d) local n = d.cost >= 5 and 3 or 2; d.combo = { buff(n, n, "self") }; return n end)
F("combo_sum", 2, 8, function(d) local n = d.cost >= 5 and 2 or 1; d.combo = { summon(n, tok(d.tribeTok or "humanoid", 1, 2, 1)) }; return 2 * n end)
F("syn_healing", 2, 8, function(d) d.trig = { ev = "heal", ops = { armor(1) } }; return 2 end)
-- a creature that is called something does it: { words, abilities }
local CALLED = {
  { "priest priestess healer medic nurse bishop chaplain abbot matron cleric", "bc_heal bc_healall heal_grow eot_heal" },
  { "mage wizard sorcerer sorceress arcanist conjurer magus magister enchantress spellbinder", "syn_onspell spell_dmg syn_spellpower syn_discover" },
  { "warlock darkcaster necromancer shadowcaster cultist shadowmage occultist", "bc_self lifesteal syn_spellpower dr_summon" },
  { "shaman earthbreaker elementalist geomancer earthcaller mystic seer oracle", "bc_dmg bc_buff syn_onspell bc_healall" },
  { "captain commander general warlord overlord chief chieftain marshal lieutenant sergeant officer lord king", "bc_squad bc_buff syn_tribebuff" },
  { "taskmaster overseer foreman slavedriver whip beastmaster houndmaster handler tracker", "syn_onsummon syn_tribebuff syn_tutor bc_squad" },
  { "widow spinner weaver web spider tarantula lurker broodwidow webweaver", "bc_root poison dr_summon" },
  { "viper serpent adder asp cobra venom scorpid venomwing poison venomous toxic", "poison" },
  { "assassin stalker prowler skulker thief rogue spy shadowblade sneak ambusher lynx panther stealthy", "stealth combo_dmg combo_buff" },
  { "butcher slayer executioner reaver ripper render slasher devourer ravager", "kill_grow edeath_grow rush" },
  { "crusher smasher masher basher mauler brute hammer pummeler behemoth thunderhoof", "cleave enrage" },
  { "berserker rager frenzied enraged furious raging mad ragetooth", "enrage windfury" },
  { "guard guardian warden protector sentry sentinel defender keeper shieldbearer bulwark warder jailer steward", "taunt eot_armor shield" },
  { "champion knight paladin crusader templar gallant centurion", "shield taunt bc_weapon" },
  { "soldier warrior grunt mercenary enforcer footman militia swordsman blademaster gladiator myrmidon", "rush bc_weapon bc_wbuff att_armor" },
  { "hunter sharpshooter archer marksman headhunter shadowhunter sniper rifleman", "bc_dmg start_dmg" },
  { "swift racer runner leaper quick outrider scout strider rider wind gale storm", "rush charge windfury" },
  { "ancient elder colossus golem titan giant stone rock granite iron", "taunt eot_armor bc_armor" },
  { "ghost spirit phantom shade apparition spectre wraith banshee phantasm soul haunted specter remnant echo", "stealth dr_draw dr_dmg bc_silence" },
  { "skeleton skeletal bone ghoul zombie corpse cadaver rotting plague rot risen", "dr_summon dr_dmg syn_grow" },
  { "frost ice frozen chill chillhowl cold snow winter glacial freezing frostweaver", "bc_freeze att_freeze dr_freeze" },
  { "fire flame burning ember blaze lava magma molten cinder scorch pyromancer flameweaver flamekeeper", "bc_dmg start_dmg dr_aoe bc_split" },
  { "blood vampire leech blooddrinker bloodkeeper vile bat seeker drinker", "lifesteal" },
  { "engineer mechanic craftsman builder shipbuilder tinkerer smith blacksmith swordsmith anvil forge", "bc_wbuff bc_weapon bc_summon" },
  { "apothecary alchemist doctor chemist", "bc_heal poison dr_dmg" },
  { "merchant trader vendor explorer archaeologist scholar teacher lorekeeper archivist historian loremaster", "bc_draw syn_discover bc_less dr_draw" },
  { "matriarch mother broodmother queen patriarch hatchery", "bc_squad syn_onsummon dr_summon" },
  { "pirate bandit brigand corsair buccaneer outlaw defias", "combo_sum combo_dmg combo_buff" },
  { "orphan runt pup hatchling whelp young", "eot_buff syn_grow" },
}
-- the Lunar Festival's Elders: every one brings a blessing, but only beside another Elder
local BLESS = {
  function(n) return { heal(2 * n, "fall") }, 1 end, function(n) return { draw(n >= 3 and 2 or 1) }, 2 end,
  function(n) return { armor(2 * n + 1) }, 1 end, function(n) return { { op = "buff", a = n >= 3 and 2 or 1, h = n >= 3 and 2 or 1, at = "ftribe", tribe = "elder" } }, 2 end,
  function(n) return { { op = "split", n = n + 1 } }, 2 end, function(n) return { kwop("shield", "self") }, 1 end,
  function(n) return { summon(1, { name = "Moonwell Spirit", atk = n, hp = n, icon = "Spell_Nature_StarFall", token = true, tribe = "elemental" }) }, 2 end,
  function(n) return { { op = "discount", n = n >= 3 and 2 or 1 } }, 1 end, function(n) return { freeze("randmin") }, 1 end,
  function(n) return { { op = "tutor", pool = "elder" } }, 1 end, function(n) return { kwop("taunt", "self"), buff(0, n + 1, "self") }, 1 end,
  function(n) return { buff(n, n, "self") }, 1 end, function(n) return { dmg(n, "eface") }, 1 end,
}
local SYNERGY = {
  beast = { { "syn_tribebuff", 10 }, { "syn_onsummon", 8 }, { "syn_tutor", 4 } },
  undead = { { "syn_grow", 10 }, { "syn_onsummon", 6 }, { "syn_tribebuff", 6 } },
  dragonkin = { { "syn_holddragon", 12 }, { "syn_spellpower", 6 }, { "syn_discover", 4 } },
  elemental = { { "syn_lastelem", 10 }, { "syn_spellpower", 6 }, { "syn_onspell", 6 } },
  demon = { { "syn_tribebuff", 8 }, { "syn_discover", 6 }, { "syn_grow", 4 } },
  humanoid = { { "syn_spellpower", 8 }, { "syn_onspell", 8 }, { "syn_discover", 6 } },
  giant = { { "syn_grow", 6 } },
  creature = { { "syn_grow", 6 } },
}

local TRIBE = {   -- feature, weight
  beast = { { "charge", 18 }, { "rush", 22 }, { "windfury", 8 }, { "bc_buff", 8 }, { "dr_summon", 6 }, { "poison", 5 } },
  humanoid = { { "taunt", 18 }, { "shield", 12 }, { "bc_heal", 8 }, { "bc_buff", 10 }, { "bc_dmg", 14 }, { "bc_draw", 6 }, { "bc_armor", 4 }, { "eot_heal", 3 }, { "stealth", 4 } },
  undead = { { "dr_summon", 18 }, { "dr_dmg", 12 }, { "dr_draw", 6 }, { "lifesteal", 8 }, { "taunt", 6 }, { "poison", 4 }, { "eot_dmg", 4 } },
  dragonkin = { { "bc_dmg", 22 }, { "bc_aoe", 8 }, { "windfury", 10 }, { "shield", 6 }, { "taunt", 6 }, { "lifesteal", 4 }, { "bc_summon", 6 } },
  elemental = { { "windfury", 14 }, { "bc_freeze", 14 }, { "eot_dmg", 8 }, { "dr_dmg", 10 }, { "stealth", 6 }, { "taunt", 6 } },
  demon = { { "bc_self", 20 }, { "lifesteal", 12 }, { "bc_dmg", 10 }, { "dr_dmg", 10 }, { "charge", 8 }, { "bc_draw", 5 } },
  giant = { { "taunt", 60 }, { "bc_aoe", 6 }, { "eot_buff", 6 } },
  mechanical = { { "shield", 40 }, { "dr_summon", 10 }, { "windfury", 6 }, { "bc_silence", 5 } },
  creature = { { "rush", 28 }, { "poison", 10 }, { "stealth", 12 }, { "charge", 8 }, { "taunt", 6 } },
}
local CLASSFEAT = {   -- raiders: two features by class
  WARRIOR = { "rush", "bc_dmg" }, PALADIN = { "shield", "taunt" }, HUNTER = { "rush", "windfury" }, ROGUE = { "stealth", "poison" },
  PRIEST = { "bc_heal", "eot_heal" }, MAGE = { "bc_dmg", "bc_freeze" }, WARLOCK = { "bc_self", "lifesteal" },
  SHAMAN = { "windfury", "bc_buff" }, DRUID = { "taunt", "bc_buff" },
}

for tr, l in pairs(SYNERGY) do for _, e in ipairs(l) do TRIBE[tr][#TRIBE[tr] + 1] = e end end
for _, e in ipairs({ { "enrage", 8 }, { "cleave", 14 }, { "bc_armor", 8 }, { "att_armor", 8 } }) do TRIBE.giant[#TRIBE.giant + 1] = e end
for _, e in ipairs({ { "kill_grow", 10 }, { "enrage", 6 } }) do TRIBE.beast[#TRIBE.beast + 1] = e; TRIBE.creature[#TRIBE.creature + 1] = e end
for _, e in ipairs({ { "bc_split", 8 }, { "syn_tribebuff", 12 }, { "dr_dmg", 8 } }) do TRIBE.mechanical[#TRIBE.mechanical + 1] = e end
TRIBE.pirate = { { "combo_dmg", 14 }, { "combo_buff", 12 }, { "combo_sum", 12 }, { "syn_tribebuff", 8 }, { "bc_wbuff", 8 }, { "rush", 6 } }
TRIBE.elder = { { "syn_tribebuff", 10 } }
local function pickWeighted(r, list, cost, sure)
  local ok = {}
  local tot = 0
  for _, e in ipairs(list) do
    local f = FEATURES[e[1]]
    if f and cost >= f.min and cost <= f.max then ok[#ok + 1] = e; tot = tot + e[2] end
  end
  if tot == 0 then return nil end
  local roll = r(sure and tot or tot + 70) -- the remainder is "plain"
  if roll > tot then return nil end
  for _, e in ipairs(ok) do roll = roll - e[2]; if roll <= 0 then return e[1] end end
end

local function genMinion(c, r, cost, tribe, feats, bonus)
  local d = { type = "minion", cost = cost, kw = {}, tribe = tribe, tribeTok = TOKENS[tribe] and tribe or "humanoid" }
  local pen, atkHeavy = 0, 0
  local function add(name)
    local f = FEATURES[name]; if not f then return end
    local p, heavy = f.fn(d)
    pen = pen + (p or 0) + (B.TUNE.kwExtra[name] or 0); atkHeavy = atkHeavy + (heavy or 0)
  end
  if feats then for _, n in ipairs(feats) do add(n) end
  else
    local n1 = pickWeighted(r, TRIBE[tribe] or TRIBE.humanoid, cost)
    if n1 then add(n1) end
    if bonus then   -- bosses carry a second feature
      local n2 = pickWeighted(r, TRIBE[tribe] or TRIBE.humanoid, cost)
      if n2 and n2 ~= n1 and not ((n1 or ""):sub(1, 2) == (n2 or ""):sub(1, 2) and n2:find("_")) then add(n2) end
    end
  end
  local tot = max(2, 2 * cost + B.TUNE.minionBase + (bonus and 2 or 0) - pen + (r(3) - 2))
  local frac = 0.5 + (d.kw.taunt and 0.12 or 0) - atkHeavy * 0.25
  local hp = max(1, floor(tot * frac + 0.5)); local atk = tot - hp
  if atk < 1 and not d.kw.taunt then atk = 1; hp = max(1, tot - 1) end
  if d.kw.taunt and atk < 0 then atk = 0 end
  d.atk, d.hp = atk, hp
  return d
end

-- which abilities a creature gets: what its name says it does, else its set's theme, else its kind's. From Renowned up
-- every creature has one; a Mundane or Uncommon one may be plain
local function oneOf(r, list, cost)
  local ok = {}
  for _, n in ipairs(words2(list)) do local f = FEATURES[n]; if f and cost >= f.min and cost <= f.max then ok[#ok + 1] = n end end
  if #ok > 0 then return ok[r(#ok)] end
end
local function featsFor(c, r, cost, tribe, theme, tier)
  if tier <= 2 and r(100) <= (tier == 1 and 22 or 10) then return {} end
  local called = matchList(c.name, CALLED)
  local f = called and r(100) <= 60 and oneOf(r, called, cost)
  if not f and theme and theme.feats and r(100) <= 75 then f = oneOf(r, theme.feats, cost) end
  f = f or called and oneOf(r, called, cost) or pickWeighted(r, TRIBE[tribe] or TRIBE.humanoid, cost, true) or "taunt"
  local out = { f }
  if tier >= 4 and cost >= 3 and not B.KW[f] then   -- (an Epic one may also have a keyword)
    local k = ({ "taunt", "rush", "lifesteal", "shield", "stealth", "windfury" })[r(9)]
    if k and cost >= FEATURES[k].min and cost <= FEATURES[k].max then out[2] = k end
  end
  return out
end

local KINDRED = { "beast", "undead", "demon", "dragonkin", "elemental", "mechanical", "humanoid" }
local function genSpell(c, r, cost, arch, tribe)
  local fn = ARCH[arch] or ARCH.bolt
  tribe = tribe or KINDRED[r(#KINDRED)]
  local ops, tgt, newCost = fn(cost, tribe)
  -- one price for one effect: when several costs round to the same effect, it costs the middle of them
  local same, sum, n = B.describe({ type = "spell", ops = ops, tgt = tgt }), 0, 0
  for c2 = 1, 7 do
    local o2, t2, n2 = fn(c2, tribe)
    if t2 == tgt and B.describe({ type = "spell", ops = o2, tgt = t2 }) == same then sum = sum + (n2 or c2); n = n + 1 end
  end
  if n > 0 then newCost = floor(sum / n + 0.4) end
  if same == "Give a friendly minion +2/+1." then newCost = 2 end   -- (two sorts of spell come to it)
  return { type = "spell", cost = newCost or cost, ops = ops, tgt = tgt, arch = arch }
end

-- what a weapon does besides hitting: by its name, else its set's theme, else any
local WFEAT = {
  fire = function(e, n) e.hit = { dmg(n, "rand") }; return n + 1 end,
  spark = function(e, n) e.hit = { { op = "split", n = n + 1 } }; return n + 1 end,
  frost = function(e) e.hit = { freeze("it") }; return 1 end,
  poison = function(e) e.kw = { poison = true }; return 3 end,
  blood = function(e) e.kw = { lifesteal = true }; return 2 end,
  holy = function(e, n) e.hit = { heal(n + 1, "fall") }; return n + 1 end,
  arcane = function(e, n) e.trig = { ev = "spell", ops = { dmg(n, "rand") } }; return n + 1 end,
  death = function(e, n) e.dr = { summon(n, tok("undead", n, 2, 2)) }; return 3 * n end,
  stone = function(e, n) e.hit = { armor(n + 1) }; return n end,
  brute = function(e, n) e.bc = { dmg(n + 1) }; e.tgt = "emin"; return 2 * n + 1 end,
  rally = function(e, n) e.bc = { buff(n, n, "fmin") }; return 2 * n + 1 end,
  combo = function(e, n) e.combo = { dmg(n + 1) }; e.tgt = "any"; return 2 * n end,
  wind = function(e) e.kw = { windfury = true }; return 3 end,
  ranged = function(e) e.ranged = true; return 1 end,
  lore = function(e) e.dr = { draw(1) }; return 2 end,
}
local WORDED = {
  { "fire flame flaming burning blaze ember magma lava molten searing scorching sun", "fire" }, { "frost ice icy frozen glacial chill winter", "frost" },
  { "venom poison viper serpent cobra fang spider toxic stinger scorpid", "poison" }, { "blood soul vampiric leech crimson hungering reaper", "blood" },
  { "holy light blessed argent sacred righteous hallowed", "holy" }, { "storm thunder lightning shock spark gizmo mechanical", "spark" },
  { "wind gale swift quick speed", "wind" }, { "doom death bone skull grave shadow dark grim", "death" },
  { "bow crossbow gun rifle blunderbuss musket longbow shotgun boomstick carbine wand", "ranged" },
  { "staff stave rod scepter branch wand crook spire", "arcane lore" }, { "dagger knife dirk shiv kris stiletto blade", "combo poison lore" },
  { "axe cleaver reaver hatchet halberd", "brute blood" }, { "mace hammer maul club cudgel bludgeon crusher", "stone brute" },
  { "spear lance pike polearm glaive trident", "brute ranged" }, { "sword claymore rapier scimitar katana saber", "rally combo holy" },
}
local ANYW = "fire frost blood holy stone brute rally combo wind lore spark"
local function genWeapon(c, r, cost, tier, theme)
  local dur = cost >= 5 and (2 + r(2)) or (1 + r(2)); dur = max(2, dur)
  if cost <= 1 then dur = 2 + r(2) end
  local e, pen = {}, 0
  if cost >= 2 and (tier >= 3 or r(100) <= 55) then
    local l = matchList(c.name, WORDED)
    if theme and theme.wep and (not l or r(100) <= 35) then l = theme.wep end
    pen = WFEAT[pickWord(r, l or ANYW)](e, cost >= 5 and 2 or 1) or 0
  end
  local atk = max(1, floor((2 * cost + 1 - pen) / dur + 0.5))
  if cost <= 1 then atk = 1 end
  return fromDesign({ "w", cost, atk, dur, e })
end

-- ---------------------------------------------------------------------------
-- Class cards. Tier-set pieces (Dreadnaught for Warriors, Frostfire for Mages...) are class cards: only that hero can
-- put them in a deck, and each class has its own way to win: Warrior armor and weapons, Paladin Divine Shield and
-- Recruits, Hunter Beasts and damage to the enemy hero, Rogue Combo and cheap spells, Priest healing that pays off,
-- Shaman Overload and Elementals, Mage Freeze and Spell Damage, Warlock paying Health for power and Demons, Druid
-- extra mana and big Taunts. Every hero also gets three basic class cards that need no collecting.
-- ---------------------------------------------------------------------------
local function T(name, a, h, icon, tribe, kw) return { name = name, atk = a, hp = h, icon = icon, tribe = tribe, kw = kw, token = true } end
local function IF(cond, ops, els) return { op = "if", cond = cond, ops = ops, els = els } end
local function txt(o, t) o.text = t; return o end
local function hide(o) o.hide = true; return o end
local TOTEMS = B.HERO and nil
-- { "s", cost, ops, tgt, extra } | { "m", cost, atk, hp, tribe, kw, extra } | { "w", cost, atk, dur, extra }
-- extra: bc, dr, eot, trig, sp, combo, ol, tgt
local SQUIRE = T("Squire", 2, 2, "INV_Helmet_06", nil, { shield = true })
local CLASS_DESIGNS = {
  WARRIOR = {
    { "s", 1, { dmg(1, "min") } },                                                   -- Whirlwind
    { "s", 1, { { op = "armordmg", at = "t" } }, "emin" },                            -- Shield Slam
    { "s", 3, { armor(5), draw(1) } },                                              -- Shield Block
    { "s", 4, { dmg(2, "min"), armor(4) } },
    { "s", 1, { IF({ k = "weapon" }, { { op = "wbuff", a = 1, d = 1 } }, { weaponOp(1, 3) }) } },
    { "s", 2, { dmg(2), draw(1) }, "min" },                                          -- Slam
    { "w", 3, 3, 2, { bc = { armor(3) } } },
    { "w", 5, 5, 2 },
    { "m", 2, 2, 3, nil, nil, { bc = { armor(3) } } },
    { "m", 3, 2, 4, nil, nil, { trig = { ev = "death", ops = { buff(1, 0, "self") } } } },
    { "m", 4, 4, 3, nil, { charge = true } },
    { "m", 6, 5, 5, nil, nil, { bc = { armor(5) } } },
    { "m", 3, 3, 3, nil, { rush = true }, { bc = { IF({ k = "weapon" }, { txt(buff(1, 1, "self"), "gain +1/+1 and Taunt"), hide(kwop("taunt", "self")) }) } } },
    { "m", 7, 4, 8, nil, { charge = true } },
    { "w", 6, 5, 3, { bc = { armor(5) } }, weapon = true },
  },
  PALADIN = {
    { "s", 1, { buff(3, 0) }, "fmin" },
    { "s", 1, { kwop("shield") }, "fmin" },
    { "s", 3, { summon(3, tok("hand")) } },
    { "s", 5, { kwop("shield", "fmin") } },
    { "s", 4, { dmg(3), draw(1) }, "any" },
    { "s", 6, { { op = "split", n = 8 } } },
    { "s", 3, { buff(1, 1, "fmin") } },
    { "w", 4, 4, 2, { bc = { heal(4, "fface") } } },
    { "w", 5, 4, 2, { bc = { kwop("shield", "fmin") } } },
    { "m", 2, 1, 1, nil, { shield = true }, { bc = { summon(1, tok("hand")) } } },
    { "m", 3, 2, 3, nil, nil, { bc = { buff(1, 0, "fother") } } },
    { "m", 5, 3, 5, nil, nil, { trig = { ev = "summon", ops = { kwop("shield", "it") } } } },
    { "m", 7, 6, 6, nil, { shield = true, taunt = true } },
    { "m", 2, 2, 2, nil, nil, { bc = { heal(3, "fface"), IF({ k = "hurt" }, { txt(kwop("shield", "self"), "gain Divine Shield") }) } } },
    { "m", 6, 4, 4, nil, nil, { bc = { summon(2, SQUIRE) } } },
    { "s", 1, { txt(buff(1, 1), "Give a friendly minion +1/+1"), draw(1) }, "fmin" },
    { "s", 8, { heal(8), draw(3) }, "friend" },
  },
  HUNTER = {
    { "s", 3, { IF({ k = "ctrl", tribe = "beast" }, { dmg(5) }, { dmg(3) }) }, "any" },
    { "s", 3, { { op = "summon", n = 1, what = "Animal Companion", pick = {
      T("Huffer", 4, 2, "Ability_Hunter_Pet_Hyena", "beast", { charge = true }), T("Leokk", 2, 4, "Ability_Hunter_Pet_Cat", "beast", { taunt = true }),
      T("Misha", 4, 4, "Ability_Hunter_Pet_Bear", "beast", { taunt = true }) } } } },
    { "s", 1, { summon(2, T("Hound", 1, 1, "Ability_Hunter_Pet_Wolf", "beast", { rush = true })) } },
    { "s", 4, { dmg(4), dmg(2, "eface") }, "emin" },
    { "s", 4, { txt({ op = "destroy", at = "randmin" }, "Destroy a random enemy minion") } },
    { "w", 3, 3, 2, { bc = { dmg(1, "eface") } } },
    { "m", 1, 1, 1, "beast", nil, { trig = { ev = "summon", tribe = "beast", ops = { buff(1, 0, "it") } } } },
    { "m", 2, 2, 3, "beast", nil, { trig = { ev = "death", ops = { buff(1, 1, "self") } } } },
    { "m", 3, 2, 3, "beast", nil, { bc = { { op = "buff", a = 1, h = 1, at = "ftribe", tribe = "beast" } } } },
    { "m", 6, 6, 5, "beast", nil, { dr = { summon(2, T("Hyena", 2, 2, "Ability_Hunter_Pet_Hyena", "beast")) } } },
    { "m", 4, 4, 4, nil, nil, { bc = { IF({ k = "ctrl", tribe = "beast" }, { dmg(3) }) }, tgt = "any" } },
    { "m", 3, 2, 2, "beast", nil, { trig = { ev = "summon", tribe = "beast", ops = { draw(1) } } } },
    { "s", 3, { dmg(2, "eall") } },
    { "m", 5, 4, 5, "beast", { windfury = true } },
    { "s", 2, { txt(dmg(3, "eface"), "Deal 3 damage to the enemy hero"), IF({ k = "ctrl", tribe = "beast" }, { draw(1) }) } },
  },
  ROGUE = {
    { "s", 1, { dmg(3, "eface") }, nil, { combo = { dmg(3, "eface"), draw(1) } } },
    { "s", 2, { dmg(2) }, "any", { combo = { dmg(4) } } },
    { "s", 2, { { op = "bounce", at = "t", text = "Return an enemy minion to its owner's hand" } }, "emin" },
    { "s", 2, { dmg(1, "emin"), draw(1) } },
    { "s", 1, { buff(2, 0) }, "fmin", { combo = { buff(4, 0) } } },
    { "s", 0, { { op = "bounce", at = "t", text = "Return a friendly minion to your hand" }, draw(1) }, "fmin" },
    { "w", 3, 2, 2, { bc = { dmg(1) }, combo = { dmg(2) }, tgt = "any" } },
    { "w", 4, 3, 4 },
    { "m", 2, 2, 2, nil, nil, { combo = { summon(1, T("Bandit", 2, 1, "Ability_Rogue_Sprint")) } } },
    { "m", 3, 3, 4, nil, nil, { combo = { dmg(2) }, tgt = "any" } },
    { "m", 2, 2, 2, nil, { stealth = true }, { combo = { buff(2, 2, "self") } } },
    { "m", 3, 3, 3, nil, nil, { bc = { { op = "wbuff", a = 2, d = 0 } } } },
    { "s", 5, { { op = "bounce", at = "min", text = "Return all minions to their owner's hand" } } },
    { "m", 1, 1, 3, nil, nil, { combo = { draw(1) } } },
  },
  PRIEST = {
    { "s", 1, { buff(0, 2), draw(1) }, "fmin" },
    { "s", 2, { txt({ op = "destroy", at = "t" }, "Destroy an enemy minion with 3 or less Attack") }, "esmall" },
    { "s", 3, { txt({ op = "destroy", at = "t" }, "Destroy an enemy minion with 5 or more Attack") }, "ebig" },
    { "s", 1, { dmg(2) }, "min" },
    { "s", 4, { dmg(2, "emin"), heal(2, "fall") } },
    { "s", 2, { { op = "discover", pool = "spell" } } },
    { "s", 4, { { op = "silence", at = "emin", text = "Silence all enemy minions" }, draw(1) } },
    { "s", 0, { { op = "heal", n = 4, at = "min", text = "Restore 4 Health to all minions" } } },
    { "m", 2, 1, 3, nil, nil, { trig = { ev = "heal", ops = { draw(1) } } } },
    { "m", 1, 1, 2, nil, nil, { trig = { ev = "heal", ops = { buff(2, 0, "self") } } } },
    { "m", 3, 3, 3, nil, nil, { bc = { heal(4) }, tgt = "friend" } },
    { "m", 4, 3, 5, nil, nil, { sp = 1 } },
    { "m", 5, 4, 5, nil, { taunt = true }, { dr = { heal(6, "fface") } } },
    { "m", 6, 6, 5, nil, nil, { bc = { buff(0, 3) }, tgt = "fmin" } },
    { "s", 8, { heal(8, "fface"), dmg(3, "emin") } },
  },
  SHAMAN = {
    { "s", 1, { dmg(3) }, "any", { ol = 1 } },
    { "s", 1, { buff(3, 0, "t", true) }, "fmin" },
    { "s", 3, { summon(2, T("Spirit Wolf", 2, 3, "Spell_Nature_SpiritWolf", "beast", { taunt = true })) }, nil, { ol = 2 } },
    { "s", 3, { dmg(2, "emin") }, nil, { ol = 2 } },
    { "s", 4, { { op = "transform", at = "t", tok = T("Frog", 0, 1, "Spell_Shaman_Hex", "beast", { taunt = true }) } }, "emin" },
    { "s", 1, { { op = "silence", at = "t" }, dmg(1) }, "min" },
    { "s", 3, { dmg(3, "min") }, nil, { ol = 3 } },
    { "w", 2, 2, 3, { ol = 1 } },
    { "w", 5, 4, 3, { ol = 1 } },
    { "m", 1, 3, 1, "elemental", { windfury = true }, { ol = 2 } },
    { "m", 2, 2, 2, "elemental", nil, { sp = 1 } },
    { "m", 3, 0, 3, nil, nil, { eot = { draw(1) } } },
    { "m", 6, 6, 5, "elemental", nil, { bc = { dmg(3) }, tgt = "any" } },
    { "m", 3, 2, 4, "elemental", nil, { trig = { ev = "spell", ops = { buff(1, 1, "self") } } } },
    { "m", 6, 7, 8, "elemental", { taunt = true }, { ol = 3 } },
    { "m", 2, 2, 3, "elemental", nil, { bc = { IF({ k = "last", tribe = "elemental" }, { draw(1) }) } } },
  },
  MAGE = {
    { "s", 2, { dmg(3), freeze("t") }, "enemy" },
    { "s", 2, { dmg(1, "emin") } },
    { "s", 3, { freeze("emin") } },
    { "s", 4, { { op = "transform", at = "t", tok = T("Sheep", 1, 1, "Spell_Nature_Polymorph", "beast") } }, "min" },
    { "s", 10, { dmg(10) }, "any" },
    { "s", 7, { dmg(4, "emin") } },
    { "s", 6, { dmg(2, "emin"), freeze("emin") } },
    { "s", 1, { { op = "discover", pool = "spell" } } },
    { "m", 1, 1, 3, nil, nil, { trig = { ev = "spell", ops = { buff(1, 0, "self") } } } },
    { "m", 4, 3, 3, nil, nil, { sp = 1, bc = { { op = "discover", pool = "spell" } } } },
    { "m", 4, 3, 6, "elemental", nil, { bc = { freeze("t") }, tgt = "enemy" } },
    { "m", 7, 5, 7, nil, nil, { trig = { ev = "spell", ops = { { op = "give", key = "b:Fireball" } } } } },
    { "s", 3, { dmg(2), { op = "split", n = 2 } }, "any" },
    { "m", 2, 3, 2, nil, nil, { sp = 1 } },
  },
  WARLOCK = {
    { "s", 1, { dmg(1), draw(1) }, "min" },
    { "s", 1, { buff(3, 3), dmg(3, "fface") }, "fmin" },
    { "s", 1, { dmg(4), dmg(2, "fface") }, "any" },
    { "s", 4, { dmg(3, "all") } },
    { "s", 3, { dmg(2), heal(2, "fface") }, "any" },
    { "s", 6, { { op = "destroy", at = "t" }, heal(3, "fface") }, "emin" },
    { "s", 3, { { op = "tutor", pool = "demon" }, { op = "tutor", pool = "demon", hide = true } } },
    { "s", 4, { dmg(2), { op = "discover", pool = "demon" } }, "any" },
    { "m", 1, 3, 2, "demon", nil, { bc = { dmg(3, "fface") } } },
    { "m", 3, 2, 4, "demon", nil, { trig = { ev = "summon", tribe = "demon", ops = { buff(1, 1, "it") } } } },
    { "m", 6, 5, 7, "demon", { charge = true }, { bc = { dmg(5, "fface") } } },
    { "m", 5, 4, 6, "demon", { taunt = true }, { bc = { { op = "buff", a = 1, h = 1, at = "ftribe", tribe = "demon" } } } },
    { "m", 6, 6, 7, "demon", nil, { bc = { dmg(1, "all") } } },
    { "m", 2, 2, 3, "demon", { lifesteal = true } },
  },
  DRUID = {
    { "s", 2, { { op = "ramp", n = 1 } } },
    { "s", 3, { dmg(3), dmg(1, "emin") }, "emin" },
    { "s", 1, { { op = "hero", a = 2 }, armor(2) } },
    { "s", 2, { txt(buff(2, 2), "Give a friendly minion +2/+2 and Taunt"), hide(kwop("taunt")) }, "fmin" },
    { "s", 3, { buff(2, 0, "fmin", true), { op = "hero", a = 2 } } },
    { "s", 5, { dmg(2, "emin"), armor(3) } },
    { "s", 6, { { op = "ramp", n = 2 }, draw(1) } },
    { "m", 2, 2, 3, "beast", nil, { bc = { armor(2) } } },
    { "m", 4, 3, 3, nil, nil, { bc = { dmg(2) }, tgt = "any" } },
    { "m", 5, 4, 7, "beast", { taunt = true } },
    { "m", 6, 5, 5, nil, nil, { bc = { draw(2) } } },
    { "m", 8, 8, 8, nil, { taunt = true } },
    { "m", 9, 5, 8, nil, nil, { bc = { buff(2, 2, "fother") } } },
    { "s", 0, { { op = "mana", n = 1 } } },
  },
}
-- basic class cards: every hero has these from the start
local BASIC_CLASS = {
  { "WARRIOR", "Heroic Strike", "Ability_Rogue_Ambush", { "s", 2, { { op = "hero", a = 4 } } } },
  { "WARRIOR", "Execute", "INV_Sword_48", { "s", 2, { txt({ op = "destroy", at = "t" }, "Destroy a damaged enemy minion") }, "edmg" } },
  { "WARRIOR", "Arathi Weaponsmith", "INV_Hammer_04", { "m", 4, 3, 3, nil, nil, { bc = { weaponOp(2, 2) } } } },
  { "PALADIN", "Hammer of Justice", "Spell_Holy_SealOfMight", { "s", 2, { dmg(2), freeze("t") }, "enemy" } },
  { "PALADIN", "Silver Hand Knight", "INV_Helmet_06", { "m", 5, 4, 4, nil, nil, { bc = { summon(1, SQUIRE) } } } },
  { "PALADIN", "Blessing of Light", "Spell_Holy_PrayerOfHealing02", { "s", 1, { txt(buff(1, 1), "Give a friendly minion +1/+1 and Divine Shield"), hide(kwop("shield")) }, "fmin" } },
  { "HUNTER", "Arcane Shot", "Ability_ImpalingBolt", { "s", 1, { dmg(2) }, "any" } },
  { "HUNTER", "Tracking", "Ability_Tracking", { "s", 1, { { op = "tutor", pool = "beast" } } } },
  { "HUNTER", "Kennel Master", "Ability_Hunter_BeastCall", { "m", 3, 2, 3, nil, nil, { bc = { summon(1, T("Wolf", 2, 1, "Ability_Hunter_Pet_Wolf", "beast", { rush = true })) } } } },
  { "ROGUE", "Backstab", "Ability_BackStab", { "s", 0, { dmg(2) }, "eundmg" } },
  { "ROGUE", "Deadly Poison", "Ability_Rogue_DualWeild", { "s", 1, { IF({ k = "weapon" }, { { op = "wbuff", a = 2, d = 0 } }, { weaponOp(1, 2) }) } } },
  { "ROGUE", "Shiv", "INV_ThrowingKnife_04", { "s", 2, { dmg(1), draw(1) }, "any" } },
  { "PRIEST", "Mind Blast", "Spell_Shadow_UnholyFrenzy", { "s", 2, { dmg(5, "eface") } } },
  { "PRIEST", "Renew", "Spell_Holy_Renew", { "s", 2, { heal(3, "fall"), draw(1) } } },
  { "PRIEST", "Temple Acolyte", "Spell_Holy_HolyBolt", { "m", 2, 2, 3, nil, nil, { bc = { heal(3) }, tgt = "friend" } } },
  { "SHAMAN", "Windfury", "Spell_Nature_Cyclone", { "s", 2, { kwop("windfury") }, "fmin" } },
  { "SHAMAN", "Healing Wave", "Spell_Nature_MagicImmunity", { "s", 3, { heal(6), draw(1) }, "friend" } },
  { "SHAMAN", "Totem Carver", "Spell_Nature_StoneClawTotem", { "m", 2, 2, 2, nil, nil, { bc = { "TOTEM" } } } },
  { "MAGE", "Arcane Missiles", "Spell_Arcane_StarFire", { "s", 1, { { op = "split", n = 3 } } } },
  { "MAGE", "Mirror Image", "Spell_Magic_LesserInvisibilty", { "s", 1, { summon(2, tok("image")) } } },
  { "MAGE", "Arcane Apprentice", "INV_Staff_13", { "m", 2, 2, 3, nil, nil, { sp = 1 } } },
  { "WARLOCK", "Shadow Bolt", "Spell_Shadow_ShadowBolt", { "s", 3, { dmg(4) }, "min" } },
  { "WARLOCK", "Voidwalker", "Spell_Shadow_SummonVoidWalker", { "m", 1, 1, 3, "demon", { taunt = true } } },
  { "WARLOCK", "Felhunter", "Spell_Shadow_SummonFelHunter", { "m", 3, 3, 3, "demon", nil, { bc = { { op = "silence", at = "t" } }, tgt = "min" } } },
  { "DRUID", "Moonfire", "Spell_Nature_StarFall", { "s", 0, { dmg(1) }, "any" } },
  { "DRUID", "Healing Touch", "Spell_Nature_HealingTouch", { "s", 3, { heal(8), armor(2) }, "friend" } },
  { "DRUID", "Ironfur Grizzly", "Ability_Druid_Maul", { "m", 3, 3, 3, "beast", { taunt = true } } },
}
fromDesign = function(x)
  local d
  if x[1] == "s" then
    local e = x[5] or {}
    d = { type = "spell", cost = x[2], ops = x[3], tgt = x[4], combo = e.combo, ol = e.ol }
  elseif x[1] == "w" then
    local e = x[5] or {}
    d = { type = "weapon", cost = x[2], atk = x[3], dur = x[4], ops = { weaponOp(x[3], x[4]) }, bc = e.bc, combo = e.combo, ol = e.ol, tgt = e.tgt }
    if e.kw or e.vs or e.hit or e.dr or e.trig or e.ranged then d.wp = { ranged = e.ranged, kw = e.kw, vs = e.vs, hit = e.hit, dr = e.dr, trig = e.trig } end
  else
    local e = x[7] or {}
    d = { type = "minion", cost = x[2], atk = x[3], hp = x[4], tribe = x[5], kw = copy(x[6] or {}), bc = e.bc, dr = e.dr, eot = e.eot, trig = e.trig, sp = e.sp, combo = e.combo, ol = e.ol, tgt = e.tgt, fl = e.fl }
    if d.bc and d.bc[1] == "TOTEM" then d.bc = { { op = "summon", n = 1, pick = B.HERO.SHAMAN.ops[1].pick } } end
  end
  return d
end
B.CLASS_DESIGNS, B.fromDesign = CLASS_DESIGNS, fromDesign
-- which design each class item gets: items sorted by name take the designs in order (a weapon-named item takes a weapon design)
local classPlan
local function planFor(name, cls)
  if not classPlan then
    classPlan = {}
    local byClass = {}
    for n, c in pairs(RG.ARCADE_CLASS or {}) do byClass[c] = byClass[c] or {}; table.insert(byClass[c], n) end
    for c, list in pairs(byClass) do
      table.sort(list)
      local designs = CLASS_DESIGNS[c] or {}
      local used = {}
      -- weapon-named items first pick a weapon design (the legendary weapon gets the one marked for it)
      for _, n in ipairs(list) do
        if isWeapon(n) then
          for i = #designs, 1, -1 do local x = designs[i]; if not used[i] and x[1] == "w" then used[i] = true; classPlan[n] = i; break end end
        end
      end
      local i = 1
      for _, n in ipairs(list) do
        if not classPlan[n] then
          while used[i] do i = i + 1 end
          if designs[i] then used[i] = true; classPlan[n] = i end
        end
      end
    end
  end
  return classPlan[name]
end

-- The Mythics (tier 7): hand-made, one copy per deck, any hero. Designs as for class cards, with their own text.
local MYTHIC = {
  ["The Wanderer"] = { { "m", 7, 5, 5, "humanoid", nil, { bc = { { op = "discover", pool = "legendary" }, { op = "discount", n = 3 } } } },
    "Battlecry: Discover a Legendary card. The next card you play this turn costs (3) less." },
  ["The First Waypoint"] = { { "s", 2, { draw(2), { op = "discount", n = 2 } } },
    "Draw 2 cards. The next card you play this turn costs (2) less." },
  ["The Last Campfire"] = { { "m", 4, 0, 8, nil, { taunt = true }, { eot = { heal(2, "fface"), heal(2, "fother") } } },
    "Taunt. At the end of your turn, restore 2 Health to your hero and your other minions." },
  ["Sixty"] = { { "s", 9, { buff(3, 3, "fmin"), { op = "drawto", n = 6 } } },
    "Give your minions +3/+3. Draw cards until you have 6 in hand." },
  ["The Hourglass of Forever"] = { { "s", 8, { { op = "extraturn" } } },
    "Take another turn after this one. Once per game." },
  ["The 1 Ring"] = { { "s", 1, { buff(1, 1, "fmin"), heal(1, "fface"), draw(1) } },
    "Give your minions +1/+1. Restore 1 Health to your hero. Draw 1 card." },
}
-- the Mythic mounts (ArcadeMythicMounts.lua): the rules live with their cards, written with this file's helpers
if RG.ARCADE_MOUNT_RULES then
  for name, rule in pairs(RG.ARCADE_MOUNT_RULES(dmg, heal, buff, draw, armor, summon, T, freeze)) do MYTHIC[name] = rule end
end
-- the camp object cards (ArcadeCampCards.lua): rules live with their cards, written with this file's helpers
if RG.ARCADE_REFLECTION_RULES then
  for name, rule in pairs(RG.ARCADE_REFLECTION_RULES(dmg, heal, buff, draw)) do MYTHIC[name] = rule end
end
if RG.ARCADE_CAMP_RULES then
  for name, rule in pairs(RG.ARCADE_CAMP_RULES(dmg, heal, buff, draw, armor, summon, IF)) do MYTHIC[name] = rule end
end
B.MYTHIC = MYTHIC
-- the icons' own rules, by card key (ArcadeSignatures.lua)
B.HELPERS = { dmg = dmg, heal = heal, buff = buff, kw = kwop, draw = draw, armor = armor, summon = summon, freeze = freeze, T = T, IF = IF, txt = txt, hide = hide }
local SIG = RG.ARCADE_SIGNATURES and RG.ARCADE_SIGNATURES(B.HELPERS) or {}
B.SIGNATURES = SIG
-- what kind of creature a card is ("Rare elite, level 40 beast"), or its dungeon's kind when it has none
function B.creatureKind(c)
  local theme = c.dun and RG.ARCADE_THEMES and RG.ARCADE_THEMES[c.dun]
  local tribe = (c.text or ""):match("(%a+)$") or "creature"
  if not TRIBE[tribe] or tribe == "pirate" or tribe == "elder" then tribe = "creature" end
  if theme and theme.tribe and (tribe == "creature" or (theme.all and tribe == "humanoid")) then tribe = theme.tribe end
  return tribe, theme
end
-- build the playable form of a collection card: { kind, name, tier, text, key }
function B.derive(c)
  local key = c.key or c.name
  local base = RG.ARCADE_ALT_OF and RG.ARCADE_ALT_OF[key]
  if base then   -- (an alternate painting: the card it was painted from, under its own key)
    local o = B.defs[base] or B.ensure(base)
    if o then
      local d = {}
      for k, v in pairs(o) do d[k] = v end
      d.key, d.name, d.same, d.lore = key, c.name, base, RG.ARCADE_LORE and RG.ARCADE_LORE[key] or o.lore
      B.defs[key] = d
      return d
    end
  end
  local seedKey = (c.tier == 7 and c.dun) and c.name or key   -- (a dungeon's Mythic is its boss, upgraded: the same card at heart)
  local r = seeded(hash(seedKey .. "#" .. (c.kind or 0)))
  local d
  local kind, tier = c.kind, c.tier or 1
  if (tier == 7 or (tier == 5 and c.bound)) and MYTHIC[c.name] then
    d = fromDesign(MYTHIC[c.name][1])
    d.mythic = true
  elseif SIG[key] then
    d = fromDesign(SIG[key])
    d.sig = true
    if kind == 2 and not d.tribe then d.tribe = B.creatureKind(c) end   -- (ArcadeSignaturesWild.lua leaves the kind to the card)
    if tier == 7 then d.mythic = true end
    local rd = RG.ARCADE_ROAD and RG.ARCADE_ROAD[key]; if rd and rd.cls then d.hclass = rd.cls end   -- (a page of the Spellbook: its class's own)
  elseif kind == 2 then
    local tribe, theme = B.creatureKind(c)
    local cost = tier >= 5 and (5 + r(5)) or tier >= 3 and (2 + r(4)) or r(4)
    if c.dun == "Lunar Festival" and c.name:find("^Elder ") then
      local n = cost >= 4 and 3 or cost >= 2 and 2 or 1
      local ops, pen = BLESS[r(#BLESS)](n)
      d = genMinion(c, r, cost, "elder", {})
      if d.hp > d.atk then d.hp = max(1, d.hp - floor(pen / 2)) else d.atk = max(1, d.atk - floor(pen / 2)) end
      d.bc = { { op = "if", cond = { k = "ctrl", tribe = "elder" }, ops = ops } }
    else
      d = genMinion(c, r, cost, tribe, featsFor(c, r, cost, tribe, theme, tier), tier >= 5)
    end
  elseif kind == 4 then
    local cost = 6 + r(5); if cost > 10 then cost = 10 end
    d = genMinion(c, r, cost, "humanoid", CLASSFEAT[c.class or ""] or { "taunt" }, true)
    d.class = c.class
  elseif kind == 1 and RG.ARCADE_CLASS and RG.ARCADE_CLASS[c.name] and planFor(c.name, RG.ARCADE_CLASS[c.name]) then
    local cls = RG.ARCADE_CLASS[c.name]
    local x = CLASS_DESIGNS[cls][planFor(c.name, cls)]
    if x[1] == "w" and RG.ARCADE_ITEM_SLOT and RG.ARCADE_ITEM_SLOT[c.name] and not isWeapon(c.name) then
      -- (a class has more weapon designs than weapons: boots or a belt with one lend the hero its strength for a turn)
      local e = x[5] or {}
      local ops = { { op = "hero", a = x[3] + 1 } }
      for _, o in ipairs(e.bc or { armor(x[4]) }) do ops[#ops + 1] = o end
      x = { "s", max(1, x[2] - 1), ops, e.tgt, { combo = e.combo, ol = e.ol } }
    end
    d = fromDesign(x)
    d.hclass = cls
  elseif kind == 1 then
    local theme = c.dun and RG.ARCADE_THEMES and RG.ARCADE_THEMES[c.dun]
    local cost = tier >= 5 and (5 + r(4)) or (1 + r(5))
    if isWeapon(c.name) then
      d = genWeapon(c, r, cost, tier, theme)
    else
      local arch = matchList(c.name, SLOT)
      if arch ~= "snack" then arch = SLOT_ARCH[RG.ARCADE_ITEM_SLOT and RG.ARCADE_ITEM_SLOT[c.name] or ""] or arch end
      if arch == "snack" then d = genSpell(c, r, r(3), arch)
      else
        if arch == "bastion armor" then   -- (a shield shields)
        elseif theme and theme.arch and r(100) <= (arch and 30 or 75) then arch = theme.arch
        elseif not arch or r(100) <= 20 then arch = table.concat(poolFor(cost), " ") end
        arch = pickWord(r, arch)
        if cost == 1 and r(12) == 1 then arch = "coin" end
        if tier >= 5 and cost >= 8 and r(3) == 1 then arch = "wipe" end
        d = genSpell(c, r, cost, arch, theme and theme.tribe)
      end
    end
  else
    local cost = tier >= 3 and (5 + r(3)) or tier == 2 and (3 + r(3)) or r(3)
    local arch = matchList(c.name .. " " .. (c.text or ""), ZONE)
    if arch == nil or r(100) <= 25 then arch = table.concat(poolFor(cost), " ") end
    d = genSpell(c, r, cost, pickWord(r, arch))
  end
  if kind == 2 and YOUNG[c.name] then rename(d.bc, YOUNG[c.name]); rename(d.dr, YOUNG[c.name]) end
  -- a dungeon's Mythic (ArcadeSetMythics.lua): its boss, a little stronger, one per deck like every Mythic
  if tier == 7 and not d.mythic then
    d.mythic = true
    if d.type == "minion" then d.atk = d.atk + 1; d.hp = d.hp + 1 end
  end
  d.key, d.name, d.kind, d.tier, d.lore = key, c.name, kind, tier, RG.ARCADE_LORE and RG.ARCADE_LORE[key] or c.text
  d.cost = max(0, min(10, d.cost))
  -- balance pass: per-card nudges found by simulating thousands of duels (tools/balance, data in ArcadeBalance.lua)
  if d.arch and B.TUNE.archCost[d.arch] then d.cost = max(0, min(10, d.cost + B.TUNE.archCost[d.arch])) end
  -- (a rolled spell or weapon is nudged by what it says, so the same effect always costs the same)
  if not d.sig and not d.mythic and not d.hclass and d.type ~= "minion" then d.group = "=" .. B.describe(d) end
  local bal = RG.ARCADE_BALANCE and RG.ARCADE_BALANCE[d.group or key]
  if bal then
    d.cost = max(0, min(10, d.cost + (bal.cost or 0)))
    if d.type == "minion" then
      d.atk = max(d.kw and d.kw.taunt and 0 or 1, d.atk + (bal.atk or 0)); d.hp = max(1, d.hp + (bal.hp or 0))
    elseif d.type == "weapon" then
      d.atk = max(1, d.atk + (bal.atk or 0)); d.dur = max(1, d.dur + (bal.dur or 0))
      d.ops = { weaponOp(d.atk, d.dur) }
    end
  end
  d.text = (d.mythic and MYTHIC[c.name] and MYTHIC[c.name][2]) or B.describe(d)
  B.defs[key] = d
  return d
end

-- ready-made cards everyone can use (so a new collection still makes a deck)
local BASIC_LIST = {
  { "Elwynn Boar", "minion", 1, 1, 1, "Ability_Hunter_Pet_Boar", kw = { charge = true } },
  { "Defias Cutpurse", "minion", 1, 2, 1, "Ability_Rogue_Sprint" },
  { "Stormwind Page", "minion", 1, 1, 2, "INV_Misc_Note_01", kw = { shield = true } },
  { "River Crocolisk", "minion", 2, 2, 3, "Ability_Hunter_Pet_Crocolisk" },
  { "Voodoo Doctor", "minion", 2, 2, 1, "Spell_Holy_HolyBolt", bc = { heal(2) }, tgt = "any" },
  { "Ironforge Rifleman", "minion", 3, 2, 2, "INV_Weapon_Rifle_01", bc = { dmg(1) }, tgt = "any" },
  { "Darkshire Watchman", "minion", 3, 2, 4, "INV_Shield_05", kw = { taunt = true } },
  { "Gnomish Inventor", "minion", 4, 2, 4, "INV_Misc_Gear_03", bc = { draw(1) } },
  { "Frostmane Yeti", "minion", 4, 4, 5, "Ability_Hunter_Pet_Bear" },
  { "Orgrimmar Grunt", "minion", 3, 3, 3, "Ability_Warrior_Charge" },
  { "Booty Bay Bodyguard", "minion", 5, 5, 4, "INV_Shield_06", kw = { taunt = true } },
  { "Stormpike Commando", "minion", 5, 4, 2, "Ability_Warrior_Rampage", bc = { dmg(2) }, tgt = "any" },
  { "Boulderfist Ogre", "minion", 6, 6, 7, "Ability_Hunter_Pet_Gorilla" },
  { "War Golem", "minion", 7, 7, 7, "INV_Misc_Gear_01" },
  { "Fireball", "spell", 4, nil, nil, "Spell_Fire_FlameBolt", ops = { dmg(6) }, tgt = "any" },
  { "Frost Shock", "spell", 2, nil, nil, "Spell_Frost_FrostShock", ops = { dmg(2), freeze("t") }, tgt = "enemy" },
  { "Holy Light", "spell", 2, nil, nil, "Spell_Holy_HolyBolt", ops = { heal(6) }, tgt = "friend" },
  { "Blessing of Kings", "spell", 4, nil, nil, "Spell_Magic_MageArmor", ops = { buff(4, 4) }, tgt = "fmin" },
  { "Arcane Intellect", "spell", 3, nil, nil, "Spell_Holy_MagicalSentry", ops = { draw(2) } },
  { "Consecration", "spell", 4, nil, nil, "Spell_Holy_InnerFire", ops = { dmg(2, "emin") } },
  { "Fiery War Axe", "weapon", 2, 3, 2, "INV_Axe_09" },
  { "Light's Justice", "weapon", 1, 1, 4, "INV_Mace_02" },
}
B.BASIC = {}
function B.registerBasics()
  for _, b in ipairs(BASIC_LIST) do
    local d = { type = b[2], cost = b[3], name = b[1], key = "b:" .. b[1], tier = 1, kind = 0, basic = true, icon = b[6] }
    if b[2] == "minion" then d.atk, d.hp, d.kw, d.bc, d.tgt = b[4], b[5], copy(b.kw or {}), b.bc, b.tgt
    elseif b[2] == "spell" then d.ops, d.tgt = b.ops, b.tgt
    else d.atk, d.dur = b[4], b[5]; d.ops = { { op = "weapon", a = b[4], d = b[5] } } end
    d.text = B.describe(d)
    B.defs[d.key] = d; B.BASIC[#B.BASIC + 1] = d.key
  end
  B.defs.coin = { type = "spell", cost = 0, name = "Lucky Coin", key = "coin", tier = 1, kind = 0, icon = "INV_Misc_Coin_01", ops = { { op = "mana", n = 1 } }, special = true }
  B.defs.coin.text = "Gain 1 Mana Crystal this turn only."
end
B.registerBasics()

-- ---------------------------------------------------------------------------
-- Heroes and their powers
-- ---------------------------------------------------------------------------
B.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
B.HERO = {
  WARRIOR = { title = "Warrior", power = "Armor Up!", cost = 2, ops = { armor(3) }, text = "Gain 3 Armor." },
  PALADIN = { title = "Paladin", power = "Reinforce", cost = 3, ops = { summon(1, tok("hand")), armor(1) }, text = "Summon a 1/1 Silver Hand Recruit. Gain 1 Armor." },
  HUNTER = { title = "Hunter", power = "Steady Shot", cost = 2, ops = { dmg(2, "eface"), armor(1) }, text = "Deal 2 damage to the enemy hero. Gain 1 Armor." },
  ROGUE = { title = "Rogue", power = "Dagger Mastery", cost = 2, ops = { { op = "weapon", a = 1, d = 2 } }, text = "Equip a 1/2 Dagger." },
  PRIEST = { title = "Priest", power = "Lesser Heal", cost = 2, ops = { heal(2), armor(1) }, tgt = "any", text = "Restore 2 Health. Gain 1 Armor." },
  SHAMAN = { title = "Shaman", power = "Totemic Call", cost = 2, ops = { { op = "summon", n = 1, pick = {
    { name = "Searing Totem", atk = 1, hp = 1, icon = "Spell_Fire_SearingTotem", token = true },
    { name = "Stoneclaw Totem", atk = 0, hp = 2, icon = "Spell_Nature_StoneClawTotem", kw = { taunt = true }, token = true },
    { name = "Healing Totem", atk = 0, hp = 2, icon = "Spell_Nature_HealingWaveGreater", token = true, eot = { heal(1, "fall") } },
  } } }, text = "Summon a random Totem." },
  MAGE = { title = "Mage", power = "Fireblast", cost = 2, ops = { dmg(1) }, tgt = "any", text = "Deal 1 damage." },
  WARLOCK = { title = "Warlock", power = "Life Tap", cost = 2, ops = { dmg(1, "fface"), draw(1) }, text = "Draw a card and take 1 damage." },
  DRUID = { title = "Druid", power = "Shapeshift", cost = 2, ops = { { op = "hero", a = 1 }, armor(1) }, text = "+1 Attack this turn. +1 Armor." },
}
-- the basic class cards (after the heroes: the Totem Carver borrows the Shaman's totems)
for _, b in ipairs(BASIC_CLASS) do
  local d = fromDesign(b[4])
  d.name, d.key, d.tier, d.kind, d.basic, d.icon, d.hclass = b[2], "b:" .. b[2], 1, 0, true, b[3], b[1]
  d.text = B.describe(d)
  B.defs[d.key] = d; B.BASIC[#B.BASIC + 1] = d.key
end
B.OPPONENTS = {
  WARRIOR = "Grakthar the Unyielding", PALADIN = "Aldric Dawnward", HUNTER = "Sylvara Swiftbow", ROGUE = "Vex Nightblade", PRIEST = "Mother Elowen",
  SHAMAN = "Hargul Stormtongue", MAGE = "Archmage Ilyra", WARLOCK = "Malvek the Pale", DRUID = "Thalor Greenmane",
}

-- ---------------------------------------------------------------------------
-- The game
-- ---------------------------------------------------------------------------
local function rnd(G, n) G.seed = (G.seed * 48271) % 2147483647; return G.seed % n + 1 end
B.rnd = rnd
local function ev(G, e) if not G.sim then G.ev[#G.ev + 1] = e end end
function B.ref(o) if o.isHero then return "h" .. o.side end return o.uid end
function B.char(G, ref)
  if ref == nil then return nil end
  if type(ref) == "string" then local s = tonumber(ref:sub(2)); return G.p[s] end
  for s = 1, 2 do for _, m in ipairs(G.p[s].board) do if m.uid == ref then return m end end end
end
local function shuffle(G, t) for i = #t, 2, -1 do local j = rnd(G, i); t[i], t[j] = t[j], t[i] end end

function B.new(o)
  local G = { seed = (o.seed or 777) % 2147483646 + 1, uid = 0, turn = 0, cur = 0, p = {}, ev = {}, over = false, winner = nil, sim = false, phase = "mull", mull = { false, false } }
  for s = 1, 2 do
    local deck = {}
    for i, k in ipairs(o.decks[s]) do deck[i] = k end
    local P = { side = s, isHero = true, name = o.names and o.names[s] or ("Player " .. s), class = o.classes and o.classes[s] or "WARRIOR",
                hp = B.HP, maxhp = B.HP, armor = 0, mana = 0, maxMana = 0, deck = deck, hand = {}, board = {}, weapon = false, att = 0, tempAtk = 0,
                hpUsed = false, fatigue = 0, frozen = false, spent = 0, atk = 0, nplayed = 0, ol = 0, olNext = 0, tribesNow = {}, tribesLast = {}, spells = 0 }
    shuffle(G, deck)
    G.p[s] = P
  end
  G.first = o.first or rnd(G, 2)
  for s = 1, 2 do
    local n = (s == G.first) and 3 or 4
    for _ = 1, n do local k = table.remove(G.p[s].deck); if k then G.p[s].hand[#G.p[s].hand + 1] = k end end
  end
  local second = 3 - G.first
  for _ = 1, B.TUNE.secondExtra do local k = table.remove(G.p[second].deck); if k then G.p[second].hand[#G.p[second].hand + 1] = k end end
  G.p[second].armor = B.TUNE.secondArmor
  G.p[second].hand[#G.p[second].hand + 1] = "coin"
  return G
end

-- a rule that hands you a card by name (a Horseman's Spirit): its rules worked out if they aren't yet
function B.ensure(k)
  if B.defs[k] then return B.defs[k] end
  for i, c in ipairs(RG.ARCADE_DATA or {}) do
    if c[2] == k and not c[9] then return B.derive({ id = i, kind = c[1], name = c[2], tier = c[3], ref = c[4], text = c[5], dun = c[6], field = c[7], bound = c[8] }) end
  end
  local s = RG.ArcadeSecretByKey and RG.ArcadeSecretByKey(k)
  if s then return B.derive(s) end
end

local function draw1(G, s)
  local P = G.p[s]
  local k = table.remove(P.deck)
  if not k then
    P.fatigue = P.fatigue + 1
    ev(G, { t = "fatigue", side = s, n = P.fatigue })
    B.damage(G, P, P.fatigue)
    return
  end
  if #P.hand >= B.MAXHAND then ev(G, { t = "burn", side = s, key = k }); return end
  P.hand[#P.hand + 1] = k
  ev(G, { t = "draw", side = s, key = k })
end

-- replace the cards you do not want in your opening hand (set: { [handIndex] = true })
function B.mulligan(G, s, set)
  if G.phase ~= "mull" or G.mull[s] then return false end
  local P = G.p[s]
  local back = {}
  for i = #P.hand, 1, -1 do
    if set and set[i] and P.hand[i] ~= "coin" then
      local fresh = table.remove(P.deck)
      if fresh then back[#back + 1] = P.hand[i]; P.hand[i] = fresh end   -- (an empty deck: the card simply stays)
    end
  end
  for _, k in ipairs(back) do P.deck[#P.deck + 1] = k end
  if #back > 0 then shuffle(G, P.deck) end
  G.mull[s] = true
  if G.mull[1] and G.mull[2] then B.startGame(G) end
  return true
end

function B.startGame(G)
  G.phase = "play"
  G.cur = G.first; G.turn = 1
  B.beginTurn(G)
end

function B.beginTurn(G)
  local s = G.cur
  local P = G.p[s]
  P.maxMana = min(B.MAXMANA, P.maxMana + 1)
  P.ol, P.olNext = P.olNext or 0, 0                   -- Overload: last turn's locks this turn's crystals
  P.mana = max(0, P.maxMana - P.ol); P.spent = 0
  P.att, P.tempAtk, P.hpUsed = 0, 0, false
  P.nplayed, P.spells = 0, 0
  P.tribesLast, P.tribesNow = P.tribesNow or {}, {}
  for _, m in ipairs(P.board) do m.sick = false; m.att = 0; m.rushOnly = nil end
  ev(G, { t = "turn", side = s, n = G.turn })
  if not (B.TUNE.firstSkipDraw and G.turn == 1 and s == G.first) then draw1(G, s) end
  B.fire(G, s, "start")
  B.resolve(G)
end

function B.endTurn(G, s)
  if G.over or G.phase ~= "play" or G.cur ~= s then return false end
  if G.pend then B.choose(G, s, 1) end   -- (a Discover left open: the first card is taken)
  local P = G.p[s]
  for _, m in ipairs({ unpack(P.board) }) do
    if m.eot and not m.silenced and m.hp > 0 then B.apply(G, s, m.eot, nil, m) end
  end
  for _, m in ipairs(P.board) do if m.frozen then m.frozen = false end end
  -- "this turn" attack goes away at the end of the turn, whoever's minion it was given to
  for side = 1, 2 do for _, m in ipairs(G.p[side].board) do
    if m.tempA and m.tempA ~= 0 then m.atk = math.max(0, m.atk - m.tempA); m.tempA = 0 end
  end end
  P.frozen = false; P.tempAtk = 0
  P.discount, P.tax = nil, nil
  B.resolve(G)
  if G.over then return true end
  if P.extraTurn then
    -- The Hourglass of Forever: the same player goes again
    P.extraTurn = nil
    B.beginTurn(G)
    return true
  end
  G.cur = 3 - s
  if G.cur == G.first then G.turn = G.turn + 1 end
  B.beginTurn(G)
  return true
end

function B.heroAtk(P) return (P.weapon and P.weapon.atk or 0) + (P.tempAtk or 0) end

-- ----- damage and friends -----
function B.damage(G, t, n, src, combat)
  if not t or n <= 0 then return 0 end
  local dealt = n
  if t.isHero then
    local a = min(t.armor, n); t.armor = t.armor - a
    t.hp = t.hp - (n - a)
    ev(G, { t = "dmg", tgt = B.ref(t), n = n })
  else
    if t.kw.shield then t.kw.shield = nil; ev(G, { t = "pop", tgt = t.uid }); return 0 end
    t.hp = t.hp - n
    if combat and src and src.kw and src.kw.poison then t.hp = min(t.hp, 0) end
    ev(G, { t = "dmg", tgt = t.uid, n = n })
    if t.hp > 0 then B.selfFire(G, t, "hurt", src) end
  end
  if src and src.kw and src.kw.lifesteal and src.side then B.heal(G, G.p[src.side], dealt) end
  return dealt
end
local fire
function B.heal(G, t, n)
  if not t or n <= 0 then return end
  local before = t.hp
  t.hp = min(t.maxhp, t.hp + n)
  if t.hp > before then ev(G, { t = "heal", tgt = B.ref(t), n = t.hp - before }); fire(G, 1, "heal"); fire(G, 2, "heal") end
end

local function mkMinion(G, s, d)
  G.uid = G.uid + 1
  return { uid = G.uid, seq = G.uid, side = s, key = d.key, name = d.name, icon = d.icon, token = d.token, atk = d.atk, hp = d.hp, maxhp = d.hp,
           kw = copy(d.kw or {}), sick = true, att = 0, frozen = false, cost = d.cost, tribe = d.tribe, dr = d.dr, eot = d.eot, kind = d.kind, tier = d.tier,
           sp = d.sp, trig = d.trig, fl = d.fl }
end
-- what a minion does about itself ("whenever this takes damage", "after this attacks"): two of them can't go on forever
function B.selfFire(G, m, evn, subject)
  local t = m.trig
  if not t or t.ev ~= evn or m.silenced or (G.dep or 0) >= 3 then return end
  G.dep = (G.dep or 0) + 1
  B.apply(G, m.side, t.ops, subject, m)
  G.dep = G.dep - 1
end
-- is one of your minions keeping this rule ("your Battlecries trigger twice")?
function B.flag(P, k, skip)
  for _, m in ipairs(P.board) do if m ~= skip and m.fl and m.fl[k] and not m.silenced and m.hp > 0 then return m.fl[k] end end
end
-- triggered abilities: "whenever you summon a Beast", "whenever another friendly minion dies", "whenever you cast a spell"...
fire = function(G, s, evn, subject, depth)
  if (depth or 0) > 3 then return end
  local P = G.p[s]; if not P then return end
  for _, m in ipairs({ unpack(P.board) }) do
    local t = m.trig
    if t and t.ev == evn and not m.silenced and m.hp > 0 and m ~= subject and (not t.tribe or (subject and subject.tribe == t.tribe)) and not (t.real and subject and subject.token) then
      B.apply(G, s, t.ops, subject, m)
    end
  end
  local w = P.weapon and P.weapon.trig
  if w and w.ev == evn and (not w.tribe or (subject and subject.tribe == w.tribe)) then B.apply(G, s, w.ops, subject, nil) end
end
B.fire = fire
local function spellDamage(P) local n = P.spBonus or 0; for _, m in ipairs(P.board) do if m.sp and not m.silenced and m.hp > 0 then n = n + m.sp end end return n end
B.spellDamage = spellDamage
function B.summonMinion(G, s, d, pos)
  local P = G.p[s]
  if #P.board >= B.MAXBOARD then return nil end
  local m = mkMinion(G, s, d)
  if pos and pos >= 1 and pos <= #P.board then table.insert(P.board, pos, m) else P.board[#P.board + 1] = m end
  ev(G, { t = "summon", tgt = m.uid, side = s })
  fire(G, s, "summon", m)
  return m
end

-- who counts as a legal target
function B.targets(G, s, spec)
  local me, foe = G.p[s], G.p[3 - s]
  local out = {}
  local function add(o) out[#out + 1] = o end
  local function foes() for _, m in ipairs(foe.board) do if not m.kw.stealth and m.hp > 0 then add(m) end end end
  local function mine() for _, m in ipairs(me.board) do if m.hp > 0 then add(m) end end end
  if spec == "any" then add(me); add(foe); mine(); foes()
  elseif spec == "enemy" then add(foe); foes()
  elseif spec == "emin" then foes()
  elseif spec == "fmin" then mine()
  elseif spec == "min" then mine(); foes()
  elseif spec == "friend" then add(me); mine()
  elseif spec == "ebig" then for _, m in ipairs(foe.board) do if not m.kw.stealth and m.hp > 0 and m.atk >= 5 then add(m) end end
  elseif spec == "esmall" then for _, m in ipairs(foe.board) do if not m.kw.stealth and m.hp > 0 and m.atk <= 3 then add(m) end end
  elseif spec == "edmg" then for _, m in ipairs(foe.board) do if not m.kw.stealth and m.hp > 0 and m.hp < m.maxhp then add(m) end end
  elseif spec == "fbeast" then for _, m in ipairs(me.board) do if m.hp > 0 and m.tribe == "beast" then add(m) end end
  elseif spec == "eundmg" then for _, m in ipairs(foe.board) do if not m.kw.stealth and m.hp > 0 and m.hp >= m.maxhp then add(m) end end
  end
  return out
end

local function scope(G, s, at, src)
  local me, foe = G.p[s], G.p[3 - s]
  local out = {}
  local function mins(P) for _, m in ipairs(P.board) do if m.hp > 0 then out[#out + 1] = m end end end
  if at == "emin" then mins(foe)
  elseif at == "fmin" then mins(me)
  elseif at == "min" then mins(me); mins(foe)
  elseif at == "eface" then out[1] = foe
  elseif at == "fface" then out[1] = me
  elseif at == "fall" then out[1] = me; mins(me)
  elseif at == "all" then out[1] = me; out[2] = foe; mins(me); mins(foe)
  elseif at == "self" then if src then out[1] = src end
  elseif at == "fother" then for _, m in ipairs(me.board) do if m.hp > 0 and m ~= src then out[#out + 1] = m end end
  elseif at == "eall" then out[1] = foe; mins(foe)
  elseif at == "mother" or at == "allo" then
    if at == "allo" then out[1] = me; out[2] = foe end
    for side = 1, 2 do for _, m in ipairs(G.p[side].board) do if m.hp > 0 and m ~= src then out[#out + 1] = m end end end
  elseif at == "adj" then
    for i, m in ipairs(me.board) do if m == src then out[1] = me.board[i - 1]; out[#out + 1] = me.board[i + 1] end end
  elseif at == "big" then
    for _, m in ipairs(foe.board) do if m.hp > 0 and (not out[1] or m.hp > out[1].hp) then out[1] = m end end
  elseif at == "rand" or at == "randmin" then
    local c = {}
    if at == "rand" then c[#c + 1] = foe end
    for _, m in ipairs(foe.board) do if m.hp > 0 then c[#c + 1] = m end end
    if #c > 0 then out[1] = c[rnd(G, #c)] end
  end
  return out
end

local function holding(P, tribe, skip)
  for i, k in ipairs(P.hand) do local d = B.defs[k]; if i ~= skip and d and d.tribe == tribe then return true end end
end
local function condOK(G, s, c, src)
  local P = G.p[s]
  if c.k == "hold" then return holding(P, c.tribe) end
  if c.k == "ctrl" then for _, m in ipairs(P.board) do if m ~= src and m.hp > 0 and m.tribe == c.tribe then return true end end return false end
  if c.k == "last" then return P.tribesLast and P.tribesLast[c.tribe] or false end
  if c.k == "weapon" then return P.weapon and true or false end
  if c.k == "died" then for _, k in ipairs(P.dead or {}) do if k == c.key then return true end end return false end
  if c.k == "armor" then return (P.armor or 0) > 0 end
  if c.k == "hurt" then return P.hp < P.maxhp end
  if c.k == "spell" then return (P.spells or 0) > 0 end
  return false
end
B.condOK = condOK
-- Discover: three different cards to choose from (the same three on both sides of a duel: the engine's own dice)
local poolKeys
function B.poolKeys()
  if poolKeys then return poolKeys end
  poolKeys = {}
  for i, c in ipairs(RG.ARCADE_DATA or {}) do
    local k = c[2]
    local d = not c[9] and (B.defs[k] or B.derive({ id = i, kind = c[1], name = c[2], tier = c[3], ref = c[4], text = c[5], dun = c[6], field = c[7], bound = c[8] }))
    if d and not d.special then poolKeys[#poolKeys + 1] = k end
  end
  for _, k in ipairs(B.BASIC) do poolKeys[#poolKeys + 1] = k end
  return poolKeys
end
local function discover(G, s, pool, src)
  local P = G.p[s]
  local cand = {}
  for _, k in ipairs(B.poolKeys()) do
    local d = B.defs[k]
    if d and (not d.hclass or d.hclass == P.class) and (not src or k ~= src.key) then
      local ok
      if pool == "spell" or pool == "minion" or pool == "weapon" then ok = d.type == pool
      elseif pool == "class" then ok = d.hclass == P.class
      elseif pool == "legendary" then ok = d.tier == 5
      else ok = d.tribe == pool end
      if d.tier == 7 then ok = false end   -- (a Mythic is never offered: you have to open one)
      if ok then cand[#cand + 1] = k end
    end
  end
  local opts = {}
  for _ = 1, 3 do
    if #cand == 0 then break end
    local i = rnd(G, #cand)
    opts[#opts + 1] = table.remove(cand, i)
  end
  if #opts == 0 then return end
  if G.cur ~= s or G.pend then   -- (not your turn, e.g. a Deathrattle: no time to choose, the first card is yours)
    if #P.hand < B.MAXHAND then P.hand[#P.hand + 1] = opts[1]; ev(G, { t = "draw", side = s, key = opts[1] }) end
    return
  end
  G.pend = { side = s, opts = opts }
  ev(G, { t = "discover", side = s })
end
function B.choose(G, s, i)
  local pd = G.pend
  if not pd or pd.side ~= s then return false end
  local k = pd.opts[tonumber(i) or 1] or pd.opts[1]
  G.pend = nil
  local P = G.p[s]
  if #P.hand >= B.MAXHAND then ev(G, { t = "burn", side = s, key = k }) else P.hand[#P.hand + 1] = k; ev(G, { t = "draw", side = s, key = k }) end
  return true
end

function B.apply(G, s, ops, target, src, spell)
  local me = G.p[s]
  local bonus = spell and spellDamage(me) or 0
  for _, o in ipairs(ops or {}) do
    local op = o.op
    local list
    if o.at == "t" or o.at == "it" then list = target and { target } or {}
    elseif o.at == "ftribe" then list = {}; for _, m in ipairs(me.board) do if m ~= src and m.hp > 0 and m.tribe == o.tribe then list[#list + 1] = m end end
    else list = scope(G, s, o.at, src) end
    if o.flt then
      local f, keep = o.flt, {}
      for _, t in ipairs(list) do
        if not t.isHero and (not f.tribe or t.tribe == f.tribe) and (not f.maxatk or t.atk <= f.maxatk) and (not f.minatk or t.atk >= f.minatk) and (not f.hurt or t.hp < t.maxhp) then keep[#keep + 1] = t end
      end
      list = keep
    end
    if op == "dmg" then for _, t in ipairs(list) do B.damage(G, t, o.n + bonus, nil) end
    elseif op == "if" then
      if condOK(G, s, o.cond, src) then B.apply(G, s, o.ops, target, src, spell) elseif o.els then B.apply(G, s, o.els, target, src, spell) end
    elseif op == "oneof" then B.apply(G, s, o.list[rnd(G, #o.list)], target, src, spell)
    elseif op == "per" then   -- once for each...
      local n, foe = 0, G.p[3 - s]
      if o.what == "ehand" then n = #foe.hand elseif o.what == "hand" then n = #me.hand
      elseif o.what == "eboard" then n = #foe.board
      elseif o.what == "dead" then n = #(me.dead or {})
      else for _, m in ipairs(me.board) do if m ~= src and m.hp > 0 and (not o.tribe or m.tribe == o.tribe) then n = n + 1 end end end
      for _ = 1, min(n, o.max or 10) do B.apply(G, s, o.ops, target, src, spell) end
    elseif op == "steal" then
      for _, t in ipairs(list) do
        if not t.isHero and t.side ~= s and t.hp > 0 and #me.board < B.MAXBOARD then
          local O = G.p[t.side]
          for i, x in ipairs(O.board) do if x == t then table.remove(O.board, i); break end end
          t.side, t.sick, t.att = s, true, 0; me.board[#me.board + 1] = t
          ev(G, { t = "summon", tgt = t.uid, side = s })
        end
      end
    elseif op == "revive" then
      local pool = {}
      for _, k in ipairs(me.dead or {}) do if not (src and src.key == k) then pool[#pool + 1] = k end end
      for _ = 1, o.n do
        if #pool == 0 then break end
        local d = B.ensure(table.remove(pool, rnd(G, #pool)))
        if d then B.summonMinion(G, s, d) end
      end
    elseif op == "root" then for _, t in ipairs(list) do if not t.isHero then t.rooted = true; ev(G, { t = "freeze", tgt = t.uid }) end end
    elseif op == "copyhand" then for _, t in ipairs(list) do if t.key and not t.token and #me.hand < B.MAXHAND then me.hand[#me.hand + 1] = t.key; ev(G, { t = "draw", side = s, key = t.key }) end end
    elseif op == "tax" then local foe = G.p[3 - s]; foe.tax = max(foe.tax or 0, o.n)
    elseif op == "disarm" then local foe = G.p[3 - s]; if foe.weapon then foe.weapon = false; ev(G, { t = "weapon", side = 3 - s }) end
    elseif op == "ready" then if src and not src.isHero then src.att = 0 end
    elseif op == "swaphp" then for _, t in ipairs(list) do if src and not t.isHero and t ~= src then t.hp, src.hp = src.hp, t.hp; t.maxhp, src.maxhp = t.hp, src.hp; ev(G, { t = "buff", tgt = t.uid }); ev(G, { t = "buff", tgt = src.uid }) end end
    elseif op == "split" then
      for _ = 1, o.n + bonus do
        local l = scope(G, s, "rand", src)
        for _, t in ipairs(l) do if t.isHero or t.hp > 0 then B.damage(G, t, 1, nil) end end
      end
    elseif op == "discover" then discover(G, s, o.pool, src)
    elseif op == "discount" then me.discount = (me.discount or 0) + o.n   -- the next card you play this turn costs less
    elseif op == "drawto" then local guard = 0; while #me.hand < o.n and #me.deck > 0 and guard < 12 do guard = guard + 1; draw1(G, s) end
    elseif op == "extraturn" then if not me.usedExtra then me.usedExtra = true; me.extraTurn = true; ev(G, { t = "armor", tgt = B.ref(me), n = 0 }) end
    elseif op == "give" then B.ensure(o.key); for _ = 1, o.n or 1 do if #me.hand < B.MAXHAND then me.hand[#me.hand + 1] = o.key; ev(G, { t = "draw", side = s, key = o.key }) end end
    elseif op == "givefoe" then local foe = G.p[3 - s]; B.ensure(o.key); for _ = 1, o.n or 1 do if #foe.hand < B.MAXHAND then foe.hand[#foe.hand + 1] = o.key; ev(G, { t = "draw", side = 3 - s, key = o.key }) end end
    elseif op == "ramp" then me.maxMana = min(B.MAXMANA, me.maxMana + o.n); ev(G, { t = "armor", tgt = B.ref(me), n = 0 })
    elseif op == "wbuff" then if me.weapon then me.weapon.atk = me.weapon.atk + o.a; me.weapon.dur = me.weapon.dur + (o.d or 0); ev(G, { t = "weapon", side = s }) end
    elseif op == "armordmg" then for _, t in ipairs(list) do B.damage(G, t, me.armor or 0, nil) end
    elseif op == "gainsp" then me.spBonus = (me.spBonus or 0) + o.n
    elseif op == "tutor" then
      for i = #me.deck, 1, -1 do
        local d = B.defs[me.deck[i]]
        if d and (d.tribe == o.pool or d.type == o.pool) then
          local k = table.remove(me.deck, i)
          if #me.hand < B.MAXHAND then me.hand[#me.hand + 1] = k; ev(G, { t = "draw", side = s, key = k }) end
          break
        end
      end
    elseif op == "bounce" then
      for _, t in ipairs(list) do
        if not t.isHero then
          local O = G.p[t.side]
          for i, x in ipairs(O.board) do if x == t then table.remove(O.board, i); break end end
          ev(G, { t = "die", tgt = t.uid, side = t.side, key = t.key, name = t.name, bounce = true })
          if not t.token and B.defs[t.key] and #O.hand < B.MAXHAND then O.hand[#O.hand + 1] = t.key end
        end
      end
    elseif op == "transform" then
      for _, t in ipairs(list) do
        if not t.isHero then
          local k = o.tok
          t.name, t.icon, t.token, t.atk, t.hp, t.maxhp, t.kw = k.name, k.icon, true, k.atk, k.hp, k.hp, copy(k.kw or {})
          t.dr, t.eot, t.trig, t.sp, t.tribe, t.tempA, t.frozen, t.key, t.fl, t.rooted = nil, nil, nil, nil, k.tribe, 0, false, nil, nil, nil
          ev(G, { t = "silence", tgt = t.uid })
        end
      end
    elseif op == "heal" then for _, t in ipairs(list) do B.heal(G, t, o.n) end
    elseif op == "buff" then
      for _, t in ipairs(list) do
        if not t.isHero then
          t.atk = max(0, t.atk + o.a); t.hp = t.hp + o.h; t.maxhp = t.maxhp + o.h
          if o.temp then t.tempA = (t.tempA or 0) + o.a end
          ev(G, { t = "buff", tgt = t.uid })
        end
      end
    elseif op == "kw" then for _, t in ipairs(list) do if not t.isHero then t.kw[o.k] = true; if o.k == "charge" then t.sick = false end; ev(G, { t = "buff", tgt = t.uid }) end end
    elseif op == "draw" then for _ = 1, o.n do draw1(G, s) end
    elseif op == "armor" then me.armor = me.armor + o.n; ev(G, { t = "armor", tgt = B.ref(me), n = o.n }); fire(G, s, "armor")
    elseif op == "summon" then
      for _ = 1, o.n do
        local d = o.pick and o.pick[rnd(G, #o.pick)] or o.tok
        B.summonMinion(G, s, d)
      end
    elseif op == "destroy" then
      if o.at == "all" and not o.flt then for _, t in ipairs(scope(G, s, "min")) do t.hp = 0 end
      else for _, t in ipairs(list) do if not t.isHero then t.hp = 0 end end end
    elseif op == "freeze" then for _, t in ipairs(list) do t.frozen = true; ev(G, { t = "freeze", tgt = B.ref(t) }) end
    elseif op == "silence" then
      for _, t in ipairs(list) do
        if not t.isHero then t.kw = {}; t.dr = nil; t.eot = nil; t.trig = nil; t.sp = nil; t.fl = nil; t.rooted = nil; t.silenced = true; t.frozen = false; ev(G, { t = "silence", tgt = t.uid }) end
      end
    elseif op == "mana" then me.mana = min(B.MAXMANA, me.mana + o.n)
    elseif op == "weapon" then me.weapon = { atk = o.a, dur = o.d, name = o.name or "Weapon", kw = o.kw, vs = o.vs, hit = o.hit, dr = o.dr, trig = o.trig }; ev(G, { t = "weapon", side = s })
    elseif op == "hero" then me.tempAtk = (me.tempAtk or 0) + o.a
    end
  end
end

function B.resolve(G)
  for _ = 1, 40 do
    local dead = {}
    for s = 1, 2 do for _, m in ipairs(G.p[s].board) do if m.hp <= 0 then dead[#dead + 1] = m end end end
    if #dead == 0 then break end
    table.sort(dead, function(a, b) return a.seq < b.seq end)
    for _, m in ipairs(dead) do
      local P = G.p[m.side]
      for i, x in ipairs(P.board) do if x == m then table.remove(P.board, i); break end end
      ev(G, { t = "die", tgt = m.uid, side = m.side, key = m.key, name = m.name })
    end
    for _, m in ipairs(dead) do
      if m.dr and not m.silenced then
        B.apply(G, m.side, m.dr, nil, m)
        if B.flag(G.p[m.side], "dr2") then B.apply(G, m.side, m.dr, nil, m) end
      end
      if m.key and not m.token then local P = G.p[m.side]; P.dead = P.dead or {}; P.dead[#P.dead + 1] = m.key end
      fire(G, m.side, "death", m)
      fire(G, 3 - m.side, "edeath", m)
    end
  end
  if not G.over then
    local a, b = G.p[1].hp <= 0, G.p[2].hp <= 0
    if a or b then
      G.over = true
      G.winner = (a and b) and 0 or (a and 2 or 1)
      ev(G, { t = "over", winner = G.winner })
    end
  end
end

-- ----- playing -----
local function contains(list, x) for _, v in ipairs(list) do if v == x then return true end end end

-- what a card in your hand costs right now (a discount applies to the next card you play this turn)
function B.costOf(G, s, key)
  local d = B.defs[key]
  if not d then return 0 end
  local P = G.p[s]
  local n = d.cost - (P.discount or 0)
  if d.type == "spell" and P.tax then n = n + P.tax end
  for _, m in ipairs(P.board) do
    local c = m.fl and m.fl.cheap
    if c and not m.silenced and ((c.type and c.type == d.type) or (c.tribe and c.tribe == d.tribe)) then n = n - c.n end
  end
  return max(0, n)
end
function B.canPlay(G, s, hi)
  if G.over or G.phase ~= "play" or G.cur ~= s then return false, "It is not your turn." end
  if G.pend then return false, "Choose a card first." end
  local P = G.p[s]
  local key = P.hand[hi]; local d = key and B.defs[key]
  if not d then return false, "No such card." end
  if B.costOf(G, s, key) > P.mana then return false, "Not enough mana." end
  if d.type == "minion" and #P.board >= B.MAXBOARD then return false, "Your board is full." end
  if d.type == "spell" and d.tgt and #B.targets(G, s, d.tgt) == 0 then return false, "There is no valid target." end
  return true
end

-- does playing this card need you to choose something? (spells always do if they have a target; battlecries only when one exists)
function B.needsTarget(G, s, hi)
  local d = B.defs[G.p[s].hand[hi]]
  if not d or not d.tgt then return nil end
  if #B.targets(G, s, d.tgt) == 0 then return nil end
  return d.tgt
end

function B.play(G, s, hi, tref, pos)
  local ok, why = B.canPlay(G, s, hi)
  if not ok then return false, why end
  local P = G.p[s]
  local key = P.hand[hi]; local d = B.defs[key]
  local tg
  if d.tgt and #B.targets(G, s, d.tgt) > 0 then
    tg = B.char(G, tref)
    if not tg or not contains(B.targets(G, s, d.tgt), tg) then return false, "Choose a valid target." end
  end
  local paid = B.costOf(G, s, key)
  P.mana = P.mana - paid; P.spent = P.spent + paid
  P.discount = nil
  table.remove(P.hand, hi)
  ev(G, { t = "play", side = s, key = key })
  if not G.sim then P.played = P.played or {}; P.played[key] = true end
  local combo = d.combo and (P.nplayed or 0) > 0
  P.nplayed = (P.nplayed or 0) + 1
  if d.ol then P.olNext = (P.olNext or 0) + d.ol end
  if d.tribe then P.tribesNow = P.tribesNow or {}; P.tribesNow[d.tribe] = true end
  if d.type == "minion" then
    local m = B.summonMinion(G, s, d, pos)
    if m then
      if combo then B.apply(G, s, d.combo, tg, m)
      elseif d.bc then
        B.apply(G, s, d.bc, tg, m)
        if B.flag(P, "bc2", m) and not G.pend then B.apply(G, s, d.bc, tg, m) end
      end
    end
  elseif d.type == "spell" then
    B.apply(G, s, combo and d.combo or d.ops, tg, nil, true)
    P.spells = (P.spells or 0) + 1
    fire(G, s, "spell"); fire(G, 3 - s, "espell")
  else
    local w = d.wp or {}
    P.weapon = { atk = d.atk, dur = d.dur, name = d.name, key = key, ranged = w.ranged, kw = w.kw, vs = w.vs, hit = w.hit, dr = w.dr, trig = w.trig }
    ev(G, { t = "weapon", side = s })
    if combo then B.apply(G, s, d.combo, tg, nil) elseif d.bc then B.apply(G, s, d.bc, tg, nil) end
  end
  fire(G, s, "card")
  B.resolve(G)
  return true
end

-- ----- attacking -----
function B.canAttack(G, s, a)
  if G.over or G.phase ~= "play" or G.cur ~= s then return false, "It is not your turn." end
  if G.pend then return false, "Choose a card first." end
  if a.side ~= s then return false end
  if a.isHero then
    if a.frozen then return false, "Your hero is frozen." end
    if B.heroAtk(a) <= 0 then return false, "Your hero has no attack." end
    if a.att >= ((a.weapon and a.weapon.kw and a.weapon.kw.windfury) and 2 or 1) then return false, "Your hero has already attacked." end
    return true
  end
  if a.frozen then return false, "That minion is frozen." end
  if a.rooted then return false, "That minion is webbed." end
  if a.fl and a.fl.noatk then return false, "That minion can't attack." end
  if a.atk <= 0 then return false, "That minion has no attack." end
  if a.att >= (a.kw.windfury and 2 or 1) then return false, "That minion has already attacked." end
  if a.sick and not (a.kw.charge or a.kw.rush) then return false, "That minion needs a turn to get ready." end
  return true
end

function B.attackTargets(G, s, a)
  local foe = G.p[3 - s]
  local seen, taunts = {}, {}
  for _, m in ipairs(foe.board) do
    if not m.kw.stealth and m.hp > 0 then seen[#seen + 1] = m; if m.kw.taunt then taunts[#taunts + 1] = m end end
  end
  if #taunts > 0 then return taunts end
  local out = {}
  local rushOnly = (not a.isHero) and a.sick and a.kw.rush and not a.kw.charge
  if not rushOnly then out[1] = foe end
  for _, m in ipairs(seen) do out[#out + 1] = m end
  return out
end

function B.attack(G, s, aref, dref)
  local a, d = B.char(G, aref), B.char(G, dref)
  if not a or not d then return false, "Bad target." end
  local ok, why = B.canAttack(G, s, a)
  if not ok then return false, why end
  if not contains(B.attackTargets(G, s, a), d) then return false, "You cannot attack that." end
  ev(G, { t = "attack", a = B.ref(a), d = B.ref(d) })
  local atk = a.isHero and B.heroAtk(a) or a.atk
  a.att = a.att + 1
  if a.kw then a.kw.stealth = nil end
  local w = a.isHero and a.weapon or nil
  local vs = w and w.vs or a.fl and a.fl.vs
  if vs and not d.isHero and d.tribe == vs then atk = atk * 2 end
  local beside
  if a.fl and a.fl.cleave and not d.isHero then   -- (who stood next to it when the blow fell)
    local fb = G.p[d.side].board
    for i, x in ipairs(fb) do if x == d then beside = { fb[i - 1] or false, fb[i + 1] or false }; break end end
  end
  local back = (d.isHero or (w and w.ranged)) and 0 or d.atk
  B.damage(G, d, atk, a, true)
  if beside then for _, x in ipairs(beside) do if x and x.hp > 0 then B.damage(G, x, atk, a, true) end end end
  if back > 0 then B.damage(G, a, back, d, true) end
  if w then
    if w.kw and w.kw.lifesteal then B.heal(G, a, atk) end
    if w.kw and w.kw.poison and not d.isHero then d.hp = min(d.hp, 0) end
    if w.hit then B.apply(G, s, w.hit, d, nil) end
    if a.weapon == w then
      w.dur = w.dur - 1
      if w.dur <= 0 then a.weapon = false; if w.dr then B.apply(G, s, w.dr, nil, nil) end end
    end
  end
  if a.isHero then fire(G, s, "hero", d)
  elseif a.hp > 0 then
    B.selfFire(G, a, "attack", d)
    if not d.isHero and d.hp <= 0 then B.selfFire(G, a, "kill", d) end
  end
  B.resolve(G)
  return true
end

function B.canHeroPower(G, s)
  if G.over or G.phase ~= "play" or G.cur ~= s or G.pend then return false end
  local P = G.p[s]; local h = B.HERO[P.class]
  if P.hpUsed then return false, "You already used your hero power." end
  if P.mana < h.cost then return false, "Not enough mana." end
  if h.ops[1].op == "summon" and not h.ops[1].pick and #P.board >= B.MAXBOARD then return false, "Your board is full." end
  if h.tgt and #B.targets(G, s, h.tgt) == 0 then return false end
  return true
end
function B.heroPower(G, s, tref)
  local ok, why = B.canHeroPower(G, s)
  if not ok then return false, why end
  local P = G.p[s]; local h = B.HERO[P.class]
  local tg
  if h.tgt then tg = B.char(G, tref); if not tg or not contains(B.targets(G, s, h.tgt), tg) then return false, "Choose a target." end end
  P.mana = P.mana - h.cost; P.spent = P.spent + h.cost; P.hpUsed = true
  ev(G, { t = "power", side = s })
  B.apply(G, s, h.ops, tg, nil)
  B.resolve(G)
  return true
end

-- ---------------------------------------------------------------------------
-- A computer opponent: tries every move, looks at how the board would end up, and picks the best
-- ---------------------------------------------------------------------------
local function cloneMinion(m) local c = copy(m); c.kw = copy(m.kw); return c end
function B.clone(G)
  local C = copy(G)
  C.ev, C.sim = {}, true
  C.p = {}
  for s = 1, 2 do
    local P = G.p[s]
    local Q = copy(P)
    Q.deck, Q.hand, Q.board = copy(P.deck), copy(P.hand), {}
    for i, m in ipairs(P.board) do Q.board[i] = cloneMinion(m) end
    if P.weapon then Q.weapon = copy(P.weapon) end
    if P.dead then Q.dead = copy(P.dead) end
    Q.tribesNow, Q.tribesLast = copy(P.tribesNow or {}), copy(P.tribesLast or {})
    C.p[s] = Q
  end
  return C
end

local function minionValue(m)
  if m.hp <= 0 then return 0 end
  local v = m.atk * 1.6 + m.hp * 1.2 + 0.8
  if m.kw.taunt then v = v + 1.3 + m.hp * 0.25 end
  if m.kw.shield then v = v + m.atk * 0.9 + 1 end
  if m.kw.windfury then v = v + m.atk * 1.1 end
  if m.kw.lifesteal then v = v + m.atk * 0.8 + 0.5 end
  if m.kw.poison then v = v + 2.5 end
  if m.kw.stealth then v = v + 0.6 end
  if m.dr then v = v + 1.2 end
  if m.eot then v = v + 1.6 end
  if m.sp then v = v + 1.3 * m.sp end
  if m.trig then v = v + 1.6 end
  if m.frozen then v = v - m.atk * 0.7 end
  if m.rooted then v = v - m.atk * 1.3 end
  if m.fl then v = v + (m.fl.noatk and -m.atk * 1.2 or 0) + ((m.fl.dr2 or m.fl.bc2 or m.fl.cheap) and 2.5 or 0) + (m.fl.cleave and m.atk * 0.4 or 0) end
  return v
end
function B.eval(G, s)
  local me, foe = G.p[s], G.p[3 - s]
  if G.over then return G.winner == s and 1000 or (G.winner == 0 and 0 or -1000) end
  local v = 0
  for _, m in ipairs(me.board) do v = v + minionValue(m) end
  for _, m in ipairs(foe.board) do v = v - minionValue(m) * 1.05 end
  v = v + (me.hp + me.armor * 0.85) - 1.2 * (foe.hp + foe.armor * 0.85)
  if foe.hp <= 8 then v = v + (8 - foe.hp) * 1.4 end
  if me.hp <= 10 then v = v - (10 - me.hp) * 0.7 end
  v = v + 1.6 * #me.hand - 0.9 * #foe.hand
  if me.weapon then v = v + me.weapon.atk * me.weapon.dur * 0.9 end
  if foe.weapon then v = v - foe.weapon.atk * foe.weapon.dur * 0.9 end
  v = v + 0.25 * me.spent
  if me.weapon and (me.weapon.hit or me.weapon.dr or me.weapon.trig) then v = v + 1.5 end
  if foe.tax then v = v + 0.5 * foe.tax end
  if me.frozen then v = v - 1 end
  v = v - 1.1 * (me.olNext or 0) + 1.4 * (me.maxMana or 0)
  if G.pend and G.pend.side == s then v = v + 1.6 end
  if me.extraTurn then v = v + 9 end
  if foe.extraTurn then v = v - 9 end
  v = v + 0.6 * (me.discount or 0)
  return v
end

function B.actions(G, s)
  local acts, P = {}, G.p[s]
  if G.pend then
    if G.pend.side == s then for i = 1, #G.pend.opts do acts[#acts + 1] = { t = "pick", i = i } end end
    return acts
  end
  local seen = {}
  for i, key in ipairs(P.hand) do
    local d = B.defs[key]
    if d and not seen[key] and B.canPlay(G, s, i) then
      seen[key] = true
      local need = B.needsTarget(G, s, i)
      if need then for _, t in ipairs(B.targets(G, s, d.tgt)) do acts[#acts + 1] = { t = "play", i = i, tgt = B.ref(t) } end
      else acts[#acts + 1] = { t = "play", i = i } end
    end
  end
  local atk = {}
  if B.canAttack(G, s, P) then atk[#atk + 1] = P end
  for _, m in ipairs(P.board) do if B.canAttack(G, s, m) then atk[#atk + 1] = m end end
  for _, a in ipairs(atk) do
    for _, d in ipairs(B.attackTargets(G, s, a)) do acts[#acts + 1] = { t = "att", a = B.ref(a), d = B.ref(d) } end
  end
  if B.canHeroPower(G, s) then
    local h = B.HERO[P.class]
    if h.tgt then for _, t in ipairs(B.targets(G, s, h.tgt)) do acts[#acts + 1] = { t = "hp", tgt = B.ref(t) } end
    else acts[#acts + 1] = { t = "hp" } end
  end
  return acts
end

function B.exec(G, s, act)
  if act.t == "play" then return B.play(G, s, act.i, act.tgt)
  elseif act.t == "att" then return B.attack(G, s, act.a, act.d)
  elseif act.t == "hp" then return B.heroPower(G, s, act.tgt)
  elseif act.t == "pick" then return B.choose(G, s, act.i) end
  return false
end

-- level 1 = apprentice (sloppy), 2 = adept, 3 = archmage
-- which Discover card the computer takes: something it can play soon, the stronger the better
function B.pickScore(G, s, k)
  local d = B.defs[k]; if not d then return 0 end
  local P = G.p[s]
  local v = (d.tier or 1) * 0.6 + d.cost * 0.4
  if d.cost <= P.maxMana + 1 then v = v + 6 end
  if d.type == "minion" and #P.board < 3 then v = v + 1.5 end
  if d.hclass then v = v + 1 end
  return v
end
function B.aiPick(G, s, level)
  if G.pend then
    if G.pend.side ~= s then return nil end
    local best, bv = 1, -1e9
    for i, k in ipairs(G.pend.opts) do local v = B.pickScore(G, s, k) + (level == 1 and math.random() * 4 or 0); if v > bv then best, bv = i, v end end
    return { t = "pick", i = best }
  end
  local base = B.eval(G, s)
  local best, bestV = nil, base + 0.05
  local noise = level == 1 and 5 or level == 2 and 1.5 or 0
  for _, act in ipairs(B.actions(G, s)) do
    local C = B.clone(G)
    if B.exec(C, s, act) then
      local v
      local key = act.t == "play" and G.p[s].hand[act.i]
      if key == "coin" then
        v = -1e9
        for _, a2 in ipairs(B.actions(C, s)) do
          local D = B.clone(C)
          if B.exec(D, s, a2) then v = max(v, B.eval(D, s)) end
        end
        if v < base + 0.9 then v = -1e9 end
      else
        v = B.eval(C, s)
        -- a Combo card is worth saving for after another card
        local d = key and B.defs[key]
        if d and d.combo and (G.p[s].nplayed or 0) == 0 then
          for i2, k2 in ipairs(G.p[s].hand) do if i2 ~= act.i and k2 ~= key and B.canPlay(G, s, i2) then v = v - 1.5; break end end
        end
        -- ... and playing another card first is worth what the Combo card then does: look one card further when the
        -- hand holds a Combo card (a cheap card that sets up a big Combo looks poor on its own)
        if key and level >= 2 and not (d and d.combo) then
          local hasCombo = false
          for _, k2 in ipairs(C.p[s].hand) do local d2 = B.defs[k2]; if d2 and d2.combo then hasCombo = true; break end end
          if hasCombo then
            for _, a2 in ipairs(B.actions(C, s)) do
              local k2 = a2.t == "play" and C.p[s].hand[a2.i]
              local d2 = k2 and B.defs[k2]
              if d2 and d2.combo then
                local D = B.clone(C)
                if B.exec(D, s, a2) then v = max(v, B.eval(D, s) - 0.3) end
              end
            end
          end
        end
      end
      if noise > 0 then v = v + (math.random() - 0.5) * noise * 2 end
      if v > bestV then best, bestV = act, v end
    end
  end
  if best and level == 1 and math.random() < 0.12 then return nil end
  return best
end

-- ---------------------------------------------------------------------------
-- Decks
-- ---------------------------------------------------------------------------
local CURVE = { [0] = 0, 3, 5, 5, 4, 4, 3, 2, 2, 1, 1 }   -- how many cards of each cost
-- A fingerprint of the rules: every card's cost, stats, keywords and effects, the heroes and the tuning. Two players can only
-- duel when theirs match (the version number alone isn't enough: data updates change it without touching the rules,
-- and a balance change can't be told apart from a data update by the number).
local rulesFP
local function ser(v, depth)
  depth = depth or 0
  if depth > 6 then return "" end
  local t = type(v)
  if t ~= "table" then return tostring(v) end
  local ks = {}
  for k in pairs(v) do if k ~= "icon" and k ~= "text" and k ~= "name" then ks[#ks + 1] = k end end
  table.sort(ks, function(a, b) return tostring(a) < tostring(b) end)
  local out = {}
  for _, k in ipairs(ks) do out[#out + 1] = tostring(k) .. "=" .. ser(v[k], depth + 1) end
  return "{" .. table.concat(out, ",") .. "}"
end
function B.rulesHash(RGt)
  if rulesFP then return rulesFP end
  local h = 5381
  local function add(str) for i = 1, #str do h = (h * 33 + str:byte(i)) % 2147483629 end end
  for i, c in ipairs((RGt and RGt.ARCADE_DATA) or {}) do
    local cc = { id = i, kind = c[1], name = c[2], tier = c[3], ref = c[4], text = c[5], dun = c[6], field = c[7], bound = c[8], key = c[9] }
    local d = B.defs[c[9] or c[2]] or B.derive(cc)
    if d then add(c[9] or c[2]); add(ser({ d.type, d.cost, d.atk, d.hp, d.dur, d.kw, d.ops, d.bc, d.dr, d.eot, d.tgt, d.sp, d.combo, d.ol, d.trig, d.hclass, d.fl, d.wp })) end
  end
  for _, k in ipairs(B.BASIC) do local d = B.defs[k]; add(k); add(ser({ d.type, d.cost, d.atk, d.hp, d.dur, d.kw, d.ops, d.bc, d.dr, d.eot, d.tgt, d.sp, d.combo, d.ol, d.trig, d.hclass, d.fl, d.wp })) end
  add(ser(B.HERO)); add(ser(B.TUNE)); add(table.concat({ B.MAXMANA, B.MAXHAND, B.MAXBOARD, B.DECK, B.HP }, ","))
  rulesFP = string.format("%08x", h)
  return rulesFP
end

function B.maxCopies(d) return (d.tier or 1) >= 5 and 1 or 2 end
-- a card and its alternate painting are one card to a deck: how many of either are in it already (cards: { [key] = n })
function B.sameIn(cards, key)
  local d = B.defs[key]
  local base, n = d and d.same or key, 0
  for k, v in pairs(cards) do local e = B.defs[k]; if k ~= key and (k == base or (e and e.same == base)) then n = n + v end end
  return n
end
-- class cards only go in that hero's decks
function B.classOK(d, cls) return not (d and d.hclass) or d.hclass == cls end

-- pool: list of keys; maxTier limits rarity; rnd: function(n)->1..n; cls: the hero (class cards of other heroes are left out)
function B.randomDeck(pool, maxTier, rnd, seedList, limit, cls)
  local byCost = {}
  for _, k in ipairs(pool) do
    local d = B.defs[k]
    if d and (d.tier or 1) <= maxTier and not d.special and B.classOK(d, cls) then
      local c = min(10, d.cost)
      byCost[c] = byCost[c] or {}
      table.insert(byCost[c], k)
    end
  end
  local deck, count = {}, {}
  local function tryAdd(k)
    local d = B.defs[k]
    if not d or not B.classOK(d, cls) then return false end
    if (count[k] or 0) >= min(B.maxCopies(d) - B.sameIn(count, k), limit and limit(k) or 9) then return false end
    count[k] = (count[k] or 0) + 1; deck[#deck + 1] = k
    return true
  end
  if seedList then for _, k in ipairs(seedList) do if #deck < B.DECK then tryAdd(k) end end end
  for c = 1, 10 do
    local want = CURVE[c] or 0
    local list = byCost[c] or {}
    local tries = 0
    while want > 0 and #list > 0 and tries < 80 and #deck < B.DECK do
      tries = tries + 1
      if tryAdd(list[rnd(#list)]) then want = want - 1 end
    end
  end
  local all = {}
  for _, l in pairs(byCost) do for _, k in ipairs(l) do all[#all + 1] = k end end
  local tries = 0
  while #deck < B.DECK and #all > 0 and tries < 400 do tries = tries + 1; tryAdd(all[rnd(#all)]) end
  local guard = 0
  while #deck < B.DECK and guard < 600 do guard = guard + 1; tryAdd(B.BASIC[rnd(#B.BASIC)]) end
  return deck
end
