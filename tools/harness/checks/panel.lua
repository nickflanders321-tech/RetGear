-- The panel on the right as a reader (UI.lua): the Onyxia chain opens on your next quest, its arrows step through the
-- chain, a click on a line reads that quest, and its button follows it on the tracker.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function panel(T)
  local f = T.W.G.WaypathFrame
  return clean(table.concat(T.W.visibleTexts(f.show), "\n"))
end

return {
  {
    name = "attune-panel",
    about = "the Onyxia chain in the Keys view (Dungeon quests) opens on your next quest in the panel; the arrows step through the chain and Follow on the tracker switches to raid prep",
    race = "Orc", class = "WARRIOR", level = 57,
    run = function(T)
      T.Wd.state.done[98325] = true
      T.RG.ShowKey("onyxia"); T.step(1)
      local f = T.W.G.WaypathFrame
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
      T.RG.ShowTab("route"); T.step(1); T.RG.ShowTab("attune"); T.step(1)
      T.ok(panel(T):find("2 of 15", 1, true), "coming back opens on your next quest again")
      local follow
      for _, b in ipairs(f.acts.btns) do if b:IsShown() and clean(b.t:GetText()):upper() == "FOLLOW ON THE TRACKER" then follow = b end end
      T.ok(follow, "Follow on the tracker is offered")
      if follow then follow:GetScript("OnClick")(follow); T.step(1); T.ok(T.RG.TrackerView() == "raid", "it switches the tracker to raid prep") end
    end,
  },
}
