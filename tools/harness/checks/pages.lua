-- The pages' cards, maps and filters (UIParts.lua, UIPages.lua).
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
    name = "merged-pages",
    about = "the quest plan is a view of the Route, the keys a view of Dungeon quests, the 2nd spec's gear is under the 2nd spec, prices and tips share Gold; their old names still open them",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      local RG = T.RG
      local s = RG.UIState
      open(T, "plan")
      T.ok(s.tab == "route" and s.routeView == "log", "the quest plan opens the Route's quest log view")
      T.ok(chip(T, "My quest log") and chip(T, "Guide steps"), "with both views a chip each")
      T.ok(page(T):upper():find("YOUR OWN GOALS", 1, true), "it lists the trip and your goals")
      click(T, chip(T, "Guide steps"))
      T.ok(s.tab == "route" and not s.routeView and #cards(T) >= 1, "Guide steps goes back to the zones and steps")
      open(T, "attune")
      T.ok(s.tab == "dungeons" and s.dqKeys, "the keys open as a view of Dungeon quests")
      T.ok(page(T):upper():find("YOUR KEYS", 1, true), "listing your keys")
      click(T, chip(T, "Dungeons"))
      T.ok(not s.dqKeys and #cards(T) >= 4, "Dungeons goes back to the cards")
      click(T, chip(T, "Keys"))
      T.ok(s.dqKeys and page(T):upper():find("YOUR KEYS", 1, true), "and the Keys chip opens them again")
      open(T, "dungeons")
      T.ok(not s.dqKeys, "opening Dungeon quests by name shows the dungeons")
      open(T, "heal")
      T.eq(s.tab, "spec", "the 2nd spec's gear opens the 2nd spec page")
      RG.SetSecondSpec("prot"); T.step(0.5); open(T, "spec")
      T.ok(page(T):find("Protection set", 1, true), "which lists the set under the spec you picked")
      open(T, "ah")
      T.eq(s.tab, "gold", "prices open the Gold page")
      T.ok(page(T):upper():find("PRICES AND WHAT TO SELL", 1, true) and page(T):upper():find("GOLD TIPS", 1, true), "with the prices and the tips on it")
      local f = T.W.G.WaypathFrame
      local n = 0
      for _, b in pairs(f.subBtns) do if b:IsShown() then n = n + 1 end end
      T.eq(n, 4, "Professions has four tabs")
      for _, tab in ipairs({ "plan", "attune", "heal", "ah" }) do T.ok(not f.subBtns[tab], "no tab of its own for " .. tab) end
      noError(T, "the merged pages")
    end,
  },
  {
    name = "fishing-switches",
    about = "every fishing switch is on the Fishing & cooking page; Settings links there and its search still finds them",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      local RG = T.RG
      open(T, "fish")
      local txt = page(T)
      for _, name in ipairs({ "Fishing HUD", "HUD when not fishing", "Immersive fishing", "Loud bobber splash", "Bobber gone alert", "Auto-loot while fishing",
        "Double-right-click to cast", "Weapons back in a fight", "Fishing Rack reminder" }) do
        T.ok(txt:find(name, 1, true), name .. " is on the Fishing page")
      end
      local row
      for _, fr in ipairs(frames(T)) do local t = rawget(fr, "title"); if t and fr:IsVisible() and rawget(fr, "onClick") and clean(t:GetText()) == "Immersive fishing" then row = fr end end
      local before = RG.Opt("fishImmersive")
      if row then row.onClick(row); T.step(0.5) end
      T.ok(row and RG.Opt("fishImmersive") ~= before, "its switch flips the option")
      RG.db.fishImmersive = before
      local off
      for _, fr in ipairs(frames(T)) do local t = rawget(fr, "t"); if t and type(t) == "table" and t.GetText and fr:IsVisible() and clean(t:GetText()) == "Off" then off = fr end end
      T.ok(off, "the HUD's layout is one choice, with Off")
      if off then click(T, off); T.ok(not RG.Opt("fishHud"), "Off turns the HUD off") end
      RG.db.fishHud = true
      T.eq(RG.SettingHome("fishHud"), "fish", "the search sends a fishing switch to the Fishing page")
      T.eq(RG.SettingHome("levelBanner"), "remind", "and a merged switch to the category of its control")
      noError(T, "fish")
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
          T.ok(n >= 3 and not over, tab .. " at " .. size[1] .. ": " .. n .. " tabs inside the window" .. (over and (", not " .. over) or ""))
        end
      end
    end,
  },
  {
    name = "dungeon-cards",
    about = "dungeon cards: a click opens that dungeon's page and prepares it, back returns, filters narrow them, edit mode hides and reorders",
    race = "Orc", class = "WARRIOR", level = 20,
    run = function(T)
      local RG = T.RG
      open(T, "dungeons")
      local list = cards(T)
      T.ok(#list >= 4, "a card for each dungeon in range (" .. #list .. ")")
      local f = T.W.G.WaypathFrame
      T.ok(not f.show:IsShown() and not f.acts:IsShown(), "the cards stand alone: no panel or buttons")
      local other
      for _, c in ipairs(list) do if not c.card.picked then other = c.card.key; click(T, c); break end end
      T.eq(RG.UIState.dp and RG.UIState.dp.name, other, "a click opens that dungeon's page")
      T.eq(RG.db.prepDungeon, other, "and prepares it")
      T.ok(f.dhead and f.dhead:IsShown() and page(T):find(other:upper(), 1, true) or page(T):find(other, 1, true), "its header shows")
      click(T, f.dhead.back)
      T.ok(not RG.UIState.dp and not f.dhead:IsShown() and #cards(T) >= 4, "All dungeons returns to the cards")
      -- edit mode: hide a card, reset it
      click(T, chip(T, "Edit cards"))
      local target
      for _, c in ipairs(cards(T)) do if c.card.key ~= other then target = c.card.key; click(T, c); break end end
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
    about = "a zone card filters the route; flight filters and the panel; the gear guide's source filters",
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
      T.ok(not chip(T, "Favourites"), "no favourites filter on flight paths")
      click(T, chip(T, "All"))
      open(T, "guide")
      T.ok(not chip(T, "Favourites"), "no favourites filter on the gear guide")
      click(T, chip(T, "Quest")); noError(T, "gear guide, quest rewards")
      click(T, chip(T, "All sources")); noError(T, "gear guide, all sources")
    end,
  },
  {
    name = "card-pictures",
    about = "every dungeon, route zone and card set has a picture, and the Cards page shows all four",
    race = "Orc", class = "WARRIOR", level = 20,
    run = function(T)
      local RG = T.RG
      local without = {}
      local function need(n) if not RG.PlaceArt(n) then without[#without + 1] = n end end
      for _, d in ipairs(RG.PrepDungeons(true)) do need(d.name) end
      for _, r in ipairs(RG.ROUTE) do if r.kind == "zone" then need(r.zone) end end
      T.slash("/wp arcade"); T.step(1)
      for _, s in ipairs(RG.ArcadeUI.getSets()) do need((s.name:gsub("^Field Guide: ", ""):gsub("^Places in ", ""))) end
      T.eq(table.concat(without, ", "), "", "places without a picture")
      -- every place card has a painting or a screen (the Mythic places have art of their own), and none uses a screen
      -- the game cannot draw (artfix.py: LOCKED)
      local bare, locked = {}, {}
      for _, c in ipairs(RG.ArcadeUI.CARDS) do
        if c.kind == 3 and not c.mythic and not (RG.ARCADE_PLACE[c.name] or RG.ARCADE_PLACE_FILE[c.name]) then bare[#bare + 1] = c.name end
      end
      local shut = { [7963734] = true, [7963784] = true, [7963780] = true, [7963741] = true, [7963783] = true, [6213071] = true }
      for name, scr in pairs(RG.ARCADE_PLACE_FILE) do if shut[scr[1]] then locked[#locked + 1] = name end end
      T.eq(table.concat(bare, ", "), "", "place cards with no picture")
      T.eq(table.concat(locked, ", "), "", "places still using a locked loading screen")
      -- a wide loading screen is clear above and below its picture: nothing may be cut from there
      local _, _, _, top, bottom = RG.PlaceArt("The Hall of Thanes")
      T.ok(top >= 0.165 and bottom <= 0.835, "a wide screen is cut inside its picture (" .. tostring(top) .. " to " .. tostring(bottom) .. ")")
      open(T, "cards")
      for _, key in ipairs({ "collection", "shop", "arena", "today" }) do
        local c = card(T, key)
        T.ok(c and c.art:IsShown(), "the " .. key .. " card has its picture")
      end
      local shop = card(T, "shop")
      T.ok(shop and shop.packs and shop.packs[3]:IsShown(), "the pack shop card shows packs")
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
