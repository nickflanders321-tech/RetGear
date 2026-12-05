-- Waypath+ quest chains on the way to a piece of gear: what to do now, and the arrow there (the user's ask, 2026-12-04,
-- going for Tier 0.5: "The left click should be leading you to the quest. If these quests have to be completed in
-- certain orders then this should be guiding you through it appropriately"; of the options shown, they picked the
-- pieces in the order the chain hands them out, and every objective guided).
--   * RG.GearQuestId(g): the quest that gives a gear list entry's piece, as WoW Forever's own quest data has it. WoW
--     Forever made Tier 0.5's four hand-ins (An Earnest Proposition, Just Compensation, Anthion's Parting Words, Saving
--     the Best for Last) again under new IDs, given by a new Mokvar and Deliana; an entry still naming the old one is
--     found by the quest's name, the one you can take.
--   * RG.QuestNow(id): what to do now for one quest. Not in your log: pick it up (its giver). In your log: the first
--     objective left (its nearest spot; inside a dungeon, the dungeon's entrance; a piece of gear it wants, a Tier 0
--     piece say, where that comes from; something it has you bring that nothing drops, the Auction House or the vendor
--     that sells it), then hand it in (whoever takes it).
--   * RG.QuestFirst(id): the quest to do now on the way to one you can't take yet: the quests it needs, walked back to
--     the first you can take.
--   * RG.GearQuestStep(e, qid, inLog, open): a gear errand (GearTrack.lua) whose piece a quest gives names the quest to
--     do now on its line ("Quest 3 of 29 · The Ectoplasmic Distiller" on Tier 0.5's chain, "Chain · Disharmony of Flame"
--     before one you can't take yet, "Quest · <its title>" in your log); what to do for it is the card's line and the
--     tooltip's, and the arrow goes there.
--   * RG.GearChainArrange(list, goal): going for Tier 0.5, the tracker's pieces in the order its 29-quest chain hands
--     them out. The first names the chain's quest to do now (the card above it says what to do for it); the others
--     which quest of the chain gives them. A click on any of them is the arrow to the chain's next step.
local _, RG = ...
local GOLD, GREY = RG.COLORS.GOLD, RG.COLORS.GREY

local function Q() return RG.QDATA or {} end
local function mine(d) return d ~= nil and (not RG.QuestForMe or RG.QuestForMe(d)) end
local function done(id) return RG.QuestDone and RG.QuestDone(id) or false end
local function inLog(d, id)
  if not (RG.InLog and d) then return false end
  local ok, r = pcall(RG.InLog, d.n, id)
  return ok and r or false
end
local function wpOf(p, label)
  if not (p and p[1]) then return nil end
  return { p[1], p[2], p[3], (p[4] and p[4] ~= "") and p[4] or label }
end
local function zoneOf(wp)
  local info = wp and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(wp[1])
  return info and info.name or nil
end

-- ---------------------------------------------------------------------------
-- The quest that gives a piece
-- ---------------------------------------------------------------------------
local byName
local function questNamed(name)
  if not byName then
    byName = {}
    for id, d in pairs(Q()) do
      if d.n then
        local l = byName[d.n]
        if not l then l = {}; byName[d.n] = l end
        l[#l + 1] = id
      end
    end
  end
  -- (one you can take; of two, the newer: WoW Forever's own)
  local best
  for _, id in ipairs(byName[name] or {}) do
    if mine(Q()[id]) and (not best or id > best) then best = id end
  end
  return best
end
function RG.GearQuestId(g)
  if not g then return nil end
  local q = g.q
  if q and Q()[q] then return q end
  if g.how ~= "Quest" then return q end
  local title = ((g.src or ""):gsub("%s*%(.-%)$", ""))
  if title == "" then return q end
  return questNamed(title) or q
end

-- ---------------------------------------------------------------------------
-- Where things are: a dungeon's entrance, a piece of gear's source
-- ---------------------------------------------------------------------------
-- a dungeon's entrance, by any of the names the lists use ("Lower Blackrock Spire", "Stratholme Undead", "Dire Maul")
local function entrance(name)
  local w = RG.WAYPOINTS and RG.WAYPOINTS.dungeons
  if not (w and name and name ~= "") then return nil end
  if w[name] then return w[name], name end
  -- (the longest entrance name the dungeon's name starts with: "Stratholme" for "Stratholme Undead")
  local best
  for k in pairs(w) do
    if name:find(k, 1, true) == 1 and (not best or #k > #best) then best = k end
  end
  if best then return w[best], best end
  for k in pairs(w) do
    if k:find(name, 1, true) and (not best or #k < #best) then best = k end
  end
  if best then return w[best], best end
end
-- what Tier 0.5's chain wants that no dungeon list has: the ghosts the Brazier of Beckoning summons, and the Blackrock
-- Bracers of Final Preparations (warcraft.wiki.gg: Mor Grayhoof in Lower Blackrock Spire, War Master Voone's chamber;
-- Isalien in Dire Maul East, Alzzin the Wildshaper's hall; Jarien and Sothos in Stratholme's Scarlet Bastion; Blackrock
-- Bracers from the orcs of Upper Blackrock Spire)
local SUMMONED = { ["Mor Grayhoof"] = "Lower Blackrock Spire", ["Isalien"] = "Dire Maul East", ["Jarien"] = "Stratholme Living",
  ["Sothos"] = "Stratholme Living", ["Blackrock Bracer"] = "Upper Blackrock Spire" }
-- the dungeon a creature is in: one above, a boss of a dungeon page (DungeonData.lua), else a creature of a dungeon's
-- card pack (ArcadeDungeons.lua: its bosses and elites)
local mobDun
local function dungeonOfMobs(names)
  if not mobDun then
    mobDun = {}
    for n, dname in pairs(SUMMONED) do mobDun[n] = dname end
    for dname, d in pairs(RG.DUNGEON_DATA or {}) do
      for _, b in ipairs(d.b or {}) do if b[1] and not mobDun[b[1]] then mobDun[b[1]] = dname end end
    end
    for n, dname in pairs(RG.ARCADE_DUNGEON_OF or {}) do if not mobDun[n] then mobDun[n] = dname end end
  end
  for _, n in ipairs(names or {}) do
    if mobDun[n] then return mobDun[n] end
  end
end
-- the dungeon a quest is done in, by the dungeon quest lists (your side's: an Alliance character has only
-- RG.GEN_DUNGEONS_A, Profile.lua drops the other, so Jail Break! wasn't found in Blackrock Depths)
local questDun
local function dungeonOfQuest(id)
  if not questDun then
    questDun = {}
    for dname, list in pairs((RG.PLAYER_FACTION == "Alliance" and RG.GEN_DUNGEONS_A) or RG.GEN_DUNGEONS or {}) do
      for _, q in ipairs(list) do if q.id and not questDun[q.id] then questDun[q.id] = dname end end
    end
    for dname, dq in pairs(RG.DUNGEON_QUESTS or {}) do
      for _, l in ipairs({ dq.quests or {}, dq.extra or {} }) do
        for _, q in ipairs(l) do if q.id and not questDun[q.id] then questDun[q.id] = dname end end
      end
    end
  end
  return questDun[id]
end
-- Quest givers and takers who stand inside a dungeon, where the quest data has no place for them. Tier 0.5's
-- (warcraft.wiki.gg: Falrin Treeshaper is in the Athenaeum, Dire Maul West's library; Lord Valthalak is summoned in Upper
-- Blackrock Spire and his spirit takes Mea Culpa and gives Return to Bodley; Ysida Harmon is in Stratholme, freed on the
-- Baron's timed run), and Marshal Windsor's in the Alliance's Onyxia attunement (QuestieDB's WoW Forever data, as
-- tools/harness/starters.sh dumps it: he is NPC 9023, in Blackrock Depths; A Crumpled Up Note starts from an item its
-- mobs drop). s: who gives it, e: who takes
-- it; sw, ew: their names, when the words should say who.
local INSIDE = {
  [8945] = { e = "Stratholme Undead" },                       -- Dead Man's Plea, to Ysida Harmon
  [8946] = { s = "Stratholme Undead" },                       -- Proof of Life, from her
  [8948] = { e = "Dire Maul West" },                          -- Anthion's Old Friend, to Falrin Treeshaper
  [8949] = { s = "Dire Maul West", e = "Dire Maul West" },    -- Falrin's Vendetta
  [8950] = { s = "Dire Maul West", e = "Dire Maul West" },    -- The Instigator's Enchantment
  [9015] = { s = "Dire Maul West" },                          -- The Challenge, from Falrin
  [8995] = { e = "Upper Blackrock Spire" },                   -- Mea Culpa, Lord Valthalak, to his spirit
  [8996] = { s = "Upper Blackrock Spire" },                   -- Return to Bodley, from his spirit
  [4241] = { e = "Blackrock Depths", ew = "Marshal Windsor" },                                         -- Marshal Windsor
  [4242] = { s = "Blackrock Depths", sw = "Marshal Windsor" },                                         -- Abandoned Hope
  [4264] = { s = "Blackrock Depths", e = "Blackrock Depths", ew = "Marshal Windsor" },                 -- A Crumpled Up Note
  [4282] = { s = "Blackrock Depths", e = "Blackrock Depths", sw = "Marshal Windsor", ew = "Marshal Windsor" }, -- A Shred of Hope
  [4322] = { s = "Blackrock Depths", sw = "Marshal Windsor" },                                         -- Jail Break!
}
-- where a quest's giver (which = "s") or taker ("e") stands when the quest data has no place for them: inside a dungeon
-- (its entrance; the words say who, when that's known: "Marshal Windsor, Blackrock Depths"), else where Questie says.
-- Returns wp, words, and who stands there when that's known.
local function npcPlace(id, which)
  local inside = INSIDE[id]
  local wp, k = entrance(inside and inside[which])
  if wp then
    local who = inside[which .. "w"]
    return wp, who and (who .. ", " .. k) or k, who
  end
  wp, k = entrance(dungeonOfQuest(id))
  if wp then return wp, k end
  local qw = RG.QuestieWaypoint and RG.QuestieWaypoint(id, which == "s" and "start" or "finish")
  if qw then return qw, qw[4] end
end
--- where a quest starts (which = "s") or ends ("e") when its data has no place: wp, words (Attunement.lua's chains)
RG.QuestNpcPlace = npcPlace
-- where a piece of gear comes from: { wp, words } (its dungeon's entrance, the nearest Auction House, a vendor...)
local function gearPlace(itemId)
  local g = itemId and RG.ItemSourceEntry and RG.ItemSourceEntry(itemId)
  if not g then return nil end
  local zone = (g.zone and g.zone ~= "") and g.zone or nil
  if g.how == "Dungeon" or g.how == "Chest" then
    local wp = entrance(zone)
    return wp, ((g.src and g.src ~= "" and g.src ~= zone) and (g.src .. ", " .. tostring(zone)) or tostring(zone))
  end
  if g.how == "BoE" or g.how == "AH" then
    return RG.GearNearestAH and RG.GearNearestAH() or nil, "the Auction House"
  end
  local wp = RG.WaypointForText and RG.WaypointForText(g.src or "") or nil
  return wp, (RG.GearSourceText and RG.GearSourceText(g)) or tostring(g.src or "")
end
-- a piece of gear a quest asks for, by its name (an objective the quest data has no item for: Magister's Mantle for
-- Anthion's Parting Words): your class's Tier 0 set
local function tier0Named(name)
  for _, s in ipairs(RG.TierList and RG.TierList() or {}) do
    if s.tier == "Tier 0" then
      for _, id in ipairs(s.ids or {}) do
        local g = RG.ItemSourceEntry and RG.ItemSourceEntry(id)
        if (g and g.name == name) or (RG.ItemInfo and RG.ItemInfo(id) == name) then return id end
      end
    end
  end
end

-- ---------------------------------------------------------------------------
-- What to do now for a quest
-- ---------------------------------------------------------------------------
-- (the quests that name a quest as the next one: Anthion's Parting Words for Bodley's Unfortunate Fate, whose own list of
-- earlier quests has only the Alliance's)
local prevOf
local function prevs(id)
  if not prevOf then
    prevOf = {}
    for qid, d in pairs(Q()) do
      if d.nx then
        local l = prevOf[d.nx]
        if not l then l = {}; prevOf[d.nx] = l end
        l[#l + 1] = qid
      end
    end
  end
  return prevOf[id] or {}
end
-- the quest before one, yours (the one it names, else one naming it as next)
local function before(id, d)
  for _, p in ipairs(d.ps or {}) do if mine(Q()[p]) then return p end end
  for _, p in ipairs(d.pg or {}) do if mine(Q()[p]) then return p end end
  for _, p in ipairs(prevs(id)) do if mine(Q()[p]) then return p end end
end
-- the nearest spot of one objective of a quest in your log (one on another continent when there's none on yours)
local function spotFor(title, label)
  local c, px, py
  if RG.PlayerWorld then c, px, py = RG.PlayerWorld() end
  local best, bestD, any
  for _, s in ipairs(RG.QuestSpots and RG.QuestSpots() or {}) do
    if not s.turnin and s.quest == title and s.label == label and s.wp then
      any = any or s.wp
      if c and px and RG.ToWorld then
        local c2, x, y = RG.ToWorld(s.wp[1], s.wp[2], s.wp[3])
        if c2 == c and x then
          local dd = (x - px) ^ 2 + (y - py) ^ 2
          if not bestD or dd < bestD then best, bestD = s.wp, dd end
        end
      end
    end
  end
  return best or any
end
-- What a quest has you bring that nothing drops (Objectives.lua's br: The Ectoplasmic Distiller's Delicate Arcanite
-- Converter, 4 Greater Eternal Essence and 10 Stonescale Oil). The game lists each as an objective of its own, with no
-- spot in the quest data: the arrow went to whoever takes the quest in (Mux in Gadgetzan, seen 2026-12-05). The entry
-- for an objective's item, by its name; while names are still loading, the first of those you don't have enough of.
local function bringFor(d, label)
  local guess
  for _, b in ipairs(d and d.br or {}) do
    local name = RG.ItemInfo and RG.ItemInfo(b[1])
    if name == label then return b end
    if not name then
      if RG.RequestItem then RG.RequestItem(b[1]) end
      if not guess and (RG.ItemCount and RG.ItemCount(b[1]) or 0) < (b[2] or 1) then guess = b end
    end
  end
  return guess
end
-- where to buy it: the nearest vendor that sells it to your side, else the nearest Auction House (the guide's own trip
-- planner does the same: Guide.lua). Returns wp, words, and whether it's a vendor.
local function buyPlace(d, item)
  local fac = ((UnitFactionGroup and UnitFactionGroup("player")) or ""):sub(1, 1)
  local best, bestD
  for _, b in ipairs(d.br or {}) do
    if b[1] == item and b[3] == "v" and b[4] and (fac == "" or tostring(b[8] or "AH"):find(fac, 1, true)) then
      local wp = { b[4], b[5], b[6], b[7] }
      local dd = RG.YardsTo and RG.YardsTo(wp)
      if not best or (dd and (not bestD or dd < bestD)) then best, bestD = wp, dd end
    end
  end
  if best then return best, best[4], true end
  local ah = RG.GearNearestAH and RG.GearNearestAH()
  if ah then return ah, "the Auction House", false end
end
--- { id, name, verb ("Pick up", "Hand in", an objective's own: "Collect", "Kill"...; "Get" for a piece of gear it
--- wants; "Buy" for something it has you bring that nothing drops), what (the words after the verb), prog, wp, where
--- (who or where, for the tooltips), buy ("ah" or "vendor", with Buy), inLog, lines (its objectives, in your log),
--- level (the level you can take it at, when that's above yours) }, or nil
function RG.QuestNow(id)
  local d = Q()[id]
  if not d then return nil end
  local out = { id = id, name = d.n or "?" }
  local here = inLog(d, id)
  out.inLog = here
  if not here then
    out.verb, out.what = "Pick up", out.name
    local lvl = UnitLevel and UnitLevel("player") or 1
    if (d.r or 1) > lvl then out.level = d.r end
    if d.s then
      out.wp, out.where = wpOf(d.s, out.name), d.s[4]
    elseif d.si and d.si[4] and d.si[4][1] then
      -- (it starts from an object or an item: where that is)
      out.wp, out.where = wpOf(d.si[4][1], d.si[2] or out.name), d.si[2]
    else
      -- (its giver stands inside a dungeon; else where the quest before it was handed in)
      out.wp, out.where = npcPlace(id, "s")
      if not out.wp then
        local p = before(id, d)
        local pd = p and Q()[p]
        if pd and pd.e then out.wp, out.where = wpOf(pd.e, pd.n), pd.e[4]
        elseif p then out.wp, out.where = npcPlace(p, "e") end
      end
    end
    return out
  end
  local lines = RG.QuestObjectiveLines and RG.QuestObjectiveLines(id) or {}
  out.lines = lines
  local complete = C_QuestLog and C_QuestLog.IsComplete and C_QuestLog.IsComplete(id)
  local left
  if not complete then for _, l in ipairs(lines) do if not l.done then left = l break end end end
  if not left then
    out.verb, out.what = "Hand in", out.name
    if d.e then out.wp, out.where = wpOf(d.e, out.name), d.e[4]
    else out.wp, out.where = npcPlace(id, "e") end
    return out
  end
  -- the first objective left: "Collect 15 Silithus Venom Samples" -> Collect, 15 Silithus Venom Samples
  local v, rest = tostring(left.text or ""):match("^(%S+)%s+(.+)$")
  if left.okind == "e" or not v or left.text == left.label then v, rest = "Do", tostring(left.text or "") end
  out.verb, out.what, out.prog = v, rest, left.prog
  local data
  for _, o in ipairs(d.o or {}) do if o[2] == left.label then data = o break end end
  -- a piece of gear it wants (a Tier 0 piece for a Tier 0.5 hand-in): where that comes from
  local item = data and data[1] == "i" and data[6] or nil
  if not item and left.okind == "i" then item = tier0Named(left.label) end
  if item and RG.ItemSourceEntry and RG.ItemSourceEntry(item) then
    local wp, words = gearPlace(item)
    if wp then
      out.verb, out.what, out.prog, out.wp, out.where, out.gear = "Get", left.label, nil, wp, words, item
      return out
    end
  end
  -- something it has you bring that nothing drops: where to buy it
  if not data and left.okind == "i" then
    local b = bringFor(d, left.label)
    local wp, words, vendor
    if b then wp, words, vendor = buyPlace(d, b[1]) end
    if wp then
      out.verb, out.wp, out.where, out.buy = "Buy", wp, words, vendor and "vendor" or "ah"
      return out
    end
  end
  -- its nearest spot
  local wp = spotFor(out.name, left.label)
  if not wp and data and data[4] and data[4][1] then wp = wpOf(data[4][1], left.label) end
  if wp then
    out.wp, out.where = wp, zoneOf(wp)
    return out
  end
  -- inside a dungeon: its entrance (the dungeon of what it names or its creatures, else of the quest)
  local dwp, dn = entrance(SUMMONED[left.label] or dungeonOfMobs(data and data[3]))
  if not dwp then dwp, dn = entrance(dungeonOfQuest(id)) end
  if dwp then out.wp, out.where = dwp, dn return out end
  -- nothing known: whoever takes the quest in
  if d.e then out.wp, out.where = wpOf(d.e, out.name), d.e[4]
  else out.wp, out.where = npcPlace(id, "e") end
  return out
end
-- the words for it: "Pick up The Ectoplasmic Distiller from Mux Manascrambler, Tanaris", "Buy Delicate Arcanite
-- Converter  0/1 at the Auction House, Tanaris" (an event's own words say what to do: "Ysida Freed", not "Do Ysida Freed")
local function nowWords(now)
  if not now then return "" end
  local where = now.where and tostring(now.where) or nil
  local zone = now.wp and zoneOf(now.wp)
  local at = ""
  if where then
    at = ((now.verb == "Pick up" and " from ") or (now.verb == "Hand in" and " to ") or (now.buy == "vendor" and " from ") or
      (now.buy and " at ") or ", ") .. where
  end
  if zone and zone ~= where then at = at .. ", " .. zone end
  return (now.verb == "Do" and "" or (now.verb .. " ")) .. tostring(now.what) .. (now.prog and ("  " .. now.prog) or "") .. at ..
    (now.level and (" (at level " .. now.level .. ")") or "")
end
RG.QuestNowWords = nowWords

-- ---------------------------------------------------------------------------
-- The quest to do first
-- ---------------------------------------------------------------------------
--- the quest to do now on the way to quest id, and how many quests after it id comes (0: id itself). nil when id is done
--- or unknown.
function RG.QuestFirst(id)
  local seen = {}
  local function walk(q, depth)
    if depth > 60 or seen[q] then return nil end
    seen[q] = true
    local d = Q()[q]
    if not d or done(q) then return nil end
    if inLog(d, q) then return q, depth end
    -- every quest of a group first
    for _, p in ipairs(d.pg or {}) do
      if not done(p) and mine(Q()[p]) then
        local s, n = walk(p, depth + 1)
        if s then return s, n end
      end
    end
    -- one of these (yours: a chain that splits by class); the quests naming it as next when none of these is yours
    local any, cands = false, {}
    for _, p in ipairs(d.ps or {}) do
      if done(p) then any = true end
      if mine(Q()[p]) then cands[#cands + 1] = p end
    end
    if d.ps and #cands == 0 then
      for _, p in ipairs(prevs(q)) do
        if done(p) then any = true end
        if mine(Q()[p]) then cands[#cands + 1] = p end
      end
    end
    if not any then
      table.sort(cands)
      for _, p in ipairs(cands) do
        local s, n = walk(p, depth + 1)
        if s then return s, n end
      end
    end
    return q, depth
  end
  return walk(id, 0)
end

-- ---------------------------------------------------------------------------
-- Tier 0.5's hand-ins
-- ---------------------------------------------------------------------------
-- the four hand-ins, by the slots of the pieces each gives (WoW Forever's own quest texts: "bring them along with a set of
-- Magister's Bindings", "Bring a Magister's Belt and a set of Magister's Gloves", "Return ... with a set of Magister's
-- Boots, Magister's Leggings and Magister's Mantle", "Give Mokvar your Magister's Crown and Magister's Robes")
local HAND_IN = { [9] = "An Earnest Proposition", [10] = "Just Compensation", [6] = "Just Compensation",
  [8] = "Anthion's Parting Words", [7] = "Anthion's Parting Words", [3] = "Anthion's Parting Words",
  [1] = "Saving the Best for Last", [5] = "Saving the Best for Last" }
local function chainIndex(ch, qid)
  for i, id in ipairs(ch.ids or {}) do if id == qid then return i end end
end
local function chainIndexNamed(ch, name)
  for i, id in ipairs(ch.ids or {}) do
    local d = Q()[id]
    if d and d.n == name then return i, id end
  end
end
-- your class's Tier 0 piece for a slot (the one a hand-in takes for that slot's Tier 0.5 piece)
local function tier0For(slot)
  for _, s in ipairs(RG.TierList and RG.TierList() or {}) do
    if s.tier == "Tier 0" then
      for _, id in ipairs(s.ids or {}) do
        if (RG.GoalSlotsFor and RG.GoalSlotsFor(id) or {})[1] == slot then return id end
      end
    end
  end
end
local function itemName(id)
  local g = RG.ItemSourceEntry and RG.ItemSourceEntry(id)
  return (RG.ItemInfo and RG.ItemInfo(id)) or (g and g.name) or ("item " .. tostring(id))
end
local function have(id) return RG.OwnState and RG.OwnState(id) ~= nil end
-- the Tier 0 pieces a hand-in takes that you don't have (worn, in your bags or bank), by name
local function tier0Missing(name)
  local out = {}
  for _, slot in ipairs(RG.GOAL_SLOTS or {}) do
    if HAND_IN[slot] == name then
      local id = tier0For(slot)
      if id and not have(id) then out[#out + 1] = itemName(id) end
    end
  end
  return out
end

-- ---------------------------------------------------------------------------
-- A gear errand's quest (GearTrack.lua's errands)
-- ---------------------------------------------------------------------------
-- Its line names the quest to do now; the card above says what to do for it. (The user's pick, 2026-12-05: going for
-- Pre-raid, five Tier 0.5 pieces all read "Collect · Delicate Arcanite Converter 0/1", the first objective of the
-- chain's quest 3, without saying which quest, and a click pointed at whoever takes it in. Of the options shown they
-- picked the quest to do now on every line, which quest gives the piece in the tooltip, the card keeping the step.)
local function joinNames(l)
  if #l <= 1 then return l[1] or "" end
  return table.concat(l, ", ", 1, #l - 1) .. " and " .. l[#l]
end
local function whatOf(now) return tostring(now.what) .. (now.prog and ("  " .. now.prog) or "") end
-- the quest's objectives in your log, each with how far along you are (for a tooltip)
local function objectiveLines(now, out)
  for _, l in ipairs(now and now.lines or {}) do
    out[#out + 1] = (l.done and "|cff7dc98a" or "|cffd9ccb3") .. tostring(l.text) .. (l.prog and ("  " .. l.prog) or "") .. "|r"
  end
  return out
end
-- the errand names the quest to do now (label: "Quest", "Quest 3 of 29", "Chain"); what to do for it is the card's line
-- (e.step) and the tooltip's ("Now: ..."), and the arrow goes there
local function doNow(e, label, now)
  e.verb, e.place = label, tostring(now.name)
  e.step = { verb = now.verb, what = whatOf(now) }
  e.how, e.tipVerb, e.wp, e.extra = nowWords(now), "Now:", now.wp, nil
end
-- a piece of the chain whose quest you handed in already, and the piece isn't yours (sold, say): whoever starts the
-- chain, Mokvar or Deliana, sells each spec's version
local function handedIn(e, ch, hname)
  local vd = ch.ids and Q()[ch.ids[1]]
  local who = vd and vd.s and vd.s[4] or "Mokvar or Deliana"
  e.chip, e.note, e.extra, e.status, e.more, e.step, e.tipVerb = nil, nil, nil, nil, nil, nil, nil
  e.verb, e.place = "Handed in", hname
  e.how = "you handed in " .. hname .. " already: " .. who .. " sells each spec's version of the set's pieces"
  e.wp = vd and wpOf(vd.s, who) or nil
end
-- the tooltip's words on the chain: its quest now and that quest's objectives, then which quest gives the piece (and
-- the Tier 0 piece it takes for it)
local function chainMore(ch, now, hname, at, slot)
  local more = { GOLD .. "Tier 0.5 chain, quest " .. (ch.done + 1) .. " of " .. ch.total .. ":|r " .. tostring(now.name) }
  if #(now.lines or {}) > 1 then objectiveLines(now, more) end
  local t0 = slot and tier0For(slot)
  more[#more + 1] = GREY .. hname .. " (quest " .. at .. ") gives this piece" .. (t0 and (" for your " .. itemName(t0) ..
    (have(t0) and "" or ", which you don't have yet")) or "") .. ".|r"
  return table.concat(more, "\n")
end

--- a quest errand (GearTrack.lua's describe has said "Quest" for one in your log, "Pick up" for one you can take, or
--- "Chain" for one you can't yet): the quest to do now, numbered on Tier 0.5's chain. Sets e.verb and e.place (its
--- line), e.step (the card's line), e.how and e.tipVerb (the tooltip's), e.wp; on a chain also e.chip (the card's
--- label), e.note (the card's line under the item) and e.more (the tooltip's).
function RG.GearQuestStep(e, qid, inLog, open)
  if not (e and qid) then return end
  local title = ((e.items and e.items[1] and e.items[1].g and e.items[1].g.src) or ""):gsub("%s*%(.-%)$", "")
  if title == "" then title = Q()[qid] and Q()[qid].n or "?" end
  -- Tier 0.5's chain: numbered as the Tier Sets page numbers it, whichever of its quests gives the piece
  local ch = RG.T05Chain and RG.T05Chain()
  local at = ch and chainIndex(ch, qid)
  if at then
    local hname = Q()[qid] and Q()[qid].n or title
    local cur = ch.done + 1
    if at < cur or not ch.next then handedIn(e, ch, hname) return end
    local now = RG.QuestNow(ch.next.id)
    if not now then return end
    doNow(e, "Quest " .. cur .. " of " .. ch.total, now)
    e.chip = e.verb
    if at == cur then
      local miss = tier0Missing(hname)
      e.note = #miss > 0 and ("Bring " .. joinNames(miss)) or nil
    else
      e.note = "Then " .. hname .. ", quest " .. at .. " of " .. ch.total
    end
    e.more = chainMore(ch, now, hname, at, e.slot)
    return
  end
  if inLog then
    local now = RG.QuestNow(qid)
    if not (now and now.inLog) then return end
    doNow(e, "Quest", now)
    e.more = (#(now.lines or {}) > 1) and table.concat(objectiveLines(now, {}), "\n") or nil
    return
  end
  if open then return end
  -- one you can't take yet: the first quest before it you can
  local first, n = RG.QuestFirst(qid)
  if not first or first == qid then return end
  local now = RG.QuestNow(first)
  if not now then return end
  doNow(e, "Chain", now)
  e.chip = "Chain"
  local rest = (n or 1) - 1
  local left = rest > 0 and (rest .. (rest == 1 and " more quest" or " more quests")) or nil
  e.note = "Then " .. (left and (left .. " to ") or "") .. title
  local tip = { GREY .. "First " .. tostring(now.name) .. ", then " .. (left and (left .. " before ") or "") .. title .. ", which gives this piece.|r" }
  if #(now.lines or {}) > 1 then objectiveLines(now, tip) end
  e.more = table.concat(tip, "\n")
end

-- ---------------------------------------------------------------------------
-- Going for Tier 0.5
-- ---------------------------------------------------------------------------
--- going for Tier 0.5 (GearTrack.lua's errands, already described): the pieces in the order the chain hands them out
--- (any you can put on now first), the first naming the chain's quest to do now, the others which quest gives them,
--- all pointing at the chain's next step
function RG.GearChainArrange(list, goal)
  local set = goal and goal.set
  if not (set and set.chain and list) then return end
  local ch = RG.T05Chain and RG.T05Chain()
  if not ch then return end
  local cur = ch.done + 1
  local now = ch.next and RG.QuestNow(ch.next.id)
  for _, e in ipairs(list) do
    e.chainAt, e.chainQuest = nil, nil
    -- (every piece you don't have yet comes from the chain's hand-ins, however the gear lists file it: a quest reward,
    -- or the version Mokvar and Deliana sell)
    if e.kind ~= "equip" and e.kind ~= "bank" and e.kind ~= "pick" then
      local qid = e.qid or (e.items and e.items[1] and RG.GearQuestId(e.items[1].g))
      local at = qid and chainIndex(ch, qid)
      local id = at and qid
      if not at and HAND_IN[e.slot] then at, id = chainIndexNamed(ch, HAND_IN[e.slot]) end
      if at then e.chainAt, e.chainQuest = at, id end
    end
  end
  -- (what you can do at once first, then the chain's order, then the slots' as before; a piece whose quest you handed in
  -- already goes last: there's nothing in the chain left to do for it)
  local pos = {}
  for i, e in ipairs(list) do pos[e] = i end
  local function rank(e)
    if e.kind == "equip" or e.kind == "bank" then return 0 end
    if e.chainAt and (e.chainAt < cur or not now) then return 98 end
    return e.chainAt or 99
  end
  table.sort(list, function(a, b)
    local ra, rb = rank(a), rank(b)
    if ra ~= rb then return ra < rb end
    return pos[a] < pos[b]
  end)
  local first = true
  for _, e in ipairs(list) do
    if e.chainAt then
      local hd = Q()[e.chainQuest]
      local hname = (hd and hd.n) or HAND_IN[e.slot] or "?"
      e.chip, e.note, e.extra, e.status, e.more, e.step, e.tipVerb = nil, nil, nil, nil, nil, nil, nil
      if e.chainAt < cur or not now then
        handedIn(e, ch, hname)
      else
        local label = "Quest " .. cur .. " of " .. ch.total
        e.chip = label
        if first then
          -- (the chain's quest to do now; the card above says what to do for it)
          first = false
          doNow(e, label, now)
          if e.chainAt == cur then
            local miss = tier0Missing(hname)
            e.note = #miss > 0 and ("Bring " .. joinNames(miss)) or nil
          else
            e.note = "Then " .. hname .. ", quest " .. e.chainAt .. " of " .. ch.total
          end
        else
          -- (which quest of the chain gives it; a click is still the arrow to the chain's next step)
          doNow(e, "Quest " .. e.chainAt .. " of " .. ch.total, now)
          e.place = hname
        end
        e.more = chainMore(ch, now, hname, e.chainAt, e.slot)
      end
      if RG.GearErrandFinish then RG.GearErrandFinish(e) end
    end
  end
end
