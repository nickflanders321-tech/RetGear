-- Waypath+ cards: a Legendary should be a legend. There were more Legendary creatures than Epic ones, because every rare
-- spawn the game draws with a gold-and-silver dragon counted; these lesser-known ones are Epic now. Hand-made: edit here.
-- Copies you own stay yours. For the two weeks after the update they still refund as a Legendary (RG.ArcadeRefundValue).
local _, RG = ...
RG.ARCADE_WAS_TIER = {}
local NOW_EPIC = {
  -- rare spawns and hunters' beasts of the zones
  "Shade of Taerar", "Sentinel Amarassan", "Maws", "Aean Swiftriver", "Thora Feathermoon", "Hannah Bladeleaf", "Marcus Bel", "Foreman Rigger",
  "Taskmaster Whipfang", "Sister Hatelash", "Emogg the Crusher", "Brainwashed Noble", "Swiftmane", "Rocklance", "Swinegart Spearhide",
  "Elder Mystic Razorsnout", "Sorrow Wing", "Boahn", "Trigore the Lasher", "Sister Rathtalon", "Takk the Leaper", "Scaldaron", "Gesharahan",
  "Princess Tempestria", "Baron Charr", "The Windreaver", "Avalanchion", "Khonsu", "Dream Fog", "Teremus the Devourer", "Twilight Corrupter",
  -- helpers, echoes and doubles of the raids' bosses
  "Spirit of Azuregos", "Spirit of Blaumeux", "Spirit of Korth'azz", "Spirit of Mograine", "Spirit of Zeliek", "Massive Infernal", "Lieutenant General Nokhor",
  "Qiraji Lieutenant General", "Duke Landressar", "Emissary Roman'khan", "Christmas Warchief Rend Blackhand", "Ohgan", "Gri'lek", "Hazza'rah", "Renataki",
  "Wushoolay", "Sonya Darkhallow",
}
local is = {}
for _, n in ipairs(NOW_EPIC) do is[n] = true end
for _, r in ipairs(RG.ARCADE_DATA or {}) do
  if r[1] == 2 and r[3] == 5 and is[r[2]] then r[3] = 4; RG.ARCADE_WAS_TIER[r[9] or r[2]] = 5 end
end
