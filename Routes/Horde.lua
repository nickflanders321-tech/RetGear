-- Waypath+ Horde leveling route: the zones and dungeons every Horde character
-- shares once the starting zones are done. Races add their starting zones and
-- classes their milestones (see Races/ and Classes/).
-- kind: "zone" = questing zone, "dungeon" = dungeon to run at that level.
-- o = position in the merged route (keeps the order the route was written in).
local _, RG = ...
local H = { faction = "Horde", gen = true }   -- gen: zone quest steps come from Routes/Generated.lua (letter X)

H.route = {
  { o = 6, from = 15, to = 22, kind = "dungeon", zone = "Ruins of Lordaeron", hub = "Undercity", notes = "New Forsaken dungeon in the ruins above Undercity (take the Orgrimmar zeppelin to Tirisfal if you started in Kalimdor). Several quests, with good weapon rewards." },
  { o = 21.5, from = 35, to = 42, kind = "dungeon", zone = "The Drowned City", hub = "Stranglethorn Vale", notes = "New Forever dungeon (35-42), off the coast of Stranglethorn Vale. The entrance is underwater: fly to Grom'gol, swim west past The Vile Reef and dive into the Sunken Hollow cave (about 21.4, 27.9), where Brinescale naga swim around the portal." },
  { o = 23.5, from = 40, to = 47, kind = "dungeon", zone = "Krol'dok Stronghold", hub = "Riverglades", notes = "New Forever dungeon (40-45; first shown as 40-55, Blizzard corrected it): an outdoor ogre stronghold in the north of Riverglades. The entrance is reported to be a cave west of the fortress's big gates (about 37.5, 37.5), north-west of Rog'mar." },
  { o = 30.5, from = 48, to = 55, kind = "dungeon", zone = "Alcaz Prison", hub = "Dustwallow Marsh", notes = "New Forever dungeon (48-55) in the prison on Alcaz Island, off the north-east coast of Dustwallow Marsh. No boat or flight reaches the island: fly to Brackenwall Village, ride east to the coast, swim to the pier on the island's west shore and walk north to the prison (about 75.0, 14.7); the portal is down the stairs in its cellar." },
  { o = 38.8, from = 55, to = 60, kind = "dungeon", zone = "Blackmaw Hold", hub = "Azshara", notes = "New Forever dungeon (55-60) under Darkwhisper Gorge in northern Azshara. Fly to Valormok and ride north-east to the furbolg tunnel under a carved bear-head lintel (about 38.7, 33.4, meeting stone beside it); the portal is at the top of the tunnel, so keep your mount." },
  { o = 38.9, from = 58, to = 60, kind = "dungeon", zone = "The Shaper's Terrace", hub = "Un'Goro Crater", notes = "New Forever dungeon (58-60) on the northern rim of Un'Goro Crater, right above Marshal's Refuge: take the stone stairs east of the camp up to the titan doorway (about 48.1, 6.1)." },
  { o = 7, from = 13, to = 18, kind = "dungeon", zone = "Ragefire Chasm", hub = "Orgrimmar", notes = "Inside Orgrimmar, in the Cleft of Shadow. Undead: take the zeppelin from outside Undercity." },
  { o = 8, from = 15, to = 24, kind = "dungeon", zone = "Wailing Caverns", hub = "The Barrens", notes = "Grab the dungeon quests at the Crossroads first." },
  { o = 9, from = 18, to = 26, kind = "zone",    zone = "The Barrens", hub = "The Crossroads / Camp Taurajo", fp = "Crossroads", notes = "Lots of quests, with good weapon rewards at Camp Taurajo." },
  { o = 11, from = 20, to = 30, kind = "dungeon", zone = "Shadowfang Keep", hub = "Silverpine Forest", notes = "In Silverpine Forest, south of The Sepulcher. From Kalimdor, take the Orgrimmar zeppelin to Tirisfal." },
  { o = 12, from = 18, to = 27, kind = "zone",    zone = "Stonetalon Mountains", hub = "Sun Rock Retreat", fp = "Sun Rock Retreat", notes = "Miners: Tin and a little Iron." },
  { o = 13, from = 24, to = 32, kind = "dungeon", zone = "Blackfathom Deeps", hub = "Ashenvale", notes = "On the Ashenvale coast, by Zoram'gar Outpost." },
  { o = 14, from = 21, to = 31, kind = "zone",    zone = "Hillsbrad Foothills", hub = "Tarren Mill", fp = "Tarren Mill", notes = "Good mix with Ashenvale. Miners: Tin and Silver." },
  { o = 15, from = 22, to = 30, kind = "zone",    zone = "Ashenvale", hub = "Splintertree Post", fp = "Splintertree Post", notes = "" },
  { o = 15.5, from = 26, to = 33, kind = "dungeon", zone = "Excavation Site", hub = "Wetlands", notes = "New Forever dungeon in the Wetlands (26-33)." },
  { o = 15.7, from = 28, to = 35, kind = "dungeon", zone = "City of Dalaran", hub = "Alterac Mountains / Hillsbrad", notes = "New Forever dungeon: the sealed city of Dalaran (28-35). Tarren Mill is the closest Horde town." },
  { o = 16, from = 29, to = 38, kind = "dungeon", zone = "Razorfen Kraul", hub = "The Barrens", notes = "South of Camp Taurajo in The Barrens." },
  { o = 16.5, from = 29, to = 38, kind = "dungeon", zone = "Gnomeregan", hub = "Dun Morogh", notes = "Deep in Alliance land (Dun Morogh): most Horde groups skip it unless a quest sends them." },
  { o = 17, from = 26, to = 35, kind = "zone",    zone = "Thousand Needles", hub = "Freewind Post", fp = "Freewind Post", notes = "Miners: Iron starts showing up." },
  { o = 18, from = 33, to = 40, kind = "zone",    zone = "Arathi Highlands", hub = "Hammerfall", fp = "Hammerfall", notes = "Its quests are 34-42 in Forever, so come at 33, not 30. Miners: great Iron and Gold." },
  { o = 19, from = 31, to = 40, kind = "zone",    zone = "Desolace", hub = "Shadowprey Village", fp = "Shadowprey", notes = "Kolkar and centaur quests. The Gelkis and Magram (Valley of Bones) centaur quests now start at 38 and lead into Shen'dralas: Uthek the Wise in Gelkis Village gives the first one when you come back for that zone. Miners: Iron." },
  { o = 20, from = 30, to = 38, kind = "dungeon", zone = "Scarlet Monastery Graveyard", hub = "Tirisfal Glades", notes = "North-east Tirisfal Glades, past Brill (Orgrimmar zeppelin to Tirisfal from Kalimdor). The Graveyard wing: the first, and shortest." },
  { o = 20.02, from = 33, to = 41, kind = "dungeon", zone = "Scarlet Monastery Library", hub = "Tirisfal Glades", notes = "North-east Tirisfal Glades, past Brill (Orgrimmar zeppelin to Tirisfal from Kalimdor). The Library wing: Houndmaster Loksey and Arcanist Doan." },
  { o = 20.04, from = 36, to = 44, kind = "dungeon", zone = "Scarlet Monastery Armory", hub = "Tirisfal Glades", notes = "North-east Tirisfal Glades, past Brill (Orgrimmar zeppelin to Tirisfal from Kalimdor). The Armory wing: Herod." },
  { o = 20.06, from = 38, to = 46, kind = "dungeon", zone = "Scarlet Monastery Cathedral", hub = "Tirisfal Glades", notes = "North-east Tirisfal Glades, past Brill (Orgrimmar zeppelin to Tirisfal from Kalimdor). The Cathedral wing: Scarlet Commander Mograine and High Inquisitor Whitemane." },
  { o = 21, from = 32, to = 45, kind = "zone",    zone = "Stranglethorn Vale", hub = "Grom'gol Base Camp", fp = "Grom'gol", notes = "Nesingwary hunting quests. Miners: Iron and Mithril up north." },
  { o = 22, from = 36, to = 45, kind = "zone",    zone = "Dustwallow Marsh", hub = "Brackenwall Village", fp = "Brackenwall", notes = "" },
  { o = 22.5, from = 37, to = 46, kind = "dungeon", zone = "Razorfen Downs", hub = "The Barrens / Thousand Needles", notes = "South end of The Barrens, at the top of the Thousand Needles road." },
  { o = 23, from = 36, to = 44, kind = "zone",    zone = "Riverglades", hub = "Rog'mar", fp = "Rog'mar", notes = "New Forever zone (36-44): take the Steamwheedle boat from Tanaris to Powderfuse Port, or walk in: the new fork off the Redridge road to the Burning Steppes (Blackrock Pass), from the Badlands north of Twilight's Shroud (fly to Kargath), or from the Swamp of Sorrows through Redridge Pass (fly to Stonard). Your base is Rog'mar (wind rider master Grakna; its flight point links to Kargath, Flame Crest, Hammerfall and Stonard); Powderfuse Port is neutral. The Boulderrock Ogres (former Twilight's Hammer) are your allies here; their settlement Bolder'ok is in the north. Quest hubs: Rog'mar itself (Krom'rosh, Tan'jani, Kreza Darkthorn and Neza Bloodsnout, about 59, 45), Powderfuse Port on the east coast (the goblins Friz Frazzlespark, Wharfmaster Whizzbuzz and Argo Brinewhistle, about 78, 53) and Clugfist at Bolder'ok in the far north (64.9, 16.8), whose Clugfist's Decree goes back to Krom'rosh. Commander Aggro'gosh at Grom'gol sends you here with Report to Rog'mar. Powderfuse Port has a neutral flight point in the game files, but no flight master was seen there in the beta: check on arrival. More quests fill in as WoW Forever's quest data grows." },
  { o = 23.7, from = 38, to = 43, kind = "zone",    zone = "Shen'dralas", hub = "Shen'dralas", notes = "New Forever zone (38-43): elven ruins and the centaur clans' valley south of Desolace, through the Valley of Bones. No flight point inside: fly to Shadowprey Village and ride east to Gelkis Village, where Uthek the Wise (Desolace 36.2, 79.2) gives Valley of Bones and sends you on to Nerlokh (20.9, 22.7). Gelkis side: Nerlokh (Ravaging Ravagers, Outing Outcasts, Saving Our Own, Bone Burying; Checking Things Out is Horde only) and Rokren (34.1, 77.9, the escort Going Home). Magram side: Orgrul (35.7, 12.7) and Hagiak (59.3, 53.9). Launch guides say the two clans are rivals: each chain's finale raises one and costs a lot of standing with the other, so pick one. Crafters: Gelkis sells Enchanting, Tailoring and Leatherworking recipes at Honored, Magram Alchemy, Blacksmithing and Engineering." },
  { o = 24, from = 38, to = 45, kind = "zone",    zone = "Badlands", hub = "Kargath", fp = "Kargath", notes = "Uldaman is here. Miners: Mithril." },
  { o = 25, from = 41, to = 51, kind = "dungeon", zone = "Uldaman", hub = "Badlands", notes = "In the north of the Badlands, near Kargath." },
  { o = 26, from = 38, to = 45, kind = "zone",    zone = "Swamp of Sorrows", hub = "Stonard", fp = "Stonard", notes = "Stonard quests, and Threat From the Sea for a weapon reward." },
  { o = 27, from = 41, to = 50, kind = "zone",    zone = "Tanaris", hub = "Gadgetzan", fp = "Gadgetzan", notes = "Zul'Farrak is here. Miners: Mithril and Truesilver." },
  { o = 28, from = 44, to = 54, kind = "dungeon", zone = "Zul'Farrak", hub = "Tanaris", notes = "" },
  { o = 29, from = 42, to = 50, kind = "zone",    zone = "Feralas", hub = "Camp Mojache", fp = "Camp Mojache", notes = "Camp Mojache quests; Weapons of Spirit has weapon rewards." },
  { o = 30, from = 46, to = 55, kind = "dungeon", zone = "Maraudon", hub = "Desolace", notes = "In Desolace, west of Shadowprey Village's road. Long dungeon: do the wings in two runs." },
  { o = 31, from = 44, to = 52, kind = "zone",    zone = "The Hinterlands", hub = "Revantusk Village", fp = "Revantusk", notes = "Miners: Mithril and Truesilver." },
  { o = 32, from = 48, to = 54, kind = "zone",    zone = "Searing Gorge", hub = "Thorium Point", fp = "Thorium Point", notes = "Miners: Mithril, Truesilver and early Thorium." },
  { o = 33, from = 50, to = 55, kind = "zone",    zone = "Un'Goro Crater", hub = "Marshal's Refuge", fp = "Marshal's Refuge", notes = "Miners: Thorium everywhere." },
  { o = 33.5, from = 50, to = 60, kind = "dungeon", zone = "The Temple of Atal'Hakkar", hub = "Swamp of Sorrows", notes = "The Sunken Temple, in the Swamp of Sorrows. Stonard is the closest Horde town." },
  { o = 34, from = 52, to = 60, kind = "dungeon", zone = "Blackrock Depths", hub = "Searing Gorge / Burning Steppes", notes = "Huge dungeon under Blackrock Mountain: plan two or three runs." },
  { o = 35, from = 51, to = 55, kind = "zone",    zone = "Felwood", hub = "Bloodvenom Post", fp = "Bloodvenom", notes = "" },
  { o = 36, from = 50, to = 58, kind = "zone",    zone = "Burning Steppes", hub = "Flame Crest", fp = "Flame Crest", notes = "Miners: Thorium." },
  { o = 37, from = 55, to = 60, kind = "zone",    zone = "Winterspring", hub = "Everlook", fp = "Everlook", notes = "Miners: rich Thorium." },
  { o = 37.5, from = 50, to = 58, kind = "zone",    zone = "Azshara", hub = "Valormok", fp = "Valormok", notes = "Few quests, in the Horde camp at Valormok. Most players pass through on the way to a better zone." },
  { o = 39, from = 57, to = 60, kind = "zone",    zone = "Mount Hyjal", hub = "Elderwild", fp = "Tainted Foothills", notes = "New Forever zone, levels 57-60: through Darkwhisper Gorge in southern Winterspring, or fly from Everlook to the Tainted Foothills (both factions; the Summit of Eternity flight point, the main hub near Nordrassil, is further in). The Guardians of Hyjal reputation starts here. The Cenarion Circle is rebuilding here; the Hyjal Summit (20) and Barrow Deeps (10) raids open December 9. Horde quests start at Elderwild, the camp both factions share in the far west (about 14, 54): Zet'gan, Kal'tinzan and Ortak Lomgok give them; Abigail Sawyer in Undercity sends you with Grain of Memory, and Zet'gan's To the Summit of Eternity leads on to the World Tree. Hyjal quests start at level 57 (some need 58-60 later). Coming in on the road from Winterspring, Thark Gorax (80, 71) gives Farsight Guided and Ketharas (73, 82) the first long chain. The Summit of Eternity has an inn (Sebelia, 71, 52) and a flight master (Fayran Elthas, 69, 47). Elites on the road in from Winterspring and in the zone (Celastrus the Bitter, Sunderbark, the Awakened Fel Ash Slime): bring a group for those. About 100 Hyjal quests are in the game; more steps appear as WoW Forever's quest data adds them." },
  { o = 38.7, from = 55, to = 60, kind = "zone",    zone = "Silithus", hub = "Cenarion Hold", fp = "Cenarion Hold", notes = "Endgame quests; most are level 60. Cenarion Hold takes both factions." },
  { o = 38, from = 52, to = 60, kind = "zone",    zone = "Western & Eastern Plaguelands", hub = "The Bulwark / Light's Hope", fp = "Light's Hope", notes = "Tirion Fordring's chain ends in Mark of Fordring." },
  { o = 39.1, from = 54, to = 60, kind = "dungeon", zone = "Dire Maul East", hub = "Feralas", notes = "Dire Maul's east wing (Warpwood Quarter), in central Feralas. Pusillin, who runs ahead of you, drops the Crescent Key that opens the west wing." },
  { o = 39.13, from = 56, to = 60, kind = "dungeon", zone = "Dire Maul West", hub = "Feralas", notes = "Dire Maul's west wing (Capital Gardens): Immol'thar's pylons, Prince Tortheldrin and the library. Needs the Crescent Key from Dire Maul East." },
  { o = 39.16, from = 56, to = 60, kind = "dungeon", zone = "Dire Maul North", hub = "Feralas", notes = "Dire Maul's north wing (Gordok Commons): the ogres and King Gordok. Leave the guards alive for the tribute run. Needs the Crescent Key from Dire Maul East." },
  { o = 39.2, from = 55, to = 60, kind = "dungeon", zone = "Lower Blackrock Spire", hub = "Searing Gorge / Burning Steppes", notes = "In Blackrock Mountain, between Searing Gorge and Burning Steppes. Vaelan, near the start, gives the quest for the key to Upper Blackrock Spire." },
  { o = 39.3, from = 58, to = 60, kind = "dungeon", zone = "Stratholme Living", hub = "Eastern Plaguelands", notes = "In the north-west of the Eastern Plaguelands. Stratholme's main gate: the Scarlet side and Balnazzar." },
  { o = 39.32, from = 58, to = 60, kind = "dungeon", zone = "Stratholme Undead", hub = "Eastern Plaguelands", notes = "In the north-west of the Eastern Plaguelands. Stratholme's service entrance: the Scourge side and Baron Rivendare." },
  { o = 39.4, from = 58, to = 60, kind = "dungeon", zone = "Scholomance", hub = "Western Plaguelands", notes = "On Caer Darrow, in the lake in the south of the Western Plaguelands." },
  { o = 39.5, from = 59, to = 60, kind = "dungeon", zone = "Upper Blackrock Spire", hub = "Searing Gorge / Burning Steppes", notes = "Same entrance as Lower Blackrock Spire; needs the key from Vaelan's quest in Lower Spire." },
}

