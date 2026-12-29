-- WoW Forever's Tier 0.5 (tools/gear/gen.py _t05_forever, RaidGear.lua, TierPage.lua, GearGoals.lua, UI.lua):
--   * the chain's quests give WoW Forever's pieces (the user's Sorcerer's Bindings is 226929, from An Earnest Proposition
--     84157; Classic's 22063 is no longer to be had), and the lists say so;
--   * a Tier 0 piece handed in for its Tier 0.5 piece is done: "Upgraded" on Tier Sets, counted, and the tracker going for
--     Tier 0 doesn't send you for it (the user's pick, 2026-12-04);
--   * a tier piece on Best in Slot has a blue "Tier 0.5" box ;
--   * Tier Sets' title: that piece's dot is green, and no set bonuses (2026-12-05).
-- The user plays Arcane, whose guide is built from the spec's own list (no Tier 0.5 there): the set was 0/8 with the
-- piece worn.
local BINDINGS, OLD_BINDINGS, MAGISTER_BINDINGS = 226929, 22063, 16683
local MAGISTER_GLOVES, MAGISTER_BELT = 16684, 16685
local GREENC = { 0.49, 0.788, 0.541 }   -- (TierPage.lua's green)
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function lines(T, key)
  local out = {}
  for _, f in ipairs(T.W.frames()) do
    local l = rawget(f, "line")
    if type(l) == "table" and f:IsVisible() and l.key == key then out[#out + 1] = f end
  end
  return out
end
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
    name = "tier0-title",
    about = "Tier Sets' title: Tier 0 and the set's name over the cards, a dot a piece (green for Magister's Bindings turned in for Sorcerer's too: it was brown, among the ones to get) and 3 of 8; no set bonuses, which lit for 3 with that piece counted though it doesn't count toward them (the user's screenshot of 2026-12-05)",
    race = "Orc", class = "MAGE", faction = "Horde", level = 60,
    run = function(T)
      local RG = T.RG
      local t0 = setOf(RG, "Tier 0")
      -- the game's tooltip of a Magister's piece lists the set's bonuses (the fake game's tooltips have none)
      local inSet = {}
      for _, id in ipairs(t0 and t0.ids or {}) do inSet[id] = true end
      T.ok(inSet[MAGISTER_GLOVES] and inSet[MAGISTER_BELT] and inSet[MAGISTER_BINDINGS], "Tier 0 is Magister's Regalia")
      local TI = T.W.apis.C_TooltipInfo
      local tip = TI.GetHyperlink
      TI.GetHyperlink = function(link)
        local r = tip(link)
        if r and inSet[r.id] then
          local l2 = {}
          for i, l in ipairs(r.lines or {}) do l2[i] = l end
          l2[#l2 + 1] = { leftText = "(3) Set: Increases damage and healing done by magical spells and effects by up to 18." }
          l2[#l2 + 1] = { leftText = "(8) Set: Restores 8 mana per 5 sec." }
          return { type = r.type, id = r.id, hyperlink = r.hyperlink, lines = l2 }
        end
        return r
      end
      arcaneWithBindings(T)
      for _, id in ipairs({ MAGISTER_GLOVES, MAGISTER_BELT }) do T.give(id); T.equip(id) end
      T.G.GetItemInfo(t0.ids[1]); T.step(0.5)
      T.ok(RG.SetBonuses(t0) ~= nil, "the game's tooltip lists the set's bonuses")
      RG.ShowTab("tiers"); RG.UIState.tierSet, RG.UIState.tierView, RG.UIState.tierOpen = 1, nil, nil; RG.RefreshUINow(); T.step(0.5)
      local title = lines(T, "tiertitle")[1]
      T.eq(title and title.line.title, "Magister's Regalia", "the title names the set")
      T.eq(title and title.line.sub, "Tier 0", "and its tier")
      T.eq(title and title.line.right, "3 of 8", "Gloves and Belt worn and the Bindings turned in")
      local function dots()
        local shown, green = 0, 0
        for _, p in ipairs(title and title.pips or {}) do
          if p:IsShown() then
            shown = shown + 1
            local r, g, b = p:GetVertexColor()
            if math.abs(r - GREENC[1]) < 0.01 and math.abs(g - GREENC[2]) < 0.01 and math.abs(b - GREENC[3]) < 0.01 then green = green + 1 end
          end
        end
        return shown, green
      end
      local shown, green = dots()
      T.eq(shown, 8, "a dot a piece")
      T.eq(green, 3, "three of them green, the turned-in Bindings' too")
      -- a piece in your bags is yours: green too (the user's ask, 2026-12-06: "it should still be marked green as long as
      -- we own the item")
      T.give(16687)   -- Magister's Leggings
      RG.RefreshUINow(); T.step(0.5)
      title = lines(T, "tiertitle")[1]
      shown, green = dots()
      T.eq(green, 4, "the Leggings in your bags: four green")
      local legs
      for _, l in ipairs(lines(T, "tierpiece")) do if l.line.itemID == 16687 then legs = l end end
      T.eq(legs and legs.line.right, "In your bags", "its tile says In your bags")
      local p = clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), "\n"))
      T.ok(not p:upper():find("SET BONUS", 1, true) and not p:find("Increases damage and healing", 1, true), "no set bonuses on the page")
      -- Tier 0.5's title, and its quest chain (under the tiles)
      RG.UIState.tierSet = 2; RG.RefreshUINow(); T.step(0.5)
      title = lines(T, "tiertitle")[1]
      T.eq(title and title.line.sub, "Tier 0.5", "Tier 0.5's title")
      T.ok(lines(T, "tierchain")[1] ~= nil, "with its quest chain under it")
      local errs = RG.db.errors
      T.eq(errs and errs[1] and tostring(errs[1].msg) or nil, nil, "no error")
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
    about = "Gear Sets: Sorcerer's Bindings has a blue Tier 0.5 box, and no BiS mark (the user, 2026-12-28)",
    race = "Orc", class = "MAGE", faction = "Horde", level = 60,
    run = function(T)
      local RG = T.RG
      arcaneWithBindings(T)
      T.eq(RG.TierOfItem(BINDINGS), "Tier 0.5", "its tier")
      RG.ShowTab("bis"); RG.UIState.bisSel = 9; RG.RefreshUINow(); T.step(0.5)
      T.ok(has(T, "Tier 0.5"), "the blue box")
      for _, t in ipairs(T.W.visibleTexts(T.W.G.WaypathFrame)) do
        local x = tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        T.ok(x ~= "BiS" and not x:find("  BiS", 1, true) and x ~= "Best in slot", "no BiS mark: " .. x)
      end
    end,
  },
}
