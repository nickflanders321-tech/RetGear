-- Beside Questie (the harness's stand-in, questie.lua): what Waypath+ does differently when it's there.
local function texts(T, frame)
  local out = {}
  for _, t in ipairs(T.W.visibleTexts(frame)) do out[#out + 1] = (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
  return table.concat(out, "\n")
end

return {
  {
    name = "questie-spots-let-go",
    about = "beside Questie: quests away from your level let go of their own spots after login (Questie has them), a dungeon's chains keep theirs, and Questie answers for one that let go",
    race = "Orc", class = "WARRIOR", level = 57, questie = true,
    run = function(T)
      local RG = T.RG
      T.ok(RG.QuestieDataWorks(), "Questie's database answers")
      T.step(20)   -- (the letting go happens a little after login)
      -- a level 12 quest from the Barrens: let go of
      local far = RG.QDATA[844]   -- Plainstrider Menace
      T.ok(far and far.o and far.o[1] and far.o[1][4] == nil, "a quest far below your level let go of its spots")
      T.ok(#(RG.QuestieObjectiveSpots(844, far.o[1][2]) or {}) > 0, "and Questie has them: " .. tostring(far.o[1][2]))
      -- Forging the Shaft (48, A Taste of Flame's chain for Blackrock Depths): kept
      local shaft = RG.QDATA[3443]
      T.ok(shaft and shaft.o and shaft.o[1] and shaft.o[1][4] and #shaft.o[1][4] > 0, "a quest of a dungeon's chain keeps its own spots")
    end,
  },
  {
    name = "questie-picked-up-after-login",
    about = "beside Questie: a quest away from your level, taken after its spots were let go of, still gets its step and progress from Questie (no /reload)",
    race = "Orc", class = "WARRIOR", level = 30, questie = true,
    run = function(T)
      local RG = T.RG
      T.step(20)
      local d = RG.QDATA[844]   -- Plainstrider Menace, level 12: let go of at 30
      if not T.ok(d and d.o and d.o[1] and d.o[1][4] == nil, "Plainstrider Menace let go of its spots") then return end
      T.go(d.s)
      RG.SetRouteMode("log", true)
      T.ok(T.accept(844), "Plainstrider Menace accepted")
      T.step(2)
      local found
      for _, st in ipairs((RG.GuidePlan() or {}).stops or {}) do
        for _, it in ipairs(st.items or {}) do if it.id == 844 and it.act == "doing" then found = it end end
      end
      T.ok(found, "its objective is a step of the plan, from Questie's spots")
      T.ok(found and found.need and found.need > 0, "with its progress (" .. tostring(found and found.have) .. "/" .. tostring(found and found.need) .. ")")
    end,
  },
  {
    name = "questie-not-ready-yet",
    about = "beside Questie: asked while its database isn't ready, the empty answer isn't kept for good",
    race = "Orc", class = "WARRIOR", level = 30, questie = true,
    run = function(T)
      local RG = T.RG
      -- (a fresh login: Questie's database comes a few seconds after; ask about a quest that has spots in Questie
      -- before then, then after)
      local d = RG.QDATA[844]
      local label = d and d.o and d.o[1] and d.o[1][2]
      local DB = T.W.G.QuestieLoader:ImportModule("QuestieDB")
      local get = DB.GetQuest
      DB.GetQuest = function() return nil end   -- (not built yet)
      local early = RG.QuestieObjectiveSpots(844, label .. " (early)")
      DB.GetQuest = get
      T.step(40)
      local later = RG.QuestieObjectiveSpots(844, label .. " (early)")
      T.ok(later and #later > 0, "asked again later, Questie's answer comes (early: " .. tostring(early and #early) .. ")")
    end,
  },
}
