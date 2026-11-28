-- The new card features: a camp card, a Prismatic Mythic (big view and collection), the Reserve page with the Vault and the meter.
--   lua5.1 tools/harness/run.lua --shoot tools/render/scenes/stage.lua --out DIR
return function(T, opts)
  local RG, G = T.RG, T.G
  local u = RG.ArcadeUI
  T.slash("/wp arcade"); T.step(1)
  if G.WaypathSetup then G.WaypathSetup:Hide() end
  local function big(name, fin, shot)
    local c = u.byKey[name]; if not c then return end
    RG.ArcadeAddPull(c, fin)
    RG.ArcadeOpenDetail(c); T.step(0.8)
    T.shoot(shot)
    if G.WaypathArcadeCard then G.WaypathArcadeCard:Hide() end
  end
  big("Master Forge", 4, "camp-forge")
  big("Molten Foundry", 4, "camp-foundry")
  big("Dreadsteed", 4, "mythic-fullart")
  big("Dreadsteed", 5, "mythic-prismatic")
  T.step(1.3); 
  local a = u.store(); a.coins = 900; a.chase = 150
  RG.ArcadeReserveOpen("packs"); T.step(0.8); T.shoot("reserve")
  a.chase = RG.ARCADE_CHASE_CAP
  if RG.ArcadeRefresh then RG.ArcadeRefresh(true) end
  T.step(0.5); T.shoot("reserve-full")
  -- the Today page (the meter among the limits)
  local v = RG.ArcadeView
  if v then v.mode = "today"; RG.ArcadeRefresh(true); T.step(0.6); T.shoot("today-meter") end
  -- a pack opened with a full meter: a Prismatic joins it
  a.chase = RG.ARCADE_CHASE_CAP; a.free = 3
  if v then v.mode = "collection" end
  local fr = G.WaypathArcade
  if fr and fr.buyNow then
    fr.buyNow("normal"); T.step(0.8)
    local reveal = G.WaypathArcadePack
    if reveal and reveal:IsShown() then
      for i = 1, 3 do if reveal.phase == "seal" then T.run(reveal.seal, "OnMouseDown", "LeftButton"); T.step(0.2); T.run(reveal.seal, "OnMouseUp", "LeftButton"); T.step(0.3) end end
      T.step(8); T.shoot("pack-dealt")
      T.click(reveal.all); T.step(14); T.shoot("pack-turned")
    end
  end
end
