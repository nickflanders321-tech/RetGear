-- Waypath+ profession routes: the cheapest way from your skill to 300, worked out from every recipe you could make,
-- and the errands that get you there (learn a recipe, buy the materials, make them, train the next rank), for the
-- Professions page and the tracker alike.
--
-- What a recipe costs at a skill: its materials (each bought where it's cheapest, see RG.MatBuy), less what a vendor
-- pays for what it makes, divided by the chance of a point (orange: every craft; yellow to grey: (grey - skill) /
-- (grey - yellow), the game's own rule). Learning it costs the trainer's fee, the vendor's price for the recipe, or
-- the recipe's price on the Auction House; one that only drops (or comes from a quest) counts only when it's listed
-- there. The route is the cheapest run of recipes from your skill to 300 (a dynamic programme over the skill points:
-- staying on a recipe costs its points, switching to another adds its learning cost once).
-- With no Auction House prices yet, the hand-written plan in Professions/<Name>.lua is the route, as before.
local _, RG = ...
local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY
local floor, max, min, huge = math.floor, math.max, math.min, math.huge

-- the professions whose route this works out (gathering and fishing keep their hand-written plans)
local CRAFTING = { Alchemy = true, Blacksmithing = true, Enchanting = true, Engineering = true, Leatherworking = true,
  Tailoring = true, Cooking = true, ["First Aid"] = true }
RG.CRAFTING_PROFS = CRAFTING

local function now() return (time and time()) or 0 end
local function level() return (UnitLevel and UnitLevel("player")) or 1 end
local function faction() return ((UnitFactionGroup and UnitFactionGroup("player")) or ""):sub(1, 1) end
-- a place for your faction ("AH": both)
local function forMe(f) return not f or f == "AH" or f == "" or f == faction() end
RG.ForMyFaction = forMe
local function playerMap() return C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") or nil end

-- the nearest of a list of spots { map, x, y, label, faction, ... } (yours only; the first when nothing says how far)
local function nearest(list, filter)
  local here = playerMap()
  local c, px, py
  if RG.PlayerWorld then c, px, py = RG.PlayerWorld() end
  local best, bestD, first
  for _, w in ipairs(list or {}) do
    if forMe(w[5]) and (not filter or filter(w)) then
      first = first or w
      local d
      if w[1] == here then d = -1 end
      if not d and c and RG.ToWorld then
        local c2, x, y = RG.ToWorld(w[1], w[2], w[3])
        if c2 == c and x and px then d = math.sqrt((x - px) ^ 2 + (y - py) ^ 2) end
      end
      if d and (not bestD or d < bestD) then best, bestD = w, d end
    end
  end
  return best or first
end
RG.NearestSpot = nearest
local function plainName(s) return (tostring(s or ""):gsub(" <[^>]*>", "")) end
local function wpOf(w) return w and { w[1], w[2], w[3], plainName(w[4]) } or nil end
--- Money with the game's coins (as the tooltips show it), without the small change: gold and silver once it's a gold
--- or more, gold alone past 100 gold, silver alone under a gold, copper only under a silver
local COIN = "|TInterface\\MoneyFrame\\UI-%sIcon:12:12:0:0|t"
function RG.MoneyShort(c)
  if not c then return "" end
  c = floor(c + 0.5)
  if c >= 1000000 then c = floor(c / 10000 + 0.5) * 10000
  elseif c >= 100 then c = floor(c / 100 + 0.5) * 100 end
  local g, s, cp = floor(c / 10000), floor((c % 10000) / 100), c % 100
  local out = {}
  if g > 0 then out[#out + 1] = g .. " " .. COIN:format("Gold") end
  if s > 0 and c < 1000000 then out[#out + 1] = s .. " " .. COIN:format("Silver") end
  if (cp > 0 and g == 0) or c == 0 then out[#out + 1] = cp .. " " .. COIN:format("Copper") end
  return table.concat(out, " ")
end
--- A gain or a loss: "+" and green for a gain, "-" and red for a loss
function RG.MoneySigned(c)
  if not c then return "" end
  if c >= 0.5 then return "|cff7dc98a+" .. RG.MoneyShort(c) .. "|r" end
  if c <= -0.5 then return "|cffff6060-" .. RG.MoneyShort(-c) .. "|r" end
  return RG.MoneyShort(0)
end

-- ---------------------------------------------------------------------------
-- Prices: where to buy a material, and how old what we know is
-- ---------------------------------------------------------------------------
-- the Auction House's price for one, when one is known (nil for things that never go there)
local function ahPrice(id)
  if not (RG.Price and RG.db and RG.db.prices) then return nil end
  local p = RG.Price(id)
  return p and p > 0 and p or nil
end
-- a vendor of yours that sells it, and whether one stands in the town you're in
local function myVendors(id)
  local list = RG.MAT_VENDORS and RG.MAT_VENDORS[id]
  if not list then return nil, false end
  local here, mine, inTown = playerMap(), nil, false
  for _, w in ipairs(list) do
    if forMe(w[5]) then
      mine = mine or w
      if here and w[1] == here then inTown = true; mine = w end
    end
  end
  return mine, inTown
end
--- Where to buy one: the Auction House when it's cheaper than the vendor, or when the vendor isn't in the town you're
--- in and the Auction House costs at most 10% more (not worth the trip); the vendor otherwise.
--- Returns the price each, "ah" or "vendor", and the vendor's spot (or nil).
function RG.MatBuy(id)
  local info = RG.MAT_INFO and RG.MAT_INFO[id]
  local vend = info and info[2] == "vendor" and info.p or nil
  local spot, inTown
  if vend then
    spot, inTown = myVendors(id)
    -- (a vendor material with no vendor of yours on the list: still sold to you somewhere, as it always was)
    if not spot and RG.MAT_VENDORS and RG.MAT_VENDORS[id] then
      local anyMine = false
      for _, w in ipairs(RG.MAT_VENDORS[id]) do if forMe(w[5]) then anyMine = true end end
      if not anyMine then vend = nil end
    end
  end
  local ah = ahPrice(id)
  if vend and ah then
    if ah < vend then return ah, "ah", spot end
    if ah <= vend * 1.10 and not inTown then return ah, "ah", spot end
    return vend, "vendor", spot
  end
  if vend then return vend, "vendor", spot end
  if ah then return ah, "ah" end
  return nil
end

-- When the prices were last checked at the Auction House (a scan, or a visit), and how long ago that was.
local AH_SEEN = CreateFrame("Frame")
-- (and a new recipe, skill or price list: the routes are worked out again)
for _, e in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "TRADE_SKILL_SHOW", "CRAFT_SHOW", "SKILL_LINES_CHANGED", "LEARNED_SPELL_IN_TAB", "PLAYER_LEVEL_UP" }) do
  pcall(AH_SEEN.RegisterEvent, AH_SEEN, e)
end
AH_SEEN:SetScript("OnEvent", function(_, ev)
  if not RG.db then return end
  if ev == "AUCTION_HOUSE_SHOW" then RG.db.ahVisit = now() end
  if RG.ProfRouteReset then RG.ProfRouteReset() end
end)
--- seconds since prices were last checked, or nil when there are none
function RG.PricesAge()
  if not (RG.HasPrices and RG.HasPrices()) then return nil end
  local t = max(RG.db.lastFullScan or 0, RG.db.ahVisit or 0)
  if t == 0 then return 24 * 3600 * 30 end
  return max(0, now() - t)
end
RG.PRICES_STALE = 24 * 3600   -- older than a day: the cheapest picks may be off
function RG.PricesStale()
  local a = RG.PricesAge()
  return a == nil or a > RG.PRICES_STALE
end
function RG.PricesAgeText()
  local a = RG.PricesAge()
  if not a then return "No Auction House prices yet" end
  if a < 3600 then return "Prices checked " .. max(1, floor(a / 60)) .. " min ago" end
  if a < 86400 then return "Prices checked " .. floor(a / 3600) .. " h ago" end
  local d = floor(a / 86400)
  return "Prices are " .. d .. (d == 1 and " day old" or " days old")
end
--- the nearest Auction House of yours: a waypoint
function RG.NearestAH()
  local w = nearest(RG.AUCTIONEERS)
  return w and { w[1], w[2], w[3], "Auction House (" .. tostring(w[4]) .. ")" } or nil
end
-- an auction house in the town you're in
local function ahHere()
  local here = playerMap()
  for _, a in ipairs(RG.AUCTIONEERS or {}) do if a[1] == here and forMe(a[5]) then return true end end
  return false
end
RG.AHHere = ahHere

-- ---------------------------------------------------------------------------
-- Learning a recipe: how, where and for how much
-- ---------------------------------------------------------------------------
--- { how = "known" | "trainer" | "vendor" | "ah" | "auto", cost, wp, who, lim, item } or nil when you can't get it now
--- (a drop or quest recipe that isn't on the Auction House; a trainer who wants a higher level)
function RG.RecipeLearn(recipe, prof)
  local rec = RG.RECIPES and RG.RECIPES[recipe]
  local known = RG.RecipeKnown and RG.RecipeKnown(recipe, prof)
  if known == true then return { how = "known", cost = 0 } end
  -- (a recipe the data thinks comes from an item, but a trainer you've opened teaches it: TrainerLog.lua)
  local seen = not (rec and rec.t) and RG.TrainersSeen and RG.TrainersSeen(recipe)
  if seen then
    local spot = nearest(seen)
    if spot and (spot.lvl or 0) <= level() then
      return { how = "trainer", cost = spot.cost or 0, wp = wpOf(spot), who = plainName(spot[4]), unsure = known == nil }
    end
  end
  if rec and rec.t then
    if (rec.tl or 0) > level() then return nil end
    -- (a WoW Forever recipe only its own trainers teach, Apothecary Renferrel's potions: one of them, or none of yours)
    local only = RG.RECIPE_TRAINERS and RG.RECIPE_TRAINERS[recipe]
    if only then
      local spot = nearest(only)
      if not spot then return nil end
      return { how = "trainer", cost = rec.t, wp = wpOf(spot), who = plainName(spot[4]), unsure = known == nil }
    end
    local spot = nearest(RG.PROF_TRAINER_SPOTS and RG.PROF_TRAINER_SPOTS[prof], function(w) return (w[6] or 0) >= (rec.l or 0) end)
    return { how = "trainer", cost = rec.t, wp = wpOf(spot), who = spot and plainName(spot[4]), unsure = known == nil }
  end
  local src = RG.RecipeSource and RG.RecipeSource(recipe)
  if src then
    local ah = src.item and ahPrice(src.item)
    if src.how == "Vendor" and src.best then
      local cost = src.price or 0
      -- (on the Auction House for less than the vendor wants: buy it there)
      if ah and ah < cost and src.item then return { how = "ah", cost = ah, item = src.item, unsure = known == nil } end
      return { how = "vendor", cost = cost, wp = wpOf(src.best), who = plainName(src.best[4]), lim = src.lim, item = src.item, unsure = known == nil }
    end
    -- a drop or a quest reward: only when it's listed on the Auction House (seen there lately)
    local p = src.item and RG.db and RG.db.prices and RG.db.prices[src.item]
    if ah and p and not p.none and now() - (p.seen or p.t or 0) < 3 * 86400 then
      return { how = "ah", cost = ah, item = src.item, unsure = known == nil }
    end
    return nil
  end
  -- nothing teaches it from an item or a trainer list: you learn it with the profession
  return { how = "auto", cost = 0 }
end

-- ---------------------------------------------------------------------------
-- The route
-- ---------------------------------------------------------------------------
-- (the game's chance of a point, with Working Overtime: ProfPlus.lua)
local function chance(y, g, s) return RG.SkillUpChance(y, g, s) end
-- the recipes of a profession, by name (cached once: the generated data doesn't change)
local byProf
local function recipesOf(prof)
  if not byProf then
    byProf = {}
    for nm, r in pairs(RG.RECIPES or {}) do
      if r.p and r.c then byProf[r.p] = byProf[r.p] or {}; table.insert(byProf[r.p], nm) end
    end
    for _, l in pairs(byProf) do table.sort(l) end
  end
  return byProf[prof] or {}
end
-- what one craft costs and brings back: materials (nil when one has no price), what it sells for at a vendor
local function craftCost(nm)
  local rec = RG.Recipe(nm)
  if not (rec and rec.r) then return nil end
  local cost = 0
  for _, r in ipairs(rec.r) do
    local u = RG.MatUnitCost and RG.MatUnitCost(r[1])
    if not u then return nil end
    cost = cost + u * r[2]
  end
  local g = RG.RECIPES[nm] or {}
  local each = g.v or (RG.SellBack and RG.SellBack(g.i or rec.i)) or 0
  return cost, each * max(1, rec.y or g.y or 1)
end
RG.ProfCraftCost = craftCost

-- Materials you own (bags and bank) are free: the route spends them first.
local function own(id) return (RG.MatCount and RG.MatCount(id)) or 0 end
-- a reagent's price each and how many you have of it, counting what you hold of what it's made from (a bolt you make:
-- your bolts, and your cloth as bolts)
local function stockOf(id)
  local u, src = RG.MatUnitCost and RG.MatUnitCost(id)
  if not u then return nil end
  local have = own(id)
  if src == "make" then
    local info = RG.MAT_INFO and RG.MAT_INFO[id]
    local rec = info and RG.Recipe(info[1])
    if rec and rec.r and #rec.r > 0 then
      local runs
      for _, r in ipairs(rec.r) do local k = floor(own(r[1]) / max(1, r[2])); runs = runs and min(runs, k) or k end
      have = have + (runs or 0) * max(1, rec.y or 1)
    end
  end
  return u, have
end
-- what the materials of x crafts cost to buy, past what you own (x may be a fraction: crafts expected)
local function matsCost(c, x)
  local sum = 0
  for _, m in ipairs(c.mats) do
    local short = m[2] * x - m[3]
    if short > 0 then sum = sum + m[1] * short end
  end
  return sum
end
-- the net cost of d more crafts after x0 in a run (never below nothing), plus a copper a craft so that of two free
-- ones the one with fewer crafts wins
local function stretch(c, x0, d, useOwned)
  if not (useOwned and c.owns) then return (c.per + 1) * d end
  return max(0, matsCost(c, x0 + d) - matsCost(c, x0) - c.back * d) + d
end
-- what n crafts of a recipe take from what you own (stock: the counts left, shared along the route) and what the rest
-- costs to buy; a reagent you make (a bolt) comes from your cloth first
local function spend(id, n, stock, depth)
  if stock[id] == nil then stock[id] = own(id) end
  local use = min(stock[id], n)
  stock[id] = stock[id] - use
  local short = n - use
  if short <= 0 then return 0 end
  local u, src = RG.MatUnitCost(id)
  if src == "make" and depth < 2 then
    local info = RG.MAT_INFO and RG.MAT_INFO[id]
    local rec = info and RG.Recipe(info[1])
    if rec and rec.r and #rec.r > 0 then
      local runs = math.ceil(short / max(1, rec.y or 1))
      local sum = 0
      for _, r in ipairs(rec.r) do sum = sum + spend(r[1], r[2] * runs, stock, depth + 1) end
      return sum
    end
  end
  return (u or 0) * short
end

-- the candidates at a profession: { name, l, y, g, learn (cost), how, per (net copper per craft), cost, back,
-- mats = { { price each, count a craft, owned }, ... }, owns (you have some of its materials) }
-- Recipes with a cooldown of days (Mooncloth's 4 days, the transmutes' 1 to 2): one craft a few days apart can't level
-- a profession, so the route never picks them (a route of 122 Mooncloth turned up on 2026-12-05)
local function onCooldown(nm) return nm == "Mooncloth" or nm:find("^Transmute") ~= nil end
RG.ProfCooldownRecipe = onCooldown
local function candidates(prof)
  local out = {}
  local lvl = level()
  for _, nm in ipairs(recipesOf(prof)) do
    local g = not onCooldown(nm) and RG.RECIPES[nm]
    if g then
      local y, gr = RG.RecipeThreshold and RG.RecipeThreshold(nm, "medium"), RG.RecipeThreshold and RG.RecipeThreshold(nm, "trivial")
      y, gr = y or g.c[1], gr or g.c[2]
      local l = g.l or 1
      if gr and gr > l and (not g.tl or g.tl <= lvl + 60) then
        local learn = RG.RecipeLearn(nm, prof)
        if learn then
          local cost, back = craftCost(nm)
          if cost then
            -- (a craft that pays for itself counts as nearly free, not as a reason to make more of them)
            local per = max(0, cost - back)
            local mats, owns = {}, false
            for _, r in ipairs(RG.Recipe(nm).r) do
              local u, have = stockOf(r[1])
              mats[#mats + 1] = { u or 0, r[2], have or 0 }
              if (have or 0) > 0 then owns = true end
            end
            out[#out + 1] = { name = nm, l = l, y = y, g = gr, learn = learn.cost or 0, how = learn, per = per, cost = cost, back = back, mats = mats, owns = owns }
          end
        end
      end
    end
  end
  return out
end

-- the cheapest run of recipes from skill `from` to `to`: { { c = candidate, a = from, b = to, crafts }, ... }, and
-- how far it got (a skill where nothing you can get gives points ends it early). useOwned: what you own is free to
-- each recipe (each one sees all of it: the route that comes out is priced again with what's really left)
-- picks: the player's own recipe for a stretch ({ { a, b, craft }, ... }, RG.ProfRecipePick): where one covers a skill
-- and still gives points there, it's the only recipe tried
-- crafts a point: past this a recipe is too slow while another gives the point in fewer (the user's rule; 3 until
-- 2026-12-18, when greens at a 35-40% chance were picked over a few coppers: 2 keeps only the top of green)
local SLOW = 2
RG.PROF_SLOW_CRAFTS = SLOW
local function solve(cands, from, to, useOwned, picks)
  local best = { [from] = 0 }
  local backR, backA = {}, {}
  -- per candidate: the open run's cost, where it started, the skill it reached, and the crafts given to it so far (in
  -- any run: what you own goes to a recipe once, not again each time a run of it starts afresh)
  local oc, os, oa, on = {}, {}, {}, {}
  local reached = from
  for s = from, to - 1 do
    local b = best[s]
    if not b then break end
    local bestNext, bi
    local only
    for _, pk in ipairs(picks or {}) do
      if s >= pk.a and s < pk.b then
        for i = 1, #cands do
          local c = cands[i]
          if c.name == pk.craft and s >= c.l and s < c.g and chance(c.y, c.g, s) > 0 then only = pk.craft end
        end
      end
    end
    -- time counts, not only gold: a point that takes more than SLOW crafts is left out while another recipe gives it in
    -- fewer (77 Rockscale Cod, green to grey for 5 points, beat 5 orange Filet of Redgill by a few coppers, 2026-12-05);
    -- where every recipe is that slow, only the fastest
    local fastest = huge
    for i = 1, #cands do
      local c = cands[i]
      if s >= c.l and s < c.g and (not only or c.name == only) then
        local p = chance(c.y, c.g, s)
        if p > 0 and 1 / p < fastest then fastest = 1 / p end
      end
    end
    local limit = max(SLOW, fastest) + 1e-9
    for i = 1, #cands do
      local c = cands[i]
      if s >= c.l and s < c.g and (not only or c.name == only) then
        local p = chance(c.y, c.g, s)
        if p > 0 and 1 / p <= limit then
          -- one point here: the expected crafts (1 / chance) at their net cost, what you own used first
          local d = 1 / p
          local x0 = on[i] or 0
          local more = stretch(c, x0, d, useOwned)
          local fresh = b + c.learn + more
          local cont = (oa[i] == s) and (oc[i] + more) or nil
          if cont and cont <= fresh then oc[i] = cont
          else oc[i], os[i] = fresh, s end
          on[i], oa[i] = x0 + d, s + 1
          if not bestNext or oc[i] < bestNext then bestNext, bi = oc[i], i end
        end
      end
    end
    if not bestNext then break end
    best[s + 1], backR[s + 1], backA[s + 1] = bestNext, bi, os[bi]
    reached = s + 1
  end
  local segs = {}
  local s = reached
  while s > from do
    local i, a = backR[s], backA[s]
    if not i then break end
    local c = cands[i]
    local crafts = 0
    for t = a, s - 1 do crafts = crafts + 1 / chance(c.y, c.g, t) end
    table.insert(segs, 1, { c = c, a = a, b = s, crafts = math.ceil(crafts - 0.05) })
    s = a
  end
  return segs, reached, best[reached]
end

-- the rank a train step of the plan brings (Journeyman at 50 lets you reach 150, and so on)
local function rankCapAfter(skill) return (skill < 75 and 150) or (skill < 150 and 225) or 300 end

-- ---------------------------------------------------------------------------
-- The kept route. Worked out afresh every time, the route jumped about: an Auction House visit moves a few prices by
-- a tenth, two recipes a few coppers apart swap, and "Make 15" became "Make 42" the moment the Auction House closed;
-- three points of the same recipe could do it too, at the same prices (the user, leveling Engineering and Alchemy,
-- 2026-12-18). So the route is worked out once and kept (RG.db.profLock[name] = { segs = { { a, b, craft }, ... },
-- stepTo }): the same recipes over the same stretches, the counts going down as you craft.
-- The step you're on (up to stepTo) stays until it's done: only Re-plan, a recipe you pick, or its own recipe no longer
-- to be had changes it. The rest of the route, past the step, is worked out again when one of its recipes can't be had
-- any more or another way costs at least a fifth less than it (and 50 silver). Re-planning the step itself for those
-- threw away what you'd bought for it: "Make 42 Greater Discolored Healing Potion" became "Make 16 Elixir of Lesser
-- Agility" after the Auction House visit that bought its herbs, when a drop recipe at skill 236 was no longer listed
-- and the herbs were still in the mailbox (the user, 2026-12-20).
-- ---------------------------------------------------------------------------
RG.PROF_REPLAN_SAVES, RG.PROF_REPLAN_MIN = 0.20, 5000
local function locks()
  if not RG.db then return nil end
  RG.db.profLock = RG.db.profLock or {}
  return RG.db.profLock
end
-- the kept recipes as picks, then your own picks (the later pick wins a skill in solve)
local function withLock(picks, lock)
  local out = {}
  for _, s in ipairs(lock.segs) do out[#out + 1] = s end
  for _, s in ipairs(picks or {}) do out[#out + 1] = s end
  return out
end
-- the kept step alone (the kept stretches up to stepTo), and whether the kept route goes on past it
local function headOf(lock)
  local segs, tail = {}, false
  for _, s in ipairs(lock.segs) do
    if s.a < lock.stepTo then segs[#segs + 1] = { a = s.a, b = min(s.b, lock.stepTo), craft = s.craft } end
    if s.b > lock.stepTo then tail = true end
  end
  return { segs = segs, stepTo = lock.stepTo }, tail
end
-- the kept route of a profession from `skill`: nil once its step is done; just the step when the rest is no longer
-- worth following (and `true`: the rest is to be kept afresh)
local function lockFor(name, cands, skill, picks)
  local L = locks()
  local lock = L and L[name]
  if type(lock) ~= "table" or type(lock.segs) ~= "table" or type(lock.stepTo) ~= "number" then return nil end
  if skill >= lock.stepTo then L[name] = nil; return nil end
  local head, tail = headOf(lock)
  if tail then
    local _, lr, lc = solve(cands, skill, 300, false, withLock(picks, lock))
    local _, fr, fc = solve(cands, skill, 300, false, withLock(picks, head))
    if fr > lr or (fr == lr and fc and lc and lc - fc >= max(RG.PROF_REPLAN_MIN, fc * RG.PROF_REPLAN_SAVES)) then
      L[name] = head
      return head, true
    end
  end
  return lock
end
-- does the route still make the kept recipe at every skill the kept route had it (up to where the route gets)?
local function followsLock(r, lock, skill)
  local at = {}
  for _, st in ipairs(r.steps) do
    if st.route and st.craft then for s = st.from, st.to - 1 do at[s] = st.craft end end
  end
  for _, sg in ipairs(lock.segs) do
    for s = max(sg.a, skill), min(sg.b, r.reached) - 1 do
      if at[s] and at[s] ~= sg.craft then return false end
    end
  end
  return true
end
local function keepLock(name, r)
  local L = locks()
  if not L then return end
  local segs, stepTo = {}, nil
  for _, st in ipairs(r.steps) do
    if st.route and st.craft then
      segs[#segs + 1] = { a = st.from, b = st.to, craft = st.craft }
      stepTo = stepTo or st.to
    end
  end
  L[name] = #segs > 0 and { segs = segs, stepTo = stepTo } or nil
end

local cache = {}
function RG.ProfRouteReset() cache = {} end
--- Work a profession's route out afresh (the page's Re-plan button; a recipe you pick)
function RG.ProfReplan(name)
  local L = locks()
  if L and name then L[name] = nil end
  RG.ProfRouteReset()
  if RG.Touch then RG.Touch() end
  if RG.RefreshTracker then RG.RefreshTracker() end
end
--- The route for a profession from `skill` (your skill if left out): { steps = { plan-shaped steps }, from, to,
--- reached, total (copper), back, cands } or nil (not a crafting profession, or no prices yet).
--- Each craft step: { from, to, craft = recipe, n = crafts, cost = materials, back, learn = RG.RecipeLearn's,
--- route = true }; train steps come from the hand-written plan.
function RG.ProfRoute(name, skill)
  if not CRAFTING[name] then return nil end
  local P = RG.PROFESSIONS and RG.PROFESSIONS[name]
  if not P or not (RG.HasPrices and RG.HasPrices()) or not RG.RECIPES then return nil end
  local k = RG.Professions and RG.Professions()[name]
  skill = math.max(1, skill or (k and k.rank) or 1)
  local key = name .. "|" .. skill .. "|" .. level()
  local t = (GetTime and GetTime()) or 0
  local hit = cache[key]
  if hit and t - hit.t < 30 then return hit.r end
  local cands = candidates(name)
  local function build(segs, reached)
    if #segs == 0 then return nil end
    local steps, total, back = {}, 0, 0
    -- the plan's train steps still ahead of you, at their skill
    local trains = {}
    local maxNow = k and k.max or 0
    for _, st in ipairs(P.plan or {}) do
      if st.train and rankCapAfter(st.from) > maxNow and st.from >= skill - 25 then trains[#trains + 1] = st end
    end
    -- a run that crosses a rank's cap (75, 150, 225) is cut there, so the rank to train stands between its parts
    local cut = {}
    for _, sg in ipairs(segs) do
      local a = sg.a
      for _, capAt in ipairs({ 75, 150, 225 }) do
        if a < capAt and sg.b > capAt and capAt > maxNow - 1 then
          local n = 0
          for t = a, capAt - 1 do n = n + 1 / chance(sg.c.y, sg.c.g, t) end
          cut[#cut + 1] = { c = sg.c, a = a, b = capAt, crafts = math.ceil(n - 0.05) }
          a = capAt
        end
      end
      local n = 0
      for t = a, sg.b - 1 do n = n + 1 / chance(sg.c.y, sg.c.g, t) end
      cut[#cut + 1] = { c = sg.c, a = a, b = sg.b, crafts = math.ceil(n - 0.05), cont = a ~= sg.a }
    end
    segs = cut
    local ti = 1
    local stock, ownedAll = {}, 0   -- what you own, used up step by step: it's free
    for _, sg in ipairs(segs) do
      while trains[ti] and trains[ti].from <= sg.a do steps[#steps + 1] = trains[ti]; ti = ti + 1 end
      local cost = 0
      for _, x in ipairs(RG.Recipe(sg.c.name).r) do cost = cost + spend(x[1], x[2] * sg.crafts, stock, 0) end
      local owned = max(0, sg.c.cost * sg.crafts - cost)
      local bk = sg.c.back * sg.crafts
      local learn = (not sg.cont) and sg.c.how or { how = "known", cost = 0 }   -- (learned in the part before the cut)
      local rec = RG.Recipe(sg.c.name)
      local mats = {}
      for _, x in ipairs(rec and rec.r or {}) do mats[#mats + 1] = x[2] .. " " .. ((RG.MatName and RG.MatName(x[1])) or ("item " .. x[1])) end
      steps[#steps + 1] = { from = sg.a, to = sg.b, craft = sg.c.name, n = sg.crafts, cost = floor(cost + 0.5), owned = floor(owned + 0.5), back = floor(bk + 0.5), learn = learn,
        learnCost = learn and learn.how ~= "known" and learn.how ~= "auto" and (learn.cost or 0) or 0, route = true,
        mats = table.concat(mats, ", ") .. " each", colour = { sg.c.y, sg.c.g } }
      total = total + cost + steps[#steps].learnCost
      back = back + bk
      ownedAll = ownedAll + owned
    end
    while trains[ti] do steps[#steps + 1] = trains[ti]; ti = ti + 1 end
    -- past where the recipes you can get run out: the hand-written plan
    if reached < 300 then
      for _, st in ipairs(P.plan or {}) do
        if not st.train and st.to > reached then
          local cp = {}
          for kk, v in pairs(st) do cp[kk] = v end
          cp.from = max(st.from, reached)
          steps[#steps + 1] = cp
        end
      end
    end
    return { steps = steps, from = skill, to = 300, reached = reached, total = floor(total + 0.5), back = floor(back + 0.5), owned = floor(ownedAll + 0.5), cands = cands }
  end
  -- the cheapest at market prices, and (when you own some of the materials) the cheapest with them free: each priced
  -- with what you really have, used up step by step, and the one that costs you less is the route
  local picks = RG.db and RG.db.profRecipe and RG.db.profRecipe[name]
  -- The route from where you are is kept (lockFor): its step is followed until it's done; the rest until one of its
  -- recipes can't be had or the best way now saves a fifth of it. Priced at market both ways, so what's in your bags
  -- doesn't move it.
  local mine = k and skill == (k.rank or 1)
  local lock, relock
  if mine then lock, relock = lockFor(name, cands, skill, picks) end
  local use = lock and withLock(picks, lock) or picks
  local function route()
    local r = build(solve(cands, skill, 300, false, use))
    local owns = false
    for _, c in ipairs(cands) do if c.owns then owns = true; break end end
    if owns then
      local r2 = build(solve(cands, skill, 300, true, use))
      if r2 and (not r or r2.reached > r.reached or (r2.reached == r.reached and r2.total - r2.back < r.total - r.back)) then r = r2 end
    end
    return r
  end
  local r = route()
  -- (a kept recipe that's no longer followed, one you can't get now: past the step, the rest is worked out afresh; the
  -- step's own, all of it)
  if lock and r and not followsLock(r, lock, skill) then
    local head = headOf(lock)
    if #head.segs > 0 and followsLock(r, head, skill) then
      lock, relock = head, true
      locks()[name] = head
    else
      lock = nil
    end
    use = lock and withLock(picks, lock) or picks
    r = route()
  end
  if mine and (relock or not lock) and r then keepLock(name, r) end
  cache[key] = { t = t, r = r }
  return r
end

-- The plan everything else reads (ProfNow, the shopping list, the tracker): the route when there is one.
local basePlan = RG.ProfPlan
function RG.ProfPlan(P)
  local r = P and P.name and RG.ProfRoute(P.name)
  if r then return r.steps end
  return basePlan(P)
end

--- Why the step's recipe: the others you could make at the step's skill, each alone over the same stretch (or until
--- it goes grey). { { name, cost (learn + materials - what it sells back), greyAt, picked }, ... } cheapest first.
function RG.ProfStepAlternatives(name, st)
  local r = RG.ProfRoute(name)
  if not (r and st and st.route) then return {} end
  local out = {}
  for _, c in ipairs(r.cands) do
    if st.from >= c.l and st.from < c.g then
      local to = min(st.to, c.g)
      local cost = c.learn
      local crafts = 0
      for s = st.from, to - 1 do
        local p = chance(c.y, c.g, s)
        if p > 0 then cost = cost + stretch(c, crafts, 1 / p, true) - 1 / p; crafts = crafts + 1 / p end
      end
      -- (one that can't reach the end of the stretch: what the rest would cost at the picked one's rate)
      out[#out + 1] = { name = c.name, cost = floor(cost + 0.5), crafts = math.ceil(crafts), greyAt = c.g < st.to and c.g or nil, picked = c.name == st.craft,
        perPoint = cost / max(1, to - st.from), learn = c.how }
    end
  end
  -- (cheapest first, whichever is picked: a click on one doesn't move it)
  table.sort(out, function(a, b) if a.perPoint ~= b.perPoint then return a.perPoint < b.perPoint end return a.name < b.name end)
  return out
end

--- The player's own recipe for a route step's stretch (a click under "Alternative recipes"): the route is worked out again
--- with it there. Picking the one the route would choose anyway keeps no choice, so it follows the prices again.
--- Returns the new route's step that covers the stretch's start.
function RG.ProfRecipePick(name, st, craft)
  if not (RG.db and name and st and craft) then return nil end
  RG.db.profRecipe = RG.db.profRecipe or {}
  local k = RG.Professions and RG.Professions()[name]
  local rank = k and k.rank or 0
  local keep = {}
  for _, pk in ipairs(RG.db.profRecipe[name] or {}) do
    if pk.b > rank and (pk.b <= st.from or pk.a >= st.to) then keep[#keep + 1] = pk end
  end
  local function stepAt(r)
    for _, s2 in ipairs(r and r.steps or {}) do
      if s2.route and s2.from <= st.from and s2.to > st.from then return s2 end
    end
  end
  -- what the route picks with no choice for this stretch
  -- (a pick works the route out afresh: the kept one goes)
  RG.db.profRecipe[name] = #keep > 0 and keep or nil
  RG.ProfReplan(name)
  local auto = stepAt(RG.ProfRoute(name))
  if not (auto and auto.craft == craft) then
    keep[#keep + 1] = { a = st.from, b = st.to, craft = craft }
    RG.db.profRecipe[name] = keep
    RG.ProfReplan(name)
  end
  if RG.Touch then RG.Touch() end
  if RG.RefreshTracker then RG.RefreshTracker() end
  return stepAt(RG.ProfRoute(name))
end
--- Is a step's recipe the player's own choice (not the cheapest)?
function RG.ProfRecipePicked(name, st)
  for _, pk in ipairs(st and RG.db and RG.db.profRecipe and RG.db.profRecipe[name] or {}) do
    if pk.craft == st.craft and pk.a < st.to and pk.b > st.from then return true end
  end
  return false
end

--- What it costs to take a profession you haven't learned from 1 to 300, or nil (no prices, not a crafting one).
function RG.ProfCostTo300(name)
  local r = RG.ProfRoute(name, 1)
  if not r or r.reached < 300 then return nil end
  return max(0, r.total - r.back)
end

-- ---------------------------------------------------------------------------
-- Errands: what to do next, in order, across your professions
-- ---------------------------------------------------------------------------
local ORDER = { "Mining", "Herbalism", "Skinning", "Blacksmithing", "Engineering", "Alchemy", "Leatherworking", "Tailoring", "Enchanting", "Cooking", "Fishing", "First Aid" }
local RANK_OF = { { 50, "Journeyman", "journeyman", 10, 75 }, { 125, "Expert", "expert", 20, 150 }, { 200, "Artisan", "artisan", 35, 225 } }
local function trainText(P)
  return (RG.PLAYER_FACTION == "Alliance" and P.trainA) or P.train or {}
end
--- Where to learn a profession: the nearest trainer of yours (WoW Forever's junior trainers in the starting zones
--- too), else the plan's own line. Returns a waypoint and its words ("Kagil, Durotar").
function RG.ProfLearnSpot(name)
  local w = nearest(RG.PROF_TRAINER_SPOTS and RG.PROF_TRAINER_SPOTS[name])
  if w then
    local wp = wpOf(w)
    return wp, (tostring(w[4]):gsub(" %((.-)%)$", ", %1"))
  end
  local P = RG.PROFESSIONS and RG.PROFESSIONS[name] or {}
  local T = trainText(P)
  local start = T.start and T.start[RG.RACE_LETTER]
  local pin = RG.TrainerPin and RG.TrainerPin(start or T.apprentice)
  return pin, pin and pin[4] or start or T.apprentice
end
--- The skill a rank is trained at, from the profession's own plan (First Aid's Artisan is at 225, not 200)
function RG.ProfRankAt(P, key, default)
  for _, st in ipairs(P and P.plan or {}) do
    if st.train and tostring(st.train):lower():find("^" .. key) then return st.from end
  end
  return default
end
--- The professions you can pick: the ones you have (finished ones too) and the ones you plan to learn, in order.
function RG.ProfPickable()
  local out = {}
  local known = RG.Professions and RG.Professions() or {}
  for _, name in ipairs(ORDER) do
    if RG.PROFESSIONS and RG.PROFESSIONS[name] and (known[name] or (RG.Plans and RG.Plans(name))) then out[#out + 1] = name end
  end
  return out
end

--- One profession's errands, in the order to do them: { { verb, title, sub, cost (copper), wp, prof, n,
--- kind = "ah"|"vendor"|"learn"|"train"|"make"|"gather", items = { { id, n, name } }, tip }, ... }.
--- Each profession has its own list, numbered from 1 (the Auction House and vendors aren't shared between them).
--- With no name: the profession the tracker works on (RG.ProfPicked).
local buildFor
local errMemo, errAt = nil, -10
function RG.ProfErrands(prof)
  local t = (GetTime and GetTime()) or 0
  if not errMemo or t - errAt >= 2 then
    errMemo, errAt = {}, t
    if RG.Professions and RG.ProfNow then
      local known = RG.Professions()
      for _, name in ipairs(ORDER) do
        local ok, list = pcall(buildFor, name, known)
        if ok then errMemo[name] = list elseif RG.RecordError then RG.RecordError("ProfErrands " .. name .. ": " .. tostring(list)) end
      end
    end
  end
  if prof then return errMemo[prof] or {} end
  local picked = RG.ProfPicked()
  return picked and errMemo[picked] or {}
end

-- The profession the tracker works on, one at a time (the drop-down under its header, like Raid Prep's): the one you
-- picked while you still have or plan it; else the first with something to do; else the first you have.
function RG.ProfPicked()
  local list = RG.ProfPickable()
  local p = RG.db and RG.db.profPick
  for _, name in ipairs(list) do if name == p then return p end end
  for _, name in ipairs(list) do if #RG.ProfErrands(name) > 0 then return name end end
  return list[1]
end
function RG.ProfPick(name)
  if not RG.db then return end
  RG.db.profPick = name
  -- (one the setup said not to guide comes back when you pick it here)
  if RG.db.profIgnore and RG.db.profIgnore[name] and RG.IgnoreProfession then RG.IgnoreProfession(name, false) end
  RG.ProfRouteReset()
  if RG.RefreshTracker then RG.RefreshTracker() end
  if RG.RefreshUI then RG.RefreshUI() end
end
local resetRoutes = RG.ProfRouteReset
function RG.ProfRouteReset() resetRoutes(); errMemo = nil end

-- The parts of a craft step, for the tracker (it lists them under the step): the recipe when you still have to get it,
-- then every material in the recipe's order. A part stays on the list once you have it.
-- { name, id, need, have (bags and bank), bags, recipe,
--   state = "have" (all of it in your bags: green) | "bank" (enough, with `bank` of them still in the bank) |
--           "use" (the recipe is in your bags, not learned yet) | "get" (n more to buy, gather, learn or make),
--   verb, kind = "ah" | "vendor" | "learn" | "gather" | "make", where, wp, cost, unpriced, unsure, tip }
-- A reagent you could make yourself (bolts, bars) lists its ways under it: ways = { { key = "buy" | "make", cost,
-- where, wp, subs (what making it takes: parts of their own) } }, way (the one that's on: RG.ReagentPlan), best (the
-- one Waypath+ picks), focus (making it: the material to get now, when one is missing).
local function bagCount(id) return (RG.ItemCount and RG.ItemCount(id)) or 0 end
local function placeName(s) return (plainName(s):gsub(" %((.-)%)$", ", %1")) end
local function ahWhere() return "Auction House" end   -- (the town goes without saying: the arrow points at the nearest)
local GATHER_VERB = { Mining = "Mine", Herbalism = "Pick", Fishing = "Fish", Skinning = "Skin" }
local wasUnlearned = {}   -- recipes this session listed as still to learn: once learned they stay on the list, green
-- a material: how much of it you have and where, and where to get the rest
local function matPart(id, name, need, haveAll)
  local bags = bagCount(id)
  local have = math.max(haveAll or 0, bags)
  local p = { id = id, name = name, need = need, have = have, bags = bags }
  if bags >= need then p.state = "have"
  elseif have >= need then p.state, p.bank = "bank", need - bags
  else
    p.state, p.n = "get", need - have
    local gatherer = RG.GatheredBy and RG.GatheredBy(id)
    if gatherer then
      local pl = RG.MatPlaces and RG.MatPlaces(id, 1)[1]
      p.verb, p.kind, p.wp, p.where = GATHER_VERB[gatherer] or "Gather", "gather", pl and pl.wp, pl and pl.sub
    else
      local unit, src, spot = RG.MatBuy(id)
      if src == "vendor" and spot then
        p.verb, p.kind, p.wp, p.where = "Buy", "vendor", wpOf(spot), placeName(spot[4])
      else
        p.verb, p.kind, p.wp, p.unpriced = "Buy", "ah", RG.NearestAH(), not unit
        p.where = ahWhere(p.wp)
      end
      p.cost = unit and unit * p.n or nil
    end
  end
  return p
end
local function stepParts(name, nowS, learn)
  local parts = {}
  local craft = nowS.craft
  local key = name .. "|" .. tostring(craft)
  if learn and learn.how ~= "known" and learn.how ~= "auto" and nowS.known ~= true then
    wasUnlearned[key] = true
    local p = { recipe = true, id = learn.item, need = 1, unsure = learn.unsure,
      name = (learn.item and RG.ItemName(learn.item)) or (learn.how == "trainer" and craft or ("Recipe: " .. craft)) }
    local bags = learn.item and bagCount(learn.item) or 0
    if bags > 0 then p.state, p.verb, p.where = "use", "Use", "It's in your bags"
    elseif learn.item and own(learn.item) > 0 then p.state, p.bank = "bank", 1
    else
      p.state, p.cost = "get", learn.cost
      if learn.how == "ah" then
        p.verb, p.kind, p.wp = "Buy", "ah", RG.NearestAH()
        p.where = ahWhere(p.wp)
      elseif learn.how == "vendor" then
        p.verb, p.kind, p.wp, p.where = "Buy", "vendor", learn.wp, learn.who and placeName(learn.who) or "a vendor"
        if learn.lim then p.tip = "Limited stock: it may be sold out." end
      else
        p.verb, p.kind, p.wp, p.where = "Learn", "learn", learn.wp, learn.who and placeName(learn.who) or ("a " .. name .. " trainer")
      end
    end
    parts[#parts + 1] = p
  elseif wasUnlearned[key] then
    parts[#parts + 1] = { recipe = true, name = craft, need = 1, state = "have", done = "Learned" }
  end
  -- what to get first: the recipe in your bags, the Auction House when you're standing in its town, then the Auction
  -- House, a trainer, the vendors, what you gather, the bank, and last what you make from the rest
  local here = ahHere()
  local function rank(p)
    if p.state == "have" then return nil end
    if p.state == "use" then return 1 end
    if p.state == "bank" then return 7 end
    if p.kind == "ah" then return here and 2 or 3 end
    return (p.kind == "learn" and 4) or (p.kind == "vendor" and 5) or (p.kind == "gather" and 6) or 8
  end
  for _, e in ipairs(nowS.mats or {}) do
    -- (what a reagent you make is made from is listed with the reagent, not as a part of its own)
    if not e.via then
      local p = matPart(e.id, e.name, e.need, e.have)
      if p.state == "get" and e.way and e.subs then
        local make = { key = "make", cost = e.makeCost, subs = {} }
        for _, s in ipairs(e.subs) do
          local sp = matPart(s.id, (RG.MatName and RG.MatName(s.id)) or ("item " .. s.id), s.need, s.have)
          sp.rank = rank(sp)
          make.subs[#make.subs + 1] = sp
          -- the one to get now
          if sp.rank and (not make.focus or sp.rank < make.focus.rank) then make.focus = sp end
        end
        p.ways = {}
        if e.buyCost then p.ways[1] = { key = "buy", cost = e.buyCost, where = p.where, wp = p.wp, kind = p.kind } end
        p.ways[#p.ways + 1] = make
        p.way, p.best = e.way, e.best
        if e.way == "make" then
          p.focus, p.cost, p.unpriced = make.focus, e.makeCost, nil
          if not make.focus then p.verb, p.kind, p.wp, p.where = "Make", "make", nil, nil end
        else
          p.cost = e.buyCost
        end
      end
      parts[#parts + 1] = p
    end
  end
  local todo, toBuy = {}, 0
  for i, p in ipairs(parts) do
    p.i, p.rank = i, rank(p.focus or p)
    if p.rank then todo[#todo + 1] = p end
    if p.state == "get" and p.cost then toBuy = toBuy + p.cost end
  end
  table.sort(todo, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end return a.i < b.i end)
  return parts, todo, toBuy
end

buildFor = function(name, known)
  local out = {}
  local k = known[name]
  local P = RG.PROFESSIONS and RG.PROFESSIONS[name]
  if not P then return out end
  -- one you said you'd level (the setup) and haven't learned: learn it at the closest trainer
  if not k then
    if RG.Plans and RG.Plans(name) then
      local pin, where = RG.ProfLearnSpot(name)
      out[1] = { verb = "Learn", title = name, sub = where or "a trainer", wp = pin, prof = name, kind = "learn", n = 1 }
    end
    return out
  end
  if (k.rank or 0) >= 300 or (RG.db and RG.db.profIgnore and RG.db.profIgnore[name]) then return out end
  local ah = { items = {}, cost = 0 }
  local vendors, vendorOrder = {}, {}
  local learns, makes, ready, trains, gathers = {}, {}, {}, {}, {}
  local anyCraft = false
  local nowS = RG.ProfNow(name, k.rank)
  -- the next rank: when you're within reach of your cap
  local T = trainText(P)
  for _, rk in ipairs(RANK_OF) do
    local maxNow = k.max or 0
    local at = RG.ProfRankAt(P, rk[3], rk[1])
    if maxNow <= rk[5] and maxNow < 300 and k.rank >= at - 10 and T[rk[3]] then
      local pin = RG.TrainerPin and RG.TrainerPin(T[rk[3]])
      local where = pin and pin[4]
      -- "any Cooking trainer": the nearest of your side's trainers who teach this far
      if not pin and tostring(T[rk[3]]):find("^any ") then
        local w = nearest(RG.PROF_TRAINER_SPOTS and RG.PROF_TRAINER_SPOTS[name], function(s) return (s[6] or 0) >= rk[1] end)
        if w then pin, where = wpOf(w), (tostring(w[4]):gsub(" %((.-)%)$", ", %1")) end
      end
      local can = k.rank >= at and level() >= rk[4]
      -- (a rank that is a quest, not a trainer: Artisan Cooking is Dirge Quikcleave's Clamlette Surprise)
      local q = T.quest and T.quest[rk[3]]
      if q and where then where = "Quest " .. q .. "  ·  " .. (tostring(where):gsub(" %((.-)%)$", ", %1")) end
      trains[#trains + 1] = { verb = "Train", title = rk[2] .. " " .. name, sub = (where or T[rk[3]]) .. (can and "" or (GREY .. "  ·  at skill " .. at .. ", level " .. rk[4] .. "|r")),
        wp = pin, prof = name, kind = "train", ready = can }
      break
    end
  end
  if nowS and nowS.craft and not nowS.done then
    anyCraft = true
    local st = nowS.st
    -- learn the recipe first
    local learn = st.learn or (RG.RecipeLearn and RG.RecipeLearn(nowS.craft, name))
    if learn and learn.how ~= "known" and learn.how ~= "auto" and not (nowS.known == true) then
      if learn.how == "ah" then
        ah.items[#ah.items + 1] = { id = learn.item, n = 1, name = RG.ItemName(learn.item) or ("Recipe: " .. nowS.craft), recipe = true }
        ah.cost = ah.cost + (learn.cost or 0)
      else
        learns[#learns + 1] = { verb = "Learn", title = nowS.craft, sub = (learn.how == "trainer" and "from " or "") .. tostring(learn.who or "a " .. name .. " trainer"),
          cost = learn.cost, wp = learn.wp, prof = name, kind = "learn", unsure = learn.unsure, part = true,
          tip = learn.how == "vendor" and ("The recipe is sold by " .. tostring(learn.who) .. (learn.lim and " (limited stock: it may be sold out)" or "") .. ".") or nil }
      end
    end
    -- the materials still to get
    local short = 0
    local expanded = {}
    for _, e in ipairs(nowS.mats or {}) do if e.via then expanded[e.via] = true end end
    for _, e in ipairs(nowS.mats or {}) do
      if e.short > 0 and not expanded[e.name] then
        short = short + 1
        local gatherer = RG.GatheredBy and RG.GatheredBy(e.id)
        local unit, src, spot = RG.MatBuy(e.id)
        if gatherer then
          local pl = RG.MatPlaces and RG.MatPlaces(e.id, 1)[1]
          gathers[#gathers + 1] = { verb = gatherer == "Mining" and "Mine" or (gatherer == "Herbalism" and "Pick" or (gatherer == "Fishing" and "Fish" or "Skin")),
            title = e.short .. " " .. e.name, sub = pl and pl.sub or ("for " .. name), wp = pl and pl.wp, prof = name, kind = "gather", part = true }
        elseif src == "vendor" and spot then
          local key = spot[4]
          if not vendors[key] then vendors[key] = { verb = "Buy", items = {}, cost = 0, wp = wpOf(spot), who = spot[4], kind = "vendor", prof = name, part = true }; vendorOrder[#vendorOrder + 1] = key end
          local v = vendors[key]
          v.items[#v.items + 1] = { id = e.id, n = e.short, name = e.name }
          v.cost = v.cost + (unit or 0) * e.short
        else
          ah.items[#ah.items + 1] = { id = e.id, n = e.short, name = e.name, unpriced = not unit }
          ah.cost = ah.cost + (unit or 0) * e.short
        end
      end
    end
    local mkTitle, mkMade = RG.MakeTitle(nowS.craft, nowS.leftWithMisses or nowS.left or 0)
    local mk = { verb = "Make", title = mkTitle, made = mkMade, sub = name .. " " .. k.rank .. " → " .. st.to, prof = name, kind = "make", step = true }
    -- (the tracker lists the step's parts under it, in place of the errands above that get them: `part`)
    mk.parts, mk.todo, mk.toBuy = stepParts(name, nowS, learn)
    if short == 0 and (nowS.known == true or not learn or learn.how == "known" or learn.how == "auto") then ready[#ready + 1] = mk else makes[#makes + 1] = mk end
  elseif nowS and nowS.st and not nowS.done then
    local st = nowS.st
    local pl = RG.ProfPlaces and RG.ProfPlaces(name, nowS)[1]
    local verb = st.gather and (name == "Mining" and "Mine" or "Pick") or (st.skin and "Skin") or (st.fish and "Fish") or "Level"
    local what = st.gather or st.skin or (st.fish and ("in " .. st.fish)) or name
    gathers[#gathers + 1] = { verb = verb, title = what, sub = name .. " " .. k.rank .. " → " .. st.to .. (pl and pl.wp and ("  ·  " .. tostring(pl.wp[4])) or ""), wp = pl and pl.wp, prof = name, kind = "gather", step = true }
  end
  -- 1. what you can make right now
  for _, e in ipairs(ready) do out[#out + 1] = e end
  -- 2. the Auction House: what to buy there, and fresh prices
  local stale = anyCraft and RG.PricesStale()
  if #ah.items > 0 or stale then
    local names = {}
    for i, it in ipairs(ah.items) do
      if i > 3 then names[#names + 1] = "+" .. (#ah.items - 3) .. " more"; break end
      names[#names + 1] = it.n .. " " .. it.name
    end
    local wp = RG.NearestAH()
    local e = { verb = #ah.items > 0 and "Buy" or "Scan", title = ("Auction House" .. (wp and (", " .. ((RG.MapZone and RG.MapZone(wp[1])) or "")) or "")):gsub(", $", ""),
      sub = #names > 0 and table.concat(names, ", ") or "Check prices: Waypath+ picks the cheapest recipes with them",
      cost = ah.cost > 0 and ah.cost or nil, wp = wp, kind = "ah", items = ah.items, stale = stale, prof = name, part = #ah.items > 0 }
    if stale and #ah.items > 0 then e.sub = e.sub .. GREY .. "  ·  and check prices (" .. RG.PricesAgeText():lower() .. ")|r" end
    e.here = ahHere()
    out[#out + 1] = e
  end
  -- 3. recipes to learn and vendors to visit
  for _, e in ipairs(learns) do out[#out + 1] = e end
  for _, key in ipairs(vendorOrder) do
    local v = vendors[key]
    local names = {}
    for _, it in ipairs(v.items) do names[#names + 1] = it.n .. " " .. it.name end
    v.title = tostring(v.who):gsub(" <[^>]*>", "")
    v.sub = table.concat(names, ", ")
    out[#out + 1] = v
  end
  -- 4. then make them; the next rank; gathering
  for _, e in ipairs(makes) do out[#out + 1] = e end
  for _, e in ipairs(trains) do if e.ready then table.insert(out, 1, e) else out[#out + 1] = e end end
  for _, e in ipairs(gathers) do out[#out + 1] = e end
  -- (an Auction House in the town you're in goes first: you're there)
  for i, e in ipairs(out) do
    if e.kind == "ah" and e.here and i > 1 then table.remove(out, i); table.insert(out, 1, e); break end
  end
  for i, e in ipairs(out) do e.n = i end
  return out
end

-- Does an errand belong to a profession (the Auction House and a vendor can serve several)
function RG.ErrandFor(e, prof)
  if e.prof == prof then return true end
  if e.profs and e.profs[prof] then return true end
  return e.kind == "ah" and not e.profs
end
local VERB_COLOUR = { Learn = "|cffe0a84e", Train = "|cffe0a84e", Make = "|cff7dc98a", Scan = "|cffe0a84e", Use = "|cffe0a84e" }
--- An errand in words: its first line ("Learn  Heavy Silk Bandage") and the line under it (where, what it costs)
function RG.ErrandText(e)
  local verb = (VERB_COLOUR[e.verb] or GOLD) .. e.verb .. "|r"
  local first = verb .. "  |cffffffff" .. tostring(e.title) .. "|r"
  local bits = {}
  if e.sub and e.sub ~= "" then bits[#bits + 1] = e.sub end
  if e.cost and e.cost > 0 and RG.Money then bits[#bits + 1] = (e.unsure and "if you don't have it: " or "") .. RG.MoneyShort(e.cost) end
  return first, table.concat(bits, GREY .. "  ·  |r")
end
--- A part of a step as the tracker's rows: its name with what you have of what it takes on the right ("57 / 156"),
--- and under it what to do about it: "Buy 19 · Auction House" with the price, or for a reagent you could make
--- yourself both ways with OR between them (buy it; or buy what it's made from and make it), the one that's on marked.
--- Each row: { text, right, mark ("tick" | "cur" | "todo" | "bank" | "on" | "off" | nil), level (0 the part, 1 what
--- to do, 2 one of two ways), wp, ah (the item a click searches the Auction House for), pick (a click takes this
--- way), why }. `cur`: this part is the one to get now.
local AMBER, WHITE = "|cffe0a84e", "|cffffffff"
local function verbText(verb, on) return ((on == false) and GREY or (VERB_COLOUR[verb] or GOLD)) .. tostring(verb) .. "|r" end
local function priceText(c, on) return (c and c > 0) and (((on == false) and GREY or WHITE) .. RG.MoneyShort(c) .. "|r") or nil end
function RG.PartRows(p, cur)
  local rows = {}
  local name = tostring(p.name)
  local count = (not p.recipe) and ((p.have or 0) .. " / " .. p.need) or nil
  if p.state == "have" then
    rows[1] = { text = GREEN .. name .. "|r", right = GREEN .. (p.done or count or "Acquired") .. "|r", mark = "tick", level = 0 }
    return rows
  end
  local mark = (p.state == "bank" and "bank") or (cur and "cur") or "todo"
  if p.state == "bank" then
    rows[1] = { text = WHITE .. name .. "|r", right = count and (AMBER .. count .. "|r") or nil, mark = mark, level = 0 }
    rows[2] = { text = AMBER .. "Take " .. (p.recipe and "it" or p.bank) .. " out of the bank|r", level = 1 }
    return rows
  end
  rows[1] = { text = WHITE .. name .. "|r", right = count and (GREY .. count .. "|r") or nil, mark = mark, level = 0 }
  if p.state == "use" then
    rows[2] = { text = verbText("Use") .. "  " .. WHITE .. "it: it's in your bags|r", level = 1 }
    return rows
  end
  if not p.ways then
    rows[2] = { text = verbText(p.verb) .. (p.recipe and "" or ("  " .. WHITE .. p.n .. "|r")) .. ((p.where and p.where ~= "") and (GREY .. "  ·  " .. p.where .. "|r") or ""),
      right = priceText(p.cost) or (p.unpriced and (GREY .. "no price|r")) or nil, level = 1, wp = p.wp, ah = p.kind == "ah" and p.id or nil }
    return rows
  end
  local two = #p.ways > 1
  for i, w in ipairs(p.ways) do
    local on = w.key == p.way
    if i > 1 then rows[#rows + 1] = { text = GREY .. "OR|r", level = 2, small = true } end
    local ink = on and WHITE or GREY
    local row = { level = two and 2 or 1, mark = two and (on and "on" or "off") or nil, pick = (two and not on) and w.key or nil }
    if w.key == "buy" then
      row.text = verbText("Buy", on) .. "  " .. ink .. p.n .. " " .. name .. "|r" .. ((on and w.where) and ("\n" .. GREY .. w.where .. "|r") or "")
      row.right = priceText(w.cost, on)
      if on then row.wp, row.ah = w.wp, p.id end
    else
      -- what it's made from, a line each (what's still to get; what waits in the bank), then the making
      local lines, missing = {}, false
      for _, s in ipairs(w.subs or {}) do
        if s.state == "get" then
          missing = true
          lines[#lines + 1] = verbText(s.verb, on) .. "  " .. ink .. s.n .. " " .. tostring(s.name) .. "|r"
        elseif s.state == "bank" then
          missing = true
          lines[#lines + 1] = (on and AMBER or GREY) .. "Take " .. s.bank .. " " .. tostring(s.name) .. " out of the bank|r"
        end
      end
      local f = on and w.focus
      if f and f.state == "get" and f.where and f.where ~= "" then lines[#lines + 1] = GREY .. f.where .. "|r" end
      lines[#lines + 1] = verbText("Make", on) .. "  " .. ink .. p.n .. " " .. name .. "|r"
      row.text = table.concat(lines, "\n")
      row.right = priceText(w.cost, on) or ((not missing) and ((on and GREEN or GREY) .. "Ready|r")) or nil
      if f and f.state == "get" then row.wp, row.ah = f.wp, f.kind == "ah" and f.id or nil end
    end
    if two then
      local pct = math.floor((RG.MAKE_SAVES or 0.2) * 100 + 0.5)
      if w.key == p.best then
        row.why = "Waypath+'s pick: " .. (w.key == "make" and ("making them is at least " .. pct .. "% cheaper.") or ("making them isn't " .. pct .. "% cheaper, and buying saves the time."))
      else
        row.why = w.key == "buy" and "Quicker (no crafting), but it costs more." or "You craft them yourself."
      end
    end
    rows[#rows + 1] = row
  end
  return rows
end
--- Do it: at the Auction House a click searches for the first thing to buy; otherwise the arrow points the way.
function RG.ErrandGo(e)
  if not e then return end
  local ahOpen = (AuctionHouseFrame and AuctionHouseFrame:IsShown()) or (AuctionFrame and AuctionFrame:IsShown())
  if e.kind == "ah" and ahOpen and e.items and e.items[1] and RG.AHSearchItem then RG.AHSearchItem(e.items[1].id) return end
  if e.wp and RG.ArrowTo then RG.ArrowTo(e.wp) return end
  if e.prof and RG.ShowProf then RG.ShowProf(e.prof) end
end
