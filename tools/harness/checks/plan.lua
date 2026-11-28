-- The plan (Guide.lua): the order of the stops the current step and Zone quests' list follow, and a stop you pick
-- yourself.
local SANCTUARY = { 1448, 51.1, 82.0 }   -- Felwood: Emerald Sanctuary

local function felwood(T)
  local RG = T.RG
  RG.SetRouteMode("log", true)   -- (only these two quests in the plan)
  T.Wd.state.done[5155] = nil
  local ok1, why1 = T.accept(5155)   -- Forces of Jaedenar: four kinds of Jaedenar mob, north-west; hand in at the Sanctuary
  local ok2, why2 = T.accept(6162)   -- A Husband's Last Battle: Overlord Ror's Claw, Deadwood Village just south; hand in at Bloodvenom Post
  T.ok(ok1 and ok2, "both Felwood quests accepted (" .. tostring(why1) .. ", " .. tostring(why2) .. ")")
  T.go(SANCTUARY)
end

return {
  {
    name = "zone-trip-for-objectives",
    about = "zone quests: a quest of the zone whose mobs are in another zone is a trip in the plan, after the zone's own stops (Wild Guardians: Felwood's, its owlbeasts in Winterspring)",
    race = "Orc", class = "WARRIOR", level = 53,
    run = function(T)
      local RG = T.RG
      felwood(T)
      local ok, why = T.accept(4521)   -- Wild Guardians: given in Felwood, its owlbeasts are in Winterspring
      T.ok(ok, "Wild Guardians accepted (" .. tostring(why) .. ")")
      RG.db.routeGuide = true; RG.db.zonePick = "Felwood"
      RG.SetRouteMode("zone", true); T.go(SANCTUARY); T.step(2)
      RG.Objective(true)
      local plan = RG.GuidePlan() or {}
      local at, firstOff
      for i, st in ipairs(plan.stops or {}) do
        if st.off and not firstOff then firstOff = i end
        for _, it in ipairs(st.items) do
          if it.id == 4521 and it.act == "doing" then at = at or { i = i, map = st.wp and st.wp[1], off = st.off } end
        end
      end
      T.ok(at and at.map == 1452, "the owlbeasts are a stop in Winterspring (" .. tostring(at and at.map) .. ")")
      T.ok(at and at.off and firstOff and at.i >= firstOff, "as a trip, after the zone's own stops (stop " .. tostring(at and at.i) .. ")")
    end,
  },
  {
    name = "zone-sawyers-legacy-waits",
    about = "zone quests: at the Old Wardrobe in Mount Hyjal without Grain of Memory done, the guide doesn't send you to pick up Sawyer's Legacy (it opens after Grain of Memory: requires.json)",
    race = "Orc", class = "WARRIOR", level = 57,
    run = function(T)
      local RG = T.RG
      RG.db.routeGuide = true; RG.db.zonePick = "Mount Hyjal"
      RG.SetRouteMode("zone", true); T.go({ 2482, 33.3, 41.5 }); T.step(2)
      local obj = RG.Objective(true)
      local plan = RG.GuidePlan() or {}
      local listed
      for _, st in ipairs(plan.stops or {}) do
        for _, it in ipairs(st.items) do if it.id == 97001 and it.act == "pickup" then listed = true end end
      end
      T.ok(not (obj and obj.id == 97001), "the card isn't Sawyer's Legacy (" .. tostring(obj and obj.text) .. ")")
      T.ok(not listed, "nor is picking it up anywhere in the plan")
      T.complete(97000); T.go({ 2482, 33.3, 41.5 }); T.step(2)
      RG.Objective(true)
      plan = RG.GuidePlan() or {}
      listed = false
      for _, st in ipairs(plan.stops or {}) do
        for _, it in ipairs(st.items) do if it.id == 97001 and it.act == "pickup" then listed = true end end
      end
      T.ok(listed, "with Grain of Memory done, it is")
    end,
  },
  {
    name = "zone-object-quest-beside-you",
    about = "zone quests: a quest that starts from an object that's always there (Fetid Corruption, a Corrupted Growth on a tree in Mount Hyjal, on no route step) is picked up when you're beside it",
    race = "Orc", class = "WARRIOR", level = 57,
    run = function(T)
      local RG = T.RG
      RG.db.routeGuide = true; RG.db.zonePick = "Mount Hyjal"
      RG.SetRouteMode("zone", true); T.go({ 2482, 48.6, 56.3 }); T.step(2)
      local obj = RG.Objective(true)
      local listed
      for _, st in ipairs((RG.GuidePlan() or {}).stops or {}) do
        for _, it in ipairs(st.items) do if it.id == 96296 and it.act == "pickup" then listed = true end end
      end
      T.ok(listed, "picking up Fetid Corruption is in the plan")
      T.ok(obj and obj.id == 96296, "and heads the card, right beside you (" .. tostring(obj and obj.text) .. ")")
      -- (and beside Questie, which shows available quests itself: Waypath's own list of them steps back, the plan doesn't)
      RG.QuestieDoes = function() return true end
      T.step(1)
      obj = RG.Objective(true)
      T.ok(obj and obj.id == 96296, "with Questie on too (" .. tostring(obj and obj.text) .. ")")
    end,
  },
  {
    name = "plan-shortest-trip",
    about = "the plan looks at the whole trip: the claw close by comes before a camp of four objectives far off when that's less walking in all",
    race = "Orc", class = "WARRIOR", level = 53,
    run = function(T)
      felwood(T)
      local obj = T.RG.Objective(true)
      T.ok(obj and obj.qtitle == "A Husband's Last Battle", "the current step is the claw (" .. tostring(obj and obj.qtitle) .. ")")
      local plan = T.RG.GuidePlan()
      local order = {}
      for _, s in ipairs(plan.stops or {}) do order[#order + 1] = T.RG.StopText(s, true) end
      T.ok(#order >= 4, "the plan: " .. table.concat(order, " > "))
    end,
  },
  {
    name = "plan-manual-pick",
    about = "a quest you click on the tracker is the current step for a while, whatever the plan says; Skip goes back to the plan",
    race = "Orc", class = "WARRIOR", level = 53,
    run = function(T)
      local RG = T.RG
      felwood(T)
      local first = RG.Objective(true)
      -- pick the stop the plan has last (not a chain's quest still to come: Collection of the Corrupt Water, picked up
      -- where Forces of Jaedenar is handed in, shares that stop's place, so a click there is the hand-in)
      local plan = RG.GuidePlan()
      local last
      for i = #plan.stops, 1, -1 do if not plan.stops[i].items[1].chain then last = plan.stops[i] break end end
      T.ok(last and first and last.key ~= first.stop.key, "the plan has another stop to pick")
      if not last then return end
      RG.ArrowTo(last.wp); T.step(1)
      local obj = RG.Objective(true)
      T.ok(obj and obj.manual and obj.stop and obj.stop.key == last.key, "the picked stop is the current step (" .. tostring(obj and obj.text) .. ")")
      T.step(30)
      obj = RG.Objective(true)
      T.ok(obj and obj.manual, "still, half a minute on, standing still")
      RG.StepViewSkip(); T.step(1)
      obj = RG.Objective(true)
      T.ok(obj and not obj.manual and obj.key == first.key, "Skip: back to the plan (" .. tostring(obj and obj.text) .. ")")
    end,
  },
  {
    name = "plan-manual-place",
    about = "clicking a place that isn't a stop (a town with nothing of yours to do) makes the current step \"Head to\" it; a town with a stop of yours picks that stop",
    race = "Orc", class = "WARRIOR", level = 53,
    run = function(T)
      local RG = T.RG
      felwood(T)
      RG.ArrowTo({ 1448, 62.5, 24.2, "Talonbranch Glade" }); T.step(1)
      local obj = RG.Objective(true)
      T.ok(obj and obj.kind == "pick" and obj.text == "Head to Talonbranch Glade", "the current step: " .. tostring(obj and obj.text))
      RG.ArrowTo({ 1448, 62.5, 24.2, "Talonbranch Glade" }); T.step(1)   -- clicked again: the arrow off
      obj = RG.Objective(true)
      T.ok(obj and obj.kind ~= "pick", "the arrow turned off: back to the plan (" .. tostring(obj and obj.text) .. ")")
      RG.ArrowTo({ 1448, 34.4, 53.0, "Bloodvenom Post" }); T.step(1)   -- where A Husband's Last Battle is handed in
      obj = RG.Objective(true)
      T.ok(obj and obj.manual and obj.qtitle == "A Husband's Last Battle", "Bloodvenom Post: the hand-in there (" .. tostring(obj and obj.text) .. ")")
    end,
  },
}
