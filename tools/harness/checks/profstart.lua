-- Learning your professions on the way (ProfStart.lua): an Orc who picked Skinning and Leatherworking at the setup,
-- in the Valley of Trials beside Kagil (WoW Forever's junior Skinning trainer), is told to learn Skinning there and to
-- buy a Skinning Knife; Leatherworking's trainers are far away, so it waits for a town that has one. Once Skinning is
-- learned, only the knife is left; with no money, there's nothing to learn.
local KAGIL = { 1411, 40.78, 67.86 }

local function find(T, pat) return T.trackerFind(pat) end
local function refresh(T) T.RG.RefreshTracker(); T.step(1) end

return {
  {
    name = "prof-start-learn",
    about = "beside Kagil with Skinning picked at the setup and 10 copper: Learn Skinning and Buy a Skinning Knife are on the tracker; Leatherworking waits for its trainers",
    race = "Orc", class = "WARRIOR", level = 2,
    run = function(T)
      local RG = T.RG
      T.ok(RG.PROF_START_TRAINERS and RG.PROF_START_TRAINERS.Skinning, "the starting areas' trainers are loaded")
      RG.db.plan = { Skinning = true, Leatherworking = true }
      T.go(KAGIL)
      T.Wd.state.money = 50
      refresh(T)
      local lines = RG.ProfStartLines()
      local learn, knife, lw
      for _, e in ipairs(lines) do
        if e.kind == "learn" and e.prof == "Skinning" then learn = e end
        if e.kind == "tool" and e.prof == "Skinning" then knife = e end
        if e.prof == "Leatherworking" then lw = e end
      end
      T.ok(learn and learn.text:find("Kagil", 1, true), "Learn Skinning, from Kagil (" .. tostring(learn and learn.text) .. ")")
      T.ok(knife, "and buy a Skinning Knife")
      T.ok(not lw, "Leatherworking waits: no trainer of it near the Valley of Trials")
      T.ok(find(T, "Learn Skinning"), "the line is on the tracker")
      T.ok(find(T, "Skinning Knife"), "and the knife's")
      -- no money: nothing to learn
      T.Wd.state.money = 5
      refresh(T)
      T.ok(not find(T, "Learn Skinning"), "with 5 copper, no Learn line")
      T.Wd.state.money = 50
      -- right-click: not now
      refresh(T)
      local b
      for _, r in pairs(T.G.WaypathTracker.rowList or {}) do
        if r:IsShown() and r.text and tostring(r.text:GetText()):find("Learn", 1, true) then b = r end
      end
      T.ok(b, "the Learn line is a button")
      if b then b:GetScript("OnClick")(b, "RightButton"); T.step(1); refresh(T) end
      T.ok(not find(T, "Learn Skinning"), "a right-click puts it away")
      -- the Gear Guide view doesn't show it
      RG.SetTrackerView("gear"); T.step(1)
      T.ok(not find(T, "Skinning Knife"), "the Gear Guide view has none of it")
      RG.SetTrackerView("guide"); T.step(1)
    end,
  },
}
