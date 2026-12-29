-- Waypath+ Character > Guild and Character > Everyone: the completion leaderboards (CompletionBoard.lua keeps them).
-- The user's picks of 2026-12-05 on the "Waypath+ Character completion" canvas, its Leaderboard page: A, two tabs beside
-- Overview; R3, the top three on a podium, then a line a player; G3, your place shown nowhere else. Everyone shows the
-- top nine, then the players around you (a click on the gap shows them all). The panel at the right is the player picked:
-- you when the tab opens (your place on both boards, the one just above you, what adds the most), or another player
-- (their number against yours, a button to whisper them, their tier sets, two professions and riding).
local _, RG = ...
local CB = {}
RG.CharBoard = CB
local floor, ceil, min, max, abs = math.floor, math.ceil, math.min, math.max, math.abs

local CREST = "Interface\\Icons\\Achievement_Quests_Completed_08"
local MAX_ROWS = 300     -- rows drawn at most (a long Everyone board, all of it shown)
local function K() return RG.UIKit end
local function S() return RG.UIState end
local function sz(n) return K().sz(n) end
local function T() return K().T end
local function refresh() if RG.RefreshUINow then RG.RefreshUINow() end end
local DOT = "  \194\183  "

-- ---------------------------------------------------------------------------
-- Words and colours
-- ---------------------------------------------------------------------------
local CLASS_COL = { WARRIOR = { 0.78, 0.61, 0.43 }, PALADIN = { 0.96, 0.55, 0.73 }, HUNTER = { 0.67, 0.83, 0.45 },
  ROGUE = { 1, 0.96, 0.41 }, PRIEST = { 1, 1, 1 }, SHAMAN = { 0, 0.44, 0.87 }, MAGE = { 0.25, 0.78, 0.92 },
  WARLOCK = { 0.53, 0.53, 0.93 }, DRUID = { 1, 0.49, 0.04 } }
local CLASS_NAME = { WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
  SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" }
local function classCol(c)
  local rc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[c or ""]
  if type(rc) == "table" and rc.r then return { rc.r, rc.g, rc.b } end
  return CLASS_COL[c or ""] or { 0.9, 0.9, 0.9 }
end
local function className(c)
  local l = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c or ""]
  return l or CLASS_NAME[c or ""] or ""
end
local function classIcon(c)
  local s = tostring(c or "WARRIOR"):lower()
  return "Interface\\Icons\\ClassIcon_" .. s:sub(1, 1):upper() .. s:sub(2)
end
local function hex(col) return string.format("|cff%02x%02x%02x", floor(col[1] * 255 + 0.5), floor(col[2] * 255 + 0.5), floor(col[3] * 255 + 0.5)) end
local function ordinal(n)
  local t, h = n % 10, n % 100
  local suf = (h >= 11 and h <= 13) and "th" or (t == 1 and "st") or (t == 2 and "nd") or (t == 3 and "rd") or "th"
  return n .. suf
end
local function pctOf(p) return floor((p or 0) / 10) end
local function pctText(p) return pctOf(p) .. "%" end
local function rankOf(p)
  local pct, name = pctOf(p), "Initiate"
  for _, r in ipairs(RG.COMPLETION_RANKS or {}) do if pct >= r[2] then name = r[1] end end
  return name
end
local function nameOf(e) return RG.CompBoardName and RG.CompBoardName(e.name) or tostring(e.name or "") end
local function now() return RG.CompBoardNow and RG.CompBoardNow() or (time and time()) or 0 end
-- when a player was last heard of: "now" while it's within the last check (15 minutes) and heard straight from them
local function ago(e)
  local secs = max(0, now() - (e.t or 0))
  if e.near and secs < 960 then return "now", true end
  if secs < 3600 then return max(1, floor(secs / 60)) .. " min ago" end
  if secs < 86400 then return floor(secs / 3600) .. " h ago" end
  local d = floor(secs / 86400)
  return d .. (d == 1 and " day ago" or " days ago")
