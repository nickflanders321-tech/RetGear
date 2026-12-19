-- A creature summoned with an item (Profile.lua RG.LinkSummons): Proving Allegiance's Lillith Nefara turns up only when
-- The Dormant Shade is handed in at Lillith's Dinner Table with a Candle of Beckoning, which the Crate of Candles beside
-- Gunther gives (Candles of Beckoning). The quest log counts only the kill, and the guide sent you to the empty table
-- (the user's report, 2026-12-18): now it's the crate, then the table, then Lillith.
local PROVING, SHADE, CRATE_Q, CANDLE = 409, 410, 431, 3080
local ISLAND = { 1420, 67.6, 43.0 }   -- Tirisfal Glades, between the crate (68.2, 42.0) and the table (66.6, 44.9)

return {
  {
    name = "summon-lillith",
    about = "Proving Allegiance: the Crate of Candles for a Candle of Beckoning, then click Lillith's Dinner Table to summon Lillith, then kill her",
    race = "Undead", class = "PRIEST", level = 13,
    run = function(T)
      local RG = T.RG
      local o = T.quest(PROVING) and T.quest(PROVING).o and T.quest(PROVING).o[1]
      local f = o and o[10]
      T.ok(o and o[1] == "k" and f and f[1] == CANDLE and f.summon == SHADE and f.from == CRATE_Q and f.at == "Lillith's Dinner Table",
        "the data: Lillith's kill, with the candle first (" .. tostring(f and f.summon) .. ", " .. tostring(f and f.from) .. ", " .. tostring(f and f.at) .. ")")
      T.eq(RG.SUMMON_OF[SHADE] and RG.SUMMON_OF[SHADE].role, "summon", "The Dormant Shade summons her")
      T.eq(RG.SUMMON_OF[CRATE_Q] and RG.SUMMON_OF[CRATE_Q].role, "item", "Candles of Beckoning gives the candle")
      RG.db.routeGuide = true
      RG.SetZonePick("Tirisfal Glades"); T.step(1)
      RG.SetRouteMode("zone", true); T.step(1)
      for id, q in pairs(RG.QDATA) do if id ~= PROVING and id ~= 411 and q.s and q.s[1] == 1420 then T.Wd.state.done[id] = true end end
      T.Wd.state.done[366] = true   -- (Return the Book, from Undercity, opens it)
      local ok, why = T.accept(PROVING)
      T.ok(T.Wd.entry(PROVING), "Proving Allegiance is in the log (" .. tostring(why) .. ")")
      T.go(ISLAND)
      RG.ForgetQuestSpots(); RG.ForgetNextStep(); T.step(2)
      local function line() local l = RG.QuestObjectiveLines(PROVING)[1]; return l and l.text end
      local function spot()
        for _, sp in ipairs(RG.QuestSpots()) do if sp.quest == "Proving Allegiance" then return sp end end
      end
      -- no candle: the crate
      T.eq(line(), "Collect Candle of Beckoning", "first the candle")
      local at = spot()
      T.ok(at and math.abs(at.wp[2] - 68.2) < 0.5 and math.abs(at.wp[3] - 42.0) < 0.5 and at.src == "Crate of Candles",
        "at the Crate of Candles (" .. tostring(at and at.wp[2]) .. ", " .. tostring(at and at.wp[3]) .. ", " .. tostring(at and at.src) .. ")")
      local obj = RG.Objective(true); T.step(1)
      T.eq(obj and obj.id, PROVING, "it's the current step (" .. tostring(obj and obj.qtitle) .. ": " .. tostring(obj and obj.qline) .. ")")
      -- the candle in your bags: the table
      T.give(CANDLE)
      RG.ForgetQuestSpots(); RG.ForgetNextStep(); T.step(2)
      T.eq(line(), "Click Lillith's Dinner Table to summon Lillith Nefara", "then the table")
      at = spot()
      T.ok(at and math.abs(at.wp[2] - 66.7) < 0.5 and math.abs(at.wp[3] - 45.0) < 0.5,
        "at the table (" .. tostring(at and at.wp[2]) .. ", " .. tostring(at and at.wp[3]) .. ")")
      -- handed in, the candle gone: Lillith herself, not back to the crate
      T.W.fire("QUEST_TURNED_IN", SHADE, 0, 0)
      T.Inv.remove(CANDLE, 1)
      RG.ForgetQuestSpots(); RG.ForgetNextStep(); T.step(2)
      -- (the fake world's count for her isn't the game's 1: only the words are checked)
      T.ok(tostring(line()):find("^Kill .*Lillith Nefara"), "then kill her (" .. tostring(line()) .. ")")
    end,
  },
  {
    name = "here-on-the-island",
    about = "RG.TRY.here: the list on Silverpine Forest, you on Gunther's island at 13 with Proving Allegiance: the card has it (the Crate of Candles); off, or far from the island, it waits for the list",
    race = "Undead", class = "PRIEST", level = 13,
    run = function(T)
      local RG = T.RG
      T.step(35)
      for id, q in pairs(RG.QDATA) do if id ~= PROVING and id ~= 411 and q.s and q.s[1] == 1420 then T.Wd.state.done[id] = true end end
      T.Wd.state.done[366] = true
      local ok, why = T.accept(PROVING)
      T.ok(T.Wd.entry(PROVING), "Proving Allegiance is in the log (" .. tostring(why) .. ")")
      RG.ListState()
      RG.ZONE_LIST = { "Silverpine Forest", "Undercity", "Tirisfal Glades", level = { 13, 20, 30 }, keep = { [PROVING] = true, [411] = true },
        at = { [PROVING] = 30, [411] = 30 }, work = { [PROVING] = 30, [411] = 30 }, early = 1 }
      RG.db.listAt, RG.db.listOff, RG.db.listHold = 1, nil, nil
      RG.SetRouteMode("guide", true)
      local function card()
        RG.TryChanged(); RG.ForgetQuestSpots(); RG.MarkObjectiveDirty(); T.step(2)
        local o = RG.Objective(true)
        return o and o.id, o and (tostring(o.qtitle) .. ": " .. tostring(o.qline))
      end
      T.go(ISLAND)
      RG.TRY.here = nil
      local id, what = card()
      T.ok(id ~= PROVING, "off: it waits for the list (" .. tostring(what) .. ")")
      RG.TRY.here = 200
      id, what = card()
      T.eq(id, PROVING, "on: you're there, it's the card (" .. tostring(what) .. ")")
      T.go({ 1420, 60.0, 52.0 })   -- (Brill, far from the island)
      id, what = card()
      T.ok(id ~= PROVING, "on, in Brill: it waits for the list (" .. tostring(what) .. ")")
      RG.TRY.here = 200   -- (the default)
    end,
  },
}
