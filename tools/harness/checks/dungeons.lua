-- Preobtain dungeon quests (DungeonPrep.lua): the plan for a dungeon, its chains, skipping a chain, the tracker's view
-- and Journey > Dungeon quests.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end

-- the tracker's line showing a text (its button: .onClick, .onRightClick), or nil
local function trackerLine(T, text)
  local body = T.W.G.WaypathTracker and T.W.G.WaypathTracker.body
  if not body then return nil end
  for _, b in ipairs({ body:GetChildren() }) do
    if b:IsShown() and b.text and clean(b.text:GetText()):find(text, 1, true) then return b end
  end
end
local function prepRow(RG, id)
  for i, r in ipairs(RG.PrepList(nil, (RG.GuidePlan() or {}).stops)) do if r.s.id == id then return r, i end end
end

return {
  {
    name = "prep-dungeon-menu-all",
    about = "the tracker's dungeon menu lists every dungeon at any level; the 56-60 ones, and Dire Maul's three wings, are each their own",
    race = "Orc", class = "WARRIOR", level = 12,
    run = function(T)
      local RG = T.RG
      -- (with every group opened: most are above a level 12's and stay folded until asked for)
      RG.db.prepMenuFold = { above = false, below = false, done = false, none = false }
      local shown
      local was = RG.ShowMenu
      RG.ShowMenu = function(e) shown = e end
      RG.TrackerDungeonMenu()
      RG.ShowMenu = was
      local text = {}
      for _, e in ipairs(shown or {}) do text[#text + 1] = clean(e[1]) end
      local all = table.concat(text, " | ")
      for _, d in ipairs({ "Ragefire Chasm", "Blackrock Depths", "Dire Maul East", "Dire Maul West", "Dire Maul North", "Lower Blackrock Spire", "Upper Blackrock Spire",
          "Scarlet Monastery Graveyard", "Scarlet Monastery Cathedral", "Stratholme Living", "Stratholme Undead", "The Deadmines", "Scholomance" }) do
        T.ok(all:find(d, 1, true), d .. " is listed at level 12 (" .. all .. ")")
      end
      T.ok(not all:find("LBRS/UBRS", 1, true), "no combined 56-60 entry")
      T.ok(all:find("The Hall of Thanes", 1, true), "The Hall of Thanes (both factions) is in the Horde dungeon menu")
      local onRoute = false
      for _, r in ipairs(RG.ROUTE or {}) do if r.zone == "The Hall of Thanes" then onRoute = true end end
      T.ok(not onRoute, "but not on the Horde leveling route (its way in is through Ironforge)")
      local function has(dungeon, name)
        for _, q in ipairs((RG.DUNGEON_QUESTS[dungeon] or {}).quests or {}) do if q[1]:find(name, 1, true) then return true end end
      end
      T.ok(has("Lower Blackrock Spire", "Warlord's Command"), "Warlord's Command is a Lower Blackrock Spire quest")
      T.ok(has("Upper Blackrock Spire", "For The Horde!"), "For The Horde! is an Upper Blackrock Spire quest")
      T.ok(not has("Lower Blackrock Spire", "For The Horde!"), "and not a Lower one")
      T.ok(has("Stratholme Living", "Houses of the Holy"), "Houses of the Holy is a Stratholme Living quest")
      T.ok(has("Scholomance", "Barov Family Fortune"), "Barov Family Fortune is a Scholomance quest")
      T.ok(has("Dire Maul West", "Elven Legends"), "Elven Legends is a Dire Maul West quest")
      T.ok(has("Dire Maul East", "Pusillin and the Elder Azj'Tordin"), "Pusillin is a Dire Maul East quest")
      local function inside(dungeon, name)
        for _, q in ipairs((RG.DUNGEON_QUESTS[dungeon] or {}).extra or {}) do if q[1]:find(name, 1, true) then return true end end
      end
      T.ok(inside("Dire Maul North", "The Gordok Ogre Suit"), "The Gordok Ogre Suit is a Dire Maul North quest (picked up inside)")
      T.ok(not RG.DUNGEON_QUESTS["Dire Maul"], "no single Dire Maul entry")
    end,
  },
  {
    name = "prep-dungeon-menu-groups",
    about = "the dungeon menu groups dungeons by where you stand: quests to collect, ready to run with and without the key, above and below your level, done; the long groups are folded to one line until clicked, and that's remembered",
    race = "Orc", class = "WARRIOR", level = 58,
    run = function(T)
      local RG = T.RG
      -- the menu as the player would see it (fn: something to click first, with the menu still caught)
      local function menu(fn)
        local shown
        local was = RG.ShowMenu
        RG.ShowMenu = function(e) shown = e end
        if fn then fn() else RG.TrackerDungeonMenu() end
        RG.ShowMenu = was
        local rows, group = {}, nil
        for _, e in ipairs(shown or {}) do
          local text = clean(e[1])
          if e.fold then group = text end
          rows[#rows + 1] = { text = text, group = not e.fold and group or nil, head = e.fold, e = e, right = clean(e.right or ""), note = clean(e.note or ""), now = e.now }
        end
        return rows
      end
      local function find(rows, name, head)
        for _, r in ipairs(rows) do if (head and r.head or not head and not r.head) and r.text:find(name, 1, true) then return r end end
      end
      local function all(rows) local t = {}; for _, r in ipairs(rows) do t[#t + 1] = (r.head and "## " or "") .. r.text end return table.concat(t, " | ") end

      -- a fresh level 58: its dungeons under "Quests to collect", the ones outlevelled folded away
      local m = menu()
      T.ok(find(m, "The next one for my level"), "the first line is still 'The next one for my level'")
      local scholo = find(m, "Scholomance")
      T.eq(scholo and scholo.group, "Quests to collect", "Scholomance has quests to collect (" .. all(m) .. ")")
      T.ok(scholo and scholo.text:find("key 0/8", 1, true), "its line has the key it's missing, in a few words (" .. tostring(scholo and scholo.text) .. ")")
      T.ok(scholo and scholo.note == "" and not scholo.text:find("Needs", 1, true), "on one line, without the dungeon some of its quests wait for")
      T.ok(scholo and not scholo.text:find("%d%d%-%d%d"), "and without a level range: your level fits")
      T.ok(scholo and scholo.right:find("^0/%d+$"), "with how many are in the log at the right, and nothing else (" .. tostring(scholo and scholo.right) .. ")")
      T.ok(scholo and scholo.e.mid == nil, "no second column: the menu stays narrow")
      -- the ones with something to do now come first, the furthest along before the rest; all waiting: last
      local last, lastPct, order = true, 2, true
      for _, r in ipairs(m) do
        if r.group == "Quests to collect" then
          local now = (r.now or 0) > 0
          if now and not last then order = false end
          local a, b = r.right:match("^(%d+)/(%d+)$")
          local pct = a and tonumber(b) > 0 and tonumber(a) / tonumber(b) or 0
          if now ~= last then lastPct = 2 end
          if pct > lastPct then order = false end
          last, lastPct = now, pct
        end
      end
      T.ok(order, "sorted: something to do now first, then by how far along (" .. all(m) .. ")")
      -- with one of its quests in the log it moves up past the untouched ones
      local take
      for _, t in ipairs(RG.PrepPlan("Lower Blackrock Spire").quests) do
        if t.state == "pickup" and #t.chain == 1 then take = t.id break end
      end
      T.ok(take, "Lower Blackrock Spire has a quest a fresh 58 can pick up")
      if take then T.accept(take) end
      RG.PrepForget()
      m = menu()
      local first
      for _, r in ipairs(m) do if r.group == "Quests to collect" then first = r break end end
      T.ok(first and first.text:find("Lower Blackrock Spire", 1, true), "a dungeon with a quest in the log leads the group (" .. tostring(first and first.text) .. ")")
      T.ok(first and first.right:find("^1/"), "counted (" .. tostring(first and first.right) .. ")")
      local below = find(m, "Below your level, quests left", true)
      T.ok(below, "the outlevelled dungeons with quests left have their own group")
      T.ok(below and below.right:find("+", 1, true), "folded: its header has a +")
      T.ok(not find(m, "Ragefire Chasm"), "and Ragefire Chasm isn't listed until it's opened")
      T.ok(not find(m, "Above your level", true), "no 'Above your level' group at 58: nothing is")
      -- a click on the header opens it, the menu stays up, and it's remembered
      if below then m = menu(below.e[2]) end
      local rfc = find(m, "Ragefire Chasm")
      T.eq(rfc and rfc.group, "Below your level, quests left", "clicking the header lists them (" .. all(m) .. ")")
      T.ok(rfc and rfc.right:find("quest", 1, true), "each with its quests left (" .. tostring(rfc and rfc.right) .. ")")
      T.eq(RG.db.prepMenuFold and RG.db.prepMenuFold.below, false, "the choice is kept")
      m = menu()
      T.ok(find(m, "Ragefire Chasm"), "and holds the next time the menu opens")
      local head = find(m, "Below your level, quests left", true)
      if head then m = menu(head.e[2]) end
      T.ok(not find(m, "Ragefire Chasm"), "a second click folds it again")

      -- where you stand, from each dungeon's plan: every quest you can get in the log -> ready (without the key that
      -- lets you in: its own group; a key for a shortcut keeps nobody out); nothing left -> done
      local plan = RG.PrepPlan
      RG.PrepPlan = function(name)
        local pl = plan(name)
        if name == "Scholomance" or name == "Blackrock Depths" then
          local c = {}
          for k, v in pairs(pl) do c[k] = v end
          c.obtained, c.ready = c.can, true
          return c
        elseif name == "Stratholme Living" then
          local c = {}
          for k, v in pairs(pl) do c[k] = v end
          c.total, c.skipped, c.obtained = 0, 0, 0
          return c
        end
        return pl
      end
      m = menu()
      scholo = find(m, "Scholomance")
      T.eq(scholo and scholo.group, "Ready to run (missing key)", "all of Scholomance's quests in the log, no Skeleton Key (" .. all(m) .. ")")
      T.ok(scholo and scholo.text:find("key 0/8", 1, true), "the line names the key (" .. tostring(scholo and scholo.text) .. ")")
      local brd = find(m, "Blackrock Depths")
      T.eq(brd and brd.group, "Ready to run", "Blackrock Depths is ready: the Shadowforge Key only opens a shortcut")
      T.ok(brd and brd.right:find("quest", 1, true), "with the quests you take in (" .. tostring(brd and brd.right) .. ")")
      local done = find(m, "Done", true)
      T.ok(done and done.right:find("+", 1, true), "a dungeon with nothing left goes under Done, folded")
      T.ok(not find(m, "Stratholme Living"), "so Stratholme Living isn't listed")
      -- ... unless it's the one you picked
      RG.db.prepDungeon = "Stratholme Living"
      RG.SetTrackerView("dungeon")
      m = menu()
      local live = find(m, "Stratholme Living")
      T.eq(live and live.group, "Done", "the dungeon you picked shows in its folded group")
      T.ok(not find(m, "Ragefire Chasm"), "the others of a folded group stay hidden")
      RG.PrepPlan = plan
      RG.db.prepDungeon = nil
      -- picking a line still switches to that dungeon
      m = menu()
      local ubrs = find(m, "Upper Blackrock Spire")
      if ubrs and ubrs.e[2] then ubrs.e[2]() end
      T.eq(RG.db.prepDungeon, "Upper Blackrock Spire", "clicking a dungeon picks it")
    end,
  },
  {
    name = "prep-dungeon-menu-above",
    about = "at a low level the dungeon menu folds everything above your level into one line",
    race = "Orc", class = "WARRIOR", level = 12,
    run = function(T)
      local RG = T.RG
      local shown
      local was = RG.ShowMenu
      RG.ShowMenu = function(e) shown = e end
      RG.TrackerDungeonMenu()
      local head, listed
      for _, e in ipairs(shown or {}) do
        if e.fold and clean(e[1]) == "Above your level" then head = e end
        if clean(e[1]):find("Scholomance", 1, true) then listed = true end
      end
      T.ok(head, "there's an 'Above your level' group")
      T.ok(not listed, "folded: Scholomance isn't listed at 12")
      if head then head[2]() end
      RG.ShowMenu = was
      local group, where
      for _, e in ipairs(shown or {}) do
        if e.fold then group = clean(e[1]) elseif clean(e[1]):find("Scholomance", 1, true) then where = group end
      end
      T.eq(where, "Above your level", "opened, Scholomance is in it")
    end,
  },
  {
    name = "prep-ready-goes-to-entrance",
    about = "a dungeon whose quests are all in the log: the card says go there and the arrow points at its entrance",
    race = "Undead", class = "WARRIOR", level = 24,
    run = function(T)
      local RG = T.RG
      RG.SetTrackerView("dungeon"); RG.db.prepDungeon = "Shadowfang Keep"
      local plan = RG.PrepPlan
      local ready = true
      RG.PrepPlan = function(name)
        if name and name ~= "Shadowfang Keep" then return plan(name) end
        return { name = "Shadowfang Keep", total = 3, obtained = 3, can = 3, handin = 0, skipped = 0, after = 0, inside = 0,
          waiting = ready and 0 or 1, ready = ready, quests = {}, keys = {}, keyq = {}, otherRuns = {} }
      end
      RG.Touch(); T.step(1)
      local obj = RG.Objective(true)
      T.eq(obj and obj.kind, "prep", "the card is how the dungeon stands")
      T.eq(obj and obj.text, "Go to Shadowfang Keep", "it says go there")
      T.ok(obj and obj.wp and obj.wp[1] == 1421 and obj.wp[2] == 44.8, "with the entrance in Silverpine Forest as its spot (" .. tostring(obj and obj.wp and table.concat(obj.wp, ",")) .. ")")
      -- short: a green READY, the dungeon's name, where the entrance is; one line in the list (the user, 2026-12-30)
      local info = RG.StepCardInfo()
      T.eq(info.verb, "Ready", "the card's chip")
      T.eq(info.title, "Shadowfang Keep", "its title")
      T.eq(info.where, "Entrance in Silverpine Forest", "its line")
      T.eq(info.why, "", "and no sentence under it")
      RG.RefreshTracker(); T.step(1)
      T.ok(T.trackerFind("^Ready for Shadowfang Keep!$"), "the list says ready in one short line")
      -- not ready (an earlier quest still to come): no spot, how it stands
      ready = false
      RG.Touch(); T.step(1)
      obj = RG.Objective(true)
      T.ok(obj and obj.kind == "prep" and not obj.wp, "not ready: no spot (" .. tostring(obj and obj.text) .. ")")
      RG.PrepPlan = plan
      RG.db.prepDungeon = nil
      RG.SetTrackerView("guide")
    end,
  },
  {
    name = "prep-brd-from-orgrimmar",
    about = "Blackrock Depths from Orgrimmar (its quests on the other continent): Kargath's givers are one stop, the route's shopping trip doesn't take over, a level 60 quest isn't 'in the run', and a chain is one line in the tracker",
    race = "Orc", class = "WARRIOR", level = 52,
    run = function(T)
      local RG = T.RG
      T.go({ 1454, 50.0, 70.0 })
      RG.SetTrackerView("dungeon"); RG.db.prepDungeon = "Blackrock Depths"; if RG.PrepForget then RG.PrepForget() end
      if RG.RouteChanged then RG.RouteChanged() end
      T.step(3)
      local kargath, where = 0, {}
      for _, st in ipairs((RG.GuidePlan() or {}).stops or {}) do
        if st.wp and st.wp[1] == 1418 then kargath = kargath + 1 end
        where[#where + 1] = tostring(st.wp and st.wp[4])
      end
      T.eq(kargath, 1, "Kargath is one stop (" .. table.concat(where, ", ") .. ")")
      local o = RG.Objective(true)
      T.ok(o and o.kind ~= "shop", "the current step is a dungeon quest, not shopping (" .. tostring(o and (o.title or o.text)) .. ")")
      local pl = RG.PrepPlan("Blackrock Depths")
      for _, t in ipairs(pl.quests) do
        if t.id == 7604 then T.ok(false, "A Binding Contract is listed (it needs the Molten Core)") end
        if (RG.QDATA[t.id] or {}).r and RG.QDATA[t.id].r > 52 then T.ok(t.state ~= "inside", t.name .. " is above your level: not 'in the run'") end
      end
      RG.RefreshTracker(); T.step(0.5)
      T.ok(trackerLine(T, "A Taste of Flame") and not trackerLine(T, "Forging the Shaft"), "A Taste of Flame's chain is one line in the tracker")
    end,
  },
  {
    name = "prep-brd-flawless-flame-beside-questie",
    about = "Blackrock Depths: Kalaran Windblade's chain (Divine Retribution, The Flawless Flame...) is done in Searing Gorge, even beside Questie, where the spots of quests away from your level are let go of: not kept 'for the run'",
    race = "Orc", class = "WARRIOR", level = 57,
    run = function(T)
      local RG = T.RG
      T.go(RG.QDATA[3441].s)
      -- (what Speed.lua does beside Questie after login, for quests away from your level)
      for _, id in ipairs({ 3441, 3442, 3443, 3452, 3453 }) do for _, o in ipairs(RG.QDATA[id].o or {}) do o[4] = nil end end
      RG.SetTrackerView("dungeon"); RG.db.prepDungeon = "Blackrock Depths"; if RG.PrepForget then RG.PrepForget() end
      if RG.RouteChanged then RG.RouteChanged() end
      T.step(3)
      for _, id in ipairs({ 3441, 3442 }) do
        if id == 3442 then T.complete(3441); T.step(2) end
        T.ok(T.accept(id), RG.QDATA[id].n .. " accepted")
        if RG.PrepForget then RG.PrepForget() end
        T.step(3)
        local r = prepRow(RG, id)
        T.ok(r and r.g == "now", RG.QDATA[id].n .. ": something to do now, not kept for the run (" .. tostring(r and r.g) .. ")")
        T.ok(not (RG.PrepRowAction(r or { s = {} }) or ""):find("in your log", 1, true), RG.QDATA[id].n .. ": not 'in your log' (" .. tostring(r and RG.PrepRowAction(r)) .. ")")
      end
    end,
  },
  {
    name = "prep-wc-glowing-shard-after-the-run",
    about = "Wailing Caverns: The Glowing Shard starts from the shard Mutanus drops; in your log, it's something to do now (Ratchet, then Falla Sagewind), not kept for the run, and the plan has a step for it. Trouble at the Docks (Mad Magglish, outside the portal) is done before the run",
    race = "Orc", class = "WARRIOR", level = 23,
    run = function(T)
      local RG = T.RG
      RG.SetTrackerView("dungeon"); RG.db.prepDungeon = "Wailing Caverns"; if RG.PrepForget then RG.PrepForget() end
      if RG.RouteChanged then RG.RouteChanged() end
      T.step(3)
      local r = prepRow(RG, 6981)
      T.ok(not r or r.g ~= "now", "before it drops, The Glowing Shard isn't something to do now (" .. tostring(r and r.g) .. ")")
      T.ok(T.accept(6981), "The Glowing Shard accepted")
      -- (as the game has it: no objectives, so complete from the moment it drops; talking to Sputtervalve is ours)
      for _, e in ipairs(T.Wd.state.log or {}) do if e.id == 6981 then e.objs = {} end end
      T.ok(RG.QuestTalksLeft(6981) ~= nil, "complete, with Sputtervalve still to talk to")
      if RG.ForgetQuestSpots then RG.ForgetQuestSpots() end
      if RG.PrepForget then RG.PrepForget() end
      T.step(3)
      local function shardStops()
        local talk, hand
        for i, st in ipairs((RG.GuidePlan() or {}).stops or {}) do
          for _, it in ipairs(st.items or {}) do
            if it.id == 6981 and it.act == "doing" and it.okind == "t" and not talk then talk = i end
            if it.id == 6981 and it.act == "turnin" and not hand then hand = i end
          end
        end
        return talk, hand
      end
      local talk, hand = shardStops()
      T.ok(talk ~= nil, "the plan has Talk to Sputtervalve")
      T.ok(talk and (not hand or hand > talk), "before the hand-in to Falla Sagewind (talk " .. tostring(talk) .. ", hand-in " .. tostring(hand) .. ")")
      -- (at Sputtervalve: the step card says what to pick in his chat window)
      T.go({ 1413, 63.0, 37.2 }); RG.MarkObjectiveDirty(); RG.RefreshTracker(); T.step(2)
      -- (Trouble at the Docks is picked up on the same dock: the stop may have both)
      local o = RG.Objective(true)
      local it
      for _, x in ipairs(o and o.stop and o.stop.items or {}) do if x.id == 6981 then it = x end end
      T.ok(it and it.id == 6981 and it.okind == "t", "at Ratchet, the step is Talk to Sputtervalve (" .. tostring(o and (o.qtitle or o.text)) .. ")")
      T.ok(T.trackerFind and T.trackerFind("Tell me about the Glowing Shard") ~= nil, "the card says to pick \"Tell me about the Glowing Shard.\"")
      -- (his chat window opened: talked to, and the hand-in is next)
      local G, guid = T.G, T.G.UnitGUID
      G.UnitGUID = function(u) if u == "npc" then return "Creature-0-0-0-0-3442-0000000001" end return guid(u) end
      T.W.fire("GOSSIP_SHOW")
      G.UnitGUID = guid
      T.ok(RG.QuestTalksLeft(6981) == nil, "talked to Sputtervalve")
      if RG.ForgetQuestSpots then RG.ForgetQuestSpots() end
      if RG.PrepForget then RG.PrepForget() end
      T.step(3)
      talk, hand = shardStops()
      T.ok(not talk and hand ~= nil, "then only the hand-in (talk " .. tostring(talk) .. ", hand-in " .. tostring(hand) .. ")")
      r = prepRow(RG, 6981)
      T.ok(r and r.g == "now", "in your log: something to do now, not kept for the run (" .. tostring(r and r.g) .. ")")
      T.ok(r and r.stop, "and the plan has a step for it")
      T.ok(not RG.PrepWork().keep[6981], "not kept")
      -- (Trouble at the Docks: Mad Magglish is in the cave outside the portal, RG.DUNGEON_OUTSIDE: picked up, done and
      -- handed in before the run, like any other quest)
      T.ok(not RG.PrepWork().keep[959], "Trouble at the Docks isn't kept for the run")
      T.ok(T.accept(959), "Trouble at the Docks accepted")
      if RG.PrepForget then RG.PrepForget() end
      T.step(3)
      local d = prepRow(RG, 959)
      T.ok(d and d.g == "now", "Trouble at the Docks in your log: something to do now (" .. tostring(d and d.g) .. ")")
      T.ok(RG.PrepWork().full[959], "done and handed in")
      -- (one of the dungeon's own quests done inside it is still kept: Deviate Hides, its hides from the run's mobs)
      if T.accept(1486) then
        if RG.PrepForget then RG.PrepForget() end
        T.step(2)
        T.ok(RG.PrepWork().keep[1486], "Deviate Hides is still kept for the run")
      end
    end,
  },
  {
    name = "prep-chain-steps-count-up",
    about = "Blackrock Depths, Kalaran Windblade's chain (to A Taste of Flame and on): as you work down it, each quest's step goes up by one and the total stays the same",
    race = "Orc", class = "WARRIOR", level = 57,
    run = function(T)
      local RG = T.RG
      RG.SetTrackerView("dungeon"); RG.db.prepDungeon = "Blackrock Depths"
      local function where(id)
        if RG.PrepForget then RG.PrepForget() end
        for _, t in ipairs(RG.PrepPlan("Blackrock Depths").quests) do
          for _, st in ipairs(t.chain) do if st.id == id and t.chain[#t.chain].id == 4024 then return st.step, st.of end end
        end
      end
      local s1, of1 = where(3441)
      T.ok(s1 and of1, "Divine Retribution is in the chain (step " .. tostring(s1) .. " of " .. tostring(of1) .. ")")
      local prev, total = s1, of1
      for _, pair in ipairs({ { 3441, 3442 }, { 3442, 3443 }, { 3443, 3452 } }) do
        T.complete(pair[1]); T.step(1)
        local s, of = where(pair[2])
        T.eq(s, prev and prev + 1, RG.QDATA[pair[2]].n .. ": the next step")
        T.eq(of, total, RG.QDATA[pair[2]].n .. ": the same total")
        prev = s
      end
    end,
  },
  {
    name = "prep-dungeon-trip-gordok",
    about = "Unfinished Gordok Business goes North, West, North: each wing's plan says what to do there, and the tooltip has its objectives",
    race = "Orc", class = "MAGE", level = 58,
    run = function(T)
      local RG = T.RG
      for _, w in ipairs({ { "Dire Maul North", "tribute run: kill King Gordok and leave Captain Kromcrush alive" }, { "Dire Maul West", "pick it up in Dire Maul North first" } }) do
        local t
        for _, q in ipairs(RG.PrepPlan(w[1]).quests) do if q.id == 7703 then t = q end end
        T.ok(t, "Unfinished Gordok Business is in " .. w[1] .. "'s plan")
        if t then
          T.ok(t.state == "inside" and t.trip and clean(t.why):find(w[2], 1, true), w[1] .. ": " .. clean(t.why))
          local tip = clean(table.concat(RG.PrepQuestDetail(t, w[1]), " | "))
          T.ok(not tip:find("inside the dungeon", 1, true), w[1] .. ": no 'inside the dungeon' giver (" .. tip .. ")")
        end
      end
      local mad
      for _, q in ipairs(RG.PrepPlan("Dire Maul West").quests) do if q.id == 7461 then mad = q end end
      if mad then
        local tip = clean(table.concat(RG.PrepQuestDetail(mad, "Dire Maul West"), " | "))
        T.ok(tip:find("Immol'thar", 1, true) and tip:find("Prince Tortheldrin", 1, true), "The Madness Within lists its bosses (" .. tip .. ")")
      end
    end,
  },
  {
    name = "raid-prep-onyxia",
    about = "Raid Prep has its own raid menu (Onyxia's Lair), not in the dungeon menu; it shows the attunement in the tracker, and the arrow follows its next quest",
    race = "Orc", class = "WARRIOR", level = 58,
    run = function(T)
      local RG = T.RG
      local shown
      local was = RG.ShowMenu
      RG.ShowMenu = function(e) shown = e end
      RG.TrackerDungeonMenu()
      local inDungeons = false
      for _, e in ipairs(shown or {}) do if clean(e[1]):find("Onyxia", 1, true) then inDungeons = true end end
      T.ok(not inDungeons, "the dungeon menu lists dungeons only")
      RG.TrackerRaidMenu()
      RG.ShowMenu = was
      local pick
      -- (Raid Prep's Onyxia's Lair, its attunement: the Raids part of the menu has Onyxia's Lair too, for its entrance)
      for _, e in ipairs(shown or {}) do if not pick and clean(e[1]):find("Onyxia's Lair", 1, true) and clean(e[1]):find("attunement", 1, true) then pick = e end end
      T.ok(pick and pick[2], "the raid menu has Onyxia's Lair's attunement")
      if not (pick and pick[2]) then return end
      pick[2](); T.step(2)
      T.eq(RG.TrackerView(), "raid", "picking it switches the tracker to raid prep")
      local o = RG.Objective(true)
      T.ok(o and o.kind == "raid" and o.id == 98325, "the objective is the chain's first quest, Blood and Thunder (" .. tostring(o and o.text) .. ")")
      T.ok(o and o.wp, "with a waypoint for the arrow")
      T.ok(T.trackerFind("Blood and Thunder"), "the tracker lists it (" .. table.concat(T.tracker(), " | ") .. ")")
      T.ok(T.trackerFind("For The Horde!"), "and the rest of the chain")
      RG.SetTrackerView("dungeon"); T.step(2)
      T.eq(RG.TrackerView(), "dungeon", "and back to dungeon quests")
    end,
  },
  {
    name = "raids-entrance",
    about = "Raids (once Raid Prep): the tracker's menu has Raid Prep and the raids; a raid with three entrances asks which, one with a single entrance goes there, the arrow follows it and the tracker shows it with its bosses; Raid Prep goes back to the attunement",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      local shown
      local was = RG.ShowMenu
      RG.ShowMenu = function(e) shown = e end
      RG.TrackerRaidMenu()
      local heads, barrow, hyjal = {}, nil, nil
      for _, e in ipairs(shown or {}) do
        if e.head then heads[#heads + 1] = clean(e[1]) end
        if clean(e[1]):find("The Barrow Deeps", 1, true) then barrow = e end
        if clean(e[1]):find("Hyjal Summit", 1, true) then hyjal = e end
      end
      T.eq(table.concat(heads, ", "), "Raid Prep, Raids", "the menu's two parts")
      T.ok(barrow and barrow[2] and hyjal and hyjal[2], "the raids are in it")
      if not (barrow and hyjal) then RG.ShowMenu = was return end
      shown = nil
      barrow[2]()
      local opts = {}
      for _, e in ipairs(shown or {}) do if not e.head then opts[#opts + 1] = clean(e[1]) end end
      T.eq(#opts, 3, "the Barrow Deeps asks which of its three entrances (" .. table.concat(opts, ", ") .. ")")
      T.ok(table.concat(opts, ", "):find("Tainted Foothills, Mount Hyjal", 1, true), "Mount Hyjal's entrance among them")
      hyjal[2](); T.step(2)
      RG.ShowMenu = was
      T.eq(RG.TrackerView(), "raid", "picking a raid switches the tracker to Raids")
      T.eq(RG.ModeName(), "Raids", "the mode is called Raids")
      local o = RG.Objective(true)
      T.ok(o and o.kind == "raid" and o.wp and o.wp[1] == 2482 and o.wp[2] == 84.0, "the objective is Hyjal Summit's entrance on Mount Hyjal (" .. tostring(o and o.text) .. ")")
      T.ok(T.trackerFind("Entrance: Nordrassil"), "the tracker shows the entrance (" .. table.concat(T.tracker(), " | ") .. ")")
      T.ok(T.trackerFind("13 bosses"), "and its bosses")
      T.ok(not T.trackerFind("Blood and Thunder"), "not the attunement")
      RG.SetRaidGo("The Barrow Deeps", 1); T.step(2)
      o = RG.Objective(true)
      T.ok(o and o.kind == "raid" and o.wp and o.wp[1] == 2482 and o.wp[2] == 68.9 and o.wp[3] == 62.5, "Mount Hyjal: the arrow to the Tainted Foothills (" .. tostring(o and o.text) .. ")")
      -- Winterspring's cave: its mouth, then the portal inside once you've reached the mouth
      RG.SetRaidGo("The Barrow Deeps", 2); T.step(2)
      o = RG.Objective(true)
      T.ok(o and o.wp and o.wp[1] == 1452 and o.wp[2] == 49.1, "Winterspring: the arrow to the cave's mouth (" .. tostring(o and o.text) .. ")")
      T.go({ 1452, 49.1, 46.7 }); T.step(1)
      o = RG.Objective(true)
      T.ok(o and o.wp and o.wp[2] == 50.9 and o.wp[3] == 54.3, "at the mouth: the arrow to the portal inside (" .. tostring(o and o.text) .. ")")
      RG.SetRaidGo(nil); T.step(2)
      o = RG.Objective(true)
      T.ok(o and o.kind == "raid" and o.id == 98325, "Raid Prep: the attunement again (" .. tostring(o and o.text) .. ")")
    end,
  },
  {
    name = "raid-prep-onyxia-alliance",
    about = "the Alliance raid prep starts with Dragonkin Menace at Morgan's Vigil",
    race = "Human", class = "PALADIN", level = 58,
    run = function(T)
      local RG = T.RG
      RG.SetTrackerView("raid"); T.step(2)
      local o = RG.Objective(true)
      T.ok(o and o.kind == "raid" and o.id == 4182 and o.wp, "the objective is Dragonkin Menace, with a waypoint (" .. tostring(o and o.text) .. ")")
      T.ok(T.trackerFind("Dragonkin Menace"), "the tracker lists it (" .. table.concat(T.tracker(), " | ") .. ")")
    end,
  },
  {
    name = "prep-dire-maul-east-felvine",
    about = "Dire Maul East's quests include Shards of the Felvine (Moonglade), with A Reliquary of Purity before it",
    race = "Orc", class = "WARRIOR", level = 56,
    run = function(T)
      local RG = T.RG
      RG.db.prepDungeon = "Dire Maul East"
      RG.SetTrackerView("dungeon"); T.step(2)
      local pl = RG.PrepPlan()
      local targets = {}
      for _, t in ipairs(pl.quests) do targets[t.id] = t end
      for id, name in pairs({ [7441] = "Pusillin and the Elder Azj'Tordin", [7489] = "Lethtendris's Web", [5526] = "Shards of the Felvine" }) do
        T.ok(targets[id], name .. " (" .. id .. ") is one of Dire Maul East's quests")
      end
      local chain = targets[5526] and targets[5526].chain or {}
      T.ok(chain[1] and chain[1].id == 5527, "A Reliquary of Purity comes first (" .. tostring(chain[1] and chain[1].id) .. ")")
    end,
  },
  {
    name = "prep-ruins-of-lordaeron",
    about = "Ruins of Lordaeron from 15: its six quests (Unending Torment once), and the quests before The New Plague (A Recipe for Death) and The Wrath of Rath'mael (Rear Guard Patrol)",
    race = "Scourge", class = "MAGE", level = 15,
    run = function(T)
      local RG = T.RG
      RG.db.prepDungeon = "Ruins of Lordaeron"
      RG.SetTrackerView("dungeon"); T.step(2)
      local pl = RG.PrepPlan()
      local targets, names = {}, {}
      for _, t in ipairs(pl.quests) do
        targets[t.id] = t
        local ch = {}
        for _, c in ipairs(t.chain) do ch[#ch + 1] = c.name .. " " .. c.id end
        names[#names + 1] = t.name .. " " .. t.id .. " [" .. table.concat(ch, ", ") .. "]"
      end
      local all = table.concat(names, " | ")
      for id, name in pairs({ [97288] = "Unending Torment", [92401] = "A Frightened Request", [95204] = "Crest of Lordaeron",
          [92421] = "Light's Justice", [95216] = "The New Plague", [92422] = "The Wrath of Rath'mael" }) do
        T.ok(targets[id], name .. " (" .. id .. ") is one of the dungeon's quests (" .. all .. ")")
      end
      local function chainHas(id, want)
        for _, c in ipairs(targets[id] and targets[id].chain or {}) do if c.name:lower() == want:lower() then return true end end
      end
      T.ok(chainHas(95216, "A Recipe for Death"), "A Recipe for Death comes before The New Plague")
      T.ok(chainHas(92422, "Rear Guard Patrol"), "Rear Guard Patrol comes before The Wrath of Rath'mael")
      local torment = 0
      for _, t in ipairs(pl.quests) do if t.name == "Unending Torment" then torment = torment + 1 end end
      T.eq(torment, 1, "Unending Torment is one quest, not one per step")
      local r = T.entry("Ruins of Lordaeron")
      T.ok(r and r.from == 15, "the dungeon is from level 15 (" .. tostring(r and r.from) .. ")")
    end,
  },
  {
    name = "prep-over-the-zone-list",
    about = "dungeon view: a quest of the dungeon's chains in your log is a step, and a click on it makes it the current one, though the Ordered Guide's list of zones has it at a later level (A Recipe For Death, 18, at 16)",
    race = "Scourge", class = "MAGE", level = 16,
    run = function(T)
      local RG = T.RG
      local ID = 451
      for _, id in ipairs({ 447, 450 }) do T.complete(id) end
      if not T.ok(T.accept(ID), "A Recipe For Death accepted") then return end
      -- (made so here: whether a race's list has the quest, and at what level, changes each time the lists are planned)
      if not T.ok(RG.ListZone() and RG.ZONE_LIST.work, "an Undead has a planned order of zones") then return end
      RG.ZONE_LIST.keep[ID], RG.ZONE_LIST.at[ID], RG.ZONE_LIST.work[ID] = true, 16, 18
      RG.TryChanged()
      T.eq(RG.ListLater(ID), 18, "the guide's list has it for later")
      RG.db.prepDungeon = "Ruins of Lordaeron"
      RG.SetTrackerView("dungeon"); T.step(2)
      local stop
      for _, st in ipairs(RG.GuidePlan().stops) do
        for _, it in ipairs(st.items) do if it.id == ID and it.act == "doing" then stop = stop or st end end
      end
      if not T.ok(stop and stop.wp, "it's a step of the dungeon's plan") then return end
      local row
      for _, r in ipairs(RG.PrepList(RG.PrepPlan(), RG.GuidePlan().stops)) do if r.s.id == ID then row = r end end
      T.ok(row and row.g == "now" and RG.PrepRowGoal(row, {}) == row, "its row goes to it on a click, not to the quest log")
      -- (from Tirisfal, beside another quest's giver: the click wins)
      T.go({ 1420, 60, 52 })
      RG.Follow(stop.wp); T.step(1)
      local o = RG.Objective(true)
      T.eq(o and o.id, ID, "clicked, it's the current step")
    end,
  },
  {
    name = "guide-recommends-dungeons",
    about = "the ordered guide never makes a dungeon its step, and has no Recommended dungeons section (the ones worth it are woven into its plan); the dungeon menu skips one and brings it back",
    race = "Orc", class = "WARRIOR", level = 15,
    run = function(T)
      local RG = T.RG
      RG.SetRouteMode("guide", true); T.step(2)
      local r = RG.CurrentRouteEntry()
      T.ok(r and r.kind == "zone", "the guide's step is a questing zone (" .. tostring(r and r.zone) .. ")")
      for _, style in ipairs({ "group", "solo" }) do
        RG.db.playStyle = style   -- (an old setting: it no longer puts dungeons in the zone order)
        local picked = false
        for _, o in ipairs(RG.SmartRankNow()) do if o.r.kind == "dungeon" then picked = true end end
        T.ok(not picked, "the zone order has no dungeons (old play style " .. style .. ")")
      end
      RG.db.playStyle = nil
      local id
      for _, q in ipairs(RG.DUNGEON_QUESTS["Ragefire Chasm"].quests or {}) do id = id or q.id end
      T.ok(id and RG.DungeonQuestHidden(id), "a dungeon quest stays out of the guide")
      local rec = RG.RecommendedDungeons()
      local e
      for _, x in ipairs(rec.list) do if x.name == "Ragefire Chasm" then e = x end end
      T.ok(e and e.left > 0, "Ragefire Chasm is recommended at 15, with quests left (" .. tostring(e and e.left) .. ")")
      -- (no section of its own: the dungeons worth it are woven into the plan, DungeonWeave.lua; the user, 2026-12-19)
      RG.RefreshTracker(); T.step(1)
      T.ok(not T.trackerFind("Recommended dungeons"), "the tracker has no Recommended dungeons section (" .. table.concat(T.tracker(), " | ") .. ")")
      T.ok(not T.trackerFind("Find a group for"), "and no find-a-group step")
      -- the dungeon menu still skips one and brings it back
      RG.SkipDungeon("Ragefire Chasm"); T.step(1)
      local shown
      local was = RG.ShowMenu
      RG.ShowMenu = function(m) shown = m end
      RG.TrackerDungeonMenu()
      RG.ShowMenu = was
      local pick
      for _, m in ipairs(shown or {}) do if clean(m[1]):find("Ragefire Chasm", 1, true) then pick = m end end
      T.ok(pick and clean(pick[1]):find("skipped", 1, true), "the dungeon menu says it's skipped")
      if pick and pick[2] then pick[2]() end
      T.ok(not RG.DungeonSkipped("Ragefire Chasm"), "picking it there brings it back")
    end,
  },
  {
    name = "prep-talk-to-giver",
    about = "a quest in your log with nothing to go and do but talk to the one who gave it (Blood and Thunder, before Warlord's Command) sends you to them, not 'to do' with nowhere to go (tools/objectives/places.json)",
    race = "Orc", class = "WARRIOR", level = 58,
    run = function(T)
      local RG = T.RG
      T.accept(98325)
      RG.PrepForget()
      RG.SetPrepDungeon("Lower Blackrock Spire"); T.step(3)
      local r = prepRow(RG, 98325)
      T.eq(r and r.g, "now", "Blood and Thunder, in your log, is something to do now")
      local it = r and r.stop and r.stop.item
      T.ok(it, "and has a step in the plan")
      T.eq(it and it.label, "Talk to Warlord Goretooth", "which is to talk to Warlord Goretooth")
      local wp = r and r.stop and r.stop.stop and r.stop.stop.wp
      T.ok(wp and wp[1] == 1418 and math.abs(wp[2] - 5.8) < 0.5 and math.abs(wp[3] - 47.5) < 0.5, "where he stands in Kargath")
      local o = RG.Objective(true)
      T.ok(o and o.wp, "the current step has somewhere to point the arrow (" .. tostring(o and o.text) .. ")")
      RG.SetRouteMode("guide", true)
    end,
  },
  {
    name = "prep-keys-horde",
    about = "Preobtain Dungeon Quests has the key a dungeon asks for: the Skeleton Key's quests for Scholomance (done and handed in, not kept), the Seal of Ascension's for Upper Blackrock Spire, a line for one that drops",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      RG.SetPrepDungeon("Scholomance"); T.step(2)
      local pl = RG.PrepPlan("Scholomance")
      local ke = pl.keys and pl.keys[1]
      T.ok(ke and ke.key.id == "scholo", "Scholomance's plan has the Skeleton Key")
      local t = ke and ke.quest
      T.ok(t and t.id == 5511 and t.keyOnly, "with The Key to Scholomance, the Horde's (" .. tostring(t and t.id) .. ")")
      if not t then return end
      T.eq(#t.chain, 8, "its chain is the 8 quests from the Bulwark")
      T.eq(t.chain[1].id, 5096, "starting with Scarlet Diversions")
      T.eq(t.chain[1].state, "pickup", "which you can pick up")
      for _, q in ipairs(pl.quests) do T.ok(q.id ~= 5511, "it isn't counted as one of Scholomance's quests (" .. q.name .. ")") end
      local work = RG.PrepWork()
      T.ok(work.full[5096] and not work.keep[5096], "Scarlet Diversions is done and handed in, not kept")
      local pk = false
      for _, x in ipairs(work.pickups) do if x.id == 5096 then pk = true end end
      T.ok(pk, "and the planner goes to pick it up")
      local last = prepRow(RG, 5511)
      T.ok(last and last.g == "key", "The Key to Scholomance waits under 'For the key' (" .. tostring(last and last.g) .. ")")
      RG.RefreshTracker(); T.step(1)
      local all = table.concat(T.tracker(), " | ")
      T.ok(trackerLine(T, "Key: Skeleton Key"), "the tracker has a line for the key (" .. all .. ")")
      T.ok(trackerLine(T, "Scarlet Diversions"), "its first quest")
      T.ok(trackerLine(T, "The Key to Scholomance"), "and its last")
      T.ok(not trackerLine(T, "Araj's Scarab"), "the ones in between stay in the tooltip")
      -- the last quest in your log is finished, not kept for the run
      T.accept(5096); T.step(2)
      pl = RG.PrepPlan("Scholomance")
      local first = prepRow(RG, 5096)
      T.ok(first and first.g == "now", "Scarlet Diversions in your log is something to do now (" .. tostring(first and first.g) .. ")")
      -- with the key: nothing about it
      T.give(13704); T.step(2)
      RG.PrepForget()
      pl = RG.PrepPlan("Scholomance")
      T.eq(#pl.keys, 0, "with the Skeleton Key in your bags the plan has no key")
      T.eq(#pl.keyq, 0, "and none of its quests")
      -- Upper Blackrock Spire: the Seal's quest is one of the dungeon's own
      pl = RG.PrepPlan("Upper Blackrock Spire")
      ke = pl.keys and pl.keys[1]
      T.ok(ke and ke.key.id == "seal" and ke.quest and ke.quest.id == 4743 and not ke.quest.keyOnly, "Upper Blackrock Spire's key is the Seal of Ascension, its quest one of the dungeon's")
      T.eq(#pl.keyq, 0, "so nothing is added beside them")
      local vael
      for _, st in ipairs(ke and ke.quest and ke.quest.chain or {}) do if st.id == 4742 then vael = st end end
      T.ok(vael and vael.key and tostring(vael.why):find("Lower Blackrock Spire", 1, true), "its first quest says it starts in Lower Blackrock Spire (" .. tostring(vael and vael.why) .. ")")
      -- one that drops: a line, no quests
      RG.SetPrepDungeon("Scarlet Monastery Cathedral"); T.step(2)
      pl = RG.PrepPlan("Scarlet Monastery Cathedral")
      ke = pl.keys and pl.keys[1]
      T.ok(ke and ke.key.id == "scarlet" and not ke.quest, "the Cathedral's key is The Scarlet Key, which drops")
      RG.RefreshTracker(); T.step(1)
      T.ok(trackerLine(T, "Key: The Scarlet Key"), "the tracker has a line for it (" .. table.concat(T.tracker(), " | ") .. ")")
      RG.SetRouteMode("guide", true)
    end,
  },
  {
    name = "prep-other-dungeon",
    about = "a quest of a chain that's done inside another dungeon (Egg Freezing, in Upper Blackrock Spire, on the way to Scholomance's Dawn's Gambit) is listed under 'Needs another dungeon first' with that dungeon; a click switches to it, where it's kept for the run",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      for _, id in ipairs({ 4726, 4808, 4809, 4810 }) do T.complete(id) end
      T.accept(4734)
      -- (the quest data has no objective for it, so the simulated world calls it finished: in the game it isn't until
      -- the Eggscilliscope is tested in the Rookery, and the quest log files it under Blackrock Spire)
      local was = RG.MyQuests
      RG.MyQuests = function(...)
        local l = was(...)
        for _, q in ipairs(l) do if q.id == 4734 then q.complete, q.zone = false, "Blackrock Spire" end end
        return l
      end
      RG.PrepForget()
      RG.SetPrepDungeon("Scholomance"); T.step(2)
      local r = prepRow(RG, 4734)
      T.eq(r and r.g, "other", "Egg Freezing, in your log, is under 'Needs another dungeon first'")
      T.eq(r and r.s.other, "Upper Blackrock Spire", "which is Upper Blackrock Spire")
      local work = RG.PrepWork()
      T.ok(work.keep[4734] and not work.full[4734], "it's kept, not something to go and do")
      local dawn = prepRow(RG, 4771)
      T.eq(dawn and dawn.g, "wait", "Dawn's Gambit waits for an earlier quest")
      local pl = RG.PrepPlan()
      T.eq(pl.otherRuns[1], "Upper Blackrock Spire", "the plan says it waits for Upper Blackrock Spire")
      T.ok(RG.PrepWaitText(pl):find("1 waits for Upper Blackrock Spire", 1, true), "in words (" .. RG.PrepWaitText(pl) .. ")")
      RG.RefreshTracker(); T.step(1)
      T.ok(T.trackerFind("Needs another dungeon first"), "the tracker has the group (" .. table.concat(T.tracker(), " | ") .. ")")
      local line = trackerLine(T, "Egg Freezing")
      T.ok(line and line.right and clean(line.right:GetText()):find("Upper Blackrock Spire", 1, true), "its line names the dungeon")
      if line and line.onClick then line.onClick(); T.step(2) end
      T.eq(RG.PrepDungeon(), "Upper Blackrock Spire", "a click switches to Upper Blackrock Spire's quests")
      r = prepRow(RG, 4734)
      T.eq(r and r.g, "have", "where Egg Freezing is in your log, kept for the run")
      local egg = prepRow(RG, 4735)
      T.eq(egg and egg.g, "after", "and Egg Collection comes after the run")
      RG.MyQuests = was
      RG.SetRouteMode("guide", true)
    end,
  },
  {
    name = "prep-starts-other-dungeon",
    about = "a dungeon's own quest that's picked up inside another dungeon (Arcane Refreshment: Lorekeeper Lydros in Dire Maul West, Hydrospawn in Dire Maul East) is under 'Needs another dungeon first' with that dungeon; in the one it starts in, it's picked up in the run",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      RG.PrepForget()
      RG.SetPrepDungeon("Dire Maul East"); T.step(2)
      local r = prepRow(RG, 7463)
      T.eq(r and r.g, "other", "on Dire Maul East, Arcane Refreshment is under 'Needs another dungeon first'")
      T.eq(r and r.s.other, "Dire Maul West", "which is Dire Maul West")
      T.ok(r and r.s.why and r.s.why:find("Dire Maul West first", 1, true), "and says to pick it up there (" .. tostring(r and r.s.why) .. ")")
      local pl = RG.PrepPlan()
      T.ok(RG.PrepWaitText(pl):find("waits for Dire Maul West", 1, true), "the plan says it waits for Dire Maul West (" .. RG.PrepWaitText(pl) .. ")")
      RG.RefreshTracker(); T.step(1)
      local line = trackerLine(T, "Arcane Refreshment")
      T.ok(line and line.right and clean(line.right:GetText()):find("Dire Maul West", 1, true), "its line names the dungeon")
      if line and line.onClick then line.onClick(); T.step(2) end
      T.eq(RG.PrepDungeon(), "Dire Maul West", "a click switches to Dire Maul West's quests")
      r = prepRow(RG, 7463)
      T.eq(r and r.g, "inside", "where it's picked up in the run")
      T.ok(r and r.s.why and r.s.why:find("Lydros", 1, true), "from Lorekeeper Lydros (" .. tostring(r and r.s.why) .. ")")
      RG.SetRouteMode("guide", true)
    end,
  },
  {
    name = "prep-keys-alliance",
    about = "the Alliance's Skeleton Key chain (Chillwind Camp) is in Scholomance's plan",
    race = "Human", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      local pl = RG.PrepPlan("Scholomance")
      local t = pl.keys and pl.keys[1] and pl.keys[1].quest
      T.ok(t and t.id == 5505 and t.keyOnly, "The Key to Scholomance, the Alliance's (" .. tostring(t and t.id) .. ")")
      T.eq(t and #t.chain, 8, "its chain is the 8 quests from Chillwind Camp")
      T.eq(t and t.chain[1] and t.chain[1].id, 5092, "starting with Clear the Way")
    end,
  },
  {
    name = "prep-dungeon-list",
    about = "Blackrock Depths lists the hand-written quests (by name in Routes/Horde.lua) and the ones picked up inside, but not a breadcrumb as a quest of its own",
    race = "Orc", class = "WARRIOR", level = 53,
    run = function(T)
      local RG = T.RG
      RG.db.prepDungeon = "Blackrock Depths"
      RG.SetTrackerView("dungeon"); T.step(2)
      local pl = RG.PrepPlan()
      local targets, steps = {}, {}
      for _, t in ipairs(pl.quests) do
        targets[t.id] = t
        for _, s in ipairs(t.chain) do steps[s.id] = s end
      end
      for id, name in pairs({ [4134] = "Lost Thunderbrew Recipe", [3907] = "Disharmony of Fire", [3802] = "Dark Iron Legacy",
          [4136] = "Ribbly Screwspigot", [4123] = "The Heart of the Mountain" }) do
        T.ok(targets[id], name .. " (" .. id .. ") is one of the dungeon's quests")
      end
      T.ok(targets[3802] and targets[3802].chain[1].id == 3801, "the first Dark Iron Legacy comes before the second")
      T.ok(not targets[4133], "Vivian Lagrave (a breadcrumb to Lost Thunderbrew Recipe) isn't one of the dungeon's own quests")
      T.ok(not targets[4324], "nor Yuka Screwspigot (a breadcrumb to Ribbly Screwspigot)")
      T.eq(steps[4201] and steps[4201].state, "inside", "The Love Potion is picked up inside the dungeon")
      T.ok(pl.can > 0 and pl.can < pl.total, "the count is of the quests you can get before the run (" .. pl.can .. " of " .. pl.total .. ")")
    end,
  },
  {
    name = "prep-other-continent",
    about = "preparing for Blackrock Depths from Kalimdor: the current step is the first thing to do for it in the Eastern Kingdoms, not 'nothing to do'",
    race = "Orc", class = "WARRIOR", level = 53,
    run = function(T)
      local RG = T.RG
      T.accept(3906)   -- Disharmony of Flame (Badlands)
      RG.db.prepDungeon = "Blackrock Depths"
      RG.SetTrackerView("dungeon"); T.step(2)
      T.go({ 1454, 45, 60 }); T.step(2)   -- Orgrimmar
      local obj = RG.Objective(true)
      local work = RG.PrepWork()
      T.ok(obj and obj.kind ~= "prep" and obj.id and (work.full[obj.id] or work.keep[obj.id]), "the current step is one of the dungeon's chains (" .. tostring(obj and (obj.qtitle or obj.text)) .. ")")
      T.ok(obj and obj.wp and RG.MapZone(obj.wp[1]) ~= "Orgrimmar", "and the arrow points to it (" .. tostring(obj and obj.wp and RG.MapZone(obj.wp[1])) .. ")")
      RG.RefreshTracker(); T.step(1)
      T.ok(not T.trackerFind("Nothing to go and do right now"), "the tracker doesn't say there's nothing to do: " .. table.concat(T.tracker(), " | "))
      local r = prepRow(RG, 3906)
      T.eq(r and r.g, "now", "Disharmony of Flame, in your log, is one to do now")
    end,
  },
  {
    name = "prep-list-order",
    about = "the dungeon view lists every quest once, one per line, each after the quests it needs, the ones to do now first",
    race = "Orc", class = "WARRIOR", level = 53,
    run = function(T)
      local RG = T.RG
      T.accept(3906)
      RG.db.prepDungeon = "Blackrock Depths"
      RG.SetTrackerView("dungeon"); T.step(2)
      T.go({ 1418, 6.0, 47.0 }); T.step(2)   -- Kargath
      local stops = (RG.GuidePlan() or {}).stops or {}
      local rows = RG.PrepList(nil, stops)
      local pos, bad, back, rank = {}, nil, nil, { now = 1, key = 1.5, wait = 2, level = 3, have = 4, inside = 5, after = 6 }
      for i, r in ipairs(rows) do
        if pos[r.s.id] then bad = r.s.name end
        pos[r.s.id] = i
        if i > 1 and rank[rows[i - 1].g] > rank[r.g] then back = r.s.name end
      end
      T.ok(#rows > 10 and not bad, "every quest once (" .. #rows .. " lines; " .. tostring(bad) .. " twice)")
      T.ok(not back, "the groups in order: now, for the key, later, level, in your log, in the run, after the run (" .. tostring(back) .. ")")
      local early
      for i, r in ipairs(rows) do
        for _, p in ipairs(r.before) do if pos[p] and pos[p] > i then early = r.s.name end end
      end
      T.ok(not early, "each quest comes after the ones it needs (" .. tostring(early) .. " came first)")
      local obj = RG.Objective(true)
      local firstIsCur = false
      for _, it in ipairs(obj and obj.stop and obj.stop.items or {}) do if rows[1] and it.id == rows[1].s.id then firstIsCur = true end end
      T.ok(firstIsCur, "the first quest of the list is the current step's (" .. tostring(rows[1] and rows[1].s.name) .. ", " .. tostring(obj and obj.qtitle) .. ")")
      RG.RefreshTracker(); T.step(1)
      local joined
      for _, t in ipairs(T.tracker()) do if t:find("›", 1, true) then joined = t end end
      T.ok(not joined, "no line names several quests (" .. tostring(joined) .. ")")
    end,
  },
  {
    name = "prep-list-groups",
    about = "the dungeon view's quests come in groups, each under a line with its name and how many; a click folds a group away, and they're all open when the tracker loads",
    race = "Orc", class = "WARRIOR", level = 53,
    run = function(T)
      local RG = T.RG
      T.accept(3906)   -- Disharmony of Flame
      RG.db.prepDungeon = "Blackrock Depths"
      RG.SetTrackerView("dungeon"); T.step(2)
      T.go({ 1418, 6.0, 47.0 }); T.step(2)   -- Kargath
      RG.RefreshTracker(); T.step(1)
      local now = trackerLine(T, "To do now")
      T.ok(now and now.onClick, "the quests to do now are under a line of their own")
      local inside = trackerLine(T, "Picked up in the run")
      T.ok(inside and inside.onClick, "and so are the ones picked up in the run")
      T.ok(trackerLine(T, "The Love Potion"), "open to begin with: The Love Potion is listed")
      local potion = T.trackerFind("The Love Potion") or ""
      T.ok(not potion:find("in the run", 1, true), "a line under a group doesn't repeat what the group is (" .. potion .. ")")
      if inside and inside.onClick then inside.onClick(); T.step(1) end
      T.ok(not trackerLine(T, "The Love Potion"), "a click folds the group away")
      T.ok(trackerLine(T, "Disharmony of Flame"), "the other groups stay")
      local folded = trackerLine(T, "Picked up in the run")
      T.ok(folded and clean(folded.text:GetText()):find("^%+ "), "and its line says it's folded (+)")
      T.ok(not RG.db.trackerFold or not RG.db.trackerFold.inside, "the fold isn't saved: it's open again at the next login")
      if folded and folded.onClick then folded.onClick(); T.step(1) end
      T.ok(trackerLine(T, "The Love Potion"), "a second click shows it again")
    end,
  },
  {
    name = "prep-click-quest",
    about = "clicking a quest of the dungeon view makes it the current step; clicking one that waits leads to the quest it waits on",
    race = "Orc", class = "WARRIOR", level = 53,
    run = function(T)
      local RG = T.RG
      T.accept(3906)   -- Disharmony of Flame
      RG.db.prepDungeon = "Blackrock Depths"
      RG.SetTrackerView("dungeon"); T.step(2)
      T.go({ 1418, 25.9, 44.9 }); T.step(2)   -- Lotwil Veriatus's hill in the Badlands, away from Kargath
      RG.RefreshTracker(); T.step(1)
      local b = trackerLine(T, "Disharmony of Flame")
      T.ok(b and b.onClick, "Disharmony of Flame has a line to click")
      if b and b.onClick then b.onClick(); T.step(1) end
      local obj = RG.Objective(true)
      T.eq(obj and obj.id, 3906, "and clicking it makes it the current step (" .. tostring(obj and obj.text) .. ")")
      -- The Last Element waits on Disharmony of Flame: clicking it leads there too
      RG.PickManually(nil); T.step(1)
      RG.RefreshTracker(); T.step(1)
      local b2 = trackerLine(T, "The Last Element")
      T.ok(b2 and b2.onClick, "The Last Element has a line to click")
      if b2 and b2.onClick then b2.onClick(); T.step(1) end
      obj = RG.Objective(true)
      T.eq(obj and obj.id, 3906, "clicking The Last Element (after Disharmony of Flame) leads to Disharmony of Flame (" .. tostring(obj and obj.text) .. ")")
    end,
  },
  {
    name = "prep-plan-chains",
    about = "preparing for Blackrock Depths lists its quests, each with the chain that comes first, and skipping a quest skips the rest of its chain",
    race = "Orc", class = "WARRIOR", level = 50,
    run = function(T)
      local RG = T.RG
      RG.db.prepDungeon = "Blackrock Depths"
      RG.SetTrackerView("dungeon"); T.step(2)
      T.eq(RG.TrackerView(), "dungeon", "the tracker preobtains dungeon quests")
      local pl = RG.PrepPlan()
      T.eq(pl.name, "Blackrock Depths", "for the dungeon picked")
      T.ok(pl.total > 0, "with quests to collect (" .. pl.total .. ")")
      -- a quest with a chain before it
      local withChain
      for _, t in ipairs(pl.quests) do if #t.chain > 1 and t.state ~= "after" then withChain = t break end end
      T.ok(withChain, "one of them has quests that come first")
      if withChain then
        local last = withChain.chain[#withChain.chain]
        T.ok(last.target and last.id == withChain.id, "the chain ends with the dungeon's own quest")
        T.ok(not withChain.chain[1].target, "and starts with an earlier quest")
        -- skip the first quest of the chain: the whole chain is skipped
        RG.PrepSkip(withChain.chain[1].id, true); T.step(1)
        local again
        for _, t in ipairs(RG.PrepPlan().quests) do if t.id == withChain.id then again = t end end
        T.eq(again and again.state, "skipped", "skipping its first quest skips the dungeon's quest too")
        RG.PrepSkip(withChain.chain[1].id, false); T.step(1)
        for _, t in ipairs(RG.PrepPlan().quests) do if t.id == withChain.id then again = t end end
        T.ok(again and again.state ~= "skipped", "and bringing it back brings the chain back")
      end
      -- the list: a quest several chains share is one line
      local seen, dup = {}, nil
      for _, row in ipairs(RG.PrepList()) do
        if seen[row.s.id] then dup = row.s.name end
        seen[row.s.id] = true
      end
      T.ok(not dup, "every quest is on one line of the list (" .. tostring(dup) .. " came twice)")
      -- the steps: in the Badlands, the trip starts with something from the chains
      T.go({ 1418, 6.0, 47.0 }); T.step(2)
      RG.Objective(true)
      local stops = (RG.GuidePlan() or {}).stops or {}
      T.ok(#stops > 0, "there are steps to take (" .. #stops .. ")")
      local w = RG.PrepWork()
      local first = stops[1] and stops[1].items[1]
      T.ok(first and first.id and (w.full[first.id] or w.keep[first.id]), "the first step is one of the chains (" .. tostring(first and RG.PrepStepText(first)) .. ")")
      -- the tracker: the dungeon picker and the quests
      RG.RefreshTracker(); T.step(1)
      T.ok(T.trackerFind("Selected Dungeon: Blackrock Depths"), "the line under the header says which dungeon: " .. table.concat(T.tracker(), " | "))
      T.ok(T.trackerFind("Quests · Blackrock Depths"), "and the tracker lists the quests")
      -- the planner only picks from the chains: whatever the current step is, it's one of them (or how it stands)
      local obj = RG.Objective(true)
      local work = RG.PrepWork()
      local okObj = not obj or obj.kind == "prep" or (obj.id and (work.full[obj.id] or work.keep[obj.id])) or false
      T.ok(okObj, "the current step is one of the dungeon's chains (" .. tostring(obj and (obj.qtitle or obj.text)) .. ")")
      -- Journey > Dungeon quests draws
      RG.ShowTab("dungeons"); T.step(1)
      local page = clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), "\n"))
      T.ok(not page:find("This page hit an error", 1, true), "the Dungeon quests page draws without an error")
      T.ok(page:find("Blackrock Depths", 1, true), "and shows the dungeon")
      -- back to the guide
      RG.SetTrackerView("guide"); T.step(1)
      T.eq(RG.TrackerView(), "guide", "picking the guide leaves the dungeon view")
    end,
  },
  {
    name = "guide-button-opens-section",
    about = "the tracker's guide button opens the part of the main window for what it follows",
    race = "Orc", class = "WARRIOR", level = 20,
    run = function(T)
      local RG = T.RG
      RG.ShowTab("settings"); T.step(1)
      local tr = T.W.G.WaypathTracker
      local btn = tr and tr.guideBtn
      T.ok(btn, "the guide button is on the tracker")
      if not btn then return end
      RG.SetTrackerView("guide"); T.step(1)
      btn:GetScript("OnClick")(btn, "LeftButton"); T.step(1)
      T.ok(RG.UIState.tab == "route" or RG.UIState.tab == "dungeons" or RG.UIState.tab == "plan" or RG.UIState.tab == "flights", "the guide opens Journey (" .. tostring(RG.UIState.tab) .. ")")
      RG.SetTrackerView("prof"); T.step(1)
      btn:GetScript("OnClick")(btn, "LeftButton"); T.step(1)
      T.eq(RG.UIState.tab, "prof", "professions open the Professions page")
      RG.SetTrackerView("dungeon"); T.step(1)
      btn:GetScript("OnClick")(btn, "LeftButton"); T.step(1)
      T.eq(RG.UIState.tab, "dungeons", "dungeon quests open the Dungeon quests page")
    end,
  },
  {
    name = "keys-on-keyring",
    about = "a key on the keyring counts as had: Forever's keyring is the bag Enum.BagIndex.Keyring names (not classic's -2), and GetItemCount leaves it out",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG, G = T.RG, T.W.G
      local C, E = T.W.apis.C_Container, rawget(G, "Enum").BagIndex
      local wasSlots, wasID, wasKR = rawget(C, "GetContainerNumSlots"), rawget(C, "GetContainerItemID"), rawget(E, "Keyring")
      rawset(E, "Keyring", -1)
      C.GetContainerNumSlots = function(bag) return bag == -1 and 8 or wasSlots(bag) end
      C.GetContainerItemID = function(bag, slot) if bag == -1 then return ({ 18249, 12382 })[slot] end return wasID(bag, slot) end
      T.ok(RG.KeyState("crescent").have, "the Crescent Key on the keyring is had")
      T.ok(RG.KeyState("city").have, "the Key to the City on the keyring is had")
      T.ok(not RG.KeyState("scarlet").have, "the Scarlet Key, not on it, isn't")
      C.GetContainerNumSlots, C.GetContainerItemID = wasSlots, wasID
      rawset(E, "Keyring", wasKR)
    end,
  },
  {
    name = "prep-in-the-run",
    about = "in a dungeon, its quests kept for the run show their objectives under them and the header how many are done; a finished one is under Hand in after the run, and to do now once you're out (the planner's step), the dungeon menu lists it under Quests to hand in",
    race = "Undead", class = "WARRIOR", level = 22,
    run = function(T)
      local RG, G = T.RG, T.G
      RG.SetPrepDungeon("Ruins of Lordaeron"); T.step(2)
      local pl = RG.PrepPlan("Ruins of Lordaeron")
      local ids = {}
      for _, t in ipairs(pl.quests) do
        if t.state == "pickup" and #t.chain == 1 then ids[#ids + 1] = t.id end
      end
      T.ok(#ids >= 2, "Ruins of Lordaeron has quests to pick up at 22 (" .. #ids .. ")")
      for _, id in ipairs(ids) do T.accept(id) end
      RG.PrepForget()
      -- (the ones kept for the run, with objectives: a quest with a step outside the dungeon is something to do now)
      local kept, why = {}, {}
      for _, id in ipairs(ids) do
        local r = prepRow(RG, id)
        local w = RG.QuestObjectiveWords(id)
        if r and r.g == "have" and w[1] and w[1].text then kept[#kept + 1] = id
        else why[#why + 1] = T.quest(id).n .. " " .. tostring(r and r.g) .. " " .. #w end
      end
      -- (one the game gives no objectives, a delivery, reads as complete from the start: still kept for the run)
      for _, id in ipairs(ids) do
        local w = RG.QuestObjectiveWords(id)
        if not w[1] then T.eq(prepRow(RG, id) and prepRow(RG, id).g, "have", T.quest(id).n .. ", no objectives, is kept for the run") end
      end
      T.ok(#kept >= 1, "one or more is kept for the run, with objectives (" .. #kept .. "; not: " .. table.concat(why, ", ") .. ")")
      if #kept < 1 then return end
      local accepted = ids
      ids = kept
      local r
      local name1 = T.quest(ids[1]).n
      local obj1 = RG.QuestObjectiveWords(ids[1])[1].text
      -- outside, before the run: no objective lines
      RG.RefreshTracker(); T.step(1)
      T.ok(not trackerLine(T, obj1), "outside, its objective isn't under it (" .. table.concat(T.tracker(), " | ") .. ")")
      -- inside the dungeon
      local was = rawget(G, "IsInInstance")
      rawset(G, "IsInInstance", function() return true, "party" end)
      RG.RefreshTracker(); T.step(1)
      local all = table.concat(T.tracker(), " | ")
      T.ok(trackerLine(T, obj1), "in the run, its objective is under it (" .. all .. ")")
      pl = RG.PrepPlan("Ruins of Lordaeron")
      local before = pl.handin
      T.ok(all:find(before .. "/" .. pl.obtained .. " done", 1, true), "the header says how many are done")
      T.ok(not all:find("Ready for Ruins", 1, true), "and not that you're ready for the run")
      -- one done
      T.work(ids[1]); T.step(2)
      RG.PrepForget()
      pl = RG.PrepPlan("Ruins of Lordaeron")
      r = prepRow(RG, ids[1])
      T.eq(r and r.s.state, "ready", name1 .. ", done, is ready")
      T.eq(r and r.g, "handin", "and handed in after the run, not to do now")
      T.ok(r and clean(RG.PrepRowAction(r)) == "hand in", "which is to hand it in (" .. clean(r and RG.PrepRowAction(r)) .. ")")
      T.eq(pl.handin, before + 1, "the plan counts one more to hand in")
      T.ok(RG.PrepWork().full[ids[1]], "the planner hands it in")
      RG.RefreshTracker(); T.step(1)
      all = table.concat(T.tracker(), " | ")
      T.ok(all:find((before + 1) .. "/" .. pl.obtained .. " done", 1, true), "the header says one more is done (" .. all .. ")")
      T.ok(trackerLine(T, "Hand in after the run"), "it's under Hand in after the run")
      T.ok(not trackerLine(T, "To do now"), "and nothing is to do now in there")
      -- all done, outside again
      for _, id in ipairs(accepted) do if id ~= ids[1] then T.work(id) end end
      rawset(G, "IsInInstance", was)
      T.step(2); RG.PrepForget(); RG.RefreshTracker(); T.step(1)
      all = table.concat(T.tracker(), " | ")
      T.ok(trackerLine(T, "To do now") and not trackerLine(T, "Hand in after the run"), "out of the dungeon, they're to do now")
      for _, id in ipairs(ids) do
        T.ok(all:find(T.quest(id).n .. " | hand in", 1, true), "out of the dungeon, " .. T.quest(id).n .. " is to hand in (" .. all .. ")")
      end
      -- (the planner has a step for each, with somewhere to point the arrow)
      local turn = {}
      for _, st in ipairs((RG.GuidePlan() or {}).stops or {}) do
        for _, it in ipairs(st.items or {}) do if it.act == "turnin" and it.id and st.wp then turn[it.id] = true end end
      end
      for _, id in ipairs(ids) do T.ok(turn[id], "the plan has a step to hand in " .. T.quest(id).n) end
      pl = RG.PrepPlan("Ruins of Lordaeron")
      local shown
      local wasMenu = RG.ShowMenu
      RG.ShowMenu = function(e) shown = e end
      RG.TrackerDungeonMenu()
      RG.ShowMenu = wasMenu
      local menu = {}
      for _, e in ipairs(shown or {}) do menu[#menu + 1] = clean(e[1]) .. (e.right and (" [" .. clean(e.right) .. "]") or "") end
      local m = table.concat(menu, " | ")
      T.ok(m:find("Quests to hand in", 1, true) and m:find("Ruins of Lordaeron [" .. pl.handin .. " to hand in]", 1, true),
        "the dungeon menu lists it under Quests to hand in (" .. m .. ")")
      RG.SetRouteMode("guide", true)
    end,
  },
  {
    name = "prep-starter-in-bags",
    about = "Ruins of Lordaeron: the items that start Unending Torment and Crest of Lordaeron, looted, put them at the top of To do now with the item to click and a button; before, and once taken, they're not",
    race = "Undead", class = "WARRIOR", level = 22,
    run = function(T)
      local RG, G = T.RG, T.G
      local TORMENT, CREST = 97288, 95204
      RG.SetPrepDungeon("Ruins of Lordaeron"); T.step(2)
      local was = rawget(G, "IsInInstance")
      rawset(G, "IsInInstance", function() return true, "party" end)
      RG.RefreshTracker(); T.step(1)
      for _, id in ipairs({ TORMENT, CREST }) do
        local r = prepRow(RG, id)
        T.eq(r and r.g, "inside", T.quest(id).n .. ", not looted: picked up in the run")
      end
      -- (no RG.PrepForget: the item coming into the bags is what the plan has to notice)
      T.give(280438); T.give(275521); T.step(2)
      for _, id in ipairs({ TORMENT, CREST }) do
        local r = prepRow(RG, id)
        T.eq(r and r.g, "now", T.quest(id).n .. ", its item in your bags: to do now")
        T.eq(clean(r and RG.PrepRowAction(r)), "start it", "which is to start it")
        T.ok(r and r.s.held and r.s.held.name and trackerLine(T, "Click " .. r.s.held.name .. " in your bags"),
          "the tracker says which item to click (" .. table.concat(T.tracker(), " | ") .. ")")
      end
      T.ok((G.WaypathTracker or RG.tracker).itemsShown == 2, "with a button each")
      T.ok(T.Wd.accept(TORMENT, true), "Unending Torment started"); T.step(2)
      local r = prepRow(RG, TORMENT)
      T.ok(not (r and r.s.held), "in your log: nothing left to start (" .. tostring(r and r.g) .. ")")
      rawset(G, "IsInInstance", was)
      RG.SetRouteMode("guide", true)
    end,
  },
  {
    name = "prep-handed-in-inside",
    about = "Ragefire Chasm: Searching for the Lost Satchel is handed in at a corpse inside, so in your log it's kept for the run, not 'hand in' to do now, and Returning the Lost Satchel is picked up in the run",
    race = "Orc", class = "WARRIOR", level = 19,
    run = function(T)
      local RG = T.RG
      RG.SetPrepDungeon("Ragefire Chasm"); T.step(2)
      local r = prepRow(RG, 5722)
      T.eq(r and r.g, "now", "not picked up yet: to do now")
      T.eq(prepRow(RG, 5724) and prepRow(RG, 5724).g, "inside", "Returning the Lost Satchel: picked up in the run")
      T.ok(T.accept(5722), "Searching for the Lost Satchel accepted")
      RG.PrepForget(); T.step(3)
      r = prepRow(RG, 5722)
      T.eq(r and r.g, "have", "in your log: kept for the run")
      T.eq(r and r.s.state, "have", "and not one to hand in")
      T.ok(RG.PrepWork().keep[5722] and not RG.PrepWork().full[5722], "the planner keeps it too")
      T.eq(prepRow(RG, 5724) and prepRow(RG, 5724).g, "inside", "Returning the Lost Satchel is still picked up in the run")
      RG.SetRouteMode("guide", true)
    end,
  },
  {
    name = "prep-door-quests-last",
    about = "Wailing Caverns: Serpentbloom and Trouble at the Docks, done in the cave before the portal, are things to do now but come after every other quest (Altered Beings), also standing at the cave and when one of them was the step before; skipping the other quest brings them up",
    race = "Orc", class = "WARRIOR", level = 20,
    run = function(T)
      local RG = T.RG
      RG.SetPrepDungeon("Wailing Caverns"); T.step(2)
      T.ok(T.accept(962), "Serpentbloom accepted"); T.ok(T.accept(959), "Trouble at the Docks accepted")
      T.go({ 1413, 46.8, 34.7 })
      -- (the dungeon's other quests and their chains, skipped: one's giver is beside the cave)
      local function skipOthers()
        local ids = {}
        for _, t in ipairs(RG.PrepPlan().quests) do for _, s in ipairs(t.chain) do ids[s.id] = true end end
        for id in pairs(ids) do if id ~= 962 and id ~= 959 and id ~= 880 then RG.PrepSkip(id, true) end end
        RG.MarkObjectiveDirty(); T.step(2)
      end
      RG.PrepForget(); T.step(2); skipOthers()
      local o = RG.Objective(true)
      T.ok(o and (o.id == 962 or o.id == 959), "nothing else to do: the cave is the step (" .. tostring(o and (o.qtitle or o.text)) .. ")")
      -- (the two share a stop: a click on either puts that one on the card, and only its line is lit; in the Dungeons
      -- view, then with a right-click in My Quest Log. The user, 2026-12-31)
      local shared = false
      for _, st in ipairs(RG.GuidePlan().stops) do
        local a, b
        for _, it in ipairs(st.items) do if it.act == "doing" then a, b = a or it.id == 962, b or it.id == 959 end end
        shared = shared or (a and b)
      end
      T.ok(shared, "the two are one stop")
      for _, view in ipairs({ "dungeon", "log" }) do
        RG.SetTrackerView(view); T.step(2)
        for _, id in ipairs({ 959, 962, 959 }) do
          local name = RG.QDATA[id].n
          local function line(want)
            for _, b in ipairs({ T.W.G.WaypathTracker.body:GetChildren() }) do
              if b:IsShown() and b.text and clean(b.text:GetText()):find("%] .*" .. want) then return b end
            end
          end
          local b = line(name)
          local click = b and (view == "dungeon" and b.onClick or b.onRightClick)
          T.ok(click, view .. ": " .. name .. " has a line to click")
          if click then click(); T.step(1) end
          o = RG.Objective(true)
          T.eq(o and o.id, id, view .. ": a click on " .. name .. " puts it on the card")
          if view == "dungeon" then
            local on, off = line(name), line(RG.QDATA[id == 959 and 962 or 959].n)
            T.ok(on and on.band:IsShown() and off and not off.band:IsShown(), name .. ": the only line lit")
          end
        end
      end
      RG.PickManually(nil); RG.SetPrepDungeon("Wailing Caverns"); RG.SetTrackerView("dungeon"); T.step(2)
      T.Wd.state.done[877] = true
      T.ok(T.accept(880), "Altered Beings accepted"); T.go({ 1413, 46.8, 34.7 })
      RG.PrepForget(); RG.MarkObjectiveDirty(); T.step(3); skipOthers()
      o = RG.Objective(true)
      T.eq(o and o.id, 880, "at the cave, the step is Altered Beings (" .. tostring(o and (o.qtitle or o.text)) .. ")")
      local first = {}
      for i, st in ipairs(RG.GuidePlan().stops) do
        for _, it in ipairs(st.items) do if it.act == "doing" and not first[it.id] then first[it.id] = i end end
      end
      T.ok(first[880] and first[962] and first[959], "all three are in the plan")
      T.ok((first[880] or 99) < math.min(first[962] or 0, first[959] or 0), "the two in the cave after it")
      local a, ai = prepRow(RG, 880)
      for _, id in ipairs({ 962, 959 }) do
        local r, i = prepRow(RG, id)
        T.eq(r and r.g, "now", RG.QDATA[id].n .. ": still something to do now")
        T.ok(a and i and ai < i, RG.QDATA[id].n .. ": listed after Altered Beings")
      end
      -- (from the other continent, too)
      T.go({ 1458, 66, 44 }); RG.MarkObjectiveDirty(); T.step(2)
      local seen880, early = false, false
      for _, st in ipairs(RG.GuidePlan().stops) do
        for _, it in ipairs(st.items) do
          if it.id == 880 then seen880 = true elseif (it.id == 962 or it.id == 959) and not seen880 then early = true end
        end
      end
      T.ok(seen880 and not early, "from Undercity: Altered Beings before the two in the cave")
      T.go({ 1413, 46.8, 34.7 }); RG.MarkObjectiveDirty(); T.step(2)
      RG.SkipQuest(RG.QDATA[880].n); T.step(2)
      o = RG.Objective(true)
      T.ok(o and (o.id == 962 or o.id == 959), "Altered Beings skipped: the cave comes up (" .. tostring(o and (o.qtitle or o.text)) .. ")")
      RG.SetRouteMode("guide", true)
    end,
  },
  {
    name = "prep-outside-the-portal",
    about = "Blackfathom Deeps: The Essence of Aku'Mai and Allegiance to the Old Gods (the Damp Note) are done in the cave before the portal and handed in at Zoram'gar before the run (RG.DUNGEON_OUTSIDE), their rows say where (0/20 · cave, hand in · Zoram'gar), and the hand-in gives Lorgus Jett's quest, kept for the run",
    race = "Orc", class = "WARRIOR", level = 23,
    run = function(T)
      local RG = T.RG
      RG.SetPrepDungeon("Blackfathom Deeps"); T.step(2)
      T.ok(T.accept(6563), "The Essence of Aku'Mai accepted")
      -- (from the Damp Note in your bags, looted in the cave)
      T.ok(T.Wd.accept(6564, true), "Allegiance to the Old Gods (the Damp Note) accepted"); T.step(1)
      RG.PrepForget(); T.step(3)
      local work = RG.PrepWork()
      T.ok(not work.keep[6563] and not work.keep[6564], "neither is kept for the run")
      T.ok(work.full[6563] and work.full[6564], "both are done and handed in")
      local r = prepRow(RG, 6563)
      T.eq(r and r.g, "now", "The Essence of Aku'Mai: something to do now")
      local a = r and clean(RG.PrepRowAction(r)) or ""
      T.ok(a:match("^%d+/%d+ · cave$"), "its row says the sapphires are in the cave (" .. a .. ")")
      r = prepRow(RG, 6564)
      T.eq(r and r.g, "now", "Allegiance to the Old Gods: something to do now")
      T.eq(r and clean(RG.PrepRowAction(r)), "hand in · Zoram'gar", "its row says where to hand it in")
      -- (handed in: Lorgus Jett's quest is picked up at Zoram'gar, then kept for the run)
      T.ok(T.handIn(6564), "Allegiance to the Old Gods handed in")
      RG.PrepForget(); T.step(3)
      r = prepRow(RG, 6565)
      T.eq(r and r.g, "now", "Allegiance to the Old Gods (Lorgus Jett): something to do now")
      T.eq(r and clean(RG.PrepRowAction(r)), "pick up · Zoram'gar", "pick it up at Zoram'gar")
      T.ok(T.accept(6565), "Lorgus Jett's quest accepted")
      RG.PrepForget(); T.step(3)
      T.ok(RG.PrepWork().keep[6565], "and kept for the run")
      RG.SetRouteMode("guide", true)
    end,
  },
  {
    name = "prep-note-outside-the-portal",
    about = "Blackfathom Deeps without the Damp Note: looting it from the cave's Blackfathom Tide Priestesses is something to do before the run, after The Essence of Aku'Mai is taken and after what's elsewhere, and Lorgus Jett's quest is listed, waiting on it; the Ordered Guide doesn't go for the note",
    race = "Orc", class = "ROGUE", level = 23,
    run = function(T)
      local RG = T.RG
      RG.SetPrepDungeon("Blackfathom Deeps"); T.step(3)
      local r = prepRow(RG, 6564)
      T.eq(r and r.g, "wait", "The Essence of Aku'Mai not taken: the note waits for it")
      T.ok(r and r.before[1] == 6563, "and says so")
      r = prepRow(RG, 6565)
      T.eq(r and r.g, "wait", "Lorgus Jett's quest is listed, waiting")
      T.ok(T.accept(6563), "The Essence of Aku'Mai accepted")
      RG.PrepForget(); RG.MarkObjectiveDirty(); T.step(3)
      r = prepRow(RG, 6564)
      T.eq(r and r.g, "now", "the note: something to do now")
      T.eq(r and clean(RG.PrepRowAction(r)), "loot it · cave", "its row says where")
      local it = r and r.stop and r.stop.item
      T.ok(it and it.act == "pickup" and it.label == "Blackfathom Tide Priestess" and it.door, "its step: the Tide Priestesses, at the dungeon's door")
      local r2 = prepRow(RG, 6565)
      T.eq(r2 and r2.g, "wait", "Lorgus Jett's quest still waits")
      T.ok(r2 and r2.before[1] == 6564, "on the note's quest")
      T.ok(not RG.PrepPlan().ready, "not ready to run yet")
      local early = true
      for _, st in ipairs((RG.GuidePlan() or {}).stops or {}) do
        for _, x in ipairs(st.items or {}) do if x.id == 6564 then early = false elseif x.id == 6921 and not early then early = nil end end
        if early == nil then break end
      end
      T.ok(early == false, "Amongst the Ruins is picked up before the cave")
      T.ok(T.Wd.accept(6564, true), "the note looted and used"); T.step(1)
      RG.PrepForget(); RG.MarkObjectiveDirty(); T.step(3)
      r = prepRow(RG, 6564)
      T.eq(r and clean(RG.PrepRowAction(r)), "hand in · Zoram'gar", "then handed in")
      T.Wd.abandon(6564); T.step(1)
      RG.SetRouteMode("guide", true); T.step(3)
      for _, w in ipairs({ RG.WeaveWork() or {}, RG.WeaveCollect() or {} }) do
        for _, p in ipairs(w.pickups or {}) do T.ok(p.id ~= 6564, "the Ordered Guide doesn't go for the note") end
      end
    end,
  },
  {
    name = "prep-entrance-spot-inside",
    about = "The Horn of Xelthos and The Eye of Bhossca (rogues) are done inside their dungeon though the data's spot is its entrance: kept for the run, no step outside, not in the Ordered Guide",
    race = "Undead", class = "ROGUE", level = 23,
    run = function(T)
      local RG = T.RG
      T.eq((RG.ObjectiveLine("k", "Find Veenix (Optional)", 0, 1)), "Find Veenix (Optional)", "the game's own words, not \"Kill Find Veenix\"")
      for id, name in pairs({ [78261] = "Shadowfang Keep", [78676] = "Scarlet Monastery Library" }) do
        T.ok(RG.DUNGEON_QUESTS[name], name .. " is a dungeon of the guide's")
        T.ok(RG.PrepNeedsInside(id), "quest " .. id .. " is done inside")
      end
      RG.SetPrepDungeon("Shadowfang Keep"); T.step(2)
      T.ok(T.Wd.accept(78261, true), "The Horn of Xelthos accepted"); T.step(1)
      RG.PrepForget(); T.step(3)
      T.ok(RG.PrepWork().keep[78261], "kept for the run")
      local r = prepRow(RG, 78261)
      T.ok(r and r.g ~= "now", "not something to do now (" .. tostring(r and r.g) .. ")")
      local function step()
        for _, st in ipairs((RG.GuidePlan() or {}).stops or {}) do
          for _, it in ipairs(st.items or {}) do if it.id == 78261 then return it.act end end
        end
      end
      T.eq(step(), nil, "no step for it outside")
      RG.SetRouteMode("guide", true); T.step(3)
      T.eq(step(), nil, "nor in the Ordered Guide")
    end,
  },
}
