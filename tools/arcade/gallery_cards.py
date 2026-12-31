"""The gallery: secret rares, alternate paintings, old school prints, class heroes, villains and the three grand paintings.
Everything about a card but its picture is here (the pictures: gallery_art.py); `python3 tools/arcade/gallery.py lua` writes ArcadeGalleryCards.lua.
A card: (style, name, key, tier, line under the name, rule, story). The rule is written with ArcadeRoadCards.lua's helpers; an alternate
painting has none (it plays as the card it is painted from)."""
SETS=[('Old School','First Print: '),('Heroes and Villains','Villain: '),('Grand Paintings','Painting: '),('Mounts and Beasts','Beast: '),('Dragonflights','Flight: '),('Relics','Relic: ')]
ALTSET,SECSET='Alternate Art','Secret Rares'
CARDS=[]
def c(st,set_,pre,name,tier,line,rule,story,**k): CARDS.append(dict(style=st,set=set_,name=name,key=pre+name,tier=tier,line=line,rule=rule,story=story,base=k.get('base'),cls=k.get('cls'),k=k.get('k'),cell=k.get('cell'),kind=k.get('kind')))
# ---------------------------------------------------------------- secret rares: in no list, and nothing says how rare they are
def sec(n,k,rule,s): c('sec',SECSET,'Secret: ',n,5,'Secret',rule,s,k=k)
sec('The Ashbringer','ffce6e','S(8, { wp("Ashbringer", 5, 4), txt(op("destroy", "emin", { flt = { tribe = "undead" } }), "Destroy all enemy Undead"), heal(5, "fface") })','It was never lost. It was waiting.')
sec('The Prince','ff8c46','M(9, 7, 7, "humanoid", "", { bc = { op("destroy", "mother") } })','"This entire city must be purged."')
sec('The Defiler','8cf06e','M(10, 8, 8, "demon", "", { bc = { dmg(4, "emin") } })','"Tremble, mortals, and despair."')
sec('The Guardian','b48cff','M(8, 5, 7, "humanoid", "", { bc = { disc("spell"), disc("spell") }, sp = 2 })','One tower, two shadows, and a raven at every window.')
sec('The Earth Warder','ff6a3c','M(9, 8, 8, "dragonkin", "taunt", { trig = on("hurt", { dmg(1, "emin") }) })','He held up the world, until the world began to whisper.')
sec('The Half-Orc','ff5a64','M(5, 5, 3, "humanoid", "stealth poison")','The king trusted her. She wept when she did it.')
sec('The Lost King','6eaaff','M(7, 6, 6, "humanoid", "charge")','He remembers a crown, and a boy, and nothing between.')
sec('The Sleeper','5ce68c','M(8, 6, 8, "dragonkin", "", { eot = { op("root", "randmin"), heal(2, "fall") } })','Do not wake him. He is not the one who would open his eyes.')
sec('The Whisperer','c85cff','M(7, 5, 6, "demon", "lifesteal", { bc = { op("steal", "randmin") } })','Every bad idea in Lordaeron was his first.')
sec('The Unbeaten','ffb450','M(4, 4, 6, "humanoid", "taunt", { trig = on("hurt", { buff(1, 0, "self") }) })','Every hero in Orgrimmar has hit him. He is still at the inn.')
sec('The Windseeker','6ed2ff','S(7, { wp("Thunderfury", 4, 4), dmg(2, "emin") })','Two bindings, one bar, and a very long queue.')
sec('The Hand','ff7a32','S(9, { wp("Sulfuras", 8, 3), dmg(3, "rand") })','It is not a hammer. It is somebody else\'s hand.')
sec('The Blightcaller','96e65a','M(7, 5, 6, "undead", "poison", { bc = { dmg(3) }, tgt = "any" })','He was the best of them. Then he came back for his Lady.')
sec('The Keeper','5adc96','M(8, 5, 8, "humanoid", "", { bc = { summon(3, tk("Grove Sprite", 2, 3, "Ability_Druid_ForceofNature", "elemental", "taunt")) } })','His father sleeps. Somebody has to water the grove.')
sec('The Veteran','ff9650','M(5, 4, 6, "humanoid", "", { bc = { buff(1, 1, "fother") } })','Honor, says the old orc, is what you do when nobody pays you.')
sec('The Chicken','ffdc6e','M(1, 1, 1, "beast", "", { dr = { draw(2) } })','It has been following you since Westfall. It knows.')
# ---------------------------------------------------------------- alternate paintings: a second picture of a famous card
def alt(n,line,s,**x): c('alt',ALTSET,'Alt: ',n,5,line,'',s,base=n,**x)
alt('Ragnaros','Rising from the lava','He does not climb out of the fire. The fire stands up.')
alt('Lady Sylvanas Windrunner','Ranger-General of Silvermoon','Before the banshee, the bow.')
alt('Onyxia','Lady Katrana Prestor','The whole court bowed to a dragon.')
alt('Nefarian','Over Blackrock Spire','Below him, two armies. Neither one looks up.')
alt('Thrall','Calling the storm','The elements do not serve him. They answer him.')
alt("Kel'Thuzad",'Archmage of Dalaran','He read one book too many, and it read him back.')
alt('Highlord Bolvar Fordragon','Regent of Stormwind','A crown too heavy for a boy, so a soldier carried it.')
alt('Lady Jaina Proudmoore','In the storm off Theramore','She asked the sea to be calm. It has never been asked nicely.')
alt('Cairne Bloodhoof','Sunset over Mulgore','Long journeys end best where the grass is tall.')
alt("Vol'jin",'With the loa behind him','He lights one candle for each spirit. There are many candles.')
alt('Malfurion Stormrage','Walking the Dream','His body sleeps under the hill. The rest of him never does.')
alt('Tyrande Whisperwind','By the light of Elune','Ten thousand years of moonrise, and she still looks up.')
alt('King Magni Bronzebeard','Turned to stone','The mountain likes a dwarf who holds still.')
alt('High Tinker Mekkatorque','The day of the evacuation','He pressed the button. He has counted the cost ever since.')
alt('Azuregos','At the graveyard','He lost his heart to her. He comes back often, on purpose.')
alt('Hakkar','Under a blood moon','The drums stopped an hour ago. That is the bad part.')
alt('Prince Thunderaan','Inside the blade','Every sword needs a soul. This one took a prince.')
alt("C'Thun",'The eye opens','It was looking at you before you turned the card over.')
alt('Warchief Rend Blackhand','Riding Gyth','The arena is full, and the gate is going up.')
alt('Archbishop Benedictus','After evening prayer','The candles went out, one by one, away from him.')
alt('Hogger','In the Stockade','They needed a bigger cell. They needed a bigger prison.')
alt('Stitches','The road to Darkshire','The guards are at the far end of town. He is at this end.')
alt('Edwin VanCleef','On the finished ship','In another story she sails, and Stormwind burns.')
alt('Mankrik','Still looking','He has asked everyone. He will ask you again.')
alt('Chromie','Her other shape','Small, for a dragon. Large, for a gnome.')
alt('High Inquisitor Whitemane','Arise, my champion','Look away for one second and he is up again.')
alt('Baron Rivendare','The last ride','The gate closes at ten minutes. It has always been closing.')
alt('Lord Kazzak','Over Stormwind','Somebody walked him here. Somebody is very sorry.')
alt('Highlord Mograine','With the blade he made','He forged it for the light. It learned a second language.')
alt('Sapphiron','Before the frost','Blue wings, a warm heart, and one bad afternoon in Northrend.')
alt('Emperor Dagran Thaurissan','His army of iron','Seven tombs, four guards, and a bar with good ale.')
alt('Vaelastrasz the Corrupt','As he was','The red flight remembers his face. He barely does.')
alt('Majordomo Executus','Calling his lord','TOO SOON, says the lava. It is always too soon.')
alt('Baron Geddon','The living bomb','Ten seconds. Nine. Why are you standing next to me?')
alt('Bloodlord Mandokir','With Ohgan','One of them bites. The other one levels up.')
alt("Jin'do the Hexxer",'Behind the mask','Do not trust the frog. The frog was a priest.')
alt('Ysondre','At the bough shadow','She guards a door that opens only when you sleep.')
alt('The Prophet Skeram','Three of him','Two are lies. All three of them hurt.')
alt("Emperor Vek'lor",'With his brother','Two crowns, one life, and no personal space.')
alt('Tirion Fordring','The Silver Hand remembers','They took his title. He kept the hammer.')
# ---------------------------------------------------------------- old school: famous cards as they would have been printed long ago
def old(n,t,line,k,rule,s,**x): c('old','Old School','First Print: ',n,t,line,rule,s,k=k,**x)
B,R,U,G,W_,A='3a3430','962820','2c5a96','3c6e32','b4aa8c','78624a'
old('Ragnaros',5,'Summon Elemental Lord',R,'M(8, 7, 7, "elemental", "", { eot = { dmg(3, "rand") } })','Too soon, printed on the very first sheet.')
old('Onyxia',5,'Summon Dragon Legend',B,'M(9, 7, 8, "dragonkin", "", { eot = { summon(2, tk("Whelp", 1, 1, "INV_Misc_Head_Dragon_Black", "dragonkin")) } })','Many whelps. Handle it!')
old('Thrall',5,'Summon Warchief',R,'M(6, 5, 5, "humanoid", "", { bc = { dmg(3, "rand"), buff(1, 1, "fother") } })','He was a slave, and then he was a king.')
old('Lady Sylvanas Windrunner',5,'Summon Banshee Legend',B,'M(7, 5, 5, "undead", "", { dr = { op("steal", "randmin") } })','The first printing gave her a longbow and no mercy.')
old('Lady Jaina Proudmoore',5,'Summon Archmage',U,'M(6, 3, 6, "humanoid", "", { eot = { txt(op("freeze", "randmin"), "Freeze a random enemy minion") }, sp = 1 })','Banned at three kitchen tables, for being fair.')
old('Edwin VanCleef',4,'Summon Rogue Legend',B,'M(5, 4, 4, "humanoid", "stealth", { bc = { summon(1, tk("Defias Thug", 2, 2, "INV_Mask_04", "humanoid")) } })','The kingdom would not pay him, so he sent a bill.')
old('Cairne Bloodhoof',4,'Summon Chieftain',G,'M(6, 5, 6, "humanoid", "taunt", { dr = { summon(1, tk("Tauren Brave", 3, 3, "INV_Misc_Head_Tauren_01", "humanoid")) } })','Older than the hills, and politer.')
old('Highlord Bolvar Fordragon',4,'Summon Paladin Lord',W_,'M(6, 4, 6, "humanoid", "shield", { bc = { armor(4) } })','White border, first print, slightly foxed. Like the man.')
old('Tyrande Whisperwind',4,'Summon Priestess',W_,'M(5, 4, 4, "humanoid", "", { bc = { heal(3, "fall"), summon(1, tk("Nightsaber", 2, 2, "Ability_Mount_WhiteTiger", "beast")) } })','She was on the box. Nobody threw away the box.')
old('King Magni Bronzebeard',4,'Summon Mountain King',A,'M(6, 4, 7, "humanoid", "", { bc = { wp("Battle Hammer", 3, 2) } })','The ink on his beard ran out twice.')
old('Archmage Arugal',4,'Summon Mad Wizard',B,'M(5, 3, 5, "humanoid", "", { bc = { summon(2, tk("Worgen", 2, 2, "Ability_Mount_BlackDireWolf", "beast")) } })','He only wanted a few more wolves.')
old('Hogger',4,'Summon Gnoll Legend',A,'M(4, 4, 4, "humanoid", "taunt", { bc = { summon(1, tk("Gnoll", 1, 1, "INV_Misc_Head_Gnoll_01", "humanoid")) } })','More than one hero has run from Elwynn.')
old('Stitches',3,'Summon Abomination',B,'M(5, 4, 5, "undead", "taunt", { dr = { dmg(1, "min") } })','Assembled by hand. Several hands.')
old('Infernal',3,'Summon Demon',R,'M(6, 5, 5, "demon", "", { bc = { dmg(1, "eall") } })','Look up. No, higher. Now move.')
old('Doomguard',3,'Summon Demon',B,'M(5, 6, 6, "demon", "", { bc = { txt(dmg(3, "fface"), "Deal 3 damage to your hero") } })','Read the small print. It is on the back of the demon.')
old('Core Hound',3,'Summon Hound',R,'M(6, 6, 5, "beast", "", { trig = on("attack", { dmg(1, "rand") }) })','Two heads, and neither one is the good one.')
old('Gryphon',3,'Summon Gryphon',W_,'M(4, 3, 4, "beast", "rush")','Flying, says the old rules text. As if it needed saying.')
old('Wind Rider',3,'Summon Wyvern',R,'M(4, 4, 3, "beast", "rush")','The other flying one.')
old('Kodo',3,'Summon Beast',G,'M(5, 3, 7, "beast", "taunt")','Artist unknown. The kodo is also unknown.')
old('Murloc',1,'Summon Fishfolk',U,'M(1, 1, 2, "murloc", "", { bc = { txt(tbuff(1, 0, "murloc"), "Give your other murlocs +1 Attack") } })','Mrgl. (That is the whole of the first rulebook.)')
old('Kobold Miner',1,'Summon Kobold',A,'M(2, 2, 2, "humanoid", "", { dr = { armor(2) } })','You no take candle. Limited edition candle.')
old('Defias Bandit',1,'Summon Bandit',R,'M(2, 3, 1, "humanoid", "", { bc = { coin } })','The mask hides a second mask.')
old('Skeleton',1,'Summon Skeleton',B,'M(1, 2, 1, "undead", "")','One of a hundred on the sheet. Nobody kept the others.')
old('Voidwalker',2,'Summon Demon',U,'M(2, 1, 4, "demon", "taunt")','Suffering, says the card. Yours or his is not clear.')
old('Raptor',2,'Summon Beast',G,'M(3, 4, 2, "beast", "")','Every deck had four of these and no plan.')
old('Night Elf Sentinel',2,'Summon Elf',G,'M(3, 2, 3, "humanoid", "", { bc = { dmg(1) }, tgt = "any" })','Tap: point meaningfully into the dark.')
old('Orc Grunt',2,'Summon Orc',R,'M(3, 3, 3, "humanoid", "", { bc = { armor(1) } })','Work, work, print, work.')
old('Fireball',2,'Instant',R,'S(4, { dmg(6) }, "any")','The first card anyone ever traded for a sandwich.',kind=1)
old('Polymorph',2,'Interrupt',U,'S(3, { op("transform", "t", { tok = tk("Sheep", 2, 2, "Spell_Nature_Polymorph", "beast") }) }, "min")','Baa. (Errata: the sheep may keep its hat.)',kind=1)
old("Traveler's Rest",2,'Land',A,'S(3, { draw(1), heal(3, "fface"), armor(2) })','Tap to add one warm bed.',kind=3)
# ---------------------------------------------------------------- one hero for each class, in its colours
KC=dict(WARRIOR='c79c6e',PALADIN='f58cba',HUNTER='abd473',ROGUE='fff569',PRIEST='ebf0ff',SHAMAN='3c82ff',MAGE='69ccf0',WARLOCK='a08cdc',DRUID='ff7d0a')
def hero(cl,rule,s,who=''): c('hero','Heroes and Villains','Hero: ',(who+' '+cl.capitalize()).strip(),4,'Class hero',rule,s,cls=cl,k=KC[cl])
hero('WARRIOR','M(6, 5, 6, "humanoid", "rush", { trig = on("hurt", { buff(1, 0, "self"), armor(1) }) })','First in, last out, and never once behind the healer.')
hero('PALADIN','M(7, 4, 6, "humanoid", "shield", { bc = { kw("shield", "fmin") } })','The Light asks for much. It gives back a very good hammer.')
hero('HUNTER','M(6, 4, 5, "humanoid", "", { bc = { summon(1, tk("Loyal Wolf", 3, 3, "Ability_Hunter_Pet_Wolf", "beast", "rush")) } })','The arrow leaves first. The wolf arrives first.')
hero('ROGUE','M(5, 4, 4, "humanoid", "stealth", { bc = { less(1) } })','You were not robbed. You were visited.')
hero('PRIEST','M(6, 3, 7, "humanoid", "", { eot = { heal(2, "fall") } })','She has seen you die eleven times today. She is not angry.')
hero('SHAMAN','M(6, 4, 5, "humanoid", "", { bc = { dmg(2, "emin") } })','Earth, fire, water, wind, and one very patient ancestor.')
hero('MAGE','M(6, 3, 6, "humanoid", "", { bc = { disc("spell"), less(1) }, sp = 1 })','The table is for everyone. The good bread is not.')
hero('WARLOCK','M(6, 4, 5, "humanoid", "", { bc = { summon(1, tk("Infernal", 5, 5, "Spell_Shadow_SummonInfernal", "demon")), txt(dmg(4, "fface"), "Deal 4 damage to your hero") } })','He pays for everything. So does everyone standing near him.')
hero('DRUID','M(7, 4, 6, "humanoid", "", { bc = { summon(3, tk("Treant", 2, 2, "Ability_Druid_ForceofNature", "elemental")) } })','A bear, a cat, a tree and a friend. Pick two.')
# and a second one of each, of another people
hero('WARRIOR','M(7, 5, 8, "humanoid", "taunt", { bc = { armor(5) } })','Shield up, beard out, and nobody gets to the healer.','Dwarf')
hero('PALADIN','M(6, 4, 6, "undead", "lifesteal", { bc = { kw("shield", "self") } })','The Light still answers him. It stings a little.','Undead')
hero('HUNTER','M(5, 4, 4, "humanoid", "", { bc = { dmg(3) }, tgt = "any" })','Three hundred years of practice, and one very quiet cat.','Night Elf')
hero('ROGUE','M(4, 4, 3, "humanoid", "stealth", { trig = on("attack", { less(1) }) })','He was behind you for the whole of this sentence.','Troll')
hero('PRIEST','M(7, 5, 6, "undead", "", { bc = { op("steal", "randmin") } })','Your mind to her mind. She has tidied up a little.','Undead')
hero('SHAMAN','M(6, 4, 6, "humanoid", "", { bc = { summon(2, tk("Healing Totem", 0, 3, "Spell_Nature_HealingWaveLesser", "elemental", "taunt")), heal(3, "fall") } })','He put down four totems. He will not move now.','Troll')
hero('MAGE','M(7, 5, 5, "humanoid", "", { bc = { dmg(4, "rand"), dmg(2, "rand") }, sp = 1 })','New to books. Not new to fire.','Orc')
hero('WARLOCK','M(5, 4, 5, "undead", "", { bc = { draw(2), txt(dmg(2, "fface"), "Deal 2 damage to your hero") } })','He sold his soul before he died, so he kept the money.','Undead')
hero('DRUID','M(6, 4, 7, "humanoid", "taunt", { eot = { heal(2, "fface") } })','The earth mother speaks slowly. He takes notes.','Tauren')
# ---------------------------------------------------------------- villains: black until your mouse finds them
def vil(n,t,k,rule,s): c('vil','Heroes and Villains','Villain: ',n,t,'Villain',rule,s,k=k)
vil("Kel'Thuzad",5,'5ac8ff','M(9, 6, 8, "undead", "", { eot = { revive(1) } })','Nothing is lost here. Everything is kept.')
vil('Nefarian',5,'ff4632','M(9, 7, 7, "dragonkin", "", { bc = { disc("class"), disc("class"), less(2) } })','He knows your class. He knows what you are bad at.')
vil('Lord Kazzak',5,'78f05a','M(9, 8, 7, "demon", "", { trig = on("edeath", { heal(3, "fface") }) })','For the Legion! For him, mostly.')
vil('Varimathras',5,'c850ff','M(8, 6, 7, "demon", "", { bc = { op("destroy", "t") }, tgt = "emin", dr = { oppcoin } })','He killed his brother to prove his loyalty. Think about that.')
vil('Edwin VanCleef',4,'ff5a46','M(5, 4, 5, "humanoid", "stealth", { trig = on("kill", { buff(2, 2, "self") }) })','The ship was nearly finished. So was the kingdom.')
vil('Baron Rivendare',4,'6ee6b4','M(6, 5, 6, "undead", "", { trig = on("death", { armor(2) }) })','Forty-five minutes. He has all the time in the world.')
vil('Hakkar',4,'ff3228','M(7, 6, 6, "dragonkin", "lifesteal", { eot = { dmg(1, "emin") } })','Blood in, blood out. He keeps the accounts.')
vil('Warchief Rend Blackhand',4,'ff9640','M(7, 6, 6, "humanoid", "", { bc = { summon(1, tk("Gyth", 4, 4, "INV_Misc_Head_Dragon_Red", "dragonkin", "rush")) } })','There is one true Warchief, and he brought a dragon.')
vil('Archmage Arugal',3,'b478ff','M(5, 3, 5, "humanoid", "", { eot = { summon(1, tk("Worgen", 2, 1, "Ability_Mount_BlackDireWolf", "beast")) } })','He calls them his sons. They call back.')
vil('Darkmaster Gandling',3,'8cdc50','M(6, 5, 5, "undead", "", { bc = { op("bounce", "randmin") } })','Class is never dismissed.')
vil('High Inquisitor Whitemane',3,'ffd25a','M(6, 3, 6, "humanoid", "", { bc = { revive(1) } })','Arise. She does not ask twice.')
vil('Emperor Dagran Thaurissan',3,'ff7830','M(6, 5, 5, "humanoid", "", { eot = { less(1) } })','The throne is hot. He likes it that way.')
vil('Balnazzar',5,'8c5aff','M(8, 6, 6, "demon", "", { bc = { op("steal", "randmin") } })','He wore a crusader for years. Nobody checked the seams.')
vil('General Drakkisath',5,'ff5a28','M(9, 7, 8, "dragonkin", "", { bc = { dmg(3, "emin") } })','The last door before the top of the mountain.')
vil('Archaedas',4,'d2b478','M(8, 6, 8, "giant", "", { bc = { summon(2, tk("Stone Keeper", 2, 4, "INV_Stone_15", "elemental", "taunt")) } })','Who dares wake him? Five people and a shovel.')
vil('Mekgineer Thermaplugg',4,'8cff64','M(7, 5, 6, "humanoid", "", { eot = { summon(1, tk("Walking Bomb", 1, 1, "INV_Misc_Bomb_05", "elemental")) } })','He pressed a button too. He was hoping for this one.')
vil('Prince Tortheldrin',4,'5adcc8','M(6, 5, 5, "humanoid", "windfury")','He kept a demon in the cellar, to keep the lights on.')
vil('Herod',3,'ff3c32','M(6, 5, 5, "humanoid", "", { eot = { dmg(1, "emin") } })','Blades of light! And also blades of blade.')
vil('Amnennar the Coldbringer',3,'78d2ff','M(7, 4, 6, "undead", "", { bc = { txt(op("freeze", "emin"), "Freeze all enemy minions") } })','The bones of the quilboar kept him warm. Not very.')
vil("Immol'thar",3,'c85aff','M(7, 7, 6, "demon", "")','Chained for a thousand years by people with nice houses.')
vil("Nerub'enkan",3,'78b4ff','M(6, 4, 6, "undead", "", { bc = { op("root", "randmin"), summon(2, tk("Undead Scarab", 1, 1, "INV_Misc_AhnQirajTrinket_04", "undead")) } })','Everything he wraps in web is something for later.')
vil('Charlga Razorflank',2,'dc8c5a','M(5, 4, 5, "humanoid", "", { bc = { dmg(2, "rand"), dmg(2, "rand") } })','Every thorn in the Kraul grew because she asked it to.')
vil('Twilight Lord Kelris',2,'9664ff','M(5, 3, 5, "humanoid", "", { bc = { op("root", "randmin"), draw(1) } })','Sleep, he says. It is good advice from a bad person.')
vil('Mutanus the Devourer',2,'50e6c8','M(6, 6, 5, "murloc", "", { trig = on("kill", { buff(1, 1, "self") }) })','The dream was peaceful until it grew teeth.')
# ---------------------------------------------------------------- three paintings of nine cards each, left to right, top to bottom
def mur(p,rows):
    for i,(n,t,rule,s) in enumerate(rows): c('mur','Grand Paintings','Painting: ',n,t,'%s \u00b7 %d of 9'%(p,i+1),rule,s,cell=i)
