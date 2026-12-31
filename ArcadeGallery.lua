-- Waypath+ cards: the gallery (ArcadeGalleryCards.lua, made by tools/arcade/gallery.py). How its cards are found and shown:
--   Secret rares: any pack can hold one, very rarely. Nothing in the add-on tells of a secret card until you own it: it isn't in the card
--     list (RG.ARCADE_CARDS) at all before that, so no total, search, Album page or trade can give it away.
--   Alternate paintings: a second picture of a famous card. It plays as that card, and the two share one place in a deck.
--   Grand paintings: nine cards that make one picture. The Album page shows it whole, with the pieces you have.
--   Mounts and Beasts come at a run, Dragonflights stand in their flight's sparks, Relics hang in the air (ArcadeRoad.lua moves them).
--   Old School, Heroes and Villains, Grand Paintings and those three: sets of their own, in every pack (as the road sets); a pack of only their cards is for sale too.
-- How they are painted is in ArcadeRoad.lua; the pack fronts are Media/Arcade/GalleryPacks.blp (tools/arcade/gallery_packs.py).
local _, RG = ...
local MEDIA = "Interface\\AddOns\\Waypath\\Media\\Arcade\\"
local ALT, SECRET = "Alternate Art", "Secret Rares"
local ALT_OF = RG.ARCADE_ALT_OF or {}
RG.ARCADE_ALT_RATE = 1 / 200        -- each card of any pack: this chance to be an alternate painting (about 1 pack of five in 40)
RG.ARCADE_ALT_TWIN = 1 / 6          -- and a card that has one comes in its other painting this often
RG.ARCADE_SECRET_RATE = 1 / 600     -- (about 1 pack of five in 120; nothing in the game says so)

-- ---------------------------------------------------------------------------
-- Secret rares
-- ---------------------------------------------------------------------------
local secrets, byName = {}, {}
for i, d in ipairs(RG.ARCADE_SECRETS or {}) do
  local c = { kind = d[1], name = d[2], tier = d[3], ref = d[4], text = d[5], dun = d[6], bound = d[8], key = d[9], secret = i, id = 900000 + i, road = RG.ARCADE_ROAD and RG.ARCADE_ROAD[d[9]] }
  secrets[i] = c; byName[c.key] = c
