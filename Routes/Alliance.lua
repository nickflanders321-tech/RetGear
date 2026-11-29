-- Waypath+ Alliance leveling route: the zones and dungeons every Alliance character
-- shares once the starting zones are done. Races add their starting zones and
-- classes their milestones (see Races/ and Classes/).
-- The quest steps for these zones are generated from WoW Forever's quest data
-- (Routes/Generated.lua, letter F); zone order, level ranges, hubs and travel are written here.
-- kind: "zone" = questing zone, "dungeon" = dungeon to run at that level.
-- o = position in the merged route (keeps the order the route was written in).
local _, RG = ...
local A = { faction = "Alliance", gen = true }

A.route = {
  { o = 6,  from = 10, to = 18, kind = "zone", zone = "Westfall", hub = "Sentinel Hill", fp = "Sentinel Hill", notes = "Humans and Skyborne come straight from Elwynn; others fly or ride from Stormwind. The Defias chain leads into the Deadmines." },
  { o = 6.5, from = 10, to = 18, kind = "zone", zone = "Loch Modan", hub = "Thelsamar", fp = "Thelsamar", notes = "Dwarves and Gnomes are close; everyone else takes the Ironforge tram or flies. Miners: Copper and Tin." },
  { o = 7,  from = 12, to = 21, kind = "zone", zone = "Darkshore", hub = "Auberdine", fp = "Auberdine", notes = "Night Elves walk from Teldrassil; others take the boat from Stormwind Harbor or Menethil. Long quest chains, great at 14-20." },
  { o = 8,  from = 15, to = 24, kind = "zone", zone = "Redridge Mountains", hub = "Lakeshire", fp = "Lakeshire", notes = "East of Elwynn. Lakeshire's quests lead on to Duskwood." },
  { o = 22.5, from = 35, to = 40, kind = "dungeon", zone = "The Drowned City", hub = "Stranglethorn Vale", notes = "New Forever dungeon (35-40), off the coast of Stranglethorn Vale. The entrance is underwater: from Booty Bay swim north along the west coast past The Vile Reef and dive into the Sunken Hollow cave (about 21.4, 27.9), where Brinescale naga swim around the portal." },
  { o = 25.5, from = 40, to = 45, kind = "dungeon", zone = "Krol'dok Stronghold", hub = "Riverglades", notes = "New Forever dungeon (40-45; first shown as 40-55, Blizzard corrected it): an outdoor ogre stronghold in the north of Riverglades. The entrance is reported to be a cave west of the fortress's big gates (about 37.5, 37.5); Farholde Keep and Powderfuse Port are the nearest flight paths." },
  { o = 29.5, from = 48, to = 53, kind = "dungeon", zone = "Alcaz Prison", hub = "Dustwallow Marsh", notes = "New Forever dungeon (48-53) in the prison on Alcaz Island, off the north-east coast of Dustwallow Marsh. No boat or flight reaches the island: from Theramore ride north along the coast, swim to the pier on the island's west shore and walk north to the prison (about 75.0, 14.7); the portal is down the stairs in its cellar." },
  { o = 37.5, from = 55, to = 60, kind = "dungeon", zone = "Blackmaw Hold", hub = "Azshara", notes = "New Forever dungeon (55-60) under Darkwhisper Gorge in northern Azshara: the furbolg tunnel under a carved bear-head lintel (about 38.7, 33.4, meeting stone beside it) climbs to the portal, so keep your mount." },
  { o = 39.5, from = 58, to = 60, kind = "dungeon", zone = "The Shaper's Terrace", hub = "Un'Goro Crater", notes = "New Forever dungeon (58-60) on the northern rim of Un'Goro Crater, right above Marshal's Refuge: take the stone stairs east of the camp up to the titan doorway (about 48.1, 6.1)." },
  { o = 7.5, from = 13, to = 18, kind = "dungeon", zone = "The Hall of Thanes", hub = "Ironforge", notes = "New Forever dungeon (13-18) beneath Ironforge. From the Great Forge, face King Magni, go left inside the hall and follow the cobweb passage (about 43.5, 52.0)." },
  { o = 8.5, from = 17, to = 24, kind = "dungeon", zone = "The Deadmines", hub = "Westfall", notes = "Under Moonbrook in Westfall. The classic first dungeon: 5-player, about 45 minutes." },
  { o = 9,  from = 17, to = 24, kind = "dungeon", zone = "Wailing Caverns", hub = "The Barrens", notes = "In The Barrens. Alliance reach it through Ashenvale and Stonetalon, or by boat and a long ride." },
  { o = 10, from = 20, to = 30, kind = "zone", zone = "Ashenvale", hub = "Astranaar", fp = "Astranaar", notes = "Main 20-30 zone for Night Elves and a strong alternative for everyone." },
  { o = 11, from = 22, to = 30, kind = "zone", zone = "Duskwood", hub = "Darkshire", fp = "Darkshire", notes = "Dark forest south of Redridge. Many quests; Darkshire's inn is the hub." },
  { o = 11.5, from = 22, to = 30, kind = "dungeon", zone = "The Stockade", hub = "Stormwind City", notes = "In the Mage Quarter of Stormwind. Short, good for quick levels." },
  { o = 12, from = 18, to = 27, kind = "zone", zone = "Stonetalon Mountains", hub = "Stonetalon Peak", fp = "Stonetalon Peak", notes = "Mixed with Ashenvale. Miners: Tin and a little Iron." },
  { o = 13, from = 21, to = 31, kind = "zone", zone = "Wetlands", hub = "Menethil Harbor", fp = "Menethil Harbor", notes = "Boats from Menethil go to Darkshore and Theramore. Dwarf and Gnome quests continue here." },
  { o = 14, from = 22, to = 30, kind = "dungeon", zone = "Shadowfang Keep", hub = "Silverpine Forest", notes = "In Silverpine Forest, in Horde land. Most Alliance groups go to Blackfathom Deeps or the Stockade instead." },
  { o = 14.5, from = 24, to = 32, kind = "dungeon", zone = "Blackfathom Deeps", hub = "Ashenvale", notes = "On the Ashenvale coast, at the Blackfathom Deeps entrance by Zoram Strand." },
  { o = 15, from = 22, to = 35, kind = "zone", zone = "Hillsbrad Foothills", hub = "Southshore", fp = "Southshore", notes = "Good mix with Ashenvale and Arathi. Miners: Tin and Silver." },
  { o = 15.5, from = 26, to = 31, kind = "dungeon", zone = "Excavation Site", hub = "Wetlands", notes = "New Forever dungeon in the Wetlands (26-31)." },
  { o = 15.7, from = 28, to = 33, kind = "dungeon", zone = "City of Dalaran", hub = "Alterac Mountains / Hillsbrad", notes = "New Forever dungeon: the sealed city of Dalaran (28-33). Southshore is the closest Alliance town." },
  { o = 16, from = 29, to = 38, kind = "dungeon", zone = "Gnomeregan", hub = "Dun Morogh", notes = "Entrance in Dun Morogh, in the Gnomeregan ruins past Kharanos." },
  { o = 16.5, from = 29, to = 38, kind = "dungeon", zone = "Razorfen Kraul", hub = "The Barrens", notes = "South of Camp Taurajo, deep in Horde land." },
  { o = 17, from = 30, to = 42, kind = "zone", zone = "Thousand Needles", hub = "Theramore / Feathermoon", notes = "Quests from the Theramore side and the Gnomish Great Lift." },
  { o = 18, from = 35, to = 45, kind = "zone", zone = "Dustwallow Marsh", hub = "Theramore Isle", fp = "Theramore", notes = "Reached by boat from Menethil Harbor." },
  { o = 19, from = 31, to = 41, kind = "zone", zone = "Desolace", hub = "Nijel's Point", fp = "Nijel's Point", notes = "Centaur and ghost quests. Miners: Iron." },
  { o = 20, from = 33, to = 40, kind = "zone", zone = "Arathi Highlands", hub = "Refuge Pointe", fp = "Refuge Pointe", notes = "Its quests are 34-42 in Forever, so come at 33. Miners: great Iron and Gold." },
  { o = 21, from = 33, to = 45, kind = "dungeon", zone = "Scarlet Monastery", hub = "Tirisfal Glades", notes = "North-east Tirisfal Glades. Alliance groups usually run it from a flight to Undercity's side; four wings." },
  { o = 22, from = 32, to = 48, kind = "zone", zone = "Stranglethorn Vale", hub = "Booty Bay / Rebel Camp", fp = "Booty Bay", notes = "Nesingwary hunting quests and Booty Bay. Miners: Iron and Mithril up north." },
  { o = 23, from = 35, to = 42, kind = "zone", zone = "Swamp of Sorrows", hub = "Stormwind side: Blasted Lands border", notes = "Small Alliance quest set; Stonard is Horde." },
  { o = 23.5, from = 36, to = 44, kind = "zone", zone = "Riverglades", hub = "Farholde Keep", fp = "Farholde Keep", notes = "New Forever zone (about 36-44) on the eastern coast: the Steamwheedle boat from Tanaris to Powderfuse Port, or walk in: north through Redridge and east before the Burning Steppes, from the Badlands north of Twilight's Shroud, or from the Swamp of Sorrows through Redridge Pass. Your base is Farholde Keep in the south-east, held by the Brotherhood of the Horse (Knight Commander Demar Brant, about 66.7, 81.0, with Ashe Amberhall, Sister Rowland and Brother Lowley around its abbey; grab its flight point, which links to Lakeshire). More quest givers: Benjy Wheeler (55.0, 72.8), Halligan Turner in the west (41.0, 62.8), Apprentice Claire (47.6, 47.2) and the goblins of neutral Powderfuse Port on the east coast (Friz Frazzlespark, Wharfmaster Whizzbuzz, Argo Brinewhistle, about 78, 53). Powderfuse Port has a neutral flight point in the game files, but no flight master was seen there in the beta: check on arrival. Krol'dok Stronghold (40-45) is in the north. More quests fill in as WoW Forever's quest data grows." },
  { o = 24, from = 37, to = 44, kind = "zone", zone = "Badlands", hub = "Dustbelch Grotto / Uldaman", notes = "Uldaman is here. Miners: Mithril." },
  { o = 24.5, from = 37, to = 46, kind = "dungeon", zone = "Razorfen Downs", hub = "The Barrens / Thousand Needles", notes = "South end of The Barrens." },
  { o = 25, from = 38, to = 43, kind = "zone", zone = "Shen'dralas", hub = "Shen'dralas", notes = "New Forever zone (38-43): elven ruins and the centaur clans' valley south of Desolace, through the Valley of Bones. No flight point inside: fly to Nijel's Point. Two ways in: Warug in Magram Village (Desolace 75.0, 68.2) gives Valley of Bones to Orgrul (35.7, 12.7, Magram side, with Hagiak at 59.3, 53.9), or Uthek the Wise in Gelkis Village (Desolace 36.2, 79.2) sends you to Nerlokh (20.9, 22.7, Gelkis side, with Rokren's escort Going Home at 34.1, 77.9). Launch guides say the two clans are rivals: each chain's finale raises one and costs a lot of standing with the other, so pick one. Crafters: Gelkis sells Enchanting, Tailoring and Leatherworking recipes at Honored, Magram Alchemy, Blacksmithing and Engineering." },
  { o = 25.5, from = 41, to = 51, kind = "dungeon", zone = "Uldaman", hub = "Badlands", notes = "In the north of the Badlands." },
  { o = 26, from = 41, to = 48, kind = "zone", zone = "Feralas", hub = "Feathermoon Stronghold", fp = "Feathermoon Stronghold", notes = "Feathermoon's boat links to Sardor Isle and the Darnassus side." },
  { o = 27, from = 43, to = 49, kind = "zone", zone = "The Hinterlands", hub = "Aerie Peak", fp = "Aerie Peak", notes = "Miners: Mithril and Truesilver." },
  { o = 28, from = 41, to = 50, kind = "zone", zone = "Tanaris", hub = "Gadgetzan", fp = "Gadgetzan", notes = "Zul'Farrak is here. Miners: Mithril and Truesilver." },
  { o = 28.5, from = 44, to = 54, kind = "dungeon", zone = "Zul'Farrak", hub = "Tanaris", notes = "In the south of Tanaris." },
  { o = 29, from = 45, to = 50, kind = "zone", zone = "Searing Gorge", hub = "Thorium Point", fp = "Thorium Point", notes = "Miners: Mithril, Truesilver and early Thorium." },
  { o = 30, from = 46, to = 55, kind = "dungeon", zone = "Maraudon", hub = "Desolace", notes = "In Desolace. Long dungeon: do the wings in two runs. When Princess Theradras dies, Zaetar's Spirit appears and offers Seed of Life (hand it in to Keeper Remulos in Moonglade)." },
  { o = 31, from = 50, to = 55, kind = "zone", zone = "Un'Goro Crater", hub = "Marshal's Refuge", fp = "Marshal's Refuge", notes = "Miners: Thorium everywhere." },
  { o = 32, from = 50, to = 56, kind = "zone", zone = "Felwood", hub = "Talonbranch Glade", fp = "Talonbranch Glade", notes = "North of Ashenvale, reached through Moonglade or Winterspring." },
  { o = 33, from = 50, to = 58, kind = "zone", zone = "Burning Steppes", hub = "Morgan's Vigil", fp = "Morgan's Vigil", notes = "Miners: Thorium. Blackrock Mountain is right here." },
  { o = 33.5, from = 50, to = 56, kind = "dungeon", zone = "The Temple of Atal'Hakkar", hub = "Swamp of Sorrows", notes = "The Sunken Temple, in the Swamp of Sorrows." },
  { o = 34, from = 52, to = 60, kind = "dungeon", zone = "Blackrock Depths", hub = "Searing Gorge / Burning Steppes", notes = "Huge dungeon under Blackrock Mountain: plan two or three runs." },
  { o = 35, from = 50, to = 58, kind = "zone", zone = "Blasted Lands", hub = "Nethergarde Keep", fp = "Nethergarde Keep", notes = "Reached through the Swamp of Sorrows." },
  { o = 36, from = 51, to = 58, kind = "zone", zone = "Western Plaguelands", hub = "Chillwind Camp", fp = "Chillwind Camp", notes = "Tirion Fordring's chain starts here." },
  { o = 38.2, from = 54, to = 60, kind = "zone", zone = "Azshara", hub = "Talrendis Point", fp = "Talrendis Point", notes = "Most of its quests are level 57-60 in WoW Forever: come here late, between Winterspring and Silithus. Blackmaw Hold (55-60) is behind the gate here." },
  { o = 38, from = 53, to = 59, kind = "zone", zone = "Winterspring", hub = "Everlook", fp = "Everlook", notes = "Miners: rich Thorium." },
  { o = 38.5, from = 54, to = 60, kind = "zone", zone = "Eastern Plaguelands", hub = "Light's Hope Chapel", fp = "Light's Hope Chapel", notes = "Tirion Fordring's chain ends in Mark of Fordring." },
  { o = 39.5, from = 57, to = 60, kind = "zone", zone = "Mount Hyjal", hub = "Elderwild", fp = "Tainted Foothills", notes = "New Forever zone, levels 57-60: through Darkwhisper Gorge in southern Winterspring, or fly from Everlook to the Tainted Foothills (both factions; the Summit of Eternity flight point, the main hub near Nordrassil, is further in). The Guardians of Hyjal reputation starts here. The Cenarion Circle is rebuilding here; the Hyjal Summit (20) and Barrow Deeps (10) raids open December 9. Alliance quests start at Elderwild, the camp both factions share in the far west (about 15, 54): Sefira Everbright, Daythor Brellan and Hnaz Blunderflame give them; Master Mathias Shaw in Stormwind sends you with Unsealing Blackthorne Pact, and Johun \"Punchy\" Dillas further in (44, 38) has the next chain. Hyjal quests start at level 57 (some need 58-60 later). The Summit of Eternity has an inn (Sebelia, 71, 52) and a flight master (Fayran Elthas, 69, 47). Elites on the road in from Winterspring and in the zone (Celastrus the Bitter, Sunderbark, the Awakened Fel Ash Slime): bring a group for those. About 100 Hyjal quests are in the game; more steps appear as WoW Forever's quest data adds them." },
  { o = 39, from = 55, to = 60, kind = "zone", zone = "Silithus", hub = "Cenarion Hold", fp = "Cenarion Hold", notes = "Endgame quests; Cenarion Hold is the hub." },
  { o = 40.1, from = 55, to = 58, kind = "dungeon", zone = "Dire Maul East", hub = "Feralas", notes = "Dire Maul's east wing (Warpwood Quarter), in central Feralas. Pusillin, who runs ahead of you, drops the Crescent Key that opens the west wing." },
  { o = 40.13, from = 57, to = 60, kind = "dungeon", zone = "Dire Maul West", hub = "Feralas", notes = "Dire Maul's west wing (Capital Gardens): Immol'thar's pylons, Prince Tortheldrin and the library. Needs the Crescent Key from Dire Maul East." },
  { o = 40.16, from = 57, to = 60, kind = "dungeon", zone = "Dire Maul North", hub = "Feralas", notes = "Dire Maul's north wing (Gordok Commons): the ogres and King Gordok. Leave the guards alive for the tribute run. Needs the Crescent Key from Dire Maul East." },
  { o = 40.2, from = 55, to = 60, kind = "dungeon", zone = "Lower Blackrock Spire", hub = "Searing Gorge / Burning Steppes", notes = "In Blackrock Mountain, between Searing Gorge and Burning Steppes. Vaelan, near the start, gives the quest for the key to Upper Blackrock Spire." },
  { o = 40.3, from = 58, to = 60, kind = "dungeon", zone = "Stratholme", hub = "Eastern Plaguelands", notes = "In the north-west of the Eastern Plaguelands." },
  { o = 40.4, from = 58, to = 60, kind = "dungeon", zone = "Scholomance", hub = "Western Plaguelands", notes = "On Caer Darrow, in the lake in the south of the Western Plaguelands." },
  { o = 40.5, from = 58, to = 60, kind = "dungeon", zone = "Upper Blackrock Spire", hub = "Searing Gorge / Burning Steppes", notes = "Same entrance as Lower Blackrock Spire; needs the key from Vaelan's quest in Lower Spire." },
}

