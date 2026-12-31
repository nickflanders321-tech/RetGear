"""The road cards: five new sets and the holiday Mythics, all in one place. Everything about a card but its picture is here
(the pictures: road_art.py). `python3 tools/arcade/road.py lua` writes ArcadeRoadCards.lua from it.
A card: (style, name, key or None, tier, line under the name, rule, story). The rule is written with ArcadeSignatures.lua's helpers."""
SETS=[('Legends of the Road','road'),('Famous Places','places'),('Companions and Common Folk','folk'),('The Spellbook','spells'),('Battlegrounds','battle')]
CARDS=[]; SET=None
def begin(s): global SET; SET=s
def c(style,name,tier,line,rule,story,key=None,title=None,cls=None): CARDS.append(dict(set=SET,style=style,name=name,tier=tier,line=line,rule=rule,story=story,key=key or name,title=title or name,cls=cls))
# ---------------------------------------------------------------- 1 Legends of the Road
begin('Legends of the Road')
def leg(n,t,line,rule,story,**k): c('leg' if t>=5 else 'ep' if t==4 else 'ra',n,t,line,rule,story,**k)
leg('Hogger',5,'Gnoll of Elwynn Forest','M(5, 5, 5, "humanoid", "rush", { trig = on("attack", { summon(1, tk("Riverpaw Gnoll", 2, 1, "INV_Misc_Head_Gnoll_01", "humanoid")) }) })','More first adventurers fell to him than to any dragon.')
leg('Stitches',5,'Abomination of Duskwood','M(7, 6, 7, "undead", "taunt", { dr = { dmg(3, "min") } })','The Night Watch hears him long before it sees him.')
leg("Mor'Ladim",4,'Ghost of Raven Hill','M(5, 5, 4, "undead", "stealth", { trig = on("kill", { buff(1, 1, "self") }) })','A paladin once. Grief would not let him rest.')
leg('King Bangalash',4,'White tiger of Stranglethorn','M(6, 5, 4, "beast", "", { bc = { summon(2, tk("Panther", 2, 2, "Ability_Mount_BlackPanther", "beast")) } })','He never hunts alone. You always do.')
leg('Nat Pagle',5,'Angler of Dustwallow Marsh','M(2, 0, 4, "humanoid", "", { eot = { oneof({ draw(1) }, { nop() }, "You have a 1 in 2 chance to draw a card") } })','There is a bigger one down there. There always is.')
leg('Mankrik',4,'Orc of the Barrens','M(4, 4, 4, "humanoid", "", { bc = { tutor("spell"), less(1) } })','Have you seen my wife?')
leg('Princess',3,'Prize pig of the Brackwells','M(3, 2, 3, "beast", "", { bc = { summon(2, tk("Porcine Guard", 1, 1, "Ability_Hunter_Pet_Boar", "beast", "taunt")) } })','Fed better than the farmhands, and she knows it.')
leg('Bellygrub',3,'Great boar of Redridge','M(4, 4, 5, "beast", "", { trig = on("hurt", { buff(1, 0, "self") }) })','She ate the garden. Then the fence. Then the gardener\'s hat.')
leg('Old Blanchy',3,'Horse of the Westfall road','M(2, 1, 4, "beast", "", { eot = { heal(2, "fface") } })','A handful of oats, and she will forgive the whole world.')
leg('Farmer Saldean',2,'Farmer of Westfall','M(2, 2, 2, "humanoid", "", { bc = { heal(4) }, tgt = "friend" })','The stew is his wife\'s. The goretusk liver is your problem.')
leg('Gryan Stoutmantle',4,"Captain of the People's Militia",'M(5, 3, 5, "humanoid", "", { bc = { summon(2, tk("Militia Volunteer", 2, 2, "INV_Sword_04", "humanoid", "taunt")) } })','The king would not send soldiers, so he raised farmers.')
leg('Marshal Dughan',2,'Marshal of Goldshire','M(3, 2, 4, "humanoid", "taunt", { bc = { armor(2) } })','He has written to Stormwind nine times about the gnolls.')
leg('Abercrombie',3,'Hermit of Raven Hill','M(4, 3, 3, "humanoid", "", { dr = { summon(1, tk("Stitched Thing", 4, 4, "Spell_Shadow_RaiseDead", "undead")) } })','Just a few more parts. For a scarecrow, he says.')
leg('Topper McNabb',1,'Beggar of Stormwind','M(1, 1, 1, "humanoid", "", { dr = { coin } })','Shine a copper for an old soldier?')
leg('Innkeeper Farley',1,"Keeper of the Lion's Pride",'M(2, 1, 3, "humanoid", "", { bc = { heal(3, "fface") } })','He never asks where you got the sack of gnoll paws.')
leg("Ol' Sooty",3,'Grizzly of Loch Modan','M(4, 3, 6, "beast", "taunt")','He chased one hunter all the way to the tunnel.')
leg('Vagash',3,'Yeti of Dun Morogh','M(4, 5, 4, "beast", "", { trig = on("kill", { heal(3, "fface") }) })','Three dwarves, one sheep pen, and one very bad evening.')
leg('Sarkoth',2,'Scorpid of the Valley of Trials','M(2, 2, 2, "beast", "poison")','Hana\'zua met it first. He does not recommend it.')
leg('Fizzle Darkstorm',3,'Warlock of Thunder Ridge','M(3, 2, 3, "humanoid", "", { bc = { dmg(2, "rand") }, dr = { summon(1, tk("Imp", 1, 1, "Spell_Shadow_SummonImp", "demon")) } })','A small goblin with a large grudge.')
leg('The Defias Traitor',2,'Prisoner of Westfall','M(3, 3, 3, "pirate", "", { bc = { disc("weapon") } })','He knows the way to Moonbrook. He will not wait for you.')
leg('Old Murk-Eye',4,'Murloc of the Westfall coast','M(4, 2, 4, "murloc", "rush", { bc = { txt(tbuff(1, 1, "murloc"), "Give your other murlocs +1/+1") } })','Every murloc on that beach answers to him.')
leg("Lar'korwi",4,"Ravasaur of Un'Goro Crater",'M(5, 5, 4, "beast", "rush", { trig = on("kill", { summon(1, tk("Ravasaur", 2, 2, "Ability_Hunter_Pet_Raptor", "beast")) }) })','It lets you find the bones. It wants you to look down.')
leg('King Mukla',4,'Gorilla of Jaguero Isle','M(3, 5, 5, "beast", "", { bc = { oppcoin } })','He only wanted the bananas. And the princess. And the island.')
leg("Sin'Dall",3,'Tigress of Stranglethorn','M(4, 4, 3, "beast", "stealth", { dr = { summon(2, tk("Tiger Cub", 1, 1, "Ability_Mount_JungleTiger", "beast")) } })','Hemet has hunted her for three summers. She lets him.')
leg("Bhag'thera",3,'Panther of Stranglethorn','M(5, 5, 4, "beast", "stealth")','Two green eyes in the leaves. Then none.')
leg('Hemet Nesingwary',5,'Hunter of Stranglethorn','M(6, 5, 5, "humanoid", "", { bc = { txt(op("destroy", "emin", { flt = { tribe = "beast" } }), "Destroy all enemy Beasts"), tutor("beast") } })','Ten tigers. Then ten more. Then we shall talk about panthers.')
leg('Baron Revilgaz',4,'Goblin lord of Booty Bay','M(5, 3, 5, "humanoid", "", { bc = { coin, coin }, trig = on("spell", { buff(1, 0, "self") }) })','The bay has one law. He owns it.')
leg('Fleet Master Seahorn',2,'Seafarer of Booty Bay','M(3, 2, 3, "pirate", "", { bc = { IF({ k = "ctrl", tribe = "pirate" }, { draw(1) }, { summon(1, tk("Deckhand", 1, 1, "INV_Helmet_30", "pirate")) }) } })','His ships sail anywhere, except where the Bloodsail are.')
leg('Linken',5,"Lost hero of Un'Goro Crater",'M(6, 4, 5, "humanoid", "", { bc = { wp("Linken\'s Sword of Mastery", 3, 3), armor(3) } })','It was dangerous to go alone. He went alone.')
leg('Tirion Fordring',5,'Hermit of the Eastern Plaguelands','M(8, 6, 6, "humanoid", "taunt shield", { dr = { wp("Fordring\'s Hammer", 5, 3) } })','They took his title and his order. The Light stayed.')
leg('Pamela Redpath',4,'Ghost of Darrowshire','M(3, 1, 4, "undead", "", { eot = { heal(2, "fall") } })','Will you find my dolly? She is lost, like everybody.')
leg('Chromie',5,'Bronze dragon of Andorhal','M(7, 5, 6, "dragonkin", "", { bc = { draw(2), less(2) } })','She read this card yesterday. She liked the ending.')
leg('Highlord Taelan Fordring',4,'Highlord of Hearthglen','M(6, 5, 5, "humanoid", "shield", { dr = { buff(2, 2, "fmin") } })','He took off the crimson, and it cost him everything.')
leg('Reginald Windsor',4,'Marshal of Stormwind','M(6, 5, 6, "humanoid", "", { bc = { txt(op("silence", "t"), "Silence an enemy minion"), txt(dmg(2), "Deal 2 damage to it") }, tgt = "emin" })','He walked through the gate alone. By the keep, every guard walked with him.')
leg('Rexxar',5,"Champion of the Horde",'M(8, 5, 6, "humanoid", "", { bc = { summon(1, tk("Misha", 4, 4, "Ability_Hunter_Pet_Bear", "beast", "taunt")), tbuff(2, 0, "beast") } })','He belongs to no city. The road belongs to him.')
leg('Deathstalker Vincent',2,'Forsaken of Shadowfang Keep','M(2, 3, 2, "undead", "stealth")','The keep has a guest list. He was never on it.')
leg('Tyrant Devilsaur',4,"Hunter of Un'Goro Crater",'M(8, 8, 7, "beast", "", { bc = { txt(op("destroy", "t"), "Destroy an enemy minion with 3 or less Attack") }, tgt = "esmall" })','The ground shakes first. That is all the warning there is.')
leg('Echeyakee',3,'White lion of the Barrens','M(4, 4, 4, "beast", "rush")','Blow the horn, and hold your ground.')
leg("Lakota'mani",3,'Great kodo of the Barrens','M(5, 3, 7, "beast", "taunt", { eot = { armor(1) } })','Earth Shaker, the tauren call him. He walks, and they listen.')
leg('High Overlord Saurfang',5,'Champion of Orgrimmar','M(8, 6, 7, "humanoid", "rush", { fl = { cleave = true }, trig = on("kill", { buff(1, 1, "self") }) })','He has seen every war. He is not proud of all of them.')
def post(n,title,t,line,rule,story): c('post',n,t,line,rule,story,title=title)
post('Zeppelin to Tirisfal','Tirisfal',2,'By zeppelin \u00b7 Daily','S(2, { txt(op("bounce", "t"), "Return a friendly minion to your hand"), less(2) }, "fmin")','Mind the gap. It is two hundred feet deep.')
post('The Deeprun Line','Deeprun',3,'By tram \u00b7 Under the lake','S(3, { draw(2) })','The glass has never cracked. Please do not test it.')
post('Boat to Menethil','Menethil',2,'By sea \u00b7 Next boat soon','S(4, { summon(2, tk("Sailor", 3, 2, "INV_Helmet_30", "pirate", "rush")) })','It left just as you reached the dock. It always does.')
post('Gryphon to Stormwind','Stormwind',2,'By gryphon \u00b7 Two silver','M(3, 3, 2, "beast", "charge")','The best seat in the kingdom has feathers.')
post("Zeppelin to Grom'gol","Grom'gol",2,'By zeppelin \u00b7 Hot weather','S(3, { summon(1, tk("Jungle Troll", 3, 3, "INV_Misc_Head_Troll_01", "humanoid")), coin })','Bring water. Bring a hat. Bring friends.')
post('Boat to Teldrassil','Teldrassil',2,'By sea \u00b7 Night crossing','S(3, { heal(4, "fface"), draw(1) })','The tree appears first. The rest of the world goes quiet.')
post('Bat to the Undercity','Undercity',2,'By bat \u00b7 Mostly at night','M(3, 2, 3, "beast", "lifesteal")','The bat knows the way. The bat does not care for you.')
post('Wind Rider to Thunder Bluff','Thunder Bluff',2,'By wind rider \u00b7 High winds','M(4, 3, 3, "beast", "rush", { bc = { buff(1, 1) }, tgt = "fmin" })','Do not look down until the drums begin.')
post('Hippogryph to Moonglade','Moonglade',3,'By hippogryph \u00b7 Druids only','M(4, 3, 4, "beast", "", { bc = { disc("spell") } })','One glade, two peoples, no quarrels.')
post('Boat to Ratchet','Ratchet',2,'By sea \u00b7 Goblin prices','S(2, { coin, draw(1) })','A ticket costs one coin. Getting off costs two.')
def story(n,t,line,rule,s): c('ink' if n.startswith('Hogger') else 'story',n,t,line,rule,s)
story("Hogger's Last Stand",5,'Story \u00b7 1 of 12','M(8, 7, 7, "humanoid", "rush", { fl = { cleave = true }, trig = on("hurt", { buff(1, 0, "self") }) })','It took forty of them, and a very long lunch.')
story('The March on Darkshire',5,'Story \u00b7 2 of 12','M(9, 6, 8, "undead", "taunt", { eot = { op("destroy", "randmin") } })','Lanterns up. He is on the road again.')
story("Mankrik's Search",4,'Story \u00b7 3 of 12','M(5, 4, 5, "humanoid", "", { dr = { draw(2) } })','He walked right past it.')
story('The Rookery Run',4,'Story \u00b7 4 of 12','S(5, { summon(5, tk("Rookery Whelp", 1, 1, "INV_Misc_Head_Dragon_Black", "dragonkin", "rush")) })','The plan was good. The plan lasted eleven seconds.')
story('The Great Masquerade',5,'Story \u00b7 5 of 12','S(7, { txt(op("silence", "emin"), "Silence all enemy minions"), dmg(3, "emin") })','Every mask in the throne room fell at once.')
story("Pamela's Doll",4,'Story \u00b7 6 of 12','S(3, { revive(1), heal(3, "fface") })','Head, left side, right side. Whole again.')
story('Wait for Me!',3,'Story \u00b7 7 of 12','S(4, { buff(3, 3), kw("taunt") }, "fmin")','He walks slower than you run and faster than you walk.')
story('One More Murloc',3,'Story \u00b7 8 of 12','S(4, { summon(4, tk("Murloc", 2, 1, "INV_Misc_Head_Murloc_01", "murloc")) })','You counted one. You counted wrong.')
story('Something Behind You',4,'Story \u00b7 9 of 12','S(6, { op("destroy", "randmin"), summon(1, tk("Devilsaur", 5, 5, "Ability_Hunter_Pet_Raptor", "beast")) })','The birds went quiet a while ago.')
story('The Long Walk Back',3,'Story \u00b7 10 of 12','S(4, { revive(2) })','Grey hills, no wind, and a light a very long way off.')
story("The Last Mok'Nathal",4,'Story \u00b7 11 of 12','S(5, { summon(1, tk("Huffer", 3, 1, "Ability_Hunter_Pet_Boar", "beast", "charge")), summon(1, tk("Misha", 3, 4, "Ability_Hunter_Pet_Bear", "beast", "taunt")) })','He asks for no company. It follows him anyway.')
story("The Father's Oath",5,'Story \u00b7 12 of 12','S(8, { buff(3, 3, "fmin"), kw("shield", "fmin") })','I will not be silent again.')
# ---------------------------------------------------------------- 2 Famous Places
begin('Famous Places')
def place(n,t,line,rule,story): c('place',n,t,line,rule,story)
place('Booty Bay',4,'Stranglethorn Vale','S(3, { coin, coin, draw(1) })','No Alliance, no Horde, no refunds.')
place('Everlook',3,'Winterspring','S(3, { freeze("t"), draw(1) }, "emin")','A fire, a bed, and forty miles of snow in every direction.')
place('Menethil Harbor',3,'Wetlands','S(4, { summon(2, tk("Harbor Dwarf", 2, 3, "INV_Misc_Head_Dwarf_01", "humanoid", "taunt")) })','The murlocs come up at high tide. Shut the gate.')
place('Darkshire',4,'Duskwood','S(3, { summon(2, tk("Watchman", 2, 1, "INV_Shield_05", "humanoid", "stealth")) })','The lamps are lit at noon here.')
place('Auberdine',2,'Darkshore','S(2, { heal(4), draw(1) }, "friend")','It smells of salt, moss and rain.')
place('Lakeshire',3,'Redridge Mountains','S(3, { summon(1, tk("Bridge Guard", 2, 4, "INV_Shield_05", "humanoid", "taunt")), heal(2, "fface") })','They have been mending that bridge for years.')
place('Thelsamar',2,'Loch Modan','S(2, { heal(3, "fface"), armor(3) })','Blood sausage, dark ale, and a lake to look at.')
place('Sentinel Hill',2,'Westfall','S(3, { summon(2, tk("Militiaman", 2, 1, "INV_Sword_04", "humanoid", "rush")) })','One tower holds the whole plain.')
place('Tarren Mill',4,'Hillsbrad Foothills','S(6, { dmg(3, "emin"), draw(1) })','Southshore is just down the road. That is the trouble.')
place('Hammerfall',2,'Arathi Highlands','S(3, { wp("Prisoner\'s Axe", 3, 2) })','It was a prison. They kept the walls and changed the guards.')
place('Kargath',3,'Badlands','S(4, { summon(2, tk("Outrider", 3, 2, "INV_Misc_Head_Orc_01", "humanoid", "rush")) })','The last hot meal before the Dark Iron.')
place('Stonard',2,'Swamp of Sorrows','S(3, { txt(op("root", "t"), "Root an enemy minion: it can\'t attack"), summon(1, tk("Swamp Jaguar", 2, 2, "Ability_Hunter_Pet_Cat", "beast")) }, "emin")','Dry boots are worth more than gold here.')
place("Grom'gol Base Camp",3,'Stranglethorn Vale','S(4, { summon(2, tk("Axe Thrower", 2, 3, "INV_Misc_Head_Troll_01", "humanoid")), dmg(1, "rand") })','The jungle on one side, the sea on the other, drums in between.')
place('Astranaar',3,'Ashenvale','S(3, { txt(buff(1, 2, "fmin"), "Give your minions +1/+2") })','An island of lamps in a dark forest.')
place('Splintertree Post',2,'Ashenvale','S(4, { dmg(3), summon(1, tk("Lumber Orc", 2, 2, "INV_Axe_09", "humanoid")) }, "emin")','Every tree they take has a neighbour with a bow.')
place('Sun Rock Retreat',1,'Stonetalon Mountains','S(2, { heal(5) }, "friend")','Red stone, warm light, a pool for sore feet.')
place('Stonetalon Peak',1,'Stonetalon Mountains','S(1, { disc("spell"), armor(1) })','The path up is long. The quiet is worth it.')
place('Camp Mojache',2,'Feralas','S(3, { summon(1, tk("Feral Scout", 3, 3, "INV_Misc_Head_Tauren_01", "humanoid", "stealth")) })','Mind the gnolls. And the ogres. And the giants.')
place('Feathermoon Stronghold',3,'Feralas','S(4, { summon(1, tk("Hippogryph", 3, 2, "Ability_Hunter_Pet_WindSerpent", "beast", "rush")), draw(1) })','A fortress on an island at the end of the world.')
place('Bloodhoof Village',1,'Mulgore','S(2, { summon(1, tk("Tauren Brave", 2, 3, "INV_Misc_Head_Tauren_01", "humanoid")) })','Cairne left the village his name, and the plains his heart.')
place('Razor Hill',1,'Durotar','S(1, { dmg(2) }, "emin")','Everybody meets a scorpid here. Some meet two.')
place('Brill',1,'Tirisfal Glades','S(2, { summon(2, tk("Restless Corpse", 1, 1, "Spell_Shadow_AnimateDead", "undead")) })','Population: enough.')
place('Dolanaar',1,'Teldrassil','S(1, { heal(3), armor(1) }, "friend")','The first inn an elf ever pays for.')
place('Northshire Abbey',2,'Elwynn Forest','S(2, { kw("shield") , draw(1) }, "fmin")','It started here: one road, six wolves, no idea.')
place('Cenarion Hold',4,'Silithus','S(6, { summon(2, tk("Hold Warden", 3, 5, "Ability_Druid_ForceofNature", "humanoid", "taunt")) })','Between the hive and the world stand forty tents.')
def dn(n,q,d1,d2,t,s1,s2):
    c('day',n+' by Day',t,'Day print',d1,s1,title=n); c('night',n+' by Night',t+1,'Night print',d2,s2,title=n)
