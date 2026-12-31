-- An object used with an item you loot first, which the quest log doesn't count (an object objective's 10th value,
-- tools/objectives/gen.py, from QuestieDB's requiredSourceItems): Marla's Last Wish's only line is "Samuel's Remains
-- Buried: 0/1", but the remains come from Samuel Fipps first. The step sent you straight to the grave to "Use Samuel's
-- Remains Buried" (the user's report, 2026-12-16): now it's Samuel Fipps for the remains, then "Bury Samuel's Remains".
local MARLA, REMAINS = 6395, 16333
local DEATHKNELL = { 1420, 32.0, 64.5 }   -- Tirisfal Glades, between the grave (31.2, 65.1) and Samuel Fipps (36.7, 61.6)

return {
  {
    name = "fetch-item-samuels-remains",
    about = "an object used with an item looted first (Marla's Last Wish): Samuel Fipps for Samuel's Remains while they aren't in your bags, then Bury Samuel's Remains at the grave",
    race = "Undead", class = "MAGE", level = 3,
    run = function(T)
      local RG = T.RG
      local d = T.quest(MARLA)
      local o = d and d.o and d.o[1]
      T.ok(o and o[1] == "o" and o[10] and o[10][1] == REMAINS and o[10][3] and o[10][3][1] == "Samuel Fipps",
        "the data: the grave, with Samuel's Remains from Samuel Fipps first")
      RG.db.routeGuide = true
      RG.SetZonePick("Tirisfal Glades"); T.step(1)
      RG.SetRouteMode("zone", true); T.step(1)
      -- (The Damned opens it; Tirisfal's other quests done, so the plan has only this one)
      for id, q in pairs(RG.QDATA) do if id ~= MARLA and q.s and q.s[1] == 1420 then T.Wd.state.done[id] = true end end
      local ok, why = T.accept(MARLA)
      T.ok(T.Wd.entry(MARLA), "Marla's Last Wish is in the log (" .. tostring(why) .. ")")
      T.go(DEATHKNELL)
      RG.ForgetQuestSpots(); RG.ForgetNextStep(); T.step(2)
      -- no remains: Samuel Fipps
      local l = RG.QuestObjectiveLines(MARLA)[1]
      T.eq(l and l.text, "Collect Samuel's Remains", "the line is the remains to collect")
      local at
      for _, sp in ipairs(RG.QuestSpots()) do if sp.quest == "Marla's Last Wish" then at = sp end end
      T.ok(at and math.abs(at.wp[2] - 36.7) < 1 and math.abs(at.wp[3] - 61.6) < 1,
        "its spot is Samuel Fipps' (" .. tostring(at and at.wp[2]) .. ", " .. tostring(at and at.wp[3]) .. ")")
      local mob
      for _, t in ipairs(RG.QuestTargets()) do if t.name == "Samuel Fipps" then mob = t end end
      T.ok(mob and mob.drop == "Samuel's Remains", "Samuel Fipps is a target, for the remains")
      local obj = RG.Objective(true); T.step(1)
      T.eq(obj and obj.id, MARLA, "it's the current step (" .. tostring(obj and obj.qtitle) .. ": " .. tostring(obj and obj.qline) .. ")")
      if obj and obj.id == MARLA then
        T.eq(obj.qline, "Collect Samuel's Remains  0/1", "the card says to collect them")
        RG.RefreshStepView(); T.step(1)
        local f = T.W.G.WaypathStepView
        local all = {}
        for _, t in ipairs(f and T.W.visibleTexts(f) or {}) do all[#all + 1] = tostring(t) end
        all = table.concat(all, "\n")
        T.ok(all:find("Samuel Fipps", 1, true), "and who drops them: " .. all:gsub("\n", " | "))
        T.ok(not all:find("Remains Buried", 1, true), "not the quest log's words for the grave")
      end
      -- the remains looted: the grave
      T.give(REMAINS, 1); T.step(2)
      l = RG.QuestObjectiveLines(MARLA)[1]
      T.eq(l and l.text, "Bury Samuel's Remains", "then bury them")
      obj = RG.Objective(true); T.step(1)
      T.eq(obj and obj.qline, "Bury Samuel's Remains  0/1", "the card says so")
      at = nil
      for _, sp in ipairs(RG.QuestSpots()) do if sp.quest == "Marla's Last Wish" then at = sp end end
      T.ok(at and math.abs(at.wp[2] - 31.2) < 1 and math.abs(at.wp[3] - 65.1) < 1,
        "at the grave (" .. tostring(at and at.wp[2]) .. ", " .. tostring(at and at.wp[3]) .. ")")
      mob = nil
      for _, t in ipairs(RG.QuestTargets()) do if t.name == "Samuel Fipps" then mob = t end end
      T.ok(not mob, "Samuel Fipps is no longer a target")
    end,
  },
  {
    name = "get-first-plundering",
    about = "items somebody hands you before an item objective (Plundering the Plunderers, the user's report 2026-12-31): Wrenix's Gizmotronic Apparatus for the E.C.A.C. and Thieves' Tools, then Polly's ship",
    race = "Orc", class = "ROGUE", level = 20,
    run = function(T)
      local RG = T.RG
      local Q, ECAC, TOOLS = 2381, 7970, 5060
      RG.db.routeGuide = true
      RG.SetZonePick("The Barrens"); T.step(1)
      RG.SetRouteMode("zone", true); T.step(1)
      for id, q in pairs(RG.QDATA) do if id ~= Q and q.s and q.s[1] == 1413 then T.Wd.state.done[id] = true end end
      T.Wd.state.done[2382] = true
      local ok, why = T.accept(Q)
      T.ok(T.Wd.entry(Q), "in the log (" .. tostring(why) .. ")")
      T.go({ 1413, 63.6, 43.5 })
      local function look()
        RG.ForgetQuestSpots(); RG.ForgetNextStep(); T.step(2)
        local at
        for _, sp in ipairs(RG.QuestSpots()) do if sp.quest == "Plundering the Plunderers" then at = sp end end
        local obj = RG.Objective(true); T.step(1)
        RG.RefreshStepView(); T.step(1)
        return RG.QuestObjectiveLines(Q)[1], at, obj, table.concat(T.W.visibleTexts(T.W.G.WaypathStepView), " | ")
      end
      local l, at, obj, card = look()
      T.eq(l and l.text, "Get E.C.A.C. and Thieves' Tools", "neither in your bags")
      T.eq(l and l.prog, "0/2", "none of the two")
      T.ok(at and math.abs(at.wp[2] - 63.1) < 0.5 and math.abs(at.wp[3] - 36.3) < 0.5, "its spot is beside Wrenix")
      T.eq(obj and obj.qline, "Get E.C.A.C. and Thieves' Tools  0/2", "the current step")
      T.ok(card:find("Gizmotronic Apparatus", 1, true) and not card:find("Collect Southsea", 1, true), "the card: " .. card)
      T.give(TOOLS, 1)
      l = look()
      T.eq(l and l.text, "Get E.C.A.C.", "the tools in your bags: only the E.C.A.C.")
      T.give(ECAC, 1)
      l, at, obj, card = look()
      T.ok(l and l.text:find("^Collect .*Southsea Treasure"), "both: the treasure (" .. tostring(l and l.text) .. ")")   -- (the simulated log may ask for more than one)
      T.ok(at and math.abs(at.wp[2] - 64.8) < 0.5 and math.abs(at.wp[3] - 45.5) < 0.5, "on the ship")
      T.ok(card:find("Polly", 1, true), "from Polly: " .. card)
    end,
  },
  {
    name = "object-deeds",
    about = "an object's words as what you do: the deed done said as the thing to do, words that already say it kept, an object's name gets Use",
    race = "Orc", class = "MAGE", level = 1,
    run = function(T)
      local RG = T.RG
      T.eq(RG.ObjectiveLine("o", "Samuel's Remains Buried"), "Bury Samuel's Remains", "Buried")
      T.eq(RG.ObjectiveLine("o", "Egg of Onyxia destroyed"), "Destroy Egg of Onyxia", "destroyed")
      T.eq(RG.ObjectiveLine("o", "Eastern Tower Ablaze"), "Set Eastern Tower ablaze", "Ablaze")
      T.eq(RG.ObjectiveLine("o", "Open Sharpbeak's Cage"), "Open Sharpbeak's Cage", "already says what to do")
      T.eq(RG.ObjectiveLine("o", "Visit Blue Raptor Nest"), "Visit Blue Raptor Nest", "Visit")
      T.eq(RG.ObjectiveLine("o", "Mound of Dirt"), "Use Mound of Dirt", "an object's name")
      local text, prog = RG.ObjectiveLine("o", "Ju-Ju Heaps Destroyed", 2, 5)
      T.eq(text, "Destroy Ju-Ju Heaps", "with a count")
      T.eq(prog, "2/5", "and its progress")
    end,
  },
}
