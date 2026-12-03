-- /wp try (Guide.lua): a route idea, still being measured with the bot, switched on for one character to see it in the
-- game. With "wide" the Ordered Guide plans its whole zone at once, as Zone Quests does, and the tracker lists the
-- plan's stops; switched off again, the guide is as released. Nothing is on unless the character asked.
local function quests(plan)
  local ids, n = {}, 0
  for _, st in ipairs(plan and plan.stops or {}) do
    for _, it in ipairs(st.items) do if it.id and not ids[it.id] then ids[it.id] = true; n = n + 1 end end
  end
  return n
end
-- a quest of the guide's own zone steps whose level is in a range (the rules hold back only those), and its level
local function stepQuest(RG, lo, hi)
  local best
  for _, steps in pairs(RG.STEP_QUESTS or {}) do
    for _, ids in pairs(steps) do
      for _, q in ipairs(ids) do
        local l = RG.QDATA[q] and RG.QDATA[q].l
        if l and l >= lo and l <= hi and (not best or q < best) then best = q end
      end
    end
  end
  return best, best and RG.QDATA[best].l
end
-- a dungeon's quest that isn't one of the guide's steps
local function dungeonQuest(RG)
  local inStep = {}
  for _, steps in pairs(RG.STEP_QUESTS or {}) do for _, ids in pairs(steps) do for _, q in ipairs(ids) do inStep[q] = true end end end
  local best
  for _, list in pairs(RG.DUNGEON_QUESTS or {}) do
    for _, q in ipairs(list.quests or {}) do if q.id and not inStep[q.id] and (not best or q.id < best) then best = q.id end end
  end
  return best
end

