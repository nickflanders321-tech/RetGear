-- The Ordered Guide's dungeons: every dungeon of RG.WEAVE with its quests and the quests that lead to each (the dungeon
-- plan's chains, DungeonPrep.lua), for a fresh level 60 of each side. To name the right quest in RG.WEAVE_LEAVE: the
-- dungeon's own quest (the last of a chain, starred), not one that leads to it.
--   lua5.1 tools/harness/run.lua --check-one tools/harness/weave/chains.lua --name chains-horde --phase run 2>&1 | grep ^CHAIN
--   (chains-alliance for the other side). CHAIN|side|visit|dungeon|quest id|name|level|state|chain
local function dump(T, fac)
  local RG = T.RG
  RG.SetRouteMode("guide", true)
  RG.TRY.dungeons = true
  RG.TryChanged(); T.step(2)
  for _, v in ipairs(RG.WEAVE[fac] or {}) do
    for _, name in ipairs(v) do
      RG.PrepForget()
      local plan = RG.PrepPlan(name)
      for _, t in ipairs(plan.quests or {}) do
        local parts = {}
        for _, s in ipairs(t.chain or {}) do parts[#parts + 1] = s.id .. ":" .. tostring(s.name) .. (s.target and "*" or "") .. "[" .. tostring(s.state) .. "]" end
        io.stderr:write(string.format("CHAIN|%s|%s|%s|%d|%s|L%s|%s|%s\n", fac, RG.WeaveName(v), name, t.id, tostring(t.name), tostring(t.level), tostring(t.state), table.concat(parts, " > ")))
      end
    end
  end
  T.ok(true, "dumped")
end
return {
  { name = "chains-horde", about = "dump", race = "Orc", class = "WARRIOR", level = 60, run = function(T) dump(T, "Horde") end },
  { name = "chains-alliance", about = "dump", race = "Human", class = "WARRIOR", level = 60, run = function(T) dump(T, "Alliance") end },
}
