-- Journey > Raids (RaidsPage.lua): Raid Prep became Raids (the user's pick of 2026-12-04): a card a raid; a raid's page
-- with its Bosses (a strip of its bosses' faces, the one picked with what it drops: option C, 2026-12-16) and, for Onyxia's Lair, Attunement
-- (Raid Prep's chain, which its old name still opens); every piece can go in one of your gear sets. The raids are WoW
-- Forever's: The Barrow Deeps, Hyjal Summit, Onyxia's Lair, and the Scarlet Enclave to come (the user's pick, 2026-12-04).
-- (WoW Forever's data has only some raid loot yet, mostly tier tokens (RG.RAID_DROPS): no piece for a Mage. A check that
-- needs one gives The Barrow Deeps' last boss a piece of it, as the data will once it's known.)
local SAMPLE = 16686   -- Magister's Crown
local function withLoot(T)
  local RG = T.RG
  RG.RAID_GEAR.MAGE = { { id = SAMPLE, slot = "Head", lvl = 60, how = "Raid", src = "Sonya Darkhallow", zone = "The Barrow Deeps", score = 80,
    alt = true, name = "Magister's Crown", gen = true } }
  RG.RaidDataReset()
  RG.RequestItem(SAMPLE); T.step(1)
end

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
    if rawget(f, "itemID") == id and f:IsVisible() and (rawget(f, "onClick") or f:GetScript("OnClick")) then return f end
  end
end
-- a boss's face in the strip over a raid's page
local function bossFace(T, boss)
  for _, f in ipairs(T.W.frames()) do
    if rawget(f, "id") == boss and f:IsVisible() and f:GetScript("OnClick") then return f end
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
    about = "Journey's Raid Prep tab is Raids: a card for each of WoW Forever's raids and one for the Scarlet Enclave to come, none for Classic's; Onyxia's says where its attunement stands; their loot isn't known yet; Raid Prep's old name opens Onyxia's Lair's Attunement tab",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      RG.ShowTab("raids"); T.step(1)
      T.eq(RG.UIState.tab, "raids", "the Raids tab")
      local p = page(T)
      for _, r in ipairs({ "The Barrow Deeps", "Hyjal Summit", "Onyxia's Lair", "Scarlet Enclave" }) do T.ok(p:find(r, 1, true), "a card for " .. r) end
      for _, r in ipairs({ "Molten Core", "Blackwing Lair", "Zul'Gurub", "Ahn'Qiraj", "Naxxramas" }) do T.ok(not p:find(r, 1, true), "none for " .. r) end
      T.ok(p:find("Coming later", 1, true), "the Scarlet Enclave's says it's to come")
      -- (each card says when its raid opens; no grey line under them about loot that isn't known: the user's call, 2026-12-05)
      T.ok(p:find("Opens December 9", 1, true) or not p:find("Opens %a+ %d"), "a card says when its raid opens")
      T.ok(not p:find("None of their loot is known yet", 1, true), "and no line under the cards says their loot isn't known")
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
    about = "a raid's Bosses tab (option C, the user's pick of 2026-12-16): a face for each of its bosses from the game's own data on one row that slides, a click on one shows what it drops (or that it isn't known yet); the panel has the week in numbers and a box a boss; a piece's click fills the panel, and Add to a gear set puts it in the slot it fills",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      -- (a raid none of whose loot is known: the Barrow Deeps with its drops and the class's pieces from it taken away)
      local drops = RG.RAID_DROPS["The Barrow Deeps"]
      local gear, other = RG.RAID_GEAR.MAGE, {}
      for _, g in ipairs(gear) do if g.zone ~= "The Barrow Deeps" then other[#other + 1] = g end end
      RG.RAID_DROPS["The Barrow Deeps"] = nil
      RG.RAID_GEAR.MAGE = other
      RG.RaidDataReset()
      RG.ShowRaid("The Barrow Deeps", "bosses"); T.step(1)
      local p = page(T)
      T.ok(p:find("What it drops isn't known yet", 1, true), "what its boss drops isn't known yet")
      local r
      for _, x in ipairs(RG.RAID_ORDER) do if x.raid == "The Barrow Deeps" then r = x end end
      T.eq(r and #r.bosses, 8, "The Barrow Deeps has eight bosses")
      T.ok(r and r.bosses[1] == "Chillhowl" and r.bosses[8] == "Sonya Darkhallow", "in the achievement's order, Chillhowl first and Sonya Darkhallow last")
      -- (one row of faces: picking a boss from the panel's boxes slides the row to it)
      T.ok(bossFace(T, "Chillhowl") ~= nil, "a face for the first boss")
      for _, b in ipairs(r and r.bosses or {}) do
        RG.RaidsPage.pickBoss(b); T.step(0.2)
        T.ok(bossFace(T, b) ~= nil and page(T):find(b, 1, true), "a face for " .. b)
      end
      T.ok(p:find("Killed this week", 1, true) and p:find("0 / 8", 1, true), "the panel: none of its eight bosses killed this week")
      T.ok(p:find("Shards", 1, true) and p:find("0 / 5", 1, true), "and none of its five shards")
      -- some of it known (only the first boss's drops): the first boss with loot is shown, with its drop
      RG.RAID_DROPS["The Barrow Deeps"] = { Chillhowl = drops.Chillhowl }
      RG.RaidDataReset()
      RG.ShowRaid("The Barrow Deeps", "bosses"); T.step(1)
      p = page(T)
      T.eq(RG.UIState.raidBoss, "Chillhowl", "the first boss is shown")
      local first = drops and drops.Chillhowl and drops.Chillhowl[1]
      T.ok(first and itemRow(T, first[1]) ~= nil and not p:find("Drops from Chillhowl", 1, true), "with its drop as a square: not a line under it saying who drops it")
      RG.RaidsPage.pickBoss("Sonya Darkhallow"); T.step(0.5)
      click(T, bossFace(T, "Sonya Darkhallow"))
      T.eq(RG.UIState.raidBoss, "Sonya Darkhallow", "a click on a face shows that boss")
      T.ok(page(T):find("What it drops isn't known yet", 1, true), "a boss with nothing known says so")
      RG.ShowRaid(nil); T.step(0.5)
      T.ok(page(T):find("Some of its drops known", 1, true), "and its card says some of its drops are known")
      RG.RAID_DROPS["The Barrow Deeps"], RG.RAID_GEAR.MAGE = drops, gear
      RG.RaidDataReset()
      RG.ShowRaid("Hyjal Summit", "bosses"); T.step(0.5)
      for _, x in ipairs(RG.RAID_ORDER) do if x.raid == "Hyjal Summit" then r = x end end
      T.eq(r and #r.bosses, 13, "Hyjal Summit has thirteen")
      local token
      for _, b in ipairs(r and r.bosses or {}) do
        RG.RaidsPage.pickBoss(b); T.step(0.2)
        if itemRow(T, 279028) then token = b end   -- (Corrupted Pauldrons of the Warden)
      end
      T.eq(token, "Kathris the Haunted", "its tier tokens under their boss")
      -- (Head of Onyxia is two items, one for each side's quest: an Orc sees the Horde's only)
      RG.ShowRaid("Onyxia's Lair", "bosses"); T.step(0.5)
      T.ok(itemRow(T, 18422) ~= nil and itemRow(T, 18423) == nil, "Onyxia drops your side's Head of Onyxia, not the other's")
      -- once WoW Forever's data has its loot
      withLoot(T)
      local set = RG.NewGoalSet("Barrow Deeps")
      RG.ShowRaid("The Barrow Deeps", "bosses"); T.step(1)
      RG.RaidsPage.pickBoss("Sonya Darkhallow"); T.step(0.5)
      local row = itemRow(T, SAMPLE)
      T.ok(row ~= nil, "the piece is under its boss")
      click(T, row)
      T.eq(RG.UIState.raidPiece, SAMPLE, "a click picks it")
      T.ok(page(T):find("Sonya Darkhallow", 1, true), "the panel says who drops it")
      T.ok(button(T, "Add to a gear set") ~= nil, "with Add to a gear set")
      RG.RaidsPage.addMenu(SAMPLE); T.step(0.3)
      local menu = clean(table.concat(T.W.visibleTexts(T.G.WaypathMenu), " | "))
      T.ok(menu:find("Barrow Deeps", 1, true) and menu:find("Pre-raid BiS", 1, true) and menu:find("New gear set", 1, true), "the menu: your sets, Pre-raid BiS and a new set")
      click(T, menuButton(T, "Barrow Deeps"))
      T.eq(RG.GoalSetItem(set.id, 1), SAMPLE, "it goes in the set's head slot")
      RG.RefreshUINow(); T.step(0.5)
      p = page(T)
      T.ok(p:upper():find("IN YOUR GEAR SETS", 1, true) and p:find("Barrow Deeps", 1, true), "the panel says it's in the set")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "raids-secret-boss-and-trash",
    about = "Umbrinoth, the Barrow Deeps' secret ninth boss, is on its page with its drops and how to reach the fight, but isn't one of its eight and isn't needed to clear it (the user, 2026-12-28); the raids' other creatures and the Council of Thorns have all their drops",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local d, h = RG.RAID_DROPS["The Barrow Deeps"], RG.RAID_DROPS["Hyjal Summit"]
      T.ok(#(d.Umbrinoth or {}) >= 23 and #(d["Raid trash"] or {}) >= 4 and #(h["Raid trash"] or {}) >= 7 and #(h["Council of Thorns"] or {}) >= 18, "the drops: "
        .. #(d.Umbrinoth or {}) .. ", " .. #(d["Raid trash"] or {}) .. ", " .. #(h["Raid trash"] or {}) .. ", " .. #(h["Council of Thorns"] or {}))
      RG.ShowRaid("The Barrow Deeps"); T.step(1)
      T.ok(page(T):find("Umbrinoth", 1, true) and page(T):find("Secret boss", 1, true) and page(T):find("0 / 8", 1, true), "a box on the Overview, and still eight to kill")
      RG.ShowRaid("The Barrow Deeps", "bosses"); T.step(1)
      RG.RaidsPage.pickBoss("Umbrinoth"); T.step(0.5)
      T.ok(itemRow(T, 278913) ~= nil and page(T):find("resurrect her", 1, true), "Umbrinoth's Heart on its list, and how to reach the fight")
      RG.RaidsPage.pickBoss("Raid trash"); T.step(0.5)
      T.ok(itemRow(T, 278991) ~= nil and not page(T):find("resurrect her", 1, true), "Ancient Verdict under the other creatures")
      RG.ShowRaid("Hyjal Summit", "bosses"); T.step(0.5)
      RG.RaidsPage.pickBoss("Council of Thorns"); T.step(0.5)
      T.ok(itemRow(T, 278447) ~= nil, "Sacred Glade Talwar under the Council of Thorns")
      -- all eight down and not Umbrinoth: cleared; Umbrinoth alone counts for nothing
      local function deeps()
        RG.CompletionForget(); RG.Touch()
        for _, r in ipairs(RG.Completion().parts.raids.list) do if r.raid == "The Barrow Deeps" then return r end end
      end
      rawset(T.G, "date", function() return "2026-12-28" end)
      RG.db.raidKills = { ["The Barrow Deeps"] = { Umbrinoth = true } }
      T.ok(deeps().down == 0 and not deeps().cleared, "Umbrinoth alone: none of the eight")
      local k = {}
      for _, r in ipairs(RG.RAID_ORDER) do if r.raid == "The Barrow Deeps" then for _, b in ipairs(r.bosses) do k[b] = true end end end
      RG.db.raidKills = { ["The Barrow Deeps"] = k }
      T.ok(deeps().cleared, "the eight without Umbrinoth: cleared")
      RG.db.raidKills = nil
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "raids-no-stale-buttons",
    about = "a raid's page with no piece picked has no buttons in its panel: not the last page's left standing (the user's recording, 2026-12-04: Best in Slot's Change Item, the Cards page's Open Packs, Misc's Point the Arrow stayed up)",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      RG.ShowBestInSlot("pre"); T.step(1)
      RG.UIState.bisSel = 16; RG.RefreshUINow(); T.step(0.5)
      T.ok(button(T, "Change item") ~= nil, "Best in Slot's panel has its buttons")
      RG.ShowRaid("Onyxia's Lair", "bosses"); T.step(1)
      T.ok(page(T):find("Onyxia's Lair", 1, true), "the raid's page is up")
      T.eq(button(T, "Change item"), nil, "and Best in Slot's buttons are gone")
      T.eq(button(T, "Reset"), nil, "every one of them")
      withLoot(T)
      RG.ShowRaid("The Barrow Deeps", "bosses"); T.step(1)
      RG.RaidsPage.pickBoss("Sonya Darkhallow"); T.step(0.5)
      click(T, itemRow(T, SAMPLE))
      T.ok(button(T, "Add to a gear set") ~= nil, "a piece picked: its own buttons")
      RG.ShowRaid("Hyjal Summit", "bosses"); T.step(0.5)
      T.eq(button(T, "Add to a gear set"), nil, "and none on a raid with no piece to pick")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "raids-entrances-panel",
    about = "a raid's Overview lists its ways in and the strip's Guide me to the entrance takes the tracker there; Barrow Deeps asks which of its three (the user's pick of 2026-12-09); the Bosses tab's panel keeps them too",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      RG.ShowRaid("Hyjal Summit"); T.step(1)
      T.eq(RG.UIState.raidSub, "over", "a raid opens on its Overview")
      T.ok(page(T):upper():find("WAY IN", 1, true) and page(T):find("Nordrassil, Mount Hyjal", 1, true), "Hyjal Summit's way in is on it (" .. (page(T):gsub("\n", " | ")) .. ")")
      local b = frame(T).strip.way
      T.ok(b and b:IsShown(), "with Guide me to the entrance in the strip")
      click(T, b); T.step(1)
      local o = RG.Objective(true)
      T.ok(RG.TrackerView() == "raid" and o and o.wp and o.wp[1] == 2482, "Guide me: the tracker goes to its entrance (" .. tostring(o and o.text) .. ")")
      RG.ShowRaid("The Barrow Deeps", "bosses"); T.step(1)
      T.ok(page(T):upper():find("ENTRANCES", 1, true) and page(T):find("Winterspring", 1, true) and page(T):find("Tainted Foothills", 1, true) and not page(T):find("spot not known yet", 1, true), "the Bosses tab's panel has the Barrow Deeps' entrances, each with its spot")
      local shown
      local was = RG.ShowMenu
      RG.ShowMenu = function(e) shown = e end
      click(T, frame(T).strip.way)
      RG.ShowMenu = was
      T.ok(shown and #shown == 4, "Guide me asks which entrance")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "raids-overview",
    about = "a raid's Overview (the page mockup's R1, the user's pick of 2026-12-23): its picture, level, group, bosses and drops known, its ways in and a box a boss down the list; the panel has this week in numbers and what to know before you go; the tabs are Overview, Bosses (and Attunement for Onyxia)",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      RG.ShowRaid("The Barrow Deeps"); T.step(1)
      local p = page(T)
      T.ok(p:upper():find("10 PLAYERS", 1, true) and p:upper():find("DROPS KNOWN", 1, true), "its numbers in boxes")
      T.eq(#(function() local o = {} for _, f in ipairs(T.W.frames()) do local l = rawget(f, "line"); if type(l) == "table" and l.key == "raidway" and f:IsVisible() then o[#o + 1] = f end end return o end)(), 3, "its three ways in")
      T.ok(p:upper():find("THIS WEEK", 1, true) and p:find("Killed this week", 1, true) and p:find("0 / 8", 1, true), "the panel: this week in numbers")
      T.ok(p:upper():find("BEFORE YOU GO", 1, true) and p:find("Brooch of the Wardens", 1, true) and p:find("Corrupted Shards", 1, true), "and before you go: its key, whose steps are down the list")
      T.ok(not p:find("gear sets", 1, true), "nothing about gear sets in it")
      local cards
      for _, c in ipairs(T.W.frames()) do local cs = rawget(c, "cards"); if type(cs) == "table" and c:IsVisible() and cs[1] and cs[1]:IsVisible() then cards = cs end end
      T.ok(cards and cards[8] and cards[8]:IsVisible(), "a box for each of its eight bosses")
      click(T, cards[8])
      T.ok(RG.UIState.raidSub == "bosses" and RG.UIState.raidBoss == cards[8].title, "a click opens that boss on the Bosses tab")
      local keys = {}
      for _, t in ipairs(RG.UIStrips.raids().tabs) do keys[#keys + 1] = t.label end
      T.eq(table.concat(keys, ", "), "Overview, Bosses", "its tabs")
      RG.ShowRaid("Onyxia's Lair"); T.step(1)
      keys = {}
      for _, t in ipairs(RG.UIStrips.raids().tabs) do keys[#keys + 1] = t.label end
      T.eq(table.concat(keys, ", "), "Overview, Bosses, Attunement", "Onyxia's Lair has Attunement too")
      T.ok(page(T):find("Drakefire Amulet", 1, true), "and its Overview says where the amulet stands")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "raids-access-panel",
    about = "beside the raids' cards, one checklist as Dungeons has its keys: the Drakefire Amulet and the Barrow Deeps' Brooch of the Wardens, no gear sets (the user, 2026-12-28); the brooch counts shards, then its steps, and a combined gemstone keeps the shards counted",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local raw, real, own = rawget(T.G.C_Item, "GetItemCount"), T.G.C_Item.GetItemCount, {}
      rawset(T.G.C_Item, "GetItemCount", function(id, ...) return own[id] or (real and real(id, ...)) or 0 end)
      local function panel() RG.Touch(); RG.RefreshUINow(); T.step(0.5); return clean(table.concat(T.W.visibleTexts(frame(T).show), "\n")) end
      RG.ShowRaid(nil); T.step(1)
      own[277172], own[277175] = 1, 1
      local p = panel()
      T.ok(p:find("Drakefire Amulet", 1, true) and p:find("0/15", 1, true) and p:find("Brooch of the Wardens", 1, true), "both are in it: " .. p:gsub("\n", " | "))
      T.ok(p:find("2/5", 1, true), "with two of the five shards")
      T.ok(p:find("0 of 2", 1, true) and not p:lower():find("gear set", 1, true), "none of the two yet, and no gear sets")
      own[277172], own[277175], own[277154] = nil, nil, 1
      local st = RG.RaidKeyState()
      T.ok(st.shards == 5 and st.steps[1].done and not st.steps[2].done and not st.have, "the gemstone made: the shards are done, taking it to Thera isn't")
      own[277154] = nil; T.Wd.state.done[96265] = true; own[12360] = 5
      st = RG.RaidKeyState()
      T.ok(st.steps[2].done and st.steps[3].done and st.steps[3].n == 2 and not st.steps[5].done and st.doneN == 3, "the first quest handed in and two bars in the bags: three steps of six")
      own[277136] = 1
      st = RG.RaidKeyState()
      T.ok(st.have and st.doneN == st.total, "the brooch in your bags: all of it done")
      T.ok(panel():find("1 of 2", 1, true), "and the panel counts it")
      rawset(T.G.C_Item, "GetItemCount", raw)
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "raids-no-best-tab",
    about = "Best for each slot has no tab of its own, over the cards or on a raid's page (the Dungeons page has none: the user's call, 2026-12-05); a raid's card shows its picture, not the sheet it's cut from",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      RG.ShowRaid(nil); T.step(0.5)
      T.ok(not chip(T, "Best for") and not chip(T, "Raids"), "no tabs over the cards")
      T.ok(not page(T):find("None of their loot is known yet", 1, true), "and no line under them about loot that isn't known")
      -- (written `{ RG.PlaceArt and RG.PlaceArt(name) }`, a card kept only the file and drew the whole sheet)
      local n = 0
      for _, f in ipairs(T.W.frames()) do
        local c = rawget(f, "card")
        if type(c) == "table" and c.key and f:IsVisible() and c.art and c.art[1] then
          n = n + 1
          T.ok(c.art[2] and c.art[3] and c.art[4] and c.art[5] and c.art[6], c.key .. ": its picture is cut from its file (" .. #c.art .. " values)")
        end
      end
      T.ok(n >= 3, "the raids have pictures (" .. n .. ")")
      RG.ShowRaid("Hyjal Summit", "best"); T.step(0.5)
      T.eq(RG.UIState.raidSub, "over", "the old Best for each slot lands on the raid's Overview")
      T.ok(not chip(T, "Best for"), "with no Best for each slot tab")
      T.eq(broke(T), nil, "and draws")
      RG.ShowRaid("Hyjal Summit", "attune"); T.step(0.5)
      T.eq(RG.UIState.raidSub, "over", "a raid without an attunement chain opens on its Overview")
      withLoot(T)
      RG.ShowRaid("The Barrow Deeps", "bosses"); T.step(0.5)
      T.eq(broke(T), nil, "with loot known, its bosses draw")
    end,
  },
}
