-- The Sleeping Bag's reminder (Misc.lua, RG.SleepingBagLine): a row at the top of the tracker while you level with the
-- bag, when its Well-Rested has 10 minutes or less left and once it has run out. The harness has no auras: the check
-- stands in for the add-on's own lookup (RG.FindAura) with the buff it wants.
local BAG, BUFF = 211527, 429959   -- Cozy Sleeping Bag; Well-Rested

return {
  {
    name = "sleeping-bag-reminder",
    about = "with the bag in your bags and under 60: a tracker row when Well-Rested has 10 minutes or less left and once it has run out; nothing at 60 or without the bag",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      local RG, G = T.RG, T.W.G
      local aura
      local find = RG.FindAura
      RG.FindAura = function(unit, filter, test)
        if unit == "player" and filter == "HELPFUL" and aura then return test(aura) end
        return nil
      end
      local function row() if RG.RefreshTracker then RG.RefreshTracker() end T.step(1); return T.trackerFind("Well%-Rested") end
      T.ok(not RG.SleepingBagLine(), "no bag in the bags: no reminder")
      T.give(BAG)
      T.ok(RG.ItemCount(BAG) > 0, "the Cozy Sleeping Bag is in the bags")
      local l = RG.SleepingBagLine()
      T.ok(l and l.text:find("has run out", 1, true), "no Well-Rested: it has run out (" .. tostring(l and l.text) .. ")")
      T.ok(row(), "the row is on the tracker")
      aura = { name = "Well-Rested", spellId = BUFF, expirationTime = G.GetTime() + 45 * 60 }
      T.ok(not RG.SleepingBagLine(), "45 minutes left: nothing yet")
      T.ok(not row(), "and no row")
      aura.expirationTime = G.GetTime() + 8 * 60 + 5
      l = RG.SleepingBagLine()
      T.ok(l and l.text:find("ends in 9 min", 1, true) and l.text:find("starts it over", 1, true),
        "8 minutes left: it says when, and that a minute asleep starts it over (" .. tostring(l and l.text) .. ")")
      T.ok(row(), "the row is on the tracker")
      aura.name, aura.spellId = "Well Rested", 1225478   -- (the game's other "Well Rested": rested XP, not the bag's)
      l = RG.SleepingBagLine()
      T.ok(l and l.text:find("has run out", 1, true), "another buff of almost the same name isn't the bag's")
      aura = nil
      T.setLevel(60)
      T.ok(not RG.SleepingBagLine(), "at 60: XP doesn't matter, no reminder")
      RG.FindAura = find
    end,
  },
}
