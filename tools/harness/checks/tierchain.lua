-- Gear > Tier Sets > Piece by Piece (TierPage.lua, RaidUI.lua's tiles, GearChain.lua's RG.T05ChainView). The user's
-- ask of 2026-12-05: the pieces get the tile shape of Where to go, and Tier 0.5's quest chain goes under them; "clicking
-- it should expand the whole quest line ... Have each quest line that matters show what it gives ... list out
-- requirements of each". Of the mockup on the Gear canvas ("Tier Sets: Piece by Piece") they picked A: a bar of the
-- chain's quests with each hand-in's pieces over the quest that gives them, the quest you're on with Guide me, and a
-- click opens every quest in four stages with what it needs (items, your Tier 0 pieces, gold) and what it gives.
local EARNEST, DEVICE, DISTILLER = 84157, 8923, 8921
local SORC_BINDINGS, MAG_GLOVES, MAG_BELT = 226929, 16684, 16685

local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function frame(T) return T.W.G.WaypathFrame end
local function page(T) return clean(table.concat(T.W.visibleTexts(frame(T)), "\n")) end
local function broke(T)
  local e = T.RG.db.errors and T.RG.db.errors[1]
  return page(T):find("This page hit an error", 1, true) and "page error" or (e and tostring(e.msg)) or nil
