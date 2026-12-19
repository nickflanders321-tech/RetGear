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
  {
    name = "skip-last-stop-moves-list-on",
    about = "the Ordered Guide on its planned order of zones: Skip on the zone's last stop (The Hidden Niche, handed in on Fenris Isle among mobs above you) moves on to the next zone; Unskip brings the stop and the zone back",
    race = "Scourge", class = "MAGE", level = 16,
    run = function(T)
      local RG = T.RG
      T.Wd.state.done[460] = true   -- (Resting in Pieces starts from an item: done is enough)
      T.go({ 1421, 67.9, 24.9 }); T.accept(461)   -- (from the Shallow Grave: ready to hand in at once)
      -- (everything else of Silverpine's done: the hand-in is all the zone has, as in the user's report, 2026-12-19)
      for id, d in pairs(RG.QDATA) do
        if id ~= 461 and ((d.s and d.s[1] == 1421) or (d.e and d.e[1] == 1421)) then T.Wd.state.done[id] = true end
        -- (and Tirisfal Glades, the list's next zone, all done too: Skip goes on past it to a zone with something to do)
        if (d.s and d.s[1] == 1420) or (d.e and d.e[1] == 1420) then T.Wd.state.done[id] = true end
      end
      T.Wd.state.done[1884] = true   -- (the Mage's class quest in Undercity: an errand on the way)
      RG.TRY.danger = nil   -- (its hand-in among mobs above you waits by itself: hand-in-waits-among-mobs-above-you)
      T.go({ 1421, 50, 40 })
      RG.SetRouteMode("guide", true); T.step(1)
      local at
      for i = 1, #RG.ZONE_LIST do if RG.ZONE_LIST[i] == "Silverpine Forest" then at = i break end end
      if not T.ok(at, "the Undead's list comes to Silverpine Forest") then return end
      RG.db.listAt = at; RG.Touch(); T.step(2)
      local o = RG.Objective(true)
      if not T.eq(o and o.key, "q:turnin:461:Dusty Shelf", "the card: hand in The Hidden Niche") then return end
      RG.StepViewSkip(); T.step(2)
      local a = RG.Objective(true)
      T.ok(RG.ListZone() ~= "Silverpine Forest" and RG.ListZone() ~= "Tirisfal Glades", "after Skip the guide is on the next zone with something to do (" .. tostring(RG.ListZone()) .. ")")
      T.ok(a and (a.stop or (a.kind and a.kind ~= "route")), "the card has a stop to go to (" .. tostring(a and a.kind) .. ")")
      T.ok(a and a.key ~= o.key, "and the card isn't the same stop (" .. tostring(a and (a.qtitle or a.text)) .. ")")
      T.ok(not (RG.db.stepsDone and next(RG.db.stepsDone)), "no route step was ticked for it")
      RG.RefreshStepView(); T.step(1)
      local f = T.W.G.WaypathStepView
      T.ok(f and f.unskip and f.unskip:IsShown(), "there's an Unskip button")
      if f and f.unskip and f.unskip:IsShown() then
        f.unskip:Click(); T.step(2)
        T.eq(RG.ListZone(), "Silverpine Forest", "Unskip: back on Silverpine Forest")
        local b = RG.Objective(true)
        T.eq(b and b.key, o.key, "and the hand-in is the card again")
      end
    end,
  },
  {
    name = "list-empty-zone-moves-on-standing-still",
    about = "the Ordered Guide's planned zone with nothing left for you (Tirisfal Glades, all done, at 16): standing still, the guide moves on to the next zone in a few seconds, not 'All done here' until a click",
    race = "Scourge", class = "MAGE", level = 16,
    run = function(T)
      local RG = T.RG
      for id, d in pairs(RG.QDATA) do
        if (d.s and d.s[1] == 1420) or (d.e and d.e[1] == 1420) then T.Wd.state.done[id] = true end
      end
      T.Wd.state.done[1884] = true   -- (the Mage's class quest in Undercity: an errand on the way)
      T.go({ 1420, 60, 50 })
      RG.SetRouteMode("guide", true); T.step(31)   -- (past the half minute after the loading screen, when the list never moves)
      local at
      for i = 1, #RG.ZONE_LIST do if RG.ZONE_LIST[i] == "Tirisfal Glades" and (RG.ZONE_LIST.level[i] or 0) >= 15 then at = i break end end
      if not T.ok(at, "the Undead's list comes back to Tirisfal Glades at 15") then return end
      RG.db.listAt = at; RG.Touch(); T.step(1)
      local o0 = RG.Objective(true)   -- (the card worked out once, empty; nothing after it but time)
      T.step(6)
      T.ok(RG.ListZone() ~= "Tirisfal Glades", "after a few seconds standing still the guide is on the next zone (" .. tostring(RG.ListZone()) .. ")")
    end,
  },
  {
    name = "hand-in-waits-among-mobs-above-you",
    about = "the Ordered Guide: a quest ready to hand in among mobs well above you (The Hidden Niche, at a Dusty Shelf in Fenris Keep beside Assault on Fenris Isle's elite at 24) waits, says when under Also in your log, and is handed in once you're the level",
    race = "Scourge", class = "MAGE", level = 16,
    run = function(T)
      local RG = T.RG
      T.Wd.state.done[460] = true
      T.go({ 1421, 67.9, 24.9 }); T.accept(461)
      T.go({ 1421, 50, 40 })
      RG.SetRouteMode("guide", true); T.step(1)
      for i = 1, #RG.ZONE_LIST do if RG.ZONE_LIST[i] == "Silverpine Forest" then RG.db.listAt = i break end end
      RG.Touch(); T.step(2)
      T.eq(RG.HandInWaits(461), 21, "at 16 The Hidden Niche waits until 21")
      local o = RG.Objective(true)
      T.ok(not (o and o.key == "q:turnin:461:Dusty Shelf"), "the card isn't its hand-in (" .. tostring(o and (o.qtitle or o.text)) .. ")")
      local plan = RG.GuidePlan()
      local planned = false
      for _, st in ipairs(plan and plan.stops or {}) do for _, it in ipairs(st.items) do if it.id == 461 then planned = true end end end
      T.ok(not planned, "nor any stop of the plan")
      local why
      for _, r in ipairs(RG.AlsoInLog("Silverpine Forest", plan and plan.stops, RG.MyQuests(), "guide")) do if r.q.id == 461 then why = r.why end end
      T.eq(why, "at 21", "Also in your log says when")
      T.eq(RG.HandInWaits(460), nil, "Resting in Pieces, handed in at the Shallow Grave outside the keep, doesn't wait")
      T.setLevel(21); RG.Touch(); T.step(2)
      T.eq(RG.HandInWaits(461), nil, "at 21 it doesn't wait")
    end,
  },
}
