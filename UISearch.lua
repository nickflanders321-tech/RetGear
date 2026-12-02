local _, RG = ...
-- One search for everything, in the main window's top bar: pages, settings, dungeons, zones, flight paths, quests,
-- gear and the cards you own. Each result says what it is and where it lives; a click (or Enter, for the first) goes there.

local MAX = 8
local KIND = {   -- the letter in front of a result, and its colour
  page = { "P", { 0.95, 0.84, 0.55 } }, setting = { "S", { 0.71, 0.68, 0.6 } }, dungeon = { "D", { 0.6, 0.8, 1 } },
  zone = { "Z", { 0.56, 0.88, 0.6 } }, flight = { "F", { 0.56, 0.88, 0.6 } }, quest = { "Q", { 1, 0.82, 0.2 } },
  card = { "C", { 0.85, 0.7, 1 } }, item = { "I", { 0.55, 0.78, 1 } }, boss = { "B", { 1, 0.7, 0.45 } }, key = { "K", { 0.95, 0.84, 0.55 } },
}
local ORDER = { "page", "dungeon", "key", "boss", "zone", "quest", "item", "card", "flight", "setting" }
-- what players call a dungeon: typed whole (or three letters of it) it finds the dungeon
local SHORT = {
  ["Ragefire Chasm"] = "rfc", ["Wailing Caverns"] = "wc", ["The Deadmines"] = "vc", ["Shadowfang Keep"] = "sfk",
  ["Blackfathom Deeps"] = "bfd", ["The Stockade"] = "stocks stockades", ["Gnomeregan"] = "gnomer",
  ["Razorfen Kraul"] = "rfk", ["Razorfen Downs"] = "rfd",
  ["Scarlet Monastery Graveyard"] = "sm smgy gy", ["Scarlet Monastery Library"] = "sm smlib lib",
  ["Scarlet Monastery Armory"] = "sm smarm arm", ["Scarlet Monastery Cathedral"] = "sm smcath cath",
  ["Uldaman"] = "ulda", ["Zul'Farrak"] = "zf zulfarrak", ["Maraudon"] = "mara", ["The Temple of Atal'Hakkar"] = "st sunken temple",
  ["Blackrock Depths"] = "brd", ["Lower Blackrock Spire"] = "lbrs", ["Upper Blackrock Spire"] = "ubrs",
  ["Dire Maul East"] = "dm dme", ["Dire Maul North"] = "dm dmn", ["Dire Maul West"] = "dm dmw",
  ["Scholomance"] = "scholo", ["Stratholme Living"] = "strat live", ["Stratholme Undead"] = "strat ud",
}
-- 0 for one of the short names typed whole, 1 for the start of one (three letters or more)
local function shortRank(short, q)
  if not short then return nil end
  for word in short:gmatch("%S+") do
    if word == q then return 0 end
  end
  for word in short:gmatch("%S+") do
    if #q >= 3 and word:find(q, 1, true) == 1 then return 1 end
  end
end

local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
-- 0 when the name starts with what you typed, 1 when a word in it does, 2 anywhere else, nil when it isn't there
local function rank(name, q)
  local at = name:lower():find(q, 1, true)
  if not at then return nil end
  if at == 1 then return 0 end
  return name:sub(at - 1, at - 1):find("[%s%-%(]") and 1 or 2
end

local function mapName(m)
  if not (m and C_Map and C_Map.GetMapInfo) then return nil end
  local ok, info = pcall(C_Map.GetMapInfo, m)
  return ok and info and info.name or nil
end

local function settingCategory(key)
  if RG.SettingHome then return RG.SettingHome(key) end
  for _, c in ipairs(RG.SETTING_CATS or {}) do
    for _, e in ipairs(c[3] or {}) do
      if e == key or e == "@" .. key then return c[1], c[2] end
    end
  end
end

local SOURCES = {}
function SOURCES.page(add)
  for tab, p in pairs(RG.UIPages and RG.UIPages() or {}) do
    add(p.label, p.section .. " page", function() RG.ShowTab(tab) end, p.title)
  end