dn('Goldshire','gold','S(2, { summon(2, tk("Villager", 1, 1, "INV_Misc_Note_01", "humanoid")) })','S(3, { summon(2, tk("Villager", 1, 2, "INV_Misc_Note_01", "humanoid", "stealth")) })',1,'Nothing ever happens here before supper.','The windows stay lit until somebody falls off the table.')
dn('Stormwind','sw','S(3, { buff(1, 1, "fmin"), armor(2) })','S(4, { disc("class"), armor(4) })',2,'The heroes of the Second War watch every traveller in.','The lamplighter knows each statue by name.')
dn('Orgrimmar','og','S(3, { buff(2, 0, "fmin", true), wup(1, 1) })','S(4, { dmg(4), dmg(1, "emin") }, "emin")',2,'The gate was built to be looked up at.','Fires on the wall. Nobody sleeps through a war drum.')
dn('Thunder Bluff','tb','S(3, { heal(3, "fall") })','S(4, { summon(1, tk("Spirit Wolf", 2, 3, "Spell_Nature_SpiritWolf", "beast", "taunt")), heal(4, "fface") })',2,'The wind arrives first and leaves last.','From up here, the campfires look like fallen stars.')
dn('Darnassus','dn','S(2, { heal(3, "fface"), kw("stealth") }, "fmin")','S(4, { draw(2), heal(2, "fface") })',2,'Even at midday the light here is green and slow.','The priestesses wake when the moon does.')
dn('The Crossroads','xr','S(3, { draw(1), summon(1, tk("Caravan Kodo", 1, 4, "Ability_Hunter_Pet_TallStrider", "beast", "taunt")) })','S(4, { summon(3, tk("Barrens Scout", 2, 1, "INV_Misc_Head_Orc_01", "humanoid", "stealth")) })',1,'Four roads, one inn, a great deal of shouting.','The shouting stops. The hyenas start.')
def pan(st,rows):
    for i,(n,t,rule,s) in enumerate(rows): c('pan%d'%i,n,t,'%s \u00b7 %d of 3'%(st,i+1),rule,s)
