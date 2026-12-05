-- Waypath+ cards: Winter Veil's Full art paintings. The Feast of Winter Veil's Full art prints (the fourth print) are
-- painted scenes of their own, one for each of ten of its cards, in place of the model or picture the card shows
-- otherwise: Great-father Winter's hearth, Metzen under the northern lights, Smokywood Pastures, the Strange Snowman in
-- a blizzard, the Gingerbread Cookie's house, the Reindeer Dust over the rooftops, Deeprock's salt cave, the toy
-- workshop, the Stolen Treats on a roof and the Ice Cold Milk on a windowsill. The other nine cards keep their usual
-- Full art. The paintings are tools/arcade/wvfull/*.svg, packed by tools/arcade/art_wvfull.py into Media/Arcade/WVArt.tga
-- (1024 x 1024: 4 x 3 cells of 224 x 314, the card's shape; the cell is the SVG's number).
local _, RG = ...
local WV = "Feast of Winter Veil"
local MEDIA = "Interface\\AddOns\\Waypath\\Media\\Arcade\\"
local CW, CH, COLS, AW = 224, 314, 4, 1024

RG.ARCADE_WV_FULL = {
  ["Great-father Winter"] = 0, ["Metzen the Reindeer"] = 1, ["Kaymard Copperpinch"] = 2, ["Strange Snowman"] = 3,
  ["Gingerbread Cookie"] = 4, ["Pouch of Reindeer Dust"] = 5, ["Deeprock Salt"] = 6, ["Wonderform Operator"] = 7,
  ["Stolen Treats"] = 8, ["Ice Cold Milk"] = 9,
}

-- does this card in this print show a Winter Veil painting?
function RG.ArcadeWinterVeilFull(card, finish)
  return finish == 4 and card and card.dun == WV and not card.mythic and not card.field and RG.ARCADE_WV_FULL[card.name] or nil
end

RG.ArcadeCardHooks = RG.ArcadeCardHooks or {}
table.insert(RG.ArcadeCardHooks, function(w, card, finish)
  local bg = rawget(w, "wvArt")
  local cell = card and RG.ArcadeWinterVeilFull(card, finish)
  if not cell then
    if bg then bg:Hide() end
    return
  end
  if not bg then
    bg = w.artClip:CreateTexture(nil, "BACKGROUND", nil, 7)
    bg:SetAllPoints(w.artClip)
    bg:SetTexture(MEDIA .. "WVArt")
    w.wvArt = bg
  end
  local col, row = cell % COLS, math.floor(cell / COLS)
  bg:SetTexCoord(col * CW / AW, (col + 1) * CW / AW, row * CH / AW, (row + 1) * CH / AW)
  bg:SetVertexColor(1, 1, 1, 1); bg:Show()
  -- the painting is the whole picture: no model, icon or scenery over or under it
  local u = RG.ArcadeUI
  if u and rawget(w, "scn") and u.hideScene then u.hideScene(w.scn) end
  local m = rawget(w, "model"); if m then m:Hide() end
  w.art:Hide(); w.iconBack:Hide(); w.iconEdge:Hide(); w.spot:Hide()
end)
