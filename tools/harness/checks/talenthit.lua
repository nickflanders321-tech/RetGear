-- Hit from talents: read from each ranked talent's own tooltip (the text of the rank you have) and counted in the gear screen's
-- hit chance and in every upgrade comparison, unless you set it by hand (/wp talenthit N).
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end

return {
  {
    name = "talent-hit",
    about = "talents that give hit (Precision, Surefooted...) count in the hit chance from the rank you have; traps, debuffs and unspent talents don't; a hand-set number wins until /wp talenthit auto",
    race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
    run = function(T)
      local RG, G, W = T.RG, T.W.G, T.W
      -- the pure reader first: the wording the game uses
      T.eq(RG.TalentHitFromLines({ "Precision", "Rank 2/3", "Increases your chance to hit with melee attacks and spells by 2%." }), 2, "melee and spells: 2%")
      T.eq(RG.TalentHitFromLines({ "Surefooted", "Rank 1/3", "Increases your hit chance by 3% and reduces the duration of movement impairing effects on you by 30%." }), 3, "hit chance: 3%")
      T.eq(RG.TalentHitFromLines({ "Shadow Focus", "Rank 5/5", "Improves your chance to hit with Shadow spells by 10%." }), 10, "a school's spells: 10%")
      T.eq(RG.TalentHitFromLines({ "Survival Tactics", "Rank 2/2", "Increases your chance to hit with your Trap and Feign Death abilities by 4%." }), 0, "a trap's hit isn't a stat")
      T.eq(RG.TalentHitFromLines({ "Insect Swarm", "Reduces the target's chance to hit by 2%." }), 0, "a debuff isn't yours")
      T.eq(RG.TalentHitFromLines({ "Precision", "Rank 1/3", "Increases your chance to hit with melee attacks and spells by 1%.", "", "Next rank:", "Increases your chance to hit with melee attacks and spells by 2%." }), 1, "the next rank isn't yours yet")
      -- then a character with talents: two with hit, a trap one, one with no points in it
      local talents = {
        { "Precision", 2, { "Precision", "Rank 2/3", "Increases your chance to hit with melee attacks and spells by 2%.", "", "Next rank:", "Increases your chance to hit with melee attacks and spells by 3%." } },
        { "Surefooted", 1, { "Surefooted", "Rank 1/3", "Increases your hit chance by 3% and reduces the duration of movement impairing effects on you by 30%." } },
        { "Survival Tactics", 2, { "Survival Tactics", "Rank 2/2", "Increases your chance to hit with your Trap and Feign Death abilities by 4%." } },
        { "Nature's Guidance", 0, { "Nature's Guidance", "Rank 0/3", "Increases your chance to hit with melee attacks and spells by 3%." } },
      }
      rawset(G, "GetNumTalentTabs", function() return 1 end)
      rawset(G, "GetNumTalents", function() return #talents end)
      rawset(G, "GetTalentInfo", function(tab, i) local t = talents[i]; return t[1], "Interface\\Icons\\INV_Misc_QuestionMark", 1, 1, t[2], 3 end)
      W.talentTooltip = function(tab, i) return talents[i][3] end
      RG.db.talentHit = 0
      -- (the event a talent change sends makes it read them again)
      W.fire("PLAYER_TALENT_UPDATE")
      T.eq(RG.TalentHit(), 5, "Precision at rank 2 and Surefooted at rank 1: 5% (the trap talent and the unspent one aren't counted)")
      local base = RG.CurrentHit()
      T.ok(base >= 5, "the hit chance includes it (" .. base .. "%)")
      -- the gear screen says where it comes from
      RG.ShowTab("gear"); T.step(1)
      local page = clean(table.concat(W.visibleTexts(G.WaypathFrame), "\n"))
      T.ok(page:find("5% from talents", 1, true), "the gear screen says '5% from talents'")
      -- set by hand: yours wins
      RG.db.talentHit = 3
      T.eq(RG.CurrentHit(), base - 2, "set by hand to 3%: that number counts instead")
      RG.db.talentHit = 0
      T.eq(RG.CurrentHit(), base, "back to reading your talents")
      -- a respec: the talent points move
      talents[1][2] = 3
      talents[1][3] = { "Precision", "Rank 3/3", "Increases your chance to hit with melee attacks and spells by 3%." }
      W.fire("PLAYER_TALENT_UPDATE")
      T.eq(RG.TalentHit(), 6, "a point more in Precision: 6%")
      talents[1][2] = 0; talents[2][2] = 0; W.fire("PLAYER_TALENT_UPDATE")
      T.eq(RG.TalentHit(), 0, "no hit talents: 0%")
      T.eq(#(W.errors or {}), 0, "no error")
    end,
  },
}