pan('Booty Bay panorama',(('The Bay Bruiser',2,'M(4, 4, 5, "humanoid", "taunt")','Start something. Please.'),('The Harbor at Dusk',3,'S(3, { draw(1), summon(1, tk("Deckhand", 2, 2, "INV_Helmet_30", "pirate")) })','The ship has been in port three days. Nobody asks why.'),('The Bloodsail Buccaneer',2,'M(3, 3, 2, "pirate", "rush", { bc = { coin } })','He counts the guards. Then he counts the coins.')))
pan('Stormwind panorama',(('The Gate Watch',2,'M(3, 2, 4, "humanoid", "taunt", { bc = { armor(2) } })','He salutes everyone. It is easier.'),('The Bridge of Heroes',3,'S(4, { buff(1, 1, "fmin"), draw(1) })','Five statues for the five who walked through the Dark Portal.'),('The Royal Guard',2,'M(4, 3, 4, "humanoid", "shield")','Polished every morning, tested every decade.')))
pan('Orgrimmar panorama',(('The Gate Grunt',2,'M(3, 4, 3, "humanoid", "", { trig = on("hurt", { buff(1, 0, "self") }) })','Lok\'tar, friend. Wipe your feet.'),('The Gates of Durotar',3,'S(5, { summon(2, tk("Grunt", 3, 3, "INV_Misc_Head_Orc_01", "humanoid", "rush")) })','Built from ships, hope and a great many spikes.'),('The Wolf Rider',2,'M(4, 4, 3, "humanoid", "rush", { dr = { summon(1, tk("Wolf", 2, 1, "Ability_Hunter_Pet_Wolf", "beast")) } })','The wolf chose her. It does not discuss it.')))
# ---------------------------------------------------------------- 3 Companions and Common Folk
begin('Companions and Common Folk')
def comp(n,t,rule,s,title=None): c('comp',n,t,'Companion',rule,s,title=title)
comp('Black Tabby',3,'M(1, 2, 1, "beast", "stealth")','It chose you.')
comp('Sprite Darter Hatchling',4,'M(2, 1, 3, "dragonkin", "", { sp = 1 })','It follows whoever is kindest.','Sprite Darter')
comp('Crimson Whelpling',3,'M(2, 2, 2, "dragonkin", "", { bc = { dmg(1) }, tgt = "any" })','It sneezed.')
comp('Mechanical Squirrel',2,'M(1, 1, 1, "mechanical", "", { dr = { draw(1) } })','Acorns not included.')
comp('Prairie Dog',1,'M(1, 1, 2, "beast", "", { eot = { buff(0, 1, "self") } })','It stands up to see you better.')
comp('Azure Whelpling',3,'M(2, 2, 2, "dragonkin", "", { bc = { freeze("t") }, tgt = "emin" })','Your water bottle is now a block of ice.')
comp('Dark Whelpling',3,'M(2, 3, 2, "dragonkin", "", { trig = on("hurt", { buff(1, 0, "self") }) })','Its mother would be furious. Do not look for its mother.')
comp('Hyacinth Macaw',4,'M(2, 2, 2, "beast", "", { bc = { tutor("pirate") } })','It remembers every word a pirate ever said.')
comp('Cockatiel',1,'M(1, 1, 1, "beast", "", { bc = { draw(1) } })','It has opinions about breakfast.')
comp('Great Horned Owl',2,'M(2, 2, 3, "beast", "")','Awake all night, on your shoulder, breathing.')
comp('Snowshoe Rabbit',1,'M(1, 1, 1, "beast", "rush")','You bought it from a dwarf who had forty.')
comp('Worg Pup',3,'M(2, 2, 1, "beast", "rush", { trig = on("kill", { buff(1, 1, "self") }) })','One day it will be as big as a horse. Not today.')
comp('Smolderweb Hatchling',3,'M(2, 1, 2, "beast", "poison")','It only bites people you do not like.')
comp('Disgusting Oozeling',3,'M(1, 1, 2, "beast", "", { dr = { txt(op("disarm", "none"), "Destroy your opponent\'s weapon") } })','It ate your boots. It loves you.')
comp("Lil' Smoky",3,'M(2, 2, 2, "mechanical", "", { dr = { dmg(1, "rand") } })','Shake before use. Stand back.')
comp('Ancona Chicken',2,'M(1, 1, 2, "beast", "", { trig = on("death", { buff(1, 0, "self") }) })','Bought at the Shimmering Flats. Faster than most of the cars.')
comp('Tree Frog',2,'M(1, 1, 3, "beast", "")','Won at the Faire, for the price of a good throw.')
comp('Siamese',2,'M(1, 1, 2, "beast", "stealth")','She allows you to carry her.')
comp('Cornish Rex',1,'M(1, 2, 1, "beast", "")','A gift from a lady with far too many cats.')
comp('Undercity Cockroach',1,'M(1, 1, 1, "beast", "", { dr = { summon(1, tk("Cockroach", 1, 1, "INV_Misc_AhnQirajTrinket_02", "beast")) } })','Step on it. Go on. See what happens.')
comp('Black Kingsnake',2,'M(2, 2, 1, "beast", "poison")','It sleeps in your bag, on the warm side.')
comp('Mini Diablo',4,'M(2, 2, 2, "demon", "", { eot = { dmg(1, "rand") } })','The lord of terror, in travelling size.')
comp('Panda Cub',4,'M(2, 1, 4, "beast", "", { bc = { heal(3, "fface") } })','It is asleep. It was asleep yesterday.')
comp('Zergling',4,'M(2, 2, 1, "beast", "", { bc = { summon(1, tk("Zergling", 2, 1, "Ability_Hunter_Pet_Raptor", "beast", "rush")) } })','There is never only one.')
comp('Murky',5,'M(4, 2, 3, "murloc", "", { bc = { summon(2, tk("Murloc", 2, 1, "INV_Misc_Head_Murloc_01", "murloc")) }, trig = on("summon", { buff(1, 0, "it") }, { tribe = "murloc" }) })','He dances. The whole tavern dances.')
def com(n,t,line,rule,s): c('com',n,t,line,rule,s)
com('Murloc',1,'Murloc \u00b7 every shore','M(1, 1, 2, "murloc", "", { bc = { IF({ k = "ctrl", tribe = "murloc" }, { txt(buff(2, 0, "self"), "gain +2 Attack") }) } })','Mrglglglgl!')
com('Kobold Miner',1,'Kobold \u00b7 every mine','M(2, 2, 3, "humanoid", "")','Mine. Dig. Mine. No, the mine is mine.')
com('Riverpaw Gnoll',1,'Gnoll \u00b7 Elwynn and Westfall','M(2, 3, 1, "humanoid", "rush")','Where there is one, there are six.')
com('Defias Bandit',1,'Defias \u00b7 Westfall','M(2, 3, 1, "pirate", "stealth")','Red mask, quick hands, unpaid wages.')
com('Spirit Healer',4,'Spirit \u00b7 every graveyard','M(5, 0, 7, "undead", "", { eot = { txt(revive(1), "Summon a random friendly minion that died this game") } })','It is not yet your time.')
com('Young Wolf',1,'Beast \u00b7 Northshire Valley','M(1, 2, 1, "beast", "")','Everybody\'s first. Nobody\'s last.')
com('Harvest Watcher',1,'Golem \u00b7 Westfall','M(3, 3, 2, "mechanical", "", { dr = { dmg(1, "emin") } })','Built to bring in the wheat. Now it brings in farmers.')
com('Stormwind City Guard',2,'Human \u00b7 Stormwind','M(4, 3, 5, "humanoid", "taunt")','The bank is by the canal. The auction house is not.')
com('Ironforge Guard',2,'Dwarf \u00b7 Ironforge','M(3, 2, 3, "humanoid", "taunt", { bc = { armor(2) } })','He has stood by the same brazier since the gates were hung.')
com('Undercity Guardian',2,'Abomination \u00b7 the Undercity','M(5, 4, 5, "undead", "taunt")','It gives very good directions, all of them down.')
com('Bluffwatcher',2,'Tauren \u00b7 Thunder Bluff','M(4, 3, 4, "humanoid", "", { bc = { heal(4, "fface") } })','He counts everyone who takes the bridges. He counts them back.')
com('Darnassus Sentinel',2,'Night elf \u00b7 Darnassus','M(3, 3, 2, "humanoid", "stealth")','You did not see her. That is the point.')
com('Razormane Quilboar',1,'Quilboar \u00b7 Durotar','M(2, 2, 2, "humanoid", "", { trig = on("hurt", { dmg(1, "rand") }) })','Thorns outside, worse manners inside.')
com('Splinter Fist Ogre',2,'Ogre \u00b7 Duskwood','M(5, 5, 5, "humanoid", "")','Him not lost. Road is lost.')
com('Bloodscalp Warrior',1,'Troll \u00b7 Stranglethorn','M(3, 3, 2, "humanoid", "", { trig = on("hurt", { buff(2, 0, "self") }) })','The Skullsplitters are across the river. That suits nobody.')
com('Wastewander Bandit',1,'Human \u00b7 Tanaris','M(3, 3, 2, "pirate", "", { dr = { coin } })','Leave the water. Take the road.')
com('Scarlet Warrior',1,'Crusader \u00b7 Tirisfal','M(3, 3, 3, "humanoid", "")','You look a little pale. Hold still.')
com('Dark Iron Dwarf',1,'Dwarf \u00b7 Wetlands','M(3, 2, 3, "humanoid", "", { dr = { dmg(2, "randmin") } })','The bridge was fine before he arrived.')
com('Dragonmaw Grunt',1,'Orc \u00b7 Wetlands','M(3, 4, 2, "humanoid", "")','They lost the dragons. They kept the temper.')
com('Syndicate Rogue',1,'Human \u00b7 Hillsbrad','M(2, 2, 2, "humanoid", "stealth")','A lord\'s son with a borrowed knife.')
com('Slitherblade Naga',2,'Naga \u00b7 Desolace','M(4, 4, 3, "creature", "", { bc = { freeze("t") }, tgt = "enemy" })','They had palaces once. They would like them back.')
com('Witchwing Harpy',1,'Harpy \u00b7 the Barrens','M(2, 2, 1, "humanoid", "windfury")','You hear the laugh first.')
com('Kolkar Wrangler',1,'Centaur \u00b7 the Barrens','M(3, 2, 3, "humanoid", "", { bc = { txt(op("root", "t"), "Net an enemy minion: it can\'t attack") }, tgt = "emin" })','He throws the net, then he asks who you are.')
com('Felmusk Satyr',2,'Satyr \u00b7 Ashenvale','M(3, 3, 3, "demon", "", { bc = { dmg(1) }, tgt = "any" })','He was an elf who said yes to the wrong question.')
com('Ice Thistle Yeti',2,'Yeti \u00b7 Winterspring','M(4, 4, 5, "beast", "")','He would like you to leave the cave. Now, please.')
com('Zhevra Runner',1,'Beast \u00b7 the Barrens','M(1, 1, 1, "beast", "charge")','Four hooves, and somehow only one had a hoof.')
com('Savannah Huntress',1,'Beast \u00b7 the Barrens','M(2, 3, 2, "beast", "")','The pride eats when she says so.')
com('Leper Gnome',1,'Gnome \u00b7 Dun Morogh','M(1, 2, 1, "humanoid", "", { dr = { dmg(2, "eface") } })','He would like his city back. Mind the glow.')
com('Frostmane Troll',1,'Troll \u00b7 Dun Morogh','M(2, 2, 3, "humanoid", "")','Was here before the dwarves, and before the snow.')
com('Lazy Peon',2,'Orc \u00b7 Valley of Trials','M(2, 0, 5, "humanoid", "", { trig = on("hurt", { buff(3, 0, "self") }) })','Zug zug. Five more minutes.')
# ---------------------------------------------------------------- 4 The Spellbook
begin('The Spellbook')
def sp(cl,rows):
    for n,t,rule,s in rows: c('page',n,t,cl.capitalize()+' spell',rule,s,cls=cl.upper())
