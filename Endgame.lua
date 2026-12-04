local _, RG = ...
-- Level 60 gear (the level 60 page on Journey went on 2026-12-04, the user's call: Journey > Questing is the three quest
-- guides at 60 too, the card game's dungeon week is on the Cards page and the keys are Journey > Dungeons' panel):
--   * RG.PreRaidPicks: for each slot, the best piece you can get from a dungeon or a quest, and where (pre-raid gear
--     itself is Gear > Best in Slot now: BisPage.lua).
-- It weighs items the way their tooltips do, against what you wear now.

local max = math.max

local function level() return (UnitLevel and UnitLevel("player")) or 1 end
local function done(id) return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id) or false end

-- ---------------------------------------------------------------------------
-- Pre-raid gear: the best from dungeons and quests, a slot at a time
-- ---------------------------------------------------------------------------
local SLOT_NAME = { [1] = "Head", [2] = "Neck", [3] = "Shoulder", [5] = "Chest", [6] = "Waist", [7] = "Legs", [8] = "Feet", [9] = "Wrist", [10] = "Hands",
  [11] = "Ring", [12] = "Ring", [13] = "Trinket", [14] = "Trinket", [15] = "Back", [16] = "Weapon", [17] = "Off hand", [18] = "Ranged" }

-- (a battleground's quest rewards come from fighting other players, not from a dungeon or a quest you can go and do)
local BATTLEGROUND = { ["Alterac Valley"] = true, ["Warsong Gulch"] = true, ["Arathi Basin"] = true }
-- (bosses that aren't there until someone summons them, late in the dungeon set quests)
local SUMMONED = { ["Lord Valthalak"] = true, ["Kormok"] = true }
local function raidItems()
  local out = {}
  for _, g in ipairs(RG.RaidList and RG.RaidList() or {}) do if g.id then out[g.id] = true end end
  return out
end

--- { { slot = "Head", picks = { { g, d }, ... best first } }, ... biggest gain first }, { dungeon, slots = {...} } by how
--- many of the best pieces they hold, and the best pieces in one list
function RG.PreRaidPicks()
  local DP, lvl = RG.DungeonPage, level()
  local bySlot, seen = {}, {}
  local function add(id, entry)
    if seen[id] then return end
    local f = DP.itemFacts(id)
    if not (f and f.gear and f.level <= lvl and RG.ClassAllows(f.link)) then return end
    local ok, delta, slot = pcall(RG.Compare, f.link)
    if not (ok and delta and delta > 0.5 and SLOT_NAME[slot]) then return end
    seen[id] = true
    local name = SLOT_NAME[slot]
    entry.id, entry.slot, entry.lvl = id, name, max(f.level, entry.from or 0)
    if entry.lvl == 0 then entry.lvl = lvl end
    bySlot[name] = bySlot[name] or {}
    -- (bis: in wowsims/forever's best-in-slot set for your main spec, which comes first in its slot)
    bySlot[name][#bySlot[name] + 1] = { g = entry, d = delta, bis = RG.BisEntry and RG.BisEntry(id) and true or nil }
  end
  -- every dungeon your level can still use: boss drops, other drops and its quests' rewards
  for _, d in ipairs(RG.PrepDungeons and RG.PrepDungeons(true) or {}) do
    if d.to >= lvl - 8 then
      local dn = d.name
      for _, e in ipairs(DP.bestForYou(dn)) do
        if not e.later then
          local at = e.at or {}
          local quest = at.quest
          local src = quest and (e.note:gsub("^Quest: ", "")) or e.note
          local boss = src:match("^(.-)  ") or src
          if SUMMONED[boss] then src = src .. "  (summoned boss)" end
          add(e.id, { how = quest and "Quest" or "Dungeon", src = src, zone = dn, name = e.name, dungeon = dn,
            go = function() RG.ShowDungeon(dn, quest and "quests" or (at.boss and "bosses" or "over"), quest and { quest = quest } or (at.boss and { boss = at.boss }) or nil) end })
        end
      end
    end
  end
  -- quest rewards out in the world, from your class's gear lists
  local raid = raidItems()
  for _, g in ipairs(RG.GUIDE or {}) do
    if g.id and not g.tip and g.how == "Quest" and g.lvl <= lvl and g.lvl >= lvl - 12 and not raid[g.id] and not BATTLEGROUND[g.zone or ""]
      and not (g.q and done(g.q)) and (not RG.GearNow or RG.GearNow(g, lvl)) then
      local entry = g
      add(g.id, { how = "Quest", src = g.src, zone = g.zone, name = g.name, q = g.q, from = g.lvl,
        go = function() if RG.ShowItemSource then RG.ShowItemSource(entry) end end })
    end
  end
  local slots = {}
  for name, picks in pairs(bySlot) do
    table.sort(picks, function(a, b)
      if (a.bis or false) ~= (b.bis or false) then return a.bis or false end
      if a.d ~= b.d then return a.d > b.d end
      return a.g.id < b.g.id
    end)
    slots[#slots + 1] = { slot = name, picks = picks }
  end
  table.sort(slots, function(a, b) if a.picks[1].d ~= b.picks[1].d then return a.picks[1].d > b.picks[1].d end return a.slot < b.slot end)
  -- where to run: the dungeons by how many of the best pieces they hold (two of a ring or trinket count)
  local runs, byName, best = {}, {}, {}
  for _, s in ipairs(slots) do
    local two = s.slot == "Ring" or s.slot == "Trinket"
    for i = 1, two and 2 or 1 do
      local e = s.picks[i]
      if e then
        best[#best + 1] = e
        local dn = e.g.dungeon
        if dn then
          local run = byName[dn]
          if not run then run = { dungeon = dn, slots = {} }; byName[dn] = run; runs[#runs + 1] = run end
          run.slots[#run.slots + 1] = s.slot
        end
      end
    end
  end
  table.sort(runs, function(a, b) if #a.slots ~= #b.slots then return #a.slots > #b.slots end return a.dungeon < b.dungeon end)
  table.sort(best, function(a, b) if a.d ~= b.d then return a.d > b.d end return a.g.id < b.g.id end)
  return slots, runs, best
end

-- Pre-raid gear is Gear > Best in Slot's Pre-raid set now (BisPage.lua): Waypath+'s pick for every slot, yours on top
function RG.ShowPreRaid()
  if RG.ShowBestInSlot then RG.ShowBestInSlot("pre") return end
  RG.ShowTab("guide")
end
