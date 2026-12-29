-- Character completion (Completion.lua, CharPage.lua; the user's picks of 2026-12-05): five parts a fifth each (level,
-- dungeons Completed, professions as skill and recipes a point each, gear as tier pieces
-- alone (not Pre-Raid BiS since 2026-12-28), raids cleared once from the day they open), a rank from the whole and the Character section's page.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function page(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), "\n")) end
local function open(T, tab) T.RG.ShowTab(tab); T.step(1) end
local function noError(T, what) T.ok(not page(T):find("This page hit an error", 1, true), what .. " draws without an error") end
local function fresh(T) T.RG.CompletionForget(); if T.RG.Touch then T.RG.Touch() end end
local function onDate(T, d) rawset(T.G, "date", function() return d end); fresh(T) end

return {
  {
    name = "completion-parts",
    about = "six parts that each weigh a sixth: level, quests, dungeons, professions (skill and recipes), gear (tier pieces) and raids once one is open",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local realDate = rawget(T.G, "date")
      onDate(T, "2026-12-01")
      local c = RG.Completion()
      for _, k in ipairs({ "level", "quests", "dungeons", "profs", "gear", "raids" }) do T.ok(c.parts[k], "a part for " .. k) end
      T.eq(c.parts.level.lvl, 60, "level 60 of 60")
      T.ok(c.parts.level.frac == 1, "the level part is full at 60 (the harness has no skill lines)")
      T.eq(c.parts.dungeons.total, #RG.PrepDungeons(true), "every dungeon open to you counts")
      T.ok(not c.parts.raids.counted, "before the raids open, Raids is left out of the whole")
      T.ok((c.parts.raids.value or ""):find("Opens", 1, true), "and says when they open: " .. tostring(c.parts.raids.value))
      T.eq(c.counted, 5, "five parts make the whole before Dec 9")
      local sum = 0
      for _, k in ipairs({ "level", "quests", "dungeons", "profs", "gear" }) do sum = sum + c.parts[k].frac end
      T.ok(math.abs(c.frac - sum / 5) < 1e-9, "the whole is the five parts' mean")
      -- the raids open: three of them, none cleared
      onDate(T, "2026-12-10")
      c = RG.Completion()
      T.ok(c.parts.raids.counted and c.parts.raids.total == 3 and c.parts.raids.have == 0, "from Dec 9 the three raids count, none cleared")
      T.eq(c.counted, 6, "six parts make the whole")
      -- Onyxia down once: her lair is cleared (it has one boss), the others aren't
      RG.db.raidKills = { ["Onyxia's Lair"] = { Onyxia = true } }
      fresh(T)
      c = RG.Completion()
      T.eq(c.parts.raids.have, 1, "a raid with every boss down once is cleared")
      RG.db.raidKills = nil
      rawset(T.G, "date", realDate); fresh(T)
    end,
  },
  {
    name = "completion-skills",
    about = "the Level part counts each skill the class can have as a line like the level: a weapon not learned is 0 / 300, Riding to 150",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local G = T.G
      -- (a level 60 Orc Mage's skills window on WoW Forever, 2026-12-09: Riding and Comprehension sit under Secondary
      -- Skills, and the lines come from C_SkillInfo; the old GetNumSkillLines is nil there)
      local realN, realInfo, realSI = rawget(G, "GetNumSkillLines"), rawget(G, "GetSkillLineInfo"), rawget(G, "C_SkillInfo")
      local lines = {
        { "Secondary Skills", true }, { "Comprehension", false, 253, 300 }, { "Cooking", false, 300, 300 }, { "First Aid", false, 181, 225 },
        { "Fishing", false, 10, 75 }, { "Riding", false, 75, 75 },
        { "Weapon Skills", true }, { "Daggers", false, 119, 300 }, { "Defense", false, 295, 300 }, { "Staves", false, 109, 300 },
        { "Unarmed", false, 11, 300 }, { "Wands", false, 300, 300 },
        { "Languages", true }, { "Orcish", false, 300, 300 },
        { "Armor Proficiencies", true }, { "Cloth", false, 1, 1 },
      }
      local function check(how)
        RG.db.skillSeen = nil
        fresh(T)
        local p = RG.Completion().parts.level
        local by = {}
        for _, s in ipairs(p.skills or {}) do by[s.name] = s end
        T.eq(#(p.skills or {}), 8, how .. ": eight skills: Daggers, Staves, Swords, Wands, Unarmed, Defense, Riding, Comprehension")
        T.ok(by.Swords and not by.Swords.learned and by.Swords.rank == 0 and by.Swords.cap == 300, how .. ": Swords not learned yet: 0 / 300")
        T.ok(by.Riding and by.Riding.rank == 75 and by.Riding.cap == 150, how .. ": Riding 75 / 150")
        T.ok(by.Comprehension and by.Comprehension.cap == 300, how .. ": Comprehension counts")
        T.ok(not by.Cooking and not by["First Aid"] and not by.Fishing and not by.Orcish and not by.Cloth, how .. ": no professions, languages or armor")
        T.eq(p.total, 9, how .. ": the level and eight skills, a line each")
        local want = 1 + 119 / 300 + 109 / 300 + 0 + 1 + 11 / 300 + 295 / 300 + 75 / 150 + 253 / 300
        T.ok(math.abs(p.have - want) < 1e-9, how .. ": each skill's share (" .. tostring(p.have) .. ")")
        return p
      end
      -- WoW Forever: C_SkillInfo, a line as the old function's values
      rawset(G, "GetNumSkillLines", nil); rawset(G, "GetSkillLineInfo", nil)
      rawset(G, "C_SkillInfo", { GetNumSkillLines = function() return #lines end,
        GetSkillLineInfo = function(i) local l = lines[i]; return l[1], l[2], false, l[3], 0, 0, l[4] end })
      check("C_SkillInfo")
      -- ...or a line as a table
      rawset(G, "C_SkillInfo", { GetNumSkillLines = function() return #lines end,
        GetSkillLineInfo = function(i) local l = lines[i]; return { skillName = l[1], isHeader = l[2], skillRank = l[3], skillMaxRank = l[4] } end })
      check("C_SkillInfo tables")
      -- an older client: the globals
      rawset(G, "C_SkillInfo", nil)
      rawset(G, "GetNumSkillLines", function() return #lines end)
      rawset(G, "GetSkillLineInfo", function(i) local l = lines[i]; return l[1], l[2], false, l[3], 0, 0, l[4] end)
      check("globals")
      local learnSwords
      for _, g in ipairs(RG.CompletionGains()) do if g.kind == "skill" and g.skill == "Swords" then learnSwords = g end end
      T.ok(learnSwords and learnSwords.name == "Learn Swords" and learnSwords.gain > 0, "What adds the most: Learn Swords")
      -- a folded header hides its skills: the last read is kept
      lines = { { "Weapon Skills", true } }
      fresh(T)
      local p = RG.Completion().parts.level
      T.ok(#p.skills == 8 and p.skills[1].rank == 119, "a folded header keeps the skills read before")
      RG.db.charPart = "level"; open(T, "character")
      T.ok(page(T):find("Swords", 1, true) ~= nil and page(T):find("Comprehension", 1, true) ~= nil, "the Level tab lists Swords and Comprehension")
      noError(T, "the Level part with skills")
      rawset(G, "GetNumSkillLines", realN); rawset(G, "GetSkillLineInfo", realInfo); rawset(G, "C_SkillInfo", realSI)
      RG.db.skillSeen = nil; RG.db.charPart = nil
      fresh(T)
    end,
  },
  {
    name = "completion-professions",
    about = "professions count a point a skill point and a point a recipe known, for your two main ones and Cooking, Fishing and First Aid",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      fresh(T)
      local p = RG.Completion().parts.profs
      T.eq(#p.list, 5, "five professions count (two main, three secondary)")
      T.eq(p.skillMax, 1500, "each to 300")
      local total = 0
      for _, e in ipairs(p.list) do
        local n = 0
        for _, r in pairs(RG.RECIPES) do if e.name and r.p == e.name then n = n + 1 end end
        T.eq(e.recTotal, n, (e.name or "an unpicked main one") .. ": every recipe of it in the data")
        total = total + n
      end
      T.eq(p.total, 1500 + total, "the whole is the skill and every recipe")
      -- two Cooking recipes seen in the profession window (and one of another profession, which doesn't count here)
      local cook = {}
      for name, r in pairs(RG.RECIPES) do if r.p == "Cooking" and #cook < 2 then cook[#cook + 1] = name end end
      local other
      for name, r in pairs(RG.RECIPES) do if r.p == "Engineering" then other = name break end end
      -- (one kept with the profession it was read under, one without: WoW Forever's client gives the reader no profession
      -- name, and its entries have only the colour; the user's saved variables, 2026-12-05)
      RG.db.recipeCol = { [cook[1]] = { c = "easy", at = 1, p = "Cooking" }, [cook[2]] = { c = "trivial" }, [other] = { c = "easy" } }
      fresh(T)
      p = RG.Completion().parts.profs
      local ck
      for _, e in ipairs(p.list) do if e.name == "Cooking" then ck = e end end
      T.ok(ck and ck.rec == 2 and ck.read, "Cooking: the two recipes known count, with or without the profession kept")
      T.eq(p.rec, 2, "and nothing else does")
      -- a profession window read: the count follows without anything else changing
      local cached = RG.Completion()
      local more
      for name, r in pairs(RG.RECIPES) do if r.p == "Cooking" and name ~= cook[1] and name ~= cook[2] then more = name break end end
      RG.db.recipeCol[more] = { c = "easy" }
      T.W.fire("TRADE_SKILL_SHOW"); T.step(2)
      T.ok(RG.Completion() ~= cached and RG.Completion().parts.profs.rec == 3, "opening a profession window counts again (" .. RG.Completion().parts.profs.rec .. ")")
      RG.db.recipeCol = nil; fresh(T)
    end,
  },
  {
    name = "completion-gear-tier-only",
    about = "gear counts the pieces of Tier 0, 0.5 and 1 you have and no Pre-Raid BiS (the user, 2026-12-28: best in slot is debatable)",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      fresh(T)
      local g = RG.Completion().parts.gear
      local tiers, total, inTier, wrist = {}, 0, {}, nil
      for _, s in ipairs(g.sets) do
        tiers[#tiers + 1] = s.tier; total = total + s.total
        for _, sl in ipairs(s.slots) do inTier[sl.id] = true; if sl.inv == 9 then wrist = wrist or sl.id end end
      end
      T.eq(table.concat(tiers, ", "), "Tier 0, Tier 0.5, Tier 1", "the Mage's sets")
      T.eq(g.total, total, "the gear part is the tier pieces alone")
      -- a best-in-slot piece that's in no tier set adds nothing
      local other
      for _, inv in ipairs({ 2, 11, 13, 15 }) do
        local id = RG.BisTarget(inv)
        if id and not inTier[id] then other = other or id end
      end
      T.ok(other, "a best-in-slot piece outside the tier sets to try (" .. tostring(other) .. ")")
      local before = g.have
      T.give(other); T.step(1); fresh(T)
      T.eq(RG.Completion().parts.gear.have, before, "owned, it doesn't count")
      T.give(wrist); T.equip(wrist); T.step(1)
      if RG.ClearScoreCache then RG.ClearScoreCache() end
      fresh(T)
      T.eq(RG.Completion().parts.gear.have, before + 1, "a tier piece counts once")
      for _, e in ipairs(RG.CompletionGains()) do
        if e.kind == "item" then T.ok(e.tier and inTier[e.id], "what adds the most: only tier pieces (" .. tostring(e.sub) .. ")") end
      end
      local gains = RG.CompletionGains()
      T.ok(#gains > 0 and gains[1].gain >= gains[#gains].gain, "what adds the most is sorted, the most first")
    end,
  },
  {
    name = "completion-page",
    about = "Character > Overview: the banner, the six parts as tabs, and under them only the picked part's content (the user's ask of 2026-12-06); What adds the most on a tab of its own",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      RG.db.charPart = nil
      open(T, "character")
      local txt = page(T)
      local c = RG.Completion()
      T.ok(txt:find(c.rank.name, 1, true), "the rank is on the page: " .. c.rank.name)
      for _, w in ipairs({ "Level", "Quests", "Dungeons", "Professions", "Gear", "Raids" }) do
        T.ok(txt:lower():find(w:lower(), 1, true), "the page has " .. w)
      end
      local _, said = txt:lower():gsub("what adds the most", "")
      T.eq(said, 1, "What adds the most is on the Overview page only as its tab")
      noError(T, "the Character page")
      -- at first the first part that isn't complete is picked (not Level: it's full at 60)
      local first = RG.CharPage.picked(c)
      T.ok(first ~= "level", "at first a part with something left to do is picked: " .. tostring(first))
      -- each part: its own content, and none of the others'
      local want = {
        level = { "Level 60 of 60", "Max level" },
        quests = { "done" },
        dungeons = { "completed" },
        profs = { "Skill", "Recipes" },
        gear = { "Tier 0", "Tier 0.5", "Tier 1" },
        raids = { "Raids" },
      }
      for _, key in ipairs({ "level", "quests", "dungeons", "profs", "gear", "raids" }) do
        RG.db.charPart = key
        -- (drawn twice: a row's second drawing reuses what its first made, and the Level tab's broke on that once)
        RG.RefreshUINow(); T.step(0.5); RG.RefreshUINow(); T.step(0.5)
        txt = page(T)
        for _, w in ipairs(want[key]) do T.ok(txt:lower():find(w:lower(), 1, true), key .. " picked: the page has " .. w) end
        T.ok(not txt:find("Pre-Raid BiS", 1, true), key .. " picked: no Pre-Raid BiS on the page")
        if key ~= "profs" then T.ok(not txt:find("Recipes", 1, true), key .. " picked: no professions under it") end
        noError(T, "the Character page with " .. key .. " picked")
      end
      -- (raids are pictures like the dungeons, lit or grey, with no words under them: the user's ask, 2026-12-05)
      -- (once the raids open, the banner's Next place to go can be a raid, "0 of 8 bosses down", on every tab: only
      -- words the Raids tab adds to what the Level tab shows count against it)
      local function count(s, w) local _, n = s:gsub(w:gsub("%p", "%%%0"), ""); return n end
      RG.db.charPart = "level"; RG.RefreshUINow(); T.step(0.5)
      local base = page(T)
      RG.db.charPart = "raids"; RG.RefreshUINow(); T.step(0.5)
      txt = page(T)
      local extra = {}
      for _, w in ipairs({ "bosses", "Onyxia's Lair", "The Barrow Deeps", "Hyjal Summit" }) do
        if count(txt, w) > count(base, w) then extra[#extra + 1] = w end
      end
      T.eq(table.concat(extra, ", "), "", "Raids: pictures only, no words under them")
      -- the pick is the character's own, and stays
      T.eq(RG.db.charPart, "raids", "the part picked is remembered")
      RG.db.charPart = nil
      -- What adds the most is a tab of its own (the user's ask, 2026-12-05)
      local gains = RG.CompletionGains(30)
      open(T, "chargains")
      txt = page(T)
      T.ok(txt:lower():find("what adds the most", 1, true), "What Adds the Most has its own tab")
      T.ok(gains[1] and txt:find(gains[1].name, 1, true), "with the thing that adds the most first: " .. tostring(gains[1] and gains[1].name))
      noError(T, "the What Adds the Most tab")
    end,
  },
  {
    name = "completion-quests",
    about = "Quests: every quest you could do, a point each, by zone; handing one in counts it; a zone with quests left is on What adds the most",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      fresh(T)
      local q = RG.Completion().parts.quests
      T.ok(q.counted and q.total > 1500, "an Orc Mage has well over a thousand quests to count: " .. tostring(q.total))
      T.ok(q.zones and #q.zones >= 20, "in twenty zones or more: " .. tostring(q.zones and #q.zones))
      local sum = 0
      for _, z in ipairs(q.zones) do sum = sum + z.total end
      T.ok(sum <= q.total, "the zones' quests are among the whole's")
      local inOrder = true
      for i = 2, #q.zones do if q.zones[i].level < q.zones[i - 1].level then inOrder = false end end
      T.ok(inOrder, "the zones are in the order you level through them")
      -- a quest handed in counts
      local zone = q.zones[1]
      local pick
      for id, d in pairs(RG.QDATA) do
        local m = (d.s and d.s[1]) or (d.e and d.e[1])
        if m == zone.map and d.s and not (d.ho or d.sk or d.x or d.pg or d.ps or d.si or d.bi or d.nx or d.mx or d.pa or d.sw) and RG.QuestForMe(d)
          and not RG.QuestDone(id) and not RG.QuestBlocked(id, d, nil, nil, true) then pick = id; break end
      end
      T.ok(pick, "a quest of " .. zone.name .. " to hand in")
      local before, zb = q.have, zone.have
      if pick then T.ok(T.complete(pick) ~= false, "handed in"); T.step(1) end
      fresh(T)
      q = RG.Completion().parts.quests
      T.eq(q.have, before + 1, "handing it in counts it")
      local z2
      for _, z in ipairs(q.zones) do if z.map == zone.map then z2 = z end end
      T.eq(z2 and z2.have, zb + 1, "in its zone too")
      -- What adds the most has zones with quests left
      local found
      for _, g in ipairs(RG.CompletionGains()) do if g.kind == "zone" then found = g break end end
      T.ok(found and found.sub:find("left of", 1, true), "a zone with quests left is on What adds the most: " .. tostring(found and found.name))
      -- the Quests tab draws its zones, and a click on one is Zone Quests there
      RG.db.charPart = "quests"
      open(T, "character")
      noError(T, "the Quests part")
      RG.db.charPart = nil
    end,
  },
}
