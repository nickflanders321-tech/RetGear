-- Quest chains on the way to a piece of gear (GearChain.lua). Going for Tier 0.5, the tracker's Gear Guide lists the
-- set's pieces in the order its 29-quest chain hands them out and says what to do now: pick up the chain's next quest,
-- each of its objectives (a Tier 0 piece it wants: where that comes from), hand it in. A left click on a piece is the
-- arrow there; a right click opens the Tier Sets tab. The user's report, 2026-12-04: "Why are both clicks opening the
-- set tab. The left click should be leading you to the quest. If these quests have to be completed in certain orders
-- then this should be guiding you through it appropriately" (then, of the options: the chain's order, every objective).
local MOKVAR = { 1454, 35.0, 38.3 }          -- WoW Forever's Mokvar, Orgrimmar
local MUX = { 1446, 52.5, 27.2 }             -- Mux Manascrambler, Gadgetzan
local STRATHOLME = { 1423, 26.5, 10.4 }      -- Stratholme's entrance (the Baron's side)
local EARNEST = 84157       -- An Earnest Proposition, a Horde Mage's (WoW Forever's own)
local DEVICE = 8923         -- A Supernatural Device
local DISTILLER = 8921      -- The Ectoplasmic Distiller
local SAVING = 84205        -- Saving the Best for Last, a Horde Mage's

local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
-- the tracker's line whose text matches, as the button it is
local function line(T, pat)
  local tr = T.G.WaypathTracker
  for _, b in pairs(tr and tr.rowList or {}) do
    if b:IsShown() and b.text and clean(b.text:GetText()):find(pat, 1, true) then return b end
  end
