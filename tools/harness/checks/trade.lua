-- Warsong Supplies (6571): Pixel, a friendly goblin, trades the Warsong Saw Blades for a Deadly Blunderbuss. The card said
-- to collect them and never named the gun, and with every step in Ashenvale skipped it came back to him for good while
-- the axes waited in Booty Bay (the bot, 2026-12-30).
local SUPPLIES, GUN = 6571, 4369
local PIXEL = { 1440, 73.1, 61.5 }

-- Zone quests in Ashenvale with only Warsong Supplies in the log, beside Pixel
local function start(T)
  local RG = T.RG
  RG.SetZonePick("Ashenvale"); T.step(1); RG.SetRouteMode("zone", true); T.go(PIXEL); T.step(1)
  for id, q in pairs(RG.QDATA) do
    if id ~= SUPPLIES and ((q.s and q.s[1] == 1440) or (q.e and q.e[1] == 1440)) then T.Wd.state.done[id] = true end
  end
  T.ok(T.accept(SUPPLIES), "Warsong Supplies accepted"); T.go(PIXEL); T.step(2)
end
local function stops(RG)
  RG.Objective(true)
  local out = {}
  for _, s in ipairs(RG.GuidePlan().stops) do for _, it in ipairs(s.items) do out[#out + 1] = { label = tostring(it.label), stop = s } end end
  return out
end
local function find(RG, text)
  for _, x in ipairs(stops(RG)) do if x.label:find(text, 1, true) then return x end end
end

return {
  {
    name = "trade-saw-blades",
    about = "Warsong Supplies: without the Deadly Blunderbuss the plan buys one at the auction house and doesn't go to Pixel; with it in your bags, trade it to him; his blades got, neither",
    race = "Orc", class = "MAGE", level = 25,
    run = function(T)
      local RG = T.RG
      start(T)
      local d
      for _, o in ipairs(T.quest(SUPPLIES).o) do if o[2] == RG.TRADES[SUPPLIES].label then d = o end end
      T.ok(d and d[5][1] == RG.TRADES[SUPPLIES].npc, "the quest data still has Pixel as the blades' source")
      T.eq(((T.quest(6581) or {}).bi or { {} })[1][1], GUN, "and his own quest still asks for the gun")
      local buy = find(RG, "Buy a Deadly Blunderbuss at the auction house")
      T.ok(buy and buy.stop.wp and buy.stop.wp[1] ~= 1440, "a trip to an auction house, which Ashenvale doesn't have")
      T.ok(not find(RG, "Warsong Saw Blades") and not find(RG, "Trade a"), "no step at Pixel without it")
      T.give(GUN); T.step(3)   -- (nothing forced: the gun coming into the bags is what has to be noticed)
      local trade = find(RG, "Trade a Deadly Blunderbuss to Pixel")
      T.ok(trade and trade.stop.wp and trade.stop.wp[1] == 1440 and math.abs(trade.stop.wp[2] - 73.1) < 0.2, "with it: trade it to Pixel")
      T.ok(not find(RG, "Buy a"), "nothing left to buy")
      T.eq(RG.PrepStepText({ act = "doing", id = SUPPLIES, okind = "e", label = "Trade a Deadly Blunderbuss to Pixel" }), "Trade a Deadly Blunderbuss to Pixel", "the row's words")
      local obj = RG.Objective(true)
      T.ok(tostring(obj and obj.qline):find("Trade a Deadly Blunderbuss to Pixel", 1, true), "it's the current step, beside him (" .. tostring(obj and obj.qline) .. ")")
      local look = RG.StepLookFor(obj, obj.stop.items[1])
      T.eq(look and look.npc, 12724, "the picture is Pixel")
      T.Wd.work(SUPPLIES); T.step(3)
      T.eq(T.W.G.GetItemCount(GUN), 0, "the gun is his")
      T.ok(not find(RG, "Trade a") and not find(RG, "Buy a"), "the blades got: no step for them")
    end,
  },
  {
    name = "skip-goes-to-trips",
    about = "Zone quests: with every step left in the zone skipped, the quest's part outside it comes next (Warsong Supplies' trips), not the skipped steps again; skipping those too, the zone's come back",
    race = "Orc", class = "MAGE", level = 25,
    run = function(T)
      local RG = T.RG
      start(T)
      T.give(GUN); T.step(3)
      local seen = {}
      for _ = 1, 3 do
        local o = RG.Objective(true)
        T.ok(o and o.stop and not o.stop.off and not seen[o.key], "a step in Ashenvale first (" .. tostring(o and o.qline) .. ")")
        if not (o and o.stop) then return end
        seen[o.key] = true
        RG.SkipStop(o.stop)
      end
      local o = RG.Objective(true)
      T.ok(o and o.stop and o.stop.off and tostring(o.qline):find("Warsong Axe Shipment", 1, true), "all three skipped: Booty Bay's axes (" .. tostring(o and o.qline) .. ")")
      T.eq(o and o.wp and o.wp[1], 1434, "with the arrow to Stranglethorn")
      RG.UnskipStop()
      o = RG.Objective(true)
      T.ok(o and o.stop and not o.stop.off, "one taken back: it comes first again (" .. tostring(o and o.qline) .. ")")
    end,
  },
}
