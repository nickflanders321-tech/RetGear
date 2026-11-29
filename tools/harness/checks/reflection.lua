-- Your Reflection (ArcadeReflection.lua): a Mythic of your own character, earned at the level cap, played as a 3/4 Taunt.
return {
  {
    name = "reflection",
    about = "at level 60 you earn Your Reflection once; it derives into a 5 mana 3/4 Taunt with its rules",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      local U = RG.ArcadeUI
      local a = U.store()
      RG.ArcadeReflectionCheck()
      local c = U.byKey["~Reflection"]
      T.ok(c, "the card exists at level 60")
      if c then
        T.eq(c.tier, 7, "it is a Mythic")
        T.eq(c.class, "WARRIOR", "it is your class")
        T.ok(a.cards["~Reflection"] and a.cards["~Reflection"][4] == 1, "earned as a Full art")
        local d = RG.Battle.derive(c)
        T.ok(d and d.type == "minion" and d.cost == 5 and d.atk == 3 and d.hp == 4, "5 mana 3/4")
        T.ok(d and d.kw and d.kw.taunt and d.text and d.text:find("Taunt") and d.text:find("Draw a card"), "Taunt, and its rules text")
        a.cards["~Reflection"][4] = 0
        RG.ArcadeReflectionCheck()
        T.eq(a.cards["~Reflection"][4], 0, "not earned twice")
      end
    end,
  },
}
