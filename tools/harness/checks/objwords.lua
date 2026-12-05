-- How an objective reads on the step card and the tracker (Guide.lua RG.ObjectiveLine): the database counts some
-- creatures as kills that the quest has you do something else to.
local CAMPING = 96626   -- Camping 101: Cooking (Elwynn Forest): talk to Tomas
return {
  {
    name = "obj-talk-to",
    about = "someone the quest has you talk to (QuestieDB's talk icon; the data's kind t) reads \"Talk to Tomas\", not \"Kill Tomas\": in the quest's requirements before you take it, and in your quest log once you have it; Ragged John and Lady Katrana Prestor of the Onyxia chain too",
    race = "Human", class = "WARRIOR", level = 6,
    run = function(T)
      local RG = T.RG
      local o = RG.QDATA[CAMPING] and RG.QDATA[CAMPING].o and RG.QDATA[CAMPING].o[1]
      T.ok(o and o[1] == "t" and o[2] == "Tomas", "Camping 101: Cooking's objective is someone to talk to, Tomas (" .. tostring(o and o[1]) .. ")")
      local said
      for _, r in ipairs(RG.QuestRequirements(CAMPING)) do if r.kind == "obj" then said = r.text end end
      T.eq(said, "Talk to Tomas", "before you take it, its requirements say so")
      for _, p in ipairs(RG.QDATA[CAMPING].ps or {}) do T.Wd.state.done[p] = true end
      local ok, why = T.accept(CAMPING)
      T.ok(ok, "taken from Sam Sarsaparilla (" .. tostring(why) .. ")")
      local l = RG.QuestObjectiveLines(CAMPING)[1]
      T.eq(l and l.text, "Talk to Tomas", "in your quest log")
      T.eq(l and l.okind, "t", "as someone to talk to")
      for _, q in ipairs({ { 4224, "Ragged John" }, { 4185, "Lady Katrana Prestor" } }) do
        local x = RG.QDATA[q[1]] and RG.QDATA[q[1]].o and RG.QDATA[q[1]].o[1]
        T.ok(x and x[1] == "t" and x[2] == q[2], "The True Masters: talk to " .. q[2])
      end
      T.eq((RG.ObjectiveLine("t", "Ragged John", 0, 1)), "Talk to Ragged John", "the words")
    end,
  },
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