sp('warrior',(('Battle Shout',1,'S(2, { buff(1, 0, "fmin"), armor(4) })','They can hear it in Lakeshire.'),
 ('Whirlwind',2,'S(3, { dmg(2, "emin"), armor(2) })','Stand anywhere you like. It is all one place.'),
 ('Mortal Strike',3,'S(3, { dmg(4), txt(op("silence", "t"), "Silence it") }, "emin")','Some wounds do not listen to healers.'),
 ('Shield Wall',4,'S(4, { armor(10), draw(1) })','Behind it, there is time for a deep breath.'),
 ('Recklessness',5,'S(5, { hero(6), txt(kw("rush", "fmin"), "Give your minions Rush"), dmg(2, "fface") })','No plan, no shield, no witnesses.')))
sp('paladin',(('Holy Wrath',1,'S(2, { dmg(1, "emin"), heal(2, "fface") })','The undead hate this one trick.'),
 ('Exorcism',2,'S(3, { dmg(4) }, "emin")','Out. And do not come back as something else.'),
 ('Blessing of Protection',3,'S(2, { buff(0, 2), kw("shield"), kw("taunt") }, "fmin")','Always on the wrong person.'),
 ('Lay on Hands',4,'S(6, { heal(10), draw(2) }, "friend")','Once an hour, somebody gets a miracle.'),
 ('Divine Intervention',5,'S(4, { txt(op("destroy", "t"), "Destroy a friendly minion"), kw("shield", "fmin"), buff(1, 1, "fmin") }, "fmin")','One stays down, so the others can stand up again.')))
