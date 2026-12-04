-- Gear > What I Wear's "Sim me" (SimExport.lua): your character in the WoW Forever simulator's Import > Addon format
-- (wowsims' own exporter add-on's): the class, race, level, talents in the sim's order, professions, and the gear you
-- wear in the sim's 17 slots, each with its enchant and random suffix. The chip on the page opens the copy box with it.
local BRUTE_HAMMER = 15464

local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function chip(T, text)
  for _, c in ipairs(T.W.frames()) do
    local t = rawget(c, "t")
    if c:IsVisible() and type(t) == "table" and t.GetText and clean(t:GetText()):upper() == text:upper() and c:GetScript("OnClick") then return c end
  end
end

return {
  {
    name = "sim-export",
    about = "Sim me: the wowsims import text has the class, race, level, the talents as the sim's digit string, the gear in the sim's 17 slots (empty ones null) with enchant and suffix; the What I Wear chip opens the copy box with it and the sim page for the spec",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      local RG, W = T.RG, T.W
      local SE = RG.SimExport
      if not T.ok(SE and RG.SIM_TALENTS, "SimExport.lua and SimTalents.lua are loaded") then return end
      -- reading a link: id, enchant, random suffix; a link with nothing else gives the id alone
      local it = SE.itemOf("|cff1eff00|Hitem:15464:1897:::::-15:::30:::::|h[Brute Hammer]|h|r")
      T.ok(it and it.id == 15464 and it.enchant == 1897 and it.random_suffix == -15, "a link's id, enchant and random suffix")
      it = SE.itemOf("|cffffffff|Hitem:2361::::::::30:::::|h[Battleworn Hammer]|h|r")
      T.ok(it and it.id == 2361 and it.enchant == nil and it.random_suffix == nil, "a plain link: the id alone")
      T.ok(SE.itemOf(nil) == nil and SE.itemOf("no link") == nil, "no link, no item")
      -- talents: a digit a talent in the sim's order, a tree each, trailing zeroes and dashes cut
      local tr = RG.SIM_TALENTS.WARRIOR
      T.eq(#tr, 3, "a warrior has three trees")
      T.eq(SE.talents("WARRIOR", { [tr[1][2]] = 5, [tr[3][1]] = 2 }), "05--2", "Arms' 2nd talent at 5 and Protection's 1st at 2")
      T.eq(SE.talents("WARRIOR", { [tr[2][1]] = 3 }), "-3", "Fury's 1st talent alone")
      T.eq(SE.talents("WARRIOR", {}), "", "no talents: an empty string")
      -- the sim's page for each spec
      T.eq(SE.page("WARRIOR", "prot"), "warrior/protection", "a Protection warrior's page")
      T.eq(SE.page("MAGE", "frost"), "mage/dps", "a mage's page is per role")
      T.eq(SE.page("DRUID", "bear"), "druid/feralbear", "a bear's page")
      -- the whole text: the talents from C_Traits, the hammer in the main hand
      local CT, TR = W.apis.C_ClassTalents, W.apis.C_Traits
      local saved = { CT.GetActiveConfigID, TR.GetConfigInfo, TR.GetTreeNodes, TR.GetNodeInfo, TR.GetEntryInfo }
      local def = tr[1][2]
      CT.GetActiveConfigID = function() return 7 end
      TR.GetConfigInfo = function(cfg) return cfg == 7 and { treeIDs = { 70 } } or nil end
      TR.GetTreeNodes = function(tree) return tree == 70 and { 700 } or saved[3](tree) end
      TR.GetNodeInfo = function(cfg, node) if cfg == 7 and node == 700 then return { currentRank = 5, activeEntry = { entryID = 7000 } } end return saved[4](cfg, node) end
      TR.GetEntryInfo = function(cfg, e) if cfg == 7 and e == 7000 then return { definitionID = def } end return saved[5](cfg, e) end
      T.give(BRUTE_HAMMER); T.equip(BRUTE_HAMMER)
      local ok, text, url = pcall(SE.build)
      CT.GetActiveConfigID, TR.GetConfigInfo, TR.GetTreeNodes, TR.GetNodeInfo, TR.GetEntryInfo = saved[1], saved[2], saved[3], saved[4], saved[5]
      if not T.ok(ok, "the text builds (" .. tostring(not ok and text or "") .. ")") then return end
      T.ok(text:find('"class":"warrior"', 1, true) and text:find('"flavor":"forever"', 1, true), "the class and the flavor the sim checks")
      T.ok(text:find('"race":"Orc"', 1, true) and text:find('"level":30', 1, true), "the race and level")
      T.ok(text:find('"talents":"05"', 1, true), "the talents from the game, in the sim's order (" .. tostring(text:match('"talents":"[^"]*"')) .. ")")
      local items = text:match('"gear":{"items":%[(.-)%]}')
      local list, rest = {}, items or ""
      while rest ~= "" do
        local tok = rest:match("^%b{}") or rest:match("^null")
        if not tok then break end
        list[#list + 1] = tok
        rest = rest:sub(#tok + 1):gsub("^,", "")
      end
      T.eq(#list, 17, "the sim's 17 gear slots")
      -- (the main hand is the sim's 15th slot)
      T.ok(list[15] and list[15]:find('"id":' .. BRUTE_HAMMER, 1, true), "the hammer is in the main hand (" .. tostring(list[15]) .. ")")
      T.ok(not text:find('"name"', 1, true) and not text:find('"realm"', 1, true), "no name or realm in it")
      T.eq(url, SE.SITE .. "warrior/dps", "the page for an Arms warrior")
      -- the chip on What I Wear opens the copy box with the text and where to paste it
      RG.ShowTab("gear"); RG.RefreshUINow(); T.step(0.5)
      local c = chip(T, "Sim me")
      if not T.ok(c, "What I Wear has a Sim me chip") then return end
      c:GetScript("OnClick")(c, "LeftButton"); T.step(0.5)
      local box = W.G.WaypathTrailBox
      T.ok(box and box:IsShown(), "the copy box opens")
      T.ok(box and box.eb:GetText():find('"flavor":"forever"', 1, true), "with the sim's text in it")
      T.ok(box and clean(box.note:GetText()):find("wowsims.com/forever/warrior/dps", 1, true), "and the sim's page to paste it on")
      if box then box:Hide() end
      T.ok(not (RG.db.errors and RG.db.errors[1]), "no errors (" .. tostring(RG.db.errors and RG.db.errors[1] and RG.db.errors[1].msg) .. ")")
    end,
  },
  {
    name = "sim-export-2nd-spec",
    about = "Sim me on What I Wear's 2nd spec switch: the spec's key and its set's pieces in place of what you wear; the talents you're in only when most of their points are in that spec's tree",
    race = "Orc", class = "WARRIOR", level = 30,
    run = function(T)
      local RG, W = T.RG, T.W
      local SE = RG.SimExport
      local prot = RG.SPEC_BY.WARRIOR.prot
      local tr = RG.SIM_TALENTS.WARRIOR
      local CT, TR = W.apis.C_ClassTalents, W.apis.C_Traits
      local saved = { CT.GetActiveConfigID, TR.GetConfigInfo, TR.GetTreeNodes, TR.GetNodeInfo, TR.GetEntryInfo }
      -- (the talents you're in: one talent at a rank)
      local function points(def, rank)
        CT.GetActiveConfigID = function() return 7 end
        TR.GetConfigInfo = function(cfg) return cfg == 7 and { treeIDs = { 70 } } or nil end
        TR.GetTreeNodes = function(tree) return tree == 70 and { 700 } or saved[3](tree) end
        TR.GetNodeInfo = function(cfg, node) if cfg == 7 and node == 700 then return { currentRank = rank, activeEntry = { entryID = 7000 } } end return saved[4](cfg, node) end
        TR.GetEntryInfo = function(cfg, e) if cfg == 7 and e == 7000 then return { definitionID = def } end return saved[5](cfg, e) end
      end
      local function restore() CT.GetActiveConfigID, TR.GetConfigInfo, TR.GetTreeNodes, TR.GetNodeInfo, TR.GetEntryInfo = saved[1], saved[2], saved[3], saved[4], saved[5] end
      local links = { [16] = T.link(BRUTE_HAMMER) }
      points(tr[1][2], 5)   -- (in Arms)
      local ok, text, url, about = pcall(SE.build, prot, links)
      restore()
      if not T.ok(ok, "the text builds (" .. tostring(not ok and text or "") .. ")") then return end
      T.ok(text:find('"spec":"prot"', 1, true), "the 2nd spec's key")
      T.ok(text:find('"talents":""', 1, true) and about.otherTree, "no talents: the ones you're in are Arms'")
      T.ok(text:find('"id":' .. BRUTE_HAMMER, 1, true) and select(2, text:gsub('"id":', "")) == 1, "the set's piece, and nothing else you wear")
      T.eq(url, SE.SITE .. "warrior/protection", "the sim's page for Protection")
      points(tr[3][1], 3)   -- (in Protection)
      ok, text = pcall(SE.build, prot, links)
      restore()
      T.ok(ok and text:find('"talents":"--3"', 1, true), "Protection's talents when you're in them (" .. tostring(ok and text:match('"talents":"[^"]*"')) .. ")")
    end,
  },
}
