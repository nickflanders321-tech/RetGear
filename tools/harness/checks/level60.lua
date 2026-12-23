-- Level 60: dungeon keys (Keys.lua, Journey > Dungeons' panel), quests that start from an item, the search's short
-- names, Quests at 60 and pre-raid gear (Endgame.lua), quieter upgrade counts and first-login windows one at a time.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function frame(T) return T.W.G.WaypathFrame end
local function page(T) return clean(table.concat(T.W.visibleTexts(frame(T)), "\n")) end
local function broke(T)
  local e = T.RG.db.errors and T.RG.db.errors[1]
  return page(T):find("This page hit an error", 1, true) and "page error" or (e and tostring(e.msg)) or nil
end
local function button(T, text)
  for _, c in ipairs(T.W.frames()) do
    local t = rawget(c, "t")
    if c:IsVisible() and type(t) == "table" and t.GetText and clean(t:GetText()):upper() == text:upper() and c:GetScript("OnClick") then return c end
  end
end
local function click(T, f) local fn = f and f:GetScript("OnClick"); if fn then fn(f, "LeftButton") end; T.step(0.6) end

-- a line of the panel on the right, by its words
local function panelLine(T, text)
  for _, f in ipairs(T.W.frames()) do
    local t = rawget(f, "t")
    if f:IsVisible() and rawget(f, "fn") and type(t) == "table" and t.GetText and clean(t:GetText()):find(text, 1, true) then return f end
  end
end

-- (the keys are Journey > Dungeons' panel, and a click is the tracker's Dungeons for the key's dungeon: the
-- user's pick, 2026-12-04; it was the Dungeon Keys tab)
local function keys(first, last, scholo)
  return function(T)
    local RG = T.RG
    RG.ShowTab("attune"); T.step(1)
    T.eq(RG.UIState.tab, "dungeons", "the keys' old name opens Dungeons")
    local pane = clean(table.concat(T.W.visibleTexts(frame(T).show), "\n"))
    -- (one checklist under a bar of how many you have: the user's pick A, 2026-12-16; no Unobtained / Obtained groups)
    local had, all = pane:match("(%d+) of (%d+) keys")
    T.ok(had and all, "its panel says how many keys you have of how many: " .. pane:gsub("\n", " | "))
    T.ok(not pane:find("OBTAINED KEYS", 1, true) and not pane:find("Have it", 1, true), "no groups, no 'Have it'")
    for _, name in ipairs({ "Skeleton Key", "Crescent Key", "Seal of Ascension", "Shadowforge Key" }) do
      T.ok(pane:find(name, 1, true), "it lists the " .. name)
    end
    T.ok(pane:find("0/8", 1, true), "a key's quests as one count, not each quest")
    T.ok(not pane:find("Scarlet Diversions", 1, true) and not pane:find("All Along the Watchtowers", 1, true), "no quest steps")
    T.ok(not pane:find("Drakefire Amulet", 1, true), "the Onyxia attunement isn't a dungeon key: it's on Raids")
    local pl = RG.KeyPlan("scholo")
    T.eq(pl.total, 8, "the Skeleton Key is eight quests")
    local missing = {}
    for _, st in ipairs(pl.stages) do for _, s in ipairs(st.steps) do if not RG.QDATA[s.id] then missing[#missing + 1] = s.id end end end
    T.eq(table.concat(missing, " "), "", "all of them are in this character's quest data")
    T.eq(pl.next and pl.next.id, scholo, "and " .. first .. " is the next one")
    -- a click: the tracker prepares Scholomance, the key's quests in its list
    click(T, panelLine(T, "Skeleton Key")); T.step(2); RG.RefreshTracker(); T.step(1)
    T.eq(RG.TrackerView(), "dungeon", "a click switches the tracker to Dungeons")
    T.eq(RG.PrepDungeon(), "Scholomance", "for the dungeon the key opens")
    T.ok(T.trackerFind("Skeleton Key"), "and the key is in it: " .. table.concat(T.tracker(), " | "))
    T.ok(not RG.KeyState("scholo").have, "you don't have it yet")
    T.Wd.state.done[last] = true; RG.RefreshUINow(); T.step(0.5)
    T.ok(RG.KeyState("scholo").have, "the last quest handed in: you have it")
    pane = clean(table.concat(T.W.visibleTexts(frame(T).show), "\n"))
    T.ok(pane:find((tonumber(had or 0) + 1) .. " of " .. tostring(all) .. " keys", 1, true), "the panel counts one more key: " .. pane:gsub("\n", " | "))
    local line = panelLine(T, "Skeleton Key")
    T.ok(not line or not line.fn, "its line is ticked and no longer a way to the tracker")
    RG.ShowDungeon("Scholomance"); T.step(1)
    T.ok(page(T):find("Skeleton Key", 1, true) and page(T):find("You have it", 1, true), "Scholomance's page says so")
    T.Wd.state.done[last] = nil
    RG.ShowDungeon("Scholomance"); T.step(1)
    T.ok(page(T):lower():find("one in the group needs it", 1, true), "and without it, that the group needs one")
    T.ok(not page(T):find("You're ready to run it", 1, true), "it doesn't say you're ready")
    RG.db.prepDungeon = "Blackrock Depths"
    local line
    -- (the Overview's Key tile, named after the key: the user's pick of 2026-12-23)
    for _, f in ipairs(T.W.frames()) do if rawget(f, "label") == "Skeleton Key" and rawget(f, "fn") and f:IsVisible() then line = f end end
    click(T, line)
    T.ok(RG.UIState.tab == "dungeons" and RG.PrepDungeon() == "Scholomance", "clicking the dungeon page's key tile prepares it on the tracker")
    RG.ShowKey("crescent"); T.step(1)
    T.ok(RG.UIState.dp and RG.UIState.dp.name == "Dire Maul East" and RG.UIState.dp.tab == "bosses", "a key that drops opens the boss that has it")
    T.eq(broke(T), nil, "no error")
  end
end

return {
  { name = "keys-horde", about = "the Keys page and the dungeon pages' key lines, Horde", race = "Orc", class = "WARRIOR", level = 60,
    run = keys("Scarlet Diversions", 5511, 5096) },
  { name = "keys-alliance", about = "the same for an Alliance character", race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
    run = keys("All Along the Watchtowers", 5505, 5092) },
  {
    name = "item-start-quest",
    about = "a dungeon quest that starts from an item (Blackhand's Command) says how, and the arrow goes there",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      RG.ShowDungeon("Upper Blackrock Spire", "quests", { quest = 7761 }); T.step(1)
      local pane = clean(table.concat(T.W.visibleTexts(frame(T).dpane), "\n"))
      T.ok(pane:find("Scarshield Quartermaster", 1, true) and pane:find("starts this quest", 1, true), "the pane says who drops what starts it")
      T.ok(pane:find("Blackrock Mountain", 1, true), "and where that is")
      local stop
      for _, s in ipairs(RG.DungeonPage.readyCheck(RG.PrepPlan("Upper Blackrock Spire"))) do
        for _, q in ipairs(s.quests) do if q.id == 7761 then stop = q end end
      end
      T.ok(stop and stop.wp, "it is a stop before the run, with a place")
      RG.ClearWaypoint()
      click(T, button(T, "Point the arrow"))
      T.ok(RG.HasPin(), "the arrow points to it")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "search-short-names",
    about = "the search finds dungeons by the names players type, keys by name, and quests that start from an item",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      local function first(q) local r = RG.SearchAll(q)[1]; return r and r.name end
      for q, name in pairs({ ubrs = "Upper Blackrock Spire", lbrs = "Lower Blackrock Spire", brd = "Blackrock Depths", scholo = "Scholomance",
        zf = "Zul'Farrak", rfk = "Razorfen Kraul", mara = "Maraudon", strat = "Stratholme Living" }) do
        T.eq(first(q), name, "'" .. q .. "' finds " .. name)
      end
      local function has(q, name) for _, r in ipairs(RG.SearchAll(q)) do if r.name == name then return true end end return false end
      T.ok(has("dm", "Dire Maul North") and has("dm", "Dire Maul East") and has("dm", "Dire Maul West"), "'dm' finds the three wings")
      T.ok(has("skeleton key", "Skeleton Key"), "a key by its name")
      T.ok(has("blackhand's command", "Blackhand's Command"), "a quest that starts from an item")
    end,
  },
  {
    name = "questing-at-60",
    about = "at 60 Journey > Quests is the three quest guides, as below 60: no keys, card game dungeon week or reminders (the user's call, 2026-12-04); the reminders are in Settings > Reminders; pre-raid gear is Gear > Gear Sets",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
    run = function(T)
      local RG = T.RG
      RG.ShowTab("route"); T.step(2); RG.RefreshUINow()
      local txt = page(T)
      T.ok(txt:find("Quests", 1, true) and not txt:find("Level 60\n", 1, true), "the tab is Quests")
      T.ok(txt:find("Ordered Guide", 1, true) and txt:find("Zone Quests", 1, true) and txt:find("My Quest Log", 1, true), "the three guides")
      for _, gone in ipairs({ "KEYS TO COLLECT", "THIS WEEK IN DUNGEONS", "DUNGEONS WORTH RUNNING", "REMINDERS", "Back to the level 60 page" }) do
        T.ok(not txt:upper():find(gone:upper(), 1, true), "no " .. gone)
      end
      T.ok(not txt:find("Dungeon Keys", 1, true) and txt:find("Dungeons", 1, true), "Journey's tabs: Dungeons, no Dungeon Keys")
      -- the reminders: Settings > Reminders, over their switches
      local rem = RG.Reminders()
      RG.db.settingsCat = "remind"; RG.ShowTab("settings"); T.step(1); RG.RefreshUINow()
      txt = page(T)
      T.ok(txt:find("NOW", 1, true), "Settings > Reminders has what they say now")
      if rem[1] then T.ok(txt:find(clean(rem[1][1]), 1, true), "with the first of them (" .. clean(rem[1][1]) .. ")") end
      RG.ShowPreRaid(); T.step(2); RG.RefreshUINow()
      T.ok(RG.UIState.tab == "bis" and RG.UIState.bisWhere == "pre", "pre-raid gear opens Gear > Gear Sets on Pre-raid BiS")
      -- (a card for every slot: in this window, the slots as icons alone)
      local cards = {}
      for _, f in ipairs(T.W.frames()) do
        local l = rawget(f, "line")
        if type(l) == "table" and l.key == "bisslot" and f:IsVisible() then cards[l.slot] = true end
      end
      local all = true
      for _, inv in ipairs(RG.GOAL_SLOTS) do all = all and cards[inv] end
      T.ok(page(T):find("Pre-Raid Best in Slot", 1, true) and all, "the set under its title, a card for every slot")
      local slots = RG.PreRaidPicks()
      local bad = {}
      for _, s in ipairs(slots) do
        for _, e in ipairs(s.picks) do if e.g.lvl > 60 or not e.g.go then bad[#bad + 1] = tostring(e.g.id) end end
      end
      T.ok(#slots >= 8, "a pick for most slots (" .. #slots .. ")")
      T.eq(table.concat(bad, " "), "", "every pick can be worn and has a way to it")
      RG.ShowTab("dungeons"); T.step(1)
      T.ok(not page(T):find("%d+ upgrades"), "the dungeon cards count slots, not every item")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "camp-reminder-at-60",
    about = "the leveling plan's camp reminder stops at 60, and a step you're past doesn't say at what level to do it",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      local function reminders() local t = {}; for _, r in ipairs(RG.Reminders()) do t[#t + 1] = clean(r[1]) end return table.concat(t, "\n") end
      T.ok(not reminders():find("The Great Outdoors", 1, true), "nothing about level 5 at 60")
      local was = T.W.G.UnitLevel
      T.W.G.UnitLevel = function() return 40 end
      local r = reminders()
      T.W.G.UnitLevel = was
      T.ok(not r:find("around level", 1, true), "at 40 no 'around level 5' either (" .. r:gsub("\n", " | ") .. ")")
    end,
  },
  {
    name = "first-login-one-at-a-time",
    about = "setup comes first: the level 60 card gift and the upgrade pop-ups wait until it and its tour are closed",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG, G = T.RG, T.W.G
      for _, n in ipairs({ "WaypathArcadePack", "WaypathSetup", "WaypathTour" }) do if G[n] then G[n]:Hide() end end
      local a = RG.ArcadeUI.store()
      a.giftDone, a.giftPending = nil, nil
      RG.db.setupDone, RG.db.tourSeen = nil, nil
      RG.ShowSetup(); T.step(0.5)
      T.ok(RG.FirstRunBusy(), "setup is up")
      RG.ArcadeClaimGift(); T.step(12)
      T.ok(not a.giftDone and not (G.WaypathArcadePack and G.WaypathArcadePack:IsShown()), "the gift waits")
      -- finish setup: its tour, then the gift
      local wiz = G.WaypathSetup
      for _ = 1, 8 do if wiz:IsShown() then click(T, wiz.next) end end
      T.ok(not G.WaypathSetup:IsShown(), "setup finished")
      T.step(8)
      T.ok(G.WaypathTour and G.WaypathTour:IsShown() and not a.giftDone, "the tour is up, the gift still waits")
      G.WaypathTour:Hide(); T.step(10)
      T.ok(a.giftDone and G.WaypathArcadePack and G.WaypathArcadePack:IsShown(), "with both closed the gift opens")
      T.eq(RG.db.errors and RG.db.errors[1] and RG.db.errors[1].msg, nil, "no error")
    end,
  },
}