-- Dungeon quests to collect before each run (Horde), and the level to head
-- over. go = when to start going; prep = when to start picking up quests.
-- Quest givers are from the original game; Forever may move some of them.
H.dungeons = {
  -- (not on the Horde leveling route: the tracker's dungeon menu only)
  ["The Deadmines"] = { go = 18, prep = 15, from = 17, to = 26, quests = {} },
  ["The Drowned City"] = { go = 35, prep = 33, quests = {
    { "The Drowned City", "Kin'weelay", "Stranglethorn Vale, Grom'gol Base Camp" },
    { "The Only Good Brinescale...", "Commander Aggro'gosh", "Stranglethorn Vale, Grom'gol Base Camp" },
  } },
  ["Krol'dok Stronghold"] = { go = 40, prep = 38, quests = {} },
  -- (not on the Horde leveling route: its way in is through Ironforge. from/to put it in the tracker's dungeon menu)
  ["The Hall of Thanes"] = { go = 13, prep = 11, from = 13, to = 20, quests = {} },
  ["Alcaz Prison"] = { go = 48, prep = 46, quests = {} },
  ["Blackmaw Hold"] = { go = 55, prep = 53, quests = {} },
  ["The Shaper's Terrace"] = { go = 58, prep = 56, quests = {} },
  ["Ruins of Lordaeron"] = { go = 16, prep = 15, note = "Since the launch build every dungeon quest here can be taken at level 15 (Blizzard's November 2 notes); 16 is still the comfortable level to go in. Run out rather than hearthing: Captain Truman at the entrance takes the Head of the Baron.", quests = {
    { "The Wrath of Rath'mael", "Deathguard Kristof", "Tirisfal Glades, tents between Brill and Undercity" },
    { "Light's Justice", "Morbin Lightbane", "Undercity, Royal Quarter" },
    { "The New Plague", "Theodore Griffs", "Undercity, The Apothecarium" },
    { "A Frightened Request", "Tabitha Heartweaver", "Silverpine Forest, The Sepulcher" },
  } },
  ["Ragefire Chasm"] = { go = 15, prep = 13, quests = {
    { "Hidden Enemies", "Thrall", "Orgrimmar, Grommash Hold" },
    { "Slaying the Beast", "Neeru Fireblade", "Orgrimmar, Cleft of Shadow" },
  } },
  ["Wailing Caverns"] = { go = 19, prep = 17, quests = {
    { "Leaders of the Fang", "Nara Wildmane", "Thunder Bluff, Elder Rise" },
    { "Serpentbloom", "Apothecary Zamah", "Thunder Bluff, Spirit Rise" },
    { "Deviate Eradication", "Ebru", "The Barrens, on the hill above the cave" },
    { "Deviate Hides", "Nalpak", "The Barrens, on the hill above the cave" },
    { "Smart Drinks", "Mebok Mizzyrix", "Ratchet" },
    { "Trouble at the Docks", "Crane Operator Bigglefuzz", "Ratchet" },
  } },
  ["Shadowfang Keep"] = { go = 23, prep = 20, quests = {
    { "Deathstalkers in Shadowfang", "High Executor Hadrec", "Silverpine Forest, The Sepulcher" },
    { "Arugal Must Die", "Dalar Dawnweaver", "Silverpine Forest, The Sepulcher" },
    { "The Book of Ur", "Keeper Bel'dugur", "Undercity, The Apothecarium" },
  } },
  ["Blackfathom Deeps"] = { go = 25, prep = 23, quests = {
    { "The Essence of Aku'Mai", "Je'neu Sancrea", "Ashenvale, Zoram'gar Outpost" },
    { "Amongst the Ruins", "Je'neu Sancrea", "Ashenvale, Zoram'gar Outpost" },
    { "Blackfathom Villainy", "Argent Guard Thaelrid", "Blackfathom Deeps, inside (hand in to Bashana Runetotem, Thunder Bluff)" },
  } },
  ["Excavation Site"] = { go = 27, prep = 25, quests = {} },
  ["City of Dalaran"] = { go = 29, prep = 27, quests = {} },
  ["Gnomeregan"] = { go = 32, prep = 30, quests = {} },
  ["Razorfen Downs"] = { go = 38, prep = 36, quests = {} },
  ["The Temple of Atal'Hakkar"] = { go = 50, prep = 48, quests = {} },
  ["Razorfen Kraul"] = { go = 30, prep = 28, quests = {
    { "Going, Going, Guano!", "Master Apothecary Faranell", "Undercity, The Apothecarium" },
    { "A Vengeful Fate", "Auld Stonespire", "Thunder Bluff" },
    { "Willix the Importer", "Willix the Importer (escort)", "Inside Razorfen Kraul" },
  } },
  ["Scarlet Monastery Graveyard"] = { go = 32, prep = 28, quests = {
    { "Hearts of Zeal", "Master Apothecary Faranell", "Undercity, The Apothecarium" },
  } },
  ["Scarlet Monastery Library"] = { go = 35, prep = 31, quests = {
    { "Into the Scarlet Monastery", "Varimathras", "Undercity, Royal Quarter" },
    { "Hearts of Zeal", "Master Apothecary Faranell", "Undercity, The Apothecarium" },
  } },
  ["Scarlet Monastery Armory"] = { go = 38, prep = 34, quests = {
    { "Into the Scarlet Monastery", "Varimathras", "Undercity, Royal Quarter" },
    { "Hearts of Zeal", "Master Apothecary Faranell", "Undercity, The Apothecarium" },
  } },
  ["Scarlet Monastery Cathedral"] = { go = 40, prep = 36, quests = {
    { "Into the Scarlet Monastery", "Varimathras", "Undercity, Royal Quarter" },
    { "Hearts of Zeal", "Master Apothecary Faranell", "Undercity, The Apothecarium" },
  } },
  ["Uldaman"] = { go = 42, prep = 40, quests = {
    { "Uldaman Reagent Run", "Jarkal Mossmeld", "Badlands, Kargath" },
    { "Power in Uldaman", "Tabetha", "Dustwallow Marsh" },
    { "Necklace Recovery", "Dran Droffers", "Orgrimmar, The Drag" },
    { "The Platinum Discs", "Discs of Norgannon, then Sage Truthseeker (Thunder Bluff)", "Inside Uldaman" },
  } },
  ["Zul'Farrak"] = { go = 45, prep = 43, quests = {
    { "Divino-matic Rod", "Chief Engineer Bilgewhizzle", "Tanaris, Gadgetzan" },
    { "Troll Temper", "Trenton Lighthammer", "Tanaris, Gadgetzan" },
    { "Scarab Shells", "Tran'rek", "Tanaris, Gadgetzan" },
    { "Gahz'rilla", "Wizzle Brassbolts", "Thousand Needles, Shimmering Flats" },
    { "Tiara of the Deep", "Tabetha", "Dustwallow Marsh" },
    { "The Prophecy of Mosh'aru", "Yeh'kinya", "Tanaris, Steamwheedle Port" },
  } },
  ["Maraudon"] = { go = 47, prep = 45, quests = {
    { "Vyletongue Corruption", "Vark Battlescar", "Desolace, Shadowprey Village" },
    { "Legends of Maraudon", "Cavindra", "Desolace, outside Maraudon" },
    { "Corruption of Earth and Seed", "Selendra", "Desolace, outside Maraudon" },
    { "Shadowshard Fragments", "Uthel'nay", "Orgrimmar, Valley of Spirits" },
  }, note = "Corruption of Earth and Seed leads toward Princess Theradras. When she dies, Zaetar's Spirit appears and offers Seed of Life (hand it in to Keeper Remulos in Moonglade)." },
  ["Blackrock Depths"] = { go = 53, prep = 51, quests = {
    { "Disharmony of Fire", "Thunderheart", "Badlands, Kargath" },
    { "Lost Thunderbrew Recipe", "Shadowmage Vivian Lagrave", "Badlands, Kargath" },
    { "Dark Iron Legacy", "Franclorn Forgewright (ghost)", "Blackrock Mountain" },
    { "Ribbly Screwspigot", "Yuka Screwspigot", "Burning Steppes, Flame Crest" },
    { "The Heart of the Mountain", "Maxwort Uberglint", "Burning Steppes, Flame Crest" },
  } },
  ["Dire Maul East"] = { go = 56, prep = 54, quests = {
    { "Pusillin and the Elder Azj'Tordin", "Azj'Tordin", "Feralas, Lariss Pavilion" },
  } },
  ["Dire Maul West"] = { go = 58, prep = 56, quests = {
    { "Elven Legends", "Sage Korolusk", "Feralas, Camp Mojache" },
  } },
  ["Dire Maul North"] = { go = 58, prep = 56, quests = {} },
  ["Lower Blackrock Spire"] = { go = 56, prep = 54, quests = {
    { "Warlord's Command", "Warlord Goretooth", "Badlands, Kargath" },
    { "Mother's Milk", "Ragged John", "Burning Steppes" },
  } },
  ["Stratholme Living"] = { go = 58, prep = 56, quests = {
    { "The Restless Souls", "Egan", "Eastern Plaguelands" },
    { "Houses of the Holy", "Leonid Barthalomew", "Eastern Plaguelands, Light's Hope Chapel" },
  } },
  ["Stratholme Undead"] = { go = 58, prep = 56, quests = {
    { "The Restless Souls", "Egan", "Eastern Plaguelands" },
  } },
  ["Scholomance"] = { go = 58, prep = 56, quests = {
    { "Barov Family Fortune", "Alexi Barov", "Western Plaguelands, The Bulwark" },
  } },
  ["Upper Blackrock Spire"] = { go = 59, prep = 57, quests = {} },
}

-- Travel tips merged into the route by level. fp = flight path to grab at that point.
H.travel = {
  { lvl = 18, text = "In The Barrens, also grab Ratchet and Camp Taurajo on your way past. Ratchet's boat goes to Booty Bay later.", fp = "Ratchet" },
  { lvl = 20, text = "Detour into Mulgore for the Thunder Bluff flight path. Several dungeon quests start there.", fp = "Thunder Bluff" },
  { lvl = 24, text = "Grab Zoram'gar Outpost on the Ashenvale coast before Blackfathom Deeps.", fp = "Zoram'gar" },
  { lvl = 36, text = "Riverglades next: Commander Aggro'gosh at Grom'gol gives Report to Rog'mar. Fly to Kargath or Stonard and walk in, then grab Rog'mar's flight point (wind rider master Grakna); it links to Kargath, Flame Crest, Hammerfall and Stonard.", fp = "Rog'mar" },
  { lvl = 38, text = "Shen'dralas: fly to Shadowprey Village and ride east to Gelkis Village, where Uthek the Wise gives Valley of Bones, the way into the new zone (no flight point inside).", fp = "Shadowprey" },
  { lvl = 47, text = "Grab Valormok in Azshara if you quest there; it's a quick hop from Orgrimmar.", fp = "Valormok" },
  { lvl = 55, text = "Cenarion Hold in Silithus and Moonglade (Nighthaven) are worth grabbing for the endgame quests.", fp = "Cenarion Hold" },
}

-- Step-by-step to-do lists for each route entry, keyed by "zone|from".
-- Shown under the route step when you open it; tick each one off as you go.
H.steps = {
  ["The Drowned City|35"] = {
    "Fly to Grom'gol, swim west past The Vile Reef and dive into the underwater Sunken Hollow cave (about 21.4, 27.9): the entrance is inside, with Brinescale naga around it.",
    "Mazu'kon of the Earthen Ring, in the north of Mulgore, is reported to give Ancient Gurubashi Idol for this dungeon: take it first if he offers it.",
    "Pick up The Drowned City from Kin'weelay and The Only Good Brinescale... (kill Var'Taka) from Commander Aggro'gosh at Grom'gol before you swim out (WoW Forever's quest data since November 10; before, they were thought to start inside). Known bosses: Zul'Alai, Var'Taka, Zin'aka and Captain Dreadrise.",
    "Easier since the November 9 hotfix: its creatures no longer hit about 30% harder than intended, and in the Deathless Marrow wing they have 25% less health (Fireball -25%, Charge -50%, Shield Slam half as often).",
  },
  ["Krol'dok Stronghold|40"] = {
    "The entrance is reported to be a cave west of the fortress's big gates in the north of Riverglades (about 37.5, 37.5), north-west of Rog'mar.",
    "A Token of Vengeance and Tome of Twilight (Nar'gurk drops the tome) are picked up inside; the Eye of Mugg goes back to Krom'rosh in Rog'mar.",
  },
  ["Alcaz Prison|48"] = {
    "Fly to Brackenwall Village, ride east through the north of Dustwallow Marsh to the coast and swim across to the pier on Alcaz Island's west shore.",
    "The entrance is in the prison building at the north end of the island path (about 75.0, 14.7): the portal is down the stone and wooden stairs in its cellar.",
    "Blazeroar, an elite dragon, is the last boss; no Horde quest for the prison is known yet. Zarla Ober drops loot since the November 9 hotfix.",
  },
  ["Blackmaw Hold|55"] = {
    "Fly to Valormok, then head north-east to Darkwhisper Gorge.",
    "The entrance is the furbolg tunnel under a carved bear-head lintel (about 38.7, 33.4), with a meeting stone beside it; follow the tunnel uphill to the portal at the top.",
    "Known bosses include Withermaw, Elder Shaman Bloodmane, Bonesnout the Unbroken and Varrox Bleakhoof; their quest items' quests haven't been found yet.",
  },
  ["The Shaper's Terrace|58"] = {
    "Fly to Marshal's Refuge (or fly to Gadgetzan and ride through the crater to the north).",
    "The entrance is up the stone staircase east of the camp: a titan doorway between root-covered columns (about 48.1, 6.1), with a meeting stone inside.",
  },
  ["Ruins of Lordaeron|15"] = {
    "Pick up the four quests first (listed below): Deathguard Kristof in the tents between Brill and Undercity, Morbin Lightbane and Theodore Griffs in Undercity, Tabitha Heartweaver at The Sepulcher.",
    "The entrance is in the surface ruins above Undercity: go through the front gate, and the portal is up a short flight of stairs before the keep.",
    "Bosses: Witherfang, The Baron, Viktor the Vile (light the fireplace to start him), The Abandoned, Bjork and Rath'mael. The Lordaeron Captain on the west side is Horde-only.",
    "Paladins: Loot the Abominable Head from The Baron (about 13% drop): it starts Unending Torment (at level 15 since the November 6 hotfix), whose reward can be the Monstrous Cleaver two-hander.",
    "Light's Justice needs 25 Intact Limbs, which only undead drop, so don't skip the undead packs.",
    "Finish The Wrath of Rath'mael at the last boss, then run out of the dungeon rather than hearthing.",
  },
  ["Ragefire Chasm|13"] = {
    "Pick up the quests listed below before you go.",
    "The entrance is in the Cleft of Shadow inside Orgrimmar.",
    "Find a group of five. It's a short run, about 20 minutes.",
  },
  ["Wailing Caverns|15"] = {
    "Grab the quests at the Crossroads, Thunder Bluff and Ratchet first (listed below).",
    "The cave is south-west of the Crossroads, under the hill where the druids stand.",
    "Fight through to Mutanus at the end. Escort the Disciple of Naralex to wake Naralex.",
  },
  ["Shadowfang Keep|20"] = {
    "Pick up the quests at The Sepulcher and in Undercity first (listed below).",
    "The keep is the castle on the hill above Pyrewood Village in south Silverpine.",
    "Archmage Arugal is the last boss; finish Arugal Must Die there.",
    "Paladins: grab the Enchanted Silver Ingot for Wolf's Bane while you're here.",
  },
  ["Blackfathom Deeps|24"] = {
    "Grab the quests at Zoram'gar Outpost on the Ashenvale coast and in Thunder Bluff (listed below).",
    "The entrance is in the ruins on the Zoram Strand, on Ashenvale's west coast.",
    "Paladins: Aku'mai at the end drops Strike of the Hydra.",
    "Paladins: take Olric Frostvale's quest in Ashenvale first, then collect the Purified Kor Gem here for Wolf's Bane.",
  },
  ["Razorfen Kraul|29"] = {
    "Pick up the quests in Undercity and Thunder Bluff first (listed below).",
    "The entrance is at the far south of The Barrens, past Camp Taurajo.",
    "Paladins: Overlord Ramtusk drops Corpsemaker, a great two-hander at 29.",
  },
  ["Excavation Site|26"] = {
    "Take Dragonmaw Rumors from Zaruk in Hammerfall (Arathi Highlands) and Changing Tastes from Borstan in Orgrimmar first. The other quests are listed below; they can be taken from level 24.",
    "Take Dragonmaw Rumors to the Deathstalker Agent in the Wetlands, in the hills above the Dragonmaw camp, and pick up Open the Maw from him.",
    "The entrance is in the Wetlands, above Whelgar's Excavation.",
    "Bosses: Saltspine, Shadetooth, Highland Horror and, last, the Relic Guardian. Changing Tastes needs 4 Thicket Raptor Meat from the raptors past the first boss.",
    "The Relic Guardian drops the Titan Relic, which starts Elder Knowledge: take it to Bashana Runetotem in Thunder Bluff, then Earthen Echo to Muln Earthfury on the Skywatcher Plateau in Mulgore.",
  },
  ["City of Dalaran|28"] = {
    "Horde get the key at Tarren Mill (Hillsbrad Foothills): Prison Break In and Key to the City from Magus Wordeen Voidglare, Stone Tokens and Bracers of Binding from Keeper Bel'varil, then Dalaran Patrols and Blood in the Streets from the Magus. At least one player needs the Dalaran Sewer Key to open the gate.",
    "The Horde entrance is a tunnel outside the city. The Image of Archmage Modera waits there: hand in Blood in the Streets and take Heart of Disruption.",
    "Bosses: Atrexis the Grave Knight, the Arcane Anomaly after the sewers, Arcanic Enigma, Unstable Sentinel, the Fel Ancient and, last, the Shade of the Archmage. Lyn the Ignored is a rare you summon with the Tome of Dalaran.",
    "Heart of Disruption needs the Arcane Mote from inside the city. The other quests (The Grave Knight, Source of Power, Opportunistic Education) are listed below.",
  },
  ["Gnomeregan|29"] = {
    "Take Rig Wars from Nogg and Chief Engineer Scooty from Sovik in Orgrimmar's Valley of Honor, then Gnomer-gooooone! from Scooty on the Booty Bay docks. It gives the Goblin Transponder.",
    "The entrance is in Dun Morogh, deep in Alliance land. Horde use the Goblin Transponder to teleport in; you arrive near the elevator.",
    "Bosses: Grubbis, Viscous Fallout, Electrocutioner 6000, Crowd Pummeler 9-60 and, last, Mekgineer Thermaplugg. The Dark Iron Ambassador is a rare that may not appear.",
    "Kill Thermaplugg and take the Rig Blueprints from the chest in his room for Rig Wars.",
    "A Fine Mess: escort Kernobee from the room to the right of the Clean Room. The Sparklematic 5200! quests and Return of the Ring (from the Grime-Encrusted Ring, hand in to Nogg) are inside.",
  },
  ["Razorfen Downs|37"] = {
    "Pick up Bring the End from Andrew Brownell in Undercity's Magic Quarter. An Unholy Alliance starts with a Small Scroll from Charlga Razorflank in Razorfen Kraul and ends with Varimathras in Undercity.",
    "The entrance is at the south end of The Barrens. Myriam Moonsinger stands outside the portal: take A Host of Evil and kill the mobs outside.",
    "Bosses: Tuten'kash, Plaguemaw the Rotting, Mordresh Fire Eye, Ragglesnout, Glutton and, last, Amnennar the Coldbringer. The minimum level is 28; 34 is recommended.",
    "Belnistrasz in the Murder Pens gives Scourge of the Downs and Extinguishing the Idol. Everyone in the group must hand in the first before taking the second.",
    "Kill Amnennar and return his skull to Andrew Brownell for Bring the End.",
  },
  ["The Temple of Atal'Hakkar|50"] = {
    "Collect the quests first: The Temple of Atal'Hakkar from Fel'zerul in Stonard, Jammal'an the Prophet from the Atal'ai Exile in the southwest spider area of The Hinterlands, and The God Hakkar from Yeh'kinya at Steamwheedle Port.",
    "Into the Depths and Secret of the Circle come from Marvon Rivetseeker south of Gadgetzan, after The Sunken Temple from Witch Doctor Uzer'i in Feralas.",
    "The entrance is at the top of a ruin in the middle of the Pool of Tears, in the Swamp of Sorrows. Swim over and climb the south-side stairs; the portal is underground.",
    "The six Atal'ai Defenders in the alcoves over the Pit of Sacrifice hold Jammal'an's forcefield. The statue puzzle (Classic order: south, north, south-west, south-east, north-west, north-east) is untested in Forever.",
    "The last boss is the Shade of Eranikus: The Essence of Eranikus drops from him. Some boss gear and quest rewards are still missing from the Forever data, so plan with Classic fights.",
  },
  ["Scarlet Monastery Graveyard|30"] = {
    "Pick up the quests listed below first.",
    "Ride north from Brill to the north-east corner of Tirisfal, past the Scarlet Watch Post.",
    "Run the wings in order: Graveyard, Library, Armory, Cathedral.",
  },
  ["Scarlet Monastery Library|33"] = {
    "Pick up the quests listed below first.",
  },
  ["Scarlet Monastery Armory|36"] = {
    "Pick up the quests listed below first.",
    "Paladins: Herod drops Ravager.",
  },
  ["Scarlet Monastery Cathedral|38"] = {
    "Pick up the quests listed below first.",
    "Paladins: Mograine drops Mograine's Might.",
  },
  ["Uldaman|41"] = {
    "Pick up the quests in Kargath, Dustwallow and Orgrimmar first (listed below).",
    "The entrance is in the north of the Badlands.",
    "Paladins: Archaedas at the end drops Stoneslayer.",
  },
  ["Zul'Farrak|44"] = {
    "Pick up the quests in Gadgetzan, Steamwheedle Port and Dustwallow first (listed below).",
    "The entrance is in north-west Tanaris.",
    "Gahz'rilla is summoned at the pool with the Mallet of Zul'Farrak.",
  },
  ["Maraudon|46"] = {
    "Pick up the quests at Shadowprey Village, outside Maraudon and in Orgrimmar first (listed below).",
    "The entrance is in central Desolace.",
    "Paladins: Princess Theradras drops her Scepter and the Blackstone Ring.",
    "After Princess Theradras, talk to Zaetar's Spirit where she falls (fixed in the November 6 hotfix): Seed of Life, handed in to Keeper Remulos in Moonglade.",
  },
  ["Blackrock Depths|52"] = {
    "Pick up the quests in Kargath and Flame Crest first (listed below).",
    "Blackrock Mountain sits between Searing Gorge and Burning Steppes.",
    "Paladins: Look out for the Savage Gladiator Chain from Gorosh the Dervish, and Hand of Justice from Emperor Dagran Thaurissan.",
  },
  ["Dire Maul East|54"] = {
    "Pick up the quests listed below first.",
    "Pre-raid gear: the Gear guide tab says which bosses here drop yours."
  },
  ["Dire Maul West|56"] = {
    "Pick up the quests listed below first.",
    "Pre-raid gear: the Gear guide tab says which bosses here drop yours."
  },
  ["Dire Maul North|56"] = {
    "Pick up the quests listed below first.",
    "Pre-raid gear: the Gear guide tab says which bosses here drop yours."
  },

  ["Lower Blackrock Spire|55"] = {
    "Pick up the quests listed below first.",
    "Pre-raid gear: the Gear guide tab says which bosses here drop yours."
  },
  ["Stratholme Living|58"] = {
    "Pick up the quests listed below first.",
    "Pre-raid gear: the Gear guide tab says which bosses here drop yours."
  },
  ["Stratholme Undead|58"] = {
    "Pick up the quests listed below first.",
    "Pre-raid gear: the Gear guide tab says which bosses here drop yours."
  },
  ["Scholomance|58"] = {
    "Pick up the quests listed below first.",
    "Pre-raid gear: the Gear guide tab says which bosses here drop yours."
  },
  ["Upper Blackrock Spire|59"] = {
    "Pick up the quests listed below first.",
    "Pre-raid gear: the Gear guide tab says which bosses here drop yours."
  },
}

RG.RegisterRoute("Horde", H)
