-- Waypath+ Journey > Dungeons: where a dungeon stands for you. Its card (UIPages.lua) says how many of its quests you've
-- done ("5/8 quests completed") and marks the dungeon Completed once nothing is left for you in it (the user's rule,
-- 2026-12-05): you've run it at least once, you have its key if it asks for one and every quest of it is done. (Nothing
-- there beating what you wear was a fourth until 2026-12-16: the upgrades were often wrong, and held runs open.)
--   RG.DungeonRan(name)                  have you finished it at least once
--   RG.DungeonStanding(name[, plan])     { done, total, left, inLog, toCollect, ran, keysMissing, complete, checks }
local _, RG = ...

-- "Run at least once" is the game's own record: WoW Forever's Legacy challenges (Novice, Experienced and Master
-- Spelunker) tick a criterion a dungeon, and a wing of one has its own. { achievement, criterion }, read from the client's
-- Achievement and CriteriaTree tables (the data/wago branch, build 1.60.1); the dungeons that aren't split into wings
-- are in the card game's list, RG.ARCADE_DUNGEON_LEGACY (ArcadeDungeons.lua, generated from the same tables).
local WING = {
  ["Scarlet Monastery Graveyard"] = { { 62032, 116058 }, { 64017, 117740 } },
  ["Scarlet Monastery Library"] = { { 62032, 116059 }, { 64017, 117741 } },
  ["Scarlet Monastery Armory"] = { { 62032, 116060 }, { 64017, 117742 } },
  ["Scarlet Monastery Cathedral"] = { { 62032, 3264 }, { 64017, 117743 } },
  ["Stratholme Living"] = { { 62033, 119884 }, { 64018, 117755 } },
  ["Stratholme Undead"] = { { 62033, 18471 }, { 64018, 117756 } },
  ["Lower Blackrock Spire"] = { { 62033, 18534 }, { 64018, 117752 } },
  ["Upper Blackrock Spire"] = { { 62033, 3268 }, { 64018, 117753 } },
  ["Dire Maul East"] = { { 62033, 545 }, { 64018, 117757 } },
  ["Dire Maul North"] = { { 62033, 18535 }, { 64018, 117758 } },
  ["Dire Maul West"] = { { 62033, 546 }, { 64018, 117759 } },
}
-- the game's kill statistic for a wing's last boss (the same tables: "General Drakkisath kills (Upper Blackrock Spire)")
local WING_STAT = {
  ["Upper Blackrock Spire"] = { 1096 }, ["Lower Blackrock Spire"] = { 6145 }, ["Scarlet Monastery Cathedral"] = { 1093, 6786 },
  ["Stratholme Undead"] = { 1097, 15031 }, ["Dire Maul North"] = { 6146 },
}
-- (the route's name for a dungeon, where the game's list has another)
local WHOLE = { ["Excavation Site"] = "Excavation Site: Wetlands" }

-- Only this character's: the achievements are the account's, so an alt had every dungeon your other characters ran and
-- the guide left out every dungeon run (2026-12-20). The game says who ticked a criterion (the 6th value); without a
-- name it isn't taken as this character's. GetAchievementInfo's wasEarnedByMe isn't asked: on WoW Forever it says yes
-- on an alt of another account of yours, which had Excavation Site run when it never was (the user, 2026-12-23).
-- (The card game's packs, ArcadeRewards.lua, still count the account's.)
local function me() return UnitName and UnitName("player") or nil end
local function criterionDone(ach, crit)
  if GetAchievementCriteriaInfoByID then
    local ok, _, _, done, _, _, who = pcall(GetAchievementCriteriaInfoByID, ach, crit)
    if ok and done == true and type(who) == "string" and who ~= "" and who:match("^[^%-]+") == me() then return true end
  end
  return false
