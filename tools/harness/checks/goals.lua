-- Gear goals (GearGoals.lua, BisPage.lua, GearTrack.lua): Gear > Gear Sets' Pre-raid BiS set (Waypath+'s pick for every
-- slot, your own picks on top, Reset), your own gear sets (a slot left empty stays empty), and what the tracker's Gear
-- Guide goes for (its "Going for:" line and list): Upgrades now, Pre-raid BiS, one of your sets or a tier set. A slot
-- where you wear its best in slot gets no more suggestions. The user's picks of 2026-12-03; the page under a title,
-- its new name and the list's groups are their review of 2026-12-05, and the slots as the character sheet (a card
-- each down two sides of your character, the weapons under them) their pick later that day.
local HEAD = 16686        -- Magister's Crown (Tier 0): a head piece that isn't Waypath+'s pick for a Mage
local ONE_HAND = 18372    -- Blade of the New Moon: a dagger, Immol'thar in Dire Maul
local OFF_HAND = 19311    -- a held-in-the-off-hand piece from Alterac Valley
local RING = 19325        -- a ring from Alterac Valley

local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function frame(T) return T.W.G.WaypathFrame end
local function page(T) return clean(table.concat(T.W.visibleTexts(frame(T)), "\n")) end
local function broke(T)
  local e = T.RG.db.errors and T.RG.db.errors[1]
  return page(T):find("This page hit an error", 1, true) and "page error" or (e and tostring(e.msg)) or nil
