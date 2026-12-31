-- The road cards (v1.113, ArcadeRoad.lua): 224 cards in five sets of their own, always for sale, and a Mythic for each holiday.
return {
  {
    name = "road-cards",
    about = "the five road sets and the holiday Mythics: every card whole and drawn, packs from their own set only, the Spellbook kept to its class, a widget that showed one shows an ordinary card clean again",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      local U, B = RG.ArcadeUI, RG.Battle
      local a = U.store(); a.coins = 100000
      -- both lists of files alike
      local function files(p) local t, f = {}, assert(io.open(p)); for l in f:lines() do l = l:gsub("%s+$", ""); if l:match("^%w.*%.lua$") then t[#t + 1] = l end end f:close(); return table.concat(t, "\n") end
      T.eq(files("Waypath.toc"), files("Waypath_Forever.toc"), "both toc files load the same files")
      -- the cards (the gallery's have a check of their own: gallery.lua)
      local GALLERY = { sec = true, alt = true, old = true, hero = true, vil = true, mur = true, ride = true, drg = true, rel = true }
      local list, bad, n, seenId = {}, {}, {}, {}
      local w = U.makeCard(T.G.UIParent, 230)
      local small, mid = U.makeCard(T.G.UIParent, 74), U.makeCard(T.G.UIParent, 100)
      for _, c in ipairs(U.CARDS) do
        if c.road and not GALLERY[c.road.st] then
          list[#list + 1] = c
          local r, d = c.road, B.derive(c)
          local function no(what) bad[#bad + 1] = c.name .. ": " .. what end
          if seenId[c.key or c.name] then no("twice in the list") end; seenId[c.key or c.name] = true
          if not (r.bg and RG.RoadCell(r.bg)) then no("no picture") end
          if not RG.ARCADE_ROAD_FRAME[r.st] then no("no frame " .. tostring(r.st)) end
          if not RG.ROAD_LAY[r.st] then no("no layout " .. tostring(r.st)) end
          if not (r.line and r.line ~= "") then no("no line under its name") end
          local lore = RG.ARCADE_LORE[c.key or c.name]; if not lore then no("no story") elseif #lore > 78 then no("a story of " .. #lore .. " letters") end
          if not d then no("no rules") else
            if not B.SIGNATURES[c.key or c.name] and not (B.MYTHIC and B.MYTHIC[c.key or c.name]) then no("no rules of its own") end
            if d.type == "minion" and not (d.atk and d.hp and d.hp > 0) then no("a creature without numbers") end
            if d.type == "spell" and (d.text or "") == "" then no("a spell that says nothing") end
            if (d.type == "minion") ~= (c.kind == 2) then no("kind " .. c.kind .. " plays as a " .. d.type) end
          end
          for f = 1, 5 do for _, x in ipairs({ w, mid, small }) do local ok, e = pcall(U.paint, x, c, f, 1); if not ok then no("print " .. f .. ": " .. tostring(e)) end end end
          if not c.key then n[c.dun or "?"] = (n[c.dun or "?"] or 0) + 1 end
        end
      end
      T.eq(table.concat(bad, "; "), "", "every road card is whole")
      T.eq(#list, 230, "road cards")
      for name, want in pairs({ ["Legends of the Road"] = 62, ["Famous Places"] = 46, ["Companions and Common Folk"] = 55, ["The Spellbook"] = 45, ["Battlegrounds"] = 16 }) do T.eq(n[name], want, "cards in " .. name) end
      -- a widget that showed one shows an ordinary card without a trace of it
      local plain; for _, c in ipairs(U.CARDS) do if c.kind == 2 and not c.mythic and not RG.ArcadeLookOf(c, 1) then plain = c break end end
      U.paint(w, plain, 1, 1)
      for _, k in ipairs({ "roadC", "roadM", "roadO", "roadName", "roadText", "roadStory", "roadLine", "roadCap" }) do T.eq(w[k]:IsShown() and true or false, false, k .. " is away on an ordinary card") end
      T.eq(w.name:GetText(), plain.name, "and the ordinary card has its name")
      -- the other half of a pair stands on the card, and is gone from an ordinary one
      U.paint(w, U.byKey["Goldshire by Day"], 1, 1)
      T.ok(rawget(w, "bonds") and w.bonds[1] and w.bonds[1].pic:IsShown(), "Goldshire by Day shows its night")
      U.paint(w, plain, 1, 1)
      T.eq(w.bonds[1].pic:IsShown() and true or false, false, "and an ordinary card doesn't")
      -- packs: never locked, their own cards only
      for _, name in ipairs(RG.ARCADE_ROAD_SETS) do
        local _, open = RG.ArcadeDungeonPacks(name)
        T.eq(open, true, name .. " packs are for sale to everyone")
        local other, got = nil, 0
        for _ = 1, 40 do
          local g, _, _, m = RG.ArcadeOpenPack("dungeon", name)
          if m and m.chaseFired then got = got - 1 end   -- (the Prismatic meter paid out: one more card)
          for _, x in ipairs(g or {}) do got = got + 1; if x.card.dun ~= name and x.card.tier ~= 7 and not (x.card.road and x.card.road.st == "alt") and not x.card.secret then other = x.card.name end end
        end
        T.eq(got, 200, name .. ": five cards to a pack"); T.eq(other, nil, name .. ": only its own cards")
        T.ok(RG.PlaceArt(name), name .. " has a picture on its tile")
      end
      -- and every regular pack holds them with all the others (the user's ask, 2026-12-31): about 1 card in 5, each set, each card's odds known;
      -- never a dungeon's, raid's or holiday's own
      do
        local cash = a.coins; a.coins = 1e7
        local n, road, sets, stray = 0, 0, {}, nil
        for i = 1, 900 do for _, x in ipairs(RG.ArcadeOpenPack(({ "normal", "jumbo", "super" })[i % 3 + 1]) or {}) do
          local c = x.card
          if c.tier ~= 7 and not c.secret and not (c.road and c.road.st == "alt") then
            n = n + 1
            if RG.ArcadeRoadSet(c.dun) then road = road + 1; sets[c.dun] = (sets[c.dun] or 0) + 1; if not x.odds then stray = c.name .. " has no odds" end elseif c.dun then stray = c.name end
          end
        end end
        a.coins = cash
        T.ok(road / n > 0.18 and road / n < 0.36, "about 1 card in 5 of a regular pack is a road or gallery card (" .. road .. " of " .. n .. ")")
        for _, s in ipairs(RG.ARCADE_ROAD_SETS) do T.ok((sets[s] or 0) > 5, s .. " comes in regular packs (" .. (sets[s] or 0) .. ")") end
        T.eq(stray, nil, "nothing that belongs to a dungeon, raid or holiday")
        local miss; for _, c in ipairs(U.CARDS) do if RG.ArcadeRoadSet(c.dun) and not RG.ArcadeCardOdds(c, 1) then miss = c.name end end
        T.eq(miss, nil, "every one of them can come")
      end
      -- the holidays' Mythics: one each, certain by the tenth pack
      for h in pairs(RG.ARCADE_HOLIDAYS_BY or { ["Lunar Festival"] = 1, ["Love is in the Air"] = 1, ["Children's Week"] = 1, ["Midsummer Fire Festival"] = 1, ["Hallow's End"] = 1, ["Feast of Winter Veil"] = 1 }) do
        local key = "Mythic: " .. h
        T.eq(RG.ARCADE_SET_MYTHIC[h], key, h .. " has its Mythic")
        a.dpk = a.dpk or {}; a.dpk[h] = 10   -- (ten earned: out of season they are not for sale)
        local at
        for i = 1, 10 do for _, x in ipairs(RG.ArcadeOpenPack("dungeon", h) or {}) do if x.card.key == key then at = at or i end end end
        T.ok(at, h .. ": its Mythic within ten packs")
      end
      -- a page of the Spellbook goes in its own class's deck and no other
      local c = 0
      for _, x in ipairs(list) do
        if x.road.cls then
          c = c + 1
          for _, cl in ipairs(B.CLASSES) do T.eq(B.classOK(B.defs[x.name], cl), cl == x.road.cls, x.name .. " in a " .. cl .. "'s deck") end
        end
      end
      T.eq(c, 45, "pages with a class")
      -- King Mukla's gift: a Coin in the other hand
      local G = B.new({ decks = { B.randomDeck({ "King Mukla", "Hogger" }, 6, math.random, nil, nil, "MAGE"), B.randomDeck({ "Hogger" }, 6, math.random, nil, nil, "MAGE") }, classes = { "MAGE", "MAGE" }, seed = 5 })
      B.mulligan(G, 1, {}); B.mulligan(G, 2, {})
      local s = G.cur; local P, F = G.p[s], G.p[3 - s]
      B.ensure("King Mukla"); P.hand = { "King Mukla" }; P.mana = 10; F.hand = {}
      B.play(G, s, 1)
      T.eq(#F.hand, 1, "King Mukla gives the opponent a Coin")
    end,
  },
}
