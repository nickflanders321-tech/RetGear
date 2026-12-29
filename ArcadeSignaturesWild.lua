-- Waypath+ cards: an ability of its own for every creature that used to say only "Taunt.", "Rush." or nothing at all: the
-- beasts, bandits and rares of each zone and the small folk of the dungeons. Hand-made: edit here. Same words as
-- ArcadeSignatures.lua (which wins, should both name a card); a creature's kind comes from its card (Battle.lua, B.derive).
--   A(name, cost, attack, health, keywords, extra)
local _, RG = ...
local icons = RG.ARCADE_SIGNATURES
function RG.ARCADE_SIGNATURES(h)
  local X = icons and icons(h) or {}
  local hit, mend, up, gain, card, arm, call, ice, T, IF, txt = h.dmg, h.heal, h.buff, h.kw, h.draw, h.armor, h.summon, h.freeze, h.T, h.IF, h.txt
  local function K(s) if not s or s == "" then return nil end local t = {}; for k in s:gmatch("%a+") do t[k] = true end return t end
  local function A(n, c, a, hp, k, e) if not X[n] then X[n] = { "m", c, a, hp, nil, K(k), e or {} } end end
  local function tk(name, a, hp, icon, tribe, k, e) local t = T(name, a, hp, icon, tribe, K(k)); for x, v in pairs(e or {}) do t[x] = v end return t end
  local function op(n, at, e) local o = { op = n, at = at }; for x, v in pairs(e or {}) do o[x] = v end return o end
  local function wp(a, d, name, e) local o = { op = "weapon", a = a, d = d, name = name }; for x, v in pairs(e or {}) do o[x] = v end return o end
  local function on(ev, ops, e) local t = { ev = ev, ops = ops }; for x, v in pairs(e or {}) do t[x] = v end return t end
  local function per(what, ops, text, e) local o = { op = "per", what = what, ops = ops, text = text }; for x, v in pairs(e or {}) do o[x] = v end return o end
  local function split(n) return { op = "split", n = n } end
  local function disc(p) return { op = "discover", pool = p } end
  local function less(n) return { op = "discount", n = n } end
  local function tax(n) return { op = "tax", n = n } end
  local function tutor(p) return { op = "tutor", pool = p } end
  local function give(k) return { op = "give", key = k, n = 1 } end
  local function wup(a, d) return { op = "wbuff", a = a, d = d or 0 } end
  local function kin(a, hp, tribe) return { op = "buff", a = a, h = hp, at = "ftribe", tribe = tribe } end
  local function flt(o, f) o.flt = f; return o end
  local function hero(a) return { op = "hero", a = a } end
  local function mana(n) return { op = "mana", n = n } end
  local function oneof(text, ...) return { op = "oneof", list = { ... }, text = text } end
  local coin = txt(give("coin"), "Add a Coin to your hand")
  local web, webr, disarm = op("root", "t"), op("root", "randmin"), op("disarm", "none")
  local hold, ctrl, armed, hurt, cast, armored = function(t) return { k = "hold", tribe = t } end, function(t) return { k = "ctrl", tribe = t } end, { k = "weapon" }, { k = "hurt" }, { k = "spell" }, { k = "armor" }

  local SKEL = tk("Skeleton", 1, 1, "Spell_Shadow_AnimateDead", "undead")
  local WHELP = tk("Whelp", 1, 1, "INV_Misc_Head_Dragon_01", "dragonkin")
  local SPIDER = tk("Spiderling", 1, 1, "Ability_Hunter_Pet_Spider", "beast")
  local WOLF = tk("Wolf", 2, 1, "Ability_Hunter_Pet_Wolf", "beast")
  local ROCK = tk("Rock", 0, 2, "INV_Stone_15", "elemental", "taunt")
  local IMP = tk("Imp", 1, 1, "Spell_Shadow_SummonImp", "demon")
  local DROP = tk("Droplet", 1, 1, "Spell_Frost_SummonWaterElemental", "elemental")
  local GNOLL = tk("Gnoll", 1, 1, "INV_Misc_Head_Gnoll_01", "humanoid")
  local CUB = tk("Cub", 1, 1, "Ability_Hunter_Pet_Cat", "beast", "rush")
  local WIND = tk("Gust", 1, 1, "Spell_Nature_Cyclone", "elemental", "rush")
  local ZOMBIE = tk("Zombie", 1, 2, "Spell_Shadow_RaiseDead", "undead")
  local EGG = tk("Egg", 0, 2, "INV_Egg_03", "beast", nil, { dr = { call(1, tk("Hatchling", 2, 1, "Ability_Hunter_Pet_Raptor", "beast")) } })

  -- ------------------------------------------------------------------ the dungeons
  -- Ragefire Chasm
  A("Taragaman the Hungerer", 5, 4, 4, "", { trig = on("edeath", { mend(2, "fface") }) })
  A("Searing Blade Cultist", 2, 2, 2, "", { bc = { hit(1, "fface"), hit(1, "eface") } })
  A("Searing Blade Enforcer", 2, 1, 3, "taunt", { bc = { IF(ctrl("demon"), { up(1, 0, "self") }) } })
  A("Searing Blade Warlock", 3, 2, 2, "", { bc = { hit(2, "fface"), call(1, tk("Voidwalker", 1, 3, "Spell_Shadow_SummonVoidWalker", "demon", "taunt")) } })
  -- Wailing Caverns
  A("Skum", 5, 5, 3, "rush", { trig = on("attack", { hit(1, "rand") }) })
  A("Deviate Dreadfang", 3, 3, 1, "poison", { bc = { IF(ctrl("beast"), { gain("stealth", "self") }) } })
  A("Deviate Venomwing", 3, 2, 2, "rush", { trig = on("attack", { hit(1, "eface") }) })
  A("Deviate Shambler", 3, 2, 3, "", { dr = { mend(3, "fface") } })
  A("Druid of the Fang", 3, 2, 3, "", { bc = { oneof("Become a serpent: gain Poisonous, or +1/+1", { gain("poison", "self") }, { up(1, 1, "self") }) } })
  A("Deviate Adder", 2, 1, 2, "poison", { dr = { hit(1, "eface") } })
  A("Deviate Guardian", 3, 1, 3, "taunt", { dr = { ice("randmin") } })
  -- The Deadmines
  A("Defias Pirate", 1, 1, 1, "", { bc = { IF(ctrl("pirate"), { up(1, 1, "self") }) } })
  A("Goblin Craftsman", 2, 2, 1, "", { bc = { wup(1) } })
  -- Shadowfang Keep
  A("Sever", 4, 3, 3, "", { dr = { hit(3, "randmin") } })
  A("Blood Seeker", 2, 1, 2, "lifesteal", { bc = { IF(hurt, { up(1, 0, "self") }) } })
  A("Shadowfang Ragetooth", 3, 2, 3, "stealth", { trig = on("kill", { gain("stealth", "self") }) })
  A("Vile Bat", 1, 1, 1, "rush lifesteal")
  A("Wailing Guardsman", 2, 1, 2, "taunt", { dr = { call(1, tk("Guardsman's Ghost", 1, 1, "Spell_Shadow_Twilight", "undead", "taunt")) } })
  -- Blackfathom Deeps
  A("Gelihast", 4, 3, 3, "", { bc = { call(2, tk("Murloc", 1, 1, "INV_Misc_Head_Murloc_01", "humanoid")) } })
  A("Baron Aquanis", 4, 3, 3, "", { trig = on("spell", { call(1, DROP) }) })
  A("Lorgus Jett", 3, 2, 3, "", { bc = { hit(2, "fface"), card(1) } })
  A("Aku'mai Snapjaw", 2, 1, 3, "", { trig = on("hurt", { up(1, 0, "self") }) })
  A("Cleansing Elemental", 3, 2, 3, "", { bc = { op("silence", "t") }, tgt = "fmin" })
  A("Phantasmal Snapjaw", 1, 1, 2, "stealth")
  -- The Stockade
  A("Kam Deepfury", 2, 2, 2, "", { dr = { hit(1, "allo") } })
  A("Defias Insurgent", 2, 2, 2, "", { bc = { IF(ctrl("humanoid"), { gain("rush", "self") }) } })
  A("Defias Inmate", 1, 1, 1, "", { combo = { up(1, 1, "self") } })
  -- Gnomeregan
  A("Chomper", 2, 2, 1, "", { bc = { IF(ctrl("humanoid"), { up(1, 2, "self") }) } })
  A("STX-25/NB", 3, 2, 3, "taunt", { bc = { IF(ctrl("mechanical"), { gain("shield", "self") }) } })
  A("STX-96/FR", 3, 3, 2, "", { dr = { ice("emin") } })
  A("Great Father Arctikus", 5, 4, 4, "", { bc = { ice("t"), arm(3) }, tgt = "emin" })
  -- Razorfen Kraul
  A("Razorfen Spearhide", 4, 3, 3, "", { trig = on("hurt", { hit(1, "randmin") }) })
  A("Greater Kraul Bat", 3, 3, 1, "stealth lifesteal")
  A("Kraul Bat", 2, 2, 1, "rush", { dr = { mend(2, "fface") } })
  A("Quilguard Champion", 3, 2, 3, "taunt", { trig = on("summon", { up(0, 1, "self") }) })
  A("Ward Guardian", 3, 0, 5, "taunt", { eot = { mend(1, "fall") } })
  A("Aggem Thorncurse", 3, 2, 2, "", { bc = { up(0, 2, "fother") } })
  -- Razorfen Downs
  A("Spirit of Agamaggan", 4, 3, 3, "", { bc = { kin(1, 1, "beast"), call(1, tk("Boar", 1, 1, "Ability_Hunter_Pet_Boar", "beast")) } })
  A("Virulent Blood of Agamaggan", 3, 2, 2, "rush", { dr = { hit(2, "rand") } })
  A("Freezing Spirit", 2, 1, 2, "taunt", { dr = { ice("randmin") } })
  A("Skeletal Summoner", 3, 1, 2, "", { eot = { call(1, SKEL) } })
  A("Splinterbone Captain", 3, 2, 3, "", { bc = { kin(1, 0, "undead") } })
  A("Frozen Soul", 2, 0, 4, "taunt", { trig = on("hurt", { ice("randmin") }) })
  A("Skeletal Frostweaver", 2, 1, 2, "", { bc = { ice("t") }, tgt = "emin" })
  -- Scarlet Monastery
  A("Fallen Champion", 5, 3, 3, "shield", { dr = { call(1, ZOMBIE) } })
  A("Scarlet Champion", 3, 2, 3, "taunt", { bc = { IF(ctrl("humanoid"), { gain("shield", "self") }) } })
  A("Scarlet Centurion", 4, 2, 4, "", { bc = { up(1, 0, "fother") } })
  A("Scarlet Defender", 3, 1, 5, "taunt")
  A("Scarlet Myrmidon", 2, 2, 2, "", { trig = on("hurt", { up(2, 0, "self") }) })
  A("Scarlet Sorcerer", 4, 2, 3, "", { bc = { hit(1), ice("t") }, tgt = "emin" })
  -- Uldaman
  A("Grimlok", 5, 4, 4, "", { bc = { call(1, tk("Trogg", 2, 2, "INV_Misc_Bone_HumanSkull_01", "humanoid", "rush")) } })
  A("Stone Keeper", 3, 0, 4, "taunt", { trig = on("start", { up(1, 0, "self") }) })
  A("Stonevault Flameweaver", 3, 2, 3, "", { eot = { hit(1, "randmin") } })
  A("Stonevault Mauler", 3, 3, 3, "", { bc = { IF({ k = "hurt" }, { gain("rush", "self") }) } })
  A("Vault Warder", 4, 3, 4, "taunt", { bc = { IF(ctrl("elemental"), { up(1, 1, "self") }) } })
  A("Shadowforge Darkcaster", 3, 2, 3, "", { trig = on("spell", { hit(1, "eface") }) })
  A("Stone Steward", 4, 2, 5, "taunt", { trig = on("armor", { up(1, 0, "self") }) })
  -- Zul'Farrak
  A("Dustwraith", 4, 3, 3, "stealth", { trig = on("edeath", { up(1, 0, "self") }) })
  A("Sandfury Executioner", 4, 3, 3, "", { bc = { op("destroy", "t") }, tgt = "edmg" })
  A("Sul'lithuz Abomination", 4, 3, 5, "", { dr = { call(2, tk("Sul'lithuz Broodling", 1, 1, "Ability_Hunter_Pet_Turtle", "beast")) } })
  A("Sul'lithuz Sandcrawler", 2, 2, 1, "poison", { bc = { IF(ctrl("beast"), { gain("rush", "self") }) } })
  A("Sandfury Guardian", 4, 3, 5, "taunt", { trig = on("death", { up(1, 0, "self") }, { tribe = "beast" }) })
  A("Sandfury Soul Eater", 3, 2, 3, "", { trig = on("death", { mend(2, "fface") }) })
  A("Sandfury Blood Drinker", 4, 4, 3, "lifesteal", { bc = { hit(2, "fface") } })
  A("Sandfury Cretin", 3, 4, 3, "", { bc = { hit(1, "fother") } })
  -- Maraudon
  A("Meshlok the Harvester", 5, 4, 4, "", { eot = { mend(2, "fall") } })
  A("Zaetar's Spirit", 3, 2, 3, "", { dr = { mend(4, "fface"), arm(2) } })
  A("Subterranean Diemetradon", 2, 2, 2, "", { trig = on("hurt", { hit(1, "eface") }) })
  A("Theradrim Guardian", 4, 2, 4, "taunt", { dr = { call(2, tk("Theradrim Shard", 1, 1, "INV_Stone_15", "elemental")) } })
  A("Noxious Slime", 2, 1, 3, "", { dr = { hit(1, "min") } })
  -- The Temple of Atal'Hakkar
  A("Gasher", 3, 3, 2, "", { trig = on("kill", { up(1, 0, "self") }) })
  -- Blackrock Depths
  A("Fireguard Destroyer", 4, 4, 3, "taunt", { dr = { hit(1, "emin") } })
  A("Fineous Darkvire", 5, 3, 4, "", { bc = { wp(3, 2, "Ironfel") } })
  A("Dark Guard", 4, 3, 3, "stealth", { bc = { arm(2) } })
  A("Theldren", 4, 3, 3, "", { bc = { call(1, tk("Rival Gladiator", 2, 2, "INV_Sword_39", "humanoid", "rush")) } })
  A("Ironhand Guardian", 4, 2, 5, "taunt", { eot = { arm(1) } })
  A("Gloom'rel", 3, 2, 3, "", { bc = { IF(ctrl("undead"), { card(1) }) } })
  -- Blackrock Spire
  A("Jed Runewatcher", 5, 4, 4, "", { bc = { IF(armed, { wup(1, 1) }, { arm(4) }) } })
  A("Spirestone Lord Magus", 5, 3, 5, "", { trig = on("spell", { up(1, 1, "self") }) })
  A("Spirestone Butcher", 5, 5, 3, "rush", { trig = on("kill", { mend(3, "fface") }) })
  A("Scarshield Quartermaster", 4, 3, 3, "stealth", { dr = { coin } })
  A("Blackhand Assassin", 4, 3, 2, "stealth", { bc = { hit(1) }, tgt = "emin" })
  A("Blackhand Iron Guard", 4, 2, 5, "taunt", { bc = { arm(2) } })
  A("Rage Talon Dragon Guard", 4, 3, 3, "taunt", { bc = { IF(hold("dragonkin"), { gain("shield", "self") }) } })
  -- Dire Maul
  A("Mushgog", 5, 4, 5, "", { trig = on("summon", { up(1, 1, "it") }, { tribe = "elemental" }) })
  A("The Razza", 4, 3, 3, "windfury", { bc = { hit(1, "self") } })
  A("Bloodroar the Stalker", 4, 4, 2, "stealth", { trig = on("attack", { ice("randmin") }) })
  A("Magister Kalendris", 5, 4, 4, "", { bc = { disc("spell"), hit(1, "fface") } })
  A("Illyanna Ravenoak", 6, 4, 3, "", { bc = { call(1, tk("Ferra", 3, 3, "Ability_Hunter_Pet_Bear", "beast", "taunt")) } })
  A("Tendris Warpwood", 6, 4, 6, "", { trig = on("death", { up(1, 1, "self") }, { tribe = "elemental" }), bc = { call(1, tk("Ironbark", 1, 2, "Ability_Druid_ForceofNature", "elemental", "taunt")) } })
  A("Ironbark Protector", 5, 2, 7, "taunt", { trig = on("hurt", { arm(1) }) })
  A("Petrified Guardian", 5, 5, 5, "taunt", { fl = { noatk = true }, trig = on("start", { hit(1, "rand") }) })
  A("Eldreth Apparition", 5, 4, 3, "stealth", { eot = { hit(1, "eface") } })
  A("Eldreth Spirit", 4, 3, 3, "", { dr = { tutor("spell") } })
  A("Pimgib", 3, 2, 2, "", { trig = on("spell", { hit(1, "rand") }) })
  A("Arcane Aberration", 2, 2, 1, "", { sp = 1, dr = { hit(1, "allo") } })
  A("Arcane Torrent", 2, 1, 3, "", { bc = { IF(cast, { mana(1) }) } })
  A("Gordok Captain", 2, 2, 2, "", { bc = { up(1, 0) }, tgt = "fmin" })
  A("Gordok Spirit", 2, 1, 3, "taunt", { bc = { IF({ k = "armor" }, { up(1, 1, "self") }) } })
  A("Gordok Warlock", 3, 2, 2, "", { bc = { call(1, IMP), hit(1, "eface") } })
  A("Lorekeeper Javon", 2, 1, 2, "", { bc = { tutor("spell") } })
  -- Stratholme
  A("Crimson Gallant", 4, 3, 3, "shield", { trig = on("heal", { up(1, 0, "self") }) })
  A("Rockwing Screecher", 3, 2, 2, "rush", { bc = { op("silence", "t") }, tgt = "emin" })
  A("Crimson Guardsman", 5, 3, 5, "taunt", { bc = { mend(4) }, tgt = "friend" })
  A("Knight Farris", 3, 2, 3, "", { bc = { gain("shield") }, tgt = "fmin" })
  A("Knight Stearn", 3, 2, 3, "taunt", { trig = on("death", { up(1, 0, "self") }, { real = true }) })
  A("Black Guard Swordsmith", 3, 2, 2, "", { bc = { wp(2, 2) } })
  A("Thuzadin Necromancer", 3, 2, 3, "", { trig = on("death", { call(1, SKEL) }, { real = true }) })
  A("Venom Belcher", 4, 3, 4, "", { bc = { split(2) } })
  -- Scholomance
  A("Lorekeeper Polkelt", 5, 3, 4, "", { bc = { card(1) }, eot = { hit(1, "randmin") } })
  A("Scholomance Necromancer", 6, 3, 4, "", { bc = { { op = "revive", n = 1 } } })
  A("Blood Steward of Kirtonos", 3, 3, 3, "", { bc = { hit(2, "fface"), up(1, 1) }, tgt = "fmin" })
  A("Aspect of Banality", 2, 1, 3, "", { trig = on("espell", { up(1, 0, "self") }) })
  A("Aspect of Corruption", 2, 1, 2, "", { bc = { up(-1, 0) }, tgt = "emin" }); X["Aspect of Corruption"][7].bc[1].text = "Give an enemy minion -1 Attack"
  A("Aspect of Malice", 2, 1, 2, "", { trig = on("hurt", { hit(2, "eface") }) })
  -- The Hall of Thanes
  A("Faldrim Anvilmar", 5, 4, 4, "taunt", { bc = { IF(armored, { up(1, 2, "self") }) } })
  A("Enraged Apparition", 3, 2, 3, "", { trig = on("hurt", { up(1, 1, "self") }) })
  A("Dark Iron Looter", 4, 2, 4, "", { trig = on("edeath", { coin }) })
  A("Dark Iron Engineer", 3, 2, 2, "", { bc = { call(1, tk("Bomb", 0, 1, "INV_Misc_Bomb_05", "mechanical", "taunt", { dr = { hit(2, "rand") } })) } }); X["Dark Iron Engineer"][7].bc[1].text = "Summon a 0/1 Bomb with Taunt that deals 2 damage to a random enemy when it dies"
  A("Lesser Stone Golem", 3, 2, 4, "taunt", { bc = { hit(1, "self") } })
  A("Bloodhound Runt", 4, 4, 3, "", { trig = on("kill", { card(1) }) })
  -- Ruins of Lordaeron
  A("The Baron", 5, 3, 4, "lifesteal", { bc = { call(1, SKEL), hit(1, "emin") } })
  A("Spider", 1, 1, 1, "", { bc = { IF(ctrl("beast"), { webr }) } })
  A("Tarantula", 2, 1, 2, "", { bc = { hit(1) }, tgt = "emin" })
  A("Skeleton", 1, 1, 1, "", { dr = { call(1, tk("Bone Pile", 0, 1, "INV_Misc_Bone_HumanSkull_01", "undead", "taunt")) } })
  A("Broodwidow", 3, 1, 3, "", { eot = { call(1, SPIDER) } })
  A("Shrieking Banshee", 4, 3, 4, "", { bc = { tax(2) } })
  A("Mangled Cadaver", 2, 2, 1, "", { dr = { hit(1, "randmin"), arm(1) } })
  -- The Barrow Deeps
  A("Elder Tangleclaw", 6, 4, 6, "taunt", { trig = on("hurt", { up(2, 0, "self") }) })
  A("Well of Sorrow", 4, 0, 6, "", { eot = { hit(1, "eface"), mend(1, "fface") } })
  A("Chillhowl", 5, 4, 4, "", { trig = on("attack", { ice("emin") }) })
  A("Crystal Revenant", 3, 2, 2, "", { trig = on("espell", { up(1, 1, "self") }) })
  A("Deathvenom Crawler", 4, 2, 4, "poison", { eot = { hit(1, "eface") } })
  A("Deathvenom Spider", 3, 2, 2, "poison", { bc = { hit(1, "randmin") } })
  A("Deepfrost Matriarch", 4, 2, 3, "", { bc = { call(2, tk("Frost Spiderling", 1, 1, "Ability_Hunter_Pet_Spider", "beast")) }, sp = 1 })
  A("Deepfrost Weaver", 3, 2, 2, "", { bc = { op("root", "t") }, tgt = "esmall" }); X["Deepfrost Weaver"][7].bc[1].text = "Web an enemy minion with 3 or less Attack: it can't attack"
  A("Deepscar Brute", 3, 3, 3, "", { trig = on("hurt", { arm(2) }) })
  -- Hyjal Summit
  A("Bandalar", 6, 4, 6, "taunt", { dr = { mend(6, "fface") } })
  A("Ancient of Decay", 5, 4, 5, "", { eot = { hit(1, "min") } })
  A("Sylvestris Dusksong", 5, 4, 4, "", { trig = on("spell", { mend(2, "fall") }) })
  A("Anara Chillwind", 5, 3, 3, "", { bc = { op("bounce", "t") }, tgt = "esmall" }); X["Anara Chillwind"][7].bc[1].text = "Return an enemy minion with 3 or less Attack to its owner's hand"
  A("Jereman", 2, 1, 2, "", { bc = { mend(2, "fface") }, dr = { mend(2, "fface") } })
  -- City of Dalaran
  A("Arcanic Enigma", 6, 4, 5, "", { sp = 1, dr = { split(4) } })
  A("Unstable Sentinel", 4, 4, 3, "taunt", { dr = { hit(2, "allo") } })
  A("Arcane Elemental", 4, 3, 3, "", { bc = { IF(cast, { up(2, 2, "self") }) } })
  A("Arcane Echo", 2, 1, 2, "", { bc = { txt(less(1), "Your next card this turn costs (1) less") } })
  A("Mana Stalker", 3, 2, 3, "", { trig = on("espell", { gain("stealth", "self"), up(1, 0, "self") }) })
  A("Saturated Remnant", 2, 2, 1, "", { trig = on("spell", { up(1, 0, "self") }), dr = { hit(1, "rand") } })
  A("Seeking Remnant", 2, 1, 2, "", { dr = { tutor("elemental") } })
  A("Suffused Treant", 4, 2, 5, "", { trig = on("spell", { mend(3, "fface") }) })
  -- The Drowned City
  A("Primeval Elemental", 5, 3, 5, "taunt", { dr = { call(2, DROP) } })
  -- The Shaper's Terrace
  A("Tor'Rel", 5, 4, 3, "rush", { trig = on("summon", { up(1, 0, "self") }, { tribe = "beast" }) })
  A("Tar Walker", 3, 1, 4, "", { trig = on("hurt", { txt(op("root", "randmin"), "web a random enemy minion: it can't attack") }) })
  -- Krol'dok Stronghold
  A("Slavecrusher Grox", 4, 4, 3, "", { bc = { hit(1, "fother"), up(1, 1, "self") } })
  A("Kroog", 4, 2, 6, "taunt", { fl = { cleave = true } })
  A("Bossman Toof", 6, 5, 5, "", { trig = on("summon", { up(1, 0, "it") }, { tribe = "giant" }) })
  A("Twilight Outrider", 4, 3, 2, "rush", { dr = { tutor("minion") } })
  A("Redridge Prisoner", 1, 1, 2, "", { dr = { mend(1, "fface") } })
  A("Twilight Grunt", 2, 2, 2, "", { bc = { IF({ k = "last", tribe = "giant" }, { up(1, 1, "self") }) } })
  A("Twilight Lieutenant", 3, 2, 2, "", { bc = { up(1, 1) }, tgt = "fmin" })
  A("Gul'gash", 4, 3, 4, "", { trig = on("death", { mend(1, "fall") }) })
  A("Kargra the Blind", 6, 4, 5, "", { eot = { hit(2, "rand") } })
  -- Alcaz Prison
  A("Alcaz Jailer", 3, 1, 2, "taunt", { bc = { webr } })
  A("Strashaz Soldier", 3, 2, 3, "", { bc = { IF(armed, { wup(1) }, { wp(1, 2) }) } })
  -- Blackmaw Hold
  A("General Fangferror", 4, 3, 3, "", { bc = { up(1, 1, "fother") } })
  A("Bonesnout the Unbroken", 5, 3, 3, "", { trig = on("hurt", { gain("shield", "self") }) })
  A("Moontouched Wanderer", 4, 3, 3, "", { eot = { oneof("Restore 3 Health to your hero, or deal 2 damage to a random enemy", { mend(3, "fface") }, { hit(2, "rand") }) } })
  A("Legashi Subjugator", 4, 3, 5, "", { bc = { gain("taunt", "t"), hit(1, "t") }, tgt = "fmin" }); X["Legashi Subjugator"][7].bc[1].text = "Whip a friendly minion: it gains Taunt and takes 1 damage"; X["Legashi Subjugator"][7].bc[2].hide = true
  A("Legashi Slayer", 2, 2, 2, "", { fl = { vs = "beast" } })
  A("Blackmaw Champion", 4, 3, 4, "taunt", { trig = on("kill", { up(1, 1, "self") }) })
  A("Blackmaw Spearfisher", 2, 2, 1, "", { bc = { tutor("weapon") } })
  A("Depraved Owlbeast", 4, 4, 5, "", { bc = { hit(2, "fface") } })
  -- Excavation Site: Wetlands
  A("Dragonmaw Saboteur", 4, 3, 3, "", { bc = { disarm } })
  A("Shadetooth", 3, 2, 2, "stealth", { trig = on("attack", { gain("stealth", "self") }) })
  A("Marsh Crocolisk", 4, 3, 3, "stealth", { fl = { vs = "humanoid" } })
  A("Elder Crocolisk", 3, 1, 5, "taunt", { trig = on("kill", { mend(2, "fface") }) })
  A("Young Crocolisk", 2, 2, 2, "rush", { bc = { hit(1, "self") } })
  A("Young Riptooth", 1, 1, 1, "", { trig = on("summon", { up(1, 0, "self") }, { tribe = "beast" }) })
  A("Thicket Hunter", 4, 3, 3, "", { bc = { IF(ctrl("beast"), { call(1, tk("Raptor", 2, 2, "Ability_Hunter_Pet_Raptor", "beast")) }) } })
  A("Highland Lurker", 2, 2, 1, "stealth", { fl = { vs = "beast" } })
  -- Onyxia's Lair
  A("Onyxian Warder", 4, 3, 4, "taunt", { bc = { IF(hold("dragonkin"), { call(1, WHELP) }) } })

  -- ------------------------------------------------------------------ the holidays
  A("Furmund", 2, 1, 1, "", { bc = { op("give", nil, { key = "coin", n = 1, text = "Add a Coin to your hand" }) } })
  A("Khole Jinglepocket", 3, 2, 2, "", { bc = { less(2) } })
  A("Jesper", 2, 1, 2, "", { trig = on("death", { up(1, 0, "self") }), bc = { hit(1, "randmin") } })
  A("Apothecary Staffron Lerent", 3, 2, 2, "", { bc = { oneof("Heal your hero for 5, or deal 3 damage to a random enemy", { mend(5, "fface") }, { hit(3, "rand") }) } })
  A("Deathguard Tor", 2, 2, 2, "", { trig = on("heal", { up(0, 1, "self") }) })
  A("Lieutenant Jocryn Heldric", 3, 2, 3, "", { bc = { up(0, 3) }, tgt = "fmin" }); X["Lieutenant Jocryn Heldric"][7].bc[1].text = "Give a friendly minion +3 Health"
  A("Orok Deathbane", 3, 3, 2, "", { dr = { mend(4, "fface") } })
  A("Lunar Festival Emissary", 2, 1, 2, "", { bc = { op("tutor", nil, { pool = "elder", text = "Draw an Elder from your deck" }) } })
  A("Lunar Festival Herald", 3, 2, 3, "", { bc = { IF(ctrl("elder"), { up(1, 1, "fother") }) } }); X["Lunar Festival Herald"][7].bc[1].text = "If you control an Elder, give your other minions +1/+1"
  A("Festival Flamekeeper", 4, 2, 5, "", { trig = on("start", { hit(1, "rand"), mend(1, "fface") }) })
  A("Festival Talespinner", 6, 3, 4, "", { bc = { disc("legendary") } })

  -- ------------------------------------------------------------------ Kalimdor
  -- Ashenvale and Azshara
  A("Alshirr Banebreath", 3, 2, 1, "", { bc = { hit(1, "emin"), hit(1, "fface") } })
  A("Mist Howler", 4, 3, 3, "stealth", { bc = { IF(ctrl("beast"), { gain("windfury", "self") }) } })
  A("Ursol'lok", 4, 3, 4, "", { trig = on("kill", { gain("shield", "self") }) })
  A("Branch Snapper", 5, 3, 5, "", { trig = on("attack", { hit(1, "eall") }) })
  A("Oakpaw", 6, 4, 5, "taunt", { bc = { call(1, tk("Foulweald Warrior", 2, 2, "Ability_Druid_Maul", "humanoid")) } })
  A("Prince Raze", 2, 2, 2, "", { dr = { call(1, IMP) } })
  A("Lady Vespia", 6, 5, 5, "", { bc = { ice("randmin"), hit(2, "randmin") } })
  A("Scalebeard", 4, 2, 6, "taunt", { trig = on("hurt", { gain("taunt", "self"), arm(1) }) }); X["Scalebeard"][7].trig.ops[1].hide = true
  A("Antilos", 3, 3, 2, "rush", { fl = { vs = "humanoid" } })
  A("Varo'then's Ghost", 3, 2, 2, "stealth", { bc = { IF(armed, { wup(1, 1) }) } })
  -- The Barrens
  A("Desert Mirage", 6, 4, 4, "stealth", { dr = { give("Desert Mirage") } })
  A("Brokespear", 4, 3, 2, "", { bc = { wp(2, 1) }, trig = on("hero", { up(1, 1, "self") }) })
  A("Thunderstomp", 5, 3, 4, "", { bc = { hit(1, "emin") } })
  A("Snort the Heckler", 6, 5, 5, "", { bc = { gain("taunt", "self"), tax(2) } })
  A("Sludge Beast", 6, 5, 5, "", { dr = { call(2, tk("Sludge", 1, 2, "Ability_Creature_Poison_02", "elemental")) } })
  A("Drogoth the Roamer", 3, 2, 3, "", { eot = { oneof("Deal 1 damage to a random enemy, or gain +1 Attack", { hit(1, "rand") }, { up(1, 0, "self") }) } })
  A("Silithid Harvester", 4, 4, 3, "", { trig = on("death", { up(1, 1, "self") }, { tribe = "beast" }) })
  -- Darkshore, Teldrassil, Moonglade
  A("Strider Clutchmother", 4, 3, 3, "", { dr = { call(2, tk("Strider Chick", 1, 1, "INV_Egg_03", "beast", "rush")) } })
  A("Lady Vespira", 4, 3, 4, "", { trig = on("spell", { ice("randmin") }) })
  A("Flagglemurk the Cruel", 6, 4, 4, "", { bc = { op("bounce", "randmin") } })
  A("Grimmaw", 6, 4, 7, "taunt", { trig = on("start", { mend(2, "self") }) }); X["Grimmaw"][7].trig.ops[1].text = "restore 2 Health to this"
  A("Uruson", 5, 4, 4, "", { bc = { mend(3, "fall") } })
  A("Blackmoss the Fetid", 6, 4, 7, "", { eot = { hit(1, "rand") } })
  A("Nightscreech", 5, 4, 3, "", { bc = { op("silence", "t"), hit(2, "t") }, tgt = "emin" }); X["Nightscreech"][7].bc[2].text = "Deal 2 damage to it"
  A("Duskstalker", 4, 4, 3, "stealth", { trig = on("kill", { card(1) }) })
  A("Mowgh", 5, 3, 4, "", { bc = { give("Mowgh") } })
  A("Wrathvine", 6, 4, 6, "taunt", { bc = { txt(op("root", "randmin"), "Web a random enemy minion: it can't attack") } })
  A("Rak'shiri", 2, 2, 1, "", { trig = on("spell", { gain("stealth", "self") }) })
  A("Mezzir the Howler", 4, 3, 4, "", { bc = { kin(2, 0, "humanoid") } })
  -- Desolace
  A("Kelemis the Lifeless", 2, 1, 3, "taunt", { trig = on("death", { up(1, 0, "self") }) })
  A("Hissperak", 4, 4, 2, "stealth", { dr = { hit(2, "eface") } })
  A("Accursed Slitherblade", 4, 3, 3, "", { trig = on("espell", { ice("randmin") }) })
  A("Giggler", 3, 3, 1, "rush", { trig = on("kill", { op("ready", "none") }) })
  A("Cursed Centaur", 3, 3, 5, "", { bc = { hit(2, "self"), up(3, 0, "self") } }); X["Cursed Centaur"][7].bc[1].text = "Deal 2 damage to this"
  -- Durotar
  A("Dustwind Eggtender", 5, 4, 3, "", { bc = { call(2, EGG) } }); X["Dustwind Eggtender"][7].bc[1].text = "Summon two 0/2 Eggs that hatch into 2/1s when they die"
  A("Raluk", 3, 3, 3, "", { trig = on("hero", { up(1, 0, "self") }) })
  A("Death Flayer", 4, 2, 4, "poison", { trig = on("hurt", { hit(1, "randmin") }) })
  -- Dustwallow
  A("The Rot", 3, 2, 3, "", { trig = on("hurt", { hit(1, "allo") }) })
  A("Dart", 3, 2, 1, "rush", { dr = { tutor("beast") } })
  A("Oozeworm", 2, 1, 2, "", { dr = { call(1, tk("Ooze", 1, 1, "Ability_Creature_Poison_02", "elemental", "poison")) } })
  A("Ripscale", 2, 2, 2, "", { bc = { IF({ k = "last", tribe = "beast" }, { up(2, 0, "self") }) } })
  -- Felwood
  A("The Ongar", 2, 1, 3, "", { trig = on("espell", { hit(1, "rand") }) })
  A("Death Howl", 4, 3, 3, "rush", { dr = { kin(1, 1, "beast") } })
  A("Olm the Wise", 2, 1, 3, "", { bc = { IF(hold("beast"), { card(1) }) } })
  A("Mongress", 3, 3, 2, "", { trig = on("summon", { up(1, 1, "self") }, { tribe = "demon" }), fl = { vs = "demon" } })
  -- Feralas
  A("Antilus the Soarer", 3, 2, 3, "rush", { bc = { IF({ k = "last", tribe = "beast" }, { up(1, 1, "self") }) } })
  A("Jade", 5, 3, 5, "", { trig = on("spell", { gain("shield", "self") }) })
  A("Tyrant of the Hive", 5, 3, 3, "", { bc = { per("eboard", { call(1, tk("Silithid", 1, 1, "INV_Misc_AhnQirajTrinket_03", "beast")) }, "Summon a 1/1 Silithid for each enemy minion", { max = 4 }) } })
  A("Snarler", 3, 3, 3, "", { bc = { gain("rush", "self"), hit(1, "self") } })
  A("Arash-ethis", 5, 3, 3, "", { trig = on("start", { hit(1, "emin") }) })
  A("Qirot", 2, 2, 1, "", { dr = { call(1, SPIDER) } })
  -- Hyjal
  A("Death Wailer", 4, 3, 3, "", { trig = on("death", { hit(1, "eface") }) })
  A("Jezerelle the Swaying", 4, 3, 3, "", { bc = { up(-3, 0) }, tgt = "emin" }); X["Jezerelle the Swaying"][7].bc[1].text = "Give an enemy minion -3 Attack"
  A("Bannerwing Survivor", 4, 3, 3, "stealth", { trig = on("death", { up(1, 1, "self") }, { real = true }) })
  A("Legion Hulk", 6, 3, 6, "", { fl = { noatk = true }, trig = on("start", { hit(2, "rand") }) })
  A("Pexmit", 5, 3, 4, "", { bc = { IF(ctrl("demon"), { hit(4, "rand") }, { call(1, IMP) }) } })
  -- Mulgore and Thunder Bluff
  A("Mazzranache", 5, 4, 3, "rush", { trig = on("kill", { gain("shield", "self") }) })
  A("Stormherald Ukta", 6, 4, 5, "", { sp = 1, trig = on("start", { hit(1, "rand") }) })
  A("Thornstarter Igleg", 5, 2, 5, "", { trig = on("hurt", { hit(1, "emin") }) })
  A("Snarlsnout", 4, 3, 3, "", { bc = { call(1, GNOLL), hit(1, "eface") } })
  A("Ghost Howl", 4, 3, 3, "stealth", { trig = on("summon", { up(1, 0, "it") }, { tribe = "beast" }) })
  A("Achellios the Banished", 3, 3, 2, "", { bc = { op("bounce", "t", { text = "Return a friendly minion to your hand" }), less(1) }, tgt = "fmin" })
  -- Silithus and Un'Goro
  A("Krellack", 4, 3, 3, "taunt", { bc = { IF({ k = "last", tribe = "beast" }, { gain("poison", "self") }) } })
  A("Rex Ashil", 5, 4, 4, "", { trig = on("espell", { hit(2, "rand") }) })
  A("Lapress", 5, 3, 4, "", { eot = { call(1, tk("Regal Larva", 1, 1, "Ability_Hunter_Pet_Worm", "beast")) } })
  A("Zora", 5, 3, 5, "", { trig = on("summon", { hit(1, "eface") }) })
  A("Huricanian", 4, 3, 4, "", { bc = { split(1), ice("randmin") } })
  A("Gretheer", 3, 2, 1, "", { bc = { txt(op("root", "randmin"), "Web a random enemy minion: it can't attack") } })
  A("Sandworm", 6, 5, 5, "", { bc = { hit(1, "mother") } })
  A("Uhk'loc", 4, 3, 4, "", { trig = on("attack", { arm(2) }) })
  A("Gruff", 3, 3, 2, "", { trig = on("death", { up(0, 2, "self") }) }); X["Gruff"][7].trig.ops[1].text = "gain +2 Health"
  -- Stonetalon
  A("Vile Sting", 4, 3, 3, "poison", { bc = { IF(hurt, { mend(3, "fface") }) } })
  A("Sister Riven", 4, 3, 3, "", { bc = { hit(1), hit(1, "eface") }, tgt = "emin" })
  -- Tanaris
  A("Greater Firebird", 4, 3, 2, "charge", { dr = { hit(1, "rand") } })
  A("Brack", 5, 3, 5, "", { trig = on("summon", { arm(1) }) })
  A("Omgorn the Lost", 3, 3, 4, "", { bc = { oneof("Gain Taunt, Rush or +2 Attack", { gain("taunt", "self") }, { gain("rush", "self") }, { up(2, 0, "self") }) } })
  A("Cyclok the Mad", 3, 2, 2, "", { bc = { hit(3, "rand"), hit(1, "fface") } })
  A("Murderous Blisterpaw", 2, 2, 2, "", { trig = on("kill", { up(0, 2, "self") }) }); X["Murderous Blisterpaw"][7].trig.ops[1].text = "gain +2 Health"
  A("Haarka the Ravenous", 4, 3, 2, "stealth", { trig = on("kill", { mend(4, "fface") }) })
  A("Sun Admirer", 5, 4, 5, "", { eot = { IF(armored, { up(1, 0, "self") }, { arm(1) }) } })
  A("Zopilote", 6, 4, 5, "", { trig = on("edeath", { up(1, 1, "self") }) })
  -- Thousand Needles
  A("Harb Foulmountain", 6, 4, 4, "", { bc = { call(1, tk("Kodo", 2, 4, "Ability_Hunter_Pet_Boar", "beast", "taunt")) } })
  A("Gibblesnik", 2, 1, 2, "", { bc = { op("bounce", "t", { text = "Return a friendly minion to your hand" }), coin }, tgt = "fmin" })
  A("Ironeye the Invincible", 5, 3, 4, "taunt shield", { bc = { arm(2) } })
  A("Silithid Ravager", 3, 3, 2, "", { trig = on("death", { up(1, 0, "self") }) })
  -- Winterspring
  A("Grizzle Snowpaw", 4, 3, 4, "", { trig = on("hurt", { ice("randmin") }) })
  A("Berylgos", 6, 4, 4, "", { trig = on("spell", { card(1) }) })
  A("Arcterris", 6, 5, 4, "stealth", { trig = on("attack", { ice("eall") }) }); X["Arcterris"][7].trig.ops[1].text = "Freeze all enemies"

  -- ------------------------------------------------------------------ the Eastern Kingdoms
  -- Alterac, Arathi, Hillsbrad
  A("Dreadwhisper", 3, 2, 3, "", { eot = { hit(1, "eface") } })
  A("Stone Fury", 4, 3, 5, "taunt", { dr = { call(1, ROCK) } })
  A("Cranky Benj", 3, 3, 3, "", { bc = { hit(1, "allo") } })
  A("Yor", 2, 2, 2, "", { trig = on("kill", { up(1, 1, "self") }) })
  A("Needletooth", 4, 3, 3, "", { trig = on("attack", { txt(up(1, 0, "self"), "gain +1 Attack"), mend(1, "fface") }) })
  A("Zalas Witherbark", 2, 1, 2, "", { bc = { oneof("Deal 2 damage to a random enemy, restore 3 Health to your hero, or do nothing at all", { hit(2, "rand") }, { mend(3, "fface") }, {}) } })
  A("Nimar the Slayer", 3, 2, 3, "", { trig = on("kill", { hero(2) }) })
  A("Foulbelly", 6, 4, 5, "", { eot = { oneof("Deal 2 damage to all enemy minions, or 1 damage to all friendly ones", { hit(2, "emin") }, { hit(1, "fmin") }) } })
  A("Big Samras", 3, 2, 4, "", { trig = on("heal", { up(1, 0, "self") }) })
  A("Koartul", 5, 2, 3, "", { bc = { op("destroy", "t", { what = "an enemy minion with 3 or less Attack" }) }, tgt = "esmall" })
  -- Badlands and the Searing Gorge
  A("7:XT", 3, 2, 3, "", { bc = { IF(ctrl("mechanical"), { card(1) }) } })
  A("Siege Golem", 5, 4, 5, "", { trig = on("attack", { hit(2, "eface") }) })
  A("Wep", 4, 3, 4, "", { bc = { IF(armed, { gain("windfury", "self") }) } })
  A("Wandering Swordsman", 5, 4, 3, "", { trig = on("hero", { hit(2, "randmin") }) })
  A("Rumbler", 3, 2, 4, "", { trig = on("summon", { hit(1, "eface") }, { tribe = "elemental" }) })
  A("War Golem", 4, 3, 3, "", { dr = { txt(call(1, tk("Broken War Golem", 2, 1, "INV_Misc_Gear_01", "mechanical")), "Summon a 2/1 Broken War Golem") } })
  A("Rekk'tilac", 2, 1, 3, "", { trig = on("hurt", { call(1, SPIDER) }) })
  A("Shleipnarr", 3, 3, 2, "", { trig = on("attack", { txt(mend(3, "fface"), "restore 3 Health to your hero") }) })
  A("Faulty War Golem", 3, 4, 4, "", { trig = on("start", { txt(hit(1, "self"), "deal 1 damage to this") }) })
  A("Smoldar", 4, 3, 3, "", { trig = on("espell", { hit(1, "eall") }) })
  A("Flamebringer Kelris", 5, 3, 4, "", { sp = 1, bc = { hit(1, "eall") } })
  -- Blackrock and the Burning Steppes
  A("Hematos", 6, 5, 5, "", { bc = { IF(hold("dragonkin"), { hit(2, "emin") }) } })
  A("Kazon", 4, 3, 3, "", { bc = { wup(2), hero(1) } })
  A("Gruklash", 2, 2, 2, "", { bc = { IF(armed, { gain("rush", "self") }) } })
  A("Revered Champion", 5, 3, 4, "shield", { dr = { up(1, 1, "fmin") } })
  A("Volchan", 5, 3, 5, "", { trig = on("hurt", { hit(1, "eall") }) })
  A("Malfunctioning Reaver", 3, 4, 3, "", { eot = { txt({ op = "oneof", list = { { hit(2, "rand") }, { hit(2, "self") } } }, "Deal 2 damage to a random enemy or to this") } })
  A("Hahk'Zor", 2, 1, 3, "", { bc = { IF({ k = "last", tribe = "humanoid" }, { gain("taunt", "self"), up(1, 1, "self") }) } })
  -- Blasted Lands and the Swamp of Sorrows
  A("Magronos the Unyielding", 4, 2, 6, "taunt", { bc = { hit(1, "self"), arm(3) } })
  A("Akubar the Seer", 2, 1, 2, "", { bc = { IF(cast, { card(1) }) } })
  A("Deatheye", 4, 4, 3, "", { trig = on("kill", { hit(2, "eface") }) })
  A("Grunter", 3, 3, 2, "", { bc = { IF(ctrl("beast"), { gain("charge", "self") }) } })
  A("Lost One Cook", 3, 2, 3, "", { bc = { up(1, 0, "t"), mend(2, "t") }, tgt = "fmin" })
  A("Gilmorian", 3, 2, 3, "", { trig = on("spell", { up(1, 0, "self") }) })
  A("Fingat", 2, 2, 1, "", { bc = { op("tax", nil, { n = 1 }) } })
  A("Molt Thorn", 3, 2, 2, "", { dr = { hit(1, "emin") } })
  -- Deadwind, Duskwood, Elwynn, Westfall, Redridge
  A("Naraxis", 5, 3, 4, "", { bc = { web }, tgt = "emin" }); X["Naraxis"][7].dr = { call(1, SPIDER) }
  A("Lupos", 5, 4, 3, "rush", { bc = { call(1, WOLF) }, trig = on("death", { up(1, 0, "self") }, { tribe = "beast" }) })
  A("Fedfennel", 4, 3, 4, "", { trig = on("hurt", { call(1, GNOLL) }) })
  A("The Snatcher", 6, 4, 4, "", { bc = { op("bounce", "t") }, tgt = "emin" })
  A("Foe Reaper 4000", 6, 4, 5, "", { fl = { cleave = true }, trig = on("kill", { arm(2) }) })
  A("Master Digger", 4, 3, 3, "", { dr = { tutor("minion") } })
  A("Seeker Aqualon", 4, 3, 3, "", { bc = { tutor("elemental") } })
  A("Snarlflare", 5, 4, 3, "", { dr = { hit(2, "emin") } })
  A("Dro'zem the Blasphemous", 5, 4, 4, "", { trig = on("espell", { card(1) }) })
  A("Rohh the Silent", 4, 3, 2, "stealth", { bc = { op("silence", "randmin", { text = "Silence a random enemy minion" }) } })
  A("Boulderheart", 6, 5, 5, "", { bc = { split(3) } })
  A("Ribchaser", 4, 4, 3, "", { bc = { hit(2, "t") }, tgt = "edmg" })
  -- Dun Morogh and Loch Modan
  A("Ghostfang", 5, 4, 4, "", { bc = { ice("randmin"), gain("stealth", "self") } })
  A("Jorul", 4, 3, 4, "", { trig = on("espell", { gain("stealth", "self") }) })
  A("Soboz", 4, 4, 3, "", { bc = { hit(1, "fface"), gain("rush", "self") } })
  A("Bjarn", 5, 4, 5, "", { trig = on("hurt", { mend(2, "fface") }) })
  A("Kackle", 4, 3, 3, "", { trig = on("espell", { hit(2, "eface") }) })
  A("Boss Galgosh", 5, 4, 5, "", { bc = { hit(1, "fother"), arm(4) } })
  A("Shanda the Spinner", 6, 3, 4, "", { eot = { txt(op("root", "randmin"), "web a random enemy minion: it can't attack") } })
  A("Large Loch Crocolisk", 6, 5, 5, "", { bc = { flt(op("destroy", "emin"), { maxatk = 1 }) } })
  -- The Hinterlands
  A("Doomkin", 5, 4, 5, "", { eot = { hit(1, "allo") } })
  A("Mith'rethis the Enchanter", 4, 2, 3, "", { bc = { up(1, 1, "t"), gain("rush", "t") }, tgt = "fmin" })
  A("Grimungous", 7, 5, 6, "", { bc = { hit(3) }, tgt = "emin" })
  A("Razortalon", 4, 2, 1, "", { bc = { op("destroy", "t", { flt = nil }) }, tgt = "edmg" })
  A("Zul'arek Hatefowler", 3, 2, 3, "", { trig = on("summon", { gain("charge", "it") }, { tribe = "beast" }) }); X["Zul'arek Hatefowler"][7].trig.ops[1].text = "give it Rush"; X["Zul'arek Hatefowler"][7].trig.ops[1].k = "rush"
  A("Ironback", 3, 1, 5, "", { trig = on("espell", { arm(2) }) })
  A("Witherheart the Stalker", 2, 2, 2, "", { trig = on("hero", { gain("stealth", "self") }) })
  A("Retherokk the Berserker", 3, 3, 3, "", { trig = on("hurt", { gain("windfury", "self") }) })
  -- The Plaguelands
  A("Bone Witch", 3, 2, 2, "", { trig = on("spell", { call(1, SKEL) }) })
  A("Spirit of the Damned", 2, 1, 2, "", { dr = { txt(op("silence", "randmin"), "Silence a random enemy minion") } })
  A("Baron Bloodbane", 3, 2, 3, "", { bc = { IF(ctrl("undead"), { up(1, 0, "self"), gain("lifesteal", "self") }) } })
  A("Death Knight Soulbearer", 5, 2, 5, "", { bc = { per("dead", { up(1, 0, "self") }, "Gain +1 Attack for each friendly minion that died this game (up to 4)", { max = 4 }) } })
  A("Warlord Thresh'jin", 3, 2, 3, "", { bc = { IF({ k = "hurt" }, { up(1, 0, "fother") }) } })
  A("Deathspeaker Selendre", 3, 2, 2, "", { bc = { IF(ctrl("undead"), { disc("undead") }) } })
  A("Putridius", 6, 4, 6, "taunt", { dr = { hit(1, "min"), call(1, ZOMBIE) } })
  A("Scarlet High Clerist", 5, 3, 5, "", { trig = on("heal", { hit(1, "rand") }), bc = { mend(3, "fface") } })
  A("Foulmane", 3, 3, 2, "", { bc = { IF({ k = "last", tribe = "undead" }, { gain("charge", "self") }) } })
  -- Tirisfal and Silverpine
  A("Coldrasp", 3, 2, 3, "", { trig = on("attack", { txt(op("freeze", "it"), "Freeze whatever it hit") }) })
  A("The Condemned One", 5, 4, 3, "", { dr = { txt(call(1, tk("The Condemned One", 3, 2, "Spell_Shadow_RaiseDead", "undead")), "Return once more, as a 3/2") } })
  A("Decrepit Harvester", 4, 3, 3, "", { trig = on("edeath", { up(1, 1, "self") }) })
  A("Sri'skulk", 4, 3, 3, "poison", { trig = on("summon", { gain("poison", "it") }, { tribe = "beast" }) })
  A("Muad", 5, 4, 5, "", { trig = on("summon", { up(1, 0, "it") }, { tribe = "humanoid" }) })
  A("Krethis Shadowspinner", 6, 4, 5, "poison", { bc = { webr } })
  A("Snarlmane", 6, 4, 4, "", { dr = { { op = "revive", n = 1 } } })
  -- Stranglethorn
  A("Verifonix", 3, 2, 2, "", { bc = { tutor("weapon"), arm(1) } })
  A("Roloch", 3, 2, 4, "taunt", { trig = on("kill", { coin }) })
  A("Tepolar", 6, 5, 6, "", { trig = on("hero", { up(1, 1, "self") }) })
  A("Nefaru", 3, 1, 4, "", { trig = on("spell", { mend(1, "fface"), up(1, 0, "self") }) })
  -- Wetlands
  A("Sludginn", 4, 2, 5, "", { eot = { hit(1, "randmin") } })
  A("Prince Nazjak", 3, 2, 3, "", { bc = { IF(cast, { hit(2, "randmin") }) } })
  A("Garneg Charskull", 4, 3, 3, "", { bc = { IF(hold("dragonkin"), { call(2, WHELP) }) } })
  A("Razormaw Matriarch", 4, 2, 3, "", { dr = { call(2, tk("Razormaw Hatchling", 1, 1, "Ability_Hunter_Pet_Raptor", "beast", "rush")) } })
  A("Dragonmaw Battlemaster", 3, 2, 3, "", { bc = { kin(1, 1, "humanoid") } })
  A("Carrodin", 3, 3, 2, "", { trig = on("summon", { hit(1, "randmin") }, { tribe = "beast" }) })
  A("Scargil", 2, 1, 3, "", { bc = { IF(hold("humanoid"), { up(1, 0, "self"), gain("stealth", "self") }) } })

  -- ------------------------------------------------------------------ lands that were not on the old maps
  A("Mystmane", 5, 4, 4, "stealth", { trig = on("spell", { gain("stealth", "self") }) })
  A("Tel'daeor the Stormspeaker", 6, 3, 4, "", { sp = 1, trig = on("spell", { split(2) }) })
  A("Slydris", 4, 3, 4, "", { trig = on("kill", { gain("stealth", "self"), arm(2) }) })
  A("Snapbeak the Quick", 5, 3, 3, "rush", { trig = on("attack", { coin }) })
  A("Fernfeather", 3, 2, 3, "", { bc = { call(1, EGG) } }); X["Fernfeather"][7].bc[1].text = "Summon a 0/2 Egg that hatches into a 2/1 when it dies"
  A("Mosh'gra", 4, 4, 3, "", { bc = { hit(1, "randmin"), mend(2, "fface") } })
  A("Twilight Forgemaster", 6, 4, 4, "", { bc = { IF(armed, { wup(2, 1) }, { wp(3, 2) }) } })
  A("Reginald Holmsby", 5, 4, 4, "", { bc = { hero(2) }, dr = { give("coin") } }); X["Reginald Holmsby"][7].dr[1].text = "Add a Coin to your hand"

  return X
end
