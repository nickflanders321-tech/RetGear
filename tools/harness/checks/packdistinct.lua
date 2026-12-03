-- A pack holds each card once while its pool has other cards to give (a small dungeon's lone rare, or a raider, came out
-- two and three times in one pack).
return {
  {
    name = "pack-cards-distinct",
    about = "no pack, Jumbo or Super Jumbo holds the same card twice; a dungeon's pack holds each of its cards once when it has as many cards as the pack has places",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 30,
    run = function(T)
      local RG = T.RG
      local a = RG.ArcadeUI.store()
      a.coins = 10000000
      local function dupes(kind, dn, n)
        local bad, packs = {}, 0
        for _ = 1, n do
          local got = RG.ArcadeOpenPack(kind, dn)
          if got then
            packs = packs + 1
            local seen = {}
            for _, g in ipairs(got) do
              local k = g.card.key or g.card.name
              if seen[k] then bad[#bad + 1] = k end
              seen[k] = true
            end
          end
        end
        return bad, packs
      end
      for _, kind in ipairs({ "normal", "jumbo", "super" }) do
        local bad, packs = dupes(kind, nil, 40)
        T.ok(packs == 40, kind .. ": " .. packs .. " packs opened")
        T.eq(table.concat(bad, ", "), "", kind .. " packs hold no card twice")
      end
      -- a dungeon with plenty of cards, and the two that are small
      for name, p in pairs(RG.ArcadeDunPools or {}) do
        a.dunClear = a.dunClear or {}; a.dunClear[name] = true
        if #p.list >= 8 and (name == "Blackfathom Deeps" or name == "Ragefire Chasm" or name == "The Barrow Deeps" or name == "The Deadmines") then
          local bad, packs = dupes("dungeon", name, 30)
          T.ok(packs == 30, name .. ": " .. packs .. " packs opened")
          T.eq(table.concat(bad, ", "), "", name .. "'s packs hold no card twice (" .. #p.list .. " cards in its pool)")
        end
      end
    end,
  },
}
