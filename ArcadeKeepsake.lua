-- Waypath+ cards: who pulled a card and when (on its back), and the display pieces for finished gold sets.
--   * Where a card came from: the first copy of each print keeps one short line, "print,day,who,source" (a.from). The big
--     card view turns over (its "Turn over" button, or a click on the card) and the back shows it, engraved: who, when,
--     which pack, gift, trade or quest, its marks, your copies and its grade. A card from before this version says so.
--   * The display shelf: every card of a dungeon, raid or holiday in its Gilded print earns that place's piece for good
--     (a.shelf): its boss on a plinth of the place's own materials (Sets, "Shelf"; /wp shelf).
--   * pictures: tools/arcade/art_keepsake.py (KeepsakePlinths, KeepsakeParts); the bosses are ArcadePackArt.lua's
local _, RG = ...

local MEDIA = "Interface\\AddOns\\Waypath\\Media\\Arcade\\"
local CARD_V = 358 / 512
local floor, max, min = math.floor, math.max, math.min
local function U() return RG.ArcadeUI end
local function store() local u = U(); return u and u.store and u.store() end
local function keyOf(c) return c.key or c.name end
local function me() local ok, n = pcall(UnitName, "player"); return ok and type(n) == "string" and n ~= "" and not (RG.IsSecret and RG.IsSecret(n)) and n or nil end
local function short(n) return type(n) == "string" and (n:match("^[^%-]+") or n) or nil end
local function today() return date and date("%y%m%d") or "000000" end
local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }
-- "261229" -> "29 December 2026" (or "29 Dec 2026"); nil for anything else
local function dayText(d, brief)
  local y, m, n = tostring(d or ""):match("^(%d%d)(%d%d)(%d%d)$")
  m, n = tonumber(m), tonumber(n)
  if not (m and MONTHS[m] and n >= 1) then return nil end
  return n .. " " .. (brief and MONTHS[m]:sub(1, 3) or MONTHS[m]) .. " 20" .. y
end
local function part(t, x, y, w, h) t:SetTexture(MEDIA .. "KeepsakeParts"); t:SetTexCoord(x / 1024, (x + w) / 1024, y / 1024, (y + h) / 1024) end
local function calm() local a = store(); return a and a.calm end

-- ---------------------------------------------------------------------------
-- Keeping the history: a.from = { since = day, n = { names and places }, c = { [card] = "print,day,who,source[,up];..." } }
-- who and a source's own detail are places in n, so a name is saved once. Sources, one letter each:
--   p j s b many  a pack, jumbo, super jumbo, reward pack     d a place's pack     r the Guild Reserve   x the Prismatic meter
--   c crafted   t traded   g a gift   f Field Guide   q a holiday's quest   k a raid's key   l the level 60 gift
--   o a camp object   e your Reflection   v a Rival beaten   a some other way
-- ---------------------------------------------------------------------------
local had, hadFor = {}, nil   -- prints seen this session, and at login: a print in here with no line of its own is an old one
local ctx, ctxArg, ctxT       -- what is handing out cards right now (only within the same frame)
local mail                    -- the card message being handled: { from, time }
local wait                    -- a trade or gift just booked with no name yet: { key, f, time }
local checkPlaces

local function clockNow() return GetTime and GetTime() or 0 end
local function book(a)
  if type(a.from) ~= "table" then a.from = { since = today() } end
  local b = a.from
  if type(b.n) ~= "table" then b.n = {} end
  if type(b.c) ~= "table" then b.c = {} end
  return b
