-- A dungeon's own page (DungeonPage.lua, DungeonLoot.lua).
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function frame(T) return T.W.G.WaypathFrame end
local function page(T) return clean(table.concat(T.W.visibleTexts(frame(T)), "\n")) end
local function broke(T)
  local e = T.RG.db.errors and T.RG.db.errors[1]
  return page(T):find("This page hit an error", 1, true) and "page error" or (e and tostring(e.msg)) or nil
end
local function lines(T, key)
  local out = {}
  for _, f in ipairs(T.W.frames()) do
    local l = rawget(f, "line")
    if type(l) == "table" and f:IsVisible() and (not key or l.key == key) then out[#out + 1] = f end
  end
  return out
end
local function click(T, f, button) local fn = f:GetScript("OnClick"); if fn then fn(f, button or "LeftButton") end; T.step(0.5) end
-- the Bosses tab (shown as a raid's: RaidsPage.lua's RP.faceStrip and RP.bossBox): the strip's faces by boss number,
-- sliding the strip on to the one asked for; the item squares shown, by item id
local function face(T, i)
  local strip
  for _ = 1, 20 do
    for _, c in ipairs(T.W.frames()) do
      local sp = rawget(c, "spec")
      if type(sp) == "table" and sp.key == "dpfaces" and c:IsVisible() then strip = c end
    end
    if not strip then return nil end
    for _, f in ipairs(strip.faces or {}) do if rawget(f, "id") == i and f:IsVisible() then return f, strip end end
    if not (strip.arrRight and strip.arrRight:IsShown()) then return nil, strip end
    click(T, strip.arrRight)
  end
end
local function squares(T)
  local out = {}
  for _, c in ipairs(T.W.frames()) do
    local sp = c.GetParent and c:GetParent() and rawget(c:GetParent(), "spec")
    if rawget(c, "itemID") and type(sp) == "table" and sp.key == "dpboss" and c:IsVisible() then out[rawget(c, "itemID")] = c end
  end
  return out
end
local function textOn(T, words)
  for _, c in ipairs(T.W.frames()) do
    local t = rawget(c, "t")
    if c:IsVisible() and type(t) == "table" and t.GetText and clean(t:GetText()):upper() == words:upper() and c:GetScript("OnClick") then return c end
  end
end

local function everyDungeon(T)
  local RG = T.RG
  RG.ShowTab("dungeons"); T.step(1)
  local bad, n = {}, 0
  for _, d in ipairs(RG.PrepDungeons(true)) do
    RG.ShowDungeon(d.name); T.step(0.3)
    for _, tab in ipairs(RG.DungeonPage.tabs(d.name)) do
      RG.DungeonPage.setTab(tab[1]); T.step(0.3); n = n + 1
      local why = broke(T)
      if why then bad[#bad + 1] = d.name .. " " .. tab[1] .. ": " .. why; RG.db.errors = {} end
    end
  end
  T.eq(table.concat(bad, " | "), "", "every dungeon's tabs draw (" .. n .. ")")
  T.ok(n >= 60, "that is every dungeon (" .. n .. " tabs)")
end

return {
  { name = "dungeon-pages-horde", about = "every dungeon's page and tabs draw for a Horde character", race = "Orc", class = "WARRIOR", level = 20, run = everyDungeon },
  { name = "dungeon-pages-alliance", about = "every dungeon's page and tabs draw for an Alliance character", race = "Human", class = "PALADIN", faction = "Alliance", level = 60, run = everyDungeon },
  {
    name = "dungeon-overview",
    about = "the Overview is the place (the page mockup's D1, the user's pick of 2026-12-23): its picture, levels, group, key, the way there and its bosses; the pane has your progress, its quests in a line with the tracker and the arrow, and the best for you; the tabs are Overview, Bosses, Quests (no count), Map; the Quests tab reads a quest and its chain",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 20,
    run = function(T)
      local RG = T.RG
      RG.ShowDungeon("The Deadmines"); T.step(1)
      local f = frame(T)
      local p = page(T):upper()
      T.ok(not p:find("BEFORE YOU GO", 1, true) and #lines(T, "stop") == 0, "no quest checklist on the Overview")
      T.ok(p:find("LEVELS", 1, true) and p:find("GROUP", 1, true) and p:find("5 PLAYERS", 1, true) and p:find("DROPS KNOWN", 1, true), "its numbers in boxes")
      T.ok(p:find("GETTING THERE", 1, true) and #lines(T, "entrance") == 1, "the way there, with its entrance")
      local labels = {}
      for _, t in ipairs(RG.DungeonPage.tabs("The Deadmines")) do labels[#labels + 1] = t[2] end
      T.eq(table.concat(labels, ", "), "Overview, Bosses, Quests, Map", "the tabs: no count on Quests, Bosses not Bosses and loot")
      -- its bosses, a box each: a click opens the boss on the Bosses tab
      local cards
      for _, c in ipairs(T.W.frames()) do local cs = rawget(c, "cards"); if type(cs) == "table" and c:IsVisible() and cs[1] and cs[1]:IsVisible() then cards = cs end end
      local nb = #RG.DungeonBosses("The Deadmines")
      T.ok(cards and cards[nb] and cards[nb]:IsVisible() and cards[nb].title == "Edwin VanCleef", "a box for each boss, VanCleef last")
      click(T, cards[nb])
      T.ok(RG.UIState.dp.tab == "bosses" and RG.UIState.dp.boss == nb, "a click opens him on the Bosses tab")
      RG.DungeonPage.setTab("over"); T.step(0.5)
      local pane = clean(table.concat(T.W.visibleTexts(f.dpane), "\n"))
      T.ok(pane:upper():find("COMPLETION CHECKLIST", 1, true) and pane:find("Run it once", 1, true) and pane:find("Its quests", 1, true), "the pane: where you stand with it")
      T.ok(not pane:find("Its key", 1, true) and not pane:find("All three", 1, true), "no key line where it needs none, no note under the checklist (the user, 2026-12-23)")
      local st = RG.DungeonStanding("The Deadmines")
      T.ok(pane:find(st.total .. " for you", 1, true), "its quests in a line (" .. st.total .. " for you)")
      T.ok(pane:upper():find("BEST FOR YOU HERE", 1, true), "and the best for you")
      local function button(text)
        for _, c in ipairs(T.W.frames()) do
          local t = rawget(c, "t")
          if c:IsVisible() and type(t) == "table" and t.GetText and clean(t:GetText()):upper() == text:upper() and c:GetScript("OnClick") then return c end
        end
      end
      -- (the page's buttons stand in its pane, under what they act on; the way to the entrance is in the strip)
      T.ok(button("Point the arrow") and button("Point the arrow"):GetParent() == f.dpane.body, "the page has its buttons, in the pane")
      T.ok(f.strip.way:IsShown() and (button("Guide me to the entrance") == f.strip.way or button("Entrance") == f.strip.way),
        "and the way to the entrance in the strip over the page (its short word where the whole doesn't fit)")
      for _, name in ipairs({ "Guide me to the entrance", "Point the arrow" }) do
        RG.ClearWaypoint()
        local b = name == "Guide me to the entrance" and f.strip.way or button(name)
        click(T, b); click(T, b)
        T.ok(RG.HasPin() and RG.Opt("arrow"), name .. " twice: the arrow is on and stays on")
      end
      click(T, button("Follow on the tracker"))
      T.ok(RG.TrackerView() == "dungeon" and button("Stop following"), "Follow on the tracker takes the tracker over, and the button turns into the way back")
      click(T, button("Stop following"))
      T.ok(RG.TrackerView() ~= "dungeon" and button("Follow on the tracker"), "Stop following gives you your route again")
      for _, c in ipairs(T.W.frames()) do local t = rawget(c, "r"); if c:IsVisible() and type(t) == "table" and t.GetText and clean(t:GetText()):find("Open Quests", 1, true) then click(T, c) break end end
      T.eq(RG.UIState.dp.tab, "quests", "Open Quests opens the Quests tab")
      local rows = lines(T, 166)
      T.ok(rows[1], "The Defias Brotherhood is in the quest list")
      click(T, rows[1])
      pane = clean(table.concat(T.W.visibleTexts(f.dpane), "\n"))
      T.ok(pane:find("The Defias Brotherhood", 1, true) and pane:upper():find("THE CHAIN", 1, true), "clicking it reads it, with its chain")
      T.ok(pane:find("Wiley the Black", 1, true), "the chain says who each step is with")
      -- the section's tab leaves the page for the cards
      click(T, f.subBtns and f.subBtns.dungeons or f.strip.back)
      T.ok(not RG.UIState.dp, "the Dungeon quests tab shows the cards again")
      RG.ShowDungeon("The Deadmines", "quests"); T.step(0.5); RG.ShowTab("route"); T.step(0.5)
      T.ok(not RG.UIState.dp and not f.dpane:IsShown() and not f.strip:IsShown() and f.show:IsShown(), "another page puts the dungeon page away")
      -- a narrow window stacks the pane under the list
      RG.ShowDungeon("The Deadmines", "quests"); f:SetSize(640, 480); RG.UIRelayout(); RG.RefreshUINow(); T.step(0.5)
      T.ok(RG.DungeonPage.stacked and f.dpane:IsShown() and (f.dpane:GetTop() or 0) < (f.strip:GetBottom() or 0), "in a narrow window the quest reads under the list")
      RG.ShowDungeon("The Deadmines"); T.step(0.5)
      T.eq(broke(T), nil, "no error, the Overview in a narrow window too")
    end,
  },
  {
    name = "dungeon-quests-count",
    about = "the Quests tab has one count, over its list, and it's the Bosses panel's (Ragefire Chasm said Quests 0/4 on its tab over a list of 5 and 0 / 5 in the panel: the user's screenshot, 2026-12-23); the list is parted before the run and inside",
    race = "Orc", class = "PRIEST", level = 15,
    run = function(T)
      local RG = T.RG
      local plan = RG.PrepPlan("Ragefire Chasm")
      local st = RG.DungeonStanding("Ragefire Chasm", plan)
      T.ok(st.total >= 2, "Ragefire Chasm has quests for an Orc (" .. st.total .. ")")
      RG.ShowDungeon("Ragefire Chasm", "quests"); T.step(1)
      local p = page(T)
      T.ok(p:upper():find(st.total .. " QUESTS FOR YOU", 1, true), "one count over the list: " .. st.total .. " quests for you")
      local shown = 0
      for _, t in ipairs(plan.quests) do if lines(T, t.id)[1] then shown = shown + 1 end end
      T.eq(shown, plan.total, "a line for each quest left")
      T.eq(st.total - st.done, plan.total, "and the count is the list's")
      T.ok(p:find("Before the run", 1, true), "the list is parted: before the run")
      local inside = 0
      for _, t in ipairs(plan.quests) do if t.state == "inside" then inside = inside + 1 end end
      T.ok(inside == 0 or p:find("Inside  \194\183  " .. inside, 1, true), "and inside (" .. inside .. ")")
      RG.ShowDungeon("Ragefire Chasm", "bosses"); T.step(1)
      T.ok(page(T):find(st.done .. " / " .. st.total, 1, true) and page(T):upper():find("QUESTS DONE", 1, true), "the Bosses panel's Quests done says the same")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "dungeon-boss-kinds",
    about = "a boss's kind is the spawn data's: the rares are rares, the summoned ones summoned, and WoW Forever's own dungeons claim neither (nearly all said Always there; Mor Grayhoof was on Upper Blackrock Spire's page: the user, 2026-12-28)",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local function at(dungeon, who) for i, b in ipairs(RG.DungeonBosses(dungeon)) do if b.n == who then return i, b end end end
      local function says(dungeon, who)
        local i = at(dungeon, who)
        if not i then return "not listed" end
        RG.ShowDungeon(dungeon, "bosses", { boss = i }); T.step(0.5)
        local p = page(T)
        return p:find("Summoned, or turns up", 1, true) and "summoned" or p:find("Not there every run", 1, true) and "rare" or p:find("Always there", 1, true) and "always" or "nothing"
      end
      for _, e in ipairs({ { "Stratholme Living", "Skul", "rare" }, { "Stratholme Living", "Hearthsinger Forresten", "rare" }, { "Stratholme Undead", "Stonespine", "rare" },
        { "Dire Maul West", "Tsu'zee", "rare" }, { "Razorfen Downs", "Ragglesnout", "rare" }, { "The Deadmines", "Miner Johnson", "rare" },
        { "The Deadmines", "Edwin VanCleef", "always" }, { "Lower Blackrock Spire", "Quartermaster Zigris", "always" }, { "Wailing Caverns", "Lady Anacondra", "always" },
        { "Lower Blackrock Spire", "Mor Grayhoof", "summoned" }, { "Lower Blackrock Spire", "Urok Doomhowl", "summoned" }, { "Dire Maul East", "Isalien", "summoned" },
        { "Stratholme Living", "Jarien", "summoned" }, { "Stratholme Living", "Sothos", "summoned" }, { "Blackrock Depths", "Theldren", "summoned" },
        { "Shadowfang Keep", "Sever", "summoned" }, { "Blackmaw Hold", "Withermaw", "nothing" } }) do
        T.eq(says(e[1], e[2]), e[3], e[1] .. ": " .. e[2])
      end
      T.eq(at("Upper Blackrock Spire", "Mor Grayhoof"), nil, "Mor Grayhoof isn't Upper Blackrock Spire's")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "dungeon-key-quests",
    about = "a key's quests stand apart from a dungeon's own, with the key, its whole chain and what each asks (the user, 2026-12-28): the Seal of Ascension on Lower Blackrock Spire, under its quests; the Skeleton Key over Scholomance's; a key that drops says from whom",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local function pane() return clean(table.concat(T.W.visibleTexts(frame(T).dpane), "\n")) end
      local function top(id) local r = lines(T, id)[1]; return r and r:GetTop() or nil end
      RG.ShowDungeon("Lower Blackrock Spire", "quests"); T.step(1)
      local plan = RG.PrepPlan("Lower Blackrock Spire")
      for _, t in ipairs(plan.quests) do T.eq(#lines(T, t.id), 1, "one card for " .. t.name) end
      T.ok(#lines(T, 4742) == 1 and #lines(T, 4743) == 1 and #lines(T, "key") == 1, "the seal, and both its quests")
      T.ok(top("key") and top(4742) < top("key") and top("key") < top(plan.quests[1].id), "under the dungeon's own quests")
      T.ok(page(T):find("Key quests", 1, true) and page(T):find("Seal of Ascension  (2 of 2)", 1, true), "under a heading of their own, numbered")
      T.ok(RG.UIState.dp.quest ~= 4742 and RG.UIState.dp.quest ~= 4743, "the page opens on a quest that isn't a key's")
      click(T, lines(T, 4743)[1]); T.step(0.5)
      T.ok(pane():upper():find("KEY QUEST 2 OF 2", 1, true) and pane():find("Emberstrife", 1, true) and pane():find("Upper Blackrock Spire", 1, true), "a click reads it: which key, what it opens, what to do")
      T.Wd.state.done[4742] = true; RG.PrepForget(); RG.Touch(); RG.RefreshUINow(); T.step(0.5)
      T.ok(lines(T, 4742)[1] and lines(T, 4742)[1].line.right == "Done" and lines(T, "key")[1].line.right == "1 of 2 quests", "the first handed in: ticked, one of two (" .. tostring(lines(T, 4742)[1] and lines(T, 4742)[1].line.right) .. ", " .. tostring(lines(T, "key")[1] and lines(T, "key")[1].line.right) .. ")")
      RG.ShowDungeon("Scholomance", "quests"); T.step(1)
      T.ok(#lines(T, 5511) == 1 and top("key") > top(RG.PrepPlan("Scholomance").quests[1].id), "Scholomance: the Skeleton Key's chain, over its quests")
      click(T, lines(T, 5511)[1]); T.step(0.5)
      T.ok(pane():find("The Key to Scholomance", 1, true) and pane():upper():find("KEY QUEST 8 OF 8", 1, true) and not pane():find("Skip It", 1, true), "a key's quest that isn't the dungeon's reads too, with nothing to skip")
      RG.ShowDungeon("Dire Maul North", "quests"); T.step(1)
      T.ok(#lines(T, "key") == 1 and page(T):find("Pusillin", 1, true), "Dire Maul North: the Crescent Key, and who carries it")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "dungeon-notes-gordok",
    about = "Dire Maul's hand-kept rules (RG.DUNGEON_NOTES) show on the page and the tracker alike: the tribute run for Unfinished Gordok Business, what to bring for The Gordok Ogre Suit",
    race = "Orc", class = "MAGE", level = 58,
    run = function(T)
      local RG = T.RG
      local function pane() return clean(table.concat(T.W.visibleTexts(frame(T).dpane), "\n")) end
      -- West: the line says to pick it up in North first; the pane has the whole trip
      RG.ShowDungeon("Dire Maul West", "quests", { quest = 7703 }); T.step(1)
      local row = lines(T, 7703)[1]
      T.ok(row and clean((row.line.right or "") .. " " .. (row.line.sub or "")):find("Pick it up in Dire Maul North first", 1, true), "West: the quest's card says where it starts (" .. clean(row and ((row.line.right or "") .. " " .. (row.line.sub or ""))) .. ")")
      T.ok(pane():upper():find("HOW IT WORKS", 1, true) and pane():find("tribute run", 1, true) and pane():find("without killing Captain Kromcrush", 1, true),
        "the pane explains the tribute run")
      T.ok(pane():find("hand the Gauntlet to Kromcrush", 1, true), "and the way back to hand it in")
      -- North: The Gordok Ogre Suit, its items before you go and in its pane
      local sh
      for _, s in ipairs(RG.PrepShopping(RG.PrepPlan("Dire Maul North"))) do if s.quest.id == 5518 then sh = s end end
      T.ok(sh and #sh.items == 4, "The Gordok Ogre Suit has four things to bring")
      RG.ShowDungeon("Dire Maul North", "quests"); T.step(1)
      T.ok(page(T):upper():find("BRING FOR THE GORDOK OGRE SUIT", 1, true) and #lines(T, "bring") == 4, "the Quests tab lists them under its quests (" .. #lines(T, "bring") .. ")")
      T.ok(page(T):find("Bolt of Runecloth", 1, true) and page(T):find("basket upstairs", 1, true), "with where each comes from")
      click(T, lines(T, "bring")[1])
      T.ok(RG.UIState.dp.tab == "quests" and RG.UIState.dp.quest == 5518 and pane():upper():find("BRING WITH YOU", 1, true) and pane():find("0 / 4", 1, true), "clicking one reads the quest, with what you have")
      -- the tracker says the same
      RG.SetTrackerView("dungeon"); RG.ShowDungeon("Dire Maul North"); T.step(1)
      RG.RefreshTracker(); T.step(0.5)
      local tl
      for _, b in ipairs({ T.W.G.WaypathTracker.body:GetChildren() }) do
        if b:IsShown() and b.text and clean(b.text:GetText()):find("Bring for The Gordok Ogre Suit", 1, true) then tl = b end
      end
      T.ok(tl, "the tracker has the line too")
      local tip = clean(table.concat(RG.PrepQuestDetail({ id = 7703, state = "inside", trip = true }, "Dire Maul North"), " | "))
      T.ok(tip:find("tribute run", 1, true), "and the tracker's tooltip has the same steps")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "dungeon-bosses",
    about = "the Bosses tab, shown as a raid's: a face a boss in order, the one picked large with its loot as squares, a square read in the panel, other drops; rewards on quests",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 20,
    run = function(T)
      local RG = T.RG
      local bosses = RG.DungeonBosses("The Deadmines")
      T.ok(#bosses >= 8, "The Deadmines has its bosses (" .. #bosses .. ")")
      T.eq(bosses[1] and bosses[1].n, "Rhahk'Zor", "in the order you meet them")
      T.eq(bosses[#bosses].n, "Edwin VanCleef", "VanCleef last")
      local missing = {}
      for name, d in pairs(RG.DUNGEON_DATA) do
        for _, b in ipairs(RG.DungeonBosses(name)) do
          for _, it in ipairs(b.loot) do if not (it[2] and it[3]) then missing[#missing + 1] = tostring(it[1]) end end
        end
      end
      T.eq(table.concat(missing, ", "), "", "every drop has a name and quality")
      RG.ShowDungeon("The Deadmines", "bosses"); T.step(1)
      local f = frame(T)
      local first, strip = face(T, 1)
      T.ok(first and #strip.spec.faces == #bosses + 1, "a face for each boss, and the other creatures' bag")
      T.ok(page(T):upper():find("RHAHK'ZOR", 1, true) and page(T):upper():find("AT A GLANCE", 1, true), "it opens on the first, with the dungeon at a glance in the panel")
      local last = face(T, #bosses)
      T.ok(last, "the strip slides on to the last boss")
      click(T, last)
      T.eq(RG.UIState.dp.boss, #bosses, "a face picks its boss")
      T.ok(page(T):upper():find("EDWIN VANCLEEF", 1, true), "picking VanCleef shows him large")
      T.ok(page(T):find("Level 21", 1, true) and page(T):find("Always there", 1, true) and page(T):find("Its card", 1, true), "the panel has what's known of him: level, always there, his card (" .. page(T):gsub("\n", " | ") .. ")")
      T.ok(page(T):find("The Defias Brotherhood", 1, true), "and the quest that sends you to him")
      local barb = squares(T)[5191]
      T.ok(barb, "with his loot as squares: Cruel Barb")
      T.ok(barb and tostring(rawget(barb, "note")):find("20% drop chance", 1, true) and rawget(barb, "note"):find("Classic", 1, true),
        "its tooltip has the drop chance, and says whose chances those are")
      click(T, barb)
      T.eq(RG.UIState.dp.piece, 5191, "a square picks the piece")
      T.ok(page(T):upper():find("DROPS FROM", 1, true) and page(T):find("Edwin VanCleef", 1, true), "the panel says where it drops")
      T.ok(textOn(T, "Show on the map"), "and has the boss's map button")
      click(T, barb)
      T.eq(RG.UIState.dp.piece, nil, "a second click puts it down")
      T.eq(broke(T), nil, "no error")
      local other = face(T, #bosses + 1)
      T.ok(other, "other drops have their own face")
      click(T, other); T.eq(broke(T), nil, "other drops draw")
      T.ok(page(T):upper():find("ITS OTHER CREATURES", 1, true), "under the other creatures")
      local rw = RG.DungeonRewards(166)
      T.ok(#rw == 3 and rw[1][4], "The Defias Brotherhood offers a choice of three")
      RG.ShowDungeon("The Deadmines", "quests", { quest = 166 }); T.step(1)
      local function pane() return clean(table.concat(T.W.visibleTexts(f.dpane), "\n")) end
      T.ok(pane():find("Chausses of Westfall", 1, true) and pane():upper():find("CHOOSE ONE", 1, true), "and the page shows them")
    end,
  },
  {
    name = "dungeon-upgrades",
    about = "the gain on a drop's square weighs every drop you can wear against your gear, not only the gear list's picks; effects a score can't weigh are said in the panel; items for other classes are left out",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 20,
    run = function(T)
      local RG, DP = T.RG, T.RG.DungeonPage
      local ids = {}
      for _, b in ipairs(RG.DungeonBosses("The Deadmines")) do for _, it in ipairs(b.loot) do ids[#ids + 1] = it[1]; RG.ItemInfo(it[1]) end end
      for _, id in ipairs(ids) do RG.RequestItem(id) end
      T.step(10)
      T.ok(RG.ItemInfo(5191) ~= nil and not RG.GuideByID[5191], "Cruel Barb isn't one of the gear list's picks")
      local lost, wrong, better = {}, {}, 0
      for _, id in ipairs(ids) do
        local _, link = RG.ItemInfo(id)
        local d = link and RG.Compare(link)
        local plus = DP.upgrade(id)
        if d and d > 0.5 then better = better + 1; if not plus then lost[#lost + 1] = tostring(id) end
        elseif plus then wrong[#wrong + 1] = tostring(id) end
      end
      T.ok(better > 10, "several drops beat what you wear (" .. better .. ")")
      T.eq(table.concat(lost, ", "), "", "every one of them is marked")
      T.eq(table.concat(wrong, ", "), "", "and nothing that isn't better")
      RG.ShowDungeon("The Deadmines", "bosses", { boss = #RG.DungeonBosses("The Deadmines") }); T.step(1)
      local barb = squares(T)[5191]
      T.ok(barb and clean(barb.plus:GetText()):find("^%+%d"), "VanCleef's Cruel Barb has its gain in the corner")
      -- gear you wear counts: with a far better weapon the sword is no longer an upgrade
      local was = DP.upgrade(5191)
      local real = RG.Compare
      RG.Compare = function(link, ...) if tostring(link):find("item:5191%f[%D]") then return -5 end return real(link, ...) end
      local effect = RG.UnscoredEffect
      RG.UnscoredEffect = function(link) if tostring(link):find("item:5191%f[%D]") then return "Chance on hit: Wounds the target." end return effect(link) end
      -- (the game says your gear changed: what was weighed against the old is weighed again)
      T.W.fire("PLAYER_EQUIPMENT_CHANGED", 16, false)
      T.step(0.5); RG.RefreshUINow(); T.step(0.5)
      T.ok(was and not DP.upgrade(5191), "an item that scores lower isn't marked")
      barb = squares(T)[5191]
      T.ok(barb and clean(barb.plus:GetText()) == "", "nor has a gain on its square")
      click(T, barb)
      T.ok(page(T):find("Not in the score: Chance on hit: Wounds the target", 1, true), "but an effect the score can't weigh is said in the panel, in its own words")
      RG.Compare, RG.UnscoredEffect = real, effect
      -- how a tooltip is read
      local function read(...) local t = { { leftText = "Item" } }; for _, l in ipairs({ ... }) do t[#t + 1] = { leftText = l } end return RG.ReadAside(t, "Paladin") end
      T.ok(read("Chance on hit: Hurls a fiery ball.").effect and read("Use: Restores 100 health.").effect, "a use or a chance on hit is an effect")
      T.ok(read("Equip: 2% chance on melee hit to gain 1 extra attack.").effect, "so is a chance in an Equip line")
      T.ok(not read("Equip: +28 Attack Power.").effect and not read("Equip: Improves your chance to get a critical strike by 1%.").effect, "a stat the score counts is not")
      T.ok(read("Classes: Mage").notMine and not read("Classes: Paladin, Warrior").notMine, "an item for other classes is left out")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "dungeon-checklist",
    about = "the Overview's Point the arrow goes to the first quest to pick up; taking it moves the arrow to the next one; an arrow you moved yourself is left alone",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 20,
    run = function(T)
      local RG = T.RG
      RG.ShowDungeon("The Deadmines"); T.step(1)
      local stops = RG.DungeonPage.readyCheck(RG.PrepPlan("The Deadmines"))
      local list = {}
      for _, stop in ipairs(stops) do for _, q in ipairs(stop.quests) do list[#list + 1] = q end end
      T.ok(#list >= 3, "quests to pick up before the run (" .. #list .. ")")
      local first = list[1]
      click(T, textOn(T, "Point the arrow"))
      T.ok(first and T.near(T.arrow(), first.wp, 0.2), "Point the arrow: on its giver (" .. tostring(first and first.who) .. ")")
      T.ok(T.accept(first.id), "taking " .. first.name)
      T.step(3)
      local left = {}
      for _, stop in ipairs(RG.DungeonPage.readyCheck(RG.PrepPlan("The Deadmines"))) do
        for _, q in ipairs(stop.quests) do left[#left + 1] = q end
      end
      local nextOne
      for _, q in ipairs(left) do if q.zone == first.zone then nextOne = nextOne or q end end
      nextOne = nextOne or left[1]
      T.ok(nextOne and T.near(T.arrow(), nextOne.wp, 0.2), "and the arrow moves to the next one (" .. tostring(nextOne and nextOne.name) .. ")")
      T.ok(page(T):find((RG.DungeonStanding("The Deadmines").total) .. " for you", 1, true) and page(T):find("1 in your log", 1, true), "the Overview's line counts it in your log")
      -- an arrow you've put somewhere else stays there
      local away = { first.wp[1], 5, 5, "away" }
      RG.Follow(away); T.step(1)
      T.accept(nextOne.id); T.step(3)
      T.ok(T.near(T.arrow(), away, 0.2) or not T.near(T.arrow(), (left[2] or first).wp, 0.2), "an arrow you moved yourself is left alone")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "dungeon-switch",
    about = "switching dungeons from the page's header: the arrows step by the cards' order keeping the tab, the name opens the whole list, and a tracker that's following one stays on it",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 20,
    run = function(T)
      local RG = T.RG
      local DP = RG.DungeonPage
      RG.ShowDungeon("The Deadmines", "bosses"); T.step(1)
      local f = frame(T)
      local list, at = DP.switchList("The Deadmines")
      T.ok(f.strip.prev.dungeon == list[at - 1].name and f.strip.next.dungeon == list[at + 1].name, "the arrows name the dungeons either side")
      click(T, f.strip.next)
      T.ok(RG.UIState.dp.name == list[at + 1].name and RG.UIState.dp.tab == "bosses", "> opens the next one on the same tab")
      T.eq(RG.PrepDungeon(), list[at + 1].name, "and it becomes the one prepared for")
      click(T, f.strip.prev)
      T.eq(RG.UIState.dp.name, "The Deadmines", "< comes back")
      click(T, f.strip.pick)
      local menu = T.W.G.WaypathDungeonList
      T.ok(menu and menu:IsShown(), "the name opens the list")
      local rows, want = 0, nil
      for _, c in ipairs(T.W.frames()) do
        if c:IsVisible() and rawget(c, "dungeon") and rawget(c, "r") then rows = rows + 1; if c.dungeon == "The Stockade" then want = c end end
      end
      T.eq(rows, #list, "of every dungeon")
      click(T, want)
      T.ok(RG.UIState.dp.name == "The Stockade" and not menu:IsShown(), "a click switches and closes it")
      -- the first has nothing before it
      RG.ShowDungeon(list[1].name); T.step(0.5)
      T.ok(not f.strip.prev.dungeon, "no dungeon before the first")
      click(T, f.strip.prev); T.eq(RG.UIState.dp.name, list[1].name, "so < stays put")
      -- following one: browsing doesn't take the tracker with it; Follow does
      RG.ShowDungeon("The Deadmines"); RG.SetTrackerView("dungeon"); T.step(0.5)
      click(T, f.strip.next)
      T.eq(RG.PrepDungeon(), "The Deadmines", "the tracker stays on the dungeon it's following")
      local follow
      for _, c in ipairs(T.W.frames()) do
        local t = rawget(c, "t")
        if c:IsVisible() and type(t) == "table" and t.GetText and clean(t:GetText()):upper() == "FOLLOW ON THE TRACKER" then follow = c end
      end
      click(T, follow)
      T.eq(RG.PrepDungeon(), RG.UIState.dp.name, "until Follow on the tracker moves it")
      click(T, f.strip.pick); RG.ShowTab("route"); T.step(0.5)
      T.ok(not menu:IsShown(), "leaving the page closes the list")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "dungeon-map",
    about = "the Map tab: Classic dungeons have a map with their bosses' faces numbered in order and the quest spots; a face reads in the pane and opens its loot; no map, no tab",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 20,
    run = function(T)
      local RG = T.RG
      local lost, drawn, off = {}, 0, {}
      local art = RG.DUNGEON_ART
      local want = art.columns * math.ceil(art.height / art.tile)
      for name in pairs(RG.DUNGEON_MAPS) do
        drawn = drawn + 1
        local bosses, known, placed = RG.DungeonBosses(name), {}, 0
        for i, b in ipairs(bosses) do known[b.n] = true; if RG.DungeonBossPin(name, i) then placed = placed + 1 end end
        for _, m in ipairs(RG.DungeonFloors(name)) do
          local tiles = 0
          for _, id in ipairs(m.tiles or {}) do if type(id) == "number" and id > 0 then tiles = tiles + 1 end end
          if tiles ~= want then lost[#lost + 1] = name .. ": " .. tiles .. " of " .. want .. " tiles" end
          if m.over then
            local f = io.open("Media/Maps/" .. m.over .. ".tga", "rb")
            if f then f:close() else lost[#lost + 1] = m.over end
          end
          if #RG.DungeonFloors(name) > 1 and (m.name or "") == "" then lost[#lost + 1] = name .. ": a floor without a name" end
          for who, p in pairs(m.pins) do
            if not known[who] or p[1] < 0 or p[1] > 1 or p[2] < 0 or p[2] > 1 then lost[#lost + 1] = name .. ": " .. who end
          end
        end
        for i, b in ipairs(bosses) do if not RG.DungeonBossPin(name, i) then off[#off + 1] = b.n end end
      end
      table.sort(off)
      T.eq(drawn, 26, "every Classic dungeon page has a map")
      T.eq(table.concat(lost, ", "), "", "every map has its pictures and its pins name its own bosses")
      -- (the ones no source gives a spot for, and Tier 0.5's summoned bosses; a new name here means a boss fell off its map)
      T.eq(table.concat(off, ", "), "Deviate Moccasin, Festering Rotslime, Isalien, Jarien, Mor Grayhoof, Plaguemaw the Rotting, Sothos, Theldren, Timmy the Cruel", "every other boss is on its map")
      T.ok(not RG.DungeonMap("The Hall of Thanes"), "a new dungeon has none")
      local tabs = {}
      for _, t in ipairs(RG.DungeonPage.tabs("The Hall of Thanes")) do tabs[t[1]] = true end
      T.ok(not tabs.map, "and so no Map tab")
      RG.ShowDungeon("Wailing Caverns", "map"); T.step(1)
      local function added()
        for _, c in ipairs(T.W.frames()) do local t = rawget(c, "added"); if t and c:IsVisible() and t:IsShown() then return tostring(t:GetTexture()) end end
      end
      T.ok((added() or ""):find("WailingCavernsEast", 1, true), "the part Blizzard's map leaves out is drawn over it")
      RG.ShowDungeon("The Deadmines", "map"); T.step(1)
      T.eq(added(), nil, "and only there")
      local f = frame(T)
      local function pins()
        local out = {}
        for _, c in ipairs(T.W.frames()) do local p = rawget(c, "pin"); if type(p) == "table" and p.name and p.fx and c:IsVisible() then out[p.name] = c end end
        return out
      end
      local function pane() return clean(table.concat(T.W.visibleTexts(f.dpane), "\n")) end
      local at = pins()
      T.ok(at["Rhahk'Zor"] and not at["Edwin VanCleef"], "a floor's bosses stand on its map")
      T.eq(at["Rhahk'Zor"] and at["Rhahk'Zor"].pin.label, "1", "numbered in order")
      T.eq(at["Miner Johnson"] and at["Miner Johnson"].pin.label, "R", "a rare marked R")
      T.ok(pane():find("Rhahk'Zor", 1, true), "the first boss reads in the pane")
      for _, c in ipairs(T.W.frames()) do if rawget(c, "label") == "Ironclad Cove" and c:IsVisible() then click(T, c) break end end
      at = pins()
      T.ok(at["Edwin VanCleef"], "and the next floor's on its own")
      click(T, at["Edwin VanCleef"])
      T.ok(pane():find("Edwin VanCleef", 1, true) and pane():find("Cruel Barb", 1, true), "a click reads that boss")
      local more
      for _, c in ipairs(T.W.frames()) do local t = rawget(c, "t"); if c:IsVisible() and type(t) == "table" and t.GetText and tostring(t:GetText()):find("DROPS", 1, true) then more = c end end
      for _, c in ipairs(T.W.frames()) do local t = rawget(c, "t"); if not more and c:IsVisible() and type(t) == "table" and t.GetText and t:GetText() == "SEE ITS LOOT" then more = c end end
      click(T, more)
      T.ok(RG.UIState.dp.tab == "bosses" and page(T):upper():find("EDWIN VANCLEEF", 1, true), "its button opens its loot")
      click(T, textOn(T, "Show on the map"))
      T.ok(RG.UIState.dp.tab == "map" and RG.UIState.dp.pin == #RG.DungeonBosses("The Deadmines"), "and Show on the map comes back to its face")
      local places
      for _, c in ipairs(T.W.frames()) do if rawget(c, "label") == "Quest places" and c:IsVisible() then places = c end end
      click(T, places)
      T.ok(pins()["Edwin VanCleef"] and pins()["Edwin VanCleef"].pin.quest, "Quest places marks where the quests send you")
      click(T, pins()["Edwin VanCleef"])
      T.ok(pane():find("The Defias Brotherhood", 1, true), "naming the quest")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "dungeon-map-floors",
    about = "a dungeon with floors over each other draws one at a time: it opens on the entrance's, a chip shows another with its own bosses, and Show on the map goes to that boss's floor",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      local floors = {}
      for name in pairs(RG.DUNGEON_MAPS) do local fl = RG.DungeonFloors(name); if #fl > 1 then floors[#floors + 1] = name end end
      table.sort(floors)
      T.ok(#floors >= 4, "the stacked dungeons have floors (" .. table.concat(floors, ", ") .. ")")
      local bad = {}
      for _, name in ipairs(floors) do
        RG.ShowDungeon(name, "map"); T.step(0.5)
        for k, fl in ipairs(RG.DungeonFloors(name)) do
          local function chip(words)
            for _, c in ipairs(T.W.frames()) do
              local l = rawget(c, "label")
              if type(l) == "string" and l:find(words, 1, true) == 1 and c:IsVisible() then return c end
            end
          end
          if chip(fl.name) then click(T, chip(fl.name))
          else                                       -- (too many floors for a button each: the arrows step through them)
            for _ = 1, #RG.DungeonFloors(name) do
              if RG.UIState.dp.mapFloor == k or not chip(">") then break end
              click(T, chip(">"))
            end
          end
          if RG.UIState.dp.mapFloor ~= k then bad[#bad + 1] = name .. " " .. fl.name .. " not shown" end
          for _, c in ipairs(T.W.frames()) do
            local p = rawget(c, "pin")
            if type(p) == "table" and p.fx and not p.quest and c:IsVisible() and select(3, RG.DungeonBossPin(name, p.key)) ~= k then bad[#bad + 1] = name .. " " .. fl.name .. ": " .. tostring(p.name) end
          end
          if broke(T) then bad[#bad + 1] = name .. " " .. fl.name .. ": " .. broke(T); RG.db.errors = {} end
        end
      end
      T.eq(table.concat(bad, " | "), "", "each floor shows its own bosses")
      RG.UIState.dp = nil; RG.ShowDungeon("Blackrock Depths", "map"); T.step(0.5)
      T.ok(RG.DungeonFloors("Blackrock Depths")[RG.UIState.dp.mapFloor].door, "it opens on the entrance's floor")
      local want, floorOf
      for i in ipairs(RG.DungeonBosses("Blackrock Depths")) do
        local _, _, k = RG.DungeonBossPin("Blackrock Depths", i)
        if k and k ~= RG.UIState.dp.mapFloor then want, floorOf = i, k end
      end
      RG.UIState.dp.pin = want; RG.RefreshUINow(); T.step(0.5)
      T.eq(RG.UIState.dp.mapFloor, floorOf, "a boss picked elsewhere brings his floor")
    end,
  },
}
