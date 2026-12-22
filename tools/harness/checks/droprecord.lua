-- Drop rates you count yourself (DropRecord.lua): where the quest data names who drops a quest's item but not how
-- often (Notation, Notation, Notation: Fel Ash Experimentation Notes from Ashen Acolytes, Mount Hyjal), the add-on counts
-- your kills and the items you loot from them: what it's counted so far from the first kill, a rough rate from 5 kills,
-- the rate from 30. And what a quest took (RG.QuestRunSummary), shown at its hand-in.
local QUEST, ITEM, ACOLYTE = 95317, 274396, 260422

return {
  {
    name = "drop-rate-counted",
    about = "a quest item with no known rate gets one from your own kills and loot, marked as yours",
    race = "Orc", class = "WARRIOR", level = 57,
    run = function(T)
      local RG, G = T.RG, T.W.G
      local d = T.quest(QUEST)
      local o = d and d.o and d.o[1]
      T.ok(o and o[1] == "i" and o[6] == ITEM and not o[7], "the quest data names who drops the notes, with no rate")
      if not (o and o[1] == "i" and not o[7]) then return end
      T.ok(T.accept(QUEST), "Notation, Notation, Notation accepted")
      T.W.fire("QUEST_LOG_UPDATE"); T.step(2)
      local x = RG.DropInfo(QUEST)[1]
      T.ok(x and not x.rate and x.text:find("Ashen Acolyte", 1, true), "before any kills: who drops it, no rate (" .. tostring(x and x.text) .. ")")

      local saved = { UnitGUID = G.UnitGUID, UnitIsDead = G.UnitIsDead, UnitIsTapDenied = G.UnitIsTapDenied,
        GetNumLootItems = G.GetNumLootItems, GetLootSlotLink = G.GetLootSlotLink, GetLootSourceInfo = G.GetLootSourceInfo }
      local target
      G.UnitGUID = function(u) if u == "target" then return target end return saved.UnitGUID(u) end
      G.UnitIsDead = function(u) if u == "target" then return target ~= nil end return saved.UnitIsDead and saved.UnitIsDead(u) end
      G.UnitIsTapDenied = function(u) if u == "target" then return false end return saved.UnitIsTapDenied and saved.UnitIsTapDenied(u) end
      local loot
      G.GetNumLootItems = function() return loot and 1 or 0 end
      G.GetLootSlotLink = function() return loot and ("|cffffffff|Hitem:" .. ITEM .. "::::::::57:::::|h[Fel Ash Experimentation Notes]|h|r") end
      G.GetLootSourceInfo = function() return loot, 1 end
      -- 32 kills, every 4th drops the notes. Each corpse is seen dead as your target, and the ones with notes are looted
      -- (looted twice: the same corpse counts once)
      local function at(i)
        x = RG.DropInfo(QUEST)[1]
        local t = tostring(x and x.text)
        if i == 1 then T.ok(x and not x.rate and t:find("no drops in 1 kill yet", 1, true), "1 kill, no drop: counted from the first kill (" .. t .. ")") end
        if i == 3 then T.ok(x and not x.rate and t:find("no drops in 3 kills yet", 1, true), "3 kills, no drop: the count goes up (" .. t .. ")") end
        if i == 4 then T.ok(x and not x.rate and t:find("1 in 4 kills so far", 1, true), "4 kills: too few for a rate, what's counted so far (" .. t .. ")") end
        if i == 9 then T.ok(x and x.rate and x.mine and t:find("~22%", 1, true) and t:find("rough: 2 in 9 of your kills", 1, true),
          "9 kills: a rough rate of your own (" .. t .. ")") end
        if i == 12 then
          local r = RG.db.drops and RG.db.drops[ITEM] and RG.db.drops[ITEM][ACOLYTE]
          T.ok(r and r[1] == 12 and r[2] == 3, "counted 12 kills and 3 drops (" .. tostring(r and r[1]) .. ", " .. tostring(r and r[2]) .. ")")
          T.ok(x and x.rate and x.mine and t:find("~25%", 1, true) and t:find("rough: 3 in 12 of your kills", 1, true),
            "12 kills: the rate is shown, marked as yours and rough (" .. t .. ")")
        end
        if i == 32 then
          T.ok(x and x.rate and x.mine and t:find("25%", 1, true) and not t:find("~", 1, true) and t:find("your 32 kills", 1, true),
            "32 kills: the rate, no longer rough (" .. t .. ")")
        end
      end
      for i = 1, 32 do
        target = string.format("Creature-0-1-2-3-%d-%010d", ACOLYTE, i)
        T.W.fire("PLAYER_TARGET_CHANGED")
        if i % 4 == 0 then loot = target; T.W.fire("LOOT_OPENED"); T.W.fire("LOOT_READY"); loot = nil end
        at(i)
      end
      for k, v in pairs(saved) do G[k] = v end
      T.ok(RG.SHARED_KEYS and RG.SHARED_KEYS.drops, "the counts are account-wide")
      -- on the card: the mob's line has the kills, the drops and your rate
      local row = x and x.rows and x.rows[1]
      T.ok(row and row.kills == 32 and row.drops == 8 and row.mine and not row.rough, "the mob's line: 32 kills, 8 drops, your rate (" ..
        tostring(row and row.kills) .. ", " .. tostring(row and row.drops) .. ")")
    end,
  },
  {
    name = "kills-counted-with-a-known-rate",
    about = "a quest item whose rate the data knows: your kills and drops are counted all the same, and the card lists them beside the data's rate",
    race = "Human", class = "MAGE", level = 12,
    run = function(T)
      local RG, G = T.RG, T.W.G
      local Q, PAW = 102, 725   -- Patrolling Westfall: Gnoll Paw
      local o = T.quest(Q).o[1]
      T.ok(o[1] == "i" and o[6] == PAW and o[7], "the quest data has Gnoll Paw's drop rates")
      RG.SetRouteMode("log", true)
      T.ok(T.accept(Q), "Patrolling Westfall accepted")
      T.W.fire("QUEST_LOG_UPDATE"); T.step(2)
      local gnoll = o[5][1]
      local saved = { UnitGUID = G.UnitGUID, UnitIsDead = G.UnitIsDead, UnitIsTapDenied = G.UnitIsTapDenied,
        GetNumLootItems = G.GetNumLootItems, GetLootSlotLink = G.GetLootSlotLink, GetLootSourceInfo = G.GetLootSourceInfo }
      local target, loot
      G.UnitGUID = function(u) if u == "target" then return target end return saved.UnitGUID(u) end
      G.UnitIsDead = function(u) if u == "target" then return target ~= nil end return saved.UnitIsDead and saved.UnitIsDead(u) end
      G.UnitIsTapDenied = function(u) if u == "target" then return false end return saved.UnitIsTapDenied and saved.UnitIsTapDenied(u) end
      G.GetNumLootItems = function() return loot and 1 or 0 end
      G.GetLootSlotLink = function() return loot and ("|cffffffff|Hitem:" .. PAW .. "::::::::12:::::|h[Gnoll Paw]|h|r") end
      G.GetLootSourceInfo = function() return loot, 1 end
      -- 5 kills, 3 of them drop a paw
      for i = 1, 5 do
        target = string.format("Creature-0-1-2-3-%d-%010d", gnoll, i)
        T.W.fire("PLAYER_TARGET_CHANGED")
        if i <= 3 then loot = target; T.W.fire("LOOT_OPENED"); loot = nil end
      end
      target = nil
      for k, v in pairs(saved) do G[k] = v end
      local r = RG.db.drops and RG.db.drops[PAW] and RG.db.drops[PAW][gnoll]
      T.ok(r and r[1] == 5 and r[2] == 3, "5 kills and 3 drops counted (" .. tostring(r and r[1]) .. ", " .. tostring(r and r[2]) .. ")")
      local x = RG.DropInfo(Q, "Gnoll Paw")[1]
      local row = x and x.rows and x.rows[1]
      T.ok(x and x.rate and row and row.kills == 5 and row.drops == 3, "its line has them")
      T.ok(row and row.rate == o[7][1] and not row.mine, "and the rate is still the data's, not one worked out from 5 kills (" .. tostring(row and row.rate) .. ")")
      T.ok(x and x.kills == 5 and x.drops == 3, "and they add up for the item (" .. tostring(x and x.kills) .. ", " .. tostring(x and x.drops) .. ")")
      -- on the card
      T.go(T.Wd.objectiveSpot(Q))
      RG.Objective(true); RG.RefreshStepView(); T.step(1)
      local f = G.WaypathStepView
      local out = {}
      for _, t in ipairs(T.W.visibleTexts(f)) do out[#out + 1] = (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
      local all = table.concat(out, "\n")
      T.ok(row and all:find("\n" .. row.name .. "\n5\n3\n", 1, true), "the card: the mob, 5 kills, 3 drops, then its rate")
    end,
  },
  {
    name = "drop-counts-into-play-log",
    about = "a quest's own drop counts (only while it needs the item) go into the play log when it leaves the log, as one I event per item and mob",
    race = "Human", class = "MAGE", level = 12,
    run = function(T)
      local RG, G = T.RG, T.W.G
      local Q, PAW = 102, 725   -- Patrolling Westfall: Gnoll Paw
      local o = T.quest(Q).o[1]
      local gnoll = o[5][1]
      RG.SetRouteMode("log", true)
      T.ok(T.accept(Q), "Patrolling Westfall accepted")
      T.W.fire("QUEST_LOG_UPDATE"); T.step(2)
      local saved = { UnitGUID = G.UnitGUID, UnitIsDead = G.UnitIsDead, UnitIsTapDenied = G.UnitIsTapDenied,
        GetNumLootItems = G.GetNumLootItems, GetLootSlotLink = G.GetLootSlotLink, GetLootSourceInfo = G.GetLootSourceInfo }
      local target, loot, n
      G.UnitGUID = function(u) if u == "target" then return target end return saved.UnitGUID(u) end
      G.UnitIsDead = function(u) if u == "target" then return target ~= nil end return saved.UnitIsDead and saved.UnitIsDead(u) end
      G.UnitIsTapDenied = function(u) if u == "target" then return false end return saved.UnitIsTapDenied and saved.UnitIsTapDenied(u) end
      G.GetNumLootItems = function() return loot and 1 or 0 end
      G.GetLootSlotLink = function() return loot and ("|cffffffff|Hitem:" .. PAW .. "::::::::12:::::|h[Gnoll Paw]|h|r") end
      G.GetLootSourceInfo = function() return loot, n end
      -- 7 kills, 3 drop paws (the third corpse has two), each looted twice: 7 kills, 3 drops, 4 paws
      for i = 1, 7 do
        target = string.format("Creature-0-1-2-3-%d-%010d", gnoll, 500 + i)
        T.W.fire("PLAYER_TARGET_CHANGED")
        n = (i == 3) and 2 or 1
        if i <= 3 then loot = target; T.W.fire("LOOT_OPENED"); T.W.fire("LOOT_OPENED"); loot = nil end
      end
      target = nil
      for k, v in pairs(saved) do G[k] = v end
      local c = RG.db.runs and RG.db.runs[Q] and RG.db.runs[Q].d and RG.db.runs[Q].d[PAW] and RG.db.runs[Q].d[PAW][gnoll]
      T.ok(c and c[1] == 7 and c[2] == 3 and c[3] == 4, "the quest's own counts: 7 kills, 3 drops, 4 paws (" ..
        tostring(c and c[1]) .. ", " .. tostring(c and c[2]) .. ", " .. tostring(c and c[3]) .. ")")
      -- abandoned: the counts are still the rate while on the quest, and go into the log
      T.Wd.abandon(Q); T.step(2)
      local L = T.db().learn
      local run = L and L.runs and L.runs[RG.db.learnRun]
      local B = RG.LearnB36
      local want = "I," .. B(Q) .. ","
      local tail = "," .. table.concat({ B(PAW), B(gnoll), B(7), B(3), B(4) }, ",")
      local hit
      for _, e in ipairs(run and run.ev or {}) do if e:sub(1, #want) == want then hit = e end end
      T.ok(hit and hit:sub(-#tail) == tail, "the play log has the quest's I event: item, mob, 7 kills, 3 drops, 4 paws (" .. tostring(hit) .. ")")
      local f = 0
      for _ in ((hit or "") .. ","):gmatch("([^,]*),") do f = f + 1 end
      T.eq(f, 14, "an I event has 9 fields and 5 more")
      T.ok(hit and not hit:find("[^%w,;%.%-%+ ]"), "only characters the sharing passes on")
      T.ok(not (RG.db.runs and RG.db.runs[Q]), "the quest's counts are done with")
    end,
  },
  {
    name = "what-it-took",
    about = "one or two feathers a kill are counted as such, and at the hand-in the card says what the quest took: kills, XP, time, feathers a kill, coin and vendor value",
    race = "Orc", class = "MAGE", level = 57,
    run = function(T)
      local RG, G = T.RG, T.W.G
      local Q, FEATHER, HARPY, GREY = 92147, 268997, 249220, 2589   -- Highfeather Helper: Wormwing Pinfeathers; Linen Cloth
      local o = T.quest(Q).o[1]
      T.ok(o[1] == "i" and o[6] == FEATHER and o[7] and o[7][1] == 100 and o[9] == 1.5,
        "the data: every Wormwing harpy drops the feathers, one and a half a drop (" .. tostring(o[7] and o[7][1]) .. ", " .. tostring(o[9]) .. ")")
      RG.SetRouteMode("log", true)
      T.ok(T.accept(Q), "Highfeather Helper accepted")
      T.W.fire("QUEST_LOG_UPDATE"); T.step(2)
      local x = RG.DropInfo(Q)[1]
      T.ok(x and x.each == 1.5, "the card knows a drop is one and a half feathers")
      local saved = { UnitGUID = G.UnitGUID, UnitIsDead = G.UnitIsDead, UnitIsTapDenied = G.UnitIsTapDenied,
        GetNumLootItems = G.GetNumLootItems, GetLootSlotLink = G.GetLootSlotLink, GetLootSourceInfo = G.GetLootSourceInfo, GetLootSlotType = G.GetLootSlotType }
      local target, loot, nfeathers
      G.UnitGUID = function(u) if u == "target" then return target end return saved.UnitGUID(u) end
      G.UnitIsDead = function(u) if u == "target" then return target ~= nil end return saved.UnitIsDead and saved.UnitIsDead(u) end
      G.UnitIsTapDenied = function(u) if u == "target" then return false end return saved.UnitIsTapDenied and saved.UnitIsTapDenied(u) end
      -- each corpse: the feathers (one or two), 37 copper and a Linen Cloth (what it sells for: the game's item data)
      G.GetNumLootItems = function() return loot and 3 or 0 end
      G.GetLootSlotType = function(i) return i == 2 and 2 or 1 end
      G.GetLootSlotLink = function(i)
        if not loot then return nil end
        if i == 1 then return "|cffffffff|Hitem:" .. FEATHER .. "::::::::57:::::|h[Wormwing Pinfeather]|h|r" end
        if i == 3 then return "|cffffffff|Hitem:" .. GREY .. "::::::::57:::::|h[Linen Cloth]|h|r" end
      end
      G.GetLootSourceInfo = function(i) if not loot then return nil end return loot, (i == 1 and nfeathers) or (i == 2 and 37) or 1 end
      -- 10 kills: 15 feathers; each corpse seen dead as your target, its XP line, then looted (twice: once is counted)
      for i = 1, 10 do
        target = string.format("Creature-0-1-2-3-%d-%010d", HARPY, 7000 + i)
        T.W.fire("PLAYER_TARGET_CHANGED")
        T.W.fire("CHAT_MSG_COMBAT_XP_GAIN", "Wormwing Harpy dies, you gain 1,250 experience. (+625 exp Rested bonus)")
        nfeathers = (i % 2 == 0) and 2 or 1
        loot = target; T.W.fire("LOOT_OPENED"); T.W.fire("LOOT_OPENED"); loot = nil
      end
      target = nil
      for k, v in pairs(saved) do G[k] = v end
      T.step(4)   -- (the game's item cache answers a moment later: the sale is counted then)
      local price = select(11, G.C_Item.GetItemInfo(GREY)) or 0
      local r = RG.db.drops and RG.db.drops[FEATHER] and RG.db.drops[FEATHER][HARPY]
      T.ok(r and r[1] == 10 and r[2] == 10 and r[3] == 15, "10 kills, 10 of them dropped feathers, 15 feathers (" ..
        tostring(r and r[1]) .. ", " .. tostring(r and r[2]) .. ", " .. tostring(r and r[3]) .. ")")
      x = RG.DropInfo(Q)[1]
      local row = x and x.rows and x.rows[1]
      T.ok(row and row.kills == 10 and row.drops == 15, "the card's line: 10 kills, 15 drops (" .. tostring(row and row.kills) .. ", " .. tostring(row and row.drops) .. ")")
      local s = RG.QuestRunSummary(Q)
      T.ok(price > 0, "Linen Cloth sells for something (" .. price .. ")")
      T.ok(s and s.kills == 10 and s.xp == 12500 and s.items == 15 and s.perKill == 1.5 and s.copper == 370 and s.vendor == price * 10,
        "what it took so far: 10 kills, 12,500 XP, 15 feathers (1.5 a kill), 3s 70c looted, ten Linen Cloth to sell (" .. (s and table.concat({
          s.kills, tostring(s.xp), s.items, tostring(s.perKill), s.copper, s.vendor }, ", ") or "nothing") .. ")")
      T.ok(s and s.mobs[1] and s.mobs[1][1] == "Wormwing Harpy" and s.mobs[1][2] == 10, "by mob: Wormwing Harpy, 10")
      -- the rest of the feathers, and to the hand-in: the card shows what it took beside Phoebe Highfeather
      T.work(Q)
      T.W.fire("QUEST_LOG_UPDATE"); T.step(2)
      s = RG.QuestRunSummary(Q)
      T.ok(s and s.done, "the objectives are done: the time stops")
      T.go(T.quest(Q).e)
      RG.Objective(true); RG.RefreshStepView(); T.step(1)
      local f = G.WaypathStepView
      local out = {}
      for _, t in ipairs(T.W.visibleTexts(f)) do out[#out + 1] = (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
      local all = table.concat(out, "\n")
      T.ok(all:find("HAND IN", 1, true) and all:find("Highfeather Helper", 1, true), "the card is the hand-in")
      T.ok(all:find("What it took", 1, true), "it says what the quest took")
      T.ok(all:find("\n10\nkills\n", 1, true) and all:find("\n12,500\nxp\n", 1, true), "kills and XP, each with its word under it")
      T.ok(all:find("\n1.5\nper kill\n", 1, true), "feathers a kill")
      T.ok(all:find("\n3 70\nlooted\n", 1, true) and all:find("\nvendor", 1, true), "the coin looted and what the rest sells for")
      T.ok(all:find("\ntime", 1, true), "and how long it took")
      T.handIn(Q)
      T.ok(not (RG.db.runs and RG.db.runs[Q]), "handed in: what it took is done with")
    end,
  },
}
