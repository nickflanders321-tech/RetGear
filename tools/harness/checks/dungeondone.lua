-- Journey > Dungeons, where a dungeon stands for you (DungeonDone.lua; the user's ask of 2026-12-05): its card counts
-- its quests ("5/8 quests completed", not "No quests left to collect"), and a dungeon is marked Completed once you've run
-- it at least once, have its key if it asks for one and have done every quest of it (an upgrade still there doesn't
-- hold it open: the user's call, 2026-12-16).
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function frames(T) return T.W.frames() end
local function chip(T, label)
  for _, f in ipairs(frames(T)) do
    local l = rawget(f, "label")
    if type(l) == "string" and l:sub(1, #label) == label and f:IsVisible() then return f end
  end
end
local function card(T, key)
  for _, f in ipairs(frames(T)) do
    local c = rawget(f, "card")
    if type(c) == "table" and c.key == key and c.title and f:IsVisible() then return f end
  end
end
-- every quest of a dungeon's plan handed in, chains and all
local function finish(T, name)
  local RG = T.RG
  for _ = 1, 12 do
    RG.PrepForget()
    local plan = RG.PrepPlan(name)
    if plan.total == 0 then return true end
    for _, t in ipairs(plan.quests) do
      T.Wd.state.done[t.id] = true
      for _, s in ipairs(t.chain) do T.Wd.state.done[s.id] = true end
    end
    T.step(0.2)
  end
  RG.PrepForget()
  return RG.PrepPlan(name).total == 0
end

return {
  {
    name = "dungeon-standing",
    about = "a dungeon's quests are counted, done of all, and it's Completed with all three: run once (a quest of it done inside counts), its key, every quest (upgrades don't count)",
    race = "Orc", class = "WARRIOR", level = 20,
    run = function(T)
      local RG = T.RG
      local name = "Ragefire Chasm"
      local st = RG.DungeonStanding(name, nil, {})
      local total = st.total
      T.ok(total > 0 and st.done == 0 and st.left == total, "none of its " .. total .. " quests done yet")
      T.ok(not st.ran and not st.complete, "not run, not completed")
      T.ok(finish(T, name), "its quests handed in")
      st = RG.DungeonStanding(name, nil, {})
      T.eq(st.done, st.total, "every quest counts as done (" .. st.done .. "/" .. st.total .. ")")
      T.ok(st.total >= total and st.left == 0, "of the same quests, none left")
      T.ok(st.ran and st.complete, "its quests done inside it handed in: run once, so completed (the user, 2026-12-23)")
      RG.db.dungeonRan = { [name] = true }
      T.ok(RG.DungeonRan(name), "a run remembered")
      local real = RG.DungeonPage and RG.DungeonPage.bestForYou
      if RG.DungeonPage then RG.DungeonPage.bestForYou = function() return { { id = 1, name = "Something better", plus = 5 } } end end
      T.ok(RG.DungeonStanding(name).complete, "run, no key to get, every quest done: completed, an upgrade still there or not")
      if RG.DungeonPage then RG.DungeonPage.bestForYou = real end
      local words = {}
      for _, c in ipairs(RG.DungeonStanding(name).checks) do words[#words + 1] = c.text end
      T.ok(not table.concat(words, " | "):find("upgrade", 1, true) and not table.concat(words, " | "):find("beats what you wear", 1, true),
        "its tooltip's checks don't ask about upgrades: " .. table.concat(words, " | "))
      T.ok(table.concat(words, " | "):find(st.done .. "/" .. st.total .. " quests completed", 1, true), "its tooltip's lines say how many quests: " .. table.concat(words, " | "))
    end,
  },
  {
    name = "dungeon-standing-key-and-wings",
    about = "a dungeon that asks for a key isn't Completed without it; a wing is 'run' by its own criterion of the game's Legacy challenges, not its neighbour's",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local st = RG.DungeonStanding("Scholomance", nil, {})
      T.eq(st.keysMissing, 1, "Scholomance asks for the Skeleton Key")
      local said = false
      for _, c in ipairs(st.checks) do if c.text:find("Skeleton Key", 1, true) and not c.ok then said = true end end
      T.ok(said and not st.complete, "and says it's still to get")
      -- Lower Blackrock Spire's criterion done (Master Spelunker, 62033 / 18534): the Lower Spire is run, the Upper isn't
      T.ok(not RG.DungeonRan("Dire Maul East"), "no record: not run")
      local me = T.W.G.UnitName("player")
      T.W.G.GetAchievementCriteriaInfoByID = function(ach, crit) return "x", 0, ach == 62033 and crit == 18534, 1, 1, me end
      RG.Touch()
      T.ok(RG.DungeonRan("Lower Blackrock Spire"), "the Lower Spire's criterion: run")
      T.ok(not RG.DungeonRan("Upper Blackrock Spire"), "the Upper Spire isn't")
      T.ok(RG.db.dungeonRan and RG.db.dungeonRan["Lower Blackrock Spire"], "and it's remembered")
    end,
  },
  {
    name = "dungeon-ran-is-this-characters",
    about = "the Legacy challenges are the account's: a dungeon another character of yours ran isn't run for this one, so the guide still weaves it in (a level 22 alt had every dungeon, 2026-12-20)",
    race = "Scourge", class = "PRIEST", level = 20,
    run = function(T)
      local RG = T.RG
      -- every criterion ticked, by another character; the whole challenges done, not by this one
      T.W.G.GetAchievementCriteriaInfoByID = function() return "x", 0, true, 1, 1, "Mymain" end
      T.W.G.GetAchievementInfo = function(id) return id, "x", 10, true, 1, 1, 26, "", 0, 0, "", false, false, "Mymain" end
      RG.db.dungeonRan = nil
      RG.Touch()
      T.ok(not RG.DungeonRan("Wailing Caverns"), "Wailing Caverns, ticked by another character: not run")
      T.ok(not RG.DungeonRan("Scarlet Monastery Graveyard"), "a wing, ticked by another character: not run")
      T.ok(not (RG.db.dungeonRan and next(RG.db.dungeonRan)), "and nothing remembered")
      local due = false
      for _, v in ipairs(RG.WeaveVisits()) do if RG.WeaveName(v) == "Wailing Caverns" then due = true end end
      T.ok(due, "Wailing Caverns is one of the guide's dungeons")
      -- the whole challenge "earned by me", no name on the criterion: Forever says so on another account's alt (2026-12-23)
      T.W.G.GetAchievementCriteriaInfoByID = function() return "x", 0, true, 1, 1, nil end
      T.W.G.GetAchievementInfo = function(id) return id, "x", 10, true, 1, 1, 26, "", 0, 0, "", false, true, nil end
      RG.Touch()
      T.ok(not RG.DungeonRan("Excavation Site"), "Excavation Site, the challenge 'earned by me' but no name: not run")
      T.ok(not RG.DungeonRan("Wailing Caverns"), "nor Wailing Caverns")
      T.ok(RG.db.dungeonRanMine2, "the flags of before were forgotten at login once more")
      -- the same criterion ticked by this character
      local me = T.W.G.UnitName("player")
      T.W.G.GetAchievementCriteriaInfoByID = function() return "x", 0, true, 1, 1, me end
      RG.Touch()
      T.ok(RG.DungeonRan("Wailing Caverns"), "ticked by this character: run")
      T.ok(RG.db.dungeonRanMine, "the flags of before (the account's) were forgotten at login, once")
    end,
  },
  {
    name = "dungeon-cards-completed",
    about = "a dungeon's card says how many of its quests are done, a completed one says Completed and Hide completed leaves it out",
    race = "Orc", class = "WARRIOR", level = 20,
    run = function(T)
      local RG = T.RG
      local name = "Ragefire Chasm"
      RG.ShowTab("dungeons"); T.step(1)
      local c = card(T, name)
      if not T.ok(c, "Ragefire Chasm has a card") then return end
      T.ok(clean(c.card.sub2):find("^0/%d+ quests completed"), "it counts its quests: " .. clean(c.card.sub2))
      T.ok(not clean(c.card.sub2):find("No quests left to collect", 1, true), "not 'No quests left to collect'")
      T.ok(clean(c.card.tip):find("Not run yet", 1, true), "its tooltip says what's still open: " .. clean(c.card.tip):gsub("\n", " | "))
      -- nothing left in it: every quest done and run once (something there better than what you wear doesn't hold it open)
      finish(T, name)
      RG.db.dungeonRan = { [name] = true }
      local real = RG.DungeonPage.bestForYou
      RG.DungeonPage.bestForYou = function(n) if n == name then return { { id = 1, name = "Something better", plus = 5 } } end return real(n) end
      RG.PrepForget(); RG.RefreshUINow(); T.step(1)
      c = card(T, name)
      if T.ok(c, "it still has its card") then
        T.ok(c.card.done and c.card.dim and clean(c.card.sub):find("Completed", 1, true), "which says Completed, its picture dimmed: " .. clean(c.card.sub))
        T.ok(clean(c.card.sub2 or ""):find("^%d+/%d+ quests$"), "with its quests on the line over it: " .. clean(c.card.sub2 or ""))
      end
      local hide = chip(T, "Hide completed")
      if T.ok(hide, "Hide completed is offered") then
        hide:GetScript("OnClick")(hide); T.step(1)
        T.ok(not card(T, name), "Hide completed leaves it out")
        T.ok(card(T, "Wailing Caverns"), "and keeps the ones with something left")
        RG.UIState.dqHideDone = nil
        -- (the one picked, the dungeon the tracker follows, is hidden too: it was kept, and the click seemed to do nothing)
        RG.db.prepDungeon = name; RG.PrepForget(); RG.RefreshUINow(); T.step(1)
        T.ok(card(T, name), "the picked dungeon has its card again")
        hide = chip(T, "Hide completed")
        hide:GetScript("OnClick")(hide); T.step(1)
        T.ok(not card(T, name), "Hide completed leaves the picked completed dungeon out too")
        RG.UIState.dqHideDone = nil; RG.db.prepDungeon = nil
      end
      RG.DungeonPage.bestForYou = real
    end,
  },
}
