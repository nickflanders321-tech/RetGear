-- WorldPath.lua: the quest NPC's tooltip line and star list, and the compass strip behind /wp path.
return {
  {
    name = "world-path-views",
    about = "/wp path compass reads the way from the guide's pin without an error, off hides it, "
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
      T.eq(select(3, RG.WorldPathState()), false, "no compass until it's switched on")
      T.slash("/wp path compass"); T.step(2)
      local n, _, shown = RG.WorldPathState()
      T.eq(RG.db.worldPath, "compass", "/wp path compass is kept")
      T.eq(shown, true, "the compass is on")
      T.ok(n >= 1, "the way ahead ends at the pin (" .. tostring(n) .. " points)")
      local mover
      for _, m in ipairs(RG.__movers) do if m.key == "compass" then mover = m end end
      T.ok(mover, "the compass can be placed with /wp move")
      T.slash("/wp move"); T.step(1); T.slash("/wp move"); T.step(1)
      T.slash("/wp path dots"); T.slash("/wp path")
      T.eq(RG.db.worldPath, "compass", "a view that is gone changes nothing")
      T.slash("/wp path off"); T.step(1)
      T.eq(select(3, RG.WorldPathState()), false, "off: nothing drawn")
      T.eq(RG.db.worldPath, nil, "and nothing kept")
    end,
  },
}
