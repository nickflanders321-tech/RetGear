-- The back of the big card (where a card came from) and the display shelf (one piece for each finished Gilded set).
--   lua5.1 tools/harness/run.lua --shoot tools/render/scenes/keepsake.lua --out DIR [--only back,shelf]
-- then python3 tools/render/render.py DIR
return function(T, opts)
  local RG, G = T.RG, T.G
  local u = RG.ArcadeUI
  T.slash("/wp arcade"); T.step(1)
  if G.WaypathSetup then G.WaypathSetup:Hide() end
  local a = u.store(); a.coins = 9000
  local want = {}
  for w in tostring(opts.only or ""):gmatch("[^,]+") do want[w] = true end
  local function on(k) return not next(want) or want[k] end
  local function clean() for _, f in ipairs(T.windows()) do if f ~= G.WaypathArcade then f:Hide() end end end
  local function pull(name, f, meta, more)
    local c = u.byKey[name]; if not c then print("no card " .. name) return end
    local slot = a.cards[name] or {}; a.cards[name] = slot; slot[f] = (slot[f] or 0) + 1
    local g = { card = c, finish = f, new = true }
    for k, v in pairs(more or {}) do g[k] = v end
    RG.ArcadeCollectorPack({ g }, meta)
    return c
  end
  local function back(tag, c, f)
    clean()
    RG.ArcadeOpenDetail(c); local d = G.WaypathArcadeCard
    d.finish = f; T.click(d.prints[f]); T.step(0.1)
    T.click(d.turnBtn); T.step(1)
    T.shoot("back-" .. tag)
    d:Hide()
  end
  RG.ArcadeRefresh(true)
  if on("back") then
    -- cards from before the history: put in the save, then "logged in" again
    a.cards["Cookie"] = { [2] = 3 }; a.cards["Mr. Smite"] = { [1] = 2 }
    local real = G.WaypathDB.arcade
    local copy = {}; for k, v in pairs(real) do copy[k] = v end
    G.WaypathDB.arcade = copy; a = u.store(); RG.ArcadeOpenPack("nothing")
    local van = pull("Edwin VanCleef", 1, { kind = "dungeon", dungeon = "The Deadmines" })
    a.cards["Edwin VanCleef"][1] = 3
    back("common", van, 1)
    pull("Edwin VanCleef", 5, { kind = "dungeon", dungeon = "The Deadmines" }); a.first = a.first or {}; a.first["Edwin VanCleef"] = 1
    back("gilded", van, 5)
    pull("Edwin VanCleef", 3, { kind = "jumbo" }, { upgraded = 2 }); a.misprint = a.misprint or {}; a.misprint["Edwin VanCleef:3"] = 1
    local rec = RG.ArcadeGradeIssue("Edwin VanCleef", 3, RG.ArcadeGradeRollFor(10), "standard")
    back("graded", van, 3)
    back("missing", van, 2)
    back("old", u.byKey["Cookie"], 2)
    RG.ArcadeGradeIssue("Mr. Smite", 1, RG.ArcadeGradeRollFor(8), "standard")
    back("old-graded", u.byKey["Mr. Smite"], 1)
    a.coins = 99999
    local c = u.byKey["Gilnid"]; if c then RG.ArcadeCraft(c, 2); back("crafted", c, 2) end
    a.cardBack = 3
    local t = u.byKey["Sneed"]
    if t then RG.ArcadeApplyTrade("Mr. Smite", 1, "Sneed", 1); back("traded", t, 1) end
    a.cardBack = 1
    -- the turn itself
    clean(); RG.ArcadeOpenDetail(van); T.step(0.6)
    T.click(G.WaypathArcadeCard.turnBtn)
    for i = 1, 6 do T.step(0.05, 40); T.shoot("turn-" .. i) end
    T.step(1); T.click(G.WaypathArcadeCard.turnBtn); T.step(0.8); T.shoot("turn-front")
    G.WaypathArcadeCard:Hide()
  end
  if on("shelf") then
    clean(); a.shelf = nil; a.shelf = { p = {} }
    RG.ArcadeRefresh(true); RG.ArcadeView.mode = "sets"; RG.ArcadeRefresh(true); T.step(0.6); T.shoot("sets")
    local v = RG.ArcadeView
    local function page(tag, n) v.mode = "shelf"; v.shelfPage = n; RG.ArcadeRefresh(true); T.step(0.4); T.shoot("shelf-" .. tag) end
    for i, name in ipairs({ "Edwin VanCleef", "Mr. Smite", "Sneed" }) do local c = u.byKey[name]; a.cards[name] = a.cards[name] or {}; a.cards[name][5] = 1 end
    page("none", 1)
    a.shelf.p["The Deadmines"] = "261229|Tester"; a.shelf.p["Shadowfang Keep"] = "261229|Tester"; a.shelf.p["Gnomeregan"] = "261229"; a.shelf.p["Scarlet Monastery"] = "261224|Tester"
    page("some", 1)
    -- pointing at one
    local d
    for _, f in ipairs(T.W.allFrames) do if rawget(f, "place") == "The Deadmines" and rawget(f, "plinth") then d = f end end
    if d then T.run(d, "OnEnter"); T.step(0.8); T.shoot("shelf-hover"); T.run(d, "OnLeave"); T.step(0.6) end
    for _, s in ipairs(u.getSets()) do if s.dungeon and not s.soon then a.shelf.p[s.name] = a.shelf.p[s.name] or "261229|Tester" end end
    for n = 1, 4 do page("all-" .. n, n) end
  end
end
