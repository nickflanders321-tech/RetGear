-- Waypath+ profession data: Engineering. Horde route from the wow-professions.com WoW
-- Forever guide (beta data; past 225 not yet tested on Forever). Pairs with Mining.
local _, RG = ...
local G = { name = "Engineering", kind = "craft", icon = "Interface\\Icons\\Trade_Engineering" }
G.source = "wow-professions.com WoW Forever guide (checked against the game's recipe tables)"
G.train = {
  start = { O = "Mukdrak in Razor Hill", R = "Mukdrak in Razor Hill", T = "Thund in Orgrimmar", U = "Graham Van Talen in Undercity", S = "Thund in Orgrimmar" },
  apprentice = "Thund (Orgrimmar), Graham Van Talen (Undercity)",
  journeyman = "Nogg (Orgrimmar), Franklin Lloyd (Undercity)",
  expert = "Roxxik (Orgrimmar)",
  artisan = "Buzzek Bracketswing (Gadgetzan, Tanaris)",
}

-- Alliance: the same trainers, in Stormwind, Ironforge, Darnassus and the starting zones (Profile.lua uses this one for Alliance characters).
-- Each rank is taught by the trainer titled one rank up (Expert Engineers teach Journeyman, Artisans teach Expert,
-- Masters teach Artisan): cMaNGOS npc_trainer, and Roxxik teaching Expert in game (2026-12-20).
G.trainA = {
  start = { H = "Sprite Jumpsprocket in Stormwind", D = "Bronk Guzzlegear in Kharanos", G = "Bronk Guzzlegear in Kharanos", N = "Sprite Jumpsprocket in Stormwind", A = "Sprite Jumpsprocket in Stormwind" },
  apprentice = "Sprite Jumpsprocket (Stormwind), Jemma Quikswitch (Ironforge), Bronk Guzzlegear (Dun Morogh)",
  journeyman = "Lilliam Sparkspindle (Stormwind), Trixie Quikswitch (Ironforge)",
  expert = "Springspindle Fizzlegear (Ironforge)",
  artisan = "Buzzek Bracketswing (Gadgetzan, Tanaris)",
}
G.supplies = "Blacksmith Hammer and Weak Flux: the Engineering or Blacksmithing Supply vendor by the trainer."
G.plan = {
  { from = 1,   to = 35,  craft = "Rough Blasting Powder", n = 56, mats = "1 Rough Stone each. Keep them all." },
  { from = 35,  to = 55,  craft = "Handful of Copper Bolts", n = 28, mats = "1 Copper Bar each. Keep them all." },
  { from = 50,  to = 50,  train = "Journeyman (skill 50, level 10)" },
  { from = 55,  to = 56,  craft = "Arclight Spanner", n = 1, mats = "6 Copper Bar (keep it)" },
  { from = 56,  to = 75,  craft = "Rough Copper Bomb", n = 28, mats = "1 Copper Bar, 1 Handful of Copper Bolts, 2 Rough Blasting Powder, 1 Linen Cloth each" },
  { from = 75,  to = 93,  craft = "Coarse Blasting Powder", n = 27, mats = "1 Coarse Stone each. Keep them." },
  { from = 93,  to = 97,  craft = "Coarse Dynamite", n = 9,  mats = "3 Coarse Blasting Powder, 1 Linen Cloth each" },
  { from = 97,  to = 105, craft = "Silver Contact", n = 10, mats = "1 Silver Bar each (makes 5). Keep them: 49 for the Big Bronze Bombs from 145." },
  { from = 105, to = 125, craft = "Bronze Tube", n = 27, mats = "2 Bronze Bar, 1 Weak Flux each" },
  { from = 125, to = 125, train = "Expert (skill 125, level 20, 50 silver)" },
  { from = 125, to = 145, craft = "Heavy Blasting Powder", n = 98, mats = "1 Heavy Stone each. Keep them all for the Big Bronze Bombs." },
  { from = 145, to = 150, craft = "Big Bronze Bomb", n = 7, mats = "2 Heavy Blasting Powder, 3 Bronze Bar, 1 Silver Contact each" },
  { from = 150, to = 170, craft = "Big Bronze Bomb", n = 42, mats = "2 Heavy Blasting Powder, 3 Bronze Bar, 1 Silver Contact each" },
  { from = 170, to = 172, craft = "Gold Power Core", n = 3, mats = "1 Gold Bar each (makes 3). Keep them: 5 for the Gyrochronatoms now, 4 at 194." },
  { from = 172, to = 175, craft = "Gyrochronatom", n = 5, mats = "1 Iron Bar, 1 Gold Power Core each" },
  { from = 175, to = 193, craft = "Solid Blasting Powder", n = 69, mats = "2 Solid Stone each. Keep them: 21 for the triggers at 200, 40 for the bombs at 238, 8 for the Gyro-Shots at 257." },
  { from = 193, to = 194, craft = "Gyromatic Micro-Adjustor", n = 1, mats = "4 Steel Bar (keep it)" },
  { from = 194, to = 195, craft = "Gyrochronatom", n = 4, mats = "1 Iron Bar, 1 Gold Power Core each" },
  { from = 195, to = 200, craft = "Mithril Tube", n = 6, mats = "3 Mithril Bar each" },
  { from = 200, to = 200, train = "Artisan (skill 200, level 35)" },
  { from = 200, to = 215, craft = "Unstable Trigger", n = 21, mats = "1 Mithril Bar, 1 Mageweave Cloth, 1 Solid Blasting Powder each" },
  { from = 215, to = 238, craft = "Mithril Casing", n = 40, mats = "3 Mithril Bar each" },
  { from = 238, to = 250, craft = "Hi-Explosive Bomb", n = 20, mats = "2 Mithril Casing, 1 Unstable Trigger, 2 Solid Blasting Powder each" },
  { from = 250, to = 257, craft = "Dense Blasting Powder", n = 15, mats = "2 Dense Stone each. Keep them for the Thorium Shells at 285." },
  { from = 257, to = 260, craft = "Mithril Gyro-Shot", n = 4, mats = "2 Mithril Bar, 2 Solid Blasting Powder each" },
  { from = 260, to = 280, craft = "Thorium Widget", n = 20, mats = "3 Thorium Bar, 1 Runecloth each (schematic: an Engineering supplier in a capital city; Sovik in Orgrimmar for the Horde)" },
  { from = 280, to = 285, craft = "Thorium Widget", n = 7, mats = "3 Thorium Bar, 1 Runecloth each" },
  { from = 285, to = 300, craft = "Thorium Shells", n = 15, mats = "2 Thorium Bar, 1 Dense Blasting Powder each (schematic at skill 285). The guide also makes 16 Thorium Tubes here: 6 Thorium Bar each (schematic: Xizzer Fizzbolt, Everlook; binds when picked up)" },
}
G.mats = { 2835, 2836, 2838, 7912, 12365, 2840, 2841, 3575, 3859, 3860, 12359, 3577 }
RG.RegisterProfession("Engineering", G)
