-- WoW Forever's Tier 0.5 (tools/gear/gen.py _t05_forever, RaidGear.lua, TierPage.lua, GearGoals.lua, UI.lua):
--   * the chain's quests give WoW Forever's pieces (the user's Sorcerer's Bindings is 226929, from An Earnest Proposition
--     84157; Classic's 22063 is no longer to be had), and the lists say so;
--   * a Tier 0 piece handed in for its Tier 0.5 piece is done: "Upgraded" on Tier Sets, counted, and the tracker going for
--     Tier 0 doesn't send you for it (the user's pick, 2026-12-04);
--   * a tier piece on Best in Slot has a blue "Tier 0.5" box beside the gold BiS one.
-- The user plays Arcane, whose guide is built from the spec's own list (no Tier 0.5 there): the set was 0/8 with the
-- piece worn.
local BINDINGS, OLD_BINDINGS, MAGISTER_BINDINGS = 226929, 22063, 16683
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function chip(T, label)
  for _, f in ipairs(T.W.frames()) do
    local l = rawget(f, "label")
    if type(l) == "string" and l:sub(1, #label) == label and f:IsVisible() then return f, l end
  end
end
local function has(T, text)
  for _, t in ipairs(T.W.visibleTexts(T.W.G.WaypathFrame)) do if clean(t) == text then return true end end
  return false
end
local function setOf(RG, tier)
  for _, s in ipairs(RG.TierList()) do if s.tier == tier then return s end end
end
local function arcaneWithBindings(T)
  local RG = T.RG
  RG.SetMainSpec("arcane"); T.step(0.5)
  T.give(BINDINGS); T.equip(BINDINGS)
end

return {
  {
    name = "tier05-forever-pieces",
    about = "Tier 0.5 is WoW Forever's pieces, from its own quests: Sorcerer's Bindings 226929 from An Earnest Proposition 84157 (Orgrimmar), never Classic's 22063",
    race = "Orc", class = "MAGE", faction = "Horde", level = 60,
    run = function(T)
      local RG = T.RG
      local s = setOf(RG, "Tier 0.5")
      local ids = {}
      for _, id in ipairs(s and s.ids or {}) do ids[id] = true end
      T.ok(ids[BINDINGS], "the set has 226929")
      T.ok(not ids[OLD_BINDINGS], "and not Classic's 22063")
      local e = RG.TierSource(BINDINGS)
      T.eq(e and e.q, 84157, "its quest is WoW Forever's An Earnest Proposition")
      T.ok(e and e.src and e.src:find("Mokvar", 1, true), "from Mokvar")
      local old = false
      for _, g in ipairs((RG.CLASS_GEAR or {}).MAGE or {}) do if g.id == OLD_BINDINGS then old = true end end
      T.ok(not old, "Classic's piece is on no list")
    end,
  },
  {
    name = "tier0-upgraded",
    about = "an Arcane Mage wearing Sorcerer's Bindings has Tier 0.5 1/8, and Magister's Bindings counts as done on Tier 0 (Upgraded)",
    race = "Orc", class = "MAGE", faction = "Horde", level = 60,
    run = function(T)
      local RG = T.RG
      arcaneWithBindings(T)
      T.eq(RG.TierPieceState(MAGISTER_BINDINGS), "upgraded", "Magister's Bindings is upgraded")
      T.eq(RG.TierUpgradedTo(MAGISTER_BINDINGS), BINDINGS, "to Sorcerer's Bindings")
      T.eq(RG.TierProgress(setOf(RG, "Tier 0")).have, 1, "Tier 0 counts it")
      RG.ShowTab("tiers"); RG.UIState.tierSet, RG.UIState.tierOpen = nil, nil; RG.RefreshUINow(); T.step(0.5)
      local _, l5 = chip(T, "Tier 0.5  ")
      local _, l0 = chip(T, "Tier 0  ")
      T.eq(l5, "Tier 0.5  1/8", "the Tier 0.5 tab")
      T.eq(l0, "Tier 0  1/8", "the Tier 0 tab")
      local info = RG.GearGoalInfo("tier:Tier 0")
      local t = info.targets[9]
      T.eq(t and t.have, "worn", "going for Tier 0, the wrist is done")
      RG.UIState.tierSet, RG.UIState.tierOpen = 1, MAGISTER_BINDINGS; RG.RefreshUINow(); T.step(0.5)
      T.ok(has(T, "Turned in for Sorcerer's Bindings (Tier 0.5)"), "the panel says what it was turned in for")
    end,
  },
  {
    name = "item-data-redraw-once",
    about = "the main window redraws once for an item's data, not every time the game loads it again (the Best in Slot page kept flashing, the user's recording of 2026-12-04)",
    race = "Orc", class = "MAGE", faction = "Horde", level = 60,
    run = function(T)
      local RG = T.RG
      RG.ShowTab("bis"); RG.RefreshUINow(); T.step(1)
      local n, real = 0, RG.RefreshUI
      RG.RefreshUI = function(...) n = n + 1; return real(...) end
      for _ = 1, 5 do T.W.fire("GET_ITEM_INFO_RECEIVED", 22403, true); T.step(1) end
      T.ok(n <= 1, "one redraw for five arrivals of the same item (got " .. n .. ")")
      n = 0
      T.W.fire("GET_ITEM_INFO_RECEIVED", 99999, false); T.step(1)
      T.eq(n, 0, "none for an item that failed to load")
      RG.RefreshUI = real
    end,
  },
  {
    name = "bis-tier-tag",
    about = "Best in Slot: Sorcerer's Bindings has a blue Tier 0.5 box beside the gold BiS one",
    race = "Orc", class = "MAGE", faction = "Horde", level = 60,
    run = function(T)
      local RG = T.RG
      arcaneWithBindings(T)
      T.eq(RG.TierOfItem(BINDINGS), "Tier 0.5", "its tier")
      RG.ShowTab("bis"); RG.UIState.bisSel = 9; RG.RefreshUINow(); T.step(0.5)
      T.ok(has(T, "BiS"), "the gold box")
      T.ok(has(T, "Tier 0.5"), "and the blue one")
    end,
  },
}
