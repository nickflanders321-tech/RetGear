-- A step you clicked yourself (Guide.lua: RG.PickManually) is the thing you clicked, not the place: once it's done the
-- plan leads again. And the arrow keeps following the guide beside Shortest Path Forever, which moves the game's map
-- pin along its own route while it guides a pin Waypath+ handed it (seen in play, Mount Hyjal, 2026-12-02: the arrow
-- stayed on the stags of Prey and Predator through its hand-in and the next step, and a click on "Pick up Bone Sweet
-- Bone" then had the card say "Hand in Bone Sweet Bone" the moment it was picked up).
local HYJAL = 2482
local PREY, BONE = 93617, 96957          -- Prey and Predator (Kala'th), Bone Sweet Bone (Marrosis)
local KALATH, MARROSIS = { HYJAL, 28.7, 43.0, "Kala'th" }, { HYJAL, 27.1, 50.0, "Marrosis" }
-- a spot away from every quest giver (a pickup or hand-in beside you comes before your click: Guide.lua GRAB_YD;
-- Marrosis, 60 yards from where the check first stood, took the arrow off the stags you clicked)
local AWAY = { HYJAL, 32.0, 38.0 }

local function zone(T)
  local RG = T.RG
  RG.db.routeGuide = true
  -- (what the two quests wait on is done, as for a player who came up the road from Winterspring)
  for _, id in ipairs({ PREY, BONE }) do
    for _, key in ipairs({ "pg", "ps" }) do for _, p in ipairs(RG.QDATA[id][key] or {}) do T.Wd.state.done[p] = true end end
  end
  RG.SetZonePick("Mount Hyjal"); T.step(2)
end
-- every objective of a quest counted to the end, the way the game reports a kill (in a fight, when `fight` is set)
local function finish(T, id, fight)
  if fight then T.W.combat = true; T.W.fire("PLAYER_REGEN_DISABLED") end
  for _, e in ipairs(T.Wd.state.log) do
    if e.id == id then
      for _, o in ipairs(e.objs) do
        while o.have < o.need do
          o.have = o.have + 1
          T.W.fire("UI_INFO_MESSAGE", 0, string.format("%s: %d/%d", o.label, o.have, o.need))
          T.W.fire("QUEST_LOG_UPDATE"); T.W.fire("UNIT_QUEST_LOG_CHANGED", "player")
          T.step(0.5)
        end
      end
    end
  end
  if fight then T.step(1); T.W.combat = false; T.W.fire("PLAYER_REGEN_ENABLED") end
end
local function at(p) return p and string.format("%.1f, %.1f", p[2] or p.x * 100, p[3] or p.y * 100) or "nowhere" end
-- the guide's step went to Shortest Path Forever, or (a place within 100 yards of you: Speed.lua SPF_NEAR) to our own
-- arrow, with no journey of ours left in SPF
local function guided(T, spf, wp)
  if spf.route then return T.near(spf.route, wp, 0.5) end
  return T.near(T.arrow(), wp, 0.5)
end

-- Shortest Path Forever, as much of it as Waypath+ meets: its API takes a pin (not in a fight), guides it under the
-- owner's name, and puts the game's own pin where its arrow leads next (a bend of its route, not the place asked for:
-- its "marker follows the arrow" mode). When it gets there, or is cancelled, the game's pin goes.
local function shortestPath(T)
  local G = T.G
  local S = { sent = {} }
  S.API = {
    Navigate = function(owner, map, x, y, title)
      if G.InCombatLockdown() then return false end
      S.route = { owner = owner, map, x * 100, y * 100, title }
      S.sent[#S.sent + 1] = S.route
      G.C_Map.SetUserWaypoint(G.UiMapPoint.CreateFromCoordinates(map, math.max(0, x - 0.02), math.max(0, y - 0.015)))
      return true
    end,
    CurrentStop = function(owner) if S.route and S.route.owner == owner then return 1 end return nil, "none" end,
    Cancel = function(owner)
      if not (S.route and S.route.owner == owner) then return false end
      S.route = nil; G.C_Map.ClearUserWaypoint()
      return true
    end,
  }
  rawset(G, "ShortestPathForever", S)
  return S
end

return {
  {
    name = "pick-over-when-done",
    about = "an objective you clicked is the current step until it's done; then the plan leads again and the arrow goes to the hand-in",
    race = "Orc", class = "MAGE", level = 58,
    run = function(T)
      local RG = T.RG
      zone(T)
      T.ok(T.accept(PREY), "Prey and Predator accepted")
      local sp = T.Wd.objectiveSpot(PREY)
      T.ok(sp ~= nil, "it has a place for its stags")
      if not sp then return end
      -- you click its objective in the tracker, then meet the stags on the way, near Kala'th
      RG.Follow({ sp[1], sp[2], sp[3], "Predatory Hyjal Stag" }, { id = PREY, act = "doing" }); T.step(4)
      local obj = RG.Objective(true)
      T.ok(obj and obj.id == PREY and obj.act == "doing" and obj.manual, "the stags are the current step, as you picked (" .. tostring(obj and obj.text) .. ")")
      T.ok(T.near(T.arrow(), sp, 0.5), "and the arrow points at them")
      finish(T, PREY, true)
      T.step(4)
      local now = RG.Objective()
      T.ok(now and now.id == PREY and now.act == "turnin", "the stags done, the current step is the hand-in (" .. tostring(now and now.text) .. ")")
      T.ok(now and T.near(T.arrow(), now.wp, 0.5), "and the arrow has gone to Kala'th (it's at " .. at(T.arrow()) .. ")")
      T.go(KALATH); T.Wd.handIn(PREY); T.step(4)
      local nxt = RG.Objective()
      T.ok(nxt and nxt.wp and nxt.id ~= PREY, "handed in: the plan's next stop (" .. tostring(nxt and nxt.text) .. ")")
      T.ok(nxt and nxt.wp and (T.near(T.arrow(), nxt.wp, 0.5) or T.arrow() == nil), "and the arrow is on it, not back at the stags (it's at " .. at(T.arrow()) .. ")")
    end,
  },
  {
    name = "pick-is-not-the-place",
    about = "a quest you clicked to pick up: once it's in your log the pick is over, and the card doesn't say hand it in at the same NPC",
    race = "Orc", class = "MAGE", level = 58,
    run = function(T)
      local RG = T.RG
      zone(T)
      T.go({ HYJAL, 28.0, 48.0 }); T.step(3)
      -- the arrow is somewhere else (a click on Kala'th's step); then a click on the step "Pick up Bone Sweet Bone"
      -- sends it to Marrosis (a click on the step the arrow is already on would turn the arrow off)
      RG.ArrowTo(KALATH); T.step(2)
      RG.ArrowTo(MARROSIS); T.step(3)
      local obj = RG.Objective(true)
      T.ok(obj and obj.act == "pickup" and T.near(obj.wp, MARROSIS, 0.5), "the pick-up at Marrosis is the current step (" .. tostring(obj and obj.text) .. ")")
      T.ok(T.near(T.arrow(), MARROSIS, 0.5), "and the arrow points at Marrosis")
      T.go(MARROSIS)
      T.ok(T.Wd.accept(BONE), "Bone Sweet Bone picked up")
      -- (whatever else Marrosis hands out is taken too, as you would: the pick was the place's quests to pick up)
      for _ = 1, 4 do
        local o = RG.Objective(true)
        local it = o and o.stop and o.stop.items[1]
        if not (it and it.act == "pickup" and T.near(o.wp, MARROSIS, 0.5)) then break end
        T.Wd.accept(it.id); T.step(1)
      end
      T.step(3)
      local now = RG.Objective(true)
      local it = now and now.stop and now.stop.items[1]
      T.ok(now ~= nil, "there is a current step")
      T.ok(not (it and it.act == "turnin" and it.id == BONE), "which isn't handing in Bone Sweet Bone with no bones collected (" .. tostring(now and now.text) .. ")")
      local e = it and T.Wd.entry(it.id)
      local ready = true
      if it and it.act == "turnin" and e then for _, o in ipairs(e.objs) do if o.have < o.need then ready = false end end end
      T.ok(ready, "nor any hand-in whose objectives aren't done (" .. tostring(now and now.text) .. ")")
      T.ok(now and not now.manual, "the pick is over: the plan leads again")
      T.ok(now and now.wp and T.near(T.arrow(), now.wp, 0.5), "and the arrow has moved on with it (it's at " .. at(T.arrow()) .. ")")
    end,
  },
  {
    name = "arrow-follows-after-reload",
    about = "the pin Waypath+ placed is still its own after a /reload (the game keeps the pin): the arrow goes back to following the guide",
    race = "Orc", class = "MAGE", level = 58,
    run = function(T)
      local RG = T.RG
      zone(T)
      T.ok(T.accept(PREY), "Prey and Predator accepted")
      T.go(AWAY); T.step(3)
      -- the arrow is on the stags, by your own click, when you /reload
      local sp = T.Wd.objectiveSpot(PREY)
      RG.Follow({ sp[1], sp[2], sp[3], "Predatory Hyjal Stag" }, { id = PREY, act = "doing" }); T.step(3)
      T.ok(T.near(T.arrow(), sp, 0.5), "the arrow points at the stags")
    end,
    reload = function(T)
      local RG = T.RG
      RG.db.routeGuide = true
      RG.SetZonePick("Mount Hyjal"); T.step(10)
      -- (the click doesn't outlive the /reload: the plan leads, and the arrow with it, without walking to the old pin first)
      local obj = RG.Objective(true); T.step(4)
      T.ok(obj and obj.wp and not obj.manual, "after the /reload the plan leads (" .. tostring(obj and obj.text) .. ")")
      T.ok(obj and obj.wp and T.near(T.arrow(), obj.wp, 0.5), "and the arrow is on its current step, not left on the old pin (it's at " .. at(T.arrow()) .. ")")
    end,
  },
  {
    name = "arrow-beside-shortest-path",
    about = "beside Shortest Path Forever, which moves the game's pin along its route: the arrow still goes on to the hand-in and the next step by itself",
    race = "Orc", class = "MAGE", level = 58,
    run = function(T)
      local RG = T.RG
      local spf = shortestPath(T)
      zone(T)
      -- (no stags beside Kala'th: the data has a herd within 100 yards of him, which our own arrow guides since
      -- 2026-12-05, not Shortest Path Forever (Speed.lua SPF_NEAR); this check is about the ones further out)
      for _, o in ipairs(RG.QDATA[PREY].o or {}) do
        local keep = {}
        for _, p in ipairs(o[4] or {}) do if math.abs(p[2] - KALATH[2]) + math.abs(p[3] - KALATH[3]) > 3 then keep[#keep + 1] = p end end
        o[4] = keep
      end
      RG.Touch()
      T.ok(T.accept(PREY), "Prey and Predator accepted")
      T.step(4)
      RG.SyncObjective(RG.Objective(true)); T.step(1)
      local obj = RG.Objective()
      T.ok(obj and obj.wp and spf.route and T.near(spf.route, obj.wp, 0.5), "the current step was handed to Shortest Path Forever (" .. tostring(obj and obj.text) .. ")")
      T.ok(not T.near(T.arrow(), obj and obj.wp, 0.5), "which put the game's pin at a bend of its own route (" .. at(T.arrow()) .. ")")
      T.ok(obj and obj.wp and RG.ArrowTarget(obj.wp), "the tracker still marks that step as the arrow's")
      -- on through the quest: every new step is handed over, whatever the game's pin says
      local n = #spf.sent
      if not (obj and obj.id == PREY) then
        local sp = T.Wd.objectiveSpot(PREY)
        RG.Follow({ sp[1], sp[2], sp[3], "Predatory Hyjal Stag" }, { id = PREY, act = "doing" }); T.step(4)
      end
      finish(T, PREY, true)
      T.step(4)
      local now = RG.Objective()
      T.ok(now and now.id == PREY and now.act == "turnin", "the stags done, the current step is the hand-in (" .. tostring(now and now.text) .. ")")
      T.ok(now and guided(T, spf, now.wp), "and Shortest Path Forever (or, this close, our arrow) is sent to Kala'th (it leads to " .. at(spf.route or T.arrow()) .. ")")
      T.go(KALATH); T.Wd.handIn(PREY); T.step(4)
      local nxt = RG.Objective()
      T.ok(nxt and nxt.wp and nxt.id ~= PREY, "handed in: the plan's next stop (" .. tostring(nxt and nxt.text) .. ")")
      T.ok(nxt and nxt.wp and guided(T, spf, nxt.wp), "and Shortest Path Forever (or, this close, our arrow) is sent there (it leads to " .. at(spf.route or T.arrow()) .. ")")
      -- a place you choose in Shortest Path Forever itself is yours: the guide moves on without taking it away
      spf.route = { owner = "Shortest Path Forever", HYJAL, 60, 60, "your own" }
      T.G.C_Map.SetUserWaypoint(T.G.UiMapPoint.CreateFromCoordinates(HYJAL, 0.6, 0.6))
      local sent = #spf.sent
      local it = nxt and nxt.stop and nxt.stop.items[1]
      if it and it.act == "pickup" then T.go(nxt.wp); T.Wd.accept(it.id) end
      T.step(6)
      local after = RG.Objective()
      T.ok(after and nxt and after.key ~= nxt.key, "the guide's step has moved on meanwhile (" .. tostring(after and after.text) .. ")")
      T.eq(#spf.sent, sent, "but your own journey in Shortest Path Forever isn't replaced")
    end,
  },
  {
    name = "near-skips-shortest-path",
    about = "a place within 100 yards on your map isn't handed to Shortest Path Forever (seen in play, Undercity, 2026-12-05: " ..
      "standing beside Lizbeth Cromwell, SPF sent you round the rings: it can't tell the canal from the walkway above)",
    race = "Orc", class = "MAGE", level = 58,
    run = function(T)
      local RG = T.RG
      local spf = shortestPath(T)
      -- (no zone guide: it would put its own step back on the arrow, as with the Professions tracker in play)
      T.go(KALATH); T.step(2)
      -- far: SPF guides it
      local far = { HYJAL, 45.0, 60.0, "far off" }
      RG.ArrowTo(far); T.step(2)
      T.ok(spf.route and T.near(spf.route, far, 0.5), "a place far off goes to Shortest Path Forever (it leads to " .. at(spf.route) .. ")")
      -- near (about 60 yards from where you stand, past arriving): our own arrow, and SPF's journey there ended
      local _, x0 = RG.ToWorld(HYJAL, KALATH[2], KALATH[3])
      local _, x1 = RG.ToWorld(HYJAL, KALATH[2] + 1, KALATH[3])
      local perPct = math.abs(x1 - x0) + math.abs(select(3, RG.ToWorld(HYJAL, KALATH[2] + 1, KALATH[3])) - select(3, RG.ToWorld(HYJAL, KALATH[2], KALATH[3])))
      local near = { HYJAL, KALATH[2] + 60 / perPct, KALATH[3], "beside you" }
      RG.ArrowTo(near); T.step(2)
      T.ok(spf.route == nil, "a place beside you isn't handed to Shortest Path Forever, and its old journey is ended")
      T.ok(T.near(T.arrow(), near, 0.05), "the game's pin is on the place itself (it's at " .. at(T.arrow()) .. ")")
      T.ok(RG.ArrowTarget(near), "and the tracker marks it as the arrow's")
    end,
  },
  {
    name = "city-skips-shortest-path",
    about = "in the Undercity (a city built in layers with Waypath+'s own floors, CityWalk.lua) a place across the city "
      .. "isn't handed to Shortest Path Forever either: our arrow leads the whole way",
    race = "Undead", class = "MAGE", level = 20,
    run = function(T)
      local RG = T.RG
      local spf = shortestPath(T)
      T.go({ 1458, 73.1, 32.9 }); T.step(2)
      local across = { 1458, 47.0, 70.0, "the Apothecarium" }
      RG.ArrowTo(across); T.step(2)
      T.ok(spf.route == nil, "not handed to Shortest Path Forever (it leads to " .. at(spf.route) .. ")")
      T.ok(T.near(T.arrow(), across, 0.05), "the game's pin is on the place itself (it's at " .. at(T.arrow()) .. ")")
      RG.db.walkRoutes = false
      local far = { 1458, 46.0, 69.0, "the Apothecarium, again" }
      RG.ArrowTo(far); T.step(2)
      T.ok(spf.route and T.near(spf.route, far, 0.5), "with the walking routes off, Shortest Path Forever guides it as before")
      RG.db.walkRoutes = nil
    end,
  },
  {
    name = "shortest-path-hands-back-near",
    about = "Shortest Path Forever leads to a place far off, its arrow alone on screen; near the place it hands it back and "
      .. "our arrow measures to the place itself (seen in play, Undercity, 2026-12-20: our arrow beside its arrow said "
      .. "62 yd, to the bend its route had moved the pin to, while you stood at the quest giver)",
    race = "Orc", class = "MAGE", level = 58,
    run = function(T)
      local RG = T.RG
      local spf = shortestPath(T)
      T.go(KALATH); T.step(2)
      local far = { HYJAL, 45.0, 60.0, "far off" }
      RG.ArrowTo(far); T.step(2)
      T.ok(spf.route and T.near(spf.route, far, 0.5), "a place far off goes to Shortest Path Forever")
      T.ok(not T.near(T.arrow(), far, 0.5), "which moved the game's pin to a bend of its route (" .. at(T.arrow()) .. ")")
      local A = T.G.WaypathArrow
      T.ok(not (A and A:IsShown()), "its arrow leads: ours is off")
      -- (shown by something else meanwhile, ours puts itself away again: it would point at the bend)
      if A then A:Show(); T.step(0.5); T.ok(not A:IsShown(), "our arrow, shown while it leads, goes away by itself") end
      -- walk up to the place: about 60 yards off
      local _, x0, y0 = RG.ToWorld(HYJAL, far[2], far[3])
      local _, x1, y1 = RG.ToWorld(HYJAL, far[2] + 1, far[3])
      local perPct = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
      T.go({ HYJAL, far[2] - 60 / perPct, far[3] }); T.step(2)
      T.ok(spf.route == nil, "near the place, Shortest Path Forever's guide there has ended")
      T.ok(T.near(T.arrow(), far, 0.05), "the game's pin is on the place itself (it's at " .. at(T.arrow()) .. ")")
      A = T.G.WaypathArrow
      T.ok(A and A:IsShown(), "and our arrow is on")
      local yd = A and tonumber((A.dist:GetText() or ""):match("(%d+) yd"))
      T.ok(yd and yd > 45 and yd < 75, "measuring to the place itself (" .. tostring(A and A.dist:GetText()) .. ")")
      T.eq(A and A.label:GetText(), "far off", "named for it, not for the map")
    end,
  },
  {
    name = "shortest-path-map-pin-routes",
    about = "Shortest Path Forever's own \"map pin routes\" (on by default) takes any new pin for a journey of nobody's and "
      .. "moves the pin to its next bend: a place kept for our arrow is taken back, and it doesn't say Arrived over and over "
      .. "at the bend beside you (seen in play, Undercity, 2026-12-30: Master Apothecary Faranell, 87 yd)",
    race = "Undead", class = "ROGUE", level = 15,
    run = function(T)
      local RG, CM, P = T.RG, T.W.apis.C_Map, T.G.UiMapPoint
      local spf = shortestPath(T)
      local HERE = { 1458, 55.0, 60.0 }
      T.go(HERE); T.step(2)
      -- as the real one: a pin that isn't its own writing, somewhere it isn't going yet, starts a journey with no owner; its
      -- guide then moves the pin to the next bend, and ending it puts back the pin it found
      local realSet, realClear = CM.SetUserWaypoint, CM.ClearUserWaypoint
      local own, adopt, taken, clears = false, true, 0, 0
      local function bend() own = true; realSet(P.CreateFromCoordinates(HERE[1], HERE[2] / 100 + 0.002, HERE[3] / 100)); own = false end
      CM.SetUserWaypoint = function(p)
        realSet(p)
        local x, y = p.position.x * 100, p.position.y * 100
        local r = spf.route
        if adopt and not own and not (r and r[1] == p.uiMapID and math.abs(r[2] - x) < 0.01 and math.abs(r[3] - y) < 0.01) then
          taken = taken + 1
          spf.route = { p.uiMapID, x, y, found = p }
        end
        T.W.fire("USER_WAYPOINT_UPDATED")
      end
      CM.ClearUserWaypoint = function() clears = clears + 1; realClear(); T.W.fire("USER_WAYPOINT_UPDATED") end
      spf.API.Navigate = function(owner, map, x, y, title)
        local r = spf.route
        if r and r[1] == map and math.abs(r[2] - x * 100) < 0.01 and math.abs(r[3] - y * 100) < 0.01 then r.owner = owner; return true end
        spf.route = { owner = owner, map, x * 100, y * 100, title, found = CM.GetUserWaypoint() }
        return true
      end
      spf.API.Cancel = function(owner)
        local r = spf.route
        if not (r and r.owner == owner) then return false end
        spf.route = nil
        if r.found then own = true; realSet(r.found); own = false end
        return true
      end
      spf.API.Journey = function()
        local r = spf.route
        if not r then return nil, "none" end
        return { owner = r.owner, goal = { map = r[1], x = r[2] / 100, y = r[3] / 100 } }
      end
      local arrived, onArrive = 0, RG.OnArrive
      RG.OnArrive = function(...) arrived = arrived + 1; return onArrive(...) end
      local place = { 1458, 47.0, 70.0, "Master Apothecary Faranell" }
      local function ours(when)
        local A = T.G.WaypathArrow
        T.ok(spf.route == nil, when .. ": Shortest Path Forever has no journey to our place")
        T.ok(T.near(T.arrow(), place, 0.05), when .. ": the pin is on the place itself (it's at " .. at(T.arrow()) .. ")")
        T.ok(A and A:IsShown(), when .. ": our arrow is on")
        T.eq(A and A.label:GetText(), place[4], when .. ": named for the place")
        T.eq(arrived, 0, when .. ": it never said Arrived")
      end
      RG.ArrowTo(place)
      T.ok(taken > 0, "it took our new pin for a journey of its own")
      if spf.route then bend() end
      T.step(8)
      ours("pinned")
      -- the same place pinned again (the guide does)
      RG.PinWaypoint(place, true); if spf.route then bend() end
      T.step(4)
      ours("pinned again")
      -- one already running (it resumes its journey after a /reload), the pin on its bend beside you
      spf.route = { place[1], place[2], place[3], found = CM.GetUserWaypoint() }
      bend(); T.W.fire("USER_WAYPOINT_UPDATED"); T.step(4)
      ours("one already running")
      -- a pin of your own that it guides stays its
      spf.route = { 1458, 66.0, 40.0 }
      own = true; realSet(P.CreateFromCoordinates(1458, 0.66, 0.40)); own = false
      T.step(4)
      T.ok(spf.route ~= nil, "its journey to a pin of your own isn't ended")
      CM.SetUserWaypoint, CM.ClearUserWaypoint = realSet, realClear
      RG.OnArrive = onArrive
    end,
  },
  {
    name = "arrow-off-ends-shortest-path",
    about = "the Arrow switch off ends the guide Shortest Path Forever runs for our pin (seen in play, Winterspring, 2026-12-09: " ..
      "its \"Cast Teleport: Thunder Bluff\" prompt stayed on screen with the arrow off); back on, the place is handed over again",
    race = "Orc", class = "MAGE", level = 58,
    run = function(T)
      local RG = T.RG
      local spf = shortestPath(T)
      T.go(KALATH); T.step(2)
      local far = { HYJAL, 45.0, 60.0, "far off" }
      RG.ArrowTo(far); T.step(2)
      T.ok(spf.route and T.near(spf.route, far, 0.5), "a place far off goes to Shortest Path Forever")
      RG.ToggleArrow(); T.step(1)
      T.eq(RG.Opt("arrow"), false, "the Arrow switch turned the arrow off")
      T.ok(spf.route == nil, "and Shortest Path Forever's guide there has ended")
      T.step(6)
      T.ok(spf.route == nil, "nothing hands it a place again while the arrow is off")
      RG.ToggleArrow(); T.step(2)
      T.ok(spf.route and T.near(spf.route, far, 0.5), "the switch back on: it guides that place again (it leads to " .. at(spf.route) .. ")")
      -- in a fight its guide (and the game's pin with it) is left alone until the fight ends
      T.W.combat = true; T.W.fire("PLAYER_REGEN_DISABLED")
      RG.ToggleArrow(); T.step(1)
      T.ok(spf.route ~= nil, "switched off in a fight: its guide waits for the fight to end")
      T.W.combat = false; T.W.fire("PLAYER_REGEN_ENABLED"); T.step(1)
      T.ok(spf.route == nil, "the fight over: its guide has ended")
      T.eq(RG.Opt("arrow"), false, "and the arrow is still off")
      -- the tracker's own Arrow button is the same switch
      RG.ToggleArrow(); T.step(2)
      T.ok(spf.route ~= nil, "on again")
    end,
  },
}
