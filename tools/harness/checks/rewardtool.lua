-- A quest that offers professions' tools (Skinning Knife, Mining Pick...): the picker never takes the tool of a
-- profession you don't have (the user's report of 2026-12-13: a Skinner got the Mining Pick).
local KNIFE, PICK = 7005, 2901
return {
  {
    name = "reward-picker-tool-of-your-profession",
    about = "quest reward choice between professions' tools: the one for your profession is picked, a tool for a profession you don't have is never picked or marked, and with neither profession it's left to you",
    race = "Orc", class = "WARRIOR", level = 5,
    run = function(T)
      local RG, G = T.RG, T.G
      local offered = { KNIFE, PICK }
      G.GetNumQuestChoices = function() return #offered end
      G.GetQuestItemLink = function(kind, i) return kind == "choice" and offered[i] and ("|cffffffff|Hitem:" .. offered[i] .. "::::::::5:::::::|h[tool]|h|r") or nil end
      G.GetQuestItemInfo = function() return "tool", 134400, 1, 1, true end
      RG.ItemInfo = function() return "tool", nil, 1, nil, 1, nil, nil, nil, nil, nil, (G.__sell or 50) end
      RG.EquipLoc = function() return "INVTYPE_2HWEAPON" end
      RG.Compare = function() return 40 end   -- (as if it were a big weapon upgrade)
      RG.Professions = function() return { Skinning = { rank = 1, max = 75 } } end
      local r = RG.ScoreRewards()
      T.eq(r.toolI, 1, "a Skinner is offered the Skinning Knife and the Mining Pick: the knife")
      T.eq(r.upI, nil, "neither tool counts as a weapon upgrade")
      T.eq(r.goldI, nil, "neither tool counts as the one that sells best")
      RG.Professions = function() return { Mining = { rank = 1, max = 75 } } end
      T.eq(RG.ScoreRewards().toolI, 2, "a Miner gets the pick")
      RG.Professions = function() return {} end
      local n = RG.ScoreRewards()
      T.eq(n.toolI, nil, "with neither profession nothing is picked for you")
      T.eq(n.upI, nil, "...and no weapon upgrade")
      RG.Professions = function() return { Skinning = { rank = 1, max = 75 }, Mining = { rank = 1, max = 75 } } end
      T.eq(RG.ScoreRewards().toolI, nil, "with both professions it's your call")
    end,
  },
}
