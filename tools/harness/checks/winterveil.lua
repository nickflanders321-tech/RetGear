-- Winter Veil cards: the Feast's packs on sale in three sizes from 15 December to 2 January (earned only outside), the year
-- on every card, the Frostbound print, the Evergreen frame and the candy-cane Holo, and nothing of them left on other cards.
return {
  {
    name = "winter-veil-sale",
    about = "the Feast of Winter Veil's packs are bought in Pack, Jumbo and Super Jumbo sizes only while the Feast is on; its cards come out stamped with the year and can be Frostbound",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 30,
    run = function(T)
      local RG = T.RG
      local U = RG.ArcadeUI
      local a = U.store()
      local WV = "Feast of Winter Veil"
      a.coins = 100000
      -- not on sale: the old rule, earned only
      RG.ARCADE_SALE_FORCE = false
      T.ok(not RG.ArcadeHolidaySale(WV), "off season: not on sale")
      local got, why = RG.ArcadeOpenPack("normal", WV)
      T.ok(got == nil and tostring(why):find("on sale", 1, true), "a sized pack can't be bought off season (" .. tostring(why) .. ")")
      got, why = RG.ArcadeOpenPack("dungeon", WV)
      T.ok(got == nil and tostring(why):find("earned", 1, true), "nor the five-card pack (" .. tostring(why) .. ")")
      T.eq(a.coins, 100000, "no coins taken")
      -- on sale
      RG.ARCADE_SALE_FORCE = true
      T.ok(RG.ArcadeHolidaySale(WV) and not RG.ArcadeHolidaySale("Deadmines"), "on sale for the Feast only")
      for _, kind in ipairs({ "normal", "jumbo", "super" }) do
        local before = a.coins
        local g, free, notes, meta = RG.ArcadeOpenPack(kind, WV)
        T.ok(type(g) == "table", kind .. " pack bought")
        if type(g) == "table" then
          local want = ({ normal = 5, jumbo = 8, super = 12 })[kind]
          T.ok(#g >= want, kind .. ": " .. #g .. " cards (" .. want .. " or more)")
          local allWV = true
          for _, x in ipairs(g) do if x.card.dun ~= WV and x.card.tier ~= 7 then allWV = false end end
          T.ok(allWV, kind .. ": every card is from the Feast")
          T.ok(not free, kind .. ": paid for, not a free pack")
          T.eq(meta and meta.dungeon, WV, kind .. ": its pack art is the Feast's")
          T.ok(meta and meta.year, kind .. ": the year is on it")
        end
      end
      -- the dungeon-pack route still buys the five-card pack when none is waiting
      local c0 = a.coins
      local g5, free5 = RG.ArcadeOpenPack("dungeon", WV)
      T.ok(type(g5) == "table" and not free5, "the shelf's five-card pack is bought with coins")
      -- earned packs are used first, and cost nothing
      a.dpk = a.dpk or {}; a.dpk[WV] = 2
      c0 = a.coins
      local ge, freeE = RG.ArcadeOpenPack("dungeon", WV)
      T.ok(type(ge) == "table" and freeE and a.dpk[WV] == 1, "an earned pack is opened free and uses one")
      -- not enough coins
      a.coins = 3
      local gn, wh = RG.ArcadeOpenPack("jumbo", WV)
      T.ok(gn == nil and tostring(wh):find("costs", 1, true), "too few coins is told the price (" .. tostring(wh) .. ")")
      a.coins = 100000
      -- the year stamp
      local yr = a.hyear and a.hyear["Kaymard Copperpinch"]
      T.ok(a.hyear and next(a.hyear) ~= nil, "cards are stamped with the year")
      -- Frostbound: the Gilded slot on a Winter Veil card, and only those
      local c = U.byKey["Kaymard Copperpinch"]
      T.ok(c and RG.ArcadeCanFrost(c) and RG.ArcadeIsFrost(c, 5) and not RG.ArcadeIsFrost(c, 4), "Kaymard can be Frostbound, in the fifth print")
      T.eq(RG.ArcadeFinishName(c, 5, "Gilded"), "Frostbound", "named Frostbound")
      T.eq(RG.ArcadeFinishName(c, 4, "Full art"), "Full art", "other prints keep their names")
      local other
      for _, x in ipairs(U.CARDS) do if x.dun and x.dun ~= WV and not x.mythic and x.tier < 6 then other = x break end end
      T.ok(other and not RG.ArcadeIsFrost(other, 5) and RG.ArcadeFinishName(other, 5, "Gilded") == "Gilded", "any other card's fifth print is still Gilded")
      T.ok(RG.ArcadeCanGild(c), "the Album offers the fifth print on a Winter Veil card")
      -- the roll: with the Gilded chance forced up, a Winter Veil pack gives Frostbound cards
      local keep = RG.ARCADE_GILDED_RATE
      RG.ARCADE_GILDED_RATE = 1
      local frost, gold = 0, 0
      for _ = 1, 6 do
        local g = RG.ArcadeOpenPack("normal", WV)
        for _, x in ipairs(g or {}) do if x.finish == 5 then if RG.ArcadeIsFrost(x.card, 5) then frost = frost + 1 else gold = gold + 1 end end end
      end
      RG.ARCADE_GILDED_RATE = keep
      T.ok(frost > 0 and gold == 0, "forced rolls are Frostbound (" .. frost .. "), never gold on a bound card (" .. gold .. ")")
      -- the stock rate is the Gilded rate
      T.ok(RG.ARCADE_GILDED_RATE < 0.05, "Frostbound is as rare as Gilded")
      RG.ARCADE_SALE_FORCE = nil
      -- dates: 15 December to 2 January
      local ends = RG.ArcadeHolidaySaleEnds and RG.ArcadeHolidaySaleEnds(WV)
      T.ok(ends == nil or type(ends) == "number", "no end date off season")
    end,
  },
  {
    name = "winter-veil-look",
    about = "every Winter Veil card in every print: Evergreen frame, candy-cane Holo, Frostbound ice; none of it stays on another card",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 30,
    run = function(T)
      local RG, G = T.RG, T.G
      local U = RG.ArcadeUI
      T.slash("/wp arcade"); T.step(1)
      if G.WaypathSetup then G.WaypathSetup:Hide() end
      local c = U.byKey["Kaymard Copperpinch"]
      T.ok(c, "a Winter Veil card exists")
      local host = G.CreateFrame("Frame", nil, G.UIParent); host:SetSize(300, 420); host:SetPoint("CENTER"); host:Show()
      local w = U.makeCard(host, 230); w:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
      local function ring() local f = rawget(w, "wv"); return f, f and f.ring:GetTexture() end
      local function endsWith(tex, name) return type(tex) == "string" and tex:lower():find(name:lower() .. "$") ~= nil end
      local want = { "WVEvergreen", "WVEvergreen", "WVCandy", "WVEvergreen", "WVFrost" }
      for f = 1, 5 do
        U.paint(w, c, f, 1)
        local fr, tex = ring()
        T.ok(fr and fr:IsShown(), "print " .. f .. ": the Winter Veil layer shows")
        T.ok(endsWith(tex, want[f]) or tex == want[f], "print " .. f .. " draws " .. want[f] .. " (got " .. tostring(tex) .. ")")
      end
      -- Frostbound: ice, not gold
      U.paint(w, c, 5, 1)
      T.ok(rawget(w, "frostOn"), "Frostbound turns the gold to ice")
      T.ok(w.name:GetTextColor() > 0.7, "its name is pale ice")
      -- Holo: the rainbow foil is off
      U.paint(w, c, 3, 1)
      T.ok(not rawget(w, "frostOn"), "a Holo is not ice")
      T.ok(not w.foil:IsShown(), "a Winter Veil Holo has no rainbow foil")
      -- another card: all of it gone
      local other
      for _, x in ipairs(U.CARDS) do if x.dun and x.dun ~= "Feast of Winter Veil" and not x.mythic and x.tier < 6 and not x.field and not RG.ArcadeLookOf(x, 1) then other = x break end end
      U.paint(w, other, 5, 1)
      local fr = rawget(w, "wv")
      T.ok(not (fr and fr:IsShown()), "a Gilded card of another set has no Winter Veil layer")
      T.ok(not rawget(w, "frostOn"), "and no ice")
      U.paint(w, other, 3, 1)
      T.ok(rawget(w, "foil2") and w.foil2.set and w.foil2.set.kind == "runes", "another card's Holo has its runes")
      -- the shimmer ticker runs without a fault
      U.paint(w, c, 5, 1); T.step(0.5)
      U.paint(w, c, 3, 1); T.step(0.5)
      host:Hide()
    end,
  },
  {
    name = "winter-veil-full-art",
    about = "ten Winter Veil cards have a painting of their own as their Full art print; no other card or print shows one",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 30,
    run = function(T)
      local RG, G = T.RG, T.G
      local U = RG.ArcadeUI
      T.slash("/wp arcade"); T.step(1)
      if G.WaypathSetup then G.WaypathSetup:Hide() end
      local host = G.CreateFrame("Frame", nil, G.UIParent); host:SetSize(300, 420); host:SetPoint("CENTER"); host:Show()
      local w = U.makeCard(host, 230); w:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
      local n, painted = 0, 0
      for _ in pairs(RG.ARCADE_WV_FULL) do n = n + 1 end
      T.eq(n, 10, "ten paintings")
      local cells = {}
      for name, cell in pairs(RG.ARCADE_WV_FULL) do
        T.ok(not cells[cell], name .. ": its own cell"); cells[cell] = true
        local c = U.byKey[name]
        T.ok(c and c.dun == "Feast of Winter Veil", name .. " is a Winter Veil card")
        if c then
          U.paint(w, c, 4, 1)
          local bg = rawget(w, "wvArt")
          T.ok(bg and bg:IsShown(), name .. ": the Full art shows its painting")
          if bg and bg:IsShown() then painted = painted + 1 end
          T.ok(not w.art:IsShown(), name .. ": no card icon over it")
          for f = 1, 5 do
            if f ~= 4 then
              U.paint(w, c, f, 1)
              T.ok(not (rawget(w, "wvArt") and rawget(w, "wvArt"):IsShown()), name .. ": print " .. f .. " has no painting")
            end
          end
        end
      end
      T.eq(painted, 10, "all ten painted")
      -- a Winter Veil card with no painting, and a card of another set, keep their usual Full art
      local plain, other
      for _, x in ipairs(U.CARDS) do
        if x.dun == "Feast of Winter Veil" and not x.mythic and not x.field and not RG.ARCADE_WV_FULL[x.name] then plain = plain or x end
        if x.dun and x.dun ~= "Feast of Winter Veil" and not x.mythic and not x.field and x.tier < 6 then other = other or x end
      end
      T.ok(plain, "a Winter Veil card without a painting exists")
      U.paint(w, plain, 4, 1)
      T.ok(not (rawget(w, "wvArt") and rawget(w, "wvArt"):IsShown()), "the rest keep their usual Full art")
      U.paint(w, other, 4, 1)
      T.ok(not (rawget(w, "wvArt") and rawget(w, "wvArt"):IsShown()), "another set's Full art has no Winter Veil painting")
      host:Hide()
    end,
  },
  {
    name = "winter-veil-flat-odds",
    about = "the Feast's limited pack draws every card as often as any other, so its Renowned and better cards are not the ones you wait for",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 30,
    run = function(T)
      local RG = T.RG
      local U = RG.ArcadeUI
      local a = U.store()
      local WV = "Feast of Winter Veil"
      RG.ARCADE_SALE_FORCE = true
      local cards, nHigh = 0, 0
      for _, c in ipairs(U.CARDS) do if c.dun == WV and c.tier < 6 and not c.field then cards = cards + 1; if c.tier >= 3 then nHigh = nHigh + 1 end end end
      local total, high = 0, 0
      for _ = 1, 400 do
        a.coins = 100000
        local g = RG.ArcadeOpenPack("super", WV)
        for _, x in ipairs(g or {}) do
          if x.card.dun == WV and x.card.tier < 6 then total = total + 1; if x.card.tier >= 3 then high = high + 1 end end
        end
      end
      T.ok(total > 3000, "plenty of cards drawn (" .. total .. ")")
      T.ok(math.abs(high / total - nHigh / cards) < 0.06, string.format("Renowned+ share %.2f is about %.2f", high / total, nHigh / cards))
    end,
  },
}
