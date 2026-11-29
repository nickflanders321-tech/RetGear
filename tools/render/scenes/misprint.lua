-- Misprint ribbons on ordinary, holo, full art and Mythic cards, big and in the collection.
--   lua5.1 tools/harness/run.lua --shoot tools/render/scenes/misprint.lua --out DIR
return function(T, opts)
  local RG, G = T.RG, T.G
  local u = RG.ArcadeUI
  T.slash("/wp arcade"); T.step(1)
  if G.WaypathSetup then G.WaypathSetup:Hide() end
  if G.WaypathArcadePack then G.WaypathArcadePack:Hide() end
  local a = u.store(); a.misprint = {}
  local picks, seen = {}, {}
  for _, c in ipairs(u.CARDS) do
    if c.tier and c.tier <= 7 and not seen[c.tier] and c.name and #c.name < 22 and not c.bound and c.kind ~= 4 then seen[c.tier] = true; picks[#picks + 1] = c end
  end
  for i, c in ipairs(picks) do
    local f = ({ 1, 2, 3, 4, 4, 4, 4 })[i] or 1
    RG.ArcadeAddPull(c, f)
    a.misprint[(c.key or c.name) .. ":" .. f] = 1
  end
  RG.ArcadeRefresh(true); T.step(0.6); T.shoot("misprint-collection")
  RG.ArcadeOpenDetail(picks[1]); T.step(0.8); T.shoot("misprint-big-common")
  if G.WaypathArcadeCard then G.WaypathArcadeCard:Hide() end
  RG.ArcadeOpenDetail(picks[#picks]); T.step(0.8); T.shoot("misprint-big-top")
end
