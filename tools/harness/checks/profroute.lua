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
    name = "prof-train-cookbook-pin",
    about = "Train Expert Cooking points at Wulan: the train text names the seller after other words (\"the Expert Cookbook from Wulan (Shadowprey Village...)\") and the card and the To do row had no arrow",
    race = "Undead", class = "MAGE", level = 30,
    run = function(T)
      local RG = T.RG
      local pin = RG.TrainerPin("the Expert Cookbook from Wulan (Shadowprey Village, Desolace; skill 125)")
      T.ok(pin and pin[4] == "Wulan", "the Expert Cookbook's seller has a pin (" .. tostring(pin and pin[4]) .. ")")
      local undo = setup(T, { Cooking = { rank = 129, max = 150 } })
      local train
      for _, e in ipairs(RG.ProfErrands("Cooking")) do if e.kind == "train" then train = e end end
      T.ok(train and train.wp and train.wp[4] == "Wulan", "the Train Expert Cooking errand has Wulan's pin (" .. tostring(train and train.wp and train.wp[4]) .. ")")
      undo()
    end,
  },
  {
    name = "prof-artisan-quest-pin",
    about = "Artisan Cooking is Dirge Quikcleave's quest in Gadgetzan: the Train errand points at him and names the quest, not at Zamja (the line names her for the optional breadcrumb); Artisan Fishing points at Nat Pagle",
    race = "Orc", class = "MAGE", level = 45,
    run = function(T)
      local RG = T.RG
      local undo = setup(T, { Cooking = { rank = 225, max = 225 }, Fishing = { rank = 225, max = 225 } })
      local function train(name) for _, e in ipairs(RG.ProfErrands(name)) do if e.kind == "train" then return e end end end
      local ck, fi = train("Cooking"), train("Fishing")
      T.ok(ck and ck.wp and ck.wp[4] == "Dirge Quikcleave", "Train Artisan Cooking has Dirge Quikcleave's pin (" .. tostring(ck and ck.wp and ck.wp[4]) .. ")")
      T.ok(ck and clean(ck.sub):find("Quest Clamlette Surprise", 1, true), "and says it's his quest (" .. clean(ck and ck.sub) .. ")")
      T.ok(fi and fi.wp and fi.wp[4] == "Nat Pagle", "Train Artisan Fishing has Nat Pagle's pin (" .. tostring(fi and fi.wp and fi.wp[4]) .. ")")
      undo()
    end,
  },
  {
    name = "prof-route-not-slow",
    about = "Cooking 225 with Rockscale Cod known and its fish nearly free: the route doesn't make ~77 Rockscale Cod (green to grey) for 5 points when Filet of Redgill is orange there; past 2 crafts a point a recipe counts only when nothing gives the point faster",
    race = "Orc", class = "MAGE", level = 45,
    run = function(T)
      local RG, G = T.RG, T.W.G
      local undo = setup(T, { Cooking = { rank = 225, max = 300 } })
      local now = G.time()
      local function price(id, p) RG.db.prices[id] = { price = p, t = now, seen = now, n = 20 } end
      price(6362, 5); price(13758, 200); price(4603, 300)   -- Raw Rockscale Cod, Raw Redgill, Raw Spotted Yellowtail
      RG.db.recipeBook["Cooking"] = { ["Rockscale Cod"] = { i = 4594, r = {} } }
      RG.ProfRouteReset()
      local r = RG.ProfRoute("Cooking")
      local first, cod
      for _, st in ipairs(r and r.steps or {}) do
        if st.craft and not first then first = st end
        if st.craft == "Rockscale Cod" then cod = st end
      end
      T.ok(first and first.from == 225 and (first.craft == "Filet of Redgill" or first.craft == "Spotted Yellowtail"),
        "from 225 the route makes an orange recipe (" .. tostring(first and first.craft) .. " x" .. tostring(first and first.n) .. ")")
      T.ok(not cod, "and no Rockscale Cod (" .. tostring(cod and cod.n) .. ")")
      undo()
    end,
  },
  {
    name = "prof-view-keeps-arrow",
    about = "following professions on the tracker, walking about town: the leveling route's next stop (worked out in the background) doesn't take the arrow off the place you clicked; back on the Ordered Guide it gets the arrow again",
    race = "Orc", class = "MAGE", level = 20,
    run = function(T)
      local RG = T.RG
      RG.db.arrow, RG.db.autoArrow, RG.db.routeGuide = true, true, true
      RG.SetTrackerView("prof"); T.step(1)
      local mine = { 1454, 57.4, 54.0, "Zamja" }
      RG.ArrowTo(mine); T.step(1)
      RG.AutoPin("test:guide-stop", { 1454, 40.0, 40.0, "the guide's stop" }); T.step(1)
      T.ok(T.near(T.arrow(), mine, 0.5), "the guide's stop didn't move the arrow")
      RG.SetTrackerView("guide"); T.step(1)
      RG.AutoPin("test:guide-stop", { 1454, 40.0, 40.0, "the guide's stop" }); T.step(1)
      T.ok(T.near(T.arrow(), { 1454, 40.0, 40.0 }, 0.5), "back on the Ordered Guide, its stop gets the arrow")
    end,
  },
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
      -- (the professions are in the menu under the page's profession button)
      do
        local st = T.W.G.WaypathFrame.strip
        if st and st:IsShown() and st.pick:IsShown() then st.pick:GetScript("OnClick")(st.pick) end
      end
      T.step(0.2)
      local menu = T.W.G.WaypathProfMenu
      local text = page(T) .. "\n" .. (menu and menu:IsShown() and clean(table.concat(T.W.visibleTexts(menu), "\n")) or "")
      T.ok(not text:find("Mining", 1, true), "the Professions page doesn't offer Mining")
      T.ok(text:find("Leatherworking", 1, true) ~= nil, "it offers Leatherworking to learn")
      if menu then menu:Hide() end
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
      local pickedAlt, other
      for _, a in ipairs(alts) do
        if a.picked then pickedAlt = a elseif not other and not a.greyAt then other = a end
      end
      T.ok(pickedAlt and pickedAlt.name == "Heavy Silk Bandage", "why this recipe: it is listed, picked")
      -- a click on another one makes it the route's for that stretch; a click on the cheapest again forgets the choice
      if other then
        local now = RG.ProfRecipePick("First Aid", first, other.name)
        T.eq(now and now.craft, other.name, "a picked recipe becomes the route's step there")
        T.ok(RG.ProfRecipePicked("First Aid", now), "and is the player's own choice")
        local back = RG.ProfRecipePick("First Aid", now, "Heavy Silk Bandage")
        T.eq(back and back.craft, "Heavy Silk Bandage", "picking the cheapest again puts it back")
        T.ok(not (RG.db.profRecipe and RG.db.profRecipe["First Aid"]), "with no choice kept")
      else
        T.ok(false, "another recipe to pick at 182 (alternatives: " .. #alts .. ")")
      end
      local r0 = RG.ProfRoute("First Aid")
      for _, st in ipairs(r0 and r0.steps or {}) do if st.craft then first = st; break end end
      -- the errands
      local errands = RG.ProfErrands("First Aid")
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
    name = "prof-forever-trainer-recipe",
    about = "Alchemy 161: WoW Forever's Greater Discolored Healing Potion (Apothecary Renferrel teaches it, 15s at 155; tools/profs/forever_trainers.json) is a route recipe, learned from Renferrel, not from an Alchemy trainer; with Murloc Eyes cheap it beats Elixir of Ogre Strength",
    race = "Undead", class = "PRIEST", level = 20,
    run = function(T)
      local RG, G = T.RG, T.W.G
      local undo = setup(T, { Alchemy = { rank = 161, max = 225 } })
      local now = G.time()
      local function price(id, p) RG.db.prices[id] = { price = p, t = now, seen = now, n = 20 } end
      price(3356, 100); price(2449, 30); price(730, 27); price(3372, 40); price(6211, 7000)   -- Kingsblood, Earthroot, Murloc Eye, vial, Ogre Strength's recipe
      RG.ProfRouteReset()
      local learn = RG.RecipeLearn("Greater Discolored Healing Potion", "Alchemy")
      T.eq(learn and learn.how, "trainer", "a trainer teaches it")
      T.eq(learn and learn.who, "Apothecary Renferrel (Silverpine Forest)", "Renferrel, a Horde character's nearest who does")
      T.eq(learn and learn.cost, 1500, "for 15s")
      local r = RG.ProfRoute("Alchemy")
      local dis
      for _, st in ipairs(r and r.steps or {}) do if st.craft == "Greater Discolored Healing Potion" then dis = st end end
      T.ok(dis ~= nil, "the route makes Greater Discolored Healing Potions from 161")
      local learnErr
      for _, e in ipairs(RG.ProfErrands("Alchemy")) do
        if e.kind == "learn" and e.title == "Greater Discolored Healing Potion" then learnErr = e end
      end
      T.ok(learnErr and learnErr.wp and learnErr.wp[4] == "Apothecary Renferrel (Silverpine Forest)", "its Learn errand points at Renferrel ("
        .. tostring(learnErr and learnErr.wp and learnErr.wp[4]) .. ")")
      undo()
    end,
  },
  {
    name = "prof-forever-trainer-recipe-alliance",
    about = "An Alliance alchemist learns the Discolored Healing Potions from Odd Child in Westfall (Renferrel is Horde)",
    race = "Human", class = "MAGE", level = 20,
    run = function(T)
      local RG = T.RG
      local undo = setup(T, { Alchemy = { rank = 161, max = 225 } })
      local learn = RG.RecipeLearn("Greater Discolored Healing Potion", "Alchemy")
      T.eq(learn and learn.who, "Odd Child (Westfall)", "Odd Child teaches it")
      undo()
    end,
  },
  {
    name = "prof-trainer-log",
    about = "TrainerLog.lua: an opened trainer window is kept (not its rank lines); a recipe the data thinks comes from an item (Elixir of Ogre Strength) is then learned from that trainer, and /wp trainers lists what the data lacks (Expert Campfire)",
    race = "Undead", class = "PRIEST", level = 30,
    run = function(T)
      local RG, G = T.RG, T.W.G
      local undo = setup(T, { Alchemy = { rank = 160, max = 225 } })
      local services = {
        { "Journeyman Alchemy", "available", 500, "Alchemy", 50, 10 },
        { "Elixir of Ogre Strength", "available", 1800, "Alchemy", 150, 0 },
        { "Expert Campfire", "unavailable", 2000, "Cooking", 205, 0 },
      }
      local saved = {}
      local function set(k, v) saved[k] = G[k]; G[k] = v end
      set("IsTradeskillTrainer", function() return true end)
      set("GetNumTrainerServices", function() return #services end)
      set("GetTrainerServiceInfo", function(i) return services[i][1], "", services[i][2] end)
      set("GetTrainerServiceCost", function(i) return services[i][3] end)
      set("GetTrainerServiceSkillReq", function(i) return services[i][4], services[i][5], true end)
      set("GetTrainerServiceLevelReq", function(i) return services[i][6] end)
      set("UnitGUID", function(u) if u == "npc" then return "Creature-0-0-0-0-1937-0000000001" end return saved.UnitGUID(u) end)
      set("UnitName", function(u) if u == "npc" then return "Apothecary Renferrel" end return saved.UnitName(u) end)
      local book = G.WaypathDB.trainerLog
      G.WaypathDB.trainerLog = nil
      T.ok(RG.RecipeLearn("Elixir of Ogre Strength", "Alchemy") == nil or RG.RecipeLearn("Elixir of Ogre Strength", "Alchemy").how ~= "trainer",
        "before: Ogre Strength's recipe is an item")
      T.W.fire("TRAINER_SHOW"); T.W.fire("TRAINER_UPDATE"); T.step(1)
      local seen = G.WaypathDB.trainerLog and G.WaypathDB.trainerLog[1937]
      T.ok(seen and seen.r and seen.r["Elixir of Ogre Strength"] and seen.r["Elixir of Ogre Strength"].c == 1800, "the window's recipe and price are kept")
      T.ok(seen and seen.r and not seen.r["Journeyman Alchemy"], "not the rank")
      T.ok(seen and seen.m ~= nil and seen.n == "Apothecary Renferrel", "with the trainer's name and map")
      local learn = RG.RecipeLearn("Elixir of Ogre Strength", "Alchemy")
      T.eq(learn and learn.how, "trainer", "after: learned from the trainer")
      T.eq(learn and learn.cost, 1800, "for the price the window showed")
      local lines = RG.TrainerLogExport()
      local all = table.concat(lines, "\n")
      T.ok(all:find('"name": "Expert Campfire"', 1, true) and all:find('"trainers": [1937]', 1, true), "/wp trainers lists what the data lacks (" .. all .. ")")
      T.ok(not all:find("Greater Discolored", 1, true), "and not what it has a trainer for")
      for k, v in pairs(saved) do G[k] = v end
      G.WaypathDB.trainerLog = book
      undo()
    end,
  },
  {
    name = "prof-page-and-tracker",
    about = "the Professions page has a tab a profession (maxed ones too, the unlearned ones under Learn), shows the open one's step with its parts in one table, a click on a part shows it in the panel, and the tracker's Professions view lists the errands",
    race = "Orc", class = "WARRIOR", level = 36,
    run = function(T)
      local RG = T.RG
      local undo = setup(T, { Fishing = { rank = 300, max = 300 } })
      RG.ShowProf("First Aid"); T.step(1)
      local text = page(T)
      T.ok(not text:find("This page hit an error", 1, true), "the page draws")
      T.ok(text:find("Heavy Silk Bandage", 1, true) ~= nil, "the step's recipe")
      T.ok(text:upper():find("THIS STEP", 1, true) and text:find("Still to buy", 1, true), "the step and its parts are in the panel")
      T.ok(text:find("Shopping list", 1, true) and text:find("Route to 300", 1, true), "its tabs: Route to 300, Shopping list")
      T.ok(not text:find("Tailoring", 1, true), "the unlearned ones aren't listed")
      -- the Learn tab lists them
      RG.UIState.profSel = "#learn"; RG.RefreshUINow(); T.step(1)
      text = page(T)
      T.ok(not text:find("This page hit an error", 1, true), "the Learn tab draws")
      T.ok(text:find("Tailoring", 1, true) ~= nil and text:upper():find("NOT LEARNED", 1, true), "the Learn tab lists the unlearned ones")
      -- a part clicked: the panel shows it
      RG.ShowProf("First Aid"); T.step(1)
      RG.UIState.profPart = tostring(SILK); RG.RefreshUINow(); T.step(1)
      text = page(T)
      T.ok(not text:find("This page hit an error", 1, true), "the page draws with everything open and a part clicked")
      local panel = clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), " | "))
      T.ok(panel:find("Back to First Aid", 1, true) ~= nil, "the panel shows the part, with a way back")
      RG.UIState.profPart = nil
      -- the tracker
      RG.ProfPick("First Aid"); RG.SetTrackerView("prof"); RG.RefreshTracker(); T.step(1)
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
  {
    name = "prof-owned-free",
    about = "materials in your bags are free on the route to 300: its cost drops by what you have, the step says what it uses of yours, and the shopping list buys only the rest",
    race = "Orc", class = "WARRIOR", level = 36,
    run = function(T)
      local RG = T.RG
      local undo = setup(T)
      local r = RG.ProfRoute("First Aid")
      local before = r and r.total
      T.ok(before and before > 0, "First Aid's route costs something with empty bags (" .. tostring(before) .. ")")
      T.eq(r and r.owned, 0, "and uses nothing of yours")
      T.give(SILK, 40)
      RG.ProfRouteReset()
      r = RG.ProfRoute("First Aid")
      local first
      for _, st in ipairs(r and r.steps or {}) do if st.craft then first = st; break end end
      T.ok(r and r.total < before, "with 40 Silk Cloth in the bags it costs less (" .. tostring(before) .. " -> " .. tostring(r and r.total) .. ")")
      T.ok(r and r.owned and r.owned >= 40 * 400 - 1 and r.owned <= 40 * 400 + 1, "by what the 40 silk is worth (" .. tostring(r and r.owned) .. ")")
      T.eq(first and first.craft, "Heavy Silk Bandage", "still Heavy Silk Bandage")
      T.ok(first and (first.owned or 0) > 0, "the step says it uses your silk")
      undo()
    end,
  },
  {
    name = "prof-pick",
    about = "each profession has its own errands (its own Auction House trip, numbered from 1); the tracker works on one profession, picked in the drop-down under its header (one at a time, like Raid Prep), and the card follows it",
    race = "Orc", class = "WARRIOR", level = 36,
    run = function(T)
      local RG, G = T.RG, T.W.G
      local undo = setup(T)
      local fa, bs = RG.ProfErrands("First Aid"), RG.ProfErrands("Blacksmithing")
      T.ok(#fa > 0 and #bs > 0, "First Aid and Blacksmithing each have errands (" .. #fa .. ", " .. #bs .. ")")
      local mixed = false
      for _, e in ipairs(fa) do if e.prof ~= "First Aid" then mixed = true end end
      for _, e in ipairs(bs) do if e.prof ~= "Blacksmithing" then mixed = true end end
      T.ok(not mixed, "every errand belongs to its own profession")
      T.eq(fa[1] and fa[1].n, 1, "First Aid's are numbered from 1")
      T.eq(bs[1] and bs[1].n, 1, "and so are Blacksmithing's")
      -- (Blacksmithing's Make errand: the Auction House line has the same title in both)
      local bsLine
      for _, e in ipairs(bs) do if e.kind == "make" then bsLine = tostring(e.title) end end
      T.ok(bsLine ~= nil, "Blacksmithing has something to make")
      -- pick First Aid
      RG.ProfPick("First Aid"); RG.SetTrackerView("prof"); RG.RefreshTracker(); T.step(1)
      T.eq(RG.ProfPicked(), "First Aid", "First Aid is picked")
      T.ok(T.trackerFind("Profession: First Aid") ~= nil, "the line under the header says so")
      T.ok(T.trackerFind("Heavy Silk Bandage") ~= nil, "the tracker lists First Aid's errands")
      T.ok(T.trackerFind(bsLine) == nil, "and not Blacksmithing's")
      local card = RG.ProfFocus()
      T.ok(card and tostring(card.why):find("First Aid", 1, true), "the card is a First Aid errand (" .. tostring(card and card.why) .. ")")
      -- the drop-down: one choice each, the picked one marked; picking Blacksmithing swaps them
      RG.TrackerProfMenu(G.UIParent); T.step(0.2)
      local menu = clean(table.concat(T.W.visibleTexts(G.WaypathMenu), " | "))
      T.ok(menu:find("Work on which profession?", 1, true) and menu:find("Blacksmithing", 1, true) and menu:find("First Aid", 1, true), "the drop-down lists the professions")
      G.WaypathMenu:Hide()
      RG.ProfPick("Blacksmithing"); T.step(1)
      T.eq(RG.ProfPicked(), "Blacksmithing", "Blacksmithing is picked")
      T.ok(T.trackerFind(bsLine) ~= nil, "its errands are listed")
      T.ok(T.trackerFind("Heavy Silk Bandage") == nil, "First Aid's are gone")
      -- the mode menu has no list of professions to tick
      RG.TrackerModeMenu(G.UIParent); T.step(0.2)
      menu = clean(table.concat(T.W.visibleTexts(G.WaypathMenu), " | "))
      T.ok(not menu:find("First Aid", 1, true), "the mode menu only picks the mode")
      G.WaypathMenu:Hide()
      -- the Professions page lists only the open profession's errands
      RG.ShowProf("First Aid"); T.step(1)
      T.ok(not page(T):find(bsLine, 1, true), "First Aid's page doesn't list Blacksmithing's errands")
      RG.db.profPick = nil
      undo()
    end,
  },
  {
    name = "prof-step-parts",
    about = "the tracker lists a craft step's parts under it, a row each (the pattern, each material) with its price, where to get it and what you have of it; a part in your bags stays, green and Acquired; one in the bank says so and isn't green; bolts are bought ready-made unless making them is 20% cheaper, both ways are listed and a click picks one; the card is the part to get now",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG, G = T.RG, T.W.G
      local undo = setup(T, { Tailoring = { rank = 232, max = 300 } })
      local PATTERN, DUST, THREAD, BOLT = 14485, 11176, 14341, 14048
      RG.db.reagentWay = nil
      local now = G.time()
      for id, p in pairs({ [PATTERN] = 32000, [DUST] = 6500, [RUNECLOTH] = 900 }) do RG.db.prices[id] = { price = p, t = now, seen = now, n = 20 } end
      -- the step: 26 Wizardweave Leggings (6 Bolt of Runecloth, 1 Dream Dust, 1 Rune Thread each), its pattern on the Auction House
      local savedNow, savedCan = RG.ProfNow, RG.CanMake
      RG.CanMake = function(r) return r == "Bolt of Runecloth" or savedCan(r) end
      RG.ProfNow = function(name, skill)
        if name ~= "Tailoring" then return savedNow(name, skill) end
        return { st = { from = 232, to = 257, route = true, learn = { how = "ah", item = PATTERN, cost = 32000 } }, craft = "Wizardweave Leggings",
          left = 26, leftWithMisses = 26, mats = RG.MatsFor("Wizardweave Leggings", 26), skill = 232, P = RG.PROFESSIONS.Tailoring }
      end
      -- a bank: the game counts it when asked to
      local bank = {}
      local savedCount = G.C_Item.GetItemCount
      local function counted(x, withBank) return savedCount(x) + ((withBank and bank[x]) or 0) end
      local rawA, rawB = rawget(G.C_Item, "GetItemCount"), rawget(G, "GetItemCount")
      rawset(G.C_Item, "GetItemCount", counted); rawset(G, "GetItemCount", counted)
      local function redraw() RG.ProfRouteReset(); RG.RefreshTracker(); T.step(1) end
      local function make() for _, e in ipairs(RG.ProfErrands("Tailoring")) do if e.kind == "make" then return e end end end
      local function part(id) for _, p in ipairs(make().parts) do if p.id == id then return p end end end
      RG.ProfPick("Tailoring"); RG.SetTrackerView("prof"); redraw()
      local mk = make()
      T.ok(mk and mk.parts, "the Make step has its parts")
      T.eq(mk and #mk.parts, 4, "four of them: the pattern, the bolts, the dust, the thread")
      T.eq(mk.parts[1].recipe, true, "the pattern first")
      -- bolts aren't for sale: made from cloth, the only way
      local bolt = part(BOLT)
      T.eq(bolt.n, 156, "156 Bolt of Runecloth to get")
      T.ok(bolt.ways and #bolt.ways == 1 and bolt.way == "make", "not on the Auction House: the one way is to make them")
      T.ok(bolt.focus and bolt.focus.id == RUNECLOTH and bolt.focus.n == 780, "which takes 780 Runecloth, to buy")
      T.eq(part(THREAD).kind, "vendor", "the thread comes from a vendor")
      T.ok(tostring(part(THREAD).where):find("Borya, Orgrimmar", 1, true), "Borya in Orgrimmar (" .. tostring(part(THREAD).where) .. ")")
      T.eq(part(THREAD).cost, 26 * 5000, "26 of them at 50s")
      -- on the tracker: one numbered step, a row a part
      T.ok(T.trackerFind("Make  26 Wizardweave Leggings"), "the step: Make 26 Wizardweave Leggings")
      T.ok(T.trackerFind("^%a+: Wizardweave Leggings"), "a row for the pattern")
      T.ok(T.trackerFind("^Buy  ·  Auction House$"), "and under it: buy it at the Auction House (no town)")
      T.ok(T.trackerFind("^Dream Dust$") and T.trackerFind("^0 / 26$"), "a row for the dust: its name, and 0 / 26 on the right")
      T.ok(T.trackerFind("^Buy  26  ·  Auction House$"), "and under it: buy 26")
      T.ok(T.trackerFind("^Rune Thread$") and T.trackerFind("^Buy  26  ·  Borya, Orgrimmar$"), "a row for the thread, bought from Borya")
      T.ok(T.trackerFind("^Bolt of Runecloth$") and T.trackerFind("^0 / 156$"), "a row for the bolts: 0 / 156")
      T.ok(T.trackerFind("Buy  780 Runecloth") and T.trackerFind("Make  156 Bolt of Runecloth"), "and under it how: buy 780 Runecloth, make 156 bolts")
      T.ok(not T.trackerFind("^OR$") and not T.trackerFind("Buy  156 Bolt"), "no buying the bolts: they aren't for sale")
      T.ok(T.trackerFind("0 / 4"), "none of the four yet")
      T.ok(not T.trackerFind("%+%d+ more"), "nothing is hidden behind '+1 more'")
      local card = RG.ProfFocus()
      T.ok(card and card.verb == "Buy" and tostring(card.title):find(": Wizardweave Leggings", 1, true), "the card is the first part to get: the pattern (" .. tostring(card and card.title) .. ")")
      T.ok(card and tostring(card.why):find("Tailoring", 1, true), "for Tailoring")
      -- the dust arrives: its row stays, green
      T.give(DUST, 26); redraw()
      T.eq(part(DUST).state, "have", "26 Dream Dust in the bags: that part is done")
      T.ok(T.trackerFind("^Dream Dust$") and T.trackerFind("^26 / 26$"), "its row stays: Dream Dust, 26 / 26")
      T.ok(not T.trackerFind("^Buy  26  ·  Auction House$"), "with nothing to buy under it")
      T.ok(T.trackerFind("1 / 4"), "one of four")
      -- some thread in the bags, the rest in the bank: enough, but not green
      T.give(THREAD, 10); bank[THREAD] = 16; redraw()
      T.eq(part(THREAD).state, "bank", "10 Rune Thread in the bags and 16 in the bank: nothing to buy, not done either")
      T.ok(T.trackerFind("Take 16 out of the bank"), "under it: take 16 out of the bank")
      T.ok(T.trackerFind("1 / 4"), "still one of four")
      bank[THREAD] = nil; T.give(THREAD, 16); redraw()
      T.eq(part(THREAD).state, "have", "all 26 in the bags: done")
      -- 57 bolts in the bank: 99 to get, and the row says what you have
      bank[BOLT] = 57; redraw()
      bolt = part(BOLT)
      T.eq(bolt.n, 99, "57 of the 156 bolts in the bank: 99 to get")
      T.ok(T.trackerFind("^57 / 156$"), "the row says what you have: 57 / 156")
      T.eq(bolt.focus and bolt.focus.n, 495, "495 Runecloth for them")
      -- bolts on the Auction House at 50s, the cloth for one 45s: making them isn't 20% cheaper, so buy them
      RG.db.prices[BOLT] = { price = 5000, t = now, seen = now, n = 20 }; redraw()
      bolt = part(BOLT)
      T.ok(#bolt.ways == 2, "two ways now: buy them, or make them")
      T.eq(bolt.best, "buy", "10% cheaper to make: Waypath+ says buy them")
      T.eq(bolt.way, "buy", "and that's the way that's on")
      T.eq(bolt.cost, 99 * 5000, "99 bolts at 50s")
      T.ok(T.trackerFind("^Buy  99 Bolt of Runecloth"), "the tracker lists buying the 99 bolts")
      T.ok(T.trackerFind("^OR$"), "OR")
      T.ok(T.trackerFind("^Buy  495 Runecloth%s+Make  99 Bolt of Runecloth$"), "buying 495 Runecloth and making the 99")
      local mats = RG.MatsFor("Wizardweave Leggings", 26)
      local viaCloth = false
      for _, m in ipairs(mats) do if m.via then viaCloth = true end end
      T.ok(not viaCloth, "the materials list buys the bolts: no cloth on it")
      -- the player says make them anyway
      RG.ReagentPick(BOLT, "make", bolt.best); redraw()
      bolt = part(BOLT)
      T.eq(bolt.way, "make", "picked: make them")
      T.eq(bolt.best, "buy", "Waypath+'s own pick is still to buy")
      T.eq(bolt.cost, 495 * 900, "the cloth for them")
      RG.ReagentPick(BOLT, "buy", bolt.best); redraw()
      T.eq(RG.db.reagentWay[BOLT], nil, "picking Waypath+'s own way keeps no choice")
      -- bolts at 60s: the cloth is 25% cheaper, so make them
      RG.db.prices[BOLT] = { price = 6000, t = now, seen = now, n = 20 }; redraw()
      bolt = part(BOLT)
      T.eq(bolt.best, "make", "25% cheaper to make: make them")
      T.eq(bolt.way, "make", "and that's the way that's on")
      -- some of the cloth in the bags: buy the rest
      T.give(RUNECLOTH, 400); redraw()
      T.eq(part(BOLT).focus.n, 95, "400 of 495 Runecloth: 95 to buy")
      T.ok(T.trackerFind("Buy  95 Runecloth"), "and the row says so")
      bank[BOLT] = nil; RG.db.prices[BOLT] = nil
      -- the pattern bought: use it
      T.give(PATTERN, 1); redraw()
      T.eq(part(PATTERN).state, "use", "the pattern in the bags: use it")
      card = RG.ProfFocus()
      T.eq(card and card.verb, "Use", "the card says so")
      RG.ProfNow, RG.CanMake = savedNow, savedCan
      rawset(G.C_Item, "GetItemCount", rawA); rawset(G, "GetItemCount", rawB)
      RG.db.profPick = nil
      undo()
    end,
  },
  {
    name = "prof-recipe-used",
    about = "a recipe item used (Nature Protection Potion's, bought from Alchemist Pestlezugg) is learned without opening the Alchemy window: the tracker went back to telling you to buy it. One learned earlier is found by asking the game",
    race = "Undead", class = "MAGE", level = 31,
    run = function(T)
      local RG, G = T.RG, T.W.G
      local NPP, ITEM, SPELL = "Nature Protection Potion", 6057, 7259
      local undo = setup(T, { Alchemy = { rank = 197, max = 225 } })
      local savedNow, savedCol = RG.ProfNow, RG.db.recipeCol
      -- (as WoW Forever's client leaves it: colours read, no profession name, so no book)
      RG.db.recipeCol = { ["Healing Potion"] = { c = "easy", at = 197 } }
      RG.db.profPick = "Alchemy"
      RG.ProfNow = function(name, ...)
        if name ~= "Alchemy" then return savedNow(name, ...) end
        return { idx = 1, st = { from = 197, to = 225, craft = NPP, n = 32 }, skill = 197, max = 225, craft = NPP, left = 32,
          leftWithMisses = 32, mats = RG.MatsFor(NPP, 32), known = RG.RecipeKnown(NPP, "Alchemy") }
      end
      local function redraw() RG.ProfRouteReset(); RG.SetTrackerView("prof"); T.step(1) end
      local function recipe()
        for _, e in ipairs(RG.ProfErrands("Alchemy")) do for _, p in ipairs(e.parts or {}) do if p.recipe then return p end end end
      end
      redraw()
      T.eq(recipe() and recipe().state, "get", "not known: get the recipe")
      T.give(ITEM, 1); redraw()
      T.eq(recipe() and recipe().state, "use", "in the bags: use it")
      T.give(ITEM, -1)
      T.W.fire("NEW_RECIPE_LEARNED", SPELL); T.step(1)
      T.eq(RG.RecipeKnown(NPP, "Alchemy"), true, "used: it's known")
      T.eq(recipe() and recipe().state, "have", "and ticked, not to buy again")
      T.ok(RG.RecipeColour(NPP, "Alchemy") ~= nil, "its colour comes from the tables until the window is read")
      -- learned while Waypath+ wasn't listening: the game is asked
      RG.db.recipeCol[NPP] = nil
      local savedKnown = G.IsPlayerSpell
      rawset(G, "IsPlayerSpell", function(id) return id == SPELL end)
      T.W.fire("LEARNED_SPELL_IN_SKILL_LINE", 1); T.step(1)
      T.eq(RG.RecipeKnown(NPP, "Alchemy"), true, "the game says you know it")
      T.ok(RG.RecipeKnown("Greater Nature Protection Potion", "Alchemy") ~= true, "and one it doesn't know stays unknown")
      rawset(G, "IsPlayerSpell", savedKnown)
      RG.ProfNow, RG.db.recipeCol, RG.db.profPick = savedNow, savedCol, nil
      undo()
    end,
  },
  {
    name = "prof-working-overtime",
    about = "Working Overtime (the Legacy perk, 4% a rank, multiplied) is read from the Legacy tree: at 5/5 a yellow or green craft gives a point 1.2 times as often, so the route takes fewer crafts",
    race = "Orc", class = "WARRIOR", level = 36,
    run = function(T)
      local RG, W = T.RG, T.W
      local undo = setup(T)
      T.eq(RG.WorkingOvertime(), 0, "no ranks: 0")
      T.eq(RG.SkillUpChance(200, 230, 215), 0.5, "halfway from yellow to grey: 50%")
      local function crafts()
        local r = RG.ProfRoute("First Aid")
        local n = 0
        for _, st in ipairs(r and r.steps or {}) do n = n + (st.n or 0) end
        return n
      end
      local before = crafts()
      W.legacy[1225451] = 5; T.W.fire("TRAIT_CONFIG_UPDATED"); T.step(0.2)
      T.eq(RG.WorkingOvertime(), 5, "5/5 read from the tree")
      T.ok(math.abs(RG.SkillUpChance(200, 230, 215) - 0.6) < 1e-9, "50% becomes 60%")
      T.eq(RG.SkillUpChance(200, 230, 204), 1, "a chance of 87% is certain")
      T.eq(RG.SkillUpChance(200, 230, 190), 1, "orange stays certain")
      T.eq(RG.SkillUpChance(200, 230, 230), 0, "grey stays nothing")
      local after = crafts()
      T.ok(after < before, "the route to 300 takes fewer crafts (" .. before .. " -> " .. after .. ")")
      W.legacy[1225451] = 0; T.W.fire("TRAIT_CONFIG_UPDATED"); T.step(0.2)
      T.eq(RG.WorkingOvertime(), 0, "refunded: 0 again")
      undo()
    end,
  },
  {
    name = "tracker-no-level-bar-at-60",
    about = "at max level the tracker has no level bar at the bottom (Level 60 · 0%, max level)",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG, G = T.RG, T.W.G
      RG.RefreshTracker(); T.step(1)
      local tr = G.WaypathTracker
      T.ok(tr ~= nil, "the tracker is there")
      T.ok(tr and tr.lvl and not tr.lvl:IsShown(), "no Level 60 line")
      T.ok(tr and tr.xpBox and not tr.xpBox:IsShown(), "no XP bar")
      T.eq(RG.TrackerFootH(), 6, "and the tracker ends under its last line")
    end,
  },
  {
    name = "prof-page-every-tab",
    about = "the Professions page, each profession picked in turn and then Learn: no page error, and the route bar's texts are all font strings (a texture handed to the font call was 'UI.lua:175: attempt to call a nil value', 2026-12-05)",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      RG.db.errors = {}
      RG.ShowTab("prof"); T.step(1)
      local bad = {}
      local function look(what)
        local e = RG.db.errors and RG.db.errors[1]
        if e then bad[#bad + 1] = what .. ": " .. tostring(e.msg or e[1] or e); RG.db.errors = {} end
        for _, r in pairs(RG.UIKit.rows) do
          local c = rawget(r, "ctl") and r.ctl.profbar
          for _, f in ipairs(c and c.items or {}) do
            -- (the fake client lets a texture take text; the game has no such method)
            if f:GetObjectType() == "Texture" and f:IsShown() and (f:GetText() or "") ~= "" then bad[#bad + 1] = what .. ": text on a texture (" .. f:GetText() .. ")" end
          end
        end
      end
      for _, name in ipairs(RG.ProfPage.ORDER) do
        RG.UIState.profSel, RG.UIState.profPart = name, nil
        RG.RefreshUINow(); T.step(0.2); look(name)
      end
      RG.UIState.profSel = "#learn"; RG.RefreshUINow(); T.step(0.2); look("Learn")
      T.ok(#bad == 0, "every tab draws (" .. table.concat(bad, "; ") .. ")")
    end,
  },
  {
    name = "prof-page-tabs",
    about = "the Professions page's strip (the window's own, under the top bar): the profession is a button that opens a menu of them all (Learn last); its own tabs beside it (a crafting one: Route to 300, Shopping list, its step in the panel; at 300 Worth making / Upgrades / Camp, Cooking's Fish to cook, Fishing's Gear and Catches); a step clicked in Route to 300 shows why that recipe in the panel",
    race = "Orc", class = "WARRIOR", level = 36,
    run = function(T)
      local RG = T.RG
      local undo = setup(T, { Fishing = { rank = 300, max = 300 }, Cooking = { rank = 300, max = 300 } })
      local s = RG.UIState
      s.profSub = {}
      RG.ShowProf("First Aid"); T.step(1)
      local strip = T.W.G.WaypathFrame.strip
      T.ok(strip and strip:IsShown() and strip.pick:IsShown() and clean(strip.pick.t:GetText()) == "First Aid", "the strip under the top bar has the profession's button")
      local function subBtn(label)
        for _, b in ipairs(strip and strip.tabs or {}) do if b:IsShown() and clean(b.t:GetText()) == label then return b end end
      end
      T.ok(subBtn("Route to 300") and subBtn("Shopping list") and not subBtn("Now"), "First Aid's tabs beside it, with no Now")
      T.ok((subBtn("Route to 300"):GetLeft() or 0) > (strip.pick:GetRight() or 9999), "on the same line, after the button")
      T.ok(page(T):find("Heavy Silk Bandage", 1, true) and page(T):upper():find("THIS STEP", 1, true), "the panel shows the step")
      -- the menu
      strip.pick:GetScript("OnClick")(strip.pick); T.step(0.2)
      local menu = T.W.G.WaypathProfMenu
      T.ok(menu and menu:IsShown(), "a click on it opens the menu")
      local mtext = menu and clean(table.concat(T.W.visibleTexts(menu), " | ")) or ""
      T.ok(mtext:find("Fishing", 1, true) and mtext:find("Maxed", 1, true) and mtext:find("Learn", 1, true), "listing the maxed ones and Learn (" .. mtext .. ")")
      -- the page redrawing under it (a skill point while you cook, 2026-12-05: it closed the menu every cast)
      -- (the strip is the window's now, not a row of the list: a redraw doesn't hide it)
      RG.RefreshUINow(); T.step(0.2)
      T.ok(menu and menu:IsShown(), "the page redrawing leaves the menu open")
      RG.ShowTab("route"); T.step(0.3)
      T.ok(not menu:IsShown(), "another page closes it")
      RG.ShowProf("First Aid"); T.step(0.5)
      strip.pick:GetScript("OnClick")(strip.pick); T.step(0.2)
      local fishRow
      for _, b in ipairs(menu and menu.rows or {}) do if b:IsShown() and clean(b.name:GetText()) == "Fishing" then fishRow = b end end
      if fishRow then fishRow:GetScript("OnClick")(fishRow); T.step(0.5) end
      T.ok(s.profSel == "Fishing" and not menu:IsShown(), "a row picks that profession and closes the menu")
      T.ok(subBtn("Gear") and subBtn("Catches") and not subBtn("Route to 300"), "maxed Fishing: Now, Gear, Catches, no route")
      RG.ShowProf("Cooking"); T.step(0.5)
      T.ok(subBtn("Fish to cook") and subBtn("Camp") and not subBtn("Now"), "maxed Cooking: Fish to cook and Camp")
      subBtn("Camp"):GetScript("OnClick")(subBtn("Camp")); T.step(0.5)
      T.ok(s.profSub.Cooking == "camp" and page(T):find("Camp buffs", 1, true), "its Camp tab shows the camp")
      -- Route to 300, and a step clicked
      RG.ShowProf("First Aid"); T.step(0.5)
      subBtn("Route to 300"):GetScript("OnClick")(subBtn("Route to 300")); T.step(0.5)
      T.ok(page(T):upper():find("COSTS YOU", 1, true) and page(T):upper():find("SKILL ", 1, true), "Route to 300 shows the route, a step a line")
      local stepRow
      for _, r in pairs(RG.UIKit.rows) do
        local c = r:IsShown() and rawget(r, "ctl") and r.ctl.entry
        local b = c and c:IsShown() and c.items[1]
        if b and b.fn and clean(table.concat(T.W.visibleTexts(r), " ")):find("Heavy Silk Bandage", 1, true) then stepRow = b end
      end
      T.ok(stepRow, "the step's row takes a click")
      if stepRow then stepRow:GetScript("OnClick")(stepRow, "LeftButton"); T.step(0.5) end
      local panel = clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), " | "))
      T.ok(s.profStep and panel:find("Back to First Aid", 1, true) and panel:find("Sells back", 1, true), "the panel shows the step, with a way back")
      subBtn("Shopping list"):GetScript("OnClick")(subBtn("Shopping list")); T.step(0.5)
      T.ok(not s.profStep, "another tab puts the step away")
      T.ok(not page(T):find("This page hit an error", 1, true), "every tab draws")
      s.profSub = {}
      undo()
    end,
  },
  {
    name = "prof-route-kept",
    about = "The route is kept between Auction House visits: Engineering 75 said Make 15 Coarse Blasting Powder, a visit moved prices a tenth and it said Make 31 Coarse Dynamite; three points of the same recipe did it too (the user, 2026-12-18). Kept until the step is done, a recipe can't be had, or another way saves a fifth; Re-plan works it out again",
    race = "Orc", class = "MAGE", level = 30,
    run = function(T)
      local RG, G = T.RG, T.W.G
      local undo = setup(T, { Engineering = { rank = 75, max = 150 } })
      local now = G.time()
      local P = { [2835] = 15, [2840] = 60, [2589] = 40, [2836] = 60, [2841] = 250, [2592] = 120, [2838] = 150, [2842] = 300,
        [3576] = 250, [2770] = 20, [2771] = 60, [2772] = 150, [774] = 100, [818] = 200, [1210] = 300, [4306] = 300, [2318] = 40,
        [2319] = 120, [4234] = 300, [3575] = 600, [2457] = 200 }
      local function prices(f) for id, p in pairs(P) do RG.db.prices[id] = { price = math.floor(p * f(id)), t = now, seen = now, n = 20 } end end
      local function rank(n) RG.Professions = function() return { Engineering = { rank = n, max = 150 } } end end
      local function first()
        for _, st in ipairs((RG.ProfRoute("Engineering") or {}).steps or {}) do if st.craft then return st end end
      end
      local function txt(st) return st and (st.from .. "-" .. st.to .. " " .. st.craft .. " x" .. st.n) or "none" end
      prices(function() return 1 end); RG.ProfRouteReset()
      local a = first()
      T.ok(a and RG.db.profLock and RG.db.profLock.Engineering, "the route is kept (" .. txt(a) .. ")")
      -- a visit to the Auction House: a third of the prices 10% up, a third 8% down
      prices(function(id) return (id % 3 == 0 and 1.1) or (id % 3 == 1 and 0.92) or 1 end); RG.ProfRouteReset()
      local b = first()
      T.ok(a and b and b.craft == a.craft and b.to == a.to and b.n == a.n, "new prices a tenth off don't change the step (" .. txt(b) .. ")")
      -- three points made: the same recipe, fewer to make
      rank(78); RG.ProfRouteReset()
      local c = first()
      T.ok(a and c and c.craft == a.craft and c.from == 78 and c.to == a.to and c.n < a.n, "three points on, the same recipe with fewer to make (" .. txt(c) .. ")")
      -- (and what the route would be afresh, from there)
      local lock = RG.db.profLock.Engineering
      RG.db.profLock.Engineering = nil; RG.ProfRouteReset()
      local fresh = first()
      RG.db.profLock.Engineering = lock; RG.ProfRouteReset()
      -- the kept recipe's first material forty times dearer: another way saves far more than a fifth, but the step you're
      -- on stays (you may have bought its materials already: the user, 2026-12-20); Re-plan takes the cheaper way
      prices(function() return 1 end)
      local saved = RG.MatUnitCost
      RG.MatUnitCost = function(id, ...) local u, src = saved(id, ...); if a and id == RG.Recipe(a.craft).r[1][1] and u then return u * 40, src end return u, src end
      RG.ProfRouteReset()
      local d = first()
      local keptNow = RG.db.profLock.Engineering
      RG.db.profLock.Engineering = nil; RG.ProfRouteReset()
      local d2 = first()
      RG.db.profLock.Engineering = keptNow; RG.ProfRouteReset()
      RG.MatUnitCost = saved
      T.ok(a and d and d2 and d.craft == a.craft and d.to == a.to and d2.craft ~= a.craft, "a much cheaper way doesn't move the step you're on (" .. txt(d) .. "; afresh " .. txt(d2) .. ")")
      -- the step done: worked out afresh from there
      prices(function() return 1 end)
      rank(a and a.to or 89); RG.ProfRouteReset()
      local e = first()
      T.ok(e and e.from == (a and a.to) and RG.db.profLock.Engineering.stepTo == e.to, "the step done, the next one is kept from there (" .. txt(e) .. ")")
      -- Re-plan
      RG.ProfReplan("Engineering")
      T.ok(not RG.db.profLock.Engineering, "Re-plan lets the kept route go")
      T.ok(fresh, "(afresh from 78: " .. txt(fresh) .. ")")
      undo()
    end,
  },
  {
    name = "prof-route-step-stays",
    about = "Alchemy 161, told to make 42 Greater Discolored Healing Potion and its materials bought: an Auction House visit later it said Make 16 Elixir of Lesser Agility, because a drop recipe further on (Magic Resistance Potion, 236) was no longer listed and the whole route was worked out again with the herbs still in the mailbox (the user, 2026-12-20). A later recipe gone re-plans only past the step; the step's own recipe gone re-plans it all",
    race = "Undead", class = "MAGE", level = 22,
    run = function(T)
      local RG, G = T.RG, T.W.G
      local undo = setup(T, { Alchemy = { rank = 161, max = 225 } })
      local now = G.time()
      local P = { [2447] = 20, [765] = 15, [2449] = 40, [2450] = 80, [785] = 60, [2453] = 90, [2452] = 70, [3820] = 60, [3821] = 150,
        [3355] = 50, [3357] = 200, [3356] = 130, [3818] = 120, [3369] = 80, [3358] = 200, [3819] = 250, [6370] = 100, [6371] = 300,
        [8831] = 300, [8836] = 300, [8838] = 300, [8839] = 400, [8845] = 500, [8846] = 400, [8925] = 500, [13466] = 900, [3372] = 40,
        [730] = 2000 }   -- (Murloc Eyes dear: afresh, the route doesn't make Greater Discolored Healing Potions)
      for id, p in pairs(P) do RG.db.prices[id] = { price = p, t = now, seen = now, n = 20 } end
      RG.db.profLock = {}
      RG.ProfRouteReset()
      local function first()
        for _, st in ipairs((RG.ProfRoute("Alchemy") or {}).steps or {}) do if st.craft then return st end end
      end
      local function txt(st) return st and (st.from .. "-" .. st.to .. " " .. st.craft .. " x" .. st.n) or "none" end
      local GDHP = "Greater Discolored Healing Potion"
      local fresh = first()
      T.ok(fresh and fresh.craft ~= GDHP, "afresh, another recipe (" .. txt(fresh) .. ")")
      -- the kept route: the potions to 195, and a drop recipe at 236 that isn't on the Auction House any more
      local function keptRoute()
        RG.db.profLock = { Alchemy = { stepTo = 195, segs = { { a = 161, b = 195, craft = GDHP }, { a = 195, b = 236, craft = "Elixir of Fortitude" },
          { a = 236, b = 240, craft = "Magic Resistance Potion" } } } }
        RG.ProfRouteReset()
      end
      keptRoute()
      local a = first()
      local L = RG.db.profLock.Alchemy
      local mrp = false
      for _, s in ipairs(L and L.segs or {}) do if s.craft == "Magic Resistance Potion" then mrp = true end end
      T.ok(a and a.craft == GDHP and a.from == 161 and a.to == 195 and a.n == 42, "a later recipe gone, the step stays (" .. txt(a) .. ")")
      T.ok(L and L.stepTo == 195 and L.segs[1].craft == GDHP and not mrp, "and the rest is kept afresh, without it (" .. tostring(L and L.segs[2] and L.segs[2].craft) .. ")")
      -- the step's own recipe can't be had: worked out afresh, all of it
      local only = RG.RECIPE_TRAINERS[GDHP]
      RG.RECIPE_TRAINERS[GDHP] = {}
      keptRoute()
      local b = first()
      RG.RECIPE_TRAINERS[GDHP] = only
      T.ok(b and b.craft ~= GDHP and RG.db.profLock.Alchemy and RG.db.profLock.Alchemy.segs[1].craft == b.craft, "the step's recipe gone, the route is worked out again (" .. txt(b) .. ")")
      RG.db.profLock = {}
      undo()
    end,
  },
  {
    name = "prof-route-no-slow-greens",
    about = "Greens at a 35-40% chance were picked over orange or yellow ones for a few coppers (the user, 2026-12-18): no point of the route takes more than 2 crafts while another recipe there gives it in fewer",
    race = "Orc", class = "MAGE", level = 30,
    run = function(T)
      local RG, G = T.RG, T.W.G
      local undo = setup(T, { Alchemy = { rank = 1, max = 300 }, Engineering = { rank = 1, max = 300 } })
      local now = G.time()
      local P = { [2835] = 15, [2840] = 60, [2589] = 40, [2836] = 60, [2841] = 250, [2592] = 120, [2838] = 150, [2842] = 300,
        [3576] = 250, [2770] = 20, [2771] = 60, [2772] = 150, [774] = 100, [818] = 200, [1210] = 300, [4306] = 300, [2318] = 40,
        [2319] = 120, [4234] = 300, [3575] = 600, [2457] = 200,
        [2447] = 20, [765] = 15, [2449] = 40, [2450] = 80, [785] = 60, [2453] = 90, [2452] = 70, [3820] = 60, [3821] = 150,
        [3355] = 150, [3357] = 200, [3356] = 300, [3818] = 120, [3369] = 80, [3358] = 200, [3819] = 250, [6370] = 100, [6371] = 300 }
      for id, p in pairs(P) do RG.db.prices[id] = { price = p, t = now, seen = now, n = 20 } end
      RG.ProfRouteReset()
      for _, prof in ipairs({ "Engineering", "Alchemy" }) do
        local r = RG.ProfRoute(prof)
        local bad = {}
        for _, st in ipairs(r and r.steps or {}) do
          if st.route and st.craft and st.colour then
            for s = st.from, st.to - 1 do
              local p = RG.SkillUpChance(st.colour[1], st.colour[2], s)
              if p < 0.5 - 1e-9 then
                -- was there a recipe in the route's candidates that gave this point in fewer crafts?
                for _, c in ipairs(r.cands) do
                  if s >= c.l and s < c.g and RG.SkillUpChance(c.y, c.g, s) > p + 1e-9 then bad[#bad + 1] = st.craft .. " at " .. s; break end
                end
              end
            end
          end
        end
        T.ok(r and #bad == 0, prof .. ": no slow green while a faster recipe is there (" .. (bad[1] or "none") .. ")")
      end
      undo()
    end,
  },
}
