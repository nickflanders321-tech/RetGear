-- Your Reflection: the big view and the collection.   lua5.1 tools/harness/run.lua --shoot tools/render/scenes/reflection.lua --out DIR
return function(T, opts)
  local RG, G = T.RG, T.G
  local u = RG.ArcadeUI
  T.slash("/wp arcade"); T.step(1)
  if G.WaypathSetup then G.WaypathSetup:Hide() end
  RG.ArcadeReflectionCheck()
  if G.WaypathArcadePack then G.WaypathArcadePack:Hide() end
  local c = u.byKey["~Reflection"]
  if not c then io.stdout:write("no reflection\n") return end
  RG.ArcadeOpenDetail(c); T.step(1)
  T.shoot("reflection-big")
  if G.WaypathArcadeCard then G.WaypathArcadeCard:Hide() end
  RG.ArcadeRefresh(true); T.step(0.5); T.shoot("reflection-collection")
  -- Legacy pips and a Misprint ribbon
  local a = u.store()
  local d = u.byKey["Dreadsteed"]
  RG.ArcadeAddPull(d, 4)
  a.legacy = { Dreadsteed = { bound = true, wins = 4 } }
  local cc = u.byKey["Master Forge"]; RG.ArcadeAddPull(cc, 4)
  a.misprint = { ["Dreadsteed:4"] = 1 }
  RG.ArcadeRefresh(true); T.step(0.5); T.shoot("stamps-collection")
  RG.ArcadeOpenDetail(d); T.step(0.8); T.shoot("stamps-big")
end
