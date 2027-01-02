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
      T.ok(card:find("needs 20", 1, true) and not card:find("70", 1, true), "the Jewel needs lockpicking 20 (the user, in game)")
      -- (the user, 2026-12-31: the E.C.A.C. on Polly's model, as the Ghost Revealer is on Anthion Harmon's)
      local b = RG.TrackerCardButton()
      T.ok(b and b:IsShown() and b.id == ECAC, "the E.C.A.C.'s button is on the card")
      T.ok(T.W.G.WaypathStepView.pic:IsShown(), "and Polly's model stays")
      T.Inv.remove(ECAC, 1)
      l = look()
      T.ok(l and l.text:find("^Collect .*Southsea Treasure"), "the E.C.A.C. just used up: still Polly, not back to Ratchet")
      T.step(200)
      l = look()
      T.eq(l and l.text, "Get E.C.A.C.", "minutes later without the treasure: another one")
    end,
  },
  {
    name = "lockpicking-for-the-tower",
    about = "Mission: Possible But Not Probable ends at a locked chest (the user, 2027-01-02: have lockpicking 85): said on the ship, on Deep Cover's card before the way to the tower, and on the quest itself",
    race = "Orc", class = "ROGUE", level = 20,
    run = function(T)
      local RG = T.RG
      for _, id in ipairs({ 2381, 2458, 2478 }) do
        local n = RG.QuestNote(id)
        T.ok(n and n.n and n.n:find("85", 1, true), id .. ": its note says 85 (" .. tostring(n and n.n) .. ")")
      end
      T.ok(not RG.QDATA[2458].o, "Deep Cover still has no objectives")
      RG.db.routeGuide = true
      RG.SetZonePick("The Barrens"); T.step(1)
      RG.SetRouteMode("zone", true); T.step(1)
      for id in pairs(RG.QDATA) do if id ~= 2458 and id ~= 2478 and id ~= 2479 then T.Wd.state.done[id] = true end end   -- (nothing else to do)
      T.Wd.state.done[2460] = true
      local function card()
        RG.ForgetQuestSpots(); RG.ForgetNextStep(); T.step(2)
        RG.Objective(true); T.step(1); RG.RefreshStepView(); T.step(1)
        return table.concat(T.W.visibleTexts(T.W.G.WaypathStepView), " | ")
      end
      T.ok(T.accept(2458), "Deep Cover in the log")
      T.go({ 1413, 52.0, 30.0 })
      local c = card()
      T.ok(c:find("Deep Cover", 1, true) and c:find("lockpicking to 85", 1, true), "Deep Cover's card: " .. c)
      T.Wd.abandon(2458)
      T.Wd.state.done[2458] = true
      T.ok(T.accept(2478), "the tower quest in the log")
      c = card()
      T.ok(c:find("have 85", 1, true), "the tower quest's card: " .. c)
    end,
  },
  {
    name = "get-first-every-quest",
    about = "every quest of GetFirst.lua: each item it needs first is asked for in turn, by name and with a place to go, then what to make of them, then the objective itself",
    race = "Orc", class = "ROGUE", level = 60,
    run = function(T)
      local RG = T.RG
      local Inv, n = T.Inv, 0
      for id, g in pairs(RG.GET_FIRST) do
        local q = RG.QDATA[id]
        for _, e in ipairs(q and g.list or {}) do
          local d
          for _, o in ipairs(q.o or {}) do if o.first == e then d = d or o end end
          -- (a quest without objectives may have a note alone: Deep Cover)
          T.ok(d or (not q.o and #e.items == 0 and e.card), id .. " " .. q.n .. ": its objective " .. tostring(e.label or "") .. " is in the data")
          for _, it in ipairs(d and e.items or {}) do
            T.ok(#it[4] > 0, id .. " " .. q.n .. ": a place for " .. it[2])
            T.ok(it[2] ~= "?" and it[2] ~= "", id .. ": a name for item " .. it[1])
          end
          if d and #e.items > 0 then
            n = n + 1
            e.had = nil
            local game = { text = d[2], numFulfilled = 0, numRequired = 2 }
            local steps = {}
            for _ = 1, 12 do
              local m = RG.MadeObjective(d, game)
              if not (m and m.fetch) then break end
              steps[#steps + 1] = m.label
              if m.fetch.who then
                T.ok(m.label:find("^Get "), id .. ": " .. m.label)
                T.give(m.fetch[1])
              else
                T.eq(m.label, m.fetch[2], id .. ": the item by its name")
                T.give(m.fetch[1], m.need - m.have)
              end
            end
            T.eq(#steps, #e.items, id .. " " .. q.n .. ": a step for each item (" .. table.concat(steps, ", ") .. ")")
            local m = RG.MadeObjective(d, game)
            T.eq(m and m.label, e.make, id .. " " .. q.n .. ": then what to make, or the objective")
            for _, it in ipairs(e.items) do Inv.remove(it[1], RG.ItemCount(it[1])) end
            RG.db.getFirst = nil
          end
        end
      end
      T.ok(n >= 25, "quests looked at: " .. n)
    end,
  },
  {
    name = "get-first-rules",
    about = "GetFirst.lua's rules: samples gathered are tested until they run out; a later item of a chain means the earlier is done with; as many as are still wanted; the pieces made into something; items several objectives share are said once",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG, Inv = T.RG, T.Inv
      local function first(id, have, need, k)
        local d = RG.QDATA[id].o[k or 1]
        local m = RG.MadeObjective(d, { text = d[2], numFulfilled = have or 0, numRequired = need or 1 })
        return m and m.label, m and m.need
      end
      -- A Sample of Slime...: 20 to test for 5
      local l, n = first(4293, 0, 5)
      T.eq(l, "Felwood Slime Sample", "samples first"); T.eq(n, 20, "four for each")
      T.give(12230, 20)
      T.eq(first(4293, 0, 5), nil, "20: test them")
      Inv.remove(12230, 12); T.step(200)
      T.eq(first(4293, 2, 5), nil, "8 left, 2 good: go on testing")
      Inv.remove(12230, 8)
      l, n = first(4293, 3, 5)
      T.eq(l, "Felwood Slime Sample", "none left, 3 good: more"); T.eq(n, 8, "for the 2 still wanted")
      -- The Videre Elixir: the Bait is gone by the time you have the Evoroot
      T.eq(first(3909), "Get Bait", "the Bait first")
      T.give(11141); T.eq(first(3909), "Evoroot", "then the Evoroot")
      Inv.remove(11141, 1); T.give(11242); T.eq(first(3909), nil, "the Evoroot, no Bait: to Gregan")
      -- Dwarven Digging: picks for the tools still missing
      T.give(4702, 3); l, n = first(746, 2, 5)
      T.eq(l, "Break the Prospector's Picks at a forge", "2 tools and 3 picks: the forge")
      -- Grim Message: the skulls are on the pike
      T.eq(first(2932), "Witherbark Skull", "skulls")
      T.give(9319); T.eq(first(2932), nil, "the Laden Pike: place it")
      -- the Samophlange Manual: the cover got, the plan goes on to its pages by itself (0 of the one, then 0 of the other)
      for _, list in ipairs({ RG.QDATA[3924].ps or {}, RG.QDATA[3924].pg or {} }) do for _, p in ipairs(list) do T.Wd.state.done[p] = true end end
      T.accept(3924)
      T.ok(T.Wd.entry(3924), "the Samophlange Manual is in the log")
      T.go({ 1413, 60.0, 4.1 }); T.step(5)
      local function spot()
        for _, sp in ipairs(RG.QuestSpots()) do if sp.quest == "Samophlange Manual" then return sp.label end end
      end
      T.eq(spot(), "Samophlange Manual Cover", "the cover")
      T.give(11147); T.W.fire("BAG_UPDATE_DELAYED"); T.step(1)
      T.eq(spot(), "Samophlange Manual Page", "at once the pages")
      -- Broken Alliances: both bosses want the same three runestones
      for _, list in ipairs({ RG.QDATA[793].ps or {}, RG.QDATA[793].pg or {} }) do for _, p in ipairs(list) do T.Wd.state.done[p] = true end end
      local ok, why = T.accept(793)
      T.ok(T.Wd.entry(793), "Broken Alliances is in the log (" .. tostring(why) .. ")")
      if T.Wd.entry(793) then
        local lines = RG.QuestObjectiveLines(793)
        T.eq(lines[1] and lines[1].text, "Collect Amethyst Runestone", "the first runestone")
        T.ok(lines[2] and not lines[2].text:find("Runestone", 1, true), "said once: " .. tostring(lines[2] and lines[2].text))
      end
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
