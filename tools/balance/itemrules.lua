-- Rules for every item and place card that has none made by hand -> ArcadeSignaturesItems.lua.
--     lua5.1 tools/balance/itemrules.lua            (write the file)
-- What an item is worn on gives its first effect, its name and its home the second; a place does what it is (a lake heals, a mine
-- gives Armor, a graveyard raises the dead) and calls its zone's own creatures. No two cards come out the same. The famous ones are
-- written by hand (HAND, below). The price of every effect is in V, fitted to thousands of simulated duels by tools/balance/fititems.lua.
local dir = arg[0]:match("^(.*)/tools/balance/") or "."
local D = dofile(dir .. "/tools/balance/itemrules_data.lua")
local PRICE = {}
do local f = io.open(dir .. "/tools/balance/itemprices.lua"); if f then f:close(); PRICE = dofile(dir .. "/tools/balance/itemprices.lua") end end
_G.NO_ITEM_RULES = true
local RG, B, defs = dofile(dir .. "/tools/balance/lib.lua").load(dir)
local SLOTS = RG.ARCADE_ITEM_SLOT
local floor, max, min, abs = math.floor, math.max, math.min, math.abs
local function hash(s) local h = 5381; for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end return h end
local function words(s) local t = {}; for w in s:lower():gmatch("[%a'%-]+") do t[#t + 1] = w end return t end

-- ---------------------------------------------------------------- the effects
-- each: name, code for size n, what it costs, sizes, target. (@ = one of the card's own creatures)
local function lin(a, b) return function(n) return a * n + b end end
local E = {}
local function e(id, code, v, sizes, tgt) E[id] = { id = id, code = code, v = v, sizes = sizes or { 1 }, tgt = tgt } end
-- first effects (they may choose a target)
e("bolt", "hit(%d)", lin(.8, -.4), { 2, 3, 4, 5, 6, 7, 8 }, "any")
e("smite", "hit(%d)", lin(.7, -.2), { 2, 3, 4, 5, 6, 7, 8, 9 }, "emin")
e("burn", 'hit(%d, "eface")', lin(.72, -1), { 3, 4, 5, 6, 7, 8 })
e("split", "split(%d)", lin(.9, -1.5), { 3, 4, 5, 6, 7, 8 })
e("aoe", 'hit(%d, "emin")', lin(2.8, -1.7), { 1, 2, 3 })
e("quake", 'hit(%d, "min")', lin(1.5, -.2), { 1, 2, 3, 4, 5 })
e("randhit", 'hit(%d, "randmin")', lin(.6, -.2), { 2, 3, 4, 5, 6 })
e("heal", "mend(%d)", lin(.26, -.4), { 4, 5, 6, 7, 8, 9, 10, 12 }, "friend")
e("healhero", 'mend(%d, "fface")', lin(.24, -.3), { 4, 5, 6, 7, 8, 9, 10, 12 })
e("healall", 'mend(%d, "fall")', lin(.4, -.9), { 3, 4, 5, 6, 7, 8 })
e("armor", "arm(%d)", lin(.34, -.1), { 3, 4, 5, 6, 7, 8, 9, 10 })
e("draw", "card(%d)", function(n) return ({ .5, 1.5, 3.1 })[n] end, { 1, 2, 3 })
e("disc_s", 'disc("spell")', lin(0, .8)); e("disc_m", 'disc("minion")', lin(0, .8)); e("disc_c", 'disc("class")', lin(0, .8)); e("disc_w", 'disc("weapon")', lin(0, .8))
e("up11", "up(%d, %d)", lin(1.15, 0), { 1, 2, 3, 4, 5 }, "fmin")
e("upa", "up(%d, 1)", lin(.7, -.2), { 2, 3, 4, 5, 6 }, "fmin")
e("uph", "up(1, %d)", lin(.55, .1), { 2, 3, 4, 5, 6 }, "fmin")
e("upt", 'up(1, %d), gain("taunt")', lin(.6, .3), { 2, 3, 4, 5 }, "fmin")
e("ups", 'up(%d, %d), gain("shield")', lin(1.15, 1.1), { 1, 2, 3 }, "fmin")
e("upl", 'up(%d, %d), gain("lifesteal")', lin(1.15, .8), { 1, 2, 3 }, "fmin")
e("upw", 'up(%d, 0), gain("windfury")', lin(.6, 1.2), { 1, 2, 3 }, "fmin")
e("upr", 'up(%d, 0), gain("rush")', lin(.55, .6), { 1, 2, 3, 4 }, "fmin")
e("upc", 'up(%d, 0), gain("charge")', lin(.6, .5), { 1, 2, 3 }, "fmin")
e("upst", 'up(%d, %d), gain("stealth")', lin(1.1, .4), { 1, 2, 3 }, "fmin")
e("upp", 'up(1, %d), gain("poison")', lin(.5, 1), { 1, 2, 3 }, "fmin")
e("upall", 'up(%d, %d, "fmin")', lin(2.7, -.8), { 1, 2 })
e("upalla", 'up(%d, 0, "fmin")', lin(1.5, 0), { 1, 2 })
e("upallh", 'up(0, %d, "fmin")', lin(1.1, 0), { 1, 2, 3 })
e("shieldone", 'gain("shield")', lin(0, 1.1), nil, "fmin")
e("disarm", "disarm", lin(0, .6)); e("silence", 'op("silence", "t")', lin(0, .7), nil, "min"); e("silall", 'op("silence", "emin")', lin(0, 2.4))
e("killsmall", 'op("destroy", "t")', lin(0, 3.8), nil, "esmall"); e("killbig", 'op("destroy", "t")', lin(0, 3.8), nil, "ebig"); e("kill", 'op("destroy", "t")', lin(0, 5.5), nil, "emin"); e("killhurt", 'op("destroy", "t")', lin(0, 3), nil, "edmg"); e("killrand", 'op("destroy", "randmin")', lin(0, 4.6))
e("bounce", 'op("bounce", "t")', lin(0, 3.4), nil, "emin"); e("bouncer", 'op("bounce", "randmin")', lin(0, 2.6)); e("fetch", 'op("bounce", "t")', lin(0, .8), nil, "fmin")
e("web", "web", lin(0, 3), nil, "emin"); e("webr", "webr", lin(0, 2.4))
e("ice", 'ice("t")', lin(0, .8), nil, "enemy"); e("iceall", 'ice("emin")', lin(0, 2.3)); e("icer", 'ice("randmin")', lin(0, .7))
e("sheep", "sheep", lin(0, 4.8), nil, "emin"); e("copy", 'op("copyhand", "t")', lin(0, 1.6), nil, "fmin")
e("revive", 'op("revive", nil, { n = %d })', lin(1.9, .2), { 1, 2, 3 })
e("sp", 'op("gainsp", nil, { n = 1 })', lin(0, 1.2)); e("tax", "tax(%d)", lin(.5, .2), { 1, 2 })
e("call11", "call(%d, @(1, 1))", lin(1, -.1), { 1, 2, 3, 4, 5 }); e("call21", "call(%d, @(2, 1))", lin(1.4, -.1), { 1, 2, 3 }); e("call12", "call(%d, @(1, 2))", lin(1.3, -.1), { 1, 2, 3 }); e("call22", "call(%d, @(2, 2))", lin(1.85, -.1), { 1, 2, 3 }); e("call32", "call(%d, @(3, 2))", lin(2.4, -.1), { 1, 2 }); e("call33", "call(%d, @(3, 3))", lin(2.9, -.1), { 1, 2 }); e("call44", "call(1, @(4, 4))", lin(0, 3.8))
e("guard", 'call(%d, @(1, 2, "taunt"))', lin(1.6, -.1), { 1, 2, 3 }); e("guard2", 'call(%d, @(2, 3, "taunt"))', lin(2.6, -.1), { 1, 2 }); e("rushers", 'call(%d, @(2, 1, "rush"))', lin(1.9, -.1), { 1, 2, 3 }); e("sneak", 'call(%d, @(2, 1, "stealth"))', lin(1.7, -.1), { 1, 2, 3 })
e("herop", "hero(%d)", lin(.5, 0), { 1, 2, 3, 4 }); e("wup", "wup(1)", lin(0, .8)); e("wup11", "wup(1, 1)", lin(0, 1.5)); e("less", "less(%d)", lin(.8, -.2), { 1, 2 }); e("mana", "mana(%d)", lin(.7, -.4), { 1, 2 }); e("coin", "coin", lin(0, .7))
e("pick", 'wp(%d, 2, "@W")', lin(1.4, -.2), { 1, 2, 3 }); e("armorhit", 'op("armordmg", "t")', lin(0, 1.8), nil, "emin"); e("taketwo", 'hit(2, "fface"), card(2)', lin(0, .9))
-- second effects (never a target of their own)
e("r_face", 'hit(%d, "eface")', lin(.55, -.1), { 1, 2, 3 }); e("r_rand", 'hit(%d, "rand")', lin(.6, -.1), { 1, 2, 3 }); e("r_min", 'hit(%d, "randmin")', lin(.55, 0), { 1, 2, 3 }); e("r_aoe", 'hit(1, "emin")', lin(0, 1.3)); e("r_all", 'hit(1, "min")', lin(0, .9)); e("r_split", "split(%d)", lin(.65, 0), { 2, 3 })
e("r_ice", 'ice("randmin")', lin(0, .7)); e("r_iceall", 'ice("emin")', lin(0, 2)); e("r_heal", 'mend(%d, "fface")', lin(.22, -.1), { 2, 3, 4, 5 }); e("r_healall", 'mend(%d, "fall")', lin(.35, -.2), { 1, 2, 3 }); e("r_arm", "arm(%d)", lin(.3, 0), { 1, 2, 3, 4, 5 })
e("r_draw", "card(1)", lin(0, .8)); e("r_less", "less(1)", lin(0, .6)); e("r_disc", 'disc("spell")', lin(0, 1)); e("r_discm", 'disc("minion")', lin(0, 1)); e("r_coin", "coin", lin(0, .8)); e("r_sp", 'op("gainsp", nil, { n = 1 })', lin(0, 1.2)); e("r_tax", "tax(1)", lin(0, .6))
e("r_call11", "call(1, @(1, 1))", lin(0, .9)); e("r_call21", "call(1, @(2, 1))", lin(0, 1.2)); e("r_call22", "call(1, @(2, 2))", lin(0, 1.7)); e("r_call2", "call(2, @(1, 1))", lin(0, 1.8)); e("r_guard", 'call(1, @(1, 2, "taunt"))', lin(0, 1.4))
e("r_hero", "hero(%d)", lin(.45, .1), { 1, 2, 3 }); e("r_wup", "wup(1)", lin(0, .7)); e("r_upalla", 'up(1, 0, "fmin")', lin(0, 1.4)); e("r_upallh", 'up(0, 1, "fmin")', lin(0, 1)); e("r_web", "webr", lin(0, 2.2)); e("r_revive", 'op("revive", nil, { n = 1 })', lin(0, 1.9)); e("r_pay", 'hit(%d, "fface")', lin(-.35, 0), { 1, 2, 3 }); e("r_disarm", "disarm", lin(0, .5))
e("r_beast", 'tutor("beast")', lin(0, .6)); e("r_undead", 'tutor("undead")', lin(0, .6)); e("r_demon", 'tutor("demon")', lin(0, .6)); e("r_drake", 'tutor("dragonkin")', lin(0, .6)); e("r_mech", 'tutor("mechanical")', lin(0, .6)); e("r_elem", 'tutor("elemental")', lin(0, .6)); e("r_man", 'tutor("humanoid")', lin(0, .6))
local function when(id, cond, inner, v) e(id, "IF(" .. cond .. ", { " .. inner .. " })", lin(0, v)) end
when("i_drake", 'hold("dragonkin")', "card(1)", .35); when("i_drakehit", 'hold("dragonkin")', 'hit(3, "eface")', .6); when("i_beast", 'ctrl("beast")', "card(1)", .45); when("i_beastup", 'ctrl("beast")', 'up(1, 1, "ftribe", "beast")', .5); when("i_dead", 'ctrl("undead")', 'hit(2, "rand")', .5); when("i_deadc", 'ctrl("undead")', "card(1)", .4)
when("i_demon", 'ctrl("demon")', 'hit(3, "eface")', .5); when("i_mech", 'ctrl("mechanical")', "split(3)", .5); when("i_elem", 'last("elemental")', "card(1)", .4); when("i_armed", "armed", "wup(1)", .5); when("i_armedd", "armed", "card(1)", .6); when("i_armor", "armored", 'hit(2, "rand")', .7); when("i_armord", "armored", "card(1)", .5); when("i_hurt", "hurt", "arm(4)", .8); when("i_hurth", "hurt", 'mend(4, "fface")', .7); when("i_cast", "cast", "card(1)", .4); when("i_casth", "cast", 'hit(2, "rand")', .6); when("i_man", 'ctrl("humanoid")', 'up(1, 1, "ftribe", "humanoid")', .7)
-- the second effects of each kind of thing
local FLAVOR = {
  fire = "r_face r_rand r_aoe r_all i_elem r_elem", frost = "r_ice r_iceall r_arm i_casth r_elem", poison = "r_min r_web r_pay r_aoe i_beast", blood = "r_pay i_hurt i_hurth r_hero r_heal", holy = "r_healall r_heal r_upallh r_guard", storm = "r_split r_rand r_less i_elem i_casth",
  speed = "r_less r_draw r_hero", death = "r_call11 r_undead i_dead i_deadc r_revive r_call21 r_call2", shadow = "r_face r_heal r_draw r_pay r_disc r_min", arcane = "r_draw r_disc i_cast r_sp r_less r_tax i_casth", stone = "r_arm i_armor i_armord r_guard r_upallh", dragon = "i_drake i_drakehit r_drake r_call11 r_face", beast = "r_beast i_beast i_beastup r_call11 r_call21 r_hero", demon = "r_demon i_demon r_call11 r_pay", mech = "r_mech i_mech r_call11 r_split r_disc",
  nature = "r_heal r_healall r_web r_call11 r_upallh r_elem", command = "r_call11 r_call2 r_upalla i_man r_man r_guard r_discm", rogue = "r_disarm r_less r_coin i_armedd r_min r_hero r_draw", brute = "r_hero r_min r_all r_wup i_hurt", luck = "r_coin r_discm r_draw r_disc r_less", war = "r_wup i_armed r_arm r_hero r_upalla r_man", swarm = "r_call2 r_call11 r_min r_beast i_beastup",
}
local PRIMARY = {   -- what each piece of gear does
  head = "disc_s disc_m disc_c silence silall draw sp tax fetch healall web", neck = "heal draw disc_m healhero upl upall copy disc_s ups", shoulder = "upall upa up11 upt upalla guard call22", chest = "armor uph upt ups upallh healhero shieldone guard2", waist = "healhero armor up11 herop heal upallh wup11", legs = "upr upc armor quake up11 call22 rushers web",
  feet = "upr upc draw bouncer fetch less upst bounce ice", wrist = "disarm smite split herop wup randhit burn armor ice", hands = "smite bolt herop killsmall randhit wup11 killhurt disarm bouncer web split", finger = "upall less copy mana disc_c up11 upl draw burn upw", trinket = "split revive aoe draw iceall upallh sheep kill healall burn quake killrand", shield = "armor guard guard2 upt armorhit upallh ups",
  back = "upst draw sneak bounce bouncer iceall less webr fetch", held = "aoe draw disc_s sp split revive silall iceall bolt kill disc_c tax",
}
local LAND = {   -- what each kind of place does
  water = "healall heal healhero draw fetch", mine = "armor pick wup11 disc_w call11 quake", grave = "revive call12 call21 call11 call22 kill", sea = "bouncer bounce iceall ice call21 split", keep = "guard guard2 armor upt upallh", ruin = "disc_s draw disc_c sp silence disc_m tax", farm = "healall healhero up11 heal call11 uph", cave = "sneak upst call21 call22 killsmall call32", wood = "web webr upallh call12 up11 call22 healall", camp = "call11 call21 call22 rushers upalla wup11 call33 call32",
  town = "call11 draw heal disc_m upall healhero call12", peak = "quake armor bolt smite call33 randhit split", swamp = "web webr silence quake killsmall sheep upp", dry = "aoe quake burn killhurt split", road = "less upc draw upr mana rushers", portal = "call33 call22 disc_m killrand call21 taketwo", magic = "sp disc_s silall aoe draw", city = "draw disc_c call11 upall disc_m", inn = "heal healall up11 draw taketwo", fire = "aoe burn bolt split quake", battle = "quake revive kill aoe killhurt upalla", holy = "ups healall shieldone upallh healhero", storm = "split bolt upw aoe less", hive = "call11 upp call21 aoe webr",
}
local TOOL = { mine = "Pickaxe" }
-- a weapon's second line
local W = {}
local function w(id, code, v, sizes, tgt) W[id] = { id = "w_" .. id, code = code, v = v, sizes = sizes or { 1 }, tgt = tgt } end
w("rand", 'hit = { hit(%d, "rand") }', lin(1, .1), { 1, 2 }); w("face", 'hit = { hit(%d, "eface") }', lin(.9, .1), { 1, 2 }); w("aoe1", 'hit = { hit(1, "emin") }', lin(0, 2.4)); w("bcaoe", 'bc = { hit(%d, "emin") }', lin(1.6, -.2), { 1, 2 }); w("bcface", 'bc = { hit(%d, "eface") }', lin(.6, 0), { 2, 3, 4 }); w("bcrand", 'bc = { hit(%d, "randmin") }', lin(.6, .1), { 2, 3, 4 })
w("iceit", 'hit = { ice("it") }', lin(0, 1)); w("bcice", 'bc = { ice("randmin") }', lin(0, .8)); w("bciceall", 'bc = { ice("emin") }', lin(0, 2)); w("poison", 'kw = K("poison")', lin(0, 2)); w("minhit", 'hit = { hit(%d, "randmin") }', lin(1, .1), { 1, 2 }); w("bcweb", "bc = { webr }", lin(0, 2.2)); w("steal", 'kw = K("lifesteal")', lin(0, 1.6)); w("bcpay", 'bc = { hit(%d, "fface") }', lin(-.35, 0), { 2, 3, 4 }); w("hurt", 'bc = { IF(hurt, { wup(1, 1) }) }', lin(0, .9)); w("killheal", 'hit = { mend(%d, "fface") }', lin(.45, 0), { 2, 3 })
w("healall", 'hit = { mend(%d, "fall") }', lin(.6, 0), { 1, 2, 3 }); w("bcheal", 'bc = { mend(%d, "fface") }', lin(.22, 0), { 3, 4, 5, 6 }); w("bcshield", 'bc = { gain("shield", "fmin") }', lin(0, 2)); w("split", "hit = { split(%d) }", lin(.8, 0), { 2, 3 }); w("bcsplit", "bc = { split(%d) }", lin(.7, 0), { 2, 3, 4 }); w("wind", 'kw = K("windfury")', lin(0, 2.4)); w("spell", 'trig = on("spell", { hit(%d, "rand") })', lin(1.1, 0), { 1, 2 }); w("spellup", 'trig = on("spell", { wup(1) })', lin(0, 1.6)); w("spellarm", 'trig = on("spell", { arm(%d) })', lin(.5, 0), { 1, 2 }); w("drdraw", "dr = { card(1) }", lin(0, .8)); w("bcdisc", 'bc = { disc("spell") }', lin(0, .9)); w("bcsp", 'bc = { op("gainsp", nil, { n = 1 }) }', lin(0, 1.2))
w("arm", "hit = { arm(%d) }", lin(.5, 0), { 1, 2, 3 }); w("bcarm", "bc = { arm(%d) }", lin(.32, 0), { 2, 3, 4, 5, 6 }); w("ifarm", "bc = { IF(armored, { wup(1, 1) }) }", lin(0, .9)); w("vsdrake", 'vs = "dragonkin"', lin(0, .3)); w("vsdead", 'vs = "undead"', lin(0, .4)); w("vsbeast", 'vs = "beast"', lin(0, .5)); w("vsdemon", 'vs = "demon"', lin(0, .3)); w("vsman", 'vs = "humanoid"', lin(0, .6)); w("vselem", 'vs = "elemental"', lin(0, .3)); w("drake", 'bc = { IF(hold("dragonkin"), { wup(1, 1) }) }', lin(0, .6)); w("drakehit", 'bc = { IF(hold("dragonkin"), { hit(3, "eface") }) }', lin(0, .6))
w("dr22", "dr = { call(1, @(2, 2)) }", lin(0, 1.4)); w("dr11", "dr = { call(%d, @(1, 1)) }", lin(.8, 0), { 2, 3 }); w("dr33", "dr = { call(1, @(3, 3)) }", lin(0, 2)); w("bc11", "bc = { call(%d, @(1, 1)) }", lin(1, 0), { 1, 2 }); w("bc21", "bc = { call(1, @(2, 1)) }", lin(0, 1.3)); w("hit11", "hit = { call(1, @(1, 1)) }", lin(0, 1.8)); w("beast", 'bc = { tutor("beast") }', lin(0, .6)); w("undead", 'bc = { tutor("undead") }', lin(0, .6)); w("man", 'bc = { tutor("humanoid") }', lin(0, .6)); w("demonp", 'dr = { hit(3, "eface") }', lin(0, 1)); w("draoe", 'dr = { hit(%d, "emin") }', lin(1.3, 0), { 1, 2 })
w("rally", 'bc = { up(1, 1, "fmin") }', lin(0, 1.8)); w("rallya", 'bc = { up(1, 0, "fmin") }', lin(0, 1.3)); w("hitrally", 'hit = { up(1, 0, "fmin") }', lin(0, 1.9)); w("combo", "combo = { hit(%d) }", lin(.7, .1), { 2, 3 }, "any"); w("combod", "combo = { card(1) }", lin(0, .7)); w("combow", "combo = { wup(1) }", lin(0, .7)); w("bcdisarm", "bc = { disarm }", lin(0, .5)); w("coin", "bc = { coin }", lin(0, .7)); w("bcmin", "bc = { hit(%d) }", lin(.65, .2), { 2, 3, 4 }, "emin"); w("cleave", 'bc = { hit(1, "min") }', lin(0, .8)); w("hithero", 'bc = { hero(2) }', lin(0, .7)); w("bcdraw", "bc = { card(1) }", lin(0, .8)); w("dcoin", "dr = { coin }", lin(0, .6)); w("less", "bc = { less(1) }", lin(0, .6)); w("hurtmin", 'bc = { op("destroy", "t") }', lin(0, 2.6), nil, "edmg"); w("bcwebt", "bc = { web }", lin(0, 2.6), nil, "emin")
local WFLAVOR = {
  fire = "rand face bcaoe bcface draoe", frost = "iceit bcice bciceall", poison = "poison minhit bcweb bcrand", blood = "steal bcpay hurt killheal", holy = "healall bcheal bcshield vsdead vsdemon", storm = "split bcsplit wind", speed = "wind less combow", death = "dr22 dr11 undead bc11 dr33 vsdead", shadow = "steal drdraw demonp bcpay", arcane = "spell spellup spellarm drdraw bcdisc bcsp", stone = "arm bcarm ifarm vselem", dragon = "drake drakehit vsdrake", beast = "vsbeast beast bc21 dr22", demon = "vsdemon demonp bcpay", mech = "split bcsplit dr11", nature = "healall bcweb killheal bcheal", command = "rally rallya man bc11 hitrally vsman", rogue = "combo combod combow bcdisarm hurtmin", brute = "bcmin cleave hithero aoe1", luck = "coin dcoin bcdraw drdraw", war = "bcarm bcmin rallya hithero bcdraw arm", swarm = "hit11 bc11 dr11 poison minhit",
}
local WKIND = { { "dagger knife dirk shiv shank shanker pugio kingsfall dagger stinger sting fang razor athame spike stylus", "rogue poison" }, { "axe cleaver reaver hatchet halberd handaxe doomsaw sunderer slicer", "brute blood" }, { "mace hammer maul club bludgeon crusher pulverizer demolisher punisher mace pummeler scepter warhammer rockpounder", "stone brute" }, { "staff stave spire branch wand rod stick stylus spellblade mageblade", "arcane" }, { "sword claymore blade greatsword longsword quickblade swiftblade scimitar saber slavemaker", "command war rogue" }, { "claw fist hand paws knuckles thigh arm leg", "beast speed" }, { "glaive pig harpoon spear lance sticker steeper sweeper", "brute war" }, { "gun rifle musket cannon blunderbuss bow recurve crossbow repeater bullseye soulstring shooter", "rogue war" } }
local RANGED = " " .. "Ashjre'thul, Crossbow of Smiting|Grand Marshal's Bullseye|Grand Marshal's Hand Cannon|Grand Marshal's Repeater|High Warlord's Crossbow|High Warlord's Recurve|High Warlord's Street Sweeper|Huhuran's Stinger|Larvae of the Great Worm|Blessed Qiraji Musket|Nerubian Slavemaker|Soulstring|Toxin Injector|Megashot Rifle|Nightstalker Bow|Venomstrike|Glass Shooter|Firebelcher|Galgann's Fireblaster|Golemsight Long Gun|Gravespike Repeater|Deep Jungle Rifle|Frosty Blunderbuss" .. "|"

-- ---------------------------------------------------------------- what a card says
local S = {}   -- the file's words, run here too
local captured
do
  local src = {}
  src[#src + 1] = [[
local _, RG = ...
local hands = RG.ARCADE_SIGNATURES
function RG.ARCADE_SIGNATURES(h)
  local X = hands and hands(h) or {}
  local hit, mend, gain, card, arm, call, ice, T, IF = h.dmg, h.heal, h.kw, h.draw, h.armor, h.summon, h.freeze, h.T, h.IF
  local function K(s) if not s or s == "" then return nil end local t = {}; for k in s:gmatch("%a+") do t[k] = true end return t end
  local function up(a, hp, at, tribe) local o = h.buff(a, hp, at); o.tribe = tribe; return o end
  local function op(n, at, e) local o = { op = n, at = at }; for x, v in pairs(e or {}) do o[x] = v end return o end
  local function wp(a, d, name) return { op = "weapon", a = a, d = d, name = name } end
  local function on(ev, ops) return { ev = ev, ops = ops } end
  local function split(n) return { op = "split", n = n } end
  local function disc(p) return { op = "discover", pool = p } end
  local function less(n) return { op = "discount", n = n } end
  local function tax(n) return { op = "tax", n = n } end
  local function tutor(p) return { op = "tutor", pool = p } end
  local function wup(a, d) return { op = "wbuff", a = a, d = d or 0 } end
  local function hero(a) return { op = "hero", a = a } end
  local function mana(n) return { op = "mana", n = n } end
  local coin = { op = "give", key = "coin", n = 1, text = "Add a Coin to your hand" }
  local web, webr, disarm = op("root", "t"), op("root", "randmin"), op("disarm", "none")
  local sheep = { op = "transform", at = "t", tok = { name = "Sheep", atk = 1, hp = 1, icon = "Spell_Nature_Polymorph", token = true, tribe = "beast" } }
  local function hold(t) return { k = "hold", tribe = t } end
  local function ctrl(t) return { k = "ctrl", tribe = t } end
  local function last(t) return { k = "last", tribe = t } end
  local armed, hurt, cast, armored = { k = "weapon" }, { k = "hurt" }, { k = "spell" }, { k = "armor" }
  -- S(name, cost, effects, target)   W(name, cost, attack, durability, extra)
  local function S(n, c, ops, tgt) if not X[n] then X[n] = { "s", c, ops, tgt } end end
  local function W(n, c, a, d, e) if not X[n] then X[n] = { "w", c, a, d, e or {} } end end
  -- the creatures these cards call
  local WHO = {
]]
  for n, x in pairs(D.WHO) do D.WHO[n].n = n end
  local ns = {}; for n in pairs(D.WHO) do ns[#ns + 1] = n end; table.sort(ns)
  for _, n in ipairs(ns) do src[#src + 1] = string.format("    [%q] = { %q, %q },\n", n, D.WHO[n][1], D.WHO[n][2]) end
  src[#src + 1] = "  }\n  local function z(n, a, hp, k) return T(n, a, hp, WHO[n][1], WHO[n][2], K(k)) end\n"
  S.head = table.concat(src)
end
local function shape(kind, code, tgt)   -- the playable card a line of code makes
  local f = assert(loadstring(S.head .. "  X = {}\n" .. code .. "\n  return X\nend\n"))
  local R2 = { }; f("Waypath", R2)
  local X = R2.ARCADE_SIGNATURES(captured)
  local _, x = next(X); return B.fromDesign(x)
end
captured = B.HELPERS
-- (thousands of tries: the effects are made once each and put together)
local cache = {}
local function made(code, tgt, weapon)
  local k = code .. "|" .. (tgt or "") .. (weapon or "")
  if not cache[k] then
    cache[k] = weapon and shape("w", string.format('W("x", 1, 1, 1, { %s%s })', code, tgt and (', tgt = "' .. tgt .. '"') or "")) or shape("s", string.format('S("x", 1, { %s }, %s)', code, tgt and ('"' .. tgt .. '"') or "nil"))
  end
  return cache[k]
end
local function price(id, x, n) local p = PRICE[id] or 0; return x.v(n) + p end
local function put(code, n, who, tool)
  code = code:gsub("%%d", tostring(n)):gsub("@W", tool or "Pickaxe")
  return (code:gsub("@%(", 'z("' .. (who or "Militia") .. '", '))
end

-- ---------------------------------------------------------------- the famous ones, by hand (kind, cost, code, target)
local HAND = dofile(dir .. "/tools/balance/itemrules_hand.lua")

-- ---------------------------------------------------------------- choosing
local used, usedPair = {}, {}
local todo = {}
do
  local hand = RG.ARCADE_SIGNATURES and RG.ARCADE_SIGNATURES(captured) or {}
  for i, c in ipairs(RG.ARCADE_DATA) do
    local key = c[9] or c[2]
    local cc = { id = i, kind = c[1], name = c[2], tier = c[3], ref = c[4], text = c[5], dun = c[6], field = c[7], bound = c[8], key = c[9] }
    local d = B.derive(cc)
    if (c[1] == 1 or c[1] == 3) and not hand[key] and not d.mythic and not d.hclass then todo[#todo + 1] = { cc = cc, key = key, d = d }
    elseif c[1] ~= 2 then used[B.describe(d)] = key end
  end
end
table.sort(todo, function(a, b) local ha, hb = HAND[a.key] and 1 or 0, HAND[b.key] and 1 or 0; if ha ~= hb then return ha > hb end if (a.cc.tier or 1) ~= (b.cc.tier or 1) then return (a.cc.tier or 1) > (b.cc.tier or 1) end return a.key < b.key end)
local function flavors(c, weapon)
  local out, seen = {}, {}
  local function add(l) for f in (l or ""):gmatch("%a+") do if not seen[f] then seen[f] = true; out[#out + 1] = f end end end
  local ws = words(c.name)
  for _, row in ipairs(D.WORDS) do
    for k in row[1]:gmatch("%S+") do for _, x in ipairs(ws) do if x == k or (#k >= 5 and x:sub(1, #k) == k) then add(row[2]) end end end
  end
  local named = #out
  if weapon then
    for _, row in ipairs(WKIND) do for k in row[1]:gmatch("%S+") do for _, x in ipairs(ws) do if x == k or (#k >= 4 and x:sub(-#k) == k) then add(row[2]) end end end end
  end
  local home = c.dun or (RG.ARCADE_ITEM_HOME or {})[c.ref]
  add(D.HOME[home or ""] and D.HOME[home][1])
  if #out == 0 then add("luck war") end
  return out, named, D.HOME[home or ""] and D.HOME[home][2] or "Militia"
end
local function landKind(name)
  if D.PLACE[name] then return D.PLACE[name] end
  local ws = words(name)
  for _, row in ipairs(D.KIND) do for k in row[1]:gmatch("%S+") do for _, x in ipairs(ws) do if x == k or (#k >= 5 and x:sub(-#k) == k) then return row[2] end end end end
  return "camp"
end
local out, stats, kinds, MAXLEN = {}, {}, {}, 92
local function wantCost(t)
  local r, tier, k = hash(t.key .. "?cost") % 100, t.cc.tier or 1, t.cc.kind
  if k == 1 and tier >= 4 then return ({ 2, 3, 3, 4, 4, 5, 5, 6, 6, 7 })[1 + r % 10] end
  if k == 1 and tier == 2 then return ({ 1, 1, 2, 2, 3, 3, 4, 4, 5, 6 })[1 + r % 10] end
  if k == 1 then return ({ 0, 1, 1, 1, 2, 2, 2, 3, 3, 4 })[1 + r % 10] end
  return tier >= 2 and ({ 2, 3, 3, 4, 4, 5, 5, 6, 6, 7 })[1 + r % 10] or ({ 0, 1, 1, 1, 2, 2, 2, 3, 3, 4 })[1 + r % 10]
end
-- (no card of the wanted cost left unsaid: one mana less, and so on)
local function consider(best, score, rec) if not best or score < best.score then rec.score = score; return rec end return best end
local function rule(t, want)
  local c = t.cc
  local h = HAND[t.key]
  local best
  if h then
    if h[1] == "w" then best = { cost = h[2], code = string.format("W(%q, %d, %d, %d%s)", t.key, h[2], h[3], h[4], h[5] and (", { " .. h[5] .. " }") or "") }
    else best = { cost = h[2], code = string.format("S(%q, %d, { %s }%s)", t.key, h[2], h[3], h[4] and (', "' .. h[4] .. '"') or "") } end
    best.text = B.describe(shape(nil, best.code)); best.p, best.r = "hand", "hand"
    assert(not used[best.text], t.key .. " says the same as " .. tostring(used[best.text]) .. ": " .. best.text)
  elseif c.kind == 1 and SLOTS[c.name] == "weapon" then
    local fl, named, who = flavors(c, true)
    local ranged = RANGED:find("[ |]" .. c.name:gsub("%p", "%%%0") .. "|") ~= nil
    for cost = max(1, want - 2), want + 2 do
      for a = 1, 6 do for dur = 2, 4 do
        local body = .42 * a * dur + .3 * a + (PRICE["stat" .. a .. "/" .. dur] or 0) + (ranged and .5 or 0)
        if body <= cost + .6 then
          for fi, f in ipairs(fl) do
            for id in WFLAVOR[f]:gmatch("%S+") do
              local x = W[id]
              for _, n in ipairs(x.sizes) do
                local v = body + price(x.id, x, n) * ((x.code:find("^hit") or x.code:find("^kw")) and (.5 + dur / 4) or 1) + (PRICE.weapon or -.1)
                if abs(v - cost) <= .35 then
                  local code = put(x.code, n, who)
                  local e2 = code .. (x.tgt and (', tgt = "' .. x.tgt .. '"') or "") .. (ranged and ", ranged = true" or "")
                  local d = made(e2, nil, "w"); d.atk, d.dur = a, dur; d.ops[1].a, d.ops[1].d = a, dur
                  local text = B.describe(d)
                  if not used[text] and #text <= (ranged and 104 or MAXLEN) then
                    local s = abs(cost - want) * 1.3 + (fi - 1) * (fi <= named and .25 or .55) + (usedPair[id] or 0) * .12 + abs(v - cost) + (a >= 5 and 1 or 0) + (hash(t.key .. text) % 100) / 80
                    best = consider(best, s, { cost = cost, text = text, p = "weapon", r = x.id, stat = a .. "/" .. dur, code = string.format("W(%q, %d, %d, %d, { %s })", t.key, cost, a, dur, e2) })
                  end
                end
              end
            end
          end
        end
      end end
    end
    if best then usedPair[best.r:sub(3)] = (usedPair[best.r:sub(3)] or 0) + 1 end
  else
    local fl, named, who, prim, whos, tool
    if c.kind == 1 then
      fl, named, who = flavors(c); prim = PRIMARY[SLOTS[c.name] or "trinket"]; whos = { who }
      if not SLOTS[c.name] then prim = PRIMARY.trinket end
    else
      local zone = (c.text or ""):match("Found in (.+)$") or c.field or "Elwynn Forest"
      local Z = D.ZONE[zone]; if not Z then io.stderr:write("no zone: " .. t.key .. " / " .. zone .. "\n"); Z = D.ZONE["Elwynn Forest"] end
      local k = landKind(c.name); kinds[k] = kinds[k] or {}; table.insert(kinds[k], c.name)
      fl = {}; for f in Z[1]:gmatch("%a+") do fl[#fl + 1] = f end; named = 1; prim = LAND[k]; whos = { Z[2], Z[3], Z[4], Z[5] }; tool = TOOL[k]
      if k == "grave" then table.insert(whos, 1, "Ghost"); table.insert(whos, 1, "Skeleton") elseif k == "sea" then table.insert(whos, "Shark"); table.insert(whos, "Crab") elseif k == "wood" then table.insert(whos, "Sapling") elseif k == "fire" then table.insert(whos, 1, "Ember") elseif k == "keep" then table.insert(whos, 1, "Guard") elseif k == "farm" then whos = { "Scarecrow", "Militia" } elseif k == "hive" then whos = { "Silithid" } elseif k == "town" and not (zone == "Durotar" or zone == "The Barrens" or zone == "Mulgore") then table.insert(whos, 1, "Militia") end
      if D.FOLK[c.name] then table.insert(whos, 1, D.FOLK[c.name]) end
    end
    for wi, wh in ipairs(whos) do
      local pi = 0
      for pid in prim:gmatch("%S+") do
        local p = E[pid]; pi = pi + 1
        if wi == 1 or p.code:find("@") then
          for _, n in ipairs(p.sizes) do
            local pv = price(pid, p, n)
            if pv <= want + 1.6 then
              local pc = put(p.code, n, wh, tool)
              for fi = 0, #fl do
                for id in (fi == 0 and "none" or FLAVOR[fl[fi]]):gmatch("%S+") do
                  local x = E[id]
                  local dull = id ~= "none" and (p.code:gsub("%%d", "1"):gsub(",.*", "") == x.code:gsub("%%d", "1"):gsub(",.*", "") or (pid == "draw" and id:find("draw")) or (pid:find("^disc") and id:find("^r_disc")) or (pid:find("^call") or pid:find("guard") or pid == "sneak" or pid == "rushers") and (id:find("call") or id:find("guard")) or (pid:find("^ice") and id:find("ice")) or (pid:find("^web") and id == "r_web") or (pid == "taketwo" and id == "r_pay") or (pid:find("^heal") and id:find("heal")) or (pid == "armor" and id == "i_hurt") or (pid:find("^heal") and id == "r_pay") or (pid:find("^upall") and id:find("^r_upall")) or (pid == "burn" and id == "r_face") or (pid:find("^up") and pid ~= "upp" and id == "i_beastup") or (pid == "randhit" and id == "r_min") or (pid == "split" and id == "r_split") or (pid == "pick" and id == "r_hero") or (pid:find("^kill") and id == "r_min") or (pid == "less" and id:find("less")) or (pid == "revive" and id == "r_revive") or (pid == "sp" and id == "r_sp") or (pid == "tax" and id == "r_tax") or (pid == "disarm" and id == "r_disarm") or (pid:find("^wup") and id == "i_armed") or (pid == "herop" and id == "r_hero"))
                  if not dull then
                    for _, m in ipairs(x and x.sizes or { 0 }) do
                      local v = pv + (x and price(id, x, m) or 0) + (PRICE.spell or 0)
                      for cost = max(0, want - 1), want + 1 do
                        if abs(v - cost) <= .32 then
                          local code = pc .. (x and (", " .. put(x.code, m, wh)) or "")
                          local text = B.describe(made(code, p.tgt))
                          if not used[text] and #text <= MAXLEN then
                            local pk = pid .. "+" .. id
                            local s = abs(cost - want) * .9 + (fi == 0 and (c.kind == 3 and (c.tier or 1) == 1 and .9 or 1.6) or (fi - 1) * (fi <= named and .2 or .5)) + (pi - 1) * .06 + (wi - 1) * .15 + (usedPair[pk] or 0) * .8 + (usedPair[pid .. (c.kind)] or 0) * .035 + abs(v - cost) + (hash(t.key .. text) % 100) / 70
                            best = consider(best, s, { cost = cost, text = text, p = pid, r = id, code = string.format("S(%q, %d, { %s }%s)", t.key, cost, code, p.tgt and (', "' .. p.tgt .. '"') or "") })
                          end
                        end
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end
    end
    if best then local a, b = best.p .. "+" .. best.r, best.p .. c.kind; usedPair[a] = (usedPair[a] or 0) + 1; usedPair[b] = (usedPair[b] or 0) + 1 end
  end
  return best
end
for _, t in ipairs(todo) do
  local c, want, best = t.cc, wantCost(t), nil
  for _, by in ipairs({ 0, -1, -2, -3, 1, 2 }) do best = rule(t, max(0, want + by)); if best then break end end
  if not best then io.stderr:write("NOTHING for " .. t.key .. " (" .. tostring(SLOTS[c.name]) .. ", want " .. want .. ")\n")
  else
    used[best.text] = t.key; t.best = best
    out[#out + 1] = { key = t.key, sort = (c.kind == 1 and "1" or "3") .. (c.kind == 1 and (c.dun or (RG.ARCADE_ITEM_HOME or {})[c.ref] or "~") or (c.text or "")) .. "|" .. t.key, head = c.kind == 1 and (c.dun or (RG.ARCADE_ITEM_HOME or {})[c.ref] or "Elsewhere") or (c.text or ""):gsub("Found in ", ""), code = best.code, text = best.text, p = best.p, r = best.r, cost = best.cost, kind = c.kind, stat = best.stat }
  end
end
table.sort(out, function(a, b) return a.sort < b.sort end)
local f = assert(io.open(dir .. "/ArcadeSignaturesItems.lua", "w"))
f:write("-- GENERATED by tools/balance/itemrules.lua: do not edit by hand (the famous cards' own rules are in tools/balance/itemrules_hand.lua).\n-- Rules of their own for every item and place card that had only rolled ones: an item does what it is worn for, with something of its\n-- name and home; a place does what it is, with its zone's own creatures.\n")
f:write(S.head)
local lastHead
for _, o in ipairs(out) do if o.head ~= lastHead then f:write("  -- " .. o.head .. "\n"); lastHead = o.head end f:write("  " .. o.code .. "\n") end
f:write("  return X\nend\n"); f:close()
local g = assert(io.open(dir .. "/tools/harness/.cache/itemrules.tsv", "w"))
for _, o in ipairs(out) do g:write(table.concat({ o.key, o.kind, o.p, o.r, o.cost, o.stat or "", o.text }, "\t"), "\n") end g:close()
print(#todo .. " cards, " .. #out .. " given rules")
if arg[1] == "--kinds" then for k, l in pairs(kinds) do print(k .. ": " .. table.concat(l, ", ")) end end
