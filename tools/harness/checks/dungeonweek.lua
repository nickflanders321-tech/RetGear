-- Dungeon card rewards: how runs are counted (ArcadeRewards.lua) and the level 60 rewards (ArcadeDungeonWeek.lua).
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end

local INST = { brd = { "Blackrock Depths", 230 }, spire = { "Blackrock Spire", 229 }, dm = { "Dire Maul", 429 },
  scholo = { "Scholomance", 289 }, sm = { "Scarlet Monastery", 189 } }
local BRD = { "High Interrogator Gerstahn", "Houndmaster Grebmar", "Lord Incendius", "Fineous Darkvire" }
local LBRS = { "Highlord Omokk", "Shadow Hunter Vosh'gajin", "War Master Voone" }
local UBRS = { "Pyroguard Emberseer", "The Beast", "Goraluk Anvilcrack" }

-- every word the card window shows
local function words(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathArcade), "\n")) end
-- a game inside an instance, the card store, and a way to defeat bosses
local function setup(T)
  local G = T.W.G
  T.step(20)
  for _, n in ipairs({ "WaypathArcadePack", "WaypathSetup", "WaypathTour" }) do if G[n] then G[n]:Hide() end end
  local a = T.RG.ArcadeUI.store()
  a.coins, a.tok, a.dpk = 0, { normal = 0, jumbo = 0, super = 0 }, {}
  a.dun, a.dunDay, a.dunClear, a.runs, a.dw, a.mast = {}, {}, {}, {}, nil, {}
  local inside = { "Azeroth", 0 }
  rawset(G, "IsInInstance", function() return inside[2] ~= 0, inside[2] ~= 0 and "party" or "none" end)
  rawset(G, "GetInstanceInfo", function() return inside[1], "party", 1, "", 5, 0, false, inside[2] end)
  local function kill(where, bosses, gap)
    inside[1], inside[2] = INST[where][1], INST[where][2]
    for _, b in ipairs(bosses) do
      T.W.fire("ENCOUNTER_END", 1, b, 1, 5, 1); T.W.fire("BOSS_KILL", 1, b)   -- (the game sends both)
      T.step(gap or 120)
    end
  end
  return a, kill, G
end
-- what a call paid: coins, jumbo and super jumbo packs
local function paid(a, fn)
  local c, j, s = a.coins, a.tok.jumbo or 0, a.tok.super or 0
  fn()
  return (a.coins - c) .. " coins, " .. ((a.tok.jumbo or 0) - j) .. " jumbo, " .. ((a.tok.super or 0) - s) .. " super"
