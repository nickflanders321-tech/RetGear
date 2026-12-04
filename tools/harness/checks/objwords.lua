-- How an objective reads on the step card and the tracker (Guide.lua RG.ObjectiveLine): the database counts some
-- creatures as kills that the quest has you do something else to.
return {
  {
    name = "obj-lazy-peons-wake",
    about = "Lazy Peons: you wake the peons with the Foreman's Blackjack, you don't kill them (\"Wake 5 Lazy Peons\", not \"Kill\")",
    race = "Orc", class = "WARRIOR", level = 4,
    run = function(T)
      local RG = T.RG
      T.eq((RG.ObjectiveLine("k", "Lazy Peon", 1, 5)), "Wake 5 Lazy Peons", "the step card's line")
      T.eq((RG.ObjectiveLine("k", "Lazy Peon")), "Wake Lazy Peon", "a line with no count")
      T.eq((RG.ObjectiveLine("k", "Mottled Boar", 2, 10)), "Kill 10 Mottled Boars", "other creatures are still killed")
      local qd = RG.QDATA[5441]
      T.ok(qd and qd.o and qd.o[1] and qd.o[1][2] == "Lazy Peon", "Lazy Peons' objective is the Lazy Peon (the name the exception is keyed on)")
    end,
  },
}
