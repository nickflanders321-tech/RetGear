-- An Arena duel played by the engine's own AI on both sides, through the add-on's board (animations, floating numbers, the log), one
-- picture every DT seconds: film-duel-NNN (render.py draws them; tools/render/duelgif.py joins them).
--   lua5.1 tools/harness/run.lua --shoot tools/render/scenes/duel.lua --out DIR [--dt 0.2] [--turns 6] [--seed 7] [--road 1]  (--road: decks of road cards)
return function(T, opts)
  local RG, G = T.RG, T.G
  local B = RG.Battle
  local dt = tonumber(opts.dt) or 0.2
  local turns = tonumber(opts.turns) or 6
  local seed = tonumber(opts.seed) or 7
  math.randomseed(seed)
  T.slash("/wp arena"); T.step(1)
  if G.WaypathSetup then G.WaypathSetup:Hide() end
  -- the board's own "after every move" step, found where the add-on keeps it
  local after
  for i = 1, 30 do local n, v = debug.getupvalue(RG.ArenaPvPMove, i); if not n then break end; if n == "afterAction" then after = v end end
  assert(after, "afterAction not found")
  local pool = {}
  for _, c in ipairs(RG.ArcadeUI.CARDS) do
    if c.kind ~= 4 and (not opts.road or c.road) then local k = c.key or c.name; if not B.defs[k] then B.derive(c) end; pool[#pool + 1] = k end
  end
  for _, k in ipairs(B.BASIC) do pool[#pool + 1] = k end
  local c1, c2 = opts.class1 or "MAGE", opts.class2 or "WARRIOR"
  local d1 = B.randomDeck(pool, 4, math.random, nil, nil, c1)
  local d2 = B.randomDeck(pool, 4, math.random, nil, nil, c2)
  RG.ArenaPvPStart({ me = 1, decks = { d1, d2 }, classes = { c1, c2 }, names = { "You", B.OPPONENTS[c2] }, seed = seed * 1000 + 17, first = 1, foeName = B.OPPONENTS[c2] })
  T.step(1.5)
  local game = RG.ArenaPvPState()
  RG.ArenaPvPApplyMull({}, {})
  local shot = 0
  local function film(seconds)
    local t = 0
    while t < seconds do T.step(dt); t = t + dt; shot = shot + 1; T.shoot(string.format("film-duel-%03d", shot)) end
  end
  film(1.0)
  local done = 0
  while not game.over and done < turns do
    local side = game.cur
    local n = 0
    while not game.over and game.cur == side and n < 12 do
      n = n + 1
      local act = B.aiPick(game, side, 3)
      if not act then break end
      B.exec(game, side, act)
      after()
      film(act.t == "play" and 1.2 or 0.8)
    end
    if not game.over and game.cur == side then B.endTurn(game, side); after(); film(0.6) end
    done = done + 1
  end
  film(1.0)
  io.stdout:write(string.format("duel: %d turns, %d pictures, over=%s\n", done, shot, tostring(game.over)))
end
