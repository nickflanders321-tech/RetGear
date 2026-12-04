-- The Tier sets page (RaidUI.lua, RaidTiers.lua, TierData.lua).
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
local function click(T, f, button) local fn = f:GetScript("OnClick"); if fn then fn(f, button or "LeftButton") end; T.step(0.5) end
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
    about = "every class: every Tier 1, 2, 2.5 and 3 piece says which boss or token gets it, every token piece how it is handed in, every Tier 0 piece a place",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
    run = function(T)
      local RG = T.RG
      local lost, n = {}, 0
      for class, sets in pairs(RG.TIER_SETS) do
        local entry = {}
        for _, g in ipairs(RG.RAID_GEAR[class] or {}) do entry[g.id] = entry[g.id] or g end
        for _, set in ipairs(sets) do
          for _, id in ipairs(set.ids) do
            local info, g = RG.TIER_INFO[id], entry[id]
            if set.raid then
              n = n + 1
              if not g then lost[#lost + 1] = class .. " " .. id .. ": no gear entry"
              else
                local where = RG.TierWhere(id, g)
                if not where.places[1] then lost[#lost + 1] = class .. " " .. id .. ": nowhere" end
                if g.tk and not (where.turnin and #where.turnin.needs > 0 and where.turnin.npc ~= "" and where.turnin.where ~= "") then
                  lost[#lost + 1] = class .. " " .. id .. ": no hand-in" end
              end
            elseif info == nil and g then lost[#lost + 1] = class .. " " .. id .. ": no info" end
          end
        end
      end
      T.eq(table.concat(lost, ", "), "", "every raid tier piece has its source (" .. n .. " pieces)")
      T.ok(n >= 250, "that is every class's raid tiers")
      for _, set in ipairs(RG.TierList()) do
        for _, id in ipairs(set.ids) do
          local where = RG.TierWhere(id)
          T.ok(where.places[1] ~= nil, set.tier .. " " .. id .. " has a place")
        end
      end
    end,
  },
  {
    name = "tier-pieces",
    about = "the set as the character sheet: each piece's card says where and who; the next one is shown in the panel, a click shows another with its drop chance and guides you there; a dungeon piece opens its dungeon's page",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
    run = function(T)
      local RG = T.RG
      open(T, "Tier 1")
      local rows = lines(T, "tierpiece")
      T.eq(#rows, 8, "a card for each Tier 1 piece")
      local helm = line(T, "tierpiece", "Lawbringer Helm")
      T.ok(helm and helm.line.sub:find("Molten Core", 1, true) and helm.line.sub:find("Garr", 1, true) and helm.line.sub:find("17%", 1, true), "saying the raid, the boss and the chance: " .. tostring(helm and helm.line.sub))
      T.ok(helm.line.picked and page(T):find("Garr", 1, true), "the next one to get is in the panel")
      T.ok(page(T):upper():find("LAWBRINGER ARMOR", 1, true) or page(T):find("Lawbringer Armor", 1, true), "the middle names the set")
      local boots = line(T, "tierpiece", "Lawbringer Boots")
      click(T, boots)
      T.ok(page(T):find("Lucifron", 1, true) and page(T):find("20%", 1, true), "clicking another shows it")
      RG.ClearWaypoint()
      local guide = button(T, "Guide me there")
      T.ok(guide, "with a button to the raid")
      click(T, guide); click(T, button(T, "Guide me there"))
      T.ok(RG.HasPin() and RG.Opt("arrow"), "which puts the arrow on and leaves it on")
      -- a dungeon piece
      open(T, "Tier 0")
      click(T, line(T, "tierpiece", "Lightforge Legplates"))
      T.ok(page(T):find("Baron Rivendare", 1, true), "a dungeon piece says its boss")
      click(T, button(T, "Open Stratholme"))
      T.ok(RG.UIState.dp and RG.UIState.dp.tab == "bosses", "and opens the dungeon's page at its bosses")
      T.eq(RG.DungeonBosses(RG.UIState.dp.name)[RG.UIState.dp.boss].n, "Baron Rivendare", "on that boss")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "tier-token",
    about = "a token piece: every boss that drops the token, who takes it, the reputation and everything to bring, counted from your bags",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
    run = function(T)
      local RG = T.RG
      open(T, "Tier 3")
      click(T, line(T, "tierpiece", "Redemption Spaulders"))
      local d = page(T)
      T.ok(d:find("Patchwerk", 1, true) and d:find("Grobbulus", 1, true) and d:find("Gluth", 1, true), "all three bosses that drop the token")
      T.ok(d:find("Eligor Dawnbringer", 1, true) and d:find("Argent Dawn", 1, true), "who takes it, and the reputation")
      T.ok(d:find("Wartorn Plate Scrap  0 / 12", 1, true), "what to bring, none yet")
      T.give(22375, 7); T.give(22361, 1); RG.RaidScanReset(); RG.RefreshUINow(); T.step(0.5)
      d = page(T)
      T.ok(d:find("Wartorn Plate Scrap  7 / 12", 1, true), "counted from your bags")
      local row = line(T, "tierpiece", "Redemption Spaulders")
      T.ok(row and row.line.right:find("Token in your bags", 1, true), "its card says its token is in your bags")
      click(T, chip(T, "Where to go"))
      T.ok(page(T):upper():find("HAND IN NOW", 1, true), "Where to go puts the hand-in first")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "tier-places",
    about = "Where to go groups what you still need by raid and dungeon, most first, and each line opens the piece; a tab a tier, no All sets",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
    run = function(T)
      local RG = T.RG
      open(T, "Tier 3")
      click(T, chip(T, "Where to go"))
      T.ok(page(T):upper():find("NAXXRAMAS  \194\183  40 PLAYERS", 1, true) and page(T):find("9 pieces for you", 1, true), "Naxxramas holds all nine")
      local way = lines(T, "tierway")[1]
      RG.ClearWaypoint(); click(T, way)
      T.ok(RG.HasPin(), "the way there is a click")
      local loatheb
      for _, f in ipairs(lines(T, "tierplace")) do if f.line.title == "Loatheb" then loatheb = f end end
      T.ok(loatheb and loatheb.line.sub:find("Redemption Legguards", 1, true), "each boss with what it holds")
      click(T, loatheb)
      T.ok(not RG.UIState.tierView and page(T):upper():find("DESECRATED LEGGUARDS", 1, true), "a click opens the piece, with its token")
      -- (a tab a tier: no "All sets" any more, the user's pick of 2026-12-03)
      T.ok(not chip(T, "All sets"), "no All sets: a tab a tier")
      click(T, chip(T, "Tier 1  "))
      T.ok(page(T):upper():find("MOLTEN CORE", 1, true), "Tier 1's places: Molten Core")
      click(T, chip(T, "Piece by piece"))
      -- (nothing open: the next piece opens by itself, and a click on an open one folds it)
      RG.UIState.tierOpen = false; RG.RefreshUINow(); T.step(0.3)
      local helm
      for _, f in ipairs(lines(T, "tierpiece")) do if f.line.itemID == 16854 then helm = f end end
      click(T, helm)
      T.ok(RG.UIState.tierOpen == 16854 and page(T):find("Garr", 1, true), "a piece shows where it drops")
      for i = 1, #RG.TierList() do
        for _, v in ipairs({ false, "places" }) do
          RG.UIState.tierSet, RG.UIState.tierView = i, v or nil; RG.RefreshUINow(); T.step(0.2)
        end
      end
      RG.ShowItemSource(RG.TierSource(22429)); T.step(0.5)
      local pop = clean(table.concat(T.W.visibleTexts(T.W.G.WaypathSourceFrame), "\n"))
      local _, times = pop:gsub("Drops from", "")
      T.ok(times == 1 and pop:find("Patchwerk, Grobbulus, Gluth", 1, true) and pop:find("Eligor", 1, true), "the pop-up says it all once")
      T.eq(broke(T), nil, "no error")
    end,
  },
}
