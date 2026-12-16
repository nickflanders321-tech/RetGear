-- Waypath+ Journey > Raids (the user's pick of 2026-12-04, option B of the "Raid loot in Journey" mockup: Raid Prep
-- becomes Raids). A card a raid, as Dungeon Quests has a card a dungeon: how many upgrades it has for you and where its
-- attunement stands. A raid's page has Bosses (boss by boss, every piece it drops for your class, its gain over what
-- you wear, and a tick on the bosses you killed this week) and Attunement (Raid Prep's chain, for a raid that asks for
-- one). (Best for each slot was a third tab, and a view over the cards: gone, the user's call of 2026-12-05.) Every
-- piece can go in one of your gear sets (Add to a gear set). RaidGear.lua and RaidTiers.lua have the data;
-- UI.lua's RENDER.raids, SHOWCASE.raids and ACTIONS.raids call these.
-- The raids are WoW Forever's (Classes/RaidGear.lua: The Barrow Deeps, Hyjal Summit and Onyxia's Lair, opening December 9,
-- 2026, and the Scarlet Enclave announced for later; the user's pick of 2026-12-04): their bosses from the game's own data,
-- their loot only once WoW Forever's data has it. Until then a raid says its loot isn't known yet.
local _, RG = ...
local RP = {}
RG.RaidsPage = RP
local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY
local TEAL_T, WHITE = "|cff8fd3e3", "|cffffffff"
local GREENC, GOLDC, MUTE = { 0.56, 0.9, 0.6 }, { 0.96, 0.84, 0.5 }, { 0.69, 0.62, 0.48 }

local function K() return RG.UIKit end
local function S() return RG.UIState end
local function refresh() if RG.RefreshUINow then RG.RefreshUINow() end end
local function toTop() local k = K(); if k.scrollTop then k.scrollTop() end end

-- the raids whose attunement Waypath+ has the chain of (Attunement.lua)
local CHAIN = { ["Onyxia's Lair"] = true }
local SHORT = { ["The Barrow Deeps"] = "Barrow Deeps", ["Hyjal Summit"] = "Hyjal Summit", ["Onyxia's Lair"] = "Onyxia" }
local function raids() return RG.RAID_ORDER or {} end
local function raidOf(name) for _, r in ipairs(raids()) do if r.raid == name then return r end end end
-- "Opens December 9" until the day it opens (nil after)
local MONTH = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }
local function opensText(r)
  local _, m, d = (r.opens or ""):match("^(%d+)-(%d+)-(%d+)$")
  if not m then return nil end
  local today = (date and date("%Y-%m-%d")) or ""
  if today ~= "" and today >= r.opens then return nil end
  return "Opens " .. (MONTH[tonumber(m)] or m) .. " " .. tonumber(d)
end
-- does WoW Forever's data say what gear this raid drops (for any class)?
local known, knownVer
local function gearKnown(raid)
  if not known or knownVer ~= RG.raidDataVer then
    known, knownVer = {}, RG.raidDataVer
    for _, list in pairs(RG.RAID_GEAR or {}) do for _, g in ipairs(list) do if g.zone then known[g.zone] = true end end end
  end
  return known[raid] or false
end
-- everything its bosses drop by WoW Forever's data, gear or not (Classes/RaidGear.lua's RAID_DROPS: tier tokens, tomes,
-- quest items): { [boss] = { { id, name, c = drop chance % }, ... } } (no name: the client hasn't the item, the server
-- sends it), nil when none is known
local function dropsOf(raid)
  local d = RG.RAID_DROPS and RG.RAID_DROPS[raid]
  return (d and next(d)) and d or nil