end
local function mark(key, f) local h = had[key]; if not h then h = {}; had[key] = h end; h[f] = true end
-- the prints in the save now (also one you traded away: its count is 0, and it isn't a first pull next time)
local function ready()
  local a = store(); if not a then return nil end
  if hadFor ~= a then
    hadFor = a; had = {}
    book(a)
    for key, slot in pairs(a.cards or {}) do
      if type(slot) == "table" then for f = 1, 5 do if slot[f] ~= nil then mark(key, f) end end end
    end
  end
  return a
end
local function nameAt(b, s, add)
  if not s or s == "" then return nil end
  for i, v in ipairs(b.n) do if v == s then return i end end
  if add then b.n[#b.n + 1] = s; return #b.n end
end
local function lineOf(a, key, f)
  local s = a and type(a.from) == "table" and type(a.from.c) == "table" and a.from.c[key]
  if type(s) ~= "string" then return nil end
  for one in s:gmatch("[^;]+") do
    local p, d, w, src, up = one:match("^(%d),(%d+),(%d*),(%a%d*),?(%d*)$")
    if tonumber(p) == f then return one, d, tonumber(w), src, tonumber(up) end
  end
end
local function write(a, key, f, src, arg, up)
  local b = book(a)
  local who = nameAt(b, me(), true)
  local line = f .. "," .. today() .. "," .. (who or "") .. "," .. src .. (nameAt(b, arg, true) or "") .. (up and ("," .. up) or "")
  b.c[key] = (type(b.c[key]) == "string" and b.c[key] ~= "" and (b.c[key] .. ";") or "") .. line
end
-- the first copy of a print keeps its line; anything already seen is left alone
local function first(a, c, f, src, arg, up, touched)
  local key = keyOf(c)
  if had[key] and had[key][f] then return false end
  mark(key, f)
  if not lineOf(a, key, f) then write(a, key, f, src, arg, up) end
  if touched then touched[c] = true end
  return true
end
-- everything that turned up since the last look, however it came
local function sweep(src, arg)
  local a = store(); if not (a and hadFor == a) then return end
  local u, touched, last = U(), {}, nil
  for key, slot in pairs(a.cards or {}) do
    if type(slot) == "table" then
      local h = had[key]
      for f = 1, 5 do
        if type(slot[f]) == "number" and slot[f] > 0 and not (h and h[f]) then
          local c = u.byKey[key]
          if c and first(a, c, f, src, arg, nil, touched) then last = { key, f } end
        end
      end
    end
  end
  if next(touched) and checkPlaces then pcall(checkPlaces, touched) end
  return last
end
local function setCtx(code, arg) ctx, ctxArg, ctxT = code, arg, clockNow() end
local function getCtx() if ctx and ctxT == clockNow() then return ctx, ctxArg end end
-- wrap one of the add-on's functions: before() ahead of it, after(its results) once it's done; what it returns is kept
local function wrap(name, before, after)
  local orig = RG[name]; if type(orig) ~= "function" then return end
  local function fin(...)
    if after then local ok, err = pcall(after, ...); if not ok and RG.RecordError then pcall(RG.RecordError, err) end end
    return ...
  end
  RG[name] = function(...)
    pcall(before, ...)
    return fin(orig(...))
  end
end

-- packs: every pack ends in ArcadeCollectorPack, with its cards and what kind of pack it was
local PACK = { normal = "p", jumbo = "j", super = "s" }
do
  local function look() if ready() then sweep("a") end end
  for _, n in ipairs({ "ArcadeOpenPack", "ArcadeOpenMany" }) do wrap(n, look) end
  local base = RG.ArcadeCollectorPack
  RG.ArcadeCollectorPack = function(got, meta, ...)
    pcall(function()
      local a = ready(); if not (a and type(got) == "table") then return end
      meta = meta or {}
      local src, arg = PACK[meta.kind] or "p", nil
      if meta.reserve then src = "r" elseif meta.dungeon then src, arg = "d", meta.dungeon elseif meta.bonus then src = "b" end
      local touched = {}
      for _, g in ipairs(got) do if g.card and g.finish then first(a, g.card, g.finish, src, arg, g.upgraded, touched) end end
      if next(touched) and checkPlaces then checkPlaces(touched) end
    end)
    if base then return base(got, meta, ...) end
  end
end
-- one card outside a pack
wrap("ArcadeChaseHook", function() setCtx("x") end, function() ctx = nil end)
wrap("ArcadeReserveBuy", function() if ready() then sweep("a") end; setCtx("r") end, function() ctx = nil end)
local cur
wrap("ArcadeAddPull", function(c)
  cur = c
  if ready() and not getCtx() then sweep("a") end   -- (not in the middle of a pack: its other cards are booked at its end)
end, function(g)
  local c = cur; cur = nil
  if not (g and c) then return end
  local a = store()
  local src, arg = getCtx()
  if not src then src = (c.reflection and "e") or (c.mythic and type(c.mythic) == "table" and c.mythic.camp and "o") or "a" end
  local touched = {}
  first(a, c, g.finish, src, arg, nil, touched)
  if next(touched) and checkPlaces then checkPlaces(touched) end
end)
wrap("ArcadeGiftCards", function() if ready() then sweep("a") end end, function() sweep("l") end)
wrap("ArcadeCraft", function() if ready() then sweep("a") end end, function(ok) if ok then sweep("c") end end)
wrap("ArcadeRivalBeaten", function() if ready() then sweep("a") end end, function() sweep("v") end)
-- a card handed over: the Field Guide, an Elder's coin, a raid's key, or a friend's holiday gift
local KEYCARD = {}
for raid, k in pairs(RG.ARCADE_RAID_KEYS or {}) do if type(k) == "table" and k[3] then KEYCARD[k[3]] = raid end end
wrap("ArcadeGiveCard", function(key) cur = key; if ready() then sweep("a") end end, function(ok)
  local key = cur; cur = nil
  local u = U(); local c = ok and u and u.byKey[key]; if not c then return end
  if KEYCARD[key] then sweep("k", KEYCARD[key])
  elseif c.field and c.dun then sweep("q", c.dun)
  elseif c.field then sweep("f")
  else
    local from = mail and mail[2] == clockNow() and mail[1] or nil
    local last = sweep("g", from)
    if last and not from then wait = { last[1], last[2], clockNow() } end
  end
end)
-- a trade. The two sides say who they are only in the message that brought it, seen before or after this
wrap("ArcadeApplyTrade", function() if ready() then sweep("a") end end, function(ok)
  if not ok then return end
  local from = mail and mail[2] == clockNow() and mail[1] or nil
  local last = sweep("t", from)
  if last and not from then wait = { last[1], last[2], clockNow() } end
end)
-- the messages that finish a trade or bring a gift: { [prefix] = { [op] = source } }
local MAIL = { WPCARD = { A = "t", C = "t" }, WPCSOC = { TA = "t", TC = "t" }, WPGRD = { AG = "t", CG = "t", LM = "t" }, WPCGIFT = { G = "g" } }

-- what is known about a print: day, who, source, its detail, the print it climbed from
function RG.ArcadeCardFrom(key, f)
  local a = store(); if not a then return nil end
  local line, d, w, src, up = lineOf(a, key, f)
  if not line then return nil end
  local n = book(a).n
  return { day = d, who = w and n[w] or nil, src = src:sub(1, 1), arg = n[tonumber(src:sub(2)) or 0], up = up }
end
-- a print with no line of its own: the little the save knows (never a guess)
local function oldFacts(a, c, f)
  local key = keyOf(c)
  local b = type(a.field) == "table" and a.field[c.name]
  if type(b) == "table" and type(b.when) == "string" and b.when ~= "" and type(b.who) == "string" and b.who ~= "?" then
    return b.who .. " first beat it on " .. b.when .. (type(b.where) == "string" and (", in " .. b.where) or "") .. "."
  end
  if key == "The 1 Ring" and type(a.ring) == "table" and type(a.ring.by) == "string" then
    local y, m, d = tostring(a.ring.date or ""):match("^%d%d(%d%d)%-(%d%d)%-(%d%d)$")
    return "Pulled by " .. a.ring.by .. (y and (" on " .. dayText(y .. m .. d)) or "") .. "."
  end
  local r = c.rival and type(a.rivals) == "table" and a.rivals[c.name]
  if type(r) == "table" and type(r.when) == "string" and r.when ~= "" then return "Last beaten on " .. r.when .. "." end
  local best
  for _, x in ipairs(RG.ArcadeGradeCases and RG.ArcadeGradeCases(key, f) or {}) do if type(x.when) == "string" and x.when ~= "" and (not best or (x.t or 0) < (best.t or 0)) then best = x end end
  if best then return "A copy was graded on " .. best.when .. "." end
  local yr = type(a.hyear) == "table" and a.hyear[c.name]
  if type(yr) == "table" then
    local lo; for y, n in pairs(yr) do if tonumber(y) and n > 0 and (not lo or tonumber(y) < lo) then lo = tonumber(y) end end
    if lo then return "A copy is from " .. (c.dun or "the holiday") .. " " .. lo .. "." end
  end
end
local function noThe(s) return ((s or ""):gsub("^The ", "")) end
local SAY = {   -- source -> the line over the name, the line under the day
  p = { "First pulled by", "From a pack" }, j = { "First pulled by", "From a Jumbo pack" }, s = { "First pulled by", "From a Super Jumbo pack" }, b = { "First pulled by", "From a reward pack" },
  d = { "First pulled by", function(x) return x and ("From " .. (x:find("^The ") and ("a " .. noThe(x)) or ((x:find("^[AEIOU]") and "an " or "a ") .. x)) .. " pack") or "From a dungeon pack" end },
  r = { "First pulled by", "From the Guild Reserve, already graded" }, x = { "First pulled by", "From a full Prismatic meter" },
  c = { "Crafted by", "Made with coins" },
  t = { "Traded to", function(x) return x and ("From " .. x .. ", in a trade") or "In a trade" end },
  g = { "Given to", function(x) return x and ("A gift from " .. x) or "A gift from a friend" end },
  f = { "Earned by", "For the Field Guide" }, q = { "Earned by", function(x) return x and ("A quest reward from " .. x) or "A quest reward" end },
  k = { "Earned by", function(x) return x and ("For the key to " .. x) or "For a raid's key" end },
  l = { "Given to", "A gift for reaching level 60" }, o = { "Earned by", "For a profession skill" }, e = { "Earned by", "A portrait, for the level reached" },
  v = { "Won by", "For beating them in battle" }, a = { "First owned by", "It joined the collection" },
}
RG.ARCADE_FROM_SAY = SAY

-- ---------------------------------------------------------------------------
-- The back of the card
-- ---------------------------------------------------------------------------
local kb   -- the back, over the big card's place in the card window
local function placeWidth(k)   -- the turn: its width goes to an edge and back
  k = max(0.01, k)
  kb.tex:SetSize(kb.cw * k, kb.ch); kb.panel:SetSize(220 * kb.u * k, 308 * kb.u)
end
local function buildBack(detail)
  local u = U()
  local cw = detail.card.cw; local k = cw / 256
  kb = CreateFrame("Button", nil, detail); kb:SetSize(cw, detail.card.ch); kb:SetPoint("TOPLEFT", detail.card, "TOPLEFT", 0, 0)
  kb:SetFrameLevel(u.lv(detail) + 24); kb.cw, kb.ch, kb.u = cw, detail.card.ch, k
  kb.aura = kb:CreateTexture(nil, "BACKGROUND"); kb.aura:SetTexture(MEDIA .. "Glow"); kb.aura:SetBlendMode("ADD"); kb.aura:SetPoint("TOPLEFT", -40 * k, 40 * k); kb.aura:SetPoint("BOTTOMRIGHT", 40 * k, -40 * k)
  kb.tex = kb:CreateTexture(nil, "ARTWORK", nil, 0); kb.tex:SetPoint("CENTER"); kb.tex:SetTexCoord(0, 1, 0, CARD_V)
  kb.panel = kb:CreateTexture(nil, "ARTWORK", nil, 1); kb.panel:SetPoint("CENTER"); part(kb.panel, 0, 304, 440, 616)
  -- the front's own frame, for the first half of the turn (the real card holds a 3D model, which can't be squeezed)
  kb.front = {}
  for i = 1, 3 do local t = kb:CreateTexture(nil, "ARTWORK", nil, i); t:SetPoint("CENTER"); t:SetTexCoord(0, 1, 0, CARD_V); t:Hide(); kb.front[i] = t end
  kb.flash = kb:CreateTexture(nil, "OVERLAY", nil, 7); kb.flash:SetPoint("CENTER"); kb.flash:SetColorTexture(1, 0.96, 0.85, 1); kb.flash:SetBlendMode("ADD"); kb.flash:SetAlpha(0)
  local T = CreateFrame("Frame", nil, kb); T:SetAllPoints(kb); kb.words = T
  local function text(font, size, y, r, g, b, w)
    local t = u.fs(T, font, size * k); t:SetPoint("TOP", kb, "TOP", 0, -y * k); t:SetWidth((w or 188) * k); t:SetJustifyH("CENTER"); t:SetTextColor(r, g, b)
    t:SetShadowColor(0, 0, 0, 1); t:SetShadowOffset(0, -1)
    return t
  end
  local function rule(y) local t = T:CreateTexture(nil, "ARTWORK"); part(t, 448, 308, 360, 24); t:SetSize(176 * k, 11.7 * k); t:SetPoint("TOP", kb, "TOP", 0, -y * k); return t end
  T.name = text("title", 16, 42, 1, 0.86, 0.5); T.name:SetWordWrap(false)
  T.print = text("head", 10.5, 62, 0.86, 0.78, 0.62); T.print:SetWordWrap(false)
  T.r1 = rule(77)
  T.verb = text("head", 10, 95, 0.74, 0.66, 0.52)
  T.who = text("title", 20, 109, 1, 0.94, 0.78); T.who:SetWordWrap(false)
  T.day = text("body", 14.5, 134, 0.93, 0.88, 0.76)
  T.src = text("body", 13.5, 153, 0.86, 0.78, 0.6); T.src:SetSpacing(1)
  T.old = text("body", 15, 98, 0.95, 0.9, 0.78, 176); T.old:SetSpacing(2)
  T.marks = text("head", 10, 193, 1, 0.8, 0.4); T.marks:SetSpacing(3)
  T.r2 = rule(221)
  T.seal = T:CreateTexture(nil, "ARTWORK"); T.seal:SetTexture(MEDIA .. "GradeSeals"); T.seal:SetSize(46 * k, 46 * k); T.seal:SetPoint("TOP", kb, "TOP", 0, -236 * k)
  T.g = u.fs(T, "title", 19 * k, "OVERLAY", "OUTLINE"); T.g:SetPoint("CENTER", T.seal, "CENTER", 0, 0); T.g:SetTextColor(1, 0.95, 0.8)
  T.gname = text("head", 9.5, 285, 1, 0.86, 0.5, 190); T.gname:SetWordWrap(false)
  T.gday = text("body", 11, 298, 0.78, 0.72, 0.6, 190); T.gday:SetWordWrap(false)
  local function stat(x)
    local n = u.fs(T, "title", 24 * k); n:SetPoint("TOP", kb, "TOP", x * k, -240 * k); n:SetTextColor(1, 0.9, 0.6); n:SetShadowOffset(0, -1)
    local l = u.fs(T, "head", 8.5 * k); l:SetPoint("TOP", kb, "TOP", x * k, -270 * k); l:SetTextColor(0.74, 0.66, 0.52); l:SetJustifyH("CENTER")
    return { n = n, l = l, x = x }
  end
  T.s1, T.s2 = stat(-46), stat(46)
  kb:SetScript("OnClick", function() RG.ArcadeTurnCard(false) end)
  kb:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil); self.turning = nil end)
  kb:Hide()
