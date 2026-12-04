-- tools/nav/test.lua: navcore.lua on a small made-up grid (no Shortest Path Forever data needed).
--   lua5.1 tools/nav/test.lua      (prints PASS or the failures, and exits 1 on a failure)
local NAV = dofile("tools/nav/navcore.lua")
local A = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function sym(n) return A:sub(n + 1, n + 1) end
-- a tile's text as the bundle has it: palette { blocked, ground with every step }, then a symbol a cell
local function tileText(open)
  local t = { sym(2), sym(0), sym(0), sym(7), sym(63) }   -- 511 = 7 * 64 + 63: ground, all eight steps
  for i = 1, #open do t[#t + 1] = open[i] and sym(1) or sym(0) end
  return table.concat(t)
end
local C, N = 8, 2   -- 8 x 8 cells a tile, 2 x 2 tiles: a 16 x 16 grid
local function grid(blockedAt)
  local data = { format = 4, cells = C, nx = N, ny = N, cx0 = 0, cy0 = 0, swim = 3, grid = {} }
  for tx = 0, N - 1 do
    for ty = 0, N - 1 do
      local open = {}
      for lx = 0, C - 1 do
        for ly = 0, C - 1 do
          local gx, gy = tx * C + lx, ty * C + ly
          open[lx * C + ly + 1] = not blockedAt(gx, gy)
        end
      end
      data.grid[tx * N + ty + 1] = tileText(open)
    end
  end
  return NAV.New(data, function(D, field, key) return D[field][key] end)
end

local fails, checks = {}, 0
local function ok(cond, msg) checks = checks + 1; if not cond then fails[#fails + 1] = msg end end
local cs = (1600 / 3) / C
local function at(gx, gy) return (gx + 0.5) * cs, (gy + 0.5) * cs end

-- 1. open ground: the straight diagonal
local st = grid(function() return false end)
local ax, ay = at(1, 1)
local bx, by = at(14, 14)
local path, yards = NAV.FindPath(st, ax, ay, bx, by)
ok(path and #path == 14, "open ground: 14 cells corner to corner (got " .. tostring(path and #path) .. ")")
ok(yards and math.abs(yards - 13 * 1.41421356 * cs) < 1, "open ground: the diagonal's length")

-- 2. a wall down the middle with a gap at the far end: the route goes through the gap
st = grid(function(gx, gy) return gx == 8 and gy < 14 end)
path = NAV.FindPath(st, ax, ay, at(14, 1))
local through
for _, p in ipairs(path or {}) do if p.gx == 8 then through = p.gy end end
ok(path and through and through >= 14, "a wall: through its gap (crossed at " .. tostring(through) .. ")")

-- 3. a correction closes the gap: no way through
local gx1, gy1 = at(8, 14)
local gx2, gy2 = at(8, 15)
NAV.Apply(st, { { kind = "wall", x1 = gx1, y1 = gy1, x2 = gx2, y2 = gy2, r = 1 } })
local none, why = NAV.FindPath(st, ax, ay, at(14, 1))
ok(not none and why == "no way", "a wall correction closes the gap (" .. tostring(why) .. ")")

-- 4. a step correction over the wall (a jump the bake missed) opens it again, the short way
local sx1, sy1 = at(7, 2)
local sx2, sy2 = at(9, 2)
NAV.Apply(st, { { kind = "step", x1 = sx1, y1 = sy1, x2 = sx2, y2 = sy2 } })
path, yards = NAV.FindPath(st, ax, ay, at(14, 1))
ok(path and yards < 16 * cs, "a step correction: over the wall, the short way (" .. tostring(yards and math.floor(yards / cs)) .. " cells)")

-- 5. a start on blocked ground snaps to the nearest open cell; a block correction is never a start
st = grid(function(gx, gy) return gx == 3 and gy == 3 end)
local px, py = at(3, 3)
local sgx, sgy = NAV.Snap(st, px, py)
ok(sgx and (sgx ~= 3 or sgy ~= 3) and math.abs(sgx - 3) <= 1 and math.abs(sgy - 3) <= 1, "a start on a blocked cell snaps next to it")
NAV.Apply(st, { { kind = "block", x = px, y = py, r = cs * 2.2 } })
sgx, sgy = NAV.Snap(st, px, py)
ok(sgx and ((sgx - 3) ^ 2 + (sgy - 3) ^ 2) > 4, "nor inside a block correction")

-- 6. the turns of a route: its two ends and where it bends
st = grid(function(gx, gy) return gx == 8 and gy < 14 end)
path = NAV.FindPath(st, ax, ay, at(14, 1))
local turns = NAV.Turns(path)
ok(#turns >= 3 and #turns < #path, "turns: fewer points than cells, at least one bend")

if #fails > 0 then
  for _, f in ipairs(fails) do print("FAIL  " .. f) end
  os.exit(1)
end
print("PASS  navcore: " .. checks .. " checks")
