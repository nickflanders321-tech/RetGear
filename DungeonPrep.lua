local _, RG = ...
-- Waypath+ preobtain dungeon quests: collect a dungeon's quests before you run it.
-- For the dungeon you pick (the menu at the top of the tracker, or Journey > Dungeon quests), every quest for it that
-- you can still take (RG.DUNGEON_QUESTS), each with the chain of quests that must come first. The tracker then walks
-- you through it: pick up, do and hand in each earlier quest of a chain, then pick up the dungeon's own quest and
-- keep it. The planner (Guide.lua) orders it all by distance, like your quest log.
--   * A dungeon quest's own objectives wait for the run, except ones that have nothing to do with the dungeon's mobs
--     (an object to use, an item that lies about): a normal player runs the dungeon first, and kills the mobs outside
--     only if the drops didn't come.
--   * A quest whose chain goes through another quest done inside the dungeon comes after the run.
--   * Skipping a quest skips its whole chain from there (Journey > Dungeon quests, or right-click on the tracker
--     brings it back).
--   * A key the dungeon asks for that you don't have (Keys.lua) is part of it: the quests that give it are done and
--     handed in before the run (Scholomance's Skeleton Key); one that drops says where.
local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY

-- Dungeon quests with rules of their own, hand-kept (the quest data can't say them): the tracker and the dungeon page
-- (DungeonPage.lua) both read this table, so they say the same thing.
-- RG.DUNGEON_NOTES[quest id] = {
--   where = { [dungeon] = "what happens in this dungeon" },  a quest that goes between dungeons (the dungeon lists put it
--                                                            under each one): short, it's the quest's line in the plan
--   how = { "step", ... },                                   how to start and finish it, in order
--   bring = { { item id, count, "name", "where to get it" }, ... },  what to carry in: with it, it's done in one run
--   card = "how to do it",                                  the same for the step card, in place of the quest data's note
--   starts = "dungeon",                                      the dungeon it's picked up in, when that isn't the one
--                                                            you're preparing for: it waits for that run (the tracker's
--                                                            "Needs another dungeon first")
-- }
RG.DUNGEON_NOTES = {
  -- Unfinished Gordok Business (https://www.wowhead.com/classic/quest=7703): Captain Kromcrush only talks to you while
  -- you're king, so it starts and ends with a tribute run in Dire Maul North, and the Gauntlet is in Dire Maul West
  [7703] = {
    where = {
      ["Dire Maul North"] = "starts and ends here, after a tribute run: kill King Gordok and leave Captain Kromcrush alive",
      ["Dire Maul West"] = "pick it up in Dire Maul North first (a tribute run); the Gauntlet of Gordok Might is here",
    },
    how = {
      "Dire Maul North, a tribute run: go straight to King Gordok and kill him without killing Captain Kromcrush. "
        .. "That makes you the new king, which ends the run, and Kromcrush is friendly: talk to him for the quest.",
      "Dire Maul West: loot the Gauntlet of Gordok Might (Prince Tortheldrin stole it from the Gordok).",
      "Back in Dire Maul North: another tribute run, King Gordok dead and Kromcrush alive, then hand the Gauntlet to Kromcrush.",
    },
  },
  -- The Gordok Ogre Suit (https://www.wowhead.com/classic/quest=5518): Knot Thimblejack gives it once you've freed him
  -- inside Dire Maul North; bring the cloth, leather and thread in and it's done in the same run
  [5518] = {
    how = {
      "Free Knot Thimblejack in Dire Maul North (the Gordok Shackle Key drops from the ogres there), then he gives it.",
      "Bring the Auction House items with you and loot the Ogre Tannin inside: then you can hand it in to Knot "
        .. "in the same run.",
    },
    bring = {
      { 14048, 4, "Bolt of Runecloth", "Auction House" },
      { 8170, 8, "Rugged Leather", "Auction House" },
      { 14341, 2, "Rune Thread", "Auction House or a trade supplies vendor" },
      { 18240, 1, "Ogre Tannin", "inside: a basket upstairs in Dire Maul North" },
    },
  },
}
RG.DUNGEON_NOTES[5519] = RG.DUNGEON_NOTES[5518]   -- (the suit again, the same items)
-- The Glowing Shard (https://www.wowhead.com/classic/quest=6981): the shard drops from Mutanus the Devourer, the last
-- boss; Sputtervalve in Ratchet sends you on (the game doesn't count talking to him: Speed.lua RG.TALK_SAY), and Falla
-- Sagewind, on the hill above the caverns, takes it (the user's screenshots, 2026-12-21)
RG.DUNGEON_NOTES[6981] = {
  how = {
    "Kill Mutanus the Devourer, the last boss: he drops the Glowing Shard, which starts the quest.",
    "Ratchet: talk to Sputtervalve and pick \"Tell me about the Glowing Shard.\"",
    "Hand it in to Falla Sagewind, on top of the hill above Wailing Caverns.",
  },
}
-- Free Knot! (https://www.wowhead.com/classic/quest=5525): the Gordok Shackle Key drops from Dire Maul North's ogres
-- (the quest data: a Gordok Bushwacker about one time in four, the guards about one in eight), and Knot Thimblejack
-- takes it as you talk to him (it's a quest you take by handing the key in)
RG.DUNGEON_NOTES[5525] = {
  how = {
    "Kill Dire Maul North's ogres until one drops a Gordok Shackle Key: a Gordok Bushwacker about one time in four, "
      .. "the guards (Fengus, Slip'kik, Mol'dar, Captain Kromcrush) about one in eight.",
    "Talk to Knot Thimblejack with the key in your bags: that frees him and hands the quest in. Then he gives The Gordok Ogre Suit.",
  },
}
RG.DUNGEON_NOTES[7429] = RG.DUNGEON_NOTES[5525]   -- (freeing him again, for his cache)
-- Marshal Windsor's chain in Blackrock Depths (Attunement.lua, the Onyxia attunement, says the same): the Shred of Hope
-- and Jail Break! fit one run with A Crumpled Up Note
RG.DUNGEON_NOTES[4282] = {
  how = {
    "Kill General Angerforge and Golem Lord Argelmach and loot Marshal Windsor's lost information from each.",
    "Then Jail Break! in the same run: Windsor, in the Detention Block, gives it once this is handed in to him.",
  },
}
RG.DUNGEON_NOTES[4322] = {
  how = {
    "An escort: talk to Marshal Windsor in the Detention Block and see him out of the prison alive.",
    "Hand it in to Marshal Maxwell at Morgan's Vigil, in the Burning Steppes. He gives the Stormwind quest that follows.",
  },
}
-- Seal of Ascension, the key to Upper Blackrock Spire (Keys.lua): Vaelan gives its first quest inside the Lower Spire
RG.DUNGEON_NOTES[4742] = { where = { ["Upper Blackrock Spire"] = "starts in Lower Blackrock Spire: Vaelan, near the start, gives it" } }
RG.DUNGEON_NOTES[4743] = { where = { ["Upper Blackrock Spire"] = "starts in Lower Blackrock Spire too: Vaelan gives it once the first Seal of Ascension is handed in" }, starts = "Lower Blackrock Spire" }
-- Arcane Refreshment (https://www.wowhead.com/classic/quest=7463), Mages: Lorekeeper Lydros gives it and takes it back
-- in the Athenaeum, Dire Maul West's library; Hydrospawn, whose essence it asks for, is in Dire Maul East
RG.DUNGEON_NOTES[7463] = {
  where = {
    ["Dire Maul East"] = "pick it up in Dire Maul West first: Lorekeeper Lydros, in the library (the Athenaeum), gives it",
    ["Dire Maul West"] = "Lorekeeper Lydros gives it and takes it back here, in the library; Hydrospawn is in Dire Maul East",
  },
  starts = "Dire Maul West",
  how = {
    "Dire Maul West: talk to Lorekeeper Lydros in the library (the Athenaeum) for the quest.",
    "Dire Maul East: kill Hydrospawn and loot the Hydrospawn Essence.",
    "Back in Dire Maul West: hand it in to Lorekeeper Lydros.",
  },
}
-- The ghosts Tier 0.5's chain has you summon with the Brazier of Beckoning, which only works in one room. The rooms:
-- warcraft.wiki.gg (Brazier of Invocation), and Classic's spawn data has the brazier's spot in the same ones, except
-- Isalien's and Lord Valthalak's, whose spots weren't checked against the room's boss. card = the step card's line
-- (RG.QuestNote, Tracker.lua). The left piece's quest and the right piece's send a class to different ghosts.
local function summon(ids, first, use)
  for _, id in ipairs(ids) do
    RG.DUNGEON_NOTES[id] = { how = { first, use }, card = first .. " " .. use }
  end
end
summon({ 8968, 8991 }, "Stratholme's Scarlet side (Living): fight through to Grand Crusader Dathrohan, the last boss, and kill him (he turns into Balnazzar).",
  "Then use the Brazier of Beckoning in his room, near where he stood: Jarien and Sothos both appear, so be ready to fight two.")
summon({ 8966, 8989 }, "Lower Blackrock Spire: kill War Master Voone.",
  "Then use the Brazier of Beckoning in his room, near where he stood: Mor Grayhoof appears.")
summon({ 8967, 8990 }, "Dire Maul East: kill Alzzin the Wildshaper, the last boss.",
  "Then use the Brazier of Beckoning in his hall: Isalien appears.")
summon({ 8969, 8992 }, "Scholomance: kill Ras Frostwhisper.",
  "Then use the Brazier of Beckoning in his room, near where he stood: Kormok appears.")
summon({ 8995 }, "Upper Blackrock Spire: kill The Beast.",
  "Then use the Brazier of Beckoning in its room: Lord Valthalak appears. Once he's dead, use Lord Valthalak's Amulet on his corpse.")
function RG.PrepNote(id) return id and RG.DUNGEON_NOTES[id] end
-- The Right Piece quests want the whole Lord Valthalak's Amulet, which nothing drops: once the ghost is dead, using the
-- Right Piece with the Left and Top Pieces in your bags makes it. The quest log only says "Lord Valthalak's Amulet: 0/1",
-- and the card went on saying to use the brazier (the user's report, 2026-12-29).
local AMULET = { whole = "Lord Valthalak's Amulet", use = 22046, parts = {
  { 22046, "Right Piece" },
  { 21984, "Left Piece", "Bodley gave it back to you when you took I See Alcaz Island In Your Future" },
  { 22047, "Top Piece", "Bodley can give you another if you've lost it" },
} }
local COMBINE = { [8989] = AMULET, [8990] = AMULET, [8991] = AMULET, [8992] = AMULET }
-- What's left of it, once it's all the quest still wants: { whole, text (the objective's words), ready (every piece is
-- in your bags), note (how; nil: the quest's own note), use = the item to use }. nil before that and once it's made.
function RG.CombineStep(id)
  local c = id and COMBINE[id]
  local QL = C_QuestLog
  if not (c and QL and QL.GetQuestObjectives) or (QL.IsOnQuest and not QL.IsOnQuest(id)) then return nil end
  local open = false
  for _, o in ipairs(QL.GetQuestObjectives(id) or {}) do
    if not o.finished then
      if not (o.text and o.text:find(c.whole, 1, true)) then return nil end
      open = true
    end
  end
  if not open then return nil end
  local first, notes = nil, {}
  for _, p in ipairs(c.parts) do
    if RG.ItemCount(p[1]) < 1 then
      local bank = RG.ItemCount(p[1], true) > 0
      first = first or { p = p, bank = bank }
      if bank then notes[#notes + 1] = "The " .. p[2] .. " is in your bank: take it out."
      elseif p[3] then notes[#notes + 1] = "The " .. p[2] .. " isn't in your bags or bank. " .. p[3] .. "." end
    end
  end
  if first then
    -- (the ghost's own piece still to loot: the quest's note, where to summon it, stays)
    local loot = first.p[1] == c.use and not first.bank
    return { whole = c.whole, text = "Get the " .. first.p[2], loot = loot, note = (not loot) and table.concat(notes, " ") or nil }
  end
  return { whole = c.whole, text = "Combine the " .. #c.parts .. " pieces", ready = true, use = c.use, useName = "Right Piece of " .. c.whole,
    note = "Use the Right Piece in your bags: with the Left and Top Pieces, it makes the whole amulet. Then take it and the Brazier of Beckoning to Bodley in Blackrock Mountain." }
end
-- Quests done inside a dungeon that nothing else says so for: the quest data has no objective for them, they're handed
-- in outside, and no dungeon's list has them (they only lead to one that is). RG.DUNGEON_INSIDE[quest id] = dungeon
RG.DUNGEON_INSIDE = {
  -- Egg Freezing (https://www.wowhead.com/classic/quest=4734): test the Eggscilliscope Prototype on an egg in the
  -- Rookery of Upper Blackrock Spire; it leads to Egg Collection (Upper Blackrock Spire) and Dawn's Gambit (Scholomance)
  [4734] = "Upper Blackrock Spire",
  -- Picked up outside, handed in to somebody inside, who gives the next one. With no objectives, the game calls them
  -- complete from the start: Searching for the Lost Satchel (Maur Grimtotem's corpse), Commander Gor'shak, Marshal
  -- Windsor, Kharan Mighthammer, Operative Bijou (takers: QuestieDB's Forever data)
  [5722] = "Ragefire Chasm",
  [3981] = "Blackrock Depths",
  [4241] = "Blackrock Depths",
  [4341] = "Blackrock Depths",
  [4981] = "Lower Blackrock Spire",
  -- Done inside, but the data's only spot for them is the dungeon's entrance, which read as something to do outside
  -- before the run (the user, 2026-12-31): the rogues' The Horn of Xelthos and The Eye of Bhossca (each handed in at the
  -- Dead Drop by Pyrewood Village, which then gives the quest of the dungeon's list)
  [78261] = "Shadowfang Keep",
  [78676] = "Scarlet Monastery Library",
}
-- A dungeon's own quests that are all done outside it, before the run: done and handed in like any other, not kept
-- for the run (the data can't tell: a mob in the cave before the portal looks like one inside). RG.DUNGEON_OUTSIDE[id] =
-- true, or { at = where its objectives are, a word or two the list's row puts after them: "0/20 · cave" }
--   drops = true: it starts from an item that only sometimes drops, from a mob outside: go and get it before the run
--   ("loot it · cave"), instead of "in the run" (the user, 2027-01-02: the Damp Note)
RG.DUNGEON_OUTSIDE = {
  -- Trouble at the Docks (https://www.wowhead.com/classic/quest=959): Mad Magglish, in the Wailing Caverns cave
  -- outside the portal, drops the 99-Year-Old Port every time; handed in to Crane Operator Bigglefuzz in Ratchet
  [959] = true,
  -- Blackfathom Deeps (Horde): The Essence of Aku'Mai (https://www.wowhead.com/classic/quest=6563), its sapphires on
  -- the walls of the cave before the portal; Allegiance to the Old Gods (https://www.wowhead.com/classic/quest=6564),
  -- complete from the Damp Note that the cave's Blackfathom Tide Priestesses drop. Both handed in to Je'neu Sancrea at
  -- Zoram'gar, whose hand-in gives Allegiance to the Old Gods (6565, kill Lorgus Jett inside) for the run
  [6563] = { at = "cave" },
  [6564] = { at = "cave", drops = true },
}
-- Quests done at the dungeon's door, in the cave before its portal: something to do now, but after every other quest of
-- the list, since you go there for the run anyway. By distance alone they came up after every quest handed in nearby
-- (Serpentbloom, which also grows inside: the user, 2026-12-31). The objectives only: picked up and handed in like any other.
RG.DUNGEON_DOOR = {
  [962] = true,    -- Serpentbloom (Wailing Caverns)
  [959] = true,    -- Trouble at the Docks (Wailing Caverns)
  [6563] = true,   -- The Essence of Aku'Mai (Blackfathom Deeps)
  [6564] = true,   -- Allegiance to the Old Gods (Blackfathom Deeps): looting its Damp Note
  -- (the rest by the quest data's spots, all within 300 yards of the entrance)
  [7029] = true, [7041] = true,   -- Vyletongue Corruption (Maraudon; Horde, Alliance)
  [2202] = true, [17] = true,     -- Uldaman Reagent Run (Horde, Alliance)
  [2342] = true, [1360] = true,   -- Reclaimed Treasures (Uldaman; Horde, Alliance)
  [709] = true,    -- Solution to Doom (Uldaman)
  [704] = true,    -- Agmond's Fate (Uldaman)
  [1475] = true,   -- Into The Temple of Atal'Hakkar
}
-- A dungeon's quest giver at a camp by it, a place the zone's name doesn't say: the list's row says it after "pick up"
-- or "hand in" ("hand in · Zoram'gar"). RG.PREP_GIVER_PLACE[npc name] = place
RG.PREP_GIVER_PLACE = {
  ["Je'neu Sancrea"] = "Zoram'gar",
}
-- what to do in this dungeon, for a quest that goes between dungeons
function RG.PrepTrip(id, dungeon)
  local t = RG.PrepNote(id)
  return t and t.where and dungeon and t.where[dungeon]
end
-- what to carry in for a quest, with how many you have: { { id, count, name, where, have, done }, ... }
function RG.PrepBring(id)
  local t, out = RG.PrepNote(id), {}
  for _, b in ipairs((t and t.bring) or {}) do
    local have = RG.ItemCount and RG.ItemCount(b[1], true) or 0
    out[#out + 1] = { id = b[1], count = b[2], name = b[3], where = b[4], have = have, done = have >= b[2] }
  end
  return out
end
-- what to carry into a dungeon for its quests (a plan's, not skipped, not handed in yet): { { quest = plan quest,
-- items = RG.PrepBring's list, got = how many of them you have enough of }, ... }
function RG.PrepShopping(plan)
  local out = {}
  for _, t in ipairs((plan and plan.quests) or {}) do
    if t.state ~= "skipped" and t.state ~= "ready" then
      local items = RG.PrepBring(t.id)
      if #items > 0 then
        local got = 0
        for _, b in ipairs(items) do if b.done then got = got + 1 end end
        out[#out + 1] = { quest = t, items = items, got = got }
      end
    end
  end
  return out
end

local function isDone(id) return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id) or false end
local function onQuest(id) return C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id) or false end
local function qd(id) return id and RG.QDATA and RG.QDATA[id] end
-- A quest's objectives in words, one a line: the tracker's tooltip (RG.PrepQuestDetail) and the dungeon page's quest
-- pane (DungeonPage.lua) say them the same way. { { text, prog, done }, ... }: in your log, with the game's progress
-- (RG.QuestObjectiveLines); else from the quest data, at most 4 ("Kill Immol'thar", "Collect Gordok Shackle Key (from
-- Gordok Brute, Gordok Mauler)"). The client's own labels in brackets ("[DNT] Kill Credit: ...") lose the brackets.
function RG.QuestObjectiveWords(id)
  local out = {}
  local objs = onQuest(id) and RG.QuestObjectiveLines and RG.QuestObjectiveLines(id) or {}
  if #objs > 0 then
    for _, o in ipairs(objs) do out[#out + 1] = { text = o.text, prog = o.prog, done = o.done } end
    return out
  end
  local d = qd(id)
  for i, o in ipairs((d and d.o) or {}) do
    if i > 4 then break end
    local label = type(o[2]) == "string" and (o[2]:gsub("^%b[]%s*Kill Credit:%s*", "")) or nil
    if label and label ~= "" and not label:find("^%[") then
      local text = (RG.ObjectiveLine and RG.ObjectiveLine(o[1], label, nil, nil, o[3], o)) or label
      local from = o[1] == "i" and type(o[3]) == "table" and #o[3] > 0 and #o[3] <= 3 and (" (from " .. table.concat(o[3], ", ") .. ")") or ""
      out[#out + 1] = { text = text .. from }
    end
  end
  return out
end
local function forMe(d) return d and (not RG.QuestForMe or RG.QuestForMe(d)) end

-- Where you pick a quest up outside: its giver, or an item or poster that lies about (nil: it starts inside a dungeon,
-- or from an item that only drops, unless RG.DUNGEON_OUTSIDE says to go and get that: drops)
local function dropsOutside(id)
  local o = id and RG.DUNGEON_OUTSIDE[id]
  return type(o) == "table" and o.drops and true or false
end
local function pickupWp(d)
  if not d then return nil end
  if d.s then return { d.s[1], d.s[2], d.s[3], d.s[4] ~= "" and d.s[4] or d.n } end
  local get = d.si and d.si[5] == 1
  if d.si and not get then
    for id in pairs(RG.DUNGEON_OUTSIDE) do if dropsOutside(id) and qd(id) == d then get = true break end end
  end
  if get and d.si[4] and d.si[4][1] then
    local p = d.si[4][1]
    return { p[1], p[2], p[3], (d.si[3] and d.si[3][1]) or d.si[2] }
  end
end
-- (for the dungeon page: the same place, and how a quest with no giver begins)
RG.PrepPickupWp = pickupWp
-- RG.QuestBlocked for this view: a quest whose starting item you go and get outside (drops, above) isn't "it may drop",
-- and the quest it opens waits for it instead of being one you can never take
local function doneOrDrops(id) return dropsOutside(id) or (RG.QuestDone or isDone)(id) end
local function blockedHere(id, d)
  if d and dropsOutside(id) and not onQuest(id) then return RG.QuestBlocked(id, setmetatable({ si = false }, { __index = d })) end
  local why, never = RG.QuestBlocked(id, d)
  if never and d then
    for _, list in ipairs({ d.pg or {}, d.ps or {} }) do
      for _, p in ipairs(list) do
        if dropsOutside(p) and not isDone(p) then
          local w, nv = RG.QuestBlocked(id, d, doneOrDrops)
          if not nv then return w or ("after " .. ((qd(p) or {}).n or "an earlier quest")), false end
        end
      end
    end
  end
  return why, never
end
-- A quest that begins from an item or an object, in words: { sure = it can be gone and got, who, item, text }
function RG.PrepStartHow(d)
  local si = d and not d.s and d.si
  if not (si and si[2]) then return nil end
  local p = si[4] and si[4][1]
  local from = si[3] and si[3][1]
  if si[1] == "i" and si[3] and p and si[3][p[4]] then from = si[3][p[4]] end
  local sure = si[5] == 1 and p ~= nil
  local text
  if si[1] == "o" then text = "Click " .. si[2] .. " to start it."
  elseif si[1] == "n" then text = si[2] .. " appears and gives it."
  elseif from then text = (sure and ("Kill " .. from .. " and loot ") or (from .. " may drop ")) .. si[2] .. (sure and ": it starts this quest." or ", which starts it.")
  else text = (sure and "Pick up " or "It starts from ") .. si[2] .. (sure and ": it starts this quest." or ".") end
  return { sure = sure, who = from or si[2], item = si[2], object = si[1] == "o", loot = si[1] == "i" and from ~= nil, text = text }
end

-- The hand-written dungeon lists (Routes/Horde.lua, Routes/Alliance.lua) name their quests: give each its quest ID from
-- the quest data, so the plan can follow it (Lost Thunderbrew Recipe, Disharmony of Fire...). Of several quests with
-- that name, one this character can take, the one the dungeon's generated list has, and the last of a chain of them
-- (Dark Iron Legacy comes twice: the second, so the first is the quest before it).
do
  local byName
  local function resolve(dungeon, name)
    if not RG.QDATA then return nil end
    if not byName then
      byName = {}
      for id, d in pairs(RG.QDATA) do
        if d.n then local l = byName[d.n]; if not l then l = {}; byName[d.n] = l end; l[#l + 1] = id end
      end
    end
    local gen = ((RG.PLAYER_FACTION == "Alliance" and RG.GEN_DUNGEONS_A) or RG.GEN_DUNGEONS or {})[dungeon] or {}
    local inGen = {}
    for _, g in ipairs(gen) do inGen[g.id] = true end
    local all, listed = {}, {}
    for _, id in ipairs(byName[name] or {}) do
      if forMe(qd(id)) then all[#all + 1] = id; if inGen[id] then listed[#listed + 1] = id end end
    end
    local cands = #listed > 0 and listed or all
    if #cands == 0 then return nil end
    table.sort(cands)
    local needed = {}
    for _, id in ipairs(cands) do
      local d = qd(id)
      for _, p in ipairs(d.ps or {}) do needed[p] = true end
      for _, p in ipairs(d.pg or {}) do needed[p] = true end
    end
    for _, id in ipairs(cands) do if not needed[id] then return id end end
    return cands[#cands]
  end
  for dungeon, dq in pairs(RG.DUNGEON_QUESTS or {}) do
    for _, q in ipairs(dq.quests or {}) do
      if not q.id and q[1] then q.id = resolve(dungeon, (q[1]:gsub("%s*%(.-%)$", ""))) end
    end
  end
  byName = nil
end

-- Breadcrumbs: the quests that only send you to another one (Yuka Screwspigot to Ribbly Screwspigot)
local crumbsFor
local function breadcrumbs(id)
  if not crumbsFor then
    crumbsFor = {}
    for bid, d in pairs(RG.QDATA or {}) do
      if d.bc then local l = crumbsFor[d.bc]; if not l then l = {}; crumbsFor[d.bc] = l end; l[#l + 1] = bid end
    end
  end
  return crumbsFor[id]
end

-- a quest that can only be finished inside a dungeon: one of its objectives has nowhere outside to be done (the data
-- keeps no spawns inside instances), or it's one of a dungeon's quests and whoever it's handed to isn't outside
-- (Commander Gor'shak, in his cell in Blackrock Depths)
-- (an objective with no spot list at all isn't one of those: beside Questie, the spots of quests away from your level
-- are let go of after login (Speed.lua) and read from Questie instead. The Flawless Flame, all of it done in Searing
-- Gorge, was kept "for the run" from then on)
local function noSpotsOutside(o) return o[4] ~= nil and #o[4] == 0 end
local function needsInside(id)
  if RG.DUNGEON_INSIDE[id] then return true end
  local d = qd(id)
  if not d then return false end
  for _, o in ipairs(d.o or {}) do
    if noSpotsOutside(o) then return true end
  end
  return not d.e and RG.IsDungeonQuest and RG.IsDungeonQuest(id) and true or false
end
RG.PrepNeedsInside = needsInside   -- (DungeonWeave.lua: is a quest of a dungeon run still left to do inside)
-- The other dungeon a quest of a chain is done inside, when it isn't the one you're preparing for (Egg Freezing, in
-- Upper Blackrock Spire, is on the way to Scholomance's Dawn's Gambit): by hand (RG.DUNGEON_INSIDE), from the dungeons'
-- lists, or, for one in your log that the data has no place for, the dungeon the quest log files it under. nil: none
-- (it's done outside, or inside this dungeon).
local listsOf
local function otherDungeon(id, dungeon, logged)
  local by = RG.DUNGEON_INSIDE[id]
  if by then return by ~= dungeon and by or nil end
  if not listsOf then
    listsOf = {}
    for name, dq in pairs(RG.DUNGEON_QUESTS or {}) do
      for _, list in ipairs({ dq.quests or {}, dq.extra or {} }) do
        for _, q in ipairs(list) do
          if q.id then local l = listsOf[q.id]; if not l then l = {}; listsOf[q.id] = l end; l[#l + 1] = name end
        end
      end
    end
    for _, l in pairs(listsOf) do table.sort(l) end
  end
  local l = listsOf[id]
  if l then
    for _, name in ipairs(l) do if name == dungeon then return nil end end
    return l[1]
  end
  -- (in your log under a dungeon's name, with nothing outside to go and do: "Blackrock Spire" is this dungeon when
  -- you're preparing for Upper Blackrock Spire)
  local z = logged and not logged.complete and logged.zone
  if z and z ~= "" and RG.IsDungeonQuest and RG.IsDungeonQuest(nil, z) and not tostring(dungeon):find(z, 1, true) then
    local d = qd(id)
    for _, o in ipairs(d and d.o or {}) do if not noSpotsOutside(o) then return nil end end
    return z
  end
end
-- an objective of a dungeon quest that's done before the run: nothing to do with mobs (an object, an item lying about)
function RG.PrepObjectiveBefore(id, label)
  local d = qd(id)
  for _, o in ipairs(d and d.o or {}) do
    if o[2] == label then return not noSpotsOutside(o) and (o[1] == "o" or (o[1] == "i" and #(o[3] or {}) == 0)) end
  end
  return false
end

-- The quests that must come first, not done yet (all of "pg"; one of "ps", the first this character can take), and a
-- breadcrumb to it that's in your log (hand it in first: its turn-in is where the quest starts)
local function prereqs(id)
  local d, out = qd(id), {}
  if not d then return out end
  for _, p in ipairs(d.pg or {}) do if not isDone(p) and qd(p) then out[#out + 1] = p end end
  if d.ps and #d.ps > 0 then
    local any = false
    for _, p in ipairs(d.ps) do if isDone(p) then any = true break end end
    if not any then
      for _, p in ipairs(d.ps) do if forMe(qd(p)) then out[#out + 1] = p break end end
    end
  end
  if not onQuest(id) and not isDone(id) then
    for _, b in ipairs(breadcrumbs(id) or {}) do if onQuest(b) then out[#out + 1] = b end end
  end
  return out
end

-- ---------------------------------------------------------------------------------------------------------------------
-- Which dungeon
-- ---------------------------------------------------------------------------------------------------------------------
local function skips()
  RG.db.prepSkip = RG.db.prepSkip or {}
  return RG.db.prepSkip
end
-- the dungeons with quests, by level: { { name, from, to, dq }, ... }; all: every dungeon in the route, also those
-- with no quests to collect (dq nil or empty), for the tracker's dungeon menu
function RG.PrepDungeons(all)
  local out, seen = {}, {}
  for _, r in ipairs(RG.ROUTE or {}) do
    local dq = r.kind == "dungeon" and RG.DUNGEON_QUESTS and RG.DUNGEON_QUESTS[r.zone]
    if r.kind == "dungeon" and not seen[r.zone] and (all or (dq and #(dq.quests or {}) > 0)) then
      seen[r.zone] = true
      out[#out + 1] = { name = r.zone, from = r.from, to = r.to, dq = dq, notes = r.notes }
    end
  end
  -- dungeons kept off the leveling route but open to you (Hall of Thanes for the Horde): their list gives the levels
  for name, dq in pairs(RG.DUNGEON_QUESTS or {}) do
    if not seen[name] and dq.from and dq.to and (all or #(dq.quests or {}) > 0) then
      seen[name] = true
      out[#out + 1] = { name = name, from = dq.from, to = dq.to, dq = dq }
    end
  end
  table.sort(out, function(a, b) if a.from ~= b.from then return a.from < b.from end return a.name < b.name end)
  return out
end
-- the dungeon it's preparing for: the one you picked, else the next one for your level with quests still to collect
function RG.PrepDungeon()
  local p = RG.db and RG.db.prepDungeon
  if p and RG.DUNGEON_QUESTS and RG.DUNGEON_QUESTS[p] then return p end
  local lvl = UnitLevel and UnitLevel("player") or 1
  local best, bestD
  for _, e in ipairs(RG.PrepDungeons()) do
    local fits = lvl >= (e.dq.prep or e.from) - 2 and lvl <= e.to
    if fits and not (RG.DungeonQuestsDone and RG.DungeonQuestsDone(e.dq)) then return e.name end
    local d = math.abs(lvl - e.from)
    if not bestD or d < bestD then best, bestD = e.name, d end
  end
  return best
end
-- back: picked from the ordered guide's recommended dungeons (the dungeon view then has a line back to the guide)
function RG.SetPrepDungeon(name, back)
  RG.db.prepDungeon = name
  if RG.TrackerView and RG.TrackerView() ~= "dungeon" and RG.SetTrackerView then RG.SetTrackerView("dungeon", back)
  elseif RG.RouteChanged then RG.RouteChanged() end
end

-- ---------------------------------------------------------------------------------------------------------------------
-- The plan for one dungeon
-- ---------------------------------------------------------------------------------------------------------------------
-- { name, quests = { target, ... }, obtained, total, skipped, after, inside, waiting,
--   ready (every one you can get is in your log), can (how many you can get before the run),
--   keys = { { key (RG.KEYS' entry), state (RG.KeyState), quest = its target, or nil for one that drops }, ... }: the keys
--     it asks for that you don't have,
--   keyq = { target, ... }: the keys' own quests that aren't the dungeon's (keyOnly: done and handed in, not kept) }
--   target = { id, name, level, state, why, chain = { step, ... }, key = the key it gives }   (the chain: earlier quests
--     first, the target last)
--   step   = { id, name, level, state, why, pre = { earlier quest ids }, target = true for the dungeon's own quest,
--     key = the key its chain gives, other = the other dungeon it's done inside (picked up and kept for that run),
--     ran = the dungeon's own quest that starts inside it, in your log with nothing left to do in there (no longer a
--     target: done and handed in like any other) }
--   target.waitsFor = the other dungeon a quest of its chain is done inside; plan.otherRuns = those dungeons' names
-- state: "have" (in your log), "ready" (in your log, done: hand it in; plan.handin counts the dungeon's own), "pickup", "wait" (an earlier quest first),
--   "level", "after" (comes after the run), "inside" (picked up in the dungeon, or from an item that drops), "skipped"
-- step.held = the item in your bags that starts it, { id, link, name, tex } (RG.HeldStarters): looted, not started yet
-- (each dungeon's plan kept until the guide's state moves or 45 seconds pass, RG.Epoch: the Dungeons page asks for
-- every dungeon's on every redraw, the tracker for one several times a second)

-- Items that start a quest, in your bags (the user, 2026-12-30: Unending Torment's and Crest of Lordaeron's were looted
-- in Ruins of Lordaeron and the tracker still had them as "in the run"). The game says which quest an item starts
-- (GetContainerItemQuestInfo); for when it doesn't, the quest data, and the dungeons' own it has no drop for (QuestieDB's
-- Forever data).
local STARTS = {
  [2874] = 373, [10454] = 3373, [12563] = 4903, [12780] = 5089, [13250] = 5262, [17008] = 6522, [16790] = 6564, [16782] = 6922,
  [10441] = 6981, [18356] = 7498, [18357] = 7499, [18358] = 7500, [18359] = 7501, [18360] = 7502, [18361] = 7503, [18362] = 7504,
  [18363] = 7505, [18364] = 7506, [18401] = 7507, [18987] = 7761, [249698] = 92070, [251520] = 92415, [268579] = 95189,
  [268535] = 95195, [275521] = 95204, [280438] = 97288, [281030] = 98423,
}
local fromData   -- the same from the quest data's own starting items (Objectives.lua's si), built on first use
local startsMemo = {}   -- item id -> the quest it starts, or false
function RG.ItemStartsQuest(id, bag, slot)
  local kept = startsMemo[id]
  if kept ~= nil then return kept or nil end
  local ask = C_Container and C_Container.GetContainerItemQuestInfo
  local q
  if ask then
    local ok, info = pcall(ask, bag, slot)
    q = ok and type(info) == "table" and tonumber(info.questID) or nil
    if q == 0 then q = nil end
  end
  if not q and not fromData and RG.QDATA then
    fromData = {}
    for quest, d in pairs(RG.QDATA) do
      local it = not d.s and d.si and d.si[1] == "i" and d.si[7]
      if it and (not fromData[it] or forMe(d)) then fromData[it] = quest end
    end
  end
  q = q or STARTS[id] or (fromData and fromData[id])
  -- (a "no" is kept only once the game has loaded the item)
  if q or RG.ItemName("item:" .. id) then startsMemo[id] = q or false end
  return q
end
-- { [quest id] = { id, link, name, tex } }, looked at again when RG.StateGen moves (such an item coming or going moves it)
local held, heldAt = {}, nil
function RG.HeldStarters()
  local gen = RG.StateGen and RG.StateGen() or nil
  if gen and heldAt == gen then return held end
  held, heldAt = {}, gen
  local C = C_Container
  local numSlots, itemID = (C and C.GetContainerNumSlots) or _G.GetContainerNumSlots, (C and C.GetContainerItemID) or _G.GetContainerItemID
  if not (numSlots and itemID) then return held end
  for bag = 0, 4 do
    for slot = 1, numSlots(bag) or 0 do
      local id = itemID(bag, slot)
      local q = id and RG.ItemStartsQuest(id, bag, slot)
      if q and not held[q] then
        local name = RG.ItemName("item:" .. id)
        if not name then heldAt = nil end   -- (not loaded by the game yet: ask again)
        held[q] = { id = id, link = "item:" .. id, name = name, tex = GetItemIcon and GetItemIcon(id) or nil }
      end
    end
  end
  return held
end
-- The item in your bags that starts a quest, when you can start it now (nil: no such item, or the quest waits for a
-- level or an earlier quest). Asked without "it may drop": it has dropped.
function RG.HeldStarter(id)
  local h = id and RG.HeldStarters()[id]
  local d = h and qd(id)
  if not h or (d and RG.QuestBlocked(id, setmetatable({ si = false }, { __index = d }))) then return nil end
  return h
end
-- The quests to start from your bags, for the Ordered Guide and Zone Quests (the user, 2026-12-30): { { id, name, level,
-- held }, ... } by level. A dungeon's too, though those views leave its quests out: starting one costs nothing. guide:
-- not the ones the Ordered Guide leaves out (dropped, not worth it, grey)
function RG.BagQuests(guide)
  local out, inLog = {}, nil
  for id in pairs(RG.HeldStarters()) do
    if not inLog then
      inLog = {}
      for _, q in ipairs(RG.MyQuests and RG.MyQuests() or {}) do if q.id then inLog[q.id] = true end end
    end
    local d = qd(id)
    if d and not inLog[id] and not isDone(id) and not d.rep and forMe(d) and not (RG.HideProfQuest and RG.HideProfQuest(id))
      and not (guide and (RG.QuestAbandoned(id) or RG.QuestLeftOut(id) or RG.QuestRareDrop(id) or RG.GreyChain(id))) then
      local h = RG.HeldStarter(id)
      if h then out[#out + 1] = { id = id, name = d.n, level = d.l, held = h } end
    end
  end
  table.sort(out, function(a, b) if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end return a.id < b.id end)
  return out
end

local plans, plansAt = {}, nil
function RG.PrepPlan(name)
  name = name or RG.PrepDungeon()
  local now = (RG.Epoch and RG.Epoch()) or (GetTime and GetTime() or 0)
  if plansAt ~= now then plans, plansAt = {}, now end
  local kept = name and plans[name]
  if kept then return kept end
  local plan = RG.PrepPlanNow(name)
  if name then plans[name] = plan end
  return plan
end
function RG.PrepPlanNow(name)
  local plan = { name = name, quests = {}, obtained = 0, handin = 0, total = 0, skipped = 0, after = 0, inside = 0, waiting = 0, can = 0, otherRuns = {} }
  local dq = name and RG.DUNGEON_QUESTS and RG.DUNGEON_QUESTS[name]
  if not dq then return plan end
  local inLog = {}
  for _, q in ipairs(RG.MyQuests and RG.MyQuests() or {}) do if q.id then inLog[q.id] = q end end
  local sk = skips()
  -- the dungeon's quests: its list, then the ones no one outside gives (Profile.lua)
  local ids, isTarget = {}, {}
  for _, list in ipairs({ dq.quests or {}, dq.extra or {} }) do
    for _, q in ipairs(list) do
      local id = q.id or (RG.QUEST_IDS and q[1] and RG.QUEST_IDS[(q[1]:gsub("%s*%(.-%)$", ""))])
      if id and not isTarget[id] then isTarget[id] = true; ids[#ids + 1] = id end
    end
  end
  -- one quest with its chain. key: the key it gives (RG.KEYS' entry); keyOnly: a key's quest that isn't one of the
  -- dungeon's own: all of it is done and handed in before the run (Keys.lua says where: none of it is inside)
  local function build(id, d, key, keyOnly)
    local whyT, never = blockedHere(id, d)
    -- (one that starts from an item that may drop: the run is where it drops)
    if never and not inLog[id] and not (whyT and whyT:find("^starts from")) then return nil end
    -- the chain: earlier quests (depth first, so each comes after the ones it needs), then the quest itself
    local order, seen = {}, {}
    local function walk(x, depth)
      if seen[x] or depth > 25 then return end
      seen[x] = true
      for _, p in ipairs(prereqs(x)) do walk(p, depth + 1) end
      order[#order + 1] = x
    end
    walk(id, 0)
    local t = { id = id, name = d.n or "?", level = d.l, chain = {}, key = key, keyOnly = keyOnly or nil }
    local skippedFrom, afterRun = false, false
    for _, x in ipairs(order) do
      local xd = qd(x)
      local s = { id = x, name = xd and xd.n or "?", level = xd and xd.l, target = (x == id and not keyOnly and not RG.DUNGEON_OUTSIDE[x]) or nil, key = key, pre = prereqs(x) }
      local why, nv = blockedHere(x, xd)
      if dropsOutside(x) and not inLog[x] then
        s.drops = true
        -- (its item only drops once you've taken another quest: after that one in the list)
        if why and xd.sw and not isDone(xd.sw) and not onQuest(xd.sw) then s.pre[#s.pre + 1] = xd.sw end
      end
      -- (an earlier quest that's itself done inside a dungeon: what comes after it waits for the run; inside another
      -- dungeon: it's picked up and kept for that one's run, and what comes after it waits for it like any earlier quest)
      local other = not keyOnly and x ~= id and otherDungeon(x, name, inLog[x]) or nil
      local inside = not keyOnly and x ~= id and not other and needsInside(x)
      -- (handed in to somebody inside, by hand above: kept for the run even when the game calls it complete, and what
      -- comes after it is picked up in the same run)
      s.into = not keyOnly and x ~= id and RG.DUNGEON_INSIDE[x] and xd and not xd.e or nil
      if sk[x] then skippedFrom = true end
      if skippedFrom then s.state = "skipped"
      elseif afterRun then s.state = "after"
      elseif other then
        s.other, s.keep = other, true
        if inLog[x] then s.state = inLog[x].complete and not s.into and "ready" or "have"
        elseif nv then s.state, s.why = "never", why
        elseif not pickupWp(xd) then s.state, s.why = "inside", RG.PrepTrip(x, name) or ("starts inside " .. other)
        elseif why and why:find("^at level") then s.state, s.why = "level", why
        elseif why then s.state, s.why = "wait", why
        else s.state = "pickup" end
        if s.state ~= "ready" and s.state ~= "never" then t.waitsFor = t.waitsFor or other end
      elseif inLog[x] then
        -- (the dungeon's own quest that starts inside it, from an item that drops there, with nothing more to do in
        -- there and handed in outside: in your log, the run's part of it is done. It's done and handed in like any
        -- other, not kept for the run. The Glowing Shard, from Mutanus in Wailing Caverns, to Ratchet and Falla Sagewind)
        if s.target and not pickupWp(xd) and xd and xd.e and xd.e[1] and not needsInside(x) then s.target, s.ran = nil, true end
        -- (the dungeon's own quest done, in the run or after it: handed in like any other. One the game gives no
        -- objectives, a delivery or a word with someone inside (Mother's Milk), reads as complete from the moment you
        -- take it: kept for the run)
        s.state = inLog[x].complete and not s.into and (not s.target or #(inLog[x].objs or {}) > 0) and "ready" or "have"
        if inside and not s.into and not inLog[x].complete then afterRun = true end
      elseif not pickupWp(xd) and (not nv or (why and why:find("^starts from"))) then
        -- nowhere outside to pick it up: it starts inside the dungeon (or from an item that drops there); one above
        -- your level waits for it like any other (A Binding Contract is 60: not "in the run" at 52)
        s.state, afterRun = "inside", true
        local trip = RG.PrepTrip(x, name)
        s.why = trip or ((xd and xd.si and xd.si[2]) and ("starts from " .. xd.si[2]) or ("starts inside " .. tostring(name)))
        s.trip = trip and true or nil
        if why and why:find("^at level") then s.state, s.why, s.trip = "level", why, nil end
        -- (the dungeon's own quest, picked up inside another dungeon: it waits for that one's run, like an earlier
        -- quest of a chain done there)
        local starts = s.state == "inside" and RG.PrepNote(x) and RG.PrepNote(x).starts
        if starts and starts ~= name then s.other, t.waitsFor = starts, t.waitsFor or starts end
      elseif inside and not nv then
        -- done inside: picked up and kept like the dungeon's own quests; what comes after it waits for the run
        s.state = (why and (why:find("^at level") and "level" or "wait")) or "pickup"
        s.why, s.keep, afterRun = why, true, not s.into
      elseif nv then s.state, s.why = "never", why
      elseif why and why:find("^at level") then s.state, s.why = "level", why
      elseif why then s.state, s.why = "wait", why
      else s.state = "pickup" end
      if s.state == "inside" or s.state == "pickup" then s.held = RG.HeldStarter(x) end
      if s.state ~= "never" then t.chain[#t.chain + 1] = s end
    end
    -- (where each is in its chain: "step 3/11" says more than "later". The chain only holds what's left to do, so
    -- the quests of it you've done count first: steps count up as you go, and the total stays the same)
    local doneN, seenD = 0, {}
    local function walkDone(x, depth)
      local xd = qd(x)
      if not xd or depth > 25 then return end
      local function visit(p)
        if seenD[p] or not qd(p) then return end
        seenD[p] = true
        if isDone(p) then doneN = doneN + 1 end
        walkDone(p, depth + 1)
      end
      for _, p in ipairs(xd.pg or {}) do visit(p) end
      if xd.ps and #xd.ps > 0 then
        local pick
        for _, p in ipairs(xd.ps) do if isDone(p) then pick = p break end end
        if not pick then for _, p in ipairs(xd.ps) do if forMe(qd(p)) then pick = p break end end end
        if pick then visit(pick) end
      end
    end
    walkDone(id, 0)
    t.done = doneN
    for i, st in ipairs(t.chain) do st.step, st.of = doneN + i, doneN + #t.chain end
    local last = t.chain[#t.chain]
    t.state = last and last.state or "pickup"
    t.why, t.trip, t.held = last and last.why, last and last.trip, last and last.held
    -- the next thing to do in it (for the tracker's line)
    for _, s in ipairs(t.chain) do
      if s.state ~= "have" or s.target then t.nextStep = s break end
    end
    return t
  end
  -- the keys the dungeon asks for that you don't have (Keys.lua), and the quest that gives each (nil: it drops)
  local keyOf = {}
  plan.keys, plan.keyq = {}, {}
  for _, k in ipairs(RG.KeysFor and RG.KeyState and RG.KeysFor(name) or {}) do
    local ks = RG.KeyState(k.id)
    if not ks.have then
      local kq = k.quest
      if type(kq) == "function" then kq = kq() end
      if kq and not isDone(kq) and qd(kq) then keyOf[kq] = k end
      plan.keys[#plan.keys + 1] = { key = k, state = ks, questId = kq }
    end
  end
  local seenTarget = {}
  for _, id in ipairs(ids) do
    local d = qd(id)
    -- (a breadcrumb to another of the dungeon's quests isn't one of its own: in your log, it's the first of that one's chain)
    if d and not seenTarget[id] and not isDone(id) and forMe(d) and not (d.bc and isTarget[d.bc] and not isDone(d.bc)) then
      seenTarget[id] = true
      local t = build(id, d, keyOf[id])
      if t then
        plan.quests[#plan.quests + 1] = t
        plan.total = plan.total + 1
        if t.state == "have" then plan.obtained = plan.obtained + 1
        elseif t.state == "ready" then plan.obtained, plan.handin = plan.obtained + 1, plan.handin + 1
        elseif t.state == "skipped" then plan.skipped = plan.skipped + 1
        elseif t.state == "after" then plan.after = plan.after + 1
        elseif t.state == "inside" then plan.inside = plan.inside + 1
        elseif t.state == "level" or t.state == "wait" then plan.waiting = plan.waiting + 1 end
        if t.waitsFor and t.state ~= "skipped" and t.state ~= "have" and t.state ~= "ready" then
          local known = false
          for _, o in ipairs(plan.otherRuns) do if o == t.waitsFor then known = true end end
          if not known then plan.otherRuns[#plan.otherRuns + 1] = t.waitsFor end
        end
      end
    end
  end
  -- a key's quest: one of the dungeon's own (Dark Iron Legacy in Blackrock Depths) is in the list above; else its chain
  -- is added beside the dungeon's quests (the Skeleton Key's, for Scholomance), and doesn't count as one of them
  for _, e in ipairs(plan.keys) do
    local kq = e.questId
    if kq and keyOf[kq] then
      for _, t in ipairs(plan.quests) do if t.id == kq then e.quest = t end end
      if not e.quest and forMe(qd(kq)) then
        e.quest = build(kq, qd(kq), e.key, true)
        if e.quest then plan.keyq[#plan.keyq + 1] = e.quest end
      end
    end
  end
  -- obtained last; the others by level
  local RANK = { pickup = 1, ready = 1, wait = 2, level = 3, have = 4, after = 5, inside = 6, skipped = 7 }
  table.sort(plan.quests, function(a, b)
    local ra, rb = RANK[a.state] or 3, RANK[b.state] or 3
    if ra ~= rb then return ra < rb end
    if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
    return a.name < b.name
  end)
  plan.can = plan.total - plan.skipped - plan.after - plan.inside
  -- (ready to run: every quest you can get is in your log and none of them is done yet)
  plan.ready = plan.total > 0 and plan.obtained == plan.can and plan.handin == 0
  return plan
end

-- Each quest's place in the plan's chains (the dungeon's quests in the plan's order, each chain earliest first): the
-- planner (Guide.lua) orders the steps on another continent by it. { [id] = n }
function RG.PrepOrder(plan)
  plan = plan or RG.PrepPlan()
  local out, n = {}, 0
  for _, t in ipairs(RG.PrepTargets(plan)) do
    for _, s in ipairs(t.chain) do
      if not out[s.id] then n = n + 1; out[s.id] = n end
    end
  end
  return out
end
function RG.PrepForget() plans, plansAt = {}, nil end
-- everything the plan walks you through: the dungeon's quests, then the quests of a key it asks for
function RG.PrepTargets(plan)
  plan = plan or RG.PrepPlan()
  if not plan.keyq or #plan.keyq == 0 then return plan.quests end
  local out = {}
  for _, t in ipairs(plan.quests) do out[#out + 1] = t end
  for _, t in ipairs(plan.keyq) do out[#out + 1] = t end
  return out
end
-- what Keys.lua says about one quest of a key's chain ("Take the fragments and 15 gold to Krinkle Goodsteel...")
function RG.PrepKeyAdvice(key, id)
  for _, st in ipairs((key and key.stages and key.stages()) or {}) do
    for _, q in ipairs(st.quests or {}) do if q[1] == id then return q[2] end end
  end
end

-- What the planner may pick in this view (Guide.lua): { full = { [id] = true }  (do and hand in), keep = { [id] = true }
-- (pick up and keep: only its objectives that aren't about the dungeon's mobs), pickups = { { id, name, level, wp } } }
-- plan: another dungeon's RG.PrepPlan (the Ordered Guide's dungeons, DungeonWeave.lua); else the one this view is on
function RG.PrepWork(plan)
  plan = plan or RG.PrepPlan()
  local work = { full = {}, keep = {}, pickups = {}, plan = plan }
  local picked = {}   -- (a quest several chains share is picked up once)
  for _, t in ipairs(RG.PrepTargets(plan)) do
    for _, s in ipairs(t.chain) do
      if (s.state == "have" or s.state == "ready" or s.state == "pickup") and not picked[s.id] then
        picked[s.id] = true
        -- (the dungeon's own quests, and earlier ones done inside a dungeon, are kept, not done; a finished one is handed
        -- in; a key's own quests are done and handed in)
        local inside = not s.target and not t.keyOnly and (s.other ~= nil or needsInside(s.id))
        if (s.target or inside) and s.state ~= "ready" then work.keep[s.id] = true else work.full[s.id] = true end
        if s.state == "pickup" and not s.held then   -- (its item in your bags starts it: nowhere to go)
          local wp = pickupWp(qd(s.id))
          if wp then work.pickups[#work.pickups + 1] = { id = s.id, name = s.name, level = s.level, wp = wp, label = wp[4], drops = s.drops } end
        end
      end
    end
  end
  return work
end

-- Skip a quest and its chain from there (or bring it back)
function RG.PrepSkip(id, on)
  local sk = skips()
  sk[id] = on and true or nil
  RG.PrepForget()
  if RG.RouteChanged then RG.RouteChanged() end
end
function RG.PrepSkipMenu(t, s)
  local e = {}
  local skippedAt
  for _, x in ipairs(t.chain) do if RG.db.prepSkip and RG.db.prepSkip[x.id] then skippedAt = x end end
  if skippedAt then
    e[#e + 1] = { "Bring back " .. skippedAt.name .. " (and its chain)", function() RG.PrepSkip(skippedAt.id, false) end }
  else
    local at = s or t.nextStep or t.chain[1]
    if at then e[#e + 1] = { "Skip " .. at.name .. (at.target and "" or " and the rest of its chain"), function() RG.PrepSkip(at.id, true) end } end
  end
  if RG.ShowMenu then RG.ShowMenu(e, t.name) end
end

-- One line on how it's going, for the tracker's header line and the card when there's nothing left to do now
function RG.PrepSummary(plan)
  plan = plan or RG.PrepPlan()
  if plan.total == 0 then return "Nothing to collect for " .. tostring(plan.name or "this dungeon") end
  if (plan.handin or 0) > 0 then return plan.handin .. " of " .. plan.obtained .. " done: hand " .. (plan.handin == 1 and "it" or "them") .. " in" end
  if plan.ready then return "Ready for " .. plan.name .. "!" end
  return plan.obtained .. " of " .. plan.can .. " in your log"
end

-- With nothing to go and do right now: what the rest waits for ("1 waits for Upper Blackrock Spire.")
function RG.PrepWaitText(plan)
  plan = plan or RG.PrepPlan()
  local runs = plan.otherRuns or {}
  if #runs > 0 then
    local n = 0
    for _, t in ipairs(plan.quests) do if t.waitsFor and t.state ~= "skipped" and t.state ~= "have" and t.state ~= "ready" then n = n + 1 end end
    local rest = plan.waiting - n
    return n .. (n == 1 and " waits for " or " wait for ") .. table.concat(runs, " and ") .. "."
      .. (rest > 0 and (" " .. rest .. (rest == 1 and " waits" or " wait") .. " for a level or an earlier quest.") or "")
  end
  if plan.waiting > 0 then return plan.waiting .. " wait for a level or an earlier quest." end
  return "Nothing to go and do right now."
end

-- Every dungeon by where you stand with it, for the tracker's dungeon menu:
-- { { key, title, fold (folded until you open it), rows = { { name, from, to, plan, left, right, key, now } } }, ... }
-- (right: the words at the right end, for a dungeon whose quests you're collecting how many are in your log of the
-- ones you can get; key: the key you're missing, in a few words; now: how many have something to go and do right now)
-- "handin": some of its quests are done (in the run): hand them in; "collect": your level fits (or one of its quests is
-- in your log) and there are quests still to get; "nokey": every
-- quest you can get before the run is in your log, but you don't have the key that lets you in; "ready": the same, with
-- nothing in the way; "above" / "below": your level is under its first / over its last and it has quests left; "done":
-- nothing left; "none": it has no quests to collect
local MENU_GROUPS = {
  { key = "handin", title = "Quests to hand in" },
  { key = "collect", title = "Quests to collect" },
  { key = "nokey", title = "Ready to run (missing key)" },
  { key = "ready", title = "Ready to run" },
  { key = "above", title = "Above your level", fold = true },
  { key = "below", title = "Below your level, quests left", fold = true },
  { key = "done", title = "Done", fold = true },
  { key = "none", title = "No quests to collect", fold = true },
}
function RG.PrepMenuGroups()
  local lvl = UnitLevel and UnitLevel("player") or 1
  local by, out = {}, {}
  for _, g in ipairs(MENU_GROUPS) do
    local e = { key = g.key, title = g.title, fold = g.fold, rows = {} }
    by[g.key] = e; out[#out + 1] = e
  end
  local function quests(n) return n .. (n == 1 and " quest" or " quests") end
  for _, d in ipairs(RG.PrepDungeons(true)) do
    local row = { name = d.name, from = d.from, to = d.to }
    local g = "none"
    if d.dq and #(d.dq.quests or {}) > 0 then
      local pl = RG.PrepPlan(d.name)
      local first = d.dq.prep or d.from
      row.plan, row.left = pl, pl.total - pl.skipped
      -- the key that lets you in (one that only opens a shortcut keeps nobody out)
      local keyNote
      for _, k in ipairs(pl.keys or {}) do
        if k.key.need == "enter" then
          keyNote = k.key.drop and ("key in " .. k.key.drop.dungeon) or ("key " .. (k.state.short:gsub(" ", "")))
        end
      end
      if row.left == 0 then
        g = "done"
        if pl.skipped > 0 then row.right = pl.skipped .. " skipped" end
      elseif pl.handin > 0 then g, row.now, row.right = "handin", pl.handin, pl.handin .. " to hand in"
      elseif pl.obtained == 0 and lvl < first then g, row.right = "above", quests(row.left)
      elseif pl.obtained == 0 and lvl > d.to then g, row.right = "below", quests(row.left)
      elseif pl.ready then
        g = keyNote and "nokey" or "ready"
        local n = pl.obtained + pl.inside
        row.right, row.key = quests(n > 0 and n or row.left), keyNote
      else
        -- how many of them have something to go and do now: a quest to pick up or hand in, or an earlier one of its
        -- chain that's in your log (the rest wait for a level, or for another dungeon's run)
        local now = 0
        for _, t in ipairs(pl.quests or {}) do
          if t.state ~= "have" and t.state ~= "skipped" and t.state ~= "after" and t.state ~= "inside" then
            for _, s in ipairs(t.chain or {}) do
              if s.state == "pickup" or s.state == "ready" or (s.state == "have" and not s.target and not s.into) then now = now + 1 break end
            end
          end
        end
        g, row.now, row.right, row.key = "collect", now, pl.obtained .. "/" .. pl.can, keyNote
      end
    end
    row.group, row.i = g, #by[g].rows + 1
    by[g].rows[row.i] = row
  end
  -- the ones with something to do now first, the furthest along before the rest
  table.sort(by.collect.rows, function(a, b)
    if (a.now > 0) ~= (b.now > 0) then return a.now > 0 end
    local pa, pb = a.plan.can > 0 and a.plan.obtained / a.plan.can or 0, b.plan.can > 0 and b.plan.obtained / b.plan.can or 0
    if pa ~= pb then return pa > pb end
    return a.i < b.i
  end)
  return out
end

-- More about one of a dungeon's quests, for its tooltip: who gives it and takes it back, its objectives (with your
-- progress when it's in your log, else what the quest data says, with the mobs that drop the item), and where it goes
-- when it's a trip between dungeons (unless the state line already says so). Lines of text, coloured.
local function genEntry(id, dungeon)
  local gen = ((RG.PLAYER_FACTION == "Alliance" and RG.GEN_DUNGEONS_A) or RG.GEN_DUNGEONS or {})[dungeon]
  for _, g in ipairs(gen or {}) do if g.id == id then return g end end
end
function RG.PrepQuestDetail(s, dungeon)
  local out, id = {}, s and s.id
  local d = qd(id)
  if not d then return out end
  local trip = RG.PrepTrip(id, dungeon)
  if not trip then
    local g = genEntry(id, dungeon)
    local giver = (d.s and d.s[4] ~= "" and d.s[4]) or (g and g.at ~= "" and g.at)
    local how = not (d.s and d.s[4] ~= "") and RG.PrepStartHow(d)
    if how and s.state ~= "have" and s.state ~= "ready" then out[#out + 1] = GREY .. how.text .. "|r"
    elseif giver and s.state ~= "have" and s.state ~= "ready" then out[#out + 1] = GREY .. "Given by " .. giver .. "|r" end
    if d.e and d.e[4] and d.e[4] ~= "" then out[#out + 1] = GREY .. "Hand in to " .. d.e[4] .. "|r" end
  end
  for _, o in ipairs(RG.QuestObjectiveWords(id)) do
    out[#out + 1] = (o.done and GREEN or "|cffffffff") .. "- " .. o.text .. (o.prog and ("  " .. o.prog) or "") .. "|r"
  end
  if trip and not s.trip then out[#out + 1] = GREY .. (trip:gsub("^%l", string.upper)) .. ".|r" end
  local note = RG.PrepNote(id)
  for i, h in ipairs((note and note.how) or {}) do out[#out + 1] = GREY .. i .. ". " .. h .. "|r" end
  local bring = RG.PrepBring(id)
  if #bring > 0 then
    out[#out + 1] = GOLD .. "Bring with you:|r"
    for _, b in ipairs(bring) do
      out[#out + 1] = (b.done and GREEN or "|cffffffff") .. "- " .. b.count .. " " .. b.name .. "  " .. b.have .. "/" .. b.count .. "|r" .. GREY .. "  (" .. b.where .. ")|r"
    end
  end
  return out
end

-- how each state reads
RG.PREP_STATE = {
  have = GREEN .. "in your log|r", ready = GOLD .. "hand in|r", pickup = GOLD .. "pick up|r", wait = GREY .. "later|r",
  level = GREY .. "level|r", after = GREY .. "after the run|r", inside = GREY .. "in the run|r", skipped = GREY .. "skipped|r",
}
function RG.PrepStateText(s)
  if s.state == "level" and s.why then return GREY .. s.why:gsub("^at ", "") .. "|r" end
  -- (a quest an earlier one of its chain opens: where it is in the chain, its tooltip says which comes first)
  if s.state == "wait" and s.step and (s.of or 0) > 1 then return GREY .. "step " .. s.step .. "/" .. s.of .. "|r" end
  return RG.PREP_STATE[s.state] or ""
end

-- Every quest of the plan once, one per line, in the order you can do them, for the tracker:
--   1. "now": the ones you can work on now (pick up, do, hand in), in the order the planner takes them (stops: its
--      steps, RG.GuidePlan().stops), so the first is the current step
--      (one whose starting item is in your bags first: s.held)
--   2. "wait": the ones an earlier quest of the list opens, each after the quests it needs
--   3. "level": the ones that wait for a level
--   4. "have": the dungeon's own quests in your log, kept for the run
--   5. "inside": the ones picked up inside the dungeon
--   5b. while you're in a dungeon, the ones of "now" that are outside it: "handin" (done, handed in after the run) and
--      "out" (the rest)
--   6. "after": the ones that come after a quest done inside the dungeon (so after the "inside" ones they may need)
--   "key" (after "now"): a key's quests that wait (for an earlier quest, a level, or a quest done inside a dungeon)
--   "other" (after "key"): a quest of a chain that's done inside another dungeon, in your log (or picked up in there)
-- { { s = step, t = the target it's for, g = group above, stop = { stop, item } (its first step in the plan, or nil),
--     before = { earlier quest ids still to do } }, ... }, skipped (how many quests are skipped)
local GROUP_RANK = { now = 1, key = 1.5, other = 1.7, wait = 2, level = 3, have = 4, inside = 5, handin = 5.3, out = 5.6, after = 6 }
function RG.PrepList(plan, stops, work)
  plan = plan or RG.PrepPlan()
  work = work or RG.PrepWork()
  -- every quest of every chain once, with the target it's for (the first that needs it)
  local nodes, all = {}, {}
  for _, t in ipairs(RG.PrepTargets(plan)) do
    for _, s in ipairs(t.chain) do
      if not nodes[s.id] then nodes[s.id] = { s = s, t = t }; all[#all + 1] = nodes[s.id] end
    end
  end
  -- its first step in the plan
  local at, first = {}, {}
  for i, st in ipairs(stops or {}) do
    for _, it in ipairs(st.items or {}) do
      if it.id and not at[it.id] then at[it.id], first[it.id] = i, { stop = st, item = it } end
    end
  end
  local inRun, runName = false, nil
  if IsInInstance then local inst, kind = IsInInstance(); inRun = inst and (kind == "party" or kind == "raid") or false end
  if inRun then runName = GetInstanceInfo and (GetInstanceInfo()) or nil end
  local rows, skipped = {}, 0
  for _, nd in ipairs(all) do
    local s = nd.s
    local kept = s.target or s.keep or work.keep[s.id]
    local g
    -- (a key's own quests, skipped, aren't counted: the key's line says so and brings them back)
    if s.state == "skipped" then if not nd.t.keyOnly then skipped = skipped + 1 end
    elseif s.held then g = "now"
    elseif at[s.id] then g = "now"
    elseif s.state == "pickup" or s.state == "ready" or (s.state == "have" and not kept) then g = "now"
    elseif s.other and (s.state == "have" or s.state == "inside") then g = "other"
    elseif s.state == "have" then g = "have"
    elseif s.key then g = "key"
    else g = GROUP_RANK[s.state] and s.state or "wait" end
    -- (in the run, what's outside waits for the end of it; one handed in to somebody inside, or nobody knows where, stays)
    if g == "now" and inRun and not s.held then
      if s.state ~= "ready" then g = "out"
      else
        local e = (qd(s.id) or {}).e
        local ez = e and e[1] and RG.MapZone and RG.MapZone(e[1])
        if ez and ez ~= runName then g = "handin" end
      end
    end
    if g then
      nd.g, nd.stop = g, first[s.id]
      nd.before = {}
      for _, p in ipairs(s.pre or {}) do if nodes[p] and nodes[p].s.state ~= "skipped" then nd.before[#nd.before + 1] = p end end
      rows[#rows + 1] = nd
    end
  end
  -- (how many quests of the list come before it; and the place of the latest quest it waits on that you can do now)
  local depth, anchor = {}, {}
  local function dep(id, guard)
    if depth[id] then return depth[id] end
    if guard > 30 then return 0 end
    local d = 0
    for _, p in ipairs(nodes[id] and nodes[id].before or {}) do d = math.max(d, dep(p, guard + 1) + 1) end
    depth[id] = d
    return d
  end
  local function anc(id, guard)
    if anchor[id] then return anchor[id] end
    local nd = nodes[id]
    if not nd or guard > 30 then return 9999 end
    local a
    if nd.g == "now" and nd.s.held then a = 0
    elseif nd.g == "now" or nd.g == "handin" or nd.g == "out" then a = at[id] or (500 + (nd.s.level or 0))
    else
      for _, p in ipairs(nd.before or {}) do
        local v = anc(p, guard + 1)
        if not a or v > a then a = v end
      end
      a = a or (5000 + (nd.s.level or 0))
    end
    anchor[id] = a
    return a
  end
  for _, nd in ipairs(rows) do nd.depth, nd.anchor = dep(nd.s.id, 0), anc(nd.s.id, 0) end
  table.sort(rows, function(a, b)
    local ra, rb = GROUP_RANK[a.g], GROUP_RANK[b.g]
    if ra ~= rb then return ra < rb end
    if a.anchor ~= b.anchor then return a.anchor < b.anchor end
    if a.depth ~= b.depth then return a.depth < b.depth end
    if (a.s.level or 0) ~= (b.s.level or 0) then return (a.s.level or 0) < (b.s.level or 0) end
    return a.s.name < b.s.name
  end)
  return rows, skipped
end

-- What a quest of the list says on the right: the next thing to do for it ("pick up", "3/6", "hand in"), else how it stands
function RG.PrepRowAction(nd)
  local s = nd.s
  if s.held then return GOLD .. "start it|r" end
  if nd.g == "now" or nd.g == "handin" or nd.g == "out" then
    local it = nd.stop and nd.stop.item
    local act = it and it.act or (s.state == "pickup" and "pickup") or (s.state == "ready" and "turnin") or "doing"
    -- (where, when the zone's name doesn't say: a camp by the dungeon, or the cave before its portal)
    local wp = nd.stop and nd.stop.stop and nd.stop.stop.wp
    local out = RG.DUNGEON_OUTSIDE[s.id]
    local place = (act == "pickup" or act == "turnin") and wp and RG.PREP_GIVER_PLACE[wp[4] or ""]
      or ((act == "doing" or (act == "pickup" and s.drops)) and type(out) == "table" and out.at) or nil
    local at = place and (GREY .. " · " .. place .. "|r") or ""
    if act == "pickup" then return GOLD .. (s.drops and "loot it|r" or "pick up|r") .. at end
    if act == "turnin" then return GOLD .. "hand in|r" .. at end
    if it and it.need and it.need > 0 then return GOLD .. (it.have or 0) .. "/" .. it.need .. "|r" .. at end
    return GOLD .. "to do|r" .. at
  end
  if nd.g == "have" then return GREEN .. "in your log|r" end
  return RG.PrepStateText(s)
end

-- The quest to go and do for a quest of the list: itself when it has a step in the plan, else the first quest it waits
-- on that has one (the row, or nil)
function RG.PrepRowGoal(nd, rows)
  if nd.stop then return nd end
  local byId = {}
  for _, r in ipairs(rows or {}) do byId[r.s.id] = r end
  local best
  local seen = {}
  local function walk(id, guard)
    if seen[id] or guard > 30 then return end
    seen[id] = true
    local r = byId[id]
    if not r then return end
    if r.stop then
      if not best or (r.anchor or 9999) < (best.anchor or 9999) then best = r end
      return
    end
    for _, p in ipairs(r.before or {}) do walk(p, guard + 1) end
  end
  for _, p in ipairs(nd.before or {}) do walk(p, 0) end
  return best
end

-- What a step of the trip says: "Pick up Commander Gor'shak", "Kill Overmaster Pyron 0/1", "Hand in Disharmony of Flame"
function RG.PrepStepText(it, keep)
  if it.act == "turnin" then return "Hand in " .. tostring(it.title) end
  if it.act == "pickup" then
    -- (one from a mob's drop or an object: "Loot Shadumbra's Head from Shadumbra", Guide.lua's RG.PickupText)
    return ((RG.PickupText and RG.PickupText(it)) or ("Pick up " .. tostring(it.title))) .. (keep and keep[it.id] and (GREY .. "  · keep|r") or "")
  end
  local verb = ({ k = "Kill", t = "Talk to", i = "Collect", o = "Use" })[it.okind or ""] or "Do"
  if it.okind == "e" then verb = nil end   -- (an event or a place: its words already say what to do)
  local label = tostring(it.label or it.title)
  -- (the game counts a ritual done or someone met as a creature, "Warding Ritual performed": a name ends in a
  -- capitalised word, so one that ends in a lower-case word is the game's own description, shown as it is; as
  -- RG.ObjectiveLine does for the card)
  if it.okind == "k" and it.label and label:match("%s%l[%l%-']*$") then verb = nil end
  -- (an object's words as what you do with it, "Bury Samuel's Remains": RG.ObjectDeed)
  local deed = it.okind == "o" and RG.ObjectDeed and RG.ObjectDeed(label)
  if deed then verb, label = nil, deed end
  -- (a creature you do something else to than kill, its row in the quest data: "Use Executor's Motivator on
  -- Deathguard 1/5", not "Kill ? 1/5"; RG.ObjectiveLine)
  local row = it.okind == "k" and it.label and RG.ObjectiveRow and RG.ObjectiveRow(it.id, it.label, "k")
  local own = it.okind == "k" and RG.OBJ_VERB and RG.OBJ_VERB[label]
  if own then verb = own elseif row and row.w then verb, label = nil, RG.ObjectDeed(row.w) or row.w elseif row and row.v then verb = row.v end
  return (verb and (verb .. " ") or "") .. label .. ((it.need and it.need > 0) and ("  " .. (it.have or 0) .. "/" .. it.need) or "")
end
