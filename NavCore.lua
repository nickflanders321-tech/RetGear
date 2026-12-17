-- Waypath+ walking routes (a start, offline in tools/nav first): a path over a continent's walkable ground, on Shortest
-- Path Forever's baked walking grid (github.com/cjber/shortest-path-forever, by cjber, GPL-3.0-or-later; Waypath+ is
-- GPL-3.0 too), with Waypath+'s own corrections on top: ground the bake left open that you can't get through (a fence,
-- a cliff's lip, a wall) and steps it missed (a jump down it didn't see). Written to move into the add-on as it is:
-- no io, no os, no bit library. Walk.lua is the add-on's side of it.
--
-- The grid (format 4): a continent is cut into ADT tiles (1600/3 yards), each into cells x cells cells (67: about
-- 8 yards a cell). A cell is blocked (0), ground (1), water (2) or steep ground (3), with the steps out of it that the
-- bake's walk of the game's navmesh allows, a bit a direction: +x, -x, +y, -y, +x+y, +x-y, -x+y, -x-y. Positions are
-- in UnitPosition's frame (x north, y west), in yards. Left out for now: floors (caves, buildings, bridges over
-- ground), drops and ceilings; the route walks the base ground only.
local _, RG = ...
local NAV = {}
if RG then RG.NAV = NAV end
local floor, abs, min, byte = math.floor, math.abs, math.min, string.byte
local TILE = 1600 / 3
local DIAG = 1.41421356
local B64 = {}
do
  local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
  for i = 1, 64 do B64[byte(alphabet, i)] = i - 1 end
end
-- the eight steps, in the grid's bit order
local DX = { 1, -1, 0, 0, 1, 1, -1, -1 }
local DY = { 0, 0, 1, -1, 1, -1, 1, -1 }
local BIT = { 1, 2, 4, 8, 16, 32, 64, 128 }
NAV.DX, NAV.DY = DX, DY

-- ---------------------------------------------------------------------------
-- The grid
-- ---------------------------------------------------------------------------
-- A tile's cells and their steps, from its text: a palette (a count, then value * 256 + steps, two symbols each),
-- then a symbol a cell (0-46 a palette entry, 47 a literal in the next two, 48-63 the cell before 1-16 more times).
local function num2(s, i) return B64[byte(s, i)] * 64 + B64[byte(s, i + 1)] end
local function decode(s)
  local val, steps = {}, {}
  local count = B64[byte(s, 1)]
  local palette = {}
  for e = 0, count - 1 do palette[e] = num2(s, 2 + e * 2) end
  local n, i, v, m = 0, 2 + count * 2, 0, 0
  local len = #s
  while i <= len do
    local sym = B64[byte(s, i)]
    i = i + 1
    if sym >= 48 then
      for _ = 48, sym do n = n + 1; val[n], steps[n] = v, m end
    else
      local code = palette[sym]
      if sym == 47 then code, i = num2(s, i), i + 2 end
      v, m = floor(code / 256), code % 256
      n = n + 1; val[n], steps[n] = v, m
    end
  end
  return val, steps
end
NAV.Decode = decode

--- One continent's walking grid. data: its table as Shortest Path Forever bundles it (ShortestPathForeverPathData[map]:
--- cx0, cy0, nx, ny, cells, swim, format 4); text(data, "grid", k): tile k's decompressed text, or nil where the
--- tile has no ground (in the game C_EncodingUtil does it; offline tools/nav/unpack.py did it already).
function NAV.New(data, text)
  if data.format ~= 4 then return nil, "grid format " .. tostring(data.format) end
  local C = data.cells
  return { D = data, text = text, C = C, ny = data.ny, GX = data.nx * C, GY = data.ny * C,
    x0 = data.cx0 * TILE, y0 = data.cy0 * TILE, cs = TILE / C, swim = data.swim or 3,
    val = {}, steps = {}, decoded = 0, blocked = {}, extra = {}, corrections = 0 }
end

local function tile(st, k)
  local v = st.val[k]
  if v ~= nil then return v, st.steps[k] end
  local s = st.text(st.D, "grid", k + 1)
  if not s then st.val[k] = false; return false end
  local val, steps = decode(s)
  st.val[k], st.steps[k] = val, steps
  st.decoded = st.decoded + 1
  return val, steps
end

