-- Waypath+ Reputation: the section's three pages (Reputation.lua has what they read). The user's pick of 2026-12-29,
-- the "Waypath+ Reputation page" canvas: a section of its own in the rail;
--   All Reputations: a line a faction with its standing and a bar; the panel says what each standing gives you (and, for
--     the supply faction, how to earn it).
--   Writs: the Craftsman's Writs you haven't done, by who takes them, the best stop first (a stop's cost counts the
--     writ's Auction House price too); the picked stop opens to its writs, and the panel is its shopping list.
--   Waylaid Crates: the crates by what a Merchant's Favor costs (the user: no cost per reputation), the ones you carry
--     first; the panel is the cheapest way to fill the picked one and what favor buys.
local _, RG = ...
local P = {}
RG.RepPage = P
local floor, ceil, min, max = math.floor, math.ceil, math.min, math.max

local function K() return RG.UIKit end
local function S() return RG.UIState end
local function sz(n) return K().sz(n) end
local function T() return K().T end
local function R() return RG.Rep end
local function refresh() if RG.RefreshUINow then RG.RefreshUINow() end end
local DOT = "  \194\183  "
local CRATE_ICON = "Interface\\Icons\\INV_Crate_03"
local REP_ICON = "Interface\\Icons\\INV_Misc_Note_02"
local WRIT_ICON = "Interface\\Icons\\INV_Scroll_03"

local function hex(col) return string.format("|cff%02x%02x%02x", floor(col[1] * 255 + 0.5), floor(col[2] * 255 + 0.5), floor(col[3] * 255 + 0.5)) end
local function comma(n)
  local s, neg = tostring(floor(math.abs(n) + 0.5)), n < 0
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
  return (neg and "-" or "") .. out
end
local function money(c) return c and RG.MoneyShort(c) or "?" end

-- ---------------------------------------------------------------------------
-- Small pieces (as CharBoard.lua's)
-- ---------------------------------------------------------------------------
local function tex(c, key, layer)
  local t = c[key]
  if not t then t = c:CreateTexture(nil, layer or "ARTWORK"); c[key] = t end
  t:Show()
  return t
end
local function fs(c, key)
  local f = c[key]
  if not f then f = c:CreateFontString(nil, "OVERLAY"); c[key] = f end
  f:SetJustifyH("LEFT")
  f:SetWordWrap(false)
  f:Show()
  return f
end
local function color(f, col) f:SetTextColor(col[1], col[2], col[3], 1) end
local function semi(f, size) if RG.UIFontSemi then RG.UIFontSemi(f, size) else RG.UIFont(f, size) end end
local function tipEnter(self)
  if not self.tipFn then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  self.tipFn(GameTooltip)
  GameTooltip:Show()
end
local function tipLeave() GameTooltip:Hide() end
local function pooled(c, pool, i)
  c[pool] = c[pool] or {}
  local b = c[pool][i]
  if not b then
    b = CreateFrame("Button", nil, c)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.04)
    b:RegisterForClicks("AnyUp")
    b:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
    b:SetScript("OnEnter", tipEnter); b:SetScript("OnLeave", tipLeave)
    c[pool][i] = b
  end
  b:Show()
  return b
end
local function hidePool(c, pool, from) for i = from, #(c[pool] or {}) do c[pool][i]:Hide() end end
local function hideKeys(c, ...) for i = 1, select("#", ...) do local x = c[select(i, ...)]; if x then x:Hide() end end end
local function icon(c, key, texture, x, y, size)
  local e = tex(c, key .. "Edge", "ARTWORK")
  local edge = T().edge
  e:SetColorTexture(edge[1], edge[2], edge[3], 1)
  e:ClearAllPoints(); e:SetPoint("TOPLEFT", c, "TOPLEFT", x, -y); e:SetSize(size, size)
  local i = tex(c, key, "OVERLAY")
  i:SetTexture(texture or 134400); i:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  i:ClearAllPoints(); i:SetPoint("TOPLEFT", e, "TOPLEFT", 1, -1); i:SetPoint("BOTTOMRIGHT", e, "BOTTOMRIGHT", -1, 1)
  return i
end
-- a line of text in a row: its left (or, justified right, its right) edge at x, centred on y from the row's top
local function put(c, key, text, x, y, w, size, col, just, head)
  if not x then if c[key] then c[key]:Hide() end return end
  local f = fs(c, key)
  if head == "head" then RG.UIFontHead(f, size) elseif head == "semi" then semi(f, size) else RG.UIFont(f, size) end
  color(f, col); f:SetJustifyH(just or "LEFT")
  f:SetWidth(max(1, w)); f:SetText(text or "")
  f:ClearAllPoints()
  if just == "RIGHT" then f:SetPoint("RIGHT", c, "TOPLEFT", x, -y) else f:SetPoint("LEFT", c, "TOPLEFT", x, -y) end
  return f
end
-- the picked row's ground, its gold mark at the left and the hairline under every row
local function ground(c, W, h, on)
  local k, t = K(), T()
  local bg = tex(c, "bg", "BACKGROUND")
  bg:SetColorTexture(t.pick[1], t.pick[2], t.pick[3], 1); bg:ClearAllPoints(); bg:SetPoint("TOPLEFT"); bg:SetSize(W, h); bg:SetShown(on)
  local mark = tex(c, "mark", "ARTWORK")
  mark:SetColorTexture(t.gold[1], t.gold[2], t.gold[3], 1); mark:ClearAllPoints()
  mark:SetPoint("TOPLEFT", c, "TOPLEFT", -max(0, (k.padx or 0) - 4), 0); mark:SetSize(2, h); mark:SetShown(on)
  local rule = tex(c, "rule", "BORDER")
  rule:SetColorTexture(t.line[1], t.line[2], t.line[3], 1); rule:ClearAllPoints(); rule:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -(h - 1)); rule:SetSize(W, 1)
