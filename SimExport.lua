-- Waypath+ "Sim me" (Gear > Current Gear, the user's ask, 2026-12-04): your character for the WoW Forever simulator,
-- wowsims/forever (https://www.wowsims.com/forever/). The game can't run the sim, so this writes what the sim's
-- "Import > Addon" box reads: your class, race, level, talents, professions and the gear you wear (each piece's item,
-- enchant and random suffix). It is the format of wowsims' own exporter add-on (github.com/wowsims/exporter, MIT);
-- the talent order is SimTalents.lua's. Your name and realm are left out: the sim doesn't need them. On Current Gear's
-- 2nd spec switch it writes that spec's set instead of what you wear (the user's ask, the same day).
local _, RG = ...
local SE = {}
RG.SimExport = SE

-- the sim's gear slots, in its order (head, neck, shoulders, back, chest, wrists, hands, waist, legs, feet, the
-- rings, the trinkets, main hand, off hand, ranged)
SE.SLOTS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }

-- the sim's page for your main spec: one per spec where the sim has one, else one per role
local PAGE = {
  WARRIOR = { arms = "warrior/dps", fury = "warrior/dps", prot = "warrior/protection" },
  PALADIN = { holy = "paladin/holy", prot = "paladin/protection", ret = "paladin/retribution" },
  HUNTER = "hunter/dps", ROGUE = "rogue/dps", MAGE = "mage/dps", WARLOCK = "warlock/dps",
  PRIEST = { disc = "priest/healer", holy = "priest/healer", shadow = "priest/dps" },
  SHAMAN = { ele = "shaman/elemental", enh = "shaman/enhancement", resto = "shaman/restoration" },
  DRUID = { balance = "druid/balance", feral = "druid/feralcat", bear = "druid/feralbear", resto = "druid/restoration" },
}
SE.SITE = "https://www.wowsims.com/forever/"
function SE.page(cls, key)
  local p = PAGE[cls or ""]
  if type(p) == "table" then p = p[key or ""] end
  return p
end

-- the professions the sim knows (it refuses an import with any other)
local PROFS = { Alchemy = true, Blacksmithing = true, Enchanting = true, Engineering = true, Herbalism = true,
  Leatherworking = true, Mining = true, Skinning = true, Tailoring = true }

-- the sim's name for your race: the game's file name, Undead for "Scourge"; Skyborne is one race a faction in the sim
local function raceName()
  local localized, file = UnitRace("player")
  local names = ((file or "") .. " " .. (localized or "")):lower()
  if names:find("skyborne") then
    local compact = names:gsub("[%s_%-]", "")
    if compact:find("highorder") then return "HighOrderSkyborne" end
    if compact:find("windshaper") then return "WindshaperSkyborne" end
    return UnitFactionGroup("player") == "Horde" and "WindshaperSkyborne" or "HighOrderSkyborne"
  end
  return file and (file:gsub("Scourge", "Undead")) or nil
end

-- your talents as the sim writes them, "0500032-05-3": a digit a talent, a tree each, trailing zeroes cut. Empty when
-- the game can't say (no C_Traits, or the talents haven't loaded).
local function talentRanks()
  local CT, TR = C_ClassTalents, C_Traits
  if not (CT and CT.GetActiveConfigID and TR and TR.GetConfigInfo and TR.GetTreeNodes and TR.GetNodeInfo and TR.GetEntryInfo) then return nil end
  local cfg = CT.GetActiveConfigID()
  local info = cfg and TR.GetConfigInfo(cfg)
  if not (info and info.treeIDs) then return nil end
  local ranks = {}
  for _, tree in ipairs(info.treeIDs) do
    for _, node in ipairs(TR.GetTreeNodes(tree) or {}) do
      local n = TR.GetNodeInfo(cfg, node)
      local rank = n and (n.currentRank or n.ranksPurchased) or 0
      if rank > 0 and n.activeEntry then
        local e = TR.GetEntryInfo(cfg, n.activeEntry.entryID)
        if e and e.definitionID then ranks[e.definitionID] = rank end
      end
    end
  end
  return ranks
end
function SE.talents(cls, ranks)
  local trees = RG.SIM_TALENTS and RG.SIM_TALENTS[cls or ""]
  if not (trees and ranks) then return "" end
  local out = {}
  for t, ids in ipairs(trees) do
    local d = {}
    for i, id in ipairs(ids) do d[i] = tostring(math.min(9, ranks[id] or 0)) end
    out[t] = (table.concat(d):gsub("0+$", ""))
  end
  return (table.concat(out, "-"):gsub("%-+$", ""))
end
-- the tree (1-3, in the game's order, as a spec's tab in Classes/Specs.lua) with the most of your points
function SE.mainTree(cls, ranks)
  local trees = RG.SIM_TALENTS and RG.SIM_TALENTS[cls or ""]
  if not (trees and ranks) then return nil end
  local best, most = nil, 0
  for t, ids in ipairs(trees) do
    local sum = 0
    for _, id in ipairs(ids) do sum = sum + (ranks[id] or 0) end
    if sum > most then best, most = t, sum end
  end
  return best
