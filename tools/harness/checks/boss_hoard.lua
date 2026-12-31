-- v1.111.0: a boss hoard: now and then a place's own pack holds only Holo cards or better, and its front cracks with light as it is torn.
local function run(f, script) local fn = f:GetScript(script); if fn then fn(f, "LeftButton") end end
return {
  {
    name = "boss-hoard",
    about = "every card a Holo or better, only in a place's own pack, at the rate the shop shows; the cracks, the name, the calm setting; the next pack is an ordinary one again",
    race = "Orc", class = "WARRIOR", level = 45,
    run = function(T)
      local RG, G = T.RG, T.G
      local U = RG.ArcadeUI
      local place, rate = "The Deadmines", RG.ARCADE_HOARD_RATE
      T.slash("/wp arcade"); T.step(1)
      if G.WaypathSetup then G.WaypathSetup:Hide() end
      local a = U.store(); a.coins = 1e7; a.dunClear = { [place] = true, ["Onyxia's Lair"] = true }
      T.eq(RG.ArcadePackOdds("dungeon", place).hoard, 300, "the odds say 1 in 300")
      T.eq(RG.ArcadePackOdds("normal").hoard, nil, "and nothing for a regular pack")
      -- what it holds
      RG.ARCADE_HOARD_RATE = 1
      for i = 1, 60 do
        local got, _, notes, meta = RG.ArcadeOpenPack("dungeon", place)
        T.ok(got and meta.hoard and #got >= 5, "pack " .. i .. " is a hoard")
        local low = 9; for _, g in ipairs(got) do low = math.min(low, g.finish) end
        T.ok(low >= 3, "its worst card is a Holo or better (" .. low .. ")")
        T.ok(notes[1] and notes[1]:find("Boss hoard"), "and it says so")
      end
      T.eq(a.hoards, 60, "they are counted")
      for _ = 1, 20 do local _, _, _, meta = RG.ArcadeOpenPack("normal"); T.ok(not meta.hoard, "a regular pack is never one") end
      -- how it looks
      local real, hoard = RG.ArcadeOpenPack, true
      local r
      local function open(dn)
        RG.ARCADE_HOARD_RATE = hoard and 1 or 0
        RG.ArcadeOpenPack = function() return real("dungeon", dn) end
        G.WaypathArcade.buyNow("normal"); RG.ArcadeOpenPack = real
        r = G.WaypathArcadePack; return r
      end
      open(place); T.step(0.2)
      local f = r.packfx
      T.ok(f.cracks[1]:IsShown() and f.cracks[1]:GetAlpha() == 0, "nothing gives it away before it is touched")
      T.ok(not (r.title:GetText() or ""):find("hoard"), "not even its title")
      run(r.seal, "OnMouseDown"); T.step(0.05); run(r.seal, "OnMouseUp"); T.step(0.1)
      T.ok(f.cracks[1]:GetAlpha() > 0.4, "the first click cracks it")
      run(r.seal, "OnMouseDown"); T.step(0.05); run(r.seal, "OnMouseUp"); T.step(0.1)
      T.ok(f.cracks[2]:GetAlpha() > 0.4, "the second goes further")
      run(r.seal, "OnMouseDown"); T.step(0.05); run(r.seal, "OnMouseUp"); T.step(0.1)
      T.eq(r.title:GetText(), "Boss hoard!", "open: its name"); T.ok(f.boom.word:IsShown() and f.boom.big, "in the light, with its boss")
      for _ = 1, 40 do T.step(0.1) end
      T.ok(not f.boom:IsShown() and r.cards[5]:IsShown(), "then the cards"); r:Hide()
      -- the next one is ordinary
      hoard = false; open(place); T.step(0.2)
      T.ok(not f.cracks[1]:IsShown() and not f.inner:IsShown(), "an ordinary pack after it has no cracks")
      for _ = 1, 3 do run(r.seal, "OnMouseDown"); T.step(0.05); run(r.seal, "OnMouseUp") end
      T.ok(not f.boom.word:IsShown() and not (r.title:GetText() or ""):find("hoard"), "and no name"); for _ = 1, 30 do T.step(0.1) end; r:Hide()
      -- a raid's, chained; and calm
      hoard = true; a.calm = true; open("Onyxia's Lair"); T.step(0.2)
      for _ = 1, 3 do run(r.seal, "OnMouseDown"); T.step(0.05); run(r.seal, "OnMouseUp") end
      T.ok(not f.boom.big and not f.boom.word:IsShown(), "calm: no burst"); T.eq(r.title:GetText(), "Boss hoard!", "its name in the title")
      r:Hide(); a.calm = nil; RG.ARCADE_HOARD_RATE = rate
    end,
  },
}
