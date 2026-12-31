-- Waypath+ travel tips: the quickest way from where you are to where the guide
-- sends you next, using your hearthstone, the flight paths you know, Horde
-- zeppelins, the Booty Bay boat and running across zone borders.
local _, RG = ...
local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY
table.insert(RG.OPTIONS, { key = "travelTips", label = "Travel tips when the guide sends me to another zone", default = true })

-- Flight masters by zone: the Horde list is used for Horde characters, ALLY_FP for Alliance ones (see ensure()).
-- (by the start of the game's own name for the flight path: Moonglade's is "Moonglade", not "Nighthaven", the druids' own)
local FP = {
  ["Tirisfal Glades"] = "Undercity", ["Undercity"] = "Undercity", ["Silverpine Forest"] = "The Sepulcher", ["Hillsbrad Foothills"] = "Tarren Mill",
  ["Arathi Highlands"] = "Hammerfall", ["The Hinterlands"] = "Revantusk Village", ["Badlands"] = "Kargath", ["Swamp of Sorrows"] = "Stonard",
  ["Stranglethorn Vale"] = "Grom'gol", ["Searing Gorge"] = "Thorium Point", ["Burning Steppes"] = "Flame Crest", ["Eastern Plaguelands"] = "Light's Hope",
  ["Durotar"] = "Orgrimmar", ["Orgrimmar"] = "Orgrimmar", ["The Barrens"] = "Crossroads", ["Mulgore"] = "Thunder Bluff", ["Thunder Bluff"] = "Thunder Bluff",
  ["Stonetalon Mountains"] = "Sun Rock Retreat", ["Ashenvale"] = "Splintertree Post", ["Thousand Needles"] = "Freewind Post", ["Desolace"] = "Shadowprey Village",
  ["Dustwallow Marsh"] = "Brackenwall Village", ["Tanaris"] = "Gadgetzan", ["Feralas"] = "Camp Mojache", ["Azshara"] = "Valormok", ["Riverglades"] = "Rog'mar",
  ["Mount Hyjal"] = "Tainted Foothills",
  ["Felwood"] = "Bloodvenom Post", ["Winterspring"] = "Everlook", ["Un'Goro Crater"] = "Marshal's Refuge", ["Silithus"] = "Cenarion Hold", ["Moonglade"] = "Moonglade",
}
local ALLY_FP = {
  ["Teldrassil"] = "Rut'theran Village", ["Darkshore"] = "Auberdine", ["Ashenvale"] = "Astranaar", ["Stonetalon Mountains"] = "Stonetalon Peak",
  ["Desolace"] = "Nijel's Point", ["Feralas"] = "Feathermoon Stronghold", ["Dustwallow Marsh"] = "Theramore", ["Tanaris"] = "Gadgetzan",
  ["Un'Goro Crater"] = "Marshal's Refuge", ["Silithus"] = "Cenarion Hold", ["Winterspring"] = "Everlook", ["Felwood"] = "Talonbranch Glade",
  ["Azshara"] = "Talrendis Point", ["Moonglade"] = "Moonglade", ["The Barrens"] = "Ratchet", ["Mount Hyjal"] = "Tainted Foothills", ["Riverglades"] = "Farholde Keep",
  ["Dun Morogh"] = "Ironforge", ["Ironforge"] = "Ironforge", ["Loch Modan"] = "Thelsamar", ["Wetlands"] = "Menethil Harbor", ["Arathi Highlands"] = "Refuge Pointe",
  ["Hillsbrad Foothills"] = "Southshore", ["The Hinterlands"] = "Aerie Peak", ["Western Plaguelands"] = "Chillwind Camp", ["Eastern Plaguelands"] = "Light's Hope",
  ["Searing Gorge"] = "Thorium Point", ["Burning Steppes"] = "Morgan's Vigil", ["Redridge Mountains"] = "Lakeshire", ["Duskwood"] = "Darkshire",
  ["Westfall"] = "Sentinel Hill", ["Elwynn Forest"] = "Stormwind", ["Stormwind City"] = "Stormwind", ["Stranglethorn Vale"] = "Booty Bay", ["Blasted Lands"] = "Nethergarde Keep",
}
-- which list applies: decided once the game says which faction you are
local factionDone
local function ensure()
  if factionDone then return end
  factionDone = true
  if RG.PLAYER_FACTION == "Alliance" then
    for k in pairs(FP) do FP[k] = nil end
    for k, v in pairs(ALLY_FP) do FP[k] = v end
  end
end
-- Inn towns (hearthstone locations) -> zone
local INN_TOWN = { ["Brill"] = "Tirisfal Glades", ["Sen'jin Village"] = "Durotar", ["Undercity"] = "Undercity", ["The Sepulcher"] = "Silverpine Forest", ["Tarren Mill"] = "Hillsbrad Foothills",
  ["Hammerfall"] = "Arathi Highlands", ["Revantusk Village"] = "The Hinterlands", ["Kargath"] = "Badlands", ["Stonard"] = "Swamp of Sorrows",
  ["Grom'gol Base Camp"] = "Stranglethorn Vale", ["Booty Bay"] = "Stranglethorn Vale", ["Orgrimmar"] = "Orgrimmar", ["Razor Hill"] = "Durotar",
  ["The Crossroads"] = "The Barrens", ["Camp Taurajo"] = "The Barrens", ["Ratchet"] = "The Barrens", ["Thunder Bluff"] = "Thunder Bluff",
  ["Bloodhoof Village"] = "Mulgore", ["Sun Rock Retreat"] = "Stonetalon Mountains", ["Splintertree Post"] = "Ashenvale", ["Freewind Post"] = "Thousand Needles",
  ["Shadowprey Village"] = "Desolace", ["Brackenwall Village"] = "Dustwallow Marsh", ["Gadgetzan"] = "Tanaris", ["Camp Mojache"] = "Feralas",
  ["Everlook"] = "Winterspring", ["Light's Hope Chapel"] = "Eastern Plaguelands", ["Thorium Point"] = "Searing Gorge", ["Cenarion Hold"] = "Silithus",
  ["Marshal's Refuge"] = "Un'Goro Crater", ["Bloodvenom Post"] = "Felwood", ["Valormok"] = "Azshara", ["Valanaar"] = "Zephras Isle",
  -- Alliance
  ["Goldshire"] = "Elwynn Forest", ["Stormwind"] = "Stormwind City", ["Stormwind City"] = "Stormwind City", ["Kharanos"] = "Dun Morogh", ["Ironforge"] = "Ironforge",
  ["Thelsamar"] = "Loch Modan", ["Menethil Harbor"] = "Wetlands", ["Sentinel Hill"] = "Westfall", ["Lakeshire"] = "Redridge Mountains", ["Darkshire"] = "Duskwood",
  ["Southshore"] = "Hillsbrad Foothills", ["Refuge Pointe"] = "Arathi Highlands", ["Aerie Peak"] = "The Hinterlands", ["Chillwind Camp"] = "Western Plaguelands",
  ["Rut'theran Village"] = "Teldrassil", ["Dolanaar"] = "Teldrassil", ["Darnassus"] = "Darnassus", ["Auberdine"] = "Darkshore", ["Astranaar"] = "Ashenvale",
  ["Stonetalon Peak"] = "Stonetalon Mountains", ["Nijel's Point"] = "Desolace", ["Feathermoon Stronghold"] = "Feralas", ["Theramore Isle"] = "Dustwallow Marsh",
  ["Theramore"] = "Dustwallow Marsh", ["Talonbranch Glade"] = "Felwood", ["Talrendis Point"] = "Azshara", ["Morgan's Vigil"] = "Burning Steppes",
  ["Nethergarde Keep"] = "Blasted Lands", ["Nighthaven"] = "Moonglade" }
local EK = { ["Tirisfal Glades"] = 1, ["Undercity"] = 1, ["Silverpine Forest"] = 1, ["Hillsbrad Foothills"] = 1, ["Alterac Mountains"] = 1, ["Arathi Highlands"] = 1,
  ["The Hinterlands"] = 1, ["Western Plaguelands"] = 1, ["Eastern Plaguelands"] = 1, ["Wetlands"] = 1, ["Loch Modan"] = 1, ["Dun Morogh"] = 1, ["Badlands"] = 1,
  ["Searing Gorge"] = 1, ["Burning Steppes"] = 1, ["Redridge Mountains"] = 1, ["Elwynn Forest"] = 1, ["Westfall"] = 1, ["Duskwood"] = 1,
  ["Stranglethorn Vale"] = 1, ["Deadwind Pass"] = 1, ["Swamp of Sorrows"] = 1, ["Blasted Lands"] = 1, ["Riverglades"] = 1,
  ["Stormwind City"] = 1, ["Ironforge"] = 1 }
local function continent(z) if EK[z] then return "EK" end return "K" end

-- Zones you can walk between.
local BORDERS = {
  { "Tirisfal Glades", "Silverpine Forest" }, { "Tirisfal Glades", "Western Plaguelands" }, { "Tirisfal Glades", "Undercity", 2 },
  { "Silverpine Forest", "Hillsbrad Foothills" }, { "Hillsbrad Foothills", "Alterac Mountains" }, { "Hillsbrad Foothills", "Arathi Highlands" },
  { "Hillsbrad Foothills", "The Hinterlands" }, { "Alterac Mountains", "Western Plaguelands" }, { "Western Plaguelands", "Eastern Plaguelands" },
  { "Arathi Highlands", "Wetlands" }, { "Wetlands", "Loch Modan" }, { "Wetlands", "Dun Morogh" }, { "Loch Modan", "Badlands" },
  { "Badlands", "Searing Gorge" }, { "Searing Gorge", "Burning Steppes" }, { "Burning Steppes", "Redridge Mountains" },
  { "Redridge Mountains", "Duskwood" }, { "Redridge Mountains", "Swamp of Sorrows" }, { "Duskwood", "Stranglethorn Vale" }, { "Duskwood", "Deadwind Pass" },
  { "Deadwind Pass", "Swamp of Sorrows" }, { "Swamp of Sorrows", "Blasted Lands" }, { "Duskwood", "Westfall" }, { "Elwynn Forest", "Westfall" },
  { "Durotar", "Orgrimmar", 2 }, { "Durotar", "The Barrens" }, { "The Barrens", "Mulgore" }, { "Mulgore", "Thunder Bluff", 2 },
  { "The Barrens", "Stonetalon Mountains" }, { "The Barrens", "Ashenvale" }, { "The Barrens", "Thousand Needles" }, { "The Barrens", "Dustwallow Marsh" },
  { "Stonetalon Mountains", "Ashenvale" }, { "Stonetalon Mountains", "Desolace" }, { "Desolace", "Feralas" }, { "Feralas", "Thousand Needles" },
  { "Thousand Needles", "Tanaris" }, { "Tanaris", "Un'Goro Crater" }, { "Un'Goro Crater", "Silithus" }, { "Ashenvale", "Felwood" },
  { "Ashenvale", "Azshara" }, { "Ashenvale", "Darkshore" }, { "Felwood", "Winterspring" }, { "Felwood", "Moonglade" }, { "Winterspring", "Moonglade" },
  -- WoW Forever's new zones: Riverglades off the Redridge road to the Burning Steppes (Blackrock Pass), from
  -- the Badlands north of Twilight's Shroud and from the Swamp of Sorrows through Redridge Pass (Warcraft Wiki and
  -- Mmonster), Shen'dralas south of Desolace through the Valley of Bones, Mount Hyjal through Darkwhisper Gorge
  { "Riverglades", "Redridge Mountains" }, { "Riverglades", "Burning Steppes" }, { "Riverglades", "Badlands" }, { "Riverglades", "Swamp of Sorrows" },
  { "Desolace", "Shen'dralas" }, { "Winterspring", "Mount Hyjal" },
  -- Alliance towns and zones
  { "Dun Morogh", "Ironforge", 2 }, { "Elwynn Forest", "Stormwind City", 2 }, { "Elwynn Forest", "Redridge Mountains" }, { "Elwynn Forest", "Duskwood" },
  { "Teldrassil", "Darnassus", 3 }, { "Wetlands", "Loch Modan" }, { "Stranglethorn Vale", "Blasted Lands", 20 },
}
-- Zeppelins and the boat: { from zone, to zone, text }
local RIDES = {
  { "Tirisfal Glades", "Durotar", "Zeppelin from the tower outside Undercity to Orgrimmar", "H" },
  { "Durotar", "Tirisfal Glades", "Zeppelin from the tower outside Orgrimmar to Undercity", "H" },
  { "Tirisfal Glades", "Stranglethorn Vale", "Zeppelin from the tower outside Undercity to Grom'gol", "H" },
  { "Stranglethorn Vale", "Tirisfal Glades", "Zeppelin from Grom'gol to Undercity", "H" },
  { "Durotar", "Stranglethorn Vale", "Zeppelin from the tower outside Orgrimmar to Grom'gol", "H" },
  { "Stranglethorn Vale", "Durotar", "Zeppelin from Grom'gol to Orgrimmar", "H" },
  { "The Barrens", "Stranglethorn Vale", "Boat from Ratchet to Booty Bay" },
  { "Stranglethorn Vale", "The Barrens", "Boat from Booty Bay to Ratchet" },
  { "Tanaris", "Riverglades", "Steamwheedle ship from Steamwheedle Port to Powderfuse Port" },
  { "Riverglades", "Tanaris", "Steamwheedle ship from Powderfuse Port to Steamwheedle Port" },
  { "Mulgore", "Zephras Isle", "Skyship from the Skywatcher Plateau to Valanaar", "H" },
  { "Zephras Isle", "Mulgore", "Skyship from Valanaar to the Skywatcher Plateau", "H" },
  -- Alliance: the boats of the Wetlands and Teldrassil, and the Deeprun Tram
  { "Teldrassil", "Darkshore", "Boat from Rut'theran Village to Auberdine", "A" },
  { "Darkshore", "Teldrassil", "Boat from Auberdine to Rut'theran Village", "A" },
  { "Darkshore", "Wetlands", "Boat from Auberdine to Menethil Harbor", "A" },
  { "Wetlands", "Darkshore", "Boat from Menethil Harbor to Auberdine", "A" },
  { "Wetlands", "Dustwallow Marsh", "Boat from Menethil Harbor to Theramore", "A" },
  { "Dustwallow Marsh", "Wetlands", "Boat from Theramore to Menethil Harbor", "A" },
  { "Stormwind City", "Ironforge", "Deeprun Tram from Stormwind to Ironforge", "A" },
  { "Ironforge", "Stormwind City", "Deeprun Tram from Ironforge to Stormwind", "A" },
}
-- Teleports between your side's capitals: on WoW Forever one is easy to find, cheap or free, whenever you're in a
-- capital (the user, 2026-12-20), so a trip between two of them is about a minute; the bot's clock has them too
-- (tools/harness/travel.lua T.HUBS) and the zone orders were planned with them.
local HUBS = {
  H = { "Orgrimmar", "Undercity", "Thunder Bluff" },
  A = { "Stormwind City", "Ironforge", "Darnassus" },
}
RG.TRAVEL_HUBS = HUBS
-- The same teleports offered to Shortest Path Forever, so the route it draws for a place we hand it takes a mage's
-- portal between capitals too, not the zeppelin (seen in play, Undercity, 2026-12-22: it walked you round the city to
-- the Tirisfal tower while our own travel line said to teleport). Each one starts at the bank (BANK, below) and lands
-- where the mage's own Teleport spell lands in that capital (classic-db spell_target_position for spells 3561-3567, as
-- SPF ships them in its Data/Teleports.lua: world yards on map 0 Eastern Kingdoms, 1 Kalimdor); about a minute, as our
-- planner counts it.
-- Its walk to the start reads "Walk to Portal to Orgrimmar (ask a mage in chat)", then "Portal to Orgrimmar (...)".
local LANDING = {
  ["Stormwind City"] = { map = 0, x = -9003.46, y = 870.031, z = 29.621, name = "Stormwind" },
  ["Ironforge"] = { map = 0, x = -4613.62, y = -915.38, z = 501.062, name = "Ironforge" },
  ["Undercity"] = { map = 0, x = 1773.47, y = 61.121, z = -46.321, name = "Undercity" },
  ["Darnassus"] = { map = 1, x = 9664.14, y = 2526.36, z = 1334.27, name = "Darnassus" },
  ["Thunder Bluff"] = { map = 1, x = -964.98, y = 283.433, z = 111.187, name = "Thunder Bluff" },
  ["Orgrimmar"] = { map = 1, x = 1469.85, y = -4221.52, z = 58.994, name = "Orgrimmar" },
}
-- Where mages open portals: by the bank, in the middle of each capital (the user, 2026-12-27: it led to the landing
-- spot, off in the Valley of Spirits, where nobody is). World yards, on the floor in front of the bankers (classic-db
-- creature spawns, the same places as QuestieDB's Forever data).
local BANK = {
  ["Stormwind City"] = { map = 0, x = -8928.1, y = 616.6, z = 99.606 },
  ["Ironforge"] = { map = 0, x = -4882.8, y = -984.1, z = 504.024 },
  ["Undercity"] = { map = 0, x = 1583.5, y = 241.2, z = -52.06 },
  ["Darnassus"] = { map = 1, x = 9939.0, y = 2511.8, z = 1317.66 },
  ["Thunder Bluff"] = { map = 1, x = -1257.8, y = 24.5, z = 128.27 },
  ["Orgrimmar"] = { map = 1, x = 1619.7, y = -4378.4, z = 11.814 },
}
-- A mage goes there without asking anyone: Teleport to each capital, the spell's number (as SPF ships them), once it's
-- learned, for a Rune of Teleportation (the user, a mage, 2026-12-28: "I can just teleport myself").
local TELEPORT = { ["Stormwind City"] = 3561, ["Ironforge"] = 3562, ["Undercity"] = 3563, ["Darnassus"] = 3565, ["Thunder Bluff"] = 3566, ["Orgrimmar"] = 3567 }
local RUNE = 17031
local function teleports(hub)
  local spell = RG.PLAYER_CLASS == "MAGE" and TELEPORT[hub]
  if not spell then return false end
  for _, fn in ipairs({ C_SpellBook and C_SpellBook.IsSpellKnown or false, IsPlayerSpell or false, IsSpellKnown or false }) do
    if fn then local ok, v = pcall(fn, spell); if ok and v then return true end end
  end
  return false
end
local function hasRune()
  local count = (C_Item and C_Item.GetItemCount) or GetItemCount
  if not count then return true end
  local ok, n = pcall(count, RUNE)
  return not ok or (n or 0) > 0
end
local spfPortals = {}
for side, hubs in pairs(HUBS) do
  local list = {}
  for _, h1 in ipairs(hubs) do
    for _, h2 in ipairs(hubs) do
      local a, b = BANK[h1], LANDING[h2]
      if h1 ~= h2 and a and b then
        list[#list + 1] = { hub = h2, name = "Portal to " .. b.name .. " (ask a mage in chat)", kind = "portal", seconds = 60,
          from = { map = a.map, x = a.x, y = a.y, z = a.z }, to = { map = b.map, x = b.x, y = b.y, z = b.z } }
      end
    end
  end
  spfPortals[side] = list
end
-- (the same tables every time while nothing changes: SPF keeps its plan's map of the world while the answer is the same)
local NO_PORTALS = {}
local mine, mineKey = nil, nil   -- a mage's: without the capitals you teleport to yourself (SPF knows your own teleports)
function RG.SPFPortals()
  if not (RG.db and RG.Opt("spf")) or (RG.PathAddon and RG.PathAddon() == "pathlab") then return NO_PORTALS end
  if RG.CardsOnly and RG.CardsOnly() then return NO_PORTALS end
  local faction = RG.PLAYER_FACTION
  local all = faction == "Alliance" and spfPortals.A or faction == "Horde" and spfPortals.H or NO_PORTALS
  if RG.PLAYER_CLASS ~= "MAGE" or all == NO_PORTALS or not hasRune() then return all end
  local own, key = {}, faction
  for _, h in ipairs(HUBS[faction == "Alliance" and "A" or "H"]) do if teleports(h) then own[h] = true; key = key .. ":" .. h end end
  if not next(own) then return all end
  if mineKey ~= key then
    mine, mineKey = {}, key
    for _, p in ipairs(all) do if not own[p.hub] then mine[#mine + 1] = p end end
  end
  return mine
end
-- (at login: Shortest Path Forever may load after us; it asks on every plan it makes, so a setting changed later counts
-- from its next plan)
function RG.SPFRegisterPortals()
  local api = ShortestPathForever and ShortestPathForever.API
  if api and type(api.RegisterPortalProvider) == "function" then
    pcall(api.RegisterPortalProvider, "Waypath+", function() return RG.SPFPortals() end)
  end
end
do
  local reg = CreateFrame("Frame")
  reg:RegisterEvent("PLAYER_LOGIN")
  reg:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    RG.SPFRegisterPortals()
  end)
end
-- Dungeons and combined route names -> the zone you travel to.
local DESTINATION = {
  ["Ragefire Chasm"] = "Orgrimmar", ["The Hall of Thanes"] = "Ironforge", ["Ruins of Lordaeron"] = "Tirisfal Glades", ["Excavation Site: Wetlands"] = "Wetlands", ["Wailing Caverns"] = "The Barrens", ["Shadowfang Keep"] = "Silverpine Forest", ["Blackfathom Deeps"] = "Ashenvale",
  ["Razorfen Kraul"] = "The Barrens", ["Razorfen Downs"] = "The Barrens", ["Scarlet Monastery"] = "Tirisfal Glades", ["Scarlet Monastery Graveyard"] = "Tirisfal Glades", ["Scarlet Monastery Library"] = "Tirisfal Glades",
  ["Scarlet Monastery Armory"] = "Tirisfal Glades", ["Scarlet Monastery Cathedral"] = "Tirisfal Glades", ["Uldaman"] = "Badlands",
  ["Zul'Farrak"] = "Tanaris", ["Maraudon"] = "Desolace", ["Blackrock Depths"] = "Searing Gorge", ["Gnomeregan"] = "Dun Morogh",
  ["The Deadmines"] = "Westfall", ["The Stockade"] = "Stormwind City", ["Stormwind Stockade"] = "Stormwind City", ["Sunken Temple"] = "Swamp of Sorrows", ["Dire Maul"] = "Feralas", ["Dire Maul East"] = "Feralas", ["Dire Maul West"] = "Feralas", ["Dire Maul North"] = "Feralas",
  ["Western & Eastern Plaguelands"] = "Western Plaguelands", ["Lower Blackrock Spire"] = "Burning Steppes", ["Upper Blackrock Spire"] = "Burning Steppes",
  ["Stratholme"] = "Eastern Plaguelands", ["Stratholme Living"] = "Eastern Plaguelands", ["Stratholme Undead"] = "Eastern Plaguelands", ["Scholomance"] = "Western Plaguelands",
  ["Excavation Site"] = "Wetlands", ["City of Dalaran"] = "Hillsbrad Foothills", ["The Temple of Atal'Hakkar"] = "Swamp of Sorrows",
  ["Krol'dok Stronghold"] = "Riverglades", ["The Drowned City"] = "Stranglethorn Vale", ["Alcaz Prison"] = "Dustwallow Marsh",
  ["Blackmaw Hold"] = "Azshara", ["The Shaper's Terrace"] = "Un'Goro Crater", ["Valley of Trials"] = "Durotar", ["Camp Narache"] = "Mulgore",
}
function RG.TravelZone(name)
  ensure()
  if not name then return nil end
  if DESTINATION[name] then return DESTINATION[name] end
  if FP[name] or EK[name] then return name end
  for z in pairs(FP) do if name:find(z, 1, true) then return z end end
  return name
end

local edges
local function buildEdges()
  edges = {}
  local function add(a, b, cost, how, text) edges[a] = edges[a] or {}; table.insert(edges[a], { to = b, cost = cost, how = how, text = text }) end
  for _, b in ipairs(BORDERS) do add(b[1], b[2], b[3] or 10, "walk"); add(b[2], b[1], b[3] or 10, "walk") end
  local ally = RG.PLAYER_FACTION == "Alliance"
  for _, r in ipairs(RIDES) do
    if not r[4] or (r[4] == "A") == ally then add(r[1], r[2], 7, "ride", r[3]) end
  end
  local hubs = HUBS[ally and "A" or "H"]
  for _, h1 in ipairs(hubs) do
    for _, h2 in ipairs(hubs) do
      if h1 ~= h2 then add(h1, h2, 1, "portal", "Ask in chat for a mage portal to " .. h2 .. ", by the bank") end
    end
  end
end
local function knows(z)
  ensure()
  local f = FP[z]
  if not f then return false end
  local k = RG.KnowsFP and RG.KnowsFP(f)
  return k, f
end
local function hearthReady()
  if not GetItemCooldown then return false end
  local ok, start, dur = pcall(GetItemCooldown, 6948)
  if not ok or RG.IsSecret(start) then return false end
  return (start or 0) == 0 or (dur or 0) <= 1.5
end

-- Returns the legs { text } from your zone to `target`, or nil when you're already there.
-- (the arrow asks 20 times a second while its pin is in another zone: the answer is kept for a few seconds per zone
-- and target; callers only read it)
local planMemo, planAt, planHere, planGen = {}, nil, nil, nil
local plan
function RG.TravelPlan(target)
  ensure()
  target = RG.TravelZone(target)
  local here = RG.ZoneName()
  if not target or target == "" or here == "" or target == here then return nil end
  local now = GetTime and GetTime() or 0
  if here ~= planHere or not planAt or now - planAt > 20 or now < planAt then planMemo, planAt, planHere = {}, now, here end
  local m = planMemo[target]
  if not m then m = { plan(target, here) }; planMemo[target] = m end
  return m[1], m[2], m[3], m[4]
end
-- In a capital, and the way to a map (its uiMapID) starts with a mage's portal: that leg's words, "Ask in chat for a mage
-- portal to Thunder Bluff, by the bank"; else nil.
function RG.PortalLeg(uiMapID)
  if not (uiMapID and C_Map and C_Map.GetMapInfo) or (RG.CorpseRun and RG.CorpseRun()) then return nil end
  local info = C_Map.GetMapInfo(uiMapID)
  local legs = info and info.name and RG.TravelPlan(info.name)
  return legs and legs[1] and legs[1].how == "portal" and legs[1].text or nil
end
-- The same when you're a mage who can go there yourself: "Cast Teleport: Undercity", from wherever you are; else nil.
function RG.TeleportLeg(uiMapID)
  if not (uiMapID and C_Map and C_Map.GetMapInfo) or (RG.CorpseRun and RG.CorpseRun()) then return nil end
  local info = C_Map.GetMapInfo(uiMapID)
  local legs = info and info.name and RG.TravelPlan(info.name)
  return legs and legs[1] and legs[1].how == "teleport" and legs[1].text or nil
end
-- The same for a zone's name: the bank to wait at ({ map, x, y }: continent, world yards) and the words; else nil.
function RG.PortalBank(zone)
  if RG.CorpseRun and RG.CorpseRun() then return nil end
  local legs = RG.TravelPlan(zone)
  local leg = legs and legs[1]
  if not (leg and leg.how == "portal") then return nil end
  return BANK[RG.ZoneName()], leg.text
end
-- The zones on the way from where you are to a zone, in order ({ zone, how: how you come into it: "walk", "fly", "ride",
-- "hearth" }), the last being the zone itself (a capital you fly from or
-- walk through is one of them); nil when you're there or no way is known.
function RG.TravelPath(target)
  local _, _, _, zones = RG.TravelPlan(target)
  return zones
end
plan = function(target, here)
  if not edges then buildEdges() end
  -- Dijkstra over zones; flying is an extra edge between any two known flight paths on a continent
  local dist, prev, done = { [here] = 0 }, {}, {}
  local starts = {}
  local bind = GetBindLocation and GetBindLocation() or nil
  local bindZone
  if bind and bind ~= "" then
    bindZone = INN_TOWN[bind]
    if not bindZone then for z, f in pairs(FP) do if bind:find(f, 1, true) or bind == z then bindZone = z end end end
  end
  if bindZone and bindZone ~= here and hearthReady() then dist[bindZone] = 2; prev[bindZone] = { from = here, how = "hearth", text = "Hearthstone to " .. bind } end
  local function relax(z, d, from, how, text)
    if not dist[z] or d < dist[z] then dist[z] = d; prev[z] = { from = from, how = how, text = text } end
  end
  -- (your own teleports, a mage's: from anywhere. In a capital as quick as a portal; out in the world it costs more than
  -- a flight, so the next zone over is still walked or flown to. With no rune: only in a capital, where they're sold)
  local hubs = HUBS[RG.PLAYER_FACTION == "Alliance" and "A" or "H"]
  local inHub, rune = false, nil
  for _, h in ipairs(hubs) do if h == here then inHub = true end end
  for _, h in ipairs(hubs) do
    if h ~= here and teleports(h) then
      if rune == nil then rune = hasRune() end
      if rune or inHub then
        local text = "Cast Teleport: " .. LANDING[h].name .. (rune and "" or " (buy a Rune of Teleportation first)")
        -- (just under the portal's minute, so it's this and not "ask in chat")
        relax(h, inHub and 0.9 or 8, here, "teleport", text)
      end
    end
  end
  for _ = 1, 80 do
    local cur, best
    for z, d in pairs(dist) do if not done[z] and (not best or d < best) then cur, best = z, d end end
    if not cur or cur == target then break end
    done[cur] = true
    for _, e in ipairs(edges[cur] or {}) do relax(e.to, best + e.cost, cur, e.how, e.text) end
    local k1, f1 = knows(cur)
    if k1 ~= false and f1 then
      for z2, f2 in pairs(FP) do
        if z2 ~= cur and f2 ~= f1 and continent(z2) == continent(cur) then
          local k2 = knows(z2)
          if k2 ~= false then relax(z2, best + 4 + ((k1 == nil or k2 == nil) and 8 or 0), cur, "fly", "Fly from " .. f1 .. " to " .. f2 .. ((k1 == nil or k2 == nil) and " (if you have both flight paths)" or "")) end
        end
      end
    end
  end
  if not prev[target] and target ~= here then return nil end
  -- walk back
  local legs, z = {}, target
  local zones = {}
  for _ = 1, 30 do
    local p = prev[z]
    if not p then break end
    table.insert(zones, 1, { zone = z, how = p.how })
    table.insert(legs, 1, { how = p.how, text = p.text or ("Run from " .. p.from .. " into " .. z), to = z })
    z = p.from
    if z == here then break end
  end
  -- merge runs through several zones into one line
  local out = {}
  for _, l in ipairs(legs) do
    local last = out[#out]
    if l.how == "walk" and last and last.how == "walk" then last.text = last.text .. " and on into " .. l.to
    else out[#out + 1] = { how = l.how, text = l.text, to = l.to } end
  end
  -- a flight path you haven't learned at the destination: mention it
  local kd, fd = knows(target)
  if kd == false and fd then out[#out + 1] = { how = "tip", text = "Grab the " .. fd .. " flight path when you arrive" } end
  return out, target, dist[target], zones
end

-- One line for the tracker: "Zeppelin ... > Fly ... > Run ..."
function RG.TravelSummary(target)
  if not RG.Opt("travelTips") then return nil end
  local legs, to, cost = RG.TravelPlan(target)
  if not legs or #legs == 0 then return nil end
  local parts = {}
  for _, l in ipairs(legs) do parts[#parts + 1] = (l.how == "tip" and GREY or "") .. l.text .. (l.how == "tip" and "|r" or "") end
  local eta = cost and cost >= 1 and (GREY .. "  (about " .. math.floor(cost + 0.5) .. " min)|r") or ""
  return table.concat(parts, GOLD .. "  >  |r") .. eta, to, legs, cost
end

-- ---------------------------------------------------------------------------
-- Leveling efficiency reminders
-- ---------------------------------------------------------------------------
table.insert(RG.OPTIONS, { key = "efficiency", label = "Efficiency tips: no-XP quests, batch turn-ins, rested XP", default = true })
local baseReminders = RG.Reminders
function RG.Reminders()
  local out = baseReminders and baseReminders() or {}
  if (RG.IsAlt and RG.IsAlt()) or not RG.Opt("efficiency") or not RG.MyQuests then return out end
  local lvl = UnitLevel("player")
  if lvl >= 60 then return out end
  local grey, ready, readyZones, red = 0, 0, {}, 0
  for _, q in ipairs(RG.MyQuests()) do
    local c = RG.QuestColor(q.level)
    if q.complete then
      ready = ready + 1
      local z = q.zone or "?"; readyZones[z] = (readyZones[z] or 0) + 1
    elseif c == "|cff808080" then grey = grey + 1
    elseif c == "|cffff1a1a" and not q.group then red = red + 1 end
  end
  local openLog = function() if ToggleQuestLog then ToggleQuestLog() end end
  -- turn-ins: three or more waiting means a trip back is worth it now
  if ready >= 3 then
    local bestZ, bestN = nil, 0
    for z, c in pairs(readyZones) do if c > bestN then bestZ, bestN = z, c end end
    out[#out + 1] = { GREEN .. ready .. " quests ready to turn in|r" .. GREY .. ": hand them in" .. (bestZ and bestZ ~= "?" and (" (" .. bestN .. " in " .. bestZ .. ")") or "") .. " before you head out. Click: turn-in run|r", function() if RG.TurnInRun then RG.TurnInRun() else openLog() end end, 4 }
  end
  if grey >= 1 then
    out[#out + 1] = { GOLD .. grey .. " grey quest" .. (grey > 1 and "s" or "") .. " in your log|r" .. GREY .. ": almost no XP. Click to abandon the unfinished ones|r", function() if RG.AbandonGreyQuests then RG.AbandonGreyQuests() else openLog() end end, 6 }
  end
  if red >= 2 then
    out[#out + 1] = { GOLD .. red .. " red quests|r" .. GREY .. ": 5+ levels above you. Leave them for later or bring a group|r", openLog, 7 }
  end
  -- rested XP: log out at an inn or a campfire
  if GetXPExhaustion and not GetXPExhaustion() and IsResting and not IsResting() and UnitXP("player") > 0 then
    -- (only a hint when the session is long; shown as a low-priority line)
    out[#out + 1] = { GREY .. "No rested XP: log out in an inn or by your campfire to earn it|r", nil, 9 }
  end
  return out
end