mur('Molten Core',(
 ('Garr',3,'M(6, 4, 7, "elemental", "taunt", { bc = { summon(2, tk("Firesworn Guard", 1, 2, "Spell_Fire_Fire", "elemental")) } })','He keeps his guards close, and they keep the change.'),
 ('Lucifron',3,'M(5, 4, 5, "elemental", "", { bc = { tax(1) } })','First door on the left. Bring something for the curse.'),
 ('Baron Geddon',4,'M(6, 6, 5, "elemental", "", { eot = { dmg(1, "min") } })','You are the bomb. Please run away from everyone.'),
 ('Magmadar',3,'M(6, 6, 6, "beast", "", { trig = on("hurt", { buff(1, 0, "self") }) })','The hunters are only here for him.'),
 ('Ragnaros',5,'M(9, 8, 8, "elemental", "", { eot = { dmg(4, "rand") } })','The middle of the fire, and of everything else.'),
 ('Golemagg the Incinerator',3,'M(7, 6, 7, "giant", "", { bc = { summon(1, tk("Core Rager", 2, 3, "Ability_Hunter_Pet_Wolf", "beast")) } })','The dogs do not die until he does. Neither does the noise.'),
 ('Sulfuron Harbinger',2,'M(5, 4, 4, "elemental", "", { bc = { heal(3, "fmin"), buff(1, 0, "fother") } })','Four priests, one spear, no sense of humour.'),
 ('Majordomo Executus',4,'M(7, 5, 7, "elemental", "", { bc = { kw("shield", "fmin") } })','He surrenders. He always surrenders. Then he makes a call.'),
 ('Shazzrah',2,'M(5, 5, 4, "elemental", "", { bc = { dmg(1, "emin") } })','Now he is over there. Now he is here. Sorry, healers.')))
