local _, RG = ...
-- Level 60: what's left once the leveling route is done.
--   * Journey > Level 60 (the Route tab at 60): the keys you're missing, the dungeons with the most for you, and the
--     way to the gear list below.
--   * Gear > Gear guide > Pre-raid gear: for each slot, the best piece you can get from a dungeon or a quest, and where.
-- Both weigh items the way their tooltips do, against what you wear now. UI.lua's renderers call these with the number
-- of rows used so far; each returns the new number. The on-screen tracker isn't touched.

local P = RG.Pages
local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY
local GREENC, GOLDC = { 0.56, 0.9, 0.6 }, { 0.96, 0.84, 0.5 }
local max = math.max

local function K() return RG.UIKit end
local function S() return RG.UIState end
local function row(n) return K().getRow(n + 1), n + 1 end
local function header(n, text) local r; r, n = row(n); K().setHeader(r, text); return n end
local function level() return (UnitLevel and UnitLevel("player")) or 1 end
local function done(id) return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id) or false end
local function line(n, text, fn, tip)
  local r; r, n = row(n)
  K().setStep(r, "", text, false, fn)
  r.iconBorder:Hide(); r.icon:Hide(); r.tip = tip
  return n
end

local MAX_LEVEL = 60
-- the Route tab is the level 60 page once you're there, until you ask for the zones again (or search them)
function RG.EndgameHome()
  local s = S()
  return level() >= MAX_LEVEL and not s.fullRoute and (s.search or "") == "" and P.home ~= nil
end

