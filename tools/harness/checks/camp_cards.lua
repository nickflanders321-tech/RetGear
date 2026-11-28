-- The camp object cards (ArcadeCampCards.lua): they exist, play as Camp structures in the Arena, and are earned at skill 300.
return {
  {
    name = "camp-cards",
    about = "eleven camp object cards exist, derive into 0 Attack Camp structures with their rules, and skill 300 in the profession earns the card once",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      local U = RG.ArcadeUI
      T.ok(U and U.byKey, "the Arena is loaded")
      local n = 0
      for _ in pairs(RG.ARCADE_CAMP) do n = n + 1 end
      T.eq(n, 11, "camp object cards")
      local B = RG.Battle
      for name, my in pairs(RG.ARCADE_CAMP) do
        local c = U.byKey[name]
        T.ok(c, name .. " is a card")
        if c then
          T.ok(c.mythic == my, name .. " is painted from its camp table")
          local d = B.derive(c)
          T.ok(d and d.type == "minion" and d.atk == 0 and d.tribe == "camp", name .. " is a 0 Attack Camp structure")
          T.ok(d and d.text and #d.text > 5, name .. " has rules text")
        end
      end
      -- earned at 300, once
      local real = RG.Professions
      RG.Professions = function() return { Blacksmithing = { rank = 300, max = 300 }, Alchemy = { rank = 299, max = 300 } } end
      RG.ArcadeCampCheck()
      local a = U.store()
      T.ok(a.cards["Master Forge"] and (a.cards["Master Forge"][4] or 0) == 1, "Blacksmithing 300 earns the Master Forge as a Full art")
      T.ok(not a.cards["Alchemy Laboratory"], "Alchemy 299 does not earn the Laboratory")
      a.cards["Master Forge"][4] = 0
      RG.ArcadeCampCheck()
      T.eq(a.cards["Master Forge"][4], 0, "it is not earned a second time")
      RG.Professions = real
    end,
  },
}