end
function SOURCES.setting(add)
  for _, o in ipairs(RG.OPTIONS or {}) do
    local cat, catName = settingCategory(o.key)
    if cat and o.label then
      local label = plain(o.label)
      add(label, "Setting  ·  " .. catName, function()
        -- (the fishing switches are on the Fishing & cooking page)
        if cat == "fish" then RG.UIState.fishToolsWant = true; RG.ShowTab("fish") return end
        RG.db.settingsCat = cat
        RG.ShowTab("settings")
      end)
    end
  end
end
function SOURCES.dungeon(add)
  if not RG.PrepDungeons then return end
  for _, d in ipairs(RG.PrepDungeons(true)) do
    local name = d.name
    add(name, "Dungeon  ·  levels " .. tostring(d.from) .. "-" .. tostring(d.to), function() RG.ShowDungeon(name) end, nil, nil, nil, SHORT[name])
  end
end
function SOURCES.key(add)
  if not (RG.KEYS and RG.KeyState) then return end
  local function open(id) return function() RG.ShowKey(id) end end
  for _, k in ipairs(RG.KEYS) do
    add(k.name, "Dungeon key  ·  opens " .. k.opens, open(k.id), table.concat(k.dungeons, " "), nil, { item = k.item })
  end
  add("Drakefire Amulet", "Attunement  ·  opens Onyxia's Lair", open("onyxia"), "Onyxia attunement", nil, { item = 16309 })
end
function SOURCES.zone(add)
  local seen = {}
  for _, r in ipairs(RG.ROUTE or {}) do
    if r.kind ~= "dungeon" and r.zone and not seen[r.zone] then
      seen[r.zone] = true
      local zone = r.zone
      add(zone, "Route  ·  levels " .. tostring(r.from) .. "-" .. tostring(r.to), function()
        RG.ShowTab("route")
        if RG.UISetPageSearch then RG.UISetPageSearch(zone) end
      end)
    end
  end
end
function SOURCES.flight(add)
  if not RG.FlightList then return end
  for _, e in ipairs(RG.FlightList() or {}) do
    local node = e.node
    add(node, "Flight path  ·  " .. tostring(e.zone) .. (e.known == true and "  ·  learned" or ""), function()
      RG.ShowTab("flights")
      if RG.UISetPageSearch then RG.UISetPageSearch(node) end
    end)
  end
