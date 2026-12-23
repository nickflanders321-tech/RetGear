-- A dungeon's page and a raid's, tab by tab (the page mockup's D1, D2, D4 and R1, 2026-12-23): Ragefire Chasm's
-- Overview, Bosses and Quests, then The Barrow Deeps' Overview and Bosses. Run as a level 28 Orc Priest; the raid
-- pages show whatever the character's level makes of them:
--   lua5.1 tools/harness/run.lua --race Orc --class PRIEST --level 28 --shoot tools/render/scenes/dungeonpage.lua --out DIR
return function(T)
  local RG, G = T.RG, T.G
  -- (no "New" bubbles, and the login's toasts gone by)
  RG.db.seenTips = setmetatable({}, { __index = function() return true end })
  T.step(30)
  T.slash("/wp"); T.step(1)
  if G.WaypathSetup then G.WaypathSetup:Hide() end
  local f = G.WaypathFrame
  if f then f:SetSize(1400, 760); if RG.UIRelayout then RG.UIRelayout() end end
  RG.ShowDungeon("Ragefire Chasm", "over"); T.step(1)
  T.shoot("dungeon-overview")
  RG.ShowDungeon("Ragefire Chasm", "bosses", { boss = 2 }); T.step(1)
  T.shoot("dungeon-bosses")
  RG.ShowDungeon("Ragefire Chasm", "quests"); T.step(1)
  T.shoot("dungeon-quests")
  RG.ShowRaid("The Barrow Deeps"); T.step(1)
  T.shoot("raid-overview")
  RG.ShowRaid("The Barrow Deeps", "bosses"); T.step(1)
  T.shoot("raid-bosses")
end
