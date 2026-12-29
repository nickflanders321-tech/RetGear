-- Waypath+ cards: the dungeon bosses' Full art scenes. The Full art print of these bosses is a painted moment of its own fight:
-- its model mid-swing or mid-spell in its own dungeon, with its fire, frost, lightning or shadow round it. The pictures are made by
-- tools/arcade/art_fullscenes.py from the game's own models: FullScenes1.blp (the places) and FullScenesFx.blp (the sparks), 9 x 6
-- cells of 224 x 314, and FullScenesBoss1-2.blp (the bosses, see-through), 7 x 5 cells of 292 x 408, all on 2048 x 2048.
local _, RG = ...
local MEDIA = "Interface\\AddOns\\Waypath\\Media\\Arcade\\"
-- the cells, by card name (written by tools/arcade/art_fullscenes.py: edit there)
RG.ARCADE_FULL_SCENE = {
  ["Jergosh the Invoker"] = 0,
  ["Taragaman the Hungerer"] = 1,
  ["Edwin VanCleef"] = 2,
  ["Mr. Smite"] = 3,
  ["Cookie"] = 4,
  ["Sneed's Shredder"] = 5,
  ["Mutanus the Devourer"] = 6,
  ["Verdan the Everliving"] = 7,
  ["Lord Serpentis"] = 8,
  ["Archmage Arugal"] = 9,
  ["Baron Silverlaine"] = 10,
  ["Wolf Master Nandos"] = 11,
  ["Bruegal Ironknuckle"] = 12,
  ["Aku'mai"] = 13,
  ["Twilight Lord Kelris"] = 14,
  ["Mekgineer Thermaplugg"] = 15,
  ["Electrocutioner 6000"] = 16,
  ["Charlga Razorflank"] = 17,
  ["Overlord Ramtusk"] = 18,
  ["Scarlet Commander Mograine"] = 19,
  ["High Inquisitor Whitemane"] = 20,
  ["Herod"] = 21,
  ["Arcanist Doan"] = 22,
  ["Amnennar the Coldbringer"] = 23,
  ["Mordresh Fire Eye"] = 24,
  ["Archaedas"] = 25,
  ["Grimlok"] = 26,
  ["Chief Ukorz Sandscalp"] = 27,
  ["Witch Doctor Zum'rah"] = 28,
  ["Gahz'rilla"] = 29,
  ["Landslide"] = 30,
  ["Princess Theradras"] = 31,
  ["Lord Vyletongue"] = 32,
  ["Jammal'an the Prophet"] = 33,
  ["Avatar of Hakkar"] = 34,
  ["Emperor Dagran Thaurissan"] = 35,
  ["Ambassador Flamelash"] = 36,
  ["General Angerforge"] = 37,
  ["Golem Lord Argelmach"] = 38,
  ["King Gordok"] = 39,
  ["Immol'thar"] = 40,
  ["Prince Tortheldrin"] = 41,
  ["General Drakkisath"] = 42,
  ["Warchief Rend Blackhand"] = 43,
  ["The Beast"] = 44,
  ["Baron Rivendare"] = 45,
  ["Balnazzar"] = 46,
  ["Ramstein the Gorger"] = 47,
  ["Darkmaster Gandling"] = 48,
  ["Ras Frostwhisper"] = 49,
  ["Death Knight Darkreaver"] = 50,
  ["Kirtonos the Herald"] = 51,
  ["Plunder"] = 52,
  ["Magmatus"] = 53,
}

-- does this card in this print show a scene?
function RG.ArcadeFullScene(card, finish)
  return finish == 4 and card and card.kind == 2 and card.tier ~= 7 and not card.mythic and not card.field and RG.ARCADE_FULL_SCENE[card.name] or nil
end

-- Each scene is three layers, a little bigger than the window: the place, the boss, the sparks. As the card turns (the light and
-- the mouse of ArcadeFoils.lua) they move apart, the sparks the most, and the foil shines between the place and the boss.
local ZOOM = 1.09                                   -- (how much bigger: the layers move by less than that leaves over)
local FAR, NEAR, SPARKS = -0.021, 0.027, 0.042      -- how far each layer goes at a full turn, in widths of the picture
local LUNGE = 0.75                                  -- seconds
local sin, cos, floor, max = math.sin, math.cos, math.floor, math.max
local function calm() local u = RG.ArcadeUI; local a = u and u.store and u.store(); return a and a.calm end

