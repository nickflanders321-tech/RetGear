local _, RG = ...
-- Onyxia's Lair attunement (Journey > Raid Prep): the whole Drakefire Amulet chain for your faction, in the order
-- that costs the fewest trips, with where each quest starts and ends and what to do for it.
--
-- The quests, their levels and where they start and end come from the game's own quest data (RG.QDATA), the same data the
-- guide and the planner use, so they match this client. What is written here is the grouping into trips and the advice on
-- what to do on the same visit. That advice comes from these guides, checked against the quest data:
--   Icy Veins' Onyxia attunement guides, Wowpedia's quest chain pages and WoW Forever guides.
-- Each quest is ticked from the game's own record of what you've finished, so the plan picks up wherever you are.
-- A quest in your log is guided objective by objective (GearChain.lua's RG.QuestNow): its next objective's spot, a
-- dungeon's entrance for one inside it, then whoever takes it in (the user's report of 2026-12-04: For The Horde! in the
-- log sent the arrow back to Thrall, not to Upper Blackrock Spire, and the card didn't say what was left to do).

local function done(id)
  if RG.QuestDone then return RG.QuestDone(id) end
  return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id) or false
end
local function onQuest(id) return C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id) or false end
local function Q() return RG.QDATA or {} end

-- one stage is a trip: the quests you do while you are in that place, and what to do on the same visit
-- ids are the game's quest ids (checked against RG.QDATA); text is the advice for that quest
local ALLIANCE = {
  { title = "Burning Steppes: Dragonkin Menace", where = "Morgan's Vigil, Burning Steppes", from = 48,
    quests = { { 4182, "Helendis Riverhorn at Morgan's Vigil wants Black Broodlings, Black Dragonspawn, Black Wyrmkin and a Black Drake killed around the Steppes." } },
    tips = { "Level 48 is enough to start. Do the kills while you level in the Steppes, and take the Vigil's other quests alongside." } },
  { title = "Lakeshire, Stormwind, back to the Vigil: The True Masters", where = "Lakeshire (Redridge), Stormwind Keep, Morgan's Vigil", from = 48,
    quests = { { 4183, "Take Helendis's letter to Magistrate Solomon in Lakeshire." },
               { 4184, "Solomon sends you on to Highlord Bolvar Fordragon in Stormwind Keep." },
               { 4185, "Bolvar has you talk to Lady Katrana Prestor in the Keep, then return to him." },
               { 4186, "Bolvar sends you back to Magistrate Solomon in Lakeshire." },
               { 4223, "Solomon sends you to Marshal Maxwell at Morgan's Vigil." },
               { 4224, "Maxwell sends you to talk to Ragged John, in the north of the Steppes." } },
    tips = { "Solomon and Bolvar are each visited twice: fly Morgan's Vigil, Lakeshire, Stormwind, Lakeshire, Vigil in one loop.",
             "Do it on a Stormwind trip you were making anyway." } },
  { title = "Blackrock Depths: Marshal Windsor", where = "Blackrock Depths", from = 48,
    quests = { { 4241, "Marshal Maxwell sends you into Blackrock Depths after Marshal Windsor." },
               { 4242, "Windsor has given up hope: take Abandoned Hope back to Marshal Maxwell at Morgan's Vigil." } },
    tips = { "Take the Depths' other quests on the same run.",
             "A Crumpled Up Note only drops after Abandoned Hope, so you cannot fold the next stage into this run." } },
  { title = "Blackrock Depths again: the Note, the Shred and Jail Break!", where = "Blackrock Depths", from = 50,
    quests = { { 4264, "A Crumpled Up Note drops from enemies in the Depths." },
               { 4282, "Kill General Angerforge and Golem Lord Argelmach and loot Marshal Windsor's lost information from each." },
               { 4322, "Escort Windsor out. Hand it in to Marshal Maxwell at Morgan's Vigil." } },
    tips = { "All three quests fit one run: pick up the Note first, then clear the Shred of Hope bosses, then do Jail Break! on the way out.",
             "Hand in Jail Break! at Maxwell, who also gives the Stormwind quest that follows." } },
  { title = "Stormwind: Rendezvous and The Great Masquerade", where = "Stormwind City", from = 50,
    quests = { { 6402, "Maxwell sends you to meet Squire Rowe in Stormwind." },
               { 6403, "The Great Masquerade: see Windsor into the Keep, then report to Highlord Bolvar Fordragon." } },
    tips = { "It is a group event with a fight: bring a few friends. Bolvar gives The Dragon's Eye as the quest that follows." } },
  { title = "Winterspring: The Dragon's Eye", where = "Haleh, Winterspring", from = 50,
    quests = { { 6501, "Take The Dragon's Eye to Haleh in Winterspring." } },
    tips = { "Haleh gives the Drakefire Amulet quest on the spot: pick it up before you leave." } },
  { title = "Upper Blackrock Spire: General Drakkisath", where = "Upper Blackrock Spire", from = 55,
    quests = { { 6502, "Kill General Drakkisath, loot the Blood of the Black Dragon Champion, and take it to Haleh in Winterspring for the Drakefire Amulet." } },
    tips = { "The Upper Spire needs the Seal of Ascension: its quest takes gemstones that drop in the Lower Spire.",
             "The amulet is what gets you into Onyxia's Lair." } },
}

