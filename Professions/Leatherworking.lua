-- Waypath+ profession data: Leatherworking. Route from the wow-professions.com
-- WoW Forever guide, checked against the game's own recipe tables (tools/profs/check.py). Pairs with Skinning.
local _, RG = ...
local L = { name = "Leatherworking", kind = "craft", icon = "Interface\\Icons\\INV_Misc_ArmorKit_17" }
L.source = "wow-professions.com WoW Forever guide (checked against the game's recipe tables)"
L.train = {
  start = { O = "Kamari in the Drag, Orgrimmar", R = "Kamari in the Drag, Orgrimmar", T = "Chaw Stronghide in Bloodhoof Village", U = "Shelene Rhobart at the road junction south-east of Brill", S = "Kamari in Orgrimmar or Chaw Stronghide in Bloodhoof Village" },
  apprentice = "Kamari (Orgrimmar), Dan Golthas (Undercity), Mak (Thunder Bluff)",
  journeyman = "Karolek (Orgrimmar), Arthur Moore (Undercity), Tarn (Thunder Bluff)",
  expert = "Una (Thunder Bluff)",
  artisan = "Hahrana Ironhide (Camp Mojache, Feralas)",
}

-- Alliance: the same trainers, in Stormwind, Ironforge, Darnassus and the starting zones (Profile.lua uses this one for Alliance characters).
L.trainA = {
  start = { H = "Adele Fielder in Elwynn Forest", D = "Gretta Finespindle in Ironforge", G = "Gretta Finespindle in Ironforge", N = "Nadyia Maneweaver in Dolanaar", A = "Randal Worth in Stormwind" },
  apprentice = "Randal Worth (Stormwind), Gretta Finespindle (Ironforge), Darianna (Darnassus), Adele Fielder (Elwynn Forest), Nadyia Maneweaver (Dolanaar)",
  journeyman = "Simon Tanner (Stormwind), Fimble Finespindle (Ironforge), Faldron (Darnassus)",
  expert = "Telonis (Darnassus)",
  artisan = "Drakk Stonehand (Aerie Peak, The Hinterlands)",
}
L.supplies = "Salt, threads and dyes: the Leatherworking Supply vendor by each trainer (Brill: Abigail Shiel)."
L.plan = {
  { from = 1,   to = 30,  craft = "Light Leather", n = 35, mats = "3 Ruined Leather Scraps each (or Light Armor Kit from bought Light Leather)" },
  { from = 30,  to = 40,  craft = "Cured Light Hide", n = 10, mats = "1 Light Hide, 1 Salt each. Keep them for the pants at 70. (Or 14 Light Armor Kits, 1 Light Leather each)" },
  { from = 40,  to = 70,  craft = "Embossed Leather Gloves", n = 30, mats = "3 Light Leather, 2 Coarse Thread each" },
  { from = 50,  to = 50,  train = "Journeyman (skill 50, level 10)" },
  { from = 70,  to = 80,  craft = "Embossed Leather Pants", n = 10, mats = "1 Cured Light Hide, 6 Light Leather, 2 Coarse Thread each (or 14 Embossed Leather Gloves, 3 Light Leather, 2 Coarse Thread each)" },
  { from = 80,  to = 95,  craft = "Cured Medium Hide", n = 20, mats = "1 Medium Hide, 1 Salt each. Keep them for the belts at 105. (Or 19 Fine Leather Belts, 6 Light Leather, 2 Coarse Thread each)" },
  { from = 95,  to = 105, craft = "Fine Leather Belt", n = 22, mats = "6 Light Leather, 2 Coarse Thread each. Keep 20." },
  { from = 105, to = 125, craft = "Dark Leather Belt", n = 20, mats = "1 Fine Leather Belt, 1 Cured Medium Hide, 2 Fine Thread, 1 Gray Dye each (Skipped the Cured Medium Hides at 80-95? Make 16 Dark Leather Pants to 120 instead, 12 Medium Leather, 1 Gray Dye, 1 Fine Thread each, then 5 Hillman's Leather Gloves)" },
  { from = 125, to = 125, train = "Expert (skill 125, level 20, 50 silver)" },
  { from = 125, to = 130, craft = "Heavy Leather", n = 8, mats = "5 Medium Leather each" },
  { from = 130, to = 143, craft = "Cured Heavy Hide", n = 25, mats = "1 Heavy Hide, 3 Salt each. Keep them for the shoulders and gloves. (Heavy Hides hard to get, or dearer than 294 Medium Leather? Make 21 Hillman's Leather Gloves from 130 to 150 instead)" },
  { from = 143, to = 150, craft = "Hillman's Leather Gloves", n = 8, mats = "14 Medium Leather, 4 Fine Thread each" },
  { from = 150, to = 165, craft = "Barbaric Shoulders", n = 15, mats = "8 Heavy Leather, 1 Cured Heavy Hide, 2 Fine Thread each. Skipped the Cured Heavy Hides at 130-143? Make or buy 15 now (or 15 Barbaric Leggings, 10 Heavy Leather, 1 Moss Agate, 2 Fine Thread each)" },
  { from = 165, to = 175, craft = "Guardian Gloves", n = 10, mats = "4 Heavy Leather, 1 Cured Heavy Hide, 1 Silken Thread each (or 10 Barbaric Harness)" },
  { from = 175, to = 185, craft = "Barbaric Harness", n = 10, mats = "14 Heavy Leather, 2 Fine Thread, 1 Iron Buckle each (or 10 Thick Armor Kits, 5 Thick Leather, 1 Silken Thread each)" },
  { from = 185, to = 205, craft = "Nightscape Headband", n = 22, mats = "5 Thick Leather, 2 Silken Thread each" },
  { from = 200, to = 200, train = "Artisan (skill 200, level 35)" },
  { from = 205, to = 235, craft = "Nightscape Pants", n = 36, mats = "14 Thick Leather, 4 Silken Thread each (only the Artisan trainers teach it: they sell for more than the boots)" },
  { from = 235, to = 265, craft = "Blue Suede Shoes", n = 36, mats = "8 Rugged Leather, 1 Blue Dye, 1 Rune Thread each (pattern: drops from Dark Iron Taskmasters, Searing Gorge, or the Auction House; buy the cheaper of it or Tooled Leather Boots, up to 13 gold. With the boots pattern: 5 Wicked Leather Gauntlets to 240, then 27 Tooled Leather Boots, 8 Rugged Leather, 1 Orange Dye, 1 Rune Thread each. Neither pattern? 36 Wicked Leather Gauntlets, 8 Rugged Leather, 1 Black Dye, 1 Rune Thread each; pattern: Werg Thickblade, Tirisfal Glades; Leonard Porter, Western Plaguelands; Bind on Pickup)" },
  { from = 265, to = 300, craft = "Runic Leather Headband", n = 49, mats = "14 Rugged Leather, 10 Runecloth, 1 Rune Thread each (pattern: Jase Farlane, Light's Hope Chapel. Look on the Auction House first: 49 Tooled Leather Crowns, 14 Rugged Leather, 1 Orange Dye, 1 Rune Thread each, if the pattern costs less than 300 Runecloth. Tribal Leatherworkers: 49 Chimeric Vests, 10 Rugged Leather, 10 Chimera Leather, 1 Rune Thread each. Or, with a second pattern: 5 Runic Leather Headbands to 270, then 36 Tooled Leather Bracers, 10 Rugged Leather, 1 Orange Dye, 1 Rune Thread each; or 10 Runic Leather Headbands to 275, then 27 Blue Suede Bracers, 10 Rugged Leather, 1 Blue Dye, 1 Rune Thread each; or 15 Runic Leather Headbands to 280, then 20 Blue Suede Hats, 16 Rugged Leather, 4 Blue Dye, 1 Rune Thread each)" },
}
L.mats = { 2318, 2319, 4234, 4304, 8170, 783, 4232, 4235, 8169, 8171 }
RG.RegisterProfession("Leatherworking", L)
