-- Waypath+ profession data: Fishing (secondary). The full fishing guide (zones by
-- skill, lures, poles, the derby, the fishing panel) lives in Fish.lua and under
-- Fishing on the Professions page; this file gives Fishing the same trainer and plan shape as the rest.
local _, RG = ...
local F = { name = "Fishing", kind = "secondary", icon = "Interface\\Icons\\Trade_Fishing" }
F.source = "wow-professions.com WoW Forever guide"
F.train = {
  start = { O = "Lau'Tiki in Sen'jin Village", R = "Lau'Tiki in Sen'jin Village", T = "Harn Longcast in Mulgore", U = "Clyde Kellen at Brightwater Lake, Tirisfal", S = "a Zephras Isle trainer, or any capital" },
  apprentice = "Lumak (Orgrimmar), Armand Cromwell (Undercity), Kah Mistrunner (Thunder Bluff)",
  journeyman = "any Fishing trainer (skill 50, level 10)",
  expert = "the book Expert Fishing - The Bass and You (Old Man Heming, Booty Bay; skill 125)",
  artisan = "Nat Pagle (Tidefury Cove, Dustwallow Marsh): his quest Nat Pagle, Angler Extreme (skill 225, level 35)",
  quest = { artisan = "Nat Pagle, Angler Extreme" },
}

-- Alliance: the same trainers, in Stormwind, Ironforge, Darnassus and the starting zones (Profile.lua uses this one for Alliance characters).
F.trainA = {
  start = { H = "Arnold Leland in Stormwind", D = "Grimnur Stonebrand in Ironforge", G = "Grimnur Stonebrand in Ironforge", N = "Astaia in Darnassus", A = "Arnold Leland in Stormwind" },
  apprentice = "Arnold Leland (Stormwind), Grimnur Stonebrand (Ironforge), Astaia (Darnassus), Harold Riggs (Wetlands)",
  journeyman = "any Fishing trainer (skill 50, level 10)",
  expert = "the book Expert Fishing - The Bass and You (Old Man Heming, Booty Bay; skill 125)",
  artisan = "Nat Pagle (Tidefury Cove, Dustwallow Marsh): his quest Nat Pagle, Angler Extreme (skill 225, level 35)",
  quest = { artisan = "Nat Pagle, Angler Extreme" },
}
F.supplies = "Fishing Pole and Shiny Baubles: Fishing supply vendors in every capital."
F.fishTab = true
RG.RegisterProfession("Fishing", F)
