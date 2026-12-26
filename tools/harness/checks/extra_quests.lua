-- RG.TRY.extra: a quest you took that the Ordered Guide leaves out is done only where its steps are on the way to the
-- plan's stops (marked "extra"); one with a step away from them is "not worth it" under Also in your log; one ready to
-- hand in is handed in. The quest taken: Root Samples (866), in The Barrens, which the Orc's planned order leaves out
-- and no quest of its plan follows on from. (Fungal Spores, taken off the plan, still counted as the plan's: a quest
-- of it follows on from it.)
local ID = 866

local function setup(T)
  local RG = T.RG
  T.accept(ID)
  RG.SetRouteMode("guide", true); T.step(1)
  local at
  for i = 1, #RG.ZONE_LIST do if RG.ZONE_LIST[i] == "The Barrens" then at = i break end end
  if not T.ok(at, "the Orc's list has The Barrens") then return false end
  RG.db.listAt = at
  RG.Touch(); T.step(2)
  T.eq(RG.ListZone(), "The Barrens", "the guide is on The Barrens")
  T.ok(RG.QuestOffPlan(ID), "Root Samples is off the plan")
  return true
end
local function planned(RG)
  RG.Objective(true)
  local plan = RG.GuidePlan()
  local items = {}
  for _, st in ipairs(plan and plan.stops or {}) do for _, it in ipairs(st.items) do if it.id == ID then items[#items + 1] = it end end end
  return items, plan
end
local function why(RG, plan)
  for _, r in ipairs(RG.AlsoInLog("The Barrens", plan and plan.stops, RG.MyQuests(), "guide")) do if r.q.id == ID then return r.why end end
end

return {
  {
    name = "extra-away-is-not-worth-it",
    about = "the Ordered Guide: a quest you took that its plan leaves out (Root Samples), its roots nowhere near the plan's stops, isn't planned and is 'not worth it' under Also in your log",
    race = "Orc", class = "MAGE", level = 14,
    run = function(T)
      local RG = T.RG
      RG.TRY.extra = 1   -- (no step of it is within a yard of the plan's stops)
      if not setup(T) then return end
      local items, plan = planned(RG)
      T.eq(#items, 0, "no stop of the plan has it")
      T.eq(why(RG, plan), "not worth it", "Also in your log says it's not worth it")
    end,
  },
  {
    name = "extra-on-the-way-is-planned-and-marked",
    about = "the Ordered Guide: a quest you took that its plan leaves out, on the way to the plan's stops, is planned and each of its steps is marked extra; with the rule off it's planned unmarked",
    race = "Orc", class = "MAGE", level = 14,
    run = function(T)
      local RG = T.RG
      RG.TRY.extra = 100000   -- (everything is on the way)
      if not setup(T) then return end
      local items, plan = planned(RG)
      T.ok(#items > 0, "the plan has it")
      local all = #items > 0
      for _, it in ipairs(items) do if not it.extra then all = false end end
      T.ok(all, "every step of it is marked extra")
      T.eq(why(RG, plan), nil, "not under Also in your log")
      RG.TRY.extra = false; RG.Touch(); T.step(2)
      items = planned(RG)
      T.ok(#items > 0, "the rule off: the plan has it")
      local any = false
      for _, it in ipairs(items) do if it.extra then any = true end end
      T.ok(not any, "and nothing marks it")
    end,
  },
  {
    name = "extra-chosen-is-planned",
    about = "a quest under Also in your log, clicked (RG.ChooseQuest): the plan takes it in whatever the rules say, it's the card (its name and objective, not a bare \"Head to\"), and it stays planned after the pick until it leaves the log; Leave it out again puts it back (Humbert's Sword at 33: the user, 2026-12-22)",
    race = "Orc", class = "MAGE", level = 14,
    run = function(T)
      local RG = T.RG
      RG.TRY.extra = 1
      if not setup(T) then return end
      local items, plan = planned(RG)
      T.eq(#items, 0, "left out at first")
      RG.ChooseQuest(ID); T.step(1)
      items, plan = planned(RG)
      T.ok(#items > 0, "chosen, the plan has it")
      T.eq(why(RG, plan), nil, "and it's no longer under Also in your log")
      -- (out of Ratchet, halfway to it: a pickup or hand-in beside you comes before any pick, and is over in a moment)
      local st
      for _, s in ipairs(plan.stops) do for _, it in ipairs(s.items) do if it.id == ID then st = st or s end end end
      local me = RG.QDATA[ID].s   -- (T.accept left you at its giver)
      T.ok(st and st.wp and me and me[1] == st.wp[1], "its stop and its giver are on one map")
      if st and st.wp and me and me[1] == st.wp[1] then T.go({ st.wp[1], (me[2] + st.wp[2]) / 2, (me[3] + st.wp[3]) / 2 }) end
      RG.ChooseQuest(ID); T.step(1)
      local obj = RG.Objective(true)
      T.eq(obj and obj.id, ID, "the card is it (" .. tostring(obj and obj.text) .. ")")
      T.ok(obj and obj.kind ~= "pick" and obj.stop, "a stop of the plan, not a bare Head to")
      RG.PickManually(nil); T.step(1)
      items = planned(RG)
      T.ok(#items > 0, "with the pick over, still planned")
      RG.UnchooseQuest(ID); T.step(1)
      items, plan = planned(RG)
      T.eq(#items, 0, "Leave it out again: not planned")
      T.eq(why(RG, plan), "not worth it", "and back under Also in your log")
    end,
  },
  {
    name = "extra-ready-is-handed-in",
    about = "the Ordered Guide: a quest you took that its plan leaves out, ready to hand in, is handed in wherever its hand-in is in the zone (marked extra)",
    race = "Orc", class = "MAGE", level = 14,
    run = function(T)
      local RG = T.RG
      RG.TRY.extra = 1
      if not setup(T) then return end
      T.work(ID); RG.Touch(); T.step(2)
      local items = planned(RG)
      local hand
      for _, it in ipairs(items) do if it.act == "turnin" then hand = it end end
      T.ok(hand, "the plan hands it in")
      T.ok(hand and hand.extra, "marked extra")
    end,
  },
  {
    name = "extra-chosen-beats-the-lists-level",
    about = "a quest the planned order works on at a later level (Bloody Bone Necklaces, 'at 34' on the Undead's list at 32), clicked under Also in your log: the plan takes it in and the card is its objective, not a bare Go (the user, 2026-12-26)",
    race = "Scourge", class = "MAGE", level = 32,
    run = function(T)
      local RG = T.RG
      local Q = 596
      T.accept(Q)
      RG.SetRouteMode("guide", true); T.step(1)
      local at
      for i = 1, #RG.ZONE_LIST do if RG.ZONE_LIST[i] == "Stranglethorn Vale" then at = i break end end
      if not T.ok(at, "the Undead's list has Stranglethorn Vale") then return end
      RG.db.listAt = at
      RG.Touch(); T.step(2)
      if not T.ok(RG.ListLater(Q), "the list does it at a later level") then return end
      local function has()
        RG.Objective(true)
        local plan = RG.GuidePlan()
        for _, st in ipairs(plan and plan.stops or {}) do for _, it in ipairs(st.items) do if it.id == Q then return true end end end
        return false
      end
      T.ok(not has(), "left out at first")
      RG.ChooseQuest(Q); T.step(1)
      T.ok(has(), "chosen, the plan has it")
      -- (out of Grom'gol, halfway to it: a pickup beside you comes before any pick)
      local st
      for _, s in ipairs(RG.GuidePlan().stops) do for _, it in ipairs(s.items) do if it.id == Q then st = st or s end end end
      local me = RG.QDATA[Q].s
      if st and st.wp and me and me[1] == st.wp[1] then T.go({ st.wp[1], (me[2] + st.wp[2]) / 2, (me[3] + st.wp[3]) / 2 }) end
      RG.ChooseQuest(Q); T.step(1)
      local obj = RG.Objective(true)
      T.eq(obj and obj.id, Q, "the card is it (" .. tostring(obj and obj.text) .. ")")
      T.ok(obj and obj.kind ~= "pick" and obj.stop, "a stop of the plan, not a bare Go")
    end,
  },
}
