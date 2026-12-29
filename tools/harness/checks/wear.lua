-- Gear > Current Gear (WearPage.lua; it was What I Wear until the user's review of 2026-12-05): what you wear as a card
-- a slot under a title (your gear score, a dot a slot, how many are at their best), laid out as the character sheet
-- (GearSheet.lua: the user's pick of 2026-12-05, after a day as tiles), every card saying what's next for
-- its slot (the upgrade to get now and how, an upgrade later at a level or a profession skill, or that it's at its
-- best), and the slot picked in the panel: its Gear Guide, a card an upgrade, with the buttons that act on the picked
-- one (Equip now for a piece in your bags). The 2nd spec's set is drawn the same way.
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
-- a frame of the page by its line's key (the title: "weartitle"; an upgrade's card in the panel: "wearup", by item)
local function lined(T, key, id)
  for _, f in ipairs(T.W.frames()) do
    local l = rawget(f, "line")
    if type(l) == "table" and l.key == key and (id == nil or l.itemID == id) and f:IsVisible() then return f end
  end
end
-- RG.GearStatus with four slots: the main hand (the hammer in your bags until you wear it), the head (a helm at 35),
-- the chest (a craft that waits for Blacksmithing 110, its level reached) and the neck (at its best; bis: at its best
-- in slot)
local function known(T, bis)
  T.RG.GearStatus = function()
    local hand = { slot = 16, link = T.Inv.equip[16] and T.link(T.Inv.equip[16]) or nil, score = 0 }
    if T.Inv.equip[16] ~= BRUTE_HAMMER then
      hand.next = { g = { id = BRUTE_HAMMER, link = T.link(BRUTE_HAMMER), slot = "2H", lvl = 30, how = "Bags", src = "In your bags", zone = "", live = "bags" }, d = 120, soon = true }
    else hand.best = true end
    local head = { slot = 1, score = 0, next = { g = { id = IRON_HELM, slot = "Head", lvl = 35, how = "Quest", src = "A quest", zone = "" }, d = 25, soon = false } }
    local chest = { slot = 5, score = 0, next = { g = { id = CHAIN_SHIRT, slot = "Chest", lvl = 22, how = "Crafted", src = "Blacksmithing", zone = "",
      prof = "Blacksmithing", sk = 110 }, d = 30, soon = false } }
    local neck = { slot = 2, score = 0, best = true, bis = bis or nil }
    return { slots = { hand, head, chest, neck }, atBest = 1, total = 4 }
  end
end

return {
  {
    name = "wear-page",
    about = "Gear > Current Gear: a card for every slot under the title (gear score, how many slots are at their best), laid out as the character sheet (seven down each side, the weapons across the bottom), each saying what's next; no column of counts in the middle; the panel opens on the first upgrade you can get now with its Gear Guide, a card an upgrade, and Equip now puts on a piece from your bags; a click on another slot shows its upgrade for later, at a level or, for a craft whose level you have, the skill it waits for",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      local RG = T.RG
      T.give(BRUTE_HAMMER); T.step(1)
      known(T)
      RG.UIState.wearSel, RG.UIState.wearUp, RG.UIState.wearOff = nil, nil, nil
      RG.ShowTab("gear"); RG.RefreshUINow(); T.step(0.5)
      -- (a narrow window, the default one: the slots as icons alone beside your character, as on Gear Sets; the
      -- user's word, 2026-12-05)
      local fr = T.W.G.WaypathFrame
      local function resize(w, h, ts)
        fr:SetSize(w, h); RG.db.textSize = ts
        RG.FitMainWindow(); RG.UIRelayout(); RG.RefreshUINow(); T.step(0.5)
      end
      resize(1120, 760, 1.2)
      local cards = slotCards(T)
      local head = cards and cards[1]
      T.ok(head and math.abs(head:GetWidth() - head:GetHeight()) < 1 and not head.name:IsShown(), "in the default window the slots are icons alone")
      T.ok(RG.GearSheet.box and RG.GearSheet.box:IsVisible(), "with your character between them")
      -- (a window the size of the user's, wide enough for the cards' words)
      resize(1206, 777, 0.9)
      T.eq(clean(T.W.G.WaypathFrame.subBtns.gear.text:GetText()), "Current Gear", "the tab is Current Gear")
      local p = page(T)
      for _, want in ipairs({ "HEAD", "NECK", "TRINKET 2", "Gear Score" }) do
        T.ok(p:find(want, 1, true), "the page shows " .. want)
      end
      -- (the user's calls: no line over the page and the stat weights in Settings, 2026-12-04; the column in the middle
      -- of the sheet went for the title, 2026-12-05)
      T.ok(not p:find("What you wear", 1, true), "no What you wear line over the sheet")
      T.ok(not p:upper():find("STAT WEIGHTS", 1, true), "no stat weights chip: they're in Settings, Gear")
      T.ok(not p:find("Upgrade now  ", 1, true) and not p:find("At their best  ", 1, true), "no column of counts in the middle")
      local title = lined(T, "weartitle")
      T.ok(title and title.line.now == 1 and title.line.soon == 2 and title.line.best == 1, "the title counts one upgrade now, two later, one slot at its best")
      T.eq(title and title.line.right, "1 of 4 at their best", "and says how many are at their best")
      local cards = slotCards(T)
      local n = 0
      for _ in pairs(cards) do n = n + 1 end
      T.eq(n, 17, "a card for every slot")
      local hand, head, neck = cards[16], cards[1], cards[2]
      -- (the character sheet: the head tops the left side, the waist the right, the weapons run across under them)
      local waist, hands, off = cards[6], cards[10], cards[17]
      T.ok(head and waist and math.abs(waist:GetTop() - head:GetTop()) < 2 and waist:GetLeft() > head:GetRight() - 1, "the waist tops the right side, level with the head")
      T.ok(hands and hands:GetTop() < head:GetTop() - 5 and math.abs(hands:GetLeft() - head:GetLeft()) < 2, "the hands end the left side")
      T.ok(hand and off and hand:GetTop() < hands:GetBottom() and math.abs(off:GetTop() - hand:GetTop()) < 2 and off:GetLeft() > hand:GetLeft(),
        "the weapons in a row under the two sides")
      T.ok(neck and clean(neck.third:GetText()) == "At its best" and neck.tick:IsShown(), "a slot at its best says so on its third line, with a tick")
      T.ok(hand and hand.line.state == "now" and hand.line.right == "+120 in your bags", "the main hand: +120 in your bags (" .. tostring(hand and hand.line.right) .. ")")
      T.ok(hand and hand.line.next == clean((RG.ItemInfo(BRUTE_HAMMER))), "its card names the hammer as what's next (" .. tostring(hand and hand.line.next) .. ")")
      T.ok(p:find("Equip", 1, true) and p:find("in your bags", 1, true), "and how you get it, as the tracker says it: Equip, in your bags")
      T.ok(head and head.line.state == "soon" and head.line.right == "+25 at 35", "the head: +25 at 35 (" .. tostring(head and head.line.right) .. ")")
      T.ok(p:find("At level 35", 1, true), "its card says what it waits for: At level 35")
      T.ok(neck and neck.line.state == "best" and neck.line.look == "worn" and p:find("At its best", 1, true), "the neck: at its best, green")
      T.ok(hand and hand.line.look ~= "worn" and head and head.line.look ~= "worn", "an upgrade now or later isn't green")
      local chest = cards[5]
      T.ok(chest and chest.line.state == "soon" and chest.line.right == "+30 at Blacksmithing 110",
        "the chest, a craft whose level you have: +30 at Blacksmithing 110, not at 22 (" .. tostring(chest and chest.line.right) .. ")")
      T.ok(p:find("At Blacksmithing 110", 1, true), "its card says so")
      -- the panel: the main hand's Gear Guide
      T.ok(hand and hand.line.picked, "the panel opens on the first upgrade you can get now")
      T.ok(panel(T):upper():find("UPGRADES FOR YOUR MAIN HAND", 1, true), "it lists the main hand's upgrades")
      local up = lined(T, "wearup", BRUTE_HAMMER)
      T.ok(up and up.line.lead and up.line.picked and up.line.right == "+120", "the hammer's card first, the one its tile names, with its gain")
      click(T, button(T, "Equip now"))
      T.eq(T.Inv.equip[16], BRUTE_HAMMER, "Equip now puts the hammer on")
      RG.RefreshUINow(); T.step(0.5)
      click(T, slotCards(T)[1])
      T.eq(RG.UIState.wearSel, 1, "a click picks the head")
      local helm = lined(T, "wearup", IRON_HELM)
      T.ok(helm and helm.line.lead and helm.line.now == false and panel(T):find("At level 35", 1, true), "its upgrade is for later: the helm's card says At level 35")
      T.eq(button(T, "Equip now"), nil, "nothing to equip")
      T.ok(button(T, "Where to get it") ~= nil, "but where to get it")
      T.ok(panel(T):upper():find("UPGRADE LATER", 1, true), "its badge: Upgrade later")
      click(T, slotCards(T)[5])
      T.ok(panel(T):find("At Blacksmithing 110", 1, true), "the chest's waits for Blacksmithing 110")
      -- a slot at its best: nothing to get, and nothing else listed (the best piece from each kind of source stood under
      -- it, with gains that read as upgrades: the user's call, 2026-12-05)
      click(T, slotCards(T)[2])
      T.ok(panel(T):find("Nothing", 1, true) and lined(T, "wearup") == nil, "the neck's panel: nothing beats it, no cards")
      T.ok(not panel(T):upper():find("FROM EACH SOURCE", 1, true), "and no list of the best from each source under it")
      -- the slot's pick worn: the badge says At its best, once
      known(T, true); RG.RefreshUINow(); T.step(0.5)
      local bp = panel(T)
      T.ok(bp:upper():find("AT ITS BEST", 1, true) ~= nil and not bp:upper():find("BEST IN SLOT", 1, true), "the slot's pick worn: the panel's badge says At its best")
      T.ok(not bp:find("nothing more is suggested", 1, true) and not bp:upper():find("UPGRADES FOR YOUR", 1, true) and not bp:upper():find("FROM EACH SOURCE", 1, true),
        "and nothing under it says it again or lists other pieces")
      known(T); RG.RefreshUINow(); T.step(0.5)
      -- (the dungeons with upgrades for you stood under the slots: gone, the user's call of 2026-12-05, "That is handled
      -- in the dungeon section")
      T.ok(not page(T):upper():find("DUNGEONS WITH UPGRADES", 1, true) and lined(T, "weardungeon") == nil, "no list of dungeons under the slots")
      -- nothing for later (as at the top level)
      RG.GearStatus = function() return { slots = { { slot = 2, score = 0, best = true } }, atBest = 1, total = 1 } end
      RG.RefreshUINow(); T.step(0.5)
      title = lined(T, "weartitle")
      T.ok(title and title.line.now == 0 and title.line.soon == 0 and title.line.right == "1 of 1 at its best", "with nothing to get, the title says 1 of 1 at its best")
      T.eq(broke(T), nil, "no error")
    end,
  },
  {
    name = "wear-2nd-spec-sheet",
    about = "Current Gear on the 2nd spec says where each slot stands as the main spec's page does (the user's report of 2026-12-04: every Frost piece worn was green and the middle said Collected 15 of 17): a piece with a better one to get now isn't green, one nothing beats is; one for later says its level; the title counts at their best, upgrade now and later, and the panel lists the set's upgrades for the slot, its badge saying the same",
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
      T.ok(head and head.line.state == "now" and head.line.look ~= "worn" and head.line.right == "+20",
        "the helm you wear, a better one to get now: an upgrade, not green (" .. said(head) .. ")")
      T.ok(hand and hand.line.state == "best" and hand.line.look == "worn" and hand.line.right == "At its best",
        "the hammer, nothing better: green, At its best (" .. said(hand) .. ")")
      T.ok(chest and chest.line.state == "soon" and chest.line.look ~= "worn" and chest.line.right == "+25 at 34", "the chest for level 34: +25 at 34 (" .. said(chest) .. ")")
      local p = page(T)
      local title = lined(T, "weartitle")
      T.ok(title and title.line.best == 1 and title.line.now == 1 and title.line.soon == 1 and title.line.right == "1 of 3 at their best",
        "the title counts as the main spec's: at their best 1, upgrade now 1, upgrade later 1")
      T.ok(p:upper():find("PROTECTION SET, YOUR 2ND SPEC", 1, true) and p:find("Protection Score 60", 1, true), "and names the set and its score")
      T.ok(not p:find("Collected", 1, true), "no Collected count")
      T.ok(head and head.line.picked and panel(T):upper():find("UPGRADE NOW", 1, true), "the panel opens on the helm, its badge Upgrade now")
      local helmUp = lined(T, "wearup", FOREMAN_HELM)
      T.ok(panel(T):upper():find("UPGRADES FOR YOUR PROTECTION SET", 1, true) and helmUp and helmUp.line.right == "+20" and helmUp.line.picked,
        "the panel lists the Protection set's upgrades for the slot: the better helm's card, +20")
      click(T, chest)
      local chestUp = lined(T, "wearup", QUILLWARD)
      T.ok(chestUp and chestUp.line.now == false and panel(T):find("At level 34", 1, true) and panel(T):upper():find("UPGRADE LATER", 1, true),
        "the chest's panel: for later, at level 34")
      s.gearSpec2, s.wearSel2 = nil, nil
      T.eq(broke(T), nil, "no error")
    end,
  },
}
