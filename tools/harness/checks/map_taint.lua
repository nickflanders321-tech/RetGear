-- The game's map pin is never set or cleared while the world map is open (Speed.lua, RG.PinWaypoint): the map's pin
-- code would run inside our call, its pin pools would carry our taint, and every later fight that opens the map was
-- blocked from SetPassThroughButtons and blamed on Waypath+ (the user's /wp errors, 2026-12-06). It waits for the map
-- to close, as it waits for a fight to end.
return {
  {
    name = "map-pin-waits-for-the-map",
    about = "a pin or a clear asked for while the world map is open reaches the game only once the map is closed",
    race = "Orc", class = "WARRIOR", level = 1,
    run = function(T)
      local RG, W, G = T.RG, T.W, T.G
      T.step(6)
      local CM = W.apis.C_Map
      local sets, clears = 0, 0
      local realSet, realClear = CM.SetUserWaypoint, CM.ClearUserWaypoint
      CM.SetUserWaypoint = function(...) sets = sets + 1; return realSet(...) end
      CM.ClearUserWaypoint = function(...) clears = clears + 1; if realClear then return realClear(...) end end
      local map = G.WorldMapFrame
      map:Show(); T.step(0.5)
      RG.PinWaypoint({ 1411, 52.0, 68.0, "Somewhere" })
      T.step(2)
      T.eq(sets, 0, "the world map open: a pin asked for doesn't reach the game")
      map:Hide(); T.step(1)
      T.eq(sets, 1, "the map closed: it's set")
      map:Show(); T.step(0.5)
      RG.ClearWaypoint(); T.step(2)
      T.eq(clears, 0, "the world map open: a clear waits too")
      map:Hide(); T.step(1)
      T.eq(clears, 1, "and happens once it's closed")
      -- a fight that ends with the map still open: the pin waits on for the map
      W.combat = true; W.fire("PLAYER_REGEN_DISABLED")
      RG.PinWaypoint({ 1411, 50.0, 60.0, "Elsewhere" }, true)
      map:Show(); W.combat = false; W.fire("PLAYER_REGEN_ENABLED"); T.step(2)
      T.eq(sets, 1, "the fight over but the map open: still waiting")
      map:Hide(); T.step(1)
      T.eq(sets, 2, "set once the map is closed")
      CM.SetUserWaypoint, CM.ClearUserWaypoint = realSet, realClear
    end,
  },
}
