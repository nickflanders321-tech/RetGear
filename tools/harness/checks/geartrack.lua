-- Gear on the tracker (GearTrack.lua): the Gear Guide view in the tracker's menu (last, under Professions), its errands
-- in the order of the trip with the first one as the card, and on the other views an upgrade in your bags as one line
-- that a click puts on.
-- Which piece is best for a slot is RG.GearStatus's job (the gear lists know better two-handers than the hammer at 30):
-- these checks give it a known answer, the hammer in your bags, and test what the tracker does with it.
local BRUTE_HAMMER = 15464   -- a two-hander the bot met at level 30 (checks/bugs.lua)

local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
-- the tracker's line whose text matches, as the button it is
local function line(T, pat)
  local tr = T.G.WaypathTracker
  for _, b in pairs(tr and tr.rowList or {}) do
    if b:IsShown() and b.text and clean(b.text:GetText()):find(pat) then return b end
  end
end
local function refresh(T) if T.RG.GearErrandsReset then T.RG.GearErrandsReset() end T.RG.RefreshTracker(); T.step(1) end
-- RG.GearStatus with one slot: the main hand, whose next upgrade is the hammer in your bags until you wear it
local function knownPick(T)
  local RG = T.RG
  RG.GearStatus = function()
    local worn = T.Inv.equip[16]
    local e = { slot = 16, link = worn and T.link(worn) or nil, score = 0 }
    if worn ~= BRUTE_HAMMER then
      e.next = { g = { id = BRUTE_HAMMER, link = T.link(BRUTE_HAMMER), slot = "2H", lvl = 30, how = "Bags", src = "In your bags", zone = "", live = "bags" },
        d = 120, soon = true }
    end
    return { slots = { e }, atBest = e.next and 0 or 1, total = 1 }
  end
end

-- ...and with a second slot: a helm in your bags for the head (RG.GearStatus lists the head first, the tracker the
-- weapon first)
local IRON_HELM = 7915
local function twoPicks(T)
  local RG = T.RG
  RG.GearStatus = function()
    local slots = {}
    local head = { slot = 1, link = nil, score = 0 }
    if T.Inv.equip[1] ~= IRON_HELM then
      head.next = { g = { id = IRON_HELM, link = T.link(IRON_HELM), slot = "Head", lvl = 30, how = "Bags", src = "In your bags", zone = "", live = "bags" }, d = 25, soon = true }
    end
    local hand = { slot = 16, link = T.Inv.equip[16] and T.link(T.Inv.equip[16]) or nil, score = 0 }
    if T.Inv.equip[16] ~= BRUTE_HAMMER then
      hand.next = { g = { id = BRUTE_HAMMER, link = T.link(BRUTE_HAMMER), slot = "2H", lvl = 30, how = "Bags", src = "In your bags", zone = "", live = "bags" }, d = 120, soon = true }
    end
    slots[1], slots[2] = head, hand
    local best = (head.next and 0 or 1) + (hand.next and 0 or 1)
    return { slots = slots, atBest = best, total = 2 }
  end