mur('Blackwing Lair',(
 ('Firemaw',3,'M(7, 6, 6, "dragonkin", "", { trig = on("attack", { dmg(1, "emin") }) })','Turn around. Wait. Turn around again.'),
 ('Ebonroc',2,'M(6, 5, 6, "dragonkin", "lifesteal")','Stop hitting him while he wears that shadow.'),
 ('Flamegor',2,'M(6, 6, 5, "dragonkin", "windfury")','The third brother. Tired, and taking it out on you.'),
 ('Razorgore the Untamed',3,'M(6, 4, 7, "dragonkin", "", { eot = { summon(1, tk("Hatchling", 1, 1, "INV_Misc_Head_Dragon_Black", "dragonkin")) } })','Mind the eggs. All thirty of the eggs.'),
 ('Nefarian',5,'M(9, 8, 8, "dragonkin", "", { bc = { summon(3, tk("Bone Construct", 2, 2, "INV_Misc_Bone_HumanSkull_01", "undead")) } })','In this world where time is your enemy, he is his own friend.'),
 ('Vaelastrasz the Corrupt',4,'M(7, 7, 6, "dragonkin", "", { bc = { mana(2) }, dr = { txt(dmg(3, "fface"), "Deal 3 damage to your hero") } })','He gives you everything he has left, and begs you to hurry.'),
 ('Broodlord Lashlayer',3,'M(6, 5, 7, "dragonkin", "taunt")','None of your kind should be here. It is on the sign.'),
 ('Lord Victor Nefarius',4,'M(6, 4, 6, "humanoid", "", { bc = { txt(op("silence", "t"), "Silence an enemy minion"), disc("spell") }, tgt = "emin" })','A gentleman, a throne, and no shadow of his own shape.'),
 ('Chromaggus',2,'M(7, 6, 7, "beast", "", { bc = { dmg(1, "min") } })','Five colours of bad breath behind one door.')))
