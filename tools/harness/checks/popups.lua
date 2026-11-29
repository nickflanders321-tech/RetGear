-- The redesigned pop-ups: the duel invitation, the fishing key picker and the error window.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function click(T, f) local fn = f:GetScript("OnClick"); if fn then fn(f, "LeftButton") end; T.step(0.3) end

return {
  {
    name = "popups-invite-and-fishkey",
    about = "a duel invitation names the challenger and your deck and can change deck; the fishing key picker can be cancelled and the key removed by button",
    race = "Orc", class = "WARRIOR", level = 20,
    run = function(T)
      local RG, G = T.RG, T.W.G
      T.slash("/wp arcade"); T.step(0.5)
      local f = RG.DuelInviteFrame(); f:Show(); RG.DuelInviteDetails("Thrall", "SHAMAN")
      local who, deck = clean(f.who.t:GetText()), clean(f.deck.t:GetText())
      T.ok(who:find("Thrall", 1, true) and who:find("Shaman", 1, true), "it says who is asking: " .. who)
      T.ok(deck:find("Deck 1", 1, true), "and the deck: " .. deck)
      click(T, f.change)
      deck = clean(f.deck.t:GetText())
      T.ok(deck:find("Deck 2", 1, true), "Change deck moves to the next: " .. deck)
      RG.FishPickKey(); T.step(0.2)
      local p = G.WaypathFishKeyPicker
      T.ok(p and p:IsShown(), "the picker opens")
      click(T, p.cancel); T.ok(not p:IsShown(), "Cancel closes it")
      RG.FishSetKey("F"); RG.FishPickKey(); click(T, p.remove)
      T.ok(not p:IsShown(), "Remove key closes it")
      T.eq(RG.db.fishTools and RG.db.fishTools.key, nil, "and takes the key away")
      RG.ShowErrors(); T.step(0.2)
      T.ok(G.WaypathErrors and G.WaypathErrors:IsShown(), "the error window opens")
    end,
  },
}