-- Rexxar has no fixed spot: he walks the road through Desolace from end to end (the quest's own words: "Search the
-- paths of Desolace, between the Stonetalon Mountains and Feralas"), and the arrow can only point at one place on it
local REXXAR = " He walks the road through Desolace, from Feralas in the south to the Stonetalon Mountains in the north: follow the road until you find him."
local HORDE = {
  { title = "Kargath: Blood and Thunder", where = "Kargath, Badlands", from = 55,
    quests = { { 98325, "Warlord Goretooth in Kargath starts the chain." } },
    tips = { "Goretooth also gives Warlord's Command, which is what sends you into the Lower Spire: take both before you go." } },
  { title = "Lower Blackrock Spire: Warlord's Command", where = "Lower Blackrock Spire", from = 55,
    quests = { { 4903, "Kill Overlord Wyrmthalak, Highlord Omokk and War Master Voone, and take the Important Blackrock Documents from the Inconspicuous Documents, then hand it in to Goretooth in Kargath." } },
    tips = { "The Seal of Ascension quest takes gemstones that drop in the same Lower Spire, from bosses including Highlord Omokk and War Master Voone: do both on this run." } },
  { title = "Orgrimmar: Eitrigg's Wisdom", where = "Orgrimmar", from = 55,
    quests = { { 4941, "Council with Eitrigg, then report to Thrall." } },
    tips = { "Thrall hands you For The Horde! at the same spot, so stay in Orgrimmar to pick it up." } },
  { title = "Upper Blackrock Spire: For The Horde!", where = "Upper Blackrock Spire", from = 55,
    quests = { { 4974, "Kill Warchief Rend Blackhand and bring his head back to Thrall in Orgrimmar." } },
    tips = { "You need the Seal of Ascension to enter. Hand in at Thrall, who also gives What the Wind Carries." } },
  { title = "Orgrimmar to Desolace: Thrall and Rexxar", where = "Orgrimmar, then Rexxar in Desolace", from = 55,
    quests = { { 6566, "Thrall tells his story. What the Wind Carries is a short talk with him." },
               { 6567, "The Champion of the Horde: take it to Rexxar in Desolace." .. REXXAR } },
    tips = { "The next quest starts with Rexxar, so continue straight on." } },
  { title = "Desolace to the Plaguelands: The Testament of Rexxar", where = "Rexxar in Desolace, then Myranda the Hag in the Western Plaguelands", from = 55,
    quests = { { 6568, "The Testament of Rexxar: take it to Myranda the Hag in the Western Plaguelands." } },
    tips = { "Myranda gives Oculus Illusions on the spot: take it before you leave. Its eyes drop in Blackrock Spire." } },
  -- (the eyes are a Spire run of their own: the quest data's drops are Upper Blackrock Spire's black dragonkin and the
  -- Lower Spire's Overlord Wyrmthalak)
  { title = "Blackrock Spire: Oculus Illusions", where = "Upper Blackrock Spire, then Myranda the Hag in the Western Plaguelands", from = 55,
    quests = { { 6569, "Black Dragonspawn Eyes drop from the Rage Talon dragonkin, Rookery Guardians and Solakar Flamewreath in Upper Blackrock Spire, and from Overlord Wyrmthalak in the Lower Spire. Take them back to Myranda." } },
    tips = { "Wyrmthalak is a Lower Spire boss: if you are in the Spire for any reason, check for eyes there." } },
  -- (the amulet, 16787, comes with the quest: its use casts Illusion: Black Dragonkin, 15 minutes, which makes the Black
  -- Dragonflight friendly. Not worn, whatever the quest says: the user's report of 2026-12-07, Emberstrife attacks
  -- without it. The card has it as a button on his picture: StepView.lua's SEE_WITH)
  { title = "Dustwallow Marsh: Emberstrife", where = "Emberstrife, Dustwallow Marsh", from = 55,
    quests = { { 6570, "Use the Amulet of Draconic Subversion Myranda gives you (from your bags: it isn't worn) before you go near Emberstrife, or he attacks. He gives you three Test of Skulls quests: Chronalis, Scryer and Somnus." } },
    tips = { "Pick up all three at once: Axtroz's opens once they're handed in." } },
  { title = "The Test of Skulls: four dragons", where = "Tanaris, Winterspring, Swamp of Sorrows, Wetlands", from = 55,
    quests = { { 6584, "The Skull of Chronalis: Chronalis, in Tanaris." },
               { 6582, "The Skull of Scryer: Scryer, in Winterspring." },
               { 6583, "The Skull of Somnus: Somnus, in the Swamp of Sorrows." },
               { 6585, "The Skull of Axtroz: Axtroz, in the Wetlands. Opens once the other three are handed in." } },
    tips = { "These are elite dragons: bring a group.",
             "Do Chronalis, Scryer and Somnus first and hand all three in on one visit to Emberstrife, then go for Axtroz and hand that in last.",
             "Use the Amulet of Draconic Subversion again before every visit to Emberstrife: its disguise lasts 15 minutes." } },
  { title = "Desolace: Ascension...", where = "Emberstrife, then Rexxar in Desolace", from = 55,
    quests = { { 6601, "Ascension...: take it to Rexxar in Desolace." .. REXXAR } },
    tips = { "Rexxar gives the final quest here." } },
  { title = "Upper Blackrock Spire: General Drakkisath", where = "Upper Blackrock Spire", from = 55,
    quests = { { 6602, "Kill General Drakkisath, loot the Blood of the Black Dragon Champion, and take it to Rexxar in Desolace." .. REXXAR } },
    tips = { "The amulet is what gets you into Onyxia's Lair." } },
}


-- shown when the quest data has no entry (it is trimmed to your own race and class)
local NAMES = { [4182]="Dragonkin Menace", [4183]="The True Masters", [4184]="The True Masters", [4185]="The True Masters", [4186]="The True Masters",
  [4223]="The True Masters", [4224]="The True Masters", [4241]="Marshal Windsor", [4242]="Abandoned Hope", [4264]="A Crumpled Up Note",
  [4282]="A Shred of Hope", [4322]="Jail Break!", [6402]="Stormwind Rendezvous", [6403]="The Great Masquerade", [6501]="The Dragon's Eye",
  [6502]="Drakefire Amulet", [98325]="Blood and Thunder", [4903]="Warlord's Command", [4941]="Eitrigg's Wisdom", [4974]="For The Horde!",
  [6566]="What the Wind Carries", [6567]="The Champion of the Horde", [6568]="The Testament of Rexxar", [6569]="Oculus Illusions",
  [6570]="Emberstrife", [6582]="The Test of Skulls, Scryer", [6583]="The Test of Skulls, Somnus", [6584]="The Test of Skulls, Chronalis",
  [6585]="The Test of Skulls, Axtroz", [6601]="Ascension...", [6602]="Blood of the Black Dragon Champion" }

local SOURCES = "Icy Veins, Wowpedia, WoW Forever guides and the game's own quest data"

-- where a quest starts (what = "pickup") or ends ("turnin"): { map, x, y, name } from the quest data, and who stands
-- there when that's someone. One that starts from an object to click (the sleeping bag's notes, Misc.lua) starts where
-- the object is. One whose giver or taker stands inside a dungeon, where the data has no place (Marshal Windsor in
-- Blackrock Depths): the dungeon's entrance (GearChain.lua's RG.QuestNpcPlace).
local function point(id, d, what)
  -- (not `what == "pickup" and d.s or d.e`: a quest with no giver in the data started where it's handed in, Abandoned
  -- Hope at Marshal Maxwell)
  local p
  if d then if what == "pickup" then p = d.s else p = d.e end end
  if p and p[1] and p[2] and p[3] then
    local who = (p[4] and p[4] ~= "") and p[4] or nil
    return { p[1], p[2], p[3], who or d.n }, who
  end
  local si = d and what == "pickup" and d.si
  local o = si and si[1] == "o" and si[4] and si[4][1]
  if o and o[1] and o[2] and o[3] then return { o[1], o[2], o[3], (si[2] and si[2] ~= "" and si[2]) or d.n } end
  if d and RG.QuestNpcPlace then
    -- (nobody named, A Crumpled Up Note's: an item its mobs drop. The third value: the dungeon it's in)
    local wp, words, who = RG.QuestNpcPlace(id, what == "pickup" and "s" or "e")
    if wp then return { wp[1], wp[2], wp[3], words or wp[4] }, who, (not who) and words or nil end
  end
end

local function stateOf(id)
  if done(id) then return "done" end
  if onQuest(id) then return "have" end
  return "todo"
end

-- can you take this quest now: what it needs first is done (the plan's own states first: a quest it counts as done
-- the game may not flag)
local function canTake(id, stateById)
  local d = Q()[id]
  if not d then return true end
  local function ok(p) local st = stateById[p]; if st then return st == "done" end return done(p) end
  for _, p in ipairs(d.pg or {}) do if not ok(p) then return false end end
  if d.ps and #d.ps > 0 then
    for _, p in ipairs(d.ps) do if ok(p) then return true end end
    return false
  end
  return true
end

-- a chain of stages (as ALLIANCE and HORDE above) with each quest's state, the next quest to do, how far along you are,
-- and whether its last quest is done (the dungeon keys are chains of the same shape: Keys.lua). A step: { id, live
-- (the quest you have or did for it: its twin, sometimes), state = "done" | "have" | "todo", name, level, text,
-- pickup, pickupWho (who gives it) or pickupIn (the dungeon it starts in, when nobody does), turnin, now (in your log:
-- RG.QuestNow's what to do now), wp (where the arrow goes for it), isNext, pickable }
-- prefer: a quest id the player clicked to do first (RG.PickAttunementStep). In the trip the plan is on, of the quests
-- you can do now in any order (to take, or in your log with objectives left: the Test of Skulls' three dragons), the
-- clicked one is the next and moves to the top of its trip. Those quests have pickable = true.
function RG.ChainPlan(src, finalId, sources, prefer)
  local plan = { stages = {}, total = 0, doneN = 0, sources = sources }
  local all, inChain = {}, {}
  for si, st in ipairs(src) do
    local out = { n = si, title = st.title, where = st.where, tips = st.tips, steps = {}, from = st.from }
    for _, q in ipairs(st.quests) do
      local id = q[1]
      local d = Q()[id]
      local live, state = id, stateOf(id)
      -- (a quest the data says excludes this one, done or taken in its place: WoW Forever's own The Great Masquerade,
      -- 99435 from Squire Rowe, is the Alliance's 6403's twin)
      if state == "todo" then
        for _, x in ipairs(d and d.x or {}) do
          local sx = stateOf(x)
          if sx ~= "todo" then live, state = x, sx break end
        end
      end
      local step = { id = id, live = live, text = q[2], state = state, name = (d and d.n) or NAMES[id] or ("Quest " .. id), level = d and d.l or nil }
      -- (a quest entry can name its own places, q.from and q.to: one the data gives a single start to when it has
      -- several, Stepping Stones)
      if q.from then step.pickup = q.from else step.pickup, step.pickupWho, step.pickupIn = point(id, d, "pickup") end
      step.turnin = q.to or point(id, d, "turnin")
      out.steps[#out.steps + 1] = step
      all[#all + 1] = step
      inChain[id] = true
    end
    plan.stages[#plan.stages + 1] = out
  end
  -- a quest you have or did says the ones it needed are done, whatever the game's flags say (one done through its twin
  -- isn't flagged): from the end back, so it carries down the chain. (Of several quests any one of which opens it, only
  -- the chain's own, when it names just one.)
  local needed = {}
  for i = #all, 1, -1 do
    local s = all[i]
    if s.state == "todo" and needed[s.id] then s.state = "done" end
    if s.state ~= "todo" then
      local d = Q()[s.live]
      for _, p in ipairs(d and d.pg or {}) do needed[p] = true end
      local only
      for _, p in ipairs(d and d.ps or {}) do if inChain[p] then only = (only == nil) and p or false end end
      if only then needed[only] = true end
    end
  end
  local stateById = {}
  for _, s in ipairs(all) do
    stateById[s.id] = s.state
    plan.total = plan.total + 1
    if s.state == "done" then plan.doneN = plan.doneN + 1 end
    -- in your log: what to do now (its next objective, then the hand-in), and the arrow there
    if s.state == "have" and RG.QuestNow then s.now = RG.QuestNow(s.live) end
    if s.state == "have" then s.wp = (s.now and s.now.wp) or s.turnin or s.pickup
    else s.wp = s.pickup or s.turnin end
  end
  -- the next: in the first trip with something left, a quest you can take now; then one in your log with objectives
  -- left; then one to hand in; else the first left (one that opens later), each in the chain's order. A trip's quests
  -- are picked up together and their skulls handed in together, as the Test of Skulls' tip says: not a flight to Tanaris
  -- before Scryer and Somnus are taken, nor one back to Emberstrife after each dragon.
  local nextStep
  for _, st in ipairs(plan.stages) do
    local take, go, ready, first
    local free = {}
    for _, s in ipairs(st.steps) do
      if s.state ~= "done" then
        first = first or s
        if s.state == "todo" then
          if canTake(s.id, stateById) then take = take or s; free[#free + 1] = s end
        elseif s.now and s.now.verb == "Hand in" then ready = ready or s
        else go = go or s; free[#free + 1] = s end
      end
    end
    nextStep = take or go or ready or first
    if nextStep then
      -- (several to do in any order: the one the player clicked first, at the top of its trip; once its objectives are
      -- done the others come next, and the skulls are handed in together)
      if #free > 1 then
        for _, s in ipairs(free) do
          s.pickable = true
          if prefer and (s.id == prefer or s.live == prefer) then nextStep = s end
        end
      end
      if prefer and st.steps[1] ~= nextStep and (nextStep.id == prefer or nextStep.live == prefer) then
        for i, s in ipairs(st.steps) do
          if s == nextStep then table.remove(st.steps, i); table.insert(st.steps, 1, s) break end
        end
      end
      break
    end
  end
  if nextStep then nextStep.isNext = true end
  plan.next = nextStep
  plan.complete = done(finalId)
  return plan
end

-- the Onyxia chain for the player's faction. One tracker refresh asks for it two or three times (its header, its
-- list, the card), several times a second while you fight, and a quest in your log costs its objectives and their
-- places: it's kept until the quest log changes (an objective's count too) or 5 seconds pass (the nearest spot of an
-- objective moves with you). Callers only read it.
local planCache, planT
do
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP" }) do pcall(f.RegisterEvent, f, e) end
  if RG.RegisterPlayerEvent then RG.RegisterPlayerEvent(f, "UNIT_QUEST_LOG_CHANGED") end
  f:SetScript("OnEvent", function() planCache = nil end)
end
function RG.AttunementPlan()
  local now = GetTime and GetTime() or 0
  if planCache and planT and now - planT < 5 and now >= planT then return planCache end
  local alliance = (RG.PLAYER_FACTION or (UnitFactionGroup and UnitFactionGroup("player"))) == "Alliance"
  local plan = RG.ChainPlan(alliance and ALLIANCE or HORDE, alliance and 6502 or 6602, SOURCES, RG.db and RG.db.raidPick)
  plan.alliance, plan.name = alliance, alliance and "Alliance" or "Horde"
  planCache, planT = plan, now
  return plan
end

-- a click on a quest of the trip that can be done in any order (the Test of Skulls' dragons: the user's report of
-- 2026-12-08, the skulls done in another order and the tracker wouldn't follow): that quest is the next, on the card,
-- the arrow and at the top of its trip, until its objectives are done. Kept for the character, across a /reload.
function RG.PickAttunementStep(id)
  if not RG.db then return end
  RG.db.raidPick = id
  planCache = nil
  if RG.Touch then RG.Touch() end
end

--- what a chain step says to do now, in a few words: "Pick up from Thrall", "Collect Head of Rend Blackhand", "Hand in
--- to Thrall" (the tracker's card and rows, the Raids page's panel). Returns the words and, for an objective, how far
--- along it is ("0/1").
function RG.ChainStepWords(s)
  local now = s and s.state == "have" and s.now
  if now and now.verb == "Hand in" then return "Hand in" .. (now.where and (" to " .. tostring(now.where)) or "") end
  if now then
    -- (an event's words are its own: "Council with Eitrigg.")
    return (now.verb == "Do" and tostring(now.what) or (now.verb .. " " .. tostring(now.what))), now.prog
  end
  if s and s.state == "todo" then
    return "Pick up" .. ((s.pickupWho and (" from " .. s.pickupWho)) or (s.pickupIn and (" in " .. s.pickupIn)) or "")
  end
  return nil
end

-- The tracker's raid prep view (RG.TrackerView() == "raid"): the next quest is the objective the arrow follows. Fills
-- obj (Guide.lua's objective) and returns true. The card's line says what to do now, with how far along it is ("Collect
-- Head of Rend Blackhand  0/1"; a quest with several objectives: one line each); under it, the chain's advice for the
-- quest. Its key says what you're doing, so the arrow moves on by itself when that changes (the head looted: to Thrall).
function RG.RaidPrepObjective(obj)
  obj.kind = "raid"
  return RG.ChainObjective(obj, RG.AttunementPlan(), "raid:onyxia")
end
-- the same for any chain's plan (RG.ChainPlan: the tracker's Misc mode too, Library.lua); key: what its keys start with
function RG.ChainObjective(obj, pl, key)
  local q = pl.next
  if not q then return false end   -- (attuned: RaidEntrances.lua goes to the raid's entrance instead)
  obj.count, obj.index = pl.total, pl.doneN + 1
  local words, prog = RG.ChainStepWords(q)
  local now = q.state == "have" and q.now or nil
  obj.id, obj.level = q.live, q.level
  obj.qtitle = q.name
  obj.qline = words and (words .. (prog and ("  " .. prog) or "")) or q.text
  if now and now.verb == "Hand in" then
    obj.text = "Hand in " .. q.name
  elseif now then
    obj.text = words
    if now.lines and #now.lines > 1 then obj.lines = now.lines end
  else
    obj.text = "Pick up " .. q.name
  end
  obj.key = key .. ":" .. q.live .. ":" .. q.state .. ":" .. tostring(words)
  obj.why = q.text
  obj.wp = q.wp
  -- what the card's picture shows (StepView.lua's lookFor, as for a quest step): who gives it, the mob for the objective
  -- left (the dragon whose skull it wants, Rend Blackhand), whoever takes it in. The user's pick, 2026-12-07: the card
  -- had no picture, so no amulet button on Emberstrife either.
  if q.state == "todo" then obj.look = { id = q.live, act = "pickup" }
  elseif now and now.verb == "Hand in" then obj.look = { id = q.live, act = "turnin" }
  else
    local left
    for _, l in ipairs(now and now.lines or {}) do if not l.done then left = l break end end
    obj.look = { id = q.live, act = "doing", label = left and left.label, okind = left and left.okind }
  end
  obj.reqs = RG.QuestRequirements and RG.QuestRequirements(q.live) or {}
  return true
end

function RG.AttunementItemInBags()
  -- the Drakefire Amulet (item 16309): the key itself
  if GetItemCount then local ok, n = pcall(GetItemCount, 16309); if ok and n and n > 0 then return true end end
  return false
end

--- Can the character go into Onyxia's Lair: the chain finished, or its amulet in the bags?
function RG.Attuned()
  local pl = RG.AttunementPlan()
  return pl.complete or RG.AttunementItemInBags()
end
