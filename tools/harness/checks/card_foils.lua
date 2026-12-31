-- The foils: every finish wears its own pattern and no other, nothing is left when a card widget is used again, a small
-- card moves only while it is pointed at, calm stands still, and every card can be drawn in every finish.
return {
  {
    name = "card-foils",
    about = "one foil pattern for each finish, behind the character; hidden on Common, on cards you don't own and on a repaint",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG, G = T.RG, T.G
      local U = RG.ArcadeUI
      local host = G.CreateFrame("Frame", nil, G.UIParent); host:SetSize(900, 420); host:SetPoint("CENTER"); host:Show()
      local big, deal, small = U.makeCard(host, 230), U.makeCard(host, 136), U.makeCard(host, 104)
      local ws = { big, deal, small }
      for i, w in ipairs(ws) do w:SetPoint("TOPLEFT", host, "TOPLEFT", (i - 1) * 260, 0) end
      -- what a card wears: the pattern in use, and how many textures of every pattern it ever wore are showing
      local function worn(w)
        local st = rawget(w, "foil2")
        if not st then return nil, 0, 0 end
        local on, stray = 0, 0
        for _, s in pairs(st.sets) do for i = 1, #s do if s[i]:IsShown() then if s == st.set then on = on + 1 else stray = stray + 1 end end end end
        if st.rim and not st.rimOn and st.rim[1]:IsShown() then stray = stray + 1 end
        return st.set and st.set.kind, on, stray
      end
      local boss, item = U.byKey["Defias Pirate"], U.byKey["High Warlord's Cleaver"]
      local want = { [2] = "silver", [3] = "runes", [4] = "ley", [5] = "leaf" }
      for _, c in ipairs({ boss, item }) do
        for f = 1, 5 do
          for _, w in ipairs(ws) do
            U.paint(w, c, f, 1)
            local kind, on, stray = worn(w)
            local at = c.name .. ", print " .. f .. ", " .. w.cw .. " wide"
            T.eq(kind, want[f], at .. ": its own pattern")
            T.ok((on > 0) == (want[f] ~= nil) and stray == 0, at .. ": only its own textures show (" .. on .. ", " .. stray .. " left over)")
            T.ok(f == 1 or not (w.foil:IsShown() or w.sheen:IsShown()), at .. ": the old sweep is gone")
          end
        end
      end
      -- a painted boss or place has its own shimmer (ArcadeRoad.lua), and none of these
      for _, c in ipairs({ U.byKey["Herod"], U.byKey["Dun Morogh"] }) do
        for f = 1, 5 do
          if RG.ArcadeLookOf(c, f) then
            U.paint(big, c, f, 1); local _, on, stray = worn(big)
            T.ok(on + stray == 0 and (big.roadFoil:IsShown() and true or false) == (f > 1), c.name .. ", print " .. f .. ": the painted cards' shimmer")
          end
        end
      end
      -- under the character, never over the words
      U.paint(big, boss, 3, 1)
      local s = rawget(big, "foil2").set
      T.ok(s.fr == big.artClip and s.fr:GetFrameLevel() < big.model:GetFrameLevel() and big.model:GetFrameLevel() < big.top:GetFrameLevel(), "the pattern is under the model, and both under the words")
      -- not owned, and emptied
      U.paint(big, boss, nil); T.eq((worn(big)), nil, "a card you don't own has no foil")
      U.paint(big, boss, 5, 1); U.paint(big, nil); local _, on, stray = worn(big); T.eq(on + stray, 0, "an emptied card has none")
      -- a dungeon's Mythic and a painted one
      local heart, wander = U.byKey["Mythic: The Deadmines"], U.byKey["The Wanderer"]
      U.paint(big, heart, 4, 1); T.eq((worn(big)), "crystal", "a dungeon's Mythic is cut crystal")
      U.paint(big, wander, 5, 1); T.eq((worn(big)), "crystal", "a Prismatic is cut crystal")
      U.paint(big, wander, 4, 1); T.eq((worn(big)), nil, "a painted Mythic keeps its own shimmer")
      T.ok(big.prism:IsShown(), "and its turning edge")
      -- Winter Veil
      local wv = U.byKey["Great-father Winter"]
      U.paint(big, wv, 3, 1); T.eq((worn(big)), "runes", "a Winter Veil Holo has the runes"); T.ok(not big.wv.sweep:IsShown(), "and one light, not two")
      U.paint(big, wv, 5, 1); T.eq((worn(big)), "leaf", "a Frostbound card has the leaf, in ice")
      -- it moves where it should
      local function look(w) local s0 = rawget(w, "foil2").set; local t = {}; for i = 1, #s0 do t[#t + 1] = tostring(s0[i]:GetAlpha()) .. ":" .. tostring((s0[i]:GetTexCoord())) end; return table.concat(t, " ") end
      for f = 3, 5 do
        U.paint(deal, boss, f, 1); U.paint(small, boss, f, 1)
        local a, b = look(deal), look(small)
        T.step(1.1)
        T.ok(look(deal) ~= a, "print " .. f .. " moves on a dealt card")
        T.eq(look(small), b, "print " .. f .. " stands still on a small card")
        T.W.runScript(small, "OnEnter"); T.step(1.1); T.ok(look(small) ~= b, "until you point at it")
        T.W.runScript(small, "OnLeave"); T.eq(look(small), b, "and still again after")
      end
      local a = U.store(); a.calm = true
      U.paint(big, boss, 3, 1); local k = look(big); T.step(1.1); T.eq(look(big), k, "calm: a big card stands still too")
      a.calm = nil
      -- (a minute of it, for faults: the game would show an error)
      U.paint(big, boss, 5, 1); T.step(12)
      -- every card in every finish
      local orig, n, bad = RG.ArcadeCardHooks, 0, {}
      for _, c in ipairs(U.CARDS) do
        for f = 1, 5 do
          local w = ws[n % 3 + 1]
          if not (c.mythic and f < 4) then
            n = n + 1
            local ok, err = pcall(U.paint, w, c, f, 1)
            -- (the card's hooks run in a pcall: run the last word again in the open)
            if ok then ok, err = pcall(RG.ArcadeFoilDress, w, c, f) end
            local st = rawget(w, "foil2")
            if ok and st and st.set then ok, err = pcall(RG.ArcadeFoilStep, w, st, G.GetTime() + n % 7, 0.03) end
            local kind, _, left = worn(w)
            if not ok then bad[#bad + 1] = c.name .. " " .. f .. ": " .. tostring(err)
            elseif kind ~= RG.ArcadeFoilKind(c, f) or left > 0 then bad[#bad + 1] = c.name .. " " .. f .. ": wears " .. tostring(kind) end
          end
        end
      end
      T.eq(table.concat(bad, "\n", 1, math.min(#bad, 8)), "", n .. " cards drawn, every finish")
      host:Hide()
    end,
  },
}
