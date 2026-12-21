-- The Ordered Guide's plan, shown (PlanView.lua): the tracker on the Barrens stop with the next dungeon's box and the
-- catch-up offer, a step's right-click menu, and Journey > Quests' ruler.
--   lua5.1 tools/harness/run.lua --race Scourge --class PRIEST --play --until-level 22 --shoot tools/render/scenes/plan.lua --out DIR
--   python3 tools/render/render.py DIR
return function(T, opts)
  local RG = T.RG
  -- (the bot plays to the level first: needs --play, which builds the simulated world)
  if opts.play and opts.until_level then require("play").run(T.W, require("world"), RG, { until_level = opts.until_level }) end
  if RG.db then RG.db.setupDone, RG.db.welcomed = true, true end
  local wiz = T.findText("Waypath+ Setup")
  while wiz and wiz:GetParent() and wiz:GetParent() ~= T.G.UIParent do wiz = wiz:GetParent() end
  if wiz then wiz:Hide() end
  T.step(2)
  RG.SetRouteMode("guide", true)
  RG.TRY.list, RG.TRY.dungeons = true, true   -- (the game's defaults; a scene's bot run can leave them off)
  RG.ListState()
  for i = 1, #(RG.ZONE_LIST or {}) do
    if RG.ZONE_LIST[i] == "The Barrens" and (RG.ZONE_LIST.level[i] or 0) >= 18 then RG.db.listAt = i break end
  end
  RG.db.listOff, RG.db.listHold = nil, nil
  RG.TryChanged()
  require("world").setPos(1413, 0.519, 0.303)
  T.step(1)
  -- (the upgrade toasts and the search's "New" note: closed, they cover the window)
  for _, text in ipairs({ "Upgrade!", "Upgrade!", "Upgrade!", "Upgrade!", "One search now finds" }) do
    local f = T.findText(text)
    while f and f:GetParent() and f:GetParent() ~= T.G.UIParent do f = f:GetParent() end
    if f then f:Hide() end
  end
  RG.MarkObjectiveDirty(); RG.Objective(true); RG.RefreshTracker(); T.step(3)
  T.shoot("tracker")
  -- (the menu opens at the mouse: put it by the step, as the game would)
  local wasCursor = T.G.GetCursorPosition
  rawset(T.G, "GetCursorPosition", function() return 1500, 520 end)
  for _, f in ipairs(T.W.frames()) do
    if f:IsVisible() and rawget(f, "_step") and f.onRightClick then f.onRightClick(); break end
  end
  rawset(T.G, "GetCursorPosition", wasCursor)
  T.step(0.5)
  T.shoot("menu")
  if T.G.WaypathMenu then T.G.WaypathMenu:Hide() end
  RG.ShowTab("route"); T.step(2)
  T.shoot("journey")
end
