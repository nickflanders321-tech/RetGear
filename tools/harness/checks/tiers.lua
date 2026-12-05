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
      T.ok(page(T):upper():find("LIGHTFORGE ARMOR", 1, true), "the title names the set")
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
    about = "Where to go groups what you still need by dungeon, most first: a Guide me button beside each place's name, a tile a piece with who drops it and how often; a tile's click shows it in the panel and stays; a tab a tier, no All sets",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
    run = function(T)
      local RG = T.RG
      open(T, "Tier 0")
      click(T, chip(T, "Where to go"))
      local p = page(T)
      T.ok(p:upper():find("STRATHOLME", 1, true) and p:find("pieces for you", 1, true), "the dungeons, with how many pieces each")
      T.ok(not p:find("Guide me there", 1, true), "no Guide me there rows")
      local way = lines(T, "tierway")[1]
      RG.ClearWaypoint(); if way then click(T, way) end
      T.ok(RG.HasPin(), "the way there is a click on the button beside the name")
      local baron = line(T, "tierplace", "Lightforge Legplates")
      T.ok(baron and baron.line.sub:find("Baron Rivendare 11%", 1, true), "a tile a piece, with who drops it and how often: " .. tostring(baron and baron.line.sub))
      if baron then click(T, baron) end
      T.eq(RG.UIState.tierView, "places", "a click on a tile stays on Where to go")
      T.eq(RG.TierPage.panel().title, "Lightforge Legplates", "and shows the piece in the panel")
      local again = line(T, "tierplace", "Lightforge Legplates")
      T.ok(again and again.line.picked, "its tile edged as the one picked")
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
  {
    name = "tier-places-tiles",
    about = "a Mage's Where to go (the user's screenshot of 2026-12-05): Magister's Mantle under Scholomance though no gear list carries it; a piece two bosses drop has a line each, likeliest first; world drops after the bosses; BoE tagged; Guide me turns to Guiding; a tile picked under a place steers the panel's chance and arrow there",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      for _, set in ipairs(RG.TierList()) do
        for _, id in ipairs(set.ids) do T.ok(RG.TierWhere(id).places[1] ~= nil, set.tier .. " " .. id .. " has a place") end
      end
      T.eq(RG.TierLine(RG.TierWhere(16689)), "Scholomance  \194\183  Ras Frostwhisper  \194\183  17%", "Magister's Mantle: its boss and chance from the tier data")
      open(T, "Tier 0")
      click(T, chip(T, "Where to go"))
      -- the tiles under each place, in order
      local at = {}
      for _, f in ipairs(lines(T, "tierplace")) do
        local l = f.line
        at[l.place] = at[l.place] or {}
        table.insert(at[l.place], { f = f, title = l.title, sub = l.sub, top = f:GetTop() or 0, left = f:GetLeft() or 0 })
      end
      for _, list in pairs(at) do table.sort(list, function(a, b) if math.abs(a.top - b.top) > 1 then return a.top > b.top end return a.left < b.left end) end
      local function find(place, title) for i, e in ipairs(at[place] or {}) do if e.title == title then return e, i end end end
      local mantle = find("Scholomance", "Magister's Mantle")
      T.ok(mantle and mantle.sub == "Ras Frostwhisper 17%", "the Mantle under Scholomance: " .. tostring(mantle and mantle.sub))
      local gloves = find("Scholomance", "Magister's Gloves")
      T.eq(gloves and gloves.sub, "Doctor Theolen Krastinov 14%, Scholomance Adept 5%", "the Gloves: a line for each boss, likeliest first")
      local _, belt = find("Scholomance", "Magister's Belt")
      T.eq(belt, #(at["Scholomance"] or {}), "a world drop after the bosses' pieces")
      local beltS = find("Stratholme", "Magister's Belt")
      T.ok(beltS and beltS.sub == "Crimson Battle Mage +2 3%", "a world drop's creatures, the first named: " .. tostring(beltS and beltS.sub))
      T.ok(beltS and beltS.f.d.boe and not find("Stratholme", "Magister's Boots").f.d.boe, "BoE on a piece the Auction House has too, and only there")
      -- Guide me: the arrow, then the button says Guiding (and only that place's)
      RG.ClearWaypoint()
      local ways = {}
      for _, f in ipairs(lines(T, "tierway")) do ways[f.line.title] = f end
      T.ok(ways["Stratholme"] and ways["Scholomance"] and ways["Blackrock Spire"], "a Guide me button beside each place")
      T.eq(ways["Stratholme"] and ways["Stratholme"].t:GetText(), "Guide me", "saying Guide me")
      click(T, ways["Stratholme"])
      T.ok(RG.HasPin() and RG.ArrowTarget(RG.WAYPOINTS.dungeons["Stratholme"]), "a click puts the arrow on Stratholme")
      T.eq(ways["Stratholme"].t:GetText(), "Guiding", "and the button says Guiding")
      T.eq(ways["Scholomance"].t:GetText(), "Guide me", "the others still Guide me")
      -- the Belt picked under Blackrock Spire: the panel shows it, its chance and arrow there
      click(T, find("Blackrock Spire", "Magister's Belt").f)
      T.eq(RG.UIState.tierView, "places", "a click stays on Where to go")
      local spec = RG.TierPage.panel()
      T.eq(spec.title, "Magister's Belt", "the panel shows the piece")
      local chance
      for _, s in ipairs(spec.stats or {}) do if s[1] == "Chance" then chance = s[2] end end
      T.eq(chance, "2%", "with its chance in Blackrock Spire")
      RG.ClearWaypoint()
      click(T, button(T, "Guide me there"))
      T.ok(RG.ArrowTarget(RG.WAYPOINTS.dungeons["Blackrock Spire"]), "and the panel's arrow to Blackrock Spire")
      T.ok(button(T, "Open Lower Blackrock Spire"), "and its page there")
      T.eq(broke(T), nil, "no error")
    end,
  },
}