--- The cell at grid position gx, gy: its value (0 blocked, 1 ground, 2 water, 3 steep) and its steps (a bit a direction).
local function cellAt(st, gx, gy)
  if gx < 0 or gy < 0 or gx >= st.GX or gy >= st.GY then return 0, 0 end
  local C = st.C
  local val, steps = tile(st, floor(gx / C) * st.ny + floor(gy / C))
  if not val then return 0, 0 end
  local i = (gx % C) * C + gy % C + 1
  return val[i] or 0, steps[i] or 0
end
NAV.CellAt = cellAt

--- The grid position of a point (nil off the grid), and the middle of a cell.
function NAV.Locate(st, x, y)
  local gx, gy = floor((x - st.x0) / st.cs), floor((y - st.y0) / st.cs)
  if gx < 0 or gy < 0 or gx >= st.GX or gy >= st.GY then return nil end
  return gx, gy
end
function NAV.Center(st, gx, gy) return st.x0 + (gx + 0.5) * st.cs, st.y0 + (gy + 0.5) * st.cs end

local function hasStep(steps, d) return floor(steps / BIT[d]) % 2 == 1 end

--- The nearest cell to (x, y) a route can start or end on: walkable, with a step out, not blocked by a correction.
--- Within r cells (default 4). gx, gy, or nil.
function NAV.Snap(st, x, y, r)
  local cx, cy = NAV.Locate(st, x, y)
  if not cx then return nil end
  local best, bestD
  r = r or 4
  for dx = -r, r do
    for dy = -r, r do
      local gx, gy = cx + dx, cy + dy
      local v, steps = cellAt(st, gx, gy)
      if v ~= 0 and v ~= 2 and steps ~= 0 and not st.blocked[gx * st.GY + gy] then
        local d = dx * dx + dy * dy
        if not bestD or d < bestD then best, bestD = { gx, gy }, d end
      end
    end
  end
  if best then return best[1], best[2] end
end

