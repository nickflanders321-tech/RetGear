-- One pack through its opening, in a few pictures: sealed, half torn, the burst, the deal, the backs; with --mythic 1
-- the Mythic's dark shape and its card; with --hoard 1 a boss hoard.
--   lua5.1 tools/harness/run.lua --shoot tools/render/scenes/opening.lua --out DIR [--pack "The Deadmines"] [--kind jumbo] [--mythic 1]
--   with --special "Alt: Thrall" (or a secret's key) that card is the third one, and is turned over step by step
return function(T, opts)
  local RG, G = T.RG, T.G
  local UI = RG.ArcadeUI
  local place = opts.pack and opts.pack ~= "" and opts.pack or nil
  T.slash("/wp arcade"); T.step(1)
  if G.WaypathSetup then G.WaypathSetup:Hide() end
  local byTier, mythic = {}, nil
  for _, c in ipairs(UI.CARDS) do
    local at = c.dun or RG.ARCADE_DUNGEON_OF[c.name] or RG.ARCADE_HOLIDAY_OF[c.name]
    if c.tier and c.tier < 7 and (not place or at == place) and not byTier[c.tier] then byTier[c.tier] = c end
    if place and RG.ARCADE_SET_MYTHIC_OF and RG.ARCADE_SET_MYTHIC_OF[c.key or ""] == place then mythic = c end
  end
  local kind = opts.kind or "normal"
  local size = kind == "super" and 12 or (kind == "jumbo" and 8 or 5)
  local real = RG.ArcadeOpenPack
  local special = opts.special and (UI.byKey[opts.special] or RG.ArcadeSecretByKey(opts.special))
  if special and special.secret then RG.ArcadeSecretShow(special) end
  RG.ArcadeOpenPack = function()
    local got = {}
    for i = 1, size do
      local c = opts.mythic and i == size and mythic or byTier[(i - 1) % 5 + 1] or byTier[2] or byTier[1] or byTier[3] or byTier[4] or byTier[5] or byTier[6]
      if special and i == 3 then c = special end
      local g = RG.ArcadeAddPull(c, special and i == 3 and (tonumber(opts.finish) or 3) or c.tier < 6 and (opts.hoard and { 3, 3, 4, 3, 5 } or { 1, 1, 2, 3, 4 })[(i - 1) % 5 + 1] or 4)
      if g then got[#got + 1] = g end
    end
    return got, true, {}, { kind = place and kind == "normal" and "dungeon" or kind, dungeon = place, free = true, pityBefore = 0, sets = {}, streak = 0, hoard = opts.hoard and true or nil }
  end
  G.WaypathArcade.buyNow(kind)
  local r = G.WaypathArcadePack
  if not (r and r:IsShown()) then io.stdout:write("no reveal\n") return end
  local n = 0
  local function shoot(s) n = n + 1; T.shoot(string.format("op-%02d-%s", n, s)) end
  T.step(0.3); shoot("sealed")
  for i = 1, 3 do
    T.run(r.seal, "OnMouseDown", "LeftButton"); T.step(0.05); T.run(r.seal, "OnMouseUp", "LeftButton")
    if i == 2 then T.step(0.05); shoot("torn") end
  end
  T.step(0.12); shoot("burst1"); T.step(0.2); shoot("burst2"); T.step(0.3); shoot("burst3")
  T.step(0.5); shoot("deal"); T.step(1.2); shoot("backs")
  if special then
    T.run(r.cards[3].cover, "OnClick")
    for i, dt in ipairs(special.secret and { 0.7, 0.6, 0.5, 0.45, 0.35, 0.5, 1.2, 2 } or { 0.5, 0.6, 0.5, 0.3, 0.3, 0.3, 0.3, 1.5 }) do for _ = 1, 10 do T.step(dt / 10) end shoot("special" .. i) end
  elseif opts.mythic then
    for i = 1, #r.got do if r.got[i].card.tier == 7 then T.run(r.cards[i].cover, "OnClick") end end
    T.step(1.5); T.step(0.5); shoot("shape"); T.step(1.3); shoot("name"); T.step(0.8); shoot("flash"); T.step(1.8); shoot("mythic")
  else T.click(r.all); T.step(4); T.step(3); shoot("turned") end
  RG.ArcadeOpenPack = real
end