mur('Naxxramas',(
 ("Anub'Rekhan",3,'M(6, 5, 6, "undead", "", { dr = { summon(3, tk("Scarab", 1, 1, "INV_Misc_AhnQirajTrinket_01", "beast")) } })','Just a little taste. He has been polite for a thousand years.'),
 ('Sapphiron',4,'M(8, 6, 7, "undead", "", { bc = { txt(op("freeze", "emin"), "Freeze all enemy minions") } })','Hide behind your friends. The frozen ones.'),
 ('Maexxna',3,'M(6, 4, 7, "beast", "poison", { bc = { op("root", "randmin") } })','The wall is soft. The wall is holding you.'),
 ('Patchwerk',3,'M(7, 7, 7, "undead", "")','He wants to play. That is the whole plan, and it works.'),
 ("Kel'Thuzad",5,'M(9, 7, 7, "undead", "", { bc = { revive(2) } })','At the centre of the web, the cold, and the cat.'),
 ('Thaddius',4,'M(7, 5, 8, "undead", "", { trig = on("spell", { dmg(1, "rand") }) })','Plus on the left. Minus on the right. Panic in the middle.'),
 ('Loatheb',2,'M(6, 5, 6, "undead", "", { bc = { tax(1) } })','The spores are good for you. Nothing else here is.'),
 ('Highlord Mograine',2,'M(6, 5, 5, "undead", "rush")','The sword remembers his son. He tries not to.'),
 ('Instructor Razuvious',2,'M(5, 6, 4, "undead", "", { bc = { summon(1, tk("Understudy", 1, 4, "INV_Shield_05", "undead", "taunt")) } })','Show them what you have got. Show them what you were.')))
mur("Zul'Gurub",(
 ('High Priestess Jeklik',3,'M(6, 4, 6, "humanoid", "", { bc = { summon(3, tk("Bat", 1, 1, "Ability_Hunter_Pet_Bat", "beast")) } })','She hears you. She heard you at the river.'),
 ('High Priest Venoxis',3,'M(6, 5, 5, "humanoid", "poison", { bc = { heal(3, "fface") } })','Half priest, half snake, and no half measures.'),
 ("High Priestess Mar'li",3,'M(6, 4, 6, "humanoid", "", { bc = { op("root", "randmin"), summon(1, tk("Spawn of Mar\'li", 2, 2, "Ability_Hunter_Pet_Spider", "beast")) } })','Shelter her children, and they will need shoes. Many shoes.'),
 ('High Priest Thekal',3,'M(6, 5, 4, "humanoid", "", { dr = { summon(1, tk("Tiger Form", 4, 4, "Ability_Hunter_Pet_Cat", "beast", "rush")) } })','You beat the priest. The tiger has not been told.'),
 ('Hakkar',5,'M(9, 7, 9, "dragonkin", "lifesteal", { bc = { dmg(2, "emin") } })','The blood god. He is in the name of the place, more or less.'),
 ('High Priestess Arlokk',3,'M(5, 5, 4, "humanoid", "stealth")','The mark is on you. The panthers can read.'),
 ('Bloodlord Mandokir',4,'M(7, 5, 6, "humanoid", "", { bc = { summon(1, tk("Ohgan", 4, 3, "Ability_Mount_Raptor", "beast", "rush")) } })','I will watch you, he says. He watches everybody.'),
 ("Gahz'ranka",2,'M(7, 6, 8, "beast", "")','Somebody had to go fishing.'),
 ("Jin'do the Hexxer",4,'M(7, 4, 7, "humanoid", "", { bc = { op("transform", "t", { tok = tk("Frog", 1, 1, "Spell_Shaman_Hex", "beast") }) }, tgt = "emin" })','Two totems, four shades, and a very smug mask.')))