-- ---------------------------------------------------------------------------
-- Corrections: Waypath+'s own fixes over the bake
-- ---------------------------------------------------------------------------
--- { kind = "block", x, y, r }: nobody gets through a disc of radius r yards (a fence post, a rock the bake missed);
--- { kind = "wall", x1, y1, x2, y2, r }: nor along a line, r yards either side (a fence, a cliff's lip);
--- { kind = "step", x1, y1, x2, y2 }: a step from one spot to the other the bake missed (a jump down; one way).
--- Each also carries map (the continent) and note (what it is, for people) when stored; these read x, y only.
function NAV.Apply(st, list)
  local GY = st.GY
  local function blockCell(gx, gy) st.blocked[gx * GY + gy] = true end
  local function disc(x, y, r)
    local ax, ay = NAV.Locate(st, x - r, y - r)
    local bx, by = NAV.Locate(st, x + r, y + r)
    if not (ax and bx) then return end
    for gx = ax, bx do
      for gy = ay, by do
        local cx, cy = NAV.Center(st, gx, gy)
        if (cx - x) ^ 2 + (cy - y) ^ 2 <= r * r then blockCell(gx, gy) end
      end
    end
  end
  for _, c in ipairs(list or {}) do
    if c.kind == "block" then
      disc(c.x, c.y, math.max(c.r or 0, st.cs * 0.75))
      st.corrections = st.corrections + 1
    elseif c.kind == "wall" then
      local len = math.sqrt((c.x2 - c.x1) ^ 2 + (c.y2 - c.y1) ^ 2)
      local r = math.max(c.r or 0, st.cs * 0.75)
      local n = math.max(1, math.ceil(len / (st.cs * 0.5)))
      for i = 0, n do disc(c.x1 + (c.x2 - c.x1) * i / n, c.y1 + (c.y2 - c.y1) * i / n, r) end
      st.corrections = st.corrections + 1
    elseif c.kind == "step" then
      local ax, ay = NAV.Locate(st, c.x1, c.y1)
      local bx, by = NAV.Locate(st, c.x2, c.y2)
      if ax and bx then
        local from = ax * GY + ay
        st.extra[from] = st.extra[from] or {}
        table.insert(st.extra[from], bx * GY + by)
        st.corrections = st.corrections + 1
      end
    end
  end
end

-- ---------------------------------------------------------------------------
-- The search: A* over the cells, eight ways, straight steps 1 and diagonal ones 1.41 cells, water at the bake's swim
-- cost (when swimming is allowed)
-- ---------------------------------------------------------------------------
local function push(h, f, v)
  local n = h.n + 1
  h.n = n
  local hf, hv = h.f, h.v
  while n > 1 do
    local p = floor(n / 2)
    if hf[p] <= f then break end
    hf[n], hv[n] = hf[p], hv[p]
    n = p
  end
  hf[n], hv[n] = f, v
end
local function pop(h)
  local hf, hv = h.f, h.v
  local top = hv[1]
  local lf, lv = hf[h.n], hv[h.n]
  hf[h.n], hv[h.n] = nil, nil
  h.n = h.n - 1
  local n, size = 1, h.n
  while true do
    local c = n * 2
    if c > size then break end
    if c < size and hf[c + 1] < hf[c] then c = c + 1 end
    if hf[c] >= lf then break end
    hf[n], hv[n] = hf[c], hv[c]
    n = c
  end
  if size > 0 then hf[n], hv[n] = lf, lv end
  return top
end

--- A walking route from (ax, ay) to (bx, by): { { x, y }, ... } from start to goal (each cell's middle), its length
--- in yards and how many cells it looked at; or nil and why ("outside", "no way", "too far").
--- opts: water (true: may swim, at the swim cost), maxCells (give up after this many; 400000 by default), pause
--- (called every few hundred cells: in the game it yields the coroutine when the frame's time is used up).
function NAV.FindPath(st, ax, ay, bx, by, opts)
  opts = opts or {}
  local sgx, sgy = NAV.Snap(st, ax, ay)
  local tgx, tgy = NAV.Snap(st, bx, by)
  if not (sgx and tgx) then return nil, "outside" end
  local GY = st.GY
  local start, goal = sgx * GY + sgy, tgx * GY + tgy
  local water, swim, blocked, extra = opts.water, st.swim, st.blocked, st.extra
  local g, came, closed = { [start] = 0 }, {}, {}
  local heap = { n = 0, f = {}, v = {} }
  local function guess(gx, gy)
    local dx, dy = abs(gx - tgx), abs(gy - tgy)
    return dx + dy + (DIAG - 2) * min(dx, dy)
  end
  push(heap, guess(sgx, sgy), start)
  local looked, most = 0, opts.maxCells or 400000
  while heap.n > 0 do
    local cur = pop(heap)
    if cur == goal then break end
    if not closed[cur] then
      closed[cur] = true
      looked = looked + 1
      if looked > most then return nil, "too far", looked end
      if opts.pause and looked % 100 == 0 then opts.pause() end
      local gx, gy = floor(cur / GY), cur % GY
      local v, steps = cellAt(st, gx, gy)
      local gc = g[cur]
      for d = 1, 8 do
        if hasStep(steps, d) then
          local nx, ny = gx + DX[d], gy + DY[d]
          local nid = nx * GY + ny
          if not closed[nid] and not blocked[nid] then
            local nv = cellAt(st, nx, ny)
            if nv ~= 0 and (nv ~= 2 or water) then
              local ng = gc + (d > 4 and DIAG or 1) * ((nv == 2 or v == 2) and swim or 1)
              local old = g[nid]
              if not old or ng < old then
                g[nid], came[nid] = ng, cur
                push(heap, ng + guess(nx, ny), nid)
              end
            end
          end
        end
      end
      local more = extra[cur]
      if more then
        for _, nid in ipairs(more) do
          if not closed[nid] and not blocked[nid] then
            local nx, ny = floor(nid / GY), nid % GY
            local ng = gc + math.sqrt((nx - gx) ^ 2 + (ny - gy) ^ 2)
            local old = g[nid]
            if not old or ng < old then
              g[nid], came[nid] = ng, cur
              push(heap, ng + guess(nx, ny), nid)
            end
          end
        end
      end
    end
  end
  if start ~= goal and not came[goal] then return nil, "no way", looked end
  local cells, c = {}, goal
  while c do
    cells[#cells + 1] = c
    c = came[c]
  end
  local path = {}
  for i = #cells, 1, -1 do
    local gx, gy = floor(cells[i] / GY), cells[i] % GY
    local x, y = NAV.Center(st, gx, gy)
    path[#path + 1] = { x, y, gx = gx, gy = gy }
  end
  return path, (g[goal] or 0) * st.cs, looked
end

--- The route's turns: the points where it changes direction (and its two ends), for an arrow to follow from one to
--- the next.
function NAV.Turns(path)
  if #path <= 2 then return path end
  local out = { path[1] }
  for i = 2, #path - 1 do
    local a, b, c = path[i - 1], path[i], path[i + 1]
    if (b.gx - a.gx) ~= (c.gx - b.gx) or (b.gy - a.gy) ~= (c.gy - b.gy) then out[#out + 1] = b end
  end
  out[#out + 1] = path[#path]
  return out
end

return NAV
