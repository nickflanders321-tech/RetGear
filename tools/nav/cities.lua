-- Packs CityWalk.lua: the walking graph of the cities built in layers (Undercity, Ironforge, Orgrimmar; Thunder Bluff
-- below), floors and all, for the arrow (Walk.lua). Walk.lua's grid is the base ground only: under the Ruins of
-- Lordaeron that's the ruins, in Ironforge the mountain's top, so in these cities the arrow pointed straight through
-- walls.
--
-- The ground and its floors are Shortest Path Forever's bake (github.com/cjber/shortest-path-forever, by cjber,
-- GPL-3.0-or-later; Waypath+ is GPL-3.0 too). Its floor format is involved, so its own grid decoder
-- (Routing/PathGrid.lua) reads it here, run in a sandbox with nothing but math, string, table and coroutine (no io, no
-- os, no loading): every walkable surface in each city's box, and the steps between them that its navmesh walk
-- allows. Its lifts join the floors. Only the biggest connected piece is kept (the city, not a ledge on the cliffs).
--
-- Usage (tools/nav/cities.sh does both; CITY_DUMP=DIR also writes each city's surfaces and steps to DIR/kept<uiMap>.txt):
--   python3 tools/nav/cities.py <ShortestPathForever folder>
--   lua5.1 tools/nav/cities.lua <ShortestPathForever folder> <commit or version> [OUT.lua]
local spf, rev, outPath = arg[1], arg[2], arg[3] or "CityWalk.lua"
assert(spf and rev, "usage: lua5.1 tools/nav/cities.lua <ShortestPathForever folder> <commit or version> [OUT.lua]")
local CACHE = "tools/harness/.cache/nav/city%d.lua"
-- uiMap, name, highest surface kept (yards; nil: all): the Undercity is under the ruins, Ironforge under its mountain
local CITIES = {
  { 1458, "Undercity", 20 },
  { 1455, "Ironforge", 560 },
  { 1454, "Orgrimmar" },
  -- Thunder Bluff is left out for now: the bake has no rope bridge to the Elder Rise (a 50-yard gap), so a route
  -- there would lead down to the ground under it. Its bridge ends need walking in the game first, then a hand link here.
  -- { 1456, "Thunder Bluff" },
}
local LIFT = 120   -- a lift ride, in yards of walking (a wait and a ride)

local A = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function sym(n) assert(n >= 0 and n < 64, n) return A:sub(n + 1, n + 1) end
local function sym2(n) assert(n >= 0 and n < 4096, n) return sym(math.floor(n / 64)) .. sym(n % 64) end
local function sym3(n) assert(n >= 0 and n < 262144, n) return sym(math.floor(n / 4096)) .. sym2(n % 4096) end

local function readFile(p)
  local f = assert(io.open(p, "rb"))
  local s = f:read("*a"); f:close()
  return s
end

-- Shortest Path Forever's grid decoder, in a sandbox
local function decoder(data, mapID)
  local src = readFile(spf .. "/Routing/PathGrid.lua")
  local chunk = assert(loadstring(src, "PathGrid.lua"))
  local env = {
    math = math, string = string, table = table, coroutine = coroutine,
    pairs = pairs, ipairs = ipairs, next = next, type = type, select = select, unpack = unpack,
    tonumber = tonumber, tostring = tostring, error = error, assert = assert, pcall = pcall,
    setmetatable = setmetatable, getmetatable = getmetatable, rawget = rawget, rawset = rawset,
    ShortestPathForeverPathData = { [mapID] = data },
  }
  env._G = env
  setfenv(chunk, env)
  local ns = {}
  chunk("ShortestPathForever", ns)
  assert(ns.PathGrid, "PathGrid.lua didn't load")
  return ns.PathGrid
end

local floor, sqrt = math.floor, math.sqrt
local DX, DY = { 1, -1, 0, 0, 1, 1, -1, -1 }, { 0, 0, 1, -1, 1, -1, 1, -1 }

local function pack(ui, name, zmax)
  local d = dofile(string.format(CACHE, ui))
  local data = { graph = d.graph, grid = d.grid, height = d.height, floor = d.floor, terrain = d.terrain, ceiling = d.ceiling }
  for k, v in pairs(d.head) do data[k] = v end
  assert(data.format == 4, name .. ": grid format " .. tostring(data.format))
  local PG = decoder(data, d.map)
  local st = PG.State(d.map)
  local C, ny, cs = st.C, st.ny, st.cs
  local bx0, by0, bx1, by1 = d.box[1], d.box[2], d.box[3], d.box[4]
  -- the box in global cells
  local gx0, gy0 = floor((bx0 - st.x0) / cs), floor((by0 - st.y0) / cs)
  local gx1, gy1 = floor((bx1 - st.x0) / cs), floor((by1 - st.y0) / cs)
  local NY = gy1 - gy0 + 1
  -- every surface: key k * 100000 + node
  local nodes, byKey = {}, {}
  for key in pairs(data.grid) do
    local k = key - 1
    local val = PG.grid(st, k)
    if val then
      local at, z = st.at[k], st.z[k]
      local function add(node, lc)
        local gx = floor(k / ny) * C + floor(lc / C)
        local gy = (k % ny) * C + lc % C
        local h = z[node + 1]
        if gx >= gx0 and gx <= gx1 and gy >= gy0 and gy <= gy1 and h and (not zmax or h <= zmax) then
          local n = { k = k, node = node, gx = gx, gy = gy, z = h, cell = (gx - gx0) * NY + (gy - gy0) }
          nodes[#nodes + 1] = n; byKey[k * 100000 + node] = n
        end
      end
      for lc = 0, C * C - 1 do if val[lc + 1] ~= 0 then add(lc, lc) end end
      for i, lc in pairs(at) do if i > C * C and lc then add(i - 1, lc) end end
    end
  end
  -- the steps to a neighbouring cell, as the bake's walk allows them
  local outK, outN, outC, outW = {}, {}, {}, {}
  local odd = 0
  for _, n in ipairs(nodes) do
    n.to = {}
    for dir = 1, 8 do
      for i = #outK, 1, -1 do outK[i], outN[i], outC[i] = nil, nil, nil end
      local cnt = PG.neighbours(st, n.k, n.node, n.gx, n.gy, DX[dir], DY[dir], false, outK, outN, outC, nil, outW) or 0
      for i = 1, cnt do
        local t = byKey[outK[i] * 100000 + outN[i]]
        if t and t.gx == n.gx + DX[dir] and t.gy == n.gy + DY[dir] then
          n.to[dir] = t   -- (one surface a direction: the bake links each step to one landing)
        elseif t then odd = odd + 1 end
      end
    end
  end
  -- and its other links (as its own search reads them, Routing/Path.lua gridSteps): a stair to another floor of the
  -- same cell, a drop, a step it priced round a corner. Inside one map tile only, like there.
  local far = 0
  for _, n in ipairs(nodes) do
    local l = st.links[n.k] and st.links[n.k][n.node + 1]
    local z = st.z[n.k]
    local cell = n.node < C * C and n.node or st.at[n.k][n.node + 1]
    local ux, uy = floor(cell / C), cell % C
    for e = 1, l and #l or 0 do
      local entry = l[e]
      local tx, ty = ux + entry % 16 - 8, uy + floor(entry / 16) % 16 - 8
      if tx >= 0 and ty >= 0 and tx < C and ty < C then
        local v = PG.surface(st, n.k, tx * C + ty, floor(entry / 256) % 64 - 1, z[n.node + 1])
        local t = v and byKey[n.k * 100000 + v]
        if t and t ~= n then
          local ddx, ddy = tx - ux, ty - uy
          local cost = floor(entry / 16384) % 4096
          local dir
          for d = 1, 8 do if DX[d] == ddx and DY[d] == ddy then dir = d end end
          if cost == 0 and dir and (not n.to[dir] or n.to[dir] == t) then
            n.to[dir] = t
          else
            if cost == 0 then cost = sqrt((ddx * cs) ^ 2 + (ddy * cs) ^ 2 + (t.z - n.z) ^ 2) end
            n.far = n.far or {}
            n.far[#n.far + 1] = { t, math.max(1, floor(cost + 0.5)) }
            far = far + 1
          end
        end
      end
    end
  end
  -- the connected pieces (a step either way joins two surfaces)
  local back = {}
  for _, n in ipairs(nodes) do
    for _, t in pairs(n.to) do back[t] = back[t] or {}; back[t][#back[t] + 1] = n end
    for _, f in ipairs(n.far or {}) do back[f[1]] = back[f[1]] or {}; back[f[1]][#back[f[1]] + 1] = n end
  end
  local function pieces(liftOf)
    local comp, size = {}, {}
    for _, n in ipairs(nodes) do
      if not comp[n] then
        local count, stack = 0, { n }
        comp[n] = n
        while #stack > 0 do
          local m = table.remove(stack); count = count + 1
          local function visit(t) if not comp[t] then comp[t] = n; stack[#stack + 1] = t end end
          for _, t in pairs(m.to) do visit(t) end
          for _, f in ipairs(m.far or {}) do visit(f[1]) end
          for _, t in ipairs(back[m] or {}) do visit(t) end
          for _, t in ipairs(liftOf and liftOf[m] or {}) do visit(t) end
        end
        size[n] = count
      end
    end
    return comp, size
  end
  -- lifts: each top joined to its bottom (Data/Transports.lua lists them in pairs), landing on the ground beside the
  -- car that leads somewhere (not the car's own floor, a piece on its own)
  local comp0, size0 = pieces()
  local function landing(x, y, z)
    local best, bs, bd
    for _, n in ipairs(nodes) do
      local nx, nyy = st.x0 + (n.gx + 0.5) * cs, st.y0 + (n.gy + 0.5) * cs
      local dxy = sqrt((nx - x) ^ 2 + (nyy - y) ^ 2)
      if dxy < 4 * cs and math.abs(n.z - z) < 10 then
        local sz, dd = size0[comp0[n]], dxy + math.abs(n.z - z)
        if not bs or sz > bs or (sz == bs and dd < bd) then best, bs, bd = n, sz, dd end
      end
    end
    return best
  end
  local lifts, liftOf = {}, {}
  for i, a in ipairs(d.lifts) do
    local b = d.lifts[i + 1]
    if a.name == "Top" and b and b.name == "Bottom" and b.site == a.site then
      local na, nb = landing(a.x, a.y, a.z), landing(b.x, b.y, b.z)
      if na and nb then
        lifts[#lifts + 1] = { na, nb, a.site }
        liftOf[na] = liftOf[na] or {}; liftOf[na][#liftOf[na] + 1] = nb
        liftOf[nb] = liftOf[nb] or {}; liftOf[nb][#liftOf[nb] + 1] = na
      elseif not zmax or (a.z <= zmax and b.z <= zmax) then
        print(string.format("  %s: %s has no landing on the walking ground", name, a.site))
      end
    end
  end
  -- the biggest piece is the city
  local comp, size = pieces(liftOf)
  local best, bestSize = nil, 0
  for root, sz in pairs(size) do if sz > bestSize then best, bestSize = root, sz end end
  local kept = {}
  for _, n in ipairs(nodes) do if comp[n] == best then kept[#kept + 1] = n end end
  table.sort(kept, function(a, b) if a.cell ~= b.cell then return a.cell < b.cell end return a.z < b.z end)
  local index, layer = {}, {}
  local lastCell, li = -1, 0
  for i, n in ipairs(kept) do
    index[n] = i
    if n.cell ~= lastCell then lastCell, li = n.cell, 0 else li = li + 1 end
    layer[n] = li
  end
  -- each surface: its cell (from the one before), height, the directions it steps in, and for the steps that land
  -- on a surface other than its cell's lowest, which one
  local out, prev, steps, multi = {}, 0, 0, 0
  for _, n in ipairs(kept) do
    local delta = n.cell - prev; prev = n.cell
    out[#out + 1] = delta < 62 and sym(delta) or (sym(62) .. sym3(delta))
    out[#out + 1] = sym2(floor(n.z + 0.5) + 2048)
    local mask, nz, layers = 0, 0, {}
    for dir = 1, 8 do
      local t = n.to[dir]
      if t and index[t] then
        mask = mask + 2 ^ (dir - 1); steps = steps + 1
        if layer[t] > 0 then nz = nz + 2 ^ (dir - 1); layers[#layers + 1] = sym(layer[t]); multi = multi + 1 end
      end
    end
    out[#out + 1] = sym2(mask) .. sym2(nz) .. table.concat(layers)
  end
  local dump = os.getenv("CITY_DUMP")
  if dump then
    local f = assert(io.open(dump .. "/kept" .. ui .. ".txt", "w"))
    for i, n in ipairs(kept) do
      local line = { i, st.x0 + (n.gx + 0.5) * cs, st.y0 + (n.gy + 0.5) * cs, n.z, 0 }
      for _, t in pairs(n.to) do if index[t] then line[#line + 1] = index[t] end end
      for _, f in ipairs(n.far or {}) do if index[f[1]] then line[#line + 1] = index[f[1]] end end
      f:write(table.concat(line, " "), "\n")
    end
    f:close()
  end
  local liftList, farList = {}, {}
  for _, l in ipairs(lifts) do
    if index[l[1]] and index[l[2]] then liftList[#liftList + 1] = string.format("%d, %d", index[l[1]], index[l[2]]) end
  end
  for _, n in ipairs(kept) do
    for _, f in ipairs(n.far or {}) do
      if index[f[1]] then farList[#farList + 1] = string.format("%d,%d,%d", index[n], index[f[1]], f[2]) end
    end
  end
  print(string.format("%s: %d surfaces (%d left out: not joined to the city), %d steps (%d onto an upper floor), %d links, %d lifts%s",
    name, #kept, #nodes - #kept, steps, multi, #farList, #liftList, odd > 0 and (", " .. odd .. " steps past a neighbour left out") or ""))
  return string.format("  [%d] = { name = %q, c = %d, x0 = %.3f, y0 = %.3f, cs = %.6f, ny = %d, n = %d, lift = %d,\n    lifts = { %s },\n    links = { %s },\n    nodes = %q },\n",
    ui, name, d.map, st.x0 + gx0 * cs, st.y0 + gy0 * cs, cs, NY, #kept, LIFT, table.concat(liftList, ", "), table.concat(farList, ","), table.concat(out))
end

local parts = {}
for _, c in ipairs(CITIES) do parts[#parts + 1] = pack(c[1], c[2], c[3]) end
local f = assert(io.open(outPath, "wb"))
f:write("-- GENERATED by tools/nav/cities.sh: don't edit. The walking graph of the cities built in layers, floors and lifts\n")
f:write("-- included, about 8 yards a cell. From Shortest Path Forever (github.com/cjber/shortest-path-forever, " .. rev .. ")\n")
f:write("-- by cjber, GPL-3.0-or-later, baked from the game's terrain. Walk.lua's city routes read it.\n")
f:write("-- Each surface: its cell (from the one before), height + 2048, the directions it steps in, and which surface\n")
f:write("-- up a step lands on where that isn't its cell's lowest. Cell = (x cell) * ny + (y cell) from x0, y0 (UnitPosition's\n")
f:write("-- frame: x north, y west, yards). Directions: +x, -x, +y, -y, +x+y, +x-y, -x+y, -x-y. Lifts: surface pairs;\n")
f:write("-- links: from, to, yards (a stair to another floor of the cell, a drop, a longer step), one way.\n")
f:write("local _, RG = ...\nRG.CITY_WALK = {\n")
for _, p in ipairs(parts) do f:write(p) end
f:write("}\n")
f:close()
print("wrote " .. outPath)