end
-- a dungeon not split into wings: its criteria in the Legacy challenges, or its last boss's kill statistic (this
-- character's own: on WoW Forever the statistics are kept per character, unlike the achievements. The user's level 23,
-- just back from Wailing Caverns, read 1 kill while the account's challenge was done by another, 2026-12-21)
local function wholeRan(name)
  for _, e in ipairs((RG.ARCADE_DUNGEON_LEGACY or {})[name] or {}) do
    if criterionDone(e[1], e[2]) then return true end
  end
  return RG.ArcadeDungeonKills and (RG.ArcadeDungeonKills(name) or 0) > 0 or false
end

-- (asked for every card each time the page is drawn: kept until the next RG.Epoch, and for good once it's true)
local ranMemo, ranAt = {}, -1
function RG.DungeonRan(name)
  if not name then return false end
  local seen = RG.db and RG.db.dungeonRan
  if seen and seen[name] then return true end
  local at = RG.Epoch and RG.Epoch() or 0
  if at ~= ranAt then ranMemo, ranAt = {}, at end
  if ranMemo[name] ~= nil then return ranMemo[name] end
  local ran = false
  local wing = WING[name]
  if wing then
    for _, e in ipairs(wing) do if criterionDone(e[1], e[2]) then ran = true break end end
    if not ran and RG.ArcadeStatKills then
      for _, id in ipairs(WING_STAT[name] or {}) do if (RG.ArcadeStatKills(id) or 0) > 0 then ran = true break end end
    end
  else
    local ok, v = pcall(wholeRan, WHOLE[name] or name)
    ran = ok and v and true or false
  end
  ranMemo[name] = ran
  if ran and RG.db then RG.db.dungeonRan = RG.db.dungeonRan or {}; RG.db.dungeonRan[name] = true end
  return ran
end

-- Have you been inside it for a real run (Group.lua's run log)? The Ordered Guide's dungeons (DungeonWeave.lua) count
-- one run so, its last boss or not, once nothing of its quests is left to do inside: a Horde group in Blackfathom
-- Deeps that stopped at Twilight Lord Kelris, every quest done, still had it "coming up" (the user, 2026-12-22).
-- A real run: a quarter of an hour inside, or 30 kills (not a zone in and out, or a short second go after a wipe).
function RG.RealRun(r)
  return r and ((r.dur or 0) >= 900 or (r.kills or 0) >= 30) or false
end
-- (the game's name for an instance, where the route's is another: runs logged before they kept the instance's map)
local INSTANCE_NAME = { ["Deadmines"] = "The Deadmines", ["Stormwind Stockade"] = "The Stockade", ["Sunken Temple"] = "The Temple of Atal'Hakkar" }
local function sameDungeon(runName, name)
  if not (runName and name) then return false end
  if runName == name or INSTANCE_NAME[runName] == name or WHOLE[name] == runName then return true end
  -- (a wing: "Scarlet Monastery" for "Scarlet Monastery Graveyard", "Blackrock Spire" for "Lower Blackrock Spire")
  return name:find(runName, 1, true) ~= nil
end
-- name: the route's name for a dungeon; minLevel: a run below it doesn't count (Scarlet Monastery's wings are one
-- instance: a Graveyard run at 30 isn't the Armory and Cathedral's at 36)
function RG.DungeonRanInside(name, minLevel)
  local db = RG.db
  if not (name and db) then return false end
  minLevel = minLevel or 0
  local d = RG.DUNGEON_DATA and RG.DUNGEON_DATA[name]
  local inside = db.dungeonInside
  if inside then
    local lvl = d and d.m and inside[tostring(d.m)]
    if lvl and lvl >= minLevel then return true end
    for k, lvl in pairs(inside) do
      if lvl >= minLevel and not tonumber(k) and sameDungeon(k, name) then return true end
    end
  end
  -- (the runs logged before the record above was kept)
  for _, r in ipairs(db.runs or {}) do
    if type(r) == "table" and (r.level or 0) >= minLevel and RG.RealRun(r)
      and ((r.map and d and r.map == d.m) or (not r.map and sameDungeon(r.name, name))) then return true end
  end
  return false
end

-- A dungeon's last boss falling in front of you counts at once (and where the game keeps no record of its own). The
-- last boss its page lists is often a rare or a side boss (Gelihast after Aku'mai in Blackfathom Deeps; the rare
-- flag is never set), and in most dungeons only the kill statistics counted a run (2026-12-22): the final bosses by
-- name, as the client's kill statistics ("Aku'mai kills (Blackfathom Deeps)") and DungeonEncounter table name them
-- (the data/wago branch, build 1.60.1). The page's last boss for a dungeon not here.
local FINAL = {
  ["Blackfathom Deeps"] = "Aku'mai", ["Wailing Caverns"] = "Mutanus the Devourer", ["Shadowfang Keep"] = "Archmage Arugal",
  ["The Stockade"] = "Bazil Thredd", ["Razorfen Kraul"] = "Charlga Razorflank", ["Gnomeregan"] = "Mekgineer Thermaplugg",
  ["Razorfen Downs"] = "Amnennar the Coldbringer", ["Scarlet Monastery Graveyard"] = "Bloodmage Thalnos",
  ["Scarlet Monastery Library"] = "Arcanist Doan", ["Scarlet Monastery Armory"] = "Herod",
  ["Scarlet Monastery Cathedral"] = "High Inquisitor Whitemane", ["Uldaman"] = "Archaedas",
  ["Zul'Farrak"] = "Chief Ukorz Sandscalp", ["Maraudon"] = "Princess Theradras", ["The Temple of Atal'Hakkar"] = "Shade of Eranikus",
  ["Blackrock Depths"] = "Emperor Dagran Thaurissan", ["Lower Blackrock Spire"] = "Overlord Wyrmthalak",
  ["Upper Blackrock Spire"] = "General Drakkisath", ["Dire Maul East"] = "Alzzin the Wildshaper",
  ["Dire Maul West"] = "Prince Tortheldrin", ["Dire Maul North"] = "King Gordok", ["Stratholme Living"] = "Balnazzar",
  ["Stratholme Undead"] = "Baron Rivendare", ["Scholomance"] = "Darkmaster Gandling",
}
local function lastBoss(d, name)
  if name and FINAL[name] then return FINAL[name] end
  local b = d and d.b
  for i = #(b or {}), 1, -1 do if b[i][4] ~= 1 then return b[i][1] end end
end
local function bossDown(encounter)
  if type(encounter) ~= "string" or not (IsInInstance and GetInstanceInfo and RG.db) then return end
  local inside, kind = IsInInstance()
  if not inside or kind ~= "party" then return end
  local _, _, _, _, _, _, _, iid = GetInstanceInfo()
  for name, d in pairs(RG.DUNGEON_DATA or {}) do
    if d.m == iid and lastBoss(d, name) == encounter then
      RG.db.dungeonRan = RG.db.dungeonRan or {}
      -- (the route's own name for it: the card's)
      for route, whole in pairs(WHOLE) do if whole == name then RG.db.dungeonRan[route] = true end end
      RG.db.dungeonRan[name] = true
      if RG.Touch then RG.Touch() end
    end
  end
end
do
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "ENCOUNTER_END", "BOSS_KILL" }) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function(_, event, _, encounter, _, _, success)
    if event == "ENCOUNTER_END" and success ~= 1 and success ~= true then return end
    if RG.CardsOnly and RG.CardsOnly() then return end
    pcall(bossDown, encounter)
  end)