mur("Ruins of Ahn'Qiraj",(
 ('Kurinnaxx',3,'M(6, 5, 7, "beast", "", { trig = on("attack", { armor(2) }) })','The sand moved. That was not the wind.'),
 ('Moam',3,'M(7, 5, 8, "elemental", "", { bc = { tax(1) } })','He is full of mana. None of it is his.'),
 ('Ayamiss the Hunter',3,'M(6, 6, 4, "beast", "windfury")','She stays up there until the archers get tired.'),
 ('General Rajaxx',4,'M(7, 6, 6, "humanoid", "", { bc = { summon(2, tk("Qiraji Needler", 2, 2, "INV_Misc_AhnQirajTrinket_04", "beast", "rush")) } })','Seven waves, one general, and a very short prayer.'),
 ('Ossirian the Unscarred',5,'M(9, 9, 8, "giant", "", { trig = on("hurt", { buff(1, 0, "self") }) })','Find a crystal. Find another crystal. Keep finding crystals.'),
 ('Anubisath Guardian',2,'M(6, 5, 7, "giant", "taunt")','He has stood at this door for a thousand years. On purpose.'),
 ('Buru the Gorger',3,'M(7, 6, 7, "beast", "", { trig = on("kill", { heal(4, "fface") }) })','Run him over an egg. No, the other egg.'),
 ('Captain Qeez',2,'M(5, 5, 5, "humanoid", "rush")','First of the seven captains, and first through the gate.'),
 ('Obsidian Destroyer',2,'M(6, 4, 7, "elemental", "", { eot = { dmg(1, "rand") } })','A door with wings. The wings are for coming after you.')))
mur("Temple of Ahn'Qiraj",(
 ('The Prophet Skeram',4,'M(7, 4, 5, "humanoid", "", { bc = { summon(2, tk("Image of Skeram", 4, 2, "Spell_Shadow_MindTwisting", "humanoid")) } })','Are you so eager to die? He asks it three times at once.'),
 ("Emperor Vek'lor",4,'M(8, 5, 7, "humanoid", "", { eot = { dmg(2, "rand") }, sp = 1 })','You will not escape death. His brother is behind you.'),
 ('Battleguard Sartura',3,'M(6, 5, 6, "humanoid", "", { trig = on("attack", { dmg(1, "emin") }) })','I sentence you to spinning.'),
 ('Fankriss the Unyielding',3,'M(7, 6, 7, "beast", "", { dr = { summon(1, tk("Spawn of Fankriss", 5, 2, "INV_Misc_AhnQirajTrinket_05", "beast", "rush")) } })','The worms are not his pets. They are his children.'),
 ("C'Thun",5,'M(10, 9, 9, "undead", "", { bc = { dmg(8, "rand") }, eot = { dmg(2, "rand") } })','Death is close. It has a green light in front of it.'),
 ('Viscidus',2,'M(7, 4, 8, "elemental", "poison", { dr = { summon(4, tk("Glob of Viscidus", 1, 1, "INV_Misc_Slime_01", "elemental")) } })','Freeze him, break him, sweep him up, start again.'),
 ('Princess Huhuran',3,'M(7, 5, 7, "beast", "poison")','Bring something against poison. Bring it for everyone.'),
 ("Emperor Vek'nilash",4,'M(8, 7, 7, "humanoid", "taunt")','Ah, lambs to the slaughter. His brother likes that line.'),
 ('Ouro',4,'M(8, 7, 7, "beast", "stealth", { bc = { dmg(2, "emin") } })','The ground is quiet now. Do not stand on it.')))
