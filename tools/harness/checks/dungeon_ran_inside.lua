-- The Ordered Guide's dungeons, run (DungeonWeave.lua, DungeonDone.lua) and a stop outgrown (PlanView.lua RG.CatchUpAuto).
-- The user, 2026-12-22: an Undead Priest ran Blackfathom Deeps at 25, stopped at Twilight Lord Kelris with every quest
-- done, and the tracker still had Blackfathom Deeps coming up and its quests to collect; at 26 the guide still sent
-- the Priest across the Barrens (the stop planned for 20) for an elite's quest and a cloak. Their picks: a real run
-- inside with nothing of its quests left to do inside is a run; 4 levels or more past a stop, the guide catches up.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function coming(RG, name)
  for _, m in ipairs(RG.PlanMilestones() or {}) do if m.name == name then return m end end
end
-- the Barrens stop the plan comes to at 20, the character on it (as checks/planview.lua)
local function onBarrens(T)
  local RG = T.RG
  T.step(35)
  RG.SetRouteMode("guide", true)
  RG.ListState()
  local at
  for i = 1, #(RG.ZONE_LIST or {}) do
    if RG.ZONE_LIST[i] == "The Barrens" and (RG.ZONE_LIST.level[i] or 0) >= 18 then at = i break end
  end
  if not T.ok(at, "an Undead's list comes to the Barrens around 20") then return nil end
  RG.db.listAt, RG.db.listOff, RG.db.listHold = at, nil, nil
  RG.TryChanged()
  T.go({ 1413, 51.9, 30.3 })   -- (the Crossroads)
  RG.MarkObjectiveDirty(); RG.Objective(true); RG.RefreshTracker(); T.step(3)
  return at
end

