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
    about = "Raid prep has its own raid menu (Onyxia's Lair), not in the dungeon menu; it shows the attunement in the tracker, and the arrow follows its next quest",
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
      for _, e in ipairs(shown or {}) do if clean(e[1]):find("Onyxia's Lair", 1, true) then pick = e end end
      T.ok(pick and pick[2], "the raid menu has Onyxia's Lair")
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
    name = "dungeon-ready-prereqs",
    about = "the group play style's guide sends you into a dungeon only once every quest it has can be taken (Ruins of Lordaeron waits for A Recipe for Death)",
    race = "Scourge", class = "MAGE", level = 16,
    run = function(T)
      local RG = T.RG
      T.ok(not T.done(447), "A Recipe for Death isn't done")
      T.ok(not RG.DungeonReady("Ruins of Lordaeron"), "so Ruins of Lordaeron isn't ready (The New Plague needs it)")
      RG.db.playStyle = "group"
      local picked = false
      for _, o in ipairs(RG.SmartRank and RG.SmartRank() or {}) do if o.r.zone == "Ruins of Lordaeron" then picked = true end end
      T.ok(not picked, "and the group play style's zone order doesn't offer it")
      RG.db.playStyle = nil
    end,
  },
  {
    name = "solo-dungeon-step",
    about = "solo: the guide's step for a dungeon you're ready for is 'Find a group' with Skip; skipping goes back to questing, the dungeon menu brings it back",
    race = "Orc", class = "WARRIOR", level = 15,
    run = function(T)
      local RG = T.RG
      local ready = RG.DungeonReady
      RG.DungeonReady = function(name) return name == "Ragefire Chasm" end   -- (its earlier quests taken as done)
      RG.SetRouteMode("guide", true); T.step(2)
      local r = RG.CurrentRouteEntry()
      T.ok(r and r.zone == "Ragefire Chasm", "the guide sends you to Ragefire Chasm (" .. tostring(r and r.zone) .. ")")
      RG.RefreshTracker(); T.step(1)
      T.ok(T.trackerFind("Find a group for Ragefire Chasm"), "with a find-a-group line (" .. table.concat(T.tracker(), " | ") .. ")")
      T.ok(T.trackerFind("Skip Ragefire Chasm"), "and a Skip line")
      local id
      for _, q in ipairs(RG.DUNGEON_QUESTS["Ragefire Chasm"].quests or {}) do id = id or q.id end
      T.ok(id and not RG.DungeonQuestHidden(id), "its quests show while the guide sends you there")
      RG.SkipDungeon("Ragefire Chasm"); T.step(2)
      r = RG.CurrentRouteEntry()
      T.ok(not (r and r.kind == "dungeon"), "skipped: the guide goes back to questing (" .. tostring(r and r.zone) .. ")")
      T.ok(id and RG.DungeonQuestHidden(id), "and its quests leave the guide")
      local shown
      local was = RG.ShowMenu
      RG.ShowMenu = function(e) shown = e end
      RG.TrackerDungeonMenu()
      RG.ShowMenu = was
      local pick
      for _, e in ipairs(shown or {}) do if clean(e[1]):find("Ragefire Chasm", 1, true) then pick = e end end
      T.ok(pick and clean(pick[1]):find("skipped", 1, true), "the dungeon menu says it's skipped")
      if pick and pick[2] then pick[2]() end
      T.ok(not RG.DungeonSkipped("Ragefire Chasm"), "picking it there brings it back")
      RG.DungeonReady = ready
      RG.SetRouteMode("guide", true)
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
      local pos, bad, back, rank = {}, nil, nil, { now = 1, wait = 2, level = 3, have = 4, inside = 5, after = 6 }
      for i, r in ipairs(rows) do
        if pos[r.s.id] then bad = r.s.name end
        pos[r.s.id] = i
        if i > 1 and rank[rows[i - 1].g] > rank[r.g] then back = r.s.name end
      end
      T.ok(#rows > 10 and not bad, "every quest once (" .. #rows .. " lines; " .. tostring(bad) .. " twice)")
      T.ok(not back, "the groups in order: now, later, level, in your log, in the run, after the run (" .. tostring(back) .. ")")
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
}
