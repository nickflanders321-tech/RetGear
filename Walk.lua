-- Waypath+ walking routes: when something stands between you and your pin (a mountain, a cliff, a wall), the arrow
-- leads round it, point by point, over the walkable ground (NavCore.lua's search over WalkData0/1.lua's grid).
-- The search runs a few milliseconds a frame, so it never hitches; until it has an answer, and wherever it has none,
-- the arrow does what it did before. Not used in instances or on a flight. The grid is the base ground only (no
-- floors, caves or bridges over ground), so the cities built in layers have their own graph, floors and all
-- (CityWalk.lua, below): the Undercity, Ironforge and Orgrimmar. Thunder Bluff has none yet: the straight arrow.
local _, RG = ...
local NAV = RG.NAV

local LAYERED = { [1454] = true, [1455] = true, [1456] = true, [1458] = true }   -- Orgrimmar, Ironforge, Thunder Bluff, Undercity
local cityLead, cityLeave   -- (below)
local SLICE = 3          -- ms of searching a frame
local MOST = 120000      -- cells looked at before giving up (about 1.5 km of awkward ground)
local KEEP = 40          -- tiles kept unpacked
local AHEAD = 6          -- cells ahead the arrow may aim for
local STRAY = 40         -- yards off the route before it's planned again

local states = {}
-- A tile's text: the game unpacks the data's compressed blocks (a plain string is taken as it is)
local function tileText(data, field, k)
  local v = data[field][k]
  if type(v) ~= "table" then return v end
  if not (C_EncodingUtil and C_EncodingUtil.DecompressString) then return nil end
  local out = {}
  for i, block in ipairs(v) do
    local packed = C_EncodingUtil.DecodeBase64(block)
    local raw = packed and C_EncodingUtil.DecompressString(packed, Enum.CompressionMethod.Zlib)
    if not raw then return nil end
    out[i] = raw
  end
  return table.concat(out)
end
local function state(c)
  local st = states[c]
  if st == nil then
    local data = RG.WALK_DATA and RG.WALK_DATA[c]
    st = data and NAV.New(data, tileText) or false
    states[c] = st
  end
  return st or nil
end

-- Can you walk straight from one point to the other (every cell on the line walkable)?
local function clear(st, ax, ay, bx, by)
  local dx, dy = bx - ax, by - ay
  local n = math.max(1, math.ceil(math.sqrt(dx * dx + dy * dy) / (st.cs * 0.5)))
  for i = 0, n do
    local gx, gy = NAV.Locate(st, ax + dx * i / n, ay + dy * i / n)
    if not gx then return false end
    local v = NAV.CellAt(st, gx, gy)
    if v == 0 or v == 3 then return false end
  end
  return true
end

