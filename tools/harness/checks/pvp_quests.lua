-- PvP quests (battlegrounds, world PvP like the Eastern Plaguelands' towers) are in no plan: the data marks them
-- (pvp=true, tools/objectives/pvp.json) and RG.QuestForMe turns them down. Seen in game on 1 Dec 2026: Zone Quests in
-- the Plaguelands began with "Pick up Bolstering Our Defenses" (capture four towers).
local TOWERS, AV_GRAVEYARDS, AB_BATTLE = 9665, 7082, 8120

return {
  {
    name = "pvp-quests-left-out",
    about = "zone quests in the Plaguelands at 58: no step offers a PvP quest (Bolstering Our Defenses), and the route has none either",
    race = "Orc", class = "MAGE", level = 1,
    run = function(T)
      local RG = T.RG
      for _, id in ipairs({ TOWERS, AV_GRAVEYARDS, AB_BATTLE }) do
        local d = T.quest(id)
        T.ok(d and d.pvp, "quest " .. id .. " is marked as a PvP quest")
        T.ok(d and not RG.QuestForMe(d), "and isn't a quest for you")
      end
      T.ok(RG.QuestForMe(T.quest(5168)), "an ordinary Plaguelands quest (Heroes of Darrowshire) still is")
      -- no generated route step holds one
      local inRoute = 0
      for _, e in ipairs(RG.ROUTE or {}) do
        for _, s in ipairs(e.steps or {}) do
          for _, id in ipairs(s.q or {}) do local d = T.quest(id); if d and d.pvp then inRoute = inRoute + 1 end end
        end
      end
      T.eq(inRoute, 0, "no route step has a PvP quest")
      -- zone quests
      RG.db.routeGuide = true
      T.setLevel(58)
      local zone
      for _, z in ipairs({ "Western & Eastern Plaguelands", "Eastern Plaguelands" }) do
        RG.SetZonePick(z); T.step(1)
        local r = RG.CurrentRouteEntry()
        if r and r.zone == z then zone = z break end
      end
      if not T.ok(zone, "zone quests follow the Plaguelands") then return end
      T.go({ 1423, 70.5, 47.5 }); T.step(2)
      local r, lines, pvp = RG.CurrentRouteEntry(), 0, {}
      for i = 1, 60 do
        for _, l in ipairs(RG.StepQuestLines(r, i) or {}) do
          lines = lines + 1
          local d = T.quest(l.id)
          if d and d.pvp then pvp[#pvp + 1] = d.n end
        end
      end
      T.ok(lines > 0, "the plan has quests (" .. lines .. " lines)")
      T.eq(#pvp, 0, "none of them a PvP quest (" .. table.concat(pvp, ", ") .. ")")
    end,
  },
}