end
local function bar(c, key, x, y, w, h, frac, col)
  local t = T()
  local track, fill = tex(c, key .. "Track", "ARTWORK"), tex(c, key .. "Fill", "OVERLAY")
  track:SetColorTexture(t.line[1], t.line[2], t.line[3], 1); track:ClearAllPoints(); track:SetPoint("TOPLEFT", c, "TOPLEFT", x, -y); track:SetSize(w, h)
  local fw = floor(w * max(0, min(1, frac)) + 0.5)
  fill:SetColorTexture(col[1], col[2], col[3], 1); fill:ClearAllPoints(); fill:SetPoint("TOPLEFT", track, "TOPLEFT", 0, 0)
  fill:SetSize(max(1, fw), h); fill:SetShown(fw > 0)
end
local function start(n, key)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, key, "custom")
  return n, r, c, k.width() - 2 * (k.padx or 0), T()
end

-- a few words in place of a list
local function message(n, title, sub)
  local r, c, W, t
  n, r, c, W, t = start(n, "repmsg")
  local tl = fs(c, "title")
  RG.UIFontHead(tl, sz(15)); color(tl, t.ink); tl:SetWidth(W); tl:SetText(title)
  tl:ClearAllPoints(); tl:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -sz(14))
  local sb = fs(c, "sub")
  RG.UIFont(sb, sz(12)); color(sb, t.dim); sb:SetWordWrap(true); sb:SetText(sub or "")
  local sh = ceil(K().fitText(sb, W))
  sb:ClearAllPoints(); sb:SetPoint("TOPLEFT", tl, "BOTTOMLEFT", 0, -sz(6))
  c.line = { key = "repmsg", title = title, sub = sub }
  r.h = sz(14) + sz(18) + sz(6) + sh + sz(14)
  r:Show()
  return n
end

-- the line over a list: its label, a bar when there's something to fill, and a figure at the right
local function topRow(n, label, frac, right, rightCol)
  local r, c, W, t
  n, r, c, W, t = start(n, "reptop")
  local h = sz(34)
  local lb = fs(c, "label")
  RG.UIFontLabel(lb, sz(10.5)); color(lb, t.gold); lb:SetWidth(0); lb:SetText(label:upper())
  lb:ClearAllPoints(); lb:SetPoint("LEFT", c, "TOPLEFT", 0, -floor(h / 2))
  local lw = ceil(lb:GetStringWidth() or 80)
  local rt = fs(c, "right")
  RG.UIFont(rt, sz(12)); color(rt, rightCol or t.dim); rt:SetJustifyH("RIGHT"); rt:SetWidth(0); rt:SetText(right or "")
  local rw = ceil(rt:GetStringWidth() or 0)
  rt:SetWidth(rw + 2); rt:ClearAllPoints(); rt:SetPoint("RIGHT", c, "TOPLEFT", W, -floor(h / 2))
  local bw = W - lw - rw - sz(28)
  if frac and bw > sz(40) then bar(c, "bar", lw + sz(14), floor(h / 2) - 2, bw, 4, frac, t.gold)
  else hideKeys(c, "barTrack", "barFill") end
  c.line = { key = "reptop", title = label, right = right }
  r.h = h
  r:Show()
  return n
end

-- the columns' names over a list: { { name, right edge } ... } after the first, which starts at the left
local function colsRow(n, first, cols)
  local r, c, W, t
  n, r, c, W, t = start(n, "repcols")
  local h = sz(20)
  local firstW = W
  for i = 1, 4 do if cols[i] and cols[i][2] then firstW = min(firstW, cols[i][2] - (i == 1 and sz(92) or sz(58))) end end
  put(c, "c0", first, firstW >= sz(40) and 0 or nil, floor(h / 2), firstW, sz(10.5), t.mute)
  for i = 1, 4 do
    local col = cols[i]
    if col and col[2] then put(c, "c" .. i, col[1], col[2], floor(h / 2), i == 1 and sz(88) or sz(54), sz(10.5), t.mute, "RIGHT")
    else hideKeys(c, "c" .. i) end
  end
  c.line = { key = "repcols", title = first }
  r.h = h
  r:Show()
  return n
end

-- ---------------------------------------------------------------------------
-- Writs
-- ---------------------------------------------------------------------------
-- the right edges of the list's figures, from the right: per 100 reputation, cost, reputation, and the pips' left
-- (a narrow list keeps the name and what 100 reputation costs: the cost and the reputation go first, then the dots)
local function writCols(W)
  local per = W
  if W < sz(300) then return per, nil, nil, nil end
  if W < sz(440) then return per, nil, nil, per - sz(92) end
  local cost = per - sz(92)
  local rep = cost - sz(84)
  local pips = rep - sz(58)
  return per, cost, rep, pips
