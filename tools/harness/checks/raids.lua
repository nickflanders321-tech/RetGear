-- Journey > Raids (RaidsPage.lua): Raid Prep became Raids (the user's pick of 2026-12-04): a card a raid; a raid's page
-- with its Bosses (every piece for your class, boss by boss), Best for each slot and, for Onyxia's Lair, Attunement
-- (Raid Prep's chain, which its old name still opens); every piece can go in one of your goal sets.
local ARCANIST_CROWN = 16795   -- Garr, Molten Core (Tier 1)
local RING_OF_SPELL_POWER = 19147

local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function frame(T) return T.W.G.WaypathFrame end
local function page(T) return clean(table.concat(T.W.visibleTexts(frame(T)), "\n")) end
local function broke(T)
  local e = T.RG.db.errors and T.RG.db.errors[1]
  return page(T):find("This page hit an error", 1, true) and "page error" or (e and tostring(e.msg)) or nil
end
local function click(T, f, btn) local fn = f and f:GetScript("OnClick"); if fn then fn(f, btn or "LeftButton") end; T.step(0.5) end
-- a button on the page, by the start of its words
local function button(T, text)
  for _, f in ipairs(T.W.frames()) do
    local t = rawget(f, "t")
    if f:IsVisible() and type(t) == "table" and t.GetText and clean(t:GetText()):upper():sub(1, #text) == text:upper() and f:GetScript("OnClick") then return f end
  end
end
local function chip(T, label)
  for _, f in ipairs(T.W.frames()) do
    local l = rawget(f, "label")
    if type(l) == "string" and l:sub(1, #label) == label and f:IsVisible() then return f end
  end
end
local function itemRow(T, id)
  for _, f in ipairs(T.W.frames()) do
    if rawget(f, "itemID") == id and f:IsVisible() and rawget(f, "onClick") then return f end
  end
end
local function menuButton(T, text)
  for _, b in ipairs(rawget(T.G.WaypathMenu, "btns") or {}) do
    if b:IsShown() and clean(b.t:GetText()):find(text, 1, true) then return b end
  end
end

return {
  {
    name = "raids-cards",
    about = "Journey's Raid Prep tab is Raids: a card a raid, Onyxia's saying where its attunement stands; Raid Prep's old name opens Onyxia's Lair's Attunement tab",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      RG.ShowTab("raids"); T.step(1)
      T.eq(RG.UIState.tab, "raids", "the Raids tab")
      local p = page(T)
      for _, r in ipairs({ "Molten Core", "Onyxia's Lair", "Blackwing Lair", "Zul'Gurub", "Ruins of Ahn'Qiraj", "Temple of Ahn'Qiraj", "Naxxramas" }) do
        T.ok(p:find(r, 1, true), "a card for " .. r)
      end
      T.ok(p:find("Attunement: 0 of", 1, true), "Onyxia's Lair's card says where its attunement stands")
      T.ok(not p:find("Raid Prep", 1, true), "no Raid Prep tab")
      RG.ShowTab("raidprep"); T.step(1)
      T.ok(RG.UIState.tab == "raids" and RG.UIState.raidOpen == "Onyxia's Lair" and RG.UIState.raidSub == "attune", "Raid Prep's old name opens Onyxia's Lair's Attunement tab")
      T.ok(page(T):find("Drakefire Amulet", 1, true), "with the Drakefire Amulet's chain")
      local follow = button(T, "Follow on the tracker")
      T.ok(follow ~= nil, "and the panel's Follow on the tracker")
      click(T, follow)
      T.eq(RG.TrackerView(), "raid", "which switches the tracker to raid prep")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "raids-bosses",
    about = "a raid's Bosses tab: its bosses in order with every piece they drop for your class; a click fills the panel; Add to a goal set puts a piece in the slot it fills, and its line says so",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      for _, g in ipairs(RG.RaidList()) do RG.RequestItem(g.id) end
      T.step(2)
      local set = RG.NewGoalSet("Molten Core")
      RG.ShowRaid("Molten Core", "bosses"); T.step(1)
      local p = page(T):upper()
      for _, b in ipairs({ "LUCIFRON", "MAGMADAR", "GARR", "BARON GEDDON", "RAGNAROS" }) do T.ok(p:find(b, 1, true), "the boss " .. b) end
      T.ok(p:find("ITS OTHER CREATURES", 1, true), "and the raid's trash")
      local crown = itemRow(T, ARCANIST_CROWN)
      T.ok(crown ~= nil, "the Arcanist Crown has its line")
      click(T, crown)
      T.eq(RG.UIState.raidPiece, ARCANIST_CROWN, "a click picks it")
      T.ok(page(T):find("Garr", 1, true), "the panel says Garr drops it")
      T.ok(button(T, "Add to a goal set") and button(T, "Go for Tier 1"), "with Add to a goal set and Go for Tier 1")
      RG.RaidsPage.addMenu(ARCANIST_CROWN); T.step(0.3)
      local menu = clean(table.concat(T.W.visibleTexts(T.G.WaypathMenu), " | "))
      T.ok(menu:find("Molten Core", 1, true) and menu:find("Pre-raid", 1, true) and menu:find("New goal set", 1, true), "the menu: your sets, Pre-raid and a new set")
      click(T, menuButton(T, "Molten Core"))
      T.eq(RG.GoalSetItem(set.id, 1), ARCANIST_CROWN, "it goes in the set's head slot")
      RG.RaidsPage.addMenu(RING_OF_SPELL_POWER); T.step(0.3)
      click(T, menuButton(T, "Molten Core"))
      T.eq(RG.GoalSetItem(set.id, 11), RING_OF_SPELL_POWER, "a ring goes in the first ring slot")
      RG.RefreshUINow(); T.step(0.5)
      T.ok(page(T):find("in Molten Core", 1, true), "its line says it's in the set")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "raids-best",
    about = "Best for each slot over every raid (the old Upgrades), and a raid's own, draw without an error",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      RG.ShowRaid(nil); T.step(0.5)
      click(T, chip(T, "Best for Each Slot") or chip(T, "Best for each slot"))
      T.eq(RG.UIState.raidTop, "best", "the chip over the cards")
      T.eq(broke(T), nil, "every raid's best draws")
      RG.ShowRaid("Blackwing Lair", "best"); T.step(0.5)
      T.eq(RG.UIState.raidSub, "best", "a raid's own Best for each slot")
      T.eq(broke(T), nil, "and draws")
      RG.ShowRaid("Molten Core", "attune"); T.step(0.5)
      T.eq(RG.UIState.raidSub, "bosses", "a raid without an attunement chain opens on its bosses")
    end,
  },
}
