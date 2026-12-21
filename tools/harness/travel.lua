-- Getting around the simulated world (world.lua): how long it takes to get from one place to another. On foot (a
-- mount from level 40), by the flight paths the character has learned, and by zeppelin, boat or ship between
-- continents. The numbers are Wd.MODEL's; the flight masters are the add-on's own list (RG.FLIGHTS).
--
-- A flight path is learned by walking up to its flight master (LEARN yards: a player in town takes it), and flights
-- go between any two learned ones on a continent. So a first trip to a zone is on foot from the nearest place you
-- can fly to, and later trips fly: what a trip costs depends on where the route has already been.
local T = {}

local LEARN = 120   -- yards from a flight master that count as having talked to them

-- Zeppelins, boats and ships, both ways: { faction (nil: both), one end, the other, what it is }. Ends are
-- { uiMapID, x, y } (0-100), from the original game's docks and towers; the Steamwheedle ship is WoW Forever's
-- (Steamwheedle Port to Powderfuse Port, as Routes/Horde.lua describes it).
T.RIDES = {
  { "H", { 1411, 50.8, 13.6 }, { 1420, 60.7, 58.8 }, "the zeppelin between Orgrimmar and Undercity" },
  { "H", { 1411, 50.8, 13.6 }, { 1434, 31.4, 30.0 }, "the zeppelin between Orgrimmar and Grom'gol" },
  { "H", { 1420, 61.9, 59.1 }, { 1434, 31.6, 29.2 }, "the zeppelin between Undercity and Grom'gol" },
  { nil, { 1413, 63.7, 38.6 }, { 1434, 25.9, 73.1 }, "the boat between Ratchet and Booty Bay" },
  { "A", { 1439, 32.4, 43.8 }, { 1437, 5.0, 63.5 }, "the boat between Auberdine and Menethil Harbor" },
  { "A", { 1437, 4.6, 57.1 }, { 1445, 71.6, 56.4 }, "the boat between Menethil Harbor and Theramore" },
  { nil, { 1446, 67.0, 23.0 }, { 2548, 78.0, 53.0 }, "the Steamwheedle ship between Tanaris and Riverglades" },
}

local Wd, M, flights, me
local known = {}     -- index in flights -> true
T.known = known

function T.install(world, model, who)
  Wd, M, me = world, model, who
end
-- the add-on's flight masters (RG.FLIGHTS: { flight path, zone, uiMapID, x, y, faction H/A/N, npcID, npc }), once it has loaded
function T.attach(list) flights = list or {} end

local function side() return me.faction == "Alliance" and "A" or "H" end
local function usable(f) return f[6] == "N" or f[6] == side() end
function T.speed() return (me.level >= M.mountLevel) and M.mount or M.run end

-- yards over the ground between two map points on one continent (nil across the sea)
local function yards(a, b) return Wd.yards(a[1], a[2] / 100, a[3] / 100, b[1], b[2] / 100, b[3] / 100) end
local function continentOf(p) return (Wd.worldPos(p[1], p[2] / 100, p[3] / 100)) end

-- Standing at map point p: any flight master of yours within reach is learned. Returns the new ones' names.
function T.learnAt(p)
  local new
  for i, f in ipairs(flights or {}) do
    if not known[i] and usable(f) and f[3] == p[1] then
      local d = yards(p, { f[3], f[4], f[5] })
      if d and d <= LEARN then known[i] = true; new = new or {}; new[#new + 1] = f[1] .. ", " .. f[2] end
    end
  end
  return new
end
-- the learned flight paths by the names the game gives them ("Crossroads, The Barrens"), for the taxi map
function T.knownNames()
  local out = {}
  for i, f in ipairs(flights or {}) do if known[i] then out[#out + 1] = f[1] .. ", " .. f[2] end end
  return out
end

-- On one continent, from a to b: seconds, how ("walk" or "fly"), and the yards walked. Walking is the straight line
-- times M.path (roads bend); flying goes between the learned flight masters nearest each end.
local function overland(a, b)
  local d = yards(a, b)
  if not d then return nil end
  local sp = T.speed()
  local best, how, walked = d * M.path / sp, "walk", d
  local ca = continentOf(a)
  -- (the flight master to leave from, the one to land at: each side's best is independent of the other, bar the hop itself,
  -- so every pair is tried: there are a few dozen at most)
  local list = {}
  for i, f in ipairs(flights or {}) do
    if known[i] then
      local p = { f[3], f[4], f[5] }
      if continentOf(p) == ca then list[#list + 1] = { p = p, da = yards(a, p), db = yards(p, b) } end
    end
  end
  for _, f1 in ipairs(list) do
    if f1.da and f1.da * M.path / sp < best then
      for _, f2 in ipairs(list) do
        if f2 ~= f1 and f2.db then
          local hop = yards(f1.p, f2.p)
          if hop then
            local t = (f1.da + f2.db) * M.path / sp + M.flyFixed + hop / M.fly
            if t < best then best, how, walked = t, "fly", f1.da + f2.db end
          end
        end
      end
    end
  end
  return best, how, walked
end

-- Teleports between your side's capitals (the user, 2026-12-20: on WoW Forever a portal from one capital to another is
-- easy to find, cheap or free, whenever you're in one): you get into one capital, a hop of M.portal seconds, and you're
-- in another. Each is at its flight master (Darnassus has none: its middle).
T.HUBS = {
  H = { { 1454, 45.1, 63.9, "Orgrimmar" }, { 1458, 63.2, 48.6, "Undercity" }, { 1456, 47.0, 49.8, "Thunder Bluff" } },
  A = { { 1453, 71.3, 72.2, "Stormwind City" }, { 1455, 55.5, 47.7, "Ironforge" }, { 1457, 42.0, 50.0, "Darnassus" } },
}

-- From a to b, anywhere: seconds, how ("walk", "fly", "ride": by zeppelin or boat, "portal": through a capital's
-- teleport, "far": no way known, a flat M.far seconds), and the yards walked on the way.
local direct
function T.seconds(a, b)
  local t, how, walked = direct(a, b)
  local hubs = (M.portal or 0) > 0 and T.HUBS[side()]
  if not hubs then return t, how, walked end
  for _, h1 in ipairs(hubs) do
    local t1, h1how, w1 = direct(a, h1)
    if h1how ~= "far" and t1 + M.portal < t then
      for _, h2 in ipairs(hubs) do
        if h2 ~= h1 then
          local t2, h2how, w2 = direct(h2, b)
          if h2how ~= "far" and t1 + M.portal + t2 < t then t, how, walked = t1 + M.portal + t2, "portal", w1 + w2 end
        end
      end
    end
  end
  return t, how, walked
end
direct = function(a, b)
  local t, how, walked = overland(a, b)
  if t then return t, how, walked end
  local ca, cb = continentOf(a), continentOf(b)
  if not (ca and cb) then return M.far, "far", 0 end
  local best, bw
  for _, r in ipairs(T.RIDES) do
    if not r[1] or r[1] == side() then
      for _, ends in ipairs({ { r[2], r[3] }, { r[3], r[2] } }) do
        if continentOf(ends[1]) == ca and continentOf(ends[2]) == cb then
          local t1, _, w1 = overland(a, ends[1])
          local t2, _, w2 = overland(ends[2], b)
          if t1 and t2 and (not best or t1 + M.ride + t2 < best) then best, bw = t1 + M.ride + t2, w1 + w2 end
        end
      end
    end
  end
  if best then return best, "ride", bw end
  return M.far, "far", 0
end

return T
