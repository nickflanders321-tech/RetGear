-- A raid's pack must be able to give its bosses (the user's report of 2026-12-15: every Barrow Deeps card was the raid's own).
return {
  {
    name = "raid-packs-give-bosses",
    about = "no raid boss with a creature number is held out of packs, so a raid's pack holds more than the raid's own card",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      for _, d in ipairs(RG.ARCADE_RAIDS) do
        local held = {}
        for _, b in ipairs(d.raid.bosses) do if RG.ARCADE_HELD[b] and RG.ARCADE_DUNGEON_CREATURE[b] then held[#held + 1] = b end end
        T.eq(table.concat(held, ", "), "", d[1] .. ": no boss with a model to come held back")
      end
    end,
  },
}
