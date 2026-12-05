-- Waypath+ Professions page (the main window's Professions): one profession at a time. Along the top: the profession
-- you're on as a button (its skill) that opens a menu of the others, "Learn" last for the ones you haven't learned,
-- and under it that profession's own tabs, each showing one thing. A crafting one you're levelling: Route to 300 (a
-- bar and a table; a click on a step shows why that recipe in the panel), Shopping list (everything to 300), Crafts;
-- its step is in the panel, laid out as the tracker lays it out (each part, what you have of it, and what to do about
-- it). A gathering one: Now (the step and where to gather), Route to 300, Crafts. At 300: Worth making, Upgrades,
-- Camp. Fishing and Cooking have tabs for the fishing guide's parts too. A click on a part or a step shows it in the
-- panel on its own.
-- UI.lua's RENDER.prof, SHOWCASE.prof and ACTIONS.prof call these. (The user's picks of 2026-12-05: the profession in
-- a menu with its tabs on the line under it, the step in the panel, no profession icon repeated down the page, the
-- Bank Alt tab gone.)
local _, RG = ...
local PP = {}
RG.ProfPage = PP

local GOLD, GREEN, GREY = RG.COLORS.GOLD, RG.COLORS.GREEN, RG.COLORS.GREY
local AMBER, WHITE = "|cffe0a84e", "|cffffffff"
local MUTE, TOTAL = "|cff9a8a6a", "|cfff5d173"
local floor, max, min = math.floor, math.max, math.min
local function K() return RG.UIKit end
local function S() return RG.UIState end
local function money(c) return RG.MoneyShort and RG.MoneyShort(c) or "" end
local function ahIsOpen() return (AuctionHouseFrame and AuctionHouseFrame:IsShown()) or (AuctionFrame and AuctionFrame:IsShown()) end
local function itemIcon(id) return id and ((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id))) or 134400 end

local ORDER = { "Mining", "Herbalism", "Skinning", "Blacksmithing", "Engineering", "Alchemy", "Leatherworking", "Tailoring", "Enchanting", "Cooking", "Fishing", "First Aid" }
PP.ORDER = ORDER
local KIND_WORD = { vendor = "vendor", herb = "herb", ore = "ore", stone = "stone", gem = "gem", cloth = "cloth", leather = "leather",
  meat = "meat", fish = "fish", elemental = "elemental", enchant = "enchanting", crafted = "you make it", drop = "drop" }
local SRC_WORD = { ah = "AH", vendor = "vendor", make = "make" }
local LEARN = "#learn"   -- the Learn tab: the professions you haven't learned

local function bagsOnly(id)
  local f = (C_Item and C_Item.GetItemCount) or GetItemCount
  return (f and f(id, false)) or 0
end
local function ignored(name) return RG.db and RG.db.profIgnore and RG.db.profIgnore[name] end
local function rankName(cap) return (cap <= 75 and "Apprentice") or (cap <= 150 and "Journeyman") or (cap <= 225 and "Expert") or "Artisan" end