end
local function pickStop(key) S().repStop = key; refresh() end
local stopNow
local writLine   -- (a stop's writs, drawn inside its row: below)
local function stopRow(n, s, on, best)
  local r, c, W, t
  n, r, c, W, t = start(n, "repstop")
  local head = sz(36)
  local mid = floor(head / 2)
  -- (the picked stop opens to its writs, in the same box)
  local h = head + (on and (#s.writs * sz(26) + sz(6)) or 0)
  ground(c, W, h, on)
  local per, cost, rep, pips = writCols(W)
  -- a dot a writ of this stop: filled for one still to do, hollow for one done (or for a later level)
  local psz, gap = sz(8), sz(4)
  local nP = #s.writs
  local px = pips and (pips - (nP * psz + (nP - 1) * gap)) or (per - sz(92))
  if not pips then nP = 0 end
  local leftSet = {}
  for _, w in ipairs(s.left) do leftSet[w] = true end
  c.pip = c.pip or {}
  for i = 1, max(nP, #c.pip) do
    local d = c.pip[i]
    if i > nP then if d then d:Hide() end
    else
      if not d then d = c:CreateTexture(nil, "ARTWORK"); c.pip[i] = d end
      d:SetTexture("Interface\\AddOns\\Waypath\\Media\\" .. (leftSet[s.writs[i]] and "Disc" or "Ring"))
      d:SetVertexColor(t.gold[1], t.gold[2], t.gold[3], leftSet[s.writs[i]] and 1 or 0.6)
      d:SetSize(psz, psz); d:ClearAllPoints(); d:SetPoint("LEFT", c, "TOPLEFT", px + (i - 1) * (psz + gap), -mid); d:Show()
    end
  end
  local nameW = max(sz(60), px - sz(10))
  local nm = fs(c, "name")
  RG.UIFontHead(nm, sz(14)); color(nm, on and t.title or t.ink); nm:SetWidth(0); nm:SetText(s.npc)
  local nw = min(ceil(nm:GetStringWidth() or 0) + 2, nameW)
  nm:SetWidth(nw); nm:ClearAllPoints(); nm:SetPoint("LEFT", c, "TOPLEFT", 0, -mid)
  local zn = fs(c, "zone")
  RG.UIFont(zn, sz(12)); color(zn, t.dim)
  if nameW - nw > sz(50) and s.zone ~= "" then
    zn:SetWidth(nameW - nw - sz(4)); zn:SetText(DOT .. s.zone); zn:ClearAllPoints(); zn:SetPoint("LEFT", nm, "RIGHT", 0, 0)
  else zn:Hide() end
  local col = best and t.green or t.ink
  put(c, "rep", comma(s.rep), rep, mid, sz(54), sz(12), col, "RIGHT", best and "semi" or nil)
  put(c, "cost", money(s.cost), cost, mid, sz(80), sz(12), s.cost and col or t.mute, "RIGHT", best and "semi" or nil)
  put(c, "per", money(s.per), per, mid, sz(88), sz(12), s.per and col or t.mute, "RIGHT", best and "semi" or nil)
  local b = pooled(c, "hit", 1)
  b:ClearAllPoints(); b:SetPoint("TOPLEFT"); b:SetSize(W, head)
  b.fn = function() pickStop(s.key) end
  b.tipFn = (not s.cost) and function(tt)
    tt:SetText("A price is missing", 1, 1, 1)
    tt:AddLine("Prices come from your Auction House scans.", 0.69, 0.62, 0.48, true)
  end or nil
  local shown = 0
  if on then for i, w in ipairs(s.writs) do writLine(c, i, w, head + (i - 1) * sz(26), W); shown = i end end
  for i = shown + 1, #(c.wl or {}) do c.wl[i]:Hide() end
  c.line = { key = "repstop", title = s.npc, sub = s.zone, right = money(s.per) }
  r.h = h
  r:Show()
  return n
end
-- one of the picked stop's writs, a line inside the stop's row: the item, its profession, the writ and the item's price
function writLine(c, i, w, y, W)
  local t = T()
  c.wl = c.wl or {}
  local f = c.wl[i]
  if not f then f = CreateFrame("Frame", nil, c); c.wl[i] = f end
  local h = sz(26)
  local mid = floor(h / 2)
  f:ClearAllPoints(); f:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -y); f:SetSize(W, h); f:Show()
  local isz = sz(18)
  local ic = icon(f, "ic", (w.iid and RG.ItemIcon and RG.ItemIcon(w.iid)) or WRIT_ICON, sz(22), floor((h - isz) / 2), isz)
  ic:SetDesaturated(w.done and true or false)
  local itemR = W - sz(8)
  local writR = W >= sz(440) and (W - sz(112)) or nil
  local nameX = sz(22) + isz + sz(8)
  local GREEN, DIM = hex(t.green), hex(t.dim)
  local name = (w.count > 1 and (w.count .. " ") or "") .. w.item
  local sub = w.prof and (DIM .. DOT .. w.prof .. "|r") or ""
  put(f, "name", name .. sub, nameX, mid, max(sz(20), (writR and (writR - sz(110)) or (itemR - sz(104))) - nameX), sz(12), w.done and t.mute or t.ink)
  local wt, it
  if w.done then wt, it = "", GREEN .. "done|r"
  else
    wt = w.hasWrit and (GREEN .. "writ ready|r") or ("writ " .. money(w.writCost))
    it = w.hasItem and (GREEN .. "item ready|r") or (w.make and (GREEN .. "make " .. money(w.itemCost) .. "|r")) or ("item " .. money(w.itemCost))
  end
  put(f, "writ", wt, writR, mid, sz(106), sz(11.5), t.dim, "RIGHT")
  put(f, "item", it, itemR, mid, sz(100), sz(11.5), t.dim, "RIGHT")
  -- (the item's tooltip on its icon alone, as on the Gear tabs)
  local b = pooled(f, "hit", 1)
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", f, "TOPLEFT", sz(22), 0); b:SetSize(isz + sz(4), h)
  b.fn = nil
  b.tipFn = w.iid and function(tt)
    if not pcall(tt.SetItemByID, tt, w.iid) then tt:SetText(w.item, 1, 1, 1) end
  end or nil
  return h
end

function P.renderWrits()
  local k, t = K(), T()
  local n = 0
  local list, nDone, nAll, later = R().stops()
  if nAll == 0 then return message(n, "No writs", "No Craftsman's Writ data here.") end
  n = topRow(n, "Best stops first", nDone / nAll, nDone .. " of " .. nAll .. " done")
  local W = k.width() - 2 * (k.padx or 0)
  local per, cost, rep, pips = writCols(W)
  n = colsRow(n, "Hand in to", { { "Per 100 rep", per }, { "Cost", cost }, { "Rep", rep }, { "Writs", pips } })
  -- the stop picked: yours while it's still on the list, else the best
  local key = S().repStop
  local on
  for _, s in ipairs(list) do if s.key == key then on = s end end
  for _, s in ipairs(later) do if s.key == key then on = s end end
  on = on or list[1] or later[1]
  stopNow = on
  if #list == 0 and #later == 0 then n = message(n, "Every writ is done", "Nothing left to hand in.") end
  for i, s in ipairs(list) do
    n = stopRow(n, s, s == on, i <= 3 and s.per ~= nil)
  end
  if #later > 0 then
    local open
    n, open = k.fold(n, "repFold", "later", "At a later level" .. DOT .. #later, true)
    if open then
      for _, s in ipairs(later) do
        -- (none of it can be done yet: its figures are the writs waiting)
        local v = { key = s.key, npc = s.npc, map = s.map, x = s.x, y = s.y, zone = s.zone, writs = s.writs, left = {}, rep = 0, cost = 0 }
        for _, w in ipairs(s.wait) do v.rep = v.rep + w.rep; if v.cost and w.cost then v.cost = v.cost + w.cost else v.cost = nil end end
        v.per = v.cost and floor(v.cost * 100 / max(1, v.rep) + 0.5) or nil
        n = stopRow(n, v, s == on, false)
      end
    end
  end
  return n
end

local function stopPicked()
  if not stopNow then
    local list, _, _, later = R().stops()
    local key = S().repStop
    for _, s in ipairs(list) do if s.key == key then stopNow = s end end
    stopNow = stopNow or list[1] or later[1]
  end
  return stopNow
end
-- the writs of a stop to do now (or, for a stop of a later level, the ones waiting)
local function stopWrits(s) return (#s.left > 0 and s.left) or s.wait or {} end

function P.panelWrits()
  local s = stopPicked()
  if not s then return { icon = WRIT_ICON, title = "Craftsman's Writs", sub = "Every writ is done" } end
  local t = T()
  local GREEN, DIM = hex(t.green), hex(t.dim)
  local todo = stopWrits(s)
  local spec = { icon = WRIT_ICON, title = s.npc, sub = s.zone .. DOT .. string.format("%.1f, %.1f", s.x, s.y) }
  local rep, cost = 0, 0
  for _, w in ipairs(todo) do rep = rep + w.rep; if cost and w.cost then cost = cost + w.cost else cost = nil end end
  spec.stats = { { "Reputation", "+" .. comma(rep) }, { "Costs", money(cost) } }
  if todo[1] and todo[1].level > ((UnitLevel and UnitLevel("player")) or 60) then spec.badge = { text = "From level " .. todo[1].level, color = t.dim } end
  local lines = {}
  local buy, buyCost, ready = 0, 0, 0
  for _, w in ipairs(todo) do
    local right = w.hasItem and (GREEN .. "in your bags|r") or (w.make and (GREEN .. "make it" .. DOT .. money(w.itemCost) .. "|r")) or money(w.itemCost)
    lines[#lines + 1] = { icon = (w.iid and RG.ItemIcon and RG.ItemIcon(w.iid)) or WRIT_ICON, text = (w.count > 1 and (w.count .. " ") or "") .. w.item, right = right,
      fn = (w.iid and not w.hasItem and RG.AHSearchItem) and function() RG.AHSearchItem(w.iid) end or nil,
      tip = (w.iid and not w.hasItem) and "Click at the Auction House to search for it." or nil }
    if w.hasWrit then ready = ready + 1 else buy = buy + 1; buyCost = buyCost and w.writCost and (buyCost + w.writCost) or nil end
  end
  spec.label, spec.lines = "Items to hand in", lines
  lines[#lines + 1] = { head = "Writs" }
  if buy > 0 then lines[#lines + 1] = { text = buy .. " to buy", right = money(buyCost) } end
  if ready > 0 then lines[#lines + 1] = { text = ready .. " in your bags", right = GREEN .. "ready|r" } end
  -- the other stops in the same zone
  local near = {}
  for _, o in ipairs((R().stops())) do if o ~= s and o.key ~= s.key and o.zone == s.zone and s.zone ~= "" then near[#near + 1] = o end end
  if #near > 0 then
    lines[#lines + 1] = { head = "On the same trip" }
    for i = 1, min(3, #near) do
      local o = near[i]
      lines[#lines + 1] = { text = o.npc, right = GREEN .. #o.left .. (#o.left == 1 and " writ" or " writs") .. "|r", fn = function() pickStop(o.key) end, tip = "Show this stop." }
    end
  end
  return spec
end

-- what's still to buy for a stop, said in chat with what each costs
local function shoppingWrits(s)
  local any = false
  for _, w in ipairs(stopWrits(s)) do
    if not w.hasWrit then any = true; RG.Print("Writ: " .. (RG.ItemName(w.writ) or ("Craftsman's Writ: " .. w.item)) .. DOT .. money(w.writCost)) end
    if not w.hasItem then
      any = true
      RG.Print((w.make and "Make: " or "Buy: ") .. (w.count > 1 and (w.count .. " ") or "") .. w.item .. DOT .. money(w.itemCost))
    end
  end
  if not any then RG.Print("You have everything for " .. s.npc .. ".") end
end
function P.actionsWrits()
  local s = stopPicked()
  if not s then return nil end
  local wp = { s.map, s.x, s.y, s.npc }
  return {
    { "Guide Me", function() RG.Follow(wp) end, "A map pin and the arrow to " .. s.npc .. "." },
    { "Shopping List", function() shoppingWrits(s) end, "Says in chat what's still to buy for this stop." },
  }
end

-- ---------------------------------------------------------------------------
-- Waylaid Crates
-- ---------------------------------------------------------------------------
-- (a narrow list keeps the name, the favor and what a favor costs: the fill and the crate's price go first)
local function crateCols(W)
  local per = W
  if W < sz(300) then return per, nil, nil, nil end
  local favor = per - sz(92)
  if W < sz(480) then return per, favor, nil, nil end
  local crate = favor - sz(56)
  local fill = crate - sz(84)
  return per, favor, crate, fill
end
local function pickCrate(id) S().repCrate = id; refresh() end
local crateNow
local function crateRow(n, e, on, best)
  local r, c, W, t
  n, r, c, W, t = start(n, "repcrate")
  local h = sz(42)
  local mid = floor(h / 2)
  ground(c, W, h, on)
  local per, favor, crate, fill = crateCols(W)
  local isz = sz(28)
  icon(c, "ic", (RG.ItemIcon and RG.ItemIcon(e.id)) or CRATE_ICON, 0, floor((h - isz) / 2), isz)
  local nx = isz + sz(10)
  local nameW = max(sz(20), ((fill and (fill - sz(84))) or (favor and (favor - sz(56))) or (per - sz(92))) - nx)
  put(c, "name", e.name, nx, sz(13), nameW, sz(14), on and t.title or t.ink, "LEFT", "head")
  local o = e.opts[1]
  local GREEN, DIM = hex(t.green), hex(t.dim)
  local sub = ""
  if o then sub = o.count .. " " .. o.name .. DOT .. ((o.have >= o.count) and GREEN or DIM) .. "have " .. min(o.have, o.count) .. "|r" end
  put(c, "sub", sub, nx, sz(29), nameW, sz(11.5), t.dim)
  local col = best and t.green or t.ink
  local style = best and "semi" or nil
  put(c, "fill", e.fill == 0 and (GREEN .. "ready|r") or money(e.fill), fill, mid, sz(80), sz(12), e.fill and col or t.mute, "RIGHT", style)
  put(c, "crate", e.have > 0 and (GREEN .. "yours|r") or money(e.crate), crate, mid, sz(80), sz(12), e.crate and col or t.mute, "RIGHT", style)
  put(c, "favor", tostring(e.favor), favor, mid, sz(50), sz(12), col, "RIGHT", style)
  put(c, "per", e.per == 0 and "free" or money(e.per), per, mid, sz(88), sz(12), e.per and col or t.mute, "RIGHT", style)
  local b = pooled(c, "hit", 1)
  b:ClearAllPoints(); b:SetPoint("TOPLEFT"); b:SetSize(W, h)
  b.fn = function() pickCrate(e.id) end
  b.tipFn = (not e.per) and function(tt)
    tt:SetText("A price is missing", 1, 1, 1)
    tt:AddLine("Prices come from your Auction House scans.", 0.69, 0.62, 0.48, true)
  end or nil
  c.line = { key = "repcrate", title = e.name, sub = o and (o.count .. " " .. o.name) or "", right = money(e.per) }
  r.h = h
  r:Show()
  return n
end

function P.renderCrates()
  local k, t = K(), T()
  local n = 0
  local mine, others, later = R().crates()
  if #mine + #others + #later == 0 then return message(n, "No crates", "No Waylaid Crate data here.") end
  local fav = R().favor()
  n = topRow(n, "Cheapest favor first", nil, fav and ("Merchant's Favor" .. DOT .. hex(t.title) .. comma(fav) .. "|r") or "")
  local W = k.width() - 2 * (k.padx or 0)
  local per, favor, crate, fill = crateCols(W)
  n = colsRow(n, "Crate and its cheapest fill", { { "Per favor", per }, { "Favor", favor }, { "Crate", crate }, { "Fill", fill } })
  local id = S().repCrate
  local on
  for _, l in ipairs({ mine, others, later }) do for _, e in ipairs(l) do if e.id == id then on = e end end end
  on = on or mine[1] or others[1] or later[1]
  crateNow = on
  if #mine > 0 then
    n = n + 1; k.setHeader(k.getRow(n), "In your bags" .. DOT .. #mine)
    for _, e in ipairs(mine) do n = crateRow(n, e, e == on, e.per ~= nil) end
  end
  if #others > 0 then
    n = n + 1; k.setHeader(k.getRow(n), "On the Auction House")
    for i, e in ipairs(others) do n = crateRow(n, e, e == on, i <= 3 and e.per ~= nil) end
  end
  if #later > 0 then
    local open
    n, open = k.fold(n, "repFold", "cratesLater", "At a later level" .. DOT .. #later, true)
    if open then for _, e in ipairs(later) do n = crateRow(n, e, e == on, false) end end
  end
  return n
end

local function cratePicked()
  if not crateNow then
    local mine, others, later = R().crates()
    local id = S().repCrate
    for _, l in ipairs({ mine, others, later }) do for _, e in ipairs(l) do if e.id == id then crateNow = e end end end
    crateNow = crateNow or mine[1] or others[1] or later[1]
  end
  return crateNow
end

function P.panelCrates()
  local e = cratePicked()
  if not e then return nil end
  local t = T()
  local GREEN, DIM = hex(t.green), hex(t.dim)
  local sup = R().supply()
  local spec = { icon = (RG.ItemIcon and RG.ItemIcon(e.id)) or CRATE_ICON, title = e.name, sub = "Hand in to " .. sup.camp[4] .. DOT .. sup.zone }
  spec.stats = { { "Favor", "+" .. e.favor }, { "With a receipt", "+" .. R().RECEIPT_REP .. " rep" } }
  if e.level > ((UnitLevel and UnitLevel("player")) or 60) then spec.badge = { text = "From level " .. e.level, color = t.dim } end
  local lines = {}
  for i, o in ipairs(e.opts) do
    local had = min(o.have, o.count)
    local sub = o.need == 0 and (GREEN .. "you have enough|r") or (DIM .. "have " .. had .. DOT .. o.need .. " to buy|r")
    lines[#lines + 1] = { card = true, sel = i == 1, icon = (RG.ItemIcon and RG.ItemIcon(o.id)) or 134400, itemID = o.id,
      text = o.count .. " " .. o.name .. "\n" .. sub, right = o.need == 0 and "" or money(o.cost),
      fn = (o.need > 0 and RG.AHSearchItem) and function() RG.AHSearchItem(o.id) end or nil,
      tip = o.need > 0 and "Click at the Auction House to search for it." or nil }
  end
  spec.label, spec.lines = "Any one of these fills it", lines
  -- what favor buys: the ones your standing allows first
  local fav = R().favor()
  local value = RG.TierStanding and RG.TierStanding(sup.id) or 0
  local at = R().standing(value)
  lines[#lines + 1] = { head = "What favor buys" }
  for _, rw in ipairs(R().FAVOR_REWARDS) do
    local locked = rw[3] and at < rw[3]
    local right
    if locked then right = DIM .. "at " .. R().STAND[rw[3]][2] .. "|r"
    elseif fav then right = (fav >= rw[2] and GREEN or DIM) .. comma(min(fav, rw[2])) .. " / " .. comma(rw[2]) .. "|r"
    else right = DIM .. comma(rw[2]) .. "|r" end
    lines[#lines + 1] = { part = true, done = (not locked) and fav ~= nil and fav >= rw[2], text = (locked and DIM or "") .. rw[1] .. (locked and "|r" or ""), right = right,
      bar = (fav and not locked) and { fav, rw[2] } or nil, gap = 5 }
  end
  return spec
end

local function shoppingCrate(e)
  local o = e.opts[1]
  local any = false
  if e.have == 0 then any = true; RG.Print("Crate: " .. e.name .. DOT .. money(e.crate)) end
  if o and o.need > 0 then any = true; RG.Print("Buy: " .. o.need .. " " .. o.name .. DOT .. money(o.cost)) end
  if not any then RG.Print("You have everything for " .. e.name .. ".") end
end
function P.actionsCrates()
  local e = cratePicked()
  if not e then return nil end
  local sup = R().supply()
  return {
    { "Guide Me", function() RG.Follow(sup.camp) end, "A map pin and the arrow to " .. sup.camp[4] .. ", who takes the crates." },
    { "Shopping List", function() shoppingCrate(e) end, "Says in chat what's still to buy for this crate." },
  }
end

-- ---------------------------------------------------------------------------
-- All Reputations
-- ---------------------------------------------------------------------------
local function standCol(at)
  local t = T()
  if at >= 5 then return t.green end
  if at <= 3 then return { 1, 0.54, 0.44 } end
  return t.ink
end
-- what the next standing with a faction gives you, in a few words, and the points it starts at (or nil: nothing we know of)
local function nextGives(f, at)
  local Rp = R()
  if f.supply then
    for _, g in ipairs(Rp.SUPPLY_GIVES) do if g[1] == at + 1 then return Rp.STAND[g[1]][2] .. ": " .. g[2], Rp.STAND[g[1]][1] end end
    return nil
  end
  local st, list = Rp.nextReward(f.id, f.value)
  if not st then return nil end
  local words = {}
  for i = 1, min(2, #list) do words[i] = list[i].text or list[i].name end
  return Rp.STAND[st][2] .. ": " .. table.concat(words, ", ") .. (#list > 2 and (" +" .. (#list - 2)) or ""), Rp.STAND[st][1]
end
local function pickRep(name) S().repPick = name; S().repOff = nil; refresh() end
local repNow
local function repRow(n, f, on)
  local r, c, W, t
  n, r, c, W, t = start(n, "reprow")
  local h = sz(46)
  ground(c, W, h, on)
  local at, name, lo, hi, nextName = R().standing(f.value)
  local barW = min(sz(190), floor(W * 0.32))
  local bx = W - barW
  local nameW = bx - sz(14)
  local nxt = nextGives(f, at)
  put(c, "name", f.name, 0, nxt and sz(15) or floor(h / 2), nameW, sz(14.5), on and t.title or t.ink, "LEFT", "head")
  if nxt then put(c, "sub", "Next" .. DOT .. nxt, 0, sz(32), nameW, sz(11.5), t.dim) else hideKeys(c, "sub") end
  local wide = barW >= sz(150)
  put(c, "stand", name, bx, sz(15), wide and floor(barW * 0.42) or barW, sz(12), standCol(at), "LEFT", "semi")
  local frac, fig = 1, ""
  if hi then frac = (f.value - lo) / (hi - lo); fig = comma(f.value - lo) .. " / " .. comma(hi - lo) end
  put(c, "fig", fig, wide and W or nil, sz(15), floor(barW * 0.56), sz(11.5), t.dim, "RIGHT")
  bar(c, "bar", bx, sz(28), barW, 5, frac, at >= 5 and t.green or t.gold)
  local b = pooled(c, "hit", 1)
  b:ClearAllPoints(); b:SetPoint("TOPLEFT"); b:SetSize(W, h)
  b.fn = function() pickRep(f.name) end
  b.tipFn = nil
  c.line = { key = "reprow", title = f.name, sub = nxt, right = name }
  r.h = h
  r:Show()
  return n
end

-- the factions in three lots: the supply faction and the ones with something ahead for you, the closest first; the rest
-- by the game's own headers; and the ones at Exalted
local function repLots()
  local work, rest, full = {}, {}, {}
  for _, f in ipairs(R().factions()) do
    local at = R().standing(f.value)
    local _, from = nextGives(f, at)
    f.togo = from and (from - f.value) or nil
    if at >= 8 then full[#full + 1] = f
    elseif f.supply or from then work[#work + 1] = f
    else rest[#rest + 1] = f end
  end
  table.sort(work, function(a, b)
    if (a.supply and true or false) ~= (b.supply and true or false) then return a.supply and true or false end
    if a.togo ~= b.togo then return (a.togo or 0) < (b.togo or 0) end
    return a.name < b.name
  end)
  return work, rest, full
end

function P.renderAll()
  local k = K()
  local n = 0
  local work, rest, full = repLots()
  local name = S().repPick
  local on
  for _, l in ipairs({ work, rest, full }) do for _, f in ipairs(l) do if f.name == name then on = f end end end
  on = on or work[1] or rest[1] or full[1]
  repNow = on
  if not on then return message(n, "No reputations yet", "They show here once the game lists them.") end
  if #work > 0 then
    n = n + 1; k.setHeader(k.getRow(n), "Worth working on")
    for _, f in ipairs(work) do n = repRow(n, f, f == on) end
  end
  -- the rest, a fold a header of the game's Reputation window
  local groups, order = {}, {}
  for _, f in ipairs(rest) do
    local g = f.group or "Other"
    if not groups[g] then groups[g] = {}; order[#order + 1] = g end
    groups[g][#groups[g] + 1] = f
  end
  for _, g in ipairs(order) do
    local open
    n, open = k.fold(n, "repFold", "g:" .. g, g .. DOT .. #groups[g], false)
    if open then for _, f in ipairs(groups[g]) do n = repRow(n, f, f == on) end end
  end
  if #full > 0 then
    local open
    n, open = k.fold(n, "repFold", "full", "Nothing left to earn" .. DOT .. #full, true)
    if open then for _, f in ipairs(full) do n = repRow(n, f, f == on) end end
  end
  return n
end

local function repPicked()
  if not repNow then
    local work, rest, full = repLots()
    local name = S().repPick
    for _, l in ipairs({ work, rest, full }) do for _, f in ipairs(l) do if f.name == name then repNow = f end end end
    repNow = repNow or work[1] or rest[1] or full[1]
  end
  return repNow
end

-- a faction's rewards as the panel's lines: each standing, ticked once you're there, over what it gives you; what's for
-- other classes and professions as a count
local function rewardLines(f, at)
  local Rp, t = R(), T()
  local GREEN, DIM = hex(t.green), hex(t.dim)
  local g = Rp.rewards(f.id)
  if not g then return { { text = DIM .. "No rewards known.|r" } } end
  local lines = {}
  for st = 5, 8 do
    local e = g[st]
    if e then
      local got = at >= st
      local head = { dot = got and "check" or "ring", dotDim = true, text = (got and GREEN or "") .. Rp.STAND[st][2] .. (got and "|r" or ""), seq = true, stand = true }
      lines[#lines + 1] = head
      for _, it in ipairs(e.list) do
        if it.text then lines[#lines + 1] = { text = DIM .. it.text .. "|r", seq = true, under = head }
        else
          local qc = (it.quality or 1) ~= 1 and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it.quality]
          local right
          if RG.ItemCount(it.id, true) > 0 then right = GREEN .. "you have it|r"
          elseif it.recipe and RG.RecipeKnown and RG.RecipeKnown(it.recipe, it.prof) then right = GREEN .. "known|r"
          elseif (it.level or 0) > ((UnitLevel and UnitLevel("player")) or 60) then right = DIM .. "level " .. it.level .. "|r" end
          lines[#lines + 1] = { icon = (RG.ItemIcon and RG.ItemIcon(it.id)) or 134400, tipItem = it.id, right = right, seq = true, under = head,
            text = (qc and hex({ qc.r, qc.g, qc.b }) or hex(t.ink)) .. it.name .. "|r" }
        end
      end
      local more = {}
      if (e.others or 0) > 0 then more[#more + 1] = e.others .. " for other classes" end
      if (e.recipes or 0) > 0 then more[#more + 1] = e.recipes .. (e.recipes == 1 and " recipe: " or " recipes: ") .. table.concat(e.profs, ", ") end
      if #more > 0 then lines[#lines + 1] = { text = hex(t.mute) .. table.concat(more, DOT) .. "|r", seq = true, under = head } end
      lines[#lines].gap = 8   -- (room between one standing and the next)
    end
  end
  return lines
end

function P.panelAll()
  local f = repPicked()
  if not f then return nil end
  local Rp, t = R(), T()
  local GREEN, DIM = hex(t.green), hex(t.dim)
  local at, name, lo, hi, nextName = Rp.standing(f.value)
  local spec = { icon = REP_ICON, title = f.name, sub = name .. (hi and (DOT .. comma(hi - f.value) .. " to " .. nextName) or "") }
  if hi then spec.bar = { f.value - lo, hi - lo, comma(f.value - lo) .. " / " .. comma(hi - lo) } end
  local lines = {}
  if f.supply then
    for _, g in ipairs(Rp.SUPPLY_GIVES) do
      local got = at >= g[1]
      lines[#lines + 1] = { dot = got and "check" or "ring", dotDim = true, text = (got and GREEN or "") .. Rp.STAND[g[1]][2] .. (got and "|r" or "") .. "\n" .. DIM .. g[2] .. "|r" }
    end
    spec.label, spec.lines = "What each standing gives", lines
    lines[#lines + 1] = { head = "How to earn it" }
    local _, nDone, nAll = Rp.stops()
    local sup = Rp.supply()
    lines[#lines + 1] = { text = "Craftsman's Writs" .. DOT .. (nAll - nDone) .. " left", right = GREEN .. "175 to 300|r", fn = function() RG.ShowTab("repwrits") end, tip = "Open the Writs page." }
    lines[#lines + 1] = { text = "A crate with a Forged Delivery Receipt", right = GREEN .. Rp.RECEIPT_REP .. "|r",
      tip = "From Friendly, " .. sup.scribe[4] .. " at the camp sells the receipt for " .. Rp.RECEIPT_FAVOR .. " Merchant's Favor. A filled crate without one gives favor only." }
    if not (RG.QuestDone and RG.QuestDone(sup.hired)) then lines[#lines + 1] = { text = "You're Hired!", right = GREEN .. "3,000|r", tip = "After Shipping Label: 3 more stocked Waylaid Crates." } end
    if not (RG.QuestDone and RG.QuestDone(sup.special)) then lines[#lines + 1] = { text = "Special Deliveries", right = GREEN .. "4,000|r", tip = "After You're Hired!: 3 Craftsman's Writs." } end
    return spec
  end
  spec.label = "What each standing gives"
  local all = rewardLines(f, at)
  -- (more than the panel holds: the line under them brings the rest, under its standing's name, and the start back)
  local off = S().repOff or 0
  if off >= #all then off = 0 end
  local over = off > 0 and all[off + 1].under or nil
  if over then lines[1] = over end
  for i = off + 1, #all do lines[#lines + 1] = all[i] end
  spec.lines = lines
  spec.footer = function(shown)
    shown = max(1, shown - (over and 1 or 0))
    -- (a standing's name with nothing under it goes to the next part)
    while shown > 1 and off + shown < #all and all[off + shown].stand do shown = shown - 1 end
    if off + shown < #all then return { text = "Show more", fn = function() S().repOff = off + shown; refresh() end }
    elseif off > 0 then return { text = "Back to the top", fn = function() S().repOff = nil; refresh() end } end
  end
  return spec
end

function P.actionsAll()
  local f = repPicked()
  if not (f and f.supply) then return nil end
  return {
    { "Best Writs", function() RG.ShowTab("repwrits") end, "The writs you haven't done, the best stops first." },
    { "Cheapest Crates", function() RG.ShowTab("repcrates") end, "The Waylaid Crates by what a Merchant's Favor costs." },
  }
end

-- a new drawing asks again which row is picked
function P.render(which)
  stopNow, crateNow, repNow = nil, nil, nil
  if which == "writs" then return P.renderWrits() end
  if which == "crates" then return P.renderCrates() end
  return P.renderAll()
end
