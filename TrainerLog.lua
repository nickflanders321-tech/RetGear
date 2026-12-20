-- Waypath+ trainer log: what each profession trainer you open teaches, for how much, from what skill and level. WoW
-- Forever has trainer recipes the Classic tables don't know (Apothecary Renferrel's Discolored Healing Potions), so the
-- generated data can miss who teaches a recipe:
--   * a recipe the data has but thinks comes from an item: once a trainer you've opened teaches it, the profession
--     route learns it from that trainer (RG.TrainersSeen, read by RG.RecipeLearn in ProfRoute.lua);
--   * /wp trainers: what you've seen that the data doesn't know, in tools/profs/forever_trainers.json's form, to add to
--     it by hand for everyone (the window gives no reagents, so a recipe the data lacks can't join a route by itself).
-- Account-wide (WaypathDB.trainerLog): a trainer teaches the same to every character, only the price is yours.
local _, RG = ...

-- (the ranks a trainer also sells: "Journeyman Alchemy" isn't a recipe; "Expert Campfire" is)
local RANK = { Apprentice = true, Journeyman = true, Expert = true, Artisan = true, Master = true }
local PROF = { Alchemy = true, Blacksmithing = true, Enchanting = true, Engineering = true, Leatherworking = true, Tailoring = true,
  Cooking = true, ["First Aid"] = true, Mining = true, Herbalism = true, Skinning = true, Fishing = true }
local function isRank(name)
  local r, p = name:match("^(%a+) (.+)$")
  return r and RANK[r] and PROF[p] or false
end

local function log()
  if not WaypathDB then return nil end
  WaypathDB.trainerLog = WaypathDB.trainerLog or {}
  return WaypathDB.trainerLog
end

local function npcID(guid)
  if type(guid) ~= "string" then return nil end
  local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
  if kind == "Creature" then return tonumber(id) end
end

-- recipe -> { { map, x, y, label, faction, cost = copper, lvl = level } } (built once, again after a new record)
local index
local function build()
  index = {}
  for nid, t in pairs(log() or {}) do
    if type(t) == "table" and t.m and t.r then
      for recipe, r in pairs(t.r) do
        index[recipe] = index[recipe] or {}
        table.insert(index[recipe], { t.m, t.x or 0.5, t.y or 0.5, t.n or ("NPC " .. nid), t.f or "AH", cost = r.c, lvl = r.l, npc = nid })
      end
    end
  end
end
--- the trainers you've seen teach a recipe: a list of spots with cost and level, or nil
function RG.TrainersSeen(recipe)
  if not index then build() end
  return index[recipe]
end

local function read()
  if IsTradeskillTrainer and not IsTradeskillTrainer() then return end
  if not (GetNumTrainerServices and GetTrainerServiceInfo) then return end
  local nid = npcID(UnitGUID and UnitGUID("npc"))
  local L = nid and log()
  if not L then return end
  local recipes, n = {}, 0
  for i = 1, GetNumTrainerServices() or 0 do
    local name, _, kind = GetTrainerServiceInfo(i)
    if name and kind ~= "header" and not isRank(name) then
      local skillName, skill = nil, nil
      if GetTrainerServiceSkillReq then skillName, skill = GetTrainerServiceSkillReq(i) end
      recipes[name] = { c = GetTrainerServiceCost and GetTrainerServiceCost(i) or nil, s = tonumber(skill),
        l = GetTrainerServiceLevelReq and tonumber(GetTrainerServiceLevelReq(i)) or nil, p = skillName }
      n = n + 1
    end
  end
  if n == 0 then return end
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local pos = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
  local x, y
  if pos then x, y = pos:GetXY() end
  local old = L[nid] or {}
  -- (the window lists what you don't know yet: keep what an earlier visit saw too)
  for k, v in pairs(old.r or {}) do if not recipes[k] then recipes[k] = v end end
  local fac = UnitFactionGroup and UnitFactionGroup("npc")
  L[nid] = { n = UnitName and UnitName("npc") or old.n, m = map or old.m, x = x and math.floor(x * 1000 + 0.5) / 10 or old.x,
    y = y and math.floor(y * 1000 + 0.5) / 10 or old.y, f = (fac == "Horde" and "H") or (fac == "Alliance" and "A") or "AH",
    t = time and time() or 0, r = recipes }
  index = nil
  if RG.ProfRouteReset then RG.ProfRouteReset() end
end

local f = CreateFrame("Frame")
for _, e in ipairs({ "TRAINER_SHOW", "TRAINER_UPDATE" }) do pcall(f.RegisterEvent, f, e) end
local due = false
local function onEvent()
  -- (TRAINER_UPDATE comes in bursts as the window fills: read once, a moment later)
  if due then return end
  due = true
  C_Timer.After(0.3, function() due = false; read() end)
end
f:SetScript("OnEvent", RG.PerfWrap and RG.PerfWrap("trainerlog", onEvent) or onEvent)

-- What you've seen that the data doesn't know: lines for tools/profs/forever_trainers.json (the craft spell to look up
-- by name in Forever's SkillLineAbility).
local function money(c)
  c = c or 0
  local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local out = {}
  if g > 0 then out[#out + 1] = g .. "g" end
  if s > 0 then out[#out + 1] = s .. "s" end
  if k > 0 or #out == 0 then out[#out + 1] = k .. "c" end
  return table.concat(out, " ")
end
function RG.TrainerLogExport()
  local byRecipe = {}
  for nid, t in pairs(log() or {}) do
    for recipe, r in pairs(t.r or {}) do
      local g = RG.RECIPES and RG.RECIPES[recipe]
      local own = RG.RECIPE_TRAINERS and RG.RECIPE_TRAINERS[recipe]
      if not (g and (g.t or own)) then
        local e = byRecipe[recipe] or { name = recipe, prof = r.p, skill = r.s, trainers = {}, seen = {}, have = g ~= nil }
        e.fee = math.max(e.fee or 0, r.c or 0)   -- (the dearest price seen: the others had a reputation discount)
        table.insert(e.trainers, nid)
        table.insert(e.seen, (t.n or ("NPC " .. nid)) .. " " .. money(r.c))
        byRecipe[recipe] = e
      end
    end
  end
  local names = {}
  for k in pairs(byRecipe) do names[#names + 1] = k end
  table.sort(names)
  local out = {}
  for _, k in ipairs(names) do
    local e = byRecipe[k]
    table.sort(e.trainers); table.sort(e.seen)
    out[#out + 1] = string.format('{"spell": 0, "name": "%s", "fee": %d, "skill": %d, "trainers": [%s], "seen": "%s%s"},',
      e.name:gsub('"', '\\"'), e.fee or 0, e.skill or 0, table.concat(e.trainers, ", "), table.concat(e.seen, ", "),
      (e.prof and (", " .. e.prof) or "") .. (e.have and ", data has it from an item" or ", not in the data"))
  end
  return out
end

local base = SlashCmdList.WAYPATH
SlashCmdList.WAYPATH = function(msg)
  local cmd = (msg or ""):match("^%s*(%S+)")
  if cmd and cmd:lower() == "trainers" then
    local n = 0
    for _ in pairs(log() or {}) do n = n + 1 end
    local lines = RG.TrainerLogExport()
    if #lines == 0 then
      RG.Print("Trainers seen: " .. n .. ". Nothing they teach is missing from Waypath+'s data.")
    elseif RG.ShowTrailBox then
      RG.ShowTrailBox("text", "Trainer recipes Waypath+ doesn't know (" .. #lines .. ", from " .. n .. " trainers)",
        table.concat(lines, "\n"), "Ctrl+A, then Ctrl+C. Post them on the issue tracker, or add them to tools/profs/forever_trainers.json (spell: look it up by name).")
    end
    return
  end
  return base(msg)
end
