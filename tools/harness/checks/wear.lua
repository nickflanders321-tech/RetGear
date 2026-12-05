-- Gear > What I Wear (WearPage.lua): what you wear as the character sheet, every slot named and saying where it
-- stands (an upgrade now, an upgrade later at a level or a profession skill, at its best), the gear score in the
-- middle, and the slot picked in the panel with its next upgrade, the best from each source and its buttons (Equip now
-- for a piece in your bags). The 2nd spec's set on the same sheet says it the same way.
-- Which piece is best for a slot is RG.GearStatus's job (the 2nd spec's: RG.SpecSet and RG.SpecGuide): these checks
-- give it a known answer.
local BRUTE_HAMMER = 15464   -- a two-hander in your bags: the main hand's upgrade now
local IRON_HELM = 7915       -- a helm for later: the head's upgrade at level 35
local CHAIN_SHIRT = 250518   -- Veteran's Silvered Chain Shirt: a Bind on Pickup Blacksmithing craft (skill 110), level 22
local FOREMAN_HELM = 284400  -- Foreman's Helm, level 21: the 2nd spec's better helm
local QUILLWARD = 10583      -- Quillward Harness, level 34: the 2nd spec's chest for later

local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function page(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), "\n")) end
local function broke(T)
  local e = T.RG.db.errors and T.RG.db.errors[1]
  return page(T):find("This page hit an error", 1, true) and "page error" or (e and tostring(e.msg)) or nil
end
local function button(T, text)
  for _, c in ipairs(T.W.frames()) do
    local t = rawget(c, "t")
    if c:IsVisible() and type(t) == "table" and t.GetText and clean(t:GetText()):upper() == text:upper() and c:GetScript("OnClick") then return c end
  end
end
local function click(T, f, btn) local fn = f and f:GetScript("OnClick"); if fn then fn(f, btn or "LeftButton") end; T.step(0.5) end
local function panel(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame.show), "\n")) end
local function slotCards(T, key)
  local out = {}
  for _, f in ipairs(T.W.frames()) do
    local l = rawget(f, "line")
    if type(l) == "table" and l.key == (key or "wearslot") and f:IsVisible() then out[l.slot] = f end
  end
  return out
end
-- RG.GearStatus with four slots: the main hand (the hammer in your bags until you wear it), the head (a helm at 35),
-- the chest (a craft that waits for Blacksmithing 110, its level reached) and the neck (at its best)
local function known(T)
  T.RG.GearStatus = function()
    local hand = { slot = 16, link = T.Inv.equip[16] and T.link(T.Inv.equip[16]) or nil, score = 0 }
    if T.Inv.equip[16] ~= BRUTE_HAMMER then
      hand.next = { g = { id = BRUTE_HAMMER, link = T.link(BRUTE_HAMMER), slot = "2H", lvl = 30, how = "Bags", src = "In your bags", zone = "", live = "bags" }, d = 120, soon = true }
    else hand.best = true end
    local head = { slot = 1, score = 0, next = { g = { id = IRON_HELM, slot = "Head", lvl = 35, how = "Quest", src = "A quest", zone = "" }, d = 25, soon = false } }
    local chest = { slot = 5, score = 0, next = { g = { id = CHAIN_SHIRT, slot = "Chest", lvl = 22, how = "Crafted", src = "Blacksmithing", zone = "",
      prof = "Blacksmithing", sk = 110 }, d = 30, soon = false } }
    local neck = { slot = 2, score = 0, best = true }
    return { slots = { hand, head, chest, neck }, atBest = 1, total = 4 }
  end
end

