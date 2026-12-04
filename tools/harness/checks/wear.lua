-- Gear > What I Wear (WearPage.lua): what you wear as the character sheet, every slot named and saying where it
-- stands (an upgrade now, better at a level, at its best), the gear score in the middle, and the slot picked in the
-- panel with its next upgrade, the best from each source and its buttons (Equip now for a piece in your bags).
-- Which piece is best for a slot is RG.GearStatus's job: these checks give it a known answer.
local BRUTE_HAMMER = 15464   -- a two-hander in your bags: the main hand's upgrade now
local IRON_HELM = 7915       -- a helm for later: the head's upgrade at level 35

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
local function slotCards(T)
  local out = {}
  for _, f in ipairs(T.W.frames()) do
    local l = rawget(f, "line")
    if type(l) == "table" and l.key == "wearslot" and f:IsVisible() then out[l.slot] = f end
  end
  return out
end
-- RG.GearStatus with three slots: the main hand (the hammer in your bags until you wear it), the head (a helm at 35)
-- and the neck (at its best)
local function known(T)
  T.RG.GearStatus = function()
    local hand = { slot = 16, link = T.Inv.equip[16] and T.link(T.Inv.equip[16]) or nil, score = 0 }
    if T.Inv.equip[16] ~= BRUTE_HAMMER then
      hand.next = { g = { id = BRUTE_HAMMER, link = T.link(BRUTE_HAMMER), slot = "2H", lvl = 30, how = "Bags", src = "In your bags", zone = "", live = "bags" }, d = 120, soon = true }
    else hand.best = true end
    local head = { slot = 1, score = 0, next = { g = { id = IRON_HELM, slot = "Head", lvl = 35, how = "Quest", src = "A quest", zone = "" }, d = 25, soon = false } }
    local neck = { slot = 2, score = 0, best = true }
    return { slots = { hand, head, neck }, atBest = 1, total = 3 }
  end
end

return {
  {
    name = "wear-page",
    about = "Gear > What I Wear: the character sheet with every slot, each saying where it stands; the panel opens on the first upgrade you can get now, Equip now puts on a piece from your bags; a click on another slot shows its upgrade for later",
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
      T.ok(neck and neck.line.state == "best" and neck.tick:IsShown(), "the neck: at its best, with a tick")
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
      T.eq(broke(T), nil, "no error")
    end,
  },
}
