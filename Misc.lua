local _, RG = ...
-- Journey > Misc: quest lines worth knowing about for what they give, each with its quests in order: the Sleeping Bag
-- and the four quest lines that give a 14- or 16-slot bag (the user's ask, 2026-12-06). The page shows a bar of each
-- line's quests and the one you're on; the panel reads any of them.
-- The Sleeping Bag's line is off the route (offRoute): the Ordered Guide and Zone Quests leave its quests out
-- (RG.QuestHiddenFromRoute, Smart.lua), as they do a dungeon's, since it crosses half the world for something that
-- isn't XP. The bags' quests stay in the guides, which already had most of them (the user's call, 2026-12-06).
--
-- The quests and where they start and end come from the game's own quest data (RG.QDATA, from QuestieDB's WoW Forever
-- data, which calls this one the sleeping-bag chain). What the bag does is from play (the user, 2026-12-03). The bags
-- each quest gives are Polestar's forever-db rewards (quest_reward), checked against the game's item names; the Red
-- Bag, which that data doesn't list, from Method's and kami-labs' WoW Forever guides (both: 16 slots, Red Bag Blues).

local function alliance() return (RG.PLAYER_FACTION or (UnitFactionGroup and UnitFactionGroup("player"))) == "Alliance" end

-- The two notes: each side reads the one on its own continent and is sent to the other's.
local BARRENS = { 1413, 46.4, 73.9, "Burned-Out Remains" }
local WESTFALL = { 1436, 37.4, 50.7, "Burned-Out Remains" }

-- a stage: { title, where, quests = { { id, advice, from = place, to = place } }, tips }, as the keys' and the
-- attunement's (Attunement.lua RG.ChainPlan)
local function sleepingBag()
  local ally = alliance()
  local here, there = ally and WESTFALL or BARRENS, ally and BARRENS or WESTFALL
  local hereZ, thereZ = ally and "Westfall" or "the Barrens", ally and "the Barrens" or "Westfall"
  return {
    { title = "The note in the remains", where = (ally and "Westfall" or "The Barrens") .. ", then " .. thereZ, from = 14,
      quests = { { ally and 79008 or 79007, "Click the Burned-Out Remains in " .. hereZ .. " for the note. It ends at the Burned-Out Remains in " .. thereZ .. ", across the sea.",
                   from = here, to = there } },
      tips = { "It's a long way for a level 14: the quests are level 22 to 32, and the other side's remains are in " .. thereZ .. ".",
               "Nothing to fight for it: each quest of the line ends at the next thing to click." } },
    { title = "Stonetalon Mountains", where = "Stonetalon Mountains", from = 14,
      -- (Stepping Stones can be taken where the note ends: QuestieDB's WoW Forever data lists both sides' remains
      -- and the planks beside them among its starts; ours keeps one, the Nailed Plank in the Barrens)
      quests = { { 79192, "Take Stepping Stones where the note ended, in " .. thereZ .. ". It ends at the Pocket Litter in the Stonetalon Mountains.",
                   from = { there[1], there[2], there[3], "Where the note ended" } },
                 { 79980, "From the Pocket Litter to the Mound of Dirt, a short walk away." } },
      tips = { "Both ends of Scramble are in Stonetalon: one visit does the two." } },
    { title = "Loch Modan and the Arathi Highlands", where = "Loch Modan, then the Arathi Highlands", from = 14,
      quests = { { 79974, "From the Mound of Dirt in Stonetalon to the Carved Figurine in Loch Modan." },
                 { 79975, "From the Carved Figurine to the Messenger Bag in the Arathi Highlands." },
                 { 79976, "From the Messenger Bag to the Hastily Rolled-Up Satchel beside it: the sleeping bag is yours." } },
      tips = { "The last two quests end at the same spot in the Arathi Highlands." } },
  }
end

-- Explorer's Knapsack (item 11324): Cortello's Riddle, three quests from a scroll on the Bloodsail ships off
-- Stranglethorn to a treasure in the Hinterlands (624, 625, 626)
local function knapsack()
  local ally = alliance()
  return {
    { title = "The riddle on the pirate ships", where = "Stranglethorn Vale, then the Swamp of Sorrows", from = 35,
      quests = { { 624, "Find the scroll called Cortello's Riddle below deck on the Bloodsail ships, off the coast south of Booty Bay. It ends at A Soggy Scroll, under the bridge in the west of the Swamp of Sorrows." } },
      tips = { "The scroll is something to click, not a drop, and it can be in several places on each ship." } },
    { title = "The Soggy Scroll", where = "The Swamp of Sorrows, then Dustwallow Marsh", from = 35,
      quests = { { 625, "From A Soggy Scroll to the Musty Scroll in Bloodfen Burrow, the raptor cave in the west of Dustwallow Marsh." } },
      tips = { ally and "Take the boat from Menethil Harbor to Theramore." or "Fly to Brackenwall Village.",
               "Bloodfen Burrow is full of raptors: bring a friend at a low level." } },
    { title = "Cortello's Treasure", where = "Dustwallow Marsh, then the Hinterlands", from = 35,
      quests = { { 626, "From the Musty Scroll to Cortello's Treasure, under the water at the foot of the big waterfall on the Hinterlands' east coast: the knapsack is yours." } },
      tips = { ally and "Fly to Aerie Peak and cross the Hinterlands to the east coast." or "Fly to Revantusk Village and follow the coast north." } },
  }
end

-- Thawpelt Sack (item 9587): The Platinum Discs, from the Discs of Norgannon at the end of Uldaman to a city (2278, then
-- 2279 and 2439 for the Alliance, 2280 and 2440 for the Horde)
local function thawpelt()
  local ally = alliance()
  return {
    { title = "Uldaman: the Discs of Norgannon", where = "Uldaman, at the very end", from = 40,
      quests = { { 2278, "In the room behind Archaedas, Uldaman's last boss: talk with the stone watcher, then use the Discs of Norgannon." },
                 { ally and 2279 or 2280, "The discs give you a small copy of themselves: take it to " .. (ally and "High Explorer Magellas of the Explorers' League, in Ironforge." or "Sage Truthseeker, in Thunder Bluff.") } },
      tips = { "Uldaman is a dungeon in the Badlands: bring a group for Archaedas." } },
    { title = ally and "Ironforge" or "Thunder Bluff", where = ally and "Ironforge" or "Thunder Bluff", from = 40,
      quests = { { ally and 2439 or 2440, ally and "Magellas gives you a reward voucher: take it to Dinita Stonemantle, in the Vault of Ironforge, for the sack."
                                               or "Sage Truthseeker gives you a reward voucher: take it to Bena Winterhoof, in Thunder Bluff too, for the sack." } },
      tips = { "Both hand-ins are in the same city: one visit does them." } },
  }
end

-- Demon Hide Sack (item 10959): the Fallen Hero of the Horde's chain, ending with You Are Rakh'likh, Demon (3628). Each
-- side starts its own way (2783 for the Alliance; 2784, 2621, 2622, 2623 for the Horde) into A Tale of Sorrow (2801).
-- Razelikh and the three who hold his amulet are elite (Polestar's forever-db: rank 1).
local function demonHide()
  local ally = alliance()
  local first = ally and
    { title = "Nethergarde Keep", where = "The Blasted Lands, then the Swamp of Sorrows", from = 50,
      quests = { { 2783, "Ambassador Ardalan at Nethergarde Keep sends you to the Fallen Hero of the Horde, where the Swamp of Sorrows meets the Blasted Lands." } } }
    or
    { title = "The Fallen Hero and Stonard", where = "The Swamp of Sorrows", from = 45,
      quests = { { 2784, "Listen to the Fallen Hero of the Horde tell his story, where the swamp meets the Blasted Lands." },
                 { 2621, "He sends you to Dispatch Commander Ruag in Stonard." },
                 { 2622, "Ruag sends you to Bengor, in Stonard too." },
                 { 2623, "Kill the Swamp Talker in the south-east of the swamp for the Warchief's Orders, and take them to the Fallen Hero." } },
      tips = { "Ruag and Bengor are both in Stonard: one visit does the two." } }
  return {
    first,
    { title = "The Fallen Hero's tale", where = "The Swamp of Sorrows and the Blasted Lands", from = 45,
      quests = { { 2801, "Listen to the Fallen Hero of the Horde tell his story." },
                 { 2681, "At the stones in the Blasted Lands, free nine Servants of Razelikh and three each of Sevine, Allistarj and Grol. Stay close to a stone while it works." },
                 { 2702, "Talk with Corporal Thund Splithoof, a few steps from the Fallen Hero." },
                 { 2701, "Open the Spectral Lockbox beside him for your reward." },
                 { 2721, "Find out what became of Lieutenant Kirith, in the Blasted Lands: it ends at the Spirit of Kirith." },
                 { 2743, "Take what you found back to the Fallen Hero." },
                 { 2744, "He sends you to Loramus Thalipedes in Azshara." } } },
    { title = "Loramus, in Azshara", where = "Azshara", from = 45,
      quests = { { 3141, "Listen to Loramus Thalipedes tell his story." },
                 { 3508, "Wait while Loramus casts his spell." },
                 { 3509, "Find Lord Arkkoroc at the Temple of Arkkoran, by the water in the east of Azshara." },
                 { 3510, "Kill Hetaera and bring Lord Arkkoroc its three heads." },
                 { 3511, "Take the temper back to Loramus." },
                 { 3602, "Gather twenty Crystallized Azsharite in the south of Azshara: the felhound helps you sniff out the hidden ones." },
                 { 3621, "Take the shipment to Galvan the Ancient in Stranglethorn Vale." } } },
    { title = "Galvan, in Stranglethorn", where = "Stranglethorn Vale, then the Swamp of Sorrows", from = 45,
      quests = { { 3625, "Wait while Galvan forges the weapons." },
                 { 3626, "Take them back to the Fallen Hero of the Horde." } } },
    { title = "Razelikh", where = "The Blasted Lands", from = 45,
      quests = { { 3627, "Kill Grol the Destroyer, Lady Sevine and Archmage Allistarj for their amulets. Use the Enchanted Azsharite Fel Weaponry on them: they can't be killed without it." },
                 { 3628, "Kill Razelikh the Defiler and take the Severed Horn of the Defiler to the Fallen Hero: the sack is yours." } },
      tips = { "Grol, Sevine, Allistarj and Razelikh are elite: bring a group." } },
  }
end

-- Red Bag (item 226697): WoW Forever's own chain from a mech on Tanaris' south coast (84135, 84137, 84138, 84146).
-- It goes on after the bag (Poacher's Den, 84211, to a toy); the line ends at the bag.
local function redBag()
  return {
    { title = "The Half-Buried Mech", where = "Tanaris, the south coast", from = 55,
      quests = { { 84135, "Click the Half-Buried Mech on Tanaris' south coast, then its Access Hatch: you get a Guided Buoyancy Accelerant." },
                 { 84137, "Drink the Accelerant and swim south to Sebastian Jurgens, on the small island off the coast." } },
      tips = { "Swim straight for the island: the fatigue bar comes up on the way, and other swim-speed effects don't add to the Accelerant's." } },
    { title = "Everlook", where = "Winterspring", from = 55,
      quests = { { 84138, "Sebastian Jurgens sends you to Nami in Everlook." } } },
    { title = "The poachers' camp", where = "The Burning Steppes", from = 55,
      quests = { { 84146, "Nami sends you to the poachers' camp in the north of the Burning Steppes, up the trail from the road: the Red Bag on its table is yours." } } },
  }
end

-- short: the same in two words, for the tracker's "Going for" menu (Library.lua)
-- item: what the line gives (its icon ends the line's bar on the page); quest: its last quest, a number or a function
-- (the Thawpelt Sack's is each side's own); offRoute: the guides leave its quests out
RG.MISC = {
  { id = "sleepingbag", name = "Sleeping Bag", short = "3% XP", icon = "Interface\\Icons\\Spell_Nature_Sleep", what = "3% more XP for 2 hours",
    gives = { "Sleep in it for 3 minutes and you earn 3% more XP for 2 hours, from kills and from quests you hand in.",
              "Sleep in it again before the 2 hours run out, and 1 minute starts them over." },
    item = 211527, quest = 79976, stages = sleepingBag, offRoute = true },
  { id = "knapsack", name = "Explorer's Knapsack", short = "14 slots", what = "14-slot bag from Cortello's Riddle",
    gives = { "A 14-slot bag.", "Cortello's Riddle: three scrolls, from the pirate ships off Stranglethorn Vale to a treasure in the Hinterlands." },
    item = 11324, quest = 626, stages = knapsack },
  { id = "thawpelt", name = "Thawpelt Sack", short = "14 slots", what = "14-slot bag from The Platinum Discs",
    gives = { "A 14-slot bag, and your pick of five Superior Healing Potions or five Greater Mana Potions.", "The Platinum Discs start at the very end of Uldaman." },
    item = 9587, quest = function() return alliance() and 2439 or 2440 end, stages = thawpelt },
  { id = "demonhide", name = "Demon Hide Sack", short = "16 slots", what = "16-slot bag from the Fallen Hero of the Horde",
    gives = { "A 16-slot bag, with the Necklace of Sanctuary and a Demon's Blood.", "The last quest of a long chain through the Swamp of Sorrows, the Blasted Lands, Azshara and Stranglethorn Vale, ending with Razelikh the Defiler: bring a group for the end." },
    item = 10959, quest = 3628, stages = demonHide },
  { id = "redbag", name = "Red Bag", short = "16 slots", what = "16-slot bag from WoW Forever's Tanaris chain",
    gives = { "A 16-slot bag. You can carry only one, and it lowers your stealth a little while you wear it.", "From a mech on Tanaris' south coast, by way of Everlook, to the Burning Steppes." },
    item = 226697, quest = 84146, stages = redBag },
}
RG.MISC_SOURCES = "the game's own quest data, WoW Forever guides, and play"

function RG.MiscLine(id)
  for _, m in ipairs(RG.MISC) do if m.id == id then return m end end
end
-- a line's last quest (this character's side's)
function RG.MiscFinal(m)
  if type(m.quest) == "function" then return m.quest() end
  return m.quest
end

-- The Sleeping Bag's reminder, a row at the top of the tracker (Tracker.lua): while you're under 60 with the bag in your
-- bags, when its Well-Rested has 10 minutes or less to go (a minute asleep starts the 2 hours over), and once it has
-- run out (3 minutes asleep for all of it). Not inside an instance. The bag is the Cozy Sleeping Bag (item 211527) and
-- its buff Well-Rested (spell 429959, "Experience gains increased by 1%", up to 3 times): the game client's own item
-- and spell tables (ItemSparse, SpellName and SpellEffect, from the data/wago branch).
table.insert(RG.OPTIONS, { key = "sleepingBag", label = "Remind me when the Sleeping Bag's Well-Rested runs out", default = true })
local BAG, BUFF, SOON = 211527, 429959, 600
local function wellRested()
  return RG.FindAura("player", "HELPFUL", function(a) return (a.spellId == BUFF or a.name == "Well-Rested") and a end)
end
-- { text, tip } for the tracker, or nil
function RG.SleepingBagLine()
  if not (RG.Opt and RG.Opt("sleepingBag")) or (RG.IsAlt and RG.IsAlt()) then return nil end
  if (UnitLevel and UnitLevel("player") or 60) >= ((GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60) then return nil end
  if IsInInstance and select(1, IsInInstance()) then return nil end
  if not (RG.ItemCount and RG.ItemCount(BAG) > 0) then return nil end
  local a, unreadable = wellRested()
  if unreadable then return nil end   -- (auras can't be read right now: no guessing)
  local icon = "|TInterface\\Icons\\Spell_Nature_Sleep:14:14:0:0|t "
  local tip = "|cffffffffCozy Sleeping Bag|r\nUnroll it and sleep in it: each minute asleep is 1% more XP (up to 3%) for 2 hours, from kills and from quests you hand in. A minute asleep before the 2 hours run out starts them over.\n\n" ..
    RG.COLORS.GOLD .. "Click:|r Journey > Misc, the Sleeping Bag"
  if a then
    local exp = tonumber(a.expirationTime)
    local left = exp and exp > 0 and GetTime and (exp - GetTime()) or nil
    if not left or left > SOON or left <= 0 then return nil end
    local m = math.max(1, math.ceil(left / 60))
    return { text = icon .. RG.COLORS.GOLD .. "Well-Rested ends in " .. m .. " min|r" .. RG.COLORS.GREY .. ": a minute in your sleeping bag starts it over|r", tip = tip, left = left }
  end
  return { text = icon .. "|cffff9f43Well-Rested has run out|r" .. RG.COLORS.GREY .. ": 3 minutes in your sleeping bag for 3% more XP|r", tip = tip }
end
function RG.OpenSleepingBag() if RG.ShowTab then RG.ShowTab("misc") end end

-- Quests a chicken starts once you /chicken at it, again and again (the user's report, 2026-12-02): CLUCK! from a
-- Chicken (NPC 620; quest 3861, confirmed by the user in Riverglades) and CLUCK! CLUCK! from Mount Hyjal's Wild
-- Chicken (NPC 265796; 96601). The guides leave them out until they're in your log (they don't know a chicken is near);
-- targeting one says so in chat, once a session, while its quest is neither done nor in your log.
local CHICKENS = { [620] = 3861, [265796] = 96601 }
do
  local told = {}
  local f = CreateFrame("Frame")
  pcall(f.RegisterEvent, f, "PLAYER_TARGET_CHANGED")
  f:SetScript("OnEvent", function()
    if (RG.CardsOnly and RG.CardsOnly()) or not (UnitGUID and RG.QDATA) then return end
    local guid = UnitGUID("target")
    if type(guid) ~= "string" or (RG.IsSecret and RG.IsSecret(guid)) then return end
    local kind, _, _, _, _, id = strsplit("-", guid)
    local q = kind == "Creature" and CHICKENS[tonumber(id)]
    if not q or told[q] then return end
    local d = RG.QDATA[q]
    if (RG.QuestDone and RG.QuestDone(q)) or (C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(q)) then return end
    if d and (d.r or 1) > (UnitLevel("player") or 1) then return end
    told[q] = true
    RG.Print(RG.COLORS.GOLD .. tostring(d and d.n or "CLUCK!") .. "|r: /chicken at this chicken again and again until it offers you the quest.")
  end)
end
-- (the minutes count down on the tracker: it's asked to draw again when the line's text would change)
do
  local last
  local function check()
    if RG.CardsOnly and RG.CardsOnly() then return end
    local ok, l = pcall(RG.SleepingBagLine)
    local text = ok and l and l.text or nil
    if text ~= last then last = text; if RG.QueueTracker then RG.QueueTracker() end end
  end
  if RG.PerfWrap then check = RG.PerfWrap("sleeping bag", check) end
  local boot = CreateFrame("Frame")
  boot:RegisterEvent("PLAYER_LOGIN")
  boot:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(20, check) end
  end)
end
-- a line's quests as a plan (the shape of RG.AttunementPlan), with whether you've finished it
function RG.MiscPlan(id)
  local m = RG.MiscLine(id)
  if not (m and RG.ChainPlan) then return nil end
  local plan = RG.ChainPlan(m.stages(), RG.MiscFinal(m), RG.MISC_SOURCES)
  plan.line = m
  return plan
end
-- Is this quest one of a Misc line's (either side's version, for the Sleeping Bag's note)? The line then. (Whether the
-- guides leave it out is the line's offRoute.)
local lineOf
function RG.MiscQuest(id)
  if not lineOf then
    lineOf = {}
    for _, m in ipairs(RG.MISC) do
      for _, st in ipairs(m.stages()) do for _, q in ipairs(st.quests) do lineOf[q[1]] = m end end
    end
    -- (the other side's note, which this character's stages don't list)
    lineOf[79007], lineOf[79008] = RG.MiscLine("sleepingbag"), RG.MiscLine("sleepingbag")
  end
  return id and lineOf[id] or nil
end
