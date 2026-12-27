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
      T.eq(legs and legs[1] and legs[1].text, "Ask in chat for a mage portal to Orgrimmar, by the bank", "its first leg")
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
      -- (each starts by the bank, not where the mage's spell lands: seen in play, Orgrimmar, 2026-12-27)
      for _, p in ipairs(list) do
        if p.name:find("Portal to Undercity", 1, true) and p.from.x > 0 then
          T.ok(math.abs(p.from.x - 1627) < 15 and math.abs(p.from.y + 4376) < 15, "Orgrimmar's starts at its bank")
        end
      end
      T.ok(names["Portal to Orgrimmar (ask a mage in chat)"], "one to Orgrimmar, worded for asking in chat")
      T.ok(not names["Portal to Stormwind (ask a mage in chat)"], "none to an Alliance capital")
      RG.db.spf = false
      T.eq(#provided.fn(), 0, "Shortest Path Forever setting off: none")
      RG.db.spf = nil
    end,
  },
  {
    -- A Vengeful Fate from the Undercity: SPF walked to the Magic Quarter, where the portal was said to start and
    -- nothing stands (seen in play, 2026-12-23)
    name = "portal-leg-has-no-path",
    about = "in the Undercity a place in Thunder Bluff isn't handed to Shortest Path Forever: the arrow and the card say to ask for a portal; through it, SPF gets the place",
    race = "Undead", class = "PRIEST", level = 29,
    run = function(T)
      local RG, G = T.RG, T.G
      local STONESPIRE = { 1456, 36.0, 59.8, "Auld Stonespire" }
      local cur, calls = nil, 0
      G.ShortestPathForever = { API = {
        Navigate = function(owner, map) cur = map; calls = calls + 1; return true end,
        Cancel = function() cur = nil end,
        CurrentStop = function() return cur and { map = cur } or nil end,
      } }
      RG.db.autoArrow = false
      -- (outside the city SPF leads there; inside, it hands the place back)
      T.go({ 1420, 61, 60 }); T.step(6)
      RG.PinWaypoint(STONESPIRE, true); T.step(2)
      T.eq(cur, 1456, "in Tirisfal Glades: Shortest Path Forever leads")
      T.go({ 1458, 66.8, 38.3 }); T.step(3)
      T.eq(cur, nil, "in the Undercity: its guide has ended")
      local n = calls
      T.step(3)
      T.eq(calls, n, "and it isn't handed over again while you wait")
      local a = G.WaypathArrow
      T.ok(a and a:IsShown() and (a.hint:GetText() or ""):find("Ask in chat for a mage portal to Thunder Bluff", 1, true), "our arrow says to ask for a portal (" .. tostring(a and a.hint:GetText()) .. ")")
      T.ok(a and (a.dist:GetText() or ""):find("%d+ yd"), "and leads to the bank (" .. tostring(a and a.dist:GetText()) .. ")")
      T.go({ 1458, 84, 17 }); T.step(6)
      local _, cr = RG.CityWalkState()
      T.ok(cr and cr.path and math.abs(cr.tx - 1583.5) < 1, "from the Magic Quarter: a way through the city to the bank")
      T.go({ 1458, 65.9, 45.6 }); T.step(2)
      T.ok((a.dist:GetText() or ""):find("At the bank", 1, true), "at the bank it waits (" .. tostring(a.dist:GetText()) .. ")")
      T.ok((a.hint:GetText() or ""):find("Ask in chat", 1, true) and G.C_Map.HasUserWaypoint(), "still says to ask, and the pin stays")
      T.ok(RG.PortalLeg(1456) and not RG.PortalLeg(1458) and not RG.PortalLeg(1420), "a portal's leg for Thunder Bluff only")
      -- (the step card for his quest says it too)
      RG.Follow({ 1456, 36.0, 59.9, "Auld Stonespire" }, { id = 1102, act = "pickup" }); T.step(3)
      local card = G.WaypathStepView
      local function body() return card and card:IsShown() and card.body and card.body:GetText() or "" end
      T.ok(body():find("Ask in chat for a mage portal to Thunder Bluff", 1, true), "the step card says it too (" .. body() .. ")")
      T.go({ 1456, 60, 45 }); T.step(8)
      T.eq(cur, 1456, "in Thunder Bluff, away from him: handed to Shortest Path Forever")
      T.ok(not body():find("mage portal", 1, true), "and the card has stopped asking for a portal")
      G.ShortestPathForever = nil
    end,
  },
}
