-- The Ordered Guide's dungeons (RG.TRY.dungeons, DungeonWeave.lua): on by default (/wp try dungeons off); a dungeon's quests are
-- collected with a note that they're only for it, the guide sends you to run it at its level, "Not now" puts it off and
-- "Skip for good" leaves it out. Only the dungeons the bot's runs found worth it for your side are on, and the quests
-- whose trips can't pay aren't collected.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
-- only: one dungeon by name, as the harness's --dungeon-only (Ragefire Chasm is switched off for the Horde, but it's
-- the one a fresh level 18 can collect and run, so the checks of how a dungeon goes name it)
local function on(T, only)
  local RG = T.RG
  RG.SetRouteMode("guide", true)
  RG.TRY.dungeons = only and { [only] = true } or true
  RG.TryChanged(); T.step(2)
end
local function card(T)
  if T.RG.ForgetQuestSpots then T.RG.ForgetQuestSpots() end
  return T.RG.Objective(true)
end

return {
  {
    name = "weave-on-by-default",
    about = "the rule is on (the user, 2026-12-07), and /wp try dungeons off switches it off for a character: no dungeon's quests in the guide, no Run step",
    race = "Orc", class = "WARRIOR", level = 18,
    run = function(T)
      local RG = T.RG
      RG.SetRouteMode("guide", true); T.step(2)
      T.eq(RG.TRY.dungeons, true, "RG.TRY.dungeons is on")
      T.ok(RG.WeaveOn(), "the guide weaves the dungeons in")
      T.ok(#RG.WeaveVisits() > 0, "the dungeons worth running for the Horde are on (" .. #RG.WeaveVisits() .. ")")
      T.slash("/wp try dungeons off"); T.step(2)
      T.ok(not RG.TRY.dungeons, "/wp try dungeons off switches it off")
      T.eq(RG.WeaveWork(), nil, "nothing collected for a dungeon")
      T.eq(RG.WeaveDue(), nil, "no dungeon to run")
      local obj = card(T)
      T.ok(not (obj and obj.kind == "run"), "the card isn't a Run step (" .. tostring(obj and obj.text) .. ")")
      T.eq(RG.ListZone(), nil, "the planned order of zones is planned with the dungeons: without them the zone ranking picks")
      T.eq(RG.ListState(), nil, "and the tracker says nothing of the order")
      T.slash("/wp try dungeons on"); T.step(2)
      T.ok(RG.ListZone(), "switched on again, the planned order is back (" .. tostring(RG.ListZone()) .. ")")
    end,
  },
  {
    name = "weave-collect-run-later",
    ranking = true,   -- (the zone ranking's own guide: without the planned order of zones, RG.TRY.list)
    about = "on, at Ragefire Chasm's level: the card fetches its quests, each saying it's only for the dungeon (and Skip offers to leave the dungeon out); then the Run step, with its quests and the entrance; Skip on it is \"not now\", back 3 levels later",
    race = "Orc", class = "WARRIOR", level = 18,
    run = function(T)
      local RG = T.RG
      on(T, "Ragefire Chasm")
      local w = RG.WeaveWork()
      local picks = {}
      for _, p in ipairs(w and w.pickups or {}) do if p.visit == "Ragefire Chasm" then picks[#picks + 1] = p end end
      T.ok(#picks > 0, "Ragefire Chasm has quests to pick up at 18 (" .. #picks .. ")")
      local col = RG.WeaveCollect()
      T.eq(col and col.visit, "Ragefire Chasm", "its quests are being collected")
      T.eq(RG.WeaveDue(), nil, "and it isn't run before they are")
      -- the card: one of its quests to fetch, said to be for the dungeon
      local obj = card(T)
      local it = obj and obj.stop and obj.stop.items and obj.stop.items[1]
      T.ok(it and it.dungeon == "Ragefire Chasm" and it.act == "pickup", "the card fetches a quest of it first (" .. tostring(obj and obj.text) .. ")")
      local info = RG.StepCardInfo and RG.StepCardInfo()
      if info then T.ok(clean(info.why):find("Only if you plan to run Ragefire Chasm", 1, true), "the card says it's only for the dungeon (" .. clean(info.why) .. ")") end
      local shown
      local was = RG.ShowMenu
      RG.ShowMenu = function(m) shown = m end
      if RG.StepViewSkipMenu then RG.StepViewSkipMenu() end
      RG.ShowMenu = was
      if RG.StepViewSkipMenu then
        local has = false
        for _, m in ipairs(shown or {}) do if clean(m[1]):find("Not running Ragefire Chasm", 1, true) then has = true end end
        T.ok(has, "right-click Skip offers to leave the dungeon out")
      end
      -- take them all: the Run step
      for _, p in ipairs(picks) do T.go(p.wp); T.accept(p.id) end
      T.step(2)
      local due = RG.WeaveDue()
      T.eq(RG.WeaveName(due), "Ragefire Chasm", "with them in the log, it's the dungeon to run now")
      if not due then return end
      local left = RG.WeaveInLog(due).left
      T.ok(#left > 0, "its quests are in the log (" .. #left .. ")")
      obj = card(T)
      T.eq(obj and obj.kind, "run", "the card is the Run step (" .. tostring(obj and obj.text) .. ")")
      T.ok(obj and obj.wp and obj.wp[1], "with the way to the entrance")
      T.ok(obj and tostring(obj.qline):find("to finish inside", 1, true), "and how many quests are to finish inside (" .. tostring(obj and obj.qline) .. ")")
      -- it's a step of the tracker's, the first, not the card for good: a step you click takes the card, and once your
      -- pick is dropped (a click on the Run row) it's back (Place Western vial stayed under Run Razorfen Kraul: the
      -- user's screenshot, 2026-12-22)
      RG.RefreshTracker(); T.step(1)
      T.ok(T.trackerFind("^Run Ragefire Chasm"), "the tracker lists the Run step (" .. table.concat(T.tracker(), " | ") .. ")")
      local plan = RG.GuidePlan()
      local st = plan and plan.stops and plan.stops[1]
      if st and st.wp then
        RG.ArrowTo(st.wp); T.step(1)
        obj = card(T)
        T.ok(obj and obj.kind ~= "run" and obj.stop, "a click on another step makes it the card (" .. tostring(obj and obj.text) .. ")")
        T.ok(T.trackerFind("^Run Ragefire Chasm"), "and the Run step stays on the tracker")
        RG.PickManually(nil); T.step(1)
        obj = card(T)
        T.eq(obj and obj.kind, "run", "with the pick dropped, the card is the Run step again (" .. tostring(obj and obj.text) .. ")")
      else
        T.ok(false, "the plan has a stop to click besides the Run step")
      end
      -- Skip: not now
      if RG.StepViewSkip then RG.StepViewSkip() end
      T.step(1)
      T.eq(RG.db.weaveLater and RG.db.weaveLater["Ragefire Chasm"], 21, "Skip puts it off to level 21")
      T.eq(RG.WeaveDue(), nil, "and it isn't due now")
      obj = card(T)
      T.ok(not (obj and obj.kind == "run"), "the card goes back to the guide (" .. tostring(obj and obj.text) .. ")")
      T.setLevel(21); T.step(2)
      T.eq(RG.WeaveName(RG.WeaveDue()), "Ragefire Chasm", "at 21 it's back")
    end,
  },
  {
    name = "weave-run-zone-done",
    about = "on the planned order of zones, a Run step due with nothing left planned in the list's zone: the tracker says the zone's done under the Run row (not the route's old steps under the one before ticked \"done\"), and the list moves on with the Run step still the first row (Hillsbrad Foothills held by Run Razorfen Kraul: the user's screenshot, 2026-12-22)",
    race = "Orc", class = "WARRIOR", level = 18,
    run = function(T)
      local RG = T.RG
      on(T, "Ragefire Chasm")
      T.step(31)   -- (past the half minute after the loading screen, when the list doesn't move)
      for _, p in ipairs(RG.WeaveWork().pickups) do if p.visit == "Ragefire Chasm" then T.go(p.wp); T.accept(p.id) end end
      T.step(2)
      T.eq(RG.WeaveName(RG.WeaveDue()), "Ragefire Chasm", "Ragefire Chasm is the dungeon to run")
      local lz = RG.ListZone()
      T.ok(lz, "the guide follows its planned order of zones (" .. tostring(lz) .. ")")
      if not (lz and RG.WeaveDue()) then return end
      -- the zone done: every quest it plans handed in (as the world has it), until nothing's left (not the dungeon's)
      local mine = {}
      for _, q in ipairs(RG.WeaveInLog(RG.WeaveDue()).left) do mine[q.id] = true end
      for _ = 1, 40 do
        local plan = RG.GuidePlan()
        if not (plan and plan.stops and plan.stops[1]) then break end
        for _, s in ipairs(plan.stops) do
          for _, it in ipairs(s.items) do if it.id and not mine[it.id] then T.Wd.state.done[it.id] = true end end
        end
        if RG.Touch then RG.Touch() end
        card(T); T.step(1)
      end
      local plan = RG.GuidePlan()
      T.eq(plan and plan.stops and #plan.stops, 0, "nothing is left planned in " .. lz)
      T.eq(card(T).kind, "run", "the card is the Run step")
      RG.RefreshTracker(); T.step(1)
      local rows = table.concat(T.tracker(), " | ")
      T.ok(T.trackerFind("^Run Ragefire Chasm"), "the tracker lists the Run step (" .. rows .. ")")
      T.ok(T.trackerFind("^All done here"), "and says the zone's done (" .. rows .. ")")
      T.ok(not T.trackerFind("^done$"), "with no route step ticked done (" .. rows .. ")")
      -- the list moves on: a Run step isn't the zone's
      for _ = 1, 3 do T.step(4); card(T) end
      T.ok(RG.ListZone() ~= lz, "the list moves on from " .. lz .. " (now " .. tostring(RG.ListZone()) .. ")")
      T.eq(RG.WeaveName(RG.WeaveDue()), "Ragefire Chasm", "and Ragefire Chasm is still to run")
      RG.RefreshTracker(); T.step(1)
      T.ok(T.trackerFind("^Run Ragefire Chasm"), "its Run row comes along (" .. table.concat(T.tracker(), " | ") .. ")")
    end,
  },
  {
    name = "weave-skip-for-good",
    about = "skipping a dungeon for good leaves it and its quests out, and lists the quests of it in your log to abandon (nothing is abandoned)",
    race = "Orc", class = "WARRIOR", level = 18,
    run = function(T)
      local RG = T.RG
      on(T, "Ragefire Chasm")
      local first
      for _, p in ipairs(RG.WeaveWork().pickups) do if p.visit == "Ragefire Chasm" then first = first or p end end
      T.ok(first, "a quest of Ragefire Chasm to pick up")
      if not first then return end
      T.go(first.wp); T.accept(first.id); T.step(1)
      local printed = {}
      local was = RG.Print
      RG.Print = function(s) printed[#printed + 1] = clean(s) end
      RG.WeaveSkip("Ragefire Chasm")
      RG.Print = was
      T.step(2)
      T.ok(RG.DungeonSkipped("Ragefire Chasm"), "the dungeon is skipped")
      T.eq(RG.WeaveDue(), nil, "it isn't run")
      local any = false
      for _, p in ipairs(RG.WeaveWork().pickups) do if p.visit == "Ragefire Chasm" then any = true end end
      T.ok(not any, "nor are its quests collected")
      local all = table.concat(printed, " | ")
      T.ok(all:find("abandon", 1, true) and all:find(tostring(RG.QDATA[first.id].n), 1, true), "the quest in your log is listed to abandon (" .. all .. ")")
      local still = false
      for _, q in ipairs(RG.MyQuests()) do if q.id == first.id then still = true end end
      T.ok(still, "and it's still in your log")
    end,
  },
  {
    name = "weave-lists",
    about = "on, only the dungeons worth it for your side are woven in (no Ragefire Chasm for the Horde at 18, Wailing Caverns is), and a quest whose trips can't pay isn't collected, nor what leads to it (The Final Tablets for Lower Blackrock Spire)",
    race = "Orc", class = "WARRIOR", level = 18,
    run = function(T)
      local RG = T.RG
      on(T)
      local names = {}
      for _, v in ipairs(RG.WeaveVisits()) do names[RG.WeaveName(v)] = true end
      T.ok(not names["Ragefire Chasm"], "Ragefire Chasm isn't one of the Horde's")
      T.ok(names["Wailing Caverns"] and names["Zul'Farrak"] and names["Lower Blackrock Spire"], "Wailing Caverns, Zul'Farrak and Lower Blackrock Spire are")
      T.eq(RG.WeaveVisit("Ragefire Chasm"), nil, "and it isn't a dungeon the guide knows as woven in")
      local w = RG.WeaveWork()
      local rfc, wc = 0, 0
      for _, p in ipairs(w and w.pickups or {}) do
        if p.visit == "Ragefire Chasm" then rfc = rfc + 1 elseif p.visit == "Wailing Caverns" then wc = wc + 1 end
      end
      T.eq(rfc, 0, "none of Ragefire Chasm's quests is collected")
      T.ok(wc > 0, "Wailing Caverns' are (" .. wc .. ")")
      T.eq(RG.WeaveDue(), nil, "and the guide doesn't send a level 18 to a dungeon")
      -- at Lower Blackrock Spire's level: The Final Tablets (4788) is left out, with its chain (Screecher Spirits and
      -- The Prophecy of Mosh'aru done, as after Zul'Farrak: The Ancient Egg is next)
      T.setLevel(55)
      for _, id in ipairs({ 3520, 3527 }) do
        local d = RG.QDATA[id]
        T.go(d.s); T.accept(id); T.complete(id); T.go(d.e); T.handIn(id)
      end
      T.step(2)
      T.ok(T.done(3527), "The Prophecy of Mosh'aru is done")
      -- (what the guide leaves its route to collect for it, RG.WeaveCollect: its own quests and what leads to them)
      local function lbrs()
        RG.WeaveForget(); if RG.Touch then RG.Touch() end
        T.step(1)
        local col = RG.WeaveCollect()
        local n = 0
        for _ in pairs(col and col.full or {}) do n = n + 1 end
        for _ in pairs(col and col.keep or {}) do n = n + 1 end
        return n, col
      end
      local n1, with = lbrs()
      T.eq(with and with.visit, "Lower Blackrock Spire", "Lower Blackrock Spire's quests are collected at 55 (" .. n1 .. ")")
      T.ok(with and not with.full[4787] and not with.keep[4788], "The Final Tablets isn't, nor The Ancient Egg, which leads to it")
      local was = RG.WEAVE_LEAVE.Horde
      RG.WEAVE_LEAVE.Horde = {}
      local n2, without = lbrs()
      RG.WEAVE_LEAVE.Horde = was
      T.ok(without and without.full[4787], "without the list The Ancient Egg is (" .. n2 .. " quests against " .. n1 .. ")")
    end,
  },
}
