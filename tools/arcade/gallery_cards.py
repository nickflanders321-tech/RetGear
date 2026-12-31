"""The gallery: secret rares, alternate paintings, old school prints, class heroes, villains and the three grand paintings.
Everything about a card but its picture is here (the pictures: gallery_art.py); `python3 tools/arcade/gallery.py lua` writes ArcadeGalleryCards.lua.
A card: (style, name, key, tier, line under the name, rule, story). The rule is written with ArcadeRoadCards.lua's helpers; an alternate
painting has none (it plays as the card it is painted from)."""
SETS=[('Old School','First Print: '),('Heroes and Villains','Villain: '),('Grand Paintings','Painting: ')]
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
# ---------------------------------------------------------------- alternate paintings: a second picture of a famous card
def alt(n,line,s): c('alt',ALTSET,'Alt: ',n,5,line,'',s,base=n)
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
def hero(cl,rule,s): c('hero','Heroes and Villains','Hero: ',cl.capitalize(),4,'Class hero',rule,s,cls=cl,k=KC[cl])
hero('WARRIOR','M(6, 5, 6, "humanoid", "rush", { trig = on("hurt", { buff(1, 0, "self"), armor(1) }) })','First in, last out, and never once behind the healer.')
hero('PALADIN','M(7, 4, 6, "humanoid", "shield", { bc = { kw("shield", "fmin") } })','The Light asks for much. It gives back a very good hammer.')
hero('HUNTER','M(6, 4, 5, "humanoid", "", { bc = { summon(1, tk("Loyal Wolf", 3, 3, "Ability_Hunter_Pet_Wolf", "beast", "rush")) } })','The arrow leaves first. The wolf arrives first.')
hero('ROGUE','M(5, 4, 4, "humanoid", "stealth", { bc = { less(1) } })','You were not robbed. You were visited.')
hero('PRIEST','M(6, 3, 7, "humanoid", "", { eot = { heal(2, "fall") } })','She has seen you die eleven times today. She is not angry.')
hero('SHAMAN','M(6, 4, 5, "humanoid", "", { bc = { dmg(2, "emin") } })','Earth, fire, water, wind, and one very patient ancestor.')
hero('MAGE','M(6, 3, 6, "humanoid", "", { bc = { disc("spell"), less(1) }, sp = 1 })','The table is for everyone. The good bread is not.')
hero('WARLOCK','M(6, 4, 5, "humanoid", "", { bc = { summon(1, tk("Infernal", 5, 5, "Spell_Shadow_SummonInfernal", "demon")), txt(dmg(4, "fface"), "Deal 4 damage to your hero") } })','He pays for everything. So does everyone standing near him.')
hero('DRUID','M(7, 4, 6, "humanoid", "", { bc = { summon(3, tk("Treant", 2, 2, "Ability_Druid_ForceofNature", "elemental")) } })','A bear, a cat, a tree and a friend. Pick two.')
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
