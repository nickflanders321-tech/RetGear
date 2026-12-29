-- Waypath+ cards: the dungeon bosses' Full art scenes. The Full art print of these bosses is a painted moment of its own fight:
-- its model mid-swing or mid-spell in its own dungeon, with its fire, frost, lightning or shadow round it. The pictures are made by
-- tools/arcade/art_fullscenes.py from the game's own models: Media/Arcade/FullScenes1.blp, 2048 x 2048, 9 x 6 cells of 224 x 314.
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

RG.ArcadeCardHooks = RG.ArcadeCardHooks or {}
table.insert(RG.ArcadeCardHooks, function(w, card, finish)
  local bg = rawget(w, "sceneArt")
  local cell = card and RG.ArcadeFullScene(card, finish)
  if not cell then
    if bg then bg:Hide() end
    return
  end
  if not bg then
    bg = w.artClip:CreateTexture(nil, "BACKGROUND", nil, 7)
    bg:SetAllPoints(w.artClip); bg:SetTexture(MEDIA .. "FullScenes1")
    rawset(w, "sceneArt", bg)
  end
  local x, y = cell % 9 * 224, math.floor(cell / 9) * 314
  bg:SetTexCoord((x + 1) / 2048, (x + 223) / 2048, (y + 1) / 2048, (y + 313) / 2048)
  bg:SetVertexColor(1, 1, 1, 1); bg:Show()
  -- the scene is the whole picture: no model, icon or scenery over or under it
  local u = RG.ArcadeUI
  if u and rawget(w, "scn") and u.hideScene then u.hideScene(w.scn) end
  local m = rawget(w, "model"); if m then m:Hide() end
  w.art:Hide(); w.iconBack:Hide(); w.iconEdge:Hide(); w.spot:Hide()
end)
