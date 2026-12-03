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

return {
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