local function lay(s)
  local w, h, x, y = s.w, s.h, s.x or 0, s.y or 0
  local k = s.lunge and sin(math.min(1, s.lunge / LUNGE) ^ 0.55 * 3.1416) or 0   -- (fast out, slow back)
  local function at(t, by, z)
    t:SetSize(w * ZOOM * z, h * ZOOM * z)
    t:ClearAllPoints(); t:SetPoint("CENTER", s.fr, "CENTER", x * by * w, y * by * w)
  end
  at(s.place, FAR, 1); at(s.boss, NEAR, 1 + 0.004 * (1 + sin((s.t or 0) * 1.7)) + 0.1 * k)
  at(s.sparks, SPARKS, 1 + 0.16 * k); s.sparks:SetAlpha(0.68 + 0.12 * sin((s.t or 0) * 2.3) + 0.2 * k)
end
-- the card turned: tx, ty from -1 to 1 (ArcadeFoils.lua)
function RG.ArcadeSceneMove(w, tx, ty, t)
  local s = rawget(w, "sceneArt")
  if s and s.on then s.x, s.y, s.t = tx, ty, t or 0; lay(s) end
end
-- the boss comes at you, and back (as the card turns over, or when it speaks: ArcadeVoice.lua)
function RG.ArcadeSceneLunge(w)
  local s = rawget(w, "sceneArt")
  if not (s and s.on) then return false end
  if calm() or s.lunge then return true end
  s.lunge = 0
  s.fr:SetScript("OnUpdate", function(_, dt)
    s.lunge = s.lunge + dt
    if s.lunge >= LUNGE then s.lunge = nil; s.fr:SetScript("OnUpdate", nil) end
    lay(s)
  end)
  return true
end

local function make(w)
  local s = {}
  s.place = w.artClip:CreateTexture(nil, "BACKGROUND", nil, 7); s.place:SetTexture(MEDIA .. "FullScenes1")
  local fr = CreateFrame("Frame", nil, w); fr:SetAllPoints(w.artClip); RG.ArcadeLayer(w, fr, 2); s.fr = fr   -- (where a 3D model would stand: over the foil)
  if fr.SetClipsChildren then fr:SetClipsChildren(true) end
  s.boss = fr:CreateTexture(nil, "ARTWORK", nil, 0)
  s.sparks = fr:CreateTexture(nil, "ARTWORK", nil, 1); s.sparks:SetTexture(MEDIA .. "FullScenesFx"); s.sparks:SetBlendMode("ADD")
  rawset(w, "sceneArt", s)
  return s
end
RG.ArcadeCardHooks = RG.ArcadeCardHooks or {}
table.insert(RG.ArcadeCardHooks, function(w, card, finish)
  local s = rawget(w, "sceneArt")
  local cell = card and RG.ArcadeFullScene(card, finish)
  if s then s.lunge = nil; s.fr:SetScript("OnUpdate", nil) end
  if not cell then
    if s then s.on = false; s.place:Hide(); s.fr:Hide() end
    return
  end
  s = s or make(w)
  local x, y = cell % 9 * 224, floor(cell / 9) * 314
  for _, t in ipairs({ s.place, s.sparks }) do t:SetTexCoord((x + 1) / 2048, (x + 223) / 2048, (y + 1) / 2048, (y + 313) / 2048) end
  local n = cell % 35; x, y = n % 7 * 292, floor(n / 7) * 408
  s.boss:SetTexture(MEDIA .. "FullScenesBoss" .. (floor(cell / 35) + 1))
  s.boss:SetTexCoord((x + 1) / 2048, (x + 291) / 2048, (y + 1) / 2048, (y + 407) / 2048)
  -- (the picture keeps its shape whatever the window's: it covers it)
  local u = w.u or 1
  local ww, wh = max(1, w.artClip:GetWidth() or 0), max(1, w.artClip:GetHeight() or 0)
  if ww <= 1 or wh <= 1 then ww, wh = 248 * u, 350 * u end
  s.w = max(ww, wh * 224 / 314); s.h = s.w * 314 / 224
  s.x, s.y, s.t, s.on = 0, 0, 0, true
  RG.ArcadeLayer(w, s.fr, 2); s.fr:Show(); s.place:Show(); s.boss:Show(); s.sparks:Show(); lay(s)
  -- the scene is the whole picture: no model, icon or scenery over or under it
  local ui = RG.ArcadeUI
  if ui and rawget(w, "scn") and ui.hideScene then ui.hideScene(w.scn) end
  local m = rawget(w, "model"); if m then m:Hide() end
  w.art:Hide(); w.iconBack:Hide(); w.iconEdge:Hide(); w.spot:Hide()
end)
