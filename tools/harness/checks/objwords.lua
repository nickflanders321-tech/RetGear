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
  {
    name = "obj-described-kills",
    about = "a kill objective that is the game's own words for what you do (\"Ysida Freed\" in Dead Man's Plea, freeing Ysida Harmon) reads as it is, not \"Kill Ysida Freed\"; a creature whose name ends the same way is still killed",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      T.eq((RG.ObjectiveLine("k", "Ysida Freed", 0, 1, { "Ysida Harmon" })), "Ysida Freed", "Dead Man's Plea")
      T.eq((RG.ObjectiveLine("k", "Theldren's Team Defeated", 0, 1, { "Theldren" })), "Theldren's Team Defeated", "The Challenge")
      T.eq((RG.ObjectiveLine("k", "Swift Brown Steed", 0, 1, { "Swift Brown Steed" })), "Kill Swift Brown Steed", "a creature with -ed at the end of its name")
      local o = RG.QDATA[8945] and RG.QDATA[8945].o and RG.QDATA[8945].o[1]
      T.ok(o and o[2] == "Ysida Freed" and o[3] and o[3][1] == "Ysida Harmon", "the data's objective for Dead Man's Plea is Ysida Freed, counting Ysida Harmon")
    end,
  },
}
