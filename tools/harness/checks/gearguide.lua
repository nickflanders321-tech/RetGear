-- Gear > Gear Guide (UI.lua): a click on a piece shows it in the panel at once (where it comes from is the panel's
-- Where to Get It), and the 2nd spec's list is slot by slot like the main spec's, its gains over the 2nd spec's set.
-- The stat weights are in Settings, Gear, not on the gear pages. (The user's report and calls of 2026-12-04.)
local BRUTE_HAMMER = 15464   -- a two-hander in your bags
local IRON_HELM = 7915       -- a helm in your bags

local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function page(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), "\n")) end
local function panel(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame.show), "\n")) end
local function panelTitle(T) return clean(T.W.G.WaypathFrame.show.title:GetText()) end
-- a visible button whose words read text
local function button(T, text)
  for _, c in ipairs(T.W.frames()) do
    local t = rawget(c, "t")
    if c:IsVisible() and type(t) == "table" and t.GetText and clean(t:GetText()):upper() == text:upper() and c:GetScript("OnClick") then return c end
  end
end
-- the list's pieces, each with its name (the BiS mark cut off)
local function itemRows(T)
  local out = {}
  for _, f in ipairs(T.W.frames()) do
    local title = rawget(f, "title")
    if f:IsVisible() and rawget(f, "kind") == "item" and rawget(f, "itemID") and rawget(f, "onClick") and title then
      out[#out + 1] = { f = f, name = (clean(title:GetText()):gsub("%s+BiS$", "")) }
    end
  end
  return out
end
local function lit(f) local g = rawget(f, "glowTex"); return g ~= nil and g:IsShown() end
local function click(T, f) local fn = f and f:GetScript("OnClick"); if fn then fn(f, "LeftButton") end end
local function firstError(T) local e = T.RG.db.errors and T.RG.db.errors[1]; return e and tostring(e.msg) or nil end

return {
  {
    name = "gear-guide-click",
    about = "Gear Guide: the panel opens on the first piece; a click on another shows it in the panel at once and lights its row, with no pop-up (the panel's Where to Get It opens that); no Tune Weights button: the stat weights are in Settings, Gear, whose Edit opens them",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      local RG, G = T.RG, T.W.G
      T.give(BRUTE_HAMMER); T.give(IRON_HELM); T.step(1)
      local hammer = { id = BRUTE_HAMMER, link = T.link(BRUTE_HAMMER), slot = "2H", lvl = 30, how = "Bags", src = "In your bags", zone = "", live = "bags" }
      local helm = { id = IRON_HELM, link = T.link(IRON_HELM), slot = "Head", lvl = 30, how = "Bags", src = "In your bags", zone = "", live = "bags" }
      -- (a known answer: the hammer +120, the helm +25, nothing the tracker picks first)
      local gc, gd, gs = RG.GearCandidates, RG.GuideDelta, RG.GearStatus
      RG.GearCandidates = function() return { hammer, helm }, 0 end
      RG.GuideDelta = function(g) return (g == hammer and 120) or (g == helm and 25) or nil end
      RG.GearStatus = function() return { slots = {}, atBest = 0, total = 0 } end
      local s = RG.UIState
      s.guideSel, s.gearSpec2 = nil, nil
      RG.ShowTab("guide"); RG.RefreshUINow(); T.step(0.5)
      local hName, mName = clean((RG.ItemInfo(BRUTE_HAMMER))), clean((RG.ItemInfo(IRON_HELM)))
      T.eq(panelTitle(T), hName, "the panel opens on the first piece")
      local helmRow
      for _, r in ipairs(itemRows(T)) do if r.name == mName then helmRow = r.f end end
      if T.ok(helmRow, "a row for the helm") then
        T.ok(not lit(helmRow), "not lit before it's picked")
        click(T, helmRow)
        T.eq(s.guideSel, "Head:" .. IRON_HELM, "a click picks the helm")
        T.eq(panelTitle(T), mName, "and the panel shows it straight away")
        T.ok(not (G.WaypathSourceFrame and G.WaypathSourceFrame:IsShown()), "with no pop-up")
        T.step(0.5)
        T.ok(lit(helmRow), "its row is the lit one")
      end
      T.eq(button(T, "Tune Weights"), nil, "no Tune Weights in the panel")
      local where = button(T, "Where to Get It")
      if T.ok(where, "Where to Get It is in the panel") then
        click(T, where); T.step(0.5)
        T.ok(G.WaypathSourceFrame and G.WaypathSourceFrame:IsShown(), "and opens where it comes from")
        if G.WaypathSourceFrame then G.WaypathSourceFrame:Hide() end
      end
      -- the stat weights: Settings, Gear
      RG.db.settingsCat = "gear"; RG.ShowTab("settings"); T.step(0.5)
      T.ok(page(T):find("Stat weights", 1, true), "Settings, Gear has the stat weights")
      local edit = button(T, "Edit")
      if T.ok(edit, "with an Edit button") then
        click(T, edit); T.step(0.5)
        T.ok(G.WaypathWeightEditor and G.WaypathWeightEditor:IsShown(), "which opens the weight editor")
        if G.WaypathWeightEditor then G.WaypathWeightEditor:Hide() end
      end
      RG.db.settingsCat = nil
      RG.GearCandidates, RG.GuideDelta, RG.GearStatus = gc, gd, gs
      s.guideSel = nil
      T.eq(firstError(T), nil, "no error")
    end,
  },
  {
    name = "gear-guide-2nd-spec",
    about = "a Mage levelling Arcane with a Frost set: Frost scores with the class's weights (it has none of its own; every Frost piece scored 0); the Gear Guide's Frost switch lists slot by slot what beats the Frost set, no piece the game can't load, and a click shows a piece in the panel with its gain over the set; What I Wear's Frost switch has Sim me and no line over the sheet",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local s = RG.UIState
      RG.SetMainSpec("arcane"); RG.SetSecondSpec("frost"); T.step(0.5)
      local frost = RG.SecondSpecActive()
      if not T.ok(frost and frost.key == "frost", "Frost is the 2nd spec") then return end
      local w = RG.SpecWeights(frost)
      T.ok(w and next(w) ~= nil, "Frost has stat weights (the class's) when you level as Arcane")
      local scored
      for _, g in ipairs(RG.SpecGuide(frost)) do
        local link = T.link(g.id)
        if link then scored = RG.SpecScore(link, frost); break end
      end
      T.ok(scored and scored > 0, "the first piece on the Frost list scores for Frost (" .. tostring(scored) .. ")")
      s.gearSpec2, s.guideSel = true, nil
      RG.ShowTab("guide"); RG.RefreshUINow(); T.step(1)
      local p = page(T)
      T.ok(not p:find("Levels %d+%-%d+") and not p:find("Show the list for every level", 1, true), "slot by slot, not level by level")
      T.ok(not p:find("Loading item", 1, true), "no piece the game can't load")
      local rows = itemRows(T)
      T.ok(#rows > 0 and p:find("your Frost set", 1, true), "upgrades over the Frost set, each slot saying what the set has there (" .. #rows .. " pieces)")
      local other
      for _, r in ipairs(rows) do if r.name ~= panelTitle(T) then other = r end end
      if T.ok(other, "more than one piece to pick from") then
        click(T, other.f)
        T.eq(panelTitle(T), other.name, "a click shows the piece in the panel")
        local pt = panel(T)
        T.ok(pt:find("%+%d") and not pt:find("+-", 1, true), "with its gain over the Frost set (" .. pt:gsub("\n", " | ") .. ")")
      end
      -- What I Wear on Frost
      RG.ShowTab("gear"); RG.RefreshUINow(); T.step(0.5)
      p = page(T)
      T.ok(button(T, "Sim me") ~= nil, "What I Wear's Frost switch has Sim me")
      T.ok(not p:find("Your Frost set", 1, true) and not p:find("never sold", 1, true), "and no line over the sheet")
      s.gearSpec2, s.guideSel = nil, nil
      T.eq(firstError(T), nil, "no error")
    end,
  },
}