return {
  {
    name = "wear-page",
    about = "Gear > What I Wear: the character sheet with every slot, each saying where it stands; the panel opens on the first upgrade you can get now, Equip now puts on a piece from your bags; a click on another slot shows its upgrade for later, at a level or, for a craft whose level you have, the skill it waits for; Upgrade later in the middle only while there's one (it said Better soon  0 at 60)",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      local RG = T.RG
      T.give(BRUTE_HAMMER); T.step(1)
      known(T)
      RG.UIState.wearSel = nil
      RG.ShowTab("gear"); RG.RefreshUINow(); T.step(0.5)
      local p = page(T)
      for _, want in ipairs({ "HEAD", "NECK", "TRINKET 2", "gear score", "Upgrade now", "At their best" }) do
        T.ok(p:find(want, 1, true), "the page shows " .. want)
      end
      -- (the user's calls of 2026-12-04: no line over the sheet, the stat weights in Settings)
      T.ok(not p:find("What you wear", 1, true), "no What you wear line over the sheet")
      T.ok(not p:upper():find("STAT WEIGHTS", 1, true), "no stat weights chip: they're in Settings, Gear")
      local cards = slotCards(T)
      local n = 0
      for _ in pairs(cards) do n = n + 1 end
      T.eq(n, 17, "a card for every slot")
      local hand, head, neck = cards[16], cards[1], cards[2]
      T.ok(hand and hand.line.state == "now" and hand.line.right == "+120 in your bags", "the main hand: +120 in your bags (" .. tostring(hand and hand.line.right) .. ")")
      T.ok(head and head.line.state == "soon" and head.line.right == "+25 at 35", "the head: +25 at 35 (" .. tostring(head and head.line.right) .. ")")
      T.ok(neck and neck.line.state == "best" and neck.tick:IsShown() and neck.line.look == "worn", "the neck: at its best, green, with a tick")
      T.ok(hand and hand.line.look ~= "worn" and head and head.line.look ~= "worn", "an upgrade now or later isn't green")
      local chest = cards[5]
      T.ok(chest and chest.line.state == "soon" and chest.line.right == "+30 at Blacksmithing 110",
        "the chest, a craft whose level you have: +30 at Blacksmithing 110, not at 22 (" .. tostring(chest and chest.line.right) .. ")")
      T.ok(p:find("Upgrade later  2", 1, true) and not p:find("Better soon", 1, true), "the middle counts two upgrades for later as Upgrade later")
      T.ok(hand and hand.line.picked, "the panel opens on the first upgrade you can get now")
      T.ok(page(T):upper():find("NEXT UPGRADE", 1, true), "the panel shows the slot's next upgrade")
      click(T, button(T, "Equip now"))
      T.eq(T.Inv.equip[16], BRUTE_HAMMER, "Equip now puts the hammer on")
      RG.RefreshUINow(); T.step(0.5)
      click(T, slotCards(T)[1])
      T.eq(RG.UIState.wearSel, 1, "a click picks the head")
      T.ok(page(T):upper():find("NEXT UPGRADE, AT LEVEL 35", 1, true), "its upgrade is for later")
      T.eq(button(T, "Equip now"), nil, "nothing to equip")
      T.ok(button(T, "Where to get it") ~= nil, "but where to get it")
      T.ok(panel(T):upper():find("UPGRADE LATER", 1, true), "its badge: Upgrade later")
      click(T, slotCards(T)[5])
      T.ok(page(T):upper():find("NEXT UPGRADE, AT BLACKSMITHING 110", 1, true), "the chest's waits for Blacksmithing 110")
      -- nothing for later (as at the top level): no Upgrade later line
      RG.GearStatus = function() return { slots = { { slot = 2, score = 0, best = true } }, atBest = 1, total = 1 } end
      RG.RefreshUINow(); T.step(0.5)
      p = page(T)
      T.ok(p:find("Upgrade now  0", 1, true) and not p:find("Upgrade later", 1, true), "with nothing for later, no Upgrade later line")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "wear-2nd-spec-sheet",
    about = "What I Wear on the 2nd spec says where each slot stands as the main spec's sheet does (the user's report of 2026-12-04: every Frost piece worn was green and the middle said Collected 15 of 17): a piece with a better one to get now isn't green, one nothing beats is, with a tick; one for later says its level; the middle counts at their best, upgrade now and later, and the panel's badge says the same",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      local RG = T.RG
      local s = RG.UIState
      RG.SetSecondSpec("prot"); T.step(0.5)
      if not T.ok(RG.SecondSpecActive(), "Protection is the 2nd spec") then return end
      -- (a known set: the helm worn, the hammer in your bags; the list: a better helm now, a chest at level 34)
      local set = { Head = { { link = T.link(IRON_HELM), id = IRON_HELM, group = "Head", score = 10, where = "worn" } },
        ["Main Hand"] = { { link = T.link(BRUTE_HAMMER), id = BRUTE_HAMMER, group = "Main Hand", score = 50, where = "bags" } } }
      local SCORE = { [IRON_HELM] = 10, [BRUTE_HAMMER] = 50, [FOREMAN_HELM] = 30, [QUILLWARD] = 25 }
      local list = { { id = FOREMAN_HELM, slot = "Head", lvl = 21, how = "Rare mob", src = "Foreman Rigger", zone = "Stonetalon Mountains" },
        { id = QUILLWARD, slot = "Chest", lvl = 34, how = "BoE", src = "World drop", zone = "Auction House" } }
      RG.SpecSet = function() return set, 60, {} end
      RG.SpecGuide = function() return list end
      RG.SpecScore = function(link) return SCORE[tonumber(tostring(link):match("item:(%d+)"))] or 0 end
      RG.ItemInfo(FOREMAN_HELM); RG.ItemInfo(QUILLWARD); T.step(1)
      s.wearSel2 = nil
      RG.ShowSecondSet(); RG.RefreshUINow(); T.step(0.5)
      local cards = slotCards(T, "wearslot2")
      local head, hand, chest = cards[1], cards[16], cards[5]
      local function said(c) return c and (tostring(c.line.state) .. ", " .. tostring(c.line.look) .. ", " .. tostring(c.line.right)) or "no card" end
      T.ok(head and head.line.state == "now" and head.line.look ~= "worn" and not head.tick:IsShown() and head.line.right == "+20",
        "the helm you wear, a better one to get now: an upgrade, not green (" .. said(head) .. ")")
      T.ok(hand and hand.line.state == "best" and hand.line.look == "worn" and hand.tick:IsShown() and hand.line.right == "At its best",
        "the hammer, nothing better: green, a tick, At its best (" .. said(hand) .. ")")
      T.ok(chest and chest.line.state == "soon" and chest.line.look ~= "worn" and chest.line.right == "+25 at 34", "the chest for level 34: +25 at 34 (" .. said(chest) .. ")")
      local p = page(T)
      T.ok(p:find("At their best  1", 1, true) and p:find("Upgrade now  1", 1, true) and p:find("Upgrade later  1", 1, true),
        "the middle counts as the main spec's: at their best 1, upgrade now 1, upgrade later 1")
      T.ok(not p:find("Collected", 1, true), "no Collected count")
      T.ok(head and head.line.picked and panel(T):upper():find("UPGRADE NOW", 1, true), "the panel opens on the helm, its badge Upgrade now")
      click(T, chest)
      T.ok(panel(T):upper():find("NEXT FOR YOUR PROTECTION SET, AT LEVEL 34", 1, true) and panel(T):upper():find("UPGRADE LATER", 1, true),
        "the chest's panel: for later, at level 34")
      s.gearSpec2, s.wearSel2 = nil, nil
      T.eq(broke(T), nil, "no error")
    end,
  },
}
