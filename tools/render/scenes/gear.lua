-- The Gear tabs of the main window, one picture a page: Current Gear (a slot with upgrades, one at its best, a dungeon,
-- the 2nd spec), Gear Sets (Pre-raid BiS, a set of your own, naming it, Change item), Tier Sets, and the tracker's
-- Gear Guide with its Going for list. A level 60 Orc Mage with a few pieces worn, in a window and at a text size like
-- the user's (2560 x 1440, UI scale 0.64, window 1206 x 777, text 0.9), with the items' real icons when
-- tools/harness/.cache/icons.lua is there (python3 tools/render/icons.py builds it).
--   lua5.1 tools/harness/run.lua --shoot tools/render/scenes/gear.lua --out DIR --play --race Orc --class MAGE --level 60 --screen 2560x1440 --ui-scale 0.64
--   python3 tools/render/render.py DIR --scale 1.2 --crop auto
-- Environment: WP_SHOTS="gear-gear,gear-bis" only these pictures; WP_WINDOW=1120x760 another window size; WP_TS=1.2
-- another text size; WP_STATE=fresh nothing worn; WP_LOOK=cols4 | cols6 | weapons | state | lines the same pages laid
-- out another way, for a board of options (the scene changes the pages' own tables: nothing of it is in the add-on).
return function(T, opts)
  local RG, G, W = T.RG, T.G, T.W
  local Wd, Inv, I = require("world"), require("inventory"), require("items")
  local function step(s) W.step(s or 0.5, 10) end
  local function env(k) local v = os.getenv(k); if v == "" then v = nil end; return v end

  -- the items' real icons (the harness gives every item the question mark): tools/render/icons.py reads them out of
  -- the client's Item and ItemAppearance tables
  do
    local okI, ICONS = pcall(dofile, "tools/harness/.cache/icons.lua")
    if okI and type(ICONS) == "table" then
      local A, GG = W.apis, W.G
      local function idOf(x) return tonumber(x) or tonumber(tostring(x):match("item:(%d+)")) end
      local function pack(...) return { n = select("#", ...), ... } end
      local info0, inst0 = GG.GetItemInfo, GG.GetItemInfoInstant
      local function info(x)
        local r = pack(info0(x))
        local id = idOf(x)
        if r.n >= 10 and id and ICONS[id] then r[10] = ICONS[id] end
        return unpack(r, 1, r.n)
      end
      local function inst(x)
        local r = pack(inst0(x))
        local id = idOf(x)
        if r.n >= 5 and id and ICONS[id] then r[5] = ICONS[id] end
        return unpack(r, 1, r.n)
      end
      local function icon(x) local id = idOf(x); return (id and ICONS[id]) or 134400 end
      rawset(GG, "GetItemInfo", info); rawset(GG, "GetItemInfoInstant", inst); rawset(GG, "GetItemIcon", icon)
      if A.C_Item then A.C_Item.GetItemInfo, A.C_Item.GetItemInfoInstant, A.C_Item.GetItemIconByID = info, inst, icon end
    else print("(no item icons: python3 tools/render/icons.py builds tools/harness/.cache/icons.lua)") end
  end
  if RG.db then RG.db.setupDone, RG.db.welcomed = true, true end
  local wiz = T.findText("Waypath+ Setup")
  while wiz and wiz:GetParent() and wiz:GetParent() ~= G.UIParent do wiz = wiz:GetParent() end
  if wiz then wiz:Hide() end
  step(1)
  while W.me.level < 60 do Wd.giveXP(Wd.XPMAX[W.me.level] - Wd.state.xp, "kill") end
  step(1)
  RG.db.setupDone, RG.db.welcomed = true, true
  RG.db.seenTips = RG.db.seenTips or {}; RG.db.seenTips.search, RG.db.seenTips.cards = true, true
  local ww, wh = (env("WP_WINDOW") or "1206x777"):match("^(%d+)x(%d+)$")
  RG.db.windowSize = { tonumber(ww), tonumber(wh) }
  RG.db.textSize = tonumber(env("WP_TS") or "0.9")
  RG.db.hitCap = 16

  -- what they wear, and what's in their bags
  local function give(id) Inv.add(id, 1); step(0.2) end
  local function wear(id)
    give(id)
    for _, x in ipairs(Inv.bagItems()) do if x.id == id then Inv.equipFrom(x.bag, x.slot); step(0.2); return end end
  end
  if env("WP_STATE") ~= "fresh" then
    local WORN = {
      13964,    -- Witchblade (main hand)
      11904,    -- Spirit of Aquementas (off hand)
      226929,   -- Sorcerer's Bindings (Tier 0.5 wrist)
      13968,    -- Eye of the Beast (trinket)
      16684,    -- Magister's Gloves (Tier 0)
      16682,    -- Magister's Boots (Tier 0)
      16686,    -- Magister's Crown
      13938,    -- Bonecreeper Stylus (wand)
      12543,    -- Songstone of Ironforge (ring)
      18691,    -- Dark Advisor's Pendant (neck)
      13001,    -- Maiden's Circle (ring)
      11832,    -- Burst of Knowledge (trinket)
      16687,    -- Magister's Leggings
      10762,    -- Robes of the Lich (chest)
      18495,    -- Redoubt Cloak? (back; whatever the id is, a cloak)
    }
    for _, id in ipairs(WORN) do pcall(wear, id) end
    for _, id in ipairs({ 16685, 14152 }) do pcall(give, id) end   -- Magister's Belt, Robe of the Archmage: in the bags
  end
  step(1)
  if RG.SetMainSpec then pcall(RG.SetMainSpec, "arcane") end
  if RG.SetSecondSpec then pcall(RG.SetSecondSpec, "frost") end
  RG.db.healSet = true
  -- a goal set of their own, "Test", with two pieces (one worn), and the tracker going for it
  if RG.NewGoalSet and env("WP_STATE") ~= "fresh" then
    local set = RG.NewGoalSet()
    if set then
      RG.RenameGoalSet(set.id, "Test")
      pcall(RG.GoalPut, set.id, 13, 13968)
      pcall(RG.GoalPut, set.id, 1, 16686)
      pcall(RG.GoalPut, set.id, 16, 13964)
    end
  end
  if RG.ClearScoreCache then RG.ClearScoreCache() end
  if RG.CompareReset then RG.CompareReset() end
  if RG.GearStatusInvalidate then RG.GearStatusInvalidate() end
  if RG.Touch then RG.Touch() end
  step(2)

  -- WP_LOOK: the same pages laid out another way, for the options board (nothing of this is in the add-on: the scene
  -- changes the page's own tables and wraps its functions)
  local look = env("WP_LOOK")
  local BP = RG.BisPage
  if look == "cols4" then BP.TILE_OPTS.maxCols, BP.TILE_OPTS.rows, BP.TILE_OPTS.minW, BP.TILE_OPTS.icon = 4, nil, 132, 40
  elseif look == "cols6" then BP.TILE_OPTS.maxCols, BP.TILE_OPTS.rows, BP.TILE_OPTS.minW, BP.TILE_OPTS.icon = 6, { 6, 6, 5 }, 96, 34
  elseif look == "weapons" then
    local o = { 16, 17, 18, 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14 }
    for i, v in ipairs(o) do BP.SHEET_ORDER[i] = v end
    BP.TILE_OPTS.rows = { 3, 5, 5, 4 }
  elseif look == "state" then
    -- Current Gear by what there is to do: upgrades to get first, then the slots at their best
    local grid = RG.TierTileGrid
    local RANK = { now = 1, soon = 2, none = 3, best = 4, bis = 4, unused = 5 }
    RG.TierTileGrid = function(k, c, tiles, y, W, place, opts)
      if tiles[1] and tiles[1].line and (tiles[1].line.key == "wearslot" or tiles[1].line.key == "wearslot2") then
        for i, t in ipairs(tiles) do t.at = i end
        table.sort(tiles, function(a, b)
          local ra, rb = RANK[a.line.state] or 9, RANK[b.line.state] or 9
          if ra ~= rb then return ra < rb end
          return a.at < b.at
        end)
        opts = { maxCols = opts.maxCols, minW = opts.minW, icon = opts.icon }
      end
      return grid(k, c, tiles, y, W, place, opts)
    end
  elseif look == "lines" then
    -- the Gear Guide in the panel as plain lines, as the panel's lists were
    local panel = RG.WearPage.panel
    RG.WearPage.panel = function()
      local spec = panel()
      for _, l in ipairs(spec and spec.lines or {}) do l.card = nil end
      return spec
    end
  end
  local want, any = {}, false
  for w in tostring(env("WP_SHOTS") or ""):gmatch("[^,]+") do want[w] = true; any = true end
  local function on(name) return not any or want[name] end
  local function closeMenus()
    for _, name in ipairs({ "WaypathMenu", "WaypathDropDown" }) do if G[name] and G[name].Hide then G[name]:Hide() end end
  end
  local main
  -- only these windows on screen (the level 60 gift pack, toasts and the tracker would cover the page)
  local function only(...)
    local keep = {}
    for _, f in ipairs({ ... }) do keep[f] = true end
    for _, f in ipairs(T.windows()) do if not keep[f] then f:Hide() end end
  end
  local function page(tab, name, setup)
    if not on(name) then return end
    RG.ShowTab(tab)
    main = G.WaypathFrame
    if setup then pcall(setup) end
    if RG.FitMainWindow then RG.FitMainWindow() end
    if RG.UIRelayout then RG.UIRelayout() end
    if RG.RefreshUINow then RG.RefreshUINow() end
    step(1)
    if RG.RefreshUINow then RG.RefreshUINow() end
    step(0.5)
    only(main)
    T.shoot(name)
  end
  -- the tracker out of the way: the pictures are the main window's
  if RG.SetTrackerView then pcall(RG.SetTrackerView, "gear") end
  local S = RG.UIState
  local function reset() S.gearSpec2 = nil; S.bisWhere = "pre"; S.bisSel = nil; S.bisPick = nil; S.wearSel = nil; S.bisNaming = nil end
  local old = RG.ShowGearSlot == nil   -- (the tree before the rebuild: it has a Gear Guide tab)
  if old then page("guide", "gear-guide", reset) end
  page("gear", "gear-gear", reset)
  page("bis", "gear-bis", reset)
  page("tiers", "gear-tiers", reset)
  -- your own gear set, naming it, the picker, the 2nd spec's views
  page("bis", "gear-bis-set", function() reset(); local sets = RG.GoalSets(); if sets[1] then S.bisWhere = sets[1].id end end)
  page("bis", "gear-bis-name", function() reset(); local sets = RG.GoalSets(); if sets[1] then S.bisWhere = sets[1].id; S.bisNaming, S.bisNameFresh = sets[1].id, true end end)
  page("bis", "gear-bis-pick", function() reset(); S.bisSel = 16; S.bisPick = 16; S.bisFind = nil end)
  S.bisPick = nil
  page("gear", "gear-gear-other", function() reset(); S.wearSel = 5 end)
  page("gear", "gear-gear-best", function() reset(); S.wearSel = 9 end)
  page("gear", "gear-gear-dungeon", function() reset(); S.wearSel = "d:Blackrock Spire" end)
  page("gear", "gear-gear-2nd", function() reset(); S.gearSpec2 = true end)
  if old then page("guide", "gear-guide-2nd", function() reset(); S.gearSpec2 = true end) end
  reset()
  -- the tracker's Gear Guide view and its Going for menu
  if on("tracker") then
    if main then main:Hide() end
    step(1)
    only(G.WaypathTracker)
    T.shoot("tracker-gear")
    if RG.TrackerGearMenu then
      local anchor = T.findText("Going for") or G.WaypathTracker
      pcall(RG.TrackerGearMenu, anchor)
      step(0.5)
      T.shoot("tracker-gear-menu")
      closeMenus()
    end
  end
  io.stdout:write("level " .. tostring(W.me.level) .. "\n")
end