end
local function lines(T, key)
  local out = {}
  for _, f in ipairs(T.W.frames()) do
    local l = rawget(f, "line")
    if type(l) == "table" and f:IsVisible() and l.key == key then out[#out + 1] = f end
  end
  return out
end
local function line(T, key, title)
  for _, f in ipairs(lines(T, key)) do if f.line.title == title then return f end end
end
local function click(T, f, button) local fn = f and f:GetScript("OnClick"); if fn then fn(f, button or "LeftButton") end; T.step(0.5) end
local function quests(T)
  local by = {}
  for _, f in ipairs(lines(T, "tierquest")) do by[f.line.n] = f.line end
  return by
end
local function count(t) local n = 0; for _ in pairs(t) do n = n + 1 end return n end

-- The game's quest log lists what a quest has you bring (Objectives.lua's br) as objectives of their own, before the
-- rest, counted from your bags (checks/gearchain.lua has the same: the simulated world has only the rest)
local function realLog(T)
  local RG = T.RG
  local QL = T.W.apis.C_QuestLog
  local get, isComplete = QL.GetQuestObjectives, QL.IsComplete
  local function brought(id)
    local out, seen = {}, {}
    for _, b in ipairs((RG.QDATA[id] or {}).br or {}) do
      if not seen[b[1]] then
        seen[b[1]] = true
        local have = math.min(b[2], RG.ItemCount(b[1]))
        out[#out + 1] = { text = string.format("%s: %d/%d", RG.ItemInfo(b[1]) or ("item " .. b[1]), have, b[2]), type = "item",
          finished = have >= b[2], numFulfilled = have, numRequired = b[2] }
      end
    end
    return out
  end
  QL.GetQuestObjectives = function(id)
    local rest = get(id) or {}
    if not QL.IsOnQuest(id) then return rest end
    local out = brought(id)
    for _, o in ipairs(rest) do out[#out + 1] = o end
    return out
  end
  QL.IsComplete = function(id)
    if not isComplete(id) then return false end
    for _, o in ipairs(brought(id)) do if not o.finished then return false end end
    return true
  end
end
-- an Orc Mage two quests into the chain, as the user's: Sorcerer's Bindings worn, the Tier 0 gloves and belt in the
-- bags, The Ectoplasmic Distiller in the log
local function partWay(T)
  realLog(T)
  T.Wd.state.done[EARNEST], T.Wd.state.done[DEVICE] = true, true
  for _, id in ipairs({ SORC_BINDINGS, MAG_GLOVES, MAG_BELT }) do T.give(id) end
  T.equip(SORC_BINDINGS)
  T.accept(DISTILLER)
end
-- Tier Sets on Tier 0.5's Piece by Piece, the chain folded
local function open05(T)
  local RG = T.RG
  RG.ShowTab("tiers")
  for i, s in ipairs(RG.TierList()) do if s.chain then RG.UIState.tierSet = i end end
  RG.UIState.tierView, RG.UIState.tierOpen, RG.UIState.tierChainOpen = nil, nil, false
  RG.RefreshUINow(); T.step(0.5)
end

return {
  {
    name = "tier05-tiles",
    about = "Tier 0.5's pieces as tiles, in the character sheet's order: each says the quest of the chain that gives it and its number (Sorcerer's Crown: Saving the Best for Last, quest 29); the bindings you wear are tagged Equipped; a click shows a piece in the panel",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      partWay(T)
      open05(T)
      local tiles = lines(T, "tierpiece")
      T.eq(#tiles, 8, "a tile a piece")
      local c = tiles[1] and tiles[1]:GetParent()
      local order = {}
      for i = 1, 8 do local b = c and c.items[i]; order[i] = b and b.line and b.line.title or "?" end
      T.eq(table.concat(order, ", "), "Sorcerer's Crown, Sorcerer's Mantle, Sorcerer's Robes, Sorcerer's Bindings, Sorcerer's Gauntlets, Sorcerer's Belt, Sorcerer's Leggings, Sorcerer's Sandals",
        "head to toe, as the character sheet")
      local crown = line(T, "tierpiece", "Sorcerer's Crown")
      T.eq(crown and clean(crown.who[1]:GetText()), "Saving the Best for Last", "the crown's tile: the quest that gives it")
      T.eq(crown and clean(crown.pct[1]:GetText()), "Quest 29", "and its number in the chain")
      local wrists = line(T, "tierpiece", "Sorcerer's Bindings")
      T.ok(wrists and wrists.tag:IsShown() and clean(wrists.tag:GetText()) == "Equipped", "the bindings you wear: Equipped")
      T.ok(crown and not crown.tag:IsShown(), "a piece to get has no tag")
      click(T, line(T, "tierpiece", "Sorcerer's Gauntlets"))
      local p = page(T)
      T.ok(p:find("Just Compensation, quest 8 of 29", 1, true), "the panel: the quest that gives it")
      T.ok(p:find("Hand it in to Mokvar, Orgrimmar", 1, true), "who takes it in")
      T.ok(p:find("Magister's Gloves", 1, true) and p:find("you have it", 1, true), "and what it takes, the Tier 0 gloves in your bags")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "tier05-chain-folded",
    about = "under the tiles, Tier 0.5's quest chain: its heading (2 of 29 done, 200g+ left of 220g+ to pay, Show 27 quests left), a bar of its 29 quests with each hand-in's pieces over it, and the quest you're on: The Ectoplasmic Distiller with what it needs, what it gives and Guide me, which puts the arrow on the Auction House for the Delicate Arcanite Converter",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      partWay(T)
      open05(T)
      local head = lines(T, "tierchain")[1]
      T.eq(head and head.line.title, "Quest chain: 2 of 29 done", "the heading: how far along you are")
      T.eq(head and head.line.right, "200g+ left of 220g+",
        "the gold still to pay (The Ectoplasmic Distiller's 40g, the Fel Elemental Rod's 40g, the Hallowed Brazier's 120g) of the chain's (An Earnest Proposition's 20g too), and Auction House items with no price yet")
      local fold = lines(T, "tierchainfold")[1]
      T.eq(fold and fold.line.title, "Show 27 quests left", "Show: the quests left")
      T.eq(#lines(T, "tierseg"), 29, "the bar: a segment a quest")
      local q = quests(T)
      T.eq(count(q), 1, "folded: one quest, the one you're on")
      local d = q[3]
      T.eq(d and d.title, "The Ectoplasmic Distiller", "The Ectoplasmic Distiller")
      T.eq(d and d.state, "now", "the one you're on")
      T.eq(d and d.sub, "Mux Manascrambler, Tanaris", "Mux in Tanaris")
      T.ok(d and d.needs:find("Delicate Arcanite Converter 0/1", 1, true) and d.needs:find("Greater Eternal Essence 0/4", 1, true) and d.needs:find("40g", 1, true),
        "what it needs, with how far along you are, and its gold: " .. tostring(d and d.needs))
      T.eq(d and d.gives, "Mux's Quality Goods", "what it gives")
      local ah = RG.GearNearestAH()
      RG.ClearWaypoint()
      click(T, lines(T, "tierguide")[1])
      T.ok(ah and T.near(T.arrow(), ah), "Guide me: the arrow to the Auction House, for the Delicate Arcanite Converter")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "tier05-chain-open",
    about = "Show 27 quests left opens the quests left, with a button that shows the 2 done too; then the whole line is there in four stages, a hand-in each: every quest with who to see, the dungeons, what it needs (the Tier 0 pieces a hand-in takes, Magister's Mantle too, which the quest data leaves out; counts and gold from WoW Forever's quest pages; the Flask of Supreme Power and the Hallowed Brazier) and what it gives (the set's pieces; the Ghost Revealer); a click on the bar folds it again",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      partWay(T)
      open05(T)
      click(T, lines(T, "tierchainfold")[1])
      local q = quests(T)
      T.eq(count(q), 27, "opened: the 27 quests left")
      T.ok(q[3] and not q[2] and not q[1], "from the one you're on, the done ones folded")
      local past = lines(T, "tierchainpast")[1]
      T.eq(past and past.line.title, "Show the 2 done quests", "a button for the done ones")
      click(T, past)
      q = quests(T)
      T.eq(count(q), 29, "and with it every quest of the chain")
      T.eq(lines(T, "tierchainpast")[1] and lines(T, "tierchainpast")[1].line.title, "Hide the 2 done quests", "the button hides them again")
      local stages = {}
      for _, f in ipairs(lines(T, "tierstage")) do stages[#stages + 1] = f.line.title end
      T.eq(#stages, 4, "in four stages")
      T.ok(table.concat(stages, " | "):find("HANDS AND WAIST", 1, true), "named for what each gives: " .. table.concat(stages, " | "))
      local function has(n, field, words) return q[n] and tostring(q[n][field]):find(words, 1, true) ~= nil end
      T.eq(q[1] and q[1].state, "done", "An Earnest Proposition: done")
      T.ok(has(1, "needs", "Magister's Bindings") and has(1, "needs", "15 Silithus Venom Sample") and has(1, "needs", "20g"), "its needs: " .. tostring(q[1] and q[1].needs))
      T.eq(q[1] and q[1].gives, "Sorcerer's Bindings", "it gave the bindings")
      T.ok(has(4, "needs", "12 Scorched Ectoplasm"), "Hunting for Ectoplasm: 12 of each ectoplasm")
      T.ok(has(6, "needs", "Fel Elemental Rod") and has(6, "needs", "40g"), "A Shifty Merchant: the rod and its 40 gold")
      T.ok(has(7, "gives", "Extra-Dimensional Ghost Revealer"), "Return to Mokvar: the Ghost Revealer")
      T.ok(has(8, "needs", "Magister's Gloves") and has(8, "needs", "Magister's Belt"), "Just Compensation: the Tier 0 gloves and belt")
      T.ok(has(8, "gives", "Sorcerer's Gauntlets") and has(8, "gives", "Sorcerer's Belt"), "and what it gives")
      T.ok(has(10, "tags", "Stratholme"), "Dead Man's Plea: in Stratholme")
      T.eq(q[10] and q[10].sub, "to Ysida Harmon, Stratholme Undead", "handed in to Ysida, inside")
      T.ok(has(17, "needs", "Magister's Mantle") and has(17, "needs", "Magister's Leggings") and has(17, "needs", "Magister's Boots"),
        "Anthion's Parting Words: all three Tier 0 pieces: " .. tostring(q[17] and q[17].needs))
      T.ok(has(17, "gives", "Sorcerer's Mantle") and has(17, "gives", "Sorcerer's Sandals"), "and the three pieces it gives")
      T.ok(has(19, "needs", "Hallowed Brazier 120g"), "Three Kings of Flame: the Hallowed Brazier and its 120 gold: " .. tostring(q[19] and q[19].needs))
      T.eq(q[19] and q[19].cost, "120g", "its cost beside its name")
      T.eq(q[19] and q[19].sub, "Bodley, Blackrock Mountain", "Bodley at Blackrock Mountain, not the continent")
      T.ok(has(22, "needs", "20 Bloodkelp"), "20 Bloodkelp")
      T.ok(has(25, "needs", "40 Blackrock Bracer") and has(25, "needs", "Flask of Supreme Power"), "Final Preparations: 40 bracers and the flask")
      T.ok(has(29, "gives", "Sorcerer's Crown") and has(29, "gives", "Sorcerer's Robes"), "Saving the Best for Last: the crown and robes")
      T.eq(q[3] and q[3].state, "now", "the one you're on")
      T.eq(q[4] and q[4].state, "todo", "the rest to do")
      click(T, lines(T, "tierseg")[5])
      T.eq(count(quests(T)), 1, "a click on the bar folds it again")
      click(T, lines(T, "tierchainfold")[1])
      T.eq(count(quests(T)), 27, "and opened again, the done ones are folded away again")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "tier05-chain-prices",
    about = "the user's ask of 2026-12-06: every item of the chain you can buy on the Auction House shows its price (all the quest wants, whatever's in your bags), each quest its cost beside its name (its gold too), and the heading what's left to pay of the whole chain; opening the AH checks those items",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      partWay(T)
      -- (the price of one, in copper)
      local P = { [16006] = 50000, [16203] = 60000, [13423] = 5000, [11371] = 40000, [12810] = 3000, [14342] = 800000,
        [15407] = 15000, [14344] = 20000, [20520] = 30000, [13512] = 250000 }
      local scan = {}
      RG.T05BuyIDs(); T.step(1)   -- (an item's info arrives a moment after it's asked for, as in the game)
      for _, id in ipairs(RG.ScanIDs()) do scan[id] = true end
      for id in pairs(P) do T.ok(scan[id], "opening the Auction House checks item " .. id) end
      local now = T.W.G.time()
      for id, p in pairs(P) do RG.db.prices[id] = { price = p, t = now, seen = now } end
      T.give(14342)   -- (a Mooncloth in the bags: the quest still costs all three)
      open05(T)
      local head = lines(T, "tierchain")[1]
      T.eq(head and head.line.right, "~551g left of ~571g", "the heading: what's left to pay of the whole chain (gold and Auction House prices)")
      click(T, lines(T, "tierchainfold")[1])
      click(T, lines(T, "tierchainpast")[1])
      local q = quests(T)
      T.eq(q[1] and q[1].cost, "20g", "An Earnest Proposition: its 20 gold, nothing to buy")
      T.eq(q[3] and q[3].cost, "~74g", "The Ectoplasmic Distiller: the converter, 4 essences, 10 oils and its 40 gold")
      T.ok(q[3] and q[3].needs:find("Greater Eternal Essence 0/4 24g", 1, true), "an item's price on its chip: " .. tostring(q[3] and q[3].needs))
      T.eq(q[12] and q[12].cost, "~264g", "Anthion's Strange Request: 3 Mooncloth at 80g are most of it")
      T.ok(q[12] and q[12].needs:find("3 Mooncloth 240g", 1, true) and q[12].needs:find("20 Enchanted Leather 6g", 1, true),
        "Mooncloth, and the Enchanted Leather (an Auction House item: the Darkmoon Faire's Lhara isn't a vendor to send you to): " .. tostring(q[12] and q[12].needs))
      T.eq(q[4] and q[4].cost, nil, "Hunting for Ectoplasm: nothing to buy")
      T.eq(q[25] and q[25].cost, "~25g", "Final Preparations: the Flask of Supreme Power")
      RG.db.prices[14342] = nil
      RG.RefreshUINow(); T.step(0.5)
      q = quests(T)
      T.eq(q[12] and q[12].cost, "~24g+", "no price for the Mooncloth yet: the rest and a +")
      T.ok(q[12] and q[12].needs:find("3 Mooncloth AH", 1, true), "and AH on its chip: " .. tostring(q[12] and q[12].needs))
      head = lines(T, "tierchain")[1]
      T.eq(head and head.line.right, "~311g+ left of ~331g+", "the heading too")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "tier05-chain-alliance",
    about = "a Human Mage's chain is Deliana's: An Earnest Proposition wants 15 Winterspring Blood Samples and 20 gold, Return to Deliana gives the Ghost Revealer, and nothing is done yet",
    race = "Human", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      open05(T)
      local head = lines(T, "tierchain")[1]
      T.eq(head and head.line.title, "Quest chain: 0 of 29 done", "none done")
      click(T, lines(T, "tierchainfold")[1])
      local q = quests(T)
      T.eq(count(q), 29, "29 quests")
      T.ok(q[1] and q[1].needs:find("15 Winterspring Blood Sample", 1, true) and q[1].needs:find("20g", 1, true), "An Earnest Proposition: " .. tostring(q[1] and q[1].needs))
      T.eq(q[1] and q[1].sub, "Deliana, Ironforge", "from Deliana in Ironforge")
      T.eq(q[1] and q[1].state, "now", "the first to do")
      local ghost
      for _, d in pairs(q) do if d.title == "Return to Deliana" then ghost = d end end
      T.ok(ghost and ghost.gives:find("Extra-Dimensional Ghost Revealer", 1, true), "Return to Deliana: the Ghost Revealer")
      T.eq(broke(T), nil, "no error")
    end,
  },
}