end
-- the line under a name: class, level, and when heard (you; your other characters: their last login)
local function subOf(e)
  local base = className(e.c) .. DOT .. (e.l or 1)
  if e.me then return base .. DOT .. "you", false end
  local a, fresh = ago(e)
  if e.mine then return base .. DOT .. "yours, on " .. a, false end
  return base .. DOT .. a, fresh
end
local function placeCol(i)
  local t = T()
  if i == 1 then return t.title end
  if i == 2 then return t.text end
  if i == 3 then return { 0.79, 0.54, 0.29 } end
  return t.mute
end

-- ---------------------------------------------------------------------------
-- Small pieces (as CharPage.lua's)
-- ---------------------------------------------------------------------------
local function tex(c, key, layer)
  local t = c[key]
  if not t then t = c:CreateTexture(nil, layer or "ARTWORK"); c[key] = t end
  t:Show()
  return t
end
local function fs(c, key)
  local f = c[key]
  if not f then f = c:CreateFontString(nil, "OVERLAY"); f:SetJustifyH("LEFT"); c[key] = f end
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
local function icon(c, key, texture, x, y, size, edge)
  local e = tex(c, key .. "Edge", "ARTWORK")
  edge = edge or T().line
  e:SetColorTexture(edge[1], edge[2], edge[3], 1)
  e:ClearAllPoints(); e:SetPoint("TOPLEFT", c, "TOPLEFT", x, -y); e:SetSize(size, size)
  local i = tex(c, key, "OVERLAY")
  i:SetTexture(texture); i:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  i:ClearAllPoints(); i:SetPoint("TOPLEFT", e, "TOPLEFT", 1, -1); i:SetPoint("BOTTOMRIGHT", e, "BOTTOMRIGHT", -1, 1)
  return i, e
end
-- a player's tooltip
local function tipFor(e, place, count)
  return function(tt)
    local cc = classCol(e.c)
    tt:SetText(nameOf(e), cc[1], cc[2], cc[3])
    tt:AddLine(className(e.c) .. ", level " .. (e.l or 1), 0.85, 0.8, 0.7)
    tt:AddDoubleLine(rankOf(e.p), pctText(e.p), 0.96, 0.82, 0.45, 1, 1, 1)
    tt:AddDoubleLine("Place", ordinal(place) .. " of " .. count, 0.69, 0.62, 0.48, 1, 1, 1)
    if not e.me then tt:AddLine(e.mine and "Your character (as of its last login)" or ("Heard " .. (ago(e))), 0.69, 0.62, 0.48) end
  end
end

-- the player picked on a board (you when nothing is)
local function pickedKey(which)
  local st = S()
  st.cbPick = st.cbPick or {}
  return st.cbPick[which]
end
local function pick(which, key)
  local st = S()
  st.cbPick = st.cbPick or {}
  st.cbPick[which] = key
  refresh()
end
-- (the key picked, looked up once a drawing: one that's no longer on the board picks you)
local pickNow = {}
local function resolvePick(which, list)
  local k = pickedKey(which)
  local mine
  for _, x in ipairs(list) do
    if k and x.key == k then pickNow[which] = k; return end
    if x.me then mine = x.key end
  end
  pickNow[which] = mine
end
local function isPicked(which, e) return e.key == pickNow[which] end

-- ---------------------------------------------------------------------------
-- The top three, on a podium: second, first, third
-- ---------------------------------------------------------------------------
local function edges(b, col, bottom, bcol)
  b.e = b.e or {}
  for i = 1, 4 do b.e[i] = b.e[i] or b:CreateTexture(nil, "BORDER") end
  local l, r, tp, bt = b.e[1], b.e[2], b.e[3], b.e[4]
  for _, x in ipairs({ l, r, tp }) do x:SetColorTexture(col[1], col[2], col[3], 1); x:Show() end
  l:ClearAllPoints(); l:SetPoint("TOPLEFT"); l:SetPoint("BOTTOMLEFT"); l:SetWidth(1)
  r:ClearAllPoints(); r:SetPoint("TOPRIGHT"); r:SetPoint("BOTTOMRIGHT"); r:SetWidth(1)
  tp:ClearAllPoints(); tp:SetPoint("TOPLEFT"); tp:SetPoint("TOPRIGHT"); tp:SetHeight(1)
  bt:SetColorTexture(bcol[1], bcol[2], bcol[3], 1); bt:Show()
  bt:ClearAllPoints(); bt:SetPoint("BOTTOMLEFT"); bt:SetPoint("BOTTOMRIGHT"); bt:SetHeight(bottom)
end
local function podiumRow(n, which, list)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "cbpodium", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local t = T()
  local gap = sz(10)
  local tw = min(sz(176), floor((W - 2 * gap) / 3))
  local x0 = floor((W - (3 * tw + 2 * gap)) / 2)
  local H = sz(150)
  local height = { sz(150), sz(128), sz(116) }
  local words = { "1st", "2nd", "3rd" }
  for slot, place in ipairs({ 2, 1, 3 }) do
    local e = list[place]
    local b = pooled(c, "tile", slot)
    if not e then b:Hide()
    else
      local h = height[place]
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", x0 + (slot - 1) * (tw + gap), -(H - h)); b:SetSize(tw, h)
      local on = isPicked(which, e)
      local bg = tex(b, "bg", "BACKGROUND")
      local fill = on and t.pick or t.panel
      bg:SetColorTexture(fill[1], fill[2], fill[3], 1); bg:ClearAllPoints(); bg:SetAllPoints(b)
      edges(b, on and t.gold or (place == 1 and t.edge or t.line), 2, placeCol(place))
      local isz = place == 1 and sz(40) or sz(32)
      icon(b, "ic", classIcon(e.c), floor((tw - isz) / 2), sz(10), isz, t.edge)
      local nm = fs(b, "name")
      semi(nm, sz(11.5)); color(nm, classCol(e.c)); nm:SetJustifyH("CENTER")
      nm:SetWidth(tw - sz(10)); nm:SetText(nameOf(e))
      nm:ClearAllPoints(); nm:SetPoint("TOP", b, "TOP", 0, -(sz(10) + isz + sz(6)))
      local pc = fs(b, "pct")
      semi(pc, sz(12)); color(pc, t.title); pc:SetJustifyH("CENTER")
      pc:SetWidth(tw - sz(10)); pc:SetText(pctText(e.p) .. (e.me and (DOT .. "you") or ""))
      pc:ClearAllPoints(); pc:SetPoint("TOP", nm, "BOTTOM", 0, -sz(2))
      local pl = fs(b, "place")
      RG.UIFontHead(pl, sz(13)); color(pl, placeCol(place)); pl:SetJustifyH("CENTER")
      pl:SetWidth(tw - sz(10)); pl:SetText(words[place])
      pl:ClearAllPoints(); pl:SetPoint("BOTTOM", b, "BOTTOM", 0, sz(7))
      b.fn = function() pick(which, e.key) end
      b.tipFn = tipFor(e, place, #list)
    end
  end
  hidePool(c, "tile", 4)
  c.line = { key = "cbpodium", title = list[1] and nameOf(list[1]) or "", right = list[1] and pctText(list[1].p) or "" }
  r.h = H + sz(14)
  r:Show()
  return n
end

-- ---------------------------------------------------------------------------
-- A line a player: place, class, name, rank, a bar and the number
-- ---------------------------------------------------------------------------
local function playerRow(n, which, list, e, place)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "cbrow", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local t = T()
  local h = sz(40)
  local on = isPicked(which, e)
  local bg = tex(c, "bg", "BACKGROUND")
  bg:SetColorTexture(t.pick[1], t.pick[2], t.pick[3], 1); bg:ClearAllPoints(); bg:SetPoint("TOPLEFT"); bg:SetSize(W, h)
  bg:SetShown(on)
  local mark = tex(c, "mark", "ARTWORK")
  mark:SetColorTexture(t.gold[1], t.gold[2], t.gold[3], 1); mark:ClearAllPoints()
  mark:SetPoint("TOPLEFT", c, "TOPLEFT", -max(0, (k.padx or 0) - 4), 0); mark:SetSize(2, h); mark:SetShown(on)
  local rule = tex(c, "rule", "BORDER")
  rule:SetColorTexture(t.line[1], t.line[2], t.line[3], 1); rule:ClearAllPoints(); rule:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -(h - 1)); rule:SetSize(W, 1)
  -- the number at the right; then the bar and the rank, when there's room for them
  local pctW = sz(48)
  local barW = W >= sz(460) and min(sz(120), floor(W * 0.18)) or 0
  local barX = W - pctW - sz(10) - barW
  local rankW = sz(96)
  local rankX = barX - (barW > 0 and sz(10) or 0) - rankW
  local nx = sz(44) + sz(26) + sz(10)
  -- (a narrow list: the rank gives way, the name keeps its room; the tooltip and the panel still say it)
  local showRank = rankX - sz(8) - nx >= sz(120)
  local nameEnd = showRank and (rankX - sz(8)) or ((barW > 0 and barX or (W - pctW)) - sz(8))
  local place0 = fs(c, "place")
  RG.UIFontHead(place0, sz(15)); color(place0, placeCol(place)); place0:SetJustifyH("RIGHT")
  place0:SetWidth(sz(34)); place0:SetText(tostring(place))
  place0:ClearAllPoints(); place0:SetPoint("LEFT", c, "TOPLEFT", 0, -floor(h / 2))
  local isz = sz(26)
  icon(c, "ic", classIcon(e.c), sz(44), floor((h - isz) / 2), isz)
  local nameW = max(sz(30), nameEnd - nx)
  -- the name, and a tag after it: you, one of yours, or (on Everyone) one of your guild
  local tagText = (e.me and "you") or (e.mine and "yours") or ((which == "everyone" and e.g and e.g == (RG.CompBoardGuild and RG.CompBoardGuild())) and "guild") or nil
  local tag = fs(c, "tag")
  RG.UIFont(tag, sz(9.5)); color(tag, t.gold)
  local tagW = 0
  if tagText then tag:SetWidth(0); tag:SetText(tagText); tagW = ceil(tag:GetStringWidth() or 20) + sz(10) end
  -- (no room for the tag beside a name: the tag goes)
  if tagText and nameW - tagW < sz(40) then tagText, tagW = nil, 0 end
  if not tagText then tag:Hide() end
  local nm = fs(c, "name")
  semi(nm, sz(12)); color(nm, classCol(e.c))
  nm:SetWidth(0); nm:SetText(nameOf(e))
  local nw = min(ceil(nm:GetStringWidth() or 0) + 2, nameW - tagW)
  nm:SetWidth(max(sz(20), nw))
  nm:ClearAllPoints(); nm:SetPoint("TOPLEFT", c, "TOPLEFT", nx, -sz(5))
  if tagText then
    tag:SetWidth(tagW - sz(8)); tag:ClearAllPoints(); tag:SetPoint("LEFT", nm, "RIGHT", sz(8), 0)
  end
  local sub, fresh = subOf(e)
  local sb = fs(c, "sub")
  RG.UIFont(sb, sz(11)); color(sb, fresh and t.green or t.dim)
  sb:SetWidth(nameW); sb:SetText(sub)
  sb:ClearAllPoints(); sb:SetPoint("TOPLEFT", c, "TOPLEFT", nx, -sz(21))
  local rk = fs(c, "rank")
  RG.UIFontHead(rk, sz(14)); color(rk, t.ink)
  rk:SetWidth(rankW); rk:SetText(rankOf(e.p))
  rk:ClearAllPoints(); rk:SetPoint("LEFT", c, "TOPLEFT", rankX, -floor(h / 2))
  rk:SetShown(showRank)
  local track, fill = tex(c, "track", "ARTWORK"), tex(c, "fill", "OVERLAY")
  if barW > 0 then
    track:SetColorTexture(t.line[1], t.line[2], t.line[3], 1); track:ClearAllPoints()
    track:SetPoint("TOPLEFT", c, "TOPLEFT", barX, -(floor(h / 2) - 1)); track:SetSize(barW, 3)
    local fw = floor(barW * min(1, (e.p or 0) / 1000) + 0.5)
    local fc = e.me and t.title or t.gold
    fill:SetColorTexture(fc[1], fc[2], fc[3], 1); fill:ClearAllPoints(); fill:SetPoint("TOPLEFT", track, "TOPLEFT", 0, 0)
    fill:SetSize(max(1, fw), 3); fill:SetShown(fw > 0)
  else track:Hide(); fill:Hide() end
  local pc = fs(c, "pct")
  semi(pc, sz(12.5)); color(pc, t.title); pc:SetJustifyH("RIGHT")
  pc:SetWidth(pctW); pc:SetText(pctText(e.p))
  pc:ClearAllPoints(); pc:SetPoint("RIGHT", c, "TOPLEFT", W, -floor(h / 2))
  local b = pooled(c, "hit", 1)
  b:ClearAllPoints(); b:SetPoint("TOPLEFT"); b:SetSize(W, h)
  b.fn = function() pick(which, e.key) end
  b.tipFn = tipFor(e, place, #list)
  c.line = { key = "cbrow", title = nameOf(e), sub = sub, right = pctText(e.p) }
  r.h = h
  r:Show()
  return n
end

-- the players between the top and the ones around you, folded into one line: a click shows them all
local function gapRow(n, hidden)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "cbgap", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local t = T()
  local h = sz(28)
  local tx = fs(c, "text")
  RG.UIFont(tx, sz(11)); color(tx, t.mute); tx:SetJustifyH("CENTER")
  tx:SetWidth(W); tx:SetText("\194\183 \194\183 \194\183   " .. hidden .. " more   \194\183 \194\183 \194\183")
  tx:ClearAllPoints(); tx:SetPoint("CENTER", c, "TOPLEFT", floor(W / 2), -floor(h / 2))
  local rule = tex(c, "rule", "BORDER")
  rule:SetColorTexture(t.line[1], t.line[2], t.line[3], 1); rule:ClearAllPoints(); rule:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -(h - 1)); rule:SetSize(W, 1)
  local b = pooled(c, "hit", 1)
  b:ClearAllPoints(); b:SetPoint("TOPLEFT"); b:SetSize(W, h)
  b.fn = function() S().cbAll = true; refresh() end
  b.tipFn = function(tt) tt:SetText("Show all of them", 1, 1, 1) end
  c.line = { key = "cbgap", title = hidden .. " more" }
  r.h = h
  r:Show()
  return n
end

-- a line or two in place of a list
local function message(n, title, sub)
  local k = K()
  n = n + 1
  local r = k.getRow(n)
  local c = RG.UICustomRow(r, "cbmsg", "custom")
  local W = k.width() - 2 * (k.padx or 0)
  local t = T()
  local tl = fs(c, "title")
  RG.UIFontHead(tl, sz(15)); color(tl, t.ink); tl:SetWidth(W); tl:SetText(title)
  tl:ClearAllPoints(); tl:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -sz(14))
  local sb = fs(c, "sub")
  RG.UIFont(sb, sz(12)); color(sb, t.dim); sb:SetWordWrap(true); sb:SetText(sub or "")
  local sh = ceil(k.fitText(sb, W))
  sb:ClearAllPoints(); sb:SetPoint("TOPLEFT", tl, "BOTTOMLEFT", 0, -sz(6))
  c.line = { key = "cbmsg", title = title, sub = sub }
  r.h = sz(14) + sz(18) + sz(6) + sh + sz(14)
  r:Show()
  return n
end

-- ---------------------------------------------------------------------------
-- The page
-- ---------------------------------------------------------------------------
local function board(which)
  local B = RG.CompBoard
  if not B then return {} end
  pcall(B.noteMine)
  local list = B.list(which)
  local st = S()
  st.cbList = st.cbList or {}
  st.cbList[which] = list
  resolvePick(which, list)
  return list
end

function CB.render(which)
  local k = K()
  local n = 0
  if not RG.CompBoard then return 0 end
  local list = board(which)
  local guild = RG.CompBoardGuild and RG.CompBoardGuild()
  n = n + 1
  local label
  if which == "guild" then label = guild and (guild .. DOT .. #list .. " with Waypath+") or "Guild"
  else label = "Waypath+ players heard" .. DOT .. #list end
  k.setHeader(k.getRow(n), label)
  if which == "guild" and not guild then
    return message(n, "Not in a guild", "Guildmates with Waypath+ show here once you join one.")
  end
  n = podiumRow(n, which, list)
  -- a line a player from the 4th: all of them on Guild; on Everyone the top nine then the ones around you, unless
  -- you're near the top anyway or the gap was opened
  local me = 0
  for i, e in ipairs(list) do if e.me then me = i end end
  local st = S()
  if which == "everyone" and not st.cbAll and me > 14 then
    for i = 4, 9 do n = playerRow(n, which, list, list[i], i) end
    local from = me - 2
    n = gapRow(n, from - 10)
    for i = from, min(#list, me + 2) do n = playerRow(n, which, list, list[i], i) end
  else
    for i = 4, min(#list, MAX_ROWS) do n = playerRow(n, which, list, list[i], i) end
    if #list > MAX_ROWS then n = message(n, (#list - MAX_ROWS) .. " more", "The board shows its first " .. MAX_ROWS .. ".") end
  end
  if #list <= 1 then
    if which == "guild" then
      n = message(n, "Nobody else yet", "Guildmates with Waypath+ show here within a minute of logging in.")
    else
      n = message(n, "Nobody heard yet", "Players show up as you meet them: your guild, your group, and a short check every 15 minutes with everyone online.")
    end
  end
  return n
end

-- ---------------------------------------------------------------------------
-- The panel: the player picked
-- ---------------------------------------------------------------------------
local function picked(which)
  local st = S()
  local list = (st.cbList and st.cbList[which]) or board(which)
  local k = pickedKey(which)
  local mine, mineAt
  for i, e in ipairs(list) do
    if k and e.key == k then return e, i, list end
    if e.me then mine, mineAt = e, i end
  end
  return mine, mineAt, list
end
local function placeIn(list)
  for i, e in ipairs(list) do if e.me then return i end end
end

-- another player's tier sets, professions and riding, under their numbers (the user's ask of 2026-12-28): a green tick
-- on a whole set, a profession at 300 and Journeyman Riding
local function setName(class, t)
  local n, name = 0, nil
  for _, s in ipairs((RG.TIER_SETS or {})[class] or {}) do
    if s.tier == "Tier " .. t.tier then n = n + 1; if n == t.nth then name = s.name end end
  end
  -- (a tier with a set for each role, and no piece of any: which one isn't known)
  if n > 1 and t.have == 0 then return nil end
  return name
end
local function detailLines(spec, e)
  local t = T()
  local GREY, GREEN = hex(t.dim), hex(t.green)
  local d = e.d and RG.CompBoardDetails and RG.CompBoardDetails(e.d)
  if not d then
    spec.label = "Tier sets, professions, riding"
    spec.lines = { { text = GREY .. "Not shared yet|r", tip = "Shown once your Waypath+ hears it from a player whose version shares it." } }
    return
  end
  local lines = {}
  local function add(text, right, full)
    lines[#lines + 1] = { text = text, right = right and ((full and GREEN or GREY) .. right .. "|r") or nil, dot = full and "check" or "ring", dotDim = true }
  end
  for _, s in ipairs(d.tiers) do
    local name = setName(e.c, s)
    add("Tier " .. s.tier .. (name and ("\n" .. GREY .. name .. "|r") or ""), s.have .. " / " .. s.total, s.have >= s.total)
  end
  if #d.tiers > 0 then spec.label = "Tier sets"; lines[#lines + 1] = { head = "Professions" }
  else spec.label = "Professions" end
  for _, p in ipairs(d.profs) do add(p.name, p.skill .. " / 300", p.skill >= 300) end
  if #d.profs == 0 then lines[#lines + 1] = { text = GREY .. "None learned|r" } end
  if d.riding then
    lines[#lines + 1] = { head = "Riding" }
    if d.riding == 2 then add("Journeyman Riding", "Epic mount", true)
    elseif d.riding == 1 then add("Apprentice Riding", "Normal mount")
    else lines[#lines + 1] = { text = GREY .. "No riding yet|r" } end
  end
  spec.lines = lines
end

function CB.panel(which)
  local e, at, list = picked(which)
  if not e then return nil end
  local t = T()
  local GREY, GREEN = hex(t.dim), hex(t.green)
  local spec = {}
  if e.me then
    spec.icon, spec.title = CREST, nameOf(e)
    spec.sub = rankOf(e.p) .. DOT .. pctText(e.p)
    if not (RG.CompBoardSharing and RG.CompBoardSharing()) then spec.badge = { text = "Not shared", color = t.dim } end
    local B = RG.CompBoard
    local guild = RG.CompBoardGuild and RG.CompBoardGuild()
    local gl = which == "guild" and list or B.list("guild")
    local el = which == "everyone" and list or B.list("everyone")
    local c = RG.Completion and RG.Completion()
    spec.stats = {
      { "Guild", guild and (ordinal(placeIn(gl) or 1) .. " of " .. #gl) or "None" },
      { "Everyone", ordinal(placeIn(el) or 1) .. " of " .. #el },
      { "Next rank", (c and c.nextRank) and (c.nextRank.name) or "None" },
    }
    -- the one just above you on this board
    local above = at and list[at - 1]
    if above then
      local cc = classCol(above.c)
      local ahead = floor((above.p - e.p) / 10 + 0.5)
      spec.label = "Next above you"
      spec.lines = { { card = true, icon = classIcon(above.c),
        text = hex(cc) .. nameOf(above) .. "|r\n" .. GREY .. rankOf(above.p) .. DOT .. pctText(above.p) .. "|r",
        right = GREEN .. (ahead > 0 and (ahead .. "% ahead") or "level with you") .. "|r",
        fn = function() pick(which, above.key) end } }
    end
    -- what would move you up
    local gains = RG.CompletionGains and RG.CompletionGains(3) or {}
    local CP = RG.CharPage
    if #gains > 0 and CP then
      local lines = {}
      for _, g in ipairs(gains) do
        lines[#lines + 1] = { card = true, icon = CP.gainIcon and CP.gainIcon(g) or 134400,
          text = g.name .. "\n" .. GREY .. (g.sub or "") .. "|r", right = GREEN .. (CP.gainText and CP.gainText(g.gain) or "") .. "|r",
          itemID = g.kind == "item" and g.id or nil, fn = CP.openGain and function() CP.openGain(g) end or nil }
      end
      if spec.lines then spec.label2, spec.lines2 = "What adds the most", lines
      else spec.label, spec.lines = "What adds the most", lines end
    end
    return spec
  end
  -- another player (or one of your other characters)
  local cc = classCol(e.c)
  spec.icon, spec.title, spec.titleColor = classIcon(e.c), nameOf(e), cc
  local heard = e.mine and ("last on " .. (ago(e))) or ("heard " .. (ago(e)))
  spec.sub = className(e.c) .. DOT .. "level " .. (e.l or 1) .. DOT .. heard
  if e.mine then spec.badge = { text = "Your character", color = t.title } end
  spec.bar = { e.p or 0, 1000, pctText(e.p) }
  local meAt = placeIn(list)
  local you = meAt and list[meAt]
  local diff = you and floor(((e.p or 0) - (you.p or 0)) / 10 + 0.5) or 0
  spec.stats = {
    { "Place", ordinal(at) .. " of " .. #list },
    { "Rank", rankOf(e.p) },
    { diff >= 0 and "Ahead of you" or "Behind you", abs(diff) .. "%" },
  }
  detailLines(spec, e)
  return spec
end

-- the panel's button: whisper the player picked (not you, not one of your own)
function CB.actions(which)
  local e = picked(which)
  if not e or e.me or e.mine then return nil end
  local name = e.name
  return { { "Whisper", function()
    if ChatFrame_SendTell then ChatFrame_SendTell(name)
    elseif ChatFrame_OpenChat then ChatFrame_OpenChat("/w " .. name .. " ") end
  end, "Opens a whisper to " .. nameOf(e) .. "." } }
end
