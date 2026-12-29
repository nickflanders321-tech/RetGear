-- Every card in the Arena engine: its playable form is complete (cost, attack, health, text) and it can be played without an
-- error, in games of its own deck (30 copies, the rules of the deck builder aside) against random decks, with the built-in AI on
-- both sides. Writes CARDPLAY_OUT (default /tmp/cardplay)-1.txt to -4.txt: errors, cards the AI never played in all its games, odd numbers.
--   CARDPLAY=1 CARDPLAY_GAMES=4 lua5.1 tools/harness/run.lua --check-one tools/harness/checks/cardplay.lua --name cardplay-1 --phase run
local OUT = os.getenv("CARDPLAY_OUT") or "/tmp/cardplay"
-- In four parts, each a quarter of the cards' games, so they run side by side (in one it took five minutes).
local PARTS, list = 4, {}
for part = 1, PARTS do list[part] = {
  name = "cardplay-" .. part, about = "every card derives to a complete Arena card and plays without an error (part " .. part .. " of " .. PARTS .. ")",
  race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
  run = function(T)
    local RG = T.RG
    local B = RG.Battle
    local games = tonumber(os.getenv("CARDPLAY_GAMES")) or 4
    local problems, n, neverPlayed = {}, 0, {}
    local keys = {}
    for _, c in ipairs(RG.ArcadeUI.CARDS) do
      local ok, d = pcall(B.derive, c)
      if not ok then problems[#problems + 1] = c.name .. ": derive raised " .. tostring(d):sub(1, 150)
      elseif d then
        n = n + 1
        local k = d.key
        local function bad(w) problems[#problems + 1] = string.format("%s (tier %s, %s): %s", c.name, tostring(c.tier), tostring(d.type), w) end
        if d.type ~= "minion" and d.type ~= "spell" and d.type ~= "weapon" then bad("type " .. tostring(d.type)) end
        if type(d.cost) ~= "number" or d.cost < 0 or d.cost > 10 or d.cost ~= d.cost then bad("cost " .. tostring(d.cost)) end
        if d.type == "minion" and (type(d.atk) ~= "number" or type(d.hp) ~= "number" or d.hp < 1 or d.atk < 0) then bad("attack/health " .. tostring(d.atk) .. "/" .. tostring(d.hp)) end
        if d.type == "weapon" and (type(d.atk) ~= "number" or d.atk < 1 or (d.dur or 0) < 1) then bad("weapon " .. tostring(d.atk) .. "/" .. tostring(d.dur)) end
        local tx = d.text
        if d.type == "spell" and (type(tx) ~= "string" or tx == "") then bad("a spell with no text") end
        if type(tx) == "string" and (tx:find("%f[%a]nil%f[%A]") or tx:find("%%[sd]") or tx:find("{", 1, true) or tx:find("?", 1, true) and tx:find("^%?")) then bad("text looks unfinished: " .. tx) end
        if d.type == "spell" and (not d.ops or #d.ops == 0) and not d.special then bad("a spell that does nothing") end
        keys[#keys + 1] = { k = k, c = c, d = d }
      end
    end
    local errs, played = {}, {}
    local classes = B.CLASSES
    local pool = {}
    for _, e in ipairs(keys) do if e.d.tier ~= 7 then pool[#pool + 1] = e.k end end
    local cheap = {}
    for _, e in ipairs(keys) do if e.d.type == "minion" and e.d.cost <= 3 and e.d.tier < 5 then cheap[#cheap + 1] = e.k end end
    math.randomseed(12345)
    local function play(deckKey, cls, g)
      local other = {}
      for i = 1, 30 do other[i] = pool[math.random(#pool)] end
      local mine = {}
      for i = 1, 14 do mine[i] = deckKey end
      for i = 15, 30 do mine[i] = cheap[math.random(#cheap)] end
      local ok, e = pcall(function()
        local G = B.new({ decks = { mine, other }, classes = { cls, classes[math.random(#classes)] }, seed = math.random(1, 2000000000) })
        B.mulligan(G, 1, {}); B.mulligan(G, 2, {})
        local guard = 0
        while not G.over and guard < 400 do
          guard = guard + 1
          local s = G.cur
          local act = B.aiPick(G, s, 3)
          if act then B.exec(G, s, act) else B.endTurn(G, s) end
          G.ev = {}
        end
        if G.p[1].played and G.p[1].played[deckKey] then played[deckKey] = true end
      end)
      if not ok then errs[deckKey] = tostring(e):sub(1, 200) end
    end
    for i, e in ipairs(keys) do
      for g = 1, (i % PARTS == part - 1) and games or 0 do
        local cls = classes[((g - 1) % #classes) + 1]
        if e.d.hclass then cls = e.d.hclass end
        play(e.k, cls, g)
        if errs[e.k] then break end
      end
    end
    for i, e in ipairs(keys) do if i % PARTS == part - 1 then
      if errs[e.k] then problems[#problems + 1] = e.c.name .. ": a game with it raised: " .. errs[e.k] end
      if not played[e.k] and not errs[e.k] then neverPlayed[#neverPlayed + 1] = e.c.name .. " (" .. e.d.type .. ", cost " .. tostring(e.d.cost) .. ")" end
    end end
    local f = io.open(OUT .. "-" .. part .. ".txt", "w")
    f:write(string.format("%d cards in the engine, %d games each; %d problems; %d never played by the AI in its games\n", n, games, #problems, #neverPlayed))
    for _, p in ipairs(problems) do f:write("PROBLEM ", p, "\n") end
    for _, p in ipairs(neverPlayed) do f:write("NEVER ", p, "\n") end
    f:close()
    T.eq(#problems, 0, #problems .. " Arena problems, listed in " .. OUT .. "-" .. part .. ".txt")
  end } end
return list
