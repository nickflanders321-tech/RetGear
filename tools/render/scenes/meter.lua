-- The meter in the reveal: a loaded pack's seal (shimmer), the bar climbing on a normal pack, and a pack it pays out in.
--   lua5.1 tools/harness/run.lua --shoot tools/render/scenes/meter.lua --out DIR
return function(T, opts)
  local RG, G = T.RG, T.G
  local u = RG.ArcadeUI
  T.slash("/wp arcade"); T.step(1)
  if G.WaypathSetup then G.WaypathSetup:Hide() end
  local a = u.store()
  local function open(tag, chase)
    a.chase = chase; a.free = 3
    local fr = G.WaypathArcade
    fr.buyNow("normal"); T.step(0.8)
    local reveal = G.WaypathArcadePack
    if not (reveal and reveal:IsShown()) then return end
    T.shoot(tag .. "-seal")
    for i = 1, 3 do if reveal.phase == "seal" then T.run(reveal.seal, "OnMouseDown", "LeftButton"); T.step(0.2); T.run(reveal.seal, "OnMouseUp", "LeftButton"); T.step(0.3) end end
    T.step(7)
    T.click(reveal.all)
    for i = 1, 60 do T.step(0.5); if (reveal.flipped or 0) >= #(reveal.got or {}) then break end end
    T.step(0.3); T.shoot(tag .. "-mid")
    T.step(1.2); T.shoot(tag .. "-end")
    if reveal.ok then T.click(reveal.ok) end
    T.step(1)
  end
  open("normal", 100)
  open("loaded", RG.ARCADE_CHASE_CAP)
end
