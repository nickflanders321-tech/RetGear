-- Waypath+ Journey > Raids (the user's pick of 2026-12-04, option B of the "Raid loot in Journey" mockup: Raid Prep
-- becomes Raids). A card a raid, as Dungeon Quests has a card a dungeon: how many upgrades it has for you and where its
-- attunement stands. A raid's page has Bosses (a strip of its bosses' faces, then the one picked with everything it
-- drops: option C of the raid page mockup, the user's pick of 2026-12-16) and Attunement (Raid Prep's chain, for a raid
-- that asks for one); its panel has the raid's picture, the week in four numbers, a box a boss and its entrances. (Best for each slot was a third tab, and a view over the cards: gone, the user's call of 2026-12-05.) Every
-- piece can go in one of your gear sets (Add to a gear set). RaidGear.lua and RaidTiers.lua have the data;
-- UI.lua's RENDER.raids, SHOWCASE.raids and ACTIONS.raids call these.
-- The raids are WoW Forever's (Classes/RaidGear.lua: The Barrow Deeps, Hyjal Summit and Onyxia's Lair, opening December 9,
-- 2026, and the Scarlet Enclave announced for later; the user's pick of 2026-12-04): their bosses from the game's own data,
-- their loot only once WoW Forever's data has it. Until then a raid says its loot isn't known yet.
local _, RG = ...
local RP = {}
RG.RaidsPage = RP
local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY
local WHITE = "|cffffffff"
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
-- the panel's lines for the gear sets a piece is in (a raid's or a dungeon's: DungeonLoot.lua)
function RP.setLines(id)
  local out = {}
  for _, set in ipairs(RG.GoalSets and RG.GoalSets() or {}) do
    for inv, x in pairs(set.items) do if x == id then out[#out + 1] = { text = set.name .. GREY .. "  \194\183  " .. slotWord(inv):lower() .. "|r" } end end
  end
  if setsWith()[id] == false then out[#out + 1] = { text = "Pre-raid BiS" .. GREY .. "  \194\183  your pick|r" } end
  return out
end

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
  s.raidOpen, s.raidSub, s.raidPiece, s.raidSlot, s.raidBoss, s.raidFaceOff = raid, sub, nil, nil, nil, nil
  toTop(); refresh()
end
--- Open the tab on a raid's page (nil: the cards), at one of its tabs: "bosses", "best" or "attune"
function RG.ShowRaid(raid, sub)
  local s = S()
  s.raidOpen, s.raidSub, s.raidPiece, s.raidSlot, s.raidBoss, s.raidFaceOff = raid, sub, nil, nil, nil, nil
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
      fn = function() open(name, att and not att.complete and not (shown and loot) and "attune" or "over") end,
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

-- ---------------------------------------------------------------------------
-- A raid's Bosses tab (option C of the raid page mockup, the user's pick of 2026-12-16): a strip of its bosses' faces,
-- ticked when killed this week and dim when nothing they drop is known, on one row that slides (its arrows, the mouse
-- wheel); then the boss picked, its face large on the left and everything it drops beside it as squares (the item's
-- icon, its quality's edge, its gain over what you wear in the corner: the user's call of 2026-12-16). A click on an
-- item shows it in the panel, a right-click adds it to a gear set, hovering it shows the game's tooltip.
-- ---------------------------------------------------------------------------
local ARROW = "Interface\\AddOns\\Waypath\\Media\\Icons\\Arrow"
local FOLD = "Interface\\AddOns\\Waypath\\Media\\Icons\\Fold"
local TICK = "Interface\\RaidFrame\\ReadyCheck-Ready"
local SKULL = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01"
local BAG = "Interface\\Icons\\INV_Misc_Bag_10"
local BRASS, GOLDE = { 0.54, 0.416, 0.227, 1 }, { 0.96, 0.82, 0.45, 1 }
local QUALITY = { [0] = { 0.62, 0.62, 0.62 }, { 1, 1, 1 }, { 0.12, 1, 0 }, { 0, 0.44, 0.87 }, { 0.64, 0.21, 0.93 }, { 1, 0.5, 0 } }
local function sz(v) return K().sz(v) end
local function T() return K().T end
local function DPg() return RG.DungeonPage end
local function face(fs, size, head) if head then RG.UIFontHead(fs, size) else RG.UIFont(fs, size) end end

-- a boss's model: the card game's or the one the game told it when you targeted the boss (DungeonLoot.lua)
local function bossDisplay(name)
  local c = RG.ARCADE_RAID_CREATURE and RG.ARCADE_RAID_CREATURE[name]
  return RG.DungeonBossDisplay and RG.DungeonBossDisplay({ n = name, c = c }) or nil
end
-- every creature of a boss that is several to fight (the Council of Thorns' four: RG.ARCADE_RAID_MEMBERS), each with
-- its model: { { d = display, n = its name } }. A boss of one creature: that one. The first is the boss's small face.
local function bossDisplays(name)
  local out = {}
  for _, who in ipairs((RG.ARCADE_RAID_MEMBERS and RG.ARCADE_RAID_MEMBERS[name]) or { name }) do
    local d = bossDisplay(who)
    if d then out[#out + 1] = { d = d, n = who } end
  end
  return out
end
local function bossFace(name) local l = bossDisplays(name); return l[1] and l[1].d or nil end
-- a boss the raid's achievement leaves out (RAID_ORDER's optional): on the page with its loot, never counted among the
-- raid's bosses or asked for to call it cleared (the user, 2026-12-28). How to get to it, as the guides have it.
local SECRET = { ["Umbrinoth"] = "Kill Sonya Darkhallow, then resurrect her: she opens the way. Not needed to clear the raid." }
local function isOptional(r, boss)
  for _, b in ipairs(r.optional or {}) do if b == boss then return true end end
  return false
end
-- the bosses in the raid's order, an optional one after them, and its other creatures last when anything is known to drop
-- from them
local function bossOrder(r, per)
  local out = {}
  for _, b in ipairs(r.bosses or {}) do out[#out + 1] = b end
  for _, b in ipairs(r.optional or {}) do out[#out + 1] = b end
  if per["Raid trash"] or (dropsOf(r.raid) or {})["Raid trash"] then out[#out + 1] = "Raid trash" end
  return out
end
local function bossLabel(b) return b == "Raid trash" and "Its other creatures" or b end
-- everything a boss drops, once each: the raid list's pieces for your class (with their gear data), then WoW Forever's
-- drop data (most of it known to the game's server only: the name comes when the game sends it)
local function lootOf(raid, boss, per)
  local out, at = {}, {}
  for _, g in ipairs(per[boss] or {}) do
    if not at[g.id] then out[#out + 1] = { id = g.id, name = g.name, g = g }; at[g.id] = #out end
  end
  -- (a drop for the other side only is left out: Head of Onyxia is two items, one for each side's quest)
  local side = (RG.PLAYER_FACTION or ""):sub(1, 1)
  for _, d in ipairs((dropsOf(raid) or {})[boss] or {}) do
    local i = at[d[1]]
    if d.side and side ~= "" and d.side ~= side then
    elseif i then out[i].c = out[i].c or d.c
    else out[#out + 1] = { id = d[1], name = d[2], c = d.c }; at[d[1]] = #out end
  end
  return out
end
-- every drop of a raid (for the panel's count of upgrades)
local function allLoot(r, per)
  local out, seen = {}, {}
  for _, b in ipairs(bossOrder(r, per)) do
    for _, e in ipairs(lootOf(r.raid, b, per)) do if not seen[e.id] then seen[e.id] = true; out[#out + 1] = e end end
  end
  return out
end
-- the boss picked: the one clicked, else the first not killed this week that has drops known, else the first
local function pickedBoss(r, order, per)
  local s = S()
  for _, b in ipairs(order) do if b == s.raidBoss then return b end end
  for _, b in ipairs(order) do
    if #lootOf(r.raid, b, per) > 0 and not (RG.RaidCleared and RG.RaidCleared(r.raid, b)) then return b end
  end
  for _, b in ipairs(order) do if #lootOf(r.raid, b, per) > 0 then return b end end
  return order[1]
end
-- (picked from the panel's boxes: the strip slides to show it)
local function pickBoss(b) local s = S(); s.raidBoss, s.raidPiece, s.raidFaceSeek = b, nil, true; refresh() end

-- The strip of faces and the boss box are shared with a dungeon's Bosses tab (DungeonLoot.lua: the user's pick of
-- 2026-12-23, a dungeon's bosses shown as a raid's are). Each is told what to draw by a spec, kept on its row, so the
-- buttons made once act for the page that drew them last.

-- the strip of faces: one row; more bosses than fit slide under it (its arrows at the ends, the mouse wheel over it)
--   spec = { key (the row's), faces = { { id, label, display, bag (true: the other creatures' bag), tick, dim, tip } },
--            sel (the id picked), st (the table the slide is kept in), off, seek (its keys there), pick(id) }
local function slideOn(c, d) local sp = c.spec; sp.st[sp.off] = (sp.st[sp.off] or 0) + d; refresh() end
local function faceStrip(n, spec)
  local DP = DPg()
  local st, order = spec.st, spec.faces
  local c, row; c, row, n = DP.custom(n, spec.key)
  c:SetBackdrop(nil)
  c.spec = spec
  c.faces = c.faces or {}
  local W = K().width()
  local fs, bw, gap = sz(52), sz(82), sz(6)
  local nameH = math.ceil(sz(10.5) * 1.25) * 2
  local cellH = fs + 6 + nameH
  -- how many fit; with more than that, the arrows take room at the ends
  local fit = math.max(1, math.floor((W + gap) / (bw + gap)))
  local aw = 0
  if #order > fit then aw = sz(22); fit = math.max(1, math.floor((W - 2 * (aw + gap) + gap) / (bw + gap))) end
  local most = math.max(0, #order - fit)
  local off = st[spec.off]
  local at
  for i, e in ipairs(order) do if e.id == spec.sel then at = i end end
  if (off == nil or st[spec.seek]) and at then
    off = off or 0
    if at <= off then off = at - 1 elseif at > off + fit then off = at - fit end
  end
  off = math.max(0, math.min(most, off or 0))
  st[spec.off], st[spec.seek] = off, nil
  -- the arrows
  for k, side in ipairs({ "Left", "Right" }) do
    local key = "arr" .. side
    local a = c[key]
    if not a then
      a = CreateFrame("Button", nil, c); c[key] = a
      a.tex = a:CreateTexture(nil, "ARTWORK"); a.tex:SetTexture(FOLD .. side); a.tex:SetPoint("CENTER", 0, 0)
      local hl = a:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.92, 0.65, 0.08)
      local d = k == 1 and -1 or 1
      a:SetScript("OnClick", function() slideOn(c, d * math.max(1, (c.fit or 1) - 1)) end)
    end
    a:SetShown(aw > 0)
    if aw > 0 then
      a:SetSize(aw, fs); a:ClearAllPoints()
      if k == 1 then a:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -4) else a:SetPoint("TOPRIGHT", c, "TOPRIGHT", 0, -4) end
      a.tex:SetSize(sz(14), sz(14))
      local can = (k == 1 and off > 0) or (k == 2 and off < most)
      a:SetEnabled(can); a.tex:SetAlpha(can and 1 or 0.25)
    end
  end
  c.fit = fit
  if aw > 0 then
    c:EnableMouseWheel(true)
    c:SetScript("OnMouseWheel", function(_, d) local o = st[spec.off] or 0; if (d > 0 and o > 0) or (d < 0 and o < most) then slideOn(c, d > 0 and -1 or 1) end end)
  else c:EnableMouseWheel(false); c:SetScript("OnMouseWheel", nil) end
  -- (between the arrows, centred: what's left over on both sides)
  local x0 = aw > 0 and (aw + gap + math.max(0, math.floor((W - 2 * (aw + gap) - (fit * bw + (fit - 1) * gap)) / 2))) or 0
  for i, e in ipairs(order) do
    local f = c.faces[i]
    if not f then
      f = CreateFrame("Button", nil, c)
      f.p = DP.newPortrait(f)
      -- (the tick on a frame of its own over the face: a model in the face would cover a texture of the button's)
      f.tf = CreateFrame("Frame", nil, f); f.tf:SetAllPoints(f.p); f.tf:SetFrameLevel(f.p:GetFrameLevel() + 6)
      f.tick = f.tf:CreateTexture(nil, "OVERLAY")
      f.name = f:CreateFontString(nil, "OVERLAY"); f.name:SetJustifyH("CENTER"); f.name:SetJustifyV("TOP")
      local hl = f:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", f.p, "TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", f.p, "BOTTOMRIGHT", -1, 1)
      hl:SetColorTexture(1, 0.92, 0.65, 0.14)
      f:SetScript("OnClick", function(self) local sp = c.spec; if self.id ~= nil and sp then sp.pick(self.id) end end)
      f:SetScript("OnEnter", function(self) if self.tip then GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show() end end)
      f:SetScript("OnLeave", function() GameTooltip:Hide() end)
      c.faces[i] = f
    end
    local slot = i - off
    if slot < 1 or slot > fit then f:Hide() else
      f:SetSize(bw, cellH)
      f:ClearAllPoints(); f:SetPoint("TOPLEFT", c, "TOPLEFT", x0 + (slot - 1) * (bw + gap), -4)
      if e.bag then
        f.p:SetSize(fs, fs); DP.box(f.p, { 0.043, 0.051, 0.078, 1 }, BRASS)
        f.p.tex:SetTexture(BAG); f.p.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93); f.p.tex:Show()
        if f.p.model then f.p.model:Hide() end
      else DP.setPortrait(f.p, e.display, fs) end
      if e.id == spec.sel then f.p:SetBackdropBorderColor(GOLDE[1], GOLDE[2], GOLDE[3], 1) end
      f.p:ClearAllPoints(); f.p:SetPoint("TOP", f, "TOP", 0, 0)
      f.p:SetAlpha(e.dim and 0.5 or 1)
      f.tick:SetTexture(TICK); f.tick:SetSize(sz(18), sz(18)); f.tick:ClearAllPoints(); f.tick:SetPoint("CENTER", f.p, "BOTTOMRIGHT", -3, 3)
      f.tick:SetShown(e.tick and true or false)
      face(f.name, sz(10.5)); f.name:SetWidth(bw); f.name:SetHeight(nameH); f.name:SetWordWrap(true); f.name:SetText(e.label)
      local col = e.id == spec.sel and T().title or (e.dim and T().mute or T().text)
      f.name:SetTextColor(col[1], col[2], col[3], 1)
      f.name:ClearAllPoints(); f.name:SetPoint("TOP", f.p, "BOTTOM", 0, -4)
      f.id, f.tip = e.id, e.tip
      f:Show()
    end
  end
  for i = #order + 1, #c.faces do c.faces[i]:Hide() end
  row.h = cellH + 12
  row:Show()
  return n
end

-- an item's click: Shift links it in chat, Ctrl tries it on, else it's shown in the panel; a right-click adds it to a set
local function itemClick(self, button)
  local id = self.itemID
  local sp = self:GetParent().spec
  if not (id and sp) then return end
  if button == "RightButton" then RP.addMenu(id) return end
  local link = select(2, RG.ItemInfo(id))
  if link and IsModifiedClick then
    local insert = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
    if IsModifiedClick("CHATLINK") and insert then insert(link) return end
    if IsModifiedClick("DRESSUP") and DressUpItemLink then DressUpItemLink(link) return end
  end
  sp.setPiece((sp.piece ~= id) and id or nil)
  refresh()
end
-- an item's name and quality, or what to say while the game hasn't sent it
local function itemWords(e)
  local name, _, q = RG.ItemInfo(e.id)
  if name then return name, q or 1 end
  local _, state = DPg().itemFacts(e.id)
  if e.name then return e.name, 1 end
  return state == "unknown" and ("Item " .. e.id) or "Loading...", nil
end

-- the boss picked: its face large, and what it drops
--   spec = { key (the row's), label, state (the line under the model), stateColor, display (nil: icon), icon,
--            displays = { { d = display, n = name } } (a boss of several creatures: a model each, side by side, named),
--            loot = { { id, name, note (a line for its tooltip) } }, piece (the item picked), setPiece(id) }
local function bossBox(n, spec)
  local DP = DPg()
  local c, row; c, row, n = DP.custom(n, spec.key)
  c:SetBackdrop(nil)
  c.spec = spec
  local W = K().width()
  local mw, mh = sz(150), sz(200)
  local shows = spec.displays or (spec.display and { { d = spec.display } }) or {}
  if RG.WorldLoading and RG.WorldLoading() then shows = {} end
  -- (several creatures: the box widens, a column each, but leaves the drops at least 45% of the row)
  local colW = mw - 8
  if #shows > 1 then
    colW = math.min(sz(105), math.floor((W * 0.55 - 8) / #shows))
    mw = colW * #shows + 8
  end
  -- the face: its model when the game has told Waypath+ which it is, else a skull
  if not c.mbox then
    local m = CreateFrame("Frame", nil, c, "BackdropTemplate"); c.mbox = m
    m.tex = m:CreateTexture(nil, "ARTWORK"); m.tex:SetPoint("CENTER", 0, 0)
    m.name = m:CreateFontString(nil, "OVERLAY"); m.name:SetJustifyH("CENTER"); m.name:SetPoint("TOP", 0, -8)
    m.state = m:CreateFontString(nil, "OVERLAY"); m.state:SetJustifyH("CENTER"); m.state:SetPoint("BOTTOM", 0, 8)
  end
  local m = c.mbox
  m:SetSize(mw, mh); m:ClearAllPoints(); m:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -6)
  DP.box(m, { 0.043, 0.035, 0.024, 1 }, BRASS)
  face(m.name, sz(11.5), true); m.name:SetWidth(mw - 12); m.name:SetWordWrap(true); m.name:SetText(spec.label:upper())
  m.name:SetTextColor(T().title[1], T().title[2], T().title[3], 1)
  face(m.state, sz(10.5)); m.state:SetWidth(mw - 12); m.state:SetWordWrap(true); m.state:SetText(spec.state or "")
  local sc = spec.stateColor or T().mute
  m.state:SetTextColor(sc[1], sc[2], sc[3], 1)
  m.models, m.names = m.models or {}, m.names or {}
  local drawn = 0
  for i, e in ipairs(shows) do
    local pm = m.models[i]
    if not pm then
      local ok, f = pcall(CreateFrame, "PlayerModel", nil, m)
      if ok and f and f.SetDisplayInfo then
        pm = f; m.models[i] = pm
        -- The game sets a model's camera when the model has loaded, and a frame that showed another creature before
        -- keeps that one's: a tree stood at the box's left edge, an imp small in its middle. So, once loaded: the whole
        -- body, in the middle, the camera as far back as its model needs (ModelCams.lua), as the step's picture does.
        pm:SetScript("OnModelLoaded", function(self)
          pcall(function()
            if self.SetPortraitZoom then self:SetPortraitZoom(0) end
            if self.SetPosition then self:SetPosition(0, 0, 0) end
            -- (the game turns a model about where it stands: one that stands well away from where its camera looks,
            -- Nythus's tree, swung out to the box's left edge when turned. Those face the camera: ModelCams.lua)
            local fid = self.GetModelFileID and self:GetModelFileID()
            if self.SetFacing then self:SetFacing((fid and RG.MODEL_FAR and RG.MODEL_FAR[fid]) and 0 or 0.4) end
            if self.SetCamDistanceScale then
              self:SetCamDistanceScale((fid and RG.MODEL_CAM and RG.MODEL_CAM[fid]) or 1)
            end
          end)
        end)
      end
    end
    if not pm then break end
    drawn = i
    local x = 4 + (i - 1) * colW
    pm:ClearAllPoints()
    pm:SetPoint("TOPLEFT", m, "TOPLEFT", x, -sz(30)); pm:SetPoint("BOTTOMRIGHT", m, "TOPLEFT", x + colW, -(mh - sz(#shows > 1 and 40 or 24)))
    pm:Show()
    if pm.shown ~= e.d then
      pm.shown = e.d
      if pm.ClearModel then pcall(pm.ClearModel, pm) end
      pcall(pm.SetDisplayInfo, pm, e.d)
    end
    -- (several creatures: each one's name under it)
    local fs = m.names[i]
    if not fs then fs = m:CreateFontString(nil, "OVERLAY"); fs:SetJustifyH("CENTER"); m.names[i] = fs end
    face(fs, sz(9.5)); fs:SetWidth(colW - 2); fs:SetWordWrap(false)
    fs:SetText(#shows > 1 and e.n or ""); fs:SetTextColor(T().text[1], T().text[2], T().text[3], 1)
    fs:ClearAllPoints(); fs:SetPoint("TOP", m, "TOPLEFT", x + colW / 2, -(mh - sz(38)))
    fs:SetShown(#shows > 1 and e.n ~= nil)
  end
  for i = drawn + 1, #m.models do m.models[i]:Hide() end
  for i = drawn + 1, #m.names do m.names[i]:Hide() end
  if drawn > 0 then m.tex:Hide()
  else
    m.tex:SetTexture(spec.icon or SKULL); m.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    m.tex:SetSize(sz(64), sz(64)); m.tex:SetAlpha(0.55); m.tex:Show()
  end
  -- what it drops, a square each: upgrades for you first, the biggest first, then the data's order
  local loot = spec.loot
  local x0 = mw + sz(16)
  local avail = W - x0
  local ic, gap = sz(40), sz(6)
  local cols = math.max(1, math.floor((avail + gap) / (ic + gap)))
  c.items = c.items or {}
  if not c.none then c.none = c:CreateFontString(nil, "OVERLAY"); c.none:SetJustifyH("LEFT") end
  face(c.none, sz(12)); c.none:SetText(spec.none or "What it drops isn't known yet."); c.none:SetWidth(avail)
  c.none:SetTextColor(T().mute[1], T().mute[2], T().mute[3], 1)
  c.none:ClearAllPoints(); c.none:SetPoint("TOPLEFT", c, "TOPLEFT", x0, -12); c.none:SetShown(#loot == 0)
  local list = {}
  for i, e in ipairs(loot) do list[i] = { e = e, d = DP.upgrade(e.id), i = i } end
  table.sort(list, function(a, b)
    if (a.d ~= nil) ~= (b.d ~= nil) then return a.d ~= nil end
    if a.d and b.d and a.d ~= b.d then return a.d > b.d end
    return a.i < b.i
  end)
  for i, x in ipairs(list) do
    local e = x.e
    local b = c.items[i]
    if not b then
      b = CreateFrame("Button", nil, c, "BackdropTemplate"); b:RegisterForClicks("AnyUp")
      b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 2, -2); b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
      b.plus = b:CreateFontString(nil, "OVERLAY"); b.plus:SetJustifyH("RIGHT"); b.plus:SetPoint("BOTTOMRIGHT", -2, 2)
      local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 2, -2); hl:SetPoint("BOTTOMRIGHT", -2, 2); hl:SetColorTexture(1, 1, 1, 0.15)
      b:SetScript("OnClick", itemClick)
      b:SetScript("OnEnter", function(self)
        if not self.itemID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not pcall(GameTooltip.SetItemByID, GameTooltip, self.itemID) then GameTooltip:SetText(self.words or ("Item " .. self.itemID)) end
        if self.note then GameTooltip:AddLine(self.note, 0.69, 0.62, 0.48, true) end
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      c.items[i] = b
    end
    local name, q = itemWords(e)
    local qc = QUALITY[q or 1] or QUALITY[1]
    local edge = spec.piece == e.id and GOLDE or (q and { qc[1], qc[2], qc[3], 0.9 }) or { 0.3, 0.26, 0.18, 1 }
    DP.box(b, { 0.06, 0.045, 0.03, 1 }, edge)
    b.icon:SetTexture(RG.ItemIcon(e.id) or 134400); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    -- (its gain over what you wear, in the corner like a stack's count)
    RG.UIFont(b.plus, sz(10.5), "OUTLINE"); b.plus:SetText(x.d and string.format("+%.0f", x.d) or "")
    b.plus:SetTextColor(T().green[1], T().green[2], T().green[3], 1)
    local col, rw = (i - 1) % cols, math.floor((i - 1) / cols)
    b:SetSize(ic, ic); b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", x0 + col * (ic + gap), -(6 + rw * (ic + gap)))
    b.itemID, b.words, b.note = e.id, name, e.note
    b:Show()
  end
  for i = #list + 1, #c.items do c.items[i]:Hide() end
  local rows = math.ceil(#list / cols)
  row.h = math.max(mh, rows * (ic + gap)) + 14
  row:Show()
  return n
end
RP.faceStrip, RP.bossBox = faceStrip, bossBox

local function bosses(n, r)
  local s = S()
  local per = byBoss(r.raid)
  local order = bossOrder(r, per)
  if #order == 0 then return note(n, GREY .. "Its bosses aren't known yet.|r") end
  local sel = pickedBoss(r, order, per)
  s.raidBoss = sel
  local faces = {}
  for i, b in ipairs(order) do
    local known = #lootOf(r.raid, b, per)
    local killed = b ~= "Raid trash" and RG.RaidCleared and RG.RaidCleared(r.raid, b) or false
    faces[i] = { id = b, label = bossLabel(b), bag = b == "Raid trash", display = b ~= "Raid trash" and bossFace(b) or nil,
      tick = killed, dim = known == 0,
      tip = bossLabel(b) .. (isOptional(r, b) and ("\n" .. GOLD .. "Secret boss|r" .. (SECRET[b] and ("\n" .. SECRET[b]) or "")) or "") .. (killed and ("\n" .. GREEN .. "Killed this week|r") or "")
        .. "\n" .. GREY .. (known > 0 and (known .. (known == 1 and " drop known" or " drops known")) or "What it drops isn't known yet") .. "|r" }
  end
  n = faceStrip(n, { key = "raidfaces", faces = faces, sel = sel, st = s, off = "raidFaceOff", seek = "raidFaceSeek",
    pick = function(b) local s2 = S(); s2.raidBoss, s2.raidPiece = b, nil; refresh() end })
  local trash = sel == "Raid trash"
  local killed = not trash and RG.RaidCleared and RG.RaidCleared(r.raid, sel) or false
  if isOptional(r, sel) and SECRET[sel] then n = note(n, GOLD .. "Secret boss|r  \194\183  " .. SECRET[sel]) end
  return bossBox(n, { key = "raidboss", label = bossLabel(sel), state = trash and "" or (killed and "Killed this week" or "Not killed this week"),
    stateColor = killed and T().green or T().mute, displays = not trash and bossDisplays(sel) or nil, icon = trash and BAG or SKULL,
    loot = lootOf(r.raid, sel, per), piece = s.raidPiece, setPiece = function(id) S().raidPiece = id end })
end
-- what the panel needs of a raid's page: the bosses in order, what each drops, the boss picked (RP.panel)
RP.bossOrder, RP.lootOf, RP.allLoot, RP.byBoss, RP.bossLabel = bossOrder, lootOf, allLoot, byBoss, bossLabel
RP.pickBoss, RP.pickedBoss, RP.ARROW = pickBoss, pickedBoss, ARROW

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

-- the tab a raid's page is on: Overview unless Bosses, or Attunement for a raid with its chain, is asked for
function RP.sub(r)
  local sub = S().raidSub
  if sub == "bosses" or (sub == "attune" and CHAIN[r.raid]) then return sub end
  return "over"
end

-- A raid's Overview (R1 of the page mockup, the user's pick of 2026-12-23): its picture, its numbers, its ways in and its
-- bosses down the list; the panel has your week and what to know before you go (RP.panel)
local function overview(n, r)
  local DP, s = DPg(), S()
  local per = byBoss(r.raid)
  local soon = opensText(r)
  n = DP.banner(n, art(r.raid), r.raid, "Raid" .. (r.where and ("  \194\183  " .. r.where) or "") .. (soon and ("  \194\183  " .. soon) or ""))
  local function toBosses(b) return function() s.raidSub, s.raidPiece = "bosses", nil; if b then s.raidBoss, s.raidFaceSeek = b, true end; toTop(); refresh() end end
  local nb, drops = #(r.bosses or {}), #allLoot(r, per)
  n = DP.tiles(n, {
    { "Level", "60" },
    { "Group", r.size .. " players" },
    { "Bosses", nb > 0 and tostring(nb) or "Not known", nb == 0 and MUTE or nil, nb > 0 and "Click: every boss, with what it drops for you." or nil, nb > 0 and toBosses() or nil },
    { "Drops known", tostring(drops), drops == 0 and MUTE or nil, "What its bosses are known to drop, from WoW Forever's data." .. (drops > 0 and "\nClick: see them." or ""), drops > 0 and toBosses() or nil },
  }, 4)
  -- its ways in: a click, the tracker and the arrow take you there
  local ways = RG.RaidEntrances and RG.RaidEntrances(r.raid) or {}
  if #ways > 0 then
    n = DP.group(n, #ways == 1 and "Way in" or "Ways in")
    local raid = r.raid
    for _, e in ipairs(ways) do
      local i = e.i
      n = DP.line(n, { icon = ARROW, iconSize = 20, iconDim = not e.wp, title = e.label, sub = e.note,
        right = e.yards and (math.floor(e.yards + 0.5) .. " yd") or (e.wp and "arrow" or "spot not known yet"), rightColor = e.wp and T().title or nil,
        key = "raidway", fn = function() if RG.SetRaidGo then RG.SetRaidGo(raid, i) end end,
        tip = e.wp and "Click: the tracker and the arrow take you there." or ("Click: the tracker heads for " .. tostring(e.zone) .. "; the exact spot isn't known yet.") })
    end
  end
  -- its key: the brooch, then each step to it, as a dungeon's key on its Quests tab (Keys.lua's RG.RaidKeyState)
  if RG.RAID_KEY and RG.RAID_KEY.raid == r.raid and DP.questCard then
    local st = RG.RaidKeyState()
    local k, th = st.key, K().T
    n = DP.group(n, "Its key")
    if RG.RequestItem then RG.RequestItem(k.item) end
    n = DP.questCard(n, { icon = RG.ItemIcon(k.item), iconSize = 30, title = k.name, titleColor = th.title, stripe = th.gold, key = "raidkey",
      sub = "Opens " .. k.opens .. ". You can enter the raid without it.", right = st.have and "You have it" or (st.doneN .. " of " .. st.total .. " steps"),
      rightColor = st.have and GREENC or th.title, bar = not st.have and { st.doneN, st.total } or nil, itemID = k.item })
    if not st.have then
      local lit
      for i, x in ipairs(st.steps) do
        local wp = not x.done and x.wp or nil
        local isNext = not x.done and not lit
        if isNext then lit = true end
        n = DP.questCard(n, { number = not x.done and i or nil, tick = x.done or nil, title = x.text, titleColor = x.done and th.dim or nil, sub = not x.done and x.sub or nil,
          right = x.of and (x.n .. " / " .. x.of) or (x.done and "Done") or (wp and "arrow") or nil,
          rightColor = x.done and GREENC or th.title, stripe = x.done and { 0.45, 0.62, 0.47 } or (isNext and th.title or th.dim), key = "raidkeystep",
          fn = wp and function() if RG.Follow then RG.Follow({ wp[1], wp[2], wp[3], wp[4] }) end end or nil,
          tip = wp and (x.text .. "\n\n" .. GOLD .. "Click:|r the arrow to " .. wp[4]) or nil })
      end
    end
  end
  -- its bosses, a box each: a click opens it on the Bosses tab
  if nb > 0 then
    n = DP.group(n, "Bosses", "All bosses and loot  \226\128\186", nil, toBosses(), "Click: every boss, with what it drops for you.")
    local cards = {}
    local list = {}
    for _, b in ipairs(r.bosses) do list[#list + 1] = b end
    for _, b in ipairs(r.optional or {}) do list[#list + 1] = b end
    for i, b in ipairs(list) do
      local secret = isOptional(r, b)
      local killed = RG.RaidCleared and RG.RaidCleared(r.raid, b) or false
      local k = #lootOf(r.raid, b, per)
      cards[i] = { display = bossFace(b), title = b,
        sub = killed and (GREEN .. "Killed this week|r") or (secret and (GOLD .. "Secret boss|r")) or (k == 0 and "Drops not known yet" or (k .. (k == 1 and " drop known" or " drops known"))),
        fn = toBosses(b), tip = b .. "\n" .. (secret and SECRET[b] and (SECRET[b] .. "\n") or "") .. GOLD .. "Click:|r it and what it drops" }
    end
    n = DP.cards(n, cards, "raidbosscards")
  end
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
  -- a raid's page: the way back, its tabs (Overview, Bosses and, for a raid with an attunement chain, Attunement: the
  -- page mockup's R1, the user's pick of 2026-12-23). A tab it hasn't (Best for each slot, gone) is its Overview.
  local sub = RP.sub(r)
  s.raidSub = sub
  -- (the way back and the raid's tabs are in the strip over the page: RG.UIStrips.raids)
  if sub == "attune" then return attune(n) end
  if sub == "bosses" then return bosses(n, r) end
  return overview(n, r)
end

-- The strip over a raid's page (the window's own, UI.lua's SET.stripFill): the way back, the raid's name, and its tabs
-- when it has more than its bosses (they were chips at the top of the list: the review of 2026-12-09)
RG.UIStrips = RG.UIStrips or {}
RG.UIStrips.raids = function()
  local s = S()
  local r = s.raidOpen and raidOf(s.raidOpen)
  if not r then return nil end
  local sub = RP.sub(r)
  local tabs = {
    { key = "over", label = "Overview", fn = function() s.raidSub, s.raidPiece = "over", nil; toTop(); refresh() end, tip = "The raid: its ways in, its bosses and your week." },
    { key = "bosses", label = "Bosses", fn = function() s.raidSub, s.raidSlot = "bosses", nil; toTop(); refresh() end, tip = "Boss by boss, every piece it drops for you." },
  }
  if CHAIN[r.raid] then
    tabs[3] = { key = "attune", label = "Attunement", fn = function() s.raidSub = "attune"; toTop(); refresh() end, tip = "The quests that open it, in order." }
  end
  -- (the way to it in the strip, as a dungeon's page has it: more than one entrance asks which, nearest first)
  local name, ways = r.raid, RG.RaidEntrances and RG.RaidEntrances(r.raid) or {}
  local button = #ways > 0 and { label = "Guide me to the entrance", short = "Entrance", fn = function() if RG.RaidEntranceMenu then RG.RaidEntranceMenu(name) end end,
    tip = #ways > 1 and ("The tracker takes you to one of its " .. #ways .. " entrances: pick which, nearest first.") or "The tracker takes you to its entrance." } or nil
  return { back = { label = "All raids", fn = function() s.raidOpen, s.raidSub, s.raidPiece, s.raidSlot, s.raidBoss, s.raidFaceOff = nil, nil, nil, nil, nil, nil; toTop(); refresh() end, tip = "Back to every raid." },
    pick = { label = r.raid }, tabs = tabs, sel = sub, button = button }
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
    out[#out + 1] = { card = true, icon = RP.ARROW, text = (e.wp and "" or GREY) .. e.label .. (e.wp and "" or "|r"),
      right = e.yards and (math.floor(e.yards + 0.5) .. " yd") or (not e.wp and "spot not known yet") or nil,
      fn = function() if RG.SetRaidGo then RG.SetRaidGo(raid, i) end end,
      tip = (e.note and (e.note .. "\n") or "") .. (e.wp and "Click: the tracker and the arrow take you there." or ("Click: the tracker heads for " .. e.zone .. "; the exact spot isn't known yet.")) }
  end
  if #out == 0 then out[1] = { text = GREY .. "Not known yet.|r" } end
  return out
end

-- the drop picked on a raid's page, with the boss it's from: { id, name, c, g (the raid list's piece, when it's one), boss }
local function picked()
  local s = S()
  if not (s.raidOpen and s.raidPiece) or s.raidSub == "attune" or s.raidSub == "over" then return nil end
  local r = raidOf(s.raidOpen)
  if not r then return nil end
  local per = RP.byBoss(r.raid)
  for _, b in ipairs(RP.bossOrder(r, per)) do
    for _, e in ipairs(RP.lootOf(r.raid, b, per)) do
      if e.id == s.raidPiece then e.boss = b; return e, r end
    end
  end
  return nil
end
-- "4 days", "9 hours", "25 min"
local function timeWords(sec)
  local d, h = math.floor(sec / 86400), math.floor(sec / 3600)
  if d >= 1 then return d .. (d == 1 and " day" or " days") end
  if h >= 1 then return h .. (h == 1 and " hour" or " hours") end
  return math.max(1, math.floor(sec / 60)) .. " min"
end
-- the Barrow Deeps' shards: one from each of its first five bosses (RAID_DROPS)
local SHARDS = { ["The Barrow Deeps"] = RG.RAID_KEY.shards }
-- a raid's week at a glance: bosses killed, when the lockout ends, its key, upgrades for you (panel 2 of the mockup)
local function weekTiles(r, per)
  local killed, all = 0, #(r.bosses or {})
  for _, b in ipairs(r.bosses or {}) do if RG.RaidCleared and RG.RaidCleared(r.raid, b) then killed = killed + 1 end end
  local tiles = { { "Killed this week", killed .. " / " .. all, killed > 0 and GREENC or nil, "Bosses killed since the weekly reset, from your saved raid lockout." } }
  local left = RG.RaidResetIn and RG.RaidResetIn(r.raid)
  tiles[2] = { "Lockout ends", left and timeWords(left) or "Not saved", (not left) and MUTE or nil,
    left and "When your lockout ends and its bosses can be killed again." or "You aren't saved to it this week." }
  local loot = RP.allLoot(r, per)
  if SHARDS[r.raid] then
    local have = 0
    have = RG.RaidKeyState().shards   -- (all five once they're combined)
    tiles[3] = { "Shards", have .. " / " .. #SHARDS[r.raid], have == #SHARDS[r.raid] and GREENC or GOLDC, "Corrupted Shards: one drops from each of its first five bosses. In your bags and bank." }
  elseif CHAIN[r.raid] and RG.AttunementPlan then
    local plan = RG.AttunementPlan()
    local attuned = plan and (plan.complete or (RG.AttunementItemInBags and RG.AttunementItemInBags()))
    tiles[3] = { "Drakefire Amulet", attuned and "Attuned" or (plan and (plan.doneN .. " / " .. plan.total) or "-"), attuned and GREENC or GOLDC,
      "Its attunement: the quests are on the Attunement tab." }
  else
    tiles[3] = { "Drops known", tostring(#loot), nil, "What its bosses are known to drop, from WoW Forever's data." }
  end
  local ups = 0
  local DP = RG.DungeonPage
  for _, e in ipairs(loot) do if DP and DP.upgrade(e.id) then ups = ups + 1 end end
  tiles[4] = { "Upgrades", tostring(ups), ups > 0 and GREENC or MUTE, "Upgrades for you: its drops that beat what you wear, scored with your stat weights." }
  return tiles
end
-- a box for each boss: green when killed this week, gold-edged when it's the one shown; a click shows it
local function bossPips(r, per)
  local s = S()
  local order = RP.bossOrder(r, per)
  local sel = s.raidBoss or RP.pickedBoss(r, order, per)
  local out = {}
  for i, b in ipairs(order) do
    local killed = b ~= "Raid trash" and RG.RaidCleared and RG.RaidCleared(r.raid, b) or false
    local known = #RP.lootOf(r.raid, b, per) > 0
    out[i] = { text = b == "Raid trash" and "+" or tostring(i), done = killed, dim = not known, sel = b == sel,
      fn = function() RP.pickBoss(b) end,
      tip = RP.bossLabel(b) .. (killed and ("\n" .. GREEN .. "Killed this week|r") or "") .. (known and "" or ("\n" .. GREY .. "What it drops isn't known yet|r")) }
  end
  return out
end

-- the raid key as a line of a panel's checklist: how far along (the shards, then the steps), and what it opens
local function keyLine(st, fn)
  local k = st.key
  local n, of, what = st.shards, #k.shards, " shards"
  if st.shards == #k.shards then n, of, what = st.doneN, st.total, " steps done" end
  local tip = k.name .. "\n" .. GREY .. (st.have and "You have it. It opens " or "It opens ") .. k.opens .. " in " .. k.raid .. ". You can enter the raid without it.|r"
    .. (st.have and "" or ("\n" .. n .. " of " .. of .. what))
    .. (fn and ("\n\n" .. GOLD .. "Click:|r how to get it") or "")
  local opens = "Opens Barrow Deeps' last three bosses"
  if st.have then return { part = true, done = true, text = GREY .. k.name .. "|r", tip = tip, fn = fn, act = { text = "|cff7a6e58" .. opens .. "|r", fn = fn, tip = tip }, gap = 8 } end
  return { part = true, text = WHITE .. k.name .. "|r", tip = tip, fn = fn, right = GOLD .. n .. "/" .. of .. "|r", bar = { n, of },
    act = { text = GREY .. opens .. "|r", fn = fn, tip = tip }, gap = 10 }
end

-- the panel beside the raids' cards: attunements and the raid key, the ones still to get first
local function keysPanel()
  local todo, have = {}, {}
  local plan = RG.AttunementPlan and RG.AttunementPlan()
  if plan then
    local fn = function() open("Onyxia's Lair", "attune") end
    local tip = "Drakefire Amulet\n" .. GREY .. "Everyone needs it to enter Onyxia's Lair.|r\n\n" .. GOLD .. "Click:|r its quests, in order"
    if plan.complete or (RG.AttunementItemInBags and RG.AttunementItemInBags()) then
      have[#have + 1] = { part = true, done = true, text = GREY .. "Drakefire Amulet|r", tip = tip, fn = fn, act = { text = "|cff7a6e58Opens Onyxia's Lair|r", fn = fn, tip = tip }, gap = 8 }
    else
      todo[#todo + 1] = { part = true, text = WHITE .. "Drakefire Amulet|r", tip = tip, fn = fn, right = GOLD .. plan.doneN .. "/" .. plan.total .. "|r",
        bar = { plan.doneN, plan.total }, act = { text = GREY .. "Opens Onyxia's Lair|r", fn = fn, tip = tip }, gap = 10 }
    end
  end
  if RG.RaidKeyState then
    local st = RG.RaidKeyState()
    local list = st.have and have or todo
    list[#list + 1] = keyLine(st, function() open(st.key.raid, "over") end)
  end
  local all, lines = #todo + #have, {}
  for _, e in ipairs(todo) do lines[#lines + 1] = e end
  for _, e in ipairs(have) do lines[#lines + 1] = e end
  return { icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01", title = "Raid Access", titleFont = "body",
    sub = #todo == 0 and "You have everything the raids ask for" or (#have .. " of " .. all .. " attunements and keys"),
    bar = all > 0 and { #have, all, #have .. " / " .. all } or nil, bare = true, lines = lines }
end

-- a raid's Overview in the panel (R1 of the page mockup): your week in four numbers, and what to know before you go:
-- its attunement, when it opens, its key
local function overviewPanel(r)
  local s = S()
  local per = RP.byBoss(r.raid)
  local left = RG.RaidResetIn and RG.RaidResetIn(r.raid)
  local before = {}
  if CHAIN[r.raid] and RG.AttunementPlan then
    local plan = RG.AttunementPlan()
    local attuned = plan and (plan.complete or (RG.AttunementItemInBags and RG.AttunementItemInBags()))
    before[#before + 1] = { text = "Drakefire Amulet" .. GREY .. "  \194\183  " .. (attuned and "attuned" or (plan and (plan.doneN .. " of " .. plan.total .. " quests") or "its attunement")) .. "|r",
      fn = function() s.raidSub = "attune"; toTop(); refresh() end, tip = "It opens the raid. Click: its quests, in order." }
  else before[#before + 1] = { text = "No attunement: anyone at level 60 can go in." } end
  local soon = opensText(r)
  if soon then before[#before + 1] = { text = soon .. "." } end
  -- its key (its steps are down the list: overview)
  local key = RG.RAID_KEY and RG.RAID_KEY.raid == r.raid and RG.RaidKeyState() or nil
  if key then
    before[#before + 1] = keyLine(key, nil)
  end
  return { icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", title = "This week", titleFont = "body",
    sub = left and ("Your lockout ends in " .. timeWords(left) .. ".") or "You aren't saved to it this week.",
    bare = true, lines = { { tiles = weekTiles(r, per) } },
    label2 = "Before you go", count2 = "", lines2 = before }
end

function RP.panel()
  local s = S()
  local r = s.raidOpen and raidOf(s.raidOpen)
  local e = picked()
  if not e then
    if not r then
      -- the cards: what the raids ask for, as one checklist under a bar, as Dungeons has its keys (the user, 2026-12-28)
      return keysPanel()
    end
    if RP.sub(r) == "over" then return overviewPanel(r) end
    -- a raid's page (panel 2 of the raid page mockup, the user's pick of 2026-12-16): its picture with its name on it,
    -- Guide me there, the week in four numbers, a box for each boss, and its entrances
    local soon = opensText(r)
    local per = RP.byBoss(r.raid)
    return { banner = art(r.raid), icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01", title = r.raid, titleFont = "body",
      sub = (soon and (soon .. "  \194\183  ") or "") .. r.size .. " players  \194\183  level 60" .. (r.where and ("  \194\183  " .. r.where) or ""),
      label = "This week", lines = { { tiles = weekTiles(r, per) }, { pips = bossPips(r, per), gap = 4 } },
      label2 = "Entrances", count2 = "", lines2 = entranceLines(r.raid) }
  end
  local k = K()
  local g = e.g
  local name, _, q = k.itemName(e.id)
  if not select(2, RG.ItemInfo(e.id)) and e.name then name = e.name end
  local DP = RG.DungeonPage
  local d = DP and DP.upgrade(e.id)
  local pct
  if g then local gd, gp = gainOf(g); if gd then d, pct = gd, gp end end
  local where = { places = {} }
  if g then local ok, w = pcall(RG.TierWhere, g.id, g); if ok and w then where = w end end
  local lines = {}
  for _, p in ipairs(where.places) do
    local words = p.kind == "trash" and (p.place .. "  \194\183  its other creatures") or (p.place .. "  \194\183  " .. tostring(p.who))
    local wp, place = p.wp, p.place
    lines[#lines + 1] = { text = words, right = RG.TierChance and RG.TierChance(p.chance) or nil,
      fn = wp and function() if RG.Follow then RG.Follow({ wp[1], wp[2], wp[3], wp[4] or place }) end end or nil,
      tip = wp and ("Click: the arrow to " .. tostring(wp[4] or place) .. ".") or nil }
  end
  local chance = e.c and (e.c >= 10 and string.format("%d%%", math.floor(e.c + 0.5)) or string.format("%.1f%%", e.c)) or nil
  if #lines == 0 then
    local boss = e.boss
    lines[1] = { text = RP.bossLabel(boss) .. GREY .. "  \194\183  " .. r.raid .. "|r", right = chance,
      fn = function() RP.pickBoss(boss) end,
      tip = "Click: the boss and everything it drops." .. (chance and "\nThe chance is from WoW Forever players' loot counts: only a few kills so far." or "") }
  end
  local inSets = RP.setLines(e.id)
  local kind = DP and DP.itemType(e.id) or ""
  if g and kind == "" then kind = (k.slotLabel and k.slotLabel[g.slot]) or g.slot or "" end
  local gainWord = d and ((pct and pct >= 1) and string.format("+%d%%", math.floor(pct + 0.5)) or string.format("+%.0f", d)) or "-"
  local spec = { icon = RG.ItemIcon and RG.ItemIcon(e.id) or 134400, itemID = e.id, quality = q, title = name,
    sub = kind .. ((g and g.tier) and ("  \194\183  " .. g.tier .. " set") or ""),
    stats = { { "Gain", gainWord, d and GREENC or nil },
      { "Chance", (where.places[1] and RG.TierChance and RG.TierChance(where.places[1].chance)) or chance or "-" },
      { "Raid", SHORT[r.raid] or r.raid } },
    label = where.token and (where.token .. " drops from") or "Drops from", lines = lines,
    fn = g and function() if RG.ShowItemSource then RG.ShowItemSource(g) end end or nil }
  if #inSets > 0 then spec.label2, spec.count2, spec.lines2 = "In your gear sets", "", inSets end
  return spec
end

function RP.actions()
  local e = picked()
  -- (a raid's page without a piece picked has none: Guide me to the entrance is in the strip over the page)
  if not e then return nil end
  local id, g = e.id, e.g
  local list = {}
  if #(RG.GoalSlotsFor and RG.GoalSlotsFor(id) or {}) > 0 then
    list[1] = { "Add to a gear set", function() RP.addMenu(id) end, "Put it in one of your gear sets (it fills the slot it goes in), or in Pre-raid BiS as your pick." }
  end
  if g and g.tier and RG.SetGearGoal then
    local key = "tier:" .. ((RG.TierKeyOfItem and RG.TierKeyOfItem(id)) or g.tier)
    local on = RG.GearGoalKey and RG.GearGoalKey() == key
    list[#list + 1] = { on and ("Going for " .. g.tier) or ("Go for " .. g.tier), function() RG.SetGearGoal(key); if RG.SetTrackerView then RG.SetTrackerView("gear") end end,
      "The tracker's Gear Guide works toward its tier set, piece by piece.", off = on }
  end
  if g then
    local ok, where = pcall(RG.TierWhere, id, g)
    local p = ok and where and where.places[1]
    if p and p.wp then
      local wp, place = p.wp, p.place
      list[#list + 1] = { "Guide me there", function() if RG.Follow then RG.Follow({ wp[1], wp[2], wp[3], wp[4] or place }) end end, "The arrow to " .. tostring(place) .. "." }
    end
    list[#list + 1] = { "Item details", function() if RG.ShowItemSource then RG.ShowItemSource(g) end end, "Where it drops, and the rest of what Waypath+ knows." }
  end
  return #list > 0 and list or nil
end
