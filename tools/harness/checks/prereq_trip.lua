-- What a quest of the zone waits on that starts in another zone and ends in this one (Guide.lua): a trip in the zone's
-- plan. The Hinterlands' Return to Fel'Zerul (1444) needs The Atal'ai Exile (1429), from Fel'zerul in Stonard (Swamp of
-- Sorrows) to the exile in the Hinterlands; with the Swamp passed by, the Hinterlands' step waited on it for good (the
-- route bot's clock, an Orc at 48).
local EXILE, RETURN = 1429, 1444

return {
  {
    name = "prereq-trip-atalai-exile",
    about = "Zone Quests in the Hinterlands, the Swamp of Sorrows passed by: The Atal'ai Exile is a trip to Stonard in the zone's plan",
    race = "Orc", class = "WARRIOR", level = 48,
    run = function(T)
      local RG, Wd = T.RG, T.Wd
      local d = T.quest(EXILE)
      T.ok(d and d.s and d.e, "The Atal'ai Exile has a giver and a hand-in")
      if not (d and d.s and d.e) then return end
      -- what it needs first: done
      local seen = {}
      local function done(id)
        if seen[id] then return end
        seen[id] = true
        local q = RG.QDATA[id]
        Wd.state.done[id] = true
        for _, p in ipairs(q and q.pg or {}) do done(p) end
        if q and q.ps and q.ps[1] then done(q.ps[1]) end
      end
      for _, p in ipairs(d.pg or {}) do done(p) end
      if d.ps and d.ps[1] then done(d.ps[1]) end
      RG.SetZonePick("The Hinterlands")
      T.go(T.quest(RETURN).s)
      local obj = RG.Objective(true)
      local plan = RG.GuidePlan()
      local trip
      for _, st in ipairs(plan and plan.stops or {}) do
        for _, it in ipairs(st.items or {}) do if it.id == EXILE and it.act == "pickup" then trip = st end end
      end
      T.ok(trip, "the plan has a stop to pick up The Atal'ai Exile (" .. tostring(obj and (obj.qtitle or obj.text)) .. ")")
      T.ok(trip and trip.wp and trip.wp[1] == d.s[1], "at Fel'zerul, out of the zone (a trip)")
    end,
  },
}