-- Dungeon quests to collect before each run. The quests themselves come from WoW Forever's
-- quest data (Routes/Generated.lua); go = when to start going, prep = when to start picking up quests.
A.dungeons = {
  ["The Drowned City"] = { go = 35, prep = 33, quests = {} },
  ["Krol'dok Stronghold"] = { go = 40, prep = 38, quests = {} },
  ["Alcaz Prison"] = { go = 48, prep = 46, quests = {} },
  ["Blackmaw Hold"] = { go = 55, prep = 53, quests = {} },
  ["The Shaper's Terrace"] = { go = 58, prep = 56, quests = {} },
  ["The Hall of Thanes"] = { go = 13, prep = 11, quests = {} },
  ["The Deadmines"] = { go = 17, prep = 15, quests = {} },
  ["Wailing Caverns"] = { go = 19, prep = 17, quests = {} },
  ["The Stockade"] = { go = 22, prep = 20, quests = {} },
  ["Shadowfang Keep"] = { go = 22, prep = 20, quests = {} },
  ["Blackfathom Deeps"] = { go = 24, prep = 22, quests = {} },
  ["Excavation Site"] = { go = 26, prep = 24, quests = {} },
  ["City of Dalaran"] = { go = 28, prep = 26, quests = {} },
  ["Gnomeregan"] = { go = 29, prep = 27, quests = {} },
  ["Razorfen Kraul"] = { go = 29, prep = 27, quests = {} },
  ["Scarlet Monastery"] = { go = 33, prep = 31, quests = {} },
  ["Razorfen Downs"] = { go = 37, prep = 35, quests = {} },
  ["Uldaman"] = { go = 41, prep = 39, quests = {} },
  ["Zul'Farrak"] = { go = 44, prep = 42, quests = {} },
  ["Maraudon"] = { go = 46, prep = 44, quests = {} },
  ["The Temple of Atal'Hakkar"] = { go = 50, prep = 48, quests = {} },
  ["Blackrock Depths"] = { go = 52, prep = 50, quests = {} },
  ["Dire Maul East"] = { go = 56, prep = 54, quests = {} },
  ["Dire Maul West"] = { go = 58, prep = 56, quests = {} },
  ["Dire Maul North"] = { go = 58, prep = 56, quests = {} },
  ["Lower Blackrock Spire"] = { go = 56, prep = 54, quests = {} },
  ["Stratholme"] = { go = 58, prep = 56, quests = {} },
  ["Scholomance"] = { go = 58, prep = 56, quests = {} },
  ["Upper Blackrock Spire"] = { go = 59, prep = 57, quests = {} },
}

