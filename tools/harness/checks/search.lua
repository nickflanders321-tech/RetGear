-- The search for everything in the main window's top bar (UISearch.lua).
local function first(T, q, kind)
  for _, r in ipairs(T.RG.SearchAll(q, 40)) do if r.kind == kind then return r end end
end

return {
  {
    name = "search-everything",
    about = "the top bar's search finds pages, dungeons, zones, quests and settings, never the other faction's quests, and a result goes there",
    race = "Orc", class = "WARRIOR", level = 20,
    run = function(T)
      T.RG.ShowTab("route"); T.step(1)
      local fr = T.W.G.WaypathFrame
      T.ok(fr.gsearch, "the top bar has the search box")
      T.ok(#T.RG.SearchAll("a") == 0, "one letter finds nothing yet")
      T.ok(#T.RG.SearchAll("zzzqq") == 0, "nonsense finds nothing")
      T.ok(#T.RG.SearchAll("the") <= 8, "the list is kept short")
      local z = first(T, "barrens", "zone")
      T.ok(z, "a zone is found")
      if z then z.go(); T.step(1); T.ok(T.RG.UIState.tab == "route" and T.RG.UIState.search == z.name, "it opens the route filtered to the zone") end
      local d = first(T, "deadmines", "dungeon")
      T.ok(d, "a dungeon is found")
      if d then d.go(); T.step(1); T.ok(T.RG.UIState.tab == "dungeons" and T.RG.db.prepDungeon == d.name, "it opens that dungeon's quests") end
      local s = first(T, "arrow", "setting")
      T.ok(s, "a setting is found")
      if s then s.go(); T.step(1); T.ok(T.RG.UIState.tab == "settings", "it opens Settings") end
      T.ok(first(T, "cutting teeth", "quest"), "a quest of your faction is found")
      T.ok(not first(T, "dragonkin menace", "quest"), "the other faction's quest isn't")
      -- typing shows the list; closing the window clears it
      fr:Show(); fr.gsearch:SetText("barrens"); T.step(0.5)
      local fn = fr.gsearch:GetScript("OnTextChanged"); fn(fr.gsearch, true); T.step(0.5)
      T.ok(fr.gsearch.results:IsShown(), "typing shows the results")
      fr:Hide(); T.step(0.5)
      T.ok(not fr.gsearch.results:IsShown() and fr.gsearch:GetText() == "", "closing the window clears the search")
    end,
  },
}
