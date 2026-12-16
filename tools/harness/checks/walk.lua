-- The arrow's walking routes (Walk.lua over NavCore.lua), on a small made-up grid: round a wall, straight when open.
local A = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function sym(n) return A:sub(n + 1, n + 1) end
local C, N = 16, 2   -- 16 x 16 cells a tile, 2 x 2 tiles
local CS = (1600 / 3) / C
local function grid(blockedAt)
  local data = { format = 4, cells = C, nx = N, ny = N, cx0 = 0, cy0 = 0, swim = 3, grid = {} }
  for tx = 0, N - 1 do
    for ty = 0, N - 1 do
      local t = { sym(2), sym(0), sym(0), sym(7), sym(63) }
      for lx = 0, C - 1 do
        for ly = 0, C - 1 do t[#t + 1] = blockedAt(tx * C + lx, ty * C + ly) and sym(0) or sym(1) end
      end
      data.grid[tx * N + ty + 1] = table.concat(t)
    end
  end
  return data
end
local function at(gx, gy) return (gx + 0.5) * CS, (gy + 0.5) * CS end

return {
  {
    name = "walk-route-round-a-wall",
    about = "the arrow's walking route: with a wall between you and the pin it leads to the gap, with open ground it stays straight, and it is off when the setting is",
    race = "Orc", class = "WARRIOR", level = 20,
    run = function(T)
      local RG = T.RG
      local WalkLead = RG.WalkLead
      RG.WalkLead = nil   -- (only the check asks: the arrow has its own pin)
      -- a wall across the middle, open only at the far end
      RG.WALK_DATA[9] = grid(function(gx, gy) return gx == 16 and gy < 28 end)
      local px, py = at(2, 2)
      local tx, ty = at(29, 2)
      local dx = WalkLead(9, px, py, tx, ty, 1411)
      T.eq(dx, nil, "no route yet: the arrow stays as it was")
      T.ok(RG.WalkState(), "a search is under way")
      T.step(2)
      local busy, path = RG.WalkState()
       T.eq(busy, false, "the search is over"); T.ok(path, "the search found a way")
      if not path then return end
      local lead, dy = WalkLead(9, px, py, tx, ty, 1411)
      T.ok(lead and dy and dy > 0, "the arrow heads towards the gap, not into the wall")
      -- walking the route: it ends at the pin, through the gap
      local through
      for _, p in ipairs(path) do if p.gx == 16 then through = p.gy end end
      T.ok(through and through >= 28, "the route goes through the gap")
      local ox, oy = at(2, 30)
      local qx, qy = at(29, 30)
      T.eq(WalkLead(9, ox, oy, qx, qy, 1411), nil, "open ground: the straight arrow")
      T.eq(WalkLead(9, px, py, tx, ty, 1456), nil, "a city built in layers: not used")
      RG.db.walkRoutes = false
      T.eq(WalkLead(9, px, py, tx, ty, 1411), nil, "switched off: not used")
    end,
  },
}