end

-- a worn piece: its item, enchant and random suffix, read from its link ("item:id:enchant:gem1:gem2:gem3:gem4:suffix")
function SE.itemOf(link)
  local s = type(link) == "string" and link:match("item:[%-%d:]*")
  if not s then return nil end
  local f = {}
  for part in (s .. ":"):gmatch("([^:]*):") do f[#f + 1] = part end
  local id = tonumber(f[2])
  if not id or id <= 0 then return nil end
  local it = { id = id }
  local ench, suffix = tonumber(f[3]), tonumber(f[8])
  if ench and ench ~= 0 then it.enchant = ench end
  if suffix and suffix ~= 0 then it.random_suffix = suffix end
  return it
end

-- ---------------------------------------------------------------------------
-- JSON (the keys in a fixed order, so the same character always gives the same text)
-- ---------------------------------------------------------------------------
local function str(s)
  s = tostring(s):gsub('[%c"\\]', function(c)
    if c == '"' then return '\\"' elseif c == "\\" then return "\\\\" elseif c == "\n" then return "\\n" end
    return string.format("\\u%04x", c:byte())
  end)
  return '"' .. s .. '"'
end
local function num(n) return (n == math.floor(n)) and string.format("%d", n) or tostring(n) end
local function item(it)
  if not it then return "null" end
  local p = {}
  if it.enchant then p[#p + 1] = '"enchant":' .. num(it.enchant) end
  p[#p + 1] = '"id":' .. num(it.id)
  if it.random_suffix then p[#p + 1] = '"random_suffix":' .. num(it.random_suffix) end
  return "{" .. table.concat(p, ",") .. "}"
end

--- what the sim's Import > Addon box reads, and the sim's page for your spec (nil without one). With spec and links:
--- another spec's set in place of your main spec and what you wear ({ [inventory slot] = item link }: Current Gear's
--- 2nd spec switch); its talents only when the ones you're in now are mostly in its tree.
function SE.build(spec, links)
  local _, cls = UnitClass("player")
  cls = cls or RG.PLAYER_CLASS or ""
  local ms = spec or (RG.MainSpec and RG.MainSpec())
  local key = ms and ms.key
  local ver = RG.VERSION or "dev"
  local profs = {}
  local have = RG.Professions and RG.Professions() or {}
  local names = {}
  for name in pairs(have) do if PROFS[name] then names[#names + 1] = name end end
  table.sort(names)
  for _, name in ipairs(names) do profs[#profs + 1] = '{"level":' .. num(have[name].rank or 0) .. ',"name":' .. str(name) .. "}" end
  local items, worn = {}, 0
  for i, slot in ipairs(SE.SLOTS) do
    local link
    if links then link = links[slot] else link = GetInventoryItemLink("player", slot) end
    local it = SE.itemOf(link)
    if it then worn = worn + 1 end
    items[i] = item(it)
  end
  local okT, ranks = pcall(talentRanks)
  ranks = okT and ranks or nil
  local otherTree = false
  if spec and ranks and SE.mainTree(cls, ranks) ~= spec.tab then ranks, otherTree = nil, true end
  local talents = SE.talents(cls, ranks)
  local p = {}
  p[#p + 1] = '"version":' .. str("Waypath+ " .. ver)
  p[#p + 1] = '"flavor":"forever"'
  p[#p + 1] = '"unit":"player"'
  p[#p + 1] = '"class":' .. str(cls:lower())
  local race = raceName()
  if race then p[#p + 1] = '"race":' .. str(race) end
  p[#p + 1] = '"level":' .. num(UnitLevel("player") or 1)
  p[#p + 1] = '"spec":' .. str(key or "")
  p[#p + 1] = '"talents":' .. str(talents)
  p[#p + 1] = '"professions":[' .. table.concat(profs, ",") .. "]"
  p[#p + 1] = '"gear":{"items":[' .. table.concat(items, ",") .. "]}"
  local page = SE.page(cls, key)
  return "{" .. table.concat(p, ",") .. "}", page and (SE.SITE .. page) or SE.SITE, { worn = worn, talents = talents ~= "", otherTree = otherTree }
end

--- the copy box: the text, and where to paste it (spec, links: another spec's set, as SE.build)
function SE.show(spec, links)
  local text, url, about = SE.build(spec, links)
  local note = "Open " .. url:gsub("^https://", "") .. ", then Import > Addon and paste."
  if about.otherTree then note = note .. " You're not in your " .. spec.name .. " talents now: set them on the sim."
  elseif not about.talents then note = note .. " Your talents couldn't be read: set them on the sim." end
  if RG.ShowTrailBox then RG.ShowTrailBox("text", "Sim me" .. (spec and ("  \194\183  " .. spec.name) or "") .. "  \194\183  Ctrl+A, then Ctrl+C to copy", text, note) end
end
