-- The Ordered Guide's own rules (RG.TRY, Profile.lua): on for every character, each measured with the bot before it went
-- in. The guide plans its whole zone at once, as Zone Quests does, and the tracker lists the plan's stops; a quest well
-- above you or an elite one waits; the quests of Routes/NotWorth.lua are left out. They are the Ordered Guide's alone:
-- Zone Quests and My Quest Log go for every quest, and what the game itself allows (RG.QuestBlocked) doesn't know
-- them. /wp try changes one for a character (hidden: to see the guide with and without it).
local function quests(plan)
  local ids, n = {}, 0
  for _, st in ipairs(plan and plan.stops or {}) do
    for _, it in ipairs(st.items) do if it.id and not ids[it.id] then ids[it.id] = true; n = n + 1 end end
  end
  return n
end
-- a quest of the guide's own zone steps whose level is in a range, and its level (not an elite one: those wait longer)
local function stepQuest(RG, lo, hi)
  local best
  for _, steps in pairs(RG.STEP_QUESTS or {}) do
    for _, ids in pairs(steps) do
      for _, q in ipairs(ids) do
        local l = RG.QDATA[q] and RG.QDATA[q].l
        local elite = RG.QNOTE and RG.QNOTE[q] and RG.QNOTE[q].g and RG.QNOTE[q].g:find("e", 1, true)
        if l and l >= lo and l <= hi and not elite and (not best or q < best) then best = q end
      end
    end
  end
  return best, best and RG.QDATA[best].l
end
-- a dungeon's quest that isn't one of the guide's steps, nor a class quest
local function dungeonQuest(RG)
  local inStep = {}
  for _, steps in pairs(RG.STEP_QUESTS or {}) do for _, ids in pairs(steps) do for _, q in ipairs(ids) do inStep[q] = true end end end
  local best
  for _, list in pairs(RG.DUNGEON_QUESTS or {}) do
    for _, q in ipairs(list.quests or {}) do
      local d = q.id and RG.QDATA[q.id]
      if d and not d.cq and not inStep[q.id] and (not best or q.id < best) then best = q.id end
    end
  end
  return best
end

