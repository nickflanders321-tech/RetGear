-- Misprints: a rare off-centre print of an ordinary pack card, recorded per card and print and flagged in the pull.
return {
  {
    name = "misprint",
    about = "with the rate forced to 1, a pack's cards come as Misprints and are counted per card and print; Mythics never are",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      local a = RG.ArcadeUI.store()
      a.coins = 5000
      local keep = RG.ARCADE_MISPRINT_RATE
      RG.ARCADE_MISPRINT_RATE = 1
      local got = RG.ArcadeOpenPack("normal")
      RG.ARCADE_MISPRINT_RATE = keep
      T.ok(got and #got > 0, "a pack opened")
      local n, plainOnly = 0, true
      for _, g in ipairs(got or {}) do
        if g.card.tier == 7 then plainOnly = plainOnly and not g.misprint
        else
          T.ok(g.misprint, g.card.name .. " is a Misprint")
          n = n + 1
        end
      end
      T.ok(plainOnly, "a Mythic is never a Misprint")
      local total = 0
      for _, v in pairs(a.misprint or {}) do total = total + v end
      T.eq(total, n, "each is counted")
      T.eq(RG.ARCADE_MISPRINT_RATE, 1 / 400, "the rate is restored to 1 in 400")
    end,
  },
}
