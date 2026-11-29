-- The Vault unboxing: the violet seal, the crack, the slab. Plays what the Vault button plays.
--   lua5.1 tools/harness/run.lua --shoot tools/render/scenes/vault.lua --out DIR
return function(T, opts)
  local RG, G = T.RG, T.G
  local u = RG.ArcadeUI
  T.slash("/wp arcade"); T.step(1)
  if G.WaypathSetup then G.WaypathSetup:Hide() end
  local a = u.store(); a.coins = 5000
  RG.ArcadeReserveOpen("packs"); T.step(0.5)
  local ok, rec, s = RG.ArcadeReserveBuy("vault")
  if not ok then print("buy failed", rec) return end
  RG.ArcadeGradePlay(rec, s, { reserve = { name = "Vault", price = 400 }, sub = "Vault pack  ·  graded and cased by the Waypoint Grading Guild", note = "Full art print" })
  local rv = G.WaypathGradeReveal
  T.step(0.5); T.shoot("vault-seal")
  T.click(rv.wax)
  for i = 1, 80 do T.step(0.2); if i == 3 or i == 6 or i == 10 or i == 16 or i == 24 or i == 36 or i == 60 then T.shoot("vault-" .. i) end end
end
