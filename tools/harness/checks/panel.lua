-- The panel on the right as a reader (UI.lua): the Onyxia chain (Journey > Raid Prep) opens on your next quest, its
-- arrows step through the chain, a click on a line reads that quest, and its button follows it on the tracker.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function panel(T)
  local f = T.W.G.WaypathFrame
  return clean(table.concat(T.W.visibleTexts(f.show), "\n"))
end

return {
  {
    name = "attune-panel",
    about = "the Onyxia chain on Raid Prep opens on your next quest in the panel; the arrows step through the chain and Follow on the tracker switches to raid prep; the panel stays in the smallest window",
    race = "Orc", class = "WARRIOR", level = 57,
    run = function(T)
      T.Wd.state.done[98325] = true
      T.RG.ShowKey("onyxia"); T.step(1)
      local f = T.W.G.WaypathFrame
      T.eq(T.RG.UIState.tab, "raidprep", "the Onyxia attunement is on Raid Prep")
      local order = {}
      for i, t in ipairs({ "route", "keys", "dungeons", "raidprep", "flights" }) do
        local b = f.subBtns[t]
        order[i] = b and b:IsShown() and (b:GetLeft() or 0) or -1
      end
      T.ok(order[1] >= 0 and order[1] < order[2] and order[2] < order[3] and order[3] < order[4] and order[4] < order[5], "a tab of its own, between Dungeon Quests and Flight Paths")
      local whole = clean(table.concat(T.W.visibleTexts(f), "\n"))
      T.ok(whole:upper():find("INCOMPLETE  \194\183  1", 1, true) and whole:find("Onyxia's Lair", 1, true), "the raid stands under Incomplete")
      T.ok(whole:find("Drakefire Amulet", 1, true) and whole:find("15.", 1, true), "with its amulet and its fifteen quests, numbered")
      T.ok(not whole:upper():find("YOU ARE HERE", 1, true) and not whole:find("Sources:", 1, true), "one list: no trips, no line about sources")
      T.ok(f.show:IsShown(), "the panel shows")
      T.ok(panel(T):find("Warlord's Command", 1, true), "it opens on your next quest")
      T.ok(panel(T):find("2 of 15", 1, true), "and says where it is in the chain")
      local nxt = f.show.next
      nxt:GetScript("OnClick")(nxt); T.step(1)
      T.ok(panel(T):find("3 of 15", 1, true) and panel(T):find("Eitrigg", 1, true), "the arrow steps to the one after it")
      local prv = f.show.prev
      prv:GetScript("OnClick")(prv); T.step(1); prv:GetScript("OnClick")(prv); T.step(1)
      T.ok(panel(T):find("1 of 15", 1, true) and panel(T):find("Blood and Thunder", 1, true), "and back, to a finished one")
      T.ok(not prv.fn, "there is nothing before the first")
      T.RG.ShowTab("route"); T.step(1); T.RG.ShowTab("raidprep"); T.step(1)
      T.ok(panel(T):find("2 of 15", 1, true), "coming back opens on your next quest again")
      -- the smallest window keeps the panel, at its full width, on Raid Prep and on the keys
      local w0, h0 = f:GetWidth(), f:GetHeight()
      f:SetSize(700, 480); T.RG.UIRelayout(); T.RG.RefreshUINow(); T.step(0.5)
      T.ok(f.show:IsShown() and f.show:GetWidth() == 300 and panel(T):find("2 of 15", 1, true), "the smallest window keeps the panel on Raid Prep")
      T.RG.ShowTab("attune"); T.step(1)
      T.ok(T.RG.UIState.tab == "keys" and f.show:IsShown() and f.show:GetWidth() == 300, "and on the keys")
      f:SetSize(w0, h0); T.RG.UIRelayout(); T.RG.ShowTab("raidprep"); T.step(1)
      local follow
      for _, b in ipairs(f.acts.btns) do if b:IsShown() and clean(b.t:GetText()):upper() == "FOLLOW ON THE TRACKER" then follow = b end end
      T.ok(follow, "Follow on the tracker is offered")
      if follow then follow:GetScript("OnClick")(follow); T.step(1); T.ok(T.RG.TrackerView() == "raid", "it switches the tracker to raid prep") end
      -- a raid you're attuned for moves under Complete, which is folded until you click it
      T.RG.AttunementItemInBags = function() return true end
      T.RG.db.raidFold = nil; T.RG.RefreshUINow(); T.step(0.5)
      whole = clean(table.concat(T.W.visibleTexts(f), "\n"))
      T.ok(whole:upper():find("COMPLETE  \194\183  1", 1, true) and not whole:upper():find("INCOMPLETE", 1, true) and not whole:find("Drakefire Amulet", 1, true), "attuned: the raid is under Complete, folded")
      local head
      for _, c in ipairs(T.W.frames()) do
        local h = rawget(c, "head")
        if h and rawget(c, "kind") == "head" and c:IsVisible() and clean(h:GetText()):sub(1, 8) == "COMPLETE" then head = c end
      end
      if head then head:GetScript("OnClick")(head, "LeftButton"); T.step(0.5) end
      whole = clean(table.concat(T.W.visibleTexts(f), "\n"))
      T.ok(whole:find("Drakefire Amulet", 1, true) and whole:find("Attuned", 1, true), "a click opens it")
      T.RG.db.raidFold = nil
    end,
  },
}
