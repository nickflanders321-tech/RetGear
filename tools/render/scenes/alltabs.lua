-- Every tab of every section of the main window, one picture each (the full-review sweep):
--   [WP_WINDOW=820x600] [WP_TS=1.5] lua5.1 tools/harness/run.lua --shoot tools/render/scenes/alltabs.lua --out DIR --level 60 [--play --until-level 30]
--   python3 tools/render/render.py DIR
return function(T)
  local RG, G, W = T.RG, T.G, T.W
  local function env(k) return os.getenv(k) end
  if RG.db then RG.db.setupDone, RG.db.welcomed = true, true end
  local wiz = T.findText("Waypath+ Setup")
  while wiz and wiz:GetParent() and wiz:GetParent() ~= G.UIParent do wiz = wiz:GetParent() end
  if wiz then wiz:Hide() end
  RG.db.seenTips = RG.db.seenTips or {}; RG.db.seenTips.search, RG.db.seenTips.cards = true, true
  local ww, wh = (env("WP_WINDOW") or "1206x777"):match("^(%d+)x(%d+)$")
  RG.db.windowSize = { tonumber(ww), tonumber(wh) }
  RG.db.textSize = tonumber(env("WP_TS") or "1")
  T.slash("/wp"); T.step(1)
  local tabs = { "character", "chargains", "charguild", "chareveryone", "route", "dungeons", "raids", "flights", "misc",
    "gear", "bis", "tiers", "prof", "cards", "settings" }
  for _, tab in ipairs(tabs) do
    local ok, err = pcall(RG.ShowTab, tab)
    if not ok then io.stdout:write("tab " .. tab .. ": " .. tostring(err) .. "\n") end
    T.step(0.8)
    pcall(RG.RefreshUINow); T.step(0.4)
    T.shoot("tab-" .. tab)
  end
end
