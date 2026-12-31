-- Waypath+ cards: signature abilities. The icons (every Legendary, the dungeons' Mythics, famous bosses, the capitals and
-- the zones) play the way they are remembered, instead of a rule worked out from their name. Hand-made: edit here.
--   Read by Battle.lua (B.derive), which loads after this file and passes in the helpers its own class cards use.
--   Keyed by card key (a card's name; "Mythic: <dungeon>" for a dungeon's Mythic). tools/balance sees them like any card.
--   M(cost, attack, health, tribe, keywords, extra)  S(cost, effects, target, extra)  W(cost, attack, uses, extra)
--   extra: bc Battlecry, dr Deathrattle, eot end of your turn, trig whenever..., sp Spell Damage, combo, tgt who a
--   Battlecry may pick, fl standing rules (noatk, cleave, vs, bc2, dr2, cheap), and for weapons kw, vs, hit, dr, trig.
local _, RG = ...

function RG.ARCADE_SIGNATURES(h)
  local dmg, heal, buff, kw, draw, armor, summon, freeze, T, IF, txt = h.dmg, h.heal, h.buff, h.kw, h.draw, h.armor, h.summon, h.freeze, h.T, h.IF, h.txt
  local function K(s) if not s or s == "" then return nil end local t = {}; for k in s:gmatch("%a+") do t[k] = true end return t end
  local function M(c, a, hp, tribe, k, e) return { "m", c, a, hp, tribe, K(k), e } end
  local function S(c, ops, tgt, e) return { "s", c, ops, tgt, e } end
  local function W(c, a, d, e) return { "w", c, a, d, e } end
  local function tk(name, a, hp, icon, tribe, k, e) local t = T(name, a, hp, icon, tribe, K(k)); for x, v in pairs(e or {}) do t[x] = v end return t end
  local function wp(name, a, d, e) local o = { op = "weapon", name = name, a = a, d = d }; for x, v in pairs(e or {}) do o[x] = v end return o end
  local function op(n, at, e) local o = { op = n, at = at }; for x, v in pairs(e or {}) do o[x] = v end return o end
  local function give(k) return { op = "give", key = k, n = 1 } end
  local function disc(p) return { op = "discover", pool = p } end
  local function less(n) return { op = "discount", n = n } end
  local function tutor(p) return { op = "tutor", pool = p } end
  local function split(n) return { op = "split", n = n } end
  local function revive(n) return { op = "revive", n = n } end
  local function tax(n) return { op = "tax", n = n } end
  local function flt(o, f) o.flt = f; return o end
  local function tbuff(a, hp, tribe) return { op = "buff", a = a, h = hp, at = "ftribe", tribe = tribe } end
  local function per(what, ops, text, e) local o = { op = "per", what = what, ops = ops, text = text }; for x, v in pairs(e or {}) do o[x] = v end return o end
  local web, steal = op("root", "t"), op("steal", "t")
  local kill, silence = op("destroy", "t"), op("silence", "t")
  local function on(ev, ops, e) local t = { ev = ev, ops = ops }; for x, v in pairs(e or {}) do t[x] = v end return t end
  local fullHeal = txt(heal(30, "fface"), "Restore your hero to full Health")
  local X = {}

  -- what they bring with them
  local WHELP = tk("Whelp", 1, 1, "INV_Misc_Head_Dragon_01", "dragonkin")
  local SKEL = tk("Skeleton", 1, 1, "Spell_Shadow_AnimateDead", "undead")
  local TREANT = tk("Treant", 2, 2, "Ability_Druid_ForceofNature", "elemental")
  local IMP = tk("Imp", 1, 1, "Spell_Shadow_SummonImp", "demon")
  local RAG = tk("Ragnaros", 8, 8, "Spell_Fire_Volcano", "elemental", nil, { fl = { noatk = true }, eot = { dmg(8, "rand") } })

  -- ------------------------------------------------------------------ heroes and leaders
  X["Cairne Bloodhoof"] = M(6, 4, 5, "humanoid", "", { dr = { summon(1, tk("Baine Bloodhoof", 4, 5, "Ability_Warrior_WarCry", "humanoid")) } })
  X["Thrall"] = M(8, 6, 6, "humanoid", "", { bc = { summon(2, tk("Spirit Wolf", 2, 3, "Spell_Shaman_FeralSpirit", "beast", "taunt")), wp("Doomhammer", 2, 4, { kw = { windfury = true } }) } })
  X["Vol'jin"] = M(5, 5, 2, "humanoid", "", { bc = { op("swaphp", "t") }, tgt = "min" })
  X["Lady Sylvanas Windrunner"] = M(7, 5, 5, "undead", "", { dr = { op("steal", "randmin") } })
  X["The Banshee Queen"] = M(9, 6, 7, "undead", "", { trig = on("edeath", { summon(1, tk("Banshee", 2, 2, "Spell_Shadow_Possession", "undead")) }) })
  X["Varimathras"] = M(7, 6, 7, "demon", "", { trig = on("death", { dmg(3, "eface") }) })
  X["Highlord Bolvar Fordragon"] = M(8, 5, 8, "humanoid", "taunt shield", { trig = on("death", { buff(1, 1, "self") }) })
  X["King Magni Bronzebeard"] = M(8, 5, 7, "humanoid", "taunt", { bc = { wp("Ashbringer's Twin", 3, 3), armor(5) } })
  X["High Tinker Mekkatorque"] = M(7, 4, 5, "humanoid", "", { bc = { summon(2, tk("Battle Mech", 2, 3, "INV_Misc_Gear_01", "mechanical", "shield")) } })
  X["Archbishop Benedictus"] = M(9, 6, 8, "humanoid", "", { bc = { fullHeal } })
  X["Lady Jaina Proudmoore"] = M(8, 4, 7, "humanoid", "", { trig = on("spell", { summon(1, tk("Water Elemental", 3, 3, "Spell_Frost_SummonWaterElemental", "elemental")) }) })
  X["Tyrande Whisperwind"] = M(8, 5, 7, "humanoid", "", { bc = { heal(5, "fall"), draw(2) } })
  X["Tyrande"] = M(8, 6, 6, "humanoid", "stealth", { eot = { dmg(3, "rand") } })
  X["Fandral Staghelm"] = M(8, 6, 7, "humanoid", "", { fl = { bc2 = true } })
  X["Arch Druid Fandral Staghelm"] = M(7, 4, 7, "humanoid", "", { trig = on("spell", { summon(1, TREANT) }) })
  X["Malfurion Stormrage"] = M(7, 5, 7, "humanoid", "", { bc = { summon(2, tk("Treant", 2, 2, "Ability_Druid_ForceofNature", "elemental", "taunt")), armor(5) } })
  X["Rhonin"] = M(8, 6, 7, "humanoid", "", { sp = 1, dr = { draw(3) } })
  X["Medivh"] = M(8, 6, 6, "humanoid", "", { bc = { wp("Atiesh", 1, 3, { trig = on("spell", { summon(1, tk("Arcane Guardian", 3, 3, "Spell_Arcane_ArcanePower", "elemental")) }) }), txt({ op = "nop" }, "While you wield it, each spell you cast summons a 3/3 Arcane Guardian") } })
  X["Dreadlord Malganis"] = M(8, 6, 7, "demon", "lifesteal", { trig = on("summon", { buff(2, 2, "it") }, { tribe = "demon" }) })

  -- ------------------------------------------------------------------ Molten Core
  X["Ragnaros"] = M(8, 8, 8, "elemental", "", { fl = { noatk = true }, eot = { dmg(8, "rand") } })
  X["Majordomo Executus"] = M(10, 4, 6, "humanoid", "", { dr = { txt(summon(1, RAG), "Summon Ragnaros, an 8/8 that can't attack but deals 8 damage to a random enemy each turn") } })
  X["Baron Geddon"] = M(7, 7, 5, "elemental", "", { eot = { dmg(2, "allo") } })
  X["Garr"] = M(8, 5, 7, "elemental", "", { bc = { txt(summon(4, tk("Firesworn", 1, 1, "Spell_Fire_Fire", "elemental", "taunt", { dr = { dmg(1, "rand") } })), "Summon four 1/1 Firesworn with Taunt that deal 1 damage to a random enemy when they die") } })
  X["Gehennas"] = M(7, 5, 6, "humanoid", "", { sp = 1, eot = { dmg(2, "randmin") } })
  X["Golemagg the Incinerator"] = M(10, 7, 9, "giant", "", { bc = { summon(2, tk("Core Rager", 3, 3, "Ability_Hunter_Pet_Wolf", "beast")) } })
  X["Lucifron"] = M(8, 6, 7, "humanoid", "", { bc = { tax(3), dmg(1, "emin") } })
  X["Magmadar"] = M(8, 7, 6, "beast", "rush", { trig = on("hurt", { buff(2, 0, "self") }) })
  X["Shazzrah"] = M(8, 5, 6, "humanoid", "", { sp = 1, trig = on("espell", { dmg(3, "eface") }) })
  X["Sulfuron Harbinger"] = M(8, 5, 6, "humanoid", "", { bc = { summon(2, tk("Flamewaker Priest", 2, 3, "Spell_Holy_FlashHeal", "humanoid", "taunt")), heal(4, "fface") } })

  -- ------------------------------------------------------------------ Blackwing Lair and Onyxia
  X["Onyxia"] = M(9, 8, 8, "dragonkin", "", { bc = { txt(summon(6, WHELP), "Fill your side of the board with 1/1 Whelps") } })
  X["Lady Onyxia"] = M(10, 4, 6, "dragonkin", "", { bc = { op("steal", "randmin") }, dr = { summon(1, tk("Onyxia", 6, 6, "INV_Misc_Head_Dragon_Black", "dragonkin")) } })
  X["Nefarian"] = M(9, 8, 8, "dragonkin", "", { bc = { disc("class"), summon(2, tk("Bone Construct", 2, 1, "Spell_Shadow_AnimateDead", "undead")) } })
  X["Lord Victor Nefarius"] = M(9, 4, 6, "dragonkin", "", { dr = { summon(1, tk("Nefarian", 8, 8, "INV_Misc_Head_Dragon_Black", "dragonkin")) } })
  X["Vaelastrasz the Corrupt"] = M(7, 7, 7, "dragonkin", "", { bc = { draw(3) }, dr = { dmg(6, "fface") } })
  X["Razorgore the Untamed"] = M(9, 6, 9, "dragonkin", "", { eot = { summon(1, tk("Hatchling", 2, 2, "INV_Egg_03", "dragonkin")) } })
  X["Broodlord Lashlayer"] = M(8, 6, 8, "dragonkin", "", { fl = { cleave = true }, bc = { txt(op("bounce", "t"), "Return an enemy minion to its owner's hand") }, tgt = "emin" })
  X["Firemaw"] = M(8, 6, 7, "dragonkin", "", { trig = on("attack", { dmg(2, "emin") }) })
  X["Ebonroc"] = M(8, 6, 7, "dragonkin", "lifesteal", { bc = { dmg(3) }, tgt = "emin" })
  X["Flamegor"] = M(7, 5, 6, "dragonkin", "rush windfury", { trig = on("hurt", { buff(1, 0, "self") }) })
  X["Chromaggus"] = M(9, 6, 9, "dragonkin", "", { eot = { txt({ op = "oneof", list = { { dmg(2, "emin") }, { freeze("emin") }, { dmg(4, "eface") }, { armor(5) } } }, "Breathe on your foes: 2 damage to all enemy minions, Freeze them all, 4 damage to the enemy hero, or 5 Armor") } })

  -- ------------------------------------------------------------------ Zul'Gurub
  X["Hakkar"] = M(9, 7, 8, "creature", "lifesteal", { bc = { dmg(5, "eface"), heal(5, "fface") } })
  X["Bloodlord Mandokir"] = M(7, 6, 6, "humanoid", "rush", { trig = on("kill", { buff(2, 2, "self") }) })
  X["Ohgan"] = M(5, 5, 4, "beast", "rush", { dr = { tutor("beast") } })
  X["Jin'do the Hexxer"] = M(8, 4, 6, "humanoid", "", { bc = { txt(op("steal", "t"), "Take control of an enemy minion with 3 or less Attack") }, tgt = "esmall" })
  X["High Priest Thekal"] = M(8, 5, 6, "humanoid", "", { dr = { summon(1, tk("Tiger Thekal", 6, 5, "Ability_Mount_JungleTiger", "beast", "rush")) } })
  X["High Priest Venoxis"] = M(7, 5, 7, "humanoid", "rush poison")
  X["High Priestess Arlokk"] = M(8, 6, 6, "humanoid", "stealth", { bc = { summon(2, tk("Zulian Prowler", 2, 2, "Ability_Mount_BlackPanther", "beast", "stealth")) } })
  X["High Priestess Jeklik"] = M(8, 6, 6, "humanoid", "", { bc = { txt(op("silence", "emin"), "Silence all enemy minions") } })
  X["High Priestess Mar'li"] = M(8, 5, 7, "humanoid", "", { eot = { summon(1, tk("Spawn of Mar'li", 1, 1, "Ability_Hunter_Pet_Spider", "beast", "poison")) } })
  X["Gahz'ranka"] = M(9, 7, 8, "beast", "", { bc = { flt(op("bounce", "emin"), { maxatk = 3 }) } })
  X["Gri'lek"] = M(7, 6, 7, "undead", "", { bc = { web }, tgt = "emin" })
  X["Hazza'rah"] = M(8, 5, 7, "undead", "", { bc = { summon(2, tk("Nightmare Illusion", 3, 2, "Spell_Shadow_Charm", "undead", "stealth")) } })
  X["Renataki"] = M(8, 6, 5, "undead", "stealth", { bc = { split(5) } })
  X["Wushoolay"] = M(8, 5, 7, "undead", "", { eot = { dmg(1, "emin") } })

  -- ------------------------------------------------------------------ Ahn'Qiraj
  X["C'Thun"] = M(10, 10, 10, "creature", "", { bc = { split(10) } })
  X["Eye of C'Thun"] = M(7, 0, 8, "creature", "", { eot = { dmg(5, "rand") } })
  X["The Master's Eye"] = M(9, 5, 9, "creature", "", { bc = { op("steal", "randmin") } })
  X["The Prophet Skeram"] = M(9, 5, 5, "creature", "", { bc = { summon(2, tk("Image of Skeram", 5, 1, "Spell_Shadow_MindSteal", "creature")) } })
  X["Battleguard Sartura"] = M(7, 5, 6, "creature", "rush", { fl = { cleave = true } })
  X["Fankriss the Unyielding"] = M(9, 6, 7, "beast", "", { bc = { summon(2, tk("Spawn of Fankriss", 3, 3, "Ability_Hunter_Pet_Worm", "beast")) } })
  X["Viscidus"] = M(8, 5, 8, "elemental", "", { dr = { summon(4, tk("Glob of Viscidus", 1, 2, "Ability_Creature_Disease_02", "elemental")) } })
  X["Princess Huhuran"] = M(7, 6, 6, "beast", "rush poison")
  X["Emperor Vek'lor"] = M(10, 5, 7, "humanoid", "", { sp = 2, bc = { summon(1, tk("Vek'nilash", 4, 7, "INV_Sword_48", "humanoid", "taunt")) } })
  X["Emperor Vek'nilash"] = M(8, 5, 7, "humanoid", "taunt", { bc = { txt(summon(1, tk("Vek'lor", 3, 4, "Spell_Shadow_ShadowBolt", "humanoid", "", { eot = { dmg(1, "rand") } })), "Summon a 3/4 Vek'lor that deals 1 damage to a random enemy each turn") } })
  X["Ouro"] = M(10, 8, 9, "beast", "", { fl = { cleave = true }, eot = { kw("stealth", "self") } })
  X["Lord Kri"] = M(7, 6, 6, "beast", "", { dr = { dmg(3, "min") } })
  X["Vem"] = M(8, 6, 7, "beast", "rush", { trig = on("death", { buff(2, 2, "self") }) })
  X["Princess Yauj"] = M(8, 5, 7, "beast", "", { eot = { heal(3, "fall") }, dr = { summon(2, tk("Yauj Brood", 1, 1, "Ability_Hunter_Pet_Worm", "beast")) } })
  X["Ossirian the Unscarred"] = M(10, 8, 9, "creature", "", { trig = on("espell", { buff(2, 2, "self") }) })
  X["Kurinnaxx"] = M(8, 6, 8, "beast", "", { trig = on("attack", { txt(op("root", "it"), "whatever it hit can't attack until silenced") }) })
  X["General Rajaxx"] = M(9, 6, 8, "creature", "", { trig = on("start", { summon(1, tk("Qiraji Warrior", 3, 3, "INV_Misc_AhnQirajTrinket_01", "creature")) }) })
  X["Moam"] = M(8, 3, 5, "creature", "taunt", { bc = { per("ehand", { buff(1, 1, "self") }, "Gain +1/+1 for each card in your opponent's hand") } })
  X["Buru the Gorger"] = M(8, 4, 12, "beast", "", { trig = on("hurt", { buff(2, 0, "self") }) })
  X["Ayamiss the Hunter"] = M(9, 6, 7, "beast", "", { bc = { summon(3, tk("Hive'Zara Wasp", 2, 1, "Ability_Hunter_Pet_Bat", "beast", "rush")) } })
  X["Qiraji Lieutenant General"] = M(8, 5, 7, "creature", "", { bc = { summon(2, tk("Qiraji Soldier", 3, 2, "INV_Misc_AhnQirajTrinket_02", "creature", "rush")) } })
  X["Lieutenant General Nokhor"] = M(9, 6, 8, "creature", "", { bc = { buff(2, 2, "fother") } })
  X["Emissary Roman'khan"] = M(9, 6, 8, "creature", "", { bc = { flt(op("destroy", "emin"), { maxatk = 2 }) } })
  X["Colossus of Ashi"] = M(8, 5, 9, "giant", "taunt", { eot = { dmg(2, "eface") } })
  X["Colossus of Regal"] = M(10, 8, 9, "giant", "", { trig = on("attack", { split(4) }) })
  X["Colossus of Zora"] = M(9, 6, 9, "giant", "taunt", { trig = on("hurt", { dmg(1, "emin") }) })
  X["Arygos"] = M(9, 6, 8, "dragonkin", "", { sp = 2, bc = { draw(2) } })
  X["Caelestrasz"] = M(9, 7, 7, "dragonkin", "", { bc = { dmg(3, "emin") } })
  X["Merithra of the Dream"] = M(9, 6, 7, "dragonkin", "", { bc = { revive(2) } })
  X["Anachronos"] = M(8, 6, 6, "dragonkin", "", { bc = { txt(op("bounce", "mother"), "Return all other minions to their owners' hands") } })
  X["Anachronos the Ancient"] = M(8, 5, 8, "dragonkin", "", { trig = on("start", { less(3) }) })
  X["Massive Infernal"] = M(8, 7, 7, "demon", "taunt", { bc = { dmg(2, "mother") } })

  -- ------------------------------------------------------------------ Naxxramas
  X["Kel'Thuzad"] = M(9, 6, 7, "undead", "", { eot = { revive(1) } })
  X["Maexxna"] = M(7, 3, 8, "beast", "poison", { bc = { web }, tgt = "emin" })
  X["Anub'Rekhan"] = M(8, 5, 7, "undead", "", { bc = { summon(2, tk("Crypt Guard", 2, 3, "Ability_Hunter_Pet_Spider", "undead", "taunt")) } })
  X["Grand Widow Faerlina"] = M(8, 5, 8, "humanoid", "", { trig = on("hurt", { dmg(2, "emin") }) })
  X["Noth the Plaguebringer"] = M(8, 5, 7, "undead", "", { trig = on("start", { summon(2, SKEL) }) })
  X["Heigan the Unclean"] = M(7, 5, 7, "undead", "", { eot = { dmg(3, "randmin") } })
  X["Loatheb"] = M(5, 5, 5, "undead", "", { bc = { tax(5) } })
  X["Instructor Razuvious"] = M(8, 6, 6, "undead", "", { bc = { summon(2, tk("Understudy", 2, 4, "Ability_Warrior_ShieldWall", "undead", "taunt")) } })
  X["Gothik the Harvester"] = M(8, 5, 7, "undead", "", { trig = on("death", { summon(1, tk("Spectral Trainee", 2, 2, "Spell_Shadow_RaiseDead", "undead")) }, { real = true }) })
  X["Patchwerk"] = M(8, 5, 9, "undead", "", { eot = { dmg(4, "big") } })
  X["Grobbulus"] = M(8, 5, 8, "undead", "", { trig = on("hurt", { summon(1, tk("Fallout Slime", 2, 2, "Ability_Creature_Poison_02", "elemental", "poison")) }) })
  X["Gluth"] = M(7, 5, 7, "undead", "", { trig = on("death", { buff(1, 1, "self"), heal(2, "fface") }) })
  X["Feugen"] = M(5, 4, 6, "undead", "", { dr = { IF({ k = "died", key = "Stalagg" }, { summon(1, tk("Thaddius", 11, 11, "Spell_Nature_Lightning", "undead")) }) } })
  X["Stalagg"] = M(5, 6, 4, "undead", "", { dr = { IF({ k = "died", key = "Feugen" }, { summon(1, tk("Thaddius", 11, 11, "Spell_Nature_Lightning", "undead")) }) } })
  X["Thaddius"] = M(10, 10, 10, "undead", "", { eot = { txt({ op = "oneof", list = { { buff(1, 1, "fother") }, { dmg(2, "emin") } } }, "Shift polarity: your other minions get +1/+1, or enemy minions take 2 damage") } })
  X["Sapphiron"] = M(9, 6, 8, "undead", "", { bc = { dmg(2, "emin"), freeze("emin") } })
  X["Highlord Mograine"] = M(7, 5, 5, "undead", "", { fl = { cleave = true }, dr = { give("Spirit of Mograine") } })
  X["Thane Korth'azz"] = M(8, 5, 5, "undead", "", { bc = { dmg(4) }, tgt = "any", dr = { give("Spirit of Korth'azz") } })
  X["Lady Blaumeux"] = M(7, 4, 6, "undead", "", { eot = { dmg(2, "eface") }, dr = { give("Spirit of Blaumeux") } })
  X["Sir Zeliek"] = M(8, 4, 6, "undead", "shield", { bc = { split(4) }, dr = { give("Spirit of Zeliek") } })
  X["Spirit of Mograine"] = M(5, 5, 4, "undead", "rush")
  X["Spirit of Korth'azz"] = M(5, 4, 4, "undead", "", { bc = { dmg(2) }, tgt = "any" })
  X["Spirit of Blaumeux"] = M(5, 4, 4, "undead", "stealth", { bc = { dmg(2, "eface") } })
  X["Spirit of Zeliek"] = M(5, 3, 4, "undead", "shield", { bc = { heal(4, "fface") } })
  X["Atiesh"] = M(8, 6, 7, "demon", "", { dr = { wp("Atiesh", 4, 3) } })

  -- ------------------------------------------------------------------ world bosses, Silithus, the Dream
  X["Azuregos"] = M(7, 5, 6, "dragonkin", "", { bc = { dmg(1, "emin"), freeze("emin") } })
  X["Spirit of Azuregos"] = M(7, 5, 7, "dragonkin", "", { dr = { freeze("emin"), draw(1) } })
  X["Lord Kazzak"] = M(9, 7, 7, "demon", "", { bc = { dmg(3, "allo") }, trig = on("edeath", { heal(2, "fface") }) })
  X["Ysondre"] = M(8, 5, 7, "dragonkin", "", { eot = { summon(1, tk("Demented Druid", 2, 2, "Ability_Druid_ForceofNature", "humanoid")) } })
  X["Lethon"] = M(8, 6, 7, "dragonkin", "", { bc = { per("eboard", { summon(1, tk("Spirit Shade", 1, 1, "Spell_Shadow_GatherShadows", "undead")) }, "Draw out a 1/1 Spirit Shade for each enemy minion") } })
  X["Emeriss"] = M(8, 5, 8, "dragonkin", "", { trig = on("edeath", { dmg(1, "emin") }) })
  X["Taerar"] = M(9, 6, 6, "dragonkin", "", { dr = { summon(3, tk("Shade of Taerar", 3, 2, "INV_Misc_Head_Dragon_Green", "dragonkin")) } })
  X["Shade of Taerar"] = M(6, 5, 4, "dragonkin", "rush", { dr = { dmg(1, "emin") } })
  X["Eranikus the Redeemed"] = M(9, 6, 8, "dragonkin", "taunt", { bc = { heal(6, "fall") } })
  X["Eranikus, Tyrant of the Dream"] = M(8, 6, 7, "dragonkin", "", { bc = { txt(op("root", "emin"), "Put all enemy minions to sleep: they can't attack until silenced") } }); X["Eranikus, Tyrant of the Dream"][2] = 10
  X["Dream Fog"] = M(6, 1, 7, "elemental", "stealth", { eot = { freeze("randmin") } })
  X["Teremus the Devourer"] = M(8, 6, 7, "dragonkin", "rush", { trig = on("kill", { buff(2, 2, "self") }) })
  X["Prince Thunderaan"] = M(8, 6, 6, "elemental", "windfury", { dr = { wp("Thunderfury", 4, 3) } })
  X["The Windreaver"] = M(7, 5, 6, "elemental", "windfury", { bc = { op("bounce", "t") }, tgt = "min" }); X["The Windreaver"][7].bc[1].text = "Return a minion to its owner's hand"
  X["Baron Kazum"] = M(8, 5, 9, "giant", "taunt", { trig = on("hurt", { armor(3) }) })
  X["Prince Skaldrenox"] = M(8, 6, 7, "elemental", "", { eot = { dmg(2, "eface"), dmg(2, "randmin") } })
  X["High Marshal Whirlaxis"] = M(6, 5, 5, "elemental", "rush windfury")
  X["Lord Skwol"] = M(9, 6, 8, "elemental", "", { bc = { freeze("emin"), heal(3, "fall") } })
  X["Duke Landressar"] = M(7, 5, 6, "elemental", "rush", { trig = on("attack", { freeze("it") }) })
  X["Twilight Corrupter"] = M(8, 6, 7, "demon", "", { trig = on("edeath", { buff(2, 2, "self") }) })
  X["Omen"] = M(9, 7, 7, "demon", "", { fl = { cleave = true }, bc = { dmg(2, "emin") } })
  X["Maws"] = M(7, 6, 6, "beast", "rush", { trig = on("kill", { draw(1) }) })
  X["Nessy"] = M(8, 5, 10, "beast", "stealth", { eot = { kw("stealth", "self") } })
  X["Avalanchion"] = M(8, 5, 8, "elemental", "taunt", { dr = { summon(3, tk("Rockslide", 2, 2, "Spell_Nature_Earthquake", "elemental")) } })
  X["Baron Charr"] = M(7, 5, 5, "elemental", "", { bc = { dmg(1, "emin") }, dr = { dmg(2, "emin") } })
  X["Princess Tempestria"] = M(7, 5, 6, "elemental", "", { bc = { freeze("t") }, tgt = "enemy", trig = on("attack", { freeze("it") }) })
  X["Ivus the Forest Lord"] = M(9, 6, 8, "elemental", "taunt", { bc = { op("root", "randmin"), heal(4, "fall") } })
  X["Lokholar the Ice Lord"] = M(8, 6, 7, "elemental", "", { eot = { freeze("randmin"), dmg(1, "eface") } })

  -- ------------------------------------------------------------------ Blackrock Spire
  X["Warchief Rend Blackhand"] = M(8, 7, 5, "humanoid", "", { bc = { IF({ k = "hold", tribe = "dragonkin" }, { kill }) }, tgt = "emin" })
  X["Christmas Warchief Rend Blackhand"] = M(8, 6, 6, "humanoid", "", { bc = { disc("legendary"), less(2) } })
  X["General Drakkisath"] = M(8, 6, 7, "dragonkin", "", { bc = { dmg(3), op("root", "it") }, tgt = "emin" })
  X["The Beast"] = M(8, 7, 6, "beast", "rush", { trig = on("attack", { dmg(3, "eface") }) })
  X["Lord Valthalak"] = M(8, 5, 6, "undead", "", { bc = { summon(2, tk("Spectral Assassin", 3, 2, "Ability_Stealth", "undead", "stealth")) } })
  X["Pyroguard Emberseer"] = M(8, 5, 7, "elemental", "", { eot = { buff(2, 2, "self") } })

  -- ------------------------------------------------------------------ Legendary rares and the Barrow Deeps, Hyjal
  X["Emogg the Crusher"] = M(8, 6, 8, "humanoid", "taunt", { bc = { op("disarm", "none") } })
  X["Sister Hatelash"] = M(7, 5, 5, "humanoid", "windfury", { dr = { buff(1, 1, "fmin") } })
  X["Scaldaron"] = M(8, 6, 7, "elemental", "", { trig = on("hurt", { dmg(2, "eall") }) })
  X["Khonsu"] = M(8, 5, 6, "creature", "", { bc = { draw(2), less(3) } })
  X["Sentinel Amarassan"] = M(7, 5, 6, "humanoid", "stealth", { trig = on("attack", { dmg(3, "eface") }) })
  X["Sorrow Wing"] = M(6, 4, 5, "beast", "rush", { bc = { silence }, tgt = "min" })
  X["Foreman Rigger"] = M(7, 4, 6, "humanoid", "", { bc = { summon(3, tk("Miner", 1, 1, "INV_Pick_02", "humanoid")) }, trig = on("summon", { armor(1) }) })
  X["Taskmaster Whipfang"] = M(7, 5, 7, "humanoid", "", { eot = { buff(2, 0, "fother") } })
  X["Aean Swiftriver"] = M(8, 6, 5, "humanoid", "rush", { bc = { dmg(3) }, tgt = "any" })
  X["Thora Feathermoon"] = M(7, 5, 6, "humanoid", "", { bc = { txt(buff(2, 0, "fother"), "Give your other minions +2 Attack and Rush"), h.hide(kw("rush", "fother")) } })
  X["Hannah Bladeleaf"] = M(7, 5, 6, "humanoid", "", { combo = { dmg(6) }, tgt = "any" })
  X["Marcus Bel"] = M(8, 5, 7, "humanoid", "taunt shield", { bc = { armor(4) } })
  X["Humar the Pridelord"] = M(8, 6, 6, "beast", "stealth", { trig = on("summon", { buff(2, 2, "it") }, { tribe = "beast" }) })
  X["Swinegart Spearhide"] = M(8, 5, 6, "humanoid", "", { bc = { summon(2, tk("Quilboar Raider", 3, 2, "Ability_Warrior_Charge", "humanoid", "rush")) } })
  X["Swiftmane"] = M(6, 5, 4, "beast", "charge")
  X["Boahn"] = M(8, 5, 6, "humanoid", "", { bc = { wp("Fang of Boahn", 3, 3) }, trig = on("hero", { dmg(1, "emin") }) })
  X["Gesharahan"] = M(7, 4, 6, "beast", "stealth poison")
  X["Sister Rathtalon"] = M(8, 5, 6, "humanoid", "windfury", { eot = { dmg(1, "eall") } })
  X["Takk the Leaper"] = M(7, 5, 6, "beast", "rush", { trig = on("kill", { op("ready", "none") }) })
  X["Trigore the Lasher"] = M(8, 5, 7, "beast", "rush", { fl = { cleave = true } })
  X["Rocklance"] = M(7, 5, 5, "humanoid", "rush", { bc = { wp("Rocklance's Spear", 3, 2) } })
  X["Elder Mystic Razorsnout"] = M(7, 5, 7, "humanoid", "", { trig = on("spell", { heal(2, "fall") }) })
  X["Brainwashed Noble"] = M(6, 5, 5, "humanoid", "", { bc = { txt(op("copyhand", "t"), "Add a copy of an enemy minion to your hand") }, tgt = "emin" })
  X["Sonya Darkhallow"] = M(9, 6, 8, "humanoid", "", { bc = { dmg(2, "emin"), heal(4, "fface") }, eot = { summon(1, tk("Dreambound Shade", 2, 1, "Spell_Shadow_GatherShadows", "undead")) } })
  X["The Wild King"] = M(9, 6, 7, "beast", "", { fl = { cheap = { tribe = "beast", n = 2 } }, bc = { summon(2, tk("Wild Stag", 3, 2, "Ability_Hunter_Pet_Gorilla", "beast", "rush")) } })

  -- ------------------------------------------------------------------ Witness cards: a memory of the fight
  X["Witness: Azuregos"] = M(6, 4, 5, "dragonkin", "", { bc = { freeze("t"), draw(1) }, tgt = "enemy" })
  X["Witness: Lord Kazzak"] = M(8, 9, 9, "demon", "", { bc = { dmg(5, "fface") } })
  X["Witness: Ysondre"] = M(6, 3, 4, "dragonkin", "", { bc = { summon(2, TREANT) } })
  X["Witness: Lethon"] = M(7, 5, 5, "dragonkin", "", { dr = { summon(3, tk("Spirit Shade", 1, 1, "Spell_Shadow_GatherShadows", "undead")) } })
  X["Witness: Emeriss"] = M(7, 4, 7, "dragonkin", "poison", { dr = { dmg(1, "emin") } })
  X["Witness: Taerar"] = M(8, 5, 5, "dragonkin", "", { bc = { summon(2, tk("Shade of Taerar", 3, 2, "INV_Misc_Head_Dragon_Green", "dragonkin")) } })
  X["Witness: Twilight Corrupter"] = M(7, 5, 6, "demon", "lifesteal", { trig = on("edeath", { buff(1, 1, "self") }) })
  X["Witness: Prince Skaldrenox"] = M(7, 5, 6, "elemental", "", { sp = 2, eot = { dmg(1, "rand") } })
  X["Witness: High Marshal Whirlaxis"] = M(6, 4, 5, "elemental", "stealth windfury")
  X["Witness: Baron Kazum"] = M(7, 4, 8, "giant", "taunt", { bc = { armor(5) } })
  X["Witness: Lord Skwol"] = M(7, 5, 6, "elemental", "", { bc = { freeze("emin") } })

  -- ------------------------------------------------------------------ Legendary items
  X["Ashbringer"] = W(6, 5, 3, { vs = "undead" })
  X["Sulfuras, Hand of Ragnaros"] = W(8, 6, 3, { hit = { dmg(4, "rand") } })
  X["Eye of Sulfuras"] = S(7, { dmg(3, "emin"), dmg(4, "eface") })
  X["Andonisus, Reaper of Souls"] = W(8, 6, 3, { kw = { lifesteal = true }, dr = { op("destroy", "randmin") } })
  X["Atiesh, Greatstaff of the Guardian"] = W(6, 2, 4, { trig = on("spell", { summon(1, tk("Arcane Guardian", 2, 2, "Spell_Arcane_ArcanePower", "elemental")) }) })
  X["Frame of Atiesh"] = S(4, { disc("spell"), draw(1) })
  X["Splinter of Atiesh"] = S(3, { draw(1), { op = "gainsp", n = 1 } })
  X["The Twin Blades of Azzinoth"] = W(8, 4, 4, { kw = { windfury = true }, vs = "demon" })
  X["Warglaive of Azzinoth (Left)"] = W(6, 3, 4, { vs = "demon", hit = { dmg(2, "randmin") } })
  X["Warglaive of Azzinoth (Right)"] = W(6, 4, 3, { vs = "demon", kw = { lifesteal = true } })
  X["Glaive of the Defender"] = W(6, 4, 3, { hit = { armor(4) } })
  X["Dormant Wind Kissed Blade"] = W(7, 2, 3, { dr = { wp("Thunderfury", 5, 3, { hit = { dmg(1, "emin") } }) } }); X["Dormant Wind Kissed Blade"][5].dr[1].text = "Awaken it: equip Thunderfury, a 5/3 weapon that deals 1 damage to all enemy minions after each swing"
  X["Bindings of the Windseeker"] = S(7, { txt(wp("Thunderfury", 4, 3, { hit = { dmg(1, "emin") } }), "Equip Thunderfury, a 4/3 weapon that deals 1 damage to all enemy minions after each swing") })
  X["Talisman of Binding Fragment"] = S(5, { dmg(4, "randmin"), dmg(3, "eface") })
  X["Talisman of Binding Shard"] = S(6, { summon(1, tk("Thunderaan's Echo", 5, 5, "Spell_Nature_Lightning", "elemental", "windfury")) })
  X["Shard of the Defiler"] = W(8, 4, 2, { bc = { summon(1, tk("Echo of Archimonde", 6, 6, "Spell_Shadow_SummonInfernal", "demon", "taunt")) } })
  X["Vessel of Rebirth"] = S(7, { revive(3) })
  X["Black Qiraji Resonating Crystal"] = S(7, { summon(1, tk("Black Qiraji Battle Tank", 6, 6, "INV_Misc_QirajiCrystal_05", "beast", "charge")) })
  X["Elementium Bar"] = S(4, { armor(6), IF({ k = "weapon" }, { { op = "wbuff", a = 2, d = 1 } }, { wp(nil, 3, 2) }) })
  X["Foror's Fabled Steed"] = S(6, { summon(1, tk("Fabled Steed", 5, 4, "Ability_Mount_WhiteDireWolf", "beast", "charge")) })

  -- ------------------------------------------------------------------ the dungeons: the boss, and its Mythic
  local function dun(place, boss, d, mythic) X[boss] = d; X["Mythic: " .. place] = mythic end
  local PIRATE = tk("Defias Pirate", 2, 1, "INV_Helmet_30", "pirate")
  local RAPTOR = tk("Hatchling", 2, 1, "Ability_Hunter_Pet_Raptor", "beast", "rush")
  dun("Ragefire Chasm", "Jergosh the Invoker", M(4, 3, 4, "humanoid", "", { bc = { summon(1, tk("Voidwalker", 1, 3, "Spell_Shadow_SummonVoidWalker", "demon", "taunt")) } }),
    M(6, 4, 5, "humanoid", "", { bc = { summon(2, tk("Voidwalker", 1, 3, "Spell_Shadow_SummonVoidWalker", "demon", "taunt")) }, trig = on("summon", { buff(1, 1, "it") }, { tribe = "demon" }) }))
  dun("Wailing Caverns", "Mutanus the Devourer", M(5, 4, 5, "humanoid", "", { trig = on("kill", { buff(1, 1, "self") }) }),
    M(8, 6, 7, "beast", "rush", { trig = on("kill", { buff(2, 2, "self"), heal(4, "fface") }) }))
  dun("The Deadmines", "Edwin VanCleef", M(3, 2, 2, "pirate", "", { combo = { buff(2, 2, "self") } }),
    M(6, 4, 4, "pirate", "stealth", { bc = { summon(1, PIRATE) }, combo = { summon(2, PIRATE), buff(2, 2, "self") } }))
  dun("Shadowfang Keep", "Archmage Arugal", M(5, 3, 5, "humanoid", "", { trig = on("spell", { summon(1, tk("Worgen", 2, 1, "Ability_Mount_BlackDireWolf", "beast")) }) }),
    M(8, 5, 6, "humanoid", "", { bc = { { op = "transform", at = "t", tok = tk("Worgen", 2, 1, "Ability_Mount_BlackDireWolf", "beast") } }, tgt = "emin", trig = on("spell", { summon(1, tk("Worgen", 3, 2, "Ability_Mount_BlackDireWolf", "beast")) }) }))
  dun("The Stockade", "Bruegal Ironknuckle", M(3, 3, 3, "humanoid", "", { bc = { op("disarm", "none") } }),
    M(6, 5, 5, "humanoid", "rush", { bc = { op("disarm", "none"), summon(2, tk("Rioter", 2, 1, "Ability_Rogue_Sprint", "humanoid", "rush")) } }))
  dun("Blackfathom Deeps", "Aku'mai", M(6, 4, 7, "beast", "taunt", { trig = on("hurt", { dmg(1, "emin") }) }),
    M(9, 6, 9, "beast", "taunt", { trig = on("hurt", { dmg(2, "emin") }) }))
  dun("Excavation Site: Wetlands", "Relic Guardian", M(4, 2, 6, "giant", "taunt", { bc = { armor(2) } }),
    M(7, 4, 8, "giant", "taunt", { bc = { armor(5) }, dr = { draw(2) } }))
  dun("City of Dalaran", "Shade of the Archmage", M(6, 4, 5, "undead", "", { sp = 1, bc = { disc("spell") } }),
    M(8, 5, 6, "undead", "", { sp = 1, fl = { cheap = { type = "spell", n = 2 } }, bc = { disc("spell") } }))
  dun("Gnomeregan", "Mekgineer Thermaplugg", M(6, 4, 6, "mechanical", "", { eot = { summon(1, tk("Walking Bomb", 1, 1, "INV_Misc_Bomb_05", "mechanical", "", { dr = { dmg(1, "rand") } })) } }),
    M(9, 6, 8, "mechanical", "", { eot = { txt(summon(2, tk("Walking Bomb", 1, 1, "INV_Misc_Bomb_05", "mechanical", "", { dr = { dmg(3, "rand") } })), "Summon two 1/1 Walking Bombs that deal 3 damage to a random enemy when they die") } }))
  X["Mekgineer Thermaplugg"][7].eot[1].text = "Summon a 1/1 Walking Bomb that deals 1 damage to a random enemy when it dies"
  dun("Razorfen Kraul", "Charlga Razorflank", M(5, 4, 5, "humanoid", "", { bc = { buff(1, 1, "fother") } }),
    M(7, 5, 6, "humanoid", "", { bc = { summon(2, tk("Quilboar", 2, 2, "Ability_Warrior_Charge", "humanoid")), buff(1, 1, "fother") } }))
  dun("Scarlet Monastery", "Scarlet Commander Mograine", M(6, 5, 5, "humanoid", "shield", { bc = { kw("shield") }, tgt = "fmin" }),
    M(8, 6, 6, "humanoid", "taunt shield", { dr = { summon(1, tk("High Inquisitor Whitemane", 4, 5, "Spell_Holy_Resurrection", "humanoid", "", { bc = nil, eot = { heal(2, "fall") } })) } }))
  dun("The Drowned City", "Min'loth the Serpent", M(6, 5, 6, "beast", "", { bc = { freeze("t") }, tgt = "enemy" }),
    M(9, 7, 7, "beast", "", { bc = { dmg(2, "emin"), freeze("emin") } }))
  dun("Razorfen Downs", "Amnennar the Coldbringer", M(5, 4, 5, "undead", "", { bc = { freeze("randmin"), summon(1, SKEL) } }),
    M(8, 5, 7, "undead", "", { fl = { dr2 = true }, eot = { freeze("randmin") } }))
  dun("Krol'dok Stronghold", "Overlord Mugg", M(6, 6, 5, "giant", "rush"),
    M(9, 8, 8, "giant", "rush", { fl = { cleave = true } }))
  dun("Uldaman", "Archaedas", M(7, 4, 7, "giant", "taunt", { bc = { summon(1, tk("Stone Warden", 2, 3, "INV_Stone_15", "giant", "taunt")) } }),
    M(9, 6, 8, "giant", "taunt", { trig = on("start", { summon(1, tk("Stone Warden", 3, 4, "INV_Stone_15", "giant", "taunt")) }) }))
  dun("Zul'Farrak", "Chief Ukorz Sandscalp", M(6, 5, 5, "humanoid", "rush", { trig = on("hurt", { buff(2, 0, "self") }) }),
    M(8, 6, 7, "humanoid", "rush", { fl = { cleave = true }, trig = on("hurt", { buff(3, 0, "self") }) }))
  dun("Maraudon", "Princess Theradras", M(5, 3, 7, "elemental", "taunt", { bc = { op("root", "randmin") } }),
    M(9, 6, 9, "elemental", "taunt", { bc = { op("root", "randmin"), summon(2, tk("Rock Shard", 2, 2, "Spell_Nature_Earthquake", "elemental")) } }))
  dun("Alcaz Prison", "Blazeroar", M(5, 4, 4, "dragonkin", "", { bc = { dmg(3) }, tgt = "any" }),
    M(8, 6, 7, "dragonkin", "", { bc = { split(6) }, trig = on("attack", { dmg(1, "emin") }) }))
  dun("Blackmaw Hold", "Varrox Bleakhoof", M(6, 5, 6, "demon", "", { bc = { dmg(2, "fface"), draw(1) } }),
    M(8, 6, 6, "demon", "lifesteal", { bc = { dmg(4, "fface"), summon(2, tk("Legashi Fiend", 3, 3, "Spell_Shadow_SummonFelHunter", "demon")) } }))
  dun("Blackrock Depths", "Emperor Dagran Thaurissan", M(6, 5, 5, "humanoid", "", { bc = { draw(1), less(1) } }),
    M(8, 6, 6, "humanoid", "", { trig = on("start", { less(3), draw(1) }) }))
  dun("The Temple of Atal'Hakkar", "Jammal'an the Prophet", M(6, 4, 5, "humanoid", "", { bc = { txt(op("steal", "t"), "Take control of an enemy minion with 3 or less Attack") }, tgt = "esmall" }),
    M(10, 5, 7, "humanoid", "", { bc = { op("steal", "t") }, tgt = "emin" })); X["Jammal'an the Prophet"][2] = 7
  dun("Dire Maul", "King Gordok", M(6, 6, 6, "giant", "", { bc = { armor(3) } }),
    M(9, 8, 8, "giant", "", { bc = { dmg(4), op("root", "it") }, tgt = "emin", trig = on("hurt", { armor(2) }) }))
  dun("Blackrock Spire", "Goraluk Anvilcrack", M(5, 4, 4, "humanoid", "", { bc = { IF({ k = "weapon" }, { { op = "wbuff", a = 2, d = 1 } }, { wp(nil, 3, 2) }) } }),
    M(8, 6, 6, "humanoid", "", { bc = { wp("Arcanite Reaper", 5, 2) }, trig = on("hero", { armor(3) }) }))
  dun("Stratholme", "Baron Rivendare", M(5, 1, 7, "undead", "", { fl = { dr2 = true } }),
    M(8, 5, 7, "undead", "", { fl = { dr2 = true }, eot = { summon(1, tk("Skeleton", 1, 1, "Spell_Shadow_AnimateDead", "undead", "", { dr = { dmg(1, "rand") } })) } }))
  X["Mythic: Stratholme"][7].eot[1].text = "Summon a 1/1 Skeleton that deals 1 damage to a random enemy when it dies"
  dun("Scholomance", "Darkmaster Gandling", M(6, 4, 6, "humanoid", "", { trig = on("death", { summon(1, tk("Failed Student", 2, 2, "Spell_Shadow_RaiseDead", "undead")) }, { real = true }) }),
    M(8, 5, 7, "humanoid", "", { trig = on("death", { summon(1, tk("Failed Student", 4, 4, "Spell_Shadow_RaiseDead", "undead")) }, { real = true }) }))
  dun("The Shaper's Terrace", "Nanaya", M(5, 4, 5, "beast", "", { trig = on("summon", { kw("rush", "it") }, { tribe = "beast" }) }),
    M(8, 6, 6, "beast", "", { bc = { summon(2, RAPTOR) }, trig = on("summon", { buff(1, 1, "it") }, { tribe = "beast" }) }))
  X["Nanaya"][7].trig.ops[1].text = "give it Rush"
  dun("The Hall of Thanes", "Plunder", M(5, 4, 4, "creature", "", { dr = { draw(2) } }),
    M(8, 6, 7, "creature", "taunt", { trig = on("kill", { draw(1) }), dr = { draw(2) } }))
  dun("Ruins of Lordaeron", "Rath'mael", M(6, 5, 5, "undead", "", { trig = on("edeath", { summon(1, SKEL) }) }),
    M(9, 6, 7, "undead", "lifesteal", { trig = on("edeath", { summon(1, tk("Risen Citizen", 2, 2, "Spell_Shadow_AnimateDead", "undead")) }) }))

  -- ------------------------------------------------------------------ famous faces of the dungeons
  X["Captain Greenskin"] = M(5, 4, 5, "pirate", "", { bc = { tbuff(1, 1, "pirate"), IF({ k = "weapon" }, { { op = "wbuff", a = 1, d = 1 } }) } })
  X["Mr. Smite"] = M(6, 6, 5, "pirate", "", { bc = { txt(kw("charge", "fmin"), "Give your minions Rush") } }); X["Mr. Smite"][7].bc[1].k = "rush"
  X["Cookie"] = M(3, 3, 3, "pirate", "", { bc = { heal(4) }, tgt = "friend" })
  X["Sneed's Shredder"] = M(5, 5, 4, "mechanical", "", { dr = { summon(1, tk("Sneed", 3, 2, "INV_Misc_Gear_01", "pirate")) } })
  X["Sneed"] = M(3, 2, 4, "pirate", "", { bc = { flt(op("destroy", "emin"), { maxatk = 0 }), armor(3) } }); X["Sneed"][7].bc[1].hide = true
  X["Gilnid"] = M(4, 3, 4, "humanoid", "", { bc = { summon(1, tk("Harvest Golem", 2, 3, "INV_Misc_Gear_01", "mechanical")) } })
  X["Deviate Faerie Dragon"] = M(3, 3, 2, "dragonkin", "stealth", { sp = 1 })
  X["Lord Serpentis"] = M(5, 4, 5, "humanoid", "", { bc = { op("root", "randmin") } })
  X["Verdan the Everliving"] = M(6, 4, 8, "elemental", "taunt")
  X["Baron Silverlaine"] = M(5, 4, 5, "undead", "lifesteal")
  X["Wolf Master Nandos"] = M(5, 3, 3, "humanoid", "", { bc = { summon(2, tk("Dire Wolf", 2, 2, "Ability_Hunter_Pet_Wolf", "beast")) } })
  X["Fenrus the Devourer"] = M(4, 4, 3, "beast", "rush", { trig = on("kill", { buff(1, 1, "self") }) })
  X["Odo the Blindwatcher"] = M(4, 3, 4, "humanoid", "", { trig = on("hurt", { buff(2, 0, "self") }) })
  X["Twilight Lord Kelris"] = M(6, 4, 5, "humanoid", "", { bc = { txt(op("root", "t"), "Put an enemy minion to sleep: it can't attack") }, tgt = "emin" })
  X["Ghamoo-ra"] = M(4, 1, 8, "beast", "taunt")
  X["Electrocutioner 6000"] = M(5, 4, 4, "mechanical", "", { bc = { split(3) } })
  X["Crowd Pummeler 9-60"] = M(5, 4, 5, "mechanical", "rush", { fl = { cleave = true } })
  X["Viscous Fallout"] = M(5, 3, 6, "elemental", "poison taunt")
  X["Herod"] = M(6, 5, 5, "humanoid", "", { bc = { dmg(2, "mother") } })
  X["High Inquisitor Whitemane"] = M(6, 3, 5, "humanoid", "", { bc = { revive(1) } })
  X["Arcanist Doan"] = M(5, 4, 4, "humanoid", "", { bc = { txt(op("silence", "emin"), "Silence all enemy minions") } })
  X["Bloodmage Thalnos"] = M(2, 1, 1, "undead", "", { sp = 1, dr = { draw(1) } })
  X["Houndmaster Loksey"] = M(4, 3, 3, "humanoid", "", { bc = { summon(1, tk("Scarlet Hound", 2, 2, "Ability_Hunter_Pet_Wolf", "beast", "rush")), tbuff(1, 0, "beast") } })
  X["Interrogator Vishas"] = M(4, 3, 4, "humanoid", "", { trig = on("spell", { dmg(1, "rand") }) })
  X["Mordresh Fire Eye"] = M(6, 4, 5, "undead", "", { bc = { dmg(2, "emin") } })
  X["Glutton"] = M(5, 3, 7, "undead", "", { trig = on("death", { buff(1, 1, "self") }) })
  X["Baelog"] = M(5, 4, 4, "humanoid", "", { bc = { give("Olaf") } })
  X["Olaf"] = M(4, 2, 6, "humanoid", "taunt", { bc = { give("Eric \"The Swift\"") } })
  X["Eric \"The Swift\""] = M(3, 4, 2, "humanoid", "charge")
  X["Ancient Stone Keeper"] = M(6, 3, 8, "elemental", "taunt")
  X["Gahz'rilla"] = M(7, 6, 7, "beast", "", { bc = { freeze("emin") } })
  X["Antu'sul"] = M(5, 3, 4, "humanoid", "", { bc = { summon(3, tk("Sul'lithuz Broodling", 1, 1, "Ability_Hunter_Pet_Turtle", "beast")) } })
  X["Witch Doctor Zum'rah"] = M(5, 3, 5, "humanoid", "", { trig = on("death", { summon(1, tk("Zul'Farrak Zombie", 1, 2, "Spell_Shadow_RaiseDead", "undead")) }, { real = true }) })
  X["Celebras the Cursed"] = M(5, 3, 5, "humanoid", "", { bc = { summon(2, tk("Corrupt Force of Nature", 1, 2, "Ability_Druid_ForceofNature", "elemental")) } })
  X["Noxxion"] = M(6, 4, 5, "elemental", "", { dr = { summon(3, tk("Noxxion's Spawn", 1, 1, "Ability_Creature_Poison_02", "elemental", "poison")) } })
  X["Rotgrip"] = M(4, 4, 4, "beast", "rush")
  X["Avatar of Hakkar"] = M(7, 5, 6, "creature", "lifesteal", { bc = { dmg(2, "eface") } })
  X["Lord Incendius"] = M(5, 3, 4, "elemental", "", { bc = { dmg(1, "min") }, dr = { dmg(1, "emin") } })
  X["General Angerforge"] = M(5, 4, 5, "humanoid", "", { trig = on("hurt", { summon(1, tk("Anvilrage Reserve", 2, 2, "Ability_Warrior_DefensiveStance", "humanoid")) }) })
  X["Golem Lord Argelmach"] = M(6, 3, 5, "humanoid", "", { bc = { summon(2, tk("Wrath Hammer Construct", 2, 3, "INV_Stone_15", "mechanical")) } })
  X["Magmus"] = M(5, 4, 6, "giant", "taunt", { eot = { dmg(1, "rand") } })
  X["Ambassador Flamelash"] = M(6, 4, 5, "elemental", "", { trig = on("start", { summon(1, tk("Burning Spirit", 2, 1, "Spell_Fire_Fire", "elemental", "rush")) }) })
  X["Princess Moira Bronzebeard"] = M(3, 2, 4, "humanoid", "", { eot = { heal(2, "fall") } })
  X["Hurley Blackbreath"] = M(4, 4, 3, "humanoid", "rush", { bc = { dmg(1, "eall") } })
  X["Plugger Spazzring"] = M(3, 2, 3, "humanoid", "", { bc = { give("coin") } }); X["Plugger Spazzring"][7].bc[1].text = "Add a Coin to your hand"
  X["Gorosh the Dervish"] = M(5, 4, 4, "humanoid", "windfury")
  X["Overlord Wyrmthalak"] = M(6, 5, 5, "dragonkin", "", { bc = { IF({ k = "hold", tribe = "dragonkin" }, { summon(2, tk("Spirestone Ogre", 2, 2, "Ability_Warrior_Revenge", "giant")) }) } })
  X["Mother Smolderweb"] = M(5, 3, 5, "beast", "poison", { dr = { summon(3, tk("Spire Spiderling", 1, 1, "Ability_Hunter_Pet_Spider", "beast")) } })
  X["Halycon"] = M(5, 4, 4, "beast", "rush", { dr = { summon(1, tk("Gizrul the Slavener", 4, 3, "Ability_Hunter_Pet_Wolf", "beast")) } })
  X["Solakar Flamewreath"] = M(6, 4, 6, "dragonkin", "", { trig = on("summon", { buff(1, 1, "it") }, { tribe = "dragonkin" }) })
  X["War Master Voone"] = M(6, 4, 6, "humanoid", "", { bc = { wp(nil, 2, 3) } })
  X["Immol'thar"] = M(6, 5, 6, "demon", "", { eot = { summon(1, tk("Eye of Immol'thar", 1, 1, "Spell_Shadow_EvilEye", "demon")) } }); X["Immol'thar"][2] = 7
  X["Prince Tortheldrin"] = M(5, 5, 4, "humanoid", "", { fl = { cleave = true } })
  X["Captain Kromcrush"] = M(6, 5, 6, "giant", "taunt")
  X["Cho'Rush the Observer"] = M(5, 3, 5, "giant", "", { bc = { { op = "oneof", list = { { heal(6, "fface") }, { dmg(3, "rand") }, { draw(1) } } } } }); X["Cho'Rush the Observer"][7].bc[1].text = "Restore 6 Health to your hero, deal 3 damage to a random enemy, or draw a card"
  X["Lord Hel'nurath"] = M(6, 5, 5, "demon", "", { bc = { summon(1, tk("Dreadsteed", 3, 2, "Ability_Mount_Dreadsteed", "demon", "charge")) } })
  X["Balnazzar"] = M(6, 5, 5, "demon", "", { bc = { txt(op("steal", "t"), "Take control of an enemy minion with 3 or less Attack") }, tgt = "esmall" }); X["Balnazzar"][2] = 8
  X["Ramstein the Gorger"] = M(6, 6, 5, "undead", "", { dr = { summon(2, tk("Mindless Undead", 1, 2, "Spell_Shadow_AnimateDead", "undead")) } })
  X["Nerub'enkan"] = M(5, 3, 5, "undead", "", { bc = { web }, tgt = "emin" })
  X["Baroness Anastari"] = M(5, 3, 4, "undead", "", { bc = { silence }, tgt = "min", trig = on("espell", { dmg(1, "eface") }) })
  X["Magistrate Barthilas"] = M(5, 5, 5, "undead", "", { trig = on("death", { buff(1, 0, "self") }) })
  X["Postmaster Malown"] = M(4, 3, 3, "undead", "", { bc = { draw(1) }, dr = { draw(1) } })
  X["Archivist Galford"] = M(5, 3, 5, "humanoid", "", { bc = { disc("spell") }, eot = { dmg(1, "rand") } })
  X["Cannon Master Willey"] = M(5, 4, 4, "humanoid", "", { bc = { split(4) } })
  X["Maleki the Pallid"] = M(5, 3, 5, "undead", "", { bc = { freeze("t"), draw(1) }, tgt = "enemy" })
  X["Death Knight Darkreaver"] = M(6, 5, 5, "undead", "", { dr = { summon(1, tk("Darkreaver's Charger", 3, 3, "Ability_Mount_Dreadsteed", "undead", "rush")) } })
  X["Ras Frostwhisper"] = M(6, 4, 6, "undead", "", { sp = 1, trig = on("spell", { freeze("randmin") }) })
  X["Jandice Barov"] = M(6, 4, 4, "undead", "", { bc = { summon(2, tk("Illusion of Jandice", 3, 1, "Spell_Magic_LesserInvisibilty", "undead")) } })
  X["Rattlegore"] = M(6, 5, 5, "undead", "", { dr = { summon(1, tk("Pile of Bones", 4, 4, "Spell_Shadow_AnimateDead", "undead", "", { dr = { summon(1, tk("Pile of Bones", 2, 2, "Spell_Shadow_AnimateDead", "undead")) } })) } }); X["Rattlegore"][7].dr[1].text = "Summon a 4/4 Pile of Bones that summons a 2/2 when it dies"
  X["Kirtonos the Herald"] = M(6, 5, 5, "undead", "windfury")
  X["Vectus"] = M(5, 3, 5, "undead", "", { bc = { summon(2, WHELP) } })
  X["Doctor Theolen Krastinov"] = M(4, 4, 4, "humanoid", "", { trig = on("kill", { draw(1) }) })
  X["Grand Crusader Dathrohan"] = M(6, 4, 5, "humanoid", "shield", { dr = { summon(1, tk("Balnazzar", 4, 4, "Spell_Shadow_ImpPhaseShift", "demon")) } }); X["Grand Crusader Dathrohan"][2] = 7

  -- ------------------------------------------------------------------ the capitals: they rally their own
  X["Stormwind City"] = S(5, { summon(3, tk("Stormwind Guard", 2, 2, "INV_Shield_06", "humanoid", "taunt")) })
  X["Orgrimmar"] = S(5, { summon(3, tk("Horde Grunt", 3, 1, "INV_Axe_09", "humanoid", "rush")) })
  X["Ironforge"] = S(4, { armor(6), IF({ k = "weapon" }, { { op = "wbuff", a = 1, d = 1 } }, { wp(nil, 2, 3) }) })
  X["Darnassus"] = S(5, { summon(2, tk("Sentinel", 3, 2, "Ability_Stealth", "humanoid", "stealth")), heal(3, "fall") })
  X["Thunder Bluff"] = S(5, { summon(2, tk("Bluffwatcher", 2, 4, "INV_Spear_05", "humanoid", "taunt")), heal(4, "fface") })
  X["Undercity"] = S(5, { txt(summon(3, tk("Deathguard", 2, 2, "Spell_Shadow_RaiseDead", "undead", "", { dr = { summon(1, SKEL) } })), "Summon three 2/2 Deathguards that leave a 1/1 Skeleton behind") }); X["Undercity"][2] = 6
  X["City of Dalaran"] = S(6, { disc("spell"), draw(2), { op = "gainsp", n = 1 } })

  -- ------------------------------------------------------------------ the zones: what you remember of them
  X["Elwynn Forest"] = S(3, { summon(2, tk("Elwynn Wolf", 2, 2, "Ability_Hunter_Pet_Wolf", "beast")) })
  X["Dun Morogh"] = S(4, { summon(1, tk("Wendigo", 4, 4, "Ability_Druid_DemoralizingRoar", "beast", "taunt")), freeze("randmin") })
  X["Teldrassil"] = S(4, { heal(4, "fall"), draw(1) })
  X["Durotar"] = S(4, { summon(2, tk("Scorpid", 2, 2, "Ability_Hunter_Pet_Scorpid", "beast", "poison")) }); X["Durotar"][2] = 5
  X["Mulgore"] = S(5, { summon(2, tk("Kodo", 2, 4, "Ability_Hunter_Pet_Boar", "beast", "taunt")) })
  X["Tirisfal Glades"] = S(4, { summon(4, SKEL) })
  X["Westfall"] = S(5, { summon(2, tk("Harvest Watcher", 3, 2, "INV_Misc_Gear_01", "mechanical", "", { dr = { summon(1, tk("Scrap", 1, 1, "INV_Misc_Gear_01", "mechanical")) } })) }); X["Westfall"][3][1].text = "Summon two 3/2 Harvest Watchers that leave 1/1 Scrap behind"
  X["Loch Modan"] = S(4, { op("tutor", nil, { pool = "beast" }), summon(1, tk("Loch Crocolisk", 3, 3, "Ability_Hunter_Pet_Crocolisk", "beast")) })
  X["The Barrens"] = S(5, { summon(3, tk("Zhevra", 2, 1, "Ability_Hunter_Pet_Hyena", "beast", "rush")), tutor("beast") }); X["The Barrens"][2] = 6
  X["Silverpine Forest"] = S(5, { dmg(3), summon(1, tk("Worgen", 3, 2, "Ability_Mount_BlackDireWolf", "beast")) }, "any")
  X["Darkshore"] = S(4, { txt(op("bounce", "t"), "Return a minion to its owner's hand"), draw(1) }, "min")
  X["Redridge Mountains"] = S(5, { summon(2, tk("Blackrock Orc", 3, 2, "INV_Axe_09", "humanoid", "rush")) })
  X["Hillsbrad Foothills"] = S(5, { op("disarm", "none"), summon(3, tk("Hillsbrad Farmer", 1, 1, "INV_Misc_Food_19", "humanoid")), draw(1) })
  X["Duskwood"] = S(6, { op("destroy", "randmin"), summon(1, tk("Stitches", 3, 3, "Ability_Creature_Disease_05", "undead")) }); X["Duskwood"][2] = 7
  X["Wetlands"] = S(5, { summon(1, tk("Marsh Crocolisk", 4, 4, "Ability_Hunter_Pet_Crocolisk", "beast")), dmg(2, "randmin") })
  X["Ashenvale"] = S(6, { summon(3, TREANT) })
  X["Stonetalon Mountains"] = S(5, { txt(summon(1, tk("Shredder", 5, 3, "INV_Misc_Gear_01", "mechanical", "rush")), "Summon a 5/3 Shredder with Rush"), armor(2) })
  X["Thousand Needles"] = S(5, { summon(2, tk("Wyvern", 3, 2, "Ability_Mount_WhiteDireWolf", "beast", "rush")) })
  X["Desolace"] = S(5, { summon(2, tk("Mannoroc Demon", 3, 3, "Spell_Shadow_SummonFelGuard", "demon")), dmg(2, "fface") })
  X["Arathi Highlands"] = S(6, { summon(2, tk("Bound Elemental", 3, 4, "Spell_Nature_EarthElemental_Totem", "elemental")) })
  X["Alterac Mountains"] = S(6, { freeze("emin"), summon(2, tk("Crushridge Ogre", 3, 3, "INV_Misc_Bone_OrcSkull_01", "humanoid")) })
  X["Stranglethorn Vale"] = S(7, { summon(1, tk("Panther", 3, 2, "Ability_Mount_BlackPanther", "beast", "stealth")), summon(1, tk("Tiger", 4, 3, "Ability_Mount_JungleTiger", "beast", "rush")), summon(1, tk("Raptor", 3, 3, "Ability_Hunter_Pet_Raptor", "beast")) })
  X["Swamp of Sorrows"] = S(5, { op("root", "t"), draw(1) }, "emin")
  X["Dustwallow Marsh"] = S(7, { summon(2, tk("Drywallow Crocolisk", 3, 4, "Ability_Hunter_Pet_Crocolisk", "beast")), dmg(1, "emin") })
  X["Badlands"] = S(6, { dmg(3, "min") })
  X["The Hinterlands"] = S(6, { summon(2, tk("Gryphon", 3, 3, "Ability_Mount_Gryphon_01", "beast", "rush")) })
  X["Tanaris"] = S(6, { summon(2, tk("Wastewander Pirate", 3, 2, "INV_Helmet_30", "pirate", "rush")), draw(1) })
  X["Feralas"] = S(7, { summon(1, tk("Gordunni Ogre", 5, 5, "Ability_Warrior_Revenge", "giant", "taunt")), heal(5, "fface") })
  X["Searing Gorge"] = S(5, { dmg(2, "emin"), dmg(2, "eface") })
  X["Blasted Lands"] = S(7, { summon(2, tk("Felguard Invader", 4, 4, "Spell_Shadow_SummonFelGuard", "demon", "taunt")), dmg(3, "fface") })
  X["Azshara"] = S(5, { { op = "gainsp", n = 1 }, disc("spell"), draw(1) })
  X["Un'Goro Crater"] = S(8, { summon(1, tk("Devilsaur", 8, 6, "Ability_Hunter_Pet_Devilsaur", "beast", "rush")) })
  X["Felwood"] = S(5, { txt({ op = "transform", at = "t", tok = tk("Corrupted Ooze", 1, 1, "Ability_Creature_Poison_02", "elemental") }, "Transform an enemy minion into a 1/1 Corrupted Ooze"), draw(1) }, "emin")
  X["Moonglade"] = S(5, { heal(6, "fall"), draw(2) })
  X["Winterspring"] = S(6, { freeze("emin"), summon(1, tk("Frostsaber", 5, 4, "Ability_Mount_WhiteTiger", "beast")) })
  X["Silithus"] = S(6, { summon(4, tk("Silithid Swarmer", 1, 1, "Ability_Hunter_Pet_Worm", "beast", "rush")), tbuff(1, 0, "beast") })
  X["Western Plaguelands"] = S(6, { flt(dmg(3, "min"), nil), heal(3, "fface") })
  X["Eastern Plaguelands"] = S(7, { revive(2), dmg(1, "emin") })
  X["Burning Steppes"] = S(6, { split(6), summon(1, tk("Black Whelp", 2, 2, "INV_Misc_Head_Dragon_Black", "dragonkin")) })
  X["Deadwind Pass"] = S(6, { op("destroy", "randmin"), draw(1) })
  -- the dungeons as places
  X["The Deadmines"] = S(4, { summon(2, PIRATE) }, nil, { combo = { summon(4, PIRATE) } })
  X["Shadowfang Keep"] = S(4, { summon(2, tk("Worgen", 3, 1, "Ability_Mount_BlackDireWolf", "beast", "stealth")) })
  X["Wailing Caverns"] = S(4, { txt(op("root", "t"), "Put an enemy minion to sleep: it can't attack") }, "emin")
  X["Ragefire Chasm"] = S(4, { dmg(2, "emin"), summon(1, IMP) })
  X["The Stockade"] = S(3, { txt(op("root", "t"), "Lock up an enemy minion: it can't attack") }, "emin"); X["The Stockade"][2] = 4
  X["Scarlet Monastery"] = S(6, { summon(2, tk("Scarlet Crusader", 3, 3, "INV_Shield_06", "humanoid", "shield")) })
  X["Uldaman"] = S(6, { summon(2, tk("Earthen Guardian", 2, 5, "INV_Stone_15", "giant", "taunt")) })
  X["Zul'Farrak"] = S(6, { flt(op("destroy", "emin"), { hurt = true }), draw(1) })
  X["Maraudon"] = S(6, { summon(2, tk("Theradrim Shard", 2, 3, "Spell_Nature_EarthElemental_Totem", "elemental", "taunt")), heal(4, "fall") })
  X["The Temple of Atal'Hakkar"] = S(7, { dmg(3, "emin"), heal(3, "fall") })
  X["Blackrock Depths"] = S(6, { wp("Dark Iron Hammer", 4, 2), armor(4) })
  X["Blackrock Spire"] = S(6, { summon(1, tk("Blackhand Drake", 4, 5, "INV_Misc_Head_Dragon_Black", "dragonkin")), tutor("dragonkin") })
  X["Scholomance"] = S(6, { op("destroy", "t"), summon(1, tk("Failed Student", 2, 2, "Spell_Shadow_RaiseDead", "undead")) }, "emin"); X["Scholomance"][2] = 7
  X["Stratholme"] = S(7, { summon(5, SKEL), buff(1, 1, "fmin") })
  X["Onyxia's Lair"] = S(7, { summon(5, WHELP), dmg(2, "emin") })
  X["The Hall of Thanes"] = S(6, { revive(2) })
  X["Ruins of Lordaeron"] = S(6, { summon(3, tk("Risen Citizen", 2, 2, "Spell_Shadow_AnimateDead", "undead")) })
  X["Excavation Site: Wetlands"] = S(4, { draw(2), armor(3) })
  X["The Drowned City"] = S(6, { freeze("emin"), draw(2) })
  X["Alcaz Prison"] = S(5, { op("root", "t"), dmg(3, "eface") }, "emin")
  X["Blackmaw Hold"] = S(4, { dmg(3, "fface"), summon(2, tk("Legashi Imp", 3, 2, "Spell_Shadow_SummonImp", "demon")) })
  X["The Shaper's Terrace"] = S(6, { summon(2, tk("Ravasaur", 4, 2, "Ability_Hunter_Pet_Raptor", "beast", "rush")) })
  X["The Barrow Deeps"] = S(6, { op("root", "randmin"), summon(2, TREANT) })
  X["Hyjal Summit"] = S(7, { summon(2, tk("Ancient Protector", 3, 5, "Ability_Druid_ForceofNature", "elemental", "taunt")) })
  return X
