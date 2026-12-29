-- A Mythic's moment: the card springs up, and its creature appears once the card has landed, with its camera set for the
-- size it landed at (a model's camera is fixed at the frame size it had when last set: a boss was seen half-zoomed).
return {
  {
    name = "mythic-moment-model",
    about = "in a dungeon Mythic's moment the creature stays hidden while the card springs up, then shows, its camera set again at the landing size",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 30,
    run = function(T)
      local RG, G, W = T.RG, T.G, T.W
      local U = RG.ArcadeUI
      local card
      for _, c in ipairs(U.CARDS) do if c.tier == 7 and c.kind == 2 and not c.mythic and c.name == "Plunder" then card = c end end
      T.ok(card, "a dungeon Mythic card to pull (Plunder)")
      if not card then return end
      RG.ARCADE_NPC = RG.ARCADE_NPC or {}
      RG.ARCADE_NPC[card.name] = RG.ARCADE_NPC[card.name] or 31337
      T.slash("/wp arcade"); T.step(1)
      if G.WaypathSetup then G.WaypathSetup:Hide() end
      local frame = G.WaypathArcade
      local real = RG.ArcadeOpenPack
      RG.ArcadeOpenPack = function()
        local g = RG.ArcadeAddPull(card, 1)
        return { g }, true, {}, { kind = "normal", free = true, pityBefore = 0, sets = {}, streak = 0 }
      end
      frame.buyNow("normal")
      RG.ArcadeOpenPack = real
      local reveal = G.WaypathArcadePack
      T.ok(reveal and reveal:IsShown(), "the pack screen opened")
      if not (reveal and reveal:IsShown()) then return end
      T.step(0.5)
      for _ = 1, 3 do
        if reveal.phase ~= "seal" then break end
        local down, up = reveal.seal:GetScript("OnMouseDown"), reveal.seal:GetScript("OnMouseUp")
        if down then down(reveal.seal, "LeftButton") end; T.step(0.05)
        if up then up(reveal.seal, "LeftButton") end; T.step(0.15)
      end
      local t = 0
      while reveal.phase and t < 8 do T.step(0.1); t = t + 0.1 end
      do local fn = reveal.all:GetScript("OnClick"); if fn then fn(reveal.all, "LeftButton") end end
      -- the moment starts as the card turns: watch its model
      local model, seen = nil, {}
      for _ = 1, 90 do
        T.step(0.1)
        local m = rawget(reveal, "myth")
        local c = m and rawget(m, "card")
        model = c and rawget(c, "model")
        if m and m:IsShown() and model and model.creature then
          seen[#seen + 1] = { t = #seen * 0.1, shown = model:IsShown() }
          if #seen >= 45 then break end   -- (2.4 s of the dark shape, then the card springs up)
        end
      end
      T.ok(model and model.creature, "the moment's card shows the boss's model")
      T.ok(#seen >= 10, "the moment ran (" .. #seen .. " frames watched)")
      if #seen >= 10 then
        T.ok(not seen[1].shown, "the creature is hidden as the card springs up")
        T.ok(seen[#seen].shown, "and shown once it has landed")
      end
      T.eq(#(W.errors or {}), 0, "no error")
    end,
  },
}
