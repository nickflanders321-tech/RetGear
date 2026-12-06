-- Journey > Misc (Misc.lua, UI.lua): quest lines off the route, each with what it gives and its quests in order. The
-- Sleeping Bag is the first: six quests from a note in the Barrens (Horde) or Westfall (Alliance) to a satchel in the
-- Arathi Highlands. The Ordered Guide and Zone Quests leave its quests out; the page is where the line is followed.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function page(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), "\n")) end
local function panel(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame.show), "\n")) end
local LINE = { 79192, 79980, 79974, 79975, 79976 }   -- (after the note: Stepping Stones ... This Must Be The Place)

local function inSteps(RG, id)
  for key, steps in pairs(RG.STEP_QUESTS or {}) do
    for i, ids in pairs(steps) do for _, q in ipairs(ids) do if q == id then return key, i end end end
  end
end

return {
  {
    name = "misc-tab-sleeping-bag",
    about = "Journey has a Misc tab after Flight Paths: the Sleeping Bag, what it gives, and its six quests in order; the panel reads your next one and its arrows step through the line",
    race = "Orc", class = "WARRIOR", level = 20,
    run = function(T)
      local RG = T.RG
      RG.ShowTab("misc"); T.step(1)
      local f = T.W.G.WaypathFrame
      T.eq(RG.UIState.tab, "misc", "the Misc page opens")
      local fl, mi = f.subBtns.flights, f.subBtns.misc
      T.ok(mi and mi:IsShown() and fl and (mi:GetLeft() or 0) > (fl:GetLeft() or 0), "its tab is after Flight Paths")
      T.eq(mi and mi.text:GetText(), "Misc", "and is called Misc")
      local all = page(T)
      T.ok(not all:find("This page hit an error", 1, true), "it draws without an error")
      T.ok(all:upper():find("TO DO  \194\183  1", 1, true) and all:find("Sleeping Bag", 1, true), "the Sleeping Bag stands under To do")
      T.ok(all:find("3%% more XP for 2 hours"), "with what it gives")
      -- (how it works is the line's tooltip, not two grey paragraphs under it: the user's call, 2026-12-05)
      T.ok(not all:find("3 minutes", 1, true), "how it works isn't a paragraph on the page")
      local bag
      for _, r in ipairs(T.W.frames()) do
        local title = rawget(r, "title")
        if r:IsVisible() and rawget(r, "kind") == "sub" and title and title:IsShown() and clean(title:GetText() or "") == "Sleeping Bag" then bag = r end
      end
      local tip = clean(bag and bag.tip)
      T.ok(tip:find("3 minutes", 1, true) and tip:find("1 minute", 1, true), "it's the line's tooltip: 3 minutes asleep, 1 minute to start the 2 hours over")
      -- (a quest's level is in a box at the right of its line, not in brackets before its name)
      T.ok(not all:find("[22]", 1, true) and all:find("22", 1, true), "a quest's level isn't in brackets before its name")
      T.ok(all:find("0 of 6 quests", 1, true), "six quests, none done")
      for _, name in ipairs({ "... and that note you found", "Stepping Stones", "Scramble", "Wet Job", "Eagle's Fist", "This Must Be The Place" }) do
        T.ok(all:find(name, 1, true), name .. " is on the list")
      end
      T.ok(all:find("6.", 1, true), "numbered to six")
      -- the panel: your next quest, where it starts and ends
      T.ok(f.show:IsShown(), "the panel shows")
      local p = panel(T)
      T.ok(p:find("... and that note you found", 1, true) and p:find("1 of 6", 1, true), "it opens on the first quest: " .. p:gsub("\n", " | "):sub(1, 200))
      T.ok(p:find("Burned-Out Remains", 1, true) and p:find("The Barrens", 1, true) and p:find("Westfall", 1, true), "an Orc starts at the remains in the Barrens and ends at the ones in Westfall")
      T.ok(p:upper():find("SLEEPING BAG QUEST", 1, true), "tagged as the Sleeping Bag's: " .. p:gsub("\n", " | "):sub(1, 160))
      local nxt = f.show.next
      nxt:GetScript("OnClick")(nxt); T.step(1)
      p = panel(T)
      T.ok(p:find("2 of 6", 1, true) and p:find("Stepping Stones", 1, true), "the arrow steps to Stepping Stones")
      T.ok(p:find("Where the note ended", 1, true) and p:find("Westfall", 1, true) and p:find("Stonetalon", 1, true), "which an Orc takes where the note ended, in Westfall, and ends in Stonetalon")
      -- its buttons: the arrow, and nothing about the tracker's raid prep
      local point, follow
      for _, b in ipairs(f.acts.btns) do
        local t = b:IsShown() and clean(b.t:GetText()):upper() or ""
        if t == "POINT THE ARROW" then point = b elseif t == "FOLLOW ON THE TRACKER" then follow = b end
      end
      T.ok(point and not follow, "Point the arrow is offered, Follow on the tracker isn't")
      if point then
        point:GetScript("OnClick")(point); T.step(1)
        T.ok(T.near(T.arrow(), { 1436, 37.4, 50.7 }, 1), "and it points at the remains in Westfall")
      end
    end,
  },
  {
    name = "misc-line-alliance",
    about = "the Alliance's Sleeping Bag line starts at the remains in Westfall and goes to the Barrens",
    race = "Human", class = "MAGE", level = 20,
    run = function(T)
      local RG = T.RG
      local pl = RG.MiscPlan("sleepingbag")
      T.eq(pl and pl.total, 6, "six quests")
      local first = pl and pl.stages[1].steps[1]
      T.eq(first and first.id, 79008, "the first is the Alliance's note")
      T.ok(first and first.pickup and first.pickup[1] == 1436 and first.turnin and first.turnin[1] == 1413, "from Westfall to the Barrens")
      local second = pl and pl.stages[2].steps[1]
      T.ok(second and second.id == 79192 and second.pickup and second.pickup[1] == 1413, "Stepping Stones is taken where the note ended, in the Barrens")
      T.ok(second and second.turnin and second.turnin[1] == 1442, "and ends in the Stonetalon Mountains")
    end,
  },
  {
    name = "misc-line-out-of-the-guides",
    about = "the Sleeping Bag's quests are in the route's data, but the Ordered Guide and Zone Quests leave them out and don't wait for them; My Quest Log doesn't hide them; finishing the line moves it to Done",
    race = "Orc", class = "WARRIOR", level = 26,
    run = function(T)
      local RG = T.RG
      local key, i = inSteps(RG, 79192)
      T.ok(RG.MiscQuest(79192) and RG.MiscQuest(79007) and RG.MiscQuest(79008), "the line's quests are known as the Sleeping Bag's, both sides' notes too")
      T.ok(not RG.MiscQuest(790), "and other quests aren't")
      for _, mode in ipairs({ "guide", "zone" }) do
        RG.SetRouteMode(mode, true); T.step(1)
        T.ok(RG.QuestHiddenFromRoute(79192), mode .. ": Stepping Stones is left out")
        if key then
          local r
          for _, e in ipairs(RG.ROUTE) do if e.zone .. "|" .. e.from == key then r = e end end
          local listed = false
          for _, l in ipairs(r and RG.StepQuestLines(r, i) or {}) do if l.id == 79192 then listed = true end end
          T.ok(not listed, mode .. ": its route step (" .. key .. " step " .. i .. ") doesn't list it")
        end
      end
      RG.SetRouteMode("log", true); T.step(1)
      T.ok(not RG.QuestHiddenFromRoute(79192), "My Quest Log hides nothing")
      RG.SetRouteMode("guide", true); T.step(1)
      -- one done: the page counts it, and the panel opens on the next
      T.Wd.state.done[79007] = true
      RG.ShowTab("misc"); T.step(1)
      T.ok(page(T):find("1 of 6 quests", 1, true), "with the note done, 1 of 6")
      T.ok(panel(T):find("Stepping Stones", 1, true) and panel(T):find("2 of 6", 1, true), "and the panel opens on Stepping Stones")
      -- all done: under Done, folded away
      for _, id in ipairs(LINE) do T.Wd.state.done[id] = true end
      RG.ShowTab("route"); T.step(0.5); RG.ShowTab("misc"); T.step(1)
      local all = page(T)
      T.ok(all:upper():find("DONE  \194\183  1", 1, true) and not all:upper():find("TO DO  9483", 1, true), "finished: it's under Done, and nothing is left to do")
      -- (no grey line of words, the user's call of 2026-12-05: a seal over the page says so, option 2-B, and the Done
      -- group stands folded under it)
      T.ok(not all:find("You've finished every quest line here", 1, true), "with no grey line of words saying so")
      T.ok(all:find("Every quest line finished", 1, true) and all:find("1 of 1", 1, true), "a seal says every quest line is finished")
      -- (the panel reads the line's quests whatever the list shows, so the folded group can't be told from the page's text)
    end,
  },
  {
    name = "chicken-says-cluck",
    about = "targeting a Wild Chicken whose quest you haven't done says to /chicken at it, once a session; the guides leave CLUCK! CLUCK! out until it's in your log",
    race = "Orc", class = "MAGE", level = 56,
    run = function(T)
      local RG, G, W = T.RG, T.W.G, T.W
      local Q = 96601
      local d = T.quest(Q)
      T.ok(d and d.uk, "CLUCK! CLUCK! waits until it's in your log (" .. tostring(d and d.uk) .. ")")
      T.ok(RG.QuestBlocked(Q, d), "the game's rules as the add-on knows them hold it back: " .. tostring(RG.QuestBlocked(Q, d)))
      local saved = G.UnitGUID
      local target = "Creature-0-1-2-3-265796-0000000001"
      G.UnitGUID = function(u) if u == "target" then return target end return saved(u) end
      local function said() local n = 0; for _, l in ipairs(W.chat) do if clean(l):find("/chicken at this chicken", 1, true) then n = n + 1 end end return n end
      W.fire("PLAYER_TARGET_CHANGED"); T.step(0.5)
      T.eq(said(), 1, "targeting the Wild Chicken: a line in chat")
      W.fire("PLAYER_TARGET_CHANGED"); T.step(0.5)
      T.eq(said(), 1, "once a session")
      G.UnitGUID = saved
    end,
  },
}
