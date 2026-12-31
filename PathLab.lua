-- PathLab (a separate add-on by JomDarbert) plans walking routes over a 3D model of the ground. When it's the one picked
-- under Settings > Guide > Walking directions, Waypath+ hands it the place the arrow is on and our own arrow follows its
-- route; PathLab draws the line on the map and the minimap. (Shortest Path Forever, the other one, leads with its own
-- arrow and moves the game's pin: Speed.lua.) Only its public table is used, PathlabAPI, version 3 on (its Way.lua);
-- its places are world yards, x north and y west, as ours.
local _, RG = ...

local OWNER = "Waypath+"
local AIM = 8         -- yards: the arrow points at the first corner of the route at least this far off
local STRAY = 40      -- yards off the route before our own way leads, until PathLab has planned again
local SAME = 5        -- yards: its goal is our place
local NEAR = 10       -- yards from the place where the arrow says you've arrived
local AGAIN = 30      -- yards further out than where its route was ended before it's asked for one again
local RETRY = 10      -- seconds before a place it refused is offered again

local function api()
  local a = PathlabAPI
  if type(a) == "table" and type(a.version) == "number" and a.version >= 3 and type(a.SetGoal) == "function"
    and type(a.ClearGoal) == "function" and type(a.GetGoal) == "function" and type(a.GetRoute) == "function" then return a end
end
function RG.PathlabInstalled() return api() ~= nil end

--- Who gives the walking directions: "spf", "pathlab", or nil for Waypath+'s own. The one you picked while it's
--- installed, else the one that is (both and nothing picked: Shortest Path Forever, as before there was a choice).
function RG.PathAddon()
  if not (RG.db and RG.Opt("spf")) then return nil end
  local spf, lab = RG.SPFInstalled and RG.SPFInstalled(), RG.PathlabInstalled()
  if lab and (RG.db.pathAddon == "pathlab" or not spf) then return "pathlab" end
  return spf and "spf" or nil
end

local goalId, goalKey        -- the goal we gave it, and the pin it's for
local hold                   -- { key, serial, out }: not asked for this pin (near it, or you ended its route); out: until this far off
local triedKey, triedAt      -- the last place offered
local path, pathAt, at       -- its route's first leg { x, y }, when it was read, and the corner you're past
local pathEnds, pathHint     -- does that leg reach the place itself; what comes after it ("Fly from ... to ...")
local dirty, listening = true, false

local function now() return GetTime and GetTime() or 0 end
local function forget() goalId, goalKey, path, pathHint, dirty = nil, nil, nil, nil, true end

--- Ends the route we asked for (never one of your own).
function RG.PathlabEnd()
  local a, id = api(), goalId
  forget()
  triedKey = nil
  if a and id then pcall(a.ClearGoal, id) end
end

local serialNow
local function listen(a)
  if listening or type(a.Subscribe) ~= "function" then return end
  listening = true
  pcall(a.Subscribe, function(event, id)
    if event == "route" then dirty = true return end
    if not goalId or id ~= goalId then return end
    -- it ended our goal. You cleared it there, or picked another place: it stays off for this pin. It arrived first:
    -- it has taken the pin off the map, so the guide may put it back while the step isn't done.
    hold = { key = goalKey, serial = serialNow }
    forget()
    if event == "arrived" and RG.PathlabArrived then RG.PathlabArrived() end
  end)
end

local STEP = {
  flight = function(s) return s.to and ("Fly" .. (s.from and (" from " .. s.from) or "") .. " to " .. s.to) end,
  transport = function(s) return s.to and ("Ride" .. (s.from and (" from " .. s.from) or "") .. " to " .. s.to) end,
  tram = function(s) return "Take the tram" .. (s.to and (" to " .. s.to) or "") end,
  portal = function(s) return "Take the portal" .. (s.to and (" to " .. s.to) or "") end,
  teleport = function(s) return s.name and ("Use " .. s.name) end,
}
local function read(a, goal, t)
  path, pathAt, at, pathEnds, pathHint, dirty = nil, t, 1, false, nil, false
  local ok, legs = pcall(a.GetRoute)
  local leg = ok and type(legs) == "table" and legs[1]
  if not (leg and leg.kind == "walk" and not leg.later and type(leg.points) == "table" and #leg.points >= 2) then return end
  path = leg.points
  path.map = leg.map
  pathEnds = true
  for _, s in ipairs(type(goal.steps) == "table" and goal.steps or {}) do
    if s.kind ~= "walk" then
      pathEnds = false
      local f = STEP[s.kind]
      pathHint = f and f(s) or nil
      break
    end
  end
end

-- where you are on the route: the nearest point on it, from a little behind to some way ahead of the last one
local function follow(px, py)
  local best, bestD, bx, by
  for i = math.max(1, at - 3), math.min(#path - 1, at + 30) do
    local p, q = path[i], path[i + 1]
    local ex, ey = q.x - p.x, q.y - p.y
    local len2 = ex * ex + ey * ey
    local k = len2 > 0 and math.max(0, math.min(1, ((px - p.x) * ex + (py - p.y) * ey) / len2)) or 0
    local x, y = p.x + ex * k, p.y + ey * k
    local d = (x - px) ^ 2 + (y - py) ^ 2
    if not bestD or d < bestD then best, bestD, bx, by = i, d, x, y end
  end
  if not best or bestD > STRAY * STRAY then return nil end
  at = best
  local left, aim = 0, nil
  for i = best + 1, #path do
    local p = path[i]
    left = left + math.sqrt((p.x - bx) ^ 2 + (p.y - by) ^ 2)
    bx, by = p.x, p.y
    if not aim and (p.x - px) ^ 2 + (p.y - py) ^ 2 >= AIM * AIM then aim = p end
  end
  aim = aim or path[#path]
  return aim.x - px, aim.y - py, left
end

local seenAt, seenKey, goalThere = -99, nil, false
--- Ten times a second from the arrow (Speed.lua), with PathLab picked. p: key and serial (which pin, which placing of
--- it), map, x, y (0-1) and label, ours (Waypath+ placed it), c, wx, wy (where it is in the world), pc, px, py (where
--- you are), d (yards to it, nil on another continent), area (the hunting ground's yards round it).
--- Returns the way to head (dx, dy: north, west), the yards left on foot, whether that walk ends at the place, and
--- what comes after it; nil when PathLab has no route for this place.
function RG.PathlabLead(p)
  local a = api()
  if not a then return end
  listen(a)
  serialNow = p.serial
  if goalId and goalKey ~= p.key then forget() end
  local t = now()
  if hold and (hold.key ~= p.key or hold.serial ~= p.serial or (hold.out and p.d and p.d > hold.out)) then hold = nil end
  local set = type(PathlabOptions) == "table" and tonumber(PathlabOptions.arrivalDistance) or 4
  local near = math.max(NEAR, set + 6)
  local close, inArea = p.d and p.d < near, p.d and p.area and p.d < p.area
  -- its goal, looked at once a second and whenever its route changes (reading it copies it)
  if seenKey ~= p.key or t - seenAt >= 1 or t < seenAt or (dirty and t - seenAt >= 0.3) then
    seenAt, seenKey, goalThere = t, p.key, false
    local ok, g = pcall(a.GetGoal)
    g = ok and type(g) == "table" and g or nil
    if g and p.c and g.map == p.c and g.x and g.y and (g.x - p.wx) ^ 2 + (g.y - p.wy) ^ 2 < SAME * SAME then
      goalThere = true
      -- (ours from before a /reload: PathLab keeps it)
      if g.owner == OWNER then goalId, goalKey = g.id, p.key end
      if dirty or not pathAt or t - pathAt >= 5 or t < pathAt then read(a, g, t) end
    else
      path, dirty = nil, true
      if p.ours and not hold and not close and not inArea and (triedKey ~= p.key or t - triedAt >= RETRY or t < triedAt) then
        triedKey, triedAt = p.key, t
        local fine, given, id = pcall(a.SetGoal, p.map, p.x, p.y, p.label, { owner = OWNER })
        if fine and given then goalId, goalKey = id, p.key end
        return
      end
    end
  end
  local dx, dy, left
  if goalThere and path and path.map == p.pc then dx, dy, left = follow(p.px, p.py) end
  -- There, or as good as: its route is ended before PathLab arrives itself, which would take the pin off the map (our
  -- arrow says "You're here" and waits by it, and in a hunting area it stays till you're done). Not while the way on
  -- foot is still long: under the place, or over it.
  if goalId and p.d then
    if inArea or (close and (not left or not pathEnds or left < 40)) then
      hold = { key = p.key, serial = p.serial, out = math.max(near, p.area or 0) + AGAIN }
      RG.PathlabEnd()
      goalThere = false
      return
    end
  end
  return dx, dy, left, pathEnds, pathHint
end
