-- The card rework: items show their own model's picture and stand in the place they come from, their rules follow what they are, and a card that shipped under a test name keeps its copies.
return {
  {
    name = "card-rework",
    about = "item pictures, item homes, rules by slot, set themes, the four creatures the client leaves blank, and Forlorn Ridge's old name",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      local U, B = RG.ArcadeUI, RG.Battle
      local art, homes, noHome, wrong = 0, 0, {}, {}
      for _, c in ipairs(U.CARDS) do
        if c.kind == 1 and not c.mythic then
          local file, l, r, t, b = RG.ItemCell(c.ref)
          if file then
            art = art + 1
            if not (l >= 0 and r <= 1 and t >= 0 and b <= 1 and l < r and t < b) then wrong[#wrong + 1] = c.name .. " (cell)" end
          end
          if RG.ArcadeHome(c) then homes = homes + 1 else noHome[#noHome + 1] = c.name end
          local d, slot = B.derive(c), RG.ARCADE_ITEM_SLOT[c.name]
          if slot and (d.type == "weapon") ~= (slot == "weapon") and (d.type == "weapon" or not (d.sig or d.hclass)) then wrong[#wrong + 1] = c.name .. " (a " .. slot .. " that is a " .. d.type .. ")" end
        end
      end
      T.ok(art >= 350, "items with their own picture: " .. art)
      T.eq(table.concat(noHome, ", "), "", "every item has a place behind it")
      T.eq(table.concat(wrong, ", "), "", "a weapon is a weapon and nothing else is")
      for _, n in ipairs({ "Ragnaros", "Hakkar", "Onyxia", "Sorrow Wing" }) do
        T.eq((RG.ArcadePortrait(U.byKey[n])), "tex", n .. " shows its picture, not a model")
      end
      for _, d in ipairs(RG.ARCADE_DUNGEONS) do
        if not d.raid then T.ok(RG.ARCADE_THEMES[d[1]] and RG.ARCADE_THEMES[d[1]].about, d[1] .. " has a theme") end
      end
      -- the test name
      T.ok(U.byKey["Forlorn Ridge"] and not U.byKey["TESTAzshara"], "the card has its real name")
      local a = U.store()
      a.cards["Forlorn Ridge"] = { 1, 0, 0, 0 }; a.cards["TESTAzshara"] = { 2, 1, 0, 0 }
      a.decks = { { name = "x", cards = { "TESTAzshara", "Onyxia" } } }
      a = U.store()
      T.eq(a.cards["TESTAzshara"], nil, "the old name is gone")
      T.eq(a.cards["Forlorn Ridge"][1], 3, "its copies are together")
      T.eq(a.cards["Forlorn Ridge"][2], 1, "and its holos")
      T.eq(a.decks[1].cards[1], "Forlorn Ridge", "a deck holds it under its real name")
    end,
  },
}