sp('hunter',(('Multi-Shot',1,'S(2, { txt(split(4), "Deal 4 damage randomly split among all enemies") })','One bowstring, several apologies.'),
 ('Freezing Trap',2,'S(2, { freeze("t"), txt(op("root", "t"), "It can\'t attack until it is silenced") }, "emin")','Click.'),
 ('Tame Beast',3,'S(4, { summon(1, tk("New Friend", 4, 4, "Ability_Hunter_BeastCall", "beast", "taunt")) })','Twenty seconds of being bitten, and then a friend for life.'),
 ('Aimed Shot',4,'S(6, { dmg(7), IF({ k = "ctrl", tribe = "beast" }, { draw(1) }) }, "any")','Three seconds of holding your breath.'),
 ('Feign Death',5,'S(3, { armor(6), tax(2), draw(1) })','Do not laugh. Do not breathe. Do not laugh.')))
sp('rogue',(('Eviscerate',1,'S(2, { dmg(2) }, "any", { combo = { txt(dmg(4), "Deal 4 instead") } })','Five points, one full stop.'),
 ('Sap',2,'S(3, { txt(op("bounce", "t"), "Return an enemy minion to its owner\'s hand"), less(1) }, "emin")','He will wake up with a headache and no purse.'),
 ('Ambush',3,'S(3, { dmg(4) }, "emin", { combo = { txt(dmg(4), "Also draw a card"), hide(draw(1)) } })','The last thing you hear is nothing.'),
 ('Sprint',4,'S(6, { draw(4) })','Fifteen seconds is a very long way.'),
 ('Vanish',5,'S(5, { txt(op("bounce", "min"), "Return all minions to their owners\' hands"), coin })','There was a rogue here.')))
