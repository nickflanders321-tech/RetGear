-- The card cleanup (v1.112): every creature has a look, items and places play like what they are and no two alike, the words fit their panel, and creatures that share a model stand apart.
return {
  {
    name = "card-cleanup",
    about = "looks for every creature, rules for every item and place, no doubled words, the type line and rules inside their panel, twins told apart, light left alone where the client can't say what it is",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      local U, B = RG.ArcadeUI, RG.Battle
      local list = function(t) table.sort(t); return table.concat(t, ", ", 1, math.min(#t, 12)) .. (#t > 12 and " and " .. (#t - 12) .. " more" or "") end
      -- looks
      local blank, held = {}, {}
      for _, c in ipairs(U.CARDS) do
        if c.kind == 2 and not c.mythic and RG.ArcadePortrait(c) == "scene" then blank[#blank + 1] = c.name end
      end
      for n in pairs(RG.ARCADE_HELD) do held[#held + 1] = n end
      T.eq(list(blank), "", "every creature card has a look")
      T.eq(list(held), "", "no card is held out of packs")
      for n in pairs(RG.ARCADE_LOOKALIKE) do T.ok(U.byKey[n] and U.byKey[n].kind == 2, n .. " (given a look) is a creature card") end
      -- rules
      local wrong, double, same, seen, long, noSlot, rolled = {}, {}, {}, {}, {}, {}, {}
      for _, c in ipairs(U.CARDS) do
        local d = B.derive(c)
        local text = d and d.text or ""
        if c.kind == 1 and not c.mythic and not c.road then   -- (a page of the Spellbook is worn nowhere)
          local slot = RG.ARCADE_ITEM_SLOT[c.name]
          if not slot then noSlot[#noSlot + 1] = c.name
          elseif (d.type == "weapon") ~= (slot == "weapon") then wrong[#wrong + 1] = c.name .. " (" .. slot .. ", plays as a " .. d.type .. ")" end
        end
        local was = {}
        for s in text:gmatch("[^%.]+%.") do
          s = s:gsub("^%s+", "")
          if was[s] then double[#double + 1] = c.name .. ": " .. s end
          was[s] = true
        end
        if (c.kind == 1 or c.kind == 3) and not c.mythic and not RG.ARCADE_ALT_OF[c.key or ""] then   -- (an alternate painting is the same card on purpose)
          local k = table.concat({ d.type, d.cost or "", d.atk or "", d.hp or "", text }, "|")
          if seen[k] then same[#same + 1] = c.name .. " = " .. seen[k] end
          seen[k] = c.name
          if d.group then rolled[#rolled + 1] = c.name end
          if #text > 140 then long[#long + 1] = c.name end
        end
      end
      T.eq(list(noSlot), "", "every item card says where it is worn")
      T.eq(list(wrong), "", "a weapon plays as a weapon and nothing else does")
      T.eq(list(double), "", "no card says a sentence twice")
      T.eq(list(same), "", "no two item or place cards are the same card")
      T.eq(list(rolled), "", "every item and place has rules of its own, none rolled")
      T.eq(list(long), "", "no item or place has more rules than its panel holds")
      local wolf = {}
      for _, n in ipairs({ "Rippa", "Leech Widow", "Skarresh" }) do
        if U.byKey[n] and (B.derive(U.byKey[n]).text or ""):find("Wolf Pup") then wolf[#wolf + 1] = n end
      end
      T.eq(list(wolf), "", "no fish, spider or salamander has wolf pups")
      -- the words in their panel, at the sizes cards are shown in
      local parent = T.G.CreateFrame("Frame", nil, T.G.UIParent); parent:SetSize(400, 600); parent:SetPoint("CENTER"); parent:Show()
      for _, cw in ipairs({ 124, 150, 180, 230 }) do
        local w = U.makeCard(parent, cw); w:SetPoint("CENTER")
        for _, n in ipairs({ "Magmus", "Buru the Gorger", "The Dark Portal" }) do
          U.paint(w, U.byKey[n], 1, 1)
          if w.type:IsShown() and w.text:GetText() and w.text:GetText() ~= "" then
            local _, size = w.type:GetFont()
            T.ok(w.type:GetHeight() >= size, n .. " at " .. cw .. ": the type line has room for its letters (" .. math.floor(w.type:GetHeight() * 10) / 10 .. " for " .. size .. ")")
            T.ok(w.type:GetBottom() >= w.text:GetTop() - 0.5, n .. " at " .. cw .. ": the rules start under it")
          end
        end
      end
      -- a Mythic's and a Camp card's rules stay in their panel (they are painted by their own function, which no card hook sees)
      local over = {}
      for _, cw in ipairs({ 126, 150, 180, 230 }) do
        local w = U.makeCard(parent, cw); w:SetPoint("CENTER")
        for _, c in ipairs(U.CARDS) do
          if c.mythic then
            U.paint(w, c, 1, 1)
            local mt = rawget(w, "mtext")
            if mt and mt:IsShown() and (mt:GetText() or "") ~= "" and mt:GetStringHeight() > mt:GetHeight() + 2.5 then over[#over + 1] = c.name .. " at " .. cw end
          end
        end
      end
      T.eq(list(over), "", "every Mythic's and Camp card's rules fit between its numbers")
      -- creatures with one model between them
      local by, alike = {}, {}
      for n, id in pairs(RG.ARCADE_NPC) do local i = RG.ArcadeTwin(n); if i and i <= #RG.ARCADE_TWIN_LOOK then
        local k = id .. ":" .. i; if by[k] then alike[#alike + 1] = n end; by[k] = n
      end end
      T.eq(list(alike), "", "creatures that share a model each stand their own way")
      -- light: a client that can't say how a model is lit is left alone, one that can gets its own light back stronger
      T.ok(pcall(RG.ArcadeLight, {}, U.byKey["Magmus"]) and pcall(RG.ArcadeLight, nil, nil), "a model with no light to ask for is no error")
      local m, set = { GetLight = function() return true, { ambientIntensity = 0.5, diffuseIntensity = 1, ambientColor = T.G.CreateColor(1, 1, 1), diffuseColor = T.G.CreateColor(1, 1, 1) } end }
      m.SetLight = function(_, on, l) set = l end
      RG.ArcadeLight(m, U.byKey["Magmus"])
      local first = set and set.ambientIntensity
      T.ok(first and first > 0.5, "a creature is lit a little stronger")
      RG.ArcadeLight(m, U.byKey["Magmus"])
      T.eq(set and set.ambientIntensity, first, "painted twice, it is no brighter than once")
      RG.ArcadeLight(m, nil)
      T.eq(set and set.ambientIntensity, 0.5, "a raider after it stands in the game's own light")
      -- nearer cameras never go inside the creature
      local near = {}
      for n, k in pairs(RG.ARCADE_CLOSER) do if not (k > 0.2 and k < 4) or not U.byKey[n] then near[#near + 1] = n .. " " .. k end end
      T.eq(list(near), "", "every measured camera belongs to a card and is a sane distance")
    end,
  },
}
