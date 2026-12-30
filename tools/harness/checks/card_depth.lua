-- v1.110.0: every card's line of story, linked cards, bosses that speak, the dungeon bosses' Full art scenes, the items' pictures and the rarer Legendaries.
return {
  {
    name = "card-depth",
    about = "every card has a line of its own; quotes, bonds and scenes name cards that exist; bonds pay once; bosses speak on their big card; Epics that were Legendary refund at the old value",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 30,
    run = function(T)
      local RG, G = T.RG, T.G
      local U = RG.ArcadeUI; local a = U.store()
      local names, seen = {}, {}
      for _, c in ipairs(U.CARDS) do
        names[c.name] = c
        local k = c.key or c.name
        local l = RG.ARCADE_LORE[k]
        if not (c.kind > 3 or c.mythic or c.tier == 7 or c.name == "Your Reflection" or c.name == "Tester") then
          T.ok(l and #l > 3 and #l <= 78, k .. " has its line")
          if l then T.ok(not seen[l], k .. ": no other card says that"); seen[l] = true end
        end
      end
      for n in pairs(RG.ARCADE_QUOTES) do T.ok(names[n] and names[n].kind == 2, "quoted: " .. n) end
      local cells = {}
      for n, cell in pairs(RG.ARCADE_FULL_SCENE) do T.ok(names[n] and names[n].kind == 2, "a scene for " .. n); T.ok(cell < 54 and not cells[cell], n .. " has a cell of its own"); cells[cell] = n end
      T.ok(#cells >= 50, "the scenes are there (" .. #cells .. ")")
      -- item pictures
      local without = {}
      for _, c in ipairs(U.CARDS) do if c.kind == 1 and not c.mythic and not c.road and not c.field and c.ref and not RG.ItemCell(c.ref) then without[#without + 1] = c.name end end
      T.ok(#without <= 12, "nearly every item has its own picture (" .. #without .. " without: " .. table.concat(without, ", "):sub(1, 300) .. ")")
      -- linked cards
      for _, b in ipairs(RG.ARCADE_BONDS) do for _, k in ipairs(b[3]) do T.ok(U.byKey[k], b[2] .. " links a real card: " .. k) end end
      a.cards["Stalagg"], a.cards["Feugen"], a.cards["Thaddius"] = { [1] = 1 }, { [2] = 1 }, nil
      local text = {}
      G.GameTooltip:SetOwner(G.UIParent, "ANCHOR_NONE"); G.GameTooltip:ClearLines()
      RG.ArcadeBondTip(U.byKey["Stalagg"])
      text[1] = G.GameTooltipTextLeft1 and G.GameTooltipTextLeft1:GetText()
      T.ok(text[1] and text[1]:find("Polarity Shift") and text[1]:find("7be08aFeugen") and text[1]:find("8a8a8aThaddius"), "its tip names its partners, owned and not: " .. tostring(text[1]))
      -- the big card: partners in frames, a boss that speaks
      local w = U.makeCard(G.UIParent, 230); w:Show()
      U.paint(w, U.byKey["Stalagg"], 1, 1, true)
      local b = rawget(w, "bonds")
      T.ok(b and b[1].pic:IsShown() and b[2].pic:IsShown(), "two partners on the picture")
      T.ok(RG.ArcadeSpeak(w), "Stalagg speaks")
      T.eq(rawget(w, "voice").box.text:GetText(), '"Stalagg crush you!"', "his line")
      U.paint(w, U.byKey["Cookie"], 1, 1, true)
      T.ok(not rawget(w, "voice").box:IsShown() and not b[1].pic:IsShown(), "another card on the same frame: line and partners gone")
      T.ok(not RG.ArcadeSpeak(w), "Cookie has nothing to say")
      -- scenes
      U.paint(w, U.byKey["Edwin VanCleef"], 4, 1, true)
      local s = rawget(w, "sceneArt")
      T.ok(s and s.on and s.place:IsShown() and s.boss:IsShown() and s.sparks:IsShown() and s.fr:IsShown(), "VanCleef's Full art is his scene, in three layers")
      T.ok(s.fr:GetFrameLevel() > w.artClip:GetFrameLevel() and s.fr:GetFrameLevel() < w.top:GetFrameLevel(), "the boss stands over the foil and under the words")
      local function x(t) return (select(4, t:GetPoint(1))) end
      RG.ArcadeSceneMove(w, 1, 0, 0)
      T.ok(x(s.place) < 0 and x(s.boss) > 0 and x(s.sparks) > x(s.boss), "turned, its layers move apart")
      for _, t in ipairs({ s.place, s.boss, s.sparks }) do T.ok(t:GetWidth() / 2 - math.abs(x(t)) >= w.artClip:GetWidth() / 2, "and none shows its edge") end
      local z = s.boss:GetWidth()
      T.ok(RG.ArcadeSceneLunge(w), "he comes at you"); T.step(0.15)
      T.ok(s.boss:GetWidth() > z * 1.03, "bigger for a moment"); for _ = 1, 12 do T.step(0.1) end
      T.ok(not s.lunge and s.boss:GetWidth() < z * 1.02, "and back")
      a.calm = true; RG.ArcadeSceneLunge(w); T.ok(not s.lunge, "calm: he stands still"); a.calm = nil
      T.ok(not (rawget(w, "model") and rawget(w, "model"):IsShown()), "with no model over it")
      U.paint(w, U.byKey["Edwin VanCleef"], 3, 1, true)
      T.ok(not s.on and not s.place:IsShown() and not s.fr:IsShown(), "his other prints aren't")
      U.paint(w, U.byKey["Mythic: The Deadmines"], 4, 1, true)
      T.ok(not s.on and not s.fr:IsShown() and w.model:IsShown(), "nor the dungeon's Mythic, which has his name")
      -- the rarer Legendaries
      local n5, old = 0, 0
      for _, c in ipairs(U.CARDS) do if c.tier == 5 then n5 = n5 + 1 end end
      for k, t in pairs(RG.ARCADE_WAS_TIER) do
        local c = U.byKey[k]
        T.ok(c and c.tier == 4 and t == 5, k .. " is Epic now")
        if c then old = old + 1; T.eq(RG.ArcadeRefundValue(c, 1), RG.ArcadeCraftCost({ tier = 5, kind = c.kind, name = k, dun = c.dun, bound = c.bound, field = c.field }, 1), k .. " refunds as a Legendary"); end
      end
      T.ok(old >= 40, old .. " cards moved; " .. n5 .. " Legendaries left")
    end,
  },
}
