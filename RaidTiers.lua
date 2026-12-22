-- Waypath+ tier sets: where each piece comes from, for the Tier sets page (RaidUI.lua) and the "where to get it"
-- pop-up (SourceInfo.lua). The gear lists say who drops or gives a piece (WoW Forever's own names); TierData.lua
-- (tools/tiers/gen.py) adds Classic's drop chances, every boss a token drops from, and how a token is handed in.
local _, RG = ...

local function trim(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

--- "17%", "under 1%", or nil
function RG.TierChance(ch)
  if not ch or ch <= 0 then return nil end
  if ch < 1 then return "under 1%" end
  return math.floor(ch + 0.5) .. "%"
end

-- the dungeon page that lists this boss ("Blackrock Spire" is two pages, Stratholme two sides), and the boss on it
local found = {}
function RG.TierDungeon(zone, boss)
  if not zone or zone == "" then return nil end
  local key = zone .. "|" .. tostring(boss)
  local got = found[key]
  if got == nil then
    got = false
    local named
    for _, d in ipairs(RG.PrepDungeons and RG.PrepDungeons(true) or {}) do
      if d.name == zone or d.name:find(zone, 1, true) or zone:find(d.name, 1, true) then
        named = named or d.name
        for i, b in ipairs(RG.DungeonBosses and RG.DungeonBosses(d.name) or {}) do
          if b.n == boss and not got then got = { d.name, i } end
        end
      end
    end
    got = got or (named and { named }) or false
    found[key] = got
  end
  if got then return got[1], got[2] end
end

local function entrance(place)
  local w = RG.WAYPOINTS and RG.WAYPOINTS.dungeons
  return w and w[place] or nil
end

--- how a token piece is handed in: TierData.lua's { quest id, title, npc, where, rep, needs, wp } (Classic's tokens), else,
--- for a raid list entry naming its token's quest (g.tq: WoW Forever's raid sets, Loren Ravenlock in Mount Hyjal), the
--- same built from that quest's own data (Objectives.lua: who takes it, where, and every item it asks for); nil if neither
local fromQuest = {}
function RG.TierTurnin(id, g)
  local info = id and RG.TIER_INFO and RG.TIER_INFO[id]
  if info and info.turnin then return info.turnin end
  local qid = g and g.tq
  local q = qid and RG.QDATA and RG.QDATA[qid]
  if not q then return nil end
  if fromQuest[qid] then return fromQuest[qid] end
  local e = q.e or q.s or {}
  local needs = {}
  for _, o in ipairs(q.o or {}) do
    if o[1] == "i" and o[6] then needs[#needs + 1] = { o[6], 1, o[2] or ("item " .. o[6]) } end
  end
  local t = { qid, q.n or "", e[4] or "", (e[1] and RG.MapZone and RG.MapZone(e[1])) or "", needs = needs,
    wp = e[1] and { e[1], e[2], e[3] } or nil, forever = true }
  fromQuest[qid] = t
  return t
end

--- Where a tier piece comes from: { places = { { place, who, chance, kind, wp, dungeon, boss, note }, ... },
--- turnin = { quest, title, npc, where, wp, rep, needs } or nil, token = the token's name or nil }
--- kind: "raid", "token", "trash", "dungeon", "quest", "vendor", "world", "ah", "other"
function RG.TierWhere(id, g)
  g = g or (RG.TierSource and RG.TierSource(id))
  local info = RG.TIER_INFO and RG.TIER_INFO[id]
  local places, seen = {}, {}
  local out = { places = places }
  local function add(p)
    local key = p.place .. "|" .. p.who
    if seen[key] then return seen[key] end
    seen[key] = p
    p.wp = p.wp or entrance(p.place)
    places[#places + 1] = p
    return p
  end
  local t = RG.TierTurnin(id, g)
  if t then
    out.turnin = { quest = t[1], title = t[2], npc = t[3], where = t[4], rep = t.rep, needs = t.needs, wp = t.wp, forever = t.forever }
    -- (a turn-in inside a raid: its entrance is the way there)
    if not out.turnin.wp then
      local raid = t[4]:match("^inside t?h?e? ?(.+)$")
      if raid then out.turnin.wp = entrance(raid) end
    end
  end
  if not g then
    -- (a piece no gear list carries, Magister's Mantle say: the gear generator leaves out a drop from a boss QuestieDB
    -- gives rank 0, Ras Frostwhisper. The tier data still says where it drops, from whom and how often, so Where to go
    -- and the panel don't say "Source not listed": the user's screenshot of 2026-12-05, Scholomance "1 piece for you")
    for _, w in ipairs(info and info.world or {}) do
      local dun, i = RG.TierDungeon(w[1], w[3])
      local b = dun and i and RG.DungeonBosses and RG.DungeonBosses(dun)[i]
      if b then
        local chance = w[2]
        for _, it in ipairs(b.loot or {}) do if it[1] == id and it[4] then chance = it[4] end end
        add({ place = w[1], who = w[3], kind = "dungeon", chance = chance, dungeon = dun, boss = i, display = RG.DungeonBossDisplay and RG.DungeonBossDisplay(b) or nil })
      else
        add({ place = w[1], who = w[3], kind = "world", chance = w[2], dungeon = dun })
      end
    end
    return out
  end
  local how = g.how
  if how == "Raid" then
    local boss, tok = RG.RaidBossOf(g.src)
    out.token = tok
    local kind = tok and "token" or "raid"
    local chances = {}
    for _, d in ipairs(info and info.drops or {}) do chances[d[1]] = d end
    local function addBoss(raid, name)
      if name == "Raid trash" then
        local tr = info and info.trash
        add({ place = raid, who = "Trash", kind = "trash", chance = tr and tr[1] == raid and tr[2] or nil, note = tr and tr[3] or nil })
      else
        local d = chances[name]
        add({ place = raid, who = name, kind = kind, chance = d and d[3] or nil, display = d and d[4] or nil })
      end
    end
    addBoss(g.zone, boss)
    for _, a in ipairs(g.also or {}) do
      if a.zone and a.zone ~= "" then addBoss(a.zone, (RG.RaidBossOf(a.src))) end
    end
    for _, d in ipairs(info and info.drops or {}) do addBoss(d[2], d[1]) end
  elseif how == "Dungeon" or how == "Chest" or how == "Drop" then
    local function addDungeon(zone, src)
      local who = trim(src):gsub("^Drops from ", "")
      local dun, i = RG.TierDungeon(zone, who)
      local chance
      local b = dun and i and RG.DungeonBosses(dun)[i]
      for _, it in ipairs(b and b.loot or {}) do if it[1] == id then chance = it[4] end end
      add({ place = (zone and zone ~= "") and zone or "A dungeon", who = who, kind = "dungeon", chance = chance, dungeon = dun, boss = i, display = b and RG.DungeonBossDisplay(b) or nil })
    end
    addDungeon(g.zone, g.src)
    for _, a in ipairs(g.also or {}) do
      if a.how == "Dungeon" then addDungeon(a.zone, a.src)
      elseif tostring(a.zone):find("Auction House", 1, true) then add({ place = "Auction House", who = "Anyone can sell it", kind = "ah" }) end
    end
  elseif how == "Quest" or how == "Vendor" or how == "Rare mob" or how == "Reputation" then
    local d = RG.DescribeSource and RG.DescribeSource(g)
    local who = trim(g.src)
    if how == "Quest" then who = "Quest: " .. who:gsub("%s*%(.-%)$", "")
    elseif how == "Vendor" then who = "Sold by " .. who end
    local place = trim(g.zone)
    add({ place = place ~= "" and place or how, who = who, kind = how == "Quest" and "quest" or (how == "Vendor" and "vendor" or "other"), wp = d and d.wp or false,
      -- (who starts it, your status, what to do first: as the "where to get it" pop-up says it)
      lines = how ~= "Rare mob" and d and d.lines or nil })
  elseif how == "BoE" or how == "AH" then
    for _, w in ipairs(info and info.world or {}) do
      add({ place = w[1], who = w[3], kind = "world", chance = w[2], dungeon = RG.TierDungeon(w[1]) })
    end
    add({ place = "Auction House", who = "Anyone can sell it", kind = "ah" })
  else
    local steps = RG.RouteSteps and RG.RouteSteps(g) or { how or "?" }
    add({ place = steps[1] or "?", who = steps[2] or trim(g.src), kind = "other" })
  end
  for _, p in ipairs(places) do if p.wp == false then p.wp = nil end end
  return out
end

--- One line on where a piece comes from: "Molten Core  ·  Garr  ·  17%"
function RG.TierLine(where)
  local p = where.places[1]
  if not p then return "Source not listed" end
  local dot = "  \194\183  "
  if p.kind == "token" then
    local who = {}
    for _, q in ipairs(where.places) do if q.kind == "token" and q.place == p.place and #who < 3 then who[#who + 1] = q.who end end
    return p.place .. dot .. "token from " .. table.concat(who, ", ")
  end
  if p.kind == "world" then
    return p.place .. " (any of its creatures: " .. (RG.TierChance(p.chance) or "rarely") .. ")" .. dot .. "or the Auction House"
  end
  local who = p.kind == "trash" and "its other creatures" or p.who
  local ch = RG.TierChance(p.chance)
  local more = 0
  for i = 2, #where.places do if where.places[i].kind == p.kind then more = more + 1 end end
  return p.place .. dot .. who .. (more > 0 and (" +" .. more .. " more") or "") .. (ch and (dot .. ch) or "")
end

-- ---------------------------------------------------------------------------
-- What you have for a turn-in
-- ---------------------------------------------------------------------------
function RG.TierCount(itemID)
  local f = C_Item and C_Item.GetItemCount or GetItemCount
  if not f then return 0 end
  local ok, n = pcall(f, itemID, true)
  return ok and tonumber(n) or 0
end
local STANDING = { { 42000, "Exalted" }, { 21000, "Revered" }, { 9000, "Honored" }, { 3000, "Friendly" }, { 0, "Neutral" } }
--- your reputation with a faction (points above neutral, and its name for that), or nil if the game doesn't say
function RG.TierStanding(factionID)
  local value
  if GetFactionInfoByID then
    local ok, name, _, _, _, _, points = pcall(GetFactionInfoByID, factionID)
    if ok and name then value = tonumber(points) end
  end
  if not value and C_Reputation and C_Reputation.GetFactionDataByID then
    local ok, d = pcall(C_Reputation.GetFactionDataByID, factionID)
    if ok and d then value = tonumber(d.currentStanding) end
  end
  if not value then return nil end
  for _, s in ipairs(STANDING) do if value >= s[1] then return value, s[2] end end
  return value, "below Neutral"
end

--- is everything for the turn-in in your bags or bank?
function RG.TierReady(turnin)
  for _, n in ipairs(turnin and turnin.needs or {}) do
    if RG.TierCount(n[1]) < n[2] then return false end
  end
  return turnin ~= nil
end
