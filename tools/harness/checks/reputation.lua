-- The Reputation section (Reputation.lua, RepPage.lua; the user's ask of 2026-12-29): the Craftsman's Writs you haven't
-- done by who takes them, the best stop first, a stop's cost counting the writ's price; the Waylaid Crates by what a
-- Merchant's Favor costs; and the three pages draw.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function page(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), "\n")) end
local function open(T, tab) T.RG.ShowTab(tab); T.step(1) end
local function noError(T, what) T.ok(not page(T):find("This page hit an error", 1, true), what .. " draws without an error") end
local function setPrice(T, id, p) T.RG.db.prices[id] = { price = p, t = T.G.time(), seen = T.G.time(), n = 5 } end
local function stopOf(list, npc) for _, s in ipairs(list) do if s.npc == npc then return s end end end
local WATER, WATER_WRIT, WATER_Q = 5996, 264019, 94219   -- Craftsman's Writ: Draught of Water Breathing (Kixxle, Wetlands)

return {
  {
    name = "rep-writ-stops",
    about = "writs group by who takes them; a done one leaves the stop; a stop's cost is the writ and the item, less what you carry",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local R = RG.Rep
      -- (the harness's item data calls crafted gear Bind on Pickup: here it can be bought)
      local never = RG.NeverAuctioned
      RG.NeverAuctioned = function() return false end
      local list, nDone, nAll = R.stops()
      T.eq(nAll, 150, "150 Craftsman's Writs in the quest data")
      T.eq(nDone, 0, "none done on a new character")
      local kix = stopOf(list, "Kixxle")
      T.ok(kix and #kix.left == 5, "Kixxle in Wetlands takes five")
      T.eq(kix.rep, 5 * 175, "five Journeyman writs: 875 reputation")
      T.eq(kix.zone, "Wetlands", "the stop names its zone")
      -- no prices yet: no cost, and it sorts after the priced stops
      T.ok(kix.cost == nil, "no price known: no cost")
      for _, w in ipairs(kix.writs) do setPrice(T, w.writ, 10000); if w.iid then setPrice(T, w.iid, 20000) end end
      T.step(0.1)
      list = R.stops()
      kix = stopOf(list, "Kixxle")
      T.eq(kix.cost, 5 * 30000, "every writ and every item bought: 15 gold")
      T.eq(kix.per, math.floor(150000 * 100 / 875 + 0.5), "and what 100 reputation costs there")
      T.eq(list[1].npc, "Kixxle", "the only priced stop is the best")
      -- a writ in your bags isn't bought, nor an item you carry
      T.give(WATER_WRIT, 1); T.give(WATER, 1)
      T.step(0.1)
      kix = stopOf(R.stops(), "Kixxle")
      T.eq(kix.cost, 4 * 30000, "the writ and the item you carry cost nothing")
      -- handed in: it leaves the stop
      T.Wd.state.done[WATER_Q] = true
      if RG.Touch then RG.Touch() end
      T.step(0.1)
      local l2, d2 = R.stops()
      kix = stopOf(l2, "Kixxle")
      T.eq(d2, 1, "one writ done")
      T.eq(#kix.left, 4, "four left at Kixxle")
      T.eq(kix.rep, 4 * 175, "and their reputation")
      T.ok(RG.RepWatched(WATER) and RG.RepWatched(WATER_WRIT), "the price scan watches a writ and its item")
      T.Wd.state.done[WATER_Q] = nil
      RG.NeverAuctioned = never
    end,
  },
  {
    name = "rep-writs-level",
    about = "a writ above your level waits in its own fold",
    race = "Orc", class = "MAGE", level = 12,
    run = function(T)
      local list, _, _, later = T.RG.Rep.stops()
      for _, s in ipairs(list) do for _, w in ipairs(s.left) do T.ok(w.level <= 12, w.item .. " is for level " .. w.level) end end
      T.ok(#later > 0, "the Expert and Artisan stops wait")
      open(T, "repwrits")
      noError(T, "Writs at 12")
      T.ok(page(T):find("AT A LATER LEVEL", 1, true), "the fold for later levels")
    end,
  },
  {
    name = "rep-crates",
    about = "a crate's favor by tier and by gathered or crafted goods; the cheapest favor first; the ones you carry apart",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local R = RG.Rep
      local mine, others, later = R.crates()
      T.eq(#mine, 0, "no crate carried")
      T.eq(#others, 30, "thirty crates")
      T.eq(#later, 0, "all of them open at 60")
      local by = {}
      for _, e in ipairs(others) do by[e.name] = e end
      T.eq(by["Apprentice Ore"].favor, 5, "Apprentice gathered: 5")
      T.eq(by["Apprentice Ingots"].favor, 10, "Apprentice crafted: 10")
      T.eq(by["Journeyman Ore"].favor, 10, "Journeyman gathered: 10")
      T.eq(by["Earthly Expert Herbs"].favor, 15, "Expert gathered: 15")
      T.eq(by["Expert Parts"].favor, 30, "Expert crafted: 30")
      T.eq(by["Artisan Textiles"].favor, 20, "Artisan gathered: 20")
      T.eq(by["Artisan Fabrics"].favor, 40, "Artisan crafted: 40")
      -- Journeyman Ore: the crate 1 gold, 20 Iron Ore at 5 silver: 2 gold for 10 favor
      local JORE, IRON = 248687, 2772
      setPrice(T, JORE, 10000); setPrice(T, IRON, 500)
      T.step(0.1)
      mine, others = R.crates()
      T.eq(others[1].name, "Journeyman Ore", "the only priced crate is the cheapest")
      T.eq(others[1].cost, 10000 + 20 * 500, "the crate and its cheapest fill")
      T.eq(others[1].per, 2000, "20 silver a favor")
      T.give(JORE, 1); T.give(IRON, 14)
      T.step(0.1)
      mine, others = R.crates()
      T.eq(#mine, 1, "the crate you carry is apart")
      T.eq(mine[1].cost, 6 * 500, "only the ore you're short of is bought")
      open(T, "repcrates")
      noError(T, "Waylaid Crates")
      local p = page(T)
      T.ok(p:find("IN YOUR BAGS", 1, true) and p:find("Journeyman Ore", 1, true), "the page lists it under In your bags")
      T.ok(p:find("Any one of these fills it", 1, true) or p:find("ANY ONE OF THESE FILLS IT", 1, true), "the panel shows its bundles")
    end,
  },
  {
    name = "rep-pages",
    about = "the three Reputation pages draw, and a click on a stop opens it",
    race = "Human", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      open(T, "rep")
      noError(T, "All Reputations")
      T.ok(page(T):find("Azeroth Commerce Authority", 1, true), "an Alliance character's supply faction heads the list")
      open(T, "repwrits")
      noError(T, "Writs")
      local p = page(T)
      T.ok(p:find("BEST STOPS FIRST", 1, true), "the list's label")
      T.ok(p:find("0 of 150 done", 1, true), "how many are done")
      RG.UIState.repStop = nil
      local list = RG.Rep.stops()
      RG.UIState.repStop = list[#list].key
      RG.RefreshUINow(); T.step(0.5)
      noError(T, "Writs with another stop picked")
      T.ok(RG.RepPage.panelWrits().title == list[#list].npc, "the panel is the stop picked")
      local acts = RG.RepPage.actionsWrits()
      T.eq(acts[1][1], "Guide Me", "the panel's first button")
      open(T, "repcrates")
      noError(T, "Waylaid Crates")
    end,
  },
}