-- which of your professions are being levelled, finished, or not learned
local function lists(known)
  local levelling, finished, notLearned = {}, {}, {}
  for _, name in ipairs(ORDER) do
    local P, k = RG.PROFESSIONS and RG.PROFESSIONS[name], known[name]
    if P then
      if k and (k.rank or 0) >= 300 then finished[#finished + 1] = name
      elseif k and not ignored(name) then levelling[#levelling + 1] = name
      -- (one you said you'd level in the setup and haven't learned yet: with the others you're levelling, to learn)
      elseif not k and RG.Plans and RG.Plans(name) then levelling[#levelling + 1] = name
      elseif not k then notLearned[#notLearned + 1] = name end
    end
  end
  return levelling, finished, notLearned
end
PP.lists = lists

-- The one that's shown: the one you picked, else the first you're levelling, else a finished one
local function current(known)
  local levelling, finished, notLearned = lists(known)
  local sel = S().profSel
  if sel == LEARN and #notLearned > 0 then return LEARN, levelling, finished, notLearned end
  if sel and RG.PROFESSIONS[sel] then return sel, levelling, finished, notLearned end
  return levelling[1] or finished[1] or (#notLearned > 0 and LEARN) or nil, levelling, finished, notLearned
end
PP.openOne = function() local sel = current(RG.Professions()); return sel ~= LEARN and sel or nil end
local function pick(name)
  local s = S()
  s.profSel, s.profOpenNone, s.profPart, s.profStep = name, nil, nil, nil
  RG.RefreshUINow()
end

-- ---------------------------------------------------------------------------
-- Tables whose columns fit what's in them: every column but the first as wide as its widest cell (the column's name
-- too), the first gets the rest. When the first would be cut, the `give` column (Where) gives way first, down to a
-- least width, and is the one cut. (Fixed shares cut names and prices in a small window: "Bolt of Mag...", "24 7...")
-- ---------------------------------------------------------------------------
local meter
local function textW(s, head)
  if not meter then meter = UIParent:CreateFontString(nil, "OVERLAY") end
  local sz = K().sz
  if head and RG.UIFontLabel then RG.UIFontLabel(meter, sz(9.5)) else RG.UIFont(meter, sz(12)) end
  meter:SetWidth(0); meter:SetWordWrap(false)
  meter:SetText(head and tostring(s or ""):upper() or tostring(s or ""))
  return meter:GetStringWidth() or 0
end
-- right: { true/false per column }; head: the column names; body: { { cells = {...}, o = UITable's opt }, ... };
-- opt: { flex = the column that takes the room left (the first), give = the column that gives way when that is too
-- little, least = its least width, icon = the first column has icons, total = { label, value, tip }
-- (one line under it: the label across, the value in the last column) }. Draws it all; returns the rows used.
local function fitTable(n, right, head, body, opt)
  local k = K()
  local sz = k.sz
  local W = k.width() - 2 * k.padx
  local nc = #right
  local flex = opt.flex or 1
  local need = {}
  for i = 1, nc do
    local m = textW(head[i], true)
    for _, b in ipairs(body) do m = max(m, textW(b.cells[i])) end
    if i == nc and opt.total then m = max(m, textW(opt.total[2])) end
    need[i] = math.ceil(m) + 16
  end
  if opt.icon then need[1] = need[1] + sz(30) end
  local others = 0
  for i = 1, nc do if i ~= flex then others = others + need[i] end end
  local room = W - others
  local g = opt.give
  if g and g ~= flex and room < need[flex] then
    local take = min(need[flex] - room, max(0, need[g] - (opt.least or sz(70))))
    need[g] = need[g] - take
    room = room + take
  end
  local cols = {}
  for i = 1, nc do cols[i] = { w = (i == flex) and max(sz(40), room) or need[i], right = right[i] } end
  n = n + 1; RG.UITable(k.getRow(n), cols, head, { head = true })
  for _, b in ipairs(body) do n = n + 1; RG.UITable(k.getRow(n), cols, b.cells, b.o) end
  if opt.total then
    local last = cols[nc].w
    local sum = 0
    for i = 1, nc do sum = sum + cols[i].w end
    n = n + 1; RG.UITable(k.getRow(n), { { w = sum - last }, { w = last, right = true } }, { opt.total[1], opt.total[2] }, { tip = opt.total[3] })
  end
  return n
end

-- The step's make errand (ProfRoute.lua): its parts are the step's recipe and materials, as the tracker lists them
local function makeErrand(name)
  for _, e in ipairs(RG.ProfErrands and RG.ProfErrands(name) or {}) do if e.step and e.parts then return e end end
end
local function partKey(p) return tostring(p.id or p.name) end
local function partOf(name, key)
  local mk = makeErrand(name)
  for _, p in ipairs(mk and mk.parts or {}) do if partKey(p) == key then return p, mk end end
end

-- ---------------------------------------------------------------------------
-- The strip over the page: the profession you're on as a button that opens a menu of the others (with Learn last),
-- and that profession's own tabs beside it (Now, Shopping list, Route to 300, ...). One row, not two (the user's
-- picks D and A of 2026-12-05).
-- ---------------------------------------------------------------------------
local menu
local function closeMenu() if menu then menu:Hide() end end
PP.closeMenu = closeMenu
local function buildMenu()
  menu = CreateFrame("Frame", "WaypathProfMenu", UIParent, "BackdropTemplate")
  menu:SetFrameStrata("FULLSCREEN_DIALOG"); menu:SetClampedToScreen(true); menu:EnableMouse(true)
  local catch = CreateFrame("Button", nil, UIParent); menu.catch = catch
  catch:SetAllPoints(UIParent); catch:SetFrameStrata("FULLSCREEN"); catch:RegisterForClicks("AnyUp")
  catch:SetScript("OnClick", function() menu:Hide() end)
  menu:SetScript("OnHide", function() catch:Hide() end)
  menu.rows = {}
  if UISpecialFrames then table.insert(UISpecialFrames, "WaypathProfMenu") end
  menu:Hide(); catch:Hide()
end
-- (refill: the page redrew under the open menu, e.g. a skill point from cooking: its rows are drawn again, it stays open)
local function openMenu(anchor, tabs, sel, refill)
  if not refill and menu and menu:IsShown() then menu:Hide() return end
  if not menu then buildMenu() end
  menu.anchor = anchor
  local k = K()
  local T, sz = k.T, k.sz
  menu:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
  menu:SetBackdropColor(T.panel[1], T.panel[2], T.panel[3], 1)
  menu:SetBackdropBorderColor(T.edge[1], T.edge[2], T.edge[3], 1)
  local W, rowH = max(sz(200), anchor:GetWidth() or 0), sz(34)
  for i, t in ipairs(tabs) do
    local b = menu.rows[i]
    if not b then
      b = CreateFrame("Button", nil, menu)
      b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
      b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 0.92, 0.65, 0.08)
      b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
      b.name = b:CreateFontString(nil, "OVERLAY"); b.name:SetJustifyH("LEFT"); b.name:SetWordWrap(false)
      b.val = b:CreateFontString(nil, "OVERLAY"); b.val:SetJustifyH("RIGHT"); b.val:SetWordWrap(false)
      b:SetScript("OnClick", function(self) menu:Hide(); if self.fn then self.fn() end end)
      b:SetScript("OnEnter", function(self)
        if not self.tip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      menu.rows[i] = b
    end
    local on = t.key == sel
    b:SetSize(W - 2, rowH); b:ClearAllPoints(); b:SetPoint("TOPLEFT", menu, "TOPLEFT", 1, -1 - (i - 1) * rowH)
    if on then b.bg:SetColorTexture(T.pick[1], T.pick[2], T.pick[3], 1) else b.bg:SetColorTexture(0, 0, 0, 0) end
    local x = sz(10)
    if t.icon then
      b.icon:SetSize(sz(20), sz(20)); b.icon:ClearAllPoints(); b.icon:SetPoint("LEFT", b, "LEFT", x, 0)
      b.icon:SetTexture(t.icon); b.icon:SetDesaturated(t.dim and not on or false); b.icon:Show()
    else b.icon:Hide() end
    x = x + sz(28)
    k.font(b.val, k.FONT_NUM, sz(11)); b.val:SetText(t.value or "")
    b.val:SetTextColor(T.dim[1], T.dim[2], T.dim[3], 1)
    b.val:ClearAllPoints(); b.val:SetPoint("RIGHT", b, "RIGHT", -sz(10), 0)
    RG.UIFontHead(b.name, sz(14)); b.name:SetText(t.label)
    local nc = on and T.title or (t.dim and T.dim or T.ink)
    b.name:SetTextColor(nc[1], nc[2], nc[3], 1)
    b.name:ClearAllPoints(); b.name:SetPoint("LEFT", b, "LEFT", x, 0)
    b.name:SetWidth(max(sz(40), W - x - (b.val:GetStringWidth() or 0) - sz(24)))
    b.fn, b.tip = t.fn, t.tip
    b:Show()
  end
  for i = #tabs + 1, #menu.rows do menu.rows[i]:Hide() end
  menu:SetSize(W, #tabs * rowH + 2)
  menu:ClearAllPoints(); menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
  menu.catch:Show(); menu:Show()
end

-- tabs: the professions for the menu ({ key, label, icon, value, frac, fn, tip, dim }); subs: this profession's own
-- tabs ({ key, label, fn, tip }), sub: the one that's open
local function stripRow(r, tabs, sel, subs, sub)
  local k = K()
  local T, sz = k.T, k.sz
  local c = RG.UICustomRow(r, "profstrip", "profstrip")
  -- the menu goes with the strip, but only once it's really gone: every redraw of the page hides its rows and shows them
  -- again, and while you cooked that closed the menu with each skill point (seen in play, 2026-12-05)
  if not c.hooked then
    c:SetScript("OnHide", function(self)
      if not (menu and menu:IsShown()) then return end
      if C_Timer and C_Timer.After then C_Timer.After(0, function() if not self:IsVisible() then closeMenu() end end) else closeMenu() end
    end)
    c.hooked = true
  end
  local W = k.width() - 2 * k.padx
  -- (the button on a line of its own, the tabs on the next: the user asked for them under it, not beside it, 2026-12-05)
  local th = (#subs > 0) and sz(36) or 0
  local h = sz(42) + sz(8) + th
  c.base = c.base or c:CreateTexture(nil, "BORDER")
  c.base:ClearAllPoints(); c.base:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 0, 0); c.base:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, 0); c.base:SetHeight(1)
  c.base:SetColorTexture(T.line[1], T.line[2], T.line[3], 1); c.base:Show()
  -- the profession's button: its icon, name and skill, and the mark that says it opens a menu (the bar is the panel's)
  local cur
  for _, t in ipairs(tabs) do if t.key == sel then cur = t end end
  cur = cur or tabs[1]
  local pw = min(sz(220), max(sz(150), floor(W * 0.32)))
  local b = c.pick
  if not b then
    b = CreateFrame("Button", nil, c); c.pick = b
    b:RegisterForClicks("AnyUp")
    b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
    b.edge = {}
    for i = 1, 4 do b.edge[i] = b:CreateTexture(nil, "BORDER") end
    b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.04)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.name = b:CreateFontString(nil, "OVERLAY"); b.name:SetJustifyH("LEFT"); b.name:SetWordWrap(false)
    b.val = b:CreateFontString(nil, "OVERLAY"); b.val:SetJustifyH("LEFT"); b.val:SetWordWrap(false)
    b.mark = b:CreateTexture(nil, "OVERLAY"); b.mark:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
    b:SetScript("OnClick", function(self) openMenu(self, self.tabs, self.sel) end)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText("Your professions, and the ones to learn", 1, 1, 1, 1, true); GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  local bh = sz(42)
  b:SetSize(pw, bh); b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -sz(1))
  b.bg:SetColorTexture(T.pick[1], T.pick[2], T.pick[3], 1)
  local e = b.edge
  for i = 1, 4 do e[i]:ClearAllPoints(); e[i]:SetColorTexture(T.gold[1], T.gold[2], T.gold[3], 1) end
  e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(1)
  e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(1)
  e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(1)
  e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(1)
  local x = sz(10)
  if cur.icon then
    b.icon:SetSize(sz(24), sz(24)); b.icon:ClearAllPoints(); b.icon:SetPoint("LEFT", b, "LEFT", x, 0); b.icon:SetTexture(cur.icon); b.icon:Show()
    x = x + sz(32)
  else b.icon:Hide() end
  b.mark:SetSize(sz(14), sz(14)); b.mark:ClearAllPoints(); b.mark:SetPoint("RIGHT", b, "RIGHT", -sz(9), 0)
  RG.UIFontHead(b.name, sz(15)); b.name:SetText(cur.label); b.name:SetTextColor(T.title[1], T.title[2], T.title[3], 1)
  b.name:ClearAllPoints(); b.name:SetPoint("TOPLEFT", b, "TOPLEFT", x, -sz(6)); b.name:SetWidth(pw - x - sz(28))
  k.font(b.val, k.FONT_NUM, sz(11)); b.val:SetText(cur.value or ""); b.val:SetTextColor(T.dim[1], T.dim[2], T.dim[3], 1)
  b.val:ClearAllPoints(); b.val:SetPoint("TOPLEFT", b, "TOPLEFT", x, -sz(24)); b.val:SetWidth(pw - x - sz(28))
  b.tabs, b.sel = tabs, sel
  b:Show()
  if menu and menu:IsShown() and menu.anchor == b then openMenu(b, tabs, sel, true) end
  -- the profession's own tabs: words with a gold line under the open one; a smaller size, then less room between
  -- them, when they don't fit
  c.subs = c.subs or {}
  local left = 0
  local room = W - left
  local fsz, gap = sz(15), sz(24)
  local widths = {}
  local function measure()
    local sum = 0
    for i, t in ipairs(subs) do
      local sb = c.subs[i]
      if not sb then
        sb = CreateFrame("Button", nil, c)
        sb:RegisterForClicks("AnyUp")
        sb.t = sb:CreateFontString(nil, "OVERLAY"); sb.t:SetPoint("BOTTOMLEFT", sb, "BOTTOMLEFT", 0, sz(11)); sb.t:SetWordWrap(false)
        sb.under = sb:CreateTexture(nil, "ARTWORK"); sb.under:SetHeight(2); sb.under:SetPoint("BOTTOMLEFT", 0, 0); sb.under:SetPoint("BOTTOMRIGHT", 0, 0)
        sb:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
        sb:SetScript("OnEnter", function(self)
          if not self.tip then return end
          GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show()
        end)
        sb:SetScript("OnLeave", function() GameTooltip:Hide() end)
        c.subs[i] = sb
      end
      RG.UIFontHead(sb.t, fsz); sb.t:SetWidth(0); sb.t:SetText(t.label)
      widths[i] = math.ceil(sb.t:GetStringWidth() or 0) + 2
      sum = sum + widths[i] + (i > 1 and gap or 0)
    end
    return sum
  end
  local total = measure()
  while total > room and fsz > sz(11) do fsz = fsz - 1; total = measure() end
  while total > room and gap > sz(8) do gap = gap - 2; total = measure() end
  for i, t in ipairs(subs) do
    local sb = c.subs[i]
    local on = t.key == sub
    sb:SetSize(widths[i], th); sb:ClearAllPoints(); sb:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", left, 0)
    sb.t:SetWidth(widths[i])
    local col = on and T.title or T.mute
    sb.t:SetTextColor(col[1], col[2], col[3], 1)
    sb.under:SetColorTexture(T.gold[1], T.gold[2], T.gold[3], 1); sb.under:SetShown(on)
    sb.fn, sb.tip = t.fn, t.tip
    sb:Show()
    left = left + widths[i] + gap
  end
  for i = #subs + 1, #c.subs do c.subs[i]:Hide() end
  r.h = h + 1
  r:Show()
end

-- ---------------------------------------------------------------------------
-- The route as a bar: a stretch per step from your skill to 300, the one you're on bright
-- ---------------------------------------------------------------------------
local function routeBar(r, rank, steps, label)
  local k = K()
  local T, sz = k.T, k.sz
  local c = RG.UICustomRow(r, "profbar", "profbar")
  local W = k.width() - 2 * k.padx
  local h = sz(36)
  local span = max(1, 300 - rank)
  local used = 0
  -- (the textures and the texts each have their own pool: one shared list handed a texture to the font call when a
  -- redraw put a label where a stretch had been, "UI.lua:175: attempt to call a nil value", the user's screenshot of
  -- 2026-12-05. c.items still holds them all, so the row hides them.)
  c.pools = c.pools or { tex = {}, fs = {} }
  local count = { tex = 0, fs = 0 }
  local function get(kind, make)
    count[kind] = count[kind] + 1
    local p, i = c.pools[kind], count[kind]
    local o = p[i]
    if not o then o = make(); p[i] = o; c.items[#c.items + 1] = o end
    return o
  end
  local function tex() return get("tex", function() return c:CreateTexture(nil, "ARTWORK") end) end
  local function fs() return get("fs", function() return c:CreateFontString(nil, "OVERLAY") end) end
  local barY, labelY = -sz(19), -sz(3)
  local lastX = nil
  -- the stretches
  local first = true
  for _, st in ipairs(steps) do
    local a, b = max(rank, st.from), min(300, st.to)
    if b > a then
      local t = tex()
      local x0, x1 = floor((a - rank) / span * W), floor((b - rank) / span * W)
      local gapL = x0 > 0 and 2 or 0
      t:ClearAllPoints(); t:SetPoint("TOPLEFT", c, "TOPLEFT", x0 + gapL, barY); t:SetSize(max(1, x1 - x0 - gapL), sz(7))
      -- (the step you're on bright, the later ones darker)
      local f = first and 1 or max(0.3, 0.66 - 0.1 * used)
      local g = T.gold
      t:SetColorTexture(g[1] * f, g[2] * f, g[3] * f, 1); t:Show()
      -- its start, over it (the first is your skill); one too close to the last, or to 300, is left out
      if (not lastX or x0 - lastX >= sz(34)) and W - x0 >= sz(40) then
        local l = fs()
        k.font(l, k.FONT_NUM, sz(10))
        l:SetText(first and (tostring(rank) .. (label and ("  " .. label) or "")) or tostring(a))
        local lc = first and T.title or T.mute
        l:SetTextColor(lc[1], lc[2], lc[3], 1)
        l:ClearAllPoints(); l:SetPoint("TOPLEFT", c, "TOPLEFT", x0 + gapL, labelY); l:Show()
        lastX = x0
      end
      first = false
      used = used + 1
    end
  end
  -- 300 at the end
  local e = fs()
  k.font(e, k.FONT_NUM, sz(10)); e:SetText("300"); e:SetTextColor(T.mute[1], T.mute[2], T.mute[3], 1)
  e:ClearAllPoints(); e:SetPoint("TOPRIGHT", c, "TOPRIGHT", 0, labelY); e:Show()
  r.h = h
  r:Show()
  return used
end

-- ---------------------------------------------------------------------------
-- What a profession has besides its step and route: crafts worth making, bars worth smelting, gear you can make,
-- its camp. While you level it they share one Crafts tab; at 300 each is a tab of its own.
-- ---------------------------------------------------------------------------
local function profitList(name, known)
  if not (known[name] and RG.ProfitCrafts and RG.HasPrices and RG.HasPrices()) then return nil end
  local list, total = RG.ProfitCrafts(name, 5)
  if list and #list > 0 then return list, total end
end
local function smeltList(name, known)
  if name ~= "Mining" or not known[name] or not (RG.SMELT and RG.HasPrices and RG.HasPrices()) then return nil end
  local list = {}
  for _, sm in ipairs(RG.SMELT) do
    local ore, bar = RG.Price(sm.ore), RG.Price(sm.bar)
    local barName = RG.ItemInfo(sm.bar)
    if ore and bar and barName and RG.ItemInfo(sm.ore) then list[#list + 1] = { sm = sm, ore = ore, bar = bar, name = barName } end
  end
  return #list > 0 and list or nil
end
local UPG_PROFS = { Blacksmithing = true, Leatherworking = true, Tailoring = true, Engineering = true }
-- (only real upgrades over what you wear, by your stat weights: a level 60 was shown level 7 vests, 2026-12-05. A piece
-- the game hasn't sent yet shows once it has.)
local function upgradeList(name, known)
  if not (known[name] and UPG_PROFS[name]) then return nil end
  local list = {}
  for _, g in ipairs(RG.GUIDE or {}) do
    local needs = (g.prof == name and g.sk) or (name == "Blacksmithing" and not g.prof and g.bs)
    local d = needs and g.id and RG.GuideDelta and RG.GuideDelta(g)
    if d and d > 0.5 then list[#list + 1] = { g = g, needs = needs, d = d } end
  end
  return #list > 0 and list or nil
end
-- (Cooking always has one: its campfires)
local function campList(name)
  local list = {}
  for _, o in ipairs(RG.CAMP_OBJECTS or {}) do if o.prof == name then list[#list + 1] = o end end
  if #list > 0 or name == "Cooking" then return list end
end

-- A profession's own tabs, in order. Levelling a crafting one: Route to 300, Shopping list, Crafts (Cooking: Fish to
-- cook too; the step is in the panel); a gathering one: Now, Route to 300, Crafts. At 300: Worth making, Upgrades,
-- Camp (Cooking: Fish to cook). Fishing: Now, Route to 300, Gear, Catches, Camp. Not learned: Now (where to learn it)
-- and Route to 300. Only the ones with something in them.
local SUB_LABEL = { now = "Now", shop = "Shopping list", route = "Route to 300", crafts = "Crafts", worth = "Worth making",
  upgrades = "Upgrades", camp = "Camp", fish = "Fish to cook", gear = "Gear", catches = "Catches" }
PP.SUB_LABEL = SUB_LABEL
local function subsOf(name, known)
  local P, kk = RG.PROFESSIONS[name], known[name]
  local out = {}
  if not P then return out end
  local function add(key) out[#out + 1] = key end
  if not kk then
    add("now"); add("route")
    -- (the fishing guide and the fish that level Cooking are worth a look before you learn them)
    if name == "Fishing" then add("gear"); add("catches") elseif name == "Cooking" then add("fish") end
    return out
  end
  local rank = kk.rank or 0
  local now = RG.ProfNow(name, rank)
  local done = rank >= 300 or (now and now.done)
  local steps = 0
  if not done then for _, st in ipairs(RG.ProfPlan(P)) do if not st.train and st.to > rank then steps = steps + 1 end end end
  local camp = campList(name)
  if name == "Fishing" then
    add("now"); if steps > 0 then add("route") end
    add("gear"); add("catches"); if camp then add("camp") end
    return out
  end
  local extra = profitList(name, known) or smeltList(name, known)
  local upg = upgradeList(name, known)
  if not done then
    -- (a crafting one's step is in the panel, with its parts: its first tab is the route; a gathering one's step is on
    -- Now, with where to gather)
    local crafting = RG.CRAFTING_PROFS and RG.CRAFTING_PROFS[name]
    if not crafting then add("now") end
    if crafting or steps > 0 then add("route") end
    if crafting and RG.ProfShopping then
      local shop = RG.ProfShopping(name, "all")
      if shop and (#shop.list > 0 or #(shop.learn or {}) > 0) then add("shop") end
    end
    if name == "Cooking" then add("fish") end
    if extra or upg or (camp and name ~= "Cooking") then add("crafts") end
  else
    if extra then add("worth") end
    if upg then add("upgrades") end
    if name == "Cooking" then add("fish") end
    if camp then add("camp") end
  end
  return out
end
-- the open tab of a profession: the one you last picked there, else its first
local function subOf(name, known)
  local list = subsOf(name, known)
  local want = S().profSub and S().profSub[name]
  for _, key in ipairs(list) do if key == want then return want, list end end
  return list[1], list
end
PP.subOf = subOf
-- a step of the route, by its skill and what it makes (a click on one in Route to 300 shows it in the panel)
local function stepKey(st) return tostring(st.from) .. ":" .. tostring(st.craft or st.gather or st.skin or st.fish or st.train) end

-- ---------------------------------------------------------------------------
-- The page
-- ---------------------------------------------------------------------------
function PP.render()
  local k = K()
  local known = RG.Professions()
  local n = 0
  local function row() n = n + 1; return k.getRow(n) end
  local function head(t) k.setHeader(row(), t); return k.rows[n] end
  local function line(id, title, sub, right, right2, icon, accent, quality, small)
    local r = row()
    local link = id and select(2, RG.ItemInfo(id))
    k.setItem(r, id, link, title, sub, right, right2, accent, quality, small)
    if icon then r.icon:SetTexture(icon) end
    return r
  end
  local function add(body, cells, o) body[#body + 1] = { cells = cells, o = o } end
  local function note(text)
    local r = row(); k.setStep(r, "", text, false, nil)
    r.iconBorder:Hide(); r.icon:Hide(); r.tip = nil
    return r
  end
  local sel, levelling, finished, notLearned = current(known)

  -- no main profession yet: what to pick
  local mains = 0
  for name, P in pairs(RG.PROFESSIONS) do
    if P.kind ~= "secondary" and (known[name] or (RG.Plans and RG.Plans(name))) then mains = mains + 1 end
  end

  -- the tabs: the ones you're levelling, then the maxed ones, then one you're looking at to learn, then Learn
  local tabs = {}
  local function tabOf(name, dim)
    local P, kk = RG.PROFESSIONS[name], known[name]
    local t = { key = name, label = name, icon = P.icon, fn = function() pick(name) end, dim = dim }
    if kk then
      local cap = max(kk.max or 0, kk.rank or 0, 1)
      if (kk.rank or 0) >= 300 then t.value, t.frac = GREEN .. "Maxed|r", 1
      else t.value, t.frac = WHITE .. (kk.rank or 0) .. "|r" .. GREY .. " / " .. cap .. "|r", (kk.rank or 0) / 300 end
      t.tip = name .. ": " .. rankName(cap) .. ", " .. (kk.rank or 0) .. " / " .. cap
    else
      t.value = AMBER .. "to learn|r"
      t.tip = name .. ": not learned yet."
    end
    tabs[#tabs + 1] = t
  end
  for _, name in ipairs(levelling) do tabOf(name) end
  for _, name in ipairs(finished) do tabOf(name) end
  if sel and sel ~= LEARN then
    local listed = false
    for _, t in ipairs(tabs) do if t.key == sel then listed = true end end
    if not listed then tabOf(sel, true) end
  end
  if #notLearned > 0 then
    tabs[#tabs + 1] = { key = LEARN, label = "Learn", icon = "Interface\\Icons\\INV_Misc_Note_01", value = GREY .. #notLearned .. " more|r", fn = function() pick(LEARN) end,
      tip = "The professions you haven't learned: where to learn each, and what it costs to 300." }
  end
  -- the open profession's own tabs, beside the menu
  local sub, subKeys = nil, {}
  if sel and sel ~= LEARN then sub, subKeys = subOf(sel, known) end
  local subs = {}
  for _, key in ipairs(subKeys) do
    subs[#subs + 1] = { key = key, label = SUB_LABEL[key], fn = function()
      local s = S()
      s.profSub = s.profSub or {}
      s.profSub[sel], s.profPart, s.profStep = key, nil, nil
      RG.RefreshUINow()
    end }
  end
  if #tabs > 0 then stripRow(row(), tabs, sel, subs, sub) end
  if mains == 0 then
    local r = line(nil, WHITE .. "Pick two main professions|r", "Mining + Blacksmithing  ·  Herbalism + Alchemy  ·  Skinning + Leatherworking  ·  Tailoring + Enchanting", "", "", 136240, nil, nil, true)
    r.tip = "Two main professions, plus Cooking, Fishing and First Aid.\n\nLearn one at a trainer and it appears here on its own. Mining also pairs with Engineering. Two gathering professions make the most gold while leveling."
  end

  -- the profession's whole route from here: a bar, then a table (a crafting one: what each step costs, what a vendor
  -- pays for what you make, and what that leaves; a gathering one: what to gather and where)
  local LEARN_AT = { trainer = "a trainer", vendor = "a vendor", ah = "the Auction House" }
  local function routeTable(name, P, rank, nowSt)
    local crafting = RG.CRAFTING_PROFS and RG.CRAFTING_PROFS[name]
    local steps = {}
    for _, st in ipairs(RG.ProfPlan(P)) do
      if not st.train and st.to > rank then steps[#steps + 1] = st end
    end
    if #steps > 0 then routeBar(row(), rank, steps, rank > 1 and "you" or nil) end
    local sumCost, sumBack, any = 0, 0, false
    local body = {}
    for _, st in ipairs(RG.ProfPlan(P)) do
      if st.to > rank or (st.train and st.from >= rank) then
        local here = nowSt == st
        local key = stepKey(st)
        local picked = (S().profStep == key) or (not S().profStep and here)
        local skill = (here and TOTAL or GREY) .. st.from .. (st.to ~= st.from and ("-" .. st.to) or "") .. "|r"
        if st.train then
          body[#body + 1] = { cells = crafting and { skill, AMBER .. "Train " .. st.train .. "|r", "", "", "" } or { skill, AMBER .. "Train " .. st.train .. "|r", "" }, o = { tip = "Train " .. st.train } }
        elseif crafting then
          local learn = st.learn
          local buys = learn and learn.how ~= "known" and learn.how ~= "auto" and (learn.cost or 0) > 0
          local what = (here and TOTAL or WHITE) .. tostring(st.craft or "") .. "|r" .. (st.n and (GREY .. "  x" .. st.n .. "|r") or "") .. (buys and (AMBER .. "  learn|r") or "")
          local cost = st.cost and (st.cost + (st.learnCost or 0)) or nil
          local net = (cost and st.back) and (cost - st.back) or nil
          local tip = tostring(st.craft or "") .. (st.mats and ("\n" .. st.mats) or "")
          if buys then tip = tip .. "\n\nLearn it from " .. (LEARN_AT[learn.how] or "a trainer") .. (learn.who and (": " .. learn.who) or "") .. " for " .. money(learn.cost) .. " (in Buy)." end
          if (st.owned or 0) > 0 then tip = tip .. "\n\nYou have " .. money(st.owned) .. " of its materials in your bags and bank: they're free, not in Buy." end
          local netText = net and ((net > 0 and WHITE .. money(net) .. "|r") or (GREEN .. "+" .. money(-net) .. "|r")) or ""
          body[#body + 1] = { cells = { skill, what, cost and money(cost) or "", (st.back and st.back > 0) and (GREEN .. money(st.back) .. "|r") or "", netText },
            o = { picked = picked, tip = tip .. "\n\nCosts you: what you buy less what a vendor pays back for what you make (green: a profit).\n\nClick: this step and its alternative recipes, in the panel.",
              fn = function() local s2 = S(); s2.profStep = (s2.profStep ~= key) and key or nil; RG.RefreshUINow() end } }
          if cost then sumCost, sumBack, any = sumCost + cost, sumBack + (st.back or 0), true end
        else
          local what = (here and TOTAL or WHITE) .. tostring(st.gather or st.skin or (st.fish and st.fish) or "") .. "|r"
          local where = st.where or (st.gather and ((name == "Mining" and RG.ORE_ZONES or RG.HERB_ZONES or {})[st.gather])) or ""
          -- (Fishing's steps say how to fish there, from what level, and pin the spot)
          if st.lvl and st.fish then where = where .. "  ·  level " .. st.lvl .. "+" end
          local wp = st.fish and st.wp
          body[#body + 1] = { cells = { skill, what, GREY .. where .. "|r" }, o = { picked = picked, fn = wp and function() RG.PinWaypoint(wp) end or nil,
            tip = tostring(st.gather or st.skin or st.fish or "") .. (where ~= "" and ("\n" .. where) or "") .. (st.text and ("\n\n" .. st.text) or "") .. (wp and ("\n\nClick to show " .. tostring(wp[4]) .. " on the map.") or "") } }
        end
      end
    end
    if crafting then
      if any then
        local net = sumCost - sumBack
        body[#body + 1] = { cells = { "", TOTAL .. "To 300|r", TOTAL .. money(sumCost) .. "|r", sumBack > 0 and (GREEN .. money(sumBack) .. "|r") or "", TOTAL .. (net >= 0 and money(net) or ("+" .. money(-net))) .. "|r" },
          o = { tip = "Every step from your skill to 300: what you'll buy (materials past what you own, and recipes), what a vendor pays back for what you make, and what that leaves." } }
      end
      -- (the recipe column takes the room: the skill column is as wide as its widest)
      n = fitTable(n, { false, false, true, true, true }, { "Skill", "Recipe", "Buy", "Sells back", "Costs you" }, body, { flex = 2 })
    else
      n = fitTable(n, { false, false, false }, { "Skill", name == "Fishing" and "Fish" or "Gather", "Where" }, body, { flex = 3 })
    end
  end
  -- the shopping list to 300
  local function shopTable(shop, ahOpen)
    local body = {}
    local sum = 0
    for _, l in ipairs(shop.learn or {}) do
      local c = (l.how and l.how.cost) or l.src.price
      local how = l.how and l.how.how or (l.src.how == "Vendor" and "vendor" or "")
      sum = sum + (c or 0)
      add(body, { AMBER .. "Recipe: " .. l.recipe .. "|r", "", "1", AMBER .. "1|r", c and (money(c) .. GREY .. " " .. (how == "trainer" and "trainer" or (how == "ah" and "AH" or "vendor")) .. "|r") or "" },
        { tip = RG.RecipeSourceText and RG.RecipeSourceText(l.recipe) or nil })
    end
    for _, e in ipairs(shop.list) do
      local bags = bagsOnly(e.id)
      local bank = max(0, (e.have or 0) - bags)
      local name = RG.ItemName(e.id) or e.name
      local cost = e.gather and (GREEN .. "you gather it|r") or ((e.short > 0 and e.unit) and (money(e.unit * e.short) .. GREY .. " " .. (SRC_WORD[e.src] or "") .. "|r") or "")
      if not e.gather and e.short > 0 and e.unit then sum = sum + e.unit * e.short end
      local have = ((e.have or 0) > 0 and WHITE or GREY) .. (e.have or 0) .. "|r" .. (bank > 0 and (MUTE .. " (" .. bank .. " bank)|r") or "")
      add(body, { (e.short > 0 and WHITE or GREEN) .. name .. "|r" .. GREY .. "  " .. (KIND_WORD[e.kind] or "") .. "|r", have, e.need, e.short > 0 and (AMBER .. e.short .. "|r") or (GREEN .. "-|r"), cost },
        { icon = itemIcon(e.id), itemID = e.id, fn = function() if RG.AHSearchItem and e.src ~= "vendor" then RG.AHSearchItem(e.id) end end,
          tip = e.short > 0 and (name .. "\n" .. (e.src == "vendor" and "Sold by profession supply vendors." or (ahOpen and "Click: search the Auction House for it." or "At the Auction House, click to search for it.")) ..
            ((RG.AltStockText and RG.AltStockText(e.id)) and ("\n" .. GREY .. "Your other characters: " .. RG.AltStockText(e.id) .. "|r") or "")) or nil })
    end
    n = fitTable(n, { false, true, true, true, true }, { "Item", "Have", "Need", "To get", "Cost" }, body, { icon = true, total = { TOTAL .. "To buy, to 300|r", TOTAL .. money(sum) .. "|r",
      "Everything still to buy from your skill to 300, at the cheapest place for each, recipes included. What you own and what you gather yourself aren't in it." ..
        ((shop.unknown or 0) > 0 and ("\n" .. shop.unknown .. " without a price aren't in it.") or "") } })
  end

  -- the camp object (and, for Cooking, the campfire) that goes with a profession, as a table
  -- a part of a tab under a folding label of its own, or (bare: the tab is that one part) with none
  local function section(key, label, foldedAtFirst, bare)
    if bare then return true end
    local isOpen
    n, isOpen = k.fold(n, "profFold", key, label, foldedAtFirst)
    return isOpen
  end
  local function campRows(name, bare)
    local list = campList(name)
    if not list then return end
    local have = known[name] and known[name].rank or 0
    local un = 0
    for _, o in ipairs(list) do if have >= o.skill then un = un + 1 end end
    if not section(name .. "#camp", "Camp" .. (#list > 0 and ("  ·  " .. un .. " / " .. #list .. " unlocked") or ""), true, bare) then return end
    local body = {}
    if name == "Cooking" then
      local st, left = RG.CampState()
      local txt = st == "active" and (GREEN .. (left and string.format("%d min left", math.ceil(left / 60)) or "Active") .. "|r") or (st == "sitting" and (GOLD .. "Keep sitting...|r") or (st == "near" and (GOLD .. "Sit by the fire|r") or (GREY .. "No camp buff|r")))
      add(body, { WHITE .. "Camp buffs|r", GREY .. "Place a campfire, add a camp object, /sit for a minute: an hour of buffs.|r", txt },
        { tip = "Place a campfire, add a camp object, /sit for a minute: the buffs last an hour." })
      for _, c in ipairs(RG.CAMPFIRES or {}) do
        local ok = have >= c.cook
        add(body, { (ok and WHITE or GREY) .. c.name .. "|r", GREY .. c.slots .. " slots  ·  " .. c.how .. "|r", ok and (GREEN .. "Ready|r") or (GOLD .. "Cooking " .. c.cook .. "|r") },
          { tip = c.name .. "\n" .. c.slots .. " slots\n" .. c.how })
      end
    end
    for _, o in ipairs(list) do
      local ok = have >= o.skill
      add(body, { (ok and WHITE or GREY) .. o.name .. "|r", GREY .. o.buff .. "|r", ok and (GREEN .. "Unlocked|r") or (GOLD .. "Skill " .. o.skill .. "|r") },
        { tip = o.name .. "\n" .. o.buff .. "\n\n" .. o.how .. (o.mats and ("\n" .. o.mats) or "") })
    end
    n = fitTable(n, { false, false, true }, { "Camp", "What it does", "" }, body, { flex = 2 })
  end

  -- the most profitable things you can make (recipes your profession window showed, at your Auction House prices)
  local function profitRows(name, bare)
    local list, total = profitList(name, known)
    if not list then return end
    if not section(name .. "#profit", "Worth making  ·  " .. #list, false, bare) then return end
    local body = {}
    for _, c in ipairs(list) do
      local nm, link, quality = RG.ItemInfo(c.item)
      local qc = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
      local ink = qc and qc.hex or WHITE
      add(body, { ink .. (nm or c.name) .. "|r", money(c.cost), money(c.sell) .. GREY .. " " .. tostring(c.where) .. "|r", GREEN .. "+" .. money(c.profit) .. "|r" },
        { icon = itemIcon(c.item), itemID = c.item, link = link,
          tip = "Profit per craft at your Auction House prices (after the 5% cut), or what a vendor pays if that's more. Out of " .. total .. " " .. name .. " recipes with a price for every material." })
    end
    n = fitTable(n, { false, true, true, true }, { "Craft", "Materials", "Sells for", "Profit" }, body, { icon = true })
  end
  -- smelt or sell: is the bar worth more than its ore
  local function smeltRows(bare)
    local list = smeltList("Mining", known)
    if not list then return end
    if not section("Mining#smelt", "Smelt or sell  ·  " .. #list, false, bare) then return end
    local body = {}
    for _, e in ipairs(list) do
      local better = e.bar > e.ore
      add(body, { WHITE .. e.name .. "|r", money(e.bar), money(e.ore), better and (GREEN .. "Smelt it|r") or (GOLD .. "Sell the ore|r") }, { icon = itemIcon(e.sm.bar), itemID = e.sm.bar })
    end
    n = fitTable(n, { false, true, true, true }, { "Bar", "A bar", "Its ore", "" }, body, { icon = true })
  end

  -- gear you can make that's an upgrade for you
  local function upgradeRows(name, bare)
    local list = upgradeList(name, known)
    if not list then return end
    if not section(name .. "#gear", "Upgrades you can make  ·  " .. #list, false, bare) then return end
    local lvl = UnitLevel("player") or 1
    for _, x in ipairs(list) do
      local g, needs = x.g, x.needs
      local iname, link, quality = k.itemName(g.id)
      local can = known[name].rank >= needs
      local d = x.d
      local own = RG.OwnState and RG.OwnState(g.id)
      local right = own == "equipped" and (GREEN .. "Equipped|r") or (can and (GREEN .. "You can make this|r") or (GREY .. "Needs " .. needs .. "|r"))
      local right2 = (g.lvl > lvl and (GREY .. "Wear at " .. g.lvl .. "|r")) or (d and d > 0.5 and (GREEN .. "Upgrade +" .. string.format("%.0f", d) .. "|r")) or ""
      line(g.id, iname .. GREY .. "   " .. g.slot .. "  ·  lvl " .. g.lvl .. "|r", g.src .. ((g.zone and g.zone ~= "") and (GREY .. "  ·  " .. g.zone .. "|r") or ""), right, right2, nil, can and not own and "green" or nil, quality, true)
    end
  end

  -- where to gather, a table: the place and its line, a click for the arrow
  local function placesTable(name, now)
    local body = {}
    for _, pl in ipairs(RG.ProfPlaces and RG.ProfPlaces(name, now) or {}) do
      local title = tostring(pl.title or "")
      if not (title:find("^Train ") or title:find("^Learn ")) then
        local nm = title:gsub("^%a+ ", "", 1):gsub("^in ", "", 1)
        local plain = tostring(pl.sub or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        local text
        if nm ~= "" and plain:find(nm, 1, true) == 1 then text = WHITE .. nm .. "|r" .. GREY .. plain:sub(#nm + 1) .. "|r"
        else text = WHITE .. title .. "|r" .. (plain ~= "" and (GREY .. "  ·  " .. plain .. "|r") or "") end
        local wp = pl.wp
        add(body, { text, wp and (GOLD .. "Arrow|r") or "" }, { fn = wp and function() RG.ArrowTo(wp) end or nil,
          tip = title .. (plain ~= "" and ("\n" .. plain) or "") .. (wp and ("\n\nClick: point the arrow at " .. tostring(wp[4]) .. ".") or "") })
      end
    end
    if #body > 0 then n = fitTable(n, { false, true }, { "Where", "" }, body, {}) end
  end

  -- one profession: its open tab
  local function nowTab(name)
    local P = RG.PROFESSIONS[name]
    local kk = known[name]
    local rank = kk and kk.rank or 0
    local ahOpen = ahIsOpen()
    local now = RG.ProfNow(name, kk and rank or 1)
    local maxed = kk and rank >= 300
    if not kk then
      -- not learned: where to learn it, and the route
      local pin, where = RG.ProfLearnSpot(name)
      local cost = RG.ProfCostTo300 and RG.ProfCostTo300(name)
      local r = line(nil, GOLD .. "Learn " .. name .. "|r" .. GREY .. "  ·  no level needed|r", where and ("Closest trainer: " .. where) or "",
        pin and (GOLD .. "Arrow|r") or "", cost and (GREY .. "to 300 about " .. money(cost) .. "|r") or "", P.icon, "gold")
      if pin then r.onClick = function() RG.ArrowTo(pin) end; r.tip = "Click: point the arrow at " .. pin[4] .. "." end
    elseif maxed or (now and now.done) then
      -- (maxed Fishing: its guide's Right now and Goals follow)
    else
      -- (a gathering profession or Fishing: a crafting one's step is in the panel, with its parts)
      -- what to do before the step (the next rank at the trainer)
      for _, e in ipairs(RG.ProfErrands and RG.ProfErrands(name) or {}) do
        if not e.step and not e.part then
          local first, second = RG.ErrandText(e)
          local r = row()
          k.setStep(r, "", first .. (second ~= "" and ("\n" .. GREY .. second .. "|r") or ""), false, function() RG.ErrandGo(e) end)
          r.tip = (e.kind == "ah" and ahOpen) and "Click: search the Auction House for it." or (e.wp and ("Click: point the arrow at " .. tostring(e.wp[4]) .. ".") or nil)
          if e.tip then r.tip = (r.tip and (r.tip .. "\n") or "") .. e.tip end
        end
      end
      -- the step: what to gather, to what skill, and where
      local st = now and now.st
      if st and not now.craft then
        local what = st.gather and ((name == "Mining" and "Mine " or "Pick ") .. st.gather .. (st.also and (" and " .. st.also) or "")) or (st.skin and ("Skin " .. st.skin)) or (st.fish and ("Fish in " .. st.fish)) or name
        local sub = (st.gather and ((name == "Mining" and RG.ORE_ZONES or RG.HERB_ZONES or {})[st.gather])) or st.where or ""
        if st.skin and RG.SkinMaxLevel then sub = sub .. GREY .. "  ·  you can skin up to level " .. RG.SkinMaxLevel(rank) .. "|r" end
        line(nil, WHITE .. what .. "|r", sub or "", GOLD .. (st.to - rank) .. " points|r", GREY .. "skill " .. rank .. " → " .. st.to .. "|r", P.icon, "gold")
        placesTable(name, now)
        -- (Fishing: how to fish this stretch)
        if st.fish and st.text then note(GREY .. st.text .. "|r") end
      end
    end
    -- Fishing: how it's going here and your goals
    if name == "Fishing" and k.fishBody then n = k.fishBody(n, "Fishing", { now = true, goals = true }) end
  end
  local function body(name, sub)
    local P = RG.PROFESSIONS[name]
    local kk = known[name]
    if not sub then
      -- (maxed, with nothing to show beside it)
      line(nil, GREEN .. name .. " is maxed|r", "", "", "", P.icon, "green")
      return
    end
    if sub == "now" then nowTab(name)
    elseif sub == "shop" then
      local shop = RG.ProfShopping and RG.ProfShopping(name, "all")
      if shop then shopTable(shop, ahIsOpen()) end
    elseif sub == "route" then
      local rank = kk and kk.rank or 0
      local now = RG.ProfNow(name, kk and rank or 1)
      routeTable(name, P, rank, now and now.st)
    elseif sub == "crafts" then
      profitRows(name); if name == "Mining" then smeltRows() end; upgradeRows(name)
      if name ~= "Cooking" then campRows(name) end
    elseif sub == "worth" then
      local alone = not (profitList(name, known) and smeltList(name, known))
      profitRows(name, alone); if name == "Mining" then smeltRows(alone) end
    elseif sub == "upgrades" then upgradeRows(name, true)
    elseif sub == "camp" then campRows(name, true)
    elseif sub == "fish" and k.fishBody then
      -- (while you level it: the raw fish in your bags that still give skill, then the fish to catch)
      local lv = kk and (kk.rank or 0) < 300
      n = k.fishBody(n, "Cooking", lv and { cookNow = true, fishCook = true } or { fishCook = true, bare = true })
    elseif sub == "gear" and k.fishBody then n = k.fishBody(n, "Fishing", { gear = true, bare = true })
    elseif sub == "catches" and k.fishBody then
      n = k.fishBody(n, "Fishing", { here = true, loot = true, sell = true, trips = true, log = true, milestones = true, lifetime = true })
    end
  end

  -- the Learn tab: the ones you haven't learned, a row each (a click shows it as a tab of its own)
  if sel == LEARN then
    head("Not learned  ·  " .. #notLearned)
    for _, name in ipairs(notLearned) do
      local P = RG.PROFESSIONS[name]
      local cost = RG.ProfCostTo300 and RG.ProfCostTo300(name)
      local kind = P.kind == "secondary" and "side profession" or (P.kind == "gather" and "gathering" or "crafting")
      local r = line(nil, WHITE .. name .. "|r", GREY .. kind .. "|r", cost and (GREY .. "to 300 about |r" .. money(cost)) or (P.kind == "gather" and (GREEN .. "free|r") or ""), "", P.icon, nil, nil, true)
      r.onClick = function() pick(name) end
      r.tip = "Click to see where to learn it and its route."
    end
  elseif sel then
    body(sel, sub)
  end
  return n
end

-- ---------------------------------------------------------------------------
-- The panel on the right, and its buttons
-- ---------------------------------------------------------------------------
local function shown()
  local known = RG.Professions()
  local sel = current(known)
  if sel == LEARN then return LEARN, known end
  if sel and RG.PROFESSIONS[sel] then return sel, known end
  return nil, known
end
local function priceLine(known)
  local anyCraft = false
  for name in pairs(known) do if RG.CRAFTING_PROFS and RG.CRAFTING_PROFS[name] and (known[name].rank or 0) < 300 then anyCraft = true end end
  if not anyCraft then return nil end
  local stale = RG.PricesStale and RG.PricesStale()
  local wp = RG.NearestAH and RG.NearestAH()
  return { text = (stale and AMBER or GREEN) .. (RG.PricesAgeText and RG.PricesAgeText() or "") .. "|r", dot = stale and "bell" or "ring",
    fn = wp and function() RG.ArrowTo(wp) end or nil,
    tip = (stale and "The cheapest picks use these prices: a visit to the Auction House checks them again (Waypath+ scans when you open it).\n" or "") .. (wp and ("Click: point the arrow at " .. wp[4] .. ".") or "") }
end

-- a part of the step, clicked: what you have of it and where, and the ways to get the rest
local function partPanel(sel, p, mk)
  local spec = {}
  spec.icon = itemIcon(p.id)
  if p.id then spec.quality = select(3, RG.ItemInfo(p.id)) end
  spec.title = tostring(p.name)
  spec.sub = "for " .. tostring(mk.title or sel)
  local bank = max(0, (p.have or 0) - (p.bags or 0))
  if not p.recipe then
    spec.stats = { { "Bags", tostring(p.bags or 0) }, { "Bank", tostring(bank) }, { "Need", tostring(p.need or 0) } }
    spec.bar = { min(p.have or 0, p.need or 1), max(1, p.need or 1), (p.have or 0) .. " / " .. (p.need or 0) }
  end
  local lines = {}
  for _, pr in ipairs(RG.PartRows and RG.PartRows(p) or {}) do
    if pr.level and pr.level > 0 and pr.text and not pr.small then
      local wp, ah, way = pr.wp, pr.ah, pr.pick
      lines[#lines + 1] = { text = pr.text, right = pr.right, dot = (pr.mark == "on" and "disc") or (pr.mark == "off" and "ring") or "ring", dotDim = pr.mark == "off",
        fn = (way and function() if RG.ReagentPick then RG.ReagentPick(p.id, way, p.best) end end) or (ah and ahIsOpen() and function() RG.AHSearchItem(ah) end) or (wp and function() RG.ArrowTo(wp) end) or nil,
        tip = pr.why or (wp and ("Click: point the arrow at " .. tostring(wp[4]) .. ".") or nil) }
    end
  end
  if p.state == "have" then lines[#lines + 1] = { text = GREEN .. "You have all of it in your bags.|r", dot = "disc" } end
  if #lines > 0 then spec.label, spec.lines = p.state == "get" and "To get" or "Now", lines end
  local alts = {}
  for _, a in ipairs(p.id and RG.AltStock and RG.AltStock(p.id) or {}) do alts[#alts + 1] = { text = "|cffe8dcc2" .. a.name .. "|r", right = tostring(a.n), dot = "ring", dotDim = true } end
  if #alts > 0 then spec.label2, spec.lines2 = "Your other characters", alts end
  return spec
end

-- a step of the route, clicked: what it costs, and why this recipe (the others that would do this stretch, and what
-- each would cost)
local function stepOf(sel, key)
  local P = RG.PROFESSIONS[sel]
  for _, st in ipairs(P and RG.ProfPlan(P) or {}) do if stepKey(st) == key then return st end end
end
local function stepPanel(sel, st)
  local spec = {}
  local rec = st.craft and RG.Recipe(st.craft)
  local made = rec and (rec.i or ((RG.RECIPES or {})[st.craft] or {}).i)
  if made and made > 0 then spec.icon, spec.quality = itemIcon(made), select(3, RG.ItemInfo(made))
  else spec.icon = RG.PROFESSIONS[sel].icon or 134400 end
  spec.title = tostring(st.craft or st.gather or st.skin or st.fish or sel)
  spec.sub = st.from .. "-" .. st.to .. (st.n and ("  ·  x" .. st.n) or "")
  local cost = st.cost and (st.cost + (st.learnCost or 0))
  if cost then
    local net = cost - (st.back or 0)
    spec.stats = { { "Buy", money(cost) }, { "Sells back", money(st.back or 0), K().T.green },
      net >= 0 and { "Costs you", money(net) } or { "Costs you", "+" .. money(-net), K().T.green } }
  end
  local lines = {}
  -- (the five cheapest, and the route's own one if it isn't among them; a click makes that one the route's for this
  -- stretch, and the route is worked out again around it)
  local mine = RG.ProfRecipePicked and RG.ProfRecipePicked(sel, st)
  for i, a in ipairs(RG.ProfStepAlternatives and RG.ProfStepAlternatives(sel, st) or {}) do
    if i <= 5 or a.picked then
      lines[#lines + 1] = { text = (a.picked and WHITE or GREY) .. a.name .. "|r" .. (a.greyAt and (AMBER .. "  ·  greys at " .. a.greyAt .. "|r") or ""),
        right = (a.picked and TOTAL or GREY) .. money(a.cost) .. "|r", dot = a.picked and "disc" or "ring", dotDim = not a.picked,
        fn = (not a.picked and RG.ProfRecipePick) and function()
          local now = RG.ProfRecipePick(sel, st, a.name)
          S().profStep = now and stepKey(now) or nil
          RG.RefreshUINow()
        end or nil,
        tip = "What it would cost to go from " .. st.from .. " to " .. (a.greyAt or st.to) .. " with " .. a.name .. " alone: learning it, the materials, less what it sells back for." ..
          (a.picked and (mine and "\n\nYour pick for this stretch. Click another to use that one instead." or "\n\nThe route's pick: the cheapest over the whole way to 300, counting the steps after this one.")
            or "\n\nClick: use it for this stretch (the route is worked out again around it).") }
    end
  end
  if #lines > 1 then spec.label, spec.lines = "Alternative recipes", lines end
  if st.mats then spec.label2, spec.lines2 = "Each craft takes", { { text = GREY .. st.mats .. "|r", dot = "ring", dotDim = true } } end
  return spec
end

-- what comes after: the next rank (and where to train it), and the recipe the route goes on to
local function aheadLines(sel, known)
  local P, k = RG.PROFESSIONS[sel], known[sel]
  local lines = {}
  if not (P and k) then return lines end
  local rank = k.rank or 0
  local cap = max(k.max or 0, rank, 1)
  local maxed = rank >= 300
  local T = (RG.PLAYER_FACTION == "Alliance" and P.trainA) or P.train or {}
  local RANKS = { { 75, "journeyman", "Journeyman", 50, 10 }, { 150, "expert", "Expert", 125, 20 }, { 225, "artisan", "Artisan", 200, 35 } }
  for _, rk in ipairs(RANKS) do
    if k and cap <= rk[1] and T[rk[2]] then
      local pin = RG.TrainerPin and RG.TrainerPin(T[rk[2]])
      local at = RG.ProfRankAt and RG.ProfRankAt(P, rk[2], rk[4]) or rk[4]
      lines[#lines + 1] = { text = GOLD .. "Next rank:|r " .. rk[3] .. GREY .. "  ·  skill " .. at .. ", level " .. rk[5] .. "|r", dot = "ring",
        fn = pin and function() RG.ArrowTo(pin) end or nil, tip = tostring(T[rk[2]]) .. (pin and "\nClick: point the arrow there." or "") }
      break
    end
  end
  -- after this step: the recipe the route goes on to
  if k and not maxed then
    local now = RG.ProfNow and RG.ProfNow(sel, rank)
    local seen
    for _, st in ipairs(RG.ProfPlan(P)) do
      if seen and not st.train and (st.craft or st.gather or st.skin or st.fish) then
        lines[#lines + 1] = { text = GREY .. "Then:|r " .. tostring(st.craft or st.gather or st.skin or st.fish) .. GREY .. "  ·  to " .. st.to .. "|r", dot = "ring", dotDim = true }
        break
      end
      if now and now.st == st then seen = true end
    end
  end
  return lines
end

-- A crafting profession you're levelling: its step, laid out as the tracker lays it out (the user's pick E,
-- 2026-12-05): what to make, then each part as its name with "have / need" on the right and under it what to do
-- about it with its price; a reagent you could make yourself has both ways, the one that's on filled. A click on a
-- part's name shows it on its own; a click on what to do does it (the arrow, a search at the Auction House, the other
-- way). Then what's still to buy, and what comes after.
local function stepNowPanel(sel, known, pl)
  local k = known[sel]
  local rank = k.rank or 0
  local now = RG.ProfNow(sel, rank)
  local st = now and now.st
  if not (st and now.craft) then return nil end
  local P = RG.PROFESSIONS[sel]
  local mk = makeErrand(sel)
  local spec = {}
  local rec = RG.Recipe(now.craft)
  local made = rec and (rec.i or ((RG.RECIPES or {})[now.craft] or {}).i)
  if made and made > 0 then spec.icon, spec.quality = itemIcon(made), select(3, RG.ItemInfo(made)) else spec.icon = P.icon or 134400 end
  local left = now.leftWithMisses or now.left or 0
  spec.title = GREEN .. "Make|r " .. left .. " " .. now.craft
  local bits = {}
  -- (the colour's word only, "Orange": the whole "Orange: a point every craft" wrapped in the panel; it's in the tip)
  local col = RG.ColourText and RG.ColourText(now.colour)
  if col then bits[#bits + 1] = (col:gsub(":.*$", "")) .. "|r" end
  bits[#bits + 1] = "skill " .. rank .. " → " .. st.to
  spec.sub = table.concat(bits, GREY .. "  ·  |r")
  if st.mats then
    spec.tip = now.craft .. (col and ("\n" .. col) or "") .. "\n" .. st.mats .. (st.route and ("\n\nThe count already includes the crafts that won't give a point (the game's own chance for its colour" ..
      ((RG.WorkingOvertime and RG.WorkingOvertime() > 0) and (", and your Working Overtime " .. RG.WorkingOvertime() .. "/5: yellow and green crafts give a point " .. (4 * RG.WorkingOvertime()) .. "% more often") or "") .. ").") or "")
  end
  local lines = {}
  local ahOpen = ahIsOpen()
  -- first what isn't a part of the step (the next rank at the trainer)
  for _, e in ipairs(RG.ProfErrands and RG.ProfErrands(sel) or {}) do
    if not e.step and not e.part then
      local first, second = RG.ErrandText(e)
      local tip = (e.kind == "ah" and ahOpen) and "Click: search the Auction House for it." or (e.wp and ("Click: point the arrow at " .. tostring(e.wp[4]) .. ".") or nil)
      if e.tip then tip = (tip and (tip .. "\n") or "") .. e.tip end
      lines[#lines + 1] = { text = first .. ((second and second ~= "") and ("\n" .. GREY .. second .. "|r") or ""), dot = "bell", fn = function() RG.ErrandGo(e) end, tip = tip, gap = 6 }
    end
  end
  -- the parts
  for _, p in ipairs(mk and mk.parts or {}) do
    local key = partKey(p)
    local rows = RG.PartRows and RG.PartRows(p) or {}
    for i, pr in ipairs(rows) do
      local gap = (i == #rows) and 6 or nil
      if (pr.level or 0) == 0 then
        lines[#lines + 1] = { text = pr.text, right = pr.right, gap = gap, fn = function() S().profPart = key; RG.RefreshUINow() end,
          tip = "Click: what you have of it and where, on its own." }
      elseif pr.text then
        local wp, ah, way = pr.wp, pr.ah, pr.pick
        lines[#lines + 1] = { text = pr.text, right = pr.right, gap = gap,
          dot = (not pr.small) and ((pr.mark == "on" and "disc") or "ring") or nil, dotDim = (pr.mark == "off") or nil,
          fn = (way and function() if RG.ReagentPick then RG.ReagentPick(p.id, way, p.best) end end) or (ah and ahOpen and RG.AHSearchItem and function() RG.AHSearchItem(ah) end) or (wp and function() RG.ArrowTo(wp) end) or nil,
          tip = pr.why or (wp and ("Click: point the arrow at " .. tostring(wp[4]) .. ".") or nil) }
      end
    end
  end
  -- what's still to buy for it, and what the crafts sell back
  if mk then
    local shop = RG.ProfShopping and RG.ProfShopping(sel, "step")
    local back = shop and shop.sellBack or 0
    lines[#lines + 1] = { text = TOTAL .. "To buy|r" .. (back > 0 and (GREY .. "   sells back |r" .. GREEN .. money(back) .. "|r") or ""),
      right = (mk.toBuy or 0) > 0 and (TOTAL .. money(mk.toBuy) .. "|r") or (GREEN .. "nothing|r"),
      tip = "What's still to get for this step at the cheapest place for each (the Auction House or a vendor), the recipe included. What you have in your bags and bank isn't in it." ..
        (back > 0 and "\nSells back: what a vendor pays for what you make." or "") }
  end
  -- a recipe that's gone grey for you
  if now.skippedGrey then lines[#lines + 1] = { text = GREY .. tostring(now.skippedGrey.craft) .. " has gone grey for you: on to this step.|r" } end
  spec.label, spec.lines = "This step", lines
  local ahead = aheadLines(sel, known)
  if pl then ahead[#ahead + 1] = pl end
  if #ahead > 0 then spec.label2, spec.lines2 = "Next", ahead end
  return spec
end

function PP.panel()
  local sel, known = shown()
  local spec = {}
  local pl = priceLine(known)
  if not sel or sel == LEARN then
    spec.icon, spec.title, spec.sub = "Interface\\Icons\\INV_Misc_Note_01", sel and "Learn a profession" or "No profession yet",
      sel and "Two main professions, plus Cooking, Fishing and First Aid." or "Learn one at a trainer and it shows up here."
    if pl then spec.label, spec.lines = "Prices", { pl } end
    return spec
  end
  local sub = subOf(sel, known)
  -- a step of the route, clicked
  local stepK = sub == "route" and S().profStep
  if stepK then
    local st = stepOf(sel, stepK)
    if st then return stepPanel(sel, st) end
    S().profStep = nil
  end
  -- a part of the step, clicked
  local key = S().profPart
  if key then
    local p, mk = partOf(sel, key)
    if p then return partPanel(sel, p, mk) end
    S().profPart = nil
  end
  local P, k = RG.PROFESSIONS[sel], known[sel]
  -- a crafting one you're levelling: its step
  if k and (k.rank or 0) < 300 and RG.CRAFTING_PROFS and RG.CRAFTING_PROFS[sel] then
    local step = stepNowPanel(sel, known, pl)
    if step then return step end
  end
  local rank = k and k.rank or 0
  local cap = k and max(k.max or 0, rank, 1) or 300
  spec.icon, spec.title = P.icon or 134400, sel
  spec.sub = k and (rankName(cap) .. "  ·  " .. rank .. " / " .. cap) or "Not learned"
  if k then spec.bar = { rank, 300, rank .. " / 300" } end
  -- what's left to spend
  local maxed = k and rank >= 300
  local stats = {}
  if not maxed then
    local mk = k and makeErrand(sel)
    local r = RG.ProfRoute and RG.ProfRoute(sel, k and rank or 1)
    if mk then stats[#stats + 1] = { "To buy now", money(mk.toBuy or 0) } end
    if r then stats[#stats + 1] = { "To 300", money(max(0, r.total - r.back)) } end
  elseif RG.ProfitCrafts and RG.HasPrices and RG.HasPrices() then
    local list = RG.ProfitCrafts(sel, 1)
    if list and list[1] then stats[#stats + 1] = { "Best craft", "+" .. money(list[1].profit), K().T.green } end
  end
  if k then stats[#stats + 1] = { "Gold", money(GetMoney and GetMoney() or 0) } end
  if #stats > 0 then spec.stats = stats end
  local lines = aheadLines(sel, known)
  if pl then table.insert(lines, 1, pl) end
  if #lines > 0 then spec.label, spec.lines = "Now", lines end
  return spec
end
function PP.actions()
  local sel, known = shown()
  if not sel or sel == LEARN then return nil end
  local list = {}
  local ahOpen = ahIsOpen()
  -- a step of the route, clicked: back
  if S().profStep and subOf(sel, known) == "route" and stepOf(sel, S().profStep) then
    return { { "Back to " .. sel, function() S().profStep = nil; RG.RefreshUINow() end, "The profession's own panel." } }
  end
  -- a part of the step, clicked: search for it, the arrow to its vendor, and back
  local key = S().profPart
  local p = key and partOf(sel, key)
  if p then
    local wp = p.wp or (p.focus and p.focus.wp)
    local kind = (p.focus and p.focus.kind) or p.kind
    local id = (p.focus and p.focus.id) or p.id
    if kind == "ah" and ahOpen and id and RG.AHSearchItem then list[#list + 1] = { "Search the AH", function() RG.AHSearchItem(id) end, "Search the Auction House for it." }
    elseif wp then list[#list + 1] = { kind == "ah" and "Arrow to the AH" or "Arrow", function() RG.ArrowTo(wp) end, "Point the arrow at " .. tostring(wp[4]) .. "." } end
    list[#list + 1] = { "Back to " .. sel, function() S().profPart = nil; RG.RefreshUINow() end, "The profession's own panel." }
    return list
  end
  -- the first errand of this profession: the main button
  for _, e in ipairs(RG.ProfErrands and RG.ProfErrands(sel) or {}) do
    if e.wp or (e.kind == "ah" and ahOpen) then
      local label = (e.kind == "ah" and ahOpen) and "Search the AH" or (e.kind == "ah" and "Arrow to the AH" or (e.verb .. ": arrow"))
      list[#list + 1] = { label, function() RG.ErrandGo(e) end, (RG.ErrandText(e)):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") }
      break
    end
  end
  if #list == 0 and known[sel] and RG.NearestAH and RG.PricesStale and RG.PricesStale() then
    local wp = RG.NearestAH()
    if wp then list[#list + 1] = { "Arrow to the AH", function() RG.ArrowTo(wp) end, "Check prices at " .. wp[4] .. "." } end
  end
  if known[sel] and (known[sel].rank or 0) < 300 then
    list[#list + 1] = { "Follow on the tracker", function() if RG.ProfPick then RG.ProfPick(sel) end; if RG.SetTrackerView then RG.SetTrackerView("prof"); RG.RefreshUI() end end, "The tracker's Professions view lists the same errands, in order." }
  end
  return list
end
