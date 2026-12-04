-- The Tier sets page (TierPage.lua, RaidUI.lua, RaidTiers.lua, TierData.lua): Tier 0 and 0.5, the tier sets WoW Forever
-- has (Tiers 1 to 3 are from Molten Core, Blackwing Lair, Ahn'Qiraj and Naxxramas, raids WoW Forever doesn't have: the
-- user's pick of 2026-12-04).
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function frame(T) return T.W.G.WaypathFrame end
local function page(T) return clean(table.concat(T.W.visibleTexts(frame(T)), "\n")) end
local function broke(T)
  local e = T.RG.db.errors and T.RG.db.errors[1]
  return page(T):find("This page hit an error", 1, true) and "page error" or (e and tostring(e.msg)) or nil
end
local function lines(T, key)
  local out = {}
  for _, f in ipairs(T.W.frames()) do
    local l = rawget(f, "line")
    if type(l) == "table" and f:IsVisible() and l.key == key then out[#out + 1] = f end
  end
  return out
end
local function click(T, f, button) local fn = f and f:GetScript("OnClick"); if fn then fn(f, button or "LeftButton") end; T.step(0.5) end
local function chip(T, label)
  for _, f in ipairs(T.W.frames()) do
    local l = rawget(f, "label")
    if type(l) == "string" and l:sub(1, #label) == label and f:IsVisible() then return f end
  end
end
local function button(T, text)
  for _, f in ipairs(T.W.frames()) do
    local t = rawget(f, "t")
    if f:IsVisible() and type(t) == "table" and t.GetText and clean(t:GetText()):upper():sub(1, #text) == text:upper() and f:GetScript("OnClick") then return f end
  end
end
local function open(T, tier)
  local RG = T.RG
  RG.ShowTab("tiers")
  RG.UIState.tierSet, RG.UIState.tierView, RG.UIState.tierOpen = nil, nil, nil
  RG.RefreshUINow(); T.step(0.5)
  if tier then click(T, chip(T, tier .. "  ")) end
end
-- the lines of the card under the opened piece, as "words | right"
local function detail(T)
  local out = {}
  for _, f in ipairs(T.W.frames()) do
    local e = rawget(f, "row")
    if type(e) == "table" and f:IsVisible() then out[#out + 1] = clean((e.head or e.t or "") .. " | " .. (e.r or "")) end
  end
  return table.concat(out, "\n")
end
local function line(T, key, title)
  for _, f in ipairs(lines(T, key)) do if f.line.title == title or f.line.sub:find(title, 1, true) then return f end end
end

return {
  {
    name = "tier-sources",
    about = "every class has Tier 0 and 0.5 and no other tier (their raids aren't in WoW Forever), and every piece of a Paladin's says where it comes from",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
    run = function(T)
      local RG = T.RG
      local other, classes = {}, 0
      for class, sets in pairs(RG.TIER_SETS) do
        classes = classes + 1
        for _, set in ipairs(sets) do
          if set.tier ~= "Tier 0" and set.tier ~= "Tier 0.5" then other[#other + 1] = class .. " " .. set.tier end
        end
      end
      T.eq(classes, 9, "every class has its tier sets")
      T.eq(table.concat(other, ", "), "", "and none but Tier 0 and 0.5")
      local tiers = {}
      for _, set in ipairs(RG.TierList()) do
        tiers[#tiers + 1] = set.tier
        for _, id in ipairs(set.ids) do
          local where = RG.TierWhere(id)
          T.ok(where.places[1] ~= nil, set.tier .. " " .. id .. " has a place")
        end
      end
      T.eq(table.concat(tiers, ", "), "Tier 0, Tier 0.5", "a Paladin's Tier Sets: Tier 0, then 0.5")
    end,
  },
  {
    name = "tier-pieces",
    about = "the set as the character sheet: each piece's card says where and who; the next one is shown in the panel, a click shows another with its drop chance and guides you there; a dungeon piece opens its dungeon's page",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
    run = function(T)
      local RG = T.RG
      open(T, "Tier 0")
      local rows = lines(T, "tierpiece")
      T.eq(#rows, 8, "a card for each Tier 0 piece")
      local sp = line(T, "tierpiece", "Lightforge Spaulders")
      T.ok(sp and sp.line.sub:find("Blackrock Spire", 1, true) and sp.line.sub:find("The Beast", 1, true) and sp.line.sub:find("20%", 1, true),
        "saying the dungeon, the boss and the chance: " .. tostring(sp and sp.line.sub))
      T.ok(page(T):upper():find("LIGHTFORGE ARMOR", 1, true), "the middle names the set")
      local next
      for _, f in ipairs(rows) do if f.line.picked then next = f end end
      T.ok(next and page(T):find(next.line.title, 1, true), "the next one to get is in the panel")
      click(T, line(T, "tierpiece", "Lightforge Legplates"))
      T.ok(page(T):find("Baron Rivendare", 1, true) and page(T):find("11%", 1, true), "clicking another shows it, with its chance")
      RG.ClearWaypoint()
      local guide = button(T, "Guide me there")
      T.ok(guide, "with a button to the dungeon")
      click(T, guide); click(T, button(T, "Guide me there"))
      T.ok(RG.HasPin() and RG.Opt("arrow"), "which puts the arrow on and leaves it on")
      click(T, button(T, "Open Stratholme"))
      T.ok(RG.UIState.dp and RG.UIState.dp.tab == "bosses", "and opens the dungeon's page at its bosses")
      T.eq(RG.DungeonBosses(RG.UIState.dp.name)[RG.UIState.dp.boss].n, "Baron Rivendare", "on that boss")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "tier-tabs",
    about = "Gear > Tier Sets has a tab for Tier 0 and one for Tier 0.5, and no other tier; the tracker's Going for list the same",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      open(T, nil)
      T.ok(chip(T, "Tier 0  ") ~= nil and chip(T, "Tier 0.5  ") ~= nil, "a tab for Tier 0 and one for Tier 0.5")
      for _, t in ipairs({ "Tier 1  ", "Tier 2  ", "Tier 2.5  ", "Tier 3  " }) do T.eq(chip(T, t), nil, "none for " .. t) end
      local tiers = {}
      for _, e in ipairs(RG.GearGoalList()) do if (e.key or ""):find("^tier:") then tiers[#tiers + 1] = e.key end end
      T.eq(table.concat(tiers, ", "), "tier:Tier 0, tier:Tier 0.5", "the tracker can go for Tier 0 or 0.5")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "tier-places",
    about = "Where to go groups what you still need by dungeon, most first, and each line opens the piece; a tab a tier, no All sets",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
    run = function(T)
      local RG = T.RG
      open(T, "Tier 0")
      click(T, chip(T, "Where to go"))
      local p = page(T)
      T.ok(p:upper():find("STRATHOLME", 1, true) and p:find("pieces for you", 1, true), "the dungeons, with how many pieces each")
      local way = lines(T, "tierway")[1]
      RG.ClearWaypoint(); if way then click(T, way) end
      T.ok(RG.HasPin(), "the way there is a click")
      local baron
      for _, f in ipairs(lines(T, "tierplace")) do if f.line.title == "Baron Rivendare" then baron = f end end
      T.ok(baron and baron.line.sub:find("Lightforge Legplates", 1, true), "each boss with what it holds")
      if baron then click(T, baron) end
      T.ok(not RG.UIState.tierView and page(T):upper():find("LIGHTFORGE LEGPLATES", 1, true), "a click opens the piece")
      T.ok(not chip(T, "All sets"), "no All sets: a tab a tier")
      for i = 1, #RG.TierList() do
        for _, v in ipairs({ false, "places" }) do
          RG.UIState.tierSet, RG.UIState.tierView = i, v or nil; RG.RefreshUINow(); T.step(0.2)
        end
      end
      RG.ShowItemSource(RG.TierSource(16728)); T.step(0.5)
      local pop = clean(table.concat(T.W.visibleTexts(T.W.G.WaypathSourceFrame), "\n"))
      local _, times = pop:gsub("Drops from", "")
      T.ok(times == 1 and pop:find("Baron Rivendare", 1, true), "the pop-up says it once: " .. pop:gsub("\n", " | "):sub(1, 160))
      T.eq(broke(T), nil, "no error")
    end,
  },
}
