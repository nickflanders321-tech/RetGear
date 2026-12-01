-- A quest item nothing drops, made from one that does (an objective's 8th value, tools/objectives/made.json): To Kill With
-- Purpose asks for a Coagulated Rot, ground from 7 Living Rot with the Mortar and Pestle. The game's line is "Coagulated
-- Rot: 0/1" until it's made, so the step counts the Living Rot in your bags, and looting one is working on the quest.
local ROT, LIVING = 6022, 15447
local CORINS = { 1423, 55.5, 63.0 }   -- Eastern Plaguelands: Corin's Crossing, the Scourge that drop Living Rot

local function setup(T)
  local RG = T.RG
  RG.db.routeGuide = true
  T.setLevel(58)
  RG.SetZonePick("Eastern Plaguelands"); T.step(1)
  RG.SetRouteMode("zone", true); T.step(1)
  T.accept(ROT)
  local e = T.Wd.entry(ROT)
  T.ok(e, "To Kill With Purpose is in the log")
  -- (as the game shows it: one line for the made item)
  if e then e.objs = { { kind = "i", label = "Coagulated Rot", mobs = {}, spots = {}, need = 1, have = 0 } } end
  T.W.fire("QUEST_LOG_UPDATE"); T.step(1)
  T.go(CORINS)
  RG.ForgetQuestSpots(); RG.ForgetNextStep(); T.step(2)
end

return {
  {
    name = "made-item-living-rot",
    about = "an item made from another (Coagulated Rot from 7 Living Rot): collect the Living Rot where it drops, counted in your bags, looting one makes it the current step, then use the Mortar and Pestle",
    race = "Orc", class = "MAGE", level = 1,
    run = function(T)
      local RG = T.RG
      local d = T.quest(ROT)
      local o = d and d.o and d.o[1]
      T.ok(o and o[1] == "i" and o[2] == "Coagulated Rot" and o[8] and o[8][1] == LIVING and o[8][2] == 7,
        "the data: Coagulated Rot, from 7 Living Rot")
      setup(T)
      local l = RG.QuestObjectiveLines(ROT)[1]
      T.eq(l and l.text, "Collect 7 Living Rot", "the line is the Living Rot")
      T.eq(l and l.prog, "0/7", "none in your bags")
      local far = true
      for _, sp in ipairs(RG.QuestSpots()) do
        if sp.quest == "To Kill With Purpose" and sp.wp[1] ~= 1423 then far = false end
      end
      T.ok(far, "every spot is in Eastern Plaguelands (not the Undercity's map)")
      local mob
      for _, t in ipairs(RG.QuestTargets()) do if t.name == "Stitched Horror" then mob = t end end
      T.ok(mob and mob.drop == "Living Rot" and mob.need == 7, "Stitched Horrors are targets, for the Living Rot (" .. tostring(mob and mob.drop) .. ")")
      -- a Living Rot looted: you're working on it
      T.give(LIVING, 1); T.step(2)
      local obj = RG.Objective(); T.step(1)
      T.ok(obj and obj.id == ROT and obj.working, "looting a Living Rot makes it the current step (" .. tostring(obj and obj.qtitle) .. ", " .. tostring(obj and obj.why) .. ")")
      T.eq(obj and obj.qline, "Collect 7 Living Rot  1/7", "it counts the one in your bags")
      RG.RefreshStepView(); T.step(1)
      local f = T.W.G.WaypathStepView
      local all = {}
      for _, t in ipairs(f and T.W.visibleTexts(f) or {}) do all[#all + 1] = tostring(t) end
      all = table.concat(all, "\n")
      T.ok(all:find("Living Rot", 1, true), "the card says Living Rot: " .. all:gsub("\n", " | "))
      T.ok(all:find("10 minutes", 1, true), "and that it spoils in 10 minutes")
      T.ok(all:find("Stitched Horror", 1, true), "and who drops it")
      local qn = RG.QuestNote(ROT)
      T.ok(qn and not qn.tag, "no \"Timed\" tag: the quest has no timer, the rot spoils (" .. tostring(qn and qn.tag) .. ")")
      -- all 7: grind them
      T.give(LIVING, 6); T.step(2)
      obj = RG.Objective(true); T.step(1)
      T.eq(obj and obj.id, ROT, "still the current step with all 7")
      T.eq(obj and obj.qline, "Use the Mortar and Pestle to make Coagulated Rot", "then use the Mortar and Pestle")
    end,
  },
  {
    name = "target-macro",
    about = "the WaypathTarget macro (this character's) targets the quest mobs you still need, the current step's last so they win, and is rewritten as the quest log changes",
    race = "Orc", class = "MAGE", level = 1,
    run = function(T)
      local RG = T.RG
      setup(T)
      T.step(2)
      local function macro()
        for _, m in ipairs(T.W.macros) do if m.name == "WaypathTarget" then return m end end
      end
      local m = macro()
      T.ok(m, "the macro is made")
      if not m then return end
      T.ok(m.perChar, "as one of this character's macros")
      T.ok(#m.body <= 255, "it fits in a macro (" .. #m.body .. " letters)")
      T.ok(m.body:find("^/cleartarget\n"), "it starts by clearing your target")
      T.ok(m.body:find("/targetexact Stitched Horror", 1, true), "it targets the Scourge that drop Living Rot: " .. m.body:gsub("\n", " | "))
      -- the current step's mobs are the last lines (the last that finds someone wins)
      T.give(LIVING, 1); T.step(3)
      local obj = RG.Objective()
      T.eq(obj and obj.id, ROT, "To Kill With Purpose is the current step")
      m = macro()
      local last = m and m.body:match("([^\n]+)\n?$")
      local need = {}
      for _, n in ipairs(T.quest(ROT).o[1][3]) do need[n] = true end
      T.ok(last and need[last:match("^/targetexact (.+)$") or ""], "its last line is one of the current step's mobs: " .. tostring(last))
      -- all 7 in your bags: no more Living Rot to loot, those mobs leave the macro
      T.give(LIVING, 6); T.step(3)
      m = macro()
      T.ok(m and not m.body:find("Stitched Horror", 1, true), "with all 7 Living Rot, the Scourge leave the macro: " .. tostring(m and m.body:gsub("\n", " | ")))
    end,
  },
}