end
local function week(RG, n) RG.ArcadeLockout = function() return n end end
-- a week whose featured dungeon is (or isn't) this one
local function weekFor(RG, name, want)
  for w = 1, 40 do week(RG, w); if (RG.DungeonWeek.featured().name == name) == want then return w end end
end

local CHECKS = {
  {
    name = "dungeon-runs-counted",
    about = "each run counts: the same dungeon twice in a row, and each wing of Blackrock Spire; the game's two events for a kill count once; a repeat boss starts a new run",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local a, kill = setup(T)
      kill("brd", BRD)
      T.ok(a.dun["Blackrock Depths"], "the first run clears")
      T.eq(a.dunDay.n or 0, 0, "as a first clear, not a repeat")
      kill("brd", BRD)
      T.eq(a.dunDay.n, 1, "straight back in: the second run is a repeat clear")
      kill("brd", BRD)
      T.eq(a.dunDay.n, 2, "and the third")
      kill("spire", LBRS)
      T.ok(a.dun["Lower Blackrock Spire"], "Lower Blackrock Spire clears")
      kill("spire", UBRS)
      T.ok(a.dun["Upper Blackrock Spire"], "then Upper Blackrock Spire, in the same instance")
      local before = a.dunDay.n
      kill("spire", { "Mother Smolderweb" })
      T.eq(a.dunDay.n, before, "going back to a cleared wing in the same run pays nothing again")
      local r
      for _, v in pairs(a.runs) do if v.wings["Blackrock Depths"] then r = v end end
      T.eq(r and r.wings["Blackrock Depths"].n, 4, "four bosses count four, though the game says each twice")
      kill("sm", { "Houndmaster Loksey", "Arcanist Doan", "Herod" })
      T.ok(a.dun["Scarlet Monastery"], "Scarlet Monastery still counts as one dungeon")
    end,
  },
  {
    name = "dungeon-old-clears-cover-wings",
    about = "a clear recorded for a whole instance before wings counted apart doesn't pay its wings as first clears again",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local a, kill = setup(T)
      a.dun["Blackrock Spire"] = true
      kill("spire", LBRS)
      T.ok(not a.dun["Lower Blackrock Spire"], "no second first clear")
      T.eq(a.dunDay.n, 1, "it counts as a repeat")
    end,
  },
  {
    name = "dungeon-of-the-week",
    about = "the featured dungeon pays 80 coins, a jumbo and two of its packs for the week's first clear only, and again the next week",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local a = setup(T)
      local RG, DW = T.RG, T.RG.DungeonWeek
      weekFor(RG, "Scholomance", true)
      T.eq(paid(a, function() DW.onClear("Scholomance") end), "80 coins, 1 jumbo, 0 super", "the first clear")
      T.eq(a.dpk["Scholomance"], 2, "and two Scholomance packs")
      T.eq(paid(a, function() DW.onClear("Scholomance") end), "0 coins, 0 jumbo, 0 super", "once a week")
      T.ok(DW.status().featuredDone, "marked done")
      local w = DW.week(); week(RG, w + #DW.LIST)
      T.ok(not DW.status().featuredDone and DW.featured().name == "Scholomance", "a later week: waiting again")
      weekFor(RG, "Scholomance", false)
      T.eq(paid(a, function() DW.onClear("Scholomance") end), "0 coins, 0 jumbo, 0 super", "not featured, nothing extra")
      local seen = {}
      for i = 1, #DW.LIST do week(RG, i); seen[DW.featured().name] = true end
      local n = 0; for _ in pairs(seen) do n = n + 1 end
      T.eq(n, #DW.LIST, "every level 60 dungeon gets its week")
    end,
  },
  {
    name = "dungeon-tour",
    about = "different dungeons in a week pay at 3, 5 and 7, once each; the same dungeon counts once; the week resets",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local a = setup(T)
      local RG, DW = T.RG, T.RG.DungeonWeek
      weekFor(RG, "Dire Maul North", true)
      local order = { "Blackrock Depths", "Blackrock Depths", "Scholomance", "Dire Maul East", "Stratholme Living", "Lower Blackrock Spire", "Dire Maul West", "Stratholme Undead", "Upper Blackrock Spire" }
      local got = {}
      for i, name in ipairs(order) do got[i] = paid(a, function() DW.onClear(name) end) end
      T.eq(got[1] .. " / " .. got[2] .. " / " .. got[3], "0 coins, 0 jumbo, 0 super / 0 coins, 0 jumbo, 0 super / 0 coins, 0 jumbo, 0 super", "two different dungeons: nothing yet")
      T.eq(got[4], "40 coins, 1 jumbo, 0 super", "the third")
      T.eq(got[6], "60 coins, 1 jumbo, 0 super", "the fifth")
      T.eq(got[8], "100 coins, 1 jumbo, 1 super", "the seventh")
      T.eq(got[9], "0 coins, 0 jumbo, 0 super", "nothing beyond")
      T.eq(DW.tourCount(), 8, "eight different dungeons counted")
      week(RG, DW.week() + 1)
      T.eq(DW.tourCount(), 0, "a new week starts at none")
    end,
  },
  {
    name = "dungeon-final-and-guild",
    about = "the final boss of a cleared run pays once a dungeon a day; a run with three guildmates pays, twice a day at most",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local a, kill, G = setup(T)
      local RG, DW = T.RG, T.RG.DungeonWeek
      weekFor(RG, "Dire Maul North", true)
      kill("brd", { "Emperor Dagran Thaurissan" })
      T.ok(not DW.status().finals["Blackrock Depths"], "the final boss alone isn't a run")
      kill("brd", { "High Interrogator Gerstahn", "Houndmaster Grebmar" })
      T.ok(DW.status().finals["Blackrock Depths"], "with the run cleared it counts")
      T.eq(paid(a, function() DW.onFinal("Blackrock Depths") end), "0 coins, 0 jumbo, 0 super", "once a day")
      T.eq(paid(a, function() DW.onFinal("Scholomance") end), "15 coins, 1 jumbo, 0 super", "each dungeon its own")
      T.eq(DW.status().guild, 0, "no guildmates, no guild run")
      local mates = 2
      local was = { G.UnitExists, G.UnitIsInMyGuild }
      rawset(G, "UnitExists", function(u) if tostring(u):find("^party%d") then return true end return was[1] and was[1](u) end)
      rawset(G, "UnitIsInMyGuild", function(u) local i = tonumber(tostring(u):match("^party(%d)")); return i ~= nil and i <= mates end)
      kill("brd", BRD)
      T.eq(DW.status().guild, 0, "two guildmates aren't enough")
      mates = 3
      kill("brd", BRD)
      T.eq(DW.status().guild, 1, "three are")
      kill("scholo", { "Rattlegore", "Vectus", "Marduk Blackpool", "Jandice Barov" })
      T.eq(DW.status().guild, 2, "once a run")
      kill("brd", BRD)
      T.eq(DW.status().guild, 2, "twice a day at most")
      T.eq(paid(a, function() DW.onGuild("Scholomance") end), "0 coins, 0 jumbo, 0 super", "and nothing after")
      rawset(G, "UnitExists", was[1]); rawset(G, "UnitIsInMyGuild", was[2])
    end,
  },
  {
    name = "dungeon-mastery",
    about = "5, 10 and 25 clears of a dungeon pay once each, past runs counted from the game's kill statistics",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local a, _, G = setup(T)
      local RG, DW = T.RG, T.RG.DungeonWeek
      weekFor(RG, "Dire Maul North", true)
      for _ = 1, 4 do DW.onClear("Dire Maul East") end
      T.eq(paid(a, function() DW.onClear("Dire Maul East") end), "50 coins, 1 jumbo, 0 super", "the fifth clear")
      for _ = 6, 9 do DW.onClear("Dire Maul East") end
      T.eq(paid(a, function() DW.onClear("Dire Maul East") end), "100 coins, 1 jumbo, 0 super", "the tenth")
      for _ = 11, 24 do DW.onClear("Dire Maul East") end
      T.eq(paid(a, function() DW.onClear("Dire Maul East") end), "0 coins, 1 jumbo, 1 super", "the twenty-fifth")
      T.eq(paid(a, function() DW.onClear("Dire Maul East") end), "0 coins, 0 jumbo, 0 super", "nothing after")
      local was = G.GetStatistic
      rawset(G, "GetStatistic", function(id) if id == 1095 then return "12" end return "--" end)
      T.eq(paid(a, function() DW.retro() end), "150 coins, 2 jumbo, 0 super", "twelve past Depths runs: two steps at once")
      T.eq(DW.mastery("Blackrock Depths"), 12, "twelve clears")
      T.eq(paid(a, function() DW.retro() end), "0 coins, 0 jumbo, 0 super", "once")
      rawset(G, "GetStatistic", was)
    end,
  },
  {
    name = "dungeon-rewards-from-60",
    about = "below 60 clears pay as before and count toward mastery, with the level 60 rewards waiting until 60",
    race = "Orc", class = "WARRIOR", level = 58,
    run = function(T)
      local a, kill = setup(T)
      local RG, DW = T.RG, T.RG.DungeonWeek
      weekFor(RG, "Blackrock Depths", true)
      for _ = 1, 5 do kill("brd", { "Emperor Dagran Thaurissan", "High Interrogator Gerstahn", "Houndmaster Grebmar" }) end
      T.ok(a.dun["Blackrock Depths"], "the clear counts")
      T.eq(DW.mastery("Blackrock Depths"), 5, "and toward mastery")
      T.eq(a.tok.super or 0, 0, "no level 60 pay")
      T.eq(select(3, DW.mastery("Blackrock Depths")), 0, "no step paid yet")
      T.eq(DW.tourCount(), 0, "no tour")
      DW.open(); T.step(1)
      T.ok(words(T):find("begin at level 60", 1, true), "the view says these begin at 60")
      local was = T.W.G.UnitLevel
      T.W.G.UnitLevel = function() return 60 end
      T.eq(paid(a, function() DW.retro() end), "50 coins, 1 jumbo, 0 super", "at 60 the earned step pays")
      T.W.G.UnitLevel = was
    end,
  },
  {
    name = "dungeon-week-pages",
    about = "the week shows on the Cards page (it left Journey's level 60 page, 2026-12-04), the featured dungeon's page and the cards' Dungeon week view",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
    run = function(T)
      local a = setup(T)
      local RG, DW = T.RG, T.RG.DungeonWeek
      weekFor(RG, "Scholomance", true)
      local function page() return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), "\n")) end
      RG.ShowTab("cards"); T.step(1.5); RG.RefreshUINow()
      T.ok(page():find("THIS WEEK IN DUNGEONS", 1, true) and page():find("Dungeon of the week: Scholomance", 1, true), "the Cards page names it")
      RG.ShowTab("route"); T.step(1); RG.RefreshUINow()
      T.ok(not page():find("THIS WEEK IN DUNGEONS", 1, true), "Quests doesn't")
      RG.ShowTab("cards"); T.step(1); RG.RefreshUINow()
      T.ok(page():find("Dungeon tour: 0 of 7", 1, true), "and the tour")
      RG.ShowDungeon("Scholomance"); T.step(1)
      T.ok(page():find("Dungeon of the week", 1, true) and page():find("80 coins", 1, true), "its page says what the first clear pays")
      RG.ShowDungeon("Blackrock Depths"); T.step(1)
      T.ok(not page():find("Dungeon of the week", 1, true), "another dungeon's doesn't")
      DW.open(); T.step(1)
      T.ok(RG.ArcadeView.mode == "today" and RG.ArcadeView.todaySub == "dungeons", "the cards open on the week")
      local all = words(T)
      T.ok(all:find("Dungeon of the week: Scholomance", 1, true) and all:upper():find("MASTERY", 1, true), "with the featured dungeon and mastery")
      T.eq(RG.db.errors and RG.db.errors[1] and RG.db.errors[1].msg, nil, "no error")
    end,
  },
}
-- (rewards are counted a day at a time and these play up to 40 minutes of runs: each starts at noon, so one run after
-- 23:30 doesn't cross midnight halfway: run.lua's `noon`)
for _, c in ipairs(CHECKS) do c.noon = true end
return CHECKS