local route          -- { c, tx, ty, path (nil: none found), at = index you've reached }
local job            -- the search under way: { co, c, tx, ty }
local triedAt = -99
local deadline = 0
local function pause()
  if debugprofilestop and debugprofilestop() > deadline then coroutine.yield() end
end

local worker = CreateFrame("Frame")
worker:Hide()
local function step()
  if not job then worker:Hide() return end
  deadline = (debugprofilestop and debugprofilestop() or 0) + SLICE
  local ok, path = coroutine.resume(job.co)
  if coroutine.status(job.co) == "dead" then
    if not ok then
      if RG.RecordError then RG.RecordError("Walk: " .. tostring(path)) end
      path = nil
    end
    route = { c = job.c, tx = job.tx, ty = job.ty, px = job.px, py = job.py, path = ok and path or nil, at = 1 }
    job = nil
    worker:Hide()
  end
end
worker:SetScript("OnUpdate", step)

local function plan(c, st, px, py, tx, ty)
  local now = GetTime and GetTime() or 0
  if job or now - triedAt < 2 and now >= triedAt then return end
  triedAt = now
  if st.decoded > KEEP then st.val, st.steps, st.decoded = {}, {}, 0 end
  job = { c = c, tx = tx, ty = ty, px = px, py = py }
  job.co = coroutine.create(function()
    return (NAV.FindPath(st, px, py, tx, ty, { water = true, maxCells = MOST, pause = pause }))
  end)
  worker:Show()
end

--- Which way to head from (px, py) on continent c to get round what's between you and (tx, ty): dx, dy (north, west,
--- yards) and a hint; nil when the straight line is open, or there's no route to follow.
function RG.WalkLead(c, px, py, tx, ty, mapID)
  if RG.Opt and not RG.Opt("walkRoutes") then return end
  if (IsInInstance and IsInInstance()) or (UnitOnTaxi and UnitOnTaxi("player")) then return end
  if LAYERED[mapID] then return cityLead(c, px, py, tx, ty, mapID) end
  cityLeave()
  local st = state(c)
  if not st then return end
  if route and (route.c ~= c or (route.tx - tx) ^ 2 + (route.ty - ty) ^ 2 > 100) then route = nil end
  if job and (job.c ~= c or (job.tx - tx) ^ 2 + (job.ty - ty) ^ 2 > 100) then job = nil end
  -- close by with nothing in the way: the straight arrow
  if (tx - px) ^ 2 + (ty - py) ^ 2 < 200 * 200 and clear(st, px, py, tx, ty) then
    if route then route.aim = nil end   -- (WorldPath.lua draws the way from route.aim on)
    return
  end
  if not route then plan(c, st, px, py, tx, ty) return end
  local path = route.path
  if not path then
    -- no way found from there: try again once you've moved on
    if (px - route.px) ^ 2 + (py - route.py) ^ 2 > STRAY * STRAY then route = nil end
    return
  end
  -- where you are on it: the nearest point from where you were (a little back, more ahead)
  local best, bestD
  for i = math.max(1, route.at - 4), math.min(#path, route.at + 20) do
    local d = (path[i][1] - px) ^ 2 + (path[i][2] - py) ^ 2
    if not bestD or d < bestD then best, bestD = i, d end
  end
  if bestD > STRAY * STRAY then route = nil; plan(c, st, px, py, tx, ty) return end
  route.at = best
  -- aim for the furthest point ahead you can walk straight to
  local aim = math.min(#path, best + 1)
  for i = math.min(#path, best + AHEAD), aim + 1, -1 do
    if clear(st, px, py, path[i][1], path[i][2]) then aim = i break end
  end
  route.aim = aim
  if aim == #path then return end   -- (the end of the route: the pin itself)
  return path[aim][1] - px, path[aim][2] - py, "Going round: follow the arrow"
end

--- (for the checks, and WorldPath.lua: is a search under way, the route found, and the route itself)
function RG.WalkState() return job ~= nil, route and route.path, route end

-- ---------------------------------------------------------------------------
-- The cities built in layers (CityWalk.lua): the Undercity under the ruins, Ironforge under its mountain, Orgrimmar
-- over the Cleft of Shadow. Each has its own walking graph, every floor a surface of its own. The game gives no
-- height, so the floor you're on is the one joined to the floors you walked on a moment before (or, just arrived,
-- every floor where you stand); the target's is whichever floor of its spot the shortest walk reaches.
-- ---------------------------------------------------------------------------
local CDX, CDY = { 1, -1, 0, 0, 1, 1, -1, -1 }, { 0, 0, 1, -1, 1, -1, 1, -1 }
local B64 = {}
do
  local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
  for i = 1, 64 do B64[alphabet:byte(i)] = i - 1 end
end
local floor, sqrt, byte = math.floor, math.sqrt, string.byte
local CITY_STRAY = 24    -- yards off the route before it's planned again
local CITY_AIM = 3       -- surfaces ahead the arrow aims for (about 24 yards)
local CITY_CLOSE = 12    -- yards from the target where the straight arrow takes over

-- One city's graph from its text (pausing now and then: Orgrimmar's is 14,000 surfaces). Edges are flat arrays:
-- surface i's run from start[i] to start[i + 1] - 1, each a target and its cost in yards.
local function decodeCity(d)
  local s, n, ny, cs = d.nodes, d.n, d.ny, d.cs
  local cell, z, first, masks, lays = {}, {}, {}, {}, {}
  local i, pos, c = 0, 1, 0
  while i < n do
    i = i + 1
    local v = B64[byte(s, pos)]; pos = pos + 1
    if v == 62 then v = B64[byte(s, pos)] * 4096 + B64[byte(s, pos + 1)] * 64 + B64[byte(s, pos + 2)]; pos = pos + 3 end
    c = c + v
    cell[i] = c
    if not first[c] then first[c] = i end
    z[i] = B64[byte(s, pos)] * 64 + B64[byte(s, pos + 1)] - 2048
    masks[i] = B64[byte(s, pos + 2)] * 64 + B64[byte(s, pos + 3)]
    local nz = B64[byte(s, pos + 4)] * 64 + B64[byte(s, pos + 5)]
    pos = pos + 6
    if nz > 0 then
      local l = {}
      for dir = 1, 8 do
        if nz % 2 == 1 then l[dir] = B64[byte(s, pos)]; pos = pos + 1 end
        nz = floor(nz / 2)
      end
      lays[i] = l
    end
    if i % 500 == 0 then pause() end
  end
  -- links (stairs, drops) one way; lifts both ways
  local extra, lift = {}, {}
  local L = d.links or {}
  for j = 1, #L, 3 do
    local e = extra[L[j]] or {}; extra[L[j]] = e
    e[#e + 1] = L[j + 1]; e[#e + 1] = L[j + 2]
  end
  local LF = d.lifts or {}
  for j = 1, #LF, 2 do
    local a, b = LF[j], LF[j + 1]
    for _, p in ipairs({ { a, b }, { b, a } }) do
      local e = extra[p[1]] or {}; extra[p[1]] = e
      e[#e + 1] = p[2]; e[#e + 1] = d.lift or 120
    end
    lift[a], lift[b] = true, true
  end
  local start, to, cost = {}, {}, {}
  local e = 0
  for k = 1, n do
    start[k] = e + 1
    local mask, l = masks[k], lays[k]
    for dir = 1, 8 do
      if mask % 2 == 1 then
        local f = first[cell[k] + CDX[dir] * ny + CDY[dir]]
        local t = f and f + (l and l[dir] or 0)
        if t and t <= n then
          local h = dir <= 4 and cs or cs * 1.41421356
          e = e + 1; to[e] = t; cost[e] = sqrt(h * h + (z[t] - z[k]) ^ 2)
        end
      end
      mask = floor(mask / 2)
    end
    local x = extra[k]
    if x then for j = 1, #x, 2 do e = e + 1; to[e] = x[j]; cost[e] = x[j + 1] end end
    if k % 500 == 0 then pause() end
  end
  start[n + 1] = e + 1
  return { n = n, c = d.c, x0 = d.x0, y0 = d.y0, cs = cs, ny = ny, cell = cell, z = z, first = first,
    start = start, to = to, cost = cost, lift = lift }
end

local function cityXY(g, i)
  local cl = g.cell[i]
  return g.x0 + (floor(cl / g.ny) + 0.5) * g.cs, g.y0 + (cl % g.ny + 0.5) * g.cs
end
-- The surfaces at a spot: its cell's floors, or the nearest ring of cells round it that has any (up to two cells out:
-- a quest giver often stands on a cell the bake left blocked, by a wall or a table)
local function surfacesAt(g, x, y)
  local gx, gy = floor((x - g.x0) / g.cs), floor((y - g.y0) / g.cs)
  local out = {}
  for r = 0, 2 do
    for ix = gx - r, gx + r do
      for iy = gy - r, gy + r do
        if (math.abs(ix - gx) == r or math.abs(iy - gy) == r) and ix >= 0 and iy >= 0 and iy < g.ny then
          local cl = ix * g.ny + iy
          local i = g.first[cl]
          while i and g.cell[i] == cl do out[#out + 1] = i; i = i + 1 end
        end
      end
    end
    if #out > 0 then return out end
  end
  return out
end

local cities = {}    -- [uiMap] = the decoded graph, or false where there's none
local here           -- { ui, node }: the surface you were last known to stand on
-- Which of the surfaces where you stand you're on: the one a few steps from the last one you were on. nil and the
-- list when it can't tell (just arrived, or a jump down).
local function standing(g, ui, cands)
  if #cands == 1 then here = { ui = ui, node = cands[1] } return cands[1] end
  if here and here.ui == ui then
    local want = {}
    for _, i in ipairs(cands) do want[i] = true end
    if want[here.node] then return here.node end
    -- (a few steps out from the last one, either way along the steps)
    local seen, ring = { [here.node] = true }, { here.node }
    for _ = 1, 4 do
      local nxt = {}
      for _, u in ipairs(ring) do
        for e = g.start[u], g.start[u + 1] - 1 do
          local t = g.to[e]
          if want[t] then here.node = t return t end
          if not seen[t] then seen[t] = true; nxt[#nxt + 1] = t end
        end
      end
      ring = nxt
    end
  end
  return nil
end

-- The shortest walk from any of the sources to any of the goals (A*, pausing now and then): its points, or nil.
local function citySearch(g, sources, goals, tx, ty)
  local isGoal = {}
  for _, i in ipairs(goals) do isGoal[i] = true end
  local gs, par, closed = {}, {}, {}
  local heap, hf = {}, {}
  local function push(i, f)
    local k = #heap + 1
    heap[k], hf[k] = i, f
    while k > 1 do
      local p = floor(k / 2)
      if hf[p] <= hf[k] then break end
      heap[p], heap[k], hf[p], hf[k] = heap[k], heap[p], hf[k], hf[p]
      k = p
    end
  end
  local function pop()
    local top = heap[1]
    local last = #heap
    heap[1], hf[1] = heap[last], hf[last]
    heap[last], hf[last] = nil, nil
    local k = 1
    while true do
      local l, r, m = 2 * k, 2 * k + 1, k
      if l < last and hf[l] < hf[m] then m = l end
      if r < last and hf[r] < hf[m] then m = r end
      if m == k then break end
      heap[m], heap[k], hf[m], hf[k] = heap[k], heap[m], hf[k], hf[m]
      k = m
    end
    return top
  end
  local function h(i) local x, y = cityXY(g, i) return sqrt((x - tx) ^ 2 + (y - ty) ^ 2) * 0.9 end
  for _, i in ipairs(sources) do gs[i] = 0; push(i, h(i)) end
  local found, count = nil, 0
  while #heap > 0 do
    local u = pop()
    if not closed[u] then
      closed[u] = true
      if isGoal[u] then found = u break end
      for e = g.start[u], g.start[u + 1] - 1 do
        local t = g.to[e]
        local ng = gs[u] + g.cost[e]
        if not closed[t] and (not gs[t] or ng < gs[t]) then gs[t] = ng; par[t] = u; push(t, ng + h(t)) end
      end
      count = count + 1
      if count % 200 == 0 then pause() end
    end
  end
  if not found then return nil end
  local rev, i = {}, found
  while i do rev[#rev + 1] = i; i = par[i] end
  local path = {}
  for k = #rev, 1, -1 do
    local x, y = cityXY(g, rev[k])
    path[#path + 1] = { x, y, node = rev[k], lift = k < #rev and g.lift[rev[k]] and g.lift[rev[k + 1]] or nil }
  end
  return path, gs[found]
end

local cityRoute      -- { ui, tx, ty, px, py, path (false: none found), at, straight }
local cityJob        -- { co, ui, tx, ty, px, py }
local cityTried = -99
local cityWorker = CreateFrame("Frame")
cityWorker:Hide()
local function cityStep()
  local j = cityJob
  if not j then cityWorker:Hide() return end
  deadline = (debugprofilestop and debugprofilestop() or 0) + SLICE
  local ok, path, length = coroutine.resume(j.co)
  if coroutine.status(j.co) ~= "dead" then return end
  if not ok then
    if RG.RecordError then RG.RecordError("Walk (city): " .. tostring(path)) end
    path = nil
  end
  -- (a route no longer than the straight line, give or take, needs no leading: nothing's in the way)
  local straight = sqrt((j.tx - j.px) ^ 2 + (j.ty - j.py) ^ 2)
  cityRoute = { ui = j.ui, tx = j.tx, ty = j.ty, px = j.px, py = j.py, path = ok and path or false, at = 1,
    straight = ok and path and length and length <= straight * 1.25 + 10 or false }
  cityJob = nil
  cityWorker:Hide()
end
cityWorker:SetScript("OnUpdate", RG.PerfWrap("walk: city route", cityStep))

local function cityPlan(ui, c, px, py, tx, ty)
  local now = GetTime and GetTime() or 0
  if cityJob or (now - cityTried < 2 and now >= cityTried) then return end
  cityTried = now
  cityJob = { ui = ui, tx = tx, ty = ty, px = px, py = py }
  cityJob.co = coroutine.create(function()
    local g = cities[ui]
    if g == nil then
      -- (one city kept unpacked at a time: Orgrimmar's is a few megabytes)
      for k, v in pairs(cities) do if v then cities[k] = nil end end
      local d = RG.CITY_WALK and RG.CITY_WALK[ui]
      g = d and decodeCity(d) or false
      cities[ui] = g
    end
    if not g or g.c ~= c then return nil end
    local sources = surfacesAt(g, px, py)
    local goals = surfacesAt(g, tx, ty)
    if #sources == 0 or #goals == 0 then return nil end
    local on = standing(g, ui, sources)
    return citySearch(g, on and { on } or sources, goals, tx, ty)
  end)
  cityWorker:Show()
end

cityLead = function(c, px, py, tx, ty, ui)
  if not (RG.CITY_WALK and RG.CITY_WALK[ui]) or cities[ui] == false then return end
  local g = cities[ui]
  -- (where you stand, kept up as you walk: it's what tells the floors apart)
  if g and g.c == c then standing(g, ui, surfacesAt(g, px, py)) end
  if (tx - px) ^ 2 + (ty - py) ^ 2 < CITY_CLOSE * CITY_CLOSE then return end
  local r = cityRoute
  if r and (r.ui ~= ui or (r.tx - tx) ^ 2 + (r.ty - ty) ^ 2 > 100) then cityRoute, r = nil, nil end
  if cityJob and (cityJob.ui ~= ui or (cityJob.tx - tx) ^ 2 + (cityJob.ty - ty) ^ 2 > 100) then cityJob = nil end
  if not r then cityPlan(ui, c, px, py, tx, ty) return end
  if not r.path then
    -- no way found from there: try again once you've moved on
    if (px - r.px) ^ 2 + (py - r.py) ^ 2 > CITY_STRAY * CITY_STRAY then cityRoute = nil end
    return
  end
  local path = r.path
  local best, bestD
  for i = math.max(1, r.at - 4), math.min(#path, r.at + 30) do
    local d = (path[i][1] - px) ^ 2 + (path[i][2] - py) ^ 2
    if not bestD or d < bestD then best, bestD = i, d end
  end
  if bestD > CITY_STRAY * CITY_STRAY then cityRoute = nil; cityPlan(ui, c, px, py, tx, ty) return end
  r.at = best
  if r.straight then return end
  local aim = math.min(#path, best + CITY_AIM)
  r.aim = aim
  if aim == #path then return end   -- (the end of the route: the pin itself)
  for i = best, math.min(#path, best + CITY_AIM + 2) do
    if path[i].lift then return path[i][1] - px, path[i][2] - py, "Take the lift" end
  end
  return path[aim][1] - px, path[aim][2] - py, "Going round: follow the arrow"
end

-- Out of the city: its graph and route go (it's unpacked again, in a few frames, when you come back)
cityLeave = function()
  if next(cities) == nil and not cityRoute and not cityJob then return end
  cities, cityRoute, cityJob = {}, nil, nil
end

--- (for the checks: the city search under way, the route found, and the surface you're taken to stand on)
function RG.CityWalkState() return cityJob ~= nil, cityRoute, here end
function RG.CityWalkReset() cities, here, cityRoute, cityJob, cityTried = {}, nil, nil, nil, -99 end