return {
  {
    name = "try-is-off-until-asked",
    about = "no route idea is on for a character who never asked for one",
    race = "Orc", class = "MAGE", level = 12,
    run = function(T)
      local RG = T.RG
      for k, v in pairs(RG.TRY) do T.ok(not v, "RG.TRY." .. tostring(k) .. " is off") end
      T.ok(not RG.GuideWide(), "the Ordered Guide isn't planning whole zones")
      T.eq(RG.db.try, nil, "and nothing is saved")
    end,
  },
  {
    name = "try-wide-plans-the-zone",
    about = "/wp try wide: the Ordered Guide's plan takes in its whole zone and the tracker lists its stops; /wp try off puts both back",
    race = "Orc", class = "MAGE", level = 12,
    run = function(T)
      local RG = T.RG
      RG.SetRouteMode("guide", true); T.step(2)
      local r = RG.CurrentRouteEntry()
      T.ok(r, "the guide has a zone for a level 12 Orc (" .. tostring(r and r.zone) .. ")")
      local before = quests(RG.GuidePlan())
      T.ok(not T.trackerFind("^Steps · "), "as released, the tracker lists the route's steps")
      T.slash("/wp try wide"); T.step(2)
      T.ok(RG.GuideWide(), "/wp try wide switches it on")
      T.eq(RG.db.try and RG.db.try.wide, true, "and saves it for this character")
      local after = quests(RG.GuidePlan())
      T.ok(after > before, "the plan takes in more of the zone's quests than one step's (" .. before .. " before, " .. after .. " now)")
      T.ok(T.trackerFind("^Steps · "), "and the tracker lists the plan's stops")
      T.slash("/wp try off"); T.step(2)
      T.ok(not RG.GuideWide(), "/wp try off switches it off")
      T.eq(RG.db.try and RG.db.try.wide, nil, "and forgets it")
      T.eq(quests(RG.GuidePlan()), before, "the plan is the step's again")
      T.ok(not T.trackerFind("^Steps · "), "and the tracker lists the route's steps again")
    end,
  },
  {
    name = "try-number-switches",
    about = "/wp try gate 3: a quest more than 3 levels above you waits; a word that isn't a number switches it off",
    race = "Orc", class = "MAGE", level = 12,
    run = function(T)
      local RG = T.RG
      RG.SetRouteMode("guide", true)
      local far, farL = stepQuest(RG, 18, 30)
      local close = stepQuest(RG, 12, 15)
      T.ok(far and close, "the route has a quest well above a level 12 (" .. tostring(far) .. ", level " .. tostring(farL) .. ") and one near (" .. tostring(close) .. ")")
      if not (far and close) then return end
      T.eq(RG.QuestForLater(far), nil, "as released, it doesn't wait")
      T.slash("/wp try gate 3")
      T.eq(RG.TRY.gate, 3, "/wp try gate 3")
      T.eq(RG.QuestForLater(far), farL - 3, "now it waits until you're 3 levels under its own")
      T.eq(RG.QuestForLater(close), nil, "one within 3 levels of you doesn't")
      -- the Ordered Guide's alone: Zone Quests and your quest log go for everything
      RG.SetRouteMode("zone", true)
      T.eq(RG.QuestForLater(far), nil, "in Zone Quests nothing waits")
      RG.SetRouteMode("log", true)
      T.eq(RG.QuestForLater(far), nil, "nor in My Quest Log")
      RG.SetRouteMode("guide", true)
      T.eq(RG.QuestForLater(far), farL - 3, "back in the Ordered Guide it waits again")
      -- and only the guide's own steps
      local dq = dungeonQuest(RG)
      T.ok(dq, "there's a dungeon quest that isn't a step of the guide (" .. tostring(dq) .. ")")
      if dq then T.eq(RG.QuestForLater(dq, 60), nil, "it never waits: a dungeon's list isn't the guide's to hold back") end
      T.slash("/wp try gate off")
      T.eq(RG.TRY.gate, nil, "/wp try gate off")
      T.eq(RG.QuestForLater(far), nil, "and nothing waits")
    end,
  },
  {
    name = "try-fast-set",
    about = "/wp try fast: the quickest set the bot measured, in one go; /wp try off undoes all of it",
    race = "Human", class = "MAGE", level = 30,
    run = function(T)
      local RG = T.RG
      RG.SetRouteMode("guide", true)
      T.slash("/wp try rare 5")   -- (one that isn't in the set: it goes)
      T.slash("/wp try fast"); T.step(2)
      T.ok(RG.GuideWide(), "whole zones")
      T.eq(RG.TRY.stay, 3, "the zone stays 3 levels past its range")
      T.eq(RG.TRY.gate, 4, "a quest more than 4 levels above you waits")
      T.eq(RG.TRY.soloElite, 3, "an elite quest waits until you're 3 above it")
      T.eq(RG.TRY.sameMob, true, "an objective waits for a pick-up that wants the same mob")
      T.eq(RG.TRY.leave, true, "quests not worth their time are left out")
      T.eq(RG.TRY.rare, nil, "and what was on beside it is off")
      local far, farL = stepQuest(RG, 35, 40)
      T.ok(far, "the route has a quest more than 4 levels above a level 30 (" .. tostring(far) .. ", level " .. tostring(farL) .. ")")
      if far then T.eq(RG.QuestForLater(far), farL - 4, "it waits until you're 4 levels under its own") end
      T.ok(RG.CurrentRouteEntry(), "the guide still has a zone (" .. tostring((RG.CurrentRouteEntry() or {}).zone) .. ")")
      T.ok(RG.Objective(true), "and something to do")
      T.slash("/wp try off"); T.step(1)
      for k, v in pairs(RG.TRY) do T.ok(not v, "RG.TRY." .. tostring(k) .. " is off again") end
      T.eq(next(RG.db.try or {}), nil, "nothing is saved")
    end,
  },
  {
    name = "try-leave-out",
    about = "/wp try leave: the Ordered Guide leaves out the quests of Routes/NotWorth.lua with their chains, keeps one whose reward is in your gear guide, and Zone Quests still offers them all",
    race = "Orc", class = "MAGE", level = 28,
    run = function(T)
      local RG = T.RG
      RG.SetRouteMode("guide", true)
      T.ok(RG.NOT_WORTH and next(RG.NOT_WORTH), "the list is loaded")
      -- a quest of the list an Orc Mage can take, whose chain rewards nothing in the gear guide; and one that does
      local gear = {}
      for _, g in ipairs(RG.GUIDE or {}) do if g.q then gear[g.q] = true end end
      local keptRoot = {}
      for q, root in pairs(RG.NOT_WORTH) do if gear[q] then keptRoot[root] = true end end
      local out, kept
      for q, root in pairs(RG.NOT_WORTH) do
        local d = RG.QDATA[q]
        if d and RG.QuestForMe(d) then
          if keptRoot[root] then kept = (kept and kept < q) and kept or q
          elseif not d.pg and not d.ps then out = (out and out < q) and out or q end
        end
      end
      T.ok(out, "the list has a quest for an Orc Mage that rewards nothing in the gear guide (" .. tostring(out and RG.QDATA[out].n) .. ")")
      if not out then return end
      T.ok(not RG.QuestLeftOut(out), "as released, it isn't left out")
      T.slash("/wp try leave"); T.step(1)
      T.eq(RG.TRY.leave, true, "/wp try leave switches it on")
      T.ok(RG.QuestLeftOut(out), "now the Ordered Guide leaves it out")
      local why, never = RG.QuestBlocked(out, RG.QDATA[out])
      T.ok(why and never, "it isn't offered, for good (" .. tostring(why) .. ")")
      T.accept(out)
      if T.Wd.entry(out) then T.eq(RG.QuestBlocked(out, RG.QDATA[out]), nil, "but once you've taken it yourself it's seen through") end
      if kept then
        T.ok(not RG.QuestLeftOut(kept), RG.QDATA[kept].n .. " stays: its chain rewards something in the gear guide")
      end
      RG.SetRouteMode("zone", true)
      T.ok(not RG.QuestLeftOut(out), "Zone Quests leaves nothing out")
      RG.SetRouteMode("guide", true)
      T.slash("/wp try leave off")
      T.ok(not RG.QuestLeftOut(out), "/wp try leave off: back to as released")
    end,
  },
}
