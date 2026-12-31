-- Settings > Guide > Walking directions: Shortest Path Forever or PathLab (PathLab.lua), whichever you pick; the other
-- one is given nothing. PathLab is a stand-in here, built from reading its Way.lua and Follow.lua (3.5.1): SetGoal takes
-- a place and leaves the game's pin alone, GetRoute gives the way as legs of world yards, and arriving (4 yards) takes
-- the pin off the map.
local HYJAL = 2482
local KALATH = { HYJAL, 28.7, 43.0, "Kala'th" }
local FAR = { HYJAL, 45.0, 60.0, "far off" }

local function pathLab(T)
  local G, RG = T.G, T.RG
  local L = { given = {}, cleared = 0, n = 0 }
  local function tell(event, id) if L.listener then L.listener(event, id) end end
  L.tell = tell
  L.api = {
    version = 3,
    SetGoal = function(map, x, y, title, o)
      if L.refuse then return false end
      local c, wx, wy = RG.ToWorld(map, x * 100, y * 100)
      L.n = L.n + 1
      L.goal = { id = L.n, owner = o and o.owner, title = title, map = c, x = wx, y = wy, steps = L.steps }
      L.given[#L.given + 1] = { map, x * 100, y * 100, title }
      tell("route", L.n)
      return true, L.n
    end,
    ClearGoal = function(id)
      if not (L.goal and L.goal.id == id) then return false end
      L.goal = nil; L.cleared = L.cleared + 1
      tell("cleared", id)
      return true
    end,
    GetGoal = function() return L.goal end,
    -- (first 100 yards north of you, then on to the place: not the straight way)
    GetRoute = function()
      if not L.goal then return nil end
      local m = G.C_Map.GetBestMapForUnit("player")
      local p = G.C_Map.GetPlayerMapPosition(m, "player")
      local c, x, y = RG.ToWorld(m, p.x * 100, p.y * 100)
      L.from = L.from or { x = x, y = y }
      local pts = { { x = L.from.x, y = L.from.y }, { x = L.from.x + 100, y = L.from.y } }
      if L.dock then pts[#pts + 1] = L.dock else pts[#pts + 1] = { x = L.goal.x, y = L.goal.y } end
      return { { map = c, endMap = c, kind = "walk", points = pts } }
    end,
    Subscribe = function(fn) L.listener = fn; return function() L.listener = nil end end,
  }
  rawset(G, "PathlabAPI", L.api)
  return L
end
local function shortestPath(T)
  local S = { sent = 0 }
  S.API = {
    Navigate = function(owner, map, x, y) S.sent = S.sent + 1; S.route = { owner = owner, map, x * 100, y * 100 }; return true end,
    CurrentStop = function(owner) if S.route and S.route.owner == owner then return 1 end end,
    Cancel = function(owner) if S.route and S.route.owner == owner then S.route = nil; return true end return false end,
    Journey = function() local r = S.route; if r then return { owner = r.owner, goal = { map = r[1], x = r[2] / 100, y = r[3] / 100 } } end end,
  }
  rawset(T.G, "ShortestPathForever", S)
  return S
end
local function done(T) rawset(T.G, "PathlabAPI", nil); rawset(T.G, "ShortestPathForever", nil) end
local function yardsPerPct(T, p)
  local _, x0, y0 = T.RG.ToWorld(p[1], p[2], p[3])
  local _, x1, y1 = T.RG.ToWorld(p[1], p[2] + 1, p[3])
  return math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
end

return {
  {
    name = "pathlab-leads-our-arrow",
    about = "PathLab the only one installed: our place goes to it, our arrow stays on and points along its route, the pin stays on the place; near it, its route is ended before it takes the pin off",
    race = "Orc", class = "MAGE", level = 58,
    run = function(T)
      local RG = T.RG
      local L = pathLab(T)
      RG.db.autoArrow = false   -- (the guide would move the arrow on to its own next step)
      T.go(KALATH); T.step(2)
      T.eq(RG.PathAddon(), "pathlab", "PathLab gives the directions")
      RG.ArrowTo(FAR); T.step(3)
      local A = T.G.WaypathArrow
      T.ok(L.goal and T.near(L.given[#L.given], FAR, 0.05), "the place was handed to PathLab")
      T.eq(L.goal and L.goal.owner, "Waypath+", "under our name")
      T.ok(T.near(T.arrow(), FAR, 0.05), "the pin is on the place itself")
      T.ok(A and A:IsShown(), "our arrow is on")
      T.ok(A.wang and math.abs(A.wang) < 0.01, "and points north, along PathLab's route (" .. tostring(A.wang) .. ")")
      local n = #L.given
      T.step(15)
      T.eq(#L.given, n, "it's asked once, not over and over")
      -- PathLab's flight: said under the arrow
      L.goal.steps = { { kind = "walk" }, { kind = "flight", from = "Here", to = "There" } }
      L.tell("route", L.goal.id); T.step(2)
      T.ok((A.hint:GetText() or ""):find("Fly from Here to There", 1, true), "its flight is named (" .. tostring(A.hint:GetText()) .. ")")
      L.goal.steps = nil; L.tell("route", L.goal.id)
      -- up to the place
      local per = yardsPerPct(T, FAR)
      local _, nx, ny = RG.ToWorld(HYJAL, FAR[2] - 8 / per, FAR[3])
      L.from = { x = nx, y = ny }; L.tell("route", L.goal.id); T.step(1)
      T.go({ HYJAL, FAR[2] - 8 / per, FAR[3] }); T.step(0.5)
      -- (the stand-in's way there is 100 yards north and back: PathLab says you're on another floor)
      T.ok(L.goal ~= nil, "8 yards off but a long walk left (a floor up or down): not there yet")
      L.api.GetRoute = function() local _, x, y = RG.ToWorld(HYJAL, FAR[2] - 8 / per, FAR[3]); return { { map = L.goal.map, kind = "walk", points = { { x = x, y = y }, { x = L.goal.x, y = L.goal.y } } } } end
      L.tell("route", L.goal.id); T.step(1)
      T.ok(L.goal == nil, "there: its route is ended by us")
      n = #L.given
      T.step(5)
      T.eq(#L.given, n, "and it isn't asked again while you stand there")
      done(T)
    end,
  },
  {
    name = "pathlab-your-own-choices",
    about = "a route you end in PathLab stays ended until the next place; one it refuses leaves our own arrow; the Arrow switch off ends its route",
    race = "Orc", class = "MAGE", level = 58,
    run = function(T)
      local RG = T.RG
      local L = pathLab(T)
      RG.db.autoArrow = false   -- (the guide would move the arrow on to its own next step)
      T.go(KALATH); T.step(2)
      RG.ArrowTo(FAR); T.step(3)
      T.ok(L.goal ~= nil, "it has our place")
      local n = #L.given
      L.api.ClearGoal(L.goal.id); T.step(15)
      T.eq(#L.given, n, "ended there: not handed over again")
      local other = { HYJAL, 47.0, 58.0, "another place" }
      RG.ArrowTo(other); T.step(3)
      T.ok(L.goal and T.near(L.given[#L.given], other, 0.05), "the next place is")
      RG.ToggleArrow(); T.step(1)
      T.ok(L.goal == nil, "the Arrow switch off ends its route")
      RG.ToggleArrow(); L.refuse = true
      RG.PinWaypoint(FAR, true); T.step(3)
      local A = T.G.WaypathArrow
      T.ok(L.goal == nil and A:IsShown() and A.wang, "a place it has no map for: our own arrow leads")
      done(T)
    end,
  },
  {
    name = "path-addon-pick",
    about = "both installed: Shortest Path Forever until you pick; picking hands the place over and ends the other's route; Waypath+ picked, neither has it; a journey Shortest Path Forever starts to our pin by itself is ended while it isn't the one picked",
    race = "Orc", class = "MAGE", level = 58,
    run = function(T)
      local RG = T.RG
      local L, S = pathLab(T), shortestPath(T)
      RG.db.autoArrow = false   -- (the guide would move the arrow on to its own next step)
      T.go(KALATH); T.step(2)
      T.eq(RG.PathAddon(), "spf", "nothing picked: Shortest Path Forever, as before")
      RG.ArrowTo(FAR); T.step(3)
      T.ok(S.route and not L.goal, "it has the place, PathLab doesn't")
      RG.SetPathAddon("pathlab"); T.step(3)
      T.ok(L.goal and not S.route, "PathLab picked: it has the place, Shortest Path Forever's guide has ended")
      T.ok(T.G.WaypathArrow:IsShown(), "and our arrow is on")
      T.eq(#RG.SPFPortals(), 0, "no portals offered to Shortest Path Forever")
      S.route = { FAR[1], FAR[2], FAR[3] }   -- its own "map pin routes", nobody's journey
      T.G.C_Map.SetUserWaypoint(T.G.UiMapPoint.CreateFromCoordinates(HYJAL, 0.30, 0.45)); T.W.fire("USER_WAYPOINT_UPDATED"); T.step(3)
      T.ok(S.route == nil, "a journey of its own to our place is ended")
      T.ok(T.near(T.arrow(), FAR, 0.05), "and the pin is back on the place")
      RG.SetPathAddon("own"); T.step(3)
      T.ok(not L.goal and not S.route, "Waypath+ picked: neither has it")
      T.eq(RG.PathAddon(), nil, "nor is either asked")
      RG.SetPathAddon("spf"); T.step(3)
      T.ok(S.route and not L.goal, "Shortest Path Forever picked: it has it again")
      -- the one you picked is gone: the other
      RG.SetPathAddon("pathlab"); rawset(T.G, "PathlabAPI", nil)
      T.eq(RG.PathAddon(), "spf", "PathLab uninstalled: Shortest Path Forever")
      done(T)
      T.eq(RG.PathAddon(), nil, "neither installed: Waypath+")
    end,
  },
  {
    name = "path-addon-setting",
    about = "Settings > Guide > Walking directions always has Waypath+, Shortest Path and PathLab; one that isn't running is greyed out, says why and can't be clicked; a click on one that is picks it",
    race = "Orc", class = "MAGE", level = 58,
    run = function(T)
      local RG = T.RG
      local function btn(name)
        for _, f in ipairs(T.W.frames()) do
          local t = rawget(f, "t")
          if type(t) == "table" and t.GetText and f:IsVisible() and (t:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") == name then return f end
        end
      end
      local function alpha(f) return (select(4, f.t:GetTextColor())) or 1 end
      local function text() return (table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), "\n"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
      local function open() RG.db.settingsCat = "guide"; RG.ShowTab("settings"); RG.RefreshUINow(); T.step(1) end
      open()
      T.ok(text():find("Walking directions", 1, true), "neither installed: the row is there")
      for _, n in ipairs({ "Shortest Path", "PathLab" }) do
        local b = btn(n)
        T.ok(b and alpha(b) < 0.5 and (b.tipText or ""):find("not installed", 1, true), n .. " is greyed out and says why")
        T.ok(b and b:GetScript("OnClick") == nil, "and can't be clicked")
      end
      pathLab(T); shortestPath(T); open()
      T.ok(text():find("Walking directions", 1, true), "both installed: the row is there")
      T.ok(text():find("Shortest Path", 1, true), "with Shortest Path")
      local pick = btn("PathLab")
      T.ok(pick and alpha(pick) == 1 and pick.tipText == nil, "PathLab isn't greyed out any more")
      T.ok(pick, "and PathLab to click")
      if pick then pick:GetScript("OnClick")(pick, "LeftButton"); T.step(1); T.eq(RG.PathAddon(), "pathlab", "clicked: PathLab it is") end
      done(T)
    end,
  },
}
