-- The pages' cards, maps, filters and favourites (UIParts.lua, UIPages.lua).
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function page(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), "\n")) end
local function frames(T) return T.W.frames() end
-- a visible chip by the start of its label, and a visible picture card by its title
local function chip(T, label)
  for _, f in ipairs(frames(T)) do
    local l = rawget(f, "label")
    if type(l) == "string" and l:sub(1, #label) == label and f:IsVisible() then return f end
  end
end
local function cards(T)
  local out = {}
  for _, f in ipairs(frames(T)) do
    local c = rawget(f, "card")
    if type(c) == "table" and c.key and c.title and f:IsVisible() then out[#out + 1] = f end
  end
  return out
end
local function card(T, key) for _, f in ipairs(cards(T)) do if f.card.key == key then return f end end end
local function click(T, f, button) local fn = f:GetScript("OnClick"); if fn then fn(f, button or "LeftButton") end; T.step(0.5) end
local function open(T, tab) T.RG.ShowTab(tab); T.step(1) end
local function noError(T, tab) T.ok(not page(T):find("This page hit an error", 1, true), tab .. " draws without an error") end

return {
  {
    name = "pages-draw",
    about = "every page of the main window draws, with the maps on and off",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      for _, off in ipairs({ false, true }) do
        for _, tab in ipairs({ "route", "dungeons", "plan", "flights", "attune", "guide", "gear", "spec", "heal", "prof", "fish", "ah", "gold", "mail", "cards", "settings" }) do
          T.RG.db.hideMaps = off or nil
          open(T, tab); noError(T, tab .. (off and " (no maps)" or ""))
        end
      end
    end,
  },
  {
    name = "tabs-fit",
    about = "in a small window every page's tabs stay inside it",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      open(T, "route")
      local f = T.W.G.WaypathFrame
      for _, size in ipairs({ { 640, 480 }, { 820, 600 }, { 1120, 760 } }) do
        for _, tab in ipairs({ "route", "guide", "prof" }) do
          open(T, tab); f:SetSize(size[1], size[2]); T.RG.UIRelayout(); T.RG.RefreshUINow(); T.step(0.5)
          local over, n = nil, 0
          for key, b in pairs(f.subBtns) do
            if b:IsShown() then n = n + 1; if (b:GetRight() or 0) > f:GetRight() - 10 then over = key end end
          end
          T.ok(n >= 4 and not over, tab .. " at " .. size[1] .. ": " .. n .. " tabs inside the window" .. (over and (", not " .. over) or ""))
        end
      end
    end,
  },
  {
    name = "dungeon-cards",
    about = "dungeon cards: a click prepares that dungeon, filters narrow them, edit mode hides and reorders, a favourite has its filter",
    race = "Orc", class = "WARRIOR", level = 20,
    run = function(T)
      local RG = T.RG
      open(T, "dungeons")
      local list = cards(T)
      T.ok(#list >= 2 and #list <= 3, "one row of dungeon cards (" .. #list .. ")")
      local other
      for _, f in ipairs(list) do if not f.card.picked then other = f.card.key; click(T, f); break end end
      T.eq(RG.db.prepDungeon, other, "a click prepares that dungeon")
      local all = chip(T, "All "); T.ok(all, "an All chip")
      if all then click(T, all) end
      T.ok(#cards(T) > 3, "All shows every dungeon in range (" .. #cards(T) .. ")")
      -- favourites
      RG.ToggleFav("dungeon", other); open(T, "route"); open(T, "dungeons")
      click(T, chip(T, "Favourites"))
      T.ok(card(T, other), "the favourite is listed under Favourites")
      click(T, chip(T, "Favourites"))
      -- edit mode: hide a card, reset it
      click(T, chip(T, "Edit cards"))
      local target
      for _, f in ipairs(cards(T)) do if f.card.key ~= other then target = f.card.key; click(T, f); break end end
      T.ok(RG.IsHiddenCard("dungeon", target), "edit mode hides a card")
      T.ok(card(T, target), "and still shows it while editing, to bring it back")
      click(T, chip(T, "Done"))
      T.ok(not card(T, target), "after Done it's gone from the grid")
      click(T, chip(T, "Edit cards"))
      click(T, chip(T, "Reorder"))
      local before = cards(T)[2].card.key
      click(T, cards(T)[2])
      T.eq(cards(T)[1].card.key, before, "reorder moves a card earlier")
      click(T, chip(T, "Reset"))
      T.ok(not RG.IsHiddenCard("dungeon", target), "reset brings every card back")
      click(T, chip(T, "Done"))
      -- leaving the page ends edit mode
      click(T, chip(T, "Edit cards")); open(T, "route"); open(T, "dungeons")
      T.ok(chip(T, "Edit cards"), "leaving the page ends edit mode")
      noError(T, "dungeons")
    end,
  },
  {
    name = "route-flights-gear",
    about = "a zone card filters the route; flight filters and the panel; gear favourites",
    race = "Orc", class = "WARRIOR", level = 20,
    run = function(T)
      local RG = T.RG
      open(T, "route")
      local z = cards(T)[1]
      T.ok(z, "zone cards on the route")
      if z then
        local zone = z.card.key
        click(T, z); T.eq(RG.UIState.search, zone, "a zone card shows only that zone")
        click(T, card(T, zone)); T.eq(RG.UIState.search, "", "and again shows the whole route")
      end
      open(T, "flights")
      T.ok(T.W.G.WaypathFrame.show:IsShown(), "flight paths have the panel")
      click(T, chip(T, "Learned")); noError(T, "flights, learned")
      click(T, chip(T, "Favourites")); T.ok(page(T):upper():find("NO FLIGHT PATH IN THIS FILTER", 1, true), "an empty filter says so")
      click(T, chip(T, "All"))
      local first = RG.Pages.flightPicked(RG.FlightList())
      RG.ToggleFav("flight", first.node); open(T, "route"); open(T, "flights")
      click(T, chip(T, "Favourites")); T.ok(page(T):find(first.node, 1, true), "the favourite flight path is listed")
      open(T, "guide")
      local g
      for _, e in ipairs(RG.GUIDE) do if e.id and not e.tip then g = e; break end end
      click(T, chip(T, "Favourites"))
      T.ok(page(T):find("Right%-click a piece") ~= nil, "no gear favourites yet says how to add one")
      RG.ToggleFav("item", g.id); open(T, "route"); open(T, "guide"); click(T, chip(T, "Favourites")); noError(T, "gear favourites")
      T.ok(RG.FavCount("item") == 1, "one favourite remembered")
    end,
  },
  {
    name = "whats-new-and-unlock",
    about = "a new-feature bubble shows once; the Onyxia chain is announced once, at the level it starts",
    race = "Orc", class = "WARRIOR", level = 55,
    run = function(T)
      local RG = T.RG
      RG.db.seenTips = nil; RG.db.toldOnyxia = nil
      open(T, "route")
      local f = T.W.G.WaypathFrame
      local b = f.bubbles and f.bubbles.search
      T.ok(b and b:IsShown(), "the search bubble shows the first time")
      if b then click(T, b.ok) end
      open(T, "plan"); open(T, "route")
      T.ok(RG.db.seenTips.search and not b:IsShown(), "dismissed, it stays away")
      T.ok(not RG.CheckUnlocks(54), "nothing to announce below the level")
      T.ok(RG.CheckUnlocks(55), "at 55 the Horde chain is announced")
      T.ok(not RG.CheckUnlocks(56), "only once")
    end,
  },
}