-- Travel tips merged into the route by level. fp = flight path to grab at that point.
A.travel = {
  { lvl = 12, text = "Grab the Stormwind flight path (Dwarven District) and the Ironforge one if you're passing: the tram between the cities is the fast way across.", fp = "Stormwind" },
  { lvl = 13, text = "Darkshore is a boat ride: from Stormwind Harbor or Menethil Harbor to Auberdine. Grab Auberdine's flight path on arrival.", fp = "Auberdine" },
  { lvl = 16, text = "Lakeshire (Redridge) and Darkshire (Duskwood) are the next flight points on the road east.", fp = "Lakeshire" },
  { lvl = 20, text = "Astranaar is the Ashenvale flight point. The Darnassus boat leaves from Auberdine.", fp = "Astranaar" },
  { lvl = 22, text = "Grab Menethil Harbor; boats from there go to Darkshore and Theramore.", fp = "Menethil Harbor" },
  { lvl = 27, text = "Southshore is Hillsbrad's flight point and a short ride from the Alterac side dungeons.", fp = "Southshore" },
  { lvl = 33, text = "Take the Menethil boat to Theramore for Dustwallow, then grab Nijel's Point in Desolace on your way.", fp = "Theramore" },
  { lvl = 35, text = "Booty Bay is the Stranglethorn hub; Rebel Camp is the northern one.", fp = "Booty Bay" },
  { lvl = 36, text = "Riverglades next: ride north from Lakeshire on the Redridge road and take the signposted fork east, then grab Farholde Keep's flight point; it links to Lakeshire.", fp = "Farholde Keep" },
  { lvl = 38, text = "Shen'dralas: fly to Nijel's Point; Warug in Magram Village (south-east Desolace) or Uthek the Wise in Gelkis Village (south-west) gives Valley of Bones, the way into the new zone (no flight point inside).", fp = "Nijel's Point" },
  { lvl = 43, text = "Aerie Peak (Hinterlands) and Feathermoon Stronghold (Feralas) are the next flight points.", fp = "Aerie Peak" },
  { lvl = 47, text = "Grab Talrendis Point in Azshara if you quest there.", fp = "Talrendis Point" },
  { lvl = 55, text = "Cenarion Hold in Silithus and Moonglade (Nighthaven) are worth grabbing for the endgame quests.", fp = "Cenarion Hold" },
}

A.steps = {}

RG.RegisterRoute("Alliance", A)
