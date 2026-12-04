-- Level 60: dungeon keys (Keys.lua), quests that start from an item, the search's short names, the level 60 page and
-- pre-raid gear (Endgame.lua), quieter upgrade counts and first-login windows one at a time.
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

local function keys(first, last, scholo)
  return function(T)
    local RG = T.RG
    RG.ShowTab("attune"); T.step(1)
    T.ok(page(T):find("UNOBTAINED KEYS", 1, true), "the Keys page lists the keys you still need")
    for _, name in ipairs({ "Skeleton Key", "Crescent Key", "Seal of Ascension", "Shadowforge Key" }) do
      T.ok(page(T):find(name, 1, true), "it lists the " .. name)
    end
    T.ok(not page(T):find("Drakefire Amulet", 1, true), "the Onyxia attunement isn't a dungeon key: it's on Raid Prep")
    T.ok(not page(T):find("Sources:", 1, true), "no line about where the data comes from")
    T.eq(RG.UIState.keySel, "crescent", "it opens on the next key you need")
    RG.ShowKey("scholo"); T.step(1)
    local pl = RG.KeyPlan("scholo")
    T.eq(pl.total, 8, "the Skeleton Key is eight quests")
    local missing = {}
    for _, st in ipairs(pl.stages) do for _, s in ipairs(st.steps) do if not RG.QDATA[s.id] then missing[#missing + 1] = s.id end end end
    T.eq(table.concat(missing, " "), "", "all of them are in this character's quest data")
    T.ok(page(T):find(first, 1, true), "its first quest is listed (" .. first .. ")")
    -- what the key takes, as one numbered list: no trips, nothing about where you stand
    local txt = page(T)
    T.ok(not txt:upper():find("YOU ARE HERE", 1, true) and not txt:upper():find("THE SKELETON KEY\n", 1, true), "its quests are one list, not split by trip")
    T.ok(txt:find("8.", 1, true) and txt:find("The Key to Scholomance", 1, true), "all eight, numbered, down to the last")
    T.eq(pl.next and pl.next.id, scholo, "and is the next one")
    T.ok(not RG.KeyState("scholo").have, "you don't have it yet")
    T.Wd.state.done[last] = true; RG.RefreshUINow(); T.step(0.5)
    T.ok(RG.KeyState("scholo").have, "the last quest handed in: you have it")
    -- a key you have moves under Obtained keys, which is folded away until you click it
    RG.db.keyFold = nil; RG.UIState.keySel, RG.UIState.keyPicked = "crescent", "crescent"; RG.RefreshUINow(); T.step(0.5)
    local function label(start)
      for _, f in ipairs(T.W.frames()) do
        local h = rawget(f, "head")
        if h and rawget(f, "kind") == "head" and f:IsVisible() and clean(h:GetText()):sub(1, #start) == start then return f end
      end
    end
    T.ok(label("OBTAINED KEYS  \194\183  1") and not page(T):find("Skeleton Key", 1, true), "it is under Obtained keys, folded")
    click(T, label("OBTAINED KEYS"))
    T.ok(page(T):find("Skeleton Key", 1, true) and RG.db.keyFold.have == false, "a click opens the group, and that's remembered")
    click(T, label("UNOBTAINED KEYS"))
    T.ok(not page(T):find("Seal of Ascension", 1, true), "and the other folds away the same way")
    RG.db.keyFold = nil
    RG.ShowDungeon("Scholomance"); T.step(1)
    T.ok(page(T):find("Skeleton Key", 1, true) and page(T):find("You have it", 1, true), "Scholomance's page says so")
    T.Wd.state.done[last] = nil
    RG.ShowDungeon("Scholomance"); T.step(1)
    T.ok(page(T):find("One in the group needs it", 1, true), "and without it, that the group needs one")
    T.ok(not page(T):find("You're ready to run it", 1, true), "it doesn't say you're ready")
    local line
    for _, f in ipairs(T.W.frames()) do local l = rawget(f, "line"); if type(l) == "table" and l.key == "key" and f:IsVisible() then line = f end end
    click(T, line)
    T.ok(RG.UIState.tab == "keys" and RG.UIState.keySel == "scholo", "clicking the key goes to how to get it")
    RG.ShowKey("crescent"); T.step(1)
    T.ok(page(T):find("Pusillin", 1, true), "a key that drops says who has it")
    click(T, button(T, "Open Dire Maul East"))
    T.ok(RG.UIState.dp and RG.UIState.dp.name == "Dire Maul East" and RG.UIState.dp.tab == "bosses", "and opens that boss")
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
    name = "level-60-page",
    about = "at 60 the Route tab is the level 60 page: keys to collect, dungeons, pre-raid gear, and the way back to the route",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
    run = function(T)
      local RG = T.RG
      for _, d in pairs(RG.DUNGEON_DATA) do for _, b in ipairs(d.b) do for k = 1, #b[6], 2 do RG.RequestItem(b[6][k]) end end end
      T.step(10)
      RG.ShowTab("route"); T.step(2); RG.RefreshUINow()
      T.ok(page(T):find("KEYS TO COLLECT", 1, true) and page(T):find("DUNGEONS WORTH RUNNING", 1, true), "keys and dungeons")
      T.ok(page(T):find("slots to improve", 1, true) or page(T):find("slot to improve", 1, true), "each dungeon with the slots it improves")
      -- (pre-raid gear is Gear > Best in Slot now: the character sheet, BisPage.lua)
      local bis
      for _, c in ipairs(T.W.frames()) do
        local t = rawget(c, "title")
        if c:IsVisible() and type(t) == "table" and t.GetText and clean(t:GetText()) == "Best in slot, slot by slot" and c:GetScript("OnClick") then bis = c end
      end
      click(T, bis)
      T.step(2); RG.RefreshUINow()
      T.ok(RG.UIState.tab == "bis" and RG.UIState.bisWhere == "pre", "Best in slot opens Gear > Best in Slot on Pre-raid")
      T.ok(page(T):find("Pre-raid best in slot", 1, true) and page(T):find("HEAD", 1, true) and page(T):find("TRINKET 2", 1, true), "the character sheet, every slot named")
      local slots = RG.PreRaidPicks()
      local bad = {}
      for _, s in ipairs(slots) do
        for _, e in ipairs(s.picks) do if e.g.lvl > 60 or not e.g.go then bad[#bad + 1] = tostring(e.g.id) end end
      end
      T.ok(#slots >= 8, "a pick for most slots (" .. #slots .. ")")
      T.eq(table.concat(bad, " "), "", "every pick can be worn and has a way to it")
      RG.ShowTab("route"); T.step(0.5)
      RG.UIState.fullRoute = true; RG.RefreshUINow(); T.step(0.5)
      T.ok(page(T):find("Back to the level 60 page", 1, true), "the route and zones are still there, with the way back")
      RG.UIState.fullRoute = nil; RG.RefreshUINow(); T.step(0.5)
      T.ok(page(T):find("KEYS TO COLLECT", 1, true), "and back")
      RG.ShowTab("dungeons"); T.step(1)
      T.ok(not page(T):find("%d+ upgrades"), "the dungeon cards count slots, not every item")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "under-60-route-unchanged",
    about = "below 60 the Route tab is the leveling route as before",
    race = "Orc", class = "WARRIOR", level = 59,
    run = function(T)
      T.RG.ShowTab("route"); T.step(1)
      T.ok(not page(T):find("KEYS TO COLLECT", 1, true) and not T.RG.UIState.homeShown, "no level 60 page")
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
