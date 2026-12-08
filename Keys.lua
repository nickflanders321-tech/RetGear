local _, RG = ...
-- Dungeon keys (Journey > Dungeons, its panel): which dungeons need one, whether you have it, and the way to it: its
-- quests in order, or who drops it. (The Onyxia attunement, Attunement.lua, has a page of its own: Journey > Raid Prep.)
--
-- The items, their quests and drops come from the classic data and were checked against it; the quests' levels, givers
-- and places are read from the game's own quest data (RG.QDATA), so they match this client.

local function done(id) return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id) or false end
local function alliance() return (RG.PLAYER_FACTION or (UnitFactionGroup and UnitFactionGroup("player"))) == "Alliance" end

-- a stage: { title, where, quests = { { id, advice } }, tips }, as the attunement's
local SEAL = {
  { title = "Lower Blackrock Spire: Vaelan", where = "Lower Blackrock Spire",
    quests = { { 4742, "Vaelan, inside the Lower Spire, wants the three gemstones (Highlord Omokk, War Master Voone and Overlord Wyrmthalak) and the Unadorned Seal of Ascension, which the Spire's orcs drop." } },
    tips = { "The Unadorned Seal is a rare drop: keep looking on every run.", "All three bosses fit one full run of the Lower Spire." } },
  { title = "Dustwallow Marsh: Emberstrife", where = "Wyrmbog, Dustwallow Marsh",
    quests = { { 4743, "Beat Emberstrife down in the Wyrmbog, use the Orb of Draconic Energy on it while it's weak, and have it forge the Seal. Take the Forged Seal back to Vaelan in the Lower Spire." } },
    tips = { "Emberstrife is an elite dragon: bring a group.", "Hand it in on your next Lower Spire run." } },
}
local SCHOLO_HORDE = {
  { title = "The Bulwark: the war on Andorhal", where = "The Bulwark, between Tirisfal Glades and the Western Plaguelands",
    quests = { { 5096, "Destroy the Scarlet command tent between Felstone Field and Dalson's Tears and plant the Scourge banner there." },
               { 5098, "Mark each of Andorhal's four towers from its doorway with the Beacon Torch." },
               { 838, "A short walk: speak with Apothecary Dithers at the Bulwark." } },
    tips = { "Both field quests are in the Western Plaguelands: take the zone's other quests alongside." } },
  { title = "The Skeleton Key", where = "Western Plaguelands, Gadgetzan, Un'Goro Crater",
    quests = { { 964, "Bring 15 Skeletal Fragments, which the Plaguelands' skeletons drop." },
               { 5514, "Take the fragments and 15 gold to Krinkle Goodsteel in Gadgetzan." },
               { 5802, "Take the mold and 2 Thorium Bars to the lava lake at the top of Fire Plume Ridge in Un'Goro Crater, then back to Apothecary Dithers." },
               { 5804, "Destroy Araj the Summoner in Andorhal and bring back Araj's Scarab." },
               { 5511, "Hand in at the Bulwark for the Skeleton Key." } },
    tips = { "Bring 15 gold and 2 Thorium Bars: buy the bars before you fly to Un'Goro.", "Araj is elite: bring a friend or two." } },
}
local SCHOLO_ALLIANCE = {
  { title = "Chillwind Camp: the war on Andorhal", where = "Chillwind Camp, Western Plaguelands",
    quests = { { 5092, "Kill 10 Skeletal Flayers and 10 Slavering Ghouls in Sorrow Hill." },
               { 5097, "Mark each of Andorhal's four towers from its doorway with the Beacon Torch." },
               { 5533, "A short walk: speak with Alchemist Arbington at Chillwind Camp." } },
    tips = { "Both field quests are in the Western Plaguelands: take the zone's other quests alongside." } },
  { title = "The Skeleton Key", where = "Western Plaguelands, Gadgetzan, Un'Goro Crater",
    quests = { { 5537, "Bring 15 Skeletal Fragments, which the Plaguelands' skeletons drop." },
               { 5538, "Take the fragments and 15 gold to Krinkle Goodsteel in Gadgetzan." },
               { 5801, "Take the mold and 2 Thorium Bars to the lava lake at the top of Fire Plume Ridge in Un'Goro Crater, then back to Alchemist Arbington." },
               { 5803, "Destroy Araj the Summoner in Andorhal and bring back Araj's Scarab." },
               { 5505, "Hand in at Chillwind Camp for the Skeleton Key." } },
    tips = { "Bring 15 gold and 2 Thorium Bars: buy the bars before you fly to Un'Goro.", "Araj is elite: bring a friend or two." } },
}
local SHADOWFORGE = {
  { title = "Blackrock Mountain: Franclorn Forgewright", where = "Blackrock Mountain, then Blackrock Depths",
    quests = { { 3801, "Franclorn Forgewright is a spirit: you only see and speak to it while you're dead, as a ghost in Blackrock Mountain." },
               { 3802, "Kill Fineous Darkvire in Blackrock Depths, take the hammer Ironfel, and place it on Franclorn's statue at the Shrine of Thaurissan." } },
    tips = { "Die near the entrance, take both quests as a ghost, then run back to your body." } },
}