# ================================================================ v1.119: more of what people liked, and three new sets
sec('The Overlord','ff6e3c','M(8, 7, 7, "humanoid", "windfury", { trig = on("kill", { buff(1, 1, "self") }) })','He swings once. The line behind you falls down too.')
sec('The Cat','8cd2ff','M(9, 1, 9, "beast", "", { dr = { dmg(9, "min") } })','No cats were harmed. That is the reason you are still alive.')
sec('The Timeless','ffd25a','M(9, 7, 7, "dragonkin", "", { bc = { draw(2), less(2) } })','You will have met him yesterday. He was sorry about it.')
sec('The Fisherman','6ee6d2','M(4, 3, 5, "humanoid", "", { eot = { draw(1) } })','He owes a turtle a book. The turtle can wait.')
sec('The Silent One','c8e6ff','M(7, 4, 7, "undead", "", { bc = { revive(2) } })','She has seen you more often than your friends have.')
sec('The Dark Rider','a06eff','M(7, 6, 5, "undead", "charge", { trig = on("kill", { heal(3, "fface") }) })','The horse knows the way. He only holds on.')
sec('The Innkeeper','ffb45a','M(5, 3, 6, "humanoid", "", { eot = { heal(4, "fface") } })','Your room is ready. It has been ready since level five.')
sec('The Mrgl','5affc8','M(3, 2, 3, "murloc", "", { bc = { summon(4, tk("Murloc", 1, 1, "INV_Misc_MonsterHead_02", "murloc")) } })','Mrglglglgl. (Translation: there are more of us.)')
# ---------------------------------------------------------------- forty more alternate paintings: people, weapons and places
alt('Heigan the Unclean','Leading the dance','One, two, three, step. Four, and you are late.')
alt('Rhonin','Red robes over Dalaran','Three great books behind him, and no spare time.')
alt('Varimathras','Loyal, for now','He bows very low. It keeps his face out of the light.')
alt('General Drakkisath','At the top of the spire','Behind this one door, everybody wants a cloak.')
alt('The Beast','In the furnace hall','Every rug in Blackrock Spire asks after him.')
alt('Patchwerk','Fresh from the slab','He was four people. All four of them wanted to play.')
alt('Thaddius','The switch is thrown','Stalagg and Feugen would be proud. They are most of him.')
alt('Maexxna','In the dark of the web','Eight legs, eight eyes, and one very sticky wall.')
alt('Grand Widow Faerlina','Before her worshippers','Kneel, she says. The four on the left already have.')
alt('Loatheb','The garden grows','Nothing dies in this garden. It only changes its mind.')
alt('Broodlord Lashlayer','On the stairs','He has never once stopped knocking people back down.')
alt('Chromaggus','All five colors','Bring sand. Bring more sand than that.')
alt('Magmadar','Off the leash','The oldest hound in the core, and the worst behaved.')
alt('Golemagg the Incinerator','With both his dogs','Good boys, both of them, right up to the end.')
alt('Garr','Eight stones round him','He used to wear these chains. Now he collects them.')
alt('High Priest Thekal','The tiger underneath','Shirvallah, fill him with your rage. There is a lot of it.')
alt('Ouro','Out of the sand','The desert has a mouth. It opened under the healers.')
alt('Ossirian the Unscarred','In the sandstorm','No blade has ever marked him. The crystals did not ask.')
alt('Fandral Staghelm','Under the World Tree','He grew a tree to live forever. Ask him how that went.')
alt('Anachronos','At the Caverns of Time','He kept one half of a scepter and all of the blame.')
alt('Omen','Once a year','They light the lanterns for joy. They light them for him too.')
alt('Mutanus the Devourer','Out of the dream','It followed the druid back from sleep. It was hungry.')
alt('Archmage Arugal','On the high balcony','The howling below is choir practice, he says.')
alt('Mekgineer Thermaplugg','With his finger on it','He is winning a war against his own city.')
alt('Charlga Razorflank','The heart of the thorns','She had a bargain with something cold. It came to collect.')
alt('Archaedas','The vault wakes','He was told to wait. Nobody told him to stop.')
alt('Sulfuras, Hand of Ragnaros','In its master\'s fist','You may have it when he is finished with it.',kind=1)
alt('Gluth','Off his chain','He is a good boy. He was several good boys.')
alt('Ashbringer','Carried by the Highlord','For one winter, the dead were afraid of a name.',kind=1)
alt('Andonisus, Reaper of Souls','Lord Barov kept it','A soft hum. It stops only when somebody else does.',kind=1)
alt('The Twin Blades of Azzinoth','Crossed, over fel fire','You are not prepared. The blades are not sorry.',kind=1)
alt('Stormwind City','A shadow over the keep','The bells were for a wedding. Then somebody looked up.',kind=3)
alt('Ironforge','Fire in the Great Forge','It has not gone out since the day they lit it.',kind=3)
alt('Darnassus','When Elune is full','The lake holds one moon. The city holds the other.',kind=3)
alt('Orgrimmar','The storm answers','They built it in the desert, and he taught it to rain.',kind=3)
alt('Thunder Bluff','The spirits come home','At sunset the old chiefs walk between the tents.',kind=3)
alt('Undercity','Below the throne','A river of green, and a ceiling full of whispers.',kind=3)
alt('Blackrock Spire','Wings on the summit','Half the mountain wants the top. The top has wings.',kind=3)
alt('Moonglade','Dancing for no one','No fighting here, by order of a very large elk.',kind=3)
alt('Hyjal Summit','The burning sky','Ten thousand years, and it came down to one tree.',kind=3)
# ---------------------------------------------------------------- mounts and beasts: at a run
def ride(n,t,line,k,rule,s): c('ride','Mounts and Beasts','Beast: ',n,t,line,rule,s,k=k)
ride('Black War Wolf',3,'Mount of the Horde','e0503c','M(5, 5, 4, "beast", "charge")','He was bred for war. He would settle for a ham.')
ride('Black War Steed',3,'Mount of the Alliance','6e96ff','M(5, 4, 5, "beast", "rush", { bc = { armor(3) } })','Steel shoes, steel face, and nerves to match.')
ride('Black War Ram',3,'Mount of Ironforge','ffa050','M(5, 3, 7, "beast", "taunt")','He does not go around things.')
ride('Black War Saber',3,'Mount of Darnassus','c882ff','M(5, 5, 4, "beast", "stealth")','You hear the armor. You never hear the paws.')
ride('Black War Raptor',3,'Mount of the Darkspear','ff6450','M(4, 5, 3, "beast", "rush")','The feathers are his. The teeth are also his.')
ride('Black War Kodo',3,'Mount of Thunder Bluff','dcaa64','M(6, 4, 8, "beast", "taunt")','He was late to every battle. Then the battle was over.')
ride('Red Skeletal Warhorse',3,'Mount of the Undercity','c864ff','M(5, 5, 4, "undead", "", { dr = { summon(1, tk("Bone Pile", 1, 3, "INV_Misc_Bone_08", "undead", "taunt")) } })','No feed, no stable, no complaints.')
ride('Red Mechanostrider',2,'Mount of Gnomeregan','ff8c50','M(4, 4, 3, "elemental", "rush", { dr = { dmg(1, "rand") } })','The manual says it cannot explode. The manual is burnt.')
ride('Dreadsteed',4,'A warlock\'s mount','ff6428','M(6, 5, 5, "demon", "charge", { bc = { txt(dmg(2, "fface"), "Deal 2 damage to your hero") } })','He cost three candles, one bell, and a lot of gold.')
ride('Paladin\'s Charger',4,'A paladin\'s mount','ffdc78','M(6, 4, 6, "beast", "shield", { bc = { heal(3, "fface") } })','He was redeemed too. It took a whole bag of oats.')
ride('Winterspring Frostsaber',4,'Friend of the Wintersabers','b4a0ff','M(5, 4, 5, "beast", "rush", { bc = { txt(op("freeze", "randmin"), "Freeze a random enemy minion") } })','Earned one piece of meat at a time, for months.')
ride('Swift Zulian Tiger',5,'Prize of Zul\'Gurub','78e664','M(7, 7, 5, "beast", "charge")','The High Priest had one tiger to spare. Exactly one.')
ride('Swift Razzashi Raptor',5,'Prize of Zul\'Gurub','c8e650','M(6, 6, 4, "beast", "windfury")','Every raid wanted him. He picked the quiet one.')
ride('Rivendare\'s Deathcharger',5,'Prize of Stratholme','8c8cff','M(7, 7, 6, "undead", "", { dr = { revive(1) } })','The Baron died forty times that week. The horse yawned.')
ride('Black Qiraji Battle Tank',5,'Prize of the Scarab Lord','b45aff','M(8, 6, 8, "beast", "taunt", { bc = { dmg(2, "emin") } })','One gong, one rider, and a line outside the gate.')
ride('Riding Turtle',3,'Slow and very sure','6edc96','M(3, 1, 7, "beast", "taunt")','He will get there. He has never said when.')
ride('Wildhammer Gryphon',2,'Wings of Aerie Peak','dcbe82','M(4, 3, 4, "beast", "rush")','He knows every rooftop from here to Ironforge.')
ride('Hippogryph',2,'Wings of Feathermoon','50c8dc','M(4, 4, 3, "beast", "", { bc = { draw(1) } })','Half stag, half raven, and all opinions.')
ride('Wild Felsteed',2,'A borrowed nightmare','ff823c','M(4, 4, 4, "demon", "")','The hoofprints are still warm in the morning.')
ride('Broken Tooth',4,'Rare cat of the Badlands','f0b45a','M(4, 4, 3, "beast", "windfury")','Hunters slept beside this rock for a week. He did not.')
ride('King Mosh',4,'Tyrant of Un\'Goro','ff7846','M(8, 8, 7, "beast", "")','The ground shakes. By then it is a little late.')
ride('Humar the Pridelord',4,'Black lion of the Barrens','8ca0c8','M(5, 5, 4, "beast", "", { bc = { summon(2, tk("Lioness", 2, 1, "Ability_Mount_JungleTiger", "beast")) } })','One tree, one shadow, and it is not from the tree.')
ride('Lupos',3,'Ghost wolf of Duskwood','aac8ff','M(4, 3, 4, "beast", "lifesteal")','The night watch counts him twice, to be polite.')
ride('Echeyakee',3,'The White Mist','e6f0ff','M(4, 5, 2, "beast", "stealth")','Blow the horn. He comes because he wants to.')
ride('Rak\'shiri',3,'Frost cat of Winterspring','78dcff','M(4, 3, 5, "beast", "", { trig = on("attack", { txt(op("freeze", "randmin"), "Freeze a random enemy minion") }) })','Blue as the ice, and only a little warmer.')
ride('Old Cliff Jumper',2,'Wolf of the Hinterlands','b4aa8c','M(3, 3, 3, "beast", "rush")','He has jumped every cliff. He has regretted two.')
ride('Gahz\'rilla',4,'Terror of the sacred pool','64f0dc','M(8, 6, 8, "beast", "", { trig = on("hurt", { buff(2, 0, "self") }) })','You rang the gong. You read the sign, and you rang it.')
ride('Clutchmother Zavas',2,'Queen of the Slithering Scar','dcdc3c','M(4, 3, 4, "beast", "", { dr = { summon(2, tk("Silithid Hatchling", 1, 1, "INV_Misc_AhnQirajTrinket_04", "beast")) } })','Her children are all over the crater. Watch your step.')
ride('Nessy',3,'Seen once in Loch Modan','78aadc','M(6, 4, 7, "beast", "stealth")','Three dwarves saw her. Nine kegs saw the dwarves.')
ride('Uhk\'loc',2,'Old ape of Fungal Rock','a0d2f0','M(4, 3, 5, "beast", "", { bc = { draw(1) } })','He keeps a mushroom for later. He keeps all of them.')
# ---------------------------------------------------------------- dragonflights: five flights of five, each in its own fire
FL=dict(Red='ff5a3c',Green='5ae678',Blue='5abeff',Bronze='ffc85a',Black='b464ff')
def flight(f,rows):
    for n,t,line,rule,s in rows: c('drg','Dragonflights','Flight: ',n,t,line,rule,s,k=FL[f],cls=None)
flight('Red',(
 ('Alexstrasza',5,'The Life-Binder','M(9, 8, 8, "dragonkin", "", { bc = { heal(10, "fface") } })','Every living thing is a gift. Some gifts breathe fire.'),
 ('Vaelastrasz',4,'Red flight, still himself','M(7, 6, 6, "dragonkin", "", { bc = { mana(1), draw(1) } })','He asks for heroes. He asks as if he knows the ending.'),
 ('Caelestrasz',3,'Red flight, at the Scarab Wall','M(6, 5, 6, "dragonkin", "", { trig = on("spell", { dmg(1, "emin") }) })','He went into the temple so the gate could close.'),
 ('Red Dragonspawn',2,'Red flight, on watch','M(4, 4, 4, "dragonkin", "taunt")','He guards the eggs. He has named all of them.'),
 ('Crimson Whelp',1,'Red flight, four weeks old','M(2, 2, 2, "dragonkin", "", { bc = { dmg(1) }, tgt = "any" })','He sneezed. They are rebuilding the barn.')))
