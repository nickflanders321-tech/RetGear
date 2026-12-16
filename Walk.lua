-- Waypath+ walking routes: when something stands between you and your pin (a mountain, a cliff, a wall), the arrow
-- leads round it, point by point, over the walkable ground (NavCore.lua's search over WalkData0/1.lua's grid).
-- The search runs a few milliseconds a frame, so it never hitches; until it has an answer, and wherever it has none,
-- the arrow does what it did before. Not used in instances, on a flight, or in the cities built in layers (the grid
-- is the base ground only: no floors, caves or bridges over ground).
local _, RG = ...
local NAV = RG.NAV

local LAYERED = { [1454] = true, [1455] = true, [1456] = true, [1458] = true }   -- Orgrimmar, Ironforge, Thunder Bluff, Undercity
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
      path = nil
      if RG.RecordError then RG.RecordError("Walk: " .. tostring(path)) end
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
  if LAYERED[mapID] or (IsInInstance and IsInInstance()) or (UnitOnTaxi and UnitOnTaxi("player")) then return end
  local st = state(c)
  if not st then return end
  if route and (route.c ~= c or (route.tx - tx) ^ 2 + (route.ty - ty) ^ 2 > 100) then route = nil end
  if job and (job.c ~= c or (job.tx - tx) ^ 2 + (job.ty - ty) ^ 2 > 100) then job = nil end
  -- close by with nothing in the way: the straight arrow
  if (tx - px) ^ 2 + (ty - py) ^ 2 < 200 * 200 and clear(st, px, py, tx, ty) then return end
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
  if aim == #path then return end   -- (the end of the route: the pin itself)
  return path[aim][1] - px, path[aim][2] - py, "Going round: follow the arrow"
end

--- (for the checks: is a search under way, and the route found)
function RG.WalkState() return job ~= nil, route and route.path end