-- need: "enter" = nobody gets in without one in the group · "shortcut" = another way in or through
RG.KEYS = {
  { id = "scarlet", short = "Scarlet Armory and Cathedral", item = 7146, name = "The Scarlet Key", need = "enter", to = 45, opens = "Scarlet Monastery's Armory and Cathedral",
    dungeons = { "Scarlet Monastery Armory", "Scarlet Monastery Cathedral" },
    drop = { dungeon = "Scarlet Monastery Library", from = "Doan's Strongbox", text = "It's in Doan's Strongbox, behind Arcanist Doan at the end of the Library." } },
  { id = "shadowforge", short = "doors in Blackrock Depths", item = 11000, name = "Shadowforge Key", need = "shortcut", to = 60, opens = "doors inside Blackrock Depths",
    dungeons = { "Blackrock Depths" }, quest = 3802, stages = function() return SHADOWFORGE end },
  { id = "crescent", short = "Dire Maul North and West", item = 18249, name = "Crescent Key", need = "enter", to = 60, opens = "Dire Maul's North and West wings",
    dungeons = { "Dire Maul North", "Dire Maul West" },
    drop = { dungeon = "Dire Maul East", boss = "Pusillin", from = "Pusillin", text = "Pusillin in Dire Maul East carries it: chase the imp until it stands and fights." } },
  { id = "scholo", short = "Scholomance", item = 13704, name = "Skeleton Key", need = "enter", to = 60, opens = "Scholomance",
    dungeons = { "Scholomance" }, quest = function() return alliance() and 5505 or 5511 end,
    stages = function() return alliance() and SCHOLO_ALLIANCE or SCHOLO_HORDE end },
  { id = "city", short = "Stratholme's side gate", item = 12382, name = "Key to the City", need = "shortcut", to = 60, opens = "Stratholme's side gate",
    dungeons = { "Stratholme Undead", "Stratholme Living" },
    drop = { dungeon = "Stratholme Undead", boss = "Magistrate Barthilas", from = "Magistrate Barthilas", text = "Magistrate Barthilas in Stratholme drops it." } },
  { id = "seal", short = "Upper Blackrock Spire", item = 12344, name = "Seal of Ascension", need = "enter", to = 60, opens = "Upper Blackrock Spire",
    dungeons = { "Upper Blackrock Spire" }, quest = 4743, stages = function() return SEAL end },
}
RG.KEY_SOURCES = "the classic quest and drop data and the game's own quest data"

function RG.Key(id)
  for _, k in ipairs(RG.KEYS) do if k.id == id then return k end end
end
-- the keys a dungeon asks for
function RG.KeysFor(dungeon)
  local out = {}
  for _, k in ipairs(RG.KEYS) do
    for _, d in ipairs(k.dungeons) do if d == dungeon then out[#out + 1] = k end end
  end
  return out
end

-- (Forever's keyring isn't classic's bag -2: ask the client which bag it is)
local function keyringBag() return Enum and Enum.BagIndex and Enum.BagIndex.Keyring or KEYRING_CONTAINER or -2 end
local function carried(item)
  if GetItemCount then
    local ok, n = pcall(GetItemCount, item, true)   -- (true: the bank too)
    if ok and n and n > 0 then return true end
  end
  -- (keys sit on the keyring, which isn't counted everywhere)
  local C = C_Container
  if C and C.GetContainerNumSlots and C.GetContainerItemID then
    local bag = keyringBag()
    local ok, slots = pcall(C.GetContainerNumSlots, bag)
    for s = 1, (ok and tonumber(slots)) or 0 do
      local k, id = pcall(C.GetContainerItemID, bag, s)
      if k and id == item then return true end
    end
  end
  return false
end

-- a key's quests as a plan (the shape of RG.AttunementPlan), or nil for one that drops
function RG.KeyPlan(id)
  local key = RG.Key(id)
  if not (key and key.stages) then return nil end
  return RG.ChainPlan(key.stages(), type(key.quest) == "function" and key.quest() or key.quest, RG.KEY_SOURCES)
end

-- { have, total, doneN, next (the next quest of its chain), words, short }
function RG.KeyState(id)
  local key = RG.Key(id)
  if not key then return nil end
  local st = { key = key, have = carried(key.item) }
  local plan = RG.KeyPlan(id)
  if plan then
    -- (the last quest handed in: it's yours, wherever you keep it)
    if plan.complete then st.have = true end
    st.total, st.doneN, st.next = plan.total, plan.doneN, plan.next
  end
  if st.have then st.words, st.short = "You have it", "Have it"
  elseif plan then
    st.words = (plan.doneN == 0 and not (plan.next and plan.next.state == "have")) and ("Not started: " .. plan.total .. (plan.total == 1 and " quest" or " quests"))
      or (plan.doneN .. " of " .. plan.total .. " quests done")
    st.short = plan.doneN .. " / " .. plan.total
  else st.words, st.short = "Drops from " .. key.drop.from, "Drops" end
  return st
end

-- the key to show first: the next one your level can use that you don't have (nil: none left)
function RG.NextKey()
  local lvl = UnitLevel("player") or 1
  for _, k in ipairs(RG.KEYS) do
    if k.need == "enter" and lvl <= k.to and not RG.KeyState(k.id).have then return k.id end
  end
end