end
function SOURCES.quest(add)
  local seen = {}
  for id, d in pairs(RG.QDATA or {}) do
    -- (a giver, or the item or object that starts it)
    local s = d.s or (RG.PrepPickupWp and RG.PrepPickupWp(d))
    -- (only quests your race and class can take: never the other faction's)
    if d.n and s and s[1] and s[2] and s[3] and (not RG.QuestForMe or RG.QuestForMe(d)) and not seen[d.n .. "|" .. tostring(s[4])] then
      seen[d.n .. "|" .. tostring(s[4])] = true
      local wp = { s[1], s[2], s[3], (s[4] and s[4] ~= "" and s[4]) or d.n }
      local zone = mapName(s[1])
      add(d.n, "Quest  ·  from " .. tostring(wp[4]) .. (zone and (", " .. zone) or ""), function()
        RG.PinWaypoint(wp)
      end, nil, id)
    end
  end
end
-- the dungeons you can open, by name, in level order
local function dungeons()
  local out = {}
  for _, d in ipairs(RG.PrepDungeons and RG.PrepDungeons(true) or {}) do out[#out + 1] = d.name end
  return out
end
function SOURCES.boss(add)
  if not (RG.DungeonBosses and RG.ShowDungeon) then return end
  for _, dn in ipairs(dungeons()) do
    for i, b in ipairs(RG.DungeonBosses(dn)) do
      add(b.n, "Boss  ·  " .. dn .. (b.l and ("  ·  level " .. b.l) or "") .. "  ·  " .. #b.loot .. (#b.loot == 1 and " drop" or " drops"),
        function() RG.ShowDungeon(dn, "bosses", { boss = i }) end, nil, i, { boss = b })
    end
  end
end
local QCOLOR = { [2] = { 0.31, 0.88, 0.35 }, [3] = { 0.35, 0.67, 1 }, [4] = { 0.75, 0.48, 1 }, [5] = { 1, 0.6, 0.2 } }
function SOURCES.item(add)
  local seen = {}
  -- what drops in a dungeon: where, and its chance; a click opens that boss
  if RG.DungeonBosses and RG.ShowDungeon then
    for _, dn in ipairs(dungeons()) do
      for i, b in ipairs(RG.DungeonBosses(dn)) do
        for _, it in ipairs(b.loot) do
          local id = it[1]
          if not seen[id] then
            seen[id] = true
            add(it[2], dn .. " > " .. b.n .. (it[4] and ("  ·  " .. (it[4] < 1 and "under 1" or it[4]) .. "% drop") or ""),
              function() RG.ShowDungeon(dn, "bosses", { boss = i }) end, nil, id, { item = id, color = QCOLOR[it[3]] })
          end
        end
      end
    end
  end
  -- everything else in your class's gear lists
  for _, g in ipairs(RG.GUIDE or {}) do
    local name = g.id and not g.tip and (g.name or (GetItemInfo and GetItemInfo(g.id)))
    if name and not seen[g.id] then
      seen[g.id] = true
      local entry = g
      local from = (g.how and (g.how .. ": ") or "") .. tostring(g.src or "")
      add(name, "Gear  ·  level " .. tostring(g.lvl or "?") .. (from ~= "" and ("  ·  " .. from) or ""), function()
        if RG.ShowItemSource then RG.ShowItemSource(entry) end
      end, nil, g.id, { item = g.id })
    end
  end
end
function SOURCES.card(add)
  local u = RG.ArcadeUI
  local a = u and u.store and u.store()
  if not a then return end
  for _, c in ipairs(u.CARDS) do
    if c.name and u.bestFinish(a, c.id) then   -- (only cards you own: the search never shows one you haven't found)
      local card = c
      add(c.name, "Card  ·  in your collection", function()
        if RG.ShowArcade then RG.ShowArcade() end
        if RG.ArcadeOpenDetail then RG.ArcadeOpenDetail(card) end
      end)
    end
  end
end

--- Everything matching a query, best first: { { kind, name, where, go }, ... }, at most `limit`.
function RG.SearchAll(query, limit)
  limit = limit or MAX
  local q = plain(query):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if #q < 2 then return {} end
  local found = {}
  for order, kind in ipairs(ORDER) do
    local list = {}
    local ok, err = pcall(SOURCES[kind], function(name, where, go, extra, id, look, short)
      local r = shortRank(short, q) or rank(name, q)
      if not r and extra then r = rank(extra, q) and 2 or nil end
      if r then list[#list + 1] = { kind = kind, name = name, where = where, go = go, rank = r, order = order, id = id or 0, look = look } end
    end)
    if not ok and RG.RecordError then pcall(RG.RecordError, tostring(err)) end
    table.sort(list, function(x, y)
      if x.rank ~= y.rank then return x.rank < y.rank end
      if x.name ~= y.name then return x.name < y.name end
      return x.id < y.id
    end)
    -- (a few of each kind, so a common word doesn't fill the list with one kind)
    for i = 1, math.min(4, #list) do found[#found + 1] = list[i] end
  end
  table.sort(found, function(x, y)
    if x.rank ~= y.rank then return x.rank < y.rank end
    if x.order ~= y.order then return x.order < y.order end
    return x.name < y.name
  end)
  while #found > limit do found[#found] = nil end
  return found
end

local function face(fs, size) if RG.UIFont then RG.UIFont(fs, size) else RG.Font(fs, "medium", size) end end

-- ---------------------------------------------------------------------------
-- The box's list of results
-- ---------------------------------------------------------------------------
local WHITE = "Interface\\Buttons\\WHITE8X8"
--- Give an edit box the list under it. `parent` is the window the list belongs to.
function RG.AttachSearch(parent, box)
  local list = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  list:SetFrameStrata("DIALOG")
  list:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 2 })
  list:SetBackdropColor(0.07, 0.06, 0.045, 0.99); list:SetBackdropBorderColor(0.66, 0.52, 0.25, 1)
  list:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -2)
  list:EnableMouse(true); list:Hide()
  list.rows, list.results = {}, {}
  local function row(i)
    local b = list.rows[i]
    if b then return b end
    b = CreateFrame("Button", nil, list)
    b:SetHeight(38)
    b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 39); b:SetPoint("RIGHT", -4, 0)
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.86, 0.45, 0.14)
    b.k = b:CreateFontString(nil, "OVERLAY"); face(b.k, 14); b.k:SetPoint("LEFT", 12, 0); b.k:SetWidth(16)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(30, 30); b.icon:SetPoint("LEFT", 5, 0); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93); b.icon:Hide()
    b.t = b:CreateFontString(nil, "OVERLAY"); face(b.t, 13.5); b.t:SetPoint("TOPLEFT", 42, -5); b.t:SetPoint("RIGHT", -6, 0); b.t:SetJustifyH("LEFT"); b.t:SetWordWrap(false)
    b.w = b:CreateFontString(nil, "OVERLAY"); face(b.w, 11.5); b.w:SetPoint("TOPLEFT", b.t, "BOTTOMLEFT", 0, -3); b.w:SetPoint("RIGHT", -6, 0); b.w:SetJustifyH("LEFT"); b.w:SetWordWrap(false)
    b.w:SetTextColor(0.66, 0.61, 0.5, 1)
    b:SetScript("OnClick", function(self) list.choose(self.result) end)
    list.rows[i] = b
    return b
  end
  function list.choose(r)
    if not r then return end
    list:Hide(); box:SetText(""); box:ClearFocus()
    r.go()
  end
  local function fill()
    local text = box:GetText() or ""
    list.results = RG.SearchAll(text, MAX)
    local typed = plain(text):gsub("%s+", "")
    if #typed < 2 then list:Hide() return end
    local n = #list.results
    for i = 1, n do
      local r, b = list.results[i], row(i)
      local k = KIND[r.kind]
      b.result = r
      b.k:SetText(k[1]); b.k:SetTextColor(k[2][1], k[2][2], k[2][3], 1)
      -- an item shows its icon, a boss its face; everything else its letter
      local look = r.look or {}
      local DP = RG.DungeonPage
      b.icon:Hide(); if b.face then b.face:Hide() end
      if look.item then
        local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
        local _, _, _, _, icon = instant(look.item)
        b.icon:SetTexture(icon or 134400); b.icon:Show(); b.k:SetText("")
      elseif look.boss and DP then
        b.face = b.face or DP.newPortrait(b); b.face:SetPoint("LEFT", 5, 0)
        DP.setPortrait(b.face, RG.DungeonBossDisplay(look.boss), 30); b.face:Show(); b.k:SetText("")
      end
      b.t:SetText(r.name)
      local c = look.color or { 0.93, 0.89, 0.83 }; b.t:SetTextColor(c[1], c[2], c[3], 1)
      b.w:SetText(r.where)
      b:Show()
    end
    if n == 0 then
      local b = row(1)
      b.result = nil
      b.k:SetText(""); b.t:SetText("Nothing found"); b.t:SetTextColor(0.66, 0.61, 0.5, 1); b.w:SetText("Try part of a quest, zone, dungeon or card name")
      b:Show(); n = 1
    end
    for i = n + 1, #list.rows do list.rows[i]:Hide() end
    list:SetSize(math.max(360, box:GetWidth() or 360), 8 + n * 39)
    list:Show()
  end
  box:SetScript("OnTextChanged", function(self)
    if self.hint then self.hint:SetShown((self:GetText() or "") == "") end
    fill()
  end)
  box:SetScript("OnEnterPressed", function(self) if list:IsShown() and list.results[1] then list.choose(list.results[1]) else self:ClearFocus() end end)
  box:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus(); list:Hide() end)
  parent:HookScript("OnHide", function() box:SetText(""); box:ClearFocus(); list:Hide() end)
  box.results = list
  return list
end
