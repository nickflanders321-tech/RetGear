-- Quest chains on the way to a piece of gear (GearChain.lua). Going for Tier 0.5, the tracker's Gear Guide lists the
-- set's pieces in the order its 29-quest chain hands them out and says what to do now: pick up the chain's next quest,
-- each of its objectives (a Tier 0 piece it wants: where that comes from), hand it in. A left click on a piece is the
-- arrow there; a right click opens the Tier Sets tab. The user's report, 2026-12-04: "Why are both clicks opening the
-- set tab. The left click should be leading you to the quest. If these quests have to be completed in certain orders
-- then this should be guiding you through it appropriately" (then, of the options: the chain's order, every objective).
-- And 2026-12-05, going for Pre-raid: five Tier 0.5 pieces all read "Collect · Delicate Arcanite Converter 0/1" and a
-- click went to Mux, who takes the quest in. Of the options: each piece's line names the quest to do now ("Quest 3 of
-- 29 · The Ectoplasmic Distiller"), the card above says what to do for it, and something a quest has you buy points at
-- the Auction House (or the vendor that sells it).
local MOKVAR = { 1454, 35.0, 38.3 }          -- WoW Forever's Mokvar, Orgrimmar
local MUX = { 1446, 52.5, 27.2 }             -- Mux Manascrambler, Gadgetzan
local STRATHOLME = { 1423, 26.5, 10.4 }      -- Stratholme's entrance (the Baron's side)
local THUNDERHEART = { 1418, 3.3, 48.3 }     -- Thunderheart, Kargath (Badlands)
local EARNEST = 84157       -- An Earnest Proposition, a Horde Mage's (WoW Forever's own)
local DEVICE = 8923         -- A Supernatural Device
local DISTILLER = 8921      -- The Ectoplasmic Distiller
local SAVING = 84205        -- Saving the Best for Last, a Horde Mage's
local DISHARMONY = 3906     -- Disharmony of Flame, the first quest on the Horde's way to The Princess Saved?
local PRINCESS = 4004       -- The Princess Saved? (Eye of Orgrimmar)
local CONVERTER, ESSENCE, OIL = 16006, 16203, 13423   -- what The Ectoplasmic Distiller has you bring

local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
-- the tracker's line whose text matches, as the button it is
local function line(T, pat)
  local tr = T.G.WaypathTracker
  for _, b in pairs(tr and tr.rowList or {}) do
    if b:IsShown() and b.text and clean(b.text:GetText()):find(pat, 1, true) then return b end
  end
end
local function click(T, b, btn) local fn = b and b:GetScript("OnClick"); if fn then fn(b, btn or "LeftButton") end; T.step(0.5) end
local function gearView(T, goal)
  local RG = T.RG
  RG.SetGearGoal(goal or "tier:Tier 0.5")
  RG.SetTrackerView("gear")
  RG.GearErrandsReset(); RG.RefreshTracker(); T.step(1)
end
local function errands(T) T.RG.GearErrandsReset(); return (T.RG.GearErrands()) end
local function slots(list)
  local out = {}
  for i, e in ipairs(list) do out[i] = tostring(e.slot) end
  return table.concat(out, " ")
end
local function broke(T)
  local e = T.RG.db.errors and T.RG.db.errors[1]
  return e and tostring(e.msg) or nil
end
local function logEntry(T, id)
  for _, e in ipairs(T.Wd.state.log or {}) do if e.id == id then return e end end
end
-- the set's piece for a slot (the chain's own: its first for the slot)
local function pieceFor(T, slot)
  local set = T.RG.GoalTierSet("Tier 0.5")
  for _, id in ipairs(set and set.ids or {}) do
    if (T.RG.GoalSlotsFor(id) or {})[1] == slot then return id end
  end
end
-- put on the set's pieces in your bags (a hand-in's reward, as you would: the tracker counts a piece you have as done)
local function equipRewards(T)
  local goal = T.RG.GearGoalInfo()
  for _, t in pairs(goal and goal.targets or {}) do
    if t.have == "bags" then T.equip(t.id) end
  end
  T.RG.GearErrandsReset()
end
-- what an errand's card says to do: "Buy · Delicate Arcanite Converter  0/1"
local function step(e) return e and e.step and (tostring(e.step.verb) .. " · " .. tostring(e.step.what)) or "no step" end
local function where(wp) return wp and (tostring(wp[1]) .. " " .. tostring(wp[2]) .. "," .. tostring(wp[3])) or "no arrow" end

