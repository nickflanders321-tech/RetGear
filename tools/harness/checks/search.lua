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
      if z then z.go(); T.step(1); T.ok(T.RG.UIState.tab == "route" and T.RG.UIState.routeView == "zone" and T.RG.UIState.zoneSel == z.name, "it opens that zone's steps (Route > Zone Quests)") end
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
  {
    name = "search-where-it-drops",
    about = "a boss or a dungeon drop is found with where it is, and a click opens that boss's loot",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 20,
    run = function(T)
      local RG = T.RG
      RG.ShowTab("route"); T.step(1)
      local b = first(T, "mr. smite", "boss")
      T.ok(b and b.where:find("The Deadmines", 1, true), "a boss is found, with its dungeon")
      local it = first(T, "mighty hammer", "item")
      T.ok(it and it.where:find("The Deadmines > Mr. Smite", 1, true) and it.where:find("20%% drop"), "a drop says where it drops and how often (" .. tostring(it and it.where) .. ")")
      if it then
        it.go(); T.step(1)
        local d = RG.UIState.dp
        T.ok(d and d.name == "The Deadmines" and d.tab == "bosses" and RG.DungeonBosses(d.name)[d.boss].n == "Mr. Smite", "a click opens Mr. Smite's loot")
      end
      local f = T.W.G.WaypathFrame
      f.gsearch:SetText("smite"); local fn = f.gsearch:GetScript("OnTextChanged"); fn(f.gsearch, true); T.step(0.5)
      T.ok(f.gsearch.results:IsShown(), "typing shows them")
      T.ok(#(RG.db.errors or {}) == 0, "no error")
    end,
  },
}
