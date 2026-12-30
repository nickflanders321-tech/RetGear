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
    name = "questie-spots-chain-ahead",
    about = "beside Questie: the parts of a storyline after a dungeon's quest, and after a quest in your log at login, keep their own spots at any level (Unending Torment's last part, which Questie doesn't have: the user's screenshot, 2026-12-22)",
    race = "Undead", class = "MAGE", level = 40, questie = true,
    run = function(T)
      local RG = T.RG
      T.step(20)
      local d = RG.QDATA[97292]
      T.ok(d and d.o and d.o[1] and d.o[1][4] and #d.o[1][4] > 0, "Unending Torment's last part (after Ruins of Lordaeron's Unending Torment) keeps its spot")
      local far = RG.QDATA[844]
      T.ok(far and far.o and far.o[1] and far.o[1][4] == nil, "a quest far from your level, of no storyline of yours, still lets go")
      -- (in the log at the next login: Elixir of Agony's first part, level 28, whose later parts are as far from 40)
      T.ok(T.accept(509), "Elixir of Agony accepted")
    end,
    reload = function(T)
      local RG = T.RG
      T.step(20)
      local function kept(id)
        local d = RG.QDATA[id]
        return d and d.o and d.o[1] and d.o[1][4] and #d.o[1][4] > 0 and true or false
      end
      T.ok(T.W.G.C_QuestLog.IsOnQuest(509), "Elixir of Agony is in the log")
      T.ok(kept(515) and kept(517), "its third and fourth parts keep their spots (" .. tostring(kept(515)) .. ", " .. tostring(kept(517)) .. ")")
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
    name = "questie-answers-every-kind",
    about = "beside Questie: its live places come through for every kind of objective (a creature, any of several creatures, an item, an object) and for the hand-in: asked the wrong way, Questie answered nothing and no check noticed (2026-12-30)",
    race = "Orc", class = "WARRIOR", level = 30, questie = true,
    run = function(T)
      local RG, Q = T.RG, require("questie")
      T.step(20)
      local seen, turnin = {}, nil
      local ids = {}
      for id in pairs(Q.quests) do ids[#ids + 1] = id end
      table.sort(ids)
      for _, id in ipairs(ids) do
        local q = Q.quests[id]
        local o = #q.ObjectiveData == 1 and q.ObjectiveData[1]
        if o and not seen[o.Type] then
          local l = RG.QuestieObjectiveSpots(id, o.Text)
          if l and l[1] and l[1][1] and l[1][2] then seen[o.Type] = id end
        end
        if not turnin then turnin = RG.QuestieWaypoint(id, "finish") end
      end
      for _, kind in ipairs({ "monster", "killcredit", "item", "object" }) do T.ok(seen[kind], "a place for a quest of kind " .. kind) end
      T.ok(turnin and turnin[1] and turnin[2], "and where a quest is handed in")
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
