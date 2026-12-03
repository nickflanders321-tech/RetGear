-- Profession routes (ProfRoute.lua): the cheapest way to 300 from every recipe you could make, where to buy each
-- material (the Auction House or a vendor), the errands the Professions page and the tracker share, and both drawing.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function page(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), "\n")) end

local SILK, MAGEWEAVE, RUNECLOTH, WOOL, LINEN, BLACK_DYE = 4306, 4338, 14047, 2592, 2589, 2325
-- a character with First Aid 182 (Expert) and Blacksmithing 162, and some prices
local function setup(T, extra)
  local RG, G = T.RG, T.W.G
  local saved = RG.Professions
  local profs = { ["First Aid"] = { rank = 182, max = 225 }, ["Blacksmithing"] = { rank = 162, max = 225 } }
  for k, v in pairs(extra or {}) do profs[k] = v end
  RG.Professions = function() local out = {}; for k, v in pairs(profs) do out[k] = { rank = v.rank, max = v.max } end return out end
  local now = G.time()
  local function price(id, p) RG.db.prices[id] = { price = p, t = now, seen = now, n = 20 } end
  price(SILK, 400); price(MAGEWEAVE, 1000); price(RUNECLOTH, 2000); price(WOOL, 150); price(LINEN, 60)
  price(3575, 1500); price(2840, 60); price(2841, 300); price(3576, 300); price(3577, 2500)
  price(2838, 200); price(2836, 80); price(2319, 300); price(4234, 400); price(3478, 250)
  RG.db.lastFullScan, RG.db.ahVisit = now, now
  -- the window showed these (First Aid up to Silk Bandage; not the Heavy Silk Bandage manual's)
  RG.db.recipeBook = RG.db.recipeBook or {}
  RG.db.recipeBook["First Aid"] = { ["Linen Bandage"] = { i = 1251, r = {} }, ["Heavy Linen Bandage"] = { i = 2581, r = {} },
    ["Wool Bandage"] = { i = 3530, r = {} }, ["Heavy Wool Bandage"] = { i = 3531, r = {} }, ["Silk Bandage"] = { i = 6450, r = {} } }
  if RG.ProfRouteReset then RG.ProfRouteReset() end
  return function() RG.Professions = saved; if RG.ProfRouteReset then RG.ProfRouteReset() end end
end

return {
  {
    name = "prof-plan-leaves-out",
    about = "a setup plan of Leatherworking and Skinning (with the side professions) doesn't plan Mining: the old default (Mining, Blacksmithing on) is only for plans saved before every profession was in the guide",
    race = "Orc", class = "HUNTER", level = 1,
    run = function(T)
      local RG = T.RG
      RG.db.plan = { Cooking = true, Skinning = true, Fishing = true, Leatherworking = true, ["First Aid"] = true }
      T.eq(RG.Plans("Mining"), false, "Mining isn't planned")
      T.eq(RG.Plans("Blacksmithing"), false, "nor Blacksmithing")
      T.eq(RG.Plans("Leatherworking"), true, "Leatherworking is")
      RG.db.plan = { Mining = true, Fishing = true }
      T.eq(RG.Plans("Blacksmithing"), true, "an old plan still has its default")
      RG.db.plan = {}
      T.eq(RG.Plans("Mining"), false, "an empty plan picks nothing (no old default)")
      -- two main professions learned: they're the two, whatever the plan says (a level 60 showed four)
      local saved = RG.Professions
      RG.Professions = function() return { Herbalism = { rank = 300, max = 300 }, Alchemy = { rank = 280, max = 300 } } end
      RG.db.plan = { Mining = true, Blacksmithing = true, Herbalism = true, Alchemy = true }
      T.eq(RG.Plans("Mining"), false, "with two learned, a planned third isn't counted")
      T.eq(RG.Plans("Alchemy"), true, "the learned ones are")
      RG.Professions = saved
      -- the side professions are everyone's: a plan that leaves them out (the setup no longer asks) still has them
      RG.db.plan = { Leatherworking = true, Skinning = true }
      T.eq(RG.Plans("Cooking"), true, "Cooking is always levelled")
      T.eq(RG.Plans("First Aid"), true, "First Aid too")
      T.eq(RG.Plans("Mining"), false, "and the other main professions aren't")
      RG.db.plan = { Cooking = true, Skinning = true, Fishing = true, Leatherworking = true, ["First Aid"] = true }
      -- an Orc in the Valley of Trials learns Skinning from Kagil, WoW Forever's junior trainer there (not Thuwd in Orgrimmar)
      local _, where = RG.ProfLearnSpot("Skinning")
      T.ok(tostring(where):find("Kagil", 1, true) ~= nil, "Skinning is learned from Kagil nearby (" .. tostring(where) .. ")")
      RG.ShowTab("prof"); T.step(1)
      local text = page(T)
      T.ok(not text:find("Mining", 1, true), "the Professions page doesn't offer Mining")
      T.ok(text:find("Leatherworking", 1, true) ~= nil, "it offers Leatherworking to learn")
    end,
  },
  {
    name = "prof-ah-or-vendor",
    about = "a material the vendor sells is bought on the Auction House when it's cheaper there, or at most 10% dearer and the vendor isn't in this town; at the vendor otherwise",
    race = "Orc", class = "WARRIOR", level = 36,
    run = function(T)
      local RG, G = T.RG, T.W.G
      local now = G.time()
      local function at(p) RG.db.prices[BLACK_DYE] = { price = p, t = now, seen = now, n = 5 } end
      at(950)
      local _, src = RG.MatBuy(BLACK_DYE)
      T.eq(src, "ah", "Black Dye at 9s 50c on the AH, 10s at the vendor: the AH")
      at(1050)
      _, src = RG.MatBuy(BLACK_DYE)
      T.eq(src, "ah", "5% dearer on the AH and the vendor is in another town: the AH")
      at(1200)
      _, src = RG.MatBuy(BLACK_DYE)
      T.eq(src, "vendor", "20% dearer on the AH: the vendor")
      -- in Orgrimmar, where Borya sells it
      T.go({ 1454, 63.1, 51.5 })
      at(1050)
      local unit
      unit, src = RG.MatBuy(BLACK_DYE)
      T.eq(src, "vendor", "5% dearer on the AH but the vendor is in this town: the vendor")
      T.eq(unit, 1000, "at the vendor's price")
      RG.db.prices[BLACK_DYE] = nil
      unit, src = RG.MatBuy(BLACK_DYE)
      T.eq(src, "vendor", "no AH price: the vendor")
    end,
  },
  {
    name = "prof-route-cheapest",
    about = "First Aid 182: the cheapest way on is Heavy Silk Bandage (its manual from Balai Lok'Wein, 22s, counted), not more Silk Bandages (green, gone grey at 210); the errands say learn it, buy the silk, make them",
    race = "Orc", class = "WARRIOR", level = 36,
    run = function(T)
      local RG = T.RG
      local undo = setup(T)
      local r = RG.ProfRoute("First Aid")
      T.ok(r ~= nil, "First Aid has a worked-out route")
      local first
      for _, st in ipairs(r and r.steps or {}) do if st.craft then first = st; break end end
      T.eq(first and first.from, 182, "it starts at your skill")
      T.eq(first and first.craft, "Heavy Silk Bandage", "the cheapest recipe at 182")
      T.eq(first and first.learn and first.learn.how, "vendor", "its manual comes from a vendor")
      T.eq(first and first.learn and first.learn.cost, 2200, "for 22s, counted in the route")
      T.ok(r and r.reached == 300, "the route reaches 300 (got " .. tostring(r and r.reached) .. ")")
      local alts = RG.ProfStepAlternatives("First Aid", first)
      T.ok(alts[1] and alts[1].picked and alts[1].name == "Heavy Silk Bandage", "why this recipe: it is listed first, picked")
      -- the errands
      local errands = RG.ProfErrands()
      local learn, buy, make
      for _, e in ipairs(errands) do
        if e.kind == "learn" and e.title == "Heavy Silk Bandage" then learn = e end
        if e.kind == "ah" then for _, it in ipairs(e.items or {}) do if it.id == SILK then buy = e end end end
        if e.kind == "make" and tostring(e.title):find("Heavy Silk Bandage", 1, true) then make = e end
      end
      T.ok(learn and learn.wp and tostring(learn.wp[4]):find("Balai", 1, true), "learn it from Balai Lok'Wein, with the arrow")
      T.eq(learn and learn.cost, 2200, "for 22s")
      T.ok(buy ~= nil, "buy the silk at the Auction House")
      T.ok(make ~= nil, "then make them")
      -- Blacksmithing has a route too, from 162
      local bs = RG.ProfRoute("Blacksmithing")
      local bfirst
      for _, st in ipairs(bs and bs.steps or {}) do if st.craft then bfirst = st; break end end
      T.eq(bfirst and bfirst.from, 162, "Blacksmithing's route starts at 162")
      -- quick enough to work out every crafting profession from 1 (the Not learned list does), with every material
      -- priced (after a full scan)
      local now = T.W.G.time()
      for id in pairs(RG.MAT_INFO) do if not RG.db.prices[id] then RG.db.prices[id] = { price = 100 + id % 500, t = now, seen = now, n = 5 } end end
      RG.ProfRouteReset()
      local t0 = os.clock()
      for name in pairs(RG.CRAFTING_PROFS) do RG.ProfRoute(name, 1) end
      local dt = os.clock() - t0
      T.ok(dt < 1.0, string.format("every crafting profession's route from 1 in %.2f s", dt))
      for name in pairs(RG.CRAFTING_PROFS) do
        local r2 = RG.ProfRoute(name, 1)
        T.ok(r2 and r2.reached == 300, name .. " has a route from 1 to 300 with every material priced")
      end
      undo()
    end,
  },
  {
    name = "prof-page-and-tracker",
    about = "the Professions page shows the open profession's errands and step, finished and unlearned professions are folded at the bottom, and the tracker's Professions view lists the errands",
    race = "Orc", class = "WARRIOR", level = 36,
    run = function(T)
      local RG = T.RG
      local undo = setup(T, { Fishing = { rank = 300, max = 300 } })
      RG.ShowProf("First Aid"); T.step(1)
      local text = page(T)
      T.ok(not text:find("This page hit an error", 1, true), "the page draws")
      T.ok(text:upper():find("TO DO, IN ORDER", 1, true) ~= nil, "the open profession lists what to do")
      T.ok(text:find("Heavy Silk Bandage", 1, true) ~= nil, "and the step's recipe")
      T.ok(text:upper():find("FINISHED", 1, true) ~= nil, "Fishing (300) is under Finished")
      T.ok(text:upper():find("NOT LEARNED", 1, true) ~= nil, "the others are under Not learned")
      T.ok(not text:find("Tailoring", 1, true), "folded: an unlearned profession isn't listed")
      -- folds open
      RG.db.profFold = RG.db.profFold or {}
      RG.db.profFold["#notLearned"] = false; RG.db.profFold["First Aid#route"] = false; RG.db.profFold["First Aid#shop"] = false
      RG.RefreshUINow(); T.step(1)
      text = page(T)
      T.ok(not text:find("This page hit an error", 1, true), "the page draws with everything open")
      T.ok(text:find("Tailoring", 1, true) ~= nil, "opened: the unlearned ones are listed")
      -- the tracker
      RG.SetTrackerView("prof"); RG.RefreshTracker(); T.step(1)
      T.ok(T.trackerFind("Heavy Silk Bandage") ~= nil, "the tracker lists the errands")
      T.ok(T.trackerFind("First Aid") ~= nil, "and the skill bars")
      -- one picked in the setup but not learned yet (Mining): listed with the others, to learn, on the page and the tracker
      RG.db.plan = RG.db.plan or {}; RG.db.plan.Mining = true
      RG.ProfRouteReset(); RG.UIState.profSel, RG.UIState.profOpenNone = "Mining", nil
      RG.ShowTab("prof"); T.step(1)
      text = page(T)
      T.ok(not text:find("This page hit an error", 1, true), "the page draws with Mining planned but not learned")
      T.ok(text:find("Learn Mining", 1, true) ~= nil, "Mining says where to learn it")
      RG.RefreshTracker(); T.step(1)
      T.ok(T.trackerFind("Mining") ~= nil, "and the tracker lists learning it")
      undo()
    end,
  },
}
