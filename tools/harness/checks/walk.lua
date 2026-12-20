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
      T.eq(WalkLead(9, px, py, tx, ty, 1456), nil, "a city built in layers with no graph of its own (Thunder Bluff): not used")
      RG.db.walkRoutes = false
      T.eq(WalkLead(9, px, py, tx, ty, 1411), nil, "switched off: not used")
    end,
  },
  {
    name = "walk-route-city-floors",
    about = "the Undercity's own walking graph (CityWalk.lua): through a wall 16 yards thick it leads round (197 yards on "
      .. "foot), at the quest giver it stays straight",
    race = "Undead", class = "MAGE", level = 20,
    run = function(T)
      local RG = T.RG
      local WalkLead = RG.WalkLead
      RG.WalkLead = nil   -- (only the check asks: the arrow has its own pin)
      RG.CityWalkReset()
      T.ok(RG.CITY_WALK and RG.CITY_WALK[1458], "CityWalk.lua has the Undercity")
      -- the inner ring at 72.3, 51.5 and the canal walk beyond its wall at 72.3, 54.0, both 61 yards down
      local px, py, tx, ty = 1548.26, 179.10, 1532.34, 179.10
      T.eq(WalkLead(0, px, py, tx, ty, 1458), nil, "no route yet: the arrow stays as it was")
      local busy = RG.CityWalkState()
      T.ok(busy, "a search is under way")
      for _ = 1, 20 do if not RG.CityWalkState() then break end; T.step(1) end
      local _, route = RG.CityWalkState()
      T.ok(route and route.path, "the search found a way")
      if not (route and route.path) then return end
      local len = 0
      for i = 2, #route.path do
        len = len + math.sqrt((route.path[i][1] - route.path[i - 1][1]) ^ 2 + (route.path[i][2] - route.path[i - 1][2]) ^ 2)
      end
      T.ok(len > 120, "the way round is long (" .. math.floor(len) .. " yards): the wall is between")
      local dx, dy, hint = WalkLead(0, px, py, tx, ty, 1458)
      T.ok(dx and dy, "the arrow leads along the route")
      if dx then
        -- straight would be due south (dx < 0, dy = 0): the lead turns well away from it
        local cos = (dx * (tx - px) + dy * (ty - py)) / (math.sqrt(dx * dx + dy * dy) * math.sqrt((tx - px) ^ 2 + (ty - py) ^ 2))
        T.ok(cos < 0.7, "not straight into the wall (cos " .. string.format("%.2f", cos) .. ")")
        T.eq(hint, "Going round: follow the arrow", "the hint says so")
      end
      -- Oran Snakewrithe's spot (73.1, 32.9): standing beside him, the straight arrow
      T.eq(WalkLead(0, 1665.0, 170.0, 1667.4, 171.9, 1458), nil, "beside the quest giver: straight")
      -- an open floor: a route about as long as the line needs no leading
      RG.CityWalkReset()
      local ax, ay, bx, by = 1667.4, 171.9, 1667.4, 131.9
      WalkLead(0, ax, ay, bx, by, 1458)
      for _ = 1, 20 do if not RG.CityWalkState() then break end; T.step(1) end
      local _, r2 = RG.CityWalkState()
      T.ok(r2 and r2.path and r2.straight, "an open floor: the route is about as long as the line")
      T.eq(WalkLead(0, ax, ay, bx, by, 1458), nil, "nothing in the way: the straight arrow")
      RG.db.walkRoutes = false
      T.eq(WalkLead(0, px, py, tx, ty, 1458), nil, "switched off: not used")
      RG.db.walkRoutes = nil
      RG.CityWalkReset()
    end,
  },
}
