-- World event quests (Objectives.lua's ho) are only suggested while their event is on, and Skip on a stop you picked
-- yourself moves on even when that stop is also the plan's next one.
local DAWNSTRIDER = 8683   -- Dawnstrider the Elder: Lunar Festival, Burning Steppes

return {
  {
    name = "holiday-quest-only-in-season",
    about = "a Lunar Festival Elder isn't suggested outside the Lunar Festival, and is while it's on",
    race = "Orc", class = "WARRIOR", level = 57,
    run = function(T)
      local RG = T.RG
      local d = RG.QDATA[DAWNSTRIDER]
      T.eq(d and d.ho, "Lunar Festival", "the data marks Dawnstrider the Elder as a Lunar Festival quest")
      local active, cal = RG.ArcadeHolidayActive, RG.CalendarHas
      RG.ArcadeHolidayActive, RG.CalendarHas = function() return false end, function() return false end
      local why = RG.QuestBlocked(DAWNSTRIDER, d)
      T.ok(why and tostring(why):find("Lunar Festival", 1, true), "off season: blocked (" .. tostring(why) .. ")")
      RG.MarkQuestsDirty()
      local listed = false
      for _, e in ipairs(RG.AvailableQuests()) do if e.id == DAWNSTRIDER then listed = true end end
      T.ok(not listed, "off season: not among the quests you can pick up")
      RG.ArcadeHolidayActive = function(h) return h and h[1] == "Lunar Festival" end
      T.eq(RG.QuestBlocked(DAWNSTRIDER, d), nil, "during the Lunar Festival: not blocked")
      RG.MarkQuestsDirty()
      listed = false
      for _, e in ipairs(RG.AvailableQuests()) do if e.id == DAWNSTRIDER then listed = true end end
      T.ok(listed, "during the Lunar Festival: among the quests you can pick up")
      RG.ArcadeHolidayActive, RG.CalendarHas = active, cal
      RG.MarkQuestsDirty()
    end,
  },
  {
    name = "skip-picked-plan-stop",
    about = "zone quests: picking the plan's own next stop yourself and then pressing Skip moves on, not back to the same stop",
    race = "Human", class = "MAGE", level = 12,
    run = function(T)
      local RG = T.RG
      RG.db.routeGuide = true
      T.accept(102); T.go(T.Wd.objectiveSpot(102))   -- (Westfall: plenty of other stops to go to)
      RG.SetRouteMode("zone", true); T.step(6)
      local plan = RG.Objective(true)
      if not T.ok(plan and plan.stop and plan.wp, "the plan has a stop to go to") then return end
      -- (standing right by it, as at Elder Dawnstrider: a pickup beside you comes first, so clearing the pick alone
      -- brought the same stop straight back)
      T.go(plan.wp); plan = RG.Objective(true)
      RG.RefreshStepView(); T.step(1)
      local f0 = T.W.G.WaypathStepView
      T.ok(f0 and f0.unskip and not f0.unskip:IsShown(), "nothing skipped yet: no Unskip button")
      RG.Follow(plan.wp); local picked = RG.Objective(true)   -- (clicking it on the tracker)
      T.eq(picked and picked.key, plan.key, "picked yourself: still that stop")
      RG.StepViewSkip(); T.step(1)
      local after = RG.Objective(true)
      T.ok(after and not after.manual, "after Skip your pick is let go of (" .. tostring(after and after.why) .. ")")
      T.ok(not after or after.key ~= plan.key, "and not the same stop (was " .. tostring(plan.qtitle or plan.text) .. ", now " .. tostring(after and (after.qtitle or after.text)) .. ")")
      -- Unskip: there now, and it brings the stop back
      RG.RefreshStepView(); T.step(1)
      local f = T.W.G.WaypathStepView
      T.ok(f and f.unskip and f.unskip:IsShown(), "after Skip there's an Unskip button")
      if f and f.unskip and f.unskip:IsShown() then
        f.unskip:Click(); T.step(1); RG.RefreshStepView(); T.step(1)
        local back = RG.Objective(true)
        T.eq(back and back.key, plan.key, "Unskip brings the skipped stop back")
        T.ok(not f.unskip:IsShown(), "and the Unskip button goes away (nothing left to bring back)")
      end
    end,
  },
}