end

-- What each set is about: a dungeon's cards (but its hand-made ones above) lean this way, so its packs make a deck.
--   about: said on the set's page. tribe: what its creatures are when the data doesn't say; all: its humanoids too.
--   feats, arch, wep: its creatures' abilities, its items' effects and its weapons' effects, picked from these.
RG.ARCADE_THEMES = {
  ["Ragefire Chasm"] = { about = "Demons that hurt you, and fire", feats = "bc_self syn_onsummon lifesteal dr_dmg", tribe = "demon", arch = "muster burn aoe", wep = "fire" },
  ["Wailing Caverns"] = { about = "Beasts, poison and sleep", feats = "poison syn_tribebuff syn_onsummon bc_root", tribe = "beast", arch = "muster web heal", wep = "poison" },
  ["The Deadmines"] = { about = "Pirates and Combo", feats = "combo_dmg combo_buff combo_sum syn_tribebuff bc_wbuff", tribe = "pirate", all = true, arch = "coin quick muster kin", wep = "combo" },
  ["Shadowfang Keep"] = { about = "Lifesteal and Stealth", feats = "lifesteal stealth kill_grow syn_grow", tribe = "undead", arch = "sap shadow muster", wep = "blood" },
  ["The Stockade"] = { about = "A riot: Rush, Combo and stolen weapons", feats = "rush combo_sum bc_disarm combo_dmg", tribe = "humanoid", arch = "disarm brood quick", wep = "combo" },
  ["Blackfathom Deeps"] = { about = "Freeze and Spell Damage", feats = "bc_freeze syn_spellpower syn_onspell dr_freeze", tribe = "beast", arch = "freeze freezeall split", wep = "frost" },
  ["Gnomeregan"] = { about = "Mechs with Divine Shield and Deathrattles", feats = "shield dr_dmg syn_tribebuff bc_split dr_summon", tribe = "mechanical", all = true, arch = "muster kin split", wep = "spark" },
  ["Razorfen Kraul"] = { about = "A growing horde", feats = "bc_buff bc_squad enrage syn_onsummon", tribe = "beast", arch = "brood rally kin", wep = "rally" },
  ["Scarlet Monastery"] = { about = "Divine Shield and healing", feats = "shield bc_heal heal_grow bc_healall taunt", tribe = "humanoid", arch = "bastion mend smite", wep = "holy" },
  ["Razorfen Downs"] = { about = "Freeze and Deathrattles", feats = "dr_summon dr_freeze bc_freeze dr_draw", tribe = "undead", arch = "freeze freezeall raise", wep = "frost" },
  ["Uldaman"] = { about = "Stone: Taunt and Armor", feats = "taunt eot_armor armor_dmg bc_armor", tribe = "giant", arch = "armor bastion draw", wep = "stone" },
  ["Zul'Farrak"] = { about = "Trolls that fight harder when hurt", feats = "enrage kill_grow edeath_grow syn_onspell", tribe = "humanoid", arch = "quake frenzy tribal", wep = "blood" },
  ["Maraudon"] = { about = "Elementals and roots", feats = "syn_lastelem bc_root taunt dr_summon", tribe = "elemental", arch = "web muster mend", wep = "poison" },
  ["The Temple of Atal'Hakkar"] = { about = "Dragons and blood", feats = "syn_holddragon lifesteal bc_self syn_tutor", tribe = "dragonkin", arch = "sap muster kill", wep = "blood" },
  ["Blackrock Depths"] = { about = "Weapons, Armor and fire", feats = "bc_weapon bc_wbuff armor_dmg start_dmg bc_armor", tribe = "humanoid", arch = "weaponize armor aoe", wep = "fire" },
  ["Blackrock Spire"] = { about = "Dragons in hand", feats = "syn_holddragon bc_dmg syn_tutor bc_squad", tribe = "dragonkin", arch = "muster kin burn", wep = "fire" },
  ["Dire Maul"] = { about = "Brutes: Rush, blows that spread and Demons", feats = "cleave rush kill_grow bc_self", tribe = "giant", arch = "frenzy kill weaponize", wep = "brute" },
  ["Stratholme"] = { about = "The Undead swarm", feats = "dr_summon syn_onsummon syn_grow edeath_grow", tribe = "undead", arch = "brood raise kin", wep = "blood" },
  ["Scholomance"] = { about = "Deathrattles", feats = "dr_draw dr_dmg dr_aoe dr_summon syn_grow", tribe = "undead", arch = "raise tap nova", wep = "death" },
  ["The Hall of Thanes"] = { about = "Armor and the risen dead", feats = "bc_armor armor_dmg dr_summon taunt", tribe = "undead", arch = "armor raise weaponize", wep = "stone" },
  ["Ruins of Lordaeron"] = { about = "Undead that feed on the fallen", feats = "edeath_grow syn_grow dr_summon poison", tribe = "undead", arch = "nova raise brood", wep = "death" },
  ["Excavation Site: Wetlands"] = { about = "Beasts and buried treasure", feats = "syn_tribebuff dr_draw stealth rush", tribe = "beast", arch = "draw muster tutor", wep = "stone" },
  ["City of Dalaran"] = { about = "Spells and Spell Damage", feats = "syn_spellpower syn_onspell spell_dmg syn_discover", tribe = "elemental", arch = "discover split transform quick", wep = "arcane" },
  ["The Drowned City"] = { about = "Freeze, and strike the frozen", feats = "bc_freeze att_freeze bc_bounce syn_onspell", tribe = "elemental", arch = "freezeall freeze vanish", wep = "frost" },
  ["Krol'dok Stronghold"] = { about = "Ogres: big blows and Rush", feats = "cleave enrage rush att_armor", tribe = "giant", arch = "frenzy quake weaponize", wep = "brute" },
  ["Alcaz Prison"] = { about = "Silence, chains and Combo", feats = "bc_silence bc_root combo_dmg bc_disarm", tribe = "humanoid", arch = "web silence disarm", wep = "combo" },
  ["Blackmaw Hold"] = { about = "Demons bought with your Health", feats = "bc_self syn_onsummon lifesteal enrage", tribe = "demon", arch = "tap sap muster", wep = "blood" },
  ["The Shaper's Terrace"] = { about = "Dinosaurs: Beasts with Rush", feats = "rush syn_tribebuff kill_grow syn_onsummon", tribe = "beast", arch = "muster kin frenzy", wep = "brute" },
  ["The Barrow Deeps"] = { about = "Sleep, roots and nightmares", feats = "bc_root eot_heal dr_aoe poison", tribe = "elemental" },
  ["Hyjal Summit"] = { about = "The wild: Taunt and healing", feats = "taunt eot_heal bc_healall syn_onsummon", tribe = "elemental" },
  ["Lunar Festival"] = { about = "Elders: each one's blessing needs another Elder beside it", feats = "syn_healing bc_healall syn_discover", arch = "mend heal discover" },
  ["Hallow's End"] = { about = "Tricks and treats", feats = "bc_bounce combo_sum syn_discover", arch = "transform quick vanish" },
  ["Feast of Winter Veil"] = { about = "Gifts and snow", feats = "bc_draw bc_freeze syn_discover bc_less", arch = "discover draw freezeall" },
  ["Love is in the Air"] = { about = "Healing and company", feats = "bc_heal heal_grow bc_buff bc_healall", arch = "heal mend tribal" },
  ["Children's Week"] = { about = "Small friends that grow", feats = "bc_buff syn_onspell eot_buff", arch = "buff draw" },
  ["Midsummer Fire Festival"] = { about = "Fire", feats = "bc_dmg start_dmg spell_dmg", arch = "burn aoe" },
}
