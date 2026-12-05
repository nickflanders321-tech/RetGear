-- Waypath+ Professions page (the main window's Professions): one profession at a time, picked in a row of tabs along
-- the top (each with its skill and a small bar), "Learn" last for the ones you haven't learned. Under the tabs: the
-- step you're on as a card, its parts in one table (the recipe and each material: what you have, what you need, what's
-- still to get, where and what it costs: the same parts the tracker lists), why that recipe, and the route to 300 as a
-- bar and a table. A maxed profession leads with what it's good for now (crafts worth making, upgrades, camp). The panel
-- on the right says what's left to spend and the stops in order; a click on a part shows that part there instead.
-- UI.lua's RENDER.prof, SHOWCASE.prof and ACTIONS.prof call these. (The user's picks of 2026-12-05: tabs over the page,
-- one table for the parts, no profession icon repeated down the page, the Bank Alt tab gone.)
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
local function withBank(id) return RG.MatCount and RG.MatCount(id) or bagsOnly(id) end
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
  s.profSel, s.profOpenNone, s.profPart = name, nil, nil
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
-- The tabs: one a profession, with its skill and a small bar under its name
-- ---------------------------------------------------------------------------
local function tabsRow(r, tabs, sel)
  local k = K()
  local T, sz = k.T, k.sz
  local c = RG.UICustomRow(r, "proftabs", "proftabs")
  local W = k.width() - 2 * k.padx
  local h = sz(50)
  local n = #tabs
  local tw = min(sz(150), floor(W / max(1, n)))
  local showIcon = tw >= sz(104)
  c.base = c.base or c:CreateTexture(nil, "BORDER")
  c.base:ClearAllPoints(); c.base:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 0, 0); c.base:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, 0); c.base:SetHeight(1)
  c.base:SetColorTexture(T.line[1], T.line[2], T.line[3], 1); c.base:Show()
  for i, t in ipairs(tabs) do
    local b = c.items[i]
    if not b then
      b = CreateFrame("Button", nil, c)
      b:RegisterForClicks("AnyUp")
      b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
      b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.04)
      b.under = b:CreateTexture(nil, "ARTWORK"); b.under:SetHeight(2); b.under:SetPoint("BOTTOMLEFT", 0, 0); b.under:SetPoint("BOTTOMRIGHT", 0, 0)
      b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
      b.name = b:CreateFontString(nil, "OVERLAY"); b.name:SetJustifyH("LEFT"); b.name:SetWordWrap(false)
      b.val = b:CreateFontString(nil, "OVERLAY"); b.val:SetJustifyH("LEFT"); b.val:SetWordWrap(false)
      b.barBg = b:CreateTexture(nil, "ARTWORK"); b.barBg:SetHeight(3)
      b.bar = b:CreateTexture(nil, "OVERLAY"); b.bar:SetHeight(3)
      b:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
      b:SetScript("OnEnter", function(self)
        if not self.tip then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      c.items[i] = b
    end
    local on = t.key == sel
    b:SetSize(tw - 2, h); b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", (i - 1) * tw, 0)
    if on then b.bg:SetColorTexture(T.pick[1], T.pick[2], T.pick[3], 1) else b.bg:SetColorTexture(0, 0, 0, 0) end
    b.under:SetColorTexture(T.gold[1], T.gold[2], T.gold[3], 1); b.under:SetShown(on)
    -- the name whole: the icon goes first when it doesn't fit beside it, then the name gets smaller (to 11)
    local x = sz(10)
    local fsz = sz(14)
    RG.UIFontHead(b.name, fsz)
    b.name:SetWidth(0); b.name:SetText(t.label)
    local nameW = b.name:GetStringWidth() or 0
    local withIcon = showIcon and t.icon and (x + sz(25) + nameW + sz(8) <= tw)
    if withIcon then
      b.icon:SetSize(sz(18), sz(18)); b.icon:ClearAllPoints(); b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", x, -sz(8))
      b.icon:SetTexture(t.icon); b.icon:SetDesaturated(not on and t.dim or false); b.icon:Show()
      x = x + sz(25)
    else b.icon:Hide() end
    while fsz > sz(11) and x + nameW + sz(6) > tw do
      fsz = fsz - 1; RG.UIFontHead(b.name, fsz); b.name:SetText(t.label); nameW = b.name:GetStringWidth() or 0
    end
    local nc = on and T.title or (t.dim and T.dim or T.ink)
    b.name:SetTextColor(nc[1], nc[2], nc[3], 1)
    b.name:ClearAllPoints(); b.name:SetPoint("TOPLEFT", b, "TOPLEFT", x, -sz(8)); b.name:SetWidth(tw - x - 2)
    k.font(b.val, k.FONT_NUM, sz(11))
    b.val:SetText(t.value or "")
    b.val:SetTextColor(T.dim[1], T.dim[2], T.dim[3], 1)
    b.val:ClearAllPoints(); b.val:SetPoint("TOPLEFT", b, "TOPLEFT", sz(10), -sz(28)); b.val:SetWidth(tw - sz(20))
    if t.frac then
      local bw = tw - sz(22)
      b.barBg:ClearAllPoints(); b.barBg:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", sz(10), sz(7)); b.barBg:SetWidth(bw)
      b.barBg:SetColorTexture(T.line[1], T.line[2], T.line[3], 1); b.barBg:Show()
      local col = t.frac >= 1 and T.green or T.gold
      b.bar:ClearAllPoints(); b.bar:SetPoint("LEFT", b.barBg, "LEFT", 0, 0); b.bar:SetWidth(max(1, bw * min(1, t.frac)))
      b.bar:SetColorTexture(col[1], col[2], col[3], 1); b.bar:Show()
    else b.barBg:Hide(); b.bar:Hide() end
    b.fn, b.tip = t.fn, t.tip
    b:Show()
  end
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
    tabs[#tabs + 1] = { key = LEARN, label = "Learn", value = GREY .. #notLearned .. " more|r", fn = function() pick(LEARN) end,
      tip = "The professions you haven't learned: where to learn each, and what it costs to 300." }
  end
  if #tabs > 0 then tabsRow(row(), tabs, sel) end
  if mains == 0 then
    local r = line(nil, WHITE .. "Pick two main professions|r", "Mining + Blacksmithing  ·  Herbalism + Alchemy  ·  Skinning + Leatherworking  ·  Tailoring + Enchanting", "", "", 136240, nil, nil, true)
    r.tip = "Two main professions, plus Cooking, Fishing and First Aid.\n\nLearn one at a trainer and it appears here on its own. Mining also pairs with Engineering. Two gathering professions make the most gold while leveling."
  end

  -- the parts of the step, as one table: what you have (bags and bank), what it takes, what's still to get, where, and
  -- what it costs. A part you have turns green and stays. A click shows the part in the panel; a right-click points
  -- the arrow at where to get it.
  local function partsTable(name, mk, sellBack)
    local s = S()
    local body = {}
    local ahOpen = ahIsOpen()
    for _, p in ipairs(mk.parts) do
      local pname = tostring(p.name)
      -- (a recipe learned from a trainer has the craft's own name: say it's the recipe)
      if p.recipe and not pname:find(":", 1, true) then pname = "Recipe: " .. pname end
      local bank = max(0, (p.have or 0) - (p.bags or 0))
      local have, toGet, where, cost
      if p.recipe then
        have = (p.state == "use" and (GREEN .. "in bags|r")) or (p.state == "bank" and (AMBER .. "in bank|r")) or (p.state == "have" and (GREEN .. "learned|r")) or (GREY .. "-|r")
      else
        local hc = (p.state == "have" and GREEN) or (p.state == "bank" and AMBER) or ((p.have or 0) > 0 and WHITE or GREY)
        have = hc .. (p.have or 0) .. "|r" .. (bank > 0 and (MUTE .. " (" .. bank .. " bank)|r") or "")
      end
      if p.state == "have" then toGet, where = GREEN .. "-|r", ""
      elseif p.state == "bank" then toGet, where = AMBER .. "-|r", AMBER .. "Take " .. (p.recipe and "it" or p.bank) .. " out of the bank|r"
      elseif p.state == "use" then toGet, where = GREEN .. "-|r", GREEN .. "Use it: it's in your bags|r"
      else
        toGet = AMBER .. (p.n or 1) .. "|r"
        if p.ways and p.way == "make" then
          local f = p.focus
          where = "|cff7dc98aMake|r" .. (f and (GREY .. "  ·  " .. tostring(f.verb) .. " " .. (f.n or "") .. " " .. tostring(f.name) .. "|r") or GREY .. "  ·  you have what it takes|r")
        elseif p.kind == "ah" or p.kind == "vendor" then
          -- (buying goes without saying: the place is enough)
          where = WHITE .. tostring(p.where or (p.kind == "ah" and "Auction House" or "a vendor")) .. "|r"
        else
          where = (p.verb and (((p.verb == "Learn") and AMBER or GOLD) .. p.verb .. "|r") or "") .. ((p.where and p.where ~= "") and (GREY .. "  ·  " .. p.where .. "|r") or "")
        end
        cost = (p.cost and p.cost > 0) and money(p.cost) or (p.unpriced and (GREY .. "no price|r")) or nil
      end
      local ink = p.state == "have" and GREEN or WHITE
      local key = partKey(p)
      -- the tooltip: the part as the tracker says it, and who else has some
      local tips = { pname }
      for _, pr in ipairs(RG.PartRows and RG.PartRows(p) or {}) do if pr.level and pr.level > 0 and pr.text then tips[#tips + 1] = pr.text .. ((pr.right and pr.right ~= "") and ("   " .. pr.right) or "") end end
      local alt = p.id and RG.AltStockText and RG.AltStockText(p.id)
      if alt then tips[#tips + 1] = GREY .. "Your other characters: " .. alt .. "|r" end
      tips[#tips + 1] = GREY .. "Click: its details in the panel." .. ((p.wp or (p.focus and p.focus.wp)) and "  Right-click: the arrow." or "") .. "|r"
      body[#body + 1] = { cells = { ink .. pname .. "|r", have, tostring(p.need or 1), toGet, where, cost or "" }, o = {
        icon = itemIcon(p.id), itemID = p.id, picked = s.profPart == key, tip = table.concat(tips, "\n"),
        fn = function()
          s.profPart = (s.profPart ~= key) and key or nil
          -- (at the Auction House a click searches for it too)
          if ahOpen and p.state == "get" and p.kind == "ah" and p.id and RG.AHSearchItem then RG.AHSearchItem(p.id) end
          RG.RefreshUINow()
        end,
        rightFn = function()
          local wp = p.wp or (p.focus and p.focus.wp)
          if wp and RG.ArrowTo then RG.ArrowTo(wp) end
        end } }
    end
    -- the total: what's left to buy, what the crafts sell back to a vendor, and what that leaves
    local spend = mk.toBuy or 0
    local bits = {}
    if (sellBack or 0) > 0 then bits[#bits + 1] = GREY .. "sells back |r" .. GREEN .. money(sellBack) .. "|r" end
    if (sellBack or 0) > 0 and spend > 0 then bits[#bits + 1] = GREY .. "costs you |r" .. WHITE .. money(max(0, spend - sellBack)) .. "|r" end
    n = fitTable(n, { false, true, true, true, false, true }, { "Part", "Have", "Need", "To get", "Where", "Cost" }, body, { give = 5, icon = true,
      total = { TOTAL .. "To buy|r" .. (#bits > 0 and ("     " .. table.concat(bits, GREY .. "  ·  |r")) or ""), spend > 0 and (TOTAL .. money(spend) .. "|r") or (GREEN .. "nothing|r"),
        "To buy: what's still to get for this step at the cheapest place for each (the Auction House or a vendor), the recipe included. What you have in your bags and bank isn't in it.\nSells back: what a vendor pays for what you make. Costs you: the difference." } })
  end

  -- why this recipe: the others that would do this stretch, and what each would cost (no icons: they're one profession)
  local function whyTable(name, st, craft)
    if not (st and craft and st.route and RG.ProfStepAlternatives) then return end
    local alts = RG.ProfStepAlternatives(name, st)
    if #alts <= 1 then return end
    local isOpen
    n, isOpen = k.fold(n, "profFold", name .. "#why", "Why " .. craft, false)
    if not isOpen then return end
    local grey = false
    for i = 1, min(4, #alts) do if alts[i].greyAt then grey = true end end
    local right = grey and { false, true, true, true, true } or { false, true, true, true }
    local headCells = { "Recipe", "Learn", "Crafts" }
    if grey then headCells[#headCells + 1] = "Greys at" end
    headCells[#headCells + 1] = "Cost to " .. st.to
    local body = {}
    for i = 1, min(4, #alts) do
      local a = alts[i]
      local buys = a.learn and a.learn.how ~= "known" and a.learn.how ~= "auto" and (a.learn.cost or 0) > 0
      local ink = a.picked and WHITE or GREY
      local cells = { ink .. a.name .. "|r" .. (a.picked and (GREEN .. "   your route|r") or ""), buys and (ink .. money(a.learn.cost) .. "|r") or (MUTE .. "known|r"), ink .. "~" .. a.crafts .. "|r" }
      if grey then cells[#cells + 1] = a.greyAt and (AMBER .. a.greyAt .. "|r") or (MUTE .. "-|r") end
      cells[#cells + 1] = (a.picked and TOTAL or GREY) .. money(a.cost) .. "|r"
      body[#body + 1] = { cells = cells, o = { picked = a.picked,
        tip = "What it would cost to go from " .. st.from .. " to " .. (a.greyAt or st.to) .. " with " .. a.name .. " alone: learning it, the materials, less what it sells back for." ..
          (a.picked and "\n\nYour route's pick: the cheapest over the whole way to 300, counting the steps after this one." or "") } }
    end
    n = fitTable(n, right, headCells, body, {})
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
            o = { picked = here, tip = tip .. "\n\nCosts you: what you buy less what a vendor pays back for what you make (green: a profit)." } }
          if cost then sumCost, sumBack, any = sumCost + cost, sumBack + (st.back or 0), true end
        else
          local what = (here and TOTAL or WHITE) .. tostring(st.gather or st.skin or (st.fish and st.fish) or "") .. "|r"
          local where = st.where or (st.gather and ((name == "Mining" and RG.ORE_ZONES or RG.HERB_ZONES or {})[st.gather])) or ""
          -- (Fishing's steps say how to fish there, from what level, and pin the spot)
          if st.lvl and st.fish then where = where .. "  ·  level " .. st.lvl .. "+" end
          local wp = st.fish and st.wp
          body[#body + 1] = { cells = { skill, what, GREY .. where .. "|r" }, o = { picked = here, fn = wp and function() RG.PinWaypoint(wp) end or nil,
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
  local function campRows(name, isOpenAtFirst)
    local list = {}
    for _, o in ipairs(RG.CAMP_OBJECTS or {}) do if o.prof == name then list[#list + 1] = o end end
    if name ~= "Cooking" and #list == 0 then return end
    local have = known[name] and known[name].rank or 0
    local un = 0
    for _, o in ipairs(list) do if have >= o.skill then un = un + 1 end end
    local isOpen
    n, isOpen = k.fold(n, "profFold", name .. "#camp", "Camp" .. (#list > 0 and ("  ·  " .. un .. " / " .. #list .. " unlocked") or ""), not isOpenAtFirst)
    if not isOpen then return end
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
  local function profitRows(name, isOpenAtFirst)
    if not (known[name] and RG.ProfitCrafts and RG.HasPrices and RG.HasPrices()) then return end
    local list, total = RG.ProfitCrafts(name, 5)
    if not list or #list == 0 then return end
    local isOpen
    n, isOpen = k.fold(n, "profFold", name .. "#profit", "Worth making  ·  " .. #list, not isOpenAtFirst)
    if not isOpen then return end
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
  local function smeltRows()
    if not (RG.SMELT and RG.HasPrices and RG.HasPrices()) then return end
    local list = {}
    for _, sm in ipairs(RG.SMELT) do
      local ore, bar = RG.Price(sm.ore), RG.Price(sm.bar)
      local barName = RG.ItemInfo(sm.bar)
      if ore and bar and barName and RG.ItemInfo(sm.ore) then list[#list + 1] = { sm = sm, ore = ore, bar = bar, name = barName } end
    end
    if #list == 0 then return end
    local isOpen
    n, isOpen = k.fold(n, "profFold", "Mining#smelt", "Smelt or sell  ·  " .. #list, true)
    if not isOpen then return end
    local body = {}
    for _, e in ipairs(list) do
      local better = e.bar > e.ore
      add(body, { WHITE .. e.name .. "|r", money(e.bar), money(e.ore), better and (GREEN .. "Smelt it|r") or (GOLD .. "Sell the ore|r") }, { icon = itemIcon(e.sm.bar), itemID = e.sm.bar })
    end
    n = fitTable(n, { false, true, true, true }, { "Bar", "A bar", "Its ore", "" }, body, { icon = true })
  end

  -- gear you can make that's an upgrade for you
  local function upgradeRows(name)
    if not (known[name] and (name == "Blacksmithing" or name == "Leatherworking" or name == "Tailoring" or name == "Engineering")) then return end
    local list = {}
    for _, g in ipairs(RG.GUIDE or {}) do
      local needs = (g.prof == name and g.sk) or (name == "Blacksmithing" and not g.prof and g.bs)
      if needs and g.id then list[#list + 1] = { g = g, needs = needs } end
    end
    if #list == 0 then return end
    local isOpen
    n, isOpen = k.fold(n, "profFold", name .. "#gear", "Upgrades you can make  ·  " .. #list, true)
    if not isOpen then return end
    local lvl = UnitLevel("player") or 1
    for _, x in ipairs(list) do
      local g, needs = x.g, x.needs
      local iname, link, quality = k.itemName(g.id)
      local can = known[name].rank >= needs
      local d = link and RG.GuideDelta and RG.GuideDelta(g)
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

  -- one profession
  local function body(name)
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
      line(nil, GREEN .. name .. " is maxed|r", GREY .. "Nothing left to level. What it's good for now is below.|r", "", "", P.icon, "green")
    else
      -- what to do before the step that isn't one of its parts (the next rank at the trainer)
      local mk = makeErrand(name)
      for _, e in ipairs(RG.ProfErrands and RG.ProfErrands(name) or {}) do
        if not e.step and not e.part then
          local first, second = RG.ErrandText(e)
          local r = row()
          k.setStep(r, "", first .. (second ~= "" and ("\n" .. GREY .. second .. "|r") or ""), false, function() RG.ErrandGo(e) end)
          r.tip = (e.kind == "ah" and ahOpen) and "Click: search the Auction House for it." or (e.wp and ("Click: point the arrow at " .. tostring(e.wp[4]) .. ".") or nil)
          if e.tip then r.tip = (r.tip and (r.tip .. "\n") or "") .. e.tip end
        end
      end
      -- the step: what to make (or gather), how many, to what skill
      local st = now and now.st
      if st and now.craft then
        local rec = RG.Recipe(now.craft)
        local made = rec and (rec.i or ((RG.RECIPES or {})[now.craft] or {}).i)
        local col = RG.ColourText and RG.ColourText(now.colour)
        local subBits = {}
        if col then subBits[#subBits + 1] = col end
        if now.canNow then subBits[#subBits + 1] = (now.canNow > 0 and WHITE or GREY) .. "you can make " .. now.canNow .. " now|r" end
        local left = now.leftWithMisses or now.left or 0
        local r = line(made and made > 0 and made or nil, "|cff7dc98aMake|r  " .. WHITE .. left .. " " .. now.craft .. "|r", table.concat(subBits, GREY .. "  ·  |r"),
          GOLD .. (st.route and "~" or "") .. left .. (left == 1 and " craft" or " crafts") .. "|r", GREY .. "skill " .. rank .. " → " .. st.to .. "|r", made and made > 0 and nil or P.icon, "gold")
        if st.mats then r.tip = now.craft .. "\n" .. st.mats .. (st.route and ("\n\nThe count already includes the crafts that won't give a point (the game's own chance for its colour" ..
          ((RG.WorkingOvertime and RG.WorkingOvertime() > 0) and (", and your Working Overtime " .. RG.WorkingOvertime() .. "/5: yellow and green crafts give a point " .. (4 * RG.WorkingOvertime()) .. "% more often") or "") .. ").") or "") end
        if mk and mk.parts and #mk.parts > 0 then
          local shop = RG.ProfShopping and RG.ProfShopping(name, "step")
          partsTable(name, mk, shop and shop.sellBack or 0)
        end
        whyTable(name, st, now.craft)
      elseif st then
        local what = st.gather and ((name == "Mining" and "Mine " or "Pick ") .. st.gather .. (st.also and (" and " .. st.also) or "")) or (st.skin and ("Skin " .. st.skin)) or (st.fish and ("Fish in " .. st.fish)) or name
        local sub = (st.gather and ((name == "Mining" and RG.ORE_ZONES or RG.HERB_ZONES or {})[st.gather])) or st.where or ""
        if st.skin and RG.SkinMaxLevel then sub = sub .. GREY .. "  ·  you can skin up to level " .. RG.SkinMaxLevel(rank) .. "|r" end
        line(nil, WHITE .. what .. "|r", sub or "", GOLD .. (st.to - rank) .. " points|r", GREY .. "skill " .. rank .. " → " .. st.to .. "|r", P.icon, "gold")
        placesTable(name, now)
        -- (Fishing: how to fish this stretch)
        if st.fish and st.text then note(GREY .. st.text .. "|r") end
      end
      -- a recipe that's gone grey for you
      if now and now.skippedGrey then note(GREY .. tostring(now.skippedGrey.craft) .. " has gone grey for you: on to this step.|r") end
    end
    -- a maxed one leads with what it's good for: crafts worth making, upgrades, its camp object
    if maxed then
      profitRows(name, true)
      upgradeRows(name)
      campRows(name, true)
      if (name == "Fishing" or name == "Cooking") and k.fishBody then n = k.fishBody(n, name) end
      if name == "Mining" then smeltRows() end
      return
    end
    -- the route and the shopping list
    local plan = RG.ProfPlan(P)
    local steps = 0
    for _, st in ipairs(plan) do if not st.train and st.to > rank then steps = steps + 1 end end
    local isOpen
    if steps > 0 or not kk then
      n, isOpen = k.fold(n, "profFold", name .. "#route", "Route to 300  ·  " .. steps .. (steps == 1 and " step" or " steps"), false)
      if isOpen then routeTable(name, P, kk and rank or 0, now and now.st) end
    end
    if kk and RG.ProfShopping and RG.CRAFTING_PROFS and RG.CRAFTING_PROFS[name] then
      local shop = RG.ProfShopping(name, "all")
      if shop and (#shop.list > 0 or #(shop.learn or {}) > 0) then
        local toBuy = 0
        for _, e in ipairs(shop.list) do if e.short > 0 and not e.gather then toBuy = toBuy + 1 end end
        n, isOpen = k.fold(n, "profFold", name .. "#shop", "Shopping list to 300  ·  " .. toBuy .. " to buy", true)
        if isOpen then shopTable(shop, ahOpen) end
      end
    end
    -- Fishing and Cooking: the fishing guide, and the fish that level Cooking (UI.lua draws them)
    if (name == "Fishing" or name == "Cooking") and k.fishBody then n = k.fishBody(n, name) end
    profitRows(name, false)
    if name == "Mining" and kk then smeltRows() end
    upgradeRows(name)
    campRows(name, false)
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
    body(sel)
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
  -- a part of the step, clicked
  local key = S().profPart
  if key then
    local p, mk = partOf(sel, key)
    if p then return partPanel(sel, p, mk) end
    S().profPart = nil
  end
  local P, k = RG.PROFESSIONS[sel], known[sel]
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
  local lines = {}
  if pl then lines[#lines + 1] = pl end
  -- the next rank, and where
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
  if #lines > 0 then spec.label, spec.lines = "Now", lines end
  -- the stops, in order: what the tracker follows (a click points the arrow, or searches at the Auction House)
  local stops = {}
  for _, e in ipairs(RG.ProfErrands and RG.ProfErrands(sel) or {}) do
    local first = RG.ErrandText(e)
    -- (the Auction House's town goes without saying: the arrow finds the nearest)
    if e.kind == "ah" then first = first:gsub("Auction House, [^|]*", "Auction House") end
    stops[#stops + 1] = { text = GREY .. e.n .. ".|r  " .. first, right = (e.cost and e.cost > 0) and money(e.cost) or nil, dot = e.step and "disc" or "ring", dotDim = not e.step,
      fn = function() RG.ErrandGo(e) end, tip = (e.wp and ("Click: point the arrow at " .. tostring(e.wp[4]) .. ".") or nil) }
  end
  if #stops > 0 then spec.label2, spec.lines2 = "Stops", stops end
  return spec
end
function PP.actions()
  local sel, known = shown()
  if not sel or sel == LEARN then return nil end
  local list = {}
  local ahOpen = ahIsOpen()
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