end
function RG.ArcadeSecretCard(n) return secrets[n] end          -- (by its number: how a duel names it to the other player's client)
function RG.ArcadeSecretByKey(k) return byName[k] end
-- put a secret card in the card list: when you pull it, and at login for those you have
local cards, keys
function RG.ArcadeSecretShow(c)
  if not (cards and c) or c.found then return end
  c.id, c.found = #cards + 1, true; cards[c.id] = c; keys[c.key] = c
  RG.__secretCards = (RG.__secretCards or 0) + 1
end
function RG.ArcadeSecretSync(a, list, byKey)
  cards, keys = list, byKey
  for _, c in ipairs(secrets) do if type(a.cards) == "table" and type(a.cards[c.key]) == "table" then RG.ArcadeSecretShow(c) end end
end

-- ---------------------------------------------------------------------------
-- What a pack's card can turn into (Arcade.lua asks for each card it rolls, but for a Mythic)
-- ---------------------------------------------------------------------------
local altBy, alts
local function altList(byKey)
  if alts then return alts end
  alts, altBy = {}, {}
  for k, base in pairs(ALT_OF) do local c = byKey[k]; if c then alts[#alts + 1] = c; altBy[base] = c end end
  table.sort(alts, function(x, y) return x.id < y.id end)
  return alts
end
-- the card, or the one it is swapped for; meta.special: one to a pack
function RG.ArcadeGallerySwap(a, c, byKey, meta)
  if meta.special or c.tier == 7 or c.kind == 4 then return c end
  local rnd = math.random
  if #secrets > 0 and rnd() < RG.ARCADE_SECRET_RATE then
    local new = {}
    for _, s in ipairs(secrets) do if not s.found then new[#new + 1] = s end end   -- (one you haven't found, while there are any)
    local s = #new > 0 and new[rnd(#new)] or secrets[rnd(#secrets)]
    RG.ArcadeSecretShow(s)
    if s.found then meta.special = "secret"; return s end
  end
  local list = altList(byKey)
  if #list > 0 then
    local twin = altBy[c.key or c.name]
    if twin and rnd() < RG.ARCADE_ALT_TWIN then meta.special = "alt"; return twin end
    if rnd() < RG.ARCADE_ALT_RATE then meta.special = "alt"; return list[rnd(#list)] end
  end
  return c
end
-- the least print one of these comes in: a secret card is always a Holo or better, an alternate painting a Rare print or better
function RG.ArcadeGalleryLeast(c) return c.secret and 3 or (ALT_OF[c.key or ""] and 2) or 1 end
-- a card that can't be made for coins: it has to be found
function RG.ArcadeFoundOnly(c) return c and (c.secret or ALT_OF[c.key or ""]) and true or false end

-- ---------------------------------------------------------------------------
-- The Album: a page of the alternate paintings, and one of the secrets you have found (Arcade.lua's getSets adds these)
-- ---------------------------------------------------------------------------
function RG.ArcadeGallerySets(CARDS)
  local alt, sec = {}, {}
  for _, c in ipairs(CARDS) do if c.dun == ALT then alt[#alt + 1] = c elseif c.secret then sec[#sec + 1] = c end end
  local out = {}
  if #alt >= 3 then out[#out + 1] = { name = ALT, cards = alt, gallery = "alt", reward = math.min(100, 10 + 3 * #alt) } end
  if #sec > 0 then out[#out + 1] = { name = SECRET, cards = sec, gallery = "secret", secret = true, reward = 0 } end
  return out
end
RG.ArcadeTipHooks = RG.ArcadeTipHooks or {}
table.insert(RG.ArcadeTipHooks, function(c)
  if not c then return false end
  if c.secret then GameTooltip:AddLine("Found in a pack. It is in no list.", 0.8, 0.7, 1, true); return true end
  if ALT_OF[c.key or ""] then GameTooltip:AddLine("An alternate painting: now and then, in any pack. It plays as " .. c.name .. ", and shares its place in a deck", 0.55, 0.8, 1, true); return true end
  return false
end)

-- ---------------------------------------------------------------------------
-- The six sets: their fronts, colours and words
-- ---------------------------------------------------------------------------
local PACKS = { "Old School", "Heroes and Villains", "Grand Paintings", "Mounts and Beasts", "Dragonflights", "Relics" }
local AT = {}
for i, n in ipairs(PACKS) do if RG.ArcadeRoadSet and RG.ArcadeRoadSet(n) then AT[n] = i end end
local function px(i, x, y, w, h) return MEDIA .. (i > 3 and "GalleryPacks2" or "GalleryPacks"), (x + 1) / 1024, (x + w - 1) / 1024, (y + 1) / 1024, (y + h - 1) / 1024 end
do
  local front, boss = RG.PackCell, RG.BossCell
  function RG.PackCell(name) local i = AT[name or ""]; if i then return px(i, (i - 1) % 3 * 256, 0, 256, 384) end; if front then return front(name) end end
  function RG.BossCell(name) local i = AT[name or ""]; if i then return px(i, (i - 1) % 3 * 170, 384, 170, 170) end; if boss then return boss(name) end end
end
RG.PACK_KIT = RG.PACK_KIT or {}
RG.ARCADE_THEMES = RG.ARCADE_THEMES or {}
for n, t in pairs({
  ["Old School"] = { { "orc", { 0.5, 0.1, 0.08 }, { 0.98, 0.81, 0.27 } }, "Thrall", "First Print: Thrall", "plain, sturdy cards from another time", "Famous cards as they would have been printed long ago, in few inks and starry foil." },
  ["Heroes and Villains"] = { { "arcane", { 0.12, 0.11, 0.16 }, { 0.78, 0.8, 0.95 } }, "Paladin", "Hero: Paladin", "two heroes for each class, and those they fight", "Two heroes for each class in its own colors, and black cards that light up under your mouse." },
  ["Grand Paintings"] = { { "elven", { 0.35, 0.14, 0.06 }, { 1, 0.78, 0.4 } }, "Ragnaros", "Painting: Ragnaros", "nine cards, one picture", "Six raids and four great battles, each one painting of nine cards." },
  ["Mounts and Beasts"] = { { "timber", { 0.3, 0.17, 0.08 }, { 1, 0.8, 0.46 } }, "Black War Wolf", "Beast: King Mosh", "at a run, straight at you", "Famous mounts, rare cats, wolves and stranger things, all of them moving." },
  ["Dragonflights"] = { { "dragon", { 0.28, 0.06, 0.05 }, { 1, 0.62, 0.32 } }, "Onyxia", "Flight: Alexstrasza", "five flights, each in its own fire", "Red, green, blue, bronze and black: five dragons of each flight, from the whelp to its leader." },
  ["Relics"] = { { "arcane", { 0.16, 0.1, 0.05 }, { 1, 0.86, 0.5 } }, "Ragnaros", "Relic: Thunderfury", "famous weapons, painted large", "Twenty weapons everybody knows, hanging in their own light." },
}) do
  if AT[n] then
    RG.PACK_KIT[n] = t[1]; RG.ARCADE_THEMES[n] = { about = t[4], has = t[5] }
    if RG.ARCADE_ROAD_SHOW then RG.ARCADE_ROAD_SHOW[n] = t[3] end
  end
end

-- the two Album pages without packs: their picture is a card of theirs (UIParts.lua's PlaceArt)
if RG.ARCADE_ROAD_SHOW then
  RG.ARCADE_ROAD_SHOW[ALT] = "Alt: Thrall"
  RG.ARCADE_ROAD_SHOW[SECRET] = "Secret: The Ashbringer"
end

-- ---------------------------------------------------------------------------
-- A grand painting, whole: the nine pieces side by side, those you don't have in the dark
-- ---------------------------------------------------------------------------
local MURALS = { "Molten Core", "Blackwing Lair", "Naxxramas", "Zul'Gurub", "Ruins of Ahn'Qiraj", "Temple of Ahn'Qiraj", "The Dark Portal", "Mount Hyjal", "The Fall of Lordaeron", "Gates of Ahn'Qiraj" }
local pieces
local function piecesOf(name)
  if not pieces then
    pieces = {}
    for k, e in pairs(RG.ARCADE_ROAD or {}) do if e.mural then pieces[e.mural] = pieces[e.mural] or {}; pieces[e.mural][e.cell] = k end end
  end
  return pieces[name] or {}
end
function RG.ArcadeMuralHave(name)
  local u = RG.ArcadeUI; local a = u and u.store and u.store()
  local n = 0
  for _, k in pairs(piecesOf(name)) do local c = u and u.byKey[k]; if a and c and u.owned(a, c.id) > 0 then n = n + 1 end end
  return n
end
local win
local PW, PH = 178, 249   -- a piece
local function paintMural()
  local u = RG.ArcadeUI; local a = u.store()
  win.title:SetText(win.mural:upper())
  local have = 0
  for i, p in ipairs(win.pieces) do
    local k = piecesOf(win.mural)[i]
    local c = k and u.byKey[k]
    local own = c and a and u.owned(a, c.id) > 0
    if c then
      local file, l, r, t, b = RG.RoadCell(c.road.bg)
      p.tex:SetTexture(file); p.tex:SetTexCoord(l, r, t, b)
      p.tex:SetDesaturated(not own); p.tex:SetVertexColor(own and 1 or 0.16, own and 1 or 0.16, own and 1 or 0.2)
      p.n:SetText(own and "" or c.name); p.card = c; p.own = own
      if own then have = have + 1 end
    end
  end
  win.sub:SetText(have == 9 and "The whole painting is yours" or (have .. " of 9 pieces"))
  for i, b in ipairs(win.tabs) do if b.SetActive then b:SetActive(MURALS[i] == win.mural) end end
end
function RG.ArcadeShowMural(name)
  local u = RG.ArcadeUI; if not u then return end
  if not win then
    win = CreateFrame("Frame", "WaypathPainting", UIParent, "BackdropTemplate")
    u.darkPanel(win, PW * 3 + 214, PH * 3 + 84)
    win:SetPoint("CENTER"); win:SetFrameStrata("FULLSCREEN_DIALOG"); win:EnableMouse(true); win:SetClampedToScreen(true)
    if UISpecialFrames then tinsert(UISpecialFrames, "WaypathPainting") end
    win.title = u.fs(win, "title", 18); win.title:SetPoint("TOP", 0, -14); win.title:SetTextColor(u.GOLDC[1], u.GOLDC[2], u.GOLDC[3])
    win.sub = u.fs(win, "body", 13); win.sub:SetPoint("TOP", 0, -38); win.sub:SetTextColor(0.86, 0.8, 0.68)
    win.pieces, win.tabs = {}, {}
    for i = 1, 9 do
      local p = CreateFrame("Button", nil, win)
      p:SetSize(PW, PH); p:SetPoint("TOPLEFT", win, "TOPLEFT", 20 + (i - 1) % 3 * PW, -62 - math.floor((i - 1) / 3) * PH)
      p.tex = p:CreateTexture(nil, "ARTWORK"); p.tex:SetAllPoints()
      p.n = u.fs(p, "head", 12); p.n:SetPoint("CENTER"); p.n:SetWidth(PW - 24); p.n:SetJustifyH("CENTER"); p.n:SetTextColor(0.62, 0.58, 0.5)
      p:SetScript("OnEnter", function(self)
        if not self.card then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.card.name, 1, 0.93, 0.74)
        GameTooltip:AddLine(self.own and "Click to see the card" or "Not found yet: any pack can hold it", 0.7, 0.7, 0.7, true); GameTooltip:Show()
      end)
      p:SetScript("OnLeave", function() GameTooltip:Hide() end)
      p:SetScript("OnClick", function(self) if self.card and self.own and RG.ArcadeOpenDetail then win:Hide(); RG.ArcadeOpenDetail(self.card) end end)
      win.pieces[i] = p
    end
    for i, n in ipairs(MURALS) do
      local b = u.gbtn(win, n, 160, 28, function() win.mural = n; paintMural() end)
      b:SetPoint("TOPLEFT", win, "TOPLEFT", PW * 3 + 36, -62 - (i - 1) * 34 - (i > 6 and 14 or 0))   -- (the raids, then the battles)
     ; win.tabs[i] = b
    end
    local x = u.gbtn(win, "Close", 86, 28, function() win:Hide() end); x:SetPoint("BOTTOMRIGHT", -20, 16)
  end
  local h = UIParent.GetHeight and UIParent:GetHeight() or 768
  if type(h) == "number" and h > 100 then win:SetScale(math.min(1, (h - 30) / (PH * 3 + 84))) end
  win.mural = name or MURALS[1]
  paintMural(); win:Show()
  return win
end
-- the button on the set's Album page
RG.ArcadeAlbumHooks = RG.ArcadeAlbumHooks or {}
table.insert(RG.ArcadeAlbumHooks, function(st, frame)
  local u = RG.ArcadeUI
  if st.secret and frame.sub then frame.sub:SetText(#st.cards .. " found\n|cffc4b089Any pack can hold one. How many there are, nobody says.|r") end
  local b = rawget(frame, "muralBtn")
  if st.name ~= "Grand Paintings" then if b then b:Hide() end return end
  if not b then
    b = u.gbtn(frame, "See the paintings", 150, 26, function()
      local best, n = MURALS[1], -1   -- (the one you have most of first)
      for _, m in ipairs(MURALS) do local h = RG.ArcadeMuralHave(m); if h > n then best, n = m, h end end
      RG.ArcadeShowMural(best)
    end)
    b:SetFrameLevel(frame:GetFrameLevel() + 12)
    b:SetScript("OnUpdate", function(self) if frame.albTitle and not frame.albTitle:IsShown() then self:Hide() end end)   -- (the Album's own)
    frame.muralBtn = b
  end
  b:ClearAllPoints(); b:SetPoint("RIGHT", frame.albOpen, "LEFT", -8, 0); b:Show()
end)

-- ---------------------------------------------------------------------------
-- Achievements
-- ---------------------------------------------------------------------------
if RG.ArcadeFeatsAdd then
  local function own(pred)
    return function(a) local u, n = RG.ArcadeUI, 0; for _, c in ipairs(u.CARDS) do if pred(c) and u.owned(a, c.id) > 0 then n = n + 1 end end return n end
  end
  local function heroes(a)     -- (how many classes you have a hero of: each has two)
    local u, n, seen = RG.ArcadeUI, 0, {}
    for _, c in ipairs(u.CARDS) do local cl = c.road and c.road.st == "hero" and c.road.cls; if cl and not seen[cl] and u.owned(a, c.id) > 0 then seen[cl] = true; n = n + 1 end end
    return n
  end
  local list = {
    { id = "alt1", name = "Another Point of View", text = "Find an alternate painting.", pts = 15, need = 1, have = own(function(c) return c.dun == ALT end), reward = { coins = 40 } },
    { id = "alt10", name = "Private Collection", text = "Find 10 alternate paintings.", pts = 50, need = 10, have = own(function(c) return c.dun == ALT end), reward = { title = "Curator" } },
    { id = "classhero", name = "One of Us", text = "Own a class hero of each of the nine classes.", pts = 25, need = 9, have = heroes, reward = { coins = 100 } },
    { id = "secret1", hidden = true, name = "There Is No Such Card", text = "Find a card that is in no list.", pts = 50, need = 1, have = own(function(c) return c.secret end), reward = { title = "Keeper of Secrets" } },
  }
  for _, m in ipairs(MURALS) do list[#list + 1] = { id = "mural:" .. m, name = "The Whole of " .. m, text = "Find all nine pieces of the painting of " .. m .. ".", pts = 30, need = 9, have = function() return RG.ArcadeMuralHave(m) end, reward = { coins = 100 } } end
  RG.ArcadeFeatsAdd("gallery", "Gallery", list)
end
