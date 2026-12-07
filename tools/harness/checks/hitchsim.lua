-- Hitch hunting (not a real check: it only runs with HITCHSIM=1, and always passes). A character at level 60 with a bag full of
-- real gear, a big Auction House scan and a party goes through a city, the windows, a dungeon with fights, loot and item-data
-- bursts, and out again, while tools/harness/stutterhook.lua times every call into the add-on:
--   HITCHSIM=1 STUTTER=1 STUTTER_K=100 lua5.1 tools/harness/run.lua --check-one tools/harness/checks/hitchsim.lua --name hitchsim-MAGE --phase run
if not os.getenv("HITCHSIM") then return {} end
local function scenario(class, race, faction)
  return {
    name = "hitchsim-" .. class, about = "hitch hunting", race = race, class = class, faction = faction, level = 60,
    run = function(T)
      local W, RG, I, Inv, G = T.W, T.RG, T.I, T.Inv, T.G
      local FPS = 30
      local function phase(n) W.stutterPhase = n end
      local function frames(sec, each) for f = 1, math.floor(sec * FPS) do if each then each(f) end; W.step(1 / FPS, FPS) end end
      local function fire(ev, ...) W.context = ev; pcall(W.fire, ev, ...) end
      math.randomseed(7)
      phase("setup")
      -- real gear: one piece per slot worn, more in the bags
      local byLoc, all = {}, {}
      for id = 1000, 24000 do
        local it = I.get(id)
        if it and (it.classID == 2 or it.classID == 4) and it.loc ~= "" and it.quality >= 2 and it.req >= 30 and it.req <= 60 then
          byLoc[it.loc] = byLoc[it.loc] or {}; local l = byLoc[it.loc]; l[#l + 1] = id; all[#all + 1] = id
        end
      end
      local worn = 0
      for loc, list in pairs(byLoc) do
        if loc ~= "INVTYPE_BODY" and loc ~= "INVTYPE_TABARD" then
          local id = list[math.random(#list)]
          T.give(id); if T.equip(id) then worn = worn + 1 end
        end
      end
      local bagIds = {}
      for i = 1, 30 do local id = all[math.random(#all)]; bagIds[#bagIds + 1] = id; Inv.add(id, 1) end
      -- an Auction House scan of 3000 listings
      local store = {}
      for i = 1, 3000 do
        local id = all[math.random(#all)]; local it = I.get(id)
        local key = "item:" .. id .. "::::::" .. i
        store[key] = { l = key, p = math.random(100, 900000), n = math.random(1, 5), t = G.time() - math.random(0, 86400) }
      end
      RG.db.ahGear = store
      frames(2)
      phase("city idle")
      frames(20)
      phase("windows")
      for _, tab in ipairs({ "route", "gear", "dungeons", "journey", "character", "professions", "arcade", "settings" }) do
        phase("tab " .. tab); pcall(RG.ShowTab, tab); frames(2)
      end
      if G.CharacterFrame and G.CharacterFrame.Show then pcall(G.CharacterFrame.Show, G.CharacterFrame); frames(3); pcall(G.CharacterFrame.Hide, G.CharacterFrame) end
      if G.WaypathFrame then pcall(G.WaypathFrame.Hide, G.WaypathFrame) end
      frames(3)
      phase("zoning in")
      fire("PLAYER_LEAVING_WORLD"); fire("LOADING_SCREEN_ENABLED"); W.advance(3)
      G.IsInInstance = function() return true, "party" end
      G.GetInstanceInfo = function() return "Blackrock Depths", "party", 1, "Normal", 5, 0, false, 230, 5, nil end
      G.IsInGroup = function() return true end
      G.GetNumGroupMembers = function() return 5 end
      G.UnitExists = function(u) return u == "player" or (u or ""):find("^party%d") ~= nil or u == "target" end
      fire("LOADING_SCREEN_DISABLED"); fire("PLAYER_ENTERING_WORLD", false, false); fire("ZONE_CHANGED_NEW_AREA"); fire("UPDATE_INSTANCE_INFO"); fire("GROUP_ROSTER_UPDATE")
      fire("QUEST_LOG_UPDATE"); fire("BAG_UPDATE_DELAYED")
      frames(10)
      local function burst(n)
        local ids = {}
        for i = 1, n do ids[i] = all[math.random(#all)] end
        for _, id in ipairs(ids) do if Inv.forget then Inv.forget(id) end end
        for _, id in ipairs(ids) do fire("GET_ITEM_INFO_RECEIVED", id, true) end
        for i = 1, math.min(40, n) do fire("ITEM_DATA_LOAD_RESULT", ids[i], true) end
      end
      local units = { "player", "party1", "party2", "party3", "party4", "target" }
      local function combatFrame()
        local u = units[math.random(#units)]
        fire("UNIT_AURA", u); fire("UNIT_HEALTH", u); fire("UNIT_POWER_FREQUENT", u, "MANA")
        if math.random() < 0.3 then fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 133) end
        if math.random() < 0.1 then fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. math.random(1, 5)) end
      end
      for pull = 1, 8 do
        phase("pull " .. pull .. " fight")
        W.combat = true; fire("PLAYER_REGEN_DISABLED")
        frames(8, combatFrame)
        if pull % 3 == 0 then fire("UNIT_QUEST_LOG_CHANGED", "player"); fire("QUEST_LOG_UPDATE") end
        W.combat = false; fire("PLAYER_REGEN_ENABLED")
        phase("pull " .. pull .. " loot")
        fire("LOOT_OPENED")
        for k = 1, 3 do
          local id = all[math.random(#all)]
          Inv.add(id, 1)
          local it = I.get(id)
          fire("CHAT_MSG_LOOT", "You receive loot: " .. (it and it.link or "") .. ".")
          fire("BAG_UPDATE_DELAYED")
        end
        frames(1)
        phase("pull " .. pull .. " tooltips")
        local tt = G.GameTooltip
        for k = 1, 6 do
          local id = bagIds[math.random(#bagIds)]
          local it = I.get(id)
          if tt and it then pcall(tt.SetOwner, tt, G.UIParent, "ANCHOR_CURSOR"); pcall(tt.SetHyperlink, tt, it.link); frames(0.3); pcall(tt.Hide, tt) end
        end
        phase("pull " .. pull .. " item data")
        burst(120)
        frames(4)
        if pull == 4 then
          phase("upgrade worn")
          local id = all[math.random(#all)]; T.give(id); T.equip(id); frames(3)
        end
        if pull == 6 then
          phase("boss kill")
          fire("ENCOUNTER_END", 1, "Boss", 1, 5, 1)
          fire("QUEST_LOG_UPDATE")
          for k = 1, 6 do local id = all[math.random(#all)]; Inv.add(id, 1); fire("BAG_UPDATE_DELAYED") end
          frames(6)
        end
        phase("pull " .. pull .. " quiet")
        frames(6)
      end
      phase("leaving")
      fire("PLAYER_LEAVING_WORLD"); fire("LOADING_SCREEN_ENABLED"); W.advance(3)
      G.IsInInstance = function() return false, "none" end
      G.GetInstanceInfo = function() return "Azeroth", "none", 0, "", 0, 0, false, 0, 0, nil end
      fire("LOADING_SCREEN_DISABLED"); fire("PLAYER_ENTERING_WORLD", false, false); fire("ZONE_CHANGED_NEW_AREA")
      frames(15)
      phase("tooltips 100")
      do
        local tt = G.GameTooltip
        for k = 1, 100 do
          local id = all[math.random(#all)]
          local it = I.get(id)
          if tt and it then pcall(tt.SetOwner, tt, G.UIParent, "ANCHOR_CURSOR"); pcall(tt.SetHyperlink, tt, it.link); frames(0.1); pcall(tt.Hide, tt) end
        end
      end
      phase("vendor")
      fire("GOSSIP_SHOW"); fire("MERCHANT_SHOW"); frames(2); fire("MERCHANT_UPDATE"); frames(2); fire("MERCHANT_CLOSED"); frames(1)
      phase("bank")
      fire("BANKFRAME_OPENED"); frames(2); fire("PLAYERBANKSLOTS_CHANGED"); fire("BAG_UPDATE_DELAYED"); frames(2); fire("BANKFRAME_CLOSED"); frames(1)
      phase("mail")
      fire("MAIL_SHOW"); frames(1); fire("MAIL_INBOX_UPDATE"); frames(2); fire("MAIL_CLOSED"); frames(1)
      phase("auction house")
      fire("AUCTION_HOUSE_SHOW"); frames(3); fire("AUCTION_HOUSE_CLOSED"); frames(2)
      phase("trade skill")
      fire("TRADE_SKILL_SHOW"); frames(1); fire("TRADE_SKILL_LIST_UPDATE"); frames(2); fire("NEW_RECIPE_LEARNED", 1); fire("TRADE_SKILL_CLOSE"); frames(1)
      phase("quest dialogs")
      fire("QUEST_GREETING"); fire("QUEST_DETAIL"); frames(1); fire("QUEST_PROGRESS"); fire("QUEST_COMPLETE"); frames(1); fire("QUEST_ACCEPTED", 1); fire("QUEST_TURNED_IN", 1, 100, 100); frames(3)
      phase("flight map")
      fire("TAXIMAP_OPENED"); frames(2); fire("TAXIMAP_CLOSED"); frames(1)
      phase("world map")
      if G.WorldMapFrame and G.WorldMapFrame.Show then pcall(G.WorldMapFrame.Show, G.WorldMapFrame); frames(3); pcall(G.WorldMapFrame.Hide, G.WorldMapFrame) end
      frames(2)
      phase("character window")
      if G.CharacterFrame and G.CharacterFrame.Show then
        for k = 1, 4 do pcall(G.CharacterFrame.Show, G.CharacterFrame); frames(1); fire("PLAYER_EQUIPMENT_CHANGED", 1, false); frames(1); pcall(G.CharacterFrame.Hide, G.CharacterFrame); frames(1) end
      end
      phase("level up")
      fire("PLAYER_LEVEL_UP", 61); frames(3)
      phase("group changes")
      for k = 1, 4 do fire("GROUP_ROSTER_UPDATE"); fire("PARTY_MEMBERS_CHANGED"); frames(1) end
      phase("skills")
      for k = 1, 10 do fire("SKILL_LINES_CHANGED"); frames(1) end
      phase("after")
      frames(30)
      phase("long idle")
      for sec = 1, 300 do W.step(1, 10); if sec % 20 == 0 then fire("BAG_UPDATE_DELAYED"); fire("QUEST_LOG_UPDATE") end end
      T.ok(true, "ran")
    end,
  }
end
-- open world, level 38, a quest log of a dozen quests, a long fight with nameplates and kills (Dustwallow Marsh's map is 1445)
local function openWorld()
  return {
    name = "hitchsim-OW", about = "hitch hunting in the open world", race = "Human", class = "MAGE", faction = "Alliance", level = 38,
    run = function(T)
      local W, RG, G, Wd = T.W, T.RG, T.G, T.Wd
      local FPS = 30
      local function phase(n) W.stutterPhase = n end
      local function frames(sec, each) for f = 1, math.floor(sec * FPS) do if each then each(f) end; W.step(1 / FPS, FPS) end end
      local function fire(ev, ...) W.context = ev; pcall(W.fire, ev, ...) end
      math.randomseed(11)
      phase("setup")
      local ids = {}
      for id, d in pairs(RG.QDATA) do
        if type(d) == "table" and d.s and d.s[1] == 1445 and (d.l or 0) <= 40 then ids[#ids + 1] = id end
      end
      table.sort(ids)
      local taken = 0
      for _, id in ipairs(ids) do
        if taken >= 14 then break end
        local ok = T.accept(id); if ok then taken = taken + 1 end
      end
      T.go({ 1445, 50, 50 })
      frames(5)
      local units = { "player", "target", "targettarget", "pet" }
      for round = 1, 12 do
        phase("fight " .. round)
        W.combat = true; fire("PLAYER_REGEN_DISABLED"); fire("PLAYER_TARGET_CHANGED")
        frames(8, function(f)
          local u = units[math.random(#units)]
          fire("UNIT_HEALTH", u); fire("UNIT_POWER_FREQUENT", u, "MANA"); fire("UNIT_AURA", u)
          if f % 20 == 0 then fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. math.random(1, 4)); fire("UNIT_COMBAT", u) end
          if f % 45 == 0 then fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 133) end
        end)
        phase("kill " .. round)
        fire("CHAT_MSG_COMBAT_XP_GAIN", "Mob dies, you gain 120 experience."); fire("PLAYER_XP_UPDATE", "player"); fire("UNIT_QUEST_LOG_CHANGED", "player"); fire("QUEST_LOG_UPDATE")
        W.combat = false; fire("PLAYER_REGEN_ENABLED")
        phase("walk " .. round)
        T.go({ 1445, 40 + round * 3, 45 + round * 2 })
        frames(4)
      end
      T.ok(true, "ran")
    end,
  }
end
return {
  openWorld(),
  scenario("MAGE", "Human", "Alliance"),
  scenario("WARRIOR", "Orc", "Horde"),
  scenario("HUNTER", "Orc", "Horde"),
  scenario("PRIEST", "Human", "Alliance"),
}
