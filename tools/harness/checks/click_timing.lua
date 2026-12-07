-- The clicks on the main window and the tracker are timed (Core.lua, RG.TimeClicks): a slow one is kept in
-- WaypathDB.perfSlow named after its button, as RG.PerfWrap keeps a slow redraw. StutterAlert showed a 465 ms frame on a
-- window click of which RG.PerfWrap had named 88 ms (2026-12-06). The timing goes on as a PreClick and a PostClick:
-- the button's own click is never replaced, and a button with a PreClick of its own (or a protected one) is left alone.
return {
  {
    name = "clicks-timed",
    about = "a slow click on the main window or the tracker is kept in perfSlow by its button's text; the click itself is untouched; a button with its own PreClick is left alone",
    race = "Orc", class = "MAGE", level = 10,
    run = function(T)
      local RG, G = T.RG, T.G
      T.step(6)
      RG.ShowTab("gear"); T.step(2)
      local win = G.WaypathFrame
      T.ok(win and win:IsShown(), "the main window is open")
      -- a button of the add-on's own, made after the window was first drawn, and one with a PreClick of its own
      local b = G.CreateFrame("Button", nil, win)
      local fs = b:CreateFontString(nil, "OVERLAY"); fs:SetText("Slow thing")
      local clicked = 0
      local function slow() clicked = clicked + 1; local t0 = os.clock(); while os.clock() - t0 < 0.03 do end end
      b:SetScript("OnClick", slow)
      local own = G.CreateFrame("Button", nil, win)
      local mine = function() end
      own:SetScript("PreClick", mine)
      RG.RefreshUINow(); T.step(2)
      T.ok(b:GetScript("PreClick") ~= nil and b:GetScript("PostClick") ~= nil, "a button made since: timed after the next redraw")
      T.eq(b:GetScript("OnClick"), slow, "its click itself is untouched")
      T.eq(own:GetScript("PreClick"), mine, "a button with a PreClick of its own is left alone")
      T.eq(own:GetScript("PostClick"), nil, "and given no PostClick")
      G.WaypathDB.perfSlow = {}
      b:Click(); T.step(0.1)
      T.eq(clicked, 1, "the click ran once")
      local last = G.WaypathDB.perfSlow[#G.WaypathDB.perfSlow]
      T.eq(last and last.n, "click window: Slow thing", "the slow click is kept by its button's text")
      -- a quick click: nothing kept
      b:SetScript("OnClick", function() end)
      G.WaypathDB.perfSlow = {}
      b:Click(); T.step(0.1)
      T.eq(#G.WaypathDB.perfSlow, 0, "a quick click: nothing kept")
      -- the tracker's buttons too
      if RG.RefreshTracker then RG.RefreshTracker() end
      T.step(12); if RG.RefreshTracker then RG.RefreshTracker() end
      T.step(2)
      local tr, n = G.WaypathTracker, 0
      local function count(f)
        if f.GetScript and f:HasScript("PreClick") and f:GetScript("PreClick") then n = n + 1 end
        for _, k in ipairs({ f:GetChildren() }) do count(k) end
      end
      if tr then count(tr) end
      T.ok(n > 0, "the tracker's buttons are timed too (" .. n .. ")")
    end,
  },
}
