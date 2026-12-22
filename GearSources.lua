-- Waypath+ gear sources: every place an upgrade can come from, in one list the Gear tab, the gear guide and the
-- panel beside the Character window all read, so they always agree.
--   * the gear lists (Classes/<Class>Gear.lua): quest rewards, dungeon drops and chests, vendors, reputation
--     quartermasters, rare mobs, crafted pieces and Bind on Equip world drops
--   * what you already have: gear in your bags and your bank
--   * the Auction House: every piece of gear the last full scan saw, random enchants ("of the Bear") included,
--     with its price
--   * crafts: what your own recipes make, and what your other characters' recipes make (if it can be traded)
local _, RG = ...
local GOLD, GREEN, GREY, WHITE = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY, "|cffffffff"
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant or function() end
local DAY = 86400
local AH_FRESH = 3 * DAY   -- listings older than this are forgotten (they've sold or expired by now)

-- where an item goes, in the gear lists' slot names (GearPlus.lua's table)
local LOC_GUIDE = RG.LOC_GUIDE
function RG.GuideSlotOfLink(link)
  local _, _, _, loc = GetItemInfoInstant(link)
  local gs = loc and LOC_GUIDE[loc]
  -- two weapons: an off-hand-only weapon is on the one-handed list too
  if loc == "INVTYPE_WEAPONOFFHAND" and RG.WEAPON_MODEL == "DW" then gs = "Main Hand" end
  return gs, loc
end
RG.LOC_GUIDE = LOC_GUIDE

local function idOf(link) return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil end
local function secret(v) return RG.IsSecret and RG.IsSecret(v) end
-- gear worth looking at: armour or a weapon that goes in a slot the lists know, that you can wear
-- (kept for a link until you level or ten minutes pass: your last AH scan is thousands of listings, each asked every rebuild, and what a piece is and
-- whether you can wear it hardly ever changes)
local wmemo, wmemoAt, wmemoLvl = {}, -99, nil
local function wearable(link)
  if type(link) ~= "string" or secret(link) then return nil end
  local now, lvl = GetTime and GetTime() or 0, UnitLevel and UnitLevel("player")
  if lvl ~= wmemoLvl or now - wmemoAt > 600 or now < wmemoAt then wmemo, wmemoAt, wmemoLvl = {}, now, lvl end
  local m = wmemo[link]
  if m ~= nil then if m then return m[1], m[2] end return nil end
  local id, _, _, loc, _, classID = GetItemInfoInstant(link)
  if not id or (classID ~= 2 and classID ~= 4) or not LOC_GUIDE[loc] then wmemo[link] = false; return nil end
  if RG.IsFishingPole and RG.IsFishingPole(link) then wmemo[link] = false; return nil end
  if RG.CanUse and not RG.CanUse(link) then wmemo[link] = false; return nil end
  wmemo[link] = { id, loc }
  return id, loc
end
-- the level you can wear it at (nil while the game is still loading the item)
local function reqLevel(link, id)
  local name, _, _, _, minLevel = GetItemInfo(link)
  if not name then RG.RequestItem(id); return nil end
  return minLevel or 1
end