sp('priest',(('Power Word: Shield',1,'S(1, { buff(0, 3), heal(1, "fface") }, "fmin")','Pop. That was the sound of it working.'),
 ('Shadow Word: Pain',2,'S(2, { txt(op("destroy", "t"), "Destroy an enemy minion with 3 or less Attack"), heal(2, "fface") }, "esmall")','A small word. It takes a while.'),
 ('Psychic Scream',3,'S(6, { op("root", "emin"), heal(3, "fface") })','They ran into the next room. The next room was full.'),
 ('Resurrection',4,'S(5, { revive(2), heal(3, "fface") })','Up you get. Your gear is under the ogre.'),
 ('Mind Control',5,'S(9, { op("steal", "t") }, "emin")','Look at that. He is on our side now.')))
sp('shaman',(('Earth Shock',1,'S(2, { op("silence", "t"), txt(dmg(2), "Deal 2 damage to it") }, "emin")','You were saying something?'),
 ('Ghost Wolf',2,'S(2, { summon(1, tk("Ghost Wolf", 3, 2, "Spell_Nature_SpiritWolf", "beast", "rush")) })','The long roads are shorter on four feet.'),
 ('Chain Lightning',3,'S(4, { dmg(3), dmg(1, "emin") }, "emin")','The second one never sees it coming.'),
 ('Windfury Totem',4,'S(4, { txt(kw("windfury"), "Give a friendly minion Windfury"), buff(1, 1, "fmin") }, "fmin")','Hit it twice. Then twice again.'),
 ('Reincarnation',5,'S(6, { revive(3) })','An ankh, a breath, and back to work.')))
