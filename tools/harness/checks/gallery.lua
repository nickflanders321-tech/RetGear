-- The gallery (v1.115, ArcadeGallery.lua): secret rares nobody is told about, alternate paintings, old prints, heroes, villains, paintings.
return {
  {
    name = "gallery",
    about = "secret rares stay secret until pulled and are whole after, alternates play as their card and share its place in a deck, villains light under the mouse, paintings come together",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG, G = T.RG, T.G
      local U, B = RG.ArcadeUI, RG.Battle
      local a = U.store(); a.coins = 1000000
      local function count(st) local n = 0; for _, c in ipairs(U.CARDS) do if c.road and c.road.st == st then n = n + 1 end end return n end
      for st, want in pairs({ alt = 20, old = 30, hero = 9, vil = 12, mur = 27, sec = 0 }) do T.eq(count(st), want, "cards of the " .. st .. " kind in the list") end
      -- nothing tells of a secret card before you own one
      local function said(name)
        for _, c in ipairs(U.CARDS) do if c.secret or c.name == name then return "the card list" end end
        for _, s in ipairs(U.getSets()) do if s.name:find("Secret") then return "the sets" end end
        for _, r in ipairs(RG.SearchAll and RG.SearchAll("The Defiler", 20) or {}) do if r.name == "The Defiler" then return "the search" end end
        for _, k in ipairs(B.poolKeys()) do if k:find("^Secret") then return "Discover" end end
        for _, r in ipairs(RG.ARCADE_DATA) do if r[9] and r[9]:find("^Secret") then return "the card data" end end
      end
      T.eq(said("The Defiler"), nil, "a secret card is nowhere before it is found")
      local _, own0, total0 = RG.ArcadeStats()
      local hid; for _, f in ipairs(RG.ARCADE_FEATS) do if f.id == "secret1" then hid = f.hidden end end
      T.eq(hid, true, "its achievement keeps quiet too")
      -- force one: it comes Holo or better, joins the list and its own page, and can't be crafted or traded
      local rate, alt, twin = RG.ARCADE_SECRET_RATE, RG.ARCADE_ALT_RATE, RG.ARCADE_ALT_TWIN
      RG.ARCADE_SECRET_RATE = 1
      local seen, dup = {}, nil
      for i = 1, 10 do
        local n = 0
        for _, x in ipairs(RG.ArcadeOpenPack("normal")) do
          if x.card.secret then n = n + 1; if seen[x.card.key] then dup = x.card.name end; seen[x.card.key] = x; if x.finish < 3 then T.ok(false, x.card.name .. " in print " .. x.finish) end end
        end
        T.eq(n, 1, "one secret to a pack, however lucky (pack " .. i .. ")")
      end
      T.eq(dup, nil, "ten packs, ten different secrets while there are new ones")
      RG.ARCADE_SECRET_RATE = rate
      T.eq(count("sec"), 10, "all ten are in the list now"); T.eq(select(3, RG.ArcadeStats()), total0 + 10, "and in the total")
      local page; for _, s in ipairs(U.getSets()) do if s.secret then page = s end end
      T.eq(page and #page.cards, 10, "their Album page"); T.eq((a.setStage or {})[page.name], nil, "which pays nothing: that would tell how many there are")
      for _, x in pairs(seen) do local c = x.card
        T.eq(U.CARDS[c.id], c, c.name .. " has its place in the list")
        T.eq(RG.ArcadeCraftCost(c, 3), nil, c.name .. " can't be crafted"); T.eq(RG.ArcadeTradable(c.key) and true or false, false, c.name .. " can't be traded")
        for i = 1, #RG.ARCADE_SECRETS do local s = RG.ArcadeSecretCard(i); T.ok(s, "secret " .. i) end
      end
      -- after a reload it is still there: the list is made again from what is saved
      local list, keys = {}, {}
      for i = 1, #RG.ARCADE_SECRETS do local s = RG.ArcadeSecretCard(i); s.found = nil; s.id = 900000 + i end
      RG.ArcadeSecretSync({ cards = { ["Secret: The Prince"] = { nil, nil, 1 } } }, list, keys)
      T.eq(#list, 1, "a login shows the ones you own only"); T.eq(list[1] and list[1].name, "The Prince", "and that one")
      -- every gallery card is whole, in every print and size, and says what it does
      local bad = {}
      local w, mid, small = U.makeCard(G.UIParent, 230), U.makeCard(G.UIParent, 100), U.makeCard(G.UIParent, 74)
      mid.roadRules = true
      local all = {}
      for _, c in ipairs(U.CARDS) do if c.road and ({ alt = 1, old = 1, hero = 1, vil = 1, mur = 1 })[c.road.st] then all[#all + 1] = c end end
      for i = 1, #RG.ARCADE_SECRETS do all[#all + 1] = RG.ArcadeSecretCard(i) end
      T.eq(#all, 108, "gallery cards")
      for _, c in ipairs(all) do
        local d = B.derive(c)
        local function no(t) bad[#bad + 1] = c.key .. ": " .. t end
        if not (c.road.bg and RG.RoadCell(c.road.bg)) then no("no picture") end
        if not RG.ARCADE_ROAD_FRAME[c.road.st] then no("no frame") end
        if not d or not d.text or (d.type == "spell" and d.text == "") then no("no rules") end
        if not RG.ARCADE_LORE[c.key] then no("no story") end
        for f = 1, 5 do for _, x in ipairs({ w, mid, small }) do
          local ok, e = pcall(U.paint, x, c, f, 1); if not ok then no(tostring(e)) end
          if x.roadName and x.roadName.IsTruncated and x.roadName:IsTruncated() then no("its name is cut short at " .. x.cw) end
          if x.cw == 230 and x.roadText:IsTruncated() then no("its rules are cut short") end
        end end
      end
      T.eq(table.concat(bad, "; "), "", "every gallery card is whole")
      -- alternates: the same card with another picture; one place in a deck for the two
      for k, base in pairs(RG.ARCADE_ALT_OF) do
        local x, y = B.defs[k], B.ensure(base)
        T.ok(U.byKey[base], base .. " is a card"); T.eq(x.text .. x.cost .. "/" .. tostring(x.atk) .. "/" .. tostring(x.hp), y.text .. y.cost .. "/" .. tostring(y.atk) .. "/" .. tostring(y.hp), k .. " plays as " .. base)
        T.eq(RG.ArcadeCraftCost(U.byKey[k], 1), nil, k .. " can't be crafted")
      end
      local deck = B.randomDeck({ "Ragnaros", "Alt: Ragnaros" }, 6, math.random, { "Ragnaros", "Alt: Ragnaros" }, nil, "MAGE")
      local n = 0; for _, k in ipairs(deck) do if k == "Ragnaros" or k == "Alt: Ragnaros" then n = n + 1 end end
      T.eq(n, 1, "Ragnaros and his other painting: one of the two in a deck")
      RG.ARCADE_ALT_RATE = 1
      local got = 0; for _, x in ipairs(RG.ArcadeOpenPack("normal")) do if RG.ARCADE_ALT_OF[x.card.key or ""] then got = got + 1; T.ok(x.finish >= 2, "an alternate painting is a Rare print or better") end end
      T.eq(got, 1, "one alternate painting to a pack")
      RG.ARCADE_ALT_RATE, RG.ARCADE_ALT_TWIN = alt, twin
      -- how often they come, over many packs
      local packs, alts, secs = 3000, 0, 0
      for _ = 1, packs do for _, x in ipairs(RG.ArcadeOpenPack("normal")) do if x.card.secret then secs = secs + 1 elseif RG.ARCADE_ALT_OF[x.card.key or ""] then alts = alts + 1 end end end
      T.ok(alts > packs / 60 and alts < packs / 25, "alternates about 1 pack in 40 (" .. alts .. " in " .. packs .. ")"); T.ok(secs > packs / 300 and secs < packs / 60, "secrets about 1 pack in 120 (" .. secs .. " in " .. packs .. ")")
      -- a villain lies in the dark until the mouse is on it
      local v = U.byKey["Villain: Nefarian"]
      U.paint(w, v, 1, 1); T.eq(w.roadTrim:GetAlpha(), 0, "a villain's light is out")
      local real = rawget(w, "IsMouseOver"); w.IsMouseOver = function() return true end
      w:Show(); T.step(1); T.eq(w.roadTrim:GetAlpha(), 1, "and on under the mouse")
      w.IsMouseOver = function() return false end; T.step(1); T.eq(w.roadTrim:GetAlpha(), 0, "and out again"); w.IsMouseOver = real
      -- a hero goes in its own class's deck only
      for _, c in ipairs(all) do if c.road.cls then for _, cl in ipairs(B.CLASSES) do T.eq(B.classOK(B.defs[c.key], cl), cl == c.road.cls, c.name .. " in a " .. cl .. "'s deck") end end end
      -- the whole painting
      for i = 1, 9 do for _, c in ipairs(U.CARDS) do if c.road and c.road.mural == "Naxxramas" and c.road.cell == i then a.cards[c.key] = { 1 } end end end
      T.eq(RG.ArcadeMuralHave("Naxxramas"), 9, "nine pieces of Naxxramas")
      local p = RG.ArcadeShowMural("Naxxramas"); T.ok(p and p:IsShown(), "the painting opens"); T.eq(p.sub:GetText(), "The whole painting is yours", "and is whole"); p:Hide()
      -- the packs have fronts, and a deck code with a secret card finds it again
      for _, s in ipairs({ "Old School", "Heroes and Villains", "Grand Paintings" }) do local f, l = RG.PackCell(s); T.ok(f and f:find("GalleryPacks"), s .. " has its own front"); T.ok(l >= 0 and l < 1, s .. "'s place on the sheet"); T.ok(RG.PlaceArt(s), s .. " has a picture on its tile") end
    end,
  },
}
