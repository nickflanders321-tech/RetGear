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
-- a tile's lines under its rule, as "Scholomance / Ras Frostwhisper 17%"
local function tileText(f)
  local out = {}
  for k = 1, f.nLines or 0 do
    local w, p = clean(f.who[k]:GetText()), clean(f.pct[k]:GetText())
    out[#out + 1] = w .. ((p ~= "") and (" " .. p) or "")
  end
  return table.concat(out, " / ")
end
local function line(T, key, title)
  for _, f in ipairs(lines(T, key)) do if f.line.title == title or f.line.sub:find(title, 1, true) then return f end end
end

return {
  {
    name = "tier-sources",
    about = "every class has Tier 0 and 0.5 and WoW Forever's own raid sets (Tier 1), none of Classic's raid tiers (their raids aren't in WoW Forever), and every piece of a Paladin's says where it comes from; a raid set piece's token is handed in to Loren Ravenlock",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
    run = function(T)
      local RG = T.RG
      local other, classes, forever = {}, 0, {}
      -- (Classic's Tier 1 to 3 sets, Molten Core's to Naxxramas's)
      local CLASSIC = { ["Lawbringer Armor"] = true, ["Judgement Armor"] = true, ["Arcanist Regalia"] = true, ["Netherwind Regalia"] = true,
        ["Cenarion Raiment"] = true, ["Battlegear of Might"] = true, ["Redemption Armor"] = true }
      for class, sets in pairs(RG.TIER_SETS) do
        classes = classes + 1
        for _, set in ipairs(sets) do
          if set.tier == "Tier 1" and not CLASSIC[set.name] then forever[class] = (forever[class] or 0) + 1
          elseif set.tier ~= "Tier 0" and set.tier ~= "Tier 0.5" then other[#other + 1] = class .. " " .. set.tier .. " " .. set.name end
        end
      end
      T.eq(classes, 9, "every class has its tier sets")
      T.eq(table.concat(other, ", "), "", "and none of Classic's raid tiers")
      local n = 0
      for _ in pairs(forever) do n = n + 1 end
      T.eq(n, 9, "every class has WoW Forever's own raid set")
      T.eq(forever.DRUID, 4, "a Druid one for each role")
      local tiers = {}
      for _, set in ipairs(RG.TierList()) do
        tiers[#tiers + 1] = set.tier
        for _, id in ipairs(set.ids) do
          local where = RG.TierWhere(id)
          T.ok(where.places[1] ~= nil, set.tier .. " " .. id .. " has a place")
        end
      end
      T.eq(table.concat(tiers, ", "), "Tier 0, Tier 0.5, Tier 1, Tier 1, Tier 1", "a Paladin's Tier Sets: Tier 0, then 0.5, then its three raid sets")
      local keys, seen = {}, {}
      for _, set in ipairs(RG.TierList()) do T.ok(not seen[set.key], "a key of its own: " .. tostring(set.key)); seen[set.key] = true end
      -- a raid set piece: its boss drops a token, Loren Ravenlock takes it with two items from a dungeon
      local helm
      for _, set in ipairs(RG.TierList()) do
        if set.name == "Justice Armor" then helm = set.ids[1] end
      end
      local where = helm and RG.TierWhere(helm)
      T.ok(where and where.token and where.token:find("Corrupted Helm", 1, true), "a raid set's helm comes from a token: " .. tostring(where and where.token))
      T.ok(where and where.places[1] and where.places[1].who == "Onyxia", "which Onyxia drops")
    end,
  },
  {
    name = "tier-forever-turnin",
    about = "a WoW Forever raid set piece (Tier 1): its boss drops a token, Loren Ravenlock in Mount Hyjal takes it with two items from a dungeon (QuestieDB has his quests for the Horde only)",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      local helm
      for _, set in ipairs(RG.TierList()) do if set.name == "Battlegear of Glory" then helm = set.ids[1] end end
      local where = helm and RG.TierWhere(helm)
      T.ok(where and where.token == "Corrupted Helm of the Harbinger", "the helm comes from a token: " .. tostring(where and where.token))
      local t = where and where.turnin
      T.ok(t and t.npc == "Loren Ravenlock" and t.wp ~= nil and t.title == "The Eyes of the Spire", "handed in to Loren Ravenlock, with the arrow: " .. tostring(t and t.npc))
      local needs = {}
      for _, nd in ipairs(t and t.needs or {}) do needs[#needs + 1] = nd[3] end
      table.sort(needs)
      T.eq(table.concat(needs, ", "), "Corrupted Helm of the Harbinger, Eye of Blackhand, Eye of Drakkisath", "with the Eyes of Blackhand and Drakkisath")
      T.ok(t and t.forever, "WoW Forever's own data, not Classic's")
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
    about = "Gear > Tier Sets has a tab for Tier 0, one for Tier 0.5 and one for WoW Forever's raid set (Tier 1), none for Classic's other tiers; the tracker's Going for list the same",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      open(T, nil)
      T.ok(chip(T, "Tier 0  ") ~= nil and chip(T, "Tier 0.5  ") ~= nil and chip(T, "Tier 1  ") ~= nil, "a tab for Tier 0, Tier 0.5 and Tier 1")
      for _, t in ipairs({ "Tier 2  ", "Tier 2.5  ", "Tier 3  " }) do T.eq(chip(T, t), nil, "none for " .. t) end
      local tiers = {}
      for _, e in ipairs(RG.GearGoalList()) do if (e.key or ""):find("^tier:") then tiers[#tiers + 1] = e.key end end
      T.eq(table.concat(tiers, ", "), "tier:Tier 0, tier:Tier 0.5, tier:Tier 1", "the tracker can go for Tier 0, 0.5 or 1")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "tier-one-view",
    about = "Tier Sets is one view (the user's call of 2026-12-05: no Piece by piece / Where to go): a tile a piece with its dungeon on a line and who drops it there and how often under it; a click shows it in the panel; a tab a tier; the pop-up says where it drops once",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
    run = function(T)
      local RG = T.RG
      open(T, "Tier 0")
      T.eq(chip(T, "Where to go"), nil, "no Where to go")
      T.eq(chip(T, "Piece by piece"), nil, "and no Piece by piece chip")
      local legs = line(T, "tierpiece", "Lightforge Legplates")
      T.eq(legs and tileText(legs), "Stratholme / Baron Rivendare 11%", "the dungeon, then who drops it and how often")
      click(T, legs)
      T.eq(RG.TierPage.panel().title, "Lightforge Legplates", "a click shows the piece in the panel")
      local again = line(T, "tierpiece", "Lightforge Legplates")
      T.ok(again and again.line.picked, "its tile edged as the one picked")
      T.ok(not chip(T, "All sets"), "no All sets: a tab a tier")
      for i = 1, #RG.TierList() do RG.UIState.tierSet = i; RG.RefreshUINow(); T.step(0.2) end
      RG.ShowItemSource(RG.TierSource(16728)); T.step(0.5)
      local pop = clean(table.concat(T.W.visibleTexts(T.W.G.WaypathSourceFrame), "\n"))
      local _, times = pop:gsub("Drops from", "")
      T.ok(times == 1 and pop:find("Baron Rivendare", 1, true), "the pop-up says it once: " .. pop:gsub("\n", " | "):sub(1, 160))
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "tier-tiles-sources",
    about = "a Mage's Tier 0 tiles (the user's screenshots of 2026-12-05): Magister's Mantle under Scholomance though no gear list carries it; a piece two creatures drop has a line each under its dungeon, likeliest first; a world drop's two places, each over its chance; BoE on a piece the Auction House has too; the item's tooltip from the icon only, not the tile; a click on the icon is the tile's; the panel's Guide me there",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG, G = T.RG, T.G
      for _, set in ipairs(RG.TierList()) do
        for _, id in ipairs(set.ids) do T.ok(RG.TierWhere(id).places[1] ~= nil, set.tier .. " " .. id .. " has a place") end
      end
      T.eq(RG.TierLine(RG.TierWhere(16689)), "Scholomance  \194\183  Ras Frostwhisper  \194\183  17%", "Magister's Mantle: its boss and chance from the tier data")
      open(T, "Tier 0")
      local mantle = line(T, "tierpiece", "Magister's Mantle")
      T.eq(mantle and tileText(mantle), "Scholomance / Ras Frostwhisper 17%", "the Mantle: Scholomance, then Ras Frostwhisper and his chance")
      local gloves = line(T, "tierpiece", "Magister's Gloves")
      T.eq(gloves and tileText(gloves), "Scholomance / Doctor Theolen Krastinov 14% / Scholomance Adept 5%", "the Gloves: a line for each who drops them, likeliest first")
      local belt = line(T, "tierpiece", "Magister's Belt")
      T.eq(belt and tileText(belt), "Stratholme / Any creature 3% / Blackrock Spire / Any creature 2%", "the Belt, a world drop: each place over its chance")
      T.ok(belt and belt.d.boe and belt.boe:IsShown(), "BoE on a piece the Auction House has too")
      local boots = line(T, "tierpiece", "Magister's Boots")
      T.ok(boots and not boots.d.boe, "and not on one it doesn't")
      -- the item's tooltip: the icon's, not the tile's
      G.GameTooltip:Hide()
      local enter = mantle and mantle:GetScript("OnEnter")
      if enter then enter(mantle) end
      T.ok(not G.GameTooltip:IsShown(), "pointing at the tile shows no tooltip")
      if mantle then mantle.iconHit:GetScript("OnEnter")(mantle.iconHit) end
      local _, _, tid = G.GameTooltip:GetItem()
      T.ok(G.GameTooltip:IsShown() and tid == 16689, "pointing at its icon shows the item (" .. tostring(tid) .. ")")
      if mantle then mantle.iconHit:GetScript("OnLeave")(mantle.iconHit) end
      click(T, belt and belt.iconHit)
      T.eq(RG.TierPage.panel().title, "Magister's Belt", "a click on the icon shows the piece in the panel")
      RG.ClearWaypoint()
      click(T, button(T, "Guide me there"))
      T.ok(RG.HasPin(), "Guide me there puts the arrow on")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "gear-item-tips",
    about = "on the Gear tabs an item's tooltip comes from its icon, not the whole tile (the user's ask of 2026-12-05): Current Gear's and Gear Sets' tiles, and the upgrades' cards in Current Gear's panel; a click on the icon is the tile's",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG, G = T.RG, T.G
      -- (a tile with an item, not an empty slot's; or a card of the panel)
      local function visible(field, key)
        for _, f in ipairs(T.W.frames()) do
          local v = rawget(f, field)
          local l = rawget(f, "line")
          if f:IsVisible() and v ~= nil and (type(v) ~= "table" or v.id) and rawget(f, "iconHit") and f.iconHit:IsShown()
            and (not key or (type(l) == "table" and l.key == key)) then return f end
        end
      end
      local function itemShown()
        local _, _, id = G.GameTooltip:GetItem()
        return G.GameTooltip:IsShown() and id or nil
      end
      local function pointAt(f, what)
        G.GameTooltip:Hide()
        local enter = f:GetScript("OnEnter")
        if enter then enter(f) end
        T.ok(not itemShown(), what .. ": pointing at it shows no item")
        G.GameTooltip:Hide()
        f.iconHit:GetScript("OnEnter")(f.iconHit)
        T.ok(itemShown() ~= nil, what .. ": pointing at its icon does")
        f.iconHit:GetScript("OnLeave")(f.iconHit)
      end
      -- (something worn, for Current Gear: Magister's Gloves)
      T.give(16684); T.equip(16684)
      for _, tab in ipairs({ "gear", "bis" }) do
        RG.ShowTab(tab); RG.RefreshUINow(); T.step(0.5)
        local f = visible("d")
        if T.ok(f ~= nil, tab .. ": a tile with an item and its icon") then pointAt(f, tab .. "'s tile") end
      end
      -- an upgrade's card in Current Gear's panel
      RG.UIState.wearSel = nil
      RG.ShowTab("gear"); RG.RefreshUINow(); T.step(0.5)
      local card = visible("itemID", "wearup")
      if T.ok(card ~= nil, "Current Gear's panel has an upgrade's card with its icon") then pointAt(card, "the card") end
      T.eq(broke(T), nil, "no error")
    end,
  },
}
