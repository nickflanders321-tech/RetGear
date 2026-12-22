-- Kept slots (RG.KeptSlot, GearGoals.lua; RG.CompareFree, Core.lua): a slot where you wear a tier piece, or that the
-- set you're going for has a piece for, isn't offered "upgrades" that score a little higher. The user's screenshot of
-- 2026-12-21: wearing Tier 0 and Tier 0.5 in Upper Blackrock Spire, "Upgrades in Blackrock Spire" listed Funeral Cuffs
-- (+1) for Magister's Bindings: "I'm not going to replace it with a random piece of gear". Briarwood Reed, a trinket (no
-- tier has one), still counts.
local MAGISTER_BINDINGS, SORCERER_BINDINGS = 16683, 226929
local FUNERAL_CUFFS, BRIARWOOD_REED = 12626, 12930
local function listed(ups, id)
  for _, u in ipairs(ups or {}) do if u.id == id then return true end end
  return false
end
local function inUbrs(T)
  local G = T.G
  rawset(G, "IsInInstance", function() return true, "party" end)
  rawset(G, "GetInstanceInfo", function() return "Blackrock Spire", "party", 1, "Normal", 5, 0, false, 229, 5, nil end)
end

return {
  {
    name = "kept-slot-tier-worn",
    about = "a Mage wearing Magister's Bindings (Tier 0) gets no Funeral Cuffs: not on the dungeon's upgrades, no comparison on its tooltip, not on the Gear Guide; a trinket still counts (the user's screenshot of 2026-12-21)",
    race = "Orc", class = "MAGE", faction = "Horde", level = 60,
    run = function(T)
      local RG = T.RG
      T.give(MAGISTER_BINDINGS); T.equip(MAGISTER_BINDINGS)
      T.G.GetItemInfo(FUNERAL_CUFFS); T.G.GetItemInfo(BRIARWOOD_REED); T.step(0.5)
      local cuffs, reed = T.link(FUNERAL_CUFFS), T.link(BRIARWOOD_REED)
      local raw = RG.Compare(cuffs)
      T.ok(raw and raw > 0.5, "by stats alone the cuffs beat the bindings (" .. tostring(raw) .. ")")
      T.eq(RG.KeptSlot(9, cuffs), "your Tier 0 piece", "the wrist is kept")
      local d, _, _, _, why = RG.CompareFree(cuffs)
      T.eq(d, 0, "the cuffs gain nothing there")
      T.eq(why, "your Tier 0 piece", "and say why")
      T.eq(RG.KeptSlot(9, SORCERER_BINDINGS), nil, "Tier 0.5's bindings are never held back")
      local rd = RG.CompareFree(reed)
      T.ok(rd and rd > 0.5, "Briarwood Reed is still an upgrade (" .. tostring(rd) .. ")")
      -- in the dungeon
      inUbrs(T)
      RG.Touch(); T.step(0.5)
      local dn, ups = RG.DungeonUpgradesHere()
      T.ok(dn ~= nil, "in Blackrock Spire")
      T.ok(not listed(ups, FUNERAL_CUFFS), "Funeral Cuffs isn't on its upgrades")
      T.ok(listed(ups, BRIARWOOD_REED), "Briarwood Reed is")
      -- the tooltip
      local tip = T.G.GameTooltip
      tip:SetOwner(T.G.UIParent, "ANCHOR_NONE"); tip:SetHyperlink(cuffs); T.step(0.2)
      local text = table.concat(T.W.visibleTexts(tip), " | ")
      T.ok(not text:find("upgrade", 1, true), "the tooltip doesn't call it an upgrade (" .. text .. ")")
      T.ok(not text:find("keeps", 1, true) and not text:find("vs worn", 1, true) and not text:find("same as worn", 1, true), "and says nothing about it at all")
      tip:Hide()
      -- the Gear Guide
      local st = RG.GearStatus and RG.GearStatus()
      for _, e in ipairs(st and st.slots or {}) do
        if e.slot == 9 then T.ok(not (e.next and e.next.g and e.next.g.id == FUNERAL_CUFFS), "the Gear Guide doesn't send you for the cuffs") end
      end
    end,
  },
  {
    name = "kept-slot-goal",
    about = "going for Tier 0.5 with no tier piece on the wrist: the wrist is kept for Sorcerer's Bindings (the cuffs gain nothing, the set's own piece does); Upgrades now: the cuffs count again",
    race = "Orc", class = "MAGE", faction = "Horde", level = 60,
    run = function(T)
      local RG = T.RG
      T.G.GetItemInfo(FUNERAL_CUFFS); T.step(0.5)
      local cuffs = T.link(FUNERAL_CUFFS)
      T.eq(RG.KeptSlot(9, cuffs), nil, "Upgrades now, nothing worn: not kept")
      RG.SetGearGoal("tier:Tier 0.5"); T.step(0.5)
      T.eq(RG.KeptSlot(9, cuffs), "your Tier 0.5 set", "going for Tier 0.5, the wrist is kept")
      T.eq(RG.KeptSlot(9, SORCERER_BINDINGS), nil, "for the set's own piece")
      local d = RG.CompareFree(cuffs)
      T.eq(d, 0, "the cuffs gain nothing")
      RG.SetGearGoal("now"); T.step(0.5)
      T.eq(RG.KeptSlot(9, cuffs), nil, "back to Upgrades now: not kept")
    end,
  },
}