-- The game's quest log lists what a quest has you bring (Objectives.lua's br) as objectives of their own, before the
-- rest, counted from your bags, and the quest isn't complete without them: as the user's log showed The Ectoplasmic
-- Distiller ("0/1 Delicate Arcanite Converter, 0/4 Greater Eternal Essence, 0/10 Stonescale Oil, 0/25 Volcanic Ash").
-- The simulated world has only the rest.
local function realLog(T)
  local RG = T.RG
  local QL = T.W.apis.C_QuestLog
  local get, isComplete = QL.GetQuestObjectives, QL.IsComplete
  local function brought(id)
    local out, seen = {}, {}
    for _, b in ipairs((RG.QDATA[id] or {}).br or {}) do
      if not seen[b[1]] then
        seen[b[1]] = true
        local have = math.min(b[2], RG.ItemCount(b[1]))
        out[#out + 1] = { text = string.format("%s: %d/%d", RG.ItemInfo(b[1]) or ("item " .. b[1]), have, b[2]), type = "item",
          finished = have >= b[2], numFulfilled = have, numRequired = b[2] }
      end
    end
    return out
  end
  QL.GetQuestObjectives = function(id)
    local rest = get(id) or {}
    if not QL.IsOnQuest(id) then return rest end
    local out = brought(id)
    for _, o in ipairs(rest) do out[#out + 1] = o end
    return out
  end
  QL.IsComplete = function(id)
    if not isComplete(id) then return false end
    for _, o in ipairs(brought(id)) do if not o.finished then return false end end
    return true
  end
end

-- the whole chain, quest by quest: before you take each one the tracker's first piece names it and says to pick it up,
-- in your log it says what to do for it (what it has you buy: the Auction House or a vendor), done it says to hand it
-- in, and every time the arrow has somewhere to go
local function walkChain(T)
  local RG = T.RG
  realLog(T)
  gearView(T)
  local ch = RG.T05Chain()
  T.ok(ch and ch.total == 29 and ch.done == 0, "the chain is 29 quests, none done (" .. tostring(ch and ch.total) .. ")")
  local miss = {}
  local function say(i, what, e) miss[#miss + 1] = i .. " " .. what .. ": " .. tostring(e and e.chip) .. " | " .. tostring(e and e.verb) .. " · " .. tostring(e and e.place) .. " | " .. step(e) .. ((e and e.wp) and "" or " (no arrow)") end
  for i, id in ipairs(ch and ch.ids or {}) do
    local d = RG.QDATA[id]
    local name = d.n
    local label = "Quest " .. i .. " of 29"
    local function names(e) return e and e.chip == label and e.verb == label and e.place == name end
    local e = errands(T)[1]
    if not (names(e) and e.step and e.step.verb == "Pick up" and e.step.what == name and e.wp) then say(i, "pick up " .. name, e) end
    local ok, why = T.accept(id)
    if not ok then miss[#miss + 1] = i .. " couldn't take " .. name .. ": " .. tostring(why); break end
    e = errands(T)[1]
    if not (names(e) and e.step and e.step.verb ~= "Pick up" and e.wp) then say(i, "in the log, " .. name, e) end
    -- (what it has you bring that nothing drops: bought, as you would)
    if d.br then
      if not (e and e.step and e.step.verb == "Buy") then say(i, "buy what " .. name .. " wants", e) end
      for _, b in ipairs(d.br) do if RG.ItemCount(b[1]) < b[2] then T.give(b[1], b[2] - RG.ItemCount(b[1])) end end
    end
    T.work(id)
    e = errands(T)[1]
    if not (names(e) and e.step and e.step.verb == "Hand in" and e.step.what == name and e.wp) then say(i, "hand in " .. name, e) end
    local ok2, why2 = T.handIn(id)
    if not ok2 then miss[#miss + 1] = i .. " couldn't hand in " .. name .. ": " .. tostring(why2); break end
    equipRewards(T)
  end
  T.eq(table.concat(miss, "\n"), "", "every step of the chain says what to do, with an arrow")
  ch = RG.T05Chain()
  T.ok(ch and ch.done == 29 and not ch.next, "the whole chain handed in")
  local e = errands(T)[1]
  T.eq(e and e.verb, "Handed in", "a piece the chain gave that you don't have any more: its quest is handed in")
  T.eq(broke(T), nil, "no error")
end

-- the first piece on the tracker's list that the chain's quest 3 is for
local function distillerPiece(T)
  for _, e in ipairs(errands(T)) do if e.chip == "Quest 3 of 29" then return e end end
end

return {
  {
    name = "gearchain-order",
    about = "going for Tier 0.5: its eight pieces in the chain's order (wrist; hands, waist; shoulder, legs, feet; head, chest); the first names the chain's quest to do now (the card says to pick up An Earnest Proposition from Mokvar, and what it wants), the rest which quest of the chain gives them; the tracker lists the chain's quests: a left click on any is the arrow to Mokvar, a right click the Tier Sets tab",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      gearView(T)
      local list = errands(T)
      T.eq(slots(list), "9 10 6 3 7 8 1 5", "the pieces in the order the chain hands them out")
      local e1, e2 = list[1], list[2]
      T.eq(e1 and e1.verb, "Quest 1 of 29", "the first: the chain's quest to do now")
      T.eq(e1 and e1.place, "An Earnest Proposition", "the chain's first quest")
      T.eq(step(e1), "Pick up · An Earnest Proposition", "what to do for it: pick it up")
      T.eq(e1 and e1.chip, "Quest 1 of 29", "the card's label: where you are in the chain")
      T.ok(e1 and T.near(e1.wp, MOKVAR), "the arrow goes to Mokvar")
      T.eq(e1 and e1.note, "Bring Magister's Bindings", "and the card says what the hand-in wants")
      T.eq(e2 and e2.verb, "Quest 8 of 29", "the next piece: which quest of the chain gives it")
      T.eq(e2 and e2.place, "Just Compensation", "Just Compensation")
      T.ok(e2 and T.near(e2.wp, MOKVAR), "and it points at the chain's next step too")
      local last = list[#list]
      T.eq(last and last.verb, "Quest 29 of 29", "the head and chest come last")
      T.eq(last and last.place, "Saving the Best for Last", "from Saving the Best for Last")
      local f = RG.GearFocus()
      T.eq(f and f.verb, "Quest 1 of 29", "the card's label")
      T.eq(f and f.note, "Bring Magister's Bindings", "and its line under the item")
      T.eq(clean(f and f.line), "Pick up  ·  An Earnest Proposition", "its line: what to do now")
      T.ok(e1 and clean(e1.tip):find("Now:  Pick up An Earnest Proposition from Mokvar", 1, true), "the tooltip says what to do now: " .. clean(e1 and e1.tip))
      T.ok(e1 and clean(e1.tip):find("Click: arrow on / off", 1, true), "the tooltip says a click is the arrow")
      T.ok(e1 and clean(e1.tip):find("Right-click: the Tier Sets tab", 1, true), "and a right click the Tier Sets tab")
      -- the tracker itself: the chain's quests, not the pieces
      T.ok(line(T, "Quest 8 of 29") == nil, "no row a piece")
      RG.ClearWaypoint()
      local b = line(T, "A Supernatural Device")
      T.ok(b ~= nil, "the chain's second quest has its line")
      T.ok(b and not clean(b.text:GetText()):find("\n", 1, true), "with no piece under it: it gives none")
      click(T, b, "LeftButton")
      T.ok(T.near(T.arrow(), MOKVAR), "a left click on a later quest is the arrow to the step you're at (" .. where(T.arrow()) .. ")")
      T.ok(RG.GearFocus().quest.name == "An Earnest Proposition", "and the step stays the quest you're on")
      T.ok(RG.UIState.tab ~= "tiers", "and doesn't open the Tier Sets tab")
      click(T, line(T, "A Supernatural Device"), "RightButton")
      T.eq(RG.UIState.tab, "tiers", "a right click opens the Tier Sets tab")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "gearchain-progress",
    about = "two quests of the chain handed in and the wrist worn: the gloves lead, naming The Ectoplasmic Distiller (quest 3 of 29) to pick up from Mux in Gadgetzan; in your log, with the game's objectives: the Auction House for the three things it has you buy, one after another, then its Volcanic Ash, then back to Mux to hand it in; the line names the quest all along and the card says each step",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      realLog(T)
      local wrist = pieceFor(T, 9)
      RG.RequestItem(wrist); T.step(1)
      T.Wd.state.done[EARNEST], T.Wd.state.done[DEVICE] = true, true
      T.give(wrist); T.equip(wrist)
      T.eq(T.Inv.equip[9], wrist, "the wrist is worn")
      gearView(T)
      local list = errands(T)
      T.eq(slots(list), "10 6 3 7 8 1 5", "seven pieces left, the hands and waist first")
      local e1 = list[1]
      T.eq(e1 and e1.chip, "Quest 3 of 29", "quest 3 of 29")
      T.eq(e1 and e1.verb, "Quest 3 of 29", "the line: quest 3 of 29")
      T.eq(e1 and e1.place, "The Ectoplasmic Distiller", "The Ectoplasmic Distiller")
      T.eq(step(e1), "Pick up · The Ectoplasmic Distiller", "the card: pick it up")
      T.ok(e1 and T.near(e1.wp, MUX), "from Mux Manascrambler")
      T.eq(e1 and e1.note, "Then Just Compensation, quest 8 of 29", "the card says which quest gives the gloves")
      -- in your log: what it has you buy, at the Auction House
      T.accept(DISTILLER)
      T.ok(logEntry(T, DISTILLER) ~= nil, "The Ectoplasmic Distiller is in the log")
      local ah = RG.GearNearestAH()
      e1 = errands(T)[1]
      T.eq(e1 and e1.verb, "Quest 3 of 29", "in your log, the line still names the quest")
      T.eq(e1 and e1.place, "The Ectoplasmic Distiller", "The Ectoplasmic Distiller")
      T.eq(step(e1), "Buy · Delicate Arcanite Converter  0/1", "the card: buy the Delicate Arcanite Converter")
      T.ok(ah and e1 and T.near(e1.wp, ah), "the arrow goes to the nearest Auction House (" .. where(e1 and e1.wp) .. ")")
      T.ok(e1 and clean(e1.tip):find("Now:  Buy Delicate Arcanite Converter  0/1 at the Auction House, Tanaris", 1, true), "the tooltip: " .. clean(e1 and e1.tip))
      local f = RG.GearFocus()
      T.eq(clean(f and f.line), "Buy  ·  Delicate Arcanite Converter  0/1", "the card's line")
      T.eq(f and f.verb, "Quest 3 of 29", "the card's label")
      T.give(CONVERTER)
      e1 = errands(T)[1]
      T.eq(step(e1), "Buy · 4 Greater Eternal Essence  0/4", "bought: the next thing to buy")
      T.ok(ah and e1 and T.near(e1.wp, ah), "at the same Auction House")
      T.give(ESSENCE, 4); T.give(OIL, 10)
      e1 = errands(T)[1]
      T.ok(e1 and e1.step and e1.step.verb == "Collect" and tostring(e1.step.what):find("Volcanic Ash", 1, true), "all three bought: its Volcanic Ash (" .. step(e1) .. ")")
      local ash = RG.QDATA[DISTILLER].o[1][4][1]
      T.ok(e1 and e1.wp and e1.wp[1] == ash[1], "the arrow goes where it is (" .. where(e1 and e1.wp) .. ")")
      T.work(DISTILLER)
      e1 = errands(T)[1]
      T.eq(step(e1), "Hand in · The Ectoplasmic Distiller", "done: hand it in")
      T.ok(e1 and T.near(e1.wp, MUX), "to Mux")
      T.eq(e1 and e1.place, "The Ectoplasmic Distiller", "the line names the quest")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "gearchain-preraid",
    about = "going for Pre-raid with the chain's quest 3, The Ectoplasmic Distiller, in your log (the user's report, 2026-12-05): the card is that quest, and every Tier 0.5 piece's line on the tracker names the quest that gives the piece, \"Quest 29 of 29 · Saving the Best for Last\" for the head (the user, 2026-12-28), not its first objective; a click is the arrow to the Auction House, where the Delicate Arcanite Converter is bought, not to Mux; the tooltip says what to do now and which quest gives the piece; the wrist, whose quest is handed in, says so",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      realLog(T)
      T.Wd.state.done[EARNEST], T.Wd.state.done[DEVICE] = true, true
      gearView(T, "pre")
      T.accept(DISTILLER)
      RG.GearErrandsReset(); RG.RefreshTracker(); T.step(1)
      local ah = RG.GearNearestAH()
      local chain, bad, wrist = {}, {}, nil
      for _, e in ipairs(errands(T)) do
        if e.chip == "Quest 3 of 29" then
          chain[#chain + 1] = e
          local hand = RG.T05HandIn(e.slot)
          if not (hand and e.verb == "Quest " .. hand.at .. " of 29" and e.place == hand.name and hand.at > 3 and ah and T.near(e.wp, ah)) then
            bad[#bad + 1] = tostring(e.plainName) .. ": " .. clean(e.line) .. " (" .. where(e.wp) .. ")"
          end
        elseif e.slot == 9 then wrist = e end
      end
      T.ok(#chain >= 4, "the Tier 0.5 pieces to get are the chain's (" .. #chain .. ")")
      T.eq(table.concat(bad, "; "), "", "each names the quest that gives it, the arrow at the Auction House")
      -- on the tracker
      local e = chain[1]
      local b = e and line(T, tostring(e.plainName))
      local text = b and clean(b.text:GetText()) or ""
      T.ok(e and text:find(e.verb, 1, true) and text:find(e.place, 1, true) and not text:find("Quest 3 of 29", 1, true) and not text:find("Arcanite", 1, true),
        "its line on the tracker names the quest that gives it: " .. text:gsub("\n", " / "))
      RG.ClearWaypoint()
      -- (not the step yet: the first click makes it the step, the next is the arrow)
      if (RG.GearErrands())[1].slot ~= e.slot then click(T, b, "LeftButton"); b = line(T, tostring(e.plainName)) end
      click(T, b, "LeftButton")
      T.ok(ah and T.near(T.arrow(), ah), "a click puts the arrow on the Auction House (" .. where(T.arrow()) .. ")")
      RG.db.gearFirst = nil; RG.GearErrandsReset()
      local tip = clean(e and e.tip)
      T.ok(tip:find("Now:  Buy Delicate Arcanite Converter  0/1 at the Auction House", 1, true), "the tooltip says what to do now")
      T.ok(tip:find("Tier 0.5 chain, quest 3 of 29: The Ectoplasmic Distiller", 1, true), "and the chain's quest")
      T.ok(tip:find("%(quest %d+%) gives this piece") ~= nil, "and which quest gives the piece: " .. tip)
      -- (the wrist's quest, An Earnest Proposition, is handed in, its piece not yours: Mokvar sells each spec's version)
      T.eq(wrist and wrist.verb, "Handed in", "the wrist: its quest handed in")
      T.ok(wrist and T.near(wrist.wp, MOKVAR), "the arrow to Mokvar, who sells it")
      -- bought and gathered: hand it in
      T.give(CONVERTER); T.give(ESSENCE, 4); T.give(OIL, 10)
      T.work(DISTILLER)
      e = distillerPiece(T)
      T.ok(e and e.place == RG.T05HandIn(e.slot).name, "the line names the quest that gives it all along")
      T.eq(step(e), "Hand in · The Ectoplasmic Distiller", "done: hand it in")
      T.ok(e and T.near(e.wp, MUX), "to Mux (" .. where(e and e.wp) .. ")")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "gearchain-quest-lines",
    about = "a piece another chain gives (the Eye of Orgrimmar, from The Princess Saved?) names the first quest of it you can take: \"Chain · Disharmony of Flame\"; taken, the card says its objective and the arrow goes there; a piece whose own quest is in your log names that quest, \"Quest · Disharmony of Flame\"",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local e = { items = { { g = { id = 12545, how = "Quest", src = "The Princess Saved? (Princess Moira Bronzebeard)", q = PRINCESS } } } }
      T.eq(RG.QuestFirst(PRINCESS), DISHARMONY, "Disharmony of Flame comes first")
      RG.GearQuestStep(e, PRINCESS, false, false)
      T.eq(e.verb, "Chain", "behind a chain")
      T.eq(e.place, "Disharmony of Flame", "its first quest you can take")
      T.eq(step(e), "Pick up · Disharmony of Flame", "the card: pick it up")
      T.ok(T.near(e.wp, THUNDERHEART), "from Thunderheart (" .. where(e.wp) .. ")")
      T.ok(tostring(e.note):find("The Princess Saved?", 1, true) ~= nil, "the card's next line: the quest that gives it (" .. tostring(e.note) .. ")")
      T.accept(DISHARMONY)
      e = { items = e.items }
      RG.GearQuestStep(e, PRINCESS, false, false)
      T.eq(e.place, "Disharmony of Flame", "taken: the line still names it")
      -- (how many the simulated log counts depends on its facts cache: the words, not the count)
      local function killsPyron(x) return x and x.step and x.step.verb == "Kill" and tostring(x.step.what):find("Overmaster Pyron", 1, true) ~= nil end
      T.ok(killsPyron(e), "the card: its objective (" .. step(e) .. ")")
      local pyron = RG.QDATA[DISHARMONY].o[1][4][1]
      T.ok(T.near(e.wp, pyron), "the arrow where Overmaster Pyron is (" .. where(e.wp) .. ")")
      T.ok(clean(e.how):find("^Kill [%d ]*Overmaster Pyron") ~= nil, "the tooltip's words: " .. clean(e.how))
      local own = { items = { { g = { id = 12545, how = "Quest", src = "Disharmony of Flame (Thunderheart)", q = DISHARMONY } } } }
      RG.GearQuestStep(own, DISHARMONY, true, true)
      T.eq(own.verb, "Quest", "its own quest in your log")
      T.eq(own.place, "Disharmony of Flame", "named")
      T.ok(killsPyron(own), "the card: its objective (" .. step(own) .. ")")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "gearchain-tier0",
    about = "An Earnest Proposition in your log with its Silithus Venom Samples collected: what's left is the Magister's Bindings it wants, and the arrow goes where that comes from (it binds when equipped: the Auction House)",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      gearView(T)
      T.accept(EARNEST)
      local entry = logEntry(T, EARNEST)
      T.ok(entry ~= nil, "An Earnest Proposition is in the log")
      for _, o in ipairs(entry and entry.objs or {}) do if o.label ~= "Magister's Bindings" then o.have = o.need end end
      local e1 = errands(T)[1]
      T.eq(e1 and e1.slot, 9, "the wrist leads")
      T.eq(e1 and e1.place, "An Earnest Proposition", "its line names the quest")
      T.eq(step(e1), "Get · Magister's Bindings", "the card: the Tier 0 piece it wants")
      local ah = RG.GearNearestAH()
      T.ok(ah and e1 and T.near(e1.wp, ah), "at the nearest Auction House")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "gearchain-walk-horde",
    about = "an Orc Mage walks Tier 0.5's whole chain, Mokvar's: at every one of its 29 quests the tracker names it and says to pick it up, then what to do for it (what it has you buy first), then to hand it in, each time with an arrow",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      -- (QuestieDB's data lists only the Alliance's Anthion's Parting Words before Bodley's Unfortunate Fate, which WoW
      -- Forever's Mokvar and Deliana both give: in this simulated game the Horde's own counts too, as in WoW Forever)
      local d = T.RG.QDATA[8960]
      if d and d.ps then d.ps[#d.ps + 1] = 84189 end
      walkChain(T)
    end,
  },
  {
    name = "gearchain-walk-alliance",
    about = "a Human Warrior walks Tier 0.5's whole chain, Deliana's, the same way",
    race = "Human", class = "WARRIOR", level = 60,
    run = walkChain,
  },
  {
    name = "gearchain-quests",
    about = "the quest the gear lists name for a Tier 0.5 piece is WoW Forever's own (Saving the Best for Last: 84205 for a Horde Mage, not Classic's 9014); one you can't take yet names the quest that gives it, and its card the chain's first; the chain's quests whose people stand inside a dungeon point at its entrance; any quest's chain is walked back to the first you can take",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local g = { id = 22065, how = "Quest", src = "Saving the Best for Last (Mokvar)", q = 9014, slot = "Head" }
      T.eq(RG.GearQuestId(g), SAVING, "Classic's quest ID gives way to WoW Forever's")
      local e = { items = { { g = g } } }
      RG.GearQuestStep(e, SAVING, false, false)
      T.eq(e.verb, "Quest 29 of 29", "a piece behind the chain: the quest that gives it")
      T.eq(e.place, "Saving the Best for Last", "by name")
      T.eq(step(e), "Pick up · An Earnest Proposition", "pick it up")
      T.eq(e.chip, "Quest 1 of 29", "numbered as the chain")
      T.ok(T.near(e.wp, MOKVAR), "the arrow to Mokvar")
      local first, n = RG.QuestFirst(8930)
      T.eq(first, EARNEST, "In Search of Anthion: An Earnest Proposition first")
      T.eq(n, 8, "eight quests before it")
      local now = RG.QuestNow(8946)
      T.ok(now and T.near(now.wp, STRATHOLME), "Proof of Life is picked up inside Stratholme: its entrance")
      now = RG.QuestNow(8949)
      local dm = RG.WAYPOINTS.dungeons["Dire Maul West"]
      T.ok(now and dm and T.near(now.wp, dm), "Falrin's Vendetta: Dire Maul West")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "gearchain-have-it-moves-on",
    about = "going for Tier 0.5, a piece you have in your bags or bank is done like one you wear: putting it on is no step, the list moves on to the next piece and the count says you have it (the user's ask, 2026-12-06: Sorcerer's Bindings in the bags were the first step, Equip now)",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local wrist = pieceFor(T, 9)
      T.ok(wrist, "the set has a wrist piece")
      if not wrist then return end
      T.give(wrist)
      gearView(T)
      local list = errands(T)
      for _, e in ipairs(list) do T.ok(e.slot ~= 9 and e.kind ~= "equip", "no step for the wrist in your bags") end
      T.eq(#list, 7, "seven pieces left")
      T.eq(list[1] and list[1].slot, 10, "the hands are first now")
      T.eq(RG.GearGoalInfo().have, 1, "the count has it")
      local box
      for _, b in ipairs(RG.GearStripBoxes()) do if b:IsShown() and b.info and b.info.slot == 9 then box = b end end
      T.ok(box and box.info.state == "bis", "its box is done")
      if box then click(T, box) end
      T.eq(T.Inv.equip[9], wrist, "a click on its box puts it on")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "gearchain-quest-card",
    about = "the Gear Guide's card on a quest step is the quest's own card (the user's pick, 2026-12-06): the chain's quest in the strip, its objectives with their progress (or who to pick it up from or hand it in to), where, and the pieces it gives in the footer, none when it gives none (the user, 2026-12-28), with no Skip; no item icon",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      realLog(T)
      local function sv() RG.RefreshStepView(); T.step(0.2); return T.G.WaypathStepView end
      local function texts(f)
        local out = {}
        for _, pr in ipairs(f.objs or {}) do
          if pr[1]:IsShown() and (pr[1]:GetText() or "") ~= "" then out[#out + 1] = clean(pr[1]:GetText()) .. (pr[2]:GetText() and ("  " .. clean(pr[2]:GetText())) or "") end
        end
        return table.concat(out, " | ")
      end
      -- quest 1 gives the wrist: "Gives"
      gearView(T)
      local f = sv()
      T.ok(f and f:IsShown(), "the card shows")
      T.eq(clean(f.title:GetText()), "An Earnest Proposition", "the strip names the chain's quest")
      T.eq(clean(f.verb:GetText()), "QUEST 1 OF 29", "the chip: where you are in the chain")
      T.ok(texts(f):find("Pick up from Mokvar", 1, true), "its line: who to pick it up from (" .. texts(f) .. ")")
      T.ok(not (f.gIcon and f.gIcon:IsShown()), "no item icon")
      local p = RG.GearFocus()
      T.ok(clean(f.foot:GetText()):find("Gives  " .. clean(p.name), 1, true), "the footer: the piece it gives (" .. clean(f.foot:GetText()) .. ")")
      -- two handed in, the wrist worn: quest 3, The Ectoplasmic Distiller, for the hands (Just Compensation gives them)
      local wrist = pieceFor(T, 9)
      RG.RequestItem(wrist); T.step(1)
      T.Wd.state.done[EARNEST], T.Wd.state.done[DEVICE] = true, true
      T.give(wrist); T.equip(wrist)
      gearView(T)
      f = sv()
      T.eq(clean(f.title:GetText()), "The Ectoplasmic Distiller", "quest 3 in the strip")
      T.ok(texts(f):find("Pick up from Mux Manascrambler", 1, true), "pick it up from Mux (" .. texts(f) .. ")")
      T.ok(not (f.foot:IsShown() and clean(f.foot:GetText()) ~= ""), "no piece in the footer: this quest gives none (" .. clean(f.foot:GetText()) .. ")")
      T.ok(not f.skip:IsShown(), "no Skip: a quest of a chain can't be skipped")
      local first = RG.GearErrands()[1].slot
      local fn = f:GetScript("OnClick"); fn(f, "RightButton"); T.step(0.5)
      T.eq(RG.GearErrands()[1].slot, first, "nor with a right click")
      T.ok(RG.GearFocus().gain == nil, "and no gain")
      -- in your log: each objective with its progress
      T.accept(DISTILLER)
      RG.GearErrandsReset(); RG.RefreshTracker(); T.step(1)
      f = sv()
      local t = texts(f)
      T.ok(t:find("Delicate Arcanite Converter", 1, true) and t:find("Volcanic Ash", 1, true), "every objective has its line (" .. t .. ")")
      T.ok(t:find("0/1", 1, true) and t:find("0/4", 1, true), "with its progress")
      T.give(CONVERTER)
      f = sv()
      T.ok(texts(f):find("1/1", 1, true), "progress read afresh (" .. texts(f) .. ")")
      T.give(ESSENCE, 4); T.give(OIL, 10)
      T.work(DISTILLER)
      RG.GearErrandsReset(); RG.RefreshTracker(); T.step(1)
      f = sv()
      T.ok(texts(f):find("Hand in to Mux Manascrambler", 1, true), "done: hand it in to Mux (" .. texts(f) .. ")")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "gearchain-quest-list",
    about = "going for Tier 0.5 the tracker lists the chain's quests left, the pieces under the quests that give them (the user, 2026-12-28: at quest 23 the Crown looked like its reward): the next six and the next one that gives a piece, a line that opens the rest; nothing done is listed",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local ch = RG.T05Chain()
      local function doneTo(n) for i = 1, n do T.Wd.state.done[ch.ids[i]] = true end end
      local function rows()
        local out = {}
        for _, b in pairs(T.G.WaypathTracker.rowList or {}) do
          if b:IsShown() and b.num and b.num:IsShown() then out[#out + 1] = tonumber(b.num:GetText()) end
        end
        table.sort(out)
        return table.concat(out, " ")
      end
      -- eight done, the first three pieces yours: 9 to 14, and 17, which gives the next pieces
      doneTo(8)
      for _, s in ipairs({ 9, 10, 6 }) do T.give(pieceFor(T, s)) end
      gearView(T)
      T.eq(rows(), "9 10 11 12 13 14 17", "the next six, and the next that gives a piece")
      local b = line(T, "Anthion's Parting Words")
      local _, lines = clean(b and b.text:GetText()):gsub("\n", "")
      T.eq(lines, 3, "with its three pieces under it")
      T.ok(line(T, "In Search of Anthion") and not line(T, "Just Compensation"), "the quests handed in aren't listed")
      click(T, line(T, "+14 more quests"))
      T.eq(rows(), "9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29", "opened: every one left")
      click(T, line(T, "Show fewer"))
      T.eq(rows(), "9 10 11 12 13 14 17", "and folded again")
      -- the user's: quest 23, the head and chest left
      doneTo(22)
      for _, s in ipairs({ 3, 7, 8 }) do T.give(pieceFor(T, s)) end
      gearView(T)
      T.eq(rows(), "23 24 25 26 27 28 29", "one more than six: all of them, no line for one")
      local cur, lastRow = clean(line(T, "More Components of Importance").text:GetText()), clean(line(T, "Saving the Best for Last").text:GetText())
      T.ok(not cur:find("\n", 1, true), "quest 23 names no piece (" .. cur .. ")")
      T.ok(lastRow:find("Head", 1, true) and lastRow:find("Chest", 1, true), "quest 29 names the head and the chest (" .. lastRow:gsub("\n", " / ") .. ")")
      T.ok(not line(T, "Quest 29 of 29"), "no row a piece")
      T.ok(not lastRow:find("BiS", 1, true), "and no BiS after a name (the user, 2026-12-28)")
      -- the last quest: the card names both pieces
      doneTo(28)
      gearView(T)
      T.eq(rows(), "29", "only the last is left")
      local p = RG.GearFocus()
      T.ok(p and p.givesText and clean(p.givesText):find(RG.ItemName(pieceFor(T, 1)), 1, true) and clean(p.givesText):find(RG.ItemName(pieceFor(T, 5)), 1, true), "the card names both pieces it gives (" .. clean(p and p.givesText) .. ")")
      -- (An older pick of a piece as the step doesn't hide the quest)
      RG.db.gearFirst = { ["tier:Tier 0.5"] = { slot = 5, id = pieceFor(T, 5) } }
      RG.GearErrandsReset()
      T.eq(RG.GearFocus().verb, "Quest 29 of 29", "a piece picked before doesn't take the step")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "gearchain-strange-request-prices",
    about = "Anthion's Strange Request in your log: each of the four things it has you bring has its Auction House line on the card, the Enchanted Leather too (the user's screenshot of 2026-12-06: no price for it, and the card sent a Horde mage in Orgrimmar to Lhara at the Darkmoon Faire's grounds in Elwynn Forest); the arrow goes to an Auction House",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local STRANGE = 8947
      local P = { [11371] = 40000, [12810] = 16294, [14342] = 725000, [15407] = 200833 }   -- (a price of one, in copper)
      realLog(T)
      gearView(T)
      local reached
      for _, id in ipairs(RG.T05Chain().ids) do
        if id == STRANGE then reached = true break end
        T.accept(id)
        for _, b in ipairs(RG.QDATA[id].br or {}) do if RG.ItemCount(b[1]) < b[2] then T.give(b[1], b[2] - RG.ItemCount(b[1])) end end
        T.work(id); T.handIn(id); equipRewards(T)
      end
      T.ok(reached, "the chain gets to Anthion's Strange Request")
      T.accept(STRANGE)
      local now = T.W.G.time()
      for id, p in pairs(P) do RG.db.prices[id] = { price = p, t = now, seen = now } end
      T.give(11371, 3)   -- (the Dark Iron Bars in your bags: done, no line)
      RG.GearErrandsReset(); RG.RefreshTracker(); T.step(1); RG.RefreshStepView(); T.step(0.2)
      local f = T.G.WaypathStepView
      T.eq(clean(f.title:GetText()), "Anthion's Strange Request", "the card: Anthion's Strange Request")
      local ah, all = {}, {}
      for _, pr in ipairs(f.objs or {}) do
        local name = pr[1]:IsShown() and clean(pr[1]:GetText()) or ""
        if name ~= "" then
          all[#all + 1] = name
          if pr[4] and pr[4]:IsShown() then ah[#ah + 1] = name .. " | " .. clean(pr[4]:GetText()) end
        end
      end
      local got = table.concat(ah, "\n")
      for _, want in ipairs({ "Enchanted Leather", "Mooncloth", "Cured Rugged Hide" }) do
        T.ok(got:find(want .. "[^\n]*| AH  %d"), want .. " has its Auction House price (" .. got .. ")")
      end
      T.eq(#ah, 3, "three AH lines: the Dark Iron Bars are in your bags (" .. table.concat(all, " / ") .. ")")
      local body = clean(f.body:GetText())
      T.ok(not body:find("Lhara", 1, true) and not body:find("Elwynn", 1, true), "not sent to Lhara in Elwynn Forest (" .. body .. ")")
      -- (the nearest Auction House to where you are: from Anthion's hand-in in the Eastern Plaguelands, Undercity's)
      local e = errands(T)[1]
      local atAH = false
      for _, a in ipairs(RG.AUCTIONEERS or {}) do if e and e.wp and T.near(e.wp, a) then atAH = true end end
      T.ok(atAH and e.wp[1] ~= 1429, "the arrow goes to an Auction House, not Elwynn Forest (" .. where(e and e.wp) .. ")")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "gearchain-ghost-revealer",
    about = "a card whose picture is Anthion Harmon (or Bodley), whom only the Extra-Dimensional Ghost Revealer shows you: the item as a small button in the model's bottom-right corner (the user's pick, 2026-12-06), the model and his name kept, its tooltip says what it's for; no button without the item in your bags",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local PROOF, REVEALER = 8946, 22115   -- Proof of Life (hand in to Anthion Harmon); the Ghost Revealer
      realLog(T)
      gearView(T)
      -- the chain up to Proof of Life's hand-in (quest 11 of 29)
      local ch = RG.T05Chain()
      local reached
      for _, id in ipairs(ch and ch.ids or {}) do
        T.accept(id)
        for _, b in ipairs(RG.QDATA[id].br or {}) do if RG.ItemCount(b[1]) < b[2] then T.give(b[1], b[2] - RG.ItemCount(b[1])) end end
        T.work(id)
        if id == PROOF then reached = true break end
        T.handIn(id); equipRewards(T)
      end
      T.ok(reached, "the chain gets to Proof of Life")
      if RG.ItemCount(REVEALER) > 0 then T.Inv.remove(REVEALER, RG.ItemCount(REVEALER)) end
      local function sv() RG.GearErrandsReset(); RG.RefreshTracker(); T.step(1); RG.RefreshStepView(); T.step(0.2); return T.G.WaypathStepView end
      local f = sv()
      T.eq(clean(f.title:GetText()), "Proof of Life", "the card: Proof of Life")
      T.eq(clean(f.picName:GetText()), "Anthion Harmon", "his picture")
      local b = RG.TrackerCardButton()
      T.ok(not (b and b:IsShown()), "no Ghost Revealer in your bags: no button")
      -- with it
      T.give(REVEALER)
      f = sv()
      b = RG.TrackerCardButton()
      T.ok(b and b:IsShown(), "the Ghost Revealer in your bags: its button shows")
      if not (b and b:IsShown()) then return end
      T.eq(b:GetAttribute("type"), "item", "a click uses an item")
      T.eq(b:GetAttribute("item"), "Extra-Dimensional Ghost Revealer", "the Ghost Revealer")
      T.ok(f.pic:IsShown(), "the model stays")
      T.eq(clean(f.picName:GetText()), "Anthion Harmon", "and his name under it (not \"Use: ...\")")
      -- in the picture's bottom-right corner: the panel is at the card's (8, -y), the card at the tracker's (8, -headH)
      -- (the fake API keeps SetPoint's arguments as given: ("TOPLEFT", 8, -35) has no frame in it)
      local function at(fr)
        local p, a, r, x, y = fr:GetPoint(1)
        if type(a) == "number" then return p, nil, a, r end
        if type(r) == "number" then return p, a, r, x end
        return p, a, x, y
      end
      local _, _, fx, fy = at(f)
      local _, _, px, py = at(f.pic)
      local left, top = fx + px, fy + py
      local pw, ph = f.pic:GetWidth(), f.pic:GetHeight()
      local point, rel, bx, by = at(b)
      local bw, bh = b:GetWidth(), b:GetHeight()
      T.ok(point == "TOPLEFT" and rel == T.G.WaypathTracker, "placed from the tracker's top-left (" .. tostring(point) .. ")")
      T.ok(bw < pw / 2 and bh < ph / 2, "small: the model shows around it (" .. bw .. "x" .. bh .. ")")
      T.ok(bx >= left and bx + bw <= left + pw and by <= top and by - bh >= top - ph,
        "inside the picture's panel (button " .. bx .. "," .. by .. ", panel " .. left .. "," .. top .. " " .. pw .. "x" .. ph .. ")")
      T.ok((left + pw) - (bx + bw) <= 6 and (by - bh) - (top - ph) <= 6, "in its bottom-right corner")
      -- its tooltip says what it's for
      b:GetScript("OnEnter")(b)
      local tip = {}
      for i = 1, T.G.GameTooltip:NumLines() do
        local l = T.G["GameTooltipTextLeft" .. i]
        tip[#tip + 1] = clean(l and l:GetText())
      end
      b:GetScript("OnLeave")(b)
      T.ok(table.concat(tip, "\n"):find("Click: use it to see Anthion Harmon", 1, true), "its tooltip: use it to see Anthion (" .. table.concat(tip, " | ") .. ")")
      -- gone from your bags: the button goes
      T.Inv.remove(REVEALER, 1)
      f = sv()
      b = RG.TrackerCardButton()
      T.ok(not b:IsShown(), "used up or banked: no button")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "gearchain-summon-where",
    about = "a quest that has you summon a ghost with the Brazier of Beckoning says which room to use it in, on the step card (the user, 2026-12-28)",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      realLog(T)
      -- (every one of the chain's nine: who to kill first, whose room it is, who appears)
      for id, w in pairs({ [8968] = { "Dathrohan", "Jarien and Sothos" }, [8991] = { "Dathrohan", "Jarien and Sothos" }, [8966] = { "Voone", "Mor Grayhoof" },
        [8989] = { "Voone", "Mor Grayhoof" }, [8967] = { "Alzzin", "Isalien" }, [8990] = { "Alzzin", "Isalien" }, [8969] = { "Ras Frostwhisper", "Kormok" },
        [8992] = { "Ras Frostwhisper", "Kormok" }, [8995] = { "The Beast", "Lord Valthalak" } }) do
        local n = (RG.QuestNote(id) or {}).n or ""
        T.ok(n:find(w[1], 1, true) and n:find(w[2], 1, true) and n:find("use the Brazier of Beckoning in", 1, true), id .. ": " .. n)
        for _, o in ipairs(RG.QDATA[id] and RG.QDATA[id].o or {}) do
          if o[1] == "k" then T.ok(n:find(o[2], 1, true), id .. " names what it has you kill, " .. o[2]) end
        end
      end
      -- the Mage's own, on the Gear Guide's card
      for id = 8905, 8990 do if RG.QDATA[id] then T.Wd.state.done[id] = true end end
      T.accept(8991)
      gearView(T)
      RG.GearErrandsReset(); RG.RefreshTracker(); T.step(1); RG.RefreshStepView(); T.step(0.2)
      local f = T.G.WaypathStepView
      T.eq(clean(f.title:GetText()), "The Right Piece of Lord Valthalak's Amulet", "the card is the quest's")
      T.ok(clean(f.body:GetText()):find("Brazier of Beckoning in his room", 1, true), "and says where to summon them (" .. clean(f.body:GetText()) .. ")")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "gearchain-amulet-pieces",
    about = "The Right Piece of Lord Valthalak's Amulet wants the whole amulet (the user's report, 2026-12-29): with the ghosts dead the card says to combine the three pieces, not to use the brazier again, names a piece that's missing, and its button is the Right Piece",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local Q, RIGHT, LEFT, TOP, WHOLE = 8991, 22046, 21984, 22047, 22048
      local QL = T.W.apis.C_QuestLog
      local get, complete = QL.GetQuestObjectives, QL.IsComplete
      local killed = false
      QL.GetQuestObjectives = function(id)
        if id ~= Q or not QL.IsOnQuest(id) then return get(id) end
        local n, h = killed and 1 or 0, math.min(1, RG.ItemCount(WHOLE))
        return { { text = "Jarien slain: " .. n .. "/1", type = "monster", finished = killed, numFulfilled = n, numRequired = 1 },
          { text = "Sothos slain: " .. n .. "/1", type = "monster", finished = killed, numFulfilled = n, numRequired = 1 },
          { text = "Lord Valthalak's Amulet: " .. h .. "/1", type = "item", finished = h > 0, numFulfilled = h, numRequired = 1 } }
      end
      QL.IsComplete = function(id) if id == Q then return killed and RG.ItemCount(WHOLE) > 0 end return complete(id) end
      for id = 8905, 8990 do if RG.QDATA[id] then T.Wd.state.done[id] = true end end
      T.accept(Q)
      gearView(T)
      local f = T.G.WaypathStepView
      local function look() T.W.fire("QUEST_LOG_UPDATE"); T.step(4); return clean(f.objs[3][1]:GetText()), clean(f.body:GetText()) end
      local line, body = look()
      T.eq(line, "Collect Lord Valthalak's Amulet", "the ghosts alive: the quest log's line")
      T.ok(body:find("Brazier of Beckoning in his room", 1, true), "and where to summon them")
      killed = true
      line, body = look()
      T.eq(line, "Get the Right Piece", "dead, not looted: the Right Piece")
      T.ok(body:find("Brazier of Beckoning in his room", 1, true), "where they were summoned stays")
      T.give(RIGHT); T.give(LEFT)
      line, body = look()
      T.eq(line, "Get the Top Piece", "one missing: which")
      T.ok(body:find("Top Piece isn't in your bags or bank", 1, true) and not body:find("Left Piece", 1, true) and not body:find("Dathrohan", 1, true), "and the note is about it: " .. body)
      T.give(TOP)
      line, body = look()
      T.eq(line, "Combine the 3 pieces", "all three: combine them")
      T.ok(body:find("Use the Right Piece", 1, true) and not body:find("Dathrohan", 1, true), "how, and no more brazier: " .. body)
      T.ok(body:find("Blackrock Mountain", 1, true), "and where to take it")
      local now = RG.QuestNow(Q)
      T.eq(now and now.where, "Bodley", "the arrow is to Bodley")
      local it = RG.QuestItemFor({ id = Q, idx = 1 })
      T.eq(it and it.id, RIGHT, "the card's button uses the Right Piece")
      local b = RG.TrackerCardButton()
      T.ok(b and b:IsShown() and b.id == RIGHT, "and it's on the card")
      T.give(WHOLE)
      look()
      T.eq((RG.QuestNow(Q) or {}).verb, "Hand in", "made: hand it in")
      T.eq(RG.CombineStep(Q), nil, "nothing left to combine")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "gearchain-three-kings-card",
    about = "Three Kings of Flame in your log (the user's report, 2026-12-15): the card has no quest text; under each of its four objectives where it's done (Lord Incendius in Blackrock Depths, Pyroguard Emberseer in Upper Blackrock Spire, Executor Asharell in the Burning Steppes, the Hallowed Brazier bought for 120g from an Argent Dawn quartermaster); the Brazier has a table with the drops' tables; a click on a line or a table is the arrow to that one's place, not all to Blackrock Depths",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local KINGS, BRAZIER = 8961, 22014
      realLog(T)
      -- (the game lists the Hallowed Brazier as a fourth objective; the simulated world has it only when the quest data
      -- does, its br since 2026-12-28: added here when it doesn't)
      local QL = T.W.apis.C_QuestLog
      local get = QL.GetQuestObjectives
      QL.GetQuestObjectives = function(id)
        local out = get(id) or {}
        local has = false
        for _, o in ipairs(out) do if o.text and o.text:find("Hallowed Brazier", 1, true) then has = true end end
        if id == KINGS and QL.IsOnQuest(id) and not has then
          local have = math.min(1, RG.ItemCount(BRAZIER))
          out[#out + 1] = { text = "Hallowed Brazier: " .. have .. "/1", type = "item", finished = have >= 1, numFulfilled = have, numRequired = 1 }
        end
        return out
      end
      gearView(T)
      local reached
      for _, id in ipairs(RG.T05Chain().ids) do
        if id == KINGS then reached = true break end
        -- (Bodley's Unfortunate Fate can't be taken in the simulated world: it wants one of the class versions of
        -- Anthion's Parting Words done; marked done, the card's step isn't about it)
        if T.accept(id) then
          for _, b in ipairs(RG.QDATA[id].br or {}) do if RG.ItemCount(b[1]) < b[2] then T.give(b[1], b[2] - RG.ItemCount(b[1])) end end
          T.work(id); T.handIn(id)
        else T.Wd.state.done[id] = true end
        equipRewards(T)
      end
      T.ok(reached, "the chain gets to Three Kings of Flame")
      T.accept(KINGS)
      RG.GearErrandsReset(); RG.RefreshTracker(); T.step(1); RG.RefreshStepView(); T.step(0.2)
      local f = T.G.WaypathStepView
      T.eq(clean(f.title:GetText()), "Three Kings of Flame", "the card: Three Kings of Flame")
      local subs = {}
      for _, pr in ipairs(f.objs or {}) do
        local name = pr[1]:IsShown() and clean(pr[1]:GetText()) or ""
        if name ~= "" then subs[#subs + 1] = name .. " | " .. ((pr[4] and pr[4]:IsShown()) and clean(pr[4]:GetText()) or "-") end
      end
      local got = table.concat(subs, "\n")
      T.eq(#subs, 4, "four objectives (" .. got .. ")")
      T.ok(got:find("Incendicite[^\n]*| Blackrock Depths · Lord Incendius"), "Incendicite: Lord Incendius, Blackrock Depths (" .. got .. ")")
      T.ok(got:find("Ember[^\n]*| [^\n]*Blackrock Spire · Pyroguard Emberseer"), "Ember: Pyroguard Emberseer, Blackrock Spire")
      T.ok(got:find("Ash of Asharell[^\n]*| Burning Steppes · Executor Asharell"), "Ash: Executor Asharell, Burning Steppes")
      T.ok(got:find("Hallowed Brazier[^\n]*| Buy 120g · "), "Brazier: bought for 120g")
      local body = clean(f.body:GetText())
      T.ok(not body:find("Gather", 1, true), "no quest text on the card (" .. body .. ")")
      T.ok(not body:find("Searing Gorge", 1, true), "no single place under the lines: each line has its own (" .. body .. ")")
      T.ok(clean(f.tipText):find("Incendicite", 1, true), "the quest text is the tooltip's (" .. clean(f.tipText) .. ")")
      local heads = {}
      for _, r in ipairs(f.trows or {}) do if r.name:IsShown() then heads[#heads + 1] = clean(r.name:GetText()) .. "|" .. clean(r.r:GetText()) end end
      local tbl = table.concat(heads, "\n")
      T.ok(tbl:find("HALLOWED BRAZIER FROM|COST", 1, true) and tbl:find("Quartermaster[^\n]*|120g"), "the Brazier's table: a quartermaster, 120g (" .. tbl .. ")")
      T.ok(tbl:find("Honored with the Argent Dawn", 1, true), "and what it takes")
      -- a click on each: the arrow to its own place
      local shown = {}
      for _, b in ipairs(f.hits or {}) do if b:IsShown() then shown[#shown + 1] = b end end
      T.ok(#shown >= 8, "a click area for each line and each table (" .. #shown .. ")")
      local want = { ["Ash of Asharell"] = 1428, ["Hallowed Brazier"] = { 1423, 1420, 1422 } }
      local seen = {}
      for _, b in ipairs(shown) do
        local fn = b:GetScript("OnClick"); fn(b, "LeftButton"); T.step(0.5)
        local a = T.arrow()
        seen[#seen + 1] = tostring(b.tipTitle) .. " -> " .. tostring(a and a[1])
        local w = want[b.tipTitle]
        if type(w) == "number" then T.ok(a and a[1] == w, b.tipTitle .. ": the arrow to the Burning Steppes (" .. tostring(a and a[1]) .. ")") end
        if type(w) == "table" then T.ok(a and (a[1] == w[1] or a[1] == w[2] or a[1] == w[3]), b.tipTitle .. ": the arrow to a quartermaster (" .. tostring(a and a[1]) .. ")") end
      end
      local m = {}
      for _, s2 in ipairs(seen) do m[s2] = true end
      local n = 0 for _ in pairs(m) do n = n + 1 end
      T.ok(n >= 4, "the clicks don't all go to one place (" .. table.concat(seen, "; ") .. ")")
      -- the Brazier in your bags: its line is done, no place under it
      T.give(BRAZIER)
      RG.GearErrandsReset(); RG.RefreshTracker(); T.step(1); RG.RefreshStepView(); T.step(0.2)
      local still = false
      for _, pr in ipairs(f.objs or {}) do
        if pr[1]:IsShown() and clean(pr[1]:GetText()):find("Hallowed Brazier", 1, true) and pr[4] and pr[4]:IsShown() then still = true end
      end
      T.ok(not still, "the Brazier in your bags: no place under its line")
      T.eq(broke(T), nil, "no error")
    end,
  },
}
