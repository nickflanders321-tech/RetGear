-- Another player on the other end: a duel challenge and a card trade, arriving as add-on messages and answered with
-- the window's own buttons.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function click(T, f) local fn = f:GetScript("OnClick"); if fn then fn(f, "LeftButton") end; T.step(0.5) end
-- what the add-on sends to others from here on
local function listen(T)
  local sent = {}
  local api = T.W.apis.C_ChatInfo
  api.SendAddonMessage = function(prefix, text, channel, target) sent[#sent + 1] = { prefix = prefix, text = text, channel = channel, target = target }; return true end
  return sent
end
local function last(sent, prefix, op)
  for i = #sent, 1, -1 do if sent[i].prefix == prefix and sent[i].text:sub(1, #op) == op then return sent[i] end end
end

return {
  {
    name = "other-player-duel",
    about = "a duel challenge from another player shows who asks and your deck; Accept goes on to pick a hero; Decline answers them",
    race = "Orc", class = "WARRIOR", level = 20,
    run = function(T)
      local RG, G = T.RG, T.W.G
      T.slash("/wp arcade"); T.step(0.5)
      G.WaypathArcade:Hide()
      for i = 1, 40 do RG.ArcadeAddPull(RG.ArcadeUI.CARDS[i * 29], 1) end
      local sent = listen(T)
      -- a real challenge message: the one this add-on sends, played back as theirs
      RG.DuelChallenge("Thrall", true); T.step(1)
      local c = last(sent, "WPDUEL", "C|")
      T.ok(c, "a challenge goes out")
      if not c then return end
      for pass = 1, 2 do
        RG.Duel.state, RG.Duel.peer, RG.Duel.peerShort = nil, nil, nil
        T.W.fire("CHAT_MSG_ADDON", "WPDUEL", c.text, "WHISPER", "Thrall-Harness"); T.step(1)
        local f = G.WaypathDuelInvite
        T.ok(f and f:IsShown(), "the invitation shows (" .. pass .. ")")
        if not (f and f:IsShown()) then return end
        T.ok(clean(f.who.t:GetText()):find("Thrall", 1, true), "it names them: " .. clean(f.who.t:GetText()))
        T.ok(clean(f.deck.t:GetText()):find("Your deck", 1, true), "and your deck: " .. clean(f.deck.t:GetText()))
        click(T, f.change)
        if pass == 1 then
          click(T, f.no)
          T.ok(not f:IsShown(), "Decline closes it")
          T.ok(last(sent, "WPDUEL", "X|"), "and tells them")
        else
          click(T, f.yes)
          T.ok(not f:IsShown(), "Accept closes it")
          local picker
          for _, x in ipairs(T.W.frames()) do
            local l = rawget(x, "label")
            if type(l) == "table" and l.GetText and x:IsVisible() and clean(l:GetText()) == "Accept" then picker = x end
          end
          T.ok(picker, "and asks which hero you'll play")
          if picker then click(T, picker); T.ok(last(sent, "WPDUEL", "A|"), "your acceptance goes back") end
        end
      end
    end,
  },
  {
    name = "other-player-trade",
    about = "a card offered by another player is answered from the Trade tab, and the two cards swap",
    race = "Orc", class = "WARRIOR", level = 20,
    run = function(T)
      local RG, G = T.RG, T.W.G
      T.slash("/wp arcade"); T.step(0.5)
      local u = RG.ArcadeUI
      local mine, theirs
      for _, c in ipairs(u.CARDS) do
        if RG.ArcadeTradable(c.key or c.name) then
          if not mine then mine = c elseif not theirs then theirs = c break end
        end
      end
      RG.ArcadeAddPull(mine, 1)
      local sent = listen(T)
      T.W.fire("CHAT_MSG_ADDON", "WPCARD", "O|" .. (theirs.key or theirs.name) .. "|1", "PARTY", "Thrall"); T.step(0.5)
      local f = G.WaypathArcade
      RG.ArcadeView.mode = "trade"; RG.ArcadeRefresh(true); T.step(0.5)
      T.ok(f.tradePane and f.tradePane:IsShown(), "the answer panel is up")
      T.eq(clean(f.tradePane.head:GetText()), "Your answer", "and says it is an answer")
      click(T, f.rows[1])
      T.eq(clean(f.tradePane.go.label:GetText()), "Answer with this card", "the button answers")
      T.eq(#sent, 0, "picking a card sends nothing")
      click(T, f.tradePane.go)
      local a = last(sent, "WPCARD", "A|")
      T.ok(a, "the answer goes back to them")
      T.eq(a and a.target, "Thrall", "to the one who offered")
      T.W.fire("CHAT_MSG_ADDON", "WPCARD", "C|" .. (mine.key or mine.name) .. "|1|" .. (theirs.key or theirs.name) .. "|1", "WHISPER", "Thrall"); T.step(0.5)
      T.ok(RG.ArcadeOwnsPrint(theirs.key or theirs.name, 1), "their card is yours")
      T.ok(not RG.ArcadeOwnsPrint(mine.key or mine.name, 1), "and yours has gone to them")
      T.ok(not clean(table.concat(T.W.visibleTexts(f), "\n")):find("This page hit an error", 1, true), "no errors")
    end,
  },
}
