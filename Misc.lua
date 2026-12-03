local _, RG = ...
-- Journey > Misc: quest lines that aren't part of the route but are worth knowing about, each with what it gives and
-- its quests in order. The Ordered Guide and Zone Quests leave their quests out (RG.QuestHiddenFromRoute, Smart.lua),
-- as they do a dungeon's: a line here crosses half the world for something that isn't XP. One so far: the Sleeping Bag.
--
-- The quests and where they start and end come from the game's own quest data (RG.QDATA, from QuestieDB's WoW Forever
-- data, which calls this one the sleeping-bag chain). What the bag does is from play (the user, 2026-12-03).

local function done(id) return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id) or false end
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

RG.MISC = {
  { id = "sleepingbag", name = "Sleeping Bag", icon = "Interface\\Icons\\Spell_Nature_Sleep", what = "3% more XP for 2 hours",
    gives = { "Sleep in it for 3 minutes and you earn 3% more XP for 2 hours, from kills and from quests you hand in.",
              "Sleep in it again before the 2 hours run out, and 1 minute starts them over." },
    quest = 79976, stages = sleepingBag },
}
RG.MISC_SOURCES = "the game's own quest data, and play"

function RG.MiscLine(id)
  for _, m in ipairs(RG.MISC) do if m.id == id then return m end end
end
-- a line's quests as a plan (the shape of RG.AttunementPlan), with whether you've finished it
function RG.MiscPlan(id)
  local m = RG.MiscLine(id)
  if not (m and RG.ChainPlan) then return nil end
  local plan = RG.ChainPlan(m.stages(), m.quest, RG.MISC_SOURCES)
  plan.line = m
  return plan
end
-- Is this quest one of a Misc line's (either side's version)? The line then.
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
