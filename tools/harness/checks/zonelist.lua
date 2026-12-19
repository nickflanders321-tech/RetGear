-- The Ordered Guide's planned order of zones (RG.TRY.list, Smart.lua; Routes/ZoneLists.lua has a list for each race and
-- class the bot planned). The plan the card comes from is the list's zone and nothing takes you out of it; the add-on
-- moves the list on by itself when the card has had nothing for a few seconds, waits when the next zone is for a
-- later level, and gives the list up for a character who has outgrown it. Zone Quests never asks the list.
local function settle(T, RG, n)
  -- (the card is looked at as the tracker does, a second at a time)
  for _ = 1, n or 8 do RG.MarkObjectiveDirty(); RG.Objective(); T.step(1) end
end
-- a short list of the character's own, in place of the add-on's
local function give(RG, zones, levels)
  RG.ListZone()   -- (the add-on's own list is looked for first)
  local L = { level = {} }
  for i, z in ipairs(zones) do L[i] = z; L.level[i] = levels[i] end
  -- (the capitals at its end, as every real list comes to them: a class quest waits for the list to come to its trainer,
  -- and is a trip of its own, something for the card, only when the list doesn't)
  for _, z in ipairs({ "Orgrimmar", "Thunder Bluff", "Undercity" }) do L[#L + 1] = z; L.level[#L] = 60 end
  RG.ZONE_LIST = L
  RG.db.listAt, RG.db.listOff, RG.db.listHold = nil, nil, nil
  RG.TryChanged()
end

return {
  {
    name = "list-is-the-guide",
    about = "a character with a planned order of zones: the Ordered Guide is on its first zone, the tracker says so, and the card's stop is in that zone; Zone Quests doesn't ask the list",
    race = "Orc", class = "MAGE", level = 1,
    run = function(T)
      local RG = T.RG
      T.step(35)   -- (past the half minute after login in which the list stands still)
      T.eq(RG.TRY.list, true, "the rule is on")
      local zone, at, n = RG.ListState()
      T.eq(zone, "Durotar", "an Orc's list begins in Durotar")
      T.eq(at, 1, "at its first place")
      T.ok((n or 0) > 50, "of many (" .. tostring(n) .. ")")
      T.eq(RG.ZONE_LISTS, nil, "the other characters' lists aren't kept")
      local obj = RG.Objective(true)
      T.ok(obj and obj.stop, "the card has a stop")
      T.eq(obj and obj.wp and RG.MapZone(obj.wp[1]), "Durotar", "in the list's zone")
      T.ok(T.trackerFind("Durotar.*zone 1 of " .. tostring(n)), "the tracker names the zone and its place in the order")
      T.ok(T.trackerFind("planned order"), "and says the order is planned")
      RG.SetRouteMode("zone", true); T.step(2)
      T.ok(not T.trackerFind("planned order"), "Zone Quests has nothing of it")
      RG.SetRouteMode("guide", true); T.step(2)
      T.slash("/wp try list off"); T.step(2)
      T.eq(RG.ListState(), nil, "/wp try list off: the zone ranking's guide")
      T.ok(T.trackerFind("smart order"), "and the tracker says smart order")
    end,
  },
  {
    name = "list-in-a-capital",
    about = "the list on a capital, which the route has no entry for: the tracker's steps and the way there are Orgrimmar's, not those of the route entry the guide was on",
    race = "Orc", class = "MAGE", level = 12,
    run = function(T)
      local RG = T.RG
      T.step(35)
      RG.ListState()
      local at
      for i = 1, 8 do if RG.ZONE_LIST[i] == "Orgrimmar" then at = i break end end
      if not T.ok(at, "an Orc's list comes to Orgrimmar early") then return end
      RG.db.listAt = at; RG.TryChanged(); T.step(3)
      T.eq((RG.ListState()), "Orgrimmar", "the list is on Orgrimmar")
      local obj = RG.Objective(true)
      T.eq(obj and obj.wp and RG.MapZone(obj.wp[1]), "Orgrimmar", "the card's stop is there")
      T.ok(T.trackerFind("Steps · Orgrimmar"), "the steps are listed as Orgrimmar's")
      T.ok(not T.trackerFind("Steps · The Barrens") and not T.trackerFind("Steps · Durotar"), "not as the route entry's")
      T.ok(not T.trackerFind("Getting there:.*into The Barrens"), "and the way there isn't the way to the route entry's zone")
    end,
  },
  {
    name = "list-questing-page",
    about = "Journey > Questing on the planned order of zones: the list's zone under Now, and under Coming up the zones the list comes to next, in its order; by the next five levels without the list",
    race = "Orc", class = "MAGE", level = 26,
    run = function(T)
      local RG = T.RG
      local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
      local function page() return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), "\n")) end
      T.step(35)
      RG.SetRouteMode("guide", true); T.step(0.5)
      RG.ShowTab("route"); T.step(2)
      local zone, at, n = RG.ListState()
      if not T.ok(zone, "a level 26 Orc is on its list") then return end
      -- the route's zones the list comes to next, in its order (a capital has no line)
      local want, seen = {}, { [zone] = true }
      for i = at + 1, n do
        local z = RG.ZONE_LIST[i]
        if not seen[z] then
          seen[z] = true
          for _, r in ipairs(RG.ROUTE) do if r.kind == "zone" and r.zone == z then want[#want + 1] = z break end end
        end
        if #want >= 3 then break end
      end
      local txt = page()
      local up = txt:upper()
      T.ok(up:find("COMING UP", 1, true) and up:find("PLANNED ORDER", 1, true), "Coming up is in the planned order, and says so")
      T.ok(not up:find("NEXT 5 LEVELS", 1, true), "not by the next five levels")
      local nowAt = up:find("NOW", 1, true)
      local comingAt = up:find("COMING UP", 1, true)
      local zoneAt = txt:find(zone, nowAt or 1, true)
      T.ok(nowAt and comingAt and zoneAt and zoneAt < comingAt, "the list's zone (" .. zone .. ") is the line under Now")
      local last, inOrder = comingAt or 1, #want >= 2
      for _, z in ipairs(want) do
        local p = txt:find(z, comingAt or 1, true)
        if not p or p < last then inOrder = false end
        last = p or last
      end
      T.ok(inOrder, "then the zones the list comes to next, in its order (" .. table.concat(want, ", ") .. ")")
      RG.TRY.list = nil; RG.TryChanged(); RG.RefreshUINow(); T.step(2)
      T.ok(page():upper():find("NEXT 5 LEVELS", 1, true), "without the list: the next five levels, as before")
    end,
  },
  {
    name = "list-later-stops",
    about = "a quest handed in in a city the planned order stops in later (Silverpine's Ride to the Undercity, at 15): under Also in your log with the level it's handed in at, and Coming up names the city stop, which has no route entry",
    race = "Scourge", class = "MAGE", level = 14,
    run = function(T)
      local RG = T.RG
      T.step(35)
      RG.SetRouteMode("guide", true)
      RG.ListState()
      local at
      for i = 1, 8 do if RG.ZONE_LIST[i] == "Silverpine Forest" then at = i break end end
      if not T.ok(at, "an Undead's list comes to Silverpine early") then return end
      RG.db.listAt = at; RG.TryChanged(); T.step(1)
      local uc = RG.ListVisit("Undercity")
      if not T.ok(uc, "and to Undercity after it") then return end
      T.complete(6321)   -- (Supplying the Sepulcher: then Ride to the Undercity, handed in to Gordon Wendham in Undercity)
      T.accept(6323); T.work(6323)
      T.go({ 1421, 43.2, 41.3 }); RG.RefreshTracker(); T.step(3)
      T.ok(T.trackerFind("Also in your log"), "Also in your log is shown")
      T.ok(T.trackerFind("Ride to the Undercity"), "Ride to the Undercity is there")
      local want = "Undercity " .. (uc > 14 and ("at " .. uc) or "later")
      T.ok(T.trackerFind("^" .. want:gsub("%p", "%%%0") .. "$"), "its row says when: " .. want)
      local txt = table.concat(T.tracker(), "\n")
      local cu = txt:find("Coming up", 1, true) or txt:find("COMING UP", 1, true)
      T.ok(cu and txt:find("Undercity", cu, true), "Coming up names the Undercity stop")
      -- (a quest the plan first works on levels from now is held back to then: "at 18", not "left out")
      local far, near
      for id, w in pairs(RG.ZONE_LIST.work) do
        local d = RG.QDATA[id]
        if d and d.l and d.l > 14 and w >= 17 and not far then far = id end
        if w <= 15 and not near then near = id end
      end
      T.eq(far and RG.ListLater(far), far and RG.ZONE_LIST.work[far], "a quest the plan works on at " .. tostring(far and RG.ZONE_LIST.work[far]) .. ": held back to then")
      T.eq(near and RG.ListLater(near), nil, "one it works on within a level: not held back")
    end,
  },
  {
    name = "list-moves-on",
    about = "with nothing left for the card in the list's zone the list moves on after a few seconds, not sooner; it waits when its next zone is for a later level (the ranking picks, until the next level), and it's given up for a character levels above its plan",
    race = "Orc", class = "MAGE", level = 12,
    run = function(T)
      local RG = T.RG
      T.step(35)
      -- (Teldrassil has nothing for an Orc: the card is empty there)
      give(RG, { "Teldrassil", "The Barrens", "Teldrassil", "Stonetalon Mountains", "Teldrassil", "Tanaris" }, { 10, 11, 12, 13, 14, 40 })
      RG.ListState()
      T.eq(RG.db.listAt, 3, "a level 12 character comes to the list at the place its plan was on at 12: the last zone it came to by then")
      RG.db.listAt = 1; RG.TryChanged()
      RG.MarkObjectiveDirty(); RG.Objective(); T.step(1)
      T.eq((RG.ListState()), "Teldrassil", "nothing to do there, but not moved on at once")
      settle(T, RG, 6)
      T.eq((RG.ListState()), "The Barrens", "after a few seconds the list is on its next zone")
      local obj = RG.Objective(true)
      T.ok(obj and obj.stop and RG.MapZone(obj.wp[1]) == "The Barrens", "and the card has a stop there")
      settle(T, RG, 6)
      T.eq((RG.ListState()), "The Barrens", "it stays while the card has something")
      -- (the wait: the zone after Teldrassil at place 5 is planned for level 40)
      RG.db.listAt = 5; RG.TryChanged()
      settle(T, RG, 8)
      local zone, why = RG.ListState()
      T.eq(zone, nil, "its next zone is for level 40: the list isn't followed")
      T.eq(why, "hold", "it waits")
      T.eq(RG.db.listAt, 5, "where it was")
      T.ok(RG.SmartEntry() ~= nil, "and the zone ranking picks")
      -- (outgrown: a character four levels above what its plan had on coming to a zone)
      give(RG, { "Teldrassil", "The Barrens", "Stonetalon Mountains" }, { 1, 2, 30 })
      RG.db.listAt = 1; RG.TryChanged()
      settle(T, RG, 8)
      zone, why = RG.ListState()
      T.eq(why, "ahead", "ten levels above the plan on coming to the Barrens: the list is given up")
      T.ok(RG.SmartEntry() ~= nil, "the zone ranking picks from here")
      RG.ListMove(0)
      T.eq((RG.ListState()), "The Barrens", "a step by hand (/wp list) takes it up again where it was")
    end,
  },
}
