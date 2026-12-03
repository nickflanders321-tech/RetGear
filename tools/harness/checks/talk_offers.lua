-- What the giver you're talking to offers (Speed.lua RG.TalkOffers, Guide.lua): a quest of the route the plan has no
-- pick-up for gets one where you stand. The user's report (2026-12-02): Marn Euhorn offered Rootwork in his quest
-- window, and the card in Zone Quests sent them 626 yards away to Highfeather Helper. What kept Rootwork out of their
-- plan wasn't found again; here its step is ticked by hand, which keeps it out the same way.
local ROOTWORK, WINDS = 92016, 92017

return {
  {
    name = "talk-offers-pickup",
    about = "talking to a giver who offers a quest of the zone's route that the plan left out: the card says to pick it up here",
    race = "Orc", class = "MAGE", level = 59,
    run = function(T)
      local RG, Wd, G = T.RG, T.Wd, T.W.G
      -- Cleansing Winds and what came before it, handed in
      local seen = {}
      local function done(id)
        if seen[id] then return end
        seen[id] = true
        Wd.state.done[id] = true
        local d = RG.QDATA[id]
        for _, p in ipairs(d and d.pg or {}) do done(p) end
        if d and d.ps and d.ps[1] then done(d.ps[1]) end
      end
      done(WINDS)
      RG.SetZonePick("Mount Hyjal")
      local d = T.quest(ROOTWORK)
      T.go(d.s)
      -- (its step ticked: the plan leaves its quests out)
      local r = RG.CurrentRouteEntry()
      local key = r and (r.zone .. "|" .. r.from)
      local step
      for i, ids in pairs(key and RG.STEP_QUESTS[key] or {}) do for _, id in ipairs(ids) do if id == ROOTWORK then step = i end end end
      T.ok(step, "Rootwork is in a step of Mount Hyjal's route (" .. tostring(key) .. ")")
      if not step then return end
      RG.db.stepsDone = RG.db.stepsDone or {}
      RG.db.stepsDone[key .. "#" .. step] = true
      -- (and Zone Quests' own few "new quests nearby", which would bring it back by another way: off)
      RG.db.newQuests = false
      local function onCard()
        local obj = RG.Objective(true)
        for _, it in ipairs(obj and obj.stop and obj.stop.items or {}) do if it.id == ROOTWORK and it.act == "pickup" then return obj end end
        return nil, obj
      end
      local _, before = onCard()
      T.ok(not onCard(), "with its step ticked, the card has no pick-up for Rootwork (" .. tostring(before and (before.qtitle or before.text)) .. ")")
      -- talking to Marn Euhorn: his window lists Rootwork
      local name = G.UnitName
      G.UnitName = function(u) if u == "npc" then return d.s[4] end return name(u) end
      RG.__noteOffers({ [ROOTWORK] = true }, {})
      G.UnitName = name
      local obj = onCard()
      T.ok(obj, "talking to " .. d.s[4] .. ": the card says to pick up Rootwork here")
      T.ok(obj and obj.dist and obj.dist < 10, "where you stand (" .. tostring(obj and obj.dist) .. " yd)")
      -- walked away: what he offered is no longer the card's
      T.go({ d.s[1], d.s[2] + 8, d.s[3] })
      T.ok(not onCard(), "walked away from him: not any more")
    end,
  },
}
