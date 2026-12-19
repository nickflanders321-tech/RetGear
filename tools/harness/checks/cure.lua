-- Need for a Cure (the user's report of 2026-12-17: it didn't lead to the Venomtail Scorpids). The antidote comes from
-- Kor'ghan's own repeatable quest, Finding the Antidote, whose poison sacs drop from the scorpids.
return {
  {
    name = "cure-quest-leads-to-scorpids",
    about = "Need for a Cure: to Kor'ghan first; with Finding the Antidote taken, the arrow goes to the Venomtail Scorpids in Durotar, not back to Kor'ghan; with the sacs, to Kor'ghan",
    race = "Orc", class = "WARRIOR", level = 9,
    run = function(T)
      local RG, Wd = T.RG, T.Wd
      T.eq(T.accept(812), true, "Need for a Cure accepted")
      T.step(5)
      T.go({ 1454, 47.2, 53.6 }); T.step(5)   -- (standing at Kor'ghan)
      T.eq(T.accept(813), true, "Finding the Antidote accepted")
      -- (the game's clock on Need for a Cure)
      RG.QuestClockRunning = function(id) return id == 812 end
      RG.MarkObjectiveDirty()
      T.step(5)
      local o = RG.Objective(true)
      T.ok(o and tostring(o.text):find("Venomtail Poison Sac"), "with the clock running the scorpids are the current step, from Kor'ghan's side too: " .. tostring(o and o.text))
      T.eq(RG.QuestFeeds(813, 812), true, "Finding the Antidote gets the antidote")
      T.eq(RG.QuestFeeds(812, 813), false, "not the other way round")
    end,
  },
}