end
-- is anything known about what it drops? (its gear, or only its tokens and other drops)
local function lootKnown(raid) return gearKnown(raid) or dropsOf(raid) ~= nil end
-- only some of it: a boss with no drop known (WoW Forever's data fills in boss by boss)
local function partly(r)
  local d = dropsOf(r.raid)
  if not d then return false end
  for _, b in ipairs(r.bosses or {}) do if not d[b] then return true end end
  return false
end

-- every boss a piece drops from (or the boss whose token buys it): its own and the "also" ones
local function bossesOf(g)
  local out, seen = {}, {}
  local function add(raid, src)
    if not raid or raid == "" then return end
    local b = RG.RaidBossOf(src)
    local k = raid .. "|" .. b
    if not seen[k] then seen[k] = true; out[#out + 1] = { raid = raid, boss = b } end
  end
  add(g.zone, g.src)
  for _, a in ipairs(g.also or {}) do add(a.zone, a.src) end
  return out
end
-- a raid's pieces for your class, boss by boss: { [boss] = { g, ... } }
local function byBoss(raid)
  local out = {}
  for _, g in ipairs(RG.RaidList and RG.RaidList() or {}) do
    for _, b in ipairs(bossesOf(g)) do
      if b.raid == raid then
        local l = out[b.boss] or {}
        out[b.boss] = l
        l[#l + 1] = g
      end
    end
  end
  return out
end
-- a piece's gain over what you wear (nil: not an upgrade, or its details haven't come yet)
local function gainOf(g)
  local ok, d, _, _, old = pcall(RG.GuideDelta, g)
  if not (ok and d and d > 0.5) then return nil end
  return d, (old and old > 0) and (d / old * 100) or nil
end
local function gainText(d, pct)
  if not d then return "" end
  if pct and pct >= 1 then return GREEN .. string.format("+%d%%", math.floor(pct + 0.5)) .. "|r" end
  return GREEN .. string.format("+%.0f", d) .. "|r"
end
-- which of your gear sets (and your Pre-raid BiS picks) have a piece: "in Molten Core", "your pick"
local function setsWith()
  local out = {}
  for _, set in ipairs(RG.GoalSets and RG.GoalSets() or {}) do
    for _, id in pairs(set.items) do out[id] = out[id] or set.name end
  end
  for inv = 1, 18 do
    local p = RG.BisPick and RG.BisPick(inv)
    if p and not out[p] then out[p] = false end
  end
  return out
end
local function tagOf(map, id)
  local v = map[id]
  if v == nil then return nil end
  return v == false and "your pick" or ("in " .. v)
end

-- ---------------------------------------------------------------------------
-- Add to a gear set: the slot a piece fills there (a ring or a trinket: the first of the two that's empty)
-- ---------------------------------------------------------------------------
local function slotFor(where, id)
  local slots = RG.GoalSlotsFor(id)
  if #slots == 0 then return nil end
  for _, inv in ipairs(slots) do
    if not (RG.GoalSetItem and RG.GoalSetItem(where, inv)) then return inv end
  end
  return slots[1]
end
local function slotWord(inv) return (RG.GoalSlotName and RG.GoalSlotName(inv)) or "slot" end
local function addTo(where, id, name)
  local inv = slotFor(where, id)
  if not inv then if RG.Print then RG.Print("That doesn't go in a gear slot.") end return end
  local ok, why = RG.GoalPut(where, inv, id)
  if ok then
    local set = where ~= "pre" and RG.GoalSet(where)
    if RG.Notify then RG.Notify(tostring(name) .. ": " .. (set and ("in " .. set.name) or "your Pre-raid BiS pick") .. ", " .. slotWord(inv):lower()) end
  elseif why and RG.Print then RG.Print(why) end
  refresh()
end
--- the menu Add to a gear set opens (at the mouse): your sets by name, saying the slot it fills, Pre-raid BiS as your pick,
--- and a new set
function RP.addMenu(id)
  local name = RG.ItemName(id) or ("item " .. id)
  local e = { { "Add " .. name .. " to", head = true } }
  for _, set in ipairs(RG.GoalSets()) do
    local sid = set.id
    local inv = slotFor(sid, id)
    local cur = inv and RG.GoalSetItem(sid, inv)
    e[#e + 1] = { WHITE .. set.name .. "|r", function() addTo(sid, id, name) end,
      right = inv and (GREY .. slotWord(inv):lower() .. (cur and (cur == id and ", in it" or ", replaces one") or ", empty") .. "|r") or nil }
  end
  e[#e + 1] = { WHITE .. "Pre-raid BiS|r", function() addTo("pre", id, name) end, right = GREY .. "as your pick|r" }
  e[#e + 1] = { GOLD .. "+ New gear set|r", function()
    -- (a new set with the piece in it, opened on Gear Sets with its name in the box to type over)
    local set = RG.NewGoalSet()
    if not set then return end
    addTo(set.id, id, name)
    S().bisRename = true
    if RG.ShowBestInSlot then RG.ShowBestInSlot(set.id) end
  end }
  if RG.ShowMenu then RG.ShowMenu(e) end
end

-- ---------------------------------------------------------------------------
-- The page
-- ---------------------------------------------------------------------------
local function open(raid, sub)
  local s = S()
  s.raidOpen, s.raidSub, s.raidPiece, s.raidSlot = raid, sub, nil, nil
  toTop(); refresh()
end
--- Open the tab on a raid's page (nil: the cards), at one of its tabs: "bosses", "best" or "attune"
function RG.ShowRaid(raid, sub)
  local s = S()
  s.raidOpen, s.raidSub, s.raidPiece, s.raidSlot = raid, sub, nil, nil
  if RG.ShowTab then RG.ShowTab("raids") end
end

local function note(n, text)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  k.setStep(r, "", text, false, nil)
  r.iconBorder:Hide(); r.icon:Hide(); r.tip = nil
  return n
end

-- a raid's picture for its card: its loading screen's, or the card game's painting of it, cut to the picture itself.
-- (Written `{ RG.PlaceArt and RG.PlaceArt(name) }` this kept only the first of the six values, the file, so a card drew
-- the whole sheet of paintings, or the whole loading screen with its logo: the user's screenshot of 2026-12-05.)
local function art(name)
  if not RG.PlaceArt then return nil end
  return { RG.PlaceArt(name) }
end
-- the cards: a raid each
local function cards(n)
  local k, s = K(), S()
  local shown = RG.RaidShown and RG.RaidShown()
  local sc = shown and RG.RaidScan and RG.RaidScan() or { byBoss = {} }
  local plan = RG.AttunementPlan and RG.AttunementPlan()
  local list = {}
  for _, r in ipairs(raids()) do
    local seen, ups = {}, 0
    for _, l in pairs(sc.byBoss[r.raid] or {}) do for _, u in ipairs(l) do if not seen[u.g.id] then seen[u.g.id] = true; ups = ups + 1 end end end
    local att = CHAIN[r.raid] and plan
    local name, soon, loot = r.raid, opensText(r), lootKnown(r.raid)
    local status = (not loot and (soon or "Its loot isn't known yet"))
      or (shown and ups > 0 and (ups .. (ups == 1 and " upgrade" or " upgrades") .. " for you"))
      or ((partly(r) or not gearKnown(r.raid)) and "Some of its drops known")
      or (shown and "Nothing beats your gear yet") or "Its loot from level 58"
    list[#list + 1] = { key = name, title = name, right = r.size .. " players", art = art(name),
      sub2 = status, sub2Color = (loot and shown and ups > 0) and GREENC or (soon and GOLDC) or MUTE,
      sub = att and (att.complete and "Attuned" or ("Attunement: " .. att.doneN .. " of " .. att.total .. " quests")) or (r.where or ""),
      subColor = att and (att.complete and GREENC or GOLDC) or MUTE,
      fn = function() open(name, att and not att.complete and not (shown and loot) and "attune" or "bosses") end,
      tip = name .. "\nClick: its bosses" .. (loot and " and what they drop for you" or "") .. (att and ", and its attunement" or "") .. "." }
  end
  -- (the raids WoW Forever has announced without a date: a card that says so)
  for _, r in ipairs(RG.RAID_LATER or {}) do
    list[#list + 1] = { key = r.raid, title = r.raid, art = art(r.raid), dim = true,
      sub2 = "Coming later", sub2Color = MUTE, sub = r.note or "", subColor = MUTE, tip = r.raid .. "\n" .. (r.note or "Coming later.") }
  end
  -- (a little air over the cards, where the row of tabs was)
  n = n + 1
  local sp = k.getRow(n)
  k.hideAll(sp); sp.itemID, sp.link, sp.kind, sp.h = nil, nil, "space", 8
  sp:SetBackdrop(nil); sp.hl:Hide(); k.glow(sp, false); sp:Show()
  n = n + 1
  RG.UICards(k.getRow(n), list, 2, nil, 2.5)
  -- (no line under the cards about loot that isn't known yet: each card says when it opens, and a raid's own page says
  -- its loot isn't known: the user's call, 2026-12-05, "remove random bits of grey text")
  return n
end

-- a raid's Bosses tab: each boss, its pieces for you (upgrades first), the bosses killed this week ticked
local function bosses(n, r)
  local k, s = K(), S()
  if not lootKnown(r.raid) then
    -- (no loot in the data yet: its bosses, ticked when you killed them this week)
    local soon = opensText(r)
    n = n + 1
    k.setItem(k.getRow(n), nil, nil, "Its loot isn't known yet", GREY .. (soon and (soon .. "  \194\183  ") or "") .. r.size .. " players"
      .. (r.where and ("  \194\183  " .. r.where) or "") .. "|r", "", "", nil, nil, true)
    k.rows[n].icon:SetTexture("Interface\\Icons\\INV_Misc_Head_Dragon_01"); k.rows[n].tip = nil
    n = n + 1; k.setHeader(k.getRow(n), "Its bosses")
    for i, b in ipairs(r.bosses or {}) do
      local killed = RG.RaidCleared and RG.RaidCleared(r.raid, b) or false
      n = n + 1
      local row = k.getRow(n)
      k.setStep(row, i, b, killed, nil, killed and "killed this week" or nil)
      row.tip = killed and "Killed this week: from your saved raid lockout." or nil
    end
    return n
  end
  local per = byBoss(r.raid)
  local tags = setsWith()
  local order = {}
  for _, b in ipairs(r.bosses or {}) do order[#order + 1] = b end
  if per["Raid trash"] then order[#order + 1] = "Raid trash" end
  local total, most = 0, {}
  local rows = {}
  for _, b in ipairs(order) do
    local list = {}
    for _, g in ipairs(per[b] or {}) do
      local d, pct = gainOf(g)
      list[#list + 1] = { g = g, d = d, pct = pct }
      if d then total = total + 1 end
    end
    table.sort(list, function(a, c)
      if (a.d ~= nil) ~= (c.d ~= nil) then return a.d ~= nil end
      if a.d and c.d and a.d ~= c.d then return a.d > c.d end
      return (a.g.score or 0) > (c.g.score or 0)
    end)
    local ups = 0
    for _, e in ipairs(list) do if e.d then ups = ups + 1 end end
    if ups > 0 then most[#most + 1] = { b = b, n = ups } end
    rows[#rows + 1] = { boss = b, list = list }
  end
  table.sort(most, function(a, c) return a.n > c.n end)
  local names = {}
  for i = 1, math.min(3, #most) do names[i] = most[i].b end
  local drops = dropsOf(r.raid) or {}
  n = n + 1
  if total > 0 or (gearKnown(r.raid) and not partly(r)) then
    k.setItem(k.getRow(n), nil, nil, (total > 0 and GREEN or GREY) .. total .. (total == 1 and " upgrade" or " upgrades") .. " for you in " .. r.raid .. "|r",
      GREY .. (#names > 0 and ("Most: " .. table.concat(names, ", ")) or "Nothing here beats your gear yet") .. "  \194\183  " .. r.size .. " players|r", "", "", total > 0 and "green" or nil, nil, true)
  else
    -- (only some of it is known, or only its tokens and other drops: nothing to weigh against your gear yet)
    k.setItem(k.getRow(n), nil, nil, "Not all of its loot is known yet", GREY .. "What its bosses drop, as far as it's known  \194\183  " .. r.size .. " players|r", "", "", nil, nil, true)
  end
  k.rows[n].icon:SetTexture("Interface\\Icons\\INV_Misc_Head_Dragon_01"); k.rows[n].tip = nil
  -- (the piece the panel shows: the one you clicked, else the raid's best upgrade)
  if not s.raidPiece then
    local best
    for _, e in ipairs(rows) do for _, x in ipairs(e.list) do if x.d and (not best or x.d > best.d) then best = x end end end
    s.raidPiece = best and best.g.id or nil
  end
  for _, e in ipairs(rows) do
    local cleared = e.boss ~= "Raid trash" and RG.RaidCleared and RG.RaidCleared(r.raid, e.boss)
    n = n + 1
    k.setHeader(k.getRow(n), (e.boss == "Raid trash" and "Its other creatures" or e.boss) .. (cleared and "  \194\183  killed this week" or ""))
    -- (what else it drops: tier tokens, tomes, quest items, and gear that isn't for your class)
    local mine, other = {}, {}
    for _, x in ipairs(e.list) do mine[x.g.id] = true end
    for _, d in ipairs(drops[e.boss] or {}) do if not mine[d[1]] then other[#other + 1] = d end end
    if #e.list == 0 and #other == 0 then
      n = note(n, GREY .. (dropsOf(r.raid) and "What it drops isn't known yet." or "Nothing for your class.") .. "|r")
    end
    for _, x in ipairs(e.list) do
      local g = x.g
      n = n + 1
      local row = k.getRow(n)
      local name, link, q = k.itemName(g.id)
      -- (the game still fetching it: its name from the raid list meanwhile)
      if not link and g.name then name = GREY .. g.name .. "|r" end
      local _, tok = RG.RaidBossOf(g.src)
      local slot = (k.slotLabel and k.slotLabel[g.slot]) or g.slot or ""
      local tag = tagOf(tags, g.id)
      -- (the gear set it's in goes on its second line: a row this small has room for one word at the right, its gain)
      k.setItem(row, g.id, link, name .. GREY .. "   " .. slot .. (g.tier and ("  \194\183  " .. g.tier) or "") .. "|r",
        GREY .. (tok and ("Its token, " .. tok) or (e.boss == "Raid trash" and "From any of the raid's other creatures" or "Drops from " .. e.boss))
          .. (tag and ("  \194\183  |r" .. TEAL_T .. tag) or "") .. "|r",
        gainText(x.d, x.pct), "", s.raidPiece == g.id and "gold" or nil, q, true)
      local id = g.id
      row.onClick = function() s.raidPiece = id; refresh() end
      row.onRightClick = function() RP.addMenu(id) end
      row.tip = GOLD .. "Click:|r its details in the panel  \194\183  " .. GOLD .. "Right-click:|r add it to a gear set"
    end
    for _, d in ipairs(other) do
      n = n + 1
      local name, link, q = k.itemName(d[1])
      -- (a drop the client hasn't has no name in the raid list: the game's own answer comes when the server sends it)
      if not link and d[2] then name = GREY .. d[2] .. "|r" end
      k.setItem(k.getRow(n), d[1], link, name, GREY .. "Drops from " .. e.boss .. "|r", "", "", nil, q, true)
    end
  end
  return n
end

-- a raid's Attunement tab: Raid Prep's chain, the quest picked in the panel
local function attune(n)
  local k, s = K(), S()
  local pl = RG.AttunementPlan and RG.AttunementPlan()
  if not pl then return note(n, GREY .. "No attunement known for this raid.|r") end
  if not s.raidShown then s.raidShown = true; s.attSel = nil end
  s.attPlan = pl
  local attuned = pl.complete or (RG.AttunementItemInBags and RG.AttunementItemInBags()) or false
  n = n + 1
  local r = k.getRow(n)
  if RG.RequestItem then RG.RequestItem(16309) end
  k.setItem(r, 16309, nil, "Drakefire Amulet", "Opens Onyxia's Lair", "", (attuned and GREEN or GREY) .. (attuned and "Attuned" or (pl.doneN .. " of " .. pl.total .. " quests")) .. "|r", attuned and "green" or nil, nil, true)
  if k.chainRows then n = k.chainRows(n, pl) end
  return n
end

function RP.render()
  local k, s = K(), S()
  local n = 0
  local r = s.raidOpen and raidOf(s.raidOpen)
  if not r then
    -- the cards, and nothing over them (Best for each slot had a tab of its own here and on a raid's page: the Dungeons
    -- page has none, and a boss's pieces already say their gain: the user's call, 2026-12-05)
    s.raidOpen, s.raidTop, s.raidSlot = nil, nil, nil
    return cards(n)
  end
  -- a raid's page: the way back, its tabs
  local hasChain = CHAIN[r.raid]
  local sub = s.raidSub
  if not (sub == "attune" and hasChain) then sub = "bosses" end
  s.raidSub = sub
  -- (the way back and the raid's tabs are in the strip over the page: RG.UIStrips.raids)
  if sub == "attune" then return attune(n) end
  return bosses(n, r)
end

-- The strip over a raid's page (the window's own, UI.lua's SET.stripFill): the way back, the raid's name, and its tabs
-- when it has more than its bosses (they were chips at the top of the list: the review of 2026-12-09)
RG.UIStrips = RG.UIStrips or {}
RG.UIStrips.raids = function()
  local s = S()
  local r = s.raidOpen and raidOf(s.raidOpen)
  if not r then return nil end
  local hasChain = CHAIN[r.raid]
  local sub = (s.raidSub == "attune" and hasChain) and "attune" or "bosses"
  local tabs = {}
  if hasChain then
    local plan = RG.AttunementPlan and RG.AttunementPlan()
    tabs[1] = { key = "bosses", label = "Bosses", fn = function() s.raidSub, s.raidSlot = "bosses", nil; refresh() end, tip = "Boss by boss, every piece it drops for you." }
    tabs[2] = { key = "attune", label = "Attunement" .. (plan and ("  " .. plan.doneN .. "/" .. plan.total) or ""),
      fn = function() s.raidSub = "attune"; refresh() end, tip = "The quests that open it, in order." }
  end
  return { back = { label = "All raids", fn = function() s.raidOpen, s.raidSub, s.raidPiece, s.raidSlot = nil, nil, nil, nil; toTop(); refresh() end, tip = "Back to every raid." },
    pick = { label = r.raid }, tabs = tabs, sel = sub }
end

local entranceLines
-- ---------------------------------------------------------------------------
-- The panel: the piece picked (Bosses), with where it drops and the gear sets it's in
-- ---------------------------------------------------------------------------
-- a raid's entrances for the panel (RaidEntrances.lua): click one with a spot, the arrow to it; one known only by its
-- zone says so (the user's pick of 2026-12-09: Wowhead- or wiki-checked spots only)
entranceLines = function(raid)
  local out = {}
  for _, e in ipairs(RG.RaidEntrances and RG.RaidEntrances(raid) or {}) do
    local i = e.i
    out[#out + 1] = { text = (e.wp and "" or GREY) .. e.label .. (e.wp and "" or "|r"),
      right = e.yards and (math.floor(e.yards + 0.5) .. " yd") or (not e.wp and "spot not known yet") or nil,
      fn = function() if RG.SetRaidGo then RG.SetRaidGo(raid, i) end end,
      tip = (e.note and (e.note .. "\n") or "") .. (e.wp and "Click: the tracker and the arrow take you there." or ("Click: the tracker heads for " .. e.zone .. "; the exact spot isn't known yet.")) }
  end
  if #out == 0 then out[1] = { text = GREY .. "Not known yet.|r" } end
  return out
end

local function picked()
  local s = S()
  if not (s.raidOpen and s.raidPiece) or s.raidSub == "attune" then return nil end
  for _, g in ipairs(RG.RaidList and RG.RaidList() or {}) do if g.id == s.raidPiece then return g end end
  return nil
end
function RP.panel()
  local s = S()
  local r = s.raidOpen and raidOf(s.raidOpen)
  local g = picked()
  if not g then
    if not r then
      -- the cards: your gear sets, how far along each is, and the attunement Waypath+ knows the chain of
      local lines = {}
      for _, set in ipairs(RG.GoalSets and RG.GoalSets() or {}) do
        local info = RG.GearGoalInfo("set:" .. set.id)
        local sid = set.id
        lines[#lines + 1] = { text = set.name .. GREY .. "  \194\183  " .. info.worn .. " of " .. info.total .. " worn|r",
          fn = function() if RG.ShowBestInSlot then RG.ShowBestInSlot(sid) end end, tip = "Click: the set on Gear Sets." }
      end
      if #lines == 0 then lines[1] = { text = GREY .. "None yet: Add to a gear set, on any piece, makes one.|r" } end
      local plan = RG.AttunementPlan and RG.AttunementPlan()
      local l2 = plan and { { text = "Onyxia's Lair" .. GREY .. "  \194\183  " .. (plan.complete and "attuned" or (plan.doneN .. " of " .. plan.total .. " quests")) .. "|r",
        fn = function() open("Onyxia's Lair", "attune") end, tip = "Click: its attunement." } } or nil
      return { icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01", title = "Raids", titleFont = "body", sub = "Click a raid for its bosses and what they drop for you.",
        label = "Your gear sets", lines = lines, label2 = l2 and "Attunements" or nil, count2 = "", lines2 = l2 }
    end
    local soon = opensText(r)
    return { icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01", title = r.raid, titleFont = "body", sub = r.size .. " players  \194\183  level 60"
        .. (r.where and ("  \194\183  " .. r.where) or ""),
      stats = { { "Bosses", tostring(#(r.bosses or {})) }, { "Opens", soon and soon:gsub("^Opens ", "") or "Open", soon and GOLDC or GREENC },
        { "Loot", (gearKnown(r.raid) and not partly(r)) and "Known" or (lootKnown(r.raid) and "Some" or "Not yet"),
          (gearKnown(r.raid) and not partly(r)) and GREENC or (lootKnown(r.raid) and GOLDC) or MUTE } },
      label = "Its bosses", lines = { { text = table.concat(r.bosses or {}, ", ") } },
      label2 = "Entrances", count2 = "", lines2 = entranceLines(r.raid) }
  end
  local k = K()
  local name, _, q = k.itemName(g.id)
  local d, pct = gainOf(g)
  local ok, where = pcall(RG.TierWhere, g.id, g)
  where = ok and where or { places = {} }
  local lines = {}
  for _, p in ipairs(where.places) do
    local words = p.kind == "trash" and (p.place .. "  \194\183  its other creatures") or (p.place .. "  \194\183  " .. tostring(p.who))
    local wp, place = p.wp, p.place
    lines[#lines + 1] = { text = words, right = RG.TierChance and RG.TierChance(p.chance) or nil,
      fn = wp and function() if RG.Follow then RG.Follow({ wp[1], wp[2], wp[3], wp[4] or place }) end end or nil,
      tip = wp and ("Click: the arrow to " .. tostring(wp[4] or place) .. ".") or nil }
  end
  local tags = setsWith()
  local inSets = {}
  for _, set in ipairs(RG.GoalSets and RG.GoalSets() or {}) do
    for inv, id in pairs(set.items) do if id == g.id then inSets[#inSets + 1] = { text = set.name .. GREY .. "  \194\183  " .. slotWord(inv):lower() .. "|r" } end end
  end
  if tags[g.id] == false then inSets[#inSets + 1] = { text = "Pre-raid BiS" .. GREY .. "  \194\183  your pick|r" } end
  local slot = (k.slotLabel and k.slotLabel[g.slot]) or g.slot or ""
  local spec = { icon = RG.ItemIcon and RG.ItemIcon(g.id) or 134400, itemID = g.id, quality = q, title = name,
    sub = slot .. (g.tier and ("  \194\183  " .. g.tier .. " set") or ""),
    stats = { { "Gain", d and gainText(d, pct):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or "-", d and GREENC or nil },
      { "Chance", (where.places[1] and RG.TierChance and RG.TierChance(where.places[1].chance)) or "-" },
      { "Raid", SHORT[g.zone] or tostring(g.zone or "") } },
    label = where.token and (where.token .. " drops from") or "Where it drops", lines = #lines > 0 and lines or { { text = "No source is listed for this piece yet." } },
    fn = function() if RG.ShowItemSource then RG.ShowItemSource(g) end end }
  if #inSets > 0 then spec.label2, spec.count2, spec.lines2 = "In your gear sets", "", inSets end
  return spec
end

function RP.actions()
  local g = picked()
  if not g then
    -- a raid's page without a piece picked: Guide me to its entrance (more than one: which, nearest first)
    local s = S()
    local r = s.raidOpen and raidOf(s.raidOpen)
    if not (r and RG.RaidEntrances) then return nil end
    local list = RG.RaidEntrances(r.raid)
    if #list == 0 then return nil end
    local name = r.raid
    return { { "Guide me there", function() if RG.RaidEntranceMenu then RG.RaidEntranceMenu(name) end end,
      #list > 1 and "The tracker takes you to one of its " .. #list .. " entrances: pick which, nearest first." or "The tracker takes you to its entrance." } }
  end
  local id = g.id
  local list = { { "Add to a gear set", function() RP.addMenu(id) end, "Put it in one of your gear sets (it fills the slot it goes in), or in Pre-raid BiS as your pick." } }
  if g.tier and RG.SetGearGoal then
    local key = "tier:" .. g.tier
    local on = RG.GearGoalKey and RG.GearGoalKey() == key
    list[#list + 1] = { on and ("Going for " .. g.tier) or ("Go for " .. g.tier), function() RG.SetGearGoal(key); if RG.SetTrackerView then RG.SetTrackerView("gear") end end,
      "The tracker's Gear Guide works toward its tier set, piece by piece.", off = on }
  end
  local ok, where = pcall(RG.TierWhere, id, g)
  local p = ok and where and where.places[1]
  if p and p.wp then
    local wp, place = p.wp, p.place
    list[#list + 1] = { "Guide me there", function() if RG.Follow then RG.Follow({ wp[1], wp[2], wp[3], wp[4] or place }) end end, "The arrow to " .. tostring(place) .. "." }
  end
  list[#list + 1] = { "Item details", function() if RG.ShowItemSource then RG.ShowItemSource(g) end end, "Where it drops, and the rest of what Waypath+ knows." }
  return list
end
