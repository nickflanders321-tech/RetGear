-- Raid prep (Attunement.lua): Onyxia's Lair's attunement on the tracker, step by step, for both sides. Before you take a
-- quest the card says to pick it up and the arrow goes to its giver; in your log the card says what's left, with how far
-- along it is, and the arrow goes to that objective (its spot; a dungeon's entrance for one inside it), never back to the
-- giver; done, the card says to hand it in and the arrow goes to whoever takes it. The user's report of 2026-12-04: For
-- The Horde! in the log sent the arrow to Thrall, not Upper Blackrock Spire, and the card said nothing of Rend's head.
local DOOR = { 1427, 34.8, 85.3 }      -- Blackrock Mountain's door: the Spire's and the Depths' entrance (Waypoints.lua)
local THRALL = { 1454, 31.7, 37.8 }
local FOR_THE_HORDE, WARLORDS_COMMAND = 4974, 4903

local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function wpText(wp)
  return wp and string.format("%s %.1f,%.1f %s", tostring(wp[1]), wp[2] or 0, wp[3] or 0, tostring(wp[4])) or "no arrow"
end
local function broke(T) local e = T.RG.db.errors and T.RG.db.errors[1]; return e and tostring(e.msg) or nil end
-- a quest's line in the tracker's list (not its trip's title, "Upper Blackrock Spire: For The Horde!"), as the button
local function row(T, name)
  local tr = T.G.WaypathTracker
  for _, b in pairs(tr and tr.rowList or {}) do
    local t = b:IsShown() and b.text and clean(b.text:GetText()) or ""
    if t:sub(-#name) == name and not t:find(": " .. name, 1, true) then return b end
  end
end
local function click(T, b) local fn = b and b:GetScript("OnClick"); if fn then fn(b, "LeftButton") end; T.step(0.5) end
local function markDone(T, ids)
  for _, id in ipairs(ids) do T.Wd.state.done[id] = true end
  T.W.fire("QUEST_LOG_UPDATE"); T.step(1)
end
-- what's left of a quest in your log, done as a group would: the world's own work first (a player alone won't take on
-- Rend Blackhand), then the rest
local function finish(T, id)
  T.work(id)
  for _, e in ipairs(T.Wd.state.log or {}) do
    if e.id == id then for _, o in ipairs(e.objs) do o.have = o.need end end
  end
  T.W.fire("QUEST_LOG_UPDATE"); T.step(1)
end
local function card(T) return T.RG.Objective(true) end
local function nearAny(T, wp, spots) for _, s in ipairs(spots) do if T.near(wp, s, 4) then return true end end return false end

-- The whole chain, quest by quest, as the tracker says: every step checked, then done. Returns what went wrong.
local function walk(T)
  local RG = T.RG
  RG.SetTrackerView("raid"); T.step(1)
  local miss = {}
  local function say(what, o)
    miss[#miss + 1] = what .. "  [card: " .. tostring(o and o.text) .. " | " .. clean(o and o.qline) .. " | " .. wpText(o and o.wp) .. "]"
  end
  for _ = 1, 150 do
    local pl = RG.AttunementPlan()
    if pl.complete then break end
    local q = pl.next
    if not q then miss[#miss + 1] = "no next quest at " .. pl.doneN .. "/" .. pl.total break end
    local o = card(T)
    local d = RG.QDATA[q.live]
    local tag = q.name .. " (" .. q.live .. ")"
    if q.state == "todo" then
      -- (no giver in the data: Marshal Windsor, or an item, inside Blackrock Depths)
      local giver = d.s or DOOR
      if not (o and o.text == "Pick up " .. q.name and o.wp and T.near(o.wp, giver, 4)) then say(tag .. ": pick it up, the arrow on its giver", o) end
      local ok, why
      if d.s then ok, why = T.accept(q.live) else ok, why = T.Wd.accept(q.live, true); T.step(1) end
      if not ok then miss[#miss + 1] = tag .. ": couldn't take it: " .. tostring(why) break end
    elseif q.now and q.now.verb == "Hand in" then
      local taker = d.e or DOOR
      if not (o and o.text == "Hand in " .. q.name and clean(o.qline):find("^Hand in") and o.wp and T.near(o.wp, taker, 4)) then
        say(tag .. ": hand it in, the arrow on whoever takes it", o)
      end
      local ok, why = T.handIn(q.live)
      if not ok then miss[#miss + 1] = tag .. ": couldn't hand it in: " .. tostring(why) break end
    else
      -- what's left, how far along, and the arrow to it: one of its spots, else (inside a dungeon) the mountain's door
      local spots = {}
      for _, ob in ipairs(d.o or {}) do for _, sp in ipairs(ob[4] or {}) do spots[#spots + 1] = sp end end
      local okWp = o and o.wp and ((#spots > 0 and nearAny(T, o.wp, spots)) or (#spots == 0 and T.near(o.wp, DOOR, 4)))
      local okProg = o and ((o.lines and #o.lines > 1) or clean(o.qline):find("%d+/%d+$"))
      if not (okWp and okProg) then say(tag .. ": in your log, what's left (" .. (#spots > 0 and "its spot" or "the dungeon's door") .. ")", o) end
      finish(T, q.live)
      local again = RG.AttunementPlan().next
      if again and again.live == q.live and not (again.now and again.now.verb == "Hand in") then
        miss[#miss + 1] = tag .. ": still not done after its objectives" break
      end
    end
  end
  return miss
end

return {
  {
    name = "raidprep-for-the-horde",
    about = "For The Horde! in your log (the user's report): the card says Collect Head of Rend Blackhand 0/1 and the arrow goes to Upper Blackrock Spire's entrance, its line says 0/1 and a click points there too; with the head, the card says to hand it in to Thrall and the arrow goes to him",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      markDone(T, { 98325, WARLORDS_COMMAND, 4941 })
      local ok, why = T.accept(FOR_THE_HORDE)
      if not T.ok(ok, "For The Horde! taken from Thrall (" .. tostring(why) .. ")") then return end
      -- (one head, as the game asks: the simulated world has no count for it)
      for _, e in ipairs(T.Wd.state.log or {}) do if e.id == FOR_THE_HORDE then e.objs[1].need = 1 end end
      T.W.fire("QUEST_LOG_UPDATE")
      RG.SetTrackerView("raid"); RG.RefreshTracker(); T.step(1)
      local o = card(T)
      T.eq(o and o.text, "Collect Head of Rend Blackhand", "the card says what's left")
      T.eq(clean(o and o.qline), "Collect Head of Rend Blackhand  0/1", "with how far along it is")
      T.ok(o and T.near(o.wp, DOOR), "the arrow goes to Upper Blackrock Spire's entrance, not Thrall (" .. wpText(o and o.wp) .. ")")
      T.ok(o and tostring(o.wp and o.wp[4]):find("Upper Blackrock Spire", 1, true), "named for it (" .. wpText(o and o.wp) .. ")")
      T.ok(o and tostring(o.why):find("Rend Blackhand", 1, true), "and under it, the chain's advice (" .. tostring(o and o.why) .. ")")
      local b = row(T, "For The Horde!")
      T.ok(b and clean(b.right:GetText()) == "0/1", "its line in the list says 0/1 (" .. tostring(b and b.right:GetText()) .. ")")
      RG.ClearWaypoint(); click(T, b)
      T.ok(T.near(T.arrow(), DOOR), "a click on it points the arrow at the entrance (" .. wpText(T.arrow()) .. ")")
      finish(T, FOR_THE_HORDE)
      RG.RefreshTracker(); T.step(1)
      o = card(T)
      T.eq(o and o.text, "Hand in For The Horde!", "with the head: hand it in")
      T.eq(clean(o and o.qline), "Hand in to Thrall", "to Thrall")
      T.ok(o and T.near(o.wp, THRALL), "the arrow goes to Thrall (" .. wpText(o and o.wp) .. ")")
      b = row(T, "For The Horde!")
      T.ok(b and clean(b.right:GetText()) == "ready", "its line says ready (" .. tostring(b and b.right:GetText()) .. ")")
      click(T, b)
      T.ok(T.near(T.arrow(), THRALL), "a click points the arrow at Thrall (" .. wpText(T.arrow()) .. ")")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "raidprep-objectives-and-order",
    about = "Warlord's Command in your log: the card has a line for each boss, with its own count, and the arrow at the Lower Spire's door; the Test of Skulls: the three dragons' quests are picked up together at Emberstrife before any is done, and each dragon is done before the skulls go back",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      markDone(T, { 98325 })
      T.accept(WARLORDS_COMMAND)
      RG.SetTrackerView("raid"); T.step(1)
      local o = card(T)
      T.ok(o and o.lines and #o.lines >= 3, "Warlord's Command: a line for each objective (" .. tostring(o and o.lines and #o.lines) .. ")")
      local all = true
      for _, l in ipairs(o and o.lines or {}) do if not (l.prog and l.prog:find("^%d+/%d+$")) then all = false end end
      T.ok(all, "each with its own count")
      T.ok(o and T.near(o.wp, DOOR), "the arrow at the Spire's door (" .. wpText(o and o.wp) .. ")")
      -- on to the Test of Skulls (Emberstrife handed in)
      T.Wd.abandon(WARLORDS_COMMAND)
      markDone(T, { WARLORDS_COMMAND, 4941, FOR_THE_HORDE, 6566, 6567, 6568, 6569, 6570 })
      local skulls = { 6584, 6582, 6583 }   -- Chronalis, Scryer, Somnus: the chain's order
      for i, id in ipairs(skulls) do
        o = card(T)
        T.eq(o and o.id, id, "skull quest " .. i .. ": pick it up first (" .. tostring(o and o.text) .. ")")
        T.accept(id)
      end
      o = card(T)
      T.eq(o and o.id, 6584, "all three taken: Chronalis first (" .. tostring(o and o.text) .. ")")
      T.ok(o and o.text ~= "Hand in " .. RG.QDATA[6584].n, "doing it, not handing it in")
      finish(T, 6584)
      o = card(T)
      T.eq(o and o.id, 6582, "Chronalis's skull in the bag: on to Scryer, not back to Emberstrife (" .. tostring(o and o.text) .. ")")
      finish(T, 6582); finish(T, 6583)
      o = card(T)
      T.ok(o and o.text == "Hand in " .. RG.QDATA[6584].n, "all three skulls: now hand them in (" .. tostring(o and o.text) .. ")")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "raidprep-skulls-any-order",
    about = "the Test of Skulls' three dragons in any order (the user's report of 2026-12-08): all three in your log, a click on Scryer's line makes it the current step (card, arrow, band) and moves it to the top of its trip; its skull looted, the next dragon in the chain's order, not Emberstrife; a click on Somnus's then does the same; Axtroz's, not open yet, can't be picked",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local CHRONALIS, SCRYER, SOMNUS, AXTROZ = 6584, 6582, 6583, 6585
      markDone(T, { 98325, WARLORDS_COMMAND, 4941, FOR_THE_HORDE, 6566, 6567, 6568, 6569, 6570 })
      for _, id in ipairs({ CHRONALIS, SCRYER, SOMNUS }) do T.accept(id) end
      RG.SetTrackerView("raid"); RG.RefreshTracker(); T.step(1)
      T.eq(card(T) and card(T).id, CHRONALIS, "at first: Chronalis, the chain's order")
      local function stage()
        for _, st in ipairs(RG.AttunementPlan().stages) do
          for _, s in ipairs(st.steps) do if s.id == CHRONALIS then return st end end
        end
      end
      local ax
      for _, s in ipairs(stage().steps) do if s.id == AXTROZ then ax = s end end
      T.ok(ax and not ax.pickable, "Axtroz's, not open yet, isn't one to pick")
      local b = row(T, RG.QDATA[SCRYER].n)
      T.ok(b, "Scryer's line in the list")
      click(T, b)
      local o = card(T)
      T.eq(o and o.id, SCRYER, "a click: Scryer's is the current step (" .. tostring(o and o.text) .. ")")
      T.ok(o and o.text ~= "Hand in " .. RG.QDATA[SCRYER].n, "doing it, not handing it in")
      T.eq(stage().steps[1].id, SCRYER, "at the top of its trip")
      T.ok(RG.AttunementPlan().next.id == SCRYER and stage().steps[1].isNext, "with the band")
      T.ok(o and o.wp and T.near(T.arrow(), o.wp, 4), "the arrow on it (" .. wpText(T.arrow()) .. ")")
      finish(T, SCRYER)
      o = card(T)
      T.eq(o and o.id, CHRONALIS, "Scryer's skull in the bag: on to Chronalis, not back to Emberstrife (" .. tostring(o and o.text) .. ")")
      click(T, row(T, RG.QDATA[SOMNUS].n))
      o = card(T)
      T.eq(o and o.id, SOMNUS, "a click on Somnus's: that one now (" .. tostring(o and o.text) .. ")")
      finish(T, SOMNUS); finish(T, CHRONALIS)
      o = card(T)
      T.ok(o and o.text:find("^Hand in "), "all three skulls: now hand them in (" .. tostring(o and o.text) .. ")")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "raidprep-attuned",
    about = "attuned (the user's report of 2026-12-30: no way to her lair): Onyxia's Lair's attunement in the Raids menu and Follow on the tracker on its page go to the raid's entrance, card, list and arrow, whatever raid was picked before; so does handing in the chain's last quest",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local LAIR = { 1445, 52.6, 76.8 }
      local LAST = 6602   -- Blood of the Black Dragon Champion
      local function there(what)
        local o = card(T)
        T.ok(o and o.kind == "raid" and T.near(o.wp, LAIR), what .. ": the card goes to the entrance (" .. tostring(o and o.text) .. ", " .. wpText(o and o.wp) .. ")")
        T.ok(T.near(T.arrow(), LAIR), what .. ": so does the arrow (" .. wpText(T.arrow()) .. ")")
        T.ok(T.trackerFind("Entrance: Wyrmbog") and T.trackerFind("Attuned"), what .. ": the list has the entrance, and says you're attuned")
      end
      local function followButton()
        RG.ShowTab("raidprep"); T.step(1)
        for _, f in ipairs(T.W.frames()) do
          local t = rawget(f, "t")
          if f:IsVisible() and type(t) == "table" and t.GetText and clean(t:GetText()):lower() == "follow on the tracker" and f:GetScript("OnClick") then return f end
        end
      end
      -- not attuned, with another raid picked before: the button follows the chain, not that raid
      RG.SetRaidGo("The Barrow Deeps", 1); T.step(1)
      T.eq(card(T).text, "Go to the Barrow Deeps entrance", "another raid picked")
      click(T, followButton()); T.step(1)
      T.ok(card(T).id ~= nil and not T.trackerFind("Attuned"), "not attuned: Follow on the tracker follows the chain (" .. tostring(card(T).text) .. ")")
      -- the last quest handed in while the tracker follows the chain
      local ids = {}
      for _, st in ipairs(RG.AttunementPlan().stages) do for _, q in ipairs(st.steps) do if q.id ~= LAST then ids[#ids + 1] = q.id end end end
      markDone(T, ids)
      T.eq(RG.AttunementPlan().next and RG.AttunementPlan().next.id, LAST, "one quest left")
      markDone(T, { LAST }); RG.RefreshTracker(); T.step(3)
      there("the chain finished")
      -- the Raids menu
      RG.SetRaidGo("The Barrow Deeps", 1); RG.ClearWaypoint(); T.step(1)
      local shown
      local was = RG.ShowMenu
      RG.ShowMenu = function(e) shown = e end
      RG.TrackerRaidMenu()
      RG.ShowMenu = was
      for _, e in ipairs(shown or {}) do if clean(e[1]):find("attunement", 1, true) then e[2]() end end
      T.step(1)
      there("the menu's attunement")
      -- the page's button
      RG.SetRaidGo("The Barrow Deeps", 1); RG.ClearWaypoint(); T.step(1)
      click(T, followButton()); T.step(1)
      there("Follow on the tracker")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "raidprep-emberstrife-amulet",
    about = "the raid prep card has the picture a quest step has (the user's pick, 2026-12-07): Emberstrife's model to hand in to him, with the Amulet of Draconic Subversion, which you must use or he attacks, as a button in its corner while it's in your bags, and its tooltip says so; the step's text says it too; Emberstrife again to pick up the skull quests; the dragon itself while you're after its skull",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local EMBERSTRIFE, AMULET, CHRONALIS = 6570, 16787, 6584
      markDone(T, { 98325, WARLORDS_COMMAND, 4941, FOR_THE_HORDE, 6566, 6567, 6568, 6569 })
      local ok, why = T.accept(EMBERSTRIFE)
      if not T.ok(ok, "Emberstrife taken from Myranda (" .. tostring(why) .. ")") then return end
      if RG.ItemCount(AMULET) > 0 then T.Inv.remove(AMULET, RG.ItemCount(AMULET)) end
      RG.SetTrackerView("raid")
      local function sv() RG.RefreshTracker(); T.step(1); RG.RefreshStepView(); T.step(0.2); return T.G.WaypathStepView end
      local f = sv()
      local o = card(T)
      T.eq(o and o.text, "Hand in Emberstrife", "the card: hand in Emberstrife")
      T.ok(o and tostring(o.why):find("Amulet of Draconic Subversion", 1, true) and tostring(o.why):find("he attacks", 1, true),
        "its text: use the amulet first, or he attacks (" .. tostring(o and o.why) .. ")")
      T.ok(f.pic:IsShown(), "a picture")
      T.eq(clean(f.picName:GetText()), "Emberstrife", "of Emberstrife")
      local b = RG.TrackerCardButton()
      T.ok(not (b and b:IsShown()), "no amulet in your bags: no button")
      T.give(AMULET)
      f = sv()
      b = RG.TrackerCardButton()
      T.ok(b and b:IsShown(), "the amulet in your bags: its button on his picture")
      if b and b:IsShown() then
        T.eq(b:GetAttribute("type"), "item", "a click uses an item")
        T.eq(b:GetAttribute("item"), "Amulet of Draconic Subversion", "the amulet")
        T.eq(clean(f.picName:GetText()), "Emberstrife", "his name stays under the model")
        b:GetScript("OnEnter")(b)
        local tip = {}
        for i = 1, T.G.GameTooltip:NumLines() do
          local l = T.G["GameTooltipTextLeft" .. i]
          tip[#tip + 1] = clean(l and l:GetText())
        end
        b:GetScript("OnLeave")(b)
        T.ok(table.concat(tip, "\n"):find("use it before you go near Emberstrife, or he attacks", 1, true), "its tooltip says why (" .. table.concat(tip, " | ") .. ")")
      end
      -- handed in: the skull quests are picked up from him, with the amulet again
      T.handIn(EMBERSTRIFE)
      f = sv()
      o = card(T)
      T.eq(o and o.text, "Pick up " .. RG.QDATA[CHRONALIS].n, "next: pick up Chronalis's quest")
      T.eq(clean(f.picName:GetText()), "Emberstrife", "from Emberstrife's picture")
      b = RG.TrackerCardButton()
      T.ok(b and b:IsShown(), "the amulet's button again")
      -- all three taken, after the first skull: the dragon's own model, no amulet
      for _, id in ipairs({ CHRONALIS, 6582, 6583 }) do T.accept(id) end
      f = sv()
      o = card(T)
      T.ok(o and o.id == CHRONALIS and o.text ~= "Hand in " .. RG.QDATA[CHRONALIS].n, "doing Chronalis's (" .. tostring(o and o.text) .. ")")
      T.ok(f.pic:IsShown(), "a picture")
      T.eq(clean(f.picName:GetText()), "Chronalis", "of Chronalis, whose skull it wants")
      b = RG.TrackerCardButton()
      T.ok(not (b and b:IsShown()), "no amulet button on him")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "raidprep-horde-chain",
    about = "the Horde's whole Onyxia chain on the tracker, quest by quest: pick up at the giver, every objective in your log with its count and the arrow on it (Blackrock Spire's door for the Spire's bosses, Black Dragonspawn Eyes and General Drakkisath), hand in where it's taken; to the end",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local miss = walk(T)
      T.eq(table.concat(miss, "\n"), "", "every step says what to do, with the arrow there")
      local pl = T.RG.AttunementPlan()
      T.ok(pl.complete and pl.doneN == pl.total, "the whole chain done (" .. pl.doneN .. "/" .. pl.total .. ")")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "raidprep-alliance-chain",
    about = "the Alliance's whole Onyxia chain on the tracker, quest by quest; Marshal Windsor's quests, inside Blackrock Depths where the quest data has no place for him, go to the Depths' door; to the end",
    race = "Human", class = "WARRIOR", level = 60,
    run = function(T)
      local miss = walk(T)
      T.eq(table.concat(miss, "\n"), "", "every step says what to do, with the arrow there")
      local pl = T.RG.AttunementPlan()
      T.ok(pl.complete and pl.doneN == pl.total, "the whole chain done (" .. pl.doneN .. "/" .. pl.total .. ")")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "raidprep-jail-break",
    about = "Jail Break! in your log has its escort to do inside Blackrock Depths (the game's objective; the quest data has none): the arrow goes to the Depths' door, not to Marshal Maxwell who takes it, also for the Alliance, whose dungeon lists are the Alliance's own; A Crumpled Up Note, which starts from a note dropped in the Depths, says so",
    race = "Human", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      markDone(T, { 4182, 4183, 4184, 4185, 4186, 4223, 4224, 4241, 4242 })
      RG.SetTrackerView("raid"); T.step(1)
      local o = card(T)
      T.eq(clean(o and o.qline), "Pick up in Blackrock Depths", "A Crumpled Up Note: picked up in the Depths")
      T.ok(o and T.near(o.wp, DOOR), "the arrow at the Depths' door (" .. wpText(o and o.wp) .. ")")
      markDone(T, { 4264, 4282 })
      T.Wd.accept(4322, true); T.step(1)
      -- (the escort, as the game has it)
      for _, e in ipairs(T.Wd.state.log or {}) do
        if e.id == 4322 then e.objs[#e.objs + 1] = { kind = "e", label = "Escort Marshal Windsor", mobs = {}, ids = {}, spots = {}, need = 1, have = 0 } end
      end
      T.W.fire("QUEST_LOG_UPDATE"); T.step(1)
      o = card(T)
      T.eq(clean(o and o.qline), "Escort Marshal Windsor  0/1", "the card: the escort, 0/1")
      T.ok(o and T.near(o.wp, DOOR), "the arrow at the Depths' door, not Marshal Maxwell (" .. wpText(o and o.wp) .. ")")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "raidprep-masquerade-twin",
    about = "WoW Forever's own The Great Masquerade (99435, from Squire Rowe), done in place of the chain's (6403): the chain counts it done and moves on to The Dragon's Eye; talk-to objectives say Talk to, not Kill",
    race = "Human", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      markDone(T, { 4182, 4183, 4184, 4185, 4186, 4223, 4224, 4241, 4242, 4264, 4282, 4322, 6402, 99435 })
      RG.SetTrackerView("raid"); T.step(1)
      local pl = RG.AttunementPlan()
      T.eq(pl.next and pl.next.id, 6501, "next: The Dragon's Eye (" .. tostring(pl.next and pl.next.name) .. ")")
      T.eq(pl.doneN, 14, "The Great Masquerade counts as done")
      -- (a talk objective: The True Masters' Ragged John and Lady Katrana Prestor, the data's kind t)
      for _, q in ipairs({ { 4224, "Ragged John" }, { 4185, "Lady Katrana Prestor" } }) do
        local o = RG.QDATA[q[1]].o[1]
        T.eq((RG.ObjectiveLine(o[1], o[2], 0, 1)), "Talk to " .. q[2], q[2] .. " is someone to talk to")
      end
      T.eq(broke(T), nil, "no error")
    end,
  },
}
