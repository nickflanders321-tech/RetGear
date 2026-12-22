-- Best in slot and Tier 0.5 (tools/gear/gen.py, GearSources.lua, UI.lua, RaidGear.lua, RaidUI.lua):
--   * the gear lists mark wowsims/forever's best-in-slot pieces for each spec (bis = "arms fury"), the pre-raid checklist
--     follows your main spec's set, and its pieces are marked best in slot (a "BiS" box, not words on the source line);
--   * another class's piece (its tooltip says "Classes: Paladin") is never an upgrade, though you could wear its armor;
--   * Tier 0.5 is its quest chain's set (Classes/RaidGear.lua), with the chain's progress and its next quest.
local LIONHEART = 12640    -- Lionheart Helm: crafted plate, in every Warrior spec's set
local ARMBRACES = 12936    -- Battleborn Armbraces: plate, a Warrior can wear it
local MOKVAR_START = 84162 -- An Earnest Proposition, the Horde Warrior's

local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function page(T) return clean(table.concat(T.W.visibleTexts(T.W.G.WaypathFrame), "\n")) end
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
    if type(l) == "string" and l:sub(1, #label) == label and f:IsVisible() then return f end
  end
end
local function click(T, f) local fn = f and f:GetScript("OnClick"); if fn then fn(f, "LeftButton") end; T.step(0.5) end
local function know(T, id) T.G.GetItemInfo(id); T.step(0.5) end

return {
  {
    name = "bis-checklist",
    about = "a Warrior's pre-raid picks (Gear > Gear Sets) follow the Arms best-in-slot set; its pieces are marked best in slot",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      local m = RG.MainSpec()
      T.eq(m and m.key, "arms", "a Warrior's main spec is Arms")
      local list = RG.BisList()
      T.ok(list and #list >= 12, "Arms has a best-in-slot set on the gear lists (" .. tostring(list and #list) .. " pieces)")
      local helm = RG.BisEntry(LIONHEART)
      T.ok(helm and helm.how == "Crafted" and helm.prof == "Blacksmithing", "Lionheart Helm is in it, crafted by a blacksmith (" .. tostring(helm and helm.how) .. ")")
      T.ok(helm and RG.IsBis(helm) and not RG.GearSourceText(helm):find("best in slot", 1, true), "it's marked best in slot, and its source line doesn't say so: " .. tostring(helm and RG.GearSourceText(helm)))
      T.ok(helm and not RG.IsBis(helm, "nope"), "and only for the specs whose set wears it")
      local ranged
      for _, g in ipairs(list or {}) do if g.slot == "Ranged" then ranged = g end end
      T.ok(ranged ~= nil, "the set's bow or gun is there too (a Warrior's ranged slot)")
      RG.ShowBestInSlot("pre"); RG.RefreshUINow(); T.step(0.5)
      local p = page(T)
      T.ok(p:upper():find("WOWSIMS/FOREVER'S ARMS SET", 1, true), "the pre-raid picks follow the Arms set (the title's label says so)")
      T.eq(T.RG.db.errors and T.RG.db.errors[1] and tostring(T.RG.db.errors[1].msg) or nil, nil, "no error")
    end,
  },
  {
    name = "bis-shadow",
    about = "a Shadow Priest's pre-raid picks follow wowsims/forever's Shadow set (a SIML preset, item names through sim/siml/names.json); the slots whose piece the lists have no source for (Master's Leggings and Boots, Tearfall Bracers: random-enchant drops) get the lists' best",
    race = "Undead", class = "PRIEST", level = 60,
    run = function(T)
      local RG = T.RG
      T.eq(RG.MainSpec() and RG.MainSpec().key, "shadow", "a Priest's main spec is Shadow")
      local list = RG.BisList()
      T.ok(list and #list >= 12, "Shadow has a best-in-slot set on the gear lists (" .. tostring(list and #list) .. " pieces)")
      local turban = RG.BisEntry(22267)
      T.ok(turban and RG.IsBis(turban, "shadow") and not RG.IsBis(turban, "holy"), "Spellweaver's Turban is in it, for Shadow only")
      local picks, _, source = RG.WaypathBis()
      T.eq(source, "wowsims", "the picks come from the set")
      T.eq(picks[1] and picks[1].id, 22267, "its head is the set's: Spellweaver's Turban")
      T.ok(picks[7] and picks[8] and picks[9], "legs, feet and wrist, which the set's pieces leave empty, are the lists' best")
      T.ok(not (picks[7] and RG.IsBis(picks[7], "shadow")), "and aren't marked best in slot")
      RG.ShowBestInSlot("pre"); RG.RefreshUINow(); T.step(0.5)
      T.ok(page(T):upper():find("WOWSIMS/FOREVER'S SHADOW SET", 1, true), "the title's label says whose set it is")
      T.ok(chip(T, "Shadow") ~= nil and chip(T, "Holy") ~= nil and chip(T, "Discipline") ~= nil, "a chip for each spec with a set")
      T.eq(T.RG.db.errors and T.RG.db.errors[1] and tostring(T.RG.db.errors[1].msg) or nil, nil, "no error")
    end,
  },
  {
    name = "bis-none",
    about = "a Restoration Druid has no best-in-slot set (wowsims has none): the pre-raid picks are the best of the gear lists and nothing says best in slot",
    race = "Tauren", class = "DRUID", level = 60,
    run = function(T)
      local RG = T.RG
      RG.SetMainSpec("resto"); T.step(0.5)
      T.eq(RG.BisList(), nil, "no set for a Restoration Druid")
      RG.ShowBestInSlot("pre"); RG.RefreshUINow(); T.step(0.5)
      local p = page(T)
      T.ok(p:upper():find("THE BEST FROM LEVEL 50 TO 60, OUTSIDE RAIDS", 1, true), "the picks are the best of the gear lists (the title's label says so)")
      T.ok(not p:find("(best in slot)", 1, true), "and nothing says best in slot")
    end,
  },
  {
    name = "bis-class-only",
    about = "a piece whose tooltip says it's for another class (Tier 0.5's vendor sets) is no upgrade and no '% of the best', though the armor type fits",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      -- the game's tooltip of the helm says "Classes: Paladin" (the fake game's tooltips have no such line)
      local TI = T.W.apis.C_TooltipInfo
      local tip = TI.GetHyperlink
      TI.GetHyperlink = function(link)
        local r = tip(link)
        if r and r.id == LIONHEART and r.lines and #r.lines > 0 then
          local l2 = {}
          for i, l in ipairs(r.lines) do l2[i] = l end
          l2[#l2 + 1] = { leftText = "Classes: Paladin" }
          return { type = r.type, id = r.id, hyperlink = r.hyperlink, lines = l2 }
        end
        return r
      end
      -- (the add-on may have read the helm's tooltip while it logged in, before this one stood in for it: the helm is
      -- on a Warrior's own lists, and the gear status looks at it as soon as the game has it)
      RG.ClearScoreCache(); RG.CompareReset()
      if RG.GearStatusInvalidate then RG.GearStatusInvalidate() end
      know(T, ARMBRACES); know(T, LIONHEART)
      local plate = T.link(ARMBRACES)
      T.ok(RG.Compare(plate) ~= nil, "plate for anyone is weighed against what you wear")
      local paladin = T.link(LIONHEART)
      T.ok(RG.CanUse(paladin), "the Paladin's helm is plate, which a Warrior wears")
      T.eq(RG.Compare(paladin), nil, "but it's a Paladin's: no upgrade")
      T.eq(RG.PercentOfBest(paladin), nil, "and no '% of the best for your level'")
      TI.GetHyperlink = tip
    end,
  },
  {
    name = "tier05-chain",
    about = "Tier 0.5 is the chain's set (Battlegear of Heroism for a Warrior) with the spec versions as other choices; its page says how far along the 29-quest chain you are and points at the next quest",
    race = "Orc", class = "WARRIOR", level = 60,
    run = function(T)
      local RG = T.RG
      local set
      for _, s in ipairs(RG.TierList()) do if s.tier == "Tier 0.5" then T.ok(set == nil, "one Tier 0.5 set"); set = s end end
      T.ok(set and set.chain and set.name == "Battlegear of Heroism", "Tier 0.5 is the chain's set: " .. tostring(set and set.name))
      T.ok(set and #set.ids > 8, "with the vendors' spec versions after its 8 pieces (" .. tostring(set and #set.ids) .. ")")
      local ch = RG.T05Chain()
      T.ok(ch and ch.total == 29 and ch.done == 0, "the chain is 29 quests, none done (" .. tostring(ch and ch.total) .. ")")
      T.ok(ch and ch.next and ch.next.id == MOKVAR_START and ch.next.who == "Mokvar", "first: An Earnest Proposition from Mokvar")
      -- the first eight handed in (An Earnest Proposition to Just Compensation)
      for _, q in ipairs({ MOKVAR_START, 8923, 8921, 8924, 8925, 8928, 8978, 84178 }) do T.Wd.state.done[q] = true end
      ch = RG.T05Chain()
      T.ok(ch and ch.done == 8 and ch.next and ch.next.name == "In Search of Anthion", "8 done, next In Search of Anthion (" .. tostring(ch and ch.next and ch.next.name) .. ")")
      -- the page
      RG.ShowTab("raid")
      RG.UIState.raidView, RG.UIState.tierSet, RG.UIState.tierView, RG.UIState.tierOpen = "tier", nil, nil, nil
      RG.RefreshUINow(); T.step(0.5)
      click(T, chip(T, "Tier 0.5  "))
      local row = lines(T, "tierchain")[1]
      T.ok(row and row.line.title == "Quest chain: 8 of 29 done", "the set's page says how far along you are: " .. tostring(row and row.line.title))
      T.ok(row and row.line.sub:find("In Search of Anthion", 1, true), "and the next quest: " .. tostring(row and row.line.sub))
      -- (the chain is under the tiles now: the quest you're on has Guide me, a click on the chain opens the list)
      RG.ClearWaypoint()
      click(T, lines(T, "tierguide")[1])
      T.ok(RG.HasPin(), "Guide me on the quest you're on puts the arrow on whoever gives it")
      T.ok(#lines(T, "tierpiece") >= 8, "every piece of the set has its row")
      T.ok(not page(T):find("This page hit an error", 1, true), "no error")
    end,
  },
  {
    name = "bis-raid",
    about = "Raid BiS (Gear > Gear Sets): a Mage's is wowsims/forever's raid set for its spec, read only, with a spec chip each; a Warrior's Fury has a set for each weapon setup; a Restoration Druid's (no wowsims set) is Waypath+'s own pick; the tracker can go for it",
    race = "Orc", class = "MAGE", level = 60,
    run = function(T)
      local RG = T.RG
      local set = RG.RaidBisSet()
      T.ok(set and set.src == "wowsims", "a Mage's Raid BiS is wowsims/forever's raid set")
      local n = 0
      for _ in pairs(set and set.items or {}) do n = n + 1 end
      T.ok(n >= 15, "with a piece for nearly every slot (" .. n .. ")")
      RG.ShowBestInSlot("raid"); RG.RefreshUINow(); T.step(0.5)
      local p = page(T)
      T.ok(p:upper():find("RAID BEST IN SLOT", 1, true), "the page's title says Raid Best in Slot")
      T.ok(p:upper():find("WOWSIMS/FOREVER'S FROST RAID SET", 1, true), "and whose set it is: a Mage's main spec, Frost")
      T.ok(chip(T, "Raid BiS") ~= nil and chip(T, "Fire") ~= nil and chip(T, "Arcane") ~= nil, "a Raid BiS chip, and one for each spec")
      local acts = {}
      for _, a in ipairs(RG.BisPage.actions()) do acts[#acts + 1] = a[1] end
      local words = table.concat(acts, ", ")
      T.ok(not words:find("Change item", 1, true) and not words:find("Delete", 1, true), "read only: nothing to change or delete (" .. words .. ")")
      T.ok(words:find("Go for it", 1, true), "but the tracker can go for it")
      local listed = false
      for _, e in ipairs(RG.GearGoalList()) do if e.key == "raid" then listed = true end end
      T.ok(listed, "the tracker's Going for list has Raid BiS")
      RG.SetGearGoal("raid"); T.step(0.2)
      T.eq(RG.GearGoalKey(), "raid", "going for it")
      local info = RG.GearGoalInfo("raid")
      T.ok(info.total >= 15, "a target for each of its slots (" .. info.total .. ")")
      click(T, chip(T, "Fire"))
      T.eq(RG.RaidBisSpecKey(), "fire", "a spec chip shows that spec's set")
      -- a Druid: Balance has wowsims's raid set (its defaults.siml), the other specs Waypath+'s own pick
      local druid = RG.RAID_BIS.DRUID
      T.ok(druid and druid.balance and druid.balance[1].src == "wowsims", "a Balance Druid's Raid BiS is wowsims/forever's")
      T.ok(druid and druid.resto and druid.resto[1].src == "calc" and druid.bear and druid.feral, "every other Druid spec has Waypath+'s own Raid BiS")
      local sv = RG.RAID_BIS.HUNTER and RG.RAID_BIS.HUNTER.sv
      T.ok(sv and #sv == 2 and sv[1].label and sv[2].label, "a Survival Hunter has wowsims's Melee and Weave raid sets")
      local fury = RG.RAID_BIS.WARRIOR and RG.RAID_BIS.WARRIOR.fury
      T.ok(fury and #fury == 2 and fury[1].label and fury[2].label, "a Warrior's Fury has a set for each weapon setup")
      T.ok(not page(T):find("This page hit an error", 1, true), "no error")
    end,
  },
}
