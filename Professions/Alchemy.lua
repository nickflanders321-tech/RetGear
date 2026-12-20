-- Waypath+ profession data: Alchemy. Horde route from the wow-professions.com WoW
-- Forever guide (beta data; 225-300 not yet tested on Forever). In Forever, Healing
-- Potions moved to First Aid.
local _, RG = ...
local A = { name = "Alchemy", kind = "craft", icon = "Interface\\Icons\\Trade_Alchemy" }
A.source = "wow-professions.com WoW Forever guide (checked against the game's recipe tables)"
A.train = {
  start = { O = "a capital trainer: Yelmak in Orgrimmar", R = "a capital trainer: Yelmak in Orgrimmar", T = "Bena Winterhoof in Thunder Bluff", U = "Doctor Marsh in Undercity", S = "a Zephras Isle trainer, or any capital" },
  apprentice = "Yelmak (Orgrimmar), Doctor Marsh (Undercity), Bena Winterhoof (Thunder Bluff)",
  journeyman = "Yelmak (Orgrimmar), Doctor Marsh (Undercity), Serge Hinott (Tarren Mill, Hillsbrad Foothills)",
  expert = "Doctor Herbert Halsey (Undercity)",
  artisan = "Rogvar (Stonard, Swamp of Sorrows)",
}

-- Alliance: the same trainers, in Stormwind, Ironforge, Darnassus and the starting zones (Profile.lua uses this one for Alliance characters).
A.trainA = {
  start = { H = "Alchemist Mallory in Goldshire", D = "Vosur Brakthel in Ironforge", G = "Vosur Brakthel in Ironforge", N = "Cyndra Kindwhisper in Dolanaar", A = "Tel'Athir in Stormwind" },
  apprentice = "Alchemist Mallory (Goldshire), Tel'Athir (Stormwind), Vosur Brakthel (Ironforge), Milla Fairancora (Darnassus)",
  journeyman = "Lilyssia Nightbreeze (Stormwind), Tally Berryfizz (Ironforge), Sylvanna Forestmoon (Darnassus)",
  expert = "Ainethil (Darnassus)",
  artisan = "Kylanna Windwhisper (Feathermoon Stronghold, Feralas)",
}
A.supplies = "Empty, Leaded and Crystal Vials: Alchemy and Trade Supply vendors (not in the shopping counts)."
A.plan = {
  { from = 1,   to = 11,  craft = "Elixir of Minor Force", n = 10, mats = "1 Silverleaf, 1 Empty Vial each (or Minor Arcane Elixir: 1 Peacebloom, 1 Empty Vial)" },
  { from = 11,  to = 56,  craft = "Elixir of Minor Defense", n = 45, mats = "1 Silverleaf, 1 Peacebloom, 1 Empty Vial each" },
  { from = 50,  to = 50,  train = "Journeyman (skill 50, level 10)" },
  { from = 56,  to = 70,  craft = "Minor Mana Potion", n = 15, mats = "1 Mageroyal, 1 Peacebloom, 1 Empty Vial each" },
  { from = 70,  to = 90,  craft = "Elixir of Minor Fortitude", n = 23, mats = "2 Earthroot, 1 Peacebloom, 1 Empty Vial each (or 20 Rage Potions: 1 Sharp Claw, 1 Briarthorn, 1 Empty Vial each)" },
  { from = 90,  to = 120, craft = "Elixir of Wisdom", n = 30, mats = "1 Mageroyal, 2 Briarthorn, 1 Empty Vial each (tailors use them later)" },
  { from = 120, to = 130, craft = "Lesser Mana Potion", n = 10, mats = "1 Mageroyal, 1 Stranglekelp, 1 Empty Vial each" },
  { from = 125, to = 125, train = "Expert (skill 125, level 20, 50 silver)" },
  { from = 130, to = 150, craft = "Fire Oil", n = 20, mats = "2 Firefin Snapper, 1 Empty Vial each (keep 30 oils)" },
  { from = 150, to = 166, craft = "Elixir of Fire Power", n = 16, mats = "2 Fire Oil, 1 Kingsblood, 1 Leaded Vial each" },
  { from = 166, to = 195, craft = "Mana Potion", n = 35, mats = "1 Stranglekelp, 1 Kingsblood, 1 Leaded Vial each" },
  { from = 195, to = 225, craft = "Nature Protection Potion", n = 36, mats = "1 Liferoot, 1 Stranglekelp, 1 Leaded Vial each (recipe: Bronk in Feralas)" },
  { from = 200, to = 200, train = "Artisan (skill 200, level 35)" },
  { from = 225, to = 234, craft = "Nature Protection Potion", n = 31, mats = "1 Liferoot, 1 Stranglekelp, 1 Leaded Vial each (or Transmute Iron to Gold or Transmute Mithril to Truesilver, recipes from Alchemist Pestlezugg, Gadgetzan: not great, but they work)" },
  { from = 234, to = 235, craft = "Philosopher's Stone", n = 1, mats = "4 Iron Bar, 1 Black Vitriol, 4 Purple Lotus, 4 Firebloom (keep it: transmutes need it)" },
  { from = 235, to = 240, craft = "Elixir of Greater Intellect", n = 5, mats = "1 Blindweed, 1 Khadgar's Whisker, 1 Crystal Vial each" },
  { from = 240, to = 250, craft = "Elixir of Greater Agility", n = 10, mats = "1 Sungrass, 1 Goldthorn, 1 Crystal Vial each" },
  { from = 250, to = 260, craft = "Stonescale Oil", n = 47, mats = "1 Stonescale Eel, 1 Leaded Vial each. Keep them for 265." },
  { from = 260, to = 265, craft = "Elixir of Greater Agility", n = 9, mats = "1 Sungrass, 1 Goldthorn, 1 Crystal Vial each" },
  { from = 265, to = 300, craft = "Elixir of Greater Defense", n = 44, mats = "2 Stonescale Oil, 1 Sungrass, 1 Crystal Vial each (or, with Recipe: Greater Stoneshield Potion from the Auction House, saving 29 Sungrass: 15 Elixirs of Greater Defense to 280, then 21 Greater Stoneshield Potions: 3 Stonescale Oil, 1 Thorium Ore, 1 Crystal Vial each)" },
}
A.mats = { 2447, 765, 785, 2449, 2450, 3820, 3356, 3357, 3821, 8836, 8838, 8839, 13466 }
RG.RegisterProfession("Alchemy", A)
