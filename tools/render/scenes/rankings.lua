-- Character > Everyone and Character > Guild, the completion leaderboards, with made-up players:
--   lua5.1 tools/harness/run.lua --shoot tools/render/scenes/rankings.lua --out DIR --play --race Human --class PALADIN --level 60
return function(T)
  local RG, G = T.RG, T.G
  G.IsInGuild = function() return true end
  G.GetGuildInfo = function() return "Roadwardens" end
  G.UnitName = function() return "Aldric" end
  T.slash("/wp"); T.step(1)
  if G.WaypathSetup then G.WaypathSetup:Hide() end
  local now = G.time()
  local d = G.WaypathDB.compBoard or {}; G.WaypathDB.compBoard = d
  d.entries = d.entries or {}
  local players = {
    { "Brannoch", "WARRIOR", 60, 912, "Roadwardens" }, { "Mirelle", "MAGE", 60, 874, "Roadwardens" },
    { "Torvald Ashgrove", "PALADIN", 60, 861, "Moonbrook Mercs" }, { "Sylvanie", "PRIEST", 60, 833, "Roadwardens" },
    { "Kragnash", "HUNTER", 60, 790, "Ironvale" }, { "Dunnel", "ROGUE", 60, 764, "Roadwardens" },
    { "Ophelia Dray", "WARLOCK", 60, 741 }, { "Hobb", "DRUID", 58, 702, "Roadwardens" },
    { "Tamsin Reel", "SHAMAN", 60, 688, "Ironvale" }, { "Valdric", "ROGUE", 54, 640 },
    { "Pip Longstride", "HUNTER", 47, 566, "Roadwardens" }, { "Everard", "MAGE", 41, 502 },
    { "Nessa Vale", "PRIEST", 36, 431, "Roadwardens" }, { "Borrik", "WARRIOR", 29, 355 },
    { "Lissandre", "DRUID", 22, 270, "Roadwardens" }, { "Quill", "WARLOCK", 15, 188 },
  }
  for i, p in ipairs(players) do
    d.entries[p[1]:lower()] = { name = p[1], c = p[2], l = p[3], p = p[4], s = now - 3600, t = now - 600 - i * 40, g = p[5], v = 2 }
  end
  d.mine = d.mine or {}
  RG.db.shareCompletion = true
  if RG.CompBoard and RG.CompBoard.noteMine then pcall(RG.CompBoard.noteMine) end
  -- (a tip and a toast over the window: closed)
  local function clear()
    local got = T.findText("Got it")
    if got then T.click(got) end
    for _, txt in ipairs({ "Onyxia attunement", "100 points", "points" }) do
      local p = T.findText(txt)
      while p and p:GetParent() ~= G.UIParent do p = p:GetParent() end
      if p and p ~= G.WaypathFrame then p:Hide() end
    end
  end
  for _, which in ipairs({ "chareveryone", "charguild" }) do
    RG.ShowTab(which); T.step(1); for _ = 1, 3 do clear(); T.step(0.2) end
    T.shoot("rank-" .. which)
  end
end
