-- Waypath+ specs: every talent spec of every class, for the main and 2nd spec (Settings, This character) and the 2nd set (Gear, Current Gear).
-- Pick one as your second spec and Waypath+ scores gear for it, collects the
-- best pieces you own into a second set (never sold), lists what to hunt for,
-- and swaps the set on when you change spec (dual spec unlocks at level 40 in
-- WoW Forever; learn it at your class trainer in a capital city).
--
-- Stat priorities follow the newest WoW
-- Forever spec guides (mobalytics.gg verified, October 2026; checked again November 12, 2026 against the November
-- 10-11 hotfixes and newer stat guides, which put Hit first for physical damage dealers). No tips on how to
-- play a spec and no notes on what's new in Forever (the user's call, 2026-12-03), and no talent builds: Waypath+
-- gives no talent advice.
--
-- Fields:
--   key, name, role (shown), kind = "heal" | "tank" | "melee" | "ranged" | "caster"
--   tab      = talent tree (1-3, in the game's order) the spec spends most points in
--   main     = true for the class's leveling spec: it uses the class's own weights
--              and gear guide (Classes/<Class>.lua)
--   weights  = stat values for this spec (same units as the class weights)
--   model    = weapon model (2H, DW, ranged, caster, feral, tank)
--   weapons  = weapon subclasses this spec wants (defaults to the class's)
--   shield   = wants a shield in the off hand
--   stats, source
local _, RG = ...
RG.SPECS = {}
-- wowsims/forever's weights (Classes/SimWeights.lua) go over the hand-made ones: a spec's own, and the levelling
-- spec's into its class's weights. Anything wowsims doesn't value keeps the hand-made number.
RG.HAND_WEIGHTS = {}   -- (the hand-made numbers, so saved weights nobody changed can move to the new ones: Core.lua)
local function simMerge(base, class, key)
  local sw = RG.SIM_WEIGHTS and RG.SIM_WEIGHTS[class] and RG.SIM_WEIGHTS[class][key]
  if not (sw and base) then return base end
  RG.HAND_WEIGHTS[class] = RG.HAND_WEIGHTS[class] or {}
  if not RG.HAND_WEIGHTS[class][key] then local c = {}; for k, v in pairs(base) do c[k] = v end; RG.HAND_WEIGHTS[class][key] = c end
  for k, v in pairs(sw) do base[k] = v end
  return base
end
local function S(class, list)
  RG.SPECS[class] = list
  for _, s in ipairs(list) do
    if s.weights then simMerge(s.weights, class, s.key) end
    if s.main and RG.CLASSES and RG.CLASSES[class] then simMerge(RG.CLASSES[class].weights, class, s.key) end
  end
end

-- Shared stat sets ---------------------------------------------------------
local function healer(extra)
  local w = { HEAL = 1.0, INT = 0.6, MP5 = 2.2, SPI = 0.3, CRIT = 9, STA = 0.1 }
  for k, v in pairs(extra or {}) do w[k] = v end
  return w
end
local function tank(extra)
  local w = { STA = 1.0, ARMOR = 0.05, DEF = 1.5, DODGE = 12, PARRY = 10, BLOCK = 5, BLOCKVAL = 0.3,
    STR = 0.7, AGI = 0.7, AP = 0.3, HIT = 10, CRIT = 4, WEAPON_DPS = 4 }
  for k, v in pairs(extra or {}) do w[k] = v end
  return w
end

-- ---------------------------------------------------------------------------
S("WARRIOR", {
  { key = "arms", name = "Arms", role = "Melee DPS", kind = "melee", tab = 1, main = true, icon = "Interface\\Icons\\Ability_Warrior_SavageBlow",
    stats = "Hit up to 9%, then Strength, crit and Agility, then Stamina",
    source = "https://mobalytics.gg/wow-forever/classes/arms-warrior-guide" },
  { key = "fury", name = "Fury", role = "Melee DPS", kind = "melee", tab = 2, icon = "Interface\\Icons\\Ability_Warrior_InnerRage",
    weights = { STR = 2.0, AGI = 1.0, AP = 1.0, CRIT = 22, HIT = 24, STA = 0.3, SPI = 0.1, WEAPON_DPS = 12, SLOW_BONUS = 2, RANGED_DPS = 0.5 },
    model = "DW", hitCap = 9,
    stats = "Hit up to 9% (two weapons miss a lot), then Strength (about 2 Attack Power each), crit, then Stamina",
    source = "https://mobalytics.gg/wow-forever/classes/fury-warrior-guide" },
  { key = "prot", name = "Protection", role = "Tank", kind = "tank", tab = 3, icon = "Interface\\Icons\\Ability_Warrior_DefensiveStance",
    weights = tank({ STR = 0.8, WEAPON_DPS = 4 }), model = "tank", shield = true, hitCap = 9,
    stats = "Stamina and Armor, then Defense, Dodge, Parry and Block, then Strength for threat",
    source = "https://mobalytics.gg/wow-forever/classes/protection-warrior-guide-kalltorak" },
})

S("PALADIN", {
  { key = "holy", name = "Holy", role = "Healer", kind = "heal", tab = 1, icon = "Interface\\Icons\\Spell_Holy_HolyBolt",
    weights = healer({ INT = 0.7, MP5 = 2.2, CRIT = 13, SPI = 0.25, STA = 0.05 }), model = "caster", shield = true, hitCap = 0,
    weapons = { 4, 7 },
    stats = "Healing Power, Intellect, Mana per 5, then Spirit and crit (crit feeds Illumination)",
    source = "https://mobalytics.gg/wow-forever/classes/holy-paladin-guide" },
  { key = "prot", name = "Protection", role = "Tank", kind = "tank", tab = 2, icon = "Interface\\Icons\\Spell_Holy_DevotionAura",
    weights = tank({ INT = 0.4, SP = 0.3, SP_HOLY = 0.3, STR = 0.7, WEAPON_DPS = 3 }), model = "tank", shield = true, hitCap = 9,
    weapons = { 0, 4, 7 },
    stats = "Stamina first, then Strength and Agility, then Intellect for mana; Spirit is least useful",
    source = "https://mobalytics.gg/wow-forever/classes/protection-paladin-guide" },
  { key = "ret", name = "Retribution", role = "Melee DPS", kind = "melee", tab = 3, main = true, icon = "Interface\\Icons\\Spell_Holy_AuraOfLight",
    stats = "Strength, then Agility (Intellect over Agility once you have Champion of the Light)",
    source = "https://mobalytics.gg/wow-forever/classes/retribution-paladin-guide" },
})

S("HUNTER", {
  { key = "bm", name = "Beast Mastery", role = "Ranged DPS", kind = "ranged", tab = 1, main = true, icon = "Interface\\Icons\\Ability_Hunter_BeastTaming",
    stats = "Agility, then Hit up to 9%, then Strength, then Intellect",
    source = "https://mobalytics.gg/wow-forever/classes/beast-mastery-hunter-guide" },
  { key = "mm", name = "Marksmanship", role = "Ranged DPS", kind = "ranged", tab = 2, icon = "Interface\\Icons\\Ability_Marksmanship",
    weights = { AGI = 2.0, RAP = 1.0, AP = 0.2, CRIT = 22, HIT = 23, STA = 0.2, INT = 0.6, SPI = 0.1, WEAPON_DPS = 0.5, RANGED_DPS = 16 },
    model = "ranged", hitCap = 9,
    stats = "Agility, then Hit up to 9%, then Intellect (mana, and Careful Aim turns it into damage)",
    source = "https://mobalytics.gg/wow-forever/classes/marksmanship-hunter-guide" },
  { key = "sv", name = "Survival", role = "Melee DPS", kind = "melee", tab = 3, icon = "Interface\\Icons\\Ability_Hunter_SwiftStrike",
    weights = { AGI = 2.0, STR = 1.0, AP = 1.0, CRIT = 20, HIT = 21, STA = 0.3, INT = 0.3, WEAPON_DPS = 14, SLOW_BONUS = 3, RANGED_DPS = 3 },
    model = "2H", hitCap = 9,
    stats = "Agility, then Hit up to 9%, then Strength, then Intellect",
    source = "https://mobalytics.gg/wow-forever/classes/survival-hunter-guide" },
})

S("ROGUE", {
  { key = "assassination", name = "Assassination", role = "Melee DPS", kind = "melee", tab = 1, icon = "Interface\\Icons\\Ability_Rogue_Eviscerate",
    weights = { AGI = 2.0, STR = 1.0, AP = 1.0, CRIT = 22, HIT = 20, STA = 0.3, WEAPON_DPS = 12, RANGED_DPS = 0.5 },
    model = "DW", hitCap = 9, weapons = { 15, 2, 3, 16, 18 },
    stats = "Agility, then Strength, then Stamina",
    source = "https://mobalytics.gg/wow-forever/classes/assassination-rogue-guide" },
  { key = "combat", name = "Combat", role = "Melee DPS", kind = "melee", tab = 2, main = true, icon = "Interface\\Icons\\Ability_BackStab",
    stats = "Agility, then Hit up to 9%, then Strength, then Stamina",
    source = "https://mobalytics.gg/wow-forever/classes/combat-rogue-guide" },
  { key = "subtlety", name = "Subtlety", role = "Melee DPS", kind = "melee", tab = 3, icon = "Interface\\Icons\\Ability_Stealth",
    weights = { AGI = 2.0, STR = 1.0, AP = 1.0, CRIT = 22, HIT = 18, STA = 0.4, WEAPON_DPS = 12, RANGED_DPS = 0.5 },
    model = "DW", hitCap = 9, weapons = { 15, 2, 3, 16, 18 },
    stats = "Agility, then Strength, then Stamina",
    source = "https://mobalytics.gg/wow-forever/classes/subtlety-rogue-guide" },
})

S("PRIEST", {
  { key = "disc", name = "Discipline", role = "Healer", kind = "heal", tab = 1, icon = "Interface\\Icons\\Spell_Holy_WordFortitude",
    weights = healer({ INT = 0.8, SPI = 0.5, MP5 = 2.0, CRIT = 8, RANGED_DPS = 2 }), model = "caster", hitCap = 0,
    stats = "Intellect, then Spirit, then Stamina; never Strength or Agility",
    source = "https://mobalytics.gg/wow-forever/classes/discipline-priest-guide" },
  { key = "holy", name = "Holy", role = "Healer", kind = "heal", tab = 2, icon = "Interface\\Icons\\Spell_Holy_Renew",
    weights = healer({ INT = 0.5, SPI = 0.7, MP5 = 2.0, CRIT = 8, RANGED_DPS = 2 }), model = "caster", hitCap = 0,
    stats = "Intellect and Spirit, then Stamina; never Strength or Agility",
    source = "https://mobalytics.gg/wow-forever/classes/holy-priest-guide" },
  { key = "shadow", name = "Shadow", role = "Ranged DPS", kind = "caster", tab = 3, main = true, icon = "Interface\\Icons\\Spell_Shadow_ShadowWordPain",
    stats = "Shadow damage and spell hit, then Intellect and Spirit, then Stamina",
    source = "https://mobalytics.gg/wow-forever/classes/shadow-priest-guide" },
})

S("SHAMAN", {
  { key = "ele", name = "Elemental", role = "Ranged DPS", kind = "caster", tab = 1, icon = "Interface\\Icons\\Spell_Nature_Lightning",
    weights = { SP = 1.0, SP_NATURE = 1.0, SP_FIRE = 0.3, INT = 0.6, STA = 0.4, SPI = 0.1, CRIT = 9, HIT = 9, MP5 = 1.5 },
    model = "caster", shield = true, hitCap = 16, weapons = { 4, 10, 13, 15 },
    stats = "Intellect, then Stamina; Spirit matters less",
    source = "https://mobalytics.gg/wow-forever/classes/elemental-shaman-guide" },
  { key = "enh", name = "Enhancement", role = "Melee DPS", kind = "melee", tab = 2, main = true, icon = "Interface\\Icons\\Spell_Nature_LightningShield",
    stats = "Strength first (since the November 10 hotfix), then Agility, then Intellect (Mental Dexterity turns 33/66/100% of it into Attack Power), then Stamina and Spirit",
    source = "https://mobalytics.gg/wow-forever/classes/enhancement-shaman-guide" },
  { key = "resto", name = "Restoration", role = "Healer", kind = "heal", tab = 3, icon = "Interface\\Icons\\Spell_Nature_MagicImmunity",
    weights = healer({ INT = 0.7, MP5 = 2.4, SPI = 0.15, CRIT = 9, STA = 0.2 }), model = "caster", shield = true, hitCap = 0, weapons = { 4, 10, 13, 15 },
    stats = "Intellect and Stamina; Spirit is useful but matters less",
    source = "https://mobalytics.gg/wow-forever/classes/restoration-shaman-guide" },
})

S("MAGE", {
  { key = "arcane", name = "Arcane", role = "Ranged DPS", kind = "caster", tab = 1, icon = "Interface\\Icons\\Spell_Holy_MagicalSentry",
    weights = { SP = 1.0, SP_ARCANE = 1.0, INT = 0.8, SPI = 0.4, STA = 0.2, CRIT = 8, HIT = 9, MP5 = 1.5, RANGED_DPS = 3 },
    model = "caster", hitCap = 16,
    stats = "Intellect, then Spirit, then Stamina",
    source = "https://mobalytics.gg/wow-forever/classes/arcane-mage-guide" },
  { key = "fire", name = "Fire", role = "Ranged DPS", kind = "caster", tab = 2, icon = "Interface\\Icons\\Spell_Fire_FireBolt02",
    weights = { SP = 1.0, SP_FIRE = 1.0, INT = 0.5, SPI = 0.2, STA = 0.2, CRIT = 11, HIT = 9, MP5 = 1.2, RANGED_DPS = 3 },
    model = "caster", hitCap = 16,
    stats = "Intellect, then Spirit, then Stamina; crit matters more for Fire",
    source = "https://mobalytics.gg/wow-forever/classes/fire-mage-guide" },
  { key = "frost", name = "Frost", role = "Ranged DPS", kind = "caster", tab = 3, main = true, icon = "Interface\\Icons\\Spell_Frost_FrostBolt02",
    stats = "Intellect, then Spirit, then Stamina",
    source = "https://mobalytics.gg/wow-forever/classes/frost-mage-guide" },
})

S("WARLOCK", {
  { key = "aff", name = "Affliction", role = "Ranged DPS", kind = "caster", tab = 1, main = true, icon = "Interface\\Icons\\Spell_Shadow_DeathCoil",
    stats = "Spell Power, Hit, Crit, then Intellect, Spirit and Stamina",
    source = "https://mobalytics.gg/wow-forever/classes/affliction-warlock-guide" },
  { key = "demo", name = "Demonology", role = "Ranged DPS", kind = "caster", tab = 2, icon = "Interface\\Icons\\Spell_Shadow_Metamorphosis",
    weights = { SP = 1.0, SP_SHADOW = 1.0, SP_FIRE = 0.3, STA = 0.7, INT = 0.5, SPI = 0.6, CRIT = 4, HIT = 8, MP5 = 1.0, RANGED_DPS = 4 },
    model = "caster", hitCap = 16,
    stats = "Spell Power, Hit, Intellect, Crit, then Spirit (it boosts Life Tap) and Stamina",
    source = "https://mobalytics.gg/wow-forever/classes/demonology-warlock-guide" },
  { key = "destro", name = "Destruction", role = "Ranged DPS", kind = "caster", tab = 3, icon = "Interface\\Icons\\Spell_Shadow_RainOfFire",
    weights = { SP = 1.0, SP_SHADOW = 0.8, SP_FIRE = 0.8, STA = 0.4, INT = 0.4, SPI = 0.3, CRIT = 10, HIT = 9, MP5 = 1.0, RANGED_DPS = 4 },
    model = "caster", hitCap = 16,
    stats = "Spell Power, Hit, Crit (Ruin makes crits hit much harder), then Intellect, Spirit and Stamina",
    source = "https://mobalytics.gg/wow-forever/classes/destruction-warlock-guide" },
})

S("DRUID", {
  { key = "balance", name = "Balance", role = "Ranged DPS", kind = "caster", tab = 1, icon = "Interface\\Icons\\Spell_Nature_StarFall",
    weights = { SP = 1.0, SP_NATURE = 0.6, SP_ARCANE = 0.6, INT = 0.6, SPI = 0.3, STA = 0.2, CRIT = 9, HIT = 9, MP5 = 1.5 },
    model = "caster", hitCap = 16,
    stats = "Intellect, then Spirit, then Stamina; never Strength or Agility",
    source = "https://mobalytics.gg/wow-forever/classes/balance-druid-guide" },
  { key = "feral", name = "Feral (Cat)", role = "Melee DPS", kind = "melee", tab = 2, main = true, icon = "Interface\\Icons\\Ability_Druid_CatForm",
    stats = "Hit up to 9%, then Strength, then Agility and Stamina, then Intellect",
    source = "https://mobalytics.gg/wow-forever/classes/feral-druid-guide" },
  { key = "bear", name = "Feral (Bear)", role = "Tank", kind = "tank", tab = 2, icon = "Interface\\Icons\\Ability_Racial_BearForm",
    weights = { STA = 1.2, AGI = 1.0, STR = 0.8, ARMOR = 0.06, DEF = 1.5, DODGE = 12, HIT = 8, CRIT = 4, AP = 0.3, INT = 0.1, WEAPON_DPS = 4 },
    model = "feral", hitCap = 9,
    stats = "Stamina and Armor, then Agility (dodge and armor) and Strength; weapon damage counts in Forever forms",
    source = "https://mobalytics.gg/wow-forever/classes/feral-druid-guide" },
  { key = "resto", name = "Restoration", role = "Healer", kind = "heal", tab = 3, icon = "Interface\\Icons\\Spell_Nature_HealingTouch",
    weights = healer({ INT = 0.5, SPI = 0.6, MP5 = 2.0, CRIT = 6 }), model = "caster", hitCap = 0,
    stats = "Intellect, then Spirit (Reflection keeps mana coming back while you cast), then Stamina",
    source = "https://mobalytics.gg/wow-forever/classes/restoration-druid-guide" },
})

-- Index: RG.SPEC_BY[class][key]; each spec knows its class token.
RG.SPEC_BY = {}
for class, list in pairs(RG.SPECS) do
  RG.SPEC_BY[class] = {}
  for _, s in ipairs(list) do s.class = class; RG.SPEC_BY[class][s.key] = s end
end
RG.SPECS_UPDATED = "2026-11-16"
