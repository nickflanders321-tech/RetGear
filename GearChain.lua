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
--     do now on its line ("Chain · Disharmony of Flame" before one you can't take yet, "Quest · <its title>" in your
--     log); what to do for it is the card's line and the
--     tooltip's, and the arrow goes there. On Tier 0.5's chain the line names the quest that gives the piece ("Quest 29 of 29 · Saving the Best for Last"), the card the quest you're on.
--   * RG.GearChainArrange(list, goal): going for Tier 0.5, the tracker's pieces in the order its 29-quest chain hands
--     them out. The first names the chain's quest to do now (the card above it says what to do for it); the others
--     which quest of the chain gives them. A click on any of them is the arrow to the chain's next step.
--     The tracker draws list.chain instead of those pieces (the user, 2026-12-28: "it looks like the crown comes from
--     the current quest when it doesnt"): the quests left, each with the pieces it gives under it (GearTrack.lua).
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
-- where someone stands when the map only says the continent: Bodley at Blackrock Mountain (QuestieDB's WoW Forever data
-- puts his quests there)
local PLACE_OF = { [16033] = "Blackrock Mountain" }
-- (an objective's spot has a spawn count where a person's place has their name: Ash of Asharell's arrow read "1")
local function wpOf(p, label)
  if not (p and p[1]) then return nil end
  return { p[1], p[2], p[3], (type(p[4]) == "string" and p[4] ~= "") and p[4] or label }
end
-- (not a continent's name: Bodley's spot is on the Eastern Kingdoms' map, "Hand in to Bodley, Eastern Kingdoms")
local function zoneOf(wp)
  local info = wp and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(wp[1])
  if info and info.mapType and info.mapType <= 2 then return nil end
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
-- (the names of Tier 0.5's: QuestieDB's WoW Forever data, Ysida Harmon 16031, Falrin Treeshaper 16032, Spirit of Lord
-- Valthalak 16073)
local INSIDE = {
  [8945] = { e = "Stratholme Undead", ew = "Ysida Harmon" },                                   -- Dead Man's Plea
  [8946] = { s = "Stratholme Undead", sw = "Ysida Harmon" },                                   -- Proof of Life
  [8948] = { e = "Dire Maul West", ew = "Falrin Treeshaper" },                                 -- Anthion's Old Friend
  [8949] = { s = "Dire Maul West", e = "Dire Maul West", sw = "Falrin Treeshaper", ew = "Falrin Treeshaper" }, -- Falrin's Vendetta
  [8950] = { s = "Dire Maul West", e = "Dire Maul West", sw = "Falrin Treeshaper", ew = "Falrin Treeshaper" }, -- The Instigator's Enchantment
  [9015] = { s = "Dire Maul West", sw = "Falrin Treeshaper" },                                 -- The Challenge
  [8995] = { e = "Upper Blackrock Spire", ew = "Spirit of Lord Valthalak" },                   -- Mea Culpa, Lord Valthalak
  [8996] = { s = "Upper Blackrock Spire", sw = "Spirit of Lord Valthalak" },                   -- Return to Bodley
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
-- Who sells what a quest has you bring when the quest data has no vendor for it (EXTRA's vendor entries, below). The
-- Hallowed Brazier: the Argent Dawn's three quartermasters (the user's word, 2026-12-15); where they stand is QuestieDB's
-- WoW Forever data (NPCs 11536 Eastern Plaguelands, 10856 Tirisfal Glades, 10857 Western Plaguelands).
local SELLERS = {
  [22014] = { { 1423, 71.79, 50.25, "Quartermaster Miranda Breechlock" }, { 1420, 83.26, 68.14, "Argent Quartermaster Hasana" },
    { 1422, 42.84, 83.72, "Argent Quartermaster Lightspark" } },
}
local EXTRA   -- (filled in with Tier 0.5's chain, below)
-- the nearest of some spots (the first when there's no telling)
local function nearest(list)
  local best, bestD
  for _, wp in ipairs(list or {}) do
    local dd = RG.YardsTo and RG.YardsTo(wp)
    if not best or (dd and (not bestD or dd < bestD)) then best, bestD = wp, dd end
  end
  return best
end
-- Where one objective of a quest in your log is done (l: a line of RG.QuestObjectiveLines): { verb ("Get" for a piece
-- of gear it wants, "Buy" for something nothing drops; nil otherwise), wp, where (the words after the verb: who or
-- where), who (the creature that drops it or that you kill; the vendor), place (its dungeon or zone), gear, buy
-- ("ah" | "vendor"), cost (a vendor's gold), sellers (every vendor that has it), note }, or nil when nothing's known.
local function objectivePlace(id, d, l)
  local data
  for _, o in ipairs(d.o or {}) do if o[2] == l.label then data = o break end end
  -- (pieces to put together: whoever takes the whole, not the dungeon you're done in; one still to loot is there)
  local join = RG.CombineStep and RG.CombineStep(id)
  if join and join.text == l.label and not join.loot and d.e then return { wp = wpOf(d.e, d.n), where = d.e[4], place = PLACE_OF[d.e[5]] } end
  -- a piece of gear it wants (a Tier 0 piece for a Tier 0.5 hand-in): where that comes from
  local item = data and data[1] == "i" and data[6] or nil
  if not item and l.okind == "i" then item = tier0Named(l.label) end
  if item and RG.ItemSourceEntry and RG.ItemSourceEntry(item) then
    local wp, words = gearPlace(item)
    if wp then return { verb = "Get", wp = wp, where = words, gear = item } end
  end
  -- something it has you bring that nothing drops: where to buy it
  if not data and l.okind == "i" then
    -- (what EXTRA knows more about first: the Hallowed Brazier's three quartermasters, its price and the reputation it needs)
    for _, x in ipairs(EXTRA and EXTRA[d.n] or {}) do
      if x[3] == l.label or (RG.ItemInfo and RG.ItemInfo(x[1]) == l.label) then
        local list = SELLERS[x[1]]
        local wp = nearest(list)
        if wp then return { verb = "Buy", wp = wp, where = wp[4], who = wp[4], buy = "vendor", cost = x.vendor, sellers = list, note = x[4], rep = x.rep } end
        if x[5] == "a" then
          local ah = RG.GearNearestAH and RG.GearNearestAH()
          if ah then return { verb = "Buy", wp = ah, where = "the Auction House", buy = "ah", note = x[4] } end
        end
      end
    end
    local b = bringFor(d, l.label)
    if b then
      local wp, words, vendor = buyPlace(d, b[1])
      if wp then return { verb = "Buy", wp = wp, where = words, buy = vendor and "vendor" or "ah", who = vendor and words or nil } end
    end
  end
  -- who drops it (or who to kill), and its nearest spot; inside a dungeon, the dungeon's entrance (the dungeon of what it
  -- names or its creatures, else of the quest)
  local who = data and data[3] and data[3][1] or nil
  local wp = spotFor(d.n, l.label)
  if not wp and data and data[4] and data[4][1] then wp = wpOf(data[4][1], l.label) end
  if wp then return { wp = wp, where = zoneOf(wp), who = who, place = zoneOf(wp) } end
  local dwp, dn = entrance(SUMMONED[l.label] or dungeonOfMobs(data and data[3]))
  if not dwp then dwp, dn = entrance(dungeonOfQuest(id)) end
  if dwp then return { wp = dwp, where = dn, who = who, place = dn } end
end
--- where one objective of a quest in your log is done (objectivePlace above), or nil
function RG.QuestObjectivePlace(id, l)
  local d = id and l and Q()[id]
  if d then return objectivePlace(id, d, l) end
end
--- { id, name, verb ("Pick up", "Hand in", an objective's own: "Collect", "Kill"...; "Get" for a piece of gear it
--- wants; "Buy" for something it has you bring that nothing drops), what (the words after the verb), prog, wp, where
--- (who or where, for the tooltips), buy ("ah" or "vendor", with Buy), inLog, lines (its objectives, in your log),
--- level (the level you can take it at, when that's above yours) }, or nil
-- (GearTrack.lua's errands keep what this said; while they're worked out, the quests it's asked about are noted, so the
-- errands are made again when one of those quests' counts moves: RG.QuestNowWatch)
local watched
function RG.QuestNowWatch(t) watched = t end
function RG.QuestNow(id)
  if watched and id then watched[id] = true end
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
  -- where it's done (a piece of gear it wants: where that comes from; something to buy: where; else its nearest spot,
  -- or its dungeon's entrance)
  local pl = objectivePlace(id, d, left)
  if pl then
    if pl.verb == "Get" then out.verb, out.what, out.prog, out.gear = "Get", left.label, nil, pl.gear
    elseif pl.verb == "Buy" then out.verb, out.buy = "Buy", pl.buy end
    out.wp, out.where = pl.wp, pl.where
    return out
  end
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
  -- (a piece no gear list carries, Magister's Mantle: the item index has its name)
  local ix = (not g) and RG.IndexEntry and RG.IndexEntry(id) or nil
  return RG.ItemName(id) or (g and g.name) or (ix and ix.name) or ("item " .. tostring(id))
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
-- (gives: this quest hands out the piece itself. The step keeps the quest, for the card: StepView.lua draws it as the
-- quest's own card, its objectives with their progress, and the piece under it)
local function doNow(e, label, now, gives)
  e.verb, e.place = label, tostring(now.name)
  e.step = { verb = now.verb, what = whatOf(now), now = now, gives = gives and true or nil }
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
    -- (the piece's line names the quest that gives it, the user's ask of 2026-12-28: "Quest 23 of 29" on the Crown's read
    -- as if it came from that one; the card's label and line are the quest you're on, and so is the arrow)
    doNow(e, "Quest " .. at .. " of " .. ch.total, now, at == cur)
    e.place = hname
    e.chip = "Quest " .. cur .. " of " .. ch.total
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
    doNow(e, "Quest", now, true)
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
  list = list or {}
  list.chain = nil
  if not (set and set.chain) then return end
  local ch = RG.T05Chain and RG.T05Chain()
  if not ch then return end
  local cur = ch.done + 1
  local now = ch.next and RG.QuestNow(ch.next.id)
  for _, e in ipairs(list) do
    e.chainAt, e.chainQuest, e.chainNow = nil, nil, nil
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
      e.drops = nil   -- (the chain gives it: no boss on its row or its card, whatever the gear lists say drops it)
      if e.chainAt < cur or not now then
        handedIn(e, ch, hname)
      else
        local label = "Quest " .. cur .. " of " .. ch.total
        e.chip, e.chainNow = label, true
        if first then
          -- (the chain's quest to do now; the card above says what to do for it)
          first = false
          doNow(e, label, now, e.chainAt == cur)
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
  list.chain = now and RG.GearChainQuests(ch, now, list) or nil
end

-- ---------------------------------------------------------------------------
-- Tier 0.5's whole chain, quest by quest, for Gear > Tier Sets (TierPage.lua). The user's pick of 2026-12-05, from the
-- mockup on the Gear canvas (its "Tier Sets: Piece by Piece" page, A): the chain under the set's tiles, folded into a
-- bar of its quests with each hand-in's pieces over the quest that gives them, and one click opens the whole line in
-- four stages, each quest with who to see, what it needs (items, your Tier 0 pieces, gold) and what it gives.
-- ---------------------------------------------------------------------------
-- What the quest data doesn't say, from Wowhead's WoW Forever quest pages (read 2026-12-05). How many of an item an
-- objective wants (the data has the item; only a quest in your log says how many):
local COUNT = { [22381] = 15, [21928] = 15, [22338] = 25, [21937] = 12, [21936] = 12, [21935] = 12, [21982] = 25,
  [20520] = 4, [22094] = 20, [22138] = 40 }
-- the gold a quest takes when you hand it in ("Required money": An Earnest Proposition, both sides' versions; The
-- Ectoplasmic Distiller), and gold it has you spend on the way (A Shifty Merchant's own words: the imp in Darkwhisper
-- Gorge charges forty gold for the Fel Elemental Rod). No other quest of the chain asks for gold.
local GOLD = { ["An Earnest Proposition"] = 20, ["The Ectoplasmic Distiller"] = 40 }
local SPEND = { ["A Shifty Merchant"] = { 40, "What the imp in the cave at Darkwhisper Gorge, Winterspring, charges for the Fel Elemental Rod" } }
-- what a quest wants that the quest data leaves out ("a": bought at the Auction House, priced on the chain; vendor:
-- the gold a vendor charges for it, counted in the chain's cost). The Hallowed Brazier: the Argent Dawn's quartermasters
-- sell it at Honored for 120 gold (its sell price in LibItemDB's Forever data is 33g 33s 33c, a vendor's price four
-- times that, less Honored's 10%; the user's word of 2026-12-15)
EXTRA = {
  ["A Shifty Merchant"] = { { 21939, 1, "Fel Elemental Rod", "An imp in the cave at Darkwhisper Gorge, Winterspring, sells it" } },
  ["Final Preparations"] = { { 13512, 1, "Flask of Supreme Power", "At the Auction House: alchemists make it", "a" } },
  ["Three Kings of Flame"] = { { 22014, 1, "Hallowed Brazier", "The Argent Dawn's quartermasters sell it to you at Honored, for 120 gold", vendor = 120, rep = "Honored with the Argent Dawn" } },
}
-- what a quest gives besides the set's pieces (a choice of one where it says so). Return to Mokvar (Deliana) hands you
-- the Extra-Dimensional Ghost Revealer as you take it: later quests need it to see Anthion and Bodley.
local REWARD = {
  ["The Ectoplasmic Distiller"] = { 22320 },
  ["Return to Mokvar"] = { 22115 }, ["Return to Deliana"] = { 22115 },
  ["Falrin's Vendetta"] = { 22150, 22149, choice = true },
  ["Return to Bodley"] = { 22057 },
}
-- (names for when the game hasn't loaded an item yet)
local NAMES = { [22320] = "Mux's Quality Goods", [22150] = "Beads of Ogre Might", [22149] = "Beads of Ogre Mojo",
  [22057] = "Brazier of Invocation", [22115] = "Extra-Dimensional Ghost Revealer", [21939] = "Fel Elemental Rod",
  [16006] = "Delicate Arcanite Converter", [16203] = "Greater Eternal Essence", [13423] = "Stonescale Oil",
  [11371] = "Dark Iron Bar", [12810] = "Enchanted Leather", [14342] = "Mooncloth", [15407] = "Cured Rugged Hide",
  [14344] = "Large Brilliant Shard", [13512] = "Flask of Supreme Power", [22014] = "Hallowed Brazier" }
-- the dungeons a quest takes you into that neither its people nor its objectives say: The Challenge's Ring of Law is in
-- Blackrock Depths; Three Kings of Flame's Lord Incendius is in Blackrock Depths, Pyroguard Emberseer in Upper
-- Blackrock Spire
local TAGS = {
  ["The Challenge"] = { "Blackrock Depths" },
  ["Three Kings of Flame"] = { "Blackrock Depths", "Upper Blackrock Spire" },
}
-- the character sheet's order, head to toe, and the slots' words for a stage's name ("Hands and waist")
local SHEET_ORDER = { 1, 3, 5, 9, 10, 6, 7, 8 }
local SLOT_WORD = { [1] = "head", [3] = "shoulders", [5] = "chest", [9] = "wrists", [10] = "hands", [6] = "waist", [7] = "legs", [8] = "feet" }

local function chainSet()
  for _, s in ipairs(RG.TierList and RG.TierList() or {}) do if s.chain then return s end end
end
-- the chain set's own piece for a slot (its first: the others are the vendors' spec versions)
local function chainPiece(set, slot)
  for _, id in ipairs(set and set.ids or {}) do
    if (RG.GoalSlotsFor and RG.GoalSlotsFor(id) or {})[1] == slot then return id end
  end
end
local function tier0Ids()
  local out = {}
  for _, s in ipairs(RG.TierList and RG.TierList() or {}) do
    if s.tier == "Tier 0" then for _, id in ipairs(s.ids or {}) do out[id] = true end end
  end
  return out
end
local function nameOf(id) return (id and RG.ItemName(id)) or (id and NAMES[id]) or nil end

--- Tier 0.5's hand-in for a slot: { name, at (its number in the chain), id, total }, or nil
function RG.T05HandIn(slot)
  local name = HAND_IN[slot]
  local ch = name and RG.T05Chain and RG.T05Chain()
  if not ch then return nil end
  local at, id = chainIndexNamed(ch, name)
  if not at then return nil end
  return { name = name, at = at, id = id, total = ch.total }
end

-- who and where: a quest's giver ("s") or taker ("e"), as a name and a place
local function personOf(id, d, which)
  local p, inside = d[which], INSIDE[id]
  if inside and inside[which .. "w"] then return inside[which .. "w"], inside[which] end
  if p and p[4] then return p[4], (p[5] and PLACE_OF[p[5]]) or zoneOf(p) end
  if inside and inside[which] then return nil, inside[which] end
end
-- "Mux Manascrambler, Tanaris"; "to Mokvar, Orgrimmar" when someone else gives it
local function whereWords(id, d)
  local who, place = personOf(id, d, "e")
  local giver = personOf(id, d, "s")
  local words = (who and place) and (who .. ", " .. place) or who or place or ""
  if who and giver and giver ~= who then words = "to " .. words end
  return words, who, place
end
-- the dungeons a quest takes you into: where its people stand, where its creatures are, and the ones above (not where
-- the Tier 0 pieces a hand-in takes drop: you bring those). "Dire Maul" goes in "Dire Maul West".
local function tagsOf(id, d, t0)
  local out, seen = {}, {}
  local function add(dn) if dn and dn ~= "" and not seen[dn] then seen[dn] = true; out[#out + 1] = dn end end
  local inside = INSIDE[id]
  if inside then add(inside.s); add(inside.e) end
  for _, o in ipairs(d.o or {}) do
    if o[1] == "k" or o[1] == "t" then add(SUMMONED[o[2]] or dungeonOfMobs(o[3]) or dungeonOfMobs({ o[2] }))
    elseif o[1] == "i" and #(o[4] or {}) == 0 and not (o[6] and t0[o[6]]) and not tier0Named(tostring(o[2])) then
      add(SUMMONED[o[2]] or dungeonOfMobs(o[3]))
    end
  end
  for _, t in ipairs(TAGS[d.n] or {}) do add(t) end
  local kept = {}
  for _, t in ipairs(out) do
    local within = false
    for _, u in ipairs(out) do if u ~= t and u:find(t, 1, true) == 1 then within = true end end
    if not within then kept[#kept + 1] = t end
  end
  return kept
end
-- Money for the chain's chips and totals: "1,150g", "12g 50s", "45s" (the user's ask of 2026-12-06: the price of every
-- item of the chain you can buy, each quest's cost and the whole chain's)
local function goldShort(c)
  c = math.floor((c or 0) + 0.5)
  local g = math.floor(c / 10000)
  if g >= 10 then
    local s = tostring(math.floor(c / 10000 + 0.5))
    while true do local k; s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2"); if k == 0 then break end end
    return s .. "g"
  end
  local s = math.floor((c % 10000) / 100)
  if g >= 1 then return g .. "g" .. (s > 0 and (" " .. s .. "s") or "") end
  if s >= 1 then return s .. "s" end
  return (c % 100) .. "c"
end
RG.T05Gold = goldShort
-- an item chip of a quest that can be bought on the Auction House (RG.QuestItemOnAH, or ah given): ah, need (how many
-- the quest wants, always all of them: the user's pick, nothing taken off for what's in your bags), each and cost (in
-- copper; nil while there's no price yet: opening the AH checks them)
local function priced(c, qid, ah)
  if not c.id then return c end
  if ah == nil then ah = RG.QuestItemOnAH and RG.QuestItemOnAH(qid, c.id) or false end
  if not ah then return c end
  c.ah, c.need = true, c.need or 1
  local p
  if RG.Price and RG.db and RG.db.prices then p = RG.Price(c.id) end
  if p then c.each, c.cost = p, p * c.need end
  return c
end
-- What a quest needs, a chip each: { kind = "piece" | "item" | "task" | "gold", text, id, icon, have, prog, done, tip,
-- gold, ah, need, each, cost }. Your Tier 0 pieces first, then what you bring, then what to do, then gold. lines: its
-- objectives in your log (each with how far along you are), when it's there
local function needsOf(qid, d, lines, t0)
  local byLabel = {}
  for _, l in ipairs(lines or {}) do if l.label then byLabel[l.label] = l end end
  -- (in your log: the game's count, "Volcanic Ash 3/25", in place of ours)
  local function counted(c, label, n)
    local l = label and byLabel[label]
    if l then c.text, c.prog, c.done = label, l.prog, l.done
    else c.text = ((n and n > 1) and (n .. " ") or "") .. label end
    c.need = (l and tonumber(l.need)) or n or 1
    return c
  end
  local pieces, bring, items, tasks = {}, {}, {}, {}
  -- a hand-in's Tier 0 pieces, one for each slot it gives (the quest data leaves Magister's Mantle out of Anthion's
  -- Parting Words: its objectives aren't counted for them)
  for _, slot in ipairs(SHEET_ORDER) do
    if HAND_IN[slot] == d.n then
      local tid = tier0For(slot)
      if tid then
        local got = have(tid)
        pieces[#pieces + 1] = { kind = "piece", id = tid, text = itemName(tid), icon = RG.ItemIcon and RG.ItemIcon(tid) or nil, have = got,
          tip = got and "You have it" or "You don't have it yet" }
      end
    end
  end
  for _, o in ipairs(d.o or {}) do
    local kind, label, item = o[1], tostring(o[2] or "?"), o[6]
    if kind == "i" then
      if not ((item and t0[item]) or ((not item) and tier0Named(label))) then
        items[#items + 1] = priced(counted({ kind = "item", id = item }, label, item and COUNT[item]), qid)
      end
    else
      local c = { kind = "task" }
      local l = byLabel[label]
      c.text = (l and l.text) or (RG.ObjectiveLine and RG.ObjectiveLine(kind, label, nil, nil, o[3], o)) or label
      if l then c.prog, c.done = l.prog, l.done end
      tasks[#tasks + 1] = c
    end
  end
  local seen = {}
  for _, x in ipairs(EXTRA[d.n] or {}) do seen[x[1]] = true end   -- (EXTRA's own line for them, below: its price and words)
  for _, b in ipairs(d.br or {}) do
    if not seen[b[1]] then
      seen[b[1]] = true
      local name = nameOf(b[1]) or ("item " .. b[1])
      -- (Lhara's Enchanted Leather was priced here as a vendor's item that's on the Auction House too: the Darkmoon
      -- Faire's people aren't vendors any more, tools/objectives/gen.py, so it's an Auction House item like the rest)
      bring[#bring + 1] = priced(counted({ kind = "item", id = b[1], tip = (b[3] == "v" and b[7]) and ("Sold by " .. b[7]) or "At the Auction House" }, name, b[2]), qid)
    end
  end
  for _, x in ipairs(EXTRA[d.n] or {}) do
    local c = counted({ kind = "item", id = x[1], tip = x[4] }, nameOf(x[1]) or x[3], x[2])
    if x.vendor then c.vendor, c.each = true, x.vendor * 10000; c.cost = c.each * (c.need or 1)
    else c = priced(c, qid, x[5] == "a") end
    bring[#bring + 1] = c
  end
  local out = {}
  for _, l in ipairs({ pieces, bring, items, tasks }) do for _, c in ipairs(l) do out[#out + 1] = c end end
  local g = GOLD[d.n]
  if g then out[#out + 1] = { kind = "gold", gold = g, text = g .. "g", tip = g .. " gold, when you hand it in" } end
  local sp = SPEND[d.n]
  if sp then out[#out + 1] = { kind = "gold", gold = sp[1], text = sp[1] .. "g", tip = sp[2] } end
  return out
end
-- what a quest gives: the set's pieces (a hand-in's slots, your class's piece for each), then anything else
local function givesOf(d)
  local out, set = {}, chainSet()
  for _, slot in ipairs(SHEET_ORDER) do
    if HAND_IN[slot] == d.n then
      local pid = chainPiece(set, slot)
      if pid then out[#out + 1] = { kind = "piece", id = pid, slot = slot, name = itemName(pid), icon = RG.ItemIcon and RG.ItemIcon(pid) or nil } end
    end
  end
  local r = REWARD[d.n]
  for _, rid in ipairs(r or {}) do out[#out + 1] = { kind = "item", id = rid, name = nameOf(rid) or ("item " .. rid), choice = r.choice } end
  return out
end
-- a stage's name from its slots, in the sheet's order: "Hands and waist"
local function stageName(slots)
  local words = {}
  for _, slot in ipairs(SHEET_ORDER) do
    for _, s in ipairs(slots) do if s == slot then words[#words + 1] = SLOT_WORD[slot] end end
  end
  local txt = joinNames(words)
  return txt:sub(1, 1):upper() .. txt:sub(2)
end

--- the chain's quests still to do, for the tracker's Gear Guide going for Tier 0.5: { cur, total, now, rows = { { i, id,
--- name, gives = { { slot, name } } (the set's pieces still to get that this quest hands out), tip } } }, up to the last
--- one that gives a piece you still need; nil when none does (every one is yours, or skipped)
function RG.GearChainQuests(ch, now, list)
  local last, by = 0, {}
  for _, e in ipairs(list) do
    if e.chainNow then
      last = math.max(last, e.chainAt)
      by[e.chainAt] = by[e.chainAt] or {}
      table.insert(by[e.chainAt], { slot = e.slot, slotName = e.slotName, name = e.name })
    end
  end
  if last == 0 then return nil end
  local out = { cur = ch.done + 1, total = ch.total, now = now, rows = {} }
  for i = out.cur, last do
    local id = ch.ids[i]
    local d = Q()[id] or {}
    local tip = { tostring(d.n or "?"), GREY .. "Quest " .. i .. " of " .. ch.total .. "|r" }
    if i == out.cur then
      tip[#tip + 1] = RG.COLORS.GOLD .. "Now:|r " .. nowWords(now)
      if #(now.lines or {}) > 1 then objectiveLines(now, tip) end
    else
      local who, place = personOf(id, d, "s")
      local from = (who and place) and (who .. ", " .. place) or who or place
      if from then tip[#tip + 1] = GREY .. "From " .. from .. "|r" end
    end
    for _, g in ipairs(by[i] or {}) do
      local t0 = tier0For(g.slot)
      tip[#tip + 1] = RG.COLORS.GOLD .. "Gives:|r " .. tostring(g.name) .. (t0 and (GREY .. " for your " .. itemName(t0) .. (have(t0) and "" or ", which you don't have yet") .. "|r") or "")
    end
    out.rows[#out.rows + 1] = { i = i, id = id, name = d.n or "?", gives = by[i], tip = table.concat(tip, "\n") }
  end
  return out
end

--- Tier 0.5's chain as the Tier Sets page shows it: { total, done, rows = { { i, id, name, state ("done", "now", "todo"),
--- where, who, place, tags, needs, gives, stage, inLog, cost, unpriced, est, costBits } }, stages = { { from, to, name,
--- slots, quest, done, count } }, now (RG.QuestNow of the quest you're on), goldLeft, goldParts, costAll, costLeft (in
--- copper: gold and Auction House prices), unpricedAll, unpricedLeft, est, estLeft, costParts }, or nil when the quest
--- data has no chain for you
function RG.T05ChainView()
  local ch = RG.T05Chain and RG.T05Chain()
  if not (ch and ch.ids) then return nil end
  local out = { total = ch.total, done = ch.done, rows = {}, stages = {} }
  local cur = ch.next and (ch.done + 1) or nil
  -- the stages: a hand-in each, with the quests that lead to it
  local ends = {}
  for slot, name in pairs(HAND_IN) do
    local at = chainIndexNamed(ch, name)
    if at then
      ends[at] = ends[at] or { at = at, quest = name, slots = {} }
      table.insert(ends[at].slots, slot)
    end
  end
  local order = {}
  for _, e in pairs(ends) do order[#order + 1] = e end
  table.sort(order, function(a, b) return a.at < b.at end)
  local from = 1
  for _, e in ipairs(order) do
    out.stages[#out.stages + 1] = { from = from, to = e.at, name = stageName(e.slots), slots = e.slots, quest = e.quest }
    from = e.at + 1
  end
  if #out.stages == 0 then out.stages[1] = { from = 1, to = ch.total, name = "The chain", slots = {} }
  elseif from <= ch.total then out.stages[#out.stages].to = ch.total end
  local goldLeft, goldParts = 0, {}
  local t0 = tier0Ids()
  for i, id in ipairs(ch.ids) do
    local d = Q()[id] or {}
    local state = (i <= ch.done) and "done" or ((cur and i == cur) and "now" or "todo")
    local inLog = state == "now" and ch.next and ch.next.inLog or false
    local lines = inLog and RG.QuestObjectiveLines and RG.QuestObjectiveLines(id) or nil
    local where, who, place = whereWords(id, d)
    local row = { i = i, id = id, name = d.n or "?", state = state, where = where, who = who, place = place, tags = tagsOf(id, d, t0),
      needs = needsOf(id, d, lines, t0), gives = givesOf(d), inLog = inLog }
    -- what the quest costs, in copper: the gold it takes and the Auction House's price of everything it wants from
    -- there (all of it, whatever's in your bags); unpriced: how many of those have no price yet; est: one has
    local cost, unpriced, est, bits = 0, 0, false, {}
    for _, c in ipairs(row.needs) do
      if c.kind == "gold" then
        cost = cost + c.gold * 10000; bits[#bits + 1] = c.gold .. "g"
        if state ~= "done" then goldLeft = goldLeft + c.gold; goldParts[#goldParts + 1] = row.name .. ": " .. c.gold .. "g" end
      elseif c.vendor then
        cost = cost + c.cost; bits[#bits + 1] = (nameOf(c.id) or tostring(c.text)) .. " " .. goldShort(c.cost)
      elseif c.ah then
        local nm = ((c.need or 1) > 1 and (c.need .. " ") or "") .. (nameOf(c.id) or tostring(c.text))
        if c.cost then cost, est = cost + c.cost, true; bits[#bits + 1] = nm .. " " .. goldShort(c.cost)
        else unpriced = unpriced + 1; bits[#bits + 1] = nm .. " (no price yet)" end
      end
    end
    row.cost, row.unpriced, row.est, row.costBits = cost, unpriced, est, bits
    out.costAll, out.unpricedAll = (out.costAll or 0) + cost, (out.unpricedAll or 0) + unpriced
    out.est = out.est or est
    if state ~= "done" then
      out.costLeft, out.unpricedLeft = (out.costLeft or 0) + cost, (out.unpricedLeft or 0) + unpriced
      out.estLeft = out.estLeft or est
      if cost > 0 or unpriced > 0 then
        out.costParts = out.costParts or {}
        out.costParts[#out.costParts + 1] = { name = row.name, i = i, cost = cost, est = est, unpriced = unpriced }
      end
    end
    out.rows[i] = row
  end
  out.costAll, out.costLeft = out.costAll or 0, out.costLeft or 0
  out.unpricedAll, out.unpricedLeft = out.unpricedAll or 0, out.unpricedLeft or 0
  out.costParts = out.costParts or {}
  for si, s in ipairs(out.stages) do
    local n = 0
    for i = s.from, s.to do
      if i <= ch.done then n = n + 1 end
      if out.rows[i] then out.rows[i].stage = si end
    end
    s.done, s.count = n, s.to - s.from + 1
  end
  if cur then out.now = RG.QuestNow(ch.ids[cur]) end
  out.goldLeft, out.goldParts = goldLeft, goldParts
  return out
end

--- the items the chain's quests still to do want from the Auction House (opening it checks their prices), from level 58
function RG.T05BuyIDs()
  local ids = {}
  if (UnitLevel("player") or 0) < 58 then return ids end
  local ch = RG.T05Chain and RG.T05Chain()
  if not (ch and ch.ids) or ch.done >= ch.total then return ids end
  local seen, t0 = {}, tier0Ids()
  for i = ch.done + 1, ch.total do
    local id = ch.ids[i]
    for _, c in ipairs(needsOf(id, Q()[id] or {}, nil, t0)) do
      if c.ah and c.id and not seen[c.id] then seen[c.id] = true; ids[#ids + 1] = c.id end
    end
  end
  return ids
end
