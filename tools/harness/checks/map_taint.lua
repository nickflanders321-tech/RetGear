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
  {
    -- Return to Podrig, taken from the bat master Michael Garrett with the map open (as you keep it), then the bat ride
    -- to the Sepulcher: the game's pin waited on the bat master, and the arrow with it said "Fly from The Sepulcher to
    -- Undercity" while the step card said Podrig (seen in play, 2026-12-19). The arrow follows the waiting pin.
    name = "arrow-follows-waiting-pin",
    about = "while the next pin waits for the map to close, the arrow already points at it, not at the step before",
    race = "Scourge", class = "MAGE", level = 15,
    run = function(T)
      local RG, G = T.RG, T.G
      local GARRETT = { 1458, 63.2, 48.6, "Michael Garrett" }
      local PODRIG = { 1421, 43.4, 41.7, "Deathguard Podrig" }
      local function strip(t) return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
      local function arrowText()
        local a = G.WaypathArrow
        if not (a and a:IsShown()) then return nil end
        return strip(a.label:GetText() or "") .. " | " .. strip(a.dist:GetText() or "") .. " | " .. strip(a.hint:GetText() or "")
      end
      -- (only the pins placed here: the guide doesn't pin steps of its own)
      RG.db.autoArrow = false
      -- (a few steps from him: standing on a pin is arriving, which lets go of it)
      T.go({ 1458, 66.0, 44.0 }); RG.PinWaypoint(GARRETT, true); T.step(2)
      T.ok(T.near(T.arrow(), GARRETT, 0.2), "the arrow's pin is on the bat master (" .. table.concat(T.arrow() or {}, ", ") .. ")")
      local map = G.WorldMapFrame
      map:Show(); T.step(0.5)
      -- (the guide moves on to the hand-in, as on taking the quest)
      RG.PinWaypoint(PODRIG, true); T.step(1)
      T.ok(T.near(T.arrow(), GARRETT, 0.2), "the map open: the game's pin stays where it was (" .. table.concat(T.arrow() or {}, ", ") .. ")")
      T.ok(RG.ArrowTarget(PODRIG) and not RG.ArrowTarget(GARRETT), "but the tracker's arrow mark is on Podrig")
      -- the bat ride, and landed at the Sepulcher, the map still open
      rawset(G, "UnitOnTaxi", function(u) return u == "player" end)
      for _, p in ipairs({ { 1420, 51, 71 }, { 1421, 67, 4 }, { 1421, 55, 25 } }) do T.go(p); T.step(5) end
      rawset(G, "UnitOnTaxi", function() return false end)
      T.go({ 1421, 45.6, 42.6 }); T.step(2)
      local txt = arrowText()
      T.ok(txt and txt:find("Deathguard Podrig", 1, true) and not txt:find("Fly", 1, true), "landed: the arrow points at Podrig, not a flight back (" .. tostring(txt) .. ")")
      local yd = txt and tonumber(txt:match("| (%d+) yd"))
      T.ok(yd and yd < 150, "a short walk away (" .. tostring(yd) .. " yd)")
      map:Hide(); T.step(1)
      T.ok(T.near(T.arrow(), PODRIG, 0.2), "the map closed: the game's pin goes to Podrig")
      -- a clear while the map is open: the arrow goes at once
      map:Show(); T.step(0.5)
      RG.ClearWaypoint(); T.step(1)
      T.ok(arrowText() == nil, "a clear waiting for the map: the arrow is off already (" .. tostring(arrowText()) .. ")")
      map:Hide(); T.step(1)
      T.ok(T.arrow() == nil and arrowText() == nil, "and the game's pin goes once the map is closed")
    end,
  },
}