end
local GRADE_CELL = { gold = 0, silver = 1, bronze = 2 }
local function plural(n, one) return n == 1 and one or (one:gsub("y$", "ie") .. "s") end
local function fillBack(c, f)
  local u, a = U(), store(); local T, k = kb.words, kb.u
  local key = keyOf(c)
  local slot = a.cards[key] or {}
  local have, all = slot[f] or 0, 0
  for i = 1, 5 do all = all + (slot[i] or 0) end
  local pname = RG.ArcadeFinishName and RG.ArcadeFinishName(c, f, u.FINISH[f][1]) or u.FINISH[f][1]
  -- the card back in use; a Gilded print's own gold one
  local frost = f == 5 and RG.ArcadeCanFrost and RG.ArcadeCanFrost(c)
  kb.tex:SetTexture(MEDIA .. (f == 5 and "GildedBack" or (RG.CardBackName and RG.CardBackName() or "Back")))
  if kb.tex.SetDesaturated then kb.tex:SetDesaturated(frost and true or false) end
  if frost then kb.tex:SetVertexColor(0.7, 0.88, 1) else kb.tex:SetVertexColor(1, 1, 1) end
  if frost then kb.aura:SetVertexColor(0.6, 0.85, 1, 0.5) elseif f == 5 then kb.aura:SetVertexColor(1, 0.78, 0.3, 0.5) else kb.aura:SetVertexColor(1, 0.8, 0.45, 0.16) end
  local tc = u.TIER[c.tier][3]
  u.fitText(T.name, c.name, 184 * k, 16 * k, 8 * k, "title")
  T.print:SetText((pname .. " print"):upper() .. "  ·  |cff" .. string.format("%02x%02x%02x", floor(tc[1] * 255), floor(tc[2] * 255), floor(tc[3] * 255)) .. u.TIER[c.tier][1]:upper() .. "|r")
  if RG.ArcadeFitLine then RG.ArcadeFitLine(T.print, 184 * k, 10.5 * k, 7 * k) end
  local h = RG.ArcadeCardFrom(key, f)
  local told = h ~= nil
  local old = ""
  if h then
    local say = SAY[h.src] or SAY.a
    T.verb:SetText(say[1]:upper())
    u.fitText(T.who, h.who or "You", 184 * k, 20 * k, 9 * k, "title")
    T.day:SetText(dayText(h.day) or "")
    T.src:SetText(type(say[2]) == "function" and say[2](h.arg) or say[2])
  elseif all == 0 then old = "You don't have this card yet.\n\n|cffc8bb9cIts first owner's name goes here.|r"
  elseif have == 0 and not (had[key] and had[key][f]) then old = "You don't have this print yet.\n\n|cffc8bb9cA print you own says where it came from.|r"
  else
    old = "Pulled before cards kept their history."
    local fact = oldFacts(a, c, f)
    local since = dayText(book(a).since)
    old = old .. "\n|cffc8bb9c" .. (fact and ("\n" .. fact) or (since and ("\nEvery new card has kept one since " .. since .. ".") or "")) .. "|r"
  end
  for _, t in ipairs({ T.verb, T.who, T.day, T.src }) do t:SetShown(told) end
  T.old:SetText(old); T.old:SetShown(not told)
  -- its marks
  local m = {}
  if a.first and (a.first[c.name] or 0) > 0 and have > 0 then m[#m + 1] = "|cffffd36bFIRST EDITION|r" end
  local mp = a.misprint and a.misprint[key .. ":" .. f] or 0
  if mp > 0 then m[#m + 1] = "|cffff9a5cMISPRINT" .. (mp > 1 and (" x" .. mp) or "") .. "|r" end
  if h and h.up and u.FINISH[h.up] then m[#m + 1] = "|cff9fd8ffCLIMBED FROM " .. u.FINISH[h.up][1]:upper() .. "|r" end
  T.marks:SetText(table.concat(m, #m > 2 and "\n" or "   ·   "))
  if #m == 2 and (T.marks:GetStringWidth() or 0) > 184 * k then T.marks:SetText(table.concat(m, "\n")) end
  if #m > 2 then T.marks:SetText(m[1] .. "   ·   " .. m[2] .. "\n" .. m[3]) end
  -- copies, and the best graded one
  local r
  for _, x in ipairs(RG.ArcadeGradeCases and RG.ArcadeGradeCases(key, f) or {}) do if not r then r = x end end
  local shown = r and RG.ArcadeGradeShown and RG.ArcadeGradeShown(key)
  if shown and shown.f == f then r = shown end
  T.s1.n:SetText(have); T.s1.l:SetText((plural(have, "copy") .. "\nof this print"):upper())
  T.s2.n:SetText(all); T.s2.l:SetText((plural(all, "copy") .. "\nin all"):upper())
  local x = r and 66 or 46
  for i, s in ipairs({ T.s1, T.s2 }) do
    local sx = (i == 1 and -x or x) * k
    s.n:ClearAllPoints(); s.n:SetPoint("TOP", kb, "TOP", sx, -(r and 238 or 250) * k); s.l:ClearAllPoints(); s.l:SetPoint("TOP", kb, "TOP", sx, -(r and 265 or 279) * k)
    if r then s.l:SetText((i == 1 and "this print" or "in all"):upper()) end
  end
  for _, t in ipairs({ T.seal, T.g, T.gname, T.gday }) do t:SetShown(r and true or false) end
  if r then
    local kind = RG.ArcadeGradeSeal(r.grade); local cell = GRADE_CELL[kind] or 2
    T.seal:SetTexCoord(cell * 0.25, (cell + 1) * 0.25, 0, 1); T.g:SetText(r.grade)
    T.gname:SetText("GRADED " .. RG.ArcadeGradeName(r.grade):upper())
    T.gday:SetText((r.when and r.when ~= "") and ((r.by and r.by ~= "?") and (r.when .. ", by " .. r.by) or r.when) or "")
    if RG.ArcadeFitLine then RG.ArcadeFitLine(T.gday, 186 * k, 11 * k, 7 * k) end
  end
end
local function hideFront(d) d.card:Hide(); if rawget(d, "slab") then d.slab:Hide() end end
local function frontBack(d)   -- (the case for a graded print, else the card)
  if RG.ArcadeGradeDetailRefresh and d.data then RG.ArcadeGradeDetailRefresh(d, d.data, d.finish) else d.card:Show() end
end
local function label(d) if rawget(d, "turnBtn") then d.turnBtn:SetText(d.turned and "Turn back" or "Turn over") end end
-- turn the big card over (on) or back: down to an edge, and out again on its other side
function RG.ArcadeTurnCard(on)
  local d = _G.WaypathArcadeCard
  if not (d and d:IsShown() and d.data) then return end
  if not kb then buildBack(d) end
  if on == nil then on = not d.turned end
  if kb.turning then return end
  d.turned = on and true or nil; label(d)
  if RG.ArcadeFx then RG.ArcadeFx("flip_common") end
  local function settle()
    kb:SetScript("OnUpdate", nil); kb.turning = nil; kb.flash:SetAlpha(0)
    for _, t in ipairs(kb.front) do t:Hide() end
    if d.turned then hideFront(d); placeWidth(1); kb.tex:Show(); kb.panel:Show(); kb.words:SetAlpha(1); kb.words:Show(); kb.aura:Show(); kb:Show()
    else kb:Hide(); frontBack(d) end
  end
  if on then fillBack(d.data, d.finish) end
  if calm() then settle() return end
  -- the front's picture frame stands in for the front (or the case's face for a graded one)
  local src = { d.card.body, d.card.win, d.card.edge }
  for i, t in ipairs(kb.front) do
    local s = src[i]
    local file = s and s.IsShown and s:IsShown() and s.GetTexture and s:GetTexture()
    t.on = file and true or false
    if file then t:SetTexture(file); if s.GetVertexColor then t:SetVertexColor(s:GetVertexColor()) end end
  end
  kb.turning = true; hideFront(d)
  kb.words:Hide(); kb.aura:Hide(); kb:Show()
  local HALF, t = 0.14, 0
  local function side(back, w)
    kb.tex:SetShown(back); kb.panel:SetShown(back)
    for _, x in ipairs(kb.front) do x:SetShown(not back and x.on); if not back then x:SetSize(kb.cw * max(0.01, w), kb.ch) end end
    if back then placeWidth(w) end
    kb.flash:SetSize(kb.cw * max(0.01, w), kb.ch); kb.flash:SetAlpha(0.16 * (1 - w))
  end
  side(not on, 1)
  kb:SetScript("OnUpdate", function(_, dt)
    t = t + dt
    if t < HALF then side(not on, math.cos(t / HALF * math.pi / 2))
    elseif t < HALF * 2 then side(on, math.sin((t - HALF) / HALF * math.pi / 2))
    elseif on and t < HALF * 2 + 0.18 then   -- (then the words come up in the metal)
      if not kb.words:IsShown() then side(true, 1); kb.words:Show(); kb.aura:Show() end
      kb.words:SetAlpha((t - HALF * 2) / 0.18)
    else settle() end
  end)
end

-- in the card window: "Turn over" beside "Add to batch", and a click on the card itself
do
  local base = RG.ArcadeGradeDetailBuild
  RG.ArcadeGradeDetailBuild = function(detail, ...)
    if base then base(detail, ...) end
    local u = U()
    detail.turnBtn = u.gbtn(detail, "Turn over", 92, 26, function() RG.ArcadeTurnCard() end)
    detail.turnBtn:SetPoint("TOPLEFT", detail, "TOPLEFT", 30, -432)
    if detail.gradeBatch then detail.gradeBatch:SetWidth(134); detail.gradeBatch:ClearAllPoints(); detail.gradeBatch:SetPoint("LEFT", detail.turnBtn, "RIGHT", 4, 0) end
    detail.turnBtn:HookScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Turn the card over", 1, 0.9, 0.6)
      GameTooltip:AddLine("Its back says who first got it, when, and where it came from. Clicking the card does the same.", 1, 1, 1, true); GameTooltip:Show()
    end)
    detail.turnBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)
    if not rawget(detail.card, "onCard") then detail.card.onCard = function(_, btn) if btn ~= "RightButton" then RG.ArcadeTurnCard(true) end end end
    detail:HookScript("OnHide", function(self) self.turned = nil; if kb then kb:Hide() end end)
  end
  local refresh = RG.ArcadeGradeDetailRefresh
  RG.ArcadeGradeDetailRefresh = function(detail, c, f, ...)
    if refresh then refresh(detail, c, f, ...) else detail.card:Show() end
    local slab = rawget(detail, "slab")
    if slab and not rawget(slab, "turns") then
      slab.turns = true; slab:EnableMouse(true)
      slab:HookScript("OnMouseUp", function(_, btn) if btn ~= "RightButton" then RG.ArcadeTurnCard(true) end end)
    end
    -- another card starts face up; another print of the same card stays on its back
    if detail.turned and detail.turnedOf and detail.turnedOf ~= c then detail.turned = nil; if kb then kb:Hide() end end
    detail.turnedOf = c
    label(detail)
    if detail.turned and kb and not kb.turning then fillBack(c, f); hideFront(detail); kb:Show()
    elseif kb and kb.turning then hideFront(detail) end
  end
end

-- ---------------------------------------------------------------------------
-- Display pieces: a.shelf = { p = { [place] = "day|who" } }; "day" alone: the set was already finished when first looked at
-- ---------------------------------------------------------------------------
local NAMES   -- the places, in the Sets page's order: dungeons, raids, holidays
local setAt = {}
local function places()
  local u = U(); if not (u and u.getSets) then return {} end
  local sets = u.getSets()
  if NAMES and NAMES.from == sets then return NAMES end
  NAMES = { from = sets }; setAt = {}
  for pass = 1, 3 do
    for _, s in ipairs(sets) do
      local kind = s.holiday and 3 or (s.raid and 2 or 1)
      if s.dungeon and not s.soon and #s.cards > 0 and kind == pass then NAMES[#NAMES + 1] = s.name; setAt[s.name] = s end
    end
  end
  return NAMES
end
-- the cards that count for a place, and how many you have. A set with Gilded prints: each card that can be Gilded, in
-- Gilded. A holiday that has none: its cards in Holo or better, and its Elders (only ever Common) in any print
local function progress(name)
  places()
  local s, a = setAt[name], store(); if not (s and a) then return 0, 0 end
  local gild, frost = false, false
  for _, c in ipairs(s.cards) do if RG.ArcadeCanGild(c) then gild = true; if RG.ArcadeCanFrost and RG.ArcadeCanFrost(c) then frost = true end end end
  local have, n = 0, 0
  for _, c in ipairs(s.cards) do
    local slot = a.cards[keyOf(c)]
    if gild then
      if RG.ArcadeCanGild(c) then n = n + 1; if slot and (slot[5] or 0) > 0 then have = have + 1 end end
    elseif c.tier ~= 7 then
      n = n + 1
      for f = c.field and 1 or 3, 5 do if slot and (slot[f] or 0) > 0 then have = have + 1 break end end
    end
  end
  return have, n, gild and (frost and "Frostbound" or "Gilded") or "Holo"
end
RG.ArcadePieceProgress = progress
function RG.ArcadePiece(name)
  local a = store(); local v = a and type(a.shelf) == "table" and type(a.shelf.p) == "table" and a.shelf.p[name]
  if type(v) ~= "string" then return nil end
  local d, w = v:match("^(%d+)|?(.*)$")
  return { day = d, who = w ~= "" and w or nil }
end
local function earn(a, name, who)
  a.shelf = type(a.shelf) == "table" and a.shelf or {}
  a.shelf.p = type(a.shelf.p) == "table" and a.shelf.p or {}
  if a.shelf.p[name] then return false end
  local have, n = progress(name)
  if n == 0 or have < n then return false end
  a.shelf.p[name] = today() .. (who and ("|" .. who) or "")
  return true
end
local GOLD = { 1, 0.82, 0.35 }
RG.ARCADE_STAGES = RG.ARCADE_STAGES or {}
RG.ARCADE_STAGES.gilded = { "Gilded", "every card Gilded", GOLD }   -- (named, not numbered: the sets' own three stages stay three)
local function celebrate(list)
  local text = "Its display piece now stands on your shelf"
  local rv = _G.WaypathArcadePack
  if rv and rv:IsShown() and RG.ArcadeStageCelebrate then
    RG.ArcadeStageCelebrate({ { name = #list > 1 and (list[1] .. " and " .. (#list - 1) .. " more") or list[1], stage = "gilded", text = text } })
  elseif RG.ArcadeAnnounce then for _, n in ipairs(list) do RG.ArcadeAnnounce("Display piece", n, text .. ": Sets, Shelf", GOLD) end end
  if RG.ArcadeRefresh then RG.ArcadeRefresh(true) end
end
-- cards just got a new print: is one of their places finished?
checkPlaces = function(cards)
  local a = store(); if not a then return end
  if type(a.shelf) ~= "table" then return end   -- (before the first look at login: that one says it quietly)
  places()
  local seen, won = {}, {}
  for c in pairs(cards) do
    local n = c.dun
    if n and setAt[n] and not seen[n] then seen[n] = true; if earn(a, n, me()) then won[#won + 1] = n end end
  end
  if #won > 0 then
    if RG.ArcadeAfterReveal then RG.ArcadeAfterReveal(function() celebrate(won) end) else celebrate(won) end
  end
end
-- at login: sets finished before there was a shelf, all in one line of chat
local function firstLook()
  local a = ready(); if not a then return end
  local new = {}
  a.shelf = type(a.shelf) == "table" and a.shelf or {}
  for _, n in ipairs(places()) do if earn(a, n) then new[#new + 1] = noThe(n) end end
  if #new > 0 and RG.Print and not (RG.db and RG.db.arcade == false) then
    RG.Print("|cffffd36bWaypath Cards:|r " .. (#new == 1 and "a display piece stands" or (#new .. " display pieces stand")) .. " on your shelf for " .. (#new == 1 and "a set" or "sets") .. " you had already finished: "
      .. table.concat(new, ", ", 1, min(4, #new)) .. (#new > 4 and (" and " .. (#new - 4) .. " more") or "") .. ". See Cards, Sets, Shelf.")
  end
  return new
end
RG.ArcadeShelfLook = firstLook

-- the picture of a place's boss: file, corners, and how wide it is for its height
local function boss(name)
  if RG.BossCell then
    local ok, f, l, r, t, b, ratio = pcall(RG.BossCell, name)
    if ok and f and l then return f, l, r, t, b, ratio or 1 end   -- (its cells are square)
  end
end
local PLINTH = { arcane = 0, coral = 1, dragon = 2, dwarf = 3, elven = 4, gear = 5, gothic = 6, jungle = 7, lava = 8, orc = 9, prison = 10, scarlet = 11, thorn = 12, timber = 13, troll = 14, vine = 15, gift = 16 }
local function kitOf(name)
  local k = RG.PACK_KIT and RG.PACK_KIT[name]
  local s = setAt[name]
  return k and k[1] or (s and s.holiday and "gift" or "gothic"), k and k[3]
end

-- (names too long for a brass plate)
local PLATE = { ["Excavation Site: Wetlands"] = "Wetlands Excavation", ["Midsummer Fire Festival"] = "Midsummer Fire", ["Feast of Winter Veil"] = "Winter Veil", ["The Temple of Atal'Hakkar"] = "Atal'Hakkar" }
-- how many of its cell's 256 dots a boss floats above the bottom, so that everyone stands on the plinth (art_keepsake.py feet)
local FOOT = { ["Blackfathom Deeps"] = 44, ["Excavation Site: Wetlands"] = 25, ["Alcaz Prison"] = 64, ["The Temple of Atal'Hakkar"] = 31, ["The Shaper's Terrace"] = 17, ["Onyxia's Lair"] = 52, ["Lunar Festival"] = 10 }
local shelf
local PER, ROWH, NICHE, Y0 = 10, 211.5, 722 / 5, 206
local function buildPiece(parent, u, i)
  local col, row = (i - 1) % 5, floor((i - 1) / 5)
  local b = CreateFrame("Button", nil, parent); b:SetSize(NICHE, ROWH)
  b:SetPoint("TOPLEFT", parent, "TOPLEFT", 34 + col * NICHE, -(Y0 + row * ROWH))
  local function tex(layer, sub, add) local t = b:CreateTexture(nil, layer, nil, sub); if add then t:SetBlendMode("ADD") end; return t end
  -- the light behind: a warm glow in the niche of an earned piece, and turning rays while you point at it
  b.glow = tex("BACKGROUND", 1, true); b.glow:SetTexture(MEDIA .. "Soft"); b.glow:SetSize(120, 150); b.glow:SetPoint("BOTTOM", b, "TOP", 0, -166)
  b.halo = tex("BACKGROUND", 2, true); b.halo:SetTexture(MEDIA .. "Glow"); b.halo:SetSize(150, 150); b.halo:SetPoint("CENTER", b, "TOP", 0, -76); b.halo:SetAlpha(0)
  b.raysClip = CreateFrame("Frame", nil, b); b.raysClip:SetPoint("TOPLEFT", 11, -14); b.raysClip:SetPoint("BOTTOMRIGHT", b, "TOPRIGHT", -11, -167); b.raysClip:SetFrameLevel(max(0, u.lv(b)))
  if b.raysClip.SetClipsChildren then b.raysClip:SetClipsChildren(true) end
  b.rays = b.raysClip:CreateTexture(nil, "BACKGROUND", nil, 3); b.rays:SetTexture(MEDIA .. "Rays"); b.rays:SetBlendMode("ADD"); b.rays:SetSize(190, 190); b.rays:SetPoint("CENTER", b, "TOP", 0, -78); b.rays:SetAlpha(0)
  local F = CreateFrame("Frame", nil, b); F:SetAllPoints(b); F:SetFrameLevel(u.lv(b) + 2); b.F = F
  b.plinth = F:CreateTexture(nil, "ARTWORK", nil, 0); b.plinth:SetTexture(MEDIA .. "KeepsakePlinths"); b.plinth:SetSize(122.4, 76.8); b.plinth:SetPoint("BOTTOM", b, "TOP", 0, -177)
  b.shade = F:CreateTexture(nil, "ARTWORK", nil, 1); b.shade:SetTexture(MEDIA .. "Soft"); b.shade:SetVertexColor(0, 0, 0, 0.75); b.shade:SetSize(84, 12); b.shade:SetPoint("CENTER", b, "TOP", 0, -123)
  -- a thin light round a dark figure, so its outline reads (the same picture behind it, a little larger)
  b.rim = {}
  for k, o in ipairs({ { -1, 0 }, { 1, 0 }, { 0, 1 } }) do b.rim[k] = F:CreateTexture(nil, "ARTWORK", nil, 2); b.rim[k].o = o; b.rim[k]:SetBlendMode("ADD") end
  b.boss = F:CreateTexture(nil, "ARTWORK", nil, 3)
  b.lit = F:CreateTexture(nil, "ARTWORK", nil, 4); b.lit:SetBlendMode("ADD"); b.lit:SetAlpha(0)
  b.plate = F:CreateTexture(nil, "ARTWORK", nil, 5); part(b.plate, 448, 340, 272, 72); b.plate:SetSize(136, 36); b.plate:SetPoint("CENTER", b, "TOP", 0, -190.5)
  b.name = u.fs(F, "head", 9.5); b.name:SetPoint("CENTER", b.plate, "CENTER", -1, 6.5); b.name:SetWordWrap(false)
  b.sub = u.fs(F, "body", 9.5); b.sub:SetPoint("CENTER", b.plate, "CENTER", -1, -6); b.sub:SetWordWrap(false)
  for _, t in ipairs({ b.name, b.sub }) do t:SetShadowOffset(0, -1) end
  b:SetScript("OnEnter", function(self)
    self.over = true
    self:SetScript("OnUpdate", self.anim)
    local n = self.place; if not n then return end
    local p = RG.ArcadePiece(n)
    local have, total, print = progress(n)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(n, 1, 0.86, 0.45)
    if p then
      local d = dayText(p.day)
      if p.who then GameTooltip:AddLine("Finished by " .. p.who .. (d and (" on " .. d) or "") .. ".", 1, 1, 1, true)
      else GameTooltip:AddLine("This set was already finished when the shelf went up" .. (d and (", on " .. d) or "") .. ".", 1, 1, 1, true) end
      GameTooltip:AddLine("A display piece stays yours, whatever happens to the cards.", 0.8, 0.75, 0.62, true)
    else
      GameTooltip:AddLine(have .. " of " .. total .. (print == "Holo" and " cards in Holo or better" or (" " .. print .. " cards")), 1, 1, 1)
      GameTooltip:AddLine(print == "Holo" and "This holiday has no Gilded prints: own its cards in Holo or better (an Elder in any print) to earn its display piece."
        or ("Own every card of this set in its " .. print .. " print to earn its display piece." .. (print == "Gilded" and " Cards that can't be Gilded don't count." or "")), 0.8, 0.75, 0.62, true)
    end
    GameTooltip:AddLine("Click: open the set in the Album", 0.9, 0.75, 0.4); GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) self.over = false; GameTooltip:Hide() end)
  b:SetScript("OnHide", function(self) self.over = false; self.k = 0; self:Glow(0); self:SetScript("OnUpdate", nil) end)
  b:SetScript("OnClick", function(self) if self.place and RG.ArcadeOpenAlbum then RG.ArcadeOpenAlbum(self.place) end end)
  b.k, b.spin = 0, 0
  function b:Glow(k)
    local w = self.earned and 1 or 0.35
    self.halo:SetAlpha(0.5 * k * w); self.rays:SetAlpha(0.42 * k * w); self.lit:SetAlpha(self.earned and 0.28 * k or 0)
  end
  b.anim = function(self, dt)
    self.k = self.over and min(1, self.k + dt / 0.25) or max(0, self.k - dt / 0.35)
    self:Glow(self.k)
    if self.rays.SetRotation and not calm() then self.spin = (self.spin + dt * 0.18) % 6.2832; self.rays:SetRotation(self.spin) end
    if self.k <= 0 and not self.over then self:SetScript("OnUpdate", nil) end
  end
  return b
end
local function paintPiece(b, name)
  local u = U()
  b.place = name
  local p = name and RG.ArcadePiece(name)
  b.earned = p and true or false
  if not name then b:Hide() return end
  local kit, acc = kitOf(name)
  local cell = PLINTH[kit] or PLINTH.gothic
  local x, y = cell % 5 * 204, floor(cell / 5) * 128
  b.plinth:SetTexCoord((x + 0.5) / 1024, (x + 203.5) / 1024, (y + 0.5) / 512, (y + 127.5) / 512)
  local f, l, r, t, bt, ratio = boss(name)
  if not f then f, l, r, t, bt, ratio = MEDIA .. "Medal", 0, 1, 0, 1, 1 end
  local w, h = 126, 126 / ratio
  if h > 112 then h = 112; w = h * ratio end
  local y = -125 - max(0, (FOOT[name] or 7) - 7) / 256 * h
  b.boss:ClearAllPoints(); b.boss:SetPoint("BOTTOM", b, "TOP", 0, y); b.boss:SetSize(w, h)
  for _, x2 in ipairs({ b.boss, b.lit, b.rim[1], b.rim[2], b.rim[3] }) do x2:SetTexture(f); x2:SetTexCoord(l, r, t, bt) end
  b.lit:ClearAllPoints(); b.lit:SetAllPoints(b.boss)
  for _, m in ipairs(b.rim) do m:SetSize(w, h); m:ClearAllPoints(); m:SetPoint("BOTTOM", b, "TOP", m.o[1], y + m.o[2]); m:SetShown(not b.earned); m:SetVertexColor(1, 0.72, 0.4, 0.3) end
  local tone = acc or { 1, 0.8, 0.5 }
  b.glow:SetVertexColor(1, 0.8, 0.5, b.earned and 0.5 or 0.34)
  b.halo:SetVertexColor(tone[1], tone[2], tone[3]); b.rays:SetVertexColor(1, 0.86, 0.55)
  local g = b.earned and 1 or 0.3
  b.plinth:SetVertexColor(g, g, g); if b.plinth.SetDesaturated then b.plinth:SetDesaturated(not b.earned) end
  if b.earned then b.boss:SetVertexColor(1, 1, 1) else b.boss:SetVertexColor(0.02, 0.015, 0.02) end
  if b.plate.SetDesaturated then b.plate:SetDesaturated(not b.earned) end
  local d = b.earned and 1 or 0.24
  b.plate:SetVertexColor(d, d * (b.earned and 1 or 0.92), d * (b.earned and 1 or 0.84))
  if b.earned then
    b.name:SetTextColor(0.2, 0.11, 0.02); b.sub:SetTextColor(0.27, 0.16, 0.04)
    b.name:SetShadowColor(1, 0.92, 0.66, 0.35); b.sub:SetShadowColor(1, 0.92, 0.66, 0.35)
  else
    b.name:SetTextColor(0.86, 0.78, 0.62); b.sub:SetTextColor(0.72, 0.65, 0.52)
    b.name:SetShadowColor(0, 0, 0, 0.9); b.sub:SetShadowColor(0, 0, 0, 0.9)
  end
  u.fitText(b.name, PLATE[name] or noThe(name), 116, 10.5, 7, "head")
  local line
  if p then line = (p.who and (p.who .. ", ") or "by ") .. (dayText(p.day, true) or "")
  else local have, total, print = progress(name); line = have .. " of " .. total .. " " .. (print == "Holo" and "in Holo" or print) .. " cards"; if print == "Holo" then line = have .. " of " .. total .. " in Holo" end end
  u.fitText(b.sub, line, 116, 10, 7, "body")
  b:Glow(b.k); b:Show()
end
local function buildShelf(frame, u)
  shelf = CreateFrame("Frame", nil, frame); shelf:SetAllPoints(frame); shelf:SetFrameLevel(u.lv(frame) + 4)
  shelf.back = u.gbtn(shelf, "<  Sets", 78, 24, function() RG.ArcadeView.mode = "sets"; RG.ArcadeRefresh(true) end); shelf.back:SetPoint("TOPLEFT", 34, -160)
  shelf.count = u.fs(shelf, "body", 13); shelf.count:SetPoint("TOPRIGHT", -36, -164); shelf.count:SetTextColor(0.85, 0.78, 0.6)
  shelf.how = u.fs(shelf, "body", 12.5); shelf.how:SetPoint("LEFT", shelf.back, "RIGHT", 14, 0); shelf.how:SetWidth(500); shelf.how:SetJustifyH("LEFT"); shelf.how:SetTextColor(0.82, 0.75, 0.6)
  shelf.how:SetText("Own a place's whole set in Gilded, and its boss stands here for good.")
  for r = 0, 1 do
    local t = shelf:CreateTexture(nil, "BACKGROUND", nil, 2); part(t, 0, 0, 1024, 300); t:SetSize(722, ROWH); t:SetPoint("TOPLEFT", 34, -(Y0 + r * ROWH))
  end
  shelf.b = {}
  for i = 1, PER do shelf.b[i] = buildPiece(shelf, u, i) end
  shelf.prev = u.gbtn(shelf, "<", 36, 24, function() local v = RG.ArcadeView; v.shelfPage = max(1, (v.shelfPage or 1) - 1); RG.ArcadeRefresh(true) end); shelf.prev:SetPoint("BOTTOM", 230, 58)
  shelf.next = u.gbtn(shelf, ">", 36, 24, function() local v = RG.ArcadeView; v.shelfPage = (v.shelfPage or 1) + 1; RG.ArcadeRefresh(true) end); shelf.next:SetPoint("BOTTOM", 330, 58)
  shelf.pageT = u.fs(shelf, "head", 14); shelf.pageT:SetPoint("BOTTOM", 280, 62); shelf.pageT:SetTextColor(1, 0.933, 0.709)
end
local function earnedCount() local n = 0; for _, p in ipairs(places()) do if RG.ArcadePiece(p) then n = n + 1 end end return n end

RG.ArcadeViewHooks = RG.ArcadeViewHooks or {}
table.insert(RG.ArcadeViewHooks, function(view, ct)
  local u, frame = U(), ct.frame
  -- the way in: the free end of the Sets page's row of sections
  local go = rawget(frame, "shelfBtn")
  if not go then
    go = u.gbtn(frame, "Shelf", 70, 24, function() view.mode = "shelf"; view.shelfPage = nil; RG.ArcadeRefresh(true) end)
    go:SetPoint("TOPRIGHT", -34, -160)
    go:HookScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Display shelf", 1, 0.9, 0.6)
      GameTooltip:AddLine("A statue for every dungeon, raid and holiday whose whole set you own in Gilded.", 1, 1, 1, true)
      GameTooltip:AddLine(earnedCount() .. " of " .. #places() .. " earned", 0.9, 0.75, 0.4); GameTooltip:Show()
    end)
    go:HookScript("OnLeave", function() GameTooltip:Hide() end)
    frame.shelfBtn = go
  end
  go:SetShown(view.mode == "sets")
  local on = view.mode == "shelf"
  if not shelf then if not on then return end; buildShelf(frame, u) end
  shelf:SetShown(on)
  if not on then return end
  local list = places()
  local got = earnedCount()
  local pages = max(1, math.ceil(#list / PER))
  if not view.shelfPage then   -- (opens where a piece stands, if any does)
    view.shelfPage = 1
    for i, n in ipairs(list) do if RG.ArcadePiece(n) then view.shelfPage = math.ceil(i / PER) break end end
  end
  view.shelfPage = max(1, min(pages, view.shelfPage))
  for i, b in ipairs(shelf.b) do paintPiece(b, list[(view.shelfPage - 1) * PER + i]) end
  shelf.count:SetText("|cffffd36b" .. got .. "|r of " .. #list .. " pieces")
  shelf.pageT:SetText(view.shelfPage .. " / " .. pages); shelf.prev:SetEnabled(view.shelfPage > 1); shelf.next:SetEnabled(view.shelfPage < pages)
  if frame.modes and frame.modes.sets then frame.modes.sets:SetActive(true) end
  if type(rawget(frame, "look")) == "table" and frame.look.name then frame.look.name:SetText("Display shelf") end
end)
function RG.ArcadeShelfOpen()
  if RG.ShowArcade then RG.ShowArcade() end
  local v = RG.ArcadeView; if not v then return end
  v.mode = "shelf"; v.shelfPage = nil
  RG.ArcadeRefresh(true)
end

-- ---------------------------------------------------------------------------
-- Login, and the messages that bring a card
-- ---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_LOGOUT", "CHAT_MSG_ADDON" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, prefix, text, _, sender)
  if event == "CHAT_MSG_ADDON" then
    if RG.IsSecret and (RG.IsSecret(prefix) or RG.IsSecret(text) or RG.IsSecret(sender)) then return end
    local ops = type(prefix) == "string" and MAIL[prefix]
    local src = ops and type(text) == "string" and ops[text:match("^(%u+)|") or ""]
    if not (src and type(sender) == "string") or short(sender) == me() then return end
    if not pcall(ready) then return end
    mail = { short(sender), clockNow() }
    local function after()
      -- booked a moment ago by the trade's own code, without a name: the sender is who it came from
      local a = store(); if not a then return end
      if wait and mail and wait[3] == mail[2] then
        local line = lineOf(a, wait[1], wait[2]); local b = book(a)
        if line and line:match(",[tg]$") then
          local s = b.c[wait[1]]; local i, j = s:find(line, 1, true)
          if i then b.c[wait[1]] = s:sub(1, j) .. nameAt(b, short(sender), true) .. s:sub(j + 1) end
        end
      end
      wait = nil
      sweep(src, short(sender))
    end
    pcall(after)
    if C_Timer and C_Timer.After then C_Timer.After(0, function() pcall(after) end) end
  elseif event == "PLAYER_LOGIN" then
    pcall(ready)
    if C_Timer and C_Timer.After then C_Timer.After(9, function() pcall(firstLook) end) end
  elseif event == "PLAYER_LOGOUT" then
    pcall(function() if ready() then sweep("a") end end)
  end
end)

do
  local base = SlashCmdList and SlashCmdList.WAYPATH
  if base then
    SlashCmdList.WAYPATH = function(msg)
      local cmd = (msg or ""):match("^%s*(%S+)")
      if cmd and cmd:lower() == "shelf" then RG.ArcadeShelfOpen() return end
      return base(msg)
    end
  end
end
