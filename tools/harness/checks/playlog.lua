-- The play log (PlayLog.lua, design in tools/learn/README.md): every quest taken, finished and handed in, with level,
-- place and the in-game seconds between them, kept account-wide under a random run id; it survives /reload, and
-- counts time without asking the game for "time played" (that prints in chat).
local MINDLESS, RUDE = 364, 363

local function events(T)
  local L = T.db().learn
  local id = T.RG.db.learnRun
  local run = L and id and L.runs and L.runs[id]
  return run, id, L
end
local function find(T, run, kind, q)
  local want = q and T.RG.LearnB36(q)
  for i, e in ipairs(run and run.ev or {}) do
    local k, qq = e:match("^(%a),([^,]*)")
    if k == kind and (not want or qq == want) then return e, i end
  end
end

return {
  {
    name = "playlog-records-quests",
    about = "taking, finishing and handing in quests is logged in order, with level, map and guide mode",
    race = "Scourge", class = "PALADIN", level = 1,
    run = function(T)
      local G, RG = T.W.G, T.RG
      local asked = 0
      G.RequestTimePlayed = function() asked = asked + 1 end
      T.complete(RUDE)
      T.accept(MINDLESS)
      T.step(30)
      T.work(MINDLESS)
      T.step(2)
      T.handIn(MINDLESS)
      T.step(2)
      local run, id = events(T)
      T.ok(run ~= nil, "a run is started for a levelling character")
      if not run then return end
      T.ok(type(id) == "string" and #id == 8 and not id:find("[^%w]"), "the run id is 8 random letters and digits (" .. tostring(id) .. ")")
      T.eq(run.race, "Scourge", "the run says the race")
      T.eq(run.class, "PALADIN", "the run says the class")
      T.ok(run.name == nil and run.guid == nil, "no name or GUID in the run")
      local a = select(2, find(T, run, "A", RUDE))
      local t = select(2, find(T, run, "T", RUDE))
      local a2 = select(2, find(T, run, "A", MINDLESS))
      local c2 = select(2, find(T, run, "C", MINDLESS))
      local t2 = select(2, find(T, run, "T", MINDLESS))
      T.ok(a and t and a2 and c2 and t2, "accept, turn-in and objectives-complete are all logged (" .. table.concat(run.ev, " ") .. ")")
      T.ok(a and t and a2 and c2 and t2 and a < t and t < a2 and a2 < c2 and c2 < t2, "in the order they happened")
      T.ok(not find(T, run, "X"), "a quest handed in isn't logged as abandoned")
      local e = find(T, run, "C", MINDLESS) or ""
      local f = {}
      for v in (e .. ","):gmatch("([^,]*),") do f[#f + 1] = v end
      T.eq(#f, 9, "an event has 9 fields (" .. e .. ")")
      -- the 30 seconds waited after taking The Mindless Ones: the seconds of the events after it, up to its objectives
      -- being done (a level-up from the kills can come in between)
      local secs = 0
      for i = (a2 or 1) + 1, (c2 or 0) do secs = secs + (tonumber(run.ev[i]:match("^%a,[^,]*,([^,]*)"), 36) or 0) end
      T.ok(secs >= 30, "the seconds between events are counted (" .. secs .. " from taking the quest to finishing it: " .. table.concat(run.ev, " ") .. ")")
      T.eq(tonumber(f[4] or ""), T.W.me.level, "the level is logged")
      T.ok(tonumber(f[6] or "", 36) ~= nil and tonumber(f[7] or "") ~= nil and tonumber(f[8] or "") ~= nil, "the map and position are logged")
      T.ok(f[9] == "R" or f[9] == "Q" or f[9] == "L", "the guide mode is logged (" .. tostring(f[9]) .. ")")
      T.eq(asked, 0, "never asks the game for time played (it prints in chat)")
      T.db().harnessRun, T.db().harnessEvents = id, #run.ev
    end,
    reload = function(T)
      T.step(2)
      local run, id = events(T)
      T.eq(id, T.db().harnessRun, "after /reload the character keeps its run")
      T.ok(run and #run.ev >= T.db().harnessEvents, "and its events")
      T.slash("/wp learn")   -- (prints a summary: a Lua error in it fails the check)
    end,
  },
  {
    name = "playlog-off",
    about = "/wp learn off stops the log",
    race = "Scourge", class = "PALADIN", level = 1,
    run = function(T)
      T.slash("/wp learn off")
      local run = events(T)
      local before = run and #run.ev or 0
      T.complete(RUDE)
      T.step(2)
      run = events(T)
      T.eq(run and #run.ev or 0, before, "nothing is logged while it's off")
      T.slash("/wp learn on")
      T.accept(MINDLESS)
      T.step(2)
      run = events(T)
      T.ok(run and find(T, run, "A"), "on again, it logs")
    end,
  },
}
