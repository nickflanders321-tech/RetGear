-- The Reputation section (Reputation.lua, RepPage.lua; the user's ask of 2026-12-29): the Craftsman's Writs you haven't
-- done by who takes them, the best stop first, a stop's cost counting the writ's price; the Waylaid Crates by what a
-- Merchant's Favor costs; what the other factions' standings give this character (RepRewards.lua); and the pages draw.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function page(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), "\n")) end
local function open(T, tab) T.RG.ShowTab(tab); T.step(1) end
local function noError(T, what) T.ok(not page(T):find("This page hit an error", 1, true), what .. " draws without an error") end
local function setPrice(T, id, p) T.RG.db.prices[id] = { price = p, t = T.G.time(), seen = T.G.time(), n = 5 } end
local function stopOf(list, npc) for _, s in ipairs(list) do if s.npc == npc then return s end end end
-- the game's reputation list, as it would give it: { { name, points, faction ID, header }, ... }
local function factions(T, list)
  local rows, header = {}, nil
  for _, f in ipairs(list) do
    if f[4] ~= header then header = f[4]; rows[#rows + 1] = { name = header, isHeader = true, currentStanding = 0 } end
    rows[#rows + 1] = { name = f[1], currentStanding = f[2], factionID = f[3] }
  end
  local C = T.W.apis.C_Reputation   -- (the table under the game's own: writing to that one is a taint)
  C.GetNumFactions = function() return #rows end
  C.GetFactionDataByIndex = function(i) return rows[i] end
end
local function named(g, st) local out = {}; for _, it in ipairs((g[st] or { list = {} }).list) do out[it.name or it.text] = it end return out end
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
  {
    name = "rep-rewards",
    about = "a standing's rewards are sorted for the character: what the class wears, its level's version, its professions' recipes; the rest is a count",
    race = "Orc", class = "MAGE", level = 45,
    run = function(T)
      local RG = T.RG
      local R = RG.Rep
      local rat = R.rewards(470)
      local fr = named(rat, 5)
      T.ok(fr["Quilted Cloak"] and fr["Rumpled Kilt"], "Ratchet, Friendly: the cloak and the cloth leggings")
      T.ok(not fr["Ratchet Wristwraps"] and rat[5].others == 1, "not the leather bracers: one for other classes")
      T.ok(named(rat, 6)["Defective Samophlange"] and not named(rat, 6)["Barrens Basher"], "Honored: the off-hand, not the mace")
      T.ok(named(rat, 7)["Barrens Headband"], "Revered: the hat, for looks only, is anyone's")
      -- Arathi Basin's belt comes for 28, 38, 48 and 58
      local def = named(R.rewards(510), 6)
      T.ok(def["Defiler's Cloth Girdle"] and def["Defiler's Cloth Girdle"].level == 38, "at 45, the belt for 38")
      T.ok(not def["Defiler's Plate Girdle"], "no plate")
      -- recipes: a count without the profession, listed with it
      local thor = R.rewards(59)
      T.eq(#thor[5].list, 0, "no profession: nothing at Thorium Brotherhood, Friendly")
      T.ok(thor[5].recipes > 0 and #thor[5].profs > 0, "its recipes are a count, with their professions")
      T.eq((R.nextReward(59, 0)), nil, "so nothing ahead there")
      local had = RG.Professions
      RG.Professions = function() return { Tailoring = { rank = 300, max = 300 } } end
      thor = R.rewards(59)
      T.ok(named(thor, 5)["Pattern: Flarecore Gloves"], "a tailor's pattern is listed")
      T.eq((R.nextReward(59, 0)), 5, "and Friendly is what's ahead")
      T.eq((R.nextReward(59, 3000)), 6, "from Friendly it's Honored")
      RG.Professions = had
      -- the cities
      local org, tb = R.rewards(76), R.rewards(81)
      T.ok(org[6].list[1].text:find("10%", 1, true) and not org[8], "an Orc's own city: the discount, no mounts to earn")
      T.ok(tb[8].list[1].text:find("kodos", 1, true), "another race's city: its mounts at Exalted")
      T.eq(R.rewards(92), nil, "Gelkis Clan Centaur: nothing known")
      -- raids that aren't out
      T.ok(R.rewards(270) == nil and R.rewards(910) == nil and R.rewards(749) == nil, "Zandalar, Nozdormu and Hydraxian wait for their raids")
    end,
  },
  {
    name = "rep-rewards-page",
    about = "All Reputations: factions with something ahead for you come first, the closest at the top; the panel lists each standing and pages a long list",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      factions(T, { { "Orgrimmar", 8000, 76, "Horde" }, { "Thunder Bluff", 3500, 81, "Horde" }, { "The Defilers", 100, 510, "Horde Forces" },
        { "Ratchet", 2900, 470, "Steamwheedle Cartel" }, { "Gelkis Clan Centaur", 500, 92, "Other" }, { "The Watchers", 21500, 2819, "Other" } })
      open(T, "rep")
      noError(T, "All Reputations")
      local p = page(T)
      local function at(s) return p:find(s, 1, true) end
      T.ok(at("Friendly: Quilted Cloak, Rumpled Kilt"), "Ratchet's row says what's next")
      T.ok(at("Honored: 10% off its vendors"), "Orgrimmar's too")
      T.ok(at("Exalted: Warden's Signet of Brilliance, Warden's Signet of Ferocity +2"), "a long list is cut to two and a count")
      RG.UIState.repPick = "Gelkis Clan Centaur"
      RG.RefreshUINow(); T.step(0.5)
      T.eq(#RG.RepPage.panelAll().lines, 1, "a faction with nothing known has one line")
      T.ok(page(T):find("No rewards known.", 1, true), "and says so")
      -- a long list: the panel pages it, and nothing is lost on the way
      RG.UIState.repPick = "The Defilers"
      RG.RefreshUINow(); T.step(0.5)
      local seen, turns = {}, 0
      local spec = RG.RepPage.panelAll()
      local total = #spec.lines
      while turns < 20 do
        turns = turns + 1
        for i = 1, math.min(5, #spec.lines) do if spec.lines[i].tipItem then seen[spec.lines[i].tipItem] = true end end
        local foot = spec.footer(math.min(5, #spec.lines))
        if not foot or foot.text ~= "Show more" then break end
        foot.fn(); T.step(0.2)
        spec = RG.RepPage.panelAll()
      end
      local n, all = 0, 0
      for _ in pairs(seen) do n = n + 1 end
      for st = 5, 8 do for _ in ipairs(RG.Rep.rewards(510)[st].list) do all = all + 1 end end
      T.eq(n, all, "five lines at a time, every reward is seen once")
      T.ok(turns > 2 and total > 10, "over several turns")
      noError(T, "All Reputations, paged")
    end,
  },
}