end
local function click(T, b, btn) local fn = b and b:GetScript("OnClick"); if fn then fn(b, btn or "LeftButton") end; T.step(0.5) end
local function gearView(T)
  local RG = T.RG
  RG.SetGearGoal("tier:Tier 0.5")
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
-- put on what the tracker says to (a hand-in's reward, as you would)
local function equipRewards(T)
  for _ = 1, 8 do
    local e = errands(T)[1]
    if not (e and e.kind == "equip" and e.id) then return end
    if not T.equip(e.id) then return end
  end
end
-- the whole chain, quest by quest: before you take each one the tracker's first piece says to pick it up, in your log
-- it says what to do for it, done it says to hand it in, and every time the arrow has somewhere to go
local function walkChain(T)
  local RG = T.RG
  gearView(T)
  local ch = RG.T05Chain()
  T.ok(ch and ch.total == 29 and ch.done == 0, "the chain is 29 quests, none done (" .. tostring(ch and ch.total) .. ")")
  local miss = {}
  local function say(i, what, e) miss[#miss + 1] = i .. " " .. what .. ": " .. tostring(e and e.chip) .. " | " .. tostring(e and e.verb) .. " · " .. tostring(e and e.place) .. ((e and e.wp) and "" or " (no arrow)") end
  for i, id in ipairs(ch and ch.ids or {}) do
    local name = RG.QDATA[id].n
    local e = errands(T)[1]
    if not (e and e.chip == ("Quest " .. i .. " of 29") and e.verb == "Pick up" and e.place == name and e.wp) then say(i, "pick up " .. name, e) end
    local ok, why = T.accept(id)
    if not ok then miss[#miss + 1] = i .. " couldn't take " .. name .. ": " .. tostring(why); break end
    e = errands(T)[1]
    if not (e and e.verb ~= "Pick up" and e.wp) then say(i, "in the log, " .. name, e) end
    T.work(id)
    e = errands(T)[1]
    if not (e and e.verb == "Hand in" and e.place == name and e.wp) then say(i, "hand in " .. name, e) end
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

return {
  {
    name = "gearchain-order",
    about = "going for Tier 0.5: its eight pieces in the chain's order (wrist; hands, waist; shoulder, legs, feet; head, chest); the first says to pick up An Earnest Proposition from Mokvar and what it wants, the rest which quest of the chain gives them; a left click on any of them is the arrow to Mokvar, a right click the Tier Sets tab",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      gearView(T)
      local list = errands(T)
      T.eq(slots(list), "9 10 6 3 7 8 1 5", "the pieces in the order the chain hands them out")
      local e1, e2 = list[1], list[2]
      T.eq(e1 and e1.verb, "Pick up", "the first: pick up")
      T.eq(e1 and e1.place, "An Earnest Proposition", "the chain's first quest")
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
      T.ok(f and f.line and clean(f.line):find("Pick up", 1, true) and clean(f.line):find("An Earnest Proposition", 1, true), "its line: " .. clean(f and f.line))
      T.ok(e1 and clean(e1.tip):find("Click: arrow on / off", 1, true), "the tooltip says a click is the arrow")
      T.ok(e1 and clean(e1.tip):find("Right-click: the Tier Sets tab", 1, true), "and a right click the Tier Sets tab")
      -- the tracker itself
      RG.ClearWaypoint()
      local b = e2 and line(T, tostring(e2.plainName))
      T.ok(b ~= nil, "the hands' piece has its line (" .. tostring(e2 and e2.plainName) .. ")")
      click(T, b, "LeftButton")
      T.ok(T.near(T.arrow(), MOKVAR), "a left click puts the arrow on Mokvar (" .. tostring(T.arrow() and table.concat(T.arrow(), ",")) .. ")")
      T.ok(RG.UIState.tab ~= "tiers", "and doesn't open the Tier Sets tab")
      click(T, b, "RightButton")
      T.eq(RG.UIState.tab, "tiers", "a right click opens the Tier Sets tab")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "gearchain-progress",
    about = "two quests of the chain handed in and the wrist worn: the gloves lead, saying to pick up The Ectoplasmic Distiller from Mux in Gadgetzan (quest 3 of 29); in your log, the arrow goes to its Volcanic Ash, then back to Mux to hand it in",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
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
      T.eq(e1 and e1.verb, "Pick up", "pick up")
      T.eq(e1 and e1.place, "The Ectoplasmic Distiller", "The Ectoplasmic Distiller")
      T.ok(e1 and T.near(e1.wp, MUX), "from Mux Manascrambler")
      T.eq(e1 and e1.note, "Then Just Compensation, quest 8 of 29", "the card says which quest gives the gloves")
      -- in your log: its objective, then its turn-in
      T.accept(DISTILLER)
      T.ok(logEntry(T, DISTILLER) ~= nil, "The Ectoplasmic Distiller is in the log")
      e1 = errands(T)[1]
      T.eq(e1 and e1.verb, "Collect", "in your log: collect")
      T.ok(e1 and tostring(e1.place):find("Volcanic Ash", 1, true), "its Volcanic Ash: " .. tostring(e1 and e1.place))
      local ash = RG.QDATA[DISTILLER].o[1][4][1]
      T.ok(e1 and e1.wp and e1.wp[1] == ash[1], "the arrow goes where it is (" .. tostring(e1 and e1.wp and e1.wp[1]) .. ")")
      T.work(DISTILLER)
      e1 = errands(T)[1]
      T.eq(e1 and e1.verb, "Hand in", "done: hand it in")
      T.ok(e1 and T.near(e1.wp, MUX), "to Mux")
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
      T.eq(e1 and e1.verb, "Get", "get")
      T.eq(e1 and e1.place, "Magister's Bindings", "the Tier 0 piece it wants")
      local ah = RG.GearNearestAH()
      T.ok(ah and e1 and T.near(e1.wp, ah), "at the nearest Auction House")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "gearchain-walk-horde",
    about = "an Orc Mage walks Tier 0.5's whole chain, Mokvar's: at every one of its 29 quests the tracker says to pick it up, then what to do for it, then to hand it in, each time with an arrow",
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
    about = "the quest the gear lists name for a Tier 0.5 piece is WoW Forever's own (Saving the Best for Last: 84205 for a Horde Mage, not Classic's 9014); one you can't take yet points at the chain's first quest; the chain's quests whose people stand inside a dungeon point at its entrance; any quest's chain is walked back to the first you can take",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local g = { id = 22065, how = "Quest", src = "Saving the Best for Last (Mokvar)", q = 9014, slot = "Head" }
      T.eq(RG.GearQuestId(g), SAVING, "Classic's quest ID gives way to WoW Forever's")
      local e = { items = { { g = g } } }
      RG.GearChainStep(e, SAVING)
      T.eq(e.verb, "Pick up", "a piece behind the chain: pick up")
      T.eq(e.place, "An Earnest Proposition", "its first quest")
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
}
