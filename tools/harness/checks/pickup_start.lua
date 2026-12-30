-- A quest that starts from a mob's drop or an object you click, not a giver: "Pick up Shadumbra's Head from Shadumbra"
-- read as a quest from an NPC, and the card said Shadumbra four times (the user's report, 2026-12-23). Now it's "Loot"
-- (kill the mob, loot what it drops) or "Click" (the object), and the card says the mob once in its line.
local SHADUMBRA, URSANGOUS, HUNT = 24, 23, 6383   -- Shadumbra's Head, Ursangous's Paw; both after The Ashenvale Hunt
local FETID = nil   -- found by name: Fetid Corruption, from a Corrupted Growth (Mount Hyjal)
local NEAR_SHADUMBRA = { 1440, 56.5, 55.0 }

local function tracker(T) return table.concat(T.tracker(), " | ") end
local function planned(RG, id)
  for _, st in ipairs((RG.GuidePlan() or {}).stops or {}) do
    for _, it in ipairs(st.items) do if it.id == id and it.act == "pickup" then return true end end
  end
  return false
end

return {
  {
    name = "starter-in-bags",
    about = "the Ordered Guide and Zone Quests list a looted item that starts a quest (Shadumbra's Head; a dungeon's, Unending Torment) under Start from your bags with a button, and the plan no longer goes to the mob; taken, or not open yet, it isn't listed",
    race = "Orc", class = "MAGE", level = 26,
    run = function(T)
      local RG = T.RG
      RG.db.routeGuide = true
      RG.SetZonePick("Ashenvale"); T.step(1)
      RG.SetRouteMode("zone", true); T.go(NEAR_SHADUMBRA); T.step(2)
      T.ok(not tracker(T):find("Start from your bags", 1, true), "nothing looted: no such section")
      T.give(16304); T.step(2)   -- (Shadumbra's Head)
      T.ok(not tracker(T):find("Start from your bags", 1, true), "The Ashenvale Hunt not done: it can't be started yet")
      T.Wd.state.done[HUNT] = true
      RG.ForgetQuestSpots(); RG.Touch(); RG.MarkObjectiveDirty(); RG.Objective(true); T.step(2)
      T.give(280438); T.step(2)   -- (Unending Torment's, from Ruins of Lordaeron)
      for _, mode in ipairs({ "zone", "guide" }) do
        RG.SetRouteMode(mode, true); T.step(2)
        RG.Objective(true); RG.RefreshTracker(); T.step(1)
        local all = tracker(T)
        T.ok(all:find("Start from your bags", 1, true), mode .. ": the section is there (" .. all .. ")")
        T.ok(all:find("Click Shadumbra's Head in your bags", 1, true), mode .. ": Shadumbra's Head, with the item to click")
        T.ok(all:find("Unending Torment", 1, true), mode .. ": a dungeon's quest too")
        T.eq(T.W.G.WaypathTracker.itemsShown, 2, mode .. ": a button each")
        T.ok(not planned(RG, SHADUMBRA), mode .. ": the plan doesn't go to Shadumbra")
      end
      RG.SetRouteMode("zone", true); T.step(2)
      T.ok(planned(RG, URSANGOUS), "Ursangous's Paw, not looted, is still a step")
      T.ok(T.Wd.accept(SHADUMBRA, true), "Shadumbra's Head started"); T.step(2)
      T.ok(not tracker(T):find("Click Shadumbra's Head in your bags", 1, true), "in your log: not listed any more")
    end,
  },
  {
    name = "pickup-start-words",
    about = "a quest from a mob's drop says Loot ... from the mob, one from an object says Click the object; a giver's still says Pick up",
    race = "Orc", class = "MAGE", level = 26,
    run = function(T)
      local RG = T.RG
      T.eq(RG.PickupText({ id = SHADUMBRA, title = "Shadumbra's Head", label = "Shadumbra" }), "Loot Shadumbra's Head from Shadumbra", "the step's words")
      T.eq(RG.PickupText({ id = URSANGOUS, title = "Ursangous's Paw" }), "Loot Ursangous's Paw from Ursangous", "with no mob given: the one that drops it")
      T.eq(RG.PickupLine(SHADUMBRA, "Shadumbra", "Shadumbra's Head"), "Kill Shadumbra and loot it: it starts the quest", "the card's line")
      T.eq(RG.PrepStepText({ act = "pickup", id = SHADUMBRA, title = "Shadumbra's Head", label = "Shadumbra" }), "Loot Shadumbra's Head from Shadumbra", "the Steps list's row")
      for id, d in pairs(RG.QDATA) do if d.n == "Fetid Corruption" and d.si and d.si[1] == "o" then FETID = id end end
      T.ok(FETID, "Fetid Corruption starts from an object")
      if FETID then
        T.eq(RG.PickupText({ id = FETID, title = "Fetid Corruption" }), "Click Corrupted Growth for Fetid Corruption", "an object: Click")
        T.eq(RG.PickupLine(FETID, nil, "Fetid Corruption"), "Click the Corrupted Growth: it starts the quest", "its card line")
      end
      T.eq(RG.PickupText({ id = HUNT, title = "The Ashenvale Hunt" }), nil, "a giver's quest: none (Pick up as before)")
    end,
  },
  {
    name = "pickup-start-card",
    about = "the card for Shadumbra's Head: LOOT, the line says to kill and loot Shadumbra, the zone line doesn't name him again and there's no 100% drop row",
    race = "Orc", class = "MAGE", level = 27,
    run = function(T)
      local RG = T.RG
      RG.db.routeGuide = true
      RG.SetZonePick("Ashenvale"); T.step(1)
      RG.SetRouteMode("zone", true); T.step(1)
      -- (the Hunt handed in; Ashenvale's other quests done, so the plan has only the two drops)
      T.Wd.state.done[HUNT] = true
      for id, q in pairs(RG.QDATA) do
        if id ~= SHADUMBRA and id ~= URSANGOUS and ((q.s and q.s[1] == 1440) or (q.e and q.e[1] == 1440)) then T.Wd.state.done[id] = true end
      end
      T.go(NEAR_SHADUMBRA)
      RG.ForgetQuestSpots(); RG.ForgetNextStep(); T.step(2)
      local obj = RG.Objective(true); T.step(1)
      T.eq(obj and obj.id, SHADUMBRA, "Shadumbra's Head is the current step (" .. tostring(obj and obj.qtitle) .. ": " .. tostring(obj and obj.qline) .. ")")
      if obj and obj.id == SHADUMBRA then
        T.eq(obj.qline, "Kill Shadumbra and loot it: it starts the quest", "the card's line")
        T.eq(obj.text, "Loot Shadumbra's Head from Shadumbra", "the step's text")
        T.ok(obj.nextText == nil or not tostring(obj.nextText):find("^Pick up Ursangous"), "Next isn't Pick up Ursangous's Paw (" .. tostring(obj.nextText) .. ")")
        local info = RG.StepCardInfo()
        T.eq(info and info.verb, "Loot", "the badge")
        T.eq(info and info.where, "Ashenvale", "the zone, not Shadumbra again")
        RG.RefreshStepView(); T.step(1)
        local f = T.W.G.WaypathStepView
        local all = {}
        for _, t in ipairs(f and T.W.visibleTexts(f) or {}) do all[#all + 1] = tostring(t) end
        all = table.concat(all, "\n")
        local _, times = all:gsub("Shadumbra's Head", "")
        T.eq(times, 1, "the quest's name once, in the title: " .. all:gsub("\n", " | "))
        T.ok(not all:find("Pick up", 1, true), "no Pick up on the card")
      end
    end,
  },
}
