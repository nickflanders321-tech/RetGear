-- Combat hitch hunting (not a real check: it only runs with COMBATSIM=1 and always passes). A level 60 Retribution Paladin in a
-- fight, in a party and in a raid: every event a fight raises is fired hundreds of times and the instructions the add-on spends
-- on each (the handlers, and the work they leave for the next frames) are counted; so are the quiet frames of a fight.
--   COMBATSIM=1 lua5.1 tools/harness/run.lua --check-one tools/harness/checks/combatsim.lua --name combatsim --phase run
if not os.getenv("COMBATSIM") then return {} end
local EVENTS = {
  { "UNIT_AURA", "units" }, { "UNIT_HEALTH", "units" }, { "UNIT_MAXHEALTH", "units" }, { "UNIT_POWER_UPDATE", "units", "MANA" },
  { "UNIT_POWER_FREQUENT", "units", "MANA" }, { "UNIT_MAXPOWER", "units", "MANA" }, { "UNIT_DISPLAYPOWER", "units" },
  { "UNIT_SPELLCAST_START", "units", "x", 133 }, { "UNIT_SPELLCAST_STOP", "units", "x", 133 },
  { "UNIT_SPELLCAST_SUCCEEDED", "units", "x", 133 }, { "UNIT_SPELLCAST_FAILED", "units", "x", 133 },
  { "UNIT_SPELLCAST_INTERRUPTED", "units", "x", 133 }, { "UNIT_SPELLCAST_CHANNEL_START", "units", "x", 133 },
  { "UNIT_SPELLCAST_CHANNEL_STOP", "units", "x", 133 }, { "UNIT_SPELLCAST_SENT", "player", "target", "x", 133 },
  { "UNIT_COMBAT", "units", "WOUND", "", 100, 1 }, { "UNIT_TARGET", "units" }, { "UNIT_THREAT_LIST_UPDATE", "units" },
  { "UNIT_THREAT_SITUATION_UPDATE", "units" }, { "UNIT_FLAGS", "units" }, { "UNIT_PET", "player" }, { "UNIT_LEVEL", "units" },
  { "UNIT_MODEL_CHANGED", "units" }, { "UNIT_PORTRAIT_UPDATE", "units" }, { "UNIT_NAME_UPDATE", "units" },
  { "UNIT_STATS", "player" }, { "UNIT_ATTACK_POWER", "player" }, { "UNIT_ATTACK_SPEED", "player" }, { "UNIT_DAMAGE", "player" },
  { "UNIT_RANGEDDAMAGE", "player" }, { "UNIT_RESISTANCES", "player" }, { "UNIT_DEFENSE", "player" },
  { "UNIT_INVENTORY_CHANGED", "player" }, { "UNIT_QUEST_LOG_CHANGED", "player" }, { "UNIT_ENTERED_VEHICLE", "player" },
  { "COMBAT_LOG_EVENT_UNFILTERED" }, { "SPELL_UPDATE_COOLDOWN" }, { "SPELL_UPDATE_USABLE" }, { "SPELL_UPDATE_CHARGES" },
  { "ACTIONBAR_UPDATE_STATE" }, { "ACTIONBAR_UPDATE_USABLE" }, { "ACTIONBAR_UPDATE_COOLDOWN" }, { "ACTIONBAR_SLOT_CHANGED", 5 },
  { "UPDATE_SHAPESHIFT_FORM" }, { "PLAYER_TARGET_CHANGED" }, { "PLAYER_FOCUS_CHANGED" }, { "UPDATE_MOUSEOVER_UNIT" },
  { "PLAYER_REGEN_DISABLED" }, { "PLAYER_REGEN_ENABLED" }, { "PLAYER_ENTER_COMBAT" }, { "PLAYER_LEAVE_COMBAT" },
  { "PLAYER_DAMAGE_DONE_MODS", "player" }, { "COMBAT_RATING_UPDATE" }, { "PLAYER_AURAS_CHANGED" }, { "PLAYER_XP_UPDATE", "player" },
  { "PLAYER_MONEY" }, { "PLAYER_ALIVE" }, { "PLAYER_DEAD" }, { "PLAYER_UNGHOST" }, { "PLAYER_CONTROL_LOST" }, { "PLAYER_CONTROL_GAINED" },
  { "UPDATE_INVENTORY_DURABILITY" }, { "UPDATE_INVENTORY_ALERTS" }, { "PLAYER_EQUIPMENT_CHANGED", 16, false },
  { "BAG_UPDATE", 0 }, { "BAG_UPDATE_COOLDOWN", 0 }, { "BAG_UPDATE_DELAYED" }, { "ITEM_LOCK_CHANGED" }, { "CURSOR_CHANGED" },
  { "CHAT_MSG_SPELL_SELF_DAMAGE", "You hit a Boar for 120." }, { "CHAT_MSG_COMBAT_SELF_HITS", "You hit a Boar for 80." },
  { "CHAT_MSG_COMBAT_SELF_MISSES", "You miss a Boar." }, { "CHAT_MSG_COMBAT_CREATURE_VS_SELF_HITS", "A Boar hits you for 20." },
  { "CHAT_MSG_COMBAT_XP_GAIN", "A Boar dies, you gain 120 experience." }, { "CHAT_MSG_COMBAT_HONOR_GAIN", "x" },
  { "CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Stormwind increased by 10." }, { "CHAT_MSG_SKILL", "Your skill in Swords has increased to 120." },
  { "CHAT_MSG_LOOT", "You receive loot: [Linen Cloth]." }, { "CHAT_MSG_MONEY", "You loot 12 Copper." },
  { "CHAT_MSG_SYSTEM", "Something happened." }, { "CHAT_MSG_PARTY", "pull", "Bob" }, { "CHAT_MSG_RAID", "pull", "Bob" },
  { "CHAT_MSG_SAY", "hi", "Bob" }, { "CHAT_MSG_YELL", "hi", "Bob" }, { "CHAT_MSG_CHANNEL", "lfg", "Bob", "", "", "", "", 1, 1, "General" },
  { "CHAT_MSG_ADDON", "OTHER", "msg", "PARTY", "Bob" }, { "CHAT_MSG_WHISPER", "hi", "Bob" },
  { "QUEST_LOG_UPDATE" }, { "QUEST_WATCH_UPDATE", 1 }, { "QUEST_POI_UPDATE" }, { "GROUP_ROSTER_UPDATE" }, { "RAID_ROSTER_UPDATE" },
  { "PARTY_MEMBER_ENABLE", "party1" }, { "PARTY_MEMBER_DISABLE", "party1" }, { "NAME_PLATE_UNIT_ADDED", "nameplate1" },
  { "NAME_PLATE_UNIT_REMOVED", "nameplate1" }, { "LOOT_OPENED" }, { "LOOT_READY" }, { "LOOT_SLOT_CLEARED", 1 }, { "LOOT_CLOSED" },
  { "START_LOOT_ROLL", 1, 30000 }, { "ENCOUNTER_START", 1, "Boss", 1, 5 }, { "ENCOUNTER_END", 1, "Boss", 1, 5, 1 },
  { "ZONE_CHANGED" }, { "ZONE_CHANGED_INDOORS" }, { "ZONE_CHANGED_NEW_AREA" }, { "MINIMAP_UPDATE_ZOOM" }, { "UPDATE_UI_WIDGET" },
  { "SKILL_LINES_CHANGED" }, { "PLAYER_TALENT_UPDATE" }, { "CHARACTER_POINTS_CHANGED" }, { "SPELLS_CHANGED" }, { "LEARNED_SPELL_IN_TAB" },
  { "TRADE_SKILL_UPDATE" }, { "UPDATE_BINDINGS" }, { "MODIFIER_STATE_CHANGED", "LSHIFT", 1 }, { "GET_ITEM_INFO_RECEIVED", 6948, true },
  { "UI_ERROR_MESSAGE", 1, "Out of range." }, { "UPDATE_FACTION" }, { "PLAYER_FLAGS_CHANGED", "player" }, { "UPDATE_EXHAUSTION" },
  { "PET_BAR_UPDATE" }, { "UNIT_HEALTH_FREQUENT", "units" }, { "RAID_TARGET_UPDATE" }, { "READY_CHECK" }, { "ROLE_CHANGED_INFORM" },
}
local function scenario(group)
  return {
    name = "combatsim-" .. group, about = "combat hitch hunting", race = "Human", class = "PALADIN", faction = "Alliance", level = 60,
    run = function(T)
      local W, RG, I, Inv, G = T.W, T.RG, T.I, T.Inv, T.G
      local FPS = 60
      local function frames(sec, each) for f = 1, math.floor(sec * FPS) do if each then each(f) end; W.step(1 / FPS, FPS) end end
      math.randomseed(3)
      local byLoc, all = {}, {}
      for id = 1000, 24000 do
        local it = I.get(id)
        if it and (it.classID == 2 or it.classID == 4) and it.loc ~= "" and it.quality >= 2 and it.req >= 30 and it.req <= 60 then
          byLoc[it.loc] = byLoc[it.loc] or {}; local l = byLoc[it.loc]; l[#l + 1] = id; all[#all + 1] = id
        end
      end
      for loc, list in pairs(byLoc) do
        if loc ~= "INVTYPE_BODY" and loc ~= "INVTYPE_TABARD" then local id = list[math.random(#list)]; T.give(id); T.equip(id) end
      end
      for i = 1, 30 do Inv.add(all[math.random(#all)], 1) end
      local N = group == "raid" and 40 or (group == "party" and 5 or 1)
      local units = { "player", "target", "targettarget", "pet", "mouseover", "focus", "nameplate1", "nameplate2" }
      for i = 1, N - 1 do units[#units + 1] = (group == "raid" and "raid" or "party") .. i end
      G.IsInGroup = function() return N > 1 end
      G.IsInRaid = function() return group == "raid" end
      G.GetNumGroupMembers = function() return N end
      G.UnitExists = function(u) return true end
      pcall(W.fire, "GROUP_ROSTER_UPDATE")
      frames(5)
      W.combat = true; pcall(W.fire, "PLAYER_REGEN_DISABLED")
      frames(2)
      local counter = 0
      local garbage = 0
      local function count(fn)
        counter = 0; collectgarbage("stop"); local m0 = collectgarbage("count")
        debug.sethook(function() counter = counter + 1 end, "", 1000); fn(); debug.sethook()
        garbage = collectgarbage("count") - m0; collectgarbage("restart"); collectgarbage("collect")
        return counter
      end
      local rows = {}
      local QUIET = os.getenv("COMBATSIM_QUIET")   -- (with STUTTER=1: the stutter hook counts, this file does not)
      if QUIET then
        W.stutterPhase = "quiet fight"
        local who, orig = {}, RG.QueueTracker
        RG.QueueTracker = function(...)
          local i = debug.getinfo(2, "Sl"); local k = i and (i.short_src:gsub("^.*/", "") .. ":" .. i.currentline) or "?"
          who[k] = (who[k] or 0) + 1
          return orig(...)
        end
        for f = 1, 60 * tonumber(os.getenv("COMBATSIM_SECS") or 60) do
          local u = units[math.random(#units)]
          if f % 6 == 0 then pcall(W.fire, "UNIT_AURA", u); pcall(W.fire, "UNIT_HEALTH", u); pcall(W.fire, "UNIT_POWER_FREQUENT", u, "MANA") end
          if f % 30 == 0 then pcall(W.fire, "UNIT_SPELLCAST_SUCCEEDED", "player", "x", 133); pcall(W.fire, "SPELL_UPDATE_COOLDOWN"); pcall(W.fire, "ACTIONBAR_UPDATE_COOLDOWN") end
          if f % 90 == 0 then pcall(W.fire, "NAME_PLATE_UNIT_ADDED", "nameplate1"); pcall(W.fire, "PLAYER_TARGET_CHANGED") end
          W.step(1 / FPS, FPS)
        end
        for k, v in pairs(who) do io.stderr:write("QUEUED " .. v .. "  " .. k .. string.char(10)) end
        T.ok(true, "ran"); return
      end
      for _, e in ipairs(EVENTS) do
        local ev = e[1]
        local worst, total = 0, 0
        local n = 150
        local function one()
          local args = {}
          for i = 2, #e do local a = e[i]; args[i - 1] = (a == "units") and units[math.random(#units)] or a end
          pcall(W.fire, ev, unpack(args))
        end
        total = count(function() for i = 1, n do local c0 = counter; one(); local d = counter - c0; if d > worst then worst = d end end end)
        local kb = garbage / n
        local after = count(function() frames(0.2) end)
        rows[#rows + 1] = { ev, total / n, worst, after, kb }
      end
      table.sort(rows, function(a, b) return a[2] > b[2] end)
      print(string.format("COMBATSIM %s: k instructions per event (about 110 per ms); 'after' = what the next 12 frames spend", group))
      for i, r in ipairs(rows) do
        if i <= 45 then print(string.format("  %-34s per fire %8.1f k  %7.2f KB garbage  worst %7d", r[1], r[2], r[5], r[3])) end
      end
      -- a quiet fight: frames with nothing raised
      local worstF, totF, totG, worstG = 0, 0, 0, 0
      for f = 1, 1800 do
        local c = count(function() W.step(1 / FPS, FPS) end); totF = totF + c; totG = totG + garbage
        if c > worstF then worstF = c end; if garbage > worstG then worstG = garbage end
      end
      print(string.format("COMBATSIM %s: quiet fight (30 s): frame average %.1f k, worst %d k; garbage %.1f KB/s, worst frame %.1f KB", group, totF / 1800, worstF, totG / 30, worstG))
      T.ok(true, "ran")
    end,
  }
end
return { scenario("solo"), scenario("party"), scenario("raid") }