return {
  {
    name = "guide-rules-are-on",
    about = "a character who never touched /wp try has the Ordered Guide's own rules, and nothing saved",
    race = "Orc", class = "MAGE", level = 12,
    run = function(T)
      local RG = T.RG
      for k, v in pairs(RG.TRY_DEFAULT) do T.eq(RG.TRY[k], v, "RG.TRY." .. tostring(k)) end
      for k, v in pairs(RG.TRY) do T.ok(RG.TRY_DEFAULT[k] ~= nil, "nothing else is on (" .. tostring(k) .. ")") end
      T.ok(RG.GuideWide(), "the Ordered Guide plans whole zones")
      T.eq(RG.db.try, nil, "and nothing is saved")
    end,
  },
  {
    name = "guide-elite-waits-one-level",
    about = "the Ordered Guide does an elite quest from 1 level above it (the capitals' world buffs; 3 before), and Zone Quests never holds it back",
    race = "Orc", class = "MAGE", level = 26,
    run = function(T)
      local RG = T.RG
      local BLOODLINE = 6283   -- Bloodfury Bloodline, Stonetalon Mountains: an elite's quest, level 26
      T.eq(RG.QDATA[BLOODLINE].l, 26, "the quest is level 26")
      T.eq(RG.QuestForLater(BLOODLINE), 27, "at 26 it waits for 27")
      RG.SetRouteMode("zone", true); T.step(1)
      T.eq(RG.QuestForLater(BLOODLINE), nil, "but not in Zone Quests")
      RG.SetRouteMode("guide", true); T.step(1)
      T.setLevel(27)
      T.eq(RG.QuestForLater(BLOODLINE), nil, "at 27 it doesn't wait")
    end,
  },
  {
    name = "guide-rules-saved-choices",
    about = "at login a character's own choices are put back; one that is the guide's own now (made while the rule was still being tried) is forgotten",
    race = "Orc", class = "MAGE", level = 12,
    run = function(T)
      local RG = T.RG
      -- as saved by a character who switched the set on when it was a trial, then set the gate to 2 and leave off
      RG.db.try = { wide = true, sameMob = true, stay = 3, soloElite = 1, gate = 2, leave = false }
      T.W.fire("PLAYER_LOGIN"); T.step(1)
      T.eq(RG.TRY.gate, 2, "the gate is this character's 2")
      T.ok(not RG.TRY.leave, "and leaving quests out is off")
      T.ok(RG.GuideWide() and RG.TRY.stay == 3 and RG.TRY.soloElite == 1, "the rest is the guide's own")
      local kept = {}
      for k in pairs(RG.db.try or {}) do kept[#kept + 1] = k end
      table.sort(kept)
      T.eq(table.concat(kept, ","), "gate,leave", "only the two that differ from the guide's own stay saved")
      RG.db.try = { wide = true, stay = 3 }
      T.W.fire("PLAYER_LOGIN"); T.step(1)
      T.eq(RG.db.try, nil, "with nothing that differs, nothing stays saved")
    end,
  },
  {
    name = "guide-plans-the-zone",
    ranking = true,   -- (the zone ranking's own guide: without the planned order of zones, RG.TRY.list)
    about = "the Ordered Guide's plan takes in its whole zone and the tracker lists its stops; /wp try wide off is the guide step by step, and /wp try default brings the rule back",
    race = "Orc", class = "MAGE", level = 12,
    run = function(T)
      local RG = T.RG
      RG.SetRouteMode("guide", true); T.step(2)
      local r = RG.CurrentRouteEntry()
      T.ok(r, "the guide has a zone for a level 12 Orc (" .. tostring(r and r.zone) .. ")")
      local whole = quests(RG.GuidePlan())
      T.ok(T.trackerFind("^Steps · "), "the tracker lists the plan's stops")
      T.slash("/wp try wide off"); T.step(2)
      T.ok(not RG.GuideWide(), "/wp try wide off: the guide plans the step it's on")
      T.eq(RG.db.try and RG.db.try.wide, false, "saved for this character as switched off")
      local step = quests(RG.GuidePlan())
      T.ok(step < whole, "the plan holds one step's quests, fewer than the zone's (" .. step .. " against " .. whole .. ")")
      T.ok(not T.trackerFind("^Steps · "), "and the tracker lists the route's steps")
      local zoneKey = RG.db.smartKey   -- (the zone the ranking is on: the planned order, back for a moment below, has its own)
      T.slash("/wp try default"); T.step(2)
      T.ok(RG.GuideWide(), "/wp try default: the guide's own rules again")
      T.eq(RG.db.try and RG.db.try.wide, nil, "nothing of it is saved")
      T.eq(RG.TRY.list, true, "...the planned order of zones with them")
      RG.TRY.list = nil; RG.db.smartKey = zoneKey; RG.TryChanged(); T.step(2)   -- (this check is the zone ranking's guide: without it again)
      T.eq(quests(RG.GuidePlan()), whole, "the plan is the zone's again")
      T.ok(T.trackerFind("^Steps · "), "and the tracker lists its stops again")
    end,
  },
  {
    name = "guide-holds-quests-above-you",
    about = "the Ordered Guide leaves a quest more than 4 levels above you for later; /wp try gate changes how many, or switches it off; Zone Quests, My Quest Log and a dungeon's list never wait",
    race = "Orc", class = "MAGE", level = 12,
    run = function(T)
      local RG = T.RG
      RG.SetRouteMode("guide", true)
      local far, farL = stepQuest(RG, 18, 30)
      local close = stepQuest(RG, 12, 15)
      T.ok(far and close, "the route has a quest well above a level 12 (" .. tostring(far) .. ", level " .. tostring(farL) .. ") and one near (" .. tostring(close) .. ")")
      if not (far and close) then return end
      T.eq(RG.QuestForLater(far), farL - 4, "it waits until you're 4 levels under its own")
      T.eq(RG.QuestForLater(close), nil, "one within 4 levels of you doesn't")
      T.slash("/wp try gate 2")
      T.eq(RG.TRY.gate, 2, "/wp try gate 2")
      T.eq(RG.db.try.gate, 2, "saved for this character")
      T.eq(RG.QuestForLater(far), farL - 2, "now it waits until 2 levels under its own")
      -- the Ordered Guide's alone: Zone Quests and your quest log go for everything
      RG.SetRouteMode("zone", true)
      T.eq(RG.QuestForLater(far), nil, "in Zone Quests nothing waits")
      RG.SetRouteMode("log", true)
      T.eq(RG.QuestForLater(far), nil, "nor in My Quest Log")
      RG.SetRouteMode("guide", true)
      T.eq(RG.QuestForLater(far), farL - 2, "back in the Ordered Guide it waits again")
      local dq = dungeonQuest(RG)
      T.ok(dq, "there's a dungeon quest that isn't a step of the guide (" .. tostring(dq) .. ")")
      if dq then T.eq(RG.QuestForLater(dq, 60), nil, "it never waits: a dungeon's list isn't the guide's to hold back") end
      T.slash("/wp try gate off")
      T.eq(RG.TRY.gate, nil, "/wp try gate off")
      T.eq(RG.db.try.gate, false, "saved as switched off")
      T.eq(RG.QuestForLater(far), nil, "and nothing waits for its level")
      T.slash("/wp try gate default")
      T.eq(RG.TRY.gate, 4, "/wp try gate default: 4 again")
      T.eq(RG.db.try.gate, nil, "and nothing saved")
    end,
  },
  {
    name = "guide-rules-off-and-back",
    about = "/wp try off: every rule off for this character (the guide step by step, as it was), kept through a reload's saved data; /wp try default: the guide's own again, nothing saved",
    race = "Human", class = "MAGE", level = 30,
    run = function(T)
      local RG = T.RG
      RG.SetRouteMode("guide", true)
      local far, farL = stepQuest(RG, 35, 40)
      T.ok(far, "the route has a quest more than 4 levels above a level 30 (" .. tostring(far) .. ", level " .. tostring(farL) .. ")")
      if far then T.eq(RG.QuestForLater(far), farL - 4, "it waits until you're 4 levels under its own") end
      T.ok(RG.CurrentRouteEntry(), "the guide has a zone (" .. tostring((RG.CurrentRouteEntry() or {}).zone) .. ")")
      T.ok(RG.Objective(true), "and something to do")
      T.slash("/wp try off"); T.step(1)
      for k in pairs(RG.TRY_DEFAULT) do
        T.ok(not RG.TRY[k], "RG.TRY." .. tostring(k) .. " is off")
        T.eq(RG.db.try[k], false, "and saved as switched off")
      end
      T.ok(not RG.GuideWide(), "the guide plans the step it's on")
      if far then T.eq(RG.QuestForLater(far), nil, "and nothing waits") end
      T.ok(RG.Objective(true), "it still has something to do")
      T.slash("/wp try default"); T.step(1)
      for k, v in pairs(RG.TRY_DEFAULT) do T.eq(RG.TRY[k], v, "RG.TRY." .. tostring(k) .. " is the guide's own again") end
      T.eq(next(RG.db.try or {}), nil, "nothing is saved")
    end,
  },
  {
    name = "guide-leaves-out-not-worth",
    about = "the Ordered Guide leaves out the quests of Routes/NotWorth.lua with their chains, keeps one whose reward is in your gear guide, sees through one you took yourself, and Zone Quests still offers them all",
    race = "Orc", class = "MAGE", level = 28,
    run = function(T)
      local RG = T.RG
      RG.SetRouteMode("guide", true)
      T.ok(RG.NOT_WORTH and next(RG.NOT_WORTH), "the list is loaded")
      -- a quest of the list an Orc Mage can take now, whose chain rewards nothing in the gear guide; and one that does
      -- (not a dungeon's quest the bot ran an errand for: those are the dungeon's own to collect or not, DungeonWeave.lua)
      local gear = {}
      for _, g in ipairs(RG.GUIDE or {}) do if g.q then gear[g.q] = true end end
      local keptRoot = {}
      for q, root in pairs(RG.NOT_WORTH) do if gear[q] then keptRoot[root] = true end end
      local out, kept
      for q, root in pairs(RG.NOT_WORTH) do
        local d = RG.QDATA[q]
        if d and RG.QuestForMe(d) then
          if keptRoot[root] then kept = (kept and kept < q) and kept or q
          elseif d.s and not d.pg and not d.ps and (d.r or 1) <= 28 and (d.l or 1) <= 32 and not RG.QuestBlocked(q, d) and not (RG.IsDungeonQuest and RG.IsDungeonQuest(q)) then
            out = (out and out < q) and out or q
          end
        end
      end
      T.ok(out, "the list has a quest an Orc Mage could take now that rewards nothing in the gear guide (" .. tostring(out and RG.QDATA[out].n) .. ")")
      if not out then return end
      T.ok(RG.QuestLeftOut(out), "the Ordered Guide leaves it out")
      local why, never = RG.QuestHeld(out, RG.QDATA[out])
      T.ok(why and never, "as the guide asks, it isn't offered, for good (" .. tostring(why) .. ")")
      T.eq(RG.QuestBlocked(out, RG.QDATA[out]), nil, "the game itself would give it to you: that's all a tooltip or a dungeon's list asks")
      if kept then T.ok(not RG.QuestLeftOut(kept), RG.QDATA[kept].n .. " stays: its chain rewards something in the gear guide") end
      RG.ListZone()   -- (the race's planned order of zones is read)
      local L = RG.ZONE_LIST
      if T.ok(L and L.keep, "an Orc has a planned order of zones") then
        local had = L.keep[out]
        L.keep[out] = true
        T.ok(not RG.QuestLeftOut(out), "a quest the planned order is built on stays")
        RG.db.listOff = "over"
        T.ok(RG.QuestLeftOut(out), "with the planned order over, it's left out again")
        RG.db.listOff, L.keep[out] = nil, had
      end
      RG.SetRouteMode("zone", true)
      T.ok(not RG.QuestLeftOut(out), "Zone Quests leaves nothing out")
      T.eq(RG.QuestHeld(out, RG.QDATA[out]), nil, "and offers it")
      RG.SetRouteMode("guide", true)
      local ok = T.accept(out)
      if ok then T.eq(RG.QuestHeld(out, RG.QDATA[out]), nil, "once you've taken it yourself, the guide sees it through") end
      T.slash("/wp try leave off")
      T.ok(not RG.QuestLeftOut(out), "/wp try leave off: it's left out no more")
      T.eq(RG.db.try.leave, false, "saved for this character")
    end,
  },
  {
    name = "guide-makes-for-hyjal",
    ranking = true,   -- (the zone ranking's own guide: without the planned order of zones, RG.TRY.list)
    about = "from level 57 the Ordered Guide makes for Mount Hyjal and stays while it has something to do there, whatever zone it was on; not at 56, and not with /wp try focus off",
    race = "Orc", class = "MAGE", level = 56,
    run = function(T)
      local RG = T.RG
      RG.SetRouteMode("guide", true); T.step(2)
      local function focused()
        local n = 0
        for _, o in ipairs(RG.SmartRankNow()) do if o.focus then n = n + 1 end end
        return n
      end
      T.eq(RG.FOCUS["Mount Hyjal"], 57, "Mount Hyjal is a zone the guide makes for, from 57")
      T.eq(focused(), 0, "at 56 the zone ranking decides alone")
      T.setLevel(57); T.step(2)
      T.eq(focused(), 1, "at 57 one zone comes before the ranking")
      local r = RG.CurrentRouteEntry()
      T.eq(r and r.zone, "Mount Hyjal", "the guide is on Mount Hyjal")
      -- (on another zone, with quests of it in your log or not: Hyjal still comes first)
      local other
      for _, o in ipairs(RG.SmartRankNow()) do if not o.focus then other = other or o.r end end
      T.ok(other, "another zone has work for a level 57 too (" .. tostring(other and other.zone) .. ")")
      if other then
        RG.db.smartKey = other.zone .. "|" .. other.from
        if RG.Touch then RG.Touch() end
        T.step(1)
        r = RG.CurrentRouteEntry()
        T.eq(r and r.zone, "Mount Hyjal", "working on " .. other.zone .. ", the guide still makes for Mount Hyjal")
        T.eq(RG.db.smartKey, "Mount Hyjal|57", "and it is the zone you're working on now")
      end
      T.slash("/wp try focus off"); T.step(1)
      T.eq(RG.TRY.focus, nil, "/wp try focus off")
      T.eq(focused(), 0, "the zone ranking decides alone again")
      T.slash("/wp try focus default"); T.step(1)
      T.eq(RG.TRY.focus, true, "/wp try focus default: on again")
      T.eq(focused(), 1, "and Mount Hyjal comes first")
    end,
  },
  {
    name = "guide-makes-for-riverglades",
    ranking = true,   -- (the zone ranking's own guide: without the planned order of zones, RG.TRY.list)
    about = "from level 38 the Ordered Guide makes for Riverglades, the best zone of the middle levels, whatever zone it was on; at 37 the ranking decides",
    race = "Human", class = "MAGE", level = 37,
    run = function(T)
      local RG = T.RG
      RG.SetRouteMode("guide", true); T.step(2)
      local function focused()
        local z
        for _, o in ipairs(RG.SmartRankNow()) do if o.focus then z = o.r.zone end end
        return z
      end
      T.eq(RG.FOCUS["Riverglades"], 38, "Riverglades is a zone the guide makes for, from 38")
      T.eq(focused(), nil, "at 37 the zone ranking decides alone")
      T.setLevel(38); T.step(2)
      T.eq(focused(), "Riverglades", "at 38 Riverglades comes before the ranking")
      local other
      for _, o in ipairs(RG.SmartRankNow()) do if not o.focus then other = other or o.r end end
      if other then RG.db.smartKey = other.zone .. "|" .. other.from; if RG.Touch then RG.Touch() end; T.step(1) end
      local r = RG.CurrentRouteEntry()
      T.eq(r and r.zone, "Riverglades", "the guide is on Riverglades" .. (other and (", though it was working on " .. other.zone) or ""))
    end,
  },
  {
    name = "guide-leaves-slow-zones-out",
    about = "the Ordered Guide leaves the slowest zones out of its ranking (Smart.lua RG.ZONES_LEFT: the Alliance's Burning Steppes), Zone Quests still follows them, and /wp try slow off brings them back",
    race = "Human", class = "MAGE", level = 53,
    run = function(T)
      local RG = T.RG
      RG.SetRouteMode("guide", true); T.step(2)
      local function ranked(zone, reach)
        for _, o in ipairs(RG.SmartRankNow(reach)) do if o.r.zone == zone then return o end end
      end
      T.eq(RG.ZONES_LEFT.Alliance["Burning Steppes"], true, "the Burning Steppes are left out for the Alliance")
      T.eq(RG.TRY.slow, true, "the rule is on")
      T.ok(not ranked("Burning Steppes"), "a level 53's zone ranking has no Burning Steppes")
      local last = RG.SmartRankNow(true)
      T.ok(ranked("Burning Steppes", true), "with nothing else to do the guide can still reach for them")
      T.eq(last[#last] and last[#last].r.zone, "Burning Steppes", "after every other zone")
      T.slash("/wp try slow off"); T.step(1)
      T.ok(ranked("Burning Steppes"), "/wp try slow off: they're in the ranking again")
      T.slash("/wp try slow default"); T.step(1)
      T.ok(not ranked("Burning Steppes"), "/wp try slow default: left out again")
      RG.SetRouteMode("zone", true)
      RG.db.zonePick = "Burning Steppes"
      if RG.Touch then RG.Touch() end
      T.step(2)
      local r = RG.CurrentRouteEntry()
      T.eq(r and r.zone, "Burning Steppes", "Zone Quests follows the Burning Steppes when you pick them")
    end,
  },
  {
    name = "guide-always-has-a-quest",
    ranking = true,   -- (the zone ranking's own guide: without the planned order of zones, RG.TRY.list)
    about = "with nothing to do now in any zone of your level, the Ordered Guide reaches for a zone outside its levels that has a quest you can take (RG.TRY.reach), before it has nothing for you",
    race = "Orc", class = "MAGE", level = 40,
    run = function(T)
      local RG = T.RG
      RG.SetRouteMode("guide", true); T.step(2)
      T.eq(RG.TRY.reach, true, "the rule is on")
      -- (every zone of the level, the ones the guide leaves out too)
      RG.TRY.slow = nil
      RG.TryChanged(); T.step(2)
      local list = RG.SmartRankNow()
      T.ok(#list > 0, "a level 40 has zones of its level (" .. #list .. ")")
      -- (every zone of the level left out, as when each of them waits on a level or an earlier quest)
      local set = {}
      for _, o in ipairs(list) do set[o.r.zone] = true end
      RG.TRY.slow = set
      RG.TryChanged(); T.step(2)
      T.eq(#RG.SmartRankNow(), 0, "no zone of the level has anything to do")
      local r = RG.SmartEntry()
      T.ok(r, "the guide still has a zone (" .. tostring(r and r.zone) .. ")")
      T.ok(r and RG.SmartWorkNow(r), "with something to do now")
      T.ok(r and not set[r.zone], "one outside its levels, before any that is left out")
      local obj = RG.Objective(true)
      T.ok(obj, "and the card has something to do (" .. tostring(obj and obj.text) .. ")")
      RG.TRY.reach = nil
      RG.db.smartKey = nil
      RG.TryChanged(); T.step(2)
      T.eq(RG.SmartEntry(), nil, "without the rule the zone order has nothing")
    end,
  },
}