sp('mage',(('Frost Nova',1,'S(2, { freeze("emin") })','Everybody hold still. Thank you.'),
 ('Blink',2,'S(1, { armor(2), draw(1) })','Twenty yards forward. Usually off a cliff.'),
 ('Polymorph',3,'S(5, { op("transform", "t", { tok = tk("Sheep", 1, 1, "Spell_Nature_Polymorph", "beast") }), draw(1) }, "min")','His friends are still not sure what to say.'),
 ('Blizzard',4,'S(7, { dmg(3, "emin"), freeze("emin") })','Bring a cloak. Bring two.'),
 ('Pyroblast',5,'S(9, { dmg(10) }, "any")','Six seconds is a long time to regret something.')))
sp('warlock',(('Death Coil',1,'S(3, { dmg(3), heal(3, "fface") }, "any")','It takes a little from you and gives it to him.'),
 ('Fear',2,'S(3, { op("bounce", "t"), dmg(1, "fface") }, "emin")','He is still running. That was Tuesday.'),
 ('Hellfire',3,'S(5, { dmg(3, "all"), draw(1) })','It burns him too. He seems to like it.'),
 ('Ritual of Summoning',4,'S(5, { tutor("minion"), tutor("minion"), less(2) })','It takes three people, and two are looking at the map.'),
 ('Inferno',5,'S(8, { dmg(2, "emin"), summon(1, tk("Infernal", 6, 6, "Spell_Shadow_SummonInfernal", "demon")) })','A falling star with fists.')))
sp('druid',(('Entangling Roots',1,'S(1, { txt(op("root", "t"), "Root an enemy minion: it can\'t attack"), txt(dmg(1), "Deal 1 damage to it") }, "emin")','The grass has decided you should stay.'),
 ('Starfire',2,'S(5, { dmg(5), draw(1) }, "any")','The stars are far away. Their light is not.'),
 ('Innervate',3,'S(0, { mana(2) })','Everyone is suddenly very friendly to the druid.'),
 ('Rebirth',4,'S(4, { revive(1), draw(1) })','No, you may not choose who. The raid has already voted.'),
 ('Tranquility',5,'S(6, { heal(6, "fall"), draw(2) })','For ten seconds, nobody in the forest is in pain.')))