return {
  {
    name = "weave-ran-inside",
    about = "a real run of Blackfathom Deeps at 25 with no kill of Aku'mai: with one of its quests still to do inside it's still the run to do; with none, it's run and no longer coming up; a short go after a wipe doesn't count",
    race = "Scourge", class = "PRIEST", level = 25,
    run = function(T)
      local RG = T.RG
      local name = "Blackfathom Deeps"
      T.step(35)
      RG.SetRouteMode("guide", true)
      RG.db.dungeonRan, RG.db.dungeonInside, RG.db.weaveRan, RG.db.runs = nil, nil, nil, {}
      RG.Touch(); T.step(1)
      T.ok(coming(RG, name), "never run: Blackfathom Deeps is on the plan")
      -- a short go (a wipe, back in for a minute)
      RG.db.runs = { { name = name, dur = 340, kills = 8, level = 25 } }
      RG.Touch()
      T.ok(coming(RG, name), "a five-minute go with 8 kills isn't a run")
      T.ok(not RG.DungeonStanding(name).ran, "nor run once on its Journey page")
      -- the run, its last boss not killed, a quest of it still to do inside (Blackfathom Villainy: Kelris's head)
      RG.db.runs = { { name = name, dur = 2385, kills = 132, level = 25 }, { name = name, dur = 340, kills = 8, level = 25 } }
      T.ok(RG.DungeonRanInside(name, 20), "a 40-minute run with 132 kills was a real run inside")
      T.ok(not RG.DungeonRan(name), "its last boss not killed: not the game's record")
      T.ok(RG.DungeonStanding(name).ran, "but run once on its Journey page: a real run inside by this character (the user, 2026-12-23)")
      local okA = T.Wd.accept(6561)
      T.step(1)
      if T.ok(okA, "Blackfathom Villainy in the log") then
        RG.Touch()
        local m = coming(RG, name)
        T.ok(m and not m.st.ran, "a quest of it still to do inside: not run yet")
        T.Wd.state.done[6561] = true
        T.Wd.abandon(6561)
        T.step(1)
      end
      RG.Touch()
      T.ok(not coming(RG, name), "nothing of it left to do inside: it isn't coming up")
      T.ok(RG.db.weaveRan and RG.db.weaveRan[name], "and it's remembered")
      RG.db.runs = {}
      RG.Touch()
      T.ok(not coming(RG, name), "after the run log has moved on, too")
      -- a run logged with its map (Group.lua, from now on): kept for good in dungeonInside
      RG.db.weaveRan, RG.db.dungeonInside = nil, { ["48"] = 25 }
      RG.Touch()
      T.ok(RG.DungeonRanInside(name, 20) and not coming(RG, name), "a run kept by the instance's map counts")
      T.ok(not RG.DungeonRanInside("Wailing Caverns", 0), "and isn't another dungeon's")
      T.ok(not RG.DungeonRanInside(name, 26), "nor one at a level higher than the run's")
    end,
  },
  {
    name = "final-boss-counts",
    about = "Aku'mai falling inside Blackfathom Deeps is its run (the page lists Gelihast last); Gelihast isn't",
    race = "Scourge", class = "PRIEST", level = 25,
    run = function(T)
      local RG = T.RG
      local G = T.W.G
      RG.db.dungeonRan = nil
      RG.Touch()
      local inst, info = G.IsInInstance, G.GetInstanceInfo
      G.IsInInstance = function() return true, "party" end
      G.GetInstanceInfo = function() return "Blackfathom Deeps", "party", 1, "Normal", 5, 0, false, 48, 5, nil end
      T.W.fire("ENCOUNTER_END", 2767, "Gelihast", 1, 5, 1)
      T.ok(not (RG.db.dungeonRan and RG.db.dungeonRan["Blackfathom Deeps"]), "Gelihast, a side boss: not the run")
      T.W.fire("ENCOUNTER_END", 2767, "Aku'mai", 1, 5, 1)
      T.ok(RG.db.dungeonRan and RG.db.dungeonRan["Blackfathom Deeps"], "Aku'mai: run")
      G.IsInInstance, G.GetInstanceInfo = inst, info
    end,
  },
  {
    name = "catchup-by-itself",
    about = "an Undead Priest at 26 on the Barrens stop planned for about 20, the offer closed: the guide catches up by itself after a level, says so with Undo, and after Undo doesn't again at that stop",
    race = "Scourge", class = "PRIEST", level = 26,
    run = function(T)
      local RG = T.RG
      local at = onBarrens(T)
      if not at then return end
      RG.db.caughtUp, RG.db.planUndo, RG.db.autoCatchUp = nil, nil, nil
      RG.CatchUpNo()   -- (the offer closed)
      local past = 26 - RG.ZONE_LIST.level[at]   -- (each planning of the lists comes to the stop at its own level)
      T.ok(past >= RG.TRY_DEFAULT.catchup, "far enough past the stop's level (" .. past .. ")")
      local sp = RG.CatchUpSplit()
      if not T.ok(sp and #sp.drop > 0, "the stop has quests a catch up leaves out (" .. (sp and #sp.drop or 0) .. ")") then return end
      T.W.fire("PLAYER_LEVEL_UP", 26); T.step(5)
      T.ok(RG.db.caughtUp and next(RG.db.caughtUp), past .. " levels past the stop: caught up by itself")
      T.eq(RG.db.planUndo and RG.db.planUndo.auto, past, "the levels past are kept for the banner")
      T.ok(T.trackerFind("^Caught up, " .. past .. " levels past: %d+ dropped$"), "the tracker says so")
      local F = T.G.WaypathTracker.planF
      T.ok(F and F.done.undo:IsVisible(), "with its Undo")
      F.done.undo:GetScript("OnClick")(F.done.undo, "LeftButton"); T.step(2)
      T.ok(not (RG.db.caughtUp and next(RG.db.caughtUp)), "Undo brings them back")
      RG.db.listAt = at; RG.TryChanged()
      T.W.fire("PLAYER_LEVEL_UP", 26); T.step(5)
      T.ok(not (RG.db.caughtUp and next(RG.db.caughtUp)), "and it isn't done again at that stop")
      -- 3 past: not by itself
      RG.db.autoCatchUp = nil
      RG.TRY.catchup = 7
      T.W.fire("PLAYER_LEVEL_UP", 26); T.step(5)
      T.ok(not (RG.db.caughtUp and next(RG.db.caughtUp)), "fewer levels past than the rule's: not by itself")
      RG.TRY.catchup = RG.TRY_DEFAULT.catchup
    end,
  },
  {
    name = "journey-ran-from-run-log",
    about = "Journey's 'Run it once' counts this character's real run inside (Excavation Site has no kill statistic), or a quest of it done inside, never another account's Legacy challenge; a wing isn't ticked by a run of the instance (the user, 2026-12-23)",
    race = "Scourge", class = "PRIEST", level = 30,
    run = function(T)
      local RG = T.RG
      RG.db.dungeonRan, RG.db.dungeonInside, RG.db.runs = nil, nil, {}
      RG.Touch()
      T.ok(not RG.DungeonStanding("Excavation Site").ran, "never inside: not run")
      RG.db.dungeonInside = { ["2998"] = 28 }
      RG.Touch()
      T.ok(RG.DungeonStanding("Excavation Site").ran, "a real run inside its map: run once")
      RG.db.dungeonInside = { ["189"] = 30 }
      RG.Touch()
      T.ok(not RG.DungeonStanding("Scarlet Monastery Graveyard").ran and not RG.DungeonStanding("Scarlet Monastery Cathedral").ran,
        "a run of Scarlet Monastery's map doesn't tick its wings")
      RG.db.dungeonInside = nil
      RG.Touch()
      -- a quest done outside it (Trouble at the Docks, in the cave before Wailing Caverns) isn't a run; one done inside is
      T.Wd.state.done[959] = true
      RG.PrepForget(); RG.Touch()
      T.ok(not RG.DungeonStanding("Wailing Caverns").ran, "Trouble at the Docks, done in the cave outside: not run")
      local inside
      for _, q in ipairs(RG.DUNGEON_QUESTS["Wailing Caverns"].quests or {}) do
        if q.id and q.id ~= 959 and RG.PrepNeedsInside(q.id) and not RG.DUNGEON_OUTSIDE[q.id] then inside = q.id break end
      end
      if T.ok(inside, "Wailing Caverns has a quest done inside") then
        T.Wd.state.done[inside] = true
        RG.PrepForget(); RG.Touch()
        T.ok(RG.DungeonStanding("Wailing Caverns").ran, "one of its quests done inside, handed in: run once")
        T.ok(not RG.DungeonRan("Wailing Caverns"), "(the Ordered Guide's own record is left as it was)")
      end
    end,
  },
}
