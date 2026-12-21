-- Quests you abandon (Guide.lua records them in RG.db.abandoned; Profile.lua RG.QuestAbandoned): the Ordered Guide
-- doesn't offer one dropped green or grey again until you take it again yourself, and one dropped as too hard (yellow
-- or above) comes back at your next level; Zone Quests still offers both. A quest handed in, or one that had failed (an
-- escort dropped to take it again), isn't recorded. The user, 2026-12-20: abandoning green Barrens quests at 22 made
-- the guide send the Priest back to the Barrens to pick them up again.
local RUDE, MINDLESS, DAMNED = 363, 364, 376   -- (Deathknell: Rude Awakening; The Mindless Ones, level 2; The Damned)

-- is the quest a pick-up of the plan the card comes from?
local function offered(RG, id)
  RG.MarkObjectiveDirty(); RG.Objective(true)
  for _, st in ipairs((RG.GuidePlan() or {}).stops or {}) do
    for _, it in ipairs(st.items or {}) do if it.id == id and it.act == "pickup" then return true end end
  end
  return false
end

return {
  {
    name = "abandon-not-offered",
    about = "a quest you abandon green isn't a pick-up of the Ordered Guide again, one you abandon as too hard comes back at the next level, Zone Quests still has both; taking it again forgets it, and a quest handed in or one that had failed isn't recorded",
    race = "Scourge", class = "MAGE", level = 1,
    run = function(T)
      local RG, G = T.RG, T.W.G
      T.step(35)
      RG.SetRouteMode("guide", true)
      T.complete(RUDE)
      T.step(2)
      -- dropped as too hard: The Mindless Ones (2) at level 1 is yellow
      if not T.ok(offered(RG, MINDLESS), "the Ordered Guide has The Mindless Ones to pick up") then return end
      T.accept(MINDLESS)
      T.Wd.abandon(MINDLESS)
      T.step(0.5)
      T.eq(RG.db.abandoned and RG.db.abandoned[MINDLESS], nil, "not recorded at once (a hand-in can follow)")
      T.step(2)
      T.eq(RG.db.abandoned and RG.db.abandoned[MINDLESS], 1, "abandoned: recorded with the level then")
      T.ok(not offered(RG, MINDLESS), "dropped as too hard: the Ordered Guide doesn't offer it now")
      local why, never = RG.QuestHeld(MINDLESS, RG.QDATA[MINDLESS])
      T.ok(not never and tostring(why):find("again at level 2", 1, true), "it says when it's back (" .. tostring(why) .. ")")
      RG.SetRouteMode("zone", true); T.step(1)
      T.ok(offered(RG, MINDLESS), "Zone Quests still has it")
      RG.SetRouteMode("guide", true); T.step(1)
      T.setLevel(2); T.step(1)
      T.ok(offered(RG, MINDLESS), "a level on, the Ordered Guide offers it again")
      -- taken again yourself: forgotten. Dropped at 5, where it's green: not again
      T.accept(MINDLESS)
      T.eq(RG.db.abandoned, nil, "taken again: the record is gone")
      T.setLevel(5)
      T.Wd.abandon(MINDLESS)
      T.step(3)
      T.eq(RG.db.abandoned and RG.db.abandoned[MINDLESS], 5, "abandoned again, at 5")
      why, never = RG.QuestHeld(MINDLESS, RG.QDATA[MINDLESS])
      T.ok(never and tostring(why):find("take it again yourself", 1, true), "dropped green: left out for good (" .. tostring(why) .. ")")
      T.setLevel(8); T.step(1)
      T.ok(not offered(RG, MINDLESS), "not offered three levels later either")
      -- handed in: not recorded
      T.accept(MINDLESS)
      T.eq(RG.db.abandoned, nil, "taken again: the record is gone")
      T.work(MINDLESS); T.handIn(MINDLESS); T.step(3)
      T.eq(RG.db.abandoned, nil, "handed in: not recorded as abandoned")
      -- a quest that had failed, dropped to take it again: not recorded
      if not T.ok(T.accept(DAMNED), "The Damned taken") then return end
      local was = rawget(G.C_QuestLog, "IsFailed")
      rawset(G.C_QuestLog, "IsFailed", function(id) return id == DAMNED end)
      RG.ForgetMyQuests()
      local seen
      for _, q in ipairs(RG.MyQuests()) do if q.id == DAMNED then seen = q.failed end end
      T.ok(seen, "the quest log says it failed")
      T.Wd.abandon(DAMNED)
      rawset(G.C_QuestLog, "IsFailed", was)
      T.step(3)
      T.eq(RG.db.abandoned and RG.db.abandoned[DAMNED], nil, "a failed quest dropped isn't recorded as abandoned")
      local rwhy = RG.QuestHeld(DAMNED, RG.QDATA[DAMNED])
      T.ok(not tostring(rwhy):find("abandoned", 1, true), "and the guide doesn't hold it as abandoned (" .. tostring(rwhy) .. ")")
    end,
  },
  {
    name = "abandon-kept",
    about = "a quest you abandoned stays left out of the Ordered Guide after a /reload",
    race = "Scourge", class = "MAGE", level = 1,
    run = function(T)
      local RG = T.RG
      T.step(35)
      RG.SetRouteMode("guide", true)
      T.complete(RUDE)
      T.accept(MINDLESS)
      T.Wd.abandon(MINDLESS)
      T.step(3)
      T.eq(RG.db.abandoned and RG.db.abandoned[MINDLESS], 1, "recorded")
    end,
    reload = function(T)
      local RG = T.RG
      T.step(35)
      T.eq(RG.db.abandoned and RG.db.abandoned[MINDLESS], 1, "still recorded after the reload")
      T.ok(not offered(RG, MINDLESS), "and still not offered")
    end,
  },
  {
    name = "abandon-from-playlog",
    about = "quests abandoned before the guide kept them are read once from the character's play log: one dropped and not taken again is abandoned, with the level then; one taken again after isn't",
    race = "Scourge", class = "MAGE", level = 1,
    run = function(T)
      local RG = T.RG
      T.step(35)
      local W = T.db()
      W.learn = W.learn or {}
      W.learn.runs = W.learn.runs or {}
      local b = RG.LearnB36
      W.learn.runs.abtest01 = { ev = { "A," .. b(MINDLESS) .. ",0,1,0,,,,g", "X," .. b(MINDLESS) .. ",5,4,0,,,,g",
        "X," .. b(DAMNED) .. ",5,4,0,,,,g", "A," .. b(DAMNED) .. ",5,4,0,,,,g", "V,1.0.0,0,4,0,,,,g" } }
      RG.db.learnRun = "abtest01"
      RG.db.abandonRead, RG.db.abandoned = nil, nil
    end,
    reload = function(T)
      local RG = T.RG
      T.step(35)
      T.eq(RG.db.abandoned and RG.db.abandoned[MINDLESS], 4, "dropped and not taken again: abandoned at 4")
      T.eq(RG.db.abandoned and RG.db.abandoned[DAMNED], nil, "taken again after: not")
      T.eq(RG.db.abandonRead, true, "read once")
    end,
  },
}
