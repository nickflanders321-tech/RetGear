-- The Ordered Guide's dungeons (RG.TRY.dungeons, DungeonWeave.lua): off by default; on, a dungeon's quests are
-- collected with a note that they're only for it, the guide sends you to run it at its level, "Not now" puts it off and
-- "Skip for good" leaves it out.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function on(T)
  local RG = T.RG
  RG.SetRouteMode("guide", true)
  RG.TRY.dungeons = true
  RG.TryChanged(); T.step(2)
end
local function card(T)
  if T.RG.ForgetQuestSpots then T.RG.ForgetQuestSpots() end
  return T.RG.Objective(true)
end

return {
  {
    name = "weave-off-by-default",
    about = "the rule is off until the bot's runs say it's faster: no dungeon's quests in the guide, no Run step",
    race = "Orc", class = "WARRIOR", level = 18,
    run = function(T)
      local RG = T.RG
      RG.SetRouteMode("guide", true); T.step(2)
      T.ok(not RG.TRY.dungeons, "RG.TRY.dungeons is off")
      T.eq(RG.WeaveWork(), nil, "nothing collected for a dungeon")
      T.eq(RG.WeaveDue(), nil, "no dungeon to run")
      local obj = card(T)
      T.ok(not (obj and obj.kind == "run"), "the card isn't a Run step (" .. tostring(obj and obj.text) .. ")")
    end,
  },
  {
    name = "weave-collect-run-later",
    about = "on, at Ragefire Chasm's level: the card fetches its quests, each saying it's only for the dungeon (and Skip offers to leave the dungeon out); then the Run step, with its quests and the entrance; Skip on it is \"not now\", back 3 levels later",
    race = "Orc", class = "WARRIOR", level = 18,
    run = function(T)
      local RG = T.RG
      on(T)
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
    name = "weave-skip-for-good",
    about = "skipping a dungeon for good leaves it and its quests out, and lists the quests of it in your log to abandon (nothing is abandoned)",
    race = "Orc", class = "WARRIOR", level = 18,
    run = function(T)
      local RG = T.RG
      on(T)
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
}