end

local function flagged(id) return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id) or false end

--- Where a dungeon stands. plan: its RG.PrepPlan, best: DungeonPage.bestForYou's list, when the caller has them.
--- done / total: its quests for you, handed in / in all · left: still to do (the ones you skipped don't count)
--- inLog / toCollect: of those, in your log / to pick up before the run
--- ran, keysMissing (the keys it asks for that you don't have)
--- complete: run once, its keys and every quest done (upgrades left don't count) · checks: those three as { text, ok }
--- lines, for a tooltip
function RG.DungeonStanding(name, plan)
  plan = plan or (RG.PrepPlan and RG.PrepPlan(name)) or { total = 0, obtained = 0, can = 0, skipped = 0 }
  -- Run once: the game's record, a real run inside in this character's own run log (as the Ordered Guide counts it,
  -- the user, 2026-12-23: Excavation Site and Forever's other new dungeons have no kill statistic), or one of its quests
  -- done inside it handed in (below; a wing's quests are its own, so that one holds for wings too). Not a wing's: the
  -- wings of an instance share its map, so a run of one would tick them all. (The Ordered Guide's own rule, in
  -- DungeonWeave.lua, asks RG.DungeonRan and RG.DungeonRanInside apart: a run inside counts there only with nothing
  -- of its quests left to do inside.)
  local st = { ran = RG.DungeonRan(name) or (not WING[name] and RG.DungeonRanInside(name)) or false }
  -- its quests you've handed in (a breadcrumb to another of its quests isn't one of its own, as in the plan)
  local dq = RG.DUNGEON_QUESTS and RG.DUNGEON_QUESTS[name]
  local ids, seen = {}, {}
  for _, list in ipairs({ dq and dq.quests or {}, dq and dq.extra or {} }) do
    for _, q in ipairs(list) do
      local id = q.id or (RG.QUEST_IDS and q[1] and RG.QUEST_IDS[(q[1]:gsub("%s*%(.-%)$", ""))])
      if id and not seen[id] then seen[id] = true; ids[#ids + 1] = id end
    end
  end
  local done, doneInside = 0, false
  for _, id in ipairs(ids) do
    local d = RG.QDATA and RG.QDATA[id]
    if d and flagged(id) and (not RG.QuestForMe or RG.QuestForMe(d)) and not (d.bc and seen[d.bc]) then
      done = done + 1
      -- (one of its quests done inside it, handed in: you've been in it, before any run log; the user, 2026-12-23)
      local by = RG.DUNGEON_INSIDE and RG.DUNGEON_INSIDE[id]
      if not doneInside and not (by and by ~= name) and not (RG.DUNGEON_OUTSIDE and RG.DUNGEON_OUTSIDE[id])
        and RG.PrepNeedsInside and RG.PrepNeedsInside(id) then doneInside = true end
    end
  end
  st.ran = st.ran or doneInside
  st.done, st.total = done, done + (plan.total or 0)
  st.left = (plan.total or 0) - (plan.skipped or 0)
  st.inLog = plan.obtained or 0
  st.toCollect = math.max(0, (plan.can or 0) - (plan.obtained or 0))
  local keys, missing = RG.KeysFor and RG.KeysFor(name) or {}, {}
  for _, k in ipairs(keys) do
    local ks = RG.KeyState and RG.KeyState(k.id)
    if not (ks and ks.have) then missing[#missing + 1] = k.name end
  end
  st.keysMissing = #missing
  -- (upgrades left there don't hold it open: they were often wrong, the user's call 2026-12-16; they still show on its
  -- card while it's open, and in its tooltip)
  st.complete = st.ran and #missing == 0 and st.left == 0
  st.checks = { { text = st.ran and "Run at least once" or "Not run yet", ok = st.ran } }
  if #keys > 0 then
    st.checks[#st.checks + 1] = { text = #missing == 0 and (#keys == 1 and (keys[1].name .. ": you have it") or "You have its keys")
      or (table.concat(missing, ", ") .. ": still to get"), ok = #missing == 0 }
  end
  if st.total > 0 then
    st.checks[#st.checks + 1] = { text = st.done .. "/" .. st.total .. " quests completed" .. ((plan.skipped or 0) > 0 and ("  (" .. plan.skipped .. " skipped)") or ""), ok = st.left == 0 }
  end
  return st
end
