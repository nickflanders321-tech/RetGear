-- A teleport between your side's capitals: our travel line says to ask in chat for a mage's portal, and Shortest Path
-- Forever is offered the same teleports, so the route it draws for a place we hand it isn't the zeppelin (seen in play,
-- Undercity, 2026-12-22: SPF walked round the city to the Tirisfal tower while our line said to teleport).

return {
  {
    name = "capital-teleport-asks-in-chat",
    about = "from Undercity to Orgrimmar the travel line says to ask in chat for a mage portal",
    race = "Undead", class = "PRIEST", level = 22,
    run = function(T)
      local RG = T.RG
      local zoneName = RG.ZoneName
      RG.ZoneName = function() return "Undercity" end
      local legs = RG.TravelPlan("Orgrimmar")
      RG.ZoneName = zoneName
      T.ok(legs and legs[1], "a way from Undercity to Orgrimmar")
      T.eq(legs and legs[1] and legs[1].text, "Ask in chat for a mage portal to Orgrimmar", "its first leg")
    end,
  },
  {
    name = "spf-gets-capital-portals",
    about = "Shortest Path Forever is given the Horde capitals' portals (not the Alliance's), none with its setting off",
    race = "Undead", class = "PRIEST", level = 22,
    run = function(T)
      local RG, G = T.RG, T.G
      local provided
      G.ShortestPathForever = { API = { RegisterPortalProvider = function(id, fn) provided = { id = id, fn = fn }; return function() end end } }
      RG.SPFRegisterPortals()
      G.ShortestPathForever = nil
      if not T.ok(provided and type(provided.fn) == "function", "a portal provider was registered") then return end
      T.eq(provided.id, "Waypath+", "under our name")
      local list = provided.fn()
      T.eq(#list, 6, "a portal each way between the three Horde capitals")
      local names = {}
      for _, p in ipairs(list) do
        names[p.name] = true
        T.ok(p.kind == "portal" and p.seconds == 60 and p.from.map and p.to.map and p.from.x and p.to.y, "a whole route: " .. p.name)
      end
      T.ok(names["Portal to Orgrimmar (ask a mage in chat)"], "one to Orgrimmar, worded for asking in chat")
      T.ok(not names["Portal to Stormwind (ask a mage in chat)"], "none to an Alliance capital")
      RG.db.spf = false
      T.eq(#provided.fn(), 0, "Shortest Path Forever setting off: none")
      RG.db.spf = nil
    end,
  },
}