flight('Green',(
 ('Ysera',5,'The Dreamer','M(9, 5, 10, "dragonkin", "", { eot = { disc("spell") } })','Her eyes are closed. She can see you perfectly well.'),
 ('Eranikus',4,'Green flight, awake again','M(7, 5, 7, "dragonkin", "", { bc = { txt(op("silence", "t"), "Silence an enemy minion") }, tgt = "emin" })','He woke from the worst dream there is. He remembers it.'),
 ('Taerar',3,'Green flight, in pieces','M(6, 4, 5, "dragonkin", "", { dr = { summon(3, tk("Shade of Taerar", 1, 2, "Spell_Shadow_ShadeTrueSight", "dragonkin")) } })','Fear broke him in three. All three pieces are angry.'),
 ('Green Wyrmkin',2,'Green flight, half asleep','M(4, 3, 5, "dragonkin", "", { bc = { op("root", "randmin") } })','Speak softly near the trees. He is still dreaming.'),
 ('Emerald Whelp',1,'Green flight, napping','M(2, 1, 3, "dragonkin", "", { eot = { heal(1, "fface") } })','It sleeps on your pack. The pack is heavier in the morning.')))
flight('Blue',(
 ('Malygos',5,'The Spell-Weaver','M(9, 5, 9, "dragonkin", "", { sp = 4 })','He taught magic to the world, and then regretted the world.'),
 ('Azuregos',4,'Blue flight, keeper of Azshara','M(7, 5, 6, "dragonkin", "", { bc = { disc("spell"), disc("spell") } })','He looks after old secrets, and one very kind ghost.'),
 ('Arygos',3,'Blue flight, son of Malygos','M(6, 4, 6, "dragonkin", "", { bc = { txt(op("freeze", "emin"), "Freeze all enemy minions") } })','His father does not write. He went to war anyway.'),
 ('Blue Dragonspawn',2,'Blue flight, in Winterspring','M(3, 2, 4, "dragonkin", "", { sp = 1 })','It smells of snow and old paper.'),
 ('Azure Whelp',1,'Blue flight, very cold','M(2, 2, 2, "dragonkin", "", { bc = { txt(op("freeze", "t"), "Freeze an enemy minion") }, tgt = "emin" })','It ate a wand. It is feeling much better now.')))
flight('Bronze',(
 ('Nozdormu',5,'The Timeless One','M(9, 7, 8, "dragonkin", "", { bc = { draw(3) } })','He knows how he dies. He has it written down somewhere.'),
 ('Anachronos',4,'Bronze flight, at the caverns','M(7, 6, 6, "dragonkin", "", { bc = { op("bounce", "t") }, tgt = "emin" })','He will tell you the story from the start. All of it.'),
 ('Occulus',3,'Bronze flight, lost in time','M(5, 5, 4, "dragonkin", "rush")','He flew left at last Tuesday, and here he is.'),
 ('Bronze Dragonspawn',2,'Bronze flight, at the door','M(4, 3, 5, "dragonkin", "taunt")','You cannot come in. You already left.'),
 ('Bronze Drakonid',2,'Bronze flight, second watch','M(3, 3, 2, "dragonkin", "", { bc = { less(1) } })','His shift ended an hour from now.')))
flight('Black',(
 ('Neltharion',5,'Before he was Deathwing','M(10, 10, 10, "dragonkin", "taunt")','The earth was his to look after. It asked him for a favor.'),
 ('Onyxia',4,'Black flight, brood mother','M(8, 6, 7, "dragonkin", "", { bc = { summon(2, tk("Whelp", 1, 1, "INV_Misc_Head_Dragon_Black", "dragonkin", "rush")) } })','She keeps a cave, a court, and forty eggs on the left.'),
 ('Teremus the Devourer',3,'Black flight, always hungry','M(6, 6, 5, "dragonkin", "", { trig = on("kill", { heal(3, "fface") }) })','He flies the same circle every day. Guess who is under it.'),
 ('Black Dragonspawn',2,'Black flight, on parade','M(4, 4, 3, "dragonkin", "", { bc = { armor(2) } })','He has polished that armor every day for the visitors.'),
 ('Black Whelp',1,'Black flight, one of many','M(1, 1, 1, "dragonkin", "rush")','There are only a few of them. A few, and then a few more.')))
# ---------------------------------------------------------------- relics: famous weapons, painted large
def relic(n,t,line,k,rule,s): c('rel','Relics','Relic: ',n,t,line,rule,s,k=k,kind=1)
relic('Thunderfury',5,'Blade of the Windseeker','78d2ff','S(6, { wp("Thunderfury", 4, 3), dmg(1, "emin") })','A prince is inside. He has asked, politely, to be let out.')
relic('Sulfuras',5,'Hand of Ragnaros','ff8232','S(8, { wp("Sulfuras", 7, 2), dmg(5, "rand") })','Eighty arcanite bars, and a hammer that hates you.')
relic('The Ashbringer',5,'Blade of the Scarlet Highlord','ffd76e','S(7, { wp("Ashbringer", 5, 3), kw("shield", "fmin") })','It was forged from a dark crystal that chose the light.')
relic('Corrupted Ashbringer',5,'It whispers to its owner','82f064','S(6, { wp("Corrupted Ashbringer", 6, 2), txt(dmg(2, "fface"), "Deal 2 damage to your hero") })','Take it to the cathedral. See who kneels, and who runs.')
relic('Quel\'Serrar',4,'The High Blade','aad2ff','S(5, { wp("Quel\'Serrar", 4, 2), armor(5) })','Reforged in dragon fire. The dragon was not asked.')
relic('Benediction',4,'Light, on one side','ffe696','S(5, { wp("Benediction", 2, 3), heal(6, "fface") })','Turn it over and it heals nobody.')
relic('Ashkandi',4,'Greatsword of the Brotherhood','ff7850','S(6, { wp("Ashkandi", 6, 2) })','The letters A and L are cut in the handle. Everybody knows.')
relic('Rhok\'delar',4,'Longbow of the Ancient Keepers','8ce65a','S(5, { wp("Rhok\'delar", 3, 3), dmg(3) }, "any")','Four demons, fought alone. No pets, no friends, no excuses.')
relic('Zin\'rokh',4,'Destroyer of Worlds','50dcc8','S(6, { wp("Zin\'rokh", 5, 2), dmg(1, "emin") })','No worlds so far. It has had a good go at the furniture.')
relic('Might of Menethil',5,'Hammer of a fallen house','6eb4ff','S(7, { wp("Might of Menethil", 6, 2), summon(1, tk("Risen Footman", 4, 4, "INV_Misc_Bone_HumanSkull_01", "undead")) })','It was in the family for years. Then the family was the problem.')
relic('Gressil',4,'Dawn of Ruin','b48cff','S(5, { wp("Gressil", 5, 2) })','The dawn it is named after has not happened yet.')
relic('Dark Edge of Insanity',5,'Cut from an old god','e650b4','S(7, { wp("Dark Edge of Insanity", 6, 2), op("silence", "t") }, "emin")','The eye blinks. It only does it when you look away.')
relic('Bonereaver\'s Edge',4,'Pride of the Molten Core','f0d2a0','S(5, { wp("Bonereaver\'s Edge", 4, 3) })','Armor is an opinion. This sword disagrees.')
relic('Spinal Reaper',4,'Carved from something large','dcdcc8','S(6, { wp("Spinal Reaper", 5, 2), draw(1) })','The something large would like it back.')
relic('Crul\'shorukh',4,'Edge of Chaos','ff9646','S(5, { wp("Crul\'shorukh", 4, 2), buff(1, 1, "fother") })','It was made to end arguments. It has started several.')
relic('Perdition\'s Blade',4,'A dagger that burns','ff6e32','S(4, { wp("Perdition\'s Blade", 3, 2), dmg(2) }, "any")','Keep it in a stone sheath. The leather one is gone.')
relic('The Hungering Cold',4,'Frost from Naxxramas','82dcff','S(6, { wp("The Hungering Cold", 4, 3), txt(op("freeze", "t"), "Freeze an enemy minion") }, "emin")','It is not the blade that is cold. It is the way it looks at you.')
relic('The Untamed Blade',3,'Won in Blackwing Lair','ff5a5a','S(5, { wp("The Untamed Blade", 4, 2), armor(3) })','Now and then it swings first and asks you later.')
relic('Skullflame Shield',3,'It looks back at you','ffb43c','S(4, { armor(6), dmg(1, "emin") })','The skull laughs when you block. You will get used to it.')
relic('Deathbringer',3,'From the brood mother\'s hoard','96d2c8','S(5, { wp("Deathbringer", 4, 2), dmg(2, "rand") })','She slept on it for years. There is a dent in the dragon.')
# ---------------------------------------------------------------- four more grand paintings: the great battles
mur('The Dark Portal',(
 ('Infernal of the Second Wave',3,'M(6, 5, 6, "demon", "", { bc = { dmg(1, "min") } })','It fell out of the sky, and stood up.'),
 ('Dreadlord',3,'M(6, 4, 6, "demon", "lifesteal")','He came through smiling. That was the worst part.'),
 ('Doomguard Captain',4,'M(7, 7, 6, "demon", "charge", { bc = { txt(dmg(2, "fface"), "Deal 2 damage to your hero") } })','He counts the soldiers on the wall. He likes the number.'),
 ('Felguard Elite',3,'M(5, 5, 4, "demon", "rush")','One axe, two arms, no days off.'),
 ('Lord Kazzak',5,'M(10, 9, 9, "demon", "", { bc = { dmg(3, "emin") }, trig = on("edeath", { heal(2, "fface") }) })','He stood at the wrong side of the door for a very long time.'),
 ('Felhound',2,'M(4, 4, 3, "demon", "", { bc = { op("silence", "t") }, tgt = "emin" })','It can smell a mage from two islands away.'),
 ('Orc of the First War',2,'M(5, 5, 4, "humanoid", "rush")','He walked out of a dying world, and he was thirsty.'),
 ('Imp Herald',2,'M(3, 2, 2, "demon", "", { bc = { summon(2, tk("Imp", 1, 1, "Spell_Shadow_SummonImp", "demon")) } })','He reads out the titles. It takes most of the afternoon.'),
 ('Defender of Nethergarde',3,'M(5, 3, 7, "humanoid", "taunt")','He asked for a quiet post by the sea.')))
