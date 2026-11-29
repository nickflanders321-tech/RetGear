-- The card window's new arrangement (ArcadeLook.lua, the grading desk's list, the Trade offer).
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function page(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathArcade), "\n")) end
local function click(T, f, button) local fn = f:GetScript("OnClick"); if fn then fn(f, button or "LeftButton") end; T.step(0.5) end
local function press(T, f, button) local fn = f:GetScript("OnMouseUp"); if fn then fn(f, button or "LeftButton") end; T.step(0.5) end
local function labelled(T, text)
  for _, f in ipairs(T.W.frames()) do
    local l = rawget(f, "label")
    if type(l) == "table" and l.GetText and f:IsVisible() and clean(l:GetText()):sub(1, #text) == text then return f end
  end
end
local function open(T, mode)
  local RG = T.RG
  T.slash("/wp arcade"); T.step(1)
  if T.W.G.WaypathSetup then T.W.G.WaypathSetup:Hide() end
  RG.ArcadeRefresh(true); T.step(0.2)
  local v = RG.ArcadeView
  v.mode = mode; v.shopSection = nil; v.gradeCert = nil; v.gradeLedger = nil
  RG.ArcadeRefresh(true); T.step(0.5)
  return T.W.G.WaypathArcade, v
end
local function give(T, n)
  local cards = T.RG.ArcadeUI.CARDS
  for i = 1, n do T.RG.ArcadeAddPull(cards[i * 31], 1) end
end
local function shown(f) local n = 0; for _, c in ipairs(f.cells) do if c:IsShown() then n = n + 1 end end return n end

return {
  {
    name = "cards-pane",
    about = "the Collection shows fifteen cards beside a pane: a first click reads a card there, a second opens it large; the Album keeps eighteen",
    race = "Orc", class = "WARRIOR", level = 20,
    run = function(T)
      give(T, 40)
      local f, v = open(T, "cards")
      T.eq(shown(f), 15, "fifteen cards to a page")
      T.ok(f.pane and f.pane:IsShown(), "the pane is beside them")
      local second = f.cells[2].card
      press(T, f.cells[2])
      T.eq(f.pane.data, second, "a click reads that card in the pane")
      T.ok(not (T.W.G.WaypathArcadeCard and T.W.G.WaypathArcadeCard:IsShown()), "without opening a second window")
      press(T, f.cells[2])
      T.ok(T.W.G.WaypathArcadeCard and T.W.G.WaypathArcadeCard:IsShown(), "a second click opens it large")
      T.W.G.WaypathArcadeCard:Hide()
      click(T, f.pane.pin)
      T.ok(T.db().arcade.showcase and #T.db().arcade.showcase == 1, "the pane pins it to the showcase")
      v.mode = "album"; T.RG.ArcadeRefresh(true); T.step(0.5)
      T.ok(not f.pane:IsShown(), "the Album has no pane")
      T.ok((f.cells[6].homeY) == (f.cells[1].homeY), "and six cards across")
      v.mode = "cards"; T.RG.ArcadeRefresh(true); T.step(0.5)
      T.ok((f.cells[6].homeY) < (f.cells[1].homeY), "back on the Collection, five across")
    end,
  },
  {
    name = "cards-trade-and-grading",
    about = "Trade: a click picks a card into the offer and the button sends it; the grading desk lists the cards that can go and picking one fills the desk",
    race = "Orc", class = "WARRIOR", level = 20,
    run = function(T)
      local RG = T.RG
      give(T, 12)
      local f, v = open(T, "trade")
      T.ok(f.tradePane and f.tradePane:IsShown(), "the offer is on the right")
      T.ok(not f.tradePane.go.enabled, "nothing to offer until a card is picked")
      local sent = 0
      local was = RG.ArcadeOffer
      RG.ArcadeOffer = function() sent = sent + 1; return true, "Offered." end
      click(T, f.rows[2])
      T.eq(sent, 0, "a click only picks the card")
      T.ok(f.tradePane.go.enabled, "now it can be offered")
      click(T, f.tradePane.go)
      T.eq(sent, 1, "the button sends the offer")
      RG.ArcadeOffer = was
      v.mode = "shop"; v.shopSection = "grading"; RG.ArcadeRefresh(true); T.step(0.5)
      local text = page(T)
      T.ok(text:upper():find("CARDS THAT CAN GO", 1, true) or text:upper():find("TO SEND", 1, true), "the desk lists cards to send")
      local pick
      for _, b in ipairs(T.W.frames()) do if rawget(b, "pickKey") and b:IsVisible() then pick = b; break end end
      T.ok(pick, "a card in the list")
      if pick then
        click(T, pick)
        T.ok(labelled(T, "Send to the graders"), "picking it readies the desk")
        click(T, labelled(T, "Pick another card"))
        T.ok(labelled(T, "Pick a card"), "and another can be picked")
      end
      T.ok(not page(T):find("This page hit an error", 1, true), "no errors")
    end,
  },
  {
    name = "cards-super-with-prismatic",
    about = "a Super Jumbo that pays out the full Prismatic meter holds 13 cards, and every one can be dealt and turned",
    race = "Orc", class = "WARRIOR", level = 20,
    run = function(T)
      local RG = T.RG
      local f = open(T, "shop")
      local a = T.db().arcade
      a.coins = 100000
      local _, cap = RG.ArcadeChase()
      a.chase = cap
      f.buyNow("super"); T.step(1)
      local r = T.W.G.WaypathArcadePack
      T.ok(r and r:IsShown(), "the pack screen opens")
      T.eq(#(r.got or {}), 13, "twelve cards and the Prismatic")
      for _ = 1, 3 do
        if r.phase ~= "seal" then break end
        local down, up = r.seal:GetScript("OnMouseDown"), r.seal:GetScript("OnMouseUp")
        down(r.seal, "LeftButton"); T.step(0.1); up(r.seal, "LeftButton"); T.step(0.3)
      end
      T.step(8)
      click(T, r.all); T.step(25)
      T.eq(r.flipped, 13, "all thirteen are turned")
      local shown = 0
      for i = 1, 13 do if r.cards[i] and r.cards[i]:IsShown() then shown = shown + 1 end end
      T.eq(shown, 13, "and on screen")
    end,
  },
}
