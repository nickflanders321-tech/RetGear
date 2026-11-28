-- Self-play check for the camp object prototypes.  Run from the repo root:  lua5.1 tools/arcade/camp/csim.lua [GAMES] [Name;Name]
local N = tonumber(arg[1] or 300)
math.randomseed(11)
local RG = {}
for _, f in ipairs({ "ArcadeCards.lua", "ArcadeMythic.lua", "ArcadeMythicMounts.lua", "ArcadeClasses.lua", "ArcadeBalance.lua", "Battle.lua" }) do assert(loadfile(f))("Waypath", RG) end
local B = RG.Battle
B.TRIBE_NAME.camp = "Camp object"
local keys = {}
for i, c in ipairs(RG.ARCADE_DATA) do
  local cc = { id = i, kind = c[1], name = c[2], tier = c[3], ref = c[4], text = c[5] }
  B.derive(cc); if c[3] ~= 7 then keys[#keys + 1] = cc.name end
end
local designs = dofile("tools/arcade/camp/camp_designs.lua")(B, RG)
local names = {}
for _, e in ipairs(designs) do
  B.MYTHIC[e[1]] = { e[2], "" }
  B.derive({ id = 9000, kind = 2, name = e[1], tier = 7, ref = 0, text = "" })
  names[#names + 1] = e[1]
end
local function run(name, extra)
  local w, n, pw, pn = 0, 0, 0, 0
  for g = 1, N do
    local cl = { B.CLASSES[math.random(#B.CLASSES)], B.CLASSES[math.random(#B.CLASSES)] }
    local mine = (g % 2 == 1) and 1 or 2
    local d = {}
    for s = 1, 2 do d[s] = B.randomDeck(keys, 6, math.random, s == mine and (extra or { name }) or nil, nil, cl[s]) end
    local G = B.new({ decks = d, classes = cl, seed = math.random(1, 2000000000) })
    B.mulligan(G, 1, {}); B.mulligan(G, 2, {})
    local guard = 0
    while not G.over and guard < 700 do
      guard = guard + 1
      local s = G.cur
      local act = B.aiPick(G, s, 3)
      if act then B.exec(G, s, act) else B.endTurn(G, s) end
      G.ev = {}
    end
    if G.over and G.winner and G.winner > 0 then
      n = n + 1; if G.winner == mine then w = w + 1 end
      if G.p[mine].played and G.p[mine].played[name] then pn = pn + 1; if G.winner == mine then pw = pw + 1 end end
    end
  end
  return w / math.max(1, n), pn / math.max(1, n), pw / math.max(1, pn)
end
local only; if arg[2] then only = {}; for n in arg[2]:gmatch("[^;]+") do only[n] = true end end
for _, nm in ipairs(names) do if not only or only[nm] then
  local d = B.defs[nm]
  local wr, pr, pwr = run(nm)
  io.write(string.format("%-28s %d mana 0/%d  deckWR %5.1f%%  played %4.0f%%  playedWR %5.1f%%   %s\n", nm, d and d.cost or 0, d and d.hp or 0, wr * 100, pr * 100, pwr * 100, B.text and d and B.text(d) or "")); io.flush()
end end
