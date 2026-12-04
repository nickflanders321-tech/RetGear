-- tools/nav/demo.lua: walking routes on Durotar from Shortest Path Forever's grid (navcore.lua), then the same route
-- with a correction across it: a wall the route must go round. Writes the routes as JSON for draw.py.
--   python3 tools/nav/unpack.py "<the ShortestPathForever add-on folder>" 1     (once: the grid, in the harness cache)
--   lua5.1 tools/nav/demo.lua OUT.json
--   python3 tools/nav/draw.py OUT.json OUT.png
local NAV = dofile("tools/nav/navcore.lua")
local data = dofile("tools/harness/.cache/nav/nav1.lua")
local maps = dofile("tools/harness/.cache/maps.lua")
local out = arg[1] or "nav-demo.json"

local st = assert(NAV.New(data, function(D, field, key) return D[field] and D[field][key] end))
-- Durotar's place in the world: { continent, uMin, vMin, uMax, vMax, minX, minY, maxX, maxY }
local MAP = 1411
local at = maps.at[MAP]
local minX, minY, maxX, maxY = at[6], at[7], at[8], at[9]
-- map position (0-1, as the world map gives it) <-> the grid's frame (x north, y west, yards)
local function world(u, v) return maxX - v * (maxX - minX), maxY - u * (maxY - minY) end
local function onMap(x, y) return (maxY - y) / (maxY - minY), (maxX - x) / (maxX - minX) end

local PLACES = {
  { "Valley of Trials", 0.435, 0.675 },
  { "Razor Hill", 0.520, 0.425 },
  { "Orgrimmar's gate", 0.455, 0.125 },
  { "Sen'jin Village", 0.555, 0.745 },
}
local function place(name) for _, p in ipairs(PLACES) do if p[1] == name then return world(p[2], p[3]) end end end

local routes, walls = {}, {}
local function route(name, from, to)
  local ax, ay = place(from)
  local bx, by = place(to)
  local t0 = os.clock()
  local path, yards, looked = NAV.FindPath(st, ax, ay, bx, by)
  local ms = (os.clock() - t0) * 1000
  if not path then
    print(string.format("%-34s no route: %s (%s cells looked at)", name, tostring(yards), tostring(looked)))
    return nil
  end
  local turns = NAV.Turns(path)
  local crow = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
  print(string.format("%-34s %5.0f yd walk (%4.0f yd as the crow flies), %3d turns, %6d cells looked at, %4.0f ms", name, yards, crow, #turns, looked, ms))
  local pts = {}
  for _, p in ipairs(path) do local u, v = onMap(p[1], p[2]); pts[#pts + 1] = string.format("[%.5f, %.5f]", u, v) end
  routes[#routes + 1] = string.format('{ "name": "%s", "yards": %.0f, "points": [%s] }', name, yards, table.concat(pts, ", "))
  return path
end

route("Valley of Trials to Razor Hill", "Valley of Trials", "Razor Hill")
route("Razor Hill to Orgrimmar's gate", "Razor Hill", "Orgrimmar's gate")
local first = route("Valley of Trials to Sen'jin Village", "Valley of Trials", "Sen'jin Village")

-- a correction: a 90-yard wall across that route, halfway along (as a player who couldn't get through would mark it)
if first then
  local mid = first[math.floor(#first / 2)]
  local nxt = first[math.floor(#first / 2) + 3] or first[#first]
  local dx, dy = nxt[1] - mid[1], nxt[2] - mid[2]
  local len = math.sqrt(dx * dx + dy * dy)
  local px, py = -dy / len, dx / len
  local w = { kind = "wall", x1 = mid[1] - px * 45, y1 = mid[2] - py * 45, x2 = mid[1] + px * 45, y2 = mid[2] + py * 45, r = 6,
    note = "a fence the walking grid doesn't know" }
  NAV.Apply(st, { w })
  local u1, v1 = onMap(w.x1, w.y1)
  local u2, v2 = onMap(w.x2, w.y2)
  walls[#walls + 1] = string.format("[%.5f, %.5f, %.5f, %.5f]", u1, v1, u2, v2)
  route("... the same with a wall across it", "Valley of Trials", "Sen'jin Village")
end

local f = assert(io.open(out, "w"))
f:write(string.format('{ "map": %d, "routes": [%s], "walls": [%s] }\n', MAP, table.concat(routes, ", "), table.concat(walls, ", ")))
f:close()
print(string.format("%d tiles decoded; routes -> %s", st.decoded, out))
