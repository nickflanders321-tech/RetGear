-- The Gear Guide in the main window: the panel of Gear > Current Gear (WearPage.lua). It was a tab of its own, a list of
-- rows slot by slot, until the user's review of 2026-12-05 ("The Gear Guide could just be the right panel suggesting
-- all of the items"). Click a slot's card and the panel lists every piece that beats what you wear there, a card each;
-- click a card and the panel's buttons act on it, with no pop-up (Where to Get It opens that). The 2nd spec's page does
-- the same over its set. The stat weights are in Settings, Gear, not on the gear pages (their call of 2026-12-04).
local BRUTE_HAMMER = 15464   -- a two-hander in your bags
local IRON_HELM = 7915       -- a helm in your bags
local WITCHBLADE = 13964     -- a one-hander: another piece for the main hand

local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function page(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), "\n")) end
local function panel(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame.show), "\n")) end
-- a visible button whose words read text
local function button(T, text)
  for _, c in ipairs(T.W.frames()) do
    local t = rawget(c, "t")
    if c:IsVisible() and type(t) == "table" and t.GetText and clean(t:GetText()):upper() == text:upper() and c:GetScript("OnClick") then return c end
  end
end
-- the page's frames by their line: a slot's card ("wearslot", "wearslot2": its slot), an upgrade's card in the panel
-- ("wearup": its item), in the order they're drawn
local function lined(T, key)
  local out = {}
  for _, f in ipairs(T.W.frames()) do
    local l = rawget(f, "line")
    if type(l) == "table" and l.key == key and f:IsVisible() then out[#out + 1] = f end
  end
  return out
end
local function tile(T, inv, key)
  for _, f in ipairs(lined(T, key or "wearslot")) do if f.line.slot == inv then return f end end
end
local function card(T, id)
  for _, f in ipairs(lined(T, "wearup")) do if f.line.itemID == id then return f end end
end
local function click(T, f, btn) local fn = f and f:GetScript("OnClick"); if fn then fn(f, btn or "LeftButton") end; T.step(0.5) end
local function firstError(T) local e = T.RG.db.errors and T.RG.db.errors[1]; return e and tostring(e.msg) or nil end

return {
  {
    name = "gear-guide-click",
    about = "the Gear Guide is Current Gear's panel: its old name opens that page; the panel lists the picked slot's upgrades as cards, the biggest gain first and picked; a click on another card picks it at once with no pop-up, and Where to Get It opens where it comes from; a click on another slot's card shows that slot's; no Tune Weights button: the stat weights are in Settings, Gear, whose Edit opens them",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      local RG, G = T.RG, T.W.G
      T.give(BRUTE_HAMMER); T.give(IRON_HELM); T.step(1)
      RG.ItemInfo(WITCHBLADE); T.step(1)
      local hammer = { id = BRUTE_HAMMER, link = T.link(BRUTE_HAMMER), slot = "2H", lvl = 30, how = "Bags", src = "In your bags", zone = "", live = "bags" }
      local helm = { id = IRON_HELM, link = T.link(IRON_HELM), slot = "Head", lvl = 30, how = "Bags", src = "In your bags", zone = "", live = "bags" }
      local blade = { id = WITCHBLADE, slot = "Main Hand", lvl = 30, how = "Quest", src = "A quest (Someone)", zone = "" }
      -- (a known answer: the hammer +120, the blade +60, the helm +25, nothing the tracker picks first)
      local gc, gd, gs = RG.GearCandidates, RG.GuideDelta, RG.GearStatus
      RG.GearCandidates = function() return { hammer, helm, blade }, 0 end
      RG.GuideDelta = function(g) return (g == hammer and 120) or (g == blade and 60) or (g == helm and 25) or nil end
      RG.GearStatus = function() return { slots = {}, atBest = 0, total = 0 } end
      local s = RG.UIState
      s.wearSel, s.wearUp, s.wearOff, s.gearSpec2 = nil, nil, nil, nil
      RG.ShowTab("guide"); RG.RefreshUINow(); T.step(0.5)
      T.eq(s.tab, "gear", "the Gear Guide's old name opens Current Gear")
      T.eq(clean(G.WaypathFrame.subBtns.gear.text:GetText()), "Current Gear", "the tab is Current Gear")
      T.eq(rawget(G.WaypathFrame.subBtns, "guide") and G.WaypathFrame.subBtns.guide:IsShown() or false, false, "and there's no Gear Guide tab")
      T.ok(panel(T):upper():find("UPGRADES FOR YOUR MAIN HAND", 1, true), "the panel is the main hand's Gear Guide")
      local cards = lined(T, "wearup")
      T.eq(#cards, 2, "a card for each piece that beats what you hold: the two-hander and the one-hander")
      local ch, cb = card(T, BRUTE_HAMMER), card(T, WITCHBLADE)
      if T.ok(ch and cb, "the hammer's and the blade's") then
        T.ok(ch.line.right == "+120" and cb.line.right == "+60", "each with its gain")
        T.ok(ch:GetTop() > cb:GetTop(), "the biggest gain first")
        T.ok(ch.line.picked and not cb.line.picked, "and picked")
        click(T, cb)
        T.eq(s.wearUp and s.wearUp[16], WITCHBLADE, "a click picks the blade")
        cb = card(T, WITCHBLADE)
        T.ok(cb and cb.line.picked, "its card is the picked one straight away")
        T.ok(not (G.WaypathSourceFrame and G.WaypathSourceFrame:IsShown()), "with no pop-up")
      end
      T.eq(button(T, "Tune Weights"), nil, "no Tune Weights in the panel")
      local where = button(T, "Where to Get It")
      if T.ok(where, "Where to Get It is in the panel") then
        click(T, where); T.step(0.5)
        T.ok(G.WaypathSourceFrame and G.WaypathSourceFrame:IsShown(), "and opens where the picked piece comes from")
        if G.WaypathSourceFrame then G.WaypathSourceFrame:Hide() end
      end
      -- another slot's card: its upgrades
      click(T, tile(T, 1))
      T.eq(s.wearSel, 1, "a click on the head's card picks the head")
      T.ok(panel(T):upper():find("UPGRADES FOR YOUR HEAD", 1, true) and card(T, IRON_HELM) ~= nil and card(T, BRUTE_HAMMER) == nil,
        "and the panel lists the head's upgrades: the helm")
      T.ok(button(T, "Equip now") ~= nil, "a piece in your bags has Equip now")
      -- the stat weights: Settings, Gear
      RG.db.settingsCat = "gear"; RG.ShowTab("settings"); T.step(0.5)
      T.ok(page(T):find("Stat weights", 1, true), "Settings, Gear has the stat weights")
      local edit = button(T, "Edit")
      if T.ok(edit, "with an Edit button") then
        click(T, edit); T.step(0.5)
        T.ok(G.WaypathWeightEditor and G.WaypathWeightEditor:IsShown(), "which opens the weight editor")
        if G.WaypathWeightEditor then G.WaypathWeightEditor:Hide() end
      end
      RG.db.settingsCat = nil
      RG.GearCandidates, RG.GuideDelta, RG.GearStatus = gc, gd, gs
      s.wearSel, s.wearUp = nil, nil
      T.eq(firstError(T), nil, "no error")
    end,
  },
  {
    name = "gear-guide-more",
    about = "a slot with more upgrades than the panel has room for: the cards that fit, then a line that brings the next ones, and one that goes back to the best",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      local RG = T.RG
      local ids = { 15464, 7915, 13964, 16684, 16682, 16686, 13938, 12543, 18691, 13001, 11832, 16687, 10762, 16685, 14152, 13968, 11904, 226929, 22403, 18372 }
      local list = {}
      for i, id in ipairs(ids) do
        RG.ItemInfo(id)
        list[i] = { id = id, slot = "Head", lvl = 30, how = "Quest", src = "Quest " .. i .. " (Someone)", zone = "", gain = 100 - i }
      end
      T.step(1)
      local gc, gd, gs = RG.GearCandidates, RG.GuideDelta, RG.GearStatus
      RG.GearCandidates = function() return list, 0 end
      RG.GuideDelta = function(g) return g.gain end
      RG.GearStatus = function() return { slots = {}, atBest = 0, total = 0 } end
      local s = RG.UIState
      s.wearSel, s.wearUp, s.wearOff, s.gearSpec2 = 1, nil, nil, nil
      RG.ShowTab("gear"); RG.RefreshUINow(); T.step(0.5)
      local first = lined(T, "wearup")
      T.ok(#first > 0 and #first < #list, "the panel shows the cards that fit (" .. #first .. " of " .. #list .. ")")
      T.eq(first[1] and first[1].line.itemID, ids[1], "the best first")
      local more
      for _, f in ipairs(lined(T, "panelmore")) do more = f end
      if T.ok(more and clean(more.line.title) == "Show " .. (#list - #first) .. " more", "a line under them: Show " .. (#list - #first) .. " more") then
        click(T, more)
        local nextCards = lined(T, "wearup")
        T.eq(nextCards[1] and nextCards[1].line.itemID, ids[#first + 1], "which brings the next ones")
        -- to the end of the list, then back
        for _ = 1, 20 do
          local m = lined(T, "panelmore")[1]
          if not (m and clean(m.line.title):find("^Show ")) then break end
          click(T, m)
        end
        local back = lined(T, "panelmore")[1]
        if T.ok(back and clean(back.line.title) == "Back to the best", "at the end: Back to the best") then
          click(T, back)
          T.eq(lined(T, "wearup")[1] and lined(T, "wearup")[1].line.itemID, ids[1], "which goes back to the top")
        end
      end
      RG.GearCandidates, RG.GuideDelta, RG.GearStatus = gc, gd, gs
      s.wearSel, s.wearOff = nil, nil
      T.eq(firstError(T), nil, "no error")
    end,
  },
  {
    name = "gear-guide-2nd-spec",
    about = "a Mage levelling Arcane with a Frost set: Frost scores with the class's weights (it has none of its own; every Frost piece scored 0); Current Gear's Frost switch shows the Frost set on the same sheet, each slot saying what's next, and the panel lists what beats the set's piece as cards, no piece the game can't load, a click picking one, with its gain over the set; the Frost switch has Sim me and no line over the sheet",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local s = RG.UIState
      RG.SetMainSpec("arcane"); RG.SetSecondSpec("frost"); T.step(0.5)
      local frost = RG.SecondSpecActive()
      if not T.ok(frost and frost.key == "frost", "Frost is the 2nd spec") then return end
      local w = RG.SpecWeights(frost)
      T.ok(w and next(w) ~= nil, "Frost has stat weights (the class's) when you level as Arcane")
      local scored
      for _, g in ipairs(RG.SpecGuide(frost)) do
        local link = T.link(g.id)
        if link then scored = RG.SpecScore(link, frost); break end
      end
      T.ok(scored and scored > 0, "the first piece on the Frost list scores for Frost (" .. tostring(scored) .. ")")
      s.gearSpec2, s.wearSel2, s.wearUp, s.wearOff = true, nil, nil, nil
      RG.ShowTab("guide"); RG.RefreshUINow(); T.step(1)
      RG.RefreshUINow(); T.step(1)
      T.eq(s.tab, "gear", "the Gear Guide's old name opens Current Gear, on the Frost set")
      local p = page(T)
      T.ok(not p:find("Levels %d+%-%d+") and not p:find("Show the list for every level", 1, true), "slot by slot, not level by level")
      T.ok(not p:find("Loading item", 1, true), "no piece the game can't load")
      T.eq(#lined(T, "wearslot2"), 17, "the Frost set, a card a slot")
      T.ok(p:upper():find("FROST SET, YOUR 2ND SPEC", 1, true) and p:find("Frost Score", 1, true), "under its title: the Frost set's score")
      -- a slot with something to get: its card names it, and the panel lists what beats the set's piece
      local picked
      for _, f in ipairs(lined(T, "wearslot2")) do if f.line.picked then picked = f end end
      T.ok(picked and picked.line.state == "now" and picked.line.next, "the panel opens on a slot with an upgrade, named on its card (" .. tostring(picked and picked.line.next) .. ")")
      T.ok(panel(T):upper():find("UPGRADES FOR YOUR FROST SET", 1, true), "the panel: upgrades for your Frost set")
      local cards = lined(T, "wearup")
      T.ok(#cards > 0 and cards[1].line.picked, "a card each, the first one picked (" .. #cards .. ")")
      for _, c in ipairs(cards) do
        if not c.line.right:find("^%+%d+$") then T.ok(false, "each with its gain over the Frost set (" .. tostring(c.line.right) .. ")"); break end
      end
      -- a slot with more than one: a click picks another
      local many
      for _, f in ipairs(lined(T, "wearslot2")) do
        if not many then
          click(T, f)
          if #lined(T, "wearup") > 1 then many = f end
        end
      end
      if T.ok(many, "a slot with more than one piece to pick from") then
        local other = lined(T, "wearup")[2]
        local id = other.line.itemID
        click(T, other)
        local now
        for _, c in ipairs(lined(T, "wearup")) do if c.line.itemID == id then now = c end end
        T.ok(now and now.line.picked, "a click picks the piece")
      end
      -- the Frost switch's chips
      T.ok(button(T, "Sim me") ~= nil, "Current Gear's Frost switch has Sim me")
      T.ok(not p:find("Your Frost set", 1, true) and not p:find("never sold", 1, true), "and no line over the sheet")
      s.gearSpec2, s.wearSel2, s.wearUp = nil, nil, nil
      T.eq(firstError(T), nil, "no error")
    end,
  },
}
