-- The Ordered Guide's planned order of zones (RG.TRY.list, Smart.lua; Routes/ZoneLists.lua has a list for each race and
-- class the bot planned). The plan the card comes from is the list's zone and nothing takes you out of it; the add-on
-- moves the list on by itself when the card has had nothing for a few seconds, waits when the next zone is for a
-- later level, and for a character who has outgrown it goes on to where its plan was at that level (RG.TRY.jump).
-- Zone Quests never asks the list.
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
      -- (the line under the header: the plan strip has nothing to show at level 1)
      T.ok(T.trackerFind("^Durotar  ·  stop 1 of " .. tostring(n) .. "$"), "the tracker names the zone and its place in the order")
      RG.SetRouteMode("zone", true); T.step(2)
      T.ok(not T.trackerFind("stop 1 of "), "Zone Quests has nothing of it")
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
    about = "Journey > Quests on the planned order of zones: the stop the list is on first, then the next stops of the list, in its order, each with what's done there; without the list, the next zones",
    race = "Orc", class = "MAGE", level = 26,
    run = function(T)
      local RG = T.RG
      local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
      -- the stops' names on the page, top to bottom
      local subs
      local function stops()
        local out = {}
        for _, r in ipairs(T.W.frames()) do
          local c = rawget(r, "ctl") and rawget(r.ctl, "qstop")
          if r:IsVisible() and rawget(r, "kind") == "qstop" and c and c.title then out[#out + 1] = { name = clean(c.title:GetText()), sub = clean(c.sub:GetText()), top = r:GetTop() or 0 } end
        end
        table.sort(out, function(a, b) return a.top > b.top end)
        local names = {}
        subs = {}
        for i, e in ipairs(out) do names[i], subs[i] = e.name, e.sub end
        return names
      end
      T.step(35)
      RG.SetRouteMode("guide", true); T.step(0.5)
      -- (the next stops are folded under the ruler, PlanView.lua's J-B: opened here)
      RG.db.routeFold = RG.db.routeFold or {}; RG.db.routeFold.nextstops = false
      RG.ShowTab("route"); T.step(2)
      local zone, at, n = RG.ListState()
      if not T.ok(zone, "a level 26 Orc is on its list") then return end
      local got = stops()
      T.eq(got[1], zone, "the list's zone is the first stop")
      T.ok(subs[1] and subs[1]:find("stop " .. at .. " of " .. n, 1, true), "headed with its place in the list (" .. tostring(subs[1]) .. ")")
      local want = {}
      for i = at + 1, math.min(n, at + 5) do want[#want + 1] = RG.ZONE_LIST[i] end
      local rest = {}
      for i = 2, #got do rest[#rest + 1] = got[i] end
      T.eq(table.concat(rest, ", "), table.concat(want, ", "), "then the list's next five stops, in its order")
      local ls = RG.ListStops(5)
      local any = 0
      for _, st in ipairs(ls or {}) do any = any + #st.items end
      T.ok(any > 0, "with what's done at them (" .. any .. " steps)")
      RG.TRY.list = nil; RG.TryChanged(); RG.RefreshUINow(); T.step(2)
      local cur = RG.CurrentRouteEntry()
      got = stops()
      T.ok(cur and got[1] == cur.zone and #got > 1, "without the list: the zone the guide is on, then the next zones (" .. table.concat(got, ", ") .. ")")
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
      -- Journey > Quests: the Undercity stop, with the hand-in; the tracker's row opens it there
      local ls = RG.ListStops(5) or {}
      local found
      for _, st in ipairs(ls) do
        for _, it in ipairs(st.items) do if it.id == 6323 and it.act == "turnin" then found = st end end
      end
      T.ok(found and found.zone == "Undercity" and found.level == uc, "the planned stops hand it in at Undercity at " .. tostring(uc))
      RG.ShowQuestInPlan(6323); T.step(1)
      local s = RG.UIState
      T.eq(s.tab, "route", "a click on the tracker's row opens Journey > Quests")
      T.ok(s.qpPick and s.qpPick.id == 6323 and s.qpPick.card and s.qpPick.card.act == "turnin", "on its hand-in, in the panel")
      local show = table.concat(T.W.visibleTexts(T.W.G.WaypathFrame.show), "\n")
      T.ok(show:find("Ride to the Undercity", 1, true) and show:find("Gordon Wendham", 1, true), "the card names it and who takes it")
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
    about = "with nothing left for the card in the list's zone the list moves on after a few seconds, not sooner; it waits when its next zone is for a later level (the ranking picks, until the next level), and for a character levels above its plan it goes on to the place its plan was at that level (given up with /wp try jump off)",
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
      -- (outgrown: a character four levels above what its plan had on coming to a zone goes on to the place its plan
      -- was at its level, RG.TRY.jump: past Durotar and Mulgore, planned for 2 and 3, to the Barrens, planned for 10)
      give(RG, { "Teldrassil", "Durotar", "Mulgore", "The Barrens", "Stonetalon Mountains" }, { 1, 2, 3, 10, 30 })
      RG.db.listAt = 1; RG.TryChanged()
      settle(T, RG, 8)
      zone, why = RG.ListState()
      T.eq(zone, "The Barrens", "ten levels above the plan on coming to Durotar: on to where the plan was at 12")
      T.eq(RG.db.listAt, 4, "its fourth place")
      T.eq(RG.db.listOff, nil, "the list isn't given up")
      -- (with the rule off: given up, the ranking picks)
      RG.TRY.jump = nil
      RG.db.listAt = 1; RG.TryChanged()
      settle(T, RG, 8)
      zone, why = RG.ListState()
      T.eq(why, "ahead", "with /wp try jump off the list is given up")
      T.ok(RG.SmartEntry() ~= nil, "the zone ranking picks from here")
      RG.ListMove(0)
      T.eq((RG.ListState()), "Durotar", "a step by hand (/wp list) takes it up again where it was")
      -- (a list given up so, by an older version: taken up again with the rule on, where the plan was at your level)
      RG.db.listAt, RG.db.listOff = 1, "ahead"
      RG.TRY.jump = true; RG.TryChanged()
      zone = RG.ListState()
      T.eq(zone, "The Barrens", "a list given up before the rule is taken up again at the place for your level")
    end,
  },
  {
    name = "list-planned-again",
    about = "a list planned again (the Horde's for Razorfen Kraul at 30, 2026-12-22) has other zones at each place: a place kept in another list is found again for your level; one kept before lists were signed stays unless it's no place for your level",
    race = "Orc", class = "MAGE", level = 30,
    run = function(T)
      local RG = T.RG
      T.step(35)
      RG.ListState()
      local L, db = RG.ZONE_LIST, RG.db
      if not T.ok(L and L.sig, "the add-on's list has a signature") then return end
      T.eq(db.listSig, L.sig, "kept with the character's place")
      local function fits(at) return at and L.level[at] <= 30 and (L.level[at + 1] or 99) > 30 end
      T.ok(fits(db.listAt), "a character new to the list at 30: the place the plan was at 30 (" .. tostring(db.listAt) .. ")")
      local start = db.listAt
      -- (a place in another list: found again)
      db.listSig, db.listAt, db.listHold = L.sig + 1, 2, 30
      RG.ListState()
      T.eq(db.listAt, start, "a place kept in another list: found again for your level")
      T.eq(db.listHold, nil, "and its wait forgotten")
      T.eq(db.listSig, L.sig, "and the signature is this list's")
      -- (a place from before signatures)
      local near
      for i = start, 1, -1 do if L.level[i] <= 30 and 30 - L.level[i] < RG.LIST_DROP and L.level[i] < L.level[start] then near = i break end end
      if near then
        db.listSig, db.listAt = nil, near
        RG.ListState()
        T.eq(db.listAt, near, "a place from before signatures that fits your level stays (" .. near .. ", planned for " .. L.level[near] .. ")")
      end
      db.listSig, db.listAt = nil, 2
      RG.ListState()
      T.eq(db.listAt, start, "one far below your level is found again")
      T.eq(db.listSig, L.sig, "and signed")
    end,
  },
}