mur('Mount Hyjal',(
 ('Ancient of War',3,'M(7, 5, 8, "elemental", "taunt")','He was planted here, in case of exactly this.'),
 ('Malfurion Stormrage',4,'M(8, 5, 7, "humanoid", "", { bc = { summon(2, tk("Treant", 2, 2, "Ability_Druid_ForceofNature", "elemental", "taunt")) } })','He asks the forest for help. The whole forest stands up.'),
 ('Tyrande Whisperwind',4,'M(6, 4, 6, "humanoid", "", { bc = { dmg(3, "rand"), heal(3, "fall") } })','The stars fell where she pointed.'),
 ('Thrall',4,'M(7, 5, 6, "humanoid", "", { bc = { dmg(2, "rand"), dmg(2, "rand"), dmg(2, "rand") } })','He held the last camp, and then he held the hill behind it.'),
 ('Archimonde',5,'M(10, 10, 9, "demon", "", { bc = { op("destroy", "t") }, tgt = "emin" })','He climbed all that way for a tree. The tree was ready.'),
 ('Lady Jaina Proudmoore',4,'M(6, 3, 6, "humanoid", "", { bc = { txt(op("freeze", "emin"), "Freeze all enemy minions") } })','She held the first camp until the last cart was gone.'),
 ('Cairne Bloodhoof',3,'M(6, 5, 6, "humanoid", "taunt", { dr = { heal(5, "fface") } })','He came for his friend. He stayed for the mountain.'),
 ('Scourge Ghoul',2,'M(4, 4, 3, "undead", "", { trig = on("kill", { buff(1, 1, "self") }) })','The first ten thousand were only the beginning.'),
 ('Falling Infernal',2,'M(6, 5, 5, "demon", "", { bc = { dmg(2, "rand") } })','The night sky was full of them. So was the lake.')))
mur('The Fall of Lordaeron',(
 ('Cult Necromancer',3,'M(5, 3, 5, "humanoid", "", { eot = { summon(1, tk("Skeleton", 1, 1, "INV_Misc_Bone_HumanSkull_01", "undead")) } })','He sold the farmers their grain. He had read the label.'),
 ('Frost Wyrm',4,'M(8, 7, 6, "undead", "", { bc = { txt(op("freeze", "emin"), "Freeze all enemy minions") } })','It had been dead for an age. Nobody had told the wings.'),
 ('Crypt Fiend',3,'M(5, 4, 5, "undead", "", { bc = { op("root", "randmin") } })','Its people had a kingdom too, before all this.'),
 ('Stitched Abomination',3,'M(6, 5, 7, "undead", "taunt")','Several townspeople, working together at last.'),
 ('Prince Arthas',5,'M(9, 8, 7, "humanoid", "", { trig = on("kill", { summon(1, tk("Risen Footman", 2, 2, "INV_Misc_Bone_HumanSkull_01", "undead")) }) })','He came home with the bells ringing, and went to see the king.'),
 ("Mal'Ganis",4,'M(8, 6, 7, "demon", "", { bc = { op("steal", "randmin") } })','He is a turtle. No, wait. He is a dreadlord.'),
 ('Risen Footman',2,'M(3, 3, 2, "undead", "", { dr = { summon(1, tk("Bones", 1, 1, "INV_Misc_Bone_08", "undead")) } })','He still stands in line. He is still waiting for orders.'),
 ('Last Knight of the Silver Hand',3,'M(6, 4, 5, "humanoid", "taunt shield")','One bridge, one hammer, and enough time for the others.'),
 ('Plague Hound',2,'M(3, 3, 3, "undead", "poison")','It was somebody\'s good dog.')))
mur("Gates of Ahn'Qiraj",(
 ('Caelestrasz',3,'M(7, 6, 6, "dragonkin", "", { bc = { dmg(2, "emin") } })','Red for fire. He went first.'),
 ('Merithra',3,'M(7, 5, 7, "dragonkin", "", { bc = { heal(6, "fall") } })','Green for the dream. She is still asleep in there.'),
 ('Arygos',3,'M(7, 5, 6, "dragonkin", "", { sp = 2 })','Blue for the spell that held the wall.'),
 ('Fandral Staghelm',3,'M(6, 4, 6, "humanoid", "", { bc = { summon(2, tk("Treant", 2, 2, "Ability_Druid_ForceofNature", "elemental")) } })','He lost a son here. He threw the key away himself.'),
 ('Anachronos',5,'M(9, 7, 8, "dragonkin", "", { bc = { txt(op("freeze", "emin"), "Freeze all enemy minions"), draw(1) } })','He sealed the gate for a thousand years. It was nearly enough.'),
 ('High Overlord Saurfang',4,'M(8, 7, 7, "humanoid", "", { trig = on("kill", { buff(2, 2, "self") }) })','He led them all, both colors, over one wall.'),
 ('Qiraji Mindslayer',2,'M(5, 3, 6, "beast", "", { bc = { op("silence", "t") }, tgt = "emin" })','It waited behind a door for all of history, thinking.'),
 ('Anubisath Warbringer',2,'M(6, 5, 7, "giant", "taunt")','The first thing through the gate had to stoop.'),
 ('Imperial Qiraji Destroyer',3,'M(7, 7, 6, "humanoid", "windfury")','Two swords for arms. He has never held a cup of tea.')))
def slug(k): import re; return re.sub('[^a-z0-9]','',k.lower())
for x in CARDS: x['id']=slug(x['key'])
if __name__=='__main__':
    import collections; print(len(CARDS),collections.Counter(x['style'] for x in CARDS)); print(collections.Counter((x['set'],x['tier']) for x in CARDS))
    seen=set()
    for x in CARDS:
        if x['key'] in seen or x['id'] in seen: print('TWICE',x['key'])
        seen|={x['key'],x['id']}
        if len(x['story'])>78: print('LONG',len(x['story']),x['story'])
        if len(x['line'])>30: print('LINE',x['line'])
