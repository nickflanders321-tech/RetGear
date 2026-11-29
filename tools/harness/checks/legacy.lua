-- Legacy stages (ArcadeLegacy.lua): Summoned on owning the card, Bound on knowing the real mount, Mastered after 10 Arena wins.
return {
  {
    name = "legacy-stages",
    about = "a Legacy mount goes Summoned, Bound, then Mastered after 10 Arena wins with it in the deck, paying once",
    race = "Orc", class = "WARLOCK", level = 60,
    run = function(T)
      local RG = T.RG
      local a = RG.ArcadeUI.store()
      local name = "Dreadsteed"
      T.eq(RG.ArcadeMountLegacyStage(name), 0, "not started before you own it")
      a.cards[name] = { [4] = 1 }
      T.eq(RG.ArcadeMountLegacyStage(name), 1, "Summoned once pulled")
      local real = RG.ArcadeMountLegacyKnows
      RG.ArcadeMountLegacyKnows = function(id) return id == RG.ARCADE_LEGACY[name] end
      RG.ArcadeMountLegacyCheck()
      RG.ArcadeMountLegacyKnows = real
      T.eq(RG.ArcadeMountLegacyStage(name), 2, "Bound once the mount is known")
      local deck = { cards = { [name] = 1 } }
      local coins = a.coins or 0
      for i = 1, 9 do RG.ArcadeMountLegacyWin(a, deck) end
      T.eq(RG.ArcadeMountLegacyStage(name), 2, "still Bound after 9 wins")
      local lines = RG.ArcadeMountLegacyWin(a, deck)
      T.eq(RG.ArcadeMountLegacyStage(name), 3, "Mastered on the 10th")
      T.ok(#lines == 1 and (a.coins or 0) == coins + 60, "it pays once")
      RG.ArcadeMountLegacyWin(a, deck)
      T.eq(a.coins, coins + 60, "and not again")
      local other = { cards = {} }
      RG.ArcadeMountLegacyWin(a, other)
      T.eq(a.legacy[name].wins, 11, "a deck without the card doesn't count")
      -- every Mythic mount has a spell, and the Black tank takes any of its three
      local n = 0
      for _, v in pairs(RG.ARCADE_LEGACY) do n = n + 1 end
      T.eq(n, 26, "all 26 mounts have a Legacy")
      for mname in pairs(RG.ARCADE_LEGACY) do T.ok(RG.ArcadeUI.byKey[mname], mname .. " is a card") end
      T.ok(RG.ArcadeMountLegacyKnows({ 1, 2 }) == false, "no spell known: not Bound")
    end,
  },
}
