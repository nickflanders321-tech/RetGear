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
