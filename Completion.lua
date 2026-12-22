-- Waypath+ character completion: how far along this character is, in six parts that each weigh a sixth (the user's
-- design of 2026-12-05, the "Waypath+ Character completion" canvas, its "Your picks" page; Quests added 2026-12-06):
--   Level         the level you are, of the most there is, and each skill your class can have (levelPart), a line each
--   Quests        every quest you could do, a point each (questsPart: what's left out and why), by zone
--   Dungeons      the ones Completed as on the Dungeons page (DungeonDone.lua: run once, its key, its quests, nothing
--                 there for you), of every dungeon open to you
--   Professions   a point each skill point and each recipe known: your two main professions and Cooking, Fishing and
--                 First Aid, each to 300, and every recipe of theirs in the data (Professions/Generated.lua, world drops
--                 too). The recipes you know are the ones the profession's window has shown (ProfGuide.lua reads it)
--   Gear          a point each Pre-Raid BiS piece you own (Gear Sets: worn, in your bags or bank) and each piece of your
--                 class's tier sets you have (every set, more as raids add them). A piece in both counts twice
--   Raids         each raid cleared once, every boss of it down at least once, counted from the day it opens
-- A part with nothing in it yet (no raid open) is left out of the whole rather than counted as nothing. The whole gives a
-- rank: Initiate, Adventurer (20%), Veteran (40%), Champion (70%), Legend (100%).
--   RG.Completion()          { parts = { level, quests, dungeons, profs, gear, raids }, order, frac, pct, rank, nextRank }
--   RG.CompletionGains(n)    what adds the most to the whole, best first
-- CharPage.lua draws them (the Character section's page and the block over the satchel).
local _, RG = ...
local floor, min, max = math.floor, math.min, math.max

local RANKS = { { "Initiate", 0 }, { "Adventurer", 20 }, { "Veteran", 40 }, { "Champion", 70 }, { "Legend", 100 } }
RG.COMPLETION_RANKS = RANKS
local ORDER = { "level", "quests", "dungeons", "profs", "gear", "raids" }
local LABEL = { level = "Level", quests = "Quests", dungeons = "Dungeons", profs = "Professions", gear = "Gear", raids = "Raids" }
local SIDE = { "Cooking", "Fishing", "First Aid" }
local SIDE_SET = { Cooking = true, Fishing = true, ["First Aid"] = true }
local CAP = 300
-- the Pre-Raid BiS slots, head to toe then the weapons (the character sheet's order)
local BIS_SLOTS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
local MONTH = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

local function today() return (date and date("%Y-%m-%d")) or "" end
local function opensOn(r)
  local _, m, d = (r.opens or ""):match("^(%d+)-(%d+)-(%d+)$")
  if not m then return nil end
  return MONTH[tonumber(m)] .. " " .. tonumber(d)
end
local function isOpen(r)
  if not r.opens or r.opens == "" then return true end
  local t = today()
  return t ~= "" and t >= r.opens
end
local function thousands(n)
  local s = tostring(floor(n))
  while true do
    local k
    s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
    if k == 0 then return s end
  end
end
RG.CompletionNumber = thousands

-- ---------------------------------------------------------------------------
-- Raids: a boss down is remembered for good (the game only tells this week's lockouts), per character
-- ---------------------------------------------------------------------------
local function kills(raid)
  if not RG.db then return {} end
  RG.db.raidKills = RG.db.raidKills or {}
  local k = RG.db.raidKills[raid]
  if not k then k = {}; RG.db.raidKills[raid] = k end
  return k
end
-- (true when it noted a boss it didn't know was down)
local function noteLockouts()
  if not (RG.RaidCleared and RG.db) then return false end
  local new = false
  for _, r in ipairs(RG.RAID_ORDER or {}) do
    for _, boss in ipairs(r.bosses or {}) do
      local ok, down = pcall(RG.RaidCleared, r.raid, boss)
      if ok and down then
        local k = kills(r.raid)
        if not k[boss] then k[boss] = true; new = true end
      end
    end
  end
  return new
end
local function bossDown(encounter)
  if type(encounter) ~= "string" or not RG.db then return end
  if IsInInstance then
    local inside, kind = IsInInstance()
    if not inside or kind ~= "raid" then return end
  end
  local low = encounter:lower()
  for _, r in ipairs(RG.RAID_ORDER or {}) do
    for _, boss in ipairs(r.bosses or {}) do
      if boss:lower() == low then
        kills(r.raid)[boss] = true
        if RG.Touch then RG.Touch() end
      end
    end
  end
end
do
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "ENCOUNTER_END", "BOSS_KILL", "UPDATE_INSTANCE_INFO" }) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function(_, event, _, encounter, _, _, success)
    if RG.CardsOnly and RG.CardsOnly() then return end
    if event == "UPDATE_INSTANCE_INFO" then
      local ok, new = pcall(noteLockouts)
      if ok and new and RG.Touch then RG.Touch() end
      return
    end
    if event == "ENCOUNTER_END" and success ~= 1 and success ~= true then return end
    pcall(bossDown, encounter)
  end)
end

-- ---------------------------------------------------------------------------
-- The parts
-- ---------------------------------------------------------------------------
local function part(key, have, total)
  local p = { key = key, label = LABEL[key], have = have, total = total }
  p.counted = total > 0
  p.frac = p.counted and min(1, have / total) or 0
  p.pct = floor(p.frac * 100)
  return p
end

-- Level and skills (the user's ask of 2026-12-09): your level, and every skill your class can have, a line each that
-- weighs the same as the level: each weapon type your class can learn (one not learned yet is 0 / 300), Wands for the
-- casters, Unarmed, Defense, Riding (75 at Apprentice, 150 at Journeyman) and Rogues' Lockpicking and Poisons, each to
-- its most at the top level; any other skill with a bar the game shows (not professions, languages or armor) counts
-- too, to the most the game gives it. Only a client that has skill lines (GetSkillLineInfo) counts skills. A skill under
-- a header that's folded in the skills window isn't listed then: the last read of each is kept (RG.db.skillSeen).
-- (WoW Forever has Riding and Comprehension under Secondary Skills, beside Cooking, First Aid and Fishing: professions
-- are left out by name, as they count in Professions)
local SKIP_HEAD = { Professions = true, Languages = true, ["Armor Proficiencies"] = true }
local CASTERS = { MAGE = true, PRIEST = true, WARLOCK = true }
local CLASS_EXTRA = { ROGUE = { "Lockpicking", "Poisons" } }
local RIDING_CAP = 150
local function readSkills()
  local lines = RG.SkillLines and RG.SkillLines()
  if not lines then return nil end
  local seen = RG.db and RG.db.skillSeen
  if not seen then seen = {}; if RG.db then RG.db.skillSeen = seen end end
  local head
  for _, l in ipairs(lines) do
    local name, mx = l[1], l[4]
    if l[2] then head = name
    elseif name and not SKIP_HEAD[head or ""] and mx > 1 and not SIDE_SET[name]
      and not (RG.PROFESSIONS and RG.PROFESSIONS[RG.EnglishProf and RG.EnglishProf(name) or name]) then
      seen[name] = { l[3], mx }
    end
  end
  return seen
end
local function skillIcon(name)
  if name == "Riding" then return "Interface\\Icons\\Ability_Mount_RidingHorse" end
  if name == "Poisons" then return "Interface\\Icons\\Ability_Poisons" end
  local sid = RG.WeaponSkillSpell and RG.WeaponSkillSpell(name)
  local gst = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
  if sid and gst then
    local ok, t = pcall(gst, sid)
    if ok and t then return t end
  end
  return nil
end
local function skillList(top)
  local seen = readSkills()
  if not seen then return {} end
  local cls
  if UnitClass then cls = select(2, UnitClass("player")) end
  local list, have = {}, {}
  local function add(name, kind, cap)
    if have[name] then return end
    have[name] = true
    local s = seen[name]
    cap = cap or (s and s[2]) or 1
    local rank = s and min(s[1] or 0, cap) or 0
    list[#list + 1] = { name = name, kind = kind, rank = rank, cap = cap, learned = s ~= nil, frac = min(1, rank / cap), icon = skillIcon(name) }
  end
  for _, w in ipairs(RG.WeaponsForClass and RG.WeaponsForClass(cls) or {}) do add(w, "weapon", top) end
  if CASTERS[cls or ""] then add("Wands", "weapon", top) end
  add("Unarmed", "weapon", top)
  add("Defense", "skill", top)
  add("Riding", "riding", RIDING_CAP)
  for _, s in ipairs(CLASS_EXTRA[cls or ""] or {}) do add(s, "skill", top) end
  -- (anything else the game shows: a weapon your class got some other way, a skill of the realm's own)
  local rest = {}
  for name in pairs(seen) do if not have[name] then rest[#rest + 1] = name end end
  table.sort(rest)
  for _, name in ipairs(rest) do add(name, RG.WeaponSkillSpell and RG.WeaponSkillSpell(name) and "weapon" or "skill") end
  return list
end
RG.CompletionSkills = skillList

local function levelPart()
  local lvl = UnitLevel and UnitLevel("player") or 1
  local cap = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
  local skills = skillList(cap * 5)
  local sum, full = min(lvl, cap) / cap, 0
  for _, s in ipairs(skills) do
    sum = sum + s.frac
    if s.frac >= 1 then full = full + 1 end
  end
  local p = part("level", sum, 1 + #skills)
  p.lvl, p.cap, p.skills, p.skillsFull = lvl, cap, skills, full
  p.value = #skills > 0 and (p.pct .. "%") or (lvl .. " / " .. cap)
  local lvWords = lvl >= cap and "Max level" or ("Level " .. (lvl + 1) .. " next")
  p.next = #skills > 0 and ("Level " .. lvl .. "  \194\183  skills " .. full .. " / " .. #skills) or lvWords
  p.lines = { { "Level", lvl .. " / " .. cap } }
  for _, s in ipairs(skills) do p.lines[#p.lines + 1] = { s.name, s.rank .. " / " .. s.cap } end
  return p
end

-- Quests: every quest you could do, a point each (the user's pick of 2026-12-06: C1, a sixth part of the whole).
-- The quest data's (Objectives.lua) for your race and class, less world events' and professions' quests and PvP ones.
-- One you can never take now (the other branch, past its step or level, it starts from a drop) is left out unless you
-- did it; of a "do one of these" group only one counts. By zone: the zone its giver stands in (else where it's handed in).
local MAP_ZONE = 3          -- (Enum.UIMapType.Zone)
local zoneOf = {}           -- uiMapID -> { name, zone = true when it's a zone } (looked up once)
local function mapInfo(m)
  local z = zoneOf[m]
  if z == nil then
    z = false
    if C_Map and C_Map.GetMapInfo then
      local ok, info = pcall(C_Map.GetMapInfo, m)
      if ok and type(info) == "table" and info.name then z = { name = info.name, zone = info.mapType == MAP_ZONE } end
    end
    zoneOf[m] = z
  end
  return z or nil
end
local function questCounts(id, d, isDone)
  if not (RG.QuestForMe and RG.QuestForMe(d)) or d.ho or d.sk then return false end
  if isDone(id) then return true end
  if d.x then
    for _, p in ipairs(d.x) do
      if isDone(p) then return false end
      local o = RG.QDATA and RG.QDATA[p]
      if p < id and o and RG.QuestForMe(o) then return false end   -- (the group counts once: as its first quest)
    end
  end
  -- (only a quest with something that can shut it is asked whether it's shut for good: most have nothing, and asking
  -- the rest is most of the time this takes)
  if RG.QuestBlocked and (d.x or d.nx or d.bc or d.uc or d.mx or d.uk or d.si or d.sp or d.bi or d.pg or d.ps or d.rx) then
    local ok, held, never = pcall(RG.QuestBlocked, id, d, nil, nil, true)
    if ok and held and never then return false end
  end
  return true
end
-- Counted again when a quest is taken, handed in or dropped, or you level: not on every kill an objective counts (the
-- count takes several milliseconds; v1.82.1 took out hitches like that)
local questsKept, questsKey
local questGen = 0
-- A count asked for outside the warm-up (a board, the Character page) while an older one is kept gets the older one at
-- once, and a warm-up is started a moment later (a few ms a frame): the quests and the dungeons were counted whole in the
-- frame that asked, 60 to 100 ms (found by playing the harness with tools/harness/stutterhook.lua).
local refreshAsked
local function refreshLater()
  if refreshAsked or not (C_Timer and C_Timer.After and RG.CompletionWarm) then return end
  refreshAsked = true
  C_Timer.After(2, function()
    refreshAsked = nil
    if InCombatLockdown and InCombatLockdown() then return end
    RG.CompletionWarm(function() end, function() return not (InCombatLockdown and InCombatLockdown()) end)
  end)
end
if CreateFrame then
  local qf = CreateFrame("Frame")
  for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED" }) do pcall(qf.RegisterEvent, qf, e) end
  qf:SetScript("OnEvent", function() questGen = questGen + 1 end)
end
-- (step: RG.CompletionWarm's, called between quests to spread the count over frames)
local function questsPart(step)
  local key = questGen .. ":" .. (UnitLevel and UnitLevel("player") or 1)
  if questsKept and questsKey == key then return questsKept end
  if questsKept and not step then refreshLater(); return questsKept end
  local isDone = RG.QuestDone or function() return false end
  local have, total = 0, 0
  local byMap, list = {}, {}
  local n = 0
  for id, d in pairs(RG.QDATA or {}) do
    if step then n = n + 1; if n % 25 == 0 then step() end end
    if type(d) == "table" and questCounts(id, d, isDone) then
      local done = isDone(id)
      total = total + 1
      if done then have = have + 1 end
      local m = (d.s and d.s[1]) or (d.e and d.e[1])
      if m then
        local z = byMap[m]
        if not z then z = { map = m, have = 0, total = 0, lv = 0 }; byMap[m] = z end
        z.total = z.total + 1
        if done then z.have = z.have + 1 end
        z.lv = z.lv + (d.l or d.r or 0)
      end
    end
  end
  -- the zones with a tile: real zones with five quests or more, in the order you level through them
  for m, z in pairs(byMap) do
    local info = mapInfo(m)
    if info and info.zone and z.total >= 5 then
      z.name, z.level = info.name, z.lv / z.total
      list[#list + 1] = z
    end
  end
  table.sort(list, function(a, b) if a.level ~= b.level then return a.level < b.level end return a.name < b.name end)
  local p = part("quests", have, total)
  local finished = 0
  for _, z in ipairs(list) do if z.have >= z.total then finished = finished + 1 end end
  p.value = p.pct .. "%"
  p.zones = list
  p.next = thousands(have) .. " / " .. thousands(total) .. " quests"
  p.lines = { { "Quests done", thousands(have) .. " / " .. thousands(total) }, { "Zones finished", finished .. " / " .. #list } }
  questsKept, questsKey = p, key
  return p
end

-- Kept until the guide's state moves (the quest log, level, gear, zone: RG.StateGen) or the day changes, not on every
-- loot: it weighs every dungeon's drops and rewards against what you wear, the slowest part of the whole by far
-- (StutterAlert caught it in dungeons, 2026-12-06). Kept 10 seconds only while an item it weighed was still loading
-- (not counted again at once: RG.CompletionWarm's count is then used by the whole right after it).
local dungeonsKept, dungeonsKey, dungeonsUntil
local function dungeonsPart(step)
  local key = tostring(RG.StateGen and RG.StateGen() or 0) .. ":" .. today()
  if dungeonsKept and dungeonsKey == key and (not dungeonsUntil or (GetTime and GetTime() or 0) < dungeonsUntil) then return dungeonsKept end
  if dungeonsKept and not step then refreshLater(); return dungeonsKept end
  local DP = RG.DungeonPage
  if DP then DP.loadingSeen = false end
  local list = {}
  local have = 0
  for _, d in ipairs(RG.PrepDungeons and RG.PrepDungeons(true) or {}) do
    if step then step() end
    local ok, st = pcall(RG.DungeonStanding, d.name)
    st = ok and st or { complete = false, checks = {} }
    list[#list + 1] = { name = d.name, from = d.from, to = d.to, st = st }
    if st.complete then have = have + 1 end
  end
  local p = part("dungeons", have, #list)
  p.list = list
  p.value = have .. " / " .. #list
  p.lines = { { "Completed", p.value } }
  dungeonsKept, dungeonsKey = p, key
  dungeonsUntil = DP and DP.loadingSeen and ((GetTime and GetTime() or 0) + 10) or nil
  return p
end

-- every recipe of a profession in the data, and the ones you know (the profession window shows only those)
local recTotalOf
local function recipeTotal(prof)
  if not recTotalOf then
    recTotalOf = {}
    for _, r in pairs(RG.RECIPES or {}) do if r.p then recTotalOf[r.p] = (recTotalOf[r.p] or 0) + 1 end end
  end
  return recTotalOf[prof] or 0
end
-- (a recipe's profession is the data's: what the window was read under isn't always there, as WoW Forever's client gives
-- the reader no profession name, and an entry kept from before then has none either)
local function recipesKnown(prof)
  local seen = RG.db and RG.db.recipeCol
  local n = 0
  for name in pairs(seen or {}) do
    local r = RG.RECIPES and RG.RECIPES[name]
    if r and r.p == prof then n = n + 1 end
  end
  return n, n > 0
end
local function known(name, prof)
  local e = RG.db and RG.db.recipeCol and RG.db.recipeCol[name]
  local r = RG.RECIPES and RG.RECIPES[name]
  return e ~= nil and r ~= nil and r.p == prof
end
-- A profession window read (ProfGuide.lua reads it half a second after it opens or changes) changes the recipes you
-- know: the whole is counted again, and the main window drawn again if it's open
local recipeGen = 0
do
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE", "TRADE_SKILL_LIST_UPDATE", "CRAFT_SHOW", "CRAFT_UPDATE", "NEW_RECIPE_LEARNED" }) do pcall(f.RegisterEvent, f, e) end
  local function after()
    recipeGen = recipeGen + 1
    if RG.RefreshUIQuiet then RG.RefreshUIQuiet() end
  end
  f:SetScript("OnEvent", function()
    if RG.CardsOnly and RG.CardsOnly() then return end
    if RG.Debounce then RG.Debounce("completionRecipes", 1, after) else after() end
  end)
end
-- the trainer's recipes (none of them sold or dropped) you can learn now and don't know yet
local function atTrainer(prof, skill)
  local n = 0
  for name, r in pairs(RG.RECIPES or {}) do
    if r.p == prof and not (RG.RECIPE_SRC and RG.RECIPE_SRC[name]) and (r.l or 0) <= skill and not known(name, prof) then n = n + 1 end
  end
  return n
end
local function mainProfessions()
  local mains, seen = {}, {}
  local learned = RG.Professions and RG.Professions() or {}
  for name in pairs(learned) do
    local P = RG.PROFESSIONS and RG.PROFESSIONS[name]
    if P and P.kind ~= "secondary" and not SIDE_SET[name] then mains[#mains + 1] = name; seen[name] = true end
  end
  table.sort(mains)
  -- (not learned yet: the ones you picked to level)
  if #mains < 2 and RG.Plans then
    for _, name in ipairs(RG.PROFESSION_LIST or {}) do
      if #mains < 2 and not seen[name] and not SIDE_SET[name] then
        local ok, yes = pcall(RG.Plans, name)
        if ok and yes then mains[#mains + 1] = name; seen[name] = true end
      end
    end
  end
  while #mains > 2 do table.remove(mains) end
  return mains
end
local function profsPart()
  local learned = RG.Professions and RG.Professions() or {}
  local list = {}
  local function add(name, main)
    local e = learned[name]
    local skill = e and min(e.rank or 0, CAP) or 0
    local rk, read = 0, false
    if name then rk, read = recipesKnown(name) end
    list[#list + 1] = { name = name, main = main, learned = e ~= nil, skill = skill, max = e and e.max or 0,
      rec = rk, recTotal = name and recipeTotal(name) or 0, read = read }
  end
  local mains = mainProfessions()
  for i = 1, 2 do add(mains[i], true) end
  for _, name in ipairs(SIDE) do add(name, false) end
  local skill, rec, recTotal = 0, 0, 0
  for _, e in ipairs(list) do skill = skill + e.skill; rec = rec + e.rec; recTotal = recTotal + e.recTotal end
  local p = part("profs", skill + rec, #list * CAP + recTotal)
  p.list, p.skill, p.skillMax, p.rec, p.recMax = list, skill, #list * CAP, rec, recTotal
  p.value = p.pct .. "%"
  p.lines = { { "Skill", thousands(skill) .. " / " .. thousands(#list * CAP) }, { "Recipes known", thousands(rec) .. " / " .. thousands(recTotal) } }
  return p
end

local function haveTier(state) return state == "equipped" or state == "owned" or state == "upgraded" end
local function gearPart()
  local bis, bisHave = {}, 0
  for _, inv in ipairs(BIS_SLOTS) do
    local ok, id, g = pcall(RG.BisTarget, inv)
    if ok and id then
      local where = RG.GoalHave and RG.GoalHave(id, inv) or nil
      bis[#bis + 1] = { inv = inv, id = id, g = g, have = where ~= nil, where = where }
      if where then bisHave = bisHave + 1 end
    end
  end
  local sets, tierHave, tierTotal = {}, 0, 0
  for _, set in ipairs(RG.TierList and RG.TierList() or {}) do
    local okP, prog = pcall(RG.TierProgress, set)
    local by = {}
    for _, pc in ipairs(okP and prog.pieces or {}) do
      local inv = RG.GoalSlotsFor and (RG.GoalSlotsFor(pc.id))[1]
      if inv then
        local cur = by[inv]
        if not cur or (haveTier(pc.state) and not haveTier(cur.state)) or (pc.state == "equipped" and cur.state ~= "equipped") then by[inv] = pc end
      end
    end
    local slots, h = {}, 0
    for _, inv in ipairs(BIS_SLOTS) do
      local pc = by[inv]
      if pc then
        slots[#slots + 1] = { inv = inv, id = pc.id, state = pc.state, have = haveTier(pc.state) }
        if haveTier(pc.state) then h = h + 1 end
      end
    end
    if #slots > 0 then
      -- (a class with more than one set of a tier, WoW Forever's raid sets with one a role, counts the one it has the
      -- most of: every class has the same number of pieces to get)
      local at
      for i, o in ipairs(sets) do if o.tier == set.tier then at = i end end
      local e = { tier = set.tier, name = set.half and "Class quest set" or set.name, slots = slots, have = h, total = #slots, set = set }
      if not at then
        sets[#sets + 1] = e
        tierHave, tierTotal = tierHave + h, tierTotal + #slots
      elseif h > sets[at].have then
        tierHave, tierTotal = tierHave - sets[at].have + h, tierTotal - sets[at].total + #slots
        sets[at] = e
      end
    end
  end
  local p = part("gear", bisHave + tierHave, #bis + tierTotal)
  p.bis, p.bisHave, p.sets, p.tierHave, p.tierTotal = bis, bisHave, sets, tierHave, tierTotal
  p.value = p.pct .. "%"
  p.lines = { { "Pre-Raid BiS", bisHave .. " / " .. #bis } }
  for _, s in ipairs(sets) do p.lines[#p.lines + 1] = { s.tier, s.have .. " / " .. s.total } end
  return p
end

local function raidsPart()
  noteLockouts()
  local list, cleared, open = {}, 0, 0
  local soonest
  for _, r in ipairs(RG.RAID_ORDER or {}) do
    local k = RG.db and RG.db.raidKills and RG.db.raidKills[r.raid] or {}
    local down = 0
    for _, b in ipairs(r.bosses or {}) do if k[b] then down = down + 1 end end
    local isOpenNow = isOpen(r)
    local done = #(r.bosses or {}) > 0 and down >= #r.bosses
    list[#list + 1] = { raid = r.raid, bosses = r.bosses or {}, down = down, cleared = done, open = isOpenNow, opens = opensOn(r) }
    if isOpenNow then
      open = open + 1
      if done then cleared = cleared + 1 end
    elseif r.opens and (not soonest or r.opens < soonest.opens) then soonest = r end
  end
  for _, r in ipairs(RG.RAID_LATER or {}) do list[#list + 1] = { raid = r.raid, bosses = {}, down = 0, later = true, open = false } end
  local p = part("raids", cleared, open)
  p.list = list
  if p.counted then p.value = cleared .. " / " .. open
  else p.value = soonest and ("Opens " .. opensOn(soonest)) or "None yet" end
  p.lines = {}
  for _, r in ipairs(list) do
    if r.open then p.lines[#p.lines + 1] = { r.raid, r.cleared and "Cleared" or (r.down .. " / " .. #r.bosses .. " bosses") }
    elseif r.later then p.lines[#p.lines + 1] = { r.raid, "Later" }
    else p.lines[#p.lines + 1] = { r.raid, "Opens " .. (r.opens or "") } end
  end
  return p
end

-- ---------------------------------------------------------------------------
-- The whole, kept until something it's made of changes
-- ---------------------------------------------------------------------------
local kept, keptKey, keptAt
local function keyNow() return tostring(RG.StateGen and RG.StateGen() or 0) .. ":" .. tostring(RG.BagGen and RG.BagGen() or 0) .. ":" .. today() .. ":" .. recipeGen end
local function buildPart(k)
  local builders = { level = levelPart, quests = questsPart, dungeons = dungeonsPart, profs = profsPart, gear = gearPart, raids = raidsPart }
  local ok, p = pcall(builders[k])
  if not ok then
    if RG.RecordError then pcall(RG.RecordError, "Completion " .. k .. ": " .. tostring(p)) end
    p = part(k, 0, 0); p.value = "?"; p.lines = {}
  end
  return p
end
local function assemble(parts)
  local sum, counted = 0, 0
  for _, k in ipairs(ORDER) do
    local p = parts[k]
    if p.counted then sum, counted = sum + p.frac, counted + 1 end
  end
  local frac = counted > 0 and (sum / counted) or 0
  local pct = floor(frac * 100 + 1e-9)
  local rank, nextRank = RANKS[1], nil
  for i, r in ipairs(RANKS) do
    if pct >= r[2] then rank = r; nextRank = RANKS[i + 1] end
  end
  return { parts = parts, order = ORDER, frac = frac, pct = pct, counted = counted,
    rank = { name = rank[1], from = rank[2] }, nextRank = nextRank and { name = nextRank[1], from = nextRank[2] } or nil }
end
-- (between each part when it's counted in slices, RG.CompletionWarm)
local function completionNow(between)
  local key = keyNow()
  if kept and keptKey == key then return kept end
  local parts = {}
  for _, k in ipairs(ORDER) do parts[k] = buildPart(k); if between then between() end end
  kept = assemble(parts)
  keptKey, keptAt = key, GetTime and GetTime() or 0
  return kept
end
function RG.Completion() return completionNow() end
function RG.CompletionForget() kept = nil; questsKept = nil; dungeonsKept = nil end

-- The slow parts (the quests: every quest in the data, and the dungeons) counted a few milliseconds a frame, then
-- done(true): RG.Completion is quick after it. The guild and everyone boards count this way after a level or a quest
-- handed in: at once it was a 100 ms frame in the game (StutterAlert, 2026-12-07). goOn() is asked before every slice:
-- false (a fight, a dungeon) stops it, done(false). A newer warm-up replaces one still going.
local warming
function RG.CompletionWarm(done, goOn)
  local stop = debugprofilestop or function() return 0 end
  local t0 = 0
  local co = coroutine.create(function()
    local function step() if stop() - t0 > 4 then coroutine.yield() end end
    questsPart(step)
    dungeonsPart(step)
    -- (the other parts one to a frame too, and kept: the count after it is quick. If the state moves meanwhile the
    -- key differs and RG.Completion counts again, as before.)
    completionNow(step)   -- (no pcall: Lua 5.1 can't yield across one)
  end)
  warming = co
  local resume
  resume = function()
    if warming ~= co then return end
    if goOn and not goOn() then warming = nil; return done(false) end
    t0 = stop()
    local ok, err = coroutine.resume(co)
    if ok and coroutine.status(co) ~= "dead" then
      if C_Timer and C_Timer.After then C_Timer.After(0, resume); return end
      while coroutine.status(co) ~= "dead" do ok, err = coroutine.resume(co); if not ok then break end end
    end
    warming = nil
    -- (a slow part that failed is counted and reported again by RG.Completion itself)
    if not ok and RG.RecordError then pcall(RG.RecordError, "Completion warm-up: " .. tostring(err)) end
    return done(true)
  end
  if RG.PerfWrap then resume = RG.PerfWrap("completion count", resume) end
  resume()
end

-- ---------------------------------------------------------------------------
-- What adds the most: each thing still to do, and how much of the whole it's worth
-- ---------------------------------------------------------------------------
local SLOT = { [1] = "head", [2] = "neck", [3] = "shoulders", [15] = "back", [5] = "chest", [9] = "wrists", [10] = "hands", [6] = "waist",
  [7] = "legs", [8] = "feet", [11] = "ring", [12] = "ring", [13] = "trinket", [14] = "trinket", [16] = "main hand", [17] = "off hand", [18] = "ranged" }
local HOW = { Quest = "quest", Dungeon = "dungeon drop", Crafted = "crafted", Vendor = "vendor", Reputation = "reputation", Raid = "raid drop", World = "world drop" }
local function itemName(id)
  if RG.BisPage and RG.BisPage.itemTexts then return (RG.BisPage.itemTexts(id)) end
  local n = RG.ItemInfo and RG.ItemInfo(id)
  return n or ("Item " .. tostring(id))
end
--- { kind = "item" | "prof" | "recipes" | "dungeon" | "raid", name, sub, gain (points of the whole, 0-100), part, id, inv,
--- tier, prof, place }, the most first
function RG.CompletionGains(n)
  local c = RG.Completion()
  local out = {}
  local function worth(p, points) return (p.counted and c.counted > 0) and (points / p.total / c.counted * 100) or 0 end
  -- gear: a missing piece of Pre-Raid BiS, and of each tier set (a piece in both is worth both)
  local g = c.parts.gear
  if g.counted then
    local inTier = {}
    for _, s in ipairs(g.sets or {}) do
      for _, sl in ipairs(s.slots) do if not sl.have then inTier[sl.id] = s.tier end end
    end
    local listed = {}
    for _, b in ipairs(g.bis or {}) do
      if not b.have then
        local tier = inTier[b.id]
        local how = b.g and HOW[b.g.how or ""]
        local sub = "Gear: best in slot, " .. (SLOT[b.inv] or "slot") .. (tier and (" and " .. tier) or "") .. (how and ("  ·  " .. how) or "")
        out[#out + 1] = { kind = "item", id = b.id, inv = b.inv, tier = tier, name = itemName(b.id), sub = sub, gain = worth(g, tier and 2 or 1), part = "gear" }
        listed[b.id] = true
      end
    end
    for _, s in ipairs(g.sets or {}) do
      for _, sl in ipairs(s.slots) do
        if not sl.have and not listed[sl.id] then
          listed[sl.id] = true
          out[#out + 1] = { kind = "item", id = sl.id, inv = sl.inv, tier = s.tier, name = itemName(sl.id), sub = "Gear: " .. s.tier .. ", " .. (SLOT[sl.inv] or "slot"), gain = worth(g, 1), part = "gear" }
        end
      end
    end
  end
  -- professions: skill to 300, and the recipes your trainer has for you now
  local pr = c.parts.profs
  for _, e in ipairs(pr.list or {}) do
    if e.name then
      if not e.learned then
        out[#out + 1] = { kind = "prof", prof = e.name, name = "Learn " .. e.name,
          sub = "Professions: 300 skill" .. (e.recTotal > 0 and (" and " .. e.recTotal .. " recipes") or "") .. " to come", gain = worth(pr, CAP), part = "profs" }
      elseif e.skill < CAP then
        out[#out + 1] = { kind = "prof", prof = e.name, name = e.name .. " " .. e.skill .. " → " .. CAP, sub = "Professions: skill", gain = worth(pr, CAP - e.skill), part = "profs" }
      end
      if e.learned and e.read then
        local t = atTrainer(e.name, e.skill)
        if t > 0 then
          out[#out + 1] = { kind = "recipes", prof = e.name, name = t .. (t == 1 and " recipe" or " recipes") .. " at your trainer", sub = "Professions: " .. e.name .. " recipes to learn now", gain = worth(pr, t), part = "profs" }
        end
      end
    end
  end
  -- level: each skill short of its most (a weapon not learned yet: its weapon master)
  local lp = c.parts.level
  for _, s in ipairs(lp.skills or {}) do
    if s.frac < 1 then
      local what = s.kind == "weapon" and "weapon skill" or (s.kind == "riding" and "riding" or "skill")
      local name, sub
      if not s.learned then
        name = "Learn " .. s.name
        sub = "Level: " .. what .. (s.kind == "weapon" and ", from a weapon master" or (s.kind == "riding" and ", Apprentice at 40, Journeyman at 60" or ""))
      else
        name = s.name .. " " .. s.rank .. " → " .. s.cap
        sub = "Level: " .. what .. (s.kind == "riding" and ", Journeyman Riding at 60" or (s.kind == "weapon" and ", rises as you fight with it" or ""))
      end
      out[#out + 1] = { kind = "skill", skill = s.name, learned = s.learned, weapon = s.kind == "weapon", icon = s.icon, name = name, sub = sub,
        gain = worth(lp, 1 - s.frac), part = "level" }
    end
  end
  -- dungeons: the ones not completed, those for your level and nearest done first (two at most: each is worth the same)
  local dg = c.parts.dungeons
  if dg.counted then
    local lvl = UnitLevel and UnitLevel("player") or 60
    local cands = {}
    for _, d in ipairs(dg.list or {}) do
      if not d.st.complete and (d.from or 0) <= lvl then
        local open = 0
        local why
        for _, ch in ipairs(d.st.checks or {}) do if not ch.ok then open = open + 1; why = why or ch.text end end
        cands[#cands + 1] = { d = d, open = open, why = why }
      end
    end
    table.sort(cands, function(a, b)
      if a.open ~= b.open then return a.open < b.open end
      return (a.d.to or 0) > (b.d.to or 0)
    end)
    for i = 1, min(2, #cands) do
      local e = cands[i]
      out[#out + 1] = { kind = "dungeon", place = e.d.name, name = e.d.name, sub = "Dungeons: " .. (e.why or "not completed"), gain = worth(dg, 1), part = "dungeons" }
    end
  end
  -- quests: a zone with quests left, at your level or below (one far above you is for later)
  local qp = c.parts.quests
  if qp and qp.counted then
    local lvl = UnitLevel and UnitLevel("player") or 60
    for _, z in ipairs(qp.zones or {}) do
      local left = z.total - z.have
      if left > 0 and z.level <= lvl + 2 then
        out[#out + 1] = { kind = "zone", zone = z.name, name = z.name, sub = "Quests: " .. left .. " left of " .. z.total, gain = worth(qp, left), part = "quests" }
      end
    end
  end
  -- raids: the open ones not cleared
  local rd = c.parts.raids
  if rd.counted then
    for _, r in ipairs(rd.list or {}) do
      if r.open and not r.cleared then
        out[#out + 1] = { kind = "raid", place = r.raid, name = r.raid, sub = "Raids: " .. r.down .. " of " .. #r.bosses .. " bosses down", gain = worth(rd, 1), part = "raids" }
      end
    end
  end
  -- (the same worth: in the order they were found, so the dungeon nearest completed stays ahead of its neighbours)
  for i, e in ipairs(out) do e.seq = i end
  table.sort(out, function(a, b)
    if math.abs(a.gain - b.gain) > 1e-6 then return a.gain > b.gain end
    return a.seq < b.seq
  end)
  if n then for i = #out, n + 1, -1 do out[i] = nil end end
  return out
end

--- the place to head for next: the first dungeon or raid of what adds the most, else the first dungeon for your level
--- still to complete
function RG.CompletionNextPlace()
  for _, e in ipairs(RG.CompletionGains()) do
    if e.place then return e end
  end
  return nil
end
