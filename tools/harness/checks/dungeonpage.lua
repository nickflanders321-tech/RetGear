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
    name = "dungeon-ready-check",
    about = "the Overview lists the pickups in order with the arrow; the Quests tab reads a quest and its chain; the buttons work; the tab and back lead where expected",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 20,
    run = function(T)
      local RG = T.RG
      RG.ShowDungeon("The Deadmines"); T.step(1)
      T.ok(page(T):find("BEFORE YOU GO", 1, true), "the Overview opens on what to do before the run")
      local stops = lines(T, "stop")
      T.ok(#stops >= 2 and stops[1].line.picked, "numbered stops, the first picked (" .. #stops .. ")")
      T.ok(page(T):find("Collecting Memories", 1, true) and page(T):find("Gryan Stoutmantle", 1, true), "with the quests and who gives them")
      local f = frame(T)
      T.ok(f.acts:IsShown(), "the page has its buttons")
      RG.DungeonPage.setTab("quests"); T.step(0.5)
      local rows = lines(T, 166)
      T.ok(rows[1], "The Defias Brotherhood is in the quest list")
      click(T, rows[1])
      local pane = clean(table.concat(T.W.visibleTexts(f.dpane), "\n"))
      T.ok(pane:find("The Defias Brotherhood", 1, true) and pane:upper():find("THE CHAIN", 1, true), "clicking it reads it, with its chain")
      T.ok(pane:find("Wiley the Black", 1, true), "the chain says who each step is with")
      -- the section's tab leaves the page for the cards
      click(T, f.subBtns and f.subBtns.dungeons or f.dhead.back)
      T.ok(not RG.UIState.dp, "the Dungeon quests tab shows the cards again")
      RG.ShowDungeon("The Deadmines", "quests"); T.step(0.5); RG.ShowTab("route"); T.step(0.5)
      T.ok(not RG.UIState.dp and not f.dpane:IsShown() and not f.dhead:IsShown() and f.show:IsShown(), "another page puts the dungeon page away")
      -- a narrow window stacks the pane under the list
      RG.ShowDungeon("The Deadmines", "quests"); f:SetSize(640, 480); RG.UIRelayout(); RG.RefreshUINow(); T.step(0.5)
      T.ok(RG.DungeonPage.stacked and f.dpane:IsShown() and (f.dpane:GetTop() or 0) < (f.dhead:GetBottom() or 0), "in a narrow window the quest reads under the list")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "dungeon-bosses",
    about = "the Bosses and loot tab: bosses in order with their loot, picking one reads it, the upgrades filter, other drops; rewards on quests",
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
      local rows = lines(T, "boss")
      T.eq(#rows, #bosses, "a line for each boss")
      click(T, rows[#rows])
      local function pane() return clean(table.concat(T.W.visibleTexts(f.dpane), "\n")) end
      T.ok(pane():find("Edwin VanCleef", 1, true) and pane():find("Cruel Barb", 1, true), "picking VanCleef shows his loot")
      T.ok(pane():find("20% drop", 1, true), "with the drop chance")
      T.ok(pane():find("Classic", 1, true), "and says whose chances those are")
      local mine
      for _, c in ipairs(T.W.frames()) do if rawget(c, "label") == "Upgrades for me" and c:IsVisible() then mine = c end end
      click(T, mine)
      T.ok(RG.UIState.dp.mine, "the upgrades filter turns on")
      T.eq(broke(T), nil, "no error")
      local other = lines(T, "other")
      T.ok(other[1], "other drops have their own line")
      click(T, other[1]); T.eq(broke(T), nil, "other drops draw")
      local rw = RG.DungeonRewards(166)
      T.ok(#rw == 3 and rw[1][4], "The Defias Brotherhood offers a choice of three")
      RG.ShowDungeon("The Deadmines", "quests", { quest = 166 }); T.step(1)
      T.ok(pane():find("Chausses of Westfall", 1, true) and pane():upper():find("CHOOSE ONE", 1, true), "and the page shows them")
    end,
  },
}
