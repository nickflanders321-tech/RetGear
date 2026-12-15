-- The 2nd spec's "set upgrade" toast is for a piece you have never had, not one that came back into the set.
local HELM_A, HELM_B, HELM_NEW = 7915, 15464, 284400
return {
  {
    name = "spec-toast-only-new-pieces",
    about = "2nd spec set upgrade toast: a piece you have carried (swapped out of your worn gear into the bags, or back from the bank) and that comes into the 2nd set again doesn't pop up (the user's report of 2026-12-12); a piece you never had does, once",
    race = "Orc", class = "WARRIOR", level = 40,
    run = function(T)
      local RG, W = T.RG, T.W
      RG.SetSecondSpec("prot"); T.step(0.5)
      if not T.ok(RG.SecondSpecActive(), "Protection is the 2nd spec") then return end
      local keep = { [HELM_A] = true }
      RG.SpecSet = function() return {}, 0, keep end
      RG.SpecScore = function() return 50 end
      local toasts = {}
      RG.Toast = function(title) toasts[#toasts + 1] = title end
      local function look() W.fire("BAG_UPDATE_DELAYED"); T.step(1.5) end
      look()   -- (the first look only learns what you have)
      T.eq(#toasts, 0, "the first look: no toast")
      keep[HELM_B] = true; look()
      T.eq(#toasts, 1, "a piece you never had that comes into the set: one toast")
      keep[HELM_B] = nil; look()
      keep[HELM_B] = true; look()
      T.eq(#toasts, 1, "the same piece leaving the set and coming back (moved between worn, bags and bank): no second toast")
      keep[HELM_NEW] = true; look(); look()
      T.eq(#toasts, 2, "another new piece: its own toast, once")
    end,
  },
  {
    name = "upgrade-toast-not-for-gear-you-had",
    about = "the Upgrade! toast for a piece that lands in your bags: not for one you wore and swapped back into the bags (the other spec's gear carried and put on again), only for one you never had (the user's report of 2026-12-12)",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      local A, B = 15464, 7915
      local toasts = {}
      RG.Toast = function(title) toasts[#toasts + 1] = title end
      RG.Compare = function() return 20 end
      RG.db.setupDone, RG.db.welcomed = true, true
      for _, n in ipairs({ "WaypathSetup", "WaypathTour", "WaypathArcadePack" }) do if T.G[n] and T.G[n].Hide then T.G[n]:Hide() end end
      RG.tourDue = nil
      T.step(15)   -- (the first look at the bags, 3 s after login; the first ten seconds are the setup's)
      if T.G.WaypathArcadePack then T.G.WaypathArcadePack:Hide() end
      T.step(5)
      -- (a piece an earlier session saw you wear or carry: its number is in the character's memory, the link isn't, as
      -- after a /reload or a login with the other spec's gear worn)
      RG.db.gearHad = RG.db.gearHad or {}
      RG.db.gearHad[A] = true
      T.give(A); T.step(1)
      T.eq(#toasts, 0, "gear you had in an earlier session lands in the bags: no Upgrade!")
      T.give(B); T.step(1)
      T.eq(#toasts, 1, "a piece you never had: Upgrade!")
      T.equip(B); T.equip(A); T.step(1)
      T.eq(#toasts, 1, "swapped about: still just the one")
    end,
  },
}
