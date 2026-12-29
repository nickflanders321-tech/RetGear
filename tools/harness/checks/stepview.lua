-- The current step (StepView.lua: the card under the tracker's header, with its details) and drop rates in the
-- tracker's tooltips.
local function texts(T, frame)
  local out = {}
  for _, t in ipairs(T.W.visibleTexts(frame)) do out[#out + 1] = (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
  return table.concat(out, "\n")
end

return {
  {
    name = "drop-rates-known",
    about = "a quest's item drop rates come from the quest data (Gnoll Paw from the Riverpaw gnolls)",
    race = "Human", class = "MAGE", level = 12,
    run = function(T)
      local info = T.RG.DropInfo(102)   -- Patrolling Westfall: Gnoll Paws
      T.ok(#info > 0, "Patrolling Westfall has drop rates")
      local x = info[1]
      T.ok(x and x.item == "Gnoll Paw" and x.text:find("%d+%%") and x.text:find("Riverpaw", 1, true), "Gnoll Paw: " .. tostring(x and x.text))
      T.ok(T.RG.DropTip(102):find("Drops:", 1, true), "the tooltip section says so")
      T.eq(#T.RG.DropInfo(102, "Gnoll Paw"), 1, "asked for one objective by name, it's that one")
      local st = T.RG.DropInfo(832)   -- Burning Shadows: starts from Eye of Burning Shadow (Gazz'uz, always)
      T.eq(#st, 0, "a Human isn't told about a Horde quest's item")
    end,
  },
  {
    name = "item-start-drop-rate",
    about = "a quest that starts from an item says who drops it, and no unproven 100%",
    race = "Orc", class = "WARRIOR", level = 12,
    run = function(T)
      local info = T.RG.DropInfo(832)   -- Burning Shadows: Eye of Burning Shadow from Gazz'uz (a listed 100% nobody measured)
      local x = info[1]
      T.ok(x and x.starts and not x.text:find("%", 1, true) and x.text:find("Gazz'uz", 1, true), "Eye of Burning Shadow: " .. tostring(x and x.text))
    end,
  },
  {
    name = "step-view-shows-step",
    about = "the current step explains the quest you're doing, how often its item drops and what to look for",
    race = "Human", class = "MAGE", level = 12,
    run = function(T)
      T.RG.SetRouteMode("log", true)   -- (the card follows your quest log here, not a route step)
      local ok = T.accept(102)   -- Patrolling Westfall
      T.ok(ok, "Patrolling Westfall accepted")
      T.go(T.Wd.objectiveSpot(102))   -- out among the gnolls
      T.RG.Objective(true); T.RG.RefreshStepView(); T.step(1)
      local f = T.W.G.WaypathStepView
      T.ok(f and f:IsShown(), "the current step is on screen")
      T.ok(f and f:GetParent() == T.W.G.WaypathTracker, "it's part of the tracker, not a window of its own")
      if not (f and f:IsShown()) then return end
      local all = texts(T, f)
      T.ok(all:find("Patrolling Westfall", 1, true), "it names the quest")
      T.ok(all:find("Gnoll Paw", 1, true), "and the item to collect")
      -- who drops it: a table under the picture, a mob a line with your kills, your drops and the rate
      T.ok(all:find("DROPS FROM", 1, true) and all:find("KILLS", 1, true) and all:find("\nRATE", 1, true), "and who drops it, in a table (Drops from, Kills, Drops, Rate)")
      local d = T.RG.DropInfo(102, "Gnoll Paw")[1]
      T.ok(d and d.rows and #d.rows >= 4, "the data names the gnolls that drop it (" .. tostring(d and d.rows and #d.rows) .. ")")
      for i = 1, math.min(3, d and d.rows and #d.rows or 0) do
        T.ok(all:find("\n" .. d.rows[i].name .. "\n", 1, true), d.rows[i].name .. " has a line of its own")
      end
      T.ok(all:find("\n%d+%%"), "each with its rate")
      T.ok(not all:find("Drops from [^\n]- · %d+%%"), "not in one sentence any more")
      T.ok(all:find("About %d+ kills? to go"), "and about how many kills are left")
      T.ok(f.pic and f.pic:IsShown(), "with a picture of what to look for")
      -- (the quest log's words are the card's tooltip, not on the card: they only took up room, the user's pick of 2026-12-15)
      local tip = tostring(f.tipText or "")
      T.ok(not all:find("Bring back %d+ Gnoll Paw") and tip:find("Bring back %d+ Gnoll Paw for Patrolling Westfall"), "how to do it, in the quest log's words, is the tooltip's, not on the card (" .. tip .. ")")
      T.ok(not (all:find("Zone Quests:", 1, true) or all:find("The guide:", 1, true) or all:find("My Quest Log", 1, true) or all:find("You picked it", 1, true)),
        "not what the header already says")
      -- a quest you picked yourself: the card still says how to do it, not that you picked it
      T.RG.ArrowTo(T.Wd.objectiveSpot(102)); T.RG.Objective(true); T.RG.RefreshStepView(); T.step(1)
      local picked = texts(T, f)
      T.ok(tostring(f.tipText or ""):find("Bring back", 1, true) and not picked:find("You picked it", 1, true), "picked yourself: still how to do it, in the tooltip")
      T.RG.PickManually(nil)
      -- the distance shows once (in the header)
      local _, n = all:gsub("%d+ yd", "")
      T.eq(n, 1, "the distance is shown once")
      -- the tracker folded: the step stays, its picture and drop rates fold away
      T.RG.db.trackerCollapsed = true; T.RG.RefreshTracker(); T.step(1)
      T.ok(f:IsShown(), "with the tracker folded, the current step is still there")
      T.ok(not f.pic:IsShown(), "without its picture")
      T.ok(not texts(T, f):find("DROPS FROM", 1, true), "or its drop rates")
      T.RG.db.trackerCollapsed = nil
    end,
  },
  {
    name = "step-view-every-objective",
    about = "a quest with several objectives shows each one with its own progress, and how each one's item drops",
    race = "Human", class = "MAGE", level = 12,
    run = function(T)
      T.RG.SetRouteMode("log", true)
      T.Wd.state.done[36] = true   -- (Westfall Stew needs quest 36 first)
      local ok, why = T.accept(38)   -- Westfall Stew: Stringy Vulture Meat, Murloc Eye, Goretusk Snout, Okra
      T.ok(ok, "Westfall Stew accepted (" .. tostring(why) .. ")")
      T.go(T.Wd.objectiveSpot(38))
      T.RG.Objective(true); T.RG.RefreshStepView(); T.step(1)
      local f = T.W.G.WaypathStepView
      T.ok(f and f:IsShown(), "the current step is on screen")
      if not (f and f:IsShown()) then return end
      local all = texts(T, f)
      local n = 0
      for _, item in ipairs({ "Stringy Vulture Meat", "Murloc Eye", "Goretusk Snout" }) do
        if all:find(item, 1, true) then n = n + 1 end
      end
      T.eq(n, 3, "every objective is on the card")
      local _, progs = all:gsub("\n%d+/%d+", "")
      T.ok(progs >= 3, "each with its own progress (" .. progs .. " counts)")
      local _, drops = all:gsub(" FROM\n", "")
      T.ok(drops >= 2, "and a table of who drops it for each item still to collect (" .. drops .. ")")
      T.ok(all:find("MURLOC EYE FROM", 1, true), "each table named after its item")
      -- Murloc Eye drops from more murlocs than the card has room for: the first five when the step is on it, the
      -- first two when it's on another of the quest's items (a short table), and the rest in one line
      local d = T.RG.DropInfo(38, "Murloc Eye")[1]
      T.ok(d and #d.rows > 6, "Murloc Eye has more than six sources (" .. tostring(d and #d.rows) .. ")")
      if d and #d.rows > 6 then
        local n = all:find("\n" .. d.rows[5].name .. "\n", 1, true) and 5 or 2
        T.ok(all:find("+" .. (#d.rows - n) .. " more", 1, true), "the ones past the first " .. n .. " are one line (+" .. (#d.rows - n) .. " more)")
        T.ok(all:find("\n" .. d.rows[n].name .. "\n", 1, true) and not all:find("\n" .. d.rows[n + 1].name .. "\n", 1, true), n .. " are listed, not the next one")
        local _, whole = all:gsub("kills? to go", "")
        T.ok(whole <= 1, "only the item the step is on has the whole table, with the kills left (" .. whole .. ")")
        local tip = {}
        for _, r in ipairs(f.tipRows or {}) do tip[#tip + 1] = r[1] end
        T.ok(table.concat(tip, "\n"):find(d.rows[#d.rows].name, 1, true), "the card's tooltip has them all")
      end
    end,
  },
  {
    name = "step-view-sure-drop-line",
    about = "an item listed as always dropping that one kill gets is one line on the card (item, who), not a table with kills to go (user, 2026-12-21), and with no 100% nobody measured (user, 2026-12-28)",
    race = "Orc", class = "WARRIOR", level = 24,
    run = function(T)
      T.RG.SetRouteMode("log", true)
      T.Wd.state.done[5052] = true   -- (Betrayal from Within needs Blood Shards of Agamaggan first)
      local ok, why = T.accept(879)   -- Betrayal from Within: Kuz's, Nak's and Lok's Skull, 100% each
      T.ok(ok, "Betrayal from Within accepted (" .. tostring(why) .. ")")
      -- (one skull each, as in the game: without the facts cache the fake log asks for a few of every item)
      for _, e in ipairs(T.Wd.state.log or {}) do if e.id == 879 then for _, o in ipairs(e.objs) do o.need = 1 end end end
      T.go(T.Wd.objectiveSpot(879))
      T.RG.Objective(true); T.RG.RefreshStepView(); T.step(1)
      local f = T.W.G.WaypathStepView
      T.ok(f and f:IsShown(), "the current step is on screen")
      if not (f and f:IsShown()) then return end
      local all = texts(T, f)
      for _, x in ipairs({ { "Kuz's Skull", "Kuz" }, { "Nak's Skull", "Nak" }, { "Lok's Skull", "Lok Orcbane" } }) do
        T.ok(all:find("\n" .. x[1] .. "  from  " .. x[2] .. "\n–", 1, true), x[1] .. ": one line, who drops it, no rate")
      end
      T.ok(not all:find(" FROM\n", 1, true), "no table titles")
      T.ok(not all:find("kills? to go"), "no kills to go")
      T.ok(not all:find("KILLS", 1, true), "no kills or drops columns")
    end,
  },
  {
    name = "drop-rate-unproven-100",
    about = "a listed 100% isn't shown until your own kills say so (the user, 2026-12-28: the Brilliant Sword of Zealotry); after five kills your own rate is, marked as yours; a listed rate under 100 and the ones seen in play stay",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local Q, SWORD, PRAETORIAN = 8987, 22228, 9448
      local o = RG.QDATA[Q].o[1]
      T.ok(o[6] == SWORD and o[7][1] == 100, "the data still lists 100")
      local function info() return RG.DropInfo(Q)[1] end
      local x = info()
      T.ok(x and not x.text:find("%", 1, true) and x.text:find("Scarlet Praetorian", 1, true), "no kills: who drops it, no rate (" .. tostring(x and x.text) .. ")")
      T.ok(x and x.rows[1].rate == nil and not x.listed, "none in the table either")
      RG.db.drops = { [SWORD] = { [PRAETORIAN] = { 4, 1, 1 } } }
      T.eq(info().rows[1].rate, nil, "four kills: still none")
      RG.db.drops[SWORD][PRAETORIAN] = { 8, 2, 2 }
      x = info()
      T.eq(x.rows[1].rate, 25, "two in eight: 25%")
      T.ok(x.rows[1].mine and x.rows[1].rough and x.mine, "yours, and rough")
      RG.db.drops = nil
      -- some mobs at 100, others not: only the 100s go
      local m, n, c = o[3], o[5], o[7]
      o[3], o[5], o[7] = { "Scarlet Praetorian", "Scarlet Other", "Scarlet Never" }, { PRAETORIAN, 1, 2 }, { 100, 45, 0 }
      x = info()
      T.eq(#x.rows, 2, "a mob that never drops it is still left out")
      T.ok(x.rows[1].rate == nil and x.rows[2].rate == 45, "the unproven one has no rate, the other keeps its own")
      T.ok(x.text:find("45%", 1, true) and x.text:find("no rate yet", 1, true) and not x.text:find("100%", 1, true), "in words: " .. x.text)
      o[3], o[5], o[7] = m, n, c
      -- the ones seen in play are the generator's own list
      local f = io.open("tools/objectives/rates.json")
      local txt = f:read("*a"); f:close()
      local want, have = {}, {}
      for id, ch in txt:gmatch('"(%d+)":%s*{[^}]-"chance":%s*(%d+)') do if tonumber(ch) >= 100 then want[#want + 1] = id end end
      for id in pairs(RG.DROP_SEEN_SURE) do have[#have + 1] = tostring(id) end
      table.sort(want); table.sort(have)
      T.eq(table.concat(have, " "), table.concat(want, " "), "RG.DROP_SEEN_SURE is rates.json's 100s")
    end,
  },
  {
    name = "step-view-ah-price",
    about = "an objective's item that can be bought on the Auction House says AH, with what the ones still to get cost there; a quest item doesn't",
    race = "Human", class = "MAGE", level = 12,
    run = function(T)
      T.RG.SetRouteMode("log", true)
      T.Wd.state.done[36] = true
      T.ok(T.accept(38), "Westfall Stew accepted")
      T.go(T.Wd.objectiveSpot(38))
      local eye
      for _, l in ipairs(T.RG.QuestObjectiveLines(38)) do if l.label == "Murloc Eye" then eye = l end end
      T.ok(eye and eye.item == 730, "the Murloc Eye line knows its item (" .. tostring(eye and eye.item) .. ")")
      T.RG.QuestItemOnAH(38, 730); T.step(1)   -- (the item's info arrives a moment after it's asked for, as in the game)
      T.ok(T.RG.QuestItemOnAH(38, 730), "Murloc Eye can be bought on the Auction House")
      local found = false
      for _, id in ipairs(T.RG.ScanIDs()) do if id == 730 then found = true end end
      T.ok(found, "opening the Auction House checks its price")
      -- no price yet: the tag alone
      T.RG.Objective(true); T.RG.RefreshStepView(); T.step(1)
      local f = T.W.G.WaypathStepView
      T.ok(f and f:IsShown(), "the current step is on screen")
      if not (f and f:IsShown()) then return end
      local all = texts(T, f)
      T.ok(all:find("\nAH  no price yet", 1, true), "no price yet: a line of its own says so")
      T.ok(all:find("\n0/" .. tostring(eye and eye.need), 1, true), "the count stays alone on the objective's line")
      -- a price: what the ones still to get cost, the price of one in the tooltip
      local now = T.W.G.time(); T.RG.db.prices[730] = { price = 2500, t = now, seen = now }
      T.RG.RefreshStepView(); T.step(1)
      all = texts(T, f)
      local left = (eye and eye.need or 0) - (eye and eye.have or 0)
      local cost = T.RG.MoneyShort(2500 * left):gsub("|T.-|t", "")
      T.ok(all:find("\nAH  " .. cost .. (left > 1 and (" for " .. left) or ""), 1, true), "the cost of the " .. left .. " still to get (" .. cost .. ")")
      -- folded: no Auction House lines
      T.RG.db.trackerCollapsed = true; T.RG.RefreshTracker(); T.step(1)
      T.ok(not texts(T, f):find("\nAH  ", 1, true), "folded, the card has no Auction House lines")
      T.RG.db.trackerCollapsed = nil; T.RG.RefreshTracker(); T.step(1)
      local tip = {}
      for _, r in ipairs(f.tipRows or {}) do tip[#tip + 1] = r[1] .. " " .. tostring(r[2] or "") end
      tip = table.concat(tip, "\n")
      T.ok(tip:find("On the Auction House", 1, true) and tip:find(left .. " Murloc Eye", 1, true) and tip:find("each", 1, true),
        "the tooltip has the price of one")
      -- a quest item (Patrolling Westfall's Gnoll Paw) never says AH
      T.ok(T.accept(102), "Patrolling Westfall accepted")
      for _, l in ipairs(T.RG.QuestObjectiveLines(102)) do
        T.RG.QuestItemOnAH(102, l.item); T.step(1)
        T.ok(l.item and not T.RG.QuestItemOnAH(102, l.item), tostring(l.label) .. " (" .. tostring(l.item) .. ") isn't on the Auction House")
      end
    end,
  },
  {
    name = "step-view-ah-bring",
    about = "what a quest has you bring that nothing drops (The Ectoplasmic Distiller's converter, essences and oil) says AH; its Volcanic Ash doesn't",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      T.Wd.state.done[8922], T.Wd.state.done[8923] = true, true
      T.ok(T.accept(8921), "The Ectoplasmic Distiller accepted")
      -- (the fake quest log lists only the quest data's objectives, Volcanic Ash: the bring items are asked by their IDs)
      local ITEMS = { [16006] = "Delicate Arcanite Converter", [16203] = "Greater Eternal Essence", [13423] = "Stonescale Oil", [22338] = "Volcanic Ash" }
      for id in pairs(ITEMS) do T.RG.QuestItemOnAH(8921, id) end
      T.step(1)   -- (the items' info arrives a moment after it's asked for)
      local scan = {}
      for _, id in ipairs(T.RG.ScanIDs()) do scan[id] = true end
      for id, name in pairs(ITEMS) do
        local want = id ~= 22338
        T.ok(T.RG.QuestItemOnAH(8921, id) == want, name .. (want and " can" or " can't") .. " be bought on the Auction House")
        T.ok((scan[id] or false) == want, name .. (want and " is" or " isn't") .. " checked when the Auction House opens")
      end
      local ash
      for _, l in ipairs(T.RG.QuestObjectiveLines(8921)) do if l.label == "Volcanic Ash" then ash = l end end
      T.ok(ash and ash.item == 22338, "the Volcanic Ash line knows its item")
    end,
  },
  {
    name = "guide-card-is-a-listed-step",
    ranking = true,   -- (the zone ranking's own guide: without the planned order of zones, RG.TRY.list)
    about = "the ordered guide plans its whole zone: the current step is one of the steps the tracker lists, and a quest of your log right where you stand is it, whichever route step it's from",
    race = "Human", class = "MAGE", level = 12,
    run = function(T)
      local RG = T.RG
      RG.SetRouteMode("guide", true)
      T.accept(102)   -- Patrolling Westfall: in your log, its gnolls right here
      T.go(T.Wd.objectiveSpot(102))
      RG.ForgetNextStep(); local obj = RG.Objective(true); T.step(1)
      local r = RG.CurrentRouteEntry()
      T.eq(r and r.zone, "Westfall", "the guide is on the zone you stand in")
      if not (obj and r) then return end
      local listed = false
      for _, st in ipairs((RG.GuidePlan() or {}).stops or {}) do if st == obj.stop then listed = true end end
      T.ok(listed, "the current step (" .. tostring(obj.qtitle or obj.text) .. ") is one of the plan's stops, which the tracker lists")
      T.eq(obj.id, 102, "and it's the quest whose gnolls you're standing among")
      -- (step by step, RG.TRY.wide off, it's a quest of the route step the tracker highlights)
      RG.TRY.wide = nil; RG.TryChanged(); T.step(1)
      RG.ForgetNextStep(); obj = RG.Objective(true); T.step(1)
      local cur = RG.NextStep(r)
      local ids = {}
      for _, l in ipairs(cur and RG.StepQuestLines(r, cur) or {}) do ids[l.id] = true end
      local onStep = obj and ((obj.id and ids[obj.id]) or (obj.kind == "route" and obj.key:find("#" .. tostring(cur) .. "$")))
      T.ok(onStep, "without the whole-zone rule, the current step (" .. tostring(obj and (obj.qtitle or obj.text)) .. ") belongs to the highlighted step " .. tostring(cur))
    end,
  },
  {
    name = "guide-skip-always-moves-on",
    about = "the ordered guide: Skip always moves the current step on, even when the stop is all that's left of the route step (then the route step is skipped, and /wp undo brings it back)",
    race = "Orc", class = "WARRIOR", level = 1,
    run = function(T)
      local RG = T.RG
      RG.SetRouteMode("guide", true)
      T.step(2)
      local moved = 0
      for i = 1, 4 do
        RG.ForgetNextStep()
        local before = RG.Objective(true)
        if not before then break end
        RG.StepViewSkip(); T.step(1)
        local after = RG.Objective(true)
        if T.ok(not after or after.key ~= before.key, "skip " .. i .. " moves on from " .. tostring(before.qtitle or before.text) .. " (now " .. tostring(after and (after.qtitle or after.text)) .. ")") then moved = moved + 1 end
      end
      T.ok(moved >= 2, "it moved on each time (" .. moved .. ")")
    end,
  },
  {
    name = "skip-moves-on-when-on-the-way",
    about = "Skip on the nearer of two stops makes the other the current step and puts the skipped one last, in Zone Quests and in the Ordered Guide (the plan looks at the whole trip, and the skipped stop used to come straight back when it was on the way)",
    race = "Orc", class = "WARRIOR", level = 1,
    run = function(T)
      local RG = T.RG
      for _, mode in ipairs({ "zone", "guide" }) do
        RG.GuideReset(); RG.SetRouteMode(mode, true); T.step(2)
        RG.ForgetNextStep()
        local before = RG.Objective(true)
        local stops = (RG.GuidePlan() or {}).stops or {}
        T.ok(before and before.stop and #stops >= 2, mode .. ": a fresh Orc has two stops or more (" .. #stops .. "), the first " .. tostring(before and before.text))
        if not (before and before.stop and #stops >= 2) then return end
        local skippedKey = before.stop.key
        RG.SkipStop(before.stop)
        local after = RG.Objective(true)
        T.ok(after and after.key ~= before.key, mode .. ": after Skip the current step is another (" .. tostring(after and after.text) .. ")")
        stops = (RG.GuidePlan() or {}).stops or {}
        T.eq(stops[#stops] and stops[#stops].key, skippedKey, mode .. ": and the skipped stop is the last")
      end
    end,
  },
  {
    name = "step-view-skip",
    about = "the current step's Skip moves on from it",
    race = "Human", class = "MAGE", level = 12,
    run = function(T)
      T.accept(102)   -- Patrolling Westfall (the guide's step has more to do besides)
      T.go(T.Wd.objectiveSpot(102))
      T.RG.Objective(true); T.RG.RefreshStepView(); T.step(1)
      local f = T.W.G.WaypathStepView
      T.ok(f and f.skip and f.skip:IsShown(), "there's a Skip button")
      local before = T.RG.Objective(true)
      T.ok(before and before.stop, "the view is on a stop (" .. tostring(before and before.qtitle) .. ")")
      T.RG.StepViewSkip(); T.step(1)
      local after = T.RG.Objective(true)
      T.ok(not after or after.key ~= before.key, "after Skip it's on something else (" .. tostring(after and after.text) .. ")")
    end,
  },
  {
    name = "step-view-object-picture",
    about = "a quest picked up from or handed in at an object (A half-eaten body) shows that object's model; one whose look isn't known, an icon for its kind",
    race = "Human", class = "MAGE", level = 10,
    run = function(T)
      local RG = T.RG
      local look = RG.StepLookFor({}, { id = 37, act = "turnin" })   -- Find the Lost Guards: handed in at A half-eaten body
      T.ok(look and look.file and look.file > 0 and not look.npc, "handed in at an object: its model file (" .. tostring(look and look.file) .. ")")
      T.eq(look and look.name, "A half-eaten body", "named after the object")
      look = RG.StepLookFor({}, { id = 45, act = "pickup" })        -- Discover Rolf's Fate: starts from A half-eaten body
      T.ok(look and look.file and look.file > 0, "picked up from an object: its model file")
      -- an object no open data knows the look of: the icon for its kind
      RG.OBJ_LOOK[55] = { 0, 3 }
      look = RG.StepLookFor({}, { id = 37, act = "turnin" })
      T.ok(look and not look.file and look.icon == "Interface\\Icons\\INV_Box_01", "no model known: a chest's icon (" .. tostring(look and look.icon) .. ")")
      RG.OBJ_LOOK[55] = { 0, -1 }
      look = RG.StepLookFor({}, { id = 37, act = "turnin" })
      T.ok(look and look.icon and look.icon ~= "", "not even its kind known: the generic icon")
    end,
  },
  {
    name = "step-view-note-at-hand-in",
    about = "the card's orange note is how to do the quest: gone at the hand-in, unless it's about whoever takes it (Franclorn, only a ghost sees him)",
    race = "Orc", class = "WARRIOR", level = 57,
    run = function(T)
      local RG = T.RG
      RG.SetRouteMode("log", true)
      local f
      local function card(id)
        local d = RG.QDATA[id]
        T.go(d.e)
        RG.Follow({ d.e[1], d.e[2], d.e[3], d.e[4] }, { id = id, act = "turnin" })   -- (picked on the tracker: the hand-in heads the step)
        RG.Objective(true); RG.RefreshStepView(); T.step(1)
        f = T.W.G.WaypathStepView
        local o = RG.Objective(true)
        return o, f and f:IsShown() and texts(T, f) or ""
      end
      -- The Flame's Casing, done: the note about the elite camp has nothing to say at the hand-in
      local casing = RG.QuestNote(3452)
      if T.ok(casing and casing.n, "The Flame's Casing has a note") then
        for _, id in ipairs({ 3441, 3442, 3443 }) do T.complete(id) end   -- (the quests before it)
        T.ok(T.accept(3452), "The Flame's Casing accepted"); T.work(3452); T.step(1)
        local o, all = card(3452)
        T.ok(o and o.stop and o.stop.items[1].act == "turnin", "the step is its hand-in (" .. tostring(o and o.text) .. ")")
        T.ok(not all:find(casing.n, 1, true), "and its note isn't on the card")
        T.handIn(3452)
      end
      -- Dark Iron Legacy: handed in to Franclorn, whom only a ghost sees: the note stays
      local legacy = RG.QuestNote(3801)
      T.accept(3801); T.step(1)
      local o, all = card(3801)
      T.ok(o and o.stop and o.stop.items[1].act == "turnin", "Dark Iron Legacy's step is its hand-in (" .. tostring(o and o.text) .. ")")
      T.ok(legacy and all:find("only see him while you're dead", 1, true), "and the note about Franclorn stays on the card")
    end,
  },
}
