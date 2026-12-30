-- Who costs time and garbage (tools/perf/README.md): a check file for run.lua --check-one, run by tools/perf/run.sh.
-- It levels a character with the bot, then plays scenes at 60 frames a second: standing still, walking, a fight,
-- killing and looting, chat traffic, each section of the main window. Everything the fake game calls in the add-on
-- (an event handler, a timer, an OnUpdate, a click) goes through W.call(label, fn): it is wrapped here to add up own
-- time, calls and allocation per label.
local OUT = os.getenv("PERF_OUT") or "perf-out.txt"
local LEVEL = tonumber(os.getenv("PERF_LEVEL") or 24)

local function install(W)
  local prof = { rows = {}, stack = {}, on = false }
  local raw = W.call
  local clock, mem = os.clock, collectgarbage
  local function key(label)
    -- fold numbers that vary (timer seconds stay: they tell tickers apart)
    return (tostring(label):gsub(" %(hook%)", ""))
  end
  W.call = function(label, fn, ...)
    if not prof.on then return raw(label, fn, ...) end
    local k = key(label)
    local r = prof.rows[k]
    if not r then r = { ms = 0, own = 0, kb = 0, n = 0, max = 0 }; prof.rows[k] = r end
    local st = prof.stack
    local frame = { child = 0, childKb = 0 }
    st[#st + 1] = frame
    local k0, t0 = mem("count"), clock()
    local ok = raw(label, fn, ...)
    local dt, dk = (clock() - t0) * 1000, mem("count") - k0
    st[#st] = nil
    r.ms = r.ms + dt; r.own = r.own + (dt - frame.child); r.n = r.n + 1
    if dt - frame.child > r.max then r.max = dt - frame.child end
    local ownKb = dk - frame.childKb
    if ownKb > 0 then r.kb = r.kb + ownKb end
    local up = st[#st]
    if up then up.child = up.child + dt; up.childKb = up.childKb + dk end
    return ok
  end
  -- PERF_SAMPLE=1: a sampling profile as well (every 1000 VM instructions: which add-on function is running, and
  -- every add-on function above it on the stack), to see inside a slow handler
  local SAMPLE = os.getenv("PERF_SAMPLE"); if SAMPLE == "" then SAMPLE = nil end
  local self, incl, samples, fake = {}, {}, 0, 0
  local getinfo = debug.getinfo
  local function hook()
    samples = samples + 1
    local seen, first = {}, true
    for lv = 2, 60 do
      local i = getinfo(lv, "S")
      if not i then break end
      local src = i.short_src
      -- (how much of the time is the fake game's own Lua, whoever called it: the game doesn't have it)
      if lv == 2 and i.what ~= "C" and src:find("tools/harness", 1, true) then fake = fake + 1 end
      -- (PERF_SAMPLE=2: the fake game's own functions are named too, not counted to the add-on function that called
      -- them: how much of a number is the harness's, which the game doesn't have)
      if i.what ~= "C" and (SAMPLE == "2" or not src:find("tools/harness", 1, true)) and not src:find("tools/perf", 1, true) then
        local k = src:gsub("^.*/", "") .. ":" .. i.linedefined
        if first then self[k] = (self[k] or 0) + 1; first = false end
        if not seen[k] then seen[k] = true; incl[k] = (incl[k] or 0) + 1 end
      end
    end
    if first then self["(harness / C)"] = (self["(harness / C)"] or 0) + 1 end
  end
  function prof.start() prof.rows = {}; prof.on = true; mem("collect"); mem("stop"); prof.t0 = clock()
    if SAMPLE then self, incl, samples, fake = {}, {}, 0, 0; debug.sethook(hook, "", 1000) end
  end
  function prof.samples(fh)
    if not SAMPLE then return end
    debug.sethook()
    local function top(t, title, n)
      local rows = {}
      for k, v in pairs(t) do rows[#rows + 1] = { k, v } end
      table.sort(rows, function(a, b) return a[2] > b[2] end)
      fh:write("   -- " .. title .. " (share of " .. samples .. " samples)" .. string.char(10))
      for i = 1, math.min(n, #rows) do fh:write(string.format("     %5.1f%%  %s" .. string.char(10), rows[i][2] / math.max(1, samples) * 100, rows[i][1])) end
    end
    fh:write(string.format("   -- %d samples (1000 instructions each), %.1f%% of them in the fake game's own Lua" .. string.char(10), samples, fake / math.max(1, samples) * 100))
    top(self, "own time by function", 30); top(incl, "time including what it calls", 45)
  end
  function prof.stop(title, gameSeconds, fh)
    prof.on = false; mem("restart"); local sampleOut = prof.samples
    local rows, totMs, totKb, totN = {}, 0, 0, 0
    for k, r in pairs(prof.rows) do rows[#rows + 1] = { k, r.own, r.n, r.kb, r.ms, r.max }; totMs = totMs + r.own; totKb = totKb + r.kb; totN = totN + r.n end
    table.sort(rows, function(a, b) return a[2] > b[2] end)
    fh:write(string.format("\n== %s (%d s of game time): %.1f ms/s, %.1f KB/s, %.0f calls/s\n", title, gameSeconds, totMs / gameSeconds, totKb / gameSeconds, totN / gameSeconds))
    fh:write("   own ms/s   calls/s     KB/s   (incl ms/s)  max ms   what\n")
    for i = 1, math.min(28, #rows) do
      local r = rows[i]
      fh:write(string.format("  %9.3f %9.1f %8.2f  %9.3f  %6.1f   %s\n", r[2] / gameSeconds, r[3] / gameSeconds, r[4] / gameSeconds, r[5] / gameSeconds, r[6], r[1]))
    end
    -- the longest single calls: a stutter is one slow frame, not a high average
    table.sort(rows, function(a, b) return a[6] > b[6] end)
    fh:write("   -- by longest single call (own ms):\n")
    for i = 1, math.min(8, #rows) do
      if rows[i][6] >= 1 then fh:write(string.format("  %6.1f ms  x%d  %s\n", rows[i][6], rows[i][3], rows[i][1])) end
    end
    table.sort(rows, function(a, b) return a[4] > b[4] end)
    fh:write("   -- by garbage:\n")
    for i = 1, math.min(12, #rows) do
      local r = rows[i]
      fh:write(string.format("  %9.3f %9.1f %8.2f  %9.3f   %s\n", r[2] / gameSeconds, r[3] / gameSeconds, r[4] / gameSeconds, r[5] / gameSeconds, r[1]))
    end
    if sampleOut then sampleOut(fh) end
    fh:flush()
  end
  return prof
end

local function scenes(T)
      local W, Wd, RG = T.W, T.Wd, T.RG
      local fh = assert(io.open(OUT, "w"))
      local prof = install(W)
      local FPS = 60
      fh:write(string.format("level %d; quests in log: %d\n", W.me.level, (W.G.GetNumQuestLogEntries and W.G.GetNumQuestLogEntries() or -1)))
      -- (the first half minute after a login is its own case: the add-on takes every quest log event at its word
      -- then, RG.StateGen in Core.lua. The scenes start after it.)
      W.step(40, 10)
      -- PERF_CALLS=1: every function the add-on shares on RG, counted and timed (inclusive) per scene
      local CALLS = os.getenv("PERF_CALLS"); if CALLS == "" then CALLS = nil end
      local cn, ct = {}, {}
      if CALLS then
        local clock = os.clock
        for k, v in pairs(RG) do
          if type(v) == "function" and k ~= "PerfWrap" then
            RG[k] = function(...)
              local t0 = clock()
              local function fin(...) ct[k] = (ct[k] or 0) + (clock() - t0); cn[k] = (cn[k] or 0) + 1; return ... end
              return fin(v(...))
            end
          end
        end
      end
      local function callsOut(secs)
        if not CALLS then return end
        local rows = {}
        for k, n in pairs(cn) do rows[#rows + 1] = { k, n, ct[k] * 1000 } end
        table.sort(rows, function(a, b) return a[3] > b[3] end)
        fh:write("   -- RG functions: incl ms/s, calls/s" .. string.char(10))
        for i = 1, math.min(60, #rows) do fh:write(string.format("     %8.3f %9.1f  RG.%s", rows[i][3] / secs, rows[i][2] / secs, rows[i][1]) .. string.char(10)) end
        cn, ct = {}, {}
      end
      local ONLY = os.getenv("PERF_ONLY"); if ONLY == "" then ONLY = nil end
      local function scene(title, secs, each)
        if ONLY and not title:find(ONLY, 1, true) then return end
        cn, ct = {}, {}
        prof.start()
        local frames = secs * FPS
        for i = 1, frames do
          if each then each(i) end
          W.step(1 / FPS, FPS)
        end
        prof.stop(title, secs, fh)
        callsOut(secs)
      end
      local S = Wd.state
      scene("standing still, tracker up", 30)
      -- walking: 7 yards a second across the zone
      local m, x, y = S.map, S.x, S.y
      scene("walking", 30, function(i)
        local nx = x + 0.00003 * i
        if nx > 0.95 then nx = 0.95 end
        Wd.setPos(m, nx, y)
      end)
      Wd.setPos(m, x, y)
      scene("fighting: combat log style events (UNIT_AURA, BAG_UPDATE, UNIT_HEALTH, cooldowns) 10/s each", 20, function(i)
        if i == 1 then W.fire("PLAYER_REGEN_DISABLED") end
        if i % 6 == 0 then
          W.fire("UNIT_AURA", "player"); W.fire("UNIT_AURA", "target"); W.fire("UNIT_HEALTH", "player"); W.fire("SPELL_UPDATE_COOLDOWN"); W.fire("BAG_UPDATE_COOLDOWN")
          W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-0-0-0-133-0", 133); W.fire("PLAYER_TARGET_CHANGED"); W.fire("UPDATE_MOUSEOVER_UNIT")
          W.fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); W.fire("UNIT_FLAGS", "target"); W.fire("CHAT_MSG_COMBAT_XP_GAIN", "You gain 120 experience."); W.fire("PLAYER_XP_UPDATE", "player")
        end
        if i == 20 * FPS - 5 then W.fire("PLAYER_REGEN_ENABLED") end
      end)
      scene("looting: QUEST_LOG_UPDATE + BAG_UPDATE + BAG_UPDATE_DELAYED + CHAT_MSG_LOOT, 2/s", 20, function(i)
        if i % 30 == 0 then
          W.fire("LOOT_OPENED"); W.fire("BAG_UPDATE", 0); W.fire("BAG_UPDATE_DELAYED"); W.fire("QUEST_LOG_UPDATE"); W.fire("UNIT_QUEST_LOG_CHANGED", "player"); W.fire("LOOT_CLOSED")
          W.fire("CHAT_MSG_LOOT", "You receive loot: [Linen Cloth].", "", "", "", "Tester"); W.fire("PLAYER_MONEY"); W.fire("UNIT_INVENTORY_CHANGED", "player")
        end
      end)
      -- one objective's count going up (a quest item looted or bought, not yet all of them), once every 3 s: what runs
      -- after it, timers a second later included. (A StutterAlert hitch of 72 ms, 2026-12-08, came a second after one.)
      local function bump()
        for _, e in ipairs(S.log or {}) do
          for _, o in ipairs(e.objs or {}) do
            if o.have and o.need and o.have + 1 < o.need then o.have = o.have + 1; return true end
          end
        end
      end
      scene("an objective's count goes up by one (not finished), every 3 s", 30, function(i)
        if i % 180 == 1 and bump() then
          W.fire("BAG_UPDATE", 0); W.fire("BAG_UPDATE_DELAYED"); W.fire("QUEST_LOG_UPDATE"); W.fire("UNIT_QUEST_LOG_CHANGED", "player")
        end
      end)
      -- hovering items: GameTooltip on one item every 10 frames (green or better, level 50-60, from ItemIndex), each of
      -- the add-on's tooltip hooks timed on its own (they share one label in W.call): a tooltip is no event, so a slow
      -- one shows in StutterAlert as a frame with none
      if not ONLY or ("hovering items"):find(ONLY, 1, true) then
        local ids = {}
        for line in tostring(RG.ITEM_INDEX and RG.ITEM_INDEX.items or ""):gmatch("[^\n]+") do
          local id, ilvl = line:match("^(%d+);[^;]*;(%d+);")
          if id and tonumber(ilvl) >= 50 and #ids < 400 then ids[#ids + 1] = tonumber(id) end
        end
        local G, clock = W.G, os.clock
        local list = W.tooltipPostCalls and W.tooltipPostCalls() or {}
        local hooks = {}
        for _, pc in ipairs(list) do
          local i = debug.getinfo(pc.fn, "S")
          local h = { pc = pc, fn = pc.fn, type = pc.type, name = i.short_src:gsub("^.*/", "") .. ":" .. i.linedefined, ms = 0, max = 0, maxId = 0, kb = 0 }
          hooks[#hooks + 1] = h
          pc.fn = function(...)
            local k0, t0 = collectgarbage("count"), clock()
            local r = h.fn(...)
            local dt = (clock() - t0) * 1000
            h.ms = h.ms + dt; h.kb = h.kb + math.max(0, collectgarbage("count") - k0)
            if dt > h.max then h.max, h.maxId = dt, h.cur end
            return r
          end
        end
        scene("hovering items: a tooltip on one item every 10 frames (" .. #ids .. " items, level 50-60)", math.ceil(#ids / 6), function(i)
          if i % 10 == 0 then
            local id = ids[i / 10]
            if id then
              for _, h in ipairs(hooks) do h.cur = id end
              G.GameTooltip:SetOwner(G.UIParent, "ANCHOR_NONE"); G.GameTooltip:SetItemByID(id)
            end
          end
        end)
        fh:write("   -- each TooltipDataProcessor item post-call: total ms, KB, longest (item)\n")
        table.sort(hooks, function(a, b) return a.max > b.max end)
        for _, h in ipairs(hooks) do
          fh:write(string.format("  %8.1f ms %8.0f KB  longest %6.1f ms (item %d)  %s\n", h.ms, h.kb, h.max, h.maxId or 0, h.name))
        end
        for _, h in ipairs(hooks) do h.pc.fn = h.fn end
      end
      -- Baganator's upgrade arrows (its upgrade plugin set to Waypath+): it asks RG.UpgradeJudge for every item button it
      -- draws, in one frame. 100 equippable items, level 50-60, each asked cold (nothing kept), then again at once.
      if (not ONLY or ("upgrade"):find(ONLY, 1, true)) and RG.UpgradeJudge then
        local links = {}
        for line in tostring(RG.ITEM_INDEX and RG.ITEM_INDEX.items or ""):gmatch("[^\n]+") do
          local id, ilvl = line:match("^(%d+);[^;]*;(%d+);")
          if id and tonumber(ilvl) >= 50 and #links < 100 then
            local _, link = W.G.GetItemInfo(tonumber(id))
            if link then links[#links + 1] = link end
          end
        end
        local clock, worst, worstLink = os.clock, 0, nil
        local k0, t0 = collectgarbage("count"), clock()
        for _, l in ipairs(links) do
          local t1 = clock()
          pcall(RG.UpgradeJudge, l)
          local dt = (clock() - t1) * 1000
          if dt > worst then worst, worstLink = dt, l end
        end
        local cold, kb = (clock() - t0) * 1000, collectgarbage("count") - k0
        t0 = clock()
        for _, l in ipairs(links) do pcall(RG.UpgradeJudge, l) end
        local warm = (clock() - t0) * 1000
        fh:write(string.format("\n== Baganator's upgrade arrows: RG.UpgradeJudge on %d items in one frame: %.1f ms cold (%.0f KB, worst %.1f ms %s), %.1f ms kept\n",
          #links, cold, kb, worst, tostring(worstLink):match("%[(.-)%]") or "?", warm))
      end
      -- the first refresh after something changed (a quest taken or handed in, a level, a zone line crossed): nothing
      -- kept is of use to it. Once a second here, so the scene's ms/s is one cold refresh's milliseconds.
      scene("cold refresh: something changed (RG.Touch), the tracker drawn again, 1/s", 20, function(i)
        if i % 60 == 0 then W.call("the scene: a cold tracker refresh", RG.RefreshTracker) end
      end)
      scene("chat/addon traffic: CHAT_MSG_ADDON 20/s on other add-ons' prefixes, GET_ITEM_INFO_RECEIVED 20/s", 10, function(i)
        if i % 3 == 0 then
          W.fire("CHAT_MSG_ADDON", "DBM4", "some text", "GUILD", "Someone-Forever"); W.fire("GET_ITEM_INFO_RECEIVED", 2589, true)
          W.fire("CHAT_MSG_SYSTEM", "Someone has come online."); W.fire("CHAT_MSG_CHANNEL", "WTS stuff", "Someone", "", "2. Trade")
        end
      end)
      -- the main window, each rail tab, idle
      -- (a click on a page's tab is what the player feels: its first opening, what it builds once, and a later one)
      for _, tab in ipairs({ "character", "chargains", "charguild", "chareveryone", "rep", "repwrits", "repcrates", "route", "dungeons", "raids", "flights", "misc",
          "gear", "bis", "tiers", "prof", "cards", "settings" }) do
        local ok = pcall(function()
          local c0 = os.clock()
          RG.ShowTab(tab); if RG.RefreshUINow then RG.RefreshUINow() end
          local c1 = os.clock()
          RG.ShowTab(tab == "settings" and "cards" or "settings")
          local c2 = os.clock()
          RG.ShowTab(tab)
          local c3 = os.clock()
          RG.RefreshUINow()
          fh:write(string.format("\nopening %s: %.1f ms the first time, %.1f ms again, the same page drawn again %.1f ms\n", tab, (c1 - c0) * 1000, (c3 - c2) * 1000, (os.clock() - c3) * 1000))
        end)
        if ok then scene("main window open on " .. tab .. ", idle", 10) end
        if ok then scene("redraw: main window on " .. tab .. ", drawn twice a second", 10, function(i)
          -- (through W.call, as the game would call it: only what goes through it is counted)
          if i % 30 == 0 then W.call("the scene: the page drawn again", RG.RefreshUINow) end
        end) end
      end
      if W.G.WaypathFrame then W.G.WaypathFrame:Hide() end
      scene("standing still again, window closed", 20)
      -- in a 5-player dungeon with a group: the party's auras and health come many times a second, and StutterAlert
      -- caught Waypath+ frames of 40-140 ms there (2026-12-06), with the tracker on its Gear view going for Tier 0.5
      local G = W.G
      local saved = { G.IsInInstance, G.GetInstanceInfo, G.IsInGroup, G.GetNumGroupMembers, G.UnitExists }
      local function dungeon(on)
        if on then
          G.IsInInstance = function() return true, "party" end
          G.GetInstanceInfo = function() return "Stratholme", "party", 1, "Normal", 5, 0, false, 329, 5, nil end
          G.IsInGroup = function() return true end
          G.GetNumGroupMembers = function() return 5 end
          local ue = saved[5]
          G.UnitExists = function(u) if type(u) == "string" and u:match("^party[1-4]$") then return true end return ue and ue(u) end
        else
          G.IsInInstance, G.GetInstanceInfo, G.IsInGroup, G.GetNumGroupMembers, G.UnitExists = saved[1], saved[2], saved[3], saved[4], saved[5]
        end
        W.fire("GROUP_ROSTER_UPDATE"); W.fire("PLAYER_ENTERING_WORLD", false, false); W.fire("ZONE_CHANGED_NEW_AREA")
        W.step(3, 10)
      end
      local function partyTraffic(i, combat)
        if i % 6 == 0 then
          for p = 1, 4 do W.fire("UNIT_AURA", "party" .. p); W.fire("UNIT_HEALTH", "party" .. p) end
          W.fire("UNIT_POWER_FREQUENT", "player", "MANA"); W.fire("SPELL_UPDATE_USABLE")
          if combat then W.fire("UNIT_AURA", "player"); W.fire("UNIT_THREAT_LIST_UPDATE", "target"); W.fire("PLAYER_TARGET_CHANGED") end
        end
      end
      local views = {
        { "tracker on the route", function() end },
        { "tracker on Gear, going for Tier 0.5", function() RG.db.trackerView = "gear"; RG.db.gearGoal = "tier:Tier 0.5" end },
      }
      for _, v in ipairs(views) do
        v[2](); if RG.Touch then RG.Touch() end; if RG.RefreshTracker then RG.RefreshTracker() end
        dungeon(true)
        scene("dungeon, group of 5, " .. v[1] .. ": party auras and health 10/s, out of combat", 30, function(i) partyTraffic(i, false) end)
        scene("dungeon, group of 5, " .. v[1] .. ": a fight", 30, function(i)
          if i == 1 then W.combat = true; W.fire("PLAYER_REGEN_DISABLED") end
          partyTraffic(i, true)
          if i == 30 * FPS - 5 then W.combat = false; W.fire("PLAYER_REGEN_ENABLED") end
        end)
        dungeon(false)
      end
      fh:close()
      T.ok(true, "profiled")
end

return {
  {
    name = "perf",
    about = "profile",
    race = os.getenv("PERF_RACE") or "Orc", class = os.getenv("PERF_CLASS") or "MAGE", level = 1,
    -- (the first login: the bot levels the character. With PERF_SAVE the game is saved there for the scenes to start
    -- from, run.lua's --save-sv and --save-world; without it the scenes follow at once)
    run = function(T)
      local W, Wd, RG = T.W, T.Wd, T.RG
      local P = require("play")
      local t0 = os.clock()
      if LEVEL > 1 then
        P.run(W, Wd, RG, { until_level = LEVEL, max_actions = 6000, card = true }, T.Inv, T.I)
      end
      io.stderr:write(string.format("bot to level %d: %.1f s of CPU\n", W.me.level, os.clock() - t0))
      if os.getenv("PERF_SAVE") and os.getenv("PERF_SAVE") ~= "" then T.ok(true, "levelled"); return end
      scenes(T)
    end,
    -- (a second login with the first one's saved game: the scenes alone)
    reload = function(T) scenes(T) end,
  },
}
