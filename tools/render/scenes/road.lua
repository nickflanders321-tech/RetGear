-- The road cards (ArcadeRoad.lua), many to a picture, with nothing else on screen.
--   lua5.1 tools/harness/run.lua --shoot tools/render/scenes/road.lua --out DIR [--cards 1-230 | --cards "Hogger;Omen"] [--finish 1] [--views 230]
-- --views: the card's width (230 the big view, 100 the hand in the Arena, 74 the collection); --finish 0 goes through all five
return function(T, opts)
  local RG, G = T.RG, T.G
  local U = RG.ArcadeUI
  local cw = tonumber(opts.views) or 230
  local list, names = {}, {}
  local lo, hi = tostring(opts.cards or ""):match("^(%d+)%-(%d+)$")
  if opts.cards and not lo then for n in opts.cards:gmatch("[^;]+") do names[n:lower()] = true end end
  for i = 1, #(RG.ARCADE_SECRETS or {}) do RG.ArcadeSecretShow(RG.ArcadeSecretCard(i)) end   -- (--cards "st:sec": a kind of card, by its style; --lit 1: villains as under the mouse)
  local i = 0
  for _, c in ipairs(U.CARDS) do
    if c.road then
      i = i + 1
      if not opts.cards or (lo and i >= tonumber(lo) and i <= tonumber(hi)) or names["st:" .. c.road.st] or names[c.name:lower()] or (c.key and names[c.key:lower()]) then list[#list + 1] = c end
    end
  end
  for _, f in ipairs({ G.UIParent:GetChildren() }) do f:Hide() end
  local W, H = G.UIParent:GetWidth(), G.UIParent:GetHeight()
  local ch = cw * 942 / 672
  local gx, gy = cw * 0.2, cw * 0.17
  local cols, rows = math.floor((W - 10) / (cw + gx)), math.max(1, math.floor((H - 10) / (ch + gy)))
  local cells = {}
  for k = 1, cols * rows do
    local w = U.makeCard(G.UIParent, cw)
    w:SetPoint("TOPLEFT", G.UIParent, "TOPLEFT", gx * 0.6 + (k - 1) % cols * (cw + gx), -gy * 0.7 - math.floor((k - 1) / cols) * (ch + gy))
    w.roadRules = cw < 120 and cw >= 90 or nil
    if opts.lit then w.IsMouseOver = function() return true end end
    cells[k] = w
  end
  local fin = tonumber(opts.finish) or 1
  local todo = {}
  for _, c in ipairs(list) do for f = fin == 0 and 1 or fin, fin == 0 and 5 or fin do todo[#todo + 1] = { c, c.tier == 7 and 4 or f } end end
  for p = 0, math.ceil(#todo / #cells) - 1 do
    for k, w in ipairs(cells) do
      local e = todo[p * #cells + k]
      if e then U.paint(w, e[1], e[2], 1); w:Show() else w:Hide() end
    end
    for _, f in ipairs({ G.UIParent:GetChildren() }) do local mine; for _, w in ipairs(cells) do if w == f then mine = true end end; if not mine then f:Hide() end end
    T.step(opts.lit and 0.6 or 0.1)
    T.shoot(string.format("road-%02d", p + 1))
  end
end
