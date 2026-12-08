-- Opening the main window cold in the open world (only with HITCHSIM=1; always passes): a level 18 Tauren Paladin with some gear,
-- the first /wp after login, then each tab, with an item-data burst while it is open (Stutter Alert, 2026-12-07: a 799 ms frame
-- after a click on WaypathFrame with 121 GET_ITEM_INFO_RECEIVED in it, and 20 MB made in the frame after).
--   HITCHSIM=1 STUTTER=1 STUTTER_GARBAGE=1 STUTTER_K=40 lua5.1 tools/harness/run.lua --check-one tools/harness/checks/winopen.lua --name winopen --phase run
if not os.getenv("HITCHSIM") then return {} end
return {
  {
    name = "winopen", about = "opening the main window cold", race = "Tauren", class = "PALADIN", faction = "Horde", level = 18,
    run = function(T)
      local W, RG, I, Inv, G = T.W, T.RG, T.I, T.Inv, T.G
      local FPS = 30
      local function phase(n) W.stutterPhase = n end
      local function frames(sec) for f = 1, math.floor(sec * FPS) do W.step(1 / FPS, FPS) end end
      local function fire(ev, ...) W.context = ev; pcall(W.fire, ev, ...) end
      math.randomseed(11)
      phase("setup")
      local all = {}
      for id = 1000, 14000 do
        local it = I.get(id)
        if it and (it.classID == 2 or it.classID == 4) and it.loc ~= "" and it.quality >= 2 and it.req >= 8 and it.req <= 20 then all[#all + 1] = id end
      end
      for i = 1, 12 do Inv.add(all[math.random(#all)], 1) end
      frames(5)
      phase("first open")
      T.slash("/wp"); frames(1)
      phase("burst while open")
      for i = 1, 121 do fire("GET_ITEM_INFO_RECEIVED", all[math.random(#all)], true) end
      frames(2)
      for _, tab in ipairs({ "route", "dungeons", "gear", "prof", "cards", "settings", "character", "journey" }) do
        phase("tab " .. tab); pcall(RG.ShowTab, tab); frames(1)
        phase("burst on " .. tab)
        for i = 1, 60 do fire("GET_ITEM_INFO_RECEIVED", all[math.random(#all)], true) end
        frames(1)
      end
      phase("closing")
      if G.WaypathFrame then pcall(G.WaypathFrame.Hide, G.WaypathFrame) end
      frames(3)
    end,
  },
}
