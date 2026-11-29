-- The Prismatic finish (ArcadePrismatic.lua): slot 5 on a Mythic, named, valued, and rolled by the Reserve.
return {
  {
    name = "prismatic",
    about = "a Mythic's fifth print is a Prismatic (named, worth 50, never on other cards); Summit and Pinnacle can roll one",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      local U = RG.ArcadeUI
      local myth, plain
      for _, c in pairs(U.byKey) do
        if c.mythic and not c.mythic.camp and not myth then myth = c end
        if not c.mythic and not plain then plain = c end
      end
      T.ok(myth and plain, "a Mythic and a plain card exist")
      T.ok(RG.ArcadeIsPrismatic(myth, 5), "a Mythic's slot 5 is Prismatic")
      T.ok(not RG.ArcadeIsPrismatic(myth, 4), "its Full art is not")
      T.ok(not RG.ArcadeIsPrismatic(plain, 5), "a plain card's slot 5 is Gilded")
      T.eq(RG.ArcadeFinishName(myth, 5, "Gilded"), "Prismatic", "named Prismatic")
      T.eq(RG.ArcadeFinishName(plain, 5, "Gilded"), "Gilded", "plain stays Gilded")
      T.eq(RG.ArcadeFinishValue(myth, 5, 40), 50, "worth 50")
      T.eq(RG.ArcadeFinishValue(plain, 5, 40), 40, "Gilded still 40")
      -- Reserve odds: with the chance forced to 1 a Mythic is a Prismatic
      local got5, got4 = 0, 0
      for _, t in ipairs((RG.ARCADE_RESERVE and RG.ARCADE_RESERVE.TIERS) or {}) do
        if t.prismatic then
          local keep, km = t.prismatic, t.mythic
          t.prismatic, t.mythic = 1, 1
          for _ = 1, 40 do
            local c, f, _, m = RG.ArcadeReserveRoll(t)
            if m then if f == 5 then got5 = got5 + 1 else got4 = got4 + 1 end end
          end
          t.prismatic, t.mythic = keep, km
        end
      end
      T.ok(got5 > 0 and got4 == 0, "a forced Mythic roll is a Prismatic")
      -- a Prismatic is only ever a Mythic that has its own painted card (never a dungeon's heart or The 1 Ring)
      for _, c in ipairs(RG.ArcadePrismaticPool()) do
        T.ok(c.mythic and not c.mythic.one and not c.mythic.camp, c.name .. " can be a Prismatic")
      end
      T.ok(#RG.ArcadePrismaticPool() >= 20, "the pool is the six Mythics and the mounts")
      -- the chase meter
      local a = U.store()
      a.chase = 0
      local none = {}
      RG.ArcadeChaseHook(a, 2, none)
      T.eq(a.chase, 2, "a jumbo pack adds 2 to the meter")
      a.chase = RG.ARCADE_CHASE_CAP
      local pack = {}
      local fired = RG.ArcadeChaseHook(a, 1, pack)
      T.ok(fired and #pack == 1 and pack[1].finish == 5 and pack[1].card.tier == 7, "a full meter adds a Prismatic Mythic to the pack")
      T.eq(a.chase, 0, "and empties the meter")
      a.chase = 100
      RG.ArcadeChaseHook(a, 1, { { finish = 5, card = myth } })
      T.eq(a.chase, 0, "a Prismatic that comes on its own empties it")
      T.ok(RG.ARCADE_RESERVE.byKey.vault and RG.ARCADE_RESERVE.byKey.vault.price == 400, "the Vault pack exists")
      a.coins = 1000; a.chase = 0
      local ok, rec = RG.ArcadeReserveBuy("vault")
      T.ok(ok and rec and rec.grade == nil or ok, "a Vault pack can be bought")
      T.eq(a.reserve and a.reserve.spent, 400, "it cost 400 (a pull can pay a goal reward back, so the spend is checked)")
      T.ok((a.chase or 0) == 24 or (a.chase or 0) == 0, "it adds 24 to the meter (or empties it on a Prismatic)")
    end,
  },
}
