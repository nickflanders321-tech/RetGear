-- Opening packs (1.109): every pack wears its own front, a dungeon's boss stands in the light before the cards are dealt, each back shows its gems, a Mythic starts as a dark shape; the calm setting takes the waiting out; the level 60 gift keeps the plain foil.
local function run(f, script) local fn = f:GetScript(script); if fn then fn(f, "LeftButton") end end
return {
  {
    name = "card-opening",
    about = "pack fronts, the burst, the gems on the backs, the Mythic's dark shape, the calm setting",
    race = "Orc", class = "WARRIOR", level = 45,   -- (at 60 the gift would open over it)
    run = function(T)
      local RG, G = T.RG, T.G
      local U = RG.ArcadeUI
      -- (the reveal's animations run on its own OnUpdate, so small steps)
      local function go(s) for _ = 1, math.floor(s / 0.1 + 0.5) do T.step(0.1) end end
      -- every pack the Shop sells has a front and a kit
      local miss = {}
      for _, d in ipairs(RG.ARCADE_DUNGEONS) do if not (RG.PackCell(d[1]) and RG.PACK_KIT[d[1]]) then miss[#miss + 1] = d[1] end end
      for _, n in ipairs({ "PACK", "JUMBO", "SUPER JUMBO" }) do if not RG.PackCell(n) then miss[#miss + 1] = n end end
      T.eq(table.concat(miss, ", "), "", "every pack has its own front")
      T.eq(RG.PackFrontOf({ gift = true }, "super"), nil, "the level 60 gift keeps the plain foil")
      T.slash("/wp arcade"); go(1)
      if G.WaypathSetup then G.WaypathSetup:Hide() end
      local a = U.store()
      local real = RG.ArcadeOpenPack
      local place, mythic = "The Deadmines", nil
      local cards = {}
      for _, c in ipairs(U.CARDS) do
        if RG.ARCADE_DUNGEON_OF[c.name] == place and c.tier < 6 and #cards < 4 then cards[#cards + 1] = c end
        if RG.ARCADE_SET_MYTHIC_OF and RG.ARCADE_SET_MYTHIC_OF[c.key or ""] == place then mythic = c end
      end
      T.ok(mythic, "the Deadmines has a Mythic")
      local function open(meta)
        RG.ArcadeOpenPack = function()
          local got = {}
          for _, c in ipairs(cards) do got[#got + 1] = RG.ArcadeAddPull(c, 1) end
          got[#got + 1] = RG.ArcadeAddPull(mythic, 1)
          return got, true, {}, meta
        end
        G.WaypathArcade.buyNow("normal")
        RG.ArcadeOpenPack = real
        return G.WaypathArcadePack
      end
      local function meta() return { kind = "dungeon", dungeon = place, free = true, pityBefore = 0, sets = {}, streak = 0 } end
      local r = open(meta())
      T.ok(r and r:IsShown(), "the opening screen is up")
      if not r then return end
      go(0.3)
      T.eq(r.artPack, place, "the Deadmines pack wears the Deadmines front")
      T.ok(not r.trim:IsShown() and not r.packName:IsShown(), "nothing of the plain wrapper is over it")
      for _ = 1, 3 do run(r.seal, "OnMouseDown"); T.step(0.05); run(r.seal, "OnMouseUp") end
      T.eq(r.phase, "deal", "three clicks open it")
      T.ok(r.packfx.boom:IsShown() and r.dealT < 0, "its frame bursts, the cards wait for it")
      go(3)
      T.ok(not r.packfx.boom:IsShown(), "the burst is over")
      local n = 0
      for _, g in ipairs(r.cards[1].cover.gems or {}) do if g:IsShown() then n = n + 1 end end
      T.eq(n, cards[1].tier < 6 and math.max(1, n) or n, "the first back has gems"); T.ok(n >= 1 and n <= 5, "between one and five: " .. n)
      local five, at = 0, nil
      for i, g in ipairs(r.got) do if g.card.tier == 7 then at = i end end
      for _, g in ipairs(at and r.cards[at].cover.gems or {}) do if g:IsShown() then five = five + 1 end end
      T.eq(five, 6, "the Mythic's back has six")
      -- the dark shape
      run(r.cards[at].cover, "OnClick"); go(1.4)
      local m = r.myth
      for i = 1, 30 do if m then break end; go(0.1); m = r.myth end
      T.ok(m and m.prelude and m.prelude:IsShown(), "a Mythic starts as a dark shape")
      go(6)
      T.ok(m and not m.prelude:IsShown(), "and then it is the card")
      T.eq(U.store().mythSeen, 1, "the long version is for the first one")
      r:Hide()
      -- calm: no burst, no wait
      a.calm = true
      r = open(meta()); go(0.3)
      for _ = 1, 3 do run(r.seal, "OnMouseDown"); T.step(0.05); run(r.seal, "OnMouseUp") end
      T.ok(r.dealT >= 0, "calm reveals: the cards don't wait")
      r:Hide(); a.calm = nil
    end,
  },
}