-- ---------------------------------------------------------------------------
-- Your bags and bank
-- ---------------------------------------------------------------------------
local function numSlots(bag) local C = C_Container; local f = (C and C.GetContainerNumSlots) or _G.GetContainerNumSlots; return f and f(bag) or 0 end
local function itemLink(bag, slot) local C = C_Container; local f = (C and C.GetContainerItemLink) or _G.GetContainerItemLink; return f and f(bag, slot) end
local BANK_BAGS = { -1, 5, 6, 7, 8, 9, 10, 11 }
local function readBags(bags)
  local out = {}
  for _, bag in ipairs(bags) do
    local okN, n = pcall(numSlots, bag)
    for slot = 1, (okN and type(n) == "number" and n or 0) do
      local ok, l = pcall(itemLink, bag, slot)
      if ok and l and wearable(l) then out[#out + 1] = l end
    end
  end
  return out
end
local bankOpen = false
local function readBank() if bankOpen and RG.db then RG.db.bankGear = readBags(BANK_BAGS) end end

-- ---------------------------------------------------------------------------
-- Recipes you and your other characters know (read from the profession windows: RG.db.recipeBook)
-- ---------------------------------------------------------------------------
-- does this character know the recipe that makes item id for prof? nil = we haven't seen that profession's window
function RG.KnowsCraft(prof, id)
  local book = RG.db and RG.db.recipeBook and RG.db.recipeBook[prof]
  if not book or not next(book) then return nil end
  for _, r in pairs(book) do if r.i == id then return true end end
  return false
end
local function charName(key) return (type(key) == "string" and key:match("^(.-)%-")) or key end
local function myKey() return (UnitName("player") or "?") .. "-" .. ((GetRealmName and GetRealmName()) or "") end
-- what the materials cost on the Auction House (nil when a price is missing)
local function matsCost(r)
  if not (r and RG.Price) then return nil end
  local total = 0
  for _, re in ipairs(r) do
    local p = RG.Price(re[1])
    if not p then
      -- vendor-sold materials (thread, dyes, flux) have no AH price: count them as free rather than give up
      if not (RG.MAT_VENDORS and RG.MAT_VENDORS[re[1]]) then return nil end
    else total = total + p * (re[2] or 1) end
  end
  return math.floor(total + 0.5)
end

-- ---------------------------------------------------------------------------
-- The Auction House: gear seen in the last full scan (Auction.lua hands every gear auction to RG.NoteAHGear)
-- ---------------------------------------------------------------------------
-- RG.db.ahGear[key] = { l = item string, p = cheapest buyout, n = how many listed, t = when }   (shared by the account)
-- (s = 1: a listing another player's scan saw, GearShare.lua; a full scan of your own replaces them all)
function RG.NoteAHGear(list, complete)
  if not RG.db or type(list) ~= "table" then return end
  local now = time()
  local store = RG.db.ahGear or {}
  -- a full scan replaces what we knew: anything it didn't see has sold or expired
  if complete then store = {} end
  for key, e in pairs(list) do store[key] = { l = e.l, p = e.p, n = e.n, t = now } end
  for key, e in pairs(store) do if now - (e.t or 0) > AH_FRESH then store[key] = nil end end
  RG.db.ahGear = store
  if RG.GearSourcesChanged then RG.GearSourcesChanged() end
end
-- the item string with the parts the game needs to rebuild the random enchant, nothing else
function RG.GearItemString(link)
  if type(link) ~= "string" then return nil end
  local s = link:match("(item:[%-%d:]+)")
  if not s then return nil end
  -- keep id, enchant, the 4 gem fields and the suffix; drop the unique id and anything after
  local parts = {}
  for p in (s .. ":"):gmatch("([^:]*):") do parts[#parts + 1] = p end
  local keep = {}
  for i = 1, math.min(8, #parts) do keep[i] = parts[i] end
  return table.concat(keep, ":")
end

-- ---------------------------------------------------------------------------
-- The candidate list
-- ---------------------------------------------------------------------------
-- Every entry looks like a gear list entry: { id, slot, lvl, how, src, zone, ... }; the live ones also carry
-- live = "bags" | "bank" | "ah" | "craft" | "altcraft", link (their own, random enchant included), price.
local cache, cacheT, loading, cacheLvl = nil, 0, 0, nil
function RG.GearSourcesChanged() cache = nil; if RG.GearStatusStale then RG.GearStatusStale() end end
-- Your bags changed: the lists are made again only when an item came or went (RG.BagGen, Core.lua), not for a stack
-- that grew or an arrow shot. Every loot used to rebuild them, on the next tracker refresh, a few times a second while
-- you kill and loot. The gear lists, the slot status (GearPlus.lua) and the tracker's errands (GearTrack.lua) ask this
-- before they answer from what they kept.
local bagMaybe, bagGen = true, nil
function RG.GearBagCheck()
  if not bagMaybe then return end
  bagMaybe = false
  local g = RG.BagGen and RG.BagGen() or nil
  if g == nil or g ~= bagGen then
    bagGen = g
    RG.GearSourcesChanged()
    if RG.GearErrandsReset then RG.GearErrandsReset() end
  end
end

local function liveEntry(link, how, src, zone, live, extra)
  local id = idOf(link)
  local gs = RG.GuideSlotOfLink(link)
  if not (id and gs) then return nil end
  local lvl = reqLevel(link, id)
  if not lvl then loading = loading + 1; return nil end
  local e = { id = id, link = link, slot = gs, lvl = math.max(1, lvl), how = how, src = src, zone = zone or "", live = live }
  if extra then for k, v in pairs(extra) do e[k] = v end end
  return e
end

local ahMemo
local function build()
  local out, seen = {}, {}
  loading = 0
  local lvl = UnitLevel("player") or 1
  -- 1. the gear lists (their own picks and the best of each kind of source)
  for _, list in ipairs({ RG.GUIDE or {}, RG.GUIDE_ALT or {} }) do
    for _, g in ipairs(list) do
      if g.id and not g.tip and not seen[g.id] and RG.GearShown(g) then out[#out + 1] = g; seen[g.id] = true end
    end
  end
  -- 2. what you carry and what's in your bank (only the copy the game would put on: one entry per item string)
  local mine = {}
  for _, l in ipairs(readBags({ 0, 1, 2, 3, 4 })) do
    local key = RG.GearItemString(l) or l
    if not mine[key] then
      mine[key] = true
      local e = liveEntry(l, "Bags", "In your bags", "", "bags")
      if e then out[#out + 1] = e end
    end
  end
  for _, l in ipairs(RG.db and RG.db.bankGear or {}) do
    local key = RG.GearItemString(l) or l
    if not mine[key] and RG.ItemCount(idOf(l) or 0, true) > RG.ItemCount(idOf(l) or 0, false) then
      mine[key] = true
      local e = liveEntry(l, "Bags", "In your bank", "", "bank")
      if e then out[#out + 1] = e end
    end
  end
  -- 3. crafts: your recipes, and your other characters' (if what they make can be traded)
  local me = myKey()
  local root = RG.root
  for key, prof in pairs((root and root.profiles) or {}) do
    if type(prof) == "table" and type(prof.recipeBook) == "table" and (key == me or (root.chars and root.chars[key])) then
      local own = key == me
      for pname, book in pairs(prof.recipeBook) do
        for _, r in pairs(book) do
          local id = r.i
          if id and not (own and seen[id] and RG.KnowsCraft(pname, id)) then
            local _, l, _, _, _, _, _, _, _, _, _, _, _, bind = GetItemInfo(id)
            if l and wearable(l) and (own or bind ~= 1) then
              local cost = matsCost(r.r)
              local e = liveEntry(l, "Craft", own and ("You can make it  ·  " .. pname) or ("Your " .. charName(key) .. " can make it  ·  " .. pname),
                cost and ("materials about " .. (RG.Money and RG.Money(cost) or (math.floor(cost / 10000) .. "g"))) or "", own and "craft" or "altcraft",
                { prof = own and nil or pname, price = cost, crafter = not own and charName(key) or nil })
              if e then
                -- the list's own entry for it says the same thing: keep the one with the recipe's details
                if seen[id] and own then e = nil end
                if e then out[#out + 1] = e; seen[id] = true end
              end
            elseif not l then RG.RequestItem(id) end
          end
        end
      end
    end
  end
  -- 4. the Auction House: listings from the last full scan. A full scan holds thousands of pieces, and comparing each
  -- one with your gear costs a tooltip read, so only the likely ones are kept: wearable, for your level (not more than
  -- 5 levels ahead, not far below it), and per slot the 12 with the highest item level (the cheaper one on a tie).
  -- (the walk over every listing, with an item read for each, was a frame of 40 to 100 ms and several MB of garbage, made again
  -- each time anything about your gear changed or an item's data arrived: the likely ones are kept for a while and worked out
  -- again only when the scan, your level or the time says so; with pieces still loading, once a minute at most)
  local now = time()
  local store = RG.db and RG.db.ahGear or {}
  local cnt, newest = 0, 0
  for _, a in pairs(store) do cnt = cnt + 1; if type(a) == "table" and (a.t or 0) > newest then newest = a.t end end
  local m = ahMemo
  if not (m and m.store == store and m.lvl == lvl and m.cnt == cnt and m.newest == newest and now >= m.at and now - m.at < (m.pending and 60 or 900)) then
    local perSlot, asked = {}, 0
    for key, a in pairs(store) do
      if type(a) == "table" and a.l and now - (a.t or 0) <= AH_FRESH then
        local id = idOf(a.l)
        local plain = id and not (RG.ItemSuffix and RG.ItemSuffix(a.l))
        -- (a plain piece already on the lists: the list entry shows the price; random-enchant ones are their own item)
        if id and not (plain and seen[id]) and wearable(a.l) then
          local name, _, _, ilvl, minLevel = GetItemInfo(a.l)
          if not name then
            -- not loaded yet: ask for a few at a time, not thousands at once
            -- (not counted as "loading": the list doesn't redraw for them, the next rebuild picks them up)
            if asked < 60 then asked = asked + 1; RG.RequestItem(id) end
          else
            minLevel, ilvl = minLevel or 1, ilvl or 0
            if minLevel <= lvl + 5 and (minLevel >= lvl - 10 or ilvl >= lvl) then
              local gs = RG.GuideSlotOfLink(a.l)
              if gs then
                local t = perSlot[gs] or {}
                perSlot[gs] = t
                t[#t + 1] = { a = a, ilvl = ilvl }
              end
            end
          end
        end
      end
    end
    local picks = {}
    for _, t in pairs(perSlot) do
      table.sort(t, function(x, y) if x.ilvl ~= y.ilvl then return x.ilvl > y.ilvl end return (x.a.p or 0) < (y.a.p or 0) end)
      for k = 1, math.min(12, #t) do picks[#picks + 1] = t[k].a end
    end
    m = { store = store, lvl = lvl, cnt = cnt, newest = newest, at = now, pending = asked > 0, picks = picks }
    ahMemo = m
  end
  for _, a in ipairs(m.picks) do
    local e = liveEntry(a.l, "AH", "Auction House", (a.n and a.n > 1) and (a.n .. " listed") or "1 listed", "ah", { price = a.p, seenAt = a.t, shared = a.s and true or nil })
    if e then out[#out + 1] = e end
  end
  return out
end

-- (rebuilt at most every few seconds, and whenever your bags, recipes or the Auction House scan change)
function RG.GearCandidates()
  RG.GearBagCheck()
  local now = GetTime and GetTime() or 0
  -- (made again when something it reads changes: bags, bank, an AH scan, an item's data arriving all call GearSourcesChanged, a level-up is checked here.
  -- The timer is only the safety net, and a rebuild reads every listing of your last AH scan: a 15 second one was a frame of 40 to 80 ms every 15 seconds, stood still)
  local lvl = UnitLevel and UnitLevel("player")
  if cache and cacheLvl == lvl and now - cacheT < (loading > 0 and 15 or 600) then return cache, loading end
  local ok, res = pcall(build)
  if not ok then
    if RG.RecordError then RG.RecordError("GearCandidates: " .. tostring(res)) end
    res = {}
    for _, list in ipairs({ RG.GUIDE or {}, RG.GUIDE_ALT or {} }) do for _, g in ipairs(list) do if g.id and not g.tip then res[#res + 1] = g end end end
  end
  cache, cacheT, cacheLvl = res, now, lvl
  return cache, loading
end

RG.GearCandidates = RG.PerfWrap("gearCandidates", RG.GearCandidates)

-- is this entry something you have, or can go and get, now? (level, profession skill, a quest you can take)
function RG.GearNow(g, lvl)
  lvl = lvl or UnitLevel("player") or 1
  if (g.lvl or 0) > lvl then return false end
  if g.live then return true end
  return RG.GearGettable(g)
end

-- A short "where from" line for any entry (the panel and the lists use it)
-- ---------------------------------------------------------------------------
-- Best in slot: wowsims/forever's gear sets for a spec. tools/gear/gen.py marks every piece of them on the gear lists
-- with the specs whose set wears it (g.bis = "arms fury"). The simulator has sets for Warriors, Rogues, Mages, Priests,
-- Warlocks and Holy Paladins; none for Hunters, Shamans, Druids or the other Paladin specs. Raid BiS (RG.RAID_BIS,
-- GearGoals.lua) is another thing: wowsims/forever's raid sets for Mages, Warlocks and Warriors, gen.py's own pick by the
-- stat weights for every other spec.
-- ---------------------------------------------------------------------------
local function mainKey() local m = RG.MainSpec and RG.MainSpec(); return m and m.key end
-- is this list entry in the set of a spec (default: your main spec)?
function RG.IsBis(g, key)
  key = key or mainKey()
  return key ~= nil and g ~= nil and g.bis ~= nil and (" " .. g.bis .. " "):find(" " .. key .. " ", 1, true) ~= nil
end
local bisCache = {}
local function bisOf(key)
  key = key or mainKey()
  local cls = RG.PLAYER_CLASS
  if not (key and cls) then return nil end
  local ck = cls .. ":" .. key
  if bisCache[ck] == nil then
    local out, by = {}, {}
    local function add(list)
      for _, g in ipairs(list or {}) do
        if g.id and not by[g.id] and RG.IsBis(g, key) then by[g.id] = g; out[#out + 1] = g end
      end
    end
    add((RG.CLASS_GEAR or {})[cls])
    local specs = (RG.SPEC_GEAR or {})[cls] or {}
    add(specs[key])
    for k, l in pairs(specs) do if k ~= key then add(l) end end
    add((RG.RAID_GEAR or {})[cls])
    bisCache[ck] = #out > 0 and { list = out, by = by } or false
  end
  return bisCache[ck] or nil
end
-- every piece of a spec's best-in-slot sets (default: your main spec's), one entry per item; nil when it has none
function RG.BisList(key) local b = bisOf(key); return b and b.list end
-- the list entry of a best-in-slot item, or nil
function RG.BisEntry(id, key) local b = bisOf(key); return b and id and b.by[id] end

-- (best in slot is a gold "BiS" box where the item is shown now, not "(best in slot)" on its source line: the user's
-- ask, 2026-12-04)
function RG.GearSourceText(g)
  local t = g.src or ""
  if g.zone and g.zone ~= "" then t = t .. ", " .. g.zone end
  if g.tier then t = t .. "  (" .. g.tier .. " set)" end
  return t
end
-- its price, if it's bought: the Auction House listing, the list entry's Auction House price, or the materials
function RG.GearPriceText(g)
  local money = RG.Money or function(c) return math.floor(c / 10000) .. "g" end
  -- Pix Xizzix's pieces cost Tarnished Undermine Real, not gold
  if g.real and g.real > 0 and not g.live then return GREY .. g.real .. " Tarnished Undermine Real|r" end
  if g.live == "ah" and g.price then
    local age = g.seenAt and (time() - g.seenAt) or 0
    return money(g.price) .. (age > 6 * 3600 and (GREY .. "  (" .. math.floor(age / 3600) .. "h ago)|r") or "")
  end
  if (g.live == "craft" or g.live == "altcraft") and g.price then return GREY .. "materials |r" .. money(g.price) end
  if g.ah and not g.live and RG.Price then
    local p = RG.Price(g.id)
    if p then return money(p) end
  end
  return nil
end

-- ---------------------------------------------------------------------------
-- Every way to get an item, each its own: { { head = "Dungeon: Upper Blackrock Spire", lines = { "Boss: ...",
-- "Drop rate: 11%" }, g = the list entry } }. The kind of source first, then what it takes (the user's ask,
-- 2026-12-04: "Items should have all ways to acquire it. Separated. Such as including Auction House: and the price").
-- g: its list entry, if the caller has one; the other list entries for the item are added.
-- ---------------------------------------------------------------------------
local function strip(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
-- a list of the lines given, the nils left out
local function L(...)
  local t = {}
  for i = 1, select("#", ...) do local v = select(i, ...); if v ~= nil then t[#t + 1] = v end end
  return t
end
function RG.ItemWays(id, g)
  local out, seen = {}, {}
  local function add(head, lines, e)
    local key = head .. "|" .. table.concat(lines, "|")
    if seen[key] then return end
    seen[key] = true
    out[#out + 1] = { head = head, lines = lines, g = e }
  end
  local entries, have = {}, {}
  local function take(e) if e and not have[e] and not e.live then have[e] = true; entries[#entries + 1] = e end end
  take(g)
  take(RG.BisEntry and RG.BisEntry(id))
  take(RG.GuideByID and RG.GuideByID[id])
  for _, e in ipairs(RG.GearCandidates and RG.GearCandidates() or {}) do if e.id == id then take(e) end end
  local ah = false
  for _, e in ipairs(entries) do
    local how = e.how
    if e.boe or e.ah or how == "BoE" or how == "AH" then ah = true end
    if how == "Dungeon" or how == "Chest" or how == "Drop" or how == "Raid" or how == "BoE" then
      local ok, where = pcall(RG.TierWhere, id, e)
      for _, p in ipairs(ok and where and where.places or {}) do
        local ch = RG.TierChance and RG.TierChance(p.chance)
        if p.kind == "dungeon" then
          add("Dungeon: " .. tostring(p.dungeon or p.place), L("Boss: " .. tostring(p.who), ch and ("Drop rate: " .. ch) or nil), e)
        elseif p.kind == "raid" or p.kind == "token" or p.kind == "trash" then
          add("Raid: " .. tostring(p.place), L(p.kind == "trash" and "Any of its creatures" or ("Boss: " .. tostring(p.who)),
            p.kind == "token" and where.token and ("Drops " .. where.token .. ": hand it in for the piece") or nil, ch and ("Drop rate: " .. ch) or nil), e)
        elseif p.kind == "world" then
          add("World drop: " .. tostring(p.place), L("Any of its creatures", ch and ("Drop rate: " .. ch) or nil), e)
        end
      end
    elseif how == "Crafted" then
      local lines = {}
      for part in (strip(e.zone) .. " \194\183 "):gmatch("(.-)%s*\194\183%s*") do
        if part ~= "" and not part:find("^Bind") then lines[#lines + 1] = part end
      end
      add("Crafted: " .. strip(e.src), lines, e)
    elseif how == "Quest" then
      add("Quest: " .. strip(e.src):gsub("%s*%(.-%)$", ""), L(strip(e.zone) ~= "" and strip(e.zone) or nil), e)
    elseif how == "Vendor" then
      add("Vendor: " .. strip(e.src), L(strip(e.zone) ~= "" and strip(e.zone) or nil, (e.real and e.real > 0) and (e.real .. " Tarnished Undermine Real") or nil), e)
    elseif how ~= "AH" then
      add(tostring(how or "Other") .. ": " .. strip(e.src), L(strip(e.zone) ~= "" and strip(e.zone) or nil), e)
    end
  end
  -- the Auction House, with its price, for anything that can be sold there (binds when equipped)
  if not ah and GetItemInfo then
    local bind = select(14, GetItemInfo(id))
    ah = bind == 2
  end
  if ah then
    local price = RG.Price and RG.Price(id)
    local money = RG.Money or function(c) return math.floor(c / 10000) .. "g" end
    -- (a price is enough: an Auction House price means anyone can sell it, no line to say it binds when equipped, the
    -- user's call 2026-12-04)
    add("Auction House: " .. (price and money(price) or "no price seen yet"), price and {} or { "Open the Auction House and Waypath+ scans its price" }, nil)
  end
  return out
end

-- ---------------------------------------------------------------------------
-- Events: bags, bank, profession windows, level and equipment
-- ---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, e in ipairs({ "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED", "TRADE_SKILL_SHOW",
  "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_CLOSE", "CRAFT_SHOW", "PLAYER_LEVEL_UP", "PLAYER_EQUIPMENT_CHANGED", "GET_ITEM_INFO_RECEIVED" }) do pcall(ev.RegisterEvent, ev, e) end
local infoTimer
local infoSeen = {}
ev:SetScript("OnEvent", function(_, event, id, ok)
  if not RG.db then return end
  if event == "BANKFRAME_OPENED" then bankOpen = true; pcall(readBank)
  elseif event == "BANKFRAME_CLOSED" then pcall(readBank); bankOpen = false
  elseif event == "PLAYERBANKSLOTS_CHANGED" or (event == "BAG_UPDATE_DELAYED" and bankOpen) then pcall(readBank)
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    -- items still loading: rebuild once things settle, not on every item; and an item only once in a while (the game
    -- drops item data and loads it again, which kept the lists rebuilding: the user's recording of 2026-12-04)
    if loading == 0 or infoTimer or ok == false then return end
    local now = GetTime and GetTime() or 0
    if id then
      if infoSeen[id] and now - infoSeen[id] < 120 then return end
      infoSeen[id] = now
    end
    infoTimer = true
    C_Timer.After(1.5, function() infoTimer = nil; RG.GearSourcesChanged(); if RG.RefreshUI then RG.RefreshUI() end end)
    return
  end
  if event == "PLAYER_EQUIPMENT_CHANGED" then if RG.GearStatusInvalidate then RG.GearStatusInvalidate() end return end
  if event == "BAG_UPDATE_DELAYED" then bagMaybe = true return end   -- (looked at when the lists are next asked for)
  RG.GearSourcesChanged()
end)