end
local function load(T, ids) for _, id in ipairs(ids) do T.RG.RequestItem(id) end; T.step(2) end
-- a button on the page with these words (the page's buttons are in title case)
local function button(T, text)
  for _, c in ipairs(T.W.frames()) do
    local t = rawget(c, "t")
    if c:IsVisible() and type(t) == "table" and t.GetText and clean(t:GetText()):upper() == text:upper() and c:GetScript("OnClick") then return c end
  end
end
local function click(T, f, btn) local fn = f and f:GetScript("OnClick"); if fn then fn(f, btn or "LeftButton") end; T.step(0.5) end
-- a frame of the page by its line (a slot's tile: key "bisslot" and its slot; a piece Change item offers: "bispick"
-- and its item; the set's title: "bistitle")
local function lined(T, key, field, value)
  for _, f in ipairs(T.W.frames()) do
    local l = rawget(f, "line")
    if type(l) == "table" and l.key == key and (field == nil or l[field] == value) and f:IsVisible() then return f end
  end
end
-- a slot's tile
local function cardOf(T, inv) return lined(T, "bisslot", "slot", inv) end
-- a piece Change item offers
local function itemRow(T, id) return lined(T, "bispick", "itemID", id) end
local function status(T, inv)
  T.RG.GearStatusInvalidate()
  for _, e in ipairs(T.RG.GearStatus().slots) do if e.slot == inv then return e end end
end
local function boxOf(T, inv)
  for _, b in ipairs(T.RG.GearStripBoxes()) do if b:IsShown() and b.info and b.info.slot == inv then return b end end
end
local function gearView(T) T.RG.SetTrackerView("gear"); T.RG.GearErrandsReset(); T.RG.RefreshTracker(); T.step(1) end

return {
  {
    name = "bis-waypath-picks",
    about = "Pre-raid best in slot: Waypath+ has a pick for every slot of a Mage from wowsims/forever's set, none of them a raid piece; no off hand next to its two-hander",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local _, _, source = RG.WaypathBis()
      T.eq(source, "wowsims", "a Mage's picks are wowsims/forever's set")
      local missing, raid = {}, {}
      for _, inv in ipairs(RG.GOAL_SLOTS) do
        local id, g, mine, why = RG.BisTarget(inv)
        if not id and why ~= "twohand" then missing[#missing + 1] = inv .. ":" .. tostring(why) end
        if g and g.how == "Raid" then raid[#raid + 1] = tostring(id) end
        T.ok(not mine, "nothing is your pick yet (" .. inv .. ")")
      end
      T.eq(table.concat(missing, " "), "", "every slot has a pick")
      T.eq(table.concat(raid, " "), "", "and none of them comes from a raid")
      local mh = RG.BisTarget(16)
      if RG.GoalIsTwoHand(mh) then
        local _, _, _, why = RG.BisTarget(17)
        T.eq(why, "twohand", "a two-hander: nothing goes in the off hand")
      end
      local r1, r2 = RG.BisTarget(11), RG.BisTarget(12)
      T.ok(r1 and r2 and r1 ~= r2, "two different rings")
    end,
  },
  {
    name = "bis-your-pick",
    about = "any item can be your pick for a slot it fits: a one-hander opens the off hand, a two-hander closes it, Waypath+'s own pick is no pick of yours, Reset puts it back",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      load(T, { HEAD, ONE_HAND, OFF_HAND, RING })
      local ok, why = RG.GoalPut("pre", 1, ONE_HAND)
      T.ok(not ok and tostring(why):find("doesn't go in your Head", 1, true), "a dagger doesn't go on your head: " .. tostring(why))
      T.ok(RG.GoalPut("pre", 16, ONE_HAND), "a one-hander in the main hand")
      local id, _, mine = RG.BisTarget(16)
      T.ok(id == ONE_HAND and mine, "it's your pick there")
      local oh, _, _, ohWhy = RG.BisTarget(17)
      T.ok(oh ~= nil or ohWhy == "open", "the off hand opens (" .. tostring(oh or ohWhy) .. ")")
      T.ok(RG.GoalPut("pre", 17, OFF_HAND), "an off hand next to it")
      T.eq(RG.BisPick(17), OFF_HAND, "your off hand pick")
      -- Waypath+'s own two-hander back: no pick of yours, and the off hand closes
      local own = RG.WaypathBis()[16]
      if own and RG.GoalIsTwoHand(own.id) then
        RG.GoalPut("pre", 16, own.id)
        T.eq(RG.BisPick(16), nil, "Waypath+'s own pick is no pick of yours")
        T.eq(RG.BisPick(17), nil, "and the two-hander clears the off hand")
        local ok2, why2 = RG.GoalPut("pre", 17, OFF_HAND)
        T.ok(not ok2 and tostring(why2):find("two-hander", 1, true), "no off hand next to a two-hander: " .. tostring(why2))
      end
      T.ok(RG.GoalPut("pre", 12, RING), "a ring in the second ring slot")
      T.eq(RG.BisPickCount(), 1, "one pick of yours")
      RG.GoalClear("pre", 12)
      T.eq(RG.BisPick(12), nil, "Reset puts Waypath+'s pick back")
      RG.GoalPut("pre", 1, HEAD); RG.GoalPut("pre", 12, RING)
      RG.GoalClearAll("pre")
      T.eq(RG.BisPickCount(), 0, "Reset all puts every slot back")
    end,
  },
  {
    name = "bis-worn-stops-suggestions",
    about = "your pick for a slot leads it on the Gear Guide (Upgrades now) while it's in your bags; once you wear it, nothing more is suggested for that slot and its box is green",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      load(T, { HEAD })
      RG.GoalPut("pre", 1, HEAD)
      T.give(HEAD)
      local e = status(T, 1)
      T.ok(e and e.next and e.next.pick and e.next.g.id == HEAD, "your pick in your bags leads the head slot")
      gearView(T)
      local list = RG.GearErrands()
      local head
      for _, x in ipairs(list.equip or {}) do if x.slot == 1 then head = x end end
      T.ok(head and head.kind == "equip" and head.tag == "YOUR PICK", "the tracker has it to put on, as your pick")
      for _, x in ipairs(list) do T.ok(x.slot ~= 1, "but putting it on is no errand") end
      T.equip(HEAD); RG.GearErrandsReset()
      e = status(T, 1)
      T.ok(e and e.bis and not e.next, "worn: the slot is at its best in slot, nothing more for it")
      gearView(T)
      local b = boxOf(T, 1)
      T.eq(b and b.info.state, "bis", "its box is green")
      for _, x in ipairs((RG.GearErrands())) do T.ok(x.slot ~= 1, "no errand for the head") end
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "bis-worn-in-the-other-slot",
    about = "a ring or trinket that is one of the pair's two best-in-slot pieces, worn in the other slot of the pair (the user's report of 2026-12-05: their first trinket's piece in the second trinket slot made the first slot Best in slot, a Carrot on a Stick in it): the slot that holds the piece is the one at its best in slot, and the other slot isn't",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      load(T, { RING })
      -- your pick for the first ring slot, worn in the second
      RG.GoalPut("pre", 11, RING)
      T.Inv.equip[11], T.Inv.equip[12] = nil, RING
      local a, b = status(T, 11), status(T, 12)
      T.ok(b and b.bis and not b.next, "the second ring slot holds the piece: it is the one at its best in slot")
      T.ok(a and not a.bis, "and the first, with nothing of the pair in it, isn't")
      T.ok(not RG.GoalSlotDone(11) and RG.GoalSlotDone(12), "RG.GoalSlotDone says the same")
      -- (the set's own view, Gear Sets' and its count: the piece is worn, whichever slot holds it)
      T.eq(RG.GoalHave(RING, 11), "worn", "Gear Sets still counts the piece as worn")
      -- in its own slot: that slot
      T.Inv.equip[11], T.Inv.equip[12] = RING, nil
      a, b = status(T, 11), status(T, 12)
      T.ok(a and a.bis and not (b and b.bis), "worn in its own slot, that slot is the one")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "goal-sets",
    about = "your own goal sets: named (no two alike), a slot at a time; a slot you leave empty stays empty; deleting the set the tracker goes for goes back to Upgrades now",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      load(T, { HEAD, RING })
      local a = RG.NewGoalSet()
      local b = RG.NewGoalSet()
      T.eq(a.name, "New set", "a new set's name")
      T.eq(b.name, "New set 2", "and the next one's")
      T.ok(RG.RenameGoalSet(a.id, "Molten Core"), "renamed")
      T.ok(not RG.RenameGoalSet(b.id, "Molten Core"), "no two sets with one name")
      T.ok(RG.GoalPut(a.id, 1, HEAD) and RG.GoalPut(a.id, 11, RING), "two pieces in the set")
      local info = RG.GearGoalInfo("set:" .. a.id)
      local slots = {}
      for inv in pairs(info.targets) do slots[#slots + 1] = inv end
      table.sort(slots)
      T.eq(table.concat(slots, " "), "1 11", "only the slots you filled")
      RG.SetGearGoal("set:" .. a.id)
      T.eq(RG.GearGoalKey(), "set:" .. a.id, "the tracker goes for it")
      local list = RG.GearErrands()
      T.eq(#list, 2, "two pieces to get, nothing for the empty slots")
      T.ok(list[1] and list[1].slot == 1 and list[1].tag == "YOUR SET", "head first, as your set's")
      RG.DeleteGoalSet(a.id)
      T.eq(RG.GearGoalKey(), "now", "deleting it goes back to Upgrades now")
      T.eq(#RG.GoalSets(), 1, "one set left")
    end,
  },
  {
    name = "goal-tracker",
    about = "the tracker's Gear Guide: the line under the header says what it goes for and opens the list of every goal, Gear sets (Pre-raid BiS, your own sets, + New gear set) before Tier sets, with no group of their own for yours (the user's review of 2026-12-05); going for Pre-raid lists its pieces slot by slot, Skip moves on, the off hand next to a two-hander is left alone",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG, G = T.RG, T.G
      gearView(T)
      T.ok(T.trackerFind("Going for: Upgrades now") ~= nil, "the line under the header: Going for: Upgrades now")
      local set = RG.NewGoalSet("Molten Core")
      RG.TrackerGearMenu(G.UIParent); T.step(0.2)
      local menu = clean(table.concat(T.W.visibleTexts(G.WaypathMenu), " | "))
      for _, want in ipairs({ "Go for which gear?", "Upgrades now", "Gear sets", "Pre-raid BiS", "Molten Core", "+ New gear set", "Tier sets", "Tier 0" }) do
        T.ok(menu:find(want, 1, true), "the list has " .. want)
      end
      -- (your sets and a new one are under Gear sets, before the tier sets; they were a group of their own at the end)
      local function at(text) return menu:find(text, 1, true) or 0 end
      T.ok(at("Gear sets") < at("Pre-raid BiS") and at("Pre-raid BiS") < at("Molten Core") and at("Molten Core") < at("+ New gear set")
        and at("+ New gear set") < at("Tier sets"), "Gear sets: Pre-raid BiS, your set, + New gear set; then Tier sets")
      T.ok(not menu:find("Your goal sets", 1, true) and not menu:find("Best in slot", 1, true), "no Your goal sets or Best in slot heading")
      local pre
      for _, b in ipairs(rawget(G.WaypathMenu, "btns") or {}) do if b:IsShown() and clean(b.t:GetText()):find("Pre-raid", 1, true) then pre = b end end
      click(T, pre)
      T.eq(RG.GearGoalKey(), "pre", "picking Pre-raid: the tracker goes for it")
      gearView(T)
      T.ok(T.trackerFind("Going for: Pre%-raid BiS") ~= nil, "the line says so")
      local list = RG.GearErrands()
      T.ok(#list > 0, "its pieces to get are listed (" .. #list .. ")")
      -- every piece is a row (the tracker's list scrolls): none left behind a "+N more" line
      local lastName, onTracker = clean(list[#list].name), false
      for _, t in ipairs(T.tracker()) do if clean(t):find(lastName, 1, true) then onTracker = true end end
      T.ok(onTracker, "the last piece to get (" .. #list .. ": " .. lastName .. ") has its row")
      T.ok(not T.trackerFind("more on "), "no \"+N more\" line")
      local f = RG.GearFocus()
      T.ok(f and f.slotID == list[1].slot, "the card is the first of them")
      local first = list[1].slot
      RG.GearSkipFocus(); T.step(0.5)
      f = RG.GearFocus()
      T.ok(f and f.slotID ~= first, "Skip moves on to the next slot")
      RG.GearUnskipLast(); T.step(0.5)
      T.eq(RG.GearFocus() and RG.GearFocus().slotID, first, "and Unskip brings it back")
      -- a click on a later row makes it the step: it goes first, the card follows it; another click puts the first back
      T.ok(#list >= 3, "three pieces or more to reorder")
      if #list >= 3 then
        local third, thirdName = list[3].slot, clean(list[3].name)
        local function rowOf(name)
          for _, f in ipairs(T.W.frames()) do
            local t = rawget(f, "text")
            if f:IsVisible() and rawget(f, "onClick") and type(t) == "table" and t.GetText and clean(t:GetText() or ""):find(name, 1, true) then return f end
          end
        end
        local row = rowOf(thirdName)
        T.ok(row ~= nil, "the third piece's row is on the tracker (" .. thirdName .. ")")
        click(T, row)
        T.eq(RG.GearFocus() and RG.GearFocus().slotID, third, "clicking it makes it the step: the card is " .. thirdName)
        T.eq((RG.GearErrands())[1].slot, third, "and it's first on the list")
        T.ok(T.trackerFind("make this the step") == nil, "(no hint text on the tracker itself)")
        local back = rowOf(clean((RG.GearErrands())[2].name))
        click(T, back)
        T.eq(RG.GearFocus() and RG.GearFocus().slotID, first, "clicking the old first row brings it back")
      end
      local boxes = RG.GearStripBoxes()
      local shown = 0
      for _, b in ipairs(boxes) do if b:IsShown() then shown = shown + 1 end end
      T.eq(shown, 17, "a box for every slot")
      if RG.GoalIsTwoHand(RG.BisTarget(16)) then
        local b = boxOf(T, 17)
        T.eq(b and b.info.state, "off", "the off hand next to a two-hander: left alone")
      end
      RG.TrackerGearMenu(G.UIParent); T.step(0.2)
      local new
      for _, b in ipairs(rawget(G.WaypathMenu, "btns") or {}) do if b:IsShown() and clean(b.t:GetText()):find("New gear set", 1, true) then new = b end end
      click(T, new)
      T.eq(#RG.GoalSets(), 2, "+ New gear set makes one")
      T.eq(RG.UIState.tab, "bis", "and opens it on the Gear Sets tab")
      T.ok(RG.GoalSet(RG.UIState.bisWhere) ~= nil and RG.UIState.bisWhere ~= set.id, "on the new set")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "goal-tier",
    about = "going for a tier set: its pieces you don't wear, each with where it comes from (Tier 0: the dungeons); the Tier Sets tab (a tab a tier) has a Go for button",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      RG.SetGearGoal("tier:Tier 0")
      local list = RG.GearErrands()
      T.eq(#list, 8, "Tier 0's eight pieces")
      local placed, run = 0, 0
      for _, e in ipairs(list) do
        if tostring(e.place or "") ~= "" then placed = placed + 1 end
        if e.verb == "Run" then run = run + 1 end
      end
      T.eq(placed, 8, "each one says where")
      T.ok(run >= 5, "most of them a dungeon run (" .. run .. ")")
      RG.ShowTab("tiers"); T.step(0.5)
      T.eq(RG.UIState.tab, "tiers", "the Tier Sets tab")
      local sets = RG.TierList()
      for i, s in ipairs(sets) do if s.tier == "Tier 0.5" then RG.UIState.tierSet = i end end
      RG.RefreshUINow(); T.step(0.5)
      local go = button(T, "Go for Tier 0.5")
      T.ok(go ~= nil, "its button: Go for Tier 0.5")
      click(T, go)
      T.eq(RG.GearGoalKey(), "tier:Tier 0.5", "the tracker goes for Tier 0.5")
      T.eq(RG.TrackerView(), "gear", "on its Gear Guide view")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "goal-boss-card",
    about = "a piece a boss drops (the user's picks of 2026-12-10): the Gear Guide's card is the boss, with the chance, the dungeon and the piece under them; its row names the dungeon and the boss, with the chance under the slot where \"group\" was",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG, G = T.RG, T.G
      RG.SetGearGoal("tier:Tier 0")
      gearView(T)
      local list = RG.GearErrands()
      local crown
      for _, e in ipairs(list) do if e.id == 16686 then crown = e end end
      T.ok(crown ~= nil, "Magister's Crown is to get")
      local d = crown and crown.drops and crown.drops[1]
      T.eq(d and d.who, "Darkmaster Gandling", "its boss")
      T.eq(d and d.place, "Scholomance", "its dungeon")
      T.eq(d and RG.TierChance(d.chance), "11%", "its chance")
      T.ok((d and d.display or 0) > 0, "and the boss's picture")
      T.eq(crown and clean(crown.rowLine), "Scholomance  \194\183  Darkmaster Gandling", "the row's line: the dungeon and the boss")
      local row
      for _, t in ipairs(T.tracker()) do if clean(t):find("Scholomance  \194\183  Darkmaster Gandling", 1, true) then row = t end end
      T.ok(row ~= nil, "which is on the tracker")
      T.ok(T.trackerFind("11%%") ~= nil, "with the chance")
      T.ok(not T.trackerFind("Head  ?\194\183  ?group"), "and no \"group\" beside the slot")
      -- the card: the first piece to get
      local f = RG.GearFocus()
      T.ok(f and f.drops and f.drops[1], "the card's piece has its boss")
      local card = clean(table.concat(T.W.visibleTexts(G.WaypathStepView), " | "))
      local boss = f and f.drops and f.drops[1] or {}
      T.ok(card:find(tostring(boss.who), 1, true), "the card names the boss (" .. tostring(boss.who) .. ")")
      T.ok(card:find(tostring(boss.place), 1, true), "and the dungeon (" .. tostring(boss.place) .. ")")
      T.ok(card:find(tostring(RG.TierChance(boss.chance)), 1, true), "and the chance")
      T.ok(card:find(tostring(f and f.plainName), 1, true), "and the piece")
      T.ok(not card:find("Run  \194\183  ", 1, true), "without the old line (Run, the dungeon)")
      -- how many times you've killed its boss while going for it (the user's ask, 2026-12-13): the game sends both events
      -- for one kill; another boss counts for nothing here
      T.eq(RG.GearKills(16686, "Darkmaster Gandling"), 0, "no kills yet")
      T.ok(not T.trackerFind("1 kill"), "and no count on the row")
      T.W.fire("ENCOUNTER_END", 1, "Darkmaster Gandling", 1, 5, 1); T.W.fire("BOSS_KILL", 1, "Darkmaster Gandling")
      T.W.fire("ENCOUNTER_END", 2, "Hogger the Tester", 1, 5, 1)
      T.W.fire("ENCOUNTER_END", 3, "Darkmaster Gandling", 1, 5, 0)   -- (a wipe)
      T.step(1)
      T.eq(RG.GearKills(16686, "Darkmaster Gandling"), 1, "one kill counted once")
      gearView(T)
      T.ok(T.trackerFind("1 kill") ~= nil, "the row says 1 kill")
      local crown2
      for _, e in ipairs(RG.GearErrands()) do if e.id == 16686 then crown2 = e end end
      RG.GearMakeFirst(crown2); T.step(1)
      card = clean(table.concat(T.W.visibleTexts(G.WaypathStepView), " | "))
      T.ok(card:find("Scholomance  \194\183  killed once", 1, true), "the card says killed once (" .. card:sub(1, 200) .. ")")
      -- (a piece you have is let go at the next kill)
      local count = RG.ItemCount
      RG.ItemCount = function(id, bank) if id == 16686 then return 1 end return count(id, bank) end
      RG.GearBossDown("Ras Frostwhisper")
      RG.ItemCount = count
      T.eq(RG.db.gearKills[16686], nil, "a piece you have starts again at 0")
      -- a piece from a quest or a vendor has no boss
      RG.SetGearGoal("pre")
      gearView(T)
      for _, e in ipairs(RG.GearErrands()) do
        if e.kind ~= "dungeon" and e.kind ~= "raid" then T.eq(e.drops, nil, tostring(e.plainName) .. " (" .. tostring(e.kind) .. "): no boss") end
      end
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "bis-page",
    about = "Gear > Gear Sets (it was Best in Slot): the sets as chips, the set's title with a dot a slot and how many you have, a card for every slot laid out as the character sheet (seven down each side of your character, the right side's icons on the outside, the weapons across the bottom; no column of counts), a piece you wear saying Best in slot with a tick in place of where it comes from, a click on a slot fills the panel, Change item offers what fits as tiles (an item ID finds any item) and a click makes it your pick, marked on its tile; Reset; a new set gets its name in a box, which goes once it's named, and Rename brings it back; Go for it",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      load(T, { HEAD })
      RG.ShowBestInSlot("pre"); T.step(1)
      -- (a window the size of the user's, wide enough for the cards' words: a narrow one has the slots as icons alone)
      local fr = T.W.G.WaypathFrame
      local function resize(w, h, ts)
        fr:SetSize(w, h); RG.db.textSize = ts
        RG.FitMainWindow(); RG.UIRelayout(); RG.RefreshUINow(); T.step(0.5)
      end
      resize(1206, 777, 0.9)
      T.eq(clean(T.W.G.WaypathFrame.subBtns.bis.text:GetText()), "Gear Sets", "the tab is Gear Sets")
      local p = page(T)
      for _, want in ipairs({ "Pre-Raid Best in Slot", "HEAD", "NECK", "WAND", "TRINKET 2" }) do
        T.ok(p:find(want, 1, true), "the page shows " .. want)
      end
      T.ok(p:upper():find("PRE-RAID BIS", 1, true) and p:upper():find("+ NEW GEAR SET", 1, true), "its chips: Pre-Raid BiS and + New Gear Set")
      -- (the title took the middle column's place, and the small print under the sheet went)
      local title = lined(T, "bistitle")
      T.ok(title and title.line.right:match("^%d+ of %d+$"), "the title counts the set's pieces you have (" .. tostring(title and title.line.right) .. ")")
      local dots = 0
      for _, d in ipairs(title and title.pips or {}) do if d:IsShown() then dots = dots + 1 end end
      local slots = 0
      for _, inv in ipairs(RG.GOAL_SLOTS) do if RG.BisTarget(inv) then slots = slots + 1 end end
      T.eq(dots, slots, "with a dot for each of its slots")
      T.ok(not p:find("Your picks  ", 1, true) and not p:find("of 17 slots", 1, true), "no column of counts in the middle")
      T.ok(not p:find("Reset puts Waypath", 1, true), "and no line of small print under the tiles")
      local tiles = 0
      for _, inv in ipairs(RG.GOAL_SLOTS) do if cardOf(T, inv) then tiles = tiles + 1 end end
      T.eq(tiles, 17, "a tile for every slot")
      local head = cardOf(T, 1)
      T.ok(head ~= nil and head.line.right == "To get", "the head has its tile, to get")
      -- (the character sheet, in a window the size of the user's: the head tops the left side and the hands end it,
      -- the waist tops the right side with your character between the two, the weapons in a row underneath)
      local neck, hands, waist, trinket, main, off, wand = cardOf(T, 2), cardOf(T, 10), cardOf(T, 6), cardOf(T, 14), cardOf(T, 16), cardOf(T, 17), cardOf(T, 18)
      head = cardOf(T, 1)
      if T.ok(head and neck and hands and waist and trinket and main and off and wand, "the sheet's corners and the weapons have their cards") then
        local function under(f, top) return f:GetTop() < top:GetTop() - 5 and math.abs(f:GetLeft() - top:GetLeft()) < 2 end
        T.ok(under(neck, head) and under(hands, neck), "the left side runs down from the head to the hands")
        T.ok(math.abs(waist:GetTop() - head:GetTop()) < 2 and under(trinket, waist), "the right side from the waist, level with the head, to the 2nd trinket")
        T.ok(waist.iconHit:GetLeft() > waist:GetLeft() + waist:GetWidth() / 2 and head.iconHit:GetLeft() < head:GetLeft() + head:GetWidth() / 2,
          "the right side's icons on the outside edge, as the left side's are")
        local box = RG.GearSheet.box
        T.ok(box and box:IsVisible() and box:GetLeft() >= head:GetRight() and box:GetRight() <= waist:GetLeft() and box:GetWidth() > 80,
          "your character stands between the two sides")
        T.ok(box and box.m.rgBare, "wearing only the set: what you have on comes off first")
        -- (the tabard's box is always under your character on a set: No tabard when you have none)
        local tb = box and box.tab
        T.ok(tb and tb:IsVisible() and clean(tb.text:GetText()) == "No tabard" and not tb.mark:IsShown() and not box.m.rgTabard,
          "with no tabard anywhere, the box under your character says No tabard")
        click(T, tb)
        T.ok(not RG.db.sheetNoTabard, "and a click on it does nothing")
        -- (a guild tabard in your bags: the model tries it on)
        T.give(5976); RG.RefreshUINow(); T.step(0.5)
        box = RG.GearSheet.box; tb = box and box.tab
        T.ok(tb and clean(tb.text:GetText()) == "Tabard" and tb.mark:IsShown() and tostring(box.m.rgTabard):find("item:5976", 1, true),
          "a tabard in your bags: Tabard, ticked, your character wearing it")
        -- (one you wear: ticked by default; a click takes it off the model and back)
        T.equip(5976); RG.RefreshUINow(); T.step(0.5)
        box = RG.GearSheet.box; tb = box and box.tab
        if T.ok(tb and tb:IsVisible() and clean(tb.text:GetText()) == "Tabard", "with a tabard on, a Tabard box under your character") then
          T.ok(tb.mark:IsShown() and box.m.rgTabard, "ticked by default, the model keeping it")
          T.ok(tb:GetBottom() >= box:GetBottom() and box.m:GetBottom() >= tb:GetTop() - 1, "in a strip under the model, not over it")
          local key = box.key
          click(T, tb)
          T.ok(not tb.mark:IsShown() and not box.m.rgTabard and box.key ~= key and RG.db.sheetNoTabard, "a click: no tabard, the model dressed again")
          RG.RefreshUINow(); T.step(0.5)
          T.ok(not RG.GearSheet.box.tab.mark:IsShown(), "and it stays so on a redraw")
          click(T, tb)
          T.ok(tb.mark:IsShown() and box.m.rgTabard and not RG.db.sheetNoTabard, "a second click puts it back")
        end
        -- (the weapons' arrows beside it, the user's ask of 2026-12-05: main and off hand, the wand, put away, round
        -- again; each straight onto the model, no new one)
        box = RG.GearSheet.box
        local cy = box and box.cyc
        -- (the harness's set: a staff, no off hand)
        local held = (box and box.weap and box.weap[17]) and "Main & off hand" or "Main hand"
        if T.ok(cy and cy:IsVisible() and clean(cy.text:GetText()) == held, "the weapons' arrows under your character: " .. held .. " (" .. tostring(cy and cy.text:GetText()) .. ")") then
          T.ok(cy:GetBottom() >= box:GetBottom() and box.m:GetBottom() >= cy:GetTop() - 1 and (not tb or math.abs(cy:GetBottom() - tb:GetBottom()) < 1 or cy:GetTop() <= tb:GetBottom() + 1),
            "in the strip with the tabard's box")
          local key, seen = box.key, {}
          for _ = 1, 3 do click(T, cy.next); seen[#seen + 1] = clean(cy.text:GetText()) end
          T.eq(table.concat(seen, ", "), "Wand, Sheathed, " .. held, "the arrow goes round: the wand, put away, back in hand")
          T.ok(box.key == key, "without a new model")
          click(T, cy.prev)
          T.ok(clean(cy.text:GetText()) == "Sheathed" and RG.db.sheetWeapons == "sheathed", "the other arrow goes back, and it's kept")
          RG.RefreshUINow(); T.step(0.5)
          T.ok(clean(RG.GearSheet.box.cyc.text:GetText()) == "Sheathed", "through a redraw")
          click(T, cy.mid)
          T.ok(clean(cy.text:GetText()) == held and RG.db.sheetWeapons == nil, "a click on the words goes on too")
        end
        T.ok(main:GetTop() < hands:GetBottom() and math.abs(off:GetTop() - main:GetTop()) < 2 and math.abs(wand:GetTop() - main:GetTop()) < 2
          and off:GetLeft() > main:GetLeft() and wand:GetLeft() > off:GetLeft(), "and the three weapons in a row under them")
      end
      -- (a smaller window, the user's of 2026-12-05: the slots as icons down each side, your character still between
      -- them, the weapons as three icons under your character)
      resize(760, 520, 1.2)
      head, waist, hands = cardOf(T, 1), cardOf(T, 6), cardOf(T, 10)
      main, off, wand = cardOf(T, 16), cardOf(T, 17), cardOf(T, 18)
      local box = RG.GearSheet.box
      if T.ok(head and waist and hands and main and off and wand and box, "the small sheet has its cards and your character") then
        T.ok(math.abs(head:GetWidth() - head:GetHeight()) < 1 and math.abs(waist:GetWidth() - waist:GetHeight()) < 1 and not head.name:IsShown(),
          "in a small window the slots are icons alone (square, no words)")
        T.ok(math.abs(waist:GetTop() - head:GetTop()) < 2 and hands:GetTop() < head:GetTop() - 5 and math.abs(hands:GetLeft() - head:GetLeft()) < 2,
          "the left side down from the head, the right from the waist")
        T.ok(box:IsVisible() and box:GetLeft() >= head:GetRight() and box:GetRight() <= waist:GetLeft() and box:GetWidth() > 80,
          "with your character between them")
        T.ok(main:GetTop() < hands:GetBottom() and math.abs(off:GetTop() - main:GetTop()) < 2 and math.abs(wand:GetTop() - main:GetTop()) < 2
          and main:GetLeft() >= box:GetLeft() - 1 and wand:GetRight() <= box:GetRight() + 1, "the weapons in a row under your character")
        local wrist = cardOf(T, 9)
        T.ok(wrist and wrist.iconHit:GetLeft() >= wrist:GetLeft() and wrist.iconHit:GetRight() <= wrist:GetRight(), "each icon still shows its tooltip")
      end
      resize(1206, 777, 0.9)
      -- (dragging the window's size: your character stays through the steps, and comes again for the last size once
      -- it has held a moment)
      do
        local box = RG.GearSheet.box
        local key0 = box and box.key
        for i = 1, 4 do
          fr:SetSize(1206 + 12 * i, 777 + 6 * i); RG.FitMainWindow(); RG.UIRelayout(); RG.RefreshUINow(); T.step(0.1)
        end
        T.ok(box and box:IsVisible() and box.key == key0, "dragging the window's size, your character isn't loaded anew at every step")
        T.step(0.6)
        T.ok(box and box.key ~= key0 and tostring(box.key):find(math.floor(box:GetWidth()) .. "x", 1, true),
          "and is loaded for the new size once it holds (" .. tostring(box and box.key):match("|(%d+x%d+)$") .. ")")
        resize(1206, 777, 0.9)
      end
      head = cardOf(T, 1)
      click(T, head)
      T.eq(RG.UIState.bisSel, 1, "a click picks the slot")
      click(T, button(T, "Change item"))
      T.eq(RG.UIState.bisPick, 1, "Change item lists what goes on your head")
      T.ok(page(T):upper():find("PICK YOUR HEAD", 1, true), "under its heading")
      RG.UIState.bisFind = tostring(HEAD); RG.RefreshUINow(); T.step(0.5)
      local row = itemRow(T, HEAD)
      T.ok(row ~= nil, "an item ID finds the item, a tile like the slots'")
      click(T, row)
      T.eq(RG.BisPick(1), HEAD, "a click makes it your pick")
      T.eq(RG.UIState.bisPick, nil, "and goes back to the set")
      head = cardOf(T, 1)
      T.ok(head and head.line.mine and head.line.right == "Your pick", "its tile says Your pick")
      -- (the piece in your bags: its tile says so, and the panel puts it on, as Current Gear's does)
      T.eq(button(T, "Equip now"), nil, "no Equip now for a piece you don't have")
      T.give(HEAD); RG.UIState.bisSel = 1; RG.RefreshUINow(); T.step(0.5)
      head = cardOf(T, 1)
      T.ok(head and head.line.have == "bags" and head.line.right == "In your bags", "in your bags: its tile says so (" .. tostring(head and head.line.right) .. ")")
      do   -- (in green: it's yours, worn or not; the user's ask, 2026-12-06)
        local r, g, b = head.tag:GetTextColor()
        T.ok(math.abs(r - 0.49) < 0.01 and math.abs(g - 0.788) < 0.01 and math.abs(b - 0.541) < 0.01, "in green, like a worn one (" .. r .. "," .. g .. "," .. b .. ")")
      end
      click(T, button(T, "Equip now"))
      T.eq(T.Inv.equip[1], HEAD, "Equip now puts it on")
      RG.RefreshUINow(); T.step(0.5)
      head = cardOf(T, 1)
      -- (worn: what Current Gear says of a slot at its best in slot, a tick and Best in slot, where the piece's source
      -- was: the user's call on the mock-up, 2026-12-05)
      T.ok(head and head.line.have == "worn" and head.line.right == "Best in slot", "and worn, its card says Best in slot (" .. tostring(head and head.line.right) .. ")")
      T.ok(head and clean(head.third:GetText()) == "Best in slot" and head.tick:IsShown() and not head.tag:IsShown(),
        "on its third line with a tick, in place of where it comes from")
      click(T, button(T, "Reset"))
      T.eq(RG.BisPick(1), nil, "Reset puts Waypath+'s pick back")
      -- a new set: its name in a box, Enter keeps it and the box goes; Rename brings it back
      RG.ShowBestInSlot("new"); T.step(0.5)
      local set = RG.GoalSet(RG.UIState.bisWhere)
      T.ok(set ~= nil, "+ New gear set opens a new set")
      local function nameBox()
        for _, f in ipairs(T.W.frames()) do if rawget(f, "setId") == (set and set.id) and f:IsVisible() then return f end end
      end
      local box = nameBox()
      T.ok(box ~= nil, "with its name in a box")
      if box then
        box:SetText("Molten Core")
        local fn = box:GetScript("OnEnterPressed"); if fn then fn(box) end
        T.step(0.5)
      end
      T.eq(set and set.name, "Molten Core", "Enter keeps the new name")
      T.eq(nameBox(), nil, "and the box goes")
      title = lined(T, "bistitle")
      T.ok(title and title.line.title == "Molten Core" and title.line.sub == "Your gear set", "the set's name is the page's title")
      T.ok(page(T):find("Nothing picked", 1, true), "its slots start empty")
      -- (an empty slot: a click goes straight to what can go in it, and picking one comes back to the set)
      click(T, cardOf(T, 1))
      T.eq(RG.UIState.bisPick, 1, "a click on an empty slot opens Change item for it")
      RG.UIState.bisFind = tostring(HEAD); RG.RefreshUINow(); T.step(0.5)
      click(T, itemRow(T, HEAD))
      T.ok(RG.GoalSetItem(set.id, 1) == HEAD and RG.UIState.bisPick == nil, "a pick fills the slot and comes back to the set")
      head = cardOf(T, 1)
      T.ok(head and head.line.itemID == HEAD, "its tile shows the piece")
      click(T, button(T, "Rename"))
      T.ok(nameBox() ~= nil, "Rename brings the box back")
      local esc = nameBox() and nameBox():GetScript("OnEscapePressed")
      if esc then esc(nameBox()); T.step(0.5) end
      T.ok(nameBox() == nil and set.name == "Molten Core", "Escape leaves the name as it was")
      click(T, button(T, "Go for it"))
      T.eq(RG.GearGoalKey(), "set:" .. (set and set.id or 0), "Go for it: the tracker goes for the set")
      click(T, button(T, "Delete set"))
      T.ok(RG.GoalSet(set and set.id) ~= nil, "Delete asks once more")
      click(T, button(T, "Delete: sure?"))
      T.eq(RG.GoalSet(set and set.id), nil, "and then deletes it")
      T.eq(broke(T), nil, "no error")
    end,
  },
}
