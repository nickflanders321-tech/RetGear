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
    about = "every page of the main window draws",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      for _, tab in ipairs({ "route", "dungeons", "plan", "flights", "misc", "attune", "raidprep", "guide", "gear", "bis", "spec", "heal", "prof", "fish", "cook", "ah", "gold", "mail", "cards", "settings" }) do
        open(T, tab); noError(T, tab)
      end
    end,
  },
  {
    name = "pages-draw-60",
    about = "at 60 the Gear tabs draw too: Current Gear (the Gear Guide's old name opens it), Gear Sets (and a set of yours) and Tier Sets, which took Raid & Tier's place (its old name opens Tier Sets)",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      for _, tab in ipairs({ "guide", "gear", "bis", "tiers" }) do open(T, tab); noError(T, tab) end
      -- (a 2nd spec: Current Gear on its set)
      RG.SetSecondSpec("prot"); T.step(0.5)
      RG.ShowSecondSet(); T.step(1); noError(T, "Current Gear on the 2nd spec")
      open(T, "guide"); noError(T, "the Gear Guide on the 2nd spec")
      RG.UIState.gearSpec2 = nil
      RG.NewGoalSet("Molten Core")
      RG.ShowBestInSlot(RG.GoalSets()[1].id); T.step(0.5); noError(T, "a set of yours")
      open(T, "raid")
      T.eq(RG.UIState.tab, "tiers", "Raid & Tier's old name opens Tier Sets")
    end,
  },
  {
    name = "merged-pages",
    about = "the quest plan is Questing (My Quest Log is one of its three guides), the keys are the Dungeons page's panel, the 2nd spec's set is What I Wear's 2nd spec switch (the specs are picked in Settings, This character), prices and tips share Gold; their old names still open them",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      local RG = T.RG
      local s = RG.UIState
      open(T, "plan")
      T.eq(s.tab, "route", "the quest plan's old name opens Questing")
      T.ok(chip(T, "Ordered Guide") and chip(T, "Zone Quests") and chip(T, "My Quest Log"), "with a button for each of the three guides")
      T.eq(chip(T, "My Quest Log").label, "My Quest Log", "and no count of stops on the button")
      click(T, chip(T, "My Quest Log"))
      T.ok(not page(T):find("Add a goal", 1, true) and not page(T):upper():find("YOUR OWN GOALS", 1, true), "no goals section while you have none")
      RG.db.goals = { { 1411, 45.2, 60.8, "Camp" } }; RG.RefreshUINow(); T.step(0.5)
      T.ok(page(T):upper():find("YOUR OWN GOALS", 1, true) and page(T):find("Camp", 1, true) and not page(T):find("Add a goal", 1, true), "a goal of yours is listed, with no line on how to add one")
      RG.db.goals = nil; RG.RefreshUINow(); T.step(0.5)
      click(T, chip(T, "Ordered Guide"))
      T.ok(s.tab == "route" and RG.RouteMode() == "guide" and page(T):upper():find("COMING UP", 1, true), "Ordered Guide goes back to the route, zone by zone")
      open(T, "attune")
      T.eq(s.tab, "dungeons", "the keys' old names open Dungeons")
      T.ok(clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame.show), "\n")):upper():find("UNOBTAINED KEYS", 1, true), "its panel lists your keys")
      open(T, "keys")
      T.eq(s.tab, "dungeons", "the Dungeon Keys tab's name too")
      open(T, "dungeons")
      T.ok(#cards(T) >= 4 and not chip(T, "Keys") and not chip(T, "Dungeons"), "Dungeons is the dungeons' cards: no chip to switch to the keys")
      -- the tabs, in order, every word of a name with its capital
      local wf = T.W.G.WaypathFrame
      local names, last = {}, -1
      for i, t in ipairs({ "route", "dungeons", "raids", "flights", "misc" }) do
        local b = wf.subBtns[t]
        names[i] = b and b:IsShown() and b.text:GetText() or "?"
        T.ok(b and (b:GetLeft() or 0) > last, names[i] .. " is tab " .. i)
        last = b and b:GetLeft() or last
      end
      T.eq(table.concat(names, ", "), "Questing, Dungeons, Raids, Flight Paths, Misc", "Journey's tabs (Raids took Raid Prep's place; the keys are Dungeons' panel)")
      RG.SetSecondSpec("prot"); T.step(0.5)
      open(T, "heal")
      T.ok(s.tab == "gear" and s.gearSpec2, "the 2nd spec's old page opens What I Wear on the 2nd spec")
      T.ok(page(T):find("Protection set", 1, true), "which shows the set of the spec you picked")
      T.ok(chip(T, "Arms") and chip(T, "Protection"), "with a switch between the main spec and the 2nd")
      click(T, chip(T, "Arms"))
      T.ok(not s.gearSpec2 and not page(T):find("Protection set", 1, true), "Arms goes back to what you wear")
      open(T, "guide")
      T.ok(chip(T, "Protection"), "the Gear Guide has the switch too")
      click(T, chip(T, "Protection"))
      T.ok(not page(T):find("Show the list for every level", 1, true) and not page(T):find("Levels %d+%-%d+"), "and on the 2nd spec it's slot by slot, as on the main spec, not level by level")
      s.gearSpec2 = nil
      RG.db.settingsCat = "char"; open(T, "settings")
      T.ok(page(T):upper():find("MAIN SPEC", 1, true) and page(T):upper():find("2ND SPEC", 1, true), "the specs are picked in Settings, This character")
      -- (the 2nd spec is one choice: None or a spec)
      local none
      for _, fr in ipairs(frames(T)) do local t = rawget(fr, "t"); if t and type(t) == "table" and t.GetText and fr:IsVisible() and clean(t:GetText()) == "None" then none = fr end end
      T.ok(none, "with None among the 2nd specs")
      if none then click(T, none) end
      T.ok(RG.SecondSpecActive() == nil, "None clears the 2nd spec")
      RG.db.settingsCat = nil
      open(T, "ah")
      T.eq(s.tab, "prof", "the old prices page (gone, with gold tips) opens Professions")
      open(T, "gold")
      T.eq(s.tab, "prof", "and so does the old Gold page")
      local f = T.W.G.WaypathFrame
      local n = 0
      for _, b in pairs(f.subBtns) do if b:IsShown() then n = n + 1 end end
      T.eq(n, 0, "Professions has no tab strip (one page: the Bank Alt tab went on 2026-12-05)")
      open(T, "mail")
      T.eq(s.tab, "prof", "and the old Bank Alt page opens Professions")
      for _, tab in ipairs({ "plan", "attune", "heal", "spec", "ah", "gold", "fish", "raidprep" }) do T.ok(not f.subBtns[tab], "no tab of its own for " .. tab) end
      noError(T, "the merged pages")
    end,
  },
  {
    name = "fishing-switches",
    about = "the fishing guide is Fishing (and its cooking parts Cooking) on the Professions page, with no tab of its own; every fishing switch and button is in Settings, Professions & fishing",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      local RG = T.RG
      local s = RG.UIState
      -- the guide: under Fishing on the Professions page (/wp fish), the cooking parts under Cooking (/wp cook)
      open(T, "fish")
      T.ok(s.tab == "prof" and s.profSel == "Fishing", "/wp fish opens Professions with Fishing open")
      -- (Fishing's tabs: Now has the guide's Right now, Gear its poles and lures; Cooking's Fish to cook the fish)
      local function sub(prof, key) s.profSub = s.profSub or {}; s.profSub[prof] = key; T.RG.RefreshUINow(); T.step(0.5) end
      sub("Fishing", "now")
      local txt = page(T):upper()
      T.ok(txt:find("RIGHT NOW", 1, true) and txt:find("GEAR", 1, true) and txt:find("CATCHES", 1, true), "with the fishing guide's Right now, and tabs for Gear and Catches")
      T.ok(not txt:find("IMMERSIVE FISHING", 1, true), "and no switches there")
      T.ok(not txt:find("FISH TO CATCH AND COOK", 1, true), "the cooking parts aren't under Fishing")
      sub("Fishing", "gear")
      T.ok(page(T):find("Strong Fishing Pole", 1, true), "Gear lists the poles")
      sub("Fishing", "now")
      open(T, "cook")
      T.ok(s.tab == "prof" and s.profSel == "Cooking", "/wp cook opens Cooking")
      T.ok(page(T):find("Fish to cook", 1, true), "Cooking has a Fish to cook tab")
      sub("Cooking", "fish")
      T.ok(page(T):find("Raw ", 1, true) and page(T):upper():find("WHERE", 1, true), "with the fish that level Cooking on it, in a table")
      sub("Cooking", nil)
      noError(T, "Fishing and Cooking")
      -- a fisher: the step says how to fish there, and Route to 300 is the old "where to fish" list (with its levels)
      local saved = RG.Professions
      local skill = 120
      RG.Professions = function() return { Fishing = { rank = skill, max = 150 }, Cooking = { rank = 100, max = 150 } } end
      open(T, "fish")
      txt = page(T)
      T.ok(txt:find("No lure needed now", 1, true), "Fishing 120: the step says how to fish there")
      sub("Fishing", "route")
      txt = page(T)
      T.ok(txt:find("level 30+", 1, true) and txt:find("level 42+", 1, true), "and the route to 300 has each stretch's level")
      sub("Fishing", "now")
      T.ok(not txt:upper():find("WHERE TO FISH FOR YOUR SKILL", 1, true), "no second list of where to fish")
      -- at 300 it's a tab like the others ("Maxed"), and still opens with the guide
      skill = 300
      RG.Professions = function() return { Fishing = { rank = 300, max = 300 } } end
      open(T, "fish")
      txt = page(T):upper()
      T.ok(txt:find("MAXED", 1, true) and txt:find("RIGHT NOW", 1, true), "Fishing 300: /wp fish opens it, maxed, with the guide's Right now")
      T.ok(not txt:find("ROUTE TO 300", 1, true), "with no empty route")
      noError(T, "Fishing at 120 and 300")
      RG.Professions = saved
      -- the switches and buttons: Settings, Professions & fishing, in its Fishing group (folded at first)
      RG.db.settingsCat = "prof"
      open(T, "settings")
      T.ok(page(T):upper():find("FISHING", 1, true) and not page(T):find("Immersive fishing", 1, true), "the Fishing group starts folded")
      RG.db.settingsFold = { fishing = false }; RG.RefreshUINow(); T.step(0.5)
      txt = page(T)
      for _, name in ipairs({ "One-key fishing", "Fishing outfit", "Fishing HUD", "HUD when not fishing", "Immersive fishing", "Interface missing?", "Loud bobber splash",
        "Bobber gone alert", "Auto-loot while fishing", "Double-right-click to cast", "Weapons back in a fight", "Fishing Rack reminder" }) do
        T.ok(txt:find(name, 1, true), name .. " is in Settings")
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
      T.eq(RG.SettingHome("fishHud"), "prof", "the search finds a fishing switch in Professions & fishing")
      T.eq(RG.SettingHome("fishImmersive"), "prof", "every one of them")
      T.eq(RG.SettingHome("levelBanner"), "remind", "and a merged switch to the category of its control")
      RG.db.settingsFold = nil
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
      for _, size in ipairs({ { 700, 480 }, { 860, 600 }, { 1120, 760 } }) do
        for _, tab in ipairs({ "route", "guide", "prof" }) do
          open(T, tab); f:SetSize(size[1], size[2]); T.RG.UIRelayout(); T.RG.RefreshUINow(); T.step(0.5)
          local over, n = nil, 0
          for key, b in pairs(f.subBtns) do
            if b:IsShown() then n = n + 1; if (b:GetRight() or 0) > f:GetRight() - 10 then over = key end end
          end
          -- (Professions has no tabs up here: the Bank Alt tab went on 2026-12-05; its own strip is on the page)
          T.ok(n >= (tab == "prof" and 0 or 3) and not over, tab .. " at " .. size[1] .. ": " .. n .. " tabs inside the window" .. (over and (", not " .. over) or ""))
        end
      end
    end,
  },
  {
    name = "window-resize",
    about = "dragging the window's corner: it grows by as far as the mouse moves (no jump on the press), the page follows as it goes, and every page with a panel keeps it in the smallest window",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      local RG, G = T.RG, T.W.G
      open(T, "route")
      local f = G.WaypathFrame
      f:SetSize(1000, 700); RG.UIRelayout(); RG.RefreshUINow(); T.step(0.5)
      local grip
      for _, c in ipairs(frames(T)) do
        if c:GetParent() == f and c:GetScript("OnDoubleClick") and c:GetScript("OnMouseDown") and (c:GetWidth() or 0) == 16 then grip = c end
      end
      T.ok(grip, "the window has its resize corner")
      if not grip then return end
      local sc = f:GetEffectiveScale()
      local at = { 900, 300 }
      G.GetCursorPosition = function() return at[1] * sc, at[2] * sc end
      G.IsMouseButtonDown = function() return true end
      local left, top = f:GetLeft(), f:GetTop()
      grip:GetScript("OnMouseDown")(grip, "LeftButton"); T.step(0.2)
      T.ok(math.abs(f:GetWidth() - 1000) < 1 and math.abs(f:GetHeight() - 700) < 1, "pressing the corner changes nothing by itself (" .. f:GetWidth() .. " x " .. f:GetHeight() .. ")")
      T.ok(math.abs(f:GetLeft() - left) < 1 and math.abs(f:GetTop() - top) < 1, "and the window stays where it stands")
      at[1], at[2] = 900 - 250, 300 + 120
      T.step(0.3)
      T.ok(math.abs(f:GetWidth() - 750) < 1 and math.abs(f:GetHeight() - 580) < 1, "the mouse 250 left and 120 up: the window is that much smaller (" .. f:GetWidth() .. " x " .. f:GetHeight() .. ")")
      T.ok(f.show:IsShown() and f.show:GetWidth() == 300 and (f.show:GetRight() or 0) <= (f:GetRight() or 0) + 1, "its panel has followed the edge already, before the button is let go")
      at[1] = 900 - 900
      T.step(0.3)
      T.eq(f:GetWidth(), 700, "it stops at the smallest width")
      G.IsMouseButtonDown = function() return false end
      T.step(0.3)
      T.ok(RG.db.windowSize and RG.db.windowSize[1] == 700 and RG.db.windowSize[2] == 580, "let go: the size is remembered")
      G.GetCursorPosition = function() return 0, 0 end
      -- the smallest window: every page that has a panel still has it
      for _, tab in ipairs({ "route", "plan", "attune", "raidprep", "flights", "misc", "prof" }) do
        open(T, tab)
        T.ok(f.show:IsShown() and f.show:GetWidth() == 300, tab .. " keeps its panel in the smallest window")
      end
      open(T, "route")
      T.ok(not f.hero:IsShown(), "Questing has no strip over it (where you're heading is the tracker's)")
      open(T, "settings")
      T.ok(f.cats:IsShown(), "and Settings its list of categories")
      f:SetSize(1120, 760); RG.db.windowSize = nil; RG.UIRelayout(); RG.RefreshUINow(); T.step(0.5)
      noError(T, "resizing")
    end,
  },
  {
    name = "rail-button",
    about = "\"Open the rail\" shows only where it can open the rail: not in a window too small for the open rail",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      local RG = T.RG
      open(T, "route")
      local f = T.W.G.WaypathFrame
      local sd = f.side
      local function size(w, h) f:SetSize(w, h); RG.UIRelayout(); RG.RefreshUINow(); T.step(0.5) end
      RG.db.sideCollapsed = nil
      size(1120, 760)
      T.ok(sd.collapse:IsShown() and not sd.expand:IsShown(), "open rail: the fold button, no open button")
      size(700, 480)
      T.ok(sd:GetWidth() < 100 and not sd.expand:IsShown() and not sd.collapse:IsShown(), "too small for the rail: folded, and no button that couldn't open it")
      size(1120, 760)
      T.ok(sd:GetWidth() > 100, "wide again, the rail is open again by itself")
      click(T, sd.collapse)
      T.ok(sd:GetWidth() < 100 and sd.expand:IsShown(), "folded by its button: the open button shows")
      size(700, 480)
      T.ok(not sd.expand:IsShown(), "which goes too while the window is too small")
      size(1120, 760)
      T.ok(sd.expand:IsShown(), "and is back with the room")
      click(T, sd.expand)
      T.ok(sd:GetWidth() > 100 and not RG.db.sideCollapsed, "it opens the rail")
    end,
  },
  {
    name = "satchel-currencies",
    about = "the rail's satchel lists the currencies you hold under its gold: the ones the game lists and the ones under a header folded there, as many as fit",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      local RG = T.RG
      local api = T.W.apis.C_CurrencyInfo
      local all = {
        { name = "Dungeon and Raid", isHeader = true, isHeaderExpanded = true },
        { name = "Tarnished Undermine Real", quantity = 30, discovered = true, currencyID = 3001 },
        { name = "Empty Pockets", quantity = 0, discovered = true, currencyID = 3004 },
        { name = "Player vs. Player", isHeader = true, isHeaderExpanded = true },
        { name = "Honor Points", quantity = 5, discovered = true, currencyID = 3002 },
        { name = "Professions & Tradeskills", isHeader = true, isHeaderExpanded = true },
        { name = "Merchant's Favor", quantity = 7, discovered = true, currencyID = 3003 },
      }
      local list = all
      api.GetCurrencyListSize = function() return #list end
      api.GetCurrencyListInfo = function(i) return list[i] end
      api.GetCurrencyInfo = function(id) for _, c in ipairs(all) do if c.currencyID == id then return c end end end
      RG.db.currencySeen = nil
      open(T, "route")
      local f = T.W.G.WaypathFrame
      local function size(w, h) f:SetSize(w, h); RG.UIRelayout(); RG.RefreshUINow(); T.step(0.5) end
      size(1120, 760)
      local txt = page(T)
      T.ok(txt:find("Tarnished Reals", 1, true) and txt:find("Honor Points", 1, true) and txt:find("Merchant's Favor", 1, true), "each currency you hold has a line in the satchel")
      T.ok(not txt:find("Tarnished Undermine Real", 1, true), "a name too long for its line goes by a shorter one")
      T.ok(not txt:find("Empty Pockets", 1, true), "one you hold none of doesn't")
      local row
      for _, v in ipairs(f.side.curRows) do if v:IsVisible() and v.label:GetText() == "Merchant's Favor" then row = v end end
      T.eq(row and row:GetText(), "7", "with how many you hold")
      -- a header folded in the game's Currency tab takes its currencies out of the game's list: they stay here
      list = { all[1], all[2], all[3], { name = "Player vs. Player", isHeader = true, isHeaderExpanded = false }, all[6], all[7] }
      RG.RefreshUINow(); T.step(0.5)
      T.ok(page(T):find("Honor Points", 1, true), "a currency under a header folded in the game's window stays")
      -- a short window: the satchel keeps its two lines (hearth, gold) and shows the currencies there's room for
      -- (536: the old 462, the Character section's 40 and the quick switches at the rail's foot, 34)
      size(1120, 536)
      local n = 0
      for _, v in ipairs(f.side.curRows) do if v:IsVisible() then n = n + 1 end end
      T.ok(f.side.satchel:IsShown() and n == 2, "a short window shows the ones that fit (" .. n .. " of 3)")
      T.ok((f.side.satchel:GetTop() or 0) <= (f.side.nav[#f.side.nav]:GetBottom() or 0), "and the satchel stays under the sections")
      T.ok(not f.side.charBlock, "no Character block over the satchel (the user, 2026-12-05: the rail had too much on it)")
      size(1120, 760)
      api.GetCurrencyListSize, api.GetCurrencyListInfo, api.GetCurrencyInfo = nil, nil, nil
      RG.db.currencySeen = nil
      RG.RefreshUINow(); T.step(0.5)
      T.ok(not page(T):find("Honor Points", 1, true), "none to list: the satchel is its three lines again")
      noError(T, "the satchel")
    end,
  },
  {
    name = "dungeon-cards",
    about = "dungeon cards: every dungeon has one; a click opens that dungeon's page and prepares it, back returns; in edit mode a click hides a card and a drag onto another moves it",
    race = "Orc", class = "WARRIOR", level = 20,
    run = function(T)
      local RG = T.RG
      open(T, "dungeons")
      local list = cards(T)
      T.eq(#list, #RG.PrepDungeons(true), "a card for every dungeon, whatever your level")
      T.ok(not chip(T, "My level range") and chip(T, "Hide completed") and chip(T, "Edit cards") and not chip(T, "Keys"), "no level filter: Hide completed and Edit cards")
      local f = T.W.G.WaypathFrame
      T.ok(f.show:IsShown() and clean(table.concat(T.W.visibleTexts(f.show), "\n")):find("Dungeon Keys", 1, true), "beside the cards, the keys' panel")
      local other
      for _, c in ipairs(list) do if not c.card.picked then other = c.card.key; click(T, c); break end end
      T.eq(RG.UIState.dp and RG.UIState.dp.name, other, "a click opens that dungeon's page")
      T.eq(RG.db.prepDungeon, other, "and prepares it")
      T.ok(f.strip and f.strip:IsShown() and page(T):find(other:upper(), 1, true) or page(T):find(other, 1, true), "its header shows")
      click(T, f.strip.back)
      T.ok(not RG.UIState.dp and not f.strip:IsShown() and #cards(T) >= 4, "All dungeons returns to the cards")
      -- edit mode: hide a card, reset it
      click(T, chip(T, "Edit cards"))
      local target
      for _, c in ipairs(cards(T)) do if c.card.key ~= other then target = c.card.key; click(T, c); break end end
      T.ok(RG.IsHiddenCard("dungeon", target), "edit mode hides a card")
      T.ok(card(T, target), "and still shows it while editing, to bring it back")
      click(T, chip(T, "Done"))
      T.ok(not card(T, target), "after Done it's gone from the grid")
      click(T, chip(T, "Edit cards"))
      T.ok(chip(T, "Reset") and chip(T, "Done") and not chip(T, "Reorder") and not chip(T, "Hide cards"), "editing shows Reset and Done: no tool to choose first")
      -- a card dragged onto another takes its place, and the cards between move up by one
      -- (the card is held for as long as the mouse button is down: press, move over the other card, let go)
      local G = T.W.G
      local function press(down) G.IsMouseButtonDown = function() return down end end
      local function dragOnto(from, to)
        press(true)
        from:GetScript("OnDragStart")(from, "LeftButton")
        T.step(0.3)
        if to then rawset(to, "IsMouseOver", function() return true end) end
        press(false)
        T.step(0.3)
        if to then rawset(to, "IsMouseOver", nil) end
        T.step(0.3)
      end
      local g = cards(T)
      local k1, k2, k3, k4 = g[1].card.key, g[2].card.key, g[3].card.key, g[4].card.key
      dragOnto(g[4], g[1])
      g = cards(T)
      T.eq(table.concat({ g[1].card.key, g[2].card.key, g[3].card.key, g[4].card.key }, ", "), table.concat({ k4, k1, k2, k3 }, ", "), "a card dragged back onto another takes its place")
      dragOnto(g[1], g[3])
      g = cards(T)
      T.eq(table.concat({ g[1].card.key, g[2].card.key, g[3].card.key, g[4].card.key }, ", "), table.concat({ k1, k2, k4, k3 }, ", "), "dragged forwards, it lands after the card it's dropped on")
      -- the card itself comes away with the mouse, leaving an outline where it was, and goes back when it's let go
      local held = g[2]
      local grid = held:GetParent()
      local level = held:GetFrameLevel()
      press(true)
      held:GetScript("OnDragStart")(held, "LeftButton"); T.step(0.3)
      T.ok(grid.slot and grid.slot:IsShown() and held:GetFrameLevel() > level, "the card you hold is lifted over the others, an outline in its place")
      -- the button still down, the card stays held: through the game's own "drag stopped" (it comes when a card is
      -- hidden for a moment), through redraws of the page (which are put off), for as long as it takes
      held:GetScript("OnDragStop")(held)
      RG.RefreshUINow(); RG.RefreshUI(); T.step(3)
      T.ok(RG.UICardHeld() and grid.slot:IsShown() and held:IsVisible() and held:GetFrameLevel() > level, "held for as long as the button is down, whatever redraws meanwhile")
      rawset(g[4], "IsMouseOver", function() return true end)
      press(false); T.step(0.3)
      rawset(g[4], "IsMouseOver", nil); T.step(0.3)
      T.ok(not RG.UICardHeld() and not grid.slot:IsShown() and held:GetFrameLevel() == level, "let go, it is back in the grid")
      g = cards(T)
      T.eq(table.concat({ g[1].card.key, g[2].card.key, g[3].card.key, g[4].card.key }, ", "), table.concat({ k1, k4, k3, k2 }, ", "), "on the card it was let go over")
      dragOnto(g[4], g[2])
      g = cards(T)
      T.eq(table.concat({ g[1].card.key, g[2].card.key, g[3].card.key, g[4].card.key }, ", "), table.concat({ k1, k2, k4, k3 }, ", "), "(and back)")
      -- the window closed under a held card: the card is let go, and the page isn't left frozen
      press(true)
      g[2]:GetScript("OnDragStart")(g[2], "LeftButton"); T.step(0.3)
      T.W.G.WaypathFrame:Hide(); T.step(0.3); press(false)
      open(T, "dungeons")
      T.ok(not RG.UICardHeld() and chip(T, "Done") and not grid.slot:IsShown(), "closing the window lets a held card go")
      g = cards(T)
      dragOnto(g[2], nil)
      T.eq(cards(T)[2].card.key, k2, "let go away from any card, nothing moves")
      T.ok(not RG.IsHiddenCard("dungeon", k2) or k2 == target, "and a drag isn't a click: it hides nothing")
      T.eq(g[2]:GetAlpha(), RG.IsHiddenCard("dungeon", k2) and 0.45 or 1, "the card that was held is back to its own look")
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
    about = "Zone Quests has a card for every zone and a click makes the tracker follow that zone; flight paths in two groups that fold, with the panel; the gear guide's source filters",
    race = "Orc", class = "WARRIOR", level = 20,
    run = function(T)
      local RG = T.RG
      open(T, "route")
      T.eq(#cards(T), 0, "the ordered guide is the route's list: no zone cards over it")
      click(T, chip(T, "Zone Quests"))
      local zones, seen = 0, {}
      for _, r in ipairs(RG.ROUTE) do if r.kind == "zone" and not seen[r.zone] then seen[r.zone] = true; zones = zones + 1 end end
      -- (every level band is on the page under a label that folds, the ones with something left to do open, your
      -- level's and the followed zone's always: the review of 2026-12-09. They were chips, a band at a time.)
      local fz = RG.FollowZone()
      local onRoute = false
      for _, r in ipairs(RG.ROUTE) do if r.kind == "zone" and r.zone == fz then onRoute = true end end
      local function band(at)
        local want = "LEVELS " .. at .. "-" .. (at + 10)
        for _, f in ipairs(frames(T)) do
          local h = rawget(f, "head")
          if h and rawget(f, "kind") == "head" and f:IsVisible() and clean(h:GetText()):upper():sub(1, #want) == want then return f end
        end
      end
      T.ok(band(10) and band(20) and not chip(T, "20-30"), "the bands are labels that fold, all on one page: no chips")
      if onRoute then T.ok(card(T, fz) and card(T, fz).card.picked, "the band of the zone the tracker follows is open (" .. tostring(fz) .. "), its card lit")
      else T.ok(card(T, "Ashenvale"), "your level's band (20-30) is open") end
      -- with every band open: a card for every zone
      RG.db.zoneFold = {}
      for b = 0, 60, 10 do RG.db.zoneFold["band" .. b] = false end
      RG.RefreshUINow(); T.step(0.5)
      T.eq(#cards(T), zones, "Zone Quests: a card for every zone of the route, with every band open")
      local every = #cards(T)
      click(T, band(20))
      T.ok(#cards(T) < every and not card(T, "Ashenvale") and RG.db.zoneFold.band20 == true, "a click on a band's label folds it away, and that's remembered")
      click(T, band(20))
      local before = #cards(T)
      T.ok(before == every and card(T, "Ashenvale"), "and another brings it back")
      local z
      for _, c in ipairs(cards(T)) do if not c.card.picked then z = z or c end end
      if z then
        local zone = z.card.key
        click(T, z)
        T.ok(RG.FollowZone() == zone and RG.TrackerView() == "zone", "a zone card makes the tracker follow that zone")
        T.ok(#cards(T) == before and card(T, zone) and card(T, zone).card.picked, "the cards stay, with that one lit")
        T.ok(not chip(T, "All Zones"), "and there is no page of the zone's steps to come back from")
        T.ok(clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame.show), "\n")):find(zone, 1, true), "the panel shows the zone it follows")
        RG.SetZonePick(nil); T.step(0.5)
      end
      click(T, chip(T, "Ordered Guide"))
      -- a zone's line says where it is in a few words: its notes are in the tooltip, not a paragraph on the page
      local longest = 0
      for _, fr in ipairs(frames(T)) do
        local sub = rawget(fr, "sub")
        if sub and fr:IsVisible() and rawget(fr, "kind") == "item" and sub:IsShown() then longest = math.max(longest, #clean(sub:GetText() or "")) end
      end
      T.ok(longest < 160, "no paragraph under a zone's name (the longest line is " .. longest .. " letters)")
      open(T, "flights")
      T.ok(T.W.G.WaypathFrame.show:IsShown(), "flight paths have the panel")
      T.ok(not chip(T, "Learned") and not chip(T, "All") and not chip(T, "Maps"), "no filter chips on flight paths")
      -- two groups: the ones to learn, open, and the ones you have, folded away until you click their label
      RG.db.fps = { ["Orgrimmar, Durotar"] = true }; RG.fpVer = (RG.fpVer or 0) + 1; RG.db.flightFold = nil
      RG.RefreshUINow(); T.step(0.5)
      local function label(start)
        for _, f in ipairs(frames(T)) do
          local h = rawget(f, "head")
          if h and rawget(f, "kind") == "head" and f:IsVisible() and clean(h:GetText()):sub(1, #start) == start then return f end
        end
      end
      -- (the ones to learn by continent, yours open and the other folded; a line each, in columns: the review of 2026-12-09)
      T.ok(label("KALIMDOR") and label("EASTERN KINGDOMS") and label("LEARNED  \194\183  1"), "the ones to learn by continent, and the ones you have, each under its label")
      T.ok(page(T):find("Devrak", 1, true) and not page(T):find("Doras", 1, true), "to learn is open, learned is folded")
      T.ok(not page(T):find("fly there once", 1, true), "no hint at the foot of flight paths")
      -- a click picks a flight path for the panel there and then (no wait for a double-click, no queued redraw)
      local f = T.W.G.WaypathFrame
      local function row(name)
        for _, fr in ipairs(frames(T)) do
          local l = rawget(fr, "line")
          if type(l) == "table" and type(l.cells) == "table" and fr:IsVisible() and clean(l.cells[1]) == name then return fr end
        end
      end
      local r = row("Camp Taurajo")
      T.ok(r, "a row for Camp Taurajo")
      if r then
        r:GetScript("OnClick")(r, "LeftButton")
        T.eq(RG.UIState.flightSel, "Camp Taurajo", "a click picks a flight path at once")
        T.eq(clean(f.show.title:GetText()), "Camp Taurajo", "and the panel shows it straight away")
        T.step(0.5)
      end
      -- the smallest window keeps the panel, at its full width (its buttons stay side by side): the list gives up the room
      local w0, h0 = f:GetWidth(), f:GetHeight()
      f:SetSize(700, 480); RG.UIRelayout(); RG.RefreshUINow(); T.step(0.5)
      local pw = f.show:GetWidth() or 0
      T.ok(f.show:IsShown() and pw == 300, "the smallest window keeps the panel, as wide as ever (" .. pw .. ")")
      local guide, pin
      for _, b in ipairs(f.acts.btns) do
        if b:IsShown() then
          local t = clean(b.t:GetText())
          if t == "Guide Me There" then guide = b elseif t == "Pin on the Map" then pin = b end
        end
      end
      -- (whether they stand side by side depends on the text size: at the usual one they do; here only that neither hangs out)
      T.ok(guide and pin and (pin:GetRight() or 9999) <= (f:GetRight() or 0) and (guide:GetRight() or 9999) <= (f:GetRight() or 0), "its two buttons inside the window")
      T.ok((f.show:GetLeft() or 0) - (f:GetLeft() or 0) >= 76 + 300, "with room for the list beside it")
      T.ok(page(T):find("Guide Me There", 1, true) and page(T):find("Crossroads", 1, true), "its buttons in it, the list still there")
      T.ok(not page(T):find("Devrak", 1, true), "and a row's line is down to its zone, so it stays one line")
      f:SetSize(w0, h0); RG.UIRelayout(); RG.RefreshUINow(); T.step(0.5)
      click(T, label("LEARNED"))
      T.ok(page(T):find("Doras", 1, true) and RG.db.flightFold.learned == false, "a click on Learned opens it, and that's remembered")
      click(T, label("KALIMDOR"))
      T.ok(not page(T):find("Devrak", 1, true) and page(T):find("Doras", 1, true), "and a click on the other folds it away")
      click(T, label("LEARNED"))
      RG.UISetPageSearch("devrak"); T.step(0.5)
      T.ok(page(T):find("Devrak", 1, true), "a search finds a flight path in a folded group")
      RG.UISetPageSearch(""); T.step(0.5)
      -- learned by the game's own names: Moonglade's flight path is "Moonglade", and Mount Hyjal has two
      RG.db.fps = { ["Moonglade"] = true, ["Summit of Eternity, Mount Hyjal"] = true }; RG.fpVer = RG.fpVer + 1
      local known, hyjal = {}, 0
      for _, e in ipairs(RG.FlightList()) do
        known[e.node] = e.known
        if e.zone == "Mount Hyjal" then hyjal = hyjal + 1 end
      end
      T.eq(known["Moonglade"], true, "Moonglade's flight path is known by the name the game gives it")
      T.eq(hyjal, 2, "Mount Hyjal has both its flight paths")
      T.ok(known["Summit of Eternity"] == true and known["Tainted Foothills"] == false, "and learning one of them doesn't tick off the other")
      RG.db.fps, RG.db.flightFold = nil, nil; RG.fpVer = RG.fpVer + 1
      noError(T, "flights")
      open(T, "guide")
      T.ok(not chip(T, "Favourites"), "no favourites filter on the gear guide")
      T.ok(not chip(T, "Quest") and not chip(T, "All sources") and not chip(T, "Slot by slot"), "no filters on the gear guide: it's always slot by slot")
      T.ok(not page(T):find("Not an upgrade", 1, true), "nothing on the gear guide that isn't an upgrade")
      noError(T, "gear guide")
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
    name = "questing-page",
    ranking = true,   -- (the zone ranking's own guide: without the planned order of zones, RG.TRY.list)
    about = "Journey > Questing's three buttons are what the tracker follows (the lit one is the tracker's, whichever side changed it; a click switches the tracker and brings it back on screen), with no strip, stop browser or list of steps of its own; the Ordered Guide is the route a line a zone, a click fills the panel; My Quest Log is your quests zone by zone, a click points the arrow and fills the panel (the user's call, 2026-12-05)",
    race = "Orc", class = "WARRIOR", level = 53,
    run = function(T)
      local RG = T.RG
      local f
      local function panel() return clean(table.concat(T.W.visibleTexts(f.show), "\n")) end
      -- the lit buttons, as the page drew them
      local function lit()
        local out = {}
        for _, name in ipairs({ "Ordered Guide", "Zone Quests", "My Quest Log" }) do
          local c = chip(T, name)
          if c and c.on then out[#out + 1] = name end
        end
        return table.concat(out, ", ")
      end
      -- a visible row of the list by what its name says
      local function rowOf(kind, field, words)
        for _, r in ipairs(T.W.frames()) do
          local fs = rawget(r, field)
          if r:IsVisible() and rawget(r, "kind") == kind and fs and fs:IsShown() and clean(fs:GetText() or ""):upper():find(words:upper(), 1, true) then return r end
        end
      end
      RG.SetRouteMode("guide", true); T.step(0.5)
      open(T, "route")
      f = T.W.G.WaypathFrame
      T.eq(lit(), "Ordered Guide", "the lit button is the guide the tracker follows")
      T.ok(not f.hero:IsShown(), "no strip saying where you're heading")
      T.ok(not f.search:IsShown(), "no search box of the route's steps")
      local txt = page(T)
      T.ok(txt:upper():find("NOW", 1, true) and txt:find(" / ", 1, true), "the Ordered Guide is the route, a line a zone with how far it is")
      -- (a line has its levels in a box, not a map or a key before it; the dungeons for your level are a group of their own:
      -- the user's ask of 2026-12-05)
      local lines, boxed, dungeonFirst = 0, 0, false
      for _, r in ipairs(T.W.frames()) do
        local e = rawget(r, "entry")
        if r:IsVisible() and rawget(r, "kind") == "route" and e then
          lines = lines + 1
          local b = r.ctl and r.ctl.route and rawget(r.ctl.route, "badge")
          if b and b:IsShown() and clean(b.t:GetText() or ""):find("%d") and not r.icon:IsShown() then boxed = boxed + 1 end
        end
      end
      T.ok(lines > 0 and boxed == lines, "every line has its levels in a box and no picture (" .. boxed .. " of " .. lines .. ")")
      T.ok(txt:upper():find("DUNGEONS FOR YOUR LEVEL", 1, true), "the dungeons for your level are a group of their own")
      T.ok(not txt:find("Go now", 1, true) and not txt:find("Head over at level", 1, true), "and none says Go now or Head over at level")
      T.ok(not txt:find("Pick up ", 1, true) and not txt:find("quests done", 1, true) and not txt:find("Show one step at a time", 1, true), "with no steps or quests under a zone")
      T.ok(not txt:find("Skip Step", 1, true) and not txt:find("Report Step", 1, true) and not txt:find("Follow the Arrow", 1, true), "and no buttons for the step you're on")
      T.ok(f.show:IsShown() and panel() ~= "", "the panel shows the zone the tracker follows")
      -- a click on another zone's line shows it in the panel
      local other
      for _, r in ipairs(T.W.frames()) do
        local e = rawget(r, "entry")
        if not other and r:IsVisible() and rawget(r, "kind") == "route" and rawget(r, "onClick") and e then
          local name = e.r.zone
          if name ~= "" and not panel():find(name, 1, true) then other = { row = r, name = name } end
        end
      end
      if T.ok(other, "another zone of the route has a line") then
        other.row.onClick(); T.step(0.5)
        T.ok(panel():find(other.name, 1, true), "a click on a zone's line shows it in the panel (" .. other.name .. ")")
      end
      -- the tracker's own menu changes the page too: one choice, not two (the user's recording, 2026-12-05)
      RG.SetTrackerView("log"); T.step(1)
      T.eq(lit(), "My Quest Log", "My Quest Log picked on the tracker: its button is the lit one here")
      T.ok(not page(T):upper():find("COMING UP", 1, true), "and the page is the quest log, not the route")
      RG.SetTrackerView("gear"); T.step(1)
      T.eq(lit(), "", "the tracker on the Gear Guide: none of the three is lit")
      -- a click switches the tracker, and brings it back when it was hidden or folded
      RG.db.tracker = false; RG.db.trackerCollapsed = true; RG.RefreshTracker(); T.step(0.5)
      click(T, chip(T, "Zone Quests"))
      T.eq(RG.TrackerView(), "zone", "a click on Zone Quests switches the tracker")
      T.eq(lit(), "Zone Quests", "and lights its button")
      T.ok(RG.Opt("tracker") and not RG.db.trackerCollapsed and T.W.G.WaypathTracker:IsShown(), "and brings the hidden tracker back, open")
      T.ok(#cards(T) > 0, "Zone Quests is the zones' cards")
      -- My Quest Log: your quests by zone
      click(T, chip(T, "My Quest Log"))
      T.eq(RG.TrackerView(), "log", "a click on My Quest Log switches the tracker")
      T.ok(page(T):find("No quests in your log", 1, true), "an empty log says so")
      T.Wd.state.done[5155] = nil
      local ok1 = T.accept(5155)   -- Forces of Jaedenar (Felwood)
      local ok2 = T.accept(6162)   -- A Husband's Last Battle (Felwood)
      T.ok(ok1 and ok2, "two Felwood quests accepted")
      RG.RefreshUINow(); T.step(0.5)
      txt = page(T)
      T.ok(txt:find("Forces of Jaedenar", 1, true) and txt:find("A Husband's Last Battle", 1, true), "your quests are listed")
      -- (the game files a quest under its zone in the quest log; the stand-in log has no zones, so they share one label)
      T.ok(rowOf("head", "head", "\194\183  2"), "under a label for their zone, with how many")
      T.ok(not txt:upper():find("YOUR TRIP", 1, true) and not txt:upper():find("THIS STOP NEEDS", 1, true) and not txt:upper():find("NEW QUESTS NEAR YOU", 1, true), "with no trip of stops, stop's needs or quests near you")
      local row = rowOf("sub", "title", "A Husband's Last Battle")
      if T.ok(row, "a quest has a line") then
        T.ok(clean(row.sub:GetText() or "") ~= "", "with what's still to do under its name (" .. clean(row.sub:GetText() or "") .. ")")
        -- (its level in a box where the game's "?" was, and not in brackets before its name: the user's ask, 2026-12-05)
        local b = row.ctl and row.ctl.badge
        T.ok(b and b:IsShown() and clean(b.t:GetText() or ""):find("^%d+$") and not row.icon:IsShown(), "its level is in a box, with no picture")
        T.ok(not clean(row.title:GetText() or ""):find("[", 1, true), "and not in brackets before its name (" .. clean(row.title:GetText() or "") .. ")")
        T.Wd.state.waypoint = nil
        row.onClick(); T.step(0.5)
        T.ok(panel():find("A Husband's Last Battle", 1, true) and panel():upper():find("OBJECTIVES", 1, true), "a click shows the quest in the panel, with its objectives")
        local q
        for _, e in ipairs(RG.MyQuests()) do if e.id == 6162 then q = e end end
        T.ok(q and q.wp and T.near(T.arrow(), q.wp, 1), "and points the arrow at it")
        T.ok(page(T):find("Follow the Arrow", 1, true) and page(T):find("Open in Quest Log", 1, true), "the panel has its two buttons")
      end
      -- a zone's quests fold under its label
      local head = rowOf("head", "head", "\194\183  2")
      if T.ok(head and rawget(head, "onClick"), "a zone's label folds") then
        head.onClick(); T.step(0.5)
        T.ok(not page(T):find("Forces of Jaedenar", 1, true), "a click folds its quests away")
        RG.db.questFold = nil; RG.RefreshUINow(); T.step(0.5)
      end
      noError(T, "Questing")
      RG.SetRouteMode("guide", true)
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