end
local function card(T) T.RG.RefreshStepView(); T.step(0.2); return T.G.WaypathStepView end
-- what the game's tooltip says, a line each (left and right)
local function tipText(T)
  local tt, out = T.G.GameTooltip, {}
  for i = 1, tt:NumLines() do
    local l, r = T.G["GameTooltipTextLeft" .. i], T.G["GameTooltipTextRight" .. i]
    out[#out + 1] = clean(l and l:GetText()) .. " " .. clean(r and r:GetText())
  end
  return table.concat(out, "\n")
end

return {
  {
    name = "gear-needs-profession",
    about = "a piece that takes a profession to wear (Rose Colored Goggles: Engineering 230 in WoW Forever, no level needed) is no upgrade for a character without the skill, and counts again once they have it",
    race = "Orc", class = "HUNTER", level = 5,
    run = function(T)
      local RG = T.RG
      local GOGGLES = 10503
      -- the tooltip's line is read; a level line is no skill
      local m = RG.ReadAside({ { leftText = "Rose Colored Goggles" }, { leftText = "Requires Engineering (230)" } }, "Hunter")
      T.ok(m.skill and m.skill.name == "Engineering" and m.skill.rank == 230, "Requires Engineering (230) is read from the tooltip")
      T.ok(not RG.ReadAside({ { leftText = "Requires Level 40" } }, "Hunter").skill, "Requires Level 40 is no profession")
      -- (the fake game's tooltips have no such line: the goggles get one, before the game knows them)
      local TI = T.W.apis.C_TooltipInfo
      local orig = TI.GetHyperlink
      TI.GetHyperlink = function(link, ...)
        local d = orig(link, ...)
        if d and d.id == GOGGLES and d.lines and #d.lines > 0 then d.lines[#d.lines + 1] = { leftText = "Requires Engineering (230)" } end
        return d
      end
      T.give(GOGGLES); T.step(1)
      local link = T.link(GOGGLES)
      RG.CompareReset()
      T.ok(not RG.SkillAllows(link), "without Engineering you can't wear them")
      T.eq(RG.Compare(link), nil, "so they're no upgrade")
      local profs = RG.Professions
      RG.Professions = function() return { Engineering = { rank = 230, max = 300 } } end
      RG.CompareReset()
      T.ok(RG.SkillAllows(link) and RG.Compare(link) ~= nil, "with Engineering 230 they count again")
      RG.Professions = profs
      TI.GetHyperlink = orig
      RG.CompareReset()
    end,
  },
  {
    name = "gear-guide-slots",
    about = "the Gear Guide view lists one upgrade a slot, weapons first and then head to toe; the card's Skip moves on to the next slot, which comes back with Unskip, a click on its box, or once you level up; the slot boxes are labelled",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      local RG = T.RG
      T.give(BRUTE_HAMMER); T.give(IRON_HELM)
      twoPicks(T)
      RG.SetTrackerView("gear"); T.step(1)
      refresh(T)
      local list = RG.GearErrands()
      T.eq(#list, 2, "two slots with an upgrade")
      T.ok(list[1] and list[1].slot == 16 and list[2] and list[2].slot == 1, "the weapon first, then the head (" .. tostring(list[1] and list[1].slot) .. ", " .. tostring(list[2] and list[2].slot) .. ")")
      T.ok(T.trackerFind("Equip  ·  in your bags"), "a line says what to do and where")
      -- the card: the hammer, with its icon, and Skip
      local sv = card(T)
      T.ok(sv and sv:IsShown() and sv.gIcon and sv.gIcon:IsShown(), "the card shows the item's icon")
      T.ok(sv and sv.skip:IsShown(), "and a Skip button")
      local p = RG.GearFocus()
      T.ok(p and p.slotID == 16 and p.link, "the card is the weapon (" .. tostring(p and p.slotID) .. ")")
      -- pointing at the icon shows the item and what it costs or where it comes from
      if sv and sv.gIcon then
        sv.gIcon:GetScript("OnEnter")(sv.gIcon); T.step(0.1)
        local tip = tipText(T)
        T.ok(T.G.GameTooltip:IsShown() and tip:find("Brute Hammer", 1, true), "pointing at the icon shows the item")
        T.ok(tip:find("Gain", 1, true) and tip:find("+120", 1, true) and tip:find("in your bags", 1, true), "then its gain and where it is (" .. tip:gsub("\n", " | ") .. ")")
        sv.gIcon:GetScript("OnLeave")(sv.gIcon)
      end
      -- the boxes: one a slot, labelled
      local labels = {}
      for _, b in ipairs(RG.GearStripBoxes()) do if b:IsShown() then labels[#labels + 1] = b.label:GetText() end end
      T.eq(table.concat(labels, " "), "2H He", "a labelled box for each slot, in the same order")
      -- Skip: on to the head
      sv.skip:GetScript("OnClick")(sv.skip, "LeftButton"); T.step(0.5); refresh(T)
      list = RG.GearErrands()
      T.ok(#list == 1 and list[1].slot == 1, "after Skip the head is first, and the weapon is gone")
      sv = card(T)
      T.ok(RG.GearFocus() and RG.GearFocus().slotID == 1, "the card is the head")
      T.ok(sv.unskip:IsShown(), "Unskip shows")
      -- Unskip brings it back
      sv.unskip:GetScript("OnClick")(sv.unskip, "LeftButton"); T.step(0.5); refresh(T)
      T.eq(RG.GearErrands()[1].slot, 16, "Unskip brings the weapon back")
      -- a right-click on the card skips too; a click on its box brings it back
      sv = card(T)
      sv:GetScript("OnClick")(sv, "RightButton"); T.step(0.5); refresh(T)
      T.eq(RG.GearErrands()[1].slot, 1, "a right-click on the card skips it")
      local box
      for _, b in ipairs(RG.GearStripBoxes()) do if b:IsShown() and b.label:GetText() == "2H" then box = b end end
      T.ok(box and box.info and box.info.state == "skip", "its box says it's skipped")
      if box then
        box:GetScript("OnEnter")(box); T.step(0.1)
        T.ok(tipText(T):find("Skipped: Brute Hammer", 1, true), "and so does its tooltip")
        box:GetScript("OnLeave")(box)
        box:GetScript("OnClick")(box, "LeftButton"); T.step(0.5); refresh(T)
      end
      T.eq(RG.GearErrands()[1].slot, 16, "a click on its box brings it back")
      -- skipped, then a level up: it comes back by itself
      RG.GearSkipFocus(); refresh(T)
      T.eq(RG.GearErrands()[1].slot, 1, "skipped again")
      T.setLevel(31); refresh(T)
      T.eq(RG.GearErrands()[1].slot, 16, "after a level up the weapon is back")
      -- the boxes are the Gear Guide view's alone
      RG.SetTrackerView("guide"); T.step(1); refresh(T)
      T.eq(#RG.GearStripBoxes(), 0, "no slot boxes on the guide's tracker")
    end,
  },
  {
    name = "gear-guide-view",
    about = "the tracker's menu ends with Professions, then Gear Guide; the Gear Guide view lists an upgrade in your bags as its first errand, the card says Equip, and a click on it puts it on",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      local RG = T.RG
      -- the menu, in order
      local names = {}
      local show = RG.ShowMenu
      RG.ShowMenu = function(list) for _, e in ipairs(list) do names[#names + 1] = (clean(e[1]):gsub("^%s+", "")) end end
      RG.TrackerModeMenu(nil)
      RG.ShowMenu = show
      T.eq(names[#names - 1], "Professions", "Professions is second to last in the menu")
      T.eq(names[#names], "Gear Guide", "Gear Guide is last")
      T.eq(names[1], "Ordered Guide", "the Ordered Guide is still first")
      -- a two-hander in the bags is read as a candidate from your bags
      T.give(BRUTE_HAMMER)
      if RG.GearSourcesChanged then RG.GearSourcesChanged() end
      local fromBags = false
      for _, g in ipairs((RG.GearCandidates())) do if g.id == BRUTE_HAMMER and g.live == "bags" then fromBags = true end end
      T.ok(fromBags, "the hammer in your bags is a candidate, from your bags")
      knownPick(T)
      RG.SetTrackerView("gear"); T.step(1)
      T.eq(RG.TrackerView(), "gear", "the tracker follows your gear")
      T.eq(RG.ModeName(), "Gear Guide", "and says so")
      refresh(T)
      local list = RG.GearErrands()
      T.ok(#list > 0 and list[1].kind == "equip", "the first errand puts on what's in your bags (" .. tostring(list[1] and list[1].kind) .. ")")
      T.ok(T.trackerFind("To do"), "the To do section is on the tracker")
      T.ok(T.trackerFind("Brute Hammer"), "with the hammer")
      T.ok(T.trackerFind("Slots"), "and your slots at a glance")
      local p = RG.GearFocus()
      T.ok(p and p.verb == "Equip" and p.act, "the card is the hammer, to equip (" .. tostring(p and p.verb) .. ")")
      T.ok(not T.trackerFind("Class quests"), "no class quests in the Gear Guide view")
      -- the card's click puts it on
      if p and p.act then p.act(); T.step(1) end
      T.eq(T.Inv.equip[16], BRUTE_HAMMER, "a click on the card put the hammer on")
      refresh(T)
      T.ok(T.trackerFind("Nothing to get right now"), "then nothing is left to get")
      -- the menu goes back to the route
      RG.SetTrackerView("guide"); T.step(1)
      T.ok(RG.TrackerView() ~= "gear", "picking the guide leaves the Gear Guide view")
    end,
  },
  {
    name = "gear-bag-line",
    about = "on the route's tracker an upgrade in your bags is one line: a click puts it on; right-click hides it",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      local RG = T.RG
      RG.SetTrackerView("guide"); T.step(1)
      T.give(BRUTE_HAMMER)
      knownPick(T)
      refresh(T)
      local b = line(T, "Brute Hammer")
      T.ok(b, "the hammer has a line on the guide's tracker")
      if not b then return end
      T.ok(clean(b.right and b.right:GetText()):find("Equip"), "it says Equip")
      -- right-click: not now
      b:GetScript("OnClick")(b, "RightButton"); T.step(1); refresh(T)
      T.ok(not line(T, "Brute Hammer"), "a right-click hides it")
      RG.db.gearNotNow = nil
      refresh(T)
      b = line(T, "Brute Hammer")
      T.ok(b, "it's back once forgotten")
      if b then b:GetScript("OnClick")(b, "LeftButton"); T.step(1) end
      T.eq(T.Inv.equip[16], BRUTE_HAMMER, "a click put the hammer on")
      refresh(T)
      T.ok(not line(T, "Brute Hammer"), "and the line is gone once it's on")
    end,
  },
}