-- the dungeons that still have something at 60, the ones with the most slots to improve first
local function endgameDungeons()
  local DP, out = RG.DungeonPage, {}
  if not (DP and RG.PrepDungeons) then return out end
  local seen = {}
  for _, d in ipairs(RG.PrepDungeons(true)) do
    if d.to >= MAX_LEVEL - 2 and not seen[d.name] then
      seen[d.name] = true
      local best = DP.bestForYou(d.name)
      out[#out + 1] = { d = d, best = best, slots = DP.slotsToImprove(d.name, best) }
    end
  end
  table.sort(out, function(a, b)
    if a.slots ~= b.slots then return a.slots > b.slots end
    local x, y = a.best[1] and a.best[1].plus or 0, b.best[1] and b.best[1].plus or 0
    if x ~= y then return x > y end
    return a.d.name < b.d.name
  end)
  return out
end

-- the keys you're missing that a dungeon won't let you in without
local function missingKeys()
  local out = {}
  for _, k in ipairs(RG.KEYS or {}) do
    if k.need == "enter" and level() <= k.to then
      local st = RG.KeyState(k.id)
      if not st.have then out[#out + 1] = { k = k, st = st } end
    end
  end
  return out
end

function P.home(n)
  local s = S()
  local home = {}
  s.scHome = home
  -- the week's card rewards for running dungeons (ArcadeDungeonWeek.lua)
  local DW = RG.DungeonWeek
  local week = DW and DW.status()
  home.week = week
  if week then
    n = header(n, "This week in dungeons")
    local f = week.featured
    local r; r, n = row(n)
    K().setItem(r, nil, nil, "Dungeon of the week: " .. f.name,
      week.featuredDone and "Done: a new one comes with the weekly reset" or ("First clear: " .. DW.short(DW.PAY.featured)),
      "", week.featuredDone and (GREEN .. "Done|r") or "", nil, nil, true)
    r.icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
    r.onClick = function() RG.ShowDungeon(f.name) end
    r.tip = GOLD .. "Click:|r open " .. f.name
    r, n = row(n)
    local nxt = week.next
    K().setItem(r, nil, nil, "Dungeon tour: " .. week.tour .. " of " .. DW.PAY.tour[#DW.PAY.tour].at .. " different dungeons",
      nxt and ("Next at " .. nxt.at .. ": " .. DW.short(nxt)) or "All of this week's steps earned", "", "", nil, nil, true)
    r.icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
    r.onClick = function() DW.open() end
    r.tip = GOLD .. "Click:|r all the dungeon rewards (Cards > Today)"
  end
  -- keys
  local keys = missingKeys()
  home.keys = keys
  n = header(n, "Keys to collect")
  if #keys == 0 then
    local r; r, n = row(n)
    K().setStep(r, "", GREEN .. "You have every key the dungeons ask for.|r", true, function() RG.ShowTab("attune") end)
    r.tip = GOLD .. "Click:|r the keys"
  end
  for _, e in ipairs(keys) do
    local r; r, n = row(n)
    local id = e.k.id
    if RG.RequestItem then RG.RequestItem(e.k.item) end
    K().setItem(r, e.k.item, nil, e.k.name, "Opens " .. e.k.short, "", GREY .. (e.st.total and (e.st.doneN .. " of " .. e.st.total .. " quests") or e.st.words) .. "|r", nil, nil, true)
    r.onClick = function() RG.ShowKey(id) end
    r.tip = GOLD .. "Click:|r how to get it"
  end
  -- dungeons
  local all = endgameDungeons()
  local out = {}
  for _, e in ipairs(all) do
    if e.slots > 0 and #out < 6 then
      local d, name = e.d, e.d.name
      local top
      for _, b in ipairs(e.best) do if not b.later then top = b break end end
      local locked
      for _, k in ipairs(RG.KeysFor and RG.KeysFor(name) or {}) do
        if k.need == "enter" and not RG.KeyState(k.id).have then locked = k end
      end
      local plan = RG.PrepPlan(name)
      local left = plan.can - plan.obtained
      local style = RG.ARCADE_DUNGEON_STYLE and RG.ARCADE_DUNGEON_STYLE[name]
      out[#out + 1] = { key = name, title = name, right = "Lv " .. d.from .. "-" .. d.to, art = { RG.PlaceArt(name) },
        tint = style and { style[2][1] * 0.18 + 0.04, style[2][2] * 0.18 + 0.04, style[2][3] * 0.18 + 0.04 },
        sub2 = e.slots .. (e.slots == 1 and " slot to improve" or " slots to improve"), sub2Color = GREENC,
        sub = (locked and "You need its key") or (week and week.featured.name == name and not week.featuredDone and "Dungeon of the week")
          or (left > 0 and (left .. (left == 1 and " quest" or " quests") .. " to collect")) or "Nothing to pick up first",
        subColor = locked and { 1, 0.62, 0.45 } or GOLDC,
        fn = function() RG.ShowDungeon(name) end, tip = name .. "\nClick: its page, with its bosses, loot and quests." }
      home.top = home.top or { name = name, slots = e.slots, best = top }
    end
  end
  n = header(n, "Dungeons worth running")
  if #out > 0 then
    local r; r, n = row(n)
    RG.UICards(r, out, 2, nil, 2.5)
  else
    n = line(n, GREY .. "Nothing found yet: items are still arriving from the game, or nothing beats what you wear.|r")
  end
  n = line(n, GOLD .. "All dungeons|r", function() RG.ShowTab("dungeons") end)
  -- gear
  n = header(n, "Gear to collect")
  local r; r, n = row(n)
  K().setItem(r, nil, nil, "Pre-raid gear, slot by slot", "The best piece each slot can get from dungeons and quests, and where to get it", "", "", nil)
  r.icon:SetTexture("Interface\\Icons\\INV_Chest_Plate16")
  r.onClick = function() RG.ShowPreRaid() end
  n = line(n, GOLD .. "Show the leveling route and zones|r", function() s.fullRoute = true; K().scrollTop(); RG.RefreshUI() end,
    "The zones and steps from your starting zone to 60.")
  return n
end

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

function RG.ShowPreRaid()
  local s = S()
  s.preRaid, s.src, s.bySlot = true, nil, nil
  RG.ShowTab("guide")
  K().scrollTop()
end

function P.preRaid(n)
  local s = S()
  local slots, runs, best = RG.PreRaidPicks()
  s.scBest = best   -- (the panel on the right shows the first)
  if #slots == 0 then
    return line(n, GREY .. "Nothing found yet: items are still arriving from the game, or nothing from dungeons and quests beats what you wear.|r")
  end
  if #runs > 0 then
    n = header(n, "Where to run")
    for i = 1, math.min(3, #runs) do
      local run = runs[i]
      local r; r, n = row(n)
      local count = #run.slots
      K().setItem(r, nil, nil, run.dungeon, table.concat(run.slots, ", "), "", GREEN .. count .. " of your best " .. (count == 1 and "piece" or "pieces") .. "|r", nil, nil, true)
      r.icon:SetTexture(136058)
      local dn = run.dungeon
      r.onClick = function() RG.ShowDungeon(dn, "bosses") end
      r.tip = GOLD .. "Click:|r open " .. dn
    end
  end
  local r; r, n = row(n)
  K().setHeader(r, "Best for each slot, biggest gain first")
  n = line(n, GOLD .. (s.preMore and "Show only the best of each slot" or "Show other choices for each slot") .. "|r",
    function() s.preMore = not s.preMore; RG.RefreshUI() end)
  for _, sl in ipairs(slots) do
    local two = sl.slot == "Ring" or sl.slot == "Trinket"
    local count = (two and 2 or 1) + (s.preMore and 2 or 0)
    for i = 1, math.min(count, #sl.picks) do
      local e = sl.picks[i]
      local g = e.g
      local small = i > (two and 2 or 1)
      local ir; ir, n = row(n)
      local name, link, quality = K().itemName(g.id)
      local owned = RG.OwnState and RG.OwnState(g.id)
      local logged = g.how == "Quest" and g.src and RG.InLog and RG.InLog((g.src:gsub("%s*%(.-%)$", "")))
      local how = (owned == "owned" and (GOLD .. "In your bags|r")) or (logged and (GOLD .. "Quest in your log|r")) or (GREY .. g.how .. "|r")
      local where = (g.how == "Quest" and "Quest: " or "") .. tostring(g.src or "") .. ((g.zone and g.zone ~= "") and (GREY .. "  ·  " .. g.zone .. "|r") or "")
      K().setItem(ir, g.id, link, (name or g.name or "") .. GREY .. "   " .. sl.slot .. "|r" .. (e.bis and (GOLD .. "   BiS|r") or ""), where, GREEN .. string.format("+%.0f", e.d) .. "|r", how, nil, quality, small)
      ir.onClick = g.go
      ir.tip = GOLD .. "Click:|r where to get it"
    end
  end
  return n
end
