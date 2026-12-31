-- The gallery (v1.115, ArcadeGallery.lua): secret rares nobody is told about, alternate paintings, old prints, heroes, villains, paintings.
local function run(f, script) local fn = f:GetScript(script); if fn then fn(f, "LeftButton") end end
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
      for st, want in pairs({ alt = 80, old = 30, hero = 18, vil = 24, mur = 90, ride = 30, drg = 25, rel = 20, sec = 0 }) do T.eq(count(st), want, "cards of the " .. st .. " kind in the list") end
      -- nothing tells of a secret card before you own one
      local function said(name)
        for _, c in ipairs(U.CARDS) do if c.secret or c.name == name then return "the card list" end end
        for _, s in ipairs(U.getSets()) do if s.name:find("Secret") then return "the sets" end end
        for _, r in ipairs(RG.SearchAll and RG.SearchAll("The Defiler", 20) or {}) do if r.name == "The Defiler" then return "the search" end end
        for _, k in ipairs(B.poolKeys()) do if k:find("^Secret") then return "Discover" end end
        for _, r in ipairs(RG.ARCADE_DATA) do if r[9] and r[9]:find("^Secret") then return "the card data" end end
      end
      T.eq(said("The Defiler"), nil, "a secret card is nowhere before it is found")
      local SECRETS = 24
      T.eq(#RG.ARCADE_SECRETS, SECRETS, "secret cards")
      local _, own0, total0 = RG.ArcadeStats()
      local hid; for _, f in ipairs(RG.ARCADE_FEATS) do if f.id == "secret1" then hid = f.hidden end end
      T.eq(hid, true, "its achievement keeps quiet too")
      -- force one: it comes Holo or better, joins the list and its own page, and can't be crafted or traded
      local rate, alt, twin = RG.ARCADE_SECRET_RATE, RG.ARCADE_ALT_RATE, RG.ARCADE_ALT_TWIN
      RG.ARCADE_SECRET_RATE = 1
      local seen, dup = {}, nil
      for i = 1, SECRETS do
        local n = 0
        for _, x in ipairs(RG.ArcadeOpenPack("normal")) do
          if x.card.secret then n = n + 1; if seen[x.card.key] then dup = x.card.name end; seen[x.card.key] = x; if x.finish < 3 then T.ok(false, x.card.name .. " in print " .. x.finish) end end
        end
        T.eq(n, 1, "one secret to a pack, however lucky (pack " .. i .. ")")
      end
      T.eq(dup, nil, "as many packs, as many different secrets while there are new ones")
      RG.ARCADE_SECRET_RATE = rate
      T.eq(count("sec"), SECRETS, "all of them are in the list now"); T.eq(select(3, RG.ArcadeStats()), total0 + SECRETS, "and in the total")
      local page; for _, s in ipairs(U.getSets()) do if s.secret then page = s end end
      T.eq(page and #page.cards, SECRETS, "their Album page"); T.eq((a.setStage or {})[page.name], nil, "which pays nothing: that would tell how many there are")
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
      for _, c in ipairs(U.CARDS) do if c.road and ({ alt = 1, old = 1, hero = 1, vil = 1, mur = 1, ride = 1, drg = 1, rel = 1 })[c.road.st] then all[#all + 1] = c end end
      for i = 1, #RG.ARCADE_SECRETS do all[#all + 1] = RG.ArcadeSecretCard(i) end
      T.eq(#all, 341, "gallery cards")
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
      -- a mount runs, a relic floats, a dragon has its sparks; an ordinary card after them has none of it, and calm keeps them still
      for k, m in pairs({ ["Beast: Black War Wolf"] = "run", ["Relic: Thunderfury"] = "float", ["Flight: Ysera"] = "ember" }) do
        U.paint(w, U.byKey[k], 1, 1); T.ok(w.roadR[m], k .. " moves"); T.eq(w.roadEmb:IsShown() and true or false, m == "ember", k .. "'s sparks"); T.step(1)
        a.calm = true; U.paint(w, U.byKey[k], 1, 1); T.eq(w.roadR[m], nil, k .. " keeps still in calm"); a.calm = nil
      end
      U.paint(w, U.byKey["Beast: Lupos"], 1, 1); T.eq(w.roadEmb:IsShown() and true or false, false, "no sparks left behind")
      -- a hero goes in its own class's deck only
      for _, c in ipairs(all) do if c.road.cls then for _, cl in ipairs(B.CLASSES) do T.eq(B.classOK(B.defs[c.key], cl), cl == c.road.cls, c.name .. " in a " .. cl .. "'s deck") end end end
      -- two heroes for each class; the achievement counts classes, not heroes
      do
        local per, feat = {}, nil
        for _, c in ipairs(all) do if c.road.st == "hero" then per[c.road.cls] = (per[c.road.cls] or 0) + 1 end end
        for _, cl in ipairs(B.CLASSES) do T.eq(per[cl], 2, "heroes of the " .. cl) end
        for _, f in ipairs(RG.ARCADE_FEATS) do if f.id == "classhero" then feat = f end end
        local was = {}; for _, c in ipairs(all) do if c.road.st == "hero" then was[c.key] = a.cards[c.key] or false; a.cards[c.key] = nil end end
        T.eq(feat.have(a), 0, "no hero, no class")
        for _, c in ipairs(all) do if c.road.cls == "WARRIOR" or c.road.cls == "MAGE" then a.cards[c.key] = { 1 } end end
        T.eq(feat.have(a), 2, "four heroes of two classes count as two")
        for k, v in pairs(was) do a.cards[k] = v or nil end
      end
      -- the whole painting
      for i = 1, 9 do for _, c in ipairs(U.CARDS) do if c.road and c.road.mural == "Naxxramas" and c.road.cell == i then a.cards[c.key] = { 1 } end end end
      T.eq(RG.ArcadeMuralHave("Naxxramas"), 9, "nine pieces of Naxxramas")
      for _, m in ipairs({ "Molten Core", "Blackwing Lair", "Naxxramas", "Zul'Gurub", "Ruins of Ahn'Qiraj", "Temple of Ahn'Qiraj", "The Dark Portal", "Mount Hyjal", "The Fall of Lordaeron", "Gates of Ahn'Qiraj" }) do
        local cells = {}; for _, c in ipairs(U.CARDS) do if c.road and c.road.mural == m then cells[c.road.cell] = true end end
        T.eq(#cells, 9, m .. ": nine pieces, each in its place")
        local q = RG.ArcadeShowMural(m); T.eq(q.title:GetText(), m:upper(), m .. "'s painting"); q:Hide()
      end
      local p = RG.ArcadeShowMural("Naxxramas"); T.ok(p and p:IsShown(), "the painting opens"); T.eq(p.sub:GetText(), "The whole painting is yours", "and is whole"); p:Hide()
      -- the packs have fronts, and a deck code with a secret card finds it again
      for _, s in ipairs({ "Old School", "Heroes and Villains", "Grand Paintings", "Mounts and Beasts", "Dragonflights", "Relics" }) do local f, l = RG.PackCell(s); T.ok(f and f:find("GalleryPacks"), s .. " has its own front"); T.ok(l >= 0 and l < 1, s .. "'s place on the sheet"); T.ok(RG.PlaceArt(s), s .. " has a picture on its tile") end
    end,
  },
  {
    name = "gallery-reveals",
    about = "a secret card turns over in the dark with its back cracking, an alternate painting burns away the known one, calm reveals skip both, and skipping halfway leaves nothing behind",
    race = "Orc", class = "WARRIOR", level = 45,   -- (at 60 the gift would open over it)
    run = function(T)
      local RG, G = T.RG, T.G
      local U = RG.ArcadeUI
      local a = U.store(); a.coins = 1000000
      local real = RG.ArcadeOpenPack
      T.slash("/wp arcade"); for _ = 1, 10 do T.step(0.1) end
      if G.WaypathSetup then G.WaypathSetup:Hide() end
      local plain = {}
      for _, c in ipairs(U.CARDS) do if #plain < 4 and c.tier == 2 and not c.road then plain[#plain + 1] = c end end
      local secret, alt = RG.ArcadeSecretByKey("Secret: The Prince"), U.byKey["Alt: Hogger"]
      RG.ArcadeSecretShow(secret)
      -- a pack of four plain cards and the special one, dealt and ready to turn
      local function open(card, f, up)
        RG.ArcadeOpenPack = function()
          local got = {}
          for i = 1, 5 do local c = i == 3 and card or plain[i > 3 and i - 1 or i]; got[i] = RG.ArcadeAddPull(c, i == 3 and f or 1) end
          got[3].upgraded = up
          return got, true, {}, { kind = "normal", free = true, pityBefore = 0, sets = {}, streak = 0 }
        end
        G.WaypathArcade.buyNow("normal")
        local r = G.WaypathArcadePack
        for _ = 1, 3 do run(r.seal, "OnMouseDown", "LeftButton"); T.step(0.05); run(r.seal, "OnMouseUp", "LeftButton") end
        for _ = 1, 30 do T.step(0.1) end
        T.eq(r.phase, false, "the cards are dealt")
        return r, r.cards[3], r.got[3]
      end
      local function wait(s) for _ = 1, math.floor(s / 0.1 + 0.5) do T.step(0.1) end end   -- (the harness runs ten frames a second)
      local WAIT, STAY, FADE, HOLD, BURN = unpack(RG.ARCADE_REVEAL_TIMES)
      -- a secret
      local r, card, g = open(secret, 3)
      local lvl = card:GetFrameLevel()
      run(card.cover, "OnClick"); wait(WAIT - 0.3)
      local cr = card.cover.secretCracks
      T.ok(cr and cr:IsVisible() and cr[3]:GetAlpha() > 0.5, "its back is cracked through"); T.ok(card.cover:IsShown() and not card.cover.flipping == false, "and still face down")
      T.ok(card:GetFrameLevel() > lvl + 10, "above the dark")
      wait(1.6)
      T.ok(not card.cover:IsShown(), "it has turned"); T.eq(card.card, secret, "it is the secret card"); T.ok(not cr:IsVisible(), "no cracks on its face"); T.eq(r.flipped, 1, "one card turned")
      wait(STAY + FADE + 0.5)
      T.eq(card:GetFrameLevel(), lvl, "the light is back, and the card at its place")
      -- skipped halfway: the next pack is as any other
      r, card = open(secret, 3); run(card.cover, "OnClick"); wait(0.8); r:Hide(); r, card = open(plain[1], 1)
      T.ok(not card.cover.secretCracks:IsShown(), "no cracks left on the next pack"); T.eq(card:GetFrameLevel(), lvl, "nor a card out of place")
      -- the last card of a pack, all turned at once: the spotlight and the dark together
      r, card = open(secret, 4); run(r.all, "OnClick"); wait(12); T.eq(r.flipped, 5, "all five turned"); T.eq(card:GetFrameLevel(), lvl, "and each at its place")
      -- an alternate painting
      local base = U.byKey["Hogger"]
      r, card, g = open(alt, 2)
      T.eq(card.card, base, "face down it is the card you know"); run(card.cover, "OnClick"); wait(0.34 + 0.3)
      T.ok(not card.cover:IsShown(), "it turns at once"); T.eq(card.card, base, "as the card you know")
      wait(HOLD); T.eq(card.card, alt, "under the fire it is the other painting"); T.eq(card.finish, 2, "in its print")
      wait(BURN + 1.5); T.eq(card.card, alt, "and stays it")
      -- one whose print climbs does so after the fire
      r, card, g = open(alt, 3, 2); run(card.cover, "OnClick"); wait(0.6 + HOLD + BURN); T.eq(card.finish, 2, "still the lower print in the fire")
      wait(3); T.eq(card.finish, 3, "then it climbs"); T.eq(card.card, alt, "as the other painting")
      -- skipped halfway
      r, card = open(alt, 2); run(card.cover, "OnClick"); wait(0.34 + HOLD + 0.5); r:Hide(); r, card = open(plain[1], 1); T.eq(card.card, plain[1], "the next pack is as any other")
      run(card.cover, "OnClick"); wait(4); T.eq(card.card, plain[1], "and stays so")
      -- calm: neither
      a.calm = true
      r, card = open(secret, 3); run(card.cover, "OnClick"); wait(0.9); T.ok(not card.cover:IsShown(), "calm: a secret turns at once")
      r, card = open(alt, 2); T.eq(card.card, alt, "calm: an alternate is itself from the start"); r:Hide()
      a.calm = nil; RG.ArcadeOpenPack = real
      -- every card with another painting has one that can be in a pack
      for k, b in pairs(RG.ARCADE_ALT_OF) do T.ok(U.byKey[b] and U.byKey[b].tier, k .. ": " .. b .. " is in the packs") end
    end,
  },
}