# ---------------------------------------------------------------- 5 Battlegrounds
begin('Battlegrounds')
def bg(st,n,t,line,rule,s,**k): c(st,n,t,line,rule,s,**k)
bg('two','Warsong Gulch',3,'Battleground','S(3, { txt(op("root", "t"), "Hold an enemy minion: it can\'t attack"), draw(1) }, "emin")','The flag is always in the tunnel.')
bg('two','Arathi Basin',3,'Battleground','S(5, { summon(3, tk("Defender", 2, 2, "INV_Shield_05", "humanoid", "taunt")) })','Nobody is guarding the farm.')
bg('two','Alterac Valley',4,'Battleground','S(7, { summon(1, tk("Commander", 5, 5, "INV_Misc_Head_Orc_01", "humanoid", "rush")), dmg(2, "emin") })','Some matches are still going.')
bg('al','Vanndar Stormpike',5,'Alliance general','M(8, 6, 7, "humanoid", "taunt", { bc = { buff(1, 1, "fother") } })','Stormpikes, to me! He has shouted it for thirty hours.')
bg('ho',"Drek'Thar",5,'Horde general','M(9, 6, 6, "humanoid", "windfury", { bc = { summon(2, tk("Frostwolf", 3, 3, "Ability_Hunter_Pet_Wolf", "beast")) } })','Blind, old, and still the last one standing.')
bg('al','Captain Balinda Stonehearth',4,'Alliance captain','M(6, 4, 5, "humanoid", "", { bc = { summon(1, tk("Water Elemental", 3, 4, "Spell_Frost_SummonWaterElemental", "elemental")) }, sp = 1 })','She holds the bunker road with ice and good posture.')
bg('ho','Captain Galvangar',4,'Horde captain','M(6, 5, 6, "humanoid", "", { fl = { cleave = true } })','Iceblood Garrison has one door. He is the door.')
bg('ho','Korrak the Bloodrager',3,'Frostmane chieftain','M(5, 5, 5, "humanoid", "", { trig = on("hurt", { buff(2, 0, "self") }) })','Both sides want his graveyard. He wants both sides.')
bg('al','Silverwing Sentinel',1,'Alliance scout','M(3, 3, 2, "humanoid", "", { bc = { dmg(1) }, tgt = "any" })','These woods were not yours to cut.')
bg('ho','Warsong Outrider',1,'Horde scout','M(3, 3, 2, "humanoid", "rush")','The lumber must reach the Horde. So must the flag.')
bg('al','Stormpike Defender',1,'Alliance soldier','M(3, 1, 5, "humanoid", "taunt")','A dwarf in a doorway is a kind of wall.')
bg('ho','Frostwolf Legionnaire',1,'Horde soldier','M(4, 4, 4, "humanoid", "")','This valley was home before it was a battlefield.')
bg('al','Stormpike Ram Rider Commander',2,'Alliance cavalry','M(4, 3, 3, "humanoid", "rush", { dr = { summon(1, tk("War Ram", 2, 2, "Ability_Mount_MountainRam", "beast")) } })','First he needs a ram. Go and fetch him a ram.',title='Ram Rider Commander')
bg('ho','Frostwolf Wolf Rider Commander',2,'Horde cavalry','M(4, 3, 3, "humanoid", "", { bc = { summon(1, tk("Frostwolf", 2, 2, "Ability_Hunter_Pet_Wolf", "beast", "rush")) } })','The wolves need hides, collars, and somebody brave.',title='Wolf Rider Commander')
bg('al','Wing Commander Slidore',2,'Alliance flight','M(4, 3, 3, "humanoid", "", { bc = { dmg(2, "rand") } })','He will fly when somebody frees him from that tower.')
bg('ho','Wing Commander Guse',2,'Horde flight','M(4, 3, 3, "humanoid", "", { bc = { dmg(1, "emin") } })','He has a beacon, a bat, and a poor sense of humour.')
# ---------------------------------------------------------------- 6 the holidays' own Mythics (they come from the holiday packs)
begin(None)
HOL=[('lun','Lunar Festival','Omen'),('lov','Love is in the Air','Kwee Q. Peddlefeet'),('egg',"Children's Week",'Orphan Matron Nightingale'),('sun','Midsummer Fire Festival','Festival Flamekeeper'),('hal',"Hallow's End",'Wickerman Guardian'),('win','Feast of Winter Veil','Greatfather Winter')]
def hol(st,h,n,rule,s): c(st,n,7,h+' \u00b7 Mythic',rule,s,key='Mythic: '+h)
hol('lun','Lunar Festival','Omen','M(9, 8, 8, "beast", "rush", { trig = on("attack", { dmg(2, "eall") }) })','Once a demigod, then a curse, and every year a bonfire night.')
hol('lov','Love is in the Air','Kwee Q. Peddlefeet','M(8, 3, 5, "humanoid", "", { bc = { op("steal", "randmin") } })','He never misses. That is the trouble with him.')
hol('egg',"Children's Week",'Orphan Matron Nightingale','M(6, 3, 6, "humanoid", "", { bc = { summon(2, tk("Orphan", 1, 2, "INV_Misc_Toy_07", "humanoid", "shield")) }, eot = { buff(1, 1, "fother") } })','One week a year, every one of them has a hero to follow.')
hol('sun','Midsummer Fire Festival','Festival Flamekeeper','M(7, 5, 6, "humanoid", "", { eot = { dmg(1, "eall"), buff(1, 0, "fother") } })','The fire must not go out. It is not going to go out.')
hol('hal',"Hallow's End",'Wickerman Guardian','M(8, 6, 8, "undead", "taunt", { dr = { dmg(3, "emin"), summon(2, tk("Ember Spirit", 2, 2, "Spell_Fire_Fire", "undead")) } })','They built him to burn. He has not forgotten.')
hol('win','Feast of Winter Veil','Greatfather Winter','M(7, 5, 7, "humanoid", "", { eot = { txt({ op = "draw", n = 1 }, "Draw a card"), heal(2, "fface") } })','He knows who sold the gifts. He brought more anyway.')
def slug(k): import re; return re.sub('[^a-z0-9]','',k.lower())
if __name__=='__main__':
    import collections; print(len(CARDS)); print(collections.Counter((x['set'],x['tier']) for x in CARDS))
    seen=set(); T=[l.rstrip('\n').split('\t') for l in open('tools/harness/.cache/t/road/names.tsv',encoding='utf-8')]; old={r[2]:r for r in T}|{r[5]:r for r in T if len(r)>5 and r[5]}
    for x in CARDS:
        k=x['key']
        if k in seen: print('TWICE',k)
        seen.add(k)
        if k in old or (x['name'] in old and x['tier']<7): print('TAKEN',k,old.get(k) or old.get(x['name']))
        if len(x['story'])>78: print('LONG',len(x['story']),x['story'])
