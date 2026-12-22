-- One thing to click right beside you is done before walking off, like a pick-up or a hand-in there (Guide.lua grab):
-- the user's screenshot, 2026-12-22. Standing at Othmar's body in Undercity's Apothecarium with Unending Torment's
-- last part (grey at 28: the Hissing Serum, one click) and Elixir of Agony's third part (its Lesser Troll's Blood
-- Elixir from the auction house, a storyline just handed in to Faranell), the step was the auction house, 217 yards
-- off, and Othmar's Head came after the trip back.
return {
  {
    name = "grab-quick-objective-beside-you",
    about = "My Quest Log in Undercity: Unending Torment's Othmar's Head 2 yards off (grey) is the step, before the auction house for Elixir of Agony 217 yards off; then the auction house",
    race = "Undead", class = "MAGE", level = 28,
    run = function(T)
      local RG, Wd = T.RG, T.Wd
      T.step(6)
      RG.SetRouteMode("log", true)
      T.complete(509); T.complete(513)   -- (513 handed in to Faranell just now: Elixir of Agony is the storyline you're in)
      T.ok(T.accept(515), "Elixir of Agony (its third part) accepted")
      for _, id in ipairs({ 97288, 97289, 97290, 97291 }) do Wd.state.done[id] = true end
      T.ok(Wd.accept(97292, true), "Unending Torment (its last part) accepted")
      -- (the game's line for it: the serum, not the head)
      for _, e in ipairs(Wd.state.log) do if e.id == 97292 then for _, o in ipairs(e.objs) do o.label = "Hissing Serum administered" end end end
      if RG.ForgetQuestSpots then RG.ForgetQuestSpots() end
      T.go({ 1458, 45.8, 62.0 }); T.step(3); RG.Touch(); T.step(1)
      local o = RG.Objective()
      T.eq(o and o.qtitle, "Unending Torment", "the step is the one beside you")
      T.ok(o and o.text and o.text:find("Othmar's Head", 1, true), "Othmar's Head (" .. tostring(o and o.text) .. ")")
      -- the serum used: the auction house next (the hand-in to Faranell is on the way back)
      Wd.work(97292); T.step(3); RG.Touch(); T.step(1)
      local stops = (RG.GuidePlan() or {}).stops or {}
      local auction
      for i = 1, math.min(3, #stops) do
        for _, it in ipairs(stops[i].items) do if it.label and it.label:find("auction house", 1, true) then auction = true end end
      end
      T.ok(auction, "then the auction house is one of the next stops")
    end,
  },
}
