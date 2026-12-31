-- Where a card came from (the back of the big card) and the display shelf (ArcadeKeepsake.lua).
local function setup(T)
  local RG, G = T.RG, T.G
  return RG, G, RG.ArcadeUI, RG.ArcadeUI.store()
end
-- a save as it was before this version: the same things in a new table, without the new keys (as at a fresh login)
local function relog(T, a, old)
  local n = {}
  for k, v in pairs(a) do if not (old and (k == "from" or k == "shelf")) then n[k] = v end end
  T.G.WaypathDB.arcade = n
  return T.RG.ArcadeUI.store()
end
return {
  {
    name = "card-history",
    about = "the first copy of each print keeps who, when and where from; later copies, old cards and broken saves change nothing; the save stays small",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 30,
    run = function(T)
      local RG, G, U, a = setup(T)
      local me = G.UnitName("player")
      a.coins = 10000000; a.dunClear = { ["The Deadmines"] = true }
      -- an old save: cards, no history
      a.cards["Cookie"] = { [1] = 2 }; a.cards["Sneed"] = { [1] = 0 }   -- (Sneed was traded away long ago)
      a = relog(T, a, true)
      local got = RG.ArcadeOpenPack("dungeon", "The Deadmines")
      T.ok(type(got) == "table", "a pack opened on an old save")
      T.ok(RG.ArcadeCardFrom("Cookie", 1) == nil, "a card from before has no made-up history")
      T.ok(RG.ArcadeCardFrom("Sneed", 1) == nil, "nor one traded away before, pulled again")
      local n = 0
      for _, g in ipairs(got) do
        local k = g.card.key or g.card.name
        if g.new and k ~= "Sneed" then
          n = n + 1
          local h = RG.ArcadeCardFrom(k, g.finish)
          T.ok(h and h.who == me and h.src == "d" and h.arg == "The Deadmines" and h.day == G.date("%y%m%d"), k .. " remembers its pack")
        end
      end
      T.ok(n > 0, "new cards came (" .. n .. ")")
      -- another copy, by another character and pack, changes nothing
      local k = got[1].card.key or got[1].card.name
      local before = a.from.c[k]
      local name = G.UnitName
      G.UnitName = function(u) if u == "player" then return "Altman" end return name(u) end
      RG.ArcadeAddPull(got[1].card, got[1].finish)
      T.eq(a.from.c[k], before, "a second copy keeps the first line")
      G.UnitName = name
      -- a pack's own marks and the many-packs button
      a.free, a.tok = 3, { normal = 4, jumbo = 0, super = 0 }
      RG.ArcadeOpenMany()
      local bad = 0
      for key, slot in pairs(a.cards) do for f = 1, 5 do if (slot[f] or 0) > 0 and not RG.ArcadeCardFrom(key, f) and key ~= "Cookie" and key ~= "Sneed" then bad = bad + 1 end end end
      T.eq(bad, 0, "every new print of several packs at once has its line")
      for _, s in pairs(a.from.c) do if s:find(",a") then bad = bad + 1 end end
      T.eq(bad, 0 + (before:find(",a") and 1 or 0), "none of them 'some other way'")
      -- crafted, handed over, traded, a gift
      local function free(from) for _, c in ipairs(U.CARDS) do if c.tier <= 3 and c.kind <= 2 and not c.mythic and not c.field and not c.bound and not c.dun and not a.cards[c.name] and c.id > (from or 0) then return c end end end
      local c1 = free(); RG.ArcadeCraft(c1, 1)
      T.eq((RG.ArcadeCardFrom(c1.name, 1) or {}).src, "c", "crafted says so")
      local c2 = free(); T.ok(RG.ArcadeApplyTrade(c1.name, 1, c2.name, 1), "a trade goes through")
      T.eq((RG.ArcadeCardFrom(c2.name, 1) or {}).src, "t", "traded says so, with no name known")
      -- a party trade over the add-on channel: the sender is who it came from
      local c3 = free()
      RG.ArcadeTrade.out = { key = c2.name, finish = 1 }
      T.W.fire("CHAT_MSG_ADDON", "WPCARD", "A|" .. c2.name .. "|1|" .. c3.name .. "|1", "WHISPER", "Jaina-Theramore"); T.step(0.5)
      local h = RG.ArcadeCardFrom(c3.name, 1)
      T.ok(h and h.src == "t" and h.arg == "Jaina", "a party trade names who it came from (" .. tostring(h and h.arg) .. ")")
      local gift = "Kaymard Copperpinch"
      a.cards[gift] = nil
      T.W.fire("CHAT_MSG_ADDON", "WPCGIFT", "G|" .. gift .. "|2|2026", "WHISPER", "Thrall-Durotar"); T.step(0.5)
      h = RG.ArcadeCardFrom(gift, 2)
      T.ok(h and h.src == "g" and h.arg == "Thrall", "a holiday gift names who gave it (" .. tostring(h and h.src) .. ", " .. tostring(h and h.arg) .. ")")
      -- the Reserve, the level 60 gift
      local ok, rec = RG.ArcadeReserveBuy(RG.ARCADE_RESERVE.TIERS[1].key)
      if ok then local r = RG.ArcadeCardFrom(rec.key, rec.f); T.ok(r and (r.src == "r" or r.src ~= "a"), "a Reserve card says so (" .. tostring(r and r.src) .. ")") end
      for _, g in ipairs(RG.ArcadeGiftCards() or {}) do if g.new then T.eq((RG.ArcadeCardFrom(g.card.key or g.card.name, g.finish) or {}).src, "l", "the level 60 gift says so") end end
      -- every source has its words
      for src, w in pairs(RG.ARCADE_FROM_SAY) do
        T.ok(type(w[1]) == "string" and (type(w[2]) == "string" or (type(w[2]()) == "string" and type(w[2]("The Deadmines")) == "string")), "words for source " .. src)
      end
      -- broken saves
      a.from.c["Cookie"] = "nonsense;1,,;;9,1"; T.ok(RG.ArcadeCardFrom("Cookie", 1) == nil, "a broken line is no history")
      a.from = 7; T.ok(RG.ArcadeCardFrom("Cookie", 1) == nil, "a broken save is no history")
      T.ok(pcall(RG.ArcadeOpenPack, "dungeon", "The Deadmines"), "and a pack still opens")
      -- the back itself, for every kind of card
      T.slash("/wp arcade"); local E = G.WaypathDB.errors; local e0 = E and #E or 0
      for _, x in ipairs({ { "Cookie", 1 }, { c3.name, 1 }, { "Edwin VanCleef", 5 }, { "The Deadmines", 3 } }) do
        RG.ArcadeOpenDetail(U.byKey[x[1]]); T.step(0.2)
        local d = G.WaypathArcadeCard
        d.finish = x[2]
        T.W.runScript(d.turnBtn, "OnClick", "LeftButton"); T.step(1)
        T.ok(d.turned and not d.card:IsShown(), x[1] .. ": turned, its front (and its 3D model) hidden")
        T.W.runScript(d.turnBtn, "OnClick", "LeftButton"); T.step(1)
        T.ok(not d.turned and d.card:IsShown(), x[1] .. ": and back again")
        a.calm = not a.calm
        RG.ArcadeTurnCard(true); T.ok(d.turned, "turns at once when calm, or starts to"); T.step(1)
        d:Hide(); T.ok(not d.turned, "a closed card starts face up next time")
      end
      T.eq(E and #E or 0, e0, "no errors were caught")
      -- how big it gets: every card there is, in three prints
      a.from = nil; a.cards = {}; a = relog(T, a, true)
      local ds = { "The Deadmines", "Gnomeregan", "Stratholme", "Uldaman" }
      RG.ArcadeOpenPack("nothing")
      for i, c in ipairs(U.CARDS) do
        local got2 = {}
        for f = 1, 3 do local s = a.cards[c.key or c.name] or {}; a.cards[c.key or c.name] = s; s[f] = 1; got2[f] = { card = c, finish = f } end
        RG.ArcadeCollectorPack(got2, { kind = "dungeon", dungeon = ds[i % 4 + 1] })
      end
      local size, cards = 0, 0
      for key, s in pairs(a.from.c) do size = size + #key + #s + 10; cards = cards + 1 end
      T.ok(cards == #U.CARDS and size / (cards * 3) < 30, cards .. " cards x 3 prints: " .. math.floor(size / 1024) .. " KB, " .. math.floor(size / (cards * 3)) .. " bytes a print")
      T.ok(#a.from.n < 10, "names are saved once (" .. #a.from.n .. ")")
    end,
  },
  {
    name = "display-shelf",
    about = "a whole set in Gilded earns its place's display piece once, for good; sets finished before count quietly at login; a holiday without Gilded prints counts Holo or better",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG, G, U, a = setup(T)
      local DM = "The Deadmines"
      local function setOf(n) for _, s in ipairs(U.getSets()) do if s.name == n then return s end end end
      local function fill(n, f, skip) for i, c in ipairs(setOf(n).cards) do if i ~= skip then a.cards[c.key or c.name] = { [f] = 1 } end end end
      T.eq(RG.ArcadePiece(DM), nil, "no piece yet")
      -- an old save with a finished set and one a card short
      fill(DM, 5); fill("Gnomeregan", 5, 2)
      a = relog(T, a, true)
      local said, print0 = {}, RG.Print
      RG.Print = function(t, ...) said[#said + 1] = tostring(t) end
      local new = RG.ArcadeShelfLook()
      RG.Print = print0
      T.ok(#new == 1 and #said == 1 and said[1]:find("Deadmines", 1, true), "found at login, in one line: " .. tostring(said[1]))
      T.ok(RG.ArcadePiece(DM) and not RG.ArcadePiece(DM).who, "it doesn't claim to know who finished it")
      T.eq(RG.ArcadePiece("Gnomeregan"), nil, "a set one card short is not finished")
      local have, total = RG.ArcadePieceProgress("Gnomeregan"); T.eq(have, total - 1, "and says how many")
      -- the last card
      local shout, ann = 0, RG.ArcadeAnnounce
      RG.ArcadeAnnounce = function(kind) if kind == "Display piece" then shout = shout + 1 end end
      local last = setOf("Gnomeregan").cards[2]
      RG.ArcadeAddPull(last, 4); T.step(1); T.eq(RG.ArcadePiece("Gnomeregan"), nil, "a Full art print isn't Gilded")
      RG.ArcadeAddPull(last, 5); T.step(1)
      local p = RG.ArcadePiece("Gnomeregan")
      T.ok(p and p.who == G.UnitName("player") and p.day == G.date("%y%m%d"), "the last Gilded card earns it, with who and when")
      RG.ArcadeAddPull(last, 5); T.step(1)
      T.eq(shout, 1, "celebrated once"); RG.ArcadeAnnounce = ann
      -- kept when the cards go, and when the set grows
      a.cards[last.key or last.name] = nil; RG.ArcadeShelfLook()
      T.ok(RG.ArcadePiece("Gnomeregan") and RG.ArcadePiece("Gnomeregan").who == p.who, "kept without its cards")
      -- every place can be finished
      for _, s in ipairs(U.getSets()) do
        if s.dungeon and not s.soon then
          local _, n, print = RG.ArcadePieceProgress(s.name)
          T.ok(n > 0, s.name .. ": " .. n .. " " .. print .. " cards to own")
          for _, c in ipairs(s.cards) do a.cards[c.key or c.name] = { [RG.ArcadeCanGild(c) and 5 or (c.field and 1 or 3)] = 1 } end
        end
      end
      RG.ArcadeShelfLook()
      local miss = {}
      for _, s in ipairs(U.getSets()) do if s.dungeon and not s.soon and not RG.ArcadePiece(s.name) then miss[#miss + 1] = s.name end end
      T.eq(table.concat(miss, ", "), "", "with the best print each card can have, every place is earned")
      -- the page draws, with a broken save too
      local E = G.WaypathDB.errors; local e0 = E and #E or 0
      T.slash("/wp shelf"); T.step(0.5); T.eq(RG.ArcadeView.mode, "shelf", "/wp shelf opens it")
      for i = 1, 6 do RG.ArcadeView.shelfPage = i; RG.ArcadeRefresh(true); T.step(0.2) end
      a.shelf = "x"; RG.ArcadeRefresh(true); a.shelf = nil; RG.ArcadeRefresh(true)
      RG.ArcadeView.mode = "cards"; RG.ArcadeRefresh(true)
      T.eq(E and #E or 0, e0, "no errors were caught")
    end,
  },
}
