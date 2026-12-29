-- Waypath+ cards: a Mythic for every dungeon. Each dungeon's toughest boss gets a Mythic print of its own: the same
-- creature, in that dungeon's own picture, inside a turning rainbow edge. It only comes from that dungeon's packs, in
-- the Mythic slot (about as often as a Mythic in any pack), and opens with the Mythic moment.
--   Not part of the set's bronze, silver and gold (a chase card, never a wall); the Album page shows whether you have it.
--   Like every Mythic: one per deck in the Arena, never traded, crafted or sold.
-- Raids and holidays come later (their packs keep the six Mythics for now).
local _, RG = ...

-- the dungeon's toughest boss: highest rarity, then highest level, then first listed (the data lists the last boss first)
local rowOf = {}
for _, r in ipairs(RG.ARCADE_DATA or {}) do if r[1] == 2 and not rowOf[r[2]] then rowOf[r[2]] = r end end
local function level(r) return tonumber((r[5] or ""):match("level (%d+)")) or 0 end

-- where the data's pick isn't the dungeon's real last boss
local PICK = { ["Maraudon"] = "Princess Theradras", ["Scholomance"] = "Darkmaster Gandling", ["The Temple of Atal'Hakkar"] = "Shade of Eranikus" }

RG.ARCADE_SET_MYTHIC = {}       -- dungeon -> the Mythic's card key
RG.ARCADE_SET_MYTHIC_OF = {}    -- card key -> dungeon
for _, d in ipairs(RG.ARCADE_DUNGEONS or {}) do
  if not d.raid and not d.holiday then
    local best
    for _, n in ipairs(d[5] or {}) do
      local r = rowOf[n]
      if r and (r[5] or ""):find("boss", 1, true) and (not best or r[3] > best[3] or (r[3] == best[3] and level(r) > level(best))) then best = r end
    end
    local want = PICK[d[1]] and rowOf[PICK[d[1]]]
    if want then for _, n in ipairs(d[5] or {}) do if n == want[2] then best = want end end end
    if best then
      local key = "Mythic: " .. d[1]
      -- { kind, name, tier, ref, text, dungeon, field, bound, key }
      RG.ARCADE_DATA[#RG.ARCADE_DATA + 1] = { 2, best[2], 7, best[4], "Mythic. The heart of " .. d[1] .. ".", d[1], nil, true, key }
      RG.ARCADE_SET_MYTHIC[d[1]] = key
      RG.ARCADE_SET_MYTHIC_OF[key] = d[1]
    end
  end
end

-- ---------------------------------------------------------------------------
-- The look: its dungeon's picture behind the creature, and an edge and glow that run through every colour
-- ---------------------------------------------------------------------------
local MEDIA = "Interface\\AddOns\\Waypath\\Media\\Arcade\\"
-- loading screens with a creature painted in: the part of the picture that is clear of it
local SIDE = {
  ["Blackfathom Deeps"] = { 0.4, 0.95 }, ["Blackrock Spire"] = { 0.56, 0.98 }, ["Onyxia's Lair"] = { 0, 0.5 }, ["Razorfen Kraul"] = { 0.38, 0.92 },
  ["Naxxramas"] = { 0.42, 1 }, ["Ruins of Ahn'Qiraj"] = { 0.46, 0.95 }, ["Temple of Ahn'Qiraj"] = { 0.4, 0.95 },
}
local live = setmetatable({}, { __mode = "k" })   -- card widgets showing a dungeon Mythic now
-- zoom, px, py: show only 1/zoom of the picture, at px, py (0 to 1) of what is left over
local function placeBackdrop(w, dn, zoom, px, py)
  local pl = RG.ARCADE_PLACE and RG.ARCADE_PLACE[dn]
  local scr = RG.ARCADE_PLACE_FILE and RG.ARCADE_PLACE_FILE[dn] or RG.ARCADE_HOME_FILE and RG.ARCADE_HOME_FILE[dn]
  local bg = rawget(w, "smBg")
  if not bg then
    bg = w.artClip:CreateTexture(nil, "BACKGROUND", nil, 7)
    bg:SetAllPoints(w.artClip)
    w.smBg = bg
  end
  local function cut(l, r, t, b)
    if zoom then
      local wd, ht = (r - l) / zoom, (b - t) / zoom
      l, t = l + (r - l - wd) * px, t + (b - t - ht) * py; r, b = l + wd, t + ht
    end
    bg:SetTexCoord(l, r, t, b)
  end
  local aw, ah = w.aw or 1, w.ah or 1
  if rawget(w, "fullArt") then aw, ah = 248, 350 end   -- (a Full art print: the picture is the whole card)
  local want = aw / math.max(1, ah)   -- the art window's shape: the picture is cropped to it
  local tall = rawget(w, "fullArt") and RG.ARCADE_PLACE_TALL and RG.ARCADE_PLACE_TALL[dn]
  if tall then
    -- (the place's own tall painting, already the card's shape: ArcadePlacesTall.lua)
    local file, l, r, t, b = RG.PlaceCell(dn, true)
    cut(l, r, t, b)
    bg:SetTexture(file)
  elseif pl then
    local file, x0, x1, y0, y1 = RG.PlaceCell(dn)
    local cw, ch = x1 - x0, y1 - y0
    local have = 120 / 84
    if have > want then local d = (cw - cw * want / have) / 2; cut(x0 + d, x0 + cw - d, y0, y0 + ch)
    else local d = (ch - ch * have / want) / 2; cut(x0, x0 + cw, y0 + d, y0 + ch - d) end
    bg:SetTexture(file)
  elseif scr then
    bg:SetTexture(scr[1])
    -- (a loading screen's top carries the game's logo: the picture is cut from below it)
    -- (a wide screen is also clear below its picture)
    local top, foot = 0.225, 0.795   -- (below that is the loading bar's empty wood)
    if scr[2] == 1 then top, foot = 0.17, 0.83 end
    local have = ((scr[2] == 1) and (16 / 9) or (4 / 3)) / (foot - top)
    if zoom and have > want * 1.05 then
      -- (a home: any part of the wide picture, but not over the boss some of them have painted in)
      local lo, hi = 0.02, 0.98
      local side = SIDE[dn]; if side then lo, hi = side[1], side[2] end
      local wd, ht = want / have / zoom, (foot - top) / zoom
      local l, t = lo + math.max(0, hi - lo - wd) * px, top + (foot - top - ht) * py
      bg:SetTexCoord(l, l + wd, t, t + ht)
    elseif have > want then local d = (1 - want / have) / 2; cut(d, 1 - d, top, foot)
    else local keep = (foot - top) * have / want; cut(0, 1, foot - keep, foot) end
  else bg:Hide(); return false end
  bg:SetVertexColor(1, 1, 1, 1); bg:Show()
  return true
end

-- Every other creature stands in its own home (ArcadeHomes.lua): its zone's or dungeon's picture, a little dimmed so the
-- creature stands out, and each creature in a part of the picture of its own (a dungeon's bosses share one picture)
function RG.ArcadeHome(c)
  if not c or (c.kind ~= 2 and c.kind ~= 1) or c.mythic then return nil end
  local n = c.name or ""
  -- (an item: the dungeon it drops in, or where ArcadeItemHomes.lua says it comes from)
  local h
  if c.kind == 1 then h = RG.ARCADE_ITEM_HOME and RG.ARCADE_ITEM_HOME[c.ref] else h = RG.ARCADE_HOME and RG.ARCADE_HOME[n] end
  if not h then
    h = c.dun
    if not h or not ((RG.ARCADE_PLACE and RG.ARCADE_PLACE[h]) or (RG.ARCADE_PLACE_FILE and RG.ARCADE_PLACE_FILE[h])) then return nil end
  end
  local s = 0
  for i = 1, #n do s = (s * 31 + n:byte(i)) % 65521 end
  return h, (s % 97) / 96, (s % 89) / 88
end
function RG.ArcadeHomeBackdrop(w, card)
  local h, px, py = RG.ArcadeHome(card)
  if not h or not placeBackdrop(w, h, rawget(w, "fullArt") and 1.08 or 1.3, px, 0.45 + 0.4 * py) then return false end
  local twin = card.kind == 2 and RG.ArcadeTwin and RG.ArcadeTwin(card.name)
  if twin and twin % 2 == 0 and w.smBg.GetTexCoord then   -- (another card shows this same creature: its place is seen from the other side)
    local a, b, _, d, e = w.smBg:GetTexCoord()
    if a and e then w.smBg:SetTexCoord(e, a, b, d) end
  end
  if card.kind == 1 then w.smBg:SetVertexColor(0.5, 0.5, 0.55, 1) else w.smBg:SetVertexColor(0.8, 0.8, 0.82, 1) end   -- (an item is small: its place stays well behind it)
  local sc = rawget(w, "scn")
  if sc then   -- (a creature with no model keeps its drawn silhouette, in front of its home)
    local shape = sc.cr:IsShown()
    RG.ArcadeUI.hideScene(sc)
    if shape then sc.cr:Show() end
  end
  if rawget(w, "floor") then w.floor:Hide() end
  return true
end

RG.ArcadeCardHooks = RG.ArcadeCardHooks or {}
table.insert(RG.ArcadeCardHooks, function(w, card, finish)
  local bg = rawget(w, "smBg")
  local dn = card and finish and RG.ARCADE_SET_MYTHIC_OF[card.key or ""]
  if not dn then
    if bg then bg:Hide() end
    live[w] = nil
    if card and finish and not (RG.ArcadeWinterVeilFull and RG.ArcadeWinterVeilFull(card, finish)) and not (RG.ArcadeFullScene and RG.ArcadeFullScene(card, finish)) then RG.ArcadeHomeBackdrop(w, card) end
    return
  end
  local u = RG.ArcadeUI
  -- the dungeon's own picture instead of the drawn sky behind the creature
  if placeBackdrop(w, dn) and u and rawget(w, "scn") then u.hideScene(w.scn) end
  w.spot:Hide()
  -- the type line, and a Mythic's glow: brighter, every colour, sparkling
  if w.type then w.type:SetText("Dungeon boss  ·  Mythic") end
  w.fxset = { aura = 0.85, foil = 0.85, rune = 0.6, sparks = true, rays = 0.35, finish = 4 }
  w.aura:Show(); w.foil:Show()
  for _, sp in ipairs(w.sparks or {}) do sp:Show() end
  live[w] = card
end)

-- every colour, turning: the edge, the glow and the plate's rune follow one hue around the wheel
local function hue(h)
  h = h % 1
  local i = math.floor(h * 6); local f = h * 6 - i
  local q, t = 1 - f, f
  if i == 0 then return 1, t, 0 elseif i == 1 then return q, 1, 0 elseif i == 2 then return 0, 1, t
  elseif i == 3 then return 0, q, 1 elseif i == 4 then return t, 0, 1 else return 1, 0, q end
end
local tick, acc = CreateFrame("Frame"), 0
tick:SetScript("OnUpdate", function(_, dt)
  if not next(live) then return end
  acc = acc + (dt or 0)   -- (the hue turns once in about 8 seconds: 24 updates a second, like the other card effects, is smooth)
  if acc < 1 / 24 then return end
  acc = 0
  local t = GetTime()
  for w, card in pairs(live) do
    if w.card ~= card or not w:IsVisible() then live[w] = nil
    else
      local r, g, b = hue(t * 0.12 + (w.phase or 0))
      w.edge:SetVertexColor(0.55 + 0.45 * r, 0.55 + 0.45 * g, 0.55 + 0.45 * b, 1)
      w.aura:SetVertexColor(r, g, b, 1)
      if w.rune then w.rune:SetVertexColor(0.6 + 0.4 * r, 0.6 + 0.4 * g, 0.6 + 0.4 * b, 0.9) end
      for i, sp in ipairs(w.sparks or {}) do local r2, g2, b2 = hue(t * 0.12 + i * 0.17); sp:SetVertexColor(0.7 + 0.3 * r2, 0.7 + 0.3 * g2, 0.7 + 0.3 * b2) end
    end
  end
end)
do local h = tick.GetScript and tick:GetScript("OnUpdate"); if h and RG.PerfWrap then tick:SetScript("OnUpdate", RG.PerfWrap("setMythics", h)) end end

-- where it comes from
local function mythTip(cd)
  local dn = cd and RG.ARCADE_SET_MYTHIC_OF[cd.key or ""]
  if not dn then return false end
  local o = RG.ArcadePackOdds and RG.ArcadePackOdds("dungeon", dn)
  GameTooltip:AddLine("The Mythic of " .. dn .. ": only in its packs" .. (o and o.mythic and (", about 1 in " .. o.mythic) or "") .. ". It doesn't count toward the set, and it can't be traded, crafted or sold.", 1, 0.9, 0.55, true)
  return true
end
-- (first in the list, ahead of the hooks of files loaded after this one)
local tipEv = CreateFrame("Frame"); tipEv:RegisterEvent("PLAYER_LOGIN")
tipEv:SetScript("OnEvent", function() RG.ArcadeTipHooks = RG.ArcadeTipHooks or {}; table.insert(RG.ArcadeTipHooks, 1, mythTip) end)

-- the Album page of a dungeon: its Mythic, found or not yet
RG.ArcadeAlbumHooks = RG.ArcadeAlbumHooks or {}
table.insert(RG.ArcadeAlbumHooks, function(st, frame)
  local btn = rawget(frame.albOpen, "mythBtn")
  local key = st and st.dungeon and not st.raid and not st.holiday and RG.ARCADE_SET_MYTHIC[st.name]
  local u = RG.ArcadeUI
  local c = key and u and u.byKey[key]
  if not c then if btn then btn:Hide() end return end
  if not btn then
    btn = u.gbtn(frame.albOpen, "Mythic", 210, 24, function() local cc = frame.albOpen.mythCard; if cc and RG.ArcadeOpenDetail then RG.ArcadeOpenDetail(cc) end end)
    btn:SetPoint("RIGHT", frame.prev, "LEFT", -14, 0)
    btn:SetScript("OnEnter", function(self)
      local cc = frame.albOpen.mythCard
      if not cc then return end
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine("Mythic: " .. cc.name, 1, 0.9, 0.55)
      local have = u.owned(u.store(), cc.id) > 0
      GameTooltip:AddLine(have and "You have it. Click to see it." or ("Not found yet. It only comes from " .. (RG.ARCADE_SET_MYTHIC_OF[cc.key] or "its") .. " packs: about 1 in " .. math.floor(1 / (RG.ARCADE_MYTH_RATE or 0.1) + 0.5) .. ", and for certain in the " .. (RG.ARCADE_MYTH_PITY or 10) .. "th pack you open without it."), 1, 1, 1, true)
      GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    frame.albOpen.mythBtn = btn
  end
  frame.albOpen.mythCard = c
  local have = u.owned(u.store(), c.id) > 0
  -- (not found yet: how many more of this dungeon's packs until it's certain)
  local dn = RG.ARCADE_SET_MYTHIC_OF[c.key or ""]
  local a = u.store()
  local left = math.max(1, (RG.ARCADE_MYTH_PITY or 10) - ((a and a.mpity and dn and a.mpity[dn]) or 0))
  btn:SetText(have and ("|cffffe58cMythic:|r " .. c.name) or ("|cffa89bc9Mythic: certain within " .. left .. " pack" .. (left == 1 and "" or "s") .. "|r"))
  btn:SetEnabled(have)
  -- (the words fit the button: ArcadeFit.lua)
  -- (the button is 210 wide on the page, ArcadeMythicPlus.lua; its words are on btn.label)
  if RG.ArcadeFitLine and rawget(btn, "label") then RG.ArcadeFitLine(btn.label, 210 - 16, nil, 8) end
  -- (a message on the window's bottom line has the line to itself, as the Album's other buttons give it: the window
  -- shows them again when the message clears)
  local msg = frame.msg and frame.msg.GetText and frame.msg:GetText()
  btn:SetShown(not (type(msg) == "string" and msg ~= ""))
end)
