-- Waypath+ profession data: Enchanting. Horde route from the wow-professions.com WoW
-- Forever guide (beta data; 225-300 not yet tested on Forever). You need a Tailor,
-- Herbalist or the Auction House for gear to disenchant.
local _, RG = ...
local E = { name = "Enchanting", kind = "craft", icon = "Interface\\Icons\\Trade_Engraving" }
E.source = "wow-professions.com WoW Forever guide (checked against the game's recipe tables)"
E.train = {
  start = { O = "Pa'zula in Sen'jin Village", R = "Pa'zula in Sen'jin Village", T = "Mot Dawnstrider in Thunder Bluff", U = "Vance Undergloom upstairs in the Brill inn", S = "a Zephras Isle trainer" },
  apprentice = "Jhag (Orgrimmar), Malcomb Wynn (Undercity), Mot Dawnstrider (Thunder Bluff)",
  journeyman = "Godan (Orgrimmar), Lavinia Crowe (Undercity), Teg Dawnstrider (Thunder Bluff)",
  expert = "Hgarth (Sun Rock Retreat, Stonetalon Mountains)",
  artisan = "Annora (Uldaman, back entrance: bring a group; learn every recipe from her)",
}

-- Alliance: the same trainers, in Stormwind, Ironforge, Darnassus and the starting zones (Profile.lua uses this one for Alliance characters).
E.trainA = {
  start = { H = "Betty Quin in Stormwind", D = "Thonys Pillarstone in Ironforge", G = "Thonys Pillarstone in Ironforge", N = "Alanna Raveneye in Dolanaar", A = "Betty Quin in Stormwind" },
  apprentice = "Betty Quin (Stormwind), Thonys Pillarstone (Ironforge), Lalina Summermoon (Darnassus), Alanna Raveneye (Dolanaar)",
  journeyman = "Betty Quin (Stormwind), Thonys Pillarstone (Ironforge), Lalina Summermoon (Darnassus)",
  expert = "Lucan Cordell (Stormwind), Gimble Thistlefuzz (Ironforge), Taladan (Darnassus)",
  artisan = "Kitta Firewind (Elwynn Forest, Eastvale Logging Camp: learn every recipe from her)",
}
E.supplies = "Copper Rod and Mote of Magic: the Enchanting Supply vendor near each capital trainer."
E.plan = {
  { from = 1,   to = 2,   craft = "Runed Copper Rod", n = 1, mats = "1 Copper Rod, 1 Mote of Magic" },
  { from = 2,   to = 21,  craft = "Enchant Bracer - Inferior Stamina", n = 19, mats = "1 Mote of Magic each" },
  { from = 21,  to = 70,  craft = "Enchant Chest - Inferior Stamina", n = 49, mats = "1 Strange Dust each (or Bracer - Minor Deflect: 1 Lesser Magic Essence)" },
  { from = 50,  to = 50,  train = "Journeyman (skill 50, level 10)" },
  { from = 70,  to = 85,  craft = "Enchant Chest - Inferior Stamina", n = 21, mats = "1 Strange Dust each" },
  { from = 85,  to = 100, craft = "Enchant Bracer - Minor Stamina", n = 15, mats = "2 Strange Dust each" },
  { from = 100, to = 109, craft = "Enchant Cloak - Minor Protection", n = 9, mats = "2 Strange Dust each" },
  { from = 109, to = 110, craft = "Runed Silver Rod", n = 1, mats = "1 Silver Rod, 3 Strange Dust, 4 Lesser Magic Essence, 1 Shadowgem" },
  { from = 110, to = 130, craft = "Enchant Cloak - Minor Protection", n = 29, mats = "2 Strange Dust each" },
  { from = 125, to = 125, train = "Expert (skill 125, level 20, 50 silver)" },
  { from = 130, to = 150, craft = "Enchant Boots - Minor Stamina", n = 20, mats = "4 Strange Dust each" },
  { from = 150, to = 151, craft = "Runed Golden Rod", n = 1, mats = "1 Golden Rod, 1 Iridescent Pearl, 1 Greater Astral Essence, 1 Soul Dust" },
  { from = 151, to = 165, craft = "Minor Mana Oil", n = 16, mats = "1 Soul Dust, 2 Maple Seed, 1 Leaded Vial each (formula: an Enchanting supplier in a capital city; Kithas in Orgrimmar for the Horde)" },
  { from = 165, to = 200, craft = "Enchant Boots - Lesser Agility", n = 44, mats = "1 Soul Dust each (or Enchant Bracer - Strength from 185: 1 Vision Dust)" },
  { from = 200, to = 201, craft = "Runed Truesilver Rod", n = 1, mats = "1 Truesilver Rod, 1 Black Pearl, 1 Greater Mystic Essence, 1 Vision Dust" },
  { from = 200, to = 200, train = "Artisan (skill 200, level 35)" },
  { from = 201, to = 220, craft = "Lesser Wizard Oil", n = 25, mats = "1 Vision Dust, 2 Stranglethorn Seed, 1 Leaded Vial each" },
  { from = 220, to = 225, craft = "Enchant Cloak - Greater Defense", n = 5, mats = "1 Vision Dust each" },
  { from = 225, to = 250, craft = "Enchant Gloves - Agility", n = 37, mats = "1 Vision Dust each" },
  { from = 250, to = 270, craft = "Lesser Mana Oil", n = 26, mats = "1 Dream Dust, 1 Purple Lotus, 1 Crystal Vial each (formula: Kania, Silithus. Or 23 Enchant Bracer - Greater Strength, 1 Dream Dust, 2 Lesser Nether Essence each)" },
  { from = 270, to = 275, craft = "Enchant Shield - Greater Stamina", n = 5, mats = "6 Dream Dust each (formula: an Enchanting supplier in a capital city; Daniel Bartlett in Undercity for the Horde)" },
  { from = 275, to = 295, craft = "Wizard Oil", n = 26, mats = "3 Illusion Dust, 2 Firebloom, 1 Crystal Vial each (formula: Kania, Silithus)" },
  { from = 295, to = 299, craft = "Enchant Shield - Greater Stamina", n = 8, mats = "6 Dream Dust each (formula: if you didn't buy it at 270, an Enchanting supplier in a capital city; Daniel Bartlett in Undercity for the Horde)" },
  { from = 299, to = 300, craft = "Runed Arcanite Rod", n = 1, mats = "1 Arcanite Rod, 1 Golden Pearl, 10 Illusion Dust, 4 Greater Eternal Essence, 4 Small Brilliant Shard, 2 Large Brilliant Shard (Lorelae Wintersong, Moonglade)" },
}
E.mats = { 10940, 10938, 10939, 11083, 11137, 11176, 16204 }
RG.RegisterProfession("Enchanting", E)
