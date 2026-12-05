-- Character completion (Completion.lua, CharPage.lua; the user's picks of 2026-12-05): five parts a fifth each (level,
-- dungeons Completed, professions as skill and recipes a point each, gear as Pre-Raid BiS and tier pieces with a piece
-- in both counted twice, raids cleared once from the day they open), a rank from the whole, the Character section's page
-- and the block over the satchel.
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function page(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), "\n")) end
local function open(T, tab) T.RG.ShowTab(tab); T.step(1) end
local function noError(T, what) T.ok(not page(T):find("This page hit an error", 1, true), what .. " draws without an error") end
local function fresh(T) T.RG.CompletionForget(); if T.RG.Touch then T.RG.Touch() end end
local function onDate(T, d) rawset(T.G, "date", function() return d end); fresh(T) end

return {
  {
    name = "completion-parts",
    about = "five parts that each weigh a fifth: level, dungeons, professions (skill and recipes), gear (BiS and tier) and raids once one is open",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local realDate = rawget(T.G, "date")
      onDate(T, "2026-12-01")
      local c = RG.Completion()
      for _, k in ipairs({ "level", "dungeons", "profs", "gear", "raids" }) do T.ok(c.parts[k], "a part for " .. k) end
      T.eq(c.parts.level.have, 60, "level 60 of 60")
      T.ok(c.parts.level.frac == 1, "the level part is full at 60")
      T.eq(c.parts.dungeons.total, #RG.PrepDungeons(true), "every dungeon open to you counts")
      T.ok(not c.parts.raids.counted, "before the raids open, Raids is left out of the whole")
      T.ok((c.parts.raids.value or ""):find("Opens", 1, true), "and says when they open: " .. tostring(c.parts.raids.value))
      T.eq(c.counted, 4, "four parts make the whole before Dec 9")
      local sum = 0
      for _, k in ipairs({ "level", "dungeons", "profs", "gear" }) do sum = sum + c.parts[k].frac end
      T.ok(math.abs(c.frac - sum / 4) < 1e-9, "the whole is the four parts' mean")
      -- the raids open: three of them, none cleared
      onDate(T, "2026-12-10")
      c = RG.Completion()
      T.ok(c.parts.raids.counted and c.parts.raids.total == 3 and c.parts.raids.have == 0, "from Dec 9 the three raids count, none cleared")
      T.eq(c.counted, 5, "five parts make the whole")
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
    name = "completion-gear-counts-twice",
    about = "gear counts Pre-Raid BiS owned and every tier piece you have; a piece in both (Sorcerer's Bindings) counts twice",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      fresh(T)
      local g = RG.Completion().parts.gear
      T.ok(#g.bis > 0 and #g.sets >= 2, "Pre-Raid BiS and the Mage's tier sets (" .. #g.bis .. " slots, " .. #g.sets .. " sets)")
      T.eq(g.total, #g.bis + g.tierTotal, "the gear part is BiS slots and tier pieces")
      local wrist
      for _, b in ipairs(g.bis) do if b.inv == 9 then wrist = b.id end end
      local inTier = false
      for _, s in ipairs(g.sets) do for _, sl in ipairs(s.slots) do if sl.id == wrist then inTier = true end end end
      T.ok(wrist and inTier, "the BiS wrist is a tier piece too (" .. tostring(wrist) .. ")")
      local before = g.have
      T.give(wrist); T.equip(wrist); T.step(1)
      if RG.ClearScoreCache then RG.ClearScoreCache() end
      fresh(T)
      g = RG.Completion().parts.gear
      T.ok(g.have >= before + 2, "worn, it counts in both (" .. before .. " to " .. g.have .. ")")
      local gains = RG.CompletionGains()
      T.ok(#gains > 0 and gains[1].gain >= gains[#gains].gain, "what adds the most is sorted, the most first")
    end,
  },
  {
    name = "completion-page-and-block",
    about = "the Character section's page draws (banner, parts, gear, what adds the most) and the block over the satchel shows your rank and opens it",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      open(T, "character")
      local txt = page(T)
      local c = RG.Completion()
      T.ok(txt:find(c.rank.name, 1, true), "the rank is on the page: " .. c.rank.name)
      for _, w in ipairs({ "Level", "Dungeons", "Professions", "Gear", "Raids", "Pre-Raid BiS", "What adds the most" }) do
        T.ok(txt:lower():find(w:lower(), 1, true), "the page has " .. w)
      end
      noError(T, "the Character page")
      -- the groups folded at first open and draw
      for _, key in ipairs({ "profs", "dungeons", "raids" }) do
        RG.db.charFold = RG.db.charFold or {}
        RG.db.charFold[key] = false
      end
      RG.RefreshUINow(); T.step(0.5)
      txt = page(T)
      T.ok(txt:find("Skill", 1, true) and txt:find("Recipes", 1, true), "Professions open: skill and recipes a profession")
      T.ok(txt:find("Onyxia's Lair", 1, true), "Raids open: a tile a raid")
      noError(T, "the Character page with every group open")
      -- the block: rank and percent, a line a part, a click opens the page
      open(T, "route")
      local f = T.W.G.WaypathFrame
      f:SetSize(1206, 777); RG.UIRelayout(); RG.RefreshUINow(); T.step(0.5)
      local blk = f.side.charBlock
      T.ok(blk and blk:IsShown(), "the block stands over the satchel")
      T.eq(blk and blk.head.rank:GetText(), c.rank.name, "it says your rank")
      local rows = 0
      for _, r in ipairs(blk and blk.rows or {}) do if r:IsShown() then rows = rows + 1 end end
      T.eq(rows, 5, "a line for each part")
      local fn = blk.head:GetScript("OnClick"); if fn then fn(blk.head, "LeftButton") end
      T.step(1)
      T.eq(RG.UIState.tab, "character", "a click on it opens the Character page")
      T.ok(blk.head.bg:IsShown(), "where it shows as the page you're on")
    end,
  },
}
