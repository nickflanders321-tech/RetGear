-- WorldPath.lua: the quest NPC's tooltip line and star list, and the four path views behind /wp path.
return {
  {
    name = "world-path-views",
    about = "/wp path dots, beacon, compass and feet each draw from the guide's pin without an error, off hides them, "
      .. "and the NPC the guide sends you to is known by name with what to do there",
    race = "Orc", class = "WARRIOR", level = 1,
    run = function(T)
      local RG, W = T.RG, T.W
      T.step(6)
      local obj = RG.Objective(true)
      local it = obj and obj.stop and obj.stop.items and obj.stop.items[1]
      T.ok(it and it.label, "the guide's first stop has someone to see")
      if not (it and it.label) then return end
      local lines, star = RG.NpcWanted(it.label)
      T.ok(lines and lines[1] and lines[1]:find(it.act == "turnin" and "^hand in " or "^pick up "), "that NPC's tooltip line says what to do there")
      T.eq(star, true, "and it gets the star")
      T.eq(RG.NpcWanted("Nobody At All"), nil, "an NPC the guide doesn't want gets nothing")
      T.eq(select(4, RG.WorldPathState()), false, "no path view until one is picked")
      for _, m in ipairs({ "dots", "beacon", "compass", "feet" }) do
        T.slash("/wp path " .. m); T.step(2)
        local n, _, _, shown = RG.WorldPathState()
        T.eq(RG.db.worldPath, m, "/wp path " .. m .. " is kept")
        T.eq(shown, true, m .. ": the drawing is on")
        T.ok(n >= 1, m .. ": the way ahead ends at the pin (" .. tostring(n) .. " points)")
      end
      T.slash("/wp path test"); T.slash("/wp path pitch 25"); T.slash("/wp path pitch"); T.slash("/wp path")
      T.slash("/wp path off"); T.step(1)
      T.eq(select(4, RG.WorldPathState()), false, "off: nothing drawn")
      T.eq(RG.db.worldPath, nil, "and nothing kept")
    end,
  },
}
