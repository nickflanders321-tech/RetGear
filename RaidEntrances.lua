-- Waypath+ raid entrances (hand-written data), and the tracker's Raids mode going to one: the user's picks of 2026-12-09.
-- The tracker's mode "Raid Prep" became "Raids": Raid Prep (Onyxia's Lair's attunement, Attunement.lua) is one part of
-- it, and a raid picked from its menu leads to that raid's entrance (a raid with more than one asks which, nearest
-- first). Journey > Raids has the same entrances on a raid's page, with Guide me.
--
-- Where the entrances come from: only places checked against Wowhead or warcraft.wiki.gg (the user's pick), or WoW
-- Forever's own data (the client's, QuestieDB's Forever data). A raid whose entrance has no checked spot yet names its zone only: no arrow, the travel tip there.
--   Onyxia's Lair: Dustwallow Marsh 52.6, 76.8 (QuestieDB's Forever dungeons, the same spot as the client's own map
--     marker, AreaPOI 1094 "Onyxia's Lair").
--   The Barrow Deeps: entrances from Mount Hyjal, Winterspring and Blackmaw Hold (Blizzard's announcement). Through
--     Blackmaw Hold goes to that dungeon's entrance (Waypoints.lua's, checked 2026-11-09). Winterspring: the user's own
--     visit (2026-12-09): the cave's mouth at 49.1, 46.7 and the portal inside it at about 50.9, 54.3 (the guides' guesses
--     disagreed). Mount Hyjal: 68.9, 62.5 in the Tainted Foothills, from guide sites (Icy Veins 68.87, 62.47; others 70, 62),
--     the user's call of 2026-12-16 as no checked source has it yet (Wowhead, the wiki, the client and both quest
--     databases have none); the user is to check it in game, as with Winterspring, where the guides were a few points off.
--   Hyjal Summit: Mount Hyjal 84.0, 33.5, past Nordrassil: the spot of "Find the entrance to Hyjal Summit", quest 96494
--     Gathering Storm's objective in QuestieDB's Forever data (Objectives.lua). (QuestieDB's dungeon entrance named
--     "Hyjal Summit" is the Caverns of Time raid in Tanaris, not this one: tools/waypoints leaves it out.)
-- An entrance: label (what the menu says), zone, wp = { uiMapID, x, y, name } or a dungeon whose entrance it is
-- (via = "Blackmaw Hold"), inner = { uiMapID, x, y, name } (the portal inside a cave: the arrow goes there once you're at
-- the cave's mouth), note (a line under it).
local _, RG = ...

RG.RAID_ENTRANCES = {
  ["Onyxia's Lair"] = {
    { label = "Wyrmbog, Dustwallow Marsh", zone = "Dustwallow Marsh", wp = { 1445, 52.6, 76.8, "Onyxia's Lair entrance" },
      note = "The cave in the Wyrmbog, south of Theramore. Needs the Drakefire Amulet." },
  },
  ["The Barrow Deeps"] = {
    { label = "Tainted Foothills, Mount Hyjal", zone = "Mount Hyjal", wp = { 2482, 68.9, 62.5, "Barrow Deeps entrance (Mount Hyjal)" },
      note = "Up a ramp in the north of the Tainted Foothills. The Tainted Foothills flight point is the nearest." },
    { label = "Winterspring cave", zone = "Winterspring", wp = { 1452, 49.1, 46.7, "Barrow Deeps cave (Winterspring)" },
      inner = { 1452, 50.9, 54.3, "Barrow Deeps portal" },
      note = "The portal is inside the cave, to the south." },
    { label = "Through Blackmaw Hold", zone = "Azshara", via = "Blackmaw Hold", note = "Its way in is inside the Blackmaw Hold dungeon, in Azshara." },
  },
  ["Hyjal Summit"] = {
    { label = "Nordrassil, Mount Hyjal", zone = "Mount Hyjal", wp = { 2482, 84.0, 33.5, "Hyjal Summit entrance" },
      note = "Past Nordrassil, at the top of Mount Hyjal. The Summit of Eternity flight point is the nearest." },
  },
}

local GOLD, GREY = RG.COLORS.GOLD, RG.COLORS.GREY
local function dist(ax, ay, bx, by) local dx, dy = ax - bx, ay - by; return math.sqrt(dx * dx + dy * dy) end

-- an entrance's spot: its own, or the entrance of the dungeon it goes through
local function wpOf(e)
  if e.wp then return e.wp end
  if e.via then
    local w = RG.WAYPOINTS and RG.WAYPOINTS.dungeons and RG.WAYPOINTS.dungeons[e.via]
    if w then return { w[1], w[2], w[3], e.via .. " entrance" } end
  end
  return nil
end

--- A raid's entrances, nearest first (the ones with a spot), then the ones known only by their zone:
--- { { i (its place in RG.RAID_ENTRANCES), label, zone, wp, note, yards }, ... }
function RG.RaidEntrances(raid)
  local out = {}
  local cc, ax, ay
  if RG.PlayerWorld then cc, ax, ay = RG.PlayerWorld() end
  for i, e in ipairs(RG.RAID_ENTRANCES[raid] or {}) do
    local wp = wpOf(e)
    local x = { i = i, label = e.label, zone = e.zone, wp = wp, inner = e.inner, note = e.note }
    if wp and cc and RG.ToWorld then
      local c2, x2, y2 = RG.ToWorld(wp[1], wp[2], wp[3])
      if c2 and c2 == cc then x.yards = dist(ax, ay, x2, y2) end
    end
    out[#out + 1] = x
  end
  table.sort(out, function(a, b)
    if (a.wp ~= nil) ~= (b.wp ~= nil) then return a.wp ~= nil end
    if (a.yards ~= nil) ~= (b.yards ~= nil) then return a.yards ~= nil end
    if a.yards and b.yards and a.yards ~= b.yards then return a.yards < b.yards end
    return a.i < b.i
  end)
  return out
end
local function entranceAt(raid, i)
  for _, e in ipairs(RG.RaidEntrances(raid)) do if e.i == i then return e end end
  return nil
end

-- (Raid Prep once you're attuned: nothing left to do for it but go there. It said "Attuned" with no arrow: the user's
-- report of 2026-12-30.)
local ONYXIA = "Onyxia's Lair"
local ATTUNED = { raid = ONYXIA, i = 1 }

--- What the tracker's Raids mode goes for: nil = Raid Prep (Onyxia's Lair's attunement, until you have it), else
--- { raid, i } (the entrance)
function RG.RaidGo()
  local g = RG.db and RG.db.raidGo
  if g and g.raid and RG.RAID_ENTRANCES[g.raid] and RG.RAID_ENTRANCES[g.raid][g.i or 0] then return g end
  if RG.Attuned() then return ATTUNED end
  return nil
end
--- Go to a raid's entrance (raid nil: back to Raid Prep; attuned already, Onyxia's Lair's). The tracker switches to Raids.
function RG.SetRaidGo(raid, i)
  if not RG.db then return end
  RG.db.raidGo = raid and { raid = raid, i = i or 1 } or nil
  if RG.ForgetNextStep then RG.ForgetNextStep() end
  if RG.SetTrackerView then RG.SetTrackerView("raid") end
  local g = RG.RaidGo()
  local e = g and entranceAt(g.raid, g.i)
  if e and e.wp and RG.Follow then RG.Follow(e.wp) end
  if RG.Touch then RG.Touch() end
end

--- The "which entrance?" menu (nearest first); a raid with one entrance goes straight there.
function RG.RaidEntranceMenu(raid, anchor)
  local list = RG.RaidEntrances(raid)
  if #list <= 1 then RG.SetRaidGo(raid, list[1] and list[1].i or 1) return end
  local cur = RG.RaidGo()
  local e = { { raid .. ": which entrance?", head = true } }
  for _, x in ipairs(list) do
    local on = cur and cur.raid == raid and cur.i == x.i
    local right = x.yards and (GREY .. math.floor(x.yards + 0.5) .. " yd|r") or (not x.wp and (GREY .. "spot not known yet|r")) or nil
    local i = x.i
    e[#e + 1] = { (on and GOLD or "|cffffffff") .. x.label .. "|r", function() RG.SetRaidGo(raid, i) end, right = right }
  end
  if RG.ShowMenu then RG.ShowMenu(e, nil, anchor) end
end

--- In that raid now? (its instance's name)
local function inRaid(raid)
  if not (IsInInstance and IsInInstance()) then return false end
  if GetInstanceInfo then
    local ok, name = pcall(GetInstanceInfo)
    if ok and name == raid then return true end
  end
  return (RG.ZoneName and RG.ZoneName()) == raid
end

--- The tracker's step card and arrow while it goes to a raid's entrance (Guide.lua); false when Raid Prep is on.
function RG.RaidGoObjective(obj)
  local g = RG.RaidGo()
  if not g then return false end
  local e = entranceAt(g.raid, g.i)
  if not e then return false end
  obj.kind = "raid"
  obj.reqs = {}
  obj.count, obj.index = 1, 1
  if inRaid(g.raid) then
    obj.key = "raid:go:" .. g.raid .. ":in"
    obj.text = "In " .. g.raid
    obj.why = "You're in. Pick Raid Prep or another raid at the top of the tracker."
    return true
  end
  -- (a portal inside a cave: the cave's mouth first, then the portal, once you've been within 40 yards of the mouth)
  if e.inner and not g.inside and e.wp and RG.PlayerWorld and RG.ToWorld then
    local cc, ax, ay = RG.PlayerWorld()
    local c2, x2, y2 = RG.ToWorld(e.wp[1], e.wp[2], e.wp[3])
    if cc and c2 == cc and dist(ax, ay, x2, y2) < 40 then g.inside = true end
  end
  local inside = e.inner and g.inside
  obj.key = "raid:go:" .. g.raid .. ":" .. g.i .. (inside and ":in" or "")
  obj.qtitle = g.raid
  obj.wp = inside and e.inner or e.wp
  if inside then
    obj.text = "Go to the " .. g.raid:gsub("^The ", "") .. " portal"
    obj.qline = e.label .. ": the portal inside"
    obj.why = e.note or (g.raid .. "'s portal.")
  elseif e.wp then
    obj.text = "Go to the " .. g.raid:gsub("^The ", "") .. " entrance"
    obj.qline = e.label
    obj.why = e.note or (g.raid .. "'s entrance: " .. e.label .. ".")
  else
    obj.text = "Go to " .. e.zone
    obj.qline = e.label .. GREY .. "  (the exact spot isn't known yet)|r"
    local tip = RG.TravelSummary and RG.TravelSummary(e.zone)
    obj.why = (e.note and (e.note .. " ") or "") .. "Waypath+ doesn't have the exact spot of this entrance yet." .. (tip and ("\n" .. tip) or "")
  end
  return true
end

--- The tracker's lines for the raid it goes to: the entrance (click: the arrow, or pick another), and the bosses
--- killed this week. Returns { { text, right, tip, onClick }, ... } (Tracker.lua draws them).
function RG.RaidGoLines()
  local g = RG.RaidGo()
  if not g then return nil end
  local e = entranceAt(g.raid, g.i)
  if not e then return nil end
  local out = {}
  if g.raid == ONYXIA and RG.Attuned() then out[1] = { text = RG.COLORS.GREEN .. "Attuned: the Drakefire Amulet opens it.|r" } end
  local many = #(RG.RAID_ENTRANCES[g.raid] or {}) > 1
  out[#out + 1] = { text = (e.wp and "|cffffffff" or GREY) .. "Entrance: " .. e.label .. "|r",
    right = e.yards and (GREY .. math.floor(e.yards + 0.5) .. " yd|r") or (not e.wp and (GREY .. "spot not known|r")) or nil,
    tip = GOLD .. g.raid .. "|r\n" .. GREY .. (e.note or e.label) .. (e.wp and "" or "\nThe exact spot isn't known yet: head for " .. e.zone .. ".") .. "|r\n\n" ..
      (e.wp and (GOLD .. "Click:|r the arrow to it") or "") .. (many and ((e.wp and "  ·  " or "") .. GOLD .. "Right-click:|r another entrance") or ""),
    onClick = e.wp and function() if RG.Follow then RG.Follow(e.wp) end end or nil,
    onRightClick = many and function() RG.RaidEntranceMenu(g.raid) end or nil }
  for _, r in ipairs(RG.RAID_ORDER or {}) do
    if r.raid == g.raid then
      local killed = 0
      for _, b in ipairs(r.bosses or {}) do if RG.RaidCleared and RG.RaidCleared(r.raid, b) then killed = killed + 1 end end
      local names = {}
      for i, b in ipairs(r.bosses or {}) do
        local k = RG.RaidCleared and RG.RaidCleared(r.raid, b)
        names[#names + 1] = (k and GREY or "|cffffffff") .. i .. ". " .. b .. (k and "  (killed)" or "") .. "|r"
      end
      for _, b in ipairs(r.optional or {}) do
        local k = RG.RaidCleared and RG.RaidCleared(r.raid, b)
        names[#names + 1] = (k and GREY or "|cffffffff") .. "+ " .. b .. " (secret)" .. (k and "  (killed)" or "") .. "|r"
      end
      local nb = #(r.bosses or {})
      out[#out + 1] = { text = GREY .. nb .. (nb == 1 and " boss" or " bosses") .. "  ·  " .. r.size .. " players|r",
        right = killed > 0 and (GREY .. killed .. " killed|r") or nil,
        tip = GOLD .. "Its bosses|r\n" .. table.concat(names, "\n") .. "\n\n" .. GOLD .. "Click:|r its page in Journey > Raids",
        onClick = function() if RG.ShowRaid then RG.ShowRaid(r.raid, "bosses") end end }
    end
  end
  return out
end
